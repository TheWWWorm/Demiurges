class_name ELAllodsProfile
extends ELProfile
## Optional local-duel overlay. Only this profile owns the extra table rows,
## names, icon indices and model cache. Shared host archives remain read-only.
const Data = preload("res://src/allods/data.gd")
const Looks = preload("res://src/allods/looks.gd")
const Music = preload("res://src/allods/music.gd")
const PATHS := "user://allods.json"
const COLOR := "Allods"
# Convert the EI rig to E1 world units once, in ELAllodsModels. Keep the
# actor's art scale out of melee reach, effect size and locomotion.
const RIG_SIZE := {
	"IC01":1.16, "IC02":1.05, "IC03":0.30, "IC04":0.75, "IC05":0.86, "IC06":1.10,
	"IC07":0.91, "IC08":1.06, "IC09":1.54, "IC10":0.88, "IC11":0.90, "IC12":0.97,
	"IC13":0.59, "IC14":0.88, "IC15":1.16, "IC16":0.38, "IC17":0.82, "IC18":0.64,
	"IC19":0.87, "IC20":0.97, "IC21":0.66, "IC22":0.80, "IC23":0.83, "IC24":1.00,
	"IC25":1.03, "IC26":0.37, "IC27":0.19, "IC28":1.04, "IC29":0.98, "IC30":1.35,
	"IL01":1.00, "IL02":0.92, "IL03":1.06, "IL04":1.08, "IL05":1.04,
}
const LEADER_SIZE := 1.20
# Contact distance, from where the weapon is on the attack's hit key
# (ELAllodsModels.STRIKE). The original creatures' tips end between half a
# unit past the middle of the target and half a unit short of it.
const REACH := {
	"IC01":1.35, "IC02":1.15, "IC03":1.4, "IC04":1.5, "IC05":1.75, "IC06":1.4,
	"IC07":2.15, "IC08":1.15, "IC09":1.6, "IC10":1.15, "IC11":1.1, "IC12":1.4,
	"IC13":1.15, "IC14":1.6, "IC15":1.1, "IC16":1.5, "IC17":1.3, "IC18":2.4,
	"IC19":1.85, "IC20":1.35, "IC21":1.5, "IC22":1.15, "IC23":1.8, "IC24":1.45,
	"IC25":1.15, "IC26":1.9, "IC27":1.6, "IC28":1.1, "IC29":1.4, "IC30":1.95,
	"IL01":1.4, "IL02":1.75, "IL03":1.1, "IL04":1.45, "IL05":1.2,
}
# The loudest 0.3 s of the original voices, footsteps and idle sounds rarely
# pass these levels (dB RMS). EI places its sounds in the world and keeps
# an ogre's steps as loud as its roar.
const LOUDEST := {"attack":-11.0, "hit":-11.0, "death":-11.0, "idle00":-30.0, "step":-32.0}
# Firez makes speeches on some of his takes.
const LONGEST_TAKE := 3.5
# How each actor sounds and bleeds in a blow: the host's weapon and skin
# classes (HitTable) and blood, its EI step folder and the percentage of
# idle cycles with a voice. EI blood is red, green, blue or brown. The last
# three match the host's Plant, Unmaterial and Mech.
const COMBAT := {
	"IC01":["Prick","Body","Alive","animals",0], "IC02":["abon","Stone","Plant","",0], "IC03":["3dagger","Body","Alive","dragon",35],
	"IC04":["Prick","Body","Alive","horse",20], "IC05":["Bite","Body","Alive","animals",5], "IC06":["Bite","Body","Alive","animals",5],
	"IC07":["Prick","Body","Alive","animals",0], "IC08":["Bite","Body","Plant","toad",10], "IC09":["Prick","Body","Alive","animals",0],
	"IC10":["Tick","Hitin","Plant","default",0], "IC11":["Club","Body","Alive","human",0], "IC12":["Axe","Body","Alive","human",0],
	"IC13":["3dagger","Body","Alive","succubus",20], "IC14":["Bite","Body","Alive","animals",10], "IC15":["Bite","Body","Alive","bat",15],
	"IC16":["Bite","Hitin","Alive","default",15], "IC17":["Blackjack","Stone","Mech","golem01",25], "IC18":["Blackjack","Body","Alive","monster",15],
	"IC19":["Blackjack","Stone","Unmaterial","elemental",25], "IC20":["abon","Body","Unmaterial","banshee",35], "IC21":["Blackjack","Body","Alive","troll",10],
	"IC22":["abon","Body","Plant","beholder00",25], "IC23":["Prick","Body","Unmaterial","horse",20], "IC24":["abon","Body","Unmaterial","",0],
	"IC25":["Fingus","Body","Unmaterial","default",20], "IC26":["Cyclope","Body","Alive","monster",25], "IC27":["Bite","Body","Alive","dragon",25],
	"IC28":["Dagger","Body","Alive","human",0], "IC29":["abon","Body","Alive","human",0], "IC30":["Bite","Body","Alive","animals",5],
	"IL01":["Bite","Body","Alive","default",0], "IL02":["Bite","Body","Alive","animals",50], "IL03":["Bone","Body","Mech","human",0],
	"IL04":["Sword","Body","Alive","human",0], "IL05":["Bone","Bone","Mech","human",0],
	"D00":["Dagger","Body","Alive","human",0], "D02":["Dagger","Body","Alive","human",0], "D03":["Club","Body","Alive","human",0],
	"D04":["Prick","Body","Alive","human",0], "D05":["Bone","Body","Alive","human",0], "D06":["Prick","Body","Alive","human",0],
	"D07":["Prick","Body","Alive","animals",0], "D08":["Dagger","Body","Alive","human",0], "D09":["Bone","Body","Alive","human",0],
	"D10":["Dagger","Body","Alive","human",0], "D11":["Prick","Body","Alive","animals",0], "D12":["Dagger","Body","Alive","human",0],
	"D13":["Sword","Body","Alive","human",0], "D14":["Bone","Body","Alive","human",0],
}
# Clips without a sound of their own in EI. Most have a take in the actor's
# folder that no ADB record names; the others borrow a swing or a cry.
const SILENT := {
	"IC02":{"attack":["weapons/miss"]}, "IC04":{"attack":["weapons/miss"]},
	"IC03":{"death":["monsters/curse/hit/1","monsters/curse/hit/3"]},
	"IC10":{"death":["monsters/spider/death/1","monsters/spider/death/2","monsters/spider/death/3","monsters/spider/death/4"]},
	"IC16":{"death":["animals/scrab/death/1"], "idle00":["animals/scrab/idle/1"]},
	"IC29":{"death":["heroes/rick/death/1","heroes/rick/death/2","heroes/rick/death/3","heroes/rick/death/4"]},
}
const GROUNDS := ["grass","snow","sand"]
const ICON_BASE := 8200
const FACE_BASE := 8200
# The stock orcs, wolves, kobolds and elementals use this same conversion.
var field_scale: float:
	get: return 1.25 if id=="el2" else 1.0

