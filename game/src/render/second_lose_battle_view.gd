class_name ELSecondLoseBattleView
extends Control
## Second-game LoseBattle screen (CLoseBattle). After a played adventure battle
## that no player-one hero won, the full-screen GOOD_DEFEAT picture (the
## 1024x768 Res2 tiles) fades in with "Нажмите любую клавишу" (LoseBattle_Text1);
## once it is up, any key or click fades it out to black over one second, and
## the map fades in from the black. The screen is black from its first frame,
## so the map never shows between the battle and the picture (player report
## #139); the battle's last picture lies over the black while the defeat
## picture fades in, as in the original (#462). Wider windows use the mission defeat picture's extensions.
## The story campaign of the Allods shows its own defeat picture. The
## screen plays the defeat theme (Buttons/GoodDefeat.wav, as the lost
## mission's WinLose picture does) from its start until it closes.

signal closed

const PANEL := "LoseBattle"
const DESIGN := ELWinLoseScreen.DESIGN
const FADE_IN := 1.0
const FADE_OUT := 1.0
const FADE_BACK := 1.0
const SOUND := "Buttons/GoodDefeat.wav"

## The sound requested by the last screen shown (checks read it).
static var last_sound := ""

var hud: ELSecondAdventureHud
var canvas: Control
var art: Control
var hint: Label
## 0 fading in, 1 waiting for a key, 2 fading out to black, 3 the map
## fading in.
var stage := 0
var black: ColorRect
## The lost battle's last picture, until the defeat picture covers it.
var battle: TextureRect
var _pieces: Array[Dictionary] = []
var _wide_picture: Texture2D
## The picture's blurred copy beside it in a still wider window.
var _blurred: Texture2D
var _backdrop: Control
var _clock := 0.0
var _player: AudioStreamPlayer

func build(owner: ELSecondAdventureHud, frame: Image = null) -> void:
	hud = owner
	name = "LoseBattle"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	black = ColorRect.new()
	black.color = Color.BLACK
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(black)
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if frame != null and not frame.is_empty():
		battle = TextureRect.new()
		battle.name = "LostBattle"
		frame.convert(Image.FORMAT_RGB8)
		battle.texture = ImageTexture.create_from_image(frame)
		battle.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		battle.stretch_mode = TextureRect.STRETCH_SCALE
		battle.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(battle)
		battle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop = Control.new()
	_backdrop.name = "WideBackdrop"
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.draw.connect(func(): ELWinLoseScreen.draw_backdrop(_backdrop, size, _blurred, _wide_picture, canvas.scale.x, 1.0))
	add_child(_backdrop)
	canvas = Control.new()
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(canvas)
	art = Control.new()
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.draw.connect(_draw_art)
	canvas.add_child(art)
	var row: Dictionary = hud._controls.get("LoseBattle_Text1", {})
	hint = Label.new()
	hint.name = "LoseBattle_Text1"
	hint.text = hud.text(str(row.get("Text", "")))
	hint.add_theme_font_override("font", hud.face_bold)
	hint.add_theme_font_size_override("font_size", int(row.get("FontSize", 18)))
	hint.add_theme_color_override("font_color", Color("d6bb88"))
	hint.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	hint.add_theme_constant_override("shadow_offset_x", 1)
	hint.add_theme_constant_override("shadow_offset_y", 1)
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(hint)
	for piece_row: Dictionary in hud.rows(PANEL, ["Res2"]):
		var piece := hud.cut(piece_row)
		if not piece.is_empty(): _pieces.append(piece)
	var picture := ELWinLoseScreen.compose_picture(_pieces)
	var own := ELWinLoseScreen.allods_pictures(hud.profile, picture, false)
	if own.is_empty(): _wide_picture = ELWinLoseScreen.wide_picture(picture, ELWinLoseScreen.EL2_DEFEAT_OVERLAY)
	else:
		_pieces = own.pieces
		_wide_picture = own.wide
		picture = own.picture
	if picture != null: _blurred = ELWinLoseScreen.blur(picture.duplicate())
	resized.connect(_layout)
	_fade(0.0)
	_layout()
	_play_sound(hud.profile)

func _play_sound(profile: ELProfile) -> void:
	last_sound = ELAdventureAudio.IslandMusic.defeat_sound(profile, SOUND)
	if profile == null or ELUiSounds.volume <= 0.0 or last_sound.is_empty(): return
	var stream := ELAudio.sound(profile, last_sound)
	if stream == null: return
	_player = AudioStreamPlayer.new()
	_player.name = "DefeatSound"
	add_child(_player)
	_player.stream = stream
	_player.volume_db = linear_to_db(ELUiSounds.volume)
	_player.play()

func _layout() -> void:
	if size.x <= 0 or size.y <= 0: return
	var factor := ELFrontMenu.artwork_scale(size, _wide_picture)
	canvas.scale = Vector2(factor, factor)
	canvas.position = (size - DESIGN * factor) * 0.5
	canvas.size = DESIGN
	art.size = canvas.size
	var row: Dictionary = hud._controls.get("LoseBattle_Text1", {})
	hint.position = Vector2(float(row.get("Left", 43)) + float(row.get("ShiftX", 0)), float(row.get("Top", 540)) + float(row.get("ShiftY", 168)))
	hint.size = Vector2(maxf(float(row.get("Width", 238)), hint.get_minimum_size().x), float(row.get("Height", 20)))
	art.queue_redraw()
	_backdrop.queue_redraw()

func _fade(alpha: float) -> void:
	canvas.modulate.a = alpha
	_backdrop.modulate.a = alpha

func _draw_art() -> void:
	if ELFrontMenu.use_wide_texture(size, _wide_picture):
		ELFrontMenu.draw_wide_texture(art, _wide_picture)
		return
	for piece: Dictionary in _pieces: art.draw_texture_rect_region(piece.texture, piece.rect, piece.source)

func _process(delta: float) -> void:
	_clock += delta
	match stage:
		0:
			_fade(clampf(_clock / FADE_IN, 0.0, 1.0))
			if _clock >= FADE_IN:
				stage = 1
				_clock = 0.0
				if battle != null:
					battle.queue_free()
					battle = null
		2:
			_fade(clampf(1.0 - _clock / FADE_OUT, 0.0, 1.0))
			if _clock >= FADE_OUT:
				stage = 3
				_clock = 0.0
				# The map takes the keys and clicks again while it fades in.
				mouse_filter = Control.MOUSE_FILTER_IGNORE
				if _player != null: _player.stop()
				closed.emit()
		3:
			black.modulate.a = clampf(1.0 - _clock / FADE_BACK, 0.0, 1.0)
			if _clock >= FADE_BACK: queue_free()

## Any key or click once the picture is up starts the fade out.
func dismiss() -> bool:
	if stage != 1: return false
	stage = 2
	_clock = 0.0
	return true

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		dismiss()
		accept_event()
