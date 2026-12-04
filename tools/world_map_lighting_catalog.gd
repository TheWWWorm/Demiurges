extends SceneTree
## CPU-only inventory of every installed native adventure-map file. No game
## session, map script, mesh, texture upload or renderer is instantiated.
## godot --headless --path game --script ../tools/world_map_lighting_catalog.gd --
##   --out=<catalog.json> [--el1-root=<installation>] [--el2-root=<installation>]

const ROOTS := {"el1": "C:/Program Files (x86)/Steam/steamapps/common/Etherlords",
	"el2": "C:/Program Files (x86)/Steam/steamapps/common/Etherlords II"}
const LABELS := {0: "green_land", 1: "snow_ice", 2: "red_faction_land", 3: "black_faction_land",
	4: "water", 5: "lava", 6: "bog", 7: "other"}
const SECTOR := 12
## Explicit evidence supplied by the independent current-material audits.
## Coordinates below are gameplay tile centers, not Grid.center corner space.
const PILOTS := {
	"el1:maps/mission10": [
		{"id": "pilot-fire-spirit", "tile": Vector2(3, 4), "reason": "Native Idle fire source ad417; preserve intrinsic emission and local illumination."},
		{"id": "pilot-destroyer-red", "tile": Vector2(14, 9), "reason": "Registered ad101 red reactor cores; compare lit chassis and source pixels."}],
	"el1:maps/mission12": [{"id": "pilot-destroyer-steel", "tile": Vector2(14, 20), "reason": "Ordinary ad101 A01 steel negative control; it must not emit."}],
	"el1:maps/mission13": [{"id": "pilot-flame-near-tree", "tile": Vector2(7, 56), "reason": "BigFFlame tebumami14 at world[15,0,-113], beside native-Magic BlackTree_13 at[17,0,-113]."}],
	"el1:maps/mission15": [{"id": "pilot-fire-wall", "tile": Vector2(40, 76), "reason": "Native Idle fire source ad216; distinguish the emissive wall from ordinary surroundings."}],
	"el1:maps/mission23": [{"id": "pilot-source-rocks", "tile": Vector2(24, 73), "reason": "BigSapphire tebumami2 at[49,0,-147] amid14 native-Magic receivers, including BlackTree_13 and BlackCrater_4."}],
	"el2:maps/e2mission11": [
		{"id": "pilot-beacon-wave", "tile": Vector2(57, 65.5), "reason": "BeaconGreen tebuad73 permanent709; animated slot14 water collar may retain daylight brightness."},
		{"id": "pilot-dock-wave", "tile": Vector2(67.5, 93.5), "reason": "Dock tebuad36 permanent712; inspect animated foam/wave collar at night."}],
	"el2:maps/e2mission12_52": [{"id": "pilot-green-shop", "tile": Vector2(82.5, 22.5), "reason": "CommonLab tebumash2 permanent59825 at[166,0,-46], beside12 painted receivers."}],
	"el2:maps/e2mission13": [{"id": "pilot-cyan-village", "tile": Vector2(87, 22), "reason": "BlackSettlement06 TELAMISE406 permanent5436 at[175,0,-45], with43 painted receivers and8 source samples nearby. Also inspect remembered fog."}],
	"el2:maps/e2mission14": [{"id": "pilot-frozen-mine-cluster", "tile": Vector2(89, 21), "reason": "Mine.FF tebumami10 permanent50540 at[179,0,-43], with58 painted receivers and15 source samples nearby; bounded lamp-pool case."}],
	"el2:maps/e2mission21": [
		{"id": "pilot-red-hero", "tile": Vector2(78, 7), "reason": "Main hero he708 permanent24612: native-Magic body/head/horn/pike/chains alongside ordinarily shaded mount."},
		{"id": "pilot-black-shop", "tile": Vector2(102.5, 48.5), "reason": "CommonLab tebumash2 permanent24682 at[206,0,-98], beside21 painted dark-rock/merchant receivers."}],
	"el2:maps/e2mission24_32": [{"id": "pilot-dungeon-sources", "tile": Vector2(85.5, 92.5), "reason": "Dungeon_cave_03 TEBUAD23 permanent9764 at[172,0,-186],10 source samples and18 painted receivers. Inspect bounded lamps and remembered fog."}],
	"el2:maps/e2mission31_41_51": [{"id": "pilot-cold-beacon-wave", "tile": Vector2(89, 23), "reason": "BeaconBlue tebuad72 permanent7348; cold-map animated foam/wave collar control."}]
}
var failures: Array[String] = []
var part_cache: Dictionary = {}
var source_index: Dictionary = {}
var appearances: Dictionary = {}
var output := ""

