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

# Equipment nodes
var helmet_group: Node3D
var cap_mesh: MeshInstance3D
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
	_build_rig()

func configure(p_data: PlayerData, team: TeamData, mode: int, is_whites: bool = false) -> void:
	_ensure_initialized()
	player_data = p_data
	equip_mode = mode
	is_left_handed = (p_data != null and p_data.batting_hand == PlayerData.Hand.LEFT)
	var h_scale := 1.0 if p_data == null else clampf(p_data.height_m / 1.78, 0.88, 1.12)
	scale = Vector3(h_scale, h_scale, h_scale)

	if team != null and jersey_mat != null:
		jersey_mat.albedo_color = Color(0.94, 0.94, 0.95) if is_whites else team.primary_color
		accent_mat.albedo_color = team.primary_color if is_whites else team.secondary_color
		pants_mat.albedo_color = Color(0.94, 0.94, 0.95) if is_whites else team.primary_color.darkened(0.22)
	if p_data != null and skin_mat != null:
		skin_mat.albedo_color = p_data.skin_tone
		hair_mat.albedo_color = p_data.hair_color

	var show_helmet := (mode == EquipMode.BATTER)
	var show_pads := (mode == EquipMode.BATTER or mode == EquipMode.KEEPER)
	var show_bat := (mode == EquipMode.BATTER)
	var show_cap := (mode == EquipMode.KEEPER or mode == EquipMode.FIELDER)

	if helmet_group != null:
		helmet_group.visible = show_helmet
	if cap_mesh != null:
		cap_mesh.visible = show_cap
		var cmat := cap_mesh.material_override as StandardMaterial3D
		if cmat != null and team != null:
			cmat.albedo_color = team.primary_color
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
	# Returns world-space center, Basis, and half-extents of the bat blade for swept collision
	if bat_blade_mesh == null:
		return {"center": global_position + Vector3(0, 0.5, 0), "basis": Basis.IDENTITY, "half_extents": Vector3(0.054, 0.28, 0.034)}
	var xform := bat_blade_mesh.global_transform
	return {
		"center": xform.origin,
		"basis": xform.basis.orthonormalized(),
		"half_extents": Vector3(0.056, 0.28, 0.036)
	}

func _process(delta: float) -> void:
	anim_time += delta
	_apply_procedural_pose()

