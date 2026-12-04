extends SceneTree
## CPU-only geometry residency regressions. Real snapshot/queue/rejection,
## release, reset and rebuild code run against tiny bounded ranges. Successful
## GPU uploads alone are replaced in QueueEffect; the native map GPU probe
## verifies those separately with full budgets and real BLAS resources.
## godot --headless --path game --script ../tools/path_tracing_geometry_check.gd

var checks := 0
var failures := 0

class Probe extends ELPathTracing:
	var region := Rect2(-20, -20, 40, 40)
	func _trace_region() -> Rect2: return region
	func _effect_lights(_delta := 0.0) -> PackedFloat32Array: return PackedFloat32Array()
	func _secondary_lights() -> PackedFloat32Array: return PackedFloat32Array()

class NoNormalBuffer extends ELPathTracing.Effect:
	func _grow_normals() -> bool: return false

class QueueEffect extends ELPathTracing.Effect:
	var definitions := []
	static func resident(effect: ELPathTracing.Effect, id: int, vertices: int, corners := 3, normals := 0) -> void:
		var index: int = effect._free_indices.pop_back() if not effect._free_indices.is_empty() else effect._next_slot
		if index == effect._next_slot: effect._next_slot += 1
		effect._slots[id] = {"index": index, "vertex": effect._vertex_ranges.allocate(vertices), "vertices": vertices,
			"corner": effect._corner_ranges.allocate(corners), "corners": corners,
			"normal": effect._normal_ranges.allocate(normals), "normals": normals, "blas": RID()}
	func _define(op: Array) -> void:
		definitions.append(op[1])
		if _free_slot(op[1]): _capacity_released = true
		var corners: int = op[3].size() / 4
		var normals: int = op[5].size() / 12
		if _vertex_ranges.largest_free() < op[2] or _corner_ranges.largest_free() < corners or _normal_ranges.largest_free() < normals or _slots.size() >= SLOT_CAPACITY:
			# This branch rejects before any RenderingDevice call in real code.
			super._define(op)
			return
		_skipped.erase(op[1])
		_capacity_skips.erase(op[1])
		resident(self, op[1], op[2], corners, normals)
	func _update_material(_id: int, _record: PackedByteArray) -> void: pass
	func _pose(_id: int, _positions: PackedByteArray, _wind: PackedByteArray) -> void: pass

func _initialize() -> void: _run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	print(("PASS: " if ok else "FAIL: ") + message)
	if not ok: failures += 1

