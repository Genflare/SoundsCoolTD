# Sounds CoolTD handoff and version control

The full handoff ZIP puts the editable **Source** folder and the runnable **Windows** folder next to each other. All tower blueprints, baked tower scenes and animations, per-tower base and upgrade balance, audio, Godot resources, and maintenance scripts travel with the source.

## Open on another machine

1. Extract the entire handoff ZIP.
2. To play, open **Windows/Sounds CoolTD.exe**. It has the game data embedded.
3. To edit, import **Source/project.godot** in Godot 4.7.1 and press **F5**. The editor regenerates its cache.
4. For technical and design details, open [RUNBOOK.md](../RUNBOOK.md). For a tower model, animation, or balance edit, see [Edit one tower](tower-assets.md).
5. To rebuild the Windows release, install a matching Godot Windows x86-64 release template and use the included **Windows Desktop** export preset. Package all delivered Windows files together.

The handoff carries the game and its source. The local Warcraft III reference archives, playtest logs, editor cache, and each player's reconnect ticket stay on their existing machine.

## Use Git or GitHub

Use **Source** as the repository root, so the exported executable and ZIP stay outside the source history. You can also clone an existing repository and copy the contents of **Source** into the clone before reviewing the diff.

For a new repository, run this from **Source**:

```powershell
git init -b main
git add .
git commit -m "Import Sounds CoolTD"
```

To publish it, create an empty GitHub repository under your account, then use its real clone URL in place of `YOUR_REPOSITORY_URL`:

```powershell
git remote add origin YOUR_REPOSITORY_URL
git push -u origin main
```

Keep `project.godot`, text scenes and resources, import settings, script UIDs, and the assets and data files together. The included Git ignore and attribute rules cover editor and build output and normalize the text formats.

## Pack another handoff

After exporting and assembling a Windows ZIP, run this from the Godot project root with Python 3:

```powershell
python tools/pack_handoff.py --windows-zip "build/Sounds CoolTD Windows.zip"
```

The default output is **build/Sounds CoolTD Full Handoff.zip**. The packer includes the current source and supplied Windows release. Use a Windows ZIP built from the same source revision.
