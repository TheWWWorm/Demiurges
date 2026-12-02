class_name ELLaneRunnerScreen
extends CanvasLayer
## A remake addition: the Gibberling run (ELLaneRunner) over the whole
## window, the main menu's hidden extra (ELFrontMenu opens it after five
## clicks or taps on empty menu background in a row). It plays as in the
## battle panel: by itself until an arrow key takes control, starting over
## in auto mode after ten idle seconds, with the opening camera pan and the
## blinking GAME OVER.
## The selected game's combat music crossfades between lands, with original
## creature and mana sounds at the saved music/effects volumes.
##
## Input: everything goes to it while it is open, nothing reaches the menu.
## Arrow keys steer; Esc closes. On a touch screen a swipe steers (left,
## right, up to jump, down to duck), a tap in the left or right third of the
## screen changes lane and one in the middle jumps (upper half) or ducks
## (lower half), and an X at the top left closes it (`show_close`, on when
## the device has a touch screen). Closing frees it and emits `closed`; the
## menu underneath keeps its screen and resumes its music.

signal closed

## Swipes: the least travel (in window pixels, scaled by the window's height
## over 720) and the longest press that still counts as a tap.
const SWIPE := 40.0
const TAP_TIME := 0.35
## The X: its square's side and margin in window pixels at 720 high.
const CLOSE_SIZE := 56.0
const CLOSE_MARGIN := 14.0
const SCORE_INK := Color("f3deaa")

var runner: ELLaneRunner
var audio: ELLaneRunnerAudio
var picture: Control
var show_close := DisplayServer.is_touchscreen_available()
var _font: SystemFont
## Touches under way: index -> {"from": Vector2, "age": float}.
var _touches := {}
var _closed := false

func _init() -> void:
	layer = 100
	runner = ELLaneRunner.new()
	# Full screen: every frame, not the panel's thirty a second.
	runner.render_fps = 60.0
	# A window is far less wide for its height than the panel: a wider view.
	runner.camera.fov = 52.0
	add_child(runner)
	picture = Control.new()
	picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	picture.mouse_filter = Control.MOUSE_FILTER_STOP
	picture.draw.connect(_draw_picture)
	add_child(picture)
	_font = SystemFont.new()
	_font.font_names = PackedStringArray(["Arial", "Liberation Sans", "Arimo", "DejaVu Sans"])
	_font.font_weight = 700

## Builds the run from `profile`'s art (either game has all it needs) and
## starts it, in auto mode unless an arrow key is held.
func open(profile: ELProfile, volumes: Dictionary = {}) -> void:
	runner.build(profile)
	if profile != null:
		audio = ELLaneRunnerAudio.new()
		add_child(audio)
		audio.build(profile, runner, volumes)
	var held := false
	for key: int in ELLaneRunner.ARROWS: held = held or Input.is_physical_key_pressed(key)
	runner.set_active(true, held)

func close() -> void:
	if _closed: return
	_closed = true
	runner.set_active(false)
	if audio != null: audio.stop()
	closed.emit()
	queue_free()

func _process(delta: float) -> void:
	if _closed: return
	var viewport := get_viewport()
	runner.set_pixels(picture.size * viewport.get_final_transform().get_scale())
	for touch: Dictionary in _touches.values(): touch.age += delta
	runner.step(delta)
	picture.queue_redraw()

func _unit() -> float:
	return maxf(picture.size.y / 720.0, 0.5)

func close_rect() -> Rect2:
	var unit := _unit()
	return Rect2(Vector2.ONE * CLOSE_MARGIN * unit, Vector2.ONE * CLOSE_SIZE * unit)

func _input(event: InputEvent) -> void:
	# Closed this frame: the rest of the gesture (a tap's emulated click)
	# must not fall through to the menu under the X.
	get_viewport().set_input_as_handled()
	if _closed: return
	if event is InputEventKey:
		if not event.pressed or event.echo: return
		if event.keycode == KEY_ESCAPE: close()
		else: runner.press(event.keycode)
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			if show_close and close_rect().has_point(event.position):
				close()
				return
			_touches[event.index] = {"from": event.position, "age": 0.0}
		elif _touches.has(event.index):
			var touch: Dictionary = _touches[event.index]
			_touches.erase(event.index)
			steer(event.position - touch.from, touch.from, touch.age)
		return
	# A mouse click on the X (a touch's emulated click lands here too and is
	# then already closed).
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and show_close and close_rect().has_point(event.position):
		close()

## A finished touch: a swipe of `moved` steers that way; a short tap at
## `at` steers by where it fell.
func steer(moved: Vector2, at: Vector2, held: float) -> void:
	var key := KEY_NONE
	if moved.length() >= SWIPE * _unit():
		if absf(moved.x) > absf(moved.y): key = KEY_RIGHT if moved.x > 0.0 else KEY_LEFT
		else: key = KEY_DOWN if moved.y > 0.0 else KEY_UP
	elif held <= TAP_TIME:
		var third := picture.size.x / 3.0
		if at.x < third: key = KEY_LEFT
		elif at.x > third * 2.0: key = KEY_RIGHT
		else: key = KEY_UP if at.y < picture.size.y * 0.5 else KEY_DOWN
	if key != KEY_NONE: runner.press(key)

func _draw_picture() -> void:
	var room := Rect2(Vector2.ZERO, picture.size)
	picture.draw_texture_rect(runner.texture(), room, false)
	var unit := _unit()
	var points := roundi(30 * unit)
	var text := str(runner.score())
	var width := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x
	var at := Vector2(room.end.x - 20.0 * unit - width, 20.0 * unit + points * 0.8)
	for ring: Vector2 in [Vector2(-2, 0), Vector2(2, 0), Vector2(0, -2), Vector2(0, 2), Vector2(-2, -2), Vector2(2, 2), Vector2(-2, 2), Vector2(2, -2)]:
		picture.draw_string(_font, at + ring * unit, text, HORIZONTAL_ALIGNMENT_LEFT, -1, points, Color.BLACK)
	picture.draw_string(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, points, SCORE_INK)
	if runner.over_shown(): ELCombatGapPanel.draw_game_over(picture, room)
	if show_close:
		var box := close_rect()
		picture.draw_rect(box, Color(0, 0, 0, 0.55))
		picture.draw_rect(box, SCORE_INK, false, maxf(2.0, 2.0 * unit))
		var inset := box.grow(-box.size.x * 0.28)
		var thick := maxf(3.0, 4.0 * unit)
		picture.draw_line(inset.position, inset.end, SCORE_INK, thick, true)
		picture.draw_line(Vector2(inset.end.x, inset.position.y), Vector2(inset.position.x, inset.end.y), SCORE_INK, thick, true)