func _run() -> void:
	_snapshot_order()
	_capacity_recovery()
	_final_occupancy()
	_removed_and_reset()
	_failure_reasons()
	_fragmentation_and_cooldown()
	_native_map_vertex_budget()
	print("PT GEOMETRY: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _small(effect: ELPathTracing.Effect = null, vertices := 100, corners := 300, normals := 300) -> ELPathTracing.Effect:
	if effect == null: effect = ELPathTracing.Effect.new()
	effect._vertex_ranges = ELPathTracing.Ranges.new(vertices)
	effect._corner_ranges = ELPathTracing.Ranges.new(corners)
	effect._normal_ranges = ELPathTracing.Ranges.new(normals)
	effect._warned = true
	return effect

func _define(id: int, vertices: int, corners := 3, normals := 0) -> Array:
	var indices := PackedInt32Array()
	indices.resize(corners)
	var normal_bytes := PackedByteArray()
	normal_bytes.resize(normals * 12)
	return ["define", id, vertices, indices.to_byte_array(), PackedByteArray(), normal_bytes]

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

func _actor(scene: ELAdventureScene, x: float) -> ELModel:
	var model := ELModel.new()
	var part := MeshInstance3D.new()
	part.name = "part"
	part.mesh = _mesh()
	part.material_override = StandardMaterial3D.new()
	model.add_child(part)
	model.parts.part = part
	scene.add_child(model)
	model.position.x = x
	model.set_process(false)
	return model

func _snapshot_order() -> void:
	var tracer := Probe.new()
	tracer._effect = ELPathTracing.Effect.new()
	tracer._texture_revision = ELIconUpscale.texture_revision
	var scene := ELAdventureScene.new()
	root.add_child(scene)
	scene.set_process(false)
	tracer._root = scene
	var first := _actor(scene, 0)
	var second := _actor(scene, 200)
	var a: int = first.parts.part.get_instance_id()
	var b: int = second.parts.part.get_instance_id()
	tracer._snapshot(0.016)
	var initial := tracer._effect._ops.duplicate()
	tracer._effect._ops.clear()
	tracer.region = Rect2(180, -20, 40, 40)
	tracer._snapshot(0.016)
	var moved := tracer._effect._ops.duplicate()
	check(moved.size() >= 4 and moved[0] == ["free", a], "actual camera-cut snapshot retires its departing mesh before incoming definition")
	check(tracer._slots.size() == 1 and tracer._slots.has(b), "camera-cut CPU ownership is exactly the new view")
	var queue := _small(QueueEffect.new(), 4) as QueueEffect
	queue.submit(initial, [], {})
	queue.submit(moved, [], {})
	queue._apply_ops(queue._ops)
	check(queue._slots.size() == 1 and queue._slots.has(b) and queue._skipped.is_empty(), "two queued snapshots retain FIFO order and admit a view that fits, despite their combined footprint exceeding capacity")
	check(queue._rebuilds == 0, "the ordinary camera cut needs no compensating rebuild")
	queue._ops.clear()
	queue.queue_reset(false)
	queue.submit(initial, [], {})
	queue.submit(moved, [], {})
	queue._apply_ops(queue._ops)
	check(queue._slots.size() == 1 and queue._slots.has(b) and queue.definitions == [a, b, a, b], "geometry reset remains before its following snapshots without globally hoisting later frees")
	tracer._effect._ops.clear()
	for i in 12: tracer._snapshot(0.016)
	check(tracer._effect._ops.is_empty(), "unchanged held geometry emits no defines, frees, material or pose uploads")
	queue._clear_scene()
	tracer._effect = null
	tracer.free()
	scene.free()

func _capacity_recovery() -> void:
	var effect := _small()
	QueueEffect.resident(effect, 1, 60)
	QueueEffect.resident(effect, 2, 30)
	effect._apply_ops([_define(3, 40)])
	check(effect._skipped.get(3, false) and effect._capacity_skips.get(3) == Vector3i(40, 3, 0), "real rejected definition retains only scalar capacity requirements")
	check(effect._vertex_ranges.used == 90 and effect._slots.size() == 2, "rejection leaves resident allocations intact")
	for i in ELPathTracing.Effect.REBUILD_INTERVAL * 3: effect._apply_ops([])
	check(effect._rebuilds == 0 and not effect.take_overflow(), "unchanged genuinely full scene stays settled for three rebuild intervals")
	effect._apply_ops([["free", 999]])
	check(effect._rebuilds == 0 and effect._capacity_skips.size() == 1, "freeing a nonexistent resident does not trigger a retry")
	effect._apply_ops([["free", 1]])
	check(effect._rebuilds == 1 and effect.take_overflow(), "actual release that makes a rejected live mesh fit requests one geometry resend")
	check(not effect.take_overflow(), "geometry resend request is consumed once")
	for i in ELPathTracing.Effect.REBUILD_INTERVAL * 3: effect._apply_ops([])
	check(effect._rebuilds == 1 and not effect.take_overflow(), "waiting for the main-thread resend does not request it repeatedly")
	effect._apply_ops([["reset", false]])
	check(effect._capacity_skips.is_empty() and effect._skipped.is_empty() and not effect._rebuild_wanted, "geometry resend reset clears obsolete rejected demands and pending work")
	effect._clear_scene()

func _final_occupancy() -> void:
	var effect := _small(QueueEffect.new()) as QueueEffect
	QueueEffect.resident(effect, 1, 60)
	QueueEffect.resident(effect, 2, 30)
	effect._apply_ops([_define(3, 40)])
	effect._apply_ops([["free", 1], _define(4, 60)])
	check(effect._slots.has(4) and effect._capacity_skips.has(3), "replacement snapshot can consume capacity released earlier in the batch")
	check(effect._rebuilds == 0 and not effect.take_overflow(), "retry uses final batch occupancy, not temporary free space between operations")
	effect._apply_ops([_define(4, 60)])
	check(effect._rebuilds == 0, "same-size redefinition does not repeatedly rebuild a genuinely full view")
	effect._apply_ops([_define(4, 10)])
	check(effect._rebuilds == 1 and effect.take_overflow(), "shrinking a resident definition makes a rejected live mesh eligible")
	effect._clear_scene()

func _removed_and_reset() -> void:
	for full: bool in [false, true]:
		var effect := _small()
		QueueEffect.resident(effect, 1, 90)
		effect._apply_ops([_define(2, 30)])
		effect._apply_ops([["free", 2], ["free", 1]])
		check(effect._capacity_skips.is_empty() and effect._rebuilds == 0, "departed rejected mesh is erased before capacity recovery (reset mode %s)" % full)
		QueueEffect.resident(effect, 1, 90)
		effect._apply_ops([_define(2, 30)])
		effect._rebuild_wanted = true
		effect._capacity_released = true
		effect._apply_ops([["reset", full]])
		check(effect._capacity_skips.is_empty() and not effect._capacity_released and not effect._rebuild_wanted and effect._rebuilds == 0,
			"reset barrier clears recovery state while freeing residents (full=%s)" % full)
	var queue := _small(QueueEffect.new()) as QueueEffect
	QueueEffect.resident(queue, 1, 90)
	queue._apply_ops([_define(2, 30)])
	queue.submit([["free", 1]], [], {})
	queue.queue_reset(true)
	queue.submit([_define(3, 90), _define(4, 30)], [], {})
	queue._apply_ops(queue._ops)
	check(queue._slots.has(3) and not queue._slots.has(1) and not queue._capacity_skips.has(2) and queue._capacity_skips.has(4), "concatenated snapshots and full reset retain only the last context's live demand")
	check(queue._rebuilds == 0 and not queue.take_overflow(), "a release before a reset cannot spuriously retry a new full context")
	queue._clear_scene()

func _failure_reasons() -> void:
	var effect := _small()
	QueueEffect.resident(effect, 1, 90)
	effect._apply_ops([_define(2, 101)])
	effect._apply_ops([["free", 1]])
	check(effect._capacity_skips.has(2) and effect._rebuilds == 0, "a single mesh larger than the fixed budget never becomes retryable when empty")
	for i in ELPathTracing.Effect.REBUILD_INTERVAL * 2: effect._apply_ops([])
	check(effect._rebuilds == 0, "intrinsically oversized mesh causes no repeated rebuild")
	effect._clear_scene()
	var normals := _small(null, 100, 12, 12)
	QueueEffect.resident(normals, 1, 5, 6, 9)
	normals._apply_ops([_define(2, 5, 3, 6)])
	check(normals._capacity_skips.get(2) == Vector3i(5, 3, 6) and normals._normal_ranges.used == 9, "normal-range rejection records demand and rolls back vertex/corner allocations")
	normals._apply_ops([["free", 1]])
	check(normals._rebuilds == 1 and normals.take_overflow(), "normal capacity is part of recovery eligibility")
	normals._clear_scene()
	var corners := _small(null, 100, 12)
	QueueEffect.resident(corners, 1, 5, 9)
	corners._apply_ops([_define(2, 5, 6)])
	check(corners._capacity_skips.get(2) == Vector3i(5, 6, 0) and corners._vertex_ranges.used == 5, "corner-range rejection rolls back temporary vertex allocation")
	corners._apply_ops([["free", 1]])
	check(corners._rebuilds == 1 and corners.take_overflow(), "corner capacity is part of recovery eligibility")
	corners._clear_scene()
	var buffer := _small(NoNormalBuffer.new())
	QueueEffect.resident(buffer, 1, 30)
	buffer._apply_ops([_define(2, 5, 3, 3)])
	check(buffer._skipped.has(2) and buffer._capacity_skips.is_empty(), "GPU normals-buffer failure is excluded from capacity retries")
	buffer._apply_ops([["free", 1]])
	check(buffer._rebuilds == 0 and not buffer.take_overflow(), "resident release does not retry an unrelated GPU buffer failure")
	buffer._clear_scene()
	var slots := _small()
	for i in ELPathTracing.Effect.SLOT_CAPACITY: QueueEffect.resident(slots, i, 0, 0, 0)
	var rejected := ELPathTracing.Effect.SLOT_CAPACITY
	slots._apply_ops([_define(rejected, 5)])
	check(slots._capacity_skips.has(rejected), "slot-count rejection records the same bounded capacity demand")
	slots._apply_ops([["free", 0]])
	check(slots._rebuilds == 1 and slots.take_overflow(), "freeing a real slot permits recovery without increasing object capacity")
	slots._clear_scene()

func _fragmentation_and_cooldown() -> void:
	var effect := _small()
	QueueEffect.resident(effect, 1, 30)
	QueueEffect.resident(effect, 2, 30)
	QueueEffect.resident(effect, 3, 30)
	effect._apply_ops([["free", 1], ["free", 3], _define(4, 50)])
	check(effect._skipped.get(4, true) == false and effect._rebuilds == 1 and effect.take_overflow(), "existing fragmented-range compaction still requests a rebuild")
	effect._apply_ops([["reset", false]])
	QueueEffect.resident(effect, 1, 90)
	effect._apply_ops([_define(2, 30)])
	effect._apply_ops([["free", 1]])
	check(effect._rebuild_wanted and effect._rebuilds == 1 and not effect.take_overflow(), "capacity recovery obeys the existing rebuild cooldown")
	for i in ELPathTracing.Effect.REBUILD_INTERVAL: effect._apply_ops([])
	check(effect._rebuilds == 2 and effect.take_overflow(), "one pending capacity recovery is delivered after the cooldown")
	for i in ELPathTracing.Effect.REBUILD_INTERVAL * 2: effect._apply_ops([])
	check(effect._rebuilds == 2 and not effect.take_overflow(), "cooldown delivery does not become periodic retry work")
	effect._clear_scene()

func _native_map_vertex_budget() -> void:
	# Native mmission05's eight fixed movement poses requested this peak.
	# Exercise the real, non-power-of-two budget without allocating GPU data;
	# the rendered fresh/history/reset probe verifies the actual mesh set.
	const OBSERVED_VERTICES := 1350351
	const OBSERVED_CORNERS := 2117496
	var effect := QueueEffect.new()
	effect._warned = true
	var fits := effect._vertex_ranges.fits_packed(OBSERVED_VERTICES) and effect._corner_ranges.fits_packed(OBSERVED_CORNERS)
	check(fits, "full configured ranges admit the measured mmission05 route demand")
	if not fits: return
	QueueEffect.resident(effect, 1, OBSERVED_VERTICES, OBSERVED_CORNERS)
	var remainder := ELPathTracing.Effect.VERTEX_CAPACITY - OBSERVED_VERTICES
	QueueEffect.resident(effect, 2, remainder, 0)
	check(effect._vertex_ranges.used == ELPathTracing.Effect.VERTEX_CAPACITY and effect._vertex_ranges.largest_free() == 0,
		"measured demand plus headroom fills the exact configured vertex boundary")
	effect._apply_ops([_define(3, 1)])
	check(effect._capacity_skips.get(3) == Vector3i(1, 3, 0) and effect._slots.size() == 2,
		"one vertex beyond the full budget is rejected without disturbing resident geometry")
	for i in ELPathTracing.Effect.REBUILD_INTERVAL * 3: effect._apply_ops([])
	check(effect._rebuilds == 0 and not effect.take_overflow(),
		"unchanged full production-sized ranges do not rebuild repeatedly")
	effect._apply_ops([["free", 2]])
	check(effect._rebuilds == 1 and effect.take_overflow(),
		"a genuine release from the full-size vertex range permits one recovery request")
	effect._apply_ops([_define(3, remainder)])
	check(effect._slots.has(3) and effect._capacity_skips.is_empty() and effect._vertex_ranges.used == ELPathTracing.Effect.VERTEX_CAPACITY,
		"released tail capacity is reused exactly without increasing other budgets")
	effect._clear_scene()
	check(effect._vertex_ranges.used == 0 and effect._vertex_ranges.high == 0 and effect._corner_ranges.used == 0 and effect._capacity_skips.is_empty(),
		"full-size allocation and retry state are cleared on scene teardown")
