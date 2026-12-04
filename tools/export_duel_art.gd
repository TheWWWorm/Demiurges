extends SceneTree
## Writes the Etherlords II art a standalone duel board needs:
##   <out>/heroes/face_NNN.png  the 100x70 hero portraits the playable
##     factions' hero templates use, with heroes/heroes.json
##     {factions: {Red: {hero, face, faces: [...]}}, templates: {code: face}};
##   <out>/ui/combatsymbols.png  the battle's status icons;
##   <out>/ui/spells_NN.png  the spell icon sheets (5 x 5 cells of 50 px,
##     column-major), with ui/icons.json {code: icon index} for every card;
##   <out>/ui/<sheet>.png  the sheets the combat screen's panel is cut from,
##     with ui/combat_layout.json {controls: [...], parts: [...]}: the
##     combat screen's controls and the pieces drawn for them (CutParts).
##
##   godot --headless --path game --script ../tools/export_duel_art.gd -- \
##       --out=<folder> [--el2=<game folder>]

func _arg(name: String, fallback: String) -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--" + name + "="): return arg.substr(name.length() + 3)
	return fallback

func _initialize() -> void:
	var folder := _arg("el2", "")
	if folder.is_empty() and FileAccess.file_exists("user://profiles.json"):
		var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json"))
		if saved is Dictionary: folder = String(saved.get("el2", ""))
	var profile := ELProfile.new()
	var out := _arg("out", "")
	if folder.is_empty() or not profile.mount("el2", folder) or out.is_empty():
		printerr("Pass --out=<folder> and --el2=<Etherlords II folder>")
		quit(1)
		return
	var symbols := profile.texture("Interface/combatsymbols")
	if symbols != null:
		DirAccess.make_dir_recursive_absolute(out.path_join("ui"))
		var sheet := symbols.get_image()
		if sheet.is_compressed(): sheet.decompress()
		sheet.save_png(out.path_join("ui/combatsymbols.png"))
	_interface(profile, out.path_join("ui"))
	out = out.path_join("heroes")
	DirAccess.make_dir_recursive_absolute(out)
	var table := profile.table("HeroTemplates")
	var factions := {}
	var templates := {}
	var written := {}
	for faction: String in ELCatalog.FACTIONS:
		var hero := ELDuelPresets.default_template(profile, faction)
		var faces: Array = []
		var default_face := int(table.get(hero, {}).get("Face", -1))
		if default_face >= 0: faces.append(default_face)
		for code: String in table:
			var row: Dictionary = table[code]
			if String(row.get("Color", "")) != faction: continue
			var face := int(row.get("Face", -1))
			# Each faction's own portraits sit in one run of 18 faces (three
			# atlases) from face 24 on; skip campaign spirits and bosses.
			if face < 24 or default_face < 24 or (face - 24) / 18 != (default_face - 24) / 18: continue
			templates[code] = face
			if not faces.has(face): faces.append(face)
		var kept: Array = []
		for face: int in faces:
			if not written.has(face): written[face] = _write(profile, face, out)
			if written[face]: kept.append(face)
		factions[faction] = {"hero": hero, "face": default_face, "faces": kept}
	var file := FileAccess.open(out.path_join("heroes.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify({"factions": factions, "templates": templates}, "\t"))
	file.close()
	print("Wrote %d portraits" % written.values().count(true))
	quit()

func _write(profile: ELProfile, face: int, out: String) -> bool:
	var atlas := profile.texture("Interface/heroes/photo_%02d" % (face / 6 + 1))
	if atlas == null: return false
	var image := atlas.get_image()
	if image == null: return false
	if image.is_compressed(): image.decompress()
	var region := Rect2i(((face % 6) / 3) * 100, (face % 3) * 70, 100, 70)
	if not Rect2i(Vector2i.ZERO, image.get_size()).encloses(region): return false
	return image.get_region(region).save_png(out.path_join("face_%03d.png" % face)) == OK

func _save(texture: Texture2D, path: String) -> bool:
	if texture == null: return false
	var image := texture.get_image()
	if image == null: return false
	if image.is_compressed(): image.decompress()
	return image.save_png(path) == OK

func _interface(profile: ELProfile, out: String) -> void:
	DirAccess.make_dir_recursive_absolute(out)
	var icons := {}
	var highest := 0
	for code: String in profile.table("CombatSpells"):
		var index := int(profile.table("CombatSpells")[code].get("Icon", 0))
		icons[code] = index
		highest = maxi(highest, index)
	for sheet in highest / 25 + 1:
		_save(profile.texture("Interface/Spells/icon_%02d" % (sheet + 1)), out.path_join("spells_%02d.png" % (sheet + 1)))
	var file := FileAccess.open(out.path_join("icons.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(icons))
	file.close()
	var paths := {}
	for definition: Dictionary in profile.table("InterfaceTextures").values():
		paths[definition.get("Name", "")] = "Interface/" + str(definition.get("Path", ""))
	var controls: Array = []
	var names := {"CombatScreen": true}
	for definition: Dictionary in profile.table("Controls").values():
		if definition.get("Parent", "") != "CombatScreen": continue
		controls.append(definition)
		names[definition.get("Name", "")] = true
	var parts: Array = []
	var sheets := {}
	for definition: Dictionary in profile.table("CutParts").values():
		if not names.has(definition.get("Ctrl", "")) or "Res3" in str(definition.get("Msk", "")): continue
		parts.append(definition)
		sheets[definition.get("Txt", "")] = true
	for sheet: String in sheets:
		_save(profile.texture(paths.get(sheet, "")), out.path_join(sheet.to_lower() + ".png"))
	file = FileAccess.open(out.path_join("combat_layout.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify({"controls": controls, "parts": parts}))
	file.close()
