class_name ELAllodsTable
extends ELAllodsPanel
## The Evil Islands settings (page "files"): on or off, the game files, and what
## they gave. The main menu opens that page only.
##
## The other pages are the former Allods duel screen with its own books and
## research. The decks are played from the ordinary Duel screen now, so nothing
## in the game leads here; `--allods` and the checks still open it (lobby).
signal play_requested(battle: ELAllodsDuel)
signal rematch_requested(first: int)
signal closed
const Data = preload("res://src/allods/data.gd")
const FAMILIES:=["Green","Red","Blue","Black"]
var host: ELProfile
var native_menu: ELFrontMenu
var prepare_portraits: Callable
var book: ELAllodsProfile
var study: ELAllodsResearch
var locations: Dictionary
var use_lia:=true
var _resume_on_open:=OS.get_cmdline_user_args().has("--allods-resume")
var pool:={}
var picks:=["D00","PNameRSD"]
var seat:=0
var versus_ai:=true
var balanced:=false
var page:="home"
var banner:=0
var detail: Control
var message: Label
var filters:=["All","Creature","Sorcery","Enchantment"]
var filter:=0
var offset:=0
var focus:=""
var prepared:=false
var drafts:={}
var journal:=false
var home_journal:=false
var selection: Array=[]
var recipes: Array=[]
## The card of the edited book whose runes are shown.
var rune_slot:=-1
var selected_slot:=-1
var problem:=""
var folder_picker: FileDialog
var busy:=false
## Opened by the former duel screen rather than by the main menu.
var lobby:=false
var _opened_with:=[]
## What the files in a field were found to be: {path: "" or what is wrong}.
var _verdicts:={}
var _import: ELAllodsGameImport
var _import_note: Label
var _import_bar: ProgressBar
var _artwork: ELFrontMenu.Backdrop
## The empty frames of the game's own Duel screen, under the lobby alone.
var _plate:={}
var _at:=Vector2.ZERO
var _chart: Control
var _list_top:=0
var _originals:=false
var _order:=0
var _scene_index:=0
var picked_opponent:=false
var editing:={}
var pending_card:=""
var inspect_locked:=false
var research_from_editor:=false
# Lead each book with the card that demonstrates its plan.
const EXAMPLES:={
	"D00":["IC02","IS02","IC30"], "D01":["IC13","IS09","IC29"], "D02":["IC11","IC05","IC25"],
	"D03":["IC17","IE01","IE06"], "D04":["IC30","IS01","IC08"], "D05":["IE15","IC15","IS03"],
	"D06":["IC14","IE03","IS10"], "D07":["IS05","IE14","IE05"], "D08":["IC23","IS02","IE10"],
	"D09":["IC04","IS03","IS14"], "D10":["IC20","IS06","IE08"], "D11":["IS13","IS07","IE07"],
	"D12":["IL03","IS09","IL09"], "D13":["IL08","IS03","IL03"], "D14":["IL02","IS03","IL10"]
}

## The settings, over the main menu.
func open(source: ELProfile) -> void:
	lobby=false
	# A field once saved empty would never be looked for again.
	for key: String in LINES:
		if str(ELAllodsProfile.settings().get(key,"x")).is_empty(): ELAllodsProfile.remember({key:null})
	_use(source)
	show()
	files()

func _use(source: ELProfile) -> void:
	if host!=source and is_instance_valid(_artwork):
		_artwork.queue_free()
		_artwork=null
	host=source
	ELUiSounds.cover(self,source)
	problem=""
	_verdicts.clear()
	dress(source)
	_look_up()

func _look_up() -> void:
	locations=ELAllodsProfile.paths(host)
	use_lia=bool(ELAllodsProfile.settings().get("enabled",true))

## The former duel screen.
func open_lobby(source: ELProfile, roots: Dictionary={}) -> void:
	lobby=true
	if host==source and book and prepared and roots.is_empty() and _opened_with==_choices(source) and ELSecondBalance.active(host)==ELSecondBalance.active(book):
		show()
		home()
		return
	prepared=false
	book=null
	_use(source)
	_originals=false
	_order=0
	_list_top=0
	if not roots.is_empty(): locations=roots.duplicate()
	picks=["D00",_starter_foe()]
	picked_opponent=false
	seat=0
	journal=false
	show()
	mount()

static func _choices(source: ELProfile) -> Array:
	return [ELAllodsProfile.paths(source),bool(ELAllodsProfile.settings().get("enabled",true))]

func mount() -> void:
	if busy: return
	var fresh:=ELAllodsProfile.new()
	if not fresh.open(host,locations,use_lia):
		# Nothing chosen or found yet: the page itself says what to choose.
		problem="" if locations.EI.is_empty() else fresh.error
		files()
		return
	problem=fresh.add_on_error
	_opened_with=_choices(host)
	busy=true
	_page("loading")
	if prepare_portraits.is_valid():
		await prepare_portraits.call(fresh)
	else:
		await ELAllodsStudio.prepare(self,fresh)
	busy=false
	if not is_inside_tree(): return
	book=fresh
	dress(book)
	pool.clear()
	for preset: Dictionary in ELDuelPresets.shipped(book): pool[preset.id]=preset
	for side in 2:
		if not book.books.has(picks[side]) and not pool.has(picks[side]): picks[side]="D00"
	study=ELAllodsResearch.new()
	if not study.open(book):
		problem=study.error
		journal=false
	drafts=study.load_books(book)
	prepared=true
	ELCrashReport.trace("Allods %s · %d spells and runes · %d books"%[book.id,book.definitions.size(),book.books.size()])
	focus=""
	home()
	# Read the quick save once on direct launch. Returning to the table
	# after the match or changing installations must not launch it again.
	if _resume_on_open:
		_resume_on_open=false
		resume_match()

## The main menu's picture without its buttons, as behind a chapter's loading
## bar. It fills the window; the sheet keeps its shape in the middle.
func _backdrop() -> void:
	_artwork=ELFrontMenu.backdrop(host)
	if not _artwork: return
	add_child(_artwork)
	move_child(_artwork,sheet.get_index())
	_artwork.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _duel_plate() -> void:
	if _plate.get("host")!=host:
		_plate={"host":host}
		_plate.merge(kit.compose("Duel",["Type2","Type3","Type4"]))
		if _plate.has("image"): _plate.texture=ImageTexture.create_from_image(_plate.image)
	if not _plate.has("texture"): return
	var extent: Vector2=_plate.texture.get_size()
	_at=(SIZE-extent)*0.5-Vector2(_plate.origin)
	art(sheet,Rect2((SIZE-extent)*0.5,extent),_plate.texture)

func _page(which: String) -> void:
	page=which
	clear(sheet)
	detail=null
	message=null
	_chart=null
	if not is_instance_valid(_artwork) and host: _backdrop()
	# Results stay in the arena.
	if is_instance_valid(_artwork): _artwork.visible=which!="result"
	shade.color=Color(0.018,0.008,0.002,0.55) if which=="result" else Color.BLACK
	if which=="home": _duel_plate()
	if which not in ["home","loading","result","files","unpack"]:
		panel(sheet,Rect2(22,51,1236,666),"frame")

func _header(title: String) -> void:
	label(sheet,Rect2(300,49,680,24),title,21,LIT,true,CENTER)

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or busy: return
	if is_instance_valid(folder_picker) and folder_picker.visible: return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		back()

