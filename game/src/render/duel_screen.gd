class_name ELDuelScreen
extends RefCounted
## Original Duel mode front end on the ELFrontMenu canvas: the Duel screen
## (CDuelScreen), the hero/preset editor (EL1 CEditHeroScreen, EL2
## CEditPresetScreenA6) and the round-result / duel-summary panel. Layout comes
## from each edition's Controls and CutParts registries in the 1024 design;
## rules come from ELDuelPresets, ELDuelCosts and ELDuelMatch, which follow the
## original tables.
##
## Approximations: sort-button
## mapping (race / level / name, default level), the list's race marker, the
## editor's right-panel interaction (select + Buy/Back or double-click), EL2
## message boxes drawn procedurally (the MessageBox panel has no CutParts art). Artifacts follow
## the originals: EL1 Buy appends the artifact selected on the Artifacts tab
## and Back returns the one selected in the hero's strip; EL2 picks an
## artifact in one panel and drops it on the other (double-click and
## right-click are remake shortcuts).

const RANDOM_KEY := "T_RANDOM"
const GREY := Color(0.498, 0.498, 0.498)
const RED := Color("e05a48")
const RACE_COLOURS := {"Red": Color("d0503c"), "Green": Color("5aa848"), "Blue": Color("4a7ed8"), "Black": Color("9a9a9a")}
## Deck-list race tiles (30x23) on DUELS_PANEL_6, identical in both games; the
## level-sort icon (62,216) sits beside them.
const RACE_TILES := {"Black": Rect2(31, 193, 30, 23), "Blue": Rect2(62, 193, 30, 23), "Green": Rect2(0, 216, 30, 23), "Red": Rect2(31, 216, 30, 23)}
## Sort modes: 0 table order, 1 race, 2 resource level (the original default
## mode is 2; the button-to-mode mapping is an assumption).
const SORT_RACE := 1
const SORT_LEVEL := 2
const SORT_NAME := 3
## EL1 editor tabs (right panel) in EHRightCaption1..5 order.
const EL1_TABS := ["EHTabSpells", "EHTabSkills", "EHTabRunes", "EHTabArtifacts", "EHTabSpec"]
## EL1 tabs whose right panel is the 4x7 grid of 53 px cells (CSpellsView,
## CSkillsView and CArtefactsView: rows of 4, 7 shown, cells hit-tested at
## (548,140) + 53 px in EditHero).
const EL1_GRID_TABS := [0, 1, 3]
## EL1 right-panel geometry in EditHero coordinates (shifted by the panel):
## the Type7 grid's cell lines start at (547,138); the Type8 rows are the
## CSpecsView box (548,146)-(758,508) at 26 px per row (14 rows between the
## art's row lines).
const EL1_GRID_ORIGIN := Vector2(547, 138)
const EL1_GRID_CELL := 53.0
const EL1_GRID_SIZE := Vector2i(4, 7)
const EL1_ROWS_BOX := Rect2(548, 146, 210, 364)
const EL1_ROW := 26.0
## EL1 resource table: the art's black number boxes (selected item, preset
## cost, budget) in EditHero coordinates, one row of seven every 35 px (the
## original text columns' row step, 0x23).
const EL1_RESOURCE_BOXES := [Rect2(387, 148, 30, 18), Rect2(439, 148, 30, 18), Rect2(500, 148, 30, 18)]
const EL1_RESOURCE_STEP := 35.0
## EL2 list grids: the art's cell height (cells are 53 x 52 in
## EPAllSpellsBounds, EPAllSkillsBounds and EPAllArtifactsBounds).
const EL2_GRID_ROW := 52.0
## Pointer travel (design pixels) that turns a left press into a drag.
const DRAG_SLOP := 6.0

var menu: ELFrontMenu
## Duel screen settings per edition (kept while the game runs).
var settings: Dictionary = {}
var pool: Array[Dictionary] = []
var rejected: Array = []
var list: PresetList
## Editor session: {preset, source, view_only, tab, slot, item, art, owned}.
## `art` is the picked entry of the EL2 artifact list, `owned` the selected
## artifact in the hero's strip (index into preset.artifacts).
var edit: Dictionary = {}
var right_items: Array = []
## The second game's right-panel lists (ItemList grids over the panel art).
var right_list: ItemList
## The first game's right panel (ChoiceView over the Type7 grid or Type8 rows).
var choice_view: ChoiceView
## Remake drag and drop between the editor's panels: the carried item
## ({source, value, icon, text, press, at, moving}), the panels that take a
## drop ({control, zone}) and the icon under the pointer.
var carry: Dictionary = {}
## Second game, Spells tab: a deck or reserve card picked up by a click, as in
## the original editor, {zone: "book" or "reserve", index, card}, or {}. A
## picked available spell is the list's selection (edit.item).
var held: Dictionary = {}
const SELECT_SOUND := "Buttons/Select3.wav"
const ERROR_SOUND := "Buttons/Error.wav"
var drop_zones: Array = []
var _ghost: DragGhost
var book_view: Control
var name_edit: LineEdit
var message: Control
## Round panel data: {match, final}.
var round_info: Dictionary = {}
## Hot seat: -1 off, 0 while player 1 chooses,
## 1 while player 2 chooses. Each player picks only their own hero, in the
## "your hero" slot; player 2 cannot change the level, rounds or arena.
var hot_stage := -1
## Player 1's stored choice: preset id ("" = Random) and portrait template.
var hot_first: Dictionary = {}
var _random_portrait: Texture2D
## The mounted game with the Allods books beside its own races while Evil
## Islands is switched on (ELAllodsProfile.for_duels), and the game it is for.
var _books: ELAllodsProfile
var _books_host: ELProfile
var _photographing := false
var _photo_progress: Array[Callable] = []
signal photographed
## Shows the usual loading screen until the Allods pictures are ready
## (ELDuelView._allods_pictures), set by the game.
var wait_for_pictures := Callable()

func _init(owner: ELFrontMenu) -> void:
	menu = owner
	menu.gui_input.connect(_backdrop_input)

func reset() -> void:
	_drop_held()
	edit.clear()
	_random_portrait = null
	leave_hot_seat()

## The mounted game, or its Allods overlay: the same tables with the Allods
## rows added.
func profile() -> ELProfile:
	return _books if _books != null and _books_host == menu.profile else menu.profile

## Looks for the Allods books again; called when a duel page is opened.
func find_books() -> void:
	_books_host = menu.profile
	_books = ELAllodsProfile.for_duels(menu.profile)

func _allods(faction: String) -> bool:
	return faction == ELAllodsProfile.COLOR and profile() is ELAllodsProfile

func _say(value: String) -> String:
	return ELAllodsText.say(value, ELRemakeText.language(menu.profile) == "ru")

## The Allods pictures are models photographed one a frame. The first Duel
## screen starts that behind its back; it stays with the overlay afterwards.
## `progress` is called with the number done and the total.
func photograph(progress := Callable()) -> void:
	var books := _books
	if books == null or books.photographed() or DisplayServer.get_name() == "headless": return
	if progress.is_valid(): _photo_progress.append(progress)
	if _photographing:
		await photographed
		return
	_photographing = true
	await ELAllodsStudio.prepare(menu, books, func(done: int, total: int):
		for listener: Callable in _photo_progress:
			if listener.is_valid(): listener.call(done, total)
		# The heroes come first: show each as it arrives.
		if done <= books.leaders.size() and menu.screen == "duel": update_screen())
	books._icons.clear()
	_photo_progress.clear()
	_photographing = false
	photographed.emit()
	if menu.screen == "duel": update_screen()

## Runs `action`, for an Allods hero once its pictures are there.
func _when_pictured(faction: String, action: Callable) -> void:
	if _allods(faction) and not _books.photographed() and wait_for_pictures.is_valid() and DisplayServer.get_name() != "headless": await wait_for_pictures.call()
	action.call()

## A card's picture; a prepared rune shows its stone on it.
func card_picture(code: String) -> Texture2D:
	if ELAllodsRunes.is_version(code) and profile() is ELAllodsProfile: return (profile() as ELAllodsProfile).rune_icon(code)
	return profile().card_icon(code)

func _shipped() -> Array[Dictionary]:
	var result := ELDuelPresets.shipped(profile())
	if profile() is ELAllodsProfile: result.append_array((profile() as ELAllodsProfile).presets())
	return result

func el1() -> bool:
	return menu.edition == "el1"

func state() -> Dictionary:
	# The hot-seat screen keeps its own settings beside the single-player ones.
	var key := menu.edition + (":hot" if hot_stage >= 0 else "")
	if not settings.has(key):
		settings[key] = {"arena": 0, "level": 1, "rounds": 1, "picks": ["", ""], "portraits": [-1, -1], "sort": SORT_LEVEL, "filter": false, "target": 0}
	return settings[key]

# --- Hot seat --------------------------------------------------------------------

## Default player names. The originals ask for CtrlDUHotSeatPlayer1/2; the
## first game's text table has them only as T_DUHotSeatPlayer1/2, which the
## remake uses instead.
func hot_name(player: int) -> String:
	for pattern: String in ["CtrlDUHotSeatPlayer%d", "T_DUHotSeatPlayer%d"]:
		var key := pattern % (player + 1)
		var value := profile().text(key)
		if value != key and not value.is_empty(): return value
	return "Player %d" % (player + 1)

## "Ход игрока %d" / "Waiting for player %d" (T_MB_HOT_SEAT_DUEL_WAIT).
func hot_wait_text(player: int) -> String:
	return profile().text("T_MB_HOT_SEAT_DUEL_WAIT").replace("%d", str(player + 1))

## MultiplayerStart -> HotSeat (EL1, EL2), and the
## return after a hot-seat duel: the Duel screen for player 1 with both
## choices back to Random and the "player 1" box.
func start_hot_seat() -> void:
	hot_stage = 0
	hot_first = {}
	_reset_hot_picks()
	menu.show_screen("duel")
	show_message(hot_wait_text(0))

func leave_hot_seat() -> void:
	hot_stage = -1
	hot_first = {}

func _reset_hot_picks() -> void:
	var s := state()
	s.picks = ["", ""]
	s.portraits = [-1, -1]
	s.target = 0

func art_exclude(target: String) -> Array:
	if target != "duel_editor" or edit.is_empty(): return []
	var result: Array = []
	# The race picture (Phase1..4 pieces) is drawn above the frame by the editor.
	for index in 4: result.append("Phase%d" % (index + 1))
	# The original EL1 editor shows the Type7 cell grid with the
	# Spells, Skills and Artifacts views and the Type8 rows with the
	# Specialisations view; its Runes tab has no list (runes are bought on the
	# spellbook's selected spell), the remake's rune list uses the rows.
	if el1(): result.append("Type8" if int(edit.tab) in EL1_GRID_TABS else "Type7")
	else: result.append("Type1" if edit.tab == 0 else "Type2")
	return result

# --- Shared helpers -----------------------------------------------------------

## Control rectangle in the 1024 layout. Nested panels (EHSkillsView,
## EHSpecView) inherit the shifts of their whole parent chain.
func _rect(control: String) -> Rect2:
	var rect := menu.control_rect(control)
	var parent := String(menu._controls.get(control, {}).get("Parent", ""))
	var outer := String(menu._controls.get(parent, {}).get("Parent", ""))
	var guard := 0
	while not outer.is_empty() and outer != "Desktop" and menu._controls.has(outer) and guard < 8:
		var row: Dictionary = menu._controls[outer]
		rect.position += Vector2(float(row.get("ShiftX", 0)), float(row.get("ShiftY", 0)))
		outer = String(row.get("Parent", ""))
		guard += 1
	return rect

func _font_size(control: String, fallback := 17) -> int:
	var size := int(menu._controls.get(control, {}).get("FontSize", fallback))
	return size if size > 0 else fallback

func _text(control: String, value: Variant = null, color := ELFrontMenu.TITLE_INK, align := HORIZONTAL_ALIGNMENT_CENTER, rect := Rect2()) -> Label:
	if rect.size == Vector2.ZERO: rect = _rect(control)
	if rect.size == Vector2.ZERO: return null
	var shown: String = menu._caption(control) if value == null else str(value)
	var label := menu._label(control, shown, rect, mini(_font_size(control), 18), color, align)
	label.clip_text = true
	return label

func _button(control: String, action: Callable) -> ELFrontMenu.CutButton:
	var button := menu._square(control)
	if button != null: button.pressed.connect(action)
	return button

## A cut button inside a nested panel (EHEquipScrL/R in EHArtifactsView): the
## shifts of the whole parent chain apply, as for _rect.
func _nested_button(control: String, action: Callable) -> ELFrontMenu.CutButton:
	var offset := menu.shift(control)
	offset += _rect(control).position - menu.control_rect(control).position
	var button := ELFrontMenu.CutButton.make(menu, control, offset)
	if button == null: return null
	menu.canvas.add_child(button)
	menu.buttons[control] = button
	button.pressed.connect(action)
	return button

## Original auto-repeat buttons (AutoButton): repeat while held.
func _auto(control: String, action: Callable) -> ELFrontMenu.CutButton:
	var button := menu._square(control)
	if button == null: return null
	var timer := Timer.new()
	button.add_child(timer)
	button.button_down.connect(func():
		action.call()
		timer.start(0.4))
	button.button_up.connect(timer.stop)
	timer.timeout.connect(func():
		if not button.is_pressed(): timer.stop()
		elif not button.disabled:
			action.call()
			timer.start(0.07))
	return button

## A caption drawn on an original button (New/Edit/Delete, tabs).
func _caption_on(button: Control, value: String, size_px := 18, color := ELFrontMenu.INK) -> Label:
	if button == null: return null
	var label := Label.new()
	label.text = value
	label.size = button.size
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", menu.arial)
	# A caption wider than its button (a long translation) is shrunk to fit.
	var width := menu.arial.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	if width > button.size.x - 8.0 and width > 0.0: size_px = maxi(9, floori(size_px * (button.size.x - 8.0) / width))
	label.add_theme_font_size_override("font_size", size_px)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 1)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(label)
	return label

func _between(left: Control, right: Control) -> Rect2:
	if left == null or right == null: return Rect2()
	return Rect2(Vector2(left.position.x + left.size.x, left.position.y), Vector2(right.position.x - left.position.x - left.size.x, left.size.y))

func _value(key: String, value: String, rect: Rect2, size_px := 17) -> Label:
	var label := menu._label(key, value, rect, size_px, ELFrontMenu.INK_HOVER)
	label.clip_text = true
	return label

func _art_rect(group: String, mask: String) -> Rect2:
	var found := menu.rows(group, [mask])
	if found.is_empty(): return Rect2()
	return Rect2(Vector2(found[0].ScrL, found[0].ScrT) + menu.shift(group), Vector2(found[0].TxtW, found[0].TxtH))

func _transparent(item_list: ItemList) -> void:
	for style in ["panel", "focus"]: item_list.add_theme_stylebox_override(style, StyleBoxEmpty.new())
	var selected := StyleBoxFlat.new()
	selected.bg_color = Color(0.85, 0.7, 0.4, 0.22)
	for style in ["selected", "selected_focus", "cursor", "cursor_unfocused"]: item_list.add_theme_stylebox_override(style, selected)
	var hovered := StyleBoxFlat.new()
	hovered.bg_color = Color(1, 1, 1, 0.06)
	item_list.add_theme_stylebox_override("hovered", hovered)
	item_list.add_theme_font_override("font", menu.arial)
	item_list.add_theme_font_size_override("font_size", 15)
	item_list.add_theme_color_override("font_color", ELFrontMenu.BODY_INK)
	item_list.add_theme_color_override("font_selected_color", ELFrontMenu.INK_HOVER)
	item_list.add_theme_color_override("font_hovered_color", ELFrontMenu.INK_HOVER)
	item_list.add_theme_constant_override("v_separation", 2)
	item_list.get_v_scroll_bar().modulate = Color(1, 1, 1, 0)
	item_list.focus_mode = Control.FOCUS_NONE

## Keeps a pair of original scroll arrows inactive where their list cannot
## move further, as the original draws them (#304): `can_up` and `can_down`
## are checked every frame while the screen shows.
func _arrow_states(up: ELFrontMenu.CutButton, down: ELFrontMenu.CutButton, can_up: Callable, can_down: Callable) -> void:
	if up == null and down == null: return
	var watch := ArrowWatch.new()
	watch.pairs = [[up, can_up], [down, can_down]]
	(up if up != null else down).add_child(watch)

static func _list_can(item_list: ItemList, direction: int) -> bool:
	if item_list == null: return false
	var bar := item_list.get_v_scroll_bar()
	if bar.max_value - bar.page <= bar.min_value + 0.5: return false
	return bar.value > bar.min_value + 0.5 if direction < 0 else bar.value < bar.max_value - bar.page - 0.5

func _scroll(item_list: ItemList, rows: int) -> void:
	if item_list == null: return
	var bar := item_list.get_v_scroll_bar()
	bar.value = clampf(bar.value + rows * float(item_list.get_meta("row_height", 24.0)), bar.min_value, bar.max_value)

# --- Drag and drop (remake) ----------------------------------------------------
# The originals move items by click and Buy/Back or by double-click. The remake
# also carries them: a left press on an item that travels more than DRAG_SLOP
# design pixels drags it; released over another panel it does what that
# panel's click rule does with it, released anywhere else it goes back. Touch
# drags arrive as the same left drag (ELTouchInput).

## A transparent control covering a design rectangle, for a drop zone or drag
## source without its own control.
func _zone_control(rect: Rect2) -> Control:
	var zone := Control.new()
	zone.mouse_filter = Control.MOUSE_FILTER_PASS
	zone.position = rect.position
	zone.size = rect.size
	menu.canvas.add_child(zone)
	return zone

func _drop_zone(control: Control, zone: String) -> void:
	if control != null: drop_zones.append({"control": control, "zone": zone})

## Items under a press in `control` can be carried; `pick` returns the item
## at a local point ({value, icon, text}) or {} for none.
func _drag_source(control: Control, source: String, pick: Callable) -> void:
	if control == null: return
	control.gui_input.connect(func(event: InputEvent): _drag_input(control, source, pick, event))

func canvas_point(control: Control, local: Vector2) -> Vector2:
	return menu.canvas.get_global_transform().affine_inverse() * (control.get_global_transform() * local)

