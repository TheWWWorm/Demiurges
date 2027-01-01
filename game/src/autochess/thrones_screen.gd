class_name ELThronesScreen
extends Control
## Four Thrones to play: the island under a map camera, and round it the shop,
## the reserve, the heroes, the castle's spells and a small map, in the look of
## Autochess. A click on a building opens what it is and can do. The player's own castle is always the nearest one; other
## people or computers hold the rest.

signal left
signal options_requested

const H := preload("res://src/autochess/hud.gd")
const P := preload("res://src/autochess/thrones_parts.gd")
const R := preload("res://src/autochess/thrones_rules.gd")
const DESIGN := Vector2(1440, 900)
const SPEEDS := [1.0, 2.0, 3.0]
const NEAR := 24.0
const FAR := 128.0
const OFFER_KEYS := [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8]
const ROAD_KEYS := [KEY_Z, KEY_X, KEY_C]
const CASTLE_KEY := KEY_V
const ROAD_NAMES := ["Left road", "Middle road", "Right road"]
const SAVE_EVERY := 30.0

var profile: ELProfile
var settings: Dictionary = {}
var game: ELThronesGame
## The other people's machines, null for a player alone.
var link: ELThronesOnline
var war: ELThronesWar
var me := 0
var stage: Node3D
var view: ELThronesView
var camera: Camera3D
var overlay: Control
var hud: Control
var portraits: ELAutochessPortraits
var ui_scale := 1.0
var cursor_name := "default"
var paused := false
var speed := 1.0
## Ready to play: everything is loaded.
var playing := false

## Places of the picture (ELThronesLand.turned), not of the field.
var _target := Vector2.ZERO
var _zoom := 60.0
var _target_to := Vector2.ZERO
var _zoom_to := 60.0
var _dragging := 0
var _drag_from := Vector2.ZERO
var _drag_moved := false
## The hero the camera goes with (-1: none).
var _follow := -1

var _offers: Array = []
var _shop: HBoxContainer
var _refresh_button: H.RoundButton
var _purse: P.Purse
var _income: Label
var _clock: H.Frame
var _wave: Label
var _wave_left: Label
var _time: Label
var _standings: VBoxContainer
var _rows: Array = []
var _heroes: VBoxContainer
var _plates: Array = []
## The chosen building.
var _panel: ELThronesPanel
var _spells: HBoxContainer
var _storm: P.Spell
var _mend: P.Spell
var _map: P.SmallMap
var _menu_button: Button
var _speed_button: Button
var _gift_bar: H.Frame
var _gift_row: HBoxContainer
var _gift_text: Label
var _card: H.Frame
var _card_box: VBoxContainer
var _card_key := ""
var _message: Label
var _message_left := 0.0
var _banner: VBoxContainer
var _banner_title: Label
var _banner_detail: Label
var _banner_left := 0.0
var _modal: Control
var _modal_panel: H.Frame
var _modal_box: VBoxContainer

## The barracks that gets what the player buys.
var _barracks := R.MIDDLE
var _hover_line := -1
## Whom the player has picked up, by a click or a drag: {from, n, line} from a
## barracks or the reserve (ELThronesWar.move), or {slot, line} from the shop.
var _held := {}
var _carrying := false
var _cargo := {}
var _bench: HBoxContainer
var _waiting: Array[ELThronesParts.WarReserve] = []
var _sell: Button
## What the next click is for: "" | storm | mend | gift.
var _mode := ""
var _mode_value := -1
var _gifts_key := ""
## The creature or building whose card is open.
var _watched := -1
var _refresh_left := 0.0
var _dirty := true
var _save_left := SAVE_EVERY
var _known := {}
var _ended := false
var _out := false
var _loading: ColorRect
var _loading_text: Label
var _loading_bar: ProgressBar
var _tasks: Array = []
var _task_total := 1
var _warm: Node3D
var _wait := 0

func _t(text: String) -> String:
	return ELAutochessText.t(profile, text)

## ------------------------------------------------------------------ building

func build(data: ELProfile, values: Dictionary) -> void:
	profile = data
	settings = values
	H.sound_profile = data
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var look := Theme.new()
	look.default_font_size = 16
	look.set_color("font_color", "Label", H.PAPER)
	look.set_color("font_color", "Button", H.PAPER)
	look.set_stylebox("panel", "TooltipPanel", H.style(Color("182321f5"), Color("6d6248"), Vector2(10, 7)))
	look.set_color("font_color", "TooltipLabel", H.PAPER)
	look.set_font_size("font_size", "TooltipLabel", 14)
	theme = look
	stage = Node3D.new()
	add_child(stage)
	camera = Camera3D.new()
	camera.fov = 38.0
	camera.far = 700.0
	stage.add_child(camera)
	portraits = ELAutochessPortraits.new()
	portraits.profile = profile
	add_child(portraits)
	overlay = Control.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.draw.connect(_draw_overlay)
	add_child(overlay)
	_build_shade()
	hud = Control.new()
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hud)
	_build_top()
	_build_left()
	_build_shop()
	_build_reserve()
	_build_panel()
	_build_card()
	_build_gifts()
	_build_banner()
	_build_ready()
	_build_modal()
	hud.hide()
	resized.connect(_layout)
	_layout()

## A darker strip behind the shop and another behind the reserve, as in
## Autochess, so that prices read over snow.
func _build_shade() -> void:
	_shade = _strip(Control.PRESET_BOTTOM_WIDE)
	_shade_top = _strip(Control.PRESET_TOP_WIDE)

func _strip(side: Control.LayoutPreset) -> TextureRect:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0, 0, 0, 0.78))
	gradient.set_color(1, Color(0, 0, 0, 0))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 4
	texture.height = 64
	var low := side == Control.PRESET_BOTTOM_WIDE
	texture.fill_from = Vector2(0, 1 if low else 0)
	texture.fill_to = Vector2(0, 0 if low else 1)
	var strip := TextureRect.new()
	strip.texture = texture
	strip.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	strip.stretch_mode = TextureRect.STRETCH_SCALE
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(strip)
	strip.hide()
	strip.set_anchors_and_offsets_preset(side)
	return strip
var _shade: TextureRect
var _shade_top: TextureRect

func _build_top() -> void:
	_clock = H.Frame.new()
	_clock.surface = Color(0.055, 0.055, 0.04, 0.88)
	_clock.mouse_filter = Control.MOUSE_FILTER_STOP
	hud.add_child(_clock)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_clock.add_child(row)
	var wave := VBoxContainer.new()
	wave.add_theme_constant_override("separation", -2)
	row.add_child(wave)
	_wave = H.label(wave, "", 17, H.PAPER, true)
	_time = H.label(wave, "", 13, H.MUTED)
	_wave_left = H.label(row, "", 27, H.GOLD, true)
	_wave_left.custom_minimum_size.x = 32
	_wave_left.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_clock.tooltip_text = _t("When the count is over, the shop changes and a new wave begins. Every barracks has its own count over its roof.")
	_menu_button = H.button(hud, _t("Menu"), _toggle_menu)
	_menu_button.add_theme_font_override("font", H.serif())
	_menu_button.add_theme_font_size_override("font_size", 17)
	_speed_button = H.button(hud, "×1", _next_speed)
	_speed_button.tooltip_text = _t("The pace of the war. P pauses it.")

func _build_left() -> void:
	_standings = VBoxContainer.new()
	_standings.add_theme_constant_override("separation", 4)
	hud.add_child(_standings)
	_heroes = VBoxContainer.new()
	_heroes.add_theme_constant_override("separation", 6)
	hud.add_child(_heroes)
	_map = P.SmallMap.new()
	_map.pointed.connect(func(at: Vector2) -> void:
		_follow = -1
		_target_to = at)
	hud.add_child(_map)

func _build_shop() -> void:
	_shop = HBoxContainer.new()
	_shop.add_theme_constant_override("separation", 6)
	hud.add_child(_shop)
	var purse := VBoxContainer.new()
	purse.alignment = BoxContainer.ALIGNMENT_CENTER
	purse.add_theme_constant_override("separation", 2)
	purse.custom_minimum_size.x = 92
	_shop.add_child(purse)
	_purse = P.Purse.new()
	purse.add_child(_purse)
	_income = H.label(purse, "", 13, H.MUTED)
	_income.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_income.mouse_filter = Control.MOUSE_FILTER_PASS
	_income.tooltip_text = _t("The steady income, more while you hold the Heart of Ether in the middle. Kills bring more: the stronger their owner, the more.")
	_refresh_button = H.RoundButton.new()
	_refresh_button.kind = "refresh"
	_refresh_button.caption = ""
	_refresh_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_refresh_button.pressed.connect(_refresh_shop)
	_refresh_button.tooltip_text = _t("New offers now (R). They also change with every wave.")
	purse.add_child(_refresh_button)
	_key_mark(_refresh_button, "R", Vector2(-2, -4))
	for slot in int(R.BOONS.traders.slots):
		var holder := Control.new()
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_shop.add_child(holder)
		var offer := P.WarOffer.new()
		holder.add_child(offer)
		offer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_key_mark(offer.plate, str(slot + 1), Vector2(-3, -11))
		offer.pressed.connect(_buy.bind(slot))
		offer.mouse_entered.connect(_hover_offer.bind(slot))
		offer.mouse_exited.connect(_hover_offer.bind(-1))
		offer.set_drag_forwarding(_lift_offer.bind(slot), Callable(), Callable())
		_offers.append(offer)

## The reserve at the bottom: whoever is bought waits here for a barracks.
func _build_reserve() -> void:
	_bench = HBoxContainer.new()
	_bench.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bench.add_theme_constant_override("separation", 6)
	hud.add_child(_bench)
	for n in R.RESERVE:
		var slot := P.WarReserve.new()
		_bench.add_child(slot)
		slot.pressed.connect(_reserve_pressed.bind(n))
		slot.mouse_entered.connect(_hover_reserve.bind(n))
		slot.mouse_exited.connect(_hover_reserve.bind(-1))
		slot.set_drag_forwarding(_lift.bind(R.IN_RESERVE, n), _can_drop, func(_at: Vector2, data: Variant) -> void: _drop(data, R.IN_RESERVE, n))
		_waiting.append(slot)
	_sell = H.button(hud, "", func() -> void: _sell_held(_held), true)
	_sell.add_theme_font_size_override("font_size", 15)
	_sell.tooltip_text = _t("Sells the chosen creature for half its price (Delete).")
	_sell.set_drag_forwarding(Callable(), func(_at: Vector2, data: Variant) -> bool: return data is Dictionary and data.has("from"), func(_at: Vector2, data: Variant) -> void: _sell_held(data))
	_sell.hide()

## The key of a button, small in its corner.
func _key_mark(on: Control, key: String, at: Vector2) -> void:
	var mark := Control.new()
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.top_level = false
	mark.draw.connect(func() -> void:
		mark.draw_style_box(H.style(Color("1b2224"), Color(H.GOLD, 0.7)), Rect2(at, Vector2(18, 18)))
		H.centered(mark, get_theme_default_font(), key, at + Vector2(9, 14), 12, H.PAPER, 2))
	on.add_child(mark)

func _build_panel() -> void:
	_panel = ELThronesPanel.new()
	_panel.texts = _t
	_panel.portraits = portraits
	hud.add_child(_panel)
	_panel.ordered.connect(func(op: String, args: Array) -> void: _act(op, args, "Buttons/Buy.wav" if op != "call_off" else "Buttons/Cancel.wav"))
	_panel.hire_asked.connect(_show_hire)
	_panel.explained.connect(_explain)
	_panel.resized.connect(_layout_panel)
	_panel.place_pressed.connect(func(place: int) -> void:
		if _panel.is_mine(): _place_pressed(place, _panel.which))
	_panel.place_hovered.connect(func(place: int) -> void: _hover_place(place, _panel.which, _panel.side))
	# Anywhere on a barracks' panel is as good as a free place.
	var takes := func(at: Vector2, data: Variant) -> bool: return _panel.kind == "barracks" and _panel.is_mine() and _can_drop(at, data)
	_panel.set_drag_forwarding(Callable(), takes, func(_at: Vector2, data: Variant) -> void: _drop(data, _panel.which, -1))
	for n in _panel.places.size():
		_panel.places[n].set_drag_forwarding(func(at: Vector2) -> Variant: return _lift(at, _panel.which, n) if _panel.is_mine() else null,
			takes, func(_at: Vector2, data: Variant) -> void: _drop(data, _panel.which, n))
	_spells = HBoxContainer.new()
	_spells.add_theme_constant_override("separation", 14)
	hud.add_child(_spells)
	_storm = P.Spell.new()
	_storm.key = "F"
	_storm.pressed.connect(_arm.bind("storm"))
	_mend = P.Spell.new()
	_mend.key = "G"
	_mend.pressed.connect(_arm.bind("mend"))
	for spell: P.Spell in [_storm, _mend]: _spells.add_child(spell)

