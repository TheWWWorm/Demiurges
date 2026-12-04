extends "world_map_cycle_performance_check.gd"
## Code-cost control, separate from the native-animation and weather runs.
## Random one-off idle variants depend on rendered frame cadence. Disable
## only that selection and restart current base animations; normal poses,
## wind, effects, camera movement and the live day/night clock keep running.

func _arg(name: String, fallback: String) -> String:
	if name == "map": fallback = "snow"
	elif name == "only": fallback = "off_day,held_twilight,live_twilight"
	return super._arg(name, fallback)

func _startup() -> Dictionary:
	var result: Dictionary = await super._startup()
	if result.status != "ready": return result
	var models: Array[ELModel] = []
	_collect_models(adventure.world, models)
	var census := []
	var restarted := 0
	var restarted_non_looping := []
	for model: ELModel in models:
		var base := model.base_clip()
		var was_playing := model.playing
		model.idle_specials = false
		model._special_waiting = false
		if was_playing and not base.is_empty():
			if not model.play(base):
				result.status = "controlled_idle_restart_failed"
				return result
			model._special_waiting = false
			restarted += 1
			if not base.begins_with("c"): restarted_non_looping.append([model.template, base])
		census.append([model.template, base, was_playing, model.get_meta("map_object", -1),
			_v3(model.global_position.snapped(Vector3.ONE * 0.0001))])
	census.sort_custom(func(a: Array, b: Array) -> bool: return JSON.stringify(a) < JSON.stringify(b))
	var base_script := (get_script() as GDScript).get_base_script() as GDScript
	metadata.controlled_idle_fixture = {
		"label": "controlled_base_animations", "natural_special_animation_claim": false,
		"model_count": models.size(), "restarted_base_animations": restarted,
		"restarted_non_looping": restarted_non_looping,
		"census": census, "census_sha256": JSON.stringify(census).sha256_text(),
		"base_harness": {"path": base_script.resource_path, "sha256": base_script.source_code.sha256_text()},
		"policy": "Only random idle_specials and queued idle variants are disabled; playing models restart their existing base clip. Normal base animation, wind, particle, camera and cycle clocks remain active. This isolates implementation cost; native special-animation runs remain separate evidence."
	}
	return result

func _collect_models(node: Node, result: Array[ELModel]) -> void:
	if node is ELModel: result.append(node as ELModel)
	for child: Node in node.get_children(): _collect_models(child, result)

func _counts() -> Dictionary:
	var result: Dictionary = super._counts()
	var models: Array[ELModel] = []
	_collect_models(adventure.world, models)
	var counts := {"models": models.size(), "playing": 0, "random_specials_enabled": 0, "specials_playing": 0, "specials_queued": 0}
	for model: ELModel in models:
		if model.playing: counts.playing += 1
		if model.idle_specials: counts.random_specials_enabled += 1
		if model._special: counts.specials_playing += 1
		if model._special_waiting: counts.specials_queued += 1
	result.controlled_idle = counts
	if counts.random_specials_enabled != 0 or counts.specials_playing != 0 or counts.specials_queued != 0:
		failures.append("Controlled idle fixture admitted a random special animation")
	return result