var packs := {}
var books := {}
var definitions := {}
var by_icon: Array[String] = []
var leaders: Array[String] = []
var models := {}
var art_root := ""
var lia := false
var russian := false
var add_on_error := ""
var _art := {}
var _small := {}
var _small_faces := {}
var _portraits := {}
var voices_by_actor := {}
var _sounds := {}
var _gains := {}
static var _looked := {}

static func workspace() -> String:
	return ProjectSettings.globalize_path("res://").get_base_dir().path_join("..").simplify_path() if OS.has_feature("editor") else OS.get_executable_path().get_base_dir()

## What the player chose, kept in PATHS: the two folders ("EI", "LiA"), whether
## Evil Islands is switched on ("active") and whether Lost in Astral is used
## with it ("enabled"). A key that is missing was never decided.
static func settings() -> Dictionary:
	var config: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATHS)) if FileAccess.file_exists(PATHS) else {}
	return config if config is Dictionary else {}

## Changes only the given keys, so the switches and the folders do not undo one
## another. A null forgets the key.
static func remember(changes: Dictionary) -> bool:
	var config := settings()
	for key: String in changes:
		if changes[key]==null: config.erase(key)
		else: config[key]=changes[key]
	_looked.clear()
	return ELSafeFile.write_text(PATHS,JSON.stringify(config))

## Whether the Allods decks and the campaign are offered: the game files are
## here and the player has not switched them off. Menus may ask at every
## redraw, so the search of the usual folders is repeated only now and then.
static func active(host: ELProfile) -> bool:
	if host==null: return false
	var config := settings()
	if not bool(config.get("active",true)): return false
	var key := [host.root,host.id,config]
	if _looked.get("key")!=key or Time.get_ticks_msec()-int(_looked.at)>5000:
		_looked = {"key":key, "at":Time.get_ticks_msec(), "found":ELAllodsGameFiles.kind(_place(host,config,"EI"))=="EI"}
	return _looked.found

## The folders to read: the player's own choice, else what is found on this
## computer (ELAllodsGameFiles.find). A chosen folder that is gone, as when
## Cursed Lands imported its files again, is looked for anew. An empty choice
## stays empty.
static func paths(host: ELProfile) -> Dictionary:
	var config := settings()
	return {"EI":_place(host,config,"EI"), "LiA":_place(host,config,"LiA")}

static func _place(host: ELProfile, config: Dictionary, key: String) -> String:
	var chosen := str(config[key]) if config.get(key) is String else ""
	if config.get(key) is String and (chosen.is_empty() or not folder_for(chosen).is_empty()): return chosen
	var found := ELAllodsGameFiles.find(host,key)
	return chosen if found.is_empty() else found

static func folder_for(path: String) -> String:
	if path.is_empty(): return ""
	for folder: String in [path.path_join("res"),path.path_join("Res"),path.path_join("RES"),path]:
		if FileAccess.file_exists(folder.path_join("database.res")) and FileAccess.file_exists(folder.path_join("figures.res")):
			return folder
	return ""

static func read_pack(path: String, extra: bool) -> Dictionary:
	var title := "Lost in Astral" if extra else "Evil Islands"
	var folder := folder_for(path)
	if folder.is_empty(): return {"error":"Choose your "+title+(" folder, first disc or data pack." if extra else " folder, installer or data pack.")}
	var source := {"root":folder}
	for archive in ["database","figures","textures","redress"]:
		var arc := ELArchive.open(folder.path_join(archive+".res"))
		if not arc.error.is_empty(): return {"error":title+" • "+archive+".res • "+arc.error}
		source[archive] = arc
	if not source.database.has("units.udb") or not source.database.has("items.idb") or not source.database.has("spells.sdb"):
		return {"error":title+" • Missing unit, item or spell data."}
	if source.database.has("unmosk2.adb") != extra:
		return {"error":"Expected "+title+" here. The selected game belongs in the other slot."}
	var missing:=missing_art(source,extra)
	if not missing.is_empty(): return {"error":title+" • Missing "+missing}
	var wav:=folder.path_join("sfx.res")
	if FileAccess.file_exists(wav):
		var sound:=ELArchive.open(wav)
		if sound.error.is_empty(): source.sfx=sound
	return source

