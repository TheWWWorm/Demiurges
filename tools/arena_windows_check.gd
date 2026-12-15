extends SceneTree
## Installed combat atlases: actual window meshes and their day/night transition.
func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json"))
	var failures := 0
	var tested := 0
	for edition: String in paths:
		var profile := ELProfile.new()
		if not profile.mount(edition, paths[edition]): continue
		for id: String in profile.table("CombatSceneDB"):
			if id.get_slice(".", 0).to_lower() not in ["fort", "chaotscity", "vitalscity", "synthetscity"]: continue
			tested += 1
			var arena := ELArena.new()
			root.add_child(arena)
			var ok := arena.build(profile, id)
			var env := arena.environment_settings
			env.set_meta(ELDayNight.LIGHT_PHASE, 0.0)
			arena._sync_light()
			print(edition, " ", id, " materials ", arena._window_materials.size(), " lamps ", arena._window_lamps.size())
			ok = ok and not arena._window_materials.is_empty() and not arena._window_lamps.is_empty()
			for lamp in arena._window_lamps: ok = ok and lamp.visible and lamp.light_energy > 0.0
			for material in arena._window_materials: ok = ok and material.get_shader_parameter("window_gain") == 1.0
			env.set_meta(ELDayNight.LIGHT_PHASE, 0.5)
			arena._sync_light()
			for lamp in arena._window_lamps: ok = ok and not lamp.visible and lamp.light_energy == 0.0
			for material in arena._window_materials: ok = ok and material.get_shader_parameter("window_gain") == 0.0
			if not ok: failures += 1
			arena.free()
	if tested == 0: failures += 1
	print("ARENA WINDOWS: ", tested, " arenas, ", failures, " failures")
	quit(1 if failures else 0)
