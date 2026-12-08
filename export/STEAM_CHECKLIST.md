# Steam checklist — Soft Launch (v0.2.0)

Historical checklist from the local project. Checked boxes are the author's recorded status and were not independently rerun for the 2026-12-08 public source snapshot.

## Soft launch gate (code) — DONE when checked

- [x] Pause freezes gameplay (`get_tree().paused`)
- [x] Esc works while downed / after kill cam (manager ALWAYS)
- [x] Match end stops scoring / firing / AI
- [x] Hitstop cannot leave `time_scale` stuck
- [x] Training does not rewrite global difficulty
- [x] Bot respawn cancels reload
- [x] Settings persist (`user://settings.cfg`) + master volume
- [x] Graphics quality tiers (低/中/高) via menu → PolishConfig
- [x] Export presets: Windows / macOS / Linux
- [x] Headless `autoplay.gd` → `AUTOPLAY_PASS`
- [x] FP/world gun glTF + HDRI + original procedural bot mesh (asset terms in LICENSE-SCOPE.md)
- [x] Per-weapon spray tables, staged reload, wall scrape, distant SFX

## Store

- [ ] App name: Skyline Arena (confirm final)
- [ ] Short description (80 chars) + long description
- [ ] Capsule images (header, main, small) — original art only
- [ ] Trailer 30–90s showing slide → jet → fight
- [ ] Age rating questionnaire (violence: fantasy/shooter)
- [ ] Tags: Action, FPS, Arena Shooter, Indie, Singleplayer
- [ ] Price / Early Access messaging (recommend EA: "offline bot arena")

## Build

- [ ] Install Godot 4.3 export templates
- [ ] Export Windows x86_64 → `build/SkylineArena.exe`
- [ ] Export macOS → `build/SkylineArena.zip`
- [ ] Export Linux x86_64 → `build/SkylineArena.x86_64`
- [ ] Manual smoke: menu → train → arena → pause → rematch → quit
- [ ] Optional: Steam Deck / Proton smoke
- [ ] Steamworks SDK: achievements, overlay, cloud (post soft launch)

## Compliance

- [x] No third-party trademarks (Apex/CS/etc.) in store copy (README + CREDITS)
- [x] Audio/fonts/licenses listed in `CREDITS.txt`
- [ ] Privacy policy URL if online features ship (N/A for offline soft launch)

## Wishlist / playtest

- [ ] Steam Playtest branch for closed sessions
- [ ] Collect 10+ playtest notes on mobility + gunfeel
- [ ] Next Fest only after netcode (Phase 2 — not this build)
