# Changelog

## 0.2.0 — 2026-12-08 public source snapshot

- Published the offline Godot FPS prototype with its existing training yard, bot arena, three legends and three weapon loadouts.
- Added a Chinese quick-start README, local data and privacy notes, contribution guidance, reference notes and license boundaries.
- Replaced undocumented material bitmaps with reproducible procedural PBR maps; added a standard-library generator.
- Made the macOS launcher portable by removing an author-machine absolute path.
- Excluded an unreferenced, unfinished scene-based autoplay harness; the supported checks remain `autoplay.gd`, `smoke_check.gd` and `ship_smoke.gd`.
- Documented how this Godot desktop prototype differs from the account's browser-based `arena-strike-fps` project.
- Removed the CesiumMan model containing a third-party logo and the untraced reference image from this public snapshot. Bot characters use the project's procedural fallback.
- Excluded editor caches and the local Python virtual environment.
- Added `ASSET_MANIFEST.md` with published audio/HDRI hashes, formats, current provider-license references and the missing individual sound IDs / HDRI page provenance; the asset payloads were not changed.
- No gameplay code or export build was changed as part of this documentation and asset-cleanup release.
- Verified the snapshot with Godot 4.7.2 Standard on an isolated macOS arm64 copy: editor import, resource/state smoke, settings/score smoke and training-yard autoplay all passed. Autoplay still prints object/resource-in-use diagnostics at shutdown; see README for scope.

## Earlier development

The local project records feature work and a soft-launch checklist in `export/`. Those checkboxes are historical developer notes; they were not independently rerun on the publishing host for this snapshot.
