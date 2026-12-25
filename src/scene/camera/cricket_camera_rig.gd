class_name CricketCameraRig
extends Node3D

enum CamMode {
	BAT_FRONT_FACING,
	BAT_BEHIND,
	SIDE_LEFT,
	SIDE_RIGHT,
	BOWLER_CAM,
	BROADCAST,
	DYNAMIC_BALL,
	CINEMATIC_FLYOVER,
	CINEMATIC_TOSS,
	CINEMATIC_WALKOUT,
	CINEMATIC_CELEBRATION,
	CINEMATIC_MILESTONE,
	REPLAY_FRONT,
	REPLAY_BACK,
	REPLAY_LEFT,
	REPLAY_RIGHT,
	REPLAY_CONTACT,
	DRS_ORBIT
}

const BATTING_CAMERA_NAMES := [
	"Front-Facing Batter",
	"Behind Batter",
	"Left-Side",
	"Right-Side",
	"TV Broadcast",
	"Bowler View"
]

const BATTING_CAMERA_MODES := [
	CamMode.BAT_FRONT_FACING,
	CamMode.BAT_BEHIND,
	CamMode.SIDE_LEFT,
	CamMode.SIDE_RIGHT,
	CamMode.BROADCAST,
	CamMode.BOWLER_CAM
]

var camera: Camera3D
var mode: int = CamMode.BAT_FRONT_FACING
var preferred_batting_mode: int = CamMode.BAT_FRONT_FACING
var batter_hand_sign: float = 1.0 # +1 RHB, -1 LHB
var non_striker_x: float = -1.18
var follow_target_pos: Vector3 = Vector3(0.0, 1.0, 8.85)
var celebration_focus_pos: Vector3 = Vector3(0.0, 1.1, 9.0)

# User customization offsets (clamped safely to avoid clipping/obstruction)
var user_height_offset: float = 0.0 # [-1.0, +2.0]
var user_distance_offset: float = 0.0 # [-2.5, +4.0]
var user_zoom_offset: float = 0.0 # [-8.0, +14.0]

var desired_pos: Vector3 = Vector3(1.42, 2.15, -14.2)
var desired_look: Vector3 = Vector3(-0.12, 1.05, 8.85)
var orbit_angle: float = 0.0
var micro_shake_time: float = 0.0
var micro_shake_amp: float = 0.0

func _ready() -> void:
	_ensure_initialized()

func _ensure_initialized() -> void:
	if camera != null:
		return
	camera = Camera3D.new()
	camera.fov = 26.0
	camera.far = 420.0
	camera.near = 0.15
	add_child(camera)
	camera.position = desired_pos
	camera.look_at_from_position(desired_pos, desired_look, Vector3.UP)

func set_mode(new_mode: int, target_pos: Vector3 = Vector3.ZERO) -> void:
	_ensure_initialized()
	mode = new_mode
	if target_pos != Vector3.ZERO:
		follow_target_pos = target_pos
		celebration_focus_pos = target_pos
	if mode in [CamMode.DRS_ORBIT, CamMode.CINEMATIC_FLYOVER, CamMode.CINEMATIC_CELEBRATION, CamMode.CINEMATIC_TOSS]:
		orbit_angle = 0.0

func snap_to_mode(new_mode: int, target_pos: Vector3 = Vector3.ZERO) -> void:
	set_mode(new_mode, target_pos)
	var res := _compute_target_pose(0.016)
	camera.position = res["pos"]
	camera.fov = res["fov"]
	if camera.position.distance_to(res["look"]) > 0.2:
		camera.look_at_from_position(camera.position, res["look"], Vector3.UP)

func trigger_impact_shake(strength: float = 0.08) -> void:
	micro_shake_amp = clampf(strength, 0.0, 0.12)
	micro_shake_time = 0.22

func set_user_adjustments(height_off: float, dist_off: float, zoom_off: float) -> void:
	user_height_offset = clampf(height_off, -0.8, 2.0)
	user_distance_offset = clampf(dist_off, -2.5, 4.0)
	user_zoom_offset = clampf(zoom_off, -8.0, 14.0)