# Validate the actual roster, including leader outfits and held equipment.
# Do this before registering any optional card so a partial LiA installation
# can still open EI with no dangling actors or blank spell cells.
static func missing_art(source: Dictionary, extra: bool) -> String:
	var pack:="LiA" if extra else "EI"
	for code: String in Looks.ACTORS:
		if ELAllodsModels.folder(code)!=pack: continue
		var look: Dictionary=Looks.ACTORS[code]
		for suffix in [".mod",".anm",".bon"]:
			if not source.figures.has(look.model+suffix): return look.model+suffix
		if not source.database.has(look.model+".adb"): return look.model+".adb"
		for part: String in look.layers+look.get("second",[]):
			var layer:=part+".mmp"
			if not source.textures.has(layer) and not source.redress.has(look.get("mask",look.model)+layer):
				return layer
	for code: String in Data.CARDS:
		if ELAllodsModels.folder(code)!=pack or Looks.ACTORS.has(code): continue
		var layer: String=Data.CARDS[code].skin+".mmp"
		if Looks.ITEMS.has(code):
			var prop: String=Looks.ITEMS[code]+".fig"
			if not source.figures.has(prop): return prop
			if source.redress.has("unhuma"+layer): continue
		if not source.textures.has(layer): return layer
	return ""

func open(host: ELProfile, roots: Dictionary, allow_lia := true) -> bool:
	if not packs.is_empty():
		error = "Create a new Allods profile to change packs."
		return false
	var required := read_pack(str(roots.get("EI","")),false)
	if required.has("error"):
		error = required.error
		return false
	packs.EI = required
	if allow_lia and not str(roots.get("LiA","")).is_empty():
		var extra := read_pack(roots.LiA,true)
		if extra.has("error"): add_on_error = extra.error
		else:
			packs.LiA = extra
			lia = true
	for pack: Dictionary in packs.values():
		if pack.has("sfx") and pack.sfx.has("buttons/gameover.wav"): _sounds.get_or_add(Music.GAME_OVER,[pack.sfx,"buttons/gameover.wav"])
	russian = ELRemakeText.language(host)=="ru"
	id = host.id
	# The same game files as the host's: with a newer number of its own the
	# effect caches would take the host's content for replaced.
	generation = host.generation
	root = host.root
	title = host.title
	_files = host._files
	archives = host.archives
	mounted_layers = host.mounted_layers
	icon_upscale = host.icon_upscale
	metal_masks = host.metal_masks
	second_cards = host.second_cards.duplicate()
	second_release = host.second_release
	texts = host.texts.duplicate()
	tables = host.tables.duplicate()
	for key in ["CombatSpells","CombatCreatures","HeroTemplates","CombatDecks"]:
		tables[key] = host.table(key).duplicate()
	for candidate: String in [OS.get_environment("ALLODS_ART"),"user://Allods-Miniatures",workspace().path_join("local/Allods-Miniatures"),workspace().path_join("Allods-Miniatures")]:
		if not candidate.is_empty() and FileAccess.file_exists(candidate.path_join("EI/manifest.json")):
			art_root = candidate
			break
	for code: String in Data.CARDS:
		if code.begins_with("IL") and not lia: continue
		if not _register(code,Data.CARDS[code]): return false
	for code: String in Data.RUNES:
		var recipe: Dictionary = Data.RUNES[code]
		if not definitions.has(recipe.spell): continue
		var row: Dictionary = definitions[recipe.spell].duplicate()
		row.rune_name = str(ELAllodsText.CARDS[code][0] if russian else recipe.name)
		row.name += " · "+str(row.rune_name)
		row.text = ELAllodsText.CARDS[code][1] if russian else recipe.text
		row.cost = recipe.cost
		row.base = recipe.spell
		if recipe.automatic: row.erase("target")
		if not _register(code,row): return false
	for key: String in Data.BOOKS:
		var book: Dictionary = Data.BOOKS[key]
		if book.pack=="LiA" and not lia: continue
		if russian:
			var ru: Array=ELAllodsText.BOOKS[key]
			book=book.duplicate()
			book.hero=ru[0]
			book.title=ru[1]
			book.tip=ru[2]
		books[key] = book
		var leader := hero_id(key)
		if leaders.has(leader): continue
		var face := FACE_BASE+leaders.size()
		leaders.append(leader)
		var row := {"Level":1,"Color":COLOR,"Face":face,"Gender":"F" if Looks.ACTORS[leader].model=="unhufe" else "M","BaseHealth":7,"HealthIncrease":3,
			"Model":"island_"+leader.to_lower(),"Texture":"island_"+leader.to_lower(),"Specialization":"NONE",
			"Name":book.hero,"FigureScale":field_scale,"Blood":COMBAT[leader][2],"SkinSndType":COMBAT[leader][1],"AttackSndType":COMBAT[leader][0],"SndDir":_voices(leader)}
		if Looks.ACTORS[leader].has("second"): row.Texture2=row.Texture+"-kit"
		tables.HeroTemplates[leader] = row
		models[row.Model] = leader
		texts[leader] = book.hero
	for outfit: String in Looks.ACTORS:
		if "-" in outfit: models["island_"+outfit.to_lower()] = outfit
	return true

static func hero_id(book: String) -> String:
	return "D00" if book=="D01" else book

static func base(code: String) -> String:
	return Data.RUNES[code].spell if Data.RUNES.has(code) else code

## A rune stands on one card. The runes of a deck are kept as a plain list, as
## equal cards are alike: this gives the rune of each card of `cards` ("" for
## none), the first copies of a spell first. Runes without a card are left out.
static func sockets(runes: Array, cards: Array) -> Array[String]:
	var result: Array[String]=[]
	result.resize(cards.size())
	result.fill("")
	for code: Variant in runes:
		if code is not String or not Data.RUNES.has(code): continue
		var spell: String=Data.RUNES[code].spell
		for i in cards.size():
			if result[i].is_empty() and cards[i]==spell:
				result[i]=code
				break
	return result

