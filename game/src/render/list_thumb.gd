class_name ELListThumb
extends Control
## The position thumb in a drawn list's scroll track, between the original's
## up and down arrows. With the original art (`texture`, the 11x12 scroller
## thumb ELArtDropList uses, as the encyclopedia shows it) the thumb keeps its
## size and travels the track, centred while nothing scrolls (issue #302);
## without it a plain grip shows how much of the list is in view. A drag
## moves it. A click on the track moves the original thumb at most five
## steps towards the pointer, never past it, as the original scroller does
## (issue #331); the plain grip pages.
##
## The list is read through callables: `offset` (the first shown step),
## `last` (the last offset), `scroll_to` (sets the offset) and `page` (steps
## per page). `rows()` fills them from a list Control with `offset` and
## `visible_rows()`, `text()` from a scrolling text box (one step per line).
##
## Every scroll area with the original up/down arrows gets its thumb through
## `for_list` or `for_text` (issue #331: lists, descriptions, info boxes,
## tutorial and console texts, the duel editor's tabs), so the look and the
## track behaviour are the same everywhere. The thumb then follows its arrows:
## the track is the column between them, and it shows while they show.

var offset: Callable
var last: Callable
var scroll_to: Callable
var page: Callable
var texture: Texture2D
## Where the art sits across the track: 0 its left edge (the encyclopedia's
## scroll column), 0.5 centred under the arrows.
var align := 0.5
## The art's size factor on panels drawn larger than 1024x768.
var art_scale := 1.0
var _up: Control
var _down: Control
var _drag_from := -1.0
var _drag_offset := 0
var _hover := false

## The edition's thumb art (the drop lists' scroller part), or null.
static func art(profile: ELProfile) -> Texture2D:
	return ELArtDropList.thumb_art(profile) if profile != null else null

## A list between an original up/down arrow pair: its thumb in the track.
## `count` returns the number of steps (rows) of the list. Without both
## arrows there is no track and no thumb (null).
static func for_list(parent: Node, list: Control, count: Callable, up: Control, down: Control, thumb_art: Texture2D) -> ELListThumb:
	if parent == null or list == null or up == null or down == null: return null
	return ELListThumb.new().rows(list, count).between(parent, up, down, thumb_art)

## A scrolling text box between an original up/down arrow pair: the thumb
## steps by `line` pixels (the box's own line height when 0).
static func for_text(parent: Node, box: RichTextLabel, up: Control, down: Control, thumb_art: Texture2D, line := 0.0) -> ELListThumb:
	if parent == null or box == null or up == null or down == null: return null
	return ELListThumb.new().text(box, line).between(parent, up, down, thumb_art)

## Fills the track between `up` and `down` (either may be missing: then the
## list's own height on its right edge). Prefer `for_list`.
static func attach(parent: Node, target: Control, count: Callable, up: Control, down: Control, thumb_art: Texture2D = null) -> ELListThumb:
	if up != null and down != null: return for_list(parent, target, count, up, down, thumb_art)
	var thumb := ELListThumb.new().rows(target, count)
	var x := up.position.x if up != null else target.position.x + target.size.x
	var width := up.size.x if up != null else 14.0
	var top := up.position.y + up.size.y if up != null else target.position.y
	var bottom := down.position.y if down != null else target.position.y + target.size.y
	thumb.place(parent, Rect2(x, top, width, maxf(0.0, bottom - top)), thumb_art)
	return thumb

## Reads a list Control (`offset`, `visible_rows()`); `count` gives its rows.
func rows(target: Control, count: Callable) -> ELListThumb:
	offset = func() -> int: return int(target.offset) if is_instance_valid(target) else 0
	page = func() -> int: return maxi(1, int(target.visible_rows())) if is_instance_valid(target) else 1
	last = func() -> int: return maxi(0, int(count.call()) - int(page.call())) if count.is_valid() else 0
	scroll_to = func(value: int) -> void:
		if not is_instance_valid(target) or value == int(target.offset): return
		target.offset = value
		target.queue_redraw()
	target.draw.connect(queue_redraw)
	return self

## Reads a text box's scroll bar in steps of `line` pixels (its line height
## when 0): the first shown line, the last first line, lines per page.
func text(box: RichTextLabel, line := 0.0) -> ELListThumb:
	var step := func() -> float:
		if line > 0.0 or not is_instance_valid(box): return maxf(1.0, line)
		var size_px := box.get_theme_font_size("normal_font_size")
		return maxf(1.0, box.get_theme_font("normal_font").get_height(size_px) + box.get_theme_constant("line_separation"))
	var bar := box.get_v_scroll_bar()
	var travel := func() -> float: return maxf(0.0, bar.max_value - bar.page) if is_instance_valid(bar) else 0.0
	last = func() -> int: return ceili(travel.call() / step.call() - 0.01) if is_instance_valid(bar) else 0
	# The text's end (a part line) is the last step.
	offset = func() -> int:
		if not is_instance_valid(bar): return 0
		return int(last.call()) if bar.value >= travel.call() - 0.5 else mini(roundi(bar.value / step.call()), int(last.call()))
	page = func() -> int: return maxi(1, floori(bar.page / step.call())) if is_instance_valid(bar) else 1
	scroll_to = func(value: int) -> void:
		if not is_instance_valid(bar): return
		bar.value = clampf(value * step.call(), 0.0, travel.call())
	return self

