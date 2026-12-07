# Sounds CoolTD runbook

**8 December 2026 · Co-op balance and Random reveal**

## Project rules and direction changes

Keep this runbook current. Whenever scope, a baseline, or a general project rule changes, record the new decision and its reason here, then update affected acceptance checks and implementation notes. Put observations and balance experiments in the balance ledger and promote an approved rule back into this runbook.

| Date | Decision and reason |
| --- | --- |
| 2026-12-07 | Name the project **Sounds CoolTD** and show **Inspired by wintermaulTD** in the game and credits. |
| 2026-12-07 | Replace the ten-wave prototype target with the supplied v1.6 archive’s 30-wave finite campaign scale, spawn counts and air/boss milestones. Use the verified cadence and defer rebalancing to later playtests. |
| 2026-12-07 | Adopt the supplied archive’s raw combat and economy data for the baseline. Keep conversions and inferred values explicit. Use separate presets or a new balance revision for tuning. |
| 2026-12-07 | Create an original, usable visual and audio set in the first build. Register each replaceable scene or audio key separately from rules, including how to replace it and its provenance. |

| 2026-12-07 | Extend the runway in each build zone from 12 to 16 tiles and the board from 64×32 to 80×32. Keep tile scale and the archive combat and economy baseline. |
| 2026-12-07 | Extend Echo Pass to 30×12 tiles per zone. Generate the board, gates, obstacles and lane connections from the layout settings. Allow validated build and sell commands to update ground routes during waves. |
| 2026-12-07 | Make archive preparation timers automatic by default and offer early starts in the lobby. Include all five archived difficulty choices, retain Object HP for playtests, and add the supplied v1.5 40-wave campaign as a selectable option. |
| 2026-12-07 | Match the v1.6 Random pool size with 47 original builders and 141 tower types. Keep the first four kits and author the new kits around the reference’s range of combat roles. |
| 2026-12-07 | Document internet hosting. The host forwards one UDP port. Guests use Join Co-op with the host’s reachable IPv4 and port. |
| 2026-12-07 | Preserve a disconnected guest’s seat and add automatic and manual reconnect. Keep the match running and restore the same seat, towers, gold and live state after the guest verifies their match ticket. |
| 2026-12-07 | Give every tower its own model, animation clips, and base and upgrade balance file. Bake the 141 original tower blueprints into independently editable Godot scenes. Keep existing balance values. Add “Special thanks to Gorly” to the title and credits. |
| 2026-12-08 | Spawn the full wave in every active zone so each builder gets the same native army. Preserve slot timing and archive combat values. The last zone’s own survivors return once to Zone 1, where a second escape costs a shared life. Earlier zones’ survivors cost a life at the last exit. |
| 2026-12-08 | Add host-controlled wave skips and F1–F8 zone shortcuts. Preserve enemy progress when editing a live maze by requiring a route through tiles the enemy has yet to cross in that zone. |
| 2026-12-08 | Replace wave skipping with **Start Wave**. Enable early starts by default in fresh co-op lobbies so the host can begin the current wave once the group is ready. Keep the full countdown available through the lobby option. |
| 2026-12-08 | Use all 47 builder kits in Easy and Normal balance checks. Test whether a straightforward maze and unupgraded towers can finish both campaigns and defeat their final bosses. Use the results to tune the affected difficulties. |
| 2026-12-08 | Extend the two-wall, tier-I balance check to 2, 4, and 8 connected players. Compare arrivals and final escapes at each zone to see what pressure the shared lives pool actually absorbs. |
| 2026-12-08 | Keep Random highlighted as the lobby selection. Roll the actual builder once when the host starts the match and show it in the arena. Apply the 15-gold bonus at the same time. |

## Project brief

Build Sounds CoolTD, an original 3D maze tower defense game inspired by wintermaulTD. Tower placement changes the route ground enemies take. In co-op, every zone spawns the same wave and passes survivors to the next zone. A last-zone native gets one additional pass through Zone 1. Each escaped enemy costs one shared life at the end of its route. Solo uses the same combat, placement and wave systems. Builders are distinct factions with their own tower kits. Players can choose a faction or accept a random draw for a reward.

The first playable is a complete desktop run with simple themed 3D models, solo and direct-IP co-op for **2–8 players**. Eight simultaneous players is a first-build requirement and means **one playing host plus seven guests**. The project is set up to grow into a large faction roster. The balance numbers, the initial faction names and the prototype layout below are starting design choices for this build.

## Decisions and first-build scope

| Area | Agreed direction | First-build choice |
| --- | --- | --- |
| Match flow | Co-op leak handoffs and shared lives for at least eight players, plus solo | Activate the first N zones in sequence. In co-op, the last zone’s exit returns its own enemies to Zone 1 and charges a life for earlier zones’ enemies. Solo is N = 1, with a single exit. |
| Factions | Large roster, with distinct ways to build and an incentive to roll random | 47 original kits across five roles, each with three tower types and one upgrade level per tower. Give a player who locks a random draw **15 starting gold** as an editable default. |
| 3D art | Simple models in theme, made for the game or sourced free | Original low-poly Echo Pass, readable silhouettes, shot and leak feedback, original WAV cues, and a cosmetic replacement manifest. |
| Platform | Player-hosted co-op with a direct-IP option | Windows desktop, Godot 4.7.1, GDScript, Compatibility renderer, ENet and IPv4 for the first LAN/direct-IP check. Additional desktop targets and invite providers can use the same game simulation. |
| Session scope | A working first build today, with content expansion documented | Up to eight simultaneous players, 30- and 40-wave campaigns, four main enemy roles plus a boss, build and upgrade, clear UI feedback, victory and defeat, and a way back to the menu. A public lobby, relay and map editor belong to later milestones. |

