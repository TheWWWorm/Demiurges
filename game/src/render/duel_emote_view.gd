class_name ELDuelEmoteView
extends Control
## The heroes' remarks in a duel (ELDuelEmotes, option "emotes"): a pale
## speech bubble with a dark outline, its tail at the speaker's portrait; and
## the choice a long press on a portrait opens (`portrait_held`): six bubbles
## fanned out from the player's own, one at the opponent's that mutes them.
##
## Drawn in code in the parchment and bronze of the games' own panels, over
## the battle panel but outside it, so that text stays sharp at every battle
## interface size. Bubbles never take the mouse: only the open choice does.
## Nothing here is waited for by the duel.
##
## The view places it (`place`), says who may speak (`set_speakers`) and
## feeds it with `say`; lengths are design pixels times `ui_scale`.

## An emote chosen by the player.
signal chosen(id: String)
## The bubble at the opponent's portrait: mute them, or hear them again.
signal mute_toggled()

const PAPER := Color("eadfc4")
const PAPER_HOVER := Color("fff6dc")
const LINE := Color("21160d")
const RIM := Color("a5834f")
const TEXT := Color("24180d")

const FONT := 15.0
## The smallest text, in pixels of the screen, at any interface size.
const MIN_FONT := 14.0
const PAD := Vector2(12, 8)
## The widest line of a bubble before it breaks.
const WRAP := 190.0
const CORNER := 10.0
const TAIL := 9.0
const OUTLINE := 2.0
const MARGIN := 5.0
## A bubble's tail ends this far above the portrait's window.
const TAIL_GAP := 2.0
const TAIL_LENGTH := 13.0
const POP := 0.18
const FADE := 0.4
## How long a bubble stays: a base and a little for each letter.
const HOLD := 2.6
const HOLD_LETTER := 0.03

const CHOICE := Vector2(104, 28)
const CHOICE_GAP := Vector2(12, 11)
## A choice left alone closes by itself.
const CHOICE_SECONDS := 12.0
const MUTE_SECONDS := 5.0

var ui_scale := 1.0:
	set(value):
		if ui_scale == value: return
		ui_scale = value
		queue_redraw()
## The portrait windows of both sides, in this control's coordinates.
var portraits: Array[Rect2] = [Rect2(), Rect2()]
## The player's own side (the choice opens there); -1 with none.
var own := -1
## Somebody hears the player: a long press on a portrait opens its choice.
var open_to_talk := false
var muted := false
var profile: ELProfile

## The bubble at each side: {text, lines, age, hold} or {}.
var _bubbles: Array[Dictionary] = [{}, {}]
## The side whose choice is open, or -1.
var _open := -1
var _open_age := 0.0
var _by_key := false
## The bubble of the choice under the pointer, or -1.
var _hovered := -1
var _font: Font

func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var bold := SystemFont.new()
	bold.font_names = PackedStringArray(["Arial", "Liberation Sans", "Arimo", "DejaVu Sans"])
	bold.font_weight = 700
	_font = bold

func place(first: Rect2, second: Rect2, scale_now: float) -> void:
	ui_scale = scale_now
	if portraits[0] == first and portraits[1] == second: return
	portraits = [first, second]
	queue_redraw()

func set_speakers(own_side: int, talk: bool, quiet: bool) -> void:
	if own == own_side and open_to_talk == talk and muted == quiet: return
	own = own_side
	open_to_talk = talk
	muted = quiet
	if own < 0 or not open_to_talk: close_choice()
	queue_redraw()

## `text` (as it is to be read) at `side`'s portrait, in place of what that
## hero still says.
func say(side: int, text: String) -> void:
	if side not in [0, 1] or text.is_empty(): return
	_bubbles[side] = {"text": text, "age": 0.0, "hold": HOLD + HOLD_LETTER * text.length()}
	set_process(true)
	queue_redraw()

func saying(side: int) -> String:
	return str(_bubbles[side].get("text", ""))

func hush(side := -1) -> void:
	for each in 2:
		if side < 0 or each == side: _bubbles[each] = {}
	queue_redraw()

## Everything put away: another battle, or the option turned off.
func clear() -> void:
	hush()
	close_choice()

## Whether the player's own six are open.
func choice_open() -> bool:
	return own >= 0 and _open == own

func open_choice(by_key := false) -> void:
	_open_at(own, by_key)

