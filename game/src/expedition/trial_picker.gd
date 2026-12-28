class_name ELExpeditionTrialPicker
extends Control
## The road's difficulty on the start screen: one medal for the plain road and
## one for each trial, with the picked one's rule beside them. A gold medal is
## a level already won with the chosen hero.

signal picked(difficulty: String)

const SIDE := 42.0

var profile: ELProfile
var difficulty := "standard"
## The highest level won with this hero, -1 for none.
var best := -1

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_lay)
	for index in ELExpeditionTrials.LEVELS.size():
		var medal := Medal.new()
		medal.name = "Difficulty_" + str(ELExpeditionTrials.LEVELS[index])
		medal.level = index
		medal.pressed.connect(func(): picked.emit(str(ELExpeditionTrials.LEVELS[index])))
		add_child(medal)
	refresh()
	_lay()

func refresh() -> void:
	for medal: Node in get_children():
		if medal is not Medal: continue
		medal.picked = medal.level == ELExpeditionTrials.level(difficulty)
		medal.won = medal.level <= best
		var key := str(ELExpeditionTrials.LEVELS[medal.level])
		medal.tooltip_text = ELExpeditionTrials.title(profile, key) + "\n" + "\n".join(ELExpeditionTrials.rules(profile, key))
		if medal.won: medal.tooltip_text += "\n" + ELExpeditionContent.text(profile, "Won with this hero.", "Пройдено этим героем.")
		medal.accessibility_name = ELExpeditionTrials.title(profile, key)
		medal.accessibility_description = medal.tooltip_text
		medal.queue_redraw()
	queue_redraw()

func _pitch() -> float: return minf(SIDE + 7.0, (size.x * 0.56) / ELExpeditionTrials.LEVELS.size())

func _lay() -> void:
	var side := minf(minf(SIDE, _pitch() - 5.0), size.y - 14.0)
	for medal: Node in get_children():
		if medal is not Medal: continue
		medal.size = Vector2.ONE * side
		medal.position = Vector2(12.0 + medal.level * _pitch(), (size.y - side) * 0.5)
	queue_redraw()

func _words(text: String, font: Font, wide: float) -> TextParagraph:
	var words := TextParagraph.new()
	words.width = wide
	words.max_lines_visible = 3 if size.y > 70.0 else 2
	words.text_overrun_behavior = TextServer.OVERRUN_TRIM_WORD_ELLIPSIS
	words.add_string(text, font, 13)
	return words

func _draw() -> void:
	draw_style_box(ELExpeditionLook.plate(Color("1a1712f2"), ELExpeditionLook.LINE, 0.0, 1, 5), Rect2(Vector2.ZERO, size))
	var middle := size.y * 0.5
	draw_line(Vector2(24, middle), Vector2(12.0 + (ELExpeditionTrials.LEVELS.size() - 1) * _pitch() + 10.0, middle), Color("6b5836"), 2.0)
	var left := 12.0 + ELExpeditionTrials.LEVELS.size() * _pitch() + 10.0
	var wide := size.x - left - 12.0
	var level := ELExpeditionTrials.level(difficulty)
	var font := get_theme_font("font", "Label")
	var title := ELExpeditionTrials.title(profile, difficulty)
	var rule := ELExpeditionTrials.rule(profile, level)
	var words := _words(rule, font, wide)
	if level > 1:
		# The inspector lists them all; here only when there is room.
		var more := _words(rule + " " + ELExpeditionContent.text(profile, "Earlier trials stay.", "Прежние испытания остаются."), font, wide)
		if more.get_line_count() <= more.max_lines_visible: words = more
	var tall := 22.0 + words.get_size().y
	var y := (size.y - tall) * 0.5
	draw_string(ELExpeditionLook.serif(), Vector2(left, y + 16), title, HORIZONTAL_ALIGNMENT_LEFT, wide, 17, ink(level))
	words.draw(get_canvas_item(), Vector2(left, y + 22), ELExpeditionLook.MUTED)

## From lamp-light to embers as the road gets harder.
static func ink(level: int) -> Color:
	return Color("e6cd9a").lerp(Color("ff6f4a"), float(level) / (ELExpeditionTrials.LEVELS.size() - 1))

class Medal extends Button:
	var level := 0
	var picked := false
	var won := false

	func _init() -> void:
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for state: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			add_theme_stylebox_override(state, StyleBoxEmpty.new())

	func _ready() -> void:
		for event: Signal in [mouse_entered, mouse_exited, focus_entered, focus_exited]: event.connect(queue_redraw)

	func _draw() -> void:
		var at := size * 0.5
		var radius := size.x * 0.5
		var tone := ELExpeditionTrialPicker.ink(level)
		var lit := is_hovered() or has_focus(true)
		draw_circle(at, radius, Color("0b0a08"), true, -1.0, true)
		draw_circle(at, radius - 2.0, (Color("8a6420") if won else Color(tone, 1.0).darkened(0.78)).lightened(0.12 if lit else 0.0), true, -1.0, true)
		draw_arc(at, radius - 1.5, 0, TAU, 40, ELExpeditionLook.GOLD if picked or won or lit else Color(tone, 0.6), 3.0 if picked else 1.5, true)
		if picked: draw_arc(at, radius + 2.5, 0, TAU, 40, Color("fff0c8"), 2.0, true)
		if level == 0:
			ELExpeditionLook.draw_icon(self, "fight", at, radius * 0.6)
			return
		var font := ELExpeditionLook.serif()
		var text: String = ["", "I", "II", "III", "IV", "V", "VI"][level]
		var points := int(radius * 0.95)
		var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x
		draw_string(font, at + Vector2(-wide * 0.5, points * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, points, Color("fff0c8") if won else tone)
