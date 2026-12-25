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

var rain_multimesh: MultiMeshInstance3D
var rain_active: bool = false

var striker_stumps_root: Node3D
var bowler_stumps_root: Node3D
var striker_stump_nodes: Array[Node3D] = []
var striker_bail_nodes: Array[Node3D] = []
var stump_broken_anim: float = 0.0
var broken_stump_idx: int = -1
var sightscreens: Array[MeshInstance3D] = []
var floodlight_panels: Array[StandardMaterial3D] = []
var floodlight_spots: Array[SpotLight3D] = []
var stand_mat: StandardMaterial3D
var jumbotron_mats: Array[StandardMaterial3D] = []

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
	_build_stadium_architecture()
	_build_dugouts_and_scoreboards()
	_build_crowd()
	_build_rain_system()

func configure_match(stadium_data: Dictionary, pitch_type: String, time_of_day: String, ball_color: int, weather: String, p_pitch_wear: float, graphics_preset: int) -> void:
	_ensure_initialized()
	boundary_rx = float(stadium_data.get("boundary_x", 66.0))
	boundary_rz = float(stadium_data.get("boundary_z", 68.0))
	stand_color = Color.html(str(stadium_data.get("stand_color", "#1d4ed8")))
	if stand_mat != null:
		stand_mat.albedo_color = stand_color.darkened(0.18)

	if outfield_mat != null:
		outfield_mat.set_shader_parameter("boundary_rx", boundary_rx)
		outfield_mat.set_shader_parameter("boundary_rz", boundary_rz)
		outfield_mat.set_shader_parameter("wetness", 0.55 if weather == "LIGHT_RAIN" else (0.25 if time_of_day == "NIGHT" else 0.0))

	if pitch_mat != null:
		var base_col := Color(0.50, 0.43, 0.31)
		match pitch_type:
			"GREEN": base_col = Color(0.36, 0.44, 0.28)
			"DUSTY": base_col = Color(0.55, 0.46, 0.33)
			"HARD": base_col = Color(0.54, 0.47, 0.36)
			"DAMP": base_col = Color(0.38, 0.34, 0.25)
		pitch_mat.set_shader_parameter("pitch_base", base_col)
		pitch_mat.set_shader_parameter("pitch_wear", p_pitch_wear)

	var ss_col := Color(0.92, 0.93, 0.94) if ball_color == MatchFormat.BallColor.RED else Color(0.10, 0.13, 0.17)
	for ss in sightscreens:
		var sm := ss.material_override as StandardMaterial3D
		if sm != null:
			sm.albedo_color = ss_col

	apply_lighting_and_weather(time_of_day, weather)
	apply_graphics_preset(graphics_preset)

func apply_lighting_and_weather(time_of_day: String, weather: String) -> void:
	if world_env == null or sun_light == null:
		return
	var env := world_env.environment
	var sky_mat := env.sky.sky_material as ProceduralSkyMaterial
	var lights_on := (time_of_day == "EVENING" or time_of_day == "NIGHT")

	match time_of_day:
		"DAY":
			sun_light.rotation_degrees = Vector3(-48.0, 42.0, 0.0)
			sun_light.light_color = Color(1.0, 0.96, 0.89)
			sun_light.light_energy = 1.05 if weather == "CLEAR" else 0.78
			fill_light.light_energy = 0.38
			sky_mat.sky_top_color = Color(0.16, 0.44, 0.82) if weather == "CLEAR" else Color(0.36, 0.42, 0.50)
			sky_mat.sky_horizon_color = Color(0.62, 0.78, 0.92) if weather == "CLEAR" else Color(0.56, 0.60, 0.66)
			sky_mat.ground_horizon_color = Color(0.22, 0.30, 0.20)
			env.ambient_light_energy = 0.46
			env.fog_light_color = sky_mat.sky_horizon_color
		"EVENING":
			sun_light.rotation_degrees = Vector3(-16.0, 62.0, 0.0)
			sun_light.light_color = Color(1.0, 0.70, 0.44)
			sun_light.light_energy = 0.96
			fill_light.light_energy = 0.48
			sky_mat.sky_top_color = Color(0.14, 0.22, 0.46)
			sky_mat.sky_horizon_color = Color(0.88, 0.48, 0.26)
			sky_mat.ground_horizon_color = Color(0.20, 0.16, 0.14)
			env.ambient_light_energy = 0.42
			env.fog_light_color = Color(0.76, 0.48, 0.34)
		"NIGHT":
			sun_light.rotation_degrees = Vector3(-56.0, -35.0, 0.0)
			sun_light.light_color = Color(0.88, 0.94, 1.0)
			sun_light.light_energy = 0.98
			fill_light.light_energy = 0.55
			sky_mat.sky_top_color = Color(0.03, 0.05, 0.12)
			sky_mat.sky_horizon_color = Color(0.08, 0.13, 0.23)
			sky_mat.ground_horizon_color = Color(0.05, 0.07, 0.11)
			env.ambient_light_energy = 0.35
			env.fog_light_color = Color(0.07, 0.11, 0.19)

	env.fog_enabled = true
	env.fog_density = 0.0036 if weather in ["OVERCAST", "LIGHT_RAIN"] else 0.0014
	env.fog_sky_affect = 0.20

	rain_active = (weather == "LIGHT_RAIN")
	if rain_multimesh != null:
		rain_multimesh.visible = rain_active

	for mat in floodlight_panels:
		mat.emission_energy_multiplier = 4.2 if lights_on else 0.15
	for sp in floodlight_spots:
		sp.visible = lights_on

