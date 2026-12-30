class_name ELShaderPreparation
extends CanvasLayer
## Compiles every shader the game draws with, once, under a start-up screen.
##
## The renderer compiles a shader (and the pipelines made from it) when a
## material first appears: battles stopped for up to half a second the first
## time a spell, a hit or a kind of figure was drawn. Here each look (a
## material of the game's, looks()) is drawn once on tiny quads in a hidden
## view with the window's own formats, under each kind of light the scenes
## have, before the menu opens. The renderers keep what they compiled on disk,
## so only the first start and the first after an update of the game or the
## graphics driver take long. The materials are kept for the rest of the run
## (_kept): a shader whose last material goes is forgotten and would compile
## again.
##
## Looks need no game files, so both editions' are ready whichever is
## installed. A new material belongs in looks(); tools/shader_stutter_probe.gd
## plays a map and a battle and names what was missed.

const LIVE_MENU := preload("res://src/render/diamanda_menu_stage.gd")
const LAYER := 120
const BATCH := 24
const COLUMNS := 6
## The words appear once the wait is long enough to need explaining.
const WORDS_AFTER_MS := 500
const BAR_WIDTH := 0.3
const BAR_HEIGHT := 4.0
const BAR_COLOR := Color(0.88, 0.69, 0.41, 0.8)
const SHADER_FOLDERS := ["res://src/render", "res://src/autochess"]

## What each kind of mesh a look is drawn on holds.
enum Kind { STILL, MORPH, COLOURS, CUSTOM, COLOURS_CUSTOM, SKY, TERRAIN, VERTEX_COLOURS }

static var _kept: Array = []
static var _prepared := {}
var _cancelled := false

## Stop adding work when the window closes during a compilation batch.
static func cancel(host: Node) -> void:
	for child in host.get_children():
		if child is ELShaderPreparation: child._cancelled = true

## The choices that change which shaders and pipelines are drawn.
static func key(settings: ELSettings, viewport: Viewport, traced: bool) -> String:
	var parts := PackedStringArray([str(viewport.msaa_3d), str(viewport.use_hdr_2d), str(traced)])
	for name: String in ["upscaler", "bloom", "soft_particles", "contact_shading", "spell_light", "shadows", "soft_shadows", "animated_objects"]:
		parts.append(str(settings.values.get(name)))
	return "|".join(parts)

static func available() -> bool:
	return DisplayServer.get_name() != "headless" and not OS.has_feature("web") and not OS.has_feature("mobile")

## Whether this run has prepared its shaders.
static func done() -> bool:
	return not _prepared.is_empty()

## Whether `shader` is one of those prepared, for tools/shader_stutter_probe.gd:
## another object with the same code compiles anew.
static func knows(shader: Shader) -> bool:
	return _kept.any(func(material: Material) -> bool: return material is ShaderMaterial and material.shader == shader)

## Prepares everything the present choices need, unless this run already has.
static func prepare(host: Node, settings: ELSettings, traced: bool, words: String) -> void:
	if not available(): return
	var wanted := key(settings, host.get_viewport(), traced)
	if _prepared.has(wanted): return
	_prepared[wanted] = true
	var screen := ELShaderPreparation.new()
	host.add_child(screen)
	if _prepared.size() == 1 and settings.values.menu_3d and LIVE_MENU.model_path() == LIVE_MENU.BUNDLED:
		var preview := LIVE_MENU.new()
		screen.add_child(preview)
		preview.prepare_preview()
	await screen._run(settings, traced, words)
	screen.queue_free()

## Only the start-up picture, for another wait before the menu; the caller
## frees it.
static func cover(host: Node) -> CanvasLayer:
	var screen := ELShaderPreparation.new()
	host.add_child(screen)
	screen.layer = LAYER - 1
	screen._build_cover()
	return screen

