extends SceneTree
## Tree wind: anchored roots, mirrored/scaled instances, fog/colourless looks,
## animation settings, and per-instance ray poses. --render compares both GPU
## deformation paths with the CPU reference, including indexed ray corners.
## godot --headless --path game --script ../tools/tree_wind_check.gd
## Append -- --bench-rest to time admitting repeated tree geometry.
## godot --path game --rendering-method forward_plus --rendering-driver vulkan --script ../tools/tree_wind_check.gd -- --render

var failures := 0
var wind := ELTreeWind.new()

## The dummy renderer stores no MultiMesh transforms. Supply placement
## reads here to test invalidation/region changes independently of the GPU;
## _batches below checks the actual renderer's transforms and fog colors.
class PlacementProbe extends ELPathTracing:
	var reads := 0
	var surfaces := 0
	var updates := 0
	var rows := [[-1, Transform3D.IDENTITY, ELPathTracing.Effect.RAY_GEOMETRY, 77], [-2, Transform3D(Basis.IDENTITY, Vector3(100, 0, 100)), ELPathTracing.Effect.RAY_GEOMETRY, 255]]
	var roots := PackedVector2Array([Vector2.ZERO, Vector2(100, 100)])
	func _read_wind_batch(_node: MultiMeshInstance3D, _material: ShaderMaterial, _ids: Array, _count: int) -> Dictionary:
		reads += 1
		return {"rows": rows, "roots": roots}
	func _surface(node: GeometryInstance3D, effect := false) -> Dictionary:
		surfaces += 1
		return super._surface(node, effect)
	func _update_slot(ops: Array, id: int, mesh: Mesh, frame: int, look: Dictionary, next_frame := -1, weight := 0.0, material: ShaderMaterial = null, transform := Transform3D.IDENTITY, sample: Array = []) -> bool:
		updates += 1
		return super._update_slot(ops, id, mesh, frame, look, next_frame, weight, material, transform, sample)

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, message: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + message)
	if not ok: failures += 1

func _last(ops: Array, kind: String) -> Array:
	var poses := ops.filter(func(op: Array): return op[0] == kind)
	return poses.back() if not poses.is_empty() else []

func _mesh(vertices: PackedVector3Array) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 1), Vector2(1, 1), Vector2(0.5, 0)])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.set_meta("source_arrays", arrays)
	return mesh

func _run() -> void:
	var image := Image.create_empty(8, 8, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.3, 0.75, 0.2))
	var base := ELFigure.material(ImageTexture.create_from_image(image))
	base.vertex_color_use_as_albedo = true
	var material := wind.material_for(base, Vector3.ZERO) as ShaderMaterial
	var vertices := PackedVector3Array([Vector3(-1, 0, 0), Vector3(1, 0, 0), Vector3(0, 5, 0)])
	var template := ELModel.new()
	var part := MeshInstance3D.new()
	part.name = "tree"
	part.mesh = _mesh(vertices)
	part.position.y = -2.0
	template.add_child(part)
	template.parts["tree"] = part
	template.position = Vector3(20, 7, 30)
	template.hide()
	check(is_equal_approx(ELTreeWind.local_bounds(template).position.y, -2.0), "roots use local bounds even for detached, hidden or placed tree templates")
	template.free()
	wind.step(0.8)
	var bent := ELTreeWind.vertices(vertices, Transform3D.IDENTITY, material)
	check(bent[0] == vertices[0] and bent[1] == vertices[1], "roots remain fixed")
	check(bent[2].distance_to(vertices[2]) > 0.01 and bent[2].distance_to(vertices[2]) < 0.2, "canopies move gently")
	check(ELTreeWind.vertices(vertices, Transform3D(Basis.IDENTITY, Vector3(20, 0, 7)), material)[2] != bent[2], "nearby placements have different gust phases")
	var transform := Transform3D(Basis(Vector3.UP, 0.7).scaled(Vector3(-1.4, 0.8, 1.1)), Vector3(2, 0, 3))
	var posed := ELTreeWind.vertices(vertices, transform, material)
	check(posed[0] == vertices[0] and posed[1] == vertices[1], "mirrored, scaled roots remain fixed")
	var zero := Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO)
	check(ELTreeWind.vertices(vertices, zero, material) == vertices, "fog-hidden zero-scale instances never invert a singular basis")
	wind.set_enabled(false)
	check(ELTreeWind.vertices(vertices, transform, material) == vertices, "Animated objects off restores the original geometry")
	var phase := wind.phase
	wind.step(10.0)
	check(wind.phase == phase, "disabled wind stops its clock")
	wind.set_enabled(true)
	var scene := ELAdventureScene.new()
	scene.tree_wind = wind
	var grey := scene._look_material(material, 0.3, true) as ShaderMaterial
	var grey_base := ELTreeWind.base(grey) as StandardMaterial3D
	check(ELTreeWind.moving(grey) and is_equal_approx(grey_base.albedo_color.r, 0.3) and grey_base.albedo_texture != base.albedo_texture, "fog dimming and colourless textures survive the wind wrapper")
	var other: Vector3 = grey.get_shader_parameter("tree_phase")
	wind.step(0.5)
	check(grey.get_shader_parameter("tree_phase") != other, "new colourless variants share the scene wind clock")
	check(wind.material_for(base, Vector3.ZERO) == material, "matching parts reuse materials")
	for title: String in ["GreenTree01", "V.Forest_01", "K.Pine1_01", "BlueEl_1", "GreenBush07"]:
		check(ELTreeWind.accepts({"METitle": title}), "tree classification: " + title)
	for title: String in ["GreenStone01", "BlackCrater", "TreeStump", "FallenTree", "Mushroom"]:
		check(not ELTreeWind.accepts({"METitle": title}), "rigid scenery stays still: " + title)
	scene.free()
	_placements(material)
	_pose_updates(vertices, material, transform)
	_parameter_cache(vertices, material, transform)
	_culled_surfaces(vertices, material)
	_tracked_fast_path(vertices, material)
	_rewound_batch(vertices, material)
	_batches(vertices, material, transform, zero)
	if "--benchmark" in OS.get_cmdline_user_args(): _placement_benchmark(material)
	if "--bench-rest" in OS.get_cmdline_user_args(): _rest_benchmark(material)
	if "--render" in OS.get_cmdline_user_args():
		_gpu_corners(material)
		await _render(vertices, base, material, transform)
	print("TREE WIND: %d failures" % failures)
	quit(0 if failures == 0 else 1)

