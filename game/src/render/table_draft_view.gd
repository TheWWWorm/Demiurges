class_name ELTableDraftView
extends ELRoundEndDuelView
## The draft of a round table on the second game's own Draft screen: the pack
## in hand on the left, what was taken so far on the right. A click marks a
## card and OK (or a second click) takes it; the mark can move until everybody
## has chosen. A marked card is taken when the time runs out.

const DRAFT := "Draft"
const DRAFT_BUTTONS := ["Draft_OK", "Draft_Surrender", "Draft_U1", "Draft_D1", "Draft_U2", "Draft_D2"]
## The Draft panel is 800 by 600 in the middle of the screen; everything is
## placed as on the deck screen and the whole canvas moved.
const SHIFT := Vector2(0, 70)
const COLUMNS := 6
const ROWS := 9
const SIDES := {"pack": "Draft_LeftBounds", "taken": "Draft_RightBounds"}
const BARS := {"pack": "Draft_Bar1", "taken": "Draft_Bar2"}

var table: ELRoundTable
## What was taken, sorted; the same entries as table.taken.
var own: Array[String] = []
var rows_down := {"pack": 0, "taken": 0}
var marked := -1
var _step := -1
var _leaving := false
var _thumb: Texture2D
var _status: Label
var _races: Label

func open(source: ELProfile, link: ELRoundTable) -> bool:
	profile = source
	table = link
	for definition: Dictionary in profile.table("InterfaceTextures").values():
		_paths[definition.get("Name", "")] = "Interface/" + str(definition.get("Path", "")).replace("\\", "/")
	for row: Dictionary in profile.table("Controls").values(): _controls[str(row.get("Name", ""))] = row
	for row: Dictionary in profile.table("CutParts").values():
		var control := str(row.get("Ctrl", ""))
		if control != DRAFT and control not in DRAFT_BUTTONS: continue
		var masks: Variant = row.get("Msk", [])
		var copy := row.duplicate()
		copy.masks = masks if masks is Array else ([] if masks == null or str(masks) == "None" else [masks])
		if not _rows.has(control): _rows[control] = []
		_rows[control].append(copy)
	if not _rows.has(DRAFT) or not _controls.has("Draft_LeftBounds"): return false
	for row: Dictionary in _rows[DRAFT]:
		# The other pieces are the frame around the panel on larger screens.
		if not row.masks.has("Last"): continue
		var piece := cut(row, OFFSET)
		if not piece.is_empty(): _pieces.append(piece)
	name = "TableDraft"
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	serif_bold = ELArtDropList.row_font()
	_thumb = ELArtDropList.thumb_art(profile)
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
	surface.gui_input.connect(_draft_input)
	canvas.add_child(surface)
	_label("Draft_HeaderLeft", caption("Draft_HeaderLeft"), 17, HORIZONTAL_ALIGNMENT_CENTER, TAN)
	_label("Draft_HeaderRight", caption("Draft_HeaderRight"), 17, HORIZONTAL_ALIGNMENT_CENTER, TAN)
	_label("Draft_Timeout", "", 24, HORIZONTAL_ALIGNMENT_CENTER, WHITE)
	_status = _line(Rect2(80, 546, 540, 20), 14, WHITE)
	_races = _line(Rect2(80, 566, 540, 18), 13, TAN)
	for control: String in DRAFT_BUTTONS:
		var button := PieceButton.make(self, control)
		var key := str(_controls.get(control, {}).get("ToolTip", ""))
		button.tooltip_text = "" if key.is_empty() else profile.text(key)
		canvas.add_child(button)
		buttons[control] = button
	buttons.Draft_OK.pressed.connect(accept)
	buttons.Draft_Surrender.pressed.connect(_leave)
	buttons.Draft_U1.pressed.connect(scroll.bind("pack", -1))
	buttons.Draft_D1.pressed.connect(scroll.bind("pack", 1))
	buttons.Draft_U2.pressed.connect(scroll.bind("taken", -1))
	buttons.Draft_D2.pressed.connect(scroll.bind("taken", 1))
	var tips := ELCombatTooltip.new()
	canvas.add_child(tips)
	tips.setup(profile)
	resized.connect(_layout)
	_layout()
	refresh()
	return true

