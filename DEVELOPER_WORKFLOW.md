# Bhopal Royale — Developer Workflow & Architecture Guide

This document gives new developers a complete picture of **Bhopal Royale** (`Godot 4.7`, `GL Compatibility`): how the game boots, how scripts and scenes communicate, how each gameplay system works, and **what you must understand before editing any code**.

---

## 1. Project Snapshot & Design Philosophy

- **Engine & Renderer:** Godot `4.7` (`GL Compatibility`, `window/stretch/mode="canvas_items"`, `pointing/emulate_touch_from_mouse=true` in `project.godot`).
- **Targets:** Desktop (keyboard + mouse) and Android ARM64 (`export_presets.cfg`, output `builds/BhopalRoyale.apk`).
- **Code-First / Procedural Architecture:** Aside from `main.tscn` and `assets/bhopal_real_map.glb`, **there are no `.tscn` subscenes for UI, weapons, characters, vehicles, or audio**. All HUDs, menus, 3D character/weapon/vehicle meshes, and synthesized sound effects are constructed procedurally in GDScript.
- **Global Autoload:** Only `PlayerProfile` (`res://scripts/player_profile.gd`) is registered as an autoload in `project.godot`. Other shared helpers (`Characters`, `SettingsManager`, `UITheme`, `BhopalMap`, `AudioSynth`, `Grenade`) are accessed via `class_name` static calls.

---

## 2. Directory & Script Map

| File | `class_name` / Base | Responsibility |
| :--- | :--- | :--- |
| `main.tscn` | Scene (`Node3D`) | Root scene: `GameManager`, `DirectionalLight3D`, `WorldEnvironment`, `NavigationRegion3D`, `Player`, `Bots/Bot1..3`, `VehicleSpawns/Rickshaw1..2`. |
| `project.godot` | Config | Input actions, `PlayerProfile` autoload, touch emulation, renderer config. |
| `export_presets.cfg` | Config | Android ARM64 export settings (`version/name="1.2.0"`). |
| `assets/bhopal_real_map.glb` | GLB | Imported OSM building + vegetation mesh for Bhopal. |
| `scripts/game_manager.gd` | `GameManager` (`Node`) | Match lifecycle, map loading/fallback, navmesh baking, bot/vehicle/loot spawning, drop plane, shrinking zone, redzones, supply drops, HLOD visibility range, debug benchmark. |
| `scripts/app_flow.gd` | `AppFlow` (`CanvasLayer`) | Pre-match UI flow: Splash → Permissions → Guest Login → Lobby (Map, Fighter, Loadout, Settings). |
| `scripts/player.gd` | `Player` (`CharacterBody3D`) | Player state machine, movement, camera/ADS/recoil/sway/gyro, weapons & ballistics, auto-pickup, tactical map, desktop HUD, pause menu, damage/death. |
| `scripts/bot_ai.gd` | `BotAI` (`CharacterBody3D`) | Bot drop/skydive, ground AI (`NavigationAgent3D`), LOD simulation/animation throttling, loot, line-of-sight combat, grenades, shared tracer pool. |
| `scripts/characters.gd` | `Characters` (`Node`) | Fighter roster (`ROSTER`), perks, procedural character/weapon/parachute meshes, 25-param procedural `animate()` blender (with head tracking, recoil/flinch, reload glance), legacy `CharacterSelectUI`. |
| `scripts/character_motion.gd` | `CharacterMotion` (`RefCounted`) | Shared PUBG-style camera-wise locomotion, lower/upper-body separation, freelook heading lock, and anatomical neck/head look-tracking used by `Player` and `BotAI`. |
| `scripts/bhopal_map.gd` | `BhopalMap` (`Node3D`) | Procedural triplanar materials, `enhance_real_map()` (rooftop props, `HeroInterior` enterable rooms, trees), and procedural fallback map when `.glb` is missing. |
| `scripts/bhopal_vehicle.gd` | `BhopalVehicle` (`VehicleBody3D`) | 4 vehicle variants (`auto_rickshaw`, `bhopal_jeep`, `motorcycle`, `boat`), physics, lake bounds, headlights/horn, ramming, vehicle HP/smoke/grip damage, enter/exit. |
| `scripts/loot_crate.gd` | `LootCrate` (`StaticBody3D`) | World loot boxes, `death_crate` bundles, and `airdrop` care packages with red flare smoke columns. |
| `scripts/grenade.gd` | `Grenade` (`RigidBody3D`) | `frag`, `smoke` (LOS-blocking collider on layer 10), and `flashbang` throwables. |
| `scripts/touch_hud.gd` | `TouchHUD` (`CanvasLayer`) | Mobile virtual joystick + sprint lock, right-side fire/aim drag, contextual buttons, nearby loot list, weapon cards, drag-and-drop HUD layout editor. |
| `scripts/inventory_ui.gd` | `InventoryUI` (`CanvasLayer`) | Pause-overlay inventory: weapon slot swapping/discarding, attachment swapping/dropping, consumable buttons, match kill/damage summary. |
| `scripts/inventory_slot_tile.gd` | `InventorySlotTile` (`Panel`) | Drag-and-drop weapon slot tile used by `InventoryUI`. |
| `scripts/settings_manager.gd` | `SettingsManager` (`RefCounted`) | Static settings state, persistence (`user://settings.cfg`), live player/graphics application, keybind rebinding, optional FPS counter. |
| `scripts/settings_ui.gd` | `SettingsUI` (`CanvasLayer`) | Tabbed Settings UI (Controls, Keybinds, Graphics) usable from both Lobby and in-match pause. |
| `scripts/ui_theme.gd` | `UITheme` (`Node`) | Shared color constants and `StyleBoxFlat` builders with metadata caching for HUD buttons. |
| `scripts/audio_synth.gd` | `AudioSynth` (`AudioStreamPlayer3D`) | Real-time procedural PCM audio (`22050 Hz`) for guns, suppressed guns, vehicle engines, horns, footsteps, swim, skids, impacts, splashes, clinks. |
| `scripts/player_profile.gd` | Autoload (`Node`) | Persistent XP, level, matches played, total kills, and best placement (`user://profile.save`). |