func _build_card() -> void:
	_card = H.Frame.new()
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(_card)
	_card_box = VBoxContainer.new()
	_card_box.add_theme_constant_override("separation", 6)
	_card_box.custom_minimum_size.x = 272
	_card_box.minimum_size_changed.connect(_layout_card)
	_card_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(_card_box)
	_card.hide()

func _build_gifts() -> void:
	_gift_bar = H.Frame.new()
	_gift_bar.edge = H.GOLD
	_gift_bar.mouse_filter = Control.MOUSE_FILTER_STOP
	hud.add_child(_gift_bar)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	_gift_bar.add_child(box)
	H.label(box, _t("An artifact for one place"), 18, H.GOLD, true).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_gift_row = HBoxContainer.new()
	_gift_row.add_theme_constant_override("separation", 8)
	box.add_child(_gift_row)
	_gift_text = H.wrap(box, "", 13, H.PAPER)
	_gift_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_gift_text.custom_minimum_size = Vector2(430, 38)
	_gift_bar.hide()

func _build_banner() -> void:
	_banner = VBoxContainer.new()
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.add_theme_constant_override("separation", 0)
	hud.add_child(_banner)
	_banner_title = H.label(_banner, "", 38, Color("ffe3a1"), true)
	_banner_detail = H.label(_banner, "", 18, H.PAPER)
	for label: Label in [_banner_title, _banner_detail]: label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	H.outline(_banner_title, 8)
	_banner.hide()
	_message = H.label(hud, "", 16, Color("ffe3a1"))
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	H.outline(_message, 6)

func _build_modal() -> void:
	_modal = Control.new()
	hud.add_child(_modal)
	var dim := ColorRect.new()
	dim.color = Color(0.025, 0.03, 0.025, 0.62)
	_modal.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and not _modal.has_meta("locked"): _close_modal())
	_modal_panel = H.Frame.new()
	_modal_panel.surface = Color(0.045, 0.06, 0.065, 0.98)
	_modal.add_child(_modal_panel)
	_modal_box = VBoxContainer.new()
	_modal_box.add_theme_constant_override("separation", 12)
	_modal_panel.add_child(_modal_box)
	_modal.hide()

func _layout() -> void:
	if hud == null: return
	ui_scale = maxf(0.7, minf(size.x / DESIGN.x, size.y / DESIGN.y))
	hud.scale = Vector2.ONE * ui_scale
	hud.size = size / ui_scale
	_shade.offset_top = -190 * ui_scale
	_shade_top.offset_bottom = 220 * ui_scale
	var w := hud.size.x
	var h := hud.size.y
	_standings.position = Vector2(14, 14)
	_heroes.position = Vector2(14, 14 + 4 * 50 + 14)
	_map.size = Vector2(214, 214)
	_map.position = Vector2(14, h - 228)
	_menu_button.size = Vector2(72, 44)
	_menu_button.position = Vector2(w - 86, 12)
	_speed_button.size = Vector2(44, 44)
	_speed_button.position = Vector2(w - 134, 12)
	_place_clock()
	var slots := maxi(R.SHOP_SLOTS, war.players[me].shop.size() if war != null else 0)
	_spells.position = Vector2(30, h - 228 - 76)
	# Between the players and the clock; eight offers stand closer together.
	var from := 272.0
	var wide := clampf((w - from - 280 - 98) / slots - 6.0, 74.0, 128.0)
	for n in _offers.size():
		var holder := (_offers[n] as Control).get_parent() as Control
		holder.visible = n < slots
		holder.custom_minimum_size = Vector2(wide, 156)
	_shop.size = Vector2(98 + slots * (wide + 6), 156)
	_shop.position = Vector2(from + maxf(0.0, (w - from - 280 - _shop.size.x) * 0.5), 8)
	_bench.size = Vector2(R.RESERVE * 104, 118)
	_bench.position = Vector2(240 + maxf(0.0, (w - 240 - ELThronesPanel.WIDE - 28 - _bench.size.x) * 0.5), h - 128)
	_sell.size = Vector2(132, 44)
	_sell.position = Vector2(_bench.position.x + _bench.size.x - 132, h - 178)
	_message.size = Vector2(700, 24)
	_message.position = Vector2(_bench.position.x + (_bench.size.x - 700) * 0.5, h - 158)
	_gift_bar.size = _gift_bar.get_combined_minimum_size()
	_gift_bar.position = Vector2(_shop.position.x + (_shop.size.x - _gift_bar.size.x) * 0.5, 176)
	_banner.size = Vector2(760, 0)
	_banner.position = Vector2((w - 760) * 0.5, 230)
	_modal.size = hud.size
	_modal_panel.size = _modal_panel.get_combined_minimum_size()
	_modal_panel.position = (hud.size - _modal_panel.size) * 0.5
	_layout_card()

func _layout_card() -> void:
	# Its texts wrap to this width; the height follows them.
	_card.size = Vector2(296, 0)
	_card.position = Vector2(hud.size.x - 14 - _card.size.x, _ready_box.position.y + _ready_box.size.y + 8 if _ready_box != null and _ready_box.visible else 66.0)
	# Beside the chosen building's panel where both do not fit above each other.
	if _panel.visible and _card.position.y + _card.size.y > _panel.position.y - 6: _card.position.x = _panel.position.x - 8 - _card.size.x

func _layout_panel() -> void:
	if not _panel.visible: return
	var at := hud.size - Vector2(14, 10) - _panel.size
	if at == _panel.position: return
	_panel.position = at
	_layout_card()

## ------------------------------------------------------------------ loading

## Shows a game: first what it needs is read and prepared, behind a loading
## screen; a continued one is played again up to where it was left.
func start(value: ELThronesGame) -> void:
	stop()
	game = value
	war = game.war
	me = game.me
	link = game.link
	speed = 1.0
	_speed_button.text = "×1"
	if link != null:
		link.closed.connect(_on_closed)
		link.message.connect(_on_word)
		link.paced.connect(_on_paced)
	show()
	_build_loading()
	_land = ELThronesLand.new()
	_land.begin(profile, game.seed_value, war.players.map(func(p: ELThronesWar.Player) -> String: return p.color), me)
	# A war that has not begun is empty: its island, its buildings and the first
	# forms in the shop are enough to open it. The others are read behind the
	# picture while its player chooses and buys: first who can walk in the first
	# waves, before which nobody is ready, and then who comes later.
	var early := {}
	var late := {}
	var first := []
	for p: ELThronesWar.Player in war.players:
		for line: int in p.lines:
			early[ELAutochessRules.form(line, 0)] = true
			for rank in [1, 2]: late[ELAutochessRules.form(line, rank)] = true
	for line: Array in R.PALE_LINES:
		for code: String in line: late[code] = true
	for line: int in war.players[me].lines: first.append(["portrait", ELAutochessRules.form(line, 0)])
	first.append_array([["land", ""], ["raise", ""], ["map", ""]])
	var rest := _reading(early.keys(), R.HEROES.keys() if R.HEROES is Dictionary else R.HEROES) + [["enough", ""]]
	_behind_total = rest.size()
	for line: int in war.players[me].lines: rest.append(["portrait", ELAutochessRules.form(line, 1)])
	rest.append_array(_reading(late.keys().filter(func(code: String) -> bool: return not early.has(code)), []))
	for line: int in war.players[me].lines: rest.append(["portrait", ELAutochessRules.form(line, 2)])
	rest.append(["cool", ""])
	var opening := [["ready", ""]]
	_tasks = [["replay", ""]] + first + (opening + rest if game.steps == 0 and not game.replaying() else rest + opening)
	_task_total = _tasks.find(opening[0]) + 1

## What has to be done to read these creatures and heroes. Skins and movements
## are read on every processor core; what Autochess has loaded already is not
## read again.
func _reading(codes: Array, heroes: Array) -> Array:
	var skins := []
	var models: Array[String] = []
	for code: String in codes:
		var row: Dictionary = profile.table("CombatCreatures").get(code, {})
		models.append(String(row.get("Model", "")))
		for field: String in ["Texture", "SecTexture"]:
			if row.has(field): skins.append("Creatures/" + String(row[field]))
	for name: String in heroes:
		var row := ELAutochessCharacters.row(profile, name)
		for field: String in ["AdvMod", "Model"]: models.append(String(row.get(field, "")))
		for field: String in ["AdvTex1", "AdvTex2", "Texture", "Texture2", "SecTexture"]:
			var skin := ELThronesView.Rider._skin(row, field)
			if not skin.is_empty(): skins.append(skin)
	var found := [["fetch", skins]]
	for model: String in models: found.append(["model", model])
	found.append_array([["skins", ""], ["clips", models]])
	for code: String in codes: found.append_array([["creature", code], ["effect", code]])
	for name: String in heroes: found.append(["hero", name])
	return found

func _build_loading() -> void:
	_loading = ColorRect.new()
	_loading.color = Color("0b0d0e")
	_loading.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_loading.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_loading)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	box.custom_minimum_size = Vector2(520, 0)
	box.position -= Vector2(260, 60)
	box.add_theme_constant_override("separation", 14)
	_loading.add_child(box)
	H.label(box, _t("Four Thrones"), 42, H.GOLD, true).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_loading_text = H.label(box, _t("Loading…"), 17, H.MUTED)
	_loading_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_loading_bar = ProgressBar.new()
	_loading_bar.show_percentage = false
	_loading_bar.custom_minimum_size = Vector2(520, 10)
	_loading_bar.add_theme_stylebox_override("background", H.style(Color("1d2222"), Color("4b5143"), Vector2.ZERO))
	_loading_bar.add_theme_stylebox_override("fill", H.style(H.GOLD.darkened(0.2), H.GOLD, Vector2.ZERO))
	box.add_child(_loading_bar)

func _load_step() -> void:
	if _wait > 0:
		_wait -= 1
		return
	# Behind the picture a step is short, so that the camera still moves.
	var until := Time.get_ticks_msec() + (14 if not playing or _modal.visible else 5)
	while not _tasks.is_empty() and Time.get_ticks_msec() < until:
		var task: Array = _tasks.front()
		if String(task[0]) == "replay" and game.replaying():
			if not game.replay(14):
				if link != null:
					link.give_up()
					return
				# Not the war that was saved: it cannot go on.
				game.forget()
				_say_lost("This saved war belongs to an older version and cannot go on.")
				return
			if game.replaying(): break
		if String(task[0]) == "skins" and not profile.finish_textures(): break
		if String(task[0]) == "clipped" and not _clips_done(): break
		if String(task[0]) == "land" and _land.planning(): break
		_tasks.pop_front()
		var began := Time.get_ticks_usec()
		_load(String(task[0]), task[1])
		load_times[task[0]] = float(load_times.get(task[0], 0.0)) + (Time.get_ticks_usec() - began) / 1000.0
		if _wait > 0: break
	if _loading == null or playing: return
	var done := _task_total - maxi(0, _tasks.find(["ready", ""]) + 1)
	var kind := String(_tasks.front()[0]) if not _tasks.is_empty() else ""
	_loading_bar.value = game.replay_share() * 100.0 if kind == "replay" else 100.0 * done / _task_total
	_loading_text.text = _t({"replay": "Playing the war up to where you left it…" if link == null else "Playing the war up to where it stands…", "skins": "Decoding textures…", "land": "Building the island…", "fetch": "Loading creatures…", "model": "Loading creatures…", "clips": "Loading creatures…", "clipped": "Loading creatures…", "creature": "Loading creatures…", "hero": "Loading heroes…", "portrait": "Preparing portraits…"}.get(kind, "Loading…"))
## Draws whoever is read, once and out of sight, so that nothing has to be made
## ready when it first walks onto the field.
var _oven: SubViewport
var _land: ELThronesLand
var _behind_total := 1
## Everybody who can walk in the first waves is read.
var _enough := false
## Movements read at a time behind the picture.
const PORTION := 36
## This person is ready as soon as enough is read.
var _said_ready := false
var _jobs: Array = []
var _job_group := -1
const CLIPS := ["cwalk", "crun", "uattack", "uhit", "udeath", "uinstant", "uenchantment", "usummon", "cidle"]

