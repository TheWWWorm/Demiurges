class_name ELAdventureTerrain
extends Node3D
const CELL := 2.0
const CHUNK := 16
# Four source border texels keep each tile isolated through mip level two.
# Both editions' atlas pitches are multiples of four (48 and 96).
const GUTTER := 4
## Only scenery and figures are visible to the reflected camera. The terrain,
## fog apron and selection markers all live on the main camera's layers.
const REFLECTION_LAYER := 1 << 16
var painted_roads := false
var atlas: Texture2D
var material: ShaderMaterial
var errors: Array[String] = []
var combinations := 0
var animation_frames := 0
var build_usec := 0
var _tiles: ELTileSet
var _cache: Dictionary
var _corners: PackedByteArray
var _grid_size: Vector2i
var _water_bounds: Array[AABB] = []
var _reflection: SubViewport
var _mirror_camera: Camera3D
var _mirror_active := false
## Authored lava coverage and premultiplied radiance, shared with the tracer.
## The map owns one bounded texture; moving the camera never rebuilds it.
var lava_emission: Texture2D
var lava_bounds := Vector2.ZERO
var lava_sources: Array[Dictionary] = []
const LAVA_SAMPLES := 8
const LAVA_TEXTURE_LIMIT := 2048

func _ready() -> void:
	set_process(false)
	visibility_changed.connect(func():
		if not is_visible_in_tree(): _show_water_reflection(false))

func _exit_tree() -> void:
	_show_water_reflection(false)
	if material != null: material.set_shader_parameter("water_reflection", null)

## RoadsCreeks/4 packs eight 64 px pieces per surface. Bits run clockwise
## from the top edge of the image. A terrain cell's UV rotation is undone
## here so adjacent pieces meet even when the underlying tiles differ.
const ROAD_SHAPES := [0b0101, 0b0101, 0b0100, 0b0100, 0b0110, 0b0110, 0b1101, 0b1111]
const ROAD_EDGES := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]

static func road_piece(map: ELAdventureMap, point: Vector2i, orientation: int, variation: int) -> int:
	var grade := int(map.roads[point.y * map.width + point.x])
	if grade < 5 or grade > 8: return 0
	var edges := 0
	for i in 4:
		var next: Vector2i = point + ROAD_EDGES[(i + orientation) % 4]
		if next.x < 0 or next.y < 0 or next.x >= map.width or next.y >= map.height: continue
		var other := int(map.roads[next.y * map.width + next.x])
		if other >= 5 and other <= 8: edges |= 1 << i
	# A lone road marker gets a short end. The blank black row is unused.
	if edges == 0: edges = 4
	var row := 5 if grade == 7 else (7 if grade == 8 else 4) # snow, dirt, stone
	for turn in 4:
		var column := ROAD_SHAPES.find(edges)
		if column >= 0:
			if column < 6: column += variation % 2
			return (row * 8 + column) * 4 + turn
		edges = (edges >> 1) | ((edges & 1) << 3)
	return 0

static func _road_stamp(sheet: Image, piece: int, side: int) -> Image:
	var stamp := sheet.get_region(Rect2i((piece / 4 % 8) * 64, (piece / 32) * 64, 64, 64))
	for turn in piece % 4: stamp.rotate_90(CLOCKWISE)
	if stamp.get_width() != side: stamp.resize(side, side, Image.INTERPOLATE_BILINEAR)
	return stamp