func _initialize() -> void: _run.call_deferred()

func _arg(name: String, fallback: String) -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--" + name + "="): return arg.split("=", true, 1)[1]
	return fallback

func _run() -> void:
	if DisplayServer.get_name() != "headless":
		printerr("This catalog is headless-only; it does not render captures.")
		quit(1)
		return
	output = _arg("out", ProjectSettings.globalize_path("res://../build/world-map-lighting/catalog.json"))
	for key: String in ELAdventureLightSources.PATCHES:
		var fields := key.split("/")
		var identity := fields[0] + "/" + fields[1] + "/" + fields[3]
		if not source_index.has(identity): source_index[identity] = []
		var patch: Dictionary = ELAdventureLightSources.PATCHES[key]
		source_index[identity].append({"key": key, "part": fields[2], "lamp": patch.get("lamp", true), "whole": patch.get("whole", false)})
	var report := {"schema_version": 1, "generated_utc": Time.get_datetime_string_from_system(true) + "Z",
		"method": "Installed .map XML and original FIG material headers only; scripts are catalogued but never executed. Candidate locations are selected deterministically from terrain components, ordinary walkable terrain and authored source/receiver clusters.",
		"coordinate_system": {"tile": "Gameplay tile-center coordinates (may be fractional for object footprint centers); X east, Y along native map rows.",
			"world_target": "[2*(tile.x+.5), map.surface_height(tile+Vector2(.5,.5)), -2*(tile.y+.5)]",
			"world_units_per_tile": ELAdventureTerrain.CELL, "native_effect_axes": "Native effect [x,y,z] is world [x,z,-y]; native effects already use two units per tile, unlike map object place x/y.",
			"camera": "Both editions use the current perspective camera, KEEP_HEIGHT. Apply target/zoom/yaw/pitch to ELAdventureView, then _clamp_target() and _update_camera(); keep the view-created camera/environment.",
			"map_id": "Installation-relative path without .map, lower-case; load_map(profile,id) accepts folders. Campaign lookup needs the ORIGINAL scenario.file_name, not this folder-qualified id."},
		"selection_policy": {"ordinary_target_count": "3 small / 4 medium-large maps; major landscape regions and explicit material-audit pilots can add points.",
			"required_landscape_region": "Every connected biome region >=8% of map cells and >=64 cells, plus the largest meaningful component of each biome totaling >=3% of cells. Meaningful means >=16 cells and >=0.5% of the map; meaningful lava/colorless components are included even below the3% biome threshold.",
			"source_special_cases": "One additional source/receiver or dense native-Magic cluster when fewer than six points are already selected. Explicit current-audit pilots remain mandatory. Close focuses within ten EL1 or six EL2 tiles are merged; these are conservative planning radii, not guaranteed pixel visibility.",
			"coverage_limit": "Topology/appearance sampling is not a claim that every tile or object will be visible. The renderer must record the actual clamped target, active scene, fog reveal and visible subjects."},
		"exclusions": {"custom_map_files": [], "generated_or_restored_maps": "Procedurally generated and remake-restored scenarios are outside the installed native .map denominator.",
			"runtime_changes": "No scripts, combat, chapter transitions, upgrades, ownership changes, summons or weather progression execute. All campaign script alternatives are retained for runtime selection.",
			"hidden_objects": "Hidden authored rows count in placement/appearance totals and hotspot inventory but do not influence ordinary initial-state focus scoring.",
			"source_hints": "A Magic FIG material or native PFX file is a visual-review hint, not proof of intrinsic emission or an active lamp."},
		"editions": {}, "maps": [], "appearances": {}, "failures": []}
	for edition: String in ROOTS:
		var profile := ELProfile.new()
		if not profile.mount(edition, _arg(edition + "-root", ROOTS[edition])):
			failures.append(edition + ": " + profile.error)
			continue
		var campaign_rows := _campaigns(profile)
		var single_rows := {}
		for entry: Dictionary in ELSingleScenario.maps(profile):
			single_rows[_map_id(str(entry.get("path", entry.id)))] = entry
		var found: Array = profile._files.keys()
		found.sort()
		var edition_result := {"installation_root": profile.root, "indexed_native_map_files": 0, "loaded_maps": 0,
			"authored_placements": 0, "points": 0, "campaign_scenario_options": 0, "maps": []}
		for file: String in found:
			if not file.ends_with(".map"): continue
			if file.begins_with("maps/custom/") or file in profile._custom_keys:
				report.exclusions.custom_map_files.append({"edition": edition, "path": file})
				continue
			edition_result.indexed_native_map_files += 1
			var map := ELAdventureMap.new()
			var id := file.trim_suffix(".map")
			if not map.load_map(profile, id):
				failures.append(edition + ":" + id + ": " + map.error)
				continue
			var record := _map(map, campaign_rows.get(id, []), single_rows.get(id, {}))
			report.maps.append(record)
			edition_result.loaded_maps += 1
			edition_result.authored_placements += map.objects.size()
			edition_result.points += record.points.size()
			edition_result.campaign_scenario_options += record.scenario_options.size()
			edition_result.maps.append(id)
			print("CATALOG_MAP " + JSON.stringify({"key": record.key, "size": record.size_tiles,
				"points": record.points.size(), "required_regions": record.region_coverage.required_count,
				"hotspots": record.hotspots.size()}))
		report.editions[edition] = edition_result
	report.appearances = appearances
	report.failures = failures
	var points := 0
	var placements := 0
	var indexed := 0
	for edition_result: Dictionary in report.editions.values(): indexed += int(edition_result.indexed_native_map_files)
	for record: Dictionary in report.maps:
		points += record.points.size()
		placements += record.authored_placements
	report.totals = {"native_map_files": indexed, "loaded_maps": report.maps.size(), "authored_placements": placements,
		"capture_points": points, "appearance_variants": appearances.size(), "excluded_custom_files": report.exclusions.custom_map_files.size()}
	report.source_sha256 = {}
	for path: String in ["res://../tools/world_map_lighting_catalog.gd", "res://src/content/adventure_map.gd", "res://src/content/adventure_art.gd", "res://src/render/adventure_view.gd", "res://src/render/adventure_light_sources.gd"]:
		report.source_sha256[path] = FileAccess.get_sha256(path)
	DirAccess.make_dir_recursive_absolute(output.get_base_dir())
	var stream := FileAccess.open(output, FileAccess.WRITE)
	if stream == null:
		printerr("Cannot write " + output)
		quit(1)
		return
	stream.store_string(JSON.stringify(report, "\t"))
	stream.close()
	print("CATALOG_COMPLETE " + JSON.stringify(report.totals) + " " + output)
	for error: String in failures: printerr(error)
	quit(0 if failures.is_empty() else 1)

