extends SceneTree
## CPU-only residency regression: camera cuts must release off-region slots;
## failed opaque/cutout/emission layers must recover without changing type or
## allocating/decoding repeatedly when the active footprint really is full.
## godot --headless --path game --script ../tools/path_tracing_residency_check.gd
var failures := 0
var checks := 0

class Probe extends ELPathTracing:
	var image_reads := 0
	var region := Rect2(-20, -20, 40, 40)
	func _layer_image(texture: Texture2D, solid: bool) -> Image:
		image_reads += 1
		return super._layer_image(texture, solid)
	func _trace_region() -> Rect2: return region
	func _effect_lights(_delta := 0.0) -> PackedFloat32Array: return PackedFloat32Array()

func _initialize() -> void: _run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	print(("PASS: " if ok else "FAIL: ") + message)
	if not ok: failures += 1

func _run() -> void:
	_regions()
	for kind: String in ["opaque", "cutout", "emission", "metal"]: _retry(kind)
	_snapshot_retry()
	_returning_key()
	print("PT RESIDENCY: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _texture(index: int, cut := false) -> ImageTexture:
	var image := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	image.fill(Color(float(index % 7 + 1) / 8.0, 0.5, 0.25))
	if cut:
		for y in 8:
			for x in 4: image.set_pixel(x, y, Color.TRANSPARENT)
	return ImageTexture.create_from_image(image)

func _mesh() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3.RIGHT, Vector3.UP])
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.UP])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.set_meta("source_arrays", arrays)
	return mesh

func _material(index: int) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_texture = _texture(index)
	return material

func _batch(scene: ELAdventureScene, tracer: Probe, x: float, index: int) -> MultiMeshInstance3D:
	var batch := MultiMeshInstance3D.new()
	batch.multimesh = MultiMesh.new()
	batch.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	batch.multimesh.mesh = _mesh()
	batch.multimesh.instance_count = 1
	batch.material_override = _material(index)
	batch.set_meta(ELAdventureScene.PLACEMENT_REVISION, 0)
	scene.add_child(batch)
	var id := batch.get_instance_id()
	# Dummy-renderer MultiMeshes do not retain instance transform data.
	# Supply the same immutable placement cache the real map produces.
	tracer._static_cache[id] = [batch.global_transform, 1,
		[[id, Transform3D(Basis.IDENTITY, Vector3(x, 0, 0)), ELPathTracing.Effect.RAY_GEOMETRY, 255]], 0]
	return batch

func _actor(scene: ELAdventureScene, x: float, index: int) -> ELModel:
	var model := ELModel.new()
	var part := MeshInstance3D.new()
	part.name = "part"
	part.mesh = _mesh()
	part.material_override = _material(index)
	model.add_child(part)
	model.parts.part = part
	scene.add_child(model)
	model.position.x = x
	model.set_process(false)
	return model

func _regions() -> void:
	var tracer := Probe.new()
	tracer._effect = ELPathTracing.Effect.new()
	tracer._texture_revision = ELIconUpscale.texture_revision
	var scene := ELAdventureScene.new()
	root.add_child(scene)
	scene.set_process(false)
	tracer._root = scene
	var first := _batch(scene, tracer, 0, 1)
	var second := _batch(scene, tracer, 200, 2)
	var near := _actor(scene, 1, 3)
	var far := _actor(scene, 201, 4)
	var near_id: int = near.parts.part.get_instance_id()
	var far_id: int = far.parts.part.get_instance_id()
	tracer._snapshot(0.016)
	check(tracer._slots.has(first.get_instance_id()) and not tracer._slots.has(second.get_instance_id()), "static batches allocate only when a placement is inside the trace region")
	check(tracer._slots.has(near_id) and not tracer._slots.has(far_id), "only the nearby map actor enters the initial snapshot")
	var initial_layers := tracer._layers.size()
	tracer.region = Rect2(180, -20, 40, 40)
	tracer._snapshot(0.016)
	check(not tracer._slots.has(first.get_instance_id()) and tracer._slots.has(second.get_instance_id()), "a camera cut releases old static slots and admits newly nearby batches before the next scan")
	check(not tracer._slots.has(near_id) and tracer._slots.has(far_id) and tracer._held_models.size() == 1, "off-region held actors release slots instead of pinning layers from visited regions")
	check(tracer._static_entries.size() == 1 and tracer._static_entries[0][0] == second.get_instance_id(), "the static instance list still contains exactly the current region")
	tracer.region = Rect2(-20, -20, 40, 40)
	tracer._snapshot(0.016)
	check(tracer._slots.has(near_id) and not tracer._slots.has(far_id) and tracer._slots.size() == 2, "returning to a region rebuilds only its two live slots")
	check(tracer._layers.size() <= initial_layers + 2, "revisits reuse cached textures without growing the encountered key set")
	var settled_reads := tracer.image_reads
	for i in 12: tracer._snapshot(0.016)
	check(tracer.image_reads == settled_reads, "an unchanged region performs no texture-image conversions")
	var base := first.material_override as StandardMaterial3D
	base.albedo_color = Color(0.3, 0.4, 0.5)
	tracer._scan = 0.0
	tracer._snapshot(0.016)
	check(tracer._slots[first.get_instance_id()].look.tint.is_equal_approx(base.albedo_color.srgb_to_linear()), "in-place static material edits are still refreshed by the normal scan")
	tracer._effect = null
	tracer.free()
	scene.free()