func _run(settings: ELSettings, traced: bool, words: String) -> void:
	var started := Time.get_ticks_msec()
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	var bar := _build_cover()
	var label := Label.new()
	label.text = words
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	label.offset_top = -52
	label.offset_bottom = -20
	label.add_theme_color_override("font_color", BAR_COLOR)
	label.hide()
	add_child(label)
	# The cover is on screen before the first long frame.
	await RenderingServer.frame_post_draw
	if _cancelled: return
	var port := _view(settings, traced)
	var nodes := looks(settings)
	var lights := _lights(settings, traced)
	var camera := port.get_node("Camera") as Camera3D
	# The viewport owns even the batches we have not drawn yet. Otherwise
	# quitting partway through leaves unattached meshes alive at renderer shutdown.
	for node in nodes:
		node.hide()
		port.add_child(node)
	var steps := ceili(nodes.size() / float(BATCH)) * lights.size()
	var step := 0
	for state in lights.size():
		for i in lights.size():
			for lamp: Node3D in lights[i]:
				if lamp.get_parent() == null: port.add_child(lamp)
				lamp.visible = lamp in lights[state]
		for first in range(0, nodes.size(), BATCH):
			for i in nodes.size():
				var node: Node3D = nodes[i]
				if i >= first and i < first + BATCH:
					if state == 0:
						node.position = Vector3((i % COLUMNS - (COLUMNS - 1) * 0.5) * 0.4, (i % BATCH) / COLUMNS * 0.35 - 0.2, 0)
					node.show()
				else: node.hide()
			await RenderingServer.frame_post_draw
			if _cancelled:
				camera.compositor = null
				return
			step += 1
			bar.size.x = get_viewport().get_visible_rect().size.x * step / steps
			if not label.visible and Time.get_ticks_msec() - started > WORDS_AFTER_MS: label.show()
	camera.compositor = null
	port.queue_free()
	print("Shaders prepared: %d looks in %d ms" % [nodes.size(), Time.get_ticks_msec() - started])

## The boot splash again, with a bar that fills.
func _build_cover() -> ColorRect:
	var back := ColorRect.new()
	back.color = ProjectSettings.get_setting("application/boot_splash/bg_color", Color.BLACK)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var path := String(ProjectSettings.get_setting("application/boot_splash/image", ""))
	if ResourceLoader.exists(path):
		var splash := TextureRect.new()
		splash.texture = load(path) as Texture2D
		splash.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		splash.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		splash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		splash.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(splash)
	# The interface's own shaders, under the cover's first picture.
	for material in canvas_looks():
		var rect := ColorRect.new()
		rect.size = Vector2(2, 2)
		rect.material = material
		rect.show_behind_parent = true
		back.add_child(rect)
	var bar := ColorRect.new()
	bar.color = BAR_COLOR
	bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	bar.offset_top = -BAR_HEIGHT
	bar.offset_right = 0
	add_child(bar)
	return bar

## A hidden view with the window's formats: pipelines follow those, not the
## size.
func _view(settings: ELSettings, traced: bool) -> SubViewport:
	var main := get_viewport()
	var port := SubViewport.new()
	port.own_world_3d = true
	port.size = Vector2i(320, 180)
	port.msaa_3d = main.msaa_3d
	port.screen_space_aa = main.screen_space_aa
	port.use_hdr_2d = main.use_hdr_2d
	port.use_debanding = main.use_debanding
	# The upscalers and the path tracer read motion vectors, which are shader
	# variants of their own; temporal smoothing asks for the same ones.
	port.use_taa = RenderingServer.get_current_rendering_method() == "forward_plus" and (traced or int(settings.values.get("upscaler", 0)) != 0)
	port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(port)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color.WHITE
	ELEffectLook.sync(environment)
	# The live main menu and contact shading use ambient occlusion. Once
	# anything has, the renderer keeps a further variant of every shader.
	if RenderingServer.get_current_rendering_method() == "forward_plus": environment.ssao_enabled = true
	var camera := Camera3D.new()
	camera.name = "Camera"
	camera.environment = environment
	camera.position = Vector3(0, 0, 2.5)
	port.add_child(camera)
	camera.current = true
	# A floor that receives the looks' shadows.
	var floor := MeshInstance3D.new()
	floor.mesh = PlaneMesh.new()
	floor.position.y = -0.4
	port.add_child(floor)
	if traced:
		var asks := CompositorEffect.new()
		asks.effect_callback_type = CompositorEffect.EFFECT_CALLBACK_TYPE_POST_OPAQUE
		asks.needs_normal_roughness = true
		asks.needs_motion_vectors = true
		camera.compositor = Compositor.new()
		camera.compositor.compositor_effects = [asks]
	return port

