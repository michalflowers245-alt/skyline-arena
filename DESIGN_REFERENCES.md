# Design references

Checked on 2026-12-08. Star counts are a dated snapshot and can change. These projects were used only to compare documentation, feature organization and maintenance practices; no source code, images, audio or brand assets were copied.

| Project | Stars on 2026-12-08 | License shown by GitHub | Maintenance checked | What was useful here |
| --- | ---: | --- | --- | --- |
| [Godot demo projects](https://github.com/godotengine/godot-demo-projects) | 9,889 | MIT | Latest push 2026-11-25 | The README says which Godot versions branches support, explains importing, and links to browser demos and documentation. This informed our version-specific setup and direct-start instructions. It is an official demo collection, not a high-mobility FPS. |
| [ioquake3](https://github.com/ioquake/ioq3) | 2,888 | GPL-2.0 | Latest push 2026-11-04 | The README separates player setup, server guidance, community support and fork identity. This informed our clear prototype identity, support route and disclosure of what is not included. It is a C engine and its code/assets were not reused. |
| [OpenFire](https://github.com/rokasjasonas/openfire) | 4 | GitHub API reports NOASSERTION at repository level | Latest push 2026-07-09 | A closer Godot FPS comparison for feature lists and bot/mode descriptions. It has few stars and a different Godot version; it is included as a functional comparison, not presented as a popular project. No code or assets were copied, and its license must be checked before any future reuse. |

## Changes made from the review

- Put project status, current modes, install steps, controls, local save files, privacy scope and known limitations near the top of the README.
- Added exact support and contribution instructions instead of implying that a source upload is a shipped game.
- Added a separate license map because the project includes MIT code, CC0 generated materials and third-party assets.
- Did not add mock screenshots or claim a web demo or store release; no fresh Godot runtime capture was available during this review.