func _use(tracer: Probe, id: int, look: Dictionary) -> PackedByteArray:
	var material := tracer._material(look)
	tracer._slots[id] = {"look": look, "flags": material[1], "layers": material[2]}
	return material[0]

func _repair(tracer: Probe, ops: Array) -> void:
	# Before the fix this deliberately does nothing, demonstrating the
	# permanent cached fallback while leaving the baseline executable valid.
	if tracer.has_method("_retry_layers"): tracer.call("_retry_layers", ops)

func _uploads(tracer: Probe) -> int:
	# Count both staged main-thread uploads and those already delivered
	# to the render queue; this CPU-only check may not submit a frame.
	return (tracer._effect._pending_ops + tracer._effect._ops).filter(func(op: Array) -> bool: return op[0] == "layer").size()

func _retry(kind: String) -> void:
	ELPathTracing._layers_warned = false
	var tracer := Probe.new()
	tracer._effect = ELPathTracing.Effect.new()
	var cut := kind == "cutout"
	for id in ELPathTracing.LAYERS:
		_use(tracer, id, {"texture": _texture(id, cut), "flags": 0, "cutoff": 0.5 if cut else 0.0})
	tracer._pinned.clear()
	var texture := _texture(999, cut)
	var look := {"texture": texture, "flags": 0, "cutoff": 0.5 if cut else 0.0, "tint": Color(0.8, 0.7, 0.6)}
	var second := kind in ["emission", "metal"]
	if second:
		if kind == "emission":
			look.flags = ELPathTracing.SURFACE_EMISSION | ELPathTracing.SURFACE_EMISSION_MULTIPLY
			look.emission_texture = _texture(1000)
			look.emission = Color(0.6, 0.3, 0.1)
			look.emission_energy = 2.0
		else:
			look.flags = ELPathTracing.SURFACE_METAL
			look.metal_texture = _texture(1000)
	var id := ELPathTracing.LAYERS
	var fallback := _use(tracer, id, look)
	check(fallback.decode_s32(4) == -1, kind + ": a genuinely full active footprint uses the existing bounded fallback")
	check(not ELPathTracing._layers_warned, kind + ": no warning is emitted before stale-slot cleanup and repair")
	var reads := tracer.image_reads
	var uploads := _uploads(tracer)
	var given_up: int = tracer._layer_counts.given_up
	var ops := []
	for i in 20: _repair(tracer, ops)
	check(ELPathTracing._layers_warned, kind + ": a genuinely full final footprint still warns")
	check(ops.is_empty() and tracer.image_reads == reads and _uploads(tracer) == uploads,
		kind + ": failed retries while full perform no image conversions, uploads, or material writes")
	check(tracer._layer_counts.given_up == given_up, kind + ": repair never displaces a currently used layer or recursively reallocates")
	# Release exactly enough previously live slots. No material/mesh changes
	# on the failed target: recovery must update its existing cached record.
	tracer._slots.erase(0)
	if second: tracer._slots.erase(1)
	tracer._pinned.clear()
	_repair(tracer, ops)
	var slot: Dictionary = tracer._slots[id]
	check(slot.layers[0] >= 0 and (not second or slot.layers[1] >= 0), kind + ": the same previously failed texture key recovers after old slots leave")
	var changed := ops.filter(func(op: Array) -> bool: return op[0] == "material" and op[1] == id)
	check(changed.size() == 1 and ops.all(func(op: Array) -> bool: return op[0] == "material"), kind + ": cached target receives one corrected material record without redefining geometry")
	if not changed.is_empty():
		var record: PackedByteArray = changed[0][2]
		var expected_flags: int = int(look.flags) | (ELPathTracing.SURFACE_ALPHA if cut else 0)
		check(record.decode_u32(72) == expected_flags and record.decode_u32(8) == ELPathTracing._shader_flags(expected_flags) and slot.flags == expected_flags, kind + ": opaque/cutout/emission classification is preserved or restored")
		check(is_equal_approx(record.decode_float(16), look.tint.r), kind + ": recovered albedo no longer multiplies the average-color fallback")
		if kind == "emission":
			check(record.decode_s32(12) >= 0 and is_equal_approx(record.decode_float(32), look.emission.r), "emission: the original spatial mask and authored emission tint are restored")
	reads = tracer.image_reads
	uploads = _uploads(tracer)
	ops.clear()
	for i in 20: _repair(tracer, ops)
	check(ops.is_empty() and tracer.image_reads == reads and _uploads(tracer) == uploads, kind + ": settled recovery is idempotent")
	check(tracer._next_layer <= ELPathTracing.LAYERS and tracer._layer_keys.size() == ELPathTracing.LAYERS, kind + ": the atlas remains bounded to %d layers" % ELPathTracing.LAYERS)
	tracer._effect = null
	tracer.free()

