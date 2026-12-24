class_name ELMissionLoadScreen
extends RefCounted
## The original SaveMissionScreen of both games in its two modes:
## load (Load game -> Campaign / Single in the first game; Campaign -> Load and
## Mission -> Load in the second; Load inside a running game) and save (Save
## inside a running game). The list shows the named saves of one edition and
## one kind (campaign games or single missions) under ИМЯ / ДАТА / ВРЕМЯ.
## Load mode selects the first row when the list opens; Load and Delete need a
## row. Save mode opens with an empty name field; clicking a row copies its
## name; Save asks T_MB_OVERWRITE when the name is taken and then closes the
## screen. Delete asks T_MB_DELETE_SAVE; Load inside a running game asks
## T_MB_LOAD_GAME. A double click is Enter (Load or Save); Back and Esc close
## the screen. The second game cleans the typed name and refuses a blank one
## with T_MB_WRONG_SAVE_NAME; the first keeps Save disabled while the name is
## blank. The originals' forbidden file-name characters are allowed (#114). Approximations: rows follow name order (the original
## lists its folder order), the date is dd.mm.yyyy and the time hh:mm (the
## original uses the Windows short date).
## The second game (update 1.03) sorts the list by a click on a column
## header (#440): SMSortRace (the four-colour button), SMSortName,
## SMSortDate and SMSortTime. The list opens unsorted. Each column keeps its
## own direction, which starts ascending and flips on every click of that
## column before it sorts, so the first click of a column sorts descending
## and the next ascending. No header shows the sort or its direction. Rows
## of equal key keep the unsorted order, reversed when descending. The race
## key is the row's marks (Red 1, Green 2, Blue 4, Black 8, White all four);
## names compare as CP1251 bytes, the time by hour and minute. The chosen
## row stays chosen and is scrolled into sight. The sort lasts while the
## game runs and applies whenever the list is filled again. Deviation: the
## original compares the date as its dd.MM.yy text (day of the month
## first); the remake sorts the date by calendar day. The first game's
## columns are plain captions without sorting.

## Rows follow the 26 px grid of the SaveMissionScreen list art.
const ROW := 26.0
## The grid painted by SaveMissionScreen, in panel-local coordinates.
## The registry calls its column controls SMCaption or SMSort depending on the install.
const GRID := Rect2(60, 83, 387, 416)
const COLUMNS := [Rect2(93, 58, 200, 24), Rect2(296, 58, 79, 24), Rect2(378, 58, 64, 24)]
const SORT_HEADERS := ["CtrlSMSortName", "CtrlSMSortDate", "CtrlSMSortTime"]
## Second-game sort buttons in column order (update 1.03 ids 0x512..0x515).
const SORT_CONTROLS := ["SMSortRace", "SMSortName", "SMSortDate", "SMSortTime"]
const SORT_RACE := 0
const SORT_NAME := 1
const SORT_DATE := 2
const SORT_TIME := 3
const EN_HEADERS := ["Name", "Date", "Time"]
const RU_HEADERS := ["Имя", "Дата", "Время"]
## SaveMissionScreen draws a 2x2 grid of 15x11 cuts from SAVE_PANEL_6 beside
## a row. The second game marks the saved hero's race (White uses all four
## marks); the first marks every race playing on the saved map.
const RACES := ["Red", "Green", "Blue", "Black"]
const RACE_CUTS := [Rect2(95, 12, 15, 11), Rect2(79, 0, 15, 11), Rect2(95, 0, 15, 11), Rect2(79, 12, 15, 11)]
## The scene capture rectangle, relative to SaveMissionScreen (the same
## place in both games' art).
const PREVIEW := Rect2(481, 60, 256, 192)
## Panel-local rectangles of controls the first game takes from CutParts only
## (its art is the second game's: the same pieces at the same places).
const FALLBACK := {"SMInfoBounds": Rect2(480, 278, 242, 219)}

var menu: ELFrontMenu
var entries: Array[Dictionary] = []
var selected := -1
var list: SaveList
## "load" or "save".
var mode := "load"
## The save category of this screen.
var kind := ELSaveSlots.KIND_SINGLE
## Shown over a running game: Load asks first, Save is possible.
var in_game := false
## Save mode: called with the cleaned name; returns "" or an error text.
var saver := Callable()
## Save mode: the running game's row (information box before a row is chosen).
var current: Dictionary = {}
var name_edit: LineEdit
## Second game: the sorted column (-1 unsorted) and each column's direction
## (true ascending).
var sort_column := -1
var sort_up: Array[bool] = [true, true, true, true]
## The rows as listed, before the sort.
var _listed: Array[Dictionary] = []
var _preview: TextureRect
var _previews := {}

