class_name ELExpeditionPresenter
extends Control
## What the Expedition says about a run, apart from how it is laid out: the
## readings of a spellbook, what a change would do to it, the wording of
## rooms, artifacts and difficulties. ELExpeditionScreen draws it.

const RANDOM_SEED := -1
const INVALID_SEED := -2
const KIND := {
	"fight": ["Battle", "Бой"], "elite": ["Elite", "Элита"], "event": ["Event", "Событие"],
	"rest": ["Camp", "Привал"], "boss": ["Boss", "Босс"],
	"shop": ["Merchant", "Торговец"], "treasure": ["Treasure", "Сокровища"],
}
const SPELL_KINDS := {"Creature": ["Creature", "Создание"], "Sorcery": ["Sorcery", "Колдовство"], "Enchantment": ["Enchantment", "Чары"]}
const GUARDIAN_HINTS := {
	"m41 - Worm Queen": ["The queen starts with worms on the field. Draft creatures you can summon early.", "Королева начинает бой с червями на поле. Берите создания, которых можно призвать рано."],
	"m13 - Bee Hive Boss": ["The hive fills the air with bees. Bring fliers or spells that can clear several creatures.", "Улей наполняет воздух пчёлами. Возьмите летающих созданий или заклинания против нескольких целей."],
	"m33 - Ogre King": ["His ogres attack without resting, and his spells deal 2 damage to all your creatures. Win before he can pay for the ogres.", "Его людоеды атакуют без отдыха, а заклинания наносят 2 ед. урона всем вашим созданиям. Победите раньше, чем он накопит эфир на людоедов."],
	"m43 - Dragon": ["The dragon costs 9 ether, flies and destroys resting creatures. Until then you are made to discard spells, so play them early.", "Дракон стоит 9 ед. эфира, летает и уничтожает отдыхающих созданий. До его появления вас заставляют сбрасывать заклинания: разыгрывайте их раньше."],
	"m14 - Walking Horror": ["Its abominations regenerate for ether. The Walking Horror deals 3 damage to every creature when it comes and when it goes.", "Его исчадия регенерируют за эфир. Ходячий ужас наносит 3 ед. урона всем созданиям, когда входит в игру и когда выходит из неё."],
	"m42 - Gargantuan Fingus": ["Its fingus cannot attack, but their spores damage creatures and heroes. Kill the Gargantuan Fingus first: it strengthens the others.", "Его фингусы не атакуют, но их споры ранят созданий и героев. Первым убейте Фингуса-патриарха: он усиливает остальных."],
	"m23 - Mother Tick": ["The mother starts with ticks on the field. Keep cheap spells to answer them.", "Матка начинает бой с клещами на поле. Возьмите недорогие заклинания против них."],
	"m24 - Red Dragon": ["Prepare for flying dragons and spells that take control of creatures.", "Приготовьтесь к летающим драконам и заклинаниям, перехватывающим контроль над созданиями."],
	"m44 - Blue Dragon": ["Flying dragons and unblockable air elementals come late, and your enchantments are broken. Attack early.", "Летающие драконы и неблокируемые элементали воздуха приходят поздно, а ваши чары будут разбиты. Атакуйте рано."],
	"m52 - Evil Eye Mother": ["Her flying evil eyes destroy creatures with a look, and each one makes the others stronger. Kill them while they are few.", "Её летающие злобоглазы уничтожают созданий взглядом, и каждый усиливает остальных. Убивайте их, пока их мало."],
	"m24 - Cyclop": ["Instead of attacking, a cyclops can deal 3 damage to a creature or to you. Keep a spell for the first one.", "Вместо атаки циклоп может нанести 3 ед. урона созданию или вам. Приберегите заклинание для первого."],
	"m21 - Avatar (last gate)": ["Konnar's orcs strike hard and burn you as they fall. Save removal for his champion, and keep your life high: his fire goes past any wall.", "Орки Коннара бьют сильно и обжигают вас, погибая. Приберегите на его чемпиона заклинание, убивающее созданий, и берегите здоровье: огонь Коннара минует любую стену."],
	"m31 - Avatar (last gate)": ["Mirabell's aviaks come early, fly and bring new spells with them. Bring fliers or spells that hit several small creatures.", "Авиаки Мирабель приходят рано, летают и приносят ей новые заклинания. Возьмите летающих созданий или заклинания, бьющие по нескольким мелким целям."],
	"m41 - Avatar (last gate)": ["The machines of Alpha-100F \"Steel\" are cheap, and their fall costs you too: a hit from the worms, a new worm from the hoppers. Aim for the hero.", "Машины Альфы-100Ф «Сталь» дёшевы, и их гибель вам тоже дорого стоит: черви ранят вас, на месте прыгунов появляются новые черви. Бейте по герою."],
	"m11 - Start Hero (last gate)": ["Eileen's treants regenerate for ether, and bees rise where they fall. Win early, or bring damage that hits the whole field.", "Древни Эйлин регенерируют за эфир, а на месте павших появляются пчёлы. Побеждайте рано или возьмите заклинания, бьющие по всему полю."],
	"m44 - Diamanda (dragons)": ["The Lady of Dragons is the hardest duel of the road. Her Pale Reapers attack the turn they come, and the great dragons of all four colours follow. Keep removal for the Reapers first and the dragons after, and remember that she rises once after death.", "Владычица драконов — самый трудный бой пути. Её Бесцветные Разрушители атакуют сразу, как появятся, а следом приходят великие драконы всех четырёх цветов. Приберегите заклинания сначала на Разрушителей, потом на драконов, и помните: после гибели она один раз возвращается."],
	"m44 - Diamanda": ["The keeper of the Portal answers your enchantments, sorceries and creatures with spells of her own, and rises once after death.", "Хранительница Портала отвечает заклинаниями на ваши чары, колдовство и создания и один раз возвращается после смерти."],
	"m54 - White Lord": ["%s reduces each physical hit by 2 per copy. Remove the enchantment or use non-physical damage.", "%s уменьшает урон каждого физического удара на 2 за каждую копию. Снимите чары или используйте нефизический урон."],
}

