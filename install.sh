#!/bin/zsh
# Install undock: script, Quick Action and the keyboard shortcut ctrl+opt+cmd+E.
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

print "Installed. Apps that are already open may need a restart to pick up ctrl+opt+cmd+E."
