// ==UserScript==
// @name        matugen-zen
// @description Matugen palette -> Zen workspace gradients (stage 1: matugen mode, opted-in workspaces)
// ==/UserScript==
(() => {
  const HOME = Services.dirsvc.get("Home", Ci.nsIFile).path;
  const STATE = HOME + "/.local/state/zen-matugen";
  const CFG = HOME + "/.config/zen-matugen/config.json";
  const PAL = HOME + "/.local/state/quickshell/user/generated/colors.json";
  const BAK = STATE + "/workspaces-original.json";
  const TRG = STATE + "/trigger";
  const DEF = { algorithm: "analogous", lightness: 50, position: { x: 182, y: 182 }, type: "explicit-lightness" };
  const log = (...a) => console.log("[matugen-zen]", ...a);
  const readJSON = async p => JSON.parse(await IOUtils.readUTF8(p));
  const mtime = async p => (await IOUtils.exists(p)) ? (await IOUtils.stat(p)).lastModified : 0;
  const clone = o => (o ? JSON.parse(JSON.stringify(o)) : null);
  const isLeader = () => {
    const e = Services.wm.getEnumerator("navigator:browser");
    return e.hasMoreElements() && e.getNext() === window;
  };

  const h2r = h => [1, 3, 5].map(i => parseInt(h.slice(i, i + 2), 16));
  const mix = (a, b, t) => { const x = h2r(a), y = h2r(b); return "#" + x.map((v, i) => Math.round(v + (y[i] - v) * t).toString(16).padStart(2, "0")).join(""); };

  const rgb2hls = ([r, g, b]) => {
    const mx = Math.max(r, g, b), mn = Math.min(r, g, b), l = (mx + mn) / 2;
    if (mx === mn) return [0, l, 0];
    const d = mx - mn, sat = l <= 0.5 ? d / (mx + mn) : d / (2 - mx - mn);
    const rc = (mx - r) / d, gc = (mx - g) / d, bc = (mx - b) / d;
    const h = r === mx ? bc - gc : g === mx ? 2 + rc - bc : 4 + gc - rc;
    return [(((h / 6) % 1) + 1) % 1, l, sat];
  };
  const hls2rgb = (h, l, sat) => {
    if (sat === 0) return [l, l, l];
    const m2 = l <= 0.5 ? l * (1 + sat) : l + sat - l * sat, m1 = 2 * l - m2;
    const v = x => { x = ((x % 1) + 1) % 1; return x < 1 / 6 ? m1 + (m2 - m1) * x * 6 : x < 0.5 ? m2 : x < 2 / 3 ? m1 + (m2 - m1) * (2 / 3 - x) * 6 : m1; };
    return [v(h + 1 / 3), v(h), v(h - 1 / 3)];
  };
  const tint = (value, primary, amount, lift, shift = 0) => {
    const hue = (((rgb2hls(h2r(primary).map(x => x / 255))[0] + shift / 360) % 1) + 1) % 1;
    const light = Math.min(0.6, rgb2hls(h2r(value).map(x => x / 255))[1] * lift);
    return "#" + hls2rgb(hue, light, amount).map(x => Math.round(x * 255).toString(16).padStart(2, "0")).join("");
  };
  const readNum = async (p, d, lo, hi) => { try { const n = parseFloat(await IOUtils.readUTF8(p)); return Number.isFinite(n) ? Math.min(hi, Math.max(lo, n)) : d; } catch { return d; } };
  const tintParams = async () => ({
    amount: await readNum(HOME + "/.local/state/vscode-tint/amount", 0.35, 0, 1),
    lift: await readNum(HOME + "/.local/state/vscode-tint/lift", 1.0, 0.2, 4),
  });

  async function ensureBackup() {
    let snap = {}, saved = new Date().toISOString(), had = false;
    if (await IOUtils.exists(BAK)) { const b = await readJSON(BAK); snap = b.workspaces || {}; saved = b.saved || saved; had = true; }
    await IOUtils.makeDirectory(STATE, { ignoreExisting: true });
    let added = false;
    for (const w of gZenWorkspaces.getWorkspaces()) if (!snap[w.uuid]) { snap[w.uuid] = { name: w.name, theme: clone(w.theme) }; added = true; }
    if (!added) return;
    await IOUtils.writeUTF8(BAK, JSON.stringify({ saved, workspaces: snap }, null, 2));
    log(had ? "backup extended" : "original themes backed up");
  }

  async function setTheme(ws, theme) {
    await gZenWorkspaces.saveWorkspace({ ...ws, theme });
    gZenThemePicker.invalidateGradientCache(ws.uuid);
    try { gZenThemePicker.onWorkspaceChange({ ...ws, theme }, false, theme); } catch (e) { console.error("[matugen-zen] repaint failed:", e); }
  }

  const spread = n => { const s = Math.round(n * 137.5) % 360; return s > 180 ? s - 360 : s; };

  async function publish() {
    await IOUtils.makeDirectory(STATE, { ignoreExisting: true });
    const list = gZenWorkspaces.getWorkspaces().map(w => ({ uuid: w.uuid, name: w.name }));
    await IOUtils.writeUTF8(STATE + "/workspaces.json", JSON.stringify({ updated: new Date().toISOString(), workspaces: list }, null, 2));
  }

  async function apply() {
    await publish().catch(e => console.error("[matugen-zen] publish failed:", e));
    const cfg = await readJSON(CFG);
    if (!cfg.enabled) return log("disabled in config");
    if (cfg.mode !== "matugen") return log("mode not implemented yet:", cfg.mode);
    const pal = await readJSON(PAL);
    const roles = cfg.roles || ["surface_container_lowest", "primary_container", "surface_container_low"];
    const dark = cfg.darken ?? 0.35;
    const st = await tintParams();
    const hex = roles.map(r => pal[r]).map(c => /^#[0-9a-f]{6}$/i.test(c) ? (cfg.tint === false ? mix(c, pal.surface_container_lowest, dark) : tint(c, pal.primary, st.amount, st.lift)) : c);
    if (!hex.every(h => /^#[0-9a-f]{6}$/i.test(h))) return log("palette invalid:", hex);
    await ensureBackup();
    if (cfg.autoOptIn) {
      cfg.workspaces = cfg.workspaces || {};
      let added = false;
      for (const w of gZenWorkspaces.getWorkspaces()) {
        if (w.uuid in cfg.workspaces) continue;
        cfg.workspaces[w.uuid] = { accent: "primary", hueShift: spread(Object.keys(cfg.workspaces).length) };
        added = true;
        log("auto opted in", w.name);
      }
      if (added) await IOUtils.writeUTF8(CFG, JSON.stringify(cfg, null, 2));
    }
    for (const ws of gZenWorkspaces.getWorkspaces()) {
      if (!cfg.workspaces?.[ws.uuid] || cfg.workspaces[ws.uuid].enabled === false) continue;
      const old = ws.theme?.gradientColors || [];
      const wc = cfg.workspaces[ws.uuid];
      const wo = typeof wc === "object" && wc ? wc : {};
      const a0 = pal[wo.accent || "primary"] || wo.accent;
      const accent = /^#[0-9a-f]{6}$/i.test(a0) ? a0 : pal.primary;
      const wsHex = cfg.tint === false ? hex : (wo.roles || roles).map(r => pal[r]).map(c => /^#[0-9a-f]{6}$/i.test(c) ? tint(c, accent, wo.amount ?? st.amount, wo.lift ?? st.lift, wo.hueShift || 0) : c);
      const gradientColors = wsHex.map((c, i) => ({
        ...DEF, ...clone(old[i] || old[0] || {}), c, isCustom: true, isPrimary: i === 0,
      }));
      await setTheme(ws, { ...clone(ws.theme), type: "gradient", gradientColors });
      log("applied to", ws.name, hex);
    }
  }

  async function restore(only) {
    const cfg = await readJSON(CFG);
    const bak = (await readJSON(BAK)).workspaces;
    for (const ws of gZenWorkspaces.getWorkspaces()) {
      if (!(ws.uuid in (cfg.workspaces || {})) || !bak[ws.uuid]?.theme || (only && ws.uuid !== only)) continue;
      await setTheme(ws, bak[ws.uuid].theme);
      log("restored", ws.name);
    }
  }

  async function dump() {
    const out = { dumped: new Date().toISOString(), workspaces: gZenWorkspaces.getWorkspaces().map(clone) };
    await IOUtils.writeUTF8(STATE + "/workspaces-dump.json", JSON.stringify(out, null, 2));
  }

  async function test() {
    const ws = gZenWorkspaces.getWorkspaces().find(w => w.name === "Space");
    const gradientColors = ["#ff0000", "#00ff00", "#0000ff"].map((c, i) => ({ ...DEF, c, isCustom: true, isPrimary: i === 0 }));
    await setTheme(ws, { ...clone(ws.theme), type: "gradient", gradientColors });
  }

  let busy = false, last = 0, fails = 0, lastN = -1;
  const run = async (name, fn) => {
    if (busy) return false;
    busy = true;
    try { await fn(); log(name, "done"); return true; }
    catch (e) { console.error("[matugen-zen]", name, "failed:", e); return false; }
    finally { busy = false; }
  };

  setTimeout(async () => {
    log("started, leader:", isLeader());
    last = await mtime(PAL);
    lastN = gZenWorkspaces.getWorkspaces().length;
    if (isLeader()) await run("startup apply", apply);
    setInterval(async () => {
      try {
        if (!isLeader()) return;
        const m = await mtime(PAL);
        if (m !== last) {
          await new Promise(r => setTimeout(r, 150));
          if (await run("palette apply", apply) || ++fails >= 5) { last = m; fails = 0; }
        }
        const n = gZenWorkspaces.getWorkspaces().length;
        if (lastN >= 0 && n !== lastN) { lastN = n; await run("workspace change apply", apply); } else { lastN = n; }
        if (await IOUtils.exists(TRG)) {
          const cmd = (await IOUtils.readUTF8(TRG)).trim();
          await IOUtils.remove(TRG);
          const [tn, targ] = cmd.split(":");
          const fn = { refresh: apply, restore, dump, test, restoreOne: () => restore(targ) }[tn];
          if (fn) await run("trigger " + cmd, fn); else log("unknown trigger:", cmd);
        }
      } catch (e) { console.error("[matugen-zen] poll failed:", e); }
    }, 500);
  }, 5000);
})();
