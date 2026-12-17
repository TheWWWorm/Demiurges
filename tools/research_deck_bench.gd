extends "res://../tools/global_spells_effects_check.gd"
## Equal research budgets, same duel engine, both seats. Args after -- are
## shard index, shard count, seeds per matchup, combat search budget and
## optional "fixed" for paired trials against starter and practice books,
## or "practice" to test full research against practice tier 5 alone.
## "faction" compares the current planner and the original faction planner
## against the same frozen faction opponents at full research (FIXED 4).
## A sixth argument selects a faction or "all" at full research.
## A seventh sets the starting trial, for independent validation draws.
## Example: -- 0 1 6 15000 direct Green
const COLORS := ["Red", "Green", "Black", "Blue"]

# Frozen 15-slot books from the uniform planner at these two research budgets.
# All non-cantrips here are single research grants, with no paid runes. They
# come from the ruleset's first version (several spells to a node).
# RESEARCH_LUCK (environment) sets the lords' luck.
const BASELINE := {
	160: {
		"Black": "PTRS MCWU MCWO MCWO RFPT ENFL ENFL MCWY ENRG TWEN MCWO FRGS TWEN JRRG JRRG",
		"Blue": "AVAS AVSC AVSC AVSC FOGG STAT AVMK CURS SCSK WLWD MALS LSDS WLBZ WLAR LSUS",
		"Green": "MYHO ANTN DRFR SPFG TNSA TIWR TIWR CMBN MAHO SHCL SHCL DNFR GRTN TANT MNDP",
		"Red": "ORSH KBSH STRT STRT WLBR FRWA FRWA PRAT DMRT ZAPP ZAPP DRAT PLMR LSST LSST",
	},
	100000: {
		"Black": "MLFI WKHR RZMN MCWY FMFI WLDG CLFR CTMN MNHP BRAB PTRS MXHP IRRT TPLF WETX",
		"Blue": "SWHL WTEL AMNS AVMK CURS WTLK BUDG WRSP WLBZ RDDG SHSP RVHL EREL GBGN FLOD",
		"Green": "BEHD MTPT MAHO SWSN GRTN TNSA GIFG MOTI GRFG LSHE DRFR SPWB BHMO MYHO ENVM",
		"Red": "CCLP OREL FRBL KBWR RNST ORGD ANHL GROG OGKN BATT DRAT SHWL PRAT COMT NWLF",
	},
}