func _drag_input(control: Control, source: String, pick: Callable, event: InputEvent, click_on_release := false) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			carry = {}
			if (event.double_click and not click_on_release) or edit.is_empty() or edit.view_only: return
			var item: Dictionary = pick.call(event.position)
			if item.is_empty(): return
			carry = item.duplicate()
			carry.source = source
			carry.press = canvas_point(control, event.position)
			carry.at = carry.press
			carry.moving = false
		elif not carry.is_empty():
			var item := carry
			carry = {}
			_show_ghost()
			if bool(item.moving): drop_carried(item, canvas_point(control, event.position))
	elif event is InputEventMouseMotion and not carry.is_empty():
		if not (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
			carry = {}
			_show_ghost()
			return
		carry.at = canvas_point(control, event.position)
		if not bool(carry.moving) and carry.at.distance_to(carry.press) > DRAG_SLOP:
			carry.moving = true
			if not held.is_empty(): _drop_held()
			# The press already picked a second-game available spell up on the cursor (the
			# original's click rule); the drag carries it alone, or two pictures would follow
			# the pointer.
			if source == "choice" and _el2_spells() and not _carried_spell().is_empty():
				_drop_choice()
				update_editor()
		if bool(carry.moving): _show_ghost()

func _show_ghost() -> void:
	if _ghost == null or not is_instance_valid(_ghost):
		if carry.is_empty(): return
		_ghost = DragGhost.new()
		_ghost.screen = self
		_ghost.size = ELFrontMenu.DESIGN
		menu.canvas.add_child(_ghost)
	_ghost.move_to_front()
	_ghost.queue_redraw()

## The drop zone under a design point: {zone, control, local} or {}.
func zone_at(point: Vector2) -> Dictionary:
	var global := menu.canvas.get_global_transform() * point
	for at in range(drop_zones.size() - 1, -1, -1):
		var control: Control = drop_zones[at].control
		if not is_instance_valid(control) or not control.is_visible_in_tree(): continue
		var local := control.get_global_transform().affine_inverse() * global
		if Rect2(Vector2.ZERO, control.size).has_point(local): return {"zone": drop_zones[at].zone, "control": control, "local": local}
	return {}

## A carried item released at a design point follows the target panel's rules.
func drop_carried(item: Dictionary, point: Vector2) -> bool:
	var hit := zone_at(point)
	if hit.is_empty() or edit.is_empty() or edit.view_only: return false
	if hit.zone == item.source and hit.zone != "book": return false
	var zone: String = hit.zone
	var tab := int(edit.tab)
	var done := false
	match String(item.source):
		"choice":
			var index := int(item.value)
			if index < 0 or index >= right_items.size(): return false
			var entry: Dictionary = right_items[index]
			match "%s>%s" % [entry.action, zone]:
				"add_spell>book": done = act("place_spell", [entry.value, hit.control.slot_at(hit.local)])
				"add_spell>reserve": done = act("spell_to_reserve", entry.value)
				"add_rune>book":
					var slot: int = hit.control.slot_at(hit.local)
					done = act("add_rune", slot if slot >= 0 else entry.value)
				"add_skill>skills", "set_spec>skills": done = act(entry.action, entry.value)
				"add_artifact>strip": done = buy_artifact(entry.value)
				"put_rune>strip": done = put_rune(rune_slot(), entry.value)
				"put_rune>book", "put_rune>cards":
					var card: int = hit.control.slot_at(hit.local)
					done = card >= 0 and put_rune(card, entry.value)
		"artifacts":
			var choices := artifact_choices()
			if zone == "strip" and int(item.value) >= 0 and int(item.value) < choices.size(): done = buy_artifact(choices[int(item.value)])
		"book":
			if zone == "book": done = act("reorder_book", [item.value, hit.control.slot_at(hit.local)])
			elif zone == "reserve": done = act("deck_to_reserve", int(item.value))
			elif zone == "choice" and tab == 2 and el1(): done = act("remove_rune", int(item.value))
			elif zone == "choice" and tab == 0: done = act("remove_slot", int(item.value))
		"reserve":
			# On an occupied deck slot the two spells change places (the
			# slot's spell goes to the reserve); elsewhere on the deck the
			# spell is added.
			if zone == "book":
				var slot: int = hit.control.slot_at(hit.local)
				done = act("reserve_to_slot", [item.value, slot]) if slot >= 0 else act("reserve_to_deck", item.value)
			elif zone == "choice": done = act("remove_reserve", item.value)
		"rune":
			# Off its card, and onto the one it was let go over.
			if zone == "strip": return false
			var card: int = hit.control.slot_at(hit.local) if zone in ["book", "cards"] else -1
			done = move_rune(rune_slot(), item.value, card)
		"strip":
			if (el1() and zone == "choice" and tab == 3) or (not el1() and zone == "artifacts"):
				edit.owned = int(item.value)
				done = return_artifact()
		"skills":
			if zone == "choice" and tab == 1: done = act("remove_skill", item.value)
	if done:
		edit.item = -1
		edit.slot = -1
		edit.art = -1
		clear_choice()
		update_editor()
	return done

## The picked right-panel item is let go (after a drop or a book placement).
func clear_choice() -> void:
	if right_list != null and is_instance_valid(right_list): right_list.deselect_all()
	if choice_view != null and is_instance_valid(choice_view): choice_view.queue_redraw()
	var all: Variant = menu.labels.get("all_artifacts")
	if all is ItemList and is_instance_valid(all): all.deselect_all()

## The item of an ItemList at a local point.
func _list_item(item_list: ItemList, local: Vector2) -> Dictionary:
	var index := item_list.get_item_at_position(local, true)
	if index < 0: return {}
	return {"value": index, "icon": item_list.get_item_icon(index)}

## An owned skill under a local point of the skills zone (EL1: the EHSkill
## rows with their icons; EL2: the 26 px rows of EPSkillsBounds).
func _carried_skill(control: Control, local: Vector2) -> Dictionary:
	var p := editor_preset()
	var codes: Array = p.get("skills", {}).keys()
	codes.sort()
	var row := -1
	if el1():
		var point := canvas_point(control, local)
		for i in 5:
			if _rect("EHSkill%d" % (i + 1)).grow_individual(28, 5, 4, 5).has_point(point): row = i
	else:
		row = int(local.y / 26.0)
	if row < 0 or row >= codes.size(): return {}
	var code: String = codes[row]
	return {"value": code, "icon": ELBuildingMessageView.skill_icon(profile(), code, int(p.skills[code])), "text": skill_name(code, int(p.skills[code]))}

## EL1 right panel: a click picks, a double click buys (runes: the clicked
## book slot's row).
func choice_selected(index: int) -> void:
	if int(edit.tab) == 2: edit.slot = index
	if rune_mode(): pick_rune(-1 if int(edit.item) == index else index)
	else: edit.item = index
	update_editor()
	if choice_view != null: choice_view.queue_redraw()

func choice_activated(index: int) -> void:
	edit.item = index
	if int(edit.tab) == 2: edit.slot = index
	buy()

static func _roman(value: int) -> String:
	return ["", "I", "II", "III", "IV", "V"][clampi(value, 0, 5)]

func preset_name(preset: Dictionary) -> String:
	return String(preset.get("name", "")) if not preset.is_empty() else profile().text(RANDOM_KEY)

# --- Duel screen ---------------------------------------------------------------

func refresh_pool() -> void:
	rejected.clear()
	find_books()
	pool.assign(_shipped() + ELDuelPresets.load_user(profile(), rejected))

func pick(side: int) -> Dictionary:
	var id := String(state().picks[side])
	return {} if id.is_empty() else ELDuelPresets.find(pool, id)

func arenas() -> Array[String]:
	return ELDuelMatch.arenas(profile()) + ELAllodsArenas.offered(profile())

## The chosen entry, 0 for Random: also when the chosen arena is gone because
## Evil Islands was switched off.
func arena_index() -> int:
	var index := int(state().arena)
	return index if index <= arenas().size() else 0

func arena_id() -> String:
	var index := arena_index()
	return ELDuelMatch.RANDOM if index == 0 else arenas()[index - 1]

func arena_label() -> String:
	var index := arena_index()
	if index == 0: return profile().text(RANDOM_KEY)
	var id := arenas()[index - 1]
	if ELAllodsArenas.PLACES.has(id): return ELAllodsArenas.title(id)
	return profile().text(String(profile().table("ScenesNames").get(id, {}).get("ELKName", id)))

## Random-hero portrait: the "?" art the original draws for an empty side
## (EL1: texture EDIT_HERO_PANEL_12, source 221,105 and 221,155,
## two 35x50 halves placed side by side). The texture is identical in EL2.
func random_portrait() -> Texture2D:
	if _random_portrait != null: return _random_portrait
	var sheet := menu.texture_named("EDIT_HERO_PANEL_12")
	if sheet == null: return null
	var source := ELIconUpscale.image_of(sheet)
	if source == null: return null
	source = source.duplicate()
	if source.is_compressed(): source.decompress()
	source.clear_mipmaps()
	source.convert(Image.FORMAT_RGBA8)
	var image := Image.create(70, 50, false, Image.FORMAT_RGBA8)
	image.blit_rect(source, Rect2i(221, 105, 35, 50), Vector2i.ZERO)
	image.blit_rect(source, Rect2i(221, 155, 35, 50), Vector2i(35, 0))
	_random_portrait = ImageTexture.create_from_image(image)
	return _random_portrait

## Eligible cosmetic portraits of a race: non-quest templates of that colour.
func portraits(faction: String) -> Array[String]:
	var result: Array[String] = []
	var rows := profile().table("HeroTemplates")
	for key: String in rows:
		if String(rows[key].get("Color", "")) == faction and String(rows[key].get("Quest", "")) != "Yes": result.append(key)
	return result

func template(side: int) -> String:
	var preset := pick(side)
	if preset.is_empty(): return ""
	var index := int(state().portraits[side])
	var list_of := portraits(String(preset.faction))
	return list_of[index] if index >= 0 and index < list_of.size() else ""

## Visible list rows: Random first, then the presets in the chosen order.
## The original (EL1, EL2) walks its preset list (registry
## `DuelPresets` order, then user files) and sorts it with the STL introsort on
## a single key: race, resource level or name (byte compare).
## The sort is unstable, so equal keys keep the order that algorithm leaves;
## `stl_sort` reproduces it (checked against both games' Duel captures).
func rows() -> Array[Dictionary]:
	var s := state()
	var shown: Array = []
	for preset: Dictionary in pool:
		if s.filter and int(preset.resource_level) != int(s.level): continue
		shown.append(preset)
	match int(s.sort):
		SORT_RACE:
			var order := ELDuelPresets.races(profile())
			stl_sort(shown, func(a: Dictionary, b: Dictionary) -> bool: return order.find(String(a.faction)) < order.find(String(b.faction)))
		SORT_LEVEL: stl_sort(shown, func(a: Dictionary, b: Dictionary) -> bool: return int(a.resource_level) < int(b.resource_level))
		SORT_NAME: stl_sort(shown, func(a: Dictionary, b: Dictionary) -> bool: return String(a.name) < String(b.name))
	var result: Array[Dictionary] = [{}]
	for preset: Dictionary in shown: result.append(preset)
	return result

## The games' std::sort: introsort with
## median-of-three pivots, recursion on the right part, depth limit
## 2*floor(log2 n) (heap sort past it), then insertion sort of the first 16
## and unguarded insertion of the rest. In place, same `less` contract.
static func stl_sort(items: Array, less: Callable) -> void:
	var n := items.size()
	if n < 2: return
	var depth := 0
	var k := n
	while k != 1:
		k >>= 1
		depth += 1
	_introsort(items, 0, n, depth * 2, less)
	if n > 16:
		_insertion(items, 0, 16, less)
		for i in range(16, n): _linear_insert(items, i, less)
	else:
		_insertion(items, 0, n, less)

static func _introsort(items: Array, first: int, last: int, depth: int, less: Callable) -> void:
	while last - first > 16:
		if depth == 0:
			_heap_sort(items, first, last, less)
			return
		depth -= 1
		var a: Variant = items[first]
		var b: Variant = items[first + (last - first) / 2]
		var c: Variant = items[last - 1]
		var pivot: Variant
		if less.call(a, b): pivot = b if less.call(b, c) else (c if less.call(a, c) else a)
		else: pivot = a if less.call(a, c) else (c if less.call(b, c) else b)
		var lo := first
		var hi := last
		while true:
			while less.call(items[lo], pivot): lo += 1
			hi -= 1
			while less.call(pivot, items[hi]): hi -= 1
			if lo >= hi: break
			var swap: Variant = items[lo]
			items[lo] = items[hi]
			items[hi] = swap
			lo += 1
		_introsort(items, lo, last, depth, less)
		last = lo

static func _insertion(items: Array, first: int, last: int, less: Callable) -> void:
	for i in range(first + 1, last):
		var value: Variant = items[i]
		if less.call(value, items[first]):
			for j in range(i, first, -1): items[j] = items[j - 1]
			items[first] = value
		else:
			_linear_insert(items, i, less)

static func _linear_insert(items: Array, at: int, less: Callable) -> void:
	var value: Variant = items[at]
	var j := at
	while less.call(value, items[j - 1]):
		items[j] = items[j - 1]
		j -= 1
	items[j] = value

## Partial-sort fallback (never reached by the shipped preset counts).
static func _heap_sort(items: Array, first: int, last: int, less: Callable) -> void:
	var part := items.slice(first, last)
	part.sort_custom(less)
	for i in part.size(): items[first + i] = part[i]

func can_start() -> bool:
	if hot_stage >= 0: return ELDuelMatch.side_valid(pool, pick(0), int(state().level), profile().id)
	return ELDuelMatch.can_start(pool, [pick(0), pick(1)], int(state().level), profile().id)

func build_screen() -> void:
	refresh_pool()
	var s := state()
	# Drop picks whose user preset vanished.
	for side in 2:
		if not String(s.picks[side]).is_empty() and pick(side).is_empty(): s.picks[side] = ""
	var caption := "DuCaption"
	_text(caption, null, ELFrontMenu.TITLE_INK)
	for control: String in ["DuConditions", "DuSelectPreset", "DuArenaText", "DuMyHero", "DuEnemyHero"]: _text(control)
	# Hot seat: the hero captions show the players' names; on player 2's turn
	# the names swap so the chooser's own name is in "your hero".
	if hot_stage >= 0:
		for side in 2:
			var hero_caption: Label = menu.labels.get("DuMyHero" if side == 0 else "DuEnemyHero")
			if hero_caption != null: hero_caption.text = hot_name(hot_stage if side == 0 else 1 - hot_stage)
	_text("DuResLevelText", null, ELFrontMenu.TITLE_INK, HORIZONTAL_ALIGNMENT_RIGHT)
	_text("DuRoundsText", null, ELFrontMenu.TITLE_INK, HORIZONTAL_ALIGNMENT_RIGHT)
	# Centred: their FontType names no side (as Right does for the level and rounds captions).
	for control: String in ["DuText1", "DuText2"]: _text(control, null, ELFrontMenu.TITLE_INK)
	# Side frames: a click makes that side the list's target.
	for side in 2:
		var frame := _art_rect("Duel", "Type3" if side == 0 else "Type4")
		var target := SideFrame.new()
		target.screen = self
		target.side = side
		target.position = frame.position
		target.size = frame.size
		target.tooltip_text = menu._caption("DuMyHero" if side == 0 else "DuEnemyHero")
		menu.canvas.add_child(target)
		menu.labels["frame%d" % side] = target
		target.pressed.connect(func(): set_target(side))
		# Hot seat: each player edits only their own ("your hero") slot.
		if hot_stage >= 0 and side == 1:
			target.disabled = true
			target.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var res_dec := _auto("DuResDec", change_level.bind(-1))
	var res_inc := _auto("DuResInc", change_level.bind(1))
	_value("level", str(s.level), _between(res_dec, res_inc))
	var rounds_dec := _auto("DuRoundsDec", change_rounds.bind(-1))
	var rounds_inc := _auto("DuRoundsInc", change_rounds.bind(1))
	_value("rounds", str(s.rounds), _between(rounds_dec, rounds_inc))
	_auto("DuArenaDec", change_arena.bind(-1))
	_auto("DuArenaInc", change_arena.bind(1))
	_text("DuArena", arena_label(), ELFrontMenu.INK_HOVER).add_theme_font_size_override("font_size", 15)
	for side in 2:
		var left := _auto("DuHeroLeft%d" % (side + 1), change_portrait.bind(side, -1))
		var right := _auto("DuHeroRight%d" % (side + 1), change_portrait.bind(side, 1))
		var picture := TextureRect.new()
		var area := _between(left, right).grow(-2)
		picture.position = area.position
		picture.size = area.size
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		picture.clip_contents = true
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		menu.canvas.add_child(picture)
		menu.labels["portrait%d" % side] = picture
		_text("DuPresetName%d" % (side + 1), "", ELFrontMenu.INK_HOVER)
	var by_race := _button("DuSortRace", set_sort.bind(SORT_RACE))
	var by_level := _button("DuSortLevel", set_sort.bind(SORT_LEVEL))
	var by_name := FlatText.new()
	by_name.menu = menu
	by_name.caption = menu._caption("DuSortName")
	var name_rect := _rect("DuSortName")
	by_name.position = name_rect.position
	by_name.size = name_rect.size
	var tip := String(menu._controls.get("DuSortName", {}).get("ToolTip", ""))
	if not tip.is_empty() and menu.text(tip) != tip: by_name.tooltip_text = menu.text(tip)
	menu.canvas.add_child(by_name)
	menu.buttons["DuSortName"] = by_name
	by_name.pressed.connect(set_sort.bind(SORT_NAME))
	var up := _button("DuPresetsScrollU", func(): list.scroll(-3))
	var down := _button("DuPresetsScrollD", func(): list.scroll(3))
	list = PresetList.new()
	list.screen = self
	var left_x := by_race.position.x if by_race != null else name_rect.position.x - 66
	var top := maxf(by_race.position.y + by_race.size.y if by_race != null else 0.0, name_rect.end.y) + 1
	var right_x := up.position.x - 2 if up != null else name_rect.end.x
	var bottom := down.position.y + down.size.y if down != null else top + 364
	list.position = Vector2(left_x, top)
	# Whole rows on the panel art's own grid (14 at 1024x768 in both games);
	# the last row's line may fall on the frame below the arrow, as in the
	# original.
	list.size = Vector2(right_x - left_x, floorf((bottom - top + 4.0) / PresetList.ROW) * PresetList.ROW)
	list.columns = [(by_race.position.x + by_race.size.x * 0.5 if by_race != null else left_x + 15) - left_x,
		(by_level.position.x + by_level.size.x * 0.5 if by_level != null else left_x + 50) - left_x, name_rect.position.x - left_x + 4]
	# Grid columns as the original draws them: race | level | name, the lines
	# just left of the level sort button and right after it.
	if by_level != null: list.splits = [by_level.position.x - 2.0 - left_x, by_level.position.x + by_level.size.x + 1.0 - left_x]
	menu.canvas.add_child(list)
	menu.labels["list"] = list
	# The original scroller thumb in the arrows' track, as both games show it.
	menu.labels["list_thumb"] = ELListThumb.for_list(menu.canvas, list, func() -> int: return rows().size(), up, down, ELListThumb.art(profile()))
	var filter := _button("DuFilterLevel", toggle_filter)
	if filter != null:
		var label_rect := Rect2(filter.position + Vector2(filter.size.x + 6, 0), Vector2(250, filter.size.y))
		_text("DuFilterLevel", null, ELFrontMenu.TITLE_INK, HORIZONTAL_ALIGNMENT_LEFT, label_rect)
	for control: String in ["DuNew", "DuEdit", "DuDelete"]:
		var button := _button(control, {"DuNew": new_preset, "DuEdit": edit_preset, "DuDelete": delete_preset}[control])
		var caption_label := _caption_on(button, menu._caption(control), 18)
		if caption_label != null: menu.labels["caption_" + control] = caption_label
	_button("DuBack", func(): menu.go_back())
	_button("DuStart", start)
	if not rejected.is_empty(): menu.buttons.DuNew.tooltip_text += "\n" + "Unreadable or invalid user presets were skipped: " + ", ".join(rejected)
	update_screen()
	photograph()

## Refreshes the dynamic parts of the Duel screen without rebuilding it.
func update_screen() -> void:
	if menu.screen != "duel": return
	var s := state()
	# Only the chosen side's hero frame is drawn (Type3 yours, Type4 the opponent's).
	var hidden := ["Type4"] if int(s.target) == 0 else ["Type3"]
	if menu.hidden_masks != hidden:
		menu.hidden_masks = hidden
		menu.art.queue_redraw()
	var levels := ELDuelCosts.resource_levels(profile())
	menu.labels.level.text = str(s.level)
	menu.labels.rounds.text = str(s.rounds)
	menu.labels.DuArena.text = arena_label()
	# Player 2's turn: player 1's level, rounds and arena stand.
	var locked := hot_stage == 1
	menu.buttons.DuResDec.disabled = locked or int(s.level) <= levels.x
	menu.buttons.DuResInc.disabled = locked or int(s.level) >= levels.y
	menu.buttons.DuRoundsDec.disabled = locked or int(s.rounds) <= 1
	menu.buttons.DuRoundsInc.disabled = locked or int(s.rounds) >= ELDuelMatch.MAX_ROUNDS
	for control: String in ["DuArenaDec", "DuArenaInc"]:
		if menu.buttons.has(control): menu.buttons[control].disabled = locked
	for side in 2:
		var preset := pick(side)
		var name_label: Label = menu.labels.get("DuPresetName%d" % (side + 1))
		if name_label != null:
			name_label.text = preset_name(preset)
			name_label.add_theme_color_override("font_color", GREY if not ELDuelMatch.side_valid(pool, preset, int(s.level), profile().id) else ELFrontMenu.INK_HOVER)
		var picture: TextureRect = menu.labels["portrait%d" % side]
		picture.texture = random_portrait() if preset.is_empty() else null
		# Portraits (100x70) and the "?" art (70x50) are drawn 1:1 centred on
		# the slot and clipped by it, as both originals do.
		if not preset.is_empty():
			var name := template(side)
			if name.is_empty(): name = ELDuelPresets.hero_template(profile(), preset)
			var row: Dictionary = profile().table("HeroTemplates").get(name, {})
			if not row.is_empty(): picture.texture = profile().portrait(int(row.Face))
			# An Allods hero not photographed yet.
			if picture.texture == null: picture.texture = random_portrait()
		for control: String in ["DuHeroLeft%d" % (side + 1), "DuHeroRight%d" % (side + 1)]:
			if menu.buttons.has(control): menu.buttons[control].disabled = preset.is_empty() or portraits(String(preset.faction)).is_empty()
		menu.labels["frame%d" % side].queue_redraw()
	for pair: Array in [["DuSortRace", SORT_RACE], ["DuSortLevel", SORT_LEVEL], ["DuSortName", SORT_NAME]]:
		if menu.buttons.has(pair[0]): menu.buttons[pair[0]].active = int(s.sort) == pair[1]
	if menu.buttons.has("DuFilterLevel"): menu.buttons.DuFilterLevel.active = bool(s.filter)
	var chosen := pick(int(s.target))
	menu.buttons.DuEdit.disabled = chosen.is_empty()
	menu.buttons.DuDelete.disabled = chosen.is_empty() or bool(chosen.get("builtin", true))
	menu.buttons.DuStart.disabled = not can_start()
	# The original dims the caption of a disabled New / Edit / Delete.
	for control: String in ["DuNew", "DuEdit", "DuDelete"]:
		if menu.labels.has("caption_" + control) and menu.buttons.has(control):
			menu.labels["caption_" + control].add_theme_color_override("font_color", ELFrontMenu.INK_DISABLED if menu.buttons[control].disabled else ELFrontMenu.INK_HOVER)
	list.queue_redraw()

func set_target(side: int) -> void:
	if hot_stage >= 0: side = 0
	state().target = side
	update_screen()

func change_level(step: int) -> void:
	if hot_stage == 1: return
	var levels := ELDuelCosts.resource_levels(profile())
	state().level = clampi(int(state().level) + step, levels.x, levels.y)
	update_screen()

func change_rounds(step: int) -> void:
	if hot_stage == 1: return
	state().rounds = clampi(int(state().rounds) + step, 1, ELDuelMatch.MAX_ROUNDS)
	update_screen()

func change_arena(step: int) -> void:
	if hot_stage == 1: return
	var count := arenas().size() + 1
	state().arena = posmod(arena_index() + step, count)
	update_screen()

func change_portrait(side: int, step: int) -> void:
	var preset := pick(side)
	if preset.is_empty(): return
	var count := portraits(String(preset.faction)).size()
	if count == 0: return
	# -1 is the heroes.def default; the arrows wrap through the race's portraits.
	state().portraits[side] = posmod(int(state().portraits[side]) + 1 + step, count + 1) - 1
	update_screen()

func set_sort(mode: int) -> void:
	state().sort = 0 if int(state().sort) == mode else mode
	update_screen()

func toggle_filter() -> void:
	state().filter = not bool(state().filter)
	list.offset = 0
	update_screen()

## A list click assigns the row (Random or a preset) to the target side.
func choose_row(index: int) -> void:
	var shown := rows()
	if index < 0 or index >= shown.size(): return
	var s := state()
	s.picks[int(s.target)] = String(shown[index].get("id", ""))
	s.portraits[int(s.target)] = -1
	update_screen()

func start() -> void:
	if not can_start(): return
	if hot_stage >= 0:
		_start_hot_stage()
		return
	var s := state()
	var duel_match := ELDuelMatch.new()
	var templates := [template(0), template(1)]
	var failure := duel_match.begin(profile(), pool, [pick(0), pick(1)], int(s.level), int(s.rounds), arena_id(), randi(), templates)
	if not failure.is_empty():
		show_message(failure)
		return
	menu.duel_match_requested.emit(duel_match)

## Hot-seat Start: player 1's Start
## stores the choice and hands the screen to player 2 ("player 2" box);
## player 2's Start begins the match, player 1 on side 0.
func _start_hot_stage() -> void:
	var s := state()
	if hot_stage == 0:
		hot_first = {"pick": String(s.picks[0]), "template": template(0)}
		hot_stage = 1
		_reset_hot_picks()
		menu.show_screen("duel")
		show_message(hot_wait_text(1))
		return
	var first: Dictionary = {} if String(hot_first.get("pick", "")).is_empty() else ELDuelPresets.find(pool, String(hot_first.pick))
	if not String(hot_first.get("pick", "")).is_empty() and first.is_empty():
		show_message("Player 1's preset is no longer available.")
		return
	var duel_match := ELDuelMatch.new()
	var failure := duel_match.begin(profile(), pool, [first, pick(0)], int(s.level), int(s.rounds), arena_id(), randi(), [String(hot_first.get("template", "")), template(0)])
	if not failure.is_empty():
		show_message(failure)
		return
	duel_match.hot_seat = true
	duel_match.names = [hot_name(0), hot_name(1)]
	leave_hot_seat()
	menu.duel_match_requested.emit(duel_match)

func new_preset() -> void:
	var s := state()
	var faction := "Red"
	var chosen := pick(int(s.target))
	if not chosen.is_empty(): faction = String(chosen.faction)
	open_editor(ELDuelPresets.blank(faction, int(s.level)), "")

func edit_preset() -> void:
	var chosen := pick(int(state().target))
	if chosen.is_empty(): return
	open_editor(chosen, String(chosen.id))

func delete_preset() -> void:
	var chosen := pick(int(state().target))
	if chosen.is_empty() or bool(chosen.get("builtin", true)): return
	show_message(profile().text("T_MB_DELETE_PRESET"), func():
		ELDuelPresets.delete_user(profile(), String(chosen.name))
		for side in 2:
			if state().picks[side] == chosen.id:
				state().picks[side] = ""
				state().portraits[side] = -1
		menu.show_screen("duel"), true)

# --- Message box ---------------------------------------------------------------

## The original MessageBox over the front end (MBText/MBOK/MBCancel); its size
## follows the text, so `width` is no longer used. First game: the text
## (bold, 15) wraps at 512 px, the box is the text plus 10 px each side over
## the button row, framed from the TOOLTIP sheet; OK and Cancel sit 15 px
## either side of the centre. Second game (ExMessageBoxStandard): the
## text (17, tan) wraps at 512 px, the buttons 10 px under it, 8 px either side
## of the centre; the content grows by 15 px and takes the WORLD_SYMBOLS_MAP
## frame. Both are centred and leave the screen undimmed.
func show_message(text: String, on_ok: Callable = Callable(), ask := false, _width := 200.0, on_cancel: Callable = Callable(), on_retry: Callable = Callable()) -> void:
	close_message()
	var shade := MessageShade.new()
	shade.size = ELFrontMenu.DESIGN
	shade.first = el1()
	menu.canvas.add_child(shade)
	message = shade
	var body := Label.new()
	body.text = text
	# Wrapping is set before the size: an unwrapped label would first grow
	# to the width of its whole text and keep it.
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	body.add_theme_constant_override("line_spacing", 0)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var font: Font = menu.arial
	var font_size := ELSecondDialogueBox.MESSAGE_SIZE
	if shade.first:
		var bold := FontVariation.new()
		bold.base_font = ThemeDB.fallback_font
		bold.variation_embolden = 0.6
		font = bold
		font_size = ELFirstMessageBox.FONT_SIZE
		body.add_theme_color_override("font_color", ELFirstMessageBox.TEXT)
		shade.frame = menu.texture_named("TOOLTIP")
		shade.shadow = menu.texture_named("SYMBOLS")
	else:
		body.add_theme_color_override("font_color", ELSecondDialogueBox.TAN)
		shade.frame = menu.texture_named("WORLD_SYMBOLS_MAP")
	body.add_theme_font_override("font", font)
	body.add_theme_font_size_override("font_size", font_size)
	var wrap := ELFirstMessageBox.MAX_TEXT
	var text_width := clampf(ceilf(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x) + 2.0, 60.0, wrap)
	var text_height := ceilf(font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, text_width, font_size).y)
	var controls := ["MBOK", "MBCancel"] if ask else ["MBOK"]
	var made: Array = []
	var button_size := Vector2.ZERO
	for control: String in controls:
		var button := ELFrontMenu.CutButton.make(menu, control, Vector2.ZERO)
		if button == null: continue
		made.append(button)
		button_size = button_size.max(button.size)
	var spread := 15.0 if shade.first else ELSecondDialogueBox.MESSAGE_SPREAD
	var inset := ELFirstMessageBox.MARGIN if shade.first else ELSecondDialogueBox.MESSAGE_GROW
	var buttons_width := (button_size.x + spread) * 2.0 if ask else button_size.x
	var retry := _retry_button(shade.first) if on_retry.is_valid() else null
	var spacing := button_size.x + spread * 2.0
	if retry != null: buttons_width = button_size.x + spacing * 2.0
	var row_height := button_size.y
	var content := Vector2(maxf(text_width, buttons_width), text_height + 10.0 + row_height)
	var outer := content + Vector2(inset, inset) * 2.0
	if shade.first: outer.y += ELFirstMessageBox.MARGIN
	var box := Rect2(((ELFrontMenu.DESIGN - outer) * 0.5).floor(), outer)
	shade.box = box
	body.position = box.position + Vector2(inset + floorf((content.x - text_width) * 0.5), inset)
	body.size = Vector2(text_width, text_height)
	shade.add_child(body)
	menu.labels["message"] = body
	var middle := box.position.x + inset + floorf(content.x * 0.5)
	var row := body.position.y + text_height + 10.0
	for button: ELFrontMenu.CutButton in made:
		var control := String(button.name)
		var at_y := row + floorf((row_height - button.size.y) * 0.5)
		if not ask: button.position = Vector2(middle - floorf(button.size.x * 0.5), at_y)
		elif retry != null:
			var center := middle - spacing if control == "MBOK" else middle
			button.position = Vector2(center - button.size.x * 0.5, at_y)
		elif control == "MBOK": button.position = Vector2(middle - spread - button.size.x, at_y)
		else: button.position = Vector2(middle + spread, at_y)
		shade.add_child(button)
		menu.buttons[control] = button
		# The buttons are icon-only in both games: the art carries the tick and
		# cross; the first game's captions (CtrlMBOK / CtrlMBCancel) are empty
		# and the second game has only tooltips (CtrlTTMBOK / CtrlTTMBCancel).
		var tip := menu.text(String(menu._controls.get(control, {}).get("ToolTip", ""))).strip_edges()
		if tip.is_empty() or tip.begins_with("Ctrl"): tip = "OK" if control == "MBOK" else "Cancel"
		button.tooltip_text = tip
		button.accessibility_name = tip
		button.pressed.connect(func():
			close_message()
			if control == "MBOK" and on_ok.is_valid(): on_ok.call()
			elif control == "MBCancel" and on_cancel.is_valid(): on_cancel.call())
	if retry != null:
		retry.position = Vector2(middle + spacing - retry.size.x * 0.5, row)
		shade.add_child(retry)
		menu.buttons[retry.name] = retry
		retry.pressed.connect(func():
			close_message()
			on_retry.call())

