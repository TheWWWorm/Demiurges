extends SceneTree
## Native UI smoke and interaction tests. Use a disposable APPDATA for
## --with-saves. By default, no player save is written. Run with a graphics
## driver for screenshots and actual 3D models. See docs/allods.md.
const Examples=preload("allods_positions.gd")

var game: Node
var screen: ELAllodsTable
var tray: ELAllodsChoices
var d: ELAllodsDuel
var failures:=0
var checks:=0
var args:=OS.get_cmdline_user_args()
var edition:="el1" if "--first" in args else "el2"
var output:=""

func _initialize() -> void:
	for arg in args:
		if arg.begins_with("--images="):
			output=arg.trim_prefix("--images=")
			DirAccess.make_dir_recursive_absolute(output)
	launch.call_deferred()

func want(label: String, got: Variant, expected: Variant=true) -> void:
	checks+=1
	if got!=expected:
		failures+=1
		printerr("FAIL ",label," GOT ",got," WANT ",expected," ",d.error if d else "")

func check_faces() -> void:
	var scratch:=Control.new()
	scratch.visible=false
	screen.sheet.add_child(scratch)
	for code: String in screen.book.definitions:
		var item:=screen.read_card(screen.book,code)
		for size in [Vector2(328,420),Vector2(319,438),Vector2(311,381),Vector2(338,502),Vector2(216,428)]:
			if size.x==311 and not code.begins_with("IS"): continue
			if size.x==216: item.hint="Enemy graveyard"
			var node:=screen.face(scratch,Rect2(Vector2.ZERO,size),item,size.x!=311)
			var rules:=node.get_node("Rules") as Label
			want("rules fit "+code+" "+str(size),rules.max_lines_visible<0 and rules.size.y+rules.position.y<=size.y-26)
			node.free()
	scratch.free()

func snap(tag: String) -> void:
	if output.is_empty() or DisplayServer.get_name()=="headless": return
	if tray and tray.visible:
		for i in 18: await process_frame
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	want(tag,root.get_texture().get_image().save_png(output.path_join(edition+"-"+tag+".png")),OK)

func idle() -> void:
	for i in 720:
		await process_frame
		if not game._cast_busy() and not game._melee_busy() and not game._display_lagging(): return
	want("presentation settles",false)

func handover() -> void:
	await idle()
	for i in 12:
		await process_frame
		if game.hot_pending and game.options_host and game.options_host.duel_ui.message_open(): break
	want("hot seat",game._hot_seat())
	want("hand hidden while passing",game.hot_pending and not game._human_turn())
	if not game.options_host: return
	await snap("handover")
	want("accept handover",game.options_host.duel_ui.message_key(KEY_ENTER))
	await idle()
	want("new hand",game.hot_side==game.duel.active_side() and not game.hot_pending)

func tap(key: String, rune:="") -> void:
	var h: Dictionary=d.heroes[d.active_side()]
	while not h.hand.is_empty(): d._take_card(h.id,0)
	d._give_card(h.id,rune if not rune.is_empty() else key)
	game._refresh()
	await idle()
	want(key+" human turn",game._human_turn())
	want(key+" playable",d.can_cast_from_hand(0))
	var fired:=false
	for b in game.hand.get_children():
		if b is TextureButton and b.get_meta("hand_index",-1)==0 and b.get_meta("card","")==key:
			want(key+" clickable",not b.disabled)
			if not b.disabled:
				b.pressed.emit()
				fired=true
			break
	want(key+" on hand rail",fired)
	await idle()

func pick(code: String, target: int=-99) -> void:
	want(code+" tray",tray.visible)
	if not tray.visible: return
	for i in tray.actions.size():
		var line: Dictionary=tray.actions[i]
		if line.code!=code or (target!=-99 and line.move.target!=target): continue
		while tray.offset+tray.PAGE<=i: tray._turn(tray.PAGE)
		var button:=tray.sheet.find_child("Choice"+str(i-tray.offset),true,false) as Button
		want(code+" offered",button!=null)
		if button: button.pressed.emit()
		await idle()
		want(code+" resolves",not tray.visible)
		return
	want("Missing option "+code,false)

func spawn(side: int, code: String) -> int:
	var id:=d.next_id
	d._summon(side,code)
	d.creatures[id].sick=false
	await idle()
	return id

func check_book_file() -> void:
	var trial:="user://allods-editor-"+str(OS.get_process_id())+"-"+str(Time.get_ticks_usec())
	if DirAccess.make_dir_absolute(trial)!=OK:
		want("temporary editor directory",false)
		return
	var old_study:=screen.study
	var old_drafts:=screen.drafts
	screen.study=ELAllodsResearch.new()
	want("temporary study",screen.study.open(screen.book,trial))
	screen.drafts={}
	screen.edit()
	screen._select_slot(0)
	screen._add("IC23")
	screen.focus="IS01"
	screen.recipes=[]
	for rune in ["IRTG","IREF","IREF"]: screen._rune(rune)
	screen._save_book()
	want("saved collection",screen._title("D01"),"Custom book")
	screen.drafts=screen.study.load_books(screen.book)
	want("persistent custom card",screen._player(0).cards[0],"IC23")
	want("persistent runes",screen._player(0).formulas.has("IS01+EF+EF+TG"))
	screen._seat(1)
	want("rival uses original title",screen._title("D01"),screen.book.books.D01.title)
	want("rival plays original",screen._slots("D01",false),screen.book.deck_slots("D01"))
	screen._seat(0)
	screen.edit()
	screen._reset()
	screen._save_book()
	want("reset removes custom",screen.study.load_books(screen.book).is_empty())
	want("remove own test book",DirAccess.remove_absolute(screen.study.books_path),OK)
	want("remove own directory",DirAccess.remove_absolute(trial),OK)
	screen.study=old_study
	screen.drafts=old_drafts
	screen.home()

## The button stands at the top left and covers nothing, in any window shape.
func check_menu_button() -> void:
	var menu: ELFrontMenu=game.front_menu
	var button:=menu._allods_button
	want("menu button",button!=null and button.is_visible_in_tree())
	if DisplayServer.get_name()=="headless": return
	var before:=root.size
	for size: Vector2i in [Vector2i(640,480),Vector2i(1024,768),Vector2i(1280,720),Vector2i(1920,1200),Vector2i(2560,1080)]:
		root.size=size
		menu.size=Vector2(size)
		menu._layout()
		var area:=button.get_global_rect()
		want("button at the top left "+str(size),area.end.x<size.x*0.5 and area.end.y<size.y*0.3 and Rect2(Vector2.ZERO,Vector2(size)).encloses(area))
		# The first game's title scroll starts at 207 of the 1024 of its 4:3 picture.
		if size.x*3==size.y*4: want("button clear of the title "+str(size),area.end.x<=size.x*207.0/1024.0)
		for other in menu.find_children("*","BaseButton",true,false):
			if other!=button and other.is_visible_in_tree(): want("button covers nothing "+str(size)+" "+str(other.name),not area.intersects(other.get_global_rect()))
	root.size=before
	menu.size=Vector2(before)
	menu._layout()

