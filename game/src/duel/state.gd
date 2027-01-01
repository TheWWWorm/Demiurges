class_name ELDuel
extends RefCounted
signal changed
signal event(data: Dictionary)
## Presentation boundaries around the synchronous combat resolution.
signal combat_started
signal attack_resolved(id: int, resting: bool)
signal turn_cleanup
signal combat_finished

enum Phase { ATTACK, DEFENCE, FINISHED }
var profile: ELProfile
var hero_template: Dictionary = {}
var heroes: Array[Dictionary] = []
var creatures: Dictionary = {}
var attacks: Array[int] = []
var blocks: Dictionary = {}
var history: Array[Dictionary] = []
## A lookahead copy: what happens is neither recorded nor announced, since
## nothing watches it and the search plays many thousands of commands.
var searching := false
## Only on a lookahead's copy: the channels each side gave up to bring its
## creatures out of the plane (ELCombatSearch.smart_engine_gift).
var channels_given: Array[int] = [0, 0]
## Viewer whose hidden information has already been sampled on this search line.
var search_viewer := -1
var phase := Phase.ATTACK
var attacker := 0
var round_number := 1
var winner := -1
var next_id := 2
var next_enchantment := 1
## Explicit removal batches and nested leave callbacks settle retained damage
## only after their complete modifier change has finished.
var _removal_batch := 0
var _leave_depth := 0
var _turn_end_dispatch := false
var turn_serial := 0
var rng_state := 212
## Remake option "smarter computer players": sides whose computer opponent
## searches further with steady judgement (ELCombatSearch). Read only by the
## opponent's think; not saved (each battle sets it from the settings).
var smart_sides: Array[int] = []
var error := ""
var load_note := ""
var setup: Dictionary = {}
## Second-game spell-jammer traps: hidden hero enchantments that no dispel removes.
const TRAPS := ["OST1", "OST2", "OST3"]
## Pale revival's second target: graveyard side * GRAVE_SIDE + index.
const GRAVE_SIDE := 1000
## EL1 player variables 2 (positive) and 3 (negative): each listed
## enchantment's attach raises its caster's counter and its detach lowers it
## through (census of every call; e.g. Flood). The
## turn entry shows PosRune/NegRune at the acting hero while either is set.
const EL1_POS_RUNE_SOURCES := ["ANFR", "BASO", "BLKD", "BROT", "CMBN", "COPL", "CRBL", "DMRD", "DNFR", "DOMN", "DRFR",
	"ENLH", "ENRG", "ENWO", "FRBL", "FRGS", "FTDS", "HAST", "HOAM", "IMML", "JYHD", "LMWD", "LSHE", "MNTX", "RBRT", "RNST",
	"RPST", "SACR", "SCBR", "SMGS", "SPLK", "SPWB", "STWO", "TRLB", "VTLY", "WRBN"]
const EL1_NEG_RUNE_SOURCES := ["CNAR", "DPGS", "DRGS", "ENVM", "FLOD", "LSDS", "MNBN", "MNTH", "SFGS", "SMOK", "SPTR",
	"STSI", "STTX", "SWSN", "TRSN", "WETX"]
## EL2 hero variables 2 (positive) and 3 (negative), raised by each listed
## enchantment's attach and lowered by its detach through, on the
## caster's record. The turn transition shows PosRune/NegRune
## the acting hero while either is non-zero (sites).
const EL2_POS_RUNE_SOURCES := ["ANFR", "BASO", "BLKD", "BROT", "CMBN", "COPL", "CRBL", "DMRD", "DNFR", "DOMN", "DRFR",
	"ENBR", "ENRG", "ENWO", "FRBL", "FRGS", "FTDS", "HAST", "HOAM", "IMML", "JYHD", "LFGR", "LMWD", "LSHE", "MNTX", "OEXC",
	"OST1", "OST2", "OST3", "PLSL", "RBRT", "RNST", "RPST", "SACR", "SCBR", "SMGS", "SPLK", "SPWB", "STSK", "STWO", "TRLB",
	"VTLY", "WRBN"]
## Creature variable 0 / 1 writers (attach +1, detach -1), from the setter
## census. EL1: 22 / 11 classes plus the Wall
## Illusion spec mark (the `witched` hold, see _witch_wall). EL2 adds its own
## cards and has no spec-mark writer. Alien Lace is never instantiated.
const EL1_CREATURE_POS_RUNE_SOURCES := ["AILK", "CLFR", "DELS", "ETAM", "LSST", "MGHT", "PSBR", "REDR", "SCSK", "SGHT",
	"SHCL", "SHFR", "SHSK", "SLRP", "SPBA", "SPWR", "STAT", "STRG", "TGSK", "THIF", "UPGD", "WTLK"]
const EL1_CREATURE_NEG_RUNE_SOURCES := ["BWIT", "DISM", "DWND", "FAIL", "IMMB", "IRRT", "MDNS", "PALN", "RDIS", "TWEN",
	"WEAK", "WNPZ"]
const EL2_CREATURE_POS_RUNE_SOURCES := ["AILK", "ALNS", "CLFR", "DELS", "ENBR", "ETAM", "LFGR", "LSST", "MGHT", "PRBN",
	"PRGD", "PSBR", "REDR", "SCSK", "SGHT", "SHCL", "SHFR", "SHSK", "SLRP", "SPBA", "SPWR", "STAT", "STRG", "STSK",
	"TGSK", "THIF", "UPGD", "WTLK"]
const EL2_CREATURE_NEG_RUNE_SOURCES := ["DISM", "DWND", "ENFL", "FAIL", "IMMB", "IRRT", "MDNS", "OCRP", "PALN", "RDIS",
	"TWEN", "WEAK", "WNPZ"]
const EL2_NEG_RUNE_SOURCES := ["ASST", "CNAR", "DPGS", "DRGS", "ENVM", "FLOD", "GCWR", "GEWR", "GSWR", "LCWR", "LEWR",
	"LSDS", "LSWR", "MNBN", "MNTH", "PLWP", "PRWR", "PRWT", "SFGS", "SMOK", "SPTR", "STSI", "STTX", "SWSN", "TRSN", "ESWS", "ETRS", "WETX",
	"WTX2"]
## EL1 - checks four concrete creature identifiers,
## not a general Race=Dragon attribute, during graveyard recovery.
const EL1_IMMORTAL_DRAGONS := ["BUDG", "BLDG", "GRDG", "RDDG"]
## Set while cleaving: a Pale creature then dies instead of dissipating.
var _plane_guard := false
## The ether the hero pays for the spell being resolved (cost, surcharges and X), which
## the Pale Redeemer's trap goes by; -1 for a cast that pays no cost.
var _spell_paid := -1
## Second-game battle scripts (ELBattleScripts), or null.
var scripts: ELBattleScripts
## On a lookahead copy that carries no scripts of its own: whether the duel
## it was made from had its scripts in combat (see scripts_in_combat).
var scripts_began := false
## What the battle scripts will do as each coming turn begins, as the smarter
## player's lookahead expects it (script_turns.gd): played on its copies, which
## carry no scripts that act on turns. Shared between copies, never changed.
var script_turns := {}
## On such a copy, the cards each hero held when a script last counted them.
var script_kept := [0, 0]
## On such a copy, the marks of the scripts' expected answers that are set,
## the creatures each hero has coming back to it, and what the scripts asked
## for that is still to be done (as in ELBattleScripts.queue).
var script_marks := 0
## The enchantments laid on each hero by a hand since the scripts were read,
## which a boss that counts its own does not count ([side, card] -> how many).
var script_laid := {}
var script_later: Array = [[], []]
var script_owed: Array[Dictionary] = []
var _paying_scripts := false
## Whether battle scripts act on this duel at turns or after its events
## (scripted casts, cards, ether): set when a script with such hooks is in
## play beyond the artifact tracker (ELBattleScripts.acts_on_turns), and the
## first time any script acts on the duel; kept by every lookahead copy.
## The compiled model has no such turns: a reading is then told incomplete.
var scripted_turns := false
## The caster of a script cast while its legality and effect resolve, or -1.
var _acting := -1
## A plain script cast (ExCastSpell) is being checked: the second game checks
## only the shape of its targets, so it may name a creature in the Colourless
## Plane, which a hand cast and ExCastSpellWithEffects may not.
var _plain_script_cast := false
## Hero damage kind: 1 skips redirection and feedback, 2 is raw (scripts,
## ether disturbance and backlash). Consumed by the next hero hit.
var _hero_damage_kind := 0
var _session: WeakRef
## A replay controller (ELCombatTutorial) that vets every action before it runs:
## gate_check(duel, action) may refuse it or redirect a cast to another hand
## index; gate_done(duel, action, ok) follows each vetted action.
var gate: Object = null
## Serial of the next card put into a hand (the original's per-battle card id),
## tracked in each hero's `hand_ids` when the start options ask for card ids.
var next_card := 0
## Second game (update 1.03): the hero whose spell, strike or creature is
## making the other hero discard right now (-1: none); the discarded cards
## that answer it are ELCatalog.DISCARD_SUMMONS and DISCARD_RETORTS.
var _discard_cause := -1
## The public action being resolved, used only to describe its outcomes.
var _log_source_card := ""
## Combat specialisations the rules settle before the blow they change (#344):
## the kobold and aviak masteries' double damage and the hornet mastery's
## first strike. Their announcement (the hero's specialisation effect, the
## log line) waits for that creature's next strike, which the combat shows at
## its impact, so it never tells the outcome while the figures still close
## in. Creature id -> held "spec" events.
var _strike_specs := {}
## The wall masteries' doom on an attacker, announced when the attacker's
## destroy flag takes it after the fight rather than as the fight opens.
var _doom_specs := {}

## Campaign battles share the mission variables and difficulty with their
## adventure session (held weakly; the session owns the encounter).
func attach_session(session: RefCounted) -> void:
	_session = weakref(session) if session != null else null

func adventure_session() -> Variant:
	return _session.get_ref() if _session != null else null

func start(data: ELProfile, seed_value := 212, options: Dictionary = {}) -> bool:
	# Check opt-in field types before the legacy setup reads or coerces them.
	var opening_problem := _opening_options_error(data, options)
	if not opening_problem.is_empty(): return _fail(opening_problem)
	var previous_profile := profile
	var previous_note := load_note
	profile = data
	error = ""
	load_note = ""
	if not ELAllodsArenas.known(profile, options.get("arena", "Green.001")):
		return _fail("Missing battlefield.")
	var prepared: Array[Dictionary] = []
	for side in 2:
		var choice: Dictionary = options.get("players", [{}, {}])[side]
		var faction := String(choice.get("faction", "Red"))
		if not ELCatalog.faction_known(profile, faction): return _fail("Unknown faction: " + faction)
		var name := String(choice.get("hero", ELCatalog.default_hero(data, faction)))
		var template: Dictionary = profile.table("HeroTemplates").get(name, {})
		if template.is_empty(): return _fail("Missing hero template: " + name)
		var cards: Array = choice.get("cards", ELCatalog.deck(profile, String(choice.get("deck", ELCatalog.STARTERS.get(faction, ""))))).duplicate()
		# Second-game adventure battles copy each side's book as it stands and
		# never refuse an empty one; that hero simply draws nothing. Duel mode
		# books are full (the deck editor keeps 16).
		if cards.is_empty() and not (options.get("adventure", false) and profile.id == "el2"): return _fail("A spellbook cannot be empty.")
		var resource_level := int(choice.get("resource_level", 1))
		var sandbox_book := ELDuelCosts.sandbox(profile, resource_level)
		for card: String in cards:
			if ELCatalog.rule(profile, card).is_empty(): return _fail("Spell is not available yet: " + card)
			if not options.get("adventure", false):
				if ELCatalog.adventure_only_card(profile, card): return _fail("This spell is only available in adventure battles: " + card)
				var colour := String(profile.table("CombatSpells")[card].get("Color", ""))
				var allowed := ELDuelCosts.spell_allowed(profile, card, faction, resource_level) if sandbox_book else _book_colour(colour, faction)
				if not allowed: return _fail("Spell belongs to another faction: " + card)
		var level := int(choice.get("level", template.get("Level", 1)))
		if not profile.table("CombatManaIncome").get("1", {}).has("Level%d" % level): return _fail("Unsupported hero level.")
		var skill_values: Variant = choice.get("skills", ELHeroSkills.from_template(profile, template))
		if not ELHeroSkills.valid_ranks(profile, skill_values): return _fail("Invalid hero skills.")
		var skills := {}
		for code: String in skill_values: skills[code] = int(skill_values[code])
		var health := int(template.BaseHealth) + int(template.HealthIncrease) * level
		if options.get("adventure", false):
			health = maxi(1, int(choice.get("health", health)))
		elif skills.has("HEAL"):
			health = int(health * [1.1, 1.2, 1.3][skills.HEAL] + 0.5)
		prepared.append({"id": side, "health": health, "maximum": health, "fallen": false, "mana": 0,
			"channels": 0, "level": level, "hand": [], "hand_slots": [], "deck": cards, "drawn": [], "grave": [], "turns": 0,
			"faction": faction, "template": name, "skills": skills, "kind": "hero", "enchantments": []})
		if options.get("adventure", false):
			var shape := String(choice.get("shape", ""))
			if not shape.is_empty() and not profile.table("Shapes").has(shape): return _fail("Missing hero shape: " + shape)
			prepared[-1].shape = shape
			prepared[-1].kind = choice.get("kind", "hero")
			prepared[-1].title = choice.get("title", name)
			# The hero's own level when difficulty or a fort moved the battle level.
			if choice.get("map_level") is int: prepared[-1].map_level = int(choice.map_level)
			if choice.has("monster_name"):
				if choice.monster_name is not String or not ELLuaSave._integer(choice.get("monster_difficulty"), 0, 4) or choice.get("kind") != "monster" or ELFirstMonsters.appearance(profile, choice.monster_name, int(choice.monster_difficulty)).is_empty(): return _fail("Missing neutral creature appearance.")
				prepared[-1].monster_name = choice.monster_name
				prepared[-1].monster_difficulty = int(choice.monster_difficulty)
		if not ELSpecs.valid(profile, choice.get("specialization", "NONE")): return _fail("Unknown hero specialization.")
		ELSpecs.prepare(prepared[-1], choice)
		prepared[-1].spell_uses = ELSpellCharges.initial(profile, prepared[-1], bool(options.get("adventure", false)), choice)
		# First game: cantrips waiting under bought spells (ELRunes.under).
		var under: Variant = choice.get("rune_under", [])
		if profile.id == "el1" and under is Array and under.size() == cards.size(): prepared[-1].rune_under = under.duplicate()
		# First game, research rules: the slots that entered with a free cast
		# (ELFirstResearch.free_slots); only shown, the cast is in spell_uses.
		var free: Variant = choice.get("free_casts", [])
		if profile.id == "el1" and free is Array and free.size() == cards.size() and free.has(true): prepared[-1].free_casts = free.duplicate()
		if not ELSpellCharges.valid(profile, prepared[-1]): return _fail("Invalid starting spell charges.")
		prepared[-1].artifacts = []
		prepared[-1].artifact_uses = 0
		for item: Variant in choice.get("artifacts", []):
			var entry := artifact_entry(profile, item)
			if entry.is_empty(): return _fail("Artifact is not available yet: " + str(item.get("name", "") if item is Dictionary else item))
			prepared[-1].artifacts.append(entry)
	var script_list: Variant = options.get("scripts", [])
	if script_list is not Array: return _fail("Invalid battle scripts.")
	for entry: Variant in script_list:
		if entry is not Dictionary or entry.get("name") is not String or entry.get("side") not in [0, 1]: return _fail("Invalid battle scripts.")
	if not script_list.is_empty() and profile.id != "el2": return _fail("Battle scripts belong to the second game.")
	# The side taking the first attack phase (decided by the caller: Duel-mode
	# coin flip or the adventure home-terrain rule).
	if options.get("first_side", 0) is not int or int(options.get("first_side", 0)) not in [0, 1]: return _fail("Invalid first side.")
	if options.get("script_variables", {}) is not Dictionary or options.get("script_difficulty", 1) not in [0, 1, 2]: return _fail("Invalid battle script settings.")
	if options.get("opening_interleave", -1) not in [-1, 0, 1]: return _fail("Invalid opening order.")
	# An opt-in adventure opening uses the same finite book slots as normal
	# draws. Validate the whole plan before replacing a live duel's state.
	opening_problem = opening_slots_error(data, options, prepared, true)
	if opening_problem.is_empty() and options.has("boons"): opening_problem = ELBattleBoons.problem(data, options.boons)
	if not opening_problem.is_empty():
		profile = previous_profile
		load_note = previous_note
		return _fail(opening_problem)
	# Prepared events retain their original semantics. Optional weekly events
	# implement the descriptions, including the corrected artifact timing.
	var opening_event: Variant = options.get("combat_event", "")
	if not ELAstronomicalEvents.valid_battle(profile.id, options):
		return _fail("Unsupported opening combat event.")
	if options.get("card_ids", false):
		for hero: Dictionary in prepared: hero.hand_ids = []
	heroes = prepared
	hero_template = profile.table("HeroTemplates")[heroes[0].template]
	setup = options.duplicate(true)
	# The first game on the second game's card balance (ELSecondBalance); a
	# resumed battle goes on with the balance it began with.
	setup.erase("second_balance")
	if ELSecondBalance.active(profile): setup.second_balance = true
	rng_state = seed_value & 0xffffffff
	creatures.clear()
	attacks.clear()
	blocks.clear()
	history.clear()
	phase = Phase.ATTACK
	attacker = first_side()
	round_number = 1
	winner = -1
	next_id = 2
	next_enchantment = 1
	turn_serial = 0
	next_card = 0
	if scripts != null: scripts.close()
	scripts = null
	if not script_list.is_empty():
		# Script states load and initialise before the opening hands.
		scripts = ELBattleScripts.new(self)
		scripts.local_variables = options.get("script_variables", {}).duplicate()
		scripts.difficulty = int(options.get("script_difficulty", 1))
		scripts.load_all(script_list)
	# Both sides open with five cards; the second side's sixth arrives with the
	# normal draw at the start of its first turn (EL1, EL2).
	# Both originals alternate the sides card by card, side 0 first (EL1
	# EL2); `opening_interleave` names the side drawing
	# first when a replay maps the original sides differently, and -1 deals
	# side by side.
	var first_draw := int(options.get("opening_interleave", 0))
	if first_draw >= 0:
		for i in 5:
			for side in [first_draw, 1 - first_draw]: _opening_draw(side, i)
	else:
		for side in 2:
			for i in 5: _opening_draw(side, i)
	# EL1 then rolls the battle's combat event once when none was
	# preset. The shipped picker always answers "no event", so only
	# the generator step remains.
	if profile.id == "el1" and String(opening_event).is_empty(): random_index(1)
	if EL1_ARTIFACT_ROUND_EVENTS.has(opening_event):
		_artifact_event_opening(String(opening_event))
	elif not String(opening_event).is_empty():
		_emit({"kind": "combat_event", "code": opening_event})
	# First-game player global spells take effect as the battle starts.
	for side in 2:
		var effects: Variant = options.get("players", [{}, {}])[side].get("global_effects", [])
		if not effects is Array: return _fail("Invalid global spell effects.")
		for code: Variant in effects:
			if profile.id != "el1" or not code in GLOBAL_BATTLE_EFFECTS: return _fail("Invalid global spell effects.")
			_global_start(side, str(code))
	_begin_attack(false)
	return true

## The optional field is an initial deal instruction, not a continuing hand
## invariant. Restore checks the same shape and slot identity, but a spell
## may legitimately have been cast, discarded, or exhausted since startup.
static func opening_slots_error(data: ELProfile, options: Dictionary, combatants: Array, starting := false) -> String:
	if not options.has("opening_slots"): return ""
	var problem := _opening_options_error(data, options)
	if not problem.is_empty(): return problem
	if combatants.size() != 2: return "Opening spells require one book slot per hero."
	var slots: Array = options.opening_slots
	for side in 2:
		var slot: int = slots[side]
		if slot < 0: continue
		var hero: Variant = combatants[side]
		if hero is not Dictionary or hero.get("kind", "hero") is not String or str(hero.get("kind", "hero")) != "hero":
			return "Only ordinary heroes can prepare an opening spell."
		var book: Variant = hero.get("deck")
		if book is not Array or slot >= book.size(): return "The opening spell is not in this hero's book."
		if starting:
			var weights := ELSpellCharges.available(hero)
			if slot >= weights.size() or weights[slot] <= 0:
				return "The opening spell has no available charge."
	return ""

static func _opening_options_error(data: ELProfile, options: Dictionary) -> String:
	if not options.has("opening_slots"): return ""
	if data == null or data.id != "el2" or options.get("adventure") is not bool or not bool(options.adventure):
		return "Opening spells require an Etherlords II adventure duel."
	if options.get("puzzle_fixed_hands", false) is not bool or bool(options.get("puzzle_fixed_hands", false)):
		return "Opening spells cannot change a fixed-hand puzzle."
	var slots: Variant = options.opening_slots
	if slots is not Array or slots.size() != 2:
		return "Opening spells require one book slot per hero."
	for slot: Variant in slots:
		if slot is not int or int(slot) < -1: return "Invalid opening spell slot."
	return ""

## Preserve four natural opening draws. The fifth supplies the nominated
## spell only when no real book copy has arrived yet. It reserves one use
## and joins the normal draw cycle; nothing is cast or generated for free.
func _opening_draw(side: int, index: int) -> bool:
	if index != 4 or not setup.has("opening_slots"): return _draw(side)
	var slot: int = setup.opening_slots[side]
	if slot < 0: return _draw(side)
	var hero: Dictionary = heroes[side]
	var card: String = hero.deck[slot]
	for place in hero.hand.size():
		if hero.hand[place] == card and int(hero.hand_slots[place]) >= 0: return _draw(side)
	# Startup scripts use the ordinary hooks. Should a future script have
	# consumed this reservation, fall back rather than creating a free copy.
	var weights := ELSpellCharges.available(hero)
	if weights[slot] <= 0 or hero.drawn.has(slot): return _draw(side)
	# A normal EL2 draw takes one RNG step. Keep the opposing opening and
	# subsequent shared random state aligned for otherwise identical seeds.
	random_index(1)
	hero.drawn.append(slot)
	_give_card(side, card, slot, true)
	_emit({"kind": "draw", "side": side, "card": card})
	return true

const GLOBAL_BATTLE_EFFECTS := ["LGWR", "RLWP", "FRGF", "HSTL"]
const EL1_ARTIFACT_ROUND_EVENTS := {"ARUE": 1, "ARUL": -1}
## The events that may strike by chance as a turn begins.
const EL1_TURN_EVENTS := ["CRDS", "ADMN", "CRRG", "ENDS"]

## EL1 applies the battle-opening event to each side's artifact
## usable-from round, clamped at zero. The binary's ARUE/ARUL signs
## contradict the event descriptions; preserve the inspected executable
## behavior rather than silently exchanging their labels.
func _artifact_event_opening(code: String) -> void:
	var shift: int = EL1_ARTIFACT_ROUND_EVENTS[code]
	if setup.get("astronomical_events", false): shift = -shift
	for hero: Dictionary in heroes:
		for item: Dictionary in hero.artifacts:
			item.ready_round = maxi(0, int(item.ready_round) + shift)
	_emit({"kind": "combat_event", "code": code})

## Lightning Wrath: 3 damage to the opponent hero (through its protections);
## Channel Warp: the opponent starts one ether channel down; Gifts of the Forest:
## a Tree Snake for the owner; Hypnotism: Hostile Environment for the owner.
func _global_start(side: int, code: String) -> void:
	_emit({"kind": "global_spell", "side": side, "spell": code})
	match code:
		"LGWR": _hurt_hero(1 - side, 3)
		"RLWP": heroes[1 - side].channels -= 1
		"FRGF": _summon(side, "TRSN")
		"HSTL": _enchant("HOAM", side, side, {})

## A validated battle artifact: catalog name, effect code, charges and the first
## artifact round in which it may be used again.
static func artifact_entry(data: ELProfile, item: Variant) -> Dictionary:
	if item is not Dictionary or item.get("name") is not String: return {}
	if data.id == "el2": return _second_artifact_entry(data, item)
	if data.id != "el1": return {}
	var row: Dictionary = data.table("Artefacts").get(item.name, {})
	var spell := String(row.get("SpellType", ""))
	if row.is_empty() or not ELCatalog.ARTIFACT_EFFECTS.has(spell) or not data.table("CombatSpells").has(spell): return {}
	var charges: Variant = item.get("charges", int(row.get("MaxCharges", 0)))
	var ready_round: Variant = item.get("ready_round", int(row.get("FirstUsage", 0)))
	if charges is float and charges == floor(charges): charges = int(charges)
	if ready_round is float and ready_round == floor(ready_round): ready_round = int(ready_round)
	if charges is not int or ready_round is not int or charges < 0 or ready_round < 0: return {}
	return {"name": item.name, "spell": spell, "charges": charges, "ready_round": ready_round}

## Second game: the table's current charges, a
## generated artifact's own definition (its spell is cast free), and the Blank,
## listed with no charges and never usable.
static func _second_artifact_entry(data: ELProfile, item: Dictionary) -> Dictionary:
	var definition := {}
	var spell := ""
	var first := 0
	if item.has("custom"):
		definition = ELSecondArtifacts.custom_definition(data, item.custom)
		if definition.is_empty(): return {}
		spell = definition.spell
		first = int(definition.first)
		var rule := ELCatalog.rule(data, spell)
		if rule.is_empty() or rule.get("variable", false): return {}
	else:
		var row: Dictionary = data.table("Artefacts").get(item.name, {})
		spell = String(row.get("SpellType", ""))
		first = int(row.get("FirstUsage", 0))
		if row.is_empty() or not data.table("CombatSpells").has(spell) or not (ELCatalog.ARTIFACT_EFFECTS.has(spell) or spell == ELSecondArtifacts.BLANK_SPELL): return {}
	var charges: Variant = item.get("charges", int(definition.get("max", 0)) if item.has("custom") else ELSecondArtifacts.max_charges(data, item))
	var ready_round: Variant = item.get("ready_round", first)
	if charges is float and charges == floor(charges): charges = int(charges)
	if ready_round is float and ready_round == floor(ready_round): ready_round = int(ready_round)
	if charges is not int or ready_round is not int or charges < 0 or ready_round < 0: return {}
	if spell == ELSecondArtifacts.BLANK_SPELL: charges = 0
	var result := {"name": item.name, "spell": spell, "charges": charges, "ready_round": ready_round}
	if not definition.is_empty(): result.custom = definition
	return result

## The use rule of a battle artifact: the edition's artifact effect (Rod of
## Colossus also hits the rest of the target's side for 1, in both games), a generated
## artifact's spell rule, or nothing for the Blank.
func artifact_rule(item: Dictionary) -> Dictionary:
	if item.has("custom"):
		var spell_rule := ELCatalog.rule(profile, item.spell)
		var target := "none" if spell_rule.get("self", false) or spell_rule.get("opponent", false) else String(spell_rule.get("target", "none"))
		return {"effect": "spell", "target": target}
	if not ELCatalog.ARTIFACT_EFFECTS.has(item.spell): return {"effect": "none", "target": "none"}
	return ELCatalog.ARTIFACT_EFFECTS[item.spell]

## The artifact's shown name: the first game names it by its spell.
func artifact_title(item: Dictionary) -> String:
	if profile.id != "el2": return card_name(item.spell)
	return ELSecondArtifacts.title(profile, item)

## Rounds until the next use: the template's UsageGap or a generated artifact's own.
func _artifact_gap(item: Dictionary) -> int:
	if item.has("custom"): return int(item.custom.get("gap", 0))
	var gap := int(profile.table("Artefacts")[item.name].get("UsageGap", 0))
	if profile.id == "el1":
		match str(setup.get("combat_event", "")):
			"GAPI": gap += 1
			"GAPR": gap = maxi(0, gap - 1)
	return gap

## Artifact cadence counts full rounds shared by both heroes: each turn start
## advances the battle's turn counter, and both first turns are round one.
func artifact_round() -> int:
	return turn_serial / 2 + 1

## Uses of all artifacts are limited per battle: one, or 2/4/8 with Artificer.
func artifact_limit(side: int) -> int:
	var skills: Dictionary = heroes[side].get("skills", {})
	return [2, 4, 8][clampi(int(skills.ARTF), 0, 2)] if skills.has("ARTF") else 1

func artifact_error(side: int, index: int) -> String:
	if phase == Phase.FINISHED or side not in [0, 1] or side != active_side(): return "Artifacts can be used only by the acting hero."
	var list: Array = heroes[side].get("artifacts", [])
	if index < 0 or index >= list.size(): return "Select an artifact."
	var item: Dictionary = list[index]
	if item.spell == ELSecondArtifacts.BLANK_SPELL: return "A blank artifact cannot be used in combat."
	if int(item.charges) <= 0: return "This artifact has no charges left."
	if int(heroes[side].get("artifact_uses", 0)) >= artifact_limit(side): return "No more artifacts can be used in this battle."
	if int(item.ready_round) > artifact_round(): return "This artifact is recharging until round %d." % int(item.ready_round)
	var rule := artifact_rule(item)
	var use_in := String(profile.table("CombatSpells")[item.spell].get("UseIn", "Both"))
	if rule.get("phase") == "defence" and phase != Phase.DEFENCE: return "This artifact can be used only during defence."
	if (use_in == "Attack" and phase != Phase.ATTACK) or (use_in in ["Defence", "Defense"] and phase != Phase.DEFENCE): return "This artifact cannot be used in the current phase."
	if rule.get("phase", "attack") == "attack" and phase != Phase.ATTACK: return "This artifact can be used only while attacking."
	return ""

## Whether the artifact has something to be used on: artifacts with no legal
## target stay unlit, as in both originals (player report #321).
func artifact_has_target(side: int, index: int) -> bool:
	var list: Array = heroes[side].get("artifacts", [])
	if index < 0 or index >= list.size(): return false
	var item: Dictionary = list[index]
	if item.has("custom"):
		var spell_rule := ELCatalog.rule(profile, item.spell)
		var acting := _acting
		_acting = side
		var found := channel_error(item.spell, side).is_empty() and _spell_has_option(side, item.spell, spell_rule,
			func(target: int, choice: int) -> bool: return _cast_error(side, item.spell, spell_rule, target, choice).is_empty())
		_acting = acting
		return found
	if not ELCatalog.ARTIFACT_EFFECTS.has(item.spell): return false
	var rule: Dictionary = ELCatalog.ARTIFACT_EFFECTS[item.spell]
	var options: Array[Vector2i] = []
	match String(rule.target):
		"creature":
			for target: int in creatures: options.append(Vector2i(target, -1))
		"any":
			for target: int in [0, 1] + creatures.keys(): options.append(Vector2i(target, -1))
		"enchantment":
			for holder: int in [0, 1] + creatures.keys():
				for enchantment: Dictionary in entity(holder).enchantments: options.append(Vector2i(holder, int(enchantment.id)))
		"grave":
			for choice in heroes[side].grave.size(): options.append(Vector2i(side, choice))
		_: options.append(Vector2i(side if rule.get("self", false) else -1, -1))
	return options.any(func(option: Vector2i) -> bool: return artifact_target_error(side, item.spell, option.x, option.y).is_empty())

## Why `target` (and `choice`: enchantment ID or graveyard index) cannot receive this artifact.
func artifact_target_error(side: int, spell: String, target: int, choice := -1) -> String:
	if not ELCatalog.ARTIFACT_EFFECTS.has(spell): return "This artifact cannot be used in combat."
	var rule: Dictionary = ELCatalog.ARTIFACT_EFFECTS[spell]
	match rule.target:
		"creature":
			if not creatures.has(target) or not targetable(target): return "Select a creature."
		"any":
			if entity(target).is_empty() or not targetable(target): return "Select a creature or hero."
		"enchantment":
			var holder := find_enchantment(choice)
			if holder < 0 or holder != target or not dispellable(holder, _enchantment_by_id(holder, choice)): return "Choose an enchantment that can be removed."
		"grave":
			if target != side or choice < 0 or choice >= heroes[side].grave.size() or not profile.table("CombatCreatures").has(heroes[side].grave[choice]): return "Choose a creature in your graveyard."
	if rule.get("attacking", false) and not attacks.has(target): return "Select an attacking creature."
	if rule.get("control", false):
		if creatures[target].owner == side: return "Select an enemy creature."
		if attacks.has(target) or blocks.has(target): return "This creature is in combat."
	if (rule.effect == "summon" or rule.effect == "reanimate" or rule.get("control", false)) and army(side).size() >= 10: return "A hero can control at most ten creatures."
	return ""

## The same for the artifact at `index`, one made from a spell (which follows
## that spell's own target rules) included. Without a `choice` it answers
## whether `target` may be aimed at.
func artifact_choice_error(side: int, index: int, target: int, choice := -1) -> String:
	var list: Array = heroes[side].get("artifacts", [])
	if index < 0 or index >= list.size(): return "Select an artifact."
	var item: Dictionary = list[index]
	if not item.has("custom"):
		if choice < 0 and artifact_rule(item).target == "enchantment" and not entity(target).is_empty():
			var held := entity(target).enchantments as Array
			return "" if held.any(func(e: Dictionary) -> bool: return dispellable(target, e)) else "Choose an enchantment that can be removed."
		return artifact_target_error(side, item.spell, target, choice)
	var rule := ELCatalog.rule(profile, item.spell)
	var acting := _acting
	_acting = side
	var invalid := _target_error(item.spell, target) if choice < 0 else _cast_error(side, item.spell, rule, target, choice)
	_acting = acting
	return invalid

func use_artifact(side: int, index: int, target := -1, choice := -1) -> bool:
	if searching: return _use_artifact_now(side, index, target, choice)
	return _accept({"kind": "ability", "id": side, "key": "artifact:%d" % index, "target": target, "choice": choice, "amount": -1}, _use_artifact_gated.bind(side, index, target, choice))

func _use_artifact_gated(side: int, index: int, target: int, choice: int) -> bool:
	if gate == null: return _use_artifact_now(side, index, target, choice)
	var action := {"kind": "artifact", "side": side, "index": index, "target": target, "choice": choice}
	if not gate.gate_check(self, action): return _refused()
	var ok := _use_artifact_now(side, index, target, choice)
	gate.gate_done(self, action, ok)
	return ok

func _use_artifact_now(side: int, index: int, target := -1, choice := -1) -> bool:
	error = ""
	var invalid := artifact_error(side, index)
	if not invalid.is_empty(): return _fail(invalid)
	var item: Dictionary = heroes[side].artifacts[index]
	if item.has("custom"): return _use_custom_artifact(side, item, target, choice)
	var rule := artifact_rule(item)
	if rule.get("self", false): target = side
	invalid = artifact_target_error(side, item.spell, target, choice)
	if not invalid.is_empty(): return _fail(invalid)
	_spend_artifact_use(side, item)
	var shown := {"kind": "artifact", "side": side, "artifact": item.name, "card": item.spell, "target": target, "charges": item.charges}
	if profile.id == "el2": shown.title = artifact_title(item)
	_emit(shown)
	match rule.effect:
		"enchant": _enchant(item.spell, side, target, rule)
		"damage": _damage_with_splash(target, int(rule.amount), int(rule.get("splash_side", 0)))
		"destroy": _destroy(target, rule.get("no_regeneration", false))
		"dispel": _dispel(target, choice)
		"summon": _summon(side, item.spell)
		"heal":
			heroes[side].health += int(rule.amount)
			_emit({"kind": "heal", "target": side, "amount": int(rule.amount)})
		"reanimate":
			var revived: String = heroes[side].grave[choice]
			heroes[side].grave.remove_at(choice)
			_revive(side, revived)
		"bless":
			_bless(side, target, rule)
	_finish_action()
	return true

