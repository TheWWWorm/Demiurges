extends SceneTree
## CPU-only geometry residency regressions. Real snapshot/queue/rejection,
## release, reset and rebuild code run against tiny bounded ranges. Successful
## GPU uploads alone are replaced in QueueEffect; the native map GPU probe
## verifies those separately with full budgets and real BLAS resources.
## godot --headless --path game --script ../tools/path_tracing_geometry_check.gd
## Append -- --bench-morph for CPU timings of recurring animated slot updates.
## Append -- --bench-models for warmed map snapshots with multi-part figures.
## Append -- --bench-load for the first snapshot of repeated map figures.

var checks := 0
var failures := 0

const Look := preload("res://src/render/path_trace_look.gd")

class Probe extends ELPathTracing:
	var region := Rect2(-20, -20, 40, 40)
	func _trace_region() -> Rect2: return region
	func _effect_lights(_delta := 0.0) -> PackedFloat32Array: return PackedFloat32Array()

class QueueEffect extends ELPathTracing.Effect:
	var definitions := []
	static func resident(effect: ELPathTracing.Effect, id: int, vertices: int, corners := 3) -> void:
		var index: int = effect._free_indices.pop_back() if not effect._free_indices.is_empty() else effect._next_slot
		if index == effect._next_slot: effect._next_slot += 1
		effect._slots[id] = {"index": index, "vertex": effect._vertex_ranges.allocate(vertices), "vertices": vertices,
			"corner": effect._corner_ranges.allocate(corners), "corners": corners, "skin": {}, "blas": RID()}
	func _define(op: Array) -> void:
		definitions.append(op[1])
		if _free_slot(op[1]): _capacity_released = true
		var corners: int = op[4].size() / 4
		if _vertex_ranges.largest_free() < op[3] or _corner_ranges.largest_free() < corners or _slots.size() >= object_capacity:
			# This branch rejects before any RenderingDevice call in real code.
			super._define(op)
			return
		_skipped.erase(op[1])
		_capacity_skips.erase(op[1])
		resident(self, op[1], op[3], corners)
	func _update_material(_id: int, _record: PackedByteArray) -> void: pass
	func _pose(_id: int, _positions: PackedByteArray) -> void: pass
	func _deform(_id: int, _bytes: PackedByteArray) -> void: pass

func _initialize() -> void: _run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	print(("PASS: " if ok else "FAIL: ") + message)
	if not ok: failures += 1