## On and off, a wrong folder, and what the game offers after each. The
## player's own choices are put back.
func settings_page() -> void:
	var host: ELProfile=game.profiles[edition]
	var file:=ELAllodsProfile.PATHS
	var kept:=FileAccess.get_file_as_string(file) if FileAccess.file_exists(file) else ""
	want("settings open",screen.visible and screen.page=="files" and not screen.busy)
	want("nothing is prepared for the settings",not screen.prepared)
	check_backdrop("settings")
	await snap("settings")
	want("both switches are there",screen.sheet.find_child("Active",true,false)!=null and screen.sheet.find_child("UseLiA",true,false)!=null)
	ELAllodsProfile.remember({"active":null})
	want("found files are on",ELAllodsProfile.active(host))
	want("campaign offered",ELAllodsCampaignProfile.installed(host),edition=="el2")
	screen.files()
	screen.sheet.find_child("Active",true,false).pressed.emit()
	want("switched off",ELAllodsProfile.active(host),false)
	want("no campaign when off",ELAllodsCampaignProfile.installed(host),false)
	want("add-on waits for the game",screen.sheet.find_child("UseLiA",true,false).disabled)
	want("remembered as off",ELAllodsProfile.settings().get("active"),false)
	await snap("settings-off")
	screen.sheet.find_child("Active",true,false).pressed.emit()
	want("switched on again",ELAllodsProfile.active(host))
	var used: bool=screen.use_lia
	var adding:=screen.sheet.find_child("UseLiA",true,false)
	if not adding.disabled:
		adding.pressed.emit()
		want("add-on switch",ELAllodsProfile.settings().get("enabled"),not used)
		want("the game itself stays on",ELAllodsProfile.active(host))
		screen.sheet.find_child("UseLiA",true,false).pressed.emit()
	var folder: String=screen.locations.EI
	screen._choose("EI",ProjectSettings.globalize_path("res://scenes"))
	want("a wrong folder is refused",not screen.problem.is_empty())
	want("and changes nothing",screen.locations.EI==folder and ELAllodsProfile.active(host))
	screen._page("unpack")
	check_backdrop("unpack")
	screen._page("loading")
	check_backdrop("loading")
	screen.files()
	var key:=InputEventKey.new()
	key.keycode=KEY_ESCAPE
	key.physical_keycode=KEY_ESCAPE
	key.pressed=true
	root.push_input(key)
	await process_frame
	want("Esc goes back to the menu",not screen.visible and game.front_menu.is_visible_in_tree())
	if kept.is_empty(): DirAccess.remove_absolute(file)
	else: ELSafeFile.write_text(file,kept)
	ELAllodsProfile._looked.clear()

## Only the menu's picture may stand behind a settings or progress panel.
func check_backdrop(which: String) -> void:
	want("menu picture behind "+which,is_instance_valid(screen._artwork) and screen._artwork.visible)
	for picture: TextureRect in screen.sheet.find_children("*","TextureRect",true,false):
		want("no duel frame behind "+which,picture.texture==null or picture.texture!=screen._plate.get("texture"))

## Leaders keep the shape of the original portraits wherever they are shown.
func check_portraits() -> void:
	var faces:=[]
	for i in screen.book.leaders.size():
		var small:=screen.book.portrait(ELAllodsProfile.FACE_BASE+i)
		want("portrait counts as an original one",small is AtlasTexture and small.get_size()==Vector2(100,70))
		var full:=screen.book.face(screen.book.leaders[i])
		want("portrait shot in shape",is_equal_approx(full.get_width()*70.0,full.get_height()*100.0))
		faces.append(full)
	for picture: TextureRect in screen.sheet.find_children("*","TextureRect",true,false):
		if picture.texture not in faces or picture.stretch_mode!=TextureRect.STRETCH_SCALE: continue
		want("portrait not stretched",absf(picture.size.aspect()-picture.texture.get_size().aspect())<0.03)

func launch() -> void:
	game=load("res://scenes/duel.tscn").instantiate()
	game.demo=true
	root.add_child(game)
	await process_frame
	game._choose_game(edition)
	game.demo=false
	game._show_front_menu()
	await snap("menu")
	check_menu_button()
	game.front_menu._allods_button.pressed.emit()
	screen=game.allods.table
	tray=game.allods.tray
	await settings_page()
	# The former duel screen, which only --allods and this check still open.
	game._open_allods(true)
	while screen.busy: await process_frame
	var extra:="--with-lia" in args
	if screen.book and screen.book.lia!=extra:
		screen.use_lia=extra
		screen.mount()
		while screen.busy: await process_frame
	if not screen.prepared or screen.book.lia!=extra:
		printerr("Cannot open requested pack ",screen.problem)
		quit(2)
		return
	pair_size()
	want("book count",screen.book.books.size(),15 if extra else 12)
	for arg in args:
		if arg.begins_with("--positions="):
			await saved_turns(arg.trim_prefix("--positions="))
			return
	await snap("books")
	for hero: String in screen.book.books:
		var at:=screen.sheet.find_child(hero,true,false) as Button
		want("visible hero "+hero,at!=null and at.is_visible_in_tree())
	check_faces()
	check_portraits()
	var start:=screen._scene_index
	screen.sheet.find_child("DuArenaDec",true,false).pressed.emit()
	want("previous arena wraps",screen._scene_index,posmod(start-1,1+screen.FAMILIES.size()+ELAllodsArenas.offered(screen.book).size()))
	screen.sheet.find_child("DuArenaInc",true,false).pressed.emit()
	want("next arena wraps",screen._scene_index,start)
	screen.files()
	want("the duel frame is known by now",screen._plate.has("texture"))
	check_backdrop("the settings after the duel screen")
	await snap("files")
	screen.back()
	screen._seat(1)
	if not screen._originals: screen.originals()
	screen._scroll(10)
	await snap("natives")
	want("last preset",screen._list_top,10)
	screen.originals()
	screen._seat(0)
	if "--crowd" in args or "--mixed" in args:
		await crowd("--mixed" in args)
		return
	if "--roster" in args:
		await roster()
		return
	if "--formation" in args:
		await formation()
		return
	if "--battle" in args:
		await auto_game()
		return
	for key: String in screen.book.books:
		for code: String in screen.EXAMPLES[key]:
			want(key+" plan "+code,screen.book.deck_slots(key).has(code))
	for key: String in screen.book.books:
		if key=="D00": continue
		screen._pick(key)
		want(key+" previews key card",screen.focus,screen.EXAMPLES[key][0])
		if key=="D02": await snap("rival")
		want(key+" shows mirrored opening", screen.message.text.contains("+1"))
		want(key+" has available rival",screen.picks[1]!=key and screen.book.books.has(screen.picks[1]))
		want(key+" preselects rival",screen.picks[1],ELAllodsData.RIVALS[key])
	screen._pick("D00")
	want("starter keeps host opening", not screen.message.text.contains("+1"))
	want("new player opponent",screen.picks[1],"PNameUSD" if edition=="el1" else "PNameGSD")
	screen._seat(1)
	screen._pick("PNameRSD")
	screen._seat(0)
	screen._pick("D01")
	want("explicit opponent stays selected",screen.picks[1],"PNameRSD")
	await snap("plan")
	screen._seat(1)
	screen._pick("D04")
	screen._seat(0)
	screen.versus_ai=false
	screen.home()
	screen.tree()
	await snap("tree")
	var banners:=screen._chart as ELAllodsTable.Banners
	var names:=banners._cells.keys()
	want("all research nodes visible",names.size(),screen.book.definitions.size()-ELAllodsData.START.size())
	for code: String in names:
		var square:=banners._picture(banners._cells[code])
		want("research select "+code,banners._at(square.get_center()),code)
		var clear_space:=true
		for other: String in names:
			if other!=code and square.intersects(banners._picture(banners._cells[other])): clear_space=false
		want("distinct node "+code,clear_space)
	var before:=banners.selected
	var arrow:=InputEventKey.new()
	arrow.pressed=true
	arrow.keycode=KEY_RIGHT if banners._adjacent(Vector2.RIGHT)!=before else KEY_LEFT
	banners._pick(arrow)
	want("keyboard research selection",banners.selected!=before and screen.focus=="I"+banners.selected)
	screen.home()
	screen.edit()
	await snap("editor")
	screen._add("IC23")
	screen._select_slot(0)
	want("select new then old",screen.selection[0],"IC23")
	screen._select_slot(1)
	screen._add("IC19")
	want("select old then new",screen.selection[1],"IC19")
	screen._filter(2)
	screen._add("IS01")
	screen._inspect_card("IC12")
	want("rune choices stay in place",screen.focus,"IS01")
	screen.recipes=[]
	screen._rune("IREF")
	want("add a rune",screen.recipes,["IS01+EF"])
	screen._rune("IREF")
	screen._rune("IRTG")
	want("several on one card",screen.recipes,["IS01+EF+EF+TG"])
	screen._rune("IREF",false)
	want("take one off again",screen.recipes,["IS01+EF+TG"])
	for i in 9: screen._rune("IREF")
	want("eight at most",ELAllodsRunes.kinds(screen.recipes[0]).size(),ELAllodsRunes.MOST)
	for i in 6: screen._rune("IREF",false)
	screen._rune("IREF")
	want("as many cards as its spell has",screen.recipes.filter(func(code: String):return ELAllodsRunes.base(code)=="IS01").size()<=screen.selection.count("IS01"))
	await snap("edit-rune")
	screen._mode(true)
	want("researched starter",screen.selection,screen.book.deck_slots("D00"))
	screen._mode(false)
	want("keep changes across collections",screen.selection.slice(0,2),["IC23","IC19"])
	screen._editor_tree()
	screen.back()
	want("keep changes after research",screen.filter==2 and screen.selection[0]=="IC23" and screen.recipes.has("IS01+EF+EF+TG"))
	screen._mode(true)
	screen.back()
	want("cancel restores original collection",not screen.journal)
	want("cancel leaves saved book intact",not screen.selection.has("IC23"))
	check_book_file()
	screen.begin_match()
	if not game.duel is ELAllodsDuel:
		printerr("No Allods duel ",screen.problem)
		quit(2)
		return
	game.settings.values.auto_camera=false
	game.settings.values.hide_cast="--animate" not in args
	game.settings.values.hide_motion="--animate" not in args
	d=game.duel
	await handover()
	if d.active_side()!=0:
		game.allods.retry(35453,0)
		d=game.duel
		await handover()
	await idle()
	want("local battle",game.mode_select.selected,1)
	want("selected books",d.setup.allods_picks,["D01","D04"])
	var title: String=d.heroes[1].title
	d.heroes[1].title=d.heroes[0].title
	want("matching heroes still identify each player",game._handover_text(0)!=game._handover_text(1))
	d.heroes[1].title=title
	await snap("battle")
	await choices()
	await finish()

