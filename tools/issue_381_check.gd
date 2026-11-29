extends SceneTree
## Check of #381 (0.30.5 report): a second-game quest reward in a story
## dialogue plays in the original's order. The scripts queue the reward
## (ExSendLootMessage) after a line; the original puts it on the mission's
## action list (the Loot effect and sound on the hero, a 30-tick wait, the
## effect's end, the received-cards box), runs those one after another, and
## only runs the script's command queue again once the list is empty. So:
## 1. the line closes, 2. the effect plays, 3. after the 30 ticks the cards
## box opens, 4. once it is closed the dialogue goes on.
##
## Runs the real final scene of chapter 11 (Vitals: the commander's reward,
## then the forester's line) and records when the line closes, the effect
## starts and ends, the cards box opens and closes and the next line opens.
##
##   godot --headless --path game --script ../tools/issue_381_check.gd
##
## Windowed (no --headless), `-- --capture=<folder>` also saves a picture at
## each step. Needs the second game's files (user://profiles.json); without
## them it is skipped.

const LINE := "MV_M11_S08_P01_MV_COMMANDER_11"
const NEXT_LINE := "MV_M11_S06_P04_FV_FORESTER_11"
## The original's name for the reward effect, and its length in mission ticks.
const LOOT_EFFECT := "SendLootMessageBonus"
const LOOT_TICKS := 30

var failures: Array[String] = []
var events: Array[Dictionary] = []
var view: ELAdventureView
var capture_folder := ""
var _start := 0
var _box_shown := false
var _box_style := ""
var _effect_on := false
var _together := false

func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: failures.append(what)

func _initialize() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--capture="): capture_folder = argument.trim_prefix("--capture=")
	_run.call_deferred()

func _run() -> void:
	root.size = Vector2i(1600, 900)
	var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json")) if FileAccess.file_exists("user://profiles.json") else null
	if paths is not Dictionary or not paths.has("el2"):
		print("SKIP: no second-game files configured (user://profiles.json)")
		quit(0)
		return
	var profile := ELProfile.new()
	if not profile.mount("el2", str(paths.el2)):
		print("SKIP: the second game's files could not be mounted")
		quit(0)
		return
	var settings := ELSettings.new()
	settings.use_edition("el2")
	view = ELAdventureView.new()
	root.add_child(view)
	var built := view.build(profile, {"file_name": "e2mission11"}, settings, 1)
	check(built, "the Vitals map builds: %s" % view.error)
	if not built:
		quit(1)
		return
	var state := view.state
	var director := view.director
	if view._mission_fade != null: await view._mission_fade.tree_exited
	# Let the chapter's opening scene play out, answering its lines.
	var quiet := 0
	for frame in 6000:
		quiet = quiet + 1 if director.dialogue.is_empty() and state.commands.is_empty() and director.movement.is_empty() and (not director.has_method("actions_running") or not director.call("actions_running")) else 0
		if quiet > 60: break
		if not director.dialogue.is_empty() and view.second_dialogue.visible: director.acknowledge()
		await process_frame
	check(quiet > 60, "the opening scene is over")
	# The commander's reward: the main hero beside him with the chapter won,
	# the forester already met (his line follows the reward).
	var head := state.object(state.vm.globals.get("ID_H_HEAD", -1))
	state._native([state.main_hero, float(head.x) + 1.0, float(head.y)], "ExJumpToPos")
	var avatar: ELLuaVM.Table = state.vm.globals.get("Avatar")
	avatar.values["State"] = "Win"
	avatar.values["Forester"] = "Task"
	for i in 3: await process_frame
	director.presentation.connect(_on_presentation)
	_start = Time.get_ticks_msec()
	check(state.hook("OnStep_Final"), "the final scene starts: " + state.error)
	var shown_since := -1
	for frame in 4000:
		_watch()
		# Each box is read for half a second, then closed with its OK button.
		if view.second_dialogue.visible:
			if shown_since < 0: shown_since = Time.get_ticks_msec()
			elif Time.get_ticks_msec() - shown_since > 500:
				shown_since = -1
				_record("close", str(director.dialogue.get("text_id", "")), str(director.dialogue.get("box", "")))
				view.accept.pressed.emit()
		else: shown_since = -1
		await process_frame
		if _seen("close", NEXT_LINE) >= 0: break
	await process_frame
	_watch()
	for event: Dictionary in events: print("%6d ms  %-22s %s %s" % [event.at, event.what, event.text_id, event.box])
	_verify()
	print("ISSUE 381 CHECK: %d failure(s)" % failures.size())
	quit(0 if failures.is_empty() else 1)