## Keep the original plate, bevel and button states from each edition.
func _retry_button(first: bool) -> ELFrontMenu.CutButton:
	var button := ELFrontMenu.CutButton.make(menu, "MBOK", Vector2.ZERO)
	if button == null: return null
	button.name = "MBRetry"
	button.tooltip_text = ELRemakeText.t("Try again", menu.profile)
	button.accessibility_name = button.tooltip_text
	var normal: Dictionary = button.parts.normal
	var texture: Texture2D = normal.texture
	var sheet := ELTexture.readable(texture.get_image())
	if sheet == null or sheet.is_empty():
		button.free()
		return null
	var sprites: Dictionary = {}
	for state: String in button.parts:
		var part: Dictionary = button.parts[state]
		# The first game's hover pieces are a transparent gold rim.
		if part.is_empty() or (first and state.begins_with("hover")): continue
		var region := Rect2i(part.source)
		if not sprites.has(region): sprites[region] = _retry_sprite(sheet, texture.get_size(), region)
		part.texture = sprites[region]
		part.source = Rect2(Vector2.ZERO, part.texture.get_size())
	return button

# A bronze arrow with the same dark relief and warm edge light as the tick and cross.
const RETRY_EMBLEM := """
<svg xmlns="http://www.w3.org/2000/svg" width="50" height="27" viewBox="0 0 50 27">
  <defs>
    <linearGradient id="bronze" x1="0%" y1="0%" x2="0%" y2="100%">
      <stop stop-color="#bf9a7d"/>
      <stop offset=".28" stop-color="#8f6952"/>
      <stop offset=".8" stop-color="#76523d"/>
      <stop offset="1" stop-color="#98755e"/>
    </linearGradient>
  </defs>
  <g transform="translate(4.5 2.34) scale(.82)">
    <path d="M17 4.7l1.1 7.1 6.9-1.9-2.7-1.7a5.4 5.4 0 1 1-2.5 7l-3.6 1.1a9.1 9.1 0 1 0 3.8-11l-3-.6Z"
          transform="translate(.4 1)" fill="#14100d" stroke="#14100d" stroke-width="2.4" stroke-linejoin="round"/>
    <path d="M17 4.7l1.1 7.1 6.9-1.9-2.7-1.7a5.4 5.4 0 1 1-2.5 7l-3.6 1.1a9.1 9.1 0 1 0 3.8-11l-3-.6Z"
          fill="url(#bronze)" stroke="#241a14" stroke-width="1.35" stroke-linejoin="round"/>
    <path d="M17.6 5.3l.85 5.7M20.5 5.6a8.3 8.3 0 0 1 12.2 3M16.9 16.7a8.4 8.4 0 0 0 6.4 5.1"
          fill="none" stroke="#c5a98d" stroke-opacity=".7" stroke-width=".65" stroke-linecap="round"/>
  </g>
</svg>
"""

static func _retry_sprite(sheet: Image, logical_size: Vector2, region: Rect2i) -> ImageTexture:
	# The upscaled sheet keeps its original logical size.
	var scale_factor := maxi(1, roundi(sheet.get_width() / logical_size.x))
	var plate := sheet.get_region(Rect2i(region.position * scale_factor, region.size * scale_factor))
	plate.convert(Image.FORMAT_RGBA8)
	# Reconstruct the metal only in the centre where the original tick was.
	var left := 12 * scale_factor
	var right := 36 * scale_factor
	for y in range(2 * scale_factor, 25 * scale_factor):
		var start := plate.get_pixel(left, y)
		var end := plate.get_pixel(right, y)
		for x in range(left + 1, right):
			var across := float(x - left) / float(right - left)
			plate.set_pixel(x, y, start.lerp(end, across))
	var emblem := Image.new()
	if emblem.load_svg_from_string(RETRY_EMBLEM, float(scale_factor)) == OK:
		var symbol_area := Rect2i(Vector2i.ZERO, emblem.get_size()).intersection(Rect2i(Vector2i.ZERO, plate.get_size()))
		plate.blend_rect(emblem, symbol_area, Vector2i.ZERO)
	return ImageTexture.create_from_image(plate)

func close_message() -> void:
	if message != null and is_instance_valid(message):
		message.queue_free()
		# A screen rebuilt since (a hosted box over the battle) has a new canvas.
		if message.get_parent() != null: message.get_parent().remove_child(message)
	message = null
	menu.buttons.erase("MBOK")
	menu.buttons.erase("MBCancel")
	menu.buttons.erase("MBRetry")

## Keys over the message box: Enter answers OK; Escape answers Cancel where it
## is shown, else OK; the second game's one-button box also takes Space.
func message_key(keycode: int) -> bool:
	if not message_open(): return false
	var ok: BaseButton = menu.buttons.get("MBOK")
	var cancel: BaseButton = menu.buttons.get("MBCancel")
	var answer: BaseButton = null
	if keycode in [KEY_ENTER, KEY_KP_ENTER]: answer = ok
	elif keycode == KEY_ESCAPE: answer = cancel if cancel != null else ok
	elif keycode == KEY_SPACE and not el1() and cancel == null: answer = ok
	if answer == null or not is_instance_valid(answer): return false
	answer.pressed.emit()
	return true

func message_open() -> bool:
	return message != null and is_instance_valid(message)

# --- Preset editor -------------------------------------------------------------

## Inside of the frame around the second game's deck name.
const NAME_FRAME := Rect2(215, 556, 352, 25)

func open_editor(preset: Dictionary, source: String, on_close := Callable(), resource_cap := 0) -> void:
	var copy := ELDuelPresets.normalize(preset)
	copy.name = String(preset.get("name", ""))
	var builtin := bool(preset.get("builtin", false))
	# The first game opens a built-in preset for viewing; the second can save
	# a changed built-in preset under a new name only.
	edit = {"preset": copy, "source": source, "builtin": builtin, "view_only": builtin and el1(), "tab": 0, "slot": -1, "item": -1, "art": -1, "owned": -1,
		"since_race": _race_contents(copy), "on_close": on_close, "resource_cap": resource_cap, "network": on_close.is_valid()}
	if _books_host != menu.profile: find_books()
	_when_pictured(String(copy.faction), func(): menu.show_screen("duel_editor"))

func cancel_editor() -> void:
	if message_open():
		close_message()
		return
	_close_editor()

func _close_editor(saved_id := "") -> void:
	var on_close: Callable = edit.get("on_close", Callable())
	edit.clear()
	_drop_held()
	if on_close.is_valid():
		on_close.call(saved_id)
		return
	if not saved_id.is_empty():
		var s := state()
		s.picks[int(s.target)] = saved_id
		s.portraits[int(s.target)] = -1
	menu.show_screen("duel")

func editor_preset() -> Dictionary:
	return edit.get("preset", {})

func errors() -> Array[String]:
	return ELDuelCosts.errors(profile(), editor_preset())

func build_editor() -> void:
	carry = {}
	drop_zones.clear()
	_ghost = null
	choice_view = null
	right_list = null
	if edit.is_empty():
		menu.show_screen("duel")
		return
	# Race picture: the Phase<n> pieces in Duel\heroes.def race order. The first
	# game's frame pieces would cover them, so they are drawn on top.
	var group := "EditHero" if el1() else "EditPresetA6"
	var race := ELDuelPresets.RACES.find(String(editor_preset().faction))
	var picture := PieceView.new()
	for row: Dictionary in menu.rows(group, ["Phase%d" % (maxi(race, 0) + 1)]):
		var piece := menu.cut(row, menu.shift(group))
		if not piece.is_empty(): picture.pieces.append(piece)
	if _allods(String(editor_preset().faction)) and not picture.pieces.is_empty():
		# The Allods sign in the place of an original race's picture.
		var place: Rect2 = picture.pieces[0].rect
		for piece: Dictionary in picture.pieces: place = place.merge(piece.rect)
		picture.pieces.assign([_emblem_piece(place)])
	picture.size = ELFrontMenu.DESIGN
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu.canvas.add_child(picture)
	menu.labels["race_picture"] = picture
	if el1(): _build_el1_editor()
	else: _build_el2_editor()
	name_edit = LineEdit.new()
	var name_rect := _rect("EHFileName" if el1() else "EPFileName")
	name_edit.position = name_rect.position
	name_edit.size = name_rect.size
	name_edit.text = String(editor_preset().get("name", ""))
	name_edit.max_length = 40
	name_edit.add_theme_font_override("font", menu.arial)
	name_edit.add_theme_font_size_override("font_size", 16)
	name_edit.add_theme_color_override("font_color", ELFrontMenu.INK_HOVER)
	var field := StyleBoxFlat.new()
	field.bg_color = Color(0, 0, 0, 0.25)
	field.content_margin_left = 4
	# No vertical padding: the field keeps to the art's frame (22 high).
	field.content_margin_top = 0
	field.content_margin_bottom = 0
	for style in ["normal", "focus", "read_only"]: name_edit.add_theme_stylebox_override(style, field)
	name_edit.editable = not edit.view_only
	name_edit.text_changed.connect(func(_t: String): update_editor())
	menu.canvas.add_child(name_edit)
	# Sized again in the tree (its first minimum used the default padding).
	name_edit.size.y = name_rect.size.y
	menu.labels["name"] = name_edit
	# Second game: a random deck (the community generator's recipe) beside the
	# name, when the editor may use the sandbox resource level.
	if not el1() and not edit.view_only and _editor_resource_levels().y >= ELDuelCosts.EL2_SANDBOX_LEVEL:
		var random := FlatText.new()
		random.menu = menu
		random.framed = true
		random.font_size = 14
		random.caption = ELRemakeText.t("Randomize", profile())
		random.tooltip_text = "A random hero, skills, artifact, deck and reserve of every colour, as in the community's random deck generator. The hero level stays; the resource level becomes the sandbox (any colour, no budget)."
		# The right end of the name's frame: the plate fills it to its edges.
		var plate := Rect2(NAME_FRAME.position + menu.shift("EditPresetA6"), NAME_FRAME.size)
		var width := 132.0
		plate = plate.grow_individual(width - plate.size.x, 0, 0, 0)
		name_edit.size.x = plate.position.x - name_rect.position.x
		random.position = plate.position
		random.size = plate.size
		random.pressed.connect(random_preset)
		menu.canvas.add_child(random)
		menu.buttons["random_deck"] = random
	_text("EHSaveHero" if el1() else "EPHdrSave", null, ELFrontMenu.TITLE_INK, HORIZONTAL_ALIGNMENT_LEFT)
	var ok := _button("EHOK" if el1() else "EPOK", save_editor)
	if ok != null: menu.buttons["editor_ok"] = ok
	var cancel := _button("EHCancel" if el1() else "EPCancel", cancel_editor)
	if cancel != null: menu.buttons["editor_cancel"] = cancel
	# Rule errors (remake text behind the helper overlay; the original only
	# disables OK and marks short resources red).
	# EL1: under Buy/Back in the middle column; EL2: under the panels.
	var status_rect := Rect2(Vector2(330, 488) + menu.shift("EditHero"), Vector2(150, 62)) if el1() else Rect2(Vector2(20, 517) + menu.shift("EditPresetA6"), Vector2(760, 14))
	var status := menu._label("errors", "", status_rect, 12, RED, HORIZONTAL_ALIGNMENT_CENTER if el1() else HORIZONTAL_ALIGNMENT_LEFT)
	status.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	if el1(): status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	else: status.clip_text = true
	update_editor()
	var tips := ELCombatTooltip.new()
	tips.hover_in_first_game = true
	tips.blocked = message_open
	menu.canvas.add_child(tips)
	tips.setup(profile())

## The Allods sign cut to a rectangle's shape.
func _emblem_piece(place: Rect2) -> Dictionary:
	var sign_picture := (profile() as ELAllodsProfile).emblem()
	var full := sign_picture.get_size()
	var cut := place.size * minf(full.x / place.size.x, full.y / place.size.y)
	return {"texture": sign_picture, "rect": place, "source": Rect2((full - cut) * 0.5, cut)}

## The magics the editor offers. A network duel's editor keeps to the original
## races: the other player may not have Evil Islands.
func editor_races() -> Array[String]:
	return ELDuelPresets.races(menu.profile if edit.get("network", false) else profile())

## Replaces the edited preset with a random one (ELRandomDeck) at the same
## hero level; the typed name stays, an empty one becomes "Random deck".
func random_preset() -> void:
	if edit.view_only or el1(): return
	var preset := editor_preset()
	var typed := name_edit.text.strip_edges() if is_instance_valid(name_edit) else String(preset.get("name", ""))
	var fresh := ELRandomDeck.make(profile(), int(preset.level), typed if not typed.is_empty() else ELRemakeText.t("Random deck", profile()), null, editor_races())
	for key: String in ["name", "faction", "resource_level", "level", "specialization", "skills", "cards", "runes", "reserve", "artifacts", "deck"]:
		preset[key] = fresh[key]
	preset.erase("hero")
	if fresh.has("hero"): preset.hero = fresh.hero
	edit.since_race = _race_contents(preset)
	edit.slot = -1
	edit.item = -1
	edit.art = -1
	edit.owned = -1
	_when_pictured(String(preset.faction), func(): menu.show_screen("duel_editor"))

func _race_controls(left: String, right: String) -> void:
	_button(left, change_race.bind(-1))
	_button(right, change_race.bind(1))

## The race arrows (EL1, EL2
## ): a preset changed since it was opened (or since the last race
## change) first asks T_MB_CHANGE_RACE; the new race then starts a fresh preset
## (hero and resource level 1, no specialisation, spells, runes, skills or
## artifacts). The name typed in the editor stays.
func change_race(step: int) -> void:
	if edit.view_only: return
	var apply := func():
		var p := editor_preset()
		var races := editor_races()
		p.faction = races[posmod(races.find(String(p.faction)) + step, races.size())]
		p.erase("hero")
		p.level = 1
		p.resource_level = 1
		p.specialization = "NONE"
		var no_cards: Array[String] = []
		var no_runes: Array[int] = []
		var no_artifacts: Array[String] = []
		p.skills = {}
		p.cards = no_cards
		p.runes = no_runes
		p.reserve = {}
		p.artifacts = no_artifacts
		p.deck = ""
		edit.since_race = _race_contents(p)
		edit.slot = -1
		edit.item = -1
		edit.art = -1
		edit.owned = -1
		_when_pictured(String(p.faction), func(): menu.show_screen("duel_editor"))
	if _race_contents(editor_preset()) == edit.get("since_race", {}): apply.call()
	else: show_message(profile().text("T_MB_CHANGE_RACE"), apply, true)

## What the race-change prompt compares: levels, specialisation, spells with
## runes, skills and artifacts; not the name or race.
func _race_contents(p: Dictionary) -> Dictionary:
	return {"level": int(p.get("level", 1)), "resource_level": int(p.get("resource_level", 1)), "specialization": String(p.get("specialization", "NONE")),
		"cards": Array(p.get("cards", [])).duplicate(), "runes": Array(p.get("runes", [])).map(func(r): return int(r)), "reserve": Dictionary(p.get("reserve", {})).duplicate(true),
		"skills": Dictionary(p.get("skills", {})).duplicate(true), "artifacts": Array(p.get("artifacts", [])).duplicate()}

func change_hero_level(step: int) -> void:
	if edit.view_only: return
	var levels := ELDuelCosts.hero_levels(profile())
	editor_preset().level = clampi(int(editor_preset().level) + step, levels.x, levels.y)
	update_editor()

func change_resource_level(step: int) -> void:
	if edit.view_only: return
	var levels := _editor_resource_levels()
	var preset := editor_preset()
	var previous := int(preset.resource_level)
	preset.resource_level = clampi(previous + step, levels.x, levels.y)
	if ELDuelCosts.sandbox(profile(), previous) != ELDuelCosts.sandbox(profile(), int(preset.resource_level)):
		edit.item = -1
		refresh_editor_lists()
	update_editor()

func _editor_resource_levels() -> Vector2i:
	var levels := ELDuelCosts.resource_levels(profile())
	var cap: int = edit.get("resource_cap", 0)
	if cap > 0: levels.y = mini(levels.y, cap)
	return levels

## The sandbox offers every faction's playable cards, including creatures.
func spell_choices() -> Array[String]:
	var preset := editor_preset()
	var faction := String(preset.faction)
	var resource_level := int(preset.resource_level)
	var colours: Array[String] = [faction]
	if ELDuelCosts.sandbox(profile(), resource_level):
		colours.assign(ELDuelPresets.RACES)
		if _allods(faction): colours.append(faction)
	if not el1(): colours.append(ELDuelCosts.EL2_NEUTRAL)
	var result: Array[String] = []
	for colour in colours:
		result.append_array(ELCatalog.available_cards(profile(), colour))
	result.assign(result.filter(func(card: String): return ELDuelCosts.spell_allowed(profile(), card, faction, resource_level)))
	if not el1(): result.sort_custom(classic_less.bind(profile()))
	return result