func _init(owner: ELFrontMenu) -> void:
	menu = owner

func profile() -> ELProfile:
	return menu.profile

## Mode and kind for the next build_screen.
func prepare(next_mode: String, next_kind: String, running := false) -> void:
	mode = next_mode
	kind = next_kind
	in_game = running
	if not running:
		saver = Callable()
		current = {}

## Single-mission saves of this edition whose map the catalogue still knows.
static func saves(source: ELProfile, of_kind := ELSaveSlots.KIND_SINGLE) -> Array[Dictionary]:
	return ELSaveSlots.list(source, of_kind)

## "dd.mm.yyyy" and "hh:mm" of a file time in the local time zone.
static func stamp(unix: int) -> Array[String]:
	var bias := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var at := Time.get_datetime_dict_from_unix_time(unix + bias)
	return ["%02d.%02d.%04d" % [at.day, at.month, at.year], "%02d:%02d" % [at.hour, at.minute]]

static func race_marks(race: String) -> Array[int]:
	if race == "White": return [0, 1, 2, 3]
	var index := RACES.find(race)
	return [index] if index >= 0 else []

## The marks of a list row: the first game's map races or the second game's race.
static func row_marks(entry: Dictionary) -> Array[int]:
	var races: Variant = entry.get("races")
	if races is not Array: return race_marks(str(entry.get("race", "")))
	var marks: Array[int] = []
	for race: Variant in races:
		var index := RACES.find(race)
		if index >= 0 and not marks.has(index): marks.append(index)
	marks.sort()
	return marks

## The second game's sort key of a row under one column.
static func sort_key(entry: Dictionary, column: int) -> Variant:
	match column:
		SORT_RACE:
			var bits := 0
			for mark: int in row_marks(entry): bits |= 1 << mark
			return bits
		SORT_NAME: return ELEncyclopaedia.byte_order(str(entry.get("name", "")))
	var bias := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var at := Time.get_datetime_dict_from_unix_time(int(entry.get("modified", 0)) + bias)
	if column == SORT_DATE: return int(at.year) * 10000 + int(at.month) * 100 + int(at.day)
	return int(at.hour) * 60 + int(at.minute)

## Rows in list order sorted by a column (rows of equal key keep list order,
## reversed when descending); -1 leaves them as they are.
static func sorted(rows: Array[Dictionary], column: int, ascending: bool) -> Array[Dictionary]:
	if column < 0 or column >= SORT_CONTROLS.size(): return rows
	var keyed: Array = []
	for index in rows.size(): keyed.append([sort_key(rows[index], column), index])
	keyed.sort_custom(func(a: Array, b: Array) -> bool:
		if a[0] != b[0]: return (a[0] < b[0]) == ascending
		return (a[1] < b[1]) == ascending)
	var result: Array[Dictionary] = []
	for pair: Array in keyed: result.append(rows[pair[1]])
	return result

## The list of this screen's kind, read again unless only the sort changed,
## in the chosen sort (second game).
func _fill(reload := true) -> void:
	if reload: _listed = saves(profile(), kind)
	entries = sorted(_listed, sort_column, sort_up[sort_column]) if menu.edition == "el2" and sort_column >= 0 else _listed.duplicate()

## A sort button: the column's direction flips, the list is sorted again
## and the chosen row stays chosen, scrolled into sight.
func sort_by(column: int) -> void:
	if menu.edition != "el2" or column < 0 or column >= SORT_CONTROLS.size(): return
	sort_up[column] = not sort_up[column]
	sort_column = column
	var chosen := str(entries[selected].get("path", "")) if selected >= 0 and selected < entries.size() else ""
	_fill(false)
	selected = -1
	for index in entries.size():
		if not chosen.is_empty() and str(entries[index].get("path", "")) == chosen: selected = index
	if list != null and selected >= 0:
		if selected < list.offset: list.offset = selected
		elif selected >= list.offset + list.visible_rows(): list.offset = selected - list.visible_rows() + 1
		list.scroll(0)
	refresh()

func _rect(control: String) -> Rect2:
	var found := menu.control_rect(control)
	if found.size.x > 0 or not FALLBACK.has(control): return found
	var local: Rect2 = FALLBACK[control]
	return Rect2(local.position + menu.shift("SaveMissionScreen"), local.size)

func _button(control: String, action: Callable) -> ELFrontMenu.CutButton:
	var button := menu._square(control)
	if button != null: button.pressed.connect(action)
	return button

