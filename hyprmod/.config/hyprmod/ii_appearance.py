"""Wallpaper, colour scheme, light/dark and bar controls for the HyprMod Quick tab.
Same actions as the ii settings Quick page: edits ~/.config/illogical-impulse/config.json
and runs ii's switchwall.sh. Set HYPRMOD_TRACE=1 to print timings."""
import glob
import json
import os
import shutil
import sys
import threading
import time

import gi

gi.require_version("Gtk", "4.0")
gi.require_version("Gdk", "4.0")
gi.require_version("Adw", "1")
gi.require_version("GdkPixbuf", "2.0")
from gi.repository import Adw, Gdk, GdkPixbuf, Gio, GLib, Gtk

CFG = os.path.expanduser("~/.config/illogical-impulse/config.json")
II = os.path.expanduser("~/.config/quickshell/ii")
TRACE = os.environ.get("HYPRMOD_TRACE") == "1"
_KEEP = []
_lock = threading.Lock()
_own = {"mtime": None}

SCHEMES = [
    ("auto", "Auto"), ("scheme-content", "Content"), ("scheme-expressive", "Expressive"),
    ("scheme-fidelity", "Fidelity"), ("scheme-fruit-salad", "Fruit Salad"),
    ("scheme-monochrome", "Monochrome"), ("scheme-neutral", "Neutral"),
    ("scheme-rainbow", "Rainbow"), ("scheme-tonal-spot", "Tonal Spot"),
]
POSITIONS = [
    (0, "Top", "go-up-symbolic"), (2, "Left", "go-previous-symbolic"),
    (1, "Bottom", "go-down-symbolic"), (3, "Right", "go-next-symbolic"),
]
STYLES = [(0, "Hug", None), (1, "Float", None), (2, "Rect", None)]
ROUNDING = [(0, "No", None), (1, "Yes", None), (2, "When not fullscreen", None)]


def log(msg):
    print("hyprmod appearance: " + msg, file=sys.stderr)


def trace(msg):
    if TRACE:
        print("[trace %.3f] %s" % (time.monotonic() % 1000, msg), file=sys.stderr)


def load_cfg():
    try:
        with open(CFG) as f:
            return json.load(f)
    except Exception as exc:
        log("cannot read config.json: %s" % exc)
        return {}


def dig(cfg, *keys, default=None):
    for k in keys:
        if not isinstance(cfg, dict) or k not in cfg:
            return default
        cfg = cfg[k]
    return cfg


def save(updates):
    """Apply [(key tuple, value), ...] to config.json (worker thread)."""
    with _lock:
        cfg = load_cfg()
        if not cfg:
            log("refusing to write: config.json unreadable or empty")
            return False
        for keys, value in updates:
            cur = cfg
            for k in keys[:-1]:
                if not isinstance(cur.get(k), dict):
                    cur[k] = {}
                cur = cur[k]
            cur[keys[-1]] = value
        target = os.path.realpath(CFG)
        if not os.path.exists(target + ".bak-hyprmod"):
            shutil.copy2(target, target + ".bak-hyprmod")
        tmp = target + ".hm-tmp"
        with open(tmp, "w") as f:
            json.dump(cfg, f, indent=2, ensure_ascii=False)
            f.write("\n")
        os.replace(tmp, target)
        _own["mtime"] = os.stat(target).st_mtime_ns
        return True


def _run(cmd):
    try:
        Gio.Subprocess.new(cmd, Gio.SubprocessFlags.STDOUT_SILENCE | Gio.SubprocessFlags.STDERR_SILENCE)
        trace("started " + os.path.basename(cmd[0]))
    except GLib.Error as exc:
        log("could not run %s: %s" % (cmd[0], exc))
    return False


def apply(updates, cmd=None):
    """Write config.json off the main thread, then start ii's script."""
    t0 = time.monotonic()
    trace("click")

    def work():
        try:
            ok = save(updates) if updates else True
        except Exception as exc:
            log("save failed: %s" % exc)
            return
        trace("config written (%.0f ms)" % ((time.monotonic() - t0) * 1000))
        if ok and cmd:
            GLib.idle_add(_run, cmd)

    threading.Thread(target=work, daemon=True).start()


