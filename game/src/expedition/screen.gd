class_name ELExpeditionScreen
extends ELExpeditionPresenter
## The Expedition's front: a road across the act's painting with the hero's
## spellbook lying in front of it. Three places never move. The stage (left)
## holds the road or whatever is on offer; a click there only selects. The
## inspector (right) reads the selection out in full and holds the one button
## that commits it. The dock (bottom) is what the hero carries, and every
## change to the book is made by picking a page on it.
## The run owns all rules and saves; this screen shows its phase and reports
## the player's intent.

signal started(preset: String, seed: int, difficulty: String)
signal resumed
signal node_chosen(id: String)
signal choice_made(id: String)
signal save_retried
signal retried
signal daily_started(date: String)
signal left
## One step back from a journey: its start page, where it can be resumed.
signal set_aside

## What each service does to a page, as its emblem.
const PAGE_SIGNS := {"remove": "remove", "shop_remove": "remove", "purge": "remove", "echo": "copy", "craft_select": "rewrite", "cut_page": "remove", "engrave": "rewrite", "champion": "level",
	"opening_select": "rehearse", "prepare_opening": "rehearse", "suppress_opening": "rehearse", "reroll_reward": "search"}
## Choices that act on one page of the hero's book: the page is picked there.
const PAGE_CHOICES := ["replace", "remove", "shop_remove", "purge", "echo", "craft_select", "swap_with", "opening_spell", "engrave", "champion", "cut_page", "seek"]
## Of those, the ones that concern no second spell.
const ONE_PAGE := ["remove", "shop_remove", "purge", "echo", "craft_select", "opening_spell", "engrave", "champion", "cut_page", "seek"]
## Offers shown as tall cards; everything else is a row.
const CARD_CHOICES := ["card", "buy_card", "library_card", "craft", "keystone", "refocus", "folio"]

## The colour of inscriptions and of all they write on a page.
const INSCRIBED := Color("f0a3cf")
## Where a page of another hero's magic comes from, and what it suits.
const KINDRED := Color("9fd6a8")
const SHARD := Color("8fe0ff")

var _kit: ELMenuKit
var _paint: Control
var _bar: Control
var _stage: Control
var _info: PanelContainer
var _info_rows: VBoxContainer
var _info_actions: BoxContainer
var _dock: ELExpeditionDock
var _road: ELExpeditionRoad
var _dialog: ColorRect
var _notice: PanelContainer
var _notice_time := 0.0
var _save_error := ""
var _compact := false
var _stage_rect := Rect2()
var _info_rect := Rect2()
## What the stage shows over the run's own phase: "" (the phase), "book",
## "guardian", "opponent" or "journey"; before a journey "daily", "history",
## "board" or "rivals".
var _view := ""
var _view_act := 0
var _view_room := ""
var _view_variant := ""
var _day := {}
var _past: Array = []
var _past_at := 0
var _tab := "spells"
## The page service opened from a row ("" for none): one of PAGE_CHOICES.
var _group := ""
## The selection: {} or {"kind": "choice" | "room" | "page" | "gear" | "foe_page" | "duel", "id": …}.
var _selected := {}
var _offers := {}
var _place := {}
## The inspector shows what the pointer is over, not what is chosen.
var _glancing := false
var _starters: Array[Dictionary] = []
var _starter := 0
## The picked hero's books, the first one and those they can open.
var _hero_books: Array[Dictionary] = []
var _book := 0
var _difficulty := "standard"
## The player picked it; until then it follows what the hero has already won.
var _difficulty_chosen := false
var _records := {}
## Other players' heroes; null where there is no server to ask.
var rivals: ELExpeditionRivals:
	set(value):
		rivals = value
		if value != null: value.changed.connect(func(): if visible and run == null and _view in ["", "rivals", "board", "daily"]: _refresh())
## The scoreboard shown: "today", "roads" or the player's own "days".
var _board := "today"
var _music: AudioStreamPlayer
var _track := ""
## Where each track stopped when a duel began.
var _track_at := {}
var _wanted_name := ""
var _seed := ""
var _return_focus := {}
## Where a dragged offer was dropped, until its placement is on the stage.
var _wish := {}
var _shown_room := ""
## Whether the player last used the keyboard: the focus ring shows only then,
## so that the first offer never looks chosen to someone with a mouse.
var _keyed := false

func build(data: ELProfile) -> void:
	profile = data
	ELUiSounds.cover(self, data)
	_russian = ELRemakeText.language(profile) == "ru"
	mouse_filter = Control.MOUSE_FILTER_STOP
	_kit = ELMenuKit.for_profile(profile)
	var kit_look: Theme = _kit.theme() if _kit != null else null
	if kit_look == null: _kit = null
	var look := Theme.new()
	if kit_look != null: look.merge_with(kit_look)
	var body := SystemFont.new()
	body.font_names = PackedStringArray(["Arial", "Liberation Sans", "Arimo", "DejaVu Sans"])
	body.multichannel_signed_distance_field = true
	look.default_font = body
	look.default_font_size = 16
	look.set_color("font_color", "Label", ELExpeditionLook.INK)
	look.set_color("font_color", "Button", ELExpeditionLook.INK)
	look.set_color("font_focus_color", "Button", Color("fff4d6"))
	theme = look
	# The emblems and drawings are much larger than most places they stand in.
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var ground := ColorRect.new()
	ground.color = Color("0e0d0b")
	ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ground)
	ground.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_paint = Painting.new()
	add_child(_paint)
	_paint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_road = ELExpeditionRoad.new()
	_road.name = "Road"
	_road.picked.connect(_pick_room)
	add_child(_road)
	_stage = Control.new()
	_stage.name = "Stage"
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)
	_dock = ELExpeditionDock.new()
	_dock.name = "Dock"
	_dock.profile = profile
	_dock.russian = _russian
	_dock.page_picked.connect(_pick_page)
	_dock.reserve_picked.connect(_pick_reserve)
	_dock.gear_picked.connect(func(kind: String, id: String): _select({"kind": "gear", "gear": kind, "id": id}))
	_dock.gear_pointed.connect(func(kind: String, id: String, here: bool): _light({"kind": "gear", "gear": kind, "id": id} if here else _selected))
	_dock.dropped.connect(_drop)
	_dock.book_opened.connect(func(): _show_book(_view != "book"))
	add_child(_dock)
	_info = PanelContainer.new()
	_info.name = "Inspector"
	add_child(_info)
	_bar = Control.new()
	_bar.name = "TopBar"
	add_child(_bar)
	_notice = PanelContainer.new()
	_notice.name = "Notice"
	_notice.add_theme_stylebox_override("panel", ELExpeditionLook.plate(Color("3a1712f4"), Color("c86f56"), 14))
	_notice.hide()
	add_child(_notice)
	var words := ELExpeditionKeywords.new()
	words.name = "Keywords"
	words.profile = profile
	add_child(words)
	_dialog = ColorRect.new()
	_dialog.name = "Dialog"
	_dialog.color = Color(0, 0, 0, 0.66)
	_dialog.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_dialog)
	_dialog.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dialog.hide()
	_starters = ELExpeditionRun.starters(profile)
	_find_books()
	_music = AudioStreamPlayer.new()
	_music.name = "ExpeditionMusic"
	add_child(_music)
	apply_volumes({})
	visibility_changed.connect(_sync_music)
	get_viewport().size_changed.connect(_fit)
	resized.connect(_resized)
	_fit()
	show_run(null)

func apply_volumes(values: Dictionary) -> void:
	_music.volume_db = linear_to_db(maxf(0.0001, ELAudio.option_gain(float(values.get("music", 0.8)), profile.id))) - 6.0

## The road has the adventure map's music: that of the hero's people, in the
## last act the Pale's and beyond the Portal Diamanda's. The start page has the
## menu's.
func _track_wanted() -> String:
	if run == null: return "interface"
	if run.act > ELExpeditionRun.ACTS: return "ad_Diamanda"
	if run.act == ELExpeditionRun.ACTS: return "ad_Colorless"
	return "ad_%s01" % str(run.preset.get("faction", "Blue"))

func _sync_music() -> void:
	if _music == null: return
	var wanted := _track_wanted() if is_visible_in_tree() else ""
	if wanted == _track: return
	if _music.playing: _track_at[_track] = _music.get_playback_position()
	_music.stop()
	_track = wanted
	if wanted.is_empty(): return
	var path := profile.file("Resources/Music/" + wanted + ".mp3")
	if path.is_empty(): path = profile.file("Resources/Music/interface.mp3")
	var stream := AudioStreamMP3.load_from_file(path) if not path.is_empty() else null
	if stream == null: return
	stream.loop = true
	_music.stream = stream
	_music.play(float(_track_at.get(wanted, 0.0)))

## The screen is laid out for 1280 x 720 (1024 x 768 on a squarer window) and
## scaled up from there, so text and targets keep their size on the screen.
func _fit() -> void:
	var space := get_viewport_rect().size
	_compact = space.x / maxf(1.0, space.y) < 1.5
	var factor := minf(space.x / (1024.0 if _compact else 1280.0), space.y / (768.0 if _compact else 720.0))
	scale = Vector2.ONE * maxf(0.05, factor)
	position = Vector2.ZERO
	var wanted := space / scale
	if size.is_equal_approx(wanted): _resized()
	else: size = wanted

func _resized() -> void:
	if _dialog == null or _bar == null: return
	var dock_height := 152.0 if _compact else 146.0
	var dock_top := size.y - dock_height
	if _compact:
		_info_rect = Rect2(12, dock_top - 170, size.x - 24, 162)
		_stage_rect = Rect2(12, 62, size.x - 24, _info_rect.position.y - 70)
	else:
		_info_rect = Rect2(size.x - 360, 64, 344, dock_top - 72)
		_stage_rect = Rect2(16, 64, size.x - 392, dock_top - 72)
	_bar.position = Vector2.ZERO
	_bar.size = Vector2(size.x, 56)
	_dock.compact = _compact
	_dock.position = Vector2(0, dock_top)
	_dock.size = Vector2(size.x, dock_height)
	_info.position = _info_rect.position
	_info.size = _info_rect.size
	_stage.position = _stage_rect.position
	_stage.size = _stage_rect.size
	_road.position = Vector2.ZERO
	_road.size = Vector2(size.x, _stage_rect.end.y)
	_refresh()

func show_run(active: ELExpeditionRun, save_error := "") -> void:
	var room := "" if active == null else "%d:%d:%s" % [active.get_instance_id(), active.act, active.current]
	var kept := _selected if room == _shown_room and active == run else {}
	if active != run or room != _shown_room: _return_focus = {}
	_shown_room = room
	run = active
	_sync_music()
	_save_error = save_error
	_view = ""
	_group = ""
	_selected = {}
	_dialog.hide()
	_notice.hide()
	# A shop or camp stays open after a purchase: keep reading what was bought.
	if run != null and save_error.is_empty() and str(kept.get("kind", "")) == "choice" and run.phase in ["shop", "haven", "rest"] \
		and not _option(str(kept.id)).is_empty() and _groups().is_empty() and str(kept.id).get_slice(":", 0) not in PAGE_CHOICES: _selected = kept
	_refresh()
	if run != null and not run.pending_card.is_empty(): _grant_wish()
	else: _wish = {}

func message(text: String) -> void:
	if text.is_empty(): return
	var line := ELRemakeText.t(text, profile)
	var within := _dialog.find_child("ReplacementError", true, false) as Label
	if _dialog.visible and within != null:
		within.text = line
		within.show()
		return
	for child: Node in _notice.get_children(): child.queue_free()
	var words := ELExpeditionLook.label(line, 17, Color("ffd9c8"))
	words.custom_minimum_size.x = _stage_rect.size.x * 0.7
	_notice.add_child(words)
	_notice.show()
	_notice.reset_size()
	_notice.position = Vector2(_stage_rect.position.x + (_stage_rect.size.x - _notice.get_combined_minimum_size().x) * 0.5, _stage_rect.position.y + 44)
	_notice_time = 7.0

func _process(delta: float) -> void:
	if _notice_time <= 0.0: return
	_notice_time -= delta
	if _notice_time <= 0.0: _notice.hide()

func finding(text: String) -> bool: return _spoken().contains(text)

## Everything the screen says at the moment, for checks and screen readers.
func _spoken() -> String:
	var lines: PackedStringArray = []
	for node: Node in find_children("*", "Control", true, false):
		var control := node as Control
		if not control.is_visible_in_tree(): continue
		if control is Label or control is Button or control is LinkButton: lines.append(str(control.get("text")))
		if control is ELExpeditionOffer: lines.append(control.accessibility_name + "\n" + control.accessibility_description)
		elif control.has_method("spoken"): lines.append(control.call("spoken"))
	return "\n".join(lines)

func _choice_pending() -> bool:
	return run != null and run.phase in ["event", "rest", "reward", "boon", "relic_reward", "treasure", "shop", "haven", "discipline", "folio", "keystone_reward", "elite_gate", "fallen", "adviser", "portal"]

func _option(id: String) -> Dictionary:
	if run == null: return {}
	for option: Dictionary in run.choices():
		if str(option.id) == id: return option
	return {}

func _pending() -> bool:
	return run != null and (not run.pending_card.is_empty() or not run.pending_relic.is_empty() or run.pending_reserve >= 0 or not run.pending_craft.is_empty() or run.opening_selecting or not run.pending_engraving.is_empty() or run.champion_selecting)

## The page choices open now: the run's own pending one, or the service the
## player opened from a row.
func _groups() -> Array[String]:
	if run == null: return []
	if not run.pending_card.is_empty(): return ["replace"]
	if run.pending_reserve >= 0: return ["swap_with"]
	if run.opening_selecting: return ["opening_spell"]
	if not run.pending_engraving.is_empty(): return ["engrave"]
	if run.champion_selecting: return ["champion"]
	var opened: Array[String] = []
	if not _group.is_empty(): opened.append(_group)
	return opened

# --- Selection ---------------------------------------------------------------

func _select(what: Dictionary) -> void:
	_selected = what
	var focus := _focus_name()
	_mark_selected()
	_draw_info()
	_draw_dock()
	# The dock is built anew: the page just pressed keeps the focus.
	if _focus_name().is_empty(): _focus_named(focus)
	if not _place.is_empty(): _fill_placement()

func _mark_selected() -> void:
	for id: String in _offers:
		if is_instance_valid(_offers[id]): _offers[id].picked = str(_selected.get("kind", "")) == "choice" and str(_selected.id) == id
	if _road.visible: _road.select(str(_selected.get("id", "")) if str(_selected.get("kind", "")) == "room" else "")

func _pick_room(id: String) -> void:
	if str(_selected.get("id", "")) != id: _select({"kind": "room", "id": id})
	_focus_commit()

func _pick_offer(id: String) -> void:
	var again := str(_selected.get("kind", "")) == "choice" and str(_selected.id) == id
	if not again: _select({"kind": "choice", "id": id})
	_focus_commit()

## After a choice from the keyboard or a gamepad the next press commits.
func _focus_commit() -> void:
	if not _keyed: return
	var button := _commit_button()
	if button != null and not button.disabled: button.grab_focus()

func _commit_button() -> Button: return _info.find_child("Commit", true, false) as Button

## The choice this page would make even where it is closed, to say why.
func _closed_page_option(card: String) -> Dictionary:
	if _groups().is_empty() or not _view.is_empty(): return {}
	for option: Dictionary in run.choices():
		if str(option.id).get_slice(":", 0) == _groups()[0] and bool(option.get("disabled", false)) and str(option.get("card", "")) == card: return option
	return {}

func _page_options() -> Dictionary:
	var result := {}
	var groups := _groups()
	if groups.is_empty() or not _view.is_empty(): return result
	var options := run.choices()
	for index in run.deck.size():
		for option: Dictionary in options:
			if str(option.id).get_slice(":", 0) != groups[0] or bool(option.get("disabled", false)): continue
			if str(option.id) == "%s:%d" % [groups[0], index]:
				result[index] = option
				break
			if str(option.get("card", "")) == run.deck[index]: result[index] = option
	return result

func _reserve_options() -> Dictionary:
	var result := {}
	if run == null or not _view.is_empty(): return result
	for option: Dictionary in run.choices():
		if str(option.get("storage", "")) == "reserve_replace": result[int(option.reserve_index)] = option
	return result

func _pick_page(index: int, card: String) -> void:
	var option: Dictionary = _page_options().get(index, {})
	if option.is_empty() and run != null: option = _closed_page_option(card)
	if option.is_empty(): _select({"kind": "page", "id": card, "index": index})
	else: _select({"kind": "choice", "id": str(option.id), "index": index})
	if not option.is_empty(): _focus_commit()

## An offer let go over the book: it is taken up, and the socket it fell on is
## chosen for it. The button still has the last word.
func _drop(cargo: String, area: String, index: int) -> void:
	_wish = {"area": area, "index": index}
	if cargo == "placed": _grant_wish()
	else: choice_made.emit(cargo)

func _grant_wish() -> void:
	if _wish.is_empty(): return
	var wish := _wish
	_wish = {}
	var id := ""
	if wish.area == "page": id = "add" if int(wish.index) < 0 else "replace:%d" % int(wish.index)
	else: id = "reserve_add" if int(wish.index) < 0 else "reserve_replace:%d" % int(wish.index)
	if int(wish.index) >= 0 and wish.area == "page" and _page_options().has(int(wish.index)): id = str(_page_options()[int(wish.index)].id)
	if not _option(id).is_empty(): _select({"kind": "choice", "id": id, "index" if wish.area == "page" else "reserve": int(wish.index)})

func _pick_reserve(index: int, card: String) -> void:
	var option: Dictionary = _reserve_options().get(index, {})
	if option.is_empty() and _groups().is_empty() and _view.is_empty() and run != null:
		option = _option("swap_select:%d" % index)
	if option.is_empty(): _select({"kind": "page", "id": card, "reserve": index})
	else: _select({"kind": "choice", "id": str(option.id), "reserve": index})
	if not option.is_empty(): _focus_commit()

func _commit() -> void:
	if not _save_error.is_empty(): return
	match str(_selected.get("kind", "")):
		"room":
			if run != null and str(_selected.id) in run.available(): node_chosen.emit(str(_selected.id))
		"choice":
			var option := _option(str(_selected.id))
			if not option.is_empty() and not bool(option.get("disabled", false)): choice_made.emit(str(option.id))

# --- Refresh -----------------------------------------------------------------

func _focus_name() -> String:
	var focused := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	return str(focused.name) if focused != null and is_ancestor_of(focused) else ""

func _refresh() -> void:
	if _dock == null or not is_inside_tree(): return
	var focus := _focus_name()
	_offers.clear()
	_place = {}
	for child: Node in _stage.get_children():
		_stage.remove_child(child)
		child.queue_free()
	var act := 1 if run == null else run.act
	var on_road := run != null and _save_error.is_empty() and (_view == "journey" or (_view.is_empty() and run.phase in ["map", "battle"]))
	_paint.texture = load(ELExpeditionRoad.painting(act)[0])
	_paint.place = ELExpeditionRoad.painting_rect(act, size, _compact)
	_paint.shade = 0.18 if on_road else 0.66
	# Beyond the Portal the same land lies under a colder light.
	_paint.modulate = Color(0.62, 0.78, 1.0) if act > ELExpeditionRun.ACTS else Color.WHITE
	_paint.queue_redraw()
	_road.visible = on_road
	if on_road:
		if _view.is_empty() and (_selected.is_empty() or (str(_selected.get("kind", "")) == "room" and not _known_room(str(_selected.id)))):
			var open := run.available()
			var first := run.current if run.phase == "battle" else ("" if open.is_empty() else open[0])
			_selected = {"kind": "room", "id": first} if not first.is_empty() else {}
		var gate: Vector2 = ELExpeditionRoad.painting(act)[1]
		var spot: Vector2 = _paint.place.position + _paint.place.size * gate
		_road.show_run(profile, run, _russian, run.upcoming(), str(_selected.get("id", "")) if str(_selected.get("kind", "")) == "room" else "", spot + Vector2(0, 58))
	_draw_bar()
	if not _save_error.is_empty(): _stage_save()
	elif _unnamed(): _stage_name()
	elif run == null:
		match _view:
			"daily": _stage_daily()
			"history": _stage_history()
			"rivals": _stage_rivals()
			"board": _stage_board()
			_: _stage_start()
	else:
		match _view:
			"book": _stage_book()
			"guardian", "opponent": _stage_opponent()
			"journey": _stage_journey()
			_:
				if run.finished(): _stage_result()
				elif on_road: _stage_road()
				elif not _groups().is_empty(): _stage_placement()
				elif run.phase == "elite_gate": _stage_gate()
				elif run.phase == "fallen": _stage_fallen()
				elif run.phase == "adviser": _stage_adviser()
				else: _stage_offers()
	_mark_selected()
	_draw_dock()
	_draw_info()
	_focus(focus)

func _known_room(id: String) -> bool:
	if id in run.available() or (run.phase == "battle" and id == run.current): return true
	var last: Array = run.route().back() if not run.route().is_empty() else []
	return not last.is_empty() and str(last[0].id) == id

## Keeps keyboard focus where it was, else puts it on the first thing to do.
func _focus(name_before: String) -> void:
	if _dialog.visible or not is_visible_in_tree(): return
	var names := [name_before, str(_return_focus.get(_view + "/" + _group, ""))]
	if str(_selected.get("kind", "")) == "room": names.append("Room_" + str(_selected.id))
	for wanted: String in names:
		if wanted.is_empty() or wanted in ["Commit", "Exit"]: continue
		var control := find_child(wanted, true, false) as Control
		if control != null and control.is_visible_in_tree() and control.focus_mode == Control.FOCUS_ALL and not control.is_queued_for_deletion():
			control.grab_focus(not _keyed)
			return
	for control: Node in _stage.find_children("*", "BaseButton", true, false):
		var button := control as BaseButton
		if button.name == &"Exit" or button.disabled or button.focus_mode != Control.FOCUS_ALL or not button.is_visible_in_tree(): continue
		button.grab_focus(not _keyed)
		return
	var pages := _dock.find_children("Page_*", "", true, false)
	if not _groups().is_empty():
		for page: Node in pages:
			if page.inviting:
				page.grab_focus(not _keyed)
				return
	for wanted: String in ["RetrySave", "Exit", "Commit", "OpenBook"] if _save_error.is_empty() else ["RetrySave"]:
		var button := find_child(wanted, true, false) as Button
		if button != null and button.is_visible_in_tree() and not button.disabled:
			button.grab_focus(not _keyed)
			return

func _open_view(view: String) -> void:
	_return_focus[_view + "/" + _group] = _focus_name()
	_return_focus["road"] = _selected if _view == "journey" else {}
	if _view.is_empty(): _return_focus["selected"] = _selected
	_view = view
	_selected = {}

func _close_view() -> void:
	_view_room = ""
	_view_variant = ""
	var road: Dictionary = _return_focus.get("road", {})
	_return_focus["road"] = {}
	if not road.is_empty():
		_view = "journey"
		_selected = road
		_refresh()
		return
	_view = ""
	_selected = _return_focus.get("selected", {})
	_refresh()
	_focus_named(str(_return_focus.get("/" + _group, "")))

func _focus_named(wanted: String) -> void:
	var control := find_child(wanted, true, false) as Control if not wanted.is_empty() else null
	if control != null and control.is_visible_in_tree() and control.focus_mode == Control.FOCUS_ALL: control.grab_focus(not _keyed)

func _show_book(enabled: bool, tab := "spells") -> void:
	if run == null: return
	if not enabled:
		if _view == "book": _close_view()
		return
	if _view != "book": _open_view("book")
	_tab = tab
	_refresh()