## Every card of a duel preset, the reserve's too.
static func all_cards(preset: Dictionary) -> Array:
	var result:=Array(preset.get("cards",[])).duplicate()
	var reserve: Dictionary=preset.get("reserve",{})
	for card: String in reserve:
		for copy in int(reserve[card]): result.append(card)
	return result

## The runes among `runes` that find a card in `cards`, in their order.
static func fitting(runes: Array, cards: Array) -> Array[String]:
	var result: Array[String]=[]
	for code: Variant in runes:
		if code is String and Data.RUNES.has(code) and result.filter(func(other: String) -> bool: return base(other)==base(code)).size()<cards.count(base(code)):
			result.append(code)
	return result

func _register(code: String, row: Dictionary) -> bool:
	if tables.CombatSpells.has(code) or tables.CombatCreatures.has(code):
		error = "Allods spell code already in use: "+code
		return false
	if russian and not row.has("base"):
		row=row.duplicate()
		row.name=ELAllodsText.CARDS[code][0]
		row.text=ELAllodsText.CARDS[code][1]
	var kind := str(row.get("target","none"))
	var use := "Both" if row.timing=="Either" else ("Defence" if row.type=="Sorcery" and row.timing=="Defence" else "Attack")
	var rule := {"island":true, "target":"creature" if kind in ["enemy","ally"] else kind,
		"effect":"summon" if row.type=="Creature" else ("enchant" if row.type=="Enchantment" else "island")}
	if use=="Both": rule.phase="both"
	if kind=="ally": rule.own=true
	if row.timing=="Your hero": rule.self=true
	if row.timing=="Enemy hero": rule.opponent=true
	if kind=="grave" and code!="IL01": rule.own_grave=true
	if kind=="enchantment": rule.effect="dispel"
	if row.type=="Enchantment":
		rule.power=int(row.get("power",0))
		rule.toughness=int(row.get("toughness",0))
	var index := ICON_BASE+by_icon.size()
	definitions[code]=row
	by_icon.append(base(code))
	var label := str(row.name)
	var description := str(row.text)
	if row.timing in ["Cast","Death","Action","Aura"]: description = ELAllodsText.say(str(row.timing),russian)+" · "+description
	texts[code+"Nm"] = label
	texts[code+"Tt"] = description
	tables.CombatSpells[code] = {"Color":COLOR,"Name":code+"Nm","ToolTip":code+"Tt","Class":row.type,
		"Icon":index,"Cost":row.cost,"OriginalCost":row.cost,"Rarity":row.rarity,"Use":"+","UseIn":use,
		"Support":"True" if row.has("base") else "False","AllodsRule":rule}
	var price:=_duel_price(str(row.rarity),int(row.cost))
	# A rune improves one card, for about a third of what a card costs.
	if row.has("base"):
		for part: String in price: price[part]=ceili(int(price[part])/3.0)
	tables.CombatSpells[code].merge(price)
	if row.type=="Creature":
		var model := "island_"+code.to_lower()
		models[model] = code
		tables.CombatCreatures[code] = {"Model":model,"Texture":model,"Power":row.power,"Toughness":row.toughness,
			"Race":row.race,"AtRange":REACH.get(code,1.5),"Scale":field_scale,"Flags":row.flags,"Blood":COMBAT[code][2],"SkinSndType":COMBAT[code][1],"AttackSndType":COMBAT[code][0],"SndDir":_voices(code)}
		if Looks.ACTORS[code].has("second"): tables.CombatCreatures[code].SecTexture=model+"-kit"
	return true

# --- The ordinary duel screen -------------------------------------------------
# There the books are presets like the shipped ones (ELDuelPresets), and the
# runes of a book take the place of the artifacts: they are kept in
# `artifacts` and handed to the battle as `formulas`.

## Runes a duel deck may carry, each on a card of its own: the five cells the
## editor has for artifacts.
const RUNE_PLACES := 5
## The game's own rune stones (textures modifier00..), by the rune's name.
const RUNE_STONES := {"Extra Targets":3, "Extra Area":6, "Extra Effect":9, "Minor enhancement":9, "Extra Duration":12, "Enemy Filter":17}
const MASS_STONE := 13
const BLANK_STONE := 16
## The race's sign in the deck list and the editor: a rune in bronze.
const EMBLEM_RUNE := """
<svg xmlns="http://www.w3.org/2000/svg" width="100" height="70" viewBox="0 0 100 70">
<defs><linearGradient id="g" x1="0" y1="0" x2="0" y2="1"><stop stop-color="#ffe9b8"/><stop offset=".4" stop-color="#d9a55c"/><stop offset="1" stop-color="#7a4a24"/></linearGradient>
<radialGradient id="h"><stop stop-color="#c06cff" stop-opacity=".5"/><stop offset="1" stop-color="#5a1a90" stop-opacity="0"/></radialGradient></defs>
<ellipse cx="50" cy="35" rx="42" ry="34" fill="url(#h)"/>
<g fill="none" stroke-linejoin="round" stroke-linecap="round">
<path d="M33 58L34 13L68 15L66 49L45 48L58 30" stroke="#0d0414" stroke-width="10" transform="translate(1 1.4)"/>
<path d="M33 58L34 13L68 15L66 49L45 48L58 30" stroke="#4a2a16" stroke-width="7.4"/>
<path d="M33 58L34 13L68 15L66 49L45 48L58 30" stroke="url(#g)" stroke-width="5.6"/>
<path d="M32 56L33 12L68 14" stroke="#fff6dc" stroke-opacity=".45" stroke-width="1"/>
</g></svg>
"""
var _rune_icons := {}
var _stones := {}
var _emblem: Texture2D
## The overlay the duel screen lists, edits and starts Allods presets with.
static var _for_duels: ELAllodsProfile
static var _for_duels_key: Array = []

