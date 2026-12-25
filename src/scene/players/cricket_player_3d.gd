class_name CricketPlayer3D
extends Node3D

enum EquipMode { FIELDER, BOWLER, BATTER, KEEPER }
enum AnimState {
	IDLE,
	BAT_STANCE,
	BAT_SWING,
	BOWL_RUNUP,
	BOWL_RELEASE,
	BOWL_FOLLOW,
	KEEPER_CROUCH,
	RUN,
	DIVE,
	THROW,
	CELEBRATE_WICKET,
	CELEBRATE_MILESTONE
}

var player_data: PlayerData
var equip_mode: int = EquipMode.FIELDER
var anim_state: int = AnimState.IDLE
var anim_time: float = 0.0
var is_left_handed: bool = false
var idle_phase: float = 0.0

# Swing parameters
var active_shot_name: String = "STRAIGHT_DRIVE"
var active_foot: String = "FRONT"
var active_shot_dir: Vector3 = Vector3(0, 0, -1)
var active_loft_deg: float = 10.0

# Rig joints
var pelvis: Node3D
var torso: Node3D
var head_pivot: Node3D
var arm_l: Node3D
var forearm_l: Node3D
var arm_r: Node3D
var forearm_r: Node3D
var leg_l: Node3D
var shin_l: Node3D
var leg_r: Node3D
var shin_r: Node3D
var bat_pivot: Node3D
var bat_blade_mesh: MeshInstance3D

# Visual / Equipment nodes
var chest_mesh: MeshInstance3D
var helmet_group: Node3D
var cap_mesh: MeshInstance3D
var ponytail_mesh: MeshInstance3D
var beard_mesh: MeshInstance3D
var pads_l: MeshInstance3D
var pads_r: MeshInstance3D
var glove_l: MeshInstance3D
var glove_r: MeshInstance3D

# Materials
var jersey_mat: StandardMaterial3D
var accent_mat: StandardMaterial3D
var pants_mat: StandardMaterial3D
var skin_mat: StandardMaterial3D
var hair_mat: StandardMaterial3D
var pad_mat: StandardMaterial3D

var _built: bool = false

func _ready() -> void:
	_ensure_initialized()

func _ensure_initialized() -> void:
	if _built:
		return
	_built = true
	idle_phase = randf_range(0.0, TAU)
	_build_rig()

func configure(p_data: PlayerData, team: TeamData, mode: int, is_whites: bool = false) -> void:
	_ensure_initialized()
	player_data = p_data
	equip_mode = mode
	is_left_handed = (p_data != null and p_data.batting_hand == PlayerData.Hand.LEFT)
	var h_scale := 1.0 if p_data == null else clampf(p_data.height_m / 1.78, 0.88, 1.12)
	scale = Vector3(h_scale, h_scale, h_scale)

	var pcol := Color(0.10, 0.32, 0.72) if team == null else team.primary_color
	var scol := Color(0.95, 0.72, 0.14) if team == null else team.secondary_color
	var jnum := 7 if p_data == null else p_data.jersey_number

	if jersey_mat != null:
		jersey_mat.albedo_color = Color.WHITE
		jersey_mat.albedo_texture = CharacterMeshBuilder.build_jersey_texture(pcol, scol, jnum, is_whites)
		accent_mat.albedo_color = pcol if is_whites else scol
		pants_mat.albedo_color = Color(0.94, 0.94, 0.95) if is_whites else pcol.darkened(0.24)
	if p_data != null and skin_mat != null:
		skin_mat.albedo_color = p_data.skin_tone
		hair_mat.albedo_color = p_data.hair_color

	var show_helmet := (mode == EquipMode.BATTER)
	var show_pads := (mode == EquipMode.BATTER or mode == EquipMode.KEEPER)
	var show_bat := (mode == EquipMode.BATTER)
	var show_cap := (mode == EquipMode.KEEPER or mode == EquipMode.FIELDER)
	var is_women := (p_data != null and p_data.gender == "W")
	var has_beard := (p_data != null and not is_women and (p_data.jersey_number % 3 != 0))

	if helmet_group != null:
		helmet_group.visible = show_helmet
	if cap_mesh != null:
		cap_mesh.visible = show_cap
		var cmat := cap_mesh.material_override as StandardMaterial3D
		if cmat != null:
			cmat.albedo_color = pcol
	if ponytail_mesh != null:
		ponytail_mesh.visible = is_women
	if beard_mesh != null:
		beard_mesh.visible = has_beard
	if pads_l != null:
		pads_l.visible = show_pads
		pads_r.visible = show_pads
	if glove_l != null:
		glove_l.visible = show_pads
		glove_r.visible = show_pads
	if bat_pivot != null:
		bat_pivot.visible = show_bat

	if mode == EquipMode.BATTER:
		set_anim(AnimState.BAT_STANCE)
	elif mode == EquipMode.KEEPER:
		set_anim(AnimState.KEEPER_CROUCH)
	else:
		set_anim(AnimState.IDLE)

