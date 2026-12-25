extends SceneTree
## Headless check of the start-up fallbacks (ELCrashReport) and the renderer
## command line (ELHardwareCheck.renderer_args): a session that ended
## unexpectedly while starting on Vulkan moves the player's Vulkan choice
## back to Compatibility once, says so in the crash box, and leaves the
## markers for the report; other unexpected ends change nothing. One that
## ended while a battle or a map was drawn turns off the optional effect
## extras it was drawing with, and only those, naming them for the box; one
## that ended in a menu, or with those extras already off, leaves them alone.
## Phones and tablets start the Vulkan choice on the Mobile renderer.
##
##   godot --headless --path game --script ../tools/renderer_fallback_check.gd
##
## Markers go to user://renderer_fallback_check/ (removed afterwards); the
## game's own crash markers are not touched.

const FOLDER := "user://renderer_fallback_check"

var failures: Array[String] = []

func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: failures.append(what)

func _initialize() -> void:
	_run.call_deferred()

func _clear() -> void:
	if not DirAccess.dir_exists_absolute(FOLDER): return
	for file in DirAccess.get_files_at(FOLDER): DirAccess.remove_absolute(FOLDER.path_join(file))

## A marker as a killed session leaves it.
func _marker(pid: int, renderer: String, where: String, uptime: int, state := "foreground", focus := "in", effects := "?", settled: Variant = null) -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	var config := ConfigFile.new()
	for pair: Array in [["session", "%012x" % pid], ["pid", pid], ["renderer", renderer], ["where", where], ["uptime_s", uptime],
			["state", state], ["focus", focus], ["updated", "2026-11-12T11:08:53"], ["effects", effects]]:
		config.set_value("session", pair[0], pair[1])
	if settled != null: config.set_value("session", "settled", settled)
	config.save(FOLDER.path_join("%s%d.cfg" % [ELCrashReport.MARK_PREFIX, pid]))

func _vulkan_choice() -> Dictionary:
	return {"renderer": 1, "path_tracing": true, "upscaler": 0, "upscaling": 0, "frame_generation": 0, "ray_reconstruction": false}

