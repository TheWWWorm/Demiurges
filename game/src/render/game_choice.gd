class_name ELGameChoice
extends HBoxContainer
## The two games side by side (a remake addition), on the main menu and the
## game files screen. Choosing an installed game emits `selected`; choosing a
## missing one emits `missing` so the host can offer to add it.
signal selected(edition: String)
signal missing(edition: String)
signal expedition_requested
signal arena_requested
signal autochess_requested
## Battle puzzles of the chosen game (ELPuzzles).
signal puzzles_requested

const INK := Color("d6bb88")
## The chosen game's caption.
const CHOSEN_INK := Color("ffc95c")
var current := ""
## Editions that can be played now: {edition: true}.
var available: Dictionary = {}
var buttons: Dictionary = {}
var font_size := 18
## Opens the wiki (ELWikiScreen).
var wiki_button: Button
var expedition_available := false
var _expedition_button: Button
var _arena_button: Button
var _autochess_button: Button
## Offered on the main menu, for a game that has puzzles.
var puzzles_available := false
var _puzzles_button: Button
## A caption in the current game's language: Russian game texts open the wiki
## in Russian until the player picks a language there.
var wiki_hint := ""


func _ready() -> void:
	add_theme_constant_override("separation", 12)
	alignment = BoxContainer.ALIGNMENT_CENTER
	for edition: String in ELContentLibrary.EDITIONS:
		var button := Button.new()
		button.name = edition
		button.toggle_mode = true
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(190, 52)
		button.add_theme_font_size_override("font_size", font_size)
		plain(button)
		button.pressed.connect(_chosen.bind(edition))
		add_child(button)
		buttons[edition] = button
	# The remake's wiki (also F6 anywhere).
	wiki_button = Button.new()
	wiki_button.name = "Wiki"
	wiki_button.focus_mode = Control.FOCUS_NONE
	wiki_button.custom_minimum_size = Vector2(104, 52)
	wiki_button.add_theme_font_size_override("font_size", font_size)
	_plain(wiki_button)
	wiki_button.pressed.connect(func():
		var wiki := ELWikiScreen.reopen(self, "", wiki_hint)
		if not wiki.closed.is_connected(_refresh): wiki.closed.connect(_refresh))
	add_child(wiki_button)
	if puzzles_available:
		_puzzles_button = Button.new()
		_puzzles_button.name = "Puzzles"
		_puzzles_button.custom_minimum_size = Vector2(140, 52)
		_puzzles_button.add_theme_font_size_override("font_size", font_size)
		_plain(_puzzles_button)
		_puzzles_button.pressed.connect(func(): puzzles_requested.emit())
		add_child(_puzzles_button)
	if expedition_available:
		_expedition_button = Button.new()
		_expedition_button.name = "Expedition"
		_expedition_button.custom_minimum_size = Vector2(152, 52)
		_expedition_button.add_theme_font_size_override("font_size", font_size)
		_plain(_expedition_button)
		_expedition_button.pressed.connect(func(): expedition_requested.emit())
		add_child(_expedition_button)
		_arena_button = Button.new()
		_arena_button.name = "DraftArena"
		_arena_button.custom_minimum_size = Vector2(136, 52)
		_arena_button.add_theme_font_size_override("font_size", font_size)
		_plain(_arena_button)
		_arena_button.pressed.connect(func(): arena_requested.emit())
		add_child(_arena_button)
		_autochess_button = Button.new()
		_autochess_button.name = "Autochess"
		_autochess_button.custom_minimum_size = Vector2(152, 52)
		_autochess_button.add_theme_font_size_override("font_size", font_size)
		_plain(_autochess_button)
		_autochess_button.pressed.connect(func(): autochess_requested.emit())
		add_child(_autochess_button)
	_refresh()


## The look shared by the wiki, Puzzles, Expedition and Autochess buttons (the same
## plate as an edition that is not chosen).
func _plain(button: Button) -> void:
	plain(button)

## The main menu buttons' own art, smaller (ELFrontMenu.small_plates): looks
## "normal", "hover", "pressed", "hover_pressed" and "disabled" as StyleBoxes
## and the captions' "font". Empty: the plain dark plates below.
static var _looks: Dictionary = {}
## Every button given the look, so a game change redresses them all.
static var _dressed: Array[WeakRef] = []

## Dresses every button with the shared look in `looks` (from now on too).
static func use_looks(looks: Dictionary) -> void:
	if looks == _looks: return
	_looks = looks
	var kept: Array[WeakRef] = []
	for ref: WeakRef in _dressed:
		var button: Button = ref.get_ref()
		if button == null or button.is_queued_for_deletion(): continue
		kept.append(ref)
		_dress(button)
	_dressed = kept

## That look for any button (the AI dropdowns under the campaign dialogs use
## it too, ELFrontMenu.add_ai_choices).
static func plain(button: Button) -> void:
	button.focus_mode = Control.FOCUS_NONE
	_dressed.append(weakref(button))
	_dress(button)

