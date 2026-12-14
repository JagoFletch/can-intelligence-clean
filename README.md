# CAN Intelligence

A Raspberry Pi-based tool for capturing, examining and documenting vehicle CAN bus activity. It is designed for manual investigation: it records received CAN frames and helps users inspect activity, compare vehicle states and document validated findings without inventing signal meanings.

## Application sections

- **Overview** — application status and navigation.
- **Signal Activity** — live CAN investigation using control and grid sessions. Hidden or excluded bytes and bits remain monitored; if they change from their established background values, they are reinstated and marked as newly active.
- **Discoveries** — record and validate message, field and signal observations.

Application health and host diagnostics are also available through the status and health interfaces.

## Platform

- Raspberry Pi 3, Debian 13 (Trixie), Linux arm64.
- Go 1.24.4 with CGO enabled.
- SQLite via `github.com/mattn/go-sqlite3` v1.14.24.
- HTTP interface on port 8090.
- Database: `/var/lib/can-intelligence/can-intelligence.db`.
- Application: `/opt/can-intelligence`.

## Repository layout

- `deploy/` — systemd units, setup scripts and safe configuration templates.
- `docs/` — architecture, installation and recovery documentation.
- `scripts/` — development checks and dataset export.
- `migrations*.go` — ordered database schema migrations; retain all migrations.

## Development checks

```sh
go test ./...
go test -race ./...
go vet ./...
go build ./...
node scripts/check-ui-contract.js
```

The project uses Go 1.24.4. Node.js is required only for the browser JavaScript and UI contract checks. The Raspberry Pi installation does not need Node.js to run the application.

## Operation and safety

The application is receive-only: it must not transmit CAN frames. HOME mode uses `vcan0` for safe development; VAN mode uses the physical CAN interface in listen-only operation. Network and CAN interface setup are performed automatically during boot. The Signal Activity monitor is the routine user-facing start/stop control.

Background-noise classification is reversible. Excluded signals continue to be observed and must automatically return to the main view when their values depart from their established background values.

## Data protection

Do not commit live SQLite databases, raw vehicle telemetry, backups, Wi-Fi credentials, NetworkManager connection profiles, SSH keys or other secrets. Use the backup and recovery scripts under `deploy/scripts/` for database protection.

## Documentation

- [Architecture](docs/ARCHITECTURE.md)
- [Installation](docs/INSTALLATION.md)
- [Recovery](docs/RECOVERY.md)
- [Assistant project notes](ASSISTANT_NOTES.md)
