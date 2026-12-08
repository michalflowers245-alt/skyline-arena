# Contributing

This is an early single-player prototype. Small fixes, clearer controls and reproducible bug reports are useful.

## Before opening an issue

- Include the operating system and exact Godot version.
- Describe the menu and actions needed to reproduce the issue.
- Include the relevant Godot error text, with personal paths or account details removed.
- State whether the issue also happens in a clean checkout.

## Before proposing a change

- Keep gameplay changes focused and update the README or changelog when player-facing behavior changes.
- Do not add network calls, telemetry, account handling or external downloads without documenting what data leaves the device.
- Record the source and license for each added third-party asset. Do not include assets that lack redistribution permission.
- Generated textures can be recreated with `python3 tools/generate_surface_textures.py`.

## Pull requests

Explain the problem, the change and the checks performed. When the Godot editor is unavailable, say so instead of describing a static review as a runtime test. Attach screenshots only if they are your own or licensed for redistribution.
