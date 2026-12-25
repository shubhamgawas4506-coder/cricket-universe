class_name CricketBall3D
extends Node3D

var ball_mesh: MeshInstance3D
var seam_mesh: MeshInstance3D
var ball_mat: StandardMaterial3D
var seam_mat: StandardMaterial3D
var trail_mesh_inst: MeshInstance3D
var trail_mesh: ImmediateMesh
var pitch_marker: MeshInstance3D
var hawk_eye_mesh_inst: MeshInstance3D
var hawk_eye_mesh: ImmediateMesh

var trail_points: Array[Vector3] = []
const MAX_TRAIL := 28

var _built: bool = false

func _ready() -> void:
	_ensure_initialized()

func _ensure_initialized() -> void:
	if _built:
		return
	_built = true
	_build_ball()
	_build_trail()
	_build_markers()

func set_ball_color(bcolor: int) -> void:
	_ensure_initialized()
	if ball_mat == null or seam_mat == null:
		return
	match bcolor:
		MatchFormat.BallColor.RED:
			ball_mat.albedo_color = Color(0.56, 0.07, 0.08)
			ball_mat.roughness = 0.28
			seam_mat.albedo_color = Color(0.92, 0.90, 0.84)
		MatchFormat.BallColor.PINK:
			ball_mat.albedo_color = Color(0.92, 0.25, 0.56)
			ball_mat.roughness = 0.26
			seam_mat.albedo_color = Color(0.14, 0.14, 0.16)
		_:
			ball_mat.albedo_color = Color(0.96, 0.96, 0.94)
			ball_mat.roughness = 0.30
			seam_mat.albedo_color = Color(0.22, 0.42, 0.20)

func update_from_sim(sim: BallPhysicsEngine.BallSimState, delta: float) -> void:
	position = sim.pos
	# Rotate ball realistically using velocity rolling + spin_omega
	var spin_axis := sim.spin_omega
	if spin_axis.length_squared() < 0.01 and sim.vel.length_squared() > 0.5:
		spin_axis = Vector3.UP.cross(sim.vel).normalized() * (sim.vel.length() / 0.036) * 0.45
	if spin_axis.length_squared() > 0.01:
		ball_mesh.rotate(spin_axis.normalized(), minf(spin_axis.length() * delta, 25.0 * delta))

	if sim.vel.length_squared() > 9.0:
		trail_points.append(sim.pos)
		if trail_points.size() > MAX_TRAIL:
			trail_points.pop_front()
		_rebuild_trail()

func clear_trail() -> void:
	trail_points.clear()
	if trail_mesh != null:
		trail_mesh.clear_surfaces()

func show_pitch_marker(pos_xz: Vector2, color: Color = Color(0.98, 0.82, 0.18, 0.85)) -> void:
	if pitch_marker != null:
		pitch_marker.visible = true
		pitch_marker.position = Vector3(pos_xz.x, 0.015, pos_xz.y)
		var mat := pitch_marker.material_override as StandardMaterial3D
		if mat != null:
			mat.albedo_color = color
			mat.emission = color

func hide_pitch_marker() -> void:
	if pitch_marker != null:
		pitch_marker.visible = false

func show_hawk_eye_path(points: PackedVector3Array, hitting: bool) -> void:
	if hawk_eye_mesh == null:
		return
	hawk_eye_mesh.clear_surfaces()
	if points.size() < 2:
		return
	hawk_eye_mesh_inst.visible = true
	var mat := hawk_eye_mesh_inst.material_override as StandardMaterial3D
	if mat != null:
		mat.albedo_color = Color(0.95, 0.18, 0.22) if hitting else Color(0.22, 0.82, 0.98)
		mat.emission = mat.albedo_color

	hawk_eye_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var half_w := 0.036
	for i in range(points.size()):
		var p := points[i]
		hawk_eye_mesh.surface_add_vertex(p + Vector3(-half_w, 0.0, 0.0))
		hawk_eye_mesh.surface_add_vertex(p + Vector3(half_w, 0.0, 0.0))
	hawk_eye_mesh.surface_end()

func hide_hawk_eye() -> void:
	if hawk_eye_mesh_inst != null:
		hawk_eye_mesh_inst.visible = false

func _build_ball() -> void:
	ball_mesh = MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 0.044 # Slightly boosted visual size for clear mobile phone visibility while physics uses 0.036m
	sp.height = 0.088
	sp.radial_segments = 16
	sp.rings = 10
	ball_mesh.mesh = sp
	ball_mat = StandardMaterial3D.new()
	ball_mat.albedo_color = Color(0.96, 0.96, 0.94)
	ball_mat.roughness = 0.28
	ball_mat.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	ball_mesh.material_override = ball_mat
	add_child(ball_mesh)

	seam_mesh = MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 0.039
	tor.outer_radius = 0.047
	tor.rings = 18
	tor.ring_segments = 6
	seam_mesh.mesh = tor
	seam_mat = StandardMaterial3D.new()
	seam_mat.albedo_color = Color(0.22, 0.42, 0.20)
	seam_mat.roughness = 0.65
	seam_mesh.material_override = seam_mat
	ball_mesh.add_child(seam_mesh)

func _build_trail() -> void:
	trail_mesh = ImmediateMesh.new()
	trail_mesh_inst = MeshInstance3D.new()
	trail_mesh_inst.mesh = trail_mesh
	trail_mesh_inst.top_level = true
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color(1.0, 0.85, 0.35, 0.55)
	trail_mesh_inst.material_override = mat
	add_child(trail_mesh_inst)

func _rebuild_trail() -> void:
	trail_mesh.clear_surfaces()
	if trail_points.size() < 2:
		return
	trail_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in range(trail_points.size()):
		var t := float(i) / float(trail_points.size() - 1)
		var w := lerpf(0.005, 0.032, t)
		var p := trail_points[i]
		trail_mesh.surface_add_vertex(p + Vector3(-w, 0.0, 0.0))
		trail_mesh.surface_add_vertex(p + Vector3(w, 0.0, 0.0))
	trail_mesh.surface_end()

func _build_markers() -> void:
	pitch_marker = MeshInstance3D.new()
	pitch_marker.top_level = true
	var ring := CylinderMesh.new()
	ring.top_radius = 0.22
	ring.bottom_radius = 0.22
	ring.height = 0.015
	pitch_marker.mesh = ring
	var pmat := StandardMaterial3D.new()
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pmat.albedo_color = Color(0.98, 0.82, 0.18, 0.85)
	pmat.emission_enabled = true
	pmat.emission = Color(0.98, 0.82, 0.18)
	pmat.emission_energy_multiplier = 1.6
	pitch_marker.material_override = pmat
	pitch_marker.visible = false
	add_child(pitch_marker)

	hawk_eye_mesh = ImmediateMesh.new()
	hawk_eye_mesh_inst = MeshInstance3D.new()
	hawk_eye_mesh_inst.top_level = true
	hawk_eye_mesh_inst.mesh = hawk_eye_mesh
	var hmat := StandardMaterial3D.new()
	hmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	hmat.emission_enabled = true
	hmat.emission_energy_multiplier = 1.8
	hawk_eye_mesh_inst.material_override = hmat
	hawk_eye_mesh_inst.visible = false
	add_child(hawk_eye_mesh_inst)
