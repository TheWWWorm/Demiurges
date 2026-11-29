extends SceneTree
## Player reports #364, #365 and #367 (the second game; the presentation is
## shared by both), and the display order behind them.
##
## Both originals build each action as a graph of visual events: a result
## (the damage, its hurt clip and number, a reaction such as Energy Barrier
## or Stone Skin, a heal and its number, the counters) hangs on the moment of
## the visual that delivers it: the hero's gesture release, the creature's
## action key frame, the effect's hit marker. The screen now holds each rule
## result as a whole until that moment, so these always land together:
##
## #364: Tap Life's green heal number rose from the caster before the spell
##       was even released; it now shows with the health counter and the hit.
## #365: the Orc Shaman's red Disenchant played at the click, before its
##       dance, and the enchantment left at the dance's key frame; both now
##       come at that key frame.
## #367: Energy Barrier's reaction played as the rules settled the damage,
##       long before the hit it softens; it now shows with that hit (a spell's
##       and a creature ability's). Stone Skin stays with the blow (#350).
##
##   godot --headless --path game --script ../tools/issues_364_365_367_check.gd
## Windowed, `-- --shots=<folder>` also saves a frame as each result lands.
##
## Needs the original games' files (user://profiles.json). Nothing is saved.

var fails := 0
var view: Node
var frame := 0
## Per-run records: effect name -> first frame; clips "figure:clip" -> frame;
## numbers by figure -> frame; first frame the watched value changed.
var effects := {}
var clips := {}
var numbers := {}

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
		if not paths.has(edition):
			print("SKIP: %s files are not configured" % edition)
			continue
		await _tap_life(edition)
		await _barrier_spell(edition)
		await _barrier_ability(edition)
		await _orc_rite(edition)
		await _stone_skin(edition)
	print("ISSUES 364/365/367: %d failure(s)" % fails)
	quit(fails)

# --- #364: Tap Life ----------------------------------------------------------

func _tap_life(edition: String) -> void:
	var label := "%s #364 Tap Life" % edition
	if not await _open(edition, "TPLF"): return
	var me: int = view.duel.active_side()
	var heal_frame := [-1]
	var counter := _watch(func() -> int: return view.shown_health(me))
	check(view.duel.cast_free(me, "TPLF", [4], true), label + ": the spell is cast")
	await _play(func() -> bool: return counter.frame >= 0 and numbers.has(me), "%s_364_tap_life" % edition)
	heal_frame[0] = int(numbers.get(me, -1))
	check(heal_frame[0] >= 0 and counter.frame >= 0, label + ": the heal shows (number frame %d, counter frame %d)" % [heal_frame[0], counter.frame])
	check(absi(heal_frame[0] - counter.frame) <= 1, label + ": its number rises with the health counter, not before it")
	check(clips.has("%d:uhit" % (1 - me)) and heal_frame[0] >= int(clips["%d:uhit" % (1 - me)]) - 1, label + ": and not before the drained hero's hit")
	check(heal_frame[0] > int(clips.get("%d:%s" % [me, view._cast_clip(me, "TPLF")], 1 << 30)) + 10, label + ": the hero's gesture comes first")
	await _close()

# --- #367: Energy Barrier against a spell and a creature ability ---------------

func _barrier_spell(edition: String) -> void:
	var label := "%s #367 Energy Barrier on a hero against Lightning" % edition
	if not await _open(edition, "ENBR"): return
	var duel: ELDuel = view.duel
	var spell := "RDLG" if ELCatalog.rule(view.profile, "RDLG").get("effect") == "damage" else "ZAPP"
	if ELCatalog.rule(view.profile, spell).is_empty():
		print("SKIP: %s has no damage spell for the barrier" % edition)
		await _close()
		return
	var me := duel.active_side()
	_enchant(1 - me, "ENBR", 1 - me)
	await _settle()
	check(duel.cast_free(me, spell, [1 - me], true), label + ": %s is cast" % spell)
	await _play(func() -> bool: return effects.has("EnergyBarrierAbility") and effects.size() > 1, "%s_367_barrier_spell" % edition)
	var barrier := int(effects.get("EnergyBarrierAbility", -1))
	var hit := 1 << 30
	for name: String in effects:
		if name != "EnergyBarrierAbility": hit = mini(hit, int(effects[name]))
	check(barrier >= 0, label + ": the reaction shows (frame %d)" % barrier)
	check(barrier >= hit - 1, label + ": with the spell's effect, not before it (reaction %d, spell %d)" % [barrier, hit])
	await _close()

