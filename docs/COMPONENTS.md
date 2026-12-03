# Bhopal Royale — component list

Each item below can be worked on alone. Pick one component, sharpen it,
test it with its capture or test script, then commit. Status: ✅ solid,
🟡 works but rough, 🔴 weak or missing.

Run captures with Godot from the project root, for example:
`godot --path . --resolution 1280x600 --script res://tests/<file>.gd -- <out_dir>`

---

## 1. Characters

| # | Component | Files | Status | What to sharpen next |
|---|---|---|---|---|
| 1.1 | Face and head (male / female) | `avatar_head.gd`, `avatar.gd` `_build_face` | 🟡 | Real eyelid geometry, tear line, nose wings with more depth, a smile and blink, more face presets (round / long / sharp), 512 px texture on high-end phones |
| 1.2 | Hair styles | `avatar_head.gd` `hair_mesh`, `avatar.gd` `_build_hair` | 🟡 | Strand-card hair (fringe, layers), a ponytail and bun for female, better long-hair fall over the shoulders, beard as geometry |
| 1.3 | Body shape | `avatar.gd` ring tables | 🟡 | Body sliders (slim / athletic / heavy), real neck-to-shoulder blend, collarbones, knee and elbow caps |
| 1.4 | Hands | `avatar.gd` `_build_hand` | 🟡 | Separate finger joints that curl on the grip, knuckle detail |
| 1.5 | Clothes and wardrobe | `avatar.gd` painters, `app_flow.gd` wardrobe | 🟡 | Cloth folds, a jacket or hoodie as geometry, more Indian outfits (kurta, saree-style), logos and prints |
| 1.6 | Animation (walk, run, crouch, prone, swim) | `characters.gd` `animate`, `character_motion.gd` | 🟡 | Foot planting (no sliding), better turn-in-place, landing squash, climbing and vaulting poses |
| 1.7 | Gun holds and hands on weapons | `characters.gd` `_apply_hold` | ✅ | Reload hand moving to the magazine, a melee swing pose, throw pose for grenades |
| 1.8 | Bots' looks | `characters.gd` presets | 🟡 | Use the new avatar head and body for bots too, so everyone matches |

Tests: `tests/capture_faces.gd`, `tests/capture_hands.gd`, `tests/capture_gun_holds.gd`, `tests/capture_wardrobe.gd`

## 2. Player controls and feel

| # | Component | Files | Status | What to sharpen next |
|---|---|---|---|---|
| 2.1 | Movement and jump | `player.gd` `_process_ground` | ✅ | Slide on sprint + crouch, mantle over higher walls, smoother stairs |
| 2.2 | Camera (third person, scope, free look) | `player.gd`, `touch_hud.gd` eye button | 🟡 | Shoulder swap, camera collision in tight rooms, first-person mode |
| 2.3 | Shooting, recoil, hit feedback | `player.gd`, `weapon_models.gd` | 🟡 | Per-gun recoil patterns, bullet drop on snipers, hit markers with sound, damage numbers option |
| 2.4 | Throwables (frag, smoke, flash) | `grenade.gd`, throwables slot in `touch_hud.gd` | 🟡 | Throw arc preview while cooking, molotov, a throw animation |
| 2.5 | Healing (med kit, bandage, energy drink) | heal slot in `touch_hud.gd`, `player.gd` | 🟡 | Use time with a progress ring (cancel on move), heal-over-time for energy |
| 2.6 | Swimming and boats | `player.gd`, `bhopal_vehicle.gd` | 🟡 | Swim animation, splash effects, boat wake |

Tests: `tests/test_jump.gd`, `tests/test_auto_pickup.gd`

## 3. Touch HUD and UI

| # | Component | Files | Status | What to sharpen next |
|---|---|---|---|---|
| 3.1 | In-match touch HUD | `touch_hud.gd` | 🟡 | Clean up old hidden buttons in code, an HUD layout preset picker (2/3/4-finger), bigger hit areas on small phones |
| 3.2 | Minimap and big map | `touch_hud.gd`, `player.gd` radar | 🟡 | Map markers / pings, team positions, vehicle icons, zone timer on the map |
| 3.3 | Inventory / bag | `inventory_ui.gd`, `inventory_slot_tile.gd` | 🟡 | Drag-to-drop, attachments screen, weight / capacity bar |
| 3.4 | Lobby | `app_flow.gd` | 🟡 | Real lobby scene art (see memory note: Dronachal is a placeholder), squad members standing next to you |
| 3.5 | Wardrobe / armory / garage screens | `app_flow.gd` | 🟡 | 3D preview turntable with pinch zoom, item rarity, unlocks |
| 3.6 | Death screen and spectating | `spectate_ui.gd` | 🟡 new | Show killer's name and weapon, a "watch killer" button, a team-mate status list, kill-cam replay |
| 3.7 | Match results | `match_results.gd` | 🟡 | Team stats for duo / squad, a share card |
| 3.8 | Settings | `settings_ui.gd`, `settings_manager.gd` | 🟡 | Graphics presets per phone, sensitivity per scope, HUD opacity preview |
| 3.9 | Theme and icons | `ui_theme.gd`, `touch_hud.gd` `_draw_button_icon` | 🟡 | One icon style everywhere, a proper font pairing |

