class_name ELRoundEndDuelView
extends Control
## Second-game round-end duel screen (CRoundEndDuel, Controls
## "RoundEndDuelScreen"): hero name, portrait, life and level, specialisation,
## five skills, two rows of artifacts, the reserve ("bag", 8x5 cells scrolled
## by row) and the 16-slot active deck. It opens in two forms.
##
## Between the rounds of a match (`link`: ELNetworkDuel, or ELLocalRoundDeck of
## a local player) the player changes the deck, with OK, Surrender and online
## the time left. A reserve spell and one of the deck change places: click one
## and then the other, or drag. The right button puts a carried spell back.
##
## In a sealed duel (`link`: ELSealedDeck) the player also chooses the race and
## the specialisation, and it opens before the first round too. Nobody has
## artifacts there: the races stand in their place, on the panel without cells.
##
## The replay player's Inventory button shows it read-only,
## with Close in place of OK and Surrender.
## Close (0x1420) keeps nothing and reports back to the player, which then
## shows the other hero. Cards and artifacts show their tooltips.
## The panel is centred like the hero bag screen (InventoryScreen shift
## 112,14); its own registry row carries no shift for 1024x768.

signal closed
signal accepted
signal surrendered

const DESIGN := Vector2(1024, 768)
const PANEL := "RoundEndDuelScreen"
const OFFSET := Vector2(112, 14)
const CELL := Vector2(53, 52)
const ICON := Vector2(50, 50)
const INSET := Vector2(2, 1)
const BAG_COLUMNS := 8
const BAG_ROWS := 5
const DECK_COLUMNS := 8
const DECK_SLOTS := 16
const ARTIFACT_COLUMNS := 5
const TAN := Color8(0xd6, 0xbb, 0x88)
const WHITE := Color(1, 1, 1)
const HEADERS := ["RED_HdrHero", "RED_HdrLife", "RED_HdrLevel", "RED_HdrSpec", "RED_HdrSkills", "RED_HdrArtifacts", "RED_HdrBag", "RED_HdrSpells", "RED_HdrDeck"]
const BUTTONS := ["RED_CloseBtn", "RED_DropBtn", "RED_ScrollUp1", "RED_ScrollDown1"]
const EDIT_BUTTONS := ["RED_OkBtn", "RED_Surrender", "RED_DropBtn", "RED_ScrollUp1", "RED_ScrollDown1"]
const SPEC_LIST := "SpecPopUpDialog"
const SPEC_BUTTONS := ["SpecPopupUp", "SpecPopupDown"]
const RACE_CELL := Vector2(60, 42)
## Pointer travel (design pixels) that turns a press on a card into a drag.
const DRAG_SLOP := 6.0
const PICK_SOUND := "Buttons/Select3.wav"

var profile: ELProfile
## The shown hero: the battle's hero record (deck, skills, artifacts, ...).
var hero: Dictionary = {}
var bag: Array[String] = []
var deck: Array[String] = []
var top_row := 0
var canvas: Control
var surface: Control
var labels: Dictionary = {}
var buttons: Dictionary = {}
## The levels of a skill, basic, advanced and expert.
const RANKS: Array[String] = ["I", "II", "III"]
var serif_bold: Font
var _paths: Dictionary = {}
var _controls: Dictionary = {}
var _rows: Dictionary = {}
var _pieces: Array[Dictionary] = []
var _link: Object
var _sealed: ELSealedDeck
var _spec_list: ELArtDropList
var _cursor: Control
var _message: Label
## The carried card ([zone, index]), the pressed one and where it was pressed.
var _picked: Array = []
var _pressed: Array = []
var _press_at := Vector2.ZERO
var _dragging := false
var _mouse := Vector2(-1000, -1000)

## The screen that changes `link`'s deck for the next round.
func edit(source: ELProfile, link: Object, title: String, template := "") -> bool:
	_link = link
	_sealed = link as ELSealedDeck
	var preset: Dictionary = link.round_preset()
	if template.is_empty(): template = ELDuelPresets.hero_template(source, preset)
	return build(source, {"template": template, "maximum": ELDuelPresets.health(source, preset, template), "level": preset.level,
		"spec": preset.get("specialization", "NONE"), "skills": preset.get("skills", {}), "artifacts": preset.get("artifacts", []),
		"deck": preset.cards}, preset.get("reserve", {}), title)

