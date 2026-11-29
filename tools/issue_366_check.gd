extends SceneTree
## Player report #366 (both games): the army enchantments' cues on the creatures.
##
## 1. The first game's army enchantments (Jyhad, Immolation, Crystal Ball,
##    Blockade, Dominancy, Endurance and Strength of the Woods, Vitality,
##    Assault, Haste) played all their cues on the caster, as the second
##    game's did before #332. Both originals play the hero's glow from the
##    attach callback and the stat cues from the per-creature callback, which
##    only passes the creatures under that hero.
## 2. Fatal Disease played GreenFatalDesease on the caster; both originals
##    play nothing there and the disease at each creature it stops (first
##    game: the opponent's, second game: every creature).
## 3. A creature summoned while an army enchantment (or Fatal Disease) is in
##    play showed nothing: the originals run each enchantment's per-creature
##    callback for the newcomer, queued behind its placement as its summon
##    effect is, so the cues start with the summon effect at the figure that
##    is about to appear.
##
##   godot --headless --path game --script ../tools/issue_366_check.gd [-- --shots=<folder>]
##
## With --shots (and a window, not --headless) the arrival under Jyhad is
## saved as it plays. Needs the original games' files (user://profiles.json).
const Fixtures := preload("res://../tools/duel_fixtures.gd")
const Table := preload("res://src/duel/combat_sound_table.gd")

const ARMY := ["ENWO", "JYHD", "HAST", "VTLY", "DOMN", "ASLT", "IMML", "BLKD", "CRBL", "STWO"]

var fails := 0
var shots := ""

func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: fails += 1

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="): shots = arg.trim_prefix("--shots=")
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
	print("ISSUE 366: %d failure(s)" % fails)
	quit(fails)

# --- The rules: arrival cues -------------------------------------------------------

func _arrival_cues(profile: ELProfile, own: Array, other: Array) -> Array:
	var heroes := [{"health": 20, "mana": 40, "maximum": 20, "enchantments": own}, {"health": 20, "mana": 40, "maximum": 20, "enchantments": other}]
	var duel := Fixtures.build(profile, {"rng": 3, "heroes": heroes, "creatures": [{"card": "GROG", "owner": 1}]})
	if duel == null: return ["no position"]
	var cues: Array = []
	duel.event.connect(func(data: Dictionary) -> void:
		if data.kind == "aura_cue" and int(data.get("arrival", -1)) == int(data.target): cues.append(String(data.card)))
	if not duel.cast_free(0, "GROG", [], true): return ["no summon: " + duel.error]
	cues.sort()
	return cues

func _rules(profile: ELProfile) -> void:
	var game := profile.id
	var cues := _arrival_cues(profile, ["JYHD", "HAST"], ["FTDS", "STWO"])
	check(cues == ["FTDS", "HAST", "JYHD"], "%s rules: an arrival takes its own hero's Jyhad and Haste and the opponent's Fatal Disease, not the opponent's Strength of the Woods (%s)" % [game, str(cues)])
	cues = _arrival_cues(profile, ["FTDS", "JYHD", "JYHD"], [])
	var expected := ["FTDS", "JYHD", "JYHD"] if game == "el2" else ["JYHD", "JYHD"]
	check(cues == expected, "%s rules: one cue per Jyhad copy; its own hero's Fatal Disease %s (%s)" % [game, "too" if game == "el2" else "not", str(cues)])

# --- On screen -----------------------------------------------------------------

func _idle(view: Node) -> void:
	for i in 900:
		view.ai_clock = -1000.0
		await process_frame
		if not view._cast_busy() and not view._presentation_held() and view._hits_waiting.is_empty() and view._arrivals.is_empty() \
				and view._effect_cast.is_empty() and not view._shown_held() and not view.figures_turning(): return

func _seconds(view: Node, time: float) -> void:
	var until := Time.get_ticks_msec() + int(time * 1000.0)
	while Time.get_ticks_msec() < until:
		view.ai_clock = -1000.0
		await process_frame

func _creature(view: Node, side: int, toughness: int) -> int:
	var duel: ELDuel = view.duel
	var before: Array = duel.creatures.keys()
	duel.heroes[side].mana = maxi(int(duel.heroes[side].mana), 40)
	duel.cast_free(side, "GROG", [], false)
	await _idle(view)
	for id: int in duel.creatures:
		if before.has(id): continue
		var c: Dictionary = duel.creatures[id]
		c.base = [3, toughness]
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
		duel.heroes[side].enchantments.clear()
	await _idle(view)
	for i in 6:
		if duel.phase == ELDuel.Phase.ATTACK: break
		duel.end_phase()
		await _idle(view)
	return view

## Every effect requested from now on, with the figure ids it is bound to
## ("Target") and whether each of those figures was shown at that moment.
func _record(view: Node) -> Array:
	var seen := []
	view.effects.effect_requested.connect(func(effect: String, bindings: Dictionary) -> void:
		for figure: Variant in bindings.get("Target", []):
			for id: int in view.models:
				if view.models[id] == figure: seen.append({"effect": effect, "id": id, "shown": (figure as Node3D).visible}))
	return seen

func _at(seen: Array, id: int) -> Array:
	var out: Array = []
	for e: Dictionary in seen:
		if int(e.id) == id: out.append(String(e.effect))
	return out