## `host` with the Allods books beside its own races, or null while Evil
## Islands is off, not found or damaged. One overlay is shared until the
## mounted game, the folders, the language or the card balance change, and
## keeps its photographed cards through a change of the latter two.
static func for_duels(host: ELProfile) -> ELAllodsProfile:
	if host is ELAllodsProfile: return host
	if not active(host): return null
	var extra:=bool(settings().get("enabled",true))
	var roots:=paths(host)
	var key: Array=[host.get_instance_id(),host.generation,roots,extra,ELRemakeText.language(host),ELSecondBalance.active(host)]
	if key!=_for_duels_key:
		var next:=ELAllodsProfile.new()
		var opened:=next.open(host,roots,extra)
		if opened:
			next._offer_specializations(host)
			if _for_duels!=null and _for_duels_key[2]==roots and _for_duels_key[3]==extra:
				next._art=_for_duels._art
				next._portraits=_for_duels._portraits
		else: push_warning("Allods decks: "+next.error)
		_for_duels=next if opened else null
		_for_duels_key=key
	if _for_duels!=null:
		_for_duels.icon_upscale=host.icon_upscale
		_for_duels.metal_masks=host.metal_masks
	return _for_duels

## The profile a duel between `players` (presets or battle choices) needs:
## the overlay when one of them is an Allods hero, `host` for all others, null
## when the Allods hero's files are missing.
static func for_players(host: ELProfile, players: Array) -> ELProfile:
	for player: Variant in players:
		if player is Dictionary and player.get("faction")==COLOR: return for_duels(host)
	return host

## Whether every picture of the cards and heroes is there (ELAllodsStudio).
func photographed() -> bool:
	for key in leaders:
		if face(key)==null: return false
	for key: String in definitions:
		if not Data.RUNES.has(key) and art(key)==null: return false
	return true

## An original card costs its race's gem; the Allods pay in emeralds. The
## amounts are the averages of the original cards of the same rarity, in each
## game's own resources, with the usual small rise for a dearer cast.
func _duel_price(rarity: String, ether: int) -> Dictionary:
	if rarity=="Cantrip": return {}
	var dear:=int(ether>=4)
	if id=="el1":
		match rarity:
			"Common": return {"CostRoot":4+ether/3,"CostLotus":4+(ether+1)/3,"ChargeRoot":2,"ChargeLotus":2}
			"Rare": return {"CostRoot":7+ether/6,"CostLotus":7+ether/3,"CostEmerald":5,"CostStone":dear,"ChargeRoot":2,"ChargeLotus":3,"ChargeEmerald":1+dear}
			_: return {"CostRoot":8+ether/6,"CostLotus":9+ether/6,"CostEmerald":7,"CostStone":3,"ChargeRoot":2,"ChargeLotus":2,"ChargeEmerald":2,"ChargeStone":1}
	match rarity:
		"Common": return {"CostRoot":12+ether}
		"Rare": return {"CostRoot":19+ether/2,"CostRuby":6,"CostStone":dear}
		_: return {"CostRoot":20+ether/2,"CostRuby":8,"CostStone":6}

## The specialisations at least two of the original races share suit any
## hero; the others speak of one race's own spells and creatures.
func _offer_specializations(host: ELProfile) -> void:
	tables.HeroesSpecs=host.table("HeroesSpecs").duplicate()
	for code: String in tables.HeroesSpecs:
		var colors: Variant=tables.HeroesSpecs[code].get("MagicColor")
		# ARTF is about artifacts, which an Allods hero does not carry.
		if code=="ARTF" or not colors is Array or colors.count("White")+2>colors.size(): continue
		tables.HeroesSpecs[code]=tables.HeroesSpecs[code].merged({"MagicColor":colors+[COLOR]},true)

## The ready-made books as duel presets. Each stands on the lowest resource
## level that pays for it with a hero of the level the shipped presets have
## there; the starter keeps the level of the original starters.
func presets() -> Array[Dictionary]:
	var result: Array[Dictionary]=[]
	for key: String in books:
		var preset:=ELDuelPresets.blank(COLOR,1)
		preset.id="allods:"+key
		preset.name=str(books[key].title)
		preset.builtin=true
		preset.hero=hero_id(key)
		preset.cards.assign(deck_slots(key))
		preset.artifacts.assign(fitting(books[key].recipes,preset.cards))
		for step: Array in _duel_steps(key):
			preset.resource_level=step[0]
			preset.level=step[1]
			preset.skills=training(key,step[1])
			preset.runes=_full_runes(preset)
			if ELDuelCosts.fits(self,preset): break
		result.append(preset)
	return result

## Resource and hero levels, the first the book can pay for. Against the original
## decks of the same resource level these win about half of their games.
func _duel_steps(key: String) -> Array:
	if key=="D00": return [[1,1 if id=="el1" else 4]]
	return [[4,8],[5,12],[5,11]] if id=="el1" else [[3,10],[4,10]]

## The first game's books come with every slot charged, as they were tuned.
func _full_runes(preset: Dictionary) -> Array[int]:
	var runes: Array[int]=[]
	for card: String in preset.cards:
		runes.append(ELDuelCosts.rune_capacity(preset.skills) if id=="el1" and tables.CombatSpells[card].Rarity!="Cantrip" else 0)
	return runes

## Every rune of the installed packs, for the editor's list.
func duel_runes() -> Array[String]:
	var result: Array[String]=[]
	for code: String in Data.RUNES:
		if definitions.has(code): result.append(code)
	return result