func _clips_done() -> bool:
	if _job_group >= 0:
		if not WorkerThreadPool.is_group_task_completed(_job_group): return false
		WorkerThreadPool.wait_for_group_task_completion(_job_group)
		_job_group = -1
	ELAutochessScreen.store_clips(_jobs)
	_jobs = []
	return true

## Milliseconds spent on each kind of thing, for measuring.
var load_times := {}

func _load(kind: String, what: Variant) -> void:
	match kind:
		"land":
			war.keep_events = true
			war.fresh.clear()
			view = ELThronesView.new()
			view.land = _land
			stage.add_child(view)
			view.build_war(profile, war, me, game.seed_value, settings)
			view.set_listener(camera)
			view.set_muted(true)
			view.set_process(false)
			camera.environment = view.scene.environment
			_heat()
			_home()
			_step_camera(1.0)
			camera.make_current()
			_wait = 2
		"raise":
			for u: ELAutochessBattle.Fighter in war.battle.units:
				if u.building and not u.dead: view._ensure(u)
		"model": ELModel.prepare(profile, what)
		"clips":
			# The meshes of all movements at once would hold up the picture for
			# seconds, so behind it they come in portions.
			var jobs := ELAutochessScreen.clip_jobs(profile, what, CLIPS)
			var many := PORTION if playing else maxi(1, jobs.size())
			var parts := []
			for from in range(0, jobs.size(), many): parts.append_array([["portion", jobs.slice(from, from + many)], ["clipped", ""]])
			_tasks = parts + _tasks
		"portion":
			_jobs = what
			_job_group = ELAutochessScreen.decode_clips(_jobs)
		"creature":
			# A few at a time, so that their materials are ready as well.
			if _warm.get_child_count() >= 12: _warm.get_child(0).free()
			var model := view._make_model(what)
			model.reparent(_warm)
			model.position = Vector3((_warm.get_child_count() - 6) * 3.0, 0, 0)
			for clip: String in ["cwalk", "crun", "uattack", "uhit", "udeath", "uinstant", "cidle"]:
				if model.has_clip(clip): model.play(clip)
		"effect":
			var model: Node3D = _warm.get_child(-1)
			view.effects.trigger(what, {"Start": [model], "Finish": [model], "Target": [model]})
		"enough": _enough = true
		"hero":
			if _warm.get_child_count() >= 12: _warm.get_child(0).free()
			var row := ELAutochessCharacters.row(profile, what)
			for parts: Array in [["AdvMod", "AdvTex1", "AdvTex2"], ["Model", "Texture", "Texture2" if row.has("Texture2") else "SecTexture"]]:
				var model := ELModel.new()
				_warm.add_child(model)
				if model.build(profile, String(row.get(parts[0], "")), ELThronesView.Rider._skin(row, parts[1]), ELThronesView.Rider._skin(row, parts[2])):
					for clip: String in ["cwalk", "uinstant", "uenchantment", "udeath", "cidle"]:
						if model.has_clip(clip): model.play(clip)
				model.position = Vector3((_warm.get_child_count() - 6) * 3.0, 0, 0)
			var spell: Array = ELThronesView.SPELLS[String(row.get("Color", "Red"))]
			for name: String in spell: view.effects.play(name, {"Start": [_warm.get_child(-1)], "Finish": [_warm.get_child(-1)], "Target": [_warm.get_child(-1)]})
		"portrait": portraits.texture(what)
		"fetch": profile.prefetch_textures(what)
		"map":
			_draw_map()
			_wait = 3
		"cool":
			_cool()
			_dirty = true
		"ready": _ready_to_play()

## Far below the island, where no camera of the war looks.
func _heat() -> void:
	_warm = Node3D.new()
	stage.add_child(_warm)
	_warm.global_position = Vector3(0, -500, 0)
	_oven = SubViewport.new()
	_oven.size = Vector2i(160, 64)
	_oven.world_3d = get_viewport().find_world_3d()
	_oven.msaa_3d = get_viewport().msaa_3d
	_oven.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_oven)
	var eye := Camera3D.new()
	eye.fov = camera.fov
	eye.environment = view.scene.environment
	_oven.add_child(eye)
	eye.global_position = Vector3(0, -490, 34)
	eye.look_at(Vector3(0, -499, 0))
	eye.make_current()

func _cool() -> void:
	if is_instance_valid(_warm): _warm.queue_free()
	if is_instance_valid(_oven): _oven.queue_free()

## Takes the small map's picture of the island, straight from above.
func _draw_map() -> void:
	var window := SubViewport.new()
	window.size = Vector2i(512, 512)
	window.render_target_update_mode = SubViewport.UPDATE_ONCE
	window.msaa_3d = Viewport.MSAA_4X
	add_child(window)
	var eye := Camera3D.new()
	eye.projection = Camera3D.PROJECTION_ORTHOGONAL
	eye.size = P.SmallMap.REACH * 2.0
	eye.far = 300.0
	var air := view.scene.environment.duplicate() as Environment
	air.fog_enabled = false
	air.volumetric_fog_enabled = false
	eye.environment = air
	window.add_child(eye)
	var middle := ELThronesLand.to_world(0, 0)
	eye.position = Vector3(middle.x, 120, middle.y)
	eye.rotation = Vector3(-PI * 0.5, 0, 0)
	eye.make_current()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	if not is_instance_valid(window): return
	var image := window.get_texture().get_image()
	if image != null and not image.is_empty():
		image.generate_mipmaps()
		_map.picture = ImageTexture.create_from_image(image)
	window.queue_free()

func _ready_to_play() -> void:
	_loading.queue_free()
	_loading = null
	playing = true
	paused = false
	_ended = false
	_out = false
	_known.clear()
	_gifts_key = ""
	view.set_muted(false)
	view.set_process(true)
	hud.show()
	_shade.show()
	_shade_top.show()
	_map.war = war
	_map.me = me
	_map.quarter = view.land.quarter
	_map.alarms.clear()
	_fill_standings()
	_fill_heroes()
	_panel.war = war
	_panel.me = me
	_panel.profile = profile
	_storm.picture = profile.card_icon(P.STORM_ICON)
	_storm.tooltip_text = _t("Storm (F): hurts and stuns the enemies round a point near one of your buildings.")
	_mend.picture = profile.card_icon(P.MEND_ICON)
	_mend.tooltip_text = _t("Mending (G): gives a building of yours back a quarter of its health.")
	war.changed.connect(_on_changed)
	war.done.connect(_on_done)
	war.paid.connect(_on_paid)
	_purse.clear()
	game.seats_changed.connect(_on_seat)
	_barracks = R.MIDDLE
	_home()
	_target = _target_to
	_zoom = _zoom_to
	_save_left = SAVE_EVERY
	_layout()
	if link != null: link.loaded()
	_said_ready = war.players[me].ready
	if war.wave == 0 and war.players[me].boons.size() < R.BOONS_TAKEN: _show_boons()
	elif game.begun():
		paused = true
		_announce(_t("Four Thrones"), _t("Wave %d") % war.wave, 1.6)
		paused = false

func _say_lost(why: String) -> void:
	_tasks.clear()
	_loading_text.text = _t(why)
	var back := H.button(_loading, _t("Back"), _leave)
	back.size = Vector2(160, 44)
	back.position = Vector2((size.x - 160) * 0.5, size.y * 0.5 + 60)

## Ends the picture; the screen stays for the next war.
func stop() -> void:
	Engine.time_scale = 1.0
	playing = false
	if _job_group >= 0:
		WorkerThreadPool.wait_for_group_task_completion(_job_group)
		_job_group = -1
		_clips_done()
	_tasks.clear()
	if _land != null: _land.finish()
	_land = null
	while not profile.finish_textures(): OS.delay_msec(2)
	_said_ready = false
	_enough = false
	_was_waiting = false
	_follow = -1
	_watched = -1
	_mode = ""
	if war != null and war.changed.is_connected(_on_changed):
		war.changed.disconnect(_on_changed)
		war.done.disconnect(_on_done)
		war.paid.disconnect(_on_paid)
	if game != null and game.seats_changed.is_connected(_on_seat): game.seats_changed.disconnect(_on_seat)
	_hang_up()
	if is_instance_valid(_loading): _loading.queue_free()
	_loading = null
	_cool()
	if is_instance_valid(view):
		view.set_muted(true)
		view.clear()
		view.queue_free()
	view = null
	if hud != null:
		hud.hide()
		_shade.hide()
		_shade_top.hide()
		_close_modal()
		_card.hide()
		_gift_bar.hide()
		_banner.hide()
		_map.war = null
	_panel.close()
	_panel.war = null
	for row: P.Standing in _rows: row.queue_free()
	_rows.clear()
	for plate: P.HeroPlate in _plates: plate.queue_free()
	_plates.clear()
	game = null
	war = null
	overlay.queue_redraw()

func apply_settings(values: Dictionary) -> void:
	settings = values
	if is_instance_valid(view): view.apply_settings(values)

func apply_volumes(values: Dictionary) -> void:
	settings = values
	if is_instance_valid(view) and is_instance_valid(view.audio): view.audio.apply_volumes(values)

func _exit_tree() -> void:
	if playing: Engine.time_scale = 1.0

func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_BEGIN and playing:
		var data: Variant = get_viewport().gui_get_drag_data()
		_carrying = data is Dictionary and data.has("line")
		_cargo = data if _carrying else {}
		if _carrying: _hide_card()
		if _carrying and data.has("from"): _sell.text = _t("Sell for %d gold") % war.sale_price(me, war.stands_at(me, data.from, data.n))
		_dirty = true
	elif what == NOTIFICATION_DRAG_END and _carrying:
		_carrying = false
		_hover_line = -1
		_dirty = true
		# Dropped on no panel: perhaps on a barracks out on the field.
		var over := get_viewport().gui_get_hovered_control()
		if playing and not get_viewport().gui_is_drag_successful() and (over == null or over == self or not hud.is_ancestor_of(over)):
			var barracks := _building_at(_pointer)
			if barracks >= 0: _drop(_cargo, barracks, -1)
		_cargo = {}
	if what != NOTIFICATION_WM_CLOSE_REQUEST: return
	if playing and game != null: game.save()
	_hang_up()

## ------------------------------------------------------------------ other people

## Lets go of the other machines, if there are any.
func _hang_up() -> void:
	if link == null: return
	link.closed.disconnect(_on_closed)
	link.message.disconnect(_on_word)
	link.paced.disconnect(_on_paced)
	link.close()
	link = null

func _on_word(text: String) -> void:
	if not playing: return
	_say(_t(text))
	H.play_sound(ELUiSounds.ERROR)

func _on_paced(seat: int) -> void:
	speed = link.speed
	_speed_button.text = "×%d" % int(speed)
	if not playing or seat < 0: return
	if link.paused != paused and seat != me: _say(_t("%s paused the war." if link.paused else "%s lets the war go on.") % _name_of(seat), 3.0)
	elif link.paused == paused and seat != me: _say(_t("%s set the pace to ×%d.") % [_name_of(seat), int(speed)], 3.0)
	paused = link.paused

## A person left their side to a computer, or is back.
func _on_seat(seat: int) -> void:
	if not playing: return
	var name := String(_known.get("name%d" % seat, ""))
	_fill_standings()
	if seat == me: _say(_t("You lead your side again."), 4.0)
	elif link != null or not game.people[seat].is_empty(): _say(_t("%s is back.") % game.people[seat] if not game.people[seat].is_empty() else _t("%s has left. The computer leads on.") % name, 4.0)

## The connection ended. The war is all on this machine, so its player may go
## on against computers.
func _on_closed(reason: String) -> void:
	_hang_up()
	if not playing:
		_say_lost(reason)
		return
	if _ended: return
	_disarm()
	_open_modal(_t("The war together is over"), "closed", 440.0, true)
	H.wrap(_modal_box, _t(reason), 16, H.PAPER).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if not game.astray and war.players[me].alive and not war.finished:
		H.wrap(_modal_box, _t("You can go on against computers. If only the line broke, leave and join the same room again."), 15, H.MUTED).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		H.button(_modal_box, _t("Go on against computers"), go_on, true)
	H.button(_modal_box, _t("Leave the war"), _leave)

func go_on() -> void:
	_close_modal()
	if not game.go_alone():
		_leave()
		return
	paused = false
	_fill_standings()
	if war.players[me].boons.size() < R.BOONS_TAKEN and war.wave == 0: _show_boons()

## Whom the war still waits for, in words; empty once it runs.
func _waiting_text() -> String:
	if link == null or not link.holding: return ""
	var names := PackedStringArray()
	for seat in link.waiting:
		if seat != me: names.append(_t("%s (loading)") % _name_of(seat) if seat in link.loading else _name_of(seat))
	return _t("Not ready yet: %s") % ", ".join(names) if not names.is_empty() else ""

