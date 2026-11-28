# Mech Game — Design & Architecture

Top-down bipedal mech combat game. Godot 4.7, GDScript. Built as extensible
systems + data-driven content, not one-off prototype code.

## Core gameplay

- Player mech rotates freely (faces cursor) and strafes in any direction.
- Camera stays centered on the mech; map scrolls underneath.
- Enemies: mechs, quadrupedal walkers, tanks, fixed emplacements (turrets,
  pillboxes — rotate/track and fire but don't move).
- Mission flow: start screen → loadout screen → mission (win = destroy all
  enemies, for now) → loop back.

## Architecture principles

1. **Data-driven content.** Weapons, armor, chassis, enemies, pickups are
   `.tres` resources backed by typed classes in `src/data/`. New content =
   new resource (+ optionally a small behavior script), never core edits.
2. **Behavior hooks.** Each content resource can reference a script extending
   `WeaponBehavior` / `ArmorBehavior` / `PickupBehavior` (`src/behaviors/`)
   for bespoke logic: laser reflection, EMP disable, mine triggers, homing,
   smoke clouds, chaff, ablative depletion...
3. **One damage pipeline.** All damage travels as a DamagePacket (amount,
   type, source, flags). A target's DamageReceiver runs it through equipped
   armor behaviors, then applies it to the struck hit location. Player mechs,
   enemies, and destructible obstacles all use it (an obstacle is a receiver
   with one hit location).
4. **Part-based damage.** Actors define `Array[HitLocationData]` — per-part
   health, hitbox, and an on-destroyed consequence (slow / immobilize /
   disable weapon mount / destroy actor). Same system for player and enemies.
5. **EventBus autoload.** Global signals decouple combat from HUD, audio, and
   win-condition logic.
6. **Mount points, not global bulk rules.** A chassis has 1..N weapon mounts
   and armor mounts (`MountPointData`), each with a `max_bulk`
   (COMPACT < STANDARD < BULKY); a mount accepts its max bulk or smaller.
   Loadout validation = per-mount bulk check + total weight ≤ carry_capacity.

## Layout

- `src/core/` — autoloads: `EventBus`, `GameState` (loadout carried between
  screens), `AudioManager` (sfx-id → stream library; content references sound
  ids, swapping placeholder audio is a library change), `ContentDB` (scans
  `content/` at startup; screens/tools enumerate content through it).
- `src/data/` — resource classes: `Types` (shared enums — append, never
  reorder, values are serialized), `WeaponData`, `ArmorData`, `MechData`,
  `EnemyData`, `MountPointData`, `HitLocationData`, `AIProfileData`,
  `PickupData`, `DropData`.
- `src/behaviors/` — behavior base classes + concrete behaviors (subdirs
  `weapon/`, `armor/`, `pickup/` as they appear).
- `src/actors/`, `src/ai/`, `src/combat/`, `src/ui/`, `src/world/` — systems.
- `content/` — all `.tres` data, by category (`weapons/`, `armor/`,
  `chassis/`, `enemies/`, `pickups/`).
- `scenes/` — composition: `screens/`, `actors/`, `combat/`, `world/`, `maps/`.
- `addons/content_forge/` — editor plugin: content browser dock,
  new-from-template, duplicate, and validation.

## Decisions log

- **Utility items are weapons.** Smoke/EMP grenades and mines occupy weapon
  mounts and use the weapon firing system, with behavior scripts.
- **Enemies bake in their gear.** `EnemyData` lists weapons/armor directly
  (no chassis+mounts indirection) but shares WeaponData/ArmorData/hit
  locations with the player. Revisit if enemies ever need loadout assembly.
- **No custom map editor.** Built-in TileMapLayer + hand-placed scenes in
  `map_XX.tscn` (map nodes reference EnemyData/PickupData via exports).
  Plugin gets a map-validation check instead.
- **Sprite convention.** SpriteFrames resources with standard animation names
  (`idle`, `walk`, `fire`) + per-part damage-state frames on layered
  AnimatedSprite2D nodes. Art swap = replace the SpriteFrames resource.
  Placeholder visuals are colored polygons until the parts system lands.
- **Momentum model.** Movement uses acceleration toward a target velocity,
  never instant speed changes. Chassis define `base_weight` (dry mass),
  `acceleration` (px/s² unladen), and `brake_multiplier`; effective
  acceleration = `acceleration * base_weight / (base_weight + loadout
  weight)`. Heavy chassis and heavy loadouts spin up and brake slower;
  top speed is unaffected by weight.
- **Two-frame locomotion.** The player mech is legs + torso. WASD is a
  world-space *intent* direction: legs always arc around to face it and
  drive forward at `legs_turn_speed` (mass-scaled, like acceleration),
  keeping a min 30% drive while misaligned — never an automatic reverse, so
  direction changes always read as a turning arc. Holding `reverse` (Shift)
  explicitly faces the legs away from the intent and drives backward into
  it, for backing out of tight spaces on purpose. When the intent is exactly
  180° from the current heading, `rotate_toward`'s direction is ambiguous;
  a small fixed epsilon (`TURN_TIE_BREAK`) is added to the target angle so
  the mech deterministically picks a side instead of stalling. `run`
  (sprint) is bound to Ctrl, since Shift is reverse. The torso tracks the
  cursor independently at `turn_speed`; weapon mounts and TURRET-attached
  hitboxes ride the torso frame (`HitLocationData.attachment`: CHASSIS vs
  TURRET).
- **Spawning rule.** Set a body's position *before* add_child — a physics
  body existing at the origin for even one tick shoves whatever is there.
- **One AI, many personalities.** AIController (child of EnemyBase, added
  when EnemyData has an ai_profile) runs PATROL/ENGAGE/FLEE for every enemy
  type; AIProfileData supplies ranges, aim tolerance, flee threshold, and
  patrol style. Stationary enemies sweep-scan on patrol and never flee.
  WAYPOINTS patrol falls back to LOITER until maps define paths. Enemies
  share the player's chassis/turret frame split; enemy weapon mounts live
  on the turret and auto-id as "enemy_mount_<i>" (hit locations reference
  those ids to disable guns). Enemy LOS checks ray only the world layer.
- **Projectiles may outlive their shooter** — anything holding a shooter
  reference must is_instance_valid() before use.
- **Obstacles are not DamageReceiver-based.** Mechs/enemies use
  DamageReceiver + PartHitbox (Area2D) because they have multiple parts and
  armor. Obstacles are always single-part, so `Obstacle` (StaticBody2D) just
  tracks a flat health number directly and lives on the plain "world"
  physics layer like a wall — no separate hitbox layer. This also sidesteps
  a real hazard: if an obstacle had a coincident Area *and* Body on layers
  that were both in a projectile's mask, a ray/shape query hitting the same
  position could arbitrarily return either one. Projectiles/hitscan
  therefore branch on the collider's type (`PartHitbox` vs `Obstacle` vs
  plain terrain) rather than needing a dedicated obstacle-parts layer.
  Destruction: empty `destroyed_points` removes the obstacle outright;
  non-empty swaps in rubble/stump art and disables collision (opening
  movement, AI line-of-sight, and future shots through it).
