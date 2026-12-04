extends "res://../tools/world_map_cycle_performance_check.gd"
## Diagnostic companion: same native startup, route and windows, with the
## existing opt-in snapshot section counters. Inclusive nested stages must
## not be added together. Per-call timers perturb CPU cost; use the ordinary
## harness for matched frame-rate claims.
var _profile_window := false
var _collecting := false
var _stage_samples := {}
var _count_samples := {}
var _render_samples := {}
var _gpu_samples := {}

func _measure(sample: Dictionary, round_index: int) -> void:
	metadata.profiling = true
	metadata.base_harness_sha256 = FileAccess.get_sha256("res://../tools/world_map_cycle_performance_check.gd")
	metadata.profile_note = "wind_parameters/update_slot/surface/morph_blend are nested inside main stages; per-call timers add overhead. This profile is for attribution, not an unprofiled FPS comparison."
	pt._profile_snapshot = true
	_profile_window = true
	await super._measure(sample, round_index)
	_profile_window = false
	_collecting = false
	pt._profile_snapshot = false

func _frame(sample: Dictionary, route_time: float, advance := true) -> Array:
	var result := await super._frame(sample, route_time, advance)
	if _collecting:
		for key: String in pt.snapshot_profile_us:
			if not _stage_samples.has(key): _stage_samples[key] = []
			_stage_samples[key].append(pt.snapshot_profile_us[key])
		for key: String in pt.snapshot_profile_counts:
			if not _count_samples.has(key): _count_samples[key] = []
			_count_samples[key].append(pt.snapshot_profile_counts[key])
		var rendered: Dictionary = pt._effect.profile_report()
		for key: String in rendered:
			if not _render_samples.has(key): _render_samples[key] = []
			_render_samples[key].append(rendered[key])
		var device := RenderingServer.get_rendering_device()
		var starts := {}
		for i in device.get_captured_timestamps_count():
			var label := device.get_captured_timestamp_name(i)
			if not label.begins_with("PT "): continue
			var key := label.trim_suffix(" begin").trim_suffix(" end")
			var tick := device.get_captured_timestamp_gpu_time(i)
			if label.ends_with(" begin"): starts[key] = tick
			elif starts.has(key):
				if not _gpu_samples.has(key): _gpu_samples[key] = []
				_gpu_samples[key].append((tick - starts[key]) / 1000000.0)
	return result

func _counts() -> Dictionary:
	var result := super._counts()
	if _profile_window:
		if _collecting:
			result.snapshot_stage_us = {}
			result.snapshot_stage_counts = {}
			result.render_stage_us = {}
			result.render_stage_gpu_ms = {}
			result.render_stage_counts = {}
			for key: String in _stage_samples: result.snapshot_stage_us[key] = _stats(_stage_samples[key])
			for key: String in _count_samples: result.snapshot_stage_counts[key] = _stats(_count_samples[key])
			for key: String in _render_samples:
				if key == "dirty_slots": result.render_stage_counts[key] = _stats(_render_samples[key])
				else: result.render_stage_us[key] = _stats(_render_samples[key])
			for key: String in _gpu_samples: result.render_stage_gpu_ms[key] = _stats(_gpu_samples[key])
		else:
			_stage_samples.clear()
			_count_samples.clear()
			_render_samples.clear()
			_gpu_samples.clear()
		_collecting = not _collecting
	return result
