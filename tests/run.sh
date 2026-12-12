#!/bin/zsh
# Runs bin/undock against simulated drives, NAS and network. Touches nothing real.
cd "${0:A:h}/.."
T=$(mktemp -d); export T
export HOME="$T/home"; mkdir -p "$HOME/.config/undock"
cat > "$HOME/.config/undock/config" <<'CFG'
HOME_ROUTER="aa:bb:cc:dd:ee:ff"
NAS_URLS=("smb://user@nas.test/SHARE")
CLOUD_APPS=("OneDrive" "Google Drive")
CFG
cat > "$T/stubs.zsh" <<'STUB'
call() { print -r -- "CALL $*" >> "$T/calls"; }
sleep() { :; }; lsof() { :; }; hdiutil() { :; }; ping() { :; }
tmutil() { [[ $1 == status ]] && { [[ $TM == 1 && ! -e $T/tmstop ]] && print "Running = 1;"; return 0; }; call tmutil $1; touch "$T/tmstop"; }
networksetup() { print "Hardware Port: Wi-Fi\nDevice: en0"; }
ifconfig() { print "lo0 en0 en3"; }
ipconfig() { case "$1 $2" in
  "getoption en0") [[ $WIFI == 0 ]] || print 10.0.0.1 ;;
  "getoption en3") [[ $WIRED == 1 ]] && print 10.0.0.1 ;;
  "getifaddr en0") [[ $WIFI == 0 ]] || print 10.0.0.2 ;; esac }
arp() { print "? (10.0.0.1) at ${MAC:-AA:BB:CC:DD:EE:FF} on en0"; }
curl() { [[ $NET == 0 ]] || print Success; }
nettop() { print ",bytes_in,bytes_out,\nx.1,9999999,0,\n,bytes_in,bytes_out,\nidle.2,10,10,"
  [[ $TRAFFIC == 1 && ! -e $T/quiet ]] && print "Google Drive.3,3000000,0,"; [[ $CLICK2 == Wait ]] && touch "$T/quiet"; return 0; }
mount() { [[ $USB == 0 || -e $T/ejected || ( $EJECTED == 1 && ! -e $T/remounted ) ]] || print -l "/dev/disk5s1 on /Volumes/Data (apfs, local)" "/dev/disk5s3 on /Volumes/Time Machine (apfs, local)"
  [[ $NAS == 0 || -e $T/nasgone ]] || print "//user@nas.test/SHARE on /Volumes/SHARE (smbfs, nodev)"
  [[ $EXTRA == 1 ]] && print -l "ftp://user@nas.test/ on /Volumes/nas.test (nfs, read-only)" "nas.test:/export on /Volumes/export (nfs)"
  return 0; }
diskutil() { case $1 in
  list) print "/dev/disk4 (external, physical):\n   1:  Apple_APFS Container disk5   2.0 TB   disk4s1" ;;
  mountDisk) call diskutil $*; touch "$T/remounted" ;;
  apfs) [[ $LOCKED == 1 ]] && print "   Name:   Time Machine (Case-sensitive)\n   FileVault:   Yes (Locked)"
         [[ $LOCKED == 0 ]] && print "   Name:   Time Machine (Case-sensitive)\n   FileVault:   Yes (Unlocked)" ;;
  info) print "   Part of Whole:   disk5\n   APFS Physical Store:   disk4s1" ;;
  eject) call diskutil $*; [[ $DISK != busy ]] && touch "$T/ejected" ;;
  unmount) call diskutil $*; [[ $NAS != busy ]] && touch "$T/nasgone" ;; esac }
nc() { return 0; }; pgrep() { [[ $APPS == 1 ]]; }; open() { call open $*; }
osascript() { call osascript mount ${@[-1]}; }
dialog() { call "DIALOG[$2] ${1//$'\n'/ | }"; case $1 in Where*) print -r -- "$CLICK" ;; *Still\ transferring*|*not\ connected*) print -r -- "$CLICK2" ;; *already\ ejected*) print -r -- "$CLICK3" ;; esac; }
popup() { call "POPUP[$2] ${1//$'\n'/ | }${3:+ <$3>}"; }
STUB