## Shows a sealed hero again after another race or specialisation was chosen.
func _show_sealed() -> void:
	var preset := _sealed.round_preset()
	var template := ELDuelPresets.hero_template(profile, preset)
	hero = {"template": template, "maximum": ELDuelPresets.health(profile, preset, template), "level": preset.level,
		"spec": preset.specialization, "skills": preset.skills, "artifacts": [], "deck": preset.cards}
	deck.assign(preset.cards)
	bag = _bag_of(preset.reserve)
	labels.RED_HdrHeroName.text = preset.name
	labels.RED_LifeText.text = str(hero.maximum)
	labels.RED_ActiveSpec.text = spec_name(preset.specialization) if preset.specialization != "NONE" else profile.text(str(profile.table("HeroesSpecs").get("NONE", {}).get("Name", "")))
	scroll_bag(-top_row)

func _bag_of(reserve: Dictionary) -> Array[String]:
	var result: Array[String] = []
	var codes: Array = reserve.keys()
	codes.sort()
	for code: Variant in codes:
		for copy in int(reserve[code]): result.append(str(code))
	return result if _sealed == null else ELSealed.sorted(profile, result)

## Builds the screen for one hero. `reserve` is {code: count}; `title` the
## hero's name. Returns false when the original art is missing.
func build(source: ELProfile, shown: Dictionary, reserve: Dictionary, title: String) -> bool:
	var button_names: Array = BUTTONS if _link == null else EDIT_BUTTONS
	profile = source
	hero = shown
	for definition: Dictionary in profile.table("InterfaceTextures").values():
		_paths[definition.get("Name", "")] = "Interface/" + str(definition.get("Path", "")).replace("\\", "/")
	for row: Dictionary in profile.table("Controls").values(): _controls[str(row.get("Name", ""))] = row
	for value: Variant in profile.table("CutParts").values():
		var row: Dictionary = value
		var masks: Variant = row.get("Msk", [])
		var copy := row.duplicate()
		copy.masks = masks if masks is Array else ([] if masks == null or str(masks) == "None" else [masks])
		var control := str(row.get("Ctrl", ""))
		if control == PANEL or control in button_names or (_sealed != null and (control == "SpecPopupTexturesCtrl" or control in SPEC_BUTTONS)):
			if not _rows.has(control): _rows[control] = []
			_rows[control].append(copy)
	if not _rows.has(PANEL) or not _controls.has(PANEL): return false
	# Type1 tiles carry the artifact cells (Type2 is the same frame without them).
	for row: Dictionary in _rows[PANEL]:
		if row.masks.has("Type2" if _sealed == null else "Type1"): continue
		var piece := cut(row, OFFSET)
		if not piece.is_empty(): _pieces.append(piece)
	var cards: Array = shown.get("deck", [])
	for index in cards.size():
		if index < DECK_SLOTS: deck.append(str(cards[index]))
		else: bag.append(str(cards[index]))
	bag.append_array(_bag_of(reserve))
	name = "RoundEndDuelScreen"
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bold := SystemFont.new()
	# Arial Bold: RoundEndDuelScreen controls name no Times face.
	bold.font_names = PackedStringArray(["Arial", "Liberation Sans", "Arimo", "DejaVu Sans"])
	bold.font_weight = 700
	serif_bold = bold
	canvas = Control.new()
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.size = DESIGN
	canvas.theme = ELCombatTooltip.hidden_theme()
	add_child(canvas)
	surface = Surface.new()
	surface.view = self
	surface.name = "Surface"
	surface.size = DESIGN
	surface.mouse_filter = Control.MOUSE_FILTER_STOP
	surface.tooltip_text = " "
	canvas.add_child(surface)
	for control: String in HEADERS:
		var align := HORIZONTAL_ALIGNMENT_RIGHT if control in ["RED_HdrLife", "RED_HdrLevel"] else HORIZONTAL_ALIGNMENT_CENTER
		_label(control, caption(control), 17, align, TAN)
	_label("RED_HdrHeroName", title, 18, HORIZONTAL_ALIGNMENT_CENTER, TAN)
	_label("RED_LifeText", str(int(shown.get("maximum", shown.get("health", 0)))), 17, HORIZONTAL_ALIGNMENT_CENTER, WHITE)
	_label("RED_LevelText", str(int(shown.get("level", 1))), 17, HORIZONTAL_ALIGNMENT_CENTER, WHITE)
	_label("RED_ActiveSpec", spec_name(str(shown.get("spec", "NONE"))), 17, HORIZONTAL_ALIGNMENT_LEFT, WHITE)
	var skills: Array = shown.get("skills", {}).keys()
	for index in 5:
		var text := ""
		if index < skills.size():
			var code := str(skills[index])
			text = skill_name(code, int(shown.skills[code]))
		_label("RED_Skill%d" % (index + 1), text, 16, HORIZONTAL_ALIGNMENT_LEFT, WHITE)
	for control: String in button_names:
		var button := PieceButton.make(self, control)
		var key := str(_controls.get(control, {}).get("ToolTip", ""))
		button.tooltip_text = "" if key.is_empty() else profile.text(key)
		canvas.add_child(button)
		buttons[control] = button
	if _link == null: buttons.RED_CloseBtn.pressed.connect(func(): closed.emit())
	else: _build_editing()
	# A preset has one specialisation: there is no other to choose.
	buttons.RED_DropBtn.disabled = _sealed == null
	if _sealed != null: _build_sealed()
	buttons.RED_ScrollUp1.pressed.connect(scroll_bag.bind(-1))
	buttons.RED_ScrollDown1.pressed.connect(scroll_bag.bind(1))
	var tips := ELCombatTooltip.new()
	tips.blocked = func() -> bool: return not _picked.is_empty()
	canvas.add_child(tips)
	tips.setup(profile)
	_refresh_scroll()
	resized.connect(_layout)
	_layout()
	return true

