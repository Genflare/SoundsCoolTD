# Sounds CoolTD

A Godot tower-defense game inspired by wintermaulTD. Build a maze through Echo Pass, choose from 47 original builders, and defend against 30- or 40-wave campaigns, solo or in direct-IP co-op with 2–8 players.

Special thanks to Gorly. The [asset credits](docs/asset-credits.md) explain the original models, animation, scenery, audio, and reference material.

## Run from source

1. Install Godot 4.7.1.
2. Clone or download this repository.
3. Import [project.godot](project.godot) in Godot Project Manager.
4. Open the project and press F5.

The project uses the Compatibility renderer. This repository is the editable Source portion of the original handoff; it does not need a surrounding Source folder. The original Windows executable is excluded from Git history.

## Start playing

- Choose Solo, select a builder or Random, mark yourself Ready, and start the match.
- Choose a tower card or press 1–9, then click a tile to build.
- Click an existing tower to upgrade or sell it.
- Press Esc or right-click to clear a selection.
- Scroll to zoom and middle-drag to pan. F1–F8 changes the zone view.
- When early starts are enabled, the host can press Space during preparation to start a wave.

[GAMEPLAY.md](GAMEPLAY.md) explains campaigns, shared lives, maze restrictions, reconnect behavior, and full controls.

## Co-op

The host selects Host Co-op. Guests select Join Co-op and enter the host's address and displayed UDP port; the default is 7000. Use 127.0.0.1 for multiple peers on one PC.

For LAN and internet setup, follow [the multiplayer guide](docs/multiplayer.md). Internet hosting may require a host-side UDP port forward. Guests reconnect only while the host's match is available.

## Repository guide

| Path | Contents |
| --- | --- |
| [scenes](scenes/) and [scripts](scripts/) | Godot scenes and game logic |
| [data](data/) | Campaigns, map, builders, towers, and balance |
| [assets](assets/) | Original models, blueprints, animation, and audio |
| [tests](tests/) | Headless gameplay and networking scenarios |
| [RUNBOOK.md](RUNBOOK.md) | Development and maintenance guide |
| [docs/content-workflow.md](docs/content-workflow.md) | Content and balance workflow |
| [docs/tower-assets.md](docs/tower-assets.md) | Editing an individual tower |
| [docs/handoff.md](docs/handoff.md) | Windows export and handoff packaging |
| [VALIDATION.md](VALIDATION.md) | Checks performed for this publication |

## Existing checks

On Windows, from the repository root, replace the engine path with your Godot console executable:

    powershell -NoProfile -File tests/verify.ps1 -Godot "C:/Tools/Godot/Godot_v4.7.1-stable_win64_console.exe" -Scenario local

The runner also supports co-op and campaign scenarios; its parameters are documented in the script. Import the project once before headless checks so Godot can generate its resource cache. Test output goes to the ignored build directory.

## Licensing

No project-wide license file was supplied with this source snapshot. See [asset credits](docs/asset-credits.md) for attribution. Godot and third-party components retain their respective licenses; preserve the engine notices when exporting a Windows release.