## The second game's "Available spells" order: by colour (Red, Green, Blue,
## Black, then the neutral White), rarity (Cantrip, Common, Rare, Unique),
## class (Creature, Sorcery, Enchantment), then by code read from its last
## letter back (the original compares the four letters as a little-endian
## number).
const CLASSIC_COLOURS := ["Red", "Green", "Blue", "Black", "White"]
const CLASSIC_RARITIES := ["Cantrip", "Common", "Rare", "Unique"]
const CLASSIC_CLASSES := ["Creature", "Sorcery", "Enchantment"]

static func classic_key(source: ELProfile, card: String) -> Array:
	var row: Dictionary = source.table("CombatSpells").get(card, {})
	var code := card.left(4)
	return [CLASSIC_COLOURS.find(str(row.get("Color", ""))), CLASSIC_RARITIES.find(str(row.get("Rarity", ""))),
		CLASSIC_CLASSES.find(str(row.get("Class", ""))), code.reverse()]

static func classic_less(a: String, b: String, source: ELProfile) -> bool:
	var left := classic_key(source, a)
	var right := classic_key(source, b)
	for i in left.size():
		if left[i] != right[i]: return left[i] < right[i]
	return a < b

func spec_choices() -> Array[String]:
	var result: Array[String] = ["NONE"]
	for code: String in profile().table("HeroesSpecs"):
		if code != "NONE" and ELDuelCosts.spec_allowed(profile(), code, String(editor_preset().faction)) and ELSpecs.valid(profile(), code): result.append(code)
	return result

## Artifacts the editor sells (ELDuelCosts.duel_artifacts), in the edition's
## list order.
func artifact_choices() -> Array[String]:
	var faction := String(editor_preset().get("faction", ""))
	var none: Array[String] = []
	return none if _allods(faction) else ELDuelCosts.duel_artifacts(profile(), faction)

# --- The runes of an Allods deck ----------------------------------------------
# As on the hero's rune screen of their campaign: a rune is clicked and stays
# picked, a click on a card puts one on, again for another. The strip shows the
# runes of the chosen card; a click there takes one off. The preset keeps
# the versions of its cards in `artifacts` (ELAllodsProfile.sockets).

## Whether the open tab is the one that deals with the runes.
func rune_mode() -> bool:
	return not edit.is_empty() and _allods(String(editor_preset().get("faction", ""))) and int(edit.tab) == (3 if el1() else 1)

## Every card a rune may stand on: the places of the book or active deck, blank
## ones too, then the reserve as its view lists it.
func rune_cards() -> Array[String]:
	var p := editor_preset()
	var result: Array[String] = []
	result.assign(p.cards if el1() else deck_slots(p))
	var stored: Array = p.reserve.keys()
	stored.sort()
	for card: String in stored:
		for copy in int(p.reserve[card]): result.append(card)
	return result

## The version on each of rune_cards, "" for a plain one. Equal cards are alike
## for the preset; the editor remembers which of them was clicked.
func rune_layout() -> Array[String]:
	var cards := rune_cards()
	var kept: Array = edit.get("rune_layout", [])
	if kept.size() == cards.size():
		var there := kept.filter(func(code: String) -> bool: return not code.is_empty())
		var wanted: Array = Array(editor_preset().artifacts).duplicate()
		there.sort()
		wanted.sort()
		if _same_strings(there, wanted) and range(cards.size()).all(func(i: int) -> bool: return kept[i].is_empty() or ELAllodsRunes.base(kept[i]) == cards[i]):
			return Array(kept, TYPE_STRING, "", null)
	return ELAllodsProfile.sockets(editor_preset().artifacts, cards)

## The runes on card `slot` of rune_cards, as a version, "" for a plain card, or
## null for one that takes none.
func rune_place(slot: int) -> Variant:
	if edit.is_empty() or not _allods(String(editor_preset().get("faction", ""))): return null
	var cards := rune_cards()
	if slot < 0 or slot >= cards.size() or cards[slot].is_empty() or not (profile() as ELAllodsProfile).takes_rune(cards[slot]): return null
	return rune_layout()[slot]

## The chosen card: the clicked one, else the first with a rune or for one.
func rune_slot() -> int:
	var cards := rune_cards()
	var slot := int(edit.get("rune_slot", -1))
	if slot >= 0 and slot < cards.size() and not cards[slot].is_empty(): return slot
	var places := rune_layout()
	for index in cards.size():
		if not places[index].is_empty(): return index
	for index in cards.size():
		if rune_place(index) != null: return index
	return -1

## The card `slot` with its runes, or the card alone.
func rune_code(slot: int) -> String:
	var cards := rune_cards()
	if slot < 0 or slot >= cards.size(): return ""
	var code := rune_layout()[slot]
	return cards[slot] if code.is_empty() else code

## The kind of rune that was clicked and waits for a card, or "".
func picked_rune() -> String:
	var item := int(edit.get("item", -1))
	if not rune_mode() or edit.view_only or item < 0 or item >= right_items.size() or right_items[item].action != "put_rune": return ""
	return right_items[item].value

## Why one more `rune` cannot go on card `slot`, or "".
func rune_refusal(slot: int, rune: String) -> String:
	var code := rune_code(slot)
	if code.is_empty(): return _say("This card takes no rune.")
	var why := ELAllodsRunes.refusal(profile(), code, rune)
	if why.is_empty() and ELAllodsProfile.stones(editor_preset().artifacts).size() >= ELAllodsProfile.RUNE_PLACES:
		return _say("A deck holds at most %d runes.") % ELAllodsProfile.RUNE_PLACES
	return _say(why)

## Puts a rune on card `slot`, or takes one off it.
func put_rune(slot: int, rune: String, add := true) -> bool:
	if edit.view_only: return false
	var cards := rune_cards()
	var places := rune_layout()
	if slot >= 0 and slot < cards.size() and not cards[slot].is_empty(): edit.rune_slot = slot
	var why := rune_refusal(slot, rune) if add else ""
	if not why.is_empty():
		edit.rune_note = "%s: %s" % [spell_name(cards[slot]), why] if slot >= 0 and slot < cards.size() and not cards[slot].is_empty() else why
		_sound(ERROR_SOUND)
		update_editor()
		return false
	var code := rune_code(slot)
	if not act("put_rune" if add else "take_rune", [slot, rune]): return false
	code = ELAllodsRunes.with(code, rune) if add else ELAllodsRunes.without(code, rune)
	places[slot] = code if code.contains(ELAllodsRunes.MARK) else ""
	edit.rune_layout = places
	edit.rune_note = ""
	_sound(SELECT_SOUND)
	refresh_editor_lists()
	update_editor()
	return true

func take_rune(slot: int, rune: String) -> bool:
	return ELAllodsRunes.kinds(rune_code(slot)).has(rune) and put_rune(slot, rune, false)

## A rune dragged off card `from`: onto card `to`, or back to the others. It stays
## where it was when `to` refuses it.
func move_rune(from: int, rune: String, to: int) -> bool:
	if to == from or edit.view_only: return false
	var before := editor_preset().duplicate(true)
	var layout := rune_layout()
	if not take_rune(from, rune): return false
	if to < 0 or put_rune(to, rune): return true
	edit.preset = before
	edit.rune_layout = layout
	edit.rune_slot = from
	refresh_editor_lists()
	update_editor()
	return false

## Picks the rune at `item` of the list, or lets the picked one go (-1).
func pick_rune(item: int) -> void:
	edit.item = item
	edit.rune_note = ""
	if item < 0: clear_choice()
	_sound(SELECT_SOUND)

## A click on a card of the runes tab.
func rune_card(slot: int) -> void:
	if rune_code(slot).is_empty(): return
	var rune := picked_rune()
	if not rune.is_empty():
		put_rune(slot, rune)
		return
	edit.rune_slot = slot
	edit.rune_note = ""
	_sound(SELECT_SOUND)
	refresh_editor_lists()
	update_editor()

## A click on a cell of the strip; `rune` is what lies in it, or "".
func rune_socket(rune: String) -> void:
	if not rune_mode(): select_tab(3)
	elif edit.view_only: return
	elif not picked_rune().is_empty(): put_rune(rune_slot(), picked_rune())
	elif not rune.is_empty(): take_rune(rune_slot(), rune)

## The right button lets the picked rune go; with none it takes the last rune
## off card `slot`.
func rune_back(slot := -1) -> void:
	if not rune_mode() or edit.view_only: return
	if not picked_rune().is_empty():
		pick_rune(-1)
		update_editor()
		return
	var runes := ELAllodsRunes.kinds(rune_code(slot))
	if not runes.is_empty(): take_rune(slot, runes.back())

## The next card with runes, for the arrows of the strip.
func step_rune_card(step: int) -> void:
	var places := rune_layout()
	var with := range(places.size()).filter(func(index: int) -> bool: return not places[index].is_empty())
	if with.is_empty(): return
	var at := with.find(rune_slot())
	edit.rune_slot = with[posmod(at + step, with.size())] if at >= 0 else with[0]
	refresh_editor_lists()
	update_editor()

## The kinds of runes as entries of the right list, with how many stand on
## cards. Those that no card of the deck can take are dark.
func _rune_items() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var used := ELAllodsProfile.stones(editor_preset().artifacts)
	var full := used.size() >= ELAllodsProfile.RUNE_PLACES
	var cards := rune_cards()
	var places := rune_layout()
	for index in cards.size():
		if places[index].is_empty(): places[index] = cards[index]
	var book := profile()
	for rune: String in ELAllodsRunes.KINDS:
		var of_use: bool = not full and places.any(func(code: String) -> bool: return not code.is_empty() and ELAllodsRunes.refusal(book, code, rune).is_empty())
		result.append({"action": "put_rune", "value": rune, "label": ELAllodsRunes.caption(rune, _russian()), "count": used.count(rune), "icon": card_picture(rune),
			"dim": not edit.view_only and not of_use, "tooltip": rune_tooltip(rune)})
	return result

func _russian() -> bool:
	return ELRemakeText.language(menu.profile) == "ru"

## A rune's name, what it does and what it would make of the chosen card.
func rune_tooltip(rune: String) -> String:
	var text := ELAllodsRunes.caption(rune, _russian()) + "\n" + ELAllodsRunes.about(rune, _russian())
	var slot := rune_slot()
	if slot < 0 or edit.view_only: return text
	return text + "\n" + rune_prospect(slot, rune)

## What card `slot` becomes with one more `rune`, or why it cannot take it.
func rune_prospect(slot: int, rune: String) -> String:
	var why := rune_refusal(slot, rune)
	return "%s: %s" % [spell_name(rune_cards()[slot]), why] if not why.is_empty() else (profile() as ELAllodsProfile).rune_line(ELAllodsRunes.with(rune_code(slot), rune))

## Lets go of the runes whose card left the preset.
func _prune_runes(p: Dictionary) -> void:
	if not _allods(String(p.faction)): return
	p.artifacts.assign((profile() as ELAllodsProfile).formulas(p, ELAllodsProfile.all_cards(p)))

## Captions and hints that go with the chosen card.
func _update_runes() -> void:
	if not _allods(String(editor_preset().faction)): return
	var slot := rune_slot()
	var name := spell_name(rune_cards()[slot]) if slot >= 0 else ""
	_fit_caption(menu.labels.get("EHArtifacts" if el1() else "EPHdrArtifacts"), _say("Runes: %s") % name if slot >= 0 else _say("Special runes"))
	if menu.labels.has("artifacts"): menu.labels.artifacts.queue_redraw()
	if not rune_mode(): return
	var total := _say("Runes on cards: %d of %d") % [ELAllodsProfile.stones(editor_preset().artifacts).size(), ELAllodsProfile.RUNE_PLACES]
	_fit_caption(menu.labels.get("EHRightCaption4" if el1() else "EPHdrAllArtifacts"), total if el1() else menu._caption("EPHdrDeck") + "  ·  " + total)
	for key: String in ["rune_cards", "rune_note", "choices"]:
		if menu.labels.has(key): menu.labels[key].queue_redraw()
	var status: Label = menu.labels.get("errors")
	if status == null or edit.view_only: return
	var note := String(edit.get("rune_note", ""))
	if note.is_empty() and status.visible and not status.text.is_empty(): return
	status.visible = true
	status.text = note
	# Clear of the frame below it.
	if el1(): status.add_theme_constant_override("line_spacing", -3)
	elif not status.has_meta("raised"):
		status.set_meta("raised", true)
		status.position.y -= 5
	if note.is_empty(): status.text = _say("Click a rune, then a card. To take a rune off, click it on the left.") if picked_rune().is_empty() else _say("Click a card. The right button puts the rune back.")
	status.add_theme_color_override("font_color", ELFrontMenu.BODY_INK if note.is_empty() else RUNE_WARNING)

const RUNE_WARNING := Color("ffac8b")

func _fit_caption(label: Variant, text: String) -> void:
	if not label is Label or not is_instance_valid(label): return
	var px := int(label.get_meta("full_size", label.get_theme_font_size("font_size")))
	label.set_meta("full_size", px)
	var font: Font = label.get_theme_font("font")
	while px > 11 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > label.size.x: px -= 1
	label.add_theme_font_size_override("font_size", px)
	label.text = text

func _purchase_price(row: Dictionary) -> String:
	var price := PackedStringArray()
	var resources := ELDuelCosts.resources(profile())
	for i in resources.size():
		var amount := int(row.get("Cost" + resources[i], 0))
		if amount > 0: price.append("%s %d" % [resource_title(i), amount])
	return ", ".join(price)

## The ink of a first-game book spell's rune label in the hero editor: red
## for a spell with no runes, which cannot be cast in the battle (#433).
static func rune_label_ink(label: String) -> Color:
	return ELRunes.SPENT_INK if label == "0" else Color("9de2d8")

## An artifact's charge count at the icon's lower right in the battle rail's
## glyph digits (ELListLook.number), scaled with the icon; nothing below 0.
static func draw_charge_digits(canvas: CanvasItem, look: ELListLook, icon: Rect2, value: int, first: bool) -> void:
	if value < 0: return
	var sheet: Texture2D = look.hover.atlas if look != null and look.hover != null else null
	if sheet == null: return
	var scale := icon.size.x / 50.0
	var step := (10.0 if first else 8.0) * scale
	var last := (Vector2(40, 40) if first else Vector2(39, 39)) * scale
	var text := str(value)
	for k in text.length():
		var code := text.unicode_at(text.length() - 1 - k) - 0x2d
		if code < 0 or code > 12: continue
		var at := icon.position + last - Vector2(k * step, 0)
		var glyph := Rect2(code * 10, 246, 10, 10)
		canvas.draw_texture_rect_region(sheet, Rect2(at + Vector2.ONE * scale, Vector2(10, 10) * scale), glyph, Color.BLACK)
		canvas.draw_texture_rect_region(sheet, Rect2(at, Vector2(10, 10) * scale), glyph)

var _charge_look: ELListLook
var _charge_look_profile: ELProfile

## The list look whose digits draw artifact charges, for the current edition.
func charge_look() -> ELListLook:
	if _charge_look == null or _charge_look_profile != profile():
		_charge_look = ELListLook.load(profile())
		_charge_look_profile = profile()
	return _charge_look

## A preset artifact's charges: its template's MaxCharges, as each duel
## round starts with (-1 when no template carries the spell).
func artifact_charges(code: String) -> int:
	var name := ELDuelPresets.artifact_name(profile(), code)
	return -1 if name.is_empty() else int(profile().table("Artefacts")[name].get("MaxCharges", 0))

func artifact_tooltip(code: String, for_sale := false) -> String:
	var source := profile()
	var text := ELCombatRail.preset_artifact_tooltip(source, code)
	if for_sale and el1():
		var price := _purchase_price(source.table("CombatSpells").get(code, {}))
		if not price.is_empty(): text += "\n" + price
	return text

## A spell's type, ether cost and description, using the battle tooltip text.
func spell_tooltip(card: String, for_sale := false, index := -1) -> String:
	var text := ELCombatTooltip.spell_text(profile(), card)
	if for_sale and el1():
		var price := _purchase_price(profile().table("CombatSpells").get(card, {}))
		if not price.is_empty(): text += "\n" + price
	var rune: Variant = rune_place(index)
	if index >= 0 and not picked_rune().is_empty(): return text + "\n" + rune_prospect(index, picked_rune())
	if rune != null:
		text += "\n" + ((profile() as ELAllodsProfile).rune_line(rune) if not rune.is_empty()
			else (_say("Can take a rune.") if rune_mode() else _say("Can take a rune: see the “%s” tab.") % (_say("Special runes") if el1() else menu._caption("EPTabMisc"))))
	return text

func spell_name(code: String) -> String:
	return profile().text(String(profile().table("CombatSpells").get(code, {}).get("Name", code + "Nm")))

func skill_name(code: String, rank: int) -> String:
	var row := ELHeroSkills.definition(profile(), code, rank)
	return "%s %s" % [profile().text(str(row.get("Name", code))), ["I", "II", "III"][clampi(rank, 0, 2)]]

func spec_name(code: String) -> String:
	if code == "NONE":
		var none := profile().text("CtrlEPActiveSpec")
		return none if not none.begins_with("Ctrl") else "—"
	return profile().text(str(profile().table("HeroesSpecs").get(code, {}).get("Name", code)))

## Applies a buy/return action to a copy of the preset; null when impossible.
func apply(preset: Dictionary, action: String, value: Variant) -> Variant:
	if not el1() and action in EL2_DECK_ACTIONS: return _apply_el2_deck(preset, action, value)
	var p := preset.duplicate(true)
	match action:
		"reorder_book":
			var from := int(value[0])
			var to := int(value[1])
			if not ELSpellInventory.swap_slots(p.cards, from, to): return null
			ELSpellInventory.swap_slots(p.runes, from, to)
		"add_spell":
			if p.cards.size() >= ELDuelCosts.EL1_BOOK: return null
			p.cards.append(value)
			# Runes are bought separately on the Runes tab.
			p.runes.append(0)
		"place_spell":
			# [card, slot]: a picked spell put on a book slot. An occupied slot
			# takes the new spell (its runes go back), an empty one adds it.
			var card: String = value[0]
			var slot := int(value[1])
			if slot >= 0 and slot < p.cards.size():
				if p.cards[slot] == card: return null
				p.cards[slot] = card
				if slot < p.runes.size(): p.runes[slot] = 0
			else:
				return apply(preset, "add_spell", card)
		"spell_to_reserve":
			p.reserve[value] = int(p.reserve.get(value, 0)) + 1
		"remove_slot":
			if int(value) < 0 or int(value) >= p.cards.size(): return null
			p.cards.remove_at(int(value))
			if int(value) < p.runes.size(): p.runes.remove_at(int(value))
		"remove_reserve":
			if not p.reserve.has(value): return null
			p.reserve[value] = int(p.reserve[value]) - 1
			if int(p.reserve[value]) <= 0: p.reserve.erase(value)
		"add_rune":
			if int(value) < 0 or int(value) >= p.cards.size() or _cantrip(p.cards[int(value)]): return null
			while p.runes.size() < p.cards.size(): p.runes.append(0)
			if int(p.runes[int(value)]) >= ELDuelCosts.rune_capacity(p.skills): return null
			p.runes[int(value)] = int(p.runes[int(value)]) + 1
		"remove_rune":
			if int(value) < 0 or int(value) >= p.runes.size() or int(p.runes[int(value)]) <= 0: return null
			p.runes[int(value)] = int(p.runes[int(value)]) - 1
		"add_skill":
			if p.skills.has(value):
				if int(p.skills[value]) >= ELHeroSkills.MAX_RANK: return null
				p.skills[value] = int(p.skills[value]) + 1
			else:
				if p.skills.size() >= ELDuelCosts.MAX_SKILLS: return null
				p.skills[value] = 0
		"remove_skill":
			if not p.skills.has(value): return null
			if int(p.skills[value]) == 0: p.skills.erase(value)
			else: p.skills[value] = int(p.skills[value]) - 1
		"set_spec":
			if p.specialization == value: return null
			p.specialization = value
		"add_artifact":
			# Copies are allowed; the second game's hero has five cells.
			var limit := ELDuelCosts.artifact_limit(profile(), String(p.faction))
			if not artifact_choices().has(value) or (limit >= 0 and p.artifacts.size() >= limit): return null
			p.artifacts.append(value)
		"put_rune", "take_rune":
			return _apply_rune(p, int(value[0]), value[1], action == "put_rune")
		"remove_artifact":
			# The first copy, as the second game removes by name.
			var at: int = p.artifacts.find(value)
			if at < 0: return null
			p.artifacts.remove_at(at)
		"remove_artifact_at":
			if int(value) < 0 or int(value) >= p.artifacts.size(): return null
			p.artifacts.remove_at(int(value))
	return p

## Puts [rune] on card `slot` of rune_cards in the preset `p`, or takes it off.
func _apply_rune(p: Dictionary, slot: int, rune: String, add: bool) -> Variant:
	var cards := rune_cards()
	var code := rune_code(slot)
	if code.is_empty() or (not rune_refusal(slot, rune).is_empty() if add else not ELAllodsRunes.kinds(code).has(rune)): return null
	# The preset's own list may have this version on another of the equal cards.
	var version := rune_layout()[slot]
	var places := ELAllodsProfile.sockets(p.artifacts, cards)
	for index in cards.size():
		if cards[index] == cards[slot] and places[index] == version:
			p.artifacts.assign(ELAllodsProfile.changed(p.artifacts, cards, index, rune, add))
			return p
	return null

## Second game: the active deck actions, on the deck's 16 fixed slots.
const EL2_DECK_ACTIONS := ["reorder_book", "add_spell", "place_spell", "remove_slot", "deck_to_reserve", "reserve_to_deck", "reserve_to_slot"]

## The second game's active deck as the editor shows it: 16 fixed slots, each
## a spell or "" for a blank one. As in the original editor, a spell taken out
## of the deck leaves its slot blank and a spell can go onto any blank slot;
## the preset itself keeps the spells in slot order without the blanks. The
## layout rides along in the editor's copy of the preset ("slots" and
## "slot_runes", which saving drops); a preset without one, or whose spells
## no longer match it, starts with its spells in the first slots.
static func deck_slots(p: Dictionary) -> Array[String]:
	var cards: Array = p.get("cards", [])
	var slots: Array = p.get("slots", [])
	var result: Array[String] = []
	if slots.size() == maxi(ELDuelCosts.EL2_DECK, cards.size()) and slots.all(func(card: Variant): return card is String) and _same_strings(_slot_cards(slots), cards):
		result.assign(slots)
		return result
	result.assign(cards)
	while result.size() < ELDuelCosts.EL2_DECK: result.append("")
	return result

## The rune counts beside deck_slots (0 on a blank slot).
static func deck_slot_runes(p: Dictionary, slots: Array[String]) -> Array[int]:
	var result: Array[int] = []
	var stored: Array = p.get("slot_runes", [])
	if _same_strings(p.get("slots", []), slots) and stored.size() == slots.size():
		result.assign(stored)
		return result
	var runes: Array = p.get("runes", [])
	var next := 0
	for card: String in slots:
		if card.is_empty(): result.append(0)
		else:
			result.append(int(runes[next]) if next < runes.size() else 0)
			next += 1
	return result

