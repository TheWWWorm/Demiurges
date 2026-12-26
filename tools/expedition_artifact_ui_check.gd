extends "expedition_power_ui_check.gd"
## Focused v15 UI checks with actual run choices and synthetic tables.
## No original assets or player's checkpoints are used.
## godot --headless --path game --script ../tools/expedition_artifact_ui_check.gd

const ARTIFACT_FOLDER := "user://expedition_artifact_ui_check"
const ARTIFACT_NAMES := {
	"MNDP": ["Ether Drop", "Капля Эфира", "Green", 1, "Cantrip"],
	"UNSM": ["Unsummon", "Развоплощение", "Blue", 1, "Rare"],
	"REPR": ["Repair", "Ремонт", "Black", 1, "Common"],
	"PRFY": ["Purify", "Очистка", "Black", 2, "Common"],
	"ENLH": ["Enlightenment", "Просвещение", "Green", 3, "Unique"],
	"ASLT": ["Assault", "Штурм", "Green", 4, "Unique"],
}
var artifact_sections := 0

func _run() -> void:
	root.size = Vector2i(1280, 720)
	root.content_scale_size = Vector2i.ZERO
	var profile := Fixture.profile_at(ARTIFACT_FOLDER)
	check(profile != null, "Synthetic artifact UI profile is available")
	if profile == null:
		_finish()
		return
	_add_power_metadata(profile)
	for language: String in ["en", "ru"]:
		_add_artifact_metadata(profile, language)
		OS.set_environment("DEMIURGES_LANGUAGE", language)
		ELRemakeText.use(profile)
		check(ELExpeditionArtifacts.available(profile).size() == 6, language + ": all six original artifact recipes are supported")
		var screen := ELExpeditionScreen.new()
		root.add_child(screen)
		screen.build(profile)
		screen.choice_made.connect(func(id: String): captured.append(id))
		await _constructor_checks(screen, profile, language)
		await _artifact_camp_checks(screen, profile, language)
		await _artifact_merchant_checks(screen, profile, language)
		await _artifact_haven_checks(screen, profile, language)
		await _artifact_reliquary_checks(screen, profile, language)
		await _artifact_elite_checks(screen, profile, language)
		await _artifact_legacy_checks(screen, profile, language)
		screen.queue_free()
		await _frames()
		languages_completed += 1
	OS.unset_environment("DEMIURGES_LANGUAGE")
	ELRemakeText.release()
	Fixture.clean(ARTIFACT_FOLDER)
	_finish()

func _add_artifact_metadata(profile: ELProfile, language: String) -> void:
	for code: String in ARTIFACT_NAMES:
		var row: Array = ARTIFACT_NAMES[code]
		var key := "ArtifactFixture" + code
		profile.tables.CombatSpells[code] = {"Class": "Sorcery", "Color": row[2], "Cost": row[3],
			"Rarity": row[4], "Use": "+", "UseIn": "Attack", "Name": key}
		profile.texts[key] = row[int(language == "ru")]
	for rank in 3:
		profile.tables.HeroesSkills["ARTF" + str(rank + 1)] = {"Code": "ARTF", "Level": rank + 1,
			"Name": "ArtifactFixtureSkill", "Description": "ArtifactFixtureSkillRule", "Duel": "True"}
	profile.texts.ArtifactFixtureSkill = "Искусность" if language == "ru" else "Artificer"
	profile.texts.ArtifactFixtureSkillRule = "Общий лимит применений артефактов." if language == "ru" else "Shared artifact use allowance."

func _artifact_event(profile: ELProfile, event_index: int) -> ELExpeditionRun:
	for offset in 80:
		var run := _new(profile, 15000 + offset, 15)
		if run == null: continue
		for chapter in 3:
			if _enter_kind(run, "event", event_index): return run
			if chapter == 2 or not _enter_kind(run, "boss") or not _win(run) or not _settle_room(run): break
	return null

