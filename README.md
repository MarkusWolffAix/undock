# undock

Safely eject external drives on macOS before unplugging a laptop from its docking
station, with one keyboard shortcut: **ctrl+opt+cmd+E**.

## What it does

1. Stops a running Time Machine backup (it resumes the next time the drive is connected).
2. Detaches mounted disk images.
3. Ejects all external physical drives, with up to three attempts.
4. Shows a window with the result: `Safe to unplug` or `Do NOT unplug yet`.

Network shares stay connected. If one is mounted, the window offers
**Disconnect NAS too**, for when you leave the house.

## Install

```sh
./install.sh
```

This copies `bin/undock` to `~/bin`, the Quick Action to `~/Library/Services`, and
assigns the shortcut. It overwrites an existing installation. Apps that are already
open may need a restart before they react to the shortcut.

To remove everything again:

```sh
./uninstall.sh
```

## Command line

| Command | Effect |
|---|---|
| `undock` | eject everything |
| `undock -n` | dry run, ejects nothing |
| `undock -f` | force-eject busy drives (risk of data loss) |
| `undock -h` | help |

`~/bin` must be in your `PATH` for this. The shortcut works without it.

## Files

| Path | Purpose |
|---|---|
| `bin/undock` | the script with all the logic |
| `services/Undock.workflow` | Quick Action that runs the script |
| `install.sh`, `uninstall.sh` | set up and remove |

## Known limits

- `undock -f` and stopping a running backup have not been tested on real hardware yet.
