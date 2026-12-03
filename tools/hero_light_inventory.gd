extends SceneTree
## Read-only installed-asset catalog for genuine nonemitting hero captures.
## Uses the same model build and options.players.hero path as ELDuel/view.
var OUT := ProjectSettings.globalize_path("res://../build/night-gradient")
var report := {"editions": {}, "errors": []}
const PAIRS := [
	{"id": "dark-synthets", "players": [{"faction": "Black", "hero": "BlackMale2", "level": 1}, {"faction": "Black", "hero": "BlackFemale2", "level": 1}]},
	{"id": "dark-male-pale-female", "players": [{"faction": "Black", "hero": "BlackMale2", "level": 1}, {"faction": "Black", "hero": "BlackFemale1", "level": 1}]},
	{"id": "dark-female-pale-male", "players": [{"faction": "Black", "hero": "BlackFemale2", "level": 1}, {"faction": "Black", "hero": "BlackMale1", "level": 1}]}
]

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT.path_join("hero-atlases"))
	var locations: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://../build/night-lighting-investigation/appdata/Godot/app_userdata/Etherlords Duel/profiles.json")))
	for edition: String in ["el1", "el2"]:
		var profile := ELProfile.new()
		if not profile.mount(edition, locations[edition]):
			report.errors.append(profile.error)
			continue
		var result := {"heroes": [], "shapes": profile.table("Shapes"), "textures": {}, "arenas": profile.table("CombatSceneDB"),
			"selected_only": OS.get_cmdline_user_args().has("--selected"), "pairs": []}
		var cache := {}
		var names := profile.table("HeroTemplates").keys()
		names.sort()
		for hero: String in names:
			if OS.get_cmdline_user_args().has("--selected") and hero not in ["BlackMale1", "BlackMale2", "BlackFemale1", "BlackFemale2"]: continue
			var row: Dictionary = profile.table("HeroTemplates")[hero]
			var model_name := str(row.get("Model", ""))
			var texture_name := "Heroes/" + str(row.get("Texture", ""))
			var secondary_name := str(row.get("Texture2", row.get("SecTexture", "")))
			if not secondary_name.is_empty(): secondary_name = "Heroes/" + secondary_name
			var identity := model_name + "|" + texture_name + "|" + secondary_name
			if not cache.has(identity):
				var model := ELModel.new()
				root.add_child(model)
				var built := model.build(profile, model_name, texture_name, secondary_name)
				model.set_process(false)
				var parts := []
				var glowing := []
				for part_name: String in model.parts:
					var part: MeshInstance3D = model.parts[part_name]
					if part.mesh == null: continue
					var material := part.material_override as StandardMaterial3D
					if material == null: continue
					var fullbright: bool = material.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED or material.get_meta(ELFigure.AUTHORED_FULLBRIGHT, false)
					var emitting := material.emission_enabled and material.emission_energy_multiplier > 0.0
					parts.append({"part": part_name, "native_material": model.figures[part_name].material_id,
						"texture_slot": model.figures[part_name].texture_slot, "fullbright": fullbright,
						"emission": emitting, "shading_mode": material.shading_mode})
					if fullbright or emitting: glowing.append(part_name)
				var idle_files := []
				var all_clips: Array = model._animations.entries.keys() if model._animations != null else []
				all_clips.sort()
				for clip: String in all_clips:
					if not (clip == "cidle" or clip.begins_with("cspecial")): continue
					var path := "CreaturesPFX/%s/%s.pfx" % [model.template, clip.substr(1)]
					if profile.archives.pfx.has(ELArchive.key(path)): idle_files.append(path)
				cache[identity] = {"built": built, "template": model.template, "texture": texture_name,
					"secondary": secondary_name, "parts": parts, "glowing_parts": glowing,
					"idle_special_particle_files": idle_files, "clips": all_clips,
					"nonemitting_candidate": built and glowing.is_empty() and idle_files.is_empty()}
				model.free()
			var evidence: Dictionary = cache[identity]
			var record := evidence.duplicate(true)
			record.hero = hero
			record.row = row
			result.heroes.append(record)
			for name: String in [texture_name, secondary_name]:
				if name.is_empty() or result.textures.has(name): continue
				var source := profile._texture_source(ELArchive.key(name))
				var image := ELTexture.decode(source.bytes)
				if image == null: continue
				var output := OUT.path_join("hero-atlases").path_join(edition + "-" + ELArchive.key(name).replace("/", "-") + ".png")
				image.save_png(output)
				result.textures[name] = {"path": output, "resolved": source.entry, "size": [image.get_width(), image.get_height()]}
			if record.nonemitting_candidate:
				print("NONEMITTING ", edition, " ", hero, " ", model_name, " ", texture_name, " ", secondary_name)
		for pair: Dictionary in PAIRS:
			var duel := ELDuel.new()
			var options := {"players": pair.players.duplicate(true), "arena": "Black.001", "first_side": 0}
			var accepted := duel.start(profile, 212, options)
			result.pairs.append({"id": pair.id, "accepted": accepted, "options": options, "error": duel.error,
				"resolved_heroes": [duel.heroes[0].template, duel.heroes[1].template] if accepted else []})
			if not accepted: report.errors.append(edition + " " + pair.id + ": " + duel.error)
			print("HERO_PAIR ", edition, " ", pair.id, " accepted=", accepted)
		report.editions[edition] = result
		print("HERO_EDITION ", edition, " catalog=", names.size(), " audited=", result.heroes.size(), " unique_looks=", cache.size())
	var file := FileAccess.open(OUT.path_join("hero-light-inventory.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t"))
	file.close()
	var fixtures := FileAccess.open(OUT.path_join("hero-pairs.json"), FileAccess.WRITE)
	fixtures.store_string(JSON.stringify({"el1": PAIRS, "el2": PAIRS}, "\t"))
	fixtures.close()
	print("HERO_INVENTORY_DONE errors=", report.errors)
	quit(0 if report.errors.is_empty() else 1)
