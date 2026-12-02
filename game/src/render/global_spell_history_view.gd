class_name ELGlobalSpellHistoryView
extends ELBattleHistory
## The duel's history rail, fed only the current player's saved observations.
var state: ELAdventureSession
var _viewer := -1
var _count := 0
var _day := -1
var _art: ELAdventureArt
var _castles := {}
var _hud: ELAdventureHud

func build(session: ELAdventureSession, hud: ELAdventureHud = null) -> void:
	state = session
	_hud = hud
	_art = ELAdventureArt.new(state.map)
	keep_limit = 0
	# Spell names plus their owners need more width than a duel's creatures.
	target_columns = 3
	var profile := state.map.profile
	var frame := ELHudFrame.new()
	add_child(frame)
	frame.build(profile)
	for piece: Dictionary in frame.pieces:
		if is_equal_approx(piece.destination.position.x, ELHudFrame.CAPTION_LEFT) and is_equal_approx(piece.destination.end.x, ELHudFrame.CAPTION_RIGHT): set_frame(piece)
	frame.free()
	set_tooltip_frame(profile.texture(ELSecondMapTooltips.PANEL_TEXTURE), ELCombatTooltip.FIRST_FRAME)
	set_arrow_sheet(profile.texture("Interface/black/tooltip1"))
	sync_history()
	# A restored history is already there, rather than replaying every cast.
	for entry: Dictionary in entries: entry.age = PUSH_TIME

func sync_history() -> void:
	var viewer := state.current_player
	var history := ELGlobalSpellHistory.entries(state, viewer)
	if viewer != _viewer or history.size() < _count:
		clear()
		_count = 0
		_day = -1
		_viewer = viewer
	viewer_side = viewer
	while _count < history.size():
		var entry: Dictionary = history[_count]
		var day := int(entry.day)
		if day != _day:
			var first := _day + 1 if _day >= 0 else day
			var title := _t("Turn %d") % day if first == day else _t("Turns %d–%d") % [first, day]
			begin(-1, "round", -1, null, title, "")
			current_entry().round_label = str(day) if first == day else "%d–%d" % [first, day]
			_day = day
		var code := str(entry.code)
		if entry.action == "astronomical":
			var title := _t("Week %d: astronomical event" if not code.is_empty() else "Week %d: quiet skies") % int(entry.week)
			begin(-1, "astronomical", -1, null, title, ELAstronomicalEvents.week_description(state.map.profile, int(entry.week), code))
			close()
			_count += 1
			continue
		begin(int(entry.caster), "ability" if entry.action == "effect" else "cast", -1, _icon(code), ELGlobalSpells.title(state.map.profile, code), _description(entry))
		# Use the duel's outcome cards so that even a large Disenchant shows
		# every removed spell, rather than cutting off a long text list.
		for i in entry.results.size():
			_result_card(i, entry.results[i], code)
		if entry.action in ["dismissed", "upkeep", "ended"]: current_entry().source_died = true
		close()
		_count += 1
	visible = not history.is_empty()

func _process(delta: float) -> void:
	if state != null and state.current_player != _viewer: sync_history()
	super._process(delta)

func _icon(code: String) -> Texture2D:
	return ELGlobalSpellsView.icon(state.map.profile, int(ELGlobalSpells.row(state.map.profile, code).get("Icon", -1)))

func _t(text: String) -> String:
	return ELRemakeText.t(text, state.map.profile)

func _player(player: int) -> String:
	return ELFirstScenario.player_name(state, player)

func _castle_icon(player: int) -> Texture2D:
	if _castles.has(player): return _castles[player]
	var castle := ELFirstScenario.castle_object(state, player)
	if castle.is_empty(): return null
	var index := int(_art.resolve(castle).get("row", {}).get("Icon", -1))
	if index < 0: return null
	var atlas := AtlasTexture.new()
	atlas.atlas = state.map.profile.texture("Interface/Buildings/Icon_%d" % (index / 15 + 1))
	atlas.region = Rect2((index % 15 % 3) * 70, (index % 15 / 3) * 50, 70, 50)
	atlas.filter_clip = true
	_castles[player] = atlas
	return atlas

func _result_card(id: int, result: Dictionary, source: String) -> void:
	var player := int(result.player)
	var code := str(result.code)
	var picture := _icon(code if not code.is_empty() else source)
	var title := _player(player)
	var change := {"detail": ""}
	var amount := int(result.get("amount", 0))
	match str(result.kind):
		"castle_spell":
			picture = _castle_icon(player)
			change.delta = -amount
			if result.paid: change.detail = _t("Paid: %d energy") % amount
			elif amount < 0: change.detail = _t("Night repair: +%d") % -amount
			else:
				change.detail = _t("Night damage: %d") % amount
				if int(result.get("amplified", 0)) > 0: change.detail += "\n%s: +%d" % [ELGlobalSpells.title(state.map.profile, ELGlobalSpells.EROSION), int(result.amplified)]
				if int(result.get("absorbed", 0)) > 0: change.detail += "\n" + _t("Absorbed: %d") % int(result.absorbed)
			if code == ELGlobalSpells.RESONANCE: change.detail += "\n" + ELGlobalSpells.title(state.map.profile, code)
		"global_spell_dispelled", "dispel_resisted":
			title = "%s (%s)" % [ELGlobalSpells.title(state.map.profile, code), title]
			change.died = result.kind == "global_spell_dispelled"
			change.detail = _t("Dispelled") if change.died else _t("Resisted dispel")
		"spell_blast":
			if result.success:
				title = "%s (%s)" % [ELGlobalSpells.title(state.map.profile, code), title]
				change.died = true
			change.detail = _t("Production interrupted") if result.success else _t("Dispel failed")
		"spell_resources":
			var key := "T_RESOURCE_NAME_%d" % (ELResources.ORIGINAL.find(str(result.detail)) + 1)
			title = state.map.profile.text(key)
			if _hud != null: picture = _hud.resource_icon(str(result.detail))
			change.delta = amount
			change.detail = _player(player)
			if code != source: change.detail += "\n" + ELGlobalSpells.title(state.map.profile, code)
		"spell_hero":
			if not str(result.hero).is_empty():
				title = str(result.hero)
				picture = state.map.profile.portrait(int(result.face))
			change.died = result.detail == "killed"
			change.summoned = result.detail in ["summoned", "resurrected"]
			var labels := {"summoned": "Hero summoned", "recalled": "Returned to castle", "resurrected": "Hero resurrected", "failed": "No hero affected", "killed": "Hero killed", "runes": "Runes lost: %d"}
			change.detail = _t(labels[result.detail]) % amount if result.detail == "runes" else _t(labels[result.detail])
			if code != source: change.detail += "\n" + ELGlobalSpells.title(state.map.profile, code)
		"castle_modifier":
			picture = _castle_icon(player)
			var labels := {"absorbed": "Absorbed: %d", "amplified": "Damage increase: +%d", "bonus": "Bonus attack: +%d"}
			change.detail = _t(labels[result.detail]) % amount
			if result.detail == "bonus":
				title = ELGlobalSpells.title(state.map.profile, code)
				picture = _icon(code)
		"castle_regeneration":
			picture = _castle_icon(player)
			if result.detail == "restored": change.delta = amount
			change.detail = _t("Extra recovery: +%d") % amount if result.detail == "restored" else _t("Recovery blocked: %d") % amount
		"spell_status":
			match str(result.detail):
				"calm": change.detail = _t("Attack stopped by %s") % ELGlobalSpells.title(state.map.profile, code)
				"leak": change.detail = _t("Extra ether cost: %d") % amount
				"defended": change.detail = _t("Attack repelled; castle unharmed")
	touch(id, picture, title, change, player)

func _description(entry: Dictionary) -> String:
	var lines: Array[String] = [_t("Cast by %s.") % _player(int(entry.caster))]
	if entry.action == "dismissed": lines.append(_t("Dismissed by its caster."))
	elif entry.action == "upkeep": lines.append(_t("Ended: not enough ether for upkeep."))
	elif entry.action == "ended": lines.append(_t("Spell ended."))
	else:
		if entry.action == "effect": lines.append(_t("Spell effect resolved."))
		if int(entry.castle) >= 1: lines.append(_t("Castle: %s.") % _player(int(entry.castle)))
		if not str(entry.hero).is_empty(): lines.append(_t("Hero: %s.") % str(entry.hero))
		var dispelled := 0
		for result: Dictionary in entry.results:
			var who := _player(int(result.player))
			match str(result.kind):
				"castle_spell":
					if result.paid: lines.append(_t("%s: paid %d castle energy.") % [who, int(result.amount)])
					elif int(result.amount) < 0: lines.append(_t("%s: %d repair at night.") % [who, -int(result.amount)])
					else: lines.append(_t("%s: %d damage at night.") % [who, int(result.amount)])
				"global_spell_dispelled": dispelled += 1
				"spell_blast":
					if result.success: lines.append(_t("Spell production interrupted."))
					else: lines.append(_t("%s: dispel failed.") % who)
		if dispelled > 0: lines.append(_t("Dispelled spells: %d.") % dispelled)
		if entry.results.is_empty() and str(entry.code) in [ELGlobalSpells.DISENCHANT, ELGlobalSpells.DISJUNCTION, ELGlobalSpells.SPELL_BLAST]:
			lines.append(_t("No spell dispelled."))
	var about := state.map.profile.text(str(ELGlobalSpells.row(state.map.profile, str(entry.code)).get("Description", "")))
	if not about.is_empty(): lines.append(about)
	return "\n".join(lines)