var profile: ELProfile
var run: ELExpeditionRun
var _russian := false

func _book_metrics(cards: Array) -> Dictionary:
	var result := {"pages": cards.size(), "creatures": 0, "sorceries": 0, "enchantments": 0,
		"cheap_creatures": 0, "average": 0.0, "curve": [0, 0, 0, 0], "variable": 0,
		"charges": cards.size() * run.charges_per_page(), "copies": {}, "study": 0}
	var total := 0
	var focused: Array = run.study_details().get("cards", [])
	for card: String in cards:
		result.copies[card] = int(result.copies.get(card, 0)) + 1
		var cost := ELEncyclopaedia.cost(profile, card)
		match _spell_class(card):
			"Creature":
				result.creatures += 1
				if cost >= 0 and cost <= 3: result.cheap_creatures += 1
			"Sorcery": result.sorceries += 1
			"Enchantment": result.enchantments += 1
		if card in focused: result.study += 1
		if cost < 0:
			result.variable += 1
			continue
		total += cost
		var bucket := 0 if cost <= 1 else (1 if cost <= 3 else (2 if cost <= 5 else 3))
		result.curve[bucket] += 1
	result.average = float(total) / maxi(1, cards.size() - int(result.variable))
	return result

func _curve_text(stats: Dictionary) -> String:
	var text := _text("Base ether · 0–1: %d  ·  2–3: %d  ·  4–5: %d  ·  6+: %d", "Базовая цена · 0–1: %d  ·  2–3: %d  ·  4–5: %d  ·  6+: %d") % stats.curve
	if int(stats.variable) > 0: text += "  ·  X: %d" % int(stats.variable)
	return text

func _needs_book_summary() -> bool:
	if not run.pending_card.is_empty() or run.pending_reserve >= 0 or not run.pending_craft.is_empty(): return true
	for option: Dictionary in run.choices():
		var id := str(option.id)
		if id.begins_with("remove:") or id.begins_with("shop_remove:"): continue
		if not str(option.get("card", "")).is_empty() or option.has("incoming"): return true
	return false

func _owned_context(card: String) -> String:
	if run.rebalanced():
		var copies := _text("In deck: %d", "В колоде: %d") % run.deck.count(card)
		if run.reserve.count(card) > 0: copies += " · " + _text("In reserve: %d", "В запасе: %d") % run.reserve.count(card)
		return copies
	return _text("Active %d · Reserve %d · Owned %d / 4", "Активных: %d · В резерве: %d · Всего: %d / 4") % [run.deck.count(card), run.reserve.count(card), run.owned_copies(card)]

func _study_context(card: String) -> String:
	var study := run.study_details()
	if run.rebalanced(): return _text("School: %s", "Школа: %s") % str(study.title) if card in study.get("cards", []) else ""
	return _text("Matches %s", "Соответствует школе «%s»") % str(study.title) if card in study.get("cards", []) else ""

func _hero_skill_title(code: String, rank: int) -> String:
	var definition := ELHeroSkills.definition(profile, code, rank)
	var key := str(definition.get("Name", code))
	var title := profile.text(key).strip_edges()
	if not title.is_empty() and title != code and (title != key or not key.begins_with("T_")): return title
	match code:
		"PRVD": return _text("Resources", "Ресурсы")
		"SUPR": return _text("Suppression", "Сглаз")
		"CONC": return _text("Concentration", "Медитация")
	return code

func _detour_hint() -> String:
	return _text("Compass detour: uses this act's one off-path move.", "Обход с компасом: расходует единственный переход без пути в этом акте.")

func _room_hint(kind: String) -> String:
	match kind:
		"shop": return _text("Spend saved gold on spells, relics and services.", "Потратьте накопленное золото на заклинания, реликвии и услуги.")
		"treasure": return _text("Choose a passive relic for this expedition.", "Выберите пассивную реликвию для этой экспедиции.")
		"elite":
			if run != null and run.implements_enabled():
				return _text("A dangerous opponent, gold, and a choice of relic or charged artifact.", "Опасный соперник, золото и выбор: реликвия или заряженный артефакт.")
			if run != null and run.expanded():
				return _text("A dangerous opponent, gold and a relic reward.", "Опасный соперник, золото и реликвия в награду.")
	return ""

func _artifact_choice(option: Dictionary) -> bool:
	return run != null and run.implements_enabled() and str(option.get("artifact_action", "")) in ["project", "claim", "complete", "recharge"]

func _artifact_rules() -> String:
	return _text("No ether or hand card required. Shared artifact limit: %d per duel. Spent charges stay spent between duels.",
		"Не тратит эфир и карту из руки. Общий лимит артефактов за бой: %d. Потраченные заряды не восстанавливаются между боями.") % run.artifact_use_limit()

func _artifact_cast_rules() -> String:
	return _text("Spell traps and Data Attraction still trigger. Spell Translocation does not trigger. Expert Artificer can preserve a charge, but the activation still counts against the shared limit.",
		"Ловушки для заклинаний и Притяжение Данных по-прежнему срабатывают. Транслокация заклинаний не срабатывает. «Эксперт в артефактах» может сохранить заряд, но применение всё равно расходует общий лимит.")

func _ordered_choices() -> Array[Dictionary]:
	var choices := run.choices()
	if run.practiced() and run.phase == "rest" and run.pending_card.is_empty() and run.pending_reserve < 0 and not run.opening_selecting:
		var preparation: Array[Dictionary] = []
		for option: Dictionary in choices:
			if _free_preparation(option): preparation.append(option)
		for option: Dictionary in choices:
			if not _free_preparation(option): preparation.append(option)
		return preparation
	if not run.rebalanced() or run.pending_card.is_empty(): return choices
	var ordered: Array[Dictionary] = []
	# Both ways of keeping an offer appear before the potentially long book.
	for option: Dictionary in choices:
		if option.id == "add": ordered.append(option)
	for option: Dictionary in choices:
		if str(option.get("storage", "")) in ["reserve_add", "reserve_replace"]: ordered.append(option)
	for option: Dictionary in choices:
		if option.id != "add" and str(option.get("storage", "")) not in ["reserve_add", "reserve_replace"]: ordered.append(option)
	return ordered

func _free_preparation(option: Dictionary) -> bool:
	return bool(option.get("opening_toggle", false)) or str(option.id).get_slice(":", 0) in ["swap_select", "prepare_power", "suppress_power"]

func _difficulty_name(value: String) -> String:
	if value != "veteran" and (run == null or run.building()): return ELExpeditionTrials.title(profile, value)
	return _text("Veteran", "Ветеран") if value == "veteran" else _text("Standard", "Обычная")

func _difficulty_description(value: String) -> String:
	if value != "veteran" and (run == null or run.building()): return "\n".join(ELExpeditionTrials.rules(profile, value))
	if value == "veteran":
		return _text("Enemies have 15% more life. Ordinary and elite opponents gain one level, except special encounters. Base victory gold is 15% higher.",
			"У врагов на 15% больше здоровья. Обычные и элитные соперники получают ещё один уровень, кроме особых поединков. Базовая награда золотом за победу выше на 15%.")
	return _text("The standard expedition challenge, with the usual enemies and victory rewards.",
		"Обычная сложность экспедиции: стандартные противники и награды за победы.")

func _change_preview(option: Dictionary) -> Dictionary:
	var active := run.deck.duplicate()
	var stored := run.reserve.duplicate()
	var id := str(option.get("id", ""))
	var storage := str(option.get("storage", ""))
	var outgoing := str(option.get("card", ""))
	var incoming := str(option.get("incoming", run.pending_card))
	var consume := maxi(1, int(option.get("consume", 1)))
	match storage:
		"reserve_select": return {}
		"reserve_add":
			incoming = run.pending_card if not run.pending_card.is_empty() else outgoing
			outgoing = ""
			if incoming.is_empty(): return {}
			stored.append(incoming)
		"reserve_replace":
			var index := int(option.get("reserve_index", -1))
			if index < 0 or index >= stored.size() or incoming.is_empty(): return {}
			outgoing = stored[index]
			stored[index] = incoming
		"reserve_swap":
			var reserve_index := int(option.get("reserve_index", -1))
			var active_index := int(id.get_slice(":", 1))
			if reserve_index < 0 or reserve_index >= stored.size() or active_index < 0 or active_index >= active.size(): return {}
			outgoing = active[active_index]
			incoming = stored[reserve_index]
			active[active_index] = incoming
			stored[reserve_index] = outgoing
		_:
			if id == "add":
				outgoing = ""
				if incoming.is_empty(): return {}
				active.append(incoming)
			elif id.begins_with("replace:"):
				var index := int(id.get_slice(":", 1))
				if index < 0 or index >= active.size() or incoming.is_empty(): return {}
				outgoing = active[index]
				active[index] = incoming
			elif id.get_slice(":", 0) in ["remove", "shop_remove", "purge", "cut_page"]:
				var index := int(id.get_slice(":", 1))
				if index < 0 or index >= active.size(): return {}
				outgoing = active[index]
				incoming = ""
				active.remove_at(index)
				# The clasp can take two copies at once.
				consume = maxi(1, int(option.get("copies", 1)))
				for copy in consume - 1: active.remove_at(active.find(outgoing))
			elif option.has("incoming"):
				if outgoing.is_empty() or incoming.is_empty() or active.count(outgoing) < consume: return {}
				active[active.find(outgoing)] = incoming
				for index in consume - 1: active.remove_at(active.find(outgoing))
			else: return {}
	return {"active": active, "reserve": stored, "outgoing": outgoing, "incoming": incoming,
		"consume": consume, "storage": storage}

func _change_action(option: Dictionary) -> String:
	if _artifact_choice(option):
		match str(option.artifact_action):
			"project": return _text("Take this project", "Взять эту заготовку")
			"claim": return _text("Take this artifact", "Взять этот артефакт")
			"complete": return _text("Finish the artifact", "Собрать артефакт")
			"recharge": return _text("Recharge artifact", "Зарядить артефакт")
	if run.practiced() and str(option.id).begins_with("opening_spell:"):
		return _text("Prepare opening spell", "Подготовить стартовое заклинание")
	if str(option.id).begins_with("engrave:"): return _text("Inscribe this spell", "Нанести надпись")
	if str(option.id).begins_with("champion:"): return _text("Make it the champion", "Сделать чемпионом")
	var storage := str(option.get("storage", ""))
	if storage == "reserve_swap": return _text("Swap spells", "Обменять заклинания")
	if storage == "reserve_replace": return _text("Replace in reserve", "Заменить в запасе")
	if str(option.id).get_slice(":", 0) in ["remove", "shop_remove", "purge", "cut_page"]: return _text("Remove spell", "Удалить заклинание")
	if int(option.get("consume", 1)) > 1: return _text("Combine two copies", "Объединить две копии")
	if str(option.id).begins_with("craft:"): return _text("Rewrite spell", "Переписать заклинание")
	if str(option.id).begins_with("seek:"): return _text("Look for these", "Искать такие")
	return _text("Replace spell", "Заменить заклинание")

func _short_change_text(change: Dictionary, compact: bool) -> String:
	var before := _book_metrics(run.deck)
	var after := _book_metrics(change.active)
	var lines: Array[String] = []
	if change.active == run.deck:
		lines.append(_text("Deck unchanged.", "Боевая колода не изменится."))
	else:
		if before.pages != after.pages:
			lines.append(_text("Spells %d → %d · Charges per duel %d → %d", "Заклинания: %d → %d · Заряды на бой: %d → %d") % [before.pages, after.pages, before.charges, after.charges])
		var counts: Array[String] = []
		for metric: Array in [
			["creatures", _text("Creatures", "Создания")],
			["cheap_creatures", _text("Creatures at 0–3 ether", "Создания за 0–3 эфира")],
			["sorceries", _text("Sorceries", "Колдовство")],
			["enchantments", _text("Enchantments", "Чары")]]:
			if before[metric[0]] != after[metric[0]]: counts.append("%s %d → %d" % [metric[1], before[metric[0]], after[metric[0]]])
		if not counts.is_empty(): lines.append(" · ".join(counts))
		if not is_equal_approx(float(before.average), float(after.average)):
			var precision := "%.2f" if "%.1f" % float(before.average) == "%.1f" % float(after.average) else "%.1f"
			lines.append(_text("Average base ether %s → %s", "Средняя базовая цена: %s → %s") % [precision % float(before.average), precision % float(after.average)])
			if int(before.variable) > 0 or int(after.variable) > 0: lines.append(_text("X costs omitted.", "Цены X не учтены."))
		if lines.is_empty(): lines.append(_text("Deck size and charges stay the same.", "Размер колоды и число зарядов не изменятся."))
	if run.reserve.size() != change.reserve.size():
		lines.append(_text("Reserve %d → %d / 2", "Запас: %d → %d / 2") % [run.reserve.size(), change.reserve.size()])
	if not compact: lines.append_array(_copies_lines(change))
	var opening_change := _opening_change_text(change)
	if not opening_change.is_empty(): lines.append(opening_change)
	return "\n".join(lines)

## How many copies of each touched spell the change leaves.
func _copies_lines(change: Dictionary) -> Array[String]:
	var lines: Array[String] = []
	var affected: Array[String] = []
	for card: String in [str(change.outgoing), str(change.incoming)]:
		if card.is_empty() or card in affected: continue
		affected.append(card)
		var copies: Array[String] = []
		if run.deck.count(card) != change.active.count(card): copies.append(_text("in deck %d → %d", "в колоде %d → %d") % [run.deck.count(card), change.active.count(card)])
		if run.reserve.count(card) != change.reserve.count(card): copies.append(_text("in reserve %d → %d", "в запасе %d → %d") % [run.reserve.count(card), change.reserve.count(card)])
		if not copies.is_empty(): lines.append(ELEncyclopaedia.name(profile, card) + " · " + " · ".join(copies))
	return lines

func _opening_change_text(change: Dictionary) -> String:
	if not run.practiced() or run.opening_spell.is_empty(): return ""
	if run.opening_spell not in [str(change.outgoing), str(change.incoming)]: return ""
	var before := run.opening_details()
	var after := run.opening_details_for(change.active, change.reserve)
	var title := ELEncyclopaedia.name(profile, run.opening_spell)
	if after.is_empty():
		return _text("Opening hand: %s → no prepared spell.", "Стартовая рука: %s → без подготовленного заклинания.") % title
	if not bool(after.active):
		var line := _text("Opening spell · %s: %s", "Стартовое заклинание · %s: %s") % [title, str(after.status)]
		var reason := str(after.get("reason", ""))
		if not reason.is_empty(): line += "\n" + reason
		return line
	if not bool(before.get("active", false)):
		return _text("%s returns to your opening hand.", "%s снова будет в стартовой руке.") % title
	if str(change.outgoing) == run.opening_spell:
		return _text("Opening spell stays prepared: %s.", "Стартовое заклинание остаётся подготовленным: %s.") % title
	return ""

func _change_text(change: Dictionary, compact: bool) -> String:
	if run.rebalanced(): return _short_change_text(change, compact)
	var before := _book_metrics(run.deck)
	var after := _book_metrics(change.active)
	var lines: Array[String] = []
	if change.active == run.deck:
		lines.append(_text("Active deck and combat charges stay unchanged.", "Активная колода и боевые заряды не меняются."))
	else:
		lines.append(_text("Active cards %d → %d · Charges per duel %d → %d", "Активные карты: %d → %d · Заряды на бой: %d → %d") % [before.pages, after.pages, before.charges, after.charges])
		lines.append(_text("Creatures %d → %d · Creatures at 0–3 ether %d → %d", "Создания: %d → %d · Создания за 0–3 эфира: %d → %d") % [before.creatures, after.creatures, before.cheap_creatures, after.cheap_creatures])
		if not compact:
			lines.append(_text("Sorceries %d → %d · Enchantments %d → %d", "Колдовство: %d → %d · Чары: %d → %d") % [before.sorceries, after.sorceries, before.enchantments, after.enchantments])
		lines.append(_text("Average base ether %.1f → %.1f", "Средняя базовая цена: %.1f → %.1f") % [before.average, after.average])
		if int(before.variable) > 0 or int(after.variable) > 0: lines.append(_text("Variable X costs are omitted from the average.", "Переменные цены X не учитываются в среднем."))
	if change.reserve != run.reserve:
		lines.append(_text("Reserve cards %d → %d / 2", "Карты резерва: %d → %d / 2") % [run.reserve.size(), change.reserve.size()])
	if not compact:
		var affected: Array[String] = []
		for card: String in [str(change.outgoing), str(change.incoming)]:
			if card.is_empty() or card in affected: continue
			affected.append(card)
			lines.append(_text("%s · Active %d → %d · Reserve %d → %d", "%s · Активных: %d → %d · В резерве: %d → %d") % [ELEncyclopaedia.name(profile, card), run.deck.count(card), change.active.count(card), run.reserve.count(card), change.reserve.count(card)])
	return "\n".join(lines)

func _average_ether(delta := 0) -> float:
	var total := delta
	for card: String in run.deck: total += ELEncyclopaedia.cost(profile, card)
	return float(total) / maxi(1, run.deck.size())

func _spell_class(card: String) -> String:
	return str(profile.table("CombatSpells").get(card, {}).get("Class", ""))

func _spell_stats(card: String) -> String:
	var spell_class := _spell_class(card)
	var kind: Array = SPELL_KINDS.get(spell_class, ["Spell", "Заклинание"])
	var strength := ELEncyclopaedia.strength(profile, card)
	var line := "%s · %s" % [kind[int(_russian)], _text("%d ether", "%d ед. эфира") % ELEncyclopaedia.cost(profile, card)]
	if not strength.is_empty(): line += " · " + strength
	return line

func _ether_text(card: String) -> String:
	var cost := ELEncyclopaedia.cost(profile, card)
	return _text("X ether", "X эф.") if cost < 0 else _text("%d ether", "%d эф.") % cost

func _guardian_brief() -> String:
	var boss := run.guardian()
	var title := str(boss.get("title", _text("Act guardian", "Страж акта")))
	var hint := _guardian_hint(boss)
	return title if hint.is_empty() else title + "\n" + hint

func _guardian_hint(opponent: Dictionary) -> String:
	if ELExpeditionPastSelf.is_one(opponent): return ELExpeditionPastSelf.hint(profile, opponent)
	var hint: Array = GUARDIAN_HINTS.get(opponent.get("id", ""), [])
	if hint.is_empty(): return ""
	var detail := str(hint[int(_russian)])
	if opponent.get("id") == "m54 - White Lord": detail = detail % ELEncyclopaedia.name(profile, "STSK")
	return detail

static func _read_seed(value: String) -> int:
	var digits := value.strip_edges()
	if digits.is_empty(): return RANDOM_SEED
	if digits.length() > 10 or not digits.is_valid_int(): return INVALID_SEED
	var number := digits.to_int()
	return number if number >= 0 and number <= 0xffffffff else INVALID_SEED

func _text(en: String, ru: String) -> String:
	return ru if _russian else en
