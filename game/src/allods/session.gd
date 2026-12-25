class_name ELAllodsSession
extends CanvasLayer
## Everything specific to local Allods duels lives in this layer. The host
## keeps its battle camera, hand, timeline, hotkeys and opponent controller.
var game: Node
var table: ELAllodsTable
var tray: ELAllodsChoices
var result_shown:=false
## The creature a card with a rune was dropped on, until its version is chosen.
var _aim:=-1

func _ready() -> void:
	layer=8
	game=get_parent()
	table=ELAllodsTable.new()
	table.prepare_portraits=_prepare_portraits
	table.hide()
	add_child(table)
	table.play_requested.connect(play)
	table.rematch_requested.connect(func(first: int):retry(randi()&0x7fffffff,first))
	table.closed.connect(_close)
	tray=ELAllodsChoices.new()
	tray.hide()
	add_child(tray)
	tray.chosen.connect(_choose)
	tray.cancelled.connect(func():
		_aim=-1
		game._refresh())

## Use the same loading screen and cut parts as chapter loading. The
## portrait studio already yields a frame for each shot, so enqueue each
## new progress stage without forcing a second draw in frame_post_draw.
func _prepare_portraits(source: ELAllodsProfile) -> void:
	var cover: CanvasLayer=game._loading_cover(table.host)
	var bar: Control=cover.get("panel")
	var label:=table.label(bar,Rect2(0,0,580,40),"Reading the islands…",22,table.LIT,true,table.CENTER)
	label.set_anchors_and_offsets_preset(Control.PRESET_CENTER,Control.PRESET_MODE_KEEP_SIZE)
	label.anchor_top=0.66
	label.anchor_bottom=0.66
	label.add_theme_constant_override("outline_size",6)
	label.add_theme_color_override("font_outline_color",Color("130902dc"))
	await ELAllodsStudio.prepare(table,source,func(n: int,total: int):
		label.text=table._t("Preparing portraits   %d / %d")%[n+1,total]
		bar.show_progress(float(n+1)/total,false)
	)
	cover.hide()
	cover.queue_free()

## The Evil Islands settings over the main menu, whose music plays on.
func open(source: ELProfile) -> void:
	game._hide_front_menu(true)
	table.open(source)

## The former Allods duel screen, for `--allods` and the checks.
func open_lobby(source: ELProfile) -> void:
	game._hide_front_menu()
	game._use_second_balance()
	table.native_menu=game.front_menu
	table.open_lobby(source)

func _close() -> void:
	game._show_front_menu()

func blocking() -> bool:
	return table.is_visible_in_tree() or tray.is_visible_in_tree()

func play(d: ELAllodsDuel) -> void:
	table.hide()
	result_shown=false
	game.demo=false
	game.mode_select.select(1 if d.setup.get("local_two",false) else 0)
	game.hot_side=-1
	game.hot_pending=false
	game.hot_views=[[],[]]
	game._hide_front_menu()
	game._start(d.profile.id,d.setup,d)

func retry(seed_value: int, first: int) -> void:
	var options: Dictionary=game.duel.setup.duplicate(true)
	options.first_side=first
	options.allods_id=str(Time.get_unix_time_from_system())+"-"+str(seed_value)
	var d:=ELAllodsDuel.new()
	if not d.start(game.duel.profile,seed_value,options):
		game._notice(d.error)
		return
	play(d)

func on_result(d: ELAllodsDuel) -> void:
	if result_shown: return
	result_shown=true
	# Only the former duel screen has a result page and research of its own.
	if table.study==null or not table.lobby or not d.setup.has("allods_picks"): return
	game._set_auto(false)
	table.results(d,table.study.award(d))

## Only the five leftmost cards on the combat rail survive the end of
## your attack. A returned card can sit at the right even if drawn earlier.
## The host reuses these buttons whenever the hand changes.
## The card says so in its hint; its picture stays like the others.
static func mark_overflow(button: TextureButton, risk: bool, ru: bool) -> void:
	if risk: button.tooltip_text+="\n"+ELAllodsText.say("Outside the five spells you keep after combat. Play a spell to make room.",ru)

func card_pressed(d: ELAllodsDuel, index: int, aim:=-1) -> bool:
	var legal:=d.island_commands(index)
	if legal.is_empty(): return false
	_aim=aim
	if ELAllodsChoices.needed(d,index):
		game.selection=-1
		game._hand_drag_cancel()
		tray.offer(d,index)
		game._refresh()
		return true
	if legal.size()==1 and int(legal[0].target)==-1:
		_choose(legal[0])
		return true
	return false

func _choose(action: Dictionary) -> void:
	var d:=game.duel as ELAllodsDuel
	if not d or d.phase==ELDuel.Phase.FINISHED: return
	game.selection=-1
	game.selection_power=0
	var aim:=_aim
	_aim=-1
	if action.target==-2 and not d.island(action.card):
		# An original spell with a rune goes on as it does without one.
		game._aim_card(int(action.index),int(action.power))
		if aim>=0 and game.selection>=0: game._target(aim)
		return
	if action.target==-2 and aim>=2 and d.valid_targets(action.card).has(aim):
		action=action.duplicate()
		action.target=aim
	if action.target==-2:
		game.selection=int(action.index)
		game.selection_power=int(action.power)
		game._hint(ELAllodsText.say("Choose a creature for %s. Esc cancels.",d.catalogue().russian)%d.card_name(action.card))
	elif not d.cast(action.index,action.target,action.grave,action.power):
		game._hint(ELAllodsText.say(d.error,d.catalogue().russian))
	game._refresh()

func vision(d: ELAllodsDuel, side: int) -> void:
	# Nobody is there to close the tray in a demo battle or a replay.
	if game.duel!=d or game.auto_combat or game.demo or game.replay_player!=null or not game._local_side(side): return
	tray.reveal(d,side)
	game._refresh()

func load_game() -> void:
	var path:=ELAllodsProfile.save_path(game.profile.id)
	var doc: Variant=JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	var battle:=ELAllodsDuel.new()
	if doc is not Dictionary or not battle.restore(game.profile,doc):
		game._notice(table._t(battle.error if not battle.error.is_empty() else "No saved Allods duel for this edition."))
		return
	table.restore_choices(battle)
	play(battle)
	game._restore_orbit(ELMatchSave.session(doc.get("session")).camera)
