extends CharacterBody3D
## Jugador de laboratorio JogoBonitoLab.
##
## - Instancia el modelo `model_path` (por defecto res://player/assets/player.glb) dentro de ModelRoot.
## - En _ready() inspecciona el modelo y vuelca a consola + Label debug:
##     a) animaciones del AnimationPlayer, b) huesos de cada Skeleton3D (marcando posibles
##     huesos de cabello / ropa), c) meshes y materiales por superficie.
## - Locomoción provisional con joystick virtual: caminar / trotar / correr según la
##   inclinación, usando las animaciones detectadas automáticamente (o forzadas por export).
## Teclado (solo escritorio): WASD/flechas = trotar, +Shift = correr, +Ctrl = caminar.

const MODEL_PATH_DEFAULT := "res://player/assets/player.glb"

## Palabras clave (minúsculas) para autodetectar animaciones. El orden importa.
const ANIM_KEYWORDS := {
	"idle": ["idle", "stand", "breath", "rest"],
	"walk": ["walk", "camin", "andar"],
	"jog": ["jog", "trot", "slow_run", "slowrun", "light_run", "run_slow"],
	"run": ["sprint", "run", "corr", "fast"],
}
## Palabras a evitar al autodetectar (salvo que no haya otra opción).
const ANIM_AVOID := {
	"idle": ["fallen", "fall", "dead", "down", "lay", "lie", "sit", "knock"],
	"walk": ["backward", "back", "reverse"],
	"jog": ["backward", "back", "reverse"],
	"run": ["backward", "back", "reverse"],
}
const HAIR_KEYWORDS := ["hair", "pelo", "cabello", "ponytail", "braid", "trenza", "dread", "bang", "fleco", "pony"]
const CLOTH_KEYWORDS := ["cloth", "shirt", "camis", "jersey", "sleeve", "manga", "short", "skirt", "cape",
	"coat", "jacket", "collar", "cuello", "sock", "media", "tie", "spring", "jiggle", "phys", "dyn", "sim"]

@export_file("*.glb", "*.gltf", "*.tscn", "*.scn") var model_path: String = MODEL_PATH_DEFAULT
## Rotación extra del modelo (los .glb glTF/Mixamo suelen mirar hacia +Z; 180° lo alinea con -Z de Godot).
@export var model_yaw_offset_deg := 180.0

@export_group("Velocidades (m/s)")
@export var walk_speed := 1.7
@export var jog_speed := 4.2
@export var run_speed := 7.4
@export var acceleration := 14.0
@export var deceleration := 18.0
@export var turn_speed := 10.0

@export_group("Umbrales joystick")
@export_range(0.0, 1.0) var move_threshold := 0.05
@export_range(0.0, 1.0) var jog_threshold := 0.5
@export_range(0.0, 1.0) var run_threshold := 0.88

@export_group("Animaciones (vacío = autodetectar)")
@export var anim_idle := ""
@export var anim_walk := ""
@export var anim_jog := ""
@export var anim_run := ""
@export var anim_blend_time := 0.2
@export var force_loop_locomotion := true

const NEYMAR_LIB_NAME := &"neymar"
const NEYMAR_SKILL_PATHS := {
	&"neymar_skill_01": "res://player/assets/anims/neymar_skill_01.fbx",
	&"neymar_skill_02": "res://player/assets/anims/neymar_skill_02.fbx",
	&"neymar_skill_03": "res://player/assets/anims/neymar_skill_03.fbx",
	&"neymar_skill_04": "res://player/assets/anims/neymar_skill_04.fbx",
	&"neymar_skill_05": "res://player/assets/anims/neymar_skill_05.fbx",
}

## Configuración de habilidades sincronizada con la cinemática real de los pies:
## - anchor: seguimiento suave de BallAnchor durante el amague/preparación
## - chilena_autopase: autopase vertical suave cuando el balón está en el suelo
## - impulses: impulsos sincronizados sobre el balón (usando la dirección de avance original)
const SKILL_CONFIG := {
	&"neymar_skill_01": {
		"anim": "neymar/neymar_skill_01",
		"label": "Sombrero",
		"move_factor": 0.25,
		"anchor": {"start": 0.0, "end": 1.88, "foot": "mid", "lat_scale": 0.35, "fwd_offset": 0.42, "stiffness": 11.5},
		"impulses": [
			{"time": 1.90, "forward": 3.8, "right": 0.12, "up": 6.6, "spin": Vector3(-11.0, 0.0, 0.0), "use_skill_forward": true, "ignore_collision_sec": 0.55},
		],
	},
	&"neymar_skill_02": {
		"anim": "neymar/neymar_skill_02",
		"label": "Elástica",
		"move_factor": 0.35,
		"anchor": {"start": 0.0, "end": 2.45, "foot": "right", "lat_scale": 0.85, "fwd_offset": 0.58, "stiffness": 12.5},
		"impulses": [
			{"time": 2.50, "forward": 4.6, "right": -0.9, "up": 0.25, "spin": Vector3(-4.0, 6.0, 3.0), "use_skill_forward": true, "ignore_collision_sec": 0.30},
		],
	},
	&"neymar_skill_03": {
		"anim": "neymar/neymar_skill_03",
		"label": "Stepover",
		"move_factor": 0.35,
		"anchor": {"start": 0.0, "end": 2.35, "foot": "mid", "lat_scale": 0.65, "fwd_offset": 0.60, "stiffness": 11.5},
		"impulses": [
			{"time": 2.40, "forward": 4.8, "right": 1.1, "up": 0.25, "spin": Vector3(-4.0, -4.0, -2.0), "use_skill_forward": true, "ignore_collision_sec": 0.30},
		],
	},
	&"neymar_skill_04": {
		"anim": "neymar/neymar_skill_04",
		"label": "Regate",
		"move_factor": 0.40,
		"anchor": {"start": 0.0, "end": 2.35, "foot": "right", "lat_scale": 0.80, "fwd_offset": 0.58, "stiffness": 12.5},
		"impulses": [
			{"time": 2.40, "forward": 4.5, "right": 0.7, "up": 0.25, "spin": Vector3(-4.0, -3.0, 0.0), "use_skill_forward": true, "ignore_collision_sec": 0.30},
		],
	},
	&"neymar_skill_05": {
		"anim": "neymar/neymar_skill_05",
		"label": "Hocus Pocus",
		"move_factor": 0.35,
		"anchor": {"start": 0.0, "end": 1.60, "foot": "right", "lat_scale": 0.85, "fwd_offset": 0.52, "stiffness": 12.5},
		"impulses": [
			{"time": 1.66, "forward": 4.6, "right": -1.4, "up": 2.4, "spin": Vector3(-6.0, 7.0, 3.0), "use_skill_forward": true, "ignore_collision_sec": 0.35},
		],
	},
	&"kick_soccerball": {
		"anim": "kick_soccerball",
		"label": "Chutar",
		"move_factor": 0.0,
		"impulses": [
			{"time": 0.28, "forward": 11.5, "right": 0.0, "up": 3.2, "spin": Vector3(-8.0, 0.0, 0.0), "use_skill_forward": true, "ignore_collision_sec": 0.30},
		],
	},
	&"flying_bicycle_kick": {
		"anim": "flying_bicycle_kick",
		"label": "Chilena",
		"move_factor": 0.0,
		"chilena_autopase": true,
		"chilena_strike_time": 0.36,
		"impulses": [
			{"time": 0.36, "forward": 10.5, "right": 0.0, "up": 4.2, "spin": Vector3(-12.0, 0.0, 0.0), "use_skill_forward": true, "ignore_collision_sec": 0.35},
		],
	},
}

