extends SceneTree
## Whole Expedition journeys played by the computer: every duel for real, every
## reward, room and service chosen by a simple traveller who follows one plan.
## Compares the trials with each other and the ways to build a book. The
## traveller drafts plainly, so its share of won journeys is no player's.
##
##   godot --headless --path game --script ../tools/expedition_run_bench.gd -- --el2=<folder>
##     [--plans=plain,champion,small,signs,spells,horde] [--trials=0,3,6] [--runs=8]
##     [--heroes=Blue,...] only these starting books, on every road
##     [--turns=Blue] only the roads this hero has when all four take turns
##     [--book=kinet_flock] this book alone, one of a hero's others
##     [--pages=ZAPP:4,FRWA:3] [--marks=FRWA=cast:sting] tries that book in its place
##     [--first=60] begins with a later road
##     [--swap=LSDS:AVMK,...] [--skills=CONC:0] tries another starting book (-1: without the skill)
##     Luck of the road weighs more than the plan: compare on the same --runs,
##     60 or more, one hero at a time.
##     [--lone]     only the champion plan names a champion
##     --plans=theme-gas,... looks for the pages of one theme (ELExpeditionThemes)
##     --plans=venom looks for Hunger, gases and toxins, and for spell potency
##     --plans=wide looks for many different pages of every hero's magic
##     --shards     gathers the shards and goes on through the Portal
##     --returning  every journey meets the opponent who ended the one before it
##     --keep=<file>  saves each journey as it stands before the last guardian;
##     --replay=<file> --finales=0,1,2,3,4,keeper [--strength=<level>:<life>]  plays only what follows from there,
##     against each of ELExpeditionEncounters.FINALS or beyond the Portal
##     --decks=all | <key> [--omens=might,...] plays the decks of daily roads, --days=<date> whole daily roads (ELExpeditionDaily)
##     [--shard=0/1] [--nodes=4000] [--version=20]
##
## One line of JSON for each journey: how far it came, and with what.

## What each plan looks for, best first; the rest is taken as it comes.
const RELICS := {
	"plain": ["pilgrims_flask", "aether_prism", "silver_scale", "amber_seed", "ether_pump", "travel_rations", "twin_seal"],
	"champion": ["beast_collar", "ether_pump", "spiked_gauntlet", "aether_prism", "pilgrims_flask", "elder_mask", "clan_banner"],
	"small": ["restless_hourglass", "book_clasp", "duelists_crest", "purifier_stone", "motley_cover", "ether_pump", "aether_prism"],
	"signs": ["echoing_bell", "burin", "tomb_lantern", "ether_pump", "merchant_seal", "aether_prism"],
	"spells": ["burning_lens", "harmony_fork", "inkwell", "motley_cover", "ether_pump", "aether_prism"],
	"venom": ["harmony_fork", "burning_lens", "inkwell", "ether_pump", "aether_prism", "pilgrims_flask"],
	"horde": ["elder_mask", "clan_banner", "handlers_whistle", "war_drum", "spiked_gauntlet", "ogre_belt", "ether_pump"],
}

var profile: ELProfile
var _kept := ""
var _returning := {}

func _arg(name: String, fallback := "") -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--" + name + "="): return argument.trim_prefix("--" + name + "=")
	return fallback

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	profile = ELProfile.new()
	if not profile.mount("el2", _arg("el2")):
		printerr("Etherlords II was not found: --el2=<folder>")
		quit(1)
		return
	ELCombatSearch.smart_engine = true
	ELCombatSearch.smart_engine_info = "full"
	ELCombatSearch.smart_engine_budget = int(_arg("nodes", "4000"))
	ELCombatSearch.smart_engine_ms = 0
	ELCombatSearch.search_ms = 50
	ELCombatSearch.smart_engine_prove = 0
	ELCombatSearch.smart_engine_beyond = 0
	var shard := _arg("shard", "0/1").split("/")
	var index := 0
	_kept = _arg("keep")
	if not _arg("meet").is_empty():
		_meet(int(shard[0]), int(shard[1]))
		quit()
		return
	if not _arg("replay").is_empty():
		_replay(int(shard[0]), int(shard[1]))
		quit()
		return
	var turns := _arg("turns")
	var all := ELExpeditionRun.starters(profile)
	for number in range(int(_arg("first", "0")), int(_arg("first", "0")) + int(_arg("runs", "8"))):
		if not turns.is_empty() and str(all[number % all.size()].faction) != turns: continue
		for plan: String in _arg("plans", "plain").split(","):
			for trial: String in _arg("trials", "0").split(","):
				index += 1
				if index % int(shard[1]) == int(shard[0]): print("RUN ", JSON.stringify(_journey(plan, int(trial), number)))
	quit()