func _apply_procedural_pose() -> void:
	if pelvis == null:
		return
	var hand_sign := -1.0 if is_left_handed else 1.0

	# Reset base transforms smoothly
	pelvis.position = Vector3(0.0, 0.94, 0.0)
	pelvis.rotation_degrees = Vector3.ZERO
	torso.rotation_degrees = Vector3.ZERO
	head_pivot.rotation_degrees = Vector3.ZERO
	arm_l.rotation_degrees = Vector3.ZERO
	forearm_l.rotation_degrees = Vector3.ZERO
	arm_r.rotation_degrees = Vector3.ZERO
	forearm_r.rotation_degrees = Vector3.ZERO
	leg_l.rotation_degrees = Vector3.ZERO
	shin_l.rotation_degrees = Vector3.ZERO
	leg_r.rotation_degrees = Vector3.ZERO
	shin_r.rotation_degrees = Vector3.ZERO
	bat_pivot.position = Vector3(0.0, -0.22, -0.05)
	bat_pivot.rotation_degrees = Vector3.ZERO

	match anim_state:
		AnimState.IDLE:
			var sway := sin(anim_time * 2.1) * 1.8
			torso.rotation_degrees = Vector3(4.0, sway, 0.0)
			arm_l.rotation_degrees = Vector3(6.0, 0.0, 12.0)
			arm_r.rotation_degrees = Vector3(6.0, 0.0, -12.0)

		AnimState.KEEPER_CROUCH:
			pelvis.position = Vector3(0.0, 0.66, 0.0)
			torso.rotation_degrees = Vector3(34.0, 0.0, 0.0)
			head_pivot.rotation_degrees = Vector3(-24.0, 0.0, 0.0)
			leg_l.rotation_degrees = Vector3(-52.0, 0.0, 10.0)
			shin_l.rotation_degrees = Vector3(84.0, 0.0, 0.0)
			leg_r.rotation_degrees = Vector3(-52.0, 0.0, -10.0)
			shin_r.rotation_degrees = Vector3(84.0, 0.0, 0.0)
			arm_l.rotation_degrees = Vector3(-48.0, 0.0, 14.0)
			forearm_l.rotation_degrees = Vector3(-24.0, 0.0, 0.0)
			arm_r.rotation_degrees = Vector3(-48.0, 0.0, -14.0)
			forearm_r.rotation_degrees = Vector3(-24.0, 0.0, 0.0)

		AnimState.BAT_STANCE:
			var tap := absf(sin(anim_time * 3.0)) * 4.0
			pelvis.position = Vector3(0.0, 0.87, 0.0)
			pelvis.rotation_degrees = Vector3(0.0, -78.0 * hand_sign, 0.0)
			torso.rotation_degrees = Vector3(16.0, 22.0 * hand_sign, 0.0)
			head_pivot.rotation_degrees = Vector3(-12.0, 56.0 * hand_sign, 0.0)
			leg_l.rotation_degrees = Vector3(-18.0, 0.0, 6.0)
			shin_l.rotation_degrees = Vector3(26.0, 0.0, 0.0)
			leg_r.rotation_degrees = Vector3(-18.0, 0.0, -6.0)
			shin_r.rotation_degrees = Vector3(26.0, 0.0, 0.0)
			arm_r.rotation_degrees = Vector3(-28.0 + tap, 0.0, -12.0 * hand_sign)
			forearm_r.rotation_degrees = Vector3(-36.0, 0.0, 0.0)
			arm_l.rotation_degrees = Vector3(-32.0 + tap, 0.0, 16.0 * hand_sign)
			forearm_l.rotation_degrees = Vector3(-34.0, 0.0, 0.0)
			bat_pivot.rotation_degrees = Vector3(12.0 + tap, 0.0, 0.0)

		AnimState.BAT_SWING:
			# 0.00..0.14s backlift + stride, 0.14..0.28s strike zone, 0.28..0.65s follow-through
			var t := clampf(anim_time / 0.55, 0.0, 1.0)
			var swing_p := clampf((anim_time - 0.08) / 0.18, 0.0, 1.0)
			var stride := 0.28 if active_foot == "FRONT" else -0.22
			pelvis.position = Vector3(0.0, 0.84, -stride * clampf(t * 2.2, 0.0, 1.0))
			pelvis.rotation_degrees = Vector3(0.0, (-65.0 + swing_p * 55.0) * hand_sign, 0.0)
			torso.rotation_degrees = Vector3(22.0 if active_foot == "FRONT" else 6.0, (20.0 - swing_p * 42.0) * hand_sign, 0.0)
			head_pivot.rotation_degrees = Vector3(-14.0, 35.0 * hand_sign, 0.0)
			leg_l.rotation_degrees = Vector3(-30.0 if active_foot == "FRONT" else -15.0, 0.0, 8.0)
			shin_l.rotation_degrees = Vector3(40.0, 0.0, 0.0)
			leg_r.rotation_degrees = Vector3(12.0 if active_foot == "FRONT" else -32.0, 0.0, -8.0)
			shin_r.rotation_degrees = Vector3(18.0, 0.0, 0.0)

			var is_horiz := active_shot_name in ["PULL", "HOOK", "CUT", "SWEEP"]
			if is_horiz:
				arm_r.rotation_degrees = Vector3(lerpf(-55.0, -10.0, swing_p), lerpf(-40.0, 85.0, swing_p) * hand_sign, -45.0 * hand_sign)
				forearm_r.rotation_degrees = Vector3(-30.0, 0.0, 0.0)
				arm_l.rotation_degrees = Vector3(-40.0, lerpf(-30.0, 75.0, swing_p) * hand_sign, 25.0 * hand_sign)
				bat_pivot.rotation_degrees = Vector3(lerpf(-65.0, 45.0, swing_p), 0.0, 68.0 * hand_sign)
			else:
				var loft_follow := 145.0 if active_loft_deg > 18.0 else 108.0
				arm_r.rotation_degrees = Vector3(lerpf(35.0, -loft_follow, swing_p), 0.0, -14.0 * hand_sign)
				forearm_r.rotation_degrees = Vector3(lerpf(-55.0, -12.0, swing_p), 0.0, 0.0)
				arm_l.rotation_degrees = Vector3(lerpf(30.0, -loft_follow + 10.0, swing_p), 0.0, 14.0 * hand_sign)
				forearm_l.rotation_degrees = Vector3(lerpf(-50.0, -15.0, swing_p), 0.0, 0.0)
				bat_pivot.rotation_degrees = Vector3(lerpf(-42.0, 52.0, swing_p), 0.0, -18.0 * active_shot_dir.x)

		AnimState.BOWL_RUNUP, AnimState.RUN:
			var stride_phase := anim_time * 12.0
			var s := sin(stride_phase)
			pelvis.position = Vector3(0.0, 0.92 + absf(cos(stride_phase)) * 0.07, 0.0)
			torso.rotation_degrees = Vector3(14.0, s * 10.0, 0.0)
			leg_l.rotation_degrees = Vector3(s * 42.0, 0.0, 0.0)
			shin_l.rotation_degrees = Vector3(maxf(0.0, -s * 55.0) + 12.0, 0.0, 0.0)
			leg_r.rotation_degrees = Vector3(-s * 42.0, 0.0, 0.0)
			shin_r.rotation_degrees = Vector3(maxf(0.0, s * 55.0) + 12.0, 0.0, 0.0)
			arm_l.rotation_degrees = Vector3(-s * 48.0, 0.0, 8.0)
			forearm_l.rotation_degrees = Vector3(-65.0, 0.0, 0.0)
			arm_r.rotation_degrees = Vector3(s * 48.0, 0.0, -8.0)
			forearm_r.rotation_degrees = Vector3(-65.0, 0.0, 0.0)

		AnimState.BOWL_RELEASE:
			var p := clampf(anim_time / 0.42, 0.0, 1.0)
			var is_left := player_data != null and player_data.is_left_arm_bowler()
			var b_sign := -1.0 if is_left else 1.0
			pelvis.position = Vector3(0.0, 0.94 + sin(p * PI) * 0.22, 0.0)
			torso.rotation_degrees = Vector3(lerpf(-10.0, 32.0, p), lerpf(40.0, -35.0, p) * b_sign, 0.0)
			leg_l.rotation_degrees = Vector3(-35.0 * p, 0.0, 0.0)
			leg_r.rotation_degrees = Vector3(25.0 * p, 0.0, 0.0)
			if is_left:
				arm_l.rotation_degrees = Vector3(lerpf(120.0, -165.0, p), 0.0, 12.0)
				arm_r.rotation_degrees = Vector3(lerpf(-70.0, 30.0, p), 0.0, -18.0)
			else:
				arm_r.rotation_degrees = Vector3(lerpf(120.0, -165.0, p), 0.0, -12.0)
				arm_l.rotation_degrees = Vector3(lerpf(-70.0, 30.0, p), 0.0, 18.0)

		AnimState.DIVE:
			var p := clampf(anim_time / 0.55, 0.0, 1.0)
			pelvis.position = Vector3(0.0, lerpf(0.85, 0.26, sin(p * PI)), 0.0)
			pelvis.rotation_degrees = Vector3(0.0, 0.0, 74.0 * sin(p * PI))
			arm_r.rotation_degrees = Vector3(-135.0, 0.0, -18.0)
			arm_l.rotation_degrees = Vector3(-115.0, 0.0, 15.0)

		AnimState.THROW:
			var p := clampf(anim_time / 0.35, 0.0, 1.0)
			torso.rotation_degrees = Vector3(lerpf(-12.0, 26.0, p), lerpf(35.0, -40.0, p), 0.0)
			arm_r.rotation_degrees = Vector3(lerpf(85.0, -110.0, p), 0.0, -25.0)

		AnimState.CELEBRATE_WICKET:
			var j := absf(sin(anim_time * 7.5)) * 0.28
			pelvis.position = Vector3(0.0, 0.94 + j, 0.0)
			arm_l.rotation_degrees = Vector3(-155.0, 0.0, 24.0)
			arm_r.rotation_degrees = Vector3(-155.0, 0.0, -24.0)

		AnimState.CELEBRATE_MILESTONE:
			torso.rotation_degrees = Vector3(-5.0, sin(anim_time * 2.5) * 18.0, 0.0)
			arm_r.rotation_degrees = Vector3(-160.0, 0.0, -10.0)
			bat_pivot.rotation_degrees = Vector3(15.0, 0.0, 0.0)

