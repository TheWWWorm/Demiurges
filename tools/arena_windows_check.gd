extends SceneTree
## Installed combat atlases: actual window meshes and their day/night transition.
func _initialize() -> void: _run.call_deferred()

func _check_city_surfaces(arena: ELArena) -> bool:
	var checked := 0
	var failures := 0
	var textures := {}
	for part: MeshInstance3D in arena.find_children("*","MeshInstance3D",true,false):
		if part.mesh == null: continue
		var shader := part.material_override as ShaderMaterial
		if shader == null or shader.shader not in [ELArena.LIT_SHADER,preload("res://src/render/kinet_candle.gdshader")]: continue
		# Flame UVs encode animation phase and height rather than texture coordinates.
		if shader.shader != ELArena.LIT_SHADER and shader.get_shader_parameter("flame"): continue
		var texture := shader.get_shader_parameter("albedo_texture") as Texture2D
		if texture == null:
			printerr("Missing city texture on ",part.get_path())
			failures += 1
			continue
		textures[texture] = true
		if not part.mesh.has_meta("source_arrays"): continue
		var arrays: Array = part.mesh.get_meta("source_arrays")
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		checked += 1
		if uv.is_empty() or indices.is_empty():
			printerr("Missing UVs or indices on ",part.get_path())
			failures += 1
			continue
		for i in range(0,indices.size(),3):
			var a := uv[indices[i]]
			var b := uv[indices[i+1]]
			var c := uv[indices[i+2]]
			var area := (b-a).cross(c-a)
			if not is_finite(area) or absf(area) < 1e-10:
				var p := vertices[indices[i]]
				if (vertices[indices[i+1]]-p).cross(vertices[indices[i+2]]-p).length_squared() < 1e-16: continue
				printerr("Collapsed city UVs on ",part.get_path()," ",a,b,c)
				failures += 1
				break
	print("KINET MATERIALS: ",checked," meshes, ",textures.size()," textures, ",failures," failures")
	return checked > 0 and failures == 0

