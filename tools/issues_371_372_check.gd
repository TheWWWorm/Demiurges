extends SceneTree
## Player reports #371 and #372 (both games).
##
## #371: Data Packet, Data Impulse and Data Attraction drew their spells
## without the Draw sound, and the Giant Bat's draw on a hit on the enemy
## hero had neither the sound nor the Draw effect. #372: Fury of Nature's
## storm (GreenForceNature) was silent.
##
## Both originals hear every placed sound from where the camera's view meets
## the ground. The remake measured each sound's near/far fade from the camera
## itself, which stands well over 20 away from the heroes, so the Draw
## (radii 10/20) and GreenForceNature at the caster faded to nothing. The
## sounds are now measured from the ground point. The bat's hit, which draws
## its owner a spell, now also starts Target/Draw at that owner, as the
## original combat hit does, with the hit.
##
##   godot --headless --path game --script ../tools/issues_371_372_check.gd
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
	print("ISSUES 371/372: %d failure(s)" % fails)
	quit(fails)

# --- The bat's draw is announced -------------------------------------------------

func _rules(profile: ELProfile) -> void:
	var game := profile.id
	# The first game's bat draws on its second-game card balance.
	if game == "el1": profile.second_cards["GBAT"] = true
	var heroes := [{"health": 20, "mana": 5, "maximum": 20}, {"health": 20, "mana": 5, "maximum": 20}]
	var duel := Fixtures.build(profile, {"rng": 7, "fixed": false, "heroes": heroes, "creatures": [
		{"card": "GBAT", "owner": 0, "power": 5, "toughness": 4, "flags": ["Fly"]}]})
	if duel == null:
		check(false, game + " rules: the position restores")
		return
	var events: Array[Dictionary] = []
	duel.event.connect(func(data: Dictionary) -> void: events.append(data))
	var ok := duel.toggle_attack(2) and duel.end_phase() and duel.end_phase()
	check(ok, "%s rules: the bat attacks the hero (%s)" % [game, duel.error])
	var drew := events.filter(func(e: Dictionary) -> bool: return e.kind == "draw" and int(e.side) == 0)
	var cue := events.filter(func(e: Dictionary) -> bool: return e.kind == "combat_ability" and e.get("key") == "GBAT")
	check(drew.size() == 1, "%s rules: the bat's hit draws its owner a spell" % game)
	check(cue.size() == 1 and int(cue[0].target) == 0 and int(cue[0].source) == 2,
		"%s rules: the draw is announced at the drawing hero (%s)" % [game, str(cue)])
	if game == "el1": profile.second_cards.erase("GBAT")

# --- On screen -----------------------------------------------------------------

func _idle(view: Node) -> void:
	for i in 900:
		view.ai_clock = -1000.0
		await process_frame
		if not view._cast_busy() and not view._presentation_held() and view._hits_waiting.is_empty() and view._arrivals.is_empty() \
				and view._effect_cast.is_empty() and not view._shown_held() and not view.figures_turning(): return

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
	view.settings.values.hide_cast = false
	view.settings.values.hide_motion = false
	await _idle(view)
	var duel: ELDuel = view.duel
	for id: int in duel.creatures.keys():
		duel.creatures.erase(id)
		view._remove_model(id)
	for side in 2:
		duel.heroes[side].health = 30
		duel.heroes[side].mana = 60
		duel.heroes[side].spec = "NONE"
		duel.heroes[side].enchantments.clear()
	await _idle(view)
	for i in 6:
		if duel.phase == ELDuel.Phase.ATTACK and duel.active_side() == 0: break
		duel.end_phase()
		await _idle(view)
	return view

func _close(view: Node) -> void:
	view.queue_free()
	await process_frame
	await process_frame

## Records each effect voice as it starts: [path, spatial gain], and the
## effects started, as [effect, the heroes at its Target point ("caster",
## "foe")].
func _record(view: Node, voices: Array, effects: Array) -> Callable:
	var me: int = view.duel.active_side()
	var roles := {view.models[me]: "caster", view.models[1 - me]: "foe"}
	view.effects.effect_requested.connect(func(effect: String, bindings: Dictionary) -> void:
		effects.append([effect, (bindings.get("Target", []) as Array).map(func(f: Variant) -> String: return String(roles.get(f, "other")))]))
	var watch := func() -> void:
		for voice: AudioStreamPlayer in view.battle_audio.voices:
			if voice.playing and not voice.has_meta("recorded"):
				voice.set_meta("recorded", true)
				voices.append([String(voice.get_meta("path", "")), float(voice.get_meta("spatial_gain", 0.0))])
			elif not voice.playing and voice.has_meta("recorded"): voice.remove_meta("recorded")
	return watch

func _play(view: Node, watch: Callable, frames := 900) -> void:
	for frame in frames:
		view.ai_clock = -1000.0
		await process_frame
		watch.call()

