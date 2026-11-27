#!/usr/bin/env bash
# Sets up the Zen Matugen integration on a fresh machine or after a Zen profile reset.
# Close Zen first. Afterwards open about:support in Zen and click "Clear startup cache".
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
prof="$(find ~/.config/zen -maxdepth 1 -type d -name '*Default (release)*' | head -1)"
[ -n "$prof" ] || { echo "no Zen profile found (start Zen once first)"; exit 1; }
if pgrep -x zen-bin >/dev/null; then echo "close Zen first"; exit 1; fi
fx="$HOME/.local/share/fx-autoconfig"   # last tested with commit dfdab56
[ -d "$fx" ] || git clone --depth 1 https://github.com/MrOtherGuy/fx-autoconfig "$fx"
sudo install -Dm644 "$fx/program/config.js" /opt/zen-browser-bin/config.js
sudo install -Dm644 "$fx/program/defaults/pref/config-prefs.js" /opt/zen-browser-bin/defaults/pref/config-prefs.js
[ -d "$prof/chrome/utils" ] || cp -r "$fx/profile/chrome/utils" "$prof/chrome/"
mkdir -p "$prof/chrome/JS"
cp "$here/matugen-zen.uc.js" "$prof/chrome/JS/matugen-zen.uc.js"
echo "installed into $prof"