@export_group("Integración portátil")
## Ruta opcional al balón (RigidBody3D). Si se deja vacío busca grupo "ball" o nodo hermano "Ball".
@export var ball_path: NodePath
## Ruta opcional a la Camera3D activa. Si se deja vacío usa la cámara del Viewport.
@export var camera_path: NodePath
## Muestra u oculta el HUD táctil integrado (Joystick, TouchControls y panel Debug).
## Pon false al integrar res://player/ en un proyecto con su propio HUD.
@export var enable_builtin_touch_ui: bool = true:
	set(value):
		enable_builtin_touch_ui = value
		if is_node_ready():
			_apply_builtin_ui_visibility()

@export_group("Balón")
## Multiplicador de la velocidad que el jugador transmite al balón al tocarlo (conducción simple).
@export var ball_push_factor := 1.25
## Distancia máxima horizontal (m) para que un regate/chute conecte físicamente con el balón.
@export var ball_skill_range := 2.4
## Radio nominal del balón (m) para calcular la altura de apoyo y el rodado del BallAnchor.
@export var ball_radius := 0.11
## Tiempo de transición (s) al entrar en una habilidad/regate.
@export var skill_blend_time := 0.12

@export_group("Debug")
@export var debug_visible := true
@export var print_report_to_console := true

@onready var model_root: Node3D = $ModelRoot
@onready var ball_anchor: Marker3D = get_node_or_null("BallAnchor") as Marker3D
@onready var hud_layer: CanvasLayer = get_node_or_null("HUD") as CanvasLayer
@onready var debug_panel: Control = get_node_or_null("HUD/DebugPanel") as Control
@onready var debug_label: Label = get_node_or_null("HUD/DebugPanel/Margin/Scroll/DebugLabel") as Label
@onready var debug_toggle: Button = get_node_or_null("HUD/DebugToggle") as Button
@onready var state_label: Label = get_node_or_null("HUD/StateLabel") as Label
@onready var joystick: Control = get_node_or_null("HUD/VirtualJoystick") as Control
@onready var touch_controls: Control = get_node_or_null("HUD/TouchControls") as Control

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
var model: Node3D
var model_loaded_from_file := false
var anim_player: AnimationPlayer
var skeletons: Array[Skeleton3D] = []
var meshes: Array[MeshInstance3D] = []
var loco := {"idle": "", "walk": "", "jog": "", "run": ""}
var gait := "idle"
var report_text := ""
var _current_anim := ""
var _active_skill: StringName = &""
var _skill_time := 0.0
var _skill_duration := 0.0
var _skill_has_ball := false
var _skill_forward := Vector3.FORWARD
var _skill_right := Vector3.RIGHT
var _pending_impulses: Array[Dictionary] = []
var _neymar_trim_info: Dictionary = {} # skill_id -> {trim_sec, length, tracks}
var _ball: RigidBody3D
var _camera: Camera3D
var _external_move_input := Vector2.ZERO
var _ignored_ball: RigidBody3D
var _ball_collision_ignore_timer := 0.0
var _left_foot_bone := -1
var _right_foot_bone := -1


