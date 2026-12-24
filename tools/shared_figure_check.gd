extends SceneTree
## Building a figure must not change the parsed lists that every figure of the
## template shares: battle clips are made from them on worker threads
## (ELBattleWarmup), and one read half-changed gave "Out of bounds get index".
##
##   godot --headless --path game --script ../tools/shared_figure_check.gd

func _initialize() -> void:
	var found: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json"))
	var failures := 0
	for edition: String in ["el1", "el2"]:
		if not found.has(edition): continue
		var profile := ELProfile.new()
		if not profile.mount(edition, str(found[edition])): continue
		var models := 0
		var rebuilt := 0
		for row: Dictionary in profile.table("Shapes").values() + profile.table("HeroTemplates").values():
			var name := str(row.get("Model", ""))
			if name.is_empty() or profile.model_resources.has(ELArchive.key(name)) or not ELModel.prepare(profile, name).is_empty(): continue
			var figures: Dictionary = profile.model_resources[ELArchive.key(name)].figures
			var before := figures.duplicate()
			var marks := {}
			for part: String in before: marks[part] = _mark(before[part])
			var second := str(row.get("Texture2", ""))
			var model := ELModel.new()
			root.add_child(model)
			model.build(profile, name, "Heroes/" + str(row.get("Texture", "")), "Heroes/" + second if not second.is_empty() else "")
			models += 1
			for part: String in before:
				if not is_same(before[part], figures[part]): rebuilt += 1
				if marks[part] == _mark(before[part]): continue
				failures += 1
				print("FAIL %s: %s/%s changed under its readers" % [edition, name, part])
			model.free()
		print("%s: %d models, %d parts rebuilt apart" % [edition, models, rebuilt])
	print("SHARED FIGURES: %d failure(s)" % failures)
	quit(1 if failures > 0 else 0)

static func _mark(figure: Dictionary) -> Array:
	return [figure.arrays.map(func(list: Variant) -> int: return hash(list)), hash(figure.source_indices)]
