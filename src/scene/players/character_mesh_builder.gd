class_name CharacterMeshBuilder
extends RefCounted

static var _cache: Dictionary = {}

static func _make_loft(rings: Array, segs: int = 12, cap_bottom: bool = true, cap_top: bool = true) -> ArrayMesh:
	# rings: Array of Dictionaries {y: float, rx: float, rz: float, z_off: float, x_off: float}
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)

	var ring_verts: Array = []
	for r_idx in range(rings.size()):
		var r: Dictionary = rings[r_idx]
		var y := float(r["y"])
		var rx := float(r["rx"])
		var rz := float(r["rz"])
		var x_off := float(r.get("x_off", 0.0))
		var z_off := float(r.get("z_off", 0.0))
		var v_coord := float(r_idx) / float(maxi(1, rings.size() - 1))
		var row: Array[Dictionary] = []
		for i in range(segs + 1):
			var u_coord := float(i) / float(segs)
			var ang := u_coord * TAU
			var pos := Vector3(x_off + cos(ang) * rx, y, z_off + sin(ang) * rz)
			row.append({"pos": pos, "uv": Vector2(u_coord, v_coord)})
		ring_verts.append(row)

	for r_idx in range(rings.size() - 1):
		var r0: Array = ring_verts[r_idx]
		var r1: Array = ring_verts[r_idx + 1]
		for i in range(segs):
			var a: Dictionary = r0[i]
			var b: Dictionary = r0[i + 1]
			var c: Dictionary = r1[i]
			var d: Dictionary = r1[i + 1]
			st.set_uv(a["uv"]); st.add_vertex(a["pos"])
			st.set_uv(c["uv"]); st.add_vertex(c["pos"])
			st.set_uv(b["uv"]); st.add_vertex(b["pos"])

			st.set_uv(b["uv"]); st.add_vertex(b["pos"])
			st.set_uv(c["uv"]); st.add_vertex(c["pos"])
			st.set_uv(d["uv"]); st.add_vertex(d["pos"])

	if cap_bottom and rings.size() >= 2:
		var r0: Array = ring_verts[0]
		var center := Vector3(float(rings[0].get("x_off", 0.0)), float(rings[0]["y"]), float(rings[0].get("z_off", 0.0)))
		for i in range(segs):
			st.set_uv(Vector2(0.5, 0.0)); st.add_vertex(center)
			st.set_uv(r0[i]["uv"]); st.add_vertex(r0[i]["pos"])
			st.set_uv(r0[i + 1]["uv"]); st.add_vertex(r0[i + 1]["pos"])

	if cap_top and rings.size() >= 2:
		var last := rings.size() - 1
		var r1: Array = ring_verts[last]
		var center := Vector3(float(rings[last].get("x_off", 0.0)), float(rings[last]["y"]), float(rings[last].get("z_off", 0.0)))
		for i in range(segs):
			st.set_uv(Vector2(0.5, 1.0)); st.add_vertex(center)
			st.set_uv(r1[i + 1]["uv"]); st.add_vertex(r1[i + 1]["pos"])
			st.set_uv(r1[i]["uv"]); st.add_vertex(r1[i]["pos"])

	st.generate_normals()
	return st.commit()

static func get_torso_mesh() -> ArrayMesh:
	if _cache.has("torso"):
		return _cache["torso"]
	var rings := [
		{"y": -0.05, "rx": 0.146, "rz": 0.106, "z_off": 0.0},
		{"y": 0.12, "rx": 0.142, "rz": 0.104, "z_off": 0.0},
		{"y": 0.25, "rx": 0.168, "rz": 0.122, "z_off": -0.008},
		{"y": 0.39, "rx": 0.192, "rz": 0.124, "z_off": -0.010},
		{"y": 0.48, "rx": 0.180, "rz": 0.108, "z_off": -0.005},
		{"y": 0.52, "rx": 0.072, "rz": 0.070, "z_off": 0.0}
	]
	_cache["torso"] = _make_loft(rings, 14)
	return _cache["torso"]

static func get_pelvis_mesh() -> ArrayMesh:
	if _cache.has("pelvis"):
		return _cache["pelvis"]
	var rings := [
		{"y": -0.09, "rx": 0.146, "rz": 0.112, "z_off": 0.0},
		{"y": 0.00, "rx": 0.158, "rz": 0.118, "z_off": 0.0},
		{"y": 0.11, "rx": 0.148, "rz": 0.108, "z_off": 0.0}
	]
	_cache["pelvis"] = _make_loft(rings, 12)
	return _cache["pelvis"]

static func get_limb_mesh(key: String, r_top: float, r_mid: float, r_bot: float, length: float) -> ArrayMesh:
	if _cache.has(key):
		return _cache[key]
	var rings := [
		{"y": -length, "rx": r_bot, "rz": r_bot},
		{"y": -length * 0.65, "rx": r_mid * 0.92, "rz": r_mid * 0.95},
		{"y": -length * 0.32, "rx": r_mid, "rz": r_mid * 1.05},
		{"y": 0.0, "rx": r_top, "rz": r_top}
	]
	_cache[key] = _make_loft(rings, 10)
	return _cache[key]