func _show_guardian(act: int) -> void:
	if act == 0:
		_close_view()
		return
	if _view != "guardian": _open_view("guardian")
	_view_act = act
	_selected = {}
	_refresh()

func _show_opponent(id: String, variant := "") -> void:
	if id.is_empty():
		_close_view()
		return
	_open_view("opponent")
	_view_room = id
	_view_variant = variant
	_refresh()

func _show_journey(enabled: bool) -> void:
	if not enabled:
		_close_view()
		return
	if _view == "journey": return
	if not _view.is_empty(): _close_view()
	_open_view("journey")
	_refresh()

func _open_group(kind: String) -> void:
	_return_focus["/"] = _focus_name()
	_group = kind
	_selected = {}
	_refresh()

func _close_group() -> void:
	var was := _group
	_group = ""
	_selected = {}
	_refresh()
	_focus_named("Group_" + was)

func _input(event: InputEvent) -> void:
	if event is InputEventKey or event is InputEventJoypadButton: _keyed = true
	elif event is InputEventMouse or event is InputEventScreenTouch: _keyed = false

func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or ELWikiScreen.is_open() or not (event is InputEventKey) or not event.pressed or event.echo or event.keycode != KEY_ESCAPE: return
	get_viewport().set_input_as_handled()
	if _dialog.visible:
		var cancel := _dialog.find_child("DialogCancel", true, false) as Button
		if cancel != null: cancel.pressed.emit()
	elif not _save_error.is_empty(): left.emit()
	elif not _view.is_empty(): _close_view()
	elif not _group.is_empty(): _close_group()
	elif _pending(): choice_made.emit("back")
	elif _choice_pending():
		# A choice waits: step back to it rather than out of the expedition.
		if str(_selected.get("kind", "")) == "choice":
			var id := str(_selected.id)
			_select({})
			if _offers.has(id): _offers[id].grab_focus(not _keyed)
	elif run != null: set_aside.emit()
	else: left.emit()

# --- Pieces ------------------------------------------------------------------

func _button(caption: String, key: String, action: Callable, points := 16) -> Button:
	var button := Button.new()
	button.name = key
	button.text = caption
	button.add_theme_font_size_override("font_size", points)
	button.clip_text = false
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if _kit == null:
		for state: String in ["normal", "hover", "pressed", "disabled"]:
			button.add_theme_stylebox_override(state, ELExpeditionLook.plate(Color("2b241a") if state != "hover" else Color("3d3323"), ELExpeditionLook.LINE if state != "hover" else ELExpeditionLook.GOLD, 10))
	button.pressed.connect(action)
	return button

func _put(control: Control, rect: Rect2, parent: Control = null) -> Control:
	(parent if parent != null else _stage).add_child(control)
	control.position = rect.position
	control.size = rect.size
	return control

func _panel_style(pad := 12.0) -> StyleBox:
	return ELExpeditionLook.plate(Color("13110eee"), Color("6b5836"), pad, 1, 5)

func _stage_title(title: String, exit := {}) -> void:
	var wide := _stage.size.x
	if not exit.is_empty():
		var button := _button(str(exit.title), "Exit", exit.action, 16)
		button.set_meta("choice", str(exit.get("id", "")))
		_stage.add_child(button)
		button.reset_size()
		button.size = Vector2(clampf(button.get_combined_minimum_size().x + 22.0, 130.0, 330.0), 38)
		button.position = Vector2(_stage.size.x - button.size.x, 0)
		wide -= button.size.x + 14.0
	var heading := ELExpeditionLook.heading(title, 25, ELExpeditionLook.TITLE, false)
	heading.name = "StageTitle"
	heading.clip_text = true
	heading.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_put(heading, Rect2(2, 0, wide, 38))

func _scroll_area(rect: Rect2) -> Control:
	var scroll := ScrollContainer.new()
	scroll.name = "StageScroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	# Room for the focus ring and corner studs at the edges.
	_put(scroll, rect.grow_individual(6, 6, 6, 6))
	var room := Control.new()
	room.mouse_filter = Control.MOUSE_FILTER_PASS
	scroll.add_child(room)
	return room

# --- The top bar -------------------------------------------------------------

func _draw_bar() -> void:
	for child: Node in _bar.get_children():
		_bar.remove_child(child)
		child.queue_free()
	var bar := Bar.new()
	bar.screen = self
	_bar.add_child(bar)
	bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var menu := _button(_text("Main menu", "Главное меню"), "MainMenu", func(): left.emit(), 15)
	_bar.add_child(menu)
	var wide := menu.get_combined_minimum_size().x + 14.0
	menu.size = Vector2(wide, 38)
	menu.position = Vector2(size.x - wide - 14.0, 9)
	bar.right = menu.position.x - 12.0
	if run == null and not _starters.is_empty() and not _unnamed():
		var end := menu.position.x - 8.0
		for entry: Array in [["history", _text("Past journeys", "Прошлые походы")], ["daily", _text("Daily road", "Дорога дня")], ["board", _text("Records", "Рекорды")], ["rivals", _text("Rivals", "Соперники")]]:
			var other := _button(entry[1], "Open_" + entry[0], func():
				if _view == entry[0]: _close_view()
				else:
					if not _view.is_empty(): _close_view()
					_open_view(entry[0])
					_refresh(), 15)
			_bar.add_child(other)
			var needed := other.get_combined_minimum_size().x + (2.0 if _compact else 14.0)
			other.size = Vector2(needed, 38)
			other.position = Vector2(end - needed, 9)
			end -= needed + (4.0 if _compact else 8.0)
	if run != null and _save_error.is_empty():
		var journey := _button(_text("Journey", "Путь"), "OpenJourney", func(): _show_journey(_view != "journey"), 15)
		_bar.add_child(journey)
		var room := journey.get_combined_minimum_size().x + 14.0
		journey.size = Vector2(room, 38)
		journey.position = Vector2(menu.position.x - room - 8.0, 9)
		bar.right = journey.position.x - 12.0
		if run.balanced() and not run.finished():
			var duel := Button.new()
			duel.name = "NextDuel"
			duel.tooltip_text = _text("What your hero brings to the next duel", "С чем герой выйдет на следующий бой")
			duel.accessibility_name = duel.tooltip_text
			for state: String in ["normal", "pressed", "disabled"]: duel.add_theme_stylebox_override(state, StyleBoxEmpty.new())
			duel.add_theme_stylebox_override("hover", ELExpeditionLook.plate(Color("ffffff12"), Color("8a6d3f"), 2))
			duel.add_theme_stylebox_override("focus", ELExpeditionLook.plate(Color.TRANSPARENT, Color("fff4d6"), 2, 2))
			duel.pressed.connect(func(): _select({"kind": "duel", "id": ""}))
			_bar.add_child(duel)
			bar.duel = duel

# --- The dock ----------------------------------------------------------------

func _gear_rows() -> Array:
	var rows := []
	if run == null: return rows
	if not run.shards.is_empty():
		rows.append({"kind": "shards", "id": "all", "title": _text("Portal Shards", "Осколки Портала"), "sign": "ether", "badge": "%d/3" % run.shards.size(), "ink": SHARD})
	if run.expanded():
		for relic: Dictionary in run.relic_details():
			rows.append({"kind": "relic", "id": relic.id, "title": relic.title, "icon": ELExpeditionLook.item_icon(str(relic.id)), "sign": "relic", "ink": Color("c9a2ea")})
	if run.evolved():
		for legacy: Dictionary in run.keystone_details():
			rows.append({"kind": "legacy", "id": legacy.id, "title": legacy.title, "icon": ELExpeditionLook.item_icon(str(legacy.id)), "sign": "relic", "ink": Color("f3bd5e")})
	if run.building() and not run.champion.is_empty():
		rows.append({"kind": "champion", "id": run.champion.card, "title": _text("Champion: %s", "Чемпион: %s") % ELEncyclopaedia.name(profile, run.champion.card), "icon": _spell_icon(run.champion.card),
			"badge": "+%d/+%d" % [run.champion.power, run.champion.toughness], "ink": ELExpeditionLook.GOLD, "off": run.owned_copies(run.champion.card) == 0})
	if run.building() and run.engraving_count() > 0:
		rows.append({"kind": "inscriptions", "id": "all", "title": _text("Inscriptions", "Надписи"), "sign": "rewrite", "badge": "%d/%d" % [run.engraving_count(), ELExpeditionBuilds.LIMIT], "ink": INSCRIBED})
	for power: Dictionary in run.ability_details():
		rows.append({"kind": "power", "id": power.id, "title": power.title, "icon": _power_icon(power), "sign": "level", "ink": Color("f3bd5e"), "off": not bool(power.prepared)})
	var theme := run.book_theme()
	if not theme.is_empty():
		var kin: Array = ELExpeditionThemes.all(profile)[theme]
		rows.append({"kind": "theme", "id": theme, "title": ELExpeditionThemes.title(profile, theme), "icon": _spell_icon(str(kin[0])), "sign": "book", "ink": KINDRED,
			"badge": str(run.deck.filter(func(card: String) -> bool: return card in kin).size())})
	var study := run.study_details()
	if not study.is_empty() and str(study.id) != "none":
		var cards: Array = study.get("cards", [])
		rows.append({"kind": "school", "id": study.id, "title": study.title, "icon": _spell_icon(str(cards[0])) if not cards.is_empty() else null, "sign": "book", "ink": Color("86bccb")})
	var artifact := run.field_artifact_details()
	if not artifact.is_empty(): rows.append({"kind": "artifact", "id": artifact.id, "title": artifact.title, "icon": ELExpeditionLook.item_icon(str(artifact.id)), "badge": "%d/%d" % [int(artifact.charges), int(artifact.capacity)], "ink": Color("8fd3ff")})
	var project := run.artifact_project_details()
	if not project.is_empty(): rows.append({"kind": "project", "id": project.id, "title": project.title, "icon": ELExpeditionLook.item_icon(str(project.id)), "off": true, "badge": "…", "ink": Color("8fd3ff")})
	for name: String in [run.keepsake_artifact, run.borrowed_artifact]:
		if name.is_empty(): continue
		var spell := str(profile.table("Artefacts").get(name, {}).get("SpellType", ""))
		rows.append({"kind": "charm", "id": name, "title": ELMapPickups.artifact_title(profile, name), "icon": _spell_icon(spell), "badge": "1", "ink": Color("8fd3ff")})
	return rows

## A starter's skills, with the ether growth every expedition grants.
func _starting_skills(preset: Dictionary) -> Dictionary:
	var skills: Dictionary = (preset.get("skills", {}) as Dictionary).duplicate()
	if not skills.has("PRVD") and not ELHeroSkills.definition(profile, "PRVD", 0).is_empty(): skills["PRVD"] = 0
	return skills

func _skill_rows(preset: Dictionary) -> Array:
	var rows := []
	var skills := _starting_skills(preset)
	for skill: String in skills:
		rows.append({"kind": "skill", "id": skill, "title": _hero_skill_title(skill, int(skills[skill])), "icon": _skill_icon(skill, int(skills[skill])), "sign": "level", "ink": ELExpeditionLook.GOLD})
	return rows

func _spell_icon(code: String) -> Texture2D:
	if code.is_empty() or not profile.table("CombatSpells").has(code): return null
	var icon := profile.card_icon(code) as AtlasTexture
	return icon if icon != null and icon.atlas != null else null

func _power_icon(power: Dictionary) -> Texture2D:
	if not str(power.get("card", "")).is_empty(): return _spell_icon(str(power.card))
	return _skill_icon(str(power.get("skill", "")), int(power.get("rank", 0)))

func _skill_icon(code: String, rank: int) -> Texture2D:
	var index := int(ELHeroSkills.definition(profile, code, rank).get("Icon", -1)) if not code.is_empty() else -1
	var sheet := profile.texture("Interface/Skills/icon_1") if index >= 0 else null
	if sheet == null: return null
	var icon := AtlasTexture.new()
	icon.atlas = sheet
	icon.region = Rect2((index / 5) * 50, (index % 5) * 50, 50, 50)
	icon.filter_clip = true
	return icon

func _draw_dock() -> void:
	if run == null:
		if _starters.is_empty() or _unnamed():
			_dock.show_state({"spells": false})
			return
		if _view == "history":
			var old := _past_entry()
			_dock.show_state({"cards": old.get("deck", []), "capacity": ELExpeditionRun.MAX_DECK, "spells": false, "marks": _ink_marks(old.get("marks", {})),
				"heading": _text("The deck at the end · %d spells", "Колода в конце пути · Заклинаний: %d") % old.get("deck", []).size(),
				"picked": int(_selected.get("index", -1)) if str(_selected.get("kind", "")) == "page" else -1})
			return
		var preset := _preset() if _view != "daily" else _day_preset()
		_dock.show_state({"cards": preset.cards, "capacity": ELExpeditionRun.MAX_DECK, "spells": false,
			"gear": _skill_rows(preset), "gear_heading": _text("Hero's skills", "Навыки героя"),
			"marks": _starting_page_marks(preset),
			"note": _text("A deck holds up to %d spells. Rewards, merchants and events along the road will change it.", "В колоде помещается до %d заклинаний. Награды, торговцы и события в пути изменят её.") % ELExpeditionRun.MAX_DECK,
			"heading": _text("Starting deck · %d spells", "Стартовая колода · Заклинаний: %d") % preset.cards.size(),
			"picked": int(_selected.get("index", -1)) if str(_selected.get("kind", "")) == "page" else -1})
		return
	var stats := _book_metrics(run.deck)
	var state := {"cards": run.deck, "capacity": ELExpeditionRun.MAX_DECK, "reserve": run.reserve,
		"reserve_slots": 2 if run.refined() else 0, "gear": _gear_rows(),
		"heading": _text("Deck %d / %d", "Колода %d / %d") % [run.deck.size(), ELExpeditionRun.MAX_DECK],
		"caption": _text("average ether %.1f", "средняя цена %.1f") % float(stats.average),
		"opening": run.opening_spell if run.practiced() else "", "marks": _page_marks(), "spells": _save_error.is_empty(),
		"picked": int(_selected.get("index", -1)), "picked_reserve": int(_selected.get("reserve", -1))}
	state.receiving = _view.is_empty() and _save_error.is_empty() and _group.is_empty() and (run.phase in ["reward", "shop", "haven", "event"] or not run.pending_card.is_empty())
	if _view.is_empty() and not _groups().is_empty() and _save_error.is_empty():
		state.open = _page_options()
		var stored := _reserve_options()
		if not stored.is_empty(): state.reserve_open = stored
		if not state.open.is_empty(): state.heading = _pick_prompt()
	_dock.show_state(state)
	_light(_selected)

func _starting_page_marks(preset: Dictionary) -> Dictionary: return _ink_marks(preset.get("marks", {}))

func _ink_marks(marks: Dictionary) -> Dictionary:
	var result := {}
	for card: String in marks: result[card] = marks[card].map(func(_key: Variant) -> Color: return INSCRIBED)
	return result

## What each spell of the hero carries, as coloured gems on its pages.
func _page_marks() -> Dictionary:
	var result := {}
	if run == null or not run.building(): return result
	for card: String in run.engravings: result[card] = run.engravings[card].map(func(_key: String) -> Color: return INSCRIBED)
	if not run.champion.is_empty(): result[run.champion.card] = [ELExpeditionLook.GOLD] + result.get(run.champion.card, [])
	return result

func _pick_prompt() -> String:
	match _groups()[0]:
		"replace": return _text("Pick a card here to replace it", "Выберите карту, которую замените")
		"swap_with": return _text("Pick the card that goes to reserve", "Выберите карту, которая уйдёт в запас")
		"engrave": return _text("Pick the spell to inscribe", "Выберите заклинание для надписи")
		"champion": return _text("Pick your champion", "Выберите чемпиона")
		"seek": return _text("Pick a card to look for more like it", "Выберите карту, похожие на которую хотите найти")
		"remove", "shop_remove", "purge", "cut_page": return _text("Pick the card to remove", "Выберите карту, которую удалите")
		"echo": return _text("Pick the card to copy", "Выберите карту для копии")
		"craft_select": return _text("Pick the card to rewrite", "Выберите карту, которую перепишете")
		"opening_spell": return _text("Pick the spell you will open with", "Выберите заклинание для начала боя")
	return ""

# --- The stage: offers -------------------------------------------------------

func _is_card(option: Dictionary) -> bool:
	var prefix := str(option.id).get_slice(":", 0)
	if prefix in CARD_CHOICES or (option.has("relic") and prefix != "vault_blood"): return true
	if prefix == "study": return run.phase == "discipline" or (run.phase == "event" and not option.has("card"))
	return prefix in ["project", "claim_artifact"]

## The picture-and-words of one of the run's choices.
func _spec(option: Dictionary) -> Dictionary:
	var id := str(option.id)
	var prefix := id.get_slice(":", 0)
	var spec := {"title": str(option.title), "body": str(option.get("description", "")), "notes": [], "gold": int(option.get("cost", -1)),
		"life": int(option.get("life_cost", 0)), "disabled": bool(option.get("disabled", false)), "reason": str(option.get("disabled_reason", option.get("reason", "")))}
	var context := str(option.get("context", ""))
	if not context.is_empty() and prefix != "elite": spec.notes.append([context, ELExpeditionLook.GOLD])
	var card := str(option.get("incoming", option.get("card", ""))) if prefix == "craft" else str(option.get("card", ""))
	if not card.is_empty() and profile.table("CombatSpells").has(card):
		spec.code = card
		if spec.body == profile.card_description(card): spec.body = _rules_text(card)
		if prefix in CARD_CHOICES:
			spec.title = ELEncyclopaedia.name(profile, card)
			spec.body = _rules_text(card)
			spec.figure = card if profile.table("CombatCreatures").has(card) else ""
			spec.ink = ELExpeditionLook.FACTION.get(str(profile.table("CombatSpells")[card].get("Color", "White")), ELExpeditionLook.TITLE)
			spec.tag = _kind_name(card)
			spec.notes = []
			for line: String in run.page_notes(card): spec.notes.append([line, KINDRED])
			if run.owned_copies(card) > 0: spec.notes.append([_owned_context(card), ELExpeditionLook.MUTED])
			if run.evolved() and not _study_context(card).is_empty(): spec.notes.append([_study_context(card), Color("86bccb")])
	if option.has("inscription"):
		if option.has("inscription_line"): spec.notes.push_front([str(option.inscription_line), INSCRIBED])
		else:
			spec.sign = "rewrite"
			spec.ink = INSCRIBED
	if not card.is_empty() and prefix in CARD_CHOICES:
		for line: String in run.page_lines(card): spec.notes.append([line, INSCRIBED])
	if prefix in ["drill", "champion_drill", "trait", "champion_select"]:
		spec.sign = "level"
		spec.ink = ELExpeditionLook.GOLD
		if prefix != "champion_select": spec.icon = _spell_icon(str(run.champion.card))
	if prefix == "folio":
		var lead: String = option.pages[0]
		for page: String in option.pages:
			if profile.table("CombatCreatures").has(page):
				lead = page
				spec.figure = page
				break
		spec.icon = _spell_icon(lead)
		spec.tag = _text("Three cards", "Три карты")
		for page: String in option.pages:
			if not ELExpeditionThemes.foreign(profile, page, str(run.preset.faction)): continue
			spec.notes.push_front([run.page_notes(page)[0], KINDRED])
			break
		spec.ink = ELExpeditionLook.FACTION.get(str(profile.table("CombatSpells")[lead].get("Color", "White")), ELExpeditionLook.TITLE)
	if option.has("relic"):
		spec.icon = ELExpeditionLook.item_icon(str(option.relic))
		spec.words = true
		spec.ink = Color("c9a2ea")
		spec.sign = "relic"
		if str(option.relic) in ELExpeditionBuilds.RARE:
			spec.ink = Color("ffcf6b")
			spec.tag = _text("Rare find", "Редкая находка")
	elif option.has("keystone"):
		spec.words = true
		spec.ink = Color("f3bd5e")
		spec.sign = "relic"
		spec.icon = ELExpeditionLook.item_icon(str(option.keystone))
		if option.has("ability"):
			spec.icon = _power_icon(ELExpeditionAttunements.find(profile, str(option.ability)))
			spec.tag = _text("Power", "Сила")
		else: spec.tag = _text("Legacy", "Наследие")
	elif prefix == "broker_exchange":
		spec.icon = ELExpeditionLook.item_icon(id.get_slice(":", 1))
		spec.ink = Color("c9a2ea")
		spec.sign = "relic"
	elif option.has("ability"):
		spec.icon = _power_icon(ELExpeditionAttunements.find(profile, str(option.ability)))
		spec.ink = Color("f3bd5e")
	elif option.has("field_recipe"):
		spec.icon = ELExpeditionLook.item_icon(str(option.field_recipe))
		spec.words = true
		spec.ink = Color("8fd3ff")
		# When it is ready; the rules all artifacts share are in the inspector.
		if not context.is_empty(): spec.notes = [[context.get_slice(". ", 0).trim_suffix(".") + ".", ELExpeditionLook.GOLD]]
		if prefix in ["project", "claim_artifact"]: spec.tag = _text("Artifact", "Артефакт")
	elif option.has("artifact"): spec.icon = _spell_icon(str(option.artifact.get("spell", "")))
	elif prefix == "elite":
		var variant := id.get_slice(":", 1)
		spec.ink = {"standard": Color("e0a071"), "overcharged": Color("8fc6ff"), "fortified": Color("d8b46a"), "shard": SHARD}.get(variant, ELExpeditionLook.TITLE)
		spec.sign = {"standard": "elite", "overcharged": "level", "fortified": "life", "shard": "ether"}.get(variant, "elite")
		var foe := run.elite_preview(run.current, variant)
		var usual := run.elite_preview(run.current, "standard")
		if not foe.is_empty() and not usual.is_empty():
			spec.table = [["life", str(foe.health), int(foe.health) - int(usual.health), ELExpeditionLook.LIFE, _text("life", "здоровье")],
				["level", str(foe.level), int(foe.level) - int(usual.level), Color("e6cd9a"), _text("level", "уровень")],
				["gold", "+%d" % ELExpeditionRun.ELITE_VARIANT_GOLD if variant not in ["standard", "shard"] else "—", 0, ELExpeditionLook.GOLD, _text("extra gold", "ещё золота")]]
	elif prefix in ["study", "refocus"] and not option.has("card"):
		spec.ink = Color("86bccb")
		var path := ELExpeditionPaths.find(profile, id.get_slice(":", 1))
		for code: String in path.get("cards", []):
			if profile.table("CombatCreatures").has(code):
				spec.figure = code
				spec.icon = _spell_icon(code)
				break
		if path.is_empty():
			spec.sign = "event"
	if not spec.has("icon") and not spec.has("code") and not spec.has("sign"): _add_sign(spec, prefix)
	if option.has("cost") and str(spec.reason) == _text("Already bought here.", "Уже куплено здесь."):
		spec.sold = true
	return spec

