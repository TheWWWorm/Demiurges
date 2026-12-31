extends SceneTree
## Player reports #358, #362, #363 and #517 (battle controls, both games).
##
## #358: the camera view chosen with F1-F4 is the one the next battle starts
## on, as in both originals (their AutoCameraView option, kept between battles
## and written back with the settings).
##
## #362: a click on a hand card left it focused, so Enter (alone or with
## Space) worked that card again. The battle panel's controls now take no
## keyboard focus: Enter and Space work none of them.
##
## #363: a battle button worked by its hotkey (end of phase, attack with all,
## auto combat, the panel tabs) plays the button's own click sound, as a
## mouse click does.
## #517: hovering lights a phase button without pushing its face in.
##
##   godot --headless --path game --script ../tools/issues_358_362_363_check.gd
##
## Needs the original games' files (user://profiles.json). F1-F4 write the
## settings file; the check puts the file back as it was when it ends.

var fails := 0

func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: fails += 1

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json")) if FileAccess.file_exists("user://profiles.json") else null
	if paths is not Dictionary:
		print("SKIP: no original game files configured (user://profiles.json)")
		quit(0)
		return
	var kept_settings: Variant = FileAccess.get_file_as_bytes("user://settings.json") if FileAccess.file_exists("user://settings.json") else null
	for edition: String in ["el1", "el2"]:
		if not paths.has(edition):
			print("SKIP: no %s files configured" % edition)
			continue
		await _edition(edition)
	if kept_settings == null: DirAccess.remove_absolute(ProjectSettings.globalize_path("user://settings.json"))
	else: FileAccess.open("user://settings.json", FileAccess.WRITE).store_buffer(kept_settings)
	print("ISSUES 358/362/363/517: %d failure(s)" % fails)
	quit(fails)

func _edition(edition: String) -> void:
	var view: Node = load("res://scenes/duel.tscn").instantiate()
	view.demo = true
	root.add_child(view)
	await process_frame
	if not view.profiles.has(edition):
		print("SKIP: %s files could not be mounted" % edition)
		view.queue_free()
		await process_frame
		return
	root.size = Vector2i(1440, 900)
	view._start(edition)
	await _idle(view)
	await _camera_view(view, edition)
	view.demo = false
	await process_frame
	view._layout_hud()
	var duel: ELDuel = view.duel
	for i in 600:
		if view._human_turn() and duel.phase == ELDuel.Phase.ATTACK: break
		view.ai_clock = -1000.0
		await process_frame
	if not view._human_turn():
		check(false, "%s: the player gets a turn" % edition)
	else:
		await _enter_space(view, edition)
		await _hotkey_sounds(view, edition)
	view.queue_free()
	await process_frame
	await process_frame

# --- #358 ---------------------------------------------------------------------

func _camera_view(view: Node, edition: String) -> void:
	var label := "%s #358" % edition
	check(view.battle_camera_presets_active(), "%s: F1-F4 are offered in the battle" % label)
	for wanted: int in [2, 1]:
		_key(KEY_F1 + wanted)
		await process_frame
		check(view.auto_camera.view_index == wanted, "%s: F%d picks view %d (%d)" % [label, wanted + 1, wanted + 1, view.auto_camera.view_index + 1])
		var standing: Dictionary = view.auto_camera.standing_view()
		var before: Vector3 = view.camera_target
		# A new battle in the same session.
		view._start(edition)
		await _idle(view)
		check(view.auto_camera.view_index == wanted, "%s: the next battle starts on view %d (%d)" % [label, wanted + 1, view.auto_camera.view_index + 1])
		check(view.camera_target.is_equal_approx(before) and view.auto_camera.standing_view().hash() == standing.hash(), "%s: with that view's camera" % label)
		# Written back with the settings: a restart reads it.
		var stored := ELSettings.new()
		stored.load_file()
		stored.use_edition(edition)
		check(int(stored.values.get("auto_camera_view", -1)) == wanted, "%s: view %d is in the saved settings" % [label, wanted + 1])

# --- #362 ---------------------------------------------------------------------