func set_anim(new_state: int) -> void:
	anim_state = new_state
	anim_time = 0.0

func trigger_bat_swing(shot_name: String, foot: String, shot_dir: Vector3, loft_deg: float) -> void:
	active_shot_name = shot_name
	active_foot = foot
	active_shot_dir = shot_dir
	active_loft_deg = loft_deg
	set_anim(AnimState.BAT_SWING)

func get_bat_obb() -> Dictionary:
	if bat_blade_mesh == null:
		return {"center": global_position + Vector3(0, 0.5, 0), "basis": Basis.IDENTITY, "half_extents": Vector3(0.056, 0.28, 0.036)}
	var xform := bat_blade_mesh.global_transform
	return {
		"center": xform.origin,
		"basis": xform.basis.orthonormalized(),
		"half_extents": Vector3(0.058, 0.28, 0.038)
	}

func _process(delta: float) -> void:
	anim_time += delta
	_apply_procedural_pose(delta)

func _smooth_joint(node: Node3D, target_rot: Vector3, speed: float, delta: float) -> void:
	node.rotation_degrees = node.rotation_degrees.lerp(target_rot, minf(1.0, delta * speed))

func _apply_procedural_pose(delta: float) -> void:
	if pelvis == null:
		return
	var hand_sign := -1.0 if is_left_handed else 1.0
	var sp := 14.0

	var t_pelvis_pos := Vector3(0.0, 0.94, 0.0)
	var t_pelvis_rot := Vector3.ZERO
	var t_torso_rot := Vector3.ZERO
	var t_head_rot := Vector3.ZERO
	var t_arm_l := Vector3.ZERO
	var t_forearm_l := Vector3.ZERO
	var t_arm_r := Vector3.ZERO
	var t_forearm_r := Vector3.ZERO
	var t_leg_l := Vector3.ZERO
	var t_shin_l := Vector3.ZERO
	var t_leg_r := Vector3.ZERO
	var t_shin_r := Vector3.ZERO
	var t_bat_rot := Vector3.ZERO

	match anim_state:
		AnimState.IDLE:
			var t_id := anim_time + idle_phase
			var breathe := sin(t_id * 2.0) * 1.8
			var weight_shift := sin(t_id * 0.9) * 3.0
			t_torso_rot = Vector3(4.0 + breathe, weight_shift, 0.0)
			t_head_rot = Vector3(-2.0, -weight_shift * 0.6, 0.0)
			t_arm_l = Vector3(-10.0, 0.0, -13.0)
			t_forearm_l = Vector3(-22.0, 0.0, 0.0)
			t_arm_r = Vector3(-10.0, 0.0, 13.0)
			t_forearm_r = Vector3(-22.0, 0.0, 0.0)
			t_bat_rot = Vector3(24.0, 0.0, 0.0)

		AnimState.KEEPER_CROUCH:
			var sway := sin((anim_time + idle_phase) * 2.4) * 2.5
			t_pelvis_pos = Vector3(0.0, 0.64, 0.0)
			t_torso_rot = Vector3(36.0, sway, 0.0)
			t_head_rot = Vector3(-28.0, -sway, 0.0)
			t_leg_l = Vector3(-54.0, 0.0, -10.0)
			t_shin_l = Vector3(86.0, 0.0, 0.0)
			t_leg_r = Vector3(-54.0, 0.0, 10.0)
			t_shin_r = Vector3(86.0, 0.0, 0.0)
			t_arm_l = Vector3(-50.0, 0.0, -14.0)
			t_forearm_l = Vector3(-28.0, 0.0, 0.0)
			t_arm_r = Vector3(-50.0, 0.0, 14.0)
			t_forearm_r = Vector3(-28.0, 0.0, 0.0)

		AnimState.BAT_STANCE:
			var tap := pow(absf(sin(anim_time * 3.1)), 2.0) * 5.0
			t_pelvis_pos = Vector3(0.0, 0.87, 0.0)
			t_pelvis_rot = Vector3(0.0, -76.0 * hand_sign, 0.0)
			t_torso_rot = Vector3(17.0, 20.0 * hand_sign, 0.0)
			t_head_rot = Vector3(-12.0, 56.0 * hand_sign, 0.0)
			t_leg_l = Vector3(-20.0, 0.0, -7.0)
			t_shin_l = Vector3(28.0, 0.0, 0.0)
			t_leg_r = Vector3(-20.0, 0.0, 7.0)
			t_shin_r = Vector3(28.0, 0.0, 0.0)
			t_arm_r = Vector3(-34.0 + tap, 0.0, -10.0 * hand_sign)
			t_forearm_r = Vector3(-42.0, 0.0, 0.0)
			t_arm_l = Vector3(-38.0 + tap, 0.0, 10.0 * hand_sign)
			t_forearm_l = Vector3(-38.0, 0.0, 0.0)
			t_bat_rot = Vector3(18.0 + tap, 0.0, 0.0)

		AnimState.BAT_SWING:
			sp = 26.0
			var t := clampf(anim_time / 0.56, 0.0, 1.0)
			var swing_p := smoothstep(0.06, 0.28, anim_time)
			var stride := 0.30 if active_foot == "FRONT" else -0.22
			t_pelvis_pos = Vector3(0.0, 0.82, -stride * clampf(t * 2.4, 0.0, 1.0))
			t_pelvis_rot = Vector3(0.0, (-66.0 + swing_p * 58.0) * hand_sign, 0.0)
			t_torso_rot = Vector3(24.0 if active_foot == "FRONT" else 8.0, (18.0 - swing_p * 44.0) * hand_sign, 0.0)
			t_head_rot = Vector3(-14.0, 34.0 * hand_sign, 0.0)
			t_leg_l = Vector3(-34.0 if active_foot == "FRONT" else -16.0, 0.0, -8.0)
			t_shin_l = Vector3(44.0, 0.0, 0.0)
			t_leg_r = Vector3(14.0 if active_foot == "FRONT" else -34.0, 0.0, 8.0)
			t_shin_r = Vector3(20.0, 0.0, 0.0)

			var is_horiz := active_shot_name in ["PULL", "HOOK", "CUT", "SWEEP"]
			if is_horiz:
				t_arm_r = Vector3(lerpf(-58.0, -12.0, swing_p), lerpf(-42.0, 88.0, swing_p) * hand_sign, 36.0 * hand_sign)
				t_forearm_r = Vector3(-32.0, 0.0, 0.0)
				t_arm_l = Vector3(-42.0, lerpf(-32.0, 76.0, swing_p) * hand_sign, -22.0 * hand_sign)
				t_bat_rot = Vector3(lerpf(-65.0, 48.0, swing_p), 0.0, 70.0 * hand_sign)
			else:
				var loft_follow := 148.0 if active_loft_deg > 18.0 else 110.0
				t_arm_r = Vector3(lerpf(38.0, -loft_follow, swing_p), 0.0, 12.0 * hand_sign)
				t_forearm_r = Vector3(lerpf(-58.0, -14.0, swing_p), 0.0, 0.0)
				t_arm_l = Vector3(lerpf(32.0, -loft_follow + 12.0, swing_p), 0.0, -12.0 * hand_sign)
				t_forearm_l = Vector3(lerpf(-54.0, -16.0, swing_p), 0.0, 0.0)
				t_bat_rot = Vector3(lerpf(-44.0, 56.0, swing_p), 0.0, -20.0 * active_shot_dir.x)

		AnimState.BOWL_RUNUP, AnimState.RUN:
			sp = 24.0
			var stride_phase := anim_time * 12.5
			var s := sin(stride_phase)
			t_pelvis_pos = Vector3(0.0, 0.90 + absf(cos(stride_phase)) * 0.08, 0.0)
			t_torso_rot = Vector3(16.0, s * 11.0, 0.0)
			t_leg_l = Vector3(s * 44.0, 0.0, 0.0)
			t_shin_l = Vector3(maxf(0.0, -s * 58.0) + 14.0, 0.0, 0.0)
			t_leg_r = Vector3(-s * 44.0, 0.0, 0.0)
			t_shin_r = Vector3(maxf(0.0, s * 58.0) + 14.0, 0.0, 0.0)
			t_arm_l = Vector3(-s * 52.0, 0.0, -10.0)
			t_forearm_l = Vector3(-68.0, 0.0, 0.0)
			t_arm_r = Vector3(s * 52.0, 0.0, 10.0)
			t_forearm_r = Vector3(-68.0, 0.0, 0.0)

		AnimState.BOWL_RELEASE:
			sp = 28.0
			var p := clampf(anim_time / 0.42, 0.0, 1.0)
			var is_left := player_data != null and player_data.is_left_arm_bowler()
			var is_spin := player_data != null and player_data.is_spin_bowler()
			var b_sign := -1.0 if is_left else 1.0
			var jump := 0.14 if is_spin else 0.25
			t_pelvis_pos = Vector3(0.0, 0.90 + sin(p * PI) * jump, 0.0)
			t_torso_rot = Vector3(lerpf(-12.0, 34.0, p), lerpf(42.0, -38.0, p) * b_sign, 0.0)
			t_leg_l = Vector3(-38.0 * p, 0.0, 0.0)
			t_leg_r = Vector3(26.0 * p, 0.0, 0.0)
			if is_left:
				t_arm_l = Vector3(lerpf(125.0, -170.0, p), 0.0, -14.0)
				t_arm_r = Vector3(lerpf(-72.0, 34.0, p), 0.0, 18.0)
			else:
				t_arm_r = Vector3(lerpf(125.0, -170.0, p), 0.0, 14.0)
				t_arm_l = Vector3(lerpf(-72.0, 34.0, p), 0.0, -18.0)

		AnimState.DIVE:
			sp = 24.0
			var p := clampf(anim_time / 0.55, 0.0, 1.0)
			t_pelvis_pos = Vector3(0.0, lerpf(0.85, 0.26, sin(p * PI)), 0.0)
			t_pelvis_rot = Vector3(0.0, 0.0, 76.0 * sin(p * PI))
			t_arm_r = Vector3(-140.0, 0.0, 16.0)
			t_arm_l = Vector3(-118.0, 0.0, -16.0)

		AnimState.THROW:
			sp = 26.0
			var p := clampf(anim_time / 0.35, 0.0, 1.0)
			t_torso_rot = Vector3(lerpf(-14.0, 28.0, p), lerpf(38.0, -42.0, p), 0.0)
			t_arm_r = Vector3(lerpf(90.0, -115.0, p), 0.0, 22.0)

		AnimState.CELEBRATE_WICKET:
			sp = 18.0
			var j := absf(sin(anim_time * 7.2)) * 0.28
			t_pelvis_pos = Vector3(0.0, 0.90 + j, 0.0)
			t_arm_l = Vector3(-158.0, 0.0, -24.0)
			t_arm_r = Vector3(-158.0, 0.0, 24.0)

		AnimState.CELEBRATE_MILESTONE:
			sp = 14.0
			t_torso_rot = Vector3(-6.0, sin(anim_time * 2.4) * 20.0, 0.0)
			t_arm_r = Vector3(-164.0, 0.0, 12.0)
			t_bat_rot = Vector3(18.0, 0.0, 0.0)

	pelvis.position = pelvis.position.lerp(t_pelvis_pos, minf(1.0, delta * sp))
	_smooth_joint(pelvis, t_pelvis_rot, sp, delta)
	_smooth_joint(torso, t_torso_rot, sp, delta)
	_smooth_joint(head_pivot, t_head_rot, sp, delta)
	_smooth_joint(arm_l, t_arm_l, sp, delta)
	_smooth_joint(forearm_l, t_forearm_l, sp, delta)
	_smooth_joint(arm_r, t_arm_r, sp, delta)
	_smooth_joint(forearm_r, t_forearm_r, sp, delta)
	_smooth_joint(leg_l, t_leg_l, sp, delta)
	_smooth_joint(shin_l, t_shin_l, sp, delta)
	_smooth_joint(leg_r, t_leg_r, sp, delta)
	_smooth_joint(shin_r, t_shin_r, sp, delta)
	_smooth_joint(bat_pivot, t_bat_rot, sp, delta)

