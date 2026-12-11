extends SceneTree
## Checks the spread refresh of traced tree sway (ELPathTracing._refresh_wind):
## every held group is re-posed once per WIND_REFRESH_SECONDS, each frame does
## only its share, and groups whose sway did not change send nothing.
## Run: godot --headless --path game --script ../tools/path_tracing_wind_refresh_check.gd

var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok: print("PASS: " + label)
	else:
		failures += 1
		print("FAIL: " + label)

func _initialize() -> void:
	var pt := ELPathTracing.new()
	var materials: Array[ShaderMaterial] = []
	var total := 0
	var largest := 0
	for i in 200:
		var material := ShaderMaterial.new()
		material.set_shader_parameter("tree_phase", Vector3(0.1, 0.2, 0.3))
		materials.append(material)
		var held := ELPathTracing.WindBatch.new()
		held.material = material
		held.vertices = 300 + (i % 7) * 400
		held.ids = PackedInt64Array(range(i * 10, i * 10 + i % 5 + 1))
		_trees(pt, held.ids)
		held.group = [i, i + 1, []]
		held.phase = Vector3.ZERO
		pt._wind_cycle.append(held)
		total += held.vertices * held.ids.size()
		largest = maxi(largest, held.vertices * held.ids.size())
	pt._wind_cycle_vertices = total
	var step := 1.0 / 60.0
	var refreshed := {}
	var worst := 0
	var frames := 0
	while refreshed.size() < 200 and frames < 600:
		var ops := []
		pt._refresh_wind(ops, step)
		var work := 0
		for op: Array in ops:
			if op[0] != "deform": check(false, "Only sway updates are sent")
			refreshed[op[1] / 10] = true
			work += pt._wind_cycle[op[1] / 10].vertices
		worst = maxi(worst, work)
		frames += 1
	var seconds := frames * step
	check(refreshed.size() == 200, "Every held group is re-posed within one cycle (%.2f s)" % seconds)
	check(seconds <= ELPathTracing.WIND_REFRESH_SECONDS + 0.1, "The cycle takes about WIND_REFRESH_SECONDS (%.2f s)" % seconds)
	var share := maxf(total * step / ELPathTracing.WIND_REFRESH_SECONDS, ELPathTracing.WIND_FLOOR_VERTICES)
	check(worst <= share + largest, "No frame re-poses more than its share plus one group (%d of %d vertices)" % [worst, total])
	# Unchanged sway sends nothing, however long it runs.
	var quiet := []
	for i in 300: pt._refresh_wind(quiet, step)
	check(quiet.is_empty(), "Groups whose sway did not change send no updates")
	# A long stall does not bank more than one full cycle of work.
	for material in materials: material.set_shader_parameter("tree_phase", Vector3(0.4, 0.5, 0.6))
	var burst := []
	pt._refresh_wind(burst, 30.0)
	check(burst.size() <= 600, "A stalled frame re-poses each tree at most once")
	_small_scene()
	pt.free()
	print("PT WIND REFRESH: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

## Slots as a full update of these trees left them.
func _trees(pt: ELPathTracing, ids: PackedInt64Array) -> void:
	for id in ids: pt._slots[id] = {"wind_parameters": ELPathTracing.NO_WIND, "wind_pose": [Vector3.ZERO, 1.0, Vector3.ZERO, Transform3D.IDENTITY]}

## A few trees (a duel's arena) stay current about every frame.
func _small_scene() -> void:
	var pt := ELPathTracing.new()
	var materials: Array[ShaderMaterial] = []
	for i in 6:
		var material := ShaderMaterial.new()
		material.set_shader_parameter("tree_phase", Vector3(1, 2, 3))
		materials.append(material)
		var held := ELPathTracing.WindBatch.new()
		held.material = material
		held.vertices = 400
		held.ids = PackedInt64Array([i * 2, i * 2 + 1])
		_trees(pt, held.ids)
		held.group = [i, i + 1, []]
		pt._wind_cycle.append(held)
		pt._wind_cycle_vertices += 800
	var ops := []
	pt._refresh_wind(ops, 1.0 / 60.0)
	check(ops.size() == 12, "A small scene re-poses all its trees in one frame (%d of 12)" % ops.size())
	pt.free()
