extends SceneTree
## Installed-asset regression for the first game's native map actor idle
## particles. Does not load a campaign or advance gameplay. In the original,
## a hero creates a mobile figure whose idle callback loads CreaturesPFX.
const ROOT := "C:/Program Files (x86)/Steam/steamapps/common/Etherlords"
var checks := 0
var failures := 0
var records: Array[Dictionary] = []

func _initialize() -> void: _run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	print(("PASS: " if ok else "FAIL: ") + message)
	if not ok: failures += 1

func _run() -> void:
	if OS.get_cmdline_user_args().has("--el2-catalog") or OS.get_cmdline_user_args().has("--el1-catalog"):
		await _catalog("el1" if OS.get_cmdline_user_args().has("--el1-catalog") else "el2")
		print("MAP ACTOR IDLE: %d checks, %d failures" % [checks, failures])
		quit(0 if failures == 0 else 1)
		return
	var profile := ELProfile.new()
	if not profile.mount("el1", ROOT):
		print("SKIP: EL1 installed assets unavailable: " + profile.error)
		quit(0)
		return
	for fixture: Array in [
		["FireWall", "ad216", "Creatures/SmRedMagmaWall00", ""],
		["Fire Elemental", "ad417", "Creatures/SmBlueElemental01", ""],
		["Chaot warrior", "he204", "Heroes/SmRedHeroMaleWarrior00", "Heroes/SmRedWarriorTransport00"]]:
		await _actor(profile, fixture)
	var second := ELProfile.new()
	if second.mount("el2", ROOT + " II"):
		await _gesture_glow(second, ["Konnar", "he204", "Heroes/Alpha\\smRedHeroMaleWarrior00", "Heroes/RedWarriorTransport00"])
		await _actor(second, ["Black Lord", "he722", "Heroes/Alpha\\BlackLord", ""])
		await _actor(second, ["Diamanda", "he716", "Heroes/Diamanda03", ""])
	else: print("SKIP: EL2 installed assets unavailable: " + second.error)
	print("MAP ACTOR IDLE: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

## #438: a hero's weapon glow went out while the hero gestured on the map
## (an idle variant, cspecial<n>), because only the idle clip had particles.
## The original loads CreaturesPFX/<model>/Special<n>.pfx for the variant,
## and each of them carries the glow.
func _gesture_glow(profile: ELProfile, fixture: Array) -> void:
	await _actor(profile, fixture)
	var label := str(fixture[0])
	var session := ELAdventureSession.new()
	var uid := 12
	session.objects[uid] = {"uid": uid, "alive": true, "type": "hero", "name": label, "visible": true}
	var world := ELAdventureScene.new()
	root.add_child(world)
	world.set_process(false)
	world.object_lights.set_process(false)
	var presentation := ELFirstMapPresentation.new()
	world.add_child(presentation)
	presentation.set_process(false)
	presentation.profile = profile
	presentation.state = session
	presentation.world = world
	presentation.second = true
	var effects := ELAdventureEffects.new()
	world.add_child(effects)
	presentation.effects = effects
	effects.profile = profile
	effects.weather_layer = Node3D.new()
	effects.add_child(effects.weather_layer)
	effects.set_process(false)
	var model := ELModel.new()
	world.add_child(model)
	check(model.build(profile, str(fixture[1]), str(fixture[2]), str(fixture[3])) and model.special_count() > 0, label + " has idle variants on the map")
	model.play("cidle")
	model.set_process(false)
	world.actors[uid] = model
	world.object_models[uid] = model
	presentation._connect_model(uid)
	var name := "actor_idle:%d" % uid
	for index in model.special_count():
		var clip := "cspecial%d" % (index + 1)
		check(model.play(clip), label + " plays " + clip)
		model.set_process(false)
		var effect: Dictionary = effects.effects.get(name, {})
		check(not effect.is_empty() and ELArchive.key(str(effect.entry.file)) == "creaturespfx/he204/special%d.pfx" % (index + 1), label + " " + clip + " runs its own particles")
		check(_glows(effects, name), label + "'s weapon still glows during " + clip)
	# The clip the map actually walks with, whatever its own name.
	var walk := ELAdventureScene.walk_clip(model)
	check(model.play(walk), label + " walks with " + walk)
	model.set_process(false)
	var moving: Dictionary = effects.effects.get(name, {})
	check(not moving.is_empty() and ELArchive.key(str(moving.entry.file)) == "creaturespfx/he204/walk.pfx" and _glows(effects, name), label + "'s weapon glows while walking (" + walk + ")")
	model.play("cidle")
	check(_glows(effects, name), label + "'s weapon glows again at rest")
	world.free()
	await process_frame

## Some frame of the effect lights the map.
func _glows(effects: ELAdventureEffects, name: String) -> bool:
	var effect: Dictionary = effects.effects.get(name, {})
	if effect.is_empty(): return false
	for frame in (effect.file as ELParticleFile).frames:
		effect.elapsed = float(frame) / ELParticleFile.FPS + 0.0001
		effect.frame = -1
		effects._advance(name, 0.0)
		for glow: Array in effects.glow_sources(true):
			if (glow[2] as Vector3).length_squared() > 0.000001: return true
	return false

func _catalog(edition: String) -> void:
	var folder := ProjectSettings.globalize_path("res://../build/map-light-source-audit")
	var inventory_name := edition + ("-inventory.raw.json" if edition == "el2" else "-inventory.json")
	var inventory: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join(inventory_name)))
	var wanted := {}
	# A plain-looking actor atlas can still carry a luminous native effect.
	# Start from all map-unit variants, never the luminous-texture shortlist.
	for variant: Dictionary in inventory.variants:
		if variant.get("unit", false): wanted[str(variant.get("id", variant.get("art_key", "")))] = true
	var profile := ELProfile.new()
	check(profile.mount(edition, ROOT + (" II" if edition == "el2" else "")), edition + " source profile mounts")
	if not profile.error.is_empty(): return
	var fixtures := {}
	var templates := {}
	var unbound := []
	for variant: Dictionary in inventory.variants:
		var identity := str(variant.get("id", variant.get("art_key", "")))
		if not wanted.has(identity): continue
		var model := str(variant.model).to_lower()
		var file := "creaturespfx/%s/idle.pfx" % model
		if not profile.archives.pfx.has(file):
			unbound.append({"variant": identity, "model": model, "definitions": variant.definitions})
			continue
		if not fixtures.has(model): fixtures[model] = [model, model, variant.texture, variant.secondary]
		if not templates.has(model): templates[model] = {"variants": [], "initial_placement_count": 0, "maps": []}
		templates[model].variants.append(identity)
		templates[model].initial_placement_count += int(variant.get("map_usage_count", variant.get("placed_instances", 0)))
		for map_id: String in variant.get("maps", []):
			if map_id not in templates[model].maps: templates[model].maps.append(map_id)
	for fixture: Array in fixtures.values(): await _actor(profile, fixture, edition == "el2")
	var report := {"scope": "Actual model and production candidate/provider/idle hook probe for every distinct native Idle template in all registry/map actor variants, irrespective of atlas brightness. Initial shipped-map usage is recorded separately. Corpse/static aliases without an actor Idle file remain explicitly unbound; no global texture-level inference.",
		"scope_mode": "all_unit_variants", "inventory": inventory_name,
		"distinct_models": fixtures.size(), "inventory_unit_variant_count": wanted.size(), "review_variant_count": wanted.size(), "unbound_variants": unbound, "templates": templates,
		"records": records, "checks": checks, "failures": failures}
	var file := FileAccess.open(folder.path_join(edition + "-unit-runtime-bindings.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t"))
	file.close()

