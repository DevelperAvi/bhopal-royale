extends CanvasLayer
class_name BuildingInteractHUD

# One manager for every building door and window:
#  - shows a PUBG-style context button right of the crosshair
#    (OPEN DOOR / CLOSE DOOR / VAULT) when the player is close to one;
#  - desktop: the "interact" key does the same when no loot/vehicle is near;
#  - jumping at a window from close range vaults through it (breaking glass);
#  - opens closed doors for bots walking up to them (4 Hz, one loop).
# Kept separate from touch_hud.gd / player.gd on purpose.

const DOOR_RANGE := 2.4
const WINDOW_RANGE := 1.7
const MOVE_GROUND := 3
const MOVE_SWIM := 5

var _doors: Array = []
var _windows: Array = []
var _btn: Button = null
var _target: Node = null
var _scan_t: float = 0.0
var _bot_t: float = 0.0
var _player: Node3D = null

func register_door(d: BuildingDoor) -> void:
	_doors.append(d)
	# Doors never move: cache the doorway centre once and bucket it in a
	# coarse grid so the bot check only looks at nearby doors.
	var c: Vector3 = d.centre_world()
	_door_centres[d] = c
	var cell := _cell(c)
	if not _door_grid.has(cell):
		_door_grid[cell] = []
	(_door_grid[cell] as Array).append(d)

const GRID := 8.0 # metres per cell (> DOOR_RANGE)
var _door_centres: Dictionary = {} # BuildingDoor -> Vector3
var _door_grid: Dictionary = {}    # Vector2i -> Array[BuildingDoor]

func _cell(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / GRID), floori(p.z / GRID))

func register_window(w: BreakableWindow) -> void:
	_windows.append(w)
	var cell := _cell(w.global_position) if w.is_inside_tree() else _cell(w.position)
	if not _win_grid.has(cell):
		_win_grid[cell] = []
	(_win_grid[cell] as Array).append(w)

var _win_grid: Dictionary = {} # Vector2i -> Array[BreakableWindow]

func door_count() -> int:
	return _doors.size()

func window_count() -> int:
	return _windows.size()

func _ready() -> void:
	layer = 6
	_btn = Button.new()
	_btn.anchor_left = 0.5
	_btn.anchor_right = 0.5
	_btn.anchor_top = 0.5
	_btn.anchor_bottom = 0.5
	_btn.offset_left = 110.0
	_btn.offset_right = 290.0
	_btn.offset_top = 30.0
	_btn.offset_bottom = 82.0
	UITheme.apply_action_button(_btn, UITheme.COL_GOLD, 24, 15)
	_btn.visible = false
	_btn.pressed.connect(_act)
	add_child(_btn)
	if OS.is_debug_build() and FileAccess.file_exists("user://bench_door"):
		_debug_door_showcase()

# Debug only (user://bench_door): stand in front of the nearest door, then
# open it and smash a window, so screenshots can verify the fixtures.
func _debug_door_showcase() -> void:
	await get_tree().create_timer(9.0).timeout
	_player = get_tree().get_first_node_in_group("player") as Node3D
	if _player == null or _doors.is_empty():
		return
	var best: BuildingDoor = null
	var best_d := INF
	for d in _doors:
		var dist: float = (d as BuildingDoor).centre_world().distance_to(_player.global_position)
		if dist < best_d:
			best = d
			best_d = dist
	var b: Node3D = best.get_parent()
	var outward: Vector3 = (b.global_transform.basis * Vector3(0, 0, 1)).normalized()
	var stand: Vector3 = best.centre_world() + outward * 3.2
	stand.y = b.global_position.y + 0.2
	_player.global_position = stand
	_player.velocity = Vector3.ZERO
	_player.look_at(Vector3(best.centre_world().x, stand.y, best.centre_world().z), Vector3.UP)
	_showcase_log("SHOWCASE at_door")
	await get_tree().create_timer(4.0).timeout
	best.set_open(true)
	_showcase_log("SHOWCASE door_open")
	# Log progress through the doorway for ~6 s (driven by a real joystick
	# swipe from adb) so we can see where/why the player stops.
	for i in 24:
		await get_tree().create_timer(0.25).timeout
		var depth: float = -(_player.global_position - best.centre_world()).dot(outward)
		var hits: Array = []
		if _player is CharacterBody3D:
			var cb: CharacterBody3D = _player
			for k in cb.get_slide_collision_count():
				var col := cb.get_slide_collision(k)
				var obj: Object = col.get_collider()
				hits.append("%s n=%s" % [(obj as Node).name if obj is Node else str(obj), str(col.get_normal()).substr(0, 22)])
		_showcase_log("SHOWCASE walk depth=%.2f y=%.2f state=%s vel=%s hits=%s" % [depth, _player.global_position.y, str(_player.get("move_state")), str(_player.velocity).substr(0, 30), ", ".join(hits)])
	await get_tree().create_timer(1.0).timeout
	for c in b.get_children():
		if c is BreakableWindow:
			c.shatter()
			break
	_showcase_log("SHOWCASE window_broken")