var visuals: Dictionary={}
func watch_effects() -> void:
	visuals.clear()
	if not game.effects.effect_requested.is_connected(effect_started):
		game.effects.effect_requested.connect(effect_started)

func effect_started(cue: String, bindings: Dictionary) -> void:
	var points: Array=bindings.get("Finish",bindings.get("Target",[]))
	visuals[cue]=visuals.get(cue,0)+points.size()

func warned(card: TextureButton) -> bool:
	return card.tooltip_text.contains(ELAllodsText.say("Outside the five spells you keep after combat. Play a spell to make room.",d.catalogue().russian))

## The choice between a plain card and its runes is small in a large window, and
## grows where its letters would get too small or a finger has to find it.
func pair_size() -> void:
	for row: Array in [[3840,2160,1.0,1.5],[2560,1440,1.0,1.5],[1920,1080,1.0,1.5],[1280,720,1.3,1.5],[640,480,2.0,2.0]]:
		var bounds:=ELAllodsPanel.SIZE+Vector2(-30,-44)
		var real:=minf(row[0]/bounds.x,row[1]/bounds.y)
		want("choice of versions at %dx%d"%[row[0],row[1]],[snappedf(ELAllodsChoices.pair_scale(real,false),0.1),snappedf(ELAllodsChoices.pair_scale(real,true),0.1)],[snappedf(row[2],0.1),snappedf(row[3],0.1)])

## Every text of a card with many runes is whole on the small cards.
func versions_fit(tag: String) -> void:
	for tile: Button in tray._tiles:
		var rules:=tile.find_child("Rules",true,false) as Label
		want(tag+" text is whole",[rules.get_theme_font_size("font_size"),tray._text_height(tray.body,rules.text,rules.size.x,ELAllodsChoices.VERSION_INK)<=rules.size.y],[ELAllodsChoices.VERSION_INK,true])
	var whole:=Rect2(Vector2.ZERO,ELAllodsPanel.SIZE)
	for tile: Button in tray._tiles:
		var corner: Vector2=tray.sheet.get_global_transform().affine_inverse()*tile.get_global_rect().position
		want(tag+" stays in the window",whole.has_point(corner))

func check_overflow() -> void:
	var h: Dictionary=d.heroes[0]
	while not h.hand.is_empty(): d._take_card(0,0)
	for code: String in ["IC11","IC09","IC26","IS05","IC12","IC07","IC04"]:
		d._give_card(0,code,-1,code!="IC26")
	game._refresh()
	await idle()
	for i in 12: await process_frame
	var flagged:=[]
	for b in game.hand.get_children():
		if b is TextureButton:
			want("no frame around a card of the hand",not b.has_meta("rim"))
			if warned(b): flagged.append(b.get_meta("card"))
	want("only excess cards warn, in display order",flagged,["IC11","IC26"])
	await snap("overflow")
	# Keep both buttons and slide them left, out of the discard zone.
	d._take_card(0,h.hand.find("IC04"))
	d._take_card(0,h.hand.find("IC09"))
	game._refresh()
	await idle()
	for b in game.hand.get_children():
		if b is TextureButton:
			want("warning removed from retained spell",not warned(b))

## A card with several runes: always two choices, all runes at once or none.
func rune_sets() -> void:
	var hero: Dictionary=d.heroes[0]
	var victim:=await spawn(1,"IC16")
	var neighbour:=await spawn(1,"IC16")
	for code: String in ["IS01+EF","IS01+EF+TG","IS01+EF+EF+TG","IS01+EF+EF+EF+EF+TG+TG+TG+EN"]:
		var runes:=ELAllodsRunes.kinds(code)
		hero.mana=60
		await tap("IS01",code)
		if not tray.visible:
			want(code+" offers a choice",false)
			continue
		want(code+" two choices",tray.actions.map(func(line: Dictionary):return line.code),["IS01",code])
		want(code+" full cost",tray.actions[1].price,d.cost(code))
		want(code+" names its runes",[tray.actions[0].tag,tray.actions[1].tag],[tray._t("Without runes"),screen.book.rune_caption(code)])
		want(code+" lit",tray._tiles.all(func(tile: Button) -> bool:return not tile.disabled))
		versions_fit(code)
		await snap("runes-%d"%runes.size())
		tray.cancel()
		await idle()
	var code:="IS01+EF+EF+TG"
	await tap("IS01",code)
	hero.mana=d.cost("IS01")
	tray.cancel()
	game._refresh()
	game._cast_card(0)
	await idle()
	want("too dear is dark",[tray._tiles[0].disabled,tray._tiles[1].disabled],[false,true])
	want("and says why",tray.actions[1].hint,tray._t("Needs %d ether, you have %d")%[d.cost(code),hero.mana])
	await snap("runes-dark")
	tray.cancel()
	hero.mana=60
	game._refresh()
	game._cast_card(0)
	await idle()
	await pick(code)
	want("all runes are cast",game.selection_power,ELAllodsDuel.RUNE_STEP*ELAllodsRunes.number(ELAllodsRunes.set_of(code)))
	game.logs.clear()
	game._target(victim)
	await idle()
	want("full price",hero.mana,60-d.printed(code))
	want("stronger by both",not d.creatures.has(victim) and not d.creatures.has(neighbour))
	want("the log names the runes",game.logs.any(func(line: String) -> bool:return line.contains(screen.book.rune_caption(code))))
	want("and the history",game.battle_history.entries.any(func(entry: Dictionary) -> bool:return str(entry).contains(screen.book.rune_caption(code))))
	# A creature on the table tells what its runes made of it.
	hero.mana=60
	var beast: int=d.next_id
	await tap("IC07","IC07+EF+EF+RA")
	await pick("IC07+EF+EF+RA")
	want("a creature comes with its runes",d.creatures.has(beast))
	if not d.creatures.has(beast): return
	var tip: String=game._creature_tip_text(beast)
	want("its page names them",[tip.contains(screen.book.rune_caption("IC07+EF+EF+RA")),tip.contains(screen.book.card_description("IC07+EF+EF+RA"))],[true,true])
	d._kill(beast)
	hero.grave.clear()
	await idle()

