#!/usr/bin/env bash
# ~/.dotfiles/install.sh — symlinks every package here into place with GNU Stow.
# Adding a new package never requires editing this file: create a folder here
# that mirrors its real path from $HOME (e.g. newapp/.config/newapp/...) and
# rerun this script — new top-level directories are picked up automatically.
#
# If a package only tracks PART of a real directory (like illogical-impulse,
# which tracks config.json + actions/ but not the installer's own state files),
# Stow still handles it correctly — it only symlinks the paths it owns and
# leaves the rest of the directory alone. The one manual step is removing the
# specific real files/dirs being replaced before the FIRST stow run for that
# package — a one-time thing when you add it, not something this script does
# on every run.

set -euo pipefail
cd "$(dirname "$0")"

if ! command -v stow &>/dev/null; then
  echo "GNU Stow not found. Install with: sudo pacman -S stow"
  exit 1
fi

EXCLUDE=("system" "packages")
PACKAGES=()
for d in */; do
  name="${d%/}"
  keep=true
  for ex in "${EXCLUDE[@]}"; do
    [[ "$name" == "$ex" ]] && keep=false
  done
  $keep && PACKAGES+=("$name")
done

echo "Stowing: ${PACKAGES[*]}"
stow -v -t "$HOME" "${PACKAGES[@]}"

# systemd user units: stow only links them. Enable the update-safety units (skipped when there is no user session,
# e.g. a TTY-less or chroot install; the manual command is printed instead).
if systemctl --user show-environment >/dev/null 2>&1; then
  systemctl --user daemon-reload
  systemctl --user enable --now ii-update-check.timer ii-hyprglass-rebuild.path ii-skwd-rebuild.path \
    || echo "could not enable the ii-* timer/path units (see: systemctl --user status ii-update-check.timer)"
  systemctl --user enable ii-hyprglass-rebuild.service ii-skwd-rebuild.service || true
  echo "Note: ii-hyprglass-rebuild needs ~/src/hyprglass and ii-skwd-rebuild needs ~/src/skwd-sfw-b29; without them they fail safely with a notification."
else
  echo "No systemd user session here - after logging in run: systemctl --user enable --now ii-update-check.timer ii-hyprglass-rebuild.path ii-skwd-rebuild.path"
fi

echo "Done. system/ (udev rules etc.) needs root and isn't stowed automatically — see README."