## The kinds of light the scenes have, each a list of lamps lit together. The
## Compatibility renderer has a shader variant for each; Forward+ makes all
## its variants from the fullest.
func _lights(settings: ELSettings, traced: bool) -> Array:
	var shadows := bool(settings.values.get("shadows", true)) and not traced
	var sun := _sun(shadows)
	sun.directional_shadow_blend_splits = true
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, 0.5, 1)
	var caster := OmniLight3D.new()
	caster.position = Vector3(0, 0.5, 1)
	caster.shadow_enabled = shadows
	var full := [sun, lamp, caster]
	if RenderingServer.get_current_rendering_method() != "gl_compatibility": return [full]
	# The adventure map's sun does not blend its splits.
	var map_sun := _sun(shadows)
	return [[sun], [map_sun], [sun, lamp], [map_sun, lamp], full]

func _sun(shadows: bool) -> DirectionalLight3D:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.shadow_enabled = shadows
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	return sun

# Looks ---------------------------------------------------------------------

## A node for every look on every kind of mesh it is drawn on.
static func looks(settings: ELSettings) -> Array[Node3D]:
	var meshes := {}
	for kind: int in [Kind.STILL, Kind.MORPH, Kind.SKY, Kind.TERRAIN, Kind.VERTEX_COLOURS]: meshes[kind] = _mesh(kind)
	var result: Array[Node3D] = []
	var add := func(material: Material, kinds: Array, casts := true) -> void:
		_kept.append(material)
		for kind: int in kinds:
			var node: GeometryInstance3D
			if kind in [Kind.COLOURS, Kind.CUSTOM, Kind.COLOURS_CUSTOM]:
				var multimesh := MultiMesh.new()
				multimesh.transform_format = MultiMesh.TRANSFORM_3D
				multimesh.use_colors = kind != Kind.CUSTOM
				multimesh.use_custom_data = kind != Kind.COLOURS
				multimesh.mesh = meshes[Kind.STILL]
				multimesh.instance_count = 1
				multimesh.set_instance_transform(0, Transform3D.IDENTITY)
				if multimesh.use_colors: multimesh.set_instance_color(0, Color.WHITE)
				node = MultiMeshInstance3D.new()
				node.multimesh = multimesh
			else:
				node = MeshInstance3D.new()
				node.mesh = meshes[kind]
			node.material_override = material
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if casts else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			result.append(node)
	var blank := ImageTexture.create_from_image(Image.create(4, 4, false, Image.FORMAT_RGBA8))
	var figures := [Kind.STILL, Kind.MORPH]
	var cull := [BaseMaterial3D.CULL_DISABLED, BaseMaterial3D.CULL_BACK]
	var cut := BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	var soft := BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	var alpha := BaseMaterial3D.TRANSPARENCY_ALPHA
	# Figures in battles (ELModel.build): cut-out and soft skins, one- and
	# two-sided, shaded, full-bright or metal; fading out (set_opacity) and as
	# the ghosts of a quick strike (ELMeleePlayback), without depth.
	for side: int in cull:
		for transparency: int in [cut, soft, alpha]:
			for unlit: bool in [false, true]:
				var material := _figure(blank, side, transparency, unlit)
				add.call(material, figures)
				if transparency == alpha:
					var ghost := material.duplicate() as StandardMaterial3D
					ghost.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
					add.call(ghost, figures, false)
			var metal := ELFigure.metal_material(_figure(blank, side, transparency, false), blank)
			add.call(metal, figures)
			if transparency == alpha:
				# A colourless creature fades unlit, its metal too.
				var pale := metal.duplicate() as StandardMaterial3D
				pale.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				add.call(pale, figures)
				var ghost := metal.duplicate() as StandardMaterial3D
				ghost.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
				add.call(ghost, figures, false)
	# The map's figures and scenery (ELAdventureScene): no shadows on them,
	# coloured per instance in fog, some with a painted glow.
	var baked := ELAdventureBakedLight.new()
	var wind := ELTreeWind.new()
	wind.enabled = bool(settings.values.get("animated_objects", true))
	for side: int in cull:
		for transparency: int in [cut, soft, alpha]:
			for coloured: bool in [false, true]:
				for glows: bool in [false, true]:
					var material := _figure(blank, side, transparency, false)
					material.disable_receive_shadows = true
					material.vertex_color_use_as_albedo = coloured
					if glows:
						material.emission_enabled = true
						material.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
						material.emission_texture = blank
					add.call(material, [Kind.COLOURS] if coloured else figures)
			var metal := ELFigure.metal_material(_figure(blank, side, transparency, false), blank)
			metal.disable_receive_shadows = true
			add.call(metal, figures)
			# Painted full-bright scenery and everything the wind moves.
			var painted := baked.material_for(_figure(blank, side, transparency, true))
			add.call(painted, [Kind.STILL, Kind.MORPH, Kind.COLOURS])
			add.call(wind.material_for(painted, Vector3.ZERO), [Kind.STILL, Kind.COLOURS])
			var plant := _figure(blank, side, transparency, false)
			add.call(wind.material_for(plant, Vector3.ZERO), [Kind.STILL, Kind.COLOURS])
			var map_plant := plant.duplicate() as StandardMaterial3D
			map_plant.disable_receive_shadows = true
			add.call(wind.material_for(map_plant, Vector3.ZERO), [Kind.STILL, Kind.COLOURS])
	# Spell models (ELCombatEffects): glowing, or fading.
	for side: int in cull:
		for unlit: bool in [false, true]:
			var glowing := _figure(blank, side, alpha, unlit)
			glowing.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			glowing.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			add.call(glowing, figures, false)
	var fading := StandardMaterial3D.new()
	fading.cull_mode = BaseMaterial3D.CULL_DISABLED
	fading.transparency = alpha
	fading.albedo_texture = blank
	add.call(fading, figures, false)
	# Plain ones: the first game's boats and random-map roads, the contact
	# shade under Kinet's city.
	add.call(ELFirstNavalVisuals._material(Color.WHITE), [Kind.STILL])
	add.call(ELFirstRandomMapRoads.road_material(), [Kind.VERTEX_COLOURS], false)
	var contact := StandardMaterial3D.new()
	contact.transparency = alpha
	contact.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	contact.albedo_texture = blank
	add.call(contact, [Kind.STILL], false)
	# Everything with a shader file of its own.
	for path in shader_files():
		var shader := load(path) as Shader
		if shader.get_mode() != Shader.MODE_SPATIAL: continue
		var kinds := [Kind.STILL]
		match path.get_file():
			"arena_lit.gdshader", "arena_lit_blend.gdshader", "arena_secondary.gdshader", "model_hit_flash.gdshader", "map_highlight.gdshader": kinds = figures
			"adventure_blob_shadow.gdshader", "arena_fireflies.gdshader": kinds = [Kind.CUSTOM, Kind.STILL]
			"adventure_terrain.gdshader": kinds = [Kind.TERRAIN]
		add.call(_shaded(shader), kinds, false)
	add.call(_shaded(ELArena.sky_shader(false)), [Kind.SKY], false)
	add.call(_shaded(ELArena.sky_shader(true)), [Kind.SKY], false)
	for shader: Shader in [ELArena.LIT_SHADER, ELArena.SECONDARY_SHADER]:
		add.call(wind.material_for(_shaded(shader), Vector3.ZERO), [Kind.STILL], false)
	add.call(_shaded(ELAllodsArenas._two_sided()), [Kind.STILL], false)
	# Particles: battles', the maps', Evil Islands', their shadows and blood.
	for additive: bool in [false, true]:
		add.call(_shaded(ELCombatEffects._shader(additive)), [Kind.CUSTOM], false)
		add.call(_shaded(ELAdventureEffects._shader(additive)), [Kind.CUSTOM], false)
	for kind: String in ["mix", "add"]: add.call(_shaded(ELAllodsParticles._shader(kind)), [Kind.COLOURS_CUSTOM], false)
	add.call(_shaded(ELAllodsParticles._shader("bolt")), [Kind.VERTEX_COLOURS], false)
	add.call(_shaded(ELParticleFile.shadow_shader()), [Kind.CUSTOM])
	for code: String in [ELCombatBlood.DROP_SHADER, ELCombatBlood.PRINT_SHADER]: add.call(_shaded(ELCombatBlood.shader(code)), [Kind.CUSTOM], false)
	# Text over figures, and the map's blazons.
	var label := Label3D.new()
	label.text = "+-0123456789/"
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	result.append(label)
	_kept.append(label.generate_triangle_mesh())
	var sprite := Sprite3D.new()
	sprite.texture = blank
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sprite.no_depth_test = true
	result.append(sprite)
	return result

