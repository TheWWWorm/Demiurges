extends SceneTree
## Randomized complete-run checkpoint stress test. Uses synthetic maps and
## card tables, starts real duel objects, then FORCES victory with simulated
## damage and round counts. This is state-machine/persistence verification,
## not an AI win-rate, difficulty, or installed-game balance measurement.
## Never reads, writes, or deletes the player's Expedition checkpoint.
##
## godot --headless --path game --script ../tools/expedition_journey_stress.gd
## Optional: -- --runs=48 --route-seeds=256
##   --el2=<folder>  on the installed cards and opponents instead
##   --shard=I/N     only every Nth journey, from the Ith
##   --eager         takes inscriptions, champions, relics and page cuts first

const Fixture := preload("expedition_fixture.gd")
static var ROOT := "user://expedition_journey_stress%d" % OS.get_process_id()
const STEP_LIMIT := 200
const CHOICE_SEED := 20261120
var failures := 0
var transitions := 0
var completed := 0
var installed := ""
var eager := false
var reached := {}

func _initialize() -> void:
	_run.call_deferred()

func _count_arg(name: String, fallback: int, maximum: int) -> int:
	var prefix := "--" + name + "="
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(prefix):
			var value := argument.trim_prefix(prefix)
			if value.is_valid_int(): return clampi(int(value), 1, maximum)
	return fallback

func _fail(message: String) -> void:
	failures += 1
	printerr("FAIL: " + message)

func _run() -> void:
	var runs := _count_arg("runs", 48, 4096)
	var route_seeds := _count_arg("route-seeds", 256, 65536)
	eager = "--eager" in OS.get_cmdline_user_args()
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--el2="): installed = argument.trim_prefix("--el2=")
	var source := ELProfile.new() if not installed.is_empty() else Fixture.profile_at(ROOT)
	if not installed.is_empty() and not source.mount("el2", installed): source = null
	print("INPUT: %s;" % ("installed cards" if not installed.is_empty() else "synthetic fixtures"), " forced combat victories, simulated damage and round counts")
	if source == null:
		_fail("Synthetic profile is unavailable")
		quit(1)
		return
	_check_pacing(source, route_seeds)
	var random := RandomNumberGenerator.new()
	random.seed = CHOICE_SEED
	var shard := "0/1"
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--shard="): shard = argument.trim_prefix("--shard=")
	var wanted := 0
	for seed_value in runs:
		if seed_value % int(shard.get_slice("/", 1)) != int(shard.get_slice("/", 0)): continue
		wanted += 1
		random.seed = CHOICE_SEED + seed_value
		_exercise_journey(source, seed_value, random)
	if completed != wanted: _fail("Not every requested journey reached a terminal state")
	if installed.is_empty(): Fixture.clean(ROOT)
	print("REACHED: ", reached)
	print("EXPEDITION JOURNEY STRESS: %d/%d complete runs, %d checked transitions, %d failure(s)" % [completed, wanted, transitions, failures])
	quit(1 if failures > 0 else 0)

func _check_pacing(source: ELProfile, route_seeds: int) -> void:
	var minimum_histogram := {}
	var treasure_histogram := {}
	for seed_value in route_seeds:
		var run := ELExpeditionRun.new()
		if not run.create(source, str(ELExpeditionRun.starters(source)[0].id), seed_value):
			_fail("Pacing probe could not create seed %d: %s" % [seed_value, run.error])
			return
		var minimum := {}
		var with_treasure := {}
		for row: Array in run.route():
			for room: Dictionary in row:
				if room.floor == 1: minimum[room.id] = 0
				var combat := int(room.kind in ["fight", "elite", "boss"])
				var cost := int(minimum.get(room.id, 999)) + combat
				var treasure_cost := int(with_treasure.get(room.id, 999)) + combat
				if room.kind == "treasure": treasure_cost = cost
				if room.kind == "boss":
					minimum_histogram[cost] = int(minimum_histogram.get(cost, 0)) + 1
					if treasure_cost < 999: treasure_histogram[treasure_cost] = int(treasure_histogram.get(treasure_cost, 0)) + 1
					if cost < 3: _fail("Seed %d can avoid the mid-act combat" % seed_value)
				for next: String in room.next:
					minimum[next] = mini(int(minimum.get(next, 999)), cost)
					with_treasure[next] = mini(int(with_treasure.get(next, 999)), treasure_cost)
	print("MINIMUM ACT I COMBATS INCLUDING GUARDIAN: ", minimum_histogram)
	print("MINIMUM ACT I COMBATS WITH TREASURE: ", treasure_histogram)

