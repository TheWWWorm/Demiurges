extends SceneTree
## CPU-only residency regression: camera cuts must release off-region slots;
## failed opaque/cutout/emission layers must recover without changing type or
## allocating/decoding repeatedly when the active footprint really is full.
## godot --headless --path game --script ../tools/path_tracing_residency_check.gd
## Append -- --bench-layers for warmed material packing and sparse fallback timings.
## Append -- --bench-statics for static map region cuts with 8192 placements.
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
	for capacity: int in [ELPathTracing.LAYERS / 2, ELPathTracing.LAYERS]:
		_camera_return(capacity)
	_recent_cut()
	_pressure_cuts()
	_static_cuts()
	_material_bytes()
	_generated_mips()
	for kind: String in ["opaque", "cutout", "emission", "metal"]: _retry(kind)
	_shared_fallback()
	_sparse_fallbacks()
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
		[[id, Transform3D(Basis.IDENTITY, Vector3(x, 0, 0)), ELPathTracing.Effect.RAY_GEOMETRY, 255]], 0, batch.multimesh.get_instance_id()]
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
	var published := tracer._static_entries
	var first_id := first.get_instance_id()
	var second_id := second.get_instance_id()
	var old_rows: Array = tracer._static_cache[first_id][2]
	second.multimesh = null
	tracer.region = Rect2(180, -20, 40, 40)
	tracer._snapshot(0.016)
	check(tracer._static_entries.is_empty() and not tracer._slots.has(second_id),
		"a camera cut cannot admit a batch whose MultiMesh was cleared between scans")
	tracer.region = Rect2(-20, -20, 40, 40)
	var replacement := MultiMesh.new()
	replacement.transform_format = MultiMesh.TRANSFORM_3D
	replacement.mesh = first.multimesh.mesh
	replacement.instance_count = 1
	replacement.set_instance_transform(0, Transform3D(Basis.IDENTITY, Vector3(200, 0, 0)))
	first.multimesh = replacement # Same node, revision, count and mesh.
	second.free()
	tracer._scan = 0.0
	tracer._snapshot(0.016)
	check(not is_same(tracer._static_cache[first_id][2], old_rows),
		"replacing a static MultiMesh with the same revision and size refreshes its placements")
	check(not tracer._static_cache.has(second_id) and tracer._static_cache.size() == 1,
		"rescans retire CPU placement arrays for removed map batches")
	check(published.size() == 1 and published[0][0] == first_id and published[0][1].origin == Vector3.ZERO,
		"residency changes leave the previous frame's static placements intact")
	first.free()
	tracer._scan = 0.0
	tracer._snapshot(0.016)
	check(tracer._static_cache.is_empty() and tracer._static_entries.is_empty() and not tracer._slots.has(first_id),
		"removing the final batch drops static placements and geometry together")
	tracer._effect = null
	tracer.free()
	scene.free()