func _add_sign(spec: Dictionary, prefix: String) -> void:
	match prefix:
		"shard":
			spec.sign = "ether"
			spec.ink = SHARD
		"portal_enter":
			spec.sign = "ether"
			spec.ink = SHARD
		"portal_leave":
			spec.sign = "win"
			spec.ink = ELExpeditionLook.GOLD
		"heal":
			spec.sign = "rest"
			spec.ink = Color("9fcb8c")
		"challenge":
			spec.sign = "fight"
			spec.ink = Color("ef7f58")
		"shop_heal", "recover", "recover_reward", "mend", "feast_meal", "feast_heal", "cartographer_heal", "oath":
			spec.sign = "life"
			spec.ink = ELExpeditionLook.LIFE
		"train", "forge_train":
			spec.sign = "train"
			spec.ink = Color("e6cd9a")
		"shop_prepare", "feast_prepare":
			spec.sign = "level"
			spec.ink = Color("e6cd9a")
		"caravan_shop":
			spec.sign = "shop"
			spec.ink = Color("ead06f")
		"remove", "shop_remove", "purge", "echo", "craft_select", "opening_select", "prepare_opening", "suppress_opening", "reroll_reward", "add":
			spec.sign = PAGE_SIGNS.get(prefix, "book")
			spec.ink = Color("86bccb")
		"reserve_add":
			spec.sign = "reserve"
			spec.ink = Color("c9a2ea")
		"bounty":
			spec.sign = "elite" if str(spec.title) == _text("Hunt an elite", "Охота на элиту") else "fight"
			spec.ink = Color("ef7f58")
		_:
			spec.sign = "gold"
			spec.ink = ELExpeditionLook.GOLD

func _foe_picture(foe: Dictionary) -> Dictionary:
	if foe.is_empty(): return {}
	var shape: Dictionary = profile.table("Shapes").get(str(foe.get("shape", "")), {})
	var code := str(shape.get("SpellCode", ""))
	var result := {"face": ELExpeditionLook.foe_face(profile, foe)}
	if str(foe.get("kind", "")) == "monster" and profile.table("CombatCreatures").has(code): result.figure = code
	# The duel dresses an opponent by their shape, so the preview must too:
	# `hero` only names an ordinary hero of the same race.
	elif str(shape.get("Model", "")).to_lower().begins_with("he"): result.hero = "Shapes/" + str(foe.shape)
	elif shape.is_empty(): result.hero = str(foe.get("hero", ""))
	if result.face == null and not result.has("figure"):
		result.sign = "fight"
	return result

func _kind_name(card: String) -> String:
	var kind: Array = SPELL_KINDS.get(_spell_class(card), ["Spell", "Заклинание"])
	return kind[int(_russian)]

## A spell's text; its numbers as the hero (or `foe`, whose page it is) casts
## it now, the raised ones between asterisks.
func _rules_text(card: String, foe := {}) -> String:
	var text := profile.card_description(card)
	if text == card or run == null: return "" if text == card else text
	var more := run.spell_potency()
	if not foe.is_empty(): more = ELExpeditionBuilds.foe_potency(profile, foe, run.twists)
	return ELBattleBoons.told(profile, card, more, run.venomous(), run.fair())

func _add_offer(option: Dictionary, rect: Rect2, parent: Control, as_card: bool) -> ELExpeditionOffer:
	var spec := _spec(option)
	var id := str(option.id)
	var offer := ELExpeditionOffer.card(profile, spec) if as_card else ELExpeditionOffer.line(profile, spec)
	offer.name = "Choice_" + id.replace(":", "_")
	offer.pressed.connect(_pick_offer.bind(id))
	offer.mouse_entered.connect(func():
		if _selected.is_empty(): _draw_info({"kind": "choice", "id": id})
		else: _light({"kind": "choice", "id": id}))
	offer.mouse_exited.connect(func():
		if _selected.is_empty(): _draw_info()
		else: _light(_selected))
	if id.get_slice(":", 0) in ["card", "buy_card", "library_card"] and not offer.closed: offer.cargo = id
	_put(offer, rect, parent)
	_offers[id] = offer
	return offer

## A row that opens a page service; the page itself is picked on the dock.
func _add_group(kind: String, options: Array, rect: Rect2, parent: Control) -> void:
	var first: Dictionary = options[0]
	var open := options.any(func(option: Dictionary) -> bool: return not bool(option.get("disabled", false)))
	var spec := {"title": _group_title(kind, first), "body": _group_text(kind, first), "gold": int(first.get("cost", -1)), "life": int(first.get("life_cost", 0)),
		"disabled": not open, "reason": str(first.get("disabled_reason", first.get("reason", ""))), "sign": PAGE_SIGNS.get(kind, "book"), "ink": Color("86bccb")}
	var offer := ELExpeditionOffer.line(profile, spec)
	offer.name = "Group_" + kind
	offer.pressed.connect(func():
		if open: _open_group(kind)
		else: _select({"kind": "group", "id": kind, "title": spec.title, "body": spec.body, "reason": spec.reason}))
	_put(offer, rect, parent)

func _group_title(kind: String, first: Dictionary) -> String:
	match kind:
		"echo": return _text("Copy a spell", "Скопировать заклинание")
		"purge": return _text("Erase a spell", "Стереть заклинание")
		"cut_page": return _text("Cut out a card", "Вырезать карту")
		"seek": return _text("Look for similar cards", "Искать похожие карты")
		"craft_select": return _text("Bind two copies", "Соединить две копии") if int(first.get("consume", 1)) > 1 else _text("Rewrite a spell", "Переписать заклинание")
	return _text("Remove a spell", "Удалить заклинание")

func _group_text(kind: String, first: Dictionary) -> String:
	if kind == "remove": return _text("Take one card out of your deck for good.", "Навсегда убрать одну карту из колоды.")
	if kind == "seek": return _text("Free. Choose what traders and battles bring you more of.", "Бесплатно. Выберите, что вам чаще будут приносить торговцы и бои.")
	return str(first.get("description", ""))

func _exit() -> Dictionary:
	if not _group.is_empty():
		return {"id": "ui:group_back", "title": _text("Back", "Назад"), "action": _close_group}
	for option: Dictionary in run.choices():
		var id := str(option.id)
		if id not in ["back", "skip", "leave", "enter_guardian", "fallen_leave", "advice_leave"]: continue
		var title := str(option.title)
		if id == "leave": title = _text("Leave merchant", "Уйти от торговца") if run.phase == "shop" else _text("Leave", "Уйти")
		elif id == "back": title = _text("Back", "Назад")
		# What cannot be taken back is confirmed like any other choice.
		if id in ["enter_guardian", "skip", "fallen_leave", "advice_leave"]:
			return {"id": id, "title": (_text("To the last duel", "К последнему бою") if run.building() else _text("Face White Lord", "К Белому Лорду")) if id == "enter_guardian" else title, "action": func():
				_select({"kind": "choice", "id": id})
				_focus_commit()}
		return {"id": id, "title": title, "action": func(): choice_made.emit(id)}
	return {}

func _stage_heading() -> String:
	var summary := run.room_summary()
	if not str(summary.get("title", "")).is_empty(): return str(summary.title)
	return {"boon": _text("Prepare for the journey", "Подготовка к походу"), "reward": _text("Spoils of battle", "Награда за бой"), "event": _text("An encounter", "Необычная встреча"),
		"rest": _text("A moment of respite", "Время передохнуть"), "shop": _text("The travelling merchant", "Странствующий торговец")}.get(run.phase, _text("The road ahead", "Дорога впереди"))

## Every room that offers something is laid out by one rule: tall cards for
## what can be taken, rows beneath for services and answers.
func _stage_offers() -> void:
	_stage_title(_stage_heading(), _exit())
	var cards: Array[Dictionary] = []
	var free: Array[Dictionary] = []
	var rows: Array[Dictionary] = []
	var services := {}
	for option: Dictionary in run.choices():
		var id := str(option.id)
		var prefix := id.get_slice(":", 0)
		if id in ["back", "skip", "leave", "enter_guardian"]: continue
		if prefix in PAGE_CHOICES:
			if not services.has(prefix):
				services[prefix] = []
				if prefix == "seek" and run.phase == "rest": free.append({"group": prefix})
				else: rows.append({"group": prefix})
			services[prefix].append(option)
		elif _is_card(option): cards.append(option)
		elif run.practiced() and run.phase == "rest" and _free_preparation(option): free.append(option)
		else: rows.append(option)
	if not run.pending_craft.is_empty(): cards.push_front({"lead": run.pending_craft})
	var top := 48.0
	var area := Rect2(0, top, _stage.size.x, _stage.size.y - top)
	var room := _scroll_area(area)
	var wide := area.size.x
	var gap := 12.0
	var columns := 1 if rows.size() == 1 and cards.is_empty() else (2 if (cards.is_empty() and rows.size() <= 6) or rows.size() == 2 or rows.size() == 4 else 3)
	if rows.size() == 1: columns = 1
	var lines := ceili(float(rows.size()) / columns)
	var free_columns := 3 if free.size() > 2 else maxi(1, free.size())
	var free_lines := ceili(float(free.size()) / free_columns)
	var story := cards.is_empty()
	var row_height := 64.0 if not _compact else (54.0 if lines < 2 else 48.0)
	var label_height := 26.0 if not _compact else 22.0
	var labels := (label_height + 2.0) * (int(not free.is_empty()) + int(not free.is_empty() and not rows.is_empty()))
	var rows_height := lines * (row_height + 8.0) + free_lines * (row_height + 8.0) + labels
	var y := 6.0
	if story:
		# With nothing to hold up, the room itself gets the space.
		row_height = clampf((area.size.y - labels - (150.0 if not _compact else 104.0)) / maxf(1.0, lines + free_lines) - 8.0, row_height, 92.0)
		rows_height = (lines + free_lines) * (row_height + 8.0) + labels
		var scene := Scene.new()
		_set_scene(scene, run.picture())
		scene.text = str(run.room_summary().get("description", ""))
		var height := maxf(64.0, area.size.y - rows_height - 12.0)
		_put(scene, Rect2(6, y, wide, height), room)
		y += height + 10.0
	else:
		var height := clampf(area.size.y - (rows_height + 12.0 if rows_height > 0.0 else 0.0), 156.0 if _compact else 212.0, 440.0)
		var each := minf(300.0, (wide - gap * (cards.size() - 1)) / cards.size())
		var left := 6.0 + (wide - each * cards.size() - gap * (cards.size() - 1)) * 0.5
		var group := {"count": 0}
		for index in cards.size():
			var rect := Rect2(left + index * (each + gap), y, each, height)
			if cards[index].has("lead"): _lead_card(str(cards[index].lead), rect, room)
			else: _add_offer(cards[index], rect, room, true)
		y += height + 12.0
	if not free.is_empty():
		_room_label(_text("Free: prepare first, as often as you like", "Бесплатно: сначала подготовьтесь, сколько угодно раз"), y, room, "FreePreparation")
		y = _lay_rows(free, services, free_columns, Rect2(6, y + label_height, wide, row_height), room)
		if not rows.is_empty():
			_room_label(_text("Then choose one: this ends the camp", "Затем выберите одно: на этом привал закончится"), y, room, "CampServices")
			y += label_height
	y = _lay_rows(rows, services, columns, Rect2(6, y, wide, row_height), room)
	# The last gap is not content: a full stage needs no scroll bar.
	room.custom_minimum_size.y = y - (12.0 if rows.is_empty() else 8.0)

## One opponent, three ways to meet them: the figure stands once, and the
## challenges beside it are compared by what they change.
func _stage_gate() -> void:
	_stage_title(_stage_heading(), _exit())
	var foe := run.opponent_at(run.current)
	var top := 48.0
	var side := minf(300.0, _stage.size.x * 0.34)
	if not foe.is_empty():
		var spec := _foe_picture(foe)
		spec.merge({"title": str(foe.title), "ink": ELExpeditionLook.FACTION.get(str(foe.get("faction", "White")), ELExpeditionLook.TITLE), "body": _foe_hint(foe)})
		var portrait := ELExpeditionOffer.card(profile, spec)
		portrait.name = "GateOpponent"
		portrait.focus_mode = Control.FOCUS_NONE
		portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_put(portrait, Rect2(0, top, side, _stage.size.y - top))
	else: side = -14.0
	var ways := run.choices()
	var tall := minf(150.0, (_stage.size.y - top + 10.0) / maxf(1.0, ways.size()) - 10.0)
	for index in ways.size(): _add_offer(ways[index], Rect2(side + 14.0, top + index * (tall + 10.0), _stage.size.x - side - 14.0, tall), _stage, false)

## The fallen hero's whole book lies open; any one page of it can be taken.
func _stage_fallen() -> void:
	_stage_title(_stage_heading(), _exit())
	var top := 48.0
	var preset := ELDuelPresets.find(ELExpeditionRun.books(profile), str(run.nemesis.hero.preset))
	var template := ELDuelPresets.default_template(profile, str(preset.get("faction", "")))
	var side := minf(240.0, _stage.size.x * 0.28)
	var portrait := ELExpeditionOffer.card(profile, {"title": run.fallen_name(), "hero": template, "face": ELExpeditionLook.hero_face(profile, template), "sign": "level",
		"ink": ELExpeditionLook.FACTION.get(str(preset.get("faction", "")), ELExpeditionLook.TITLE), "tag": _text("Fallen hero", "Павший герой") if run.nemesis.has("player") else _text("Your last hero", "Ваш прошлый герой")})
	portrait.name = "FallenHero"
	portrait.focus_mode = Control.FOCUS_NONE
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait.modulate = Color(0.72, 0.74, 0.80)
	_put(portrait, Rect2(0, top, side, _stage.size.y - top))
	var brief := 84.0
	_text_panel(Rect2(side + 12, top, _stage.size.x - side - 12, brief), "FallenStory").add_child(ELExpeditionLook.label(str(run.room_summary().description), 16))
	var curve := CostCurve.new()
	curve.name = "FallenBook"
	curve.prefix = "FallenPage_"
	curve.profile = profile
	curve.cards = run.nemesis.hero.deck
	curve.marks = _ink_marks(run.nemesis.hero.marks)
	curve.picked.connect(func(card: String): _pick_offer("fallen:" + card))
	_put(curve, Rect2(side + 12, top + brief + 10, _stage.size.x - side - 12, _stage.size.y - top - brief - 10))

## An enemy who has won too often: they stand on the left and speak, and hold
## out their cards beneath.
func _stage_adviser() -> void:
	_stage_title(_stage_heading(), _exit())
	var top := 48.0
	var side := minf(250.0, _stage.size.x * 0.28)
	var foe := run.adviser()
	var portrait := ELExpeditionOffer.card(profile, _foe_picture(foe).merged({"title": str(foe.title), "tag": _text("Here to help", "С добрыми намерениями"), "body": str(run.room_summary().gift),
		"ink": ELExpeditionLook.FACTION.get(str(foe.get("faction", "White")), ELExpeditionLook.TITLE)}))
	portrait.name = "Adviser"
	portrait.focus_mode = Control.FOCUS_NONE
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_put(portrait, Rect2(0, top, side, _stage.size.y - top))
	var offers := run.choices().filter(func(option: Dictionary) -> bool: return option.has("card"))
	var wide := _stage.size.x - side - 12
	var speech := 176.0 if not offers.is_empty() else _stage.size.y - top
	_text_panel(Rect2(side + 12, top, wide, speech), "AdviserStory").add_child(ELExpeditionLook.label(str(run.room_summary().description), 16))
	var each := minf(300.0, (wide - 12.0 * (offers.size() - 1)) / maxf(1.0, offers.size()))
	var left := side + 12 + (wide - each * offers.size() - 12.0 * (offers.size() - 1)) * 0.5
	for index in offers.size(): _add_offer(offers[index], Rect2(left + index * (each + 12.0), top + speech + 10, each, _stage.size.y - top - speech - 10), _stage, true)

func _room_label(text: String, y: float, room: Control, key: String) -> void:
	var label := ELExpeditionLook.heading(text, 16, ELExpeditionLook.GOLD, false)
	label.name = key
	_put(label, Rect2(8, y - 1, _stage.size.x - 8, 24), room)

func _lay_rows(rows: Array, services: Dictionary, columns: int, first: Rect2, room: Control) -> float:
	var wide := (first.size.x - 10.0 * (columns - 1)) / columns
	for index in rows.size():
		var rect := Rect2(first.position.x + (index % columns) * (wide + 10.0), first.position.y + (index / columns) * (first.size.y + 8.0), wide, first.size.y)
		if rows[index].has("group"): _add_group(str(rows[index].group), services[rows[index].group], rect, room)
		else: _add_offer(rows[index], rect, room, false)
	return first.position.y + ceili(float(rows.size()) / columns) * (first.size.y + 8.0)

## The page being rewritten, first in the line of what it may become.
func _lead_card(card: String, rect: Rect2, room: Control) -> void:
	var count := 1
	for option: Dictionary in run.choices(): count = maxi(count, int(option.get("consume", 1)))
	var spec := _card_spec(card, _text("You give up", "Вы отдаёте") + (" ×%d" % count if count > 1 else ""))
	var offer := ELExpeditionOffer.card(profile, spec)
	offer.name = "CraftSource"
	offer.focus_mode = Control.FOCUS_NONE
	offer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	offer.modulate = Color(0.75, 0.72, 0.70)
	_put(offer, rect, room)

func _card_spec(card: String, tag := "") -> Dictionary:
	return {"title": ELEncyclopaedia.name(profile, card), "code": card, "body": _rules_text(card), "tag": tag if not tag.is_empty() else _kind_name(card),
		"figure": card if profile.table("CombatCreatures").has(card) else "", "notes": [],
		"ink": ELExpeditionLook.FACTION.get(str(profile.table("CombatSpells").get(card, {}).get("Color", "White")), ELExpeditionLook.TITLE)}

## A place of the road: its map objects on painted ground, or the road itself.
func _set_scene(scene: Scene, id: String) -> void:
	scene.profile = profile
	scene.picture = id
	scene.texture = ELExpeditionLandmark.ground(id)
	if scene.texture == null: scene.texture = _paint.texture

## A drawing at the head of the inspector: what kind of place this is.
func _info_picture(id: String) -> void:
	if not ELExpeditionLandmark.has(id) or _compact: return
	var scene := Scene.new()
	scene.name = "InfoPicture"
	_set_scene(scene, id)
	scene.custom_minimum_size.y = 118
	_info_rows.add_child(scene)

# --- The stage: a page's place -----------------------------------------------

## A page arrives, leaves or changes: what comes in on the left, what goes out
## on the right, and between them what that does to the book.
func _stage_placement() -> void:
	var title := _stage_heading() if _group.is_empty() else _group_title(_group, _first_of(_group))
	_stage_title(title, _exit())
	var top := 48.0
	var height := _stage.size.y - top
	var side := minf(268.0 if not _compact else 300.0, _stage.size.x * 0.31)
	_place = {"incoming": Rect2(0, top, side, height), "outgoing": Rect2(_stage.size.x - side, top, side, height),
		"middle": Rect2(side + 16, top, _stage.size.x - side * 2 - 32, height), "nodes": []}
	var single := _groups()[0] in ONE_PAGE
	if single:
		_place.incoming = Rect2(0, top, side + 40.0, height)
		_place.middle = Rect2(side + 56, top, _stage.size.x - side - 56, height)
		if _groups()[0] in ["opening_spell", "engrave", "champion"]:
			var story := Rect2(_place.middle.position, Vector2(_place.middle.size.x, 122.0))
			_text_panel(story, "PlacementStory").add_child(ELExpeditionLook.label(str(run.room_summary().get("description", "")), 16))
			_place.middle = Rect2(story.position + Vector2(0, story.size.y + 10.0), story.size + Vector2(0, height - story.size.y * 2.0 - 10.0))
	var middle: Rect2 = _place.middle
	var rows: Array[Dictionary] = []
	for option: Dictionary in run.choices():
		if str(option.id) == "add" or str(option.get("storage", "")) == "reserve_add": rows.append(option)
	var row_height := 60.0 if not _compact else 48.0
	var y := middle.end.y - rows.size() * (row_height + 8.0) + 8.0
	_place.ledger = Rect2(middle.position, Vector2(middle.size.x, y - middle.position.y - 10.0)) if not rows.is_empty() else middle
	for option: Dictionary in rows:
		var offer := _add_offer(option, Rect2(middle.position.x, y, middle.size.x, row_height), _stage, false)
		var add := str(option.id) == "add"
		offer.spec.title = _text("Add to your deck", "Добавить в колоду") if add else _text("Keep in reserve", "Оставить в запасе")
		offer.spec.body = _text("Card %d of %d", "Карта %d из %d") % [run.deck.size() + 1, ELExpeditionRun.MAX_DECK] if add else _text("Swap it in for free at a camp", "Бесплатный обмен на привале")
		offer.spec.erase("code")
		offer.spec.sign = "book" if add else "reserve"
		offer.spec.gold = -1
		offer.accessibility_name = offer.spec.title
		y += row_height + 8.0
	_fill_placement()

func _first_of(group: String) -> Dictionary:
	for option: Dictionary in run.choices():
		if str(option.id).get_slice(":", 0) == group: return option
	return {}

func _fill_placement() -> void:
	for node: Node in _place.nodes:
		if is_instance_valid(node):
			node.get_parent().remove_child(node)
			node.queue_free()
	_place.nodes = []
	var option := _option(str(_selected.id)) if str(_selected.get("kind", "")) == "choice" else {}
	var change := _change_preview(option) if not option.is_empty() else {}
	var group := _groups()[0]
	var incoming := ""
	if not run.pending_card.is_empty(): incoming = run.pending_card
	elif run.pending_reserve >= 0 and run.pending_reserve < run.reserve.size(): incoming = run.reserve[run.pending_reserve]
	var outgoing := str(change.get("outgoing", "")) if group != "opening_spell" else ""
	if outgoing.is_empty() and str(option.id if not option.is_empty() else "").get_slice(":", 0) in PAGE_CHOICES: outgoing = str(option.get("card", ""))
	if group in ONE_PAGE:
		var tag: String = {"opening_spell": _text("Opens your duels", "В начале боя"), "echo": _text("Will be copied", "Будет копия"), "craft_select": _text("Will change", "Изменится"),
			"engrave": _text("Will be inscribed", "Получит надпись"), "champion": _text("Your champion", "Ваш чемпион"), "seek": _text("More like this", "Похожие на неё")}.get(group, _text("Leaves your deck", "Уйдёт из колоды"))
		_place_card(outgoing, _place.incoming, tag, _pick_prompt())
	else:
		var arriving := _place_card(incoming, _place.incoming, _text("New card", "Новая карта") if run.pending_reserve < 0 else _text("From reserve", "Из запаса"), "") as ELExpeditionOffer
		if arriving != null and not run.pending_card.is_empty():
			arriving.cargo = "placed"
			arriving.mouse_filter = Control.MOUSE_FILTER_STOP
		var to_reserve := str(change.get("storage", "")) == "reserve_swap"
		_place_card(outgoing, _place.outgoing, _text("Goes to reserve", "Уйдёт в запас") if to_reserve else _text("You give up", "Вы отдаёте"), _pick_prompt())
	if group in ONE_PAGE and (change.is_empty() or group == "opening_spell"):
		# The whole book by its cost, large enough to choose from.
		var book := CostCurve.new()
		book.name = "PickCurve"
		book.prefix = "PickPage_"
		book.profile = profile
		book.cards = run.deck
		book.opening = run.opening_spell if run.practiced() else ""
		book.marks = _page_marks()
		book.picked.connect(func(card: String): _pick_page(run.deck.find(card), card))
		_put(book, _place.ledger)
		_place.nodes.append(book)
		return
	var ledger := Ledger.new()
	ledger.name = "BookLedger"
	ledger.rows = _ledger_rows(change)
	ledger.hint = _text("Your deck now", "Колода сейчас") if change.is_empty() else _text("What changes", "Что изменится")
	_put(ledger, _place.ledger)
	_place.nodes.append(ledger)