func build(map: ELAdventureMap) -> bool:
	var started := Time.get_ticks_usec()
	_corners = map.terrain
	_grid_size = Vector2i(map.width+1, map.height+1)
	if map.profile.terrain_tiles == null:
		var tiles := ELTileSet.new()
		if not tiles.load_file(map.profile.file("Resources/tileset.tsr")):
			errors.append(tiles.error)
			return false
		map.profile.terrain_tiles = tiles
	var tiles := map.profile.terrain_tiles
	_tiles = tiles
	var cached := map.profile.adventure_terrain_cache
	if cached.get("map") == map.id:
		_cache = cached
		painted_roads = cached.get("painted_roads", false)
		atlas = cached.atlas
		material = _scene_material(cached.material)
		animation_frames = cached.frames
		combinations = cached.combinations
		_build_lava(map, cached.cells, cached.plans)
		for y in range(0, map.height, CHUNK):
			for x in range(0, map.width, CHUNK): _build_chunk(map, Vector2i(x, y), cached.cells, cached.plans, material)
		build_usec = Time.get_ticks_usec() - started
		return true
	var road_sheet: Image
	var paved := not ELFirstRandomMap.is_random_id(map.id) or ELFirstRandomMapV2.castle_roads(ELFirstRandomMap.configuration(map))
	if map.profile.id == "el1" and paved and map.roads.size() == map.width * map.height:
		road_sheet = ELTexture.readable(ELTexture.decode(map.profile.read("textures", "roadscreeks/4.mmp")))
		if road_sheet != null and road_sheet.get_size() != Vector2i(512, 512): road_sheet = null
	painted_roads = road_sheet != null
	var stamps := {}
	var keys := {}
	var unique_plans := {}
	var compositions: Array[Dictionary] = []
	var cells := PackedInt32Array()
	cells.resize(map.width * map.height)
	for y in map.height:
		for x in map.width:
			var corners: Array[int] = [map.tile(x, y), map.tile(x + 1, y), map.tile(x + 1, y + 1), map.tile(x, y + 1)]
			var original := corners.duplicate()
			var orientation := 0
			var highest := -1
			for turn in 4:
				var packed := 0
				for i in 4: packed |= original[(i + turn) % 4] << (i * 8)
				if packed > highest:
					highest = packed
					orientation = turn
			for i in 4: corners[i] = original[(i + orientation) % 4]
			# Cosmetic variation is deterministic and separate from game state.
			var seed_value := (x * 73856093 ^ y * 19349663) & 0x7fffffff
			var variation := seed_value % 3
			# Include the oriented road piece in the low byte of the tile key.
			var road := road_piece(map, Vector2i(x, y), orientation, variation) if road_sheet != null else 0
			var key := (highest * 4 + variation) * 256 + road
			if not keys.has(key):
				var plan := tiles.plan(corners, variation)
				if plan.is_empty(): plan = tiles.plan(corners, 0)
				if plan.is_empty():
					errors.append("Missing terrain combination " + str(corners))
					return false
				var identity := JSON.stringify(plan.layers)
				if road != 0:
					identity += "/" + str(road)
					if not stamps.has(road): stamps[road] = _road_stamp(road_sheet, road, tiles.side)
					plan.road = stamps[road]
				if not unique_plans.has(identity):
					unique_plans[identity] = compositions.size()
					plan.water = plan.layers.any(func(layer: Dictionary) -> bool: return layer.water)
					plan.offset = animation_frames
					animation_frames += int(plan.frames)
					compositions.append(plan)
				keys[key] = unique_plans[identity]
			if road == 0 and compositions[keys[key]].frames == 1 and corners.count(corners[0]) == 4: orientation = (seed_value / 3) % 4
			cells[y * map.width + x] = keys[key] * 4 + orientation
	combinations = compositions.size()
	# Each stored tile repeats its outer ELTileSet.BORDER texels mirrored (a
	# filtering margin); a cell shows the inner square. The margin's texels
	# next to the inner square fill the atlas gutter.
	var inner := tiles.side - 2 * ELTileSet.BORDER
	var pitch := inner + 2 * GUTTER
	var columns := ceili(sqrt(animation_frames))
	var rows := ceili(animation_frames / float(columns))
	if columns * pitch > 8192 or rows * pitch > 8192:
		errors.append("Terrain atlas exceeds the texture limit.")
		return false
	var image := Image.create(columns * pitch, rows * pitch, false, atlas_format())
	# Slots no tile fills stay opaque black, as an RGB atlas widened.
	if image.get_format() == Image.FORMAT_RGBA8: image.fill(Color.BLACK)
	var margin := ELTileSet.BORDER - GUTTER
	# Composing is pure pixel work per atlas slot: worker threads share it
	# and each places its tile at the slot's fixed spot.
	var slots := PackedInt32Array()
	for p in compositions.size():
		for frame in compositions[p].frames: slots.append_array([p, frame])
	var lock := Mutex.new()
	var compose_slot := func(slot: int) -> void:
		var plan: Dictionary = compositions[slots[slot * 2]]
		var frame := slots[slot * 2 + 1]
		var tile := tiles.compose(plan, frame)
		if plan.has("road"):
			tile.convert(Image.FORMAT_RGBA8)
			tile.blend_rect(plan.road, Rect2i(Vector2i.ZERO, tile.get_size()), Vector2i.ZERO)
		if tile.get_format() != image.get_format(): tile.convert(image.get_format())
		var index: int = plan.offset + frame
		lock.lock()
		image.blit_rect(tile, Rect2i(margin, margin, pitch, pitch), Vector2i((index % columns) * pitch, (index / columns) * pitch))
		lock.unlock()
	var task := WorkerThreadPool.add_group_task(compose_slot, slots.size() / 2, -1, true, "Terrain atlas")
	WorkerThreadPool.wait_for_group_task_completion(task)
	image.generate_mipmaps()
	atlas = ImageTexture.create_from_image(image)
	material = ShaderMaterial.new()
	material.shader = load("res://src/render/adventure_terrain.gdshader")
	material.set_shader_parameter("tiles", atlas)
	material.set_shader_parameter("columns", columns)
	material.set_shader_parameter("tile_side", inner)
	material.set_shader_parameter("pitch", pitch)
	material.set_shader_parameter("tile_margin", GUTTER)
	material.set_shader_parameter("atlas_size", Vector2(image.get_size()))
	material.set_shader_parameter("relief_enabled", not map.relief.is_empty())
	var ground_detail: PackedByteArray = map.get_meta("wilderness_detail", PackedByteArray())
	if ground_detail.size() == (map.width + 1) * (map.height + 1) * 3:
		var field := Image.create_from_data(map.width + 1, map.height + 1, false, Image.FORMAT_RGB8, ground_detail)
		material.set_shader_parameter("wilderness_detail", ImageTexture.create_from_image(field))
		material.set_shader_parameter("wilderness_size", Vector2(field.get_size()))
		material.set_shader_parameter("wilderness_enabled", true)
	# Keep only the most recently built map atlas per edition. Reloading a save
	# can reuse it without accumulating every visited chapter's textures.
	_cache = {"painted_roads": painted_roads, "map": map.id, "atlas": atlas, "frames": animation_frames, "combinations": combinations, "cells": cells, "plans": compositions, "material": material,
		"water_masks_animate": map.profile.id == "el2"}
	map.profile.adventure_terrain_cache = _cache
	material = _scene_material(material)
	_build_lava(map, cells, compositions)
	for y in range(0, map.height, CHUNK):
		for x in range(0, map.width, CHUNK):
			_build_chunk(map, Vector2i(x, y), cells, compositions, material)
	build_usec = Time.get_ticks_usec() - started
	return true

