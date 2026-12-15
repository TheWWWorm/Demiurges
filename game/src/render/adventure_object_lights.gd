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
const LIGHT_OWNER := &"map_light_owner"
const LIGHT_PRIMARY := &"map_light_primary"
const SOURCE_REGISTRY := preload("res://src/render/adventure_light_sources.gd")
const NIGHT_WINDOWS := &"map_night_windows"
const LIMIT := 8
const UPDATE_STEP := 0.1
## Lights entering or leaving the pool fade over this many seconds. Switched
## at full strength, panning the camera made lit objects pop on and off.
const FADE := 0.35
## A light already shown counts as this much nearer (squared distance) when
## the pool is refilled, so two sources at a similar distance do not trade
## places back and forth as the camera moves.
const KEEP_RANK := 0.6
var world: Node3D
var enabled := true
var lamps: Array[OmniLight3D] = []
var objects: Dictionary = {}
var effects: Array[ELAdventureEffects] = []
var lava: Array[Dictionary] = []
var _materials: Dictionary = {}
var _clock := 0.0
var _sent := PackedVector4Array()
var _receivers: Array[Dictionary] = []
var _receiver_buffer := PackedVector4Array()
## Pool members by source key: {"source", "weight", "target", "slot"}.
var _shown: Dictionary = {}

# Opening centres in the intact native atlases, in 512px coordinates
# (forts use 256px). Ruins, scaffolding and detached flags stay dark.
static func night_regions(model: String, part: String, texture: String) -> Array[Rect2]:
	var skin := ELArchive.key(texture).get_file().trim_suffix(".mmp")
	var pixels: Array[Rect2] = []
	var size := 512.0
	match ELArchive.key(model) + "/" + part + "/" + skin:
		"tebuca1/greencastle/greencastle00":
			pixels = [Rect2(72, 49, 11, 19), Rect2(95, 128, 10, 17), Rect2(113, 209, 11, 18)]
		"tebuca2/redcastle/redcastle00":
			for x: int in [34, 48, 129, 144, 168, 197, 250, 300, 313]: pixels.append(Rect2(x - 3, 199, 6, 9))
			for x: int in [17, 34, 72, 145, 194, 205, 267, 279, 293, 318]: pixels.append(Rect2(x - 3, 273, 6, 9))
			for x: int in [221, 242]: pixels.append(Rect2(x - 3, 348, 6, 9))
			for x: int in [285, 315, 344]: pixels.append(Rect2(x - 3, 405, 6, 8))
			for x: int in [476, 492]: pixels.append(Rect2(x - 3, 84, 6, 9))
		"tebuca3/blackcastle/blackcastle00":
			pixels = [Rect2(395, 245, 4, 25), Rect2(225, 260, 14, 15), Rect2(297, 94, 9, 9)]
		"tebuca4/castle/bluecastle00":
			pixels = [Rect2(27, 56, 7, 11), Rect2(26, 144, 9, 19), Rect2(172, 90, 8, 11),
				Rect2(237, 90, 8, 13), Rect2(222, 170, 8, 12), Rect2(215, 374, 6, 28)]
			for x: int in [83, 110]:
				for y: int in [212, 262]: pixels.append(Rect2(x - 4, y, 8, 13))
			for x: int in [311, 336, 360]: pixels.append(Rect2(x - 3, 304, 6, 13))
			for x: int in [115, 140, 165, 209, 234, 259]: pixels.append(Rect2(x - 4, 473, 8, 12))
		_:
			if not part in ["level1_fort", "level2_fort", "level3_fort"]: return []
			if not skin in ["guardtower00", "guardtower01", "guardtowerred", "guardtowerblue", "guardtowerblack", "guardtowergreen"]: return []
			size = 256.0
			pixels = [Rect2(95, 150, 6, 21), Rect2(123, 150, 6, 21), Rect2(107, 129, 7, 10)]
			if skin == "guardtowerblue": pixels.append(Rect2(109, 72, 4, 14))
			if skin == "guardtowergreen":
				pixels.append(Rect2(194, 42, 7, 21))
				for x: int in [34, 47, 60]: pixels.append(Rect2(x - 3, 73, 6, 6))
			else: pixels.append(Rect2(44, 81, 6, 13))
	for i in pixels.size(): pixels[i] = Rect2(pixels[i].position / size, pixels[i].size / size)
	return pixels