func _barrier_ability(edition: String) -> void:
	var label := "%s #367 Energy Barrier on a creature against the Kobold Shaman" % edition
	if not await _open(edition, "ENBR", "KBSH"): return
	var duel: ELDuel = view.duel
	var me := duel.active_side()
	var victim := await _creature(1 - me, "GROG", 1, 12)
	var shaman := await _creature(me, "KBSH", 1, 6)
	_enchant(victim, "ENBR", 1 - me)
	await _settle()
	_watch_clips()
	check(duel.use_ability(shaman, "sting", victim), label + ": the shaman zaps (%s)" % duel.error)
	await _play(func() -> bool: return effects.has("EnergyBarrierAbility") and effects.has("RedZap"), "%s_367_barrier_zap" % edition)
	var swing := int(clips.get("%d:uinstant" % shaman, -1))
	var zap := int(effects.get("RedZap", -1))
	var barrier := int(effects.get("EnergyBarrierAbility", -1))
	check(swing >= 0 and zap > swing, label + ": the zap leaves the staff after the swing begins (swing %d, zap %d)" % [swing, zap])
	check(barrier >= 0 and barrier >= zap - 1, label + ": the reaction shows as the zap reaches the creature (reaction %d, zap %d)" % [barrier, zap])
	await _close()

# --- #365: Orc Shaman --------------------------------------------------------

func _orc_rite(edition: String) -> void:
	var label := "%s #365 Orc Shaman's rite" % edition
	if not await _open(edition, "ORSH"): return
	var duel: ELDuel = view.duel
	if not ELCatalog.second_rules(view.profile, "ORSH"):
		print("SKIP: %s plays the Orc Shaman without the rite" % edition)
		await _close()
		return
	var me := duel.active_side()
	var victim := await _creature(1 - me, "GROG", 1, 12)
	var shaman := await _creature(me, "ORSH", 1, 6)
	_enchant(victim, "ENBR", 1 - me)
	await _settle()
	_watch_clips()
	var worn := _watch(func() -> int: return (view.shown_creature(victim).get("enchantments", []) as Array).size())
	var enchantment := int(duel.creatures[victim].enchantments[0].id)
	check(duel.use_ability(shaman, "orc_rite", victim, enchantment), label + ": the rite is used (%s)" % duel.error)
	await _play(func() -> bool: return effects.has("Disenchant") and worn.frame >= 0, "%s_365_orc_rite" % edition)
	var dance := int(clips.get("%d:uinstant" % shaman, -1))
	var red := int(effects.get("Disenchant", -1))
	check(dance >= 0, label + ": the shaman dances (frame %d)" % dance)
	check(red > dance + 5, label + ": the red Disenchant comes at the dance's key frame, not at the click (dance %d, effect %d)" % [dance, red])
	check(absi(red - worn.frame) <= 1, label + ": and the enchantment leaves with it (effect %d, removal %d)" % [red, worn.frame])
	await _close()

# --- #350/#367: Stone Skin stays with the blow ----------------------------------

func _stone_skin(edition: String) -> void:
	var label := "%s #367 Stone Skin on a hero" % edition
	if not await _open(edition, "STSK"): return
	var duel: ELDuel = view.duel
	var me := duel.active_side()
	var attacker := await _creature(me, "GROG", 5, 9)
	_enchant(1 - me, "STSK", 1 - me)
	await _settle()
	_watch_clips()
	if not duel.toggle_attack(attacker):
		check(false, label + ": the attack is declared (%s)" % duel.error)
		await _close()
		return
	duel.end_phase()
	await _settle()
	duel.end_phase()
	await _play(func() -> bool: return effects.has("StoneSkinAbility") and clips.has("%d:uhit" % (1 - me)), "%s_367_stone_skin" % edition)
	var swing := int(clips.get("%d:uattack" % attacker, -1))
	var skin := int(effects.get("StoneSkinAbility", -1))
	var flinch := int(clips.get("%d:uhit" % (1 - me), -1))
	check(skin >= 0 and swing >= 0 and skin > swing, label + ": the reaction follows the swing (swing %d, reaction %d)" % [swing, skin])
	check(absi(skin - flinch) <= 1 and absi(skin - int(numbers.get(1 - me, -100))) <= 1, label + ": with the hero's flinch and number (reaction %d, flinch %d)" % [skin, flinch])
	await _close()