func _artifact_haven(profile: ELProfile) -> ELExpeditionRun:
	var run := _new(profile, 15102, 15)
	for chapter in 2:
		if not _enter_kind(run, "boss") or not _win(run) or not _settle_room(run): return null
	if not _enter_kind(run, "boss") or run.phase != "haven": return null
	return run

## Picks an artifact offer and checks what is told before it is taken.
func _review_artifact(screen: ELExpeditionScreen, run: ELExpeditionRun, option: Dictionary, label: String) -> Button:
	var button := await _select(screen, run, option, label)
	if button == null: return null
	check(not button.disabled and button.text == screen._change_action(option), label + ": the confirmation uses the exact action verb")
	check(_named(screen, "ArtifactChangePreview") != null, label + ": the artifact's consequences are listed")
	var row := ELExpeditionArtifacts.find(run.profile, str(option.field_recipe))
	check(screen.finding(str(row.title)) and screen.finding(str(row.description)) and screen.finding(screen._artifact_rules()), label + ": the original effect and shared finite-charge rules are shown")
	check(screen.finding(screen._artifact_cast_rules()), label + ": spell traps, Data Attraction and specialization differences are explained before committing")
	check(not screen.finding(screen._spell_stats(str(row.card))) and _named(screen, "ReadArtifactSpell_" + str(row.id)) != null, label + ": the original spell can be read without presenting its ether price as the activation cost")
	_check_room(screen, label)
	return button

## Escape puts the offer down without spending anything.
func _review_back(screen: ELExpeditionScreen, run: ELExpeditionRun, option: Dictionary, label: String) -> void:
	var before := run.snapshot()
	captured.clear()
	_escape(screen)
	await _frames()
	check(screen._selected.is_empty() and run.snapshot() == before and captured.is_empty(), label + ": Escape cancels without spending or changing offers")
	check(root.gui_get_focus_owner() == _offer(screen, option), label + ": Escape leaves the focus on the inspected offer")

func _constructor_checks(screen: ELExpeditionScreen, profile: ELProfile, language: String) -> void:
	var run := _artifact_event(profile, 18)
	check(run != null, language + ": a seeded route reaches the Constructor")
	if run == null: return
	run.field_artifact = "mndp"
	run.field_charges = 1
	run.artifact_project = "unsm"
	await _show(screen, run)
	var selected := {}
	var count := 0
	for option: Dictionary in run.choices():
		if option.get("artifact_action") != "project": continue
		count += 1
		var button := _offer(screen, option)
		check(button != null and not button.closed and not option.has("card"), language + ": a project has its own review control rather than spell placement")
		check(button != null and button.spoken().contains(str(option.description)) and button.spoken().contains(str(option.context).get_slice(". ", 0)), language + ": project offer shows its effect and when it is ready")
		await _select(screen, run, option, language + ": project")
		check(str(option.context).split("\n").has(run._project_completion_text()) and screen.finding(run._project_completion_text()), language + ": the inspector tells where the project will be completed")
		check(option.field_recipe not in [run.field_artifact, run.artifact_project], language + ": project offers exclude the carried and unfinished artifact")
		if selected.is_empty(): selected = option
	check(count == 3 and not _option(run, "constructor_salvage").is_empty(), language + ": three distinct projects compete with salvage")
	if selected.is_empty(): return
	var before := run.snapshot()
	var confirm := await _review_artifact(screen, run, selected, language + ": Constructor review")
	check(screen.finding(screen._text("Give up the unfinished %s project.", "Прежняя заготовка «%s» будет потеряна.") % str(run.artifact_project_details().title)) and screen.finding(screen._text("Keep %s with its %d remaining charges.", "Собранный артефакт «%s» останется с прежними зарядами: %d.") % [str(run.field_artifact_details().title), 1]), language + ": project substitution loses only the old unfinished project")
	await _review_back(screen, run, selected, language + ": Constructor review")
	confirm = await _review_artifact(screen, run, selected, language + ": Constructor commit")
	captured.clear()
	if confirm != null: confirm.pressed.emit()
	check(captured == [selected.id] and run.choose(selected.id), language + ": only confirmation takes the selected project")
	check(run.phase == "map" and run.artifact_project == selected.field_recipe and run.field_artifact == "mndp" and run.field_charges == 1 and run.gold == int(before.gold), language + ": project acquisition retains the usable artifact and gold")
	await _show(screen, run)
	screen._show_book(true, "run")
	await _frames()
	var readiness := _named(screen, "BattleReadiness")
	check(readiness != null and _has_text(readiness, str(run.battle_preview().artifact_line)) and _has_text(readiness, str(run.battle_preview().project_line)), language + ": route readiness distinguishes carried charges, unfinished project, and shared allowance")
	screen._show_book(false)
	await _frames()
	check(screen.finding(ELExpeditionContent.outcome(profile, "18:project")), language + ": the outcome packs parts rather than claiming a completed tool")
	var resumed := ELExpeditionRun.new()
	check(resumed.restore_snapshot(profile, JSON.parse_string(JSON.stringify(run.snapshot()))) and resumed.artifact_project == run.artifact_project and resumed.field_charges == 1, language + ": the project and old charges survive a JSON reload")
	await _capture("expedition-v15-constructor-" + language)
	artifact_sections += 1