## Atlas pixels and composition plans are shared, but fog, colourless zones,
## sunlight and a live viewport texture belong to one scene. A saved map can
## be rebuilt while its previous view is still leaving the tree.
static func _scene_material(source: ShaderMaterial) -> ShaderMaterial:
	# Replay the immutable bindings with their declared shader types. The
	# dimensions come from integer atlas layout calculations.
	var copy := ShaderMaterial.new()
	copy.shader = source.shader
	copy.set_shader_parameter("water_level", ELAdventureMap.WATER_LEVEL)
	copy.set_shader_parameter("tiles", source.get_shader_parameter("tiles"))
	copy.set_shader_parameter("columns", int(source.get_shader_parameter("columns")))
	copy.set_shader_parameter("tile_side", float(source.get_shader_parameter("tile_side")))
	copy.set_shader_parameter("pitch", float(source.get_shader_parameter("pitch")))
	copy.set_shader_parameter("tile_margin", float(source.get_shader_parameter("tile_margin")))
	copy.set_shader_parameter("atlas_size", source.get_shader_parameter("atlas_size"))
	return copy

## Compose the same transition layers as the colour atlas. This excludes
## ordinary red ground, rocks and shore overlays from self-emission.
func _build_lava(map: ELAdventureMap, cells: PackedInt32Array, plans: Array) -> void:
	lava_bounds = Vector2(map.width, map.height) * CELL
	if not _cache.has("lava"):
		var lava_plans := {}
		var sample_side := maxi(1, mini(LAVA_SAMPLES, LAVA_TEXTURE_LIMIT / maxi(map.width, map.height)))
		for i in plans.size():
			if not plans[i].layers.any(func(layer: Dictionary) -> bool: return layer.get("lava", false)): continue
			var tile := _tiles.compose(plans[i], 0)
			var inner := _tiles.side - 2 * ELTileSet.BORDER
			tile = tile.get_region(Rect2i(ELTileSet.BORDER, ELTileSet.BORDER, inner, inner))
			tile.resize(sample_side, sample_side, Image.INTERPOLATE_BILINEAR)
			var weights := _tiles.layer_weights(plans[i], sample_side, "lava")
			var emission := Image.create(sample_side, sample_side, false, Image.FORMAT_RGBA8)
			for y in sample_side:
				for x in sample_side:
					var coverage := weights[y * sample_side + x] / 255.0
					var colour := (tile.get_pixel(x, y).srgb_to_linear() * coverage).linear_to_srgb()
					colour.a = coverage
					emission.set_pixel(x, y, colour)
			lava_plans[i] = emission
		var source_groups := {}
		var image: Image
		if not lava_plans.is_empty():
			image = Image.create(map.width * sample_side, map.height * sample_side, false, Image.FORMAT_RGBA8)
			for y in map.height:
				for x in map.width:
					var cell := cells[y * map.width + x]
					if not lava_plans.has(cell / 4): continue
					var tile: Image = lava_plans[cell / 4].duplicate()
					for turn in cell % 4: tile.rotate_90(CLOCKWISE)
					image.blit_rect(tile, Rect2i(0, 0, sample_side, sample_side), Vector2i(x, y) * sample_side)
					var sum := Color(0, 0, 0, 0)
					for sy in sample_side:
						for sx in sample_side: sum += tile.get_pixel(sx, sy).srgb_to_linear()
					if sum.a < sample_side * sample_side * 0.1: continue
					var key := Vector2i(x / 4, y / 4)
					var group: Dictionary = source_groups.get_or_add(key, {"at": Vector3.ZERO, "colour": Color(0, 0, 0, 0), "weight": 0.0})
					var centre := Vector2(x + 0.5, y + 0.5)
					group.at += Vector3(centre.x * CELL, map.surface_height(centre) + 0.65, -centre.y * CELL) * sum.a
					group.colour += sum
					group.weight += sum.a
		var sources: Array[Dictionary] = []
		for group: Dictionary in source_groups.values():
			var colour: Color = group.colour / group.weight
			colour.a = 1.0
			sources.append({"at": group.at / group.weight, "colour": colour, "range": 10.0, "energy": 1.2})
		_cache.lava = ImageTexture.create_from_image(image) if image != null else null
		_cache.lava_sources = sources
	lava_emission = _cache.lava
	lava_sources.assign(_cache.get("lava_sources", []))
	material.set_shader_parameter("lava_emission", lava_emission)
	material.set_shader_parameter("lava_bounds", lava_bounds)
	material.set_shader_parameter("lava_enabled", lava_emission != null)

