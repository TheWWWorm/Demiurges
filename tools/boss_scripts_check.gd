extends SceneTree
## Runs the installed EL2 bosses through the actual Lua VM and duel hooks.
## Requires user://profiles.json (or --el2=<installation>); no original chunks
## are copied into the repository. Baseline aliases are verification-only.
const Fixtures := preload("res://../tools/duel_fixtures.gd")
const Fixes := preload("res://src/duel/boss_script_fixes.gd")
const DIAMANDA := "Maps/e2mission44cDiamanda.scp"
const WHITE_LORD := "Maps/e2mission54cWhiteLord.scp"
const WARDS := [["GEWR", "LEWR"], ["GCWR", "LCWR"], ["GSWR", "LSWR"]]
var failures := 0
var checks := 0
var profile: ELProfile

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failures += 1
	print(("PASS: " if ok else "FAIL: ") + label)

func _initialize() -> void:
	var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json")) if FileAccess.file_exists("user://profiles.json") else {}
	var folder := str(paths.get("el2", "")) if paths is Dictionary else ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--el2="): folder = arg.trim_prefix("--el2=")
	profile = ELProfile.new()
	if folder.is_empty() or not profile.mount("el2", folder):
		printerr("EL2 files required: --el2=<installation>")
		quit(1)
		return
	_diamanda()
	_white_lord()
	_saves()
	_scope()
	ELBattleScripts.fixtures.clear()
	print("BOSS SCRIPTS: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _duel(name: String, baseline := false) -> ELDuel:
	var duel: ELDuel = Fixtures.build(profile, {"heroes": [{"hand": []}, {"hand": [], "faction": "Green"}]})
	if baseline:
		var alias := "verification/" + name.get_file()
		ELBattleScripts.fixtures[ELBattleScripts.chunk_path(alias)] = profile.script_bytes(name)
		name = alias
	duel.scripts = ELBattleScripts.new(duel)
	duel.scripts.load_all([{"name": name, "side": 1}])
	duel.scripts.in_combat = true
	check(duel.scripts.states.size() == 1 and duel.scripts.notes.is_empty(), name + " loads")
	if duel.scripts.states.size() == 1:
		check(bool(duel.scripts.states[0].boss_corrected) != baseline, name + " correction selected correctly")
	return duel

func _amount(duel: ELDuel, value: float) -> void:
	duel.scripts.states[0].vm.bind("GetAmount", func(_args: Array) -> Array: return [value])

func _cards(duel: ELDuel, choices: Array) -> Array:
	return duel.scripts.queue.filter(func(a: Dictionary) -> bool: return a.get("card") in choices)

func _wards(duel: ELDuel) -> Array:
	return _cards(duel, WARDS[0] + WARDS[1] + WARDS[2])

func _cast(duel: ELDuel, card: String, side := 0) -> void:
	duel.scripts.dispatch("CHook_OnVisualPostSpellCast", [float(side), card])

func _diamanda() -> void:
	var original := _duel(DIAMANDA, true)
	_amount(original, 0)
	original.scripts.turn_start(1, 1)
	original.scripts.queue.clear()
	original.scripts.turn_start(1, 2)
	check(_wards(original).size() == 3, "baseline reproduces three unsolicited wards despite zero amount")
	original.scripts.close()
	var duel := _duel(DIAMANDA)
	_amount(duel, 1)
	for turn_number in range(1, 5):
		duel.scripts.queue.clear()
		duel.scripts.turn_start(1, turn_number)
		check(_wards(duel).is_empty(), "Diamanda quiet turn %d has no wards" % turn_number)
	# These use the mounted game's real spell-class native.
	var spells := ["MGHT", "TIWR", "BLSS"]
	for index in spells.size():
		duel.scripts.queue.clear()
		_cast(duel, spells[index])
		_cast(duel, spells[index])
		duel.scripts.turn_start(1, 2)
		check(_wards(duel).size() == 1 and _cards(duel, WARDS[index]).size() == 1,
			"Diamanda reacts once to enemy " + spells[index] + " with the matching ward")
		duel.scripts.queue.clear()
		duel.scripts.turn_start(1, 3)
		check(_wards(duel).is_empty(), "Diamanda consumes " + spells[index] + " reaction")
	for card: String in spells: _cast(duel, card, 1)
	duel.scripts.turn_start(1, 4)
	check(_wards(duel).is_empty(), "Diamanda does not react to her own spells")
	for value: int in [0, 1]:
		_amount(duel, value)
		duel.scripts.queue.clear()
		for card: String in spells: _cast(duel, card)
		duel.scripts.turn_start(1, 2)
		check(_wards(duel).size() == 3 * value, "Diamanda honors numeric ward amount %d" % value)
	check(duel.scripts.states[0].vm.globals.active_sptr == 2, "Diamanda keeps the two Spelltrap cap")
	duel.scripts.dispatch("CHook_OnVisualRemoveEnchantment", ["SPTR", 1.0])
	duel.scripts.queue.clear()
	duel.scripts.turn_start(1, 2)
	check(_cards(duel, ["SPTR"]).size() == 1, "Diamanda replaces a removed Spelltrap")
	duel.scripts.queue.clear()
	duel._summon(1, "TIWR")
	check(_cards(duel, ["GIFT"]).size() == 1, "Diamanda keeps Gift for her own summoned creatures")
	duel.scripts.drain()
	check(duel.scripts.notes.is_empty(), "Diamanda hooks and Gift resolve without errors: " + str(duel.scripts.notes))
	duel.scripts.close()
	# Exercise the real random/probability helper at its terminal boundary.
	duel = _duel(DIAMANDA)
	for turn_number: int in [8, 9, 20]:
		duel.scripts.queue.clear()
		for card: String in spells: _cast(duel, card)
		duel.scripts.turn_start(1, turn_number)
		check(_wards(duel).is_empty(), "Diamanda's real ward ramp reaches zero at turn %d" % turn_number)
	check(duel.scripts.notes.is_empty(), "Diamanda real probability helper executes cleanly")
	duel.scripts.close()

func _white_lord() -> void:
	for baseline: bool in [true, false]:
		var duel := _duel(WHITE_LORD, baseline)
		for count in range(3):
			_amount(duel, count)
			duel.scripts.queue.clear()
			duel.scripts.turn_start(1, 1)
			check(_cards(duel, ["DRCD"]).size() == count + int(baseline),
				"White Lord %s draws %d at amount %d" % ["baseline" if baseline else "corrected", count + int(baseline), count])
		duel.scripts.close()
	var duel := _duel(WHITE_LORD)
	_amount(duel, 1)
	# Hook sees actual creature base stats, including numeric zero for a false
	# Outerplanar flag. Pick mounted cards rather than duplicating their data.
	var cases := [[false, 3, false, false], [false, 4, false, false], [true, 3, true, false], [true, 4, false, true]]
	for spec: Array in cases:
		var fixture: ELDuel = Fixtures.build(profile, {"heroes": [{}, {}], "creatures": [{"card": "TIWR", "owner": 0,
			"toughness": spec[1], "flags": ["Outerplanar"] if spec[0] else []}]})
		# Transfer only the handcrafted creature into the duel running the boss.
		duel.creatures = fixture.creatures.duplicate(true)
		ELBattleScripts.set_base_stat(duel, 2, 1, int(spec[1]))
		var state: Dictionary = duel.scripts.states[0]
		duel.scripts._call(state, state.vm.globals.ClearEvents, [])
		duel.scripts.summoned(0, "TIWR", 2)
		check((state.vm.globals.get("bPaleCaster") != null) == spec[2] and (state.vm.globals.get("bPaleFighter") != null) == spec[3],
			"White Lord classifies Pale=%s toughness=%d correctly" % [spec[0], spec[1]])
		duel.scripts.queue.clear()
		duel.scripts.turn_start(1, 2)
		check(_cards(duel, ["OCRP"]).size() == int(spec[3]) and _cards(duel, ["ORPL", "OBLS"]).size() == int(spec[2]),
			"White Lord queues only the matching Pale response")
	var state: Dictionary = duel.scripts.states[0]
	duel.scripts._call(state, state.vm.globals.ClearEvents, [])
	duel.creatures[2].flags = ["Outerplanar"]
	ELBattleScripts.set_base_stat(duel, 2, 1, 3)
	duel.scripts.summoned(0, "SMFX", 2)
	check(state.vm.globals.get("bPaleCaster") == null, "White Lord retains the SMFX exclusion")
	_cast(duel, "TIWR")
	check(state.vm.globals.get("bSummon") == 1, "White Lord recognizes the Creature class")
	check(state.vm.globals.active_lfgr == 3 and state.vm.globals.active_stsk == 2 and state.vm.globals.active_enbr == 2,
		"White Lord retains original protection caps")
	duel.scripts.dispatch("CHook_OnVisualRemoveEnchantment", ["LFGR", 1.0])
	duel.scripts.dispatch("CHook_OnVisualRemoveEnchantment", ["STSK", 1.0])
	duel.scripts.dispatch("CHook_OnVisualRemoveEnchantment", ["ENBR", 1.0])
	duel.scripts.queue.clear()
	_cast(duel, "MGHT")
	duel.scripts.turn_start(1, 3)
	check(_cards(duel, ["LFGR", "STSK", "ENBR"]).size() == 3 and _cards(duel, ["CLNP"]).size() == 1,
		"White Lord replaces protections and still answers enemy enchantments")
	check(duel.scripts.notes.is_empty(), "White Lord hooks run without errors: " + str(duel.scripts.notes))
	for card: String in ["OUD1", "SMTG", "OUS1", "SMFX"]:
		duel.scripts._call(state, state.vm.globals.ClearEvents, [])
		duel._summon(0, card)
		check((state.vm.globals.get("bPaleFighter") != null) == (card in ["OUD1", "SMTG"])
			and (state.vm.globals.get("bPaleCaster") != null) == (card == "OUS1"),
			"White Lord reacts correctly to the real mounted creature " + card)
	duel.scripts.close()

func _saves() -> void:
	for name: String in [DIAMANDA, WHITE_LORD]:
		var duel := _duel(name)
		var state: Dictionary = duel.scripts.states[0]
		_cast(duel, "TIWR")
		if name == DIAMANDA:
			state.vm.globals.bEnchant = 0.0
			state.vm.globals.bSorcery = 0.0
		var saved := duel.scripts.snapshot()
		var copy := ELBattleScripts.new(duel)
		check(copy.restore(saved).is_empty(), name + " mid-battle script state restores")
		var restored: Dictionary = copy.states[0]
		check(restored.vm.globals.get("bSummon") == 1, name + " preserves a pending creature reaction")
		if name == DIAMANDA:
			check(restored.vm.globals.get("bEnchant") == null and restored.vm.globals.get("bSorcery") == null,
				"old Diamanda saves migrate false zero flags to nil")
		copy.turn_start(1, 2)
		check(copy.notes.is_empty(), name + " restored hooks execute corrected prototypes")
		var again := ELBattleScripts.new(duel)
		var roundtrip := copy.snapshot()
		check(again.restore(roundtrip).is_empty() and again.snapshot() == roundtrip, name + " corrected save round-trips exactly")
		again.close()
		copy.close()
		duel.scripts.close()

func _scope() -> void:
	var vm := ELLuaVM.new()
	check(vm.load_script("function CHook_BeginMyTurn(n) custom = n end".to_utf8_buffer(), DIAMANDA), "custom replacement fixture loads")
	check(not Fixes.apply(DIAMANDA, vm), "unrecognized custom boss code stays untouched")
	vm.invoke("CHook_BeginMyTurn", [7.0])
	check(vm.globals.get("custom") == 7, "custom replacement still executes")
	vm.clear()