func build_screen() -> void:
	var caption := "SaveMissionText" if mode == "save" else "LoadMissionText"
	menu._label("caption", menu._caption(caption), _rect(caption), 18)
	var origin := menu.shift("SaveMissionScreen")
	list = SaveList.new()
	list.screen = self
	list.position = origin + GRID.position
	list.size = GRID.size
	if menu.edition in ["el1", "el2"]:
		list.race_sheet = menu.texture_named("SAVE_PANEL_6")
	if menu.edition == "el2": _button(SORT_CONTROLS[SORT_RACE], sort_by.bind(SORT_RACE))
	for index in COLUMNS.size():
		var column: Rect2 = COLUMNS[index]
		var label := menu._label("column%d" % index, _column_caption(index), Rect2(origin + column.position, column.size), 17)
		if menu.edition == "el2": _sort_header(index + 1, label, Rect2(origin + column.position, column.size))
		list.columns.append(Vector2(column.position.x - GRID.position.x, column.size.x))
	menu.canvas.add_child(list)
	menu.labels["list"] = list
	_preview = null
	_previews.clear()
	if menu.edition in ["el1", "el2"]:
		_preview = TextureRect.new()
		_preview.name = "SavePreview"
		_preview.position = menu.shift("SaveMissionScreen") + PREVIEW.position
		_preview.size = PREVIEW.size
		_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
		menu.canvas.add_child(_preview)
	var info := menu.control_rect("SMInfoBounds") if menu.control_rect("SMInfoBounds").size.x > 0 else menu.control_rect("SMInfo")
	if info.size.x <= 0: info = _rect("SMInfoBounds")
	menu._text_box(info.grow_individual(-6, -4, -4, -4), "", 16)
	var up := _button("SMScrollU", func(): list.scroll(-3))
	var down := _button("SMScrollD", func(): list.scroll(3))
	# Remake: a thumb in the arrows' empty track shows how long the list is.
	menu.labels["list_thumb"] = ELListThumb.for_list(menu.canvas, list, func() -> int: return entries.size(), up, down, ELListThumb.art(menu.profile))
	# The second game's info box: arrows and its scroller thumb.
	menu.text_arrows("SMInfoU", "SMInfoD")
	if mode == "save":
		_build_name_field()
		_button("SaveButton", save_chosen)
	else: _button("LoadButton", load_chosen)
	_button("SMDelete", ask_delete)
	_button("SaveMissionBack", close)
	_fill()
	selected = _first_selection()
	# The chosen row is scrolled into sight.
	if selected >= list.visible_rows(): list.scroll(selected - list.visible_rows() + 1)
	refresh()
	if mode == "save" and name_edit != null:
		_focus_name.call_deferred(name_edit.get_instance_id())

## A text sort button over its column caption (Controls PushButton with
## FontType Header): the caption lights under the pointer; the tooltip is the
## control's own.
func _sort_header(column: int, label: Label, rect: Rect2) -> void:
	var control: String = SORT_CONTROLS[column]
	var header := Button.new()
	header.name = control
	header.flat = true
	header.focus_mode = Control.FOCUS_NONE
	var clear := StyleBoxEmpty.new()
	for style in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]: header.add_theme_stylebox_override(style, clear)
	header.position = rect.position
	header.size = rect.size
	var tip := menu.text("CtrlTT" + control)
	if tip != "CtrlTT" + control: header.tooltip_text = tip.strip_edges()
	header.mouse_entered.connect(func(): label.add_theme_color_override("font_color", ELFrontMenu.INK_HOVER))
	header.mouse_exited.connect(func(): label.add_theme_color_override("font_color", ELFrontMenu.TITLE_INK))
	header.pressed.connect(sort_by.bind(column))
	menu.canvas.add_child(header)
	menu.buttons[control] = header

func _column_caption(index: int) -> String:
	var plain := "CtrlSMCaption%d" % (index + 1)
	var sort: String = SORT_HEADERS[index]
	for key: String in ([sort, plain] if menu.edition == "el2" else [plain, sort]):
		var caption := menu.text(key)
		if not caption.is_empty() and caption != key: return caption
	return RU_HEADERS[index] if ELRemakeText.language(profile()) == "ru" else ELRemakeText.t(EN_HEADERS[index], profile())

func _focus_name(id: int) -> void:
	var edit := instance_from_id(id) as LineEdit
	if is_instance_valid(edit) and edit.is_inside_tree(): edit.grab_focus()

