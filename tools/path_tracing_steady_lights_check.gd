extends SceneTree
## Godot 4.8 --headless --path game --script ../tools/path_tracing_steady_lights_check.gd -- --bench

class Effects extends ELAdventureEffects:
	var carried := []
	var fixed := []
	func glow_sources(figures_only := false, _objects_only := false, _frustum: Array[Plane] = [], _with_sources := false) -> Array:
		return carried if figures_only else fixed

class MapTracer extends ELPathTracing:
	var authored := []
	func _authored_lamps() -> Array:
		return authored

func _initialize() -> void:
	var tracer := MapTracer.new()
	var effects := Effects.new()
	tracer._adventure_effects.assign([effects])
	var success := _merge_cases() and _matches(tracer) and _map_records(tracer, effects) and _map_budget(tracer, effects)
	if OS.get_cmdline_user_args().has("--bench"):
		_bench_map(tracer, effects)
		for count in [0, 4, 16, 32, 64]:
			effects.carried.clear()
			for i in count:
				effects.carried.append([Vector3(i * 2, 1, 0), 0.4, Vector3.ONE * (0.25 + 0.001 * i), false, 1])
			tracer._figure_lights.clear()
			var frames := []
			for frame in 30:
				var sample := effects.carried.duplicate(true)
				for glow: Array in sample: glow[0].z = 0.01 * frame
				frames.append(sample)
			var times := []
			var records := PackedFloat32Array()
			for batch in 35:
				var start := Time.get_ticks_usec()
				for sample: Array in frames:
					effects.carried = sample
					records = tracer._effect_lights(1.0 / 60.0)
				if batch >= 4: times.append((Time.get_ticks_usec() - start) / 30.0)
			times.sort()
			print("%d carried lights, median us/frame %.2f, hash %d" % [count, times[15], hash(records)])
	effects.free()
	tracer.free()
	print("Steady light matching ", "PASS" if success else "FAIL")
	quit(0 if success else 1)

func _merge_cases() -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = 91571
	for spacing: float in [8.0, 0.6, 2.5, 6.25]:
		for mixed: bool in [false, true]:
			var samples := []
			for i in 256:
				var position := Vector3(i % 16 - 8, 0, i / 16 - 8) * spacing
				var colour := Vector3(rng.randf(), rng.randf(), rng.randf()) if mixed else Vector3.ONE
				samples.append([position, rng.randf(), colour, mixed and i % 4 == 0, int(mixed and i % 5 == 0), i])
			if not _same_merge(samples, 0.8 if mixed else ELGlowLights.MERGE): return false
	# Force a centre across a bucket boundary, then give a patch two
	# eligible lamps. Its first match in brightness order must still win.
	var large := []
	for i in 200: large.append([Vector3(-100 - i * 10, 0, -30), 0.5, Vector3.ONE * 3.0])
	for x in [-0.1, 2.0, 5.0, 3.0, 3.5]:
		large.append([Vector3(x, 0, -0.1), 0.5, Vector3.ONE * (220 - large.size()) * 0.1])
	if not _same_merge(large, 2.5): return false
	for reach in [0.0, 0.5, 2.5, 4.0, 12.0]:
		var random := []
		for i in 512:
			var at := Vector3(rng.randf_range(-48, 48), rng.randf_range(-5, 5), rng.randf_range(-48, 48))
			random.append([at, rng.randf(), Vector3.ONE * rng.randf(), i % 4 == 0, int(i % 7 == 0), i])
		if not _same_merge(random, reach): return false
	# A merge moves the first lamp close enough to absorb the next source.
	return _same_merge([[Vector3.ZERO, 0.1, Vector3.ONE], [Vector3.RIGHT * 2.5, 0.5, Vector3.ONE * 0.9],
		[Vector3.RIGHT * 3.5, 0.1, Vector3.ONE * 0.8], [Vector3.UP, 0.1, Vector3.ZERO]], ELGlowLights.MERGE)

func _same_merge(samples: Array, reach: float) -> bool:
	var before := var_to_bytes(samples)
	var expected := _reference_merge(samples, reach)
	var actual := ELGlowLights.merged(samples, reach)
	return before == var_to_bytes(samples) and var_to_bytes(actual) == var_to_bytes(expected)

