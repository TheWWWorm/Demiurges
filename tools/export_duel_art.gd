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
##     combat screen's controls and the pieces drawn for them (CutParts);
##   <out>/ui/editor_layout.json  the same for the deck editor (EditPresetA6);
##   <out>/ui/duel_layout.json  the same for the Duel screen, with
##     ui/duels_panel_6.png (its deck list's race tiles) and
##     ui/duel_backdrop.webp (the main-menu picture in the 16:9 frame);
##   <out>/ui/tooltip_frame.png  the battle tooltips' frame (Interface/black/ToolTip,
##     the square the map tooltips cut: a 5-pixel border round a fill);
##   <out>/ui/caption_oval.png  the 1024 panel's phase caption oval.
##   <out>/ui/list_veil.png, list_hover.png, list_digits.png  the combat
##     lists' disabled veil, hover border and charge digits (ELListLook).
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
	for screen: Array in [["CombatScreen", "combat_layout.json"], ["EditPresetA6", "editor_layout.json"], ["Duel", "duel_layout.json"]]:
		_screen_layout(profile, paths, screen[0], out.path_join(screen[1]), out)
	_save_region(profile.texture("Interface/black/ToolTip"), Rect2i(196, 196, 60, 60), out.path_join("tooltip_frame.png"))
	_save_region(profile.texture(paths.get("COMBAT_PANEL_2", "")), Rect2i(0, 0, 241, 65), out.path_join("caption_oval.png"))
	# The combat lists' item look (ELListLook): the disabled veil, the hover
	# border and the charge digits ("-./0123456789", 10 px cells).
	_save_region(profile.texture(paths.get("SYMBOLS", "")), Rect2i(ELListLook.VEIL), out.path_join("list_veil.png"))
	_save_region(profile.texture(paths.get("ADV_SCREEN_2", "")), Rect2i(ELListLook.HOVER), out.path_join("list_hover.png"))
	_save_region(profile.texture(paths.get("ADV_SCREEN_2", "")), Rect2i(0, 246, 130, 10), out.path_join("list_digits.png"))
	# The Duel screen's deck list race tiles and sort icons (ELDuelScreen.RACE_TILES).
	_save(profile.texture(paths.get("DUELS_PANEL_6", "")), out.path_join("duels_panel_6.png"))
	_duel_backdrop(profile, paths, out)

## Writes a screen's controls (the screen itself and everything under it) and
## the pieces drawn for them (CutParts, less the 1600 layout's), with the
## sheets those pieces are cut from.
func _screen_layout(profile: ELProfile, paths: Dictionary, screen: String, path: String, out: String) -> void:
	var controls: Array = []
	var names := {screen: true}
	var found := true
	while found:
		found = false
		for definition: Dictionary in profile.table("Controls").values():
			var name := String(definition.get("Name", ""))
			if names.has(name) or not names.has(definition.get("Parent", "")): continue
			controls.append(definition)
			names[name] = true
			found = true
	for definition: Dictionary in profile.table("Controls").values():
		if definition.get("Name", "") == screen: controls.push_front(definition)
	var parts: Array = []
	var sheets := {}
	for definition: Dictionary in profile.table("CutParts").values():
		if not names.has(definition.get("Ctrl", "")) or "Res3" in str(definition.get("Msk", "")): continue
		parts.append(definition)
		sheets[definition.get("Txt", "")] = true
	for sheet: String in sheets:
		if not FileAccess.file_exists(out.path_join(sheet.to_lower() + ".png")):
			_save(profile.texture(paths.get(sheet, "")), out.path_join(sheet.to_lower() + ".png"))
	# The captions in the mounted game's language, and its resource names.
	var texts := {}
	for definition: Dictionary in controls:
		var key := String(definition.get("Text", ""))
		if not key.is_empty() and key != "None": texts[key] = profile.text(key)
	for index in 3: texts["T_RESOURCE_NAME_%d" % (index + 1)] = profile.text("T_RESOURCE_NAME_%d" % (index + 1))
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"controls": controls, "parts": parts, "texts": texts}))
	file.close()

## The Duel screen's backdrop: the 1024 main-menu picture (the screen's Res2
## pieces, placed round the 800 panel) inside the remake's 16:9 frame.
func _duel_backdrop(profile: ELProfile, paths: Dictionary, out: String) -> void:
	var frame_texture: Texture2D = load(ELFrontMenu.WIDE_FRAMES.el2)
	if frame_texture == null: return
	var frame := frame_texture.get_image()
	if frame.is_compressed(): frame.decompress()
	frame.convert(Image.FORMAT_RGBA8)
	var image := Image.create(frame.get_width(), frame.get_height(), false, Image.FORMAT_RGBA8)
	image.fill(Color.BLACK)
	# The 800 layout's origin on the 1024 picture, and the picture's on the frame.
	var origin := Vector2i((frame.get_width() - 1024) / 2 + 112, (frame.get_height() - 768) / 2 + 84)
	for definition: Dictionary in profile.table("CutParts").values():
		if definition.get("Ctrl", "") != "Duel" or str(definition.get("Msk", "")) != "Res2": continue
		var texture := profile.texture(paths.get(definition.get("Txt", ""), ""))
		if texture == null: continue
		var sheet := texture.get_image()
		if sheet.is_compressed(): sheet.decompress()
		sheet.convert(Image.FORMAT_RGBA8)
		var piece := sheet.get_region(Rect2i(int(definition.TxtL), int(definition.TxtT), int(definition.TxtW), int(definition.TxtH)))
		if piece.get_size() != Vector2i(int(definition.ScrW), int(definition.ScrH)): piece.resize(int(definition.ScrW), int(definition.ScrH))
		image.blend_rect(piece, Rect2i(Vector2i.ZERO, piece.get_size()), origin + Vector2i(int(definition.ScrL), int(definition.ScrT)))
	image.blend_rect(frame, Rect2i(Vector2i.ZERO, frame.get_size()), Vector2i.ZERO)
	image.save_webp(out.path_join("duel_backdrop.webp"), true, 0.85)

func _save_region(texture: Texture2D, region: Rect2i, path: String) -> void:
	if texture == null: return
	var image := texture.get_image()
	if image == null: return
	if image.is_compressed(): image.decompress()
	image.get_region(region).save_png(path)