func _static_cuts() -> void:
	var tracer := Probe.new()
	tracer._effect = ELPathTracing.Effect.new()
	var scene := ELAdventureScene.new()
	root.add_child(scene)
	scene.set_process(false)
	var bench := OS.get_cmdline_user_args().has("--bench-statics")
	var batches := 128 if bench else 4
	var copies := 64 if bench else 4
	for i in batches:
		var batch := _batch(scene, tracer, 0, i)
		tracer._static_nodes.append(batch)
		var id := batch.get_instance_id()
		batch.multimesh.instance_count = copies
		var cached: Array = tracer._static_cache[id]
		cached[1] = copies
		cached[2].clear()
		for j in copies:
			cached[2].append([id, Transform3D(Basis.IDENTITY, Vector3(j, 0, i)), ELPathTracing.Effect.RAY_GEOMETRY, 255 - j])
	tracer._region = Rect2(0, 0, copies * 0.5, batches)
	tracer._scan_statics([])
	var submitted := tracer._static_entries
	var version := tracer._static_version
	tracer._cut_statics([])
	check(submitted.size() == batches * copies / 2 and tracer._static_version == version,
		"an unchanged static cut keeps the version and includes only placements inside the region")
	if bench:
		for clipped in [true, false]:
			var samples := []
			for i in 55:
				tracer._region = Rect2((i % 2) * copies * 0.5, 0, copies * 0.5, batches) if clipped else Rect2()
				var start := Time.get_ticks_usec()
				tracer._cut_statics([])
				if i >= 4: samples.append(Time.get_ticks_usec() - start)
			samples.sort()
			print("8192 static placements, clipped=%s, median %d us" % [clipped, samples[25]])
	var hidden := tracer._static_nodes[1]
	hidden.hide()
	var glow := tracer._static_nodes[2]
	var material := glow.material_override as StandardMaterial3D
	material.set_meta(ELFigure.AUTHORED_FULLBRIGHT, true)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tracer._region = Rect2(0, 0, copies * 0.5, batches)
	tracer._cut_statics([], true)
	var valid := tracer._static_entries.size() == submitted.size() - copies / 2
	var index := 0
	for row: Array in submitted:
		if row[0] == hidden.get_instance_id(): continue
		var mask := ELPathTracing.Effect.RAY_GLOW if row[0] == glow.get_instance_id() else ELPathTracing.Effect.RAY_GEOMETRY
		valid = valid and row[2] == ELPathTracing.Effect.RAY_GEOMETRY and tracer._static_entries[index] == [row[0], row[1], mask, row[3]]
		index += 1
	check(valid, "mixed static batches retain order, transforms and fog while skipping hidden rows and updating glow masks only on new frames")
	tracer._effect = null
	tracer.free()
	scene.free()

func _use(tracer: Probe, id: int, look: Dictionary) -> PackedByteArray:
	var material := tracer._material(look, id)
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

func _camera_return(capacity: int) -> void:
	var tracer := Probe.new()
	tracer._effect = ELPathTracing.Effect.new()
	tracer._texture_revision = ELIconUpscale.texture_revision
	var scene := ELAdventureScene.new()
	root.add_child(scene)
	scene.set_process(false)
	tracer._root = scene
	var cached: Array[Texture2D] = []
	for i in capacity:
		cached.append(_texture(i))
		_use(tracer, i, {"texture": cached[i]})
	tracer._effect._take_uploads()
	tracer._clear_snapshot_slots()
	# A new cutout reaches the cache before its own emission map, the
	# returning scenery and a linked actor. None may evict each other.
	var first := _batch(scene, tracer, 0, 1000)
	var material := first.material_override as StandardMaterial3D
	material.albedo_texture = _texture(1000, true)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	material.emission_enabled = true
	material.emission_texture = cached[0]
	var existing := _batch(scene, tracer, 1, 1001)
	existing.material_override.albedo_texture = cached[1]
	var actor := _actor(scene, 2, 1002)
	actor.parts.part.material_override.albedo_texture = cached[2]
	var later := _actor(scene, 201, 1003)
	later.parts.part.material_override.albedo_texture = cached[capacity - 1]
	var reads := tracer.image_reads
	tracer._snapshot(0.016)
	var label := "return at %d layers: " % capacity
	check(tracer.image_reads == reads + 1 and _uploads(tracer) == 1 and tracer._next_layer == capacity,
		label + "one new texture requires one read and upload (%d reads, %d uploads)" % [tracer.image_reads - reads, _uploads(tracer)])
	tracer._update_limits()
	check(tracer.limits_report.layers.allocated == capacity and tracer.limits_report.textures.evicted == 1,
		label + "untouched textures still count toward the cache and only one eviction is reported")
	var id := first.get_instance_id()
	var slot: Dictionary = tracer._slots[id]
	check(slot.layers[1] == 0 and tracer._slots[existing.get_instance_id()].layers[0] == 1
		and tracer._slots[actor.parts.part.get_instance_id()].layers[0] == 2,
		label + "the incoming second map, scenery and actor keep their original indices")
	var correct := false
	for op: Array in tracer._effect._ops:
		if op[0] == "material" and op[1] == id:
			var data: PackedByteArray = op[2]
			correct = data.size() == 80 and data.decode_s32(4) == slot.layers[0] and data.decode_s32(12) == 0 \
				and (data.decode_u32(8) & ELPathTracing.Effect.SURFACE_ALPHA) != 0
	check(correct and tracer._fallback_slots.is_empty(), label + "the submitted cutout has both final layers and coverage")
	reads = tracer.image_reads
	tracer.region = Rect2(180, -20, 40, 40)
	tracer._snapshot(0.016)
	check(tracer.image_reads == reads and tracer._slots[later.parts.part.get_instance_id()].layers[0] == capacity - 1,
		label + "a later camera cut still reuses untouched cached layers")
	tracer._effect = null
	tracer.free()
	scene.free()