func choices() -> void:
	await check_overflow()
	d.heroes[0].mana=60
	d.heroes[1].mana=60
	watch_effects()
	await tap("IC11")
	var first: int=d.next_id-1
	want("auto strengthen",not tray.visible and d.creatures.has(first) and d.creatures[first].power==4)
	want("strengthen cue",visuals.get("ei:strength",0),1)
	if not d.creatures.has(first): return
	await tap("IC11")
	want("self and one ally",tray.actions.size(),2)
	want("fresh ally has a status",tray.actions[0].tag,tray._t("Just summoned")+"   ·   #1")
	want("ally costs are not charged",not tray.actions[0].has("price") and not tray.actions[1].has("price"))
	await snap("strengthen")
	var other_tile:=tray._tiles[1]
	other_tile.mouse_entered.emit()
	other_tile.mouse_exited.emit()
	want("pointer syncs with keyboard",other_tile.has_focus() and tray._active==other_tile)
	want("Shaman labels distinguish targets",tray._tiles[0].accessibility_name!=other_tile.accessibility_name)
	var cancel:=InputEventAction.new()
	cancel.action="ui_cancel"
	cancel.pressed=true
	tray._input(cancel)
	want("cancel keeps Shaman",not tray.visible and d.heroes[0].hand.has("IC11"))
	game._cast_card(0)
	await pick("IC11",first)
	want("strengthen only the chosen ally",d.creatures[first].power,6)
	await tap("IS11")
	var amount: int=d.heroes[0].mana
	want("three draws",tray.actions.size(),3)
	await snap("draw")
	if tray.actions.is_empty(): return
	var taken: String=tray.actions.back().code
	await pick(taken)
	want("Clairvoyance takes chosen draw",d.heroes[0].hand.has(taken))
	want("Clairvoyance costs one",d.heroes[0].mana,amount-1)
	await rune_sets()
	var victim:=await spawn(1,"IC16")
	var other:=await spawn(1,"IC21")
	await tap("IS01","IS01+TG")
	amount=d.heroes[0].mana
	await snap("formula")
	await pick("IS01+TG")
	want("choose one figure",[game.selection,game.selection_power],[0,ELAllodsDuel.RUNE_STEP*2])
	watch_effects()
	game._target(victim)
	await idle()
	want("two missiles",visuals.get("ei:arrow",0),2)
	want("extra target",d.creatures[other].damage,1)
	want("main target",d.creatures[victim].damage,1)
	want("alternate price",d.heroes[0].mana,amount-d.printed("IS01+TG"))
	await tap("IS09")
	want("single arena target",not tray.visible and game.selection==0)
	game._target(first)
	await idle()
	want("portal",d._enchantment_count(first,"IS09"),1)
	await tap("IC11")
	want("two Shamans plus new one",tray.actions.size(),3)
	want("portal on the first",tray.actions[0].get("badges"),["IS09"])
	want("unequipped second",tray.actions[1].get("badges"),[])
	want("portal accessible",tray._tiles[0].accessibility_name.contains(d.card_name("IS09")))
	want("portal tooltip",tray._tiles[0].tooltip_text,d.card_name("IS09"))
	await snap("twins")
	tray.cancel()
	await idle()
	await tap("IS19")
	want("Acid Blast shows wearer",tray.actions[0].get("badges"),["IC11"])
	want("Acid Blast shows current health",tray.actions[0].tag.ends_with("6/7"))
	want("Acid Blast warns before hitting an ally",tray.actions[0].hint.ends_with(tray._t("%d damage")%1))
	await snap("acid")
	await pick("IS09",first)
	want("Acid Blast removes one attachment",d._enchantment_count(first,"IS09"),0)
	want("Acid Blast wounds",d.creatures[first].damage,1)
	d.heroes[0].grave=["IC02","IC02"]
	await tap("IS14")
	want("one distinct grave choice resolves immediately",not tray.visible and d.heroes[0].grave==["IC02"] and d.heroes[0].hand.size()==2)
	d.heroes[0].grave=["IC09","IC21","IC02"]
	await tap("IS14")
	want("spend the oldest interchangeable body",not tray.visible and d.heroes[0].grave==["IC21","IC02"] and d.heroes[0].hand.size()==2)
	var faction: String=d.heroes[1].faction
	d.heroes[1].faction="Blue"
	want("preserve a choice against native spells",not ELAllodsChoices._spend_oldest(d,0))
	var original_slot: String=d.heroes[0].deck[0]
	if screen.book.lia:
		d.heroes[1].faction=faction
		for revival in ["IL05","IL08","IL09"]:
			d.heroes[0].deck[0]=revival
			want("preserve "+revival+" targets",not ELAllodsChoices._spend_oldest(d,0))
	d.heroes[0].grave=["IC02","IC02","IC09","IC11","IC21","IC12","IC16","IC07","IC08","IC14"]
	await tap("IS14")
	d.heroes[1].faction=faction
	d.heroes[0].deck[0]=original_slot
	want("one option per creature in the same graveyard",tray.actions.size(),9)
	await snap("graves")
	await pick("IC14")
	want("Question the Dead",not d.heroes[0].grave.has("IC14") and d.heroes[0].hand.size()==2)
	await tap("IE17")
	want("vision",tray.visible and tray.vision)
	want("enemy hand",tray.actions.size(),d.heroes[1].hand.size())
	tray.cancel()
	await idle()
	var banshee:=await spawn(0,"IC20")
	game._target(banshee)
	var abilities:=d.abilities(banshee)
	want("Banshee action",abilities.size(),1)
	if not abilities.is_empty():
		game._strip_pressed(0)
		want("select Banshee via strip",game.ability_selection.get("key"),"island_bolt")
		watch_effects()
		game._target(other)
		await idle()
		want("banshee shot",visuals.get("ei:bolt",0),1)
		want("ranged hit",d.creatures[other].damage,3)
		want("rest after hit",d.creatures[banshee].resting)
		await tap("IS06")
		game._target(banshee)
		await idle()
		want("ready for another shot",d.can_use_ability(banshee,"island_bolt"))
	# Compare rendered heights. A borrowed monster scale used to double
	# the leaders' height relative to the same-sized people in their army.
	for id: int in [0,1,first,other,banshee]:
		var figure: ELModel=game.models[id]
		want("field scale "+str(id),is_equal_approx(figure.scale.x,1.25 if edition=="el2" else 1.0))
		var anchor: Node3D=figure.parts.get("numbers")
		want("stat anchor "+str(id),anchor!=null and anchor.position.y>1.0)
	# A Shaman who rests sits down: compare them both standing.
	for figure: ELModel in [game.models[0],game.models[first]]:
		figure.blend_seconds=0.0
		figure.play("cidle")
	var human: float=game._figure_height(game.models[0])
	var orc: float=game._figure_height(game.models[first])
	want("comparable human and orc",orc>human*0.77 and orc<human*1.10)
	await snap("field")
	if "--with-saves" in args:
		var old:=d
		game._save_duel()
		game._load_duel()
		d=game.duel
		await handover()
		want("loaded new duel",d!=old)
		want("saved activation",d.can_use_ability(banshee,"island_bolt"))
		want("saved wounds",d.creatures[other].damage,4)
		want("saved buff",d.creatures[first].power,6)
	var bow:=await spawn(1,"IC07")
	var flyer:=await spawn(0,"IC13")
	var tiger:=await spawn(0,"IC14")
	var mother:=await spawn(0,"IC16")
	want("attack 1",d.toggle_attack(tiger))
	want("attack 2",d.toggle_attack(mother))
	want("add flyer",d.toggle_attack(flyer))
	await tap("IC11")
	want("Shaman sees attackers",tray._status(tiger),tray._t("Attacking"))
	want("Shaman sees available ally",tray._status(banshee),tray._t("Ready"))
	await snap("rally")
	tray.cancel()
	await idle()
	want("pass to defender",d.end_phase())
	await handover()
	await tap("IE08")
	game._target(bow)
	await idle()
	want("crossbow equipped on defence",d._enchantment_count(bow,"IE08"),1)
	game._target(bow)
	want("one crossbow icon",game._strip_abilities().is_empty())
	game._strip_pressed(0)
	want("crossbow on attachment",game.ability_selection.get("key"),"island_bow")
	watch_effects()
	game._target(flyer)
	await idle()
	want("visible bolt",visuals.get("ei:quarrel",0),1)
	want("crossbow killed flyer",not d.creatures.has(flyer))
	await tap("IS05")
	want("two lightning strikes",visuals.get("ei:bolt",0),2)
	want("Lightning hits every attacker",not d.creatures.has(tiger) and d.creatures[mother].damage==2)
	want("Lightning spares reserves",d.creatures[banshee].damage,0)
	want("no extra click",not tray.visible and game.selection<0)
	await idle()

