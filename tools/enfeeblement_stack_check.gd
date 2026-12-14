extends SceneTree
## Regression checks: Enfeeblement stacks in both games, as in the originals.
## Each cast adds its own 3-ether break; the creature rises only once every
## enfeeblement on it is broken. The first game keeps them as a creature
## status count, which a battle save keeps and an older save's true still
## reads as one.
##
##   godot --headless --path game --script ../tools/enfeeblement_stack_check.gd
##
## Needs the player's game files (user://profiles.json); a game without them
## is skipped.

const Fixtures := preload("res://../tools/duel_fixtures.gd")

var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, caption: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + caption)
	if not ok: failures += 1

func _run() -> void:
	var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json")) if FileAccess.file_exists("user://profiles.json") else null
	for id: String in ["el1", "el2"]:
		if paths is not Dictionary or not paths.has(id):
			print("SKIP: no %s files configured (user://profiles.json)" % id)
			continue
		var profile := ELProfile.new()
		if not profile.mount(id, str(paths[id])):
			print("SKIP: %s files could not be mounted" % id)
			continue
		_stack(profile)
		if profile.metal_masks != null: profile.metal_masks.stop()
	_names()
	print("ENFEEBLEMENT STACK: %d failure(s)" % failures)
	quit(int(failures > 0))

## The ability names read in Russian (the strip's tooltip used to show them in English).
func _names() -> void:
	for pair: Array in [["Break enfeeblement", "Снять бессилие"], ["Break paralysis", "Снять паралич"], ["Awaken", "Пробудиться"],
			["Shadows of the dead", "Тени мёртвых"], ["Piercing gaze", "Пронзающий взгляд"]]:
		_check(ELRemakeText.russian(pair[0]) == pair[1], "%s reads %s in Russian" % pair)

## Break icons on creature 3's strip, through the battle view's own list.
func _strip_breaks(d: ELDuel) -> Variant:
	var view: Variant = load("res://src/duel/view.gd").new()
	view.duel = d
	view.selected_creature = 3
	var count := 0
	var listed: Array = view._strip_abilities() if view.has_method("_strip_subject") else []
	for ability: Dictionary in listed:
		if ability.key == "wake": count += 1
	view.free()
	return count

func _stack(profile: ELProfile) -> void:
	var game := profile.id
	var spec := {"heroes": [{"health": 20, "mana": 20, "maximum": 20, "hand": ["ENFL", "ENFL", "ENFL"]}, {"health": 20, "mana": 0, "maximum": 20}],
		"creatures": [{"card": "TIWR", "owner": 0}, {"card": "TIWR", "owner": 1}]}
	var d := Fixtures.build(profile, spec)
	if d == null:
		_check(false, "%s: the position restores" % game)
		return
	var cast := 0
	for k in 3:
		if d.cast(0, 3): cast += 1
	_check(cast == 3, "%s: Enfeeblement can be cast three times on one creature" % game)
	_check(d.enfeeblements(3) == 3 and bool(d.creatures[3].resting), "%s: three enfeeblements lie on it (%d)" % [game, d.enfeeblements(3)])
	if game == "el1":
		var raw: Variant = JSON.parse_string(JSON.stringify(d.snapshot()))
		var back := ELMatchSave.decode(profile, raw)
		_check(not back.has("error") and int(back.creatures.get(3, back.creatures.get("3", {})).get("enfeebled", 0)) == 3, "el1: a battle save keeps the count %s" % back.get("error", ""))
		var strip: Variant = _strip_breaks(d)
		if strip != null: _check(strip == 3, "el1: the creature's strip shows one break per enfeeblement (%d)" % strip)
		d.creatures[3].enfeebled = true
		_check(d.enfeeblements(3) == 1, "el1: an older save's true reads as one enfeeblement")
		d.creatures[3].enfeebled = 3
	# On to its owner's turn.
	for k in 8:
		if d.attacker == 1 and d.phase == ELDuel.Phase.ATTACK: break
		d.end_phase()
	_check(bool(d.creatures[3].resting), "%s: it stays down through the next turn start" % game)
	var mana_before := int(d.heroes[1].mana)
	var side := d.active_side()
	d.heroes[side].mana = 20
	var woke := 0
	for k in 3:
		var before := d.enfeeblements(3)
		if d.use_ability(3, "wake") and d.enfeeblements(3) == before - 1: woke += 1
		if k < 2: _check(bool(d.creatures[3].resting) and d.enfeebled(3), "%s: still down after break %d" % [game, k + 1])
	_check(side == 1 and woke == 3 and not d.enfeebled(3) and not bool(d.creatures[3].resting) and int(d.heroes[1].mana) == 11,
		"%s: three breaks at 3 ether each raise it (side %d, mana %d, was %d)" % [game, side, int(d.heroes[1].mana), mana_before])
