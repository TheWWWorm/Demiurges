class_name ELGlobalSpellHistory
extends RefCounted
## A player's observations, recorded when a spell resolves, not reconstructed
## from today's fog or spell list. Stored inside that player's saved spell data.
const RESULTS := ["castle_spell", "global_spell_dispelled", "spell_blast", "dispel_resisted", "spell_resources", "spell_hero", "spell_status", "castle_modifier", "castle_regeneration"]
const CAPTURES := "global_spell_history_captures"
const HERO_RESULTS := ["summoned", "recalled", "resurrected", "failed", "killed", "runes"]
const STATUSES := ["calm", "leak", "defended"]

static func entries(state: ELAdventureSession, player: int) -> Array:
	return state.players.get(player, {}).get("global_spells", {}).get("history", [])

## The week's public conditions belong to every player's history. Recording
## their code and week, not today's text, keeps old entries dated correctly.
static func astronomical(state: ELAdventureSession, week: int, code: String) -> void:
	for player: int in state.players:
		if player < 1: continue
		var duplicate := false
		for old: Dictionary in entries(state, player):
			if old.get("action") == "astronomical" and int(old.get("week", 0)) == week:
				duplicate = true
				break
		if duplicate: continue
		_append(state, player, {"day": state.day, "caster": 0, "code": code, "action": "astronomical", "week": week, "castle": -1, "hero": "", "results": []})

static func capture(state: ELAdventureSession, caster: int, spell: Dictionary, action := "cast") -> Dictionary:
	var events := []
	var listener := func(event: Dictionary) -> void:
		if str(event.kind) in RESULTS: events.append(event.duplicate(true))
	state.event.connect(listener)
	state.set_meta(CAPTURES, int(state.get_meta(CAPTURES, 0)) + 1)
	return {"caster": caster, "spell": spell, "events": events, "listener": listener, "action": action}

static func capturing(state: ELAdventureSession) -> bool:
	return int(state.get_meta(CAPTURES, 0)) > 0

## Explicit outcomes are also captured with the cast/attack that caused them.
static func outcome(state: ELAdventureSession, kind: String, player: int, code: String, details: Dictionary) -> void:
	var result := {"kind": kind, "player": player, "spell": code}
	result.merge(details)
	state.event.emit(result)

static func effect(state: ELAdventureSession, caster: int, spell: Dictionary, results: Array) -> void:
	_record(state, caster, spell, results, "effect")

static func _affected(state: ELAdventureSession, caster: int, spell: Dictionary) -> Array[int]:
	var viewers: Array[int] = [caster]
	var castle := int(spell.get("castle", -1))
	if castle >= 1 and not viewers.has(castle): viewers.append(castle)
	var hero := state.object(int(spell.get("hero", -1)))
	var owner := int(hero.get("owner", -1))
	if owner >= 1 and not viewers.has(owner): viewers.append(owner)
	var code := str(spell.code)
	for player: int in state.players:
		if player < 1 or viewers.has(player): continue
		if code in [ELGlobalSpells.COUNTDOWN, ELGlobalSpells.ETHER_CALM] or \
			((ELGlobalSpells.FRIENDLY_SHIELDS.has(code) or ELGlobalSpells.FRIENDLY_REGEN.has(code)) and ELGlobalSpells._allied(state, caster, player)):
			viewers.append(player)
	return viewers

static func finish(state: ELAdventureSession, report: Dictionary) -> void:
	state.event.disconnect(report.listener)
	var remaining := int(state.get_meta(CAPTURES, 1)) - 1
	if remaining > 0: state.set_meta(CAPTURES, remaining)
	else: state.remove_meta(CAPTURES)
	_record(state, int(report.caster), report.spell, report.events, str(report.action))

static func _record(state: ELAdventureSession, caster: int, spell: Dictionary, events: Array, action: String) -> void:
	if caster < 1 or not state.players.has(caster): return
	if action == "effect" and events.is_empty(): return
	var viewers: Array[int] = [caster]
	if action == "cast": viewers = _affected(state, caster, spell)
	for result: Dictionary in events:
		for player: int in result.get("affected", [int(result.get("player", -1))]):
			if player >= 1 and not viewers.has(player): viewers.append(player)
	for viewer: int in viewers:
		if not state.players.has(viewer): continue
		var results := []
		for result: Dictionary in events:
			if int(result.get("player", -1)) < 1: continue
			# An affected player learns only its own part of a world-wide cast.
			if viewer != caster and not result.get("affected", [int(result.get("player", -1))]).has(viewer): continue
			var item := {"kind": str(result.kind), "player": int(result.player), "code": str(result.spell)}
			if result.kind == "castle_spell":
				item.amount = int(result.damage)
				item.paid = bool(result.get("paid", false))
				for key: String in ["incoming", "amplified", "absorbed"]:
					if result.has(key): item[key] = int(result[key])
			elif result.kind == "spell_blast":
				item.success = bool(result.success)
				# A failed attack cannot expose an opponent's unfinished spell.
				if viewer != int(result.player) and not item.success: item.code = ""
			elif result.kind in ["spell_resources", "castle_modifier", "castle_regeneration", "spell_status"]:
				item.amount = int(result.get("amount", 0))
				item.detail = str(result.detail)
			elif result.kind == "spell_hero":
				item.hero = str(result.hero)
				item.face = int(result.face)
				item.detail = str(result.detail)
				item.amount = int(result.get("amount", 0))
			results.append(item)
		if action == "effect" and results.is_empty(): continue
		var record := _entry(state, caster, spell, viewer, action)
		record.results = results
		_append(state, viewer, record)

