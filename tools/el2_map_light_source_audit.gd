extends SceneTree
## Read-only installed-asset inventory. Exports every map-definition variant,
## each model part/material/UV range, all referenced atlases and map placements.
## Classification is completed by visual review of the exported source art.
const OBJECT_TABLES := ["AdditionalBuildings", "Buildings", "TerrObj", "ResourceMine", "ResourceCut", "ManaNodes", "Artefacts", "GlobalSpellCut", "NewBuildings"]
const UNIT_TABLES := ["Shapes", "HeroTemplates"]
const GROUP_TABLES := {"terrain_objects": "TerrObj", "mines": "ResourceMine", "mana_nodes": "ManaNodes", "resource_cuts": "ResourceCut", "artefacts": "Artefacts", "global_spells": "GlobalSpellCut", "laboratories": "NewBuildings", "factories": "NewBuildings", "additional_buildings": "AdditionalBuildings", "buildings": "Buildings", "forts": "Buildings"}
var output := ProjectSettings.globalize_path("res://../build/map-light-source-audit")
var profile: ELProfile
var definitions: Array = []
var variants: Dictionary = {}
var textures: Dictionary = {}
var effects: Dictionary = {}
var rows_by_identity: Dictionary = {}
var map_records: Array = []
var unresolved: Array = []
var placement_count := 0

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var installed := "c:/program files (x86)/steam/steamapps/common/Etherlords II"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--output="): output = arg.trim_prefix("--output=")
		if arg.begins_with("--el2="): installed = arg.trim_prefix("--el2=")
	DirAccess.make_dir_recursive_absolute(output.path_join("el2-textures"))
	profile = ELProfile.new()
	if not profile.mount("el2", installed):
		printerr(profile.error)
		quit(1)
		return
	var tables := []
	for table: String in OBJECT_TABLES + UNIT_TABLES:
		var source := profile.table(table)
		tables.append({"table": table, "definition_rows": source.size()})
		for key: String in source:
			var row: Variant = source[key]
			var definition := {"id": table + "/" + key, "table": table, "key": key, "type": "unit" if table in UNIT_TABLES else "object", "variants": [], "map_usage_count": 0, "source_row": row, "effects": []}
			definitions.append(definition)
			if row is not Dictionary:
				definition.coverage_status = "non_dictionary_row"
				continue
			rows_by_identity[JSON.stringify(row)] = definition
			if table in UNIT_TABLES:
				_add_row_variant(definition, row, true, false)
				if not str(row.get("CorpseMod", "")).is_empty(): _add_row_variant(definition, row, true, true)
			else: _add_row_variant(definition, row, false, false)
			definition.coverage_status = "recorded" if not definition.variants.is_empty() else "no_map_model"
			if not str(row.get("Effect", "")).is_empty(): definition.effects.append(_effect(str(row.Effect), "building_effect", 0))
			var kind := int(row.get("SpecEffect", 0))
			if ELAdventureEffects.SPEC_EFFECTS.has(kind): definition.effects.append(_effect(str(ELAdventureEffects.SPEC_EFFECTS[kind]) + ".pfx", "spec_effect", kind))
	# Runtime boat and corpse variants do not have standalone registry rows.
	for model: String in ["he551", "tebuad552"]:
		_add_variant({"model": model, "texture": "Heroes/Boat00", "secondary": "", "wave": "", "unit": true}, "runtime/ship", "unit")
	_scan_maps()
	var index := 0
	for variant: Dictionary in variants.values():
		_decode_variant(variant)
		index += 1
		if index % 50 == 0: print("EL2 AUDIT: decoded %d/%d variants" % [index, variants.size()])
	var decoded := 0
	var failed := 0
	var parts := 0
	for variant: Dictionary in variants.values():
		if variant.get("decoded", false): decoded += 1
		else: failed += 1
		parts += variant.get("parts", []).size()
	var report := {"schema_version": 1, "edition": "el2", "source": {"installation": profile.root, "archive_layers": profile.mounted_layers, "renderer": "headless asset decode", "runtime_definition_resolver": "ELAdventureArt.resolve", "note": "All object tables and map actor/corpse variants are included; battle-only creature models are outside map scope."},
		"coverage": {"tables": tables, "definition_rows": definitions.size(), "map_files": map_records.size(), "map_object_rows": placement_count, "unique_render_variants": variants.size(), "decoded_variants": decoded, "failed_variants": failed, "material_parts": parts, "unique_texture_exports": textures.size(), "unresolved_map_rows": unresolved.size()},
		"source_tables": OBJECT_TABLES + UNIT_TABLES, "definitions": definitions, "variants": variants.values(), "textures": textures.values(), "effects": effects.values(), "maps": map_records,
		"placement_records": output.path_join("el2-map-placements.jsonl"), "unresolved": unresolved, "classification_status": "awaiting visual review", "confirmed_missing": [], "uncertain": []}
	_save("el2-inventory.json", report)
	print("EL2 AUDIT COMPLETE: " + JSON.stringify(report.coverage))
	if profile.metal_masks != null: profile.metal_masks.stop()
	quit()

