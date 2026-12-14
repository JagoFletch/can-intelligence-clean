# Assistant Working Notes

Keep these notes concise and aligned with the current project. Do not resurrect retired automatic interpretation or training workflows unless the user explicitly requests them.

## Repository and source of truth

- The clean repository is `JagoFletch/can-intelligence-clean`, with `main` as its working branch.
- The application source was imported from `JagoFletch/can-intelligence` at commit `98b57c65681498da6ba029bea6e476e55bbe899c` (the agreed `origin/main` snapshot).
- The original repository and its branches must remain untouched until the clean repository has been fully verified and the user explicitly decides what to do with the original.
- Do not access `JagoFletch/transit-can-data`; the user explicitly prohibited access.
- The clean repository has not been deployed to the Raspberry Pi. The live application and database must remain untouched unless the user explicitly approves deployment.

## Current application direction

CAN Intelligence is a manual CAN investigation tool. It records received CAN frames and provides tools to inspect activity, compare vehicle states and document user-validated discoveries. It must not invent signal meanings, functions, confidence scores or automatic discoveries.

The receiver is independent of activity sessions. It must not be started, stopped or reconfigured by Signal Activity session controls. CAN interface preparation and network selection are automatic after initial setup. The only routine user-facing start/stop control should be the Signal Activity monitor.

### Signal Activity

The application supports separate `control` and `grid` investigation modes.

- Control mode supports observing ordinary background traffic, taking a baseline and then operating a control to reveal changes.
- Grid mode presents per-ID activity, supports reversible session-local display filters, and uses incremental saved-frame progress rather than rescanning the full session.
- Session filters and display exclusions must never delete or stop recording raw CAN frames.
- A message may contain multiple unrelated functions. Preserve message-level and field-level discoveries independently.

### Background-noise classification

Background-noise classification is reversible and self-correcting. Hidden or excluded bytes and bits must continue to be monitored. If a hidden signal changes from its established background value, automatically reinstate it in the main view and mark it as newly active. Exclusion is a display/classification state, never a capture filter or permanent suppression.

Do not mark an entire CAN message as noise when only selected bytes or bits are background noise. Preserve the ability to inspect, restore and manually validate individual fields.

### Manual discoveries

Discoveries are entered and validated by the user. Software may report factual measurements such as samples, values, transitions, counts and frame boundaries, but must not infer meanings or create semantic discoveries automatically.

## Data and migration safety

- Current application schema version is 23.
- Preserve all raw CAN frames, capture history and historical records.
- Keep every migration file required to upgrade existing databases. Do not delete, squash or rewrite historical migrations.
- Do not delete data merely because its former UI or analysis code has been retired.
- SocketCAN error frames must retain `is_error=1` and must not be catalogued as ordinary CAN messages.
- `scripts/export-dataset.sh` must use a consistent SQLite online-backup snapshot and include current manual activity/discovery records and retained historical records.
- Never commit live SQLite databases, raw CAN telemetry, backups, Wi-Fi credentials, NetworkManager profiles, SSH keys or other secrets.

## Raspberry Pi environment

- Hardware: Raspberry Pi 3, Debian 13 (Trixie), arm64.
- Go: 1.24.4; CGO enabled; SQLite driver `github.com/mattn/go-sqlite3` v1.14.24.
- Application: `/opt/can-intelligence`; HTTP port 8090; health endpoint `/api/health`.
- Database: `/var/lib/can-intelligence/can-intelligence.db`.
- Database backups: `/var/backups/can-intelligence`.
- The application service currently runs as root to manage and inspect host CAN interfaces and system services.

### HOME and VAN modes

GPIO26 selects the network mode: pull-up value `1` is HOME; `0` is VAN. An unreadable or unexpected GPIO value defaults to HOME.

- HOME mode is expected during home SSH development. NetworkManager manages `wlan0`; `vcan0` is prepared for virtual testing. The presence of `vcan0` is normal and is not evidence of a fault or disconnected CANable.
- VAN mode is used at the Transit. The Pi provides the MileagePi hotspot at `192.168.50.1/24` and uses the physical CAN interface. The known working HS-CAN bitrate is 125000 bit/s.
- Do not tell the user to switch to VAN mode, connect the physical CANable or investigate missing `can0` during ordinary home SSH work.
- Only diagnose physical Transit CAN/VAN operation when the user explicitly confirms they are at the vehicle and VAN mode is intended.

The CAN receiver must remain passive and receive-only. Never transmit CAN frames or use `cansend` on the vehicle network.

## Deployment and recovery safety

- Do not deploy, restart services, change live network configuration or modify the live database without explicit user approval.
- Before an approved deployment, verify repository state and target revision; back up the live executable and SQLite database; verify checksums; deploy; then verify service health and capture/session endpoints.
- A software rollback does not automatically imply a database rollback. Check schema compatibility before reverting an executable.
- The database backup/restore scripts in this clean repository must be validated on disposable databases before being used against the live Pi. Do not assume that committing a script means it has been tested on the target.
- Preserve existing automatic HOME/VAN selection and receive-only HS-CAN setup.

## User workflow preferences

- Prefer GitHub connector operations for repository changes rather than asking the user to paste long terminal commands.
- Use inspect-before-change, backups, explicit verification and conservative steps.
- Avoid heredocs and long multi-line shell paste blocks; the user's terminal has previously entered continuation prompts.
- Give one action per section with concise labels. Use British English.
- Never ask the user to test while driving.
