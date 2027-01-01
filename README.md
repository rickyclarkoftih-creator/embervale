# Threnvale Prototype v1

An original WoW-*like* MMO scaffold in Godot 4: one zone, third-person
combat, a 5-quest chain, loot/XP/levels, local chat, wandering NPCs, and a
Nakama server stub. **No Blizzard/WoW assets, names, text, or IP** — every
name, mob, and quest here is original ("Threnvale", Elder Mira, Thornback
Boars, Duskfang Wolves, Old Bristle).

Built 2026-12-29 for Richard. This is a scaffold to grow, not a game yet:
everything is procedural placeholder geometry so it runs with zero external
assets.

**Direction:** Threnvale is now a single-player story-driven fantasy RPG.
The MMO and server plans (Nakama/Docker stub, AI-player client) are parked
and out of scope. New work is the consequence engine: an append-only event
journal with derived views, snapshots, and save migrations, built on top of
the current JSON save.

## What's in v1

| System | State |
|---|---|
| Zone | 120×120 m meadow placeholder: village huts, dirt path, trees, rocks, hills, standing stones |
| Player | Third-person `CharacterBody3D`, WASD + right-drag camera, wheel zoom, Space jump |
| Targeting | Tab cycles nearby mobs (nearest first), target frame with HP bar |
| Combat | Auto-attack (1.6 s swing in range), abilities **1** Ember Strike, **2** Heavy Blow, **3** Mend; energy resource + cooldowns on the action bar |
| Mobs | 6 Thornback Boars (neutral), 5 Duskfang Wolves (aggro on sight), 1 boss Old Bristle; wander, chase, attack, respawn after 20 s; overhead name/HP labels |
| Quests | 5-quest chain from Elder Mira: kill → collect → kill → collect → boss; `!`/`?` marker, tracker HUD, turn-in rewards |
| Pickups | Sunpetal Blooms + Ember Shards, F to collect, respawn after 30 s |
| Loot/XP/level | Gold + item drops, XP bar, level-ups heal and raise max HP |
| Chat | Local chat box (Enter), combat/loot/quest log, canned villager replies |
| NPCs | 3 villagers wander via `NavigationAgent3D` (Recast, built into Godot) over a placeholder navmesh |
| Save | JSON at `user://threnvale_save.json`; F5 save, F9 load, autosave on quest turn-in/level-up |
| Server | Nakama + Postgres docker-compose stub with a Lua RPC (`threnvale_hello`); client is offline in v1 |

## Controls

- **WASD** move · **Right-mouse drag** camera · **Wheel** zoom · **Space** jump
- **Tab** target next mob · **1 / 2 / 3** abilities (auto-attack is automatic in range)
- **F** talk to Elder Mira / collect glowing pickup · **Enter** chat · **Esc** clear target
- **F5** save · **F9** load

## Run it (desktop)

1. Install Godot **4.8** (standard build is fine):
   https://godotengine.org/download/windows/
2. Copy this `wow-prototype/` folder to the desktop PC.
3. Open Godot → **Import** → select `project.godot` in this folder.
4. Press **F5 / Play**. You spawn in Threnvale village facing Elder Mira.
5. Walk to Mira, press **F**, follow the quest tracker (top-right).

No addons are required for v1. Jolt Physics and Recast Navigation are
already inside Godot 4 — nothing to install for those.

## Server stub (optional, azeroth)

See `server/README.md`. Short version: copy `server/` to azeroth, set real
passwords in `server/.env`, `docker compose up -d`, reach the console over
Tailscale only. The v1 client does not connect to it yet.

## Project layout

```
project.godot            Godot 4 project (Jolt physics selected)
scenes/main.tscn         Single scene; world is built in code
scripts/main.gd          Zone builder, HUD, chat, combat, quest flow
scripts/player.gd        Third-person controller + camera rig
scripts/mob.gd           Mob AI: wander / aggro / chase / attack / respawn
scripts/npc.gd           Friendly NPCs, NavigationAgent3D wandering
scripts/game_state.gd    XP/level/gold/inventory/quest state + JSON save
scripts/quest_data.gd    The 5-quest chain (edit quests here)
server/                  Nakama docker-compose + Lua module stub
docs/                    Terrain3D / Effekseer integration notes
tools/validate.py        Static checks (no Godot binary needed)
ARCHITECTURE.md          How it fits together + roadmap
```

## Honest status

- **Run in Godot 4.8.** Opened and playtested 2027-01-01: full quest chain
  completed, zero errors. A portable Godot 4.8 Linux binary is included in
  `tools/godot/` for headless runs (`--headless --script`); it needs no
  install and no GPU.
- Placeholder everything: capsule people, sphere boars, flat ground.
  Terrain3D (real sculpted zone) and Effekseer (spell effects) are the
  planned upgrades; see `docs/TERRAIN3D_EFFEKSEER.md`.
- Single-player offline. Multiplayer authority (Nakama matches, server-side
  quest/inventory state, real chat channels, a Vyxa AI-player client) is the
  roadmap in `ARCHITECTURE.md`, not v1.