static func _dress(button: Button, looks := _looks) -> void:
	var art := not looks.is_empty()
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	# A chosen game (a toggle held down) shows the pushed plate with a gold
	# caption; captions brighten on hover.
	for state: String in ["font_color", "font_focus_color"]:
		button.add_theme_color_override(state, Color(INK, 0.92 if art else 0.85))
	button.add_theme_color_override("font_hover_color", INK.lightened(0.25))
	var chosen := CHOSEN_INK if button.toggle_mode else Color(INK, 0.85)
	button.add_theme_color_override("font_pressed_color", chosen)
	button.add_theme_color_override("font_hover_pressed_color", CHOSEN_INK.lightened(0.15) if button.toggle_mode else INK.lightened(0.25))
	button.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	button.add_theme_constant_override("outline_size", 3 if art else 0)
	if art:
		for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			button.add_theme_stylebox_override(state, looks[state])
		button.add_theme_font_override("font", looks.font)
	else:
		button.add_theme_stylebox_override("normal", _plate(0.72, Color(INK, 0.3)))
		button.add_theme_stylebox_override("hover", _plate(0.8, Color(INK, 0.6)))
		button.add_theme_stylebox_override("pressed", _plate(0.88, INK))
		button.add_theme_stylebox_override("hover_pressed", _plate(0.88, INK))
		button.remove_theme_stylebox_override("disabled")
		button.remove_theme_font_override("font")
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	# A dropdown's arrow keeps the plate's own inner margin from the border.
	if button is OptionButton:
		button.add_theme_constant_override("arrow_margin", 22 if art else 14)
		button.add_theme_color_override("font_disabled_color", INK.darkened(0.30))
		_center_dropdown(button)

## Godot reserves the arrow's width and separation on the trailing side.
## Match that space on the leading side so the caption centres on the plate.
static func _center_dropdown(button: OptionButton) -> void:
	var arrow := button.get_theme_icon("arrow")
	if arrow == null: return
	var leading := SIDE_RIGHT if button.is_layout_rtl() else SIDE_LEFT
	var trailing := SIDE_LEFT if button.is_layout_rtl() else SIDE_RIGHT
	var arrow_space := arrow.get_width() + maxi(0, button.get_theme_constant("h_separation"))
	var inset := button.get_theme_constant("arrow_margin")
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var style: StyleBox = button.get_theme_stylebox(state).duplicate()
		var padding := maxf(inset, maxf(style.get_margin(leading), style.get_margin(trailing)))
		style.set_content_margin(leading, padding + arrow_space)
		style.set_content_margin(trailing, padding)
		button.add_theme_stylebox_override(state, style)

static func _plate(alpha: float, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.05, 0.04, alpha)
	style.border_color = border
	style.set_border_width_all(2)
	style.set_corner_radius_all(4)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	return style


## Shows `edition` as chosen and which games can be played.
func show_state(edition: String, playable: Dictionary) -> void:
	current = edition
	available = playable
	_refresh()


func _refresh() -> void:
	for edition: String in buttons:
		var button: Button = buttons[edition]
		var title := ELContentLibrary.title(edition)
		button.text = title if available.has(edition) else title + "\nnot installed — add…"
		button.tooltip_text = ("Play " + title) if available.has(edition) else ("Add your copy of " + title)
		button.set_pressed_no_signal(edition == current)
	if wiki_button != null:
		var russian := ELWikiScreen.remembered_language(wiki_hint) == "ru"
		wiki_button.text = "Вики" if russian else "Wiki"
		wiki_button.tooltip_text = "Справка по игре на движке Demiurges (F6)" if russian else "How to play on the Demiurges engine (F6)"
		if _puzzles_button != null:
			_puzzles_button.visible = ELPuzzles.available(current)
			_puzzles_button.text = "Головоломки" if russian else "Puzzles"
			_puzzles_button.tooltip_text = "Бои, которые можно выиграть за несколько ходов. Найдите как" if russian else "Battles that can be won within a few turns. Find the way"
		if _expedition_button != null:
			_expedition_button.text = "Экспедиция" if russian else "Expedition"
		if _arena_button != null:
			_arena_button.text = "Арена" if russian else "Draft Arena"
			_arena_button.tooltip_text = "16 выборов из трёх карт. 12 побед или 3 поражения против сильнейшего ИИ" if russian else "Draft 16 cards from three choices. Reach 12 wins before 3 losses against the strongest AI"
		if _autochess_button != null:
			_autochess_button.text = "Автошахматы" if russian else "Autochess"
			_autochess_button.tooltip_text = "Девять героев, общий запас существ, бои в реальном времени" if russian else "Nine heroes, one pool of creatures, real-time battles"


func _chosen(edition: String) -> void:
	if not available.has(edition):
		_refresh()
		missing.emit(edition)
		return
	if edition == current:
		_refresh()
		return
	current = edition
	_refresh()
	selected.emit(edition)
