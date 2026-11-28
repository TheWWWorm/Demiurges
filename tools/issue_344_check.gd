extends SceneTree
## Player report #344 (both games): a combat specialisation the rules settle
## before the blow it changes lit up (the hero's specialisation effect, the
## play history and log line) while the figures were still closing in, so a
## kobold's or aviak's doubled blow was told before it was struck. Now:
## - the kobold and aviak masteries (RKBC, UAVC) are announced with the
##   doubled blow itself, as attacker and as blocker, also when the creature
##   strikes second;
## - the hornet mastery (GHRI) with the hornet's first strike it won;
## - the wall masteries (RWSW, UWAW) when the doomed attacker is destroyed
##   after the fight;
## and on screen the announcement shows no earlier than that blow's damage.
## The rolls themselves (and so the random sequence) are unchanged.
##
##   godot --headless --path game --script ../tools/issue_344_check.gd
##
## Needs the original games' files (user://profiles.json). Nothing is saved.
const Fixtures := preload("res://../tools/duel_fixtures.gd")

var fails := 0

func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: fails += 1

func _initialize() -> void:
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
	print("ISSUE 344: %d failure(s)" % fails)
	quit(fails)

# --- The rules' announcements -----------------------------------------------

func _cr(card: String, owner: int, power: int, toughness: int, flags: Array = []) -> Dictionary:
	return {"card": card, "owner": owner, "power": power, "toughness": toughness, "flags": flags, "enchantments": []}

func _rules(profile: ELProfile) -> void:
	# [code, hero, creatures, carrier id (whose blow carries it), what, expected damage on the struck creature]
	var cases := [
		["RKBC", 0, [_cr("KBEL", 0, 3, 9), _cr("GROG", 1, 1, 9, ["FS"])], 2, "an attacking kobold striking second", [3, 6]],
		["RKBC", 1, [_cr("GROG", 0, 1, 9), _cr("KBEL", 1, 3, 9)], 3, "a blocking kobold striking second", [2, 6]],
		["UAVC", 0, [_cr("AVEL", 0, 3, 9), _cr("GROG", 1, 1, 9, ["FS"])], 2, "an attacking aviak striking second", [3, 6]],
		["UAVC", 1, [_cr("GROG", 0, 1, 9), _cr("AVEL", 1, 3, 9)], 3, "a blocking aviak striking second", [2, 6]],
		["GHRI", 0, [_cr("MYHO", 0, 3, 1), _cr("GROG", 1, 3, 3, ["FS"])], 2, "a hornet taking the blocker's first strike", []],
		["GHRI", 1, [_cr("GROG", 0, 3, 3), _cr("MYHO", 1, 3, 1)], 3, "a blocking hornet striking first", []],
		["RWSW", 1, [_cr("GROG", 0, 1, 9), {"card": "WLBR", "owner": 1}], -1, "a stone wall dooming its attacker", []],
		["UWAW", 1, [_cr("GROG", 0, 1, 9, ["Fly"]), {"card": "WLAR", "owner": 1}], -1, "an air wall dooming its attacker", []],
	]
	for row: Array in cases:
		var code: String = row[0]
		var label := "%s %s: %s" % [profile.id, code, row[4]]
		if not profile.table("HeroesSpecs").has(code):
			print("SKIP: %s has no %s" % [profile.id, code])
			continue
		if (row[2] as Array).any(func(c: Dictionary) -> bool: return not profile.table("CombatCreatures").has(String(c.card))):
			print("SKIP: %s lacks a card of %s" % [profile.id, label])
			continue
		var fired := 0
		for seed in range(1, 41):
			var heroes := [{"health": 20, "mana": 0, "maximum": 20}, {"health": 20, "mana": 0, "maximum": 20}]
			heroes[int(row[1])].merge({"spec": code, "spec_level": 20, "luck": 3}, true)
			var duel := Fixtures.build(profile, {"rng": seed, "heroes": heroes, "creatures": row[2]})
			if duel == null:
				check(false, label + ": the position restores")
				break
			var events: Array[Dictionary] = []
			duel.event.connect(func(data: Dictionary) -> void: events.append(data))
			if not (duel.toggle_attack(2) and duel.end_phase() and duel.assign_block(3, 2) and duel.end_phase()):
				check(false, label + ": the attack and block are played (%s)" % duel.error)
				break
			var at := events.find_custom(func(e: Dictionary) -> bool: return e.kind == "spec")
			if at < 0: continue
			fired += 1
			if fired > 3: continue
			var spec_count := events.filter(func(e: Dictionary) -> bool: return e.kind == "spec").size()
			check(spec_count == 1, "%s (seed %d): one announcement (%d)" % [label, seed, spec_count])
			if int(row[3]) >= 2:
				var carrier := int(row[3])
				var first_blow := events.find_custom(func(e: Dictionary) -> bool: return e.kind == "strike" and int(e.from) == carrier)
				check(first_blow >= 0 and at == first_blow + 1, "%s (seed %d): announced with the creature's first blow (event %d, blow %d)" % [label, seed, at, first_blow])
				var damage: Array = row[5]
				if not damage.is_empty():
					var dealt := events.filter(func(e: Dictionary) -> bool: return e.kind == "damage" and int(e.target) == int(damage[0])).map(func(e: Dictionary) -> int: return int(e.amount))
					check(dealt.has(int(damage[1])), "%s (seed %d): that blow is the doubled one (%s)" % [label, seed, str(dealt)])
			else:
				var last_blow := -1
				for i in events.size():
					if events[i].kind == "strike": last_blow = i
				var doomed := events.find_custom(func(e: Dictionary) -> bool: return e.kind == "death" and int(e.get("target", e.get("id", -1))) == 2)
				check(at > last_blow and not duel.creatures.has(2), "%s (seed %d): announced after the fight's blows (event %d, last blow %d)" % [label, seed, at, last_blow])
				check(doomed < 0 or doomed > at, "%s (seed %d): announced before the doomed attacker's death is shown (event %d, death %d)" % [label, seed, at, doomed])
		check(fired > 0, label + ": the specialisation works in some of 40 runs (%d)" % fired)