static func _slot_cards(slots: Array) -> Array:
	return slots.filter(func(card: Variant): return card is String and not card.is_empty())

static func _same_strings(a: Array, b: Array) -> bool:
	if a.size() != b.size(): return false
	for index in a.size():
		if not (a[index] is String and b[index] is String and a[index] == b[index]): return false
	return true

## Writes a slot layout back: the layout itself and the spells (and runes) in
## slot order without the blanks.
static func _store_slots(p: Dictionary, slots: Array[String], runes: Array[int]) -> void:
	var cards: Array[String] = []
	var packed: Array[int] = []
	for index in slots.size():
		if slots[index].is_empty(): continue
		cards.append(slots[index])
		packed.append(runes[index])
	p.slots = slots
	p.slot_runes = runes
	p.cards = cards
	p.runes = packed

static func _take_reserve(p: Dictionary, card: String) -> void:
	p.reserve[card] = int(p.reserve[card]) - 1
	if int(p.reserve[card]) <= 0: p.reserve.erase(card)

static func _give_reserve(p: Dictionary, card: String) -> void:
	p.reserve[card] = int(p.reserve.get(card, 0)) + 1

## The second game's deck actions; slot indices are deck_slots positions.
## - reorder_book [from, to]: a deck spell onto another slot; on a spell the
##   two change places, on a blank slot it moves there;
## - add_spell: an available spell into the first blank slot (into the
##   reserve when the deck is full);
## - place_spell [card, slot]: an available spell onto a slot; a spell there
##   goes to the reserve (EL2 manual); outside the slots it is add_spell;
## - remove_slot / deck_to_reserve: the slot's spell is removed / stored in
##   the reserve, the slot left blank;
## - reserve_to_deck: a reserve copy into the first blank slot;
## - reserve_to_slot [card, slot]: a reserve copy onto a slot; a spell there
##   takes its place in the reserve.
func _apply_el2_deck(preset: Dictionary, action: String, value: Variant) -> Variant:
	var p := preset.duplicate(true)
	var slots := deck_slots(p)
	var runes := deck_slot_runes(p, slots)
	var filled := func(slot: int) -> bool: return slot >= 0 and slot < slots.size() and not slots[slot].is_empty()
	match action:
		"reorder_book":
			var from := int(value[0])
			var to := int(value[1])
			if not filled.call(from) or to < 0 or to >= slots.size() or to == from: return null
			ELSpellInventory.swap_slots(slots, from, to)
			ELSpellInventory.swap_slots(runes, from, to)
		"add_spell":
			var blank := slots.find("")
			if blank < 0:
				_give_reserve(p, value)
				return p
			slots[blank] = value
			runes[blank] = 0
		"place_spell":
			var card: String = value[0]
			var slot := int(value[1])
			if slot < 0 or slot >= slots.size(): return _apply_el2_deck(preset, "add_spell", card)
			if slots[slot] == card: return null
			if not slots[slot].is_empty(): _give_reserve(p, slots[slot])
			slots[slot] = card
			runes[slot] = 0
		"remove_slot", "deck_to_reserve":
			var slot := int(value)
			if not filled.call(slot): return null
			if action == "deck_to_reserve": _give_reserve(p, slots[slot])
			slots[slot] = ""
			runes[slot] = 0
		"reserve_to_deck":
			var blank := slots.find("")
			if not p.reserve.has(value) or blank < 0: return null
			_take_reserve(p, value)
			slots[blank] = value
			runes[blank] = 0
		"reserve_to_slot":
			var card: String = value[0]
			var slot := int(value[1])
			if not p.reserve.has(card): return null
			if slot < 0 or slot >= slots.size(): return _apply_el2_deck(preset, "reserve_to_deck", card)
			var displaced := slots[slot]
			if displaced == card: return null
			_take_reserve(p, card)
			if not displaced.is_empty(): _give_reserve(p, displaced)
			slots[slot] = card
			runes[slot] = 0
	_store_slots(p, slots, runes)
	return p

func _cantrip(card: String) -> bool:
	return profile().table("CombatSpells").get(card, {}).get("Rarity") == "Cantrip"

func act(action: String, value: Variant) -> bool:
	if edit.view_only: return false
	var next: Variant = apply(editor_preset(), action, value)
	if next == null: return false
	next.name = editor_preset().name
	_prune_runes(next)
	edit.preset = next
	refresh_editor_lists()
	update_editor()
	return true

## Price of a pending action: the cost difference it would make.
func action_price(action: String, value: Variant) -> Dictionary:
	var next: Variant = apply(editor_preset(), action, value)
	if next == null: return {}
	var before := ELDuelCosts.cost(profile(), editor_preset())
	var after := ELDuelCosts.cost(profile(), next)
	var result := {}
	for r: String in after: result[r] = int(after[r]) - int(before[r])
	return result

func resource_title(index: int) -> String:
	return profile().text("T_RESOURCE_NAME_%d" % (index + 1))

func update_editor() -> void:
	if menu.screen != "duel_editor" or edit.is_empty(): return
	_show_carried()
	var p := editor_preset()
	var price := ELDuelCosts.cost(profile(), p)
	var limit := ELDuelCosts.budget(profile(), int(p.resource_level))
	var short := ELDuelCosts.shortfall(profile(), price, int(p.resource_level))
	var selected := selected_price()
	var resources := ELDuelCosts.resources(profile())
	for i in resources.size():
		var r: String = resources[i]
		if menu.labels.has("cost_" + r):
			menu.labels["cost_" + r].text = str(price[r])
			menu.labels["cost_" + r].add_theme_color_override("font_color", RED if short.has(r) else ELFrontMenu.INK_HOVER)
		if menu.labels.has("budget_" + r): menu.labels["budget_" + r].text = str(limit[r]) if limit.has(r) else "∞"
		if menu.labels.has("item_" + r): menu.labels["item_" + r].text = str(selected.get(r, 0)) if not selected.is_empty() else "-"
	menu.labels.hero_level.text = str(p.level)
	menu.labels.health.text = str(ELDuelPresets.health(profile(), p))
	menu.labels.resource_level.text = str(p.resource_level)
	var problems := errors()
	var name := name_edit.text.strip_edges() if name_edit != null else ""
	var ok: Control = menu.buttons.get("editor_ok")
	if ok != null:
		ok.disabled = edit.view_only or not problems.is_empty() or name.is_empty()
		ok.tooltip_text = "\n".join(problems.map(describe_error)) if not problems.is_empty() and menu.helper_overlay() else ""
	var status: Label = menu.labels.get("errors")
	if status != null:
		# The original only disables OK; the explanation is a helper-overlay readout.
		status.visible = menu.helper_overlay()
		status.text = "View only: built-in presets cannot be changed." if edit.view_only else ("\n" if el1() else "  ·  ").join(problems.slice(0, 2 if el1() else 4).map(describe_error))
		status.add_theme_color_override("font_color", ELFrontMenu.BODY_INK if edit.view_only else RED)
	var hero_levels := ELDuelCosts.hero_levels(profile())
	var res_levels := _editor_resource_levels()
	for pair: Array in [["DecHeroLevel", int(p.level) <= hero_levels.x], ["IncHeroLevel", int(p.level) >= hero_levels.y],
			["DecResLevel", int(p.resource_level) <= res_levels.x], ["IncResLevel", int(p.resource_level) >= res_levels.y]]:
		var control: String = ("EH" if el1() else "EP") + pair[0]
		if menu.buttons.has(control): menu.buttons[control].disabled = edit.view_only or pair[1]
	if book_view != null: book_view.queue_redraw()
	if el1(): _update_el1_left()
	else: _update_el2_misc()
	_update_runes()

## Readable rule error (remake wording; the original shows none).
func describe_error(code: String) -> String:
	var part := code.get_slice(":", 1)
	match code.get_slice(":", 0):
		"budget": return "Over budget: %s" % resource_title(ELDuelCosts.resources(profile()).find(part))
		"book_size": return "The spellbook needs 1-15 spells." if el1() else "The active deck needs exactly 16 spells."
		"copies": return "More than 4 copies: %s" % spell_name(part)
		"colour": return "Another race's spell: %s" % spell_name(part)
		"runes": return "Too many runes in slot %d" % (int(part) + 1)
		"spec": return "Specialisation not allowed for this race"
		"skills": return "At most 5 skills"
		"artifacts" when _allods(String(editor_preset().get("faction", ""))): return _say("A deck holds at most %d runes.") % ELAllodsProfile.RUNE_PLACES
		"artifacts": return "At most %d artifacts" % ELDuelCosts.artifact_limit(profile(), String(editor_preset().get("faction", "")))
		"rune": return _say("First add %s to the deck.") % spell_name(ELAllodsProfile.base(part))
		"artifact": return "Artifact not sold in duels: %s" % spell_name(part)
	return code

func selected_price() -> Dictionary:
	# An artifact selected in the hero's strip shows its own price.
	var owned := int(edit.get("owned", -1))
	var artifacts: Array = editor_preset().get("artifacts", [])
	if rune_mode() and picked_rune().is_empty():
		# The runes of the chosen card.
		var version := rune_code(rune_slot())
		if not version.contains(ELAllodsRunes.MARK): return {}
		var bare := editor_preset().duplicate(true)
		bare.artifacts.erase(version)
		var with := ELDuelCosts.cost(profile(), editor_preset())
		var without := ELDuelCosts.cost(profile(), bare)
		var runes := {}
		for r: String in with: runes[r] = int(with[r]) - int(without[r])
		return runes
	if owned >= 0 and owned < artifacts.size():
		var result := ELDuelCosts.zero(profile())
		ELDuelCosts._add(result, profile().table("CombatSpells").get(artifacts[owned], {}), "Cost")
		return result
	var pending := selected_action()
	return {} if pending.is_empty() else action_price(pending[0], pending[1])

# --- Second game: click to pick up, click to place ---------------------------
# The original deck editor has no drag: a click picks a card up (a deck card,
# a reserve copy or an available spell) and the next click places it.
# - On a deck card the two change places (a reserve copy swaps with it, the
#   deck card going to the reserve; an available spell takes the slot and
#   the deck card goes to the reserve); on a blank deck slot the card goes
#   into that slot, whichever it is (the deck is 16 fixed slots, and a card
#   taken out leaves its slot blank, #356).
# - Anywhere on the available spells a carried deck or reserve card is removed.
# - On the reserve a carried deck card or available spell is stored there and
#   scrolled into view; a carried reserve copy goes back.
# - Elsewhere an available spell goes to the reserve and a deck or reserve
#   card goes back. The same card clicked again goes back.
# Every pick and place clicks (Select3); a click on an empty place with
# nothing carried plays Error. A right click only puts the carried card back.
# The remake's drags and Shift+right-click stay as extra gestures.

func _el2_spells() -> bool:
	return not el1() and not edit.is_empty() and not edit.view_only and int(edit.get("tab", -1)) == 0 and menu.screen == "duel_editor"

func _carried_spell() -> String:
	if not held.is_empty(): return String(held.card)
	var pending := selected_action()
	return String(pending[1]) if pending.size() > 1 and pending[0] == "add_spell" else ""

## Whether `zone` cell `index` is the card being carried (drawn on the pointer).
func is_held(zone: String, index: int) -> bool:
	return not held.is_empty() and held.zone == zone and int(held.index) == index

func _show_carried() -> void:
	var card := _carried_spell() if _el2_spells() else ""
	if card.is_empty(): card = picked_rune()
	ELCursorDriver.carry(profile(), profile().card_icon(card) if not card.is_empty() else null)
	for key: String in ["reserve", "book"]:
		var view: Variant = menu.labels.get(key)
		if view is Control and is_instance_valid(view): (view as Control).queue_redraw()

func _drop_held() -> void:
	held = {}
	if menu != null and menu.profile != null: ELCursorDriver.carry(profile(), null)
	if not edit.is_empty(): _show_carried()

func _sound(path: String) -> void:
	ELUiSounds.play(profile(), path)

## Lets go of the available spell picked in the list.
func _drop_choice() -> void:
	edit.item = -1
	clear_choice()

## Shows the reserve row of the last copy of `card`.
func _reveal_reserve(card: String) -> void:
	var reserve: Variant = menu.labels.get("reserve")
	if not reserve is BookView or not is_instance_valid(reserve): return
	var view: BookView = reserve
	var at: int = view.entries().map(func(entry: Dictionary): return entry.card).rfind(card)
	if at < 0: return
	var row := at / view.columns
	var shown := maxi(1, int(view.size.y / view.cell().y))
	if row < view.offset: view.offset = row
	elif row >= view.offset + shown: view.offset = row - shown + 1
	view.queue_redraw()

## Right button: the carried card goes back. True when one was carried.
func cancel_carried() -> bool:
	if not _el2_spells() or _carried_spell().is_empty(): return false
	held = {}
	_drop_choice()
	_sound(SELECT_SOUND)
	update_editor()
	return true

## A click on a deck (`zone` "book") or reserve cell; `index` -1 is blank
## space. False when the second game's rules do not apply here.
func click_cell(zone: String, index: int, double_click: bool) -> bool:
	if not _el2_spells(): return false
	if double_click:
		# The remake's double-click move: the first click's pick is let go.
		held = {}
		return false
	var p := editor_preset()
	if not held.is_empty():
		var from := held
		held = {}
		if from.zone == zone and int(from.index) == index:
			_sound(SELECT_SOUND)
			update_editor()
			return true
		if zone == "book" and from.zone == "book" and index < 0:
			# Beside the deck's slots a carried deck card stays carried.
			held = from
			return true
		if zone == "book":
			if from.zone == "reserve": act("reserve_to_slot", [from.card, index])
			else: act("reorder_book", [int(from.index), index])
		elif from.zone == "book" and act("deck_to_reserve", int(from.index)):
			_reveal_reserve(String(from.card))
		_sound(SELECT_SOUND)
		update_editor()
		return true
	var card := _carried_spell()
	if not card.is_empty():
		_drop_choice()
		if zone == "book": act("place_spell", [card, index])
		elif act("spell_to_reserve", card): _reveal_reserve(card)
		_sound(SELECT_SOUND)
		update_editor()
		return true
	var view: Variant = menu.labels.get(zone)
	# A blank deck slot with nothing carried is an empty place too.
	if index < 0 or not view is BookView or String((view as BookView).entries()[index].card).is_empty():
		_sound(ERROR_SOUND)
		return true
	held = {"zone": zone, "index": index, "card": (view as BookView).entries()[index].card}
	_sound(SELECT_SOUND)
	update_editor()
	return true

## Clicks on the available spells while a card is carried: a deck or
## reserve card is removed anywhere on the list; an available spell goes
## back when clicked again and to the reserve from the list's blank space.
func _spell_list_input(event: InputEvent) -> void:
	if not _el2_spells() or not event is InputEventMouseButton or not event.pressed: return
	if event.button_index == MOUSE_BUTTON_RIGHT and not event.shift_pressed:
		if cancel_carried(): right_list.accept_event()
		return
	if event.button_index != MOUSE_BUTTON_LEFT or event.double_click: return
	var index := right_list.get_item_at_position(event.position, true)
	if not held.is_empty():
		var from := held
		held = {}
		if from.zone == "reserve": act("remove_reserve", from.card)
		else: act("remove_slot", int(from.index))
		_sound(SELECT_SOUND)
		update_editor()
		right_list.accept_event()
		return
	var card := _carried_spell()
	if index < 0:
		if card.is_empty(): _sound(ERROR_SOUND)
		else:
			_drop_choice()
			if act("spell_to_reserve", card): _reveal_reserve(card)
			_sound(SELECT_SOUND)
			update_editor()
		right_list.accept_event()
		return
	if index == int(edit.get("item", -1)):
		_drop_choice()
		_sound(SELECT_SOUND)
		update_editor()
		right_list.accept_event()
		return
	# The list selects the spell itself: it is now carried.
	_sound(SELECT_SOUND)

## Clicks beside the lists: an available spell goes to the reserve, a deck or
## reserve card goes back; a right click puts the carried card back.
func _backdrop_input(event: InputEvent) -> void:
	if not _el2_spells() or not event is InputEventMouseButton or not event.pressed: return
	if event.button_index == MOUSE_BUTTON_RIGHT and not event.shift_pressed:
		cancel_carried()
		return
	if event.button_index != MOUSE_BUTTON_LEFT or _carried_spell().is_empty(): return
	if held.is_empty():
		var card := _carried_spell()
		_drop_choice()
		if act("spell_to_reserve", card): _reveal_reserve(card)
	held = {}
	_sound(SELECT_SOUND)
	update_editor()

## The buy action for the selected right-panel item (or the picked EL2 artifact).
func selected_action() -> Array:
	var art := int(edit.get("art", -1))
	if not el1() and int(edit.tab) == 1 and art >= 0:
		var choices := artifact_choices()
		return ["add_artifact", choices[art]] if art < choices.size() else []
	var item := int(edit.get("item", -1))
	if item < 0 or item >= right_items.size(): return []
	var entry: Dictionary = right_items[item]
	if entry.action == "put_rune": return [entry.action, [rune_slot(), entry.value]]
	return [entry.action, entry.value]

func buy() -> void:
	if not picked_rune().is_empty():
		put_rune(rune_slot(), picked_rune())
		return
	var pending := selected_action()
	if not pending.is_empty(): act(pending[0], pending[1])

func give_back() -> void:
	var item := int(edit.get("item", -1))
	var p := editor_preset()
	if el1() and edit.tab == 2:
		act("remove_rune", int(edit.slot))
		return
	if el1() and edit.tab == 0 and int(edit.slot) >= 0:
		act("remove_slot", int(edit.slot))
		edit.slot = -1
		return
	if rune_mode():
		var runes := ELAllodsRunes.kinds(rune_code(rune_slot()))
		if not runes.is_empty(): take_rune(rune_slot(), runes.back())
		return
	if el1() and edit.tab == 3:
		# Back returns the artifact selected in the hero's strip.
		return_artifact()
		return
	if item < 0 or item >= right_items.size(): return
	var entry: Dictionary = right_items[item]
	match entry.action:
		"add_spell":
			var at: int = (Array(p.cards) if el1() else Array(deck_slots(p))).rfind(entry.value)
			if at >= 0: act("remove_slot", at)
		"add_skill": act("remove_skill", entry.value)
		"set_spec": act("set_spec", "NONE")

## Buys an artifact (copies allowed). Returns whether it was added.
func buy_artifact(code: String) -> bool:
	return act("add_artifact", code)

## Returns the artifact selected in the hero's strip.
func return_artifact() -> bool:
	var owned := int(edit.get("owned", -1))
	if owned < 0: return false
	edit.owned = -1
	if act("remove_artifact_at", owned): return true
	update_editor()
	return false

## Click on the hero's artifact strip: in the second game a picked list
## artifact is dropped into the strip; otherwise the clicked artifact is
## selected (again: deselected).
func strip_clicked(index: int) -> void:
	if edit.view_only: return
	if not el1() and int(edit.get("art", -1)) >= 0:
		var pending := selected_action()
		edit.art = -1
		var all: ItemList = menu.labels.get("all_artifacts")
		if all != null: all.deselect_all()
		if not pending.is_empty(): act(pending[0], pending[1])
		update_editor()
		return
	var artifacts: Array = editor_preset().artifacts
	edit.owned = index if index >= 0 and index < artifacts.size() and index != int(edit.get("owned", -1)) else -1
	if int(edit.owned) >= 0 and right_list != null and is_instance_valid(right_list) and not el1():
		right_list.deselect_all()
		edit.item = -1
	update_editor()

## Second game: a click on the list while a hero artifact is selected returns
## it; otherwise it picks the clicked artifact.
func artifact_list_clicked(index: int) -> void:
	if int(edit.get("owned", -1)) >= 0:
		menu.labels.all_artifacts.deselect_all()
		edit.art = -1
		return_artifact()
		return
	edit.art = index
	edit.item = -1
	clear_choice()
	update_editor()

func save_editor() -> void:
	if edit.view_only or not errors().is_empty(): return
	var name := name_edit.text.strip_edges()
	if not ELDuelPresets.valid_name(name):
		var text := profile().text("T_MB_WRONG_PRESET_NAME")
		show_message(text if not text.begins_with("T_MB") else "A preset name must not be empty or contain: | \\ / : * ? \" < > . [ ] , ; =")
		return
	if not el1():
		for preset: Dictionary in _shipped():
			if String(preset.name) == name:
				show_message(profile().text("T_MB_CANT_OVERWRITE_PRESET"))
				return
	var write := func():
		var failure := ELDuelPresets.save_user(profile(), editor_preset(), name)
		if not failure.is_empty():
			show_message("The preset could not be saved (%s)." % failure)
			return
		_close_editor("user:" + name)
	if ELDuelPresets.user_exists(profile(), name) and edit.source != "user:" + name:
		show_message(profile().text("T_MB_OVERWRITE_PRESET"), write, true)
	else: write.call()

func _resource_cell(key: String, rect: Rect2, size_px := 15) -> Label:
	var label := menu._label(key, "", rect, size_px, ELFrontMenu.INK_HOVER)
	label.clip_text = true
	return label