func _build_rig() -> void:
	jersey_mat = StandardMaterial3D.new()
	jersey_mat.albedo_color = Color.WHITE
	jersey_mat.roughness = 0.72

	accent_mat = StandardMaterial3D.new()
	accent_mat.albedo_color = Color(0.96, 0.70, 0.14)
	accent_mat.roughness = 0.55

	pants_mat = StandardMaterial3D.new()
	pants_mat.albedo_color = Color(0.08, 0.22, 0.52)
	pants_mat.roughness = 0.78

	skin_mat = StandardMaterial3D.new()
	skin_mat.albedo_color = Color(0.76, 0.54, 0.38)
	skin_mat.roughness = 0.58

	hair_mat = StandardMaterial3D.new()
	hair_mat.albedo_color = Color(0.10, 0.08, 0.07)
	hair_mat.roughness = 0.82

	pad_mat = StandardMaterial3D.new()
	pad_mat.albedo_color = Color(0.95, 0.96, 0.97)
	pad_mat.roughness = 0.45

	var shoe_mat := StandardMaterial3D.new()
	shoe_mat.albedo_color = Color(0.92, 0.94, 0.97)
	shoe_mat.roughness = 0.42

	pelvis = Node3D.new()
	pelvis.position = Vector3(0.0, 0.94, 0.0)
	add_child(pelvis)

	var hip_m := MeshInstance3D.new()
	hip_m.mesh = CharacterMeshBuilder.get_pelvis_mesh()
	hip_m.material_override = pants_mat
	pelvis.add_child(hip_m)

	torso = Node3D.new()
	torso.position = Vector3(0.0, 0.06, 0.0)
	pelvis.add_child(torso)

	chest_mesh = MeshInstance3D.new()
	chest_mesh.mesh = CharacterMeshBuilder.get_torso_mesh()
	chest_mesh.material_override = jersey_mat
	torso.add_child(chest_mesh)

	# Sculpted Head + Face Details + Hair + Helmet + Cap
	head_pivot = Node3D.new()
	head_pivot.position = Vector3(0.0, 0.51, 0.0)
	torso.add_child(head_pivot)

	var head_m := MeshInstance3D.new()
	head_m.mesh = CharacterMeshBuilder.get_head_mesh()
	head_m.material_override = skin_mat
	head_pivot.add_child(head_m)

	_build_facial_details(head_pivot)

	var hair_m := MeshInstance3D.new()
	var hair_sp := SphereMesh.new()
	hair_sp.radius = 0.095
	hair_sp.height = 0.14
	hair_m.mesh = hair_sp
	hair_m.position = Vector3(0.0, 0.19, 0.015)
	hair_m.material_override = hair_mat
	head_pivot.add_child(hair_m)

	ponytail_mesh = MeshInstance3D.new()
	ponytail_mesh.mesh = CharacterMeshBuilder.get_limb_mesh("ponytail", 0.028, 0.024, 0.012, 0.16)
	ponytail_mesh.position = Vector3(0.0, 0.14, 0.095)
	ponytail_mesh.rotation_degrees = Vector3(25.0, 0.0, 0.0)
	ponytail_mesh.material_override = hair_mat
	ponytail_mesh.visible = false
	head_pivot.add_child(ponytail_mesh)

	cap_mesh = MeshInstance3D.new()
	var cap_sp := CylinderMesh.new()
	cap_sp.top_radius = 0.096
	cap_sp.bottom_radius = 0.102
	cap_sp.height = 0.075
	cap_mesh.mesh = cap_sp
	cap_mesh.position = Vector3(0.0, 0.215, 0.0)
	var cap_mat := StandardMaterial3D.new()
	cap_mat.albedo_color = Color(0.10, 0.32, 0.72)
	cap_mesh.material_override = cap_mat
	var cap_brim := MeshInstance3D.new()
	var cbr := BoxMesh.new()
	cbr.size = Vector3(0.16, 0.015, 0.08)
	cap_brim.mesh = cbr
	cap_brim.position = Vector3(0.0, -0.025, -0.105)
	cap_brim.material_override = cap_mat
	cap_mesh.add_child(cap_brim)
	head_pivot.add_child(cap_mesh)

	helmet_group = Node3D.new()
	helmet_group.position = Vector3(0.0, 0.16, 0.0)
	head_pivot.add_child(helmet_group)
	var helm_dome := MeshInstance3D.new()
	var hsp := SphereMesh.new()
	hsp.radius = 0.118
	hsp.height = 0.22
	helm_dome.mesh = hsp
	helm_dome.position = Vector3(0.0, 0.03, 0.0)
	helm_dome.material_override = jersey_mat
	helmet_group.add_child(helm_dome)
	var visor := MeshInstance3D.new()
	var vbox := BoxMesh.new()
	vbox.size = Vector3(0.18, 0.022, 0.08)
	visor.mesh = vbox
	visor.position = Vector3(0.0, 0.01, -0.12)
	visor.material_override = accent_mat
	helmet_group.add_child(visor)
	# Multi-bar titanium faceguard grill
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(0.76, 0.79, 0.84)
	gmat.metallic = 0.8
	gmat.roughness = 0.3
	for gy in [-0.035, -0.065, -0.095]:
		var bar := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.155, 0.008, 0.012)
		bar.mesh = bm
		bar.position = Vector3(0.0, gy, -0.118)
		bar.material_override = gmat
		helmet_group.add_child(bar)

	# Tapered Anatomical Arms, Deltoids, Elbows & Hands
	arm_l = _make_tapered_limb(torso, Vector3(-0.178, 0.43, 0.0), "u_arm", 0.056, 0.048, 0.042, 0.28, jersey_mat)
	_make_joint_cap(arm_l, Vector3.ZERO, 0.058, jersey_mat)
	forearm_l = _make_tapered_limb(arm_l, Vector3(0.0, -0.275, 0.0), "f_arm", 0.042, 0.038, 0.030, 0.25, skin_mat)
	_make_joint_cap(forearm_l, Vector3.ZERO, 0.041, skin_mat)
	glove_l = _make_glove(forearm_l, Vector3(0.0, -0.26, 0.0), pad_mat)

	arm_r = _make_tapered_limb(torso, Vector3(0.178, 0.43, 0.0), "u_arm", 0.056, 0.048, 0.042, 0.28, jersey_mat)
	_make_joint_cap(arm_r, Vector3.ZERO, 0.058, jersey_mat)
	forearm_r = _make_tapered_limb(arm_r, Vector3(0.0, -0.275, 0.0), "f_arm", 0.042, 0.038, 0.030, 0.25, skin_mat)
	_make_joint_cap(forearm_r, Vector3.ZERO, 0.041, skin_mat)
	glove_r = _make_glove(forearm_r, Vector3(0.0, -0.26, 0.0), pad_mat)

	# Sculpted Willow Cricket Bat
	bat_pivot = Node3D.new()
	bat_pivot.position = Vector3(0.0, -0.26, -0.04)
	forearm_r.add_child(bat_pivot)

	var handle := MeshInstance3D.new()
	var h_cyl := CylinderMesh.new()
	h_cyl.top_radius = 0.016
	h_cyl.bottom_radius = 0.017
	h_cyl.height = 0.28
	handle.mesh = h_cyl
	handle.position = Vector3(0.0, -0.10, 0.0)
	var grip_mat := StandardMaterial3D.new()
	grip_mat.albedo_color = Color(0.14, 0.16, 0.20)
	handle.material_override = grip_mat
	bat_pivot.add_child(handle)

	bat_blade_mesh = MeshInstance3D.new()
	bat_blade_mesh.mesh = CharacterMeshBuilder.get_bat_blade_mesh()
	bat_blade_mesh.position = Vector3(0.0, -0.50, 0.0)
	var willow_mat := StandardMaterial3D.new()
	willow_mat.albedo_color = Color(0.92, 0.80, 0.58)
	willow_mat.roughness = 0.40
	bat_blade_mesh.material_override = willow_mat
	bat_pivot.add_child(bat_blade_mesh)

	var sticker := MeshInstance3D.new()
	var st_box := BoxMesh.new()
	st_box.size = Vector3(0.088, 0.24, 0.014)
	sticker.mesh = st_box
	sticker.position = Vector3(0.0, 0.02, 0.036)
	sticker.material_override = accent_mat
	bat_blade_mesh.add_child(sticker)

	# Tapered Anatomical Legs, Knee Joints, Contoured Pads & Ankle-Seated Shoes
	leg_l = _make_tapered_limb(pelvis, Vector3(-0.095, -0.04, 0.0), "thigh", 0.078, 0.068, 0.056, 0.42, pants_mat)
	_make_joint_cap(leg_l, Vector3.ZERO, 0.076, pants_mat)
	shin_l = _make_tapered_limb(leg_l, Vector3(0.0, -0.415, 0.0), "shin", 0.056, 0.054, 0.038, 0.42, pants_mat)
	_make_joint_cap(shin_l, Vector3.ZERO, 0.056, pants_mat)
	pads_l = _make_pad(shin_l, pad_mat)
	_make_shoe(shin_l, shoe_mat)

	leg_r = _make_tapered_limb(pelvis, Vector3(0.095, -0.04, 0.0), "thigh", 0.078, 0.068, 0.056, 0.42, pants_mat)
	_make_joint_cap(leg_r, Vector3.ZERO, 0.076, pants_mat)
	shin_r = _make_tapered_limb(leg_r, Vector3(0.0, -0.415, 0.0), "shin", 0.056, 0.054, 0.038, 0.42, pants_mat)
	_make_joint_cap(shin_r, Vector3.ZERO, 0.056, pants_mat)
	pads_r = _make_pad(shin_r, pad_mat)
	_make_shoe(shin_r, shoe_mat)