func apply_graphics_preset(preset: int) -> void:
	if sun_light != null:
		sun_light.shadow_enabled = preset >= 1
	var crowd_table: Array[int] = [500, 1200, 2100, 3000]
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

	if rain_active and rain_multimesh != null:
		_animate_rain(delta)

func _animate_crowd(phase: float) -> void:
	if crowd_multimesh == null or crowd_multimesh.multimesh == null:
		return
	var mm := crowd_multimesh.multimesh
	var cnt := mm.visible_instance_count
	for i in range(cnt):
		var t: Transform3D = crowd_base_transforms[i]
		t.origin.y += absf(sin(phase + float(i) * 0.37)) * 0.34
		mm.set_instance_transform(i, t)

func _build_environment() -> void:
	world_env = WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.46
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.35
	world_env.environment = env
	add_child(world_env)

	sun_light = DirectionalLight3D.new()
	sun_light.rotation_degrees = Vector3(-48.0, 42.0, 0.0)
	sun_light.light_energy = 1.05
	sun_light.shadow_enabled = true
	sun_light.shadow_bias = 0.04
	sun_light.directional_shadow_max_distance = 125.0
	add_child(sun_light)

	fill_light = DirectionalLight3D.new()
	fill_light.rotation_degrees = Vector3(-38.0, -140.0, 0.0)
	fill_light.light_energy = 0.38
	fill_light.shadow_enabled = false
	add_child(fill_light)

func _build_ground_and_pitch() -> void:
	outfield_mesh = MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 84.0
	disc.bottom_radius = 84.0
	disc.height = 0.2
	disc.radial_segments = 64
	outfield_mesh.mesh = disc
	outfield_mesh.position = Vector3(0.0, -0.1, 0.0)
	outfield_mat = ShaderMaterial.new()
	outfield_mat.shader = preload("res://src/scene/stadium/outfield_grass.gdshader")
	outfield_mesh.material_override = outfield_mat
	add_child(outfield_mesh)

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
	# Continuous 3D Boundary Rope Ribbon
	var rope_st := SurfaceTool.new()
	rope_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 72
	var r_rad := 0.075
	for i in range(segs):
		var a0 := (float(i) / float(segs)) * TAU
		var a1 := (float(i + 1) / float(segs)) * TAU
		var p0 := Vector3(cos(a0) * boundary_rx, r_rad, sin(a0) * boundary_rz)
		var p1 := Vector3(cos(a1) * boundary_rx, r_rad, sin(a1) * boundary_rz)
		var n0 := Vector3(cos(a0), 0.0, sin(a0)).normalized()
		var n1 := Vector3(cos(a1), 0.0, sin(a1)).normalized()
		var q0a := p0 - n0 * r_rad
		var q0b := p0 + n0 * r_rad + Vector3(0, r_rad * 0.8, 0)
		var q1a := p1 - n1 * r_rad
		var q1b := p1 + n1 * r_rad + Vector3(0, r_rad * 0.8, 0)
		rope_st.add_vertex(q0a); rope_st.add_vertex(q1a); rope_st.add_vertex(q0b)
		rope_st.add_vertex(q0b); rope_st.add_vertex(q1a); rope_st.add_vertex(q1b)
	rope_st.generate_normals()
	var rope_mesh := MeshInstance3D.new()
	rope_mesh.mesh = rope_st.commit()
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.95, 0.96, 0.98)
	rmat.roughness = 0.45
	rope_mesh.material_override = rmat
	add_child(rope_mesh)

	# Sleek LED Perimeter Advertising Boards outside the rope
	var board_a := StandardMaterial3D.new()
	board_a.albedo_color = Color(0.07, 0.20, 0.46)
	board_a.emission_enabled = true
	board_a.emission = Color(0.08, 0.26, 0.58)
	board_a.emission_energy_multiplier = 0.45

	var board_b := StandardMaterial3D.new()
	board_b.albedo_color = Color(0.84, 0.48, 0.06)
	board_b.emission_enabled = true
	board_b.emission = Color(0.90, 0.54, 0.08)
	board_b.emission_energy_multiplier = 0.45

	var cushion_mesh := BoxMesh.new()
	cushion_mesh.size = Vector3(4.8, 0.72, 0.36)
	for i in range(56):
		var a := (float(i) / 56.0) * TAU
		var x := cos(a) * (boundary_rx + 2.4)
		var z := sin(a) * (boundary_rz + 2.4)
		var c := MeshInstance3D.new()
		c.mesh = cushion_mesh
		c.look_at_from_position(Vector3(x, 0.36, z), Vector3(0, 0.36, 0), Vector3.UP)
		c.material_override = board_a if (i % 2 == 0) else board_b
		add_child(c)

	# Sightscreens behind both ends
	for z_sign in [-1.0, 1.0]:
		var ss := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(15.0, 5.4, 0.55)
		ss.mesh = sm
		ss.position = Vector3(0.0, 2.7, z_sign * (boundary_rz + 5.0))
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.10, 0.13, 0.17)
		mat.roughness = 0.72
		ss.material_override = mat
		add_child(ss)
		sightscreens.append(ss)

