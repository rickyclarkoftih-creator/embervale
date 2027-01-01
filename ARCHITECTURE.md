# Threnvale architecture & roadmap

## Why this stack

The Facebook reel's 10 repos are a *world-building* toolbox, not an MMO.
For a WoW-like game the split is:

- **Already inside Godot 4 (install nothing):** Jolt Physics (selected in
  `project.godot`), Recast Navigation (powers `NavigationAgent3D`),
  meshoptimizer, FastNoiseLite.
- **Add later:** Terrain3D (sculpted zones), Effekseer (spell/combat VFX),
  Material Maker (procedural textures). Skip Voxel Tools — WoW-style zones
  aren't destructible; voxel terrain fights the design.
- **The missing MMO core** (none of the 10 repos provide it): accounts,
  authoritative server, persistence, chat, quest/inventory state. That's
  Nakama (open source, self-hostable on azeroth) — or evaluate
  SlayHorizon/godot-tiny-mmo, an experimental Godot 4 MMORPG framework with
  gateway/master/world servers. Nakama is the safer bet: maintained,
  documented, Docker-native, and its Godot client is official. Tiny MMO is
  worth reading for architecture ideas, risky as a foundation.

## v1 shape (this scaffold)

```
Godot client (desktop)                    azeroth (tailnet only)
┌────────────────────────────┐            ┌──────────────────────────┐
│ main.gd  world+HUD+combat  │            │ Nakama  :7350 api/socket │
│ player/mob/npc controllers │  (offline) │         :7351 console    │
│ game_state.gd  JSON save   │ ─ ─ ─ ─ ─▶ │ Postgres (characters,    │
│ quest_data.gd  5 quests    │  future    │   storage, chat)         │
└────────────────────────────┘            └──────────────────────────┘
```

Everything gameplay-authoritative currently lives in the client
(`game_state.gd`). That's deliberate for v1: prove the loop
(quest → kill/collect → loot/XP → turn in) before paying the networking tax.

## Roadmap, in order

1. **Run v1 on desktop, fix what breaks.** Tune speeds/damage by feel.
2. **Terrain3D zone.** Replace flat plane with sculpted Threnvale (village
   flat, meadow, treeline, standing stones on a rise); rebake navmesh from
   terrain; keep placeholder props. See `docs/TERRAIN3D_EFFEKSEER.md`.
3. **Effekseer effects.** Ember Strike / Heavy Blow / Mend / level-up
   effects replace the GPUParticles hit-flash.
4. **Character models.** Low/moderate-poly original models (Blender pipeline
   already used for the Beans cat bot), simple idle/run/attack animations.
   No ripped or lookalike WoW assets.
5. **Nakama client hookup.** Add official Nakama Godot client addon,
   device/email auth, call `threnvale_hello` RPC, move chat to a Nakama
   channel. Character state still local at this step.
6. **Server authority.** Nakama match handler owns mob state, combat rolls,
   quest progress, loot; client sends inputs/intents only. Storage API
   replaces `threnvale_save.json`. This is the real MMO step — biggest chunk.
7. **Vyxa AI player.** A headless/second client driven by Vyxa's brain
   (Gemini/local model) that logs in as a normal character, follows Richard,
   fights, chats. Only sane after step 6.
8. **Second zone + classes.** Only after one zone is fun.

## Design rules

- Original names/art/music only. "WoW-like" means genre mechanics
  (tab target, action bar, quest chain), never Blizzard IP.
- Server binds localhost on azeroth; Tailscale is the only way in until
  there's auth + TLS and a reason to open it.
- Secrets in `server/.env` on azeroth, never in this repo/folder.
- Keep the client runnable offline until step 5 so iteration stays fast.