func _build_editing() -> void:
	buttons.RED_OkBtn.pressed.connect(accept)
	buttons.RED_Surrender.pressed.connect(func(): surrendered.emit())
	_message = _label("RED_HdrEnemyName", "", 13, HORIZONTAL_ALIGNMENT_CENTER, TAN)
	_message.clip_text = false
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label("RED_Timeout", "", 18, HORIZONTAL_ALIGNMENT_CENTER, WHITE)
	show_time(_link.deck_time_remaining())
	surface.gui_input.connect(_edit_input)
	_cursor = Control.new()
	_cursor.name = "CarriedCard"
	_cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(_cursor)
	_cursor.draw.connect(_draw_cursor)
	tree_exiting.connect(func(): ELCursorDriver.carry(profile, null))

func _build_sealed() -> void:
	labels.RED_HdrArtifacts.text = ELRemakeText.t("Race", profile)
	_spec_list = ELArtDropList.new()
	_spec_list.name = "SpecList"
	canvas.add_child(_spec_list)
	var pieces: Array = []
	for row: Dictionary in _rows.get("SpecPopupTexturesCtrl", []): pieces.append(cut(row, OFFSET))
	_spec_list.setup(pieces, ELArtDropList.row_font(), PieceButton.make(self, SPEC_BUTTONS[0]), PieceButton.make(self, SPEC_BUTTONS[1]))
	_spec_list.thumb_texture = ELArtDropList.thumb_art(profile)
	_spec_list.place(design(SPEC_LIST))
	_spec_list.chosen.connect(func(index: int):
		_spec_list.hide()
		var codes := _sealed.specializations()
		if index >= 0 and index < codes.size() and _sealed.set_specialization(codes[index]): _show_sealed())
	_spec_list.hide()
	buttons.RED_DropBtn.pressed.connect(_toggle_specs)
	_show_sealed()