func _actor(profile: ELProfile, fixture: Array, require_glow := true) -> void:
	var label := str(fixture[0])
	var session := ELAdventureSession.new()
	var uid := 11
	var item := {"uid": uid, "alive": true, "type": "monster", "name": label, "visible": true, "group": "np_heroes"}
	session.objects[uid] = item
	var world := ELAdventureScene.new()
	root.add_child(world)
	world.set_process(false)
	world.object_lights.set_process(false)
	var presentation := ELFirstMapPresentation.new()
	world.add_child(presentation)
	presentation.set_process(false)
	presentation.profile = profile
	presentation.state = session
	presentation.world = world
	presentation.second = profile.id == "el2"
	var effects := ELAdventureEffects.new()
	(world if presentation.second else presentation).add_child(effects)
	presentation.effects = effects
	effects.profile = profile
	effects.weather_layer = Node3D.new()
	effects.add_child(effects.weather_layer)
	effects.set_process(false)
	var model := ELModel.new()
	world.add_child(model)
	var built := model.build(profile, str(fixture[1]), str(fixture[2]), str(fixture[3]))
	check(built and model.has_clip("cidle"), label + " loads its original map model and idle clip")
	if not built:
		world.free()
		return
	model.play("cidle")
	model.set_process(false)
	world.actors[uid] = model
	world.object_models[uid] = model
	check(not presentation.second or item in presentation._second_objects(), label + " is eligible for the production actor hook")
	var providers := ELAdventureEffects.scene_providers(world)
	check(providers.size() == 1 and providers[0] == effects, label + " exposes exactly one effects provider to raster and PT")
	presentation._connect_model(uid)
	var name := "actor_idle:%d" % uid
	var expected := "creaturespfx/%s/idle.pfx" % fixture[1]
	var effect: Dictionary = effects.effects.get(name, {})
	check(not effect.is_empty() and ELArchive.key(str(effect.entry.file)) == expected and effect.get("anchor") == model,
		label + " starts its native idle particles on the live figure")
	var positive := false
	var glow_count := 0
	var best_frame := -1
	if not effect.is_empty():
		var source: ELParticleFile = effect.file
		if source.loop_end > 0 and source.frames > source.loop_end + 1 and model.clip_frames() > source.loop_end + 2:
			_actor_track(label, model, effects, name)
		var biggest := -1
		for frame in source.frames:
			var count: int = source.starts[frame + 1] - source.starts[frame]
			if count > biggest:
				biggest = count
				best_frame = frame
		effects._advance(name, float(best_frame) / ELParticleFile.FPS + 0.0001)
		var glows := effects.glow_sources(true)
		glow_count = glows.size()
		for glow: Array in glows:
			if (glow[2] as Vector3).length_squared() > 0.000001: positive = true
		# A mixed effect can have its most particles in a smoke-only phase.
		# Confirm an emitting phase exists instead of assuming count is light.
		if not positive:
			for frame in source.frames:
				effect.elapsed = float(frame) / ELParticleFile.FPS + 0.0001
				effects._advance(name, 0.0)
				glows = effects.glow_sources(true)
				for glow: Array in glows:
					if (glow[2] as Vector3).length_squared() > 0.000001: positive = true
				if positive:
					best_frame = frame
					glow_count = glows.size()
					break
	if require_glow: check(positive, label + " provides nonzero source light from an authored idle phase")
	records.append({"edition": profile.id, "model": fixture[1], "file": expected, "hook_bound": not effect.is_empty(),
		"provider_count": providers.size(), "frame": best_frame, "positive_glow": positive, "glow_sources": glow_count})
	presentation._connect_model(uid)
	check(model.animation_started.get_connections().size() == 1 and model.animation_looped.get_connections().size() == 1,
		label + " reconnecting does not duplicate animation callbacks")
	model.animation_started.emit("udeath")
	check(not effects.effects.has(name), label + " a clip without map particles stops them")
	model.animation_looped.emit("cidle")
	check(effects.effects.has(name), label + " the next idle round restarts its particles")
	# Each state loads its own file in place of the last (#438).
	for clip: String in ["cspecial1", "cwalk"]:
		var wanted := ELFirstMapPresentation.actor_clip_file(profile, str(fixture[1]), clip)
		model.animation_started.emit(clip)
		var running: Dictionary = effects.effects.get(name, {})
		if wanted.is_empty(): check(running.is_empty(), label + " %s without its own file stops the particles" % clip)
		else: check(not running.is_empty() and ELArchive.key(str(running.entry.file)) == ELArchive.key(wanted) and running.get("anchor") == model,
			label + " %s plays its own native particles on the figure" % clip)
	model.animation_started.emit("cidle")
	check(effects.effects.has(name) and ELArchive.key(str(effects.effects[name].entry.file)) == expected, label + " the idle clip brings the idle particles back")
	model.visible = false
	model.animation_looped.emit("cidle")
	check(not effects.effects.has(name), label + " a hidden figure cannot light the map")
	model.visible = true
	item.alive = false
	model.animation_looped.emit("cidle")
	check(not effects.effects.has(name), label + " a dead figure cannot retain idle particles")
	item.alive = true
	model.position = Vector3(10000, 0, 0)
	model.animation_looped.emit("cidle")
	check(not effects.effects.has(name), label + " an off-camera actor does not start particles")
	world.free()
	await process_frame

## A loop mark may lie inside a single pose track (#518). Follow each pose
## past it, including Black Lord's empty frames and Diamanda's held pose.
func _actor_track(label: String, model: ELModel, effects: ELAdventureEffects, name: String) -> void:
	var effect: Dictionary = effects.effects[name]
	var source: ELParticleFile = effect.file
	var late := 0
	var extra := 0
	var sampled := 0
	model.set_process(true)
	model.idle_specials = false
	model.speed = 1.5
	var delta := 1.0 / (model.fps * model.speed)
	for tick in model.clip_frames() - 2:
		model._process(delta)
		effects._advance(name, delta)
		if model.frame < source.loop_end: continue
		var at := mini(int(model.frame), source.frames - 1)
		if effect.frame != at: late += 1
		var count := source.starts[at + 1] - source.starts[at]
		extra = maxi(extra, absi(effect.node.multimesh.visible_instance_count - count))
		sampled += 1
	check(sampled > 0 and late == 0, "%s keeps its glow in step at 1.5× speed (%d of %d out of sync)" % [label, late, sampled])
	check(extra == 0, "%s draws only the current pose past the loop mark (maximum count error %d)" % [label, extra])
	model.set_process(false)
	model.speed = 1.0
	effect.elapsed = 0.0