func _bless(side: int, target: int, rule: Dictionary) -> void:
	# Scroll of Blessing creates a removable enchantment. Its black modifiers
	# sleep in the Plane, and its caster remains available to enchantment rules.
	_enchant("WNBL", side, target, {"power": int(rule.power), "toughness": int(rule.toughness), "price": 0})

func _damage_with_splash(target: int, amount: int, splash: int) -> void:
	# The main hit may kill its target, so determine the rest of its side first.
	var splashed: Array[int] = []
	if splash > 0 and not entity(target).is_empty():
		var victim_side := target if target < 2 else int(creatures[target].owner)
		if victim_side != target: splashed.append(victim_side)
		for c: Dictionary in army(victim_side):
			if int(c.id) != target: splashed.append(int(c.id))
	_damage(target, amount)
	for id: int in splashed:
		if phase != Phase.FINISHED and not entity(id).is_empty(): _damage(id, splash)

## A generated (constructor) artifact casts its spell like a script cast, with
## no ether, hand card or caster specialisations, but with the artifact's
## presentation. Its target follows the spell's own rule.
func _use_custom_artifact(side: int, item: Dictionary, target: int, choice: int) -> bool:
	var rule := ELCatalog.rule(profile, item.spell)
	if rule.get("self", false): target = side
	if rule.get("opponent", false): target = 1 - side
	_acting = side
	var invalid := _cast_error(side, item.spell, rule, target, choice)
	if invalid.is_empty(): invalid = channel_error(item.spell, side)
	if not invalid.is_empty():
		_acting = -1
		return _fail(invalid)
	var traps := _sorcery_traps()
	_spend_artifact_use(side, item)
	_emit({"kind": "artifact", "side": side, "artifact": item.name, "card": item.spell, "target": target, "charges": item.charges, "title": artifact_title(item)})
	var stood: Array = [_enchantment_count(0, item.spell), _enchantment_count(1, item.spell)] if searching and not script_turns.is_empty() else []
	_resolve_spell(side, item.spell, rule, target, choice, 0, traps, false)
	if not stood.is_empty(): _note_laid(item.spell, stood)
	_acting = -1
	_finish_action()
	return true

## On a lookahead copy: what a hand just laid on the heroes (`script_laid`).
func _note_laid(card: String, stood: Array) -> void:
	for side in 2:
		var more := _enchantment_count(side, card) - int(stood[side])
		if more > 0: script_laid[[side, card]] = int(script_laid.get([side, card], 0)) + more

func _spend_artifact_use(side: int, item: Dictionary) -> void:
	if not setup.get("expert_artificer", true) or ELSpecs.roll(self, side, "ARTF") == 0:
		item.charges = int(item.charges) - 1
	item.ready_round = artifact_round() + _artifact_gap(item)
	heroes[side].artifact_uses = int(heroes[side].get("artifact_uses", 0)) + 1

func active_side() -> int:
	return attacker if phase == Phase.ATTACK else 1 - attacker

## The side whose spell is being validated or resolved: a script caster, else the acting hero.
func _me() -> int:
	return _acting if _acting >= 0 else active_side()

func cost(card: String) -> int:
	var base := int(profile.table("CombatSpells").get(card, {}).get("Cost", 999))
	if profile.id == "el1": base = ELAstronomicalEvents.cost(str(setup.get("combat_event", "")), str(profile.table("CombatSpells").get(card, {}).get("Class", "")), base)
	if profile.id == "el2":
		# Wardings: lesser +2 per copy, greater + the printed cost per copy.
		var printed := base
		var kind := str(profile.table("CombatSpells").get(card, {}).get("Class", ""))
		for ward: String in ELCatalog.WARDINGS:
			if ELCatalog.WARDINGS[ward][0] == kind: base += global_enchantment_count(ward) * (printed if ELCatalog.WARDINGS[ward][1] else 2)
	if str(profile.table("CombatCreatures").get(card, {}).get("Race", "")) == "Lamia":
		# Each Lamia summoner in play lowers every Lamia's cost by two, to at least one.
		var summoners := 0
		for c: Dictionary in creatures.values():
			if c.card == "LMWD": summoners += 1
		if summoners > 0: base = maxi(1, base - 2 * summoners)
	return base

func variable_power(card: String) -> bool:
	return bool(ELCatalog.rule(profile, card).get("variable", false))

## Whether `card` follows the second game's rules here (ELCatalog.second_rules):
## always in the second game, and in the first on its card balance.
func second_rules(card: String) -> bool:
	return profile.id == "el2" or profile.second_cards.has(card)

## Whether the battle's general rules (outside any one card) are the second
## game's: always in the second game, and in the first on its card balance,
## which the battle keeps from its start (setup "second_balance"). The first
## game's own content (its specialisations, artifacts, runes, spellbook and
## combat events) keeps its rules either way.
func second_battle() -> bool:
	return ELCatalog.second_battle(profile)

func channel_cost(card: String) -> int:
	return int(ELCatalog.rule(profile, card).get("channels_el2", 0)) if second_rules(card) else 0

func maximum_power(card: String) -> int:
	if not variable_power(card): return 0
	# Channel offers every value up to the caster's current health, which kills it.
	if ELCatalog.rule(profile, card).get("x_source") == "health": return maxi(0, int(heroes[active_side()].health))
	return maxi(0, available_mana(active_side()) - cost(card))

## The ether a variable spell's X adds to its price.
func power_price(card: String, power: int) -> int:
	return 0 if ELCatalog.rule(profile, card).get("x_source") == "health" else power

func effect_amount(rule: Dictionary) -> int:
	return int(rule.get("amount_el2", rule.get("amount", 0))) if profile.id == "el2" else int(rule.get("amount", 0))

func channel_error(card: String, side: int) -> String:
	var rule := ELCatalog.rule(profile, card)
	if rule.get("effect") != "channels": return ""
	if rule.get("scope") == "behind" and heroes[side].channels >= heroes[1 - side].channels:
		return "Your opponent must have more ether channels."
	if rule.get("scope") in ["enemy", "steal"] and heroes[1 - side].channels < effect_amount(rule):
		return "Your opponent has no ether channel to remove."
	return ""

func _change_ether(side: int, mana_delta := 0, channel_delta := 0) -> void:
	# In EL2 Stasis also blocks channel-only edits, including channel losses.
	if second_rules("STSI") and mana_delta >= 0 and global_enchantment_count("STSI") > 0: return
	heroes[side].mana += mana_delta
	heroes[side].channels += channel_delta
	if mana_delta != 0: _emit({"kind": "ether", "side": side, "amount": mana_delta})
	if channel_delta != 0: _emit({"kind": "channels", "side": side, "amount": channel_delta})

func _spend_ether(side: int, amount: int) -> void:
	if amount <= 0: return
	heroes[side].mana -= amount
	# Resolve the whole command before deciding victory, even if payment is lethal.
	var copies := global_enchantment_count("MNTH")
	# Thorn mastery: each spent ether may be spared, once for all copies.
	var thorns := amount - (ELSpecs.roll(self, side, "GMTM", amount) if copies > 0 else 0)
	if thorns > 0:
		for copy in copies:
			_trigger_damage("MNTH", side, thorns)
			_camera_cue("MNTH", side)

## Enfeeblement holds creature `id` resting until broken (an enchantment in
## the second game, a creature status in the first).
func enfeebled(id: int) -> bool:
	return enfeeblements(id) > 0

## How many enfeeblements lie on creature `id`. They stack in both originals:
## each brings its own 3-ether break, and the creature rises only once every
## one is broken. The first game's status is a count (older saves hold true).
func enfeeblements(id: int) -> int:
	if not creatures.has(id): return 0
	return int(creatures[id].get("enfeebled", 0)) + _enchantment_count(id, "ENFL")

func cannot_rise(id: int) -> bool:
	return enfeebled(id) or _enchantment_count(id, "IMMB") > 0 or has_flag(id, "NoUntap")

## Water links naming creature `id` (hero-held; older saves may still hold one on the creature
## itself).
func water_links(id: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for hero: Dictionary in heroes:
		for e: Dictionary in hero.enchantments:
			if e.card == "WTLK" and int(e.get("link", -1)) == id: result.append(e)
	if creatures.has(id):
		for e: Dictionary in creatures[id].enchantments:
			if e.card == "WTLK": result.append(e)
	# Creation order: per-copy cues and the first eligible return follow it.
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.id) < int(b.id))
	return result

func global_enchantment_count(card: String) -> int:
	return _enchantment_count(0, card) + _enchantment_count(1, card)

## What the copies of a gas on both heroes take beyond the printed points.
func _gas_might(card: String) -> int:
	var sum := 0
	for hero: Dictionary in heroes:
		for e: Dictionary in hero.enchantments:
			if e.card == card: sum += int(e.get("might", 0))
	return sum

## Copies of a creature enchantment that `side` cast, on creatures of either
## army. Ether Breeze and Ether Storm feed their caster, not the creature, so
## they also pay while it is in the Colourless Plane (#498).
func _caster_enchantments(side: int, card: String) -> int:
	var count := 0
	for c: Dictionary in creatures.values():
		for e: Dictionary in c.enchantments:
			if e.card == card and int(e.owner) == side: count += 1
	return count

func recovery_blocked(side: int) -> bool:
	if second_rules("FTDS"): return global_enchantment_count("FTDS") > 0
	for hero: Dictionary in heroes:
		for e: Dictionary in hero.enchantments:
			if e.card == "FTDS" and e.owner != side: return true
	return false

## Test recovery permission before rolling a free-regeneration mastery.
func regeneration_blocked(id: int) -> bool:
	return not creatures.has(id) or has_flag(id, "NoRegen") or recovery_blocked(int(creatures[id].owner))

func stasis_upkeep(enchantment: Dictionary, serial := -1) -> int:
	if not second_rules("STSI"): return 2
	return int(((turn_serial if serial < 0 else serial) - int(enchantment.born)) / 2) * 2

func damage_targets(card: String, side: int, target := -1) -> Array[int]:
	var rule := ELCatalog.rule(profile, card)
	if rule.get("effect") == "damage": return [target] if not entity(target).is_empty() else []
	var result: Array[int] = []
	if rule.get("effect") != "wave": return result
	var scope: String = rule.get("scope", "enemy")
	if scope == "heroes": return [0, 1]
	for creature: Dictionary in army(0) + army(1):
		if scope == "enemy" and creature.owner == side: continue
		if scope == "ground" and has_flag(creature.id, "Fly"): continue
		if scope == "flying" and not has_flag(creature.id, "Fly"): continue
		result.append(creature.id)
	return result

## Duel books hold the hero's colour; second-game books may also take neutral
## White spells (shipped duel presets G3, U3 and B3 do).
func _book_colour(colour: String, faction: String) -> bool:
	return colour == faction or (profile.id == "el2" and colour == "White")

func card_name(card: String) -> String:
	# A specialisation's combat mark goes by the specialisation's name.
	if profile.specialisation_mark(card): return profile.text(str(profile.table("HeroesSpecs")[card].get("Name", card)))
	var row: Dictionary = profile.table("CombatSpells").get(card, {})
	var key := String(row.get("Name", card))
	var text := profile.text(key)
	# Pale ability pseudo-cards (AOUP, AOUF) ship no name text; their ability
	# text opens with the name.
	if text == key and not str(row.get("AbilityText", "")).is_empty():
		var ability := profile.text(str(row.AbilityText))
		if ability != str(row.AbilityText) and not ability.is_empty(): return ability.get_slice(". ", 0).trim_suffix(".")
	return text

func target_kind(card: String) -> String:
	return String(ELCatalog.rule(profile, card).get("target", "none"))

func is_summon(card: String) -> bool:
	return ELCatalog.rule(profile, card).get("effect") == "summon"

func entity(id: int) -> Dictionary:
	return heroes[id] if id in [0, 1] else creatures.get(id, {})

## Control can change hands; graveyards and some expiries follow the original owner.
func origin(id: int) -> int:
	return int(creatures[id].get("origin", creatures[id].owner)) if creatures.has(id) else -1

## A creature's power and toughness without its own enchantments and temporary
## bonuses; army and global modifiers still count.
func _bare_stats(id: int) -> Vector2i:
	var bare: Dictionary = creatures[id].duplicate()
	bare.enchantments = []
	bare.temporary = []
	return creature_stats(bare)

## The army enchantments covering `c`. They join an army when cast and a creature when it is
## summoned; changing sides neither gains nor loses one. A creature that has never changed sides is
## covered by everything its controller holds; once moved it carries an `auras` list.
func army_auras(c: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	# Unaffected creatures never receive army auras. A creature in the Colourless
	# Plane receives them only after it manifests.
	if c.get("flags", []).has("NoAffect") or in_plane(int(c.id)): return out
	if not c.has("auras"):
		for e: Dictionary in heroes[c.owner].enchantments:
			if ELCatalog.ARMY_AURAS.has(e.card): out.append(e)
		return out
	var ids := {}
	for id: Variant in c.auras: ids[int(id)] = true
	for hero: Dictionary in heroes:
		for e: Dictionary in hero.enchantments:
			if ids.has(int(e.id)) and ELCatalog.ARMY_AURAS.has(e.card): out.append(e)
	return out

func _move_army(c: Dictionary, side: int) -> void:
	if not c.has("auras"): c.auras = army_auras(c).map(func(e: Dictionary) -> int: return int(e.id))
	if int(c.owner) == side: return
	c.owner = side
	# Movement appends to the receiving army, including return after control
	# expires. Army-wide effects must visit its existing creatures first.
	creatures.erase(int(c.id))
	creatures[int(c.id)] = c
	_emit({"kind": "army_changed", "target": int(c.id), "side": side})

func targetable(id: int) -> bool:
	return id < 2 or not (has_flag(id, "NoTarget") or in_plane(id))

## The Colourless Plane (second game): a creature in pale aspect.
func in_plane(id: int) -> bool:
	return creatures.has(id) and creatures[id].get("plane", false)

## Creatures in the Colourless Plane looked at as if their coloured enchantments worked there:
## the search tells its engine what each would give (ELCombatBrain.ask).
var woken := {}
## And creatures as they are before a delusion turns power and health about and an alpha strike
## caps health: the engine has the last word on those itself.
var plain_view := false

## Coloured enchantments stay attached but have no effect in the Colourless Plane.
func _enchantment_active(holder: int, card: String) -> bool:
	return holder < 2 or woken.has(holder) or profile.id != "el2" or not in_plane(holder) or not coloured_enchantment(card)

func coloured_enchantment(card: String) -> bool:
	return profile.table("CombatSpells").get(card, {}).get("Color", "") in ["Red", "Green", "Blue", "Black"]

func pale(id: int) -> bool:
	return has_flag(id, "Outerplanar")

## Whether a change of aspect would succeed now: a seal blocks every change,
## Lock Aspect (or `guard`, cleaving) blocks an entry, and an Aspect Ward must
## be affordable.
func can_change_aspect(id: int, enter: bool, guard := false) -> bool:
	if not creatures.has(id): return false
	if bool(creatures[id].get("plane", false)) == enter: return true
	if global_enchantment_count("PLSL") > 0: return false
	if enter and (guard or _enchantment_count(id, "PRBN") > 0): return false
	return available_mana(int(creatures[id].owner)) >= _enchantment_count(int(creatures[id].owner), "PRWR")

## Why Transfer Aspects (OEXC) can't make this exchange ("" when it can):
## the first creature must be in the Colourless Plane and the second in the
## Ether. As in the original, the whole use is refused unless its cost and
## every moved creature's Aspect Ward ether can be paid, each ward by that
## creature's owner; health is never checked, so the ward's damage may kill
## the hero. `second` < 0 asks whether any second choice would do.
func recycle_error(side: int, first: int, second := -1, cost := 1) -> String:
	if not creatures.has(first) or not in_plane(first) or has_flag(first, "NoTarget"): return "Choose a creature in the Colourless Plane."
	if global_enchantment_count("PLSL") > 0: return "A planar seal blocks every change of aspect."
	if second < 0:
		for other: int in creatures:
			if recycle_error(side, first, other, cost).is_empty(): return ""
		return "No creature in the Ether can take its place."
	if not creatures.has(second) or in_plane(second) or not targetable(second): return "Then choose a creature in the Ether."
	if _enchantment_count(second, "PRBN") > 0: return "This creature cannot enter the Colourless Plane."
	var need := {side: cost}
	for id: int in [first, second]:
		var payer := int(creatures[id].owner)
		need[payer] = int(need.get(payer, 0)) + _enchantment_count(payer, "PRWR")
	for payer: int in need:
		if available_mana(payer) < int(need[payer]): return "Not enough ether for the Aspect Ward."
	return ""

## Moves a creature between aspects (see `can_change_aspect`). Aspect Ward
## charges the controller 1 ether and 1 damage per copy, in either direction.
## Leaving with a beacon brings the same race along from either army.
func plane_change(id: int, enter: bool, guard := false, recover := false) -> bool:
	if not creatures.has(id): return false
	var c: Dictionary = creatures[id]
	if bool(c.get("plane", false)) == enter: return true
	if not can_change_aspect(id, enter, guard): return false
	var warded := _enchantment_count(int(c.owner), "PRWR")
	if warded > 0:
		var payer := int(c.owner)
		for i in warded:
			_spend_ether(payer, 1)
			_emit({"kind": "ether", "side": payer, "amount": -1})
			_trigger_damage("PRWR", payer, 1)
		if not creatures.has(id): return false
	if enter:
		c.plane = true
		_unassign(id)
	else: c.erase("plane")
	if recover: c.damage = 0
	_refresh_stats(c)
	# Unity and Earth Bonds can also change the stats or flags of other creatures.
	if global_enchantment_count("WRBN") > 0 or c.enchantments.any(func(e: Dictionary) -> bool: return e.card == "ERBN"):
		for other: Dictionary in creatures.values(): _refresh_stats(other)
	_emit({"kind": "plane", "target": id, "enter": enter})
	# Control sleeps in the plane: the creature goes back to its original owner on entering and to
	# its controller on leaving. A dissipation (`recover`) settles after its own cue.
	if not recover: _settle_control(id)
	if not creatures.has(id): return true
	if c.damage >= c.toughness: _lethal(id)
	if not enter and not in_plane(id) and _enchantment_count(id, "PRGD") > 0:
		for other: Dictionary in army(0) + army(1):
			if other.id != id and in_plane(other.id) and race(other.id) == race(id): plane_change(other.id, false)
	return true

## A combat ability's kill (Destroy, mechos, snake venom) is lethal damage: NoAffect ignores it,
## regeneration saves it, and a second-game Pale creature dissipates. `linked`: a pain link passes
## it to the hero, as the destroy flag's kill after a fight does in both games.
func _ability_lethal(id: int, linked := false) -> void:
	if creatures.has(id): _damage(id, maxi(1, int(creatures[id].toughness) - int(creatures[id].damage)), false, false, linked, false, true)

## Fatalism is a lethal hit, including in the Plane. Barriers do not soften it;
## Lifeguard and regeneration can still save the creature.
func _fatalism(id: int) -> void:
	if not creatures.has(id): return
	var card := String(creatures[id].card)
	var amount := maxi(1, int(creatures[id].toughness) - int(creatures[id].damage))
	_emit({"kind": "trigger", "card": card, "target": id, "amount": amount})
	var previous := _log_source_card
	if not searching: _log_source_card = card
	_damage(id, amount, false, false, true, true, true)
	_log_source_card = previous

## State check death: a bright Pale creature dissipates instead of dying.
func _lethal(id: int) -> void:
	if not creatures.has(id): return
	if _untold_arrivals.has(id): _tell_arrival(creatures[id])
	if profile.id == "el2" and pale(id) and not in_plane(id) and creatures[id].toughness > 0 and plane_change(id, true, false, true):
		if creatures.has(id):
			_emit({"kind": "dissipate", "target": id})
			_return_dissipated(id)
	else: _kill(id)

func find_enchantment(enchantment_id: int) -> int:
	for id: int in [0, 1] + creatures.keys():
		for e: Dictionary in entity(id).enchantments:
			if int(e.id) == enchantment_id: return id
	return -1

## Card-cast enchantments (and snake venom) can be removed; creature-made ones cannot. A control
## enchantment cannot be removed where the creature would have to join a full army (second game),
## or, in the first game, while its caster's army is full without the creature. `untargeted`: a
## spell that names no target (Cleanse, Decontamination) also clears a creature screened by a
## magic screen.
func dispellable(holder: int, e: Dictionary, untargeted := false) -> bool:
	if e.get("fixed", false) or e.card in TRAPS: return false
	if not targetable(holder) and not (untargeted and not in_plane(holder)): return false
	if e.card in ELCatalog.CONTROL and holder >= 2 and creatures.has(holder):
		if second_battle():
			var after := control_side(holder, int(e.id))
			if after != int(creatures[holder].owner) and army(after).size() >= 10: return false
		elif int(e.owner) != int(creatures[holder].owner) and army(int(e.owner)).size() >= 10: return false
	return true

## Control enchantments rule a creature only outside the Colourless Plane.
func _control_in_force(id: int) -> bool:
	return not (profile.id == "el2" and in_plane(id))

## The hero a creature's control enchantments give it to: the caster of the latest one cast
## (only the newest counts, whoever cast the earlier ones), or its original owner when none is
## in force. `without`: an enchantment id to leave out, as if already removed.
func control_side(id: int, without := -1) -> int:
	var side := origin(id)
	if not creatures.has(id) or not _control_in_force(id): return side
	for e: Dictionary in creatures[id].enchantments:
		if e.card in ELCatalog.CONTROL and int(e.id) != without: side = int(e.owner)
	return side

## Moves a creature to the hero its control enchantments name, after one is cast or removed or
## the creature enters or leaves the Colourless Plane. Changing hands takes it out of any fight
## and it must wait a turn to act (a second-game creature with Haste acts at once).
## Where that army is full it stays. The
## original owner is forgotten once the creature is home with no control enchantment left.
func _settle_control(id: int) -> void:
	if not creatures.has(id) or not creatures[id].has("origin"): return
	var c: Dictionary = creatures[id]
	var side := control_side(id)
	if side != int(c.owner) and army(side).size() < 10:
		_move_army(c, side)
		# A creature that needs no rest acts at once on either side.
		c.sick = not has_flag(id, "NSS")
		_unassign(id)
		_refresh_armies()
	if int(c.owner) == origin(id) and not c.enchantments.any(func(e: Dictionary) -> bool: return e.card in ELCatalog.CONTROL):
		c.erase("origin")

## Second-game extra prices: cleansing pays 1 per removable enchantment in
## play, but nothing for those on creatures in the Colourless Plane, which it
## cannot reach (#497); annihilation pays 1 per creature it can affect.
func second_surcharge(card: String) -> int:
	if not second_rules(card): return 0
	var count := 0
	if card in ["CLSN", "DECN"]:
		for id: int in [0, 1] + creatures.keys():
			if in_plane(id): continue
			for e: Dictionary in entity(id).enchantments:
				if not e.get("fixed", false): count += 1
	elif card in ["ANHL", "GRUN"]:
		# Greater unsummoning pays 1 per creature it returns; neither counts a creature in the Colourless
		# Plane.
		for c: Dictionary in creatures.values():
			if not has_flag(c.id, "NoAffect") and not in_plane(int(c.id)): count += 1
	return count

## Storm mastery's blessing is an enchantment of the Lightning Storm card
## itself in both games: it shows the spell's icon and name, and a copy of it
## puts a real Lightning Storm in hand. Removing it costs the card's price in
## the second game and nothing in the first.
const STORM_MARK := "LGST"

func storm_mark_extra() -> Dictionary:
	return {"price": 0} if profile.id == "el1" else {}

## The price of removing an enchantment (Flicker, Reinforced Pteros): its card's printed cost;
## wardings raise casting costs only.
func enchantment_price(e: Dictionary) -> int:
	return int(e.get("price", int(profile.table("CombatSpells").get(e.card, {}).get("Cost", 999))))

## Enchantments a dispelling spell may choose; `target` is the holder (Purify) or
## the creature sacrificed first (Ether Trade), whose own enchantments are excluded.
func valid_enchantment_targets(card: String, target := -1) -> Array[int]:
	var result: Array[int] = []
	var rule := ELCatalog.rule(profile, card)
	for id: int in [0, 1] + creatures.keys():
		if (rule.get("effect") == "dispel" and target >= 0 and id != target) or (rule.get("effect") == "trade" and id == target): continue
		for e: Dictionary in entity(id).enchantments:
			if dispellable(id, e): result.append(int(e.id))
	return result

func valid_targets(card: String) -> Array[int]:
	var result: Array[int] = []
	for id: int in [0, 1] + creatures.keys():
		if _target_error(card, id).is_empty(): result.append(id)
	return result

func _target_error(card: String, target: int) -> String:
	var rule := ELCatalog.rule(profile, card)
	match rule.get("target"):
		"any":
			if entity(target).is_empty(): return "Select a creature or hero."
		"hero":
			if target not in [0, 1]: return "Select a hero."
		"creature":
			if not creatures.has(target): return "Select a creature."
		"grave":
			if target not in [0, 1]: return "Select a graveyard."
			if rule.get("own_grave", false) and target != _me(): return "Select your graveyard."
			return ""
		"enchantment":
			if entity(target).is_empty(): return "Select a character with an enchantment."
			if valid_enchantment_targets(card, target).is_empty(): return "This character has no enchantment that can be removed."
			return ""
		"none": return ""
		_: return "Spell is not available yet."
	if in_plane(target) and not _plain_script_cast and not (card in ELCatalog.OUTER_SPELLS and not has_flag(target, "NoTarget")): return "This creature is in the Colourless Plane."
	if not _plain_script_cast and not targetable(target) and not in_plane(target): return "This creature is protected by a magic screen."
	if rule.get("own", false) and creatures[target].owner != _me(): return "Select one of your creatures."
	if rule.get("pale", false) and not pale(target): return "Select a Pale creature."
	if rule.get("plane") == "in" and not in_plane(target): return "Select a creature in the Colourless Plane."
	if rule.effect == "gift" and army(1 - _me()).size() >= 10: return "Your opponent already controls ten creatures."
	if rule.has("race") and race(target) != rule.race: return "Select a creature of the right kind."
	if rule.get("flying", false) and not has_flag(target, "Fly"): return "Select a flying creature."
	if rule.get("attacking", false) and not attacks.has(target): return "Select an attacking creature."
	if card in ELCatalog.CONTROL:
		if creatures[target].owner == _me(): return "Select an enemy creature."
		if attacks.has(target) or blocks.has(target): return "This creature is in combat."
		if army(_me()).size() >= 10: return "A hero can control at most ten creatures."
	if rule.effect == "trade":
		if creatures[target].owner != _me(): return "Select one of your creatures to sacrifice."
		if valid_enchantment_targets(card, target).is_empty(): return "There is no other enchantment to remove."
	if rule.effect == "unsummon" and int(profile.table("CombatSpells")[creatures[target].card].Cost) > int(rule.maximum):
		return "This creature costs too much ether to unsummon."
	if rule.effect == "exchange" and creatures[target].owner != _me():
		return "Select one of your creatures to sacrifice."
	return ""

## Creatures Trade may destroy after sacrificing `sacrifice`.
func swap_targets(card: String, sacrifice: int) -> Array[int]:
	var result: Array[int] = []
	if ELCatalog.rule(profile, card).get("effect") != "swap" or not _target_error(card, sacrifice).is_empty(): return result
	# The original's target check accepts the sacrifice again.
	for id: int in creatures:
		if targetable(id): result.append(id)
	return result

func valid_grave_targets(card: String, side := -1) -> Array[int]:
	var result: Array[int] = []
	var rule := ELCatalog.rule(profile, card)
	var effect := String(rule.get("effect", ""))
	if effect == "pale_revival":
		# Either graveyard; entries are encoded as side * GRAVE_SIDE + index.
		for grave_side: int in ([side] if side in [0, 1] else [0, 1]):
			for i in heroes[grave_side].grave.size():
				if profile.table("CombatCreatures").has(heroes[grave_side].grave[i]): result.append(grave_side * GRAVE_SIDE + i)
		return result
	if effect in ["reanimate", "repair"]:
		# Quick fix can use either graveyard. Repair and the Rod use the caster's.
		if side in [0, 1] and (side == _me() or (effect == "reanimate" and not rule.get("own_grave", false))):
			for i in heroes[side].grave.size():
				if profile.table("CombatCreatures").has(heroes[side].grave[i]): result.append(i)
		return result
	if effect == "exchange":
		var grave: Array = heroes[_me()].grave
		for i in grave.size():
			if is_summon(grave[i]): result.append(i)
	return result

func cast(hand_index: int, target := -1, grave_index := -1, extra_ether := 0) -> bool:
	if searching: return _cast_now(hand_index, target, grave_index, extra_ether)
	var held: Array = heroes[active_side()].hand
	var card: String = held[hand_index] if hand_index >= 0 and hand_index < held.size() else ""
	return _accept({"kind": "cast", "index": hand_index, "card": card, "target": target, "grave": grave_index, "power": extra_ether}, _cast_gated.bind(hand_index, target, grave_index, extra_ether))

func _cast_gated(hand_index: int, target: int, grave_index: int, extra_ether: int) -> bool:
	if gate == null: return _cast_now(hand_index, target, grave_index, extra_ether)
	var hero: Dictionary = heroes[active_side()]
	var action := {"kind": "cast", "side": active_side(), "hand_index": hand_index, "target": target, "grave": grave_index, "power": extra_ether,
		"card": hero.hand[hand_index] if hand_index >= 0 and hand_index < hero.hand.size() else ""}
	if not gate.gate_check(self, action): return _refused()
	var ok := _cast_now(int(action.hand_index), target, grave_index, extra_ether)
	gate.gate_done(self, action, ok)
	return ok

## Hand spells the defending hero may cast. Every CombatSpells row says
## UseIn Both; the originals keep the rule on the spell object instead (its
## defence-castable flag, checked by the first game's phase rule): in the
## defence phase only those spells may be cast, as the manual says ("Most
## spells cannot be cast during defense phase") and most of their descriptions
## state ("Это заклинание может использоваться в фазу защиты"). Cannibalism
## carries the flag in both games although its own text never says so.
const DEFENCE_SPELLS := {"el1": ["PLMR", "FOGG", "ENAL", "CNBL"], "el2": ["PLMR", "FOGG", "ENAL", "CNBL", "CMBN", "LFGR", "RDDF", "SPRG"]}

## Whether `card` may be cast from the hand in the given phase.
func phase_allows(card: String, during: Phase = phase) -> bool:
	var use_in := String(profile.table("CombatSpells").get(card, {}).get("UseIn", "Both"))
	if use_in == "Attack" and during != Phase.ATTACK: return false
	if use_in in ["Defence", "Defense"] and during != Phase.DEFENCE: return false
	var card_phase := String(ELCatalog.rule(profile, card).get("phase", ""))
	if card_phase == "defence": return during == Phase.DEFENCE
	if during == Phase.DEFENCE and not use_in in ["Defence", "Defense"]:
		return card_phase == "both" or card in DEFENCE_SPELLS.get("el2" if second_rules(card) else "el1", [])
	return true

## Does this card have at least one legal, affordable cast right now?
func can_cast_from_hand(index: int) -> bool:
	if phase == Phase.FINISHED: return false
	var side := active_side()
	var hero: Dictionary = heroes[side]
	if index < 0 or index >= hero.hand.size() or hero.hand_slots.size() != hero.hand.size() or hand_uses(side, index) == 0:
		return false
	var card: String = hero.hand[index]
	var rule := ELCatalog.rule(profile, card)
	if rule.is_empty() or not _hand_cast_error(side, card).is_empty(): return false
	return _spell_has_option(side, card, rule, func(target: int, choice: int) -> bool: return _legal_cast_option(side, card, rule, target, choice))

## Whether some target and choice of `card` passes `legal(target, choice)`.
func _spell_has_option(side: int, card: String, rule: Dictionary, legal: Callable) -> bool:
	var kind := target_kind(card)
	if kind == "none":
		var target := side if rule.get("self", false) else (1 - side if rule.get("opponent", false) else -1)
		return legal.call(target, -1)
	var targets: Array = [0, 1]
	if kind not in ["hero", "grave"]: targets += creatures.keys()
	for target: int in targets:
		if not _target_error(card, target).is_empty(): continue
		var choices: Array = [-1]
		if kind == "grave" or rule.effect == "exchange": choices = valid_grave_targets(card, target)
		# Pale Revival: a creature in the plane, then an entry of either graveyard.
		elif rule.effect == "pale_revival": choices = valid_grave_targets(card)
		elif rule.effect == "swap": choices = swap_targets(card, target)
		elif rule.effect in ["dispel", "trade"]: choices = valid_enchantment_targets(card, target)
		for choice: int in choices:
			if legal.call(target, choice): return true
	return false

func _legal_cast_option(side: int, card: String, rule: Dictionary, target: int, choice: int) -> bool:
	return _cast_error(side, card, rule, target, choice).is_empty() and available_mana(side) >= cost(card) + _cast_surcharge(card, rule, target, choice)

func _hand_cast_error(side: int, card: String) -> String:
	if available_mana(side) < cost(card): return "Not enough ether."
	if heroes[side].channels < channel_cost(card): return "This spell requires %d ether channels." % channel_cost(card)
	var invalid := channel_error(card, side)
	if not invalid.is_empty(): return invalid
	if not phase_allows(card): return "This spell cannot be cast in the current phase."
	return ""

func _cast_surcharge(card: String, rule: Dictionary, target: int, choice: int) -> int:
	var surcharge := second_surcharge(card)
	surcharge += _removal_price(rule, choice)
	# Disintegration also pays the target creature's printed cost.
	if rule.get("priced_target", false): surcharge += int(profile.table("CombatSpells")[creatures[target].card].Cost)
	return surcharge

## Flicker's extra price, the removed enchantment's own cost. Both originals
## charge it only after the enchantment is gone (see the "dispel" effect), so
## the cast pays it apart from the rest.
func _removal_price(rule: Dictionary, choice: int) -> int:
	if not rule.get("priced", false): return 0
	return enchantment_price(_enchantment_by_id(find_enchantment(choice), choice))

func _cast_now(hand_index: int, target := -1, grave_index := -1, extra_ether := 0) -> bool:
	error = ""
	if phase == Phase.FINISHED: return _fail("This duel has ended.")
	var side := active_side()
	var hero: Dictionary = heroes[side]
	if hand_index < 0 or hand_index >= hero.hand.size(): return _fail("Select a spell in the active hand.")
	var card: String = hero.hand[hand_index]
	var rule := ELBattleBoons.rule(self, side, card)
	if rule.is_empty(): return _fail("Spell is not available yet: " + card)
	if rule.get("self", false): target = side
	if rule.get("opponent", false): target = 1 - side
	var unavailable := _hand_cast_error(side, card)
	if not unavailable.is_empty(): return _fail(unavailable)
	if extra_ether < 0 or (extra_ether != 0 and not variable_power(card)): return _fail("Invalid extra ether amount.")
	if extra_ether > maximum_power(card): return _fail("Not enough ether for the chosen spell power.")
	var invalid := _cast_error(side, card, rule, target, grave_index)
	if not invalid.is_empty(): return _fail(invalid)
	var surcharge := _cast_surcharge(card, rule, target, grave_index)
	if surcharge > 0 and available_mana(side) < cost(card) + surcharge:
		if rule.get("priced", false): return _fail("Not enough ether to remove this enchantment.")
		return _fail("This spell needs %d more ether." % surcharge)
	if hero.hand_slots.size() != hero.hand.size(): return _fail("Invalid hand charge state.")
	var slot: int = hero.hand_slots[hand_index]
	if slot >= 0 and hero.spell_uses[slot] == 0: return _fail("This spellbook copy has no charges left.")
	var traps := _sorcery_traps()
	# Retain the accepted object through synchronous payment reactions.
	var cast_target: Dictionary = creatures.get(target, {})
	var later_payment := _removal_price(rule, grave_index)
	if rule.get("priced_target", false): later_payment += int(profile.table("CombatSpells")[cast_target.card].Cost)
	if rule.effect == "annihilate": later_payment += second_surcharge(card)
	# Specialisations, rolled in this order before payment: a spared charge, a
	# card that stays in hand (only while its charges cover the copies in hand),
	# then a free cast (the base cost; extra ether is still paid).
	if not (slot >= 0 and ELSpecs.roll(self, side, "RSFN") > 0):
		if slot >= 0 and hero.spell_uses[slot] > 0:
			hero.spell_uses[slot] -= 1
			# Research rules: the free cast is the first one spent.
			if hero.get("free_casts", []).size() > slot: hero.free_casts[slot] = false
	var stays := false
	if hero.get("spec") == "STHN":
		var copies: int = hero.hand_slots.count(slot) if slot >= 0 else 0
		if slot < 0 or hero.spell_uses[slot] < 0 or copies < int(hero.spell_uses[slot]): stays = ELSpecs.roll(self, side, "STHN") > 0
	var free: bool = ELSpecs.roll(self, side, "MNCH") > 0
	var upfront_payment := (0 if free else cost(card)) + surcharge - later_payment
	if not stays: _take_card(side, hand_index)
	_spend_ether(side, upfront_payment)
	var cast_event := {"kind": "cast", "side": side, "card": card, "target": target, "cost": cost(card) + power_price(card, extra_ether), "power": extra_ether}
	# Both originals' Trade has two separately targeted damage effects, then
	# healing at the second creature's controller. Save the second cue target
	# before synchronous destruction; this does not change the combat rules.
	if profile.id in ["el1", "el2"] and card == "TRAD": cast_event.second = grave_index
	# Both originals' Carnivorous only queue the second GreenDamage on the
	# opposing hero if the sacrificed creature had positive power. Snapshot
	# before synchronous destruction; this is presentation data, not rules.
	if profile.id in ["el1", "el2"] and card == "CANV" and creatures.has(target):
		cast_event.devour_power = maxi(0, int(creatures[target].power))
	# EL2 Enlightenment@ exits before both original FX registrations
	# when no other cards remain after paying/consuming the cast card.
	# Retain that count before the synchronous discard/redraw changes the hand.
	if profile.id == "el2" and card == "ENLH":
		cast_event.enlightenment_count = hero.hand.size()
	# Both original Broken Reality callbacks (EL1@,
	# EL2@) skip LoseMana/BlackDamage when the selected
	# hero has no ether after spell payment.
	# Capture it before burn_mana sets the target to zero.
	if profile.id in ["el1", "el2"] and card == "BRRL":
		cast_event.broken_reality_ether = int(heroes[target].mana)
	_emit(cast_event)
	_spell_paid = upfront_payment + power_price(card, extra_ether)
	var stood: Array = [_enchantment_count(0, card), _enchantment_count(1, card)] if searching and not script_turns.is_empty() else []
	_resolve_spell(side, card, rule, target, grave_index, extra_ether, traps, true, cast_target)
	if not stood.is_empty(): _note_laid(card, stood)
	_spell_paid = -1
	if scripts != null: scripts.dispatch("CHook_OnVisualPostSpellCast", _post_cast_arguments(side, card, null, target, extra_ether))
	if _answered(): _answer_scripts("cast", side, card, target, true)
	_finish_action()
	return true

## A queued script cast (ExCastSpell / ExCastSpellWithEffects). `args` are the
## script's numbers after the code: the target, then a graveyard index or
## enchantment ID; a variable spell without a target takes X first. An illegal
## cast does nothing. A plain script cast skips base payment and presentation,
## but keeps post-cast specialisations; `presented` grants printed ether and
## then pays it like a hand cast (no card leaves the hand). A variable spell's X
## is still charged from the caster's ether (VolcanicEruption adds it first).
func cast_free(side: int, card: String, args: Array, presented: bool) -> bool:
	error = ""
	if phase == Phase.FINISHED: return _fail("This duel has ended.")
	var rule := ELCatalog.rule(profile, card)
	if rule.is_empty():
		_emit({"kind": "script_unsupported", "side": side, "card": card})
		return _fail("Unsupported scripted spell: " + card)
	var target := -1
	var grave_index := -1
	var extra_ether := 0
	var values: Array = args.duplicate()
	if variable_power(card) and target_kind(card) == "none":
		extra_ether = int(values.pop_front()) if not values.is_empty() else 0
	else:
		target = int(values.pop_front()) if not values.is_empty() else -1
		if variable_power(card): extra_ether = int(values.pop_front()) if not values.is_empty() else 0
		else: grave_index = int(values.pop_front()) if not values.is_empty() else -1
	if rule.get("self", false): target = side
	if rule.get("opponent", false): target = 1 - side
	_acting = side
	var invalid := channel_error(card, side)
	_plain_script_cast = not presented and profile.id == "el2"
	if invalid.is_empty(): invalid = _cast_error(side, card, rule, target, grave_index)
	_plain_script_cast = false
	if invalid.is_empty() and (extra_ether < 0 or (variable_power(card) and power_price(card, extra_ether) > available_mana(side))): invalid = "Not enough ether for the chosen spell power."
	if not invalid.is_empty():
		_acting = -1
		return _fail(invalid)
	var traps := _sorcery_traps()
	var cast_target: Dictionary = creatures.get(target, {})
	if presented:
		# Flicker's removal price is paid by its effect, after the removal.
		var surcharge := second_surcharge(card)
		if rule.get("priced_target", false): surcharge += int(profile.table("CombatSpells")[creatures[target].card].Cost)
		_change_ether(side, int(profile.table("CombatSpells")[card].Cost))
		var free: bool = ELSpecs.roll(self, side, "MNCH") > 0
		var later_payment := 0
		if rule.get("priced_target", false): later_payment += int(profile.table("CombatSpells")[cast_target.card].Cost)
		if rule.effect == "annihilate": later_payment += second_surcharge(card)
		var upfront_payment := (0 if free else cost(card)) + surcharge - later_payment
		_spend_ether(side, upfront_payment)
		_spell_paid = upfront_payment + power_price(card, extra_ether)
		var shown := {"kind": "cast", "side": side, "card": card, "target": target, "cost": cost(card) + power_price(card, extra_ether), "power": extra_ether, "script": true}
		if profile.id in ["el1", "el2"] and card == "CANV" and creatures.has(target):
			shown.devour_power = maxi(0, int(creatures[target].power))
		if profile.id == "el2" and card == "ENLH":
			shown.enlightenment_count = heroes[side].hand.size()
		if profile.id in ["el1", "el2"] and card == "BRRL":
			shown.broken_reality_ether = int(heroes[target].mana)
		_emit(shown)
	else:
		_spell_paid = power_price(card, extra_ether)
		_emit({"kind": "script_cast", "side": side, "card": card, "target": target, "power": extra_ether})
	_resolve_spell(side, card, rule, target, grave_index, extra_ether, traps, presented, cast_target, true)
	_spell_paid = -1
	_acting = -1
	if scripts != null: scripts.dispatch("CHook_OnVisualPostSpellCast", _post_cast_arguments(side, card, null if presented else 1.0, target, extra_ether))
	if _answered(): _answer_scripts("cast", side, card, target)
	_finish_action()
	return true

## PostSpellCast arguments: player, code, scripted flag, then the target list
## (the target, or X for a variable spell without one).
func _post_cast_arguments(side: int, card: String, scripted: Variant, target: int, extra_ether: int) -> Array:
	var result: Array = [float(side), card, scripted]
	if target_kind(card) != "none" and target >= 0: result.append(float(target))
	if variable_power(card): result.append(float(extra_ether))
	return result

## Target and effect legality shared by hand casts and script casts (no hand,
## phase or payment checks). `_me()` must be `side` while this runs.
func _cast_error(side: int, card: String, rule: Dictionary, target: int, grave_index: int) -> String:
	if rule.effect == "summon" and army(side).size() >= 10: return "A hero can control at most ten creatures."
	var invalid := _target_error(card, target)
	if not invalid.is_empty(): return invalid
	if rule.effect == "revive" and heroes[side].grave.is_empty(): return "The graveyard is empty."
	if rule.effect == "exchange" and not valid_grave_targets(card).has(grave_index):
		return "Choose a creature from your graveyard to return to play."
	if rule.effect == "reanimate":
		if army(side).size() >= 10: return "A hero can control at most ten creatures."
		if not valid_grave_targets(card, target).has(grave_index): return "Choose a creature in a graveyard."
		if rule.get("grave_owner_cap", false) and army(target).size() >= 10: return "That graveyard's hero already controls ten creatures."
	if rule.effect == "pale_revival" and not valid_grave_targets(card).has(grave_index): return "Choose a creature in a graveyard."
	if rule.effect == "banish" and not can_change_aspect(target, true): return "This creature cannot enter the Colourless Plane now."
	if rule.effect == "repair" and not valid_grave_targets(card, target).has(grave_index): return "Choose a creature in your graveyard."
	# Trade passes the creature to destroy in place of a graveyard index.
	if rule.effect == "swap" and not swap_targets(card, target).has(grave_index): return "Choose another creature to destroy."
	if rule.effect == "clone" and army(side).size() >= 10: return "A hero can control at most ten creatures."
	# Second-game ban needs the opponent to hold more cards than the caster keeps.
	if rule.effect == "ban" and second_rules(card) and heroes[1 - side].hand.size() - (heroes[side].hand.size() - 1) <= 0:
		return "Your opponent must hold more spells than you."
	# Dispelling spells pass the chosen enchantment's ID in place of a graveyard index.
	if rule.effect in ["dispel", "trade"] and not valid_enchantment_targets(card, target).has(grave_index):
		return "Choose an enchantment that can be removed."
	return ""

## Second-game spell-jammer traps in play, in creation order, captured before payment.
func _sorcery_traps() -> Array[Dictionary]:
	var traps: Array[Dictionary] = []
	if profile.id == "el2":
		for owner in 2:
			for e: Dictionary in heroes[owner].enchantments:
				if e.card in ["OST1", "OST2", "OST3"]: traps.append({"owner": owner, "effect": e})
		traps.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.effect.id < b.effect.id)
	return traps

