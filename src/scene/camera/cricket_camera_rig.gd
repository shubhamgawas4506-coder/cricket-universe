class_name CricketCameraRig
extends Node3D

enum CamMode {
	BROADCAST,
	BATSMAN_CLOSE,
	BOWLING_AIM,
	FOLLOW_BALL,
	REPLAY_SLOMO,
	DRS_ORBIT
}

var camera: Camera3D
var mode: int = CamMode.BROADCAST
var follow_target_pos: Vector3 = Vector3(0.0, 1.0, 0.0)
var desired_pos: Vector3 = Vector3(0.95, 3.6, -21.5)
var desired_look: Vector3 = Vector3(0.0, 1.0, 9.0)
var drs_angle: float = 0.0

func _ready() -> void:
	_ensure_initialized()

func _ensure_initialized() -> void:
	if camera != null:
		return
	camera = Camera3D.new()
	camera.fov = 44.0
	camera.far = 360.0
	camera.near = 0.15
	add_child(camera)
	camera.position = desired_pos
	camera.look_at_from_position(desired_pos, desired_look, Vector3.UP)

func set_mode(new_mode: int, target_pos: Vector3 = Vector3.ZERO) -> void:
	_ensure_initialized()
	mode = new_mode
	follow_target_pos = target_pos
	if mode == CamMode.DRS_ORBIT:
		drs_angle = 0.0

func _process(delta: float) -> void:
	if camera == null:
		return
	var lerp_spd := 6.5
	var target_fov := 42.0

	match mode:
		CamMode.BROADCAST:
			# Classic TV camera behind bowler looking straight down the pitch at striker
			desired_pos = Vector3(0.85, 4.15, -22.5)
			desired_look = Vector3(0.0, 0.95, 8.8)
			target_fov = 38.0
			lerp_spd = 5.5
		CamMode.BATSMAN_CLOSE:
			desired_pos = Vector3(0.65, 1.95, 13.6)
			desired_look = Vector3(0.0, 1.15, -7.5)
			target_fov = 52.0
			lerp_spd = 7.0
		CamMode.BOWLING_AIM:
			desired_pos = Vector3(1.10, 4.80, -20.5)
			desired_look = Vector3(0.0, 0.35, 5.2)
			target_fov = 40.0
			lerp_spd = 6.0
		CamMode.FOLLOW_BALL:
			var clamped_b := follow_target_pos
			var cam_offset := Vector3(signf(clamped_b.x) * -6.0 + 4.0, maxf(6.5, clamped_b.y + 5.5), 14.0)
			if clamped_b.length() < 16.0:
				desired_pos = Vector3(1.8, 5.2, -20.5)
			else:
				desired_pos = clamped_b + cam_offset.normalized() * 18.0
				desired_pos.y = clampf(desired_pos.y, 4.2, 24.0)
			desired_look = clamped_b + Vector3(0.0, 0.5, 0.0)
			target_fov = 46.0
			lerp_spd = 4.2
		CamMode.REPLAY_SLOMO:
			desired_pos = follow_target_pos + Vector3(3.6, 1.65, -4.2)
			desired_look = follow_target_pos + Vector3(0.0, 0.45, 0.0)
			target_fov = 34.0
			lerp_spd = 8.0
		CamMode.DRS_ORBIT:
			drs_angle += delta * 0.42
			var rad := 7.2
			desired_pos = Vector3(cos(drs_angle) * rad, 1.85, 8.6 + sin(drs_angle) * 3.8)
			desired_look = Vector3(0.0, 0.48, 9.6)
			target_fov = 36.0
			lerp_spd = 6.0

	camera.position = camera.position.lerp(desired_pos, minf(1.0, delta * lerp_spd))
	camera.fov = lerpf(camera.fov, target_fov, minf(1.0, delta * 5.0))
	var cur_xform := camera.global_transform
	var target_xform := cur_xform.looking_at(desired_look, Vector3.UP)
	camera.global_transform = cur_xform.interpolate_with(target_xform, minf(1.0, delta * lerp_spd * 1.15))