func _ready() -> void:
	if ball_anchor == null:
		ball_anchor = Marker3D.new()
		ball_anchor.name = "BallAnchor"
		ball_anchor.position = Vector3(0.0, ball_radius, -0.6)
		add_child(ball_anchor)
	_load_model()
	_scan_model()
	_cache_foot_bones()
	_load_neymar_skill_libraries()
	_resolve_locomotion_animations()
	_ball = _find_ball()
	_camera = _get_active_camera()
	if anim_player and not anim_player.animation_finished.is_connected(_on_animation_finished):
		anim_player.animation_finished.connect(_on_animation_finished)
	report_text = _build_report()
	if print_report_to_console:
		print(report_text)
	if debug_label:
		debug_label.text = report_text
	if debug_panel:
		debug_panel.visible = debug_visible
		debug_panel.add_to_group(&"camera_block")
	if debug_toggle:
		debug_toggle.add_to_group(&"camera_block")
		debug_toggle.pressed.connect(_on_debug_toggle_pressed)
		_refresh_toggle_text()
	if touch_controls:
		if touch_controls.has_signal("skill_pressed"):
			touch_controls.skill_pressed.connect(trigger_skill)
		if touch_controls.has_signal("reset_ball_pressed"):
			touch_controls.reset_ball_pressed.connect(reset_ball_in_front)
	_apply_builtin_ui_visibility()
	_play_gait("idle", 1.0)


func _apply_builtin_ui_visibility() -> void:
	if hud_layer:
		hud_layer.visible = enable_builtin_touch_ui
	if joystick:
		joystick.visible = enable_builtin_touch_ui
		joystick.set_process_input(enable_builtin_touch_ui)
	if touch_controls:
		touch_controls.visible = enable_builtin_touch_ui
		touch_controls.set_process_unhandled_key_input(enable_builtin_touch_ui)
	if debug_panel:
		debug_panel.visible = enable_builtin_touch_ui and debug_visible
	if debug_toggle:
		debug_toggle.visible = enable_builtin_touch_ui
	if state_label:
		state_label.visible = enable_builtin_touch_ui


func _cache_foot_bones() -> void:
	_left_foot_bone = -1
	_right_foot_bone = -1
	if skeletons.is_empty():
		return
	var sk := skeletons[0]
	_left_foot_bone = sk.find_bone("LeftFoot")
	_right_foot_bone = sk.find_bone("RightFoot")


## API portátil para que un HUD externo controle el movimiento (x: izq/der, y: arriba/abajo como joystick 2D).
func set_external_move_input(input_vec: Vector2) -> void:
	_external_move_input = input_vec.limit_length(1.0)


func get_available_skills() -> Array[StringName]:
	var out: Array[StringName] = []
	for k in SKILL_CONFIG.keys():
		out.append(k as StringName)
	return out


# =========================================================================== modelo

func _load_model() -> void:
	var existing := model_root.get_node_or_null("Model") as Node3D
	if existing != null and model_path == MODEL_PATH_DEFAULT:
		model = existing
		model_loaded_from_file = true
		model_root.rotation_degrees.y = model_yaw_offset_deg
		return
	if existing != null:
		existing.queue_free()
	if model_path != "" and ResourceLoader.exists(model_path):
		var res := load(model_path)
		if res is PackedScene:
			model = (res as PackedScene).instantiate() as Node3D
	if model == null:
		push_warning("Player: no se pudo cargar '%s' (¿falta el archivo o no se ha importado?). Usando maniquí provisional." % model_path)
		model = _build_placeholder()
		model_loaded_from_file = false
	else:
		model_loaded_from_file = true
	model.name = "Model"
	model_root.add_child(model)
	model_root.rotation_degrees.y = model_yaw_offset_deg


func _build_placeholder() -> Node3D:
	var root := Node3D.new()
	var mat := StandardMaterial3D.new()
	mat.resource_name = "Placeholder_Mat"
	mat.albedo_color = Color(0.95, 0.8, 0.1)
	var body := MeshInstance3D.new()
	body.name = "Placeholder_Body"
	var cap := CapsuleMesh.new()
	cap.radius = 0.25
	cap.height = 1.75
	cap.material = mat
	body.mesh = cap
	body.position.y = 0.875
	root.add_child(body)
	var nose := MeshInstance3D.new()
	nose.name = "Placeholder_Facing"
	var box := BoxMesh.new()
	box.size = Vector3(0.12, 0.08, 0.2)
	box.material = mat
	nose.mesh = box
	nose.position = Vector3(0, 1.55, -0.28)
	root.add_child(nose)
	return root


func _scan_model() -> void:
	anim_player = null
	skeletons.clear()
	meshes.clear()
	_scan_node(model)


func _scan_node(n: Node) -> void:
	if n is AnimationPlayer and anim_player == null:
		anim_player = n
	elif n is Skeleton3D:
		skeletons.append(n)
	if n is MeshInstance3D:
		meshes.append(n)
	for c in n.get_children():
		_scan_node(c)


# =========================================================================== librerías Neymar (QuickMagic)

func _load_neymar_skill_libraries() -> void:
	if anim_player == null:
		return
	var neymar_lib := AnimationLibrary.new()
	var loaded_count := 0
	for skill_id in NEYMAR_SKILL_PATHS:
		var path: String = NEYMAR_SKILL_PATHS[skill_id]
		if not ResourceLoader.exists(path):
			push_warning("Player: no se encontró la librería de habilidad '%s'." % path)
			continue
		var res := load(path)
		var src_anim: Animation = null
		if res is AnimationLibrary:
			var lib := res as AnimationLibrary
			var list := lib.get_animation_list()
			if not list.is_empty():
				src_anim = lib.get_animation(list[0])
		elif res is PackedScene:
			var temp := (res as PackedScene).instantiate()
			var temp_ap := _find_first_animation_player(temp)
			if temp_ap and not temp_ap.get_animation_list().is_empty():
				src_anim = temp_ap.get_animation(temp_ap.get_animation_list()[0])
			temp.free()
		if src_anim == null:
			push_warning("Player: '%s' no contiene ninguna animación válida." % path)
			continue
		var anim := src_anim.duplicate(true) as Animation
		var trim_sec := _trim_initial_t_pose(anim)
		_lock_hips_horizontal(anim)
		anim.loop_mode = Animation.LOOP_NONE
		neymar_lib.add_animation(skill_id, anim)
		_neymar_trim_info[skill_id] = {
			"trim_sec": trim_sec,
			"length": anim.length,
			"tracks": anim.get_track_count(),
		}
		loaded_count += 1
	if loaded_count > 0:
		if anim_player.has_animation_library(NEYMAR_LIB_NAME):
			anim_player.remove_animation_library(NEYMAR_LIB_NAME)
		anim_player.add_animation_library(NEYMAR_LIB_NAME, neymar_lib)


