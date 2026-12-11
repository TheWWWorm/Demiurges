extends SceneTree
## #457: in the second game's interlude a script shows a disc of three cells
## round the White Lord's portal, yet the original shows the ground dimly lit
## far past it. In both original games, once any tile under a map object is in
## sight the mist over the object's whole footprint thins to the remembered
## ground's; the cliffs round the portal span most of the view. What stands on
## those tiles stays hidden. The remake left them black.
## Needs the second game's files:
##
##   godot --headless --path game --script ../tools/issue_457_check.gd -- \
##       --capture=unused.png --capture-after=99999
##
## (The game's own --capture flag keeps the front end closed.) The path-traced
## node lamps of the same report are in path_tracing_night_check.gd.

const PORTAL := Vector2i(40, 66)
## A cliff whose footprint (9 x 12 tiles from here) reaches into the disc.
const CLIFF := Rect2i(32, 58, 9, 12)

var failures := 0

func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: failures += 1

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var scene: Node = load("res://scenes/duel.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	for i in 5: await process_frame
	if not scene.profiles.has("el2"):
		print("SKIP: no second-game files")
		quit(0)
		return
	var campaign := ELCampaign.new()
	campaign.load_campaign(scene.profiles["el2"], "White")
	var row: Dictionary = campaign.scenarios[0].duplicate()
	row.campaign = "White"
	await scene._begin_campaign("el2", row, 1)
	var view: Node = scene.campaign_view
	if view == null:
		check(false, "the interlude opens")
		quit(1)
		return
	var state: ELAdventureSession = view.state
	var world: ELAdventureScene = view.world
	# No frame passes from here on, so the cutscene does not interfere.
	state.observations.clear()
	ELFog.hide_exploration(state)
	world.sync_fog()
	check(_level(world, PORTAL) == 255 and _level(world, CLIFF.position) == 255, "hiding the explored map darkens the portal and the cliff")
	state.observations["portal"] = [PORTAL.x, PORTAL.y, 3]
	ELFog.refresh(state)
	world.sync_fog()
	check(_level(world, PORTAL) == 0, "the disc itself is clear")
	var dim := true
	for y in range(CLIFF.position.y, CLIFF.end.y):
		for x in range(CLIFF.position.x, CLIFF.end.x):
			var point := Vector2i(x, y)
			if not ELFog.visible(state, 1, point) and _level(world, point) != ELAdventureScene.FOG_REMEMBERED: dim = false
	check(dim, "the mist thins over the whole footprint of a cliff in sight")
	check(not ELFog.explored(state, 1, CLIFF.position), "the tiles under it stay unexplored")
	# The gap between the footprints below the disc, dark in the original too.
	check(_level(world, Vector2i(41, 62)) == 255, "ground under no seen object stays black")
	check(world.fog_tiles() == world._fog_tiles, "a full rebuild of the mist agrees")
	var hidden: Dictionary = state.object(76)
	check(world._fog_presence.get(76) == false and _level(world, Vector2i(int(hidden.x), int(hidden.y))) == ELAdventureScene.FOG_REMEMBERED, "a stone on the thinned mist stays hidden")
	world.enable_fog(state)
	check(_level(world, CLIFF.position) == ELAdventureScene.FOG_REMEMBERED, "a rebuilt map scene keeps it")
	state.observations.clear()
	ELFog.refresh(state)
	world.sync_fog()
	check(_level(world, CLIFF.position) == ELAdventureScene.FOG_REMEMBERED, "it lasts when the disc is no longer in sight")
	ELFog.hide_exploration(state)
	world.sync_fog()
	check(_level(world, CLIFF.position) == 255 and world.fog_tiles() == world._fog_tiles, "hiding the explored map again darkens it")
	print("ISSUE 457: %d failure(s)" % failures)
	quit(0 if failures == 0 else 1)

func _level(world: ELAdventureScene, point: Vector2i) -> int:
	return world._fog_tiles[point.y * world.map.width + point.x]
