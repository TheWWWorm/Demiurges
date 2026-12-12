extends SceneTree
## GPU cost of the production matte shader on the Autochess board.
## Run with Godot 4.8 --path game --rendering-method forward_plus --rendering-driver vulkan
## --disable-vsync --fixed-fps 60 --resolution 1280x800 --script ../tools/path_tracing_lamps_bench.gd
## Requires the mounted EL2 profile. Optional -- --out=DIR for matching frame captures.

class Fixture extends ELPathTracing:
	var lamps := PackedFloat32Array()

	func _effect_lights(_delta := 0.0) -> PackedFloat32Array:
		return lamps

	func arrange(count: int) -> void:
		lamps = PackedFloat32Array()
		for i in count:
			var angle := TAU * float(i % 8) / 8.0
			var radius := 2.0 + 1.6 * (i / 8)
			var p := Vector3(radius * cos(angle), 2.0, radius * sin(angle))
			lamps.append_array([p.x, p.y, p.z, -0.5, 2.5, 1.4, 0.7, 9.0])
		_effect.reset_history()

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var profile := ELProfile.new()
	var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json")) if FileAccess.file_exists("user://profiles.json") else null
	if not ELPathTracing.available() or paths is not Dictionary or not paths.has("el2") or not profile.mount("el2", str(paths.el2)):
		printerr("Needs hardware path tracing and the EL2 profile")
		quit(1)
		return
	var output := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="): output = arg.trim_prefix("--out=")
	if not output.is_empty(): DirAccess.make_dir_recursive_absolute(output)
	seed(777)
	var tracer := Fixture.new()
	root.add_child(tracer)
	var screen := ELAutochessScreen.new()
	root.add_child(screen)
	screen.path_tracing = tracer
	screen.build(profile, ELSettings.new().values)
	var game := ELAutochessMatch.new()
	game.auto_save = false
	game.begin(profile, 777, 'Gamma-200F "Tricker"', [], ["Wom"])
	game.paused = true
	screen.show_match(game, 0, null)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	for i in 30: await process_frame
	# Freeze the pose before driver compilation, which can span many frames.
	screen.process_mode = Node.PROCESS_MODE_DISABLED
	tracer.set_enabled(true)
	var deadline := Time.get_ticks_msec() + 60000
	while not tracer._committed and Time.get_ticks_msec() < deadline:
		if tracer._effect.state() == ELPathTracing.Effect.FAILED: break
		await process_frame
	if not tracer._committed:
		printerr("Tracing did not start")
		quit(1)
		return
	var rd := RenderingServer.get_rendering_device()
	for count in [0, 4, 16, 64]:
		tracer.arrange(count)
		for i in 90: await process_frame
		var times: Array[float] = []
		for i in 240:
			await process_frame
			var start := -1
			for j in rd.get_captured_timestamps_count():
				var label := rd.get_captured_timestamp_name(j)
				if label == "PT scene built": start = rd.get_captured_timestamp_gpu_time(j)
				if label == "PT traced" and start >= 0:
					times.append((rd.get_captured_timestamp_gpu_time(j) - start) / 1e6)
					break
		var status := {}
		RenderingServer.call_on_render_thread(func() -> void:
			status.count = tracer._effect._light_count
			status.size = tracer._effect._size
			if count == 0:
				var format := rd.texture_get_format(tracer._effect._albedo)
				status.layers = format.array_layers
				status.layer_bytes = Image.create(format.width, format.height, true, Image.FORMAT_RGBA8).get_data_size()
		)
		await RenderingServer.frame_post_draw
		if times.size() < 200 or status.get("count", -1) != count:
			printerr("Missing timestamps or incorrect lamp count: ", times.size(), " ", status)
			quit(1)
			return
		times.sort()
		if count == 0:
			var memory := tracer._effect.limits()
			print("LAMPS expansion jobs %d bytes of %d" % [memory.job_storage * 16,
				(memory.corner_capacity / 64 + tracer._effect.object_capacity) * 16])
			if memory.layer_storage != status.layers or status.layers > tracer._effect.layers:
				printerr("Unexpected texture allocation ", memory, status)
				quit(1)
				return
			print("LAMPS texture layers %d of %d, RGBA8 bytes with mips %d of %d" % [status.layers, tracer._effect.layers,
				status.layers * status.layer_bytes, tracer._effect.layers * status.layer_bytes])
			if memory.vertex_storage < memory.vertices or memory.corner_storage < memory.corners or memory.skipped != 0:
				printerr("Unexpected geometry allocation ", memory)
				quit(1)
				return
			print("LAMPS geometry inputs and UVs, bytes allocated %d of %d, vertices %d, corners %d" % [
				20 * memory.vertex_storage + 12 * memory.corner_storage, 20 * memory.vertex_capacity + 12 * memory.corner_capacity,
				memory.vertices, memory.corners])
		print("LAMPS %d %s trace_ms p25 %.4f median %.4f" % [count, status.size, times[times.size() / 4], times[times.size() / 2]])
		if not output.is_empty():
			await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			if image.save_png(output.path_join("lamps_%d.png" % count)) != OK:
				quit(1)
				return
	if not await _check_untracked_grid(tracer):
		printerr("Untracked lamps did not update their grid correctly")
		quit(1)
		return
	for fires in [64, 4]:
		tracer.arrange(64)
		if not await _check_reordering(tracer, fires):
			printerr("Lamp history did not follow reordered lights with ", fires, " fires")
			quit(1)
			return
	for move: bool in [false, true]:
		if not await _check_spell_end(tracer, move):
			printerr("Spell lighting lingered or unrelated lighting lost history")
			quit(1)
			return
	tracer.set_enabled(false)
	quit(0)