## The atlas's pixel format. The Vulkan and D3D12 renderers sample no
## three-channel textures and would widen an RGB atlas on upload, on the main
## thread; the tiles are widened on the workers instead (an opaque alpha, the
## same colours and mipmaps). The compatibility renderer keeps RGB.
static func atlas_format() -> Image.Format:
	return Image.FORMAT_RGB8 if RenderingServer.get_current_rendering_method() == "gl_compatibility" else Image.FORMAT_RGBA8

func set_detail(enabled: bool) -> void:
	if material != null: material.set_shader_parameter("detail_enabled", enabled)

# Two passes over the corner grid approximate distance from land in eighths
# of a tile. One channel, independent of atlas rotations and animation frames.
static func shore_depth(corners: PackedByteArray, size: Vector2i) -> Image:
	var depth := PackedByteArray()
	depth.resize(size.x * size.y)
	for i in depth.size():
		if i >= corners.size() or (corners[i] & ~ELTileSet.GREY) == ELTileSet.OPEN_WATER_KIND: depth[i] = 255
	for direction: int in [1,-1]:
		var stride := direction * size.x
		for n in depth.size():
			var i := n if direction > 0 else depth.size()-1-n
			if depth[i] == 0: continue
			var x := i % size.x
			var prev := i-stride
			var left := x-direction >= 0 and x-direction < size.x
			var right := x+direction >= 0 and x+direction < size.x
			var d := int(depth[i])
			if left: d = mini(d,depth[i-direction]+8)
			if prev >= 0 and prev < depth.size():
				d = mini(d,depth[prev]+8)
				if left: d = mini(d,depth[prev-direction]+11)
				if right: d = mini(d,depth[prev+direction]+11)
			depth[i] = d
	return Image.create_from_data(size.x,size.y,false,Image.FORMAT_R8,depth)

