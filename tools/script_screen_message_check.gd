extends SceneTree
## Headless check: a second-game script's ExMessageToScreen reaches the screen,
## as the original's message list (option ShowChatMessages, on by default)
## shows it on the map and in battle.
## - battle: a mob script's line joins the battle notice list below the
##   icons, white or in the script's colour, and holds 5 s;
## - with show_chat off the line only goes to the log;
## - map: the line joins the top-left message list, coloured the same way.
##
##   godot --headless --path game --script ../tools/script_screen_message_check.gd
##
## Needs the second game's files (user://profiles.json).

const SCRIPT := "verification/screen_message.scp"
const SOURCE := """
function CHook_BeginMyTurn(turn)
	ExMessageToScreen("Plain line")
	ExMessageToScreen("Red line", 255, 0, 0)
end
"""

var failures: Array[String] = []

func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: failures.append(what)

func frames(count: int) -> void:
	for i in count: await process_frame

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	root.size = Vector2i(1280, 720)
	var view: Node = load("res://scenes/duel.tscn").instantiate()
	root.add_child(view)
	await frames(3)
	if not view.profiles.has("el2"):
		print("SKIP: no el2 files configured")
		quit(0)
		return
	view._hide_front_menu()
	var chunk := ELLuaVM.compile_source(SOURCE.to_utf8_buffer(), SCRIPT)
	check(not chunk.is_empty() and chunk[0] == 27, "the test chunk compiles")
	ELBattleScripts.fixtures[ELBattleScripts.chunk_path(SCRIPT)] = chunk
	for shown: bool in [true, false]:
		view.settings.values.show_chat = shown
		view._start("el2", {"first_side": 0}, null, 441)
		var duel: ELDuel = view.duel
		duel.scripts = ELBattleScripts.new(duel)
		duel.scripts.load_all([{"name": SCRIPT, "side": 1}])
		duel.scripts.in_combat = true
		check(duel.scripts.states.size() == 1 and duel.scripts.notes.is_empty(), "the mob script loads (show_chat %s)" % shown)
		var notices: Array[Dictionary] = []
		duel.event.connect(func(data: Dictionary): if data.kind == "script_notice": notices.append(data))
		view.notices.lines.clear()
		duel.scripts.dispatch("CHook_BeginMyTurn", [1.0])
		view._skip_battle_presentation()
		await frames(2)
		check(notices.size() == 2 and notices[1].get("colour") == Color8(255, 0, 0) and not notices[0].has("colour"), "the native reports both lines, the second in the script's colour")
		var texts: Array = view.notices.lines.map(func(line: Dictionary) -> String: return line.text)
		if shown:
			check(texts == ["Plain line", "Red line"], "the lines join the battle notice list (%s)" % [texts])
			if view.notices.lines.size() == 2:
				check(view.notices.lines[0].colour == Color.WHITE and view.notices.lines[1].colour == Color8(255, 0, 0), "white unless the script gives a colour")
				check(float(view.notices.lines[0].hold) == ELSecondAdventureHud.MESSAGE_LIFE, "a line holds 5 s like the map's message list")
		else:
			check(texts.is_empty(), "with chat messages off no line shows (%s)" % [texts])
		check(view.logs.has("Plain line") and view.logs.has("Red line"), "the lines go to the battle log")
	view.settings.values.show_chat = true
	ELBattleScripts.fixtures.clear()
	view.queue_free()
	await frames(2)
	# The map's message list takes the same colour.
	var hud := ELSecondAdventureHud.new()
	hud.message_layer = Control.new()
	root.add_child(hud.message_layer)
	hud.add_message("Map line", "", Color8(0, 255, 0))
	hud.add_message("   ")
	check(hud.messages.size() == 1 and hud.messages[0].colour == Color8(0, 255, 0), "the map's message list keeps a script line's colour and skips an empty one")
	hud.message_layer.queue_free()
	print("SCRIPT SCREEN MESSAGE CHECK: %d failure(s)" % failures.size())
	quit(0 if failures.is_empty() else 1)
