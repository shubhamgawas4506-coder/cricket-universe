class_name CricketJoystick
extends Control

signal direction_changed(dir: Vector2)
signal released(last_dir: Vector2)

var value: Vector2 = Vector2.ZERO
var aim_direction: Vector2 = Vector2(0.0, -1.0)
var sensitivity: float = 1.0
var is_dragging: bool = false
var active_touch_index: int = -1
var accent_color: Color = Color("#38bdf8")

func _init() -> void:
	custom_minimum_size = Vector2(158, 158)
	mouse_filter = Control.MOUSE_FILTER_STOP

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and active_touch_index == -1:
			active_touch_index = event.index
			is_dragging = true
			_update_knob(event.position)
			accept_event()
		elif not event.pressed and event.index == active_touch_index:
			_release_knob()
			accept_event()
	elif event is InputEventScreenDrag and event.index == active_touch_index:
		_update_knob(event.position)
		accept_event()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			is_dragging = true
			_update_knob(event.position)
			accept_event()
		elif is_dragging:
			_release_knob()
			accept_event()
	elif event is InputEventMouseMotion and is_dragging:
		_update_knob(event.position)
		accept_event()

func _update_knob(local_pos: Vector2) -> void:
	var center := size * 0.5
	var max_r := maxf(24.0, minf(size.x, size.y) * 0.36)
	var delta := (local_pos - center) * sensitivity
	if delta.length() > max_r:
		delta = delta.normalized() * max_r
	value = delta / max_r
	if value.length() > 0.14:
		aim_direction = value.normalized()
	direction_changed.emit(value)
	queue_redraw()

func _release_knob() -> void:
	var last := aim_direction
	is_dragging = false
	active_touch_index = -1
	value = Vector2.ZERO
	direction_changed.emit(Vector2.ZERO)
	released.emit(last)
	queue_redraw()

func _draw() -> void:
	var center := size * 0.5
	var outer_r := minf(size.x, size.y) * 0.46
	var inner_r := outer_r * 0.34

	# Glass radial base
	draw_circle(center, outer_r, Color(0.04, 0.08, 0.16, 0.56))
	draw_arc(center, outer_r, 0.0, TAU, 48, Color(accent_color.r, accent_color.g, accent_color.b, 0.55), 2.5, true)
	draw_arc(center, outer_r * 0.68, 0.0, TAU, 36, Color(1.0, 1.0, 1.0, 0.12), 1.0, true)

	# 8-way wagon-wheel compass ticks
	for i in range(8):
		var ang := float(i) * (TAU / 8.0)
		var dir_v := Vector2(cos(ang), sin(ang))
		draw_line(center + dir_v * (outer_r * 0.78), center + dir_v * (outer_r * 0.96), Color(1.0, 1.0, 1.0, 0.24), 1.5, true)

	# Active aim vector glow line
	if aim_direction.length_squared() > 0.05:
		var aim_tip := center + aim_direction * (outer_r * 0.88)
		draw_line(center, aim_tip, Color(0.96, 0.72, 0.14, 0.65), 3.0, true)

	# Thumb knob
	var knob_pos := center + value * (outer_r * 0.64)
	var k_col := Color(0.96, 0.72, 0.14, 0.92) if is_dragging else Color(0.88, 0.93, 1.0, 0.84)
	draw_circle(knob_pos, inner_r, k_col)
	draw_arc(knob_pos, inner_r, 0.0, TAU, 28, Color.WHITE, 2.0, true)

static func dir_shot_label(dir: Vector2) -> String:
	if dir.length_squared() < 0.02:
		return "STRAIGHT"
	var ang := rad_to_deg(atan2(dir.x, -dir.y))
	if absf(ang) <= 24.0:
		return "STRAIGHT DRIVE"
	if ang > 24.0 and ang <= 68.0:
		return "COVER DRIVE"
	if ang > 68.0 and ang <= 114.0:
		return "SQUARE CUT"
	if ang > 114.0:
		return "THIRD MAN / GLIDE"
	if ang < -24.0 and ang >= -68.0:
		return "ON DRIVE / FLICK"
	if ang < -68.0 and ang >= -114.0:
		return "PULL / MID-WICKET"
	return "FINE LEG / GLANCE"