func _build_stumps() -> void:
	var wood_mat := StandardMaterial3D.new()
	wood_mat.albedo_color = Color(0.88, 0.74, 0.46)
	wood_mat.roughness = 0.42

	var bail_mat := StandardMaterial3D.new()
	bail_mat.albedo_color = Color(0.95, 0.80, 0.50)
	bail_mat.roughness = 0.38

	var stump_mesh := CylinderMesh.new()
	stump_mesh.top_radius = 0.019
	stump_mesh.bottom_radius = 0.019
	stump_mesh.height = 0.711
	stump_mesh.radial_segments = 10

	var bail_mesh := CylinderMesh.new()
	bail_mesh.top_radius = 0.011
	bail_mesh.bottom_radius = 0.011
	bail_mesh.height = 0.095
	bail_mesh.radial_segments = 8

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

func _build_stadium_architecture() -> void:
	# Unified batched open-bowl stepped seating tiers + continuous perimeter roof canopy
	stand_mat = StandardMaterial3D.new()
	stand_mat.albedo_color = Color(0.18, 0.22, 0.30).lerp(stand_color, 0.28)
	stand_mat.roughness = 0.85

	var concrete_mat := StandardMaterial3D.new()
	concrete_mat.albedo_color = Color(0.20, 0.23, 0.28)
	concrete_mat.roughness = 0.88

	var roof_mat := StandardMaterial3D.new()
	roof_mat.albedo_color = Color(0.84, 0.87, 0.92)
	roof_mat.metallic = 0.25
	roof_mat.roughness = 0.42

	var bowl_st := SurfaceTool.new()
	bowl_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var roof_st := SurfaceTool.new()
	roof_st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var segs := 48
	# Stepped 5-tier open-air seating bowl with flat concrete risers + treads
	var tier_profile := [
		{"r": 73.5, "y": 0.4},
		{"r": 74.0, "y": 2.1},
		{"r": 76.5, "y": 2.4},
		{"r": 77.2, "y": 4.8},
		{"r": 80.5, "y": 5.3},
		{"r": 81.4, "y": 8.4},
		{"r": 85.8, "y": 9.1},
		{"r": 87.0, "y": 13.0},
		{"r": 92.2, "y": 14.2},
		{"r": 94.5, "y": 15.2}
	]
	for i in range(segs):
		var a0 := (float(i) / float(segs)) * TAU
		var a1 := (float(i + 1) / float(segs)) * TAU
		for k in range(tier_profile.size() - 1):
			var r0 := float(tier_profile[k]["r"])
			var y0 := float(tier_profile[k]["y"])
			var r1 := float(tier_profile[k + 1]["r"])
			var y1 := float(tier_profile[k + 1]["y"])
			var v00 := Vector3(cos(a0) * r0, y0, sin(a0) * r0)
			var v01 := Vector3(cos(a1) * r0, y0, sin(a1) * r0)
			var v10 := Vector3(cos(a0) * r1, y1, sin(a0) * r1)
			var v11 := Vector3(cos(a1) * r1, y1, sin(a1) * r1)
			bowl_st.add_vertex(v00); bowl_st.add_vertex(v10); bowl_st.add_vertex(v01)
			bowl_st.add_vertex(v01); bowl_st.add_vertex(v10); bowl_st.add_vertex(v11)

		# Continuous cantilevered roof ring (connected cleanly all 360 degrees!)
		var rr0 := 81.0
		var rr1 := 96.5
		var ry0 := 21.8
		var ry1 := 19.6
		var c00 := Vector3(cos(a0) * rr0, ry0, sin(a0) * rr0)
		var c01 := Vector3(cos(a1) * rr0, ry0, sin(a1) * rr0)
		var c10 := Vector3(cos(a0) * rr1, ry1, sin(a0) * rr1)
		var c11 := Vector3(cos(a1) * rr1, ry1, sin(a1) * rr1)
		roof_st.add_vertex(c00); roof_st.add_vertex(c01); roof_st.add_vertex(c10)
		roof_st.add_vertex(c01); roof_st.add_vertex(c11); roof_st.add_vertex(c10)

	bowl_st.generate_normals()
	var bowl_m := MeshInstance3D.new()
	bowl_m.mesh = bowl_st.commit()
	bowl_m.material_override = stand_mat
	add_child(bowl_m)

	roof_st.generate_normals()
	var roof_m := MeshInstance3D.new()
	roof_m.mesh = roof_st.commit()
	roof_m.material_override = roof_mat
	add_child(roof_m)

	# Structural roof columns every 15 degrees
	var col_mesh := CylinderMesh.new()
	col_mesh.top_radius = 0.35
	col_mesh.bottom_radius = 0.42
	col_mesh.height = 6.5
	for i in range(24):
		var a := (float(i) / 24.0) * TAU
		var cm := MeshInstance3D.new()
		cm.mesh = col_mesh
		cm.position = Vector3(cos(a) * 93.8, 17.5, sin(a) * 93.8)
		cm.material_override = concrete_mat
		add_child(cm)

	# 4 Tall Stadium Floodlight Towers
	var tower_mat := StandardMaterial3D.new()
	tower_mat.albedo_color = Color(0.75, 0.78, 0.82)
	tower_mat.metallic = 0.55
	tower_mat.roughness = 0.42

	var tower_mesh := CylinderMesh.new()
	tower_mesh.top_radius = 0.7
	tower_mesh.bottom_radius = 1.35
	tower_mesh.height = 44.0

	var head_mesh := BoxMesh.new()
	head_mesh.size = Vector3(11.5, 6.4, 1.0)

	for ang in [PI * 0.25, PI * 0.75, PI * 1.25, PI * 1.75]:
		var r := 98.5
		var tx := cos(ang) * r
		var tz := sin(ang) * r
		var pole := MeshInstance3D.new()
		pole.mesh = tower_mesh
		pole.material_override = tower_mat
		pole.position = Vector3(tx, 22.0, tz)
		add_child(pole)

		var head := MeshInstance3D.new()
		head.mesh = head_mesh
		var lmat := StandardMaterial3D.new()
		lmat.albedo_color = Color(0.95, 0.98, 1.0)
		lmat.emission_enabled = true
		lmat.emission = Color(0.92, 0.96, 1.0)
		lmat.emission_energy_multiplier = 0.15
		head.material_override = lmat
		head.look_at_from_position(Vector3(tx, 44.0, tz), Vector3(0.0, 0.0, 0.0), Vector3.UP)
		add_child(head)
		floodlight_panels.append(lmat)

		var sp := SpotLight3D.new()
		sp.spot_range = 165.0
		sp.spot_angle = 48.0
		sp.light_energy = 7.0
		sp.light_color = Color(0.95, 0.98, 1.0)
		sp.look_at_from_position(Vector3(tx, 43.0, tz), Vector3(0.0, 0.0, 0.0), Vector3.UP)
		sp.visible = false
		add_child(sp)
		floodlight_spots.append(sp)