func _toggle_specs() -> void:
	_pick([])
	if _spec_list.visible: return _spec_list.hide()
	var codes := _sealed.specializations()
	var names: Array = []
	var tips: Array = []
	for code in codes:
		var row: Dictionary = profile.table("HeroesSpecs").get(code, {})
		names.append(profile.text(str(row.get("Name", code))))
		tips.append(profile.text(str(row.get("Desc", ""))))
	_spec_list.fill(names, tips, codes.find(str(hero.spec)))
	_spec_list.show()
	_spec_list.move_to_front()

func choose_race(colour: String) -> void:
	if not _sealed.set_race(colour):
		if colour != _sealed.faction: say("Too few cards for this race.")
		return ELUiSounds.play(profile, "" if colour == _sealed.faction else ELUiSounds.ERROR)
	say("")
	ELUiSounds.play(profile, PICK_SOUND)
	_show_sealed()

func say(text: String) -> void:
	_message.text = ELRemakeText.t(text, profile)

func accept() -> void:
	_pick([])
	accepted.emit()

## The time left to change an online deck; none (-1) between local rounds.
func show_time(seconds: int) -> void:
	labels.RED_Timeout.visible = seconds >= 0
	if seconds >= 0: labels.RED_Timeout.text = "%02d:%02d" % [seconds / 60, seconds % 60]

# --- Changing the deck ----------------------------------------------------------

func _edit_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_mouse = event.position
		if not _pressed.is_empty() and not _dragging and event.button_mask & MOUSE_BUTTON_MASK_LEFT and _mouse.distance_to(_press_at) > DRAG_SLOP:
			_dragging = true
			_pick(_pressed)
		if not _picked.is_empty(): _cursor.queue_redraw()
		return
	if not event is InputEventMouseButton: return
	_mouse = event.position
	if event.pressed and _spec_list != null and _spec_list.visible: return _spec_list.hide()
	if event.button_index == MOUSE_BUTTON_LEFT:
		var target := hit(_mouse)
		if event.pressed:
			_pressed = target if target[0] in ["bag", "deck"] else []
			_press_at = _mouse
			_dragging = false
			return
		if _dragging:
			place(target)
			_pick([])
		elif _mouse.distance_to(_press_at) <= DRAG_SLOP: click(target)
		_pressed = []
		_dragging = false
	elif event.pressed:
		match event.button_index:
			MOUSE_BUTTON_RIGHT: _pick([])
			MOUSE_BUTTON_WHEEL_UP: scroll_bag(-1)
			MOUSE_BUTTON_WHEEL_DOWN: scroll_bag(1)

func click(target: Array) -> void:
	if target[0] == "race":
		_pick([])
		return choose_race(ELSealed.COLOURS[target[1]])
	var card: bool = target[0] in ["bag", "deck"]
	if _picked.is_empty() or (target[0] == "bag" and _picked[0] == "bag" and target != _picked):
		if card: _pick(target)
		ELUiSounds.play(profile, PICK_SOUND if card else "")
		return
	place(target)
	_pick([])

## Puts the carried card at `target`: the two cards change places.
func place(target: Array) -> void:
	if _picked.is_empty() or target == _picked or not target[0] in ["bag", "deck"]: return
	var done := false
	if _picked[0] == "deck" and target[0] == "deck": done = _link.reorder_round_spells(_picked[1], target[1])
	elif _picked[0] != target[0]:
		var slot := int(_picked[1] if _picked[0] == "deck" else target[1])
		var from := int(_picked[1] if _picked[0] == "bag" else target[1])
		done = _link.swap_round_spell(slot, bag[from])
		if done: bag[from] = deck[slot]
	else: return
	_message.text = "" if done else profile.text("T_MB_SHOP_4_EQUAL_SPELLS_IN_DECK").strip_edges()
	ELUiSounds.play(profile, PICK_SOUND if done else ELUiSounds.ERROR)
	deck.assign(_link.round_preset().cards)

func _pick(target: Array) -> void:
	_picked = target
	if _cursor == null: return
	_cursor.queue_redraw()
	surface.queue_redraw()