## The name field: the second game's caption control left of it; the first
## game's caption ("Имя файла:", the edit control's own text) at the start of
## the edit rectangle, which begins right of the Delete button.
func _build_name_field() -> void:
	var rect := menu.control_rect("SaveMissionEdit")
	if menu.edition == "el2":
		menu._label("name_caption", menu._caption("SaveMissionNameStatic"), _rect("SaveMissionNameStatic"), 16, ELFrontMenu.TITLE_INK, HORIZONTAL_ALIGNMENT_RIGHT)
	else:
		var caption := menu._caption("SaveMissionEdit")
		var width := ceilf(menu.arial.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x) + 8.0
		menu._label("name_caption", caption, Rect2(rect.position, Vector2(width, rect.size.y)), 16, ELFrontMenu.TITLE_INK, HORIZONTAL_ALIGNMENT_LEFT)
		rect = Rect2(rect.position.x + width, rect.position.y, maxf(80.0, rect.size.x - width), rect.size.y)
	name_edit = LineEdit.new()
	name_edit.max_length = ELSaveSlots.MAX_NAME
	name_edit.add_theme_font_override("font", menu.arial)
	name_edit.add_theme_font_size_override("font_size", 16)
	name_edit.add_theme_color_override("font_color", ELFrontMenu.INK_HOVER)
	var field := StyleBoxFlat.new()
	field.bg_color = Color(0, 0, 0, 0.25)
	field.content_margin_left = 4
	for style in ["normal", "focus", "read_only"]: name_edit.add_theme_stylebox_override(style, field)
	name_edit.text_changed.connect(func(_text: String): _sync_save())
	name_edit.text_submitted.connect(func(_text: String): save_chosen())
	menu.canvas.add_child(name_edit)
	ELMenuKit.place_text(name_edit, rect)
	menu.labels["name"] = name_edit

func refresh() -> void:
	if not menu.screen in ELFrontMenu.SAVE_SCREENS: return
	if selected >= entries.size(): selected = -1
	var chosen := selected >= 0
	if menu.buttons.has("LoadButton"): menu.buttons.LoadButton.disabled = not chosen
	if menu.buttons.has("SMDelete"): menu.buttons.SMDelete.disabled = not chosen
	_sync_save()
	var row: Dictionary = entries[selected] if chosen else current
	if menu.text_box != null:
		menu.text_box.text = ELSaveSlots.info(profile(), row) if not row.is_empty() else ""
		menu.text_box.get_v_scroll_bar().value = 0
	if is_instance_valid(_preview):
		_preview.texture = row.get("preview") if not chosen else _saved_preview(row)
	if list != null: list.queue_redraw()

func _saved_preview(row: Dictionary) -> Texture2D:
	var path := str(row.get("path", ""))
	if not _previews.has(path):
		var image := ELSaveSlots.preview_image(row)
		_previews[path] = ImageTexture.create_from_image(image) if image != null else null
	return _previews[path]

## First game: Save only while the name has a non-space character.
func _sync_save() -> void:
	if not menu.buttons.has("SaveButton") or name_edit == null: return
	menu.buttons.SaveButton.disabled = menu.edition == "el1" and ELSaveSlots.clean_name("el1", name_edit.text).is_empty()

func choose_row(index: int) -> void:
	if index < 0 or index >= entries.size(): return
	selected = index
	if mode == "save" and name_edit != null and entries[index].type == ELSaveSlots.SLOT:
		name_edit.text = str(entries[index].name)
	refresh()

## Enter / double click: the default button of the mode.
func confirm() -> void:
	if mode == "save": save_chosen()
	else: load_chosen()

## Load: the chosen save resumes through the host. Inside a running game the
## original asks T_MB_LOAD_GAME first.
func load_chosen() -> void:
	if selected < 0 or selected >= entries.size(): return
	var row := entries[selected]
	if in_game:
		menu.duel_ui.show_message(menu.text("T_MB_LOAD_GAME").strip_edges(), func(): _load(row), true)
		return
	_load(row)

func _load(row: Dictionary) -> void:
	ELSaveSlots.remember(menu.edition, str(row.get("path", "")))
	if in_game:
		menu.leave_screen()
		menu.slot_chosen.emit(row)
		return
	if kind == ELSaveSlots.KIND_SINGLE and row.type != ELSaveSlots.PROGRESS:
		ELSingleScenario.SAVE = str(row.path)
		menu.single_load_requested.emit()
		return
	menu.slot_load_requested.emit(row)

