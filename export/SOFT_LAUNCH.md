# Soft launch notes — Skyline Arena 0.2.0

These are historical development notes. Their completed checks record the author's prior status; this publishing review did not rerun them because Godot is not installed on the host.

## What this build is
Offline first-person high-mobility hero arena shooter vs bots.
Training yard + score skirmish (first to 16). Three legends, three weapons.

## Ship criteria (engineering)
1. From the repository root: `godot --headless --path . -s res://scripts/tools/autoplay.gd` → `AUTOPLAY_PASS`
2. Esc pauses bots and combat; resume restores mouse capture
3. Match end shows 胜利/失败, freezes fight, Rematch works
4. Settings (legend/difficulty/sens/aim/volume) survive restart
5. Export presets exist for Windows / macOS / Linux

## Not in this build
- Multiplayer / revive teammates / battle royale
- Steamworks online features
- Commercial audio / character animation packs

## Playtest focus
- Jet fuel regen feel after landing
- Slide / climb / pad → glide loop
- AR/SMG/DMR TTK vs armored bots
- Pause / death / rematch flow
