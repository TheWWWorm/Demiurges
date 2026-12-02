extends SceneTree
## Export the first game's original 50 x 50 spell icons for the research tree.
## Runs headless; no model rendering or changes to the installed game.
## godot --headless --path game --script /abs/tools/export_research_icons.gd --
##   --wiki-el1=/path/to/Etherlords --wiki-images=/abs/wiki/catalog/images

func _arg(name: String) -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--%s=" % name): return argument.get_slice("=", 1)
	return ""

func _fail(message: String) -> void:
	printerr("research icons: ", message)
	quit(1)

func _initialize() -> void:
	var folder := _arg("wiki-el1")
	var output := _arg("wiki-images")
	if folder.is_empty() or output.is_empty():
		_fail("pass --wiki-el1 and --wiki-images")
		return
	var registries := ELArchive.open(folder.path_join("Resources/regs.res"))
	var textures := ELArchive.open(folder.path_join("Resources/textures.res"))
	if not registries.error.is_empty() or not textures.error.is_empty():
		_fail(registries.error + " " + textures.error)
		return
	var tree := ELRegistry.parse(registries.read("ResearchTree.reg"))
	var spells := ELRegistry.parse(registries.read("CombatSpells.reg"))
	if tree.is_empty() or spells.is_empty():
		_fail("the original research or spell table is missing")
		return
	var codes := {}
	for row: Dictionary in tree.values():
		var unlocks: Variant = row.get("Spells", [])
		if unlocks is String: unlocks = [unlocks]
		for code: String in unlocks:
			if spells.has(code): codes[code] = true
	var destination := output.path_join("el1")
	DirAccess.make_dir_recursive_absolute(destination)
	var sheets := {}
	var written := 0
	for code: String in codes:
		var index := int(spells[code].get("Icon", -1))
		if index < 0:
			_fail("no icon for " + code)
			return
		var sheet := index / 25 + 1
		if not sheets.has(sheet):
			var image := ELTexture.decode(textures.read("Interface/Spells/icon_%02d.mmp" % sheet))
			if image == null:
				_fail("cannot decode icon sheet %d" % sheet)
				return
			sheets[sheet] = image
		var picture: Image = sheets[sheet].get_region(Rect2i(((index % 25) / 5) * 50, (index % 5) * 50, 50, 50))
		var path := destination.path_join("icon-%s.png" % code)
		if picture.save_png(path) != OK:
			_fail("cannot write " + path)
			return
		written += 1
	print("research icons: %d original spell icons -> %s" % [written, destination])
	quit(0)
