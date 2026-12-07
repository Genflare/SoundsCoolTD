# Edit one tower

Each tower has a stable ID shared by its builder kit, balance file, and model scene. Boltpost is `boltpost`, for example.

| Change | Where it lives |
| --- | --- |
| Model, material, and muzzle placement | Open `assets/towers/models/<id>.tscn` in Godot. The meshes and materials in that scene belong to that tower. |
| Animations | Select the tower scene's `AnimationPlayer`. Edit `build`, `idle`, `fire`, `upgrade`, `idle_upgraded`, or `fire_upgraded`. |
| Upgraded appearance | Edit the scene's `Model/UpgradeTrim` branch. The game displays it after buying the upgrade. An optional art override can point to a completely different upgraded scene. |
| Base balance | Edit `data/towers/<id>.json`. Cost, damage or dice, target mask, range, cooldown, and effects are in this file. |
| Upgrade balance | Edit the `upgrade` object in the same file. Its `cost` is what the player pays to upgrade. Other fields inherit the base tower's values unless the upgrade defines them. |

The roster index at `data/towers/roster.json` holds stable IDs. Builder kits reference those IDs. Edit a data file and relaunch to load its new values. Co-op participants use matching balance files. Cosmetic scenes and clip overrides stay outside the gameplay content fingerprint.

## Use an imported model or alternate upgrade

Import the model into Godot and wrap it in a `Node3D` scene. Add an optional `assets/towers/overrides/<id>.json` file. This Boltpost example maps a base scene, a different scene for its upgrade, and a custom upgraded fire clip.

```json
{
  "scene": "res://assets/towers/custom/boltpost.tscn",
  "upgrade_scene": "res://assets/towers/custom/boltpost_advanced.tscn",
  "aim": "Turret",
  "muzzle": "Turret/Emitter",
  "animation_player": "AnimationPlayer",
  "clips": {
    "fire": "launch"
  },
  "upgrade_clips": {
    "fire": "launch_heavy"
  }
}
```

Use one world unit per tile, a floor-height root, and local **-Z** as forward. The game rotates the optional aim node toward the primary target and uses the muzzle's position for the shot. The default paths are `Model/Aim` and `Model/Aim/Idle/Motion/Muzzle`. The optional `upgrade_trim` path defaults to `Model/UpgradeTrim`. Set a root `shot_color` color metadata value to customize projectile tint. Projectile shapes and sounds use the tower's selected effect style.

The game prefers `idle_upgraded` and `fire_upgraded` when available. The optional clip mappings can select animation-library names such as `weapons/fire`. Leave an individual clip out if the scene needs no animation for that action. Restart the game after editing a scene or override.

## Blueprint source

The 141 initial models were authored from the blueprints in `assets/towers/blueprints/`. The baked scenes are saved as editable source assets and are what the game loads. Rebuild an existing tower scene from its blueprint with `python tools/bake_tower_scenes.py --tower boltpost --replace`. Use `--replace` when deliberately replacing hand edits in that scene. The default bake fills missing scenes and keeps existing scene files.