func _map_id(id: String) -> String:
	var result := id.replace("\\", "/").to_lower().trim_suffix(".map")
	return result if result.contains("/") else "maps/" + result

func _campaigns(profile: ELProfile) -> Dictionary:
	var result := {}
	for name: String in ELCampaign.available(profile):
		var campaign := ELCampaign.new()
		if not campaign.load_campaign(profile, name):
			failures.append(profile.id + " campaign " + name + ": " + campaign.error)
			continue
		for scenario: Dictionary in campaign.scenarios:
			var id := _map_id(str(scenario.file_name))
			if not result.has(id): result[id] = []
			# The chapter UI adds this parent field to the authored row. It
			# activates ELSecondCampaign.for_chapter/start_chapter, including
			# PrevCampaign, and EL1 campaign progression in the actual view.
			var launch := scenario.duplicate(true)
			launch.campaign = name
			result[id].append({"campaign": name, "campaign_title": campaign.title, "scenario": launch,
				"authored_scenario": scenario.duplicate(true),
				"lookup_file_name": scenario.file_name, "lookup_script": scenario.get("script", "")})
	return result

func _camera(edition: String) -> Dictionary:
	var first := edition == "el1"
	var horizontal := ELAdventureView.FIRST_FOV_4_3 if first else ELAdventureView.SECOND_FOV_4_3
	return {"projection": "perspective", "keep_aspect": "keep_height", "zoom": ELAdventureView.FIRST_ZOOM if first else ELAdventureView.SECOND_ZOOM,
		"yaw": ELAdventureView.FIRST_YAW if first else ELAdventureView.SECOND_YAW,
		"pitch": ELAdventureView.FIRST_PITCH if first else ELAdventureView.SECOND_PITCH,
		"vertical_fov_degrees": rad_to_deg(2.0 * atan(tan(horizontal * 0.5) * 0.75)), "near": 1.0, "far": 800.0}