## Save: second-game name rules, the overwrite question, then the host writes
## the slot and the screen closes.
func save_chosen() -> void:
	if mode != "save" or name_edit == null: return
	var cleaned := ELSaveSlots.clean_name(menu.edition, name_edit.text)
	if cleaned.is_empty():
		if menu.edition == "el2": menu.duel_ui.show_message(menu.text("T_MB_WRONG_SAVE_NAME").strip_edges(), Callable(), false, 320.0)
		return
	name_edit.text = cleaned
	if ELSaveSlots.exists(menu.edition, cleaned, kind):
		menu.duel_ui.show_message(menu.text("T_MB_OVERWRITE").strip_edges(), func(): _save(cleaned), true)
		return
	_save(cleaned)

func _save(cleaned: String) -> void:
	var error: String = saver.call(cleaned) if saver.is_valid() else "Saving is not available here."
	if not error.is_empty():
		menu.refuse(error, 300.0)
		_fill()
		refresh()
		return
	menu.leave_screen()

## The row a load list opens on: the save last made or loaded (player report
## #127), else the first; a save list opens with none chosen.
func _first_selection() -> int:
	if mode != "load" or entries.is_empty(): return -1
	var last := ELSaveSlots.last_used(menu.edition)
	if not last.is_empty():
		for index in entries.size():
			if str(entries[index].get("path", "")).simplify_path() == last.simplify_path(): return index
	return 0

func ask_delete() -> void:
	if selected < 0 or selected >= entries.size(): return
	var row := entries[selected]
	menu.duel_ui.show_message(menu.text("T_MB_DELETE_SAVE").strip_edges(), func():
		ELSaveSlots.remove(row)
		_fill()
		selected = _first_selection()
		refresh(), true)

func close() -> void:
	menu.go_back()

## Esc closes an open message box before it leaves the screen.
func escape() -> bool:
	if menu.duel_ui.message != null and is_instance_valid(menu.duel_ui.message):
		menu.duel_ui.close_message()
		return true
	return false

## Saved games: name, date and time under the SMCaption1..3 columns.
class SaveList extends Control:
	var screen: ELMissionLoadScreen
	var offset := 0
	var race_sheet: Texture2D
	## Per column: x from the list's left edge and width.
	var columns: Array[Vector2] = []

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		clip_contents = true

	func visible_rows() -> int:
		return int(size.y / ELMissionLoadScreen.ROW)

	func scroll(step: int) -> void:
		offset = clampi(offset + step, 0, maxi(0, screen.entries.size() - visible_rows()))
		queue_redraw()

	func row_rect(index: int) -> Rect2:
		var at := index - offset
		if at < 0 or at >= visible_rows(): return Rect2()
		return Rect2(Vector2(0, at * ELMissionLoadScreen.ROW), Vector2(size.x, ELMissionLoadScreen.ROW))

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_WHEEL_UP: scroll(-1)
			elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN: scroll(1)
			elif event.button_index == MOUSE_BUTTON_LEFT:
				var index := offset + int(event.position.y / ELMissionLoadScreen.ROW)
				if index < screen.entries.size():
					screen.choose_row(index)
					if event.double_click: screen.confirm()
			accept_event()

	func _draw() -> void:
		var font := screen.menu.arial
		for at in visible_rows():
			var index := offset + at
			if index >= screen.entries.size(): break
			var entry: Dictionary = screen.entries[index]
			var y := at * ELMissionLoadScreen.ROW
			if index == screen.selected: draw_rect(Rect2(0, y, size.x, ELMissionLoadScreen.ROW), Color(0.85, 0.7, 0.4, 0.22))
			if race_sheet != null:
				for mark: int in ELMissionLoadScreen.row_marks(entry):
					var source: Rect2 = ELMissionLoadScreen.RACE_CUTS[mark]
					var cell := Vector2(1 if mark < 2 else 17, y + 2 + (mark % 2) * 12)
					draw_texture_rect_region(race_sheet, Rect2(cell, source.size), source)
			var ink := ELFrontMenu.INK_HOVER if index == screen.selected else ELFrontMenu.BODY_INK
			var when := ELMissionLoadScreen.stamp(int(entry.modified))
			var cells: Array[String] = [str(entry.name), when[0], when[1]]
			for column in mini(columns.size(), cells.size()):
				var width := columns[column].y - 4
				var font_size := 15
				# The complete date and time must fit even with a wider system font.
				while column > 0 and font_size > 1 and font.get_string_size(cells[column], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > width:
					font_size -= 1
				var baseline := y + (ELMissionLoadScreen.ROW - font.get_height(font_size)) * 0.5 + font.get_ascent(font_size)
				draw_string(font, Vector2(columns[column].x + 2, baseline), cells[column], HORIZONTAL_ALIGNMENT_LEFT, width, font_size, ink)
