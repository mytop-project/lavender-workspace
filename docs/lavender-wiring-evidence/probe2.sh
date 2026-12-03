B="busctl --address=$DBUS_SESSION_BUS_ADDRESS --no-pager --timeout=5"
echo "--- env of plasmashell"; for p in $(pgrep -f 'lavender/bin/plasmashell'); do tr '\0' '\n' < /proc/$p/environ | grep -E '^(XDG_|WAYLAND|DISPLAY|QT_|LAVENDER|MYTOP|HOME|PATH|KDE|DESKTOP|DBUS|PLASMA)' | sed 's/DBUS_SESSION_BUS_ADDRESS=.*/DBUS_SESSION_BUS_ADDRESS=<private>/'; done
echo "--- bus names (all, with owners)"; $B list 2>&1 | awk '{print $1, $NF=="" ? "" : $0}' | cut -d' ' -f1 | grep -v '^:' | tr '\n' ' '
echo; echo "--- key names present?"
for n in org.kde.plasmashell org.kde.StatusNotifierWatcher org.kde.kglobalaccel org.kde.KWin org.freedesktop.ScreenSaver org.kde.screensaver org.kde.krunner org.kde.osdService org.kde.Solid.PowerManagement org.freedesktop.PowerManagement org.kde.KScreen org.kde.kscreen org.freedesktop.Notifications org.kde.KWinWrapper org.kde.kded6 org.freedesktop.portal.Desktop org.kde.ActivityManager org.kde.kwalletd6 org.freedesktop.secrets org.kde.kdeconnect org.kde.polkit-kde-authentication-agent-1 org.kde.keyboard org.kde.KCMHelper org.kde.Solid.PowerManagement.PolicyAgent org.freedesktop.login1 org.freedesktop.UPower org.bluez org.freedesktop.NetworkManager; do
  if $B status $n >/dev/null 2>&1; then echo "UP   $n"; else echo "none $n"; fi; done
echo "--- ext-run: system bus reachable?"; busctl --system --no-pager --timeout=3 list 2>&1 | head -3
echo "--- kded loaded modules"; $B call org.kde.kded6 /kded org.kde.kded6 loadedModules 2>&1 | head -3
echo "--- kded modules list"; $B call org.kde.kded6 /kded org.kde.kded6 loadedModules 2>&1 | tr ' ' '\n' | head -0
echo "--- plasmashell dump"
$B call org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell evaluateScript s 'var out=[]; panels().forEach(function(p){out.push("panel "+p.location+" screen="+p.screen+" widgets="+p.widgetIds.map(function(i){return p.widgetById(i).type}).join(","))}); desktops().forEach(function(d){out.push("desktop screen="+d.screen+" widgets="+d.widgetIds.map(function(i){return d.widgetById(i).type}).join(","))}); print(out.join("\n"))' 2>&1 | head -30
echo "--- wayland-info (nested, public connection) key globals"; wayland-info 2>&1 | grep -E "^interface" | sed "s/,.*//" | tr '\n' ' '
echo; echo "--- processes in session"; ps -eo pid,ppid,etime,stat,args | grep -E "lavender|kded6|krunner|kactivity|kglobalaccel|kscreen|powerdevil|bluedevil|nm-applet|polkit|ksecretd|kwalletd|xdg-desktop|kdeconnect|baloo|ksystemstats|kcminit|pipewire|wireplumber|xwayland" | grep -v grep | cut -c1-150
