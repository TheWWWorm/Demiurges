extends "world_map_cycle_performance_check.gd"
## Synthetic active-snow stress, not natural weather on Blue chapter 31.
## Keeps the base native startup, settings, route, warmup and timed loop.
## Initial comparison: --map=snow --only=live_twilight --seconds=10 --rounds=2.
## Longer --seconds/--rounds use the same loop and external OS memory sampler.

const SNOW_FILE := "TerrainPFX/SnowN.pfx"
const SNOW_PREFIX := "synthetic_active_snow:"
const SNOW_COLUMNS := 6
const SNOW_ROWS := 4
const SNOW_SPACING := 32.0
const SNOW_INITIAL_SECONDS := 12.0
const SNOW_COUNT := SNOW_COLUMNS * SNOW_ROWS

func _arg(name: String, fallback: String) -> String:
	if name == "map": fallback = "snow"
	elif name == "only": fallback = "live_twilight"
	return super._arg(name, fallback)

func _startup() -> Dictionary:
	var result: Dictionary = await super._startup()
	if result.status != "ready": return result
	var fx := adventure.effects as ELAdventureEffects
	var profile := adventure.state.map.profile as ELProfile
	var natural_optional := 0
	for effect: Dictionary in fx.effects.values():
		if effect.get("optional", false): natural_optional += 1
	var file := ELAdventureEffects.particle_file(profile, SNOW_FILE)
	if file == null or not file.error.is_empty() or file.frames < 1:
		result.status = "synthetic_snow_asset_unavailable"
		return result
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(profile.read("pfx", ELArchive.key(SNOW_FILE)))
	var entries := []
	for index in SNOW_COUNT:
		var column := index % SNOW_COLUMNS
		var row := floori(float(index) / SNOW_COLUMNS)
		var offset := Vector3(column - (SNOW_COLUMNS - 1) * 0.5, 0.0, row - (SNOW_ROWS - 1) * 0.5) * SNOW_SPACING
		var at: Vector3 = spec.centre + offset
		var name := SNOW_PREFIX + "%02d" % index
		# Native effect coordinates are x east, y north, z up. The authored
		# file supplies falling height; its origin stays at map ground level.
		var entry := {"file": SNOW_FILE, "x": at.x, "y": -at.z, "z": 0.0, "loops": -1}
		fx.start(name, entry, SNOW_INITIAL_SECONDS, true)
		entries.append({"name": name, "world_origin": _v3(Vector3(at.x, 0.0, at.z)), "entry": entry})
	var bounds := file.sprite_bounds()
	var base_script := (get_script() as GDScript).get_base_script() as GDScript
	metadata.active_snow_fixture = {
		"label": "synthetic_active_snow_stress", "natural_weather_claim": false,
		"native_optional_effects_before_injection": natural_optional,
		"particle_file": SNOW_FILE, "particle_sha256": hash.finish().hex_encode(),
		"patch_count": SNOW_COUNT, "columns": SNOW_COLUMNS, "rows": SNOW_ROWS,
		"spacing_world_units": SNOW_SPACING, "route_centre": _v3(spec.centre),
		"initial_elapsed_seconds": SNOW_INITIAL_SECONDS, "loops": -1,
		"authored_frames": file.frames, "authored_loop_start": file.loop_start, "authored_loop_end": file.loop_end,
		"authored_sprite_bounds": {"position": _v3(bounds.position), "size": _v3(bounds.size)},
		"base_harness": {"path": base_script.resource_path, "sha256": base_script.source_code.sha256_text()},
		"patches": entries,
		"clock_policy": "Production particle processing and elapsed clocks remain active, including camera-culled patches. No manual frame freezing or culling override.",
		"count_policy": "Actual optional/visible snow counts and elapsed clocks sampled only at base quality checkpoints and before/after timed windows. No extra per-frame diagnostics."
	}
	var counts := _snow_counts()
	metadata.active_snow_fixture.initial_counts = counts
	if int(counts.fixture_optional_effects) != SNOW_COUNT or not counts.provider_processing or not counts.weather_enabled:
		result.status = "synthetic_snow_setup_failed"
	return result

func _snow_counts() -> Dictionary:
	var fx := adventure.effects as ELAdventureEffects
	var result := {"fixture_effects": 0, "fixture_optional_effects": 0, "fixture_visible_optional_effects": 0,
		"fixture_visible_particle_instances": 0, "all_visible_optional_effects": 0,
		"elapsed_min": INF, "elapsed_max": -INF, "frame_min": 0x7fffffff, "frame_max": -1,
		"provider_processing": fx.is_processing(), "weather_enabled": fx.enabled}
	for name: String in fx.effects:
		var effect: Dictionary = fx.effects[name]
		var node := effect.node as MultiMeshInstance3D
		var visible := node.is_visible_in_tree()
		var optional: bool = effect.get("optional", false)
		if optional and visible: result.all_visible_optional_effects += 1
		if not name.begins_with(SNOW_PREFIX): continue
		result.fixture_effects += 1
		if optional: result.fixture_optional_effects += 1
		if optional and visible:
			result.fixture_visible_optional_effects += 1
			result.fixture_visible_particle_instances += maxi(0, node.multimesh.visible_instance_count)
		result.elapsed_min = minf(float(result.elapsed_min), float(effect.elapsed))
		result.elapsed_max = maxf(float(result.elapsed_max), float(effect.elapsed))
		result.frame_min = mini(int(result.frame_min), int(effect.frame))
		result.frame_max = maxi(int(result.frame_max), int(effect.frame))
	if int(result.fixture_effects) == 0:
		result.elapsed_min = null
		result.elapsed_max = null
		result.frame_min = null
		result.frame_max = null
	return result

func _counts() -> Dictionary:
	var result: Dictionary = super._counts()
	result.active_snow = _snow_counts()
	return result

func _measure(sample: Dictionary, round_index: int) -> void:
	var previous_count := records.size()
	await super._measure(sample, round_index)
	if records.size() == previous_count: return
	var row: Dictionary = records.back()
	var before: Dictionary = row.before.active_snow
	var after: Dictionary = row.after.active_snow
	if int(before.fixture_optional_effects) != SNOW_COUNT or int(after.fixture_optional_effects) != SNOW_COUNT:
		failures.append("Synthetic active snow: a native patch disappeared during " + sample.name)
	if int(before.fixture_visible_optional_effects) == 0 or int(after.fixture_visible_optional_effects) == 0 or int(before.fixture_visible_particle_instances) == 0 or int(after.fixture_visible_particle_instances) == 0:
		failures.append("Synthetic active snow: timed endpoints lack visible falling particles in " + sample.name)
	if before.elapsed_min == null or after.elapsed_min == null or float(after.elapsed_min) <= float(before.elapsed_min):
		failures.append("Synthetic active snow: particle clocks did not advance in " + sample.name)
