class_name ELAstronomicalEvents
extends RefCounted
## Optional restoration of EL1's CombatEvents descriptions. The original has
## no working selector: the seven-day schedule and the missing effects are
## remake rules. Its old prepared-battle artifact signs remain compatible.
const CODES := ["CSI1", "CSI2", "CSR1", "CSR2", "SSI1", "SSI2", "SSR1", "SSR2", "ESI1", "ESI2", "ESR1", "ESR2", "ARUE", "ARUL", "GAPI", "GAPR", "ADMN", "CRDS", "CRRG", "ENDS"]
const COSTS := {"CSI1": ["Creature", 1], "CSI2": ["Creature", 2], "CSR1": ["Creature", -1], "CSR2": ["Creature", -2],
	"SSI1": ["Sorcery", 1], "SSI2": ["Sorcery", 2], "SSR1": ["Sorcery", -1], "SSR2": ["Sorcery", -2],
	"ESI1": ["Enchantment", 1], "ESI2": ["Enchantment", 2], "ESR1": ["Enchantment", -1], "ESR2": ["Enchantment", -2]}
const HELP := "Events cut from the original, restored for solo Etherlords I adventures. Heroes III frequency: 25% each week, 50% at the start of a later four-week month; the first week is quiet. Events last seven days and affect both sides in all battles. Announcements explain the effect. Saved with the game; existing battles keep their own rules. On by default."
const WEEK_CHANCE := 25
const TRIGGER_CHANCE := 15
const MONTH_CHANCE := 50 # Heroes III: 40% growth + 10% plague, not two independent rolls.

static func enabled(state: ELAdventureSession) -> bool:
	return state != null and state.map.profile.id == "el1" and not state.tutorial and bool(state.astronomy.get("enabled", false))

static func configure(state: ELAdventureSession, on: bool) -> void:
	if state == null or state.map.profile.id != "el1" or state.tutorial: return
	if state.astronomy.is_empty():
		state.astronomy = {"enabled": false, "seed": state.seed_value & 0xffffffff, "week": 0, "code": "", "announced": 0}
	state.astronomy.enabled = on
	new_day(state)

static func new_day(state: ELAdventureSession) -> void:
	if not enabled(state): return
	var week := (maxi(1, state.day) - 1) / 7 + 1
	if int(state.astronomy.week) == week: return
	# A private generator: neither selecting an event nor disabling the option
	# spends a script, strategic-AI, loot or battle roll.
	var random := RandomNumberGenerator.new()
	random.seed = (int(state.astronomy.seed) ^ state.map.id.hash()) + week * 104729
	state.astronomy.week = week
	state.astronomy.code = choose(week, random.randi_range(0, 99), random.randi_range(0, CODES.size() - 1))
	if week == 1: state.astronomy.announced = 1
	else: ELGlobalSpellHistory.astronomical(state, week, str(state.astronomy.code))

## The original H3 calendar, as implemented by VCMI's NewTurnProcessor and
## gameConfig.json: first week normal; 25% ordinary weeks, 40% + 10% at the
## beginning of later 28-day months. Only the frequency is borrowed.
static func choose(week: int, roll: int, event_index: int) -> String:
	if week <= 1 or roll >= (MONTH_CHANCE if (week - 1) % 4 == 0 else WEEK_CHANCE): return ""
	return CODES[posmod(event_index, CODES.size())]

static func battle_options(state: ELAdventureSession, options: Dictionary) -> void:
	if not enabled(state) or not state.astronomy.get("code", "") in CODES: return
	options.combat_event = state.astronomy.code
	options.astronomical_events = true

static func pending(state: ELAdventureSession) -> bool:
	return enabled(state) and int(state.astronomy.get("announced", 0)) < int(state.astronomy.get("week", 0))

static func acknowledge(state: ELAdventureSession, week: int) -> void:
	if week == int(state.astronomy.get("week", 0)): state.astronomy.announced = week

static func description(profile: ELProfile, code: String) -> String:
	if code.is_empty(): return ELRemakeText.t("No astronomical event this week. Battles follow their normal rules.", profile)
	var key := str(profile.table("CombatEvents").get(code, {}).get("Description", "Ce" + code))
	var text := profile.text(key)
	var detail := ""
	match code:
		"ADMN": detail = "At the start of each hero's turn: a 15% chance to gain one permanent ether channel."
		"CRDS": detail = "At the start of each hero's turn: a 15% chance to destroy one of that hero's creatures. Normal protection and regeneration apply."
		"CRRG": detail = "At the start of each hero's turn: a 15% chance to return one random creature from that hero's graveyard, if their army has room."
		"ENDS": detail = "At the start of each hero's turn: a 15% chance to dispel one random eligible enchantment on either side. Dispel protection still applies."
		"GAPR": detail = "The interval cannot fall below zero rounds."
	if not detail.is_empty(): text += "\n\n" + ELRemakeText.t(detail, profile)
	return text

