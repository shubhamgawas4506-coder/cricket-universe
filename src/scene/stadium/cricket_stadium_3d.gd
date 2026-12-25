class_name CricketStadium3D
extends Node3D

var boundary_rx: float = 66.0
var boundary_rz: float = 68.0
var stand_color: Color = Color("#1d4ed8")

var world_env: WorldEnvironment
var sun_light: DirectionalLight3D
var fill_light: DirectionalLight3D
var pitch_mesh: MeshInstance3D
var outfield_mesh: MeshInstance3D
var pitch_mat: ShaderMaterial
var outfield_mat: ShaderMaterial
var crowd_multimesh: MultiMeshInstance3D
var crowd_base_transforms: Array[Transform3D] = []
var crowd_cheer_timer: float = 0.0
var crowd_density: float = 0.8

var striker_stumps_root: Node3D
var bowler_stumps_root: Node3D
var striker_stump_nodes: Array[Node3D] = []
var striker_bail_nodes: Array[Node3D] = []
var stump_broken_anim: float = 0.0
var broken_stump_idx: int = -1
var sightscreens: Array[MeshInstance3D] = []
var floodlight_panels: Array[StandardMaterial3D] = []
var floodlight_spots: Array[SpotLight3D] = []

var _built: bool = false

func _ready() -> void:
	_ensure_initialized()

func _ensure_initialized() -> void:
	if _built:
		return
	_built = true
	_build_environment()
	_build_ground_and_pitch()
	_build_boundary_and_sightscreens()
	_build_stumps()
	_build_stadium_bowl_and_floodlights()
	_build_crowd()

func configure_match(stadium_data: Dictionary, pitch_type: String, time_of_day: String, ball_color: int, weather: String, p_pitch_wear: float, graphics_preset: int) -> void:
	_ensure_initialized()
	boundary_rx = float(stadium_data.get("boundary_x", 66.0))
	boundary_rz = float(stadium_data.get("boundary_z", 68.0))
	stand_color = Color.html(str(stadium_data.get("stand_color", "#1d4ed8")))

	if outfield_mat != null:
		outfield_mat.set_shader_parameter("boundary_rx", boundary_rx)
		outfield_mat.set_shader_parameter("boundary_rz", boundary_rz)
		outfield_mat.set_shader_parameter("wetness", 0.55 if weather == "LIGHT_RAIN" else (0.25 if time_of_day == "NIGHT" else 0.0))

	if pitch_mat != null:
		var base_col := Color(0.64, 0.55, 0.40)
		match pitch_type:
			"GREEN": base_col = Color(0.42, 0.52, 0.34)
			"DUSTY": base_col = Color(0.69, 0.58, 0.42)
			"HARD": base_col = Color(0.68, 0.60, 0.46)
			"DAMP": base_col = Color(0.46, 0.42, 0.31)
		pitch_mat.set_shader_parameter("pitch_base", base_col)
		pitch_mat.set_shader_parameter("pitch_wear", p_pitch_wear)

	# Sightscreen contrast: White for Red ball, Dark Charcoal for White/Pink ball
	var ss_col := Color(0.95, 0.96, 0.97) if ball_color == MatchFormat.BallColor.RED else Color(0.11, 0.14, 0.18)
	for ss in sightscreens:
		var sm := ss.material_override as StandardMaterial3D
		if sm != null:
			sm.albedo_color = ss_col

	apply_lighting_and_weather(time_of_day, weather)
	apply_graphics_preset(graphics_preset)