## ------------------------------------------------------------------ ready

var _ready_box: H.Frame
var _ready_button: Button
var _ready_text: Label
var _ready_left := 0.0
var _was_waiting := false

func _build_ready() -> void:
	_ready_box = H.Frame.new()
	_ready_box.surface = Color(0.055, 0.055, 0.04, 0.88)
	_ready_box.mouse_filter = Control.MOUSE_FILTER_STOP
	hud.add_child(_ready_box)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	_ready_box.add_child(column)
	_ready_button = H.button(column, _t("Ready"), _say_ready, true)
	_ready_button.custom_minimum_size = Vector2(0, 50)
	_ready_button.add_theme_font_override("font", H.serif())
	_ready_button.add_theme_font_size_override("font_size", 23)
	_ready_button.tooltip_text = _t("The war begins once every person is ready (Enter).")
	_ready_text = H.wrap(column, "", 14, H.PAPER)
	_ready_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ready_box.hide()

func _say_ready() -> void:
	if _said_ready or game.begun() or _modal.visible: return
	_said_ready = true
	_ready_left = 0.0
	H.play_sound("Buttons/StartCombat.wav")
	_refresh_ready()

## Before the war: the button, and whom or what the war still waits for.
func _refresh_ready() -> void:
	var before := war.players[me].alive and (link.holding if link != null else not game.begun())
	if _ready_box.visible != (before and not _modal.visible):
		_ready_box.visible = not _ready_box.visible
		_layout_card.call_deferred()
	if _was_waiting and not before:
		_announce(_t("The war begins"), _t("Be the last whose castle stands."), 3.2)
		_say("")
	_was_waiting = before
	if not before: return
	_ready_button.disabled = _said_ready
	_ready_button.text = _t("You are ready" if _said_ready else "Ready")
	var lines := PackedStringArray()
	if not _said_ready: lines.append(_t("The war waits for you. Buy creatures and place them first."))
	elif not _enough: lines.append(_t("Loading creatures…") + "  %d%%" % clampi(100 * (_behind_total - _tasks.find(["enough", ""])) / _behind_total, 0, 99))
	var others := _waiting_text()
	if not others.is_empty(): lines.append(others)
	_ready_text.text = "\n".join(lines)
	# Under the clock, off the field and the shop; the height follows the text.
	_ready_box.size = Vector2(296, 0)
	_ready_box.position = Vector2(hud.size.x - 14 - 296, _clock.position.y + _clock.size.y + 8)

## ------------------------------------------------------------------ players

func _name_of(index: int) -> String:
	if index == me: return _t("You")
	if index < 0 or index >= war.players.size(): return _t("The Pale")
	if not game.people[index].is_empty(): return game.people[index]
	var leader := war.players[index].leader
	return _hero_name(leader).get_slice(" «", 0).get_slice(" \"", 0) if not leader.is_empty() else _t("Computer")

func _hero_name(id: String) -> String:
	return ELAutochessCharacters.shown(profile, ELAutochessCharacters.title(profile, id))

func _fill_standings() -> void:
	for row: P.Standing in _rows: row.queue_free()
	_rows.clear()
	# The player, then the others as they lie on the map: left, top, right.
	for turn in R.SIDES:
		var index := (me + turn) % R.SIDES
		_known["name%d" % index] = _name_of(index)
		var row := P.Standing.new()
		row.war = war
		row.index = index
		row.me = me
		row.title = _name_of(index)
		var leader := war.players[index].leader
		row.picture = ELAutochessCharacters.portrait(profile, leader) if not leader.is_empty() else null
		row.aim.visible = index != me
		row.aim.tooltip_text = _t("Send the middle road against this player.")
		row.tooltip_text = _t("The castle's health, the army's worth in gold, and the barracks that stand. Click to look there.")
		row.aimed.connect(func() -> void: _act("aim_middle", [index], "Buttons/Accept.wav"))
		row.pressed.connect(func() -> void: _look_at_castle(index))
		_standings.add_child(row)
		_rows.append(row)

func _fill_heroes() -> void:
	for plate: P.HeroPlate in _plates: plate.queue_free()
	_plates.clear()
	var p := war.players[me]
	for which in p.heroes.size():
		var hero := p.heroes[which]
		var plate := P.HeroPlate.new()
		plate.war = war
		plate.me = me
		plate.which = which
		plate.picture = ELAutochessCharacters.portrait(profile, hero.name)
		plate.title = _hero_name(hero.name)
		plate.tooltip_text = _ability_text(hero.name) + "\n" + _t("Click to ride along (H). The arrows send the hero down a road.")
		plate.sent.connect(_send_hero.bind(which))
		plate.looked.connect(_look_at_hero.bind(which))
		_heroes.add_child(plate)
		_plates.append(plate)
	_known["heroes"] = p.heroes.size()

const ABILITIES := {
	"rally": "Urges allies on: they attack faster for a while.", "nova": "Strikes all enemies near at once.", "bolt": "A heavy bolt against one enemy from afar.",
	"stun": "Stuns enemies.", "revive": "Raises a fallen creature of yours again.", "dispel": "Breaks an enemy's enchantments and hurts it.",
	"drain": "Draws life from an enemy.", "venom": "Poisons with every blow; the weakened die of it.", "silence": "Silences an enemy, so that it cannot use its abilities.",
	"execute": "Finishes off enemies that are almost beaten.",
}

func _ability_text(name: String) -> String:
	var rule: Dictionary = R.HEROES.get(name, {})
	return _t(String(ABILITIES.get(String(rule.get("ability", {}).get("kind", "")), ""))) + " " + _t("Fights close and bears more." if rule.get("close", false) else "Fights from a distance.")

## ------------------------------------------------------------------ orders

func _act(op: String, args: Array = [], sound := "") -> bool:
	if not playing or game == null: return false
	var error := game.order(op, args)
	if not error.is_empty():
		_say(_t(error))
		H.play_sound(ELUiSounds.ERROR)
		return false
	if not sound.is_empty(): H.play_sound(sound)
	_dirty = true
	return true

func _on_paid(index: int, amount: float, who: int) -> void:
	if index != me: return
	_purse.gain(amount)
	if who >= 0: view.gold(who, amount)

func _say(text: String, seconds := 2.6) -> void:
	_message.text = text
	_message_left = seconds

func _announce(title: String, detail := "", seconds := 2.6, color := Color("ffe3a1")) -> void:
	_banner_title.text = title
	_banner_title.add_theme_color_override("font_color", color)
	_banner_detail.text = detail
	_banner_detail.visible = not detail.is_empty()
	_banner_left = seconds
	_banner.modulate.a = 1.0
	_banner.show()

func _on_changed(player: int) -> void:
	if player == me: _dirty = true

## Something the player had ordered is ready.
func _on_done(player: int, what: String, barracks: int) -> void:
	if player != me or not playing: return
	_say(_t("Ready: %s") % (_panel.title_of(what) if barracks < 0 else "%s, %s" % [_panel.title_of(what), _t(ROAD_NAMES[barracks]).to_lower()]), 3.5)
	H.play_sound("Magic/Specialization.wav")

## Opens what a building is and can do.
func _choose(kind: String, side: int, number := 0) -> void:
	if kind == "barracks" and side == me: _barracks = number
	_watched = -1
	_hide_card()
	_panel.choose(kind, side, number)
	_layout_panel()
	_dirty = true

func _unchoose() -> void:
	_panel.close()
	_hide_card()

## Buys an offer into the reserve.
func _buy(slot: int) -> void:
	if not playing or slot >= war.players[me].shop.size() or war.players[me].shop[slot] < 0: return
	if _act("recruit", [slot, R.IN_RESERVE, -1], "Buttons/Buy.wav"): _hover_line = -1

## ------------------------------------------------------------------ picking up and putting down

func _pick_up(from: int, n: int) -> Dictionary:
	var who := war.stands_at(me, from, n) if playing and war.players[me].alive else null
	return {"from": from, "n": n, "line": who.line} if who != null else {}

func _reserve_pressed(n: int) -> void:
	if not _held.is_empty():
		_drop(_held, R.IN_RESERVE, n)
		return
	if not _mode.is_empty(): _disarm()
	_hold(_pick_up(R.IN_RESERVE, n))

func _hold(what: Dictionary) -> void:
	_held = what
	_dirty = true
	if what.is_empty(): return
	H.play_sound(ELUiSounds.DEFAULT)
	_say(_t("Now choose a barracks or one of its places."), 5.0)

func _road_pressed(barracks: int) -> void:
	if not _held.is_empty(): _drop(_held, barracks, -1)
	_choose("barracks", me, barracks)

func _can_drop(_at: Vector2, data: Variant) -> bool:
	return playing and data is Dictionary and data.has("line")

## Puts somebody down: in place `at` of a barracks or of the reserve, or, with
## -1, wherever there is room.
func _drop(what: Dictionary, where: int, at: int) -> void:
	_held = {}
	_dirty = true
	_message_left = minf(_message_left, 0.1)
	if what.has("slot"):
		if int(what.slot) < war.players[me].shop.size() and war.players[me].shop[what.slot] == int(what.line): _act("recruit", [what.slot, where, at], "Buttons/Buy.wav")
		return
	if int(what.from) == where and int(what.n) == at: return
	_act("move", [what.from, what.n, where, at, what.line], "Buttons/Accept.wav")

func _sell_held(what: Dictionary) -> void:
	_held = {}
	_dirty = true
	if what.has("from"): _act("sell", [what.from, what.n, what.line], "Buttons/Buy.wav")

func _lift(_at: Vector2, from: int, n: int) -> Variant:
	var what := _pick_up(from, n)
	if what.is_empty(): return null
	var who := war.stands_at(me, from, n)
	return _carry(what, ELAutochessRules.form(who.line, _rank_of(who)))

func _lift_offer(_at: Vector2, slot: int) -> Variant:
	if not playing or slot >= war.players[me].shop.size() or war.players[me].shop[slot] < 0: return null
	var line := war.players[me].shop[slot]
	return _carry({"slot": slot, "line": line}, ELAutochessRules.form(line, 0))

## What a drag shows under the pointer.
func _carry(what: Dictionary, code: String) -> Dictionary:
	_held = {}
	if not _mode.is_empty(): _disarm()
	_hide_card()
	_hover_line = int(what.line)
	var root := Control.new()
	var picture := TextureRect.new()
	picture.texture = portraits.texture(code)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.size = Vector2(64, 64) * ui_scale
	picture.position = -picture.size * 0.5
	picture.modulate.a = 0.92
	root.add_child(picture)
	set_drag_preview(root)
	return what

## The form somebody has, or for a wall the one it would be built in now.
func _rank_of(who: ELThronesWar.Place) -> int:
	return clampi(int(war.time / 300.0), 0, 2) if ELAutochessRules.is_wall(who.line) else R.rank_of(who.copies)

## The player's barracks that this building is or guards; -1 for anything else.
func _house_of(u: ELAutochessBattle.Fighter) -> int:
	if u != null and u.building and u.team == me:
		for barracks in R.BARRACKS:
			if u.id in [war.players[me].houses[barracks].id, war.players[me].houses[barracks].tower]: return barracks
	return -1

func _building_at(at: Vector2) -> int:
	var hit := view.pick(camera, at)
	return _house_of(war.battle.unit(int(hit.get("fighter", -1)))) if not hit.is_empty() else -1

## Tells when a line of the player's has reached its next form.
func _notice_forms() -> void:
	for barracks in R.BARRACKS:
		for place: ELThronesWar.Place in war.players[me].houses[barracks].places:
			var key := "form%d_%d" % [barracks, place.line]
			var rank := R.rank_of(place.copies)
			if rank > int(_known.get(key, rank)) and war.wave > 0:
				H.play_sound("Magic/Specialization.wav")
				_say(_t("%s: the next waves bring them.") % ELAutochessRules.title(profile, ELAutochessRules.form(place.line, rank)))
			_known[key] = rank

func _refresh_shop() -> void:
	_act("refresh", [], "Buttons/CardTurn.wav")

func _place_pressed(place: int, barracks: int) -> void:
	var house := war.players[me].houses[barracks]
	if _mode == "gift":
		if place < house.places.size() and _act("take_gift", [_mode_value, barracks, place], "Magic/Gift.wav"): _disarm()
		return
	if not _held.is_empty() and place != house.room:
		_drop(_held, barracks, place)
		return
	if place == house.room:
		_act("add_place", [barracks], "Buttons/Buy.wav")
	elif place < house.places.size():
		_hold(_pick_up(barracks, place))