## The interface's shaders: screen gamma, sharpening, movies, the minimap's
## fog and the spells that tint the whole screen.
static func canvas_looks() -> Array[ShaderMaterial]:
	var codes: Array[String] = [ELGammaLayer.SHADER, preload("res://src/render/sharpen_layer.gd").SHADER, ELMoviePlayer.SHADER,
		ELAdventureHud.MINIMAP_FOG, ELSecondAdventureHud.MINIMAP_FOG]
	var result: Array[ShaderMaterial] = []
	for code in codes:
		var shader := Shader.new()
		shader.code = code
		result.append(_shaded(shader))
	for additive: bool in [false, true]: result.append(_shaded(ELCombatEffects.fader_shader(additive)))
	for path in shader_files():
		var shader := load(path) as Shader
		if shader.get_mode() == Shader.MODE_CANVAS_ITEM: result.append(_shaded(shader))
	_kept.append_array(result)
	return result

static func shader_files() -> PackedStringArray:
	var result := PackedStringArray()
	for folder: String in SHADER_FOLDERS:
		for file in ResourceLoader.list_directory(folder):
			if file.ends_with(".gdshader"): result.append(folder.path_join(file))
	return result

static func _shaded(shader: Shader) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = shader
	return material

static func _figure(texture: Texture2D, side: int, transparency: int, unlit: bool) -> StandardMaterial3D:
	var material := ELFigure.material(texture, unlit)
	material.cull_mode = side as BaseMaterial3D.CullMode
	material.transparency = transparency as BaseMaterial3D.Transparency
	return material

