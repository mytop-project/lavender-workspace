B="busctl --address=$DBUS_SESSION_BUS_ADDRESS --no-pager --timeout=5"
echo "--- audio (host sockets linked read-only use)"; timeout 5 wpctl status 2>&1 | head -12; timeout 5 pactl info 2>&1 | head -3
echo "--- tray / applets via script"
$B call org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell evaluateScript s 'var o=[];panels().forEach(function(p){p.widgetIds.forEach(function(i){var w=p.widgetById(i);o.push(w.type);if(w.type=="org.kde.plasma.systemtray"){w.currentConfigGroup=["General"];o.push("  tray extra="+w.readConfig("extraItems","")+" known="+w.readConfig("knownItems","")+" hidden="+w.readConfig("hiddenItems","")+" shown="+w.readConfig("shownItems",""))}})});print(o.join("\n"))' 2>&1 | head -12
echo "--- systemtray ids"; $B get-property org.kde.StatusNotifierWatcher /StatusNotifierWatcher org.kde.StatusNotifierWatcher RegisteredStatusNotifierItems 2>&1; $B get-property org.kde.StatusNotifierWatcher /StatusNotifierWatcher org.kde.StatusNotifierWatcher IsStatusNotifierHostRegistered 2>&1
echo "--- start background apps likely in tray: kdeconnect indicator, discover notifier, xembedsniproxy"
( timeout 12 kdeconnect-indicator >$RUN_DIR/ind.log 2>&1 & timeout 12 plasma-discover-notifier >$RUN_DIR/disc.log 2>&1 & timeout 12 xembedsniproxy >$RUN_DIR/xsni.log 2>&1 & ) ; sleep 8
$B get-property org.kde.StatusNotifierWatcher /StatusNotifierWatcher org.kde.StatusNotifierWatcher RegisteredStatusNotifierItems 2>&1
for f in ind disc xsni; do echo "## $f"; head -5 $RUN_DIR/$f.log | cut -c1-200; done
echo "--- bluedevil / nm reachability (read-only)"; $B call org.kde.plasmanetworkmanagement /org/kde/plasmanetworkmanagement org.kde.plasmanetworkmanagement 2>&1 | head -2
timeout 6 bluedevil-sendfile --help 2>&1 | head -1; timeout 5 busctl --system --no-pager --timeout=3 status org.bluez 2>&1 | head -2; timeout 5 busctl --system --no-pager --timeout=3 status org.freedesktop.NetworkManager 2>&1 | head -2; timeout 5 busctl --system --no-pager --timeout=3 status org.freedesktop.login1 2>&1 | head -2
echo "--- shell crash / log"; sleep 3
echo "--- config files written"; find $HOME/.local/share/lavender -type f | sed "s|$HOME/||" | head -40
echo "--- appletsrc"; cat $HOME/.local/share/lavender/nested/config/plasma-org.kde.plasma.desktop-appletsrc 2>/dev/null | grep -E "^\[|plugin=|immutability" | head -40
echo "--- stock config untouched? files in real ~/.config modified in last 3 min"; find /home/rootless/.config /home/rootless/.local/share -maxdepth 2 -mmin -3 2>/dev/null | head -5