## Who ended another journey of this hero, as the game would keep them.
func _lost_journey(source: ELProfile, preset: String, seed_value: int, random: RandomNumberGenerator) -> Dictionary:
	var run := ELExpeditionRun.new()
	if not run.create(source, preset, seed_value + 5000): return {}
	var fights := random.randi_range(1, 13)
	for step in STEP_LIMIT:
		if run.finished(): break
		if run.phase == "map": run.choose_node(run.available()[0])
		elif run.phase == "battle":
			fights -= 1
			var duel := run.build_battle()
			duel.winner = int(fights <= 0)
			duel.heroes[duel.winner ^ 1].health = 0
			duel.phase = ELDuel.Phase.FINISHED
			run.resolve_battle(duel)
		else: run.choose(str(run.choices().filter(func(option: Dictionary) -> bool: return not bool(option.get("disabled", false)))[0].id))
	var left := ELExpeditionLegacy.checked(source, JSON.parse_string(JSON.stringify(run.grudge())))
	if left.is_empty() and run.phase == "lost": _fail("Seed %d leaves no usable opponent behind" % seed_value)
	return left

func _exercise_journey(source: ELProfile, seed_value: int, random: RandomNumberGenerator) -> void:
	var run := ELExpeditionRun.new()
	var faction: String = ELDuelPresets.RACES[seed_value % ELDuelPresets.RACES.size()]
	var preset := "ExpeditionFixture" + faction
	for row: Dictionary in ELExpeditionRun.starters(source):
		if row.faction == faction: preset = str(row.id)
	if not run.create(source, preset, seed_value, ELExpeditionRun.SAVE_VERSION, str(ELExpeditionTrials.LEVELS[seed_value / 4 % ELExpeditionTrials.LEVELS.size()]), {"nemesis": _lost_journey(source, preset, seed_value, random)} if eager else {}):
		_fail("Could not create run %d: %s" % [seed_value, run.error])
		return
	var steps := 0
	while not run.finished() and steps < STEP_LIMIT:
		steps += 1
		if run.phase == "map":
			var available := run.available()
			if available.is_empty() or not run.choose_node(available[random.randi_range(0, available.size() - 1)]):
				_fail("No available room for seed %d: %s" % [seed_value, run.error])
				return
		elif run.phase == "battle":
			var duel := run.build_battle()
			if duel == null:
				_fail("Build battle for seed %d: %s" % [seed_value, run.error])
				return
			# Deliberately skip AI combat. Exercise postcombat contracts, gold,
			# healing, preparation consumption, and reward-state transitions.
			duel.heroes[0].health = maxi(1, int(duel.heroes[0].health) - random.randi_range(0, 7))
			duel.heroes[1].health = 0
			duel.winner = 0
			duel.round_number = random.randi_range(2, 10)
			duel.phase = ELDuel.Phase.FINISHED
			if not run.resolve_battle(duel):
				_fail("Resolve battle for seed %d: %s" % [seed_value, run.error])
				return
		else:
			var options := run.choices().filter(func(option: Dictionary) -> bool: return not bool(option.get("disabled", false)))
			if eager:
				var building := options.filter(func(option: Dictionary) -> bool: return ["engrave", "champion", "trait:", "drill", "relic:", "rare_relic:", "buy_relic:", "cut_page:", "shop_remove:", "remove:", "add", "shard:", "elite:shard", "portal_enter", "fallen:"].any(func(prefix: String) -> bool: return str(option.id).begins_with(prefix)))
				if not building.is_empty() and random.randi_range(0, 3) > 0: options = building
			if options.is_empty() or not run.choose(options[random.randi_range(0, options.size() - 1)].id):
				_fail("Choose action for seed %d in %s: %s" % [seed_value, run.phase, run.error])
				return
		var raw := run.snapshot()
		var restored := ELExpeditionRun.new()
		if not restored.restore_snapshot(source, JSON.parse_string(JSON.stringify(raw))):
			_fail("Restore seed %d in %s: %s" % [seed_value, run.phase, restored.error])
			return
		if raw != restored.snapshot():
			_fail("Checkpoint differs after restoring seed %d in %s" % [seed_value, run.phase])
			return
		run = restored
		transitions += 1
	if not run.finished():
		_fail("Seed %d did not finish within %d actions; phase %s" % [seed_value, STEP_LIMIT, run.phase])
		return
	completed += 1
	reached["portal"] = int(reached.get("portal", 0)) + int(run.act > ELExpeditionRun.ACTS)
	reached["shards"] = int(reached.get("shards", 0)) + run.shards.size()
	reached["fallen heroes"] = int(reached.get("fallen heroes", 0)) + int(run.nemesis_done)
	for id: String in run.relics: reached[id] = int(reached.get(id, 0)) + 1
	reached["champions"] = int(reached.get("champions", 0)) + int(not run.champion.is_empty())
	reached["champion power"] = maxi(int(reached.get("champion power", 0)), int(run.champion.get("power", 0)))
	reached["inscriptions"] = int(reached.get("inscriptions", 0)) + run.engraving_count()
	reached["fewest pages"] = mini(int(reached.get("fewest pages", 99)), run.deck.size())
