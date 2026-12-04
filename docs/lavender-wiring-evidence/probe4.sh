B="busctl --address=$DBUS_SESSION_BUS_ADDRESS --no-pager --timeout=5"
echo "--- time to shell ready (s since probe start; session started ~$SETTLE s earlier)"
for i in 1 2 3 4 5 6 7 8; do $B call org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell evaluateScript s 'print("ok")' >/dev/null 2>&1 && { echo "evaluateScript ok at +${i}s"; break; }; sleep 1; done
echo "--- KSplash waitforname alive?"; pgrep -af plasma_waitforname | cut -c1-120
echo "--- ALL wayland globals (public connection)"; wayland-info 2>&1 | grep -E "^interface" | sed -E "s/interface: '([^']*)', version: ([0-9]+).*/\1 v\2/" | tr '\n' ';'; echo
echo "--- kglobalacceld platform plugins"; ls /usr/lib64/qt6/plugins/org.kde.kglobalacceld.platforms /usr/lib64/qt6/plugins/kf6/org.kde.kglobalacceld.platforms 2>&1 | head; find /usr/lib64 -iname '*kglobalacceld*' -not -path '*/cmake/*' 2>/dev/null | head
echo "--- kded available modules"; ls /usr/lib64/qt6/plugins/kf6/kded | tr '\n' ' '; echo
echo "--- portal: settings read"
for k in color-scheme accent-color; do gdbus call --session --dest org.freedesktop.portal.Desktop --object-path /org/freedesktop/portal/desktop --method org.freedesktop.portal.Settings.Read org.freedesktop.appearance $k 2>&1 | head -2; done
echo "--- portal interfaces"; gdbus introspect --session --dest org.freedesktop.portal.Desktop --object-path /org/freedesktop/portal/desktop 2>&1 | grep -E "interface org.freedesktop.portal\.(ScreenCast|Screenshot|RemoteDesktop|FileChooser|Notification|OpenURI|Inhibit|Settings|Background|GlobalShortcuts|InputCapture|Secret|Account|Print|Wallpaper)" | tr '\n' ' '
echo; echo "--- portal backends picked (journal-less): portals.conf resolution"; ls /usr/lib/lavender/share/xdg-desktop-portal/ /usr/share/xdg-desktop-portal/ 2>&1 | head -20
echo "--- GlobalShortcuts portal"; gdbus call --session --dest org.freedesktop.portal.Desktop --object-path /org/freedesktop/portal/desktop --method org.freedesktop.DBus.Properties.Get org.freedesktop.portal.GlobalShortcuts version 2>&1 | head -2
echo "--- kscreen-doctor -o"; timeout 8 kscreen-doctor -o 2>&1 | head -8
echo "--- start powerdevil 15s (no input; host logind untouched except passive reads)"
( timeout 15 /usr/libexec/org_kde_powerdevil > $RUN_DIR/powerdevil.log 2>&1; echo "exit=$?" >> $RUN_DIR/powerdevil.log ) &
echo "--- start kscreen osd service / krunner / ksystemstats via activation"
$B call org.kde.krunner /App org.kde.krunner.App query s "calc" >/dev/null 2>&1; 
sleep 1; $B list --acquired 2>/dev/null | awk '{print $1}' | grep -E 'krunner|ksystemstats|kscreen|osd|PowerMan' | tr '\n' ' '; echo
echo "--- OSD"; $B introspect org.kde.plasmashell /org/kde/osdService 2>&1 | head -12
echo "--- plasmashell global accel registrations"; $B introspect org.kde.plasmashell / 2>&1 | head -5
sleep 10
echo "--- powerdevil log"; grep -v -E '^$' $RUN_DIR/powerdevil.log | cut -c1-230 | head -30
echo "--- names after"; $B list --acquired 2>/dev/null | awk 'NR>1{print $1}' | grep -v '^:' | tr '\n' ' '