func _rest_benchmark(source: ShaderMaterial) -> void:
	var tracer := PlacementProbe.new()
	tracer._effect = ELPathTracing.Effect.new()
	var mesh := SphereMesh.new()
	mesh.radial_segments = 48
	mesh.rings = 40
	var arrays := mesh.get_mesh_arrays()
	mesh.set_meta("source_arrays", arrays)
	var batch := MultiMeshInstance3D.new()
	batch.multimesh = MultiMesh.new()
	batch.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	batch.multimesh.mesh = mesh
	batch.multimesh.instance_count = 256
	batch.set_meta(ELAdventureScene.PLACEMENT_REVISION, 0)
	batch.material_override = source
	root.add_child(batch)
	tracer._wind_nodes.append(batch)
	tracer.rows.clear()
	tracer.roots.clear()
	for i in 256:
		tracer.rows.append([-1 - i, Transform3D(Basis.IDENTITY, Vector3(i, 1, 0)), ELPathTracing.Effect.RAY_GEOMETRY, 255])
		tracer.roots.append(Vector2(i, 0))
	var samples := []
	var memory := []
	var ops := []
	for i in 55:
		tracer._clear_snapshot_slots()
		ops.clear()
		var before := OS.get_static_memory_usage()
		var start := Time.get_ticks_usec()
		tracer._trace_wind_batches(ops, [], {})
		if i >= 4:
			samples.append(Time.get_ticks_usec() - start)
			memory.append(OS.get_static_memory_usage() - before)
	samples.sort()
	memory.sort()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var rest := vertices.to_byte_array()
	check(ops.size() == 768 and ops.all(func(op: Array) -> bool: return op[0] != "define" or op[2] == rest),
		"every streamed placement receives exact rest positions for the shared mesh")
	print("Wind admission: 256 trees x %d vertices, median %d us, %d bytes" % [vertices.size(), samples[25], memory[25]])
	batch.free()
	tracer.free()

func _placements(source: ShaderMaterial) -> void:
	var batch := MultiMeshInstance3D.new()
	batch.multimesh = MultiMesh.new()
	batch.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	batch.multimesh.use_colors = true
	batch.multimesh.instance_count = 2
	batch.set_meta(ELAdventureScene.PLACEMENT_REVISION, 0)
	root.add_child(batch)
	var material := source.duplicate() as ShaderMaterial
	var tracer := PlacementProbe.new()
	var ids := [-1, -2]
	tracer._region = Rect2(-10, -10, 20, 20)
	var shown := tracer._wind_batch_placements(batch, material, ids, 2)
	check(shown.size() == 1 and shown[0][0] == -1 and shown[0][3] == 77, "placement cache retains each visible instance's identity, transform and fog color")
	for i in 300:
		material.set_shader_parameter("tree_phase", Vector3.ONE * i)
		tracer._wind_batch_placements(batch, material, ids, 2)
	check(tracer.reads == 1 and tracer._wind_placements.size() == 1, "300 wind frames reuse the map's placements without another instance read or cache entry")
	tracer._region = Rect2(90, 90, 20, 20)
	shown = tracer._wind_batch_placements(batch, material, ids, 2)
	check(shown.size() == 1 and shown[0][0] == -2 and tracer.reads == 1, "camera movement recuts cached roots without rereading the MultiMesh")
	tracer.rows = [[-2, Transform3D(Basis.IDENTITY, Vector3(100, 0, 100)), 128]]
	tracer.roots = PackedVector2Array([Vector2(100, 100)])
	batch.set_meta(ELAdventureScene.PLACEMENT_REVISION, 1)
	shown = tracer._wind_batch_placements(batch, material, ids, 2)
	check(shown.size() == 1 and shown[0][2] == 128 and tracer.reads == 2, "fog/visibility revision refreshes both placements and remembered brightness")
	batch.position = Vector3(3, 0, 0)
	tracer._wind_batch_placements(batch, material, ids, 2)
	material.set_meta(ELTreeWind.ROOT, Vector3(0, -2, 0))
	tracer._wind_batch_placements(batch, material, ids, 2)
	tracer._wind_batch_placements(batch, material, ids, 1)
	check(tracer.reads == 5, "batch transform, authored root and visible count each invalidate the placement cache")
	var replacement := MultiMesh.new()
	replacement.transform_format = MultiMesh.TRANSFORM_3D
	replacement.instance_count = 1
	batch.multimesh = replacement
	tracer._wind_batch_placements(batch, material, ids, 1)
	check(tracer.reads == 6, "a replacement MultiMesh cannot reuse the previous resource's placements")
	batch.remove_meta(ELAdventureScene.PLACEMENT_REVISION)
	tracer._wind_batch_placements(batch, material, ids, 1)
	tracer._wind_batch_placements(batch, material, ids, 1)
	check(tracer.reads == 8, "unversioned custom batches are read on every call")
	batch.set_meta(ELAdventureScene.PLACEMENT_REVISION, 2)
	tracer._wind_batch_placements(batch, material, ids, 1)
	tracer._wind_ids[batch.get_instance_id()] = ids
	tracer._prune_wind_batches()
	check(tracer._wind_placements.is_empty() and tracer._wind_ids.is_empty(), "removing batches releases their placement and identity caches")
	tracer.free()
	batch.free()