static func mode_label(cam_mode: int) -> String:
	match cam_mode:
		CamMode.BAT_FRONT_FACING: return "Front-Facing Batter"
		CamMode.BAT_BEHIND: return "Behind Batter"
		CamMode.SIDE_LEFT: return "Left-Side"
		CamMode.SIDE_RIGHT: return "Right-Side"
		CamMode.BOWLER_CAM: return "Bowler View"
		CamMode.BROADCAST: return "TV Broadcast"
		CamMode.DYNAMIC_BALL: return "Dynamic Ball"
		CamMode.REPLAY_FRONT: return "Replay: Front"
		CamMode.REPLAY_BACK: return "Replay: Back"
		CamMode.REPLAY_LEFT: return "Replay: Left"
		CamMode.REPLAY_RIGHT: return "Replay: Right"
		CamMode.REPLAY_CONTACT: return "Replay: Contact"
		CamMode.DRS_ORBIT: return "DRS Hawk-Eye"
	return "Broadcast"

func _process(delta: float) -> void:
	if camera == null:
		return
	var pose := _compute_target_pose(delta)
	desired_pos = pose["pos"]
	desired_look = pose["look"]
	var target_fov: float = pose["fov"]
	var lerp_spd: float = pose["lerp_spd"]

	# Prevent underground or stadium wall clipping
	desired_pos.y = maxf(0.42, desired_pos.y)
	if desired_pos.distance_to(desired_look) < 0.8:
		desired_pos = desired_look + Vector3(0.0, 0.8, -2.5)

	# Controlled subtle impact shake
	var shake_off := Vector3.ZERO
	if micro_shake_time > 0.0:
		micro_shake_time -= delta
		var fade := maxf(0.0, micro_shake_time / 0.22)
		shake_off = Vector3(sin(micro_shake_time * 95.0), cos(micro_shake_time * 78.0), 0.0) * micro_shake_amp * fade

	var t_alpha := minf(1.0, delta * lerp_spd)
	camera.position = camera.position.lerp(desired_pos + shake_off, t_alpha)
	camera.position.y = maxf(0.40, camera.position.y)
	camera.fov = clampf(lerpf(camera.fov, target_fov, minf(1.0, delta * 6.0)), 18.0, 72.0)

	if camera.position.distance_to(desired_look) > 0.25:
		var cur_xform := camera.global_transform
		var target_xform := cur_xform.looking_at(desired_look, Vector3.UP)
		camera.global_transform = cur_xform.interpolate_with(target_xform, minf(1.0, delta * lerp_spd * 1.15))