# The stubs go in right before the main part, where the first command runs.
# Without them the tests would eject real drives, so refuse to run.
awk '/^# =+ main$/{print "source \"$T/stubs.zsh\" || exit 99"; n++} {print} END{exit n != 1}' bin/undock > "$T/undock" &&
  [[ $(grep -c '^source "$T/stubs.zsh" || exit 99$' "$T/undock") == 1 ]] || { print "ABORT: stubs not active"; exit 2; }

pass=0 bad=0
S="$HOME/Library/Application Support/undock"
t() {   # t "name" "VAR=x ..." "args" "expected regex in calls" ["forbidden regex"]
  rm -f "$T"/{calls,ejected,nasgone,tmstop,quiet,remounted}; touch "$T/calls"
  env ${(z)2:-X=1} CLICK="$CLICK" CLICK2="$CLICK2" CLICK3="$CLICK3" zsh "$T/undock" ${=3} > "$T/out" 2>&1
  local all="$(cat "$T/calls" "$T/out")"
  if print -r -- "$all" | grep -qE -- "$4" && { [[ -z $5 ]] || ! print -r -- "$all" | grep -qE -- "$5"; }
  then print "ok    $1"; (( pass++ )); else print "FAIL  $1\n$all"; (( bad++ )); fi
}
state() { [[ $2 == yes ]] && x="-e" || x="! -e"; if eval "[[ $x \"$S/$1\" ]]"; then print "ok      state $1: $2"; (( pass++ )); else print "FAIL    state $1 should be: $2"; (( bad++ )); fi }

CLICK="Stay in Wi-Fi" t "stay ejects drives, keeps NAS" "" "" "Ejected /dev/disk4 \(Data, Time Machine\)" "unmount"
state away no
CLICK="" t "cancel changes nothing" "" "" "Cancelled" "CALL (diskutil|tmutil)"
CLICK="Leaving home" t "leave disconnects NAS and drives" "" "" "Ejected: Data, Time Machine \| Disconnected: SHARE \| +\| Safe to unplug and leave"
state away yes; state lock no
t "reconnect right after leaving keeps NAS off" "NAS=0 USB=0 APPS=1" "reconnect" "" "osascript mount"
state away yes
t "reconnect back at the dock connects NAS" "NAS=0 APPS=1" "reconnect" "osascript mount smb://user@nas.test/SHARE"
state away no
touch "$S/away"; t "foreign network: no NAS login, away ends" "MAC=11:11:11:11:11:11 NAS=0 USB=0 APPS=1" "reconnect" "" "osascript mount"
state away no
t "home again connects NAS without dock" "NAS=0 USB=0 APPS=1" "reconnect" "osascript mount"
t "NAS already connected: nothing to do" "APPS=1" "reconnect" "" "CALL"
t "offline" "NET=0 WIFI=0" "reconnect" "" "CALL open"
state online no
t "internet back starts cloud apps" "" "reconnect" "CALL open -gj -a Google Drive"
state online yes
t "still online: apps are not restarted" "" "reconnect" "" "CALL open"
CLICK2="" t "leave with transfer, cancel" "TRAFFIC=1" "leave" "Google Drive \(976 KB/s\)" "CALL diskutil"
CLICK2="Wait" t "leave with transfer, wait" "TRAFFIC=1" "leave" "Safe to unplug and leave"
CLICK2="Continue anyway" t "leave with transfer, continue" "TRAFFIC=1" "leave" "Safe to unplug and leave"
t "stay ignores transfers over Wi-Fi" "TRAFFIC=1" "stay" "Safe to unplug" "Still transferring"
CLICK2="" t "stay with dock network warns about transfers" "TRAFFIC=1 WIRED=1" "stay" "switches to Wi-Fi" "CALL diskutil"
CLICK2="" t "stay without Wi-Fi warns" "WIFI=0 WIRED=1" "stay" "cuts the internet" "CALL diskutil"
t "busy drive" "DISK=busy" "stay" "POPUP\[stop\] Do NOT unplug yet"
t "busy NAS" "NAS=busy" "leave" "do NOT leave yet.*NAS still in use: SHARE"
t "running backup is stopped first" "TM=1" "stay" "CALL tmutil stopbackup"
t "dry run" "TM=1" "-n leave" "would disconnect SHARE" "CALL"
rm -f "$S/away" "$S/online"; mkdir "$S/lock"; t "reconnect waits while undock works" "NAS=0" "reconnect" "" "CALL"
rmdir "$S/lock"