## Puts the thumb under `parent` in the column between `up` and `down`, and
## keeps it there (and shown only with them) as the arrows move.
func between(parent: Node, up: Control, down: Control, thumb_art: Texture2D) -> ELListThumb:
	_up = up
	_down = down
	place(parent, Rect2(), thumb_art)
	_follow()
	return self

## The column between the arrows, in the thumb's parent's coordinates.
func _follow() -> void:
	if not is_instance_valid(_up) or not is_instance_valid(_down): return
	var shown := _up.is_visible_in_tree() and _down.is_visible_in_tree()
	if visible != shown: visible = shown
	var up_rect := Rect2(_up.position, _up.size)
	var down_rect := Rect2(_down.position, _down.size)
	var parent := get_parent() as CanvasItem
	if parent != null and (_up.get_parent() != parent or _down.get_parent() != parent):
		var to_local := parent.get_global_transform().affine_inverse()
		up_rect = to_local * _up.get_global_rect()
		down_rect = to_local * _down.get_global_rect()
	var track := Rect2(up_rect.position.x, up_rect.end.y, up_rect.size.x, maxf(0.0, down_rect.position.y - up_rect.end.y))
	if position != track.position: position = track.position
	if size != track.size: size = track.size

## Puts the thumb's track at `track` under `parent`.
func place(parent: Node, track: Rect2, thumb_art: Texture2D) -> void:
	name = "ListThumb"
	texture = thumb_art
	position = track.position
	size = track.size
	parent.add_child(self)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP

func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT or what == NOTIFICATION_MOUSE_ENTER:
		_hover = what == NOTIFICATION_MOUSE_ENTER
		queue_redraw()

func _art_size() -> Vector2:
	return ELArtDropList.THUMB_SOURCE.size * art_scale

func _last() -> int:
	return maxi(0, int(last.call())) if last.is_valid() else 0

func _offset() -> int:
	return int(offset.call()) if offset.is_valid() else 0

func _page() -> int:
	return maxi(1, int(page.call())) if page.is_valid() else 1

## The thumb's rectangle: the original art's size travelling the track
## (centred while nothing scrolls); the plain grip, empty while every row
## is in view, without the art.
func thumb_rect(at := -1) -> Rect2:
	if size.y < 8.0: return Rect2()
	var span := _last()
	var index := _offset() if at < 0 else at
	if texture != null:
		var piece := _art_size()
		var travel := size.y - piece.y
		var y := travel * 0.5 if span == 0 else travel * clampf(float(index) / span, 0.0, 1.0)
		return Rect2(floorf((size.x - piece.x) * align), floorf(y), piece.x, piece.y)
	if span == 0: return Rect2()
	var inset := 2.0
	var track := size.y - inset * 2.0
	var shown := float(_page())
	var length := clampf(track * shown / (shown + span), minf(18.0, track), track)
	var where := clampf(float(index) / float(span), 0.0, 1.0) * (track - length)
	return Rect2(inset, inset + where, size.x - inset * 2.0, length)

## The offset whose thumb top is nearest `y`.
func _nearest(y: float) -> int:
	var best := 0
	for index in _last() + 1:
		if absf(thumb_rect(index).position.y - y) < absf(thumb_rect(best).position.y - y): best = index
	return best

func _set_offset(value: int) -> void:
	var clamped := clampi(value, 0, _last())
	if clamped == _offset() or not scroll_to.is_valid(): return
	scroll_to.call(clamped)
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	var grip := thumb_rect()
	if grip.size.y <= 0.0 or _last() == 0:
		if event is InputEventMouseButton: accept_event()
		return
	if event is InputEventMouseButton:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and event.pressed:
			_set_offset(_offset() + (-1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1))
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if not event.pressed: _drag_from = -1.0
			elif grip.has_point(event.position):
				_drag_from = event.position.y
				_drag_offset = _offset()
			elif texture != null:
				var aim := _nearest(event.position.y - _art_size().y * 0.5)
				if event.position.y >= grip.end.y: _set_offset(mini(_offset() + ELArtDropList.PAGE, maxi(aim, _offset())))
				elif event.position.y < grip.position.y: _set_offset(maxi(_offset() - ELArtDropList.PAGE, mini(aim, _offset())))
			else:
				_set_offset(_offset() + (_page() if event.position.y > grip.end.y else -_page()))
		accept_event()
	elif event is InputEventMouseMotion and _drag_from >= 0.0:
		var free := size.y - grip.size.y - (0.0 if texture != null else 4.0)
		if free > 0.0: _set_offset(_drag_offset + roundi((event.position.y - _drag_from) / free * _last()))
		accept_event()

func _process(_delta: float) -> void:
	_follow()
	# Lists scrolled by their arrows, wheel or keys move the thumb too.
	var key := Vector2i(_offset(), _last())
	if key != _seen:
		_seen = key
		queue_redraw()

var _seen := Vector2i(-1, -1)

func _draw() -> void:
	var grip := thumb_rect()
	if grip.size.y <= 0.0: return
	if texture != null:
		draw_texture_rect_region(texture, grip, ELArtDropList.THUMB_SOURCE)
		return
	# The menu kit's scroll bar grip (ELMenuKit), lit under the pointer.
	draw_rect(grip, Color("66553c") if _hover or _drag_from >= 0.0 else Color("4b3f2e"))
	draw_rect(grip, Color("8a7350"), false, 1.0)
