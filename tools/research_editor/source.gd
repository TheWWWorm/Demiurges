extends SceneTree
## Supply the offline editor with the current tree, local artwork and battle
## data. Run through build.py. Nothing is written to a profile or save.

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var profile := ELProfile.new()
	var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json")) if FileAccess.file_exists("user://profiles.json") else null
	if args.size() != 1 or paths is not Dictionary or not paths.has("el1") or not profile.mount("el1", str(paths.el1)):
		printerr("The research editor needs a configured Etherlords I installation and one output path.")
		quit(1)
		return
	var data := {
		"price": ELFirstResearchTree.PRICE, "gates": ELFirstResearchTree.NEED,
		"trees": ELFirstResearchTree.BANNERS, "labels": {}, "base": {}, "art": {},
		"strip": ELFirstResearchTree.STARTER_STRIP, "outside": ELFirstResearchTree.OUTSIDE_SKETCH,
		"curve": {}, "cost": {}, "stats": {},
	}
	var spells := profile.table("CombatSpells")
	var creatures := profile.table("CombatCreatures")
	for color: String in data.trees:
		var counts := {}
		for code: String in ELCatalog.deck(profile, ELCatalog.STARTERS[color]):
			counts[code] = counts.get(code, 0) + 1
		data.base[color] = counts
		var codes := counts.keys()
		for banner: Dictionary in ELFirstResearchTree.banners(color):
			data.labels[banner.name] = ELRemakeText.russian(banner.name)
			codes.append_array(banner.spells.keys())
		for code: String in codes:
			var image := profile.icon_at(int(spells[code].Icon)).get_image()
			image.clear_mipmaps()
			data.art[code] = "data:image/webp;base64," + Marshalls.raw_to_base64(image.save_webp_to_buffer(false))
			data.cost[code] = int(spells[code].Cost)
			if creatures.has(code):
				var stats: Dictionary = creatures[code]
				data.stats[code] = "%d/%d" % [int(stats.Power), int(stats.Toughness)]
	var income := profile.table("CombatManaIncome")
	for level in [1, 5, 8]:
		var turns := [0]
		var channels := 0
		for turn in range(1, income.size() + 1):
			channels += int(income.get(str(turn), {}).get("Level%d" % level, 0))
			while turns.size() <= mini(9, channels): turns.append(turn)
			if turns.size() == 10: break
		data.curve[str(level)] = turns
	var dest := FileAccess.open(args[0], FileAccess.WRITE)
	if dest == null:
		quit(1)
		return
	dest.store_string(JSON.stringify(data, "", false))
	dest.close()
	quit()
