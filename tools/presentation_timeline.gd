extends SceneTree
## A frame-by-frame timeline of what the duel screen shows for one action:
## the rules' events as they arrive, every effect started (and on which
## figures), every clip a figure starts, every rising number, and the shown
## health, damage and ether as they change. Used to check the display order
## (a result shows when the visual that delivers it reaches its figure).
##
##   godot --headless --path game --script ../tools/presentation_timeline.gd -- --game=el2 --find=Vampir
##   godot --headless --path game --script ../tools/presentation_timeline.gd -- --game=el2 --cast=CODE --target=hero|creature [--target-ench=CODE] [--hero-ench=CODE]
##   godot --headless --path game --script ../tools/presentation_timeline.gd -- --game=el2 --ability=CARD:KEY [--target-ench=CODE]
##
## Needs the original games' files (user://profiles.json). Nothing is saved.

var view: Node
var t0 := 0
var lines: Array[String] = []
var names := {}

func _initialize() -> void:
	_run.call_deferred()

func arg(name: String, fallback := "") -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name): return a.substr(name.length() + 3)
	return fallback

func now() -> String:
	return "%7.3f" % ((Time.get_ticks_usec() - t0) / 1000000.0)

func note(text: String) -> void:
	var line := "%s  %s" % [now(), text]
	lines.append(line)
	print(line)

func who(node: Variant) -> String:
	if node == null: return "?"
	for id: int in view.models:
		if is_same(view.models[id], node): return names.get(id, str(id))
	return "?"

