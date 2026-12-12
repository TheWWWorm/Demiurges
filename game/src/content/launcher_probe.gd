extends RefCounted
## A small real-rendering probe. No settings, profiles, game scenes or crash
## reporting classes are loaded: GPU checks should not compile the game.
const PROTOCOL := 1
const DEFAULTS := {"renderer": 1, "upscaler": 0, "upscale_quality": 1, "frame_generation": false, "path_tracing": false, "ray_reconstruction": false}
const LIMITS := {"renderer": 1, "upscaler": 2, "upscale_quality": 3}

static func run(tree: SceneTree, path: String) -> void:
	var input: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) and FileAccess.get_file_as_bytes(path).size() <= 65536 else null
	if not input is Dictionary or input.get("protocol") != PROTOCOL or input.get("action") != "probe" or not input.get("settings") is Dictionary:
		_finish(tree, path, {"ok": false, "error": "Unsupported launcher request."})
		return
	if DisplayServer.get_name() == "headless":
		_finish(tree, path, {"ok": false, "error": "A graphics test needs a real rendering device."})
		return
	var values := DEFAULTS.duplicate()
	for key: String in input.settings:
		var value: Variant = input.settings[key]
		var valid: bool = key in DEFAULTS
		if key in LIMITS:
			valid = (value is int or value is float) and is_finite(float(value)) and float(value) == floor(float(value)) and value >= 0 and value <= LIMITS[key]
		else: valid = valid and value is bool
		if not valid:
			_finish(tree, path, {"ok": false, "error": "Invalid graphics setting: " + key})
			return
		values[key] = value
	render.call_deferred(tree, path, values)

static func _tracing_available() -> bool:
	if RenderingServer.get_current_rendering_method() != "forward_plus" or RenderingServer.get_current_rendering_driver_name() != "vulkan": return false
	var device := RenderingServer.get_rendering_device()
	return Engine.get_version_info().hex >= 0x040800 and device != null \
		and device.has_feature(RenderingDevice.SUPPORTS_RAYTRACING_PIPELINE) and device.has_feature(RenderingDevice.SUPPORTS_RAY_QUERY)

static func render(tree: SceneTree, path: String, values: Dictionary) -> void:
	# A self-contained lit scene: no original assets, profile loading or saves.
	var world := Node3D.new()
	tree.root.add_child(world)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color(0.03, 0.04, 0.06)
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color.WHITE
	environment.environment.ambient_light_energy = 0.5
	world.add_child(environment)
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.8, 0.55, 0.2)
	mesh.material_override = material
	world.add_child(mesh)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(8, 8)
	floor_mesh.mesh = plane
	floor_mesh.position.y = -0.5
	world.add_child(floor_mesh)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-45, -30, 0)
	light.shadow_enabled = true
	world.add_child(light)
	var camera := Camera3D.new()
	world.add_child(camera)
	camera.position = Vector3(2, 1.5, 3)
	camera.look_at(Vector3.ZERO)
	camera.current = true
	ELGraphicsSDK.apply_upscaling(tree.root, values)
	for i in 12: await tree.process_frame
	await RenderingServer.frame_post_draw
	var picture := tree.root.get_texture().get_image()
	var drawn := picture != null and not picture.is_empty()
	if drawn:
		var center := picture.get_pixel(picture.get_width() / 2, picture.get_height() / 2)
		drawn = center.r > 0.1 and center.r > center.b
	var forward := RenderingServer.get_current_rendering_method() == "forward_plus" and RenderingServer.get_current_rendering_driver_name() == "vulkan"
	var tracing := _tracing_available()
	var upscaler := int(values.upscaler)
	var sr := ELGraphicsSDK.upscaling_reason(upscaler)
	var fg := ELGraphicsSDK.frame_generation_reason(values)
	var rr := ELGraphicsSDK.ray_reconstruction_reason(values, tracing and values.path_tracing)
	# Report the SDK's runtime result only for the vendor owning this process.
	# The other vendor's in-game UI deliberately defers support until restart.
	var owner := ELGraphicsSDK.running_owner()
	var capability_values := values.duplicate()
	capability_values.upscaler = owner
	var feature_sr := ELGraphicsSDK.upscaling_reason(owner)
	var feature_fg := ELGraphicsSDK.frame_generation_reason(capability_values)
	var feature_rr := ELGraphicsSDK.ray_reconstruction_reason(capability_values, tracing)
	var problems: Array[String] = []
	if not drawn: problems.append("The test scene did not render correctly.")
	if not forward: problems.append("Forward+ on Vulkan did not start; the engine selected a fallback.")
	if upscaler != 0 and not sr.is_empty(): problems.append(sr)
	if values.frame_generation and not fg.is_empty(): problems.append(fg)
	if values.path_tracing and not tracing: problems.append("Hardware path tracing is unavailable.")
	if values.ray_reconstruction and not rr.is_empty(): problems.append(rr)
	_finish(tree, path, {"ok": true, "supported": problems.is_empty(), "drawn": drawn,
		"method": RenderingServer.get_current_rendering_method(), "driver": RenderingServer.get_current_rendering_driver_name(),
		"adapter": RenderingServer.get_video_adapter_name(), "api": RenderingServer.get_video_adapter_api_version(),
		"path_tracing": tracing, "upscaling_reason": sr, "frame_generation_reason": fg, "ray_reconstruction_reason": rr,
		"owner": owner, "features": {"upscaling": forward and owner > 0 and feature_sr.is_empty(),
			"upscaler_name": ELGraphicsSDK.upscaler_name(owner),
			"frame_generation": forward and owner > 0 and feature_fg.is_empty(),
			"ray_reconstruction": forward and owner == ELGraphicsSDK.NVIDIA and feature_rr.is_empty(),
			"upscaling_reason": feature_sr, "frame_generation_reason": feature_fg, "ray_reconstruction_reason": feature_rr},
		"problems": problems, "engine": Engine.get_version_info().string})

static func _finish(tree: SceneTree, path: String, result: Dictionary) -> void:
	result.protocol = PROTOCOL
	var written := ELSafeFile.write_text(path + ".result.json", JSON.stringify(result))
	tree.quit(0 if written and result.get("ok", false) else 1)
