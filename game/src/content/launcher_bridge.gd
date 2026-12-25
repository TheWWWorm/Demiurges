class_name ELLauncherBridge
extends RefCounted
## Versioned, file-based protocol for the Windows launcher. Runs before the
## normal game scene, without original game files or crash/session markers.
## Settings always use the game's own migration, validation and atomic writer.

const PROTOCOL := 1
const SETTINGS_ARG := "--launcher-settings="
const PROBE_ARG := "--launcher-probe="
const KEYS := ["renderer", "upscaler", "upscale_quality", "frame_generation", "path_tracing", "ray_reconstruction"]

static func request_path() -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with(SETTINGS_ARG): return arg.trim_prefix(SETTINGS_ARG)
		if arg.begins_with(PROBE_ARG): return arg.trim_prefix(PROBE_ARG)
	return ""

static func run(tree: SceneTree) -> void:
	var path := request_path()
	var input: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) and FileAccess.get_file_as_bytes(path).size() <= 65536 else null
	if not input is Dictionary or input.get("protocol") != PROTOCOL:
		_finish(tree, path, {"ok": false, "error": "Unsupported launcher request."})
		return
	var preferences := ELSettings.new()
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://settings.json")) if FileAccess.file_exists("user://settings.json") else {}
	if not saved is Dictionary or int(saved.get("version", 0)) > ELSettings.SETTINGS_VERSION:
		_finish(tree, path, {"ok": false, "error": "Settings are unreadable or belong to a newer game. They were left unchanged."})
		return
	preferences.load_file()
	var action := str(input.get("action", "read"))
	if action == "write" and _game_running():
		_finish(tree, path, {"ok": false, "error": "Close the running game before saving graphics settings."})
		return
	if action not in ["read", "write", "validate", "probe"]:
		_finish(tree, path, {"ok": false, "error": "Unknown launcher action."})
		return
	if action in ["write", "validate", "probe"]:
		var error := apply_choices(preferences, input.get("settings"))
		if not error.is_empty():
			_finish(tree, path, {"ok": false, "error": error})
			return
	if action == "probe":
		if DisplayServer.get_name() == "headless":
			_finish(tree, path, {"ok": false, "error": "A graphics test needs a real rendering device."})
			return
		load("res://src/content/launcher_probe.gd").render.call_deferred(tree, path, preferences.values)
		return
	if action == "write": preferences.values.renderer_auto = false
	if action == "write" and not preferences.save_file():
		_finish(tree, path, {"ok": false, "error": "Could not save graphics settings."})
		return
	var choices := {}
	for key: String in KEYS: choices[key] = preferences.values[key]
	var defaults := {}
	for key: String in KEYS: defaults[key] = ELSettings.SHARED[key]
	var args := ELRendererChoice.renderer_args(ELRendererChoice.wants_vulkan(preferences.values, ELGraphicsSDK.engine_has_sdk()))
	args.append("--graphics-sdk=" + ELRendererChoice.owner_for(preferences.values))
	# Play loads only the DLSS features these settings use. The launcher's
	# graphics check runs with the validate arguments, which load everything.
	var features := ELRendererChoice.nvidia_features(preferences.values)
	if action != "validate" and not features.is_empty(): args.append(ELRendererChoice.SDK_FEATURES_ARG + features)
	_finish(tree, path, {"ok": true, "version": ProjectSettings.get_setting("application/config/version", ""),
		"settings": choices, "arguments": args,
		"settings_format": ELSettings.SETTINGS_VERSION, "defaults": defaults,
		"compiled": {"nvidia": ELGraphicsSDK.compiled(ELGraphicsSDK.NVIDIA), "amd": ELGraphicsSDK.compiled(ELGraphicsSDK.AMD)},
		"renderer_unset": bool(preferences.values.renderer_auto),
		"recovery": not ELCrashReport.early_vulkan_crash(OS.get_process_id()).is_empty()})

static func apply_choices(preferences: ELSettings, choices: Variant) -> String:
	if not choices is Dictionary: return "Graphics settings must be an object."
	for key: String in choices:
		if key not in KEYS: return "Unknown graphics setting: " + key
		var value: Variant = choices[key]
		var fallback: Variant = ELSettings.SHARED[key]
		if fallback is bool:
			if not value is bool: return "Invalid switch: " + key
		elif not (value is int or value is float) or not is_finite(float(value)) or float(value) != floor(float(value)):
			return "Invalid number: " + key
		elif key == "upscaler" and int(value) not in ELGraphicsSDK.UPSCALERS:
			return "Unknown upscaler."
		elif ELSettings.RANGES.has(key) and (value < ELSettings.RANGES[key][0] or value > ELSettings.RANGES[key][1]):
			return "Setting outside its allowed range: " + key
	for key: String in choices: preferences.values[key] = choices[key]
	if int(preferences.values.renderer) == 0:
		preferences.values.upscaler = 0
		preferences.values.frame_generation = false
		preferences.values.path_tracing = false
	if not preferences.values.path_tracing or int(preferences.values.upscaler) != ELGraphicsSDK.NVIDIA:
		preferences.values.ray_reconstruction = false
	return ""

static func _game_running() -> bool:
	if not DirAccess.dir_exists_absolute(ELCrashReport.DIR): return false
	for name: String in DirAccess.get_files_at(ELCrashReport.DIR):
		if not name.begins_with(ELCrashReport.MARK_PREFIX) or not name.ends_with(".cfg"): continue
		var pid := name.trim_prefix(ELCrashReport.MARK_PREFIX).trim_suffix(".cfg").to_int()
		if pid <= 0 or pid == OS.get_process_id(): continue
		# Godot's is_process_running only knows children it started. The
		# launcher helper is a sibling of an already running game on Windows.
		if OS.get_name() == "Windows":
			var output: Array = []
			var code := OS.execute(OS.get_environment("SystemRoot").path_join("System32/tasklist.exe"),
				["/FI", "PID eq %d" % pid, "/FO", "CSV", "/NH"], output, false, false)
			if code != 0 or (not output.is_empty() and str(output[0]).contains("\",\"%d\"," % pid)): return true
		elif ELCrashReport.alive(pid): return true
	return false

static func _finish(tree: SceneTree, path: String, result: Dictionary) -> void:
	result.protocol = PROTOCOL
	var written := ELSafeFile.write_text(path + ".result.json", JSON.stringify(result))
	tree.quit(0 if written and result.get("ok", false) else 1)