## The scene/render-thread protocol retains unbent positions. Only a morph
## change uploads vertices; wind, transforms and disabling wind send 80 bytes.
func _pose_updates(vertices: PackedVector3Array, material: ShaderMaterial, transform: Transform3D) -> void:
	var tracer := ELPathTracing.new()
	tracer._effect = ELPathTracing.Effect.new()
	var mesh := _mesh(vertices)
	var look := {"texture": null, "flags": 0}
	var ops := []
	tracer._update_slot(ops, 17, mesh, -1, look, -1, 0.0, material, transform)
	var pose: Array = ops.back()
	check(pose[0] == "deform" and ops[0][2] == vertices.to_byte_array() and pose[2].size() == 80, "a new wind slot uploads unbent vertices and its 80-byte parameters")
	ops.clear()
	tracer._update_slot(ops, 17, mesh, -1, look, -1, 0.0, material, transform)
	check(ops.is_empty(), "an unchanged pose and wind phase send no operations")
	wind.step(0.1)
	tracer._update_slot(ops, 17, mesh, -1, look, -1, 0.0, material, transform)
	check(ops.size() == 1 and ops[0][0] == "deform" and ops[0][2] != pose[2], "wind-only updates retain source vertices and send just the new parameters")
	var morph := vertices.duplicate()
	morph[2] += Vector3(0.7, 0.4, -0.3)
	mesh.set_meta("morph_positions", [vertices, morph])
	ops.clear()
	tracer._update_slot(ops, 17, mesh, 0, look, 1, 0.35, material, transform)
	var blended := vertices.duplicate()
	for i in blended.size(): blended[i] = vertices[i].lerp(morph[i], 0.35)
	check(ops.size() == 1 and ops[0][0] == "pose" and ops[0][2] == blended.to_byte_array(), "morph interpolation uploads the same absolute pose before GPU wind")
	check(tracer._slots[17].wind_parameters == ELPathTracing._wind_parameters(material, transform), "a changed morph pose retains the exact cached wind constants")
	ops.clear()
	wind.step(0.1)
	tracer._update_slot(ops, 17, mesh, 0, look, 1, 0.35, material, transform)
	check(ops.size() == 1 and ops[0][0] == "deform", "wind does not repeat unchanged morph interpolation or source uploads")
	ops.clear()
	tracer._update_slot(ops, 17, mesh, 0, look, 1, 0.35)
	check(ops.size() == 1 and ops[0][0] == "deform" and ops[0][2].decode_float(60) == 0.0, "removing wind re-expands the retained unbent morph pose")
	ops.clear()
	var changed := look.duplicate()
	changed.tint = Color(0.3, 0.5, 0.7)
	tracer._update_slot(ops, 17, mesh, 0, changed, 1, 0.35)
	check(ops.size() == 1 and ops[0][0] == "material", "same-slot material changes remain visible without resending vertices")
	ops.clear()
	tracer._update_slot(ops, 17, _mesh(vertices), -1, changed, -1, 0.0, material, transform)
	check(ops.size() == 3 and ops[0][0] == "define" and ops[0][2] == vertices.to_byte_array(), "replacing a mesh resets its pose even when the logical slot is reused")
	tracer._reset()
	ops.clear()
	tracer._update_slot(ops, 17, mesh, 0, look, 1, 0.35, material, transform)
	check(ops.size() == 3 and ops[0][2] == blended.to_byte_array(), "a scene reset resends both source vertices and wind parameters")
	tracer.free()

func _culled_surfaces(vertices: PackedVector3Array, source: ShaderMaterial) -> void:
	var batch := MultiMeshInstance3D.new()
	batch.multimesh = MultiMesh.new()
	batch.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	batch.multimesh.mesh = _mesh(vertices)
	batch.multimesh.instance_count = 2
	batch.set_meta(ELAdventureScene.PLACEMENT_REVISION, 0)
	batch.material_override = source.duplicate()
	root.add_child(batch)
	var tracer := PlacementProbe.new()
	tracer._effect = ELPathTracing.Effect.new()
	tracer._wind_nodes.append(batch)
	tracer._region = Rect2(200, 200, 10, 10)
	tracer._trace_wind_batches([], [], {})
	check(tracer.surfaces == 0 and tracer._slots.is_empty(), "offscreen wind batches skip surface classification and slot updates")
	tracer._region = Rect2(-10, -10, 20, 20)
	var instances := []
	tracer._trace_wind_batches([], instances, {})
	check(tracer.surfaces == 1 and instances.size() == 1, "entering the trace region classifies the current surface")
	var original := ELTreeWind.base(batch.material_override) as StandardMaterial3D
	var tint := original.albedo_color
	original.albedo_color = Color(0.2, 0.3, 0.4)
	var ops := []
	tracer._trace_wind_batches(ops, [], {})
	check(ops.any(func(op: Array): return op[0] == "material"), "an in-place authored tint change refreshes a visible wind surface")
	tracer._region = Rect2(200, 200, 10, 10)
	tracer._trace_wind_batches([], [], {})
	original.albedo_color = tint
	tracer._clear_snapshot_slots() # Leaving the region frees its slots in _snapshot.
	tracer._region = Rect2(-10, -10, 20, 20)
	ops.clear()
	tracer._trace_wind_batches(ops, [], {})
	check(ops.any(func(op: Array): return op[0] == "define") and _last(ops, "define")[2] == vertices.to_byte_array(), "returning scenery restores current materials, vertices and wind after its slot was freed")
	batch.free()
	instances.clear()
	tracer._trace_wind_batches([], instances, {})
	check(instances.is_empty(), "a removed wind batch contributes no stale placements before the next scan")
	tracer.free()

