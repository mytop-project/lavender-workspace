B="busctl --address=$DBUS_SESSION_BUS_ADDRESS --no-pager --timeout=5"
mine() { for p in $(pgrep -f "$1"); do tr '\0' '\n' </proc/$p/environ 2>/dev/null | grep -qx "XDG_RUNTIME_DIR=$XDG_RUNTIME_DIR" && echo "$p $(ps -o args= -p $p | cut -c1-90)"; done; }
echo "--- XDG_DATA_DIRS in this env: $XDG_DATA_DIRS"
echo "--- KSplash waitforname (this run only)"; mine "plasma_waitforname"
echo "--- run autostart prototype"; MYTOP_LAVENDER_NESTED=1 LAVENDER_AUTOSTART_POWER=1 sh /tmp/lavproto/lavender-autostart 2>&1 | head -20
sleep 8
echo "--- names"; $B list --acquired 2>/dev/null | awk 'NR>1{print $1}' | grep -v '^:' | grep -E 'PowerManagement|ScreenBrightness|kaccess|kappmenu|StatusNotifierHost|krunner' | tr '\n' ' '; echo
echo "--- this run's helpers"; for n in org_kde_powerdevil kaccess gmenudbusmenuproxy xembedsniproxy kdeconnectd; do mine "$n"; done
