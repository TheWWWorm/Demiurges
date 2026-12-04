extends SceneTree
## Live-source EXPAND layout/phase/lifetime regression, no installed assets.
## godot --headless --path game --script ../tools/path_tracing_expand_cache_check.gd
## Optional first-UV/BLAS check: omit --headless, use --rendering-method forward_plus
## --rendering-driver vulkan, and append -- --render.
var checks := 0
var failures := 0
var viewport: SubViewport
var gpu_done := false

func _initialize() -> void: _run.call_deferred()
func check(ok: bool, message: String) -> void:
	checks += 1
	print(("PASS: " if ok else "FAIL: ") + message)
	if not ok: failures += 1

func _wind(phase := Vector3(0.2, 0.7, 1.3)) -> PackedByteArray:
	return PackedFloat32Array([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, phase.x, phase.y, phase.z, 0]).to_byte_array()

func _slot(effect: ELPathTracing.Effect, id: int, index: int, corners := 3, uv := false) -> Dictionary:
	var slot := {"index": index, "vertex": effect._vertex_ranges.allocate(3), "vertices": 3,
		"corner": effect._corner_ranges.allocate(corners), "corners": corners, "normal": 0, "normals": 0,
		"uv": uv, "blas": RID(), "wind": _wind()}
	slot.first_index = slot.corner
	effect._slots[id] = slot
	effect._dirty.append(id)
	effect._dirty_ids[id] = true
	return slot

func _packet(effect: ELPathTracing.Effect) -> Dictionary:
	var packet := effect._expand_cached_data()
	# Headless tests acknowledge the selected upload without an RD. The
	# optional render check below exercises the actual _expand transition.
	effect._expand_bound_layout = packet.layout.serial
	return packet

func _arguments(packet: Dictionary, index: int) -> PackedByteArray:
	var data: PackedByteArray = packet.layout.bytes
	var lookup := int(data.decode_u32(0)) * 4 + index * 8
	var record := int(data.decode_u32(4)) * 4 + int(data.decode_u32(lookup)) * 96
	var phase := int(data.decode_u32(lookup + 4)) * 16
	var result := data.slice(record, record + 96)
	for i in 4: result.encode_u32(80 + i * 4, packet.phase_bytes.decode_u32(phase + i * 4))
	return result

func _worklist(effect: ELPathTracing.Effect, ids: Array) -> void:
	effect._dirty.clear()
	effect._dirty.append_array(ids)