## The effect of a resolved spell and its reactions. Caster specialisations
## (twin creatures, the elixir draw) also run for plain script commands.
func _resolve_spell(side: int, card: String, rule: Dictionary, target: int, grave_index: int, extra_ether: int, traps: Array[Dictionary], specs: bool, cast_target: Dictionary = {}, post_specs := false) -> void:
	var previous := _log_source_card
	if not searching: _log_source_card = card
	_apply_spell_effect(side, card, rule, target, grave_index, extra_ether, traps, specs, cast_target, post_specs)
	_log_source_card = previous

func _apply_spell_effect(side: int, card: String, rule: Dictionary, target: int, grave_index: int, extra_ether: int, traps: Array[Dictionary], specs: bool, cast_target: Dictionary = {}, post_specs := false) -> void:
	var hero: Dictionary = heroes[side]
	if creatures.has(target): cast_target = creatures[target]
	# Second game: data attraction copies in play when the spell is cast react even if the spell
	# removes them. The first game counts the copies left after the spell.
	var attractions := _enchantment_count(side, "TRLB") if second_rules("TRLB") else -1
	var paid := _spell_paid
	var previous_cause := _discard_cause
	_discard_cause = side
	match rule.effect:
		"summon": _summon(side, card)
		"damage", "wave":
			_spend_ether(side, extra_ether)
			var amount := extra_ether if variable_power(card) else int(rule.amount)
			if int(rule.get("splash_side", 0)) > 0:
				_damage_with_splash(target, amount, int(rule.splash_side))
			elif amount > 0:
				# EL1 Supernova@: the zero-X early exit
				#  skips its sole RedSuperNova registration.
				# Positive X registers one global effect before any damage.
				if profile.id == "el1" and card == "SNOV":
					_emit({"kind": "supernova_global_cue", "side": side})
				for victim: int in damage_targets(card, side, target):
					# Storm mastery: the caster's creatures may gain +3/+3 instead.
					# One in the Colourless Plane is not rolled for and gets
					# nothing: the storm passes it by (EL2).
					if card == "LGST" and creatures.has(victim) and creatures[victim].owner == side and not in_plane(victim) and ELSpecs.roll(self, side, "RLSS") > 0:
						_mark(victim, STORM_MARK, 3, 3, storm_mark_extra())
						# Both originals queue three positive Target effects
						# at the RLSS recipient (EL1, EL2).
						if profile.id in ["el1", "el2"]:
							_emit({"kind": "lightning_storm_bless_cue", "target": victim})
						continue
					# Both originals register RedLightning for each unrescued
					# figure before damage (EL1, EL2).
					if profile.id in ["el1", "el2"] and card == "LGST":
						_emit({"kind": "lightning_storm_damage_cue", "target": victim})
					# Both originals queue one Target/RedDamage per opposing
					# creature before damage (EL1@; EL2@).
					# Only EL2 has a separate caster channel-loss site below.
					if profile.id in ["el1", "el2"] and card == "FRST":
						_emit({"kind": "firestorm_victim_cue", "target": victim})
					# Both original Fire Wave callbacks queue Target/RedDamage once
					# per opposing creature before synchronous one-point damage:
					# EL1 -, EL2 -.
					if profile.id in ["el1", "el2"] and card == "FRWA":
						_emit({"kind": "fire_wave_victim_cue", "target": victim})
					# EL1 WindsOfFlame@ and EL2@ both
					# skip these sites at X=0. At positive X each eligible
					# flying creature receives a Fireball Start/Finish and
					# FireballExpl Finish before synchronous damage.
					if profile.id in ["el1", "el2"] and card == "WNFL":
						_emit({"kind": "winds_flame_victim_cue", "target": victim})
					_damage(victim, amount)
				if channel_cost(card) > 0:
					_change_ether(side, 0, -channel_cost(card))
					# One caster-bound LoseMana follows the two-channel deduction,
					# even when the opposing army has no creatures.
					if profile.id == "el2" and card == "FRST":
						_emit({"kind": "firestorm_channel_cue", "side": side, "amount": -channel_cost(card)})
					# EL2 Supernova@ likewise queues one Target/LoseMana
					# after its positive-X single-channel payment.
					# X=0 returns before both original effect registrations.
					if profile.id == "el2" and card == "SNOV":
						_emit({"kind": "supernova_channel_cue", "side": side, "amount": -channel_cost(card)})
		"enchant":
			if variable_power(card):
				# Pay-X enchantments add X power (X may be zero).
				_spend_ether(side, extra_ether)
				var powered := rule.duplicate()
				# Shield of force adds X toughness; the others add X power.
				if rule.get("stat") == "toughness": powered.toughness = extra_ether
				else: powered.power = extra_ether
				if not entity(target).is_empty(): _enchant(card, side, target, powered)
			elif not entity(target).is_empty(): _enchant(card, side, target, rule)
		"draw":
			_spend_ether(side, extra_ether)
			# Fetch also costs a channel (ether unchanged).
			if channel_cost(card) > 0: _change_ether(side, 0, -channel_cost(card))
			for i in (extra_ether if variable_power(card) else int(rule.amount)): _draw(target)
		"destroy": _destroy(target, rule.get("no_regeneration", false))
		"exile":
			var owed := int(profile.table("CombatSpells")[cast_target.card].Cost) if rule.get("priced_target", false) else 0
			if creatures.has(target): _remove_creature(target, "exile")
			_spend_ether(side, owed)
			paid = maxi(0, paid) + owed
		"repair":
			# The creature card returns to hand; the enemy hero takes its printed
			# power in the second game and 1 in the first.
			var repaired: String = heroes[target].grave[grave_index]
			heroes[target].grave.remove_at(grave_index)
			_give_card(side, repaired)
			_emit({"kind": "return_card", "side": side, "card": hand_card(repaired)})
			var hurt := int(profile.table("CombatCreatures")[repaired].Power) if second_rules(card) else 1
			if hurt > 0: _damage(1 - side, hurt)
		"rally_all":
			# Untap every own resting creature that is not in combat; sickness stays. Unaffected creatures
			# and those in the Colourless Plane are passed over.
			for c: Dictionary in army(side):
				if c.resting and not attacks.has(c.id) and not blocks.has(c.id) and not (has_flag(c.id, "NoAffect") or in_plane(int(c.id))): c.resting = false
		"discard_all":
			var hits := 0
			while not heroes[target].hand.is_empty():
				_emit({"kind": "discard", "side": target, "card": _take_card(target, 0)})
				# Finish each discard reaction before that card's mastery trial.
				hits += ELSpecs.roll(self, side, "BMWM")
			if hits > 0: _damage(target, 3 * hits)
		"reanimate":
			var revived: String = heroes[target].grave[grave_index]
			heroes[target].grave.remove_at(grave_index)
			var newest := next_id
			_revive(side, revived)
			var returned := next_id - 1
			if returned >= newest and creatures.has(returned) and creatures[returned].card == revived and not rule.get("plain", false):
				# An unaffected creature (the mechozauruses) keeps its stats under the
				# enchantment in both games (#330).
				var penalty := 0 if has_flag(returned, "NoAffect") else -1
				_enchant(card, side, returned, {"power": penalty, "toughness": penalty})
		"drain_life":
			_spend_ether(side, extra_ether)
			var before := int(heroes[1 - side].health)
			var dealt := _damage(1 - side, extra_ether)
			if dealt > 0:
				var gained := mini(dealt, before)
				heroes[side].health += gained
				_emit({"kind": "heal", "target": side, "amount": gained})
		"devour":
			var eaten: Dictionary = cast_target
			var power := maxi(0, int(eaten.power))
			var toughness := int(eaten.toughness)
			_kill(target)
			heroes[side].health += toughness
			_emit({"kind": "heal", "target": side, "amount": toughness})
			if power > 0: _damage(1 - side, power)
			if second_rules(card): _draw(side)
		"half_heal":
			# Second-game healing raises health to half the starting health when below it.
			var half := int(heroes[side].maximum) / 2
			if heroes[side].health < half:
				_emit({"kind": "heal", "target": side, "amount": half - int(heroes[side].health)})
				heroes[side].health = half
		"full_heal":
			# Restores the duel's starting health, never lowering a surplus.
			if heroes[side].health < int(heroes[side].maximum): heroes[side].health = int(heroes[side].maximum)
			_emit({"kind": "heal", "target": side, "amount": 0})
		"heal":
			var amount := extra_ether if variable_power(card) else effect_amount(rule)
			heroes[side].health += amount
			_emit({"kind": "heal", "target": side, "amount": amount})
			_spend_ether(side, extra_ether)
		"bless":
			if not entity(target).is_empty(): _bless(side, target, rule)
		"hunger_all":
			for c: Dictionary in army(1 - side):
				if creatures.has(c.id) and c.power > 0:
					# Both originals register Target/Hunger before each hit:
					# EL1 CurseOfHunger@, EL2@.
					if profile.id in ["el1", "el2"]:
						_emit({"kind": "hunger_victim_cue", "target": int(c.id)})
					_damage(c.id, int(c.power) + int(rule.get("amount", 0)))
		"random_discard":
			for i in int(rule.amount):
				var spells: Array[int] = []
				for index: int in hand_display(target):
					if rule.get("any", false) or profile.table("CombatSpells").get(heroes[target].hand[index], {}).get("Class") != "Creature": spells.append(index)
				if spells.is_empty(): break
				var dropped := _take_card(target, spells[random_index(spells.size())])
				_emit({"kind": "discard", "side": target, "card": dropped})
		"annihilate":
			# Each side's power is totalled before anything dies; then that side's creatures are destroyed
			# and the opposing hero takes the total. A creature in the Colourless Plane is neither counted
			# nor destroyed.
			var totals := [0, 0]
			for c: Dictionary in creatures.values():
				if not has_flag(c.id, "NoAffect") and not in_plane(int(c.id)): totals[c.owner] += maxi(0, int(c.power))
			var owed := second_surcharge(card)
			_spend_ether(side, owed)
			paid = maxi(0, paid) + owed
			for victim_side in 2:
				for c: Dictionary in army(victim_side):
					if in_plane(int(c.id)): continue
					# EL1 - and EL2 -
					# register Target/RedAnihilation per non-plane creature
					# before destruction, in each combat side's original order.
					if profile.id in ["el1", "el2"] and not in_plane(int(c.id)):
						_emit({"kind": "annihilation_creature_cue", "target": int(c.id)})
					_destroy(c.id)
				# Both originals queue the opposite hero's effect and deal that
				# hero the total only when it is positive: a side without power
				# leaves the hero untouched, with no hurt clip or number (#368).
				if totals[victim_side] <= 0: continue
				if profile.id in ["el1", "el2"]:
					_emit({"kind": "annihilation_hero_cue", "target": 1 - victim_side})
				_damage(1 - victim_side, totals[victim_side])
		"mana": _change_ether(side, effect_amount(rule))
		"channels":
			var amount := effect_amount(rule)
			match rule.get("scope", "self"):
				"both":
					for recipient in 2: _change_ether(recipient, 0, amount)
				"enemy", "steal":
					_change_ether(1 - side, 0, -amount)
					if rule.scope == "steal": _change_ether(side, 0, amount)
				_: _change_ether(side, 0, amount)
		"drain_mana":
			var amount := mini(effect_amount(rule), int(heroes[1 - side].mana))
			_change_ether(1 - side, -amount)
			_change_ether(side, amount)
		"burn_mana":
			var amount := int(heroes[target].mana)
			_change_ether(target, -amount)
			# RMBD protects against the Mana Burn enchantment, not Broken Reality.
			if amount > 0: _damage(target, amount)
		"revive":
			var revived: String = hero.grave.pop_back()
			# The first game puts it at the front of the hand like a draw, the second at the back.
			_give_card(side, revived, -1, not second_battle())
			_emit({"kind": "return_card", "side": side, "card": revived})
			_damage(1 - side, 1)
		"exchange":
			# Choose and remove the original grave entry before the sacrifice is added.
			var revived: String = hero.grave[grave_index]
			hero.grave.remove_at(grave_index)
			_kill(target)
			_revive(side, revived)
		"rest_enemies":
			for c: Dictionary in army(1 - side):
				# Ice storm taps every non-Wall, restless or not.
				var exempt: bool = race(c.id) == "Wall" if rule.get("scope") == "not_walls" else has_flag(c.id, "Restless")
				# Unaffected creatures and those in the Colourless Plane are spared (Glade and Ice Storm alike:
				# a pale creature that has not manifested stays ready, issue #281).
				if has_flag(c.id, "NoAffect") or in_plane(int(c.id)): exempt = true
				if not c.resting and not exempt:
					c.resting = true
					# Glade withdraws a declared attacker; Ice Storm leaves it striking.
					if card == "GLDT": attacks.erase(c.id)
					_emit({"kind": "rest", "target": c.id})
		"hunger":
			if creatures.has(target) and creatures[target].power > 0:
				# The mastery also prevents later regeneration until the opposing turn ends.
				if ELSpecs.roll(self, side, "UHGW") > 0:
					var victim: Dictionary = creatures[target]
					if not victim.has("temporary"): victim.temporary = []
					victim.temporary.append({"id": next_enchantment, "kind": "hunger", "flags": ["NoRegen"]})
					next_enchantment += 1
					_refresh_stats(victim)
				_damage(target, int(creatures[target].power) + int(rule.get("amount", 0)))
		"dispel":
			var holder := find_enchantment(grave_index)
			# Flicker pays the enchantment's cost only once it is gone: ether thorns
			# it removes do not prick that payment, the rest of the cast was pricked.
			# Payment can already consume the selected enchantment or its holder.
			# In that case there is no removal or further payment to perform.
			if holder >= 0:
				var owed := _removal_price(rule, grave_index) if specs else 0
				_dispel(holder, grave_index)
				_spend_ether(side, owed)
				paid = maxi(0, paid) + owed
			# Purification mastery: every other removable enchantment on the holder goes too.
			if card == "PRFY" and holder >= 0 and not entity(holder).is_empty() and ELSpecs.roll(self, side, "BPRC") > 0:
				for e: Dictionary in entity(holder).enchantments.duplicate():
					if not entity(holder).is_empty() and dispellable(holder, e): _dispel(holder, int(e.id))
		"trade":
			# The sacrifice dies first (its death effects apply), then the enchantment goes;
			# Whirling Ashes dispels it, so a weakened holder can die.
			_kill(target)
			var holder := find_enchantment(grave_index)
			if holder >= 0: _dispel(holder, grave_index)
		"channel":
			# Channel: X damage to the caster, then ether + X (+4 in the first game)
			# set directly, and the opponent heals X.
			if extra_ether > 0: _damage(side, extra_ether)
			# Reflected damage can defeat the opponent before the trade heals them.
			if second_rules(card) and heroes[1 - side].health <= 0:
				_discard_cause = previous_cause
				return
			var gain := extra_ether + (0 if second_rules(card) else 4)
			if gain > 0:
				heroes[side].mana += gain
				_emit({"kind": "ether", "side": side, "amount": gain})
			if extra_ether > 0:
				heroes[1 - side].health += extra_ether
				var heal := {"kind": "heal", "target": 1 - side, "amount": extra_ether}
				if profile.id == "el2": heal.card = card
				_emit(heal)
		"cleanse":
			_dispel_all()
		"grave_fire":
			# Since update 1.03 the second game's burning graves hurt 3 per creature
			# and then empty both graveyards.
			var per_creature := 3 if second_rules(card) else 2
			for victim in 2:
				if not heroes[victim].grave.is_empty(): _trigger_damage(card, victim, per_creature * heroes[victim].grave.size())
				if second_rules(card):
					while not heroes[victim].grave.is_empty():
						_emit({"kind": "grave_removed", "side": victim, "card": heroes[victim].grave.pop_front()})
		"unsummon":
			# The card returns to its original owner's hand.
			if creatures.has(target):
				_give_card(origin(target), creatures[target].card)
				_remove_creature(target, "unsummon")
		"symbiosis":
			var gain := 2 * creatures.size()
			heroes[side].health += gain
			_emit({"kind": "heal", "target": side, "amount": gain})
		"sacrifice_heal":
			# Cannibalism: the caster gains the sacrifice's current toughness.
			var gain := int(cast_target.toughness)
			# Cannibal mastery spares the sacrifice.
			if ELSpecs.roll(self, side, "RPLO") == 0: _kill(target)
			heroes[side].health += gain
			_emit({"kind": "heal", "target": side, "amount": gain})
		"polymorph":
			# The caster's health becomes the target's toughness (second game: power + toughness).
			var victim: Dictionary = cast_target
			var value := int(victim.toughness) + (maxi(0, int(victim.power)) if second_rules(card) else 0)
			_kill(target)
			_emit({"kind": "heal", "target": side, "amount": value - int(heroes[side].health)})
			heroes[side].health = value
		"twister":
			# A dead target has lost its own bonuses; a protected survivor retains them.
			var power := _bare_stats(target).x if creatures.has(target) else int(cast_target.power)
			if creatures.has(target): _mark(target, "TWST", 0, 0, {"fixed": true})
			_destroy(target)
			if creatures.has(target): power = int(creatures[target].power)
			if power > 0: _damage(attacker, power)
		"fury_of_nature":
			var doomed: Array[int] = []
			for c: Dictionary in army(0) + army(1): doomed.append(int(c.id))
			var attempts := 0
			for id: int in doomed:
				if not creatures.has(id): continue
				# Nature's friend: each creature's controller may spare it.
				if ELSpecs.roll(self, int(creatures[id].owner), "GFNS") > 0: continue
				_destroy(id)
				attempts += 1
			if second_rules(card):
				# The second game: the caster's opponent draws one spell per creature destroyed.
				var deaths := 0
				for id: int in doomed:
					if not creatures.has(id): deaths += 1
				for i in deaths: _draw(1 - side)
				# Original - creates one Draw Target cue
				# after those draws, only for a positive actual death count.
				# This transient event does not enter the saved game state.
				_emit({"kind": "fury_result", "deaths": deaths, "target": 1 - side})
			else:
				# EL1 FuryOfNature@ queues its second, hero-bound
				# GreenDamage only for a positive number of attempted hits.
				# Count includes regenerated survivors. The visual callback must
				# use the attacking hero, which can differ from the caster.
				_emit({"kind": "fury_result", "attempts": attempts, "attacker": attacker})
				if attempts > 0: _damage(attacker, attempts)
		"clone": _summon(side, cast_target.card)
		"pale_blast":
			# The latest enchantment goes if it can; a Pale creature then takes 3.
			# Since update 1.03 a mark that cannot be removed (a grass snake's
			# growth) no longer shields the enchantments cast before it.
			var latest := {}
			if creatures.has(target):
				for e: Dictionary in creatures[target].enchantments:
					if profile.id != "el2" or dispellable(target, e): latest = e
			if not latest.is_empty() and dispellable(target, latest): _remove_enchantment(target, int(latest.id))
			if creatures.has(target) and pale(target): _damage(target, 3, false, false, true, true)
		"pale_cleave":
			# A creature killed during payment has already left play; do not
			# return a second copy of its graveyard card to the owner's hand.
			if creatures.has(target):
				if pale(target):
					# Destroyed without dissipating (regeneration still applies).
					_plane_guard = true
					_damage(target, maxi(1, int(creatures[target].toughness) - int(creatures[target].damage)), false, false, true, true, true)
					_plane_guard = false
				else:
					# A spell-jammer goes back as its trap card (see hand_card).
					_give_card(origin(target), creatures[target].card)
					_remove_creature(target, "unsummon")
		"ripple":
			for c: Dictionary in creatures.values():
				if in_plane(c.id): _damage(c.id, 3, false, false, true, true)
			_enchant("ORPL", side, side, {"fixed": true})
		"pale_theft":
			for victim in 2:
				var races := {}
				for c: Dictionary in army(victim):
					if pale(c.id): races[race(c.id)] = true
				var lost := mini(races.size(), heroes[victim].hand.size())
				_discard_random(victim, lost)
				for i in lost: _draw(1 - victim)
		"flux":
			# N = the caster's non-Pale creatures, in either aspect; every creature
			# in the plane takes N bypass damage (no death save there).
			var n := 0
			for c: Dictionary in army(side):
				if not pale(c.id): n += 1
			if n > 0:
				for id: int in creatures.keys():
					if in_plane(id): _damage(id, n, false, false, true, true)
		"pale_calamity":
			# Each hero discards one random card per own creature in the plane; nobody draws.
			for victim in 2:
				var count := 0
				for c: Dictionary in army(victim):
					if in_plane(c.id): count += 1
				_discard_random(victim, count)
		"banish":
			if plane_change(target, true): _draw(side)
		"vaporize":
			for c: Dictionary in army(0) + army(1):
				if creatures.has(c.id) and pale(c.id) and not in_plane(c.id): plane_change(c.id, true)
		"pale_revival":
			# Destroyed from the plane (regeneration still applies), then a graveyard
			# creature returns under the caster while the army has room, but only
			# if the target died: update 1.03 checks its dying flag after the hit,
			# so a target saved by Lifeguard or its regeneration
			# brings nothing back (#306; the first release revived regardless).
			var grave_side := grave_index / GRAVE_SIDE
			var grave_slot := grave_index % GRAVE_SIDE
			var revived: String = heroes[grave_side].grave[grave_slot]
			# The original 1e6 bypass hit; the remaining toughness gives the same result
			# without an inflated damage figure. A creature's own regeneration still
			# saves it (its owner pays as usual); regeneration lent by coloured
			# enchantments or army auras is dormant in the plane, so those die.
			_damage(target, maxi(1, int(creatures[target].toughness) - int(creatures[target].damage)), false, false, true, true, true)
			if not creatures.has(target) and army(side).size() < 10:
				if grave_slot >= heroes[grave_side].grave.size() or heroes[grave_side].grave[grave_slot] != revived: grave_slot = heroes[grave_side].grave.rfind(revived)
				if grave_slot >= 0:
					heroes[grave_side].grave.remove_at(grave_slot)
					_revive(side, revived)
		"gift":
			# A permanent change of controller and owner; an undispellable mark
			# that speeds the receiver's ether disturbance (see `gift_turns`).
			if creatures.has(target):
				var gifted: Dictionary = creatures[target]
				_unassign(target)
				_move_army(gifted, 1 - side)
				gifted.erase("origin")
				# The receiver must wait a turn to act with it.
				if not has_flag(target, "NSS"): gifted.sick = true
				_refresh_armies()
				# The receiver's army enchantments do not cover it (see `army_auras`);
				# a creature that dies on changing sides takes no mark.
				if creatures.has(target): _enchant("GIFT", side, target, {"fixed": true})
		"swap":
			# The sacrifice dies first; the destroyed creature's controller then gains its toughness, even if
			# it survives. Naming the sacrifice twice only sacrifices it; its controller still gains its
			# toughness, read without its own enchantments.
			if grave_index == target:
				var gain := _bare_stats(target).y if creatures.has(target) else int(cast_target.toughness)
				var controller := int(cast_target.owner)
				_kill(target)
				heroes[controller].health += gain
				_emit({"kind": "heal", "target": controller, "amount": gain})
			else:
				_kill(target)
			if grave_index != target and creatures.has(grave_index):
				var gain := int(creatures[grave_index].toughness)
				var controller := int(creatures[grave_index].owner)
				_destroy(grave_index)
				heroes[controller].health += gain
				_emit({"kind": "heal", "target": controller, "amount": gain})
		"bounce_all":
			# Every affected creature returns to its original owner's hand without dying.
			for victim_side in 2:
				for c: Dictionary in army(victim_side):
					if not creatures.has(c.id): continue
					# Unsummoning mastery: the controller may keep each creature in play.
					if ELSpecs.roll(self, victim_side, "UGUS") > 0 or has_flag(c.id, "NoAffect") or in_plane(int(c.id)): continue
					_give_card(origin(c.id), c.card)
					_remove_creature(c.id, "unsummon")
		"amnesia":
			for victim in 2: _discard_random(victim, heroes[victim].hand.size())
			if second_rules(card): _draw(side)
		"mind_blast":
			var per_card := 3 if second_rules(card) else 2
			for victim in 2:
				var hurt: int = per_card * (heroes[victim].hand.size() - 5)
				# Mind shield: each point may be spared.
				if hurt > 0: hurt -= ELSpecs.roll(self, victim, "UMBD", hurt)
				if hurt > 0:
					# Original EL1 - and EL2 -:
					# after Mind Shield, queue a BlueMindBlast Target at each
					# positively damaged hero before that hero's damage.
					# A silent script cast does not present the original FX.
					if profile.id in ["el1", "el2"] and specs:
						_emit({"kind": "mind_blast_cue", "target": victim})
					_damage(victim, hurt)
		"hunger_both":
			# Since update 1.03 a creature a water link brings back to the other
			# side is not struck again: the victims are fixed before any dies.
			var starved: Array = army(0) + army(1)
			for victim_side in 2:
				for c: Dictionary in starved.filter(func(x: Dictionary) -> bool: return int(x.owner) == victim_side):
					if creatures.has(c.id) and c.power > 0:
						# EL1 RavagingHunger@ and EL2@
						# register a Target cue before each eligible figure's
						# damage, in side then creature order.
						if profile.id in ["el1", "el2"]:
							_emit({"kind": "hunger_victim_cue", "target": int(c.id)})
						_damage(c.id, int(c.power) + int(rule.get("amount", 0)))
		"redraw":
			for victim: int in ([0, 1] if rule.get("scope") == "both" else [side]):
				var count: int = heroes[victim].hand.size()
				_discard_random(victim, count)
				if not rule.get("retry", true):
					for i in count: _draw(victim)
					continue
				# Rejected classes do not count; 31 failed draws in a row give up.
				var failures := 0
				while heroes[victim].hand.size() < count and failures < 31:
					if _draw(victim, String(rule.get("reject", ""))): failures = 0
					else: failures += 1
		"ban":
			if second_rules(card): _discard_random(1 - side, heroes[1 - side].hand.size() - heroes[side].hand.size())
			else:
				for victim in 2: _discard_random(victim, 2)
		"discard_creatures":
			for attempt in int(rule.amount):
				var choices: Array[int] = []
				for i: int in hand_display(target):
					if profile.table("CombatCreatures").has(heroes[target].hand[i]): choices.append(i)
				if choices.is_empty(): break
				var gone := _take_card(target, choices[random_index(choices.size())])
				_emit({"kind": "discard", "side": target, "card": gone})
	if rule.effect == "summon":
		# A successful creature spell triggers each copy, regardless of its caster.
		# Grave returns and exchanges summon creatures without casting their spells.
		for recipient in 2:
			for e: Dictionary in heroes[recipient].enchantments:
				if e.card == "MNTX":
					_change_ether(recipient, 2)
					# Mana Vortex (both games) registers GainMana at
					# its enchanted hero for every successful creature spell.
					_emit({"kind": "mana_vortex_cue", "side": recipient})
	elif profile.table("CombatSpells")[card].get("Class") != "Creature":
		# Data attraction: each earlier copy draws a spell, then hurts its holder.
		if attractions < 0: attractions = _enchantment_count(side, "TRLB") - (1 if card == "TRLB" else 0)
		for copy in attractions:
			_draw(side)
			# Since update 1.03 the second game's attraction hurts by 2, and
			# nothing protects from it.
			if second_rules("TRLB"): _hero_damage_kind = 2
			_trigger_damage("TRLB", side, 2 if second_rules("TRLB") else 3)
			_hero_damage_kind = 0
		if profile.table("CombatSpells")[card].get("Class") == "Sorcery" and not traps.is_empty(): _spell_traps(side, card, extra_ether, traps, paid)
	_discard_cause = previous_cause
	if not specs and not post_specs: return
	# Velos and halo specialisations summon a second creature; elixir draws a card.
	if rule.effect == "summon":
		var kind := str(profile.table("CombatCreatures").get(card, {}).get("Race", ""))
		if (kind == "Velos" and ELSpecs.roll(self, side, "BVLD") > 0) or (kind == "Halo" and ELSpecs.roll(self, side, "GHLD") > 0):
			if army(side).size() < 10: _summon(side, card)
	if ELSpecs.roll(self, side, "CEXC") > 0: _draw(side)

