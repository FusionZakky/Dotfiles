"""Make HyprMod follow ii's live Material palette (colors.json) and reload when it changes."""
import json
import os
import sys
import time

import gi

gi.require_version("Gtk", "4.0")
from gi.repository import Gio, GLib, Gtk

PATH = os.path.expanduser("~/.local/state/quickshell/user/generated/colors.json")
TRACE = os.environ.get("HYPRMOD_TRACE") == "1"
_KEEP = []

# libadwaita / HyprMod colour name -> ii Material token
MAP = [
    ("window_bg_color", "background"), ("window_fg_color", "on_background"),
    ("view_bg_color", "background"), ("view_fg_color", "on_background"),
    ("headerbar_bg_color", "background"), ("headerbar_backdrop_color", "background"),
    ("headerbar_fg_color", "on_background"),
    ("accent_bg_color", "primary"), ("accent_fg_color", "on_primary"), ("accent_color", "primary"),
    ("hm_panel", "surface_container_low"),
    ("hm_chip", "secondary_container"), ("hm_chip_fg", "on_secondary_container"),
    ("hm_layer", "surface_container"),
    ("hm_subtext", "outline"),
]


def _lookup(data, name):
    parts = name.split("_")
    camel = parts[0] + "".join(p.capitalize() for p in parts[1:])
    for key in (name, camel, "m3" + camel[0].upper() + camel[1:]):
        v = data.get(key)
        if isinstance(v, str) and v.startswith("#"):
            return v
    return None


def _css():
    try:
        with open(PATH) as f:
            data = json.load(f)
    except Exception as exc:
        print("hyprmod ii colours: cannot read %s: %s" % (PATH, exc), file=sys.stderr)
        return ""
    lines, missing = [], []
    for name, token in MAP:
        v = _lookup(data, token)
        if v is None:
            missing.append(token)
        else:
            lines.append("@define-color %s %s;" % (name, v))
    if missing:
        print("hyprmod ii colours: tokens not found: " + ", ".join(sorted(set(missing))), file=sys.stderr)
    return "\n".join(lines) + "\n"


def install(display):
    provider = Gtk.CssProvider()
    state = {"css": None, "id": 0}

    def load():
        state["id"] = 0
        css = _css()
        if css != state["css"]:  # skip identical palettes: a restyle of every page is the expensive part
            state["css"] = css
            try:
                provider.load_from_string(css)
            except AttributeError:
                provider.load_from_data(css.encode())
            if TRACE:
                print("[trace %.3f] ii colours reloaded" % (time.monotonic() % 1000), file=sys.stderr)
        return False

    load()
    Gtk.StyleContext.add_provider_for_display(display, provider, Gtk.STYLE_PROVIDER_PRIORITY_USER + 100)

    def schedule(*_args):
        if state["id"]:
            GLib.source_remove(state["id"])
        state["id"] = GLib.timeout_add(60, load)

    try:
        mon = Gio.File.new_for_path(os.path.realpath(PATH)).monitor_file(Gio.FileMonitorFlags.NONE, None)
        mon.connect("changed", schedule)
        _KEEP.append(mon)
    except Exception as exc:
        print("hyprmod ii colours: not watching colors.json: %s" % exc, file=sys.stderr)
