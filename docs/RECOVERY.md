# Backup and recovery

## Protect the live database

The live database is `/var/lib/can-intelligence/can-intelligence.db`. Do not copy it while SQLite is actively writing by using a plain filesystem copy. Use the project's backup script, which uses SQLite's online backup mechanism and validates the resulting database.

The intended backup location is `/var/backups/can-intelligence`. A backup contains a database snapshot, metadata and a SHA-256 checksum manifest. Keep backups outside the Git repository and protect them as vehicle-derived data.

**Validation status:** these scripts have been reconstructed for the clean repository. Before using them on the live Raspberry Pi, validate both backup and restore on disposable SQLite databases, including the service-active refusal and existing-database safety-backup paths. Do not treat their presence in Git as evidence that this repository copy has been tested on the Pi.

## Create a backup

Run as root:

```sh
sudo /opt/can-intelligence/deploy/scripts/backup-database.sh
```

Check the script's output and confirm that the backup directory contains the database, backup metadata and checksum manifest. Retain more than one known-good backup before a software or schema change.

## Restore a backup

The restore procedure is deliberately conservative. It requires the `can-intelligence.service` to be inactive, verifies the backup checksum and SQLite integrity, validates the schema version, and creates a safety backup of the current database before replacing it. It preserves a timestamped copy of the previous database and does not automatically start the application.

Run as root, supplying the selected backup directory as the script argument:

```sh
sudo systemctl stop can-intelligence.service
sudo /opt/can-intelligence/deploy/scripts/restore-database.sh /var/backups/can-intelligence/<backup-directory>
```

The service must remain stopped until the restored database has been checked. Inspect the script's output and the resulting database before starting the application manually.

## Recovery safeguards

- Never restore over a live database while the service is active.
- Never delete the pre-restore safety copy until the restored application has been verified.
- Do not downgrade a database to a schema older than the application supports.
- Keep all migration files in the repository; they are required to upgrade older databases.
- Do not commit backups, raw CAN captures or database files to Git.
- If a restore fails, preserve the backup and safety copy, inspect the error and recover deliberately. Do not repeatedly overwrite the database.

## Software rollback

Before replacing the executable, retain the previous known-good binary and record the Git commit used to build each version. A software rollback does not automatically imply a database rollback: database migrations may be forward-only. Check application compatibility with the current schema before reverting the executable.
