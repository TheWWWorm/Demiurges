extends SceneTree
## Regression checks for #453, both games: Thirsty Creatures (SPTR).
##
## - Cast: NegEnchantment (effect and sound) at the enchanted hero.
## - Each turn start: the hero whose turn starts pays one ether per creature
##   of theirs, and LoseMana (effect and sound) shows at that hero, once per
##   copy, whenever they have creatures (even with no ether left to pay). It is
##   not GreenDamage, and the caster's own figure shows nothing then.
##
##   godot --headless --path game --script ../tools/issues_453_check.gd [-- --shots=<folder>]
##
## Needs the games' files (user://profiles.json); an edition without them is
## skipped. With --shots (and a window) the screen is saved at each effect.

var failures := 0
var fx: Array[Dictionary] = []
var sound: Array[String] = []
var shots := ""

func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: failures += 1

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="): shots = arg.trim_prefix("--shots=")
	if not shots.is_empty(): DirAccess.make_dir_recursive_absolute(shots)
	for game: String in ["el1", "el2"]:
		await _view_checks(game)
	print("ISSUE 453: %d failure(s)" % failures)
	quit(int(failures > 0))

func _idle(view: Node) -> void:
	for i in 1200:
		view.ai_clock = -1000.0
		await process_frame
		if not view._cast_busy() and not view._presentation_held() and view._hits_waiting.is_empty() and view._arrivals.is_empty() and view._effect_cast.is_empty(): return

func _until(view: Node, start: int, seconds: float) -> void:
	while Time.get_ticks_msec() - start < int(seconds * 1000.0):
		view.ai_clock = -1000.0
		await process_frame

func _shot(view: Node, name: String) -> void:
	if shots.is_empty() or DisplayServer.get_name() == "headless": return
	# The particles of an effect just requested need a moment to show.
	await _until(view, Time.get_ticks_msec(), 0.5)
	await RenderingServer.frame_post_draw
	var path := shots.path_join(name + ".png")
	view.get_viewport().get_texture().get_image().save_png(path)
	print("  shot: ", path)

func _plain(profile: ELProfile) -> String:
	var rows: Dictionary = profile.table("CombatCreatures")
	for card: String in ["ORWR", "GOBL", "STRT", "TRSN"]:
		if rows.has(card) and int(rows[card].get("Power", 0)) > 0: return card
	return ""

func _put(view: Node, side: int) -> int:
	var duel: ELDuel = view.duel
	var before: Array = duel.creatures.keys()
	duel.heroes[side].mana = maxi(int(duel.heroes[side].mana), 30)
	duel.cast_free(side, _plain(view.profile), [], false)
	await _idle(view)
	for key: int in duel.creatures:
		if not before.has(key): return key
	return -1

func _clear(view: Node) -> void:
	var duel: ELDuel = view.duel
	for id: int in duel.creatures.keys():
		duel._remove_creature(id, "unsummon")
	await _idle(view)

## Requests of `effect` since `from`, as the lists of figures bound to Target.
func _bound(from: int, effect: String) -> Array:
	var out: Array = []
	for i in range(from, fx.size()):
		if String(fx[i].effect) == effect: out.append(fx[i].bindings.get("Target", []))
	return out

func _at(from: int, effect: String, model: Variant) -> bool:
	if model == null: return false
	var id: int = (model as Object).get_instance_id()
	for figures: Array in _bound(from, effect):
		if figures.has(id): return true
	return false

func _count_at(from: int, effect: String, model: Variant) -> int:
	if model == null: return 0
	var id: int = (model as Object).get_instance_id()
	return _bound(from, effect).filter(func(figures: Array) -> bool: return figures.has(id)).size()

func _heard(view: Node, from: int, effect: String) -> bool:
	var path: String = view.battle_audio.effect_sound(effect)
	return not path.is_empty() and sound.slice(from).has(path)

func _until_effect(view: Node, from: int, effect: String, model: Variant, limit := 600) -> void:
	for i in limit:
		if _at(from, effect, model): return
		view.ai_clock = -1000.0
		await process_frame

## Ends phases until the other hero's turn has started.
func _pass_turn(view: Node, side: int) -> bool:
	var duel: ELDuel = view.duel
	for i in 8:
		if duel.active_side() != side and duel.attacker != side: return true
		duel.end_phase()
		await _idle(view)
	return duel.attacker != side

