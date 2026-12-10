extends SceneTree
## Headless regression for actual ELPathTracing _process -> snapshot -> submit.
## Only Window drawability and dummy-renderer MultiMesh reads are injected.
## --out=<report.json> optionally selects the evidence file; no GPU is created.
var checks := []
var bounds := []

class CpuEffect extends ELPathTracing.Effect:
	func prepare_soon() -> void: pass
	func pump() -> void: pass
	func _apply_ops(_ops_given: Array) -> void: pass   # (a reset at once, while disabled)

class SnapshotProbe extends ELPathTracing:
	var drawable := true
	var snapshots := 0
	var collections := 0
	var wind_reads := 0
	var wind_rows := [[0, Transform3D.IDENTITY, 1, 255], [1, Transform3D(Basis.IDENTITY, Vector3(3, 0, 0)), 1, 255]]
	func _target_window_can_draw() -> bool: return drawable
	func native_drawable() -> bool: return super._target_window_can_draw()
	func _traced_antialiasing() -> Viewport.ScreenSpaceAA: return Viewport.SCREEN_SPACE_AA_DISABLED
	func _snapshot(delta: float) -> void:
		snapshots += 1
		super._snapshot(delta)
	func _trace_region() -> Rect2: return Rect2()
	func _collect(node: Node) -> void:
		if node == _root: collections += 1
		super._collect(node)
	func _read_wind_batch(_node: MultiMeshInstance3D, _material: ShaderMaterial, ids: Array, _count: int) -> Dictionary:
		wind_reads += 1
		var rows := []
		var roots := PackedVector2Array()
		for row: Array in wind_rows:
			rows.append([ids[int(row[0])], row[1], row[2], row[3]])
			var at: Vector3 = row[1].origin
			roots.append(Vector2(at.x, at.z))
		return {"rows": rows, "roots": roots}

func _initialize() -> void: _run.call_deferred()
func check(ok: bool, message: String) -> void:
	checks.append({"ok": ok, "message": message})
	print(("PASS: " if ok else "FAIL: ") + message)

func _mesh(offset := 0.0) -> ArrayMesh:
	var first := PackedVector3Array([Vector3(-1, 0, 0), Vector3(1, 0, 0), Vector3(0, 3 + offset, 0)])
	var second := PackedVector3Array([Vector3(-1, 0, 0), Vector3(1, 0, 0), Vector3(1, 4 + offset, 0)])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = first
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.UP])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.set_meta("source_arrays", arrays)
	mesh.set_meta("morph_positions", [first, second])
	return mesh

func _texture(color: Color) -> ImageTexture:
	var image := Image.create_empty(8, 8, false, Image.FORMAT_RGBA8)
	image.fill(color)
	return ImageTexture.create_from_image(image)

func _material(texture: Texture2D) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_texture = texture
	return material

func _model(world: Node3D, mesh: Mesh, material: Material) -> ELModel:
	var model := ELModel.new()
	var part := MeshInstance3D.new()
	part.name = "body"
	part.mesh = mesh
	part.material_override = material
	model.add_child(part)
	model.parts["body"] = part
	model._previous_morphs["body"] = [0, 0]
	world.add_child(model)
	model.set_process(false)
	return model

func _last(ops: Array, kind: String, id: int) -> Array:
	for i in range(ops.size() - 1, -1, -1):
		if ops[i][0] == kind and int(ops[i][1]) == id: return ops[i]
	return []

func _payload_bytes(ops: Array) -> int:
	var count := 0
	for op: Array in ops:
		for value: Variant in op:
			if value is PackedByteArray: count += value.size()
	return count

func _entries(effect: CpuEffect) -> Array:
	var result: Array = effect._instances.duplicate()
	result.append_array(effect._frame.get("statics", []))
	for group: Array in effect._frame.get("groups", []): result.append_array(group[2])
	return result

func _drop(probe: SnapshotProbe) -> void:
	probe.enabled = false
	probe._active = false
	probe._committed = false
	probe._effect._ops = []
	probe._effect._instances = []
	probe._effect._frame = {}
	probe._effect = null
	probe.free()