func set_water(enabled: bool) -> void:
	if material == null: return
	if enabled and not _cache.has("water_format"):
		_cache.water_format = _water_format(_cache.plans)
	enabled = enabled and _cache.water_format != Image.FORMAT_MAX
	if enabled:
		if not _cache.has("water_weights"):
			var columns := int(material.get_shader_parameter("columns"))
			var rows := ceili(animation_frames / float(columns))
			# Red is all liquid coverage. Green is the bog share of that coverage.
			var weights := Image.create(columns * WEIGHT_PITCH, rows * WEIGHT_PITCH, false, _cache.water_format)
			var liquid: Array[Dictionary] = []
			for plan: Dictionary in _cache.plans:
				if plan.layers.any(func(layer: Dictionary) -> bool: return layer.water): liquid.append(plan)
			# Each liquid plan's tiles are worked out on a worker thread.
			var lock := Mutex.new()
			var weigh := func(index: int) -> void:
				var plan := liquid[index]
				var has_bog: bool = plan.layers.any(func(layer: Dictionary) -> bool: return layer.bog)
				# EL1's shore overlays animate their colours with fixed coverage.
				var animated: bool = _cache.water_masks_animate and plan.layers.any(func(layer: Dictionary) -> bool:
					return layer.mask.get("ids", []).size() > 1 or layer.overlay.get("ids", []).size() > 1)
				var tile := _liquid_weight_tile(plan, has_bog, 0)
				for frame: int in plan.frames:
					if frame > 0 and animated: tile = _liquid_weight_tile(plan, has_bog, frame)
					lock.lock()
					_blit_weights(weights, tile, int(plan.offset) + frame, columns)
					lock.unlock()
			var task := WorkerThreadPool.add_group_task(weigh, liquid.size(), -1, true, "Terrain water")
			WorkerThreadPool.wait_for_group_task_completion(task)
			_cache.water_weights = ImageTexture.create_from_image(weights)
		if not _cache.has("shore_depth"):
			_cache.shore_depth = ImageTexture.create_from_image(shore_depth(_corners,_grid_size))
		material.set_shader_parameter("shore_depth", _cache.shore_depth)
		material.set_shader_parameter("water_weights", _cache.water_weights)
		material.set_shader_parameter("water_atlas_size", Vector2(_cache.water_weights.get_size()))
	material.set_shader_parameter("water_enabled", enabled)
	var reflect := enabled and DisplayServer.get_name() != "headless"
	set_process(reflect)
	if reflect: _update_water_reflection()
	else: _show_water_reflection(false)

func _process(_delta: float) -> void:
	_update_water_reflection()

