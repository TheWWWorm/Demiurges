extends SceneTree
## The compiled path-tracer helpers (native/el_path_trace.c) must give the
## same bytes as their GDScript references in ELPathTracing.
## Run: godot --headless --path game --script ../tools/path_tracing_native_check.gd

var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok: print("PASS: " + label)
	else:
		failures += 1
		print("FAIL: " + label)

func _initialize() -> void:
	check(ELPathTracing.NATIVE, "The el_path_trace library loads on this platform")
	var random := RandomNumberGenerator.new()
	random.seed = 7
	var same := true
	for case in 200:
		var count := random.randi_range(1, 900)
		var a := PackedVector3Array()
		var b := PackedVector3Array()
		for i in count:
			a.append(Vector3(random.randf_range(-50, 50), random.randf_range(-50, 50), random.randf_range(-50, 50)))
			b.append(Vector3(random.randf_range(-50, 50), random.randf_range(-50, 50), random.randf_range(-50, 50)))
		var weight := random.randf() if case > 1 else float(case)
		var reference := a.duplicate()
		for i in reference.size(): reference[i] = reference[i].lerp(b[i], weight)
		same = same and ELPathTracing.blend_positions(a, b, weight) == reference.to_byte_array()
	check(same, "blend matches Vector3.lerp byte for byte over 200 random frame pairs")
	if ELPathTracing.NATIVE:
		var empty: PackedByteArray = ClassDB.class_call_static(&"ELNativePathTrace", &"blend", PackedByteArray([1, 2, 3]), PackedByteArray([1, 2, 3]), 0.5)
		var mismatched: PackedByteArray = ClassDB.class_call_static(&"ELNativePathTrace", &"blend", PackedVector3Array([Vector3.ONE]).to_byte_array(), PackedByteArray(), 0.5)
		check(empty.is_empty() and mismatched.is_empty(), "blend refuses partial positions and mismatched frames")
		var big := PackedVector3Array()
		big.resize(160000)
		var t := Time.get_ticks_usec()
		for i in 10: ELPathTracing.blend_positions(big, big, 0.4)
		var native_ms := (Time.get_ticks_usec() - t) / 10000.0
		t = Time.get_ticks_usec()
		var copy := big.duplicate()
		for i in copy.size(): copy[i] = copy[i].lerp(big[i], 0.4)
		var script_ms := (Time.get_ticks_usec() - t) / 1000.0
		print("160k vertices: native %.2f ms, GDScript %.2f ms" % [native_ms, script_ms])
	print("PT NATIVE: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
