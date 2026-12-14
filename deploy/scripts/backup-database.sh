#!/bin/bash
set -euo pipefail
umask 027

DB="${CAN_INTELLIGENCE_DB:-/var/lib/can-intelligence/can-intelligence.db}"
BACKUP_ROOT="${CAN_INTELLIGENCE_BACKUP_ROOT:-/var/backups/can-intelligence}"
TIMESTAMP="$(date -u +%Y%m%dT%H%M%SZ)"

if [[ $EUID -ne 0 ]]; then
    echo "ERROR: Run this script as root" >&2
    exit 1
fi
if [[ ! -f "$DB" ]]; then
    echo "ERROR: Database not found: $DB" >&2
    exit 1
fi
if ! command -v sqlite3 >/dev/null 2>&1; then
    echo "ERROR: sqlite3 is required" >&2
    exit 1
fi

mkdir -p "$BACKUP_ROOT"
chmod 0750 "$BACKUP_ROOT"
DEST="$(mktemp -d "$BACKUP_ROOT/backup-$TIMESTAMP.XXXXXX")"
chmod 0750 "$DEST"
BACKUP_DB="$DEST/can-intelligence.db"

cleanup() {
    if [[ -n "${DEST:-}" && -d "$DEST" && ! -s "$BACKUP_DB" ]]; then
        rm -rf -- "$DEST"
    fi
}
trap cleanup EXIT

sqlite3 "$DB" ".backup '$BACKUP_DB'"
INTEGRITY="$(sqlite3 "$BACKUP_DB" 'PRAGMA integrity_check;')"
if [[ "$INTEGRITY" != "ok" ]]; then
    echo "ERROR: Backup integrity check failed: $INTEGRITY" >&2
    exit 1
fi

SCHEMA_VERSION="$(sqlite3 "$BACKUP_DB" 'SELECT COALESCE(MAX(version), 0) FROM schema_version;')"
cat > "$DEST/backup-info.txt" <<EOF
Created (UTC): $TIMESTAMP
Source database: $DB
Schema version: $SCHEMA_VERSION
SQLite integrity_check: $INTEGRITY
EOF
(
    cd "$DEST"
    sha256sum can-intelligence.db backup-info.txt > SHA256SUMS
)
chmod 0640 "$BACKUP_DB" "$DEST/backup-info.txt" "$DEST/SHA256SUMS"
chmod 0750 "$DEST"

echo "Database backup completed: $DEST"
echo "Schema version: $SCHEMA_VERSION"
