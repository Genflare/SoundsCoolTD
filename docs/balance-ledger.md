# Balance ledger

| Revision | Scope | Change and reason |
| --- | --- | --- |
| wintermaul-v16-baseline-1 | First campaign | Verified archive count, air milestones, base HP, reference economy, raw object tower samples, default HP handicap and map damage matrix. Echo Pass converts distances by 128 WC3 units per cell. Downstream groups, a one-life final escape, Random reward and adapted tower behaviors follow the project runbook. |

| wintermaul-v16-echo-pass-2 | Map only | Extended each active runway from 12 to 16 tiles, adjusted the build zones and gate links, and widened the camera framing. The archive combat, wave and economy values carry forward. |

Use the local wave summaries to record the seed, faction order, player count, starting and ending gold, tower tiers, per-unit spawns and kills, HP on handoff, and final life loss. Log the baseline and the changed run before committing to a tuning decision.

## 30-tile runway and archive presets

| Revision | Scope | Change and reason |
| --- | --- | --- |
| echo-pass-30-wide-archive-roster | Map, roster and baseline options | Changed the layout to 30×12 tiles per zone, derived gates and paths from data, and allowed valid live reroutes. Added 43 original builders and the optional 40-wave v1.5 campaign. Preserved the four starter kits and v1.6 combat numbers. Classic timers became the default. |
| echo-pass-equal-spawns | Co-op load and wave controls | Every active zone uses the full archive wave schedule. The last zone’s own enemies return once to Zone 1. Live maze edits preserve each ground enemy’s forward route. Hosts can skip waves without a clear payout. Enemy stats, difficulty, prices and countdowns carry forward from the archive baseline. |
| echo-pass-basic-maze | Easy, Normal and tier-I tower balance | Tested every kit on both campaigns using two starter walls, lane support and anti-air. Tuned wave health and regeneration on Easy and Normal. Adjusted base tower damage and range where individual kits fell short. New co-op lobbies give the host Start Wave during preparation. |

Before basic-maze tuning, eight loopback players cleared Classic Easy with 43 lives. The scripted Extended Easy run cleared 30 waves and lost on wave 31. In the solo tier-I benchmark, none of 188 runs across the two campaigns and difficulties reached its first boss. Classic Easy made it through 7–23 waves, Classic Normal 5–19, Extended Easy 6–21 and Extended Normal 3–14.

After tuning, all 188 solo trials passed and defeated all 282 bosses. The lowest remaining lives were 32 on Classic Easy, 22 on Classic Normal, 25 on Extended Easy and 5 on Extended Normal. The [runbook results](../RUNBOOK.md#builder-results) list each builder and explain how to reproduce the baseline and revised runs.

The co-op tier-I check passed 12 mixed-roster cases and three all–Grey Crucible Extended Normal stress cases at 2, 4, and 8 players. Wave 37 concentrated the stress-roster life losses. In eight-player mixed Extended Normal, Zone 1 stopped all 30 returned enemies and the ten escapes at Zone 8 came from Zone 7. The current tuning passed the co-op balance gate. See the [per-zone co-op results](../RUNBOOK.md#co-op-results).

## Prior 16-tile runway check

Classic Easy solo cleared 30 waves with Stormthread and had 17 lives left. The scripted Hearthward run cleared 15. Frostglass and Cinderforged each cleared 8. Eight loopback players cleared wave 30 with 47 lives. These are observations from scripted layouts. The baseline health, economy and tower stats carry forward for human playtests.