func apply_lighting_and_weather(time_of_day: String, weather: String) -> void:
	if world_env == null or sun_light == null:
		return
	var sky_mat := world_env.environment.sky.sky_material as ProceduralSkyMaterial
	var lights_on := (time_of_day == "EVENING" or time_of_day == "NIGHT")

	match time_of_day:
		"DAY":
			sun_light.rotation_degrees = Vector3(-52.0, 38.0, 0.0)
			sun_light.light_color = Color(1.0, 0.97, 0.90)
			sun_light.light_energy = 1.45 if weather == "CLEAR" else 0.95
			fill_light.light_energy = 0.45
			sky_mat.sky_top_color = Color(0.18, 0.48, 0.85) if weather == "CLEAR" else Color(0.38, 0.45, 0.55)
			sky_mat.sky_horizon_color = Color(0.62, 0.78, 0.94) if weather == "CLEAR" else Color(0.58, 0.62, 0.68)
			sky_mat.ground_horizon_color = Color(0.25, 0.36, 0.22)
			world_env.environment.ambient_light_energy = 0.55
		"EVENING":
			sun_light.rotation_degrees = Vector3(-16.0, 62.0, 0.0)
			sun_light.light_color = Color(1.0, 0.72, 0.45)
			sun_light.light_energy = 1.15
			fill_light.light_energy = 0.55
			sky_mat.sky_top_color = Color(0.16, 0.24, 0.48)
			sky_mat.sky_horizon_color = Color(0.92, 0.52, 0.28)
			sky_mat.ground_horizon_color = Color(0.22, 0.18, 0.16)
			world_env.environment.ambient_light_energy = 0.45
		"NIGHT":
			sun_light.rotation_degrees = Vector3(-58.0, -35.0, 0.0)
			sun_light.light_color = Color(0.90, 0.95, 1.0)
			sun_light.light_energy = 1.18
			fill_light.light_energy = 0.65
			sky_mat.sky_top_color = Color(0.03, 0.05, 0.12)
			sky_mat.sky_horizon_color = Color(0.08, 0.12, 0.22)
			sky_mat.ground_horizon_color = Color(0.05, 0.07, 0.10)
			world_env.environment.ambient_light_energy = 0.38

	for mat in floodlight_panels:
		mat.emission_energy_multiplier = 4.5 if lights_on else 0.2
	for sp in floodlight_spots:
		sp.visible = lights_on

func apply_graphics_preset(preset: int) -> void:
	# 0=Low, 1=Medium, 2=High, 3=Ultra
	if sun_light != null:
		sun_light.shadow_enabled = preset >= 1
	var crowd_table: Array[int] = [320, 680, 1100, 1600]
	var vis_crowd: int = crowd_table[clampi(preset, 0, 3)]
	if crowd_multimesh != null and crowd_multimesh.multimesh != null:
		crowd_multimesh.multimesh.visible_instance_count = mini(vis_crowd, crowd_multimesh.multimesh.instance_count)

func trigger_crowd_cheer(duration: float = 2.6) -> void:
	crowd_cheer_timer = maxf(crowd_cheer_timer, duration)

func break_stumps(stump_index: int) -> void:
	broken_stump_idx = stump_index
	stump_broken_anim = 0.01

func reset_stumps() -> void:
	stump_broken_anim = 0.0
	broken_stump_idx = -1
	for i in range(striker_stump_nodes.size()):
		striker_stump_nodes[i].position = Vector3(BallPhysicsEngine.STUMP_X_POSITIONS[i], 0.355, 0.0)
		striker_stump_nodes[i].rotation = Vector3.ZERO
	if striker_bail_nodes.size() >= 2:
		striker_bail_nodes[0].position = Vector3(-0.0475, 0.722, 0.0)
		striker_bail_nodes[0].rotation = Vector3.ZERO
		striker_bail_nodes[1].position = Vector3(0.0475, 0.722, 0.0)
		striker_bail_nodes[1].rotation = Vector3.ZERO

func _process(delta: float) -> void:
	if stump_broken_anim > 0.0 and stump_broken_anim < 1.2:
		stump_broken_anim += delta * 2.4
		var t := minf(1.0, stump_broken_anim)
		var target_idx := broken_stump_idx if broken_stump_idx >= 0 else 1
		if target_idx < striker_stump_nodes.size():
			var s := striker_stump_nodes[target_idx]
			s.position = Vector3(BallPhysicsEngine.STUMP_X_POSITIONS[target_idx] + (target_idx - 1) * 0.25 * t, lerpf(0.355, 0.04, t), t * 1.45)
			s.rotation = Vector3(t * 1.52, t * 0.4, (target_idx - 1) * t * 0.65)
		for bi in range(striker_bail_nodes.size()):
			var bail := striker_bail_nodes[bi]
			var side := -1.0 if bi == 0 else 1.0
			var arc_y := maxf(0.03, 0.722 + sin(t * PI) * 0.85 - t * 0.70)
			bail.position = Vector3(side * (0.05 + t * 0.65), arc_y, t * 1.9)
			bail.rotation = Vector3(t * 7.0, t * 5.0 * side, t * 4.0)

	if crowd_cheer_timer > 0.0:
		crowd_cheer_timer -= delta
		_animate_crowd(Time.get_ticks_msec() * 0.009)