static func ended(state: ELAdventureSession, caster: int, spell: Dictionary, reason: String) -> void:
	for viewer: int in _affected(state, caster, spell):
		# Old saves start recording with the first observed cast; don't invent
		# its earlier history from an active spell discovered later.
		if entries(state, viewer).is_empty(): continue
		# Other players can observe the effect ending, not the caster's budget.
		_append(state, viewer, _entry(state, caster, spell, viewer, reason if viewer == caster else "ended"))

static func _entry(state: ELAdventureSession, caster: int, spell: Dictionary, viewer: int, action: String) -> Dictionary:
	var hero := state.object(int(spell.get("hero", -1)))
	var castle := int(spell.get("castle", -1))
	# A hostile world's spell may mention its caster's own target internally.
	# The viewer sees only the castle or hero it actually controls.
	if viewer != caster and castle != viewer: castle = -1
	return {"day": state.day, "caster": caster, "code": str(spell.code), "action": action, "castle": castle,
		"hero": str(hero.get("title", hero.get("name", ""))) if not hero.is_empty() and (viewer == caster or int(hero.owner) == viewer) else "", "results": []}

static func _append(state: ELAdventureSession, viewer: int, record: Dictionary) -> void:
	var spells := ELGlobalSpells.data(state, viewer)
	if not spells.has("history"): spells.history = []
	spells.history.append(record)
	state.event.emit({"kind": "global_spell_history", "player": viewer})

## Snapshot names and portraits now: a later death, rename or load must not
## change what the player saw. Failed summons/resurrections have no hero.
static func hero_result(state: ELAdventureSession, player: int, code: String, hero: Dictionary, detail: String, amount := 0) -> void:
	var template := ELAdventureArt.new(state.map).portrait_row(hero)
	outcome(state, "spell_hero", player, code, {"hero": str(hero.get("title", hero.get("name", ""))), "face": int(hero.get("face", template.get("Face", 0))), "detail": detail, "amount": amount})

## Record actual wallet changes, including saturation at the resource limit.
static func resources(state: ELAdventureSession, player: int, code: String, delta: Dictionary) -> void:
	var before: Dictionary = state.players[player].resources.duplicate()
	state.change_resources(player, delta)
	for kind: String in delta:
		var amount := int(state.players[player].resources.get(kind, 0)) - int(before.get(kind, 0))
		if amount != 0: outcome(state, "spell_resources", player, code, {"detail": kind, "amount": amount})

## Castle spells can also react to an ordinary hero assault. During a spell's
## own resolution its damage card already carries this breakdown.
static func castle_modifiers(state: ELAdventureSession, player: int, incoming: int) -> void:
	if capturing(state) or incoming <= 0: return
	var hit := incoming
	for entry: Dictionary in ELGlobalSpells.acting_on(state, player):
		if entry.spell.code != ELGlobalSpells.EROSION: continue
		var extra := hit * 3 / 2 - hit
		hit += extra
		if extra > 0: effect(state, int(entry.owner), entry.spell, [{"kind": "castle_modifier", "player": player, "spell": entry.spell.code, "detail": "amplified", "amount": extra}])
		break
	for owner: int in state.players:
		for spell: Dictionary in state.players[owner].get("global_spells", {}).get("active", []):
			var strength := 0
			if ELGlobalSpells.SHIELDS.has(spell.code) and int(spell.castle) == player: strength = int(ELGlobalSpells.SHIELDS[spell.code])
			elif ELGlobalSpells.FRIENDLY_SHIELDS.has(spell.code) and (owner == player or ELGlobalSpells._allied(state, owner, player)): strength = int(ELGlobalSpells.FRIENDLY_SHIELDS[spell.code])
			var blocked := mini(hit, strength)
			hit -= blocked
			if blocked > 0: effect(state, owner, spell, [{"kind": "castle_modifier", "player": player, "spell": spell.code, "detail": "absorbed", "amount": blocked}])