# --- On screen ----------------------------------------------------------------

func _idle(view: Node) -> void:
	for i in 900:
		view.ai_clock = -1000.0
		await process_frame
		if not view._cast_busy() and not view._presentation_held() and view._hits_waiting.is_empty() and view._arrivals.is_empty() \
				and view._effect_cast.is_empty() and not view._shown_held() and not view.figures_turning(): return

func _creature(view: Node, side: int, card: String, power: int, toughness: int, flags: Array = []) -> int:
	var duel: ELDuel = view.duel
	var before: Array = duel.creatures.keys()
	duel.heroes[side].mana = maxi(int(duel.heroes[side].mana), 40)
	duel.cast_free(side, card, [], false)
	await _idle(view)
	for id: int in duel.creatures:
		if before.has(id): continue
		var c: Dictionary = duel.creatures[id]
		c.base = [power, toughness]
		c.flags = flags.duplicate()
		c.sick = false
		c.resting = false
		duel._refresh_stats(c)
		await _idle(view)
		return id
	return -1

func _spec_entries(view: Node) -> int:
	return view.battle_history.entries.filter(func(e: Dictionary) -> bool: return e.kind == "spec").size() if view.battle_history != null else 0

func _screen(edition: String) -> void:
	# The kobold strikes second, as attacker (against a first striker) and as blocker.
	for blocking: bool in [false, true]:
		await _screen_case(edition, blocking)

func _screen_case(edition: String, blocking: bool) -> void:
	var label := "%s screen: %s kobold striking second" % [edition, "a blocking" if blocking else "an attacking"]
	var view: Node = load("res://scenes/duel.tscn").instantiate()
	view.demo = true
	root.add_child(view)
	await process_frame
	if not view.profiles.has(edition):
		print("SKIP: %s files could not be mounted" % edition)
		view.queue_free()
		await process_frame
		return
	view._start(edition)
	await _idle(view)
	var duel: ELDuel = view.duel
	if not view.profile.table("CombatCreatures").has("KBEL") or not view.profile.table("CombatCreatures").has("GROG"):
		print("SKIP: %s lacks the kobold or the goblin" % edition)
		view.queue_free()
		await process_frame
		return
	for id: int in duel.creatures.keys():
		duel.creatures.erase(id)
		view._remove_model(id)
	for side in 2:
		duel.heroes[side].health = 30
		duel.heroes[side].mana = 40
	await _idle(view)
	for i in 6:
		if duel.phase == ELDuel.Phase.ATTACK: break
		duel.end_phase()
		await _idle(view)
	var a := duel.attacker
	var holder := 1 - a if blocking else a
	duel.heroes[holder].spec = "RKBC"
	duel.heroes[holder].spec_level = 20
	duel.heroes[holder].luck = 3
	duel.heroes[1 - holder].spec = "NONE"
	var kobold := await _creature(view, holder, "KBEL", 3, 9)
	var other := await _creature(view, 1 - holder, "GROG", 1, 9, [] if blocking else ["FS"])
	var attacking := other if blocking else kobold
	var blocker := kobold if blocking else other
	if kobold < 2 or other < 2 or not duel.toggle_attack(attacking):
		check(false, "%s: the attack is declared (%s)" % [label, duel.error])
		view.queue_free()
		await process_frame
		return
	duel.end_phase()
	await _idle(view)
	if not duel.assign_block(blocker, attacking):
		check(false, "%s: the block is declared (%s)" % [label, duel.error])
		view.queue_free()
		await process_frame
		return
	await _idle(view)
	# A run of chance where the mastery works on the kobold's blow.
	var start := duel.rng_state
	for seed in range(1, 200):
		duel.rng_state = seed
		var works := ELSpecs.roll(duel, holder, "RKBC", 1, false) > 0
		duel.rng_state = seed
		if works: break
		duel.rng_state = start
	var struck := attacking if blocking else blocker
	var specs_before := _spec_entries(view)
	var rules_spec := [false]
	duel.event.connect(func(data: Dictionary) -> void: if data.kind == "spec": rules_spec[0] = true)
	duel.end_phase()
	var spec_frame := -1
	var hit_frame := -1
	var walking_at_spec := false
	for frame in 1800:
		view.ai_clock = -1000.0
		await process_frame
		if hit_frame < 0 and view.shown_damage(struck) >= 6: hit_frame = frame
		if spec_frame < 0 and _spec_entries(view) > specs_before:
			spec_frame = frame
			walking_at_spec = view.melee.moving(kobold) or view.melee.moving(struck)
		if spec_frame >= 0 and hit_frame >= 0 and not view.melee.busy(): break
	check(rules_spec[0], label + ": the mastery works")
	check(hit_frame >= 0, label + ": the doubled blow is shown (frame %d)" % hit_frame)
	check(spec_frame >= 0, label + ": the specialisation is shown (frame %d)" % spec_frame)
	check(spec_frame >= hit_frame and hit_frame >= 0, label + ": the specialisation shows no earlier than the doubled blow's damage (spec frame %d, blow frame %d)" % [spec_frame, hit_frame])
	check(not walking_at_spec, label + ": nobody is still walking in when it shows")
	view.queue_free()
	await process_frame
	await process_frame