func _enter_space(view: Node, edition: String) -> void:
	var label := "%s #362" % edition
	var duel: ELDuel = view.duel
	var side := duel.active_side()
	duel.heroes[side].mana = maxi(int(duel.heroes[side].mana), 30)
	view.duel._give_card(side, "ZAPP", -1, true)
	view._refresh()
	await create_timer(1.0).timeout
	var zap: TextureButton = null
	view.card_scroll.scroll_horizontal = 0
	for child: Node in view.hand.get_children():
		if child is TextureButton and child.get_meta("card", "") == "ZAPP" and not child.disabled: zap = child
	if zap == null:
		check(false, "%s: Zap is in the hand" % label)
		return
	var at: Vector2 = zap.get_global_transform_with_canvas() * (zap.size * 0.5)
	_mouse(at, true)
	_mouse(at, false)
	await process_frame
	check(view.selection >= 0 and duel.heroes[side].hand[view.selection] == "ZAPP", "%s: a click picks the spell" % label)
	check(root.gui_get_focus_owner() == null, "%s: the clicked card takes no keyboard focus (%s)" % [label, root.gui_get_focus_owner()])
	_key(KEY_ESCAPE)
	await process_frame
	check(view.selection == -1, "%s: Esc puts it back" % label)
	for keys: Array in [[KEY_ENTER], [KEY_KP_ENTER], [KEY_SPACE, KEY_ENTER]]:
		for code: int in keys: _key(code, true, false)
		for code: int in keys: _key(code, false, false)
		await process_frame
		check(view.selection == -1 and duel.heroes[side].hand.has("ZAPP"), "%s: %s works no card" % [label, " + ".join(keys.map(func(code: int) -> String: return OS.get_keycode_string(code)))])	# No battle panel control can hold the keyboard.
	var focusable: Array[String] = []
	for node: Node in view.hud_root.find_children("*", "Control", true, false):
		if (node as Control).get_focus_mode_with_override() != Control.FOCUS_NONE: focusable.append(str(node.get_path()))
	check(focusable.is_empty(), "%s: no panel control takes focus (%s)" % [label, ", ".join(focusable.slice(0, 4))])

# --- #363 ---------------------------------------------------------------------

func _hotkey_sounds(view: Node, edition: String) -> void:
	var label := "%s #363" % edition
	var duel: ELDuel = view.duel
	var side := duel.active_side()
	var before: Array = duel.creatures.keys()
	duel.cast_free(side, "GROG", [], false)
	await _idle(view)
	for id: int in duel.creatures:
		if before.has(id): continue
		duel.creatures[id].sick = false
		duel.creatures[id].resting = false
		duel.creatures[id].base = [2, 9]
		duel.creatures[id].flags = []
		duel._refresh_stats(duel.creatures[id])
	view._refresh()
	await process_frame
	check(not view.attack_button.disabled, "%s: attack with all is open" % label)
	_phase_buttons(view, edition)
	var sound: String = str(view.attack_button.get_meta("ui_sound", ""))
	var count := ELUiSounds.history.size()
	_action(view, "attack_all")
	await process_frame
	check(not duel.attacks.is_empty(), "%s: the attack hotkey sends the creature" % label)
	check(not sound.is_empty() and ELUiSounds.history.size() == count + 1 and ELUiSounds.history.back() == sound, "%s: with the attack button's sound (%s)" % [label, ELUiSounds.history.slice(count)])
	# A shut button stays silent.
	await _idle(view)
	view._refresh()
	if view.attack_button.disabled:
		count = ELUiSounds.history.size()
		_action(view, "attack_all")
		await process_frame
		check(ELUiSounds.history.size() == count, "%s: the attack hotkey is silent while the button is shut" % label)
	for action: String in ["artifacts", "hand", "graveyard", "enchantments"]:
		var name := action.capitalize()
		if ELSettings.hotkey_defaults(edition, action).is_empty() or not view.rail.tabs.has(name): continue
		sound = str(view.rail.tabs[name].get_meta("ui_sound", ""))
		count = ELUiSounds.history.size()
		_action(view, action)
		await process_frame
		check(ELUiSounds.history.size() > count and ELUiSounds.history.back() == sound, "%s: the %s hotkey plays its tab's sound (%s)" % [label, action, ELUiSounds.history.slice(count)])
	check(view.rail.artifacts_shown == false and view.rail.graveyard_shown == false, "%s: the tabs follow their hotkeys" % label)
	# Auto combat: on with its socket's sound, off with the stop control's.
	check(not view.auto_button.disabled, "%s: auto combat is open" % label)
	for turning_on: bool in [true, false]:
		var button: BaseButton = view.auto_button if turning_on else view.auto_off_button
		sound = str(button.get_meta("ui_sound", ""))
		count = ELUiSounds.history.size()
		_action(view, "auto_combat")
		await process_frame
		check(view.auto_combat == turning_on, "%s: the auto combat hotkey turns it %s" % [label, "on" if turning_on else "off"])
		check(not sound.is_empty() and ELUiSounds.history.size() > count and ELUiSounds.history[count] == sound, "%s: with the %s sound (%s)" % [label, "socket's" if turning_on else "stop control's", ELUiSounds.history.slice(count)])
	sound = str(view.end_face.get_meta("ui_sound", ""))
	var phase := duel.phase
	count = ELUiSounds.history.size()
	_action(view, "end_phase")
	await process_frame
	check(duel.phase != phase or duel.active_side() != side, "%s: the end-of-phase hotkey ends the phase" % label)
	check(not sound.is_empty() and ELUiSounds.history.size() > count and ELUiSounds.history[count] == sound, "%s: with the end-of-phase button's sound (%s)" % [label, ELUiSounds.history.slice(count)])

