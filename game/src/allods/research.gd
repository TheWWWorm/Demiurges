class_name ELAllodsResearch
extends RefCounted
## A side game for practice duels in either edition. Use the actual first
## game's costs, connections, finds, diminishing returns, and save decoder.
## It never adds heroes, items or currency to a running map.
const Data = preload("res://src/allods/data.gd")
const AWARD := 120
const START_POINTS := 90
const PLAYER := 1
var session: ELAdventureSession
var banners: Array
var path := ""
var books_path := ""
var core_books_path := ""
var trophies: Array = []
var error := ""

func open(profile: ELAllodsProfile, folder:="user://") -> bool:
	error=""
	trophies=[]
	var books:=folder.path_join("allods-books-"+profile.id)
	core_books_path=books+".json"
	books_path=books+("-lia" if profile.lia else "")+".json"
	var color := "AllodsLiA" if profile.lia else "AllodsEI"
	var spec := []
	for banner: Dictionary in Data.BANNERS:
		var layers: Array = banner.layers.duplicate()
		var lines: Array = banner.lines.duplicate()
		if profile.lia:
			for tier in layers.size(): layers[tier]+=" "+banner.extra.layers[tier]
			lines.append_array(banner.extra.lines)
		spec.append({"name":ELAllodsText.say(banner.name,profile.russian),"layers":layers,"lines":lines})
	banners=ELFirstResearchTree.build_banners(color,spec)
	session=ELAdventureSession.new()
	session.map=ELAdventureMap.new()
	session.map.profile=ELProfile.new()
	session.map.profile.id="el1"
	session.players[PLAYER]={"color":color}
	ELFirstResearch.data(session,PLAYER).seed=31415
	ELFirstResearch.configure(session,true)
	ELFirstResearch.earn(session,PLAYER,START_POINTS)
	var base:=folder.path_join("allods-research-"+profile.id)
	path=base+("-lia" if profile.lia else "")+".json"
	# Start an augmented collection with the base game's progress. It then
	# lives separately, so removing LiA cannot remove an EI purchase.
	var load_path:=path if FileAccess.file_exists(path) else base+".json"
	if not FileAccess.file_exists(load_path): return true
	var raw: Variant=JSON.parse_string(FileAccess.get_file_as_string(load_path))
	if raw is Dictionary and raw.get("research") is Dictionary and raw.get("trophies") is Array:
		var initial:=record()
		session.players[PLAYER].research=raw.research
		if ELFirstResearch.restore(session).is_empty():
			trophies=raw.trophies
			return true
		session.players[PLAYER].research=initial
	error="The Allods research file could not be read. Free duels remain available."
	return false

## Custom books use the same one-way import as research. The right seat
## always plays the published list, even if it shares a hero with the left.
func load_books(profile: ELAllodsProfile) -> Dictionary:
	var input:=books_path if FileAccess.file_exists(books_path) else core_books_path
	var valid:={}
	if not FileAccess.file_exists(input): return valid
	var raw: Variant=JSON.parse_string(FileAccess.get_file_as_string(input))
	if raw is not Dictionary: return valid
	for name: String in raw:
		var row: Variant=raw[name]
		if row is not Dictionary or row.get("cards") is not Array or row.get("runes") is not Array: continue
		var key:=name.trim_prefix("research-")
		if not profile.books.has(key) or row.cards.is_empty(): continue
		var runes:=ELAllodsProfile.fitting(row.runes,row.cards)
		if runes.size()!=row.runes.size(): continue
		row.runes=runes
		if not profile.matches(profile.choice(key,8,row.cards,row.runes)): continue
		if name!=key:
			if not error.is_empty(): continue
			if row.cards.any(func(code: String): return row.cards.count(code)>copies(code)): continue
		valid[name]=row
	return valid

func record() -> Dictionary:
	return ELFirstResearch.data(session,PLAYER)

func points() -> int:
	return ELFirstResearch.points(session,PLAYER)

func copies(key: String) -> int:
	return 4 if Data.START.has(key) else ELFirstResearch.copies(session,PLAYER,key.substr(1))

func price(key: String) -> int:
	return ELFirstResearch.price(session,PLAYER,key.substr(1))

func reach(banner: int) -> int:
	return ELFirstResearch.reach(session,PLAYER,banner)

func problem(key: String) -> String:
	if not error.is_empty(): return error
	return ELFirstResearch.problem(session,PLAYER,key.substr(1))

func _save(before: Dictionary) -> bool:
	var data:={"research":record(),"trophies":trophies}
	if ELSafeFile.write_text(path,JSON.stringify(data)): return true
	session.players[PLAYER].research=before
	error="Could not save your Allods research."
	return false

func buy(key: String) -> bool:
	if not problem(key).is_empty(): return false
	var before:=record().duplicate(true)
	if not ELFirstResearch.research(session,PLAYER,key.substr(1)).is_empty(): return false
	return _save(before)

func award(duel: ELAllodsDuel) -> int:
	if not error.is_empty() or duel.phase!=ELDuel.Phase.FINISHED or duel.winner!=0: return 0
	var stamp:=str(duel.setup.get("allods_id",""))
	if stamp.is_empty() or trophies.has(stamp) or duel.setup.get("local_two",false): return 0
	if duel.heroes[0].faction!=ELAllodsProfile.COLOR: return 0
	var before:=record().duplicate(true)
	trophies.append(stamp)
	ELFirstResearch.earn(session,PLAYER,AWARD)
	if _save(before): return AWARD
	trophies.pop_back()
	return 0
