# Installation

This document describes the known deployment environment. The deployment templates and scripts are intended to make the setup reproducible; review the target Pi's current configuration before applying them.

## Supported baseline

- Raspberry Pi 3, 64-bit Raspberry Pi OS / Debian 13 (Trixie), arm64.
- Go 1.24.4, `CGO_ENABLED=1`.
- SQLite 3 and its development headers.
- CAN utilities, iproute2, NetworkManager, hostapd, dnsmasq, gpiod and systemd.
- Git and a C toolchain (`build-essential`).

The Go module pins `github.com/mattn/go-sqlite3` v1.14.24. Node.js is used by CI for browser JavaScript syntax and UI contract checks; it is not required to run the application on the Pi.

## Required packages

The known Pi package set includes `build-essential`, `ca-certificates`, `can-utils`, `curl`, `dnsmasq-base`, `git`, `golang-1.24`, `gpiod`, `hostapd`, `i2c-tools`, `iproute2`, `libsqlite3-dev`, `make`, `network-manager`, `pkg-config`, `sqlite3`, `systemd`, `usbutils`, `wget` and `kmod`.

Package versions are recorded in the project deployment notes; distribution security updates may move patch versions forward. Verify package availability and versions on the target Debian release rather than forcing old package versions.

## Build and test

From the repository root:

```sh
go test ./...
go test -race ./...
go vet ./...
go build ./...
```

Run the browser UI checks where Node.js is installed:

```sh
node --check <(awk '/^<script>$/ { inside=1; next } /^<\/script>$/ { inside=0 } inside' main.go)
node scripts/check-ui-contract.js
```

Build on the Raspberry Pi with CGO enabled for the target architecture. The SQLite driver requires a working C compiler and SQLite development headers.

## Installation layout

The established layout is:

- `/opt/can-intelligence` — application source and executable.
- `/var/lib/can-intelligence` — live SQLite database.
- `/var/backups/can-intelligence` — database backups and pre-restore safety copies.
- `/usr/local/sbin` — privileged network and CAN setup helpers.
- `/etc/systemd/system` — systemd units.
- `/etc/hostapd/hostapd.conf` — private hotspot configuration.
- `/etc/mileage-dnsmasq.conf` — hotspot DHCP configuration.

Do not place live databases, private Wi-Fi configuration, saved NetworkManager profiles, SSH keys or telemetry exports in Git.

## HOME and VAN modes

GPIO26 selects the network mode. HOME mode is the normal mode for home SSH development and uses `vcan0`. VAN mode is selected by the hardware switch for work at the Transit and uses the MileagePi access point and physical CAN adapter. Do not switch modes during an SSH test unless the user has explicitly confirmed that the Pi is at the vehicle and VAN mode is intended.

The CAN adapter must remain receive-only. Never use `cansend` or any other transmit path on the vehicle network.

## Service order

The intended boot order is network selection, verified mode publication, CAN interface preparation, then the CAN Intelligence application. The hostapd and DHCP services are started on demand in VAN mode. Verify each unit and its dependencies against the actual Pi before enabling or restarting services.

## Private hotspot configuration

Start from `deploy/config/hostapd.conf.example`, set a unique WPA2 passphrase, and install the resulting private file as `/etc/hostapd/hostapd.conf` owned by root with mode `0600`. Never commit the real passphrase.

## First start and verification

After installing files and building the executable, verify the selected mode, systemd unit status, application health endpoint and log output. Confirm that HOME mode exposes `vcan0` for development. Only perform physical CAN verification when the user explicitly confirms the Pi is at the Transit and VAN mode is selected.
