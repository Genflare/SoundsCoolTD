# Content and balance workflow

The editor and Windows export load the same JSON catalog. Gameplay checks share a SHA-256 fingerprint in co-op. A guest with a different revision or different JSON cannot enter the lobby. Run a fresh session after edits. Matches write local JSONL summaries under `user://balance-logs`. On a standard Windows install, that resolves under `%APPDATA%\Godot\app_userdata\Sounds CoolTD\balance-logs`.

| Change | Files and levers |
| --- | --- |
| Tune the economy | `data/balance.json` has the revision, starting and random gold, wave base and increment, refunds, and lives by player count. The lobby exposes both campaign and timer presets, six health settings including Object HP, and the reference lives presets. |
| Change the campaign | `data/waves/echo_pass.json` (30 waves) and `data/waves/archive_40.json` (40 waves) hold ordered waves. Every active zone uses the same `main` groups, counts, spawn gaps and enemy overrides. Use `endurance_scale` to adjust health and regeneration for difficulties that set `use_wave_endurance_scale` in `data/balance.json`. Use `native_delay`, `native_stagger`, and timing changes in `player_overrides` for seats 2–8. `data/balance.json` also sets countdowns, Extended difficulty modifiers, live building, spawn guard, and the armor matrix. |
| Rebalance a tower | Edit `data/towers/<id>.json` for cost, targeting, attack type, damage or dice, range, cooldown, effects, and the `upgrade` overrides. Upgrade cost and stats are editable in the same file. The roster indexes IDs. A tower may use fixed damage by omitting its dice fields. |
| Add a tower | Register a stable ID in `data/towers/roster.json`. Add its balance file at `data/towers/<id>.json` with base stats and an upgrade object, and its scene at `assets/towers/models/<id>.tscn`. Add the ID to an enabled faction's tower list. Keep its useful range and role visible in the card and tooltip. |
| Add or retire a builder | Add an original entry in `data/factions/roster.json` and reference enabled towers. Set the `family` field for the lobby filter. Builders must have both ground and air coverage. Set `enabled` to false to remove a faction from selection and Random. |
| Retire a tower or enemy | Remove it from all active faction kits or wave groups before setting `enabled` to false. Keep its ID reserved for the same entity. Replacing references and publishing the data together keeps clients on one compatibility version. |
| Add an enemy | Add a stable ID in `data/enemies/roster.json`, an existing visual key, and HP/speed/bounty/route. Reference it in a wave group. The wave can override HP, speed, bounty, armor, armor points, and regen. |
| Change the map | `data/maps/echo_pass.json` defines `serpentine.zone_size` as [length, depth]. Change that one pair to resize every zone. `columns`, `gap`, `margin`, fractional `entry_row`, `exit_row`, `turn_inset`, and relative `obstacles` control the layout. Routes, links, camera framing and tile picking follow the generated geometry. An authored layout can instead provide explicit `size` and `zones`. |
| Replace an asset | Edit the individual tower scene, map an alternate model, or assign its animation clips as described in [edit one tower](tower-assets.md). Use the common manifest for enemies, scenery, and audio. |

Before shipping a content revision, run the rules and progression tests, check all four air milestones and the high-HP spikes at waves 13, 18, 26, and 30, and compare lives, gold, and kills at early, middle, and last seats. Run solo, two-player with kits swapped, and eight-player. Use `tests/archive_and_layout.gd` to check an alternate layout and confirm live replanning, campaign timing and roster references. Keep the original baseline revision available when changing balance. Record each focus area, old values, new values, player count, seed, observations and decision in the balance ledger. Data validation catches unavailable references, duplicate IDs, missing coverage, invalid routes and invalid stat ranges during startup.

## Expansion points

- Add map selection, new balance profiles, an optional endless mode, and authored scenarios through the existing map, wave and preset model.
- Put new combat behavior behind a named, validated effect and exercise it through the shared match simulation. Additional upgrade tiers will need ordered data and UI cost previews before switching from the first build’s two levels.
- Use the content fingerprint alongside the protocol version in release builds. Raise the latter when packet shape or command meaning changes.