static func get_head_mesh() -> ArrayMesh:
	if _cache.has("head"):
		return _cache["head"]
	var rings := [
		{"y": 0.00, "rx": 0.056, "rz": 0.058, "z_off": 0.012}, # neck base
		{"y": 0.05, "rx": 0.068, "rz": 0.075, "z_off": -0.015}, # chin/jaw
		{"y": 0.10, "rx": 0.086, "rz": 0.096, "z_off": -0.012}, # cheeks
		{"y": 0.15, "rx": 0.092, "rz": 0.105, "z_off": -0.005}, # brow
		{"y": 0.21, "rx": 0.084, "rz": 0.096, "z_off": 0.005}, # crown
		{"y": 0.25, "rx": 0.045, "rz": 0.052, "z_off": 0.008}  # top
	]
	_cache["head"] = _make_loft(rings, 14)
	return _cache["head"]

static func get_bat_blade_mesh() -> ArrayMesh:
	if _cache.has("bat_blade"):
		return _cache["bat_blade"]
	# Sculpted English willow blade: flat hitting face (-Z), curved back spine ridge (+Z)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sections := [
		{"y": 0.28, "hw": 0.024, "edge_z": 0.010, "spine_z": 0.022}, # splice shoulder
		{"y": 0.18, "hw": 0.054, "edge_z": 0.012, "spine_z": 0.038},
		{"y": -0.05, "hw": 0.055, "edge_z": 0.014, "spine_z": 0.046}, # sweet spot bulge
		{"y": -0.22, "hw": 0.054, "edge_z": 0.012, "spine_z": 0.034},
		{"y": -0.28, "hw": 0.046, "edge_z": 0.009, "spine_z": 0.020}  # curved toe
	]
	var face_z := -0.016
	var prev_ring: Array[Vector3] = []
	for s in sections:
		var y := float(s["y"])
		var hw := float(s["hw"])
		var ez := float(s["edge_z"])
		var sz := float(s["spine_z"])
		var ring: Array[Vector3] = [
			Vector3(-hw, y, face_z),
			Vector3(hw, y, face_z),
			Vector3(hw, y, ez),
			Vector3(0.0, y, sz),
			Vector3(-hw, y, ez),
			Vector3(-hw, y, face_z)
		]
		if not prev_ring.is_empty():
			for i in range(ring.size() - 1):
				var a := prev_ring[i]
				var b := prev_ring[i + 1]
				var c := ring[i]
				var d := ring[i + 1]
				st.add_vertex(a); st.add_vertex(b); st.add_vertex(c)
				st.add_vertex(b); st.add_vertex(d); st.add_vertex(c)
		prev_ring = ring
	# Toe cap & shoulder cap
	var toe: Dictionary = sections[sections.size() - 1]
	var ty := float(toe["y"])
	var thw := float(toe["hw"])
	st.add_vertex(Vector3(-thw, ty, face_z)); st.add_vertex(Vector3(0.0, ty, float(toe["spine_z"]))); st.add_vertex(Vector3(thw, ty, face_z))
	st.generate_normals()
	_cache["bat_blade"] = st.commit()
	return _cache["bat_blade"]

static func get_leg_pad_mesh() -> ArrayMesh:
	if _cache.has("leg_pad"):
		return _cache["leg_pad"]
	# Curved wraparound batting pad with raised knee roll
	var rings := [
		{"y": -0.43, "rx": 0.068, "rz": 0.066, "z_off": -0.022},
		{"y": -0.22, "rx": 0.078, "rz": 0.074, "z_off": -0.025},
		{"y": -0.04, "rx": 0.084, "rz": 0.082, "z_off": -0.032}, # knee roll
		{"y": 0.06, "rx": 0.076, "rz": 0.068, "z_off": -0.024}   # top hat
	]
	_cache["leg_pad"] = _make_loft(rings, 10)
	return _cache["leg_pad"]

static func get_shoe_mesh() -> ArrayMesh:
	if _cache.has("shoe"):
		return _cache["shoe"]
	var rings := [
		{"y": -0.04, "rx": 0.052, "rz": 0.125, "z_off": -0.042},
		{"y": 0.00, "rx": 0.048, "rz": 0.118, "z_off": -0.038},
		{"y": 0.045, "rx": 0.042, "rz": 0.075, "z_off": -0.010}
	]
	_cache["shoe"] = _make_loft(rings, 10)
	return _cache["shoe"]

static func build_jersey_texture(primary: Color, secondary: Color, jersey_num: int, is_whites: bool) -> ImageTexture:
	var key := "jtex_%s_%s_%d_%s" % [primary.to_html(false), secondary.to_html(false), jersey_num, str(is_whites)]
	if _cache.has(key):
		return _cache[key]
	var img := Image.create(128, 128, false, Image.FORMAT_RGB8)
	var base := Color(0.94, 0.94, 0.95) if is_whites else primary
	var trim := primary if is_whites else secondary
	img.fill(base)

	# Shoulder/chest athletic sash & collar trim
	for y in range(128):
		for x in range(128):
			# Subtle breathable fabric knit weave
			var weave := 0.96 if ((x + y) % 2 == 0) else 1.03
			var col := base * weave
			# Side trim panels
			if x < 14 or x > 113 or (x > 58 and x < 70):
				if y > 24 and y < 102 and (x < 12 or x > 115):
					col = trim
			# Chest accent band
			if y >= 78 and y <= 88:
				col = trim
			# Collar band
			if y >= 112:
				col = trim.darkened(0.1)
			img.set_pixel(x, y, col)

	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex
