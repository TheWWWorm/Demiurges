class_name ELExpeditionPastSelf
extends RefCounted
## Rules 17: whoever beats an act's guardian leaves themselves behind, as they
## were at that moment: the book, its inscriptions, the champion, the relics,
## the prepared powers and what they carried. On a later road that hero may
## hold the same act's gate. Only the latest of each act is kept, and they
## come once: beaten, the new victor takes their place; victorious, they are
## the enemy who ended the journey (ELExpeditionLegacy).

const ID := "former self"
## Every second gate is held by somebody who came through it before: of
## ONE_IN gates, so many by another player's hero (rivals.gd) and so many by a
## former self. Where one of them is missing, the other comes.
const ONE_IN := 10
const GUESTS := 3
const SELVES := 2
## What an opponent of this kind has beyond the usual fields.
const KEYS: Array[String] = ["book", "relics", "powers", "opening", "keepsake", "field", "charges", "player"]

static func make(run: ELExpeditionRun) -> Dictionary:
	var hero := run.hero_details()
	var marks := {}
	for card: String in run.engravings:
		if card in run.deck: marks[card] = run.engravings[card].duplicate()
	var foe := {"id": ID, "title": "-", "faction": str(hero.faction), "hero": str(hero.hero), "shape": "", "kind": "hero",
		"cards": run.deck.duplicate(), "skills": hero.skills.duplicate(), "specialization": str(hero.specialization),
		"arena": ("White" if run.act >= ELExpeditionRun.ACTS else str(hero.faction)) + ".001", "level": int(hero.level), "health": run.max_health,
		"book": str(run.preset.id), "relics": run.relics.duplicate(), "powers": run.active_powers(),
		"opening": "" if run.opening_suppressed else run.opening_spell, "keepsake": run.keepsake_artifact, "field": run.field_artifact, "charges": run.field_charges, "player": ""}
	if not marks.is_empty(): foe.marks = marks
	if not run.champion.is_empty() and run.champion.card in run.deck:
		foe.champion = {"card": run.champion.card, "power": int(run.champion.power), "toughness": int(run.champion.toughness), "flags": run.champion.flags.duplicate()}
	return {"id": "%d-%d-%d" % [run.begun, run.seed_value, run.act], "act": run.act, "foe": foe, "account": ELExpeditionWitness.account(run)}

static func is_one(foe: Dictionary) -> bool: return str(foe.get("id", "")) == ID

## Who may hold the act's gate on this road, the likelier first: "guests" and
## "selves", or nobody.
static func comers(run_seed: int, act: int) -> Array[String]:
	var random := RandomNumberGenerator.new()
	random.seed = (run_seed ^ 0x5e1f17) + act * 7919
	var roll := random.randi_range(0, ONE_IN - 1)
	if roll < GUESTS: return ["guests", "selves"]
	if roll < GUESTS + SELVES: return ["selves", "guests"]
	return []

## The player's name and nothing more: whose hero it is, is for the player to see.
static func title(profile: ELProfile, foe: Dictionary) -> String:
	var name := str(foe.get("player", ""))
	if name.is_empty(): name = ELExpeditionRivals.saved_name()
	return name if not name.is_empty() else str(ELDuelPresets.find(ELExpeditionRun.books(profile), str(foe.get("book", ""))).get("name", ""))

static func book_name(profile: ELProfile, foe: Dictionary) -> String:
	return ELExpeditionBooks.full_name(profile, ELDuelPresets.find(ELExpeditionRun.books(profile), str(foe.book)))

static func hint(profile: ELProfile, foe: Dictionary) -> String:
	return ELExpeditionContent.text(profile, "A hero who once beat this act's guardian (%s). They come as they were then, with their own deck, relics and inscriptions.",
		"Герой, который уже побеждал стража этого акта (%s). Он выходит на бой таким, каким был тогда, со своей колодой, реликвиями и надписями.") % book_name(profile, foe)

## The one who comes, told in today's language.
static func arrive(profile: ELProfile, foe: Dictionary) -> Dictionary:
	var result := foe.duplicate(true)
	if is_one(result):
		result.title = title(profile, result)
	return result

static func checked(profile: ELProfile, saved: Variant, act: int) -> Dictionary:
	if saved is not Dictionary: return {}
	var raw: Dictionary = ELMatchSave._integers(saved)
	if raw.get("id") is not String or not ELLuaSave._integer(raw.get("act"), act, act) or raw.get("foe") is not Dictionary: return {}
	return raw if is_one(raw.foe) and ELExpeditionLegacy._valid_foe(profile, raw.foe) else {}