The host's connection is the only public endpoint in direct-IP mode. Guests connect outbound and use the host’s public IPv4 and the UDP port. The host runs the router and firewall steps in the [internet hosting guide](docs/multiplayer.md). The first build can prove co-op on loopback or LAN. Internet reachability is a separate check with a host and guest on different networks.

## Local references and environment

| Input | Observed status and use |
| --- | --- |
| `Wintermaul One Revolution v1.6.w3x` (external reference; not included) | 7,149,567 bytes. Read-only inspection decoded entries for map metadata, pathing, JASS triggers, units, abilities, upgrades and strings. The archive also lists terrain and editor triggers. The wave table, enemy overrides, economy triggers, representative tower fields, and damage multipliers were audited. Full custom ability and inherited-field reconstruction remains reference research. |
| `Wintermaul One Revolution v1.5.prot.w3x` (external reference; not included) | 10,815,182 bytes. Direct read-only inspection decoded the named JASS, unit, ability, upgrade, string, metadata and balance members. The actual trigger confirms 40 finite waves even though the older help text still says 30. |
| Classic Wintermaul | Both files above are from the **One Revolution** branch. Use Navi's sequential co-op rule as the project specification. A classic archive or replay can refine the reference notes later. |
| Godot | The installed Windows editor reports `4.7.1.stable.steam` at `D:/Games/Steam/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe`. Matching Windows x86-64 release templates are present under the Steam editor’s self-contained editor data. |
| Workspace | The original development workspace contained the two reference map archives. This public repository contains the Godot source and runbook; the Warcraft III archives are excluded. |

