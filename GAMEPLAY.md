# Sounds CoolTD

**Inspired by wintermaulTD**. Special thanks to Gorly. Build a maze through Echo Pass and defend it for 30 or 40 waves, solo or in direct-IP co-op with 2–8 players. Choose from 47 original builders across five roles.

## Play on Windows

Extract the Windows ZIP and open **Sounds CoolTD.exe**. For source, import **project.godot** in Godot **4.7.1**, then press **F5**. The project uses the Compatibility renderer.

- **Solo** opens builder selection. Choose a faction or Random, then choose **Ready** and **Start Match**.
- **Host Co-op** opens a lobby on the displayed UDP port, `7000` by default. Each guest selects **Join Co-op** and enters the host's IPv4 address and port. Use `127.0.0.1` for peers on the same PC, or use the host's local address on a LAN. The host can start when 2–8 players are ready. For internet play, only the host needs to forward a UDP port. See [direct-IP setup](docs/multiplayer.md).
- If a guest drops, their zone keeps fighting. The game retries automatically, and **Reconnect to Last Match** is available from the menu if the host’s match is still open.
- **Random builder** highlights your choice in the lobby. The builder is revealed when the match loads and starts with an extra 15 gold.
- Select a tower card or press **1–9**, then click a tile. Click a built tower to upgrade it or sell it for 75% of its total cost, rounded down. Press **Esc** or right-click to clear the selection. Use the wheel to zoom and middle-drag to pan. Press **F1–F8** or click a zone button to switch views. Live maze edits that would make ground enemies retrace their steps are rejected.
- In co-op the host can click **Start Wave** or press **Space** during preparation to begin the current wave. Early starts are on in new co-op lobbies. The host can turn them off to require the full countdown. In solo, enable **Allow early wave starts** in the lobby to use the same controls.
- Every active zone spawns the same wave. In co-op, enemies move through zones in seat order. Only enemies spawned in the last zone return to Zone 1. They cost one shared life if they escape Zone 1. All other survivors cost one shared life at the last zone’s exit. Solo enemies cost one life at the local exit.
- **v1.6 Classic** has 30 waves and 80/20-second preparation timers. **v1.5 Extended** has 40 waves and 45/20-second timers. Easy and Normal use per-wave health and regeneration tuned for basic mazes. Object HP uses the raw enemy health values. Hard through Impossible use the archive health multipliers of ×4 through ×6. Air starts on wave 5 in both campaigns.

## Transport or put the project in Git

The full handoff ZIP includes the editable **Source** folder and the ready-to-run **Windows** folder. Treat Source as the Git repository root. See [handoff and GitHub setup](docs/handoff.md) for import, version-control, and packaging steps.

## Maintain the game

[Runbook](RUNBOOK.md) · [Archive audit](docs/reference-notes.md) · [Content and balance workflow](docs/content-workflow.md) · [Balance ledger](docs/balance-ledger.md) · [Asset credits](docs/asset-credits.md)

Change `serpentine.zone_size` in `data/maps/echo_pass.json` to resize the 30×12-tile zones. The balance and builder catalogs are under `data/`. Each tower has its own model and animations in `assets/towers/models/` and its own base and upgrade stats in `data/towers/`. The common cosmetic manifest is used for enemies, scenery, and audio. See [edit one tower](docs/tower-assets.md). Local match summaries are stored under `%APPDATA%\Godot\app_userdata\Sounds CoolTD\balance-logs`.