func _recent_cut() -> void:
	var tracer := Probe.new()
	tracer._effect = ELPathTracing.Effect.new()
	tracer._texture_revision = ELIconUpscale.texture_revision
	var scene := ELAdventureScene.new()
	root.add_child(scene)
	scene.set_process(false)
	tracer._root = scene
	var half := ELPathTracing.LAYERS / 2
	var recent := _batch(scene, tracer, 0, 0)
	var material := recent.material_override as StandardMaterial3D
	material.emission_enabled = true
	material.emission_texture = _texture(1)
	for i in range(2, half): _actor(scene, 200, i)
	_actor(scene, 400, half)
	_actor(scene, 400, half + 1)
	tracer._snapshot(0.016)
	var original: Array = tracer._slots[recent.get_instance_id()].layers
	# Visit another region, then return to the original pair of layers.
	# Both must be warmer than those just left, regardless of layer number.
	for x in [200, 0]:
		tracer.region = Rect2(x - 20, -20, 40, 40)
		tracer._snapshot(0.016)
	var uploads := _uploads(tracer)
	var reads := tracer.image_reads
	for x in [400, 0, 400, 0]:
		tracer.region = Rect2(x - 20, -20, 40, 40)
		tracer._snapshot(0.016)
	check(reads == half and tracer.image_reads == half + 2 and _uploads(tracer) == uploads + 2,
		"return cuts retain recent albedo and emission with only two compulsory uploads (%d uploads)" % (_uploads(tracer) - uploads))
	check(tracer._next_layer == half and tracer._layer_counts.evicted == 2 and tracer._slots[recent.get_instance_id()].layers == original,
		"recently released layers keep their indices without growing a sparse atlas")
	tracer._effect = null
	tracer.free()
	scene.free()

func _pressure_cuts() -> void:
	var opening := range(89)
	var side := range(52, 124)
	# Both large cuts request 48 new textures. The first would displace
	# 23 layers that just left the screen. The second fits exactly alongside
	# the previous view. Also exercise the boundary for smaller batches.
	var far := range(43) + range(89, 103) + range(124, 172)
	var near := range(8) + range(75, 172)
	var crowded := range(72) + range(89, 109) + range(124, 147)
	var fits := range(56) + range(89, 117) + range(124, 148)
	var routes := {
		"dense return": [opening, side, opening, far, opening],
		"crowded return": [opening, side, opening, crowded, opening],
		"equal spare": [opening, side, opening, fits],
		"older idle slots": [opening, side, near, side],
		"sparse": [range(75), range(75, 150), range(75)],
	}
	for label: String in routes:
		var route: Array = routes[label]
		var tracer := Probe.new()
		tracer._effect = ELPathTracing.Effect.new()
		tracer._texture_revision = ELIconUpscale.texture_revision
		var scene := ELAdventureScene.new()
		root.add_child(scene)
		scene.set_process(false)
		tracer._root = scene
		var textures := {}
		for i in route.size():
			for key: int in route[i]:
				if not textures.has(key): textures[key] = _texture(key)
				var actor := _actor(scene, 100 * i, key)
				actor.parts.part.material_override.albedo_texture = textures[key]
		for i in route.size():
			tracer.region = Rect2(100 * i - 20, -20, 40, 40)
			tracer._snapshot(0.016)
		if label.ends_with("return"):
			check(tracer._next_layer == textures.size() and tracer.image_reads == textures.size() and tracer._layer_counts.evicted == 0,
				"%s cuts preserve the previous view (%d reads for %d textures)" % [label, tracer.image_reads, textures.size()])
		else:
			check(tracer._next_layer == ELPathTracing.LAYERS / 2 and (label == "sparse" or tracer.image_reads == textures.size()),
				"%s cuts keep the small atlas (%d layers, %d reads)" % [label, tracer._next_layer, tracer.image_reads])
		tracer._effect = null
		tracer.free()
		scene.free()