func _find_first_animation_player(root_node: Node) -> AnimationPlayer:
	if root_node is AnimationPlayer:
		return root_node as AnimationPlayer
	for c in root_node.get_children():
		var found := _find_first_animation_player(c)
		if found:
			return found
	return null


## Detecta y recorta la T-Pose inicial de QuickMagic (frame 0 / primeros fotogramas)
## desplazando todas las pistas para que t=0 arranque directo en la jugada.
func _trim_initial_t_pose(anim: Animation) -> float:
	var arm_tracks: Array[int] = []
	for t in anim.get_track_count():
		if anim.track_get_type(t) != Animation.TYPE_ROTATION_3D:
			continue
		var p := String(anim.track_get_path(t))
		if p.ends_with(":LeftUpperArm") or p.ends_with(":RightUpperArm"):
			arm_tracks.append(t)
	if arm_tracks.is_empty():
		return 0.0

	# Verificar si t=0 tiene los brazos en T-Pose respecto a la pose activa (t=0.25s).
	var t_pose_detected := false
	var first_action_time := 0.0
	for t in arm_tracks:
		var kc := anim.track_get_key_count(t)
		if kc < 3:
			continue
		var q0: Quaternion = anim.rotation_track_interpolate(t, 0.0)
		var q_ref: Quaternion = anim.rotation_track_interpolate(t, minf(0.25, anim.length * 0.25))
		# Un salto brusco > 12° desde t=0 hasta t=0.25s indica T-Pose inicial.
		if q0.angle_to(q_ref) < deg_to_rad(12.0):
			continue
		for k in range(1, kc):
			var kt := anim.track_get_key_time(t, k)
			if kt > 0.35:
				break
			var qk: Quaternion = anim.track_get_key_value(t, k)
			if q0.angle_to(qk) >= deg_to_rad(8.0):
				t_pose_detected = true
				first_action_time = maxf(first_action_time, kt)
				break

	if not t_pose_detected or first_action_time <= 0.0:
		return 0.0

	# Pequeño margen (+0.01s) para saltar limpio el escalón entre T-Pose y primer frame real.
	var trim_time := minf(first_action_time + 0.01, anim.length * 0.25)
	for t in anim.get_track_count():
		var ty := anim.track_get_type(t)
		if ty != Animation.TYPE_POSITION_3D and ty != Animation.TYPE_ROTATION_3D and ty != Animation.TYPE_SCALE_3D:
			continue
		var start_val: Variant
		match ty:
			Animation.TYPE_POSITION_3D:
				start_val = anim.position_track_interpolate(t, trim_time)
			Animation.TYPE_ROTATION_3D:
				start_val = anim.rotation_track_interpolate(t, trim_time)
			Animation.TYPE_SCALE_3D:
				start_val = anim.scale_track_interpolate(t, trim_time)
		var kept_times: Array[float] = [0.0]
		var kept_vals: Array = [start_val]
		for k in anim.track_get_key_count(t):
			var kt := anim.track_get_key_time(t, k)
			if kt > trim_time + 0.0005:
				kept_times.append(kt - trim_time)
				kept_vals.append(anim.track_get_key_value(t, k))
		for k in range(anim.track_get_key_count(t) - 1, -1, -1):
			anim.track_remove_key(t, k)
		for idx in kept_times.size():
			match ty:
				Animation.TYPE_POSITION_3D:
					anim.position_track_insert_key(t, kept_times[idx], kept_vals[idx])
				Animation.TYPE_ROTATION_3D:
					anim.rotation_track_insert_key(t, kept_times[idx], kept_vals[idx])
				Animation.TYPE_SCALE_3D:
					anim.scale_track_insert_key(t, kept_times[idx], kept_vals[idx])
	anim.length = maxf(0.1, anim.length - trim_time)
	return trim_time


## Doble seguro en runtime: mantiene Hips X/Z en 0.0 conservando la altura vertical Y.
func _lock_hips_horizontal(anim: Animation) -> void:
	for t in anim.get_track_count():
		if anim.track_get_type(t) != Animation.TYPE_POSITION_3D:
			continue
		if String(anim.track_get_path(t)).ends_with(":Hips"):
			for k in anim.track_get_key_count(t):
				var p: Vector3 = anim.track_get_key_value(t, k)
				p.x = 0.0
				p.z = 0.0
				anim.track_set_key_value(t, k, p)


# =========================================================================== habilidades / regates