func _build_rig() -> void:
	jersey_mat = StandardMaterial3D.new()
	jersey_mat.albedo_color = Color(0.10, 0.32, 0.72)
	jersey_mat.roughness = 0.72

	accent_mat = StandardMaterial3D.new()
	accent_mat.albedo_color = Color(0.96, 0.70, 0.14)
	accent_mat.roughness = 0.55

	pants_mat = StandardMaterial3D.new()
	pants_mat.albedo_color = Color(0.08, 0.22, 0.52)
	pants_mat.roughness = 0.78

	skin_mat = StandardMaterial3D.new()
	skin_mat.albedo_color = Color(0.76, 0.54, 0.38)
	skin_mat.roughness = 0.62

	hair_mat = StandardMaterial3D.new()
	hair_mat.albedo_color = Color(0.10, 0.08, 0.07)
	hair_mat.roughness = 0.8

	pad_mat = StandardMaterial3D.new()
	pad_mat.albedo_color = Color(0.95, 0.96, 0.97)
	pad_mat.roughness = 0.50

	var shoe_mat := StandardMaterial3D.new()
	shoe_mat.albedo_color = Color(0.92, 0.94, 0.97)
	shoe_mat.roughness = 0.45

	pelvis = Node3D.new()
	pelvis.position = Vector3(0.0, 0.94, 0.0)
	add_child(pelvis)

	# Hips mesh
	var hip_m := MeshInstance3D.new()
	var hip_box := CapsuleMesh.new()
	hip_box.radius = 0.15
	hip_box.height = 0.36
	hip_m.mesh = hip_box
	hip_m.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	hip_m.material_override = pants_mat
	pelvis.add_child(hip_m)

	# Torso / Jersey
	torso = Node3D.new()
	torso.position = Vector3(0.0, 0.08, 0.0)
	pelvis.add_child(torso)

	var chest_m := MeshInstance3D.new()
	var chest_box := BoxMesh.new()
	chest_box.size = Vector3(0.36, 0.48, 0.21)
	chest_m.mesh = chest_box
	chest_m.position = Vector3(0.0, 0.24, 0.0)
	chest_m.material_override = jersey_mat
	torso.add_child(chest_m)

	# Jersey collar & chest stripe
	var stripe_m := MeshInstance3D.new()
	var stripe_box := BoxMesh.new()
	stripe_box.size = Vector3(0.37, 0.09, 0.22)
	stripe_m.mesh = stripe_box
	stripe_m.position = Vector3(0.0, 0.38, 0.0)
	stripe_m.material_override = accent_mat
	torso.add_child(stripe_m)

	# Head + Helmet + Cap
	head_pivot = Node3D.new()
	head_pivot.position = Vector3(0.0, 0.52, 0.0)
	torso.add_child(head_pivot)

	var head_m := MeshInstance3D.new()
	var head_sp := SphereMesh.new()
	head_sp.radius = 0.115
	head_sp.height = 0.24
	head_m.mesh = head_sp
	head_m.position = Vector3(0.0, 0.12, 0.0)
	head_m.material_override = skin_mat
	head_pivot.add_child(head_m)

	var hair_m := MeshInstance3D.new()
	var hair_sp := SphereMesh.new()
	hair_sp.radius = 0.118
	hair_sp.height = 0.14
	hair_m.mesh = hair_sp
	hair_m.position = Vector3(0.0, 0.18, 0.01)
	hair_m.material_override = hair_mat
	head_pivot.add_child(hair_m)

	cap_mesh = MeshInstance3D.new()
	var cap_sp := CylinderMesh.new()
	cap_sp.top_radius = 0.115
	cap_sp.bottom_radius = 0.122
	cap_sp.height = 0.09
	cap_mesh.mesh = cap_sp
	cap_mesh.position = Vector3(0.0, 0.21, 0.0)
	var cap_mat := StandardMaterial3D.new()
	cap_mat.albedo_color = Color(0.10, 0.32, 0.72)
	cap_mesh.material_override = cap_mat
	head_pivot.add_child(cap_mesh)

	helmet_group = Node3D.new()
	helmet_group.position = Vector3(0.0, 0.15, 0.0)
	head_pivot.add_child(helmet_group)
	var helm_dome := MeshInstance3D.new()
	var hsp := SphereMesh.new()
	hsp.radius = 0.135
	hsp.height = 0.25
	helm_dome.mesh = hsp
	helm_dome.position = Vector3(0.0, 0.03, 0.0)
	helm_dome.material_override = jersey_mat
	helmet_group.add_child(helm_dome)
	var visor := MeshInstance3D.new()
	var vbox := BoxMesh.new()
	vbox.size = Vector3(0.20, 0.025, 0.09)
	visor.mesh = vbox
	visor.position = Vector3(0.0, 0.01, -0.14)
	visor.material_override = accent_mat
	helmet_group.add_child(visor)
	var grill := MeshInstance3D.new()
	var gbox := BoxMesh.new()
	gbox.size = Vector3(0.18, 0.09, 0.02)
	grill.mesh = gbox
	grill.position = Vector3(0.0, -0.06, -0.13)
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(0.75, 0.78, 0.82)
	gmat.metallic = 0.75
	grill.material_override = gmat
	helmet_group.add_child(grill)

	# Arms
	arm_l = _make_limb(torso, Vector3(-0.22, 0.43, 0.0), 0.052, 0.28, jersey_mat)
	forearm_l = _make_limb(arm_l, Vector3(0.0, -0.28, 0.0), 0.044, 0.26, skin_mat)
	glove_l = _make_glove(forearm_l, Vector3(0.0, -0.28, 0.0), pad_mat)

	arm_r = _make_limb(torso, Vector3(0.22, 0.43, 0.0), 0.052, 0.28, jersey_mat)
	forearm_r = _make_limb(arm_r, Vector3(0.0, -0.28, 0.0), 0.044, 0.26, skin_mat)
	glove_r = _make_glove(forearm_r, Vector3(0.0, -0.28, 0.0), pad_mat)

	# Willow Cricket Bat attached to lead forearm/hands
	bat_pivot = Node3D.new()
	bat_pivot.position = Vector3(0.0, -0.26, -0.04)
	forearm_r.add_child(bat_pivot)

	var handle := MeshInstance3D.new()
	var h_cyl := CylinderMesh.new()
	h_cyl.top_radius = 0.017
	h_cyl.bottom_radius = 0.017
	h_cyl.height = 0.28
	handle.mesh = h_cyl
	handle.position = Vector3(0.0, -0.10, 0.0)
	var grip_mat := StandardMaterial3D.new()
	grip_mat.albedo_color = Color(0.15, 0.16, 0.18)
	handle.material_override = grip_mat
	bat_pivot.add_child(handle)

	bat_blade_mesh = MeshInstance3D.new()
	var b_box := BoxMesh.new()
	b_box.size = Vector3(0.108, 0.56, 0.048)
	bat_blade_mesh.mesh = b_box
	bat_blade_mesh.position = Vector3(0.0, -0.50, 0.0)
	var willow_mat := StandardMaterial3D.new()
	willow_mat.albedo_color = Color(0.91, 0.78, 0.56)
	willow_mat.roughness = 0.42
	bat_blade_mesh.material_override = willow_mat
	bat_pivot.add_child(bat_blade_mesh)

	var sticker := MeshInstance3D.new()
	var st_box := BoxMesh.new()
	st_box.size = Vector3(0.095, 0.24, 0.052)
	sticker.mesh = st_box
	sticker.position = Vector3(0.0, 0.04, 0.0)
	sticker.material_override = accent_mat
	bat_blade_mesh.add_child(sticker)

	# Legs + Pads + Shoes
	leg_l = _make_limb(pelvis, Vector3(-0.10, -0.02, 0.0), 0.072, 0.42, pants_mat)
	shin_l = _make_limb(leg_l, Vector3(0.0, -0.42, 0.0), 0.058, 0.42, pants_mat)
	pads_l = _make_pad(shin_l, pad_mat)
	_make_shoe(shin_l, shoe_mat)

	leg_r = _make_limb(pelvis, Vector3(0.10, -0.02, 0.0), 0.072, 0.42, pants_mat)
	shin_r = _make_limb(leg_r, Vector3(0.0, -0.42, 0.0), 0.058, 0.42, pants_mat)
	pads_r = _make_pad(shin_r, pad_mat)
	_make_shoe(shin_r, shoe_mat)

func _make_limb(parent: Node3D, offset: Vector3, rad: float, length: float, mat: Material) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = offset
	parent.add_child(pivot)
	var m := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = rad
	cap.height = length
	cap.radial_segments = 8
	m.mesh = cap
	m.position = Vector3(0.0, -length * 0.5, 0.0)
	m.material_override = mat
	pivot.add_child(m)
	return pivot

func _make_pad(shin: Node3D, mat: Material) -> MeshInstance3D:
	var p := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.14, 0.44, 0.14)
	p.mesh = box
	p.position = Vector3(0.0, -0.21, -0.03)
	p.material_override = mat
	shin.add_child(p)
	return p

func _make_glove(forearm: Node3D, offset: Vector3, mat: Material) -> MeshInstance3D:
	var g := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.095, 0.12, 0.095)
	g.mesh = box
	g.position = offset
	g.material_override = mat
	forearm.add_child(g)
	return g

func _make_shoe(shin: Node3D, mat: Material) -> void:
	var sh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.10, 0.075, 0.24)
	sh.mesh = box
	sh.position = Vector3(0.0, -0.45, -0.05)
	sh.material_override = mat
	shin.add_child(sh)