func _place_card(card: String, rect: Rect2, tag: String, prompt: String) -> Control:
	var node: Control
	if card.is_empty():
		var hollow := Hollow.new()
		hollow.text = prompt
		node = hollow
	else:
		var offer := ELExpeditionOffer.card(profile, _card_spec(card, tag))
		offer.focus_mode = Control.FOCUS_NONE
		offer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		node = offer
	_put(node, rect)
	_place.nodes.append(node)
	return node

func _ledger_rows(change: Dictionary) -> Array:
	var before := _book_metrics(run.deck)
	var after := _book_metrics(change.active) if not change.is_empty() else before
	var rows := []
	for metric: Array in [["pages", _text("Spells", "Заклинания")], ["creatures", _text("Creatures", "Создания")], ["cheap_creatures", _text("Creatures, 0–3 ether", "Создания за 0–3 эфира")],
		["sorceries", _text("Sorceries", "Колдовство")], ["enchantments", _text("Enchantments", "Чары")], ["charges", _text("Charges per duel", "Заряды на бой")], ["average", _text("Average ether", "Средняя цена")]]:
		var format := "%.1f" if metric[0] == "average" else "%d"
		if metric[0] == "average" and "%.1f" % float(before.average) == "%.1f" % float(after.average) and not is_equal_approx(before.average, after.average): format = "%.2f"
		rows.append([metric[1], format % before[metric[0]], format % after[metric[0]], signf(float(after[metric[0]]) - float(before[metric[0]]))])
	if run.refined():
		var stored := run.reserve.size() if change.is_empty() else (change.reserve as Array).size()
		rows.append([_text("In reserve", "В запасе"), "%d" % run.reserve.size(), "%d" % stored, signf(stored - run.reserve.size())])
	return rows

# --- The stage: road, start, save --------------------------------------------

func _stage_road() -> void:
	var outcome := run.outcome_details()
	if outcome.is_empty(): return
	# What the last room brought, over the sky, out of the road's way.
	var ribbon := Ribbon.new()
	ribbon.name = "EncounterOutcome"
	ribbon.title = str(outcome.get("title", ""))
	ribbon.text = str(outcome.get("description", ""))
	_stage.add_child(ribbon)
	ribbon.fit(_stage.size.x * 0.62)

func _stage_start() -> void:
	_stage_title(_text("Choose who takes the road", "Кто отправится в путь?"))
	_records = ELExpeditionTrials.records()
	_find_books()
	_suggest_trial()
	var top := 48.0
	var saved := ELExpeditionRun.has_open_save()
	if saved:
		var resume := ELExpeditionOffer.line(profile, {"title": _text("Resume expedition", "Продолжить экспедицию"), "body": _text("Return to your saved journey.", "Вернуться к сохранённому походу."), "sign": "rest", "ink": ELExpeditionLook.GOLD})
		resume.name = "ResumeExpedition"
		resume.pressed.connect(func(): resumed.emit())
		_put(resume, Rect2(0, top, _stage.size.x, 52))
		top += 62.0
	var low := 78.0 if not _compact else 62.0
	var gap := 12.0
	var wide := (_stage.size.x - gap * maxf(0, _starters.size() - 1)) / maxf(1, _starters.size())
	var tabs := 64.0
	var height := _stage.size.y - top - low - tabs - 24.0
	var group := {"count": _starters.size()}
	for index in _starters.size():
		var preset := _starters[index]
		var life := ELExpeditionRun._life_cap(profile, preset, 1)
		var template := ELDuelPresets.default_template(profile, str(preset.faction))
		var card := ELExpeditionOffer.card(profile, {"title": str(preset.name), "hero": template, "scale_group": group, "face": ELExpeditionLook.hero_face(profile, template), "sign": "level",
			"ink": ELExpeditionLook.FACTION.get(str(preset.faction), ELExpeditionLook.TITLE),
			"notes": [[_text("%d life · level %d", "%d здоровья · уровень %d") % [life, preset.level], ELExpeditionLook.GOLD]]})
		card.name = "Starter_" + str(preset.id)
		card.picked = index == _starter
		card.pressed.connect(func(): _choose_starter(index))
		_put(card, Rect2(index * (wide + gap), top, wide, height))
	var shelf := Control.new()
	shelf.name = "Books"
	shelf.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_put(shelf, Rect2(0, top + height + 12.0, _stage.size.x, tabs))
	_lay_books()
	var y := _stage.size.y - low
	var third := (_stage.size.x - gap * 2) / 3.0
	var trials := ELExpeditionTrialPicker.new()
	trials.name = "Trials"
	trials.profile = profile
	trials.difficulty = _difficulty
	trials.best = _best_trial()
	trials.picked.connect(func(key: String):
		_difficulty = key
		_difficulty_chosen = true
		trials.difficulty = key
		trials.refresh()
		_draw_info())
	_put(trials, Rect2(0, y, 2 * third + gap, low))
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", _panel_style(10))
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", 3)
	box.add_child(lines)
	lines.add_child(ELExpeditionLook.label(_text("Seed (optional)", "Сид (необязательно)"), 13, ELExpeditionLook.MUTED, false))
	var field := LineEdit.new()
	field.name = "ExpeditionSeed"
	field.text = _seed
	field.placeholder_text = _text("Random route", "Случайный маршрут")
	field.tooltip_text = _text("Enter a seed from 0 to 4294967295 to replay a route.", "Введите сид от 0 до 4294967295, чтобы повторить маршрут.")
	field.accessibility_name = _text("Seed (optional)", "Сид (необязательно)")
	field.max_length = 10
	field.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	field.add_theme_font_size_override("font_size", 16)
	for state: String in ["normal", "focus"]: field.add_theme_stylebox_override(state, ELExpeditionLook.plate(Color("080706"), ELExpeditionLook.GOLD if state == "focus" else ELExpeditionLook.LINE, 8))
	field.text_changed.connect(func(value: String):
		_seed = value
		_draw_info())
	field.text_submitted.connect(func(_value: String): _begin())
	lines.add_child(field)
	_put(box, Rect2(2 * (third + gap), y, third, low))

## What a starting book is made of, in one line.
func _starter_mix(preset: Dictionary) -> String:
	var counts := {"Creature": 0, "Sorcery": 0, "Enchantment": 0}
	for card: String in preset.cards: counts[_spell_class(card)] = int(counts.get(_spell_class(card), 0)) + 1
	return _text("Creatures %d · sorceries %d · enchantments %d", "Создания %d · колдовство %d · чары %d") % [counts.Creature, counts.Sorcery, counts.Enchantment]

# --- Before a journey: the daily road and the journeys behind ----------------

func _day_preset() -> Dictionary: return ELExpeditionDaily.preset(profile, _day)

func _date_text(date: String) -> String:
	var parts := date.split("-")
	return "%s.%s.%s" % [parts[2], parts[1], parts[0]] if _russian else date

func _stage_daily() -> void:
	_day = ELExpeditionDaily.road(profile, ELExpeditionDaily.today())
	_stage_title(_text("Daily road · %s", "Дорога дня · %s") % _date_text(str(_day.date)), {"title": _text("Back", "Назад"), "action": _close_view})
	var preset := _day_preset()
	var top := 48.0
	var side := minf(300.0, _stage.size.x * 0.34)
	var template := ELDuelPresets.default_template(profile, str(preset.faction))
	var card := ELExpeditionOffer.card(profile, {"title": ELExpeditionDaily.deck_title(profile, preset), "hero": template, "face": ELExpeditionLook.hero_face(profile, template), "sign": "level",
		"ink": ELExpeditionLook.FACTION.get(str(preset.faction), ELExpeditionLook.TITLE), "tag": _text("Today's deck, only today", "Колода дня, только сегодня") if preset.has("day") else _text("Today's hero", "Герой дня"), "body": ELExpeditionDaily.deck_way(profile, preset)})
	card.name = "DailyHero"
	card.focus_mode = Control.FOCUS_NONE
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_put(card, Rect2(0, top, side, _stage.size.y - top))
	var left := side + 14.0
	var wide := _stage.size.x - left
	var tall := clampf((_stage.size.y - top) * 0.16, 60.0, 76.0)
	var y := top
	for twist: String in _day.twists:
		var gift := twist not in ELExpeditionDaily.HARDSHIPS
		var row := ELExpeditionOffer.line(profile, {"title": ELExpeditionDaily.title(profile, twist), "body": ELExpeditionDaily.rule(profile, twist), "sign": "win" if gift else "warn", "words": true, "ink": ELExpeditionLook.GOLD if gift else ELExpeditionLook.WARN})
		row.name = "Twist_" + twist
		row.focus_mode = Control.FOCUS_NONE
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_put(row, Rect2(left, y, wide, tall))
		y += tall + 10.0
	var half := (wide - 10.0) * 0.4
	var lines := _text_panel(Rect2(left, y, half, _stage.size.y - y), "DailyRules")
	var tries := ELExpeditionLegacy.history().filter(func(row: Dictionary) -> bool: return row.daily == _day.date)
	if not tries.is_empty():
		lines.add_child(ELExpeditionLook.heading(_text("Your results today", "Ваши результаты сегодня"), 17))
		for row: Dictionary in tries: lines.add_child(ELExpeditionLook.label(_past_result(row) + _points_after(row), 15, ELExpeditionLook.GOLD if row.won else ELExpeditionLook.MUTED))
	lines.add_child(ELExpeditionLook.heading(_text("The same road for everyone", "Одна дорога для всех"), 17))
	lines.add_child(ELExpeditionLook.label(_text("The hero, the route, the opponents and the day's rules are the same for every player until midnight UTC. The daily road opens no decks and earns no medals.", "Герой, маршрут, соперники и правила дня одинаковы у всех игроков до полуночи по UTC. Дорога дня не открывает колоды и не приносит медалей."), 15))
	var board := _text_panel(Rect2(left + half + 10.0, y, wide - half - 10.0, _stage.size.y - y), "DailyBoard")
	board.add_child(ELExpeditionLook.heading(_text("Today's scoreboard", "Таблица дня"), 17))
	_board_rows(board, str(_day.date), true)

func _points_after(row: Dictionary) -> String:
	return " · " + _text("%s points", "очки: %s") % ELExpeditionScore.text(int(row.score)) if int(row.get("score", -1)) >= 0 else ""

## How far somebody came, in few words.
func _reached(row: Dictionary) -> String:
	if row.beyond: return _text("Won the Portal", "Портал пройден")
	if row.won: return _text("Won, then fell", "Победа и гибель") if row.act > ELExpeditionRun.ACTS else _text("Won", "Победа")
	return _text("Act %d, room %d", "Акт %d, комната %d") % [row.act, row.floor]

## A line of cells, each [text, share of the width, ink, right-aligned].
func _table_row(cells: Array, own := false, points := 15) -> Control:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	panel.add_theme_stylebox_override("panel", ELExpeditionLook.plate(Color("3a2b14") if own else Color.TRANSPARENT, ELExpeditionLook.GOLD if own else Color.TRANSPARENT, 4))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	panel.add_child(row)
	for cell: Array in cells:
		var label := ELExpeditionLook.label(str(cell[0]), points, cell[2], false)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.size_flags_stretch_ratio = cell[1]
		label.custom_minimum_size.x = 1
		label.clip_text = true
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		# Points are never cut short.
		if cell.size() > 3 and cell[3]:
			label.custom_minimum_size.x = 46
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(label)
	return panel

## A scoreboard of the server as rows of `into`; a short one beside the day's road.
func _board_rows(into: VBoxContainer, day: String, short := false) -> void:
	var told: Dictionary = rivals.board(day) if rivals != null else {"error": true}
	var note := ""
	if told.has("error"): note = _text("The scoreboard cannot be reached now. Your results are kept and go out later.", "Таблица сейчас недоступна. Ваши результаты сохранены и отправятся позже.")
	elif told.is_empty(): note = _text("Asking the server…", "Запрос к серверу…")
	elif told.rows.is_empty(): note = _text("Nobody has finished this road yet. Be the first.", "Этот путь ещё никто не завершил. Станьте первым.") if not day.is_empty() else _text("No finished journeys yet.", "Завершённых походов пока нет.")
	if not note.is_empty():
		var line := ELExpeditionLook.label(note, 15, ELExpeditionLook.MUTED)
		line.name = "BoardNote"
		into.add_child(line)
		return
	into.add_theme_constant_override("separation", 1)
	if not short:
		into.add_child(_table_row([["№", 0.5, ELExpeditionLook.MUTED], [_text("Player", "Игрок"), 2.2, ELExpeditionLook.MUTED], [_text("Points", "Очки"), 1.0, ELExpeditionLook.MUTED, true], [_text("How far", "Докуда"), 2.6, ELExpeditionLook.MUTED], [_text("Deck", "Колода"), 2.8, ELExpeditionLook.MUTED], [_text("Difficulty", "Сложность"), 1.6, ELExpeditionLook.MUTED]], false, 13))
	for index in told.rows.size():
		var row: Dictionary = told.rows[index]
		var ink := ELExpeditionLook.GOLD if row.won else ELExpeditionLook.INK
		var cells := [[str(index + 1), 0.6 if short else 0.5, ELExpeditionLook.MUTED], [row.name, 2.6 if short else 2.2, ELExpeditionLook.INK], [ELExpeditionScore.text(row.score), 1.0, ink, true], [_reached(row), 2.6, ink]]
		if not short: cells.append_array([[_past_name(row), 2.8, ELExpeditionLook.INK], [ELExpeditionTrials.title(profile, str(ELExpeditionTrials.LEVELS[row.trial])), 1.6, ELExpeditionLook.MUTED]])
		var line := _table_row(cells, row.you)
		line.name = "Row_%d" % index
		into.add_child(line)
	if not told.own.is_empty() and told.own.place > told.rows.size():
		into.add_child(_table_row([[str(told.own.place), 0.5, ELExpeditionLook.MUTED], [ELExpeditionRivals.saved_name(), 2.2, ELExpeditionLook.INK], [ELExpeditionScore.text(told.own.score), 1.0, ELExpeditionLook.GOLD, true], ["", 2.6 if short else 7.0, ELExpeditionLook.INK]], true))

func _stage_board() -> void:
	_stage_title(_text("Records", "Рекорды"), {"title": _text("Back", "Назад"), "action": _close_view})
	var at := 0.0
	var tabs := [["today", _text("Today's road", "Дорога дня")], ["roads", _text("Best journeys", "Лучшие походы")], ["days", _text("My daily roads", "Мои дороги дня")]]
	for tab: Array in tabs:
		var button := _button(tab[1], "Board_" + tab[0], func():
			_board = tab[0]
			_refresh(), 16)
		if tab[0] == _board:
			button.add_theme_color_override("font_color", ELExpeditionLook.GOLD)
			button.add_theme_stylebox_override("normal", ELExpeditionLook.plate(Color("3a2b14"), ELExpeditionLook.GOLD, 10))
		var wide := (_stage.size.x - 20.0) / tabs.size()
		_put(button, Rect2(at, 48, wide, 38))
		at += wide + 10.0
	var lines := _text_panel(Rect2(0, 96, _stage.size.x, _stage.size.y - 96), "BoardPanel")
	if _board != "days":
		_board_rows(lines, ELExpeditionDaily.today() if _board == "today" else ELExpeditionRivals.ROADS)
		return
	var days := ELExpeditionLegacy.days()
	if days.is_empty():
		lines.add_child(ELExpeditionLook.label(_text("You have not finished a daily road yet. Every day you walk one, it is entered here with how far you came.", "Вы ещё не завершили ни одной дороги дня. Каждый такой поход появится здесь: дата и докуда вы дошли."), 16, ELExpeditionLook.MUTED))
		return
	lines.add_theme_constant_override("separation", 1)
	lines.add_child(_table_row([[_text("Date", "Дата"), 1.3, ELExpeditionLook.MUTED], [_text("How far", "Докуда"), 2.5, ELExpeditionLook.MUTED], [_text("Points", "Очки"), 0.9, ELExpeditionLook.MUTED, true], [_text("Tries", "Попытки"), 0.9, ELExpeditionLook.MUTED, true], [_text("Deck", "Колода"), 2.6, ELExpeditionLook.MUTED], [_text("Stopped by", "Кто остановил"), 2.4, ELExpeditionLook.MUTED]], false, 13))
	for index in days.size():
		var day: Dictionary = days[index]
		var ink := ELExpeditionLook.GOLD if day.won else ELExpeditionLook.INK
		var line := _table_row([[_date_text(day.date), 1.3, ELExpeditionLook.INK], [_reached(day), 2.5, ink], [ELExpeditionScore.text(day.score) if day.score >= 0 else "—", 0.9, ink, true], [str(day.tries), 0.9, ELExpeditionLook.MUTED, true], [_past_name(day), 2.6, ELExpeditionLook.INK], ["—" if day.beyond or (day.won and day.act <= ELExpeditionRun.ACTS) else day.foe, 2.4, ELExpeditionLook.MUTED]], day.date == ELExpeditionDaily.today())
		line.name = "Day_%d" % index
		lines.add_child(line)

func _info_board() -> void:
	var days := ELExpeditionLegacy.days()
	if _board == "days":
		_title(_text("My daily roads", "Мои дороги дня"))
		var best := {}
		for day: Dictionary in days:
			if best.is_empty() or day.score > best.score: best = day
		_say(_text("Days on the road: %d", "Дней в пути: %d") % days.size(), 16)
		_say(_text("Roads won: %d", "Побед: %d") % days.filter(func(day: Dictionary) -> bool: return day.won).size(), 16)
		if not best.is_empty() and best.score >= 0: _say(_text("Best result: %s points, %s", "Лучший результат: %s, %s") % [ELExpeditionScore.text(best.score), _date_text(best.date)], 16, ELExpeditionLook.GOLD)
		_say(_text("Each day shows your best try.", "Для каждого дня показана лучшая попытка."), 14, ELExpeditionLook.MUTED)
	else:
		var told: Dictionary = rivals.board(ELExpeditionDaily.today() if _board == "today" else ELExpeditionRivals.ROADS) if rivals != null else {}
		_title(_text("Daily road · %s", "Дорога дня · %s") % _date_text(ELExpeditionDaily.today()) if _board == "today" else _text("Best journeys", "Лучшие походы"))
		if not told.get("own", {}).is_empty(): _say(_text("Your place: %d of %d", "Ваше место: %d из %d") % [told.own.place, maxi(told.own.place, told.total)], 18, ELExpeditionLook.GOLD, "OwnPlace")
		elif told.has("rows"): _say(_text("Players: %d. You are not among them yet.", "Игроков: %d. Вас среди них пока нет.") % told.total, 16)
		_say(_text("Only your best result counts. A journey enters the table when it ends, won or lost.", "Считается только ваш лучший результат. Поход попадает в таблицу, когда завершён, победой или поражением."), 15)
	_say(_text("Points: %d for a room passed, %d for a duel won and up to %d more for a quick one, %d for an elite, %d, %d and %d for the guardians, %d for the whole road. Every trial adds %d%%.", "Очки: %d за пройденную комнату, %d за выигранный бой и до %d сверху за быструю победу, %d за элиту, %d, %d и %d за стражей, %d за весь путь. Каждое испытание добавляет %d%%.")
		% [ELExpeditionScore.ROOM, ELExpeditionScore.WIN, (ELExpeditionScore.SWIFT_ROUNDS - 1) * ELExpeditionScore.SWIFT, ELExpeditionScore.ELITE, ELExpeditionScore.GUARDIAN, ELExpeditionScore.GUARDIAN * 2, ELExpeditionScore.GUARDIAN * 3, ELExpeditionScore.ROAD, ELExpeditionScore.TRIAL_PERCENT], 14, ELExpeditionLook.MUTED, "ScoreRules")
	if _board != "roads": _act(_text("Go to the daily road", "К дороге дня"), "GoDaily", func():
		_view = "daily"
		_refresh(), true)

func _begin_daily() -> void:
	if run != null or _day.is_empty() or _dialog.visible: return
	var launch := func(): daily_started.emit(str(_day.date))
	if not ELExpeditionRun.has_open_save():
		launch.call()
		return
	_ask(_text("Take the daily road?", "Отправиться по дороге дня?"), _text("This replaces your saved expedition.", "Новая экспедиция заменит сохранённую."),
		_text("Replace checkpoint", "Заменить сохранение"), _text("Keep saved expedition", "Оставить сохранение"), launch)

func _past_entry() -> Dictionary: return _past[_past_at] if _past_at < _past.size() else {}

func _past_name(row: Dictionary) -> String:
	var preset := ELDuelPresets.find(ELExpeditionRun.books(profile), row.preset)
	if ELExpeditionDayDecks.DECKS.has(row.get("day_deck", "")) and not preset.is_empty(): preset = ELExpeditionDayDecks.dress(profile, preset, row.day_deck)
	if preset.has("day"): return ELExpeditionDaily.deck_title(profile, preset)
	return ELExpeditionBooks.full_name(profile, preset) if not preset.is_empty() else str(row.preset)

func _past_result(row: Dictionary) -> String:
	if row.beyond: return _text("Won, and the Portal's keeper defeated", "Победа, и хранительница Портала повержена")
	if row.won: return _text("Won, fell beyond the Portal", "Победа, гибель за Порталом") if row.act > ELExpeditionRun.ACTS else _text("Won", "Победа")
	return _text("Fell in act %d, room %d: %s", "Гибель в акте %d, комната %d: %s") % [row.act, row.floor, row.foe]

## Other players' heroes, and the nickname under which one's own go out.
func _stage_rivals() -> void:
	_stage_title(_text("Rivals on the road", "Соперники в пути"), {"title": _text("Back", "Назад"), "action": _close_view})
	var lines := _text_panel(Rect2(0, 48, _stage.size.x, _stage.size.y - 48), "RivalsPanel")
	lines.add_theme_constant_override("separation", 12)
	lines.add_child(ELExpeditionLook.label(_text("An act's gate may be held by a hero who beat its guardian before, with the deck, relics and bonuses they had then. They bear their player's name, and you can scout them like any guardian.", "Врата акта может держать герой, который уже победил его стража, — с той же колодой, реликвиями и усилениями. Он носит имя своего игрока, и его можно разведать, как любого стража."), 18))
	lines.add_child(ELExpeditionLook.label(_text("The game first repeats that hero's whole journey from its choices. A card, relic or bonus that was never on offer cannot come along.", "Сначала игра повторяет весь путь этого героя по его решениям. Карта, реликвия или усиление, которых ему не предлагали, сюда не попадут."), 16, ELExpeditionLook.MUTED))
	var state := ELExpeditionLook.label(_text("Your name on the road: %s", "Ваше имя в пути: %s") % ELExpeditionRivals.saved_name(), 18, ELExpeditionLook.TITLE)
	state.name = "RivalsState"
	lines.add_child(state)
	if rivals != null and rivals.nickname.is_empty(): lines.add_child(ELExpeditionLook.label(_text("The server has not confirmed it yet. Your heroes go out once it has.", "Сервер его ещё не подтвердил. Ваши герои отправятся в путь после этого."), 16, ELExpeditionLook.MUTED))
	else: lines.add_child(ELExpeditionLook.label(_text("It is the nickname of the rated games. Deleting it there removes your heroes and results from the server too.", "Это имя из рейтинговых игр. Если удалить его там, с сервера исчезнут и ваши герои, и результаты."), 16, ELExpeditionLook.MUTED))

func _unnamed() -> bool: return run == null and rivals != null and rivals.needs_name()