func _line(rect: Rect2, font_size: int, ink: Color) -> Label:
	var label := _label("Draft_Timeout", "", font_size, HORIZONTAL_ALIGNMENT_CENTER, ink)
	labels.Draft_Timeout = canvas.get_node("Draft_Timeout")
	label.name = "Line%d" % int(rect.position.y)
	ELMenuKit.place_text(label, Rect2(rect.position + OFFSET, rect.size))
	return label

func _layout() -> void:
	super()
	if canvas != null: canvas.position += SHIFT * canvas.scale

func _entries(side: String) -> Array[String]:
	return table.pack if side == "pack" else own

func refresh() -> void:
	if table.step != _step or own.size() != table.taken.size():
		_step = table.step
		marked = -1
		rows_down.pack = 0
		var cards: Array[String] = []
		var learned: Array[String] = []
		for entry in table.taken: (learned if ELTableDraft.is_skill(entry) else cards).append(entry)
		learned.sort()
		own = ELSealed.sorted(profile, cards)
		own.append_array(learned)
		var pool := ELTableDraft.pool(table.taken)
		var parts := PackedStringArray()
		for colour in ELSealed.COLOURS: parts.append("%s %d" % [ELRemakeText.t(ELCatalog.faction_name(colour), profile), ELSealed.playable(profile, pool, colour)])
		_races.text = " · ".join(parts)
		_races.tooltip_text = ""
	if table.choice >= 0 and marked < 0: marked = table.choice
	scroll("pack", 0)
	scroll("taken", 0)
	tick()

func tick() -> void:
	var left := table.seconds_left()
	labels.Draft_Timeout.text = "%02d" % left
	labels.Draft_Timeout.add_theme_color_override("font_color", WHITE if left > 3 else Color8(0xff, 0x60, 0x40))
	# A marked card is taken rather than one the table would choose.
	if left <= 1 and marked >= 0 and table.choice != marked: table.pick(marked)
	buttons.Draft_OK.disabled = marked < 0 or table.choice == marked
	var text := ELRemakeText.t("Choice %d of %d.", profile) % [mini(table.step + 1, ELTableDraft.STEPS), ELTableDraft.STEPS]
	if _leaving: text = ELRemakeText.t("Press again to leave the table.", profile)
	elif table.choice >= 0:
		var slow := PackedStringArray()
		for seat in table.decided.size():
			if not table.decided[seat] and seat != table.seat: slow.append(table.seat_name(seat))
		if not slow.is_empty(): text += " " + ELRemakeText.t("Waiting for: %s", profile) % ", ".join(slow)
	else: text += " " + ELRemakeText.t("Take a card or a skill.", profile)
	_status.text = text

func _leave() -> void:
	if _leaving:
		surrendered.emit()
		return
	_leaving = true
	tick()

func accept() -> void:
	_leaving = false
	if marked >= 0 and table.choice != marked:
		table.pick(marked)
		surface.queue_redraw()

func _last(side: String) -> int:
	return maxi(0, ceili(_entries(side).size() / float(COLUMNS)) - ROWS)

func scroll(side: String, by: int) -> void:
	rows_down[side] = clampi(rows_down[side] + by, 0, _last(side))
	var number := "1" if side == "pack" else "2"
	buttons["Draft_U" + number].disabled = rows_down[side] <= 0
	buttons["Draft_D" + number].disabled = rows_down[side] >= _last(side)
	surface.queue_redraw()

func entry_rect(side: String, index: int) -> Rect2:
	var row: int = index / COLUMNS - rows_down[side]
	if row < 0 or row >= ROWS: return Rect2()
	return Rect2(design(SIDES[side]).position + INSET + Vector2(index % COLUMNS, row) * CELL, ICON)

func hit(at: Vector2) -> Array:
	for side: String in SIDES:
		for index in _entries(side).size():
			if entry_rect(side, index).has_point(at): return [side, index]
	return ["", -1]