## The reference packs all values anew. The slot cache must produce exactly
## those bytes and never modify an array already queued to the render thread.
func _tracked_fast_path(vertices: PackedVector3Array, source: ShaderMaterial) -> void:
	var batch := MultiMeshInstance3D.new()
	batch.multimesh = MultiMesh.new()
	batch.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	batch.multimesh.mesh = _mesh(vertices)
	batch.multimesh.instance_count = 2
	batch.set_meta(ELAdventureScene.PLACEMENT_REVISION, 0)
	var material := source.duplicate() as ShaderMaterial
	batch.material_override = material
	root.add_child(batch)
	var tracer := PlacementProbe.new()
	tracer._effect = ELPathTracing.Effect.new()
	tracer._wind_nodes.append(batch)
	var ops := []
	tracer._trace_wind_batches(ops, [], {})
	check(tracer.updates == 2 and ops.size() == 6 and ops.back()[0] == "deform", "tracked wind validates every new slot")
	var defines := ops.filter(func(op: Array) -> bool: return op[0] == "define")
	check(defines.size() == 2 and defines[0][2] == vertices.to_byte_array() and defines[1][2] == defines[0][2]
		and ops[2][2] != ops[5][2], "shared tree vertices retain independent per-placement deformation parameters")
	var earlier: PackedByteArray = _last(ops, "deform")[2]
	var saved := earlier.duplicate()
	material.set_shader_parameter("tree_phase", Vector3(3.0, 4.0, 5.0))
	ops.clear()
	var instances := []
	var live := {}
	var groups := []
	var group_key := PackedInt64Array()
	tracer._trace_wind_batches(ops, instances, live, groups, group_key)
	# Grouped snapshots re-pose held groups through the spread refresh.
	tracer._refresh_wind(ops, ELPathTracing.WIND_REFRESH_SECONDS)
	check(tracer.updates == 2 and ops.size() == 2 and live.size() == 2 and instances.is_empty() and groups.size() == 1 and groups[0][2].size() == 2 and group_key.size() == 2, "tracked phase-only frames retain a versioned descriptor group without per-tree snapshot work")
	check(ops[0] == ["deform", -1, ELPathTracing._wind_parameters(material, tracer.rows[0][1])] and ops[1] == ["deform", -2, ELPathTracing._wind_parameters(material, tracer.rows[1][1])] and earlier == saved, "one shared phase reaches each tree exactly and leaves earlier queued bytes immutable")
	var group_version: int = groups[0][1]
	var phase_only := true
	for i in 300:
		material.set_shader_parameter("tree_phase", Vector3(i, i + 1, i + 2))
		ops.clear()
		groups.clear()
		group_key.clear()
		tracer._trace_wind_batches(ops, [], {}, groups, group_key)
		tracer._refresh_wind(ops, ELPathTracing.WIND_REFRESH_SECONDS)
		phase_only = phase_only and ops.size() == 2 and ops.all(func(op: Array): return op[0] == "deform") and groups[0][1] == group_version
	check(phase_only and tracer.updates == 2 and tracer.reads == 1 and earlier == saved, "300 changing phases retain admitted membership with no per-tree validation")
	ops.clear()
	tracer._trace_wind_batches(ops, [], {})
	check(ops.is_empty() and tracer.updates == 2, "tracked unchanged phases send no pose and no generic slot work")
	material.set_shader_parameter("tree_amount", 0.37)
	tracer._trace_wind_batches(ops, [], {})
	check(tracer.updates == 4 and _last(ops, "deform")[2] == ELPathTracing._wind_parameters(material, tracer.rows[1][1]), "tracked amplitude changes revalidate all exact constants")
	material.set_meta(ELTreeWind.ROOT, Vector3(0, -0.5, 0))
	ops.clear()
	tracer._trace_wind_batches(ops, [], {})
	check(tracer.updates == 6 and _last(ops, "deform")[2] == ELPathTracing._wind_parameters(material, tracer.rows[1][1]), "tracked authored root changes replace the placement generation")
	var original := ELTreeWind.base(material) as StandardMaterial3D
	var tint := original.albedo_color
	original.albedo_color = Color(0.7, 0.2, 0.3)
	ops.clear()
	tracer._trace_wind_batches(ops, [], {})
	check(tracer.updates == 8 and ops.size() == 2 and ops[0][0] == "material", "tracked in-place source look changes retain exact material updates")
	batch.multimesh.mesh = _mesh(vertices)
	ops.clear()
	tracer._trace_wind_batches(ops, [], {})
	check(tracer.updates == 10 and ops.size() == 6 and ops[0][0] == "define", "tracked mesh replacement redefines every slot even with the same placement revision")
	tracer.rows = [[-1, Transform3D(Basis.IDENTITY, Vector3(3, 0, 1)), ELPathTracing.Effect.RAY_GEOMETRY, 128], tracer.rows[1]]
	batch.set_meta(ELAdventureScene.PLACEMENT_REVISION, 1)
	ops.clear()
	instances.clear()
	tracer._trace_wind_batches(ops, instances, {})
	check(tracer.updates == 12 and instances[0][3] == 128 and ops[0][2] == ELPathTracing._wind_parameters(material, tracer.rows[0][1]), "tracked placement/fog revision refreshes both transformed constants and instance tint")
	tracer._forget_snapshot_slot(-1)
	ops.clear()
	tracer._trace_wind_batches(ops, [], {})
	check(tracer.updates == 14 and ops.size() == 3 and ops[0][0] == "define", "a partially freed tracked batch validates its new membership and recreates only missing geometry")
	tracer._clear_snapshot_slots()
	ops.clear()
	tracer._trace_wind_batches(ops, [], {})
	check(tracer.updates == 16 and ops.size() == 6, "geometry-only overflow clearing cannot reuse retained placement eligibility")
	var slot: Dictionary = tracer._slots[-1]
	tracer._update_slot([], -1, batch.multimesh.mesh, -1, slot.look, -1, 0.0, material, tracer.rows[0][1])
	tracer._trace_wind_batches([], [], {})
	check(tracer.updates == 19, "an external generic slot update invalidates tracked eligibility")
	batch.hide()
	instances.clear()
	tracer._trace_wind_batches([], instances, {})
	tracer._clear_snapshot_slots()
	batch.show()
	ops.clear()
	tracer._trace_wind_batches(ops, [], {})
	check(instances.is_empty() and tracer.updates == 21 and ops.size() == 6, "hidden tracked batches disappear and rebuild exact poses after reentry")
	batch.remove_meta(ELAdventureScene.PLACEMENT_REVISION)
	tracer._trace_wind_batches([], [], {})
	tracer._trace_wind_batches([], [], {})
	check(tracer.updates == 25 and tracer._wind_placements.is_empty(), "unversioned batches always retain the generic update path")
	batch.set_meta(ELAdventureScene.PLACEMENT_REVISION, 2)
	tracer._trace_wind_batches([], [], {})
	var rejected := tracer._update_slot([], -1, ArrayMesh.new(), -1, tracer._slots[-1].look)
	check(not rejected and tracer._wind_placements[batch.get_instance_id()].group.is_empty(), "an empty-mesh generic rejection also removes tracked eligibility")
	original.albedo_color = tint
	batch.free()
	tracer.free()