var _windows: Dictionary = {}
var _night := 0.0

func remember_windows(material: StandardMaterial3D) -> void:
	if not material.has_meta(NIGHT_WINDOWS): return
	_windows[material] = true
	material.emission_energy_multiplier = _night

func set_gain(gain: float) -> void:
	var strength := 1.0 - smoothstep(0.15, 0.65, gain)
	if is_equal_approx(strength, _night): return
	_night = strength
	for material: StandardMaterial3D in _windows: material.emission_energy_multiplier = _night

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
		var modes: Array = patch.get("modes", []).duplicate()
		var windows := night_regions(model.template, name, skin)
		for window: Rect2 in windows:
			regions.append(window)
			modes.append("window")
		if not whole and regions.is_empty(): continue
		if not skin.is_empty() and model.profile.texture(skin) != source.albedo_texture: continue
		var key := [source.albedo_texture, source.albedo_color, source.transparency, source.cull_mode, source.alpha_scissor_threshold, source.texture_repeat,
			source.shading_mode, source.has_meta(ELFigure.AUTHORED_FULLBRIGHT), source.blend_mode, source.depth_draw_mode,
			source.uv1_scale, source.uv1_offset, source.vertex_color_use_as_albedo, whole, regions, modes]
		if not _materials.has(key): _materials[key] = _emission_material(source, regions, whole, modes)
		var prepared: Dictionary = _materials[key]
		if prepared.is_empty(): continue
		part.material_override = prepared.material
		if not windows.is_empty(): remember_windows(prepared.material)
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
			sources.append({"at": source_point.at, "night": not windows.is_empty(), "colour": source_point.colour, "range": 8.0 if whole else 6.0, "energy": (1.0 if whole else 1.4) if patch.get("lamp", true) else 0.0, "part": name})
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
	var windows := modes.has("window")
	# Index sparse slits once instead of testing every texel against every slit.
	var mask := PackedByteArray()
	if not whole:
		mask.resize(image.get_width() * image.get_height())
		var size := Vector2(image.get_size())
		for i in regions.size():
			var rect := regions[i]
			for y in range(maxi(0, ceili(rect.position.y * size.y - 0.5)), mini(image.get_height(), ceili(rect.end.y * size.y - 0.5))):
				for x in range(maxi(0, ceili(rect.position.x * size.x - 0.5)), mini(image.get_width(), ceili(rect.end.x * size.x - 0.5))):
					var at := y * image.get_width() + x
					if mask[at] == 0: mask[at] = i + 1
	var sample_step := maxi(1, maxi(image.get_width(), image.get_height()) / 64)
	for y in image.get_height():
		for x in image.get_width():
			var region := 0 if whole else mask[y * image.get_width() + x] - 1
			if region < 0: continue
			var uv := (Vector2(x, y) + Vector2.ONE * 0.5) / Vector2(image.get_size())
			var colour := image.get_pixel(x, y)
			var mode := str(modes[region]) if region < modes.size() else "warm"
			var amount := colour.a if whole else source_amount(colour, mode)
			if not whole and mode == "round_warm":
				var relative := (uv - regions[region].position) / regions[region].size - Vector2.ONE * 0.5
				amount *= 1.0 - smoothstep(0.35, 0.48, relative.length())
			if mode == "window":
				var radius := ((uv - regions[region].get_center()) / regions[region].size).length()
				amount = colour.a * (1.0 - smoothstep(0.24, 0.56, radius)) * (1.0 - smoothstep(0.14, 0.38, colour.v))
			if amount <= 0.0: continue
			var linear := Color(1.0, 0.42, 0.105) if mode == "window" else colour.srgb_to_linear()
			var emission := (linear * amount).linear_to_srgb()
			emitted.set_pixel(x, y, emission)
			var remainder := (linear * (1.0 - amount)).linear_to_srgb()
			remainder.a = colour.a
			if not windows: diffuse.set_pixel(x, y, remainder)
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
	if windows: material.set_meta(NIGHT_WINDOWS, true)
	else: material.albedo_texture = ImageTexture.create_from_image(diffuse)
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
	objects[uid] = {"item": item, "sources": sources, "placement": placement, "unit": bool(model.get_meta(UNIT_SOURCE, false)),
		"owner": "object:%d" % uid, "primary": _primary_source(sources)}
	_clock = UPDATE_STEP