func _thumb_rect(side: String) -> Rect2:
	var bar := design(BARS[side])
	var last := _last(side)
	if last == 0: return Rect2()
	return Rect2(bar.position + Vector2(1, roundf((bar.size.y - 12) * rows_down[side] / last)), ELArtDropList.THUMB_SOURCE.size)

func _draft_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		if event.button_mask & MOUSE_BUTTON_MASK_LEFT: _drag_bar(event.position)
		return
	if event is not InputEventMouseButton or not event.pressed: return
	var left: bool = event.position.x < OFFSET.x + 400
	match event.button_index:
		MOUSE_BUTTON_WHEEL_UP: scroll("pack" if left else "taken", -1)
		MOUSE_BUTTON_WHEEL_DOWN: scroll("pack" if left else "taken", 1)
		MOUSE_BUTTON_LEFT:
			var target := hit(event.position)
			if target[0] != "pack": return _drag_bar(event.position)
			_leaving = false
			if marked == target[1]: return accept()
			marked = target[1]
			ELUiSounds.play(profile, PICK_SOUND)
			tick()
			surface.queue_redraw()

func _drag_bar(at: Vector2) -> void:
	for side: String in BARS:
		var bar := design(BARS[side])
		if bar.has_point(at): scroll(side, roundi((at.y - bar.position.y) / bar.size.y * _last(side)) - rows_down[side])

func draw_surface(target: Control) -> void:
	for piece: Dictionary in _pieces: target.draw_texture_rect_region(piece.texture, piece.rect, piece.source)
	for side: String in SIDES:
		var list := _entries(side)
		for index in list.size():
			var rect := entry_rect(side, index)
			if rect.size == Vector2.ZERO: continue
			_draw_entry(target, list[index], rect)
			if side == "pack" and index == marked: target.draw_rect(rect.grow(1), Color8(0x70, 0xe0, 0x60) if table.choice == marked else WHITE, false, 3.0)
		var thumb := _thumb_rect(side)
		if thumb.size == Vector2.ZERO: continue
		if _thumb != null: target.draw_texture_rect_region(_thumb, thumb, ELArtDropList.THUMB_SOURCE)
		else: target.draw_rect(thumb, TAN)

func _draw_entry(target: Control, entry: String, rect: Rect2) -> void:
	if not ELTableDraft.is_skill(entry): return _draw_icon(target, profile.card_icon(entry), rect)
	var sheet := profile.texture("Interface/Skills/icon_1")
	var icon := int(ELHeroSkills.definition(profile, ELTableDraft.skill_code(entry), ELTableDraft.skill_rank(entry)).get("Icon", -1))
	if sheet == null or icon < 0: return
	target.draw_texture_rect_region(sheet, rect, Rect2((icon / 5) * 50, (icon % 5) * 50, 50, 50))
	target.draw_rect(rect, TAN, false, 1.0)
	# The picture is the same at every level, so the level stands on it.
	var level := RANKS[clampi(ELTableDraft.skill_rank(entry), 0, 2)]
	var wide := serif_bold.get_string_size(level, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 8.0
	var plate := Rect2(rect.end - Vector2(wide, 20), Vector2(wide, 20))
	target.draw_rect(plate, Color(0.05, 0.04, 0.03, 0.88))
	target.draw_rect(plate, TAN, false, 1.0)
	target.draw_string(serif_bold, Vector2(plate.position.x, plate.end.y - 4), level, HORIZONTAL_ALIGNMENT_CENTER, wide, 17, WHITE)

func tooltip_at(at: Vector2) -> String:
	var target := hit(at)
	if target[1] < 0: return ""
	var entry := _entries(target[0])[target[1]]
	if not ELTableDraft.is_skill(entry): return card_tooltip(entry)
	return ELHeroSkills.tooltip(profile, ELTableDraft.skill_code(entry), ELTableDraft.skill_rank(entry))

func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or not event.is_pressed() or (event as InputEventKey).keycode not in [KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE]: return
	get_viewport().set_input_as_handled()
	if event.keycode != KEY_ESCAPE: accept()
