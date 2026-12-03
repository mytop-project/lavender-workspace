B="busctl --address=$DBUS_SESSION_BUS_ADDRESS --no-pager --timeout=5"
$B list --acquired 2>/dev/null | awk 'NR>1{print $1}' | grep -v '^:' | sort > $RUN_DIR/names.txt
has() { grep -qx "$1" $RUN_DIR/names.txt && echo "UP   $1" || { $B list 2>/dev/null | awk '{print $1}' | grep -qx "$1" && echo "act  $1 (activatable only)" || echo "NONE $1"; }; }
echo "--- named services"
for n in org.kde.plasmashell org.kde.StatusNotifierWatcher org.kde.kglobalaccel org.kde.KWin org.freedesktop.ScreenSaver org.kde.screensaver org.kde.krunner org.kde.osdService org.kde.Solid.PowerManagement org.freedesktop.PowerManagement org.kde.KScreen org.kde.kscreen org.freedesktop.Notifications org.kde.kded6 org.freedesktop.portal.Desktop org.kde.ActivityManager org.kde.kwalletd6 org.freedesktop.secrets org.kde.kdeconnect org.kde.polkit-kde-authentication-agent-1 org.kde.keyboard org.kde.Shutdown org.kde.LogoutPrompt org.kde.KSplash org.kde.StatusNotifierHost-1 org.kde.plasma.dataengine.notifications org.kde.JobViewServer org.kde.kcmshell_kscreen org.kde.NightTime org.kde.ksystemstats1 org.kde.krdpserver org.kde.klipper org.kde.baloo org.freedesktop.FileManager1 org.kde.plasma.browser_integration org.kde.discover.notifier; do has $n; done
echo "--- all acquired names"; tr '\n' ' ' < $RUN_DIR/names.txt; echo
echo "--- kded modules"; $B call org.kde.kded6 /kded org.kde.kded6 loadedModules 2>&1 | cut -c1-900
echo "--- tray items"; $B get-property org.kde.StatusNotifierWatcher /StatusNotifierWatcher org.kde.StatusNotifierWatcher RegisteredStatusNotifierItems 2>&1 | head -3
echo "--- notifications: Notify via busctl"
$B call org.freedesktop.Notifications /org/freedesktop/Notifications org.freedesktop.Notifications Notify susssasa\{sv\}i "lavender-audit" 0 "" "Lavender audit" "notification test, ignore" 0 0 5000 2>&1 | head -2
$B call org.freedesktop.Notifications /org/freedesktop/Notifications org.freedesktop.Notifications GetServerInformation 2>&1 | head -2
echo "--- kglobalaccel"; $B call org.kde.kglobalaccel /kglobalaccel org.kde.KGlobalAccel allComponents 2>&1 | head -2
echo "--- krunner call"; $B call org.kde.krunner /App org.kde.krunner.App display 2>&1 | head -2
echo "--- launcher menu call"; $B call org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell activateLauncherMenu 2>&1 | head -2
echo "--- logout prompt / shutdown"; $B introspect org.kde.LogoutPrompt /LogoutPrompt 2>&1 | head -5
echo "--- autostart candidates (OnlyShowIn matches KDE or unrestricted, no NotShowIn KDE)"
for f in /etc/xdg/autostart/*.desktop /usr/lib/lavender/etc/xdg/autostart/*.desktop; do [ -f "$f" ] || continue; o=$(grep -E '^OnlyShowIn=' $f | cut -d= -f2); n=$(grep -E '^NotShowIn=' $f | cut -d= -f2); e=$(grep -E '^Exec=' $f | head -1 | cut -d= -f2 | cut -c1-60); h=$(grep -E '^(Hidden|X-GNOME-Autostart-enabled)=' $f | tr '\n' ' '); echo "$(basename $f) only=[$o] not=[$n] $h exec=$e"; done
echo "--- apps (12s each, parallel)"
mkdir -p $RUN_DIR/apps
for a in konsole dolphin kate gwenview okular ark kcalc systemsettings kinfocenter spectacle plasma-discover plasma-systemmonitor kwalletmanager5 "kcmshell6 kcm_kscreen" "kcmshell6 kcm_bluetooth" "kcmshell6 kcm_networkmanagement" "kcmshell6 kcm_pulseaudio" "kcmshell6 kcm_powerdevilprofilesconfig" "kcmshell6 kcm_keys" "kcmshell6 kcm_colors" "kcmshell6 kcm_mouse" "kcmshell6 kcm_notifications" "kdeconnect-app" "plasma-welcome"; do
  n=$(echo $a | tr ' /' '__'); ( timeout 14 $a > $RUN_DIR/apps/$n.log 2>&1; echo "exit=$?" >> $RUN_DIR/apps/$n.log ) &
  sleep 0.3
done
sleep 16
for f in $RUN_DIR/apps/*.log; do echo "## $(basename $f .log): $(tail -1 $f)"; grep -v -E '^exit=|^$' $f | grep -i -E 'error|fail|cannot|could not|warn|not found|unable|missing|kwin|assert|abort|crash' | sort -u | head -6 | cut -c1-220; done
