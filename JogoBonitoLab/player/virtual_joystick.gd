extends Control
## Joystick virtual provisional (multitáctil, independiente del resto del HUD).
## `output` va de -1..1 en cada eje (y positivo = hacia abajo en pantalla, como Godot 2D).
## Los anillos internos marcan los umbrales caminar / trotar / correr.

signal changed(value: Vector2)

@export var base_radius := 110.0
@export var knob_radius := 44.0
@export_range(0.0, 0.5) var dead_zone := 0.08
## Umbrales visuales (deben coincidir con jog_threshold / run_threshold del jugador).
@export var zone_marks := PackedFloat32Array([0.5, 0.88])
@export var base_color := Color(1, 1, 1, 0.10)
@export var ring_color := Color(1, 1, 1, 0.35)
@export var knob_color := Color(1, 1, 1, 0.55)
@export var active_knob_color := Color(0.55, 0.85, 1.0, 0.85)
@export var block_group: StringName = &"camera_block"

var output := Vector2.ZERO
var _finger := -1
var _knob := Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_to_group(block_group)
	queue_redraw()


func is_active() -> bool:
	return _finger != -1


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed and _finger == -1 and is_visible_in_tree() and get_global_rect().has_point(t.position):
			_finger = t.index
			_update_from(t.position)
			get_viewport().set_input_as_handled()
		elif not t.pressed and t.index == _finger:
			_release()
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == _finger:
			_update_from(d.position)
			get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT \
			or what == NOTIFICATION_VISIBILITY_CHANGED:
		if _finger != -1:
			_release()


func _update_from(screen_pos: Vector2) -> void:
	var local := get_global_transform().affine_inverse() * screen_pos
	_knob = (local - size * 0.5).limit_length(base_radius)
	var v := _knob / base_radius
	if v.length() < dead_zone:
		v = Vector2.ZERO
	output = v
	changed.emit(output)
	queue_redraw()


func _release() -> void:
	_finger = -1
	_knob = Vector2.ZERO
	output = Vector2.ZERO
	changed.emit(output)
	queue_redraw()


func _draw() -> void:
	var c := size * 0.5
	draw_circle(c, base_radius, base_color)
	draw_arc(c, base_radius, 0.0, TAU, 64, ring_color, 2.0, true)
	for m in zone_marks:
		draw_arc(c, base_radius * m, 0.0, TAU, 48, Color(ring_color, ring_color.a * 0.5), 1.0, true)
	draw_circle(c + _knob, knob_radius, active_knob_color if is_active() else knob_color)