func _build_dugouts_and_scoreboards() -> void:
	# Members Pavilion + Dressing Room Entrance behind southern pavilion wing
	var pav_mat := StandardMaterial3D.new()
	pav_mat.albedo_color = Color(0.24, 0.28, 0.36)
	pav_mat.roughness = 0.65

	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.10, 0.22, 0.38)
	glass_mat.metallic = 0.7
	glass_mat.roughness = 0.14

	var pavilion := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(30.0, 9.5, 8.0)
	pavilion.mesh = pm
	pavilion.position = Vector3(0.0, 4.75, 76.5)
	pavilion.material_override = pav_mat
	add_child(pavilion)

	var glass_front := MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(26.0, 5.2, 0.45)
	glass_front.mesh = gm
	glass_front.position = Vector3(0.0, 5.8, 72.3)
	glass_front.material_override = glass_mat
	add_child(glass_front)

	# 2 Player Dugouts near square-leg/point apron
	for side_x in [-72.0, 72.0]:
		var dug := MeshInstance3D.new()
		var dm := BoxMesh.new()
		dm.size = Vector3(2.8, 2.2, 10.0)
		dug.mesh = dm
		dug.position = Vector3(side_x, 1.1, 14.0)
		dug.material_override = glass_mat
		add_child(dug)

	# 2 Giant Electronic Stadium Jumbotron Scoreboards
	for sx in [-48.0, 48.0]:
		var jframe := MeshInstance3D.new()
		var jm := BoxMesh.new()
		jm.size = Vector3(14.0, 7.2, 1.0)
		jframe.mesh = jm
		jframe.look_at_from_position(Vector3(sx, 19.5, -72.0), Vector3(0.0, 6.0, 0.0), Vector3.UP)
		var jmat := StandardMaterial3D.new()
		jmat.albedo_color = Color(0.05, 0.10, 0.18)
		jmat.emission_enabled = true
		jmat.emission = Color(0.10, 0.35, 0.65)
		jmat.emission_energy_multiplier = 1.4
		jframe.material_override = jmat
		add_child(jframe)
		jumbotron_mats.append(jmat)

