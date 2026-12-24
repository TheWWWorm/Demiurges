class_name ELUiSounds
extends RefCounted
## Interface button sounds, the same in both games. Every original button
## (PushButton, AutoButton, CheckButton, RadioButton, MultyButton) plays one
## sound from the sound archive when it acts: "Buttons/<Sound>.wav" from its
## Controls row, or Buttons/Click.wav when the row names none. A click on a
## disabled button plays Buttons/Error.wav instead. Nothing plays on hover.
## A radio button that is already chosen does not act and plays nothing.
## The sound uses the effects volume; a new interface sound replaces the one
## still playing (one interface channel).
const DEFAULT := "Buttons/Click.wav"
const ERROR := "Buttons/Error.wav"
const BUTTON_TYPES := ["PushButton", "AutoButton", "CheckButton", "RadioButton", "MultyButton"]
const HISTORY := 32

## Effects volume (0..1) of the edition being played; the settings, the
## Options previews and the audio hosts keep it current.
static var volume := 0.8
## The interface sounds played, newest last (at most HISTORY).
static var history: Array[String] = []
static var _player: AudioStreamPlayer
static var _last_frame := -1

## The sound a control plays: its Controls "Sound", the default click for a
## button without one or a control the original tables do not list, "" for a
## control that is not a button.
static func sound_of(profile: ELProfile, control: String) -> String:
	if profile == null: return DEFAULT
	if profile.button_sounds.is_empty():
		for row: Dictionary in profile.table("Controls").values():
			var type := str(row.get("Type", ""))
			var sound := str(row.get("Sound", ""))
			var path := ""
			if type in BUTTON_TYPES: path = DEFAULT if sound.is_empty() else "Buttons/%s.wav" % sound
			profile.button_sounds[str(row.get("Name", ""))] = path
		profile.button_sounds["_loaded"] = ""
	return str(profile.button_sounds.get(control, DEFAULT))

## The game whose archive a bound button plays from.
const SOURCE := &"ui_sound_from"

## Gives a button its original sound. `control` defaults to the node name.
## Binding again only changes the sound.
static func bind(button: BaseButton, profile: ELProfile, control := "") -> void:
	if button == null or profile == null: return
	var bound := button.has_meta(SOURCE)
	button.set_meta(SOURCE, profile)
	button.set_meta("ui_sound", sound_of(profile, control if not control.is_empty() else String(button.name)))
	# A check (OK) plate also answers Enter.
	ELCheckEnter.mark(button, profile, control if not control.is_empty() else String(button.name))
	if bound: return
	button.pressed.connect(func():
		# A covered button clicks after its action: a sound of the action's own
		# is then the button's sound.
		if button.has_meta(COVERED) and _last_frame == Engine.get_process_frames(): return
		play(button.get_meta(SOURCE), str(button.get_meta("ui_sound", ""))))
	button.gui_input.connect(func(event: InputEvent):
		if button.disabled and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			play(button.get_meta(SOURCE), ERROR))

## Gives a button a sound path of its own (screens whose original code sets one).
static func bind_path(button: BaseButton, profile: ELProfile, path: String) -> void:
	bind(button, profile)
	button.set_meta("ui_sound", path)

const COVER := &"ui_sounds_of"
const COVERED := &"ui_sound_covered"

## Every button the remake adds under `root`, now or later, gets the default
## click too, unless its screen has bound or silenced it by the time it is
## shown. Call again when `root` changes to another game.
static func cover(root: Node, profile: ELProfile) -> void:
	if root == null or profile == null: return
	root.set_meta(COVER, profile)
	for button: Node in root.find_children("*", "BaseButton", true, false): _cover_button(button)
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and not tree.node_added.is_connected(_button_added): tree.node_added.connect(_button_added)

static func _button_added(node: Node) -> void:
	# Its screen may name it and bind it right after adding it.
	if node is BaseButton and not node.has_meta("ui_sound"): _cover_button.call_deferred(node)

static func _cover_button(button: Variant) -> void:
	if not is_instance_valid(button) or button.is_queued_for_deletion() or (button.has_meta("ui_sound") and not button.has_meta(COVERED)): return
	var over: Node = button
	while over != null and not over.has_meta(COVER): over = over.get_parent()
	if over == null: return
	button.set_meta(COVERED, true)
	bind_path(button, over.get_meta(COVER), DEFAULT)

## A button whose own code plays what a click sounds like.
static func silence(button: BaseButton) -> void:
	button.set_meta("ui_sound", "")

## `channel` names a voice of its own for a sound the originals start on
## their general sample pool rather than as a button's click (the combat
## phase banner's): it neither cuts nor is cut by the interface channel.
static func play(profile: ELProfile, path: String, channel := "") -> bool:
	if path.is_empty() or profile == null: return false
	history.append(path)
	if channel.is_empty(): _last_frame = Engine.get_process_frames()
	if history.size() > HISTORY: history = history.slice(history.size() - HISTORY)
	if volume <= 0.0: return false
	var stream := ELAudio.sound(profile, path)
	if stream == null: return false
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null: return false
	var player := _channel_player(tree, channel)
	player.stream = stream
	player.volume_db = linear_to_db(maxf(0.0001, ELAudio.option_gain(volume, profile.id)))
	player.play()
	return true

static var _channels: Dictionary = {}

## The voice that plays `channel` ("" for the interface channel).
static func player_of(channel := "") -> AudioStreamPlayer:
	if channel.is_empty(): return _player if _player != null and is_instance_valid(_player) else null
	var player: Variant = _channels.get(channel)
	return player if player != null and is_instance_valid(player) else null

static func _channel_player(tree: SceneTree, channel: String) -> AudioStreamPlayer:
	var player := player_of(channel)
	if player != null: return player
	player = AudioStreamPlayer.new()
	# The wiki and the menus over a paused battle click too.
	player.process_mode = Node.PROCESS_MODE_ALWAYS
	player.name = "InterfaceSounds" if channel.is_empty() else "InterfaceSounds_" + channel
	tree.root.add_child(player)
	if channel.is_empty(): _player = player
	else: _channels[channel] = player
	return player

## The effects volume from a settings or volume dictionary.
static func use_volumes(values: Dictionary) -> void:
	volume = clampf(float(values.get("effects", volume)), 0.0, 1.0)
