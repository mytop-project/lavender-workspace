import gi, sys
gi.require_version("Gtk","3.0"); gi.require_version("Gdk","3.0")
from gi.repository import Gtk, Gdk, GLib
w = Gtk.Window(title="clip-owner"); w.show_all()
cb = Gtk.Clipboard.get(Gdk.SELECTION_CLIPBOARD)
cb.set_text("lavender-foreign-selection", -1); cb.store()
GLib.timeout_add_seconds(6, Gtk.main_quit); Gtk.main()
