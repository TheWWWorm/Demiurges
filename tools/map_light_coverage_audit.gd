extends SceneTree
## Read-only installed-content coverage. No meshes, textures, game sessions,
## scripts or rendering are executed. Catalog owners review source artwork.
## This adds actual map placements and native/script particle references.

const ROOTS := {"el1": "C:/Program Files (x86)/Steam/steamapps/common/Etherlords",
	"el2": "C:/Program Files (x86)/Steam/steamapps/common/Etherlords II"}
var OUT := ProjectSettings.globalize_path("res://../build/night-lighting-review/all-source-coverage.json")
var failures: Array[String] = []
var export_sheets := false

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	export_sheets = OS.get_cmdline_user_args().has("--export-sheets")
	var report := {"scope": "All installed native .map files and campaign references; static initial authored placements including hidden objects; native effect families and shipped map-script string references. Table catalogs cover runtime variants beyond these placements.",
		"limitations": ["No chapter scripts execute; a script reference is not proof that its effect appears during a particular playthrough.",
			"Additive blending, Magic materials and bright painted texels alone do not prove physical light emission.",
			"Raw authored hero/corpse placements do not encode all runtime shape/level transformations; Shapes and HeroTemplates catalogs supply that denominator."], "editions": {}}
	for edition: String in ROOTS:
		var profile := ELProfile.new()
		if not profile.mount(edition, ROOTS[edition]):
			failures.append(edition + ": " + profile.error)
			continue
		report.editions[edition] = _edition(profile)
	report.failures = failures
	DirAccess.make_dir_recursive_absolute(OUT.get_base_dir())
	var file := FileAccess.open(OUT, FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t"))
	file.close()
	for edition: String in report.editions:
		var data: Dictionary = report.editions[edition]
		print("COVERAGE " + JSON.stringify({"edition": edition, "maps": data.maps.size(), "placements": data.placements,
			"resolved_variants": data.variants.size(), "unresolved_variants": data.unresolved.size(), "effect_files": data.effect_files.size(),
			"native_building_idle_files": data.building_idle_archive.size(), "native_actor_idle_files": data.actor_idle_archive.size(),
			"map_scripts": data.scripts.size()}))
	print("COVERAGE_REPORT " + OUT)
	for failure: String in failures: printerr(failure)
	quit(0 if failures.is_empty() else 1)

func _edition(profile: ELProfile) -> Dictionary:
	var result := {"maps": [], "campaigns": {}, "placements": 0, "groups": {}, "variants": {}, "unresolved": {},
		"effect_files": {}, "native_effects": {}, "building_idle_archive": [], "actor_idle_archive": [], "terrain_effect_archive": [], "scripts": {}, "custom_maps_excluded": []}
	var pfx: ELArchive = profile.archives.get("pfx")
	if pfx != null:
		for path: String in pfx.entries:
			if path.begins_with("buildingspfx/") and path.ends_with("/idle.pfx"): result.building_idle_archive.append(path)
			if path.begins_with("creaturespfx/") and path.ends_with("/idle.pfx"): result.actor_idle_archive.append(path)
			if path.begins_with("terrainpfx/") and path.ends_with(".pfx"): result.terrain_effect_archive.append(path)
	result.building_idle_archive.sort()
	result.actor_idle_archive.sort()
	for id: String in ELCampaign.available(profile):
		var campaign := ELCampaign.new()
		if campaign.load_campaign(profile, id): result.campaigns[id] = campaign.scenarios
	var files: Array = profile._files.keys()
	files.sort()
	for path: String in files:
		if not path.ends_with(".map"): continue
		if path.begins_with("maps/custom/"):
			result.custom_maps_excluded.append(path)
			continue
		var id := path.trim_suffix(".map")
		var map := ELAdventureMap.new()
		if not map.load_map(profile, id):
			failures.append(profile.id + " " + id + ": " + map.error)
			continue
		var art := ELAdventureArt.new(map)
		var map_result := {"id": id, "title": map.title, "placements": map.objects.size(), "groups": {}}
		result.placements += map.objects.size()
		for raw: Dictionary in map.objects:
			var group := str(raw.group)
			_bump(result.groups, group)
			_bump(map_result.groups, group)
			var item := raw.duplicate()
			# Hidden authored rows can be revealed by scripts; include their art.
			item.visible = true
			var definition := art.resolve(item)
			if definition.is_empty() or str(definition.get("model", "")).is_empty():
				var key := group + ":" + str(item.name)
				if not result.unresolved.has(key): result.unresolved[key] = {"group": group, "name": item.name, "count": 0, "maps": []}
				var missing: Dictionary = result.unresolved[key]
				missing.count += 1
				if id not in missing.maps: missing.maps.append(id)
				continue
			var row: Dictionary = definition.get("row", {})
			var native := ELFirstMapPresentation.spec_effect(item, row) + ".pfx" if profile.id == "el1" else ELAdventureEffects.building_effect(profile, item)
			if native == ".pfx": native = ""
			if native.is_empty() and profile.id == "el2": native = ELAdventureEffects.spec_effect(profile, item)
			var idle := "BuildingsPFX/%s/Idle.pfx" % definition.model
			var actor_idle := "CreaturesPFX/%s/Idle.pfx" % definition.model
			var unit: bool = definition.get("unit", false)
			var idle_file := actor_idle if unit else idle
			if pfx == null or not pfx.has(idle_file): idle_file = ""
			var signature := [group, item.name, definition.model, definition.get("texture", ""), definition.get("secondary", ""), definition.get("wave", ""), native, idle_file]
			var key := JSON.stringify(signature)
			if not result.variants.has(key):
				result.variants[key] = {"group": group, "name": item.name, "model": definition.model, "texture": definition.get("texture", ""),
					"secondary": definition.get("secondary", ""), "wave": definition.get("wave", ""), "native_effect": native, "idle_effect": idle_file,
					"spec_kind": int(row.get("SpecEffect", 0)), "unit": unit, "count": 0, "maps": [],
					"idle_hook_eligible": (true if unit else (profile.id == "el1" or group in ELFirstMapPresentation.SOUND_GROUPS))}
			var found: Dictionary = result.variants[key]
			found.count += 1
			if id not in found.maps: found.maps.append(id)
			for effect: String in [native, idle_file]:
				if not effect.is_empty(): _effect(profile, effect, result.effect_files)
		result.maps.append(map_result)
	# Native lists include available effects not placed in the initial maps.
	var native_files := []
	if profile.id == "el1":
		for effect: String in ELFirstMapPresentation.SPEC_EFFECTS.values(): native_files.append(effect + ".pfx")
		for effect: String in ELFirstMapPresentation.SPEC_KINDS.values(): native_files.append(effect + ".pfx")
	else:
		for effect: String in ELAdventureEffects.SPEC_EFFECTS.values(): native_files.append(effect + ".pfx")
		for row: Dictionary in profile.table("AdditionalBuildings").values():
			if not str(row.get("Effect", "")).is_empty(): native_files.append(str(row.Effect))
	for i in 12: native_files.append("Intercept5x5_%02d.pfx" % i)
	for effect: String in native_files:
		result.native_effects[ELArchive.key(effect)] = true
		_effect(profile, effect, result.effect_files)
	for effect: String in result.building_idle_archive: _effect(profile, effect, result.effect_files)
	for effect: String in result.actor_idle_archive: _effect(profile, effect, result.effect_files)
	for effect: String in result.terrain_effect_archive: _effect(profile, effect, result.effect_files)
	var scripts: ELArchive = profile.archives.get("scripts")
	if scripts != null:
		for path: String in scripts.entries:
			if not path.ends_with(".sobj") or not (path.begins_with("maps/") or path.begins_with("tutorial/adventure/")): continue
			var parser := ELLuaChunk.new()
			var proto := parser.parse(scripts.read(path), path)
			if not parser.error.is_empty():
				failures.append(profile.id + " " + path + ": " + parser.error)
				continue
			var strings := {}
			_strings(proto, strings)
			var refs := []
			var light_commands := []
			for value: String in strings:
				if value.to_lower().ends_with(".pfx"):
					refs.append(value)
					_effect(profile, value, result.effect_files)
				if value in ["ExStartLight", "ExFinishLight", "StartLight", "FinishLight"]: light_commands.append(value)
			refs.sort()
			result.scripts[path] = {"effect_references": refs, "light_command_references": light_commands}
	if export_sheets:
		var folder := OUT.get_base_dir().path_join("effect-source-sheets/" + profile.id)
		DirAccess.make_dir_recursive_absolute(folder)
		var sheets := {}
		for info: Dictionary in result.effect_files.values():
			if not info.get("exists", false) or not info.has("texture"): continue
			var name := str(info.texture).trim_suffix(".bmp").trim_suffix(".BMP")
			var key := ELArchive.key(name)
			if sheets.has(key): continue
			var texture := profile.texture("Effects/" + name)
			if texture == null:
				sheets[key] = {"error": "texture unavailable"}
				continue
			var image := ELTexture.uncompressed(texture.get_image())
			if image == null: continue
			var path := folder.path_join(key.replace("/", "-") + ".png")
			image.save_png(path)
			sheets[key] = {"path": path, "size": [image.get_width(), image.get_height()]}
		result.sheet_exports = sheets
	return result

func _bump(values: Dictionary, key: String) -> void: values[key] = int(values.get(key, 0)) + 1

func _strings(proto: Dictionary, target: Dictionary) -> void:
	for value: String in proto.get("strings", []): target[value] = true
	for child: Dictionary in proto.get("children", []): _strings(child, target)

func _effect(profile: ELProfile, path: String, files: Dictionary) -> void:
	var key := ELArchive.key(path)
	if files.has(key): return
	var archive: ELArchive = profile.archives.get("pfx")
	if archive == null or not archive.has(key):
		files[key] = {"exists": false}
		return
	# Skip the particle payload; only authored metadata is needed for coverage.
	var bytes := archive.read(key)
	if bytes.size() < 8:
		files[key] = {"exists": true, "error": "short file"}
		return
	var packed := bytes.decode_u32(0) == ELParticleFile.PACKED_MAGIC
	var width := 2 if packed else 4
	var frames := bytes.decode_u16(4) if packed else bytes.decode_u32(4)
	var at := 4 + width
	var max_count := 0
	var cell_counts := {}
	for frame in frames:
		if at + width > bytes.size(): break
		var count := bytes.decode_u16(at) if packed else bytes.decode_u32(at)
		max_count = maxi(max_count, count)
		# Only the authored atlas indices, not decoded particle buffers. This
		# distinguishes the flame cells from smoke sharing the same sheet.
		var cell_at := at + width + count * (8 if packed else 20)
		for i in count:
			var cell := str(bytes.decode_u16(cell_at + i * 2))
			cell_counts[cell] = int(cell_counts.get(cell, 0)) + 1
		at += width + count * (14 if packed else 26)
	var length_width := 4 if packed else 2
	if at + length_width > bytes.size():
		files[key] = {"exists": true, "error": "invalid frame bounds"}
		return
	var length := bytes.decode_u32(at) if packed else bytes.decode_u16(at)
	at += length_width
	if at + length + (15 if packed else 18) > bytes.size():
		files[key] = {"exists": true, "error": "invalid metadata bounds"}
		return
	var texture := bytes.slice(at, at + length).get_string_from_ascii()
	at += length
	files[key] = {"exists": true, "frames": frames, "max_particles": max_count, "texture": texture,
		"columns": bytes.decode_u32(at), "rows": bytes.decode_u32(at + 4), "used_cell_sample_counts": cell_counts,
		"additive": bytes.decode_u16(at + 8) == 1, "loop_end": bytes.decode_u32(at + (11 if packed else 14)),
		"terrain_family": ELSecondAmbience.is_terrain_effect(key), "reflective_weather": key in ELAdventureEffects.REFLECTIVE_WEATHER or key in ELAdventureEffects.RAIN_FILES}