func _layout_and_phase() -> void:
	var effect := ELPathTracing.Effect.new()
	var first := _slot(effect, -31, 4)
	_slot(effect, -32, 9, 66)
	_slot(effect, -33, 17, 129)
	var initial := _packet(effect)
	check(initial.layout.records == 3 and initial.layout.workgroups == 6, "partial64-corner groups cover every dirty slot exactly")
	var held: PackedByteArray = initial.layout.bytes
	var saved := held.duplicate()
	var old_phases: PackedByteArray = initial.phase_bytes
	var saved_phases := old_phases.duplicate()
	for phase in [Vector3(3, 4, 5), Vector3(0.2, 0.7, 1.3)]:
		effect._expand_push(first)
		effect._pose(-31, PackedByteArray(), _wind(phase))
		check(not first.has("expand_push") and not first.has("base_wind_phase"), "phase-only pose refreshes legacy push and fallback caches")
		var packet := _packet(effect)
		check(packet.cache_hit and not packet.upload_layout and packet.layout.serial == initial.layout.serial, "phase A/B/A retains layout and uploads only current phases")
		check(_arguments(packet, first.index).slice(16) == _wind(phase), "effective shader inputs contain the authoritative phase")
	check(held == saved and old_phases == saved_phases, "later frames never mutate earlier returned structural or phase bytes")
	effect._wind_members(PackedInt64Array([-31, -32]), 7, Vector3(9, 8, 7))
	effect._wind_phase(PackedInt64Array([-31]), 6, Vector3.ONE)
	check(first.wind_phase == Vector3(9, 8, 7), "stale membership generation cannot overwrite a live phase")
	effect._pose(-31, PackedByteArray(), _wind())
	var generic := _packet(effect)
	check(not first.has("wind_phase") and not first.has("wind_member_version") and generic.cache_hit, "generic pose removes the member override without discarding valid structure")
	check(_arguments(generic, first.index).slice(16) == _wind(), "removed override restores encoded generic phase")
	for at in [12, 52, 60]:
		var changed: PackedByteArray = first.wind.duplicate()
		changed.encode_float(at, changed.decode_float(at) + 0.25)
		effect._pose(-31, PackedByteArray(), changed)
		var packet := _packet(effect)
		check(not packet.cache_hit and _arguments(packet, first.index).slice(16) == changed, "transform/root/amplitude prefix changes rebuild exact records (byte%d)" % at)
	var full := _packet(effect)
	_worklist(effect, [-32, -31])
	var other := _packet(effect)
	_worklist(effect, [-31, -32, -33])
	var restored := _packet(effect)
	check(other.layout.serial != full.layout.serial and restored.cache_hit and restored.upload_layout and restored.layout.serial == full.layout.serial, "exact returning worklists reuse a cached layout and rebind its bytes")
	for ids in [[-31], [-32], [-33], [-31, -32], [-31, -33], [-32, -33]]: _worklist(effect, ids); _packet(effect)
	check(effect._expand_layouts.size() <= effect.EXPAND_LAYOUT_ENTRIES, "recurring animation worklists stay within the entry cap")
	effect._free_slot(-31)
	check(effect._expand_layouts.is_empty() and effect._expand_bound_layout == -1, "free invalidates layouts before an ID can be reused")
	var replacement := _slot(effect, -31, 4, 6, true)
	effect._wind_phase(PackedInt64Array([-31]), 7, Vector3.ONE)
	_worklist(effect, [-31])
	var fresh := _packet(effect)
	check(not replacement.has("wind_phase") and (_arguments(fresh, 4).decode_u32(12) & 0x80000000) != 0, "reused slot rejects old phases and retains its first-UV requirement")
	effect._clear_scene()
	check(effect._expand_layouts.is_empty() and effect._expand_layout_bytes == 0 and effect._expand_bound_layout == -1, "scene reset releases all layout payloads and bound identity")

func _byte_budget() -> void:
	var effect := ELPathTracing.Effect.new()
	for i in effect.SLOT_CAPACITY: _slot(effect, -10000 - i, i)
	var original := effect._dirty.duplicate()
	_packet(effect)
	effect._dirty.reverse()
	_packet(effect)
	_worklist(effect, original)
	var first: int = effect._dirty.pop_front()
	effect._dirty.append(first)
	_packet(effect)
	check(effect._expand_layout_bytes <= effect.EXPAND_BATCH_BYTES * 2 and effect._expand_layouts.size() < effect.EXPAND_LAYOUT_ENTRIES, "large real layouts hit the byte cap before the entry cap")
	effect._clear_scene()

func _counters() -> void:
	var effect := ELPathTracing.Effect.new()
	_slot(effect, -1, 0)
	_packet(effect)
	effect._pose(-1, PackedByteArray(), _wind(Vector3.ONE))
	check(effect._profile_work.is_empty(), "cache counters are inactive outside profiling")
	effect._profiling = true
	effect._pose(-1, PackedByteArray(), _wind(Vector3(2, 3, 4)))
	check(effect._profile_work.expand_phase_only_poses == 1 and not effect._profile_work.has("expand_invalidate_wind"), "phase-only diagnostic counts no structural invalidation")
	var changed := _wind()
	changed.encode_float(60, 0.4)
	effect._pose(-1, PackedByteArray(), changed)
	check(effect._profile_work.expand_invalidate_wind == 1 and effect._profile_work.expand_layout_evictions == 1, "structural reason and actual layout eviction are distinct counters")
	effect._define(["define", 777, 0, PackedByteArray(), PackedByteArray(), PackedByteArray()])
	effect._clear_scene()
	check(effect._profile_work.expand_invalidate_define == 1 and effect._profile_work.expand_invalidate_free == 1 and effect._profile_work.expand_invalidate_reset == 1, "definition/free/reset reasons include harmless empty-cache calls")

func _run() -> void:
	_layout_and_phase()
	_byte_budget()
	_counters()
	if OS.get_cmdline_user_args().has("--render"):
		_start_gpu()
		return
	_finish()