func _journey(plan: String, trial: int, number: int) -> Dictionary:
	if not (_arg("decks") + _arg("days")).is_empty(): return _day_journey(plan, number)
	var heroes := _arg("heroes")
	var starters := ELExpeditionRun.starters(profile).filter(func(row: Dictionary) -> bool: return heroes.is_empty() or str(row.faction) in heroes.split(","))
	if not _arg("book").is_empty(): starters = ELExpeditionRun.books(profile).filter(func(row: Dictionary) -> bool: return str(row.id) == _arg("book"))
	if starters.is_empty(): return {"error": "no such book"}
	var version := int(_arg("version", "20"))
	var difficulty: String = ELExpeditionTrials.LEVELS[trial] if version >= 17 else ["standard", "veteran"][trial]
	var run := ELExpeditionRun.new()
	if not run.create(profile, str(starters[number % starters.size()].id), 40009 + number * 7919, version, difficulty, {"nemesis": _returning}.merged(_waiting(trial, number))): return {"error": run.error}
	_try_book(run)
	return _travel(run, plan, trial, number)

## --decks: the decks only daily roads deal take turns, or --decks=<key> one of
## them, without the day's rules. --days=<date>: daily roads from that day on, as
## they are. --omens=<rule,...> lays rules on the decks.
func _day_journey(plan: String, number: int) -> Dictionary:
	var run := ELExpeditionRun.new()
	if not _arg("days").is_empty():
		var date := Time.get_date_string_from_unix_time(Time.get_unix_time_from_datetime_string(_arg("days") + "T00:00:00") + 86400 * number)
		run = ELExpeditionDaily.create(profile, date)
		if run == null: return {"error": "no road on " + date}
	else:
		var keys := ELExpeditionDayDecks.DECKS.keys()
		var key := str(keys[number % keys.size()]) if _arg("decks") == "all" else _arg("decks")
		var rules := Array(_arg("omens").split(",", false))
		if not run.create(profile, str(ELExpeditionDayDecks.DECKS[key].hero), 40009 + number / keys.size() * 7919, ELExpeditionRun.SAVE_VERSION, "standard", {"daily": "2027-01-01", "twists": rules, "deck": key}): return {"error": key + ": " + run.error}
	var result := _travel(run, plan, run.trial(), number)
	result.merge({"deck": str(run.preset.get("day", run.preset.id)), "twists": run.twists}, true)
	return result

## --waiting=<file of --gates>: heroes of other journeys may hold the gates.
var _heroes: Array = []

func _waiting(trial: int, number: int) -> Dictionary:
	if _arg("waiting").is_empty(): return {}
	if _heroes.is_empty():
		for line: String in FileAccess.get_file_as_string(_arg("waiting")).split("\n", false):
			var row: Dictionary = JSON.parse_string(line)
			if row.won: _heroes.append({"act": int(row.act), "trial": int(row.trial), "foe": ELMatchSave._integers(row.foe)})
	var random := RandomNumberGenerator.new()
	random.seed = number * 31 + trial
	var result := {"selves": {}, "guests": {}}
	for who: String in result:
		for act in [1, 2, 3]:
			var some := _heroes.filter(func(row: Dictionary) -> bool: return row.act == act and row.trial == trial)
			if not some.is_empty(): result[who][str(act)] = {"id": "x", "act": act, "foe": some[random.randi_range(0, some.size() - 1)].foe}
	return result