func _map(map: ELAdventureMap, options: Array, entry: Dictionary) -> Dictionary:
	var key := map.profile.id + ":" + map.id
	var scenario := {}
	var method := "fallback"
	if not options.is_empty():
		scenario = options[0].scenario.duplicate(true)
		method = "campaign_row_with_parent_as_chapter_ui"
	elif map.id == "tutorial/adventure/e2tutorial":
		scenario = {"file_name": "Tutorial/Adventure/e2tutorial", "script": "Tutorial/Adventure/e2tutorial", "player": "1", "tutorial": true}
		method = "native_tutorial_script"
	elif not entry.is_empty():
		scenario = ELSingleScenario.scenario(entry)
		method = "single_scenario_entry"
	else:
		scenario = {"file_name": map.id, "player": "1"}
	var title_key := str(scenario.get("header", entry.get("title", "")))
	var title := map.profile.text(title_key) if not title_key.is_empty() else map.title
	var camera := _camera(map.profile.id)
	var result := {"key": key, "edition": map.profile.id, "id": map.id, "title": title, "xml_title": map.title,
		"source_path": map.profile.file(map.id + ".map"), "source_sha256": FileAccess.get_sha256(map.profile.file(map.id + ".map")),
		"size_tiles": [map.width, map.height], "world_extents": {"min": [0, 0, -map.height * 2.0], "max": [map.width * 2.0, 0, 0]},
		"relief_present": not map.relief.is_empty(), "authored_placements": map.objects.size(), "hidden_placements": 0,
		"scenario_options": options, "load_scenario": scenario, "scenario_resolution": method,
		"scenario_warning": "This physical map is reused by multiple scripts; default capture covers only the first listed scenario." if options.size() > 1 else "",
		"camera_defaults": camera, "terrain_kinds": {}, "terrain_count_semantics": "terrain_kinds counts four corner samples per rendered cell (4*width*height); biome_totals counts one majority biome per cell. Colorless labels are authored static masks, before scripts change them.",
		"biome_totals": {}, "terrain_regions": [], "hotspots": [], "points": [], "unresolved_objects": []}
	var objects := {}
	var art := ELAdventureArt.new(map)
	var clusters := {}
	var starts := []
	for index in map.objects.size():
		var raw: Dictionary = map.objects[index]
		var item := raw.duplicate()
		item.uid = index
		item.visible = ELXml.child(item.node, "hidden").is_empty()
		item.type = "hero" if item.group == "heroes" else ("monster" if item.group == "np_heroes" else "object")
		item.alive = true
		objects[index] = item
		if not item.visible: result.hidden_placements += 1
		var shown := item.duplicate()
		shown.visible = true
		var definition := art.resolve(shown)
		if definition.is_empty() or not definition.has("model"):
			result.unresolved_objects.append({"index": index, "group": item.group, "name": item.name, "tile": [item.x, item.y]})
			continue
		var center := ELAdventureGrid.center(item, definition.get("row", {})) - Vector2.ONE * 0.5
		var appearance := _appearance(map.profile, definition)
		var appearance_record: Dictionary = appearances[appearance]
		appearance_record.placements += 1
		if not key in appearance_record.maps: appearance_record.maps.append(key)
		var source := {"index": index, "permanent_id": item.get("permanent_id", -1), "authored_id": item.get("id", -1),
			"group": item.group, "name": item.name, "owner": item.owner, "hidden": not item.visible,
			"origin_tile": [item.x, item.y], "tile": _v2(center), "appearance": appearance,
			"model": definition.model, "texture": definition.texture, "wave": definition.get("wave", ""),
			"hints": appearance_record.hints.duplicate(), "native_effect": "", "idle_effect": ""}
		var native := ELFirstMapPresentation.spec_effect(shown, definition.get("row", {})) if map.profile.id == "el1" else ELAdventureEffects.building_effect(map.profile, shown)
		if map.profile.id == "el1" and not native.is_empty(): native += ".pfx"
		if native.is_empty() and map.profile.id == "el2": native = ELAdventureEffects.spec_effect(map.profile, shown)
		var pfx: ELArchive = map.profile.archives.get("pfx")
		if not native.is_empty() and pfx != null and pfx.has(native):
			source.native_effect = native
			source.hints.append("native_effect")
		var idle := ("CreaturesPFX/" if definition.get("unit", false) else "BuildingsPFX/") + str(definition.model) + "/Idle.pfx"
		if pfx != null and pfx.has(idle):
			source.idle_effect = idle
			source.hints.append("native_idle_effect")
		if map.profile.id == "el2" and ELAdventureEffects.spec_light(map.profile, shown).a > 0:
			source.hints.append("authored_spec_lamp")
		var donor: bool = "registered_lamp" in source.hints or "builtin_lamp" in source.hints or "authored_spec_lamp" in source.hints
		source.confirmed_light_hint = donor
		var sector := Vector2i(floori(center.x / SECTOR), floori(center.y / SECTOR))
		var sector_key := "%d,%d" % [sector.x, sector.y]
		if not clusters.has(sector_key):
			clusters[sector_key] = {"id": "sector-" + sector_key.replace(",", "-"), "tile_sum": Vector2.ZERO, "source_sum": Vector2.ZERO,
				"object_count": 0, "visible_count": 0, "source_count": 0, "magic_receiver_count": 0, "effect_count": 0,
				"hidden_interesting_count": 0, "subjects": [], "all_subject_count": 0, "bounds_tiles": [sector.x * SECTOR, sector.y * SECTOR, SECTOR, SECTOR]}
		var cluster: Dictionary = clusters[sector_key]
		cluster.object_count += 1
		if item.visible:
			cluster.visible_count += 1
			cluster.tile_sum += center
			if donor:
				cluster.source_count += 1
				cluster.source_sum += center
			if "native_magic_receiver_hint" in source.hints: cluster.magic_receiver_count += 1
			if not source.native_effect.is_empty() or not source.idle_effect.is_empty(): cluster.effect_count += 1
		elif not source.hints.is_empty(): cluster.hidden_interesting_count += 1
		if not source.hints.is_empty():
			cluster.all_subject_count += 1
			cluster.subjects.append(source)
		if item.visible and item.owner == int(scenario.get("player", "1")):
			if (map.profile.id == "el1" and ELFirstScenario.is_castle(item)) or item.group == "heroes":
				starts.append({"tile": center, "role": "authored_start", "reasons": ["Player starting castle/hero location"], "subject": source,
					"priority": 2 if ELFirstScenario.is_castle(item) else 1})
	var grid := ELAdventureGrid.new()
	var grid_ok := grid.build(map, objects)
	result.gameplay_grid = {"built": grid_ok, "error": grid.error, "note": "Initial authored visibility; no scripts. Candidate terrain focuses prefer walkable non-object cells."}
	var terrain := _regions(map, grid if grid_ok else null)
	result.terrain_kinds = terrain.kind_counts
	result.biome_totals = terrain.biome_counts
	result.terrain_regions = terrain.regions
	var candidates := []
	starts.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.priority > b.priority)
	if not starts.is_empty(): candidates.append(starts[0])
	for region: Dictionary in terrain.regions:
		if not region.required: continue
		candidates.append({"tile": Vector2(region.representative_tile[0], region.representative_tile[1]), "role": "landscape_region",
			"reasons": ["Required " + region.biome + " component " + region.id], "region_id": region.id})
	for uv: Vector2 in [Vector2(.22, .22), Vector2(.78, .78), Vector2(.22, .78), Vector2(.78, .22), Vector2(.5, .5)]:
		var focus := _nearest_open(map, grid if grid_ok else null, uv * Vector2(map.width - 1, map.height - 1))
		candidates.append({"tile": focus, "role": "spatial_gameplay", "reasons": ["Ordinary gameplay focus spanning map extents"]})
	var points := []
	for pilot: Dictionary in PILOTS.get(key, []):
		_add_point(map, points, {"id": pilot.id, "tile": pilot.tile, "role": "material_audit_pilot", "reasons": [pilot.reason],
			"special_case": true, "mandatory_pilot": true}, camera)
	for candidate: Dictionary in candidates:
		if candidate.role == "spatial_gameplay": continue
		_add_point(map, points, candidate, camera)
	var ordinary_goal := 4 if maxi(map.width, map.height) >= 60 else 3
	while points.size() < ordinary_goal:
		var best := {}
		var distance := -1.0
		for candidate: Dictionary in candidates:
			if candidate.role != "spatial_gameplay": continue
			var gap := _gap(candidate.tile, points)
			if gap > distance:
				distance = gap
				best = candidate
		if best.is_empty() or distance < _merge_radius(map): break
		_add_point(map, points, best, camera)
	var hotspots := []
	for cluster: Dictionary in clusters.values():
		if cluster.all_subject_count == 0: continue
		cluster.tile = _v2(cluster.source_sum / cluster.source_count if cluster.source_count > 0 else cluster.tile_sum / maxi(1, cluster.visible_count))
		cluster.score = mini(5, cluster.source_count) * 12 + mini(10, cluster.magic_receiver_count) * 2 + mini(6, cluster.effect_count)
		if cluster.source_count > 0 and cluster.magic_receiver_count > 0: cluster.score += 45
		cluster.subjects.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.confirmed_light_hint) > int(b.confirmed_light_hint))
		# Keep all source placements, plus representative ordinary receivers.
		var kept := []
		var receivers := 0
		for subject: Dictionary in cluster.subjects:
			if subject.confirmed_light_hint or receivers < 6:
				kept.append(subject)
				if not subject.confirmed_light_hint: receivers += 1
		cluster.subjects = kept
		cluster.erase("tile_sum")
		cluster.erase("source_sum")
		hotspots.append(cluster)
	hotspots.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.score > b.score)
	var specials := 0
	for hotspot: Dictionary in hotspots:
		if specials >= 1 or points.size() >= 6: break
		if hotspot.visible_count == 0: continue
		var focus := Vector2(hotspot.tile[0], hotspot.tile[1])
		var reason := "Confirmed source with native-Magic receivers nearby" if hotspot.source_count > 0 and hotspot.magic_receiver_count > 0 else ("Source/effect hotspot" if hotspot.source_count > 0 or hotspot.effect_count > 0 else "Dense native-Magic ordinary receiver control")
		var added := _add_point(map, points, {"tile": focus, "role": "lighting_hotspot", "hotspot_id": hotspot.id,
			"reasons": [reason], "special_case": true}, camera)
		if added: specials += 1
	for region: Dictionary in result.terrain_regions:
		region.covered_by_points = []
		for point: Dictionary in points:
			if region.id in point.get("region_ids", []): region.covered_by_points.append(point.id)
	var required := 0
	var uncovered := []
	for region: Dictionary in result.terrain_regions:
		if region.required:
			required += 1
			if region.covered_by_points.is_empty(): uncovered.append(region.id)
	result.region_coverage = {"required_count": required, "uncovered_required_regions": uncovered}
	result.hotspots = hotspots
	result.points = points
	result.selection_exception = "More than six points retain separate required landscape components and/or explicit material-audit pilot subjects; no extra generic hotspot was added." if points.size() > 6 else ""
	return result

