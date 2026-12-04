extends "res://../tools/world_map_lighting_capture.gd"
## The same initialized, frozen catalog point: fresh PT context, after
## the catalog camera route, then reset at the identical pose. Reuses the
## capture harness's actual startup, settings, camera and source snapshots.
## --only=el1:maps/mission14 --target-point=point-07 --modes=pt
## --phases=day,evening,night --out=<folder>
var _opening_point := {}
var _residency_rows: Array[Dictionary] = []

func _map(sample: Dictionary) -> bool:
	if Array(modes) != ["pt"]:
		failures.append("The residency fixture requires --modes=pt")
		return false
	_opening_point.clear()
	var target_id := _arg("target-point", "point-05")
	var target := {}
	var route := []
	for point: Dictionary in sample.points:
		if point.id == target_id:
			target = point.duplicate(true)
			break
		route.append(point.duplicate(true))
	if target.is_empty():
		failures.append(sample.key + ": target point is absent: " + target_id)
		return false
	var ordered := []
	var fresh := target.duplicate(true)
	fresh.id = "fresh-" + target_id.replace("-", "")
	ordered.append(fresh)
	var opening := target.duplicate(true)
	opening.id = "route-opening"
	ordered.append(opening)
	ordered.append_array(route)
	for id: String in ["history-" + target_id.replace("-", ""), "reset-" + target_id.replace("-", "")]:
		var point := target.duplicate(true)
		point.id = id
		ordered.append(point)
	var fixture := sample.duplicate(true)
	fixture.points = ordered
	return await super._map(fixture)

func _focus(adventure: ELAdventureView, point: Dictionary) -> void:
	if _opening_point.is_empty():
		_opening_point = {"world_target": _v3(adventure.target),
			"camera": {"zoom": adventure.zoom, "yaw": adventure.yaw, "pitch": adventure.pitch}}
	if point.id == "route-opening":
		point.world_target = _opening_point.world_target
		point.camera = _opening_point.camera
	super._focus(adventure, point)
	if point.id.begins_with("fresh-") or point.id == "route-opening" or point.id.begins_with("reset-"):
		# Reset only after the target camera is in place: the opening camera
		# must not consume any layers in the fresh-point control.
		view.path_tracing.set_enabled(false)
		view.path_tracing.set_enabled(true)

func _save() -> void:
	if is_instance_valid(view) and is_instance_valid(view.campaign_view) and not report.get("captures", []).is_empty():
		var last: Dictionary = report.captures.back()
		if _residency_rows.is_empty() or _residency_rows.back().capture != last.id:
			# The base capture just awaited frame_post_draw and made this
			# image. Refresh its final persisted diagnostic now, without any
			# intervening process frame: the normal status cache is 2s old.
			view.path_tracing._update_limits()
			last.pt_limits = view.path_tracing.limits_report.duplicate(true)
			last.budget_sample = {"fresh": true, "method": "explicit_update_limits_after_frame_post_draw",
				"process_frame": Engine.get_process_frames(), "ticks_usec": Time.get_ticks_usec()}
			var state := _residency(view.path_tracing)
			state.capture = last.id
			state.camera = last.point_state
			state.budget_sample = last.budget_sample
			_residency_rows.append(state)
	report.residency_snapshots = _residency_rows
	report.residency_fixture_sha256 = FileAccess.get_sha256("res://../tools/path_tracing_map_residency_probe.gd")
	super._save()