func _run() -> void:
	_lighting_options()
	_snapshot_order()
	_shadow_transitions()
	_shifted_parts()
	_part_changes()
	_shared_parts()
	_painted_parts()
	_arena_parts()
	_anchor_reuse()
	if OS.get_cmdline_user_args().has("--bench-models"):
		_bench_models()
		_bench_arena_models()
	if OS.get_cmdline_user_args().has("--bench-load"): _bench_load()
	_morph_updates()
	_shared_morphs()
	_capacity_recovery()
	_final_occupancy()
	_removed_and_reset()
	_failure_reasons()
	_fragmentation_and_cooldown()
	_native_map_vertex_budget()
	print("PT GEOMETRY: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _small(effect: ELPathTracing.Effect = null, vertices := 100, corners := 300) -> ELPathTracing.Effect:
	if effect == null: effect = ELPathTracing.Effect.new()
	effect._vertex_ranges = ELPathTracing.Ranges.new(vertices)
	effect._corner_ranges = ELPathTracing.Ranges.new(corners)
	effect._warned = true
	return effect

func _define(id: int, vertices: int, corners := 3) -> Array:
	var indices := PackedInt32Array()
	indices.resize(corners)
	return ["define", id, PackedByteArray(), vertices, indices.to_byte_array(), PackedByteArray(), false]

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

func _actor(scene: Node3D, x: float) -> ELModel:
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

func _lighting_options() -> void:
	var tracer := Probe.new()
	tracer._effect = ELPathTracing.Effect.new()
	tracer._texture_revision = ELIconUpscale.texture_revision
	tracer.settings = ELSettings.new()
	var scene := ELAdventureScene.new()
	root.add_child(scene)
	scene.set_process(false)
	tracer._root = scene
	tracer._snapshot(0.016)
	for change: Array in [["sky_light", 0.35, true], ["sky_light", 0.35, false],
			["light_bounces", 4, true], ["light_bounces", 5, false], ["light_bounces", 1, true]]:
		tracer._effect.history_reset = false
		tracer.settings.values[change[0]] = change[1]
		tracer._snapshot(0.016)
		check(tracer._effect.history_reset == change[2],
			"history reset for %s = %s matches effective change %s" % change)
	tracer._effect = null
	tracer.free()
	scene.free()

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
	check(moved.size() >= 3 and moved[0] == ["free", a], "actual camera-cut snapshot retires its departing mesh before incoming definition")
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

func _shadow_transitions() -> void:
	var tracer := Probe.new()
	var queue := _small(QueueEffect.new()) as QueueEffect
	tracer._effect = queue
	tracer._texture_revision = ELIconUpscale.texture_revision
	var scene := ELAdventureScene.new()
	root.add_child(scene)
	scene.set_process(false)
	tracer._root = scene
	var actor := _actor(scene, 0)
	var part: MeshInstance3D = actor.parts.part
	var fixed := part.duplicate() as MeshInstance3D
	actor.add_child(fixed)
	actor.parts.fixed = fixed
	var id := part.get_instance_id()
	var arrival := _actor(scene, 4)
	arrival.hide()
	var glow := _actor(scene, 5)
	glow.hide()
	var paint := glow.parts.part.material_override as StandardMaterial3D
	paint.set_meta(ELFigure.AUTHORED_FULLBRIGHT, true)
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tracer._snapshot(0.016)
	queue._apply_ops(queue._ops)
	queue._ops.clear()
	check(queue._stirring.is_empty(), "the initial scene needs no shadow invalidation")
	for i in 24: tracer._snapshot(0.016)
	check(queue._instances.is_empty() and queue._frame.groups.size() == 1 and queue._ops.is_empty(),
		"a resting actor has no prior moving placement to compare on its first step")
	part.position.x += 1.0
	actor.sample_count += 1
	tracer._snapshot(0.016)
	queue._apply_ops(queue._ops)
	check(queue._instances.size() == 2 and queue._stirring.keys() == [id],
		"one rigid piece leaving its held group stirs only its own shadow")
	queue._ops.clear()
	for i in 24:
		tracer._snapshot(0.016)
		queue._settle()
	check(queue._ops.is_empty() and queue._stirring.is_empty(), "an actor at rest lets shadow history settle again")
	arrival.show()
	glow.show()
	tracer._snapshot(0.016)
	queue._apply_ops(queue._ops)
	check(queue._stirring.keys() == [arrival.parts.part.get_instance_id()] and queue._slots.has(glow.parts.part.get_instance_id()),
		"only the arriving solid actor stirs shadows, never a floating glow")
	queue._ops.clear()
	var aura := glow.parts.part.duplicate() as MeshInstance3D
	actor.add_child(aura)
	actor.parts.aura = aura
	actor.sample_count += 1
	fixed.position.z += 1.0
	tracer._snapshot(0.016)
	check(queue._ops.filter(func(op: Array) -> bool: return op[0] == "stir") == [["stir", fixed.get_instance_id()]],
		"a moving rigid piece leaves its held shadow even when a new glow prevents holding the actor")
	queue._clear_scene()
	tracer._effect = null
	tracer.free()
	scene.free()

func _shifted_parts() -> void:
	for map in [true, false]:
		var tracer := Probe.new()
		tracer._profile_snapshot = true
		tracer._effect = ELPathTracing.Effect.new()
		tracer._texture_revision = ELIconUpscale.texture_revision
		var scene: Node3D = ELAdventureScene.new() if map else ELArena.new()
		root.add_child(scene)
		scene.set_process(false)
		tracer._root = scene
		if not map: tracer._arena = scene
		var first := _actor(scene, 0)
		_actor(scene, 1)
		_actor(scene, 2)
		var actor := _actor(scene, 3)
		var part: MeshInstance3D = actor.parts.part
		var id := part.get_instance_id()
		var other := part.duplicate() as MeshInstance3D
		actor.add_child(other)
		actor.parts.other = other
		tracer._snapshot(0.016)
		tracer._effect._ops.clear()
		first.hide()
		actor.sample_count += 1
		part.position.x = 1.0
		tracer._snapshot(0.016)
		var marks := tracer._effect._ops.filter(func(op: Array) -> bool: return op[0] == "stir")
		check(marks == [["stir", id]] and (not map or tracer.snapshot_profile_counts.model_pose_reuse == 1),
			"shifted placements stir the moving part alone, including reused poses (map=%s)" % map)
		tracer._effect._ops.clear()
		first.show()
		actor.sample_count += 1
		part.position.x = 0.0
		tracer._snapshot(0.016)
		check(tracer._effect._ops.has(["stir", id]) and not tracer._effect._ops.has(["stir", other.get_instance_id()]),
			"the return compares against the last placement even when the last full pose matches (map=%s)" % map)
		tracer._effect = null
		tracer.free()
		scene.free()

func _shared_parts() -> void:
	var tracer := Probe.new()
	tracer._profile_snapshot = true
	tracer._effect = ELPathTracing.Effect.new()
	tracer._texture_revision = ELIconUpscale.texture_revision
	var scene := ELAdventureScene.new()
	root.add_child(scene)
	scene.set_process(false)
	tracer._root = scene
	var paint := StandardMaterial3D.new()
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	var actors: Array[ELModel] = []
	for i in 6:
		var model := _actor(scene, i)
		actors.append(model)
		model.parts.part.material_override = paint
		var wing := model.parts.part.duplicate() as MeshInstance3D
		model.add_child(wing)
		model.parts.wing = wing
	var shared: Mesh = actors[3].parts.part.mesh
	var rest: PackedVector3Array = shared.get_meta("source_arrays")[Mesh.ARRAY_VERTEX]
	var posed := PackedVector3Array([Vector3.UP, Vector3.LEFT, Vector3.FORWARD])
	shared.set_meta("morph_positions", [rest, posed])
	actors[3]._previous_morphs.wing = [1, 1]
	tracer._snapshot(0.016)
	check(tracer.snapshot_profile_counts.model_surface_calls == 1 and tracer._slots.size() == 12,
		"twelve linked map parts classify their shared paint once per snapshot")
	check(tracer.snapshot_profile_counts.model_parts_accepted == 12 and tracer.snapshot_profile_counts.model_slot_calls == 12,
		"the map profile counts accepted parts separately from shared material reads")
	var body: MeshInstance3D = actors[3].parts.part
	var wing_id: int = actors[3].parts.wing.get_instance_id()
	var body_id := body.get_instance_id()
	var positions := {}
	for op: Array in tracer._effect._ops:
		if op[0] == "define": positions[op[1]] = op[2]
	check(positions[body_id] == rest.to_byte_array() and positions[wing_id] == posed.to_byte_array(),
		"two instances of one mesh can submit distinct rest and animated poses in one snapshot")
	check(tracer._rest_bytes == null and tracer._slots[body_id].wind_pose.is_read_only()
		and tracer._slots[body_id].wind_parameters == ELPathTracing.NO_WIND,
		"rigid parts use immutable wind defaults and release the temporary rest cache after submission")
	check((tracer._slots[body_id].flags & ELPathTracing.SURFACE_THIN) == 0 and
		(tracer._slots[wing_id].flags & ELPathTracing.SURFACE_THIN) != 0,
		"shared paint preserves thin wing shadows without marking the body thin")
	var previous := tracer._effect._instances
	var old_transform := body.global_transform
	body.position.y += 1
	actors[2].parts.wing.material_override = StandardMaterial3D.new()
	actors[5].parts.wing.hide() # The first part already passed reuse validation.
	paint.albedo_color = Color.RED
	for actor in actors: actor.sample_count += 1
	tracer._snapshot(0.016)
	var current := tracer._effect._instances
	check((tracer._slots[actors[0].parts.wing.get_instance_id()].flags & ELPathTracing.SURFACE_THIN) != 0
		and (tracer._slots[actors[2].parts.wing.get_instance_id()].flags & ELPathTracing.SURFACE_THIN) == 0,
		"matching part names on different figures keep cutout and opaque shadows separate")
	check(previous.any(func(row: Array) -> bool: return row[0] == body_id and row[1] == old_transform)
		and current.any(func(row: Array) -> bool: return row[0] == body_id and row[1] == body.global_transform),
		"pose reuse updates placements without changing the prior snapshot")
	var last_id: int = actors[5].parts.part.get_instance_id()
	check(current.filter(func(row: Array) -> bool: return row[0] == last_id).size() == 1,
		"a stale second part discards partial placements before a full read")
	check(tracer._slots[last_id].look.tint == Color.RED, "a fresh read observes edits to the same material resource")
	tracer._effect = null
	tracer.free()
	scene.free()

func _painted_parts() -> void:
	var tracer := Probe.new()
	tracer._profile_snapshot = true
	tracer._effect = ELPathTracing.Effect.new()
	tracer._texture_revision = ELIconUpscale.texture_revision
	var scene := ELAdventureScene.new()
	root.add_child(scene)
	scene.set_process(false)
	tracer._root = scene
	var actor := _actor(scene, 0)
	var body: MeshInstance3D = actor.parts.part
	var source := body.material_override as StandardMaterial3D
	source.set_meta(ELFigure.AUTHORED_FULLBRIGHT, true)
	source.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	var baked := ELAdventureBakedLight.new()
	body.material_override = baked.material_for(source)
	for key in ["wing", "plain"]:
		var part := body.duplicate() as MeshInstance3D
		actor.add_child(part)
		actor.parts[key] = part
	actor.parts.plain.material_override = source
	tracer._snapshot(0.016)
	check(tracer.snapshot_profile_counts.get("model_pose_reuse", -1) == 0,
		"a full read contributes a zero to the pose reuse profile")
	check(tracer.snapshot_profile_counts.model_surface_calls == 2 and tracer._slots.size() == 3,
		"two painted parts share a classification distinct from their unwrapped base")
	var paint := ELPathTracing.SURFACE_UNLIT_SHADOWED
	var thin := ELPathTracing.SURFACE_THIN
	var flags := []
	for part: MeshInstance3D in actor.parts.values():
		flags.append(tracer._slots[part.get_instance_id()].flags & (paint | thin))
	check(flags == [paint, paint | thin, 0], "painted and thin flags remain local to each part")
	source.albedo_color = Color.RED
	tracer._snapshot(0.016)
	var fresh := true
	for slot: Dictionary in tracer._slots.values(): fresh = fresh and slot.look.tint == Color.RED
	check(fresh and tracer.snapshot_profile_counts.model_surface_calls == 2,
		"an in-place change to the shared base reaches every part on the next full read")
	tracer._effect = null
	tracer.free()
	scene.free()

func _arena_parts() -> void:
	var tracer := Probe.new()
	tracer._profile_snapshot = true
	tracer._effect = ELPathTracing.Effect.new()
	tracer._texture_revision = ELIconUpscale.texture_revision
	var arena := ELArena.new()
	root.add_child(arena)
	arena.set_process(false)
	tracer._root = arena
	tracer._arena = arena
	var effects := ELCombatEffects.new()
	arena.add_child(effects)
	effects.set_process(false)
	var paint := StandardMaterial3D.new()
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	var actors := [_actor(arena, 0), _actor(arena, 1), _actor(effects, 2)]
	arena._near_side[actors[1]] = true
	effects.objects.append({"node": actors[2], "magic_materials": [paint]})
	for actor: ELModel in actors:
		actor.parts.part.material_override = paint
		var wing := actor.parts.part.duplicate() as MeshInstance3D
		actor.add_child(wing)
		actor.parts.wing = wing
	tracer._snapshot(0.016)
	check(tracer.snapshot_profile_counts.model_surface_calls == 2 and tracer._slots.size() == 4,
		"Arena actors share a material read while effects independently reject the same ordinary paint")
	var sun := ELPathTracing.SURFACE_NO_SUN_SHADOW
	var thin := ELPathTracing.SURFACE_THIN
	var flags := []
	for actor: ELModel in actors.slice(0, 2):
		for part: MeshInstance3D in actor.parts.values():
			flags.append(tracer._slots[part.get_instance_id()].flags & (sun | thin))
	check(flags == [0, thin, sun, sun | thin], "Arena paint preserves each combination of thin and near-side shadows")
	paint.set_meta(ELFigure.AUTHORED_FULLBRIGHT, true)
	paint.albedo_color = Color.RED
	arena._near_side.clear()
	tracer._snapshot(0.016)
	var correct: bool = tracer._slots.size() == 6 and tracer.snapshot_profile_counts.model_surface_calls == 2
	for actor: ELModel in actors:
		for part: MeshInstance3D in actor.parts.values():
			if not tracer._slots.has(part.get_instance_id()):
				correct = false
				continue
			var slot: Dictionary = tracer._slots[part.get_instance_id()]
			correct = correct and slot.look.tint == Color.RED and (slot.flags & sun) == 0
			correct = correct and ((slot.flags & ELPathTracing.SURFACE_SOFT_EMITTER) != 0) == (actor == actors[2])
	check(correct, "Reclassifying a shared material in place refreshes effect eligibility, tint and shadow flags")
	var wing: MeshInstance3D = actors[0].parts.wing
	var wing_id := wing.get_instance_id()
	var previous := tracer._effect._instances
	wing.position.y += 1.0
	tracer._effect._ops.clear()
	tracer._snapshot(0.016)
	var moved := tracer._effect._instances
	var order := previous.map(func(row: Array) -> int: return row[0])
	var index := order.find(wing_id)
	check(index >= 0 and moved.size() == 6 and order == moved.map(func(row: Array) -> int: return row[0])
		and previous[index][1] != moved[index][1] and moved[index][1] == wing.global_transform and tracer._effect._ops.is_empty(),
		"Rigid actor movement preserves combat effect order and previous placements without uploading unchanged meshes")
	wing.mesh = _mesh()
	var rest: PackedVector3Array = wing.mesh.get_meta("source_arrays")[Mesh.ARRAY_VERTEX]
	var posed := PackedVector3Array([Vector3.UP, Vector3.LEFT, Vector3.FORWARD])
	wing.mesh.set_meta("morph_positions", [rest, posed])
	actors[0]._previous_morphs.wing = [1, 1]
	tracer._snapshot(0.016)
	check(tracer._slots[wing_id].mesh == wing.mesh and tracer._slots[wing_id].pose.x == 1,
		"A linked actor accepts replacement geometry and its current morph")
	tracer._effect._ops.clear()
	actors[0]._previous_morphs.clear()
	actors[1].parts.wing.hide()
	tracer._snapshot(0.016)
	check(tracer._effect._ops.has(["pose", wing_id, rest.to_byte_array()]) and tracer._effect._instances.size() == 5
		and not tracer._slots.has(actors[1].parts.wing.get_instance_id()),
		"Leaving a morph uploads the rest pose while hidden arena parts retire")
	actors[1].parts.wing.show()
	paint.remove_meta(ELFigure.AUTHORED_FULLBRIGHT)
	tracer._snapshot(0.016)
	check(tracer._slots.size() == 4 and not tracer._slots.has(actors[2].parts.part.get_instance_id()),
		"Removing the fullbright flag retires only the now-ineligible effect parts")
	tracer._effect = null
	tracer.free()
	arena.free()

func _anchor_reuse() -> void:
	var tracer := Probe.new()
	tracer._profile_snapshot = true
	tracer._effect = ELPathTracing.Effect.new()
	tracer._texture_revision = ELIconUpscale.texture_revision
	var scene := ELAdventureScene.new()
	root.add_child(scene)
	scene.set_process(false)
	tracer._root = scene
	var actors: Array[ELModel] = []
	for i in 8:
		var model := _actor(scene, i)
		actors.append(model)
		var anchor := MeshInstance3D.new()
		model.add_child(anchor)
		model.parts.cast = anchor
		if i == 0:
			var hidden := model.parts.part.duplicate() as MeshInstance3D
			model.add_child(hidden)
			hidden.hide()
			model.parts.hidden = hidden
		var extra := model.parts.part.duplicate() as MeshInstance3D
		model.add_child(extra)
		model.parts.extra = extra
	tracer._snapshot(0.016)
	var first := actors[0]
	var held: Array = tracer._held_models[first.get_instance_id()]
	check(tracer._still_held(first, held, true),
		"the initial held read includes meshless and hidden parts in model order")
	first.parts.hidden.show()
	check(not tracer._still_held(first, held, true), "held validation observes newly shown equipment after an anchor")
	first.parts.hidden.hide()
	first.parts.extra.material_override = StandardMaterial3D.new()
	check(not tracer._still_held(first, held, true), "held validation observes material swaps after skipped parts")
	for model in actors:
		model.sample_count += 1
		model.parts.extra.position.z += 1
	# Snapshot two can reuse figures 3, 5 and 7. Only 3 stays eligible.
	var appeared: MeshInstance3D = actors[5].parts.cast
	appeared.mesh = _mesh()
	appeared.material_override = StandardMaterial3D.new()
	var removed: MeshInstance3D = actors[7].parts.cast
	removed.free()
	tracer._snapshot(0.016)
	check(tracer.snapshot_profile_counts.get("model_pose_reuse", 0) == 1,
		"a meshless effect anchor allows pose reuse while changed and freed anchors force fresh reads")
	var extra: MeshInstance3D = actors[3].parts.extra
	check(tracer._effect._instances.any(func(row: Array) -> bool: return row[0] == extra.get_instance_id() and row[1] == extra.global_transform),
		"animated parts after an anchor retain the right transforms")
	check(tracer._slots.size() == 17 and tracer._slots.has(appeared.get_instance_id()),
		"an anchor gaining a visible mesh is traced on its first eligible frame")
	tracer._effect = null
	tracer.free()
	scene.free()

func _bench_load() -> void:
	var tracer := Probe.new()
	tracer._effect = ELPathTracing.Effect.new()
	tracer._texture_revision = ELIconUpscale.texture_revision
	var scene := ELAdventureScene.new()
	root.add_child(scene)
	scene.set_process(false)
	tracer._root = scene
	var meshes: Array[Mesh] = []
	for i in 8:
		var mesh := SphereMesh.new()
		mesh.radial_segments = 24
		mesh.rings = 20
		mesh.radius = 0.1 + i * 0.01
		mesh.set_meta("source_arrays", mesh.get_mesh_arrays())
		meshes.append(mesh)
	for i in 128:
		var actor := _actor(scene, i % 16)
		actor.parts.part.mesh = meshes[0]
		for j in range(1, meshes.size()):
			var part := actor.parts.part.duplicate() as MeshInstance3D
			part.mesh = meshes[j]
			actor.add_child(part)
			actor.parts["piece%d" % j] = part
	var samples := []
	var memory := []
	for i in 35:
		tracer._reset()
		tracer._scan = 0.0
		tracer._effect._ops.clear()
		var before := OS.get_static_memory_usage()
		var start := Time.get_ticks_usec()
		tracer._snapshot(0.016)
		if i >= 4:
			samples.append(Time.get_ticks_usec() - start)
			memory.append(OS.get_static_memory_usage() - before)
	samples.sort()
	memory.sort()
	print("Map load: 128 figures x 8 shared meshes, median %d us, %d bytes" % [samples[15], memory[15]])
	var defines := 0
	var valid := true
	for op: Array in tracer._effect._ops:
		if op[0] != "define": continue
		defines += 1
		var mesh: Mesh = tracer._slots[op[1]].mesh
		valid = valid and op[2] == mesh.get_meta("source_arrays")[Mesh.ARRAY_VERTEX].to_byte_array()
	check(valid and defines == 1024, "every map figure keeps the correct rest geometry across shared part meshes")
	tracer._effect = null
	tracer.free()
	scene.free()

func _bench_models() -> void:
	var tracer := Probe.new()
	tracer._effect = ELPathTracing.Effect.new()
	tracer._texture_revision = ELIconUpscale.texture_revision
	var scene := ELAdventureScene.new()
	root.add_child(scene)
	scene.set_process(false)
	tracer._root = scene
	var actors: Array[ELModel] = []
	for i in 128:
		var model := _actor(scene, i % 16)
		actors.append(model)
		for key in ["wing", "cloth", "polySurface1", "head", "blade", "body", "shield"]:
			var part := model.parts.part.duplicate() as MeshInstance3D
			model.add_child(part)
			model.parts[key] = part
	for mode in ["held", "animated", "animated with anchors", "animated with anchors and cutouts"]:
		if mode == "animated with anchors":
			for actor in actors:
				for key in ["cast", "dust", "numbers"]:
					var anchor := MeshInstance3D.new()
					actor.add_child(anchor)
					actor.parts[key] = anchor
		if mode == "animated with anchors and cutouts":
			for actor in actors:
				actor.parts.part.material_override.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		var samples := PackedInt64Array()
		for frame in 110:
			if mode != "held":
				for actor in actors:
					actor.sample_count += 1
					actor.parts.part.position.x = frame * 0.001
			var start := Time.get_ticks_usec()
			tracer._snapshot(1.0 / 60.0)
			if frame >= 10: samples.append(Time.get_ticks_usec() - start)
			tracer._effect._ops.clear()
		samples.sort()
		print("128 map models x 8 parts, %s, median %d us, p95 %d us" % [mode, samples[50], samples[94]])
		check(tracer._slots.size() == 1024, "all benchmark parts stay resident")
	tracer._effect = null
	tracer.free()
	scene.free()

func _bench_arena_models() -> void:
	var tracer := Probe.new()
	tracer._effect = ELPathTracing.Effect.new()
	tracer._texture_revision = ELIconUpscale.texture_revision
	var arena := ELArena.new()
	root.add_child(arena)
	arena.set_process(false)
	tracer._root = arena
	tracer._arena = arena
	var actors: Array[ELModel] = []
	for i in 128:
		var actor := _actor(arena, i % 16)
		actors.append(actor)
		for key in ["wing", "cloth", "polySurface1", "head", "blade", "body", "shield"]:
			var part := actor.parts.part.duplicate() as MeshInstance3D
			actor.add_child(part)
			actor.parts[key] = part
	for mode in ["linked", "linked cutouts", "linked cutouts near side", "unique", "changing paint", "mixed visibility"]:
		for actor in actors:
			if mode == "linked cutouts": actor.parts.part.material_override.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			if mode == "linked cutouts near side": arena._near_side[actor] = true
			if mode == "unique":
				arena._near_side.clear()
				for part: MeshInstance3D in actor.parts.values(): part.material_override = StandardMaterial3D.new()
		var times := PackedInt64Array()
		for frame in 110:
			for actor in actors:
				actor.parts.part.position.x = frame * 0.001
				if mode == "changing paint":
					for part: MeshInstance3D in actor.parts.values():
						part.material_override.albedo_color = Color.RED if frame % 2 else Color.BLUE
				elif mode == "mixed visibility":
					actor.parts.wing.visible = frame % 2 == 0
					actor.parts.cloth.visible = not actor.parts.wing.visible
			var start := Time.get_ticks_usec()
			tracer._snapshot(1.0 / 60.0)
			if frame >= 10: times.append(Time.get_ticks_usec() - start)
			tracer._effect._ops.clear()
		times.sort()
		print("128 arena models x 8 parts, %s, median %d us, p95 %d us" % [mode, times[50], times[94]])
		check(tracer._slots.size() == (896 if mode == "mixed visibility" else 1024), "all visible arena benchmark parts stay resident")
	tracer._effect = null
	tracer.free()
	arena.free()

func _part_changes() -> void:
	var tracer := Probe.new()
	tracer._effect = ELPathTracing.Effect.new()
	tracer._texture_revision = ELIconUpscale.texture_revision
	var scene := ELAdventureScene.new()
	root.add_child(scene)
	scene.set_process(false)
	tracer._root = scene
	# Snapshot two validates held parts at indices 2 and 6. Animated
	# figures at 3, 5 and 7 would normally reuse the previous pose.
	var actors: Array[ELModel] = []
	for i in 12: actors.append(_actor(scene, i))
	var shown: MeshInstance3D = actors[9].parts.part
	shown.hide()
	tracer._snapshot(0.016)
	tracer._effect._ops.clear()
	var removed_model_id: int = actors[0].parts.part.get_instance_id()
	actors[0].free()
	var retiring: MeshInstance3D = actors[1].parts.part
	var retired_id := retiring.get_instance_id()
	retiring.free() # The model's dictionary can lag behind node retirement.
	var detached: MeshInstance3D = actors[2].parts.part
	var replaced := detached.duplicate() as MeshInstance3D
	actors[2].remove_child(detached)
	actors[2].add_child(replaced)
	actors[2].parts.part = replaced
	var hidden: MeshInstance3D = actors[3].parts.part
	hidden.hide()
	actors[3].sample_count += 1
	var removed: MeshInstance3D = actors[5].parts.part
	var old_id := removed.get_instance_id()
	var replacement := removed.duplicate() as MeshInstance3D
	removed.free()
	actors[5].add_child(replacement)
	actors[5].parts.part = replacement
	actors[5].sample_count += 1
	var moved: MeshInstance3D = actors[6].parts.part
	moved.position.y += 2.0
	var swapped: MeshInstance3D = actors[7].parts.part
	swapped.mesh = _mesh()
	actors[7].sample_count += 1
	shown.show()
	actors[9].sample_count += 1
	var added := actors[11].parts.part.duplicate() as MeshInstance3D
	actors[11].add_child(added)
	actors[11].parts.extra = added
	actors[11].sample_count += 1
	tracer._snapshot(0.016)
	var ops := tracer._effect._ops
	check(ops.has(["free", removed_model_id]), "retiring a whole model between scans frees its geometry")
	check(ops.has(["free", retired_id]), "a full read retires a freed part still listed in the model")
	check(ops.has(["free", detached.get_instance_id()]) and tracer._slots.has(replaced.get_instance_id()),
		"held validation notices a part replaced by a distinct node with the same mesh and material")
	check(ops.has(["free", hidden.get_instance_id()]), "animated pose reuse excludes a newly hidden part")
	check(ops.has(["free", old_id]) and tracer._slots.has(replacement.get_instance_id()),
		"replacing a freed animated part retires the old slot without interrupting the snapshot")
	check(tracer._effect._instances.any(func(row: Array) -> bool: return row[0] == moved.get_instance_id() and row[1] == moved.global_transform),
		"held validation refreshes a local part transform changed outside the animation clock")
	check(tracer._slots[swapped.get_instance_id()].mesh == swapped.mesh, "animated pose reuse detects a changed mesh on the same node")
	check(tracer._slots.has(shown.get_instance_id()), "animated pose reuse discovers a newly visible part")
	check(tracer._slots.has(added.get_instance_id()), "animated pose reuse discovers a newly added part")
	detached.free()
	tracer._effect = null
	tracer.free()
	scene.free()

func _morph_updates() -> void:
	var tracer := Probe.new()
	var mesh := _mesh()
	var start: PackedVector3Array = mesh.get_meta("source_arrays")[Mesh.ARRAY_VERTEX]
	var end := PackedVector3Array([Vector3.UP, Vector3.LEFT, Vector3.FORWARD])
	mesh.set_meta("morph_positions", [start, end])
	var look := {"texture": null}
	var ops := []
	tracer._update_slot(ops, 1, mesh, 0, look)
	ops.clear()
	tracer._update_slot(ops, 1, mesh, 1, look)
	tracer._update_slot(ops, 1, mesh, 0, look, 1, 0.25)
	tracer._update_slot(ops, 1, mesh, 0, look, 1, 0.25)
	var blended := start.duplicate()
	for i in blended.size(): blended[i] = start[i].lerp(end[i], 0.25)
	check(ops == [["pose", 1, end.to_byte_array()], ["pose", 1, blended.to_byte_array()]],
		"animated slots send only changed poses, with exact source and interpolated positions")
	ops.clear()
	tracer._update_slot(ops, 1, mesh, -1, look)
	check(ops == [["pose", 1, start.to_byte_array()]], "stopping a morph restores the base mesh")
	if OS.get_cmdline_user_args().has("--bench-morph"):
		for id in 512: tracer._update_slot(ops, id, mesh, 0, look)
		for blend in [false, true]:
			var samples := []
			for frame in 55:
				ops.clear()
				var started := Time.get_ticks_usec()
				for id in 512:
					if blend: tracer._update_slot(ops, id, mesh, 0, look, 1, 0.2 + 0.5 * (frame % 2))
					else: tracer._update_slot(ops, id, mesh, frame % 2, look)
				if frame >= 4: samples.append(Time.get_ticks_usec() - started)
			samples.sort()
			print("512 animated slots, blend=%s, median %d us" % [blend, samples[25]])
	tracer.free()

func _shared_morphs() -> void:
	var tracer := Probe.new()
	tracer._effect = ELPathTracing.Effect.new()
	tracer._texture_revision = ELIconUpscale.texture_revision
	var scene := ELAdventureScene.new()
	root.add_child(scene)
	scene.set_process(false)
	tracer._root = scene
	var sphere := SphereMesh.new()
	sphere.radial_segments = 24
	sphere.rings = 20
	var arrays := sphere.get_mesh_arrays()
	arrays[Mesh.ARRAY_TANGENT] = null
	var mesh := ArrayMesh.new()
	var shapes: Array[Array] = []
	var start: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var end := start.duplicate()
	for i in end.size(): end[i].y += 0.125
	for vertices: PackedVector3Array in [start, end]:
		mesh.add_blend_shape("frame_%d" % shapes.size())
		var shape := []
		shape.resize(Mesh.ARRAY_MAX)
		shape[Mesh.ARRAY_VERTEX] = vertices
		shape[Mesh.ARRAY_NORMAL] = arrays[Mesh.ARRAY_NORMAL]
		shapes.append(shape)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, shapes)
	mesh.set_meta("source_arrays", arrays)
	mesh.set_meta("morph_positions", [start, end])
	var actors: Array[ELModel] = []
	var bench := OS.get_cmdline_user_args().has("--bench-morph")
	for i in (128 if bench else 6):
		var actor := _actor(scene, 0)
		actor.parts.part.mesh = mesh
		actor._previous_morphs.part = [0, 1]
		actor.parts.part.set_blend_shape_value(1, 0.25 if i % 3 != 2 else 0.75)
		actors.append(actor)
	actors[3]._previous_morphs.part = [1, 0]
	actors[3].parts.part.set_blend_shape_value(0, 0.25)
	actors[4].parts.part.set_blend_shape_value(1, 0.25001)
	tracer._profile_snapshot = true
	tracer._snapshot(0.016)
	tracer._profile_snapshot = false
	var expected := [ELPathTracing.blend_positions(start, end, 0.25), ELPathTracing.blend_positions(start, end, 0.75)]
	var positions := []
	for op: Array in tracer._effect._ops:
		if op[0] == "define": positions.append(op[2])
	var exact := positions.size() == actors.size()
	for i in positions.size():
		if i not in [3, 4]: exact = exact and positions[i] == expected[int(i % 3 == 2)]
	check(exact, "shared morph meshes retain each figure's precise blend weight")
	var near_weight: float = actors[4].parts.part.get_blend_shape_value(1)
	check(positions[3] == ELPathTracing.blend_positions(end, start, 0.25) and positions[3] != positions[0]
		and positions[4] == ELPathTracing.blend_positions(start, end, near_weight) and positions[4] != positions[0],
		"equal weights on reversed frames and nearby weights on the same pair remain distinct")
	check(tracer.snapshot_profile_counts.model_morph_requests == actors.size()
		and tracer.snapshot_profile_counts.morph_vertices < actors.size() * start.size() and tracer._morph_bytes.is_empty(),
		"shared poses blend fewer vertices while preserving all uploads and releasing the snapshot cache")
	if ELPathTracing.NATIVE:
		tracer._rest_bytes = {}
		var unblended := tracer._pose_bytes(mesh, 0, 1, 0.0)
		var matches := unblended == start.to_byte_array()
		for i in 32:
			var weight := (i + 1) / 33.0
			var packed := tracer._pose_bytes(mesh, 0, 1, weight)
			matches = matches and packed == ELPathTracing.blend_positions(start, end, weight)
			matches = matches and tracer._pose_bytes(mesh, 1, 0, weight) == ELPathTracing.blend_positions(end, start, weight)
		check(matches and tracer._pose_bytes(mesh, 0, 1, 0.0) == unblended,
			"native pairs retain exact per-figure results through zero weights and interleaved reverse blends")
		tracer._morph_bytes.clear()
		tracer._rest_bytes = null
	if bench:
		actors[3]._previous_morphs.part = [0, 1]
		actors[3].parts.part.set_blend_shape_value(0, 0.0)
		var native := ELPathTracing.NATIVE
		if native:
			_bench_native_pairs(tracer, mesh, start, end)
		for mode in ([0, 1, 2, 3] if native else [2, 3]):
			ELPathTracing.NATIVE = mode < 2
			var unique: bool = mode % 2 == 1
			var samples := []
			var memory := []
			for frame in 35:
				for i in actors.size():
					var weight := (1 + frame % 8) * 0.0625 + (i * 0.001 if unique else 0.0)
					actors[i].sample_count += 1
					actors[i].parts.part.set_blend_shape_value(1, weight)
				tracer._effect._ops.clear()
				var begin := Time.get_ticks_usec()
				tracer._snapshot(0.016)
				if frame >= 4:
					samples.append(Time.get_ticks_usec() - begin)
					var queued := OS.get_static_memory_usage()
					tracer._effect._ops.clear()
					memory.append(queued - OS.get_static_memory_usage())
			samples.sort()
			memory.sort()
			print("128 morph figures, unique=%s, native=%s, median %d us, %d bytes in queue" % [unique, ELPathTracing.NATIVE, samples[15], memory[15]])
		ELPathTracing.NATIVE = native
	tracer._effect = null
	tracer.free()
	scene.free()