func _appearance(profile: ELProfile, definition: Dictionary) -> String:
	var model := ELArchive.key(str(definition.model))
	var key := JSON.stringify([profile.id, model, definition.texture, definition.get("secondary", ""), definition.get("wave", "")])
	if appearances.has(key): return key
	var parts := _parts(profile, model)
	var patches := []
	var hints := []
	var lamps := 0
	for texture: String in [definition.texture, definition.get("secondary", ""), definition.get("wave", "")]:
		var skin := ELArchive.key(texture).get_file().trim_suffix(".mmp")
		for patch: Dictionary in source_index.get(profile.id + "/" + model + "/" + skin, []):
			patches.append(patch)
			if patch.lamp: lamps += 1
	if not patches.is_empty(): hints.append("registered_emission")
	if lamps > 0: hints.append("registered_lamp")
	var builtin := false
	for part: Dictionary in parts:
		if not ELAdventureObjectLights.window_regions(profile.id, model, part.name, definition.texture).is_empty(): builtin = true
		if ELAdventureObjectLights.animated_source(model, part.name, definition.get("wave", "")): builtin = true
	if builtin: hints.append("builtin_lamp")
	var magic := 0
	for part: Dictionary in parts:
		if part.material_id == ELFigure.MATERIAL_MAGIC: magic += 1
	if magic > 0:
		hints.append("native_magic_material")
		if not definition.get("unit", false): hints.append("native_magic_receiver_hint")
	appearances[key] = {"edition": profile.id, "model": model, "texture": definition.texture,
		"secondary": definition.get("secondary", ""), "wave": definition.get("wave", ""), "unit": definition.get("unit", false),
		"native_parts": parts, "registry_patches": patches, "builtin_source_hint": builtin, "hints": hints, "placements": 0, "maps": []}
	return key

