extends "expedition_ui_check.gd"
## Focused v13 presentation checks; inherits helpers without running the
## older UI suite. No original game installation or real checkpoint is used.
## godot --headless --path game --script ../tools/expedition_power_ui_check.gd

const POWER_FOLDER := "user://expedition_power_ui_check"

func _run() -> void:
	root.size = Vector2i(1280, 720)
	root.content_scale_size = Vector2i.ZERO
	var profile := Fixture.profile_at(POWER_FOLDER)
	check(profile != null, "Synthetic power UI profile is available")
	if profile == null:
		_finish()
		return
	_add_power_metadata(profile)
	var previous_wiki_profiles := ELWikiScreen.profiles
	ELWikiScreen.profiles = {"el2": profile}
	for language: String in ["en", "ru"]:
		OS.set_environment("DEMIURGES_LANGUAGE", language)
		ELRemakeText.use(profile)
		var screen := ELExpeditionScreen.new()
		root.add_child(screen)
		screen.build(profile)
		screen.choice_made.connect(func(id: String): captured.append(id))
		await _power_reward_checks(screen, profile, language)
		await _power_preparation_checks(screen, profile, language, false)
		await _power_preparation_checks(screen, profile, language, true)
		await _hero_inspection_checks(screen, profile, language)
		await _aspect_readiness_checks(screen, profile, language)
		await _power_copy_checks(screen, profile, language)
		screen.queue_free()
		await _frames()
		languages_completed += 1
	OS.unset_environment("DEMIURGES_LANGUAGE")
	ELWikiScreen.profiles = previous_wiki_profiles
	ELRemakeText.release()
	Fixture.clean(POWER_FOLDER)
	_finish()

func _add_power_metadata(profile: ELProfile) -> void:
	for definition: Dictionary in ELExpeditionAttunements.DEFINITIONS:
		var code := str(definition.get("card", ""))
		if code.is_empty(): continue
		profile.tables.CombatSpells[code] = {"Class": "Enchantment", "Color": "White" if definition.faction == "Colorless" else definition.faction,
			"Cost": 2, "Rarity": "Unique", "Use": "+", "Name": definition.title[0]}
	for rank in 3:
		profile.tables.HeroesSkills["CONC" + str(rank + 1)] = {"Code": "CONC", "Level": rank + 1,
			"Name": "FixtureConcentrationName", "Description": "FixtureConcentrationRule" + str(rank), "Duel": "True"}
		profile.texts["FixtureConcentrationRule" + str(rank)] = "Draw one additional spell every %d own turns." % (4 - rank)
	profile.texts.FixtureConcentrationName = "Concentration"
	profile.texts.FixtureDragonSkinName = "Dragon Skin"
	profile.tables.HeroesSpecs = {"DRSK": {"Name": "FixtureDragonSkinName"}}
	profile.tables.CombatSpells.STSK = {"Class": "Enchantment", "Color": "White", "Cost": 2,
		"Rarity": "Unique", "Use": "+", "Name": "Stone Skin"}

func _power_run(profile: ELProfile, faction: String, seed: int) -> ELExpeditionRun:
	var run := ELExpeditionRun.new()
	if not run.create(profile, "ExpeditionFixture" + faction, seed, 13): return null
	return run

func _power_guardian(profile: ELProfile, faction: String, wanted := "") -> ELExpeditionRun:
	for index in 20:
		var run := _power_run(profile, faction, 1301 + index)
		if run == null or not _enter_kind(run, "boss") or not _win(run): continue
		if run.phase == "keystone_reward" and (wanted.is_empty() or not _option(run, "keystone:" + wanted).is_empty()): return run
	return null

func _power_reward_checks(screen: ELExpeditionScreen, profile: ELProfile, language: String) -> void:
	var run := _power_guardian(profile, "Red")
	check(run != null, language + ": a v13 guardian victory reaches its power offer")
	if run == null: return
	await _show(screen, run)
	_check_room(screen, language + ": guardian powers at 720p")
	_check_all_offered(screen, run, language + ": guardian powers")
	var selected := {}
	var offered := 0
	for option: Dictionary in run.choices():
		if not option.has("ability"): continue
		offered += 1
		var offer := _offer(screen, option)
		check(offer != null and offer.accessibility_name == str(option.title) and offer.spoken().contains(str(option.description)) and offer.spoken().contains(str(option.context)), language + ": a power shows its effect and conditions on its card")
		if selected.is_empty(): selected = option
	check(offered == 2 and not selected.is_empty(), language + ": guardian offers two combat powers alongside its familiar run reward")
	if selected.is_empty(): return
	await _take(screen, run, selected, language + ": guardian power")
	check(run.choose(selected.id), language + ": the guardian's power is learned")
	check(_settle_room(run) and run.act == 2, language + ": the spell reward follows learning before the next act")
	await _show(screen, run)
	_check_map(screen, language + ": power-bearing route")
	var unchanged := run.snapshot()
	var detail: Dictionary = run.ability_details()[0]
	var socket := _named(screen, "Gear_power_" + str(detail.id)) as Button
	check(socket != null, language + ": the learned power joins the hero's gear")
	if socket != null:
		socket.pressed.emit()
		await _frames()
		check(screen.finding(detail.title) and screen.finding(detail.description) and screen.finding(detail.status), language + ": picking the power explains it on the map")
	screen._show_book(true, "run")
	await _frames()
	var lines: Array = run.battle_preview().get("ability_lines", [])
	check(lines.size() == 1 and _has_text(_named(screen, "BattleReadiness"), str(lines[0])), language + ": readiness includes the learned power's actual state")
	screen._show_book(true, "gear")
	await _frames()
	var tile := _named(screen, "PowerDetail_" + str(detail.id))
	check(tile != null and _has_text(tile, detail.title) and _has_text(tile, detail.description) and _has_text(tile, detail.context) and _has_text(tile, detail.status), language + ": the book shows the power's name, exact effect, condition and state")
	check(run.snapshot() == unchanged, language + ": viewing hero skills and powers does not modify the run")
	screen._show_book(false)
	await _frames()
	await _capture("expedition-v13-powers-" + language)