---

## 3. Runtime Boot & Match Lifecycle

```mermaid
flowchart TD
    A["project.godot: PlayerProfile autoload + main.tscn"] --> B["GameManager._ready()"]
    B --> C{"is_mobile check"}
    C -->|Mobile| D["Cap players=12, loot=45, vehicles=3, props=40, shadows off, preset=low"]
    C -->|Desktop| E["MAX_PLAYERS=20, loot=75, vehicles=4, props=120"]
    D --> F["_load_map() + NavigationMesh bake + BhopalMap.enhance_real_map()"]
    E --> F
    F --> G["Spawn Bots, Vehicles/Boats, Loot Crates, Zone Visual, Apply LOD"]
    G --> H{"Debug + user://bench exists?"}
    H -->|Yes| I["_run_benchmark(): skip menus, drop at BENCH_SPOT, log FPS"]
    H -->|No| J["_show_app_flow(): pause tree, spawn AppFlow (layer 40)"]
    J --> K["Splash (1.8s) -> Permissions -> Guest Login -> Lobby"]
    K -->|"START MATCH"| L["GameManager.begin_match(char_id, weapon_id, map_id)"]
    L --> M["Apply biome fog/sky, player loadout & character rig, unpause tree"]
    M --> N["_start_match(): Spawn DropPlane + start shrink/redzone/airdrop timers"]
    N --> O["Active Match Loop: plane -> freefall -> parachute -> ground/vehicle/swim"]
    O -->|"Player dies or alive_count <= 1"| P["_end_match(won) -> PlayerProfile.record_match() -> End Screen (layer 30)"]
    P -->|"PLAY AGAIN"| Q["get_tree().reload_current_scene()"]
```

### Important Startup Details
- **`main.tscn` pre-populates 3 bots (`Bot1..Bot3`) and 2 rickshaws (`Rickshaw1..2`)**. `GameManager._ensure_bot_population()` checks `get_tree().get_nodes_in_group("bot").size()` and spawns only the remaining bots needed to reach `effective_max_players - 1` (`19` on desktop, `11` on mobile).
- **Drop Plane Auto-Eject:** `DropPlane` flies across the map at `plane_altitude = 210.0`. At `progress >= 0.88`, `GameManager._update_plane()` calls `force_eject_from_plane()` on all remaining combatants; at `1.05`, the plane is freed.
- **Restart Flow:** Clicking `PLAY AGAIN` unpauses the tree and calls `get_tree().reload_current_scene()`. All runtime-spawned nodes live under `Main` or `GameManager` so scene reload resets match state cleanly.

---

## 4. Core Systems Breakdown

### A. Group & Node-Discovery Contracts
Systems stay decoupled by querying Godot **groups** rather than hard-coded node paths where possible:

- `"game_manager"` → `GameManager`
- `"player"` → `Player`
- `"bot"` / `"enemy"` → `BotAI` instances
- `"loot_crate"` → all `LootCrate` instances; `"airdrop"` → care package crates only
- `"vehicle"` → all `BhopalVehicle` instances
- `"grenade"` → active `Grenade` projectiles
- `"inventory_tiles"` → `InventorySlotTile` instances (for group-wide `refresh()`)

**Performance Note:** `GameManager` caches `"loot_crate"` and `"vehicle"` every `1.0s` (`CACHE_REFRESH_INTERVAL`) via `get_cached_crates()` and `get_cached_vehicles()`. Prefer these cached accessors over `get_tree().get_nodes_in_group()` in per-frame or AI loops.

### B. Player (`scripts/player.gd`) & Combat
- **Movement State Machine (`MoveState`):**
  - `PLANE` (0): Attached to `DropPlane`, collision disabled, `model_root.visible = false`.
  - `FREEFALL` (1): Accelerates down to `-45.0`, horizontal glide control; auto-deploys parachute at `PARACHUTE_DEPLOY_ALTITUDE` (`42.0m`).
  - `PARACHUTE` (2): Descent `-8.5`, horizontal steer, force-lands after `PARACHUTE_FORCE_LAND_TIMEOUT` (`14.0s`) near ground or stall.
  - `GROUND` (3): Full movement (`STAND`, `CROUCH`, `SIT`, `PRONE` stances), vaulting, leaning (`Q`/`E`), auto-pickup (`0.2s` tick), combat.
  - `DRIVING` (4): Player position tracks `current_vehicle.global_position`; `model_root` is reparented to `vehicle.driver_seat` and `SpringArm3D` to `vehicle.camera_mount`.
  - `SWIMMING` (5): Triggered when inside Bhojtal Lake bounds (`_is_in_deep_water()`) and `y <= 0.35`. Submerging below `y = -0.35` drains `breath` and deals drowning damage at `0`.
- **Weapon Slots & Ballistics:**
  - `weapon_slots`: 3-element array: indices `0` and `1` are primary guns, index `2` is always `"unarmed"` (Fists).
  - `WEAPON_TABLE` defines `assault_rifle`, `sniper`, `shotgun`, `smg`, `dmr`, `pistol`, `lmg`, and `unarmed`.
  - Firing raycasts from `camera.global_position` first to find `base_target`, then raycasts pellets from `chest_origin` toward `base_target` (with slight gravity drop compensation past `55m` on `sniper`/`dmr`).
  - Headshot threshold: hit `y >= target.global_position.y + 1.50` (`1.8x` damage, mitigated up to `35%` by `helmet`, then `50%` of remaining by `armor`).
  - **Object Pooling:** Player allocates `_tracer_pool` (12) and `_flash_pool` (4) + 1 `_flash_light` on scene root in `_init_fx_pools()`.
- **Boost & Healing:**
  - `medkit` (+50 HP up to `max_hp`), `bandage` (+15 HP capped at `80%` `max_hp`), `energy_drink` (+40 `boost`), `painkiller` (+60 `boost`).
  - `boost > 0` passively regenerates HP (`3.8/s` when `boost >= 60`, else `1.8/s`) and decays at `1.4/s`.

### C. Bot AI (`scripts/bot_ai.gd`)
- **State Machines:** `MoveState` (`PLANE`, `FREEFALL`, `PARACHUTE`, `GROUND`) and `TacState` (`ROAM_TO_ZONE`, `ATTACK`, `TAKE_COVER`, `HEAL`).
- **Performance Optimizations (Do Not Break):**
  - Bots further than `HALF_RATE_DIST` (`80m`) from the camera run `_physics_process_impl` on alternating ticks with `delta *= 2.0` and doubled `velocity` during `move_and_slide()`.
  - Expensive raycast scans (`_check_nearby_loot()`, `_scan_for_enemy()`, `_decide_state()`) run on `_ai_tick_timer` (`0.15s`), and obstacle avoidance raycasts cache for `0.15s`.
  - `Characters.animate()` skips frames by distance (`35m`, `90m`, `220m` / off-frustum).
  - Tracers use a static `MAX_TRACER_POOL = 16` (`SharedBotTracerPool`) shared across all bots.
- **Bot vs. Player Differences:** Bots do not have `weapon_slots` or attachments—they hold a single `current_weapon` string, call `game_manager.collect_loot()`, and deal flat `fire_damage` (`9.0` default) instead of reading `Player.WEAPON_TABLE`.

