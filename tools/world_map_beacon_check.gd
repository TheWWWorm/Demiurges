extends SceneTree
## Installed-asset test of native beacon effects, including their map lifecycle.
## The original constructors pass IDs92/93/94/95 to the particle loader:
## Blue4be8d9, Green4be863, Red4be7ed, Black4be777. These bypass row.Effect.
## godot --headless --path game --script ../tools/world_map_beacon_check.gd
var failures: Array[String] = []
var checks := 0
func _initialize() -> void: _run.call_deferred()
func check(ok: bool, label: String) -> void:
	checks += 1
	print(("PASS: " if ok else "FAIL: ") + label)
	if not ok: failures.append(label)
func _run() -> void:
	var folder := "C:/Program Files (x86)/Steam/steamapps/common/Etherlords II"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--el2="): folder = arg.trim_prefix("--el2=")
	var profile := ELProfile.new()
	if not profile.mount("el2",folder): check(false,profile.error); quit(1); return
	var state := ELAdventureSession.new()
	state.map = ELAdventureMap.new()
	state.map.profile = profile
	state.map.width = 32
	state.map.height = 32
	state.map.terrain.resize(33*33)
	state.explored.resize(32*32)
	state.fog.console_reveal = 1
	var colours := ["Blue","Green","Red","Black"]
	for i in colours.size():
		state.objects[i+1] = {"uid":i+1,"name":"Beacon"+colours[i],"group":"additional_buildings","type":"building",
			"x":4+i*5,"y":8,"rotation":i*4,"node":{},"owner":0,"alive":true,"visible":true,"placed":true}
	var scene := ELAdventureScene.new()
	scene.map = state.map
	scene.set_process(false)
	root.add_child(scene)
	var effects := ELAdventureEffects.new()
	scene.add_child(effects)
	effects.build(profile,null,state)
	effects.set_process(false)
	check(effects.effects.size() == 4, "all four native beacon effects start at map creation")
	check(ELAdventureEffects.building_effect(profile,{"name":"BeaconGreen","group":"terrain_objects"}).is_empty(), "the beacon fallback is confined to additional buildings")
	for i in colours.size():
		var item: Dictionary = state.objects[i+1]
		var label: String = item.name
		var name := "shrine:%d" % int(item.uid)
		var row := ELSecondBuildings.definition(profile,item)
		check(not row.has("Effect") and not row.has("SpecEffect"), label + " exercises the shipped definition without a table effect")
		check(effects.effects.has(name), label + " has a live native particle emitter")
		if not effects.effects.has(name): continue
		var effect: Dictionary = effects.effects[name]
		check(effect.entry.file == colours[i]+"LightHouse.pfx" and effect.file.additive and effect.file.loop_end > 0, label + " uses its authored looping luminous file")
		var center := ELAdventureGrid.center(item,row)*ELAdventureTerrain.CELL
		check(effect.node.position.is_equal_approx(Vector3(center.x,0,-center.y)) and is_equal_approx(effect.node.rotation.y,-float(i)*PI/2), label + " uses its rotated footprint center and native orientation")
		check(not effect.optional and effect.node.get_parent() == effects, label + " remains an object effect when weather is disabled")
		effects._advance(name,1.0)
		effects.glow_sources(false,true)
		var glows: Array = effect.get("glows",[])
		check(not glows.is_empty() and glows.any(func(g: Array) -> bool: return g[0].y > 2.0 and (g[2] as Vector3).length_squared() > 0.0001), label + " actual lantern-height particles feed the shared light provider")
		var instance: int = effect.node.get_instance_id()
		item.used = true
		effects._sync_shrine(item)
		effects.set_enabled(false)
		effects._sync_shrine(item)
		check(effects.effects[name].node.get_instance_id() == instance and effects.effects[name].node.is_visible_in_tree(), label + " visits/weather/refreshes retain one emitter")
		item.visible = false
		effects._sync_shrine(item)
		check(not effects.effects.has(name), label + " hidden object releases its effect")
		item.visible = true
		state.fog.erase("console_reveal")
		state.explored.fill(0)
		effects._sync_shrine(item)
		check(not effects.effects.has(name), label + " unexplored fog does not reveal the effect")
		state.explored.fill(ELFog.bit(1))
		effects._sync_shrine(item)
		check(effects.effects.has(name), label + " remembered static object restores its original effect")
		item.alive = false
		effects._sync_shrine(item)
		check(not effects.effects.has(name), label + " removal stops the effect")
		item.alive = true
		state.fog.console_reveal = 1
		effects._sync_shrine(item)
	check(effects.effects.size() == 4 and effects.lights.is_empty() and effects._spec_lights.is_empty(), "beacons retain exactly four native emitters without invented fixed lamps")
	await process_frame
	scene.free()
	await process_frame
	if profile.metal_masks != null: profile.metal_masks.stop()
	print("World map beacons: %d checks, %d failures" % [checks,failures.size()])
	quit(0 if failures.is_empty() else 1)