## A small quad holding what that kind of the game's meshes holds: pipelines
## follow a mesh's channels.
static func _mesh(kind: int) -> ArrayMesh:
	var arrays := (func() -> Array:
		var quad := QuadMesh.new()
		quad.size = Vector2(0.3, 0.3)
		return quad.get_mesh_arrays()).call() as Array
	var count := (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	if kind in [Kind.SKY, Kind.TERRAIN]:
		var second := PackedVector2Array()
		second.resize(count)
		arrays[Mesh.ARRAY_TEX_UV2] = second
	if kind == Kind.SKY:
		arrays[Mesh.ARRAY_NORMAL] = null
		arrays[Mesh.ARRAY_TANGENT] = null
	if kind == Kind.VERTEX_COLOURS:
		var colours := PackedColorArray()
		colours.resize(count)
		colours.fill(Color.WHITE)
		arrays[Mesh.ARRAY_COLOR] = colours
		arrays[Mesh.ARRAY_TANGENT] = null
	var mesh := ArrayMesh.new()
	var shapes: Array[Array] = []
	if kind == Kind.MORPH:
		mesh.add_blend_shape("frame")
		var shape := []
		shape.resize(Mesh.ARRAY_MAX)
		for channel: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT]: shape[channel] = arrays[channel]
		shapes.append(shape.slice(0, 3))
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, shapes)
	return mesh
