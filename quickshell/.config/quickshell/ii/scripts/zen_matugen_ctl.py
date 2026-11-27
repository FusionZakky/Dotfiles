#!/usr/bin/env python3
# Command-line front end for the Zen workspace colours, used by the picker's Zen tab. Every call prints one JSON object.
import json, subprocess, sys
from pathlib import Path

HOME = Path.home()
CFG = HOME / ".config/zen-matugen/config.json"
STATE = HOME / ".local/state/zen-matugen"
TRIGGER = STATE / "trigger"
ACCENTS = ["primary", "tertiary"]
def spread(n):
    s = int(n * 137.5 + 0.5) % 360
    return s - 360 if s > 180 else s

VSC = HOME / ".local/state/vscode-tint"
TINT_BASE = HOME / ".config/zen-matugen/tint-base.json"
VSC_BIN = HOME / ".local/bin/vscode-tint"

def num(p, d, lo, hi):
    try:
        return min(hi, max(lo, float(p.read_text())))
    except Exception:
        return d

def tint_now():
    return {"amount": num(VSC / "amount", 0.35, 0, 1), "lift": num(VSC / "lift", 1.0, 0.2, 4)}

def tint_set(amount, lift):
    VSC.mkdir(parents=True, exist_ok=True)
    (VSC / "amount").write_text(str(round(min(1, max(0, amount)), 3)))
    (VSC / "lift").write_text(str(round(min(4, max(0.2, lift)), 3)))
    subprocess.run([str(VSC_BIN), "apply"], capture_output=True, timeout=30)

def tint_info():
    t = tint_now()
    try:
        b = json.loads(TINT_BASE.read_text())
    except Exception:
        b = None
    t["canReset"] = bool(b) and (abs(b.get("amount", t["amount"]) - t["amount"]) > 0.0005 or abs(b.get("lift", t["lift"]) - t["lift"]) > 0.0005)
    return t

def out(obj):
    print(json.dumps(obj))

def read_cfg():
    try:
        return json.loads(CFG.read_text())
    except Exception:
        return {"enabled": True, "mode": "matugen", "workspaces": {}}

def write_cfg(c):
    target = CFG.resolve()
    target.parent.mkdir(parents=True, exist_ok=True)
    tmp = target.with_name(target.name + ".tmp")
    tmp.write_text(json.dumps(c, indent=2))
    tmp.replace(target)

def trigger(cmd):
    STATE.mkdir(parents=True, exist_ok=True)
    tmp = STATE / "trigger.tmp"
    tmp.write_text(cmd)
    tmp.replace(TRIGGER)

def workspaces():
    for name in ("workspaces.json", "workspaces-dump.json"):
        try:
            d = json.loads((STATE / name).read_text())
            rows = [{"uuid": w["uuid"], "name": w.get("name") or w["uuid"]} for w in d.get("workspaces", [])]
            return rows, name == "workspaces.json"
        except Exception:
            continue
    return [], False

def state(message=""):
    c = read_cfg()
    ws, live = workspaces()
    cw = c.get("workspaces", {})
    rows = []
    for w in ws:
        e = cw.get(w["uuid"])
        o = e if isinstance(e, dict) else {}
        rows.append({
            "uuid": w["uuid"], "name": w["name"],
            "enabled": w["uuid"] in cw and e is not False and o.get("enabled", True) is not False,
            "accent": o.get("accent", "primary"), "hueShift": o.get("hueShift", 0),
            "canReset": isinstance(o.get("base"), dict) and (o["base"].get("accent") != o.get("accent", "primary") or o["base"].get("hueShift") != o.get("hueShift", 0)),
        })
    out({"enabled": c.get("enabled", True) is not False, "auto": bool(c.get("autoOptIn")),
         "mode": c.get("mode", "matugen"), "workspaces": rows, "live": live, "tint": tint_info(), "message": message})

def entry(c, uuid):
    cw = c.setdefault("workspaces", {})
    e = cw.get(uuid)
    if not isinstance(e, dict):
        e = {"accent": "primary", "hueShift": 0 if uuid in cw else spread(len(cw))}
        cw[uuid] = e
    return e

def touch(e):
    if not isinstance(e.get("base"), dict):
        e["base"] = {"accent": e.get("accent", "primary"), "hueShift": e.get("hueShift", 0)}

def main(argv):
    cmd = argv[1] if len(argv) > 1 else "state"
    c = read_cfg()
    msg = ""
    if cmd == "state":
        pass
    elif cmd == "set-global":
        on = argv[2] == "on"
        c["enabled"] = on
        write_cfg(c)
        trigger("refresh" if on else "restore")
        msg = "Zen colours on" if on else "Zen colours off, originals restored"
    elif cmd == "set-auto":
        on = argv[2] == "on"
        c["autoOptIn"] = on
        write_cfg(c)
        if on:
            trigger("refresh")
        msg = "New spaces are included automatically" if on else "New spaces are left alone"
    elif cmd == "toggle-ws":
        e = entry(c, argv[2])
        on = argv[3] == "on"
        e["enabled"] = on
        write_cfg(c)
        trigger("refresh" if on else "restoreOne:" + argv[2])
    elif cmd == "cycle-accent":
        e = entry(c, argv[2])
        touch(e)
        cur = e.get("accent", "primary")
        e["accent"] = ACCENTS[(ACCENTS.index(cur) + 1) % len(ACCENTS)] if cur in ACCENTS else ACCENTS[0]
        write_cfg(c)
        trigger("refresh")
    elif cmd == "shift":
        e = entry(c, argv[2])
        touch(e)
        s = (int(e.get("hueShift", 0)) + int(argv[3])) % 360
        e["hueShift"] = s - 360 if s > 180 else s
        write_cfg(c)
        trigger("refresh")
    elif cmd == "set-tint":
        if not TINT_BASE.exists():
            TINT_BASE.write_text(json.dumps(tint_now()))
        tint_set(float(argv[2]), float(argv[3]))
        trigger("refresh")
    elif cmd == "reset-tint":
        try:
            b = json.loads(TINT_BASE.read_text())
            tint_set(float(b["amount"]), float(b["lift"]))
            trigger("refresh")
            msg = "Tint reset to what it was before"
        except Exception:
            msg = "Nothing to reset"
    elif cmd in ("reset-ws", "reset-all"):
        targets = [argv[2]] if cmd == "reset-ws" else list(c.get("workspaces", {}))
        n = 0
        for u in targets:
            e = c.get("workspaces", {}).get(u)
            b = e.get("base") if isinstance(e, dict) else None
            if b:
                e["accent"], e["hueShift"] = b.get("accent", "primary"), b.get("hueShift", 0)
                n += 1
        write_cfg(c)
        if n:
            trigger("refresh")
        msg = "Reset to the starting colours" if n else "Nothing to reset"
    elif cmd in ("refresh", "restore"):
        trigger(cmd)
        msg = "Refresh requested" if cmd == "refresh" else "Restore requested (the next wallpaper change applies colours again unless Zen colours are off)"
    else:
        out({"error": "unknown command: " + cmd})
        return
    state(msg)

if __name__ == "__main__":
    try:
        main(sys.argv)
    except Exception as e:
        out({"error": str(e)})
