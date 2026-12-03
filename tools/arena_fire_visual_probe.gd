extends SceneTree
## A rendered regression: an unshaded pass must actually show the flames,
## independently of its working Omni lights. Run Forward+ or Compatibility.
const Fires := preload("res://src/render/arena_night_lights.gd")
var output := ProjectSettings.globalize_path("res://../build/night-gradient")
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--out="): output = argument.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(output)
	root.size = Vector2i(640, 480)
	var profile := ELProfile.new()
	var paths: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json"))
	profile.mount("el2", paths.el2)
	var world := Node3D.new()
	root.add_child(world)
	var fires := Fires.new()
	world.add_child(fires)
	fires.build(profile, "Red.001")
	# Isolate the source directly in front of this camera for pixel counts.
	fires.flames[1].hide()
	var camera := Camera3D.new()
	world.add_child(camera)
	camera.position = fires.flames[0].position + Vector3(0, 0, 8.5)
	camera.look_at(fires.flames[0].position)
	camera.make_current()
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	var first_picture := root.get_texture().get_image()
	var day := _fire_pixels(first_picture)
	var began := Time.get_ticks_usec()
	fires.set_cycle(true, 0.0)
	var entry := fires.strength
	var first := _fire_pixels(first_picture)
	first_picture.save_png(output.path_join("fire-entry-%s.png" % RenderingServer.get_current_rendering_method()))
	await _until(began, Fires.FADE_SECONDS * 0.5)
	await RenderingServer.frame_post_draw
	var middle_picture := root.get_texture().get_image()
	var middle := _fire_pixels(middle_picture)
	var middle_strength := fires.strength
	middle_picture.save_png(output.path_join("fire-midfade-%s.png" % RenderingServer.get_current_rendering_method()))
	await _until(began, Fires.FADE_SECONDS + 0.2)
	await RenderingServer.frame_post_draw
	var picture := root.get_texture().get_image()
	var night := _fire_pixels(picture)
	picture.save_png(output.path_join("fire-isolated-%s.png" % RenderingServer.get_current_rendering_method()))
	var fade_elapsed := float(Time.get_ticks_usec() - began) / 1000000.0
	# Reproduce the Ship horizon: a distant transparent card has a higher
	# priority than the default additive pass and writes no depth. It must
	# stay behind the flame even when its alpha is fully opaque at that texel.
	var backdrop := _card(fires.flames[0].position + Vector3(0, 0, -2), true)
	world.add_child(backdrop)
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	var layered_picture := root.get_texture().get_image()
	var layered := _fire_pixels(layered_picture)
	layered_picture.save_png(output.path_join("fire-over-backdrop-%s.png" % RenderingServer.get_current_rendering_method()))
	# Late transparent draw order must not turn off normal depth occlusion.
	var occluder := _card(fires.flames[0].position + Vector3(0, 0, 2), false)
	world.add_child(occluder)
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	var occluded_picture := root.get_texture().get_image()
	var occluded := _fire_pixels(occluded_picture)
	occluded_picture.save_png(output.path_join("fire-behind-wall-%s.png" % RenderingServer.get_current_rendering_method()))
	var passed := day == 0 and entry == 0.0 and first == 0 and middle > 0 and middle_strength > 0.4 and middle_strength < 0.65 and night > 50 and fires.strength == 1.0 and layered > night * 0.6 and occluded == 0
	print("FIRE VISUAL: day=%d, entry=%d, mid=%d at %.3f strength, full=%d at %.3f strength after %.2fs, over backdrop=%d, behind wall=%d; %s" % [day, first, middle, middle_strength, night, fires.strength, fade_elapsed, layered, occluded, "PASS" if passed else "FAIL"])
	quit(0 if passed else 1)

func _card(at: Vector3, transparent: bool) -> MeshInstance3D:
	var card := MeshInstance3D.new()
	var mesh := QuadMesh.new()
	mesh.size = Vector2(7, 7)
	card.mesh = mesh
	card.position = at
	card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if transparent:
		var shader := Shader.new()
		shader.code = "shader_type spatial; render_mode unshaded, blend_mix, depth_draw_never; uniform float opacity = 1.0; void fragment() { ALBEDO = vec3(0.0); ALPHA = opacity; }"
		var material := ShaderMaterial.new()
		material.shader = shader
		material.render_priority = 3
		card.material_override = material
	else:
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color = Color.BLACK
		card.material_override = material
	return card

func _until(began: int, seconds: float) -> void:
	while float(Time.get_ticks_usec() - began) / 1000000.0 < seconds: await process_frame

func _fire_pixels(image: Image) -> int:
	var count := 0
	for y in image.get_height():
		for x in image.get_width():
			var colour := image.get_pixel(x, y)
			if colour.r > 0.5 and colour.r - colour.b > 0.25: count += 1
	return count