## A repeated atlas can yield many genuine mesh samples on one small mine.
## Its first lamp uses one actual central sample, chosen once, rather than
## jumping between faces as the camera moves. No colour/energy is combined.
static func _primary_source(sources: Array) -> int:
	var center := Vector3.ZERO
	var count := 0
	for source: Dictionary in sources:
		if float(source.energy) <= 0.0: continue
		center += source.at
		count += 1
	if count == 0: return -1
	center /= float(count)
	var best := -1
	var distance := INF
	for i in sources.size():
		if float(sources[i].energy) <= 0.0: continue
		var gap := (sources[i].at as Vector3).distance_squared_to(center)
		if gap < distance:
			best = i
			distance = gap
	return best

func _process(delta: float) -> void:
	_clock += delta
	var fading := false
	for key: String in _shown.keys():
		var entry: Dictionary = _shown[key]
		if entry.weight == entry.target: continue
		entry.weight = move_toward(entry.weight, entry.target, delta / FADE)
		if entry.weight <= 0.0 and entry.target <= 0.0: _shown.erase(key)
		fading = true
	if _clock >= UPDATE_STEP:
		_clock = 0.0
		sync(false)
	elif fading: _apply()

static func _source_key(source: Dictionary) -> String:
	return "%s|%s|%s" % [source.owner, source.get("piece", 0), source.order]

## Chooses the pool's sources. `instant` (loading, scripted checks) shows the
## choice at once; the per-frame update fades lights in and out instead.
func sync(instant := true) -> void:
	if not is_instance_valid(world) or not is_inside_tree(): return
	var camera := get_viewport().get_camera_3d()
	var frustum: Array[Plane] = []
	if camera != null: frustum = camera.get_frustum()
	var eye := camera.global_position if camera != null else Vector3.ZERO
	var selected: Array[Dictionary] = []
	if enabled and world.is_visible_in_tree():
		for uid: int in objects:
			var entry: Dictionary = objects[uid]
			if not entry.has("owner"):
				entry.owner = "object:%d" % uid
				entry.primary = _primary_source(entry.sources)
			var item: Dictionary = entry.item
			if not item.get("alive", true) or not item.get("placed", true) or not item.get("visible", true): continue
			if world.fog_session != null and not ELFog.shown(world.fog_session, world.fog_player, item): continue
			var current: Variant = world.object_models.get(uid)
			if entry.unit and (not is_instance_valid(current) or not current.is_visible_in_tree()): continue
			var placement: Transform3D = current.transform if is_instance_valid(current) else entry.placement
			for index in entry.sources.size():
				var source: Dictionary = entry.sources[index]
				if float(source.energy) <= 0.0: continue
				if _night <= 0.0 and source.get("night", false): continue
				var at: Vector3 = placement * source.at
				if ELAdventureEffects.outside_frustum(frustum, at, float(source.range)): continue
				var light := source.duplicate()
				if source.get("night", false): light.energy *= _night
				light.at = at
				light.rank = eye.distance_squared_to(at)
				light.owner = entry.owner
				light.order = 0 if index == entry.primary else index + 1
				selected.append(light)
		for index in lava.size():
			var source: Dictionary = lava[index]
			var at: Vector3 = source.at
			if world.fog_session != null and ELFog.tile_state(world.fog_session, world.fog_player, Vector2i(at.x / ELAdventureTerrain.CELL, -at.z / ELAdventureTerrain.CELL)) == ELFog.UNEXPLORED: continue
			if ELAdventureEffects.outside_frustum(frustum, at, float(source.range)): continue
			var light := source.duplicate()
			light.rank = eye.distance_squared_to(at) + 32.0
			light.owner = "lava:%d" % index
			light.order = 0
			selected.append(light)
		for provider: ELAdventureEffects in effects:
			if not is_instance_valid(provider): continue
			var groups := {}
			for glow: Array in provider.glow_sources(false, true, frustum, true):
				var part: String = glow[7]
				if not groups.has(part): groups[part] = []
				groups[part].append(glow)
			for part: String in groups:
				# Preserve each original effect's merge/energy calculation. Ring
				# pieces share an allocation owner, not a new combined emitter.
				var glows := ELGlowLights.merged(groups[part])
				for index in glows.size():
					var glow: Array = glows[index]
					var colour: Vector3 = glow[2]
					var peak := maxf(colour.x, maxf(colour.y, colour.z))
					if peak <= 0.0001: continue
					var tint := colour / peak
					selected.append({"at": glow[0], "colour": Color(tint.x, tint.y, tint.z),
						"energy": ELGlowLights.ENERGY_LIMIT * (1.0 - exp(-peak * ELGlowLights.ENERGY_RISE)),
						"range": ELGlowLights.REACH + clampf(float(glow[1]), 0.1, 3.0) * 3.0,
						"rank": eye.distance_squared_to(glow[0]), "inferred": true, "owner": glow[6], "piece": glow[8], "order": index})
	for light: Dictionary in selected:
		var held: Dictionary = _shown.get(_source_key(light), {})
		if not held.is_empty() and held.target > 0.0: light.rank = float(light.rank) * KEEP_RANK
	selected = _fair_selection(selected)
	_retarget(selected, instant)
	_apply()

