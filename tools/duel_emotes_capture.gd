extends SceneTree
## Captures the heroes' remarks in a duel (ELDuelEmotes, ELDuelEmoteView):
## the opponent's bubble, the open choice of six, and the one that mutes.
##
##   godot --path game --windowed --resolution 1280x720 --script ../tools/duel_emotes_capture.gd -- --profile=el2 --out=<folder> [--language=ru] [--interface=1] [--render-scale=50] [--faction=Blue] [--own=1] [--keys=1]
##
## --keys shows the choice as opened by its key, with the digits.
## Settings are set for this run only, never written.

func _initialize() -> void:
	_run.call_deferred()

func _arg(name: String, fallback: String) -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--" + name + "="): return arg.trim_prefix("--" + name + "=")
	return fallback

func _run() -> void:
	var edition := _arg("profile", "el1")
	var out := _arg("out", "")
	var language := _arg("language", "en")
	var faction := _arg("faction", "Red")
	OS.set_environment("DEMIURGES_LANGUAGE", language)
	var view = load("res://scenes/duel.tscn").instantiate()
	view.demo = true
	root.add_child(view)
	await create_timer(1.0).timeout
	view.settings.values["battle_interface"] = int(_arg("interface", "0"))
	view.settings.values["render_scale"] = int(_arg("render-scale", "100"))
	view.demo = false
	view._start(edition, {"players": [{"faction": "Green", "deck": ELCatalog.STARTERS.Green, "level": 1}, {"faction": faction, "deck": ELCatalog.STARTERS[faction], "level": 1}]}, null, 7)
	await create_timer(3.5).timeout
	view._layout_hud()
	view.set_process(false)
	var bubbles: ELDuelEmoteView = view.emote_view
	var name := "%s-%s-%dx%d%s" % [edition, language, root.size.x, root.size.y, _arg("suffix", "")]
	# --own=1: the player's hero stands on the right, as for a network guest.
	bubbles.set_speakers(int(_arg("own", "0")), true, false)
	bubbles.say(1, view._t(ELDuelEmotes.line("well_played", faction, edition, 0)))
	await _save(out, name + "-bubble")
	# The longest thing this hero can say, on both sides.
	var longest := ""
	for id: String in ELDuelEmotes.IDS + [ELDuelEmotes.FAREWELL, ELDuelEmotes.TAUNT]:
		for text: String in ELDuelEmotes.lines(id, faction, edition):
			if view._t(text).length() > longest.length(): longest = view._t(text)
	bubbles.say(1, longest)
	bubbles.say(0, longest)
	await _save(out, name + "-longest")
	bubbles.hush()
	bubbles.open_choice(_arg("keys", "") == "1")
	await _save(out, name + "-choice")
	bubbles.portrait_held(1 - bubbles.own)
	await _save(out, name + "-mute")
	quit(0)

func _save(folder: String, name: String) -> void:
	await create_timer(0.6).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(name + ".png"))
	print("CAPTURED ", name)