func _material_bytes() -> void:
	var tracer := Probe.new()
	tracer._effect = ELPathTracing.Effect.new()
	var flags := ELPathTracing.SURFACE_EMISSION | ELPathTracing.SURFACE_EMISSION_MULTIPLY
	var look := {"texture": _texture(0, true), "cutoff": 0.4, "opacity": 0.75,
		"tint": Color(0.1, 0.2, 0.3), "emission": Color(0.7, 0.8, 0.9), "emission_energy": 1.5,
		"emission_texture": _texture(1), "flags": flags, "uv": Vector4(2.0, 0.5, -0.5, 0.25)}
	var saved := look.duplicate()
	var material := tracer._material(look)
	var actual_flags := flags | ELPathTracing.SURFACE_ALPHA
	var expected := PackedInt32Array([0, 0, ELPathTracing._shader_flags(actual_flags), 1]).to_byte_array()
	expected.append_array(PackedFloat32Array([0.1, 0.2, 0.3, 0.75, 0.7, 0.8, 0.9, 1.5, 2.0, 0.5, -0.5, 0.25]).to_byte_array())
	expected.append_array(PackedInt32Array([-1, -1, actual_flags, 0]).to_byte_array())
	check(material == [expected, actual_flags, [0, 1]] and look == saved, "resident cutout and emission match all 80 shader bytes without mutating the source")
	var plain := tracer._material({"texture": null, "cutoff": 0.25})
	expected = PackedInt32Array([0, -1, 0, -1]).to_byte_array()
	expected.append_array(PackedFloat32Array([1, 1, 1, 0.25, 0, 0, 0, 0, 1, 1, 0, 0]).to_byte_array())
	expected.append_array(PackedInt32Array([-1, -1, 0, 0]).to_byte_array())
	check(plain == [expected, 0, [-1, -1]], "untextured records retain default colours, cutoff, UVs and signed layer sentinels")
	if OS.get_cmdline_user_args().has("--bench-layers"):
		var samples := []
		for i in 55:
			var start := Time.get_ticks_usec()
			for j in 512: tracer._material(look)
			if i >= 4: samples.append(Time.get_ticks_usec() - start)
		samples.sort()
		print("512 resident materials, median us: ", samples[25])
	tracer._effect = null
	tracer.free()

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
	var before := tracer.image_reads
	var saved := look.duplicate()
	var fallback := _use(tracer, id, look)
	check(tracer.image_reads - before == (2 if second else 1), kind + ": overflowing textures are each read once")
	check(look == saved, kind + ": average-colour fallback leaves the authored material intact for recovery")
	if kind == "metal":
		check(not tracer._averages.has([look.metal_texture, false]), "unused metal masks do not compute a fallback colour")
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
	var recovered := {}
	for upload: Array in tracer._effect._pending_ops:
		if upload[0] == "layer": recovered[upload[1]] = upload.size() > 3 and upload[3]
	check(recovered.get(slot.layers[0]) == (not cut) and (not second or recovered.get(slot.layers[1]) == (kind == "emission")),
		kind + ": repaired layers preserve the filtering policy of their original binding")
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

