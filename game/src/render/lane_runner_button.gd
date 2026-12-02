class_name ELLaneRunnerButton
extends Button
## A steady hit target with a gently rocking portrait inside it.
const PORTRAIT := preload("res://assets/ui/gibberling-run.webp")
const SIDE := 84.0
# Clear the decorative corner even at full hover size and maximum tilt.
const MARGIN := 96.0
const ROCK := 7.0
const PERIOD := 3.2
const HOVER_SCALE := 1.12

var portrait: TextureRect
var _time := 0.0
var _zoom: Tween

func _init() -> void:
	name = "GibberlingRun"
	flat = true
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	# Only the portrait grows and turns: the hover boundary stays still.
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	portrait = TextureRect.new()
	portrait.texture = PORTRAIT
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(portrait)
	resized.connect(_fit_portrait)
	mouse_entered.connect(_update_zoom)
	mouse_exited.connect(_update_zoom)
	visibility_changed.connect(_visibility_changed)

func _fit_portrait() -> void:
	portrait.size = size
	portrait.pivot_offset = size * 0.5

func _update_zoom() -> void:
	if _zoom != null: _zoom.kill()
	var target := HOVER_SCALE if is_hovered() else 1.0
	_zoom = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_zoom.tween_property(portrait, "scale", Vector2.ONE * target, 0.16)

func _visibility_changed() -> void:
	set_process(is_visible_in_tree())
	if not is_visible_in_tree():
		if _zoom != null: _zoom.kill()
		portrait.scale = Vector2.ONE

func _process(delta: float) -> void:
	_time = fmod(_time + delta, PERIOD)
	portrait.rotation = deg_to_rad(ROCK) * sin(_time * TAU / PERIOD)