func finish() -> void:
	game._retry_battle()
	await handover()
	want("retry",game.duel!=d and game.duel is ELAllodsDuel)
	# A battle that begins before its pictures are taken gets them while it runs.
	if DisplayServer.get_name()!="headless":
		var books: ELAllodsProfile=game.duel.profile
		books._portraits.clear()
		books._small_faces.clear()
		game._start(edition,{},game.duel)
		for i in 300:
			if game.portraits[0].texture and game.portraits[1].texture: break
			await process_frame
		want("portraits arrive in the battle",game.portraits[0].texture!=null and game.portraits[1].texture!=null)
		for i in 300:
			if books.photographed(): break
			await process_frame
	game._esc_exit_to_menu()
	await process_frame
	want("back to host",game.front_menu.visible and not game.profile is ELAllodsProfile)
	game._hide_front_menu()
	game._start(edition)
	await idle()
	want("ordinary practice isolated",not game.duel is ELAllodsDuel and not game.profile.table("CombatSpells").has("IC01"))
	await release()

func release() -> void:
	game._drop_battle()
	game.queue_free()
	for i in 12: await process_frame
	print(edition," · ",checks," UI checks, ",failures," failures")
	quit(1 if failures>0 else 0)

## Drive both sides through the live controller and presentation. No hand or
## board injection. A unique temporary study keeps the player's progress intact.
func auto_game() -> void:
	var trial:="user://allods-live-"+str(OS.get_process_id())+"-"+str(Time.get_ticks_usec())
	if DirAccess.make_dir_absolute(trial)!=OK:
		want("temporary study folder",false)
		return
	screen.study=ELAllodsResearch.new()
	want("live research",screen.study.open(screen.book,trial))
	screen.versus_ai=true
	screen.journal=false
	screen.drafts.clear()
	screen.seat=0
	screen.picks=["D14","D13"] if screen.book.lia else ["D00","PNameGSD"]
	if "--ranged" in args: screen.picks=["D10","D07"]
	screen.home()
	game.settings.values.use_spells=true
	game.settings.values.duel_ai=2 if "--smart" in args else 1
	game.settings.values.hide_cast="--animate" not in args
	game.settings.values.hide_motion="--animate" not in args
	game.settings.values.auto_camera=false
	screen.begin_match()
	if not game.duel is ELAllodsDuel:
		want("battle launched",false)
		return
	game.allods.retry(1653 if screen.book.lia else 58289,0 if screen.book.lia else 1)
	d=game.duel
	want("one player",not game._hot_seat() and game.mode_select.selected==0)
	game._set_auto(true)
	var last:=-1
	var started:=Time.get_ticks_msec()
	var tick:=started
	var pictures:=0
	var clock:=started
	var previous:=-1
	var waiting:=0
	var casting:=0
	var melee:=0
	var longest:=0
	while not game.allods.result_shown:
		await process_frame
		if "--timings" in args:
			var now:=Time.get_ticks_msec()
			var frame:=now-clock
			longest=maxi(frame,longest)
			if ELPracticeAI.thinking(d): waiting+=frame
			if game._cast_busy(): casting+=frame
			if game._melee_busy(): melee+=frame
			clock=now
			if previous!=d.accepted_serial:
				previous=d.accepted_serial
				print(now-started,"ms #",previous," wait ",waiting," cast ",casting," combat ",melee," max frame ",longest," ",d.accepted.back() if previous else "", " ",ELPracticeAI.last_decision.get("positions",-1))
				waiting=0
				casting=0
				melee=0
				longest=0
		if d.turn_serial!=last:
			last=d.turn_serial
			print("Turn ",last," · ",d.accepted_serial," orders · ",Time.get_ticks_msec()-started," ms")
			tick=Time.get_ticks_msec()
		if pictures<2 and d.creatures.size()>=2+pictures*2 and not game._cast_busy():
			await snap("round"+str(pictures))
			pictures+=1
		if Time.get_ticks_msec()-tick>65000 or d.turn_serial>90 or Time.get_ticks_msec()-started>360000:
			printerr("Stalled ",d.phase," ",d.error," ",d.accepted.slice(-5)," ",game._overlay_open()," ",game._melee_busy()," ",game._cast_busy()," ",game._ai_may_act())
			break
	await snap("result")
	want("played to result",d.phase==ELDuel.Phase.FINISHED and screen.page=="result" and screen.visible)
	want("normal AI spells",d.accepted.any(func(x: Dictionary):return x.kind=="cast" and d.island(x.card)))
	want("research for victory",screen.study.points(),210 if d.winner==0 else 90)
	want("no extra reward",screen.study.award(d),0)
	if d.winner==0: await spend_victory(trial)
	if FileAccess.file_exists(screen.study.path): want("remove own study",DirAccess.remove_absolute(screen.study.path),OK)
	want("clean temporary directory",DirAccess.remove_absolute(trial),OK)
	var opening:=d.first_side()
	var current: Dictionary=d.setup
	screen.sheet.find_child("Rematch",true,false).pressed.emit()
	await process_frame
	want("opposite starting seat",game.duel.first_side(),1-opening)
	want("rematch keeps actual books",game.duel.setup.players,current.players)
	want("rematch uses new id",game.duel.setup.allods_id!=current.allods_id)
	want("rematch hides result",not screen.visible)
	game._set_auto(false)
	game._esc_exit_to_menu()
	await process_frame
	want("result exits to original menu",game.front_menu.visible and not game.profile is ELAllodsProfile)
	await release()