func _send_hero(barracks: int, which: int) -> void:
	var hero := war.players[me].heroes[which]
	if hero.id >= 0 and hero.barracks == barracks: return
	_act("send_hero", [which, barracks], "Buttons/StartCombat.wav" if hero.id < 0 else "Buttons/Accept.wav")

func _arm(mode: String) -> void:
	if _mode == mode:
		_disarm()
		return
	if war.players[me].mana < 1:
		_say(_t("The castle has no mana."))
		H.play_sound(ELUiSounds.ERROR)
		return
	_disarm()
	_mode = mode
	_storm.armed = mode == "storm"
	_mend.armed = mode == "mend"
	_say(_t("Choose a place near one of your buildings." if mode == "storm" else "Choose a building of yours."), 6.0)
	for spell: P.Spell in [_storm, _mend]: spell.queue_redraw()

func _disarm() -> void:
	_held = {}
	_mode = ""
	_mode_value = -1
	_storm.armed = false
	_mend.armed = false
	_message_left = minf(_message_left, 0.1)
	for spell: P.Spell in [_storm, _mend]: spell.queue_redraw()
	for circle: Node in _gift_row.get_children():
		for item: Node in circle.get_children():
			if item is H.ItemCircle:
				item.chosen = false
				item.queue_redraw()
	_dirty = true

func _next_speed() -> void:
	var next: float = SPEEDS[(SPEEDS.find(speed) + 1) % SPEEDS.size()]
	if link != null:
		link.ask_pace(paused, next)
		return
	speed = next
	_speed_button.text = "×%d" % int(speed)

## ------------------------------------------------------------------ camera

func _home() -> void:
	_follow = -1
	_target_to = Vector2(0, 73)
	_zoom_to = 66.0

func _look_at_castle(index: int) -> void:
	_follow = -1
	var at: Array = R._at(index, 72.0, -1, 0.0)
	_target_to = view.land.turned(Vector2(at[0], at[1]))
	H.play_sound(ELUiSounds.DEFAULT)

func _look_at_hero(which: int) -> void:
	if which >= war.players[me].heroes.size(): return
	var hero := war.players[me].heroes[which]
	if hero.id < 0:
		_say(_t("The hero waits in the castle: send it down a road."))
		return
	_follow = which
	_zoom_to = minf(_zoom_to, 40.0)

func _step_camera(delta: float) -> void:
	# The camera keeps its own time, whatever the pace of the war.
	var real := delta / maxf(0.01, Engine.time_scale)
	var push := Vector2(Input.get_axis("ui_left", "ui_right"), Input.get_axis("ui_up", "ui_down"))
	# By the place of the keys, so that they are WASD in every layout.
	if not Input.is_key_pressed(KEY_CTRL): push += Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	if playing and not _modal.visible:
		var mouse := get_viewport().get_mouse_position()
		if _edge and get_window().has_focus() and Rect2(Vector2.ZERO, size).has_point(mouse):
			if mouse.x <= 2: push.x -= 1
			elif mouse.x >= size.x - 3: push.x += 1
			if mouse.y <= 2: push.y -= 1
			elif mouse.y >= size.y - 3: push.y += 1
		if push != Vector2.ZERO:
			_follow = -1
			_target_to += push.limit_length(1.0) * real * _zoom * 0.9
	if _follow >= 0 and war != null:
		var heroes := war.players[me].heroes
		var id := heroes[_follow].id if _follow < heroes.size() else -1
		if view != null and view.riders.has(id): _target_to = ELThronesLand.to_field(view.riders[id].ground())
		elif id < 0: _follow = -1
	_zoom_to = clampf(_zoom_to, NEAR, FAR)
	# So that the sea has no end: the further away, the nearer to the middle.
	var room := 112.0 - _zoom_to * 0.36
	_target_to = _target_to.clamp(Vector2(-room, -room), Vector2(room, room + 2.0))
	var share := 1.0 - exp(-real * 9.0)
	_target = _target.lerp(_target_to, share)
	_zoom = lerpf(_zoom, _zoom_to, share)
	var at := ELThronesLand.to_world(_target.x, _target.y)
	var ground := Vector3(at.x, view.land.height(_target.x, _target.y) * 0.5 if view != null else 0.0, at.y)
	var pitch := lerpf(0.8, 1.02, clampf((_zoom - NEAR) / (FAR - NEAR), 0.0, 1.0))
	camera.position = ground + Vector3(0, sin(pitch), cos(pitch)) * _zoom
	camera.look_at(ground)
	if view != null:
		view.near = _zoom
		view.watched = _watched
		view.cast_shadows(_zoom)
## The pointer at the window's edge moves the camera; not for a finger.
var _edge := true

## ------------------------------------------------------------------ input

## Where the pointer last was, also while it drags something.
var _pointer := Vector2.ZERO

func _input(event: InputEvent) -> void:
	if event is InputEventMouse: _pointer = event.position

func _unhandled_input(event: InputEvent) -> void:
	if not playing or not is_visible_in_tree(): return
	if event is InputEventKey and event.pressed and not event.echo: _key(event)
	elif event is InputEventMouseButton: _mouse(event)
	elif event is InputEventMouseMotion and _dragging > 0:
		if not _drag_moved and event.position.distance_to(_drag_from) < 7.0: return
		if not _drag_moved:
			_drag_moved = true
			_drag_from = event.position
			return
		# The ground stays under the pointer.
		var from := view.ground_point(camera, _drag_from)
		var to := view.ground_point(camera, event.position)
		if from != Vector2.INF and to != Vector2.INF:
			_follow = -1
			_target_to += from - to
			_target = _target_to
		_drag_from = event.position
		get_viewport().set_input_as_handled()
	elif event is InputEventMagnifyGesture: _zoom_to /= maxf(0.5, event.factor)
	elif event is InputEventScreenTouch: _edge = false

func _mouse(event: InputEventMouseButton) -> void:
	match event.button_index:
		MOUSE_BUTTON_WHEEL_UP: if event.pressed: _zoom_to *= 0.88
		MOUSE_BUTTON_WHEEL_DOWN: if event.pressed: _zoom_to *= 1.13
		MOUSE_BUTTON_LEFT, MOUSE_BUTTON_MIDDLE:
			if event.pressed:
				_dragging = event.button_index
				_drag_from = event.position
				_drag_moved = false
			elif _dragging == event.button_index:
				_dragging = 0
				if not _drag_moved and event.button_index == MOUSE_BUTTON_LEFT: _click(event.position)
		MOUSE_BUTTON_RIGHT:
			if event.pressed: _right_click(event.position)

func _click(at: Vector2) -> void:
	var hit := view.pick(camera, at)
	var u := war.battle.unit(int(hit.get("fighter", -1))) if not hit.is_empty() else null
	match _mode:
		"storm":
			var point := view.ground_point(camera, at)
			if point != Vector2.INF: point = view.land.back(point)
			if point != Vector2.INF and _act("storm", [point.x, point.y]):
				_disarm()
			return
		"mend":
			if u == null or not u.building or u.team != me:
				_say(_t("Choose a building of yours."))
				return
			if _act("mend", [u.id]):
				if view.models.has(u.id): view.effects.play("PosSorcery", {"Target": [view.models[u.id]]})
				view.audio.effect("PosSorcery", view.models.get(u.id))
				_disarm()
			return
		"gift":
			_disarm()
			return
	var mine := _house_of(u)
	if not _held.is_empty():
		if mine >= 0: _drop(_held, mine, -1)
		else: _disarm()
		return
	if u == null:
		_watched = -1
		var ruin := _ruin_at(at)
		if ruin.is_empty(): _unchoose()
		else: _choose(ruin[0], me, ruin[1])
		return
	if u.building:
		var known := ELThronesPanel.known(war, u.id)
		if not known.is_empty():
			H.play_sound(ELUiSounds.DEFAULT)
			_choose(known[0], known[1], known[2])
		return
	for which in war.players[me].heroes.size():
		if war.players[me].heroes[which].id == u.id: _look_at_hero(which)
	_watched = u.id
	_show_fighter(u)

## A fallen barracks or tower of the player's under the pointer: [kind, number].
func _ruin_at(at: Vector2) -> Array:
	var point := view.ground_point(camera, at)
	if point == Vector2.INF or not war.players[me].alive: return []
	point = view.land.back(point)
	for barracks in R.BARRACKS:
		var house := war.players[me].houses[barracks]
		if house.id < 0 and point.distance_to(_at(R.house_point(me, barracks))) < 4.5: return ["barracks", barracks]
		if house.tower < 0 and point.distance_to(_at(R.tower_point(me, barracks))) < 3.0: return ["tower", barracks]
	return []

static func _at(point: Array) -> Vector2:
	return Vector2(float(point[0]), float(point[1]))

## The right button: cancels what was begun, or aims the towers that reach.
func _right_click(at: Vector2) -> void:
	if not _mode.is_empty() or not _held.is_empty():
		_disarm()
		return
	var hit := view.pick(camera, at)
	var u := war.battle.unit(int(hit.get("fighter", -1))) if not hit.is_empty() else null
	if u == null or u.team == me or u.building:
		_watched = -1
		_hide_card()
		return
	var aimed := 0
	for barracks in R.BARRACKS:
		var tower := war.battle.unit(war.players[me].houses[barracks].tower)
		if tower == null or Vector2(tower.x - u.x, tower.y - u.y).length() > tower.reach + 3.0: continue
		if game.order("aim_tower", [barracks, u.id]).is_empty(): aimed += 1
	if aimed > 0:
		_say(_t("The tower aims at %s.") % _code_name(u.code))
		H.play_sound("Buttons/Accept.wav")

func _key(event: InputEventKey) -> void:
	# The place of a key counts, so that a Russian layout plays like a Latin one.
	var key := event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
	if key == KEY_ESCAPE:
		if not _mode.is_empty() or not _held.is_empty(): _disarm()
		elif _modal.visible:
			if not _modal.has_meta("locked"): _close_modal()
		elif _panel.visible: _unchoose()
		else: _toggle_menu()
		get_viewport().set_input_as_handled()
		return
	if _modal.visible: return
	if key in [KEY_ENTER, KEY_KP_ENTER]: _say_ready()
	if key in OFFER_KEYS: _buy(OFFER_KEYS.find(key))
	elif key in ROAD_KEYS: _road_pressed(ROAD_KEYS.find(key))
	match key:
		CASTLE_KEY: if war.players[me].alive: _choose("castle", me)
		KEY_R: _refresh_shop()
		KEY_DELETE, KEY_BACKSPACE: if not _held.is_empty(): _sell_held(_held)
		KEY_F: _arm("storm")
		KEY_G: _arm("mend")
		KEY_H: _look_at_hero((_follow + 1) % maxi(1, war.players[me].heroes.size()))
		KEY_SPACE: _home()
		KEY_P:
			if link != null: link.ask_pace(not paused, speed)
			else: paused = not paused

## ------------------------------------------------------------------ the frame

func _process(delta: float) -> void:
	# The others are heard also while this machine loads or shows a window.
	if link != null: link.poll(delta)
	if not _tasks.is_empty():
		_load_step()
		if not playing: return
	if _said_ready and _enough and not war.players[me].ready and not game.begun():
		# A guest's word takes a moment to come back.
		_ready_left -= delta
		if _ready_left <= 0.0:
			_ready_left = 1.0
			_act("say_ready")
	if not playing or game == null: return
	var stopped: bool = paused or _modal.visible and _modal.get_meta("kind", "") != "end" or not is_visible_in_tree()
	# Nobody's window stops the war of a whole table.
	if link != null: stopped = paused
	var scale := speed if not stopped else 1.0
	if Engine.time_scale != scale: Engine.time_scale = scale
	if link != null and not link.is_host:
		game.follow(0.0 if link.holding else delta)
		if game.astray:
			link.give_up()
			return
	elif not stopped: game.advance(delta)
	view.set_process(not stopped)
	var real := delta / maxf(0.01, Engine.time_scale)
	_step_camera(delta)
	if _message_left > 0.0:
		_message_left -= real
		if _message_left <= 0.0: _message.text = ""
	if _banner_left > 0.0:
		_banner_left -= real
		_banner.modulate.a = clampf(_banner_left * 3.0, 0.0, 1.0)
		if _banner_left <= 0.0: _banner.hide()
	_notice_changes(real)
	_refresh_left -= real
	if _dirty or _refresh_left <= 0.0:
		_dirty = false
		_refresh_left = 0.2
		_refresh()
	_wave_left.text = str(ceili(war.wave_left))
	_refresh_ready()
	_save_left -= real
	if _save_left <= 0.0 and not _ended:
		_save_left = SAVE_EVERY
		game.save()
	_map.view = _seen()
	var ears := view.audio as ELThronesAudio
	ears.view = _map.view
	ears.height = _zoom
	_map.queue_redraw()
	overlay.queue_redraw()
	cursor_name = "default"