func _draw_cursor() -> void:
	var icon: Texture2D = null
	if not _picked.is_empty(): icon = profile.card_icon((bag if _picked[0] == "bag" else deck)[_picked[1]])
	# The original's cursor becomes the icon; drawn here only without one.
	if ELCursorDriver.carry(profile, icon) or icon == null or _mouse.x < -500: return
	_cursor.draw_texture_rect(icon, Rect2(_mouse - ICON * 0.5, ICON), false)

func caption(control: String) -> String:
	return profile.text(str(_controls.get(control, {}).get("Text", "Ctrl" + control))).strip_edges()

func spec_name(code: String) -> String:
	if code == "NONE" or code.is_empty(): return ""
	return profile.text(str(profile.table("HeroesSpecs").get(code, {}).get("Name", code)))

func _label(control: String, value: String, font_size: int, align: HorizontalAlignment, color: Color) -> Label:
	var label := Label.new()
	label.name = control
	label.text = value
	label.horizontal_alignment = align
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.clip_text = true
	label.add_theme_font_override("font", serif_bold)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 1)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rect := design(control)
	canvas.add_child(label)
	ELMenuKit.place_text(label, rect)
	labels[control] = label
	return label

func cut(row: Dictionary, offset := Vector2.ZERO) -> Dictionary:
	var texture := profile.texture(_paths.get(row.get("Txt", ""), ""))
	if texture == null: return {}
	return {"texture": texture, "source": Rect2(row.TxtL, row.TxtT, row.TxtW, row.TxtH), "rect": Rect2(Vector2(row.ScrL, row.ScrT) + offset, Vector2(row.TxtW, row.TxtH))}

func design(control: String) -> Rect2:
	var row: Dictionary = _controls.get(control, {})
	return Rect2(Vector2(float(row.get("Left", 0)), float(row.get("Top", 0))) + OFFSET, Vector2(float(row.get("Width", 0)), float(row.get("Height", 0))))

func _layout() -> void:
	if canvas == null or size.y <= 0: return
	var factor := minf(size.x / DESIGN.x, size.y / DESIGN.y)
	canvas.scale = Vector2(factor, factor)
	canvas.position = ((size - DESIGN * factor) * 0.5).floor()
	queue_redraw()
	surface.queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.6))

func scroll_bag(delta: int) -> void:
	top_row = clampi(top_row + delta, 0, _last_row())
	_refresh_scroll()
	surface.queue_redraw()

func _last_row() -> int:
	return maxi(0, ceili(bag.size() / float(BAG_COLUMNS)) - BAG_ROWS)

func _refresh_scroll() -> void:
	buttons.RED_ScrollUp1.disabled = top_row <= 0
	buttons.RED_ScrollDown1.disabled = top_row >= _last_row()

## Canvas rectangle of a bag item (empty when scrolled out), deck slot or artifact.
func cell_rect(zone: String, index: int) -> Rect2:
	match zone:
		"bag":
			var row := index / BAG_COLUMNS - top_row
			if row < 0 or row >= BAG_ROWS: return Rect2()
			return Rect2(design("RED_BagBounds").position + INSET + Vector2(index % BAG_COLUMNS, row) * CELL, ICON)
		"deck": return Rect2(design("RED_ASpellsBounds1").position + INSET + Vector2(index % DECK_COLUMNS, index / DECK_COLUMNS) * CELL, ICON)
		"artifact": return Rect2(design("RED_ArtifactsBounds1").position + INSET + Vector2(index % ARTIFACT_COLUMNS, index / ARTIFACT_COLUMNS) * CELL, ICON)
		"race": return Rect2(design("RED_ArtifactsBounds1").position + Vector2(5 + index * (RACE_CELL.x + 5), 14), RACE_CELL)
	return Rect2()

## [zone, index] under a canvas point; index -1 for an empty cell.
func hit(at: Vector2) -> Array:
	for zone: String in ["bag", "deck", "artifact"]:
		var count: int = {"bag": bag.size(), "deck": deck.size(), "artifact": artifacts().size()}[zone]
		for index in count:
			if cell_rect(zone, index).has_point(at): return [zone, index]
	if _sealed != null:
		for index in ELSealed.COLOURS.size():
			if cell_rect("race", index).has_point(at): return ["race", index]
	return ["", -1]