## A rune's picture in the editor: its spell with the rune stone on it. The
## battle shows the spell alone, as its cards do.
func rune_icon(code: String) -> Texture2D:
	if _rune_icons.has(code): return _rune_icons[code]
	var full:=art(code)
	if full==null: return null
	var cell: Image=_cell(full.get_image(),Vector2i(50,50)).get_image()
	cell.convert(Image.FORMAT_RGBA8)
	var stone:=_stone(code)
	if stone!=null:
		var side:=int(cell.get_width()*0.46)
		stone.resize(side,side,Image.INTERPOLATE_LANCZOS)
		cell.fill_rect(Rect2i(cell.get_size()-Vector2i(side+2,side+2),Vector2i(side+2,side+2)),Color(0.03,0.02,0.02))
		cell.blit_rect(stone,Rect2i(0,0,side,side),cell.get_size()-Vector2i(side,side))
	var result:=ImageTexture.create_from_image(cell)
	result.set_size_override(Vector2i(50,50))
	_rune_icons[code]=result
	return result

func _stone(code: String) -> Image:
	var stone:=ELAllodsModels.picture(packs.EI.textures.read("modifier%04d.mmp"%int(RUNE_STONES.get(str(Data.RUNES[code].name),MASS_STONE) if Data.RUNES.has(code) else BLANK_STONE)))
	if stone==null: return null
	if stone.is_compressed(): stone.decompress()
	stone.convert(Image.FORMAT_RGBA8)
	return stone

## A rune's stone alone, the plain grey one without a code: the mark of a slot
## or of a spell that can take a rune.
func rune_stone(code:="") -> Texture2D:
	if not _stones.has(code):
		var stone:=_stone(code)
		if stone!=null: stone.generate_mipmaps()
		_stones[code]=ImageTexture.create_from_image(stone) if stone!=null else null
	return _stones[code]

func rune_caption(code: String) -> String:
	return str(definitions[code].rune_name)

## Whether a rune of the installed packs works with `spell`.
func takes_rune(spell: String) -> bool:
	return Data.RUNES.keys().any(func(code: String) -> bool: return Data.RUNES[code].spell==spell and definitions.has(code))

## What a tooltip adds for a card with the rune `code`, under the card's own
## cost and text: the version the rune gives.
func rune_line(code: String) -> String:
	return ELAllodsText.say("With the rune “%s” (ether: %d): %s",russian)%[rune_caption(code),int(table("CombatSpells")[code].Cost),card_description(code)]

## The race's sign, 100 by 70 like a portrait: the rune over the haze of one
## of the game's own spell pictures, as dark as the original races' signs.
func emblem() -> Texture2D:
	if _emblem!=null: return _emblem
	var factor:=3
	var picture:=Image.create_empty(100*factor,70*factor,false,Image.FORMAT_RGBA8)
	picture.fill(Color("2a1038"))
	var haze:=ELAllodsModels.picture(packs.EI.textures.read("spell0021.mmp"))
	if haze!=null:
		if haze.is_compressed(): haze.decompress()
		haze.convert(Image.FORMAT_RGBA8)
		# Without the gilded frame.
		haze=haze.get_region(Rect2i(6,13,52,36))
		haze.adjust_bcs(0.6,1.0,0.75)
		haze.resize(picture.get_width(),picture.get_height(),Image.INTERPOLATE_CUBIC)
		haze.convert(Image.FORMAT_RGBA8)
		picture=haze
	var rune:=Image.new()
	if rune.load_svg_from_string(EMBLEM_RUNE,float(factor))==OK:
		rune.convert(Image.FORMAT_RGBA8)
		picture.blend_rect(rune,Rect2i(Vector2i.ZERO,rune.get_size()),Vector2i.ZERO)
	picture.generate_mipmaps()
	_emblem=ImageTexture.create_from_image(picture)
	return _emblem

## The prepared runes of a preset that work with `cards`.
func formulas(preset: Dictionary, cards: Array) -> Array[String]:
	var result: Array[String]=[]
	for code: String in fitting(preset.get("artifacts",[]),cards):
		if definitions.has(code) and result.size()<RUNE_PLACES: result.append(code)
	return result

func deck_slots(key: String) -> Array[String]:
	var slots: Array[String] = []
	if not books.has(key): return slots
	slots.assign(books[key].slots.split(" "))
	if id=="el1": slots.erase(books[key].cut)
	return slots

func choice(key: String, level: int, slots: Array = [], runes: Variant = null) -> Dictionary:
	if not books.has(key): return {}
	var cards: Array = deck_slots(key) if slots.is_empty() else slots.duplicate()
	var options := {"faction":COLOR, "hero":hero_id(key), "level":level, "book":key,
		"cards":cards,
		"skills":training(key,level),
		"formulas":fitting(books[key].recipes if runes==null else runes,cards)}
	return options

## Same training for either seat. No named specialisation from a host
## faction can be assumed to apply to imported spells or creature races.
func training(key: String, level: int) -> Dictionary:
	# The starter's runes are its training.
	if key=="D00": return {}
	if level<3: return {}
	var skills:={"MSTR":0}
	if level>=5: skills["SUPR"]=0
	if level>=6 and id=="el2": skills["PRVD"]=0
	if level>=8:
		skills["MSTR"]=1
		skills["SUPR"]=1
		if key in ["D03","D05","D07","D10","D13"]: skills["CONC"]=0
		else: skills["HEAL"]=0
	if level>=10:
		skills["CONC"]=1
		skills["HEAL"]=1
		if id=="el2": skills["PRVD"]=1
	return skills

