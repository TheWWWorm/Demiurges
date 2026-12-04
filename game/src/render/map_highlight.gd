class_name ELMapHighlight
extends Node3D
## Hold Alt on the adventure map: every object the pointer could pick
## (heroes, creatures, castles, sites, pickups) glows with the auto chess
## upgrade glow's colour and pulse, so nothing usable hides in the scenery.
## Figures get an overlay on their own parts (it follows their animation);
## a building drawn as one row of a shared batch gets a glowing copy of that
## row. Showing nothing restores every part's previous overlay.

const SHADER := preload("res://src/render/map_highlight.gdshader")

var world: Node3D
## uid -> Array of [MeshInstance3D part, ShaderMaterial, previous overlay]
## or of a glowing copy (MeshInstance3D child of this node).
var _shown: Dictionary = {}
var _plain: ShaderMaterial

func _init(scene: Node3D) -> void:
	world = scene
	name = "MapHighlight"
	top_level = true

## The uids to light now; others go dark.
func show_objects(ids: Array) -> void:
	var wanted := {}
	for uid: int in ids: wanted[uid] = true
	for uid: int in _shown.keys():
		if not wanted.has(uid): _drop(uid)
	for uid: int in wanted:
		if not _shown.has(uid): _shown[uid] = _light(uid)
	_refresh_parts()

func clear() -> void:
	for uid: int in _shown.keys(): _drop(uid)

func is_lit(uid: int) -> bool:
	return _shown.has(uid)

func _light(uid: int) -> Array:
	var entries := []
	var models: Dictionary = world.get("object_models")
	if models != null and models.has(uid):
		var model: Node = models[uid]
		if not is_instance_valid(model): return entries
		for node: Node in model.find_children("*", "MeshInstance3D", true, false):
			var part := node as MeshInstance3D
			if part.mesh == null or part.mesh.get_surface_count() == 0: continue
			var base := part.get_active_material(0) as BaseMaterial3D
			# Particle sprites and additive glows keep their own look.
			if base != null and base.blend_mode != BaseMaterial3D.BLEND_MODE_MIX: continue
			var material := _material(base)
			entries.append([part, material, part.material_overlay])
			part.material_overlay = material
		return entries
	var rows: Array = world.get("_instances").get(uid, []) if world.get("_instances") != null else []
	for entry: Dictionary in rows:
		var batch := entry.node as MultiMeshInstance3D
		if not is_instance_valid(batch) or batch.multimesh == null or batch.multimesh.mesh == null: continue
		var copy := MeshInstance3D.new()
		copy.mesh = batch.multimesh.mesh
		copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var base := batch.material_override as BaseMaterial3D
		if base == null: base = batch.multimesh.mesh.surface_get_material(0) as BaseMaterial3D
		copy.material_override = _material(base)
		add_child(copy)
		copy.global_transform = batch.global_transform * (entry.transform as Transform3D)
		entries.append(copy)
	return entries

## A glow for a part drawn with `base`: cut where its texture is cut.
func _material(base: BaseMaterial3D) -> ShaderMaterial:
	var cut := base != null and base.albedo_texture != null and base.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
	if not cut:
		if _plain == null:
			_plain = ShaderMaterial.new()
			_plain.shader = SHADER
		return _plain
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("use_source", true)
	material.set_shader_parameter("source_texture", base.albedo_texture)
	material.set_meta(&"base", base)
	return material

## Animated skins move their atlas window without replacing the material.
func _refresh_parts() -> void:
	for uid: int in _shown:
		for entry: Variant in _shown[uid]:
			if entry is Array and is_instance_valid(entry[0]):
				var material: ShaderMaterial = entry[1]
				var base: Variant = material.get_meta(&"base", null)
				if base is BaseMaterial3D:
					material.set_shader_parameter("skin_uv", Vector4(base.uv1_scale.x, base.uv1_scale.y, base.uv1_offset.x, base.uv1_offset.y))

func _drop(uid: int) -> void:
	for entry: Variant in _shown.get(uid, []):
		if entry is Array:
			var part: MeshInstance3D = entry[0]
			if is_instance_valid(part) and part.material_overlay == entry[1]: part.material_overlay = entry[2]
		elif is_instance_valid(entry):
			(entry as Node).queue_free()
	_shown.erase(uid)
