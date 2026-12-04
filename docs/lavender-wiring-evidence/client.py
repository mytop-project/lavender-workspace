import gi, time, sys
gi.require_version("Gio","2.0")
from gi.repository import Gio, GLib
c = Gio.bus_get_sync(Gio.BusType.SESSION, None)
def call(path, m, p=None, t=None):
    return c.call_sync("org.freedesktop.ScreenSaver", path, "org.freedesktop.ScreenSaver", m, p, t, Gio.DBusCallFlags.NONE, 5000, None)
def has():
    return c.call_sync("org.kde.Solid.PowerManagement.PolicyAgent","/org/kde/Solid/PowerManagement/PolicyAgent","org.freedesktop.DBus.Peer","Ping",None,None,Gio.DBusCallFlags.NONE,2000,None)
def hi():
    r = c.call_sync("org.freedesktop.PowerManagement","/org/freedesktop/PowerManagement/Inhibit","org.freedesktop.PowerManagement.Inhibit","HasInhibit",None,GLib.VariantType("(b)"),Gio.DBusCallFlags.NONE,2000,None)
    return r.unpack()[0]
print("active:", call("/ScreenSaver","GetActive",None,GLib.VariantType("(b)")).unpack())
print("has inhibit before:", hi())
k = call("/org/freedesktop/ScreenSaver","Inhibit",GLib.Variant("(ss)",("lavender-audit","test")),GLib.VariantType("(u)")).unpack()[0]
print("cookie:", k, "has inhibit while held:", hi())
call("/ScreenSaver","UnInhibit",GLib.Variant("(u)",(k,)))
print("has inhibit after UnInhibit:", hi())
k = call("/ScreenSaver","Inhibit",GLib.Variant("(ss)",("lavender-audit","drop-test")),GLib.VariantType("(u)")).unpack()[0]
print("held again:", hi())