func _generated_mips() -> void:
	var tracer := Probe.new()
	tracer._effect = ELPathTracing.Effect.new()
	var authored := Image.create_empty(ELPathTracing.LAYER_SIZE, ELPathTracing.LAYER_SIZE, false, Image.FORMAT_RGBA8)
	authored.fill(Color.WHITE)
	authored.generate_mipmaps()
	var bytes := authored.get_data()
	bytes[authored.get_mipmap_offset(1)] = 17
	var atlas := ImageTexture.create_from_image(Image.create_from_data(authored.get_width(), authored.get_height(), true, Image.FORMAT_RGBA8, bytes))
	atlas.set_meta(ELTexture.AUTHORED_MASK_MIPS, 3)
	var metal := _texture(1)
	_use(tracer, 1, {"texture": _texture(0), "flags": ELPathTracing.SURFACE_METAL, "metal_texture": metal})
	_use(tracer, 2, {"texture": _texture(2, true), "cutoff": 0.5})
	_use(tracer, 3, {"texture": _texture(3), "solid": true})
	_use(tracer, 4, {"texture": atlas})
	var ops := tracer._effect._take_uploads()
	check(ops.size() == 5 and ops[0].size() == 4 and ops[0][3], "generated opaque albedo requests linear colour mip filtering")
	check(ops.size() == 5 and ops[1].size() == 3 and ops[2].size() == 3 and ops[3].size() == 3,
		"metal data, alpha coverage and solid terrain skip the colour mip pass")
	check(ops.size() == 5 and ops[4].size() == 3 and ops[4][2] == bytes, "authored chains reach the device unchanged even when their base is opaque")
	# The metal shader only samples level zero. An opaque texture may also
	# appear later as paint or emission, even in a different snapshot.
	var reads := tracer.image_reads
	var record := _use(tracer, 5, {"texture": metal})
	_use(tracer, 6, {"texture": metal})
	var promoted := tracer._effect._take_uploads()
	check(record.decode_s32(4) == 1 and promoted == [["colour_mips", 1]] and tracer.image_reads == reads,
		"first colour use of a resident mask filters in place once without another read or upload")
	check(ops[1].size() == 3, "promoting a resident mask cannot mutate a submitted upload")
	var paint := _texture(5)
	for colour_first: bool in [true, false]:
		var shared := _texture(6)
		var mask_look := {"texture": paint, "flags": ELPathTracing.SURFACE_METAL, "metal_texture": shared}
		var lit_look := {"texture": paint, "flags": ELPathTracing.SURFACE_EMISSION, "emission_texture": shared}
		var first := _use(tracer, 7, lit_look if colour_first else mask_look)
		var last := _use(tracer, 8, mask_look if colour_first else lit_look)
		var pending := tracer._effect._take_uploads()
		var layer := first.decode_s32(12)
		var matching := pending.filter(func(op: Array) -> bool: return op[1] == layer)
		check(layer == last.decode_s32(12) and matching.size() == 1 and matching[0][0] == "layer" and matching[0].size() == 4 and matching[0][3],
			"shared mask and emission use one filtered upload for colour_first=%s" % colour_first)
	tracer._effect = null
	tracer.free()

func _shared_fallback() -> void:
	var tracer := Probe.new()
	tracer._effect = ELPathTracing.Effect.new()
	var tiles := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	tiles.fill(Color.WHITE)
	tiles.fill_rect(Rect2i(16, 16, 32, 32), Color.BLACK)
	var flat := tracer._layer_image(ImageTexture.create_from_image(tiles), true)
	check(absf(flat.get_pixel(0, 0).srgb_to_linear().r - 0.75) < 0.005,
		"terrain bounces use the atlas area in linear light, including the outer tiles")
	var image := Image.create(13, 7, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.8, 0.1, 0.3))
	image.fill_rect(Rect2i(1, 1, 4, 5), Color(0.5, 0.9, 0.2))
	var texture := ImageTexture.create_from_image(image)
	var flags := ELPathTracing.SURFACE_EMISSION | ELPathTracing.SURFACE_EMISSION_MULTIPLY
	var look := {"texture": texture, "emission_texture": texture, "flags": flags, "emission": Color.WHITE}
	# Force capacity pressure without preparing another 256 distinct images.
	tracer._next_layer = ELPathTracing.LAYERS
	for i in ELPathTracing.LAYERS: tracer._pinned[i] = true
	for solid in [false, true]:
		look.solid = solid
		var expected := ELPathTracing.PtScene.linear_mean(tracer._layer_image(texture, solid))
		var before := tracer.image_reads
		var record := _use(tracer, 1, look)
		check(tracer.image_reads == before + 1, "shared albedo and emission read only the new texture variant")
		check(record.slice(16, 28) == PackedFloat32Array([expected.r, expected.g, expected.b]).to_byte_array(),
			"fallback preserves the exact prepared layer average for solid=%s" % solid)
		if not solid:
			check(record.slice(16, 28) == record.slice(32, 44), "shared emission uses the same linear average as albedo")
		check(_use(tracer, 1, look) == record and tracer.image_reads == before + 1, "repeated fallback uses cached averages")
	tracer._reset()
	check(tracer._averages.is_empty(), "a texture revision discards all cached fallback variants")
	tracer._effect = null
	tracer.free()