## Fast batches advance a tree from phase A to B, its slot with it.
## Revalidating unchanged geometry after rewinding to A must still send A.
func _rewound_batch(vertices: PackedVector3Array, source: ShaderMaterial) -> void:
	var batch := MultiMeshInstance3D.new()
	batch.multimesh = MultiMesh.new()
	batch.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	batch.multimesh.mesh = _mesh(vertices)
	batch.multimesh.instance_count = 2
	batch.set_meta(ELAdventureScene.PLACEMENT_REVISION, 0)
	var material := source.duplicate() as ShaderMaterial
	material.set_shader_parameter("tree_phase", Vector3(1, 2, 3))
	batch.material_override = material
	root.add_child(batch)
	var tracer := PlacementProbe.new()
	tracer._effect = ELPathTracing.Effect.new()
	tracer._wind_nodes.append(batch)
	var ops := []
	tracer._trace_wind_batches(ops, [], {})
	material.set_shader_parameter("tree_phase", Vector3(4, 5, 6))
	ops.clear()
	tracer._trace_wind_batches(ops, [], {})
	check(ops.size() == 2 and tracer._slots[-1].wind_pose[0] == Vector3(4, 5, 6) and tracer._slots[-1].wind_parameters == ops[0][2], "a batch's phase reaches each slot's own record of it")
	material.set_shader_parameter("tree_phase", Vector3(1, 2, 3))
	tracer.rows = [[-1, tracer.rows[0][1], ELPathTracing.Effect.RAY_GEOMETRY, 128], tracer.rows[1]]
	batch.set_meta(ELAdventureScene.PLACEMENT_REVISION, 1)
	ops.clear()
	var groups := []
	tracer._trace_wind_batches(ops, [], {}, groups, PackedInt64Array())
	check(ops.size() == 2 and ops[0] == ["deform", -1, ELPathTracing._wind_parameters(material, tracer.rows[0][1])] and ops[1] == ["deform", -2, ELPathTracing._wind_parameters(material, tracer.rows[1][1])] and groups[0][2][0][3] == 128, "A to B to A with a new fog revision restores both exact poses")
	batch.material_override = null
	var live := {}
	tracer._trace_wind_batches([], [], live)
	# The production snapshot removes every slot absent from its live set.
	for id: int in tracer._slots.keys():
		if not live.has(id): tracer._forget_snapshot_slot(id)
	batch.material_override = material
	ops.clear()
	tracer._trace_wind_batches(ops, [], live)
	check(ops.filter(func(op: Array): return op[0] == "define").size() == 2 and live.size() == 2 and ops.back()[2] == ELPathTracing._wind_parameters(material, tracer.rows[1][1]), "null material revival restores exact geometry and phase after normal snapshot retirement")
	batch.free()
	tracer.free()

func _parameter_cache(vertices: PackedVector3Array, source: ShaderMaterial, mirrored: Transform3D) -> void:
	var material := source.duplicate() as ShaderMaterial
	var tracer := ELPathTracing.new()
	tracer._effect = ELPathTracing.Effect.new()
	var mesh := _mesh(vertices)
	var look := {"texture": null, "flags": 0}
	var transforms := [Transform3D.IDENTITY, mirrored,
		Transform3D(Basis.from_scale(Vector3(2.0, 0.6, 1.7)), Vector3(-3.0, 4.0, 8.0)),
		Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(2.0, 3.0, 4.0))]
	for i in transforms.size():
		var transform: Transform3D = transforms[i]
		material.set_meta(ELTreeWind.ROOT, Vector3(0.2, -0.5, 0.1))
		material.set_shader_parameter("tree_amount", 0.7)
		material.set_shader_parameter("tree_phase", Vector3(0.1, 0.2, 0.3))
		var ops := []
		tracer._update_slot(ops, 71, mesh, -1, look, -1, 0.0, material, transform)
		var first: PackedByteArray = tracer._slots[71].wind_parameters
		var first_copy := first.duplicate()
		check(first == ELPathTracing._wind_parameters(material, transform), "wind cache: exact initial prefix for transform %d" % i)
		material.set_shader_parameter("tree_phase", Vector3(1.7, -2.0, 0.8))
		ops.clear()
		tracer._update_slot(ops, 71, mesh, -1, look, -1, 0.0, material, transform)
		var second: PackedByteArray = tracer._slots[71].wind_parameters
		var second_copy := second.duplicate()
		check(second == ELPathTracing._wind_parameters(material, transform) and second.slice(0, 64) == first_copy.slice(0, 64), "wind cache: phase-only update matches full packing for transform %d" % i)
		material.set_shader_parameter("tree_amount", 0.25)
		ops.clear()
		tracer._update_slot(ops, 71, mesh, -1, look, -1, 0.0, material, transform)
		check(tracer._slots[71].wind_parameters == ELPathTracing._wind_parameters(material, transform), "wind cache: changed amount invalidates the prefix for transform %d" % i)
		material.set_meta(ELTreeWind.ROOT, Vector3(-0.3, 0.6, 0.9))
		ops.clear()
		tracer._update_slot(ops, 71, mesh, -1, look, -1, 0.0, material, transform)
		check(tracer._slots[71].wind_parameters == ELPathTracing._wind_parameters(material, transform), "wind cache: changed root invalidates the prefix for transform %d" % i)
		check(first == first_copy and second == second_copy, "wind cache: both earlier queued byte arrays stay immutable for transform %d" % i)
		var changed := transform.translated(Vector3(4.0, -1.0, 2.0))
		ops.clear()
		tracer._update_slot(ops, 71, mesh, -1, look, -1, 0.0, material, changed)
		check(tracer._slots[71].wind_parameters == ELPathTracing._wind_parameters(material, changed), "wind cache: placement change invalidates the prefix for transform %d" % i)
	var expected := ELPathTracing._wind_parameters(material, mirrored)
	var shared := [material.get_shader_parameter("tree_phase"), material.get_shader_parameter("tree_amount"), material.get_meta(ELTreeWind.ROOT)]
	material.set_shader_parameter("tree_phase", Vector3(7.0, 8.0, 9.0))
	material.set_shader_parameter("tree_amount", 0.1)
	var ops := []
	tracer._update_slot(ops, 72, mesh, -1, look, -1, 0.0, material, mirrored, shared)
	check(tracer._slots[72].wind_parameters == expected, "wind cache: one captured batch sample drives all constants without rereading later material values")
	material.set_shader_parameter("tree_amount", 0.0)
	ops.clear()
	tracer._update_slot(ops, 72, mesh, -1, look, -1, 0.0, material, mirrored)
	check(tracer._slots[72].wind_parameters == ELPathTracing._wind_parameters(material, mirrored) and tracer._slots[72].wind_parameters.decode_float(60) == 0.0, "wind cache: zero amplitude invalidates the prior nonzero prefix")
	ops.clear()
	tracer._update_slot(ops, 72, mesh, -1, look)
	check(tracer._slots[72].wind_parameters == ELPathTracing.NO_WIND and ops.all(func(op: Array): return op[0] == "deform"), "wind cache: removing a zero-amplitude material sends immutable no-wind constants without reuploading vertices")
	tracer.free()