def _swall():
    p = II + "/scripts/colors/switchwall.sh"
    if os.path.exists(p):
        return p
    hits = glob.glob(II + "/scripts/**/switchwall.sh", recursive=True)
    return hits[0] if hits else None


def _set_texture(picture, tex):
    picture.set_paintable(tex)
    return False


def _load_picture(picture, path):
    def work():
        try:
            tex = Gdk.Texture.new_for_pixbuf(GdkPixbuf.Pixbuf.new_from_file_at_scale(path, 680, 400, True))
        except Exception as exc:
            log("cannot load %s: %s" % (path, exc))
            return
        GLib.idle_add(_set_texture, picture, tex)

    threading.Thread(target=work, daemon=True).start()


def _label(text, *classes, **props):
    lab = Gtk.Label(label=text, halign=Gtk.Align.START, **props)
    for c in classes:
        lab.add_css_class(c)
    return lab


def _heading(icon, text):
    box = Gtk.Box(spacing=8, halign=Gtk.Align.START)
    box.append(Gtk.Image(icon_name=icon, pixel_size=22))
    box.append(_label(text, "hm-heading"))
    return box


def _clamped(child):
    return Adw.Clamp(maximum_size=600, tightening_threshold=600, child=child)


def _action(label, icon):
    btn = Gtk.Button(child=Adw.ButtonContent(label=label, icon_name=icon, halign=Gtk.Align.START))
    btn.add_css_class("hm-action")
    return btn


def _tile(icon, label):
    box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=4,
                  halign=Gtk.Align.CENTER, valign=Gtk.Align.CENTER)
    box.append(Gtk.Image(icon_name=icon, pixel_size=28))
    box.append(Gtk.Label(label=label))
    btn = Gtk.ToggleButton(child=box, hexpand=True)
    btn.set_size_request(-1, 88)
    btn.add_css_class("hm-tile")
    return btn


def _chips(options, on_select, state, per_row=None):
    per_row = per_row or len(options)
    col = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=3)
    buttons, first, row = {}, None, None
    for i, (value, label, icon) in enumerate(options):
        if i % per_row == 0:
            row = Gtk.Box(spacing=2, halign=Gtk.Align.START)
            col.append(row)
        btn = Gtk.ToggleButton()
        if icon:
            btn.set_child(Adw.ButtonContent(label=label, icon_name=icon))
        else:
            btn.set_label(label)
        btn.add_css_class("hm-chip")
        if first is None:
            first = btn
        else:
            btn.set_group(first)
        btn.connect("toggled", lambda b, v=value: b.get_active() and not state["updating"] and on_select(v))
        row.append(btn)
        buttons[value] = btn

    def set_value(value):
        b = buttons.get(value)
        if b is not None and not b.get_active():
            b.set_active(True)

    return col, set_value


def _column(title, widget):
    box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=6)
    box.append(_label(title, "caption", "dim-label", "hm-caption"))
    box.append(widget)
    return box