func _keep_gate(row: Dictionary) -> void:
	var path := "%s.%s.jsonl" % [_arg("gates"), _arg("shard", "0/1").get_slice("/", 0)]
	var file := FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
	file.seek_end()
	file.store_line(JSON.stringify(row, "", true, true))

## The heroes kept with --gates fight for their gate again: against its usual
## guardian, and against heroes of other journeys who took the same gate.
## --life=<percent for each act> tries them with another share of their life.
func _meet(at: int, of: int) -> void:
	var rows: Array = []
	for line: String in FileAccess.get_file_as_string(_arg("meet")).split("\n", false): rows.append(JSON.parse_string(line))
	var random := RandomNumberGenerator.new()
	random.seed = 77
	var index := 0
	for row: Dictionary in rows:
		var others := rows.filter(func(other: Dictionary) -> bool: return other.won and other.act == row.act and other.trial == row.trial and other.number != row.number)
		if others.is_empty(): continue
		for turn in 1 + int(_arg("times", "2")):
			var other: Dictionary = others[random.randi_range(0, others.size() - 1)]
			index += 1
			if index % of != at: continue
			var run := ELExpeditionRun.new()
			if not run.restore_snapshot(profile, row.run):
				print("RUN ", JSON.stringify({"error": "meet: " + run.error}))
				continue
			var act := int(row.act)
			if turn > 0:
				var foe: Dictionary = ELMatchSave._integers(other.foe)
				if not _arg("life").is_empty(): foe.health = roundi(int(foe.health) * int(_arg("life").split(",")[act - 1]) / 100.0)
				run.selves = {str(act): {"id": "x", "act": act, "foe": foe}}
				run._opponents.clear()
			var wrong := _fight(run)
			print("RUN ", JSON.stringify({"error": wrong} if not wrong.is_empty() else {"act": act, "trial": int(row.trial), "who": "hero" if turn > 0 else "guardian", "won": run.phase != "lost", "plan": row.plan, "against": other.plan if turn > 0 else ""}))

func _replay(at: int, of: int) -> void:
	var index := 0
	for line: String in FileAccess.get_file_as_string(_arg("replay")).split("\n", false):
		var row: Dictionary = JSON.parse_string(line)
		for finale: String in _arg("finales", "0").split(","):
			index += 1
			if index % of != at: continue
			ELExpeditionEncounters.forced_finale = maxi(0, int(finale))
			var run := ELExpeditionRun.new()
			if not run.restore_snapshot(profile, row.run):
				print("RUN ", JSON.stringify({"error": "replay: " + run.error}))
				continue
			if not _arg("strength").is_empty():
				var foe := run.opponent_at(run.current)
				foe.level = int(_arg("strength").get_slice(":", 0))
				foe.health = int(_arg("strength").get_slice(":", 1))
			if finale == "keeper":
				run.shards.assign(ELExpeditionRun.SHARDS)
				run.phase = "portal"
			var result := _travel(run, str(row.plan), int(row.trial), int(row.number))
			result.finale = finale
			print("RUN ", JSON.stringify(result))

## With --witness, each hero who beats a guardian is told and walked again.
var _told: Array = []

func _witness(run: ELExpeditionRun) -> void:
	if _arg("witness").is_empty() or run.left_behind.is_empty(): return
	var text := JSON.stringify(run.left_behind.account)
	var since := Time.get_ticks_msec()
	var hero := ELExpeditionWitness.walk(profile, JSON.parse_string(text), run.act)
	_told.append({"act": run.act, "true": JSON.stringify(hero, "", true) == JSON.stringify(run.left_behind.foe, "", true), "lawful": not ELExpeditionPastSelf.checked(profile, JSON.parse_string(JSON.stringify({"id": "x", "act": run.act, "foe": run.left_behind.foe})), run.act).is_empty(), "bytes": text.length(), "ms": Time.get_ticks_msec() - since, "account": run.left_behind.account if _arg("witness") == "full" else {}})
	run.left_behind = {}