Use the supplied Warcraft III maps as research inputs. Author the playable board, faction identities, tower models, effects, sounds and game data for this project. Keep the reference archives local and ignore `*.w3x`, `*.w3m` and `*.w3g` in the eventual repository. Record reference findings in terms of mechanics, tradeoffs and measured pacing. [Warcraft III map format](https://corepunch.github.io/open-realm/games/warcraft-3/file-formats/map/) · [Wintermaul One changelogs](https://wintermaul.one/changelog/)

### Archive audit and baseline

The local v1.6 archive’s active classic table has **30 waves**, and its victory trigger fires before spawning wave 31. Endless is a separate branch that reuses levels 1–29. Air occurs on **5, 14, 23 and 28**. The standard main schedule has **20 ground, 15 air and one boss**, starts after **0.15 seconds**, and repeats at **0.35 seconds**. The supplied v1.5 archive has a 40-entry table and wins when the counter advances to 41. Its legacy help text still says 30. The official 40-wave listing agrees with this v1.5 file.

The v1.5 data keeps the same first 30 object IDs, typically gives those waves 20% higher base HP, uses 45/20-second prep, and adds air waves 31 and 37 and a 590,000-base-HP boss on 40. The major HP spikes at waves 13, 18, 26 and 30 share their HP with v1.6. Both archives carry the same damage-matrix file. The v1.6 Random pool is configured for 47 candidates. The v1.5 difficulty path also modifies enemy speed and armor and reduces tower damage. The v1.6 initialization and round triggers set **100 starting gold**, **50 lives**, **80/20-second** prep windows, **14 gold after wave one with +4 each subsequent wave**, and a **75%** sell refund. The default finite setup sets **200% HP**. The explicit difficulty menu exposes Easy ×2, Normal ×3, Hard ×4, Insane ×5 and Impossible ×6 HP, and the lives menu offers 50/40/30/20/10/1. The project's Object HP preset exposes the raw 100% scale. Random is uniform from the enabled factions and pays the project's 15 gold reward once at start. The 15-gold Random draw reward is specific to Sounds CoolTD.

The extracted wave objects start at **27 base HP**, with spikes at **4,400** on 13, **20,000** on 18, **37,500** on 26, and **220,000** on 30. Inherited speed, armor category and bounty remain identified as assumptions where the archive supplies no override. Echo Pass uses **128 Warcraft III units per cell**, the map's explicit damage multiplier rows, seeded attack dice, regenerative units, armor points, and a configurable spawn guard. The archive campaign’s standard counts apply to every active zone. Obstructions in each zone give builders a place to anchor an early maze.

The first four original builder kits use representative archive attack-stat pairs. The expanded roster adds 43 authored kits using comparable cost, range and cadence bands. Their identities, models, footprint and shared effects are authored for Sounds CoolTD. The full extracted wave matrix, tower object IDs, translation decisions and trigger references are recorded in the [archive audit](docs/reference-notes.md). The local archive is the campaign authority. [Wintermaul One official site](https://wintermaul.one/) · [Public 1.5 changelog](https://wintermaul.one/changelog/1-5/)

## Player flow

1. Open to **Solo**, **Host Co-op** or **Join by IP**. A co-op lobby shows the endpoint, eight seats, faction and ready state. The host can start with any 2–8 connected players when everyone is ready. Solo goes straight to builder selection and placement.
2. Choose a faction or press **Random builder**. The Random button stays highlighted with the 15-gold bonus and each lobby shows the seat as **Random**. The Random choice locks on selection. **Ready** still works. When the match loads, show the rolled builder and its kit and apply the bonus exactly once. Solo uses the same selection and reveal.
3. Enter the preparation phase. Show gold, lives, wave number, next-wave types, ownership and route preview. Hover to see the tower footprint and range. Place, upgrade or sell towers on your own tiles. Show a reason when a placement fails. The Classic 80/20-second and Extended 45/20-second countdowns automatically start each wave. The co-op host can choose **Start Wave** or press **Space** during the countdown to begin the current wave immediately. New co-op lobbies enable this option. The host can turn it off, and solo players can enable it from their lobby.
4. Spawn the same enemy counts and types in each active zone, with staggered starting times. Towers attack automatically. Ground enemies follow the current maze. Flyers follow a known route over towers. Readable silhouettes, health bars and hit cues make it clear what is getting through.
5. Hand off survivors in seat order, preserving identity, remaining HP and unexpired statuses. On reaching the last zone’s exit, enemies spawned there return to Zone 1’s inbound gate in co-op. Charge one life if they escape Zone 1. Charge earlier zones’ enemies one life when they leave the last zone. Solo charges one life at its own exit.
6. After all scheduled spawns and live enemies are resolved, finish the wave and grant base gold. Zero lives ends the match immediately. Clearing the final wave with lives left wins. The result screen shows waves cleared, enemies defeated and leaks. Use **Play Again** or **Back to Menu** from there.

## Board and placement

- **Original layout.** Generate a `136×32` cell valley with `30×12` build zones. Set zone size, columns, margins, gaps, gate offsets and obstacle strips in `data/maps/echo_pass.json`. Arrange eight comparable build zones in two rows of four, linked by clearly marked mountain passes in a serpentine route. Offset each entry and exit to create room for bends. Use snowbanks, cliff edges and paved gates to show the grid without a heavy overlay. Frame the local zone at the start. A zone button or **F1–F8** moves the camera to an active zone. Building remains limited to the player’s own zone.
- **Separate logical grid and 3D visuals.** Use `Vector2i` cells and map them to X/Z positions. The visual mesh never decides where an enemy moves. Store an ordered zone list with buildable and walkable cells, a native spawn, an inbound gate and an outbound gate per zone. The last active gate handles exits and last-zone native returns. Reserve spawns and gates from building.
- **Validate a placement before charging.** Verify phase, owner, funds, tower availability, occupancy and the required paths. Temporarily mark the cell blocked on the planning grid and calculate every active route. Reject if any spawn loses its route to the next gate or final exit. Refund nothing on a rejected request because no coins were removed. Use four-way movement and a consistent tie-break order.
- **Live maze validation and anti-juggling.** Every spawn, gate and active ground enemy must retain a route. Refuse placement on the segment a ground enemy is crossing. Track crossed cells per enemy during each zone traversal. A live route starts at the enemy’s next tile and excludes previously crossed cells. Refuse a placement that leaves no forward route. A sell reopens the tile and any new route still follows the same rule. The enemy keeps its position, HP and identity. Unvisited cells remain available for maze changes. Flying paths and inter-zone links stay fixed. Set `live_building` in the balance data to choose whether editing is open during combat.
- **Equal spawns and handoffs.** Use the wave’s `main` groups for all active seats, including air and bosses. Seat 1 starts after `spawn_delay`. Later seats use the wave’s `native_delay`, `native_stagger` and any timing overrides. Incoming survivors add pressure separately. The last zone returns its own survivors directly to Zone 1’s inbound gate. Reset the crossed-cell history for an enemy entering a new zone.
- **Flying.** Use an authored route through the same logical stages at a different height. Towers with air targeting can engage them. Terrain and tower footprints do not change their route. Announce air in the wave preview.

A four-way reverse breadth-first search from each destination is enough for these board sizes. It can supply distance and next-step information to every origin. Godot's `AStarGrid2D` is a suitable alternative if it produces a stable path and validates every required route. [Godot AStarGrid2D](https://docs.godotengine.org/en/4.7/classes/class_astargrid2d.html)

## Original four builders

Every faction can deal with ground packs, flyers and bosses. Each should offer a reason to build the maze differently. Give useful role tags and targets in the purchase tray. Use the names and prices below as playtest placeholders.

| Faction | Starter | Specialty | Air coverage |
| --- | --- | --- | --- |
| **Hearthward** | **Boltpost, 8 g.** Fast single-target bolts. | **Longbow Stand, 80 g.** Long-range ground siege. | **Sky Pylon, 40 g.** Rapid air-only piercing. |
| **Frostglass** | **Shard Beacon, 10 g.** Frost slow. | **Prism Mortar, 40 g.** Splash against clustered targets. | **Rime Spire, 40 g.** Air-only magic and slow. |
| **Cinderforged** | **Ember Pot, 10 g.** Short-range splash. | **Kiln Cannon, 40 g.** Cannon blast for tougher waves. | **Spark Fan, 50 g.** Air-only burst and splash. |
| **Stormthread** | **Coil Ward, 10 g.** One-bounce arc. | **Relay Rod, 50 g.** Long-range focus fire. | **Cloudhook, 40 g.** Air-only piercing. |

Each tower has its own balance file, including its base values and one upgrade object. Costs, combat stats and any effects can be edited per tower. Show target flags, damage type, effective range, expected damage and cooldown. Upgrade previews show changed stats and cost. Stacking slows use the strongest unexpired effect. The default target is the closest eligible enemy to the final exit, with the enemy ID as a tie-breaker.

The roster groups Marksmen, Artillery, Control, Arc and Sky builders. Attack variants include volley fire, armor reduction and burning in addition to splash, slow and chained attacks. For Random, the lobby carries the Random choice. At match start the host samples uniformly from the enabled factions and sends the resolved builder with the arena state. Rejoining an active match restores that builder. Future mixed kits or rare sidegrades can use a separate optional mode and their own balance notes.

## Economy and campaign settings

Keep the archive baseline for prices, nominal enemy HP, armor, economy, and progression. Apply the current difficulty’s wave modifiers to the nominal combat values. Early construction has to account for air on wave 5. Each player opens with **100 gold**. An enabled builder drawn through Random gets the project’s **15-gold** bonus once, for **115 gold** at match start. Any tower kill pays the owning seat the enemy’s configured bounty, including a kill from its burning effect. The team receives **14 gold per seat** after wave one, **18** after wave two, then **+4** each wave. Pay the wave award equally to all seats after resolving the full wave, including disconnected seats whose match zones are still active.

**Build, upgrade and sell.** Click a tower card or use its hotkey to select it, then click an owned buildable tile. Buying deducts the card price once, after the route and occupancy checks pass. Click one of your towers to see its upgrade and sell controls. The upgrade is one paid tier and keeps the tower on its tile. Sell returns **75% of the total paid for that tower**, rounded down, and frees the tile immediately. For example, an 8-gold Boltpost with its 150-gold upgrade sells for **118 gold**. Builds, upgrades and sells are open during preparation and during combat when live building is enabled. A failed action spends nothing. At zero shared lives, building closes and the match ends.

The host or solo player can set campaign, difficulty, lives and early-start behavior in the lobby. The five Classic difficulty multipliers apply to both campaigns. Easy and Normal also multiply each wave’s health and regeneration by the wave’s `endurance_scale`. Normal uses an additional endurance modifier of 0.85 in Classic and 0.75 in Extended. Normal enemies have 27.5% more HP than Easy in Classic and 12.5% more in Extended. Extended Normal also increases armor and movement speed and reduces tower damage. Changing any lobby option clears Ready so players can review the new match. See the [archive audit](docs/reference-notes.md) for the original modifiers.

Keep counts, stagger, gold, armor, damage dice, regeneration, timing and lives in data. The host records each wave's unit counts, gold, purchased towers, final-life loss, and handoff HP and status. Check early air coverage and the large health spikes before proposing a different baseline. Read the [content and balance workflow](docs/content-workflow.md) and the [balance ledger](docs/balance-ledger.md).

### Basic-maze balance gate

Test each of the 47 builders with a manual pick at **Easy** and **Normal** (medium), in both Classic and Extended. The solo arena isolates the individual kit. Use 50 lives, the normal gold economy, 30×12 zones, and two alternating starter-tower walls. Add specialty towers along the route and air towers near the flight line. Buy during preparation and use the three tier-I tower types from the builder’s kit. Keep the maze shapes simple and leave paid upgrades, sells and live rerouting out of the benchmark.

Count a pass when the kit finishes the campaign with lives left and kills every campaign boss, including the first colossus on Extended wave 30. The game still allows escape losses under its regular shared-life rules. Track wave reach, lives, leaked HP, air rounds and boss outcomes separately. Compare the same placements and combat seed across balance revisions.

Run `tests/basic_maze.gd` from the project with Godot 4.7.1. Defaults cover the full roster, both campaigns, Easy and Normal, and seed 5. Give a slice `--from=1 --to=16` to divide the checks. Set `--output=build/basic-maze.json` for the JSON report. Start the Windows editor as a waiting process so the run completes and writes its report.

~~~powershell
$godot = 'D:/Games/Steam/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe'
New-Item -ItemType Directory -Path build -Force | Out-Null
Start-Process -FilePath $godot -Wait -ArgumentList '--headless --path . --script res://tests/basic_maze.gd --log-file build/basic-maze.log -- --output=build/basic-maze.json'
~~~

Add `--archive-baseline=true --stats=tests/fixtures/pre-balance-tier1.json` after the `--` separator to repeat the pre-tuning checks with the previous tier-I stats and the archive wave values. Use `--builders=hearthward,frostglass` to focus on named kits, and `--seed=17 --step=0.0166666667` for a second combat seed at 60 simulation steps per second.

Use `endurance_scale` on a wave when several kits share a bottleneck. Opt in by setting `use_wave_endurance_scale` on the applicable difficulty presets. Health and regeneration use the same scale. Keep spawn counts, movement, armor data and nominal object values available for the archive baseline and the harder presets. Adjust a tower’s own tier-I values for a specific builder weakness, preserve its intended role, and rerun its full kit on both difficulties. The runbook and balance ledger record the accepted changes and their measured outcomes.

The pre-tuning rules produced zero passing trials across the 188 combinations. The largest early losses came from fast packs and fortified heavies. The Extended campaign also concentrated losses on late armored waves and the wave-31 and wave-37 flyers. The revised rules change enemy endurance on Easy and Normal and base damage or range on 67 towers. Tower costs, income, rewards, explicit upgrades, attack roles, spawn counts, and countdowns keep their prior values. For example, the Classic boss’s raw 220,000 HP yields 15,400 HP on Easy and 19,635 HP on Normal. The Extended boss’s raw 590,000 HP yields 5,782 HP on Easy and about 6,505 HP on Normal, with its armor preserved.

### Builder results

All **188 of 188** test runs passed under the revised data. All **282 expected bosses** were defeated. The table shows remaining lives out of 50 in each solo run. Grey Crucible had the narrowest Extended Normal finish at 5 lives. Its same two-wall setup also passed on a second seed at 60 simulation steps per second with 6 lives.

| Builder | Classic Easy | Classic Normal | Extended Easy | Extended Normal |
| --- | ---: | ---: | ---: | ---: |
| Hearthward | 50 | 50 | 47 | 13 |
| Frostglass | 50 | 50 | 45 | 21 |
| Cinderforged | 50 | 50 | 50 | 36 |
| Stormthread | 50 | 47 | 49 | 34 |
| Juniper Guard | 50 | 50 | 50 | 45 |
| Tin Lantern Guild | 50 | 50 | 50 | 50 |
| Flintwatch | 50 | 49 | 32 | 10 |
| Pearl Couriers | 35 | 22 | 35 | 13 |
| Amber Surveyors | 50 | 50 | 50 | 46 |
| Hollowreed Wardens | 50 | 50 | 50 | 50 |
| Whitecap Regiment | 50 | 50 | 50 | 48 |
| Duskmill Scouts | 50 | 50 | 50 | 50 |
| Red Sash Company | 50 | 50 | 50 | 50 |
| Lantern Coast | 50 | 50 | 50 | 50 |
| Copper Quarries | 50 | 50 | 49 | 29 |
| Grey Crucible | 50 | 46 | 34 | 5 |
| Basalt Foundry | 50 | 50 | 36 | 13 |
| Saltstone Legion | 50 | 47 | 50 | 19 |
| Kilnrail Company | 50 | 50 | 50 | 48 |
| Rust Orchard | 50 | 47 | 50 | 31 |
| Sunken Bells | 50 | 50 | 50 | 50 |
| Ochre Jackals | 50 | 50 | 50 | 50 |
| Snowwell Circle | 50 | 50 | 50 | 34 |
| Moss Oath | 50 | 50 | 50 | 50 |
| Pale Fen Coven | 50 | 39 | 50 | 31 |
| Moonwater Company | 50 | 50 | 50 | 47 |
| Glacial Cartographers | 50 | 50 | 50 | 50 |
| Obsidian Physicians | 50 | 50 | 50 | 38 |
| Quiet Briar | 50 | 50 | 50 | 50 |
| Vesper Ring | 50 | 41 | 50 | 32 |
| Whitewater Order | 50 | 50 | 28 | 11 |
| Still Archive | 50 | 50 | 50 | 50 |
| Paperbolt Runners | 50 | 50 | 50 | 47 |
| Quartz Choir | 50 | 50 | 50 | 50 |
| Blue Current | 50 | 50 | 50 | 50 |
| Gloam Engineers | 50 | 50 | 50 | 50 |
| Fulgur Fleet | 50 | 50 | 32 | 24 |
| Cloudsmiths | 50 | 50 | 50 | 50 |
| Scarlet Semaphore | 50 | 50 | 50 | 50 |
| Indigo Ferrymen | 32 | 22 | 39 | 9 |
| Brass Aviary | 50 | 50 | 50 | 46 |
| Kitewrights | 50 | 50 | 50 | 50 |
| Northwind Pilots | 50 | 50 | 50 | 50 |
| Halo Salvagers | 50 | 50 | 50 | 50 |
| Ashwing Caravan | 50 | 50 | 50 | 42 |
| Aster Observatory | 50 | 50 | 50 | 50 |
| Frost Gull Alliance | 50 | 50 | 25 | 20 |

### Co-op basic-maze test

Use independent ENet peers over IPv4 loopback. Test both campaigns on Easy and Normal with 2, 4, and 8 players and shared 50 lives. The host uses seed 5. The test gives each player the solo benchmark’s alternating starter walls, specialty coverage and nearby flight-line defenses using the normal build command. It mirrors the layout for westbound zones. All placements happen during preparation at tower tier I.

The mixed roster takes the first entries needed from Hearthward, Grey Crucible, Cloudsmiths, Flintwatch, Pearl Couriers, Indigo Ferrymen, Whitewater Order and Frost Gull Alliance in that order. Extended Normal is also tested with Grey Crucible at every seat. Every peer checks the complete local spawn count, all campaign boss kills and a shared result. Arrivals count enemies received from another zone, including last-zone natives returning to Zone 1. Interceptions count those arrivals that die while routed through the receiving zone. Final escapes cost one shared life and are attributed to both the exit and the enemy’s home zone.

Run `tests/verify.ps1 -Godot <editor-path> -Scenario basic_extended_normal -Players 8 -Port 7848` from the project root. The other scenarios are `basic_classic_easy`, `basic_classic_normal` and `basic_extended_easy`. Supply `-Builders grey_crucible` for the repeated Grey Crucible roster or a comma-separated list for one builder per seat. Each peer’s `BASIC_COOP` line reports the totals. The test directory’s `host-0-userdata` contains the host’s balance log with each wave’s arrivals, departures and final escapes.

#### Co-op results

The mixed roster cleared all 12 cases and defeated all 84 bosses. The table counts every successful inter-zone arrival, including returns to Zone 1. Lives are out of 50.

| Players | Campaign | Difficulty | Lives left | Arrivals | Returns to Zone 1 | Bosses defeated |
| ---: | --- | --- | ---: | ---: | ---: | ---: |
| 2 | Classic | Easy | 50 | 0 | 0 | 2 |
| 2 | Classic | Normal | 50 | 6 | 5 | 2 |
| 2 | Extended | Easy | 50 | 22 | 18 | 4 |
| 2 | Extended | Normal | 47 | 84 | 49 | 4 |
| 4 | Classic | Easy | 50 | 0 | 0 | 4 |
| 4 | Classic | Normal | 50 | 6 | 1 | 4 |
| 4 | Extended | Easy | 50 | 24 | 20 | 8 |
| 4 | Extended | Normal | 50 | 110 | 46 | 8 |
| 8 | Classic | Easy | 50 | 28 | 0 | 8 |
| 8 | Classic | Normal | 50 | 55 | 0 | 8 |
| 8 | Extended | Easy | 50 | 90 | 24 | 16 |
| 8 | Extended | Normal | 40 | 252 | 30 | 16 |

Extended Normal had the most pressure. Each cell below shows **arrivals / intercepted arrivals / lives lost at that zone’s exit**. A dash means the seat was inactive.

| Zone | 2 players | 4 players | 8 players |
| ---: | --- | --- | --- |
| 1 | 49 / 49 / 0 | 46 / 46 / 0 | 30 / 30 / 0 |
| 2 | 35 / 32 / 3 | 31 / 31 / 0 | 54 / 54 / 0 |
| 3 | — | 33 / 33 / 0 | 33 / 33 / 0 |
| 4 | — | 0 / 0 / 0 | 0 / 0 / 0 |
| 5 | — | — | 34 / 34 / 0 |
| 6 | — | — | 50 / 50 / 0 |
| 7 | — | — | 15 / 15 / 0 |
| 8 | — | — | 36 / 26 / 10 |

- In the two-player mixed run, three flyers from Zone 1 escaped Zone 2 on wave 37. Zone 1 stopped all 49 returns.
- In the four-player mixed run, upstream towers intercepted every forward leak before Zone 4. Zone 1 had 46 returns to defend.
- In the eight-player mixed run, Zone 8 lost six lives on wave 31 and four on wave 37. All ten came from Zone 7. Zone 1 stopped all 30 returns.

The all–Grey Crucible stress runs finished Extended Normal with **25, 21, and 22 lives** at 2, 4, and 8 players, respectively. Wave 37 caused the shared pool losses in all three. Zone 1 lost 13 lives to returned flyers in each stress run. The last zone lost 12, 16, and 15 lives. At eight players, Zone 7 received 39 additional flyers on wave 37 alongside its 20 native spawns. The current balance passed the mixed and stress rosters, with every boss defeated.

## Multiplayer and simulation

| Area | First implementation |
| --- | --- |
| Transport | One playing listen host plus seven remote clients through Godot `ENetMultiplayerPeer`. Reserve seat 1 for the host and set `max_clients` to 7 on a configurable UDP port, default `7000`. **Join by IP** asks for address and port. For loopback use `127.0.0.1`. For LAN use the host's LAN address. Show bind, timeout, full lobby and version mismatch errors. |
| Authority | The host owns seats, faction rolls, phase, money, placements, pathing, waves, health, combat and lives. Solo calls the same simulation locally. The host uses the sending peer's assigned seat to validate guest commands before spending any resources. |
| State updates | Reliable messages for lobby, selected faction, accepted commands, spawn and removal, wave boundaries and results. Send compact periodic position and health snapshots for live enemies and interpolate their positions on guests. Assign stable IDs and match/sequence references so a stale snapshot cannot revive an enemy or change a finished match. Start around 10 snapshot updates per second and adjust if visuals warrant it. |
| Match lifetime | Accept new players while the lobby is open. Begin when 2–8 connected players share the same protocol/content version and are ready. Lock the ordered zones and builders at match start. During the match, only a player with that seat’s valid ticket can rejoin. The host ends the session when they leave. Host migration and public matchmaking are future work. |
| Guest reconnect | Keep the disconnected seat’s zone, towers, gold, faction, resource awards and route. Towers continue to attack and waves keep advancing. A guest retries for about 25 seconds after the connection reports a drop. **Reconnect to Last Match** in the menu works after relaunch on the same Windows profile while the host still has the match open. The host sends the reclaimed seat a fresh snapshot with the current phase, lives, towers, routes and live enemies. No repeat starting gold or Random payout occurs. |
| Internet hosting | With a reachable public IP, allow the game's UDP port through the host firewall and forward that UDP port if the router requires it. A LAN test does not establish internet reachability. Carrier-grade NAT can block inbound access. Add invitations and a relay fallback after platform choice, keeping the board and simulation independent from transport. |

Use the common command path for `select_faction`, `ready`, `place_tower`, `upgrade_tower`, `sell_tower` and `start_wave`. Use reliable ordering for build commands. The authority accepts early starts only from the host or solo player during preparation when early starts are enabled. All connected peers enter combat for the same wave. The return to Zone 1 updates the enemy’s position on a reliable handoff event. Keep per-attack projectiles and animation purely visual where possible. [Godot multiplayer](https://docs.godotengine.org/en/4.7/tutorials/networking/high_level_multiplayer.html) · [Godot ENetMultiplayerPeer](https://docs.godotengine.org/en/4.7/classes/class_enetmultiplayerpeer.html) · [Steam relay option](https://partner.steamgames.com/doc/features/multiplayer/steamdatagramrelay)

The reconnect ticket is generated by the host and sent only to the assigned guest. It is cached locally for the most recent active co-op match. Each match has its own ticket roster. A new lobby or match invalidates the old roster. A guest who leaves before match start can join the lobby again and select a builder. If the host's game closes unexpectedly, reconnect attempts time out because no surviving process owns the match. When the host uses **Back to Menu**, connected guests receive the session-ended message. See the [direct-IP guide](docs/multiplayer.md) for normal internet setup.

## 3D visual and animation pass

- **Board.** Simple snow-covered stone terrain, navy shadows, matte slate towers, warm torches and a distinct amber final gate. Use a fixed three-quarter camera with room to pan or zoom between zones. Prefer an orthographic camera for reliable tile picking. Place scenery beyond walkable cells, keep silhouettes clear against snow and show the center pass on camera.
- **Models.** Load each tower by ID from its own `Node3D` scene in `assets/towers/models/`. The scene owns its mesh, aim, muzzle, projectile tint, upgraded appearance and animation clips. Stone gates, snow pines and cliffs come from the environment asset set. Create four enemy silhouettes using simple meshes or a small licensed model set. Keep scouts compact, runners lean, heavies broad and flyers visibly elevated. Give the boss greater size and stronger visual contrast. Keep the logic and grid footprints independent from model import size.
- **Motion and feedback.** Rotate heads toward the current target. Give a bolt launch, mortar recoil and air burst different shapes. Add tiny hit flashes, cooldown cues, movement bob or a walk cycle, a short disappearance effect and a readable leak cue at each gate. Show a distinct arrival when an enemy returns to Zone 1. Change the life counter when an enemy escapes at the end of its route. Use subtle colors and shape cues alongside the ground/air labels.
- **Sourcing.** [Kenney Tower Defense Kit](https://kenney.nl/assets/tower-defense-kit) supplies CC0 3D medieval defense pieces. [Quaternius Ultimate Monsters](https://quaternius.com/packs/ultimatemonsters.html) supplies CC0 animated enemies. [Quaternius Medieval Village MegaKit](https://quaternius.com/packs/medievalvillagemegakit.html) supplies CC0 scenery with a free subset. Use GLB/glTF where available. Keep license text with imported files and record source, pack, file and license in asset credits. Original Godot primitives are the fallback if sourcing takes time.

## Implementation order and ownership

| Pass | Build | Exit before moving on |
| --- | --- | --- |
| 1 · Bootstrap | Create the Godot project, main menu and blank arena. Establish data folders and a shared game-state interface. Add the map grid, camera and pointer-to-cell placement. Start with simple 3D geometry. | F5 opens the menu and reaches a readable solo arena. Mouse selects the intended cell. |
| 2 · Graybox solo | One faction, one ground tower, one wave. Implement route validation, spawn, attack, cash, upgrades, sell, gate life loss and terminal win/lose states. | A valid tower undeniably changes the path. A blocking tower is refused. An enemy exiting solo costs one life. |
| 3 · Direct-IP co-op | Add an eight-seat lobby, faction/ready flow, host command handling, the full ordered zone chain and state snapshots. Use two processes first to debug the handoff. Then run the same code with all eight seats connected. | A damaged survivor retains identity and HP through the chain, interception preserves lives, and a final escape costs exactly one shared life on every peer. The normal lobby admits seven guests and refuses a ninth total player. |
| 4 · Content and balance | Finish the original kits and builder expansion, four enemy roles plus bosses, both campaign lengths, upgrade descriptions, Random payout and economy summaries. | The full solo and co-op loops reach results. Every kit has a starter and reachable anti-air before the first flyer wave. |
| 5 · Visuals and release | Apply original themed models and motion, add readable placement and results UI, complete credits and a short quick-start README, then run final smoke checks. Export Windows if a matching template is available. | A fresh viewer can launch, build, pick a faction, identify a leak, finish a run and start another. Save the verified source and the build if exported. |

The project lead owns the grid, simulation, protocol, integration and release checks. If work is delegated, the art package can own `assets/models/` and presentation scenes after cell scale, axes and names are agreed. A content package can own faction/wave data and the balance ledger after the fields are fixed. Give each package an acceptance example and keep scene integration with the lead.

## Content structure and expansion

| Surface | Workflow |
| --- | --- |
| `data/maps/` | Change the serpentine layout definition or provide explicit zones. Buildable rectangles, gates, obstacles and sequenced connectors derive from the layout. To add a map, author different topology and give every supported spawn a valid route for all supported player counts. Check the active exit for 1, 2 and 8 seats. |
| `data/factions/`, `data/towers/` | Keep stable IDs in the roster and individual base stats, upgrade overrides and effects in `data/towers/<id>.json`. Use the validated JSON catalog consistently. Build new factions from shared behaviors such as single-target, slow, splash and chain. Add a new behavior only when it changes how the faction plays. |
| `data/enemies/`, `data/waves/` | Define HP, speed, route type, bounty, presentation key and the spawn groups every zone uses. Tune seat timing with `native_delay`, `native_stagger` and per-player-count timing overrides. Use the lobby’s health and life presets for match difficulty. |
| `scripts/game/`, `scripts/net/`, `scenes/` | Keep core rules, network entry points and presentation understandable on their own. A cosmetic/model swap should require only a reference and asset change. Keep transport out of balance definitions. |
| `assets/`, asset credits | Track only used assets and their source licenses. Keep pivots at floor contact and local -Z facing forward. Each tower resolves a unique scene and optional overrides by ID. See [edit one tower](docs/tower-assets.md) for model replacement, clip names and regeneration. Store future source models alongside runtime exports when they are cleared to share. |
| GitHub | Add a Godot ignore file for cache, exports, reference archives and local captures. Commit the project file, scenes, dependencies or version pins, data, UID files, credits and runbook. Keep the visible project name and repository owner/visibility as publication decisions. |

Expand next by adding maps and builder kits in small batches. Give each faction a distinct preferred maze shape, early economy, swarm answer, air answer, durable-target answer and upgrade tradeoff. Keep the random pool controlled by enabled faction IDs and check new content in solo, in swapped seats, and with eight players. The ordered zone list can support bigger layouts later if playtesting calls for them. Add platform invites or a relay after the core match works and the release platform is chosen.

## Acceptance and smoke checks

- **Local boot and art.** Import the clean source with Godot 4.7.1. Open the normal menu, then Solo and Host Co-op. Confirm the board and enemy/tower silhouettes are readable and the camera picks tiles at zone edges. Add a screenshot of a match in progress to the handoff if available.
- **Rules.** Valid placement reroutes the preview and deducts the right amount. Refuse insufficient funds, reserved tiles, sealed paths, backtracking and another player’s cell. Sell restores the tile. Upgrades apply their stats and cost immediately. Check that the host can start the current wave early when enabled, that guests cannot start it, and that turning off early starts preserves the automatic countdown.
- **Two-player smoke check.** Run two independent processes through Host and Join. Use F1 and F2 and confirm both peers see the current wave start early and spawn its units. Drive an earlier-zone survivor to the last exit and a last-zone survivor through the return gate and Zone 1. Verify their ID, HP and unexpired statuses on handoff and one deduction per final escape. Test automatic reconnect and restarting the guest during combat.
- **Eight-player acceptance.** Run one listen host and seven guest processes through the same ENet and command paths. Give each active zone one fixture scout. Verify the Player 1 scout crosses seven handoffs, arrives at the last exit and costs one life. Verify that only the last zone’s own scout returns to Zone 1 and charges one life when it escapes. Confirm the same wave and result on all connected peers, refusal of a ninth player and preservation of a departing guest’s zone. Record the network scope.
- **Progression.** Finish a full 30-wave solo run and a complete eight-player co-op run. Check manual selection, Random’s visible lobby selection and arena reveal, the single bonus payout, a flyer, a boss, victory, defeat and restart. If a build fails an acceptance item, record which one and either fix it or report that gap explicitly.
- **Handback.** Report the launch instructions, completed modes and factions, the exact network verification done, asset provenance, and the source/build locations. The source should run from the pinned editor. The standalone Windows package uses the matching x86-64 release template.

Once `project.godot` exists, open the folder in Godot and press F5. From this folder the installed editor can also be launched with:

```powershell
& 'D:/Games/Steam/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe' --path . --editor
```

### Current build verification

| Check | Result |
| --- | --- |
| Source, package and layout | Godot source import and standalone Windows launch passed. A generated 22×10 test layout with three columns kept valid routes for 1, 2, 4 and 8 active zones. Live edits preserved enemy progress and rejected a placement that would force an enemy to revisit crossed tiles. |
| Roster, timers and spawning | All 47 builders have three towers and passed starter placement. All 141 tower scenes have independent animation clips. The campaign tests exercised all difficulties, 80/45-second opening countdowns, 20 seconds between waves, and equal spawn rosters across eight seats for all 70 authored waves. |
| Basic-maze solo progression | All 47 builders finished Classic and Extended on Easy and Normal, using their unupgraded kits, with every boss defeated. See the [per-builder results](#builder-results). |
| Co-op progression | The mixed tier-I roster cleared both campaigns on Easy and Normal at 2, 4, and 8 connected players. All–Grey Crucible teams also cleared Extended Normal at each size. See [the leak totals and seat breakdown](#co-op-results). |
| Random builder | Rendered tests in solo and with a co-op host and guest verified the highlighted lobby button, a seat labeled Random, and the builder reveal with the gold bonus in the arena. |
| Early starts and shortcuts | Two rendered peers switched zones with F1/F2 and saw the current wave begin and spawn its enemies before the timer expired. The simulation refused an early start from a guest or during combat and kept the automatic start when early starts were disabled. |
| Handoff and reconnect | Two- and eight-player fixtures agreed on handoffs, one life per escape and the last zone’s return. Automatic retry and guest restart recovered the original seat, live enemies and ability to sell. A fresh guest could not claim the seat. |
| Network scope | Network checks used IPv4 loopback on one machine. LAN and public internet play remain unverified. |

### Prior verification for 16-tile zones

| Check | Observed result |
| --- | --- |
| Board and Windows build | The fresh Godot 4.7.1 source import and the standalone Windows launch passed. The rendered smoke check used the normal solo controls to buy and place five towers and start combat. |
| Classic Easy solo | Stormthread cleared all 30 waves with 17 lives. A no-build run ended in defeat at zero. The same scripted strategy ended after wave 15 with Hearthward and after wave 8 with Frostglass and Cinderforged. Those are initial playtest observations, not changes to the archive baseline. |
| Two peers on loopback | Both menus completed the usual host/join flow. Both peers saw placement and wave start. The targeted ENet scenario passed one damaged, slowed scout through the boundary, intercepted a second survivor, and deducted one life for the final escape. Host shutdown returned the guest to the menu. |
| Eight peers on loopback | One playing host and seven guest processes completed all 30 waves with 47 lives and reached the rematch lobby. The host logged one ENet send error during simultaneous test-client teardown. A separate test preserved a departing guest's zone, retained identity and damage through seven handoffs, deducted one shared life, and refused an extra guest. |
| Versions and environments | Mismatched content was rejected. Direct-IP checks used localhost IPv4. LAN and public internet reachability are still unverified. Visual tests used Godot's dummy audio driver in the workspace. |

Run the reproducible PowerShell checks from the project root using `tests/verify.ps1 -Godot <editor-path>`. The scenario choices are `classic` for the baseline solo playthrough, `local` for Object HP solo, `chain` for targeted handoff, `full` for 30-wave co-op, `extended` for 40-wave co-op at Classic Easy, `extended_object` for the 40-wave raw-HP preset, and `mismatch` for content rejection. `tests/verify-reconnect.ps1 -Godot <editor-path> -Scenario automatic` tests retry from the same process. Use `-Scenario restart` to test a second process restoring the seat and rejecting a fresh guest. The headless co-op progression test accelerates the simulation. The normal-menu tests render and exercise the same options and command handlers.



## Portable handoff and repository

The full handoff ZIP contains the Godot project under **Source** and the runnable package under **Windows**. Use Source as the Git repository root. Keep the reference archives, editor cache, Windows executable, and local test or match files outside Git. The source includes model scenes, individual tower and upgrade balances, blueprints, scripts, tests, import metadata and the export preset.

To pack a current source snapshot with a matching Windows release, run `python tools/pack_handoff.py` from the Godot project root. See [handoff and GitHub setup](docs/handoff.md) for paths, a fresh-project Git setup and Windows template instructions.

## Open, test and export on another Windows PC

1. If a Windows build ZIP was delivered, extract the whole ZIP and launch the included `.exe`. Each player needs the same build. Godot is only needed on a machine that opens or exports the source project.
2. If you have the source, copy or clone the whole Godot project. In the matching Godot 4.7.1 Project Manager, use **Import**, select `project.godot`, open the project and press **F5** to try it in the editor. [Godot Project Manager](https://docs.godotengine.org/en/4.7/tutorials/editor/project_manager.html)
3. To create the Windows build, install the matching Windows x86-64 release template through **Editor → Manage Export Templates**. Use **Project → Export**, add or select **Windows Desktop**, then choose **Export Project** and export the release executable to an empty build folder. [Godot export instructions](https://docs.godotengine.org/en/4.7/tutorials/export/exporting_projects.html)
4. Verify the executable outside Godot. Zip the whole export folder, including the `.pck` if it is a separate file and any files copied by the preset. Everyone joining co-op can run this same package. [Godot Windows exports](https://docs.godotengine.org/en/4.7/tutorials/export/exporting_for_windows.html)

## Handoff prompt for the build chat

> Read `RUNBOOK.md` in this folder first. Build the day-one playable original 3D maze tower defense with solo and 2–8 player direct-IP co-op. Start with solo, use two processes to debug the handoff, then verify an eight-player match with one playing host and seven guests. Finish the original starter factions, the full wave set and the themed 3D art. Use the local archives for reference analysis and the runbook for the playable rules. Follow the acceptance checks, fix regressions you find, and report where to launch the result and what networking you verified. Use the recorded campaign scale and starting assumptions. Save balance changes for a separate playtest pass.