func back() -> void:
	if busy: return
	if page=="files" and lobby and prepared: open_lobby(host)
	elif page in ["home","files"] or not prepared:
		hide()
		closed.emit()
	elif page=="edit":
		journal=home_journal
		home()
	elif page=="research" and research_from_editor:
		edit()
	else: home()

# --- The settings -------------------------------------------------------------

const LINES:={"EI":192, "LiA":342}

func files() -> void:
	_page("files")
	var on:=bool(ELAllodsProfile.settings().get("active",true))
	var ready:=_verdict("EI").is_empty()
	var window:=panel(sheet,Rect2(199,64,882,640),"frame")
	label(window,Rect2(90,0,702,22),"Settings",20,LIT,true,CENTER)
	strip(window,Rect2(22,37,838,40),"Evil Islands (beta)",23,GOLD,"plaque")
	var main:=_switch(window,Vector2(52,96),"Use Evil Islands",on and ready,func(): _set_active(not on),22)
	main.name="Active"
	main.disabled=not ready
	label(window,Rect2(87,131,746,46),"Allods decks join the others in Duel. Etherlords II also gets the campaign The Unlocked Door." if on or not ready else "Switched off: no Allods decks and no Allods campaign.",16,SUB,false,HORIZONTAL_ALIGNMENT_LEFT,true)
	for key: String in LINES: _files_of(window,key,on)
	label(window,Rect2(48,519,786,40),problem,16,CORAL,false,CENTER,true)
	button(window,Rect2(341,566,200,48),"Back",back).name="Back"

func _files_of(window: Control, key: String, on: bool) -> void:
	var y: int=LINES[key]
	var extra:=key=="LiA"
	var verdict:=_verdict(key)
	strip(window,Rect2(30,y,822,31),"Lost in Astral    ·    Optional    ·    12 additional cards and 3 leaders" if extra else "Game files")
	y+=41
	if extra:
		var pick:=_switch(window,Vector2(52,y),"Use Lost in Astral",use_lia and verdict.is_empty(),_toggle_pack,18)
		pick.name="UseLiA"
		pick.disabled=not on or not verdict.is_empty()
		y+=38
	var field:=LineEdit.new()
	field.name=key
	field.position=Vector2(42,y+6)
	field.size=Vector2(430,37)
	field.placeholder_text=_t("Not found on this computer")
	field.text=locations[key]
	field.tooltip_text=locations[key]
	field.text_submitted.connect(func(value: String): _choose(key,value.strip_edges()))
	field.focus_exited.connect(func():
		if field.text.strip_edges()!=locations[key] and page=="files" and not busy: _choose.call_deferred(key,field.text.strip_edges()))
	window.add_child(field)
	button(window,Rect2(480,y,175,48),"Folder…",_choose_folder.bind(key)).name="Folder"+key
	button(window,Rect2(659,y,181,48),"Discs…" if extra else "Installer…",_choose_files.bind(key)).name="Files"+key
	var state:="Ready to play"
	var ink:=AQUA
	if locations[key].is_empty():
		ink=CORAL if not extra else DIM
		state="Choose the first disc or its ISO image, a data pack (.eipack) or an installed game." if extra else "Choose the GOG installer (setup_evil_islands*.exe), a data pack (.eipack) or an installed game."
	elif not verdict.is_empty():
		ink=CORAL
		state=verdict
	elif not on or (extra and not use_lia):
		ink=DIM
		state="Files found, switched off"
	if verdict.is_empty() and ELAllodsGameFiles.of_cursed_lands(locations[key]): state=_t(state)+"    ·    "+_t("Found in your installed Cursed Lands")
	label(window,Rect2(44,y+52,794,24),state,15,ink).name="State"+key

## What is wrong with the files of a field, "" when they can be played.
func _verdict(key: String) -> String:
	var path: String=locations[key]
	if path.is_empty(): return "Not found on this computer"
	if not _verdicts.has(key+path): _verdicts[key+path]=str(ELAllodsProfile.read_pack(path,key=="LiA").get("error",""))
	return _verdicts[key+path]

## A check box of the game's own Options screen with its caption.
func _switch(host_panel: Control, at: Vector2, caption: String, on: bool, call: Callable, px: int) -> CheckBox:
	var box:=CheckBox.new()
	box.text=_t(caption)
	box.button_pressed=on
	box.add_theme_font_override("font",serif)
	box.add_theme_font_size_override("font_size",px)
	box.add_theme_constant_override("h_separation",12)
	for state: String in ["font_color","font_pressed_color"]: box.add_theme_color_override(state,GOLD)
	box.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	box.pressed.connect(call)
	host_panel.add_child(box)
	box.position=at
	ELUiSounds.bind(box,_source,kit.art.check)
	return box

func _set_active(on: bool) -> void:
	_save({"active":on})
	files()

func _toggle_pack() -> void:
	use_lia=not use_lia
	_save({"enabled":use_lia})
	files()

func _save(changes: Dictionary) -> void:
	problem="" if ELAllodsProfile.remember(changes) else "The folder settings could not be saved."

## Takes a folder, installer or disc the player named for `key`. Files that
## cannot be played change nothing: the fields always show what is in use. An
## emptied field looks for the game again.
func _choose(key: String, path: String) -> void:
	if busy: return
	var sources:=ELAllodsGameFiles.sources(path)
	if not sources.is_empty():
		_unpack(key,sources)
		return
	problem=""
	if path.is_empty(): _save({key:null})
	elif ELAllodsProfile.folder_for(path).is_empty(): problem="These files are not a complete copy of the game."
	else:
		locations[key]=path
		_verdicts.erase(key+path)
		problem=_verdict(key)
		# Whoever names the files wants to play with them.
		if problem.is_empty(): _save({key:path, "enabled" if key=="LiA" else "active":true})
	_look_up()
	if problem.is_empty(): ELAllodsGameFiles.clean(locations)
	files()

func _choose_folder(key: String) -> void:
	if is_instance_valid(folder_picker): folder_picker.queue_free()
	folder_picker=FileDialog.new()
	folder_picker.file_mode=FileDialog.FILE_MODE_OPEN_DIR
	folder_picker.access=FileDialog.ACCESS_FILESYSTEM
	folder_picker.use_native_dialog=true
	folder_picker.title=_t("Choose your %s folder")%_t("Evil Islands" if key=="EI" else "Lost in Astral")
	if not locations[key].is_empty() and DirAccess.dir_exists_absolute(locations[key]): folder_picker.current_dir=locations[key]
	folder_picker.dir_selected.connect(func(path: String): _choose(key,path))
	add_child(folder_picker)
	folder_picker.popup_centered_ratio(0.7)

func _choose_files(key: String) -> void:
	if is_instance_valid(folder_picker): folder_picker.queue_free()
	folder_picker=FileDialog.new()
	folder_picker.file_mode=FileDialog.FILE_MODE_OPEN_FILES
	folder_picker.access=FileDialog.ACCESS_FILESYSTEM
	folder_picker.use_native_dialog=true
	folder_picker.title=_t("Choose the installer or data pack") if key=="EI" else _t("Choose the disc images or data pack")
	folder_picker.filters=PackedStringArray(["*.exe,*.eipack ; "+_t("Installer or data pack")] if key=="EI" else ["*.iso,*.hdr,*.cab,*.eipack ; "+_t("Disc images or data pack")])
	folder_picker.current_dir=OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS)
	folder_picker.files_selected.connect(func(paths: PackedStringArray):
		var sources:=PackedStringArray()
		for path in paths:
			for source in ELAllodsGameFiles.sources(path):
				if source not in sources: sources.append(source)
		_unpack(key,sources))
	add_child(folder_picker)
	folder_picker.popup_centered_ratio(0.7)