func _open_at(side: int, by_key: bool) -> void:
	if own < 0 or not open_to_talk or side not in [0, 1] or not portraits[side].has_area(): return
	_open = side
	_open_age = 0.0
	_by_key = by_key
	_hovered = -1
	if side == own: hush(own)
	set_process(true)
	queue_redraw()

## A long press on `side`'s portrait.
func portrait_held(side: int) -> void:
	_open_at(side, false)

func close_choice() -> void:
	if _open < 0: return
	_open = -1
	_hovered = -1
	queue_redraw()

func _process(delta: float) -> void:
	var busy := false
	for side in 2:
		if _bubbles[side].is_empty(): continue
		_bubbles[side].age += delta
		if _bubbles[side].age >= POP + float(_bubbles[side].hold) + FADE: _bubbles[side] = {}
		busy = true
	if _open >= 0:
		_open_age += delta
		if _open_age >= (CHOICE_SECONDS if _open == own else MUTE_SECONDS) and _hovered < 0: close_choice()
		busy = true
	if busy: queue_redraw()

# --- Places --------------------------------------------------------------------

func _on_left(side: int) -> bool:
	return portraits[side].get_center().x < size.x * 0.5

## The words of the open choice.
func captions() -> Array[String]:
	var out: Array[String] = []
	if _open >= 0 and _open != own: out.append(ELRemakeText.t("Unmute" if muted else "Mute", profile))
	else:
		for id: String in ELDuelEmotes.IDS: out.append(caption(id))
	return out

## The bubbles of the choice: three rows of two above the player's portrait,
## each row further out than the one below it, or one above the opponent's.
func choice_rect(index: int) -> Rect2:
	if own < 0 or index < 0 or index >= captions().size(): return Rect2()
	var k := ui_scale
	var box := _choice_size()
	if _open >= 0 and _open != own:
		var above := portraits[_open]
		var left := clampf(above.get_center().x - box.x * 0.5, MARGIN * k, maxf(MARGIN * k, size.x - MARGIN * k - box.x))
		return Rect2(Vector2(left, above.position.y - 15.0 * k - box.y).round(), box)
	var step := box + CHOICE_GAP * k
	var row := index / 2
	var column := index % 2
	var window := portraits[own]
	# The bottom row stands clear above the panel's own ornament.
	var y := window.position.y - 26.0 * k - box.y - (2 - row) * step.y
	var shift := 0.16 * box.x * (2 - row)
	var x := MARGIN * k + shift + column * step.x if _on_left(own) else size.x - MARGIN * k - shift - box.x - (1 - column) * step.x
	return Rect2(Vector2(x, y).round(), box)

func _choice_size() -> Vector2:
	var widest := CHOICE.x * ui_scale
	for words: String in captions():
		widest = maxf(widest, _font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, _font_size()).x + PAD.x * 2.0 * ui_scale + (_digit_room() if _by_key else 0.0))
	return Vector2(widest, maxf(CHOICE.y * ui_scale, _font_size() * 1.75)).round()

func _digit_room() -> float:
	return _font_size() * 0.95

func caption(id: String) -> String:
	return ELRemakeText.t(ELDuelEmotes.CAPTIONS[id], profile)

func _font_size() -> int:
	var pixels := get_viewport().get_final_transform().get_scale().x * get_global_transform_with_canvas().get_scale().x if is_inside_tree() else 1.0
	return int(roundf(maxf(FONT * ui_scale, MIN_FONT / maxf(0.1, pixels))))

# --- The pointer ---------------------------------------------------------------

## The bubble of the open choice under `at`, or -1.
func hit(at: Vector2) -> int:
	if _open >= 0:
		for index in captions().size():
			if choice_rect(index).grow(CHOICE_GAP.y * 0.45 * ui_scale).has_point(at): return index
	return -1

func _has_point(at: Vector2) -> bool:
	return hit(at) >= 0

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var now := hit(event.position)
		if now != _hovered:
			_hovered = now
			queue_redraw()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var pressed := hit(event.position)
		if pressed < 0: return
		accept_event()
		press(pressed)

## A bubble of the open choice pressed.
func press(what: int) -> void:
	if _open < 0 or what < 0 or what >= captions().size(): return
	var mine := _open == own
	close_choice()
	if mine: chosen.emit(ELDuelEmotes.IDS[what])
	else: mute_toggled.emit()

