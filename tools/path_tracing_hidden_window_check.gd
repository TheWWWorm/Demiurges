extends SceneTree
## Headless regression for actual ELPathTracing _process -> snapshot -> submit.
## Injects Window drawability, dummy-renderer MultiMesh reads and particle glows.
## --out=<report.json> optionally selects the evidence file; no GPU is created.
var checks := []
var bounds := []

class CpuEffect extends ELPathTracing.Effect:
	func prepare_soon() -> void: pass
	func pump() -> void: pass
	func _apply_ops(_ops_given: Array) -> void: pass   # (a reset at once, while disabled)

class GlowProbe extends ELAdventureEffects:
	var lit := true
	var object_reads := 0
	func glow_sources(figures_only := false, objects_only := false, _frustum: Array[Plane] = [], _with_sources := false) -> Array:
		if objects_only: object_reads += 1
		if not lit: return []
		if figures_only: return [[Vector3(8, 1, 0), 0.3, Vector3.ONE, false, 1]]
		return [[Vector3(5, 1, 0), 0.5, Vector3.ONE]]

class SnapshotProbe extends ELPathTracing:
	var drawable := true
	var region := Rect2()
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
	func _trace_region() -> Rect2: return region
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
	var glows := GlowProbe.new()
	world.add_child(glows)
	probe._adventure_effects.assign([glows])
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
	check(glows.object_reads == 1 and effect._frame.lights.size() == 32, "Normal frames reuse the map glow and track the carried light")
	var before := effect._ops.duplicate(true)
	var bytes_before := _payload_bytes(effect._ops)
	var slots_before := probe._slots.size()
	var layers_before := probe._next_layer
	var collections_before := probe.collections
	var wind_reads_before := probe.wind_reads
	probe.drawable = false
	glows.lit = false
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
	check(glows.object_reads == 2 and effect._frame.lights.is_empty(), "Extinguished map and carried lights leave no stale glow in the first restored frame")
	var resumed_collections := probe.collections
	probe._process(0.01)
	check(probe.collections == resumed_collections, "Following drawable frame retains normal collection cadence")
	check(glows.object_reads == 2, "Following drawable frame resumes normal map glow caching")
	# A region change rechecks the previous scan's wind nodes, which can
	# still exist after the streamer has unloaded their geometry.
	var forest := batch.multimesh
	var queued_groups: Array = effect._frame.groups
	var queued_ops := effect._ops.size()
	batch.multimesh = null
	probe.region = Rect2(-20, -20, 40, 40)
	probe._process(0.01)
	check(not probe._slots.has(-1) and probe._wind_cycle.is_empty() and not probe._wind_placements.has(batch.get_instance_id())
		and effect._ops.slice(queued_ops).has(["free", -1]),
		"A camera cut retires unloaded wind geometry, placements and sway work before the next scan")
	check(queued_groups.any(func(group: Array) -> bool: return group[0] == batch.get_instance_id() and group[2].size() == 1),
		"Retiring the trees leaves the previously submitted wind group intact")
	batch.multimesh = forest
	forest.mesh = null
	probe.region = Rect2(-40, -40, 80, 80)
	probe._process(0.01)
	check(not probe._slots.has(-1) and probe._wind_cycle.is_empty() and not probe._wind_placements.has(batch.get_instance_id()),
		"A wind batch with no mesh stays out of the sway cycle")
	forest.mesh = mesh
	probe.region = Rect2()
	probe.wind_rows = [[0, Transform3D(Basis.IDENTITY, Vector3(5, 0, 7)), 1, 96]]
	probe._process(0.01)
	check(probe.collections == resumed_collections and probe._slots.has(-1)
		and _entries(effect).any(func(row: Array) -> bool: return row[0] == -1 and row[1].origin == Vector3(5, 0, 7) and row[3] == 96),
		"Reattached trees refresh placements and fog even when their revision did not change")
	probe.drawable = false
	probe._process(0.01)
	probe.set_enabled(false)
	check(not probe._snapshot_suspended and not probe._active, "Disabling PT while hidden clears context suspension")
	probe.set_enabled(true)
	check(probe._merged_glows.is_empty() and probe._map_glow_age == 0.0, "Re-enabling PT drops the previous snapshot's cached map lighting")
	probe._process(0.01)
	check(probe._snapshot_suspended, "Re-enabling PT while still hidden produces no snapshot")
	var other := Node3D.new()
	root.add_child(other)
	var other_camera := Camera3D.new()
	other.add_child(other_camera)
	var other_model := _model(other, mesh, _material(texture))
	var other_sun := DirectionalLight3D.new()
	other_sun.shadow_enabled = true
	other.add_child(other_sun)
	var shared := Compositor.new()
	var existing := CompositorEffect.new()
	shared.compositor_effects = [existing]
	other_camera.compositor = shared
	camera.compositor = shared
	probe.register(other_camera, other, other_sun, env)
	check(other_camera.compositor == shared, "Registration leaves an inactive camera's compositor alone")
	var before_switch := probe.snapshots
	other_camera.make_current()
	probe._process(0.01)
	check(probe._camera == other_camera and probe.snapshots == before_switch and probe._snapshot_suspended,
		"Changing registered camera while hidden selects context but does not submit scene snapshots")
	check(other_camera.compositor.compositor_effects == [existing, effect] and camera.compositor == shared and shared.compositor_effects == [existing],
		"Only the active camera gains tracing alongside its existing effects")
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
	check(other_camera.compositor == shared, "Switching away restores the exact original compositor")
	check(probe.enabled and not probe.traced() and not effect.enabled and other_sun.shadow_enabled and not env.has_meta(ELEffectLook.TRACED),
		"An unregistered camera gets raster shadows and bloom while the user's tracing preference stays enabled")
	var streamed := _model(other, mesh, _material(texture))
	effect.history_reset = false
	other_camera.make_current()
	probe._process(0.01)
	check(probe.traced() and effect.enabled and not other_sun.shadow_enabled and env.has_meta(ELEffectLook.TRACED),
		"Returning to the same registered camera retakes lighting ownership")
	check(effect.history_reset and _entries(effect).any(func(row: Array) -> bool: return row[0] == streamed.parts.body.get_instance_id()),
		"The first frame back includes models streamed while off camera and discards pre-switch history")
	var replacement := Compositor.new()
	replacement.compositor_effects = [existing]
	other_camera.compositor = replacement
	probe._process(0.01)
	check(other_camera.compositor.compositor_effects == [existing, effect], "A live compositor replacement keeps tracing")
	probe.set_enabled(false)
	check(other_camera.compositor == replacement and replacement.compositor_effects == [existing], "F7 restores the replacement compositor")
	probe.set_enabled(true)
	probe.register(other_camera, other, other_sun, env)
	check(other_camera.compositor.compositor_effects == [existing, effect], "Re-registering attaches exactly once")
	# AdventureView keeps its camera beside the world, so the registered
	# scene can leave the tree while the same camera is still current.
	var temporary := Node3D.new()
	other.add_child(temporary)
	probe.register(other_camera, temporary, other_sun, env)
	probe._process(0.01)
	count = probe.snapshots
	other.remove_child(temporary)
	probe._process(0.01)
	check(probe.snapshots == count and not probe.traced() and other_camera.compositor == replacement
		and other_sun.shadow_enabled and not env.has_meta(ELEffectLook.TRACED),
		"Detaching the world restores raster lighting without waiting for a camera change")
	var incoming := _model(temporary, mesh, _material(texture))
	effect.history_reset = false
	other.add_child(temporary)
	probe._process(0.01)
	check(probe.traced() and effect.history_reset and _entries(effect).any(func(row: Array) -> bool: return row[0] == incoming.parts.body.get_instance_id()),
		"Reattaching the world refreshes history and finds new parts on the first frame")
	temporary.free()
	probe._process(0.01)
	no_context_camera.make_current()
	probe._process(0.01)
	other_camera.make_current()
	probe._process(0.01)
	check(probe.enabled and not probe.traced() and not effect.enabled and other_camera.compositor == replacement,
		"Freeing the world releases the surviving camera without disabling the tracing preference")
	probe.register(other_camera, other, other_sun, env)
	probe.free()
	check(other_camera.compositor == replacement and other_sun.shadow_enabled and not env.has_meta(ELEffectLook.TRACED),
		"Removing the tracer restores the active camera, shadows and bloom")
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
	world.free()
	other.free()
	print("PATH_TRACING_HIDDEN_WINDOW_CHECK_COMPLETE ", JSON.stringify({"checks": checks.size(), "failures": result.failures}))
	quit(0 if result.failures.is_empty() else 1)