func _add_row_variant(definition: Dictionary, row: Dictionary, unit: bool, corpse: bool) -> void:
	var model := str(row.get("AdvMod", row.get("Model", ""))) if unit else str(row.get("Model", ""))
	var primary := str(row.get("AdvTex1", row.get("Texture", ""))) if unit else str(row.get("TextureName", row.get("Texture", "")))
	var secondary := str(row.get("AdvTex2", row.get("SecondaryTexture", ""))) if unit else str(row.get("SecTexture", ""))
	if corpse:
		model = str(row.get("CorpseMod", model))
		primary = str(row.get("CorpseTex1", primary)) if not str(row.get("CorpseTex1", "")).is_empty() else primary
		secondary = str(row.get("CorpseTex2", secondary)) if not str(row.get("CorpseTex2", "")).is_empty() else secondary
	if model.is_empty(): return
	var folder := ("Heroes/" if model.to_lower().begins_with("he") else "Creatures/") if unit else "TerrainObjects/"
	var wave := ELAdventureArt.animated_texture(row)
	var art := {"model": model, "texture": folder + primary, "secondary": folder + secondary if not secondary.is_empty() else "", "wave": folder + wave if not wave.is_empty() else "", "unit": unit}
	var id := _add_variant(art, definition.id, "unit" if unit else "object")
	if not id in definition.variants: definition.variants.append(id)

func _add_variant(art: Dictionary, definition_id: String, kind: String) -> String:
	var identity := "%s|%s|%s|%s|%s" % [ELArchive.key(str(art.model)), ELArchive.key(str(art.texture)), ELArchive.key(str(art.get("secondary", ""))), ELArchive.key(str(art.get("wave", ""))), art.get("unit", false)]
	var id := identity.sha256_text().left(16)
	if not variants.has(id): variants[id] = {"id": id, "art_key": identity, "model": str(art.model), "texture": str(art.texture), "secondary": str(art.get("secondary", "")), "wave": str(art.get("wave", "")), "unit": bool(art.get("unit", false)), "kind": kind, "definitions": [], "map_usage_count": 0, "maps": [], "parts": [], "effects": []}
	if not definition_id.is_empty() and not definition_id in variants[id].definitions: variants[id].definitions.append(definition_id)
	return id