func _build_facial_details(head: Node3D) -> void:
	var sclera_mat := StandardMaterial3D.new()
	sclera_mat.albedo_color = Color(0.96, 0.96, 0.96)
	var iris_mat := StandardMaterial3D.new()
	iris_mat.albedo_color = Color(0.14, 0.10, 0.08)

	# Eyes + Brows
	for sx in [-0.032, 0.032]:
		var eye := MeshInstance3D.new()
		var esp := SphereMesh.new()
		esp.radius = 0.012
		esp.height = 0.016
		eye.mesh = esp
		eye.position = Vector3(sx, 0.135, -0.088)
		eye.material_override = sclera_mat
		head.add_child(eye)

		var pupil := MeshInstance3D.new()
		var psp := SphereMesh.new()
		psp.radius = 0.007
		psp.height = 0.012
		pupil.mesh = psp
		pupil.position = Vector3(sx, 0.135, -0.096)
		pupil.material_override = iris_mat
		head.add_child(pupil)

		var brow := MeshInstance3D.new()
		var bbx := BoxMesh.new()
		bbx.size = Vector3(0.026, 0.007, 0.008)
		brow.mesh = bbx
		brow.position = Vector3(sx, 0.155, -0.095)
		brow.material_override = hair_mat
		head.add_child(brow)

	# Nose & Ears
	var nose := MeshInstance3D.new()
	var nbx := BoxMesh.new()
	nbx.size = Vector3(0.016, 0.032, 0.020)
	nose.mesh = nbx
	nose.position = Vector3(0.0, 0.115, -0.098)
	nose.material_override = skin_mat
	head.add_child(nose)

	for ex in [-0.090, 0.090]:
		var ear := MeshInstance3D.new()
		var ebx := BoxMesh.new()
		ebx.size = Vector3(0.016, 0.036, 0.024)
		ear.mesh = ebx
		ear.position = Vector3(ex, 0.125, -0.005)
		ear.material_override = skin_mat
		head.add_child(ear)

	# Optional groomed beard jaw accent
	beard_mesh = MeshInstance3D.new()
	var b_cyl := CylinderMesh.new()
	b_cyl.top_radius = 0.078
	b_cyl.bottom_radius = 0.062
	b_cyl.height = 0.058
	beard_mesh.mesh = b_cyl
	beard_mesh.position = Vector3(0.0, 0.072, -0.018)
	beard_mesh.material_override = hair_mat
	head.add_child(beard_mesh)