func _travel(run: ELExpeditionRun, plan: String, trial: int, number: int) -> Dictionary:
	_told = []
	var version := int(_arg("version", "20"))
	var duels := 0
	var met := run.phase == "haven"
	for step in 400:
		if run.finished(): break
		if run.phase == "haven" and not met:
			met = true
			if not _kept.is_empty():
				var path := "%s.%s.jsonl" % [_kept, _arg("shard", "0/1").get_slice("/", 0)]
				var file := FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
				file.seek_end()
				file.store_line(JSON.stringify({"plan": plan, "trial": trial, "number": number, "run": run.snapshot()}, "", true, true))
		if run.phase == "map":
			if not run.choose_node(_room(run)): return {"error": "map: " + run.error}
		elif run.phase == "battle":
			var gate := run.act <= ELExpeditionRun.ACTS and str(run._nodes[run.current].kind) == "boss"
			var before := run.snapshot() if gate and not _arg("gates").is_empty() else {}
			var lost := _fight(run)
			if not lost.is_empty(): return {"error": lost}
			if not before.is_empty(): _keep_gate({"plan": plan, "trial": trial, "number": number, "act": int(before.act), "run": before, "won": run.phase != "lost", "foe": run.left_behind.get("foe", {})})
			_witness(run)
			duels += 1
		elif not run.choose(_pick(run, plan)): return {"error": "%s: %s" % [run.phase, run.error]}
	if "--returning" in OS.get_cmdline_user_args() and run.phase == "lost": _returning = ELExpeditionLegacy.checked(profile, JSON.parse_string(JSON.stringify(run.grudge())))
	return {"plan": plan, "trial": trial, "number": number, "hero": str(run.preset.faction), "book": str(run.preset.id), "won": run.phase == "won" or run.act > ELExpeditionRun.ACTS, "beyond": run.act > ELExpeditionRun.ACTS and run.phase == "won", "shards": run.shards.size(),
		"foe": str(run.opponent_at(run.current).get("id", "")), "avenged": run.nemesis_done, "act": run.act, "floor": int(run._nodes.get(run.current, {}).get("floor", 0)), "duels": duels,
		"life": run.health, "pages": run.deck.size(), "champion": run._champion_text(), "inscriptions": run.engraving_count(),
		"potency": ELExpeditionBuilds.potency(profile, run.deck, run.relics) if version >= 17 else 0, "relics": run.relics,
		"told": _told, "different": _different(run.deck), "foreign": run.deck.filter(func(card: String) -> bool: return ELExpeditionThemes.foreign(profile, card, str(run.preset.faction))).size(),
		"added": ELExpeditionThemes.added(run.deck, run.preset.cards).size(), "theme": run.book_theme(),
		"shared": 0 if run.book_theme().is_empty() else run.deck.filter(func(card: String) -> bool: return card in ELExpeditionThemes.all(profile)[run.book_theme()]).size(),
		"wanted": run.deck.filter(func(card: String) -> bool: return card in ELExpeditionThemes.all(profile)[plan.trim_prefix("theme-")]).size() if plan.begins_with("theme-") else 0, "deck": run.deck}

func _different(deck: Array[String]) -> int:
	var seen := {}
	for card: String in deck: seen[card] = true
	return seen.size()

func _try_book(run: ELExpeditionRun) -> void:
	if not _arg("pages").is_empty():
		run.deck.clear()
		for pair: String in _arg("pages").split(","):
			for copy in int(pair.get_slice(":", 1)): run.deck.append(pair.get_slice(":", 0))
		run.engravings.clear()
		for pair: String in _arg("marks").split(",", false): run.engravings[pair.get_slice("=", 0)] = [pair.get_slice("=", 1)] as Array[String]
	for pair: String in _arg("swap").split(",", false):
		var at := run.deck.find(pair.get_slice(":", 0))
		if at >= 0: run.deck[at] = pair.get_slice(":", 1)
	run.preset.cards = run.deck.duplicate()
	run.preset.skills = run.preset.skills.duplicate()
	for pair: String in _arg("skills").split(",", false):
		run.preset.skills[pair.get_slice(":", 0)] = int(pair.get_slice(":", 1))
		if int(pair.get_slice(":", 1)) < 0: run.preset.skills.erase(pair.get_slice(":", 0))

