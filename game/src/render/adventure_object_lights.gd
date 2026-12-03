class_name ELAdventureObjectLights
extends Node3D
## Verified flames, lamps, energy and crystal details in original map art.
## Neither an object type nor a native Magic material by itself makes it a
## source. One bounded pool serves those details and native particle glows.
const SOURCES := &"map_light_sources"
const LAMP_SOURCES := &"map_light_lamps"
const UNIT_SOURCE := &"map_light_unit"
const MASKED_EMISSION := &"map_masked_emission"
const INFERRED_GLOW := &"pt_inferred_glow"
const SOURCE_REGISTRY := preload("res://src/render/adventure_light_sources.gd")
const LIMIT := 8
const UPDATE_STEP := 0.1
var world: Node3D
var enabled := true
var lamps: Array[OmniLight3D] = []
var objects: Dictionary = {}
var effects: Array[ELAdventureEffects] = []
var lava: Array[Dictionary] = []
var _materials: Dictionary = {}
var _clock := 0.0
var _sent := PackedVector4Array()

## The small luminous details have different atlas positions in each edition.
## These rectangles cover only the glass/furnace opening, never the walls.
static func window_regions(edition: String, model: String, part: String, texture := "") -> Array[Rect2]:
	if part != "base": return []
	var skin := ELArchive.key(texture).get_file().trim_suffix(".mmp")
	match ELArchive.key(model):
		"tebumash2":
			if not skin.is_empty() and skin != "spellshop00": return []
			if edition == "el2": return [Rect2(0.081, 0.888, 0.088, 0.052)]
			return [Rect2(0.418, 0.359, 0.074, 0.082)]
		"tebumash5":
			if not skin.is_empty() and skin != ("spellshop10" if edition == "el2" else "spellshop01"): return []
			return [Rect2(0.738, 0.766, 0.117, 0.109)]
	return []

static func animated_source(model: String, part: String, wave: String) -> bool:
	model = ELArchive.key(model)
	wave = ELArchive.key(wave).get_file().trim_suffix(".mmp")
	return (model == "tebuca5" and part == "lava" and wave == "lava_ani") or (model in ["tebumash3", "tebumash6", "tebumash9"] and part == "fx" and wave in ["teleport_1", "teleport_2", "teleport_3"])

func dress(model: ELModel, definition: Dictionary) -> void:
	var sources: Array[Dictionary] = []
	for name: String in model.parts:
		var part: MeshInstance3D = model.parts[name]
		var source := part.material_override as StandardMaterial3D
		if source == null or source.albedo_texture == null or part.mesh == null: continue
		var wave := str(definition.get("wave", ""))
		# A missing animated sheet falls back to the building's ordinary atlas
		# in ELModel. Never turn those unrelated fallback pixels into a source.
		var whole := animated_source(model.template, name, wave) and model.profile.texture(wave) == source.albedo_texture
		var skin := str(definition.get("texture", ""))
		if not wave.is_empty() and model.profile.texture(wave) == source.albedo_texture: skin = wave
		var patch := SOURCE_REGISTRY.patch(model.profile.id, model.template, name, skin)
		whole = whole or bool(patch.get("whole", false))
		var regions: Array[Rect2] = []
		regions.assign(patch.get("regions", window_regions(model.profile.id, model.template, name, skin)))
		var modes: Array = patch.get("modes", [])
		if not whole and regions.is_empty(): continue
		if not skin.is_empty() and model.profile.texture(skin) != source.albedo_texture: continue
		var key := [source.albedo_texture, source.albedo_color, source.transparency, source.cull_mode, source.alpha_scissor_threshold, source.texture_repeat,
			source.shading_mode, source.has_meta(ELFigure.AUTHORED_FULLBRIGHT), source.blend_mode, source.depth_draw_mode,
			source.uv1_scale, source.uv1_offset, source.vertex_color_use_as_albedo, whole, regions, modes]
		if not _materials.has(key): _materials[key] = _emission_material(source, regions, whole, modes)
		var prepared: Dictionary = _materials[key]
		if prepared.is_empty(): continue
		part.material_override = prepared.material
		var positions: Array[Dictionary] = []
		if whole:
			positions.append({"at": part.transform * part.get_aabb().get_center(), "colour": prepared.colour})
		else:
			for lobe: Dictionary in prepared.lobes:
				var points := _source_points(part, lobe.uv)
				# A crystal island can cover only part of its atlas rectangle.
				# Fall back to an actually luminous texel on this mesh, never to
				# the model centre or the dark gap between texture islands.
				if points.is_empty():
					for sample: Vector2 in lobe.samples:
						points = _source_points(part, sample)
						if not points.is_empty(): break
				if points.is_empty():
					# Tiny reactor panels can sample only a few source pixels,
					# between the coarse probes. Search actual mask pixels once
					# at build time; none of this work runs with the lamp update.
					var mask_image: Image = prepared.material.emission_texture.get_image()
					var size := Vector2(mask_image.get_size())
					var area := Rect2i(lobe.region.position * size, lobe.region.size * size).intersection(Rect2i(Vector2i.ZERO, mask_image.get_size()))
					for y in range(area.position.y, area.end.y):
						for x in range(area.position.x, area.end.x):
							var colour := mask_image.get_pixel(x, y)
							if maxf(colour.r, maxf(colour.g, colour.b)) < 0.02: continue
							points = _source_points(part, (Vector2(x, y) + Vector2.ONE * 0.5) / size)
							if not points.is_empty(): break
						if not points.is_empty(): break
				for point: Vector3 in points: positions.append({"at": point, "colour": lobe.colour})
		for source_point: Dictionary in positions:
			sources.append({"at": source_point.at, "colour": source_point.colour, "range": 8.0 if whole else 6.0, "energy": (1.0 if whole else 1.4) if patch.get("lamp", true) else 0.0, "part": name})
	model.set_meta(SOURCES, sources)
	model.set_meta(UNIT_SOURCE, bool(definition.get("unit", false)))
	if definition.get("unit", false) and not sources.is_empty():
		# A decorated figure can repeat one source atlas on several limbs.
		# Keep one restrained lamp following the actor, not one per triangle
		# or panel. Its sampled material emissions remain separate.
		var center := Vector3.ZERO
		var tint := Color(0, 0, 0, 0)
		for source: Dictionary in sources:
			center += source.at
			tint += source.colour
		model.set_meta(LAMP_SOURCES, [{"at": center / sources.size(), "colour": tint / float(sources.size()), "range": 6.0, "energy": 0.9}])
	else:
		model.set_meta(LAMP_SOURCES, sources)