func _right_list(rect: Rect2, icons: bool, grid := 0) -> ItemList:
	var item_list := ItemList.new()
	item_list.position = rect.position
	item_list.size = rect.size
	_transparent(item_list)
	if icons: item_list.fixed_icon_size = Vector2i(32, 32)
	if grid > 0:
		# Icon grid over the original cells (EL2 panels): the art's cells are
		# 53 px wide and EL2_GRID_ROW high from the bounds' top left; each
		# picture sits 3 px inside its cell, one row per scroll step.
		var cell := floorf(rect.size.x / grid)
		var side := int(EL2_GRID_ROW) - 6
		item_list.max_columns = grid
		item_list.icon_mode = ItemList.ICON_MODE_TOP
		item_list.same_column_width = true
		item_list.fixed_column_width = int(cell)
		item_list.fixed_icon_size = Vector2i(side, side)
		item_list.set_meta("row_height", EL2_GRID_ROW)
		var inset := StyleBoxEmpty.new()
		inset.content_margin_top = 3
		item_list.add_theme_stylebox_override("panel", inset)
		item_list.add_theme_constant_override("h_separation", 0)
		item_list.add_theme_constant_override("v_separation", int(EL2_GRID_ROW) - side)
		# The wheel scrolls whole rows, keeping the pictures in the cells.
		item_list.gui_input.connect(func(event: InputEvent):
			if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
				_scroll(item_list, -1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
				item_list.accept_event())
		item_list.add_theme_constant_override("icon_margin", 0)
		item_list.add_theme_constant_override("line_separation", 0)
		var empty := StyleBoxEmpty.new()
		for style in ["selected", "selected_focus", "cursor", "cursor_unfocused", "hovered"]: item_list.add_theme_stylebox_override(style, empty)
		var frame := StyleBoxFlat.new()
		frame.bg_color = Color(0, 0, 0, 0)
		frame.border_color = ELFrontMenu.INK_HOVER
		frame.set_border_width_all(2)
		item_list.add_theme_stylebox_override("selected", frame)
		item_list.add_theme_stylebox_override("selected_focus", frame)
	menu.canvas.add_child(item_list)
	return item_list

# --- First-game editor (EditHero) ---------------------------------------------

func _build_el1_editor() -> void:
	var p := editor_preset()
	_text("EHCaption")
	_text("EHRaceText")
	_race_controls("EHRaceLeft", "EHRaceRight")
	_text("EHBP1", null, ELFrontMenu.TITLE_INK, HORIZONTAL_ALIGNMENT_LEFT)
	_text("EHBP2", null, ELFrontMenu.TITLE_INK, HORIZONTAL_ALIGNMENT_LEFT)
	var dec := _auto("EHDecHeroLevel", change_hero_level.bind(-1))
	var inc := _auto("EHIncHeroLevel", change_hero_level.bind(1))
	var level_box := _between(dec, inc)
	_value("hero_level", "", level_box)
	_value("health", "", Rect2(level_box.position + Vector2(0, 29), level_box.size))
	_text("EHResLevel", null, ELFrontMenu.TITLE_INK, HORIZONTAL_ALIGNMENT_LEFT)
	var rdec := _auto("EHDecResLevel", change_resource_level.bind(-1))
	var rinc := _auto("EHIncResLevel", change_resource_level.bind(1))
	_value("resource_level", "", _between(rdec, rinc))
	# Resource table: one row per resource, each number centred in its box of
	# the art (selected item, preset cost, budget).
	var panel := menu.shift("EditHero")
	var resources := ELDuelCosts.resources(profile())
	for i in resources.size():
		var r: String = resources[i]
		var step := Vector2(0, EL1_RESOURCE_STEP * i)
		var boxes: Array[Rect2] = []
		for box: Rect2 in EL1_RESOURCE_BOXES: boxes.append(Rect2(box.position + panel + step, box.size).grow_individual(2, 1, 2, 1))
		# The resource icons are part of the art; their names are tooltips.
		var hint := Control.new()
		hint.position = Vector2(boxes[0].position.x - 46, boxes[0].get_center().y - 15)
		hint.size = Vector2(30, 30)
		hint.tooltip_text = resource_title(i)
		menu.canvas.add_child(hint)
		_resource_cell("item_" + r, boxes[0])
		_resource_cell("cost_" + r, boxes[1])
		_resource_cell("budget_" + r, boxes[2])
	_button("EHBuy", buy)
	_button("EHBack", give_back)
	# Left: artifacts, specialisation and skills, the spellbook.
	var runes := _allods(String(p.faction))
	_text("EHArtifacts", _say("Special runes") if runes else null)
	_text("EHSpecAndSkills")
	_text("EHSpellsText")
	# The hero's artifacts: five cells between the strip's scroll arrows.
	var strip := _artifact_strip(_rect("EHArtifactsView").grow_individual(-24, -4, -24, -4))
	_nested_button("EHEquipScrL", func(): strip.scroll(-1))
	_nested_button("EHEquipScrR", func(): strip.scroll(1))
	_text("EHHeroSpec", "", ELFrontMenu.INK_HOVER)
	for i in 5:
		_text("EHSkill%d" % (i + 1), "", ELFrontMenu.INK_HOVER, HORIZONTAL_ALIGNMENT_LEFT)
		_skill_icon_slot("EHSkill%d" % (i + 1), Vector2(-26, -2), 21)
	book_view = BookView.new()
	book_view.screen = self
	var spells := _rect("EHSpellsView")
	book_view.position = spells.position
	book_view.size = spells.size
	book_view.columns = 5
	book_view.slots = ELDuelCosts.EL1_BOOK
	menu.canvas.add_child(book_view)
	menu.labels["book"] = book_view
	_drop_zone(book_view, "book")
	_drag_source(strip, "rune" if runes else "strip", strip.carried)
	_drop_zone(strip, "strip")
	# Right: five tabs over one list.
	for index in EL1_TABS.size():
		var tab := _button(EL1_TABS[index], select_tab.bind(index))
		if tab != null:
			tab.active = index == int(edit.tab)
			var caption := _caption_on(tab, _say("Special runes") if runes and index == 3 else menu._caption(EL1_TABS[index]), 15)
			# The label grew around the caption before it was shrunk to fit.
			if runes and index == 3 and caption != null: caption.size = tab.size
	_text("EHRightCaption%d" % (int(edit.tab) + 1), _say("Choice of runes") if runes and int(edit.tab) == 3 else null)
	choice_view = ChoiceView.new()
	choice_view.screen = self
	choice_view.grid = int(edit.tab) in EL1_GRID_TABS
	var panel_shift := menu.shift("EditHero")
	if choice_view.grid:
		choice_view.position = EL1_GRID_ORIGIN + panel_shift
		choice_view.size = Vector2(EL1_GRID_SIZE) * EL1_GRID_CELL
	else:
		choice_view.position = EL1_ROWS_BOX.position + panel_shift
		choice_view.size = EL1_ROWS_BOX.size
	menu.canvas.add_child(choice_view)
	menu.labels["choices"] = choice_view
	if runes and int(edit.tab) == 3:
		# Below the seven runes: what they make of the chosen card.
		var note := RuneNote.new()
		note.screen = self
		note.position = choice_view.position + Vector2(0, 2 * EL1_GRID_CELL + 1)
		note.size = Vector2(choice_view.size.x, 5 * EL1_GRID_CELL - 2)
		menu.canvas.add_child(note)
		menu.labels["rune_note"] = note
	_drag_source(choice_view, "choice", choice_view.carried)
	_drop_zone(choice_view, "choice")
	# The views' own scroll arrows: EHScrollU2/D2 (CSpellsView) and U1/D1
	# (CSkillsView, the artifacts) at the grid, U3/D3 (CSpecsView) at the rows.
	var arrows := "3"
	if choice_view.grid: arrows = "2" if int(edit.tab) == 0 else "1"
	var up := _button("EHScrollU" + arrows, func(): choice_view.scroll(-1))
	var down := _button("EHScrollD" + arrows, func(): choice_view.scroll(1))
	# Each tab's list has the original scroller thumb between its arrows.
	menu.labels["choice_thumb"] = ELListThumb.for_list(menu.canvas, choice_view, choice_view.total_rows, up, down, ELListThumb.art(profile()))
	# The specialisation and skills block takes dropped skills and
	# specialisations; its owned skills drag back to the list.
	var skills := _zone_control(Rect2(Vector2(13, 206) + panel_shift, Vector2(310, 128)))
	_drop_zone(skills, "skills")
	_drag_source(skills, "skills", func(local: Vector2): return _carried_skill(skills, local))
	refresh_editor_lists()

func select_tab(index: int) -> void:
	held = {}
	edit.tab = index
	edit.item = -1
	edit.art = -1
	edit.owned = -1
	menu.show_screen("duel_editor")

func refresh_editor_lists() -> void:
	if not el1():
		if right_list != null and is_instance_valid(right_list): _refresh_el2_lists()
		return
	if choice_view == null or not is_instance_valid(choice_view): return
	var p := editor_preset()
	right_items.clear()
	if el1():
		match int(edit.tab):
			0:
				for card: String in spell_choices():
					var copies := Array(p.cards).count(card)
					right_items.append({"action": "add_spell", "value": card, "label": "%s%s" % [spell_name(card), "  ×%d" % copies if copies > 0 else ""], "count": copies, "icon": profile().card_icon(card), "tooltip": spell_tooltip(card, true)})
			1:
				for code: String in ELDuelCosts.duel_skills(profile(), String(p.faction)):
					var rank := int(p.skills.get(code, -1))
					right_items.append({"action": "add_skill", "value": code, "label": skill_name(code, maxi(rank, 0)) if rank >= 0 else skill_name(code, 0).trim_suffix(" I"), "owned": rank >= 0,
						"rank": rank, "icon": ELBuildingMessageView.skill_icon(profile(), code, maxi(rank, 0))})
			2:
				var capacity := ELDuelCosts.rune_capacity(p.skills)
				for i in p.cards.size():
					var runes := int(p.runes[i]) if i < p.runes.size() else 0
					right_items.append({"action": "add_rune", "value": i, "label": "%d. %s" % [i + 1, spell_name(p.cards[i])], "count_text": "∞" if _cantrip(p.cards[i]) else "%d/%d" % [runes, capacity], "tooltip": spell_tooltip(p.cards[i], false, i)})
			3 when _allods(String(p.faction)): right_items.assign(_rune_items())
			3:
				for code: String in artifact_choices():
					var count := Array(p.artifacts).count(code)
					right_items.append({"action": "add_artifact", "value": code, "label": "%s%s" % [spell_name(code), "  ×%d" % count if count > 0 else ""], "count": count, "icon": card_picture(code), "tooltip": artifact_tooltip(code, true)})
			4:
				for code: String in spec_choices():
					right_items.append({"action": "set_spec", "value": code, "label": spec_name(code), "owned": p.specialization == code})
	choice_view.scroll(0)
	if book_view != null: book_view.queue_redraw()

func _skill_icon_slot(control: String, offset: Vector2, side: float) -> void:
	var rect := _rect(control)
	var icon := TextureRect.new()
	icon.position = rect.position + offset
	icon.size = Vector2(side, side)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu.canvas.add_child(icon)
	menu.labels[control + "_icon"] = icon

## Owned skills, sorted by code, on the five original skill rows.
func _show_skills(prefix: String) -> void:
	var p := editor_preset()
	var codes: Array = p.skills.keys()
	codes.sort()
	for i in 5:
		var control := "%s%d" % [prefix, i + 1]
		if menu.labels.has(control): menu.labels[control].text = skill_name(codes[i], int(p.skills[codes[i]])) if i < codes.size() else ""
		if menu.labels.has(control + "_icon"): menu.labels[control + "_icon"].texture = ELBuildingMessageView.skill_icon(profile(), codes[i], int(p.skills[codes[i]])) if i < codes.size() else null

func _update_el1_left() -> void:
	var p := editor_preset()
	menu.labels.EHHeroSpec.text = spec_name(String(p.specialization))
	_show_skills("EHSkill")
	if menu.labels.has("artifacts"): menu.labels.artifacts.queue_redraw()

func _artifact_strip(rect: Rect2) -> Control:
	var strip: Control = RuneStrip.new() if _allods(String(editor_preset().faction)) else ArtifactStrip.new()
	strip.screen = self
	strip.position = rect.position
	strip.size = rect.size
	menu.canvas.add_child(strip)
	menu.labels["artifacts"] = strip
	return strip

# --- Second-game editor (EditPresetA6) ----------------------------------------

func _build_el2_editor() -> void:
	_text("EPHdrMain")
	_race_controls("EPRaceLeft", "EPRaceRight")
	for control: String in ["EPHdrLevel", "EPHdrLife"]: _text(control)
	_auto("EPDecHeroLevel", change_hero_level.bind(-1))
	_auto("EPIncHeroLevel", change_hero_level.bind(1))
	_value("hero_level", "", _rect("EPDigLevel"))
	_value("health", "", _rect("EPDigLife"))
	_fitted_header("EPHdrResLev")
	_auto("EPDecResLevel", change_resource_level.bind(-1))
	_auto("EPIncResLevel", change_resource_level.bind(1))
	_value("resource_level", "", _rect("EPDigResLev"))
	# The cost rows end at their resource cells, clear of the panel's left
	# edge and the tabs (the original captions begin on the tab border).
	var costs := [_fitted_header("EPHdrSelectedItem", 14.0), _fitted_header("EPHdrPresetCost", 14.0)]
	if costs.all(func(label: Label): return label != null):
		# One size for both rows.
		var smallest := mini(costs[0].get_theme_font_size("font_size"), costs[1].get_theme_font_size("font_size"))
		for label: Label in costs: label.add_theme_font_size_override("font_size", smallest)
	# Rows: budget (resource level), selected item, preset cost; one column per resource.
	var resources := ELDuelCosts.resources(profile())
	for i in resources.size():
		var r: String = resources[i]
		_resource_cell("budget_" + r, _rect("EPRes1%d" % (i + 1)))
		_resource_cell("item_" + r, _rect("EPRes2%d" % (i + 1)))
		_resource_cell("cost_" + r, _rect("EPRes3%d" % (i + 1)))
		var tip := _rect("EPRes%dTT" % (i + 1))
		if tip.size != Vector2.ZERO:
			var hint := Control.new()
			hint.position = tip.position
			hint.size = tip.size
			hint.tooltip_text = resource_title(i)
			menu.canvas.add_child(hint)
	for pair: Array in [["EPTabSpells", 0], ["EPTabMisc", 1]]:
		var tab := FlatText.new()
		tab.menu = menu
		tab.caption = menu._caption(pair[0])
		tab.font_size = 18
		var rect := _rect(pair[0])
		tab.position = rect.position
		tab.size = rect.size
		tab.active = int(edit.tab) == pair[1]
		menu.canvas.add_child(tab)
		menu.buttons[pair[0]] = tab
		tab.pressed.connect(select_tab.bind(pair[1]))
	if int(edit.tab) == 0: _build_el2_spells()
	else: _build_el2_misc()

## A caption right-aligned in its control, shrunk to fit; `inset` keeps it
## that far from the control's left edge.
func _fitted_header(control: String, inset := 0.0) -> Label:
	var label := _text(control, null, ELFrontMenu.TITLE_INK, HORIZONTAL_ALIGNMENT_RIGHT)
	if label == null: return null
	var bounds := _rect(control)
	bounds.position.x += inset
	bounds.size.x = maxf(1.0, bounds.size.x - inset)
	var font := label.get_theme_font("font")
	var size_px := label.get_theme_font_size("font_size")
	var width := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	if width > bounds.size.x:
		label.add_theme_font_size_override("font_size", maxi(1, floori(size_px * bounds.size.x / width)))
	label.position = bounds.position
	label.size = bounds.size
	return label

func _build_el2_spells() -> void:
	for control: String in ["EPHdrReserveSpells", "EPHdrDeck", "EPHdrAllSpells"]: _text(control)
	var reserve := BookView.new()
	reserve.screen = self
	reserve.reserve = true
	var bag := _rect("EPBagBounds")
	reserve.position = bag.position
	reserve.size = bag.size
	reserve.columns = 8
	reserve.slots = 16
	menu.canvas.add_child(reserve)
	menu.labels["reserve"] = reserve
	book_view = BookView.new()
	book_view.screen = self
	var deck := _rect("EPASpellsBounds")
	book_view.position = deck.position
	book_view.size = deck.size
	book_view.columns = 8
	book_view.slots = ELDuelCosts.EL2_DECK
	menu.canvas.add_child(book_view)
	menu.labels["book"] = book_view
	right_list = _right_list(_rect("EPAllSpellsBounds"), true, 5)
	held = {}
	right_list.gui_input.connect(_spell_list_input)
	_drop_zone(reserve, "reserve")
	_drop_zone(book_view, "book")
	_drag_source(right_list, "choice", func(local: Vector2): return _list_item(right_list, local))
	_drop_zone(right_list, "choice")
	right_list.item_selected.connect(func(index: int):
		edit.item = index
		update_editor())
	right_list.item_activated.connect(func(index: int):
		edit.item = index
		buy())
	_arrow_states(_button("EPScrollUp2", func(): _scroll(right_list, -1)), _button("EPScrollDown2", func(): _scroll(right_list, 1)),
		func(): return _list_can(right_list, -1), func(): return _list_can(right_list, 1))
	_arrow_states(_button("EPScrollUp1", func(): reserve.scroll(-1)), _button("EPScrollDown1", func(): reserve.scroll(1)),
		func(): return reserve.can_scroll(-1), func(): return reserve.can_scroll(1))
	_refresh_el2_lists()

func _build_el2_misc() -> void:
	for control: String in ["EPHdrSpec", "EPHdrSkills", "EPHdrArtifacts", "EPHdrAllSkills", "EPHdrAllArtifacts"]: _text(control)
	var runes := _allods(String(editor_preset().faction))
	if runes: _fit_caption(menu.labels.EPHdrAllSkills, _say("Available skills and runes"))
	_text("EPActiveSpec", "", ELFrontMenu.INK_HOVER, HORIZONTAL_ALIGNMENT_LEFT)
	var drop := _button("EPDrop1Btn", open_spec_menu)
	if drop != null: menu.buttons["spec_drop"] = drop
	for i in 5:
		_text("EPSkill%d" % (i + 1), "", ELFrontMenu.INK_HOVER, HORIZONTAL_ALIGNMENT_LEFT)
		_skill_icon_slot("EPSkill%d" % (i + 1), Vector2(-36, 2), 21)
	var own := Button.new()
	own.flat = true
	var skill_rect := _rect("EPSkillsBounds")
	own.position = skill_rect.position
	own.size = skill_rect.size
	own.focus_mode = Control.FOCUS_NONE
	# The double-click stands in for the original drag; its hint is a
	# helper-overlay readout like the rule reasons.
	if menu.helper_overlay(): own.tooltip_text = "Double-click a skill to lower or remove it."
	own.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and event.double_click:
			var row := int((event.position.y) / 26.0)
			var codes: Array = editor_preset().skills.keys()
			codes.sort()
			if row >= 0 and row < codes.size(): act("remove_skill", codes[row]))
	menu.canvas.add_child(own)
	# Artifacts: pick one in the list and drop it on the hero's cells, or pick
	# a hero artifact and drop it back on the list (double-click buys,
	# right-click or double-click on the hero's cell returns).
	if runes:
		_build_el2_runes(own)
		return
	var artifacts := _right_list(_rect("EPAllArtifactsBounds"), true, 8)
	menu.labels["all_artifacts"] = artifacts
	# The artifacts for sale show their charges, as in the original (#122).
	var charges := ChargeOverlay.new()
	charges.screen = self
	charges.list = artifacts
	artifacts.add_child(charges)
	right_list = _right_list(_rect("EPAllSkillsBounds"), true, 8)
	right_list.item_selected.connect(func(index: int):
		edit.item = index
		edit.art = -1
		edit.owned = -1
		artifacts.deselect_all()
		update_editor())
	right_list.item_activated.connect(func(index: int):
		edit.item = index
		edit.art = -1
		buy())
	artifacts.item_clicked.connect(func(index: int, _at: Vector2, mouse: int):
		if mouse == MOUSE_BUTTON_LEFT: artifact_list_clicked(index))
	artifacts.item_activated.connect(func(index: int):
		edit.owned = -1
		edit.art = -1
		artifacts.deselect_all()
		buy_artifact(artifact_choices()[index]))
	artifacts.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and artifacts.get_item_at_position(event.position, true) < 0 and int(edit.owned) >= 0:
			return_artifact())
	_arrow_states(_button("EPScrollUp3", func(): _scroll(artifacts, -1)), _button("EPScrollDown3", func(): _scroll(artifacts, 1)),
		func(): return _list_can(artifacts, -1), func(): return _list_can(artifacts, 1))
	var strip := _artifact_strip(_rect("EPArtifactsBounds"))
	_drag_source(right_list, "choice", func(local: Vector2): return _list_item(right_list, local))
	_drop_zone(right_list, "choice")
	_drag_source(artifacts, "artifacts", func(local: Vector2): return _list_item(artifacts, local))
	_drop_zone(artifacts, "artifacts")
	_drag_source(own, "skills", func(local: Vector2): return _carried_skill(own, local))
	_drop_zone(own, "skills")
	_drag_source(strip, "strip", strip.carried)
	_drop_zone(strip, "strip")
	_refresh_el2_lists()

## An Allods hero has no artifacts. The runes lie below the skills, and the
## deck with its reserve, which they are put on, takes the artifacts' list.
func _build_el2_runes(own_skills: Control) -> void:
	var cards := BookView.new()
	cards.screen = self
	cards.runes = true
	cards.columns = 8
	cards.slots = 16
	var place := _rect("EPAllArtifactsBounds")
	cards.position = place.position
	cards.size = place.size
	menu.canvas.add_child(cards)
	menu.labels["rune_cards"] = cards
	right_list = _right_list(_rect("EPAllSkillsBounds"), true, 8)
	# A click picks an entry, a second one lets a picked rune go.
	var fresh := [false]
	right_list.item_selected.connect(func(index: int):
		fresh[0] = true
		if right_items[index].action == "put_rune": pick_rune(index)
		else: edit.item = index
		update_editor())
	right_list.item_clicked.connect(func(index: int, _at: Vector2, mouse: int):
		if mouse == MOUSE_BUTTON_RIGHT: rune_back()
		elif mouse == MOUSE_BUTTON_LEFT and not fresh[0] and not picked_rune().is_empty() and int(edit.item) == index:
			pick_rune(-1)
			update_editor()
		fresh[0] = false)
	right_list.item_activated.connect(func(index: int):
		edit.item = index
		right_list.select(index)
		buy())
	_arrow_states(_button("EPScrollUp3", func(): cards.scroll(-1)), _button("EPScrollDown3", func(): cards.scroll(1)),
		func(): return cards.can_scroll(-1), func(): return cards.can_scroll(1))
	var strip := _artifact_strip(_rect("EPArtifactsBounds"))
	_drag_source(right_list, "choice", func(local: Vector2): return _list_item(right_list, local))
	_drop_zone(right_list, "choice")
	_drop_zone(cards, "cards")
	_drag_source(own_skills, "skills", func(local: Vector2): return _carried_skill(own_skills, local))
	_drop_zone(own_skills, "skills")
	_drag_source(strip, "rune", strip.carried)
	_drop_zone(strip, "strip")
	_refresh_el2_lists()

## EPDropDown1 under EPDrop1Btn, on its own cut parts and arrows; a click
## elsewhere closes it.
func open_spec_menu() -> void:
	var old: Variant = menu.labels.get("spec_menu")
	if is_instance_valid(old) and old is Control:
		_close_spec_menu()
		return
	var choices := spec_choices()
	var catcher := Control.new()
	catcher.name = "SpecMenuCatcher"
	catcher.mouse_filter = Control.MOUSE_FILTER_STOP
	catcher.position = Vector2.ZERO
	catcher.size = menu.canvas.size
	catcher.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed: _close_spec_menu())
	menu.canvas.add_child(catcher)
	var list := ELArtDropList.new()
	list.name = "EPDropDown1"
	menu.canvas.add_child(list)
	var pieces: Array = []
	for row: Dictionary in menu.rows("EPDropDown1TexturesCtrl"): pieces.append(menu.cut(row))
	list.setup(pieces, ELArtDropList.row_font(), menu._square("EPDropDown1Up"), menu._square("EPDropDown1Down"))
	list.thumb_texture = ELArtDropList.thumb_art(profile())
	list.place(_rect("EPDropDown1"))
	var names: Array = []
	var tips: Array = []
	for code: String in choices:
		names.append(spec_name(code))
		tips.append(profile().text(str(profile().table("HeroesSpecs").get(code, {}).get("Desc", ""))) if code != "NONE" else "")
	list.fill(names, tips, choices.find(String(editor_preset().specialization)))
	list.chosen.connect(func(index: int):
		_close_spec_menu()
		if index >= 0 and index < choices.size(): act("set_spec", choices[index]))
	menu.labels["spec_menu"] = list
	menu.labels["spec_menu_catcher"] = catcher