## Isolates placement-read CPU cost; headless timings are not whole-game FPS.
func _placement_benchmark(material: ShaderMaterial) -> void:
	const COUNT := 4000
	const FRAMES := 240
	var batch := MultiMeshInstance3D.new()
	batch.multimesh = MultiMesh.new()
	batch.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	batch.multimesh.instance_count = COUNT
	root.add_child(batch)
	var tracer := ELPathTracing.new()
	tracer._region = Rect2(1000, 1000, 10, 10)
	var ids := []
	for i in COUNT: ids.append(-1 - i)
	var uncached := Time.get_ticks_usec()
	for i in FRAMES: _original_placements(batch, material, ids, COUNT, tracer._region)
	uncached = Time.get_ticks_usec() - uncached
	batch.set_meta(ELAdventureScene.PLACEMENT_REVISION, 0)
	tracer._wind_batch_placements(batch, material, ids, COUNT)
	var cached := Time.get_ticks_usec()
	for i in FRAMES: tracer._wind_batch_placements(batch, material, ids, COUNT)
	cached = Time.get_ticks_usec() - cached
	print("WIND PLACEMENT CPU: %d instances, %d frames, original %.3f ms/frame, cached %.3f ms/frame" % [COUNT, FRAMES, uncached / 1000.0 / FRAMES, cached / 1000.0 / FRAMES])
	tracer.free()
	batch.free()

## The original loop, before deformation/slot updates (all roots are outside
## the chosen benchmark region), kept for a direct placement-work comparison.
func _original_placements(node: MultiMeshInstance3D, material: ShaderMaterial, ids: Array, count: int, region: Rect2) -> Array:
	var instances := []
	var multimesh := node.multimesh
	for i in count:
		var transform := node.global_transform * multimesh.get_instance_transform(i)
		if absf(transform.basis.determinant()) <= 0.000001: continue
		var origin: Vector3 = transform * (material.get_meta(ELTreeWind.ROOT) as Vector3)
		if region.has_area() and not region.has_point(Vector2(origin.x, origin.z)): continue
		instances.append([ids[i], transform, ELPathTracing.Effect.RAY_GEOMETRY, roundi(multimesh.get_instance_color(i).r * 255.0) if multimesh.use_colors else 255])
	return instances

func _batches(vertices: PackedVector3Array, material: ShaderMaterial, transform: Transform3D, zero: Transform3D) -> void:
	if DisplayServer.get_name() == "headless":
		print("SKIP: the dummy renderer does not store MultiMesh transforms; batch checks run with --render")
		return
	var batch := MultiMeshInstance3D.new()
	batch.multimesh = MultiMesh.new()
	batch.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	batch.multimesh.use_colors = true
	batch.multimesh.mesh = _mesh(vertices)
	batch.multimesh.instance_count = 3
	batch.multimesh.set_instance_transform(0, Transform3D.IDENTITY)
	batch.multimesh.set_instance_transform(1, transform)
	batch.multimesh.set_instance_transform(2, zero)
	batch.multimesh.set_instance_color(0, Color(0.3, 0.3, 0.3))
	batch.multimesh.set_instance_color(1, Color.WHITE)
	batch.material_override = material
	batch.set_meta(ELAdventureScene.PLACEMENT_REVISION, 0)
	root.add_child(batch)
	var tracer := ELPathTracing.new()
	tracer._effect = ELPathTracing.Effect.new()
	tracer._wind_nodes.append(batch)
	var ops := []
	var instances := []
	var live := {}
	tracer._trace_wind_batches(ops, instances, live)
	check(instances.size() == 2 and live.size() == 2, "only visible tree instances get ray geometry")
	check(absf(float(instances[0][3]) - 0.3 * 255.0) <= 1.0, "traced trees retain fog brightness")
	var defined := ops.filter(func(op: Array): return op[0] == "define")
	var poses := ops.filter(func(op: Array): return op[0] == "deform")
	check(defined.size() == 2 and poses.size() == 2 and defined[0][2] == defined[1][2] and poses[0][2] != poses[1][2], "mirrored placements share unbent source positions but trace distinct wind parameters")
	ops.clear()
	instances.clear()
	live.clear()
	tracer._trace_wind_batches(ops, instances, live)
	check(ops.is_empty(), "unchanged wind samples do not re-upload geometry")
	wind.step(0.1)
	tracer._trace_wind_batches(ops, [], {})
	check(ops.size() == 2 and ops.all(func(op: Array): return op[0] == "deform"), "moving trees only bend again, without rebuilding materials or mesh slots")
	var morph := vertices.duplicate()
	morph[2].x += 0.4
	batch.multimesh.mesh.set_meta("morph_positions", [vertices, morph])
	ops.clear()
	tracer._update_slot(ops, 100, batch.multimesh.mesh, 1, tracer._surface(batch), -1, 0.0, material, transform)
	check(_last(ops, "define")[2] == morph.to_byte_array() and _last(ops, "deform")[2] == ELPathTracing._wind_parameters(material, transform), "traced wind preserves an authored morph pose before GPU deformation")
	tracer._region = Rect2(100, 100, 10, 10)
	instances.clear()
	tracer._trace_wind_batches([], instances, {})
	check(instances.is_empty(), "wind tracing stays inside the camera region")
	var scene := ELAdventureScene.new()
	scene._instances[0] = [{"node": batch, "index": 0, "transform": Transform3D.IDENTITY}]
	check(scene._corpse_blocked(Vector3(0, 2, 10), Vector3(0, 2, -10)), "wind foliage still occludes corpse picking")
	check(not scene._corpse_blocked(Vector3(4, 2, 10), Vector3(4, 2, -10)), "picking beside the moving canopy stays clear")
	scene.free()
	batch.free()
	tracer.free()
	_static_fog(vertices)

