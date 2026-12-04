extends SceneTree
## CPU-only lifetime checks for ordered pose deduplication and exact wind
## descriptors. No rendering device, mesh-budget or lighting changes.
var checks := 0
var failures := 0
class DescriptorProbe extends ELPathTracing.Effect:
	var descriptions := 0
	func _describe(entries: Array) -> Array[RDAccelerationStructureInstance]:
		descriptions += 1
		return super._describe(entries)
func _initialize() -> void: _run.call_deferred()
func check(ok: bool, message: String) -> void:
	checks += 1
	print(("PASS: " if ok else "FAIL: ") + message)
	if not ok: failures += 1

func _slot(effect: ELPathTracing.Effect, id: int) -> Dictionary:
	var slot := {"index": absi(id), "vertex": 0, "vertices": 0, "corner": 0, "corners": 0,
		"normal": 0, "normals": 0, "blas": RID(), "posed": true, "mask": 1}
	effect._slots[id] = slot
	return slot

func _wind_batches() -> void:
	var effect := DescriptorProbe.new()
	var wind := ELTreeWind.new()
	var material := wind.material_for(StandardMaterial3D.new(), Vector3(0, -0.7, 0)) as ShaderMaterial
	var transforms := [Transform3D.IDENTITY,
		Transform3D(Basis.from_euler(Vector3(0.1, 0.9, -0.2)).scaled(Vector3(-2, 0.5, 1.3)), Vector3(7, 3, -9))]
	var ids := PackedInt64Array([-31, -32])
	var entries := []
	for i in ids.size():
		var slot := _slot(effect, ids[i])
		slot.first_index = 17 + i
		slot.uv = true
		effect._pose(ids[i], PackedByteArray(), ELPathTracing._wind_parameters(material, transforms[i]))
		entries.append([ids[i], transforms[i], 77 + i * 100])
	effect._apply_ops([["wind_members", ids, 51, material.get_shader_parameter("tree_phase")]])
	var groups := [[801, 51, entries]]
	var initial := effect._held_instances(groups)
	check(initial.size() == 2 and effect.descriptions == 1, "tracked wind group describes both exact placements once")
	var first: PackedByteArray = effect._expand_push(effect._slots[ids[0]])
	var saved := first.duplicate()
	var exact := true
	var immutable := true
	for frame in 300:
		var phase := Vector3(frame * 0.13, frame * 0.23, frame * 0.31)
		material.set_shader_parameter("tree_phase", phase)
		effect._apply_ops([["wind_phase", ids, 51, phase]])
		for i in ids.size():
			var slot: Dictionary = effect._slots[ids[i]]
			var actual := effect._expand_push(slot)
			var reference := PackedInt32Array([slot.vertex, slot.first_index, slot.corner, slot.corners | (0x80000000 if slot.uv else 0)]).to_byte_array()
			reference.append_array(ELPathTracing._wind_parameters(material, transforms[i]))
			exact = exact and actual == reference and actual.size() == 96
			# The first expansion uploads UVs; subsequent poses do not.
			slot.uv = false
		var described := effect._held_instances(groups)
		immutable = immutable and described[0] == initial[0] and described[1] == initial[1]
	check(exact, "300 shared phases produce byte-exact legacy EXPAND constants for ordinary and mirrored transforms")
	check(first == saved, "render-side template updates never mutate an earlier returned buffer")
	check(immutable and effect.descriptions == 1, "300 phase updates reuse the whole wind descriptor group without re-describing its trees")
	check(effect._dirty == [-31, -32], "batched phases preserve every dirty tree exactly once in first-submission order")
	var old_phase: Vector3 = effect._slots[-31].wind_phase
	effect._wind_members(ids, 52)
	effect._wind_phase(ids, 51, Vector3(900, 901, 902))
	check(effect._slots[-31].wind_phase == old_phase, "an old membership version cannot change newly rebound slots")
	effect._free_slot(-31)
	var replacement := _slot(effect, -31)
	replacement.first_index = 83
	replacement.uv = true
	effect._pose(-31, PackedByteArray(), ELPathTracing._wind_parameters(material, transforms[0]))
	effect._wind_phase(ids, 52, Vector3(700, 701, 702))
	check(not replacement.has("wind_phase"), "free/redefine rejects an earlier batch's phase even when the negative ID is reused")
	material.set_shader_parameter("tree_amount", 0.0)
	var off := ELPathTracing._wind_parameters(material, transforms[0])
	effect._pose(-31, PackedByteArray(), off)
	var off_push := effect._expand_push(replacement)
	check(off_push.slice(16) == off and off_push.decode_float(76) == 0.0, "generic amplitude/root/placement constants replace the cached render prefix exactly")
	effect._wind_members(PackedInt64Array([-31]), 53)
	effect._pose(-31, PackedByteArray(), off)
	effect._wind_phase(PackedInt64Array([-31]), 53, Vector3.ONE)
	check(not replacement.has("wind_phase"), "a generic pose invalidates an older batch binding before another shared phase")
	var retained: WeakRef = weakref(initial[1])
	initial.clear()
	effect._clear_scene(false)
	check(retained.get_ref() == null and effect._group_lists.is_empty() and effect._steady_list.is_empty(), "geometry reset releases grouped descriptors as well as slots and cached push templates")