## This week's announcement while events are on; empty otherwise.
static func current_text(state: ELAdventureSession) -> String:
	if not enabled(state) or int(state.astronomy.get("week", 0)) < 1: return ""
	return announcement(state)

static func announcement(state: ELAdventureSession) -> String:
	return week_text(state.map.profile, int(state.astronomy.get("week", 0)), str(state.astronomy.code))

static func week_text(profile: ELProfile, week: int, code: String) -> String:
	var title := "Week %d: astronomical event" if not code.is_empty() else "Week %d: quiet skies"
	return ELRemakeText.t(title, profile) % week + "\n\n" + week_description(profile, week, code)

static func week_description(profile: ELProfile, week: int, code: String) -> String:
	return description(profile, code) + "\n\n" \
		+ ELRemakeText.t("Week %d, days 1–7 (adventure days %d–%d). The same conditions apply to both sides in every battle.", profile) % [week, (week - 1) * 7 + 1, week * 7]

static func valid(raw: Variant, edition: String, day: int) -> bool:
	if not raw is Dictionary: return false
	if raw.is_empty(): return true # Old saves stay off until explicitly enabled.
	if edition != "el1" or not raw.get("enabled") is bool or not ELLuaSave._integer(raw.get("seed"), 0, 0xffffffff): return false
	if not ELLuaSave._integer(raw.get("week"), 0, (maxi(1, day) - 1) / 7 + 1) or not ELLuaSave._integer(raw.get("announced"), 0, int(raw.week)): return false
	return (raw.week == 0 and raw.get("code") == "" and not raw.enabled) or (raw.week > 0 and (raw.get("code") == "" or raw.get("code") in CODES))

static func valid_battle(edition: String, options: Dictionary) -> bool:
	var code: Variant = options.get("combat_event", "")
	return code is String and (code.is_empty() or (edition == "el1" and code in CODES)) \
		and options.get("astronomical_events", false) is bool \
		and (not options.get("astronomical_events", false) or (edition == "el1" and code in CODES))

static func cost(code: String, spell_class: String, base: int) -> int:
	var effect: Array = COSTS.get(code, [])
	if effect.is_empty() or spell_class != effect[0]: return base
	return maxi(1, base + int(effect[1])) if int(effect[1]) < 0 else base + int(effect[1])

static func turn_start(duel: ELDuel) -> void:
	if duel.profile.id != "el1" or not duel.setup.get("astronomical_events", false): return
	var code := str(duel.setup.get("combat_event", ""))
	var side := duel.attacker
	var hero: Dictionary = duel.heroes[side]
	var candidates: Array = []
	match code:
		"ADMN": candidates.append(side)
		"CRDS":
			for creature: Dictionary in duel.army(side):
				if not duel.in_plane(int(creature.id)): candidates.append(int(creature.id))
		"CRRG":
			if duel.army(side).size() < 10:
				for i in hero.grave.size():
					if duel.profile.table("CombatCreatures").has(hero.grave[i]): candidates.append(i)
		"ENDS":
			for holder: int in [0, 1] + duel.creatures.keys():
				for enchantment: Dictionary in duel.entity(holder).get("enchantments", []):
					if duel.dispellable(holder, enchantment, true): candidates.append([holder, int(enchantment.id)])
	if candidates.is_empty() or duel.random_index(100) >= TRIGGER_CHANCE: return
	var chosen: Variant = candidates[0] if code == "ADMN" else candidates[duel.random_index(candidates.size())]
	var target := int(chosen[0]) if code == "ENDS" else side if code == "CRRG" else int(chosen)
	duel._emit({"kind": "astronomical_effect", "code": code, "side": side, "target": target, "round": duel.round_number})
	var result := {"kind": "astronomical_result", "code": code, "side": side, "target": target}
	match code:
		"ADMN":
			hero.channels += 1
			result.amount = 1
		"CRDS":
			duel._destroy(int(chosen))
			result.survived = duel.creatures.has(int(chosen))
		"CRRG":
			var card: String = hero.grave[int(chosen)]
			hero.grave.remove_at(int(chosen))
			result.target = duel.next_id
			result.target_card = card
			duel._revive(side, card)
		"ENDS":
			result.enchantment = str(duel._enchantment_by_id(int(chosen[0]), int(chosen[1])).card)
			duel._dispel(int(chosen[0]), int(chosen[1]))
			result.success = duel._enchantment_by_id(int(chosen[0]), int(chosen[1])).is_empty()
	duel._emit(result)