## Hover, press, then drag away without performing the action. End phase
## takes input on a separate button that its artwork mirrors.
func _phase_buttons(view: Node, edition: String) -> void:
	for entry: Array in [[view.attack_button, "attack"], [view.end_face, "end"], [view.auto_button, "auto"]]:
		var face: ELCutPartButton = entry[0]
		var button := face.mirror if face.mirror != null else face
		var label := "%s #517 %s" % [edition, entry[1]]
		var at := button.get_global_transform_with_canvas() * (button.size * 0.5)
		_hover(at)
		var mode := button.get_draw_mode()
		check(mode == BaseButton.DRAW_HOVER and face._face_layers(mode) == ["normal", "hover"] and not face.pieces.hover.is_empty(), "%s: hovering lights the raised face" % label)
		_mouse(at, true)
		check(face._face_layers(button.get_draw_mode()) == ["pressed"] and not face.pieces.pressed.is_empty(), "%s: the face sinks on mouse down" % label)
		_mouse(Vector2(30, 30), false)
		check(face._face_layers(button.get_draw_mode()) == ["normal"], "%s: dragging off restores the raised face" % label)

## Presses the action's first default key.
func _action(view: Node, action: String) -> void:
	var code: int = ELSettings.hotkey_defaults(view.profile.id, action)[0]
	_key(code & KEY_CODE_MASK, true, true, code)

func _key(keycode: int, pressed := true, release := true, masks := 0) -> void:
	for down: bool in ([true, false] if release and pressed else [pressed]):
		var event := InputEventKey.new()
		event.keycode = keycode
		event.physical_keycode = keycode
		event.unicode = 32 if keycode == KEY_SPACE else 0
		event.pressed = down
		event.ctrl_pressed = masks & KEY_MASK_CTRL != 0
		event.alt_pressed = masks & KEY_MASK_ALT != 0
		event.shift_pressed = masks & KEY_MASK_SHIFT != 0
		root.push_input(event, true)

func _hover(at: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	root.push_input(motion, true)

func _mouse(at: Vector2, pressed: bool) -> void:
	_hover(at)
	var event := InputEventMouseButton.new()
	event.position = at
	event.global_position = at
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	root.push_input(event, true)

func _idle(view: Node) -> void:
	for i in 900:
		view.ai_clock = -1000.0
		await process_frame
		if not view._cast_busy() and not view._presentation_held() and view._hits_waiting.is_empty() and view._arrivals.is_empty() \
				and view._effect_cast.is_empty() and not view._shown_held() and not view.figures_turning(): return