func _view_checks(game: String) -> void:
	fx.clear()
	sound.clear()
	var view: Node = load("res://scenes/duel.tscn").instantiate()
	view.demo = true
	root.add_child(view)
	await process_frame
	if not view.profiles.has(game):
		print("SKIP: %s files could not be mounted" % game)
		view.queue_free()
		await process_frame
		return
	view.settings.values.hide_cast = false
	view.settings.values.auto_camera = false
	view._start(game, {})
	view.effects.effect_requested.connect(func(effect: String, bindings: Dictionary) -> void:
		var ids := {}
		for point: String in bindings:
			ids[point] = (bindings[point] as Array).map(func(figure: Variant) -> int: return (figure as Object).get_instance_id() if is_instance_valid(figure) else 0)
		fx.append({"effect": effect, "bindings": ids}))
	view.battle_audio.sound_requested.connect(func(path: String) -> void: sound.append(path))
	await _idle(view)
	var duel: ELDuel = view.duel
	for hero: Dictionary in duel.heroes:
		hero.spec = "NONE"
		hero.health = 40
		hero.enchantments = []
	await _clear(view)
	check(not view.effects.definition("LoseMana").is_empty(), "%s LoseMana is a known effect of the game" % game)
	var lose_sound: String = view.battle_audio.effect_sound("LoseMana")
	check(not lose_sound.is_empty(), "%s LoseMana has a sound (%s)" % [game, lose_sound])
	print("  %s LoseMana sound: %s; NegEnchantment sound: %s" % [game, lose_sound, view.battle_audio.effect_sound("NegEnchantment")])
	var side := duel.active_side()
	var other := 1 - side
	var mine := await _put(view, side)
	var theirs := await _put(view, other)
	check(mine >= 2 and theirs >= 2, "%s both heroes have a creature" % game)
	# Cast.
	var from := fx.size()
	var heard := sound.size()
	duel.heroes[side].mana = 30
	duel._give_card(side, "SPTR")
	var ok := duel.cast(duel.heroes[side].hand.rfind("SPTR"), -1, -1)
	check(ok, "%s Thirsty Creatures is cast (%s)" % [game, duel.error])
	await _until_effect(view, from, "NegEnchantment", view.models.get(side))
	await _shot(view, "%s-453-cast" % game)
	await _idle(view)
	check(duel.heroes[side].enchantments.any(func(e: Dictionary) -> bool: return e.card == "SPTR"), "%s the enchantment is on the caster" % game)
	check(_at(from, "NegEnchantment", view.models.get(side)) and _heard(view, heard, "NegEnchantment"),
		"%s the cast shows and sounds NegEnchantment at the caster" % game)
	# The other hero's turn start.
	from = fx.size()
	heard = sound.size()
	var passed := await _pass_turn(view, side)
	check(passed, "%s the other hero's turn starts" % game)
	await _until_effect(view, from, "LoseMana", view.models.get(other))
	await _shot(view, "%s-453-turn-start" % game)
	await _idle(view)
	check(_count_at(from, "LoseMana", view.models.get(other)) == 1, "%s LoseMana shows once at the hero whose turn starts (%d)" % [game, _count_at(from, "LoseMana", view.models.get(other))])
	check(not _at(from, "LoseMana", view.models.get(side)), "%s no LoseMana at the caster then" % game)
	check(_heard(view, heard, "LoseMana"), "%s the LoseMana sound plays" % game)
	check(_bound(from, "GreenDamage").is_empty(), "%s no GreenDamage (the venom effect) at that turn start" % game)
	# The caster's own turn start, now with no ether: the effect still shows.
	from = fx.size()
	heard = sound.size()
	var passed_back := await _pass_turn(view, other)
	check(passed_back, "%s the caster's turn starts again" % game)
	await _until_effect(view, from, "LoseMana", view.models.get(side))
	await _idle(view)
	check(_count_at(from, "LoseMana", view.models.get(side)) == 1 and _heard(view, heard, "LoseMana"),
		"%s LoseMana shows and sounds once at the caster on their own turn start" % game)
	# With no creatures there is nothing to show.
	await _clear(view)
	from = fx.size()
	var passed_empty := await _pass_turn(view, side)
	await _idle(view)
	check(passed_empty and _bound(from, "LoseMana").is_empty(), "%s no LoseMana for a hero without creatures" % game)
	view.queue_free()
	await process_frame
	await process_frame