## Unpacks the player's installer, data pack or discs, then reads the copy.
## The files decide which of the two games they are, not the field.
func _unpack(key: String, sources: PackedStringArray) -> void:
	if busy: return
	busy=true
	problem=""
	_page("unpack")
	var window:=panel(sheet,Rect2(340,264,600,240),"frame")
	strip(window,Rect2(22,30,556,40),"Evil Islands" if key=="EI" else "Lost in Astral",23,GOLD,"plaque")
	_import_note=label(window,Rect2(40,86,520,28),"",18,INK,false,CENTER)
	_import_bar=ProgressBar.new()
	_import_bar.position=Vector2(50,122)
	_import_bar.size=Vector2(500,24)
	_import_bar.max_value=1.0
	_import_bar.step=0.001
	_import_bar.show_percentage=false
	var trough:=StyleBoxFlat.new()
	trough.bg_color=Color(0.03,0.03,0.025)
	trough.border_color=Color(0.35,0.3,0.2)
	trough.set_border_width_all(1)
	var fill:=StyleBoxFlat.new()
	fill.bg_color=Color("8f7445")
	fill.set_expand_margin_all(-2)
	_import_bar.add_theme_stylebox_override("background",trough)
	_import_bar.add_theme_stylebox_override("fill",fill)
	window.add_child(_import_bar)
	_import=ELAllodsGameImport.new()
	add_child(_import)
	button(window,Rect2(206,166,188,42),"Cancel",func(): _import.cancelled=true)
	_import.progress.connect(func(title: String, fraction: float):
		_import_note.text="%s   %d%%"%[_t(title),int(fraction*100.0)]
		_import_bar.value=fraction)
	_import.failed.connect(func(reason: String):
		_import_done()
		problem=reason
		files())
	_import.completed.connect(func(found: String, folder: String):
		_import_done()
		_choose(found,folder))
	_import.import_files(sources)

func _import_done() -> void:
	busy=false
	_import.queue_free()
	_import=null

func _draft(key: String) -> String:
	return ("research-" if journal else "")+key

func _slots(key: String, edited:=true) -> Array:
	if pool.has(key): return pool[key].cards.duplicate()
	if edited and drafts.has(_draft(key)): return drafts[_draft(key)].cards.duplicate()
	return book.deck_slots("D00" if journal and edited else key)

func _runes(key: String, edited:=true) -> Array:
	if pool.has(key): return []
	if edited and drafts.has(_draft(key)): return drafts[_draft(key)].runes.duplicate()
	return book.books["D00" if journal and edited else key].recipes.duplicate()

func _name(key: String) -> String:
	return book.books[key].hero if book.books.has(key) else pool[key].name

func _title(key: String) -> String:
	if pool.has(key): return _t(ELCatalog.faction_name(pool[key].faction))+"  ·  "+(_t("Level %d")%pool[key].level)
	if seat==1: return book.books[key].title
	if drafts.has(_draft(key)): return "Research book" if journal else "Custom book"
	if journal: return book.books.D00.title
	return book.books[key].title

func _face(key: String) -> Texture2D:
	if book.books.has(key): return book.face(key)
	var hero:=ELDuelPresets.default_template(book,pool[key].faction)
	return book.portrait(int(book.table("HeroTemplates")[hero].Face))

func _level() -> int:
	for key: String in picks:
		if pool.has(key): return int(pool[key].level)
	return (1 if book.id=="el1" else 4) if picks==["D00","D00"] else 8

func _player(side: int) -> Dictionary:
	var key: String=picks[side]
	var choice: Dictionary
	if pool.has(key): choice=ELDuelPresets.choice(book,pool[key])
	else: choice=book.choice(key,_level(),_slots(key,side==0),_runes(key,side==0))
	if balanced:
		choice.skills={"PRVD":0} if book.id=="el2" and _level()>=6 else {}
		choice.specialization="NONE"
		choice.erase("artifacts")
		choice.erase("rune_uses")
		if choice.has("deck"): choice.cards=ELCatalog.deck(book,choice.deck)
		choice.erase("deck")
	return choice

func begin_match() -> void:
	var d:=ELAllodsDuel.new()
	var seed_value:=randi()&0x7fffffff
	var data:={"players":[_player(0),_player(1)],"first_side":randi()&1,"card_ids":true,
		"arena":_arena(),"allods_id":str(Time.get_unix_time_from_system())+"-"+str(seed_value),
		"local_two":not versus_ai,"allods_lia":book.lia,"allods_picks":picks.duplicate(),
		"allods_balanced":balanced,"allods_research":journal}
	if not d.start(book,seed_value,data):
		_notice(d.error)
		return
	hide()
	play_requested.emit(d)

func _suggest_rival() -> void:
	if picked_opponent or pool.has(picks[0]): return
	picks[1]=_starter_foe() if picks[0]=="D00" or journal else Data.RIVALS[picks[0]]

func _starter_foe() -> String:
	return "PNameUSD" if host.id=="el1" else "PNameGSD"

func _arena() -> String:
	var key: String=picks[0]
	var kind: String=pool[key].faction if pool.has(key) else ("Blue" if key in ["D05","D07","D08","D10"] else ("Black" if key in ["D09","D12","D13"] else "Green"))
	var places:=ELAllodsArenas.offered(book)
	if _scene_index>FAMILIES.size() and _scene_index<=FAMILIES.size()+places.size(): return places[_scene_index-FAMILIES.size()-1]
	if _scene_index in range(1,FAMILIES.size()+1): kind=FAMILIES[_scene_index-1]
	elif not pool.has(key) and ELAllodsArenas.LANDS[kind] in places: return ELAllodsArenas.LANDS[kind]
	var area:=kind+".001"
	return area if book.table("CombatSceneDB").has(area) else "Green.001"

func resume_match() -> void:
	var path:=ELAllodsProfile.save_path(book.id)
	var doc: Variant=JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	var d:=ELAllodsDuel.new()
	if doc is not Dictionary or not d.restore(book,doc):
		_notice(d.error if not d.error.is_empty() else "No saved Allods duel for this edition.")
		return
	restore_choices(d)
	hide()
	play_requested.emit(d)

func restore_choices(d: ELAllodsDuel) -> void:
	if d.setup.has("allods_picks"): picks=d.setup.allods_picks.duplicate()
	picked_opponent=true
	versus_ai=not d.setup.get("local_two",false)
	balanced=d.setup.get("allods_balanced",false)
	journal=d.setup.get("allods_research",false)

func _notice(value: String) -> void:
	if message: message.text=_t(value)
	else: problem=value

# The centre is the mounted game's Duel cut group. All offsets are in the
# group's own coordinates, as in ELDuelScreen, before wide-screen scaling.
func _control(key: String) -> Rect2:
	var area:=kit.control_rect(key)
	area.position+=_at
	return area