## Check the player's route from a real battle reward to an edited starter.
## The temporary account and both of its files belong only to this test.
func spend_victory(trial: String) -> void:
	screen._seat(0)
	screen._pick("D00")
	screen.tree()
	screen._show("IS20")
	var learn:=screen.detail.find_child("Learn",true,false) as BaseButton
	want("Key needs a parent and tier II",learn!=null and learn.disabled)
	for code: String in ["IE17","IC04","IS20"]:
		screen._show(code)
		learn=screen.detail.find_child("Learn",true,false) as BaseButton
		want("can research "+code,learn!=null and not learn.disabled)
		if learn==null or learn.disabled: return
		learn.pressed.emit()
		await process_frame
		want("one copy "+code,screen.study.copies(code),1)
	want("free tier II find",screen.study.copies("IS14"),1)
	want("spend 30, 30 and 35",screen.study.points(),115)
	await snap("learned")
	screen._build_research()
	want("researched starter selected",screen.journal and screen.selection==screen.book.deck_slots("D00"))
	for i in 2:
		screen._select_slot(screen.selection.find("IS01"))
		screen._add("IS20")
	want("only one researched Key",screen.selection.count("IS20"),1)
	var expected:=screen.selection.duplicate()
	await snap("researched")
	screen._save_book()
	want("research book saved",screen.page,"home")
	want("research book equips the Key",screen._player(0).cards,expected)
	want("free starter unchanged",not screen.book.deck_slots("D00").has("IS20"))
	var reload_account:=ELAllodsResearch.new()
	want("open saved purchases",reload_account.open(screen.book,trial))
	want("reload purchases",reload_account.points(),115)
	want("reload research book",reload_account.load_books(screen.book).get("research-D00",{}).get("cards",[]),expected)
	want("reward stays spent",reload_account.award(d),0)
	if FileAccess.file_exists(screen.study.books_path):
		want("remove own starter",DirAccess.remove_absolute(screen.study.books_path),OK)
	screen.restore_choices(d)
	screen.results(d,0)

## Project each posed mesh separately. A fixed part of the window can be
## wider than the whole animal in E1, where the camera sits farther back.
func screen_span(model: ELModel) -> Vector2:
	var span:=Vector2(INF,-INF)
	for key: String in model.parts:
		var part: MeshInstance3D=model.parts[key]
		if part.mesh==null or not part.is_visible_in_tree(): continue
		var bounds:=model.posed_part_bounds(key)
		for corner in 8:
			var pixel: Vector2=game.camera.unproject_position(part.global_transform*bounds.get_endpoint(corner))
			span.x=minf(span.x,pixel.x)
			span.y=maxf(span.y,pixel.x)
	want("visible parts on "+model.template,span.is_finite())
	return span

## Measure the scene models after ELDuelView applies its hero and creature
## multipliers. Checking the decoded meshes alone cannot catch a second
## application of the host's default monster-as-hero multiplier.
func formation() -> void:
	screen.versus_ai=true
	screen.journal=false
	screen.drafts.clear()
	screen.seat=0
	screen.picks=["D02","D06"]
	screen.home()
	game.settings.values.hide_cast=true
	game.settings.values.hide_motion=true
	game.settings.values.auto_camera=false
	screen.begin_match()
	game.allods.retry(513039,0)
	d=game.duel
	await idle()
	var shaman:=await spawn(0,"IC11")
	var archer:=await spawn(0,"IC09")
	var animal:=await spawn(0,"IC30")
	var guard:=await spawn(1,"IC11")
	# In the early pack, both models face the enemy. Leave room for
	# the Hyena's head in the space beside the Shaman's shoulder.
	var flank: Vector3=game.homes[animal]-game.homes[shaman]
	want("room for the first pack",Vector2(flank.x,flank.z).length()>=3.0)
	for actor: int in [0,1,shaman,archer,animal,guard]:
		if not game.models.has(actor):
			want("formation model "+str(actor),false)
			await release()
			return
		var model: ELModel=game.models[actor]
		want("one edition multiplier "+str(actor),model.scale.is_equal_approx(Vector3.ONE*screen.book.field_scale))
	game.settings.values.hide_motion=false
	game._target(animal)
	await snap("size")
	var shaman_at: Vector2=game.camera.unproject_position(ELMeleePlayback.IslandFormation.torso(game.models[shaman]))
	var hyena_at: Vector2=game.camera.unproject_position(ELMeleePlayback.IslandFormation.torso(game.models[animal]))
	var separation:=hyena_at.distance_to(shaman_at)
	var clear:=screen_span(game.models[shaman]).x-screen_span(game.models[animal]).y
	print("Forest · Hyena and Shaman ",snappedf(separation,0.1)," pixels apart, gap ",snappedf(clear,0.1))
	want("distinct silhouettes at the opening camera",clear>=6.0)
	game._target(1)
	var hyena: ELModel=game.models[animal]
	var frames:=0
	var ring:=0.0
	var label:=0.0
	for i in 200:
		await process_frame
		if hyena.clip=="crun":
			frames+=1
			var chest: MeshInstance3D=hyena.parts.bd
			var body:=chest.global_transform*hyena.posed_part_bounds("bd")
			var gap:=body.get_center()-hyena.global_position
			var tag: Vector3=game._numbers_point(hyena)-hyena.position
			ring=maxf(ring,Vector2(gap.x,gap.z).length())
			label=maxf(label,Vector2(tag.x-gap.x,tag.z-gap.z).length())
			if frames==6: await snap("charge")
		elif frames: break
	print("Hyena · ",frames," frames, max ring distance ",ring,", label distance ",label)
	want("animated attack",frames>0)
	want("charge stays on ring",ring<=0.46*screen.book.field_scale)
	want("numbers stay above body",label<=0.22*screen.book.field_scale)
	await idle()

	# A Wisp has five small orbiting stones around the point a player
	# would aim at. Exercise the host picking ray across the entire orbit.
	game.settings.values.hide_motion=true
	var spirit:=await spawn(0,"IC02")
	var wisp: ELModel=game.models[spirit]
	var stars:=wisp.parts.soul.get_node_or_null("WispStars") as CPUParticles3D
	if screen.book.packs.EI.textures.has("stun.mmp"):
		want("ambient stars",stars!=null and stars.emitting)
	var hits:=0
	var samples:=120
	var point:=Vector2.ZERO
	for i in samples:
		await process_frame
		point=game.camera.unproject_position(wisp.parts.soul.global_position)
		if game._character_at(point)==spirit: hits+=1
	want("the middle of a Wisp is selectable",hits,samples)
	await click_point(point)
	want("click on Wisp",game.selected_creature,spirit)
	await snap("wisp")
	wisp.play("udeath")
	if stars: want("no new stars after death",not stars.emitting)
	await release()

## Project the whole roster into the combat camera and use the exact same
## picking ray as a hand drop or a click. Sample the body and four nearby
## points throughout the idle pose. Deliberately keep several actors visible.
func roster() -> void:
	var names: Array[String]=[]
	var heroes: Array[String]=[]
	for code: String in screen.book.definitions:
		if screen.book.definitions[code].has("model"): names.append(code)
	for book: String in screen.book.books:
		if book!="D00": heroes.append(book)
	want("roster size",names.size()+heroes.size(),49 if screen.book.lia else 41)
	screen.versus_ai=true
	screen.journal=false
	screen.drafts.clear()
	screen.seat=0
	game.settings.values.hide_cast=true
	game.settings.values.hide_motion=true
	game.settings.values.auto_camera=false
	var samples:=0
	var misses:={}
	var seen:={}
	for group in ceili(names.size()/5.0):
		screen._scene_index=group%4+1
		screen.picks=[heroes[group*2%heroes.size()],heroes[(group*2+1)%heroes.size()]]
		screen.home()
		screen.begin_match()
		game.allods.retry(513039,0)
		d=game.duel
		await idle()
		var ids:={0:screen.picks[0],1:screen.picks[1]}
		for i in mini(5,names.size()-group*5):
			var code:=names[group*5+i]
			ids[await spawn(i%2,code)]=code
		for tick in 32:
			await process_frame
			for id: int in ids:
				var model: ELModel=game.models[id]
				var centre: Vector2=game.camera.unproject_position(model.parts.soul.global_position)
				seen[ids[id]]=true
				for shift: Vector2 in [Vector2.ZERO,Vector2(7,0),Vector2(-7,0),Vector2(0,7),Vector2(0,-7)]:
					samples+=1
					if game._character_at(centre+shift)!=id:
						misses[ids[id]]=int(misses.get(ids[id],0))+1
		await snap("group"+str(group))
	print("Roster · ",seen.size()," actors · ",samples," pointer samples")
	want("whole roster checked",seen.size(),heroes.size()+names.size())
	want("centre and nearby hits",misses,{})
	await release()

