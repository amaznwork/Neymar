extends Node3D
## Cámara orbital de seguimiento suave para inspeccionar al jugador en pantalla táctil.
##
## - 1 dedo arrastrando (fuera del HUD): orbitar (yaw / pitch).
## - 2 dedos: pellizcar = zoom, arrastrar en vertical = subir/bajar el foco (pies <-> cabello).
## - Escritorio: arrastrar con clic izquierdo (touch emulado), rueda = zoom, Shift+rueda = altura.
## - Botones de preset (Cuerpo / Camiseta / Cabello / Pies / Frente-Espalda).
## Los toques que empiezan sobre cualquier Control del grupo `block_group` se ignoran.

@export var target_path: NodePath
@export_group("Encuadre")
@export var focus_height := 1.05
@export var distance := 4.2
@export var min_distance := 0.45
@export var max_distance := 12.0
@export var min_focus_height := 0.05
@export var max_focus_height := 2.1
@export var yaw_deg := 22.0 ## leve ángulo para ver el balón frente al jugador
@export var pitch_deg := -14.0
@export var min_pitch_deg := -80.0
@export var max_pitch_deg := 25.0
@export var min_camera_height := 0.06
@export_group("Suavizado")
@export var follow_smoothing := 7.0
@export var orbit_smoothing := 14.0
@export_group("Sensibilidad")
@export var drag_sensitivity := 0.25 ## grados por píxel
@export var height_drag_sensitivity := 0.004 ## metros por píxel
@export var wheel_zoom_step := 0.1
@export_group("HUD")
@export var block_group: StringName = &"camera_block"
@export var build_preset_buttons := true

@onready var camera: Camera3D = $Camera3D

var _target: Node3D
var _focus := Vector3.ZERO
var _yaw := 0.0
var _pitch := 0.0
var _dist := 0.0
var _height := 0.0
var _goal_yaw := 0.0
var _goal_pitch := 0.0
var _goal_dist := 0.0
var _goal_height := 0.0
var _touches := {} # index -> Vector2 (solo toques que controlan la cámara)
var _front_view := false

const PRESETS := {
	"body": {"dist": 4.2, "height": 1.0, "pitch": -14.0},
	"shirt": {"dist": 1.35, "height": 1.3, "pitch": -6.0},
	"hair": {"dist": 0.9, "height": 1.68, "pitch": -18.0},
	"feet": {"dist": 1.25, "height": 0.15, "pitch": -24.0},
}


func _ready() -> void:
	top_level = true
	if camera == null:
		push_error("LabCamera: falta el nodo hijo Camera3D.")
		set_process(false)
		return
	camera.current = true
	_target = get_node_or_null(target_path) as Node3D
	if _target == null:
		push_warning("LabCamera: target_path no apunta a un Node3D; la cámara orbitará el origen.")
	_goal_yaw = deg_to_rad(yaw_deg)
	_goal_pitch = deg_to_rad(pitch_deg)
	_goal_dist = distance
	_goal_height = focus_height
	_yaw = _goal_yaw
	_pitch = _goal_pitch
	_dist = _goal_dist
	_height = _goal_height
	_focus = _target_point()
	if build_preset_buttons:
		_build_preset_ui()
	_update_camera_transform()


func _process(delta: float) -> void:
	var f := 1.0 - exp(-follow_smoothing * delta)
	var o := 1.0 - exp(-orbit_smoothing * delta)
	_height = lerpf(_height, _goal_height, o)
	_focus = _focus.lerp(_target_point(), f)
	_yaw = lerp_angle(_yaw, _goal_yaw, o)
	_pitch = lerpf(_pitch, _goal_pitch, o)
	_dist = lerpf(_dist, _goal_dist, o)
	_update_camera_transform()


func _target_point() -> Vector3:
	var base := _target.global_position if is_instance_valid(_target) else Vector3.ZERO
	return base + Vector3(0.0, _height, 0.0)


func _update_camera_transform() -> void:
	var offset := Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, _pitch) * Vector3(0.0, 0.0, _dist)
	var pos := _focus + offset
	pos.y = maxf(pos.y, min_camera_height)
	global_position = pos
	if not pos.is_equal_approx(_focus):
		look_at(_focus, Vector3.UP)