func _artifact_camp_checks(screen: ELExpeditionScreen, profile: ELProfile, language: String) -> void:
	var run := _new(profile, 15101, 15)
	check(_enter_kind(run, "rest"), language + ": artifact assembly reaches a camp")
	if run.phase != "rest": return
	run.field_artifact = "mndp"
	run.field_charges = 1
	run.artifact_project = "unsm"
	run.reserve.assign([run.deck.back()])
	await _show(screen, run)
	var option := _option(run, "complete_project")
	var main := _named(screen, "CampServices")
	var offer := _offer(screen, option)
	check(main != null and offer != null and main.position.y < offer.position.y, language + ": assembly is grouped with services that consume camp")
	var before := run.snapshot()
	var confirm := await _review_artifact(screen, run, option, language + ": camp assembly")
	check(screen.finding(screen._text("Give up %s and its %d remaining charges. They do not transfer.", "Вы теряете артефакт «%s» и оставшиеся заряды: %d. Заряды не переносятся.") % [str(run.field_artifact_details().title), 1]) and screen.finding(screen._text("This is your one camp service. Leave camp after confirming.", "Это ваше единственное занятие на привале. После подтверждения вы продолжите путь.")), language + ": assembly shows lost charges and its camp opportunity cost")
	captured.clear()
	if confirm != null: confirm.pressed.emit()
	check(captured == ["complete_project"] and run.choose("complete_project") and run.phase == "map" and run.artifact_project.is_empty() and run.field_artifact == "unsm" and run.field_charges == 2 and run.gold == int(before.gold), language + ": camp confirmation assembles at full capacity and ends only the visit")
	run.field_charges = 0 # Controlled depleted ownership for presentation checks.
	run.artifact_project = "aslt"
	await _show(screen, run)
	for kind: String in ["artifact", "project"]:
		var gear := screen._dock.find_children("Gear_%s_*" % kind, "", true, false)
		check(gear.size() == 1, language + ": the " + kind + " has its place among the hero's gear")
		if gear.is_empty(): continue
		gear[0].pressed.emit()
		await _frames()
		check(screen.finding(screen._artifact_rules()) and screen.finding(screen._artifact_cast_rules()), language + ": picking the " + kind + " repeats the use limit and the spell-trigger warning")
	screen._show_book(true, "gear")
	await _frames()
	var carried := _named(screen, "FieldArtifactDetails")
	var project := _named(screen, "ArtifactProjectDetails")
	check(_has_text(carried, screen._text("Charges: %d / %d", "Заряды: %d / %d") % [0, 2]) and _has_text(carried, screen._text("Depleted", "Разряжен")), language + ": the book keeps a depleted artifact visible at zero charges")
	check(_has_text(project, str(run.artifact_project_details().completion)) and _has_text(project, screen._text("Unfinished", "Не собран")), language + ": the book explains where the unfinished project can be completed")
	for rank in 3:
		run.preset.skills.ARTF = rank
		await _show(screen, run)
		screen._dock.find_children("Gear_artifact_*", "", true, false)[0].pressed.emit()
		await _frames()
		check(run.artifact_use_limit() == [2, 4, 8][rank] and screen.finding(screen._artifact_rules()), language + ": the artifact reports the actual Artificer allowance at rank " + str(rank + 1))
	# Controlled terminal presentation; these are not simulated victories.
	for terminal: String in ["won", "lost"]:
		run.phase = terminal
		await _show(screen, run)
		screen._show_book(true, "gear")
		await _frames()
		project = _named(screen, "ArtifactProjectDetails")
		check(_has_text(project, screen._text("Unfinished when the expedition ended.", "Заготовка осталась незавершённой к концу экспедиции.")) and not _has_text(project, screen._text("Last Haven", "Последнем привале")), language + ": " + terminal + " book describes the unfinished project without promising inaccessible assembly")
	screen._show_book(false)
	var recharge := _new(profile, 15103, 15)
	check(_enter_kind(recharge, "rest"), language + ": depleted tool reaches a recharge camp")
	recharge.field_artifact = "repr"
	recharge.field_charges = 0
	await _show(screen, recharge)
	option = _option(recharge, "recharge_artifact")
	confirm = await _review_artifact(screen, recharge, option, language + ": camp recharge")
	check(screen.finding(screen._text("%s · Charges %d → %d / %d", "%s · Заряды: %d → %d / %d") % [str(recharge.field_artifact_details().title), 0, 1, 2]), language + ": camp recharge previews exactly one charge")
	var gold := recharge.gold
	captured.clear()
	if confirm != null: confirm.pressed.emit()
	check(captured == ["recharge_artifact"] and recharge.choose("recharge_artifact") and recharge.phase == "map" and recharge.field_charges == 1 and recharge.gold == gold, language + ": camp recharge consumes the main action without taking gold")
	artifact_sections += 1