- **Ballistic projectiles move via a per-frame raycast sweep, not Area2D
  monitoring signals.** `Area2D.body_entered` does not reliably fire
  against `StaticBody2D` in this project's physics setup (confirmed in an
  isolated repro: Area-vs-Area detection via `area_entered` works
  consistently, Area-vs-Body via `body_entered` does not, even with the
  bodies clearly overlapping for several frames) — this is why bullets
  originally passed straight through obstacles/walls while still (correctly)
  damaging mech/enemy parts, which are detected via Area-vs-Area. `Pickup`
  still uses `body_entered` against the player's `CharacterBody2D` and that
  reliably works, so the failure is specific to `StaticBody2D` targets, not
  bodies in general — the fix was scoped to `Projectile` only. Each
  `Projectile._physics_process` now does `intersect_ray` from its previous
  to next position (mirroring what hitscan already did successfully — this
  is *why* "boulders stopped lasers but not bullets" before the fix) and
  resolves the closest hit immediately; this also fixes any latent
  tunneling risk for fast projectiles vs. thin colliders. If some other
  system ever needs Area-vs-StaticBody detection, don't assume the signal
  works — verify with a direct-space-state query instead.
- **Pickups** (`Pickup`, physics layer 5) are spawned only by
  `PickupSpawner.spawn_drops()` from an `EnemyData`/`ObstacleData` drop
  table — never placed directly in a map. Collection runs through the
  dropped item's `PickupBehavior` (e.g. `AmmoPickupBehavior` refills a
  matching weapon mount up to its `max_ammo`, or leaves the pickup on the
  ground if the collector doesn't carry that weapon).
