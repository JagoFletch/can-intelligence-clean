#!/bin/bash
set -euo pipefail
umask 077

if [[ $EUID -ne 0 ]]; then
    echo "ERROR: Run this test as root (for example: sudo bash scripts/test-deployment-scripts.sh)" >&2
    exit 1
fi

for command in sqlite3 sha256sum; do
    command -v "$command" >/dev/null 2>&1 || {
        echo "ERROR: Required command not found: $command" >&2
        exit 1
    }
done

ROOT="$(mktemp -d /tmp/can-intelligence-deploy-test.XXXXXX)"
cleanup() {
    rm -rf -- "$ROOT"
}
trap cleanup EXIT

DB="$ROOT/can-intelligence.db"
BACKUP_ROOT="$ROOT/backups"
MOCK_BIN="$ROOT/mock-bin"
mkdir -p "$MOCK_BIN"

cat > "$MOCK_BIN/systemctl" <<'MOCK'
#!/bin/sh
if [ "$1" = "is-active" ] && [ "$2" = "--quiet" ]; then
    [ "${TEST_SERVICE_ACTIVE:-0}" = "1" ] && exit 0
    exit 3
fi
exit 3
MOCK
chmod 0755 "$MOCK_BIN/systemctl"
export PATH="$MOCK_BIN:$PATH"
export CAN_INTELLIGENCE_DB="$DB"
export CAN_INTELLIGENCE_BACKUP_ROOT="$BACKUP_ROOT"
export CAN_INTELLIGENCE_SERVICE="can-intelligence-test.service"

echo "Creating disposable schema-version 23 database..."
sqlite3 "$DB" "CREATE TABLE schema_version (version INTEGER NOT NULL, applied_at TEXT NOT NULL); INSERT INTO schema_version VALUES (23, 'test'); CREATE TABLE test_payload (value TEXT NOT NULL); INSERT INTO test_payload VALUES ('original-value');"

echo "Testing online backup and checksum manifest..."
BACKUP_OUTPUT="$(bash deploy/scripts/backup-database.sh)"
printf '%s\n' "$BACKUP_OUTPUT"
BACKUP_DIR="$(printf '%s\n' "$BACKUP_OUTPUT" | sed -n 's/^Database backup completed: //p')"
[[ -n "$BACKUP_DIR" && -d "$BACKUP_DIR" ]]
[[ "$(sqlite3 "$BACKUP_DIR/can-intelligence.db" 'PRAGMA integrity_check;')" = "ok" ]]
[[ "$(sqlite3 "$BACKUP_DIR/can-intelligence.db" 'SELECT value FROM test_payload;')" = "original-value" ]]
(cd "$BACKUP_DIR" && sha256sum --check SHA256SUMS)

echo "Changing the disposable live database before restore..."
sqlite3 "$DB" "UPDATE test_payload SET value='changed-before-restore';"
[[ "$(sqlite3 "$DB" 'SELECT value FROM test_payload;')" = "changed-before-restore" ]]

echo "Testing restore, safety snapshot and previous-database snapshot..."
TEST_SERVICE_ACTIVE=0 bash deploy/scripts/restore-database.sh "$BACKUP_DIR"
[[ "$(sqlite3 "$DB" 'PRAGMA integrity_check;')" = "ok" ]]
[[ "$(sqlite3 "$DB" 'SELECT value FROM test_payload;')" = "original-value" ]]
SAFETY_DIR="$(find "$BACKUP_ROOT" -maxdepth 1 -type d -name 'pre-restore-*' -print -quit)"
[[ -n "$SAFETY_DIR" && -f "$SAFETY_DIR/can-intelligence.db" && -f "$SAFETY_DIR/SHA256SUMS" ]]
(cd "$SAFETY_DIR" && sha256sum --check SHA256SUMS)
PREVIOUS_DB="$(find "$ROOT" -maxdepth 1 -type f -name 'can-intelligence.db.pre-restore-*' -print -quit)"
[[ -n "$PREVIOUS_DB" ]]
[[ "$(sqlite3 "$PREVIOUS_DB" 'SELECT value FROM test_payload;')" = "changed-before-restore" ]]

echo "Testing refusal while the application service is active..."
sqlite3 "$DB" "UPDATE test_payload SET value='must-remain-unchanged';"
if TEST_SERVICE_ACTIVE=1 bash deploy/scripts/restore-database.sh "$BACKUP_DIR"; then
    echo "ERROR: Restore unexpectedly proceeded while the service was active" >&2
    exit 1
fi
[[ "$(sqlite3 "$DB" 'SELECT value FROM test_payload;')" = "must-remain-unchanged" ]]

echo "PASS: backup, checksum validation, restore, safety snapshots and active-service refusal."