func _light_pixels(tracer: Fixture) -> PackedByteArray:
	var sample := {}
	RenderingServer.call_on_render_thread(func() -> void:
		sample.bytes = RenderingServer.get_rendering_device().texture_get_data(tracer._effect.image("light"), 0)
	)
	await RenderingServer.frame_post_draw
	return sample.bytes

# On the frozen board compare the red light above baseline before and
# after extinguishing an ordinary spell or moving it away from a steady
# torch. The latter keeps the same light count and the same history cap.
func _check_spell_end(tracer: Fixture, move: bool) -> bool:
	tracer.arrange(0)
	if move: tracer.lamps = PackedFloat32Array([0, 3, 0, 0.3, 0.25, 0.5, 0.1, 7])
	for i in 64: await process_frame
	var dark := await _light_pixels(tracer)
	tracer.lamps.append_array(PackedFloat32Array([0, 2, 0, -0.5, 4, 0.1, 0.1, 6]))
	for i in 48: await process_frame
	var lit := await _light_pixels(tracer)
	if move: tracer.lamps[8] = 24.0
	else: tracer.lamps = PackedFloat32Array()
	for i in 4: await process_frame
	var after := await _light_pixels(tracer)
	var peak := 0.0
	var residue := 0.0
	var changed := 0
	var steady := 0
	var kept := 0
	for at in range(0, dark.size(), 8 * 37):
		if dark.decode_half(at + 6) < 12 or lit.decode_half(at + 6) < 10: continue
		var base := dark.decode_half(at)
		var gain := lit.decode_half(at) - base
		if gain > 2.0:
			changed += 1
			peak += gain
			residue += after.decode_half(at) - base
		elif absf(gain) < 0.05:
			steady += 1
			if after.decode_half(at + 6) >= 10: kept += 1
	var fraction := residue / maxf(peak, 0.001)
	print("LAMPS spell %s after four frames, cells %d, remaining %.4f, steady %d of %d" % [
		"moved" if move else "ended", changed, fraction, kept, steady])
	return changed > 100 and absf(fraction) < 0.05 and steady > 100 and kept > 0.95 * steady

# Check actual grid dispatches outside the timed interval. The 64 ordinary
# spells use no colour history but still need correct spatial bounds.
func _check_untracked_grid(tracer: Fixture) -> bool:
	var sorts := []
	for stage in 4:
		match stage:
			1: tracer.lamps[4] = 0.1
			2: tracer.lamps[0] += 0.5
			3: tracer.lamps[7] = 6.0
		for i in 4: await process_frame
		RenderingServer.call_on_render_thread(func() -> void:
			sorts.append(tracer._effect._lamp_sorts)
		)
		await RenderingServer.frame_post_draw
	print("LAMPS grid dispatches before, recoloured, moved, shortened ", sorts)
	tracer.arrange(64)
	return not tracer._track_lamp_colour and sorts.size() == 4 and sorts[0] > 0 \
		and sorts[1] == sorts[0] and sorts[2] == sorts[1] + 1 and sorts[3] == sorts[2] + 1

# Negative reach on a spell selects the tracked flash path. Reverse the
# packet without changing any light, then actually exchange red and green.
func _check_reordering(tracer: Fixture, fires: int) -> bool:
	var reversed := PackedFloat32Array()
	for i in 64:
		var at := i * 8
		tracer.lamps[at + 4] = 2.0 if i % 2 == 0 else 0.0
		tracer.lamps[at + 5] = 0.0 if i % 2 == 0 else 1.0
		tracer.lamps[at + 6] = 0.0
		tracer.lamps[at + 7] = -9.0 if i < fires else 9.0
	for i in range(63, -1, -1):
		reversed.append_array(tracer.lamps.slice(i * 8, i * 8 + 8))
	for i in 32: await process_frame
	var settled := await _settled_cells(tracer)
	tracer.lamps = reversed
	for i in 4: await process_frame
	var reordered := await _settled_cells(tracer)
	for i in 64:
		var at := i * 8
		tracer.lamps[at + 4] = 2.0 if i % 2 == 0 else 0.0
		tracer.lamps[at + 5] = 0.0 if i % 2 == 0 else 1.0
	for i in 4: await process_frame
	var recoloured := await _settled_cells(tracer)
	var retained := 0
	var stale := 0
	for at: int in settled:
		if reordered.has(at): retained += 1
		if recoloured.has(at): stale += 1
	print("LAMPS %d fires, settled cells %d, retained after reorder %d, stale after colour change %d" % [fires, settled.size(), retained, stale])
	return settled.size() > 100 and retained > 0.95 * settled.size() and stale < 0.05 * settled.size()

func _settled_cells(tracer: Fixture) -> Dictionary:
	var sample := {}
	RenderingServer.call_on_render_thread(func() -> void:
		var rd := RenderingServer.get_rendering_device()
		sample.history = rd.texture_get_data(tracer._effect.image("light"), 0)
		sample.sun = rd.texture_get_data(tracer._effect.image("sun"), 0)
	)
	await RenderingServer.frame_post_draw
	var history: PackedByteArray = sample.history
	var sun: PackedByteArray = sample.sun
	var settled := {}
	# Subsample the RGBA16F textures outside the timing interval.
	for at in range(0, history.size(), 8 * 37):
		if sun.decode_half(at + 4) > 0.1 and history.decode_half(at + 6) >= 8.0: settled[at] = true
	return settled
