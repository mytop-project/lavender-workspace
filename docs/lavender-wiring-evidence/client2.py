import gi
gi.require_version("Gio","2.0")
from gi.repository import Gio, GLib
c = Gio.bus_get_sync(Gio.BusType.SESSION, None)
def pm(m,p=None,t=None,path="/org/freedesktop/PowerManagement/Inhibit",iface="org.freedesktop.PowerManagement.Inhibit",dest="org.freedesktop.PowerManagement"):
    return c.call_sync(dest,path,iface,m,p,t,Gio.DBusCallFlags.NONE,3000,None)
def listinh():
    try: return pm("ListInhibitions",None,None,"/org/kde/Solid/PowerManagement/PolicyAgent","org.kde.Solid.PowerManagement.PolicyAgent","org.kde.Solid.PowerManagement.PolicyAgent").unpack()
    except Exception as e: return str(e)[:150]
print("direct HasInhibit before:", pm("HasInhibit",None,GLib.VariantType("(b)")).unpack())
k = pm("Inhibit",GLib.Variant("(ss)",("lavender-audit","direct")),GLib.VariantType("(u)")).unpack()[0]
print("direct cookie", k, "HasInhibit:", pm("HasInhibit",None,GLib.VariantType("(b)")).unpack(), "policy list:", listinh())
pm("UnInhibit",GLib.Variant("(u)",(k,)))
print("after:", pm("HasInhibit",None,GLib.VariantType("(b)")).unpack())
s = c.call_sync("org.freedesktop.ScreenSaver","/ScreenSaver","org.freedesktop.ScreenSaver","Inhibit",GLib.Variant("(ss)",("lavender-audit","bridge")),GLib.VariantType("(u)"),Gio.DBusCallFlags.NONE,5000,None).unpack()[0]
print("bridge cookie", s, "HasInhibit:", pm("HasInhibit",None,GLib.VariantType("(b)")).unpack(), "policy list:", listinh())