## Scene-owned copies split emission out of the texture. Daylight does not
## add a second copy of the bright window, and the original atlas stays intact.
static func _emission_material(source: StandardMaterial3D, regions: Array[Rect2], whole: bool, modes: Array = []) -> Dictionary:
	var image := ELTexture.uncompressed(source.albedo_texture.get_image())
	if image == null: return {}
	image = image.duplicate()
	image.clear_mipmaps()
	image.convert(Image.FORMAT_RGBA8)
	var diffuse := image.duplicate()
	var emitted := Image.create(image.get_width(), image.get_height(), false, Image.FORMAT_RGB8)
	var sum := Color(0, 0, 0, 0)
	var uv_sum := Vector2.ZERO
	var weight := 0.0
	var lobes: Array[Dictionary] = []
	for i in maxi(1, regions.size()): lobes.append({"uv": Vector2.ZERO, "colour": Color(0, 0, 0, 0), "weight": 0.0, "samples": [], "region": regions[i] if not regions.is_empty() else Rect2(0, 0, 1, 1)})
	var sample_step := maxi(1, maxi(image.get_width(), image.get_height()) / 64)
	for y in image.get_height():
		for x in image.get_width():
			var uv := (Vector2(x, y) + Vector2.ONE * 0.5) / Vector2(image.get_size())
			var region := 0 if whole else -1
			if not whole:
				for i in regions.size():
					if regions[i].has_point(uv):
						region = i
						break
			if region < 0: continue
			var colour := image.get_pixel(x, y)
			var mode := str(modes[region]) if region < modes.size() else "warm"
			var amount := colour.a if whole else source_amount(colour, mode)
			if not whole and mode == "round_warm":
				var relative := (uv - regions[region].position) / regions[region].size - Vector2.ONE * 0.5
				amount *= 1.0 - smoothstep(0.35, 0.48, relative.length())
			if amount <= 0.0: continue
			var linear := colour.srgb_to_linear()
			var emission := (linear * amount).linear_to_srgb()
			emitted.set_pixel(x, y, emission)
			var remainder := (linear * (1.0 - amount)).linear_to_srgb()
			remainder.a = colour.a
			diffuse.set_pixel(x, y, remainder)
			var brightness := maxf(linear.r, maxf(linear.g, linear.b)) * amount
			sum += linear * brightness
			uv_sum += uv * brightness
			weight += brightness
			lobes[region].uv += uv * brightness
			lobes[region].colour += linear * brightness
			lobes[region].weight += brightness
			if not whole and x % sample_step == 0 and y % sample_step == 0 and amount > 0.25:
				lobes[region].samples.append(uv)
	if weight < 0.0001: return {}
	lobes = lobes.filter(func(lobe: Dictionary) -> bool: return float(lobe.weight) > 0.0001)
	for lobe: Dictionary in lobes:
		lobe.uv /= lobe.weight
		lobe.colour = (lobe.colour as Color) / float(lobe.weight) * source.albedo_color.srgb_to_linear()
	diffuse.generate_mipmaps()
	emitted.generate_mipmaps()
	var material := source.duplicate() as StandardMaterial3D
	material.albedo_texture = ImageTexture.create_from_image(diffuse)
	material.emission_enabled = true
	material.emission = source.albedo_color
	material.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	material.emission_texture = ImageTexture.create_from_image(emitted)
	material.emission_energy_multiplier = 1.0
	if whole:
		material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
		material.remove_meta(ELFigure.AUTHORED_FULLBRIGHT)
	elif source.has_meta(ELFigure.AUTHORED_FULLBRIGHT):
		material.set_meta(MASKED_EMISSION, true)
	return {"material": material, "colour": Color(sum.r / weight, sum.g / weight, sum.b / weight) * source.albedo_color.srgb_to_linear(), "uv": uv_sum / weight, "lobes": lobes}

