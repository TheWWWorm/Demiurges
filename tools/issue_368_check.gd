extends SceneTree
## Player report #368 (second game; the rule is shared by both).
##
## Annihilation destroys every creature and deals each hero the total power of
## the opposing side's creatures. When one side's creatures have no power, both
## originals leave the hero across from them alone: no RedAnihilation effect
## and no damage at all. The remake skipped only the effect and still dealt
## that hero 0 damage, so its figure flinched and showed a hurt number as if it
## had been hit. Now a side without power deals no damage.
##
##   godot --headless --path game --script ../tools/issue_368_check.gd
##   (add -- --shots=<dir> to save a frame of each screen check)
##
## Needs the original games' files (user://profiles.json). Nothing is saved.
const Fixtures := preload("res://../tools/duel_fixtures.gd")

var fails := 0
var shots := ""

func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: fails += 1

func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="): shots = arg.trim_prefix("--shots=")
	_run.call_deferred()

func _run() -> void:
	var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json")) if FileAccess.file_exists("user://profiles.json") else null
	if paths is not Dictionary:
		print("SKIP: no original game files configured (user://profiles.json)")
		quit(0)
		return
	for edition: String in ["el1", "el2"]:
		var profile := ELProfile.new()
		if not paths.has(edition) or not profile.mount(edition, str(paths[edition])):
			print("SKIP: %s files are not available" % edition)
			continue
		_rules(profile)
		await _screen(edition)
	print("ISSUE 368: %d failure(s)" % fails)
	quit(fails)

func _hero_events(events: Array[Dictionary], kind: String, side: int) -> Array:
	return events.filter(func(e: Dictionary) -> bool: return e.kind == kind and int(e.get("target", -1)) == side)

# --- Rules -------------------------------------------------------------------------

func _rules(profile: ELProfile) -> void:
	var game := profile.id
	var heroes := [{"health": 20, "mana": 40, "maximum": 20, "hand": ["ANHL"]}, {"health": 20, "mana": 40, "maximum": 20, "hand": ["ANHL"]}]
	# The caster's goblin has 3 power, the enemy's has none.
	var duel := Fixtures.build(profile, {"rng": 7, "heroes": heroes, "creatures": [
		{"card": "GROG", "owner": 0, "power": 3, "toughness": 3, "flags": []},
		{"card": "GROG", "owner": 1, "power": 0, "toughness": 2, "flags": []}]})
	if duel == null:
		check(false, game + " rules: the position restores")
		return
	var events: Array[Dictionary] = []
	duel.event.connect(func(data: Dictionary) -> void: events.append(data))
	var side := duel.active_side()
	var ok := duel.cast(duel.heroes[side].hand.find("ANHL"))
	check(ok, "%s rules: Annihilation is cast (%s)" % [game, duel.error])
	check(duel.creatures.is_empty(), "%s rules: both creatures are destroyed" % game)
	# Hero 1 faces side 0's 3-power goblin; hero 0 faces side 1's powerless one.
	var hit := 1
	var spared := 0
	check(int(duel.heroes[hit].health) == 17 and _hero_events(events, "damage", hit).size() == 1, "%s rules: the hero across from the 3-power goblin takes 3" % game)
	check(_hero_events(events, "annihilation_hero_cue", hit).size() == 1, "%s rules: that hero gets the RedAnihilation cue" % game)
	check(int(duel.heroes[spared].health) == 20, "%s rules: the hero across from the 0-power goblin keeps its health" % game)
	check(_hero_events(events, "damage", spared).is_empty(), "%s rules: that hero takes no damage event (%s)" % [game, str(_hero_events(events, "damage", spared))])
	check(_hero_events(events, "annihilation_hero_cue", spared).is_empty(), "%s rules: that hero gets no RedAnihilation cue" % game)

# --- On screen -----------------------------------------------------------------

func _idle(view: Node) -> void:
	for i in 900:
		view.ai_clock = -1000.0
		await process_frame
		if not view._cast_busy() and not view._presentation_held() and view._hits_waiting.is_empty() and view._arrivals.is_empty() \
				and view._effect_cast.is_empty() and not view._shown_held() and not view.figures_turning(): return