func _static_fog(vertices: PackedVector3Array) -> void:
	var scene := ELAdventureScene.new()
	root.add_child(scene)
	var base := StandardMaterial3D.new()
	base.vertex_color_use_as_albedo = true
	base.set_meta(ELFigure.AUTHORED_FULLBRIGHT, true)
	var baked := ELAdventureBakedLight.new()
	var batch := MultiMeshInstance3D.new()
	batch.multimesh = MultiMesh.new()
	batch.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	batch.multimesh.use_colors = true
	batch.multimesh.mesh = _mesh(vertices)
	batch.multimesh.instance_count = 1
	batch.multimesh.set_instance_transform(0, Transform3D.IDENTITY)
	batch.multimesh.set_instance_color(0, Color(0.3, 0.3, 0.3))
	batch.material_override = baked.material_for(base)
	batch.set_meta(ELAdventureScene.PLACEMENT_REVISION, 0)
	scene.add_child(batch)
	var tracer := ELPathTracing.new()
	tracer._effect = ELPathTracing.Effect.new()
	tracer._static_nodes.append(batch)
	tracer._scan_statics([])
	check(tracer._static_entries.size() == 1 and tracer._static_entries[0].size() == 4 and absi(tracer._static_entries[0][3] - 77) <= 1, "painted static scenery retains fog brightness through its day/night wrapper")
	base.albedo_color = Color(0.3, 0.4, 0.5)
	var ops := []
	tracer._scan_statics(ops)
	check(ops.any(func(op: Array): return op[0] == "material"), "an in-place painted static material edit remains visible at the next scan")
	tracer.free()
	scene.free()