## Before the first journey: the name this player's heroes will bear.
func _stage_name() -> void:
	_stage_title(_text("What is your name, traveller?", "Как вас зовут, путник?"))
	var lines := _text_panel(Rect2(0, 48, _stage.size.x, _stage.size.y - 48), "NamePanel")
	lines.add_theme_constant_override("separation", 14)
	lines.add_child(ELExpeditionLook.label(_text("Your heroes who beat an act's guardian will appear to other players under this name, and theirs may stand in your way. Your results enter the scoreboard under it too.", "Ваши герои, победившие стража акта, будут встречаться другим игрокам под этим именем, а их герои могут встать на вашем пути. Под ним же ваши результаты попадут в таблицу рекордов."), 18))
	var state := ELExpeditionLook.label(rivals.refused if not rivals.refused.is_empty() else _text("3 to 16 letters and digits. The rated games use the same name.", "От 3 до 16 букв и цифр. Это же имя используется в рейтинговых играх."), 16, ELExpeditionLook.MUTED if rivals.refused.is_empty() else ELExpeditionLook.WARN)
	state.name = "NameState"
	if _wanted_name.is_empty(): _wanted_name = ELExpeditionRivals.clean_name(ELLadder.table_name())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var field := LineEdit.new()
	field.name = "NameField"
	field.placeholder_text = _text("Name", "Имя")
	field.accessibility_name = field.placeholder_text
	field.max_length = ELExpeditionRivals.LONGEST_NAME
	field.text = _wanted_name
	field.custom_minimum_size = Vector2(280, 44)
	field.add_theme_font_size_override("font_size", 19)
	for look: String in ["normal", "focus"]: field.add_theme_stylebox_override(look, ELExpeditionLook.plate(Color("080706"), ELExpeditionLook.GOLD if look == "focus" else ELExpeditionLook.LINE, 8))
	var take := _button(_text("Set out", "В путь"), "NameTake", func(): pass, 18)
	take.custom_minimum_size = Vector2(150, 44)
	take.disabled = _wanted_name.strip_edges().length() < 3
	field.text_changed.connect(func(value: String):
		_wanted_name = value
		take.disabled = value.strip_edges().length() < 3)
	var ask := func() -> void:
		if take.disabled: return
		take.disabled = true
		var why: String = await rivals.take_name(_wanted_name)
		if not why.is_empty() and is_instance_valid(state) and is_instance_valid(take):
			state.text = why
			state.add_theme_color_override("font_color", ELExpeditionLook.WARN)
			take.disabled = false
	take.pressed.connect(ask)
	field.text_submitted.connect(func(_value: String): ask.call())
	# The field would keep Esc for itself.
	field.gui_input.connect(func(event: InputEvent):
		if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
			field.accept_event()
			left.emit())
	row.add_child(field)
	row.add_child(take)
	lines.add_child(row)
	lines.add_child(state)
	field.grab_focus.call_deferred()

func _stage_history() -> void:
	_past = ELExpeditionLegacy.history()
	_past_at = clampi(_past_at, 0, maxi(0, _past.size() - 1))
	_stage_title(_text("Past journeys", "Прошлые походы"), {"title": _text("Back", "Назад"), "action": _close_view})
	var area := Rect2(0, 48, _stage.size.x, _stage.size.y - 48)
	if _past.is_empty():
		_text_panel(area, "HistoryEmpty").add_child(ELExpeditionLook.label(_text("No journey has ended yet. Won or lost, the last 50 will be kept here.", "Ни один поход ещё не завершён. Здесь останутся последние 50, и победы, и поражения."), 17))
		return
	var room := _scroll_area(area)
	var tall := 62.0 if not _compact else 54.0
	for index in _past.size():
		var row: Dictionary = _past[index]
		var preset := ELDuelPresets.find(ELExpeditionRun.books(profile), row.preset)
		var line := ELExpeditionOffer.line(profile, {"title": _past_name(row) + " · " + _difficulty_name(row.difficulty), "body": (_text("Daily road", "Дорога дня") + " · " if not row.daily.is_empty() else "") + _date_text(Time.get_date_string_from_unix_time(row.when)) + " · " + _past_result(row) + _points_after(row), "sign": "win" if row.won else "fight",
			"ink": ELExpeditionLook.FACTION.get(str(preset.get("faction", "")), ELExpeditionLook.TITLE)})
		line.name = "Past_%d" % index
		line.picked = index == _past_at
		line.pressed.connect(func():
			_past_at = index
			for other in _past.size(): (room.get_node("Past_%d" % other) as ELExpeditionOffer).picked = other == index
			_select({}))
		_put(line, Rect2(6, 6 + index * (tall + 8.0), area.size.x, tall), room)
	room.custom_minimum_size.y = _past.size() * (tall + 8.0)

func _info_past() -> void:
	var row := _past_entry()
	if row.is_empty(): return
	if str(_selected.get("kind", "")) == "page":
		_card_lines(str(_selected.id))
		var preset := ELDuelPresets.find(ELExpeditionRun.books(profile), row.preset)
		for key: Variant in row.marks.get(str(_selected.id), []):
			if ELExpeditionBuilds.valid(key): _say(ELExpeditionBuilds.line(profile, str(preset.get("faction", "")), key, str(_selected.id)), 15, INSCRIBED)
		return
	_title(_past_name(row), ELExpeditionLook.TITLE, null, _difficulty_name(row.difficulty))
	_say(_past_result(row), 16, ELExpeditionLook.GOLD if row.won else ELExpeditionLook.WARN, "PastResult")
	if row.has("score"): _say(_text("Score: %s", "Счёт: %s") % ELExpeditionScore.text(row.score), 16, ELExpeditionLook.GOLD)
	var reader := ELExpeditionRun.new()
	reader.profile = profile
	var grown := reader._read_champion(row.champion)
	if not grown.is_empty(): _say(_text("Champion: %s", "Чемпион: %s") % ELEncyclopaedia.name(profile, grown.card) + " +%d/+%d" % [int(grown.power), int(grown.toughness)], 15, ELExpeditionLook.GOLD)
	var relics: PackedStringArray = []
	for id: String in row.relics: relics.append(str(ELExpeditionContent.relic(profile, id, true, true).get("title", id)))
	if not relics.is_empty(): _say(_text("Relics: %s", "Реликвии: %s") % ", ".join(relics), 15)
	if row.shards > 0: _say(_text("Portal Shards: %d of 3", "Осколки Портала: %d из 3") % row.shards, 15, SHARD)
	_say(_text("Seed %d", "Сид %d") % row.seed, 14, ELExpeditionLook.MUTED)
	if not row.daily.is_empty(): _act(_text("Copy the result", "Скопировать результат"), "CopyResult", func(): DisplayServer.clipboard_set(_shared_result(row)))
	else: _act(_text("Copy the seed", "Скопировать сид"), "CopySeed", func(): DisplayServer.clipboard_set(str(row.seed)))

func _shared_result(row: Dictionary) -> String:
	return "\n".join([_text("Ether Expedition, daily road %s", "Эфирная экспедиция, дорога дня %s") % _date_text(row.daily), "%s · %s" % [_past_name(row), _difficulty_name(row.difficulty)], _past_result(row) + _points_after(row)])

func _best_trial() -> int:
	return ELExpeditionTrials.best_of(str(_starters[_starter].id)) if _starter < _starters.size() else -1

func _preset() -> Dictionary: return _hero_books[_book]

func _find_books() -> void:
	_hero_books.clear()
	if _starters.is_empty(): return
	_hero_books.append(_starters[_starter])
	_hero_books.append_array(ELExpeditionBooks.of(profile, _starters[_starter]))
	_book = clampi(_book, 0, _hero_books.size() - 1)

## The picked hero's books in a row; a closed one can be read but not taken.
func _lay_books() -> void:
	var shelf := _stage.get_node_or_null("Books") as Control
	if shelf == null: return
	for child: Node in shelf.get_children():
		shelf.remove_child(child)
		child.queue_free()
	var gap := 12.0
	var wide := (shelf.size.x - gap * maxf(0, _hero_books.size() - 1)) / maxf(1, _hero_books.size())
	for index in _hero_books.size():
		var id := str(_hero_books[index].id)
		var open := ELExpeditionBooks.is_open(_hero_books[index])
		var won := int(_records.get(id, -1))
		var spec := {"title": ELExpeditionBooks.title(profile, id), "body": ELExpeditionBooks.way(profile, id), "reason": ELExpeditionBooks.key_text(profile, _hero_books[index]),
			"icon": _spell_icon(_cover(_hero_books[index])), "sign": "book", "ink": ELExpeditionLook.FACTION.get(str(_hero_books[index].faction), ELExpeditionLook.TITLE), "disabled": not open}
		if won >= 0: spec.title += " · " + ELExpeditionTrials.title(profile, str(ELExpeditionTrials.LEVELS[won]))
		var tab := ELExpeditionOffer.line(profile, spec)
		tab.name = "Book_" + id
		tab.picked = index == _book
		tab.pressed.connect(func(): _choose_book(index))
		_put(tab, Rect2(index * (wide + gap), 0, wide, shelf.size.y), shelf)

## The spell on a book's cover: the one it has most of, a creature before others.
func _cover(preset: Dictionary) -> String:
	if not str(preset.get("cover", "")).is_empty(): return str(preset.cover)
	var result: String = preset.cards[0]
	for card: String in preset.cards:
		var more: int = preset.cards.count(card) - preset.cards.count(result)
		if more > 0 or (more == 0 and ELExpeditionBuilds.is_creature(profile, card) and not ELExpeditionBuilds.is_creature(profile, result)): result = card
	return result

func _choose_book(index: int) -> void:
	_book = index
	_selected = {}
	for other in _hero_books.size(): (_stage.get_node("Books/Book_" + str(_hero_books[other].id)) as ELExpeditionOffer).picked = other == index
	_draw_dock()
	_draw_info()
	if Input.is_action_pressed("ui_accept"): _focus_commit()

## The next road for this hero: one step beyond the hardest one won.
## The difficulty a new journey would have now.
func trial() -> int: return maxi(0, ELExpeditionTrials.LEVELS.find(_difficulty))

func _suggest_trial() -> void:
	if not _difficulty_chosen: _difficulty = str(ELExpeditionTrials.LEVELS[clampi(_best_trial() + 1, 0, ELExpeditionTrials.LEVELS.size() - 1)])

func _choose_starter(index: int) -> void:
	if index != _starter: _book = 0
	_starter = index
	_find_books()
	_lay_books()
	_suggest_trial()
	var trials := _stage.get_node_or_null("Trials") as ELExpeditionTrialPicker
	if trials != null:
		trials.difficulty = _difficulty
		trials.best = _best_trial()
		trials.refresh()
	_selected = {}
	for other in _starters.size(): (_stage.get_node("Starter_" + str(_starters[other].id)) as ELExpeditionOffer).picked = other == index
	_draw_dock()
	_draw_info()
	if Input.is_action_pressed("ui_accept"): _focus_commit()

func _begin() -> void:
	if run != null or _starters.is_empty() or _dialog.visible or not ELExpeditionBooks.is_open(_preset()): return
	var number := _read_seed(_seed)
	if number == INVALID_SEED: return
	var launch := func(): started.emit(str(_preset().id), number, _difficulty)
	if not ELExpeditionRun.has_open_save():
		launch.call()
		return
	_ask(_text("Start a new expedition?", "Начать новую экспедицию?"), _text("This replaces your saved expedition.", "Новая экспедиция заменит сохранённую."),
		_text("Replace checkpoint", "Заменить сохранение"), _text("Keep saved expedition", "Оставить сохранение"), launch)

func _stage_save() -> void:
	_stage_title(_text("Checkpoint pending", "Сохранение не завершено"))
	var scene := Scene.new()
	_set_scene(scene, "camp")
	scene.text = _text("Your current progress is held in memory. Retry saving to continue. Main menu also retries the save and stays here if it cannot finish.", "Текущий прогресс хранится в памяти. Повторите сохранение, чтобы продолжить. Выход в главное меню тоже повторит сохранение; при ошибке этот экран останется открыт.") if run != null and run.refined() \
		else _text("Retry to keep your progress. Leaving returns you to the last saved checkpoint.", "Повторите сохранение, чтобы продолжить. Если выйти, игра вернётся к последнему сохранению.")
	_put(scene, Rect2(0, 48, _stage.size.x, _stage.size.y - 48))

## A question over everything. Escape and the first button keep things as they are.
func _ask(title: String, text: String, yes: String, no: String, action: Callable) -> void:
	for child: Node in _dialog.get_children():
		_dialog.remove_child(child)
		child.queue_free()
	var focus := _focus_name()
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _kit.panel_style("frame", Vector4(34, 28, 34, 30)) if _kit != null else _panel_style(26))
	_dialog.add_child(panel)
	var lines := VBoxContainer.new()
	lines.custom_minimum_size.x = 470
	lines.add_theme_constant_override("separation", 14)
	panel.add_child(lines)
	lines.add_child(ELExpeditionLook.heading(title, 24))
	lines.add_child(ELExpeditionLook.label(text, 17))
	var error := ELExpeditionLook.label("", 16, ELExpeditionLook.WARN)
	error.name = "ReplacementError"
	error.hide()
	lines.add_child(error)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	lines.add_child(actions)
	var close := func():
		_dialog.hide()
		_focus_named(focus)
	var cancel := _button(no, "DialogCancel", close)
	var confirm := _button(yes, "DialogConfirm", func(): if _dialog.visible: action.call())
	confirm.add_theme_color_override("font_color", ELExpeditionLook.WARN)
	for button: Button in [cancel, confirm]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size.y = 46
		actions.add_child(button)
	for ends: Array in [[cancel, confirm], [confirm, cancel]]:
		var other: NodePath = ends[0].get_path_to(ends[1])
		for side: String in ["focus_next", "focus_previous", "focus_neighbor_left", "focus_neighbor_right"]: ends[0].set(side, other)
		for side: String in ["focus_neighbor_top", "focus_neighbor_bottom"]: ends[0].set(side, NodePath("."))
	_dialog.show()
	# Wrapped text asks for a very tall box until it knows its width, and a
	# container never gives height back by itself.
	var settle := func():
		panel.reset_size()
		panel.position = ((_dialog.size - panel.size) * 0.5).round()
	panel.minimum_size_changed.connect(settle, CONNECT_DEFERRED)
	settle.call()
	cancel.grab_focus(not _keyed)

# --- The stage: spellbook ----------------------------------------------------

## The whole book as its own cost curve: each column is a price in ether, each
## spell in it a page. Behind the other tabs: what is carried, and the run.
func _stage_book() -> void:
	_stage_title(_text("Your deck", "Ваша колода"), {"title": _text("Back", "Назад"), "action": _show_book.bind(false)})
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	_put(tabs, Rect2(0, 44, _stage.size.x, 34))
	for entry: Array in [["spells", _text("Spells", "Заклинания")], ["gear", _text("Relics and powers", "Реликвии и силы")], ["run", _text("The run", "Поход")]]:
		var tab := _button(entry[1], "Tab_" + entry[0], func():
			_tab = entry[0]
			_refresh()
			_focus_named("Tab_" + entry[0]), 15)
		tab.custom_minimum_size = Vector2(130, 34)
		if _tab == entry[0]: tab.add_theme_color_override("font_color", ELExpeditionLook.GOLD)
		tabs.add_child(tab)
	var area := Rect2(0, 86, _stage.size.x, _stage.size.y - 86)
	match _tab:
		"gear": _book_gear(area)
		"run": _book_run(area)
		_: _book_spells(area)

func _text_panel(area: Rect2, key: String) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.name = key
	panel.add_theme_stylebox_override("panel", _panel_style(14))
	_put(panel, area)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	panel.add_child(scroll)
	var lines := VBoxContainer.new()
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lines.add_theme_constant_override("separation", 6)
	scroll.add_child(lines)
	return lines

func _book_spells(area: Rect2) -> void:
	var side := 236.0
	_hero_panel(Rect2(area.position, Vector2(side, area.size.y)))
	var field := Rect2(area.position.x + side + 12, area.position.y, area.size.x - side - 12, area.size.y)
	var curve := CostCurve.new()
	curve.name = "BookCostCurve"
	curve.profile = profile
	curve.cards = run.deck
	curve.opening = run.opening_spell if run.practiced() else ""
	curve.marks = _page_marks()
	curve.picked.connect(func(card: String): _select({"kind": "page", "id": card}))
	_put(curve, field)

func _hero_panel(area: Rect2) -> void:
	var lines := _text_panel(area, "HeroDetails")
	var hero := run.hero_details()
	var face := ELExpeditionLook.hero_face(profile, ELDuelPresets.default_template(profile, str(run.preset.get("faction", ""))))
	if face != null and not _compact:
		var picture := ELExpeditionLook.image(face, Vector2(150, 105))
		picture.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		lines.add_child(picture)
	lines.add_child(ELExpeditionLook.heading(str(run.preset.name), 19))
	lines.add_child(ELExpeditionLook.label(_text("Level %d in the next duel", "Уровень %d в следующем бою") % int(hero.level), 14, ELExpeditionLook.GOLD))
	var code := str(hero.get("specialization", "NONE"))
	var specialization: Dictionary = profile.table("HeroesSpecs").get(code, {})
	if code != "NONE" and not specialization.is_empty():
		var title := profile.text(str(specialization.get("Name", code))).strip_edges()
		lines.add_child(_wiki_link(title, "HeroSpecialization", "spec-" + code.to_lower(), _text("Read this specialization's effect in the wiki.", "Открыть описание специализации в вики."), ELExpeditionLook.TITLE))
	var skills: Dictionary = hero.get("skills", {})
	for skill: String in skills:
		var rank := int(skills[skill])
		var title := _hero_skill_title(skill, rank)
		var hint := ELHeroSkills.tooltip(profile, skill, rank).split("\n")
		if not hint.is_empty(): hint[0] = title
		lines.add_child(_wiki_link(_text("%s · rank %d", "%s · ступень %d") % [title, rank + 1], "HeroSkill_" + skill, "skill-" + skill.to_lower(), "\n".join(hint), ELExpeditionLook.INK))
	var stats := _book_metrics(run.deck)
	lines.add_child(HSeparator.new())
	for entry: Array in [[_text("Creatures", "Создания"), stats.creatures], [_text("Sorceries", "Колдовство"), stats.sorceries], [_text("Enchantments", "Чары"), stats.enchantments]]:
		lines.add_child(ELExpeditionLook.label("%s: %d" % entry, 14, ELExpeditionLook.MUTED))
	lines.add_child(ELExpeditionLook.label(_text("Each card can be cast %d times per duel.", "Каждую карту можно применить за бой: %d.") % run.charges_per_page(), 14, ELExpeditionLook.MUTED))

func _wiki_link(text: String, key: String, page: String, hint: String, ink: Color) -> LinkButton:
	var link := LinkButton.new()
	link.name = key
	link.text = text
	link.focus_mode = Control.FOCUS_ALL
	link.tooltip_text = hint
	link.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	link.add_theme_font_size_override("font_size", 15)
	link.add_theme_color_override("font_color", ink)
	link.pressed.connect(func():
		var wiki := ELWikiScreen.open(self, page, text)
		wiki.tree_exited.connect(link.grab_focus.bind(not _keyed), CONNECT_ONE_SHOT | CONNECT_DEFERRED))
	return link

func _entry(lines: VBoxContainer, icon: Texture2D, title: String, ink: Color, texts: Array, key := "") -> void:
	var row := HBoxContainer.new()
	if not key.is_empty(): row.name = key
	row.add_theme_constant_override("separation", 12)
	lines.add_child(row)
	if icon != null: row.add_child(ELExpeditionLook.image(icon, Vector2(48, 48)))
	else: row.add_child(ELExpeditionLook.Sign.make("level", 48))
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 2)
	row.add_child(words)
	words.add_child(ELExpeditionLook.heading(title, 17, ink))
	for text: Array in texts:
		if not str(text[0]).is_empty(): words.add_child(ELExpeditionLook.label(str(text[0]), 14, text[1]))

func _book_gear(area: Rect2) -> void:
	var half := (area.size.x - 12.0) * 0.5
	var relics := _text_panel(Rect2(area.position, Vector2(half, area.size.y)), "RelicPanel")
	relics.add_child(ELExpeditionLook.heading(_text("Relics", "Реликвии"), 19))
	var owned := run.relic_details() if run.expanded() else []
	for relic: Dictionary in owned: _entry(relics, ELExpeditionLook.item_icon(str(relic.id)), str(relic.title), Color("c9a2ea"), [[relic.description, ELExpeditionLook.INK], [relic.get("context", ""), ELExpeditionLook.GOLD]])
	if owned.is_empty(): relics.add_child(ELExpeditionLook.label(_text("No relics collected yet.", "Реликвий пока нет."), 15, ELExpeditionLook.MUTED))
	var other := _text_panel(Rect2(area.position + Vector2(half + 12, 0), Vector2(half, area.size.y)), "PowerPanel")
	other.add_child(ELExpeditionLook.heading(_text("Powers, school and gear", "Силы, школа и снаряжение"), 19))
	var count := other.get_child_count()
	if run.evolved():
		for legacy: Dictionary in run.keystone_details(): _entry(other, ELExpeditionLook.item_icon(str(legacy.id)), str(legacy.title), Color("f3bd5e"), [[legacy.description, ELExpeditionLook.INK], [legacy.get("context", ""), ELExpeditionLook.GOLD]])
	for power: Dictionary in run.ability_details():
		_entry(other, _power_icon(power), str(power.title), Color("f3bd5e"), [[power.status, ELExpeditionLook.GOOD if bool(power.prepared) else ELExpeditionLook.MUTED], [power.description, ELExpeditionLook.INK], [power.get("context", ""), ELExpeditionLook.MUTED]], "PowerDetail_" + str(power.id))
	var study := run.study_details()
	if not study.is_empty():
		var names: PackedStringArray = []
		for code: String in study.get("cards", []): names.append(ELEncyclopaedia.name(profile, code))
		_entry(other, _spell_icon(str(study.cards[0])) if not study.get("cards", []).is_empty() else null, str(study.title), Color("86bccb"), [[study.description, ELExpeditionLook.INK], [", ".join(names), ELExpeditionLook.MUTED]], "StudyIdentity")
	for held: Array in [[run.field_artifact_details(), "FieldArtifactDetails"], [run.artifact_project_details(), "ArtifactProjectDetails"]]:
		var artifact: Dictionary = held[0]
		if artifact.is_empty(): continue
		_entry(other, ELExpeditionLook.item_icon(str(artifact.id)), str(artifact.title), Color("8fd3ff"), [[_charge_text(artifact, int(artifact.get("charges", -1))), ELExpeditionLook.GOLD], [artifact.description, ELExpeditionLook.INK], [artifact.get("completion", ""), ELExpeditionLook.MUTED]], held[1])
	for name: String in [run.keepsake_artifact, run.borrowed_artifact]:
		if not name.is_empty(): _entry(other, _spell_icon(str(profile.table("Artefacts").get(name, {}).get("SpellType", ""))), ELMapPickups.artifact_title(profile, name), Color("8fd3ff"), [[_charm_text(name), ELExpeditionLook.INK]])
	if other.get_child_count() == count: other.add_child(ELExpeditionLook.label(_text("Guardians teach powers. Win their duels to learn one.", "Силам учат стражи. Победите их, чтобы получить одну."), 15, ELExpeditionLook.MUTED))

func _charm_text(name: String) -> String:
	return _text("One charge per duel for the whole expedition.", "Один заряд на каждый бой до конца экспедиции.") if name == run.keepsake_artifact else _text("Lent for the next duel only: one charge.", "Одолжен только на следующий бой: один заряд.")