- **Terrain uses a real TileSet** (`assets/tilesets/terrain_tileset.tres`,
  3 tiles: grass/dirt/rubble) on a `TileMapLayer`. `ProceduralGround`
  scatters dirt/rubble patches over the grass base as a placeholder fill —
  open a map in-editor and hand-paint over it with the TileMap panel using
  the same TileSet for a real layout; nothing else depends on the fill
  being procedural. Confirms the "built-in TileMap is sufficient" call from
  the original architecture pass.
- **Map file naming**: `scenes/maps/map_01.tscn` (graybox.tscn was renamed
  once it got real terrain/obstacles). Obstacle/pickup content lives in
  `content/obstacles/` and `content/pickups/`.
- **Energy model.** Chassis has power_capacity/power_regen; below
  `brownout_threshold` fraction, energy weapons lock until power recovers.
- **Ammo model.** Per-weapon finite pools; scavenging via enemy `drops` →
  ammo pickups; mission total is a hard cap.
- **Enum values are serialized as ints** in .tres — append to enums in
  `types.gd`, never reorder.
- **Weapon groups.** fire_primary (LMB) fires the first equipped mount plus
  any beyond the second; fire_secondary (RMB) fires the second. Revisit if
  chassis grow many mounts.
- **Physics layers.** 1 world, 2 player body, 3 enemy bodies, 4 projectiles,
  5 pickups, 6 player part hitboxes, 7 enemy part hitboxes. Projectiles and
  hitscan rays collide with world + the *opposing* faction's part areas only
  — never with actor bodies, so hits always resolve to a part. Explosions
  damage the nearest surviving part per receiver.
- **Armor chain order.** Incoming damage passes through equipped armor in
  equip order: behavior hook (may consume the packet) → damage_modifiers
  multiplier → absorb into that armor's point pool; remainder hits the part.