func _update_water_reflection() -> void:
	var viewport := get_viewport()
	var source := viewport.get_camera_3d()
	var visible_water := is_visible_in_tree() and source != null and _water_in_view(source)
	if not visible_water:
		_show_water_reflection(false)
		return
	if _reflection == null:
		_reflection = SubViewport.new()
		_reflection.name = "WaterReflection"
		_reflection.transparent_bg = true
		_reflection.gui_disable_input = true
		_reflection.positional_shadow_atlas_size = 0
		_reflection.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(_reflection)
		_mirror_camera = Camera3D.new()
		_mirror_camera.cull_mask = REFLECTION_LAYER
		_reflection.add_child(_mirror_camera)
		_mirror_camera.current = true
	# A hidden/reparented map can resume with the existing viewport. Refresh
	# its world and sampler after _exit_tree released the old live binding.
	if _reflection.world_3d != source.get_world_3d(): _reflection.world_3d = source.get_world_3d()
	if not _mirror_active: material.set_shader_parameter("water_reflection", _reflection.get_texture())
	var dimensions := viewport.get_texture().get_size()
	var scale_factor := minf(0.75, 1024.0 / maxf(dimensions.x, dimensions.y))
	# A lowered rendering resolution lowers the mirror's with it.
	if viewport.scaling_3d_mode in [Viewport.SCALING_3D_MODE_BILINEAR, Viewport.SCALING_3D_MODE_FSR]: scale_factor *= minf(1.0, viewport.scaling_3d_scale)
	_reflection.size = Vector2i((dimensions * scale_factor).round()).max(Vector2i(2, 2))
	# Respect AA off, and soften reflected silhouettes when the main view
	# uses MSAA. The smaller reflection needs at most 2x, even with 4x/8x on
	# the main viewport; temporal AA would smear moving reflected figures.
	_reflection.msaa_3d = Viewport.MSAA_DISABLED if viewport.msaa_3d == Viewport.MSAA_DISABLED else Viewport.MSAA_2X
	_mirror_camera.keep_aspect = source.keep_aspect
	_mirror_camera.projection = source.projection
	_mirror_camera.frustum_offset = Vector2(-source.frustum_offset.x, source.frustum_offset.y)
	_mirror_camera.fov = source.fov
	_mirror_camera.size = source.size
	_mirror_camera.near = source.near
	_mirror_camera.far = source.far
	_mirror_camera.environment = source.environment
	var pose := source.get_camera_transform()
	var flip := Vector3(1.0, -1.0, 1.0)
	# Reflect around the lowered water plane, then reverse the horizontal axis
	# to keep the camera right-handed. The water sampler flips its U back.
	_mirror_camera.global_transform = Transform3D(
		Basis(-pose.basis.x * flip, pose.basis.y * flip, pose.basis.z * flip), pose.origin * flip + Vector3.UP * (2.0 * ELAdventureMap.WATER_LEVEL))
	_show_water_reflection(true)

func _show_water_reflection(on: bool) -> void:
	var active := on and _reflection != null
	if active == _mirror_active: return
	_mirror_active = active
	if _reflection != null:
		_reflection.render_target_update_mode = SubViewport.UPDATE_ALWAYS if _mirror_active else SubViewport.UPDATE_DISABLED
	if material != null: material.set_shader_parameter("water_reflection_enabled", _mirror_active)

func _water_in_view(source: Camera3D) -> bool:
	var frustum := source.get_frustum()
	for bounds: AABB in _water_bounds:
		var outside := false
		for plane: Plane in frustum:
			var radius := plane.normal.abs().dot(bounds.size * 0.5)
			if plane.distance_to(bounds.get_center()) > radius:
				outside = true
				break
		if not outside: return true
	return false

func set_water_rain(areas: PackedVector4Array) -> void:
	if material == null: return
	var count := mini(areas.size(), ELSecondAmbience.MAX_ENTRIES)
	material.set_shader_parameter("water_rain_count", count)
	if count > 0:
		areas.resize(ELSecondAmbience.MAX_ENTRIES)
		material.set_shader_parameter("water_rain_areas", areas)

## The object lamps lighting the ground (ELAdventureEffects.ground_lights_changed).
func set_ground_lights(lights: PackedVector4Array, falloff: Texture2D) -> void:
	if material == null: return
	var count := mini(lights.size() / 2, ELAdventureEffects.GROUND_LIGHTS)
	material.set_shader_parameter("ground_light_count", count if falloff != null else 0)
	if count > 0 and falloff != null:
		lights.resize(ELAdventureEffects.GROUND_LIGHTS * 2)
		material.set_shader_parameter("ground_lights", lights)
		material.set_shader_parameter("ground_light_falloff", falloff)

