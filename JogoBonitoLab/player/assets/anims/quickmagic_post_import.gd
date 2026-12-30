@tool
extends EditorScenePostImport
## Post-import para los .fbx de QuickMagic (AnimationLibrary):
## Bloquea el desplazamiento horizontal (X/Z) del hueso raíz Hips conservando su altura Y
## para que el CharacterBody3D controle el desplazamiento en cancha sin desfases fantasma.


func _post_import(scene: Node) -> Object:
	var stack: Array[Node] = [scene]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is AnimationPlayer:
			_clean_animation_player(n as AnimationPlayer)
		for c in n.get_children():
			stack.append(c)
	return scene


func _clean_animation_player(ap: AnimationPlayer) -> void:
	for an in ap.get_animation_list():
		var anim := ap.get_animation(an)
		if anim == null:
			continue
		for t in range(anim.get_track_count() - 1, -1, -1):
			var path := String(anim.track_get_path(t))
			# Eliminar pistas de huesos auxiliares no mapeados (Bip001 Footsteps, dedos/Nub).
			if path.contains(":Bip001"):
				anim.remove_track(t)
				continue
			if anim.track_get_type(t) != Animation.TYPE_POSITION_3D:
				continue
			if path.ends_with(":Hips"):
				for k in anim.track_get_key_count(t):
					var p: Vector3 = anim.track_get_key_value(t, k)
					p.x = 0.0
					p.z = 0.0
					anim.track_set_key_value(t, k, p)