## Accept just the temporary effects this set can actually create. The host
## still owns attachment order and validates each effect's unique ID.
static func valid_modifier(effect: Dictionary, turn: int) -> bool:
	if effect.get("kind")!="island" or effect.get("until_turn_of") not in [0,1]: return false
	var flags: Variant=effect.get("flags")
	if flags is not Array or effect.get("power") is not int or effect.get("toughness") is not int: return false
	if effect.has("skip_end") and (flags!=["Elusive"] or not ELLuaSave._integer(effect.skip_end,0,turn)): return false
	if flags.is_empty():
		return (effect.power==2 and effect.toughness==2) or (effect.power in [-1,-2] and effect.toughness==0)
	return flags in [["Elusive"],["Restless"]] and effect.power==0 and effect.toughness==0

static func save_path(edition: String) -> String:
	return "user://allods-duel-"+edition+".json"

func matches(choice_data: Dictionary) -> bool:
	if choice_data.get("faction")!=COLOR: return true
	var cards: Variant = choice_data.get("cards")
	if not choice_data.has("book"):
		# A preset of the duel screen: that editor's rules, any leader.
		var tier: Variant = choice_data.get("resource_level",1)
		if cards is not Array or not leaders.has(choice_data.get("hero")) or not ELLuaSave._integer(tier,1,99): return false
		if (cards.is_empty() or cards.size()>ELDuelCosts.EL1_BOOK) if id=="el1" else cards.size()!=ELDuelCosts.EL2_DECK: return false
		for card: Variant in cards:
			if card is not String or not ELDuelCosts.spell_allowed(self,card,COLOR,int(tier)): return false
			if id!="el1" and cards.count(card)>ELDuelCosts.el2_copy_limit(int(tier)): return false
		return _runes_match(choice_data,cards)
	var book := str(choice_data.book)
	if not books.has(book) or choice_data.get("hero")!=hero_id(book): return false
	if cards is not Array or cards.size() != (15 if id=="el1" else 16): return false
	for card: Variant in cards:
		if card is not String or not definitions.has(card) or Data.RUNES.has(card) or cards.count(card)>4: return false
	return _runes_match(choice_data,cards)

func _runes_match(choice_data: Dictionary, cards: Array) -> bool:
	var runes: Variant = choice_data.get("formulas",[])
	if runes is not Array or runes.size()>RUNE_PLACES: return false
	for key: Variant in runes:
		if key is not String or not definitions.has(key) or not Data.RUNES.has(key): return false
	return fitting(runes,cards).size()==runes.size()

func icon_at(index: int) -> Texture2D:
	if index<ICON_BASE or index-ICON_BASE>=by_icon.size(): return super.icon_at(index)
	var key:=by_icon[index-ICON_BASE]
	if not _small.has(key):
		var folder:=ELAllodsModels.folder(key)
		var path:=art_root.path_join(folder+"/icons/"+key.substr(1)+".png")
		if not art_root.is_empty() and FileAccess.file_exists(path):
			var image:=Image.load_from_file(path)
			if image: _small[key]=_cell(image,Vector2i(50,50))
		if not _small.has(key):
			var full:=art(key)
			if full:
				_small[key]=_cell(full.get_image(),Vector2i(50,50))
	return _small.get(key)

func art(code: String) -> Texture2D:
	var card := base(code)
	if _art.has(card): return _art[card]
	if not definitions.has(card): return null
	var folder := "LiA" if card.begins_with("IL") else "EI"
	var path := art_root.path_join(folder+"/portraits/"+card.substr(1)+".webp")
	var texture: Texture2D
	if not art_root.is_empty() and FileAccess.file_exists(path):
		var image:=Image.load_from_file(path)
		if image and not image.is_empty(): texture=ImageTexture.create_from_image(image)
	if texture==null: texture = _archive_icon(card,folder)
	_art[card]=texture
	return texture

const SPELL_FRAME:=5.0/64.0

func _archive_icon(code: String, folder: String) -> Texture2D:
	var file: String=definitions[code].skin
	if not file.begins_with("spell"): return null # ELAllodsStudio photographs the remaining cards.
	var img:=ELAllodsModels.picture(packs[folder].textures.read(file+".mmp"))
	if img==null: return null
	# A gold frame is painted into the spell pictures; cards bring their own.
	var frame:=ceili(img.get_width()*SPELL_FRAME)
	return ImageTexture.create_from_image(img.get_region(Rect2i(Vector2i.ZERO,img.get_size()).grow(-frame)))

func portrait(index: int) -> Texture2D:
	if index<FACE_BASE or index-FACE_BASE>=leaders.size(): return super.portrait(index)
	var key:=leaders[index-FACE_BASE]
	if not _small_faces.has(key):
		var full:=face(key)
		if full: _small_faces[key]=framed(_cell(full.get_image(),Vector2i(100,70)))
	return _small_faces.get(key)

## A picture in the place of an original one of `size` pixels, cut to its
## shape and never stretched to it. Like the sharpened originals it carries as
## many pixels as the window can show and still counts as `size` in layouts.
static func _cell(image: Image, size: Vector2i, at := Vector2(0.5,0.5)) -> ImageTexture:
	image=image.duplicate()
	if image.is_compressed(): image.decompress()
	var ratio:=minf(image.get_width()/float(size.x),image.get_height()/float(size.y))
	var part:=Vector2i((Vector2(size)*ratio).round())
	image=image.get_region(Rect2i(Vector2i(Vector2(image.get_size()-part)*at),part))
	var sharp:=size*ELIconUpscale.window_factor()
	image.resize(sharp.x,sharp.y,Image.INTERPOLATE_LANCZOS)
	var result:=ImageTexture.create_from_image(image)
	result.set_size_override(size)
	return result

## The original screens cut their portraits from an atlas, so these are one too.
static func framed(picture: Texture2D) -> AtlasTexture:
	var atlas:=AtlasTexture.new()
	atlas.atlas=picture
	atlas.region=Rect2(Vector2.ZERO,picture.get_size())
	atlas.filter_clip=true
	return atlas