func _run() -> void:
	if DisplayServer.get_name() != "headless" or RenderingServer.get_rendering_device() != null:
		printerr("This CPU regression requires --headless")
		quit(1)
		return
	var output := ProjectSettings.globalize_path("res://../build/path-tracing-hidden-window-check.json")
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="): output = arg.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(output.get_base_dir())
	var world := ELAdventureScene.new()
	root.add_child(world)
	world.process_mode = Node.PROCESS_MODE_DISABLED
	var camera := Camera3D.new()
	world.add_child(camera)
	camera.make_current()
	var sun := DirectionalLight3D.new()
	world.add_child(sun)
	world.sun = sun
	var env := Environment.new()
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.2
	var texture := _texture(Color(0.7, 0.5, 0.3))
	var mesh := _mesh()
	var actor := _model(world, mesh, _material(texture))
	var held := _model(world, mesh, _material(texture))
	var departing := _model(world, mesh, _material(texture))
	var reveal := _model(world, mesh, _material(texture))
	reveal.hide()
	var terrain := ELAdventureTerrain.new()
	world.add_child(terrain)
	var chunk := MeshInstance3D.new()
	chunk.mesh = mesh
	chunk.material_override = _material(texture)
	terrain.add_child(chunk)
	var wind := ELTreeWind.new()
	var wind_material := wind.material_for(_material(texture), Vector3.ZERO) as ShaderMaterial
	var batch := MultiMeshInstance3D.new()
	batch.multimesh = MultiMesh.new()
	batch.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	batch.multimesh.mesh = mesh
	batch.multimesh.instance_count = 2
	batch.material_override = wind_material
	batch.set_meta(ELAdventureScene.PLACEMENT_REVISION, 1)
	world.add_child(batch)
	var probe := SnapshotProbe.new()
	root.add_child(probe)
	probe.set_process(false)
	var effect := CpuEffect.new()
	effect._ready_state = ELPathTracing.Effect.READY
	effect.enabled = false
	probe._effect = effect
	probe._camera = camera
	probe._root = world
	probe._sun = sun
	probe._env = env
	probe._committed = true
	probe._active = true
	probe.enabled = true
	probe._texture_revision = ELIconUpscale.texture_revision
	probe._stats_clock = 100000.0
	check(RenderingServer.get_rendering_device() == null and DisplayServer.get_name() == "headless", "No GPU/RD is created by the CPU fixture")
	check(not probe.native_drawable(), "Real target Window.can_draw reports false on the headless Window")
	probe._process(0.01)
	probe._process(0.01)
	check(probe.snapshots == 2 and probe._held_models.has(held.get_instance_id()), "Actual snapshots warm model, material, static and wind caches")
	var before := effect._ops.duplicate(true)
	var bytes_before := _payload_bytes(effect._ops)
	var slots_before := probe._slots.size()
	var layers_before := probe._next_layer
	var collections_before := probe.collections
	var wind_reads_before := probe.wind_reads
	probe.drawable = false
	probe._verify_next = 0 # Held material object is not this round-robin validation target.
	for frame in 3000:
		probe._process(1.0 / 60.0)
		if frame + 1 in [1, 60, 600, 3000]:
			bounds.append({"hidden_process_calls": frame + 1, "snapshots": probe.snapshots,
				"pending_ops": effect._ops.size(), "pending_bytes": _payload_bytes(effect._ops),
				"producer_slots": probe._slots.size(), "producer_layers": probe._next_layer})
	check(probe.snapshots == 2 and probe._snapshot_suspended, "3000 hidden _process calls create zero additional snapshots")
	check(effect._ops == before and _payload_bytes(effect._ops) == bytes_before, "Every pre-hide pending operation/payload is retained unchanged with zero growth")
	check(probe._slots.size() == slots_before and probe._next_layer == layers_before and probe.collections == collections_before,
		"Hidden calls do not grow producer slots, layers or collection work")
	actor._previous_morphs["body"] = [1, 1]
	actor.sample_count += 1
	actor.position = Vector3(9, 0, 2)
	var held_part: MeshInstance3D = held.parts.body
	(held_part.material_override as StandardMaterial3D).albedo_color = Color(0.25, 0.5, 0.75)
	(held_part.material_override as StandardMaterial3D).albedo_texture = _texture(Color(0.1, 0.8, 0.9))
	var departed_id: int = departing.parts.body.get_instance_id()
	departing.hide()
	reveal.show()
	var added := _model(world, _mesh(2.0), _material(texture))
	chunk.mesh = _mesh(1.0)
	chunk.position = Vector3(2, 0, 1)
	probe.wind_rows = [[0, Transform3D(Basis.IDENTITY, Vector3(7, 0, 4)), 1, 77]]
	wind.step(1.8)
	env.ambient_light_energy = 0.06
	sun.light_energy = 0.08
	effect.history_reset = false
	probe.drawable = true
	probe._process(0.01)
	var resumed := effect._ops.slice(before.size())
	var actor_id: int = actor.parts.body.get_instance_id()
	var actor_pose := _last(resumed, "pose", actor_id)
	var material_op := _last(resumed, "material", held_part.get_instance_id())
	var entries := _entries(effect)
	check(probe.snapshots == 3 and probe.collections == collections_before + 1 and not probe._snapshot_suspended,
		"First drawable _process performs one fresh collection and clears suspension")
	check(effect._ops.slice(0, before.size()) == before and resumed.all(func(op: Array) -> bool: return op[0] != "reset"),
		"Restore appends normal reconciliation after retained deltas without a cold reset")
	check(not actor_pose.is_empty() and actor_pose[2] == (mesh.get_meta("morph_positions")[1] as PackedVector3Array).to_byte_array(),
		"First restored snapshot submits latest actual model morph bytes")
	check(entries.any(func(row: Array) -> bool: return row[0] == actor_id and row[1].origin == actor.global_position),
		"First restored instances use the current native model transform")
	check(not material_op.is_empty() and is_equal_approx(material_op[2].decode_float(16), Color(0.25, 0.5, 0.75).srgb_to_linear().r)
		and resumed.any(func(op: Array) -> bool: return op[0] == "layer"),
		"Held in-place color and replacement texture are validated immediately on restore")
	check(not _last(resumed, "free", departed_id).is_empty() and not _last(resumed, "define", reveal.parts.body.get_instance_id()).is_empty()
		and not _last(resumed, "define", added.parts.body.get_instance_id()).is_empty(),
		"Visibility reentry, departing geometry and newly added models reconcile in the first snapshot")
	check(not _last(resumed, "define", chunk.get_instance_id()).is_empty()
		and entries.any(func(row: Array) -> bool: return row[0] == chunk.get_instance_id() and row[1].origin == chunk.global_position),
		"Static mesh replacement and placement changes bypass old placement cache on restore")
	check(probe.wind_reads > wind_reads_before and entries.any(func(row: Array) -> bool: return row[0] == -1 and row[1].origin == Vector3(7, 0, 4) and row[3] == 77)
		and not _last(resumed, "free", -2).is_empty(), "Wind membership, hidden placement and fog color are re-read on restore")
	check(_last(resumed, "deform", -1)[2] == ELPathTracing._wind_parameters(wind_material, probe.wind_rows[0][1]),
		"Restored trees bend at the current shared phase")
	check(effect.history_reset and is_equal_approx(effect._frame.ambient.x, 0.06)
		and is_equal_approx(effect._frame.sun_color.x, 0.08), "First restored frame resets history and uses current lighting")
	var resumed_collections := probe.collections
	probe._process(0.01)
	check(probe.collections == resumed_collections, "Following drawable frame retains normal collection cadence")
	probe.drawable = false
	probe._process(0.01)
	probe.set_enabled(false)
	check(not probe._snapshot_suspended and not probe._active, "Disabling PT while hidden clears context suspension")
	probe.set_enabled(true)
	probe._process(0.01)
	check(probe._snapshot_suspended, "Re-enabling PT while still hidden produces no snapshot")
	var other := Node3D.new()
	root.add_child(other)
	var other_camera := Camera3D.new()
	other.add_child(other_camera)
	var other_model := _model(other, mesh, _material(texture))
	probe.register(other_camera, other, null, env)
	var before_switch := probe.snapshots
	other_camera.make_current()
	probe._process(0.01)
	check(probe._camera == other_camera and probe.snapshots == before_switch and probe._snapshot_suspended,
		"Changing registered camera while hidden selects context but does not submit scene snapshots")
	probe.drawable = true
	probe._process(0.01)
	check(_entries(effect).any(func(row: Array) -> bool: return row[0] == other_model.parts.body.get_instance_id())
		and not _entries(effect).any(func(row: Array) -> bool: return row[0] == actor_id),
		"First restored camera context contains its current full scene, not the parked world")
	var no_context_camera := Camera3D.new()
	other.add_child(no_context_camera)
	no_context_camera.make_current()
	var count := probe.snapshots
	probe._process(0.01)
	check(probe.snapshots == count, "Existing unregistered-camera guard remains effective")
	var result := {"schema": 1, "checks": checks, "bounds": bounds,
		"source_sha256": FileAccess.get_sha256("res://src/render/path_tracing.gd"),
		"test_sha256": FileAccess.get_sha256("res://../tools/path_tracing_hidden_window_check.gd"),
		"gpu_selector": 1, "gpu_created": false,
		"scope": "Actual process/snapshot/submit with injected drawability and dummy MultiMesh data; native minimize/resume not exercised"}
	var file := FileAccess.open(output, FileAccess.WRITE)
	check(file != null, "CPU regression report file opened")
	result.failures = checks.filter(func(row: Dictionary) -> bool: return not row.ok)
	if file != null: file.store_string(JSON.stringify(result, "\t") + "\n")
	file = null
	_drop(probe)
	world.free()
	other.free()
	print("PATH_TRACING_HIDDEN_WINDOW_CHECK_COMPLETE ", JSON.stringify({"checks": checks.size(), "failures": result.failures}))
	quit(0 if result.failures.is_empty() else 1)