func trigger_skill(skill_id: StringName) -> bool:
	if anim_player == null or not SKILL_CONFIG.has(skill_id):
		return false
	var cfg: Dictionary = SKILL_CONFIG[skill_id]
	var anim_name: String = cfg["anim"]
	if not anim_player.has_animation(anim_name):
		push_warning("Player: animación de habilidad '%s' no disponible." % anim_name)
		return false
	var a := anim_player.get_animation(anim_name)
	_active_skill = skill_id
	_skill_time = 0.0
	_skill_duration = a.length if a else 1.0
	_skill_forward = _get_planar_forward()
	_skill_right = _get_planar_right()
	_pending_impulses.clear()
	for evt in cfg.get("impulses", []):
		_pending_impulses.append((evt as Dictionary).duplicate())

	var ball := _find_ball()
	_skill_has_ball = false
	if ball != null:
		var offset := ball.global_position - global_position
		_skill_has_ball = Vector2(offset.x, offset.z).length() <= ball_skill_range
		if _skill_has_ball:
			# Chilena: si el balón está en el suelo cerca del jugador, aplicar autopase vertical suave
			# para elevarlo a la altura del torso justo al instante del remate aéreo.
			if cfg.get("chilena_autopase", false) and ball.global_position.y < 0.45:
				var strike_t := float(cfg.get("chilena_strike_time", 0.36))
				_launch_chilena_autopase(ball, strike_t)

	anim_player.speed_scale = 1.0
	anim_player.play(anim_name, skill_blend_time)
	_current_anim = anim_name
	if touch_controls and touch_controls.has_method("set_active_skill"):
		touch_controls.set_active_skill(skill_id)
	return true


func is_performing_skill() -> bool:
	return _active_skill != &""


func _end_skill() -> void:
	_active_skill = &""
	_skill_time = 0.0
	_skill_duration = 0.0
	_skill_has_ball = false
	_pending_impulses.clear()
	if touch_controls and touch_controls.has_method("set_active_skill"):
		touch_controls.set_active_skill(&"")


func _on_animation_finished(anim_name: StringName) -> void:
	if _active_skill != &"":
		var cfg: Dictionary = SKILL_CONFIG.get(_active_skill, {})
		if String(anim_name) == String(cfg.get("anim", "")):
			_end_skill()


func _get_planar_forward() -> Vector3:
	var f := -global_basis.z
	f.y = 0.0
	return f.normalized() if f.length_squared() > 0.0001 else Vector3.FORWARD


func _get_planar_right() -> Vector3:
	var r := global_basis.x
	r.y = 0.0
	return r.normalized() if r.length_squared() > 0.0001 else Vector3.RIGHT


func _find_ball() -> RigidBody3D:
	if not ball_path.is_empty():
		var from_path := get_node_or_null(ball_path) as RigidBody3D
		if from_path:
			_ball = from_path
			return _ball
	if is_instance_valid(_ball):
		return _ball
	var balls := get_tree().get_nodes_in_group(&"ball")
	for b in balls:
		if b is RigidBody3D:
			_ball = b as RigidBody3D
			return _ball
	var parent := get_parent()
	if parent:
		var candidate := parent.get_node_or_null("Ball") as RigidBody3D
		if candidate:
			_ball = candidate
			return _ball
	return null


func _get_active_camera() -> Camera3D:
	if not camera_path.is_empty():
		var from_path := get_node_or_null(camera_path) as Camera3D
		if from_path:
			_camera = from_path
			return _camera
	var vp := get_viewport()
	if vp:
		return vp.get_camera_3d()
	return null


func _set_ball_collision_ignored(ball: RigidBody3D, duration: float) -> void:
	if ball == null:
		return
	if _ignored_ball != null and _ignored_ball != ball and is_instance_valid(_ignored_ball):
		remove_collision_exception_with(_ignored_ball)
	if _ignored_ball != ball:
		add_collision_exception_with(ball)
		_ignored_ball = ball
	_ball_collision_ignore_timer = maxf(_ball_collision_ignore_timer, duration)


func _tick_ball_collision_exception(delta: float) -> void:
	if _ignored_ball == null:
		return
	if not is_instance_valid(_ignored_ball):
		_ignored_ball = null
		_ball_collision_ignore_timer = 0.0
		return
	_ball_collision_ignore_timer -= delta
	if _ball_collision_ignore_timer <= 0.0:
		remove_collision_exception_with(_ignored_ball)
		_ignored_ball = null
		_ball_collision_ignore_timer = 0.0


## Autopase vertical suave para la Chilena: eleva el balón desde el césped hacia el punto
## exacto de impacto aéreo a la altura del torso en `strike_time` segundos.
func _launch_chilena_autopase(ball: RigidBody3D, strike_time: float) -> void:
	var dt := maxf(strike_time, 0.2)
	var strike_pos := global_position + _skill_forward * 0.95 + _skill_right * 0.08 + Vector3(0.0, 1.15, 0.0)
	var dxz := Vector3(strike_pos.x - ball.global_position.x, 0.0, strike_pos.z - ball.global_position.z)
	var v_xz := (dxz / dt).limit_length(4.5) * 1.05
	var dy := maxf(0.45, strike_pos.y - ball.global_position.y)
	# Compensar ligeramente la amortiguación lineal del balón para alcanzar la altura del torso.
	var v_y := ((dy + 0.5 * gravity * dt * dt) / dt) * 1.08
	ball.sleeping = false
	ball.linear_velocity = Vector3(v_xz.x, v_y, v_xz.z)
	ball.angular_velocity = _skill_right * -6.0
	_set_ball_collision_ignored(ball, dt + 0.30)