func _parts(profile: ELProfile, model: String) -> Array:
	var key := profile.id + "/" + model
	if part_cache.has(key): return part_cache[key]
	var parts := []
	var archive := ELArchive.from_bytes(profile.figure(model + ".mod"))
	if archive.error.is_empty():
		for link: Array in ELFigure.hierarchy(archive.read(model)):
			var name := str(link[0])
			var data := archive.read(name)
			if data.size() < 80 or data.slice(0, 3).get_string_from_ascii() != "FIG" or name in ELModel.EFFECT_ANCHORS: continue
			parts.append({"name": name, "material_id": data.decode_u32(32), "texture_slot": data.decode_u32(36),
				"triangle_count": data.decode_u32(16) / 3})
	part_cache[key] = parts
	return parts

func _biome(kind: int) -> int:
	match kind:
		16: return 4
		17: return 5
		19: return 6
	var color := ELAdventureArt.terrain_color(kind)
	return int({"Green": 0, "Blue": 1, "Red": 2, "Black": 3}.get(color, 7))

func _regions(map: ELAdventureMap, grid: ELAdventureGrid) -> Dictionary:
	var total := map.width * map.height
	var kinds := {}
	var biomes := {}
	var cells := PackedInt32Array()
	cells.resize(total)
	for y in map.height:
		for x in map.width:
			var votes := {}
			var grey := false
			for corner: Vector2i in [Vector2i(x, y), Vector2i(x + 1, y), Vector2i(x + 1, y + 1), Vector2i(x, y + 1)]:
				var raw := map.tile(corner.x, corner.y)
				var kind := raw & ~ELTileSet.GREY
				kinds[str(kind)] = int(kinds.get(str(kind), 0)) + 1
				var biome := _biome(kind)
				votes[biome] = int(votes.get(biome, 0)) + 1
				grey = grey or (raw & ELTileSet.GREY) != 0
			var best := -1
			var score := -1
			for biome: int in votes:
				if votes[biome] > score:
					best = biome
					score = votes[biome]
			if grey or map.colorless[y * map.width + x] > 0: best += 8
			cells[y * map.width + x] = best
			var label := str(LABELS.get(best % 8, "other")) + ("_colorless" if best >= 8 else "")
			biomes[label] = int(biomes.get(label, 0)) + 1
	var seen := PackedByteArray()
	seen.resize(total)
	var regions := []
	for start in total:
		if seen[start] != 0: continue
		var code := cells[start]
		var queue := PackedInt32Array([start])
		seen[start] = 1
		var at := 0
		var sum := Vector2.ZERO
		var low := Vector2i(map.width, map.height)
		var high := Vector2i.ZERO
		while at < queue.size():
			var index := queue[at]
			at += 1
			var cell := Vector2i(index % map.width, index / map.width)
			sum += Vector2(cell)
			low = low.min(cell)
			high = high.max(cell)
			for delta: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var next := cell + delta
				if next.x < 0 or next.y < 0 or next.x >= map.width or next.y >= map.height: continue
				var j := next.y * map.width + next.x
				if seen[j] != 0 or cells[j] != code: continue
				seen[j] = 1
				queue.append(j)
		var mean := sum / float(queue.size())
		var best := Vector2(queue[0] % map.width, queue[0] / map.width)
		var nearest := INF
		for index: int in queue:
			var cell := Vector2i(index % map.width, index / map.width)
			var distance := Vector2(cell).distance_squared_to(mean)
			if grid != null and grid.land.is_point_solid(cell): distance += total * 10
			if distance < nearest:
				nearest = distance
				best = Vector2(cell)
		var label := str(LABELS.get(code % 8, "other")) + ("_colorless" if code >= 8 else "")
		regions.append({"code": code, "biome": label, "cell_count": queue.size(), "fraction": float(queue.size()) / total,
			"bounds_tiles": [low.x, low.y, high.x - low.x + 1, high.y - low.y + 1], "representative_tile": _v2(best),
			"representative_walkable": grid != null and not grid.land.is_point_solid(Vector2i(best)), "required": queue.size() >= maxi(64, ceili(total * .08))})
	regions.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.cell_count > b.cell_count)
	var represented := {}
	for i in regions.size():
		var region: Dictionary = regions[i]
		region.id = "region-%03d" % i
		if not represented.has(region.code):
			var meaningful: bool = region.cell_count >= maxi(16, ceili(total * .005))
			if meaningful and (int(biomes[region.biome]) >= ceili(total * .03) or region.code % 8 == 5 or region.code >= 8): region.required = true
			represented[region.code] = true
	return {"kind_counts": kinds, "biome_counts": biomes, "regions": regions}

