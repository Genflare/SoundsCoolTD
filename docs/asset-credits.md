# Asset credits

**Sounds CoolTD** is inspired by **wintermaulTD**. Special thanks to Gorly. The supplied Wintermaul One Revolution archives were consulted for mechanics, campaign structure, and numeric reference. The Windows package uses the game’s original visual and sound assets.

| Asset | Authorship and path |
| --- | --- |
| Tower meshes and animations | Original tower blueprints in `assets/towers/blueprints/` produced 141 individual editable Godot scenes in `assets/towers/models/`. The scenes contain their own materials, meshes, and animation tracks. |
| Enemy meshes, gate lights, pine trees and cliffs | Original faceted models from `assets/models/foundry.gd`. The arena uses original snow terrain, route markers, feedback rings, and shot effects. |
| UI, colors and icon | Original project UI. It uses Godot's bundled text fallback and the system Bahnschrift or Segoe UI font when available. |
| Build, upgrade, shot, handoff, escape, wave and result cues | Original synthesized mono WAV assets in `assets/audio/`. |
| Engine | Godot Engine, MIT. The engine’s licensing notice is included in the Windows download. |

## Replace a tower, enemy, or sound

For an individual tower model, animation, or upgraded variant, use [the tower asset guide](tower-assets.md).

Import a `.glb` or create a `.tscn` rooted in a Node3D. Point the existing key in `assets/manifest.json` to the scene resource. Blank paths select the original built-in model. Use one world unit per tile, a ground-level pivot, and local **-Z** as forward. For enemies, a `Body` child enables bob and hit cues. Flyer wings named `WingL` and `WingR` under `Body` inherit flapping. Gates use the same compact footprint and center pivot as the originals. Import replacement audio as WAV or OGG and update the relevant manifest entry. Reload the game after changing the manifest. No game-stat edit is required.
