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

@export_group("Balón")
## Multiplicador de la velocidad que el jugador transmite al balón al tocarlo (conducción simple).
@export var ball_push_factor := 1.25

@export_group("Debug")
@export var debug_visible := true
@export var print_report_to_console := true

@onready var model_root: Node3D = $ModelRoot
@onready var debug_panel: Control = $HUD/DebugPanel
@onready var debug_label: Label = $HUD/DebugPanel/Margin/Scroll/DebugLabel
@onready var debug_toggle: Button = $HUD/DebugToggle
@onready var state_label: Label = $HUD/StateLabel
@onready var joystick: Control = $HUD/VirtualJoystick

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


func _ready() -> void:
	_load_model()
	_scan_model()
	_resolve_locomotion_animations()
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
	if state_label == null or joystick == null:
		push_warning("Player: faltan nodos del HUD (StateLabel / VirtualJoystick).")
	_play_gait("idle", 1.0)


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


# =========================================================================== animaciones

func _resolve_locomotion_animations() -> void:
	if anim_player == null:
		return
	var names := Array(anim_player.get_animation_list())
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
	var input := _read_input()
	var mag := minf(input.length(), 1.0)
	var target_gait := _gait_from_input(mag)

	var dir := Vector3.ZERO
	if target_gait != "idle":
		var cam := get_viewport().get_camera_3d()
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

	if dir.length_squared() > 0.0:
		var target_yaw := atan2(-dir.x, -dir.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, 1.0 - exp(-turn_speed * delta))

	move_and_slide()
	_push_rigid_bodies(hv)

	var speed := hv.length()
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
	var v := Vector2.ZERO
	if joystick and "output" in joystick:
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
	debug_panel.visible = not debug_panel.visible
	_refresh_toggle_text()


func _refresh_toggle_text() -> void:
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