## A skill with its level: name and picture are the same at every one.
func skill_name(code: String, rank: int) -> String:
	return profile.text(str(ELHeroSkills.definition(profile, code, rank).get("Name", code))) + " " + RANKS[clampi(rank, 0, 2)]

func artifacts() -> Array:
	var items: Array = hero.get("artifacts", [])
	return items.slice(0, 2 * ARTIFACT_COLUMNS)

func draw_surface(target: Control) -> void:
	for piece: Dictionary in _pieces: target.draw_texture_rect_region(piece.texture, piece.rect, piece.source)
	_draw_portrait(target)
	_draw_skills(target)
	for index in bag.size():
		if _picked == ["bag", index]: continue
		var rect := cell_rect("bag", index)
		if rect.size != Vector2.ZERO: _draw_icon(target, profile.card_icon(bag[index]), rect)
	for index in deck.size():
		if _picked == ["deck", index]: continue
		_draw_icon(target, profile.card_icon(deck[index]), cell_rect("deck", index))
	if _sealed != null: _draw_races(target)
	var items := artifacts()
	for index in items.size(): _draw_icon(target, profile.card_icon(_artifact_spell(items[index])), cell_rect("artifact", index))

func _draw_icon(target: Control, icon: Texture2D, rect: Rect2) -> void:
	if icon != null: target.draw_texture_rect(icon, rect, false)

func _artifact_spell(item: Variant) -> String:
	if item is Dictionary: return str(item.get("spell", ELSecondArtifacts.spell(profile, item)))
	return str(item)

func _draw_portrait(target: Control) -> void:
	var face := int(profile.table("HeroTemplates").get(str(hero.get("template", "")), {}).get("Face", -1))
	if face < 0: return
	var base := profile.portrait(face) as AtlasTexture
	if base == null or base.atlas == null: return
	var bounds := design("RED_PortraitBounds")
	# The hero bag's 75x53 crop from (14,8) of the 100x70 portrait cell.
	target.draw_texture_rect_region(base.atlas, bounds, Rect2(base.region.position + Vector2(14, 8), bounds.size))

## The four races with the cards of the pool each could use; one that cannot
## fill a deck is dark.
func _draw_races(target: Control) -> void:
	var open := _sealed.races()
	for index in ELSealed.COLOURS.size():
		var colour := ELSealed.COLOURS[index]
		var rect := cell_rect("race", index)
		var ink := Color.WHITE if colour in open else Color(0.4, 0.4, 0.4)
		var face := int(profile.table("HeroTemplates").get(ELDuelPresets.default_template(profile, colour), {}).get("Face", -1))
		var picture := profile.portrait(face) as AtlasTexture if face >= 0 else null
		if picture != null and picture.atlas != null:
			target.draw_texture_rect_region(picture.atlas, rect, Rect2(picture.region.position + Vector2(14, 8), Vector2(75, 53)), ink)
		target.draw_rect(rect.grow(1), TAN if colour == _sealed.faction else Color8(0x4a, 0x40, 0x30), false, 2.0)
		target.draw_string(serif_bold, Vector2(rect.position.x, rect.end.y + 20), str(ELSealed.playable(profile, _sealed.pool, colour)), HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 16, (WHITE if colour == _sealed.faction else TAN) * ink)

func _draw_skills(target: Control) -> void:
	var skills: Array = hero.get("skills", {}).keys()
	var sheet := profile.texture("Interface/Skills/icon_1")
	if sheet == null: return
	for index in mini(5, skills.size()):
		var code := str(skills[index])
		var icon_index := int(ELHeroSkills.definition(profile, code, int(hero.skills[code])).get("Icon", -1))
		if icon_index < 0: continue
		var box := Rect2(Vector2(design("RED_SkillsBounds").position.x + 4, design("RED_Skill%d" % (index + 1)).position.y + 3), Vector2(20, 20))
		target.draw_texture_rect_region(sheet, box, Rect2((icon_index / 5) * 50, (icon_index % 5) * 50, 50, 50))