func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT and _hovered >= 0:
		_hovered = -1
		queue_redraw()

## While the choice is open: 1 to 6 choose, Esc or a right click closes it,
## and so does a click elsewhere, which still does what it was meant for.
func _input(event: InputEvent) -> void:
	if _open < 0 or not is_visible_in_tree(): return
	if event is InputEventKey and event.pressed and not event.echo:
		# Digits typed into the chat are the chat's.
		if get_viewport().gui_get_focus_owner() is LineEdit: return
		var digit := int(event.keycode) - KEY_1
		if digit < 0 or digit > 5: digit = int(event.keycode) - KEY_KP_1
		if digit >= 0 and digit <= 5 and choice_open():
			get_viewport().set_input_as_handled()
			press(digit)
		elif event.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			close_choice()
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		var at: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
		if event.button_index == MOUSE_BUTTON_LEFT and hit(at) >= 0: return
		if event.button_index == MOUSE_BUTTON_RIGHT: get_viewport().set_input_as_handled()
		close_choice()

# --- Drawing -------------------------------------------------------------------

func _draw() -> void:
	if _open >= 0: _draw_choice()
	for side in 2:
		if not _bubbles[side].is_empty() and side != _open: _draw_speech(side)

## Where a side's bubble stands: its box and the tip of its tail.
func speech_place(side: int) -> Dictionary:
	var k := ui_scale
	var font_size := _font_size()
	var lines := _wrapped(str(_bubbles[side].get("text", "")), font_size)
	var width := _widest(lines, font_size)
	var line_height := roundf(font_size * 1.22)
	var box := Vector2(width + PAD.x * 2.0 * k, line_height * lines.size() + PAD.y * 2.0 * k)
	box.x = maxf(box.x, 58.0 * k)
	var window := portraits[side]
	var tip := Vector2(window.get_center().x, window.position.y - TAIL_GAP * k)
	var y := tip.y - TAIL_LENGTH * k - box.y
	# Over its portrait, but never off the screen: the longer it is, the more
	# of it reaches towards the middle.
	var x := clampf(window.get_center().x - box.x * 0.5, MARGIN * k, maxf(MARGIN * k, size.x - MARGIN * k - box.x))
	return {"box": Rect2(Vector2(x, maxf(MARGIN * k, y)).round(), box.round()), "tip": tip.round(), "lines": lines, "line_height": line_height, "font_size": font_size}

func _wrapped(text: String, font_size: int) -> PackedStringArray:
	var limit := minf(WRAP * maxf(ui_scale, font_size / FONT), size.x * 0.6)
	var out := _broken(text, font_size, limit)
	if out.size() < 2: return out
	# Lines of much the same length look better than a full one and a word:
	# the narrowest bubble that needs no more lines.
	var narrow := limit
	while narrow > limit * 0.4:
		narrow -= limit * 0.05
		var tried := _broken(text, font_size, narrow)
		if tried.size() > out.size() or _widest(tried, font_size) > narrow: break
		out = tried
	return out