func _charge_text(artifact: Dictionary, charges: int) -> String:
	if charges < 0: return _text("Unfinished · %d charges when completed", "Не собран · Зарядов после сборки: %d") % int(artifact.capacity)
	return _text("Charges: %d / %d", "Заряды: %d / %d") % [charges, int(artifact.capacity)] + (" · " + _text("Depleted", "Разряжен") if charges == 0 else "")

func _book_run(area: Rect2) -> void:
	var lines := _text_panel(area, "BattleReadiness")
	_duel_lines(lines)
	var effects := run.journey_effects()
	if not effects.is_empty():
		lines.add_child(ELExpeditionLook.heading(_text("Along the way", "В пути"), 19))
		for effect: String in effects: lines.add_child(ELExpeditionLook.label(effect, 15))
	if run.balanced(): lines.add_child(ELExpeditionLook.label(_text("Difficulty: %s", "Сложность: %s") % _difficulty_name(run.difficulty), 15, ELExpeditionLook.MUTED))
	lines.add_child(ELExpeditionLook.label(_text("Seed: %d", "Сид: %d") % run.seed_value, 15, ELExpeditionLook.MUTED))

## What the hero brings to the next duel, line by line.
func _duel_lines(lines: VBoxContainer) -> void:
	if not run.balanced() or run.finished(): return
	var preview := run.battle_preview()
	lines.add_child(ELExpeditionLook.heading(_text("Next duel · hero level %d", "Следующий бой · уровень героя %d") % int(preview.level), 19))
	lines.add_child(ELExpeditionLook.label(_text("Base level %d", "Базовый уровень %d") % int(preview.base_level), 15, ELExpeditionLook.MUTED))
	for bonus: String in preview.bonus_lines: lines.add_child(ELExpeditionLook.label(bonus, 15, ELExpeditionLook.GOOD))
	for line: String in preview.get("build_lines", []): lines.add_child(ELExpeditionLook.label(line, 14, INSCRIBED))
	var opening := run.opening_details() if run.practiced() else {}
	if not opening.is_empty():
		lines.add_child(ELExpeditionLook.label(str(preview.get("opening_line", "")), 15, ELExpeditionLook.GOLD))
		var why := str(opening.get("reason", ""))
		lines.add_child(ELExpeditionLook.label(why if not why.is_empty() else str(opening.description), 14, ELExpeditionLook.WARN if not why.is_empty() else ELExpeditionLook.MUTED))
	for key: String in ["artifact_line", "project_line"]:
		if not str(preview.get(key, "")).is_empty(): lines.add_child(ELExpeditionLook.label(str(preview[key]), 15, Color("8fd3ff")))
	for power: Variant in preview.get("ability_lines", []): lines.add_child(ELExpeditionLook.label(str(power), 15))
	if not run.borrowed_artifact.is_empty(): lines.add_child(ELExpeditionLook.label(_text("Borrowed: %s", "Одолжено: %s") % ELMapPickups.artifact_title(profile, run.borrowed_artifact), 15, Color("8fd3ff")))

# --- The stage: an opponent --------------------------------------------------

func _shown_foe() -> Dictionary:
	if _view == "guardian": return run.guardian_at(_view_act) if run.balanced() else (run.guardian() if _view_act == run.act else ELExpeditionEncounters.build(profile, "boss", ELExpeditionRun.ACTS * ELExpeditionRun.FLOORS, 0))
	return run.elite_preview(_view_room, _view_variant) if run.evolved() and not _view_variant.is_empty() else run.opponent_at(_view_room)

func _stage_opponent() -> void:
	var foe := _shown_foe()
	var title := str(foe.get("title", _text("Unknown opponent", "Неизвестный соперник")))
	_stage_title(title, {"title": _text("Back", "Назад"), "action": _close_view})
	if foe.is_empty(): return
	var top := 48.0
	var side := 272.0
	var spec := _foe_picture(foe)
	spec.merge({"title": title, "ink": ELExpeditionLook.FACTION.get(str(foe.get("faction", "White")), ELExpeditionLook.TITLE),
		"tag": _text("%d life · level %d", "%d здоровья · ур. %d") % [foe.health, foe.level], "body": _foe_hint(foe)})
	var portrait := ELExpeditionOffer.card(profile, spec)
	portrait.focus_mode = Control.FOCUS_NONE
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_put(portrait, Rect2(0, top, side, _stage.size.y - top))
	var brief := 104.0
	var lines := _text_panel(Rect2(side + 12, top, _stage.size.x - side - 12, brief), "OpponentPanel")
	if _view == "guardian" and run.act < ELExpeditionRun.ACTS:
		var last := _view_act == ELExpeditionRun.ACTS
		var other := _button(_text("This act's guardian", "Страж этого акта") if last else _text("The final guardian", "Последний страж"), "SwitchGuardian", _show_guardian.bind(run.act if last else ELExpeditionRun.ACTS), 16)
		var wide := other.get_combined_minimum_size().x + 22.0
		_put(other, Rect2((_stage.get_node("Exit") as Control).position.x - wide - 10.0, 0, wide, 38))
	var code := str(foe.get("specialization", "NONE"))
	var specialization: Dictionary = profile.table("HeroesSpecs").get(code, {})
	if code != "NONE" and not specialization.is_empty():
		var key := str(specialization.get("Name", ""))
		var name := profile.text(key).strip_edges()
		if not name.is_empty() and name != key: lines.add_child(_wiki_link(_text("Specialization · %s", "Специализация · %s") % name, "FoeSpecialization", "spec-" + code.to_lower(), _text("Read about this specialization in the wiki.", "Прочитайте об этой специализации в вики."), ELExpeditionLook.GOLD))
	var skills: PackedStringArray = []
	for skill: String in foe.get("skills", {}):
		var key := str(ELHeroSkills.definition(profile, skill, int(foe.skills[skill])).get("Name", ""))
		var name := profile.text(key).strip_edges()
		if not name.is_empty() and name != key: skills.append(name)
	if run.building():
		if _view == "opponent" and run.returns_at(_view_room): lines.add_child(ELExpeditionLook.label(run.returning_text(), 15, ELExpeditionRoad.RETURNING.lightened(0.35)))
		for line: String in ELExpeditionBuilds.foe_lines(profile, foe): lines.add_child(ELExpeditionLook.label(line, 15, INSCRIBED))
	if not skills.is_empty(): lines.add_child(ELExpeditionLook.label(_text("Skills: %s", "Навыки: %s") % ", ".join(skills), 15, ELExpeditionLook.MUTED))
	lines.add_child(ELExpeditionLook.heading(_text("Their deck · %d", "Колода соперника · %d") % foe.cards.size(), 18))
	var curve := CostCurve.new()
	curve.name = "OpponentBook"
	curve.prefix = "FoePage_"
	curve.profile = profile
	curve.cards = foe.cards
	curve.marks = _ink_marks(foe.get("marks", {}))
	if foe.has("champion"): curve.marks[foe.champion.card] = [ELExpeditionLook.GOLD] + curve.marks.get(foe.champion.card, [])
	curve.picked.connect(func(card: String): _select({"kind": "foe_page", "id": card}))
	_put(curve, Rect2(side + 12, top + brief + 10, _stage.size.x - side - 12, _stage.size.y - top - brief - 10))

func _foe_hint(foe: Dictionary) -> String:
	var hint := _guardian_hint(foe)
	if hint.is_empty(): hint = "\n".join([str(foe.get("strategy_title", "")), str(foe.get("strategy_hint", ""))]).strip_edges()
	return hint

# --- The stage: journey and result -------------------------------------------

func _stage_journey() -> void:
	_stage_title(_text("Your journey", "Ваш путь"), {"title": _text("Back", "Назад"), "action": _close_view})

## Beside the road: the rooms behind, and what each sign on it means.
func _journey_lines() -> void:
	var log := VBoxContainer.new()
	log.name = "JourneyLog"
	log.add_theme_constant_override("separation", 5)
	_info_rows.add_child(log)
	_trail(log)
	var key := VBoxContainer.new()
	key.name = "MapKey"
	key.add_theme_constant_override("separation", 6)
	_info_rows.add_child(key)
	key.add_child(ELExpeditionLook.heading(_text("Signs on the road", "Знаки на дороге"), 18, ELExpeditionLook.GOLD))
	for kind: String in ["fight", "elite", "event", "rest", "shop", "treasure", "boss"]:
		if kind in ["shop", "treasure"] and not run.expanded(): continue
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		key.add_child(row)
		row.add_child(ELExpeditionLook.Sign.make(kind, 34))
		var words := ELExpeditionLook.label("%s. %s" % [KIND[kind][int(_russian)], _kind_text(kind)], 14)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(words)
	if run.evolved(): key.add_child(ELExpeditionLook.label(_detour_hint(), 14, Color("7fd8cc")))

func _kind_text(kind: String) -> String:
	match kind:
		"fight": return _text("Win gold and a spell reward.", "Победите, чтобы получить золото и заклинание.") if run.expanded() else _text("Win a spell reward.", "Победите, чтобы получить заклинание.")
		"elite": return _room_hint("elite") if run.expanded() else _text("Fight for a wider selection of spells.", "Победите, чтобы получить больше заклинаний на выбор.")
		"event": return _text("Make a choice with lasting effects.", "Примите решение, которое повлияет на весь поход.")
		"rest": return _text("Rest to gain maximum life, or refine your deck.", "Отдохните, чтобы увеличить максимум здоровья, или измените колоду.") if run.building() else _text("Heal or refine your deck.", "Вылечитесь или измените колоду.")
		"boss": return _text("The act's guardian. Win to go on.", "Страж акта. Победите, чтобы идти дальше.")
	return _room_hint(kind)

func _trail(lines: VBoxContainer) -> void:
	for chapter: Dictionary in run.journey():
		var cleared: bool = chapter.act < run.act or run.phase == "won"
		var name := _text("Act %d", "Акт %d") % chapter.act if chapter.act <= ELExpeditionRun.ACTS else _text("Beyond the Portal", "За Порталом")
		lines.add_child(ELExpeditionLook.heading(name + (_text(" · cleared", " · пройден") if cleared else ""), 18, ELExpeditionLook.GOLD))
		if not chapter.recorded: lines.add_child(ELExpeditionLook.label(_text("Route details are unavailable for this act.", "Сведения о маршруте этого акта недоступны."), 15, ELExpeditionLook.MUTED))
		elif chapter.rooms.is_empty(): lines.add_child(ELExpeditionLook.label(_text("No rooms visited yet.", "Комнаты ещё не посещены."), 15, ELExpeditionLook.MUTED))
		else:
			var trail := ELExpeditionRoad.Trail.new()
			trail.rooms = chapter.rooms
			trail.ended = chapter.act == run.act and run.phase == "lost"
			trail.custom_minimum_size.y = 42
			var names: PackedStringArray = []
			for room: Dictionary in chapter.rooms: names.append(KIND[room.kind][int(_russian)])
			lines.add_child(trail)
			lines.add_child(ELExpeditionLook.label(" › ".join(names), 13, ELExpeditionLook.MUTED))

func _stage_result() -> void:
	# Whoever fell beyond the Portal had won the road already.
	var beyond := run.act > ELExpeditionRun.ACTS
	var won := run.phase == "won" or beyond
	var heading := ELExpeditionLook.heading((_text("The Portal is yours", "Портал ваш") if beyond and run.phase == "won" else _text("The road is won", "Поход выигран") if run.building() else _text("White Lord defeated", "Белый Лорд побеждён")) if won else _text("The expedition falls", "Экспедиция пала"), 40, ELExpeditionLook.GOLD if won else Color("ee8f78"), false)
	heading.name = "Verdict"
	_put(heading, Rect2(2, 0, _stage.size.x, 52))
	var foe := run.opponent_at(run.current)
	var side := 0.0
	if not foe.is_empty():
		side = 284.0
		var spec := _foe_picture(foe)
		spec.merge({"title": str(foe.title), "ink": ELExpeditionLook.FACTION.get(str(foe.get("faction", "White")), ELExpeditionLook.TITLE), "tag": _text("Last opponent", "Последний соперник")})
		var result := run.final_battle()
		if not result.is_empty(): spec.notes = [[_text("Round %d. Their life: %d", "Раунд %d. Здоровье соперника: %d") % [result.round, result.opponent_life], ELExpeditionLook.GOLD]]
		var card := ELExpeditionOffer.card(profile, spec)
		card.name = "LastBattle"
		card.pressed.connect(_show_opponent.bind(run.current))
		_put(card, Rect2(0, 62, side - 12, _stage.size.y - 62))
	var lines := _text_panel(Rect2(side, 62, _stage.size.x - side, _stage.size.y - 62), "JourneyLog")
	if won and run.building() and run.daily.is_empty() and run.trial() < ELExpeditionTrials.LEVELS.size() - 1:
		var next := ELExpeditionLook.label(_text("You won the road: %s. A harder one awaits: %s", "Пройден путь: %s. Впереди путь труднее: %s") % [_difficulty_name(run.difficulty), _difficulty_name(str(ELExpeditionTrials.LEVELS[run.trial() + 1]))], 17, ELExpeditionLook.GOLD)
		next.name = "NextTrial"
		lines.add_child(next)
	if beyond: lines.add_child(ELExpeditionLook.label(_text("You passed the last guardian and defeated the keeper of the Portal. Nothing lies further.", "Вы миновали последнего стража и победили хранительницу Портала. Дальше пути нет.") if run.phase == "won" else _text("You passed all three acts and fell beyond the Portal. The victory remains yours.", "Вы прошли все три акта и пали за Порталом. Победа остаётся за вами."), 17, SHARD))
	else: lines.add_child(ELExpeditionLook.label(_text("You survived all three acts. The expedition is complete.", "Вы прошли все три акта. Экспедиция завершена.") if won else _text("Your journey ended in this battle.", "Ваш поход закончился в этом бою."), 17))
	if run.phase == "lost" and run.building() and run.daily.is_empty():
		var often: bool = int(run.grudge().get("losses", 0)) >= ELExpeditionRun.ADVICE_AFTER
		var grudge := ELExpeditionLook.label((_text("%s has beaten you often enough. Next time they will come to help.", "%s побеждает вас уже слишком часто. В следующий раз этот враг придёт помочь.") if often else _text("%s will wait for your next hero, with this deck beside them.", "%s встретит вашего следующего героя, и эта колода будет лежать рядом.")) % str(foe.get("title", "")), 16, ELExpeditionRoad.RETURNING.lightened(0.35))
		grudge.name = "Grudge"
		lines.add_child(grudge)
	var score := ELExpeditionScore.of(run)
	if not score.is_empty():
		var total := ELExpeditionLook.heading(_text("Score: %s", "Счёт: %s") % ELExpeditionScore.text(score.points), 24, ELExpeditionLook.GOLD, false)
		total.name = "Score"
		lines.add_child(total)
		for row: Array in ELExpeditionScore.lines(profile, score, run.trial()):
			lines.add_child(_table_row([[row[0], 3.0, ELExpeditionLook.INK], ["+" + ELExpeditionScore.text(row[1]), 1.0, ELExpeditionLook.GOLD, true]]))
	_trail(lines)

# --- The inspector -----------------------------------------------------------

## Shows on the deck and the offers which cards `what` works on: an offered or
## owned relic, the champion, the deck's theme.
func _light(what: Dictionary) -> void:
	var test := Callable()
	if run != null and run.building() and _view.is_empty():
		var relic := ""
		match str(what.get("kind", "")):
			"choice": relic = str(_option(str(what.id)).get("relic", ""))
			"gear":
				if what.gear == "relic": relic = str(what.id)
				elif what.gear == "champion": test = func(card: String) -> bool: return card == str(what.id)
				elif what.gear == "theme":
					var kin: Array = ELExpeditionThemes.all(profile).get(str(what.id), [])
					test = func(card: String) -> bool: return card in kin
			"": relic = run.pending_relic
		if relic in ELExpeditionBuilds.REACHING: test = func(card: String) -> bool: return ELExpeditionBuilds.reaches(profile, relic, card, run)
	_dock.light(test)
	for id: String in _offers:
		if not is_instance_valid(_offers[id]): continue
		var card := str(_offers[id].spec.get("code", ""))
		_offers[id].reached = test.is_valid() and not card.is_empty() and bool(test.call(card))

## How many of the deck's cards a relic works on.
func _reach_line(relic: String) -> String:
	if relic not in ELExpeditionBuilds.REACHING or not run.building(): return ""
	var count := run.deck.filter(func(card: String) -> bool: return ELExpeditionBuilds.reaches(profile, relic, card, run)).size()
	return _text("Works on %d of your %d cards, marked in blue below.", "Действует на карты колоды: %d из %d. Они отмечены внизу голубым.") % [count, run.deck.size()]

## A line about an item, its words underlined.
func _say_item(text: String, points := 15, ink := ELExpeditionLook.INK, key := "") -> void:
	if text.strip_edges().is_empty(): return
	var label := ELExpeditionKeywords.Words.new()
	label.profile = profile
	label.text = text.strip_edges()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", points)
	label.add_theme_color_override("font_color", ink)
	if not key.is_empty(): label.name = key
	_info_rows.add_child(label)

func _say_hint(text: String) -> void:
	if not DisplayServer.is_touchscreen_available() and not ELExpeditionKeywords.find(profile, text).is_empty(): _say(ELExpeditionKeywords.hint(profile), 13, ELExpeditionLook.MUTED, "WordsHint")

func _draw_info(glance := {}) -> void:
	_glancing = not glance.is_empty()
	_light(glance if _glancing else _selected)
	for child: Node in _info.get_children():
		_info.remove_child(child)
		child.queue_free()
	_info.add_theme_stylebox_override("panel", _panel_style(16))
	var layout: BoxContainer = HBoxContainer.new() if _compact else VBoxContainer.new()
	layout.add_theme_constant_override("separation", 12)
	_info.add_child(layout)
	var scroll := ScrollContainer.new()
	scroll.name = "InspectorScroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(scroll)
	_info_rows = VBoxContainer.new()
	_info_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_info_rows.add_theme_constant_override("separation", 7)
	scroll.add_child(_info_rows)
	_info_actions = VBoxContainer.new()
	_info_actions.add_theme_constant_override("separation", 8)
	if _compact:
		_info_actions.custom_minimum_size.x = 268
		_info_actions.alignment = BoxContainer.ALIGNMENT_END
	layout.add_child(_info_actions)
	if not _save_error.is_empty():
		_info_save()
		return
	if run == null:
		if _unnamed(): return
		if _view == "history": _info_past()
		elif _view == "board": _info_board()
		else: _info_start()
		return
	var what := glance if not glance.is_empty() else _selected
	match str(what.get("kind", "")):
		"room": _info_room(str(what.id))
		"choice": _info_choice(_option(str(what.id)))
		"group":
			_title(str(what.title))
			_say(str(what.body))
			_say(str(what.reason), 15, ELExpeditionLook.WARN)
		"page", "foe_page": _info_page(str(what.id), str(what.kind) == "page", what.has("reserve"))
		"gear": _info_gear(str(what.gear), str(what.id))
		"duel": _duel_lines(_info_rows)
		_: _info_idle()
	if run.finished() and _view.is_empty(): _result_actions()
	elif _view == "opponent" and run.phase == "map" and _view_room in run.available() and str(what.get("kind", "")) != "choice":
		_act(_text("Enter", "Войти"), "Commit", func(): node_chosen.emit(_view_room), true)

func _title(text: String, ink := ELExpeditionLook.TITLE, icon: Texture2D = null, under := "") -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_info_rows.add_child(row)
	if icon != null:
		var frame := PanelContainer.new()
		frame.add_theme_stylebox_override("panel", ELExpeditionLook.plate(Color.BLACK, ELExpeditionLook.LINE, 0.0, 1, 2))
		frame.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		frame.add_child(ELExpeditionLook.image(icon, Vector2(56, 56)))
		row.add_child(frame)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.add_theme_constant_override("separation", 1)
	row.add_child(words)
	words.add_child(ELExpeditionLook.heading(text, 20 if text.length() < 30 else 17, ink))
	if not under.is_empty(): words.add_child(ELExpeditionLook.label(under, 14, ELExpeditionLook.MUTED))

func _say(text: String, points := 15, ink := ELExpeditionLook.INK, key := "") -> void:
	if text.strip_edges().is_empty(): return
	var label := ELExpeditionLook.label(text.strip_edges(), points, ink)
	if not key.is_empty(): label.name = key
	_info_rows.add_child(label)

func _act(caption: String, key: String, action: Callable, main := false, disabled := false) -> Button:
	var button := _button(caption, key, func(): if not disabled: action.call(), 18 if main else 15)
	button.custom_minimum_size.y = (48.0 if main else 38.0) if not _compact else (46.0 if main else 34.0)
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.disabled = disabled
	if main and not disabled:
		button.add_theme_color_override("font_color", Color("ffe2a0"))
		button.add_theme_font_override("font", ELExpeditionLook.serif())
		button.add_theme_stylebox_override("normal", ELExpeditionLook.plate(Color("5a3d17"), Color("d9a95a"), 10, 2))
		button.add_theme_stylebox_override("hover", ELExpeditionLook.plate(Color("7a5422"), Color("ffd58a"), 10, 2))
		button.add_theme_stylebox_override("pressed", ELExpeditionLook.plate(Color("40290e"), Color("ffd58a"), 10, 2))
		button.add_theme_stylebox_override("focus", ELExpeditionLook.plate(Color.TRANSPARENT, Color("fff4d6"), 10, 3))
	_info_actions.add_child(button)
	return button

func _traits(card: String) -> void:
	for bit: int in ELEncyclopaedia.ability_icons(profile, card):
		var title := profile.text("T_CREATURE_ICON_%02dC" % (bit + 1)).strip_edges()
		var detail := profile.text("T_CREATURE_ICON_%02d" % (bit + 1)).strip_edges()
		var sheet := profile.texture("Interface/combatsymbols")
		if sheet == null or title.is_empty() or title.begins_with("T_"): continue
		var icon := AtlasTexture.new()
		icon.atlas = sheet
		icon.region = ELCombatSymbols.cell_rect(ELCombatSymbols.ICON_CODES[bit])
		icon.filter_clip = true
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 7)
		_info_rows.add_child(row)
		row.add_child(ELExpeditionLook.image(icon, Vector2(20, 20)))
		var words := ELExpeditionLook.label(title if detail.is_empty() or detail.begins_with("T_") or detail == title else "%s. %s" % [title, detail], 14, ELExpeditionLook.MUTED)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(words)

func _card_lines(card: String, foe := {}) -> void:
	var spell: Dictionary = profile.table("CombatSpells").get(card, {})
	var under: PackedStringArray = [_kind_name(card), _ether_text(card)]
	var strength := ELEncyclopaedia.strength(profile, card)
	if not strength.is_empty(): under.append(strength)
	match str(spell.get("Rarity", "")):
		"Rare": under.append(_text("Rare", "Редкое"))
		"Unique": under.append(_text("Unique", "Тайное"))
	_title(ELEncyclopaedia.name(profile, card), ELExpeditionLook.FACTION.get(str(spell.get("Color", "White")), ELExpeditionLook.TITLE), _spell_icon(card), " · ".join(under))
	_say(_rules_text(card, foe))
	_traits(card)