func _run() -> void:
	var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json"))
	var failures := 0
	var tested := 0
	for edition: String in paths:
		var profile := ELProfile.new()
		if not profile.mount(edition, paths[edition]): continue
		for id: String in profile.table("CombatSceneDB"):
			var forest := id in ["Green.001", "Green.002"]
			var city := id == "VitalsCity.001"
			if not forest and id not in ["Red.001", "Black.002"] and id.get_slice(".", 0).to_lower() not in ["fort", "chaotscity", "vitalscity", "synthetscity", "kinetscity"]: continue
			tested += 1
			var arena := ELArena.new()
			root.add_child(arena)
			var ok := arena.build(profile, id)
			var env := arena.environment_settings
			env.set_meta(ELDayNight.LIGHT_PHASE, 0.0)
			arena._sync_light()
			print(edition, " ", id, " materials ", arena._window_materials.size(), " lamps ", arena._window_lamps.size())
			if not forest: ok = ok and not arena._window_materials.is_empty() and not arena._window_lamps.is_empty()
			if forest or city:
				ok = ok and arena._fireflies != null and arena._fireflies.visible and arena._fireflies.multimesh.instance_count > 0
			if id == "Green.001":
				var swarm := arena._fireflies.multimesh
				ok = ok and swarm.instance_count == 132
				# The headless dummy renderer returns identity for every instance.
				if DisplayServer.get_name() != "headless":
					ok = ok and swarm.get_instance_transform(96).origin.z < -14.0
			if id == "Green.002": ok = ok and arena._ground_fog.material_override.get_shader_parameter("mist_glow") == 1.0
			if id == "KinetsCity.001":
				ok = _check_city_surfaces(arena) and ok
				ok = ok and id in ELDuelMatch.arenas(profile) and ELDayNight.outdoor_arena(id)
				ok = ok and arena._ground != null and arena._camera_obstacles.size() >= 4
				ok = ok and arena._window_lamps.size() <= 24 and not arena._backdrop_materials.is_empty()
				for hero in ["BlueWingedMale1","BlueWingedFemale1"]:
					var guardian := arena.get_node_or_null("HallTerrace/Guardian"+hero) as ELModel
					ok = ok and guardian != null and not guardian.is_processing()
					ok = ok and guardian.template == ELArchive.key(profile.table("HeroTemplates")[hero].Model)
				# Gate towers must leave enough lamps for every townhouse.
				var leaded := 0
				for mat in arena._window_materials:
					if mat.get_shader_parameter("leaded_glass") == true: leaded += 1
				ok = ok and leaded >= 3
				ok = ok and arena._window_lamps.any(func(lamp): return lamp.get_parent().name == "Vigil")
				for actor in ["Romeo","Juliet"]:
					var figure := arena.get_node_or_null("Vigil/"+actor) as ELModel
					ok = ok and figure != null and not figure.is_processing() and figure not in arena._solid_models
				var chase = arena.get_node_or_null("GibberlingRun")
				ok = ok and is_instance_valid(chase) and not chase.is_queued_for_deletion()
				if is_instance_valid(chase) and not chase.is_queued_for_deletion():
					var lap: float = chase.path.get_baked_length()
					for runner in chase.runners:
						ok = ok and runner.clip == "crun" and runner not in arena._solid_models
					for i in 4:
						chase.distance = lap*i/4.0
						chase._process(0.0)
						var lead: Vector3 = chase.runners[0].position
						var gap := lead.distance_to(chase.runners[1].position)
						ok = ok and absf(gap-chase.GAP) < 0.01 and lead.length() > 35
						chase._process(lap/chase.SPEED)
						ok = ok and lead.distance_to(chase.runners[0].position) < 0.01
				var houses: Array[AABB] = []
				var trees: Array[AABB] = []
				var tree_models := [profile.table("TerrObj").BluePine1_1.Model, profile.table("TerrObj").BlueEl_1.Model].map(ELArchive.key)
				for model in arena._camera_obstacles:
					if String(model.name).begins_with("Townhouse"):
						houses.append(model.transform * ELTreeWind.local_bounds(model))
						ok = ok and arena._window_lamps.any(func(lamp): return lamp.get_parent() == model)
					elif model.template in tree_models:
						trees.append(model.transform * ELTreeWind.local_bounds(model))
				ok = ok and not houses.is_empty() and not trees.is_empty()
				for tree in trees:
					for house in houses:
						if tree.intersects(house):
							printerr("Tree intersects Kinet house at ", tree.get_center())
							ok = false
				# The widest sampled idle pose (EL2 BLDG) reaches about 2.97
				# units from its anchor. Include both ranks and the advance.
				for side in 2:
					for slot in ELMeleePlayback.SLOTS:
						var home := ELMeleePlayback.slot_position(side, slot, ELMeleePlayback.Line.HOME)
						var front := ELMeleePlayback.slot_position(side, slot, ELMeleePlayback.Line.FRONT)
						for step in 5:
							var spot := home.lerp(front, step / 4.0)
							if not arena.clear_spot(Vector2(spot.x, spot.z), 3.1, 5.0):
								print("Blocked Kinet city slot ", side, "/", slot, " at ", spot)
								ok = false
				arena.clear_camera_view(Vector3(0, 5, -24), Vector3.ZERO)
				ok = ok and not arena.get_node("Hall").visible
				var terrace := arena.get_node("HallTerrace") as ELModel
				for part: MeshInstance3D in terrace.parts.values():
					ok = ok and part.is_visible_in_tree() and part not in arena._hall_shell
				arena.clear_camera_view(Vector3(26,15,-9), Vector3.ZERO)
				ok = ok and arena.get_node("HallTerrace/GuardianBlueWingedMale1").is_visible_in_tree()
				ok = ok and arena.definition.Particles[0].ends_with("BlueSnow.pfx")
				arena.clear_camera_view(Vector3(0, 5, 24), Vector3.ZERO)
				ok = ok and arena.get_node("Hall").visible
				# At high elevation the sightline clears all street lamps.
				var streets := arena.find_children("DoorstepPath*", "Node3D", true, false)
				var benches := arena.find_children("StreetBench*", "Node3D", true, false)
				ok = ok and streets.size() == 4 and benches.size() == 3
				for step in 12:
					var eye := Vector3(27,24,0).rotated(Vector3.UP,step*TAU/12)
					arena.clear_camera_view(eye,Vector3.ZERO)
					for detail in streets + benches:
						if not detail.is_visible_in_tree():
							printerr("Hidden Kinet street detail ",detail.name," at ",eye)
							ok = false
			if city:
				ok = ok and arena._backdrop_materials[0] in arena._window_materials and arena._window_masks.has("village")
			if id == "Red.001":
				ok = ok and arena._window_materials[0].get_shader_parameter("glyph_light").z > 1.0 and arena._window_masks.has("redobjects00")
			if id == "Black.002":
				ok = ok and _check_spirits(arena)
			for lamp in arena._window_lamps: ok = ok and lamp.visible and lamp.light_energy > 0.0
			for material in arena._window_materials: ok = ok and material.get_shader_parameter("window_gain") == 1.0
			env.set_meta(ELDayNight.LIGHT_PHASE, 0.5)
			arena._sync_light()
			for lamp in arena._window_lamps: ok = ok and not lamp.visible and lamp.light_energy == 0.0
			for material in arena._window_materials: ok = ok and material.get_shader_parameter("window_gain") == 0.0
			if id == "Black.002":
				arena._process(0.1)
				ok = ok and arena._spirits._active == null
			if forest or city: ok = ok and not arena._fireflies.visible
			if id == "Green.002": ok = ok and arena._ground_fog.material_override.get_shader_parameter("mist_glow") == 0.0
			if not ok:
				printerr("FAIL: ", edition, " ", id)
				failures += 1
			arena.free()
	if tested == 0: failures += 1
	print("ARENA WINDOWS: ", tested, " arenas, ", failures, " failures")
	quit(1 if failures else 0)

func _check_spirits(arena: ELArena) -> bool:
	var spirits := arena._spirits
	if spirits == null or spirits._graves.size() != 9 or spirits._pool.size() != 5 or spirits._wall_skins.size() != 4: return false
	if not arena._window_masks.has("blackobject02"): return false
	spirits._rng.seed = 15
	if spirits._wall == null or spirits._materials[spirits._wall].is_empty(): return false
	var pool := spirits._pool.duplicate()
	spirits._pool.assign([spirits._wall])
	spirits._wait = 0.05
	arena._process(0.1)
	spirits._pool.assign(pool)
	var ghost := spirits._active
	if ghost != spirits._wall or spirits._materials[ghost][0].get_shader_parameter("skin") not in spirits._wall_skins: return false
	if ghost == null or not ghost.visible or ghost.global_position.y >= spirits._source.global_position.y: return false
	var start := ghost.position
	arena._process(3.0)
	if ghost.position.y <= start.y or Vector2(ghost.position.x - start.x, ghost.position.z - start.z).length() < 0.1: return false
	arena._process(12.0)
	if spirits._active != null or ghost.visible or ghost.is_processing(): return false
	arena._process(1.0)
	if spirits._active != null: return false
	spirits._wait = 0.0
	arena._process(1.0)
	return spirits._active != null and spirits._pool.filter(func(m): return m.visible).size() == 1
