"""Quick tab for HyprMod: a sidebar page built from HyprMod's own option rows.
Loaded by ~/.local/bin/hyprmod. Edit QUICK to change what the tab holds.
Each entry is (section title, tag, [candidate keys per option])."""
import sys

QUICK = [
    ("Gaps", None, [["general:gaps_in"], ["general:gaps_out"]]),
    ("Borders", None, [["general:border_size"], ["decoration:rounding"]]),
    ("Effects", None, [["decoration:blur:enabled"], ["decoration:shadow:enabled"], ["animations:enabled"]]),
    ("Touchpad", "touchpad", [["input:touchpad:tap-to-click", "input:touchpad:tap_to_click"], ["input:touchpad:natural_scroll"]]),
    ("Keyboard", None, [["input:repeat_rate"]]),
]


def log(msg):
    print("hyprmod quick tab: " + msg, file=sys.stderr)


def _walk(widget):
    yield widget
    child = widget.get_first_child()
    while child is not None:
        yield from _walk(child)
        child = child.get_next_sibling()


def install():
    import gi

    gi.require_version("Gtk", "4.0")
    gi.require_version("Adw", "1")
    from gi.repository import GLib, Gtk
    from hyprmod import window as hm_window
    from hyprmod.ui.sidebar import SidebarRow

    cls = hm_window.HyprModWindow
    if getattr(cls, "_ii_quick_patched", False):
        return
    orig_init = cls.__init__

    import os

    state_cls = hm_window.HyprlandState
    starting = {"on": False}
    keep_reload = os.environ.get("HYPRMOD_STARTUP_RELOAD") == "1"
    orig_reload = state_cls.reload_compositor

    def reload_compositor(self, *args, **kwargs):
        # HyprMod resets Hyprland on every launch; that reload makes HyprGlass flash.
        if starting["on"] and not keep_reload:
            return True
        return orig_reload(self, *args, **kwargs)

    state_cls.reload_compositor = reload_compositor

    def patched_init(self, *args, **kwargs):
        starting["on"] = True
        try:
            orig_init(self, *args, **kwargs)
        finally:
            starting["on"] = False
        GLib.timeout_add(300, _add_quick, self, hm_window, SidebarRow, Gtk, GLib)

    cls.__init__ = patched_init
    cls._ii_quick_patched = True


def _add_quick(win, hm_window, SidebarRow, Gtk, GLib):
    try:
        _build(win, hm_window, SidebarRow, Gtk, GLib)
    except Exception:
        import traceback

        log("could not add the tab:\n" + traceback.format_exc())
    return False


def _build(win, hm_window, SidebarRow, Gtk, GLib):
    by_key = {}
    for g in hm_window.schema.get_groups(win._schema):
        for s in g.get("sections", []):
            for o in s.get("options", []):
                by_key[o["key"]] = o

    touchpad_id = getattr(hm_window, "INPUT_TOUCHPAD", "quick:touchpad")
    sections, wanted, missing = [], [], []
    for label, tag, candidates in QUICK:
        opts = []
        for names in candidates:
            found = next((by_key[n] for n in names if n in by_key), None)
            if found is None:
                missing.append(names[0])
            else:
                opts.append(found)
        if opts:
            sid = touchpad_id if tag == "touchpad" else "quick:" + label.lower()
            sections.append({"id": sid, "label": label, "options": opts})
            wanted += [o["key"] for o in opts]
    if missing:
        log("not in this HyprMod's schema, skipped: " + ", ".join(missing))
    if not sections:
        return

    group = {"id": "quick", "label": "Quick", "sections": sections}

    # Build rows with HyprMod's own code, then put its registries back so the
    # original pages keep owning each option; the Quick rows are synced below.
    rows_snap = dict(win._option_rows)
    owner_snap = dict(win._row_owner_group)
    deps_snap = {k: list(v) for k, v in win._dependents.items()}
    try:
        pref_groups = win._build_section_widgets(group)
        win._sync_group_widgets_to_state(group, pref_groups)
        quick_rows = {k: win._option_rows[k] for k in wanted if k in win._option_rows}
    finally:
        win._option_rows.clear()
        win._option_rows.update(rows_snap)
        win._row_owner_group.clear()
        win._row_owner_group.update(owner_snap)
        win._dependents.clear()
        win._dependents.update(deps_snap)

    toolbar, _a, content_box, _b = hm_window.make_page_layout(header=win._make_page_header("Quick"))
    try:
        import ii_appearance

        for appearance_group in ii_appearance.build_groups():
            content_box.append(appearance_group)
    except Exception:
        import traceback

        log("appearance sections skipped:\n" + traceback.format_exc())
    from gi.repository import Adw, GObject

    for pref_group in pref_groups:
        clamp = Adw.Clamp(maximum_size=600, tightening_threshold=600, child=pref_group)
        pref_group.bind_property("visible", clamp, "visible", GObject.BindingFlags.SYNC_CREATE)
        content_box.append(clamp)
    win._page_stack.add_named(toolbar, "quick")
    win._page_titles["quick"] = "Quick"

    def sync():
        for key, qrow in quick_rows.items():
            state = win.app_state.get(key)
            if state is None or not state.available:
                continue
            for r in (qrow, win._option_rows.get(key)):
                if r is None:
                    continue
                if state.live_value is not None:
                    r.set_value_silent(state.live_value)
                r.update_modified_state(state.managed, state.is_dirty, state.saved_managed)

    pending = [False]

    def schedule():
        if pending[0]:
            return
        pending[0] = True

        def run():
            pending[0] = False
            try:
                sync()
            except Exception as exc:
                log("sync failed: %s" % exc)
            return False

        GLib.idle_add(run)

    def wrap(orig):
        def wrapper(*args, **kwargs):
            result = orig(*args, **kwargs)
            schedule()
            return result

        return wrapper

    for name in ("_notify_ui_change", "_refresh_all_modified_indicators"):
        orig = getattr(win, name, None)
        if orig is not None:
            setattr(win, name, wrap(orig))

    listbox = None
    for w in _walk(win._sidebar.nav_page):
        if isinstance(w, Gtk.ListBox) and isinstance(w.get_row_at_index(0), SidebarRow):
            listbox = w
            break
    if listbox is None:
        log("sidebar list not found: the Quick page exists but has no sidebar entry")
        return
    row = SidebarRow("quick", title="Quick")
    row.add_prefix(Gtk.Image.new_from_icon_name("starred-symbolic"))
    listbox.prepend(row)
    listbox.select_row(row)
    if win._page_stack.get_visible_child_name() != "quick":
        win._page_stack.set_visible_child_name("quick")
