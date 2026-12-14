#!/bin/bash
set -euo pipefail
umask 077

DB="${CAN_INTELLIGENCE_DB:-/var/lib/can-intelligence/can-intelligence.db}"
SERVICE="${CAN_INTELLIGENCE_SERVICE:-can-intelligence.service}"
BACKUP_DIR="${1:-}"
TIMESTAMP="$(date -u +%Y%m%dT%H%M%SZ)"
BACKUP_ROOT="${CAN_INTELLIGENCE_BACKUP_ROOT:-/var/backups/can-intelligence}"
MAX_SCHEMA_VERSION=23

if [[ $EUID -ne 0 ]]; then
    echo "ERROR: Run this script as root" >&2
    exit 1
fi
if [[ -z "$BACKUP_DIR" || ! -d "$BACKUP_DIR" ]]; then
    echo "Usage: $0 /var/backups/can-intelligence/backup-directory" >&2
    exit 2
fi
if systemctl is-active --quiet "$SERVICE"; then
    echo "ERROR: $SERVICE must be inactive before restoring" >&2
    exit 1
fi

BACKUP_DB="$BACKUP_DIR/can-intelligence.db"
if [[ ! -f "$BACKUP_DB" || ! -f "$BACKUP_DIR/SHA256SUMS" ]]; then
    echo "ERROR: Backup database or SHA256SUMS is missing" >&2
    exit 1
fi

(
    cd "$BACKUP_DIR"
    sha256sum --check SHA256SUMS
)
INTEGRITY="$(sqlite3 "$BACKUP_DB" 'PRAGMA integrity_check;')"
if [[ "$INTEGRITY" != "ok" ]]; then
    echo "ERROR: Backup integrity check failed: $INTEGRITY" >&2
    exit 1
fi
SCHEMA_VERSION="$(sqlite3 "$BACKUP_DB" 'SELECT COALESCE(MAX(version), 0) FROM schema_version;')"
if ! [[ "$SCHEMA_VERSION" =~ ^[0-9]+$ ]] || (( SCHEMA_VERSION < 2 || SCHEMA_VERSION > MAX_SCHEMA_VERSION )); then
    echo "ERROR: Unsupported backup schema version: $SCHEMA_VERSION" >&2
    exit 1
fi

mkdir -p "$(dirname "$DB")" "$BACKUP_ROOT"
TEMP_DB="$DB.restore-$TIMESTAMP"
SAFETY_DIR="$BACKUP_ROOT/pre-restore-$TIMESTAMP"
PREVIOUS_DB="$DB.pre-restore-$TIMESTAMP"
if [[ -e "$TEMP_DB" || -e "$SAFETY_DIR" || -e "$PREVIOUS_DB" ]]; then
    echo "ERROR: Refusing to overwrite an existing recovery file" >&2
    exit 1
fi

cleanup() {
    rm -f -- "$TEMP_DB"
}
trap cleanup EXIT

echo "Preparing and validating restored database..."
sqlite3 "$BACKUP_DB" ".backup '$TEMP_DB'"
RESTORED_INTEGRITY="$(sqlite3 "$TEMP_DB" 'PRAGMA integrity_check;')"
if [[ "$RESTORED_INTEGRITY" != "ok" ]]; then
    echo "ERROR: Staged restore failed integrity check" >&2
    exit 1
fi
RESTORED_SCHEMA="$(sqlite3 "$TEMP_DB" 'SELECT COALESCE(MAX(version), 0) FROM schema_version;')"
if [[ "$RESTORED_SCHEMA" != "$SCHEMA_VERSION" ]]; then
    echo "ERROR: Staged restore schema version does not match backup" >&2
    exit 1
fi

if [[ -f "$DB" ]]; then
    echo "Creating safety backup of the existing database..."
    mkdir -m 0750 "$SAFETY_DIR"
    sqlite3 "$DB" ".backup '$SAFETY_DIR/can-intelligence.db'"
    sqlite3 "$DB" ".backup '$PREVIOUS_DB'"
    chmod 0640 "$SAFETY_DIR/can-intelligence.db" "$PREVIOUS_DB"
    (
        cd "$SAFETY_DIR"
        sha256sum can-intelligence.db > SHA256SUMS
    )
    chmod 0640 "$SAFETY_DIR/SHA256SUMS"
fi

echo "Installing restored database..."
chown root:root "$TEMP_DB"
chmod 0640 "$TEMP_DB"
mv -f -- "$TEMP_DB" "$DB"
rm -f -- "$DB-wal" "$DB-shm"
chown root:root "$DB"
chmod 0640 "$DB"
trap - EXIT

echo "Database restore completed successfully."
echo "Database: $DB"
echo "Restored schema version: $RESTORED_SCHEMA"
if [[ -d "$SAFETY_DIR" ]]; then
    echo "Safety backup: $SAFETY_DIR"
    echo "Previous database copy: $PREVIOUS_DB"
fi
echo "The application service remains stopped. Verify the database before starting it."
