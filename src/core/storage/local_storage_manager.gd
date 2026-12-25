class_name LocalStorageManager
extends RefCounted

const SAVE_SCHEMA_VERSION := 1
const BASE_DIR := "user://saves"
const EXPORT_DIR := "user://exports"

static func _fnv1a_hex(text: String) -> String:
	var h: int = -3750763034362895579 # 14695981039346656037 signed 64-bit
	var bytes := text.to_utf8_buffer()
	for b in bytes:
		h = h ^ int(b)
		h = h * 1099511628211
	return "%016x" % h

static func ensure_dirs() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(BASE_DIR))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(EXPORT_DIR))

static func _save_path(key: String) -> String:
	return "%s/%s.json" % [BASE_DIR, key]

static func _backup_path(key: String) -> String:
	return "%s/%s.bak" % [BASE_DIR, key]

static func _tmp_path(key: String) -> String:
	return "%s/%s.tmp" % [BASE_DIR, key]

static func save_atomic(key: String, payload: Dictionary) -> Dictionary:
	ensure_dirs()
	var payload_json := JSON.stringify(payload, "", true)
	var envelope := {
		"schema_version": SAVE_SCHEMA_VERSION,
		"checksum": _fnv1a_hex(payload_json),
		"saved_unix": int(Time.get_unix_time_from_system()),
		"payload_json": payload_json
	}
	var full_json := JSON.stringify(envelope, "\t")
	var tmp := _tmp_path(key)
	var dst := _save_path(key)
	var bak := _backup_path(key)

	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return {"ok": false, "error": "Failed to open tmp save file: %s" % tmp}
	f.store_string(full_json)
	f.flush()
	f.close()

	if FileAccess.file_exists(dst):
		if FileAccess.file_exists(bak):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(bak))
		DirAccess.rename_absolute(ProjectSettings.globalize_path(dst), ProjectSettings.globalize_path(bak))

	var err := DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(dst))
	if err != OK:
		return {"ok": false, "error": "Failed atomic rename for %s (err=%d)" % [key, err]}
	return {"ok": true, "path": dst}

static func _try_read_envelope(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"valid": false, "reason": "missing"}
	var txt := FileAccess.get_file_as_string(path)
	if txt.strip_edges() == "":
		return {"valid": false, "reason": "empty"}
	var jp := JSON.new()
	if jp.parse(txt) != OK or not (jp.data is Dictionary):
		return {"valid": false, "reason": "corrupt_json"}
	var env: Dictionary = jp.data
	if not env.has("payload_json") or not (env["payload_json"] is String):
		return {"valid": false, "reason": "missing_payload"}
	var payload_json: String = env["payload_json"]
	var expected_sum := str(env.get("checksum", ""))
	var actual_sum := _fnv1a_hex(payload_json)
	if expected_sum == "" or expected_sum != actual_sum:
		return {"valid": false, "reason": "checksum_mismatch"}
	var inner_jp := JSON.new()
	if inner_jp.parse(payload_json) != OK or not (inner_jp.data is Dictionary):
		return {"valid": false, "reason": "corrupt_inner_json"}
	var ver := int(env.get("schema_version", 0))
	var payload: Dictionary = _migrate_payload(inner_jp.data, ver)
	return {"valid": true, "payload": payload, "schema_version": ver}

static func _migrate_payload(payload: Dictionary, from_version: int) -> Dictionary:
	var data := payload.duplicate(true)
	if from_version < 1:
		data["migrated_from"] = from_version
	return data

static func load_with_recovery(key: String, default_payload: Dictionary = {}) -> Dictionary:
	ensure_dirs()
	var primary := _try_read_envelope(_save_path(key))
	if primary["valid"]:
		var d: Dictionary = primary["payload"]
		for k in default_payload:
			if not d.has(k):
				d[k] = default_payload[k]
		return {"ok": true, "recovered": false, "used_default": false, "data": d}

	var backup := _try_read_envelope(_backup_path(key))
	if backup["valid"]:
		var b: Dictionary = backup["payload"]
		for k in default_payload:
			if not b.has(k):
				b[k] = default_payload[k]
		save_atomic(key, b)
		return {"ok": true, "recovered": true, "used_default": false, "data": b, "reason": primary["reason"]}

	return {"ok": true, "recovered": false, "used_default": true, "data": default_payload.duplicate(true)}

static func has_save(key: String) -> bool:
	return FileAccess.file_exists(_save_path(key)) or FileAccess.file_exists(_backup_path(key))

static func delete_save(key: String) -> void:
	for p in [_save_path(key), _backup_path(key), _tmp_path(key)]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))

static func export_bundle_json(filename: String, bundle: Dictionary) -> String:
	ensure_dirs()
	var safe_name := filename.replace("/", "_").replace("..", "_")
	if not safe_name.ends_with(".json"):
		safe_name += ".json"
	var out_path := "%s/%s" % [EXPORT_DIR, safe_name]
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	if f == null:
		return ""
	f.store_string(JSON.stringify(bundle, "\t"))
	f.flush()
	f.close()
	return ProjectSettings.globalize_path(out_path)

static func import_bundle_json(file_path: String) -> Dictionary:
	if not FileAccess.file_exists(file_path):
		return {"ok": false, "error": "File not found"}
	var txt := FileAccess.get_file_as_string(file_path)
	var parsed = JSON.parse_string(txt)
	if not (parsed is Dictionary):
		return {"ok": false, "error": "Invalid JSON file"}
	return {"ok": true, "data": parsed}

static func default_settings() -> Dictionary:
	return {
		"graphics_preset": 2, # 0=Low, 1=Medium, 2=High, 3=Ultra
		"target_fps": 60, # 30 or 60
		"dynamic_resolution": true,
		"shadows_enabled": true,
		"crowd_density": 0.85,
		"master_volume": 0.85,
		"music_volume": 0.55,
		"sfx_volume": 0.90,
		"crowd_volume": 0.72,
		"ambience_volume": 0.72,
		"commentary_volume": 0.85,
		"commentary_enabled": true,
		"control_mode": "HYBRID", # SWIPE, BUTTONS, HYBRID
		"control_preset": "ADVANCED", # CLASSIC, ADVANCED
		"left_handed_controls": false,
		"control_sensitivity": 1.0,
		"manual_fielding": false,
		"auto_save": true,
		"difficulty": 2, # Professional
		"camera_preset": "BAT_FRONT_FACING",
		"camera_mode": "BAT_FRONT_FACING",
		"cam_height": 0.0,
		"cam_dist": 0.0,
		"cam_zoom": 0.0
	}
