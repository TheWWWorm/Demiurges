extends SceneTree
## Regression: an in-game menu releases its shared button art on exit.
## Returning to the existing front menu must reclaim its own edition's art,
## whether the in-game menu exits before or after that return.
## Uses mounted original data; never writes settings or saves.
## --shots=<folder> captures both menus after returning from hosted Options.

var failures := 0
var checks := 0
var shots := ""

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, what: String) -> void:
	checks += 1
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: failures += 1

func _run() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--shots="): shots = argument.trim_prefix("--shots=")
	var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json"))
	if not paths is Dictionary:
		check(false, "original game data must be configured")
		quit(1)
		return
	var profiles := {}
	for edition: String in ["el1", "el2"]:
		var profile := ELProfile.new()
		if paths.has(edition) and profile.mount(edition, str(paths[edition])): profiles[edition] = profile
		else: check(false, "mount " + edition)
	if profiles.size() != 2:
		quit(1)
		return
	var menu := ELFrontMenu.new()
	menu.settings = ELSettings.new()
	root.add_child(menu)
	check(menu.build(profiles, "el1"), "build the main menu")
	for edition: String in ["el1", "el2"]:
		menu.use_edition(edition)
		_check_buttons(menu, edition + ": initial native style")
		for deferred: bool in [false, true]:
			menu.hide()
			var host := _host(profiles[edition])
			if deferred: host.queue_free()
			else: host.free()
			menu.show_screen("main")
			menu.show()
			for i in 3: await process_frame
			_check_buttons(menu, edition + ": return after " + ("deferred" if deferred else "immediate") + " in-game menu cleanup")
		# A surviving host of the other game must not leave the wrong skin.
		menu.hide()
		var other := _host(profiles["el2" if edition == "el1" else "el1"])
		menu.show_screen("main")
		menu.show()
		_check_buttons(menu, edition + ": return while another edition's host survives")
		other.queue_free()
		for i in 3: await process_frame
		_check_buttons(menu, edition + ": stale host cleanup preserves the current skin")
		await _shot(edition)
	menu.free()
	await process_frame
	check(ELGameChoice._looks.is_empty(), "the last menu still releases shared art on shutdown")
	print("MENU BUTTON STYLE: %d checks, %d failure(s)" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _host(profile: ELProfile) -> ELFrontMenu:
	var host := ELFrontMenu.new()
	host.settings = ELSettings.new()
	root.add_child(host)
	check(host.build({profile.id: profile}, profile.id), "build an in-game " + profile.id + " menu")
	host.open_hosted("options", true, "adventure")
	host.hide()
	return host

func _check_buttons(menu: ELFrontMenu, what: String) -> void:
	var expected := menu.small_plates()
	var correct := not expected.is_empty()
	for child: Node in menu._choice.get_children():
		if not child is Button: continue
		for look: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			var style: StyleBox = child.get_theme_stylebox(look)
			correct = correct and style is StyleBoxTexture and style == expected.get(look)
		correct = correct and child.get_theme_font("font") == expected.get("font")
	check(correct, what)

func _shot(edition: String) -> void:
	if shots.is_empty() or DisplayServer.get_name() == "headless": return
	DirAccess.make_dir_recursive_absolute(shots)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(shots.path_join(edition + ".png"))