static func source_amount(colour: Color, mode: String) -> float:
	var high := maxf(colour.r, maxf(colour.g, colour.b))
	var low := minf(colour.r, minf(colour.g, colour.b))
	if mode == "bright": return colour.a * smoothstep(0.08, 0.65, high)
	if mode == "arc": return colour.a * smoothstep(0.48, 0.9, high)
	if mode == "cyan": return colour.a * smoothstep(0.31, 0.8, high) * smoothstep(0.10, 0.18, colour.g - colour.r) * smoothstep(0.15, 0.23, colour.b - colour.r)
	if mode == "red_core": return colour.a * smoothstep(0.5, 0.85, colour.r) * smoothstep(0.07, 0.18, colour.r - colour.b)
	if mode == "green_core": return colour.a * smoothstep(0.5, 0.85, colour.g) * smoothstep(0.078, 0.2, colour.g - colour.r) * smoothstep(0.039, 0.15, colour.g - colour.b)
	if mode == "cool": return colour.a * smoothstep(0.12, 0.7, high) * maxf(smoothstep(0.02, 0.24, maxf(colour.g, colour.b) - colour.r), smoothstep(0.7, 0.95, low))
	if mode == "colour": return colour.a * smoothstep(0.12, 0.7, high) * maxf(smoothstep(0.15, 0.55, (high - low) / maxf(high, 0.001)), smoothstep(0.7, 0.95, low))
	return colour.a * smoothstep(0.18, 0.7, colour.r) * smoothstep(0.02, 0.25, colour.r - colour.b)

## Locate the painted source on the actual mesh, including repeated windows.
## A point on a wall is offset along its normal so its lamp is outside it.
static func _source_points(part: MeshInstance3D, point: Vector2) -> Array[Vector3]:
	var result: Array[Vector3] = []
	var arrays: Array = part.mesh.get_meta("source_arrays", [])
	if arrays.is_empty(): return result
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for i in range(0, indices.size(), 3):
		var a := indices[i]
		var b := indices[i + 1]
		var c := indices[i + 2]
		var ab := uv[b] - uv[a]
		var ac := uv[c] - uv[a]
		var det := ab.cross(ac)
		if absf(det) < 0.000001: continue
		var w := point - uv[a]
		var wb := w.cross(ac) / det
		var wc := ab.cross(w) / det
		if wb < -0.001 or wc < -0.001 or wb + wc > 1.001: continue
		var normal := (vertices[c] - vertices[a]).cross(vertices[b] - vertices[a]).normalized()
		var at := part.transform * (vertices[a] + (vertices[b] - vertices[a]) * wb + (vertices[c] - vertices[a]) * wc + normal * 0.25)
		if result.all(func(other: Vector3) -> bool: return other.distance_squared_to(at) > 0.25): result.append(at)
	return result

