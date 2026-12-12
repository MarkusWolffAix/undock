# undock

Leave the docking station on macOS without interrupting anything, and get everything
back on return. One keyboard shortcut: **ctrl+opt+cmd+E**.

No app, no dependencies: a zsh script, a Quick Action and a small background agent,
all using tools that ship with macOS.

## Three areas

| Area | Examples | When leaving it | When coming back |
|---|---|---|---|
| Docking station (USB) | external drives, Time Machine, disk images | ejected | mounted by macOS |
| Home network | NAS shares (SMB, NFS) | disconnected cleanly | connected by the agent |
| Internet | OneDrive, Google Drive, Dropbox … | waits for running transfers | apps resume; the agent starts them if needed |

## Two ways to leave

The shortcut asks where you are going:

- **Stay in Wi-Fi** – ejects the USB drives. NAS and internet are not touched. If the
  network runs over the cable of the docking station, it warns before cutting it.
- **Leaving home** – checks for running transfers first (wait, continue anyway or cancel),
  then disconnects the NAS and ejects the USB drives.

A running Time Machine backup is stopped and resumes the next time. Cancel or no answer
changes nothing. Wait for `Safe to unplug` before pulling the cable.

## Not leaving after all

Click **Reconnect** in the result window, or press the shortcut again: it notices that the
drives are already ejected and offers to reconnect. That mounts the drives again and, at
home, reconnects the NAS.

Encrypted volumes (an encrypted Time Machine disk, for example) stay locked after ejecting.
undock says so; unplug the cable and plug it in again, and macOS unlocks them. Disk images
are not reopened.

## Coming back

A small background agent runs when the network changes, when a drive is mounted, and
every 5 minutes:

- **At home**: connects the NAS. Home is recognised by the router's MAC address, so the
  login is never sent to a foreign network that happens to use the same name
  (`fritz.box`, `nas.local` …).
- **Internet back**: starts the cloud apps if they are not running.
- After **Leaving home** the NAS stays disconnected until the laptop has really left the
  network or is docked again.

## Install

Requirements: macOS with zsh (the default shell since macOS 10.15).

At home, connect your NAS shares in Finder (Go › Connect to Server) and let macOS save
the password in the keychain. Then:

```sh
git clone https://github.com/MarkusWolffAix/undock.git
cd undock
./install.sh
```

The installer puts `undock` in `~/.local/bin`, adds the Quick Action and the shortcut,
detects your home router, the connected NAS shares and installed cloud apps, and starts
the agent. No admin password is needed.

Another folder: `./install.sh --bin /usr/local/bin`. The Quick Action and the agent always
use the folder you chose. To type `undock` in Terminal, the folder must be in your `PATH`;
the installer tells you the line for `~/.zshrc` if it is not.

- Settings: `~/.config/undock/config` (plain text, edit freely)
- Log: `~/Library/Logs/undock.log`
- Second home, office or a new NAS share: connect it, then run `undock setup` there.
- The shortcut can be changed in System Settings › Keyboard › Keyboard Shortcuts ›
  Services › General › Undock.
- Remove everything with `./uninstall.sh` (keeps your settings).

## Command line

| Command | Effect |
|---|---|
| `undock` | ask, then stay or leave |
| `undock stay` / `undock leave` | without asking |
| `undock redock` | not leaving after all: mount the drives again, reconnect the NAS |
| `undock reconnect` | what the agent does |
| `undock setup` | remember this network as home, add the connected shares |
| `-n` | dry run, changes nothing |
| `-f` | force-eject busy drives (risk of data loss) |
| `-y` | `setup` without asking |

## Privacy

undock sends nothing anywhere. To find out whether the internet is reachable it loads
`http://captive.apple.com/hotspot-detect.html`, the same page macOS itself uses.
Passwords stay in the macOS keychain; the settings file only holds router MAC addresses,
share URLs (with user name) and app names.

## Tests

```sh
tests/run.sh        # undock itself, with simulated drives, NAS and network
tests/install.sh    # install and uninstall, in a throw-away home folder
```

Both refuse to run if the simulation is not active, so they never touch real drives or
settings.

## Known limits

- "Transferring" means more than 100 KB/s at that moment (`BUSY_KBPS` in the settings).
  Files a cloud app has queued but is not sending are not detected; they are sent when
  the internet is back.
- Only cloud apps that run as a normal app are restarted. iCloud Drive needs nothing.

## Contributing

Issues and pull requests are welcome. Please run both tests before sending a change,
and add a test for new behaviour.

## License

MIT – see [LICENSE](LICENSE). undock ejects drives and disconnects shares; it is
provided as is, without warranty of any kind. Keep backups.

---

Published by GURU Wisdom GmbH, Aachen – [Imprint](https://guru-wisdom.de/impressum)