## Only the extra energy that fits in the castle is credited to a boost.
## A full castle produces no misleading healing entry or daily history spam.
static func regeneration(state: ELAdventureSession, player: int, base: int, missing: int) -> void:
	if base <= 0 or missing <= 0: return
	var boosts := []
	var decay := {}
	for owner: int in state.players:
		for spell: Dictionary in state.players[owner].get("global_spells", {}).get("active", []):
			if spell.code == ELGlobalSpells.DECAY and int(spell.castle) == player and decay.is_empty(): decay = {"owner": owner, "spell": spell}
			if ELGlobalSpells.REGEN_BOOSTS.has(spell.code) and int(spell.castle) == player: boosts.append({"owner": owner, "spell": spell, "factor": ELGlobalSpells.REGEN_BOOSTS[spell.code]})
			elif ELGlobalSpells.FRIENDLY_REGEN.has(spell.code) and (owner == player or ELGlobalSpells._allied(state, owner, player)): boosts.append({"owner": owner, "spell": spell, "factor": ELGlobalSpells.FRIENDLY_REGEN[spell.code]})
	var amount := base
	for boost: Dictionary in boosts:
		var next := ceili(float(amount * int(boost.factor[0])) / int(boost.factor[1]))
		var extra := mini(missing, next) - mini(missing, amount)
		if extra > 0 and decay.is_empty(): effect(state, int(boost.owner), boost.spell, [{"kind": "castle_regeneration", "player": player, "spell": boost.spell.code, "detail": "restored", "amount": extra}])
		amount = next
	if not decay.is_empty(): effect(state, int(decay.owner), decay.spell, [{"kind": "castle_regeneration", "player": player, "spell": decay.spell.code, "detail": "blocked", "amount": mini(missing, amount)}])

static func restore(profile: ELProfile, data: Dictionary) -> String:
	var history: Variant = data.get("history", [])
	if not history is Array or history.size() > 100000: return "Invalid saved global spell history."
	var day := 0
	for entry: Variant in history:
		if not entry is Dictionary: return "Invalid saved global spell history."
		var astronomical: bool = entry.get("action") == "astronomical"
		if not ELLuaSave._integer(entry.get("day"), day, 1000000) or not ELLuaSave._integer(entry.get("caster"), 0 if astronomical else 1, 32) or not ELLuaSave._integer(entry.get("castle"), -1, 32): return "Invalid saved global spell history."
		if astronomical:
			if profile.id != "el1" or entry.caster != 0 or entry.castle != -1 or entry.get("hero") != "" or entry.get("results") != [] or not entry.get("code") is String or (entry.code != "" and entry.code not in ELAstronomicalEvents.CODES): return "Invalid saved astronomical history."
			if not ELLuaSave._integer(entry.get("week"), 2, 142858) or int(entry.week) != (int(entry.day) - 1) / 7 + 1: return "Invalid saved astronomical history."
			entry.week = int(entry.week)
		elif ELGlobalSpells.row(profile, str(entry.get("code", ""))).is_empty() or entry.get("action") not in ["cast", "effect", "dismissed", "upkeep", "ended"]: return "Invalid saved global spell history."
		if not entry.get("hero") is String or entry.hero.length() > 1024 or not entry.get("results") is Array or entry.results.size() > 1000: return "Invalid saved global spell history."
		for result: Variant in entry.results:
			if not result is Dictionary or result.get("kind") not in RESULTS or not ELLuaSave._integer(result.get("player"), 1, 32) or not result.get("code") is String: return "Invalid saved global spell history."
			if not str(result.code).is_empty() and ELGlobalSpells.row(profile, str(result.code)).is_empty(): return "Invalid saved global spell history."
			if result.kind == "castle_spell" and (not ELLuaSave._integer(result.get("amount"), -1000000, 1000000) or not result.get("paid") is bool): return "Invalid saved global spell history."
			if result.kind == "spell_blast" and not result.get("success") is bool: return "Invalid saved global spell history."
			for key: String in ["incoming", "amplified", "absorbed"]:
				if not result.has(key): continue
				if not ELLuaSave._integer(result[key], 0, 1000000): return "Invalid saved global spell history."
				result[key] = int(result[key])
			if result.kind in ["spell_resources", "spell_hero", "castle_modifier", "castle_regeneration", "spell_status"]:
				if not ELLuaSave._integer(result.get("amount"), -ELResources.MAX_AMOUNT, ELResources.MAX_AMOUNT): return "Invalid saved global spell history."
				result.amount = int(result.amount)
				var allowed: Array = ELResources.ORIGINAL if result.kind == "spell_resources" else HERO_RESULTS if result.kind == "spell_hero" else ["amplified", "absorbed", "bonus"] if result.kind == "castle_modifier" else ["restored", "blocked"] if result.kind == "castle_regeneration" else STATUSES
				if result.get("detail") not in allowed: return "Invalid saved global spell history."
			if result.kind == "spell_hero":
				if not result.get("hero") is String or result.hero.length() > 1024 or not ELLuaSave._integer(result.get("face"), 0, 10000): return "Invalid saved global spell history."
				result.face = int(result.face)
			result.player = int(result.player)
			if result.kind == "castle_spell": result.amount = int(result.amount)
		day = int(entry.day)
		# JSON represents all numbers as floats; restore the recorded integer
		# fields just as the rest of the campaign state does.
		entry.day = day
		entry.caster = int(entry.caster)
		entry.castle = int(entry.castle)
	data.history = history
	return ""