func _info_page(card: String, mine: bool, stored: bool) -> void:
	_card_lines(card, {} if mine else _shown_foe())
	if not mine:
		if run.building():
			for line: String in ELExpeditionBuilds.foe_lines(profile, _shown_foe(), card): _say(line, 15, INSCRIBED)
		return
	for line: String in run.page_lines(card): _say(line, 15, INSCRIBED)
	_say(_owned_context(card), 14, ELExpeditionLook.GOLD)
	if run.evolved(): _say(_study_context(card), 14, Color("86bccb"))
	if stored: _say(_text("In reserve: not drawn in duels. Swap it into your deck for free at a camp or the Last Haven.", "В запасе: не приходит в руку. На привале или Последнем привале её можно бесплатно вернуть в колоду."), 14, ELExpeditionLook.MUTED)
	else: _say(_text("%d casts per duel from these copies.", "Применений за бой у этих копий: %d.") % (run.deck.count(card) * (run.charges_per_page() + (ELExpeditionBuilds.extra_charges(run.deck, run.relics, run._version) if run.building() else 0))), 14, ELExpeditionLook.MUTED)
	if run.practiced() and card == run.opening_spell:
		var opening := run.opening_details()
		_say(_text("Opening spell · %s", "Стартовое заклинание · %s") % str(opening.status), 15, ELExpeditionLook.GOOD if bool(opening.active) else ELExpeditionLook.WARN, "OpeningSpellDetails")
		_say(str(opening.get("reason", "")) if not str(opening.get("reason", "")).is_empty() else str(opening.description), 14, ELExpeditionLook.MUTED)
	if not _groups().is_empty() and _view.is_empty(): _say(_text("This card cannot be used here.", "Эту карту здесь использовать нельзя."), 14, ELExpeditionLook.WARN)

func _info_gear(kind: String, id: String) -> void:
	match kind:
		"shards":
			_title(_text("Portal Shards", "Осколки Портала"), SHARD, null, "%d / 3" % run.shards.size())
			_say(_text("With all three, a Portal opens once the last guardian falls. Beyond it wait two harder duels.", "Когда у вас будут все три, за последним стражем откроется Портал. За ним ждут ещё два боя, труднее прежних."))
			for entry: Array in [["camp", _text("At a camp, instead of resting", "На привале, вместо отдыха")], ["vault", _text("In a treasury, instead of a relic", "В сокровищнице, вместо реликвии")], ["elite", _text("With an elite: choose the Shard Bearer", "У элиты: выберите Хранителя осколка")]]:
				_say(("✓ " if entry[0] in run.shards else "· ") + str(entry[1]), 15, SHARD if entry[0] in run.shards else ELExpeditionLook.MUTED)
		"champion":
			_card_lines(id)
			_say(run.champion_line(), 16, ELExpeditionLook.GOLD, "ChampionDetails")
			for key: String in run.card_engravings(id): _say(ELExpeditionBuilds.line(profile, str(run.preset.faction), key, id), 15, INSCRIBED)
			_say(_text("Every summon of it arrives this strong. It grows after elites and guardians, at camps and with the Beast Handler.", "Таким сильным приходит каждый его призыв. Он растёт после элиты и стражей, на привалах и у Погонщика монстров."), 14, ELExpeditionLook.MUTED)
			if run.owned_copies(id) == 0: _say(_text("You no longer own its card.", "Его карты у вас больше нет."), 14, ELExpeditionLook.WARN)
		"inscriptions":
			_title(_text("Inscriptions", "Надписи"), INSCRIBED, null, "%d / %d" % [run.engraving_count(), ELExpeditionBuilds.LIMIT])
			_say(_text("An inscription works on every card of its spell, each time it is cast or its creature dies.", "Надпись действует на всех картах заклинания при каждом применении или гибели создания."), 14, ELExpeditionLook.MUTED)
			for card: String in run.engravings:
				_say(ELEncyclopaedia.name(profile, card) + ("" if card in run.deck else _text(" (not in your deck)", " (нет в колоде)")), 15, ELExpeditionLook.INK if card in run.deck else ELExpeditionLook.MUTED)
				for key: String in run.engravings[card]: _say(ELExpeditionBuilds.line(profile, str(run.preset.faction), key, card), 14, INSCRIBED)
		"relic", "legacy":
			for item: Dictionary in (run.relic_details() if kind == "relic" else run.keystone_details()):
				if str(item.id) != id: continue
				_title(str(item.title), Color("c9a2ea") if kind == "relic" else Color("f3bd5e"), ELExpeditionLook.item_icon(id), _text("Relic", "Реликвия") if kind == "relic" else _text("Guardian's legacy", "Наследие стража"))
				_say_item(str(item.description))
				_say_item(str(item.get("context", "")), 14, ELExpeditionLook.GOLD)
				if kind == "relic": _say(_reach_line(id), 14, ELExpeditionLook.REACHED)
				_say_hint(str(item.description))
		"power":
			for power: Dictionary in run.ability_details():
				if str(power.id) != id: continue
				_title(str(power.title), Color("f3bd5e"), _power_icon(power), _text("Guardian power", "Сила стража") + " · " + str(power.status))
				_say_item(str(power.description))
				_say(str(power.get("context", "")), 14, ELExpeditionLook.MUTED)
				_say(_text("Prepare or set powers aside for free at a camp or the Last Haven.", "Готовить и откладывать силы можно бесплатно на привале или Последнем привале."), 14, ELExpeditionLook.GOLD)
		"theme":
			var kin: Array = ELExpeditionThemes.all(profile).get(id, [])
			_title(ELExpeditionThemes.title(profile, id), KINDRED, _spell_icon(str(kin[0])) if not kin.is_empty() else null, _text("Your deck's theme", "Тема вашей колоды"))
			_say(_text("Traders and battles often bring you cards of this kind, whoever's magic they are. Choose another theme at a camp or a merchant.", "Торговцы и бои часто приносят вам такие карты, чья бы это ни была магия. Сменить тему можно на привале или у торговца."))
			var names: PackedStringArray = []
			for code: String in kin: names.append(ELEncyclopaedia.name(profile, code))
			_say(_text("Its spells: %s", "Её заклинания: %s") % ", ".join(names), 14, ELExpeditionLook.MUTED)
		"school":
			var study := run.study_details()
			_title(str(study.title), Color("86bccb"), _spell_icon(str(study.cards[0])) if not study.cards.is_empty() else null, _text("Your school", "Ваша школа"))
			_say(str(study.description))
			var names: PackedStringArray = []
			for code: String in study.cards: names.append(ELEncyclopaedia.name(profile, code))
			_say(_text("Its spells: %s", "Её заклинания: %s") % ", ".join(names), 14, ELExpeditionLook.MUTED)
		"artifact", "project":
			var item := run.field_artifact_details() if kind == "artifact" else run.artifact_project_details()
			_artifact_lines(item, int(item.get("charges", -1)))
		"charm":
			_title(ELMapPickups.artifact_title(profile, id), Color("8fd3ff"), _spell_icon(str(profile.table("Artefacts").get(id, {}).get("SpellType", ""))), _text("Artifact", "Артефакт"))
			_say_item(_charm_text(id))

func _artifact_lines(item: Dictionary, charges: int) -> void:
	if item.is_empty(): return
	_title(str(item.title), Color("8fd3ff"), ELExpeditionLook.item_icon(str(item.id)), _charge_text(item, charges))
	_say_item(str(item.description))
	_say(str(item.get("context", "")), 14, ELExpeditionLook.MUTED)
	_say(str(item.get("completion", "")), 14, ELExpeditionLook.GOLD)
	_say_item(_artifact_rules(), 14, ELExpeditionLook.MUTED)
	_say(_artifact_cast_rules(), 14, ELExpeditionLook.WARN)
	var gap := int(item.get("gap", 1))
	_say(_text("Ready again next round after use.", "После применения снова доступен в следующем раунде.") if gap == 1 else _text("Ready again %d rounds after use.", "После применения снова доступен через %d раунда.") % gap, 14, ELExpeditionLook.MUTED)
	_info_rows.add_child(_wiki_link(_text("Read the original spell", "Описание исходного заклинания"), "ReadArtifactSpell_" + str(item.id), str(item.source), "", ELExpeditionLook.GOLD))

func _foe_lines(foe: Dictionary, tall := 176.0) -> void:
	if not _compact:
		var spec := _foe_picture(foe)
		var figure := ELExpeditionLook.figure(profile, str(spec.figure)) if spec.has("figure") else null
		var stand := PanelContainer.new()
		stand.add_theme_stylebox_override("panel", ELExpeditionLook.plate(Color("0b0a08e0"), ELExpeditionLook.LINE, 4.0, 1, 4))
		stand.custom_minimum_size.y = tall
		if figure != null: stand.add_child(figure)
		elif spec.get("face") != null: stand.add_child(ELExpeditionLook.image(spec.face, Vector2(150, tall - 12)))
		else: stand.add_child(ELExpeditionLook.Sign.make("fight", 80))
		_info_rows.add_child(stand)
	_title(str(foe.title), ELExpeditionLook.FACTION.get(str(foe.get("faction", "White")), ELExpeditionLook.TITLE), ELExpeditionLook.foe_face(profile, foe) if _compact else null,
		_text("%d life · level %d", "%d здоровья · уровень %d") % [foe.health, foe.level])
	_say(_foe_hint(foe), 15)
	if run != null and run.building():
		for line: String in ELExpeditionBuilds.foe_lines(profile, foe): _say(line, 14, INSCRIBED)

func _info_room(id: String) -> void:
	var room := {}
	for line: Array in run.route():
		for place: Dictionary in line:
			if place.id == id: room = place
	if room.is_empty(): return
	var kind := str(room.kind)
	var open := id in run.available()
	var fighting := run.phase == "battle" and id == run.current
	var ahead := id in run.upcoming()
	var returning := run.building() and run.returns_at(id)
	var foe := run.opponent_at(id) if ahead or fighting or kind == "boss" or returning else {}
	if foe.is_empty():
		_info_picture({"rest": "camp", "shop": "merchant", "treasure": "treasure", "event": "crossroads"}.get(kind, ""))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		_info_rows.add_child(row)
		row.add_child(ELExpeditionLook.Sign.make(kind, 56))
		var heading := ELExpeditionLook.heading(KIND[kind][int(_russian)], 23, ELExpeditionLook.ROOM.get(kind, ELExpeditionLook.TITLE))
		heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		heading.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(heading)
		_say(_kind_text(kind))
	else:
		_foe_lines(foe)
		if returning and not run.nemesis_done: _say(run.returning_text(), 15, ELExpeditionRoad.RETURNING.lightened(0.35), "ReturningEnemy")
		_say(_room_reward(kind), 14, ELExpeditionLook.GOLD)
		_act(_text("Inspect their deck", "Изучить колоду соперника"), "InspectRoom", (_show_guardian.bind(run.act) if kind == "boss" else _show_opponent.bind(id)))
	if ahead and run.evolved() and run.is_detour(id): _say(_detour_hint(), 14, Color("7fd8cc"))
	for effect: String in run.journey_effects(): _say(effect, 14, ELExpeditionLook.MUTED)
	if open: _act(_text("Fight", "В бой") if kind in ["fight", "boss"] and not (kind == "boss" and run.act == ELExpeditionRun.ACTS and run.balanced()) else _text("Enter", "Войти"), "Commit", _commit, true)
	else:
		var state := _text("Not reachable yet", "Пока недоступно")
		if fighting: state = _text("The duel is under way", "Бой уже идёт")
		elif id in run.visited: state = _text("Already visited", "Уже пройдено")
		elif ahead: state = _text("Next on the road", "Следующая остановка")
		_act(state, "Commit", _commit, true, true)

func _room_reward(kind: String) -> String:
	match kind:
		"fight": return _text("Win gold and a spell.", "Награда: золото и заклинание.") if run.expanded() else _text("Win a spell.", "Награда: заклинание.")
		"elite": return _room_hint("elite") if run.expanded() else _text("Win a wider choice of spells.", "Награда: больше заклинаний на выбор.")
		"boss": return _text("The guardian of this act.", "Страж этого акта.")
	return ""

func _info_idle() -> void:
	if _view in ["guardian", "opponent"]:
		var foe := _shown_foe()
		_title(_text("Know your enemy", "Изучите соперника"))
		_say(_text("Pick a spell in their deck to read it.", "Выберите заклинание в колоде соперника, чтобы прочитать его."), 15, ELExpeditionLook.MUTED)
		if not foe.is_empty(): _duel_lines(_info_rows)
		return
	if _view == "book":
		_title(_text("Read your deck", "Ваша колода"))
		_say(_text("Pick any spell, relic or power to read it here.", "Выберите заклинание, реликвию или силу, чтобы прочитать описание."), 15, ELExpeditionLook.MUTED)
		_duel_lines(_info_rows)
		return
	if _view == "journey":
		_journey_lines()
		return
	if run.finished():
		_info_picture(run.picture())
		_title(_text("Seed %d", "Сид %d") % run.seed_value if run.daily.is_empty() else _text("Daily road · %s", "Дорога дня · %s") % _date_text(run.daily))
		for twist: String in run.twists: _say(ELExpeditionDaily.title(profile, twist) + ". " + ELExpeditionDaily.rule(profile, twist), 14, ELExpeditionLook.MUTED)
		_say(_text("Difficulty: %s", "Сложность: %s") % _difficulty_name(run.difficulty), 15, ELExpeditionLook.GOLD)
		_say(_text("Your final deck lies below. Pick a card to read it.", "Внизу лежит ваша последняя колода. Выберите карту, чтобы прочитать её."), 15, ELExpeditionLook.MUTED)
		return
	var summary := run.room_summary()
	var placing := not _groups().is_empty()
	_title(_pick_prompt() if placing and not _page_options().is_empty() else _text("What will you choose?", "Что вы выберете?"))
	var receipt := str(summary.get("receipt", ""))
	if not receipt.is_empty():
		_say(_text("You won", "Вы получили"), 14, ELExpeditionLook.MUTED)
		_say(receipt, 16, ELExpeditionLook.GOLD, "RewardReceipt")
	if not _group.is_empty():
		var service := _first_of(_group)
		_say(_group_text(_group, service))
		if service.has("cost"): _say(_text("Gold %d → %d", "Золото %d → %d") % [run.gold, run.gold - int(service.cost)], 17, ELExpeditionLook.GOLD)
		if int(service.get("life_cost", 0)) > 0: _say((_text("Maximum life %d → %d", "Максимум здоровья %d → %d") if run.building() else _text("Life %d → %d", "Здоровье %d → %d")) % [run.health, run.health - int(service.life_cost)], 17, ELExpeditionLook.LIFE)
	elif ["Scene", "PlacementStory", "AdviserStory"].all(func(key: String) -> bool: return _stage.find_child(key, true, false) == null): _say(str(summary.get("description", "")))
	var foe := run.opponent_at(run.current) if not placing and run.phase in ["haven", "elite_gate", "event"] else {}
	if not placing and foe.is_empty() and not _compact: _say(_text("Select an offer to read it in full. Nothing is taken until you confirm it here.", "Выберите предложение, чтобы прочитать его целиком. Оно вступит в силу только после подтверждения здесь."), 14, ELExpeditionLook.MUTED)
	if not run.pending_relic.is_empty():
		var incoming := ELExpeditionContent.relic(profile, run.pending_relic, run.balanced(), run.building(), run.venomous(), run.fair())
		_title(str(incoming.get("title", "")), Color("c9a2ea"), ELExpeditionLook.item_icon(run.pending_relic), _text("You will receive", "Вы получите"))
		_say_item(str(incoming.get("description", "")), 15, ELExpeditionLook.INK, "IncomingRelic")
		_say(_reach_line(run.pending_relic), 14, ELExpeditionLook.REACHED)
		_say(run.relic_status(run.pending_relic), 14, ELExpeditionLook.GOLD)
	if not foe.is_empty():
		# The gate already shows its opponent in full.
		if run.phase != "elite_gate": _foe_lines(foe, 150.0)
		_act(_text("Inspect their deck", "Изучить колоду соперника"), "InspectWarden", _show_opponent.bind(run.current))
	elif run.refined() and not placing and not run.outcome_details().is_empty(): _say(str(run.outcome_details().description), 14, ELExpeditionLook.GOOD, "EncounterOutcome")
	if not placing and foe.is_empty() and not _compact and run.pending_relic.is_empty() and receipt.is_empty():
		# What the book lacks is what most offers are weighed against.
		var ledger := Ledger.new()
		ledger.name = "BookSummary"
		ledger.rows = _ledger_rows({})
		ledger.hint = _text("Your deck now", "Колода сейчас")
		ledger.custom_minimum_size.y = 44.0 + ledger.rows.size() * 22.5
		_info_rows.add_child(ledger)
	_act(_text("Choose an offer", "Выберите предложение") if not placing else _text("Choose a card", "Выберите карту"), "Commit", _commit, true, true)

func _info_choice(option: Dictionary) -> void:
	if option.is_empty():
		_info_idle()
		return
	var id := str(option.id)
	var prefix := id.get_slice(":", 0)
	var card := str(option.get("incoming", "")) if prefix == "craft" else str(option.get("card", ""))
	var description := str(option.get("description", ""))
	var context := str(option.get("context", ""))
	var reason := str(option.get("disabled_reason", option.get("reason", "")))
	var placing := not _groups().is_empty()
	var recipe := ELExpeditionArtifacts.find(profile, str(option.get("field_recipe", ""))) if option.has("field_recipe") else {}
	if id == "enter_guardian": _foe_lines(run.opponent_at(run.current))
	elif not recipe.is_empty(): _artifact_lines(recipe, -1 if str(option.artifact_action) == "project" else int(option.get("charges_after", recipe.capacity)))
	elif not card.is_empty() and profile.table("CombatSpells").has(card) and not (placing and id in ["add", "reserve_add"]):
		_card_lines(card)
		for line: String in run.page_notes(card): _say(line, 14, KINDRED)
		for line: String in run.page_lines(card): _say(line, 15, INSCRIBED)
		if option.has("inscription_line"): _say(_text("New inscription: %s", "Новая надпись: %s") % str(option.inscription_line), 15, INSCRIBED, "InscriptionLine")
		if run.owned_copies(card) > 0 and not placing: _say(_owned_context(card), 14, ELExpeditionLook.MUTED)
		if run.evolved(): _say(_study_context(card), 14, Color("86bccb"))
		# The spell's own rules are already above.
		if description == profile.card_description(card): description = ""
	else:
		var spec := _spec(option)
		_title(str(spec.title), spec.get("ink", ELExpeditionLook.TITLE), spec.get("icon"), str(spec.get("tag", "")))
		if prefix == "folio":
			description = ""
			var told: Array[String] = []
			for page: String in option.pages:
				if page in told: continue
				told.append(page)
				_say("%s%s · %s" % [ELEncyclopaedia.name(profile, page), " ×%d" % option.pages.count(page) if option.pages.count(page) > 1 else "", _text("%d ether", "%d ед. эфира") % ELEncyclopaedia.cost(profile, page)], 16, ELExpeditionLook.INK)
				_say(_rules_text(page), 14, ELExpeditionLook.MUTED)
				for line: String in run.page_notes(page): _say(line, 14, KINDRED)
	if prefix == "elite":
		var foe := run.elite_preview(run.current, id.get_slice(":", 1))
		if not foe.is_empty(): _act(_text("Inspect this opponent", "Изучить этого противника"), "InspectElite_" + id.get_slice(":", 1), _show_opponent.bind(run.current, id.get_slice(":", 1)))
	if option.has("relic") or option.has("keystone"):
		_say_item(description)
		_say(_reach_line(str(option.get("relic", ""))), 14, ELExpeditionLook.REACHED, "ReachLine")
		_say_hint(description)
	elif recipe.is_empty(): _say(description, 15 if card.is_empty() else 14, ELExpeditionLook.INK if card.is_empty() else ELExpeditionLook.MUTED)
	if recipe.is_empty() or context != str(recipe.get("context", "")): _say(context.trim_prefix(str(recipe.get("context", ""))) if not recipe.is_empty() else context, 14, ELExpeditionLook.GOLD)
	if not recipe.is_empty(): _say(_artifact_change(option, recipe), 15, ELExpeditionLook.GOLD, "ArtifactChangePreview")
	if prefix == "opening_spell":
		var previous := run.opening_details()
		if not previous.is_empty(): _say(_text("Opening spell: %s → %s", "Стартовое заклинание: %s → %s") % [str(previous.title), ELEncyclopaedia.name(profile, card)], 15, ELExpeditionLook.GOLD)
	var change := _change_preview(option)
	if not change.is_empty():
		# Beside the ledger only the copies are news; elsewhere the whole change.
		var told := _change_text(change, false)
		if not _place.is_empty() and run.rebalanced(): told = "\n".join(_copies_lines(change) + [_opening_change_text(change)])
		_say(told, 15, ELExpeditionLook.GOOD, "BookChangePreview")
	if option.has("cost") and reason != _text("Already bought here.", "Уже куплено здесь."):
		_say(_text("Gold %d → %d", "Золото %d → %d") % [run.gold, run.gold - int(option.cost)] if run.gold >= int(option.cost) else _text("Price: %d gold. You have %d.", "Цена: %d золота. У вас %d.") % [int(option.cost), run.gold], 17, ELExpeditionLook.GOLD, "PriceLine")
	if int(option.get("life_cost", 0)) > 0: _say((_text("Maximum life %d → %d", "Максимум здоровья %d → %d") if run.building() else _text("Life %d → %d", "Здоровье %d → %d")) % [run.health, run.health - int(option.life_cost)], 17, ELExpeditionLook.LIFE)
	var shut := bool(option.get("disabled", false))
	if shut: _say(reason, 15, ELExpeditionLook.WARN, "Reason")
	_act(_commit_text(option), "Commit", _commit, true, shut or _glancing)

func _artifact_change(option: Dictionary, row: Dictionary) -> String:
	var action := str(option.artifact_action)
	var carried := run.field_artifact_details()
	var project := run.artifact_project_details()
	var lines: PackedStringArray = []
	match action:
		"project":
			lines.append(_text("Pack an unfinished artifact. It cannot be used until assembled.", "Вы берёте заготовку. Артефакт можно использовать только после сборки."))
			if not project.is_empty(): lines.append(_text("Give up the unfinished %s project.", "Прежняя заготовка «%s» будет потеряна.") % str(project.title))
			if not carried.is_empty(): lines.append(_text("Keep %s with its %d remaining charges.", "Собранный артефакт «%s» останется с прежними зарядами: %d.") % [str(carried.title), int(carried.charges)])
		"recharge": lines.append(_text("%s · Charges %d → %d / %d", "%s · Заряды: %d → %d / %d") % [str(row.title), run.field_charges, int(option.get("charges_after", run.field_charges + 1)), int(row.capacity)])
		_:
			if not carried.is_empty(): lines.append(_text("Give up %s and its %d remaining charges. They do not transfer.", "Вы теряете артефакт «%s» и оставшиеся заряды: %d. Заряды не переносятся.") % [str(carried.title), int(carried.charges)])
			lines.append(_text("Take %s with %d / %d charges.", "Вы получаете артефакт «%s» с зарядами: %d / %d.") % [str(row.title), int(option.get("charges_after", row.capacity)), int(row.capacity)])
			if action == "complete": lines.append(_text("Use up the unfinished project to assemble it.", "Заготовка расходуется при сборке."))
			elif not project.is_empty(): lines.append(_text("Keep the unfinished %s project.", "Заготовка «%s» останется у вас.") % str(project.title))
	if run.phase == "rest": lines.append(_text("This is your one camp service. Leave camp after confirming.", "Это ваше единственное занятие на привале. После подтверждения вы продолжите путь."))
	return "\n".join(lines)