func _scan_maps() -> void:
	var placement_file := FileAccess.open(output.path_join("el2-map-placements.jsonl"), FileAccess.WRITE)
	var files := {}
	for key: String in profile._files:
		if key.ends_with(".map"): files.get_or_add(str(profile._files[key]).to_lower(), []).append(key)
	for file: String in files:
		var aliases: Array = files[file]
		var map_id := str(aliases[0]).trim_suffix(".map")
		var map := ELAdventureMap.new()
		var record := {"id": map_id, "file": file, "aliases": aliases, "loaded": map.load_map(profile, map_id), "objects": 0, "resolved": 0, "unresolved": 0}
		map_records.append(record)
		if not record.loaded:
			record.error = map.error
			continue
		var art := ELAdventureArt.new(map)
		for object: Dictionary in map.objects:
			record.objects += 1
			placement_count += 1
			var shown := object.duplicate()
			shown.visible = true
			var render := art.resolve(shown)
			var placement := {"map": map_id, "group": object.group, "name": object.name, "id": object.id, "permanent_id": object.permanent_id, "x": object.x, "y": object.y, "initially_hidden": not ELXml.child(object.node, "hidden").is_empty(), "variant": "", "definition": ""}
			if render.is_empty() or render.get("hidden", false):
				record.unresolved += 1
				unresolved.append(placement)
			else:
				record.resolved += 1
				var definition: Dictionary = rows_by_identity.get(JSON.stringify(render.row), {})
				var definition_id: String = definition.get("id", "")
				var id := _add_variant(render, definition_id, "unit" if render.unit else "object")
				variants[id].map_usage_count += 1
				if not map_id in variants[id].maps: variants[id].maps.append(map_id)
				if not definition.is_empty():
					definition.map_usage_count += 1
					if not id in definition.variants: definition.variants.append(id)
				placement.variant = id
				placement.definition = definition_id
			placement_file.store_line(JSON.stringify(placement))
		if map_records.size() % 10 == 0: print("EL2 AUDIT: scanned %d maps / %d object rows" % [map_records.size(), placement_count])
	placement_file.close()

func _decode_variant(variant: Dictionary) -> void:
	var model := ELModel.new()
	model.idle_specials = false
	variant.decoded = model.build(profile, variant.model, variant.texture, variant.secondary, variant.wave)
	if not variant.decoded:
		variant.error = model.error
		model.free()
		return
	model.set_process(false)
	var wave_found := not str(variant.wave).is_empty() and profile.texture(variant.wave) != null
	for name: String in model.parts:
		var part: MeshInstance3D = model.parts[name]
		if part.mesh == null or name in ELModel.EFFECT_ANCHORS: continue
		var figure: Dictionary = model.figures.get(name, {})
		var material := part.material_override as StandardMaterial3D
		var slot := int(figure.get("texture_slot", 0))
		var texture_name := str(variant.wave) if wave_found and slot != 2 else (str(variant.secondary) if slot == 2 and not str(variant.secondary).is_empty() else str(variant.texture))
		var tex := _texture(texture_name, "unit" if variant.unit else "object")
		var uv := PackedVector2Array()
		if not figure.is_empty(): uv = figure.arrays[Mesh.ARRAY_TEX_UV]
		var low := Vector2(INF, INF)
		var high := Vector2(-INF, -INF)
		for point: Vector2 in uv:
			low = low.min(point)
			high = high.max(point)
		var windows := ELAdventureObjectLights.window_regions("el2", variant.model, name, texture_name)
		var whole := ELAdventureObjectLights.animated_source(variant.model, name, variant.wave)
		var handled := []
		for region: Rect2 in windows: handled.append({"kind": "window", "uv": [region.position.x, region.position.y, region.size.x, region.size.y]})
		if whole: handled.append({"kind": "whole_animated_part"})
		var bounds := part.transform * part.get_aabb()
		var record := {"name": name, "material_id": int(figure.get("material_id", -1)), "texture_slot": slot,
			"authored_fullbright": material != null and material.has_meta(ELFigure.AUTHORED_FULLBRIGHT), "shading_mode": material.shading_mode if material != null else -1,
			"blend": material.blend_mode if material != null else -1, "transparency": material.transparency if material != null else -1,
			"emission": material != null and material.emission_enabled, "water_surface": material != null and material.has_meta("water_surface"),
			"texture": texture_name, "texture_id": tex.get("id", ""), "texture_resolved": tex.get("resolved", ""), "texture_valid": material != null and material.albedo_texture != null,
			"uv_bounds": [low.x, low.y, high.x, high.y] if low.is_finite() else [], "vertices": int(figure.get("vertices", 0)), "triangles": int(figure.get("triangles", 0)),
			"model_bounds": [bounds.position.x, bounds.position.y, bounds.position.z, bounds.size.x, bounds.size.y, bounds.size.z],
			"handled_sources": handled, "source_class": "already_handled" if not handled.is_empty() else "uncertain", "source_evidence": "Pending complete atlas visual review; native Magic alone is not emission evidence.", "preview": tex.get("preview", "")}
		variant.parts.append(record)
	for family: String in ["BuildingsPFX", "CreaturesPFX", "HeroesPFX"]:
		var file := "%s/%s/Idle.pfx" % [family, variant.model]
		if profile.archives.pfx.has(ELArchive.key(file)): variant.effects.append(_effect(file, "figure_idle", 0))
	model.free()