func _run() -> void:
	var game := arg("game", "el2")
	view = load("res://scenes/duel.tscn").instantiate()
	view.demo = true
	root.add_child(view)
	await process_frame
	if not view.profiles.has(game):
		print("SKIP: %s files are not available" % game)
		quit(0)
		return
	view._start(game)
	# The checks see the original presentation, whatever this PC's options are.
	view.settings.values.hide_cast = false
	view.settings.values.hide_motion = false
	await _idle()
	var profile: ELProfile = view.profile
	var find := arg("find")
	if not find.is_empty():
		for table: String in ["CombatSpells", "CombatCreatures"]:
			for code: String in profile.table(table):
				var title: String = view.duel.card_name(code)
				if title.to_lower().contains(find.to_lower()) or code.contains(find.to_upper()):
					print("%s %s: %s (%s)" % [table, code, title, ELCatalog.rule(profile, code)])
		quit(0)
		return
	var duel: ELDuel = view.duel
	for id: int in duel.creatures.keys():
		duel.creatures.erase(id)
		view._remove_model(id)
	for side in 2:
		duel.heroes[side].health = 30
		duel.heroes[side].mana = 60
		duel.heroes[side].spec = "NONE"
		duel.heroes[side].enchantments.clear()
	await _idle()
	for i in 6:
		if duel.phase == ELDuel.Phase.ATTACK and duel.active_side() == 0: break
		duel.end_phase()
		await _idle()
	var me := duel.active_side()
	names[me] = "caster"
	names[1 - me] = "foe"
	var victim := await _creature(1 - me, arg("victim", "GROG"), 3, 12)
	names[victim] = "victim"
	var user := -1
	var ability := arg("ability")
	if not ability.is_empty():
		user = await _creature(me, ability.get_slice(":", 0), 1, 6)
		names[user] = "user"
	for code: String in arg("target-ench").split(",", false): _enchant(victim, code, 1 - me)
	for code: String in arg("hero-ench").split(",", false): _enchant(1 - me, code, 1 - me)
	for code: String in arg("caster-ench").split(",", false): _enchant(me, code, me)
	await _idle()
	# Watchers.
	duel.event.connect(func(data: Dictionary) -> void:
		var extra := ""
		for key: String in ["target", "amount", "card", "ability", "source", "side"]:
			if data.has(key): extra += " %s=%s" % [key, names.get(data[key], data[key]) if key in ["target", "source"] else data[key]]
		note("rule   %s%s" % [data.kind, extra]))
	view.effects.effect_requested.connect(func(effect: String, bindings: Dictionary) -> void:
		var parts: Array[String] = []
		for point: String in bindings:
			parts.append("%s:%s" % [point, ",".join((bindings[point] as Array).map(who))])
		note("effect %s %s" % [effect, " ".join(parts)]))
	for id: int in view.models: _watch_model(id)
	var seen := {"numbers": view.symbols.floating.size(), "values": ""}
	t0 = Time.get_ticks_usec()
	note("--- go (hide_cast %s, caster clip %s, release %.3f)" % [view.settings.values.get("hide_cast"), view._cast_clip(me, arg("cast", "")), view._cast_release(me, arg("cast", "")) if not arg("cast").is_empty() else 0.0])
	if not arg("melee").is_empty():
		# --melee=hero|block: our attacker strikes the foe hero, or the victim blocks it.
		var attacker := await _creature(me, "GROG", int(arg("power", "5")), 9)
		names[attacker] = "attacker"
		await _idle()
		_watch_model(attacker)
		note("attack declared %s" % duel.toggle_attack(attacker))
		duel.end_phase()
		await _idle()
		if arg("melee") == "block": note("block declared %s %s" % [duel.assign_block(victim, attacker), duel.error])
		else: duel.creatures.erase(victim)
		await _idle()
		note("--- combat")
		duel.end_phase()
	elif not ability.is_empty():
		var key := ability.get_slice(":", 1)
		var abilities: Array = duel.abilities(user) if duel.has_method("abilities") else []
		var ench_id := -1
		var holder: Dictionary = duel.entity(victim)
		if not holder.get("enchantments", []).is_empty(): ench_id = int(holder.enchantments[0].id)
		var ok := duel.use_ability(user, key, victim, ench_id)
		note("use_ability %s -> %s %s" % [key, ok, duel.error])
	else:
		var card := arg("cast")
		var target := victim if arg("target", "creature") == "creature" else 1 - me
		if arg("target") == "self": target = me
		var args: Array = [] if duel.target_kind(card) == "none" else [target]
		if duel.variable_power(card): args.append(int(arg("power", "4")))
		var ok := duel.cast_free(me, card, args, true)
		note("cast %s -> %s %s" % [card, ok, duel.error])
	for frame in 600:
		view.ai_clock = -1000.0
		await process_frame
		var floating: Array = view.symbols.floating
		while seen.numbers < floating.size():
			var entry: Dictionary = floating[seen.numbers]
			note("number %s %s%s" % [names.get(int(entry.key), str(entry.key)), "-" if entry.colour == ELCombatSymbols.RED else "+", "".join((entry.glyphs as Array).map(func(g) -> String: return str(g)))])
			seen.numbers += 1
		if floating.size() < seen.numbers: seen.numbers = floating.size()
		var values := "shown health %d/%d ether %d/%d victim damage %d enchantments %d stats %s" % [view.shown_health(me), view.shown_health(1 - me), view.shown_ether(me), view.shown_ether(1 - me), view.shown_damage(victim) if duel.creatures.has(victim) else -1,
			(view.shown_creature(victim).get("enchantments", []) as Array).size(), "%s/%s" % [view.shown_creature(victim).get("power", "-"), view.shown_creature(victim).get("toughness", "-")]]
		if values != seen.values:
			note(values)
			seen.values = values
	var out := arg("out")
	if not out.is_empty():
		var file := FileAccess.open(out, FileAccess.WRITE)
		file.store_string("\n".join(lines) + "\n")
	quit(0)

func _watch_model(id: int) -> void:
	var model: ELModel = view.models[id]
	if model.animation_started.is_connected(_clip_started): return
	model.animation_started.connect(_clip_started.bind(id))

func _clip_started(clip: String, id: int) -> void:
	if clip.begins_with("u"): note("clip   %s %s" % [names.get(id, str(id)), clip])

func _enchant(id: int, code: String, owner: int) -> void:
	var duel: ELDuel = view.duel
	duel.entity(id).enchantments.append({"born": duel.turn_serial, "card": code, "id": duel.next_enchantment, "owner": owner, "power": 0, "toughness": 0})
	duel.next_enchantment += 1

func _idle() -> void:
	for i in 400:
		view.ai_clock = -1000.0
		await process_frame
		if not view._shown_held() and not view._cast_busy() and view._arrivals.is_empty(): break
	for i in 3: await process_frame

func _creature(side: int, card: String, power: int, toughness: int) -> int:
	var duel: ELDuel = view.duel
	var before := duel.creatures.keys()
	duel.cast_free(side, card, [], false)
	await _idle()
	for id: int in duel.creatures:
		if before.has(id): continue
		var c: Dictionary = duel.creatures[id]
		c.base = [power, toughness]
		c.sick = false
		c.resting = false
		duel._refresh_stats(c)
		await _idle()
		return id
	return -1