func remember(uid: int, item: Dictionary, model: ELModel, placement: Transform3D) -> void:
	var sources: Array = model.get_meta(LAMP_SOURCES, model.get_meta(SOURCES, []))
	if sources.is_empty():
		objects.erase(uid)
		return
	objects[uid] = {"item": item, "sources": sources, "placement": placement, "unit": bool(model.get_meta(UNIT_SOURCE, false))}
	_clock = UPDATE_STEP

func _process(delta: float) -> void:
	_clock += delta
	if _clock < UPDATE_STEP: return
	_clock = 0.0
	sync()

func sync() -> void:
	if not is_instance_valid(world) or not is_inside_tree(): return
	var camera := get_viewport().get_camera_3d()
	var frustum: Array[Plane] = []
	if camera != null: frustum = camera.get_frustum()
	var eye := camera.global_position if camera != null else Vector3.ZERO
	var selected: Array[Dictionary] = []
	if enabled and world.is_visible_in_tree():
		for uid: int in objects:
			var entry: Dictionary = objects[uid]
			var item: Dictionary = entry.item
			if not item.get("alive", true) or not item.get("placed", true) or not item.get("visible", true): continue
			if world.fog_session != null and not ELFog.shown(world.fog_session, world.fog_player, item): continue
			var current: Variant = world.object_models.get(uid)
			if entry.unit and (not is_instance_valid(current) or not current.is_visible_in_tree()): continue
			var placement: Transform3D = current.transform if is_instance_valid(current) else entry.placement
			for source: Dictionary in entry.sources:
				if float(source.energy) <= 0.0: continue
				var at: Vector3 = placement * source.at
				if frustum.any(func(plane: Plane) -> bool: return plane.distance_to(at) > float(source.range)): continue
				var light := source.duplicate()
				light.at = at
				light.rank = eye.distance_squared_to(at)
				selected.append(light)
		for source: Dictionary in lava:
			var at: Vector3 = source.at
			if world.fog_session != null and ELFog.tile_state(world.fog_session, world.fog_player, Vector2i(at.x / ELAdventureTerrain.CELL, -at.z / ELAdventureTerrain.CELL)) == ELFog.UNEXPLORED: continue
			if frustum.any(func(plane: Plane) -> bool: return plane.distance_to(at) > float(source.range)): continue
			var light := source.duplicate()
			light.rank = eye.distance_squared_to(at) + 32.0
			selected.append(light)
		for provider: ELAdventureEffects in effects:
			if not is_instance_valid(provider): continue
			for glow: Array in ELGlowLights.merged(provider.glow_sources(false, true, frustum)):
				var colour: Vector3 = glow[2]
				var peak := maxf(colour.x, maxf(colour.y, colour.z))
				if peak <= 0.0001: continue
				var tint := colour / peak
				selected.append({"at": glow[0], "colour": Color(tint.x, tint.y, tint.z),
					"energy": ELGlowLights.ENERGY_LIMIT * (1.0 - exp(-peak * ELGlowLights.ENERGY_RISE)),
					"range": ELGlowLights.REACH + clampf(float(glow[1]), 0.1, 3.0) * 3.0,
					"rank": eye.distance_squared_to(glow[0]), "inferred": true})
	selected.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.rank) < float(b.rank))
	if selected.size() > LIMIT: selected.resize(LIMIT)
	while lamps.size() < selected.size():
		var lamp := OmniLight3D.new()
		lamp.shadow_enabled = false
		lamp.omni_attenuation = 0.5
		lamp.light_specular = 0.25
		add_child(lamp)
		lamps.append(lamp)
	var ground := PackedVector4Array()
	for i in lamps.size():
		var lamp := lamps[i]
		lamp.visible = i < selected.size()
		if not lamp.visible: continue
		var source := selected[i]
		lamp.set_meta(INFERRED_GLOW, bool(source.get("inferred", false)))
		lamp.position = source.at
		lamp.light_color = (source.colour as Color).linear_to_srgb()
		lamp.light_energy = source.energy
		lamp.omni_range = source.range
		var colour: Color = source.colour * source.energy
		ground.append(Vector4(lamp.position.x, lamp.position.y, lamp.position.z, lamp.omni_range))
		ground.append(Vector4(colour.r, colour.g, colour.b, 0.0))
	if ground != _sent and is_instance_valid(world.terrain) and world.terrain.material != null:
		_sent = ground
		world.terrain.material.set_shader_parameter("object_light_count", ground.size() / 2)
		ground.resize(LIMIT * 2)
		world.terrain.material.set_shader_parameter("object_lights", ground)