func _close_spec_menu() -> void:
	for key: String in ["spec_menu", "spec_menu_catcher"]:
		var node: Variant = menu.labels.get(key)
		if is_instance_valid(node) and node is Node: node.queue_free()
		menu.labels.erase(key)

func _refresh_el2_lists() -> void:
	if right_list == null: return
	var p := editor_preset()
	var keep := right_list.get_v_scroll_bar().value
	right_list.clear()
	right_items.clear()
	if int(edit.tab) == 0:
		for card: String in spell_choices():
			var copies := Array(p.cards).count(card) + int(p.reserve.get(card, 0))
			var row: Dictionary = profile().table("CombatSpells")[card]
			var price := []
			for r: String in ELDuelCosts.EL2_RESOURCES: price.append(int(row.get("Cost" + r, 0)))
			right_items.append({"action": "add_spell", "value": card, "label": "%s\n%d / %d / %d%s" % [spell_name(card), price[0], price[1], price[2], "  ×%d" % copies if copies > 0 else ""], "icon": profile().card_icon(card), "tooltip": spell_tooltip(card, true)})
	else:
		for code: String in ELDuelCosts.duel_skills(profile(), String(p.faction)):
			var rank := int(p.skills.get(code, -1))
			right_items.append({"action": "add_skill", "value": code, "label": skill_name(code, mini(rank + 1, 2)), "owned": rank >= 0,
				"icon": ELBuildingMessageView.skill_icon(profile(), code, mini(rank + 1, 2))})
		if _allods(String(p.faction)):
			# The runes begin a row of their own.
			while right_items.size() % right_list.max_columns != 0: right_items.append({"action": "", "value": "", "label": ""})
			right_items.append_array(_rune_items())
		var all: ItemList = menu.labels.get("all_artifacts")
		if all != null and is_instance_valid(all) and all.item_count == 0:
			for code: String in artifact_choices():
				var index := all.add_item("", card_picture(code))
				all.set_item_tooltip(index, artifact_tooltip(code, true))
		if menu.labels.has("artifacts"): menu.labels.artifacts.queue_redraw()
	for entry: Dictionary in right_items:
		# Icon grid: the name and price are the tooltip.
		var index := right_list.add_item("", entry.get("icon"))
		right_list.set_item_tooltip(index, entry.get("tooltip", entry.label))
		if entry.action == "": right_list.set_item_disabled(index, true)
		if entry.get("dim", false): right_list.set_item_icon_modulate(index, Color(0.4, 0.4, 0.4))
		if entry.get("owned", false) and int(p.skills.get(entry.value, -1)) >= ELHeroSkills.MAX_RANK: right_list.set_item_icon_modulate(index, Color(0.5, 0.5, 0.5))
	if int(edit.item) >= 0 and int(edit.item) < right_items.size(): right_list.select(int(edit.item))
	right_list.get_v_scroll_bar().value = keep
	if menu.labels.has("reserve"): menu.labels.reserve.scroll(0)
	if book_view != null: book_view.queue_redraw()

func _update_el2_misc() -> void:
	if int(edit.tab) == 0:
		if menu.labels.has("reserve"): menu.labels.reserve.queue_redraw()
		return
	var p := editor_preset()
	if menu.labels.has("EPActiveSpec"): menu.labels.EPActiveSpec.text = spec_name(String(p.specialization))
	_show_skills("EPSkill")

# --- Round result / duel summary ----------------------------------------------

## Shows the RoundResult panel over the battle after a round
## (CDuelIntermediateScreen). `last` is that round from the chosen side's view: win 1,
## draw 0, loss -1. The second game shows it after every round: between rounds
## (header T_RR_HDR_END_OF_ROUND, verdict T_RR_ROUND_*, Surrender = RRCancel)
## and, with `final`, at the end of the match (T_RR_HDR_END_OF_DUEL, the
## match verdict T_RR_DUEL_*, and "Save duel replay" in RRCancel's place).
func show_round(duel_match: ELDuelMatch, names: Array, last := 0, final := false, perspective := 0, deck_seconds := -1, waiting := false) -> void:
	round_info = {"match": duel_match, "names": names, "last": last, "final": final, "perspective": perspective,
		"deck_seconds": deck_seconds, "waiting": waiting}
	menu.show_screen("duel_round")

func wait_for_network_round() -> void:
	round_info.waiting = true
	menu.show_screen("duel_round")

## Keep a dropped line distinct from waiting for the other player's choice.
func show_rejoin_time(seconds: int, returning: bool) -> void:
	var caption: Label = menu.labels.get("RRCaption")
	if caption == null: return
	if seconds < 0: caption.text = menu.tr("Waiting for the other player…")
	elif returning: caption.text = "%s %02d:%02d" % [menu.tr("Reconnecting…"), seconds / 60, seconds % 60]
	else: caption.text = menu.tr("Waiting for the other player: %d") % seconds

func show_deck_time(seconds: int) -> void:
	var label: Label = menu.labels.get("deck_change_clock")
	if label != null and seconds >= 0: label.text = "%02d:%02d" % [seconds / 60, seconds % 60]

## Online: the time left to change the deck, which OK opens.
func _round_deck_clock() -> void:
	var seconds: int = round_info.deck_seconds
	if seconds < 0: return
	var time := Label.new()
	time.position = Vector2(_rect("RRCaption").get_center().x - 160.0, _rect("RROK").end.y + 24.0)
	time.size.x = 320
	time.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	time.add_theme_font_size_override("font_size", 18)
	time.add_theme_color_override("font_shadow_color", Color.BLACK)
	time.add_theme_constant_override("outline_size", 4)
	menu.canvas.add_child(time)
	menu.labels["deck_change_clock"] = time
	show_deck_time(seconds)

## Final duel summary after the last round of a match of two or more rounds:
## the T_MB_DUEL_RESULT_1..3 message box.
func show_result(duel_match: ELDuelMatch, names: Array) -> void:
	round_info = {"match": duel_match, "names": names}
	menu.show_screen("duel_result")

func summary_text() -> String:
	var m: ELDuelMatch = round_info.match
	var names: Array = round_info.get("names", ["", ""])
	var lines: Array[String] = [profile().text("T_MB_DUEL_RESULT_1"), ""]
	for side in 2: lines.append(profile().text("T_MB_DUEL_RESULT_2") % [names[side], m.wins[side]])
	lines.append(profile().text("T_MB_DUEL_RESULT_3") % m.draws)
	return "\n".join(lines)

func build_result() -> void:
	if round_info.get("match") == null: return
	# Wider than the 200 px default so the two preset names fit on their lines.
	show_message(summary_text(), func(): menu.duel_round_closed.emit(true), false, 360.0)

## Hero picture boxes of the RoundResult art (measured from the panel art:
## EL1 above each score, EL2 at the outer ends).
func _round_boxes() -> Array[Rect2]:
	var offset := menu.shift("RoundResult")
	if el1():
		var a := _rect("RRNumber1")
		var b := _rect("RRNumber2")
		return [Rect2(a.position + Vector2(1, -66), Vector2(a.size.x, 54)), Rect2(b.position + Vector2(1, -66), Vector2(b.size.x, 54))]
	# Second game: two 100x50 cells.
	return [Rect2(Vector2(161, 282) + offset, Vector2(100, 50)), Rect2(Vector2(547, 282) + offset, Vector2(100, 50))]

## Second game: the hero tooltip over a round result cell (the map's
## hero tooltip): name, life and level, then the active specialisation. Life
## is the preset hero's starting health. The tooltip carries no portrait.
func round_hero_tooltip(title: String, preset: Dictionary, template: String) -> String:
	var source := profile()
	var lines := "%s\n%s: %d\n%s: %d" % [title, source.text("T_LIFE").strip_edges(), ELDuelPresets.health(source, preset, template), source.text("T_LEVEL").strip_edges(), int(preset.get("level", 1))]
	var code := String(preset.get("specialization", ""))
	var spec: Dictionary = source.table("HeroesSpecs").get(code, {})
	if code != ELSecondMapTooltips.NO_SPECIALIZATION and not spec.is_empty():
		lines += "\n" + source.text("T_TT_SPECIALIZATION_HDR").strip_edges() + " " + source.text(str(spec.get("Name", ""))).strip_edges()
		lines += "\n" + source.text(str(spec.get("Desc", ""))).strip_edges()
	return lines

func build_round() -> void:
	var m: ELDuelMatch = round_info.get("match")
	if m == null: return
	if m.presets.any(func(preset: Dictionary) -> bool: return preset.get("faction") == ELAllodsProfile.COLOR): find_books()
	var names: Array = round_info.get("names", ["", ""])
	var final := bool(round_info.get("final", false))
	var pattern := menu._caption("RRCaption")
	if not el1(): pattern = profile().text("T_RR_HDR_END_OF_DUEL" if final else "T_RR_HDR_END_OF_ROUND").strip_edges()
	var waiting := bool(round_info.get("waiting", false))
	var confirming := final and waiting
	if waiting: pattern = menu.tr("Waiting for the other player…")
	_text("RRCaption", pattern % [m.played, m.rounds] if pattern.count("%d") == 2 else pattern)
	var boxes := _round_boxes()
	for side in 2:
		var number := _text("RRNumber%d" % (side + 1), "" if confirming else str(m.wins[side]), ELFrontMenu.INK_HOVER)
		if number != null: number.add_theme_font_size_override("font_size", 26)
		var preset: Dictionary = m.presets[side]
		var name := String(m.templates[side]) if not String(m.templates[side]).is_empty() else ELDuelPresets.hero_template(profile(), preset)
		var row: Dictionary = profile().table("HeroTemplates").get(name, {})
		var picture := TextureRect.new()
		picture.position = boxes[side].position
		picture.size = boxes[side].size
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if not row.is_empty(): picture.texture = profile().portrait(int(row.Face))
		picture.tooltip_text = String(names[side]) if el1() else round_hero_tooltip(String(names[side]), preset, name)
		menu.canvas.add_child(picture)
		menu.labels["round_portrait%d" % side] = picture
	# Only the second game's panel carries a round verdict (RRRoundResult).
	var last := int(round_info.get("last", 0))
	if confirming and not el1():
		_text("RRRoundResult", "")
	elif not el1():
		var key: String = (["T_RR_DUEL_LOSE", "T_RR_DUEL_DRAW", "T_RR_DUEL_WIN"][m.result(int(round_info.perspective)) + 1]) if final else (["T_RR_ROUND_LOSE", "T_RR_ROUND_DRAW", "T_RR_ROUND_WIN"][last + 1])
		var verdict := profile().text(key).strip_edges()
		_text("RRRoundResult", verdict % m.played if verdict.count("%d") == 1 else verdict, ELFrontMenu.INK_HOVER)
	# RROK/RRCancel have no CtrlTt tooltip text in either game.
	var ready := _button("RROK", func(): menu.duel_round_closed.emit(true))
	if ready != null: ready.disabled = waiting
	if not final and not waiting: _round_deck_clock()
	if el1() or not final or confirming:
		_button("RRCancel", func(): menu.duel_round_closed.emit(false))
	if el1():
		# The first game has no replays (and no RRSave art).
		var none := _button("RRSave", func(): pass)
		if none != null:
			none.disabled = true
			none.tooltip_text = ELFrontMenu.NO_REPLAYS
	elif final and not confirming:
		# Save duel replay: the match's recorded rounds (ReplayScreen, save mode).
		var save := _button("RRSave", func(): menu.show_screen("replay_save"))
		if save != null:
			var recording: ELDuelRecording = menu.replay_ui.recording
			save.disabled = recording == null or not recording.complete()
			save.tooltip_text = menu.text("CtrlTTRRSave").strip_edges() if not save.disabled else "This duel was not recorded from its start (it was resumed from a saved game)."
			_caption_on(save, menu._caption("RRSave"), 14, ELFrontMenu.INK_DISABLED if save.disabled else ELFrontMenu.INK)

# --- Small controls --------------------------------------------------------------

## Text-only toggle drawn in Arial (no Times in its FontType) (DuSortName, EL2 editor tabs).
class FlatText extends BaseButton:
	var menu: ELFrontMenu
	var caption := ""
	var font_size := 17
	## A plate at the end of a framed field, parted from it by a line.
	var framed := false
	const FRAME_LINE := Color8(115, 90, 70)
	var active := false:
		set(value):
			active = value
			queue_redraw()

	func _ready() -> void:
		focus_mode = Control.FOCUS_NONE
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)

	func _draw() -> void:
		var hover := get_draw_mode() in [DRAW_HOVER, DRAW_HOVER_PRESSED]
		var color := ELFrontMenu.INK_HOVER if active or hover else ELFrontMenu.TITLE_INK
		if active: draw_rect(Rect2(Vector2.ZERO, size), Color(0.85, 0.7, 0.4, 0.14))
		if framed:
			draw_rect(Rect2(Vector2.ZERO, size), Color(0.85, 0.7, 0.4, 0.14 if hover else 0.05))
			draw_rect(Rect2(0, 0, 1, size.y), FRAME_LINE)
		var text_size := menu.arial.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		var at := Vector2((size.x - text_size.x) * 0.5, (size.y - text_size.y) * 0.5 + menu.arial.get_ascent(font_size))
		draw_string(menu.arial, at + Vector2(1, 1), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(0, 0, 0, 0.8))
		draw_string(menu.arial, at, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)

## Clickable hero frame; the list's target side shows its frame art.
class SideFrame extends BaseButton:
	var screen: ELDuelScreen
	var side := 0

	func _ready() -> void:
		focus_mode = Control.FOCUS_NONE