func _creature(view: Node, side: int, card: String, power: int, toughness: int) -> int:
	var duel: ELDuel = view.duel
	var before: Array = duel.creatures.keys()
	duel.heroes[side].mana = maxi(int(duel.heroes[side].mana), 40)
	duel.cast_free(side, card, [], false)
	await _idle(view)
	for id: int in duel.creatures:
		if before.has(id): continue
		var c: Dictionary = duel.creatures[id]
		c.base = [power, toughness]
		c.flags = []
		c.sick = false
		c.resting = false
		duel._refresh_stats(c)
		await _idle(view)
		return id
	return -1

func _open(edition: String) -> Node:
	var view: Node = load("res://scenes/duel.tscn").instantiate()
	view.demo = true
	root.add_child(view)
	await process_frame
	if not view.profiles.has(edition):
		print("SKIP: %s files could not be mounted" % edition)
		view.queue_free()
		await process_frame
		return null
	view._start(edition)
	await _idle(view)
	var duel: ELDuel = view.duel
	for id: int in duel.creatures.keys():
		duel.creatures.erase(id)
		view._remove_model(id)
	for side in 2:
		duel.heroes[side].health = 30
		duel.heroes[side].mana = 40
		duel.heroes[side].spec = "NONE"
	await _idle(view)
	for i in 6:
		if duel.phase == ELDuel.Phase.ATTACK: break
		duel.end_phase()
		await _idle(view)
	return view

func _close(view: Node) -> void:
	view.queue_free()
	await process_frame
	await process_frame

## The caster's 3-power goblin and the enemy's 0-power goblin are annihilated:
## only the enemy hero shows the effect and flinches.
func _screen(edition: String) -> void:
	var label := "%s screen: Annihilation with a powerless enemy army" % edition
	var view: Node = await _open(edition)
	if view == null: return
	var duel: ELDuel = view.duel
	if not view.profile.table("CombatCreatures").has("GROG"):
		print("SKIP: %s lacks the goblin" % edition)
		await _close(view)
		return
	var a := duel.attacker
	var mine := await _creature(view, a, "GROG", 3, 3)
	var theirs := await _creature(view, 1 - a, "GROG", 0, 2)
	if mine < 2 or theirs < 2:
		check(false, label + ": the goblins are summoned")
		await _close(view)
		return
	# Per hero: RedAnihilation effects at its figure and hurt clips it starts.
	var effects := {0: 0, 1: 0}
	var hurts := {0: 0, 1: 0}
	for side in 2:
		var model: Node3D = view.models[side]
		model.animation_started.connect(func(clip: String) -> void: if clip == "uhit": hurts[side] += 1)
		view.effects.effect_requested.connect(func(effect: String, bindings: Dictionary) -> void:
			if effect == "RedAnihilation" and (bindings.get("Target", []) as Array).has(model): effects[side] += 1)
	duel.heroes[a].mana = 40
	duel._give_card(a, "ANHL")
	var ok := duel.cast(duel.heroes[a].hand.find("ANHL"))
	check(ok, "%s: Annihilation is cast (%s)" % [label, duel.error])
	var shot := false
	for frame in 900:
		view.ai_clock = -1000.0
		await process_frame
		if not shot and not shots.is_empty() and hurts[1 - a] > 0:
			# A few frames into the enemy hero's flinch.
			for i in 8: await process_frame
			DirAccess.make_dir_recursive_absolute(shots)
			root.get_viewport().get_texture().get_image().save_png(shots.path_join("issue_368_%s.png" % edition))
			shot = true
		if frame > 240 and not view._cast_busy() and view._effect_cast.is_empty() and view._hits_waiting.is_empty(): break
	check(int(duel.heroes[1 - a].health) == 27 and int(duel.heroes[a].health) == 30, "%s: only the enemy hero loses health (%d/%d)" % [label, duel.heroes[a].health, duel.heroes[1 - a].health])
	check(effects[1 - a] == 1 and hurts[1 - a] >= 1, "%s: the enemy hero shows RedAnihilation and flinches (effects %d, hurt clips %d)" % [label, effects[1 - a], hurts[1 - a]])
	check(effects[a] == 0 and hurts[a] == 0, "%s: the caster shows neither the effect nor a hurt clip (effects %d, hurt clips %d)" % [label, effects[a], hurts[a]])
	await _close(view)