## The fields of KEYS and the book itself; the rest is every opponent's.
static func valid(profile: ELProfile, foe: Dictionary) -> bool:
	for key: String in ["book", "opening", "keepsake", "field", "player"]:
		if foe.get(key) is not String: return false
	if not foe.player.is_empty() and ELExpeditionRivals.clean_name(foe.player) != foe.player: return false
	if ELDuelPresets.find(ELExpeditionRun.books(profile), foe.book).is_empty() or foe.cards.size() > ELExpeditionRun.MAX_DECK: return false
	if not foe.opening.is_empty() and foe.opening not in foe.cards: return false
	for card: String in foe.cards:
		if not ELExpeditionThemes.usable(profile, card): return false
	if foe.get("relics") is not Array or foe.get("powers") is not Array: return false
	for id: Variant in foe.relics:
		if id is not String or not ELExpeditionContent.RELICS.has(id) or foe.relics.count(id) > 1: return false
	for id: Variant in foe.powers:
		if id is not String or ELExpeditionAttunements.find(profile, id).is_empty() or foe.powers.count(id) > 1: return false
	if not foe.keepsake.is_empty() and (foe.keepsake not in ELExpeditionRun.EXPEDITION_ARTIFACTS or ELDuel.artifact_entry(profile, {"name": foe.keepsake, "charges": 1}).is_empty()): return false
	if not ELLuaSave._integer(foe.get("charges"), 0, ELExpeditionArtifacts.CAPACITY): return false
	return foe.field.is_empty() or not ELExpeditionArtifacts.battle_entry(profile, foe.field, foe.charges).is_empty()

static func _relics(foe: Dictionary) -> Array[String]:
	var result: Array[String] = []
	result.assign(foe.get("relics", []))
	return result

static func _book(foe: Dictionary) -> Array[String]:
	var result: Array[String] = []
	result.assign(foe.cards)
	return result

static func artifacts(profile: ELProfile, foe: Dictionary) -> Array:
	var result: Array = []
	if not str(foe.get("keepsake", "")).is_empty(): result.append({"name": foe.keepsake, "charges": 1})
	if not str(foe.get("field", "")).is_empty(): result.append(ELExpeditionArtifacts.battle_entry(profile, foe.field, foe.charges))
	return result

## What the relics do that a duel's boons cannot tell, and the powers in play:
## the same as ELExpeditionRun.build_battle gives the hero.
static func equip(duel: ELDuel, foe: Dictionary, rules := ELExpeditionRun.SAVE_VERSION) -> void:
	var hero: Dictionary = duel.heroes[1]
	var charges := ELExpeditionBuilds.extra_charges(_book(foe), _relics(foe), rules)
	for index in hero.spell_uses.size(): hero.spell_uses[index] += charges
	if "ether_pump" in foe.relics:
		hero.channels += 1
		if duel.attacker == 1: hero.mana += 1
	for id: String in foe.powers:
		var card := str(ELExpeditionAttunements.find(duel.profile, id).get("card", ""))
		if not card.is_empty(): duel._enchant(card, 1, 1, ELCatalog.rule(duel.profile, card))

## Their boons, before they are turned to the other side of the field. Alike
## effects of several pages go together, so that the lookahead sees them all.
static func boons(profile: ELProfile, foe: Dictionary) -> Dictionary:
	var deck := _book(foe)
	var relics := _relics(foe)
	var rows: Array = []
	for row: Dictionary in ELExpeditionBuilds.answers(str(foe.faction), deck, relics, foe.get("marks", {})):
		var joined := false
		for other: Dictionary in rows:
			if joined or other.cards.size() >= 4 or row.cards[0] in other.cards: continue
			if [other.on, other.hurts, other.casts] != [row.on, row.hurts, row.casts]: continue
			other.cards.append(row.cards[0])
			joined = true
		if not joined: rows.append(row)
	return {"potency": ELExpeditionBuilds.potency(profile, deck, relics), "armies": ELExpeditionBuilds.armies(profile, deck, relics, foe.get("champion", {})), "answers": rows}

## What they bring besides the book, for the scout.
static func lines(profile: ELProfile, foe: Dictionary) -> Array[String]:
	var result: Array[String] = []
	var might := ELExpeditionBuilds.potency(profile, _book(foe), _relics(foe))
	if might > 0: result.append(ELExpeditionContent.text(profile, "Spell potency: +%d", "Сила заклинаний: +%d") % might)
	var names: PackedStringArray = []
	for id: String in foe.relics: names.append(str(ELExpeditionContent.relic(profile, id, true, true).title))
	if not names.is_empty(): result.append(ELExpeditionContent.text(profile, "Relics: %s", "Реликвии: %s") % ", ".join(names))
	names.clear()
	for id: String in foe.powers: names.append(str(ELExpeditionAttunements.find(profile, id).title))
	if not names.is_empty(): result.append(ELExpeditionContent.text(profile, "Powers: %s", "Силы: %s") % ", ".join(names))
	names.clear()
	for item: Dictionary in artifacts(profile, foe): names.append(_artifact_name(profile, item))
	if not names.is_empty(): result.append(ELExpeditionContent.text(profile, "Artifacts: %s", "Артефакты: %s") % ", ".join(names))
	return result

static func _artifact_name(profile: ELProfile, item: Dictionary) -> String:
	if item.has("custom"): return str(ELExpeditionArtifacts.find(profile, str(item.name).trim_prefix(ELExpeditionArtifacts.NAME_PREFIX)).title)
	return ELEncyclopaedia.name(profile, str(ELDuel.artifact_entry(profile, item).spell))