## Seguimiento suave del BallAnchor durante los regates en conducción y preparación del Sombrero.
## Calcula la posición lateral real de los pies desde GeneralSkeleton y guía físicamente el balón.
func _update_ball_anchor_follow(cfg: Dictionary, delta: float) -> void:
	if not _skill_has_ball or ball_anchor == null:
		return
	var anchor_cfg: Dictionary = cfg.get("anchor", {})
	if anchor_cfg.is_empty():
		return
	var t_start := float(anchor_cfg.get("start", 0.0))
	var t_end := float(anchor_cfg.get("end", 0.0))
	if _skill_time < t_start or _skill_time > t_end:
		return
	var ball := _find_ball()
	if ball == null:
		return

	var foot_x := _sample_local_foot_x(String(anchor_cfg.get("foot", "mid")))
	var lat_scale := float(anchor_cfg.get("lat_scale", 0.65))
	var fwd_offset := float(anchor_cfg.get("fwd_offset", 0.58))
	var target_local := Vector3(clampf(foot_x * lat_scale, -0.58, 0.58), ball_radius, -fwd_offset)
	ball_anchor.position = ball_anchor.position.lerp(target_local, 1.0 - exp(-18.0 * delta))

	var to_anchor := ball_anchor.global_position - ball.global_position
	to_anchor.y = 0.0
	var stiffness := float(anchor_cfg.get("stiffness", 12.0))
	var desired_v := (to_anchor * stiffness).limit_length(7.0)
	var blend := 1.0 - exp(-14.0 * delta)
	ball.sleeping = false
	ball.linear_velocity.x = lerpf(ball.linear_velocity.x, desired_v.x, blend)
	ball.linear_velocity.z = lerpf(ball.linear_velocity.z, desired_v.z, blend)
	# Rodado físico acorde al desplazamiento lateral/frontal sobre el césped.
	if ball_radius > 0.01:
		ball.angular_velocity = Vector3(ball.linear_velocity.z / ball_radius, 0.0, -ball.linear_velocity.x / ball_radius)
	_set_ball_collision_ignored(ball, 0.15)


func _sample_local_foot_x(foot_mode: String) -> float:
	if skeletons.is_empty():
		return 0.0
	var sk := skeletons[0]
	var to_player := global_transform.affine_inverse() * sk.global_transform
	var lx := 0.0
	var rx := 0.0
	if _left_foot_bone >= 0:
		lx = (to_player * sk.get_bone_global_pose(_left_foot_bone).origin).x
	if _right_foot_bone >= 0:
		rx = (to_player * sk.get_bone_global_pose(_right_foot_bone).origin).x
	match foot_mode:
		"right": return rx
		"left": return lx
		_: return (lx + rx) * 0.5


func _apply_ball_skill_impulse(evt: Dictionary) -> void:
	var ball := _find_ball()
	if ball == null:
		return
	var offset := ball.global_position - global_position
	var horiz_dist := Vector2(offset.x, offset.z).length()
	if not _skill_has_ball and horiz_dist > ball_skill_range:
		return
	if horiz_dist > ball_skill_range * 1.45:
		return
	var use_orig := bool(evt.get("use_skill_forward", true))
	var fwd := _skill_forward if use_orig else _get_planar_forward()
	var right := _skill_right if use_orig else _get_planar_right()
	var target_vel: Vector3 = (
		fwd * float(evt.get("forward", 0.0))
		+ right * float(evt.get("right", 0.0))
		+ Vector3.UP * float(evt.get("up", 0.0))
	)
	var ignore_sec := float(evt.get("ignore_collision_sec", 0.30))
	if ignore_sec > 0.0:
		_set_ball_collision_ignored(ball, ignore_sec)
	ball.sleeping = false
	# Amortiguar velocidad previa para que el toque/remate salga en la dirección exacta deseada.
	ball.linear_velocity *= 0.15
	ball.apply_central_impulse(target_vel * ball.mass)
	var local_spin: Vector3 = evt.get("spin", Vector3.ZERO)
	if local_spin.length_squared() > 0.0:
		var world_spin := right * local_spin.x + Vector3.UP * local_spin.y + (-fwd) * local_spin.z
		ball.apply_torque_impulse(world_spin * ball.mass * 0.035)


func reset_ball_in_front() -> void:
	var ball := _find_ball()
	if ball == null:
		return
	if _ignored_ball == ball and is_instance_valid(ball):
		remove_collision_exception_with(ball)
		_ignored_ball = null
		_ball_collision_ignore_timer = 0.0
	var fwd := _get_planar_forward()
	ball.linear_velocity = Vector3.ZERO
	ball.angular_velocity = Vector3.ZERO
	ball.global_position = global_position + fwd * 1.05 + Vector3(0.0, ball_radius + 0.03, 0.0)
	ball.sleeping = false


# =========================================================================== animaciones

func _resolve_locomotion_animations() -> void:
	if anim_player == null:
		return
	# Usar solo animaciones base del .glb para locomoción (no habilidades de la librería neymar).
	var names: Array = []
	for n in anim_player.get_animation_list():
		if not String(n).begins_with(String(NEYMAR_LIB_NAME) + "/"):
			names.append(n)
	var used: Array = []
	var overrides := {"idle": anim_idle, "walk": anim_walk, "jog": anim_jog, "run": anim_run}
	for g in ["idle", "walk", "jog", "run"]:
		var forced: String = overrides[g]
		if forced != "":
			if anim_player.has_animation(forced):
				loco[g] = forced
			else:
				push_warning("Player: la animación forzada '%s' (%s) no existe." % [forced, g])
		if loco[g] == "":
			loco[g] = _find_anim(names, ANIM_KEYWORDS[g], ANIM_AVOID[g], used)
		if loco[g] != "":
			used.append(loco[g])
	# Fallbacks para que siempre haya algo que reproducir al moverse.
	if loco["jog"] == "":
		loco["jog"] = loco["run"] if loco["run"] != "" else loco["walk"]
	if loco["run"] == "":
		loco["run"] = loco["jog"]
	if loco["walk"] == "":
		loco["walk"] = loco["jog"]
	if force_loop_locomotion:
		for g in loco:
			var a_name: String = loco[g]
			if a_name != "":
				var a := anim_player.get_animation(a_name)
				if a and a.loop_mode == Animation.LOOP_NONE:
					a.loop_mode = Animation.LOOP_LINEAR


