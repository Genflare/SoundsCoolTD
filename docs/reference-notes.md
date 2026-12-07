# wintermaulTD reference notes

The playable project is **Sounds CoolTD**. Its campaign scale is based on the supplied **Wintermaul One Revolution v1.6.w3x**. SHA-256 `2cd50ea36ab5087f76426f10e39e39f705b837dda354e5394b7b828211428ef8`.

| Reference evidence | Finding | Sounds CoolTD use |
| --- | --- | --- |
| `war3map.j` 4808–4837 and `Trig_Next_Level_Actions` | The classic wave table has 30 entries. In a finite game, advancing from 30 to 31 triggers the victory sequence before wave 31 can spawn. Endless mode switches to a separate branch after 30. | 30 finite waves and victory at the end of wave 30. |
| `Trig_Set_Levels_Actions` and the in-game air announcement | Air is on 5, 14, 23, and 28. Standard non-normalized spawn counts are 20 ground, 15 air, and one wave-30 boss per active spawn. | Same milestones and counts in every active zone. Staggered starts and the last zone’s return route follow the project’s co-op rules. |
| `Trig_Core_Funtion_Actions`, `Trig_CreateMonsters_Actions`, and the prep timer table | First spawn is scheduled after 0.15 s, then repeats every 0.35 s. Finite prep timer values are 80 s and 20 s. | Same opening cadence and prep defaults. The archive countdown is enforced by default. A separate lobby option can enable early starts. |
| In-game boss announcement and the runbook's co-op contract | The archive charges five lives for a boss leak. | Sounds CoolTD uses one shared life per final escape, including the boss. |
| Local protected v1.5, public site, and release notes | The v1.5 gameplay script contains 40 entries and triggers victory at 41. The older in-game help text still announces 30. The official site and public changelog agree with the actual 40-wave schedule. | The supplied v1.6 file is authoritative for this build. The selectable Extended campaign uses the v1.5 schedule and 45-second first preparation. |

The active level table is distinct from the larger unit lookup used by other triggers. The archive was read directly through its MPQ tables. The playable campaign uses Echo Pass and original factions, unit names, models, sounds, and stat curves. The archived HP, economy and six explicit damage multiplier rows are applied. The chaos row, armor coefficient, spawn-guard duration and inherited defaults are conversion assumptions. Custom object abilities and base-game inherited values need further verification.

