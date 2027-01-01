# Terrain3D + Effekseer integration notes

Neither is required for v1. Add them in this order once v1 runs and feels
right on the desktop.

## Terrain3D (real zone instead of flat plane)

- Repo: TokisanGames/Terrain3D (MIT), Godot 4 addon via AssetLib or
  `addons/terrain_3d/` from a release zip. Enable in
  Project Settings → Plugins.
- Replace `_build_zone()`'s ground plane in `scripts/main.gd` with a
  `Terrain3D` node: sculpt village flat → meadow → treeline rise → standing
  stones hill; paint grass/dirt/rock textures; scatter foliage with
  Terrain3D instancing instead of the 46 procedural cone trees.
- Keep spawn/quest/mob coordinates; adjust Y to terrain height
  (`terrain.data.get_height(pos)`).
- **Navmesh:** delete the flat placeholder polygon in `_build_navigation()`
  and bake a `NavigationRegion3D` over the terrain (or use Terrain3D's
  navigation baking) so villagers/mobs path over hills correctly.
- Collision comes from Terrain3D; remove the ground `StaticBody3D` box.
- Watch performance on the RTX 2060: region size and LOD defaults are fine
  for one 120 m zone; don't build a continent yet.

## Effekseer (spell/combat VFX)

- Repo: effekseer/Effekseer (MIT) + official Godot 4 plugin
  (EffekseerForGodot4) in `addons/`. Author effects in the Effekseer
  editor, export `.efkefc`, play via `EffekseerEmitter3D`.
- Replace `_spawn_hit_flash()` in `scripts/main.gd` with effect scenes:
  Ember Strike (orange slash burst), Heavy Blow (bigger ground crack),
  Mend (green rising motes), level-up (gold pillar), quest-complete sparkle
  over Elder Mira.
- Keep the GPUParticles fallback until each effect exists; swap one at a
  time so the game never breaks mid-upgrade.

## Also from the reel list

- **Jolt Physics / Recast Navigation:** already in Godot 4. Jolt is
  selected in `project.godot`; Recast powers the NPC `NavigationAgent3D`s.
  Install nothing.
- **Material Maker** (RodZill4/material-maker, MIT): procedural ground/rock/
  wood textures when placeholder colors get old.
- **Voxel Tools:** skip. Destructible voxel terrain is a different game.
- **Wicked Engine / ozz-animation / meshoptimizer / FastNoise:** custom-
  engine parts; meshoptimizer + FastNoiseLite are already in Godot. Skip.