### D. Map, Biomes & LOD (`scripts/bhopal_map.gd`, `scripts/game_manager.gd`)
- **Primary Map (`assets/bhopal_real_map.glb`):**
  - Loaded under `NavigationRegion3D`. Static trimesh collisions are auto-generated for every `MeshInstance3D` without a `StaticBody3D` child.
  - `GameManager._build_real_map_ground_and_lake()` adds `BaseGround` (top at `y = -0.05` to avoid z-fighting with `.glb` overlays), Bhojtal Lake (`x = -map_size * 0.48, z = 120.0`, size `360x900`, `y = 0.15`), and 4 perimeter invisible walls at `±map_size * 0.65`.
  - `BhopalMap.enhance_real_map()` replaces `"wall"`, `"roof"`, and `"vegetation"` materials with procedural triplanar textures, places rooftop props (water tanks, HVAC, chhatri domes), spawns enterable `HeroInterior` loot rooms, and scatters trees.
- **Fallback Map:** If `REAL_MAP_PATH` is missing, `bhopal_map.gd` is attached to `map_root` and builds a procedural Bhopal (Upper Lake, VIP Road, Old Bhopal, Van Vihar hill).
- **Biomes (`_apply_map_biome`):** `"bhopal_royale"` uses `FOG_MODE_DEPTH` (matched to `draw_distance` in `SettingsManager.apply_graphics`); `"van_vihar"` uses green `FOG_MODE_EXPONENTIAL`.
- **HLOD-lite (`_apply_visibility_lod`):** Traverses the scene tree and sets `visibility_range_end = max(40.0, aabb_size * 60.0)` for meshes smaller than `40m`, **explicitly skipping `"bot"` and `"player"` groups** so combatants stay visible at sniper range.

### E. Vehicles (`scripts/bhopal_vehicle.gd`)
- Four variants via `vehicle_variant`: `"auto_rickshaw"`, `"bhopal_jeep"`, `"motorcycle"`, `"boat"`.
- **Coordinate Orientation:** Vehicle `body_root` and `camera_mount` expect forward `+Z` (note `Boat bow (+Z)` matches `CameraMount` facing `+Z`, whereas `Player` character rigs face `+Z` inside `model_root` rotated `PI`).
- **Boat Physics:** `gravity_scale = 0.0`, bobs around `WATER_LEVEL` (`0.16`), clamps to `_lake_bounds` derived from `GameManager.map_size`.
- **Damage State:** Below `35%` HP shows `_damage_smoke`; below `30%` reduces `wheel_friction_slip` to `55%`; at `0` HP ejects driver, deals `35.0` damage, and frees vehicle.

### F. UI, Touch HUD, Inventory & Settings
- **CanvasLayer Z-Ordering:**
  - `Player._hud` (`CanvasLayer`): default layer (`1`) — compass, radar, bars, crosshair, scope overlay, kill feed, tactical map (`_map_layer` spawned separately).
  - `TouchHUD`: `layer = 5` (visible when `OS.has_feature("mobile"|"android"|"ios")` or `DisplayServer.is_touchscreen_available()`). Supports drag-reposition edit mode saved to `user://hud_layout.save` (`LAYOUT_VERSION = 2`).
  - `Characters.CharacterSelectUI`: `layer = 25` (legacy helper; `AppFlow` handles selection now).
  - `InventoryUI`: `layer = 29` (pauses tree).
  - Match End Screen (`GameManager`): `layer = 30` (pauses tree).
  - `SettingsUI`: `layer = 32` (pauses tree if in-match).
  - `AppFlow`: `layer = 40` (pauses tree until match starts).
  - `SettingsManager._fps_layer`: `layer = 50`.
- **UITheme Caching Rule:** `UITheme.apply_action_button()` stores a `_ui_style_key` metadata string on buttons and returns early if unchanged. Never bypass this for per-frame HUD syncs—rebuilding `StyleBoxFlat` overrides every frame costs ~40ms/tick on mobile.

### G. Procedural Audio (`scripts/audio_synth.gd`)
- Spawns an `AudioStreamPlayer3D` with `AudioStreamGenerator` (`22050 Hz`).
- Enforces a global voice budget: `MAX_CONCURRENT_VOICES = 14`. If more than 14 `AudioSynth` nodes exist in the scene tree, new ones will not play (`_playback` remains null). Always `queue_free()` temporary one-shot `AudioSynth` nodes after playback!

---

## 5. "Read Before You Edit" — Critical Gotchas & Checklists