func _loudest(voices: Array, path: String) -> float:
	var best := -1.0
	for v: Array in voices:
		if String(v[0]).to_lower() == path.to_lower(): best = maxf(best, float(v[1]))
	return best

func _effect_at(effects: Array, effect: String, figure: String) -> bool:
	return effects.any(func(e: Array) -> bool: return e[0] == effect and (e[1] as Array).has(figure))

func _cast(edition: String, card: String, hero_enchantment := "") -> Dictionary:
	var view := await _open(edition)
	if view == null: return {}
	var duel: ELDuel = view.duel
	var me := duel.active_side()
	if not hero_enchantment.is_empty():
		duel.heroes[me].enchantments.append({"born": duel.turn_serial, "card": hero_enchantment, "id": duel.next_enchantment, "owner": me, "power": 0, "toughness": 0})
		duel.next_enchantment += 1
	var voices := []
	var effects := []
	var watch := _record(view, voices, effects)
	var args: Array = [] if duel.target_kind(card) == "none" else [me]
	var ok := duel.cast_free(me, card, args, true)
	await _play(view, watch)
	var result := {"ok": ok, "voices": voices, "effects": effects}
	await _close(view)
	return result

func _screen(edition: String) -> void:
	# The listener is the camera's ground point.
	var view := await _open(edition)
	if view == null: return
	var audio: ELBattleAudio = view.battle_audio
	var camera: Camera3D = audio.listener
	var ground: Vector3 = audio.call("listener_point") if audio.has_method("listener_point") else camera.global_position
	var ray := -camera.global_basis.z
	check(absf(ground.y) < 0.001 and (ground - camera.global_position).normalized().dot(ray) > 0.999,
		"%s: sounds are heard where the camera's view meets the ground (%s)" % [edition, ground])
	await _close(view)
	# Data Packet and Data Impulse.
	for card: String in ["LSPC", "RECL"]:
		var seen := await _cast(edition, card)
		if seen.is_empty(): return
		check(seen.ok, "%s %s: cast" % [edition, card])
		check(_effect_at(seen.effects, "Draw", "caster"), "%s %s: Draw at the caster" % [edition, card])
		var gain := _loudest(seen.voices, "Magic/draw.wav")
		check(gain > 0.5, "%s %s: the Draw sound is heard (gain %.2f)" % [edition, card, gain])
	# Data Attraction: a sorcery cast under it draws with the Draw sound.
	var attracted := await _cast(edition, "RECL", "TRLB")
	check(_effect_at(attracted.effects, "BlackDamage", "caster"), "%s TRLB: its damage shows at its holder" % edition)
	check(attracted.effects.filter(func(e: Array) -> bool: return e[0] == "Draw").size() >= 2, "%s TRLB: its draw adds a Draw effect to the spell's" % edition)
	check(_loudest(attracted.voices, "Magic/draw.wav") > 0.5, "%s TRLB: the Draw sound is heard" % edition)
	# Fury of Nature's storm.
	var fury := await _cast(edition, "FRNT")
	check(_effect_at(fury.effects, "GreenForceNature", "caster"), "%s FRNT: GreenForceNature at the caster" % edition)
	var storm := _loudest(fury.voices, "Magic/GreenForceNature.wav")
	check(storm > 0.5, "%s FRNT: the storm sound is heard (gain %.2f)" % [edition, storm])
	await _bat_screen(edition)

## The bat strikes the enemy hero: its owner draws with Draw and its sound.
func _bat_screen(edition: String) -> void:
	var view := await _open(edition)
	if view == null: return
	if edition == "el1": view.profile.second_cards["GBAT"] = true
	var duel: ELDuel = view.duel
	var me := duel.active_side()
	duel.cast_free(me, "GBAT", [], false)
	await _idle(view)
	var bat := -1
	for id: int in duel.creatures:
		bat = id
		var c: Dictionary = duel.creatures[id]
		c.sick = false
		c.resting = false
	await _idle(view)
	var voices := []
	var effects := []
	var watch := _record(view, voices, effects)
	var hand := (duel.heroes[me].hand as Array).size()
	var ok := duel.toggle_attack(bat) and duel.end_phase()
	await _idle(view)
	ok = ok and duel.end_phase()
	await _play(view, watch, 600)
	check(ok and int(duel.heroes[1 - me].health) < 30, "%s GBAT: the bat hits the enemy hero" % edition)
	check((duel.heroes[me].hand as Array).size() >= hand + 1 or duel.heroes[me].hand.size() >= 5, "%s GBAT: its owner draws" % edition)
	check(_effect_at(effects, "Draw", "caster"), "%s GBAT: Draw at the drawing hero" % edition)
	check(_loudest(voices, "Magic/draw.wav") > 0.5, "%s GBAT: the Draw sound is heard" % edition)
	if edition == "el1": view.profile.second_cards.erase("GBAT")
	await _close(view)