func _animate_crowd(phase: float) -> void:
	if crowd_multimesh == null or crowd_multimesh.multimesh == null:
		return
	var mm := crowd_multimesh.multimesh
	var cnt := mm.visible_instance_count
	for i in range(cnt):
		var t: Transform3D = crowd_base_transforms[i]
		var jump := absf(sin(phase + float(i) * 0.37)) * 0.36
		t.origin.y += jump
		mm.set_instance_transform(i, t)

func _build_environment() -> void:
	world_env = WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = 0.45
	world_env.environment = env
	add_child(world_env)

	sun_light = DirectionalLight3D.new()
	sun_light.rotation_degrees = Vector3(-52.0, 38.0, 0.0)
	sun_light.light_energy = 1.4
	sun_light.shadow_enabled = true
	sun_light.shadow_bias = 0.04
	sun_light.directional_shadow_max_distance = 135.0
	add_child(sun_light)

	fill_light = DirectionalLight3D.new()
	fill_light.rotation_degrees = Vector3(-40.0, -140.0, 0.0)
	fill_light.light_energy = 0.45
	fill_light.shadow_enabled = false
	add_child(fill_light)

func _build_ground_and_pitch() -> void:
	# Outfield plane / circle (radius 88m)
	outfield_mesh = MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 88.0
	disc.bottom_radius = 88.0
	disc.height = 0.2
	disc.radial_segments = 64
	outfield_mesh.mesh = disc
	outfield_mesh.position = Vector3(0.0, -0.1, 0.0)
	outfield_mat = ShaderMaterial.new()
	outfield_mat.shader = preload("res://src/scene/stadium/outfield_grass.gdshader")
	outfield_mesh.material_override = outfield_mat
	add_child(outfield_mesh)

	# 22-Yard Pitch Strip (3.05m x 22.56m)
	pitch_mesh = MeshInstance3D.new()
	var pplane := BoxMesh.new()
	pplane.size = Vector3(3.05, 0.03, 22.56)
	pitch_mesh.mesh = pplane
	pitch_mesh.position = Vector3(0.0, -0.01, 0.0)
	pitch_mat = ShaderMaterial.new()
	pitch_mat.shader = preload("res://src/scene/stadium/pitch_surface.gdshader")
	pitch_mesh.material_override = pitch_mat
	add_child(pitch_mesh)

func _build_boundary_and_sightscreens() -> void:
	# Boundary perimeter cushions every ~5.5 degrees around oval
	var segs := 64
	var rope_mat := StandardMaterial3D.new()
	rope_mat.albedo_color = Color(0.95, 0.96, 0.98)
	rope_mat.roughness = 0.55

	var board_a := StandardMaterial3D.new()
	board_a.albedo_color = Color(0.07, 0.20, 0.44)
	board_a.roughness = 0.5

	var board_b := StandardMaterial3D.new()
	board_b.albedo_color = Color(0.86, 0.48, 0.06)
	board_b.roughness = 0.5

	var cushion_mesh := BoxMesh.new()
	cushion_mesh.size = Vector3(3.8, 0.32, 0.42)

	for i in range(segs):
		var a := (float(i) / float(segs)) * TAU
		var x := cos(a) * boundary_rx
		var z := sin(a) * boundary_rz
		var c := MeshInstance3D.new()
		c.mesh = cushion_mesh
		c.position = Vector3(x, 0.16, z)
		c.look_at_from_position(Vector3(x, 0.16, z), Vector3(0, 0.16, 0), Vector3.UP)
		c.material_override = board_a if (i % 2 == 0) else board_b
		add_child(c)

	# Sightscreens behind both ends (beyond boundary)
	for z_sign in [-1.0, 1.0]:
		var ss := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(14.0, 5.2, 0.6)
		ss.mesh = sm
		ss.position = Vector3(0.0, 2.8, z_sign * (boundary_rz + 6.5))
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.11, 0.14, 0.18)
		mat.roughness = 0.7
		ss.material_override = mat
		add_child(ss)
		sightscreens.append(ss)