func _sparse_fallbacks() -> void:
	var tracer := Probe.new()
	tracer._effect = ELPathTracing.Effect.new()
	var texture := _texture(555)
	# A large visible set sharing resident materials, plus two missing keys
	# bound four times. Include an absent texture and a resident second map.
	tracer._next_layer = ELPathTracing.LAYERS
	tracer._layer_keys.resize(ELPathTracing.LAYERS)
	for layer in ELPathTracing.LAYERS:
		var key := [_texture(layer), false]
		tracer._layer_keys[layer] = key
		tracer._layers[key] = [layer, false]
	for id in 4096:
		var layer := id % ELPathTracing.LAYERS
		tracer._slots[id] = {"look": {"texture": tracer._layer_keys[layer][0]}, "layers": [layer, -1]}
	tracer._slots[0] = {"look": {"texture": null, "metal_texture": tracer._layer_keys[0][0]}, "layers": [-1, 0]}
	_use(tracer, 4096, {"texture": texture, "emission_texture": texture, "flags": ELPathTracing.SURFACE_EMISSION})
	_use(tracer, 4097, {"texture": texture, "solid": true, "metal_texture": texture, "flags": ELPathTracing.SURFACE_METAL})
	var ops := []
	var reads := tracer.image_reads
	tracer._update_limits()
	check(tracer.limits_report.layers.used == ELPathTracing.LAYERS and tracer.limits_report.textures.active_without_layer == 2
		and tracer.limits_report.textures.active_fallback_bindings == 4, "distinct missing variants and individual fallback bindings are counted separately")
	ELPathTracing._layers_warned = true
	_repair(tracer, ops)
	if OS.get_cmdline_user_args().has("--bench-layers"):
		var repairs := []; var reports := []
		for i in 35:
			var start := Time.get_ticks_usec()
			_repair(tracer, ops)
			var split := Time.get_ticks_usec()
			tracer._update_limits()
			var end := Time.get_ticks_usec()
			if i >= 4:
				repairs.append(split - start)
				reports.append(end - split)
		repairs.sort(); reports.sort()
		print("4098 slots, median us: retry=%d report=%d" % [repairs[15], reports[15]])
	check(ops.is_empty() and tracer.image_reads == reads, "sparse fallbacks perform no image work while full")
	var transient := {"texture": texture, "flags": 0}
	_use(tracer, -1, transient)
	check(tracer._fallback_slots.has(-1), "wind slots participate in sparse repairs")
	_use(tracer, -1, {"texture": tracer._layer_keys[2][0], "flags": 0})
	check(not tracer._fallback_slots.has(-1), "a replacement material removes obsolete repairs")
	_use(tracer, -1, transient)
	tracer._forget_snapshot_slot(-1)
	check(not tracer._fallback_slots.has(-1), "retiring a wind slot removes its pending repair")
	for id in range(0, 4096, ELPathTracing.LAYERS):
		tracer._slots.erase(id)
		tracer._slots.erase(id + 1)
	_repair(tracer, ops)
	tracer._update_limits()
	check(ops.size() == 2 and ops[0][1] == 4096 and ops[1][1] == 4097 and tracer.image_reads == reads + 2
		and tracer.limits_report.textures.active_fallback_bindings == 0, "repair reads each missing key once and rewrites only the two affected materials")
	check(tracer._fallback_slots.is_empty(), "successful recovery retires all pending repairs")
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
	tracer._clear_snapshot_slots()
	tracer._pinned.clear()
	_repair(tracer, [])
	tracer._snapshot(0.016)
	check(tracer._slots[id].layers[0] >= 0, "returning key: a newly visible cached failure requests repair even without another slot leaving that frame")
	tracer._effect = null
	tracer.free()
	scene.free()