# Original scalar search, including first-match ordering and float32 weights.
func _reference_merge(samples: Array, reach: float) -> Array:
	var ordered := samples.duplicate()
	ordered.sort_custom(func(a: Array, b: Array) -> bool: return a[2].length_squared() > b[2].length_squared())
	var result := []
	var weights := PackedFloat32Array()
	for source: Array in ordered:
		var colour: Vector3 = source[2]
		var weight := colour.x + colour.y + colour.z
		if weight <= 0.0 or maxf(colour.x, maxf(colour.y, colour.z)) <= 0.001: continue
		var distance := ELGlowLights.MERGE if ELGlowLights._steady(source) else reach
		var joined := false
		if not ELGlowLights._attached(source):
			for i in result.size():
				var lamp: Array = result[i]
				if lamp[0].distance_squared_to(source[0]) > distance * distance: continue
				if ELGlowLights._attached(lamp) or ELGlowLights._steady(lamp) != ELGlowLights._steady(source): continue
				lamp[0] = (lamp[0] * weights[i] + source[0] * weight) / (weights[i] + weight)
				lamp[1] = maxf(lamp[1], source[1])
				lamp[2] += colour
				weights[i] += weight
				joined = true
				break
		if not joined:
			result.append(source.duplicate())
			weights.append(weight)
	result.sort_custom(func(a: Array, b: Array) -> bool: return a[2].length_squared() > b[2].length_squared())
	return result

func _map_records(tracer: ELPathTracing, effects: Effects) -> bool:
	effects.fixed = [[Vector3.LEFT, 0.01, Vector3.RIGHT * 20.0], [Vector3.RIGHT * 10, 4.0, Vector3.UP * 0.5]]
	effects.carried = [[Vector3.UP, 0.25, Vector3.ONE, false, 1]]
	var first := tracer._effect_lights(0.0)
	if first.size() != 24 or first[0] != -1.0 or first[8] != 10.0 or first[16] != 0.0: return false
	if not is_equal_approx(first[3], 0.1) or first[11] != 3.0 or first[4] != ELPathTracing.GLOW_LIMIT: return false
	effects.fixed.clear()
	effects.carried[0][0] = Vector3.ONE
	var moved := tracer._effect_lights(0.016)
	if moved.slice(0, 16).to_byte_array() != first.slice(0, 16).to_byte_array() or moved[16] <= 0.0: return false
	if tracer._effect_lights(0.1).size() != 8: return false
	effects.carried.clear()
	return tracer._effect_lights(0.0).is_empty()

func _map_budget(tracer: MapTracer, effects: Effects) -> bool:
	var other := Effects.new()
	tracer._adventure_effects.assign([effects, other])
	for i in 64:
		effects.fixed.append([Vector3(i * 8, 0, 0), 0.3, Vector3.UP * 0.1])
	other.fixed.append([Vector3.LEFT, 0.5, Vector3.RIGHT * 0.1])
	var first := tracer._effect_lights(0.0)
	var ok := first.size() == 512 and first[0] != -1.0 and first.to_byte_array() == tracer._effect_lights(0.001).to_byte_array()
	var returned := tracer._effect_lights(0.001)
	returned[0] = -999.0
	ok = ok and first.to_byte_array() == tracer._effect_lights(0.001).to_byte_array()
	tracer._adventure_effects.reverse()
	var ordered := tracer._effect_lights(0.001)
	ok = ok and ordered[0] == -1.0 and ordered.slice(8) == first.slice(0, 504)
	tracer.authored.append([Vector3.DOWN, 0.1, Vector3.ONE, -5.0])
	var mixed := tracer._effect_lights(0.001)
	tracer.authored[0][0] = Vector3.FORWARD
	var moved := tracer._effect_lights(0.001)
	ok = ok and moved.size() == 512 and moved.slice(0, 504) == ordered.slice(0, 504) and mixed[505] == -1.0 and moved[506] == -1.0
	other.fixed[0][0] = Vector3.LEFT * 2
	ok = ok and tracer._effect_lights(0.1)[0] == -2.0 and tracer._effect_lights(0.001)[0] == -2.0
	effects.carried.append([Vector3.ONE, 0.25, Vector3.ONE, false, 1])
	var moving := tracer._effect_lights(0.001)
	effects.carried.clear()
	var fading := tracer._effect_lights(0.001)
	ok = ok and moving[0] == 1.0 and fading[0] == 1.0 and fading[4] < moving[4]
	tracer.authored.clear()
	tracer._adventure_effects.assign([effects])
	other.free()
	effects.fixed.clear()
	return ok and tracer._effect_lights(0.0).is_empty()

