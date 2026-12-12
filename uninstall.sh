#!/bin/zsh
# Remove everything install.sh created, except the settings in ~/.config/undock.
set -e

KEY='(null) - Undock - runWorkflowAsService'
PBS=${UNDOCK_PBS:-/System/Library/CoreServices/pbs}   # UNDOCK_PBS is for the tests only
AGENT="${HOME:?}/Library/LaunchAgents/local.undock.reconnect.plist"
SERVICE="${HOME:?}/Library/Services/Undock.workflow"

# The agent knows where the command was installed; also look in the usual places.
cmds=()
if [[ -f $AGENT ]]; then cmds+=("$(plutil -extract ProgramArguments.0 raw "$AGENT" 2>/dev/null || true)"); fi
cmds+=("$HOME/.local/bin/undock" "$HOME/bin/undock")

launchctl bootout "gui/$UID/local.undock.reconnect" 2>/dev/null || true
rm -f "$AGENT"

for f in ${(u)cmds}; do
  # Only remove it if it really is undock.
  if [[ -f $f ]] && grep -q '^# undock – ' "$f"; then rm -f "$f"; print -r -- "Removed $f"; fi
done

rm -f "$SERVICE/Contents/Info.plist" "$SERVICE/Contents/document.wflow"
rmdir "$SERVICE/Contents" "$SERVICE" 2>/dev/null || true

# Remove only our own shortcut, keep all other service settings.
tmp=$(mktemp)
defaults export pbs "$tmp"
if plutil -remove "NSServicesStatus.$KEY" "$tmp" >/dev/null 2>&1; then
  defaults import pbs "$tmp"
fi
rm -f "$tmp"
$PBS -flush
$PBS -update

print "Uninstalled. Your settings are still in ~/.config/undock."