func _texture(name: String, kind: String) -> Dictionary:
	if name.is_empty(): return {}
	var key := ELArchive.key(name)
	var resolved := ""
	var archive := ""
	for candidate: Array in profile._texture_candidates(key if key.ends_with(".mmp") else key + ".mmp"):
		var source: ELArchive = profile.archives.get(candidate[0])
		if source != null and source.has(candidate[1]):
			resolved = candidate[1]
			archive = candidate[0]
			break
	var id := (archive + "/" + resolved).sha256_text().left(16) if not resolved.is_empty() else key.sha256_text().left(16)
	if textures.has(id):
		if not name in textures[id].requested: textures[id].requested.append(name)
		if not kind in textures[id].kinds: textures[id].kinds.append(kind)
		return textures[id]
	var record := {"id": id, "requested": [name], "resolved": resolved, "archive": archive, "kinds": [kind], "preview": "", "source_class": "uncertain", "visual_review": "pending"}
	textures[id] = record
	var texture := profile.texture(name)
	if texture == null:
		record.error = "Texture absent from installed archive candidates"
		return record
	var image := ELTexture.uncompressed(texture.get_image())
	if image == null:
		record.error = "Texture decode failed"
		return record
	image = image.duplicate()
	image.clear_mipmaps()
	image.convert(Image.FORMAT_RGBA8)
	var path := output.path_join("el2-textures/" + id + ".png")
	image.save_png(path)
	record.preview = path
	record.size = [image.get_width(), image.get_height()]
	return record

func _effect(path: String, reason: String, spec_kind: int) -> String:
	var key := ELArchive.key(path)
	if effects.has(key): return key
	var file := ELAdventureEffects.particle_file(profile, path)
	var record := {"id": key, "reason": reason, "spec_kind": spec_kind, "decoded": file != null and file.error.is_empty(), "source_class": "uncertain", "source_evidence": "Pending source-atlas visual review"}
	effects[key] = record
	if not record.decoded: return key
	var texture := _texture("Effects/" + file.texture.get_basename(), "effect")
	record.merge({"additive": file.additive, "frames": file.frames, "loop_end": file.loop_end, "texture": "Effects/" + file.texture, "texture_id": texture.get("id", ""), "preview": texture.get("preview", ""), "grid": [file.columns, file.rows],
		"already_has_authored_lamp": ELAdventureEffects.SPEC_LIGHTS.has(spec_kind), "pt_particle_glow": file.additive, "raster_particle_glow": file.additive and reason == "figure_idle"})
	return key

func _save(name: String, value: Variant) -> void:
	var file := FileAccess.open(output.path_join(name), FileAccess.WRITE)
	file.store_string(JSON.stringify(value, "\t"))
