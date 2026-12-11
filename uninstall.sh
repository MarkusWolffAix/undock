#!/bin/zsh
# Remove everything install.sh created, except the settings in ~/.config/undock.
set -e

KEY='(null) - Undock - runWorkflowAsService'
PBS=/System/Library/CoreServices/pbs

launchctl bootout "gui/$UID/local.undock.reconnect" 2>/dev/null || true
rm -f "${HOME:?}/Library/LaunchAgents/local.undock.reconnect.plist"
rm -f "${HOME:?}/bin/undock"
rm -f "${HOME:?}/Library/Services/Undock.workflow/Contents/Info.plist" \
      "${HOME:?}/Library/Services/Undock.workflow/Contents/document.wflow"
rmdir "$HOME/Library/Services/Undock.workflow/Contents" "$HOME/Library/Services/Undock.workflow" 2>/dev/null || true

# Remove only our own shortcut, keep all other service settings.
tmp=$(mktemp)
defaults export pbs "$tmp"
if plutil -remove "NSServicesStatus.$KEY" "$tmp" >/dev/null 2>&1; then
  defaults import pbs "$tmp"
fi
rm -f "$tmp"
$PBS -flush
$PBS -update

print "Uninstalled."
