

-- imv quick-preview window (opened by fast-preview.sh): floating, centred, 60% of the monitor
hl.window_rule({match = {class = "^(imv)$" }, float = true})
hl.window_rule({match = {class = "^(imv)$" }, center = true})
hl.window_rule({match = {class = "^(imv)$" }, size = {"(monitor_w*0.60)", "(monitor_h*0.60)"} })
hl.window_rule({match = {class = "^(imv)$" }, dim_around = true})

-- HyprMod settings window: floating, centred, roughly the size of the ii settings window
hl.window_rule({match = {class = "^(io.github.bluemancz.hyprmod)$" }, float = true})
hl.window_rule({match = {class = "^(io.github.bluemancz.hyprmod)$" }, center = true})
hl.window_rule({match = {class = "^(io.github.bluemancz.hyprmod)$" }, size = {"(monitor_w*0.60)", "(monitor_h*0.65)"} })

-- HyprGlass (foot and kitty only): the tags live in the permanent config so a reload cannot drop them
hl.window_rule({ match = { class = "foot" }, tag = "+hyprglass_enabled" })
hl.window_rule({ match = { class = "foot" }, tag = "+hyprglass_preset_dark_crimson" })
hl.window_rule({ match = { class = "kitty" }, tag = "+hyprglass_enabled" })
hl.window_rule({ match = { class = "kitty" }, tag = "+hyprglass_preset_dark_crimson" })

-- >>> dropdown terminal >>>
-- SUPER+T toggles a foot window on its own special workspace; SUPER+Return stays the normal terminal.
-- The glass tags above use class = "foot" (a regex), so this window gets HyprGlass too.
hl.on("workspace.created", function(ws)
    if ws.name == "special:dropdown" and ws.is_empty then
        hl.exec_cmd("foot --app-id foot-dropdown")
    end
end)
hl.window_rule({ match = { class = "^foot-dropdown$" }, float = true })
hl.window_rule({ match = { class = "^foot-dropdown$" }, size = {"(monitor_w*0.90)", "(monitor_h*0.45)"} })
hl.window_rule({ match = { class = "^foot-dropdown$" }, move = {"(monitor_w*0.05)", "(monitor_h*0.04)"} })
-- same glass look as the other foot windows
hl.window_rule({ match = { class = "^foot-dropdown$" }, tag = "+hyprglass_enabled" })
hl.window_rule({ match = { class = "^foot-dropdown$" }, tag = "+hyprglass_preset_dark_crimson" })
-- <<< dropdown terminal <<<

-- >>> installer terminal glass >>>
-- Package installer popup (Install/Uninstall/Update) opens foot with app-id pkg-installer-term;
-- float is already set in hyprland/rules.lua, this gives it the same glass look as the other foot windows
hl.window_rule({ match = { class = "^pkg-installer-term$" }, tag = "+hyprglass_enabled" })
hl.window_rule({ match = { class = "^pkg-installer-term$" }, tag = "+hyprglass_preset_dark_crimson" })
-- <<< installer terminal glass <<<