func _residency(tracer: ELPathTracing) -> Dictionary:
	var texture_names := {}
	for profile: ELProfile in view.profiles.values():
		for name: String in profile._textures:
			var texture: Texture2D = profile._textures[name]
			if texture == null: continue
			var names: Array = texture_names.get(texture.get_instance_id(), [])
			names.append(profile.id + ":" + name)
			texture_names[texture.get_instance_id()] = names
	var active := {}
	for row: Array in tracer._static_entries: active[row[0]] = true
	for model: ELModel in tracer._models:
		if not is_instance_valid(model) or not model.is_visible_in_tree(): continue
		if tracer._region.has_area() and not tracer._region.has_point(Vector2(model.global_position.x, model.global_position.z)): continue
		for node: MeshInstance3D in model.parts.values():
			if node.is_visible_in_tree(): active[node.get_instance_id()] = true
	for id: int in tracer._slots:
		if id >= 0: continue
		var slot: Dictionary = tracer._slots[id]
		var wind: Array = slot.get("wind_pose", [])
		if wind.size() < 4: continue
		var root_at: Vector3 = (wind[3] as Transform3D) * (wind[2] as Vector3)
		if not tracer._region.has_area() or tracer._region.has_point(Vector2(root_at.x, root_at.z)): active[id] = true
	var active_layers := {}
	var retained_layers := {}
	var missing := []
	var active_slots := 0
	var requested_vertices := 0
	var requested_corners := 0
	for id: int in tracer._slots:
		var slot: Dictionary = tracer._slots[id]
		var data: Dictionary = tracer._mesh_data.get(slot.get("mesh"), {})
		requested_vertices += (data.get("vertex", PackedVector3Array()) as PackedVector3Array).size()
		requested_corners += (data.get("index", PackedInt32Array()) as PackedInt32Array).size()
		var seen := active.has(id)
		if seen: active_slots += 1
		for layer: int in slot.get("layers", []):
			if layer < 0: continue
			if seen: active_layers[layer] = true
			else: retained_layers[layer] = true
		var emitted := (int(slot.look.get("flags", 0)) & ELPathTracing.SURFACE_EMISSION) != 0
		var textures := [slot.look.get("texture"), slot.look.get("emission_texture") if emitted else slot.look.get("metal_texture")]
		for i in textures.size():
			var texture := textures[i] as Texture2D
			if texture == null or int(slot.layers[i]) >= 0: continue
			var owner := instance_from_id(id) as Node if id > 0 else null
			var model := owner.get_parent() as ELModel if owner != null else null
			missing.append({"slot": id, "active": seen, "role": "albedo" if i == 0 else ("emission" if emitted else "metal"),
				"texture_id": texture.get_instance_id(), "resource_path": texture.resource_path, "resource_name": texture.resource_name,
				"native_texture_aliases": texture_names.get(texture.get_instance_id(), []),
				"node": str(owner.get_path()) if owner != null and owner.is_inside_tree() else "wind-instance",
				"model": model.template if model != null else "", "part": owner.name if owner != null else "",
				"owner_class": owner.get_parent().get_class() if owner != null and owner.get_parent() != null else "",
				"ground": (int(slot.look.get("flags", 0)) & ELPathTracing.SURFACE_GROUND) != 0,
				"solid": bool(slot.look.get("solid", false)), "original_flags": slot.look.get("flags", 0),
				"flags": slot.flags, "known_alpha": tracer._layers.get([texture, bool(slot.look.get("solid", false)) if i == 0 else false], [-1, false])[1]})
	return {"limits": tracer.limits_report.duplicate(true), "slots_total": tracer._slots.size(), "active_slots": active_slots,
		"cpu_requested_geometry": {"slots": tracer._slots.size(), "vertices": requested_vertices, "corners": requested_corners,
			"note": "Unique live CPU slots; shared static mesh placements use one slot, wind instances each have a slot. Compared with the fresh render-thread accepted budget."},
		"retained_slots": tracer._slots.size() - active_slots, "active_layers": active_layers.size(),
		"retained_only_layers": retained_layers.keys().filter(func(layer: int) -> bool: return not active_layers.has(layer)).size(),
		"failed_texture_keys": tracer._layers.values().filter(func(entry: Array) -> bool: return entry[0] < 0).size(),
		"missing_material_bindings": missing, "held_models": tracer._held_models.size(), "static_instances": tracer._static_entries.size(),
		"trace_region": [tracer._region.position.x, tracer._region.position.y, tracer._region.size.x, tracer._region.size.y]}
