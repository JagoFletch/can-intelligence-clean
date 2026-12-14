# Architecture

## System overview

CAN Intelligence runs on a Raspberry Pi 3 with Debian 13 (Trixie), arm64. The Go application serves HTTP on port 8090 and stores application data in SQLite.

## Runtime locations

- Application directory: `/opt/can-intelligence`
- Executable: `/opt/can-intelligence/can-intelligence`
- SQLite database: `/var/lib/can-intelligence/can-intelligence.db`
- HTTP listener: port `8090`
- Verified network mode: `/run/mileage-mode`
- Database backups: `/var/backups/can-intelligence`

The application runs as a systemd service. It currently runs as root because the web application manages and inspects host CAN interfaces and system services. Keep the service's filesystem access and privileged operations under review if the privilege model changes.

## Boot and network selection

The boot dependency chain is:

1. `mileage-network-select.service` reads GPIO26 with a pull-up. A value of `1` selects HOME; `0` selects VAN. An unreadable or unexpected value defaults to HOME.
2. `mileage-mode-publish.service` independently verifies the selected network mode and publishes it at `/run/mileage-mode`.
3. `mileage-can-interface-setup.service` prepares the appropriate CAN environment.
4. `can-intelligence.service` starts the application.

HOME mode returns `wlan0` to NetworkManager and connects to a saved home network. It prepares `vcan0` for development and safe virtual-CAN testing. During ordinary home SSH work, HOME mode and `vcan0` are expected.

VAN mode gives `wlan0` to the MileagePi hotspot, assigns `192.168.50.1/24`, and starts hostapd and dnsmasq. The physical CAN interface is prepared separately and must remain listen-only. The known working Transit HS-CAN configuration is 125000 bit/s. Do not infer that the physical interface is faulty merely because it is absent during HOME-mode work.

## CAN capture boundaries

The receiver is intended for passive observation. The application must not transmit CAN frames. CAN capture and interface setup are separate concerns: boot configures the selected environment, while Signal Activity is the routine user-facing monitor start/stop control.

## Application and data

The Go application uses `github.com/mattn/go-sqlite3` v1.14.24 with CGO enabled. Database schema migrations are versioned in `migrations*.go`; all historical migrations must be retained so existing databases can be upgraded. The current source snapshot uses schema version 23.

Signal Activity supports live investigation through control and grid sessions. Background-noise exclusions are reversible classifications, not capture filters: hidden bytes and bits continue to be observed and must reappear when their values change from their established background values.

## Odometer investigation

The current odometer implementation contains an experimental diagnostic read using DID `0x6180`. Treat it as experimental vehicle-specific functionality, not a general guarantee of compatibility.

## Hardware notes

The Raspberry Pi uses GPIO26 for HOME/VAN selection. An RTC is fitted on the I2C bus; the current working module is DS1307-compatible at address `0x68`. Review the live boot configuration before changing overlays or I2C settings.