func _compute_target_pose(delta: float) -> Dictionary:
	var p := Vector3(1.42, 2.15, -14.2)
	var l := Vector3(-0.12, 1.05, 8.85)
	var fov := 26.0
	var lerp_spd := 6.5

	match mode:
		CamMode.BAT_FRONT_FACING:
			# Open-side telephoto front-on perspective: shows batter face, chest, stance & incoming ball clearly
			var open_side := batter_hand_sign
			var clear_x := 2.75 * open_side if signf(non_striker_x) == open_side else 2.05 * open_side
			p = Vector3(clear_x, 1.92 + user_height_offset * 0.55, -10.5 - user_distance_offset)
			l = Vector3(-0.08 * open_side, 0.96, 8.85)
			fov = 20.5 - user_zoom_offset * 0.5
			lerp_spd = 7.0
		CamMode.BAT_BEHIND:
			p = Vector3(0.42 * batter_hand_sign, 2.02 + user_height_offset * 0.55, 13.8 + user_distance_offset)
			l = Vector3(0.0, 0.98, -7.2)
			fov = 48.0 - user_zoom_offset * 0.7
			lerp_spd = 7.5
		CamMode.SIDE_LEFT:
			p = Vector3(-8.4 - user_distance_offset * 0.8, 1.55 + user_height_offset * 0.5, 7.6)
			l = Vector3(0.0, 0.94, 8.85)
			fov = 31.0 - user_zoom_offset * 0.5
			lerp_spd = 6.5
		CamMode.SIDE_RIGHT:
			p = Vector3(8.4 + user_distance_offset * 0.8, 1.55 + user_height_offset * 0.5, 7.6)
			l = Vector3(0.0, 0.94, 8.85)
			fov = 31.0 - user_zoom_offset * 0.5
			lerp_spd = 6.5
		CamMode.BOWLER_CAM:
			p = Vector3(0.95, 3.25 + user_height_offset * 0.7, -20.8 - user_distance_offset * 0.8)
			l = Vector3(0.0, 0.45, 5.4)
			fov = 38.0 - user_zoom_offset * 0.6
			lerp_spd = 6.5
		CamMode.BROADCAST:
			p = Vector3(1.55, 5.4 + user_height_offset, -24.5 - user_distance_offset)
			l = Vector3(0.0, 0.92, 6.5)
			fov = 34.0 - user_zoom_offset * 0.6
			lerp_spd = 5.5
		CamMode.DYNAMIC_BALL:
			var b := follow_target_pos
			var dist_center := Vector2(b.x, b.z).length()
			if dist_center < 16.0:
				p = Vector3(3.2 * signf(b.x + 0.1), 4.6 + user_height_offset * 0.6, -20.0)
			else:
				var out_dir := Vector3(b.x, 0.0, b.z).normalized()
				var side_vec := Vector3(-out_dir.z, 0.0, out_dir.x)
				p = b - out_dir * 16.5 + side_vec * 6.5 + Vector3(0.0, clampf(b.y + 4.8, 4.5, 22.0), 0.0)
			l = b + Vector3(0.0, 0.4, 0.0)
			fov = 44.0
			lerp_spd = 4.8
		CamMode.CINEMATIC_FLYOVER:
			orbit_angle += delta * 0.24
			var r := 68.0
			p = Vector3(cos(orbit_angle) * r, 24.0 + sin(orbit_angle * 2.0) * 4.0, sin(orbit_angle) * r)
			l = Vector3(0.0, 1.5, 0.0)
			fov = 48.0
			lerp_spd = 4.5
		CamMode.CINEMATIC_TOSS:
			orbit_angle += delta * 0.36
			p = Vector3(cos(orbit_angle) * 4.6, 1.75, sin(orbit_angle) * 4.6)
			l = Vector3(0.0, 1.15, 0.0)
			fov = 36.0
			lerp_spd = 5.0
		CamMode.CINEMATIC_WALKOUT:
			orbit_angle += delta * 0.28
			p = Vector3(2.8 - orbit_angle * 0.6, 1.45, 16.5 - orbit_angle * 1.4)
			l = Vector3(0.0, 1.25, 9.5)
			fov = 34.0
			lerp_spd = 5.0
		CamMode.CINEMATIC_CELEBRATION, CamMode.CINEMATIC_MILESTONE:
			orbit_angle += delta * 0.52
			var f := celebration_focus_pos
			p = f + Vector3(cos(orbit_angle) * 3.8, 1.65, sin(orbit_angle) * 3.8)
			l = f + Vector3(0.0, 1.18, 0.0)
			fov = 32.0
			lerp_spd = 6.0
		CamMode.REPLAY_FRONT:
			p = Vector3(1.1 * batter_hand_sign, 1.45, 4.2)
			l = follow_target_pos + Vector3(0.0, 0.25, 0.0)
			fov = 32.0
			lerp_spd = 8.0
		CamMode.REPLAY_BACK:
			p = Vector3(0.55 * batter_hand_sign, 1.85, 12.8)
			l = follow_target_pos + Vector3(0.0, 0.25, 0.0)
			fov = 42.0
			lerp_spd = 8.0
		CamMode.REPLAY_LEFT:
			p = Vector3(-5.5, 1.35, 8.6)
			l = follow_target_pos + Vector3(0.0, 0.25, 0.0)
			fov = 34.0
			lerp_spd = 8.0
		CamMode.REPLAY_RIGHT:
			p = Vector3(5.5, 1.35, 8.6)
			l = follow_target_pos + Vector3(0.0, 0.25, 0.0)
			fov = 34.0
			lerp_spd = 8.0
		CamMode.REPLAY_CONTACT:
			p = follow_target_pos + Vector3(2.4 * batter_hand_sign, 0.95, -2.6)
			l = follow_target_pos + Vector3(0.0, 0.25, 0.0)
			fov = 30.0
			lerp_spd = 9.0
		CamMode.DRS_ORBIT:
			orbit_angle += delta * 0.40
			p = Vector3(cos(orbit_angle) * 6.5, 1.75, 8.6 + sin(orbit_angle) * 3.4)
			l = Vector3(0.0, 0.50, 9.5)
			fov = 34.0
			lerp_spd = 6.0

	return {"pos": p, "look": l, "fov": fov, "lerp_spd": lerp_spd}
