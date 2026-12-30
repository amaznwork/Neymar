extends Control
## Controles táctiles de habilidades/regates (esquina inferior derecha).
## Emite `skill_pressed(skill_id)` para los 5 regates reales de Neymar + Chutar + Chilena,
## y `reset_ball_pressed()` para devolver el balón frente al jugador.

signal skill_pressed(skill_id: StringName)
signal reset_ball_pressed()

@export var block_group: StringName = &"camera_block"

const SKILL_BUTTONS := {
	&"neymar_skill_01": "Grid/BtnSombrero",
	&"neymar_skill_02": "Grid/BtnElastica",
	&"neymar_skill_03": "Grid/BtnStepover",
	&"neymar_skill_04": "Grid/BtnRegate",
	&"neymar_skill_05": "Grid/BtnHocusPocus",
	&"kick_soccerball": "Grid/BtnChutar",
	&"flying_bicycle_kick": "Grid/BtnChilena",
}

const KEY_SHORTCUTS := {
	KEY_1: &"neymar_skill_01",
	KEY_2: &"neymar_skill_02",
	KEY_3: &"neymar_skill_03",
	KEY_4: &"neymar_skill_04",
	KEY_5: &"neymar_skill_05",
	KEY_6: &"kick_soccerball",
	KEY_7: &"flying_bicycle_kick",
}

var _buttons: Dictionary = {} # StringName -> Button
var _active_skill: StringName = &""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_to_group(block_group)
	for skill_id in SKILL_BUTTONS:
		var btn := get_node_or_null(SKILL_BUTTONS[skill_id]) as Button
		if btn == null:
			continue
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_to_group(block_group)
		btn.pressed.connect(_on_skill_button_pressed.bind(skill_id))
		_buttons[skill_id] = btn
	var reset_btn := get_node_or_null("Grid/BtnResetBall") as Button
	if reset_btn:
		reset_btn.focus_mode = Control.FOCUS_NONE
		reset_btn.add_to_group(block_group)
		reset_btn.pressed.connect(func() -> void: reset_ball_pressed.emit())


func _on_skill_button_pressed(skill_id: StringName) -> void:
	skill_pressed.emit(skill_id)


func set_active_skill(skill_id: StringName) -> void:
	_active_skill = skill_id
	for id in _buttons:
		var btn: Button = _buttons[id]
		btn.modulate = Color(1.25, 1.15, 0.75, 1.0) if id == _active_skill else Color.WHITE


func _unhandled_key_input(event: InputEvent) -> void:
	var ke := event as InputEventKey
	if ke == null or not ke.pressed or ke.echo:
		return
	if KEY_SHORTCUTS.has(ke.keycode):
		skill_pressed.emit(KEY_SHORTCUTS[ke.keycode])
		get_viewport().set_input_as_handled()
	elif ke.keycode == KEY_R:
		reset_ball_pressed.emit()
		get_viewport().set_input_as_handled()