func _fight(run: ELExpeditionRun) -> String:
	ELCombatSearch.reset_caches()
	var duel := run.build_battle()
	if duel == null: return run.error
	duel.smart_sides.assign([0, 1])
	var steps := 0
	# A duel nobody can end is given up, as a player would.
	while duel.phase != ELDuel.Phase.FINISHED and steps < 1500 and duel.round_number <= 60:
		ELPracticeAI.step(duel)
		steps += 1
	if duel.phase != ELDuel.Phase.FINISHED:
		duel.phase = ELDuel.Phase.FINISHED
		duel.winner = 1
		duel.heroes[0].health = 0
	return "" if run.resolve_battle(duel) else run.error

func _room(run: ELExpeditionRun) -> String:
	var share := float(run.health) / run.max_health
	var best := ""
	var most := -INF
	for id: String in run.available():
		var value: float = {"treasure": 6.0, "event": 4.0, "shop": 3.0 if run.gold > 60 else 1.0, "fight": 2.5, "rest": 3.0, "elite": 3.5, "boss": 0.0}.get(str(run._nodes[id].kind), 0.0)
		if share < 0.55: value += float({"rest": 5.0, "shop": 1.0, "event": 1.0, "elite": -5.0, "fight": -2.0}.get(str(run._nodes[id].kind), 0.0))
		if value > most:
			most = value
			best = id
	return best

## How good a page is for the plan: strength for its cost, then what the plan wants.
func _worth(run: ELExpeditionRun, plan: String, card: String) -> float:
	var cost := maxi(0, ELExpeditionBuilds.cost(profile, card))
	var value: float = 1.0 + {"Rare": 0.6, "Unique": 1.2}.get(str(profile.table("CombatSpells")[card].get("Rarity", "")), 0.0)
	var creature := ELExpeditionBuilds.is_creature(profile, card)
	if creature:
		var row: Dictionary = profile.table("CombatCreatures")[card]
		value += clampf((maxi(0, int(row.get("Power", 0))) + maxi(0, int(row.get("Toughness", 0)))) / (1.0 + cost), 0.0, 3.0)
	if cost > 5: value -= 0.7
	match plan:
		"champion": value += 5.0 if run.champion.get("card", "") == card else 0.0
		"spells": value += 1.5 if ELBattleBoons.can_raise(profile, card, run.venomous(), run.fair()) else 0.0
		"venom": value += 4.0 if card in ELBattleBoons.GASES or card in ["HUNG", "RVHG", "CRHG"] else 0.0
		"wide": value += (1.5 if ELExpeditionThemes.foreign(profile, card, str(run.preset.faction)) else 0.0) - 1.5 * (run.deck.count(card) - int(card in run.deck and run.pending_card != card))
		"horde": value += (1.2 if creature else -0.5) + (1.0 if creature and str(profile.table("CombatCreatures")[card].get("Race", "")) == ELExpeditionBuilds.leading_race(profile, run.deck) else 0.0)
	if plan.begins_with("theme-") and card in ELExpeditionThemes.all(profile)[plan.trim_prefix("theme-")]: value += 4.0
	return value + 1.5 * run.card_engravings(card).size()

func _weakest(run: ELExpeditionRun, plan: String) -> String:
	var result: String = run.deck[0]
	for card: String in run.deck:
		if _worth(run, plan, card) < _worth(run, plan, result): result = card
	return result