func _artifact_merchant_checks(screen: ELExpeditionScreen, profile: ELProfile, language: String) -> void:
	var run := _new(profile, 15104, 15)
	check(_enter_kind(run, "shop"), language + ": artifact reaches a merchant")
	if run.phase != "shop": return
	run.field_artifact = "enlh"
	run.field_charges = 0
	run.gold = 0
	await _show(screen, run)
	var option := _option(run, "recharge_artifact")
	var button := _offer(screen, option)
	check(button != null and button.closed and int(button.spec.gold) == 20 and button.spoken().contains(str(option.reason)), language + ": unaffordable recharge stays visible with price and reason")
	captured.clear()
	if button != null: button.pressed.emit()
	check(captured.is_empty() and _commit(screen).disabled, language + ": disabled recharge can be read but not taken")
	run.gold = 100
	if "merchant_seal" not in run.relics: run.relics.append("merchant_seal")
	await _show(screen, run)
	option = _option(run, "recharge_artifact")
	check(int(option.cost) == 16, language + ": the offer uses the actual merchant discount")
	var before := run.snapshot()
	var confirm := await _review_artifact(screen, run, option, language + ": merchant recharge")
	check(screen.finding(screen._text("Gold %d → %d", "Золото %d → %d") % [100, 84]), language + ": payment is explicit")
	await _review_back(screen, run, option, language + ": merchant recharge")
	check(run.snapshot() == before and str(screen._exit().id) == "leave", language + ": cancelling restores the merchant and all stock")
	confirm = await _review_artifact(screen, run, option, language + ": merchant recharge commit")
	captured.clear()
	if confirm != null: confirm.pressed.emit()
	check(captured == ["recharge_artifact"] and run.choose("recharge_artifact") and run.phase == "shop" and run.field_charges == 1 and run.gold == 84 and run._shop_stock == before.shop.stock, language + ": purchase restores one charge at its shown price and keeps stock available")
	await _show(screen, run)
	option = _option(run, "recharge_artifact")
	button = _offer(screen, option)
	check(button != null and button.closed and button.spoken().contains(str(option.reason)) and str(screen._exit().id) == "leave", language + ": spent recharge is explained while Leave stays available")
	captured.clear()
	if button != null: button.pressed.emit()
	check(captured.is_empty() and run.field_charges == 1 and run.gold == 84, language + ": a repeat click cannot buy a second charge here")
	var resumed := ELExpeditionRun.new()
	check(resumed.restore_snapshot(profile, JSON.parse_string(JSON.stringify(run.snapshot()))) and bool(_option(resumed, "recharge_artifact").disabled) and resumed.field_charges == 1, language + ": reload retains charges and the used merchant service")
	artifact_sections += 1