func army(side: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for creature: Dictionary in creatures.values():
		if creature.owner == side: result.append(creature)
	return result

func ready(id: int) -> bool:
	return creatures.has(id) and not creatures[id].resting and not creatures[id].sick

func has_flag(id: int, flag: String) -> bool:
	return creatures.has(id) and (creatures[id].flags.has(flag) or creatures[id].get("granted", []).has(flag))

## The hornet mastery's roll; other creatures and heroes draw nothing.
func _hornet(id: int) -> bool:
	return race(id) == "Hornet" and _held_roll(id, int(creatures[id].owner), "GHRI", _strike_specs)

## One specialisation trial whose announcement is held in `held` under `id`
## (see _strike_specs) instead of shown as it is drawn. The draw itself, and
## so the random sequence, is the same as ELSpecs.roll's.
func _held_roll(id: int, side: int, code: String, held: Dictionary) -> bool:
	var hits := ELSpecs.roll(self, side, code, 1, false)
	if hits > 0 and not expected_specs:
		if not held.has(id): held[id] = []
		held[id].append({"kind": "spec", "side": side, "spec": code, "count": hits})
	return hits > 0

## Announces what `held` keeps for `id`, in the order it was drawn.
func _announce_held(id: int, held: Dictionary) -> void:
	if not held.has(id): return
	var events: Array = held[id]
	held.erase(id)
	for data: Dictionary in events: _emit(data)

## Announces everything `held` still keeps: a success whose blow never came
## (the creature fell first) is still reported once its fight is over.
func _announce_all_held(held: Dictionary) -> void:
	for id: int in held.keys(): _announce_held(id, held)

func race(id: int) -> String:
	return str(profile.table("CombatCreatures").get(creatures[id].card, {}).get("Race", "")) if creatures.has(id) else ""

## Same-race attack partner for a guard: any declared attacker of that race.
func _team_partner(id: int, guards_count := true, excluding := -1) -> bool:
	for other: int in attacks:
		if other != id and other != excluding and creatures.has(other) and race(other) == race(id) and (guards_count or not has_flag(other, "TeamAttack")): return true
	return false

func attack_cost(id: int) -> int:
	return global_enchantment_count("LSDS") if creatures.has(id) else 0

## Rest alone does not withdraw a declared attacker. Effects that cancel an
## attack remove its assignment explicitly.
func can_attack(id: int, declared := false) -> bool:
	return phase == Phase.ATTACK and (ready(id) or (declared and creatures.has(id) and not creatures[id].sick)) and creatures[id].owner == attacker and not has_flag(id, "NoAttack") and not in_plane(id) \
		and global_enchantment_count("FOGG") + global_enchantment_count("WLDT") + global_enchantment_count("EWLD") == 0 and not _forest_holds(id, 1 - attacker)

func can_declare_attack(id: int) -> bool:
	return not attacks.has(id) and can_attack(id) and attack_cost(id) <= available_mana(attacker) \
		and (not has_flag(id, "TeamAttack") or _team_partner(id))

## Dense, Dark and Ancient Forest: the highest power an opposing creature
## may have and still be kept from attacking.
func forest_limit(card: String) -> int:
	match card:
		"DNFR": return 1
		"DRFR": return 3 if second_rules(card) else 2
		"ANFR": return 5 if second_rules(card) else 3
	return -1

## True while a forest on hero `side` keeps creature `id` from attacking.
func _forest_holds(id: int, side: int) -> bool:
	if creatures[id].owner == side: return false
	for card: String in ["DNFR", "DRFR", "ANFR"]:
		if creatures[id].power <= forest_limit(card) and _enchantment_count(side, card) > 0: return true
	return false

func toggle_attack(id: int) -> bool:
	if searching: return _toggle_attack_now(id)
	return _accept({"kind": "attack", "id": id}, _toggle_attack_gated.bind(id))

func _toggle_attack_gated(id: int) -> bool:
	if gate == null: return _toggle_attack_now(id)
	var action := {"kind": "retreat" if attacks.has(id) else "attack", "side": attacker, "id": id}
	if not gate.gate_check(self, action): return _refused()
	var ok := _toggle_attack_now(id)
	gate.gate_done(self, action, ok)
	return ok

func _toggle_attack_now(id: int) -> bool:
	error = ""
	if not can_attack(id): return _fail("This creature cannot attack now.")
	if attacks.has(id):
		if has_flag(id, "Berserk"): return _fail("An aggressive creature must attack when able.")
		for guard: int in attacks:
			if guard != id and has_flag(guard, "TeamAttack") and not _team_partner(guard, false, id):
				return _fail("Recall the guard first; it needs an attacking creature of its race.")
		attacks.erase(id)
	else:
		if has_flag(id, "TeamAttack") and not _team_partner(id): return _fail("A guard can attack only together with a creature of its race.")
		var tax := attack_cost(id)
		# A script can leave a hero owing ether; what is free needs none.
		if tax > available_mana(attacker): return _fail("Not enough ether to send this creature into attack.")
		_spend_ether(attacker, tax)
		# A positive attack-assignment tax queues LoseMana at the declared
		# attacker after the ether is spent (EL1 -, Target =
		# the creature's figure; EL2 -).
		if profile.id in ["el1", "el2"] and tax > 0:
			_emit({"kind": "attack_tax_effect", "side": attacker, "target": id, "amount": tax})
		attacks.append(id)
	_check_winner()
	changed.emit()
	return true

func available_mana(side: int) -> int:
	return maxi(0, int(heroes[side].mana))

func assign_block(blocker: int, target: int) -> bool:
	if searching: return _assign_block_now(blocker, target)
	return _accept({"kind": "block", "id": blocker, "target": target}, _assign_block_gated.bind(blocker, target))

func _assign_block_gated(blocker: int, target: int) -> bool:
	if gate == null: return _assign_block_now(blocker, target)
	var action := {"kind": "block", "side": 1 - attacker, "id": blocker, "target": target}
	if not gate.gate_check(self, action): return _refused()
	var ok := _assign_block_now(blocker, target)
	gate.gate_done(self, action, ok)
	return ok

## Why `blocker` cannot block `target` now, or "" when it can.
func block_problem(blocker: int, target: int) -> String:
	if phase != Phase.DEFENCE or not creatures.has(blocker) or not ready(blocker) or creatures[blocker].owner != 1 - attacker or in_plane(blocker):
		return "Select a ready defending creature."
	if not attacks.has(target) or not creatures.has(target): return "Select an attacking creature to block."
	if has_flag(target, "Fly") and not has_flag(blocker, "Fly") and not has_flag(blocker, "InterceptFly"): return "A ground creature cannot block a flying creature."
	if has_flag(target, "UB"): return "This creature cannot be blocked."
	if (creatures[target].card in ELCatalog.WALL_BLOCKED or has_flag(target, "Elusive")) and race(blocker) != "Wall" and not has_flag(blocker, "InterceptElusive"): return "Only bodyguards can block this creature."
	if race(target) == "Beholder" and race(blocker) == "Wall" and creatures.values().any(func(c: Dictionary) -> bool: return c.card == "BHMO"):
		return "Walls cannot block beholders while a beholder mother is in play."
	return ""

func _assign_block_now(blocker: int, target: int) -> bool:
	error = ""
	var problem := block_problem(blocker, target)
	if not problem.is_empty(): return _fail(problem)
	if blocks.get(blocker, -1) == target:
		blocks.erase(blocker)
	else:
		# Reinsertion records the player's chosen blocker order.
		blocks.erase(blocker)
		blocks[blocker] = target
	changed.emit()
	return true

func abilities(id: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if id in [0, 1]:
		for e: Dictionary in heroes[id].enchantments:
			if not ELCatalog.HERO_ABILITIES.has(e.card): continue
			var ability: Dictionary = ELCatalog.HERO_ABILITIES[e.card].duplicate()
			if second_rules(e.card): ability.merge(ELCatalog.SECOND_HERO_ABILITIES.get(e.card, {}), true)
			ability.effect = ability.key
			ability.key += ":" + str(e.id)
			ability.name = card_name(e.card)
			ability.enchantment = e.id
			ability.enchantment_card = e.card
			ability.used = e.get("used", false)
			# Cast with spell potency (ELBattleBoons), each use does as much more.
			ability.might = int(e.get("might", 0))
			if ability.has("amount"): ability.amount = int(ability.amount) + int(ability.might)
			result.append(ability)
		for index in heroes[id].get("artifacts", []).size():
			var item: Dictionary = heroes[id].artifacts[index]
			var rule := artifact_rule(item)
			result.append({"key": "artifact:%d" % index, "effect": "artifact", "artifact": index, "card": item.spell,
				"name": artifact_title(item), "target": rule.target, "cost": 0, "charges": int(item.charges)})
		return result
	if not creatures.has(id): return result
	if not ELCatalog.first_ability(profile, creatures[id].card).is_empty():
		var ability: Dictionary = ELCatalog.first_ability(profile, creatures[id].card)
		ability.name = ability_name(creatures[id].card)
		if ability.key == "tap_walls": ability.cost = _resting_walls(1 - int(creatures[id].owner)).size()
		# The Wall of Unreality's suggestion may be bought again and again while
		# there is ether (player report #130); only Rouse is once a round.
		if ability.key in ["rouse", "orc_rite"]: ability.used = creatures[id].get("ability_used", {}).get(ability.key, false)
		result.append(ability)
	if profile.id == "el2" and pale(id): result.append_array(_pale_abilities(id))
	# Spores need neither a ready nor a settled fingus.
	if creatures[id].card == "SPFG": result.append({"key": "spores", "name": "Burning spores", "target": "any", "cost": 0, "ready": false})
	if creatures[id].card == "CAFG": result.append({"key": "spores", "name": "Stinging spores", "target": "any", "cost": 0, "ready": false})
	if creatures[id].card == "RFPT": result.append({"key": "disenchant", "name": "Piercing gaze", "target": "enchantment", "cost": -1})
	if creatures[id].card == "WLIL": result.append({"key": "illusion", "name": "Shadows of the dead", "target": "none", "cost": 1, "ready": false, "used": creatures[id].get("ability_used", {}).get("illusion", false)})
	if enfeebled(id): result.append({"key": "wake", "name": "Break enfeeblement", "target": "none", "cost": 3, "ready": false})
	if _enchantment_count(id, "WNPZ") > 0:
		result.append({"key": "unparalyze", "name": "Break paralysis", "target": "none", "cost": 4, "health_cost": 4, "ready": false, "resting": true})
	if _enchantment_count(id, "IMMB") > 0:
		var price := 3 if second_rules("IMMB") else 2
		result.append({"key": "awaken", "name": "Awaken", "target": "none", "cost": price, "health_cost": price, "ready": false, "resting": true})
	return result

## Pale abilities: dissipation, the race's manifestation and the card's own
## rest ability. Rest abilities need a ready creature, unused this turn, and tap it.
func _pale_abilities(id: int) -> Array[Dictionary]:
	var c: Dictionary = creatures[id]
	var used: Dictionary = c.get("ability_used", {})
	var result: Array[Dictionary] = [{"key": "dissipate", "name": card_name("AOUP"), "target": "none", "cost": 0, "pale": true, "rest": true, "ready": false, "used": used.get("dissipate", false)}]
	var manifest: Dictionary = ELCatalog.PALE_RACE_ABILITIES.get(race(id), {})
	if not manifest.is_empty():
		result.append({"key": manifest.key, "name": card_name(manifest.text), "target": manifest.target, "cost": 0, "pale": true, "ready": false})
	if race(id) == "OutSpellJammer":
		result.append({"key": "courtesy", "name": card_name("AOLS"), "target": "none", "cost": 1, "pale": true, "ready": false})
	if ELCatalog.PALE_ABILITIES.has(c.card):
		var own: Dictionary = ELCatalog.PALE_ABILITIES[c.card].duplicate()
		own.merge({"name": ability_name(c.card), "pale": true, "rest": true, "ready": false, "used": used.get(own.key, false)}, true)
		result.append(own)
	return result

func _pale_error(id: int, d: Dictionary) -> String:
	var c: Dictionary = creatures[id]
	var side := int(c.owner)
	var sealed := global_enchantment_count("PLSL") > 0
	var busy: bool = c.resting or c.sick or attacks.has(id) or blocks.has(id)
	if d.get("rest", false) and (busy or d.get("used", false)): return "This creature must be ready and unused this turn."
	if available_mana(side) < int(d.cost): return "Not enough ether."
	match d.key:
		"dissipate":
			if in_plane(id): return "This creature is already in the Colourless Plane."
			if sealed: return "A planar seal blocks every change of aspect."
			if _enchantment_count(id, "PRBN") > 0: return "Lock Aspect keeps this creature in the Ether."
		"sinister", "fiendish", "cryptic", "mystic":
			# Manifesting leaves the plane.
			if not in_plane(id): return "This creature is not in the Colourless Plane."
			if d.key == "fiendish" and heroes[side].channels < 1: return "This needs an ether channel."
			if d.key == "fiendish" and sealed: return "A planar seal blocks every change of aspect."
			if d.key == "cryptic" and heroes[side].hand.is_empty(): return "This needs a card in hand."
			# Mystic manifestation dispels an enchantment its hero cast: with none
			# in play the command is unavailable (player report #96).
			if d.key == "mystic" and not _has_own_dispellable(side): return "There is no enchantment cast by your hero to remove."
		"cruel":
			if not in_plane(id): return "This creature is not in the Colourless Plane."
			if sealed: return "A planar seal blocks every change of aspect."
		"courtesy":
			if busy: return "This creature must be ready."
		"channel_ether":
			if heroes[side].channels < 1: return "This needs an ether channel."
		"ether_plea":
			if int(heroes[1 - side].mana) <= 0: return "Your opponent has no ether."
		"absorb", "weave", "transpose":
			# With no enchantment it could take, the command is unavailable
			# (player report #120), as for Mystic manifestation.
			if not _has_pale_enchantment_target(side, d): return "There is no enchantment this ability can take."
	return ""

## Whether some enchantment in play suits Absorption, Weaving or
## Transposition for hero `side`, at a price it can pay.
func _has_pale_enchantment_target(side: int, d: Dictionary) -> bool:
	for holder: int in [0, 1] + creatures.keys():
		for e: Dictionary in entity(holder).enchantments:
			if _pale_enchantment_error(side, d, holder, e).is_empty(): return true
	return false

## Whether some character holds an enchantment hero `side` cast that may be removed.
func _has_own_dispellable(side: int) -> bool:
	for holder: int in [0, 1] + creatures.keys():
		for e: Dictionary in entity(holder).enchantments:
			if int(e.get("owner", -1)) == side and dispellable(holder, e): return true
	return false

func _pale_enchantment_price(d: Dictionary, chosen: Dictionary) -> int:
	# Since 1.03 the Spellweaver pays 1+X and the Spellshifter 2+X.
	var price := int(d.cost)
	if d.key in ["weave", "transpose"]:
		price += int(profile.table("CombatSpells").get(chosen.card, {}).get("Cost", 0))
	return price

func _pale_enchantment_error(side: int, d: Dictionary, holder: int, chosen: Dictionary) -> String:
	if chosen.is_empty(): return "Select an enchantment."
	if d.key == "mystic" and int(chosen.owner) != side: return "Choose an enchantment cast by your hero."
	if d.key == "weave":
		# Weaving copies without dispelling, so it also reaches pale holders.
		if chosen.get("fixed", false): return "This enchantment has no caster to copy."
	elif not dispellable(holder, chosen): return "This enchantment cannot be removed."
	if available_mana(side) < _pale_enchantment_price(d, chosen): return "Not enough ether."
	return ""

## Per-entry eligibility after the player has selected an ability.
func ability_accepts_enchantment(source: int, key: String, holder: int, choice: int) -> bool:
	var chosen := _enchantment_by_id(holder, choice)
	if chosen.is_empty(): return false
	var side := active_side()
	if key in ["dispel", "disenchant", "orc_rite"]:
		return _dispel_ability_error(side, key, holder, chosen).is_empty()
	for d: Dictionary in abilities(source):
		if d.key != key or d.target != "enchantment": continue
		if d.get("pale", false): return _pale_enchantment_error(side, d, holder, chosen).is_empty()
		if d.has("artifact"): return artifact_choice_error(side, int(d.artifact), holder, choice).is_empty()
	return false

func _pale_ability(id: int, d: Dictionary, target: int, choice: int) -> bool:
	var invalid := _pale_error(id, d)
	if not invalid.is_empty(): return _fail(invalid)
	var c: Dictionary = creatures[id]
	var side := int(c.owner)
	var price := int(d.cost)
	var chosen := {}
	match d.key:
		"sinister":
			if target not in [0, 1] or choice < 0 or choice >= heroes[target].grave.size(): return _fail("Choose a card in a graveyard.")
		"cruel", "pale_devour":
			var problem := _pale_creature_target_error(id, d, target)
			if not problem.is_empty(): return _fail(problem)
		"mystic", "absorb", "weave", "transpose":
			chosen = _enchantment_by_id(target, choice)
			var problem := _pale_enchantment_error(side, d, target, chosen)
			if not problem.is_empty(): return _fail(problem)
			price = _pale_enchantment_price(d, chosen)
		"ether_plea":
			if entity(target).is_empty() or not targetable(target): return _fail("Select a creature or hero.")
	if d.get("rest", false):
		if not c.has("ability_used"): c.ability_used = {}
		c.ability_used[d.key] = true
		c.resting = true
	_spend_ether(side, price)
	_emit({"kind": "ability", "source": id, "side": side, "ability": d.key, "name": d.name, "target": target})
	match d.key:
		"dissipate":
			plane_change(id, true)
			if creatures.has(id) and c.damage >= c.toughness: _kill(id)
		"sinister":
			# The graveyard card is consumed even when a seal keeps the samurai pale.
			plane_change(id, false)
			heroes[target].grave.remove_at(choice)
		"cruel":
			_kill(target)
			plane_change(id, false)
		"fiendish":
			plane_change(id, false)
			_change_ether(side, 0, -1)
			if searching: channels_given[side] += 1
		"mystic":
			_remove_enchantment(target, choice)
			plane_change(id, false)
		"cryptic":
			plane_change(id, false)
			_discard_random(side, 1)
		"courtesy":
			_kill(id)
			_draw(side)
		"channel_ether": _change_ether(side, 3, -1)
		"ether_plea":
			var drained := int(heroes[1 - side].mana)
			_change_ether(1 - side, -drained)
			_damage(target, drained)
		"pale_heal":
			var gain := army(side).size()
			heroes[side].health += gain
			_emit({"kind": "heal", "target": side, "amount": gain})
		"absorb":
			_remove_enchantment(target, choice)
			_change_ether(side, int(profile.table("CombatSpells")[chosen.card].Cost))
		"weave": _give_card(side, chosen.card)
		"transpose":
			_remove_enchantment(target, choice)
			_give_card(side, chosen.card)
		"pale_devour":
			var prey: Dictionary = creatures[target]
			var remaining := int(prey.toughness) - int(prey.damage)
			var prey_power := int(prey.power)
			_damage(target, maxi(1, remaining), false, false, true, true, true)
			if not creatures.has(target) and creatures.has(id):
				# The hero's GainLife (Reaper, Destroyer) or GainMana (Slayer)
				# belongs to the kill: a prey that survives shows neither.
				_emit({"kind": "devour_gain_cue", "source": id, "side": side, "card": c.card})
				match c.card:
					"OUD1", "OUD2":
						_mark(id, c.card, 1, 1, {"fixed": true})
						# EL2: attaching the growth plays
						# PosAttack, PosDefence and PosRune at the Devourer.
						_emit({"kind": "devour_growth", "target": id})
						var gain := maxi(0, remaining) if c.card == "OUD1" else maxi(0, prey_power)
						if gain > 0:
							heroes[side].health += gain
							_emit({"kind": "heal", "target": side, "amount": gain})
					"OUD3": _change_ether(side, 0, 1)
	_finish_action()
	return true

func _pale_creature_target_error(id: int, ability: Dictionary, target: int) -> String:
	var c: Dictionary = creatures[id]
	if ability.key == "cruel":
		if not creatures.has(target) or target == id or creatures[target].owner != c.owner or has_flag(target, "NoTarget"): return "Select another of your creatures."
		return ""
	if not creatures.has(target) or target == id or not targetable(target): return "Select a creature in the Ether."
	# Since update 1.03 the Pale Scourge cannot devour walls.
	if c.card == "OUD1" and race(target) == "Wall": return "Walls cannot be devoured."
	var prey: Dictionary = creatures[target]
	if ability.measure != "toughness" and prey.power >= c.power: return "This creature is too strong to devour."
	if ability.measure != "power" and prey.toughness >= c.toughness: return "This creature is too strong to devour."
	return ""

## First-game abilities that tap their creature require it to be out of combat.
func _in_combat(id: int) -> bool:
	return not ELCatalog.first_ability(profile, creatures[id].card).is_empty() and (attacks.has(id) or blocks.has(id))

func ability_name(card: String) -> String:
	var text := profile.text(str(profile.table("CombatSpells").get(card, {}).get("AbilityText", "")))
	return text.get_slice(". ", 0).trim_suffix(".") if not text.is_empty() else card_name(card)

## Opponent's untapped Wall-race creatures, the targets and price of the swarm's gaze.
func _resting_walls(side: int) -> Array[int]:
	var result: Array[int] = []
	for c: Dictionary in army(side):
		if not c.resting and race(c.id) == "Wall": result.append(c.id)
	return result

## Graveyard entries an ability may choose on `side`'s graveyard.
func grave_ability_targets(id: int, key: String, side: int) -> Array[int]:
	var result: Array[int] = []
	if id in [0, 1] and side == id and (key.get_slice(":", 0) in ["rebirth", "second_birth", "repair"] or (key.begins_with("artifact:") and heroes[id].artifacts[int(key.get_slice(":", 1))].spell == "RDRS")):
		# Hero graveyard abilities choose any creature card in the own graveyard.
		for index in heroes[side].grave.size():
			if profile.table("CombatCreatures").has(heroes[side].grave[index]): result.append(index)
		return result
	if id in [0, 1] and key.begins_with("artifact:"):
		# An artifact made from a graveyard spell takes what the spell may.
		for index in heroes[side].grave.size():
			if artifact_choice_error(id, int(key.get_slice(":", 1)), side, index).is_empty(): result.append(index)
		return result
	if not creatures.has(id) or side not in [0, 1]: return result
	var owner: int = creatures[id].owner
	var grave: Array = heroes[side].grave
	for index in grave.size():
		var card: String = grave[index]
		match key:
			"gnaw", "sinister": result.append(index)
			"recall_lamia":
				if side == owner and str(profile.table("CombatCreatures").get(card, {}).get("Race", "")) == "Lamia": result.append(index)
			"recall_spirit":
				if side == owner and card == "WRSP": result.append(index)
			"recall_rat":
				if side == owner and str(profile.table("CombatCreatures").get(card, {}).get("Race", "")) == "Rat": result.append(index)
			"necromancy":
				if profile.table("CombatCreatures").has(card) and int(profile.table("CombatSpells")[card].Cost) <= int(ELCatalog.FIRST_ABILITIES[creatures[id].card].maximum): result.append(index)
	return result

## `listed` is abilities(id) when the caller already has it, so a panel
## asking about every ability of a hero with many enchantments builds the
## list once rather than once per ability.
func can_use_ability(id: int, key: String, listed: Variant = null) -> bool:
	var c := entity(id)
	if phase == Phase.FINISHED or c.is_empty() or int(c.get("owner", id)) != active_side(): return false
	if id >= 2 and _enchantment_count(id, "IRRT") + _enchantment_count(id, "MDNS") + _enchantment_count(id, "RDIS") > 0: return false
	if id < 2 and key.begins_with("artifact:"): return artifact_error(id, int(key.get_slice(":", 1))).is_empty() and artifact_has_target(id, int(key.get_slice(":", 1)))
	for ability: Dictionary in (listed if listed is Array else abilities(id)):
		if ability.key != key: continue
		if id >= 2 and in_plane(id) and not ability.get("pale", false): return false
		if ability.get("pale", false): return _pale_error(id, ability).is_empty() and _creature_ability_available(id, ability)
		if ability.get("used", false) or available_mana(active_side()) < maxi(int(ability.get("minimum", 0)), int(ability.cost)): return false
		if id >= 2 and ability.get("ready", true) and not ready(id): return false
		if id >= 2 and ability.get("ready", true) and _in_combat(id): return false
		if ability.get("resting", false) and not c.resting: return false
		if ability.get("tapped", false) and (not c.resting or c.sick): return false
		if ability.get("phase") == "attack" and phase != Phase.ATTACK: return false
		if id < 2: return _hero_ability_available(id, ability)
		return _creature_ability_available(id, ability)
	return false

## Hero enchantment abilities light up only while they have a legal target,
## as in both originals (player report #320): a sacrifice needs a creature of
## one's own, a revival a creature card in the own graveyard, Recharge a
## resting creature out of combat. Same target rules as _use_ability.
func _hero_ability_available(side: int, ability: Dictionary) -> bool:
	var own := func(target: int) -> bool: return creatures[target].owner == side and targetable(target)
	match String(ability.effect):
		# Transfer Aspects lights up only while some exchange can be paid for.
		"recycle":
			return creatures.keys().any(func(first: int) -> bool: return recycle_error(side, first, -1, int(ability.cost)).is_empty())
		"combine", "burnout", "spirit_lock", "sacrifice":
			return creatures.keys().any(own)
		"energize":
			return creatures.keys().any(func(target: int) -> bool: return creatures[target].resting and not in_plane(target) and not attacks.has(target) and not blocks.has(target))
		"repair":
			return not grave_ability_targets(side, "repair", side).is_empty()
		"rebirth":
			return army(side).size() < 10 and not grave_ability_targets(side, "rebirth", side).is_empty()
		"second_birth":
			if army(side).size() >= 10: return false
			for index: int in grave_ability_targets(side, "second_birth", side):
				if int(profile.table("CombatSpells")[heroes[side].grave[index]].Cost) <= available_mana(side): return true
			return false
	return true

## Creature commands light up only while their conditions can be met (both
## games: a marksman's shot needs an attacking enemy, a recall a card in a
## graveyard, a dispel an enchantment it may remove).
## Use the same target rules as execution, without spending ether or taking a turn.
func _creature_ability_available(id: int, ability: Dictionary) -> bool:
	var side: int = creatures[id].owner
	var key: String = ability.key
	if key in ["brood", "recall_spirit", "necromancy"] and army(side).size() >= 10: return false
	match key:
		"plague":
			# Both originals offer it whatever the graveyards hold (player report #311).
			return available_mana(side) > 0
		"siphon": return int(heroes[1 - side].mana) > 0
	match String(ability.target):
		"grave":
			return not grave_ability_targets(id, key, 0).is_empty() or not grave_ability_targets(id, key, 1).is_empty()
		"enchantment":
			# Pale enchantment abilities already check their own targets in _pale_error.
			if ability.get("pale", false): return true
			for holder: int in [0, 1] + creatures.keys():
				for enchantment: Dictionary in entity(holder).enchantments:
					if _dispel_ability_error(side, key, holder, enchantment).is_empty(): return true
			return false
		"creature":
			for target: int in creatures:
				if ability.get("pale", false):
					if _pale_creature_target_error(id, ability, target).is_empty(): return true
				elif _first_creature_target_error(id, ability, target).is_empty() and (key != "tap_race" or _tap_race_price(1 - side, target) <= available_mana(side)):
					return true
			return false
	return true

## `enchantment_id` is the chosen enchantment, graveyard index or, for Combine,
## the creature receiving the sacrifice. `amount` is the X of pay-X abilities.
func use_ability(id: int, ability: String, target := -1, enchantment_id := -1, amount := -1) -> bool:
	if searching: return _use_ability_hooked(id, ability, target, enchantment_id, amount)
	return _accept({"kind": "ability", "id": id, "key": ability, "target": target, "choice": enchantment_id, "amount": amount}, _use_ability_gated.bind(id, ability, target, enchantment_id, amount))

func _use_ability_gated(id: int, ability: String, target: int, enchantment_id: int, amount: int) -> bool:
	if gate == null: return _use_ability_hooked(id, ability, target, enchantment_id, amount)
	var action := {"kind": "ability", "side": int(entity(id).get("owner", id)) if not entity(id).is_empty() else -1, "id": id, "ability": ability,
		"target": target, "enchantment": enchantment_id, "amount": amount}
	if not gate.gate_check(self, action): return _refused()
	var ok := _use_ability_hooked(id, ability, target, enchantment_id, amount)
	gate.gate_done(self, action, ok)
	return ok

func _use_ability_hooked(id: int, ability: String, target := -1, enchantment_id := -1, amount := -1) -> bool:
	# A creature's ability index (0 = its first) for the script hook.
	var index := -1
	if scripts != null and creatures.has(id):
		var listed := abilities(id)
		for i in listed.size():
			if listed[i].key == ability: index = i
	var side := int(entity(id).get("owner", id)) if not entity(id).is_empty() else -1
	var user := _answered_card(id)
	var ability_first := false
	if id >= 2 and _answered():
		var offered := abilities(id)
		ability_first = not offered.is_empty() and offered[0].key == ability
	var previous := _log_source_card
	if not searching: _log_source_card = String(entity(id).get("card", ""))
	var ok := _use_ability(id, ability, target, enchantment_id, amount)
	_log_source_card = previous
	if not ok: return false
	if ability_first and target >= 2: _answer_scripts("ability", side, user, target)
	if ability_first: _drain_scripts()
	if index >= 0:
		var arguments: Array = [float(side), float(id), float(index)]
		if target >= 0: arguments.append(float(target))
		scripts.dispatch("CHook_OnVisualCreatureUseAbility", arguments)
		_drain_scripts()
		changed.emit()
	return true

func _use_ability(id: int, ability: String, target := -1, enchantment_id := -1, amount := -1) -> bool:
	error = ""
	var c := entity(id)
	if phase == Phase.FINISHED or c.is_empty() or int(c.get("owner", id)) != active_side(): return _fail("Select one of your characters.")
	var side := int(c.get("owner", id))
	if id >= 2 and _enchantment_count(id, "IRRT") + _enchantment_count(id, "MDNS") + _enchantment_count(id, "RDIS") > 0: return _fail("An enchantment prevents this creature from using abilities.")
	if id < 2 and ability.begins_with("artifact:"): return _use_artifact_now(id, int(ability.get_slice(":", 1)), target, enchantment_id)
	var definition := {}
	for item: Dictionary in abilities(id):
		if item.key == ability: definition = item
	if definition.is_empty(): return _fail("This character does not have that ability.")
	if id >= 2 and in_plane(id) and not definition.get("pale", false): return _fail("This ability cannot be used in the Colourless Plane.")
	if definition.get("pale", false): return _pale_ability(id, definition, target, enchantment_id)
	if definition.get("used", false): return _fail("This ability has already been used this turn.")
	if definition.get("ready", true) and id >= 2 and not ready(id): return _fail("This creature must be ready to use its ability.")
	if definition.get("ready", true) and id >= 2 and _in_combat(id): return _fail("This creature is in combat.")
	if definition.get("resting", false) and not c.resting: return _fail("This creature is already awake.")
	if definition.get("tapped", false) and (not c.resting or c.sick): return _fail("This creature must be resting to use its ability.")
	if definition.get("phase") == "attack" and phase != Phase.ATTACK: return _fail("This ability can be used only while attacking.")
	# Only the creature's own ability: breaking enfeeblement or paralysis on a
	# creature that has one is handled below like on any other.
	if id >= 2 and ELCatalog.first_ability(profile, c.card).get("key", "") == ability: return _first_ability(id, definition, target, enchantment_id, amount)
	if id < 2 and definition.has("enchantment"):
		if available_mana(side) < int(definition.cost): return _fail("This ability costs %d ether." % definition.cost)
		if definition.target == "any" and entity(target).is_empty(): return _fail("Select a creature or hero.")
		# Only Ether recycling may name a creature in the Colourless Plane.
		if target >= 2 and creatures.has(target) and in_plane(target) and definition.effect != "recycle": return _fail("This creature is in the Colourless Plane.")
		var sacrificed := Vector2i.ZERO
		if definition.effect == "combine":
			if not creatures.has(target) or creatures[target].owner != side or not targetable(target): return _fail("Select one of your creatures to sacrifice.")
			# Naming the sacrifice twice only sacrifices it.
			if not creatures.has(enchantment_id) or not targetable(enchantment_id): return _fail("Select another creature to receive its strength.")
			sacrificed = Vector2i(creatures[target].power, creatures[target].toughness)
		if definition.effect == "burnout":
			if not creatures.has(target) or creatures[target].owner != side or not targetable(target): return _fail("Select one of your creatures to sacrifice.")
			if enchantment_id == target or entity(enchantment_id).is_empty() or not targetable(enchantment_id): return _fail("Select another creature or a hero to burn.")
			sacrificed = Vector2i(maxi(0, int(creatures[target].power)) + int(definition.might), 0)
		if definition.effect == "recycle":
			var problem := recycle_error(side, target, enchantment_id, int(definition.cost))
			if not problem.is_empty(): return _fail(problem)
		if definition.effect in ["spirit_lock", "sacrifice"] and (not creatures.has(target) or creatures[target].owner != side or not targetable(target)):
			return _fail("Select one of your creatures to sacrifice.")
		if definition.effect == "energize":
			if not creatures.has(target) or not creatures[target].resting: return _fail("Select a resting creature.")
			if attacks.has(target) or blocks.has(target): return _fail("This creature is assigned to combat.")
		var price := 0 if definition.get("unpaid", false) else int(definition.cost)
		var revived := ""
		if definition.effect == "repair" and (target != side or not grave_ability_targets(id, definition.effect, side).has(enchantment_id)):
			return _fail("Choose a creature in your graveyard.")
		if definition.effect in ["rebirth", "second_birth"]:
			if army(side).size() >= 10: return _fail("A hero can control at most ten creatures.")
			if target != side or enchantment_id < 0 or enchantment_id >= heroes[side].grave.size() or not profile.table("CombatCreatures").has(heroes[side].grave[enchantment_id]):
				return _fail("Choose a creature in your graveyard.")
			revived = heroes[side].grave[enchantment_id]
			# Second birth pays the printed cost, without summoner discounts.
			if definition.effect == "second_birth": price = int(profile.table("CombatSpells")[revived].Cost)
			if available_mana(side) < price: return _fail("Not enough ether.")
		for e: Dictionary in c.enchantments:
			if e.id == definition.enchantment: e.used = true
		if definition.effect == "rebirth": _damage(side, 2)
		if definition.effect != "spirit_lock": _spend_ether(side, price)
		var ability_event := {"kind": "ability", "source": id, "side": side, "ability": ability, "name": definition.name, "target": target}
		ability_event.enchantment_card = definition.enchantment_card
		# Burnout has two targets: `target` is the sacrifice, while the
		# Fireball lands on `enchantment_id`. Keep the original two-choice
		# contract and identify the impact figure for EL2 presentation.
		if profile.id == "el2" and definition.effect == "burnout": ability_event.hit_target = enchantment_id
		# Outer Exchange's stream runs from the first choice to the second.
		if profile.id == "el2" and definition.effect == "recycle": ability_event.hit_target = enchantment_id
		# First game: a sacrifice spared by mastery shows no RedDamage either,
		# so the roll is taken before the event (nothing in between rolls).
		var spared: bool = definition.effect == "burnout" and ELSpecs.roll(self, side, "RBNO") != 0
		if profile.id == "el1" and definition.effect == "burnout":
			ability_event.hit_target = enchantment_id
			ability_event.spared = spared
		_emit(ability_event)
		match definition.effect:
			"heal":
				c.health += int(definition.amount)
				_emit({"kind": "heal", "target": id, "amount": int(definition.amount)})
			"fireball": _damage(target, int(definition.amount))
			"stone_rain":
				for victim: Dictionary in army(1 - side): _damage(victim.id, int(definition.amount))
			"energize": creatures[target].resting = false
			"burnout":
				# The sacrifice's power burns the chosen hero or creature; mastery spares it.
				if not spared: _kill(target)
				if sacrificed.x > 0: _damage(enchantment_id, sacrificed.x)
			"recycle":
				# Plane exchange: one creature manifests, then the other
				# dissipates, only if the first did, as in the original.
				if plane_change(target, false): plane_change(enchantment_id, true)
			"sacrifice":
				# First game: ether + power + toughness - 1 in one direct change (no
				# spending, so no mana thorns). Second game: the owner draws two instead.
				var value := int(creatures[target].power) + int(creatures[target].toughness)
				_kill(target)
				if second_rules("SACR"):
					for i in 2: _draw(side)
				elif value - 1 != 0:
					var before := int(heroes[side].mana)
					heroes[side].mana = maxi(0, before + value - 1)
					_emit({"kind": "ether", "side": side, "amount": int(heroes[side].mana) - before})
				# Original EL1 SACR – registers a second,
				# hero-bound GainMana AFTER its direct ether settlement.
				# The first GreenDamage cue was bound to the victim by
				# the ability event, before _kill. No rules or EL2 changes.
				if profile.id == "el1": _emit({"kind": "sacr_mana_gain_cue", "side": side})
			"spirit_lock":
				# Ether feeding: the sacrifice becomes ether channels; mastery spares it.
				if ELSpecs.roll(self, side, "GSLO") == 0: _kill(target)
				_change_ether(side, 0, int(definition.amount))
				_spend_ether(side, price)
			"combine":
				_kill(target)
				if creatures.has(enchantment_id): _enchant("CMBN", side, enchantment_id, {"power": sacrificed.x, "toughness": sacrificed.y})
			"rebirth", "second_birth":
				heroes[side].grave.remove_at(enchantment_id)
				_revive(side, revived)
			"repair":
				var repaired: String = heroes[side].grave[enchantment_id]
				heroes[side].grave.remove_at(enchantment_id)
				_give_card(side, repaired)
				_emit({"kind": "return_card", "side": side, "card": hand_card(repaired)})
				_damage(1 - side, 1 + int(definition.might))
		# Energy and repair masteries leave the hero ability unused this turn.
		if (definition.effect == "energize" and ELSpecs.roll(self, side, "BENG") > 0) or (definition.effect == "repair" and ELSpecs.roll(self, side, "BRST") > 0):
			for e: Dictionary in c.enchantments:
				if e.id == definition.enchantment: e.used = false
		_finish_action()
		return true
	match ability:
		"illusion":
			if available_mana(side) < 1: return _fail("Shadows of the dead costs 1 ether.")
			_spend_ether(side, 1)
			if not c.has("ability_used"): c.ability_used = {}
			if not c.has("temporary"): c.temporary = []
			c.ability_used.illusion = true
			# Original modifiers replace the base defence, retaining other enchantments.
			c.temporary.append({"id": next_enchantment, "kind": "illusion", "toughness": heroes[side].grave.size() + 1 - int(profile.table("CombatCreatures")[c.card].Toughness)})
			next_enchantment += 1
			_refresh_stats(c)
			_emit({"kind": "ability", "source": id, "side": side, "ability": ability, "target": id, "grave": heroes[side].grave.size()})
			# A wall left at lethal health by Shadows of the dead dies at once.
			if c.damage >= c.toughness: _kill(id)
		"awaken", "unparalyze":
			var price := int(definition.cost)
			if available_mana(side) < price: return _fail("Awakening costs %d ether and %d health." % [price, price])
			_spend_ether(side, price)
			_damage(side, price)
			c.resting = false
			_emit({"kind": "ability", "source": id, "side": side, "ability": ability, "target": id})
		"spores":
			# Carnivorous fingus may name itself; burning spores refuse it.
			if (target == id and c.card != "CAFG") or entity(target).is_empty(): return _fail("Select another creature or a hero.")
			var spore_damage := maxi(0, int(c.power)) if c.card == "CAFG" else 1
			_emit({"kind": "ability", "source": id, "side": side, "ability": ability, "target": target})
			# Deal the hit, including its reactions, before sacrificing the source.
			if not entity(target).is_empty(): _damage(target, spore_damage)
			# Fingus mastery, rolled after the spit lands: only three successes
			# out of three regenerate it for free, and only that is announced
			# (one or two successes leave the fingus to die, unannounced).
			var saved := ELSpecs.roll(self, side, "GFNR", 3, false) == 3
			if saved: _emit({"kind": "spec", "side": side, "spec": "GFNR", "count": 1})
			if saved: _emit({"kind": "regenerate", "target": id, "cost": 0, "effect": "RegenEffect"})
			elif creatures.has(id): _kill(id)
		"wake":
			if available_mana(side) < 3: return _fail("Breaking enfeeblement costs 3 ether.")
			_spend_ether(side, 3)
			# One break throws off one enfeeblement.
			var status := int(c.get("enfeebled", 0))
			if status > 1: c.enfeebled = status - 1
			elif status == 1:
				c.erase("enfeebled")
				c.erase("witched")
			else:
				for ench: Dictionary in c.enchantments.duplicate():
					if ench.card == "ENFL":
						_remove_enchantment(id, ench.id, false)
						break
			if not enfeebled(id): c.resting = false
			_emit({"kind": "ability", "source": id, "side": side, "ability": ability, "target": id})
		"disenchant":
			var chosen := _enchantment_by_id(target, enchantment_id)
			var problem := _dispel_ability_error(side, ability, target, chosen)
			if not problem.is_empty(): return _fail(problem)
			# The removal price, not a warded casting cost, paid once the enchantment is
			# gone: ether thorns it removes do not prick that payment.
			var price := enchantment_price(chosen)
			c.resting = true
			_unassign(id)
			_emit({"kind": "ability", "source": id, "side": side, "ability": ability, "target": target})
			_remove_enchantment(target, enchantment_id)
			_spend_ether(side, price)
	_finish_action()
	return true

func _dispel_ability_error(side: int, key: String, holder: int, enchantment: Dictionary) -> String:
	# Piercing Gaze has the same targets on both Pteroses. The reinforced
	# creature's separate disenchanting strike is handled by combat damage.
	if enchantment.is_empty() or not dispellable(holder, enchantment):
		return "Select an enchantment that can be removed."
	if key == "orc_rite":
		if int(heroes[side].channels) < 1: return "The rite needs an ether channel to sacrifice."
	elif available_mana(side) < enchantment_price(enchantment):
		return "Not enough ether to remove this enchantment."
	return ""

func _first_creature_target_error(id: int, definition: Dictionary, target: int) -> String:
	var side: int = creatures[id].owner
	if definition.key != "tap_race" and creatures.has(target) and not targetable(target): return "This creature is protected by a magic screen."
	match definition.key:
		"tap_target", "gaze":
			if not creatures.has(target): return "Select a creature."
			if definition.key == "gaze":
				if definition.measure == "power" and race(target) == "Wall": return "Walls resist this gaze."
				var beholders := 0
				for ally: Dictionary in army(side):
					if race(ally.id) == "Beholder": beholders += 1
				if int(creatures[target][definition.measure]) > beholders: return "Your beholders are too few for this creature."
		"sacrifice":
			if not creatures.has(target) or target == id or creatures[target].owner != side: return "Select another of your creatures to sacrifice."
		"shoot":
			if not creatures.has(target) or creatures[target].owner == side or not attacks.has(target): return "Select an attacking enemy creature."
		"slay":
			if not creatures.has(target) or target == id: return "Select another creature."
			if not creatures[target].resting or attacks.has(target) or blocks.has(target): return "Select a resting creature that is not in combat."
		"wall_break":
			if not creatures.has(target) or race(target) != "Wall": return "Select a wall."
		"hunt":
			# The hunter can name itself once its own power reaches four.
			if not creatures.has(target) or int(creatures[target].power) < 4: return "Select a creature with power 4 or more."
		"tap_race":
			if not creatures.has(target) or creatures[target].owner == side: return "Select an enemy creature."
			if in_plane(target): return "This creature is in the Colourless Plane."
			if not targetable(target): return "This creature is protected by a magic screen."
	return ""

func _tap_race_price(side: int, target: int) -> int:
	var price := 0
	var kind := race(target)
	for enemy: Dictionary in army(side):
		if not enemy.resting and race(enemy.id) == kind and (not second_battle() or not in_plane(enemy.id)): price += 1
	return price

func _first_ability(id: int, definition: Dictionary, target: int, grave_index: int, amount := -1) -> bool:
	var c: Dictionary = creatures[id]
	var side: int = c.owner
	var price := int(definition.cost)
	if definition.get("variable", false):
		# Pay-X abilities: X is chosen by the player and paid in full.
		if amount < int(definition.get("minimum", 0)) or amount > available_mana(side): return _fail("Choose how much ether to pay (up to %d)." % available_mana(side))
		price = amount
	if available_mana(side) < price: return _fail("This ability costs %d ether." % price)
	# A rejected ability is an illegal move: nothing is paid and nothing taps.
	if definition.target == "creature":
		var problem := _first_creature_target_error(id, definition, target)
		if not problem.is_empty(): return _fail(problem)
	match definition.key:
		"sting":
			if creatures.has(target) and not targetable(target): return _fail("This creature is protected by a magic screen.")
			if entity(target).is_empty(): return _fail("Select a creature or hero.")
		"gnaw", "recall_lamia", "recall_spirit", "recall_rat":
			if not grave_ability_targets(id, definition.key, target).has(grave_index): return _fail("Choose a suitable creature in a graveyard.")
		"brood":
			if army(side).size() >= 10: return _fail("A hero can control at most ten creatures.")
		"plague":
			if target not in [0, 1]: return _fail("Select a hero's graveyard.")
		"dispel", "orc_rite":
			var chosen := _enchantment_by_id(target, grave_index)
			var problem := _dispel_ability_error(side, definition.key, target, chosen)
			if not problem.is_empty(): return _fail(problem)
			if definition.key == "dispel": price = enchantment_price(chosen)
		"necromancy":
			if not grave_ability_targets(id, definition.key, target).has(grave_index): return _fail("Choose a cheap enough creature in a graveyard.")
			# Refused when the necromancer's army is already full.
			if army(side).size() >= 10: return _fail("A hero can control at most ten creatures.")
		"siphon":
			if second_battle() and int(heroes[1 - side].mana) <= 0: return _fail("The opponent has no ether to draw.")
		"tap_race":
			price = _tap_race_price(1 - side, target)
			if available_mana(side) < price: return _fail("This costs %d ether." % price)
	if definition.get("ready", true):
		c.resting = true
		_unassign(id)
	# The pteros pays the enchantment's cost once it is gone (below), so ether
	# thorns it removes do not prick that payment.
	if definition.key not in ["dispel", "hellfire_health"]: _spend_ether(side, price)
	_emit({"kind": "ability", "source": id, "side": side, "ability": definition.key, "name": definition.name, "target": target})
	match definition.key:
		"sting": _damage(target, int(definition.get("amount", 1)))
		"draw": _draw(side)
		"siphon":
			var moved := mini(int(definition.amount), maxi(0, int(heroes[1 - side].mana)))
			_change_ether(1 - side, -moved)
			_change_ether(side, moved)
		"slay", "gaze", "hunt": _destroy(target)
		"wall_break": _destroy(target, true)
		"necromancy":
			var raised: String = heroes[target].grave[grave_index]
			heroes[target].grave.remove_at(grave_index)
			_revive(side, raised)
		"tap_race":
			var kind := race(target)
			for enemy: Dictionary in army(1 - side):
				if not enemy.resting and race(enemy.id) == kind and (not second_battle() or not in_plane(enemy.id)):
					enemy.resting = true
					_unassign(enemy.id)
		"distortion":
			# The wall dies, every attacker withdraws and a dispellable fog covers its side.
			# The wall leaves play without reaching the graveyard (its leave hooks still run).
			_remove_creature(id, "death")
			attacks.clear()
			blocks.clear()
			# The second game's fog is its own support card, Distortion; the first
			# game has none, and its fog costs what the second game's does to remove
			# under the second game's rules.
			_mark(side, "EWLD" if profile.id == "el2" else "WLDT", 0, 0, {"price": 10 if second_battle() else 0})
		"breath":
			for victim: Dictionary in army(1 - side):
				if creatures.has(victim.id) and has_flag(victim.id, "Fly") == (definition.scope == "flying"): _damage(victim.id, int(definition.amount))
		"bat_drain":
			var bats := 0
			for ally: Dictionary in army(side):
				if race(ally.id) == "Bat": bats += 1
			# The bats heal only by damage that actually reached the hero; the
			# second game heals by the amount dealt, at most the remaining health.
			var before := int(heroes[1 - side].health)
			var dealt := _damage(1 - side, bats)
			# Both originals start DrainLife only when the damage lands.
			if dealt > 0: _emit({"kind": "bat_drain_cue", "source": id, "side": side})
			var gained := mini(dealt, before)
			if gained > 0:
				heroes[side].health += gained
				_emit({"kind": "heal", "target": side, "amount": gained, "source": id})
		"rally":
			for ally: Dictionary in army(side):
				if ally.card != "KBEL" and ally.resting and race(ally.id) == "Kobold" and not in_plane(int(ally.id)): ally.resting = false
		"tap_target":
			if not creatures[target].resting:
				creatures[target].resting = true
		"tap_walls":
			for wall: int in _resting_walls(1 - side):
				creatures[wall].resting = true
				_unassign(wall)
		"brood": _summon(side, definition.summon)
		"ether": _change_ether(side, 1)
		"shoot": _damage(target, int(definition.get("amount", 1)))
		"plague":
			# The oldest graveyard entries go first; unused ether is not refunded.
			for removal in mini(amount, heroes[target].grave.size()):
				var removed: String = heroes[target].grave.pop_front()
				_emit({"kind": "grave_removed", "side": target, "card": removed})
		"recall_rat":
			var rat: String = heroes[side].grave[grave_index]
			heroes[side].grave.remove_at(grave_index)
			_give_card(side, rat)
			_emit({"kind": "return_card", "side": side, "card": rat})
		"dispel":
			_dispel(target, grave_index)
			_spend_ether(side, price)
		"orc_rite":
			# Once a turn, however often the shaman is readied again (1.03:
			# the rite's own used flag, cleared at its owner's turn start).
			if not c.has("ability_used"): c.ability_used = {}
			c.ability_used.orc_rite = true
			# The sacrificed channel is the rite's price, so Stasis does not spare it.
			heroes[side].channels = int(heroes[side].channels) - 1
			_emit({"kind": "channels", "side": side, "amount": -1})
			_dispel(target, grave_index)
		"spirit_flight":
			# Every warrior spirit flies, later arrivals included, until the end of the
			# opponent's next turn; the effect outlives the wizard.
			if not heroes[side].has("temporary"): heroes[side].temporary = []
			# `source`: the wizard, which holds the original's effect object even after it dies.
			heroes[side].temporary.append({"id": next_enchantment, "kind": "spirit_flight", "card": "WRSP", "flags": ["Fly"], "keeper": side, "source": id})
			next_enchantment += 1
			for spirit: Dictionary in creatures.values(): _refresh_stats(spirit)
		"phantasm", "lava_power", "hellfire_health":
			if not c.has("temporary"): c.temporary = []
			var boost := {"id": next_enchantment, "kind": definition.key}
			if definition.key == "hellfire_health": boost.toughness = amount
			else: boost.power = 2 if definition.key == "phantasm" else amount
			c.temporary.append(boost)
			next_enchantment += 1
			_refresh_stats(c)
			if definition.key == "hellfire_health": _spend_ether(side, price)
		"rouse":
			if not c.has("ability_used"): c.ability_used = {}
			c.ability_used.rouse = true
			for spirit: Dictionary in creatures.values():
				if spirit.card == "WRSP" and spirit.resting and not in_plane(int(spirit.id)): spirit.resting = false
		"sacrifice":
			_kill(target)
			if creatures.has(id): c.resting = false
		"gnaw":
			var removed: String = heroes[target].grave[grave_index]
			heroes[target].grave.remove_at(grave_index)
			_emit({"kind": "grave_removed", "side": target, "card": removed})
		"recall_lamia":
			var card: String = heroes[side].grave[grave_index]
			heroes[side].grave.remove_at(grave_index)
			_give_card(side, card)
			_emit({"kind": "return_card", "side": side, "card": card})
		"recall_spirit":
			heroes[side].grave.remove_at(grave_index)
			if army(side).size() < 10: _summon(side, "WRSP")
	_finish_action()
	return true

func _enchant(card: String, side: int, target: int, rule: Dictionary) -> void:
	var e := {"id": next_enchantment, "card": card, "owner": side, "born": turn_serial,
		"power": int(rule.get("power", 0)), "toughness": int(rule.get("toughness", 0))}
	if rule.has("price"): e.price = int(rule.price)
	if rule.get("fixed", false): e.fixed = true
	if rule.get("lethal", false): e.lethal = true
	# How much stronger than printed a gas, a toxin or what is used each turn was cast (ELBattleBoons).
	if int(rule.get("might", 0)) > 0: e.might = int(rule.might)
	if card == "WRBN":
		var exempt: Array[int] = []
		for c: Dictionary in creatures.values():
			if c.flags.has("NoAffect"): exempt.append(int(c.id))
		e.exempt = exempt
	if card == "ALNS" and target >= 2:
		# Mark of Pale: +N/+N for the Pale creatures the caster's opponent controls, counted once.
		var count := 0
		for c: Dictionary in army(1 - side):
			if pale(c.id): count += 1
		e.power = count
		e.toughness = count
	if card == "ALST" and target >= 2:
		# Alpha strike heals the creature and adds its printed power.
		creatures[target].damage = 0
		e.power = int(profile.table("CombatCreatures")[creatures[target].card].Power)
	if card == "ENFL" and target >= 2 and not second_rules(card):
		# First-game enfeeblement is no enchantment: a stat modifier and the creature's own break ability,
		# so nothing can dispel it.
		creatures[target].enfeebled = int(creatures[target].get("enfeebled", 0)) + 1
		creatures[target].resting = true
		attacks.erase(target)
		_emit({"kind": "enchant", "target": target, "card": card, "power": 0, "toughness": 0})
		return
	next_enchantment += 1
	# A water link lies on its creature, as its card says, and pays its caster
	# (the enchantment's owner). The originals keep it in the caster's hero's
	# list instead, so a disenchanting strike on that hero broke it and a
	# selective purification of it stripped that hero; that shortcut is not
	# copied. Older positions may still hold one with the hero (see water_links).
	entity(target).enchantments.append(e)
	# A new army enchantment also covers creatures that changed sides into this army.
	if target < 2 and ELCatalog.ARMY_AURAS.has(card):
		for c: Dictionary in creatures.values():
			if c.has("auras") and int(c.owner) == target: c.auras.append(int(e.id))
	if target >= 2:
		_refresh_stats(creatures[target])
		if card in ["ENFL", "IMMB", "WNPZ"]:
			# Taps at once. A declared blocker keeps blocking; a declared attacker is withdrawn.
			creatures[target].resting = true
			attacks.erase(target)
		elif card == "SPWR": creatures[target].resting = false
		elif card in ELCatalog.CONTROL:
			# Control passes to the caster, the newest control enchantment overruling older ones.
			creatures[target].origin = origin(target)
			_settle_control(target)
	elif _changes_armies(card):
		for c: Dictionary in creatures.values(): _refresh_stats(c)
	if target < 2 and card in ["FOGG", "ASST", "PCDU", "EWLD"]:
		# Fog, ash and a cast paralysis withdraw every declared attacker; none can be declared while they last.
		attacks.clear()
		blocks.clear()
	if target < 2 and card == "BLKD":
		# Blockade withdraws the caster's declared attackers.
		for id: int in attacks.duplicate():
			if creatures.has(id) and creatures[id].owner == side: _unassign(id)
	if card == "ERBN":
		for c: Dictionary in creatures.values(): _refresh_stats(c)
	_emit({"kind": "enchant", "target": target, "card": card, "power": e.power, "toughness": e.toughness})
	if card == "FURY":
		for creature: Dictionary in army(1 - side):
			if not creature.flags.has("NoAffect"):
				_emit({"kind": "aura_cue", "card": card, "source": -1, "target": creature.id})
	# EL1 Fog@ and EL2 Fog@ register CantAttack against
	# each creature in the original combat list, after opening BlueFog.
	# These cues are transient and do not affect the enchantment/save rules.
	if profile.id in ["el1", "el2"] and card == "FOGG":
		for creature: Dictionary in creatures.values():
			_emit({"kind": "fog_creature_cue", "target": int(creature.id)})
	# The forests' per-creature hook (EL1 Ancient Forest@, EL2
	# @) shows the forest only on each opposing creature it stops.
	if target < 2 and forest_limit(card) >= 0:
		for creature: Dictionary in creatures.values():
			if creature.owner != target and creature.power <= forest_limit(card):
				_emit({"kind": "forest_creature_cue", "target": int(creature.id)})
	if target >= 2 and creatures.has(target) and creatures[target].damage >= creatures[target].toughness: _lethal(target)
	elif target < 2 and _changes_armies(card):
		# Immolation's toughness cut kills creatures it brings to zero.
		for c: Dictionary in creatures.values():
			if creatures.has(c.id) and c.damage >= c.toughness: _lethal(c.id)

func _refresh_stats(c: Dictionary) -> void:
	var stats := creature_stats(c)
	c.power = stats.x
	c.toughness = stats.y
	var granted: Array[String] = []
	for e: Dictionary in c.enchantments:
		if not _enchantment_active(int(c.id), e.card): continue
		for flag: String in ELCatalog.GRANTED_FLAGS.get(e.card, []): granted.append(flag)
		# First-game redirection also forbids regeneration.
		if e.card == "REDR" and not second_rules("REDR"): granted.append("NoRegen")
	# Earth bonds keep every creature of the holder's race from recovering.
	if not c.flags.has("NoAffect"):
		for holder: Dictionary in creatures.values():
			if _enchantment_count(holder.id, "ERBN") > 0 and race(holder.id) == race(c.id):
				granted.append("NoUntap")
				break
	for aura: Dictionary in _creature_auras(c):
		for flag: String in aura.get("flags", []): granted.append(flag)
	for effect: Dictionary in c.get("temporary", []):
		for flag: String in effect.get("flags", []): granted.append(flag)
	for e: Dictionary in army_auras(c):
		for flag: String in ELCatalog.ARMY_AURAS[e.card].get("flags", []): granted.append(flag)
	for hero: Dictionary in heroes:
		for e: Dictionary in hero.enchantments:
			var aura: Dictionary = ELCatalog.HERO_AURAS.get(e.card, {})
			# Unaffected creatures ignore them.
			if aura.is_empty() or (aura.scope == "enemy" and c.owner == int(e.owner)) or c.flags.has("NoAffect"): continue
			for flag: String in aura.flags: granted.append(flag)
	for hero: Dictionary in heroes:
		for effect: Dictionary in hero.get("temporary", []):
			if effect.get("kind") == "mother_frenzy" and not effect.members.has(int(c.id)): continue
			if effect.get("card", c.card) == c.card:
				for flag: String in effect.get("flags", []): granted.append(flag)
	if granted.is_empty(): c.erase("granted")
	else: c.granted = granted

## Passive race auras from first-game creatures in play that cover `c`.
func _creature_auras(c: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var kind := str(profile.table("CombatCreatures").get(c.card, {}).get("Race", ""))
	for source: Dictionary in creatures.values():
		var aura: Dictionary = ELCatalog.creature_aura(profile, source.card)
		if not aura.is_empty() and _aura_covers(aura, source, c, kind): result.append(aura)
	return result

func _aura_covers(aura: Dictionary, source: Dictionary, c: Dictionary, kind: String) -> bool:
	if aura.get("race", kind) != kind or aura.get("card", c.card) != c.card: return false
	return not (aura.get("own", false) and source.owner != c.owner)

## Both originals show an aura's effect on each creature it newly covers: on every covered creature
## when the source arrives, and on a later arrival.
func _aura_arrival_cues(arrival: Dictionary) -> void:
	if not creatures.has(arrival.id): return
	var races: Dictionary = profile.table("CombatCreatures")
	for source: Dictionary in creatures.values():
		var aura: Dictionary = ELCatalog.creature_aura(profile, source.card)
		if aura.is_empty(): continue
		var covered: Array = creatures.values() if source.id == arrival.id else [arrival]
		for c: Dictionary in covered:
			if _aura_covers(aura, source, c, str(races.get(c.card, {}).get("Race", ""))):
				_emit({"kind": "aura_cue", "card": source.card, "source": source.id, "target": c.id, "arrival": arrival.id})
	# Drowsy, Depressing and Frenzy Gas are auras over every creature: their per-creature callback also
	# runs for a later arrival, once per copy, with the same Target cues as the cast. Exemptions follow
	# the gases' stat rule.
	for card: String in ["DRGS", "DPGS", "FRGS"]:
		if arrival.flags.has("NoAffect") or arrival.get("plane", false): continue
		for copy in global_enchantment_count(card):
			_emit({"kind": "aura_cue", "card": card, "source": -1, "target": arrival.id, "arrival": arrival.id})
	if not arrival.flags.has("NoAffect"):
		for hero: Dictionary in heroes:
			for enchantment: Dictionary in hero.enchantments:
				if enchantment.card == "FURY" and int(enchantment.owner) != int(arrival.owner):
					_emit({"kind": "aura_cue", "card": "FURY", "source": -1, "target": arrival.id, "arrival": arrival.id})
	# The army enchantments (Strength of the Woods, Jyhad, Haste, Dominant
	# Rod...) run the same per-creature callback for a later arrival as for
	# each creature at the cast: it only passes creatures under the
	# enchantment's hero and plays its stat cues at the newcomer, once per copy.
	for enchantment: Dictionary in heroes[int(arrival.owner)].enchantments:
		if ELCatalog.ARMY_AURAS.has(enchantment.card):
			_emit({"kind": "aura_cue", "card": enchantment.card, "source": -1, "target": arrival.id, "arrival": arrival.id})
	# Fatal Disease's callback plays GreenFatalDesease at each creature it
	# stops: in the first game the opponent's creatures, in the second every
	# creature (the same reach as its rule, recovery_blocked).
	for hero: Dictionary in heroes:
		for enchantment: Dictionary in hero.enchantments:
			if enchantment.card == "FTDS" and (second_rules("FTDS") or int(enchantment.owner) != int(arrival.owner)):
				_emit({"kind": "aura_cue", "card": "FTDS", "source": -1, "target": arrival.id, "arrival": arrival.id})
		for effect: Dictionary in hero.get("temporary", []):
			if effect.get("kind") == "mother_frenzy" and int(effect.owner) == int(arrival.owner) and race(arrival.id) == "Bee":
				_emit({"kind": "aura_cue", "card": "MOBE:death", "source": -1, "target": arrival.id, "arrival": arrival.id})

## Recompute every creature after an aura source arrives or leaves; retained
## damage that becomes lethal kills without regeneration.
func _refresh_armies() -> void:
	for c: Dictionary in creatures.values(): _refresh_stats(c)
	_settle_lifecycle_health()

func _settle_lifecycle_health() -> void:
	if _removal_batch > 0 or _leave_depth > 0: return
	for c: Dictionary in army(0) + army(1):
		if creatures.has(c.id) and c.damage >= c.toughness: _lethal(c.id)

func creature_stats(c: Dictionary, additional_gas := 0) -> Vector2i:
	var base: Dictionary = profile.table("CombatCreatures")[c.card]
	# Spell-jammers created by traps carry their own base X/X.
	var printed := Vector2i(int(c.base[0]), int(c.base[1])) if c.has("base") else Vector2i(int(base.Power), int(base.Toughness))
	var power := printed.x
	var toughness := printed.y
	# The gases weaken every creature except unaffected ones and those in the Colourless Plane.
	if not c.flags.has("NoAffect") and not c.get("plane", false):
		power -= _enchantment_count(0, "DRGS") + _enchantment_count(1, "DRGS") + additional_gas
		power -= 2 * global_enchantment_count("DPGS")
		toughness -= 2 * global_enchantment_count("FRGS")
		if setup.has("boons"):
			power -= _gas_might("DRGS") + _gas_might("DPGS")
			toughness -= _gas_might("FRGS")
	var lethal := 0
	var delusions := 0
	var alpha_strike := false
	for e: Dictionary in c.enchantments:
		if not _enchantment_active(int(c.id), e.card): continue
		# Unaffected creatures keep lake snake venom's mark without its -1/-1.
		if e.card == "LASN" and c.flags.has("NoAffect"): continue
		power += int(e.power)
		# Lake snake venom lowers health past the usual minimum of one.
		if e.get("lethal", false): lethal -= int(e.toughness)
		else: toughness += int(e.toughness)
		if e.card == "DELS": delusions += 1
		if e.card == "ALST": alpha_strike = true
	for effect: Dictionary in c.get("temporary", []):
		power += int(effect.get("power", 0))
		toughness += int(effect.get("toughness", 0))
	# Army modifiers also cover creatures that arrive later.
	for e: Dictionary in army_auras(c):
		var aura: Dictionary = ELCatalog.ARMY_AURAS[e.card]
		power += int(aura.get("power", 0))
		toughness += int(aura.get("toughness", 0))
		lethal += int(aura.get("lethal", 0))
	for aura: Dictionary in _creature_auras(c):
		power += int(aura.get("power", 0))
		toughness += int(aura.get("toughness", 0))
	# Amulet of war: +1/+1 per other creature of the same race on either side;
	# unaffected creatures in play at the cast are exempt.
	for hero: Dictionary in heroes:
		for e: Dictionary in hero.enchantments:
			if e.card != "WRBN" or e.get("exempt", []).has(int(c.id)): continue
			var kin := _kin(c)
			power += kin
			toughness += kin
	# Overload decay stays with the creature even after the enchantment goes.
	var decay := int(c.get("decay", 0))
	power -= 2 * decay
	lethal += 2 * decay
	# So does what a twisted enhancement wore off, a point a turn.
	var twisted := int(c.get("twisted", 0))
	power -= twisted
	lethal += twisted
	if plain_view: return Vector2i(maxi(0, power), maxi(0, maxi(1, toughness) - lethal))
	# Delusion swaps power and toughness last (an even number cancels); a
	# swapped toughness has no minimum of one, so a 0-power creature dies.
	# Ordinary creature stats clamp after all modifiers, not after each one.
	var result := Vector2i(maxi(0, power), maxi(0, (maxi(1, toughness) if delusions % 2 == 0 else maxi(0, toughness)) - lethal))
	# Alpha strike caps toughness at one after every other modifier.
	if alpha_strike: result.y = mini(result.y, 1)
	if delusions % 2 == 1: result = Vector2i(result.y, result.x)
	return result

func _kin(c: Dictionary) -> int:
	var count := 0
	# Accepted spells can still read this object after it leaves the army.
	var own := str(profile.table("CombatCreatures").get(c.card, {}).get("Race", ""))
	for other: Dictionary in creatures.values():
		if other.id != c.id and race(int(other.id)) == own and not in_plane(int(other.id)): count += 1
	return count

## Presentation-only snapshots for both originals' WarBanner entry/exit hooks.
## The modifiers already live in creature_stats; comparing them lets the view
## show an effect only on a figure whose bonus actually changed.
func _war_banner_bonuses() -> Dictionary:
	var result := {}
	if profile.id not in ["el1", "el2"] or global_enchantment_count("WRBN") == 0: return result
	for c: Dictionary in creatures.values():
		var bonus := 0
		for hero: Dictionary in heroes:
			for e: Dictionary in hero.enchantments:
				if e.card == "WRBN" and not e.get("exempt", []).has(int(c.id)):
					bonus += _kin(c)
		if bonus != 0: result[int(c.id)] = bonus
	return result

func _war_banner_reactions(before: Dictionary, arrival := -1) -> void:
	if profile.id not in ["el1", "el2"]: return
	var after := _war_banner_bonuses()
	for id: int in creatures:
		var change := int(after.get(id, 0)) - int(before.get(id, 0))
		if change != 0:
			var cue := {"kind": "war_banner_shift", "target": id, "amount": change}
			if arrival >= 0: cue.arrival = arrival
			_emit(cue)

func _changes_armies(card: String) -> bool:
	return card in ["DRGS", "DPGS", "FRGS", "WRBN"] or ELCatalog.ARMY_AURAS.has(card) or ELCatalog.HERO_AURAS.has(card)

func _enchantment_by_id(holder: int, enchantment_id: int) -> Dictionary:
	for e: Dictionary in entity(holder).get("enchantments", []):
		if int(e.id) == enchantment_id: return e
	return {}

## A creature-made enchantment: not dispellable, priced -1 like the original.
func _mark(target: int, card: String, power: int, toughness: int, extra: Dictionary = {}) -> void:
	var e := {"id": next_enchantment, "card": card, "owner": int(entity(target).get("owner", target)), "born": turn_serial, "power": power, "toughness": toughness}
	e.merge(extra, true)
	next_enchantment += 1
	entity(target).enchantments.append(e)
	if target >= 2: _refresh_stats(creatures[target])
	_emit({"kind": "enchant", "target": target, "card": card, "power": power, "toughness": toughness})

func _enchantment_count(id: int, card: String) -> int:
	if not _enchantment_active(id, card): return 0
	var count := 0
	for e: Dictionary in entity(id).get("enchantments", []):
		if e.card == card: count += 1
	return count

func barrier_reduction(target: int) -> int:
	return 3 * _enchantment_count(target, "ENBR")

## A dispel by a spell, ability or artifact. First-game specialisations of the
## enchantment's caster: sentinel keeps it (the dispel still counts as done),
## eternal enchantment returns the card to the caster's hand.
func _dispel(holder: int, enchantment_id: int) -> void:
	var e := _enchantment_by_id(holder, enchantment_id)
	if e.is_empty(): return
	var caster := int(e.owner)
	if profile.id == "el1" and caster in [0, 1] and ELSpecs.roll(self, caster, "MSEN") > 0: return
	_eternal_return(e)
	_remove_enchantment(holder, enchantment_id)

func _eternal_return(e: Dictionary) -> void:
	var caster := int(e.owner)
	if profile.id == "el1" and caster in [0, 1] and not e.get("fixed", false) and not ELCatalog.rule(profile, e.card).is_empty() and ELSpecs.roll(self, caster, "ETEN") > 0:
		_give_card(caster, e.card)
		_emit({"kind": "return_card", "side": caster, "card": e.card})
		# Original successful ETEN dispel registers one hero-bound
		# Target/Draw only after actually returning the enchantment card.
		_emit({"kind": "eten_return_draw_cue", "side": caster})

## Cleanse and Decontamination remove one creation-ordered snapshot. A
## creature can pass through an intermediate lethal stat pair while its
## other modifiers are still waiting to be removed.
func _dispel_all() -> void:
	var pending := _lifecycle_entries()
	_removal_batch += 1
	for entry: Dictionary in pending:
		if entry.get("temporary", false): continue
		var holder := int(entry.target)
		var e := _enchantment_by_id(holder, int(entry.effect.id))
		if not e.is_empty() and dispellable(holder, e, true): _dispel(holder, int(e.id))
	_removal_batch -= 1
	_settle_lifecycle_health()

## `dispelled`: by a spell, ability, artifact or strike, not run out or used up.
func _remove_enchantment(target: int, enchantment_id: int, dispelled := true) -> void:
	var victim := entity(target)
	for e: Dictionary in victim.get("enchantments", []).duplicate():
		if int(e.id) != enchantment_id: continue
		victim.enchantments.erase(e)
		if target >= 2 and e.card in ELCatalog.CONTROL:
			# Control falls to the newest control enchantment left, or the original owner; removing
			# an older one changes nothing.
			_settle_control(target)
		if e.card == "ERBN":
			for c: Dictionary in creatures.values(): _refresh_stats(c)
		elif target >= 2:
			_refresh_stats(victim)
		elif _changes_armies(e.card):
			for c: Dictionary in creatures.values(): _refresh_stats(c)
		_emit({"kind": "disenchant", "target": target, "card": e.card, "dispelled": dispelled})
		if scripts != null: scripts.dispatch("CHook_OnVisualRemoveEnchantment", [e.card, float(target)])
		# Alpha strike always costs the creature; a removed quick fix destroys it
		# without regeneration (and without returning the card to hand).
		if target >= 2 and e.card == "ALST":
			# AlphaStrikeEnchantment removal (EL1, EL2)
			# queues BlackDeath on its holder with the unavoidable death (EL2
			# once the holder is marked dead; the remake's kill always succeeds).
			if profile.id in ["el1", "el2"]: _emit({"kind": "alpha_strike_death", "target": target})
			_kill(target)
		elif target >= 2 and e.card == "QKFX":
			# Quick fix kills what it raised outright, so an unaffected creature (the mechozauruses)
			# dies too (#330).
			_kill(target)
			return
		elif _removal_batch == 0:
			if target >= 2 and victim.damage >= victim.toughness: _lethal(target)
			elif target < 2: _settle_lifecycle_health()
		return

func end_phase() -> bool:
	if searching: return _end_phase_now()
	return _accept({"kind": "end_phase"}, _end_phase_gated)

func _end_phase_gated() -> bool:
	if gate == null: return _end_phase_now()
	var action := {"kind": "end_phase", "side": active_side()}
	if not gate.gate_check(self, action): return _refused()
	var ok := _end_phase_now()
	gate.gate_done(self, action, ok)
	return ok

func _end_phase_now() -> bool:
	error = ""
	if phase == Phase.FINISHED: return false
	if phase == Phase.ATTACK:
		_sync_attacks()
		for c: Dictionary in creatures.values(): c.regenerated = false
		phase = Phase.DEFENCE
		_emit({"kind": "phase", "side": active_side(), "phase": "defence", "round": round_number})
		if attacks.is_empty(): return _end_phase_now()
	else:
		var combat := not searching and not attacks.is_empty()
		if combat: combat_started.emit()
		_finish_defence()
		if combat: combat_finished.emit()
	changed.emit()
	return true

func _finish_defence() -> void:
	_resolve_attacks()
	_discard_cause = -1
	_drain_scripts()
	if phase == Phase.FINISHED: return
	turn_cleanup.emit()
	_trim_hand(attacker)
	for c: Dictionary in creatures.values():
		# Second-game bloodlessness keeps the creature's damage.
		if not recovery_blocked(c.owner) and not (second_rules("RIOT") and _enchantment_count(c.id, "RIOT") > 0): c.damage = 0
	_first_turn_end()
	_return_buried_creatures(attacker)
	for c: Dictionary in army(attacker): c.sick = false
	_turn_enchantments(false)
	_check_winner()
	if phase == Phase.FINISHED: return
	attacker = 1 - attacker
	if attacker == first_side(): round_number += 1
	phase = Phase.ATTACK
	attacks.clear()
	blocks.clear()
	# Only the battle's very first turn skips the draw.
	_begin_attack(true)

## Velos that took no combat damage since their owner's last turn end destroy
## themselves; mechozaurus parasites drain their controller.
func _first_turn_end() -> void:
	for c: Dictionary in army(attacker):
		if creatures.has(c.id) and c.card in ELCatalog.FATALISTS and not c.sick and not c.get("hit", false): _fatalism(c.id)
	for c: Dictionary in army(attacker):
		c.erase("hit")
	# No winner check here: these are part of the original turn-end callback
	# list, and victory is decided after the whole sequence (a hero drained
	# here and the other hero killed by an enchantment is a draw).

## Enchantments with an end-of-turn effect (for the unused end-of-turn script hooks).
## Heroes whose death the battle scripts were told of (_tell_hero_deaths);
## a hero back above 0 health can die again.
var _deaths_told: Array[bool] = [false, false]
const END_OF_TURN_CARDS := ["MNBN", "WETX", "STTX", "WTX2", "OCRP", "ENVM", "SFGS", "TRSN", "SWSN", "ESWS", "ETRS", "IRRT", "MDNS", "RDIS", "OVRL", "TWEN"]

## Creature listeners use the same serial as enchantments. Older saves did
## not record their interleaving; retain a stable creature-first fallback.
func _lifecycle_entries(include_creatures := false, leaving: Dictionary = {}) -> Array[Dictionary]:
	var pending: Array[Dictionary] = []
	var targets: Array = [0, 1] + creatures.keys()
	if not leaving.is_empty(): targets.append(int(leaving.id))
	for target: int in targets:
		var holder: Dictionary = leaving if not leaving.is_empty() and target == int(leaving.id) else entity(target)
		if include_creatures and target >= 2:
			pending.append({"target": target, "creature": true, "order": int(holder.get("listener_order", -1000000000 + target))})
		for e: Dictionary in holder.enchantments:
			pending.append({"target": target, "effect": e, "order": int(e.id)})
		for e: Dictionary in holder.get("temporary", []):
			pending.append({"target": target, "effect": e, "temporary": true, "order": int(e.id)})
	pending.sort_custom(func(a: Dictionary, b: Dictionary): return a.order < b.order)
	return pending

func _turn_enchantments(at_start: bool) -> void:
	var previous_dispatch := _turn_end_dispatch
	_turn_end_dispatch = not at_start
	# New listeners have later serials. Append them when a callback registers
	# one; an effect removed before its turn is rejected below.
	var pending := _lifecycle_entries(not at_start)
	var queued := {}
	for entry: Dictionary in pending: queued[entry.order] = true
	var pending_index := 0
	var recorded_serial := next_enchantment
	# Each end-of-turn enchantment runs inside its own start and finish hooks
	# (both originals: start, its callback, finish, one enchantment at a
	# time). The window of the previous one closes before the next begins.
	var hook_open := false
	while true:
		if hook_open:
			_finish_end_of_turn_hook()
			hook_open = false
		if recorded_serial != next_enchantment:
			for candidate: Dictionary in _lifecycle_entries(not at_start):
				if not queued.has(candidate.order):
					pending.append(candidate)
					queued[candidate.order] = true
			recorded_serial = next_enchantment
		if pending_index >= pending.size(): break
		var entry: Dictionary = pending[pending_index]
		pending_index += 1
		var target: int = entry.target
		var victim := entity(target)
		if victim.is_empty(): continue
		if entry.get("creature", false):
			if int(victim.owner) == attacker and ELCatalog.PARASITES.has(victim.card):
				var drain := int(ELCatalog.PARASITES[victim.card])
				drain -= ELSpecs.roll(self, attacker, "BMZP", drain)
				if drain > 0: _trigger_damage(victim.card, attacker, drain, target)
			continue
		var e: Dictionary = entry.effect
		if entry.get("temporary", false):
			# A bless from an older save keeps an until_turn_of it no longer uses.
			var ends: bool = attacker == int(e.until_turn_of) if e.has("until_turn_of") and e.get("kind") != "bless" else (attacker != int(e.keeper) if e.has("keeper") else victim.owner != attacker)
			if not at_start and ends and int(e.get("skip_end", -1)) != turn_serial and victim.temporary.has(e):
				victim.temporary.erase(e)
				if victim.temporary.is_empty(): victim.erase("temporary")
				if target >= 2: _refresh_stats(victim)
				else:
					for c: Dictionary in creatures.values(): _refresh_stats(c)
				# Both Wand of Bless detach callbacks show negative modifiers
				# at the affected creature (EL1 -;
				# EL2). This is presentation only.
				if profile.id in ["el1", "el2"] and e.get("kind") == "bless":
					_emit({"kind": "bless_expire", "target": target})
			continue
		if not victim.enchantments.has(e): continue
		# Temporary enchantments can still reach their normal expiry here.
		if e.card not in ["BLSS", "WNBL", "CMBN", "ALST", STORM_MARK, "FREL"] and not _enchantment_active(target, e.card): continue
		if at_start:
			var price := 0
			match e.card:
				"STSI":
					if e.owner != attacker: continue
					price = stasis_upkeep(e)
					if heroes[attacker].mana < price:
						# Both games dispel it from its hero when the ether runs out (#486).
						_emit({"kind": "trigger_cue", "card": "STSI", "target": target})
						_remove_enchantment(target, e.id, false)
						continue
				"SPTR": price = mini(army(attacker).size(), int(heroes[attacker].mana))
				_: continue
			_emit({"kind": "upkeep", "side": attacker, "card": e.card, "amount": price})
			_spend_ether(attacker, price)
			# In both originals each Thirsty Creatures copy shows LoseMana at
			# the paying hero whenever that hero has creatures, even when no
			# ether is left to pay.
			if profile.id in ["el1", "el2"] and e.card == "SPTR" and not army(attacker).is_empty():
				_emit({"kind": "sptr_upkeep_cue", "side": attacker, "amount": price})
		else:
			# The artifact tracker's gas and venom recipes use these two hooks;
			# the holder ID stands in for the unidentified second argument.
			if scripts != null and e.card in END_OF_TURN_CARDS:
				scripts.dispatch("CHook_OnVisualStartEnchantmentEndOfTurn", [e.card, float(target)])
				hook_open = true
			match e.card:
				"MNBN":
					# Burn resistance spares ether here too.
					var burn := int(heroes[attacker].mana)
					if burn > 0: burn -= ELSpecs.roll(self, attacker, "RMBD", burn)
					if burn > 0: _trigger_damage(e.card, attacker, burn)
				"WETX", "STTX", "WTX2":
					if target != attacker: _trigger_damage(e.card, target, (3 if e.card == "STTX" else 1) + int(e.get("might", 0)))
				"OCRP":
					# Cripple: after each turn not owned by its caster, the opponent of
					# the holder's controller draws one card.
					if target >= 2 and int(e.owner) != attacker:
						# EL2 OuterCripple binds Draw at the drawing hero.
						_emit({"kind": "trigger_cue", "card": "OCRP", "target": 1 - int(victim.owner)})
						_draw(1 - int(victim.owner))
				"ENVM":
					if target == attacker: _trigger_damage(e.card, target, 2 + int(e.get("might", 0)))
				"SFGS":
					if e.owner != attacker: continue
					var strength := 2 + int(e.get("might", 0))
					for side in 2:
						# Gas mastery: each creature and the hero of that side may be spared.
						for c: Dictionary in army(side):
							if ELSpecs.roll(self, side, "BSGP") == 0: _trigger_damage(e.card, c.id, strength)
						if ELSpecs.roll(self, side, "BSGP") == 0: _trigger_damage(e.card, side, strength)
				"MNVR":
					# Update 1.03: a second-game vortex ends with its caster's next turn.
					if second_rules("MNVR") and target == attacker and int(e.owner) == attacker and turn_serial - int(e.born) >= 2:
						_remove_enchantment(target, e.id, false)
				"RDDF", "FOGG", "FDBK", "FURY", "ASST", "ASLT", "WLDT", "EWLD", "ETCH", "PLSL", "ORPL", "LNRD", "PCDU":
					# These end with a turn that their caster did not own.
					if e.owner != attacker: _remove_enchantment(target, e.id, false)
				"BLSS", "CMBN", "ALST", STORM_MARK:
					# Creature bonuses end with a turn not owned by the holder's original owner;
					# blessing mastery may keep a blessing for another turn.
					if target >= 2 and origin(target) != attacker:
						if e.card == "BLSS" and ELSpecs.roll(self, origin(target), "GBLP") > 0: continue
						_remove_enchantment(target, e.id, false)
						# Both original storm mastery bonuses detach with
						# Target/NegAttack/NegDefence/NegRune at the holder
						# (EL1, EL2).
						if profile.id in ["el1", "el2"] and e.card == STORM_MARK:
							_emit({"kind": "lightning_storm_bless_expire", "target": target})
						# Bless and Combine end the same way (EL1
						# EL2).
						elif profile.id in ["el1", "el2"] and e.card in ["BLSS", "CMBN"]:
							_emit({"kind": "bless_expire", "target": target, "card": e.card})
				"WNBL":
					if target >= 2 and int(victim.owner) != attacker:
						# Prolonged Blessing belongs to the Scroll's caster, even
						# when another hero controls its holder or ends the turn.
						if ELSpecs.roll(self, int(e.owner), "GBLP") > 0: continue
						_remove_enchantment(target, int(e.id), false)
						_emit({"kind": "bless_expire", "target": target, "card": e.card})
				"FREL":
					# The fire burn ends with a turn not owned by the burnt creature's controller.
					if target >= 2 and victim.owner != attacker: _remove_enchantment(target, e.id, false)
				"TRSN", "SWSN", "ESWS", "ETRS":
					# Venom strikes the poisoned hero at the end of that hero's own turns.
					if target < 2 and target == attacker: _trigger_damage(e.card, target, 1)
				"IRRT", "MDNS", "RDIS":
					# Original EL2 Irritation, Madness and
					# Insanity share one gate ([[holder+4]] == 0):
					# no damage and no effect while the holder is in the plane.
					if target >= 2 and victim.owner == attacker:
						_trigger_damage(e.card, attacker, 1 if e.card == "IRRT" else 2)
						# Irritation that kills its holder's hero shows the fight shot at that hero.
						if e.card == "IRRT" and int(heroes[attacker].health) <= 0: _camera_cue("IRRT", attacker, "fight")
				"OVRL":
					# Overload decays -2/-2 at each of its controller's turn ends; the
					# decay kills without regeneration.
					if target >= 2 and victim.owner == attacker:
						victim.decay = int(victim.get("decay", 0)) + 1
						_refresh_stats(victim)
						# Both original OverloadEnchantment end-of-turn callbacks
						# (EL1, EL2) queue NegAttack,
						# NegDefence and NegRune on the enchanted creature.
						if profile.id in ["el1", "el2"]:
							_emit({"kind": "overload_decay", "target": target, "card": "OVRL"})
						if victim.damage >= victim.toughness: _kill(target)
				"TWEN":
					if target < 2 or victim.owner != attacker: continue
					# The decay is taken from the creature itself, not from the
					# enchantment's +2/+2: a dispel later removes only the +2/+2 and
					# the points lost so far stay lost (player report #336). It
					# counts below the floor of one, so a creature held at toughness 1
					# only by the floor dies.
					victim.twisted = int(victim.get("twisted", 0)) + 1
					_refresh_stats(victim)
					# Both original TwistedEnhancement end-of-turn callbacks
					# (EL1, EL2) queue NegAttack,
					# NegDefence and NegRune on the enchanted creature.
					if profile.id in ["el1", "el2"]:
						_emit({"kind": "twisted_decay", "target": target, "card": "TWEN"})
					if victim.damage >= victim.toughness: _lethal(target)
	if hook_open: _finish_end_of_turn_hook()
	_turn_end_dispatch = previous_dispatch
	if not at_start:
		# Expiring defence can expose damage retained by Fatal Disease. The original
		# final state check kills these creatures without ordinary regeneration.
		for c: Dictionary in creatures.values():
			if c.damage >= c.toughness: _lethal(c.id)

## Pale warp: at its owner's turn start each copy destroys the Pale creature
## with the least toughness (bright ones dissipate); with none, that copy ends.
func _pale_warp() -> void:
	for e: Dictionary in heroes[attacker].enchantments.duplicate():
		if e.card != "PLWP" or not heroes[attacker].enchantments.has(e): continue
		var chosen := -1
		for c: Dictionary in creatures.values():
			if pale(c.id) and (chosen < 0 or c.toughness < creatures[chosen].toughness or (c.toughness == creatures[chosen].toughness and c.id < chosen)):
				chosen = int(c.id)
		if chosen < 0:
			_remove_enchantment(attacker, int(e.id), false)
			continue
		# EL2: PlaneWarp from the warp's owner (Start) to
		# the victim (Finish), then OutplaneSpellDeath at the victim.
		_emit({"kind": "trigger", "card": "PLWP", "target": chosen, "source": attacker, "amount": 0})
		_damage(chosen, maxi(1, int(creatures[chosen].toughness) - int(creatures[chosen].damage)), false, false, true, true, true)

## Spell-jammer traps: after any sorcery each qualifying trap summons its
## jammer for its owner and leaves play.
## `paid`: the ether paid for the spell, or -1 when it paid no cost.
func _spell_traps(side: int, card: String, extra_ether: int, traps: Array[Dictionary], paid := -1) -> void:
	var printed := int(profile.table("CombatSpells")[card].Cost)
	for entry: Dictionary in traps:
		var owner: int = entry.owner
		var e: Dictionary = entry.effect
		if not heroes[owner].enchantments.has(e) or army(owner).size() >= 10: continue
		if e.card == "OST3" and side == owner: continue
		var jammer: String = "OSJ" + e.card.substr(3)
		_camera_cue(e.card, owner)
		_summon(owner, jammer)
		var id := next_id - 1
		if not creatures.has(id) or creatures[id].card != jammer: continue
		if e.card != "OST1":
			# The Punisher takes the spell's printed cost; the Redeemer all the ether
			# paid for it: its cost with any surcharge (Cleanse's per enchantment,
			# Annihilation's per creature, Flicker's removal price) and its X (#317).
			var x := printed if e.card == "OST2" else (paid if paid >= 0 else maxi(printed, 0) + extra_ether)
			creatures[id].base = [x, x]
			_refresh_stats(creatures[id])
			if creatures[id].toughness <= 0 or x <= 0: _kill(id)
		_remove_enchantment(owner, int(e.id), false)

## An enchantment's own automatic-camera request (presentation only): a spell
## shot cast by `side`'s hero over `figures`, or a fight shot at that hero.
func _camera_cue(card: String, side: int, shot := "sorcery", figures: Array = []) -> void:
	_emit({"kind": "camera_cue", "card": card, "side": side, "shot": shot, "figures": figures})

## `source`: the figure the original draws the effect from (Start), if any.
func _trigger_damage(card: String, target: int, amount: int, source := -1) -> void:
	var event := {"kind": "trigger", "card": card, "target": target, "amount": amount}
	if source >= 0: event["source"] = source
	_emit(event)
	var previous := _log_source_card
	if not searching: _log_source_card = card
	_damage(target, amount)
	_log_source_card = previous

## Original tests the acting player's var 2, not the number
## enchantments on the active hero. These known auras add to their caster's
## counter, even when their effects apply to both sides.
func _el1_has_pos_rune(side: int) -> bool:
	for holder: Dictionary in heroes:
		for e: Dictionary in holder.enchantments:
			if int(e.owner) == side and String(e.card) in (EL2_POS_RUNE_SOURCES if profile.id == "el2" else EL1_POS_RUNE_SOURCES): return true
	return false

func _el1_has_neg_rune(side: int) -> bool:
	for holder: Dictionary in heroes:
		for e: Dictionary in holder.enchantments:
			if int(e.owner) == side and String(e.card) in (EL2_NEG_RUNE_SOURCES if profile.id == "el2" else EL1_NEG_RUNE_SOURCES): return true
	return false

func _begin_attack(draw_card: bool) -> void:
	turn_serial += 1
	var hero: Dictionary = heroes[attacker]
	hero.turns += 1
	var disturbance := ELHeroEffects.disturbance(second_battle(), hero, heroes[1 - attacker], gift_turns(attacker))
	if disturbance > 0:
		_emit({"kind": "disturbance", "side": attacker, "amount": disturbance})
		_hero_damage_kind = 2
		_damage(attacker, disturbance)
		_hero_damage_kind = 0
		_check_winner()
		if phase == Phase.FINISHED:
			changed.emit()
			return
	if not second_battle() and ELHeroEffects.regenerates(hero) and hero.health < hero.maximum:
		hero.health += 1
		_emit({"kind": "heal", "target": attacker, "amount": 1, "skill": "REGN"})
	for e: Dictionary in hero.enchantments: e.used = false
	# EL1 - queues PosRune once at the acting hero when
	# player var 2 is nonzero, before its separate NegRune/Stasis checks.
	if profile.id in ["el1", "el2"] and _el1_has_pos_rune(attacker):
		_emit({"kind": "turn_pos_rune", "side": attacker})
	# EL1 - queues NegRune once at the active hero if
	# caster/player variable 3 is nonzero; this precedes Stasis.
	if profile.id in ["el1", "el2"] and _el1_has_neg_rune(attacker):
		_emit({"kind": "turn_neg_rune", "side": attacker})
	# EL1 checks global state modifier 4 (Stasis) and plays
	# BlueStasis at the active hero once, before graveyard/untap/draw.
	# EL2 checks the same global modifier (site).
	if profile.id in ["el1", "el2"] and global_enchantment_count("STSI") > 0:
		_emit({"kind": "turn_stasis", "side": attacker})
	# EL2 - runs the same per-creature loop.
	if profile.id in ["el1", "el2"]:
		# - visits each active creature's positive and
		# negative counters (creature variables 0 and 1), in that order,
		# and queues a rune at the creature while one is positive. Only the
		# enchantments in the setter census write them (EL1, EL2
		# ); other stat changes, Bless included, leave them alone.
		var pos_sources: Array = EL2_CREATURE_POS_RUNE_SOURCES if profile.id == "el2" else EL1_CREATURE_POS_RUNE_SOURCES
		var neg_sources: Array = EL2_CREATURE_NEG_RUNE_SOURCES if profile.id == "el2" else EL1_CREATURE_NEG_RUNE_SOURCES
		for c: Dictionary in army(attacker):
			if profile.id == "el1" and in_plane(int(c.id)): continue
			var positive := false
			var negative := false
			for e: Dictionary in c.enchantments:
				if not _enchantment_active(int(c.id), e.card): continue
				positive = positive or String(e.card) in pos_sources
				negative = negative or String(e.card) in neg_sources
			if profile.id == "el1" and bool(c.get("witched", false)): negative = true
			# A hero-held water link still marks its creature (creature variable 0).
			positive = positive or not water_links(int(c.id)).is_empty()
			if positive: _emit({"kind": "turn_creature_pos_rune", "target": int(c.id)})
			if negative: _emit({"kind": "turn_creature_neg_rune", "target": int(c.id)})
	if not second_battle():
		# The four original immortal dragons return before ETTI and the draw.
		# The original loop compares concrete card IDs, not the Race text field.
		var index := 0
		while index < hero.grave.size():
			if str(hero.grave[index]) not in EL1_IMMORTAL_DRAGONS:
				index += 1
				continue
			var dragon: String = hero.grave[index]
			hero.grave.remove_at(index)
			_give_card(attacker, dragon)
			_emit({"kind": "return_card", "side": attacker, "card": dragon})
	# Eternal tide: a random graveyard creature card returns to the hand.
	if not hero.grave.is_empty() and ELSpecs.roll(self, attacker, "ETTI") > 0:
		var index := random_index(hero.grave.size())
		var returned: String = hero.grave[index]
		hero.grave.remove_at(index)
		# EL1 -: the ETTI card arrives as a DrawSpell (front).
		_give_card(attacker, returned, -1, true)
		_emit({"kind": "return_card", "side": attacker, "card": returned})
	# Original EL1 -: the selected CRDS event rolls
	# once in ten when the acting army is nonempty. A hit picks one of
	# that side's creatures and deals exactly its remaining toughness as
	# ordinary damage (so NoAffect/Lifeguard/regeneration still apply).
	# Battle opening, not this subsequent-turn hook.
	if profile.id == "el1" and not setup.get("astronomical_events", false) and turn_serial > 1 and str(setup.get("combat_event", "")) == "CRDS":
		var eligible: Array[Dictionary] = army(attacker)
		if not eligible.is_empty() and random_index(10) == 5:
			var victim: int = int(eligible[random_index(eligible.size())].id)
			if creatures.has(victim) and not fair_specs:
				_damage(victim, maxi(0, int(creatures[victim].toughness) - int(creatures[victim].damage)))
	if fair_specs: _pass_over_event()
	else: ELAstronomicalEvents.turn_start(self)
	# Non-Pale creatures sent to the plane return at their original owner's turn.
	for c: Dictionary in creatures.values():
		if in_plane(c.id) and not pale(c.id) and origin(c.id) == attacker: plane_change(c.id, false)
	# Regeneration follows automatic returns, including their Aspect Ward costs.
	if second_battle() and ELHeroEffects.regenerates(hero) and hero.health < hero.maximum:
		hero.health += 1
		_emit({"kind": "heal", "target": attacker, "amount": 1, "skill": "REGN"})
	var thick_air := global_enchantment_count("CNAR") > 0
	var flood := global_enchantment_count("FLOD") > 0
	for c: Dictionary in army(attacker):
		if in_plane(c.id):
			# Pale aspect ignores freezes and smoke, not the creature's own no-untap.
			c.sick = false
			if c.has("ability_used"): c.ability_used.clear()
			if not cannot_rise(c.id): c.resting = false
			continue
		# Condensed air holds flyers and a flood holds the rest: no recovery,
		# sickness or ability reset. Each holds its own kind, so with both in
		# play neither flyers nor walkers recover (both editions).
		# Flood mastery lets a held ground creature recover anyway.
		var flies := has_flag(c.id, "Fly")
		if (thick_air if flies else flood) and not has_flag(c.id, "NoAffect"):
			if flies or ELSpecs.roll(self, attacker, "UFLP") == 0: continue
		c.sick = false
		if c.has("ability_used"): c.ability_used.clear()
		# Smoke keeps tapped creatures tapped, except unaffected ones.
		var smoked := global_enchantment_count("SMOK") > 0 and not has_flag(c.id, "NoAffect")
		# Smoke mastery: a tapped creature may recover anyway.
		if smoked and c.resting and ELSpecs.roll(self, attacker, "RSMP") > 0: smoked = false
		if not cannot_rise(c.id) and not smoked: c.resting = false
	_pale_warp()
	if draw_card: _draw(attacker)
	if ELHeroEffects.extra_draw(hero) and _draw(attacker):
		_emit({"kind": "skill", "side": attacker, "skill": "CONC"})
	# First-game enlightenment: every copy gives both heroes an extra draw.
	var enlightenment := _enchantment_count(0, "ENLH") + _enchantment_count(1, "ENLH")
	for i in enlightenment: _draw(attacker)
	# The original starts one Draw visual for a positive additional-draw count,
	# after those draws and before the separate QIHN specialisation draw.
	if profile.id == "el1" and enlightenment > 0: _combat_effect("ENLH", attacker, attacker)
	if ELSpecs.roll(self, attacker, "QIHN") > 0: _draw(attacker)
	var income: Dictionary = profile.table("CombatManaIncome")
	# The final ether-income row is not applied in either edition.
	var row: Dictionary = income.get(str(hero.turns), {}) if int(hero.turns) < income.size() else {}
	# Authored tactical puzzles disclose a fixed supply of channels. Existing
	# channels still refill and card effects still work; ordinary duels do not
	# carry this option and keep their original income schedule.
	if setup.get("puzzle_fixed_channels", false) == true: row = {}
	var stasis := global_enchantment_count("STSI") > 0
	# Update 1.03 (second game): each ether storm and ether breeze this hero cast
	# on a creature still in play adds a channel or 3 ether here.
	var storms := _caster_enchantments(attacker, "MNST") if second_rules("MNST") else 0
	if not stasis or not second_rules("STSI"): hero.channels += int(row.get("Level%d" % hero.level, 0)) + storms
	# Since 1.03 the second game counts only this hero's own vortex.
	var vortex := _enchantment_count(attacker, "MNVR") if second_rules("MNVR") else global_enchantment_count("MNVR")
	if not stasis: hero.mana = hero.channels * (1 + vortex)
	if not stasis:
		# Update 1.03: the hero moving second gets one more ether on its first
		# turn (not in the combat tutorial); each orc shaman in its army gives one.
		if second_battle() and int(hero.turns) == 1 and attacker != first_side() and not setup.get("combat_tutorial", false): hero.mana += 1
		if second_rules("MNBR"): hero.mana += 3 * _caster_enchantments(attacker, "MNBR")
		if second_rules("ORSH"):
			for c: Dictionary in army(attacker):
				if c.card == "ORSH": hero.mana += 1
	_sync_attacks()
	_turn_enchantments(true)
	_check_winner()
	if phase == Phase.FINISHED:
		changed.emit()
		return
	if scripts != null:
		# The turn-start hook is the last step; its actions resolve before the hero acts.
		scripts.turn_start(attacker, int(hero.turns))
		_check_winner()
		_drain_scripts()
		if phase == Phase.FINISHED:
			changed.emit()
			return
	if searching and not script_turns.is_empty():
		_foreseen_turn()
		if phase == Phase.FINISHED:
			changed.emit()
			return
	if setup.has("boons") and not script_owed.is_empty():
		# What a creature that fell as the turn ended or began left behind.
		_drain_scripts()
		if phase == Phase.FINISHED:
			changed.emit()
			return
	_emit({"kind": "phase", "side": attacker, "phase": "attack", "round": round_number, "ether": hero.mana})
	changed.emit()

## The advice given to a player doesn't tell of an event that is to strike as a
## turn begins: it takes none to. The rolls are made all the same, since those that follow deal
## the cards to come.
func _pass_over_event() -> void:
	if profile.id != "el1" or not setup.get("astronomical_events", false): return
	var may := false
	match str(setup.get("combat_event", "")):
		"ADMN": may = true
		"CRDS": may = army(attacker).any(func(c: Dictionary) -> bool: return not in_plane(int(c.id)))
		"CRRG": may = army(attacker).size() < 10 and heroes[attacker].grave.any(func(card: String) -> bool: return profile.table("CombatCreatures").has(card))
		"ENDS":
			for holder: int in [0, 1] + creatures.keys():
				for e: Dictionary in entity(holder).get("enchantments", []): may = may or dispellable(holder, e, true)
	if may and random_index(100) < ELAstronomicalEvents.TRIGGER_CHANCE and setup.combat_event != "ADMN": random_index(1)

## On a lookahead copy: what the battle scripts are expected to do as this
## turn begins (`script_turns`). As in the scripts, what they cast, deal and
## give waits until all of them have looked at the position (`_drain_scripts`).
func _foreseen_turn() -> void:
	var returned := false
	# What each throw of a boss came to; nothing where it was not made.
	var fell := {}
	for event: Dictionary in script_turns.events:
		if int(event.side) != attacker or int(event.turn) != int(heroes[attacker].turns): continue
		if phase == Phase.FINISHED: return
		if event.has("when"):
			var came := int(fell.get((int(event.when) & 15) - 1, -1))
			var least := int(event.when) >> 4
			if came < least if least > 0 else came != 0: continue
		var by := int(event.by)
		var amount := int(event.amount)
		if event.do == "lower": script_marks &= ~(1 << int(event.mark))
		elif event.has("mark") and not script_marks & (1 << int(event.mark)): continue
		match String(event.do):
			"throw":
				if not String(event.card).is_empty() and _enchantment_count(by, event.card) - int(script_laid.get([by, String(event.card)], 0)) >= int(event.most): continue
				fell[int(event.reg)] = _throw(int(event.base), int(event.below), int(event.how))
			"cast":
				var target := int(event.target)
				if target == 1000:
					target = -1
					for id: int in creatures:
						if origin(id) == by and (target < 0 or id < target): target = id
					if target < 0: continue
				_owe_cast(by, event.card, ([target] if target >= 0 else []) + ([amount] if variable_power(event.card) else []), event.get("shown", false))
			"upkeep":
				if _enchantment_count(by, event.card) < amount: _owe_cast(by, event.card, [int(event.target)] if int(event.target) >= 0 else [], event.get("shown", false))
			"give": script_owed.append({"op": "add_card", "side": by, "card": event.card})
			"draw":
				for i in amount: _owe_cast(by, "DRCD", [by])
			"ether": script_owed.append({"op": "set_mana", "side": by, "value": maxi(0, int(heroes[by].mana) + amount)})
			"links": script_channels(by, maxi(0, int(heroes[by].channels) + amount))
			"floor": script_channels(by, maxi(int(heroes[by].channels), amount))
			"even":
				var most := maxi(int(heroes[0].channels), int(heroes[1].channels))
				for side in 2: script_channels(side, most)
			"hurt": script_damage(by, amount, int(event.target))
			"holding": script_damage(by, int(script_kept[by]), 0)
			"count": script_kept[by] = heroes[by].hand.size()
			"forget":
				if heroes[by].hand.size() > 1:
					_owe_cast(by, "MDWP", [by])
					_owe_cast(by, "DRCD", [by])
			"raise":
				if army(by).size() >= 10: continue
				for place in heroes[by].grave.size():
					if not heroes[by].grave[place] in ["WRSP", "SHSP", "CLSP", "WZSP"]: continue
					_owe_cast(by, event.card, [by, place])
					break
			"return":
				if script_later[by].is_empty(): continue
				returned = true
				_owe_cast(by, script_later[by][0], [])
		error = ""
	if returned: script_later[attacker].remove_at(0)
	_check_winner()
	_drain_scripts()

## A boss's throw, as its script makes it (ScriptTurns, HOW_*).
func _throw(base: int, below: int, how: int) -> int:
	if how == 4: return base
	if how == 5: return 1 if random_index(2) == 0 else 0
	var thrown := 0
	if fair_specs: thrown = 5000
	elif how != 3:
		thrown = random_index(10001)
		if how == 0: thrown = maxi(thrown, random_index(10001))
		elif how == 2: thrown = mini(thrown, random_index(10001))
	return base + (1 if thrown < below else 0)

func _owe_cast(side: int, card: String, targets: Array, shown := false) -> void:
	script_owed.append({"op": "cast_fx" if shown else "cast", "side": side, "card": card, "targets": targets})

## Takes up what the battle scripts are expected to do (ScriptTurns.of), for
## the lookahead copies made of this duel.
func expect_scripts(turns: Dictionary) -> void:
	script_turns = turns
	script_kept = turns.get("kept", [0, 0]).duplicate()
	script_marks = int(turns.get("marks", 0))
	script_laid = {}
	script_later = turns.get("later", [[], []]).duplicate(true)

## Whether what happens on this copy is told to the scripts' expected answers.
func _answered() -> bool:
	return setup.has("boons") or (searching and not script_turns.is_empty() and not script_turns.get("answers", []).is_empty())

## On a lookahead copy: what the battle scripts make of a card cast, a
## creature's death or arrival, or its ability used (ScriptTurns, `answers`).
## `it` is the creature that arrived, or what the card or ability was aimed at.
func _answer_scripts(on: String, side: int, card: String, it := -1, played := false, back := -1, fallen := -1) -> void:
	const HOW := preload("res://src/duel/script_turns.gd")
	for answer: Dictionary in expected_answers():
		if answer.on != on or (answer.own and int(answer.me) != side) or (answer.get("foe", false) and int(answer.me) == side): continue
		var how := int(answer.how)
		var mark := 1 << int(answer.mark) if int(answer.mark) >= 0 else 0
		if how & HOW.TURNS and script_marks & mark:
			script_marks &= ~mark
			continue
		var cards: Array = answer.cards
		if not (cards.is_empty() or cards.has(card) or _answered_kind(cards[0], on, card, it)): continue
		if how & HOW.PLAYED and not played: continue
		if how & HOW.PALE and (it < 2 or not pale_card(_answered_card(it))): continue
		if how & HOW.CLEARS:
			script_marks &= ~mark
			continue
		if how & HOW.ONCE and script_marks & mark: continue
		if how & (HOW.ONCE | HOW.TURNS): script_marks |= mark
		if how & HOW.LATER and back >= 0: script_later[back].append(card)
		# A throw that changes with its hero's turns stands before it.
		if answer.has("odds"):
			var odds := HOW.odds_of(answer, int(heroes[int(answer.me)].turns))
			if _throw(odds.x, odds.y, HOW.HOW_FIXED if odds.y == 16383 else int(answer.throw)) <= 0: continue
		if answer.has("boon"): _emit({"kind": "boon", "side": side, "card": card, "on": on, "casts": answer.casts, "hurts": int(answer.hurts), "whom": int(answer.whom), "source": fallen if on == "death" else _newcomer(side, card)})
		if int(answer.hurts) > 0: script_damage(int(answer.whom), int(answer.hurts), 0)
		for called: Array in answer.casts:
			var target := int(called[2])
			if target == HOW.IT: target = it
			_owe_cast(int(called[1]) if int(called[1]) >= 0 else side, called[0], [target] if target >= 0 else [], called.size() > 3)

## The creature a card has just brought `side`, or its hero for any other card.
func _newcomer(side: int, card: String) -> int:
	var result := side
	if is_summon(card):
		for c: Dictionary in army(side):
			if c.card == card and int(c.id) > result: result = int(c.id)
	return result

## The answers told on this duel: what the scripts are expected to make of it
## (on a lookahead copy only; the real duel runs the scripts), then what the
## sides' own boons do, which the duel and its copies play the same way.
func expected_answers() -> Array:
	var told: Array = script_turns.get("answers", []) if searching else []
	return told + ELBattleBoons.answers(self) if setup.has("boons") else told

## Whether an answer that goes by a kind of card (ScriptTurns) is called for.
func _answered_kind(kind: String, on: String, card: String, it: int) -> bool:
	match kind:
		"sorcery", "enchantment", "creature": return on == "cast" and String(profile.table("CombatSpells").get(card, {}).get("Class", "")).to_lower() == kind
		"pale_caster", "pale_fighter":
			if not creatures.has(it) or not pale_card(card): return false
			var health := ELBattleScripts.base_stat(self, it, 1)
			return health > 3 if kind == "pale_fighter" else health < 4 and card != "SMFX"
	return false

func _answered_card(id: int) -> String:
	return String(creatures[id].card) if creatures.has(id) else ""

func pale_card(card: String) -> bool:
	return not card.is_empty() and ELCatalog.flags(profile.table("CombatCreatures")[card]).has("Outerplanar")

## Second game: each Gift on a creature the hero controls brings its ether
## disturbance two turns earlier.
func gift_turns(side: int) -> int:
	if profile.id != "el2": return 0
	var count := 0
	for c: Dictionary in army(side): count += _enchantment_count(c.id, "GIFT")
	return 2 * count

## `reject` ("creatures" or "spells") picks normally but keeps nothing of that class.
func _draw(side: int, reject := "", source_card := "") -> bool:
	# A fixed-hand study has no deck draws. Returning or creating a card uses
	# _give_card directly and remains available as part of its combination.
	if setup.get("puzzle_fixed_hands", false) == true: return false
	var hero: Dictionary = heroes[side]
	var slot := -1
	var card := ""
	if profile.id == "el2":
		slot = ELSpellCharges.choose(hero, random_index)
		if slot < 0: return false
		card = hero.deck[slot]
	else:
		var selected := ELSpellCharges.choose_el1(hero, profile.table("CombatSpells"), random_index)
		if selected.is_empty(): return false
		card = selected.card
		slot = _drawn_slot(side, selected, hero.drawn.back() if not hero.drawn.is_empty() else 0)
	if not reject.is_empty() and (profile.table("CombatSpells")[card].get("Class") == "Creature") == (reject == "creatures"): return false
	_give_card(side, card, slot, true)
	var drawn := {"kind": "draw", "side": side, "card": card}
	if not source_card.is_empty(): drawn.source_card = source_card
	_emit(drawn)
	return true

## The hand slot of a first-game card just chosen from book page `page`.
func _drawn_slot(_side: int, drawn: Dictionary, _page: int) -> int:
	return int(drawn.slot)

## The card a creature goes back to the hand as: a second-game Pale spell-jammer
## returns as its trap card, the way it entered play (#314).
func hand_card(card: String) -> String:
	if profile.id == "el2" and card.begins_with("OSJ") and profile.table("CombatSpells").has("OST" + card.substr(3)): return "OST" + card.substr(3)
	return card

## `front`: the card shows at the left of the hand rail. Drawn cards arrive at the front;
## returned cards normally arrive at the back. First-game ETTI and JRRG returns also go
## to the front. The array keeps arrival order; positional rules such as random discards,
## Curse and the turn-end trim use the rail order.
func _give_card(side: int, card: String, slot := -1, front := false) -> void:
	card = hand_card(card)
	var hero: Dictionary = heroes[side]
	var keys := _hand_view(hero)
	hero.hand.append(card)
	hero.hand_slots.append(slot)
	if hero.has("hand_ids"):
		hero.hand_ids.append(next_card)
		next_card += 1
	var key := 0
	if not keys.is_empty(): key = (int(keys.min()) - 1) if front else (int(keys.max()) + 1)
	keys.append(key)
	hero.hand_view = keys

## Enforce the end-of-turn limit in the order shown on the hand rail.
func _trim_hand(side: int) -> void:
	while heroes[side].hand.size() > 5:
		var card := _take_card(side, hand_display(side).back())
		_emit({"kind": "discard", "side": side, "card": card, "hand_limit": true})

func _take_card(side: int, index: int) -> String:
	var hero: Dictionary = heroes[side]
	var keys := _hand_view(hero)
	var card: String = hero.hand[index]
	hero.hand.remove_at(index)
	hero.hand_slots.remove_at(index)
	if hero.has("hand_ids"): hero.hand_ids.remove_at(index)
	keys.remove_at(index)
	hero.hand_view = keys
	return card

## Display keys parallel to the hand; array order when missing or out of step
## (older saves, prepared states that edit the hand directly).
static func _hand_view(hero: Dictionary) -> Array:
	var keys: Variant = hero.get("hand_view")
	if keys is Array and keys.size() == hero.hand.size(): return keys
	var fresh: Array = []
	for i in hero.hand.size(): fresh.append(i)
	return fresh

## Hand indices in the order the hand rail shows them, left to right.
func hand_display(side: int) -> Array[int]:
	return hand_order(heroes[side])

static func hand_order(hero: Dictionary) -> Array[int]:
	var keys := _hand_view(hero)
	var order: Array[int] = []
	for i in keys.size(): order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool: return int(keys[a]) < int(keys[b]) or (int(keys[a]) == int(keys[b]) and a < b))
	return order

## Discards up to `count` random cards, one random choice per card.
func _discard_random(side: int, count: int, source_card := "", reason := "") -> void:
	for i in count:
		if heroes[side].hand.is_empty(): return
		var card := _take_card(side, hand_display(side)[random_index(heroes[side].hand.size())])
		var event := {"kind": "discard", "side": side, "card": card}
		if not source_card.is_empty(): event.source_card = source_card
		if not reason.is_empty(): event.reason = reason
		_emit(event)

func hand_uses(side: int, index: int) -> int:
	return hand_copy_uses(heroes[side], index)

static func hand_copy_uses(hero: Dictionary, index: int) -> int:
	var slot: int = hero.hand_slots[index]
	return int(hero.spell_uses[slot]) if slot >= 0 else -1

## A fresh, unpredictable random state: the draws and random effects from
## here on differ each time a battle is started or loaded (the remake's
## choice; the original drew the same cards again after a reload).
func reseed() -> void:
	rng_state = randi() & 0xffffffff

func random_index(count: int) -> int:
	rng_state = (rng_state * 0x343fd + 0x269ec3) & 0xffffffff
	return ((rng_state >> 16) & 0x7fff) % maxi(1, count)

func _summon(side: int, card: String, after_death := -1) -> void:
	var banner_before := _war_banner_bonuses()
	var data: Dictionary = profile.table("CombatCreatures")[card]
	var flags := ELCatalog.flags(data)
	var creature := {"id": next_id, "owner": side, "card": card, "power": int(data.Power),
		"toughness": int(data.Toughness), "damage": 0, "resting": _enchantment_count(1 - side, "HOAM") > 0 and not flags.has("NoAffect"), "sick": not flags.has("NSS"),
		"flying": flags.has("Fly"), "flags": flags, "enchantments": [], "regenerated": false, "listener_order": next_enchantment}
	next_enchantment += 1
	if profile.id == "el2":
		# Pale creatures arrive in pale aspect (the first spell-jammer does not);
		# prime watch sends every other affected arrival there too.
		if (flags.has("Outerplanar") and card != "OSJ1") or (global_enchantment_count("PRWT") > 0 and not flags.has("NoAffect")): creature.plane = true
		# Since update 1.03 hostile ambience leaves arrivals in pale aspect ready.
		if creature.get("plane", false): creature.resting = false
	creatures[next_id] = creature
	next_id += 1
	if setup.has("boons"): ELBattleBoons.arrive(self, creature)
	for hero: Dictionary in heroes:
		for effect: Dictionary in hero.get("temporary", []):
			if effect.get("kind") == "mother_frenzy" and int(effect.owner) == side and str(data.Race) == "Bee": effect.members.append(int(creature.id))
	if scripts != null:
		# Summon hooks see the new creature before its stats settle and may edit its base.
		if scripts.search_only: scripts.bind(self)
		scripts.summoned(side, card, int(creature.id))
		if not creatures.has(creature.id): return
	if _answered(): _answer_scripts("summon", side, card, int(creature.id))
	_untold_arrivals[int(creature.id)] = after_death
	if not ELCatalog.creature_aura(profile, card).is_empty() or global_enchantment_count("WRBN") > 0: _refresh_armies()
	else: _refresh_stats(creature)
	_tell_arrival(creature)
	# Summon first: the new model must exist before any targeted aura effect.
	_war_banner_reactions(banner_before, int(creature.id))
	if creatures.has(creature.id) and creature.damage >= creature.toughness: _lethal(creature.id)
	if card == "WKHR":
		# The walking horror's arrival hurts every other creature, each hit
		# with BlackDamage at that creature (EL1, EL2); its
		# death wave has no effect of its own.
		for other: Dictionary in creatures.values():
			if other.id != creature.id and creatures.has(other.id):
				if profile.id in ["el1", "el2"]: _emit({"kind": "walking_horror_hit", "target": int(other.id)})
				_trigger_damage(card, other.id, 3)

## Creatures in play whose summon the screen has not been told of yet: id ->
## the creature whose death brought it back (-1: none).
var _untold_arrivals: Dictionary = {}

## Tells of a creature's arrival, once: when its stats have settled, or before
## its death when settling them kills it (Rage on a frail creature, #493).
func _tell_arrival(creature: Dictionary) -> void:
	if not _untold_arrivals.has(int(creature.id)): return
	var after_death := int(_untold_arrivals[int(creature.id)])
	_untold_arrivals.erase(int(creature.id))
	var arrival := {"kind": "summon", "creature": creature.duplicate(true)}
	# Water Link resolves immediately in the rules. Its new figure's summon
	# effect waits for the previous one's death clip to start, even when both
	# share a card (#393, #403).
	if after_death >= 2: arrival.after_death = after_death
	_emit(arrival)
	_aura_arrival_cues(creature)

## A creature card brought back from a graveyard into play. A second-game Pale
## spell-jammer enters play as an enchantment: its trap goes to `side`'s hero
## instead of the creature coming back (#314).
func _revive(side: int, card: String, after_death := -1) -> void:
	var trap := hand_card(card)
	if trap != card:
		_enchant(trap, side, side, ELCatalog.rule(profile, trap))
		return
	_summon(side, card, after_death)

func _return_buried_creatures(side: int) -> void:
	var grave: Array = heroes[side].grave
	var first := not second_battle()
	var rising: Array = ELCatalog.FIRST_RISING if first else ELCatalog.FIRST_RISING.filter(func(card: String) -> bool: return card in ELCatalog.RISING or ELCatalog.shared(profile, card))
	var index := 0
	# A full army waits: the card stays in the graveyard.
	while index < grave.size() and army(side).size() < 10:
		if grave[index] in rising and grave.size() - index - 1 >= 3:
			var card: String = grave[index]
			grave.remove_at(index)
			_summon(side, card)
			# Original processing restarts at the oldest entry after each return.
			index = 0
		else: index += 1

func _sync_attacks() -> void:
	if phase != Phase.ATTACK: return
	for id: int in attacks.duplicate():
		if not can_attack(id, true): attacks.erase(id)
	# Original compulsory assignment is suppressed while attacking has a cost.
	if global_enchantment_count("LSDS") > 0: return
	# Repeat until nothing more joins: an aggressive guard summoned before the
	# orc warrior that makes it aggressive finds its partner only once the
	# warrior has been sent (#166).
	var joined := true
	while joined:
		joined = false
		for c: Dictionary in army(attacker):
			if has_flag(c.id, "Berserk") and can_attack(c.id) and not attacks.has(c.id) and (not has_flag(c.id, "TeamAttack") or _team_partner(c.id)):
				attacks.append(c.id)
				joined = true

func _resolve_attacks() -> void:
	var poisoned: Array[int] = []
	var regenerated_before: Array = creatures.keys().filter(func(i: int) -> bool: return creatures[i].regenerated)
	_strike_specs.clear()
	_doom_specs.clear()
	for id in attacks.duplicate():
		if not creatures.has(id): continue
		var attack: Dictionary = creatures[id]
		# First game: an attacker that regenerated in the defence phase stays declared (it can still be
		# blocked) but neither fights nor rests.
		if not second_battle() and attack.regenerated: continue
		attack.resting = not has_flag(id, "Restless")
		var defenders: Array[int] = []
		# A declared blocker rested afterwards still blocks.
		for blocker: int in blocks:
			if blocks[blocker] == id and creatures.has(blocker): defenders.append(blocker)
		# Kobold and aviak masteries double an attacker's whole damage pool.
		var remaining: int = maxi(0, attack.power) * (2 if _doubles(id) else 1)
		var gazed := 0
		if defenders.is_empty():
			_strike(id, 1 - attacker, remaining, poisoned)
		else:
			for blocker in defenders:
				if not creatures.has(id) or attack.regenerated: break
				if not creatures.has(blocker): continue
				# Evil eye mastery: a beholder destroys its combat opponent before damage.
				if race(id) == "Beholder" and not has_flag(blocker, "NoAffect") and ELSpecs.roll(self, int(attack.owner), "GBHD") > 0:
					_combat_effect("GBHD", id, blocker)
					_destroy(blocker)
					gazed += 1
					continue
				if race(blocker) == "Beholder" and not has_flag(id, "NoAffect") and ELSpecs.roll(self, int(creatures[blocker].owner), "GBHD") > 0:
					_combat_effect("GBHD", blocker, id)
					_destroy(id)
					remaining = 0
					break
				# Wall masteries: stone walls doom ground attackers, air walls flyers. Both games only
				# set the attacker's destroy flag here (before the blows), so it dies after the
				# fight like a poisoned creature: lethal damage equal to its remaining health.
				var wall: String = creatures[blocker].card
				if (wall in ["WLBR", "SLWL", "RKWL"] and not has_flag(id, "Fly") and _held_roll(id, int(creatures[blocker].owner), "RWSW", _doom_specs)) or (wall in ["WLAR", "WLWD", "WLBZ"] and has_flag(id, "Fly") and _held_roll(id, int(creatures[blocker].owner), "UWAW", _doom_specs)):
					if not poisoned.has(id): poisoned.append(id)
				# A first-striking blocker gives no counter-strike.
				var defender_first := has_flag(blocker, "FS") and not has_flag(id, "FS")
				var pre := defender_first
				# Hornet mastery: a hornet's hero may cancel the blocker's first strike, or win a first strike
				# for a blocking hornet; the blocker's hero rolls before the attacker's.
				if defender_first: pre = not _hornet(id)
				else: pre = _hornet(blocker) and not _hornet(id)
				if pre:
					_strike(blocker, id, _blocker_damage(blocker), poisoned)
					if not creatures.has(id) or attack.regenerated or in_plane(id): break
					if _witch_wall(blocker, id):
						remaining = 0
						break
				# The allotment covers what Stone Skin will absorb, so a trampler carries only the rest over.
				var dealt := mini(remaining, maxi(0, creatures[blocker].toughness - creatures[blocker].damage) + 2 * _enchantment_count(blocker, "STSK"))
				remaining -= dealt
				_strike(id, blocker, dealt, poisoned)
				# A blocker that dissipated into the plane has left combat.
				if not defender_first and creatures.has(blocker) and not creatures[blocker].regenerated and not in_plane(blocker):
					_strike(blocker, id, _blocker_damage(blocker), poisoned)
					if _witch_wall(blocker, id):
						remaining = 0
						break
			# A beholder whose gaze destroyed every blocker hits the hero with its whole damage; one that
			# fought any blocker does not.
			if gazed == defenders.size() and creatures.has(id) and not attack.regenerated and remaining > 0:
				_strike(id, 1 - attacker, remaining, poisoned)
			elif creatures.has(id) and not attack.regenerated and has_flag(id, "Trample") and remaining > 0:
				_strike(id, 1 - attacker, remaining, poisoned)
		_announce_all_held(_strike_specs)
		# Rest is settled after the attacker's own fight: a creature aura's Restless (OREL, MOTI) lost
		# because the attacker killed its source in that fight, even in the ordinary exchange, leaves the
		# attacker resting.
		if creatures.has(id) and not attack.resting and not has_flag(id, "Restless"): attack.resting = true
		# Cutter and gibberling masteries: a surviving attacker stays ready.
		if creatures.has(id) and attack.resting and race(id) in ["Cutter", "Gibberling"] and ELSpecs.roll(self, int(attack.owner), "BCTR" if race(id) == "Cutter" else "UOCR") > 0: attack.resting = false
		if not searching and creatures.has(id): attack_resolved.emit(id, bool(attack.resting))
		_check_winner()
		if phase == Phase.FINISHED: break
	if scripts != null and not poisoned.is_empty(): scripts.dispatch("CHook_OnVisualStartMeleeDestroyFlag", [])
	# Both originals show the destroy flags only once the melee is over and
	# every figure is home: a bee that stung the hero walks back to its slot
	# before it dies (#396). The cue tells the combat playback where they start.
	if not poisoned.is_empty(): _emit({"kind": "melee_destroy_cue"})
	# Pending destroy flags settle in army order, independent of strike order.
	for side in 2:
		for creature: Dictionary in army(side):
			var id := int(creature.id)
			# Regenerating during this combat has already saved the creature.
			if poisoned.has(id) and creatures.has(id) and not (creatures[id].regenerated and not regenerated_before.has(id)):
				_announce_held(id, _doom_specs)
				_ability_lethal(id, true)
	_announce_all_held(_doom_specs)
	if scripts != null and not poisoned.is_empty(): scripts.dispatch("CHook_OnVisualFinishMeleeDestroyFlag", [])

## Presentation of a combat strike's creature power, drawn from source to target.
func _combat_effect(key: String, source: int, target: int) -> void:
	if profile.id != "el1" and not key in ["Lifetap", "Venom", "Disenchant", "Discard", "BPTD", "GBAT"]: return
	var side := source if source < 2 else int(entity(source).get("owner", -1))
	_emit({"kind": "combat_ability", "key": key, "source": source, "target": target, "side": side})

func _doubles(id: int) -> bool:
	var kind := race(id)
	if kind == "Kobold": return _held_roll(id, int(creatures[id].owner), "RKBC", _strike_specs)
	if kind == "Aviak": return _held_roll(id, int(creatures[id].owner), "UAVC", _strike_specs)
	return false

func _blocker_damage(blocker: int) -> int:
	if not creatures.has(blocker): return 0
	return maxi(0, int(creatures[blocker].power)) * (2 if _doubles(blocker) else 1)

## Witch mastery on a shadow wall's strike enfeebles the attacker. The second
## game also ends its combat; in the first combat goes on, and the hold is
## that game's own enfeeblement, which its owner breaks for 3 ether as after
## the spell (player report #401).
func _witch_wall(blocker: int, id: int) -> bool:
	if not creatures.has(blocker) or creatures[blocker].card != "WLIL" or not creatures.has(id): return false
	if ELSpecs.roll(self, int(creatures[blocker].owner), "BWIT") == 0: return false
	_enchant("ENFL", int(creatures[blocker].owner), id, ELCatalog.rule(profile, "ENFL"))
	if profile.id == "el2": return true
	# The mastery's hold also marks the creature for the turn's negative rune
	# (see EL1_CREATURE_NEG_RUNE_SOURCES) until it is broken.
	if enfeebled(id): creatures[id].witched = true
	_combat_effect("BWIT", blocker, id)
	return false

func _strike(source: int, target: int, amount: int, poisoned: Array[int]) -> void:
	var previous := _log_source_card
	if not searching: _log_source_card = String(entity(source).get("card", ""))
	_resolve_strike(source, target, amount, poisoned)
	_log_source_card = previous

func _resolve_strike(source: int, target: int, amount: int, poisoned: Array[int]) -> void:
	var incoming := amount
	# Stone skin lowers physical damage by 2 per copy.
	var skinned := not entity(target).is_empty() and _enchantment_count(target, "STSK") > 0
	if skinned: amount -= 2 * _enchantment_count(target, "STSK")
	if amount <= 0:
		# The original queues the material-hit sound before Stone Skin reduces
		# damage. An absorbed, positive-power attack still plays its strike.
		if incoming > 0:
			_emit({"kind": "strike", "from": source, "to": target})
			_announce_held(source, _strike_specs)
			if skinned: _emit({"kind": "stoneskin", "target": target})
		return
	var destroys := has_flag(source, "Destroy")
	var disenchants := has_flag(source, "Disenchant")
	var drains := has_flag(source, "Lifetap")
	var card: String = creatures[source].card if creatures.has(source) else ""
	var owner: int = creatures[source].owner if creatures.has(source) else -1
	var before := int(heroes[target].health) if target in [0, 1] else 0
	_emit({"kind": "strike", "from": source, "to": target})
	# A specialisation that made this blow (double damage, a first strike)
	# shows with it.
	_announce_held(source, _strike_specs)
	# Stone Skin's reaction comes with the blow it softens (#350): the
	# original's combat step queues the hit and then the reduction, which
	# plays the effect, so it shows at the blow's impact, never while the
	# figures still close in.
	if skinned: _emit({"kind": "stoneskin", "target": target})
	# EL2's prevented blow has no hit effects. Its guard runs before burn,
	# venom, disenchantment and combat-end destroy flags. Keep the separately
	# ordered EL1 artifact path unchanged.
	if creatures.has(target):
		if second_battle():
			if _lifeguard(target): return
		else: creatures[target].hit = true
	var flyer := has_flag(target, "Fly")
	# The fire elemental's burn lands before the lethal check, so it blocks regeneration.
	if card == "FREL" and creatures.has(target) and (not second_rules(card) or amount > 0): _mark(target, "FREL", 0, 0, {"fixed": true})
	# Second-game snake venom lowers health before the lethal check, so a creature it reduces to
	# nothing cannot regenerate.
	var guarded: bool = card == "LASN" and creatures.has(target) and creatures[target].enchantments.any(func(e: Dictionary) -> bool: return e.card == "LFGR")
	var venom_first: bool = card == "LASN" and second_rules(card) and creatures.has(target) and not guarded
	if venom_first:
		_combat_effect("Venom", source, target)
		_mark(target, "LASN", -1, -1, {"fixed": true, "lethal": true})
	# First game: a disenchanting strike strips a creature before its (already allotted) damage is
	# checked. The second game strips after.
	var stripped_first: bool = not second_battle() and disenchants and creatures.has(target) and not creatures[target].enchantments.is_empty()
	if stripped_first:
		_combat_effect("Disenchant", source, target)
		for e: Dictionary in creatures[target].enchantments.duplicate(): _remove_enchantment(target, e.id)
	var dealt := _damage(target, amount, true)
	# Both originals run every effect of a hit on a hero only when its damage
	# lands: a hit that feedback, reflection, redirection, a lifeguard or a
	# skin mastery stops robs, envenoms, strengthens, strips and stings
	# nothing (#392).
	var landed: bool = target >= 2 or dealt > 0
	if venom_first and creatures.has(target) and creatures[target].damage >= creatures[target].toughness: _ability_lethal(target)
	if destroys and creatures.has(target) and not poisoned.has(target): poisoned.append(target)
	if card in ELCatalog.MECHOS and creatures.has(target) and race(target) != "Wall" and not poisoned.has(target): poisoned.append(target)
	# The hellfire wall's whirl destroys flyers it damages, like poison.
	if card == "WLIF" and flyer and creatures.has(target) and not poisoned.has(target): poisoned.append(target)
	if card == "LASN" and not venom_first and not guarded and creatures.has(target):
		_mark(target, "LASN", -1, -1, {"fixed": true, "lethal": true})
		if creatures[target].damage >= creatures[target].toughness: _ability_lethal(target)
	var robbed := 0
	if target in [0, 1] and landed and creatures.has(source):
		if card == "GRSN": _mark(source, "GRSN", 1, 1, {"fixed": true})
		# Venom is priced like its token row: free in the first game, 1 in the second. The second game's
		# venom is its own support card.
		if card in ["TRSN", "SWSN"]:
			if profile.id == "el2": _combat_effect("Venom", source, target)
			_mark(target, ({"TRSN": "ETRS", "SWSN": "ESWS"}[card] if profile.id == "el2" else card), 0, 0, {"owner": owner, "price": 1 if second_battle() else 0})
		for flag: String in creatures[source].flags:
			if flag.begins_with("Discard("): robbed += int(flag.trim_prefix("Discard(").trim_suffix(")"))
		for e: Dictionary in creatures[source].enchantments: robbed += ELCatalog.granted_discard(profile, e.card)
		# Lamia and orc masteries: one more discard on a hit.
		var kind := race(source)
		if dealt > 0 and kind in ["Lamia", "Orc"] and ELSpecs.roll(self, owner, "UMTD" if kind == "Lamia" else "RORT") > 0: robbed += 1
		# Snake mastery envenoms the hero.
		if dealt > 0 and kind == "Snake" and ELSpecs.roll(self, owner, "GSNV") > 0:
			if profile.id == "el2": _combat_effect("Venom", source, target)
			_mark(target, "ENVM", 0, 0, {"owner": owner})
		# EL1 - queues DrainLife before +
		# processes the discard and Target/Discard. Keep EL2's prior order
		# until its own combat callback is confirmed independently.
		if second_battle(): _discard_on_hit(source, target, robbed)
		# Update 1.03: the giant bat's hit on the enemy hero draws its owner a spell.
		# Both games show that draw with Target/Draw at the drawing hero (#371).
		if second_rules(card) and card == "GBAT" and dealt > 0 and _draw(owner): _combat_effect("GBAT", source, owner)
	if target in [0, 1]:
		# Life drain heals by the damage actually taken, without a maximum.
		if drains and owner >= 0 and before > 0 and dealt > 0:
			var gained := mini(dealt, before)
			heroes[owner].health += gained
			_combat_effect("Lifetap", target, owner)
			_emit({"kind": "heal", "target": owner, "amount": gained, "source": source})
		if not second_battle(): _discard_on_hit(source, target, robbed)
		# Fighter, treant and bat masteries: an attacker's hit on the hero heals its controller.
		var healer := {"Fighter": "BFGL", "Treant": "GTRL", "Bat": "RBTD"}
		if not drains and owner >= 0 and dealt > 0 and attacks.has(source) and healer.has(race(source)) and ELSpecs.roll(self, owner, healer[race(source)]) > 0:
			heroes[owner].health += dealt
			# The mastery drains like printed Vampirism, so it shows the same DrainLife.
			_combat_effect("Lifetap", target, owner)
			_emit({"kind": "heal", "target": owner, "amount": dealt, "source": source})
		if card in ELCatalog.STINGERS and landed and creatures.has(source) and not poisoned.has(source): poisoned.append(source)
	# Pteros mastery: a strike strips the enchantments the target's own hero cast.
	var stripped := false
	if card in ["PTRS", "RFPT"] and landed and not entity(target).is_empty() and ELSpecs.roll(self, owner, "BPTD") > 0:
		var controller := target if target < 2 else int(creatures[target].owner)
		# The Pale spell-jammer traps stay: nothing removes them (#316).
		var owned: Array = entity(target).enchantments.filter(func(e: Dictionary) -> bool: return int(e.owner) == controller and not e.card in TRAPS)
		stripped = profile.id == "el1" or not owned.is_empty()
		if stripped: _combat_effect("BPTD", source, target)
		for e: Dictionary in owned:
			if not entity(target).is_empty(): _remove_enchantment(target, e.id)
	if disenchants and landed and not entity(target).is_empty() and not stripped_first:
		# A disenchanting strike breaks every enchantment but the Pale spell-jammer traps,
		# which nothing removes (#316).
		var broken: Array = entity(target).enchantments.filter(func(e: Dictionary) -> bool: return not e.card in TRAPS)
		if not stripped and not broken.is_empty(): _combat_effect("Disenchant", source, target)
		for e: Dictionary in broken:
			if not entity(target).is_empty(): _remove_enchantment(target, e.id)

## Original EL1 places the successful life-drain cue before the discard
## callback. No change to discard amount, selection RNG or authored effects.
func _discard_on_hit(source: int, target: int, count: int) -> void:
	if count <= 0: return
	_combat_effect("Discard", source, target)
	var previous_cause := _discard_cause
	_discard_cause = 1 - target
	for discard in count:
		var hero: Dictionary = heroes[target]
		if hero.hand.is_empty(): break
		var index := hand_display(target)[random_index(hero.hand.size())]
		var key := int(_hand_view(hero)[index])
		var dropped := _take_card(target, index)
		_emit({"kind": "discard", "side": target, "card": dropped, "hand_key": key, "source_card": String(entity(source).get("card", ""))})
	_discard_cause = previous_cause

## Returns the damage that landed: zero when a hero's feedback redirected it or
## an unaffected creature ignored it. Only combat can hurt unaffected creatures.
## `bypass` reaches creatures in the Colourless Plane; `destroying` (lethal
## destroy damage) ignores the energy barrier.
func _damage(target: int, amount: int, combat := false, no_regeneration := false, linked := true, bypass := false, destroying := false) -> int:
	if target in [0, 1]: return _hurt_hero(target, amount, false, combat)
	if not creatures.has(target): return 0
	if not combat and has_flag(target, "NoAffect"): return 0
	if in_plane(target) and not bypass: return 0
	# Energy barrier: 3 less non-combat damage per copy; lifeguard negates one hit.
	var reduction := barrier_reduction(target) if not combat and not destroying else 0
	if reduction > 0:
		var softened := amount > 0
		amount -= reduction
		if softened: _emit({"kind": "barrier", "target": target, "amount": amount})
	# EL2's creature-damage routine checks Lifeguard after Energy Barrier,
	# even when the barrier absorbs the full hit (before).
	if second_battle() and _lifeguard(target): return 0
	if amount <= 0: return 0
	if not second_battle() and _lifeguard(target): return 0
	# Pain link: the controller takes the same damage once per copy (never redirected); combat damage
	# only up to the creature's remaining toughness.
	var pain := amount if not combat else mini(amount, maxi(0, int(creatures[target].toughness) - int(creatures[target].damage)))
	creatures[target].damage += amount
	# Any damage marks the creature; Velos survive their turn end with this mark.
	if amount > 0: creatures[target].hit = true
	_emit({"kind": "damage", "target": target, "amount": amount})
	if linked and pain > 0:
		for copy in _enchantment_count(target, "PALN"): _hurt_hero(int(creatures[target].owner), pain, true)
	if not creatures.has(target): return amount
	if creatures[target].damage < creatures[target].toughness: return amount
	var victim: Dictionary = creatures[target]
	var regeneration := regeneration_cost(target)
	var free_regeneration := false
	if no_regeneration or regeneration_blocked(target): regeneration = 0
	elif (race(target) == "Rat" and ELSpecs.roll(self, int(victim.owner), "RRTR") > 0) or (race(target) == "Fingus" and ELSpecs.roll(self, int(victim.owner), "GFNR") > 0):
		# Rat and fingus masteries regenerate for nothing, even without the ability.
		free_regeneration = true
		regeneration = 0
	var dissipates: bool = profile.id == "el2" and pale(target) and not in_plane(target) and victim.toughness > 0 and not _plane_guard
	if (free_regeneration or regeneration > 0) and victim.toughness > 0 and heroes[victim.owner].mana >= regeneration:
		# Complicity: every regeneration heals each hero 5 per copy it holds.
		for side in 2:
			var gain := 5 * _enchantment_count(side, "COPL")
			if gain > 0:
				heroes[side].health += gain
				_emit({"kind": "heal", "target": side, "amount": gain, "card": "COPL"})
		_spend_ether(victim.owner, regeneration)
		victim.damage = 0
		victim.regenerated = true
		if second_battle(): _unassign(target)
		# Both originals present a regeneration by the damage that brought it on:
		# a combat blow's with RegenEffect, any other damage's (spells, abilities,
		# destruction, Pale Revival) with the Regeneration effect (#354).
		_emit({"kind": "regenerate", "target": target, "cost": regeneration, "effect": "RegenEffect" if combat else "Regeneration"})
	elif dissipates and plane_change(target, true, false, true):
		# A bright Pale creature dissipates instead of dying: healed and tapped.
		if creatures.has(target):
			victim.resting = true
			_emit({"kind": "dissipate", "target": target})
			_return_dissipated(target)
	else:
		_kill(target)
	return amount

## A stolen creature that dissipates goes back to its original owner unless that army is
## full. The control enchantment stays attached, asleep in the plane, and takes the creature
## back when it manifests.
func _return_dissipated(id: int) -> void:
	_settle_control(id)

## Lifeguard negates one damage instance, then that enchantment goes.
func _lifeguard(target: int) -> bool:
	for e: Dictionary in entity(target).get("enchantments", []):
		if e.card == "LFGR":
			_emit({"kind": "lifeguard", "target": target})
			_remove_enchantment(target, int(e.id), false)
			return true
	return false

## Printed regeneration, or granted regeneration (self repair, vitality): the
## cheapest positive cost applies.
func regeneration_cost(id: int) -> int:
	var costs: Array[int] = []
	var c: Dictionary = creatures[id]
	for flag: String in c.flags:
		if flag.begins_with("Regen("): costs.append(int(flag.trim_prefix("Regen(").trim_suffix(")")))
	for e: Dictionary in c.enchantments:
		if ELCatalog.GRANTED_REGENERATION.has(e.card) and _enchantment_active(id, e.card): costs.append(int(ELCatalog.GRANTED_REGENERATION[e.card]))
	for e: Dictionary in army_auras(c):
		if ELCatalog.ARMY_AURAS[e.card].has("regeneration"): costs.append(int(ELCatalog.ARMY_AURAS[e.card].regeneration))
	var best := 0
	for value: int in costs:
		if value > 0 and (best == 0 or value < best): best = value
	return best

## Feedback (first game): the enchanted hero takes nothing; the opponent takes
## the full amount once per copy while it still has health.
func _hurt_hero(target: int, amount: int, redirected := false, combat := false) -> int:
	# Damage kinds: 1 skips redirection and feedback; 2 also skips the
	# barrier, lifeguard and protective specialisations (p4).
	var kind := _hero_damage_kind
	_hero_damage_kind = 0
	# Both originals' hero damage does nothing at all for no damage: no hit,
	# no reaction and no number (#368: a hero facing no power still flinched).
	if amount <= 0: return 0
	# A fatal hero stays inert even if a later heal made its health positive.
	# Further damage still lowers that displayed health, without reactions.
	if hero_fallen(target):
		heroes[target].health = maxi(0, heroes[target].health - amount)
		return 0
	if kind >= 1: redirected = true
	if amount > 0 and kind < 2:
		# Second-game protections apply before redirection.
		var reduction := barrier_reduction(target) if not combat else 0
		if reduction > 0:
			amount -= reduction
			_emit({"kind": "barrier", "target": target, "amount": amount})
		if amount <= 0 or _lifeguard(target): return 0
	if not redirected and amount > 0:
		# Redirection: the hero's own redirect creatures take the damage times their copies.
		var shields: Array[int] = []
		for c: Dictionary in army(target):
			if _enchantment_count(c.id, "REDR") > 0: shields.append(int(c.id))
		if not shields.is_empty():
			_emit({"kind": "redirect", "target": target, "amount": amount, "creatures": shields})
			# A Pale creature that a redirected hit kills dies; it does not dissipate (#313).
			var guarded := _plane_guard
			_plane_guard = true
			for id: int in shields:
				if creatures.has(id): _damage(id, amount * _enchantment_count(id, "REDR"), false, false, false)
			_plane_guard = guarded
			_camera_cue("REDR", target, "sorcery", shields.filter(func(id: int) -> bool: return creatures.has(id)))
			return 0
	var copies := _enchantment_count(target, "FDBK") + _enchantment_count(target, "LNRD") if not redirected and amount > 0 else 0
	# Feedback moves the hit away completely, including when Resonance is
	# present. Only its recipient rolls protection or suffers damage.
	if copies > 0:
		_emit({"kind": "feedback", "target": target, "amount": amount})
		for copy in copies:
			if heroes[1 - target].health < 1: break
			_hurt_hero(1 - target, amount, true)
			_camera_cue("FDBK", target, "sorcery", [target, 1 - target])
		return 0
	if kind < 2 and _hero_protection(target, combat): return 0
	# A backlash reaction can itself kill this hero before the incoming hit.
	if hero_fallen(target):
		heroes[target].health = maxi(0, heroes[target].health - amount)
		return 0
	var dealt := mini(amount, int(heroes[target].health))
	heroes[target].health -= dealt
	_emit({"kind": "damage", "target": target, "amount": amount})
	# Resonance reacts to actual health lost, including a lethal hit, before
	# Revival. Secondary hits cannot reflect or redirect again.
	var mirrors := _enchantment_count(target, "ETCH") if not redirected and dealt > 0 else 0
	if second_rules("ETCH"): mirrors = mini(mirrors, 1)
	for copy in mirrors:
		if heroes[1 - target].health < 1: break
		# EL2 – starts RedDamage at the opposite hero
		# before applying Ethereal Chain's mirrored hit.
		# Since update 1.03 the second game's resonance doubles the mirrored hit.
		var mirrored := dealt * 2 if second_rules("ETCH") else dealt
		if profile.id == "el2":
			_emit({"kind": "chain_mirror", "source": target, "target": 1 - target, "amount": mirrored})
		_hurt_hero(1 - target, mirrored, true)
		_camera_cue("ETCH", target, "sorcery", [target, 1 - target])
	# Revival: a lethal hit halves the maximum health and refills to it
	# (repeatable in the first game; since update 1.03 once in the second).
	if heroes[target].health <= 0 and int(heroes[target].maximum) > 1 and not heroes[target].get("revived", false) and ELSpecs.roll(self, target, "RVVE") > 0:
		if profile.id == "el2": heroes[target].revived = true
		heroes[target].maximum = int(heroes[target].maximum) / 2
		heroes[target].health = heroes[target].maximum
		_emit({"kind": "heal", "target": target, "amount": heroes[target].health, "spec": "RVVE"})
	if heroes[target].health <= 0: heroes[target].fallen = true
	return dealt

## Protective masteries run once for the hero receiving the damage.
func _hero_protection(target: int, combat: bool) -> bool:
	if ELSpecs.roll(self, target, "IRSK" if combat else "ATMF") > 0: return true
	if ELSpecs.roll(self, target, "DRSK") + ELSpecs.roll(self, target, "DRSL") > 0: return true
	if ELSpecs.roll(self, target, "FRBD" if combat else "WRBD") > 0: _backlash(target)
	return false

## ExAddPlayerDamage: immediate non-combat hero damage of kind 0 (full chain),
## 1 (no redirection or feedback) or 2 (raw), then the end check.
func script_damage(side: int, amount: int, kind: int) -> void:
	if amount <= 0: return
	_hero_damage_kind = kind
	_hurt_hero(side, amount)
	_hero_damage_kind = 0
	_check_winner()

## ExSetManalinks: channels are set at once (at least zero); ether is kept.
func script_channels(side: int, value: int) -> void:
	var delta := value - int(heroes[side].channels)
	heroes[side].channels = value
	if delta != 0: _emit({"kind": "channels", "side": side, "amount": delta, "script": true})

func _backlash(side: int) -> void:
	var enemy := 1 - side
	if heroes[enemy].health > 0:
		_hero_damage_kind = 2
		_hurt_hero(enemy, 1, true)
		_hero_damage_kind = 0
	for c: Dictionary in army(enemy):
		if creatures.has(c.id): _damage(c.id, 1, false, false, false)

## Destruction is ordinary damage equal to the remaining toughness.
func _destroy(id: int, no_regeneration := false) -> void:
	if creatures.has(id): _damage(id, maxi(1, int(creatures[id].toughness) - int(creatures[id].damage)), false, no_regeneration, true, false, true)

func _kill(id: int) -> void:
	if not creatures.has(id): return
	heroes[origin(id)].grave.append(creatures[id].card)
	_remove_creature(id, "death")

## Each registered effect gets its own leave callback. Keeping these in one
## creation-ordered sequence matters when a discard reacts to a prior draw,
## or a resurrection makes a creature available to a later callback.
func _death_listener(dead: Dictionary, entry: Dictionary, returned: Dictionary) -> void:
	if entry.get("creature", false):
		if int(entry.target) != int(dead.id): return
		if second_rules(dead.card) and dead.card == "BATT":
			var previous_cause := _discard_cause
			_discard_cause = int(dead.owner)
			_discard_random(1 - int(dead.owner), 1, dead.card, "death")
			_discard_cause = previous_cause
		elif dead.card == "MOBE": _mother_frenzy(dead)
		return
	var e: Dictionary = entry.effect
	match e.card:
		"BASO":
			if second_rules("BASO") and int(e.owner) != int(dead.owner): return
			_draw(int(dead.owner), "", "BASO")
			_emit({"kind": "baso_el2_death_draw_cue" if profile.id == "el2" else "baso_death_draw_cue", "side": int(dead.owner)})
			_camera_cue("BASO", int(dead.owner))
		"SPWB":
			var side := int(entry.target)
			var gain := 1 + ELSpecs.roll(self, side, "GSWS", 1, true)
			heroes[side].health += gain
			_emit({"kind": "spwb_gain_life_cue", "side": side})
			_emit({"kind": "heal", "target": side, "amount": gain, "card": "SPWB"})
		"WTLK":
			if int(entry.target) != int(dead.id) and int(e.get("link", -1)) != int(dead.id): return
			var caster := int(e.owner)
			# Heals from the creature's base pair, including mastery power.
			var row: Dictionary = profile.table("CombatCreatures")[dead.card]
			var stats := Vector2i(int(dead.get("base", [row.Power, row.Toughness])[0]), int(dead.get("base", [row.Power, row.Toughness])[1]))
			var gain := stats.y + (maxi(0, stats.x) if ELSpecs.roll(self, caster, "UWLS") > 0 else 0)
			heroes[caster].health += gain
			_emit({"kind": "heal", "target": caster, "amount": gain, "card": "WTLK"})
			_emit({"kind": "wtlk_el2_gain_life_cue" if profile.id == "el2" else "wtlk_el1_gain_life_cue", "side": caster})
			var owner := int(dead.get("origin", dead.owner))
			var index: int = heroes[owner].grave.rfind(dead.card)
			if not returned.done and index >= 0 and army(caster).size() < 10:
				returned.done = true
				heroes[owner].grave.remove_at(index)
				_revive(caster, dead.card, int(dead.id))

func _mother_frenzy(dead: Dictionary) -> void:
	var owner := int(dead.owner)
	if not heroes[owner].has("temporary"): heroes[owner].temporary = []
	var effect := {"id": next_enchantment, "kind": "mother_frenzy", "owner": owner,
		"race": "Bee", "flags": ["Berserk"], "until_turn_of": owner, "born": turn_serial, "members": []}
	next_enchantment += 1
	# A frenzy created after this attack phase has already ended must survive
	# until the Bees have had their next attack phase.
	if _turn_end_dispatch: effect.skip_end = turn_serial
	heroes[owner].temporary.append(effect)
	for bee: Dictionary in army(owner):
		if race(bee.id) != "Bee": continue
		effect.members.append(int(bee.id))
		_refresh_stats(bee)
		_emit({"kind": "aura_cue", "card": "MOBE:death", "source": dead.id, "target": bee.id})
	_sync_attacks()

func _unassign(id: int) -> void:
	attacks.erase(id)
	blocks.erase(id)
	for blocker: int in blocks.keys():
		if blocks[blocker] == id: blocks.erase(blocker)

func _remove_creature(id: int, kind: String) -> void:
	if not creatures.has(id): return
	var dead: Dictionary = creatures[id]
	var banner_before := _war_banner_bonuses()
	var true_owner := origin(id)
	var returned := {"done": false}
	_leave_depth += 1
	creatures.erase(id)
	_unassign(id)
	for hero: Dictionary in heroes:
		for effect: Dictionary in hero.get("temporary", []):
			if effect.get("kind") == "mother_frenzy": effect.members.erase(id)
	_emit({"kind": kind, "target": id, "target_card": dead.card, "owner": dead.owner, "original_owner": true_owner})
	if not ELCatalog.creature_aura(profile, dead.card).is_empty() or global_enchantment_count("WRBN") > 0:
		for c: Dictionary in creatures.values(): _refresh_stats(c)
	_war_banner_reactions(banner_before)
	if scripts != null:
		var visual_leaving: Array = dead.enchantments.duplicate()
		for hero: Dictionary in heroes:
			for e: Dictionary in hero.enchantments:
				if e.card == "WTLK" and int(e.get("link", -1)) == id: visual_leaving.append(e)
		for e: Dictionary in visual_leaving: scripts.dispatch("CHook_OnVisualRemoveEnchantment", [e.card, float(id)])
		scripts.dispatch("CHook_OnVisualCreatureDeath", [dead.card, float(id), null if kind == "death" else 1.0, 1.0 if kind == "unsummon" else null, float(true_owner), float(dead.owner)])
	if kind == "death" and _answered(): _answer_scripts("death", int(dead.owner), String(dead.card), -1, false, true_owner, id)
	var pending := _lifecycle_entries(true, dead)
	for entry: Dictionary in pending:
		if entry.get("temporary", false):
			if int(entry.target) == id and dead.get("temporary", []).has(entry.effect):
				dead.temporary.erase(entry.effect)
				if dead.temporary.is_empty(): dead.erase("temporary")
				_refresh_stats(dead)
			continue
		if entry.get("creature", false):
			if int(entry.target) == id:
				_leave_aura(dead)
				if kind == "death": _death_listener(dead, entry, returned)
			continue
		var e: Dictionary = entry.effect
		var holder := int(entry.target)
		var linked: bool = e.card == "WTLK" and int(e.get("link", -1)) == id
		if holder == id or linked:
			var worn: Array = dead.enchantments if holder == id else entity(holder).get("enchantments", [])
			if not worn.has(e): continue
			# Eternal Enchantment returns before the detach/leave callback.
			if kind == "death": _eternal_return(e)
			worn.erase(e)
			_refresh_stats(dead)
			_leave_enchantment(dead, e, kind)
			if kind == "death" and e.card in ["WTLK","IS09","IL12"]: _death_listener(dead, entry, returned)
		elif kind == "death" and entity(holder).get("enchantments", []).has(e) and _enchantment_active(holder, e.card):
			_death_listener(dead, entry, returned)
	# The final wave follows every leave callback and also happens on unsummon.
	if dead.card == "WKHR":
		for other: Dictionary in army(0) + army(1):
			if creatures.has(other.id): _trigger_damage(dead.card, other.id, 3)
	_leave_depth -= 1
	_settle_lifecycle_health()

func _leave_aura(dead: Dictionary) -> void:
	var aura := ELCatalog.creature_aura(profile, dead.card)
	if aura.is_empty(): return
	for c: Dictionary in army(0) + army(1):
		if not creatures.has(c.id) or not _aura_covers(aura, dead, c, race(c.id)): continue
		# Queens leave the equality case to the final state check, so a Water
		# Link can restore their aura first. Other aura families kill at once.
		if dead.card == "BEQN": continue
		if c.damage > c.toughness or (dead.card != "TIQN" and c.damage == c.toughness): _lethal(c.id)

func _leave_enchantment(dead: Dictionary, e: Dictionary, kind: String) -> void:
	if e.card == "ERBN":
		for c: Dictionary in creatures.values(): _refresh_stats(c)
	var returns: bool = e.card == "RIOT" or (e.card in ["DELS", "PRBN", "ALNS"] and second_rules(e.card))
	# Quick Fix says destruction returns the card. The original also returns
	# it on unsummon; that conflicting original behavior is not copied.
	returns = returns or (e.card == "QKFX" and kind in ["death", "exile"])
	if returns:
		if e.card == "QKFX": _emit({"kind": "quick_fix_return", "side": int(e.owner)})
		_give_card(int(e.owner), e.card)
		_camera_cue(e.card, int(e.owner))
		if e.card == "DELS": _emit({"kind": "delusion_return", "side": int(e.owner)})
	if e.card == "PRBN" and ELCatalog.flags(profile.table("CombatCreatures")[dead.card]).has("Outerplanar"):
		var base_power := int(dead.get("base", [int(profile.table("CombatCreatures")[dead.card].Power)])[0])
		if base_power > 0: _trigger_damage("PRBN", int(dead.get("origin", dead.owner)), base_power)

## Closes an end-of-turn enchantment's hook window. A hero it killed dies
## while it is still under way: the second game's artifact recipes for
## Suffocation Gas (Ring of Gases) and the venoms (Rod of Venom) read what
## their start hook recorded at the hero's death, and the finish hook clears it.
func _finish_end_of_turn_hook() -> void:
	_tell_hero_deaths()
	scripts.dispatch("CHook_OnVisualFinishEnchantmentEndOfTurn", [])

## Tells the battle scripts of each hero who has died, once per death.
func _tell_hero_deaths() -> void:
	if scripts == null: return
	for side in 2:
		if not hero_fallen(side): _deaths_told[side] = false
		elif not _deaths_told[side]:
			_deaths_told[side] = true
			scripts.dispatch("CHook_OnVisualHeroDeath", [float(side)])

func _check_winner() -> void:
	if phase == Phase.FINISHED: return
	_tell_hero_deaths()
	if hero_fallen(0) and hero_fallen(1):
		winner = -1
		phase = Phase.FINISHED
		_emit({"kind": "duel_draw"})
		return
	for side in 2:
		if hero_fallen(side):
			_declare_victory(1 - side)
			return

## Healing later in the same resolution cannot undo a fatal hit. Revival
## prevents this latch at the hit itself.
func hero_fallen(side: int) -> bool:
	return heroes[side].health <= 0 or heroes[side].get("fallen", false)

func _declare_victory(side: int) -> void:
	winner = side
	phase = Phase.FINISHED
	_emit({"kind": "victory", "side": winner})

func _finish_action() -> void:
	_discard_cause = -1
	_sync_attacks()
	_check_winner()
	_drain_scripts()
	changed.emit()

## Console mutations are replay actions, including ones made out of turn.
func console_action(action: Dictionary) -> bool:
	error = ""
	if gate != null and not gate.gate_check(self, action): return _refused()
	var ok := _apply_console_action(action)
	if gate != null: gate.gate_done(self, action, ok)
	return ok

func _apply_console_action(action: Dictionary) -> bool:
	if phase == Phase.FINISHED: return _fail("This duel has ended.")
	if not ELLuaSave._integer(action.get("side"), 0, 1): return _fail("Invalid player.")
	var side := int(action.side)
	var card := str(action.get("card", ""))
	match str(action.get("op", "")):
		"spell":
			if not profile.table("CombatSpells").has(card): return _fail("Unknown spell: " + card)
			_give_card(side, card)
		"creature":
			if not profile.table("CombatCreatures").has(card): return _fail("Unknown creature: " + card)
			if army(side).size() >= 10: return _fail("A hero can control at most ten creatures.")
			_summon(side, card)
		"health", "mana", "link", "links":
			var value: Variant = action.get("value")
			if not ELLuaSave._integer(value, 0, 0x7fffffff): return _fail("Invalid amount.")
			var field := "channels" if action.op in ["link", "links"] else str(action.op)
			heroes[side][field] = int(value)
		"disenchant":
			if not ELLuaSave._integer(action.get("target"), 0, 0x7fffffff): return _fail("Select a hero or creature.")
			var id := int(action.target)
			var target := entity(id)
			if target.is_empty(): return _fail("Select a hero or creature.")
			for item: Dictionary in target.enchantments.duplicate():
				_remove_enchantment(id, int(item.id), false)
		"win":
			_declare_victory(side)
		_: return _fail("Unknown combat action.")
	_finish_action()
	return true

## Resolves queued script actions before anyone acts again.
func _drain_scripts() -> void:
	if not script_owed.is_empty() and not _paying_scripts:
		_paying_scripts = true
		var done := 0
		while not script_owed.is_empty() and phase != Phase.FINISHED and done < ELBattleScripts.DRAIN_LIMIT:
			ELBattleScripts.carry_out(self, script_owed.pop_front())
			done += 1
		script_owed.clear()
		_paying_scripts = false
		_sync_attacks()
		_check_winner()
	if scripts == null or scripts.draining or scripts.queue.is_empty(): return
	if phase == Phase.FINISHED:
		scripts.queue.clear()
		return
	scripts.drain()
	_sync_attacks()
	_check_winner()

## The commands the rules took on this duel (never on a lookahead copy), in
## order, each whole as ELCombatSearch.apply takes it ("kind" and every
## argument as it was given: hand index and card, target, graveyard or
## enchantment choice, power, ability amount), with the "side" that acted,
## the "before" position it was made from (ELCombatSearch._position) and its
## "serial" (counting from 1). This is the action's identity for the battle
## adviser (ELCombatAdvisor); the presentation events say what came of it.
## A command another one makes on the way (an artifact used as an ability)
## is part of the outer one. The oldest are let go past COMMAND_LOG.
var accepted: Array[Dictionary] = []
var accepted_serial := 0
const COMMAND_LOG := 256
var _accepting := 0

func _accept(command: Dictionary, run: Callable) -> bool:
	if _accepting > 0: return run.call()
	var before := ELCombatSearch._position(self)
	var side := active_side()
	_accepting += 1
	var ok: bool = run.call()
	_accepting -= 1
	if ok:
		accepted_serial += 1
		command["side"] = side
		command["before"] = before
		command["serial"] = accepted_serial
		accepted.append(command)
		if accepted.size() > COMMAND_LOG * 2: accepted = accepted.slice(accepted.size() - COMMAND_LOG)
	return ok

const LOG_OUTCOMES := ["damage", "heal", "draw", "discard", "return_card", "death", "exile", "unsummon",
	"enchant", "disenchant", "grave_removed", "summon", "army_changed", "rest", "regenerate",
	"lifeguard", "barrier", "feedback", "redirect"]

func _emit(data: Dictionary) -> void:
	if not searching:
		if data.get("kind") in LOG_OUTCOMES:
			var target := int(data.get("target", -1))
			if target >= 2 and not data.has("target_card"):
				data.target_card = str(creatures.get(target, {}).get("card", ""))
			if not data.has("source_card") and not _log_source_card.is_empty():
				data.source_card = _log_source_card
		history.append(data)
		event.emit(data)
		if not scripted_turns and (bool(data.get("script", false)) or str(data.get("kind", "")).begins_with("script_")): scripted_turns = true
	if data.get("kind") == "discard" and second_rules(String(data.get("card", ""))) and _discard_cause in [0, 1] and _discard_cause != int(data.side) \
			and (data.card in ELCatalog.DISCARD_SUMMONS or data.card in ELCatalog.DISCARD_RETORTS):
		_discard_answer(int(data.side), String(data.card), _discard_cause)

## Update 1.03: a gray ogre or ogre king that the opponent makes its hero
## discard enters the battlefield; a discarded weakness or lightning makes that
## opponent discard three random spells, which may answer in turn. As in the
## original, the answer comes at once, before the next card is discarded.
func _discard_answer(side: int, card: String, cause: int) -> void:
	if phase == Phase.FINISHED: return
	if card in ELCatalog.DISCARD_SUMMONS:
		if army(side).size() < 10:
			_emit({"kind": "discard_answer", "side": side, "card": card})
			_summon(side, card)
		return
	_emit({"kind": "discard_answer", "side": side, "card": card})
	var previous_cause := _discard_cause
	_discard_cause = side
	_discard_random(cause, 3, card)
	_discard_cause = previous_cause

func _fail(message: String) -> bool:
	error = message
	return false

## An action the replay controller did not expect: ignored without a message,
## as the original's tutorial player discards it.
func _refused() -> bool:
	error = ""
	return false

## The side that took the battle's first attack phase (0 for older saves).
func first_side() -> int:
	return int(setup.get("first_side", 0))

## An independent copy for the combat opponent's lookahead: the same rules and
## random sequence, no replay gate, event listeners or history. Battle scripts
## are reduced to the lookahead layer (`ELBattleScripts.search_layer`); each
## copy holds its own script state, so one line read ahead does not change
## what a script remembers in another.
## The copy keeps the smarter-player sides and the identity of the duel it
## was made from, so that a think on a copy (on a worker thread) is the same
## think as on the duel itself.
## `expected_specs_on` makes specialisation rolls use their expected outcome.
func search_copy(expected_specs_on := false) -> ELDuel:
	var d := _empty_search_copy()
	d.profile = profile
	d.hero_template = hero_template
	d.smart_sides.assign(smart_sides)
	d.search_identity = identity()
	d.heroes.assign(heroes.duplicate(true))
	d.creatures = creatures.duplicate(true)
	d.attacks.assign(attacks)
	d.blocks = blocks.duplicate()
	d.phase = phase
	d.attacker = attacker
	d.round_number = round_number
	d.winner = winner
	d.next_id = next_id
	d.next_enchantment = next_enchantment
	d.turn_serial = turn_serial
	d.rng_state = rng_state
	d.setup = setup
	d.next_card = next_card
	d.searching = true
	d.channels_given = channels_given.duplicate()
	d.search_viewer = search_viewer
	d.expected_specs = expected_specs_on or self.expected_specs
	d.spec_expect = spec_expect
	if fair_specs:
		d.fair_specs = true
		d.spec_credit = spec_credit.duplicate()
	d.scripts_began = scripts_in_combat()
	d.script_turns = script_turns
	d.script_kept = script_kept.duplicate()
	d.script_marks = script_marks
	d.script_laid = script_laid.duplicate()
	d.script_later = [script_later[0].duplicate(), script_later[1].duplicate()]
	d.scripted_turns = scripted_turns or (scripts != null and not scripts.search_only and scripts.acts_on_turns())
	if scripts != null: d.scripts = scripts.search_layer(d)
	return d

## Optional local rules must run on the evaluator's copy as well as the board.
func _empty_search_copy() -> ELDuel:
	return ELDuel.new()

## Whether battle scripts are in play in this duel: the same on a duel and on
## every lookahead copy of it, which may carry none of the scripts itself.
func scripts_in_combat() -> bool:
	return scripts.in_combat if scripts != null else scripts_began

## The duel a lookahead copy was made from (0 on the duel itself; see
## `identity`).
var search_identity := 0

## A number that tells this duel from every other one in play, the same on
## all its lookahead copies: what the combat opponent remembers between
## thinks (ELCombatSearch) belongs to one duel. A restored save or a puzzle
## attempt is a duel of its own.
func identity() -> int:
	return search_identity if search_identity != 0 else get_instance_id()

## Lookahead copies whose specialisation rolls use their expected outcome.
var expected_specs := false
## Sampled successes per hundred for each hero (ELSpecs.sample_expectation),
## set on a think's root copy; empty means the table chance.
var spec_expect: Array[int] = []
## With `expected_specs`: the rolls keep each trial's probability instead of
## the second game's think's rounding (ELSpecs.roll). For comparing
## outcomes by their chances; the copies of a copy keep it.
var fair_specs := false
## The expectation each hero's specialisation has built up but not yet spent
## on this line ("side:code" -> fraction), under `fair_specs`.
var spec_credit := {}

func snapshot() -> Dictionary:
	var result := _snapshot()
	if scripts != null: result.scripts = scripts.snapshot()
	return result

func _snapshot() -> Dictionary:
	return {"profile": profile.id, "charge_version": 2, "payment_version": 1, "round": round_number, "phase": phase, "attacker": attacker,
		"heroes": heroes.duplicate(true), "creatures": creatures.duplicate(true),
		"creature_order": creatures.keys(),
		"attacks": attacks.duplicate(), "blocks": blocks.duplicate(), "winner": winner,
		"rng": rng_state, "next_id": next_id, "next_enchantment": next_enchantment,
		"turn_serial": turn_serial, "setup": setup.duplicate(true)}

func save_file(path: String, session: Dictionary = {}) -> bool:
	# A failed write keeps the previous save.
	if not ELSafeFile.write_text(path, JSON.stringify({"format": "etherlords-duel", "version": 1, "state": snapshot(), "session": session}, "", true, true)):
		return _fail("Cannot write the duel save.")
	return true

func restore(data: ELProfile, document: Dictionary) -> bool:
	if document.get("format") != "etherlords-duel" or int(document.get("version", 0)) != 1:
		return _fail("Unsupported duel save.")
	var saved: Variant = document.get("state")
	if saved is not Dictionary or saved.get("profile") != data.id: return _fail("This save needs its original game edition.")
	var result := ELMatchSave.decode(data, saved)
	if result.has("error"): return _fail(result.error)
	var restored_scripts: ELBattleScripts = null
	if result.has("scripts"):
		# Chunks reload without CHook_Init; globals and the queue come from the save.
		var previous_profile := profile
		profile = data
		restored_scripts = ELBattleScripts.new(self)
		var problem := restored_scripts.restore(result.scripts)
		profile = previous_profile
		if not problem.is_empty(): return _fail(problem)
	if scripts != null: scripts.close()
	scripts = restored_scripts
	profile = data
	heroes.assign(result.heroes)
	creatures = result.creatures
	attacks.assign(result.attacks)
	blocks = result.blocks
	phase = int(result.phase)
	attacker = int(result.attacker)
	round_number = int(result.round)
	winner = int(result.winner)
	rng_state = int(result.rng)
	next_id = int(result.next_id)
	next_enchantment = int(result.next_enchantment)
	turn_serial = int(result.turn_serial)
	setup = result.setup
	hero_template = data.table("HeroTemplates")[heroes[0].template]
	history.clear()
	error = ""
	load_note = ""
	if (data.id == "el1" and not saved.has("charge_version")) or saved.heroes.any(func(h: Dictionary) -> bool: return not h.has("spell_uses")):
		load_note = "Older save: spellbook charges reset because charge history was not recorded. Cards in hand were kept."
	# Older saves named the storm mastery blessing after the specialisation.
	for c: Dictionary in creatures.values():
		for e: Dictionary in c.enchantments:
			if e.card == "RLSS":
				e.card = STORM_MARK
				e.merge(storm_mark_extra(), true)
		# Older scroll bonuses were temporary stats rather than enchantments.
		# Preserve their IDs and known caster; the earliest format stored no caster,
		# so use the creature's original owner for that legacy effect.
		for effect: Dictionary in c.get("temporary", []).duplicate():
			if effect.get("kind") != "bless": continue
			var caster := origin(int(c.id))
			var recorded: Variant = effect.get("keeper", effect.get("until_turn_of", -1))
			if recorded in [0, 1]: caster = int(recorded)
			c.enchantments.append({"id": int(effect.id), "card": "WNBL", "owner": caster, "born": 0, "power": 4, "toughness": 4, "price": 0})
			c.temporary.erase(effect)
	# Saves before 0.30.9 keep a water link with its caster's hero; it now lies
	# on its creature (#383).
	for hero: Dictionary in heroes:
		for e: Dictionary in hero.enchantments.duplicate():
			if e.card != "WTLK" or not e.has("link"): continue
			hero.enchantments.erase(e)
			var linked := int(e.link)
			e.erase("link")
			if creatures.has(linked): creatures[linked].enchantments.append(e)
	# Older saves may have stored active coloured modifiers on creatures in the plane.
	if data.id == "el2" and creatures.values().any(func(c: Dictionary) -> bool: return in_plane(int(c.id))):
		_refresh_armies()
		_check_winner()
	changed.emit()
	return true