def build_groups():
    state = {"updating": False, "pic": None}
    swall = _swall()
    wall, bar = Adw.PreferencesGroup(), Adw.PreferencesGroup()

    # ---- Wallpaper & Colors ----
    body = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=12)
    body.append(_heading("preferences-desktop-wallpaper-symbolic", "Wallpaper & Colors"))
    top = Gtk.Box(spacing=6)
    picture = Gtk.Picture(can_shrink=True, halign=Gtk.Align.START, valign=Gtk.Align.START,
                          overflow=Gtk.Overflow.HIDDEN)
    picture.set_size_request(340, 200)
    try:
        picture.set_content_fit(Gtk.ContentFit.COVER)
    except Exception:
        pass
    picture.add_css_class("hm-wall")
    top.append(picture)

    right = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=6, hexpand=True, valign=Gtk.Align.CENTER)
    choose = _action("Choose file  (Ctrl+Super+T)", "document-open-symbolic")
    choose.connect("clicked", lambda _b: _run([swall]) if swall else log("switchwall.sh not found under " + II))
    right.append(choose)
    modes = Gtk.Box(spacing=6, homogeneous=True)
    light = _tile("weather-clear-symbolic", "Light")
    dark = _tile("weather-clear-night-symbolic", "Dark")
    dark.set_group(light)
    for btn, is_dark in ((light, False), (dark, True)):
        btn.connect("toggled", lambda b, d=is_dark: b.get_active() and not state["updating"] and swall and
                    apply([], [swall, "--mode", "dark" if d else "light", "--noswitch"]))
        modes.append(btn)
    right.append(modes)
    top.append(right)
    body.append(top)

    scheme_flow, set_scheme = _chips(
        [(v, label, None) for v, label in SCHEMES],
        lambda v: apply([(("appearance", "palette", "type"), v)], swall and [swall, "--noswitch"]), state, per_row=6)
    body.append(scheme_flow)

    trans = Gtk.Switch(valign=Gtk.Align.CENTER)
    trans.connect("notify::active", lambda sw, _p: not state["updating"] and
                  apply([(("appearance", "transparency", "enable"), sw.get_active())]))
    row = Gtk.Box(spacing=12)
    row.append(_label("Transparency", "hm-text", hexpand=True))
    row.append(trans)
    body.append(row)
    wall.add(_clamped(body))

    # ---- Bar & screen ----
    pos_flow, set_pos = _chips(
        POSITIONS, lambda v: apply([(("bar", "bottom"), bool(v & 1)), (("bar", "vertical"), bool(v & 2))]), state)
    style_flow, set_style = _chips(STYLES, lambda v: apply([(("bar", "cornerStyle"), v)]), state)
    round_flow, set_round = _chips(
        ROUNDING, lambda v: apply([(("appearance", "fakeScreenRounding"), v)]), state)
    cols = Gtk.Box(spacing=24)
    cols.append(_column("Bar position", pos_flow))
    cols.append(_column("Bar style", style_flow))
    bbody = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=12)
    bbody.append(_heading("video-display-symbolic", "Bar & screen"))
    bbody.append(cols)
    bbody.append(_column("Screen round corner", round_flow))
    bar.add(_clamped(bbody))

    # ---- keep widgets in step with config.json and the system theme ----
    def sync_mode():
        (dark if Adw.StyleManager.get_default().get_dark() else light).set_active(True)

    def on_dark_changed(*_args):
        state["updating"] = True
        try:
            sync_mode()
        finally:
            state["updating"] = False

    def refresh():
        cfg = load_cfg()
        path = (dig(cfg, "background", "wallpaperPath", default="") or "").removeprefix("file://")
        state["updating"] = True
        try:
            if path and os.path.exists(path):
                key = (path, os.path.getmtime(path))
                if key != state["pic"]:
                    state["pic"] = key
                    _load_picture(picture, path)
            set_scheme(dig(cfg, "appearance", "palette", "type", default="auto"))
            trans.set_active(bool(dig(cfg, "appearance", "transparency", "enable", default=False)))
            set_pos((1 if dig(cfg, "bar", "bottom", default=False) else 0) |
                    (2 if dig(cfg, "bar", "vertical", default=False) else 0))
            set_style(dig(cfg, "bar", "cornerStyle", default=0))
            set_round(dig(cfg, "appearance", "fakeScreenRounding", default=0))
            sync_mode()
        finally:
            state["updating"] = False
        trace("widgets refreshed")

    pending = [0]

    def schedule():
        if pending[0]:
            GLib.source_remove(pending[0])

        def run():
            pending[0] = 0
            try:
                refresh()
            except Exception as exc:
                log("refresh failed: %s" % exc)
            return False

        pending[0] = GLib.timeout_add(80, run)

    def on_changed(*_args):
        try:
            mtime = os.stat(os.path.realpath(CFG)).st_mtime_ns
        except OSError:
            return
        if mtime != _own["mtime"]:  # ignore our own writes: the widgets already show them
            schedule()

    try:
        mon = Gio.File.new_for_path(os.path.realpath(CFG)).monitor_file(Gio.FileMonitorFlags.NONE, None)
        mon.connect("changed", on_changed)
        _KEEP.append(mon)
    except Exception as exc:
        log("not watching config.json: %s" % exc)
    Adw.StyleManager.get_default().connect("notify::dark", on_dark_changed)

    refresh()
    return [wall, bar]
