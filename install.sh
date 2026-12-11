#!/bin/zsh
# Install undock: script, Quick Action, the shortcut ctrl+opt+cmd+E and the reconnect agent.
# Run it at home with the NAS connected, so that both can be detected.
set -e
cd "${0:A:h}"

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

# Settings: created once, never overwritten.
CONFIG="$HOME/.config/undock/config"
if [[ ! -e $CONFIG ]]; then
  router="" mac=""
  for i in ${(f)"$(ifconfig -l | tr ' ' '\n' | grep '^en')"}; do
    router=$(ipconfig getoption "$i" router 2>/dev/null) || true
    [[ -n $router ]] && break
  done
  if [[ -n $router ]]; then
    ping -c 1 -t 1 "$router" >/dev/null 2>&1 || true
    mac=$(arp -n "$router" 2>/dev/null | awk '$4 ~ /:/ {print tolower($4); exit}')
  fi
  apps=()
  for a in "OneDrive" "Google Drive"; do [[ -d "/Applications/$a.app" ]] && apps+=("\"$a\""); done
  mkdir -p "${CONFIG:h}"
  {
    print '# undock settings'
    print '# MAC address of the router at home. The NAS is only connected behind this router.'
    print -r -- "HOME_ROUTER=\"$mac\""
    print '# Shares to connect at home. Passwords stay in the macOS keychain.'
    print 'NAS_URLS=('
    mount | sed -nE 's|^(//.*) on .* \(smbfs.*$|  "smb:\1"|p'
    print ')'
    print '# Apps that must run once the internet is back.'
    print -r -- "CLOUD_APPS=($apps)"
  } > "$CONFIG"
  chmod 600 "$CONFIG"
fi

# Background agent: runs on network change, when a drive is mounted, and every 5 minutes.
AGENT="$HOME/Library/LaunchAgents/local.undock.reconnect.plist"
mkdir -p "${AGENT:h}"
launchctl bootout "gui/$UID/local.undock.reconnect" 2>/dev/null || true
install -m 644 agent/local.undock.reconnect.plist "$AGENT"
launchctl bootstrap "gui/$UID" "$AGENT"

print "Settings: $CONFIG"
print "Installed. Apps that are already open may need a restart to pick up ctrl+opt+cmd+E."