func _seen() -> PackedVector2Array:
	var corners := PackedVector2Array()
	for at: Vector2 in [Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]:
		var point := view.ground_point(camera, at)
		corners.append(point if point != Vector2.INF else Vector2.ZERO)
	return corners

## Tells the player what changed in the war since the last look.
func _notice_changes(delta: float) -> void:
	for place: Vector2 in _map.alarms.keys():
		_map.alarms[place] -= delta
		if _map.alarms[place] <= 0.0: _map.alarms.erase(place)
	for index in R.SIDES:
		var p := war.players[index]
		for barracks in R.BARRACKS:
			var key := "h%d%d" % [index, barracks]
			var stands := p.houses[barracks].id >= 0
			if _known.get(key, stands) and not stands and p.alive:
				if index == me: _announce(_t("A barracks has fallen"), _t("%s: you get %d gold to rebuild. Its ruins still send half a wave.") % [_t(ROAD_NAMES[barracks]), int(R.LOSS_GOLD)], 4.5, Color("ff9a80"))
				else: _say(_t("%s has lost a barracks.") % _name_of(index), 3.5)
			_known[key] = stands
			if index == me and stands and war.busy(p.houses[barracks].id):
				var at: Array = R.house_point(me, barracks)
				_map.alarms[Vector2(at[0], at[1])] = 1.6
		if _known.get("a%d" % index, true) and not p.alive and not _out:
			if index == me: _lose()
			else: _announce(_t("%s is out of the war") % _name_of(index), _t("The castle burned down.") if p.burnt else "", 4.0, ELThronesView.tint_of(war, index).lightened(0.3))
		_known["a%d" % index] = p.alive
	for n in war.outposts.size():
		var post := war.outposts[n]
		var was := int(_known.get("post%d" % n, post.owner))
		if was != post.owner:
			var what := _t(ELThronesPanel.name_of(post.kind))
			if post.owner == me: _say(_t("You have taken: %s.") % what, 3.5)
			elif was == me: _say(_t("You have lost: %s.") % what, 3.5)
			if me in [post.owner, was]: H.play_sound("Buttons/Accept.wav" if post.owner == me else ELUiSounds.ERROR)
		_known["post%d" % n] = post.owner
	if war.players[me].alive and war.busy(war.players[me].castle):
		var at: Array = R.castle_point(me)
		if not _known.get("castle", false): _say(_t("Your castle is under attack!"), 3.0)
		_map.alarms[Vector2(at[0], at[1])] = 1.6
		_known.castle = true
	else: _known.castle = false
	var wave := war.wave
	if wave != int(_known.get("wave", wave)) and wave % R.PALE_WAVES == 0: _announce(_t("The Pale come out of the Heart"), _t("They march on whoever holds it, or on the strongest."), 3.6, Color("f1ead8"))
	_known.wave = wave
	for moment: Array in [["dusk", R.DUSK, "Dusk", "The castles' armour and guns grow weaker from now on."], ["blaze", R.BLAZE, "The blaze", "Every castle that still stands begins to burn."]]:
		var come := war.time >= float(moment[1])
		if come and not _known.get(moment[0], come): _announce(_t(moment[2]), _t(moment[3]), 5.0, Color("ff9a80"))
		_known[moment[0]] = come
	if int(_known.get("heroes", 0)) != war.players[me].heroes.size(): _fill_heroes()
	_notice_forms()
	if _modal.visible and _modal.get_meta("kind", "") == "boons" and war.players[me].boons.size() >= R.BOONS_TAKEN: _close_modal()
	if is_instance_valid(_gift_wait): _gift_wait.text = _waiting_text()
	if war.finished and not _ended: _finish()

func _refresh() -> void:
	var p := war.players[me]
	_wave.text = _t("Wave %d") % war.wave
	var late := war.time >= R.DUSK
	_time.text = P.clock(war.time) + ("  " + _t("the blaze") if war.time >= R.BLAZE else "  " + _t("dusk") if late else "")
	_time.add_theme_color_override("font_color", Color("ff9a80") if late else H.MUTED)
	_place_clock()
	_purse.own(p.gold)
	# The steady income shows every five seconds.
	var fives := floori(war.time / 5.0)
	if fives > int(_known.get("fives", fives)): _purse.gain(war.income(me) * 5.0, true)
	_known.fives = fives
	_income.text = _t("+%.1f a second") % war.income(me)
	_refresh_button.price = war.refresh_price(me)
	_refresh_button.disabled = p.gold < war.refresh_price(me) or not p.alive
	_refresh_button.queue_redraw()
	if int(_known.get("slots", 0)) != p.shop.size():
		_known.slots = p.shop.size()
		_layout()
	for slot in _offers.size(): (_offers[slot] as P.WarOffer).show_line(profile, war, me, slot, _barracks, _t)
	_refresh_reserve()
	var asking := Color(0, 0, 0, 0)
	if _mode == "gift": asking = H.GOLD
	elif not _held.is_empty() or _carrying: asking = Color(H.GOLD, 0.8)
	_panel.refresh(int(_held.get("line", _hover_line)), asking, int(_held.n) if int(_held.get("from", -9)) == _panel.which else -1)
	_layout_panel()
	view.chosen = _panel.id()
	for row: P.Standing in _rows:
		row.queue_redraw()
		row.aim.visible = row.index != me and war.players[row.index].alive and p.alive
		row.aim.queue_redraw()
	for plate: P.HeroPlate in _plates:
		var hero := plate.hero()
		plate.state = _t("rides") if hero.id >= 0 else _t("rests") if hero.rest > 0.0 else _t("ready")
		for n in plate.roads.size():
			var road: Button = plate.roads[n]
			var price := war.hero_price(me, hero)
			road.disabled = not p.alive or hero.id < 0 and (hero.rest > 0.0 or p.gold < price)
			road.tooltip_text = _t(ROAD_NAMES[n]) + ("  " + _t("%d gold") % price if hero.id < 0 and price > 0 else "")
			road.queue_redraw()
		plate.queue_redraw()
	for spell: P.Spell in [_storm, _mend]:
		spell.mana = p.mana
		spell.most = war.most_mana(me)
		spell.coming = 1.0 - p.mana_left / R.MANA_SECONDS
		spell.queue_redraw()
	_refresh_gifts()
	if _watched >= 0:
		var u := war.battle.unit(_watched)
		if u == null or u.dead:
			_watched = -1
			_hide_card()
		else: _show_fighter(u)

func _refresh_reserve() -> void:
	# Whoever was picked up may have gone meanwhile.
	if _held.has("from"):
		var who := war.stands_at(me, _held.from, _held.n)
		if who == null or who.line != int(_held.line): _held = {}
	var moving := not _held.is_empty() or _carrying
	for n in _waiting.size():
		var who := war.stands_at(me, R.IN_RESERVE, n)
		_waiting[n].show_place(profile, who, _rank_of(who) if who != null else 0, int(_held.get("from", -9)) == R.IN_RESERVE and int(_held.n) == n, moving)
	_sell.visible = _held.has("from") or _carrying
	if _held.has("from"): _sell.text = _t("Sell for %d gold") % war.sale_price(me, war.stands_at(me, _held.from, _held.n))

## ------------------------------------------------------------------ artifacts

func _refresh_gifts() -> void:
	var gifts := war.players[me].gifts
	var key := ",".join(gifts)
	if key == _gifts_key: return
	_gifts_key = key
	for child: Node in _gift_row.get_children(): child.queue_free()
	_gift_bar.visible = not gifts.is_empty() and war.players[me].alive
	if _mode == "gift": _disarm()
	if not _gift_bar.visible: return
	H.play_sound("Magic/Gift.wav")
	for n in gifts.size():
		var kind := gifts[n]
		var box := VBoxContainer.new()
		box.custom_minimum_size.x = 140
		box.add_theme_constant_override("separation", 2)
		_gift_row.add_child(box)
		var circle := H.ItemCircle.new()
		circle.custom_minimum_size = Vector2(58, 58)
		circle.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		circle.profile = profile
		circle.kind = kind
		circle.accent = H.cost_accent(ELAutochessArtifacts.tier(kind))
		circle.pressed.connect(func() -> void:
			_disarm()
			_mode = "gift"
			_mode_value = n
			circle.chosen = true
			circle.queue_redraw()
			_gift_text.text = _gift_help(kind)
			_say(_t("Now choose the place that carries it."), 8.0)
			_dirty = true)
		circle.mouse_entered.connect(func() -> void: _gift_text.text = _gift_help(kind))
		box.add_child(circle)
		var name := H.wrap(box, ELAutochessArtifacts.title(profile, kind), 13, circle.accent)
		name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_gift_text.text = _t("Choose one, then a place in a barracks: everyone it sends carries the artifact.")
	_layout.call_deferred()

func _gift_help(kind: String) -> String:
	var lines := PackedStringArray()
	for line: String in ELAutochessArtifacts.describe(kind): lines.append(_t(line))
	return " ".join(lines)

## ------------------------------------------------------------------ the card

func _hover_offer(slot: int) -> void:
	if not playing or _carrying: return
	var offer: P.WarOffer = _offers[slot] if slot >= 0 else null
	_hover_line = offer.line if offer != null else -1
	_dirty = true
	if offer != null and offer.line >= 0: _show_line(offer.line, offer.rank, "", false)
	elif _watched < 0: _hide_card()

func _hover_reserve(n: int) -> void:
	if not playing or _carrying: return
	var who := war.stands_at(me, R.IN_RESERVE, n) if n >= 0 else null
	_hover_line = who.line if who != null else -1
	_dirty = true
	if who != null: _show_line(who.line, _rank_of(who), who.item, false)
	elif _watched < 0: _hide_card()

func _hover_place(place: int, barracks: int, side: int) -> void:
	if not playing or _carrying or _panel.kind != "barracks": return
	var places := war.players[side].houses[barracks].places
	if place >= 0 and place < places.size():
		var row: ELThronesWar.Place = places[place]
		_show_line(row.line, R.rank_of(row.copies), row.item, false)
	elif _watched < 0: _hide_card()

## What a command of the chosen building does, costs and takes.
func _explain(row: Dictionary) -> void:
	if not playing or row.is_empty():
		_hide_card()
		return
	_watched = -1
	if not _open_card("command|" + str(row), String(row.title), H.GOLD): return
	for line: String in row.lines: H.wrap(_card_box, line, 14)
	if int(row.price) >= 0:
		_rule()
		var short := war.players[me].gold < int(row.price)
		H.label(_card_box, _t("%d gold") % int(row.price) + ("    %s %d %s" % [_t("Takes"), roundi(float(row.seconds)), _t("s")] if float(row.seconds) > 0.0 else ""), 16, H.SHORT if short else H.COIN)
	if not String(row.why).is_empty(): H.wrap(_card_box, String(row.why), 13, Color("e0a080"))

func _hide_card() -> void:
	_card.hide()
	_card_key = ""

func _code_name(code: String) -> String:
	if R.HEROES.has(code): return _hero_name(code)
	var building := ELThronesPanel.name_of(code)
	return _t(building) if not building.is_empty() else ELAutochessRules.title(profile, code)

func _open_card(key: String, title: String, accent: Color) -> bool:
	if key == _card_key: return false
	_card_key = key
	for child: Node in _card_box.get_children():
		_card_box.remove_child(child)
		child.queue_free()
	_card.edge = accent
	_card.queue_redraw()
	H.wrap(_card_box, title, 20, accent).add_theme_font_override("font", H.serif())
	_card.show()
	_layout_card.call_deferred()
	return true

func _rule() -> void:
	var line := ColorRect.new()
	line.color = Color(H.GOLD, 0.35)
	line.custom_minimum_size.y = 1
	_card_box.add_child(line)