## Fill all ten slots on both sides, then check the actual host camera,
## picking routine and readout bounds in four common formations. The army
## with dragons stresses the wing bounds. The rocks can hide short allies.
func crowd(mixed := false) -> void:
	var teams:=[
		["IC17 IC16 IC21 IC09 IC12 IC09 IC06 IC17 IC16 IC04", "IC26 IC23 IC12 IC06 IC12 IC04 IC06 IC02 IC23 IC26"],
		["IC15 IC13 IC22 IC27 IC04 IC13 IC22 IC15 IC02 IC27", "IC30 IC09 IC28 IC11 IC14 IC21 IC08 IC01 IC10 IC23"],
		["IC29 IC21 IC11 IC04 IC07 IC23 IC25 IC19 IC03 IC16", "IC03 IC04 IC14 IC18 IC20 IC17 IC15 IC27 IC26 IC24"],
		["IC01 IC28 IC14 IC24 IC05 IC11 IC10 IC08 IC04 IC02", "IC12 IC20 IC17 IC06 IC12 IC26 IC16 IC04 IC09 IC11"],
	]
	if mixed:
		# The Hermit facing the original Vital Mantis book on turn 53.
		# The leader's staff and the Mantis claws cross other bodies.
		var native:="OUE2 MTPT OUE2 MTPT MTPT MTPT MTSC MTSC"
		if edition=="el1": native=native.replace("OUE2","MNTS")
		teams=[["IC06 IC12 IC26 IC23 IC02 IC02 IC04 IC12 IC06 IC06",native]]
	var layouts:=[
		["0000000000","0000000000","home"],
		["1111111111","1111111111","front"],
		["0101010101","1010101010","wings"],
		["0011001100","0101001100","mixed"],
	]
	screen.versus_ai=true
	screen.journal=false
	screen.drafts.clear()
	screen.seat=0
	game.settings.values.hide_cast=true
	game.settings.values.hide_motion=true
	game.settings.values.auto_camera=false
	var samples:=0
	for group in teams.size():
		screen._scene_index=group+1
		screen.picks=["D07","PNameG3"] if mixed else ["D03","D07"]
		screen.home()
		screen.begin_match()
		game.allods.retry(513039,0)
		d=game.duel
		await idle()
		for side in 2:
			for code in teams[group][side].split(" "):
				await spawn(side,code)
		want("all figures present",game.models.size(),20 if mixed else 22)
		for lines: Array in layouts:
			for id: int in game.models:
				if id<2: continue
				var model: ELModel=game.models[id]
				var side:=int(model.get_meta("slot_side"))
				var slot:=int(model.get_meta("slot"))
				var front: bool=lines[side][slot]=="1"
				var line:=ELMeleePlayback.Line.FRONT if front else ELMeleePlayback.Line.HOME
				var p:=ELMeleePlayback.slot_position(side,slot,line,true)
				p.y=game.arena.ground_height(p.x,p.z)
				if not front: want("home "+str(id),p.is_equal_approx(game.homes[id]))
				model.position=p
				model.rotation.y=atan2(-p.x,-p.z)
			for angle in (4 if "--cameras" in args else 1):
				game.auto_camera.view_index=angle
				game._default_view()
				for i in 3: await process_frame
				var tag:="army"+str(group+1)+"-"+str(lines[2])+"-F"+str(angle+1)
				for sample in (16 if "--animate" in args else 1):
					if sample: await process_frame
					samples+=check_formation_frame(tag+"-"+str(sample),mixed)
				if group<2 and angle==0: await snap(tag)
	print("Full boards · ",samples," pointer samples")
	await release()

func check_formation_frame(tag: String, mixed := false) -> int:
	var centers:={}
	var drawn:={}
	var region:=root.get_visible_rect().grow_individual(-24,-30,-24,-105)
	var probes:=[Vector2.ZERO,Vector2(6,0),Vector2(-6,0),Vector2(0,6),Vector2(0,-6)] if mixed else [Vector2.ZERO]
	for id: int in game.models:
		var model: ELModel=game.models[id]
		var point: Vector2=game.camera.unproject_position(ELMeleePlayback.IslandFormation.torso(model))
		centers[id]=point
		want(tag+" in view "+str(id),region.has_point(point))
		for offset:Vector2 in probes:
			want(tag+" select "+str(id)+" "+str(offset),game._character_at(point+offset),id)
	for figure: Dictionary in game.symbols.figures:
		var box: Rect2=game.symbols.figure_rect(figure)
		for id: int in centers:
			want(tag+" clear "+str([figure.id,id]),not box.grow(6.0).has_point(centers[id]))
		for id: int in drawn:
			var overlap:=box.intersection(drawn[id])
			want(tag+" labels "+str([figure.id,id]),overlap.size.x<=4 or overlap.size.y<=3)
		drawn[figure.id]=box
	return centers.size()*probes.size()

## Check real mid-game formations without touching the player's quick save.
## Include the E2 pack approach, two large armies, and the Wisp on snow.
func saved_turns(folder: String) -> void:
	var turns: Dictionary={"stand":13,"orders":14,"cyclops":24,"hold":15,"harpy":16}
	if edition=="el2":
		turns={"pack":6,"shaman":12,"storm":13,"draw":15,"guard":16,"bow":7,"channel":1,"mantis":15,"flower":23,"siege":28,"bones":9}
		if screen.book.lia: turns.merge({"amulets":10,"rod":14})
	game.settings.values.auto_camera=false
	var inspected:=0
	for key: String in turns:
		var path:=folder.path_join(edition+"-"+key+".json")
		d=ELAllodsDuel.new()
		var doc: Variant=JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
		if doc is not Dictionary or not d.restore(screen.book,doc):
			want("load "+path,false)
			continue
		screen.restore_choices(d)
		game.allods.play(d)
		await idle()
		want(key+" turn",d.turn_serial,turns[key])
		want(key+" human at left",game._human_turn() and d.active_side()==0)
		want(key+" solo",not game.auto_combat and not game._hot_seat())
		for frame in 36: await process_frame
		await snap("turn-"+key)
		var actors: Dictionary={}
		for id: int in game.models:
			var model: ELModel=game.models[id]
			var point: Vector2=game.camera.unproject_position(ELMeleePlayback.IslandFormation.torso(model))
			actors[id]=point
			want(key+" select "+str(id),game._character_at(point),id)
			inspected+=1
		for figure: Dictionary in game.symbols.figures:
			var box: Rect2=game.symbols.figure_rect(figure)
			if not actors.has(figure.id): continue
			for id: int in actors:
				want(key+" label "+str(figure.id)+" clears "+str(id),not box.grow(6).has_point(actors[id]))
		if key in ["shaman","draw"]:
			var spell: String="IC11" if key=="shaman" else "IS11"
			for button in game.hand.get_children():
				if button is TextureButton and button.get_meta("card","")==spell:
					button.pressed.emit()
					break
			await idle()
			want(key+" selection",tray.visible)
			want(key+" choices",tray.actions.size(),6 if key=="shaman" else 3)
			await snap("turn-"+key+"-offer")
			tray.cancel()
			await idle()
		match key:
			"flower": await free_golem()
			"siege": await hold_line()
			"harpy": await remove_evileye()
			"bones": await equip_watchdog()
			_: await play_example(key)
	print("Saved turns · ",turns.size()," positions · ",inspected," models")
	await release()