func _pick(run: ELExpeditionRun, plan: String) -> String:
	var share := float(run.health) / run.max_health
	var goal := {"small": 8 if "restless_hourglass" in run.relics else 10, "spells": 16, "champion": 14}.get(plan, 16) as int
	var weakest := _weakest(run, plan)
	var best := {}
	var most := -INF
	for option: Dictionary in run.choices():
		if bool(option.get("disabled", false)): continue
		var id := str(option.id)
		var prefix := id.get_slice(":", 0)
		var card := str(option.get("card", ""))
		var value := 0.0
		if option.has("relic"):
			var at: int = RELICS.get(plan, RELICS.signs if plan.begins_with("theme-") else RELICS.spells).find(str(option.relic))
			value = 20.0 - at if at >= 0 else 9.0
		else:
			match prefix:
				"card", "library_card": value = 3.0 * _worth(run, plan, card) + (5.0 if option.has("inscription") else 0.0) - (_worth(run, plan, weakest) * 3.0 if run.deck.size() >= goal else 2.0)
				"buy_card": value = 7.0 if plan.begins_with("theme-") and _worth(run, plan, card) > 5.0 else -1.0
				"seek": value = 30.0 if plan.begins_with("theme-") and str(option.title) == ELExpeditionThemes.title(profile, plan.trim_prefix("theme-")) else -5.0
				"folio":
					for page: String in option.pages: value += _worth(run, plan, page)
					for page: String in option.out: value -= _worth(run, plan, page)
					value = 2.0 + 1.5 * value
				"add": value = 8.0 if run.deck.size() < goal else 1.0
				"replace": value = 6.0 if card == weakest else 0.0
				"remove", "shop_remove", "cut_page", "purge": value = (7.0 + (3.0 if plan == "small" else 0.0) if run.deck.size() > goal else -2.0) + (1.0 if card == weakest else 0.0)
				"fallen": value = 6.0 + _worth(run, plan, card)
				"portal_enter": value = 5.0
				"shard": value = 25.0 if "--shards" in OS.get_cmdline_user_args() else -5.0
				"heal", "recover", "mend", "shop_heal", "feast_heal", "feast_meal", "cartographer_heal", "oath" when run.building():
					# Every duel starts at full life: these make that more.
					value = {"heal": 5.5, "mend": 2.5, "feast_meal": 3.0}.get(prefix, 4.0)
				"heal", "recover", "mend", "shop_heal", "feast_heal", "feast_meal", "cartographer_heal": value = 14.0 * (1.0 - share) + (2.0 if prefix == "heal" else 0.0)
				"train", "forge_train": value = 6.0
				"shop_prepare", "feast_prepare": value = 3.0
				"engrave_select": value = {"signs": 16.0, "small": 9.0}.get(plan, 5.0 if run.phase == "rest" else 7.0)
				"engrave": value = 2.0 * run.deck.count(card) - 0.3 * ELExpeditionBuilds.cost(profile, card) + 5.0
				"champion_select": value = (17.0 if plan == "champion" else 7.0 if plan != "plain" and "--lone" not in OS.get_cmdline_user_args() else -5.0) if run.champion.is_empty() else -5.0
				"champion": value = 4.0 + run.deck.count(card) - 0.4 * absf(ELExpeditionBuilds.cost(profile, card) - 3.5) - (6.0 if "NoAttack" in ELCatalog.flags(profile.table("CombatCreatures")[card]) else 0.0)
				"champion_drill": value = 6.5 if plan == "champion" else 4.0
				"drill": value = 12.0 if plan == "champion" else 6.0
				"trait": value = {"Fly": 13.0, "Trample": 11.0}.get(id.get_slice(":", 1), 9.0)
				"keystone": value = 11.0
				"study": value = 5.0
				"skip", "leave", "enter_guardian": value = 0.5
				"skip_keystone", "skip_relic": value = 0.2
				"back", "swap_select", "opening_select", "reroll_reward", "suppress_opening", "suppress_power", "craft_select", "broker_select", "refocus", "challenge": value = -3.0
				"elite": value = 9.0 if id == "elite:shard" and "--shards" in OS.get_cmdline_user_args() else 6.0 if id == "elite:standard" else 1.0
				_: value = 2.0
		if value > most:
			most = value
			best = option
	return str(best.get("id", ""))
