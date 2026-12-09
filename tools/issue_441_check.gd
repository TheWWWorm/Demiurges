extends SceneTree
## Player report #441 (second game): forts vanished in remembered fog. As in
## the first game (#390), the remake draws them dimmed like the other
## buildings but tells nothing of who holds them: the flag is down (even
## over the player's own fort) and the tooltip names no garrison. In sight
## again, the flag is up at once and the tooltip shows the defender.
## Requires the second game configured in user://profiles.json.
##
##   godot --path game --script ../tools/issue_441_check.gd
var fails := 0
func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: fails += 1

func frames(count: int) -> void:
	for i in count: await process_frame

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json")) if FileAccess.file_exists("user://profiles.json") else null
	var profile := ELProfile.new()
	if not (paths is Dictionary and paths.has("el2") and profile.mount("el2", str(paths.el2))):
		check(false, "Configure the second game in user://profiles.json")
		quit(1)
		return
	var settings := ELSettings.new()
	settings.use_edition("el2")
	var view := ELAdventureView.new()
	root.add_child(view)
	var built := view.build(profile, {"file_name": "e2mission11"}, settings, 1)
	check(built, "the Vitals map builds: %s" % view.error)
	if built:
		for hook: String in ["Hook_Wake", "Hook_OnStep"]: view.state.vm.bind(hook, func(_args: Array) -> Array: return [])
		if view._mission_fade != null: await view._mission_fade.tree_exited
		await frames(3)
		_forts(view)
	view.queue_free()
	await frames(2)
	print("FAILURES: %d" % fails)
	quit(1 if fails > 0 else 0)

func _forts(view: ELAdventureView) -> void:
	var state := view.state
	var scene: ELAdventureScene = view.world
	var player := 1
	var fort := {}
	var hero := {}
	for item: Dictionary in state.objects.values():
		if fort.is_empty() and item.get("type") == "fort" and item.get("alive", true): fort = item
		if hero.is_empty() and item.get("type") == "hero" and item.get("alive", false) and int(item.get("owner", -1)) == player: hero = item
	check(not fort.is_empty() and not hero.is_empty() and scene != null and scene.object_models.has(int(fort.get("uid", -1))), "the map has a fort figure and an own hero")
	if fort.is_empty() or hero.is_empty() or scene == null or not scene.object_models.has(int(fort.uid)): return
	var model: ELModel = scene.object_models[int(fort.uid)]
	check(model._animations != null and model._animations.has("utap"), "the fort figure has its flag clips")
	fort.owner = player
	fort.garrison = int(hero.uid)
	var mask := ELFog.bit(player)
	var size := state.map.width * state.map.height
	var seen := PackedByteArray()
	seen.resize(size)
	state.explored.fill(mask)
	# Remembered: drawn, dimmed, flag down, no garrison in the tooltip.
	state.fog.visible = seen
	scene.fog_object(fort, Vector2i(-1, -1), true)
	check(ELFog.object_state(state, player, fort) == ELFog.REMEMBERED, "the fort is only remembered")
	check(ELFog.shown(state, player, fort), "#441: a remembered fort stays drawn")
	check(model.visible, "#441: its figure is shown")
	check(not bool(model.get_meta("flag_up", true)), "#441: the own fort's flag is down while only remembered")
	var row := ELSecondMapTooltips.row_for(ELAdventureArt.new(state.map), fort)
	var tip := ELSecondMapTooltips.describe(state, fort, row)
	check(tip.get("labels", []).size() <= 1 and tip.get("picture", {}).get("kind", "") != "portrait", "#441: a remembered fort's tooltip names no garrison")
	# Taken out of sight: nothing changes.
	scene.update_object(fort)
	check(not bool(model.get_meta("flag_up", true)), "#441: an owner change out of sight shows nothing")
	# In sight: flag up at once, the defender in the tooltip.
	seen.fill(mask)
	state.fog.visible = seen
	scene.fog_object(fort, Vector2i(-1, -1), true)
	check(bool(model.get_meta("flag_up", false)) and model.clip == "cidleintap", "#441: in sight, the flag is up at once (%s)" % model.clip)
	tip = ELSecondMapTooltips.describe(state, fort, row)
	check(tip.get("picture", {}).get("kind", "") == "portrait", "#441: a fort in sight shows its defender again")
	# Out of sight again: lowered at once.
	seen.fill(0)
	state.fog.visible = seen
	scene.fog_object(fort, Vector2i(-1, -1), true)
	check(not bool(model.get_meta("flag_up", true)) and model.clip == "uuntap" and not model.playing, "#441: leaving sight, the flag is lowered at once (%s)" % model.clip)
	# Heroes and monsters still vanish in remembered fog.
	check(ELFog.dynamic(hero) and not ELFog.dynamic(fort), "heroes still fade out of remembered fog; forts do not")
