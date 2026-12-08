# License scope

This repository contains original project code, original generated assets and separately licensed third-party assets. Do not treat the MIT license as covering every file.

## MIT

The root `LICENSE` applies to original GDScript, scenes, project configuration, documentation and the procedural surface-texture generator, unless a file or section below states otherwise.

## CC0-1.0

The generated files in `assets/textures/` are produced by `tools/generate_surface_textures.py`. These six seamless material sets are released under CC0-1.0: <https://creativecommons.org/publicdomain/zero/1.0/>.

## Third-party material

| Material | Location | License and source |
| --- | --- | --- |
| Kenney Blaster Kit 2.1 | `assets/models/guns/` | CC0-1.0. See the included `assets/models/guns/LICENSE_kenney.txt` and <https://kenney.nl/assets/blaster-kit>. |
| Kenney City Kit (Suburban) | `assets/models/props/` | CC0-1.0. <https://kenney.nl/assets/city-kit-suburban>. |
| Poly Haven environment HDRI | `assets/env/sky_1k.hdr` | Poly Haven publishes its assets under CC0-1.0. The original local file did not preserve the individual asset page; see <https://polyhaven.com/license>. |
| BigSoundBank firearm recordings, processed for the game | `assets/audio/guns/` | Project source notes identify these as CC0-1.0; BigSoundBank's provider-wide license permits copying/adaptation/commercial use for sounds marked “Free and Royalty Free”: <https://bigsoundbank.com/licenses.html>. Individual sound IDs/titles were not retained, so exact download pages and per-sound certificates cannot be matched from current records. Per-file hashes and format metadata are in [ASSET_MANIFEST.md](ASSET_MANIFEST.md). |

The names above are attribution and provenance notes, not endorsements or claims of affiliation.

## Excluded from this public snapshot

The local working copy contained a CesiumMan sample model. Its model files are CC BY 4.0 and include the Cesium logo, which has a separate trademark notice. The model and its texture are excluded from this public snapshot; bots use the original procedural character builder instead. No Cesium material or mark is included here.

The local working copy also contained a tactical-operator reference image with no retained source or redistribution record. It is excluded from this public snapshot and is not required by runtime code.

## Scope rule

When adding or replacing art, audio, fonts, screenshots or code, record the exact creator, source URL, license and relevant attribution before publishing. Do not apply MIT or CC0 to third-party works.