func _widest(lines: PackedStringArray, font_size: int) -> float:
	var width := 0.0
	for text: String in lines: width = maxf(width, _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
	return width

func _broken(text: String, font_size: int, limit: float) -> PackedStringArray:
	var out := PackedStringArray()
	var now := ""
	for word: String in text.split(" ", false):
		var longer := word if now.is_empty() else now + " " + word
		if not now.is_empty() and _font.get_string_size(longer, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > limit:
			out.append(now)
			now = word
		else: now = longer
	if not now.is_empty(): out.append(now)
	return out

func _draw_speech(side: int) -> void:
	var bubble: Dictionary = _bubbles[side]
	if not portraits[side].has_area(): return
	var place_now := speech_place(side)
	# A window too small for a bubble above the portrait.
	if place_now.tip.y <= place_now.box.end.y: return
	var age: float = bubble.age
	var grown := 1.0
	var alpha := 1.0
	if age < POP:
		var t := age / POP
		# Out of the portrait, a little past its size and back.
		grown = 0.45 + 0.55 * (1.0 + 1.9 * pow(t - 1.0, 3.0) + 0.9 * pow(t - 1.0, 2.0))
		alpha = minf(1.0, t * 2.0)
	elif age > POP + float(bubble.hold): alpha = clampf(1.0 - (age - POP - float(bubble.hold)) / FADE, 0.0, 1.0)
	var tip: Vector2 = place_now.tip
	draw_set_transform(tip * (1.0 - grown), 0.0, Vector2.ONE * grown)
	var box: Rect2 = place_now.box
	_draw_bubble(box, tip, PAPER, alpha)
	var font_size: int = place_now.font_size
	var y: float = box.position.y + (box.size.y - place_now.line_height * place_now.lines.size()) * 0.5
	for text: String in place_now.lines:
		var baseline: float = y + (place_now.line_height - _font.get_height(font_size)) * 0.5 + _font.get_ascent(font_size)
		draw_string(_font, Vector2(box.position.x, roundf(baseline)), text, HORIZONTAL_ALIGNMENT_CENTER, box.size.x, font_size, Color(TEXT, alpha))
		y += place_now.line_height
	draw_set_transform(Vector2.ZERO)

func _draw_choice() -> void:
	var font_size := _font_size()
	var heart := portraits[_open].get_center()
	var words := captions()
	for index in words.size():
		var box := choice_rect(index)
		# One after the other from the portrait outwards.
		var t := clampf((_open_age - 0.025 * (2 - index / 2) - 0.012 * (index % 2)) / POP, 0.0, 1.0)
		if t <= 0.0: continue
		var grown := 0.6 + 0.4 * (1.0 + 1.9 * pow(t - 1.0, 3.0) + 0.9 * pow(t - 1.0, 2.0))
		var centre := box.get_center()
		draw_set_transform(centre * (1.0 - grown), 0.0, Vector2.ONE * grown)
		var towards := (heart - centre).normalized()
		var edge := Vector2(clampf(centre.x + towards.x * box.size.x * 0.3, box.position.x + CORNER * 2.2 * ui_scale, box.end.x - CORNER * 2.2 * ui_scale), box.end.y)
		_draw_bubble(box, edge + Vector2(signf(heart.x - edge.x) * 5.0 if absf(heart.x - edge.x) > 6.0 * ui_scale else 0.0, 8.0) * ui_scale, PAPER_HOVER if _hovered == index else PAPER, t, 7.0)
		var baseline := roundf(box.position.y + (box.size.y - _font.get_height(font_size)) * 0.5 + _font.get_ascent(font_size))
		var left := box.position.x
		var width := box.size.x
		if _by_key:
			draw_string(_font, Vector2(left + 8.0 * ui_scale, baseline), str(index + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(RIM.darkened(0.25), t))
			left += _digit_room()
			width -= _digit_room()
		draw_string(_font, Vector2(left, baseline), words[index], HORIZONTAL_ALIGNMENT_CENTER, width, font_size, Color(TEXT, t))
	draw_set_transform(Vector2.ZERO)

## A rounded box with its tail to `tip`, in one outline.
func _draw_bubble(box: Rect2, tip: Vector2, paper: Color, alpha: float, tail := TAIL) -> void:
	var k := ui_scale
	var points := bubble_shape(box, tip, minf(CORNER * k, box.size.y * 0.5), tail * k)
	var shadow := PackedVector2Array()
	for point: Vector2 in points: shadow.append(point + Vector2(1.5, 2.5) * k)
	draw_colored_polygon(shadow, Color(0, 0, 0, 0.3 * alpha))
	draw_colored_polygon(points, Color(paper, alpha))
	var ring := points.duplicate()
	ring.append(points[0])
	ring.append(points[1])
	draw_polyline(ring, Color(LINE, alpha), OUTLINE * k, true)

## The outline of a bubble: the box's corners rounded by `corner`, its lower
## edge broken by a tail `half` wide on either side of its root.
static func bubble_shape(box: Rect2, tip: Vector2, corner: float, half: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	var centres := [box.position + Vector2(corner, corner), Vector2(box.end.x - corner, box.position.y + corner), box.end - Vector2(corner, corner), Vector2(box.position.x + corner, box.end.y - corner)]
	for index in 4:
		var from := PI + index * PI * 0.5
		for step in 7:
			var angle := from + step / 6.0 * PI * 0.5
			points.append(centres[index] + Vector2(cos(angle), sin(angle)) * corner)
		if index == 2:
			var root := clampf(tip.x, box.position.x + corner + half, maxf(box.position.x + corner + half, box.end.x - corner - half))
			points.append(Vector2(root + half, box.end.y))
			points.append(tip)
			points.append(Vector2(root - half, box.end.y))
	return points