func _nearest_open(map: ELAdventureMap, grid: ELAdventureGrid, wanted: Vector2) -> Vector2:
	var best := wanted.round().clamp(Vector2.ZERO, Vector2(map.width - 1, map.height - 1))
	if grid == null: return best
	var distance := INF
	for y in range(maxi(0, int(best.y) - 12), mini(map.height, int(best.y) + 13)):
		for x in range(maxi(0, int(best.x) - 12), mini(map.width, int(best.x) + 13)):
			var cell := Vector2i(x, y)
			if grid.land.is_point_solid(cell): continue
			var gap := Vector2(cell).distance_squared_to(wanted)
			if gap < distance:
				distance = gap
				best = Vector2(cell)
	return best

func _gap(at: Vector2, points: Array) -> float:
	var distance := INF
	for point: Dictionary in points: distance = minf(distance, at.distance_to(Vector2(point.tile[0], point.tile[1])))
	return distance

func _add_point(map: ELAdventureMap, points: Array, candidate: Dictionary, camera: Dictionary) -> bool:
	var at: Vector2 = candidate.tile
	at = at.clamp(Vector2.ZERO, Vector2(map.width - 1, map.height - 1))
	# Half-tile centers match native footprints and avoid serialized float32
	# centroids accumulating a second half-cell or coordinate-rounding offset.
	at = (at * 2.0).round() * 0.5
	for point: Dictionary in points:
		if at.distance_to(Vector2(point.tile[0], point.tile[1])) >= _merge_radius(map): continue
		if candidate.get("mandatory_pilot", false): continue
		point.reasons.append_array(candidate.reasons)
		if candidate.has("region_id") and not candidate.region_id in point.region_ids: point.region_ids.append(candidate.region_id)
		if candidate.has("hotspot_id") and not candidate.hotspot_id in point.hotspot_ids: point.hotspot_ids.append(candidate.hotspot_id)
		return false
	var target := ELAdventureScene.world_position(at.x, at.y)
	target.y = map.surface_height(at + Vector2.ONE * .5)
	var point := {"id": candidate.get("id", "point-%02d" % (points.size() + 1)), "role": candidate.role, "reasons": candidate.reasons,
		"tile": _v2(at), "world_target": [target.x, target.y, target.z], "camera": camera.duplicate(),
		"region_ids": [candidate.region_id] if candidate.has("region_id") else [],
		"hotspot_ids": [candidate.hotspot_id] if candidate.has("hotspot_id") else [], "special_case": candidate.get("special_case", false),
		"mandatory_pilot": candidate.get("mandatory_pilot", false)}
	if candidate.has("subject"): point.subject = candidate.subject
	points.append(point)
	return true

func _v2(value: Vector2) -> Array: return [value.x, value.y]

func _merge_radius(map: ELAdventureMap) -> float: return 10.0 if map.profile.id == "el1" else 6.0