## What a line of creatures is, with the values of all three forms.
func _show_line(line: int, rank: int, item: String, _keep: bool) -> void:
	if line < 0: return
	_watched = -1
	var code := ELAutochessRules.form(line, rank)
	var accent := H.line_accent(line)
	if not _open_card("line|%d|%d|%s" % [line, rank, item], ELAutochessRules.title(profile, code), accent): return
	_card_traits(line, rank, accent)
	var might := float(R.MIGHT[war.players[me].color]) if not ELAutochessRules.is_wall(line) else 1.0
	var forms: Array = []
	for star in 3: forms.append(ELAutochessRules.stats(profile, ELAutochessRules.form(line, star), ELAutochessRules.tier(line), star, line))
	_series("Health", forms.map(func(v: Dictionary) -> String: return str(ceili(float(v.health) * might * R.HEALTH))), rank)
	_series("Attack", forms.map(func(v: Dictionary) -> String: return str(roundi(float(v.damage) * might))), rank)
	_series("Defense", forms.map(func(v: Dictionary) -> String: return str(roundi(float(v.defense)))), rank)
	_series("Attack every", forms.map(func(v: Dictionary) -> String: return "%.1f %s" % [float(v.interval), _t("s")]), rank)
	_card_abilities(code, line, forms[rank])
	if ELAutochessRules.is_wall(line): H.wrap(_card_box, _t("A wall stands guard before the barracks you give it to, and does not come again with the waves."), 13, H.MUTED)
	else: H.wrap(_card_box, _t("Every wave of its barracks brings one. Three of them make the second form, nine the third; every three more make it stronger."), 13, H.MUTED)
	if not item.is_empty(): _card_item(item)

func _card_traits(line: int, rank: int, accent: Color) -> void:
	var names := HFlowContainer.new()
	names.add_theme_constant_override("h_separation", 8)
	_card_box.add_child(names)
	var stars := H.Stars.new()
	stars.count = rank + 1
	stars.color = accent
	names.add_child(stars)
	for key: String in ELAutochessAlliances.traits(profile, line):
		var tag := HBoxContainer.new()
		tag.add_theme_constant_override("separation", 3)
		names.add_child(tag)
		var emblem := TextureRect.new()
		emblem.texture = ELAutochessAlliances.icon(profile, key)
		emblem.custom_minimum_size = Vector2(17, 17)
		emblem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		emblem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tag.add_child(emblem)
		H.label(tag, _t(String(ELAutochessAlliances.RULES[key].name)), 13, H.ALLIANCE[key])
	_rule()

func _card_abilities(code: String, line: int, values: Dictionary) -> void:
	var flags: Array[String] = []
	for flag: String in values.flags: flags.append(flag)
	flags.erase("Regen")
	if int(values.regen) > 0 and not flags.has("Regeneration"): flags.append("Regeneration")
	if String((values.ability as Dictionary).get("kind", "")) in ["poison", "venom"]: flags.erase("Destroy")
	if not ELAutochessRules.is_wall(line): flags.erase("NoAttack")
	for flag in flags:
		var help := String(ELAutochessScreen.FLAG_HELP.get(flag, ""))
		H.wrap(_card_box, _t(ELAutochessScreen._flag_name(flag)) + (" (%s)" % _t(help) if not help.is_empty() else ""), 13, H.GOLD)
	var ability := ELAutochessAbilities.describe(code, float(values.ability_power))
	var rule: Dictionary = values.ability
	if String(rule.get("kind", "")) == "fatalist": ability = _t("Fatalist: falls after %d s of fighting creatures in which none wounds it.") % roundi(float(rule.get("patience", rule.get("seconds", 0.0))))
	if not ability.is_empty(): H.wrap(_card_box, _t(ability), 13)

func _card_item(item: String) -> void:
	_rule()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_card_box.add_child(row)
	var icon := TextureRect.new()
	icon.texture = ELAutochessArtifacts.sized_icon(profile, item, ceili(34 * ui_scale))
	icon.custom_minimum_size = Vector2(34, 34)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(icon)
	H.wrap(row, ELAutochessArtifacts.title(profile, item), 14, H.GOLD).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	H.wrap(_card_box, _gift_help(item), 13)

func _series(caption: String, parts: Array, rank: int) -> void:
	var marked := PackedStringArray()
	for index in parts.size(): marked.append(("[b][color=#f2d58f]%s[/color][/b]" if index == rank else "%s") % String(parts[index]))
	_line(caption, " / ".join(marked))

func _line(caption: String, value: String) -> RichTextLabel:
	var text := RichTextLabel.new()
	text.bbcode_enabled = true
	text.fit_content = true
	text.scroll_active = false
	text.autowrap_mode = TextServer.AUTOWRAP_OFF
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.add_theme_font_size_override("normal_font_size", 14)
	text.add_theme_font_size_override("bold_font_size", 14)
	text.add_theme_color_override("default_color", H.PAPER)
	text.add_theme_color_override("font_outline_color", Color("161616"))
	text.add_theme_constant_override("outline_size", 3)
	text.text = "[color=#b7c0bd]%s[/color]  %s" % [_t(caption), value]
	_card_box.add_child(text)
	return text

## Somebody on the field, as it stands now.
func _show_fighter(u: ELAutochessBattle.Fighter) -> void:
	var tint := ELThronesView.tint_of(war, u.team)
	var fresh := _open_card("unit|%d|%d" % [u.id, u.rank], _code_name(u.code), tint)
	if fresh:
		H.label(_card_box, _name_of(u.team), 13, tint)
		if u.family >= 0: _card_traits(u.family, u.rank, H.line_accent(u.family))
		else: _rule()
		for caption: String in ["Health", "Attack", "Defense", "Attack every"]:
			var text := _line(caption, "")
			text.name = "Now" + caption.replace(" ", "")
		if R.HEROES.has(u.code): H.wrap(_card_box, _ability_text(u.code), 13)
		elif not u.building:
			var line := u.family
			_card_abilities(u.code, line, {"flags": u.flags, "regen": 0, "ability": u.ability, "ability_power": u.ability_power})
		var uid := war.players[u.team].houses if u.team < R.SIDES else []
		for house: ELThronesWar.House in uid:
			for place: ELThronesWar.Place in house.places:
				if u.family >= 0 and place.line == u.family and not place.item.is_empty() and u.gear.size() > 0 and _card_box.find_child("Item", false, false) == null and String(u.item) == place.item:
					_card_item(place.item)
					_card_box.get_child(-1).name = "Item"
	var values := {"Health": "%d / %d" % [ceili(u.hp), ceili(u.max_hp)], "Attack": str(roundi(u.damage)), "Defense": str(roundi(u.defense)), "Attack every": "%.1f %s" % [u.interval, _t("s")]}
	for caption: String in values:
		var text := _card_box.get_node_or_null("Now" + caption.replace(" ", "")) as RichTextLabel
		if text == null: continue
		text.text = "[color=#b7c0bd]%s[/color]  %s" % [_t(caption), values[caption]]
		if caption in ["Attack", "Attack every"]: text.visible = u.damage > 0.0

## ------------------------------------------------------------------ windows

## A button as high as the texts on it need, and the window with it.
func _fit_card(card: Button, content: Control, least: float) -> void:
	var fit := func() -> void:
		var tall := maxf(least, content.get_combined_minimum_size().y + 22.0)
		if is_equal_approx(tall, card.custom_minimum_size.y): return
		card.custom_minimum_size.y = tall
		_layout.call_deferred()
	content.minimum_size_changed.connect(fit)
	content.resized.connect(fit)

func _open_modal(title: String, kind: String, width := 360.0, locked := false) -> void:
	for child: Node in _modal_box.get_children():
		_modal_box.remove_child(child)
		child.queue_free()
	_modal.set_meta("kind", kind)
	if locked: _modal.set_meta("locked", true)
	elif _modal.has_meta("locked"): _modal.remove_meta("locked")
	_modal_box.custom_minimum_size.x = width
	var heading := H.label(_modal_box, title, 28, H.GOLD, true)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_modal.show()
	_layout.call_deferred()

func _close_modal() -> void:
	_modal.hide()
	_modal.set_meta("kind", "")

func _toggle_menu() -> void:
	if _modal.visible: return
	_open_modal(_t("Menu"), "menu", 300.0)
	H.button(_modal_box, _t("Resume"), _close_modal, true)
	H.button(_modal_box, ELRemakeText.t("Options…", profile), func() -> void: options_requested.emit())
	if game.shared:
		H.button(_modal_box, _leave_text(), _leave)
		return
	H.button(_modal_box, _t("Leave (the game is saved)"), _leave)
	H.button(_modal_box, _t("Concede and end the game"), func() -> void:
		game.forget()
		_ended = true
		_leave())

## What leaving does to the others.
func _leave_text() -> String:
	if link == null or war.finished: return _t("Leave the war")
	return _t("Leave (ends the war for everybody)" if link.is_host else "Leave (the computer leads on)" if war.players[me].alive else "Leave the war")

## Put away from outside (Autochess itself is being closed).
func leave_quietly() -> void:
	if playing and game != null and not _ended: game.save()
	stop()
	hide()

func _leave() -> void:
	leave_quietly()
	left.emit()

## The start gifts: two of those open to the player's race.
func _show_boons() -> void:
	_open_modal(_t("Choose two gifts for this war"), "boons", 0.0, true)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	_modal_box.add_child(grid)
	var chosen: Array[String] = []
	var go := H.button(null, _t("Take them"), func() -> void:
		for key in chosen: _act("take_boon", [key])
		H.play_sound("Buttons/Accept.wav")
		_close_modal()
		_say(_t("Buy creatures above, drag them onto a barracks, and click your buildings to see what they can do."), 14.0), true)
	_gift_wait = H.label(null, "", 14, H.MUTED) if link != null else null
	go.custom_minimum_size = Vector2(220, 46)
	go.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	go.add_theme_font_override("font", H.serif())
	go.add_theme_font_size_override("font_size", 21)
	go.disabled = true
	var tint := ELThronesView.tint_of(war, me)
	for key: String in war.players[me].offered:
		var rule: Dictionary = R.BOONS[key]
		var accent := tint if rule.has("color") else Color("777257")
		var card := Button.new()
		card.toggle_mode = true
		card.focus_mode = Control.FOCUS_NONE
		card.custom_minimum_size = Vector2(262, 128)
		card.add_theme_stylebox_override("normal", H.style(Color("1b2224"), accent))
		card.add_theme_stylebox_override("hover", H.style(Color("2a3538"), H.GOLD))
		var on := H.style(Color("4a3f22"), H.GOLD)
		on.set_border_width_all(3)
		for state in ["pressed", "hover_pressed"]: card.add_theme_stylebox_override(state, on)
		card.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		grid.add_child(card)
		var row := HBoxContainer.new()
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row.offset_left = 11; row.offset_right = -11; row.offset_top = 11; row.offset_bottom = -9
		row.add_theme_constant_override("separation", 11)
		card.add_child(row)
		var icon := TextureRect.new()
		icon.texture = profile.card_icon(P.BOON_ICONS[key])
		icon.custom_minimum_size = Vector2(56, 56)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
		icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(icon)
		var texts := VBoxContainer.new()
		texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		texts.add_theme_constant_override("separation", 3)
		row.add_child(texts)
		_fit_card(card, row, 128.0)
		H.wrap(texts, _t(String(rule.name)), 17, tint.lightened(0.2) if rule.has("color") else H.GOLD).add_theme_font_override("font", H.serif())
		H.wrap(texts, _t(String(rule.help)), 13)
		for control: Control in card.find_children("*", "Control", true, false): control.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.toggled.connect(func(pressed: bool) -> void:
			H.play_sound(ELUiSounds.DEFAULT)
			if pressed: chosen.append(key)
			else: chosen.erase(key)
			if chosen.size() > R.BOONS_TAKEN:
				# The one taken first makes room.
				var first: String = chosen.pop_front()
				for other: Node in grid.get_children():
					if String(other.get_meta("key")) == first: (other as Button).set_pressed_no_signal(false)
			go.disabled = chosen.size() != R.BOONS_TAKEN)
		card.set_meta("key", key)
	_modal_box.add_child(go)
	if _gift_wait != null:
		_gift_wait.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_modal_box.add_child(_gift_wait)
var _gift_wait: Label

