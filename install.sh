#!/bin/zsh
# Install undock: script, Quick Action, the shortcut ctrl+opt+cmd+E and the reconnect agent.
# Run it at home with the NAS connected, so that both can be detected.
set -e
cd "${0:A:h}"

[[ $(uname) == Darwin ]] || { print "undock only runs on macOS."; exit 1; }

KEY='(null) - Undock - runWorkflowAsService'
PBS=/System/Library/CoreServices/pbs

mkdir -p "$HOME/bin" "$HOME/Library/Services"
install -m 755 bin/undock "$HOME/bin/undock"
ditto services/Undock.workflow "$HOME/Library/Services/Undock.workflow"

# @ = cmd, ~ = opt, ^ = ctrl
defaults write pbs NSServicesStatus -dict-add "\"$KEY\"" '{
  "enabled_context_menu" = 1; "enabled_services_menu" = 1; "key_equivalent" = "@~^e";
  "presentation_modes" = { ContextMenu = 1; ServicesMenu = 1; };
}'
$PBS -flush
$PBS -update

# Settings: detected on first install; "undock setup" adds more places and shares later.
CONFIG="$HOME/.config/undock/config"
if [[ ! -e $CONFIG ]]; then
  print "\nDetecting your home network, NAS shares and cloud apps …"
  "$HOME/bin/undock" setup
fi

# Background agent: runs on network change, when a drive is mounted, and every 5 minutes.
AGENT="$HOME/Library/LaunchAgents/local.undock.reconnect.plist"
mkdir -p "${AGENT:h}"
launchctl bootout "gui/$UID/local.undock.reconnect" 2>/dev/null || true
install -m 644 agent/local.undock.reconnect.plist "$AGENT"
launchctl bootstrap "gui/$UID" "$AGENT"

print "\nInstalled. Press ctrl+opt+cmd+E before unplugging the docking station."
print "Apps that are already open may need a restart to pick up the shortcut."
print "Settings: $CONFIG – run 'undock setup' at another place or after connecting another NAS share."
[[ ":$PATH:" == *":$HOME/bin:"* ]] || print "Tip: add ~/bin to your PATH to run 'undock' in Terminal."