func _process(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
		if _player == null:
			return
	_scan_t -= delta
	if _scan_t <= 0.0:
		_scan_t = 0.1
		_scan()
	_bot_t -= delta
	if _bot_t <= 0.0:
		_bot_t = 0.25
		_open_doors_for_bots()
	# Jumping at a window from close range = vault through it.
	if _target is BreakableWindow and _player.get("velocity") != null:
		var vel: Vector3 = _player.velocity
		if vel.y > 2.0 and _facing(_target.global_position) > 0.35:
			_act()

func _scan() -> void:
	var ms = _player.get("move_state")
	var allowed: bool = ms == null or ms == MOVE_GROUND or ms == MOVE_SWIM
	var best: Node = null
	var best_d := INF
	if allowed and _player.is_physics_processing():
		var pp: Vector3 = _player.global_position
		# Only the grid cells around the player (was: every door and window on
		# the map, 3,150 checks 10x a second on the real Old Bhopal map).
		var pc := _cell(pp)
		var near_doors: Array = []
		var near_wins: Array = []
		for dx in [-1, 0, 1]:
			for dz in [-1, 0, 1]:
				var k := Vector2i(pc.x + dx, pc.y + dz)
				near_doors.append_array(_door_grid.get(k, []))
				near_wins.append_array(_win_grid.get(k, []))
		for d in near_doors:
			if not is_instance_valid(d):
				continue
			var dist: float = (_door_centres.get(d, Vector3.INF) as Vector3).distance_to(pp + Vector3(0, 1.0, 0))
			if dist < DOOR_RANGE and dist < best_d:
				best = d
				best_d = dist
		for w in near_wins:
			if not is_instance_valid(w):
				continue
			var wp: Vector3 = (w as Node3D).global_position
			if absf(wp.y - (pp.y + 1.2)) > 1.4:
				continue
			var dist2 := Vector2(wp.x - pp.x, wp.z - pp.z).length()
			if dist2 < WINDOW_RANGE and dist2 < best_d:
				best = w
				best_d = dist2
	_set_target(best)

func _set_target(t: Node) -> void:
	_target = t
	var txt := ""
	if t is BuildingDoor:
		txt = "CLOSE DOOR" if t.is_open else "OPEN DOOR"
	elif t is BreakableWindow:
		txt = "VAULT" if t.broken else "SMASH & VAULT"
	if _btn.text != txt:
		_btn.text = txt
	var vis := txt != ""
	if _btn.visible != vis:
		_btn.visible = vis

func _act() -> void:
	if _target == null or not is_instance_valid(_target) or _player == null:
		return
	if _target is BuildingDoor:
		_target.toggle(_player)
	elif _target is BreakableWindow:
		_target.vault(_player)
		_target = null
	_scan()

func _facing(world_pos: Vector3) -> float:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return 1.0
	var fwd := -cam.global_transform.basis.z
	fwd.y = 0.0
	var to := world_pos - _player.global_position
	to.y = 0.0
	if to.length_squared() < 0.0001 or fwd.length_squared() < 0.0001:
		return 1.0
	return fwd.normalized().dot(to.normalized())

# Was 12 bots x ~250 doors with a transform per door every call: measured
# 21-29 ms/s on the test phone as 6-7 ms hitches 4x per second. Now each bot
# checks only the doors in its own and neighbouring grid cells, using cached
# centres (squared distances, no transforms).
func _open_doors_for_bots() -> void:
	var r2 := DOOR_RANGE * DOOR_RANGE
	for bot in get_tree().get_nodes_in_group("bot"):
		if not is_instance_valid(bot):
			continue
		var bp: Vector3 = (bot as Node3D).global_position + Vector3(0, 1.0, 0)
		var bc := _cell(bp)
		for dx in [-1, 0, 1]:
			for dz in [-1, 0, 1]:
				var bucket = _door_grid.get(Vector2i(bc.x + dx, bc.y + dz))
				if bucket == null:
					continue
				for d in bucket:
					if is_instance_valid(d) and not d.is_open and (_door_centres[d] as Vector3).distance_squared_to(bp) < r2:
						d.set_open(true)

# Desktop: F/interact acts on the door/window when nothing else is nearby
# (loot and vehicles keep priority in Player).
func _unhandled_input(event: InputEvent) -> void:
	if _target == null or not event.is_action_pressed("interact"):
		return
	if _player and _player.get("_nearby_interactable") != null:
		return
	_act()
	get_viewport().set_input_as_handled()

# Debug showcase output also goes to user://showcase.log, because logcat can
# be cleared by other tools sharing the test phone.
func _showcase_log(msg: String) -> void:
	print(msg)
	var fa := FileAccess.open("user://showcase.log", FileAccess.READ_WRITE if FileAccess.file_exists("user://showcase.log") else FileAccess.WRITE)
	if fa:
		fa.seek_end()
		fa.store_line(msg)
		fa.close()