- **Brownout hysteresis.** PowerCore locks energy weapons when power drops
  below `brownout_threshold` of capacity (or a draw can't be afforded) and
  unlocks at 2x the threshold, so it doesn't stutter at the boundary.
- **ContentCatalog is the single source of truth for content types.** It
  lives in `src/core/` (NOT in `addons/`) so runtime code never depends on
  an editor plugin being installed: `ContentDB` (autoload) and the
  content_forge plugin both read from it. Adding a whole new content
  category = one entry in `CATEGORIES` + a `make_template` branch. It is
  `@tool` so the editor can call it. `ContentDB` still type-filters what it
  loads (`if res is MechData`) so a stray wrong-typed .tres in a content
  folder is skipped rather than crashing startup — the validator reports it.
- **content_forge = dock (UI) + validator (logic), kept separate.**
  `content_validator.gd` is deliberately UI-free so it runs headlessly in a
  test as well as from the dock button. The dock itself is thin: browse by
  category, New (from template), Duplicate, Validate; selecting an item
  calls `EditorInterface.edit_resource()` so the ordinary Inspector — with
  its `behavior_script` slot — remains the editing surface. No custom
  Inspector plugins; the typed `@export` fields already give that for free.
- **Templates must be valid on creation.** `make_template` pre-fills enough
  that a new resource passes validation immediately (e.g. a chassis gets a
  mount + a DESTROY_ACTOR core; a pickup gets AmmoPickupBehavior pointed at
  an existing ammo weapon). A template that produced validation errors would
  be handing the author broken content. A fresh *enemy* intentionally still
  warns ("no weapons") — warnings mark work-in-progress, errors mark broken.
- **Behaviors validate their own params.** `PickupBehavior.validate_params()`
  is an optional override the validator calls, so per-behavior rules (e.g.
  AmmoPickupBehavior requiring a `weapon_id` that matches a real weapon)
  live with the behavior instead of being hardcoded into the validator —
  same extension-point philosophy as the behavior hooks themselves.
- **Duplicating uses `duplicate(true)` (deep).** A shallow copy would share
  the nested MountPointData/HitLocationData sub-resources, so editing the
  copy would silently corrupt the original chassis.
- **Audio indirection: content names a sound, the library owns the file.**
  Content resources only ever store an id (`sfx_fire`, `sfx_impact`...).
  `AudioManager` resolves ids through `content/audio/sound_library.tres`
  (`SoundLibraryData` → `Array[SoundEntry]`), so replacing placeholder audio
  means repointing entries there — no gameplay code changes. Each
  `SoundEntry` carries its own `volume_db` and a `pitch_min`/`pitch_max`
  spread, randomized per playback: rapidly repeated sounds (gunfire,
  footsteps, impacts) turn into an obvious loop without it.
- **Unknown sound ids are ignored by design** so content can name a sound
  before the audio exists — which means a *typo'd* id also fails completely
  silently. content_forge's `validate_audio()` closes that hole by checking
  every `sfx_*` field on every content resource against the library (plus
  `CODE_REFERENCED_SOUNDS` for ids played from code, which the scan can't
  see — keep that list in sync with the `AudioManager.play(&"...")` sites).
- **Voice limiting.** `MAX_VOICES_PER_SOUND` caps simultaneous copies of the
  *same* sound; a held trigger at 10 shots/sec across several shooters
  otherwise stacks dozens of identical players, which clips and churns
  nodes. Counts decrement on `finished`, verified to drain back to zero.
- **Placeholder audio is generated, not hand-made.**
  `tools/generate_placeholder_audio.gd` synthesizes all 19 .wav files and
  rebuilds the library; it is deterministic (fixed per-sound RNG seed) so
  regenerating is byte-identical. Run `generate`, then `--import`, then
  `library` — the import pass between them is required because the library
  step must load the .wav files as AudioStreams.
- **Pause menu** (`scenes/ui/pause_menu.tscn`, Esc / `ui_cancel`) uses
  `process_mode = ALWAYS` so it still gets input while the tree is paused.
  Abort routes through the normal `_end_mission(false)` path rather than
  jumping scenes, so the debrief sees consistent stats. Anything that ends a
  mission clears `get_tree().paused` first: the flag is global and a paused
  tree would stall the handoff timer and freeze the debrief screen.
- **Screen loop**: `start.tscn` (real entry point / `run/main_scene`) →
  `loadout.tscn` → `mission.tscn` → `debrief.tscn` → back to `start.tscn`.
  Start screen's Continue/Settings/Credits are stubbed `disabled` buttons —
  no save system or options/story content exists yet.
- **Win/loss tracking lives in MissionController, not EventBus alone.** It
  counts enemies at spawn time and listens to `EventBus.actor_destroyed`,
  decrementing whenever the destroyed actor `is EnemyBase`; reaching 0
  triggers the win path. `EventBus.mission_failed` (emitted by the player on
  death) triggers the loss path. Both funnel through one `_end_mission(won)`
  guarded by `_mission_over` so a simultaneous last-enemy-kill and
  player-death can't double-fire. `_end_mission` writes the result
  (won/duration/destroyed/total) to `GameState`, waits 2s (lets the last
  explosion/audio play), then changes to `debrief.tscn`, which just reads
  those `GameState` fields — no signal needed on that leg since it's a
  straight scene handoff.
- **Turrets count as enemies for the win condition** — they're in the
  `enemies` group like any other `EnemyBase`, so "destroy all enemies"
  includes fixed emplacements, matching the original spec.
- **Bare `-s` probe scripts run from outside the project (e.g. scratch
  files) don't get autoload identifiers injected** — `AudioManager`,
  `GameState` etc. resolve fine in the real game (any scene reached via
  `run/main_scene` or an explicit scene path argument) but not in an ad-hoc
  external script, even one that loads a project scene via
  `change_scene_to_file`. Use `get_node("/root/AutoloadName")` in that kind
  of throwaway probe instead of the bare identifier.

## Phase 1 roadmap

- [x] 1. Project setup, autoloads, movement + camera, gray-box map
- [x] 2. Loadout screen (chassis + mount/weight validation) → mission spawn
      with chosen loadout (dev smoke test: run with `-- --autotest`)
- [x] 3. Combat: weapon mounts, projectiles, damage pipeline, part-based
      damage, HUD paper-doll
- [x] 4. Enemy AI state machine (patrol/engage/flee/turret-track); one enemy
      mech + one turret
- [x] 5. Maps: TileMap terrain, destructible/indestructible obstacles,
      pickups + ammo scavenging end-to-end
- [x] 6. Win condition + full screen loop (start → loadout → mission → debrief)
- [x] 7. content_forge editor plugin
- [x] 8. Placeholder SFX pass + polish

**Phase 1 complete.** Later phases: full weapon/armor roster, more
chassis/enemies/maps, alien tech, story/lore systems.