func _prepared_run(profile: ELProfile, haven: bool) -> ELExpeditionRun:
	var run := _power_guardian(profile, "Black", "power_data_attraction")
	if run == null or not run.choose("keystone:power_data_attraction") or not _settle_room(run): return null
	if not _enter_kind(run, "boss") or not _win(run): return null
	var next := {}
	for option: Dictionary in run.choices():
		if option.has("ability"):
			next = option
			break
	if next.is_empty() or not run.choose(next.id) or not _settle_room(run): return null
	if not _enter_kind(run, "boss" if haven else "rest"): return null
	return run

func _power_preparation_checks(screen: ELExpeditionScreen, profile: ELProfile, language: String, haven: bool) -> void:
	var run := _prepared_run(profile, haven)
	var room := "Haven" if haven else "camp"
	check(run != null, language + ": two earned powers reach a real " + room)
	if run == null: return
	await _show(screen, run)
	_check_room(screen, language + ": " + room + " preparations")
	_check_all_offered(screen, run, language + ": " + room + " preparations")
	var id := "power_data_attraction"
	var off := _option(run, "suppress_power:" + id)
	var gold := run.gold
	var life := run.health
	var outcome := run.outcome_details()
	var phase := run.phase
	await _select(screen, run, off, language + ": risky power")
	check(screen.finding(str(off.context)), language + ": a risky power can be set aside without spending the main service")
	var offer := _offer(screen, off)
	var place := offer.get_global_rect()
	offer.grab_focus()
	screen._show_book(true)
	await _frames()
	screen._show_book(false)
	await _frames()
	check(root.gui_get_focus_owner() == _offer(screen, off) and str(screen._selected.get("id", "")) == str(off.id), language + ": reading the book restores the preparation and its focus")
	await _take(screen, run, off, language + ": setting a power aside")
	check(run.choose(str(off.id)), language + ": the power is set aside")
	await _show(screen, run)
	check(run.phase == phase and run.gold == gold and run.health == life and run.outcome_details() == outcome and id not in run.active_powers(), language + ": setting aside a power costs no resources, service or result receipt")
	var on := _option(run, "prepare_power:" + id)
	check(_offer(screen, on) != null and _offer(screen, on).get_global_rect().is_equal_approx(place), language + ": the changed action keeps its place")
	if haven:
		check(str(screen._exit().id) == "enter_guardian", language + ": Haven keeps the final-duel action while preparing powers")
		screen._show_book(true, "run")
		await _frames()
		check(_has_text(_named(screen, "BattleReadiness"), str(run.battle_preview().ability_lines[0])), language + ": Haven readiness updates the dormant power state")
		screen._show_book(false)
		await _frames()
	else:
		check(_offer(screen, _option(run, "forage")) != null and _named(screen, "Group_remove") != null, language + ": camp still offers its main actions after a power toggle")
	await _take(screen, run, on, language + ": preparing the power again")
	check(run.choose(str(on.id)) and id in run.active_powers() and run.phase == phase and run.gold == gold and run.health == life, language + ": repeated preparation preserves room and resources")
	await _show(screen, run)
	await _capture("expedition-v13-" + room.to_lower() + "-" + language)