[Wintermaul One official site](https://wintermaul.one/) · [Public 1.5 changelog](https://wintermaul.one/changelog/1-5/)


## Extracted enemy object values

HP, movement speed, armor points, and regeneration are the object values where the map supplies them. The W3U stores attack and defense through overrides to Warcraft III base objects. A dagger marks a conversion assumption for an inherited value. Waves 23, 27, and 29 use zero bounty until inherited bounty can be verified. Regeneration is zero where expressly disabled or absent. The finite boss has no bounty. The selected preset multiplies listed base HP, such as 27 × 2 on the classic default branch.

| Wave | Object ID | Base HP | WC3 speed | Bounty | Armor category | Armor points | HP/s |
| ---: | --- | ---: | ---: | ---: | --- | ---: | ---: |
| 1 | `u008` | 27 | 275 | 1 | small | 0† | 0 |
| 2 | `hC04` | 55 | 300 | 1 | medium† | 3 | 0 |
| 3 | `eC05` | 154 | 120 | 2 | medium† | 7 | 5 |
| 4 | `hC16` | 132 | 280 | 1 | large† | 5 | 4 |
| 5 | `nC17` | 110 | 300 | 2 | none | 10 | 0 |
| 6 | `uC28` | 220 | 270† | 2 | small | 8 | 7 |
| 7 | `nC29` | 220 | 100 | 2 | fort | 20 | 0 |
| 8 | `nC30` | 330 | 300 | 2 | none | 11 | 9 |
| 9 | `oC31` | 500 | 300 | 2 | large | 12 | 12 |
| 10 | `nC33` | 770 | 80 | 2 | fort | 24 | 8 |
| 11 | `eC38` | 700 | 280 | 2 | none | 10 | 12 |
| 12 | `nC39` | 990 | 350 | 2 | medium | 8 | 12 |
| 13 | `nC40` | 4400 | 140 | 2 | small | 0 | 30 |
| 14 | `nC41` | 1000 | 300 | 3 | none | 15 | 0 |
| 15 | `nC42` | 1600 | 230 | 3 | large† | 15 | 25 |
| 16 | `uC43` | 1800 | 300 | 3 | large† | 10 | 0 |
| 17 | `hC44` | 2500 | 120 | 4 | normal† | 30 | 32 |
| 18 | `uC45` | 20000 | 130 | 3 | small | 0 | 50 |
| 19 | `oC47` | 2500 | 400 | 3 | medium | 22 | 35 |
| 20 | `hC48` | 3000 | 400 | 4 | large† | 20 | 70 |
| 21 | `nC49` | 6500 | 160 | 4 | medium† | 28 | 65 |
| 22 | `nC50` | 4500 | 300 | 4 | medium | 25 | 100 |
| 23 | `nC51` | 2300 | 300 | 0† | none | 30 | 40 |
| 24 | `nC69` | 6500 | 150 | 4 | fort | 35 | 110 |
| 25 | `eC52` | 6000 | 300 | 4 | none | 35 | 120 |
| 26 | `oC70` | 37500 | 140 | 4 | medium | 0 | 120 |
| 27 | `hC95` | 7000 | 300 | 0† | large | 50 | 100 |
| 28 | `uC71` | 3500 | 300 | 5 | none | 38 | 60 |
| 29 | `hC76` | 8000 | 300 | 0† | fort | 55 | 175 |
| 30 | `uC72` | 220000 | 300 | 0 | divine | 0† | 50 |

## Tower stat sources and conversion

The first faction roster uses original tower identities and shared mechanics. Each row borrows numeric attack samples from the v1.6 object table. Upgrades pair useful sample tiers for the new kits. Resolve custom ability code and inherited base-object fields before claiming Warcraft III-equivalent effects. **128 WC3 units per cell** is the translation used for speed and range. Each projectile uses the observed cadence and deterministic rolls from base damage, count, and sides. The purchase tray shows the expected damage before defenses. One die with one face fills missing dice fields except where listed below. The grid uses a uniform one-cell footprint.

| Sounds CoolTD tower | Base sample | Upgrade sample | Authored differences |
| --- | --- | --- | --- |
| Boltpost | `hC66` | `hwtw` | Chaos mapping on base, single-target |
| Longbow Stand | `hC54` | `h008` | Ground-only siege role at base, single-target |
| Sky Pylon | `oC18` | `n001` | Base air-only piercing, 900 inherited range assumption for `n001` |
| Shard Beacon | `ngrk` | `okod` | Ground and air frost using the map's 30% frost slowdown and an original duration |
| Prism Mortar | `hC34` | `eC93` | Siege and splash applied as an original shared behavior |
| Rime Spire | `hC80` | `hC96` | Air-only magic and a timed frost effect |
| Ember Pot | `emow` | `hC53` | Ground and air splash |
| Kiln Cannon | `hC87` | `nftk` | Ground and air with a shared splash effect |
| Spark Fan | `o003` | `oC74` | Air-only burst and splash |
| Coil Ward | `oC14` | `h007` | Ground and air with one authored bounce |
| Relay Rod | `nmtw` | `osp1` | Hero/chaos direct attacks |
| Cloudhook | `h004` | `h005` | Air-only, base piercing |


## Supplied v1.5 comparison

The read-only comparison used **Wintermaul One Revolution v1.5.prot.w3x**, SHA-256 `57f87f5878e64b8104dbe18c2310a61177cfcaebb98ab75a6d144835d1a31cc0`. Its `scripts/war3map.j` works with `udg_MONSTER_WAVE_TYPE[1..40]`; the first 30 object IDs match v1.6. `Trig_Next_Level_Actions` checks index 41 on the finite branch. The lobby starts with 100 gold, adds 4 to the round payment each cycle, and the sell trigger refunds 75%. The first setup and between-round timers are 45 and 20 seconds. The repeated spawn interval is 0.35 seconds.

Of the shared 30 enemy objects, 26 have lower base HP in the supplied v1.6. The v1.5 versions were about 20% higher. The waves 13, 18, 26 and 30 HP spikes match across both archives. The two `war3mapMisc.txt` members are byte-identical. Air milestones 31 and 37 were cross-checked against the published changelog. The v1.5 JASS allocates 20 units to those two air waves in the non-normalized schedule. It gives one boss to waves 30 and 40.

The v1.5 campaign uses the same ×2–×6 HP selection as v1.6. Its `Trig_HandledlgDifficulty_Actions` also raises three aura levels. The v1.5 ability archive and release notes give these conversions.

| Lobby difficulty | HP | Extra speed | Armor bonus | Tower damage multiplier |
| --- | ---: | ---: | ---: | ---: |
| Easy | ×2 | +5% | +0.5 from object data | 1.00 |
| Normal | ×3 | +20% | +2.5 | 0.95 |
| Hard | ×4 | +30% | +3.5 | 0.90 |
| Insane | ×5 | +50% | +6 | 0.85 |
| Impossible | ×6 | +70% | +7.5 | 0.80 |

The raw-HP option keeps neutral modifiers for playtests. The v1.6 difficulty trigger applies the HP multipliers only. The Extended model applies a maximum movement speed of 522 WC3 units per second, converted into game cells. The runbook’s shared-life contract still applies to both campaigns.

The v1.6 JASS initializer sets the available Random pool (`udg_integer68`) to 47. Sounds CoolTD has 47 original builders with three tower types each. The expansion combines original identities and shared combat behaviors with attack ranges, prices and cooldowns informed by the archive.

| Extra v1.5 wave | Base HP | WC3 speed | Armor points | Object regen per second |
| ---: | ---: | ---: | ---: | ---: |
| 31 | 9,600 | 300 | 58 | 175 |
| 32 | 13,400 | 300 | 61 | 175 |
| 33 | 15,600 | 330 | 64 | 175 |
| 34 | 17,800 | 260 | 67 | 175 |
| 35 | 20,000 | 330 | 70 | 1,500 |
| 36 | 22,200 | 300 | 73 | 250 |
| 37 | 24,400 | 300 | 76 | 300 |
| 38 | 26,600 | 290 | 79 | 250 |
| 39 | 28,800 | 360 | 82 | 1,000 |
| 40 | 590,000 | 300 | 85 | 1,000 |
