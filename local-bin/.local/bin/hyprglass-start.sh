#!/usr/bin/env bash
set -u

PLUGIN="$HOME/.local/share/hyprglass-trial/hyprglass.so"
LUA="$HOME/.local/share/hyprglass-trial/hyprglass.lua"

# Wait for the compositor control socket to become available.
for i in $(seq 1 30); do
    if hyprctl version >/dev/null 2>&1; then
        break
    fi
    sleep 1
done

if ! hyprctl version >/dev/null 2>&1; then
    echo "ERROR: Hyprland is not responding to hyprctl."
    exit 1
fi

# Load the plugin only when it does not appear in the loaded-plugin list.
if ! hyprctl plugin list 2>/dev/null | grep -qi 'hyprglass'; then
    if ! hyprctl plugin load "$PLUGIN"; then
        echo "ERROR: HyprGlass failed to load."
        exit 1
    fi
fi

# hyprctl plugin load exits 0 even when the load fails, so check the list.
if ! hyprctl plugin list 2>/dev/null | grep -qi 'hyprglass'; then
    echo "ERROR: HyprGlass is not loaded (plugin missing from hyprctl plugin list)."
    exit 1
fi

# Apply the existing, known-working HyprGlass configuration.
CONFIG="$(sed '/^[[:space:]]*--/d' "$LUA" | tr '\n' ' ')"
if [ -z "$CONFIG" ]; then
    echo "ERROR: The existing HyprGlass configuration is empty."
    exit 1
fi

hyprctl eval "$CONFIG"