func _artifact_haven_checks(screen: ELExpeditionScreen, profile: ELProfile, language: String) -> void:
	var run := _artifact_haven(profile)
	check(run != null, language + ": unfinished project reaches the final Haven")
	if run == null: return
	run.artifact_project = "aslt"
	run.field_artifact = "mndp"
	run.field_charges = 1
	run.gold = 0
	await _show(screen, run)
	var option := _option(run, "complete_project")
	var button := _offer(screen, option)
	check(button != null and button.closed and int(option.cost) == 28 and button.spoken().contains(str(option.reason)), language + ": Haven assembly shows its 28-gold cost when unaffordable")
	var extra := _option(run, "recharge_artifact")
	var extra_button := _offer(screen, extra)
	check(bool(extra.get("disabled", false)) and extra_button != null and extra_button.spoken().contains(str(extra.get("reason", ""))), language + ": Haven explains why this hero cannot use an extra charge in the only remaining duel")
	run.gold = 100
	if "merchant_seal" not in run.relics: run.relics.append("merchant_seal")
	await _show(screen, run)
	option = _option(run, "complete_project")
	check(int(option.cost) == 23, language + ": Haven assembly applies current merchant prices")
	var before := run.snapshot()
	var confirm := await _review_artifact(screen, run, option, language + ": Haven assembly")
	check(screen.finding(screen._text("Gold %d → %d", "Золото %d → %d") % [100, 77]), language + ": Haven review shows the exact rounded payment")
	await _review_back(screen, run, option, language + ": Haven assembly")
	check(run.snapshot() == before, language + ": assembly cancellation leaves the project and gold intact")
	confirm = await _review_artifact(screen, run, option, language + ": Haven assembly commit")
	captured.clear()
	if confirm != null: confirm.pressed.emit()
	check(captured == ["complete_project"] and run.choose("complete_project") and run.phase == "haven" and run.field_artifact == "aslt" and run.field_charges == 2 and run.artifact_project.is_empty() and run.gold == 77, language + ": assembly is charged only on commit and preserves final preparations")
	await _show(screen, run)
	check(str(screen._exit().id) == "enter_guardian" and _option(run, "complete_project").is_empty(), language + ": final-battle action remains available and completed project is gone")
	artifact_sections += 1

func _artifact_reliquary_checks(screen: ELExpeditionScreen, profile: ELProfile, language: String) -> void:
	var run := _artifact_event(profile, 3)
	check(run != null, language + ": a seeded route reaches the Recharger")
	if run == null: return
	run.field_artifact = "prfy"
	run.field_charges = 0
	run.health = 6
	await _show(screen, run)
	var one := _option(run, "recharge_artifact:1")
	var two := _option(run, "recharge_artifact:2")
	var disabled := _offer(screen, two)
	check(int(one.life_cost) == 3 and int(two.life_cost) == 6 and disabled != null and disabled.closed and disabled.spoken().contains(str(two.reason)), language + ": one and two charges show distinct life costs and a lethal payment is disabled")
	captured.clear()
	if disabled != null: disabled.pressed.emit()
	check(captured.is_empty(), language + ": disabled blood recharge cannot commit")
	run.health = 10
	await _show(screen, run)
	two = _option(run, "recharge_artifact:2")
	var before := run.snapshot()
	var confirm := await _review_artifact(screen, run, two, language + ": two-charge Recharger review")
	check(confirm != null and int(_offer(screen, two).spec.life) == 6 and screen.finding(screen._text("Life %d → %d", "Здоровье %d → %d") % [10, 4]), language + ": blood recharge shows six life in both price and result")
	await _review_back(screen, run, two, language + ": Recharger review")
	check(run.snapshot() == before, language + ": cancelling spends no life or charges")
	confirm = await _review_artifact(screen, run, two, language + ": Recharger commit")
	captured.clear()
	if confirm != null: confirm.pressed.emit()
	check(captured == [two.id] and run.choose(two.id) and run.phase == "map" and run.health == 4 and run.field_charges == 2 and run.gold == int(before.gold), language + ": confirmation buys exactly two charges for six life and ends the visit")
	await _show(screen, run)
	check(screen.finding(ELExpeditionContent.outcome(profile, "3:recharge_artifact")), language + ": Recharger result has its own scene ending")
	artifact_sections += 1