const FACTION := {
	"Black": "CTMN MXHP MLFI MCWY FMFI WLDG TPLF MNHP WKHR BRAB BGVL STTX WETX PTRS CLFR",
	"Blue": "SWHL CHCM WLBZ AVMK FLOD RVHL BUDG AMNS SHSP RDDG CURS GBGN EREL WRSP PSBR",
	"Green": "BHMO MYHO GRFG GIFG SWSN TNSA GRTN MOBE BEHD DOMN TRSN LSHE BHWR MAHO STWO",
	"Red": "BATT KBWR DRAT NWLF SHWL ORGD ORSH VBAT GBAT PRAT FRBL GROG OGKN RNST COMT",
}

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty(): args = PackedStringArray(["0", "1", "6", "15000"])
	if args.size() < 4 or int(args[0]) < 0 or int(args[0]) >= int(args[1]) or int(args[2]) < 1:
		printerr("Expected shard index, shard count, seeds and budget.")
		quit(1)
		return
	var focus := args[5] if args.size() > 5 else ""
	var start := int(args[6]) if args.size() > 6 else 0
	var practice_only := args.size() > 4 and args[4] == "practice"
	var faction := args.size() > 4 and args[4] == "faction"
	var fixed := faction or practice_only or (args.size() > 4 and args[4] == "fixed")
	profile = ELProfile.new()
	var paths: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json"))
	if not profile.mount("el1", paths.el1) or not _world():
		quit(1)
		return
	ELFirstResearch.configure(state, true)
	ELCombatSearch.smart_engine_budget = int(args[3])
	ELCombatSearch.smart_engine_ms = 0
	ELCombatSearch.smart_engine_beyond = 0
	var serial := 0
	for points: int in ([100000] if faction or practice_only or not focus.is_empty() else [160, 100000]):
		var books := {}
		var level := 5 if points == 160 else 9
		for color: String in COLORS:
			state.players[b].color = color
			state.players[b].erase("research")
			var hero := _hero(b)
			var starter := _player(color, hero, level)
			var record := ELFirstResearch.data(state, b)
			record.seed = int(OS.get_environment("RESEARCH_LUCK"))
			ELFirstResearch._find(state, b)
			record.points = points
			while true:
				var step := ELFirstResearch.ai_next(state, b)
				if step.is_empty() or not ELFirstResearch.research(state, b, step).is_empty(): break
			var before := _baseline(color, points, level, faction)
			ELFirstResearch.ai_take(state, hero)
			var practice := "PR%s5" % {"Red": "R", "Blue": "U", "Green": "G", "Black": "B"}[color]
			books[color] = [_player(color, hero, level), before, starter,
				{"faction": color, "deck": practice, "level": level, "skills": {}}]
			print("BOOK ", points, " ", color, " ", record.learned.size(), " ", hero.cards, " vs ", before.cards)
		for trial in range(start, start + int(args[2])):
			for color: String in COLORS:
				if not focus.is_empty() and focus != "all" and color != focus: continue
				for opponent: String in COLORS:
					serial += 1
					if (serial + trial + int(points == 160) * 3) % int(args[1]) != int(args[0]): continue
					# Reverse matchups use the same draw seed, so identical
					# builders score exactly 50% over a complete round robin.
					var pair := [color, opponent]
					pair.sort()
					var seed_value := hash([points, trial + (200 if fixed else 100), pair[0], pair[1]]) & 0x7fffffff
					var rivals := [1] if faction or not fixed else ([3] if practice_only else [2, 3])
					for rival: int in rivals:
						for version in (2 if fixed else 1):
							for seat in 2:
								var players := [books[color][version], books[opponent][rival]]
								if seat: players.reverse()
								var winner := _fight(players, seed_value)
								if winner == -2:
									quit(1)
									return
								var result := "D" if winner < 0 else ("W" if winner == seat else "L")
								var label := "%d %s %s %d %d" % [points, color, opponent, trial, seat]
								if fixed: print("FIXED ", label, " ", 4 if faction else rival, " ", version, " ", result)
								else: print("RESULT ", label, " ", result)
	state.close()
	ELPracticeAI.finish()
	print("DONE")
	quit()

func _player(color: String, hero: Dictionary, level: int) -> Dictionary:
	return {"faction": color, "cards": hero.cards.duplicate(), "level": level, "skills": {},
		"rune_uses": ELFirstResearch.battle_runes(state, hero, hero.rune_uses),
		"free_casts": ELFirstResearch.free_slots(state, hero, hero.cards)}

func _baseline(color: String, points: int, level: int, faction := false) -> Dictionary:
	var cards := Array(str(FACTION[color] if faction else BASELINE[points][color]).split(" "))
	var free: Array[bool] = []
	var uses: Array[int] = []
	for code: String in cards:
		var basic := ELRunes.unlimited(profile, {"type": "hero"}, code)
		free.append(not basic)
		uses.append(-1 if basic else 1)
	return {"faction": color, "cards": cards, "level": level, "skills": {}, "rune_uses": uses, "free_casts": free}

func _fight(players: Array, seed_value: int) -> int:
	var duel := ELDuel.new()
	if not duel.start(profile, seed_value, {"players": players, "adventure": true}):
		push_error(duel.error)
		return -2
	duel.smart_sides.assign([0, 1])
	for i in 600:
		if duel.phase == ELDuel.Phase.FINISHED: return duel.winner
		if duel.round_number > 40: break
		var command := ELCombatSearch.think(duel)
		if command.is_empty() or not ELCombatSearch.apply(duel, command):
			push_error("Rejected move " + str(command) + duel.error)
			return -2
	return -1