func _find_anim(names: Array, keys: Array, avoid: Array, exclude: Array) -> String:
	var best := ""
	var best_score := -1000
	for ki in keys.size():
		var k: String = keys[ki]
		for n in names:
			var s := String(n)
			if s in exclude:
				continue
			var low := s.to_lower()
			if not low.contains(k):
				continue
			var score := 100 - ki * 10
			if _matches_any(low, avoid):
				score -= 80
			if low.contains("forward") or low.contains("fwd"):
				score += 15
			if low.contains("diagonal"):
				score -= 5
			if score > best_score:
				best_score = score
				best = s
	return best


func _play_gait(g: String, speed_scale: float) -> void:
	if anim_player == null:
		return
	var a_name: String = loco.get(g, "")
	if a_name == "":
		if g == "idle" and _current_anim != "":
			anim_player.stop()
			_current_anim = ""
		return
	if a_name != _current_anim:
		anim_player.play(a_name, anim_blend_time)
		_current_anim = a_name
	anim_player.speed_scale = speed_scale


# =========================================================================== movimiento

func _physics_process(delta: float) -> void:
	_tick_ball_collision_exception(delta)

	var input := _read_input()
	var mag := minf(input.length(), 1.0)
	var target_gait := _gait_from_input(mag)

	var dir := Vector3.ZERO
	if target_gait != "idle":
		var cam := _get_active_camera()
		var fwd := Vector3.FORWARD
		var right := Vector3.RIGHT
		if cam:
			fwd = -cam.global_basis.z
			fwd.y = 0.0
			right = cam.global_basis.x
			right.y = 0.0
			if fwd.length_squared() < 0.0001:
				fwd = cam.global_basis.y * -1.0
				fwd.y = 0.0
			fwd = fwd.normalized()
			right = right.normalized()
		dir = (right * input.x - fwd * input.y)
		dir.y = 0.0
		dir = dir.normalized()

	var target_speed := 0.0
	match target_gait:
		"walk": target_speed = walk_speed
		"jog": target_speed = jog_speed
		"run": target_speed = run_speed

	if _active_skill != &"":
		var cfg: Dictionary = SKILL_CONFIG.get(_active_skill, {})
		var move_factor := float(cfg.get("move_factor", 0.0))
		target_speed *= move_factor
		_skill_time += delta
		_update_ball_anchor_follow(cfg, delta)
		for i in range(_pending_impulses.size() - 1, -1, -1):
			if _skill_time >= float(_pending_impulses[i].get("time", 0.0)):
				_apply_ball_skill_impulse(_pending_impulses[i])
				_pending_impulses.remove_at(i)
		if _skill_time >= _skill_duration:
			_end_skill()

	var hv := Vector3(velocity.x, 0.0, velocity.z)
	var desired := dir * target_speed
	var rate := acceleration if desired.length_squared() > hv.length_squared() else deceleration
	hv = hv.move_toward(desired, rate * delta)
	velocity.x = hv.x
	velocity.z = hv.z
	if is_on_floor():
		velocity.y = -0.1
	else:
		velocity.y -= gravity * delta

	if dir.length_squared() > 0.0 and (_active_skill == &"" or float(SKILL_CONFIG.get(_active_skill, {}).get("move_factor", 0.0)) > 0.0):
		var target_yaw := atan2(-dir.x, -dir.z)
		var yaw_rate := turn_speed * (0.45 if _active_skill != &"" else 1.0)
		rotation.y = lerp_angle(rotation.y, target_yaw, 1.0 - exp(-yaw_rate * delta))

	move_and_slide()
	if _active_skill == &"":
		_push_rigid_bodies(hv)

	var speed := hv.length()
	if _active_skill != &"":
		var skill_label: String = SKILL_CONFIG.get(_active_skill, {}).get("label", String(_active_skill))
		if state_label:
			state_label.text = "SKILL: %s  (%.1fs / %.1fs)" % [skill_label.to_upper(), _skill_time, _skill_duration]
		return

	gait = target_gait
	if target_gait == "idle" and speed > 0.25:
		gait = "walk" # frenando: seguir caminando hasta pararse
	var ref_speed := 1.0
	if gait != "idle":
		var ref := {"walk": walk_speed, "jog": jog_speed, "run": run_speed}
		ref_speed = float(ref[gait])
		if (gait == "walk" or gait == "run") and loco[gait] == loco["jog"] and loco["jog"] != "":
			ref_speed = jog_speed
	var anim_scale := 1.0 if gait == "idle" else clampf(speed / ref_speed, 0.55, 1.55)
	_play_gait(gait, anim_scale)

	if state_label:
		state_label.text = "%s  %.1f m/s  [%s]" % [gait.to_upper(), speed, _current_anim if _current_anim != "" else "—"]


func _read_input() -> Vector2:
	if _external_move_input.length_squared() >= 0.0001:
		return _external_move_input
	var v := Vector2.ZERO
	if enable_builtin_touch_ui and joystick and "output" in joystick:
		v = joystick.output
	if v.length_squared() < 0.0001:
		var k := Vector2(
			float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT))
				- float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)),
			float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN))
				- float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)))
		if k != Vector2.ZERO:
			var m := 0.75
			if Input.is_physical_key_pressed(KEY_SHIFT):
				m = 1.0
			elif Input.is_physical_key_pressed(KEY_CTRL):
				m = 0.3
			v = k.normalized() * m
	return v


func _gait_from_input(mag: float) -> String:
	if mag < move_threshold:
		return "idle"
	if mag < jog_threshold:
		return "walk"
	if mag < run_threshold:
		return "jog"
	return "run"