func _hero_inspection_checks(screen: ELExpeditionScreen, profile: ELProfile, language: String) -> void:
	var run := _power_guardian(profile, "Blue", "power_concentration")
	var learned := run != null and run.choose("keystone:power_concentration")
	check(learned, language + ": a Kinet hero learns Concentration from a guardian")
	if not learned: return
	run.preset.specialization = "DRSK"
	await _show(screen, run)
	screen._show_book(true)
	await _frames()
	var hero := run.hero_details()
	var skill := _named(screen, "HeroSkill_CONC") as LinkButton
	check(skill != null and skill.text.ends_with("2") and skill.tooltip_text == ELHeroSkills.tooltip(profile, "CONC", int(hero.skills.CONC)), language + ": skill inspection shows the effective prepared rank and original description")
	check(screen._hero_skill_title("PRVD", 0) == screen._text("Resources", "Ресурсы") and screen._hero_skill_title("SUPR", 0) == screen._text("Suppression", "Сглаз"), language + ": unresolved training names fall back to their canonical localized skill names")
	var specialization := _named(screen, "HeroSpecialization") as LinkButton
	check(specialization != null and specialization.text.contains("Dragon Skin"), language + ": the current hero's specialization is inspectable")
	# The wiki catalogue requires a mounted-profile marker. This empty
	# archive contains no assets; only the isolated text/table rows above
	# provide its skill and specialization pages.
	var previous_archives := profile.archives.duplicate()
	profile.archives["fixture"] = ELArchive.new()
	for link: Array in [[skill, "skill-conc"], [specialization, "spec-drsk"]]:
		if link[0] == null: continue
		link[0].pressed.emit()
		await _frames()
		check(ELWikiScreen.is_open() and ELWikiScreen.instance.page == link[1], language + ": hero inspection opens the original wiki page " + link[1])
		if ELWikiScreen.is_open(): ELWikiScreen.instance.close()
		await _frames()
		check(root.gui_get_focus_owner() == link[0], language + ": closing the wiki restores normal keyboard focus")
	profile.archives = previous_archives
	run.inactive_powers.append("power_concentration")
	await _show(screen, run)
	screen._show_book(true)
	await _frames()
	check(not run.hero_details().skills.has("CONC") and _named(screen, "HeroSkill_CONC") == null, language + ": dormant skill powers are excluded from the next-duel hero inspection")
	screen._show_book(true, "gear")
	await _frames()
	check(_has_text(_named(screen, "PowerDetail_power_concentration"), str(run.ability_details()[0].status)), language + ": the learned power remains visible with its dormant state")

func _aspect_readiness_checks(screen: ELExpeditionScreen, profile: ELProfile, language: String) -> void:
	var run := _power_run(profile, "Red", 1311)
	check(run != null and _settle_room(run), language + ": the aspect readiness fixture reaches the route")
	if run == null or run.phase != "map": return
	# Presentation-only ownership: this fixture's active book has no Pale target.
	run.keystones.assign(["power_transfer_aspects"])
	var detail: Dictionary = run.ability_details()[0]
	var warning := str(detail.get("readiness", ""))
	var unchanged := run.snapshot()
	await _show(screen, run)
	for view: Array in [["run", "BattleReadiness"], ["gear", "PowerDetail_power_transfer_aspects"]]:
		screen._show_book(true, view[0])
		await _frames()
		var panel := _named(screen, view[1])
		check(bool(detail.prepared) and not warning.is_empty() and _has_text(panel, warning), language + ": the prepared power's missing-target warning is shown in " + view[1])
		var wraps := panel != null
		if panel != null:
			for line: Node in panel.find_children("*", "Label", true, false):
				if line.text.contains(warning): wraps = wraps and line.autowrap_mode != TextServer.AUTOWRAP_OFF and line.size.x <= panel.size.x
		check(wraps, language + ": the warning wraps inside " + view[1])
	check(screen.finding(str(detail.context)) and run.snapshot() == unchanged, language + ": reading the warning does not change preparation")
	screen._show_book(false)
	await _frames()

func _power_copy_checks(screen: ELExpeditionScreen, profile: ELProfile, language: String) -> void:
	var run := _new(profile, 1309, 12)
	while run.phase in ["boon", "discipline", "folio"]: run.choose(_first_enabled(run).id)
	run.keepsake_artifact = "RingOfHealing"
	await _show(screen, run)
	screen._show_book(true, "gear")
	await _frames()
	check(screen.find_child("PowerDetail_*", true, false) == null, language + ": v12 shows no guardian powers")
	check(screen.finding(ELMapPickups.artifact_title(profile, run.keepsake_artifact)), language + ": a charged keepsake is listed with the gear")
	_named(screen, "Gear_charm_RingOfHealing").pressed.emit()
	await _frames()
	check(screen.finding(screen._text("Artifact", "Артефакт")), language + ": a charged keepsake is called an artifact")
	var tip := screen._guardian_hint({"id": "m54 - White Lord"})
	check(tip.contains("2") and tip.contains(screen._text("physical", "физического")) and tip.contains(ELEncyclopaedia.name(profile, "STSK")), language + ": White Lord scouting names Stone Skin and its exact physical reduction")
	screen._select({"kind": "page", "id": "ENBR"})
	await _frames()
	check(screen.finding(screen._text("Unique", "Тайное")), language + ": card rarity uses the wiki term")
	run.phase = "won"
	await _show(screen, run)
	check(_has_text(screen, screen._text("White Lord defeated", "Белый Лорд побеждён")), language + ": the ending reports the actual victory without claiming a canonical conquest")

func _finish() -> void:
	check(languages_completed == 2, "Both power UI language passes reached completion")
	print("EXPEDITION POWER UI: %d checks, %d failure(s)" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)