# On mixed triangles, split the two edges crossing the waterline. The
# submerged section is level and the bank follows the same plane sampled
# by ELAdventureMap.surface_height. Keep both pieces in the same atlas cell.
static func _bank_triangle(a: int, b: int, c: int, vertices: PackedVector3Array, normals: PackedVector3Array,
		uvs: PackedVector2Array, data: PackedVector2Array, indices: PackedInt32Array) -> void:
	var wet_a := vertices[a].y < 0.0
	var wet_b := vertices[b].y < 0.0
	var wet_c := vertices[c].y < 0.0
	if wet_a == wet_b and wet_b == wet_c:
		indices.append_array(PackedInt32Array([a,b,c]))
		return
	# Rotate the lone wet (or dry) vertex to the front without flipping winding.
	var first := a
	if wet_a == wet_c:
		a = b
		b = c
		c = first
	elif wet_a == wet_b:
		a = c
		c = b
		b = first
	var cut := vertices.size()
	for other: int in [b,c]:
		var from := a if vertices[a].y >= 0.0 else other
		var to := other if from == a else a
		var t := inverse_lerp(vertices[from].y, ELAdventureMap.WATER_BED, ELAdventureMap.WATER_LEVEL)
		var cut_point := vertices[from].lerp(vertices[to], t)
		cut_point.y = ELAdventureMap.WATER_LEVEL
		vertices.append(cut_point)
		normals.append(normals[from].lerp(normals[to], t).normalized())
		uvs.append(uvs[from].lerp(uvs[to], t))
		data.append(data[from])
	indices.append_array(PackedInt32Array([a,cut,cut+1, cut,b,c, cut,c,cut+1]))

func _build_chunk(map: ELAdventureMap, origin: Vector2i, cells: PackedInt32Array, plans: Array[Dictionary], material: Material) -> void:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var data := PackedVector2Array()
	var indices := PackedInt32Array()
	var limit := (origin + Vector2i(CHUNK, CHUNK)).min(Vector2i(map.width, map.height))
	var contains_water := false
	for y in range(origin.y, limit.y):
		for x in range(origin.x, limit.x):
			var cell := cells[y * map.width + x]
			var plan: Dictionary = plans[cell / 4]
			contains_water = contains_water or plan.water
			var base := vertices.size()
			var corners: Array[Vector2i] = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]
			for i in 4:
				var corner := corners[i]
				var at := Vector2(x + corner.x, y + corner.y)
				vertices.append(Vector3(at.x * CELL, map.surface_height(at), -at.y * CELL))
				normals.append(map.surface_normal(at, CELL))
				uvs.append(Vector2(corners[posmod(i - cell % 4, 4)]))
				data.append(Vector2(plan.offset, plan.frames))
			if plan.water:
				_bank_triangle(base, base+1, base+2, vertices, normals, uvs, data, indices)
				_bank_triangle(base, base+2, base+3, vertices, normals, uvs, data, indices)
			else:
				indices.append_array([base, base + 1, base + 2, base, base + 2, base + 3])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = data
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var chunk := MeshInstance3D.new()
	chunk.mesh = mesh
	chunk.material_override = material
	chunk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(chunk)
	if contains_water:
		_water_bounds.append(AABB(Vector3(origin.x, 0, -limit.y) * CELL + Vector3.UP * ELAdventureMap.WATER_LEVEL,
			Vector3(limit.x - origin.x, 0, limit.y - origin.y) * CELL - Vector3.UP * ELAdventureMap.WATER_LEVEL))

## Etherlords II colourless zones: per-level grey data for the terrain shader.
## Cells whose four corners are grey show the greyscale of their tile, cells
## with mixed corners take a grey weight from the planner composed with grey
## and coloured corner kinds (ELTileSet.GREY), so the zone edge follows the
## terrain's transition masks across the cells touching the zone. Built on a
## level switch only; weight tiles are kept per map for later switches.
const GREY_SIDE := 32
const WEIGHT_SIDE := GREY_SIDE
const WEIGHT_PITCH := WEIGHT_SIDE + 2

static func _water_format(plans: Array) -> Image.Format:
	var format := Image.FORMAT_MAX
	for plan: Dictionary in plans:
		for layer: Dictionary in plan.layers:
			if layer.bog: return Image.FORMAT_RG8
			if layer.water: format = Image.FORMAT_R8
	return format

func _liquid_weight_tile(plan: Dictionary, has_bog: bool, frame: int) -> Image:
	var liquid := _tiles.layer_weights(plan, WEIGHT_SIDE, "water", frame)
	var bog := _tiles.layer_weights(plan, WEIGHT_SIDE, "bog", frame) if has_bog else PackedByteArray()
	return _weight_tile(liquid, bog, _cache.water_format)