func _commit_text(option: Dictionary) -> String:
	var id := str(option.id)
	var prefix := id.get_slice(":", 0)
	if not _groups().is_empty():
		if id == "add": return _text("Add to deck", "Добавить в колоду")
		if str(option.get("storage", "")) == "reserve_add": return _text("Put in reserve", "Положить в запас")
		if prefix == "craft_select": return _text("See what it becomes", "Посмотреть варианты")
		if prefix == "echo": return _text("Copy this spell", "Скопировать")
		return _change_action(option)
	if _artifact_choice(option): return _change_action(option)
	match prefix:
		"card", "library_card", "buy_card": return _text("Choose its place", "Выбрать место в колоде")
		"craft": return _change_action(option)
		"relic", "rare_relic": return _text("Take this relic", "Взять реликвию")
		"engrave_select": return _text("Choose the card", "Выбрать карту")
		"champion_select": return _text("Choose the creature", "Выбрать создание")
		"buy_relic", "vault_buy": return _text("Buy this relic", "Купить реликвию")
		"broker_select": return _text("Choose what to trade", "Выбрать, что отдать")
		"broker_exchange": return _text("Make the trade", "Обменять")
		"keystone": return _text("Learn this power", "Изучить силу") if option.has("ability") else _text("Keep this legacy", "Взять наследие")
		"elite", "challenge": return _text("Accept the duel", "Принять бой")
		"enter_guardian": return _text("Begin the last duel", "Начать последний бой") if run.building() else _text("Face White Lord", "Бросить вызов Белому Лорду")
		"fallen", "advice": return _text("Choose its place", "Выбрать место в колоде")
		"advice_leave": return _text("Take the life and go", "Взять здоровье и идти")
		"fallen_leave": return _text("Leave the deck", "Оставить колоду")
		"shard": return _text("Take the shard", "Взять осколок")
		"portal_enter": return _text("Step through", "Войти")
		"portal_leave": return _text("Finish the journey", "Завершить поход")
		"refocus": return _text("Change school", "Сменить школу")
		"study": return _text("Choose this school", "Выбрать школу") if not option.has("card") else _text("Choose its place", "Выбрать место в колоде")
		"heal": return _text("Rest and move on", "Отдохнуть и идти дальше")
		"swap_select": return _text("Choose the card to swap", "Выбрать карту для обмена")
		"opening_select": return _text("Choose the spell", "Выбрать заклинание")
		"shop_heal", "shop_prepare", "feast_heal", "feast_prepare", "cartographer_heal": return _text("Buy", "Купить")
		"reroll_reward": return _text("Look for others", "Искать другие")
		"train", "forge_train": return _text("Train", "Обучиться")
	return _text("Choose this", "Выбрать")

func _result_actions() -> void:
	if not run.daily.is_empty(): _act(_text("Copy the result", "Скопировать результат"), "CopyResult", func(): DisplayServer.clipboard_set(_shared_result(ELExpeditionLegacy.entry_of(run))))
	_act(_text("Copy the seed", "Скопировать сид"), "CopySeed", func(): DisplayServer.clipboard_set(str(run.seed_value)))
	_act(_text("Retry this seed", "Повторить сид"), "RetryRoute", func(): retried.emit())
	_act(_text("New expedition", "Новая экспедиция"), "NewExpedition", func(): show_run(null), true)

func _info_start() -> void:
	if _starters.is_empty(): return
	var preset := _preset() if _view != "daily" else _day_preset()
	if str(_selected.get("kind", "")) == "page":
		_card_lines(str(_selected.id))
		for key: String in preset.get("marks", {}).get(str(_selected.id), []): _say(ELExpeditionBuilds.line(profile, str(preset.faction), key, str(_selected.id)), 15, INSCRIBED)
	elif str(_selected.get("kind", "")) == "gear":
		var rank := int(_starting_skills(preset).get(str(_selected.id), 0))
		var lines := ELHeroSkills.tooltip(profile, str(_selected.id), rank).split("\n")
		_title(_hero_skill_title(str(_selected.id), rank), ELExpeditionLook.GOLD, _skill_icon(str(_selected.id), rank), _text("Skill · rank %d", "Навык · ступень %d") % (rank + 1))
		_say("\n".join(lines.slice(1)))
	else:
		_title(str(preset.name), ELExpeditionLook.FACTION.get(str(preset.faction), ELExpeditionLook.TITLE), null, _text("%d life · level %d · %d spells", "%d здоровья · уровень %d · заклинаний: %d") % [ELExpeditionRun._life_cap(profile, preset, 1), preset.level, preset.cards.size()])
		if _view != "daily" and not ELExpeditionBooks.is_open(preset): _say(ELExpeditionBooks.key_text(profile, preset), 16, ELExpeditionLook.WARN, "BookClosed")
		if _hero_books.size() > 1: _say(ELExpeditionDaily.deck_way(profile, preset), 16, ELExpeditionLook.GOLD, "BookWay")
		_say(_starter_mix(preset), 14, ELExpeditionLook.MUTED)
		if _view == "daily":
			_say(_difficulty_name(str(_day.difficulty)), 16, ELExpeditionLook.GOLD)
			_say("\n".join(ELExpeditionTrials.rules(profile, str(_day.difficulty))), 14, ELExpeditionLook.MUTED, "DifficultyDescription")
		else:
			_say(_text("Cross three acts and defeat the last guardian. You start every duel at full life. Gather spells, choose your battles, and learn from the guardians you defeat.", "Пройдите три акта и победите последнего стража. Каждый бой вы начинаете с полным здоровьем. Собирайте заклинания, выбирайте сражения и учитесь у побеждённых стражей."))
			if not _compact: _say(_text("The starting deck lies below. Pick a card to read it.", "Внизу лежит стартовая колода. Выберите карту, чтобы прочитать её."), 14, ELExpeditionLook.MUTED)
			_say(_difficulty_name(_difficulty), 16, ELExpeditionLook.GOLD)
			_say("\n".join(ELExpeditionTrials.rules(profile, _difficulty)), 14, ELExpeditionLook.MUTED, "DifficultyDescription")
			var best := _best_trial()
			if best >= 0: _say(_text("Hardest road won with this hero: %s", "Самый трудный путь, пройденный этим героем: %s") % ELExpeditionTrials.title(profile, str(ELExpeditionTrials.LEVELS[best])), 14, ELExpeditionLook.GOOD, "BestTrial")
			var with_book := int(_records.get(str(preset.id), -1))
			if with_book >= 0 and _hero_books.size() > 1: _say(_text("Hardest road won with this deck: %s", "Самый трудный путь, пройденный с этой колодой: %s") % ELExpeditionTrials.title(profile, str(ELExpeditionTrials.LEVELS[with_book])), 14, ELExpeditionLook.GOOD, "BestWithBook")
	if _view == "daily":
		_act(_text("Take the daily road", "Отправиться по дороге дня"), "Commit", _begin_daily, true)
		return
	var invalid := _read_seed(_seed) == INVALID_SEED
	if invalid: _say(_text("Enter a whole number from 0 to 4294967295.", "Введите целое число от 0 до 4294967295."), 15, ELExpeditionLook.WARN, "SeedError")
	_act(_text("Begin expedition", "Начать экспедицию"), "Commit", _begin, true, invalid or not ELExpeditionBooks.is_open(preset))

func _info_save() -> void:
	_title(_text("Not saved", "Не сохранено"), ELExpeditionLook.WARN)
	_say(ELRemakeText.t(_save_error, profile), 16, ELExpeditionLook.WARN, "SaveError")
	_act(_text("Main menu", "Главное меню"), "SaveMenu", func(): left.emit())
	_act(_text("Retry save", "Повторить сохранение"), "RetrySave", func(): save_retried.emit(), true)

# --- Drawn pieces ------------------------------------------------------------

## The act's painting under everything, clear on the road and dark elsewhere.
class Painting extends Control:
	var texture: Texture2D
	var place := Rect2()
	var shade := 0.2

	func _init() -> void: mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if texture != null: draw_texture_rect(texture, place, false)
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.027, 0.022, shade))

## The room's own view: a painting with its story over the lower edge.
class Scene extends Control:
	var texture: Texture2D
	var profile: ELProfile
	var picture := ""
	var text := ""

	func _init() -> void:
		name = "Scene"
		clip_contents = true
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _ready() -> void: accessibility_name = text

	func spoken() -> String: return text

	func _draw() -> void:
		var frame := Rect2(Vector2.ZERO, size)
		if texture != null:
			var whole := texture.get_size()
			var wide := whole.x
			var tall := wide * size.y / size.x
			if tall > whole.y:
				tall = whole.y
				wide = tall * size.x / size.y
			var from := Vector2((whole.x - wide) * 0.5, (whole.y - tall) * 0.3)
			draw_texture_rect_region(texture, frame, Rect2(from, Vector2(wide, tall)))
		var words := TextParagraph.new()
		words.width = size.x - 36.0
		words.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND
		words.add_string(text, get_theme_font("font", "Label"), 17)
		var tall := words.get_size().y if not text.is_empty() else 0.0
		if not text.is_empty():
			var middle := maxf(0.0, size.y - tall - 90.0)
			draw_polygon(PackedVector2Array([Vector2(0, middle), Vector2(size.x, middle), size, Vector2(0, size.y)]),
				PackedColorArray([Color(0.04, 0.035, 0.028, 0.0), Color(0.04, 0.035, 0.028, 0.0), Color(0.04, 0.035, 0.028, 0.97), Color(0.04, 0.035, 0.028, 0.97)]))
		# Over the shade, so the objects keep their light down to the words.
		ELExpeditionLandmark.draw(self, profile, picture, frame, size.y - (tall + 24.0 if tall > 0.0 else 12.0))
		if not text.is_empty():
			words.draw(get_canvas_item(), Vector2(18, size.y - tall - 13), Color(0, 0, 0, 0.9))
			words.draw(get_canvas_item(), Vector2(18, size.y - tall - 14), Color("f4ecda"))
		draw_rect(frame, Color("6b5836"), false, 1.0)

## What the last room brought, in as little space as it needs.
class Ribbon extends Control:
	var title := ""
	var text := ""
	var _words: TextParagraph

	func _init() -> void: mouse_filter = Control.MOUSE_FILTER_IGNORE

	func spoken() -> String: return title + "\n" + text

	func fit(widest: float) -> void:
		accessibility_name = spoken()
		_words = TextParagraph.new()
		_words.width = widest - 24.0
		_words.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND
		_words.add_string(text, get_theme_font("font", "Label"), 15)
		size = Vector2(minf(widest, _words.get_size().x + 26.0), _words.get_size().y + 16.0)

	func _draw() -> void:
		draw_style_box(ELExpeditionLook.plate(Color("13110ed8"), Color("6b5836"), 0.0, 1, 4), Rect2(Vector2.ZERO, size))
		if _words != null: _words.draw(get_canvas_item(), Vector2(12, 8), ELExpeditionLook.INK)

## An empty place that says what belongs there.
class Hollow extends Control:
	var text := ""

	func _init() -> void: mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _ready() -> void:
		var words := ELExpeditionLook.heading(text, 18, ELExpeditionLook.GOLD)
		words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		add_child(words)
		words.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 24)

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("0f0d0ab0"))
		for edge: Array in [[Vector2.ZERO, Vector2(size.x, 0)], [Vector2(size.x, 0), size], [size, Vector2(0, size.y)], [Vector2(0, size.y), Vector2.ZERO]]:
			draw_dashed_line(edge[0], edge[1], Color("9a7f4e"), 2.0, 9.0)
		var foot := Vector2(size.x * 0.5, size.y - 34)
		draw_colored_polygon(PackedVector2Array([foot + Vector2(-12, 0), foot + Vector2(12, 0), foot + Vector2(0, 14)]), ELExpeditionLook.GOLD)

## The book's numbers, before and after.
class Ledger extends Control:
	var rows: Array = []
	var hint := ""

	func _init() -> void: mouse_filter = Control.MOUSE_FILTER_IGNORE

	func spoken() -> String: return "\n".join(rows.map(func(row: Array) -> String: return "%s %s → %s" % [row[0], row[1], row[2]]))

	func _draw() -> void:
		draw_style_box(ELExpeditionLook.plate(Color("13110eee"), Color("6b5836"), 0.0, 1, 5), Rect2(Vector2.ZERO, size))
		draw_string(ELExpeditionLook.serif(), Vector2(14, 28), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, ELExpeditionLook.TITLE)
		var font := get_theme_font("font", "Label")
		var step := minf(32.0, (size.y - 48.0) / maxf(1.0, rows.size()))
		for index in rows.size():
			var row: Array = rows[index]
			var y := 40.0 + index * step
			var changed: bool = row[1] != row[2]
			if changed: draw_rect(Rect2(6, y, size.x - 12, step - 2), Color(1.0, 0.82, 0.45, 0.10))
			var base := y + step * 0.5 + 5.0
			draw_string(font, Vector2(14, base), row[0], HORIZONTAL_ALIGNMENT_LEFT, size.x - 118, 15 if step > 22 else 13, ELExpeditionLook.INK if changed else ELExpeditionLook.MUTED)
			var points := 16 if step > 22 else 14
			var text := "%s → %s" % [row[1], row[2]] if changed else str(row[1])
			var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x
			draw_string(font, Vector2(size.x - 14 - wide, base), text, HORIZONTAL_ALIGNMENT_LEFT, -1, points, Color("ffe2a0") if changed else ELExpeditionLook.INK)

## The book as a curve: a column for every price, its spells piled in it.
## Copies of one spell lie behind it, so a pile still grows with each page.
class CostCurve extends Control:
	signal picked(card: String)
	## What a page is called in the tree: the player's book or an opponent's.
	var prefix := "BookPage_"
	const COPY := 0.17
	var profile: ELProfile
	var cards: Array = []
	var opening := ""
	var marks := {}
	var _columns: Array = []

	func _ready() -> void: resized.connect(_build)

	func _build() -> void:
		for child: Node in get_children():
			remove_child(child)
			child.queue_free()
		_columns.clear()
		if size.x < 100.0: return
		for index in 8: _columns.append({})
		for card: String in cards:
			var cost := ELEncyclopaedia.cost(profile, card)
			var column: Dictionary = _columns[7 if cost < 0 else mini(cost, 6)]
			column[card] = int(column.get(card, 0)) + 1
		var tallest := 0.0
		for column: Dictionary in _columns:
			var tall := 0.0
			for card: String in column: tall += 1.0 + (column[card] - 1) * COPY
			tallest = maxf(tallest, tall)
		var pitch := size.x / 8.0
		# A full column is laid like patience: pages overlap before they shrink.
		var room := size.y - 66.0
		var side := minf(minf(pitch - 8.0, 66.0), maxf(room / maxf(1.0, tallest) - 3.0, minf(46.0, pitch - 8.0)))
		var step := minf(side + 3.0, (room - side) / maxf(1.0, tallest - 1.0))
		for index in 8:
			var names: Array = _columns[index].keys()
			names.sort()
			var foot := size.y - 52.0
			var pile := []
			for card: String in names:
				var copies: int = _columns[index][card]
				for copy in copies: pile.append([card, copy, copies, foot - side - copy * step * COPY])
				foot -= step * (1.0 + (copies - 1) * COPY)
			# Upper and hinder pages first, so each spell's own page lies on top.
			pile.reverse()
			for entry: Array in pile:
				var page := ELExpeditionDock.Page.new()
				page.profile = profile
				page.card = entry[0]
				page.position = Vector2(index * pitch + (pitch - side) * 0.5, entry[3])
				page.size = Vector2(side, side)
				add_child(page)
				if int(entry[1]) > 0:
					page.mouse_filter = Control.MOUSE_FILTER_IGNORE
					page.focus_mode = Control.FOCUS_NONE
					page.closed = true
					continue
				page.name = prefix + str(entry[0])
				page.count = entry[2]
				page.marked = entry[0] == opening
				page.marks = marks.get(entry[0], [])
				page.tooltip_text = ELEncyclopaedia.name(profile, entry[0])
				page.accessibility_name = page.tooltip_text
				page.pressed.connect(func(): picked.emit(str(entry[0])))
		queue_redraw()

	func _draw() -> void:
		draw_style_box(ELExpeditionLook.plate(Color("13110eee"), Color("6b5836"), 0.0, 1, 5), Rect2(Vector2.ZERO, size))
		var font := get_theme_font("font", "Label")
		var pitch := size.x / 8.0
		draw_line(Vector2(10, size.y - 46), Vector2(size.x - 10, size.y - 46), Color("6b5836"), 1.0)
		for index in _columns.size():
			var at := Vector2((index + 0.5) * pitch, size.y - 24)
			draw_circle(at, 14.0, Color("173247"), true, -1.0, true)
			draw_arc(at, 14.0, 0, TAU, 32, Color("5fb4e0"), 1.5, true)
			var text: String = ["0", "1", "2", "3", "4", "5", "6+", "X"][index]
			var wide := ELExpeditionLook.serif().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
			draw_string(ELExpeditionLook.serif(), at + Vector2(-wide * 0.5, 6), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("e4f6ff"))
			var total := 0
			for card: String in _columns[index]: total += int(_columns[index][card])
			if total > 0: draw_string(font, at + Vector2(18, 5), "%d" % total, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, ELExpeditionLook.MUTED)

## The strip along the top: who travels, how they fare, and how far they are.
class Bar extends Control:
	var screen: ELExpeditionScreen
	var right := 0.0
	var duel: Button

	func _init() -> void: mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _text(en: String, ru: String) -> String: return screen._text(en, ru)

	func _act_text(run: ELExpeditionRun) -> String:
		return _text("Act %d of 3", "Акт %d из 3") % run.act if run.act <= ELExpeditionRun.ACTS else _text("Beyond the Portal", "За Порталом")

	## Every duel starts at full life, so on the road there is one number.
	func _whole(run: ELExpeditionRun) -> bool: return run.building() and run.phase != "lost"

	func spoken() -> String:
		var run := screen.run
		if run == null: return _text("Ether Expedition", "Эфирная экспедиция")
		var lines: PackedStringArray = [_text("Life %d", "Здоровье %d") % run.max_health if _whole(run) else _text("Life %d / %d", "Здоровье %d / %d") % [run.health, run.max_health], _act_text(run)]
		if run.expanded(): lines.insert(1, _text("Gold %d", "Золото %d") % run.gold)
		if run.balanced(): lines.append(screen._difficulty_name(run.difficulty))
		lines.append(_text("Seed %d", "Сид %d") % run.seed_value)
		return "\n".join(lines)

	func _draw() -> void:
		accessibility_name = spoken()
		draw_rect(Rect2(Vector2.ZERO, size), Color("0f0d0aee"))
		draw_line(Vector2(0, size.y - 1), size - Vector2(0, 1), Color("8a6d3f"), 2.0)
		draw_line(Vector2(0, size.y - 4), size - Vector2(0, 4), Color("3a2d1b"), 1.0)
		var run := screen.run
		var serif := ELExpeditionLook.serif()
		if run == null:
			draw_string(serif, Vector2(20, 37), _text("Ether Expedition", "Эфирная экспедиция"), HORIZONTAL_ALIGNMENT_LEFT, -1, 27, ELExpeditionLook.TITLE)
			return
		var font := get_theme_font("font", "Label")
		var x := 14.0
		var face := ELExpeditionLook.hero_face(screen.profile, ELDuelPresets.default_template(screen.profile, str(run.preset.get("faction", ""))))
		if ELExpeditionLook.draw_face(self, face, Vector2(x + 22, 28), 22.0): draw_arc(Vector2(x + 22, 28), 22.5, 0, TAU, 40, ELExpeditionLook.FACTION.get(str(run.preset.get("faction", "")), ELExpeditionLook.GOLD), 2.5, true)
		x += 58.0
		if _whole(run):
			ELExpeditionLook.draw_icon(self, "life", Vector2(x + 7, 28), 14.0)
			draw_string(font, Vector2(x + 25, 35), str(run.max_health), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, ELExpeditionLook.INK)
			x += 48.0 + font.get_string_size(str(run.max_health), HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		else:
			ELExpeditionLook.draw_icon(self, "life", Vector2(x + 8, 20), 12.0)
			draw_string(font, Vector2(x + 24, 26), "%d / %d" % [run.health, run.max_health], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, ELExpeditionLook.INK)
			var part := clampf(float(run.health) / maxf(1.0, run.max_health), 0.0, 1.0)
			draw_rect(Rect2(x, 36, 124, 9), Color("000000c0"))
			draw_rect(Rect2(x + 1, 37, 122 * part, 7), ELExpeditionLook.LIFE if part > 0.34 else Color("ff5a48"))
			draw_rect(Rect2(x, 36, 124, 9), Color("6b5836"), false, 1.0)
			x += 146.0
		if run.expanded():
			ELExpeditionLook.draw_icon(self, "gold", Vector2(x + 7, 28), 14.0)
			draw_string(font, Vector2(x + 25, 35), str(run.gold), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, ELExpeditionLook.GOLD)
			x += 48.0 + font.get_string_size(str(run.gold), HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		var steps := run.route().size()
		var here := 0
		for line: Array in run.route():
			for room: Dictionary in line:
				if room.id == run.current: here = int(room.floor)
		draw_line(Vector2(x - 8, 12), Vector2(x - 8, 44), Color("3a2d1b"), 1.0)
		draw_string(serif, Vector2(x + 4, 24), _act_text(run), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, ELExpeditionLook.TITLE)
		for step in steps:
			var at := Vector2(x + 9 + step * 12.0, 38)
			var ink := ELExpeditionLook.GOLD if step < here else Color("4d4231")
			if step == steps - 1: draw_colored_polygon(PackedVector2Array([at + Vector2(0, -6), at + Vector2(6, 0), at + Vector2(0, 6), at + Vector2(-6, 0)]), ink)
			else: draw_circle(at, 3.8, ink, true, -1.0, true)
		x += maxf(steps * 12.0 + 24.0, serif.get_string_size(_act_text(run), HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 24.0)
		if duel != null:
			var preview := run.battle_preview()
			var bonus := int(preview.level) - int(preview.base_level)
			draw_line(Vector2(x - 8, 12), Vector2(x - 8, 44), Color("3a2d1b"), 1.0)
			draw_string(font, Vector2(x + 4, 22), _text("Next duel", "Следующий бой"), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ELExpeditionLook.MUTED)
			var text := _text("Level %d", "Уровень %d") % int(preview.level)
			draw_string(font, Vector2(x + 4, 42), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, ELExpeditionLook.INK)
			var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
			if bonus > 0:
				draw_string(font, Vector2(x + 10 + wide, 42), "+%d" % bonus, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, ELExpeditionLook.GOOD)
				wide += 26.0
			wide = maxf(wide, font.get_string_size(_text("Next duel", "Следующий бой"), HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x)
			duel.position = Vector2(x - 2, 4)
			duel.size = Vector2(wide + 14, 46)
			x += wide + 30.0
		var seed_text := _text("Seed %d", "Сид %d") % run.seed_value
		var level_text := screen._difficulty_name(run.difficulty) if run.balanced() else ""
		var needed := maxf(font.get_string_size(seed_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x, font.get_string_size(level_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x)
		if x + needed < right:
			draw_line(Vector2(x - 8, 12), Vector2(x - 8, 44), Color("3a2d1b"), 1.0)
			draw_string(font, Vector2(x + 4, 24), level_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("ef9f7a") if run.difficulty == "veteran" else (ELExpeditionTrialPicker.ink(run.trial()) if run.trial() > 0 else ELExpeditionLook.INK))
			draw_string(font, Vector2(x + 4, 43), seed_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ELExpeditionLook.MUTED)