func _run() -> void:
	var own := OS.get_process_id()
	var dead := 999_999_001
	_clear()

	# The reported case: Forward+ ended 7 s after start, at the menu's battle.
	_marker(dead, "forward_plus / vulkan", "(start)", 7)
	var values := _vulkan_choice()
	check(ELCrashReport.early_vulkan_crash(own, FOLDER) == "forward_plus", "a start-up end on Forward+ is found")
	check(ELCrashReport.renderer_fallback(values, own, FOLDER), "the Vulkan choice falls back after it")
	check(int(values.renderer) == 0 and values.path_tracing == false, "renderer back to Compatibility, path tracing off")
	check(values.renderer_auto == true, "the step back is not recorded as the player's choice")
	check(ELCrashReport.renderer_fell_back == "forward_plus", "the fallback is noted for the crash box")
	check(FileAccess.file_exists(FOLDER.path_join("%s%d.cfg" % [ELCrashReport.MARK_PREFIX, dead])), "the marker stays for the report")
	check(not ELCrashReport.renderer_fallback(values, own, FOLDER), "a second start does not fall back again (Compatibility already chosen)")

	# The crash box says it once.
	var box := ELCrashReportBox.open(root, {"session": "c08f218300cf", "where": "(start)"})
	check(box.rows.has_node("RendererFallback"), "the crash box carries the renderer note")
	check(ELCrashReport.renderer_fell_back == "", "the note is shown once")
	box.free()
	var later := ELCrashReportBox.open(root, {"session": "c08f218300cf"})
	check(not later.rows.has_node("RendererFallback"), "a later crash box has no renderer note")
	later.free()

	# The Mobile renderer counts as Vulkan too.
	_clear()
	_marker(dead, "mobile / vulkan", "(start)", 12)
	values = _vulkan_choice()
	check(ELCrashReport.renderer_fallback(values, own, FOLDER) and int(values.renderer) == 0, "a start-up end on the Mobile renderer falls back as well")
	ELCrashReport.renderer_fell_back = ""

	# Unexpected ends that are not start-up crashes on Vulkan change nothing.
	var cases := [
		["gl_compatibility / opengl3", "(start)", 5, "foreground", "in", false, "on Compatibility"],
		["forward_plus / vulkan", "battle el1 campaign", 900, "foreground", "in", false, "after a long session"],
		["forward_plus / vulkan", "(start)", 5, "background", "in", false, "in the background"],
		["forward_plus / vulkan", "(start)", 5, "foreground", "out", true, "closed from the recent apps (phone)"],
	]
	for item: Array in cases:
		_clear()
		_marker(dead, item[0], item[1], item[2], item[3], item[4])
		ELCrashReport.handheld = item[5]
		values = _vulkan_choice()
		check(not ELCrashReport.renderer_fallback(values, own, FOLDER) and int(values.renderer) == 1, "no fallback " + item[6])
	ELCrashReport.handheld = OS.has_feature("mobile")
	# A session that had settled in the menu: its marker may be from the first
	# seconds however long it ran.
	for item: Array in [["menu", 10, true, false], ["(start)", 10, true, false], ["menu", 4, false, true], ["(start)", 4, false, true], ["expedition", 30, true, false], ["(start)", 90, false, true],
			["battle el2 duel", 30, true, true], ["battle el2 duel", 600, true, false]]:
		_clear()
		_marker(dead, "forward_plus / vulkan", item[0], item[1], "foreground", "in", "?", item[2])
		values = _vulkan_choice()
		check(ELCrashReport.renderer_fallback(values, own, FOLDER) == item[3], "%s after %d s, settled %s: %s" % [item[0], item[1], item[2], "falls back" if item[3] else "Vulkan stays"])
	ELCrashReport.renderer_fell_back = ""
	# Whose choice the saved renderer is.
	var file := FOLDER.path_join("settings.json")
	for item: Array in [['{"version":6,"shared":{"renderer":0}}', true, "Compatibility saved by an older version is picked once more"],
			['{"version":6,"shared":{"renderer":1}}', false, "Vulkan saved by an older version is the player's choice"],
			['{"version":6,"shared":{"renderer":0,"renderer_auto":false}}', false, "a recorded Compatibility choice stays"],
			['{"version":6,"shared":{}}', true, "no saved renderer is nobody's choice"],
			['{"version":6,"shared":{"renderer":0,"renderer_auto":true}}', true, "a step back stays nobody's choice"],
			['{"version":6,"shared":{"renderer":1,"hardware_check":3}}', false, "a finished hardware check"]]:
		ELSafeFile.write_text(file, item[0])
		var saved := ELSettings.new()
		saved.load_file(file)
		check(saved.values.renderer_auto == item[1], item[2])
		if item[0].contains("hardware_check"): check(int(saved.values.hardware_check) == ELHardwareCheck.DONE, "a finished hardware check is not run again")
	_clear()
	_marker(dead, "forward_plus / vulkan", "(start)", 5)
	values = {"renderer": 0}
	check(not ELCrashReport.renderer_fallback(values, own, FOLDER), "no fallback when Compatibility is already chosen")
	_clear()
	_marker(own, "forward_plus / vulkan", "(start)", 5)
	check(ELCrashReport.early_vulkan_crash(own, FOLDER) == "", "this session's own marker is not a crash")
	_clear()
	DirAccess.remove_absolute(FOLDER)

	# The renderer command line.
	check(Array(ELHardwareCheck.renderer_args(true, false)) == ["--rendering-method", "forward_plus", "--rendering-driver", "vulkan"], "a computer starts the Vulkan choice on Forward+")
	check(Array(ELHardwareCheck.renderer_args(true, true)) == ["--rendering-method", "mobile", "--rendering-driver", "vulkan"], "a phone starts the Vulkan choice on the Mobile renderer")
	check(Array(ELHardwareCheck.renderer_args(false, true)) == ["--rendering-method", "gl_compatibility"], "Compatibility stays Compatibility")

	# The effect extras after a session that ended while playing.
	var extras := func() -> Dictionary: return {"bloom": true, "soft_particles": true, "spell_light": true}
	_clear()
	_marker(dead, "gl_compatibility / opengl3", "battle el2 duel", 240)
	var look: Dictionary = extras.call()
	check(ELCrashReport.effects_fallback(look, own, FOLDER), "an end during a battle turns the effect extras off")
	check(look.bloom == false and look.soft_particles == false and look.spell_light == false, "a marker that does not say what it drew with suspects all three")
	check(Array(ELCrashReport.effects_fell_back) == ["bloom", "soft_particles", "spell_light"], "the box is told which were turned off")
	check(FileAccess.file_exists(FOLDER.path_join("%s%d.cfg" % [ELCrashReport.MARK_PREFIX, dead])), "the marker stays for the report after it")
	check(not ELCrashReport.effects_fallback(look, own, FOLDER), "a second start does not step back again (already off)")
	var effects_box := ELCrashReportBox.open(root, {"session": "c08f218300cf", "where": "battle el2 duel"})
	check(effects_box.rows.has_node("EffectsFallback"), "the crash box carries the effects note")
	check(ELCrashReport.effects_fell_back.is_empty(), "the effects note is shown once")
	effects_box.free()
	check(ELCrashReport.crashed_in_play(own, FOLDER) == "battle el2 duel", "the hardware check can still see it after the box cleared the note")
	_clear()
	_marker(dead, "gl_compatibility / opengl3", "map el2 e2mission11", 300)
	look = extras.call()
	check(ELCrashReport.effects_fallback(look, own, FOLDER) and look.spell_light == false, "an end on a map turns them off too")
	ELCrashReport.effects_fell_back = PackedStringArray()
	for place: String in ["menu", "(start)"]:
		_clear()
		_marker(dead, "gl_compatibility / opengl3", place, 30)
		look = extras.call()
		check(not ELCrashReport.effects_fallback(look, own, FOLDER) and look.spell_light == true, "an end in %s leaves the extras alone" % place)
	_clear()
	_marker(own, "gl_compatibility / opengl3", "battle el2 duel", 240)
	look = extras.call()
	check(not ELCrashReport.effects_fallback(look, own, FOLDER), "this session's own marker is not a crash")

	# Only what that session was drawing with is suspected.
	ELCrashReport.effects_fell_back = PackedStringArray()
	_clear()
	_marker(dead, "gl_compatibility / opengl3", "battle el2 duel", 240, "foreground", "in", "spell_light")
	look = extras.call()
	check(ELCrashReport.effects_fallback(look, own, FOLDER), "an end with one extra in use steps that one back")
	check(look.spell_light == false and look.bloom == true and look.soft_particles == true, "the extras it was not drawing with are left on")
	check(Array(ELCrashReport.effects_fell_back) == ["spell_light"], "the box names only the one turned off")
	check(ELCrashReport.crashed_in_play(own, FOLDER) == "battle el2 duel", "the hardware check holds off while one was in use")
	ELCrashReport.effects_fell_back = PackedStringArray()
	_clear()
	_marker(dead, "gl_compatibility / opengl3", "battle el2 duel", 240, "foreground", "in", "")
	look = extras.call()
	check(not ELCrashReport.effects_fallback(look, own, FOLDER) and look.spell_light == true, "an end with none of them in use blames none of them")
	check(ELCrashReport.crashed_in_play(own, FOLDER) == "", "and the hardware check may switch them on")
	_clear()
	DirAccess.remove_absolute(FOLDER)

	print("RENDERER FALLBACK: %d failure(s)" % failures.size())
	quit(0 if failures.is_empty() else 1)