func _run() -> void:
	var effect := ELPathTracing.Effect.new()
	_slot(effect, -1)
	_slot(effect, -2)
	var wind := PackedByteArray()
	wind.resize(80)
	effect._pose(-1, PackedByteArray(), wind)
	effect._pose(-2, PackedByteArray(), wind)
	effect._pose(-1, PackedByteArray(), wind)
	check(effect._dirty == [-1, -2] and effect._dirty_ids.size() == 2, "pose deduplication retains first submission order with constant-time membership")
	effect._pose(-999, PackedByteArray(), wind)
	check(effect._dirty == [-1, -2] and not effect._dirty_ids.has(-999), "missing slots cannot add dirty membership")
	effect._free_slot(-1)
	check(effect._dirty == [-2] and not effect._dirty_ids.has(-1), "free removes both dirty order and membership")
	_slot(effect, -1)
	effect._pose(-1, PackedByteArray(), wind)
	check(effect._dirty == [-2, -1] and effect._dirty_ids.size() == 2, "reused slot IDs enter at their new submission position")
	effect._clear_scene(false)
	check(effect._dirty.is_empty() and effect._dirty_ids.is_empty(), "geometry reset clears ordered dirty state and membership")
	var slot := _slot(effect, -1)
	var entry := [-1, Transform3D.IDENTITY]
	var initial: RDAccelerationStructureInstance = effect._describe([entry])[0]
	var same: RDAccelerationStructureInstance
	for i in 300: same = effect._describe([entry])[0]
	check(same == initial and slot.wind_instance.size() == 8, "unchanged wind descriptors reuse the same bounded instance for300 snapshots")
	effect._pose(-1, PackedByteArray(), wind)
	check(effect._describe([entry])[0] == initial, "wind pose changes keep descriptor identity when transform and BLAS identity stay fixed")
	entry[1] = Transform3D(Basis.from_scale(Vector3(-2, 0.5, 1.3)), Vector3(3, 4, 5))
	var changed: RDAccelerationStructureInstance = effect._describe([entry])[0]
	check(changed != initial and changed.transform == entry[1] and initial.transform == Transform3D.IDENTITY, "placement change replaces the descriptor without mutating an earlier queued instance")
	entry.append(111)
	var prior := changed
	changed = effect._describe([entry])[0]
	check(changed != prior and changed.id == (slot.index | (111 << 16)), "fog tint is part of descriptor identity")
	prior = changed
	slot.index += 1
	changed = effect._describe([entry])[0]
	check(changed != prior and changed.id == (slot.index | (111 << 16)), "slot index is part of descriptor identity")
	prior = changed
	slot.mask = 4
	changed = effect._describe([entry])[0]
	check(changed != prior and changed.mask == 4, "material ray mask invalidates the cached descriptor")
	prior = changed
	slot.facing = 0
	changed = effect._describe([entry])[0]
	check(changed != prior and changed.flags == 0, "material facing invalidates the cached descriptor")
	# A dummy-server RID is enough to test exact identity here. It is never
	# passed to an acceleration build and is freed by its own server below.
	var marker := RenderingServer.canvas_create()
	prior = changed
	slot.blas = marker
	changed = effect._describe([entry])[0]
	check(changed != prior and changed.blas == marker, "replacement BLAS identity invalidates the cached descriptor")
	slot.blas = RID()
	RenderingServer.free_rid(marker)
	prior = effect._describe([entry])[0]
	effect._hit_range += 1
	changed = effect._describe([entry])[0]
	check(changed != prior and changed.hit_sbt_range == effect._hit_range, "shader hit range is part of descriptor identity")
	slot.posed = false
	check(effect._describe([entry]).is_empty(), "an unposed slot remains absent despite a cached descriptor")
	slot.posed = true
	_slot(effect, 1)
	var positive := effect._describe([[1, Transform3D.IDENTITY], [1, entry[1]]])
	check(positive.size() == 2 and positive[0] != positive[1] and positive[0].transform != positive[1].transform and not effect._slots[1].has("wind_instance"), "shared positive-ID static meshes keep distinct placement descriptors")
	_slot(effect, -10)
	effect._describe([[-10, Transform3D.IDENTITY]])
	var freed: WeakRef = weakref(effect._slots[-10].wind_instance[7])
	effect._free_slot(-10)
	check(freed.get_ref() == null, "free releases a descriptor retained only by its wind slot")
	_slot(effect, -10)
	effect._describe([[-10, Transform3D.IDENTITY]])
	var reset: WeakRef = weakref(effect._slots[-10].wind_instance[7])
	effect._clear_scene(true)
	check(reset.get_ref() == null and effect._slots.is_empty() and effect._dirty.is_empty() and effect._dirty_ids.is_empty(), "full reset releases descriptors and pose membership together")
	_slot(effect, -20)
	effect._describe([[-20, Transform3D.IDENTITY]])
	var geometry_reset: WeakRef = weakref(effect._slots[-20].wind_instance[7])
	effect._apply_ops([["reset", false]])
	_slot(effect, -20)
	effect._describe([[-20, Transform3D.IDENTITY]])
	check(geometry_reset.get_ref() == null and effect._slots[-20].wind_instance.size() == 8, "geometry-only reset and negative-ID reuse create a new descriptor")
	_slot(effect, -10)
	effect._describe([[-10, Transform3D.IDENTITY]])
	var rejected: WeakRef = weakref(effect._slots[-10].wind_instance[7])
	effect._pose(-10, PackedByteArray(), wind)
	effect._warned = true
	effect._define(["define", -10, ELPathTracing.Effect.VERTEX_CAPACITY + 1, PackedInt32Array([0, 1, 2]).to_byte_array(), PackedByteArray(), PackedByteArray()])
	check(rejected.get_ref() == null and not effect._slots.has(-10) and not effect._dirty_ids.has(-10), "a rejected redefinition cannot retain the previous slot's descriptor or dirty membership")
	effect._clear_scene()
	_wind_batches()
	print("PT SUBMISSION: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