func _bench_map(tracer: MapTracer, effects: Effects) -> void:
	for count in [32, 64, 128]:
		effects.fixed.clear()
		for i in count:
			effects.fixed.append([Vector3(i * 8, 1, -8), 0.4, Vector3.ONE * (0.01 + 0.0001 * (i / 2))])
		_bench_fixed(tracer, count)
		if count == 128:
			for i in 16: tracer.authored.append([Vector3(i, 0, 0), 0.1, Vector3.ONE, -5.0])
			_bench_fixed(tracer, count)
			tracer.authored.clear()
	effects.fixed.clear()
	tracer._effect_lights(0.0)
	for test: Vector2 in [Vector2(256, 8), Vector2(256, 0.9), Vector2(1024, 8), Vector2(1024, 0.9)]:
		var count := int(test.x)
		var width := int(sqrt(count))
		var spacing := test.y
		for i in count:
			effects.fixed.append([Vector3(i % width, 1, i / width) * float(spacing), 0.4, Vector3.ONE * (0.01 + 0.0001 * (i / 2)), false, 0])
		var times := []
		var merge_times := []
		var hashes := PackedInt32Array()
		for i in 45:
			effects.fixed[i][0].x += 0.1
			var start := Time.get_ticks_usec()
			ELGlowLights.merged(effects.fixed)
			var merged := Time.get_ticks_usec() - start
			start = Time.get_ticks_usec()
			var records := tracer._frame_light_records(tracer._effect_lights(0.1))
			var elapsed := Time.get_ticks_usec() - start
			hashes.append(hash(records))
			if i >= 4:
				times.append(elapsed)
				merge_times.append(merged)
		times.sort()
		merge_times.sort()
		print("%d map patches, spacing %.1f, median refresh %d us, merge %d us, hash %d" % [count, spacing, times[20], merge_times[20], hash(hashes)])
		effects.fixed.clear()
	tracer._effect_lights(0.0)

func _bench_fixed(tracer: MapTracer, count: int) -> void:
	var warm := tracer._frame_light_records(tracer._effect_lights(0.0))
	var times := []
	var total := 0
	for i in 200:
		var start := Time.get_ticks_usec()
		var records := tracer._frame_light_records(tracer._effect_lights(1.0 / 60.0))
		var elapsed := Time.get_ticks_usec() - start
		total += elapsed
		times.append(elapsed)
		assert(records.to_byte_array() == warm.to_byte_array())
	times.sort()
	print("%d fixed glows + %d authored, median %d us/frame, mean %.2f including refresh, hash %d" % [count, tracer.authored.size(), times[100], total / 200.0, hash(warm)])

func _matches(tracer: ELPathTracing) -> bool:
	var held := []
	var lights := []
	var expected := []
	var first := [[Vector3.ZERO, 0.5, Vector3.ONE, -1.0]]
	var initial := tracer._steady_lights(first, held, 0.1, 0.2, 0.25)
	if initial != first or held != first: return false
	initial.clear()
	if held != first or first.is_empty(): return false
	var moved := [[Vector3(1.5, 0, 0), 0.5, Vector3.UP, -1.0]]
	if tracer._steady_lights(moved, held, 0.1, 0.2, 0.25).size() != 2: return false
	if not tracer._steady_lights([], held, 0.0, 0.2, 0.25).is_empty() or not held.is_empty(): return false
	var blend := 1.0 - exp(-0.1 / 0.2)
	var slow := 1.0 - exp(-0.1 / 0.25)
	for i in 32:
		var at := Vector3(i * 5, 0, 0)
		held.append([at, 0.1, Vector3.ONE, -5.0])
		held.append([at + Vector3.LEFT, 0.2, Vector3.UP, 5.0])
		held.append([at + Vector3.RIGHT, 0.3, Vector3.BACK, 5.0])
		lights.append([at, 0.4, Vector3.ONE, 5.0])
		expected.append([(at + Vector3.LEFT).lerp(at, blend), lerpf(0.2, 0.4, blend), Vector3.UP.lerp(Vector3.ONE, blend), 5.0])
	for i in 32:
		var at := Vector3(i * 5, 0, 0)
		expected.append([at, 0.1, Vector3.ONE.lerp(Vector3.ZERO, slow), -5.0])
		expected.append([at + Vector3.RIGHT, 0.3, Vector3.BACK.lerp(Vector3.ZERO, slow), 5.0])
	var result := tracer._steady_lights(lights, held, 0.1, 0.2, 0.25)
	return result == expected and held == expected