## Creatures that need a portrait like a hero's besides their card.
func fighters() -> Array[String]:
	return []

## A leader's portrait in the shape of the original ones, 10 by 7.
func face(book: String) -> Texture2D:
	return _portraits.get(hero_id(book))

func texture(name: String) -> Texture2D:
	var key := ELArchive.key(name)
	var model := key.get_file().trim_suffix("-kit")
	if not models.has(model): return super.texture(name)
	if not _textures.has(key): _textures[key]=ELAllodsModels.texture(packs,models[model],key.ends_with("-kit"))
	return _textures[key]

## The optional EI voices travel through the ordinary battle mixer. Resolve
## only the takes named by the actual animation's ADB record. A missing
## sound or an incomplete SFX archive never invalidates a playable book.
func _voices(code: String) -> String:
	var pack: Dictionary=packs[ELAllodsModels.folder(code)]
	if not pack.has("sfx"): return ""
	var look: Dictionary=Looks.ACTORS[code]
	var anim: PackedByteArray=pack.database.read(look.model+".adb")
	if anim.size()<44 or anim.slice(0,3).get_string_from_ascii()!="ADB": return ""
	var takes: Dictionary={}
	for index in mini(anim.decode_u32(4),int((anim.size()-44)/88.0)):
		var offset:=44+88*index
		var found: Array[int]=[]
		for i in 4:
			var take:=anim.decode_s32(offset+0x48+4*i)
			if take<=0: break
			found.append(take)
		takes[anim.slice(offset,offset+16).get_string_from_ascii()]=found
	var folder:="island_"+code.to_lower()
	var voices: Dictionary={}
	for action: String in ["hit","death","attack","idle00"]:
		var clip: String=look.clips.get("cidle" if action=="idle00" else "u"+action,"")
		var entries: Array=SILENT.get(code,{}).get(action,[])
		if entries.is_empty():
			for take: int in takes.get(clip,[]): entries=entries+["%s/%s/%d"%[look.voice,action.trim_suffix("00"),take]]
		_offer(voices,action,folder,entries,pack.sfx)
	if voices.is_empty(): return ""
	var steps: String=COMBAT[code][3]
	if not steps.is_empty():
		for ground: String in GROUNDS:
			var place:="steps/"+steps+("/"+ground if pack.sfx.has("steps/%s/%s/1.wav"%[steps,ground]) else "")
			_offer(voices,"step/"+ground,folder,range(1,7).map(func(n: int) -> String: return place+"/"+str(n)),pack.sfx)
	voices_by_actor[folder]=voices
	return folder

func _offer(voices: Dictionary, action: String, folder: String, entries: Array, source: ELArchive) -> void:
	var short:=entries.filter(func(entry: String) -> bool: return _seconds(source.read(entry+".wav"))<=LONGEST_TAKE)
	for entry: String in (entries if short.is_empty() else short):
		if not source.has(entry+".wav"): continue
		var path:="@allods/"+folder+"/"+action+"-"+entry.replace("/","-")+".wav"
		_sounds[path]=[source,entry+".wav"]
		var options: Array=voices.get_or_add(action,[])
		options.append(path)

## Whether this idle cycle has a voice, with about the chance its race has in EI.
func idle_voice(folder: String, rng: RandomNumberGenerator) -> bool:
	var actor:=folder.trim_prefix("island_").to_upper()
	return COMBAT.has(actor) and rng.randi_range(1,100)<=int(COMBAT[actor][4])

## A random take for the action, or nothing.
func voice_path(folder: String, action: String, rng: RandomNumberGenerator) -> String:
	var pool: Array=voices_by_actor.get(folder,{}).get(action,[])
	if pool.is_empty(): return ""
	return pool[rng.randi_range(0,pool.size()-1)]

static func _seconds(wav: PackedByteArray) -> float:
	return 0.0 if wav.size()<44 else (wav.size()-44)/maxf(wav.decode_u32(28),1.0)

## Mixer level for one of these sounds, at most 1, from its loudest moment.
func voice_gain(path: String) -> float:
	if not _sounds.has(path): return 1.0
	if not _gains.has(path):
		var limit:=0.0
		for kind: String in LOUDEST:
			if path.get_file().begins_with(kind) or path.contains("/"+kind+"/"): limit=LOUDEST[kind]
		var level:=1.0
		var stream:=ELAudio.sound(self,path)
		if stream!=null and stream.format==AudioStreamWAV.FORMAT_16_BITS:
			var step:=8*(2 if stream.stereo else 1)
			var window:=maxi(1,int(stream.mix_rate*(2 if stream.stereo else 1)*0.3/step))
			var recent:=PackedFloat32Array()
			var sum:=0.0
			var top:=0.0
			for i in range(0,int(stream.data.size()/2.0),step):
				var value:=stream.data.decode_s16(i*2)/32768.0
				recent.append(value*value)
				sum+=value*value
				if recent.size()>window: sum-=recent[recent.size()-1-window]
				top=maxf(top,sum/window)
			level=minf(1.0,db_to_linear(limit-linear_to_db(sqrt(maxf(top,1e-9)))))
		# The second game's mixer raises a level to the power 5/3.
		_gains[path]=pow(level,0.6) if id=="el2" else level
	return _gains[path]

func step_path(folder: String, ground: String, rng: RandomNumberGenerator) -> String:
	return voice_path(folder,"step/"+(ground if ground in GROUNDS else "grass"),rng)

## Whether an "@allods/" path has a sound behind it.
func has_sound(path: String) -> bool:
	return _sounds.has(path)

func read(archive: String, path: String) -> PackedByteArray:
	if archive=="sfx" and _sounds.has(path):
		var pair: Array=_sounds[path]
		return pair[0].read(pair[1])
	return super.read(archive,path)
