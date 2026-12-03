extends SceneTree
## Read-only source-cell evidence for the installed EL2 object particle files.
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
	var records := []
	for effect: Dictionary in inventory.effects:
		var file := ELAdventureEffects.particle_file(profile, effect.id)
		if file == null or not file.error.is_empty(): continue
		var cells := {}
		for i in file.sizes.size():
			if file.alpha[i] == 0 or absf(file.sizes[i]) < 0.00001: continue
			var cell := file.cells.decode_u16(i * 2)
			if not cells.has(cell): cells[cell] = {"cell": cell, "samples": 0, "alpha_sum": 0, "rgb_sum": [0, 0, 0], "max_size": 0.0}
			var row: Dictionary = cells[cell]
			row.samples += 1
			row.alpha_sum += int(file.alpha[i])
			row.max_size = maxf(row.max_size, absf(file.sizes[i]))
			for channel in 3: row.rgb_sum[channel] += int(file.rgb[i * 3 + channel])
		var keys: Array = cells.keys()
		keys.sort()
		var ordered := []
		for key: int in keys: ordered.append(cells[key])
		var source_mask := ELAdventureEffects.particle_glow_mask(file)
		var admitted := []
		for key: int in keys:
			if source_mask < 0 or source_mask & (1 << key): admitted.append(key)
		if ELSecondAmbience.is_terrain_effect(effect.id) and effect.id != "terrainpfx/dotsoflight.pfx": admitted = []
		records.append({"id": effect.id, "texture_id": effect.get("texture_id", ""), "texture": file.texture, "grid": [file.columns, file.rows], "additive": file.additive, "used_cells": ordered, "production_source_mask": source_mask, "production_emitting_used_cells": admitted})
	var report := {"edition": "el2", "cell_convention": "Native particle cell indexes count left-to-right from bottom image row; shader flips atlas Y. Samples include visible particles across every authored frame.", "effects": records}
	# Green nodes deliberately reuse the red PFX with a different sheet; an
	# inventory based only on the PFX texture field would miss this real skin.
	var overrides := []
	for requested: String in ["Effects/ManaGreen"]:
		var texture := profile.texture(requested)
		if texture == null: continue
		for candidate: Array in profile._texture_candidates(ELArchive.key(requested) + ".mmp"):
			var archive: ELArchive = profile.archives.get(candidate[0])
			if archive == null or not archive.has(candidate[1]): continue
			var id := (str(candidate[0]) + "/" + str(candidate[1])).sha256_text().left(16)
			var image := ELTexture.uncompressed(texture.get_image())
			image = image.duplicate()
			image.clear_mipmaps()
			image.convert(Image.FORMAT_RGBA8)
			var path := output.path_join("el2-textures/" + id + ".png")
			image.save_png(path)
			overrides.append({"id": id, "requested": [requested], "resolved": candidate[1], "archive": candidate[0], "preview": path, "size": [image.get_width(), image.get_height()], "kinds": ["effect"], "runtime_override": "Green mana node: ManaNodeRed.pfx + ManaGreen atlas"})
			break
	report.texture_overrides = overrides
	var destination := FileAccess.open(output.path_join("el2-effect-cell-usage.json"), FileAccess.WRITE)
	destination.store_string(JSON.stringify(report, "\t"))
	destination.close()
	if profile.metal_masks != null: profile.metal_masks.stop()
	print("EL2 EFFECT CELL AUDIT: %d files" % records.size())
	quit()