# --- helpers -----------------------------------------------------------------

## A duel view in its attack phase with an empty field, the gestures shown
## whatever this PC's options are; false (closed) when a card is missing.
func _open(edition: String, card: String, creature := "GROG") -> bool:
	view = load("res://scenes/duel.tscn").instantiate()
	view.demo = true
	root.add_child(view)
	await process_frame
	if not view.profiles.has(edition):
		print("SKIP: %s files could not be mounted" % edition)
		await _close()
		return false
	view._start(edition)
	view.settings.values.hide_cast = false
	view.settings.values.hide_motion = false
	await _settle()
	for code: String in [card, creature, "GROG"]:
		if ELCatalog.rule(view.profile, code).is_empty():
			print("SKIP: %s has no %s" % [edition, code])
			await _close()
			return false
	var duel: ELDuel = view.duel
	for id: int in duel.creatures.keys():
		duel.creatures.erase(id)
		view._remove_model(id)
	for side in 2:
		duel.heroes[side].health = 30
		duel.heroes[side].mana = 60
		duel.heroes[side].spec = "NONE"
		duel.heroes[side].enchantments.clear()
	await _settle()
	for i in 6:
		if duel.phase == ELDuel.Phase.ATTACK: break
		duel.end_phase()
		await _settle()
	effects.clear()
	clips.clear()
	numbers.clear()
	view.effects.effect_requested.connect(func(effect: String, _bindings: Dictionary) -> void:
		if not effects.has(effect): effects[effect] = frame)
	_watch_clips()
	return true

func _close() -> void:
	if is_instance_valid(view): view.queue_free()
	await process_frame
	await process_frame

func _watch_clips() -> void:
	for id: int in view.models:
		var model: ELModel = view.models[id]
		if model.has_meta("issue_364_watch"): continue
		model.set_meta("issue_364_watch", true)
		model.animation_started.connect(func(clip: String) -> void:
			var key := "%d:%s" % [id, clip]
			if not clips.has(key): clips[key] = frame)

## Notes the first frame a shown value changes.
func _watch(value: Callable) -> Dictionary:
	var watch := {"value": value, "start": value.call(), "frame": -1}
	_watched.append(watch)
	return watch

var _watched: Array[Dictionary] = []

## Runs frames until `done` holds (or 30 s), recording what shows when.
func _play(done: Callable, shot := "") -> void:
	var saved := false
	var seen: int = view.symbols.floating.size()
	for i in 1800:
		view.ai_clock = -1000.0
		await process_frame
		frame += 1
		var floating: Array = view.symbols.floating
		if floating.size() < seen: seen = floating.size()
		while seen < floating.size():
			var key := int(floating[seen].key)
			if not numbers.has(key): numbers[key] = frame
			seen += 1
		for watch: Dictionary in _watched:
			if int(watch.frame) < 0 and watch.value.call() != watch.start: watch.frame = frame
		if not saved and not shot.is_empty() and done.call():
			saved = true
			await _shot(shot)
		if done.call() and not view._shown_held(): break
	_watched.clear()

func _shot(name: String) -> void:
	var folder := ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--shots="): folder = a.trim_prefix("--shots=")
	if folder.is_empty() or DisplayServer.get_name() == "headless": return
	for i in 4: await process_frame
	DirAccess.make_dir_recursive_absolute(folder)
	root.get_viewport().get_texture().get_image().save_png(folder.path_join(name + ".png"))

func _settle() -> void:
	for i in 400:
		view.ai_clock = -1000.0
		await process_frame
		frame += 1
		if not view._shown_held() and not view._cast_busy() and view._arrivals.is_empty(): break
	for i in 3: await process_frame

func _enchant(id: int, code: String, owner: int) -> void:
	var duel: ELDuel = view.duel
	duel.entity(id).enchantments.append({"born": duel.turn_serial, "card": code, "id": duel.next_enchantment, "owner": owner, "power": 0, "toughness": 0})
	duel.next_enchantment += 1

func _creature(side: int, card: String, power: int, toughness: int) -> int:
	var duel: ELDuel = view.duel
	var before := duel.creatures.keys()
	duel.cast_free(side, card, [], false)
	await _settle()
	for id: int in duel.creatures:
		if before.has(id): continue
		var c: Dictionary = duel.creatures[id]
		c.base = [power, toughness]
		c.sick = false
		c.resting = false
		duel._refresh_stats(c)
		await _settle()
		_watch_clips()
		return id
	return -1