func _finish() -> void:
	if is_instance_valid(viewport): viewport.free()
	print("PT EXPAND CACHE: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

## Small integration seam: actual global RD, live shader/Effect._expand,
## first UV consumption, a generic phase-only frame, then normal release.
class UVProbe extends CompositorEffect:
	var owner
	var effect := ELPathTracing.Effect.new()
	var step := 0
	var serial := -1
	var uv := PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.ONE])
	func _init(test) -> void:
		owner = test
		effect_callback_type = EFFECT_CALLBACK_TYPE_POST_OPAQUE
	func _render_callback(_kind: int, _data: RenderData) -> void:
		if owner.gpu_done: return
		var rd := RenderingServer.get_rendering_device()
		if rd == null:
			owner.check(false, "render check requires a global RenderingDevice")
			owner.gpu_done = true
			owner._finish.call_deferred()
			return
		if step == 0:
			var code := RDShaderSource.new()
			code.source_compute = ELPathTraceShaders.EXPAND
			var spirv := rd.shader_compile_spirv_from_source(code)
			owner.check(spirv.compile_error_compute.is_empty(), "live batched EXPAND shader compiles")
			if not spirv.compile_error_compute.is_empty(): owner.gpu_done = true; owner._finish.call_deferred(); return
			effect._rd = rd
			effect._expand_shader = rd.shader_create_from_spirv(spirv)
			effect._expand_pipeline = rd.compute_pipeline_create(effect._expand_shader)
			effect._source = rd.storage_buffer_create(36)
			effect._source_uv = rd.storage_buffer_create(24)
			effect._indices = rd.storage_buffer_create(12)
			effect._corner_uv = rd.storage_buffer_create(24)
			effect._expand_batch_buffer = rd.storage_buffer_create(effect.EXPAND_BATCH_BYTES)
			effect._corners = rd.vertex_buffer_create(36, PackedByteArray(), RenderingDevice.BUFFER_CREATION_AS_STORAGE_BIT |
				RenderingDevice.BUFFER_CREATION_DEVICE_ADDRESS_BIT | RenderingDevice.BUFFER_CREATION_ACCELERATION_STRUCTURE_BUILD_INPUT_READ_ONLY_BIT)
			effect._define(["define", 1, 3, PackedInt32Array([0, 1, 2]).to_byte_array(), uv.to_byte_array(), PackedByteArray()])
			effect._pose(1, PackedVector3Array([Vector3.ZERO, Vector3.RIGHT, Vector3.BACK]).to_byte_array(), owner._wind())
		else:
			owner.check(rd.buffer_get_data(effect._corner_uv) == uv.to_byte_array(), "actual first-UV upload and later preservation match indexed input")
			if step == 1:
				owner.check(not effect._slots[1].uv and effect._expand_layouts.is_empty() and effect._expand_bound_layout == -1, "actual UV consumption invalidates the first-write record layout")
			if step == 3:
				owner.check(effect._expand_bound_layout == serial and effect._slots[1].posed, "generic phase-only expansion reuses structure and rebuilds its BLAS")
				effect._free_all()
				owner.check(not effect._expand_batch_buffer.is_valid() and effect._expand_layouts.is_empty(), "actual GPU release clears the batch buffer and cached layout payloads")
				owner.gpu_done = true
				owner._finish.call_deferred()
				return
			effect._pose(1, PackedByteArray(), owner._wind(Vector3(step, step + 1, step + 2)))
		effect._expand()
		if step == 1: serial = effect._expand_bound_layout
		step += 1

func _start_gpu() -> void:
	viewport = SubViewport.new()
	viewport.size = Vector2i(32, 32)
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var camera := Camera3D.new()
	viewport.add_child(camera)
	camera.position.z = 4
	camera.current = true
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	viewport.add_child(mesh)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	var compositor := Compositor.new()
	compositor.compositor_effects = [UVProbe.new(self)]
	environment.compositor = compositor
	viewport.add_child(environment)
	await create_timer(20).timeout
	if not gpu_done:
		gpu_done = true
		check(false, "global-RD UV regression completed within20 seconds")
		_finish()
