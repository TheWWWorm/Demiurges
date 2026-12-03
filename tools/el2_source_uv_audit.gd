extends SceneTree
## Verify visually confirmed atlas details are actually sampled by mesh triangles.
var output := ProjectSettings.globalize_path("res://../build/map-light-source-audit")
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--output="): output = arg.trim_prefix("--output=")
	var inventory: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(output.path_join("el2-inventory.json")))
	var profile := ELProfile.new()
	if not profile.mount("el2", str(inventory.source.installation)):
		printerr(profile.error)
		quit(1)
		return
	var groups := {}
	var variants := {}
	var auxiliary := []
	for variant: Dictionary in inventory.variants: variants[variant.id] = variant
	for variant: Dictionary in inventory.variants:
		if str(variant.wave).is_empty(): continue
		auxiliary.append({"variant": variant.id, "model": variant.model, "wave": variant.wave, "resolved": profile.texture(str(variant.wave)) != null})
	for file: String in ["el2-confirmed-sources.json", "el2-confirmed-additional-sources.json", "el2-source-reach-candidates.json", "el2-actor-confirmed-sources.json"]:
		if not FileAccess.file_exists(output.path_join(file)): continue
		var registry: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(output.path_join(file)))
		for record: Dictionary in registry.sources:
			var entry := record.duplicate(true)
			entry.registry = file
			groups.get_or_add(str(record.variants[0]), []).append(entry)
	var results := []
	for id: String in groups:
		var variant: Dictionary = variants[id]
		var model := ELModel.new()
		model.idle_specials = false
		if not model.build(profile, variant.model, variant.texture, variant.secondary, variant.wave):
			printerr(model.error)
			quit(1)
			return
		for record: Dictionary in groups[id]:
			var part := model.parts.get(str(record.part)) as MeshInstance3D
			var image := Image.load_from_file(str(record.preview))
			var uv_low := Vector2(INF, INF)
			var uv_high := Vector2(-INF, -INF)
			var arrays: Array = part.mesh.get_meta("source_arrays", [])
			for point: Vector2 in arrays[Mesh.ARRAY_TEX_UV]:
				uv_low = uv_low.min(point)
				uv_high = uv_high.max(point)
			var samples := 0
			var hits := 0
			var positions: Array[Vector3] = []
			var per_rect := []
			for rectangle: Array in record.pixel_rectangles_xywh:
				var rect_hits := 0
				# Whole animated sheets may be sampled through one narrow atlas
				# cell. Place the grid within this part's UV bounds, otherwise a
				# coarse whole-sheet grid can miss every actual mesh texel.
				var low := Vector2i(maxi(int(rectangle[0]), floori(uv_low.x * image.get_width())), maxi(int(rectangle[1]), floori(uv_low.y * image.get_height())))
				var high := Vector2i(mini(int(rectangle[0] + rectangle[2]), ceili(uv_high.x * image.get_width())), mini(int(rectangle[1] + rectangle[3]), ceili(uv_high.y * image.get_height())))
				var step := maxi(1, mini(high.x - low.x, high.y - low.y) / 12)
				for y in range(low.y, high.y, step):
					for x in range(low.x, high.x, step):
						if x < 0 or y < 0 or x >= image.get_width() or y >= image.get_height(): continue
						var mode := str(record.recommended_mask_mode)
						if mode == "brightness": mode = "bright"
						if ELAdventureObjectLights.source_amount(image.get_pixel(x, y), mode) < 0.2: continue
						samples += 1
						var uv := (Vector2(x, y) + Vector2.ONE * 0.5) / Vector2(image.get_size())
						var mapped := ELAdventureObjectLights._source_points(part, uv)
						if mapped.is_empty(): continue
						hits += 1
						rect_hits += 1
						for point: Vector3 in mapped:
							if positions.size() < 12 and positions.all(func(other: Vector3) -> bool: return other.distance_squared_to(point) > 0.25): positions.append(point)
				per_rect.append({"rectangle": rectangle, "mapped_bright_samples": rect_hits})
			record.uv_status = "confirmed" if hits > 0 else "source_pixels_not_sampled_by_part"
			record.bright_samples = samples
			record.mapped_bright_samples = hits
			record.rectangles = per_rect
			record.example_local_positions = []
			for point: Vector3 in positions: record.example_local_positions.append([point.x, point.y, point.z])
			results.append(record)
		model.free()
	var file := FileAccess.open(output.path_join("el2-source-uv-evidence.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify({"edition": "el2", "method": "Sample visible source-coloured pixels inside annotated rectangles and barycentrically map them through actual part UV triangles, using the production source-points helper.", "sources": results, "auxiliary_texture_references": auxiliary}, "\t"))
	file.close()
	if profile.metal_masks != null: profile.metal_masks.stop()
	var confirmed := results.filter(func(entry: Dictionary) -> bool: return entry.mapped_bright_samples > 0).size()
	print("EL2 SOURCE UV AUDIT: %d/%d annotated model/part/texture sources map to bright source pixels" % [confirmed, results.size()])
	quit()
