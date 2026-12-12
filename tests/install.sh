#!/bin/zsh
# Runs install.sh and uninstall.sh in a throw-away home folder, with launchctl, defaults
# and pbs replaced by stubs. Touches nothing real.
cd "${0:A:h}/.."
REPO=$PWD
T=$(mktemp -d); T=${T:A}; export T
S="$T/stub"; mkdir -p "$S"
for c in launchctl pbs; do
  print -r -- "#!/bin/sh
echo \"$c \$*\" >> \"\$T/calls\"" > "$S/$c"
done
cat > "$S/defaults" <<'STUB'
#!/bin/sh
echo "defaults $*" >> "$T/calls"
case $1 in
  export) /usr/bin/plutil -convert xml1 -o "$3" - <<'P'
{"NSServicesStatus":{"(null) - Undock - runWorkflowAsService":{"key_equivalent":"@~^e"},"other":{"key_equivalent":"x"}}}
P
  ;;
  import) cp "$3" "$T/imported.plist" ;;
esac
STUB
chmod +x "$S"/*

unset ZDOTDIR
export PATH="$S:/usr/bin:/bin:/usr/sbin:/sbin" UNDOCK_PBS="$S/pbs"
# Without the stubs the tests would change the real login items and shortcuts.
[[ $(command -v launchctl) == "$S/launchctl" && $(command -v defaults) == "$S/defaults" ]] ||
  { print "ABORT: stubs not active"; exit 2; }

pass=0 bad=0
check() { if eval "$2"; then print "ok    $1"; (( pass++ )); else print "FAIL  $1"; (( bad++ )); fi }
fresh() {   # new empty home with settings, so setup does not look at the real network
  export HOME="$T/home$1"; mkdir -p "$HOME/.config/undock"; print 'NAS_URLS=()' > "$HOME/.config/undock/config"
  rm -f "$T/calls" "$T/imported.plist"
}
W() { plutil -extract actions.0.action.ActionParameters.COMMAND_STRING raw "$HOME/Library/Services/Undock.workflow/Contents/document.wflow"; }
A() { plutil -extract ProgramArguments.0 raw "$HOME/Library/LaunchAgents/local.undock.reconnect.plist"; }
inst() { zsh "$REPO/install.sh" "$@" > "$T/out" 2>&1; }

fresh 1; inst
check "default folder is ~/.local/bin" '[[ -x $HOME/.local/bin/undock ]]'
check "Quick Action runs that command" '[[ "$(W)" == "\"$HOME/.local/bin/undock\" </dev/null >/dev/null 2>&1 &!" ]]'
check "agent runs that command" '[[ "$(A)" == "$HOME/.local/bin/undock" ]]'
check "agent loaded" 'grep -q "launchctl bootstrap" "$T/calls"'
check "shortcut written" 'grep -q "defaults write pbs NSServicesStatus" "$T/calls"'
check "PATH tip shown" 'grep -q "export PATH=\"$HOME/.local/bin:" "$T/out"'
check "no placeholder left" '! grep -rq @UNDOCK@ "$HOME/Library"'

fresh 2; mkdir -p "$HOME/bin" "$HOME/Library/LaunchAgents"
cp bin/undock "$HOME/bin/undock"
print '<plist><dict><key>ProgramArguments</key><array><string>/bin/zsh</string></array></dict></plist>' > "$HOME/Library/LaunchAgents/local.undock.reconnect.plist"
inst --bin "$T/my tools & more/bin"
D="$T/my tools & more/bin/undock"
check "old copy in ~/bin removed" '[[ ! -e $HOME/bin/undock ]] && grep -q "Removed the old copy" "$T/out"'
check "folder with space and & works" '[[ -x $D && "$(A)" == "$D" && "$(W)" == "\"$D\""* ]]'
check "files are valid" 'plutil -lint -s "$HOME/Library/LaunchAgents/local.undock.reconnect.plist" "$HOME/Library/Services/Undock.workflow/Contents/document.wflow"'

fresh 3; mkdir -p "$HOME/bin"; print '#!/bin/sh\necho mine' > "$HOME/bin/undock"
inst
check "someone else's ~/bin/undock is kept" 'grep -q mine "$HOME/bin/undock"'

fresh 4; inst --bin "$T/bad\$name"
check "unsafe folder name refused" 'grep -q "Please choose a folder" "$T/out" && [[ ! -e $T/bad\$name ]]'

fresh 5; inst --bin "$T/x" && mv "$T/out" "$T/out1"; inst --bin "$T/y"
check "reinstall elsewhere moves the command" '[[ ! -e $T/x/undock && -x $T/y/undock && "$(A)" == "$T/y/undock" ]]'

zsh "$REPO/uninstall.sh" > "$T/out" 2>&1
check "uninstall removes the command where it was" '[[ ! -e $T/y/undock ]]'
check "uninstall removes Quick Action and agent" '[[ ! -e $HOME/Library/Services/Undock.workflow && ! -e $HOME/Library/LaunchAgents/local.undock.reconnect.plist ]]'
check "uninstall removes only our shortcut" '[[ "$(plutil -extract NSServicesStatus.other.key_equivalent raw $T/imported.plist)" == x ]] && ! grep -q runWorkflowAsService "$T/imported.plist"'
check "settings kept" '[[ -e $HOME/.config/undock/config ]]'

print "\n$pass passed, $bad failed"
rm -rf "${T:?}"
(( bad == 0 ))