func _make_tapered_limb(parent: Node3D, offset: Vector3, key: String, r_top: float, r_mid: float, r_bot: float, length: float, mat: Material) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = offset
	parent.add_child(pivot)
	var m := MeshInstance3D.new()
	m.mesh = CharacterMeshBuilder.get_limb_mesh(key, r_top, r_mid, r_bot, length)
	m.material_override = mat
	pivot.add_child(m)
	return pivot

func _make_joint_cap(parent: Node3D, offset: Vector3, rad: float, mat: Material) -> void:
	var j := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = rad
	sp.height = rad * 2.0
	sp.radial_segments = 10
	sp.rings = 6
	j.mesh = sp
	j.position = offset
	j.material_override = mat
	parent.add_child(j)

func _make_pad(shin: Node3D, mat: Material) -> MeshInstance3D:
	var p := MeshInstance3D.new()
	p.mesh = CharacterMeshBuilder.get_leg_pad_mesh()
	p.material_override = mat
	shin.add_child(p)
	return p

func _make_glove(forearm: Node3D, offset: Vector3, mat: Material) -> MeshInstance3D:
	var g := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.088, 0.115, 0.088)
	g.mesh = box
	g.position = offset
	g.material_override = mat
	forearm.add_child(g)
	return g

func _make_shoe(shin: Node3D, mat: Material) -> void:
	var sh := MeshInstance3D.new()
	sh.mesh = CharacterMeshBuilder.get_shoe_mesh()
	sh.position = Vector3(0.0, -0.425, 0.0)
	sh.material_override = mat
	shin.add_child(sh)