func _build_stumps() -> void:
	var wood_mat := StandardMaterial3D.new()
	wood_mat.albedo_color = Color(0.89, 0.76, 0.50)
	wood_mat.roughness = 0.42

	var bail_mat := StandardMaterial3D.new()
	bail_mat.albedo_color = Color(0.95, 0.82, 0.54)
	bail_mat.roughness = 0.38

	var stump_mesh := CylinderMesh.new()
	stump_mesh.top_radius = 0.019
	stump_mesh.bottom_radius = 0.019
	stump_mesh.height = 0.711
	stump_mesh.radial_segments = 12

	var bail_mesh := CylinderMesh.new()
	bail_mesh.top_radius = 0.011
	bail_mesh.bottom_radius = 0.011
	bail_mesh.height = 0.095
	bail_mesh.radial_segments = 8

	# Striker End Stumps (animated when bowled/run out!)
	striker_stumps_root = Node3D.new()
	striker_stumps_root.position = Vector3(0.0, 0.0, BallPhysicsEngine.STUMP_Z_STRIKER)
	add_child(striker_stumps_root)
	for x in BallPhysicsEngine.STUMP_X_POSITIONS:
		var s := MeshInstance3D.new()
		s.mesh = stump_mesh
		s.position = Vector3(x, 0.355, 0.0)
		s.material_override = wood_mat
		striker_stumps_root.add_child(s)
		striker_stump_nodes.append(s)
	for bx in [-0.0475, 0.0475]:
		var b := MeshInstance3D.new()
		b.mesh = bail_mesh
		b.position = Vector3(bx, 0.722, 0.0)
		b.rotation_degrees = Vector3(0.0, 0.0, 90.0)
		b.material_override = bail_mat
		striker_stumps_root.add_child(b)
		striker_bail_nodes.append(b)

	# Bowler End Stumps
	bowler_stumps_root = Node3D.new()
	bowler_stumps_root.position = Vector3(0.0, 0.0, BallPhysicsEngine.STUMP_Z_BOWLER)
	add_child(bowler_stumps_root)
	for x in BallPhysicsEngine.STUMP_X_POSITIONS:
		var s := MeshInstance3D.new()
		s.mesh = stump_mesh
		s.position = Vector3(x, 0.355, 0.0)
		s.material_override = wood_mat
		bowler_stumps_root.add_child(s)
	for bx in [-0.0475, 0.0475]:
		var b := MeshInstance3D.new()
		b.mesh = bail_mesh
		b.position = Vector3(bx, 0.722, 0.0)
		b.rotation_degrees = Vector3(0.0, 0.0, 90.0)
		b.material_override = bail_mat
		bowler_stumps_root.add_child(b)