1. **Duplicate / Legacy Settings Paths in `Player`:**
   - `SettingsManager` + `SettingsUI` (`user://settings.cfg`) is the active system used by `AppFlow` and `Player.open_settings_menu()`.
   - However, `Player` still contains fallback methods (`_open_builtin_settings_ui()`, `_load_local_settings()` using `user://player_controls.cfg`) in case `settings_ui.gd` cannot be loaded. Keep `Player._sync_from_settings_manager()` aligned if you add new settings to `SettingsManager`.
2. **Duplicate / Legacy Map & Lake Bounds:**
   - The lake coordinates (`cx = -map_size * 0.48`, `z = 120.0`) are referenced independently in three places: `GameManager._build_real_map_ground_and_lake()`, `GameManager._spawn_boats()`, `BhopalVehicle._lake_bounds`, and `Player._is_in_deep_water()` / `_process_swimming()`. If you move or resize Bhojtal Lake, update **all four**.
3. **Grenade Smoke Layer (`1 << 9`):**
   - Smoke spheres place a `StaticBody3D` on `SMOKE_COLLISION_LAYER = 1 << 9` (physics layer 10) so raycasts (`_scan_for_enemy` / `_fire`) collide with smoke, while `Player` and `BotAI` (default mask `1`) walk straight through it. Keep `collision_mask` on characters free of layer 10.
4. **Input Mode & Pause State:**
   - Whenever closing an overlay (`InventoryUI`, `SettingsUI`, `_map_layer`, pause menu), always restore `get_tree().paused` appropriately and call `player.refresh_input_mode()` so desktop mouse capture (`MOUSE_MODE_CAPTURED`) vs. touch/menu cursor (`MOUSE_MODE_VISIBLE`) stays in sync.
5. **Rig Forward Axis (`+Z` vs `-Z`):**
   - Procedural character rigs (`Characters`) and vehicles (`BhopalVehicle`) are built facing `+Z`. `Player` and `BotAI` rotate `model_root.rotation.y = PI` to align with Godot's `-Z` forward. When `Player` enters a vehicle (`enter_vehicle`), `model_root` is reparented to `driver_seat` with `rotation = Vector3.ZERO` (facing `+Z` with the vehicle), and restored to `PI` on `exit_vehicle()`.
6. **Adding New Content — Files to Update Together:**
   - **New Weapon:** Add stats to `Player.WEAPON_TABLE`, `fire_mode_auto`, `ammo`, `reserve_ammo`, `weapon_scope`, `weapon_mag_bonus`; add mesh in `Characters.build_weapon_mesh()` + key in `build_weapon_set()`; add glyph case in `TouchHUD._draw_weapon_glyph()`; add loot color/name in `LootCrate.COLOR_BY_TYPE`, `GameManager.LOOT_TABLE`, `Player._loot_display_name()`, and `BotAI._check_nearby_loot()`.
   - **New Character:** Add entry to `Characters.ROSTER`, fabric pattern in `Characters._fabric_mat()`, and any accessory mesh in `build_character_rig()`. `AppFlow` and `BotAI` read `Characters.get_ids()` dynamically.
   - **New Vehicle:** Add branch in `BhopalVehicle._ready()` (body, wheels, lights, `driver_seat`), `get_display_name()`, engine profile in `AudioSynth._fill()`, and spawn variant list in `GameManager._spawn_extra_vehicles()`.
   - **New Rebindable Input:** Add action in `project.godot` `[input]` and append action name to `SettingsManager.REBINDABLE_ACTIONS`.
   - **New Touch HUD Element:** Add default offset to `TouchHUD.DEFAULT_LAYOUT` and bump `LAYOUT_VERSION` (otherwise existing `user://hud_layout.save` files will miss the new key or overwrite layout defaults).
7. **Mobile Performance Guardrails:**
   - `GameManager` halves bot/prop/crate counts and disables sun shadows on mobile.
   - `BotAI` throttles AI raycasts (`0.15s`), halves distant physics tick rates (`>80m`), and skips off-screen animation.
   - Never add per-crate `OmniLight3D`s or `CSG*` runtime meshes, and avoid `get_nodes_in_group()` inside `_process` / `_physics_process`.
   - **Debug Benchmarking:** Creating an empty `user://bench` file in a debug build skips `AppFlow`, drops the player at `BENCH_SPOT`, and prints `PERF` + `BENCH avg_fps` metrics. (`user://bench_nolod` disables `_apply_visibility_lod` for comparison.)