func _build_crowd() -> void:
	var max_crowd := 3000
	crowd_multimesh = MultiMeshInstance3D.new()
	crowd_multimesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.instance_count = max_crowd

	# Compact seated spectator silhouettes filling tiered concrete stands smoothly
	var spec_mesh := BoxMesh.new()
	spec_mesh.size = Vector3(0.68, 0.72, 0.36)
	mm.mesh = spec_mesh

	var c_mat := StandardMaterial3D.new()
	c_mat.vertex_color_use_as_albedo = true
	c_mat.roughness = 0.84
	crowd_multimesh.material_override = c_mat

	var rng := RandomNumberGenerator.new()
	rng.seed = 40404
	var palette := [
		Color("#e11d48"), Color("#2563eb"), Color("#eab308"),
		Color("#10b981"), Color("#e2e8f0"), Color("#f97316"), Color("#1e293b")
	]
	var tier_rings := [
		{"r": 75.3, "y": 2.62},
		{"r": 78.8, "y": 5.38},
		{"r": 83.6, "y": 9.05},
		{"r": 89.6, "y": 13.85},
		{"r": 93.3, "y": 15.05}
	]
	crowd_base_transforms.clear()
	for i in range(max_crowd):
		var ang := (float(i) / float(max_crowd)) * TAU * 5.0 + rng.randf_range(-0.02, 0.02)
		var ring: Dictionary = tier_rings[i % tier_rings.size()]
		var r := float(ring["r"]) + rng.randf_range(-0.45, 0.45)
		var y := float(ring["y"])
		var pos := Vector3(cos(ang) * r, y, sin(ang) * r)
		var basis := Basis.looking_at(Vector3(-pos.x, 0.0, -pos.z).normalized(), Vector3.UP)
		var xform := Transform3D(basis, pos)
		crowd_base_transforms.append(xform)
		mm.set_instance_transform(i, xform)
		mm.set_instance_color(i, palette[rng.randi() % palette.size()])

	crowd_multimesh.multimesh = mm
	add_child(crowd_multimesh)

func _build_rain_system() -> void:
	rain_multimesh = MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = 260
	var drop := BoxMesh.new()
	drop.size = Vector3(0.025, 0.85, 0.025)
	mm.mesh = drop
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.75, 0.86, 0.98, 0.45)
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rain_multimesh.material_override = rmat

	var rng := RandomNumberGenerator.new()
	rng.seed = 7711
	for i in range(260):
		var pos := Vector3(rng.randf_range(-30.0, 30.0), rng.randf_range(0.5, 22.0), rng.randf_range(-30.0, 30.0))
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, pos))
	rain_multimesh.multimesh = mm
	rain_multimesh.visible = false
	add_child(rain_multimesh)

func _animate_rain(delta: float) -> void:
	var mm := rain_multimesh.multimesh
	for i in range(mm.instance_count):
		var t := mm.get_instance_transform(i)
		t.origin.y -= 26.0 * delta
		if t.origin.y < 0.0:
			t.origin.y = 22.0
		mm.set_instance_transform(i, t)
