B="busctl --address=$DBUS_SESSION_BUS_ADDRESS --no-pager --timeout=5"
mine() { for p in $(pgrep -f "$1" 2>/dev/null); do tr '\0' '\n' </proc/$p/environ 2>/dev/null | grep -qx "XDG_RUNTIME_DIR=$XDG_RUNTIME_DIR" && echo "$p $(ps -o args= -p $p | cut -c1-90)"; done 2>/dev/null; }
echo "--- versions"; rpm -q lavender-session mytop-compositor lavender-shell kscreen libkscreen
$B list --acquired 2>/dev/null | awk 'NR>1{print $1}' | grep -v '^:' | sort > $RUN_DIR/acq.txt; $B list 2>/dev/null | awk 'NR>1{print $1}' | grep -v '^:' | sort > $RUN_DIR/all.txt
echo "--- names"
for n in org.kde.plasmashell org.kde.kglobalaccel org.kde.KWin org.freedesktop.ScreenSaver org.kde.screensaver org.kde.Solid.PowerManagement org.kde.krunner org.kde.StatusNotifierWatcher org.freedesktop.Notifications org.freedesktop.portal.Desktop org.kde.kded6 org.kde.kdeconnect org.freedesktop.secrets org.kde.polkit-kde-authentication-agent-1 org.kde.KSplash org.kde.klipper org.kde.osdService org.kde.kscreen org.kde.LogoutPrompt org.kde.Shutdown org.kde.keyboard org.kde.kcminit org.kde.ksmserver org.freedesktop.login1 org.kde.KWin.TabletModeManager; do grep -qx $n $RUN_DIR/acq.txt && echo "UP   $n" || { grep -qx $n $RUN_DIR/all.txt && echo "act  $n" || echo "NONE $n"; }; done
echo "--- globals"; wayland-info 2>&1 | grep -E "^interface" | sed -E "s/interface: '([^']*)'.*version: *([0-9]+).*/\1 v\2/" | tr '\n' ';'; echo
echo "--- who owns kglobalaccel / KWin / ScreenSaver"; for n in org.kde.kglobalaccel org.kde.KWin org.freedesktop.ScreenSaver; do $B status $n 2>&1 | grep -E "^(PID|Comm|Name)" | tr '\n' ' '; echo; done
echo "--- kglobalaccel components"; $B call org.kde.kglobalaccel /kglobalaccel org.kde.KGlobalAccel allComponents 2>&1 | cut -c1-300
echo "--- tablet mode"; $B introspect org.kde.KWin /org/kde/KWin 2>&1 | head -3; $B get-property org.kde.KWin /org/kde/KWin org.kde.KWin.TabletModeManager tabletModeAvailable 2>&1 | head -2
echo "--- processes in this run"; mine "kglobalacc"; mine "mytop-compositor"; mine "lavender/bin"; mine powerdevil; mine polkit
echo "--- kscreen-doctor"; timeout 8 kscreen-doctor -o 2>&1 | head -6
echo "--- portal interfaces"; gdbus introspect --session --dest org.freedesktop.portal.Desktop --object-path /org/freedesktop/portal/desktop 2>&1 | grep -oE "interface org.freedesktop.portal\.[A-Za-z]+" | sed 's/interface org.freedesktop.portal.//' | tr '\n' ' '
echo; echo "--- leaks in HOME"; ls -A $HOME | tr '\n' ' '