# --------------------------------------------------------------------------- input

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			if not _is_over_hud(t.position):
				_touches[t.index] = t.position
		else:
			_touches.erase(t.index)
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if not _touches.has(d.index):
			return
		if _touches.size() == 1:
			_goal_yaw -= deg_to_rad(d.relative.x * drag_sensitivity)
			_goal_pitch = clampf(_goal_pitch - deg_to_rad(d.relative.y * drag_sensitivity),
				deg_to_rad(min_pitch_deg), deg_to_rad(max_pitch_deg))
			_touches[d.index] = d.position
		elif _touches.size() >= 2:
			var keys := _touches.keys()
			var a: Vector2 = _touches[keys[0]]
			var b: Vector2 = _touches[keys[1]]
			var old_span := a.distance_to(b)
			var old_mid := (a + b) * 0.5
			_touches[d.index] = d.position
			a = _touches[keys[0]]
			b = _touches[keys[1]]
			var new_span := a.distance_to(b)
			var new_mid := (a + b) * 0.5
			if old_span > 1.0 and new_span > 1.0:
				_goal_dist = clampf(_goal_dist * old_span / new_span, min_distance, max_distance)
			_goal_height = clampf(_goal_height - (new_mid.y - old_mid.y) * height_drag_sensitivity,
				min_focus_height, max_focus_height)
	elif event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		var dir := 0.0
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			dir = -1.0
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			dir = 1.0
		if dir != 0.0:
			if mb.shift_pressed:
				_goal_height = clampf(_goal_height - dir * 0.08, min_focus_height, max_focus_height)
			else:
				_goal_dist = clampf(_goal_dist * (1.0 + dir * wheel_zoom_step), min_distance, max_distance)
	elif event is InputEventMagnifyGesture:
		var mg := event as InputEventMagnifyGesture
		if mg.factor > 0.0:
			_goal_dist = clampf(_goal_dist / mg.factor, min_distance, max_distance)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_touches.clear()


func _is_over_hud(pos: Vector2) -> bool:
	for n in get_tree().get_nodes_in_group(block_group):
		var c := n as Control
		if c and c.is_visible_in_tree() and c.get_global_rect().has_point(pos):
			return true
	return false


# --------------------------------------------------------------------------- presets

func apply_preset(preset: String) -> void:
	if not PRESETS.has(preset):
		push_warning("LabCamera: preset desconocido '%s'" % preset)
		return
	var p: Dictionary = PRESETS[preset]
	_goal_dist = clampf(p["dist"], min_distance, max_distance)
	_goal_height = clampf(p["height"], min_focus_height, max_focus_height)
	_goal_pitch = deg_to_rad(p["pitch"])
	_goal_yaw = _player_yaw() + (PI if _front_view else 0.0)


func toggle_front_back() -> void:
	_front_view = not _front_view
	_goal_yaw = _player_yaw() + (PI if _front_view else 0.0)


func _player_yaw() -> float:
	return _target.global_rotation.y if is_instance_valid(_target) else 0.0


func _build_preset_ui() -> void:
	var layer := CanvasLayer.new()
	layer.name = "CameraHUD"
	layer.layer = 10
	add_child(layer)
	var box := VBoxContainer.new()
	box.name = "Presets"
	box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	box.offset_left = -176.0
	box.offset_right = -16.0
	box.offset_top = 52.0
	box.add_theme_constant_override("separation", 6)
	box.add_to_group(block_group)
	layer.add_child(box)
	var entries := [
		["Cuerpo", "body"], ["Camiseta", "shirt"], ["Cabello", "hair"], ["Pies", "feet"],
	]
	for e in entries:
		var b := _make_button(e[0])
		b.pressed.connect(apply_preset.bind(e[1]))
		box.add_child(b)
	var fb := _make_button("Frente ⇄ Espalda")
	fb.pressed.connect(toggle_front_back)
	box.add_child(fb)


func _make_button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(160, 48)
	b.focus_mode = Control.FOCUS_NONE
	b.add_to_group(block_group)
	return b