func _bench_native_pairs(tracer: Probe, mesh: ArrayMesh, start: PackedVector3Array, end: PackedVector3Array) -> void:
	var original: Array = mesh.get_meta("morph_positions")
	for copies in [1, 4]:
		var a := PackedVector3Array()
		var b := PackedVector3Array()
		for i in copies:
			a.append_array(start)
			b.append_array(end)
		mesh.set_meta("morph_positions", [a, b])
		var samples := []
		for frame in 65:
			tracer._rest_bytes = {}
			var begin := Time.get_ticks_usec()
			for i in 128:
				tracer._pose_bytes(mesh, 0, 1, (i + 1) / 129.0)
			tracer._morph_bytes.clear()
			tracer._rest_bytes = null
			if frame >= 14: samples.append(Time.get_ticks_usec() - begin)
		samples.sort()
		print("128 native weights x %d vertices, median %d us" % [a.size(), samples[25]])
	mesh.set_meta("morph_positions", original)

func _capacity_recovery() -> void:
	var effect := _small()
	QueueEffect.resident(effect, 1, 60)
	QueueEffect.resident(effect, 2, 30)
	effect._apply_ops([_define(3, 40)])
	check(effect._skipped.get(3, false) and effect._capacity_skips.get(3) == Vector2i(40, 3), "real rejected definition retains only scalar capacity requirements")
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
	var corners := _small(null, 100, 12)
	QueueEffect.resident(corners, 1, 5, 9)
	corners._apply_ops([_define(2, 5, 6)])
	check(corners._capacity_skips.get(2) == Vector2i(5, 6) and corners._vertex_ranges.used == 5, "corner-range rejection rolls back temporary vertex allocation")
	corners._apply_ops([["free", 1]])
	check(corners._rebuilds == 1 and corners.take_overflow(), "corner capacity is part of recovery eligibility")
	corners._clear_scene()
	var slots := _small()
	for i in slots.object_capacity: QueueEffect.resident(slots, i, 0, 0)
	var rejected := slots.object_capacity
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
	var effect := QueueEffect.new(Look.setup(1, 1, 1))
	effect._warned = true
	var fits := effect._vertex_ranges.fits_packed(OBSERVED_VERTICES) and effect._corner_ranges.fits_packed(OBSERVED_CORNERS)
	check(fits, "full configured ranges admit the measured mmission05 route demand")
	if not fits: return
	QueueEffect.resident(effect, 1, OBSERVED_VERTICES, OBSERVED_CORNERS)
	var remainder := Look.VERTICES - OBSERVED_VERTICES
	QueueEffect.resident(effect, 2, remainder, 0)
	check(effect._vertex_ranges.used == Look.VERTICES and effect._vertex_ranges.largest_free() == 0,
		"measured demand plus headroom fills the exact configured vertex boundary")
	effect._apply_ops([_define(3, 1)])
	check(effect._capacity_skips.get(3) == Vector2i(1, 3) and effect._slots.size() == 2,
		"one vertex beyond the full budget is rejected without disturbing resident geometry")
	for i in ELPathTracing.Effect.REBUILD_INTERVAL * 3: effect._apply_ops([])
	check(effect._rebuilds == 0 and not effect.take_overflow(),
		"unchanged full production-sized ranges do not rebuild repeatedly")
	effect._apply_ops([["free", 2]])
	check(effect._rebuilds == 1 and effect.take_overflow(),
		"a genuine release from the full-size vertex range permits one recovery request")
	effect._apply_ops([_define(3, remainder)])
	check(effect._slots.has(3) and effect._capacity_skips.is_empty() and effect._vertex_ranges.used == Look.VERTICES,
		"released tail capacity is reused exactly without increasing other budgets")
	effect._clear_scene()
	check(effect._vertex_ranges.used == 0 and effect._vertex_ranges.high == 0 and effect._corner_ranges.used == 0 and effect._capacity_skips.is_empty(),
		"full-size allocation and retry state are cleared on scene teardown")