## Read back the addon's expand program with this game's wind, with nonzero source/index/corner
## offsets and reused triangle vertices. The CPU reference is independent
## of the push packing and shader matrix reconstruction under test.
func _gpu_corners(source: ShaderMaterial) -> void:
	var rd := RenderingServer.create_local_rendering_device()
	if rd == null:
		check(false, "GPU wind check needs a local rendering device")
		return
	var code := RDShaderSource.new()
	var look := preload("res://src/render/path_trace_look.gd").setup(1, 1, 1)
	code.source_compute = ELPathTracing.Effect.SHADERS.sources(look).expand
	var spirv := rd.shader_compile_spirv_from_source(code)
	if not spirv.compile_error_compute.is_empty():
		check(false, "GPU wind program compiles: " + spirv.compile_error_compute)
		rd.free()
		return
	var shader := rd.shader_create_from_spirv(spirv)
	var pipeline := rd.compute_pipeline_create(shader)
	var vertices := PackedVector3Array([Vector3(-1, 0, 0), Vector3(1, 0, 0), Vector3(0, 5, 0), Vector3(0.7, 2.4, -0.5), Vector3(-2, -0.5, 1), Vector3(0.3, 0.02, 0.7)])
	var indices := PackedInt32Array([5, 2, 0, 1, 2, 3])
	var padded_indices := PackedInt32Array([77, 88])
	padded_indices.append_array(indices)
	var uv := PackedVector2Array([Vector2(-1, -1), Vector2(-1, -1)])
	for i in vertices.size(): uv.append(Vector2(float(i) / 8.0, float(i + 1) / 7.0))
	var corners := PackedVector3Array()
	corners.resize(12)
	corners.fill(Vector3(-99, -99, -99))
	var corner_uv := PackedVector2Array()
	corner_uv.resize(12)
	corner_uv.fill(Vector2(-99, -99))
	var buffers: Array[RID] = [rd.storage_buffer_create((vertices.size() + 2) * 12),
		rd.storage_buffer_create(padded_indices.size() * 4, padded_indices.to_byte_array()),
		rd.storage_buffer_create(corners.size() * 12, corners.to_byte_array()),
		rd.storage_buffer_create(uv.size() * 8, uv.to_byte_array()),
		rd.storage_buffer_create(corner_uv.size() * 8, corner_uv.to_byte_array()),
		rd.storage_buffer_create(16), rd.storage_buffer_create(2 * 80)]
	var uniforms: Array[RDUniform] = []
	for i in buffers.size(): uniforms.append(ELPathTracing.Effect._storage(i, buffers[i]))
	var set := rd.uniform_set_create(uniforms, shader, 0)
	var frame := rd.storage_buffer_create(ELPathTracing.Effect.SHADERS.FRAME_BYTES + int(look.user_vec4) * 16)
	buffers.append(frame)
	var frame_set := rd.uniform_set_create([ELPathTracing.Effect._storage(0, frame)], shader, 1)
	# The second slot's, after another's vertices, indices and corners.
	var job := PackedInt32Array([2, 2, 3, indices.size() | 1 << 7]).to_byte_array()
	rd.buffer_update(buffers[5], 0, job.size(), job)
	var push := PackedByteArray()
	push.resize(16)
	var material := source.duplicate() as ShaderMaterial
	var nonuniform := Transform3D(Basis(Vector3(0.2, 0.7, 0.5).normalized(), 0.7).scaled(Vector3(-1.4, 0.8, 1.1)), Vector3(200, 17, -83))
	var morph := vertices.duplicate()
	morph[2] += Vector3(0.3, 0.6, -0.7)
	morph[3] += Vector3(-0.2, 0.4, 0.6)
	var cases := [
		["ordinary geometry", vertices, Transform3D.IDENTITY, Vector3.ZERO, Vector3.ZERO, 0.0, false],
		["anchored roots and canopy", vertices, Transform3D.IDENTITY, Vector3.ZERO, Vector3(0.4, 0.8, 1.2), 1.0, true],
		["mirrored nonuniform world transform", vertices, nonuniform, Vector3(0, -0.4, 0), Vector3(1.7, 0.3, 5.2), 1.0, true],
		["wind-only next phase", vertices, nonuniform, Vector3(0, -0.4, 0), Vector3(2.1, 0.9, 5.5), 1.0, true],
		["wind disabled", vertices, nonuniform, Vector3(0, -0.4, 0), Vector3(2.1, 0.9, 5.5), 0.0, true],
		["singular hidden transform", vertices, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(4, 5, 6)), Vector3.ZERO, Vector3.ONE, 1.0, true],
		["morph followed by wind", morph, nonuniform, Vector3(0, -0.4, 0), Vector3(1.7, 0.3, 5.2), 0.6, true],
		["morph with wind removed", morph, nonuniform, Vector3.ZERO, Vector3.ONE, 1.0, false]]
	var last_source := PackedByteArray()
	var maximum_error := 0.0
	for test: Array in cases:
		var positions: PackedVector3Array = test[1]
		var transform: Transform3D = test[2]
		material.set_meta(ELTreeWind.ROOT, test[3])
		material.set_shader_parameter("tree_phase", test[4])
		material.set_shader_parameter("tree_amount", test[5])
		var moving: ShaderMaterial = material if test[6] else null
		var expected := ELTreeWind.vertices(positions, transform, moving) if moving != null else positions
		var padded := PackedVector3Array([Vector3.ONE * 99.0, Vector3.ONE * 99.0])
		padded.append_array(positions)
		var bytes := padded.to_byte_array()
		if bytes != last_source:
			rd.buffer_update(buffers[0], 0, bytes.size(), bytes)
			last_source = bytes
		rd.buffer_update(buffers[6], 80, 80, ELPathTracing._wind_parameters(moving, transform))
		var commands := rd.compute_list_begin()
		rd.compute_list_bind_compute_pipeline(commands, pipeline)
		rd.compute_list_bind_uniform_set(commands, set, 0)
		rd.compute_list_bind_uniform_set(commands, frame_set, 1)
		rd.compute_list_set_push_constant(commands, push, push.size())
		rd.compute_list_dispatch(commands, 1, 1, 1)
		rd.compute_list_end()
		rd.submit()
		rd.sync()
		var result := rd.buffer_get_data(buffers[2]).to_float32_array()
		var error := 0.0
		var finite := true
		for i in indices.size():
			var at := (3 + i) * 3
			var shown := Vector3(result[at], result[at + 1], result[at + 2])
			finite = finite and shown.is_finite()
			error = maxf(error, shown.distance_to(expected[indices[i]]))
		maximum_error = maxf(maximum_error, error)
		check(finite and error < 0.00005 and is_finite(error), "GPU indexed wind matches CPU: %s (max error %.8f)" % [test[0], error])
		check(rd.buffer_get_data(buffers[0]) == last_source, "GPU wind leaves the retained source pose unchanged: " + test[0])
	var actual_uv := rd.buffer_get_data(buffers[4]).to_float32_array()
	var correct_uv := true
	for i in indices.size():
		correct_uv = correct_uv and Vector2(actual_uv[(3 + i) * 2], actual_uv[(3 + i) * 2 + 1]).is_equal_approx(uv[2 + indices[i]])
	check(correct_uv and actual_uv[0] == -99.0, "wind expansion preserves indexed UVs and leaves other corner ranges untouched")
	print("GPU WIND: maximum vertex error %.8f" % maximum_error)
	for rid: RID in [set, frame_set, pipeline, shader]: rd.free_rid(rid)
	for rid in buffers: rd.free_rid(rid)
	rd.free()

func _render(vertices: PackedVector3Array, base: StandardMaterial3D, material: ShaderMaterial, transform: Transform3D) -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(640, 480)
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color(0.02, 0.02, 0.02)
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color.WHITE
	environment.environment.ambient_light_energy = 1.0
	viewport.add_child(environment)
	var camera := Camera3D.new()
	viewport.add_child(camera)
	camera.position = Vector3(2, 3, 15)
	camera.look_at(Vector3(2, 2, 2))
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 9.0
	var node := MultiMeshInstance3D.new()
	node.multimesh = MultiMesh.new()
	node.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	node.multimesh.use_colors = true
	node.multimesh.mesh = _mesh(vertices)
	node.multimesh.instance_count = 1
	node.multimesh.set_instance_transform(0, transform)
	node.multimesh.set_instance_color(0, Color(0.6, 0.6, 0.6))
	node.material_override = material
	viewport.add_child(node)
	for i in 5: await process_frame
	await RenderingServer.frame_post_draw
	var gpu := viewport.get_texture().get_image()
	node.multimesh.mesh = _mesh(ELTreeWind.vertices(vertices, transform, material))
	node.material_override = base
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	var cpu := viewport.get_texture().get_image()
	var difference := 0
	var visible := 0
	for y in gpu.get_height():
		for x in gpu.get_width():
			var a := gpu.get_pixel(x, y)
			var b := cpu.get_pixel(x, y)
			if a.g > 0.1: visible += 1
			if absf(a.g - b.g) > 0.03: difference += 1
	check(visible > 2000, "GPU wind shader draws the canopy")
	check(difference < 100, "raster and traced vertex deformation match (%d different pixels)" % difference)
	viewport.free()