func tooltip_at(at: Vector2) -> String:
	var target := hit(at)
	match target[0]:
		"bag": return card_tooltip(bag[target[1]])
		"deck": return card_tooltip(deck[target[1]])
		"race":
			var colour := ELSealed.COLOURS[target[1]]
			return "%s\n%s" % [ELRemakeText.t(ELCatalog.faction_name(colour), profile), ELRemakeText.t("Cards of the pool this race can use: %d", profile) % ELSealed.playable(profile, _sealed.pool, colour)]
		"artifact":
			var item: Variant = artifacts()[target[1]]
			if item is not Dictionary: return ELCombatRail.preset_artifact_tooltip(profile, str(item))
			var details: Dictionary = item.merged({"spell": _artifact_spell(item)})
			return ELCombatRail.artifact_tooltip(profile, details, ELSecondArtifacts.title(profile, details))
	var skills: Array = hero.get("skills", {}).keys()
	for index in mini(5, skills.size()):
		if design("RED_Skill%d" % (index + 1)).has_point(at):
			var code := str(skills[index])
			return ELHeroSkills.tooltip(profile, code, int(hero.skills[code]))
	var spec := str(hero.get("spec", "NONE"))
	if design("RED_ActiveSpec").has_point(at) and spec != "NONE":
		return profile.text(str(profile.table("HeroesSpecs").get(spec, {}).get("Desc", "")))
	return ""

func card_tooltip(card: String) -> String:
	var row: Dictionary = profile.table("CombatSpells").get(card, {})
	return profile.text(str(row.get("Name", card))) + "\n" + profile.card_description(card)

func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event.is_pressed() and (event as InputEventKey).keycode in [KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER]:
		get_viewport().set_input_as_handled()
		if _link == null: closed.emit()
		elif event.keycode == KEY_ESCAPE:
			_pick([])
			if _spec_list != null: _spec_list.hide()
		else: accept()

class Surface extends Control:
	var view

	func _draw() -> void:
		view.draw_surface(self)

	func _get_tooltip(at_position: Vector2) -> String:
		return view.tooltip_at(at_position)

## A button drawn from its CutParts rows (Free, Push, Light, Disabled); the
## scroll arrows are two strips each.
class PieceButton extends BaseButton:
	var parts: Dictionary = {}

	static func make(owner: ELRoundEndDuelView, control: String) -> PieceButton:
		var button := PieceButton.new()
		button.name = control
		button.focus_mode = Control.FOCUS_NONE
		ELUiSounds.bind(button, owner.profile, control)
		var states := {"normal": [["Free"], ["Light"]], "pressed": [["Push"], ["Light"]], "hover": [["Free", "Light"], []], "hover_pressed": [["Push", "Light"], []], "disabled": [["Disabled"], []]}
		var bounds := Rect2()
		var first := true
		for state: String in states:
			var list: Array = []
			for row: Dictionary in owner._rows.get(control, []):
				var required: Array = states[state][0]
				var excluded: Array = states[state][1]
				if not required.all(func(mask: String): return row.masks.has(mask)) or excluded.any(func(mask: String): return row.masks.has(mask)): continue
				var piece := owner.cut(row, ELRoundEndDuelView.OFFSET)
				if piece.is_empty(): continue
				list.append(piece)
				bounds = piece.rect if first else bounds.merge(piece.rect)
				first = false
			button.parts[state] = list
		if first: bounds = owner.design(control)
		button.position = bounds.position
		button.size = bounds.size
		for state: String in button.parts:
			for piece: Dictionary in button.parts[state]: piece.rect.position -= bounds.position
		return button

	func _draw() -> void:
		var mode := get_draw_mode()
		var list: Array = parts.normal
		if disabled: list = parts.disabled
		elif mode == DRAW_HOVER_PRESSED: list = parts.hover_pressed if not parts.hover_pressed.is_empty() else parts.pressed
		elif mode == DRAW_PRESSED: list = parts.pressed
		elif mode == DRAW_HOVER and not parts.hover.is_empty(): list = parts.hover
		for piece: Dictionary in list: draw_texture_rect_region(piece.texture, piece.rect, piece.source)