func _snapshot_retry() -> void:
	ELPathTracing._layers_warned = false
	var tracer := Probe.new()
	tracer._effect = ELPathTracing.Effect.new()
	tracer._texture_revision = ELIconUpscale.texture_revision
	var scene := ELAdventureScene.new()
	root.add_child(scene)
	scene.set_process(false)
	tracer._root = scene
	var model := _actor(scene, 0, 1000)
	var part: MeshInstance3D = model.parts.part
	var id := part.get_instance_id()
	for filler in ELPathTracing.LAYERS:
		_use(tracer, filler, {"texture": _texture(filler), "flags": 0})
	tracer._pinned.clear()
	tracer._update_slot([], id, part.mesh, -1, tracer._surface(part))
	check(tracer._slots[id].layers[0] < 0, "snapshot: the unchanged target starts with a real cached fallback")
	tracer._snapshot(0.016)
	check(tracer._slots.size() == 1 and tracer._slots[id].layers[0] >= 0,
		"snapshot: normal stale-slot cleanup automatically repairs the cached target in the same submission")
	check(not ELPathTracing._layers_warned, "snapshot: transient pressure repaired in the same frame does not consume the one-time warning")
	tracer._update_limits()
	check(tracer.limits_report.textures.without_layer == 1 and tracer.limits_report.textures.active_without_layer == 0,
		"snapshot: diagnostics distinguish the historical failure from zero current live fallbacks")
	var reads := tracer.image_reads
	var uploads := _uploads(tracer)
	for i in 12: tracer._snapshot(0.016)
	check(tracer.image_reads == reads and _uploads(tracer) == uploads,
		"snapshot: the held-model fast path stays free of image work after recovery")
	tracer._effect = null
	tracer.free()
	scene.free()

func _returning_key() -> void:
	var tracer := Probe.new()
	tracer._effect = ELPathTracing.Effect.new()
	tracer._texture_revision = ELIconUpscale.texture_revision
	var scene := ELAdventureScene.new()
	root.add_child(scene)
	scene.set_process(false)
	tracer._root = scene
	var model := _actor(scene, 0, 1000)
	var part: MeshInstance3D = model.parts.part
	var id := part.get_instance_id()
	var look := tracer._surface(part)
	for filler in ELPathTracing.LAYERS:
		_use(tracer, filler, {"texture": _texture(filler), "flags": 0})
	tracer._pinned.clear()
	_use(tracer, id, look)
	check(tracer._slots[id].layers[0] < 0, "returning key: the original capacity failure is real")
	# The failed object leaves before capacity is reclaimed. Its negative
	# key stays cached, but no current slot refers to it during this repair.
	tracer._slots.clear()
	tracer._pinned.clear()
	_repair(tracer, [])
	tracer._snapshot(0.016)
	check(tracer._slots[id].layers[0] >= 0, "returning key: a newly visible cached failure requests repair even without another slot leaving that frame")
	tracer._effect = null
	tracer.free()
	scene.free()