func _part(key: String, on_press: Callable, tip: String) -> BaseButton:
	var b: BaseButton
	if is_instance_valid(native_menu) and native_menu.edition==host.id:
		b=ELFrontMenu.CutButton.make(native_menu,key,_at)
	if not b:
		var cut:=ELCutPartButton.new()
		var area:=Rect2()
		for row: Dictionary in kit.rows(key,[],["Res1","Res3"]):
			var bounds:=Rect2(Vector2(ELMenuKit._at(row)),Vector2(ELMenuKit._source(row).size))
			area=bounds if not area.has_area() else area.merge(bounds)
		cut.build(host,key,area)
		cut.position=_at+area.position
		cut.push_at_rest=true
		ELUiSounds.bind(cut,host,key)
		b=cut
	sheet.add_child(b)
	b.pressed.connect(on_press)
	b.tooltip_text=_t(tip)
	b.name=key
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	return b

func _duel_field(left_key: String, right_key: String, title: String, body_text: String, press: Callable, decrease:=Callable()) -> void:
	var left:=_part(left_key,decrease if decrease.is_valid() else press,title)
	var right:=_part(right_key,press,title)
	var area:=Rect2(left.position+Vector2(left.size.x,0),Vector2(right.position.x-left.position.x-left.size.x,left.size.y))
	var top:=area.position.y
	if left_key=="DuArenaDec":
		label(sheet,Rect2(_at.x+133,top-29,226,24),title,18,GOLD,true,CENTER)
	else:
		var start:=_at.x+(145 if host.id=="el1" else 126)
		var rect:=Rect2(start,top-5,left.position.x-start-9,28)
		label(sheet,rect,title,17,INK,true,HORIZONTAL_ALIGNMENT_RIGHT)
		hot(sheet,rect,press,title)
	label(sheet,area,body_text,14,LIT,false,CENTER)
	hot(sheet,area,press,title)

func _duel_hero(side: int) -> void:
	var serial:=str(side+1)
	var key: String=picks[side]
	var edge: Dictionary=kit.rows("Duel",["Type"+str(side+3)])[0]
	var surround:=Rect2(_at+Vector2(ELMenuKit._at(edge)),Vector2(ELMenuKit._source(edge).size))
	if side==seat:
		var picture:=region(host.texture(kit._paths[edge.Txt]),Rect2(ELMenuKit._source(edge)))
		art(sheet,surround,picture)
	var tip:="My hero" if side==0 else "Opponent"
	var heading:=_control("DuMyHero" if not side else "DuEnemyHero")
	label(sheet,heading,tip,17,LIT if side==seat else GOLD,true,CENTER)
	var left:=_part("DuHeroLeft"+serial,_cycle.bind(side,-1),"Previous hero")
	var right:=_part("DuHeroRight"+serial,_cycle.bind(side,1),"Next hero")
	var bounds:=Rect2(left.position.x+left.size.x,left.position.y,right.position.x-left.position.x-left.size.x,left.size.y)
	art(sheet,bounds.grow(1),_face(key),TextureRect.STRETCH_KEEP_ASPECT_COVERED).clip_contents=true
	var name_area:=_control("DuPresetName"+serial)
	label(sheet,name_area,_name(key),15,LIT if side==seat else INK,false,CENTER)
	# The target sits behind the native arrows.
	var activate:=hot(sheet,surround,_seat.bind(side),"Choose "+tip.to_lower())
	activate.name="Seat"+str(side)
	left.move_to_front()
	right.move_to_front()

func _cycle(side: int, step: int) -> void:
	seat=side
	var order: Array=pool.keys() if pool.has(picks[side]) else book.books.keys()
	var next: String=order[posmod(order.find(picks[side])+step,order.size())]
	_originals=pool.has(next)
	_pick(next)

func _roster() -> Array:
	var items: Array=pool.keys() if _originals else book.books.keys()
	if _order==1: items.sort_custom(func(a: String,b: String): return _name(a).naturalnocasecmp_to(_name(b))<0)
	if _order==2: items.sort_custom(func(a: String,b: String): return _rank(a)<_rank(b))
	return items

func _rank(key: String) -> int:
	if pool.has(key): return pool[key].level
	var total:=0
	for card: String in book.deck_slots(key): total+=_price(card)
	return total

func _sort(by: int) -> void:
	_order=0 if by==_order else by
	_list_top=0
	home()

func _scroll(n: int) -> void:
	if not _originals: return
	var point:=clampi(_list_top+n,0,maxi(0,_roster().size()-14))
	if _list_top==point: return
	_list_top=point
	home()

func _roster_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		accept_event()
		_scroll(-1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1)

