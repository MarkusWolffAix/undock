# undock

Leave the docking station on macOS without interrupting anything, and get everything
back on return. One keyboard shortcut: **ctrl+opt+cmd+E**.

## Three areas

| Area | Examples | When leaving it | When coming back |
|---|---|---|---|
| Docking station (USB) | external drives, Time Machine | ejected | mounted by macOS |
| Home Wi-Fi | NAS | disconnected cleanly | connected by the agent |
| Internet | OneDrive, Google Drive | waits for running transfers | apps resume; the agent starts them if needed |

## Two ways to leave

The shortcut asks where you are going:

- **Stay in Wi-Fi** – ejects the USB drives. NAS and internet are not touched. If the
  network runs over the cable of the docking station, it warns before cutting it.
- **Leaving home** – checks for running transfers first (wait, continue anyway or cancel),
  then disconnects the NAS and ejects the USB drives.

A running Time Machine backup is stopped and resumes the next time. Cancel or no answer
changes nothing. Wait for `Safe to unplug` before pulling the cable.

## Coming back

A small background agent runs when the network changes, when a drive is mounted, and
every 5 minutes:

- **At home**: connects the NAS. Home is recognised by the router's MAC address, so the
  login is never sent to a foreign network that also has a `fritz.box`.
- **Internet back**: starts OneDrive and Google Drive if they are not running.
- After **Leaving home** the NAS stays disconnected until the laptop has really left the
  network or is docked again.

## Install

Run at home, with the NAS connected, so router and share are detected:

```sh
./install.sh
```

Settings are in `~/.config/undock/config`, the log in `~/Library/Logs/undock.log`.
The NAS password must be in the macOS keychain. Remove everything with `./uninstall.sh`.

## Command line

| Command | Effect |
|---|---|
| `undock` | ask, then stay or leave |
| `undock stay` / `undock leave` | without asking |
| `undock reconnect` | what the agent does |
| `-n` | dry run, changes nothing |
| `-f` | force-eject busy drives (risk of data loss) |

## Tests

```sh
tests/run.sh
```

Uses simulated drives, NAS and network, and refuses to run without the simulation.

## Known limits

- "Transferring" means more than 100 KB/s at that moment. Files a cloud app has queued but
  is not sending are not detected; they are sent when the internet is back.
- `undock -f` has not been tested on real hardware.