Tests: `tests/capture_touch_hud.gd`, `tests/capture_spectate.gd`, `tests/test_touch_scroll.gd`

## 4. Map and world

| # | Component | Files | Status | What to sharpen next |
|---|---|---|---|---|
| 4.1 | Map layout (real Bhopal) | `real_map.gd`, `map_data.gd`, `bhopal_map.gd` | 🟡 | Match real street layout more closely; landmarks (Taj-ul-Masajid, Upper Lake, VIP Road, DB Mall) |
| 4.2 | Buildings and interiors | `enterable_buildings.gd`, `building_door.gd`, `breakable_window.gd` | 🟡 | More interior layouts, stairs to roofs, furniture variety |
| 4.3 | Terrain, lake, vegetation | `real_map.gd` | 🟡 | Better water shader, grass density by distance, tree variety |
| 4.4 | Lighting and time of day | `main.tscn` environment | 🟡 | Sunset / night matches, better shadows on phone |
| 4.5 | Loot spread | `loot_crate.gd`, `loot_models.gd` | 🟡 | Loot tiers by area (hot drops), airdrops |

## 5. Vehicles

| # | Component | Files | Status | What to sharpen next |
|---|---|---|---|---|
| 5.1 | Vehicle models (jeep, bikes, auto, boats) | `vehicle_models.gd` | 🟡 | Interiors, damage states, number plates |
| 5.2 | Driving physics | `bhopal_vehicle.gd` | 🟡 | Drift on handbrake, bike lean, better hill climbing |
| 5.3 | Vehicle sound | `vehicle_audio.gd`, `audio_synth.gd` | 🟡 | Gear shifts, skid sounds |
| 5.4 | Shooting from vehicles | `vehicle_combat_hud.gd` | ✅ | Passenger seat swap button |

Tests: `tests/test_vehicles.gd`, `tests/capture_vehicles_ingame.gd`

## 6. Bots and match rules

| # | Component | Files | Status | What to sharpen next |
|---|---|---|---|---|
| 6.1 | Bot AI | `bot_ai.gd` | 🟡 | Use cover, loot before fighting, drive vehicles, team-play when filling squad slots |
| 6.2 | Match flow (plane, zone, end) | `game_manager.gd` | ✅ | Red zone bombing, zone damage that scales by phase |
| 6.3 | Results, XP, ranks | `game_manager.gd`, `player_profile.gd` | 🟡 | Season pass levels, rank badges |

Tests: `tests/test_quick_match.gd`

## 7. Online and team play

| # | Component | Files | Status | What to sharpen next |
|---|---|---|---|---|
| 7.1 | LAN / online session | `net.gd`, `online.gd` | 🟡 | Reconnect after a drop, host migration so leaving doesn't end the match |
| 7.2 | Party and invites | `party.gd`, `party_ui.gd` | 🟡 | Friends list with online status, invite by code |
| 7.3 | Remote players | `remote_player.gd` | 🟡 | Smoother movement (interpolation), full animation set |
| 7.4 | Voice chat | `voice_chat.gd` | 🟡 | Push-to-talk button on HUD, team-only channel |

## 8. Audio

| # | Component | Files | Status | What to sharpen next |
|---|---|---|---|---|
| 8.1 | Sound effects | `sfx.gd`, `audio_synth.gd` | 🟡 | Recorded gun sounds, distance echo, footsteps by surface |
| 8.2 | Music | — | 🔴 | Lobby theme and end-of-match sting |

## 9. Performance (mobile)

| # | Component | Files | Status | What to sharpen next |
|---|---|---|---|---|
| 9.1 | Physics cost | `player.gd`, `bot_ai.gd`, `bhopal_vehicle.gd` | 🔴 | Last phone match: about 30 FPS, physics 20–30 ms per frame. Fewer collision shapes, sleep far bodies, cheaper bot raycasts |
| 9.2 | Draw calls / triangles | map, characters | 🟡 | Merge static meshes, distance LODs for buildings, 400–850 draws today |
| 9.3 | Perf logging | `perf_trace.log` on phone | ✅ | Add per-system timings |

---

**Suggested order:** 9.1 (lag) → 3.6 (death screen extras) → 1.8 (bots use new
look) → 6.1 (bot AI) → 4.1 (map realism) → the rest.
