#!/bin/zsh
# Install undock: the command, the Quick Action with the shortcut ctrl+opt+cmd+E and the
# reconnect agent. Run it at home with the NAS connected, so that both can be detected.
#
#   ./install.sh              puts the command in ~/.local/bin
#   ./install.sh --bin DIR    puts it in DIR instead, e.g. /usr/local/bin
set -e

[[ $(uname) == Darwin ]] || { print "undock only runs on macOS."; exit 1; }
(( EUID )) || { print "Run it as yourself, without sudo: undock is installed for one user."; exit 1; }

BIN="$HOME/.local/bin"
while (( $# )); do
  case $1 in
    --bin)   [[ -n $2 ]] || { print "--bin needs a folder."; exit 1; }; BIN=$2; shift 2 ;;
    --bin=*) BIN=${1#--bin=}; shift ;;
    *) sed -n '2,7p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
  esac
done
BIN=${BIN:a}            # absolute path, before changing the folder
cd "${0:A:h}"

# The path ends up inside a shell command of the Quick Action.
if [[ $BIN == *[\"\$\`\\]* ]]; then
  print -r -- "Please choose a folder without \" \$ \` or \\ in its name."; exit 1
fi
if ! mkdir -p "$BIN" 2>/dev/null || [[ ! -w $BIN ]]; then
  print -r -- "No permission to write to $BIN. Choose another folder, or make it yours first:"
  print -r -- "  sudo mkdir -p '$BIN' && sudo chown $USER '$BIN'"
  exit 1
fi

UNDOCK="$BIN/undock"
KEY='(null) - Undock - runWorkflowAsService'
PBS=${UNDOCK_PBS:-/System/Library/CoreServices/pbs}   # UNDOCK_PBS is for the tests only
SERVICE="$HOME/Library/Services/Undock.workflow"
AGENT="$HOME/Library/LaunchAgents/local.undock.reconnect.plist"
MARK='^# undock – '

# Write the path of the installed command into a copied file, escaped for XML.
fill() {
  local x=${UNDOCK//&/&amp;} s
  x=${x//</&lt;}; x=${x//>/&gt;}
  s=$(<"$1"); print -r -- "${s//@UNDOCK@/$x}" > "$1"
}

# Earlier versions lived in ~/bin, and a reinstall may use another folder:
# remove the old command, but only if it really is undock.
old=()
if [[ -f $AGENT ]]; then old+=("$(plutil -extract ProgramArguments.0 raw "$AGENT" 2>/dev/null || true)"); fi
old+=("$HOME/bin/undock" "$HOME/.local/bin/undock")
for f in ${(u)old}; do
  if [[ $f != "$UNDOCK" && -f $f ]] && grep -q "$MARK" "$f"; then
    rm -f "$f"; print -r -- "Removed the old copy in $f"
  fi
done

install -m 755 bin/undock "$UNDOCK"

mkdir -p "$SERVICE"
ditto services/Undock.workflow "$SERVICE"
fill "$SERVICE/Contents/document.wflow"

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
  "$UNDOCK" setup
fi

# Background agent: runs on network change, when a drive is mounted, and every 5 minutes.
mkdir -p "${AGENT:h}"
launchctl bootout "gui/$UID/local.undock.reconnect" 2>/dev/null || true
install -m 644 agent/local.undock.reconnect.plist "$AGENT"
fill "$AGENT"
plutil -lint -s "$AGENT"
launchctl bootstrap "gui/$UID" "$AGENT"

print -r -- ""
print -r -- "Installed $UNDOCK"
print -r -- "Press ctrl+opt+cmd+E before unplugging the docking station."
print -r -- "Apps that are already open may need a restart to pick up the shortcut."
print -r -- "Settings: $CONFIG – run 'undock setup' at another place or after connecting another NAS share."
if [[ ":$PATH:" != *":$BIN:"* ]]; then
  print -r -- ""
  print -r -- "To run 'undock' in Terminal too, add this line to ~/.zshrc (the shortcut works without it):"
  print -r -- "  export PATH=\"$BIN:\$PATH\""
fi