func _retarget(selected: Array[Dictionary], instant: bool) -> void:
	var wanted := {}
	for source: Dictionary in selected: wanted[_source_key(source)] = source
	if instant:
		_shown.clear()
		for source: Dictionary in selected:
			_shown[_source_key(source)] = {"source": source, "weight": 1.0, "target": 1.0, "slot": _shown.size()}
		return
	var used := {}
	for key: String in _shown:
		var entry: Dictionary = _shown[key]
		entry.target = 1.0 if wanted.has(key) else 0.0
		if wanted.has(key): entry.source = wanted[key]
		used[int(entry.slot)] = true
	# A newcomer takes a free lamp; with all eight still lit or fading out it
	# waits for a later update, so the pool never exceeds its budget.
	for source: Dictionary in selected:
		var key := _source_key(source)
		if _shown.has(key): continue
		var slot := 0
		while used.has(slot): slot += 1
		if slot >= LIMIT: break
		used[slot] = true
		_shown[key] = {"source": source, "weight": 0.0, "target": 1.0, "slot": slot}

func _apply() -> void:
	var camera := get_viewport().get_camera_3d()
	var frustum: Array[Plane] = []
	if camera != null: frustum = camera.get_frustum()
	var eye := camera.global_position if camera != null else Vector3.ZERO
	var by_slot := {}
	for entry: Dictionary in _shown.values(): by_slot[int(entry.slot)] = entry
	var count := 0
	for slot: int in by_slot: count = maxi(count, slot + 1)
	while lamps.size() < count:
		var lamp := OmniLight3D.new()
		lamp.shadow_enabled = false
		lamp.omni_attenuation = 0.5
		lamp.light_specular = 0.25
		add_child(lamp)
		lamps.append(lamp)
	for i in lamps.size():
		var lamp := lamps[i]
		var entry: Dictionary = by_slot.get(i, {})
		lamp.visible = not entry.is_empty() and float(entry.weight) > 0.0
		if not lamp.visible: continue
		var source: Dictionary = entry.source
		lamp.set_meta(INFERRED_GLOW, bool(source.get("inferred", false)))
		lamp.set_meta(LIGHT_OWNER, source.owner)
		lamp.set_meta(LIGHT_PRIMARY, source.primary and float(entry.target) > 0.0)
		lamp.position = source.at
		lamp.light_color = (source.colour as Color).linear_to_srgb()
		lamp.light_energy = float(source.energy) * smoothstep(0.0, 1.0, float(entry.weight))
		lamp.omni_range = source.range
	# Native actor particles already have their own bounded, smoothed raster
	# lamp pool. The terrain and painted scenery bypass Godot's omni pass, so
	# forward those existing lamps; never create a second Omni for the actor.
	_receivers.clear()
	if enabled and world.is_visible_in_tree():
		for lamp: OmniLight3D in lamps: _receiver(lamp, eye, frustum)
		for provider: ELAdventureEffects in effects:
			if not is_instance_valid(provider): continue
			for lamp: OmniLight3D in provider.raster_glow_lamps(): _receiver(lamp, eye, frustum)
			for lamp: OmniLight3D in provider.lights.values(): _receiver(lamp, eye, frustum)
	var ground := _receiver_payload()
	if ground != _sent and is_instance_valid(world.terrain) and world.terrain.material != null:
		_sent = ground.duplicate()
		world.terrain.material.set_shader_parameter("object_light_count", ground.size() / 2)
		var padded := ground.duplicate()
		padded.resize(LIMIT * 2)
		world.terrain.material.set_shader_parameter("object_lights", padded)
	# Native spec lamps keep their original LightMap falloff on the ground.
	# Only the painted mesh receiver needs them in this second payload.
	if enabled and world.is_visible_in_tree():
		for provider: ELAdventureEffects in effects:
			if not is_instance_valid(provider): continue
			for entry: Dictionary in provider._spec_lights.values(): _receiver(entry.node, eye, frustum)
	world.baked_light.set_lights(_receiver_payload())