func _windowed() -> bool:
	return not shots.is_empty() and DisplayServer.get_name() != "headless"

func _screen(edition: String) -> void:
	var view: Node = await _open(edition)
	if view == null: return
	var duel: ELDuel = view.duel
	var a := duel.attacker
	var mine: Array[int] = [await _creature(view, a, 6), await _creature(view, a, 6)]
	var theirs := await _creature(view, 1 - a, 6)
	var spells: Dictionary = view.profile.table("CombatSpells")
	# 1. Each army enchantment: the hero's glow on the hero, the stat cues on
	# each of its creatures, nothing on the other army.
	for card: String in ARMY:
		if not spells.has(card):
			print("SKIP: %s lacks %s" % [edition, card])
			continue
		var label := "%s screen: %s" % [edition, card]
		duel.heroes[a].mana = 40
		var seen := _record(view)
		var cast := duel.cast_free(a, card, [], true)
		await _idle(view)
		await _seconds(view, 0.3)
		check(cast, label + ": cast (%s)" % duel.error)
		var names: Array = Table.cast_effects(edition, card)
		var cues: Array = Table.AURA_EFFECTS.get(card, [])
		check(not cues.is_empty() and cues == names.slice(1), label + ": the per-creature cues are the cast's after the hero's %s (%s)" % [names[0] if not names.is_empty() else "?", str(cues)])
		check(_at(seen, a) == [names[0]], label + ": the hero shows only %s (%s)" % [names[0], str(_at(seen, a))])
		for id: int in mine:
			check(_at(seen, id) == cues, label + ": creature %d shows %s (%s)" % [id, str(cues), str(_at(seen, id))])
		check(_at(seen, theirs).is_empty(), label + ": the opponent's creature shows nothing (%s)" % str(_at(seen, theirs)))
		duel.heroes[a].enchantments.clear()
		for c: Dictionary in duel.creatures.values(): duel._refresh_stats(c)
		await _idle(view)
	# 2. Fatal Disease: nothing on the hero, the disease on each creature it stops.
	if spells.has("FTDS"):
		var label := "%s screen: Fatal Disease" % edition
		duel.heroes[a].mana = 40
		var seen := _record(view)
		check(duel.cast_free(a, "FTDS", [], true), label + ": cast (%s)" % duel.error)
		await _idle(view)
		await _seconds(view, 0.3)
		check(_at(seen, a).is_empty() and _at(seen, 1 - a).is_empty(), label + ": no hero shows it (%s, %s)" % [str(_at(seen, a)), str(_at(seen, 1 - a))])
		check(_at(seen, theirs) == ["GreenFatalDesease"], label + ": the opponent's creature shows GreenFatalDesease (%s)" % str(_at(seen, theirs)))
		var own := ["GreenFatalDesease"] if edition == "el2" else []
		for id: int in mine:
			check(_at(seen, id) == own, label + ": own creature %d shows %s (%s)" % [id, str(own), str(_at(seen, id))])
	# 3. A creature summoned under Jyhad (and in the second game under its
	# own hero's Fatal Disease): the cues start with its summon effect, at
	# the figure before it appears.
	if spells.has("JYHD"):
		var label := "%s screen: a creature summoned under Jyhad" % edition
		duel.heroes[a].mana = 40
		check(duel.cast_free(a, "JYHD", [], true), label + ": Jyhad is cast (%s)" % duel.error)
		await _idle(view)
		var before: Array = duel.creatures.keys()
		var seen := _record(view)
		duel.heroes[a].mana = 40
		check(duel.cast_free(a, "GROG", [], true), label + ": the goblin is summoned (%s)" % duel.error)
		var newcomer := -1
		for id: int in duel.creatures:
			if not before.has(id): newcomer = id
		var shot_taken := false
		for frame in 900:
			view.ai_clock = -1000.0
			await process_frame
			if _windowed() and not shot_taken and _at(seen, newcomer).has("PosAttack"):
				shot_taken = true
				var since := 0
				for at: int in [10, 40, 90]:
					while since < at:
						since += 1
						view.ai_clock = -1000.0
						await process_frame
					var path := shots.path_join("%s_jyhad_arrival_%d.png" % [edition, at])
					root.get_texture().get_image().save_png(path)
					print("SHOT: " + path)
			if frame > 60 and view._arrivals.is_empty() and view._effect_cast.is_empty() and not view._cast_busy(): break
		await _seconds(view, 0.3)
		var summon := String(Table.card_effects(view.profile, "GROG")[0])
		var expected := [summon, "PosAttack"]
		if edition == "el2" and spells.has("FTDS"): expected.append("GreenFatalDesease")
		check(_at(seen, newcomer) == expected, label + ": the newcomer shows %s (%s)" % [str(expected), str(_at(seen, newcomer))])
		var hidden := true
		for e: Dictionary in seen:
			if int(e.id) == newcomer and bool(e.shown): hidden = false
		check(hidden, label + ": the cues start with the summon effect, before the figure appears")
		check(_at(seen, a).is_empty(), label + ": the hero shows no Jyhad cue for it (%s)" % str(_at(seen, a)))
		check(newcomer >= 0 and view.models.has(newcomer) and view.models[newcomer].visible, label + ": the newcomer appears")
	view.queue_free()
	await process_frame
	await process_frame
