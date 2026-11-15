# skwd custom setup (notes)

- `skwd-sfw-colours-b29.patch`: local changes to skwd-wall (Wallhaven SFW-only, 29 colours), made against v1.0.0-beta.29.
  Apply to a checkout of the matching upstream tag; use `git apply --3way` for a newer tag.
- `skwd-wall-v2-config.example.json`: picker config with all keys/tokens blanked.
  To restore: copy it to `~/.config/skwd-wall-v2/config.json` and fill in your own API keys.
- The built binary and the skwd AUR packages are not tracked.