## Conducción simple: el CharacterBody no empuja RigidBodies por sí solo.
func _push_rigid_bodies(hv: Vector3) -> void:
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var body := c.get_collider() as RigidBody3D
		if body == null:
			continue
		var push_dir := -c.get_normal()
		push_dir.y = 0.0
		if push_dir.length_squared() < 0.0001:
			continue
		push_dir = push_dir.normalized()
		var want := maxf(hv.length(), 0.5) * ball_push_factor
		var along := body.linear_velocity.dot(push_dir)
		if want > along:
			body.apply_central_impulse(push_dir * (want - along) * body.mass)


# =========================================================================== debug

func _on_debug_toggle_pressed() -> void:
	if debug_panel == null:
		return
	debug_panel.visible = not debug_panel.visible
	_refresh_toggle_text()


func _refresh_toggle_text() -> void:
	if debug_toggle == null or debug_panel == null:
		return
	debug_toggle.text = "DEBUG ▾" if debug_panel.visible else "DEBUG ▸"


func _build_report() -> String:
	var L := PackedStringArray()
	L.append("=== JogoBonitoLab · INSPECCIÓN DEL MODELO ===")
	L.append("Modelo: %s  %s" % [model_path, "(OK)" if model_loaded_from_file else "(NO ENCONTRADO → maniquí provisional)"])
	L.append("")

	# a) Animaciones
	if anim_player:
		var names := anim_player.get_animation_list()
		L.append("[A] ANIMACIONES (%d) · AnimationPlayer: %s" % [names.size(), model.get_path_to(anim_player)])
		for lib_name in anim_player.get_animation_library_list():
			L.append("   librería: \"%s\"" % lib_name)
		for n in names:
			var a := anim_player.get_animation(n)
			var loop_txt: String = ["no-loop", "loop", "ping-pong"][a.loop_mode] if a else "?"
			L.append("   - %s  (%.2fs, %s, %d pistas)" % [n, a.length if a else 0.0, loop_txt, a.get_track_count() if a else 0])
		L.append("   Mapeo locomoción → idle: %s | walk: %s | jog: %s | run: %s" % [
			_or_dash(loco["idle"]), _or_dash(loco["walk"]), _or_dash(loco["jog"]), _or_dash(loco["run"])])
		if not _neymar_trim_info.is_empty():
			L.append("   Skills Neymar cargadas (%d) con recorte T-Pose:" % _neymar_trim_info.size())
			for sid in _neymar_trim_info:
				var info: Dictionary = _neymar_trim_info[sid]
				var lbl: String = SKILL_CONFIG.get(sid, {}).get("label", String(sid))
				L.append("     • %s (%s): %.2fs (T-Pose recortada: %.0f ms, %d pistas)" % [
					lbl, sid, info["length"], float(info["trim_sec"]) * 1000.0, info["tracks"]])
	else:
		L.append("[A] ANIMACIONES: no se encontró AnimationPlayer en el modelo.")
	L.append("")

	# b) Huesos
	if skeletons.is_empty():
		L.append("[B] HUESOS: no se encontró Skeleton3D.")
	var hair_total := 0
	var cloth_total := 0
	for sk in skeletons:
		L.append("[B] HUESOS (%d) · Skeleton3D: %s" % [sk.get_bone_count(), model.get_path_to(sk)])
		for i in sk.get_bone_count():
			var bname := sk.get_bone_name(i)
			var parent := sk.get_bone_parent(i)
			var tag := ""
			var low := bname.to_lower()
			if _matches_any(low, HAIR_KEYWORDS):
				tag = "  ◆CABELLO"
				hair_total += 1
			elif _matches_any(low, CLOTH_KEYWORDS):
				tag = "  ◆ROPA/FÍSICA"
				cloth_total += 1
			L.append("   %3d %s  ← %s%s" % [i, bname, sk.get_bone_name(parent) if parent >= 0 else "(raíz)", tag])
	if not skeletons.is_empty():
		L.append("   Resumen: %d huesos de cabello, %d de ropa/física detectados por nombre." % [hair_total, cloth_total])
	L.append("")

	# c) Meshes y materiales
	L.append("[C] MESHES Y MATERIALES (%d MeshInstance3D)" % meshes.size())
	for mi in meshes:
		var mesh := mi.mesh
		var skinned := mi.skin != null or not mi.skeleton.is_empty()
		L.append("   • %s  (mesh: %s, superficies: %d, %s)" % [
			model.get_path_to(mi), _res_name(mesh), mesh.get_surface_count() if mesh else 0,
			"skinned" if skinned else "estático"])
		if mesh == null:
			continue
		for s in mesh.get_surface_count():
			var mat := mi.get_active_material(s)
			var extra := ""
			if mesh is ArrayMesh:
				extra = ", %d vértices" % (mesh as ArrayMesh).surface_get_array_len(s)
			if mat is BaseMaterial3D:
				var bm := mat as BaseMaterial3D
				extra += ", albedo_tex: %s, transparencia: %d, cull: %d" % [
					"sí" if bm.albedo_texture else "no", bm.transparency, bm.cull_mode]
			L.append("      surf %d: %s [%s]%s%s" % [
				s, _res_name(mat), mat.get_class() if mat else "sin material",
				" (override)" if mi.get_surface_override_material(s) else "", extra])
	return "\n".join(L)


func _matches_any(s: String, keys: Array) -> bool:
	for k in keys:
		if s.contains(k):
			return true
	return false


func _res_name(r: Resource) -> String:
	if r == null:
		return "—"
	if r.resource_name != "":
		return r.resource_name
	if r.resource_path != "":
		return r.resource_path.get_file()
	return "<%s sin nombre>" % r.get_class()


func _or_dash(s: String) -> String:
	return s if s != "" else "—"