func _show_hire() -> void:
	_open_modal(_t("Choose a hero" if war.players[me].heroes.is_empty() else "Choose a second hero"), "hire", 0.0)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_modal_box.add_child(row)
	var p := war.players[me]
	var names := R.heroes_of(profile, p.color)
	# The one the player came with stands first.
	names.erase(p.leader)
	names.push_front(p.leader)
	for name: String in names:
		if p.heroes.any(func(h: ELThronesWar.Hero) -> bool: return h.name == name): continue
		var card := Button.new()
		card.focus_mode = Control.FOCUS_NONE
		card.custom_minimum_size = Vector2(230, 290)
		card.add_theme_stylebox_override("normal", H.style(Color("1b2224"), ELThronesView.tint_of(war, me)))
		card.add_theme_stylebox_override("hover", H.style(Color("2a3538"), H.GOLD))
		card.add_theme_stylebox_override("pressed", H.style(Color("504a35"), H.GOLD))
		card.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		card.pressed.connect(func() -> void:
			_close_modal()
			_act("hire", [name], "Buttons/ChooseHero.wav"))
		row.add_child(card)
		var box := VBoxContainer.new()
		box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		box.offset_left = 10; box.offset_right = -10; box.offset_top = 10; box.offset_bottom = -10
		card.add_child(box)
		var bust := ELAutochessBust.new()
		bust.custom_minimum_size = Vector2(200, 170)
		box.add_child(bust)
		bust.show_hero(profile, name)
		_fit_card(card, box, 290.0)
		H.wrap(box, _hero_name(name), 18, H.GOLD).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		H.wrap(box, _ability_text(name), 13).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		for control: Control in card.find_children("*", "Control", true, false): control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	H.button(_modal_box, _t("Cancel"), _close_modal).size_flags_horizontal = Control.SIZE_SHRINK_CENTER

func _lose() -> void:
	_out = true
	_disarm()
	game.forget()
	H.play_sound("Buttons/Retreat.wav")
	if not war.finished: _show_end(_t("Your castle has fallen"), true)

func _finish() -> void:
	_ended = true
	game.forget()
	var won := war.winner == me
	if won: H.play_sound("Buttons/Victory.wav")
	_show_end(_t("The island is yours") if won else _t("%s has won the war") % _name_of(war.winner), false)

func _show_end(title: String, can_watch: bool) -> void:
	_banner_left = 0.0
	_banner.hide()
	_open_modal(title, "end", 440.0, true)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 22)
	grid.add_theme_constant_override("v_separation", 6)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_modal_box.add_child(grid)
	for caption: String in ["", "Kills", "Gold", "Lost barracks", "Castle fell"]: H.label(grid, _t(caption) if not caption.is_empty() else "", 13, H.MUTED)
	for turn in R.SIDES:
		var index := (me + turn) % R.SIDES
		var p := war.players[index]
		H.label(grid, _name_of(index), 16, ELThronesView.tint_of(war, index).lightened(0.2))
		for value: String in [str(p.kills), str(int(p.earned)), str(p.lost), P.clock(p.fell_at) if p.fell_at >= 0.0 else "—"]: H.label(grid, value, 16).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	H.label(_modal_box, _t("The war lasted %s.") % P.clock(war.time), 14, H.MUTED).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if can_watch: H.button(_modal_box, _t("Watch the war go on"), _close_modal)
	H.button(_modal_box, _leave_text(), func() -> void:
		_ended = true
		_leave(), true)

## ------------------------------------------------------------------ overlay

func _draw_overlay() -> void:
	if not playing or view == null or war == null: return
	var font := get_theme_default_font()
	var s := ui_scale
	_draw_aim(s)
	var close := _zoom < 62.0
	for row: Dictionary in view.health_rows():
		if camera.is_position_behind(row.at): continue
		var at := camera.unproject_position(row.at)
		if at.x < -60 or at.y < -40 or at.x > size.x + 60 or at.y > size.y + 40: continue
		var share := float(row.hp) / maxf(1.0, float(row.max))
		var tint := ELThronesView.tint_of(war, int(row.team))
		if row.building:
			_draw_building(row, at, share, tint, s)
			continue
		if row.hero:
			var wide := 64.0 * s
			P.bar(overlay, Rect2(at - Vector2(wide * 0.5, 0), Vector2(wide, 6 * s)), share, tint)
			H.centered(overlay, font, _hero_name(String(row.code)), at - Vector2(0, 6 * s), roundi(14 * s), tint.lightened(0.4), 4)
			continue
		# From high up only the heroes and who is looked at; the rest is a crowd.
		if int(row.id) != _watched and not close: continue
		var wide := (34.0 if close else 24.0) * s
		P.bar(overlay, Rect2(at - Vector2(wide * 0.5, 0), Vector2(wide, (4.0 if close else 3.0) * s)), share, tint)
		if float(row.shield) > 0.0: overlay.draw_rect(Rect2(at - Vector2(wide * 0.5, 2 * s), Vector2(wide * clampf(float(row.shield) / maxf(1.0, float(row.max)), 0.0, 1.0), 2 * s)), Color(0.9, 0.93, 1.0))
		if _zoom < 48.0 and int(row.rank) > 0: H.draw_stars(overlay, at + Vector2(-(int(row.rank) + 1) * 4.6 * s - 1.0 * s, -10 * s), int(row.rank) + 1, H.cost_accent(int(row.tier)), s * 0.62)
	for barracks in R.BARRACKS:
		if war.players[me].alive and war.players[me].houses[barracks].id < 0: _draw_ruin(barracks, s)
	for number: Array in view.floating_numbers():
		if camera.is_position_behind(number[0]): continue
		var at := camera.unproject_position(number[0])
		var tint: Color = number[2]
		tint.a = float(number[3])
		var tall := roundi(17 * s)
		overlay.draw_string_outline(font, at + Vector2(-40, 0) * s, String(number[1]), HORIZONTAL_ALIGNMENT_CENTER, 80 * s, tall, 5, Color(0, 0, 0, tint.a))
		overlay.draw_string(font, at + Vector2(-40, 0) * s, String(number[1]), HORIZONTAL_ALIGNMENT_CENTER, 80 * s, tall, tint)
	for number: Array in view.golds:
		# Gold springs up over who fell, rises slowly and stays readable.
		var age := float(number[2]) / ELThronesView.GOLD_SECONDS
		var place: Vector3 = number[0] + Vector3(0, 1.5 * age, 0)
		if camera.is_position_behind(place): continue
		var at := camera.unproject_position(place)
		var clear := clampf((1.0 - age) * 3.0, 0.0, 1.0)
		var grown := roundi(20 * s * (1.0 + 0.4 * maxf(0.0, 1.0 - age * 9.0)))
		var wide := font.get_string_size(String(number[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, grown).x
		P.coin(overlay, at + Vector2(-wide * 0.5 - 2 * s, -grown * 0.36), 6.5 * s, true, clear)
		var start := at + Vector2(-wide * 0.5 + 7 * s, 0)
		overlay.draw_string_outline(font, start, String(number[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, grown, 6, Color(0.1, 0.07, 0.0, clear))
		overlay.draw_string(font, start, String(number[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, grown, Color(H.COIN, clear))
	if paused and not _modal.visible: H.centered(overlay, H.serif(), _t("Paused"), Vector2(size.x * 0.5, 270 * s), roundi(30 * s), H.PAPER, 8)

## Over a building: its health, always; what is being built there; and over a
## barracks the seconds until its next creatures, as in the original mode.
func _draw_building(row: Dictionary, at: Vector2, share: float, tint: Color, s: float) -> void:
	var font := get_theme_default_font()
	var k := s * lerpf(1.0, 0.62, clampf((_zoom - 50.0) / (FAR - 50.0), 0.0, 1.0))
	var known := ELThronesPanel.known(war, int(row.id))
	if known.is_empty(): return
	var wide := float({"castle": 150.0, "barracks": 104.0, "tower": 66.0}.get(row.code, 84.0)) * k
	var tall := (13.0 if row.code == "castle" else 10.0) * k
	var box := Rect2(at - Vector2(wide * 0.5, tall), Vector2(wide, tall))
	overlay.draw_rect(box.grow(2.5 * k), Color(0.02, 0.025, 0.025, 0.9))
	overlay.draw_rect(box.grow(2.5 * k), tint, false, maxf(1.0, 1.5 * k))
	overlay.draw_rect(Rect2(box.position, Vector2(wide * clampf(share, 0.0, 1.0), tall)), P.health_color(share))
	overlay.draw_rect(Rect2(box.position, Vector2(wide * clampf(share, 0.0, 1.0), tall * 0.3)), Color(1, 1, 1, 0.22))
	# A notch for every thousand.
	var most := float(row.max)
	for n in range(1, int(most / 1000.0) + 1):
		var x := box.position.x + wide * n * 1000.0 / most
		if x < box.end.x - 1.0: overlay.draw_line(Vector2(x, box.position.y), Vector2(x, box.position.y + tall * 0.55), Color(0, 0, 0, 0.55), 1.0)
	var mine := int(row.team) == me
	if row.code == "castle" or int(row.id) == view.chosen: H.centered(overlay, font, "%d" % ceili(float(row.hp)), Vector2(at.x, box.end.y - 1.0 * k), maxi(9, roundi((13 if row.code == "castle" else 11) * k)), H.PAPER, 4)
	var up := box.position.y - 7.0 * k
	var work: ELThronesWar.Work = null
	if int(row.team) < R.SIDES:
		var p := war.players[row.team]
		match String(row.code):
			"castle": if not p.queue.is_empty(): work = p.queue[0]
			"barracks": work = p.houses[known[2]].work
			"tower": work = p.houses[known[2]].tower_work
	if work != null and mine:
		P.bar(overlay, Rect2(box.position.x, box.end.y + 5.0 * k, wide, 5.0 * k), 1.0 - work.left / work.total, H.ETHER)
	if row.code != "barracks": return
	var house := war.players[row.team].houses[known[2]]
	_draw_count(house.send_left, Vector2(at.x, up), (30 if mine else 24) * k)
	if not mine: return
	# Its key, and while somebody is being placed, whether they fit in here.
	var spot := Vector2(box.position.x - 14.0 * k, box.position.y + tall * 0.5)
	overlay.draw_circle(spot, 10.0 * k, Color(0.04, 0.05, 0.05, 0.9))
	overlay.draw_arc(spot, 10.0 * k, 0, TAU, 24, H.GOLD, 1.0, true)
	H.centered(overlay, font, "ZXC"[known[2]], spot + Vector2(0, 4.5 * k), roundi(13 * k), H.PAPER, 2)
	if _held.is_empty() and not _carrying: return
	var line := int((_cargo if _carrying else _held).get("line", -1))
	var joins := house.places.any(func(place: ELThronesWar.Place) -> bool: return place.line == line)
	var beat := 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.007)
	var ink := H.ACCENT if joins else H.GOLD if house.places.size() < house.room or ELAutochessRules.is_wall(line) else H.MUTED
	var tip := Vector2(at.x, up - 34.0 * k)
	overlay.draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-15, -19) * k, tip + Vector2(15, -19) * k]), Color(ink, beat))

## The clock grows to the left when the time of day stands in it too.
func _place_clock() -> void:
	_clock.size = Vector2(maxf(128.0, _clock.get_combined_minimum_size().x), 44)
	_clock.position = Vector2(_speed_button.position.x - 4.0 - _clock.size.x, 12)

func _draw_count(seconds: float, at: Vector2, tall: float) -> void:
	H.centered(overlay, H.serif(), str(ceili(seconds)), at, maxi(17, roundi(tall)), Color("ffd84a"), 6)

## A barracks of the player's in ruins still sends somebody; it can rise again.
func _draw_ruin(barracks: int, s: float) -> void:
	var spot := view.world(_at(R.house_point(me, barracks))) + Vector3(0, 2.5, 0)
	if camera.is_position_behind(spot): return
	var at := camera.unproject_position(spot)
	var house := war.players[me].houses[barracks]
	H.centered(overlay, get_theme_default_font(), _t("In ruins") + " (%s)" % "ZXC"[barracks], at, roundi(14 * s), Color("ff9a80"), 5)
	_draw_count(house.send_left, at - Vector2(0, 17 * s), 24 * s)
	if house.work != null: P.bar(overlay, Rect2(at.x - 50 * s, at.y + 6 * s, 100 * s, 5 * s), 1.0 - house.work.left / house.work.total, H.ETHER)

## The storm's reach on the ground while the player aims it.
func _draw_aim(s: float) -> void:
	if _mode != "storm": return
	var middle := view.ground_point(camera, get_viewport().get_mouse_position())
	if middle == Vector2.INF: return
	middle = view.land.back(middle)
	var able := war._mine_near(me, middle.x, middle.y)
	var points := PackedVector2Array()
	for n in 49:
		var at := view.world(middle + Vector2.from_angle(TAU * n / 48.0) * float(R.STORM.radius))
		if camera.is_position_behind(at): return
		points.append(camera.unproject_position(at))
	var ink := H.ETHER if able else Color("d8574b")
	overlay.draw_colored_polygon(points.slice(0, 48), Color(ink, 0.16))
	overlay.draw_polyline(points, Color(ink, 0.9), 2.5 * s, true)