static func _weight_tile(bytes: PackedByteArray, second := PackedByteArray(), format := Image.FORMAT_R8) -> Image:
	# A one-texel border repeats the edge so filtering stays in the tile.
	var channels := 2 if format == Image.FORMAT_RG8 else 1
	var bordered := PackedByteArray()
	bordered.resize(WEIGHT_PITCH * WEIGHT_PITCH * channels)
	for y in WEIGHT_PITCH:
		var row := clampi(y - 1, 0, WEIGHT_SIDE - 1) * WEIGHT_SIDE
		for x in WEIGHT_PITCH:
			var source := row + clampi(x - 1, 0, WEIGHT_SIDE - 1)
			var target := (y * WEIGHT_PITCH + x) * channels
			bordered[target] = bytes[source]
			if not second.is_empty(): bordered[target + 1] = second[source]
	return Image.create_from_data(WEIGHT_PITCH, WEIGHT_PITCH, false, format, bordered)

static func _blit_weights(atlas: Image, tile: Image, index: int, columns: int) -> void:
	atlas.blit_rect(tile, Rect2i(0, 0, WEIGHT_PITCH, WEIGHT_PITCH), Vector2i((index % columns) * WEIGHT_PITCH, (index / columns) * WEIGHT_PITCH))

## Returns {"cells": Image (RGBA8, index low/high byte, quarter turns),
## "weights": Image (R8 atlas), "columns": int}. Index 0 = coloured,
## 1 = fully grey, n >= 2 = weight tile n - 2.
static func colorless_layer(map: ELAdventureMap, level: int) -> Dictionary:
	var tiles := map.profile.terrain_tiles
	var cache := map.profile.adventure_terrain_cache
	if cache.get("map") != map.id or tiles == null: return {}
	if not cache.has("grey_keys"):
		cache.grey_keys = {}
		cache.grey_tiles = []
	var keys: Dictionary = cache.grey_keys
	var weight_tiles: Array = cache.grey_tiles
	var flags := ELColorless.corner_flags(map, level)
	var stride := map.width + 1
	var data := PackedByteArray()
	data.resize(map.width * map.height * 4)
	for y in map.height:
		for x in map.width:
			var at := y * stride + x
			var grey := [flags[at], flags[at + 1], flags[at + stride + 1], flags[at + stride]]
			var count: int = grey.count(1)
			if count == 0: continue
			var index := 1
			var orientation := 0
			if count < 4:
				var original: Array[int] = [map.tile(x, y), map.tile(x + 1, y), map.tile(x + 1, y + 1), map.tile(x, y + 1)]
				for i in 4:
					if grey[i]: original[i] |= ELTileSet.GREY
				var highest := -1
				for turn in 4:
					var packed := 0
					for i in 4: packed |= original[(i + turn) % 4] << (i * 8)
					if packed > highest:
						highest = packed
						orientation = turn
				var corners: Array[int] = []
				for i in 4: corners.append(original[(i + orientation) % 4])
				var variation := ((x * 73856093 ^ y * 19349663) & 0x7fffffff) % 3
				var key := "%s/%d" % [corners, variation]
				if not keys.has(key):
					var plan := tiles.plan(corners, variation)
					if plan.is_empty(): plan = tiles.plan(corners, 0)
					keys[key] = weight_tiles.size()
					weight_tiles.append(tiles.grey_weights(plan, GREY_SIDE) if not plan.is_empty() else PackedByteArray())
				if (weight_tiles[keys[key]] as PackedByteArray).is_empty(): index = 1
				else: index = int(keys[key]) + 2
			var cell := (y * map.width + x) * 4
			data[cell] = index & 255
			data[cell + 1] = index >> 8
			data[cell + 2] = orientation
	var columns := maxi(1, ceili(sqrt(weight_tiles.size())))
	var rows := maxi(1, ceili(weight_tiles.size() / float(columns)))
	var atlas := Image.create(columns * WEIGHT_PITCH, rows * WEIGHT_PITCH, false, Image.FORMAT_R8)
	for i in weight_tiles.size():
		var bytes: PackedByteArray = weight_tiles[i]
		if bytes.is_empty(): continue
		_blit_weights(atlas, _weight_tile(bytes), i, columns)
	return {"cells": Image.create_from_data(map.width, map.height, false, Image.FORMAT_RGBA8, data), "weights": atlas, "columns": columns}
