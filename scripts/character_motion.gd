extends RefCounted
class_name CharacterMotion

# Shared PUBG-style camera-wise locomotion, lower/upper-body separation, and
# anatomical head/neck look-tracking solver. Used by Player, BotAI, and any
# additional player controllers so every combatant shares the same motion feel.

const MAX_NECK_YAW := 1.35 # ~77 deg left/right head turn
const MAX_NECK_PITCH_UP := 0.72
const MAX_NECK_PITCH_DOWN := 0.78

var body_yaw: float = 0.0
var head_yaw_rel: float = 0.0
var head_pitch: float = 0.0
var head_recoil: float = 0.0
var head_flinch: float = 0.0
var _initialized: bool = false

func reset(yaw: float) -> void:
	body_yaw = yaw
	head_yaw_rel = 0.0
	head_pitch = 0.0
	head_recoil = 0.0
	head_flinch = 0.0
	_initialized = true

func on_fire(strength: float = 0.08) -> void:
	head_recoil = clampf(head_recoil + strength, 0.0, 0.22)

func on_hit(strength: float = 0.16) -> void:
	head_flinch = clampf(head_flinch + strength, 0.0, 0.32)

func step_effects(delta: float) -> void:
	head_recoil = lerpf(head_recoil, 0.0, minf(1.0, 14.0 * delta))
	head_flinch = lerpf(head_flinch, 0.0, minf(1.0, 10.0 * delta))

static func compute_camera_move_dir(cam_yaw: float, input_dir: Vector2) -> Vector3:
	if input_dir.length_squared() < 0.0001:
		return Vector3.ZERO
	var basis := Basis(Vector3.UP, cam_yaw)
	return (basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()

static func clamp_neck_yaw(raw_rel_yaw: float) -> float:
	# When the camera orbits far behind the character (>125 deg during freelook),
	# ease the head back toward center instead of snapping across +/-180 deg.
	var wrapped := wrapf(raw_rel_yaw, -PI, PI)
	if absf(wrapped) > 2.2:
		var back_blend := clampf((absf(wrapped) - 2.2) / (PI - 2.2), 0.0, 1.0)
		return lerpf(signf(wrapped) * MAX_NECK_YAW, 0.0, back_blend)
	return clampf(wrapped, -MAX_NECK_YAW, MAX_NECK_YAW)

func update_ground(
	delta: float,
	aim_yaw: float,
	cam_look_yaw: float,
	cam_look_pitch: float,
	move_dir: Vector3,
	input_dir: Vector2,
	moving: bool,
	combat_locked: bool,
	freelook: bool,
	proning: bool,
	leaning: bool
) -> Dictionary:
	if not _initialized:
		reset(aim_yaw)
	step_effects(delta)

	var prev_body_yaw := body_yaw
	if moving:
		var desired_yaw := aim_yaw
		if freelook:
			# Keep running along travel vector while camera orbits freely.
			if move_dir.length_squared() > 0.01:
				desired_yaw = atan2(-move_dir.x, -move_dir.z)
		elif combat_locked or proning:
			# Aim/fire/prone: square upper body to aim; legs angle slightly into strafe.
			var strafe_angle := clampf(-input_dir.x * 0.35, -0.45, 0.45) if not combat_locked else clampf(-input_dir.x * 0.22, -0.32, 0.32)
			desired_yaw = aim_yaw + strafe_angle
		else:
			# PUBG TPP camera-wise movement: forward/lateral moves turn body smoothly
			# toward travel direction while head tracks camera look direction.
			if input_dir.y <= 0.20 and move_dir.length_squared() > 0.01:
				desired_yaw = atan2(-move_dir.x, -move_dir.z)
			else:
				# Backpedaling keeps chest facing forward with slight strafe angle.
				desired_yaw = aim_yaw + clampf(input_dir.x * 0.32, -0.42, 0.42)
		var turn_speed := 13.0 if combat_locked else 10.5
		body_yaw = lerp_angle(body_yaw, desired_yaw, minf(1.0, turn_speed * delta))
	else:
		var yaw_gap := angle_difference(body_yaw, aim_yaw)
		if combat_locked or leaning or proning:
			body_yaw = lerp_angle(body_yaw, aim_yaw, minf(1.0, 11.0 * delta))
		elif not freelook and absf(yaw_gap) > deg_to_rad(42.0):
			body_yaw = lerp_angle(body_yaw, aim_yaw, minf(1.0, 7.5 * delta))

	var signed_turn_vel: float = angle_difference(prev_body_yaw, body_yaw) / maxf(delta, 0.001)
	var body_turn_rate: float = absf(signed_turn_vel)

	# Upper torso aim alignment stays tied to aim_yaw unless freelooking or free-running.
	var torso_target_yaw := body_yaw if (freelook and not combat_locked) else aim_yaw
	var rel_aim_yaw := angle_difference(body_yaw, torso_target_yaw)

	# Head tracks the camera's actual look direction (including freelook & strafe).
	var target_head_yaw := clamp_neck_yaw(angle_difference(body_yaw, cam_look_yaw))
	var target_head_pitch := clampf(cam_look_pitch, -MAX_NECK_PITCH_DOWN, MAX_NECK_PITCH_UP)
	head_yaw_rel = lerp_angle(head_yaw_rel, target_head_yaw, minf(1.0, 14.0 * delta))
	head_pitch = lerpf(head_pitch, target_head_pitch, minf(1.0, 14.0 * delta))

	return {
		"body_yaw": body_yaw,
		"body_turn_rate": body_turn_rate,
		"body_turn_vel": signed_turn_vel,
		"aim_yaw_rel": rel_aim_yaw,
		"head_yaw_rel": head_yaw_rel,
		"head_pitch": head_pitch,
		"head_impulse_x": head_recoil - head_flinch
	}

func update_air_or_vehicle(
	delta: float,
	ref_yaw: float,
	cam_look_yaw: float,
	cam_look_pitch: float
) -> Dictionary:
	if not _initialized:
		reset(ref_yaw)
	step_effects(delta)
	body_yaw = ref_yaw
	var target_head_yaw := clamp_neck_yaw(angle_difference(ref_yaw, cam_look_yaw))
	var target_head_pitch := clampf(cam_look_pitch, -MAX_NECK_PITCH_DOWN, MAX_NECK_PITCH_UP)
	head_yaw_rel = lerp_angle(head_yaw_rel, target_head_yaw, minf(1.0, 12.0 * delta))
	head_pitch = lerpf(head_pitch, target_head_pitch, minf(1.0, 12.0 * delta))
	return {
		"head_yaw_rel": head_yaw_rel,
		"head_pitch": head_pitch,
		"head_impulse_x": head_recoil - head_flinch
	}