func _roster_art() -> void:
	var race:=_part("DuSortRace",_sort.bind(0),"Book order")
	var level:=_part("DuSortLevel",_sort.bind(2),"By level" if _originals else "By total ether")
	var name_area:=_control("DuSortName")
	var caption:=_t("Hero" if not _originals else "Preset")
	if _order==1: caption+="   ↑"
	label(sheet,name_area,caption,16,GOLD,true,CENTER)
	hot(sheet,name_area,_sort.bind(1),"Sort by name")
	var up:=_part("DuPresetsScrollU",_scroll.bind(-3),"Previous")
	var down:=_part("DuPresetsScrollD",_scroll.bind(3),"Next")
	var items:=_roster()
	# The native track has 14 rows. A fifteenth island entry uses the
	# footer in place of a scrollbar count so all three LiA heroes fit.
	var visible_rows:=14 if _originals else 15
	_list_top=clampi(_list_top,0,maxi(0,items.size()-visible_rows))
	up.disabled=_list_top==0
	down.disabled=_list_top+visible_rows>=items.size()
	var x:=race.position.x
	var y:=maxf(race.position.y+race.size.y,name_area.end.y)+1
	var width:=up.position.x-x-2
	var header:=_control("DuSelectPreset")
	label(sheet,header,"Select your hero" if seat==0 else "Select opponent",17,GOLD,true,CENTER)
	var tiles:=ELFirstSpellCells.sheet(host,"DUELS_PANEL_6")
	for i in mini(visible_rows,items.size()-_list_top):
		var key: String=items[i+_list_top]
		var area:=Rect2(x,y+i*26,width,26)
		if i==14: panel(sheet,area,"slot")
		var line:=hot(sheet,area,_pick.bind(key),_title(key))
		line.name=key
		line.gui_input.connect(_roster_input)
		var selected: bool=key==picks[seat]
		var portrait: Texture2D
		var hint: String
		if _originals:
			portrait=region(tiles,ELDuelScreen.RACE_TILES[pool[key].faction])
			hint=str(pool[key].level)
		else:
			portrait=_face(key)
			hint="LiA" if book.books[key].pack=="LiA" else ("1" if key=="D00" else "EI")
		art(line,Rect2(0,2,30,21),portrait,TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
		label(line,Rect2(level.position.x-x,1,level.size.x,23),hint,13,AQUA if hint=="LiA" else DIM,false,CENTER)
		var cap:=_name(key)
		if key=="D00": cap+="   ·   "+_t("Starter")
		elif key=="D01": cap+="   ·   "+_t("Road home")
		var bx:=name_area.position.x-x+4
		var ink:=Color("ffc557") if selected else INK
		var who:=label(line,Rect2(bx,1,width-bx-2,23),cap,15,ink)
		line.mouse_entered.connect(who.add_theme_color_override.bind("font_color",LIT))
		line.mouse_exited.connect(who.add_theme_color_override.bind("font_color",ink))
		ELUiSounds.bind(line,host,"DuSortRace")
	var row_y:=down.position.y+down.size.y+11
	if items.size()!=15: label(sheet,Rect2(x,row_y,width,23),"%d – %d   /   %d"%[_list_top+1,mini(items.size(),_list_top+14),items.size()],15,DIM,false,CENTER)
	button(sheet,Rect2(x,row_y+30,width,38),"Island books" if _originals else "Original factions",originals,false,17,"Choose a shipped preset or an island book")

func home() -> void:
	if not prepared: return
	editing.clear()
	home_journal=journal
	research_from_editor=false
	_page("home")
	var key: String=picks[seat]
	var first:=host.id=="el1"
	if first: label(sheet,_control("DuCaption"),"The Book of the Allods",19,LIT,true,CENTER)
	else: label(sheet,_control("DuCaption"),"Evil Islands",18,LIT,true,CENTER)
	if first: label(sheet,_control("DuConditions"),"Duel",17,GOLD,true,CENTER)
	for i in 2: _duel_hero(i)
	_duel_field("DuResDec","DuResInc","Opponent","AI" if versus_ai else "P2",_pairing)
	_duel_field("DuRoundsDec","DuRoundsInc","Hero skills","Off" if balanced else "On",_bonuses)
	var scene:=_arena()
	var value:=ELAllodsArenas.title(scene) if ELAllodsArenas.PLACES.has(scene) else book.text(str(book.table("ScenesNames").get(scene,{}).get("ELKName",scene)))
	_duel_field("DuArenaDec","DuArenaInc","Arena",value,_stage,_stage.bind(-1))
	_roster_art()
	_deck(key)
	var left:=_part("DuBack",back,"Back to the main menu")
	var right:=_part("DuStart",begin_match,"Begin duel")
	var space:=Rect2(left.position.x+left.size.x+4,left.position.y,right.position.x-left.position.x-left.size.x-8,maxf(37,left.size.y))
	var resume:=FileAccess.file_exists(ELAllodsProfile.save_path(book.id))
	var captions:=["Files","Resume duel","Begin duel"] if resume else ["Game files","Begin duel"]
	var calls: Array[Callable]=[files]
	if resume: calls.append(resume_match)
	calls.append(begin_match)
	var width:=floorf(space.size.x/captions.size())
	for i in captions.size():
		var b:=button(sheet,Rect2(space.position+Vector2(i*width,0),Vector2(width,space.size.y)),captions[i],calls[i],false,17)
		if i==captions.size()-1: b.name="Begin"
	var report:=problem
	problem=""
	if report.is_empty():
		var game_name:=_t("Evil Islands")+(" + "+_t("Lost in Astral") if book.lia else "")
		if ELAllodsDuel.paired_opening(picks[0],picks[1]):
			var pack_name := _t("EI") + (" + " + _t("LiA") if book.lia else "")
			report = "    •    ".join([_t("Level %d") % _level(), pack_name,
				_t("The second player gets +1 ether on each of their first two turns")])
		else:
			report="     •     ".join([_t("Level %d")%_level(),_t("Single player" if versus_ai else "Hot seat"),
				_t("Hero skills" if not balanced else "Equal skills"),game_name])
	message=label(sheet,Rect2(266,685,748,37),report,16,INK,false,CENTER,true)

func _rune_caption(code: String) -> String:
	return book.rune_caption(code)

func _deck(key: String) -> void:
	selection=_slots(key,seat==0)
	recipes=_runes(key,seat==0)
	var frame:=panel(sheet,Rect2(9,83,319,604),"frame")
	var heading:="My spellbook" if seat==0 else "Opponent’s spellbook"
	label(frame,Rect2(40,0,239,22),heading,19,LIT,true,CENTER)
	strip(frame,Rect2(20,31,279,38),_title(key),19,GOLD,"plaque")
	var ordered: Array=selection.duplicate()
	ordered.sort_custom(func(a: String,b: String): return _price(a)<_price(b) or (_price(a)==_price(b) and a<b))
	var curve:=[0,0,0,0,0,0,0]
	var creatures:=0
	var worn:=ELAllodsProfile.sockets(recipes,ordered)
	for i in 16:
		var pos:=Vector2(35+i%4*63,80+int(i/4)*63)
		if i>=ordered.size():
			if look.frame: art(frame,Rect2(pos,Vector2(59,59)),look.frame)
			continue
		var code: String=ordered[i]
		var b:=cell(frame,pos,59,code,_show.bind(code),false,-1,_card_name(code))
		b.mouse_entered.connect(_show.bind(code))
		b.focus_entered.connect(_show.bind(code))
		pip(b,-3,-3,_price(code))
		ELAllodsRuneBar.add_runes(b,book,worn[i],Rect2(0,0,59,59),16)
		curve[clampi(_price(code)-1,0,6)]+=1
		if book.table("CombatCreatures").has(code): creatures+=1
	strip(frame,Rect2(21,341,277,28),_t("%d spells   ·   %d creatures")%[selection.size(),creatures],16)
	for i in 7:
		var bar_height:=maxf(2,roundf(36.0*curve[i]/maxi(1,curve.max())))
		var bar:=ColorRect.new()
		bar.color=Color("c69c61") if curve[i] else Color("4a4031")
		place(frame,bar,Rect2(40+30*i+i*5,413-bar_height,26,bar_height))
		label(frame,Rect2(40+i*35,414,26,18),str(i+1) if i<6 else "7+",13,INK,false,CENTER)
	if recipes.is_empty():
		label(frame,Rect2(27,440,265,54),"No prepared runes" if not pool.has(key) else _t("Level %d")%pool[key].level,16,DIM,false,CENTER)
	for i in recipes.size():
		var code: String=recipes[i]
		var b: Button
		if recipes.size()<3:
			b=hot(frame,Rect2(24+i*140,441,136,54),_show.bind(code),_card_name(code))
			art(b,Rect2(0,7,40,40),book.rune_icon(code))
			label(b,Rect2(46,0,88,54),_rune_caption(code),13,AQUA,false,CENTER,true)
		else: b=_worn(frame,Rect2(24,441,272,56),i,_show.bind(code))
		b.mouse_entered.connect(_show.bind(code))
		b.focus_entered.connect(_show.bind(code))
	button(frame,Rect2(21,515,126,42),"Edit my book",edit,false,16,"Edit my spellbook").disabled=pool.has(picks[0])
	button(frame,Rect2(150,515,149,42),_t("Research")+"   "+str(study.points()),tree,false,17)
	detail=Control.new()
	place(sheet,detail,Rect2(952,83,319,604))
	if not selection.has(focus):
		focus=EXAMPLES[key][0] if _can_guide(key) else ordered.front()
	_show(focus)

func _show(code: String) -> void:
	if not is_instance_valid(detail) or code.is_empty(): return
	focus=code
	clear(detail)
	var data:=read_card(book,code)
	if ELAllodsRunes.is_version(code):
		data.title=_card_name(ELAllodsProfile.base(code))
		data.tag=book.rune_caption(code)
	if page=="home":
		var hero: String=picks[seat]
		var hint:=_can_guide(hero)
		_dress(face(detail,Rect2(0,0,319,438 if hint else 515),data),data.code)
		if hint:
			var guide:=panel(detail,Rect2(0,441,319,163),"frame")
			label(guide,Rect2(35,0,249,22),"How to play",18,LIT,true,CENTER)
			label(guide,Rect2(24,22,271,120),book.books[hero].tip,15,SUB,false,CENTER,true)
		else:
			strip(detail,Rect2(7,535,305,41),_title(hero))
	elif page=="edit": _edit_detail(data)
	elif page=="research": _research_detail(data)

## The runes on the large picture of a card's page.
func _dress(card: Control, code: String) -> void:
	for picture in card.get_children():
		if not picture is TextureRect or picture.size.x<100: continue
		ELAllodsRuneBar.add_runes(picture,book,code,Rect2(Vector2.ZERO,picture.size),36)
		return

## Card `index` of those with runes, which share `area`.
func _worn(host: Control, area: Rect2, index: int, action: Callable) -> Button:
	var code: String=recipes[index]
	var across:=5
	while floorf(area.size.y/(area.size.x/across))*across<recipes.size(): across+=1
	var step:=minf(area.size.x/across,area.size.y)
	var b:=cell(host,area.position+Vector2(index%across,int(index/across))*step,step-4,ELAllodsProfile.base(code),action,false,-1,_card_name(ELAllodsProfile.base(code)))
	ELAllodsRuneBar.add_runes(b,book,code,Rect2(0,0,step-4,step-4))
	return b

func _seat(side: int) -> void:
	seat=side
	_originals=pool.has(picks[seat])
	_order=0
	_list_top=maxi(0,_roster().find(picks[seat])-13)
	focus=""
	home()

func _pick(key: String) -> void:
	if pool.has(key) and pool.has(picks[1-seat]): picks[1-seat]="D00"
	if seat==1: picked_opponent=true
	picks[seat]=key
	if seat==0: _suggest_rival()
	_originals=pool.has(key)
	var index:=_roster().find(key)
	_list_top=clampi(_list_top,maxi(0,index-13),maxi(0,index))
	focus=""
	home()


func _can_guide(key: String) -> bool:
	return book.books.has(key) and (seat==1 or (not journal and not drafts.has(_draft(key))))

func _price(code: String) -> int:
	if ELAllodsRunes.is_version(code): book.prepare(code)
	return int(book.table("CombatSpells").get(code,{}).get("Cost",0))

func _card_name(code: String) -> String:
	if not book.about(code).is_empty(): return book.about(code).name
	return book.text(str(book.table("CombatSpells")[code].Name))

func _pairing() -> void:
	versus_ai=not versus_ai
	home()

func _bonuses() -> void:
	balanced=not balanced
	home()


func _stage(step:=1) -> void:
	_scene_index=posmod(_scene_index+step,FAMILIES.size()+1+ELAllodsArenas.offered(book).size())
	home()

func originals() -> void:
	_originals=not _originals
	_list_top=0
	_order=0
	home()

# The active spellbook and reserve are banks of the game's spell cells.
func edit() -> void:
	if pool.has(picks[0]): return
	seat=0
	research_from_editor=false
	var buffer: Dictionary=editing.get(_draft(picks[0]),{})
	selection=buffer.get("cards",_slots(picks[0]))
	recipes=buffer.get("runes",_runes(picks[0]))
	selected_slot=buffer.get("slot",-1)
	pending_card=buffer.get("pending","")
	inspect_locked=buffer.get("lock",false)
	filter=buffer.get("filter",0)
	offset=buffer.get("offset",0)
	focus=buffer.get("focus",selection.front())
	_editor()

func _keep_edit() -> void:
	editing[_draft(picks[0])]={"cards":selection,"runes":recipes,"slot":selected_slot,"pending":pending_card,
		"filter":filter,"offset":offset,"focus":focus,"lock":inspect_locked}

func _editor_tree() -> void:
	_keep_edit()
	research_from_editor=true
	tree()

func _inspect_card(code: String) -> void:
	if not inspect_locked: _show(code)

func _limit(key: String) -> int:
	return study.copies(key) if journal else 4


func _editor() -> void:
	_page("edit")
	_header(_t("Spellbook")+"    ·    "+_name(picks[0]))
	var key: String=picks[0]
	var head:=panel(sheet,Rect2(49,87,317,509))
	var places:=ELAllodsProfile.sockets(recipes,selection)
	strip(head,Rect2(4,4,309,36),_t("Equipped spells")+"    "+str(selection.size()),20,GOLD,"plaque")
	for i in 16:
		var pos:=Vector2(19+i%4*71,51+int(i/4)*71)
		if i>=selection.size():
			if look.frame: art(head,Rect2(pos,Vector2(66,66)),look.frame)
			continue
		var card: String=selection[i]
		var b:=cell(head,pos,66,card,_select_slot.bind(i),selected_slot==i,-1,_card_name(card))
		b.name="Slot"+str(i)
		b.mouse_entered.connect(_inspect_card.bind(card))
		b.focus_entered.connect(_inspect_card.bind(card))
		pip(b,-2,-2,_price(card))
		ELAllodsRuneBar.add_runes(b,book,places[i],Rect2(0,0,66,66),18)
	strip(head,Rect2(6,345,305,28),_t("Prepared runes")+"    "+str(ELAllodsProfile.stones(recipes).size())+" / "+str(ELAllodsProfile.RUNE_PLACES))
	for i in recipes.size():
		var code: String=recipes[i]
		var b:=_worn(head,Rect2(13,382,292,120),i,_show_worn.bind(code))
		b.mouse_entered.connect(_inspect_card.bind(ELAllodsProfile.base(code)))
	button(sheet,Rect2(53,604,140,38),"Reset",_reset,false,16)
	button(sheet,Rect2(197,604,167,38),"Research",_editor_tree,false,16)
	detail=Control.new()
	place(sheet,detail,Rect2(374,81,311,564))
	var library:=panel(sheet,Rect2(695,87,533,555))
	button(library,Rect2(7,6,257,35),"Free collection",_mode.bind(false),not journal,17)
	button(library,Rect2(268,6,258,35),"Researched spells",_mode.bind(true),journal,17)
	var tabs:=[63,134,136,172]
	var x:=10
	for i in filters.size():
		var box:=Rect2(x,46,tabs[i],30)
		var title:=["All","Creatures","Sorceries","Enchantments"][i] as String
		strip(library,box,title,16,LIT if filter==i else GOLD,"plaque" if filter==i else "strip")
		hot(library,box,_filter.bind(i),title)
		x+=tabs[i]+3
	var reserve: Array[String]=[]
	for code: String in book.definitions:
		if not _limit(code): continue
		if not filter or book.definitions[code].type==filters[filter]: reserve.append(code)
	reserve.sort_custom(func(a: String,b: String)->bool: return _price(a)<_price(b) or (_price(a)==_price(b) and a<b))
	offset=clampi(offset,0,int(maxi(reserve.size()-1,0)/30)*30)
	var cards:=reserve.slice(offset,offset+30)
	for i in 30:
		var pos:=Vector2(15+i%6*85,86+int(i/6)*83)
		if i>=cards.size():
			if look.frame: art(library,Rect2(pos,Vector2(78,78)),look.frame)
			continue
		var code: String=cards[i]
		var available:=_limit(code)-selection.count(code)
		var b:=cell(library,pos,78,code,_add.bind(code),code==pending_card,available,_card_name(code))
		b.name=code
		b.mouse_entered.connect(_inspect_card.bind(code))
		b.focus_entered.connect(_inspect_card.bind(code))
		if available==0: b.self_modulate=Color(0.65,0.65,0.65)
		pip(b,-3,-3,_price(code))
	button(library,Rect2(12,507,154,38),"‹   Previous",_offset.bind(-30),false,16).disabled=offset==0
	var runs:="%d – %d   /   %d"%[offset+1,offset+cards.size(),reserve.size()] if cards else "No spells"
	label(library,Rect2(171,506,191,37),runs,16,INK,false,CENTER)
	button(library,Rect2(368,507,153,38),"Next   ›",_offset.bind(30),false,16).disabled=offset+30>=reserve.size()
	_show(focus)
	var instruction:="Choose a spell and a slot to replace, in either order."
	if not pending_card.is_empty(): instruction=_t("Choose a slot for %s or click the spell again to cancel.")%_card_name(pending_card)
	if selected_slot>=0: instruction=_t("Choose a replacement for %s.")%_card_name(selection[selected_slot])
	message=label(sheet,Rect2(230,648,804,46),instruction,17,INK,false,CENTER,true)
	button(sheet,Rect2(51,650,169,40),"Cancel",back)
	button(sheet,Rect2(1045,650,182,40),"Save book",_save_book)

func _edit_detail(data: Dictionary) -> void:
	var key:=ELAllodsProfile.base(data.code)
	var options:=ELAllodsRunes.KINDS.keys().filter(func(rune: String) -> bool: return book.fits(key,rune))
	if options.is_empty():
		face(detail,Rect2(0,0,311,491),data)
		label(detail,Rect2(16,499,279,60),_t("In spellbook    %d / %d")%[selection.count(key),_limit(key)],17,GOLD,true,CENTER)
		return
	# The card as it stands in the book, and a line for each rune it can take: a
	# click puts one on, the button at its end takes one off.
	var version:=_version_of(key)
	if ELAllodsRunes.is_version(version):
		data=read_card(book,version)
		data.title=_card_name(key)
		data.tag=book.rune_caption(version)
	var there:=ELAllodsRunes.kinds(version)
	var top:=564-29*options.size()
	_dress(face(detail,Rect2(0,0,311,top-4),data,false),data.code)
	for i in options.size():
		var rune: String=options[i]
		var many:=there.count(rune)
		var why:=ELAllodsRunes.refusal(book,version,rune)
		var box:=Rect2(0,top+i*29,278 if many else 311,28)
		strip(detail,box,("×%d   ·   "%many if many else "")+_rune_caption(rune),16,AQUA if many else (DIM if why else GOLD))
		var b:=hot(detail,box,_rune.bind(rune),"Prepare rune")
		b.name=rune+"Rune"
		b.tooltip_text=ELAllodsRunes.about(rune,book.russian)+("\n"+_t(why) if why else "")
		if not many: continue
		var less:=Rect2(281,top+i*29,30,28)
		strip(detail,less,"−",20,LIT)
		hot(detail,less,_rune.bind(rune,false),"Remove rune").name=rune+"Off"

## The edited card `key` with its runes.
func _version_of(key: String) -> String:
	var slot:=_rune_place(key)
	var code: String=ELAllodsProfile.sockets(recipes,selection)[slot] if slot>=0 else ""
	return key if code.is_empty() else code

func _rune_place(key: String) -> int:
	return rune_slot if rune_slot>=0 and rune_slot<selection.size() and selection[rune_slot]==key else selection.find(key)

func _show_worn(code: String) -> void:
	focus=ELAllodsProfile.base(code)
	rune_slot=ELAllodsProfile.sockets(recipes,selection).find(code)
	selected_slot=-1
	inspect_locked=true
	_editor()

func _mode(research_only: bool) -> void:
	if research_only==journal: return
	if research_only and not study.error.is_empty():
		_notice(study.error)
		return
	_keep_edit()
	journal=research_only
	edit()

func _select_slot(index: int) -> void:
	if not pending_card.is_empty():
		selected_slot=index
		_add(pending_card)
		return
	focus=selection[index]
	rune_slot=index
	selected_slot=-1 if selected_slot==index else index
	inspect_locked=selected_slot>=0
	_editor()

func _filter(index: int) -> void:
	filter=index
	offset=0
	_editor()

func _offset(n: int) -> void:
	offset+=n
	_editor()

func _add(key: String) -> void:
	focus=key
	if selected_slot<0:
		pending_card="" if pending_card==key else key
		inspect_locked=not pending_card.is_empty()
		_editor()
		return
	if selection[selected_slot]!=key and selection.count(key)>=_limit(key):
		pending_card=""
		_editor()
		_notice(_t("All available copies of %s are in the book.")%_card_name(key))
		return
	selection[selected_slot]=key
	pending_card=""
	inspect_locked=book.takes_rune(key)
	selected_slot=-1
	recipes=ELAllodsProfile.fitting(recipes,selection)
	_editor()

## Puts one more `rune` on the shown card, or takes one off.
func _rune(rune: String, add:=true) -> void:
	var base:=ELAllodsProfile.base(focus)
	if not selection.has(base):
		_notice(_t("Add %s to your book first.")%_card_name(base))
		return
	var version:=_version_of(base)
	var why:=ELAllodsRunes.refusal(book,version,rune) if add else ""
	if why.is_empty() and add and ELAllodsProfile.stones(recipes).size()>=ELAllodsProfile.RUNE_PLACES:
		why=_t("A deck holds at most %d runes.")%ELAllodsProfile.RUNE_PLACES
	if why:
		_notice(_t(why))
		return
	recipes=ELAllodsProfile.changed(recipes,selection,_rune_place(base),rune,add)
	# Of equal cards the first carry the runes: go on with the one just changed.
	version=ELAllodsRunes.with(version,rune) if add else ELAllodsRunes.without(version,rune)
	rune_slot=ELAllodsProfile.sockets(recipes,selection).find(version) if ELAllodsRunes.is_version(version) else -1
	focus=base
	selected_slot=-1
	pending_card=""
	inspect_locked=true
	_editor()

func _reset() -> void:
	var key: String="D00" if journal else picks[0]
	selection=book.deck_slots(key)
	recipes=book.books[key].recipes.duplicate()
	focus=selection.front()
	selected_slot=-1
	pending_card=""
	inspect_locked=false
	_editor()

func _save_book() -> void:
	var key: String=picks[0]
	for code: String in selection:
		if selection.count(code)>_limit(code):
			_notice(_t("Reduce the number of copies of %s.")%_card_name(code))
			return
	if not book.matches(book.choice(key,8,selection,recipes)):
		_notice("Check the spells and prepared runes in this book.")
		return
	var next:=drafts.duplicate()
	if selection==book.deck_slots("D00" if journal else key) and recipes==book.books["D00" if journal else key].recipes:
		next.erase(_draft(key))
	else: next[_draft(key)]={"cards":selection.duplicate(),"runes":recipes.duplicate()}
	if not ELSafeFile.write_text(study.books_path,JSON.stringify(next)):
		_notice("Unable to save this book.")
		return
	drafts=next
	if journal!=home_journal: _suggest_rival()
	home()


# Share the actual first-game five-tier renderer. Only the player account,
# the mapping from node IDs to spell IDs and the reader belong to Allods.
class Banners extends ELFirstResearchView:
	signal inspect(key: String)
	var cards: ELAllodsProfile

	func bind(study: ELAllodsResearch, source: ELAllodsProfile, look: ELListLook, chosen: String) -> void:
		state=study.session
		player=study.PLAYER
		cards=source
		_look=look
		_font=theme.default_font if theme and theme.default_font else ELArtDropList.row_font()
		center_forks=false
		selected=chosen.substr(1)
		_canvas=Control.new()
		_canvas.size=size
		add_child(_canvas)
		_canvas.mouse_filter=Control.MOUSE_FILTER_STOP
		_canvas.draw.connect(_draw_banners)
		_canvas.focus_mode=Control.FOCUS_ALL
		_canvas.accessibility_name=ELAllodsText.say("Research tree. Arrow keys select a spell. Enter moves to Learn.",cards.russian)
		_canvas.gui_input.connect(_pick)
		_canvas.mouse_exited.connect(_hover.bind(""))
		_refresh_banners()
		_lay_out()
		_canvas.grab_focus()

	func _spell_icon(code: String) -> Texture2D:
		return cards.card_icon("I"+code)

	func _spell_rarity(code: String) -> String:
		return cards.definitions["I"+code].rarity

	func _adjacent(direction: Vector2) -> String:
		if not _cells.has(selected): return selected
		var here: Vector2=_cells[selected].get_center()
		var nearest:=selected
		var best:=INF
		for code: String in _cells:
			var delta: Vector2=_cells[code].get_center()-here
			var ahead:=delta.dot(direction)
			if ahead<=1: continue
			var score:=ahead+absf(delta.cross(direction))*2.0
			if score<best:
				best=score
				nearest=code
		return nearest

	func _pick(event: InputEvent) -> void:
		if event is InputEventKey and event.pressed:
			var directions:={KEY_UP:Vector2.UP,KEY_DOWN:Vector2.DOWN,KEY_LEFT:Vector2.LEFT,KEY_RIGHT:Vector2.RIGHT}
			if directions.has(event.keycode):
				selected=_adjacent(directions[event.keycode])
				hovered=""
				_canvas.queue_redraw()
				_read()
			elif event.is_action_pressed("ui_accept"):
				hovered=""
				_read()
				var learn:=get_parent().find_child("Learn",true,false) as Button
				if learn and not learn.disabled: learn.grab_focus()
			else: return
			_canvas.accept_event()
			return
		var click: bool=event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT
		if not click and not event is InputEventMouseMotion: return
		var code:=_at(event.position)
		if click and not code.is_empty():
			selected=code
			_canvas.grab_focus()
		_hover(code)
		if click: _canvas.queue_redraw()

	func _read() -> void:
		var code:=selected if hovered.is_empty() else hovered
		if not code.is_empty(): inspect.emit("I"+code)

func tree() -> void:
	_page("research")
	_header("Research")
	var points:=str(study.points())+" "+_t("research points")
	strip(sheet,Rect2(51,84,310,36),points,20,LIT,"plaque")
	art(sheet,Rect2(63,89,26,26),ELFirstResearchView.RESOURCE_ICON)
	label(sheet,Rect2(383,84,501,36),_t("Defeat the AI as an Allods hero to earn %d points.")%study.AWARD,16,INK,false,CENTER)
	var known:=false
	for branch: Dictionary in study.banners:
		if branch.spells.has(focus.substr(1)): known=true
	if not known: focus="I"+str(study.banners[0].spells.keys()[0])
	detail=Control.new()
	place(sheet,detail,Rect2(902,79,328,566))
	var banners:=Banners.new()
	banners.name="ResearchBanners"
	banners.theme=theme
	place(sheet,banners,Rect2(51,128,837,511))
	banners.inspect.connect(_show)
	banners.bind(study,book,look,focus)
	_chart=banners
	_show(focus)
	button(sheet,Rect2(51,652,165,39),"Back to edit" if research_from_editor else "Back",back)
	message=label(sheet,Rect2(228,640,758,61),"Learn any one linked parent. Each branch also gets half the points you spend in the others. Click or use the arrow keys to select.",15,SUB,false,CENTER,true)
	button(sheet,Rect2(994,652,233,39),"Build from research",_build_research)

func _build_research() -> void:
	if not study.error.is_empty():
		_notice(study.error)
		return
	if pool.has(picks[0]): picks[0]="D00"
	journal=true
	edit()


func _research_detail(data: Dictionary) -> void:
	var key: String=data.code
	var node: Dictionary={}
	for branch: Dictionary in study.banners:
		if branch.spells.has(key.substr(1)): node=branch.spells[key.substr(1)]
	if node.is_empty(): return
	var parents: Array=[]
	for parent: String in node.parents: parents.append(_card_name("I"+parent))
	var needs:="Open from the start" if not parents else _t("From ")+(_t(" or ").join(parents))
	var missing:=ELFirstResearch.missing(study.session,1,node.code)
	if missing: needs+="  ·  "+(_t("%d more points in this branch")%missing)
	face(detail,Rect2(0,0,328,420),data)
	label(detail,Rect2(10,422,308,57),needs,15,SUB,false,CENTER,true)
	label(detail,Rect2(15,480,298,26),(_t("%d of 3 learned")%study.copies(key))+("    ·    "+_t("Free find") if study.record().found.has(node.code) else ""),16,GOLD,false,CENTER)
	var reason:=study.problem(key)
	var caption:=_t("Learn   ·   %d points")%study.price(key) if study.copies(key)<3 else "Fully learned"
	var b:=button(detail,Rect2(11,513,306,43),caption,_purchase.bind(key))
	b.name="Learn"
	b.disabled=not reason.is_empty()
	b.tooltip_text=_t(reason)

func _purchase(key: String) -> void:
	var before: int=study.record().found.size()
	if not study.buy(key):
		_notice(study.problem(key))
		return
	tree()
	var text:=_t("Learned %s.")%_card_name(key)
	for item: String in study.record().found.slice(before):
		if not item.is_empty(): text+="   "+_t("Free find")+"   ·   "+_card_name("I"+item)
	_notice(text)


func _seat_name(side: int) -> String:
	if picks[0]==picks[1] or _name(picks[0])==_name(picks[1]):
		return _t("Player %d")%(side+1)
	return _name(picks[side])

func results(d: ELAllodsDuel, award: int) -> void:
	_page("result")
	show()
	var title:="Draw" if d.winner<0 else ("Victory" if d.winner==0 else "Defeat")
	if not versus_ai and d.winner>=0: title=_t("%s wins")%_seat_name(d.winner)
	var box:=panel(sheet,Rect2(286,146,708,475),"frame")
	label(box,Rect2(59,0,590,22),"Duel result",19,LIT,true,CENTER)
	strip(box,Rect2(29,37,650,47),title,30,GOLD,"plaque")
	for side in 2:
		var x:=41+320*side
		var sidebox:=panel(box,Rect2(x,96,305,249))
		art(sidebox,Rect2(42,8,221,155),_face(picks[side]),TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
		strip(sidebox,Rect2(8,169,289,37),_seat_name(side),22,LIT if side==d.winner else DIM)
		label(sidebox,Rect2(8,209,289,32),_t("%d health   ·   %d turns")%[d.heroes[side].health,d.heroes[side].turns],16,INK,false,CENTER)
	var note:="+"+str(award)+" "+_t("research points") if award else study.error
	var next:=1-d.first_side()
	var start_text:=_t("Rematch  ·  %s goes first")%_seat_name(next)
	message=label(box,Rect2(29,349,650,48),start_text if note.is_empty() else note+"     •     "+start_text,17,AQUA,false,CENTER)
	button(box,Rect2(24,404,158,42),"Main menu",_exit_table)
	button(box,Rect2(188,404,174,42),"Change books",home)
	button(box,Rect2(368,404,152,42),"Research",tree)
	var again:=button(box,Rect2(526,404,155,42),"Rematch",rematch_requested.emit.bind(next),false,18,start_text)
	again.name="Rematch"

func _exit_table() -> void:
	hide()
	closed.emit()