func _on_presentation(data: Dictionary) -> void:
	match str(data.kind):
		"dialogue": _record("queued", str(data.dialogue.get("text_id", "")), str(data.dialogue.get("box", "")))
		"dialogue_closed": _record("closed", "", "")
		"action_effect", "action_effect_finished":
			_record(str(data.kind), str(data.name), "")
			# A window still up as the effect starts or ends shows with it.
			if view.second_dialogue.visible: _together = true

## The window and the effect as the player sees them.
func _watch() -> void:
	var box := view.second_dialogue
	var dialogue := view.director.dialogue
	if box.visible != _box_shown or (box.visible and box.style != _box_style):
		_box_shown = box.visible
		_box_style = box.style
		_record("open" if box.visible else "hidden", str(dialogue.get("text_id", "")) if box.visible else "", box.style if box.visible else "")
		if box.visible and box.style == "loot": events.back().rows = box.loot.size()
	var on: bool = view.effects.effects.has(LOOT_EFFECT) or view.effects.effects.has(ELAdventureView.REWARD_EFFECT)
	if on and box.visible: _together = true
	if on != _effect_on:
		_effect_on = on
		_record("effect_shown" if on else "effect_gone", "", "")

func _record(what: String, text_id: String, box: String) -> void:
	var event := {"what": what, "text_id": text_id, "box": box, "at": Time.get_ticks_msec() - _start, "index": events.size()}
	events.append(event)
	if capture_folder.is_empty() or DisplayServer.get_name() == "headless" or what in ["queued", "closed", "close"]: return
	# The picture of the frame this step shows in.
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(capture_folder)
	root.get_texture().get_image().save_png(capture_folder.path_join("%02d_%s%s.png" % [int(event.index), what, ("_" + box) if not box.is_empty() else ""]))

## The first event of a kind from `from` on (a line by its text id, a box by
## its style).
func _seen(what: String, key := "", from := 0) -> int:
	for i in range(from, events.size()):
		var event := events[i]
		if event.what == what and (key.is_empty() or event.text_id == key or event.box == key): return i
	return -1

func _verify() -> void:
	var line_open := _seen("open", LINE)
	var line_close := _seen("close", LINE)
	var effect := _seen("action_effect")
	var effect_end := _seen("action_effect_finished")
	var box_open := _seen("open", "loot")
	var box_close := _seen("close", "loot")
	var next_open := _seen("open", NEXT_LINE)
	check(line_open >= 0 and line_close > line_open, "the commander's line is shown and closed")
	check(effect > line_close, "1-2: the reward effect starts only once the line has closed")
	check(effect >= 0 and _seen("effect_shown", "", effect) >= 0, "2: the Loot effect plays on the hero")
	check(box_open > effect_end and effect_end > effect, "3: the cards box opens after the effect has ended")
	# (Saving pictures stalls frames, so the timing is only checked without them.)
	if effect >= 0 and box_open >= 0 and capture_folder.is_empty():
		var gap := int(events[box_open].at) - int(events[effect].at)
		var expected := LOOT_TICKS * 1000 / 15
		check(absi(gap - expected) <= 150, "3: the box opens the 30 mission ticks after the effect starts (%d ms, %d ms expected)" % [gap, expected])
	# The commander gives two each of three cards.
	check(box_open >= 0 and int(events[box_open].get("rows", 0)) == 6, "the box lists the six cards received")
	check(next_open > box_close and box_close > box_open, "4: the dialogue goes on only after the cards box is closed")
	check(_seen("queued", NEXT_LINE) > box_close, "4: the forester's line is not even queued before the box closes")
	check(not _together, "the effect never runs while the line or the cards box is shown")