func _build_stadium_bowl_and_floodlights() -> void:
	var concrete_mat := StandardMaterial3D.new()
	concrete_mat.albedo_color = Color(0.24, 0.27, 0.31)
	concrete_mat.roughness = 0.85

	var seat_mat := StandardMaterial3D.new()
	seat_mat.albedo_color = stand_color
	seat_mat.roughness = 0.65

	var roof_mat := StandardMaterial3D.new()
	roof_mat.albedo_color = Color(0.84, 0.86, 0.90)
	roof_mat.metallic = 0.25
	roof_mat.roughness = 0.45

	# Banked bowl segments around 88m perimeter
	var tiers := 28
	var seg_box := BoxMesh.new()
	seg_box.size = Vector3(20.5, 9.0, 12.0)
	var upper_box := BoxMesh.new()
	upper_box.size = Vector3(21.5, 8.0, 10.5)
	var roof_box := BoxMesh.new()
	roof_box.size = Vector3(22.0, 0.7, 13.5)

	for i in range(tiers):
		var ang := (float(i) / float(tiers)) * TAU
		var r1 := 83.0
		var p1 := Vector3(cos(ang) * r1, 3.8, sin(ang) * r1)
		var lower := MeshInstance3D.new()
		lower.mesh = seg_box
		lower.material_override = seat_mat
		lower.position = p1
		lower.look_at_from_position(p1, Vector3(0, 3.8, 0), Vector3.UP)
		lower.rotate_object_local(Vector3.RIGHT, deg_to_rad(-18.0))
		add_child(lower)

		var r2 := 93.0
		var p2 := Vector3(cos(ang) * r2, 11.5, sin(ang) * r2)
		var upper := MeshInstance3D.new()
		upper.mesh = upper_box
		upper.material_override = concrete_mat
		upper.position = p2
		upper.look_at_from_position(p2, Vector3(0, 11.5, 0), Vector3.UP)
		upper.rotate_object_local(Vector3.RIGHT, deg_to_rad(-22.0))
		add_child(upper)

		# Roof canopy sections (leave gap behind sightscreens for sky depth)
		if absf(cos(ang)) > 0.25:
			var r3 := 91.5
			var p3 := Vector3(cos(ang) * r3, 21.0, sin(ang) * r3)
			var roof := MeshInstance3D.new()
			roof.mesh = roof_box
			roof.material_override = roof_mat
			roof.position = p3
			roof.look_at_from_position(p3, Vector3(0, 19.0, 0), Vector3.UP)
			add_child(roof)

	# 4 Iconic Floodlight Towers
	var tower_mat := StandardMaterial3D.new()
	tower_mat.albedo_color = Color(0.75, 0.78, 0.82)
	tower_mat.metallic = 0.6
	tower_mat.roughness = 0.4

	var tower_mesh := CylinderMesh.new()
	tower_mesh.top_radius = 0.75
	tower_mesh.bottom_radius = 1.4
	tower_mesh.height = 42.0

	var head_mesh := BoxMesh.new()
	head_mesh.size = Vector3(11.0, 6.2, 1.0)

	var angles := [PI * 0.25, PI * 0.75, PI * 1.25, PI * 1.75]
	for ang in angles:
		var r := 98.0
		var tx := cos(ang) * r
		var tz := sin(ang) * r
		var pole := MeshInstance3D.new()
		pole.mesh = tower_mesh
		pole.material_override = tower_mat
		pole.position = Vector3(tx, 21.0, tz)
		add_child(pole)

		var head := MeshInstance3D.new()
		head.mesh = head_mesh
		var lmat := StandardMaterial3D.new()
		lmat.albedo_color = Color(0.95, 0.98, 1.0)
		lmat.emission_enabled = true
		lmat.emission = Color(0.92, 0.96, 1.0)
		lmat.emission_energy_multiplier = 0.2
		head.material_override = lmat
		head.position = Vector3(tx, 43.0, tz)
		head.look_at_from_position(head.position, Vector3(0.0, 0.0, 0.0), Vector3.UP)
		add_child(head)
		floodlight_panels.append(lmat)

		var sp := SpotLight3D.new()
		sp.position = Vector3(tx, 42.0, tz)
		sp.spot_range = 160.0
		sp.spot_angle = 45.0
		sp.light_energy = 8.0
		sp.light_color = Color(0.95, 0.98, 1.0)
		sp.look_at_from_position(sp.position, Vector3(0.0, 0.0, 0.0), Vector3.UP)
		sp.visible = false
		add_child(sp)
		floodlight_spots.append(sp)

func _build_crowd() -> void:
	var max_crowd := 1600
	crowd_multimesh = MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.instance_count = max_crowd

	var spec_mesh := CapsuleMesh.new()
	spec_mesh.radius = 0.28
	spec_mesh.height = 0.95
	spec_mesh.radial_segments = 6
	spec_mesh.rings = 2
	mm.mesh = spec_mesh

	var c_mat := StandardMaterial3D.new()
	c_mat.vertex_color_use_as_albedo = true
	c_mat.roughness = 0.8
	crowd_multimesh.material_override = c_mat

	var rng := RandomNumberGenerator.new()
	rng.seed = 40404
	var palette := [
		Color("#ef4444"), Color("#3b82f6"), Color("#facc15"),
		Color("#10b981"), Color("#f8fafc"), Color("#f97316"), Color("#ec4899")
	]
	crowd_base_transforms.clear()
	for i in range(max_crowd):
		var ang := rng.randf_range(0.0, TAU)
		var tier_t := rng.randf()
		var r := lerpf(77.5, 92.0, tier_t)
		var y := lerpf(2.2, 13.5, tier_t)
		var pos := Vector3(cos(ang) * r, y, sin(ang) * r)
		var basis := Basis.looking_at(Vector3(-pos.x, 0.0, -pos.z).normalized(), Vector3.UP)
		var xform := Transform3D(basis, pos)
		crowd_base_transforms.append(xform)
		mm.set_instance_transform(i, xform)
		mm.set_instance_color(i, palette[rng.randi() % palette.size()])

	crowd_multimesh.multimesh = mm
	add_child(crowd_multimesh)