## Follow the same orders used to reconstruct the examples, through the
## live hand, battlefield, creature ability strip and card picker.
func play_example(tag: String) -> void:
	var route: Array
	match tag:
		"stand","orders","cyclops": route=Examples.BABUR
		"hold": route=Examples.LAST_LINE
		"pack","shaman": route=Examples.EILA
		"storm","draw","guard": route=Examples.RINAS
		"bow": route=Examples.CROSSBOW
		"channel","mantis": route=Examples.MANTIS
		"amulets","rod": route=Examples.KIR
		_:
			want("no orders for "+tag,false)
			return
	var parts: PackedStringArray=route[d.turn_serial-1].split("/")
	var phase:=1 if d.phase==ELDuel.Phase.DEFENCE else 0
	var orders: String=parts[phase] if phase<parts.size() else ""
	if tag=="stand":
		game._end_phase()
		await idle()
		want("take the hit and keep both Golems",d.turn_serial==14 and d.heroes[0].health==15 and d.can_attack(7))
	else:
		for command in orders.split(" ",false):
			var fields:=command.split(".")
			var code:=fields[0]
			var source:=int(code.substr(1))
			var target:=int(fields[1]) if fields.size()>1 else -1
			match code[0]:
				"B","A":
					await click_figure(source)
					await click_figure(target if code[0]=="B" else 1)
					if code[0]=="A": want("attacker chosen "+command,d.attacks.has(source))
					else: want("blocker chosen "+command,d.blocks.get(source,-1),target)
				"S","X":
					await click_figure(source)
					game._strip_pressed(0)
					await process_frame
					want("shot ready",game.ability_selection.get("key"),"island_bow" if code[0]=="X" else "island_bolt")
					await click_figure(target)
					want("shot spent",d.creatures.has(source) and d.creatures[source].resting)
				_:
					await play_example_card(code,target)
			if tray.visible:
				tray.cancel()
				return
	await idle()
	for i in 360:
		await process_frame
		if i>=12 and not game.melee.has_moves(): break
	want(tag+" in position",not game.melee.has_moves())
	await snap("turn-"+tag+"-play")

func play_example_card(code: String, target: int) -> void:
	var stock: int=d.heroes[0].hand.count(code)
	await click_spell(code)
	if code=="CHNL":
		want("Channel opens",game.power_dialog.visible)
		if not game.power_dialog.visible: return
		game.power_amount.value=target
		game._confirm_power()
		await idle()
		want("Channel paid",d.heroes[0].health,34)
	elif tray.visible:
		var at:=tray.actions.find_custom(func(c: Dictionary):return (c.move.grave if code in ["IS11","IL09"] else c.move.target)==target)
		want("found choice for "+code,at>=0 and at<tray._tiles.size())
		if at<0 or at>=tray._tiles.size(): return
		await click_point(tray._tiles[at].get_global_rect().get_center())
		await idle()
	elif target>=2 and game.selection>=0:
		await click_figure(target)
	want("spent "+code,d.heroes[0].hand.count(code)<stock)

func click_point(point: Vector2) -> void:
	for pressed: bool in [true,false]:
		var event:=InputEventMouseButton.new()
		event.position=point
		event.global_position=point
		event.button_index=MOUSE_BUTTON_LEFT
		event.button_mask=MOUSE_BUTTON_MASK_LEFT if pressed else 0
		event.pressed=pressed
		root.push_input(event,true)
		await process_frame

func click_figure(id: int) -> void:
	if not game.models.has(id):
		want("missing click target "+str(id),false)
		return
	var model: ELModel=game.models[id]
	await click_point(game.camera.unproject_position(ELMeleePlayback.IslandFormation.torso(model)))
	await idle()

func click_spell(code: String) -> void:
	# Wait for the hand to slide back into place after the last cast.
	for i in 12: await process_frame
	for button in game.hand.get_children():
		if button is TextureButton and button.visible and not button.disabled and button.get_meta("card","")==code:
			await click_point(button.get_global_rect().get_center())
			await idle()
			return
	want("missing playable spell "+code,false)

func remove_evileye() -> void:
	await click_spell("IS01")
	want("Arrow offers a rune",tray.visible and tray._tiles.size()==2)
	if not tray.visible or tray._tiles.size()!=2: return
	await click_point(tray._tiles[1].get_global_rect().get_center())
	want("rune still needs one target",not tray.visible and game.selection>=0)
	await click_figure(5)
	want("the enhanced Arrow kills the Evileye",not d.creatures.has(5) and d.heroes[0].mana==6)
	await click_spell("IC13")
	await click_figure(16)
	want("Harpy kills the Toad",not d.creatures.has(16) and d.heroes[0].mana==2)
	await click_spell("IS09")
	await click_figure(15)
	want("Tka Rik carries the portal",d._enchantment_count(15,"IS09")==1 and d.heroes[0].mana==0)
	await snap("portal")

func equip_watchdog() -> void:
	want("three spells above the limit",d.heroes[0].hand.size(),8)
	await click_spell("IC06")
	want("Watchdog enters",d.creatures.has(8) and d.creatures[8].card=="IC06")
	if not d.creatures.has(8): return
	for gear: String in ["IE01","IE04"]:
		await click_spell(gear)
		await click_figure(8)
		want("Watchdog wears "+gear,d._enchantment_count(8,gear),1)
	want("guard at five health",d.creatures[8].toughness,5)
	want("Lightning stays in hand",d.heroes[0].hand.size()==5 and d.heroes[0].hand.has("IS05"))
	await snap("watchdog")

## Play the crowded decisions by clicking the real models. The numbers here
## are creature IDs in the two saved positions, not slots or screen points.
func free_golem() -> void:
	var bag: Array=d.heroes[0].hand
	want("two allies carry Big Shell",not d.can_attack(7) and not d.can_attack(11))
	await click_spell("IS18")
	want("one Flower target",not tray.visible and game.selection==bag.find("IS18") and game.selection!=-1)
	await click_figure(7)
	want("Flower paid and healed",[d.heroes[0].mana,d.heroes[0].health],[10,6])
	want("one shell dispelled",d.can_attack(7) and not d.can_attack(11))
	want("both friendly enchantments remain",d._enchantment_count(7,"IE02")==1 and d._enchantment_count(7,"IE03")==1)
	await click_figure(7)
	await click_figure(1)
	want("freed Golem attacks",d.attacks.has(7))
	await snap("freed")

func hold_line() -> void:
	for pair: Array in [[13,8],[11,21],[25,24]]:
		await click_figure(pair[0])
		await click_figure(pair[1])
		want("block "+str(pair),d.blocks.get(pair[0],-1),pair[1])
	await snap("defence")
	if d.blocks.size()!=3: return
	game._end_phase()
	await idle()
	want("survived at one health",[d.turn_serial,d.heroes[0].health,d.heroes[1].health],[29,1,4])
	want("Troll regenerated and can finish",d.creatures.has(13) and d.can_attack(13))
	for frame in 360:
		if game.notices.banner<0: break
		await process_frame
	await snap("last-stand")