func _artifact_elite_checks(screen: ELExpeditionScreen, profile: ELProfile, language: String) -> void:
	var run := _new(profile, 15105, 15)
	check(_enter_kind(run, "elite") and run.choose("elite:standard") and _win(run), language + ": an elite victory reaches the competing rewards")
	if run.phase != "relic_reward": return
	run.field_artifact = "mndp"
	run.field_charges = 1
	run.artifact_project = "unsm"
	await _show(screen, run)
	var option := _first(run, "claim_artifact:")
	check(not option.is_empty() and not _first(run, "relic:").is_empty(), language + ": completed artifact is offered alongside relic alternatives")
	if option.is_empty(): return
	var before := run.snapshot()
	var confirm := await _review_artifact(screen, run, option, language + ": elite artifact replacement")
	check(screen.finding(screen._text("Keep the unfinished %s project.", "Заготовка «%s» останется у вас.") % str(run.artifact_project_details().title)), language + ": finished reward preserves a different unfinished project")
	captured.clear()
	if confirm != null: confirm.pressed.emit()
	check(captured == [option.id] and run.choose(option.id) and run.phase == "reward" and run.field_artifact == option.field_recipe and run.field_charges == 2 and run.artifact_project == "unsm" and run.relics == before.relics, language + ": elite choice grants only the artifact then proceeds to the usual spell reward")
	await _show(screen, run)
	check(_first(run, "claim_artifact:").is_empty() and not _first(run, "card:").is_empty(), language + ": no extra relic or artifact can be taken after committing")
	artifact_sections += 1

func _artifact_legacy_checks(screen: ELExpeditionScreen, profile: ELProfile, language: String) -> void:
	var run := _new(profile, 15106, 14)
	check(_enter_kind(run, "rest"), language + ": legacy v14 camp remains reachable")
	await _show(screen, run)
	check(not run.implements_enabled() and not run.snapshot().has("field_artifact") and run.choices().all(func(option: Dictionary) -> bool: return not option.has("artifact_action")), language + ": v14 keeps its previous save shape and camp choices")
	screen._show_book(true, "gear")
	await _frames()
	check(_named(screen, "FieldArtifactDetails") == null and screen._dock.find_children("Gear_artifact_*", "", true, false).is_empty(), language + ": v14 has no new artifact panel or readiness rows")
	screen._show_book(false)
	artifact_sections += 1

func _finish() -> void:
	check(languages_completed == 2 and artifact_sections == 14, "Both artifact UI language passes completed every focused section")
	var result := {"checks": checks, "failures": failures, "languages_completed": languages_completed,
		"sections_completed": artifact_sections, "headless": DisplayServer.get_name() == "headless"}
	for arg: String in OS.get_cmdline_user_args():
		if not arg.begins_with("--report="): continue
		var file := FileAccess.open(arg.trim_prefix("--report="), FileAccess.WRITE)
		if file != null: file.store_string(JSON.stringify(result, "\t") + "\n")
	print("EXPEDITION ARTIFACT UI: %d checks, %d failure(s)" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)