# not leaving after all
CLICK="Stay in Wi-Fi" t "result window offers Reconnect" "" "" "POPUP\[note\] .*Safe to unplug.*<offer>"
CLICK="Stay in Wi-Fi" t "docked: no reconnect question" "" "" "Where are you going" "already ejected"
touch "$S/away"; t "redock mounts drives and connects NAS" "EJECTED=1 NAS=0" "redock" "POPUP\[note\] Mounted: Data, Time Machine \| Connected: SHARE$"
state away no
t "redock says when Time Machine stays locked" "EJECTED=1 LOCKED=1 NAS=0" "redock" "Time Machine is encrypted and stays locked until you unplug"
t "unlocked volume is not reported as locked" "EJECTED=1 LOCKED=0 NAS=0" "redock" "Mounted: Data" "stays locked"
t "redock in a foreign network leaves the NAS alone" "EJECTED=1 NAS=0 MAC=11:11:11:11:11:11" "redock" "Mounted: Data" "osascript mount"
t "redock with everything connected" "" "redock" "Everything was already connected" "CALL diskutil"
t "redock dry run" "EJECTED=1 NAS=0" "-n redock" "would mount /dev/disk4" "CALL"
CLICK3="Reconnect" t "shortcut after ejecting offers Reconnect" "EJECTED=1 NAS=0" "" "POPUP\[note\] Mounted: Data" "Where are you going"
CLICK3="" t "shortcut after ejecting, cancel" "EJECTED=1" "" "Cancelled" "CALL diskutil"
CLICK3="Eject again" CLICK="Stay in Wi-Fi" t "shortcut after ejecting, eject again" "EJECTED=1" "" "Where are you going" "mountDisk"
touch "$S/away"; CLICK3="Reconnect" t "back in the room after leaving: Reconnect brings the NAS back" "NAS=0 USB=0" "" "POPUP\[note\] Connected: SHARE"
state away no

# setup
C="$HOME/.config/undock/config"
has() { if grep -qE -- "$2" "$C"; then print "ok      config: $1"; (( pass++ )); else print "FAIL    config: $1\n$(cat "$C")"; (( bad++ )); fi }
t "setup dry run saves nothing" "MAC=11:11:11:11:11:11" "setup -n" "Home routers: +aa:bb:cc:dd:ee:ff, 11:11:11:11:11:11"
has "unchanged after dry run" '^HOME_ROUTER="aa:bb'
t "setup at a second place adds its router" "MAC=11:11:11:11:11:11" "setup -y" "Saved"
has "both routers" "^HOME_ROUTERS=\('aa:bb:cc:dd:ee:ff' '11:11:11:11:11:11'\)$"
has "share kept" "^NAS_URLS=\('smb://user@nas.test/SHARE'\)$"
has "cloud apps kept" "^CLOUD_APPS=\('OneDrive' 'Google Drive'\)$"
[[ -e $C.bak ]] && { print "ok      backup of old settings"; (( pass++ )); } || { print "FAIL    no backup"; (( bad++ )); }
t "second place counts as home" "MAC=11:11:11:11:11:11 NAS=0 USB=0 APPS=1" "reconnect" "osascript mount smb://user@nas.test/SHARE"
rm -f "$C" "$C.bak"
t "first setup detects router and shares" "EXTRA=1" "setup -y" "Saved"
has "router" "^HOME_ROUTERS=\('aa:bb:cc:dd:ee:ff'\)$"
has "SMB and NFS shares, no FTP" "^NAS_URLS=\('smb://user@nas.test/SHARE' 'nfs://nas.test/export'\)$"
t "setup without network warns" "WIFI=0" "setup -n" "No router found"
print "\n$pass passed, $bad failed"
rm -rf "${T:?}"
(( bad == 0 ))
