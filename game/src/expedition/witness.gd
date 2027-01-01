class_name ELExpeditionWitness
extends RefCounted
## Proves how a hero came to be. The road, its offers and its prices all come
## from the seed, so the choices made on it, told in order, lead to one hero
## only: whoever gets the account walks the road again by the same rules and
## sees who arrives. Nothing about the hero is taken on trust; only that the
## duels were won, and in how many rounds, is.

const LONGEST := 400
const MAX_BYTES := 24 * 1024
const KEYS: Array[String] = ["preset", "seed", "difficulty", "log", "nemesis", "rules"]
## The rules of an account that names none: those before 20 all offer the same.
const UNTOLD_RULES := 19

var run: ELExpeditionRun
var _log: Array = []
var _at := 0
var _broken := false

## The account of a journey up to now; {} where it was not kept.
static func account(of: ELExpeditionRun) -> Dictionary:
	if of.journal.is_empty() or of.journal == [ELExpeditionRun.UNTOLD] or not of.daily.is_empty(): return {}
	var result := {"preset": str(of.preset.id), "seed": of.seed_value, "difficulty": of.difficulty, "log": of.journal.duplicate()}
	if of._version > UNTOLD_RULES: result.rules = of._version
	# The fallen hero's book is part of what this one could take.
	if of.nemesis_done or of.phase == "fallen": result.nemesis = of.nemesis.duplicate(true)
	return result

## Ready to walk the told road, or null when it cannot even begin. The server
## keeps no rules in an account; whoever asked it knows them (`rules`).
static func open(profile: ELProfile, told: Variant, rules := UNTOLD_RULES) -> ELExpeditionWitness:
	if told is not Dictionary: return null
	var raw: Dictionary = ELMatchSave._integers(told)
	for key: Variant in raw:
		if key not in KEYS: return null
	if raw.get("preset") is not String or raw.get("difficulty") is not String or not ELLuaSave._integer(raw.get("seed"), 0, 0xffffffff): return null
	if raw.get("log") is not Array or raw.log.is_empty() or raw.log.size() > LONGEST: return null
	if not ELLuaSave._integer(raw.get("rules", rules), UNTOLD_RULES, ELExpeditionRun.SAVE_VERSION): return null
	var extra := {}
	if raw.has("nemesis"):
		extra.nemesis = ELExpeditionLegacy.checked(profile, raw.nemesis)
		if extra.nemesis.is_empty(): return null
	var result := ELExpeditionWitness.new()
	result.run = ELExpeditionRun.new()
	if not result.run.create(profile, raw.preset, int(raw.seed), int(raw.get("rules", rules)), raw.difficulty, extra): return null
	result._log = raw.log
	return result

func done() -> bool: return _broken or _at >= _log.size()

## One step along the road. False once the account turns out to be untrue.
func step() -> bool:
	if done(): return not _broken
	var told: Variant = _log[_at]
	_at += 1
	run.left_behind = {}
	if told is not String or not _follow(told): _broken = true
	return not _broken

func _follow(told: String) -> bool:
	var what := told.substr(2)
	match told.left(2):
		"n:": return run.phase == "map" and run.choose_node(what)
		"c:": return run.choose(what)
		"w:":
			var parts := what.split(":")
			return parts.size() == 2 and parts[0].is_valid_int() and parts[1].is_valid_int() and run.take_win(int(parts[0]), int(parts[1]))
	return false

## The hero at the road's end, who has just beaten the guardian of `act`; {}
## when the account is untrue or ends elsewhere.
func loss(act: int) -> Dictionary:
	if _broken or _at != _log.size() or run.phase != "battle" or run.act != act or run.returns_at(run.current): return {}
	# A loss has no victory step. Derive both rewards and killer here.
	run.phase = "lost"
	return ELExpeditionLegacy.checked(run.profile, run.grudge())

func hero(act: int) -> Dictionary:
	if _broken or _at < _log.size() or int(run.left_behind.get("act", 0)) != act: return {}
	return run.left_behind.foe

static func walk(profile: ELProfile, told: Variant, act: int) -> Dictionary:
	var witness := open(profile, told)
	if witness == null: return {}
	while not witness.done(): witness.step()
	return witness.hero(act)