## Preset list: Random first, then race marker, resource level and name. Rows
## above the current level are grey; the rows chosen for the two
## sides carry their side number.
class PresetList extends Control:
	var screen: ELDuelScreen
	var offset := 0
	var columns: Array = [15, 50, 70]
	## Rows of the original list (26 px at 1024x768, 14 visible), with grid
	## lines and a race tile per deck; Random shows "-" in both columns.
	const ROW := 26.0
	## Grid and row inks sampled from both originals' lists at 1024x768:
	## available decks white, unavailable grey, the chosen side's pick gold
	## (Random too, while it is the pick); the grid is (90,85,74) in
	## Etherlords I and (99,89,82) in Etherlords II.
	const GRID := Color8(90, 85, 74)
	const GRID_SECOND := Color8(99, 89, 82)
	const INK := Color.WHITE
	const PICK_INK := Color8(214, 187, 136)
	var splits: Array = []

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		clip_contents = true

	func visible_rows() -> int:
		return int(size.y / ROW)

	func scroll(step: int) -> void:
		offset = clampi(offset + step, 0, maxi(0, screen.rows().size() - visible_rows()))
		queue_redraw()

	## Row rectangle (local) of a list index, or an empty rect when scrolled away.
	func row_rect(index: int) -> Rect2:
		var at := index - offset
		if at < 0 or at >= visible_rows(): return Rect2()
		return Rect2(Vector2(0, at * ROW), Vector2(size.x, ROW))

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_WHEEL_UP: scroll(-1)
			elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN: scroll(1)
			elif event.button_index == MOUSE_BUTTON_LEFT:
				screen.choose_row(offset + int(event.position.y / ROW))
			accept_event()

	func _draw() -> void:
		var shown := screen.rows()
		offset = clampi(offset, 0, maxi(0, shown.size() - visible_rows()))
		var s := screen.state()
		var font := screen.menu.arial
		var tiles := screen.menu.texture_named("DUELS_PANEL_6")
		var lines: Array = splits if splits.size() == 2 else [(float(columns[0]) + float(columns[1])) * 0.5, float(columns[2]) - 5.0]
		var rows_drawn := mini(visible_rows(), shown.size() - offset)
		var grid := GRID if screen.menu.edition == "el1" else GRID_SECOND
		for at in rows_drawn:
			var index := offset + at
			var preset: Dictionary = shown[index]
			var y := at * ROW
			var id := String(preset.get("id", ""))
			var grey := not preset.is_empty() and int(preset.resource_level) > int(s.level)
			# The chosen side's current pick is written in gold (no row fill).
			var ink := PICK_INK if String(s.picks[int(s.target)]) == id else ELDuelScreen.GREY if grey else INK
			var baseline := y + (ROW - font.get_height(15)) * 0.5 + font.get_ascent(15)
			if preset.is_empty():
				for x: float in [float(columns[0]), float(columns[1])]:
					draw_string(font, Vector2(x - font.get_string_size("-", HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x * 0.5, baseline), "-", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, ink)
				draw_string(font, Vector2(columns[2], baseline), screen.profile().text(ELDuelScreen.RANDOM_KEY), HORIZONTAL_ALIGNMENT_LEFT, size.x - columns[2] - 4, 15, ink)
			else:
				var tile: Rect2 = ELDuelScreen.RACE_TILES.get(String(preset.faction), Rect2())
				if screen._allods(String(preset.faction)):
					var place := Rect2(Vector2(float(columns[0]) - 15.0, y + (ROW - 23.0) * 0.5).round(), Vector2(30, 23))
					var piece := screen._emblem_piece(place)
					draw_texture_rect_region(piece.texture, place, piece.source)
				elif tiles != null and tile.size.x > 0:
					draw_texture_rect_region(tiles, Rect2(Vector2(float(columns[0]) - tile.size.x * 0.5, y + (ROW - tile.size.y) * 0.5).round(), tile.size), tile)
				else:
					var centre := Vector2(columns[0], y + ROW * 0.5)
					draw_colored_polygon(PackedVector2Array([centre + Vector2(0, -6), centre + Vector2(6, 0), centre + Vector2(0, 6), centre + Vector2(-6, 0)]), ELDuelScreen.RACE_COLOURS.get(String(preset.faction), Color.WHITE))
				var level := str(int(preset.resource_level))
				draw_string(font, Vector2(columns[1] - font.get_string_size(level, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x * 0.5, baseline), level, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, ink)
				var name := String(preset.name)
				if not bool(preset.get("builtin", true)): name = "• " + name
				draw_string(font, Vector2(columns[2], baseline), name, HORIZONTAL_ALIGNMENT_LEFT, size.x - columns[2] - 4, 15, ink)
			draw_line(Vector2(0, y + ROW - 0.5), Vector2(size.x, y + ROW - 0.5), grid)
		if rows_drawn > 0:
			for x: float in lines:
				draw_line(Vector2(x + 0.5, 0), Vector2(x + 0.5, rows_drawn * ROW), grid)

## Spellbook slots (EL1 15 with rune counts; EL2 16-spell active deck) or the
## EL2 reserve. Click selects a slot; double-click returns it (EL1) or moves it
## between deck and reserve (EL2); Shift-right-click removes a copy.
class BookView extends Control:
	var screen: ELDuelScreen
	var columns := 5
	var slots := 15
	var reserve := false
	## The deck and the reserve in one, to put runes on (ELDuelScreen.rune_cards).
	var runes := false
	var offset := 0
	var _click_at := Vector2.INF
	var _double_click := false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP

	func cell() -> Vector2:
		var w := size.x / columns
		return Vector2(w, minf(w, size.y / maxi(1, ceili(float(slots) / columns))))

	func entries() -> Array:
		var p := screen.editor_preset()
		if runes: return screen.rune_cards().map(func(card: String) -> Dictionary: return {"card": card, "count": 0})
		if not reserve and not screen.el1():
			# The second game's deck: its fixed slots, "" on a blank one (#356).
			var slots: Array = []
			for card: String in ELDuelScreen.deck_slots(p): slots.append({"card": card, "count": 0})
			return slots
		if not reserve:
			var result: Array = []
			for i in p.cards.size(): result.append({"card": p.cards[i], "count": int(p.runes[i]) if i < p.runes.size() else 0})
			return result
		# One cell per reserve copy, as in the original (no stacked counts).
		var codes: Array = p.reserve.keys()
		codes.sort()
		var cells: Array = []
		for code: String in codes:
			for copy in int(p.reserve[code]): cells.append({"card": code, "count": 1})
		return cells

	## The place of cell `index` among ELDuelScreen.rune_cards.
	func rune_index(index: int) -> int:
		return index + ELDuelScreen.deck_slots(screen.editor_preset()).size() if reserve else index

	func scroll(step: int) -> void:
		offset = clampi(offset + step, 0, last_offset())
		queue_redraw()

	func last_offset() -> int:
		var rows := ceili(float(entries().size()) / columns)
		return maxi(0, rows - int(size.y / cell().y))

	func can_scroll(direction: int) -> bool:
		return offset > 0 if direction < 0 else offset < last_offset()

	func slot_at(point: Vector2) -> int:
		if not Rect2(Vector2.ZERO, size).has_point(point): return -1
		var c := cell()
		var row := int(point.y / c.y)
		if (row + 1) * c.y > size.y + 1: return -1
		var index := (row + offset) * columns + int(point.x / c.x)
		return index if index < entries().size() else -1

	func slot_rect(index: int) -> Rect2:
		var c := cell()
		var row := index / columns - offset
		return Rect2(Vector2((index % columns) * c.x, row * c.y), c)

	func _get_tooltip(at: Vector2) -> String:
		var index := slot_at(at)
		if index < 0 or String(entries()[index].card).is_empty(): return ""
		var tip := screen.spell_tooltip(entries()[index].card, false, rune_index(index))
		if reserve and not screen.edit.view_only:
			tip += "\n" + ELRemakeText.t("Drag to All spells to remove this copy.", screen.profile())
		return tip

	## The slot under a local point for dragging: its index (the reserve: its
	## spell) and picture.
	func carried(at: Vector2) -> Dictionary:
		var index := slot_at(at)
		if screen.rune_mode() or index < 0 or String(entries()[index].card).is_empty(): return {}
		var entry: Dictionary = entries()[index]
		return {"value": entry.card if reserve else index, "icon": screen.profile().card_icon(entry.card)}

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseMotion:
			if _click_at.distance_to(event.position) > DRAG_SLOP: _click_at = Vector2.INF
		elif event is InputEventMouseButton:
			if event.button_index == MOUSE_BUTTON_LEFT:
				if event.pressed:
					_click_at = event.position
					_double_click = event.double_click
				else:
					var pressed_at := _click_at
					_click_at = Vector2.INF
					if pressed_at.distance_to(event.position) <= DRAG_SLOP and Rect2(Vector2.ZERO, size).has_point(event.position):
						_click(slot_at(pressed_at), _double_click)
			elif event.pressed and event.button_index == MOUSE_BUTTON_RIGHT and screen.rune_mode():
				screen.rune_back(slot_at(event.position))
			elif event.pressed and event.button_index == MOUSE_BUTTON_RIGHT and not event.shift_pressed:
				screen.cancel_carried()
			elif event.pressed and event.button_index == MOUSE_BUTTON_RIGHT and event.shift_pressed:
				var index := slot_at(event.position)
				if index >= 0:
					if reserve: screen.act("remove_reserve", entries()[index].card)
					else: screen.act("remove_slot", index)
			elif event.pressed and (reserve or runes) and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
				scroll(-1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
			accept_event()
		screen._drag_input(self, "reserve" if reserve else "book", carried, event, true)

	func _click(index: int, double_click: bool) -> void:
		if screen.rune_mode():
			screen.rune_card(index)
			return
		# Second game: the original's click to pick up and click to place.
		if screen.click_cell("reserve" if reserve else "book", index, double_click):
			queue_redraw()
			return
		# A spell picked in the list goes where the book is clicked: on a
		# slot (replacing it) or on an empty place (added).
		var pending := screen.selected_action()
		if not double_click and not pending.is_empty() and pending[0] == "add_spell":
			var placed := screen.act("spell_to_reserve", pending[1]) if reserve else screen.act("place_spell", [pending[1], index])
			if placed:
				screen.edit.item = -1
				screen.edit.slot = -1
				screen.clear_choice()
				screen.update_editor()
				queue_redraw()
				return
		if index < 0: return
		var entry: Dictionary = entries()[index]
		if double_click:
			if reserve: screen.act("reserve_to_deck", entry.card)
			elif screen.el1(): screen.act("remove_slot", index)
			else: screen.act("deck_to_reserve", index)
			screen.edit.slot = -1
		elif not reserve:
			screen.edit.slot = index
			if screen.rune_place(index) != null: screen.edit.rune_slot = index
			screen._update_runes()
			queue_redraw()

	func _draw() -> void:
		var list := entries()
		var c := cell()
		var font := screen.menu.arial
		var p := screen.editor_preset()
		var picking := screen.rune_mode()
		var waiting := screen.picked_rune()
		var chosen := screen.rune_slot() if picking else -1
		for index in list.size():
			var rect := slot_rect(index)
			if rect.position.y < -1 or rect.end.y > size.y + 1: continue
			# The carried card is on the pointer, its cell left empty.
			if screen.is_held("reserve" if reserve else "book", index) or String(list[index].card).is_empty(): continue
			var icon_rect := Rect2(rect.position + Vector2(2, 2), Vector2(minf(c.x, c.y) - 4, minf(c.x, c.y) - 4))
			var icon := screen.card_picture(list[index].card)
			var rune: Variant = screen.rune_place(rune_index(index))
			var dark: bool = picking and not screen.edit.view_only and (rune == null or not waiting.is_empty() and not screen.rune_refusal(index, waiting).is_empty())
			if icon != null: draw_texture_rect(icon, icon_rect, false, Color(0.35, 0.35, 0.35) if dark else Color.WHITE)
			if rune != null: ELAllodsRuneBar.draw_runes(self, screen.profile(), rune, icon_rect, 0.0, Color(0.6, 0.6, 0.6) if dark else Color.WHITE)
			if picking:
				if index == chosen: draw_rect(icon_rect, ELFrontMenu.INK_HOVER, false, 2)
			elif not reserve and int(screen.edit.get("slot", -1)) == index: draw_rect(icon_rect, ELFrontMenu.INK_HOVER, false, 2)
			var count: int = list[index].count
			var label := "" if (reserve or not screen.el1()) else (str(count) if not (screen.el1() and screen._cantrip(list[index].card)) else "∞")
			if not label.is_empty():
				draw_string_outline(font, icon_rect.position + Vector2(3, icon_rect.size.y - 4), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 3, Color.BLACK)
				draw_string(font, icon_rect.position + Vector2(3, icon_rect.size.y - 4), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, ELDuelScreen.rune_label_ink(label))
		if not reserve and not runes:
			var count_text := "%d / %d" % [p.cards.size(), slots]
			draw_string(font, Vector2(size.x - font.get_string_size(count_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x, -4), count_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ELFrontMenu.BODY_INK)

## The hero's artifacts in five cells (EL1 EHArtifactsView between its scroll
## arrows, EL2 EPArtifactsBounds). Click selects (EL2: drops a picked list
## artifact); double-click or right-click returns the artifact.
class ArtifactStrip extends Control:
	var screen: ELDuelScreen
	const CELLS := 5
	var offset := 0
	var _look: ELListLook
	var _look_profile: ELProfile

	## The charge count at the icon's lower right in the battle rail's glyph
	## digits (ELListLook.number), scaled with the icon.
	func _draw_charges(icon: Rect2, value: int) -> void:
		var source := screen.profile()
		if _look == null or _look_profile != source:
			_look = ELListLook.load(source)
			_look_profile = source
		ELDuelScreen.draw_charge_digits(self, _look, icon, value, screen.el1())

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		clip_contents = true

	func cell() -> Vector2:
		return Vector2(size.x / CELLS, size.y)

	func scroll(step: int) -> void:
		offset = clampi(offset + step, 0, maxi(0, screen.editor_preset().artifacts.size() - CELLS))
		queue_redraw()

	## Preset index under a local point, or -1 (an empty cell).
	func index_at(point: Vector2) -> int:
		var index := offset + int(point.x / cell().x)
		return index if Rect2(Vector2.ZERO, size).has_point(point) and index < screen.editor_preset().artifacts.size() else -1

	func cell_rect(index: int) -> Rect2:
		return Rect2(Vector2((index - offset) * cell().x, 0), cell())

	func _get_tooltip(at: Vector2) -> String:
		var index := index_at(at)
		return screen.artifact_tooltip(screen.editor_preset().artifacts[index]) if index >= 0 else ""

	func carried(at: Vector2) -> Dictionary:
		var index := index_at(at)
		if index < 0: return {}
		return {"value": index, "icon": screen.card_picture(screen.editor_preset().artifacts[index])}

	func _gui_input(event: InputEvent) -> void:
		if not (event is InputEventMouseButton and event.pressed): return
		accept_event()
		if event.button_index == MOUSE_BUTTON_WHEEL_UP: scroll(-1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN: scroll(1)
		var index := index_at(event.position)
		if (event.button_index == MOUSE_BUTTON_RIGHT and event.shift_pressed) or (event.button_index == MOUSE_BUTTON_LEFT and event.double_click):
			if index >= 0 and not screen.edit.view_only:
				screen.edit.owned = index
				screen.return_artifact()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			screen.strip_clicked(index)
		queue_redraw()

	func _draw() -> void:
		var list: Array = screen.editor_preset().get("artifacts", [])
		offset = clampi(offset, 0, maxi(0, list.size() - CELLS))
		tooltip_text = " " if not list.is_empty() else ""
		var c := cell()
		var side := minf(c.x, c.y) - 6
		for index in range(offset, mini(list.size(), offset + CELLS)):
			var rect := cell_rect(index)
			var icon := Rect2(rect.get_center() - Vector2(side, side) * 0.5, Vector2(side, side))
			var picture := screen.card_picture(list[index])
			if picture != null: draw_texture_rect(picture, icon, false)
			_draw_charges(icon, screen.artifact_charges(list[index]))
			if int(screen.edit.get("owned", -1)) == index: draw_rect(icon, ELFrontMenu.INK_HOVER, false, 2)
		if list.size() > CELLS:
			var count := "%d" % list.size()
			draw_string(screen.menu.arial, Vector2(size.x - 14, size.y - 3), count, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ELFrontMenu.BODY_INK)

## The runes of the chosen card in the place of an Allods hero's artifacts, one
## cell for each kind (no card takes more than five). A click takes a rune off, or
## puts the picked one on; the first game's arrows go from one card with runes
## to the next.
class RuneStrip extends Control:
	var screen: ELDuelScreen
	const CELLS := 5
	var _click_at := Vector2.INF

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		clip_contents = true
		tooltip_text = " "

	func scroll(step: int) -> void:
		screen.step_rune_card(step)

	func kinds() -> Array:
		var there := ELAllodsRunes.kinds(screen.rune_code(screen.rune_slot()))
		return ELAllodsRunes.KINDS.keys().filter(func(rune: String) -> bool: return rune in there)

	func rune_at(point: Vector2) -> String:
		var index := int(point.x / (size.x / CELLS))
		return kinds()[index] if Rect2(Vector2.ZERO, size).has_point(point) and index < kinds().size() else ""

	func carried(at: Vector2) -> Dictionary:
		var rune := rune_at(at)
		return {"value": rune, "icon": screen.card_picture(rune)} if screen.rune_mode() and not rune.is_empty() else {}

	func _get_tooltip(at: Vector2) -> String:
		var slot := screen.rune_slot()
		if slot < 0: return ""
		var rune := rune_at(at)
		var book := screen.profile() as ELAllodsProfile
		var text := "" if rune.is_empty() else book.rune_caption(rune) + "\n" + ELAllodsRunes.about(rune, book.russian) + ("" if screen.edit.view_only else "\n" + screen._say("Click to take one off.")) + "\n"
		return text + screen.spell_tooltip(screen.rune_cards()[slot], false, slot) if not rune.is_empty() else screen._say("This rune slot is empty.") + "\n" + screen._say("Click a rune in the list, then this card. In battle you choose between the plain card and the one with all its runes.")

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseMotion:
			if _click_at.distance_to(event.position) > DRAG_SLOP: _click_at = Vector2.INF
			return
		if not event is InputEventMouseButton: return
		accept_event()
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed: _click_at = event.position
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if _click_at.distance_to(event.position) <= DRAG_SLOP: screen.rune_socket(rune_at(_click_at))
			_click_at = Vector2.INF
		elif event.pressed and event.button_index == MOUSE_BUTTON_RIGHT: screen.rune_back(screen.rune_slot())
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]: scroll(-1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1)

	func _draw() -> void:
		var there := ELAllodsRunes.kinds(screen.rune_code(screen.rune_slot()))
		var shown := kinds()
		var cell := Vector2(size.x / CELLS, size.y)
		var side := minf(cell.x, cell.y) - 6
		var font := screen.menu.arial
		for index in CELLS:
			var middle := Vector2((index + 0.5) * cell.x, cell.y * 0.5)
			var filled: bool = index < shown.size()
			var part := side * (0.86 if filled else 0.7)
			var stone := (screen.profile() as ELAllodsProfile).rune_stone(shown[index] if filled else "")
			var area := Rect2(middle - Vector2(part, part) * 0.5, Vector2(part, part))
			if stone != null: draw_texture_rect(stone, area, false, Color.WHITE if filled else Color(1, 1, 1, 0.35))
			if not filled or there.count(shown[index]) < 2: continue
			var label := "×%d" % there.count(shown[index])
			var at := Vector2(middle.x + side * 0.5 - font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x, cell.y - 5)
			draw_string_outline(font, at, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 5, Color.BLACK)
			draw_string(font, at, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, ELFrontMenu.INK_HOVER)

## The chosen card in words, plain and with its runes, below the first game's
## list of runes. With a rune picked it tells what the card would become.
class RuneNote extends Control:
	var screen: ELDuelScreen
	const PAPER := Color("161b18")

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip_contents = true

	func _lines() -> Array:
		var slot := screen.rune_slot()
		var book := screen.profile() as ELAllodsProfile
		if slot < 0: return [[screen._say("No card of this deck takes a rune."), ELFrontMenu.BODY_INK]]
		var card := screen.rune_cards()[slot]
		var code := screen.rune_code(slot)
		var result := [[screen.spell_name(card), ELFrontMenu.INK_HOVER, 3]]
		var part := func(version: String, title: String) -> void:
			if not book.prepare(version) and version != card: return
			result.append([title + "  ·  " + screen._say("Ether: %d") % int(book.table("CombatSpells")[version].Cost), ELFrontMenu.TITLE_INK, 1])
			result.append([book.card_description(version), ELFrontMenu.BODY_INK])
		part.call(card, screen._say("Without runes"))
		var rune := screen.picked_rune()
		var why := screen.rune_refusal(slot, rune) if not rune.is_empty() else ""
		if rune.is_empty() or not why.is_empty():
			if code != card: part.call(code, book.rune_caption(code))
			if not why.is_empty(): result.append([book.rune_caption(rune) + ": " + why, ELDuelScreen.RUNE_WARNING])
		else: part.call(ELAllodsRunes.with(code, rune), book.rune_caption(ELAllodsRunes.with(code, rune)))
		return result

	func _draw() -> void:
		draw_rect(Rect2(Vector2(1, 0), size - Vector2(2, 0)), PAPER)
		var font := screen.menu.arial
		var lines := _lines()
		var px := 14
		var wide := size.x - 14
		var gap := 5.0
		var tall := func(line: Array, ink: int) -> float: return font.get_multiline_string_size(line[0], HORIZONTAL_ALIGNMENT_LEFT, wide, ink + (line[2] if line.size() > 2 else 0)).y
		while px > 10:
			var total := 8.0
			for line: Array in lines: total += tall.call(line, px) + gap
			if total <= size.y: break
			px -= 1
		var y := 5.0
		for line: Array in lines:
			var ink_size: int = px + (line[2] if line.size() > 2 else 0)
			draw_multiline_string(font, Vector2(7, y + font.get_ascent(ink_size)), line[0], HORIZONTAL_ALIGNMENT_CENTER if line.size() > 2 else HORIZONTAL_ALIGNMENT_LEFT, wide, ink_size, -1, line[1])
			y += tall.call(line, px) + gap

## Charge digits over the second game's list of artifacts for sale.
class ChargeOverlay extends Control:
	var screen: ELDuelScreen
	var list: ItemList

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		list.get_v_scroll_bar().value_changed.connect(func(_value: float): queue_redraw())
		# Redrawn with the list (layout, scrolling, items filled in).
		list.draw.connect(queue_redraw)

	func _draw() -> void:
		var choices := screen.artifact_choices()
		var scroll := list.get_v_scroll_bar().value
		for index in mini(list.item_count, choices.size()):
			var rect := list.get_item_rect(index, false)
			rect.position.y -= scroll
			if rect.end.y <= 0 or rect.position.y >= list.size.y: continue
			var side := float(list.fixed_icon_size.x)
			var icon := Rect2(rect.position + (rect.size - Vector2(side, side)) * 0.5, Vector2(side, side))
			ELDuelScreen.draw_charge_digits(self, screen.charge_look(), icon, screen.artifact_charges(choices[index]), false)

## Texture pieces drawn above the panel art (the editor's race picture).
class PieceView extends Control:
	var pieces: Array = []

	func _draw() -> void:
		for piece: Dictionary in pieces: draw_texture_rect_region(piece.texture, piece.rect, piece.source)

## Input blocker under the message box, drawing the edition's original frame
## (a plain frame only when the art is missing).
class MessageShade extends Control:
	var box := Rect2()
	var first := false
	var frame: Texture2D
	var shadow: Texture2D

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _draw() -> void:
		if frame == null:
			draw_rect(box, Color("1b1712f2"))
			draw_rect(box, Color("8a6d45"), false, 2)
		elif first: ELFirstMessageBox.draw_frame(self, frame, shadow, box)
		else: ELSecondDialogueBox.draw_world_frame(self, frame, box)

## First-game editor right panel over the original art: the Spells, Skills and
## Artifacts tabs fill the Type7 grid's 53 px cells, four to a row and seven
## rows shown (CSpellsView, CSkillsView, CArtefactsView); the Specialisations
## (and the remake's rune list) fill the Type8 art's 26 px rows (CSpecsView).
## Names and prices are the tooltips of the grid cells. Click picks, double
## click buys, the wheel and the arrows scroll a row at a time.
class ChoiceView extends Control:
	var screen: ELDuelScreen
	var grid := true
	## First row shown.
	var offset := 0
	var _hover := -1

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		clip_contents = true
		tooltip_text = " "
		mouse_exited.connect(func():
			_hover = -1
			queue_redraw())

	func columns() -> int:
		return ELDuelScreen.EL1_GRID_SIZE.x if grid else 1

	func row_height() -> float:
		return ELDuelScreen.EL1_GRID_CELL if grid else ELDuelScreen.EL1_ROW

	func visible_rows() -> int:
		return int(size.y / row_height() + 0.01)

	func total_rows() -> int:
		return ceili(float(screen.right_items.size()) / columns())

	func scroll(step: int) -> void:
		offset = clampi(offset + step, 0, maxi(0, total_rows() - visible_rows()))
		queue_redraw()

	func item_rect(index: int) -> Rect2:
		var row := index / columns() - offset
		if grid: return Rect2(Vector2((index % columns()) * row_height(), row * row_height()), Vector2(row_height(), row_height()))
		return Rect2(Vector2(0, row * row_height()), Vector2(size.x, row_height()))

	func index_at(point: Vector2) -> int:
		if not Rect2(Vector2.ZERO, size).has_point(point): return -1
		var row := int(point.y / row_height())
		if row >= visible_rows(): return -1
		var column := int(point.x / row_height()) if grid else 0
		if column >= columns(): return -1
		var index := (row + offset) * columns() + column
		return index if index < screen.right_items.size() else -1

	func carried(at: Vector2) -> Dictionary:
		var index := index_at(at)
		if index < 0: return {}
		var entry: Dictionary = screen.right_items[index]
		return {"value": index, "icon": entry.get("icon"), "text": String(entry.label)}

	func _get_tooltip(at: Vector2) -> String:
		var index := index_at(at)
		if index < 0: return ""
		var entry: Dictionary = screen.right_items[index]
		return String(entry.get("tooltip", entry.label))

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseMotion:
			var hover := index_at(event.position)
			if hover != _hover:
				_hover = hover
				queue_redraw()
			return
		if not (event is InputEventMouseButton and event.pressed): return
		if event.button_index == MOUSE_BUTTON_WHEEL_UP: scroll(-1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN: scroll(1)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			var index := index_at(event.position)
			if index >= 0:
				if event.double_click: screen.choice_activated(index)
				else: screen.choice_selected(index)
		elif event.button_index == MOUSE_BUTTON_RIGHT and screen.rune_mode(): screen.rune_back()
		else: return
		accept_event()

	func _draw() -> void:
		offset = clampi(offset, 0, maxi(0, total_rows() - visible_rows()))
		var items: Array = screen.right_items
		var chosen := int(screen.edit.get("item", -1))
		var font := screen.menu.arial
		var first := offset * columns()
		for index in range(first, mini(items.size(), first + visible_rows() * columns())):
			var entry: Dictionary = items[index]
			var rect := item_rect(index)
			# Inside the art's cell lines (one pixel at each edge).
			var inner := rect.grow_individual(-1, -1, -1, -1)
			if index == _hover and index != chosen: draw_rect(inner, Color(1, 1, 1, 0.06))
			if grid:
				var icon: Texture2D = entry.get("icon")
				var picture := inner.grow(-2)
				if icon != null: draw_texture_rect(icon, picture, false, Color(0.4, 0.4, 0.4) if entry.get("dim", false) else Color.WHITE)
				# An artifact for sale shows its charges, as in the original (#122).
				if entry.get("action") == "add_artifact": ELDuelScreen.draw_charge_digits(self, screen.charge_look(), picture, screen.artifact_charges(String(entry.value)), screen.el1())
				var badge := ""
				if int(entry.get("count", 0)) > 0: badge = "×%d" % int(entry.count)
				elif int(entry.get("rank", -1)) >= 0: badge = ELDuelScreen._roman(int(entry.rank) + 1)
				if not badge.is_empty() and entry.action == "put_rune":
					var corner := picture.end - Vector2(font.get_string_size(badge, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 2, 4)
					draw_string_outline(font, corner, badge, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 5, Color.BLACK)
					draw_string(font, corner, badge, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, ELFrontMenu.INK_HOVER)
				elif not badge.is_empty():
					var at := picture.position + Vector2(3, picture.size.y - 4)
					draw_string_outline(font, at, badge, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 3, Color.BLACK)
					draw_string(font, at, badge, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("9de2d8"))
				if index == chosen: draw_rect(picture, ELFrontMenu.INK_HOVER, false, 2)
			else:
				if index == chosen: draw_rect(inner, Color(0.85, 0.7, 0.4, 0.22))
				var ink := ELFrontMenu.INK_HOVER if entry.get("owned", false) or index == chosen else ELFrontMenu.BODY_INK
				var baseline := rect.position.y + (rect.size.y - font.get_height(15)) * 0.5 + font.get_ascent(15)
				# A rune row's count keeps to the right edge; the name is cut before it.
				var count := String(entry.get("count_text", ""))
				var count_width := font.get_string_size(count, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x if not count.is_empty() else 0.0
				if not count.is_empty(): draw_string(font, Vector2(rect.end.x - 6 - count_width, baseline), count, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, ink)
				draw_string(font, Vector2(rect.position.x + 6, baseline), String(entry.label), HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 18 - count_width, 15, ink)

## The carried item's picture (or its name) under the pointer while it is
## dragged between the editor's panels.
## Sets its scroll arrows' disabled state from their checks each frame.
class ArrowWatch extends Node:
	var pairs: Array = []
	func _process(_delta: float) -> void:
		for pair: Array in pairs:
			var button: BaseButton = pair[0]
			if button == null or not is_instance_valid(button): continue
			var blocked := not bool((pair[1] as Callable).call())
			if button.disabled != blocked:
				button.disabled = blocked
				button.queue_redraw()

class DragGhost extends Control:
	var screen: ELDuelScreen
	const SIDE := 44.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var item: Dictionary = screen.carry
		if item.is_empty() or not bool(item.get("moving", false)): return
		var at: Vector2 = item.at
		var icon: Variant = item.get("icon")
		if icon is Texture2D:
			var rect := Rect2(at - Vector2(SIDE, SIDE) * 0.5, Vector2(SIDE, SIDE))
			draw_texture_rect(icon, rect, false, Color(1, 1, 1, 0.85))
			draw_rect(rect, Color("e8e0cc"), false, 1.5)
			return
		var font := screen.menu.arial
		var text := String(item.get("text", ""))
		var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 12
		var box := Rect2(at - Vector2(width * 0.5, 12), Vector2(width, 24))
		draw_rect(box, Color(0, 0, 0, 0.7))
		draw_rect(box, Color("e8e0cc"), false, 1.0)
		draw_string(font, box.position + Vector2(6, 12 - font.get_height(15) * 0.5 + font.get_ascent(15)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, ELFrontMenu.INK_HOVER)