## Give each distinct object/effect its stable primary before repeated mesh
## samples receive spare slots. This keeps one 25-sample mine from occupying
## all eight lamps while a visible shrine beside it receives none.
static func _fair_selection(candidates: Array[Dictionary]) -> Array[Dictionary]:
	var first := {}
	var extras: Array[Dictionary] = []
	for source: Dictionary in candidates:
		source.primary = false
		if not first.has(source.owner): first[source.owner] = source
		elif _source_before(source, first[source.owner]):
			extras.append(first[source.owner])
			first[source.owner] = source
		else: extras.append(source)
	var selected: Array[Dictionary] = []
	selected.assign(first.values())
	for source: Dictionary in selected: source.primary = true
	selected.sort_custom(_nearer)
	if selected.size() > LIMIT: selected.resize(LIMIT)
	if selected.size() < LIMIT:
		extras.sort_custom(_nearer)
		selected.append_array(extras.slice(0, LIMIT - selected.size()))
	return selected

static func _source_before(a: Dictionary, b: Dictionary) -> bool:
	var a_piece := int(a.get("piece", 0))
	var b_piece := int(b.get("piece", 0))
	if a_piece != b_piece: return a_piece < b_piece
	return int(a.order) < int(b.order)

static func _nearer(a: Dictionary, b: Dictionary) -> bool:
	if float(a.rank) != float(b.rank): return float(a.rank) < float(b.rank)
	if a.owner != b.owner: return str(a.owner) < str(b.owner)
	return _source_before(a, b)

## Keep at most eight live references while selecting, even on large maps.
## The same lamp may be exposed by two providers; it contributes only once.
func _receiver(lamp: OmniLight3D, eye: Vector3, frustum: Array[Plane]) -> void:
	if not is_instance_valid(lamp) or lamp.is_queued_for_deletion() or not lamp.is_visible_in_tree() or lamp.light_energy <= 0.0 or lamp.omni_range <= 0.0: return
	var at := lamp.global_position
	if ELAdventureEffects.outside_frustum(frustum, at, lamp.omni_range): return
	var rank := eye.distance_squared_to(at)
	var extra := not bool(lamp.get_meta(LIGHT_PRIMARY, true))
	var index := _receivers.size()
	for i in _receivers.size():
		if _receivers[i].lamp == lamp: return
		# The second receiver budget also shares native actor/script/spec
		# lamps. A nearer duplicate sample must not evict another primary.
		if (not extra and _receivers[i].extra) or (extra == _receivers[i].extra and rank < float(_receivers[i].rank)):
			index = mini(index, i)
	if index >= LIMIT: return
	_receivers.insert(index, {"lamp": lamp, "rank": rank, "extra": extra})
	if _receivers.size() > LIMIT: _receivers.resize(LIMIT)

func _receiver_payload() -> PackedVector4Array:
	_receiver_buffer.resize(_receivers.size() * 2)
	for i in _receivers.size():
		var lamp: OmniLight3D = _receivers[i].lamp
		var at := lamp.global_position
		var colour := lamp.light_color.srgb_to_linear() * lamp.light_energy
		_receiver_buffer[i * 2] = Vector4(at.x, at.y, at.z, lamp.omni_range)
		_receiver_buffer[i * 2 + 1] = Vector4(colour.r, colour.g, colour.b, 0.0)
	return _receiver_buffer
