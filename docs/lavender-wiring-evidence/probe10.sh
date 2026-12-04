B="busctl --address=$DBUS_SESSION_BUS_ADDRESS --no-pager --timeout=5"
echo "--- start power (nested opt-in) via repo autostart"; MYTOP_LAVENDER_NESTED=1 LAVENDER_AUTOSTART_POWER=1 sh /tmp/lavproto3/mytop-lavender-autostart 2>&1 | grep -c power
sleep 6
sleep 1; echo "--- after the client exited without UnInhibit:"; python3 - <<PY
import gi
gi.require_version("Gio","2.0")
from gi.repository import Gio, GLib
c=Gio.bus_get_sync(Gio.BusType.SESSION,None)
r=c.call_sync("org.freedesktop.PowerManagement","/org/freedesktop/PowerManagement/Inhibit","org.freedesktop.PowerManagement.Inhibit","HasInhibit",None,GLib.VariantType("(b)"),Gio.DBusCallFlags.NONE,2000,None)
print("has inhibit:", r.unpack()[0])
PY
echo "--- clipboard (klipper) with foot as selection owner"
$B call org.kde.klipper /klipper org.kde.klipper.klipper getClipboardHistoryItem i 0 2>&1 | head -2
$B call org.kde.klipper /klipper org.kde.klipper.klipper setClipboardContents s "lavender-clip-test" 2>&1 | head -1
$B call org.kde.klipper /klipper org.kde.klipper.klipper getClipboardContents 2>&1 | head -1
$B call org.kde.klipper /klipper org.kde.klipper.klipper getClipboardHistoryMenu 2>&1 | head -1
echo "--- kcmshell6 list kwin items (still listed?)"; kcmshell6 --list 2>/dev/null | grep -c -i kwin
echo "--- foot text-input"; true
