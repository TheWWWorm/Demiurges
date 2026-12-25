extends SceneTree
const Runes = preload("res://src/allods/runes.gd")
## Launch with mounted E1 / E2 profiles. Set EI_REFERENCE or use the in-game
## folder picker. Pass -- --with-lia to require both games.
var checks:=0
var failures:=0
var p: ELAllodsProfile
var extra:=false

## An error inside a check ends that check without a word.
class Errors extends Logger:
	var found:=0
	func _log_error(_function: String, _file: String, _line: int, _code: String, _rationale: String, _notify: bool, type: int, _traces: Array[ScriptBacktrace]) -> void:
		if type==ERROR_TYPE_SCRIPT: found+=1
var errors:=Errors.new()

func want(label: String, got: Variant, expected: Variant=true) -> void:
	checks+=1
	if got!=expected:
		failures+=1
		if failures<40: printerr("FAIL ",label," GOT ",got," WANT ",expected)

## The leader or creature a figure is: "D00-2" is Zak in better armour.
func wearer(actor: String) -> String:
	return actor.get_slice("-",0)

func _initialize() -> void:
	OS.add_logger(errors)
	var roots=JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json"))
	extra=OS.get_cmdline_user_args().has("--with-lia")
	var count:=0
	for game in ["el1","el2"]:
		if roots is not Dictionary or not roots.has(game): continue
		var base:=ELProfile.new()
		if not base.mount(game,roots[game]):
			printerr(base.error)
			quit(2)
			return
		var folders:=ELAllodsProfile.paths(base)
		var wrong:=ELAllodsProfile.new()
		want("no base",wrong.open(base,{"EI":"","LiA":folders.LiA}),false)
		if extra: want("LiA alone",wrong.open(base,{"EI":folders.LiA}),false)
		var fallback:=ELAllodsProfile.new()
		want("valid EI with invalid extra",fallback.open(base,{"EI":folders.EI,"LiA":folders.EI}))
		want("show optional pack issue",not fallback.add_on_error.is_empty())
		want("base books despite invalid extra",fallback.books.size(),12)
		want("no partial LiA cards",not fallback.definitions.has("IL01"))
		# Change only the test profile's in-memory directory, never the game files.
		var directory: Dictionary=fallback.packs.EI.figures.entries
		var leader: String=ELAllodsProfile.Looks.ACTORS.D00.model+".bon"
		directory.erase(leader)
		want("missing hero skeleton",ELAllodsProfile.missing_art(fallback.packs.EI,false),leader)
		var old_counts:=[base.table("CombatSpells").size(),base.table("CombatCreatures").size(),base.table("HeroTemplates").size()]
		for with_lia in ([false,true] if extra else [false]):
			var begin:=checks
			p=ELAllodsProfile.new()
			if not p.open(base,folders,with_lia) or p.lia!=with_lia:
				printerr("Cannot open pack ",p.error," ",p.add_on_error)
				quit(2)
				return
			want("profile isolation",ELCatalog.rule(base,"IC01").is_empty())
			want("base flags",ELCatalog.faction_known(base,"Allods"),false)
			want("base unchanged",[base.table("CombatSpells").size(),base.table("CombatCreatures").size(),base.table("HeroTemplates").size()],old_counts)
			want("cards",ELCatalog.available_cards(p,"Allods").size(),82 if with_lia else 70)
			want("books",p.books.size(),15 if with_lia else 12)
			want("optional formulas",not ELCatalog.rule(p,"IL06+TG").is_empty(),with_lia)
			want("starter slots",p.deck_slots("D00").size(),15 if game=="el1" else 16)
			var road:=p.deck_slots("D01")
			want("two Harpies",road.count("IC13"),2)
			want("two Fire Arrows for Extra Targets",road.count("IS01"),2)
			want("E1 drops the spare Spearfighter",road.count("IC07"),1 if game=="el1" else 2)
			var shell:=p.deck_slots("D07")
			want("one Big Shell",shell.count("IE05"),1)
			want("Armadillo Mother in E2",shell.count("IC16"),int(game=="el2"))
			var workshop:=p.deck_slots("D03")
			want("one Chisel in both editions",workshop.count("IS17"),1)
			want("E2 has room for White Flower",workshop.count("IS18"),int(game=="el2"))
			want("absent or present Kir",not p.choice("D12",5).is_empty(),with_lia)
			for key: String in p.books:
				var choice:=p.choice(key,5)
				want(key+" available",p.matches(choice))
				for i in [0,1]:
					var book:=ELAllodsDuel.new()
					want(key+" opens",book.start(p,3,{"players":[choice,p.choice("D00",5)],"first_side":i}))
					want(key+" side",book.active_side(),i)
					want(key+" complete",book.heroes[0].deck.size(),15 if game=="el1" else 16)
					want(key+" charged",ELSpellCharges.valid(p,book.heroes[0]))
					want(key+" valid search_copy",book.search_copy() is ELAllodsDuel)
					want(key+" portrait",book.heroes[0].title,p.text(ELAllodsProfile.hero_id(key)))
			for preset: Dictionary in ELDuelPresets.shipped(p):
				var host:=ELAllodsDuel.new()
				want(preset.id+" v. Allods",host.start(p,3,{"players":[ELDuelPresets.choice(p,preset),p.choice("D09",8)]}))
			visuals()
			audio()
			if extra==with_lia: locomotion()
			for code: String in p.definitions: cast_matrix(code)
			for code: String in p.versions: cast_matrix(code)
			rune_table()
			rune_numbers()
			rune_sets()
			host_runes()
			rune_copies()
			ready_decks()
			opening_income()
			channel_opening()
			delayed_scores()
			bodies()
			combat()
			late_turns()
			printed_text()
			spells()
			life()
			durations()
			powers()
			if with_lia:
				astral()
				var core:=ELAllodsProfile.new()
				want("opt out of available LiA",core.open(base,folders,false) and not core.lia)
				var out:=ELAllodsDuel.new()
				want("save uses LiA",out.start(p,55,{"players":[p.choice("D00",5),p.choice("D12",5)]}))
				var doc: Dictionary=JSON.parse_string(JSON.stringify({"format":"etherlords-duel","version":1,"state":out.snapshot()},"",true,true))
				var restored:=ELAllodsDuel.new()
				want("no LiA save under EI",not restored.restore(core,doc))
				want("actionable LiA save error",restored.error.contains("Lost in Astral"))
				restored=ELAllodsDuel.new()
				want("load under full installation",restored.restore(p,doc))
				expansion_progress(core)
			research_progress()
			print(game," ", "EI+LiA" if with_lia else "EI"," ",checks-begin," checks · ",p.definitions.size()," casts")
			count+=1
	want("no script errors",errors.found,0)
	print(count," configurations, ",checks," checks, ",failures," failures")
	quit(1 if failures>0 or count==0 else 0)

func visuals() -> void:
	var models: Dictionary={}
	var icons: Dictionary={}
	var catalogue:=ELCombatEffects.load_catalogue(p)
	for code: String in p.definitions:
		var row: Dictionary=p.definitions[code]
		if row.has("model"):
			want(code+" distinct figure",not models.has(row.model))
			models[row.model]=code
		else:
			want(code+" distinct icon",not icons.has(row.skin))
			icons[row.skin]=code
		var effects: Array=ELCombatEffects.Table.card_effects(p,code)
		want(code+" cast effect",not effects.is_empty())
		effects=effects+ELCombatEffects.Table.trigger_effects(p.id,code)
		for action: Array in ELCombatEffects.Table.ability_effects(p.id,code): effects.append(action[0])
		if ELAllodsEffects.ARRIVALS.has(code): effects.append(ELAllodsEffects.ARRIVALS[code])
		for name: String in effects:
			want(code+" mounted "+name,catalogue.has(name.to_lower()))
	want("creature models",models.size(),35 if p.lia else 30)
	want("spell and gear art",icons.size(),47 if p.lia else 40)

# Measure the posed meshes, including held objects and the actor's root
# conversion. An unconverted EI cyclops is several times the size of a hero.
func standing_height(parsed: Dictionary, tracks: Dictionary) -> float:
	var bounds:=AABB()
	for part: String in parsed.figures:
		var pose: Dictionary=tracks[part]
		var basis:=Basis(pose.rotation_keys[0]).scaled(pose.scale_keys[0])
		var transform:=Transform3D(basis,pose.position_keys[0])
		var piece: AABB=transform*parsed.meshes["base/"+part].get_aabb()
		bounds=piece if not bounds.has_volume() else bounds.merge(piece)
	return bounds.size.y

func locomotion() -> void:
	var heights:={}
	var expected_scale:=1.25 if p.id=="el2" else 1.0
	for name: String in p.models:
		var actor: String=p.models[name]
		var files:=ELModel.read_resources(p,name)
		var parsed:=ELModel.parse_resources(name,files)
		want(name+" parsed",not parsed.has("error") and not parsed.meshes.is_empty())
		if parsed.has("error"): continue
		var pose: Dictionary=parsed.animations.decode("cidle",parsed.links)
		var height:=standing_height(parsed,pose)
		for anchor: String in ["numbers","cast","soul"]:
			want(name+" "+anchor,pose.has(anchor) and pose[anchor].position_keys[0].y>0.15)
		if actor=="IC30":
			var run: Dictionary=parsed.animations.decode("crun",parsed.links)
			var centred:=true
			for point: Vector3 in run.hp.position_keys:
				if absf(point.z-pose.hp.position_keys[0].z)>0.14: centred=false
			want("running Hyena stays over the ring",centred)
		heights[actor]=height
		# People without a name stand on the campaign's maps and never fight.
		if actor.begins_with("V"): continue
		blows(actor,parsed)
		if not p.definitions.has(actor):
			want(name+" leader scale",p.tables.HeroTemplates[wearer(actor)].FigureScale,expected_scale)
			want(name+" leader fits the field",height>=1.56 and height<=2.50)
			continue
		var data: Dictionary=p.tables.CombatCreatures[actor]
		var scale: float=data.Scale
		want(name+" edition scale",scale,expected_scale)
		want(name+" contact",data.AtRange>=1.05 and data.AtRange<=2.50)
		want(name+" fits the field",height>=0.21 and height<=2.95)
		for clip: String in ["crun","cwalk"]:
			var entry: Dictionary=parsed.timing.get(clip,{})
			var speed: float=entry.get("speed",0.0)*scale
			want(name+" "+clip+" timing",speed>=0.79 and speed<=3.52)
			want(name+" "+clip+" code",int(entry.get("code",-1)),ELMeleePlayback.RUN_CODE if clip=="crun" else ELMeleePlayback.WALK_CODE)
	want("archer taller than the hyena",heights.IC09>heights.IC30)
	want("orc beside a human",heights.IC11/heights.D02>=0.85 and heights.IC11/heights.D02<=1.12)
	want("cyclops taller than Kharad",heights.IC26>heights.D06)

## How far forward the posed meshes reach on a host frame, held weapon included.
func forward_tip(parsed: Dictionary, tracks: Dictionary, record: Dictionary, frame: int) -> Vector2:
	var key:=float(record.key_start)+frame*float(record.key_rate)
	var tip:=Vector2(-INF,0.0)
	for part: String in parsed.figures:
		var pose: Dictionary=tracks[part]
		var turn: Quaternion=pose.rotation_keys[clampi(roundi(key),0,pose.rotation_keys.size()-1)]
		var at: Vector3=pose.position_keys[clampi(roundi(key),0,pose.position_keys.size()-1)]
		var transform:=Transform3D(Basis(turn).scaled(pose.scale_keys[0]),at)
		var points: PackedVector3Array=parsed.meshes["base/"+part].surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for point: Vector3 in transform*points:
			if point.z>tip.x: tip=Vector2(point.z,point.y)
	return tip

## Each blow lands on the ADB hit key of a clip made for the held weapon,
## within the time and the distance of the host's own attacks.
func blows(actor: String, parsed: Dictionary) -> void:
	var look: Dictionary=ELAllodsProfile.Looks.ACTORS[actor]
	var adb: PackedByteArray=p.packs[ELAllodsModels.folder(actor)].database.read(look.model+".adb")
	var authored: Dictionary=ELModel.animation_table(adb)[look.clips.uattack]
	var cue: int=ELAllodsModels.sound_frames(adb)[look.clips.uattack]
	var swing: Dictionary=parsed.timing.uattack
	want(actor+" blow on the ADB hit key",absf(swing.key_start+swing.impact*swing.key_rate-authored.impact)<=0.75)
	want(actor+" blow within its clip",swing.impact>0 and swing.impact<swing.frames)
	want(actor+" swing length",swing.frames>=20 and swing.frames<=96)
	want(actor+" authored cadence",swing.key_rate/ELAllodsModels.KEY_RATE>=0.65 and swing.key_rate/ELAllodsModels.KEY_RATE<=1.65)
	want(actor+" voice before the end",swing.sound>0 and swing.sound<=swing.frames)
	if cue>0: want(actor+" voice on the ADB sound key",absf(swing.key_start+swing.sound*swing.key_rate-cue)<=0.75)
	# The bow clips of the human and orc rigs belong to a bow.
	if look.model in ["unhuma","unhufe","unorma","unorfe"]:
		want(actor+" clip for its weapon",look.clips.uattack in ["uattack01","uattack02","uattack03"],actor=="D04")
	want(actor+" death lasts",parsed.timing.udeath.frames>=ELAllodsModels.DEATH_FRAMES and parsed.animations.has("udeath"))
	if actor=="IC03":
		var fall: PackedVector3Array=parsed.animations.decode("udeath",parsed.links).hp.position_keys
		want("the Curse falls",fall[0].y>1.2 and fall[-1].y<0.6)
	want(actor+" hit reaction",parsed.timing.uhit.frames>=10 and parsed.timing.uhit.frames<=60)
	if actor!=wearer(actor): want(actor+" moves and strikes as "+wearer(actor),look.clips,ELAllodsProfile.Looks.ACTORS[wearer(actor)].clips)
	var classes: Array=ELAllodsProfile.COMBAT[wearer(actor)]
	want(actor+" blood",ELCombatBlood.MATERIALS.has(classes[2]))
	for skin: String in ["Body","Metal","Stone",classes[1]]:
		want(actor+" strikes "+skin,ELAudio.sound(p,"HitTable/%s/%s/hit.wav"%[classes[0],skin])!=null)
	want(actor+" is struck",ELAudio.sound(p,"HitTable/Sword/%s/hit.wav"%classes[1])!=null)
	if p.packs[ELAllodsModels.folder(actor)].has("sfx"):
		var voices: Dictionary=p.voices_by_actor.get("island_"+wearer(actor).to_lower(),{})
		want(actor+" attack voice",voices.has("attack"))
		want(actor+" death voice",voices.has("death"))
		# The stone bodies and the Shadow are mute when struck in EI too.
		want(actor+" hit voice",voices.has("hit"),actor not in ["IC17","IC19","IC24"])
		for action: String in voices:
			var level:=p.voice_gain(voices[action][0])
			want(actor+" "+action+" level",level>0.01 and level<=1.0)
	if not ELAllodsProfile.REACH.has(actor): return
	# The Shadow's arm is a vertex morph, absent from the base mesh.
	if ELAllodsModels.STRIKE.has(actor) and actor!="IC24":
		var tip:=forward_tip(parsed,parsed.animations.decode("uattack",parsed.links),swing,swing.impact)
		want(actor+" measured strike",tip.distance_to(ELAllodsModels.STRIKE[actor])<=0.3)
	if ELAllodsModels.STRIKE.has(actor):
		for distance: float in [ELAllodsProfile.REACH[actor],1.5,2.0]:
			var step:=ELAllodsModels.lunge(actor,distance,0.9)
			var gap: float=distance-ELAllodsModels.STRIKE[actor].x-step.z
			want(actor+" touches at "+str(distance),gap<=0.7)
		want(actor+" own contact",absf(ELAllodsProfile.REACH[actor]-ELAllodsModels.STRIKE[actor].x)<=0.75)

func audio() -> void:
	var quiet:=ELAllodsProfile.new()
	for pack: String in p.packs:
		quiet.packs[pack]=p.packs[pack].duplicate()
		quiet.packs[pack].erase("sfx")
	for actor: String in ELAllodsProfile.Looks.ACTORS:
		var optional:=actor.begins_with("IL") or actor in ["D12","D13","D14"]
		if optional and not p.lia: continue
		want(actor+" no sound pack",quiet._voices(actor),"")
	var rng:=RandomNumberGenerator.new()
	rng.seed=20035
	for folder: String in p.voices_by_actor:
		for action: String in p.voices_by_actor[folder]:
			var path:=p.voice_path(folder,action,rng)
			want(path+" indexed",path.begins_with("@allods/"))
			want(path+" RIFF",p.read("sfx",path).slice(0,4).get_string_from_ascii(),"RIFF")
	want("silent fallback",quiet.voice_path("island_ic01","hit",rng),"")

## `runes` for both sides instead of the book's own.
func fresh(book:="D00", runes: Variant=null) -> ELAllodsDuel:
	var d:=ELAllodsDuel.new()
	var start:=d.start(p,123,{"players":[p.choice(book,5,[],runes),p.choice(book,5,[],runes)],"card_ids":true})
	if not start: push_error(d.error)
	for h: Dictionary in d.heroes:
		while h.hand.size()>0: d._take_card(h.id,0)
		h.mana=60
	return d

## The same empty table against one of the original factions' own books.
func mixed(preset: String, original_side := 1) -> ELAllodsDuel:
	var chosen: Dictionary=ELDuelPresets.shipped(p).filter(func(r: Dictionary):return r.id==preset)[0]
	var players: Array=[p.choice("D01",5),ELDuelPresets.choice(p,chosen)]
	if original_side==0: players.reverse()
	var d:=ELAllodsDuel.new()
	want("mixed duel "+preset,d.start(p,123,{"players":players}))
	for h: Dictionary in d.heroes:
		while h.hand.size()>0: d._take_card(h.id,0)
		h.mana=60
	return d

func spawn(d: ELAllodsDuel, side: int, code: String, sick := false) -> int:
	var id:=d.next_id
	d._summon(side,code)
	if d.creatures.has(id): d.creatures[id].sick=sick
	return id

## What a cast command says for this version of a card.
func power_of(code: String) -> int:
	return ELAllodsDuel.RUNE_STEP*Runes.number(Runes.set_of(code))

func play(d: ELAllodsDuel, code: String, target := -1, pick := -1, required := true) -> bool:
	var side:=d.active_side()
	d._give_card(side,code)
	var ok:=d.cast(d.heroes[side].hand.size()-1,target,pick,power_of(code))
	if required: want(code+" play "+d.error,ok)
	return ok

## What a cast did to the table, without the ether it cost or the mark of the rune.
func outcome(d: ELAllodsDuel) -> Array:
	var figures: Array=[]
	for id: int in d.creatures:
		var c: Dictionary=d.creatures[id].duplicate(true)
		c.erase("rune")
		for e: Dictionary in c.enchantments:
			if e.get("rune","") in ["TG","AR","EN"]: e.erase("rune")
		figures.append([id,str(c),d.cannot_rise(id)])
	return [figures,d.heroes.map(func(h: Dictionary) -> Array:return [h.health,h.hand,h.get("claw_save"),h.get("claw"),h.get("look_again"),h.grave,h.enchantments.map(func(e: Dictionary) -> String:return e.card+str(e.get("rune","")))])]

## The ready decks and those of the random button: payable, with several runes on
## some cards, and nothing in them that would never be cast.
func ready_decks() -> void:
	var several:=0
	for preset: Dictionary in p.presets():
		want(preset.id+" is a legal deck",ELDuelCosts.errors(p,preset),[])
		var stones:=ELAllodsProfile.stones(preset.artifacts).size()
		# The starter teaches them with two (rune_copies).
		if preset.id!="allods:D00":
			want("%s has 5 to 10 runes, not %d"%[preset.id,stones],stones>=5 and stones<=10)
			want(preset.id+" has a card with several",preset.artifacts.any(func(code: String) -> bool: return Runes.kinds(code).size()>1))
		for code: String in preset.artifacts: want(code+" of "+preset.id+" can be paid for",int(p.table("CombatSpells")[code].Cost)<=9)
	if p.id!="el2": return
	var random:=RandomNumberGenerator.new()
	random.seed=5
	for n in 60:
		var preset:=ELRandomDeck.make(p,1+n%13,"",random,[ELAllodsProfile.COLOR] as Array[String])
		want("random deck %d is legal"%n,ELDuelCosts.errors(p,preset),[])
		var stones:=ELAllodsProfile.stones(preset.artifacts).size()
		want("random deck %d has 5 to 14 runes, not %d"%[n,stones],stones>=5 and stones<=14)
		if preset.artifacts.any(func(code: String) -> bool: return Runes.kinds(code).size()>1): several+=1
	want("most random decks stack some",several>30)
	print("   random decks with several runes on a card: %d of 60"%several)
	var preset: Dictionary=p.presets()[0].duplicate(true)
	preset.artifacts.assign(["IS01+EF+EF","IS01+TG+DU"])
	want("what no card can carry is named",ELDuelCosts.errors(p,preset),["artifact:IS01+TG+DU"])
	preset.artifacts.assign(["IS01+EF","IS01+EF+EF","IS01+TG"])
	want("and a version without a card",ELDuelCosts.errors(p,preset),["rune:IS01+TG"])
	preset.artifacts.assign(["IC07+EF+EF+EF+EF+EF+EF+EF+EF","IC07+EF+EF+EF+EF+EF+EF+EF+EF","IC07+EF+EF+EF+EF+EF+EF+EF+EF","IC07+EF"])
	want("and too many runes",ELDuelCosts.errors(p,preset),["artifacts"])

## A rune belongs to one card: of three Fireworks with two runes exactly two are
## enhanced in every round through the book, wherever the cards have been.
func rune_copies() -> void:
	want("the starter carries two runes, on two spells",[p.books.D00.recipes,ELAllodsProfile.fitting(p.books.D00.recipes,p.deck_slots("D00")).size()],[["IS01+EF","IS02+AR"],2])
	var d:=fresh("D00",["IS01+EF+TG","IS02+AR","IS02+DU","IC07+EN","IC30+RA","IC01+RA"])
	var runes:=["IC01+RA","IC07+EN","IC30+RA","IS01+EF+TG","IS02+AR","IS02+DU"]
	for h: Dictionary in d.heroes: h.drawn.clear()
	for turn in 2:
		var got: Array=[]
		for i in d.heroes[0].deck.size(): d._draw(0)
		for i in d.heroes[0].hand.size():
			var rune:=d.rune_at(0,i)
			if rune.is_empty(): continue
			got.append(rune)
			want("on a card of its spell",d.heroes[0].hand[i],ELAllodsProfile.base(rune))
		got.sort()
		want("each rune once in round %d"%(turn+1),got,runes)
		want("the other copies have none",[d.heroes[0].hand.count("IS02")-got.filter(func(code: String) -> bool: return Runes.base(code)=="IS02").size(),d.heroes[0].hand.count("IC07")-got.count("IC07+EN")],[1,3])
		while not d.heroes[0].hand.is_empty(): d._take_card(0,0)
	d=fresh()
	d._give_card(0,"IS01+EF")
	d._give_card(0,"IS01")
	var goblin:=spawn(d,1,"IC26")
	var codes:=func(index: int) -> Array: return d.island_commands(index).map(func(x: Dictionary) -> String:return x.card)
	want("only the card with the rune is enhanced",[codes.call(0),codes.call(1)],[["IS01","IS01+EF"],["IS01"]])
	want("and only it asks",[ELAllodsChoices.needed(d,0),ELAllodsChoices.needed(d,1)],[true,false])
	want("the usual copy refuses the enhanced cast",d.cast(1,goblin,-1,power_of("IS01+EF")),false)
	d.heroes[0].mana=2
	want("it asks with too little ether",ELAllodsChoices.needed(d,0))
	want("and says what is missing",d.version_error(0,"IS01+EF").is_empty(),false)
	want("nor can it be cast",d.cast(0,goblin,-1,power_of("IS01+EF")),false)
	want("the card is still there",d.heroes[0].hand,["IS01","IS01"])
	d.heroes[0].mana=3
	var document: Dictionary=JSON.parse_string(JSON.stringify({"format":"etherlords-duel","version":1,"state":d.snapshot()},"",true,true))
	var again:=ELAllodsDuel.new()
	want("a save keeps it "+again.error,again.restore(p,document))
	want("on the same card",[again.rune_at(0,0),again.rune_at(0,1)],["IS01+EF",""])
	want("the enhanced cast",d.cast(0,goblin,-1,power_of("IS01+EF")))
	want("deals four",[d.creatures[goblin].damage,d.heroes[0].mana,d.rune_at(0,0)],[4,0,""])
	# An enhanced enchantment returned to the hand keeps its rune.
	d=fresh()
	goblin=spawn(d,1,"IC26")
	play(d,"IE10+DU",goblin)
	var id: int=d.creatures[goblin].enchantments[0].id
	play(d,"IS19",goblin,id)
	want("a removed enhanced spell is one card",d.creatures[goblin].enchantments.size(),0)
	# The computer pays for the rune where only that kills.
	d=fresh()
	d.heroes[0].mana=3
	d.heroes[1].health=1
	var guard:=spawn(d,1,"IC26")
	d.creatures[guard].damage=3
	d._give_card(0,"IS01+EF")
	ELCombatSearch.forget(d)
	var choice:=ELCombatSearch.think(d)
	want("the computer uses the rune",[choice.get("card"),choice.get("power")],["IS01",power_of("IS01+EF")])

## Every card and every version of it on one table: castable, paid for, the same
## in a branch of the computer, in a save and in the event log.
func cast_matrix(code: String) -> void:
	# Sets have a table of their own (set_cast).
	if Runes.kinds(code).size()>1: return
	var d:=fresh()
	var base:=ELAllodsProfile.base(code)
	var rune:=Runes.kind(code)
	var rule:=ELCatalog.rule(p,code)
	want(code+" rule",not rule.is_empty())
	var first:=spawn(d,0,"IC26" if code in ["IS03+EF","IS05+EF"] else "IC07")
	var second:=spawn(d,0,"IC02")
	# Four damage instead of two shows on a big body only.
	var target:=spawn(d,1,"IC26" if rune=="IREF" or base=="IS04" else "IC07")
	var other:=spawn(d,1,"IC07" if base=="IS02" else ("IC07" if base=="IS04" else "IC14"))
	var third:=spawn(d,0,"IC01")
	for h: Dictionary in d.heroes: h.grave=["IC01","IC08","IC03","IC21"]
	d.heroes[0].health-=8
	d.heroes[1].health-=8
	d.creatures[second].resting=true
	d.creatures[third].resting=true
	if base=="IS15":
		d.creatures[target].resting=true
		d.creatures[other].resting=true
	for id: int in [first,third]: d._enchant("IE09",1,id,ELCatalog.rule(p,"IE09"))
	if not d.phase_allows(base):
		d.toggle_attack(first)
		d.end_phase()
	var side:=d.active_side()
	d._give_card(side,code)
	var h: Dictionary=d.heroes[side]
	var before_mana: int=h.mana
	var actions:=d.island_commands(0).filter(func(x: Dictionary):return x.card==code)
	want(code+" has valid options "+d.version_error(0,code),not actions.is_empty())
	if actions.is_empty(): return
	want(code+" castable",d.can_cast_from_hand(0))
	if base!=code:
		# The same card on the same table, without and with its rune.
		var usual:=d.search_copy()
		var plain: Array=usual.island_commands(0).filter(func(x: Dictionary):return x.card==base)
		want(code+" leaves the usual version",not plain.is_empty())
		if not plain.is_empty():
			var enhanced:=d.search_copy()
			want(code+" usual cast",ELCombatSearch.apply(usual,plain[0]) and ELCombatSearch.apply(enhanced,actions[0]))
			want(code+" does more than the usual version",outcome(enhanced)!=outcome(usual) or code in WITHOUT_TRACE)
	var copy:=d.search_copy()
	want(code+" try",ELCombatSearch.apply(copy,actions[0]))
	want(code+" commit "+str(actions[0]),ELCombatSearch.apply(d,actions[0]))
	want(code+" payment",before_mana-h.mana,d.printed(code))
	want(code+" branch fidelity",hash([d.creatures,d.heroes,d.rng_state]),hash([copy.creatures,copy.heroes,copy.rng_state]))
	want(code+" action recorded",d.accepted.back().kind,"cast")
	want(code+" charged",ELSpellCharges.valid(p,h))
	want(code+" only cards on the table",d.creatures.values().any(func(c: Dictionary):return Runes.is_version(c.card) or c.enchantments.any(func(e: Dictionary):return Runes.is_version(e.card))),false)
	var restore:=ELAllodsDuel.new()
	var document: Dictionary=JSON.parse_string(JSON.stringify({"format":"etherlords-duel","version":1,"state":d.snapshot()},"",true,true))
	want(code+" save",restore.restore(p,document))
	if not restore.error.is_empty(): printerr(code," ",restore.error)
	else:
		want(code+" save state",JSON.stringify(d.snapshot()).hash(),JSON.stringify(restore.snapshot()).hash())
	if d.is_summon(base):
		want(code+" summoned",d.creatures.values().any(func(c: Dictionary):return c.card==base and c.owner==side))
	if not Runes.Data.CARDS.has(base): return
	if p.definitions[base].type=="Enchantment":
		var holder: int=side if rule.get("self",false) else (1-side if rule.get("opponent",false) else actions[0].target)
		if holder>=0: want(code+" equipped",d._enchantment_count(holder,base),1)
	if d.entry(base).get("target")=="enemy" and not d.is_summon(base):
		want(code+" never self",d.valid_targets(base).has(first),false)
	if d.entry(base).get("target")=="ally": want(code+" never on foe",d.valid_targets(base).has(target),false)

## Versions whose difference shows only later or on others: rune_growth and
## rune_terms look at those.
const WITHOUT_TRACE := ["IC05+AR","IC15+AR","IC20+TG","IC20+AR","IS02+EF","IL08+EF"]

## Every pair of a card and a rune: fits with a text and a price of its own, or
## is refused with a reason that holds.
func rune_table() -> void:
	for card: String in p.definitions:
		var fitting: Array=[]
		var spoken: Array=[p.card_description(card)]
		for rune: String in Runes.KINDS:
			var why:=Runes.refusal(p,card,rune)
			var code:=Runes.make(card,rune)
			want(code+" row or reason",p.fits(card,rune),why.is_empty())
			if not why.is_empty():
				want(code+" reason in Russian",ELAllodsText.WORDS.has(why))
				refused(card,rune)
				continue
			fitting.append(rune)
			var said:=p.card_description(code)
			want(code+" says something of its own",spoken.has(said),false)
			spoken.append(said)
			want(code+" costs otherwise",d_cost(code)!=d_cost(card))
			want(code+" is an improvement of one card",[p.card_icon(code),p.versions[code].base],[p.card_icon(card),card])
		want(card+" takes at least two runes",fitting.size()>=2)
		if fitting.has("IRTG") and fitting.has("IRAR"): want(card+" area costs more than a target",d_cost(card+"+AR")>d_cost(card+"+TG"))
	for card: String in p.table("CombatSpells"):
		if card.contains(Runes.MARK) or p.definitions.has(card) or not p.fits(card,"IRTG"): continue
		want(card+" area costs more than a target",d_cost(card+"+AR")>d_cost(card+"+TG"))

func d_cost(code: String) -> int:
	return int(p.table("CombatSpells")[code].Cost)

## The refusals, against what the card is.
func refused(card: String, rune: String) -> void:
	var row: Dictionary=Runes.Data.CARDS[card]
	var english: String=row.text
	match rune:
		"IRRA": want(card+" is no creature or has haste",row.type!="Creature" or english.contains("Haste"))
		"IREN": want(card+" has a price",row.cost,0)
		"IREF":
			want(card+" is no creature",row.type!="Creature")
			var digits:=RegEx.create_from_string("\\d").search(english)
			# Not a strength of the effect: who may be frozen or how long.
			want(card+" has no number: "+english,digits==null)
		"IRFI": want(card+" spares its own: "+english,english.contains("including yours") or english.contains("both sides"),false)
		"IRDU":
			var ends:=["this turn","until","next attack","at the end"].any(func(words: String) -> bool:return english.contains(words))
			want(card+" has nothing that ends: "+english,ends,false)
		"IRTG","IRAR":
			var one: bool=["one enemy creature","an enemy creature","one ally","an ally"].any(func(words: String) -> bool:return english.contains(words)) and row.type!="Enchantment"
			want(card+" names no single creature: "+english,one,false)

## A table with three big creatures on each side; the caster's rest where the
## card needs that.
func crowd(card: String, many := 3) -> ELAllodsDuel:
	var d:=fresh()
	for side in 2:
		for i in many:
			var id:=spawn(d,side,"IC26")
			if card=="IS02": d.creatures[id].power=2
			if card=="IS15" or (card=="IS06" and side==0): d.creatures[id].resting=true
			if card in ["IS18","IS19"]: enchanted(d,"IE09",1-side,id)
	for h: Dictionary in d.heroes:
		h.grave=["IC01","IC01","IC01","IC01"]
		h.health=8
	return d

## Casts the version on the first creature of the side it is for, or as it asks.
func cast_first(d: ELAllodsDuel, code: String) -> void:
	var side:=d.active_side()
	d._give_card(side,code)
	var i: int=d.heroes[side].hand.size()-1
	var moves:=d.island_commands(i).filter(func(m: Dictionary) -> bool:return m.card==code)
	want(code+" can be cast "+d.version_error(i,code),not moves.is_empty())
	if not moves.is_empty(): want(code+" cast "+d.error,d.cast(i,moves[0].target,moves[0].grave,moves[0].power))

## What every version does, counted on the table: how many creatures one more
## target and the area reach, and the numbers its text names.
func rune_numbers() -> void:
	for card: String in p.definitions:
		var row: Dictionary=Runes.Data.CARDS[card]
		var creature: bool=row.type=="Creature"
		if p.fits(card,"IREN"):
			var d:=crowd(card)
			if not d.phase_allows(card):
				d.toggle_attack(2)
				d.end_phase()
			var side:=d.active_side()
			for h: Dictionary in d.heroes:
				h.health=20
				h.maximum=40
			d.heroes[side].mana=60
			var plain:=d.search_copy()
			var weak:=d.search_copy()
			cast_first(d,card+"+EN")
			cast_first(plain,card)
			want(card+" economy in ether",d.heroes[side].mana-plain.heroes[side].mana,Runes.saving(row.cost))
			want(card+" economy in health",plain.heroes[side].health-d.heroes[side].health,Runes.toll(row.cost))
			weak.heroes[side].health=Runes.toll(row.cost)
			weak._give_card(side,card+"+EN")
			var i: int=weak.heroes[side].hand.size()-1
			want(card+" economy never kills",[weak.version_error(i,card+"+EN"),weak.cast(i,2,-1,power_of(card+"+EN"))],["Your hero is too weak to pay with health.",false])
		if creature:
			var body: Dictionary=p.table("CombatCreatures")[card]
			var d:=fresh()
			cast_first(d,card+"+EF")
			var grown: Dictionary=d.creatures[2]
			var by:=2 if card=="IC11" else 0
			want(card+" arrives larger",[grown.power,grown.toughness],[int(body.Power)+Runes.size(row.cost)+by,int(body.Toughness)+Runes.size(row.cost)+by])
			var reader:=ELAllodsPanel.new()
			var panel: Dictionary=reader.read_card(p,card+"+EF")
			reader.free()
			want(card+" shows it",panel.stats,Vector2i(int(body.Power)+Runes.size(row.cost),int(body.Toughness)+Runes.size(row.cost)))
			if p.fits(card,"IRRA"):
				d=fresh()
				cast_first(d,card)
				want(card+" is new on the field",d.can_attack(2),false)
				d=fresh()
				cast_first(d,card+"+RA")
				if card=="IC17": enchanted(d,"IE01",0,2)
				want(card+" attacks at once",d.can_attack(2))
				want(card+" says so",ELAllodsSymbols.creature_row(d,2,d.creatures[2],[]).has(ELAllodsSymbols.READY))
		for rune: String in ["IRTG","IRAR"]:
			if not p.fits(card,rune) or row.get("target")=="grave" or card=="IC20" or Runes.WIDER.has(card): continue
			# The same creatures, before and after.
			var d:=crowd(card)
			if not d.phase_allows(card):
				d.toggle_attack(2)
				d.end_phase()
			var before:={}
			for id: int in range(2,8): before[id]=str(d.creatures[id]) if d.creatures.has(id) else ""
			var owes: int=d.heroes[1].health
			cast_first(d,Runes.make(card,rune))
			var side:=1 if row.get("target")!="ally" else 0
			var touched:=range(2,8).filter(func(id: int) -> bool:return before[id]!=(str(d.creatures[id]) if d.creatures.has(id) else ""))
			var wanted:=2 if rune=="IRTG" else 3
			if card=="IS13": want(card+rune+" hits the hero",owes-d.heroes[1].health,mini(8,8*wanted))
			elif card=="IS04":
				var blows:=range(5,8).map(func(id: int) -> int:return d.creatures[id].damage)
				blows.sort()
				want(card+rune+" full blows",blows,[1,3,3] if rune=="IRTG" else [3,3,3])
			else: want(card+rune+" reaches",[touched.size(),touched.all(func(id: int) -> bool:return card=="IS19" or (id>=5)==(side==1))],[wanted,true])
	rune_growth()
	rune_terms()

## The first damage each creature takes as these attack unguarded.
func hits(d: ELAllodsDuel, attackers: Array) -> Dictionary:
	var seen:={}
	var note:=func(data: Dictionary) -> void:
		if data.get("kind")=="damage" and int(data.target)>=2 and not seen.has(int(data.target)): seen[int(data.target)]=int(data.amount)
	d.event.connect(note)
	fight(d,attackers,[])
	d.event.disconnect(note)
	return seen

func rune_growth() -> void:
	var hit:=func(code: String, body: String, attackers:=0) -> int:
		var d:=fresh()
		var foe:=spawn(d,1,body)
		if attackers:
			d=fresh()
			foe=spawn(d,0,body)
			d.toggle_attack(foe)
			d.end_phase()
		if code.begins_with("IS19"): enchanted(d,"IE02",1,foe)
		if code.begins_with("IS19"): d.creatures[foe].enchantments[0].absorbed=d.turn_serial
		if code.begins_with("IS19"): d.creatures[foe].enchantments[0].soaked=1
		cast_first(d,code)
		return d.creatures[foe].damage if d.creatures.has(foe) else -1
	for row: Array in [["IS01",1,4],["IS03",2,4],["IS04",3,5],["IS12",4,6],["IL06",3,4],["IS19",1,3]]:
		if p.definitions.has(row[0]): want(row[0]+" damage",[hit.call(row[0],"IC26"),hit.call(row[0]+"+EF","IC26")],[row[1],row[2]])
	want("IS05 damage",[hit.call("IS05","IC26",1),hit.call("IS05+EF","IC26",1)],[2,4])
	for row: Array in [["IS08",4,7],["IS18",2,5],["IL09",3,6]]:
		if not p.definitions.has(row[0]): continue
		for i in 2:
			var d:=fresh()
			enchanted(d,"IE09",1,spawn(d,0,"IC26"))
			d.heroes[0].health=5
			d.heroes[0].grave=["IC01"]
			cast_first(d,row[0]+["","+EF"][i])
			want(row[0]+" heals",d.heroes[0].health-5,row[1+i])
	# Cards drawn, whatever they are.
	for row: Array in [["IS11",1,2],["IS14",2,3],["IS17",1,2],["IS20",1,2],["IE17",1,2],["IL10",1,2]]:
		if not p.definitions.has(row[0]): continue
		for i in 2:
			var d:=fresh("D03")
			spawn(d,0,"IC26")
			d.heroes[0].drawn.clear()
			d.heroes[0].grave=["IC01"]
			enchanted(d,"IE14",1,1)
			cast_first(d,row[0]+["","+EF"][i])
			want(row[0]+" draws",d.heroes[0].hand.size(),row[1+i])
			if row[0]=="IS17" and i==1 and p.id=="el2": want("gear, two of it",d.heroes[0].hand.all(func(card: String) -> bool:return Runes.Data.CARDS[card].get("gear",false)))
	var d:=fresh()
	var x:=spawn(d,1,"IC26")
	want("Fireworks in vain",d.valid_targets("IS02").has(x),false)
	d.creatures[x].base_power=4
	d.creatures[x].power=4
	want("Fireworks with Extra Effect",[d.valid_targets("IS02"),d.valid_targets("IS02+EF")],[[],[x]])
	# Strength an enchantment gives.
	for row: Array in [["IE01",[8,9],[8,11]],["IE03",[11,9],[13,10]],["IE04",[8,8],[8,9]],["IE06",[9,7],[11,7]],["IE07",[11,7],[13,7]],["IE09",[6,7],[4,7]],["IL12",[10,7],[12,7]]]:
		if not p.definitions.has(row[0]): continue
		for i in 2:
			d=fresh()
			x=spawn(d,1 if row[0]=="IE09" else 0,"IC26")
			cast_first(d,row[0]+["","+EF"][i])
			want(row[0]+" strength",[d.creatures[x].power,d.creatures[x].toughness],row[1+i])
	for i in 2:
		var mark: String=["","+EF"][i]
		d=fresh()
		x=spawn(d,0,"IC26")
		cast_first(d,"IE02"+mark)
		d._damage(x,3)
		want("hide absorbs"+mark,d.creatures[x].damage,2-i)
		d._damage(x,1)
		want("and is spent"+mark,d.creatures[x].damage,3-i)
		var saved: Dictionary=JSON.parse_string(JSON.stringify({"format":"etherlords-duel","version":1,"state":d.snapshot()},"",true,true))
		want("a spent hide is saved"+mark,ELAllodsDuel.new().restore(p,saved))
		# Lightning on the wounded blocker's hero.
		d=fresh()
		x=spawn(d,0,"IC07")
		var guard:=spawn(d,1,"IC26")
		cast_first(d,"IE03"+mark)
		var life: int=d.heroes[1].health
		fight(d,[x],[[guard,x]])
		want("Lethal Lightning"+mark,life-d.heroes[1].health,3+2*i)
		d=fresh()
		x=spawn(d,0,"IC01")
		guard=spawn(d,1,"IC26")
		d.heroes[1].health-=6
		enchanted(d,"IE04",1,guard)
		if i: d.creatures[guard].enchantments[-1].rune="EF"
		life=d.heroes[1].health
		fight(d,[x],[[guard,x]])
		want("Helm"+mark,d.heroes[1].health-life,2+2*i)
		d=fresh()
		x=spawn(d,0,"IC26")
		guard=spawn(d,1,"IC07")
		enchanted(d,"IE08",1,guard)
		if i: d.creatures[guard].enchantments[-1].rune="EF"
		d.toggle_attack(x)
		d.end_phase()
		want("Crossbow shot",d.use_ability(guard,"island_bow",x))
		want("Crossbow"+mark,d.creatures[x].damage,2+2*i)
		d=fresh()
		x=spawn(d,0,"IC01")
		guard=spawn(d,1,"IC26")
		enchanted(d,"IE13",1,guard)
		if i: d.creatures[guard].enchantments[-1].rune="EF"
		d.toggle_attack(x)
		d.end_phase()
		d.assign_block(guard,x)
		want("Eagle sight"+mark,d.creatures[guard].power,9+2*i)
		d=fresh()
		x=spawn(d,0,"IC26")
		enchanted(d,"IE14",1,1)
		if i: d.heroes[1].enchantments[-1].rune="EF"
		want("Barrier"+mark,hits(d,[x]),{x:1+i})
		d=fresh()
		x=spawn(d,1,"IC26")
		cast_first(d,"IE15"+mark)
		d.end_phase()
		d.end_phase()
		want("Fire Wall"+mark,d.creatures[x].damage,1+i)
		d=fresh()
		x=spawn(d,0,"IC26")
		cast_first(d,"IE16"+mark)
		var left: int=d.heroes[0].mana
		d._destroy(x)
		want("Regeneration"+mark,[d.creatures.has(x),left-d.heroes[0].mana],[true,2-i])
		d=fresh()
		cast_first(d,"IS16"+mark)
		want("Claw"+mark,[d.cost("IC26"),d.cost("IC27"),d.cost("IC01")],[4-2*i,5-2*i,1])
		cast_first(d,"IC26")
		want("one spell only"+mark,d.cost("IC27"),8)
		d=fresh()
		x=spawn(d,1,"IC26")
		life=d.heroes[1].health
		d.heroes[1].maximum=40
		d.heroes[1].health=30
		cast_first(d,"IS13"+mark)
		want("Goblin's Head"+mark,30-d.heroes[1].health,8+2*i)
		d=fresh()
		x=spawn(d,0,"IC26")
		d.toggle_attack(x)
		d.end_phase()
		cast_first(d,"IS07"+mark)
		want("Doll"+mark,d.creatures[x].power,6-2*i)
		if not p.lia: continue
		d=fresh()
		x=spawn(d,0,"IC26")
		d.heroes[1].health=20
		life=d.heroes[0].health
		cast_first(d,"IL12"+mark)
		d._destroy(x)
		want("Amulet"+mark,life-d.heroes[0].health,2+i)
		d=fresh()
		d.heroes[0].grave=["IC29","IC23","IC16"]
		want("Scroll"+mark,d.valid_grave_targets("IL08"+mark,0),[2] if i==0 else [1,2])

## What ends later, what spares its own, what reaches further.
func rune_terms() -> void:
	# Extra Duration, turn by turn: [card, who bears it, the state asked for
	# after each half of a round], usual and prolonged.
	var line:=func(code: String, side: int, ask: Callable, attack:=false) -> Array:
		var d:=fresh()
		var x:=spawn(d,side,"IC26")
		if code.begins_with("IS02"): d.creatures[x].power=2
		if code.begins_with("IS15"): d.creatures[x].resting=true
		if attack:
			d.toggle_attack(x)
			d.end_phase()
		d.heroes[0].grave=["IC01"]
		cast_first(d,code)
		var seen: Array=[ask.call(d,x)]
		for i in 9:
			d.end_phase()
			seen.append(ask.call(d,x))
		return seen
	# One turn each, from the cast on: mine, his, mine, his.
	var term:=func(card: String, side: int, ask: Callable, usual: int, longer: int, attack:=false) -> void:
		for i in 4:
			var seen: Array=line.call(card+"+DU".repeat(i),side,ask,attack)
			want(card+" lasts"+"+DU".repeat(i),seen.find(false) if false in seen else 99,usual if i==0 else longer+2*(i-1))
	term.call("IS10",0,func(d: ELAllodsDuel, x: int) -> bool:return d.has_flag(x,"Elusive"),1,3)
	term.call("IS02",1,func(d: ELAllodsDuel, x: int) -> bool:return d.creatures[x].resting,1,3)
	term.call("IS15",1,func(d: ELAllodsDuel, x: int) -> bool:return d.creatures[x].resting,3,5)
	term.call("IS07",0,func(d: ELAllodsDuel, x: int) -> bool:return d.creatures[x].power==6,1,3,true)
	term.call("IC11",0,func(d: ELAllodsDuel, x: int) -> bool:return d.creatures[x].power==10,2,3)
	term.call("IE10",1,func(d: ELAllodsDuel, x: int) -> bool:return d.cannot_rise(x),2,4)
	term.call("IE11",1,func(d: ELAllodsDuel, _x: int) -> bool:return d._enchantment_count(1,"IE11")>0,2,4)
	term.call("IS16",1,func(d: ELAllodsDuel, _x: int) -> bool:return d._claw_ready(0),1,3)
	var sees:=func(d: ELAllodsDuel, _x: int) -> bool:return d.heroes[0].has("vision")
	want("Vision comes back",line.call("IE17+DU",1,sees).slice(0,6),[true,false,true,false,false,false])
	want("Vision comes back three times",line.call("IE17+DU+DU+DU",1,sees),[true,false,true,false,true,false,true,false,false,false])
	if p.lia:
		term.call("IL04",1,func(d: ELAllodsDuel, x: int) -> bool:return d.creatures[x].power==7,1,2)
		term.call("IL08",1,func(d: ELAllodsDuel, _x: int) -> bool:return d.army(0).size()==1,1,3)
	# Enemy Filter.
	var d:=crowd("")
	cast_first(d,"IS03+FI")
	want("filtered fog",range(2,8).map(func(id: int) -> int:return d.creatures[id].damage),[0,0,0,2,2,2])
	if p.lia:
		d=crowd("")
		cast_first(d,"IL12+FI")
		d._destroy(2)
		want("filtered Amulet",[d.heroes[0].health,d.heroes[1].health],[8,6])
	# Extra Area where the card already works on several.
	for i in 2:
		var mark: String=["","+AR"][i]
		d=fresh()
		var big:=spawn(d,0,"IC26")
		cast_first(d,"IC05"+mark)
		d.toggle_attack(big)
		want("Pack Leader"+mark,d.creatures[big].power,8+i)
		d=fresh()
		cast_first(d,"IC15"+mark)
		var ground:=spawn(d,1,"IC26")
		var flyer:=spawn(d,1,"IC27")
		d._destroy(2)
		want("Foxbat"+mark,[d.creatures[ground].damage,d.creatures[flyer].damage],[i,1])
		d=fresh()
		ground=spawn(d,1,"IC26")
		flyer=spawn(d,1,"IC27")
		cast_first(d,"IE15"+mark)
		d.end_phase()
		d.end_phase()
		want("Fire Wall and flyers"+mark,[d.creatures[ground].damage,d.creatures[flyer].damage],[1,i])
		d=fresh()
		big=spawn(d,0,"IC26")
		var home:=spawn(d,0,"IC26")
		enchanted(d,"IE14",1,1)
		if i: d.heroes[1].enchantments[-1].rune="AR"
		want("Barrier and reserves"+mark,hits(d,[big]),{big:1,home:1} if i else {big:1})
		d=crowd("IS18")
		enchanted(d,"IE11",1,0)
		cast_first(d,"IS20"+mark)
		want("Traps Key"+mark,[d.heroes[0].enchantments.size(),range(2,8).filter(func(id: int) -> bool:return d.creatures[id].enchantments.is_empty()).size()],[0,3*i])
		# The Banshee's bolt, and what is taken from a graveyard.
		var rune: String=["+TG","+AR"][i]
		d=fresh()
		cast_first(d,"IC20"+rune)
		d.creatures[2].sick=false
		for n in 3: spawn(d,1,"IC26")
		want("bolt",d.use_ability(2,"island_bolt",4))
		var struck:=range(3,6).map(func(id: int) -> int:return d.creatures[id].damage)
		want("bolt"+rune,[d.creatures[4].damage,struck.count(2)],[2,2+i])
	for row: Array in [["IS14",4,2],["IL09",2,2]]:
		if not p.definitions.has(row[0]): continue
		d=crowd("")
		cast_first(d,row[0]+"+TG")
		want(row[0]+" twice",[d.heroes[0].hand.size(),d.heroes[0].grave.size()],[row[1],row[2]])
	if p.lia:
		d=crowd("")
		cast_first(d,"IL01+TG")
		want("Rat eats two",[d.creatures[8].power,d.creatures[8].toughness,d.heroes[0].grave.size()+d.heroes[1].grave.size()],[3,3,6])
		for card: String in ["IL05","IL08"]:
			d=crowd("")
			cast_first(d,card+"+TG")
			want(card+" raises two",[d.heroes[0].grave.size(),d.army(0).size()],[2,6 if card=="IL05" else 5])

## Every set of different kinds a card can hold, and its repeats two, three and
## eight times over.
func sets_of(card: String) -> Array[String]:
	var result: Array[String]=[]
	var kinds: Array=Runes.KINDS.keys().filter(func(rune: String) -> bool:return p.fits(card,rune))
	for mask in range(1,1<<kinds.size()):
		var code:=card
		for i in kinds.size():
			if mask&(1<<i)==0 or code.is_empty(): continue
			code=Runes.with(code,kinds[i]) if p.fits(code,kinds[i]) else ""
		if not code.is_empty(): result.append(code)
	for rune: String in Runes.REPEATS:
		var code:=card
		while rune in kinds and p.fits(code,rune):
			code=Runes.with(code,rune)
			if Runes.kinds(code).size() in [2,3,8]: result.append(code)
	return result

## Every card with every such set: its price, its text, what it does and that it
## is the same whichever rune was put on first.
func rune_sets() -> void:
	var random:=RandomNumberGenerator.new()
	random.seed=5
	var tried:=0
	for card: String in p.definitions:
		var row: Dictionary=Runes.Data.CARDS[card]
		var spoken: Array=[p.card_description(card)]
		for code in sets_of(card):
			tried+=1
			var there:=Runes.set_of(code)
			var runes:=Runes.kinds(code)
			var strong:=Runes.count(there,"IREF")
			var further:=Runes.count(there,"IRTG")
			var area:=Runes.has(there,"IRAR")
			want(code+" is known",p.prepare(code))
			for turn in 3:
				var made:=card
				var left: Array=runes.duplicate()
				while not left.is_empty():
					var rune: String=left.pop_at(random.randi()%left.size())
					want(code+" takes %s after %s"%[rune,made],p.fits(made,rune))
					made=Runes.with(made,rune)
				want(code+" in another order",made,code)
			for rune: String in runes: want(code+" gives a rune back",Runes.kinds(Runes.without(code,rune)).size(),runes.size()-1)
			want(code+" as a number",[Runes.by_number(Runes.number(there)),ELSpellCharges.loose_rune(ELSpellCharges.loose_page(code),card)],[there,code])
			for rune: String in Runes.KINDS:
				var why:=Runes.refusal(p,code,rune)
				if not why.is_empty(): want(code+" reason in Russian: "+why,ELAllodsText.WORDS.has(why))
			var price: int=row.cost
			for rune: String in runes: price+=d_cost(Runes.make(card,rune))-int(row.cost)
			want(code+" price",d_cost(code),maxi(0,price))
			var said:=p.card_description(code)
			want(code+" says something of its own",spoken.has(said),false)
			spoken.append(said)
			want(code+" text is whole: "+said,["{","}","[","]","|","%"].any(func(mark: String) -> bool:return said.contains(mark)),false)
			var named: Array=[]
			if further>1: named.append(further)
			if strong>0 and row.type=="Creature": named.append("+%d/+%d"%[strong*Runes.size(row.cost),strong*Runes.size(row.cost)])
			elif strong>0:
				for key: String in Runes.GROWN[card]:
					# With the area, the Fireball has no lesser blow.
					if key in ["price","en","ru"] or (key=="rest" and area) or (key=="draw" and card=="IS11" and strong==1): continue
					named.append(absi(int(Runes.GROWN[card][key][0])+strong*(int(Runes.GROWN[card][key][1])-int(Runes.GROWN[card][key][0]))))
			if Runes.has(there,"IREN"): named.append(Runes.toll(row.cost))
			for number: Variant in named: want("%s names %s: %s"%[code,str(number),said],said.contains(str(number)))
			set_cast(card,code)
	print("   sets of runes tried: ",tried)

## Casts a card with its runes and the plain one on the same table of five
## against five, and counts what is different.
func set_cast(card: String, code: String) -> void:
	var row: Dictionary=Runes.Data.CARDS[card]
	var there:=Runes.set_of(code)
	var strong:=Runes.count(there,"IREF")
	var further:=Runes.count(there,"IRTG")
	var area:=Runes.has(there,"IRAR")
	var d:=crowd(card,5)
	for side in 2: d.heroes[side].grave=["IC01","IC01","IC01","IC01","IC01","IC01","IC01"]
	if not d.phase_allows(card):
		d.toggle_attack(2)
		d.end_phase()
	var side:=d.active_side()
	for h: Dictionary in d.heroes:
		h.health=50
		h.maximum=100
	d.heroes[side].mana=80
	d._give_card(side,code)
	var i: int=d.heroes[side].hand.size()-1
	var offered:={}
	for move: Dictionary in d.island_commands(i): offered[move.card]=true
	want(code+" two choices",offered.keys(),[card,code])
	if not offered.has(code): return
	var before:={}
	for id: int in range(2,12): before[id]=str(d.creatures[id])
	var struck:={}
	var note:=func(data: Dictionary) -> void:
		if data.get("kind")=="damage": struck[int(data.target)]=int(data.amount)
	d.event.connect(note)
	var move: Dictionary=d.island_commands(i).filter(func(m: Dictionary) -> bool:return m.card==code)[0]
	want(code+" named by its command",[d.version_of({"card":card,"power":move.power}),move.power],[code,power_of(code)])
	var copy:=d.search_copy()
	want(code+" cast "+d.error,d.cast(i,move.target,move.grave,move.power))
	d.event.disconnect(note)
	want(code+" from its command",ELCombatSearch.apply(copy,move))
	want(code+" the same there",hash([d.creatures,d.heroes,d.rng_state]),hash([copy.creatures,copy.heroes,copy.rng_state]))
	want(code+" paid",80-d.heroes[side].mana,d_cost(code))
	if Runes.has(there,"IREN"): want(code+" paid with health",struck.get(side),Runes.toll(row.cost))
	if row.type=="Creature":
		var body: Dictionary=p.table("CombatCreatures")[card]
		var born: Dictionary=d.creatures[12]
		var more:=strong*Runes.size(row.cost)+(1+further if card=="IL01" else 0)+(2 if card=="IC11" and area else 0)
		want(code+" arrives",[born.power,born.toughness],[int(body.Power)+more,int(body.Toughness)+more])
		if Runes.has(there,"IRRA") and card!="IC17": want(code+" attacks at once",d.can_attack(12))
	var enemy: bool=row.get("target")!="ally"
	var touched:=range(2,12).filter(func(id: int) -> bool:return before[id]!=(str(d.creatures[id]) if d.creatures.has(id) else ""))
	if row.get("target") in ["enemy","ally","enchantment"] and card not in ["IS04","IS13"]:
		want(code+" reaches",[touched.size(),touched.all(func(id: int) -> bool:return card=="IS19" or (id>=7)==enemy)],[5 if area else mini(5,1+further),true])
	var blow: int={"IC08":1,"IC13":2,"IC22":1,"IC23":3,"IC27":2,"IL04":1}.get(card,-1)
	if Runes.GROWN.has(card) and row.type=="Sorcery" and Runes.GROWN[card].has("hit"): blow=int(row.get("damage",Runes.GROWN[card].hit[0]))+strong*(int(Runes.GROWN[card].hit[1])-int(Runes.GROWN[card].hit[0]))
	struck.erase(side)
	if blow>=0 and card!="IS13":
		var fair: Array=struck.values()
		if card=="IS04":
			fair.sort()
			want(code+" full blows",fair.count(blow),5 if area else mini(5,1+further))
		else: want(code+" strikes with %d: %s"%[blow,str(fair)],not fair.is_empty() and fair.all(func(amount: int) -> bool:return amount==blow))
		if card=="IS03": want(code+" spares its own",struck.keys().any(func(id: int) -> bool:return id<7),not Runes.has(there,"IRFI"))
	if card=="IS13": want(code+" turns on the hero",50-d.heroes[1-side].health,mini(50,(8+2*strong)*(5 if area else mini(5,1+further))))
	if card=="IS14": want(code+" draws",[d.heroes[side].hand.size(),d.heroes[side].grave.size()],[mini(d.heroes[side].hand.size(),(2+strong)*mini(7,1+further)),maxi(0,7-1-further)])
	if card in ["IS08","IS18","IL09"]:
		var gain: int={"IS08":4,"IS18":2,"IL09":3}[card]+3*strong-(Runes.toll(row.cost) if Runes.has(there,"IREN") else 0)
		want(code+" heals",d.heroes[side].health-50,gain)
	var saved: Dictionary=JSON.parse_string(JSON.stringify({"format":"etherlords-duel","version":1,"state":d.snapshot()},"",true,true))
	var again:=ELAllodsDuel.new()
	want(code+" save "+again.error,again.restore(p,saved))
	if again.error.is_empty(): want(code+" save state",JSON.stringify(d.snapshot()).hash(),JSON.stringify(again.snapshot()).hash())
	else: printerr(code," ",again.error)

## Runes on the cards of the original races in the deck of an Allods hero.
func host_runes() -> void:
	var tried:=0
	for card: String in p.table("CombatSpells").keys():
		if Runes.Data.CARDS.has(card) or Runes.is_kind(card) or card.contains(Runes.MARK): continue
		var codes: Array[String]=[]
		var full:=[card,card]
		for rune: String in Runes.KINDS:
			if not p.fits(card,rune): continue
			codes.append(Runes.make(card,rune))
			if rune in Runes.REPEATS: codes.append(Runes.make(card,[rune,rune,rune]))
			# All it takes at once, with one more target and with the area.
			for n in 2:
				if p.fits(full[n],rune) and rune!=["IRAR","IRTG"][n]: full[n]=Runes.with(full[n],rune)
		for code: String in full:
			if Runes.kinds(code).size()>1 and not codes.has(code): codes.append(code)
		for code in codes:
			var rune:=Runes.set_of(code)
			want(code+" is known",p.prepare(code))
			want(code+" text",p.card_description(code).length()>p.card_description(card).length())
			var d:=fresh()
			for side in 2:
				for i in 3:
					var id:=spawn(d,side,"IC26")
					d.creatures[id].base_power=3
					d._refresh_stats(d.creatures[id])
			for h: Dictionary in d.heroes:
				h.grave=["IC01","IC07"]
				h.channels=12
				h.mana=60
				h.health=20
				h.maximum=60
			for i in 5:
				d._give_card(0,"IS01")
				d._give_card(1,"IS01")
			if not d.phase_allows(card):
				d.toggle_attack(2)
				d.end_phase()
			var side:=d.active_side()
			d._give_card(side,code)
			var at: int=d.heroes[side].hand.size()-1
			var moves:=d.island_commands(at).filter(func(m: Dictionary) -> bool:return m.card==code)
			var usual:=d.island_commands(at).filter(func(m: Dictionary) -> bool:return m.card==card)
			if moves.is_empty() or usual.is_empty(): continue
			tried+=1
			var plain:=d.search_copy()
			var mana: int=d.heroes[side].mana
			want(code+" cast "+d.error,ELCombatSearch.apply(d,moves[0]) and ELCombatSearch.apply(plain,usual[0]))
			var price: int=mana-d.heroes[side].mana
			if ELCatalog.rule(p,card).get("effect")!="mana" and rune=="EN": want(code+" cheaper",plain.heroes[side].mana<d.heroes[side].mana or plain.heroes[side].mana==0)
			if rune!="EN": want(code+" does something of its own",outcome(d)!=outcome(plain))
			var saved: Dictionary=JSON.parse_string(JSON.stringify({"format":"etherlords-duel","version":1,"state":d.snapshot()},"",true,true))
			var again:=ELAllodsDuel.new()
			want(code+" save "+again.error,again.restore(p,saved))
			if again.error!="": printerr(code," ",again.error)
	want("original cards tried",tried>400)
	print("   original cards with a rune cast: ",tried)

func bodies() -> void:
	for code in ["IC03","IC08","IC13","IC23","IC29","IC11"]:
		var d:=fresh()
		play(d,code)
		want(code+" no target still arrives",d.army(0).size(),1)
		if code=="IC11": want("Shaman self",[d.creatures[2].power,d.creatures[2].toughness],[4,5])
	var d:=fresh()
	want("no enemy",play(d,"IS01",-1,-1,false),false)
	want("illegal spell retained",[d.heroes[0].mana,d.heroes[0].hand],[60,["IS01"]])
	var x:=spawn(d,1,"IC14")
	want("cannot skip legal cast",play(d,"IC13",-1,-1,false),false)
	play(d,"IC13",x)
	want("Harpy clears before blocks",not d.creatures.has(x))
	x=spawn(d,1,"IC07")
	play(d,"IC23",x)
	want("Unicorn bolt",not d.creatures.has(x))
	x=spawn(d,1,"IC26")
	d.creatures[x].resting=true
	play(d,"IC23",x)
	want("Unicorn punishes rest",d.creatures[x].damage,6)
	d=fresh()
	var a:=spawn(d,1,"IC27")
	var b:=spawn(d,1,"IC11")
	play(d,"IC27")
	want("Dragon hits flyers harder",[d.creatures[a].damage,d.creatures[b].damage],[4,2])
	play(d,"IC22")
	want("Evileye",not d.creatures.has(b))
	play(d,"IC28")
	want("Chisel is generated",d.heroes[0].hand.has("IS17"))
	var goblin:=spawn(d,0,"IC01")
	spawn(d,0,"IC05")
	d.toggle_attack(goblin)
	want("pack bonus",d.creatures[goblin].power,2)
	d.toggle_attack(goblin)
	want("recall removes bonus",d.creatures[goblin].power,1)
	d=fresh()
	var golem:=spawn(d,0,"IC17")
	want("Golem on guard",d.can_attack(golem),false)
	d._enchant("IE09",1,golem,ELCatalog.rule(p,"IE09"))
	want("curse gives no order",d.can_attack(golem),false)
	play(d,"IE01",golem)
	want("order received",d.can_attack(golem))
	want("shell",[d.creatures[golem].power,d.creatures[golem].toughness],[2,8])
	var e:=spawn(d,0,"IC25",true)
	var new_id:=spawn(d,0,"IC26",true)
	want("Sentry charges",d.can_attack(e))
	want("aura",d.can_attack(new_id))
	d.toggle_attack(new_id)
	d._kill(e)
	d._sync_attacks()
	want("lost aura cancels declaration",d.attacks.has(new_id),false)

func combat() -> void:
	for block_scout in [true,false]:
		var d:=fresh()
		d.heroes[0].mana=3
		d.heroes[1].health=2
		var fighter:=spawn(d,0,"IC07")
		var guard:=spawn(d,1,"IC07")
		var lookout:=d.next_id
		play(d,"IC01")
		want("starter sickness",not d.can_attack(lookout))
		play(d,"IE06",lookout)
		want("three ether",d.heroes[0].mana,0)
		want("old attacker",d.toggle_attack(fighter))
		want("new attacker",d.toggle_attack(lookout))
		d.end_phase()
		want("one guard",d.assign_block(guard,lookout if block_scout else fighter))
		d.end_phase()
		want("lethal against either block",d.winner,0)
	var d:=fresh()
	var x:=spawn(d,0,"IC07")
	var guard:=spawn(d,1,"IC12")
	play(d,"IC11",x)
	d.toggle_attack(x)
	d.end_phase()
	d.assign_block(guard,x)
	d.end_phase()
	want("Strengthen wins",d.creatures.has(x) and not d.creatures.has(guard))
	want("bonus lasts for defence",d.creatures[x].power,4)
	d.end_phase()
	want("expires on next attack",d.creatures[x].power,2)
	for blockers in [0,1,6]:
		d=fresh()
		x=spawn(d,0,"IC14")
		play(d,"IE03",x)
		for i in blockers: spawn(d,1,"IC01")
		d.toggle_attack(x)
		d.end_phase()
		for c: Dictionary in d.army(1): d.assign_block(c.id,x)
		d.end_phase()
		want("one shock "+str(blockers),d.heroes[1].maximum-d.heroes[1].health,6 if blockers==0 else 3)
	d=fresh()
	x=spawn(d,0,"IC13")
	guard=spawn(d,1,"IC09")
	d.toggle_attack(x)
	d.end_phase()
	want("intercept flyer",d.assign_block(guard,x))
	d.end_phase()
	want("archer First Strike",d.creatures.has(guard) and not d.creatures.has(x))
	d=fresh()
	x=spawn(d,0,"IC24")
	guard=spawn(d,1,"IC06")
	var plain:=spawn(d,1,"IC07")
	d.toggle_attack(x)
	d.end_phase()
	want("normal guards miss elusive",not d.assign_block(plain,x))
	want("watchdog sees shadow",d.assign_block(guard,x))

func spells() -> void:
	var d:=fresh()
	var x:=spawn(d,1,"IC11")
	var y:=spawn(d,1,"IC04")
	play(d,"IS01+TG",x)
	want("split hit",d.creatures[x].damage,1)
	want("other hit",d.creatures[y].damage,1)
	d._damage(x,1)
	play(d,"IS01",x)
	want("Arrow kills",not d.creatures.has(x))
	x=spawn(d,0,"IC07")
	y=spawn(d,1,"IC07")
	var z:=spawn(d,1,"IC07")
	play(d,"IS04",y)
	want("Fireball primary",not d.creatures.has(y))
	want("Fireball splash one army",[d.creatures[z].damage,d.creatures[x].damage],[1,0])
	play(d,"IS03+FI")
	want("filtered fog",not d.creatures.has(z) and d.creatures[x].damage==0)
	d.heroes[0].health-=1
	play(d,"IS08")
	want("Healing capped",d.heroes[0].health,d.heroes[0].maximum)
	d=fresh()
	x=spawn(d,1,"IC26")
	play(d,"IS13",x)
	want("Head uses power",d.heroes[1].maximum-d.heroes[1].health,8)
	want("Head leaves creature",d.creatures.has(x))
	play(d,"IE09",x)
	play(d,"IS13",x)
	want("Head uses current power",d.heroes[1].maximum-d.heroes[1].health,14)
	d=fresh()
	for victim in [0,1]:
		var friend:=spawn(d,victim,"IC11")
		d._enchant("IE12",victim,friend,ELCatalog.rule(p,"IE12"))
	play(d,"IS03")
	want("protection against sorcery",[d.creatures[2].damage,d.creatures[3].damage],[0,0])
	play(d,"IC08",3)
	want("Cast is a creature ability",d.creatures[3].damage,1)
	var key: int=d.creatures[3].enchantments[0].id
	play(d,"IS19",3,key)
	want("blast strips before dealing damage",[d.creatures[3].enchantments.size(),d.creatures[3].damage],[0,2])
	d=fresh()
	x=spawn(d,0,"IC07")
	d._enchant("IE05",1,x,ELCatalog.rule(p,"IE05"))
	d._enchant("IE09",1,x,ELCatalog.rule(p,"IE09"))
	play(d,"IE01",x)
	want("Big Shell holds",not d.can_attack(x))
	play(d,"IS18",x)
	want("Flower leaves own gear",[d.can_attack(x),d.creatures[x].enchantments.size(),d.creatures[x].toughness],[true,1,4])
	d=fresh()
	d.heroes[0].mana=7
	play(d,"IS16")
	want("Claw reduces printed high costs",[d.cost("IC03"),d.cost("IC11")],[6,3])
	want("cannot stack Claws",play(d,"IS16",-1,-1,false),false)
	play(d,"IC03")
	want("discount used",[d.heroes[0].mana,d.cost("IC03")],[0,9])
	d=fresh()
	var seen: Array=d.heroes[1].hand.duplicate()
	d._give_card(1,"IC29")
	seen.append("IC29")
	play(d,"IE17")
	want("Field of Vision",[d.heroes[0].vision,d.heroes[0].hand.size()],[seen,1])
	d=fresh()
	var h: Dictionary=d.heroes[0]
	h.drawn.clear()
	var snapshot: Array=h.drawn.duplicate()
	var offers:=d.draw_menu(0)
	want("see three",offers.size(),3)
	want("different names",offers[0].card!=offers[1].card and offers[1].card!=offers[2].card and offers[0].card!=offers[2].card)
	want("peek reserves nothing",h.drawn,snapshot)
	want("preview is stable",d.draw_menu(0),offers)
	play(d,"IS11",-1,1)
	want("only one taken",[h.mana,h.hand,h.drawn],[59,[offers[1].card],[offers[1].index]])
	h.drawn=range(h.deck.size()-1)
	var next:=d.draw_menu(0)
	want("three across a reshuffle",next.size(),3)
	want("no duplicated slot",next[0].index!=next[1].index and next[1].index!=next[2].index and next[0].index!=next[2].index)
	want("new cycle waits for a decision",[next[0].reset,next[1].reset,h.drawn.size()],[false,true,h.deck.size()-1])
	play(d,"IS11",-1,1)
	want("only chosen slot committed",h.drawn,[next[1].index])
	h.drawn=range(h.deck.size()-1)
	if p.id=="el2":
		h.spell_uses.fill(0)
		want("empty pool",d.draw_menu(0).is_empty())
		h.spell_uses[-1]=1
		want("do not invent charges",d.draw_menu(0).size(),1)
		h.spell_uses[-1]=0
		want("Clairvoyance refused",play(d,"IS11",-1,0,false),false)
	else:
		h.deck[-1]="IC26"
		h.rune_under=[]
		h.rune_under.resize(h.deck.size())
		h.rune_under.fill("")
		h.rune_under[-1]="IC07"
		h.spell_uses[-1]=0
		want("spent slot yields under-card",d.draw_menu(0)[0].card,"IC07")
	d=fresh("D03")
	d.heroes[0].drawn.clear()
	play(d,"IS17")
	want("gear over random draw",d.heroes[0].hand.map(func(card: String):return ELAllodsData.CARDS[card].get("gear",false)),[true])
	d=fresh()
	d.heroes[0].grave=["IC07"]
	play(d,"IS14",0,0)
	want("question consumes a real body",[d.heroes[0].grave,d.heroes[0].hand.size()],[[],2])
	d=fresh()
	x=spawn(d,1,"IC07")
	y=spawn(d,1,"IC14")
	spawn(d,1,"IC02")
	play(d,"IS02+AR")
	want("area checks printed limit",[d.creatures[x].resting,d.creatures[y].resting],[true,false])
	d=fresh()
	x=spawn(d,1,"IC07")
	play(d,"IS02+DU",x)
	d.end_phase()
	want("skip first recovery",d.creatures[x].resting)
	d.end_phase()
	d.end_phase()
	want("only one recovery",not d.creatures[x].resting)

func life() -> void:
	for source: String in ["IC02","IC16","IC19","IC21","IC24"]:
		var d:=fresh()
		var id:=spawn(d,0,source)
		var hero: Dictionary=d.heroes[0]
		play(d,"IS09",id)
		for i in 5: d._give_card(0,"IC07")
		d._destroy(id,true)
		d._trim_hand(0)
		var rail:=d.hand_display(0)
		want("death loot survives cleanup "+source,[hero.hand[rail[0]],hero.hand[rail[1]],hero.grave,hero.hand.size()],
			[source,d.entry(source).drop,[],5])
	var d:=fresh()
	var h: Dictionary=d.heroes[0]
	var id:=spawn(d,0,"IC02")
	play(d,"IS09",id)
	want("no second portal offered",not d.valid_targets("IS09").has(id))
	# A passive effect copied by a host card may still arrive twice.
	d._enchant("IS09",0,id,ELCatalog.rule(p,"IS09"))
	d._kill(id)
	want("one return only",h.hand,["IS01","IC02"])
	d=fresh()
	id=spawn(d,0,"IC02")
	d._give_card(0,"IS10",ELSpellCharges.loose_page("IS10+TG"))
	want("a rune's card always asks",ELAllodsChoices.needed(d,0))
	want("the rune says why not",[d.version_error(0,"IS10"),d.version_error(0,"IS10+TG")],["","This rune needs a second eligible creature."])
	spawn(d,0,"IC01")
	want("now both are possible",d.version_error(0,"IS10+TG"),"")
	d._give_card(0,"IS10")
	want("the copy without one is cast at once",ELAllodsChoices.needed(d,1),false)
	d=fresh()
	id=spawn(d,0,"IC02")
	play(d,"IS09",id)
	d._remove_creature(id,"exile")
	want("no reward after banishing",d.heroes[0].hand,[])
	for order in [false,true]:
		d=fresh()
		id=spawn(d,0,"IC02")
		if order: play(d,"IS09",id)
		d._enchant("WTLK",0,id,ELCatalog.rule(p,"WTLK"))
		if not order: play(d,"IS09",id)
		d._kill(id)
		want("Water Link and portal share one body",[d.heroes[0].hand.count("IC02"),d.army(0).size()],[1,0] if order else [0,1])
	for place in 3:
		for armour in [false,true]:
			d=fresh()
			for n in 3:
				var body:=spawn(d,0,"IC30" if place==n else "IC01")
				if place==n: id=body
			if armour: play(d,"IE01",id)
			play(d,"IS03")
			want("Hyena group order",[d.creatures.has(id),d.heroes[0].grave.size(),d.heroes[0].hand.size()],[armour,2 if armour else 3,2])
			if armour: want("both deaths counted",[d.creatures[id].power,d.creatures[id].toughness],[4,5])
	d=fresh()
	id=spawn(d,0,"IC21")
	play(d,"IS09",id)
	d.heroes[0].mana=2
	d._destroy(id)
	want("regen skips death",[d.creatures.has(id),d.heroes[0].mana,d.heroes[0].hand],[true,0,[]])
	d._destroy(id)
	want("second hit",d.heroes[0].hand,["IE02","IC21"])
	d=fresh()
	id=spawn(d,0,"IC01")
	play(d,"IE16",id)
	d._destroy(id)
	want("enchantment regenerates",[d.creatures.has(id),d.heroes[0].mana],[true,55])
	d=fresh()
	id=spawn(d,0,"IC18")
	d._kill(id)
	want("Utundry",d.heroes[0].hand.size(),2)
	d=fresh()
	id=spawn(d,0,"IC15")
	var flyer:=spawn(d,1,"IC02")
	d._kill(id)
	want("Foxbat kills flyer and generates loot",not d.creatures.has(flyer) and d.heroes[1].hand==["IS01"])
	d=fresh()
	id=spawn(d,0,"IC04")
	d._kill(id)
	d.end_phase()
	d.end_phase()
	want("Deer burst",d.heroes[0].mana-d.heroes[0].channels,2)
	d.end_phase()
	d.end_phase()
	want("Deer only once",d.heroes[0].mana,d.heroes[0].channels)

func durations() -> void:
	for code: String in ["IE10","IE10+TG","IE10+DU"]:
		var d:=fresh()
		var x:=spawn(d,1,"IC07")
		var y:=spawn(d,1,"IC07")
		play(d,code,x)
		want("second paralysis "+code,d.creatures[y].resting,code=="IE10+TG")
		for i in (2 if code=="IE10+DU" else 1):
			d.end_phase()
			want("paralysis holds "+code,d.creatures[x].resting and not d.can_attack(x))
			d.end_phase()
		d.end_phase()
		want("paralysis expires "+code,d.can_attack(x))
	var d:=fresh()
	var x:=spawn(d,1,"IC20")
	play(d,"IE11")
	d.end_phase()
	d.heroes[1].mana=10
	want("Feeblemind ability",not d.can_use_ability(x,"island_bolt"))
	play(d,"IC01")
	want("one spell only",not play(d,"IC07",-1,-1,false))
	d.end_phase()
	want("Feeblemind removed",d._enchantment_count(1,"IE11"),0)
	d=fresh()
	play(d,"IE11")
	play(d,"IE14")
	d.end_phase()
	d.heroes[1].mana=10
	play(d,"IS20")
	want("both heroes cleared",[d.heroes[0].enchantments.size(),d.heroes[1].enchantments.size()],[0,0])
	play(d,"IC07")
	d=fresh()
	x=spawn(d,0,"IC07")
	play(d,"IE02",x)
	d._damage(x,1)
	d._damage(x,1)
	want("first point only",d.creatures[x].damage,1)
	d.end_phase()
	d._damage(x,1)
	want("fresh hide on enemy turn",d.creatures[x].damage,0)
	d._destroy(x)
	want("destruction ignores hide",not d.creatures.has(x))
	for code in ["IE15","IE15+FI","IE15+EF"]:
		d=fresh()
		x=spawn(d,0,"IC01")
		var y:=spawn(d,1,"IC01")
		var z:=spawn(d,1,"IC02")
		var q:=spawn(d,1,"IC11")
		play(d,code)
		d.end_phase()
		want("no early damage",d.creatures.has(y))
		d.end_phase()
		want("wall ground only "+code,[d.creatures.has(x),d.creatures.has(y),d.creatures.has(z),d.creatures[q].damage],[code=="IE15+FI",false,true,2 if code=="IE15+EF" else 1])
	d=fresh()
	x=spawn(d,0,"IC07")
	play(d,"IS10+DU",x)
	d.end_phase()
	d.end_phase()
	want("duration through next attack",d.has_flag(x,"Elusive"))
	d.end_phase()
	want("Elusive ends",not d.has_flag(x,"Elusive"))
	d=fresh()
	x=spawn(d,0,"IC07",true)
	var also:=spawn(d,0,"IC01",true)
	play(d,"IS06+AR")
	want("fresh all ready",d.can_attack(x) and d.can_attack(also))
	d=fresh()
	x=spawn(d,0,"IC07",true)
	play(d,"IS06+DU",x)
	d.toggle_attack(x)
	d.end_phase()
	d.end_phase()
	want("Restless not exhausted",d.ready(x) and not d.has_flag(x,"Restless"))

func powers() -> void:
	var d:=fresh()
	var b:=spawn(d,0,"IC20")
	var a:=spawn(d,1,"IC11")
	want("Banshee ready",d.can_use_ability(b,"island_bolt"))
	want("one damage recipient",d.use_ability(b,"island_bolt",a))
	want("needs rest",[d.creatures[a].damage,d.can_use_ability(b,"island_bolt")],[2,false])
	play(d,"IS06",b)
	want("ready and fire again",d.use_ability(b,"island_bolt",a))
	want("two paid activations",[d.heroes[0].mana,d.creatures.has(a)],[57,false])
	d=fresh()
	a=spawn(d,0,"IC14")
	b=spawn(d,1,"IC07")
	d.toggle_attack(a)
	d.end_phase()
	var before_equip: int=d.heroes[1].mana
	play(d,"IE08",b)
	want("Crossbow costs one in defence",d.heroes[1].mana,before_equip-1)
	want("choice to guard",d.assign_block(b,a))
	want("cannot do both",not d.can_use_ability(b,"island_bow"))
	d.assign_block(b,a)
	want("released bow fires",d.use_ability(b,"island_bow",a))
	want("bow consumes guard",not d.ready(b) and not d.creatures.has(a))
	for code in ["IS05","IS05+AR","IS05+EF","IS07"]:
		d=fresh()
		a=spawn(d,0,"IC14")
		b=spawn(d,0,"IC11")
		var home:=spawn(d,0,"IC01")
		d.toggle_attack(a)
		d.toggle_attack(b)
		d.end_phase()
		play(d,code)
		var spent: int=d.heroes[1].maximum
		d.end_phase()
		var hit:=1 if code=="IS07" else (0 if code=="IS05+EF" else 2)
		want("committed attack "+code,spent-d.heroes[1].health,hit)
		want("reserve "+code,d.creatures.has(home),code!="IS05+AR")
	d=fresh()
	a=spawn(d,0,"IC07")
	b=spawn(d,1,"IC11")
	d.heroes[1].health-=3
	d.toggle_attack(a)
	d.end_phase()
	play(d,"IE04",b)
	want("can fit helm on defence",[d.heroes[1].mana,d.creatures[b].toughness],[57,4])
	d.assign_block(b,a)
	d.end_phase()
	want("surviving guard heals",d.heroes[1].maximum-d.heroes[1].health,1)
	d=fresh()
	a=spawn(d,0,"IC26")
	b=spawn(d,1,"IC07")
	play(d,"IE19",a)
	d.toggle_attack(a)
	d.end_phase()
	want("solo attack evades",not d.assign_block(b,a))
	d=fresh()
	a=spawn(d,0,"IC07")
	b=spawn(d,1,"IC14")
	play(d,"IE18",b)
	d.toggle_attack(a)
	d.end_phase()
	d.assign_block(b,a)
	want("strike order",[d.has_flag(b,"FS"),d.has_flag(a,"FS")],[false,true])
	d.end_phase()
	want("slowed Tiger falls",d.creatures.has(a) and not d.creatures.has(b))
	d=fresh()
	a=spawn(d,0,"IC07")
	b=spawn(d,1,"IC07")
	d._enchant("IE07",1,b,ELCatalog.rule(p,"IE07"))
	d.toggle_attack(a)
	d.end_phase()
	want("maul cannot guard",not d.assign_block(b,a))

func astral() -> void:
	var d:=fresh()
	var id:=spawn(d,0,"IL03")
	d._kill(id)
	want("dead Scholar",d.heroes[0].hand,["IL12"])
	play(d,"IL08",0,0)
	var z: int=d.next_id-1
	want("revived",d.toggle_attack(z))
	d.end_phase()
	d.end_phase()
	want("fleeting body is destroyed",[d.creatures.has(z),d.heroes[0].grave,d.heroes[0].hand.count("IL12")],[false,["IL03"],2])
	d=fresh()
	id=spawn(d,1,"IL03")
	d._enchant("IS09",1,id,ELCatalog.rule(p,"IS09"))
	play(d,"IL06",id)
	want("Rift skips grave, amulet, portal",[d.creatures.has(id),d.heroes[1].hand,d.heroes[1].grave],[false,[],[]])
	d=fresh()
	id=spawn(d,1,"IC21")
	d._damage(id,4)
	play(d,"IL06",id)
	want("Rift after regen",d.creatures.has(id) and d.creatures[id].regenerated)
	play(d,"IL07",id)
	want("unregenerable destruction",not d.creatures.has(id) and d.heroes[1].grave==["IC21"])
	d=fresh()
	d.heroes[0].grave=["IC11","IC08","IC26","IL03"]
	want("Skeleton target cap",d.valid_grave_targets("IL05",0),[1,3])
	var enemy:=spawn(d,1,"IC07")
	play(d,"IL05",0,1)
	want("revived Toad skips its cast",d.creatures[enemy].damage,0)
	d.heroes[1].grave=["IC21"]
	play(d,"IL01",1,0)
	want("Rat feeds in enemy grave",d.heroes[1].grave.is_empty() and d.creatures[d.next_id-1].power==2)
	d.heroes[0].health-=5
	play(d,"IL09",0,0)
	want("Rod retrieves and heals",[d.heroes[0].hand,d.heroes[0].maximum-d.heroes[0].health],[["IC11"],2])
	d=fresh()
	var attacker:=spawn(d,0,"IL02")
	var guard:=spawn(d,1,"IC11")
	play(d,"IS03")
	want("injured boar power",d.creature_stats(d.creatures[attacker]).x,6)
	d.toggle_attack(attacker)
	d.end_phase()
	d.assign_block(guard,attacker)
	d.end_phase()
	want("trample on hurt guard",d.heroes[1].maximum-d.heroes[1].health,5)
	want("wounds clear",d.creatures[attacker].power,3)
	d=fresh()
	attacker=spawn(d,0,"IC24")
	guard=spawn(d,1,"IC07")
	d._enchant("IL11",1,guard,ELCatalog.rule(p,"IL11"))
	play(d,"IL10",attacker)
	d.toggle_attack(attacker)
	d.end_phase()
	want("Dead Man defeats Sight",not d.assign_block(guard,attacker))
	d=fresh()
	id=spawn(d,0,"IL03")
	play(d,"IL12",id)
	d._kill(id)
	want("Amulet price",d.heroes[0].maximum-d.heroes[0].health,2)

func research_progress() -> void:
	var root_path:="user://allods-check-"+str(OS.get_process_id())+"-"+str(Time.get_ticks_usec())
	if DirAccess.make_dir_absolute(root_path)!=OK:
		want("temporary study directory",false)
		return
	var study:=ELAllodsResearch.new()
	want("new research",study.open(p,root_path))
	want("start",study.points(),90)
	want("single find",study.record().found.size(),1)
	var covered: Array=ELAllodsData.START.duplicate()
	for b: Dictionary in study.banners:
		for code: String in b.spells:
			var card:="I"+code
			want("single node "+code,not covered.has(card))
			want("valid node "+code,p.definitions.has(card))
			var node: Dictionary=b.spells[code]
			if node.layer>0: want("reachable "+code,not node.parents.is_empty())
			covered.append(card)
	want("total coverage",covered.size(),82 if p.lia else 70)
	for code: String in ELAllodsData.START: want(code+" starter",study.copies(code),4)
	want("locked dragon",not study.buy("IC27"))
	var choose:="IC06" if study.copies("IC06")==0 else "IC08"
	want("first purchase",study.buy(choose))
	want("first cost",study.points(),60)
	want("next copy",study.price(choose),60)
	want("second purchase",study.buy(choose))
	want("full spend",study.reach(0),90)
	want("half spend",study.reach(2),45)
	var battle:=fresh()
	battle.phase=ELDuel.Phase.FINISHED
	battle.winner=0
	battle.setup.allods_id="practice"
	battle.setup.local_two=true
	want("local practice",study.award(battle),0)
	battle.setup.local_two=false
	want("win",study.award(battle),120)
	want("no double award",study.award(battle),0)
	var other:=ELAllodsResearch.new()
	want("reload study",other.open(p,root_path))
	want("purchase retained",other.copies(choose),2)
	want("win retained",other.points(),120)
	want("no award after reload",other.award(battle),0)
	want("last copy",other.buy(choose))
	want("three max",other.copies(choose),3)
	ELFirstResearch.earn(other.session,1,100000)
	for b: Dictionary in other.banners:
		for code: String in b.spells:
			var key:="I"+code
			if other.copies(key)>0: continue
			want("research "+key,other.problem(key),"")
			want("unlock "+key,ELFirstResearch.research(other.session,1,code),"")
	want("all finds",other.record().found.size(),4)
	want("remove own study",DirAccess.remove_absolute(other.path),OK)
	want("clean temporary directory",DirAccess.remove_absolute(root_path),OK)

func expansion_progress(core: ELAllodsProfile) -> void:
	var root_path:="user://allods-migration-"+str(OS.get_process_id())+"-"+str(Time.get_ticks_usec())
	if DirAccess.make_dir_absolute(root_path)!=OK:
		want("migration directory",false)
		return
	var study:=ELAllodsResearch.new()
	want("new EI study",study.open(core,root_path))
	var pick:="IC06" if study.copies("IC06")==0 else "IC08"
	want("basic card",study.buy(pick))
	var d:=fresh()
	d.phase=ELDuel.Phase.FINISHED
	d.winner=0
	d.setup.allods_id="original"
	want("basic win",study.award(d),120)
	var draft:=core.deck_slots("D00")
	draft[0]=pick
	var illegal:=draft.duplicate()
	illegal[1]=pick
	var edited:={"cards":draft,"runes":[]}
	var custom:={"D00":edited,"research-D06":edited,"research-D07":{"cards":illegal,"runes":[]},
		"D10":{"cards":[null],"runes":[]},"D04":{"cards":draft,"runes":[null]}}
	want("store custom EI decks",ELSafeFile.write_text(study.books_path,JSON.stringify(custom)))
	want("reject unowned copies and corrupt books",study.load_books(core),{"D00":edited,"research-D06":edited})
	var add:=ELAllodsResearch.new()
	want("start LiA from EI",add.open(p,root_path))
	want("copied unlocks",add.record(),study.record())
	want("keep trophies",add.award(d),0)
	want("import base books",add.load_books(p),study.load_books(core))
	want("save separate reset",ELSafeFile.write_text(add.books_path,"{}"))
	want("no second import",add.load_books(p),{})
	want("base decks intact",study.load_books(core).size(),2)
	want("new LiA purchase",add.buy(pick))
	var reloaded:=ELAllodsResearch.new()
	want("switch back",reloaded.open(core,root_path))
	want("base progress intact",reloaded.record(),study.record())
	want("separate copy",reloaded.copies(pick),1)
	want("switch forward",reloaded.open(p,root_path))
	want("new purchases persist",reloaded.copies(pick),2)
	want("remove EI books",DirAccess.remove_absolute(study.books_path),OK)
	want("remove LiA books",DirAccess.remove_absolute(add.books_path),OK)
	want("remove EI study",DirAccess.remove_absolute(study.path),OK)
	want("remove LiA study",DirAccess.remove_absolute(add.path),OK)
	want("remove migration directory",DirAccess.remove_absolute(root_path),OK)

## The left seat of the playable Mantis example has two ether and
## a six-power Mantis. The payment must leave a legal summon in hand.
func channel_opening() -> void:
	var presets:=ELDuelPresets.shipped(p)
	var at:=presets.find_custom(func(row: Dictionary):return row.id=="PNameG3")
	want("Vital Mantis preset",at>=0)
	if at<0: return
	var preset: Dictionary=presets[at]
	var d:=ELAllodsDuel.new()
	var setup:={"players":[ELDuelPresets.choice(p,preset),p.choice("D02",preset.level)],
		"card_ids":true,"first_side":0,"arena":"Green.001","allods_picks":["PNameG3","D02"]}
	want("Vital opening",d.start(p,584911,setup))
	if p.id=="el1":
		want("Channel opening belongs to E2",d.channel_opening().is_empty())
		return
	var before:=d.snapshot()
	var offer:=d.channel_opening()
	want("missing ether only",offer.get("power"),9)
	want("opening is speculative",d.snapshot(),before)
	if offer.is_empty(): return
	var hero: Dictionary=d.heroes[0]
	var hp: int=hero.health
	hero.health=hp/2
	want("preserve life",d.channel_opening().is_empty())
	hero.health=hp
	var turns: int=hero.turns
	hero.turns=3
	want("opening turns only",d.channel_opening().is_empty())
	hero.turns=turns
	var restricted:=ELCombatSearch.think(d,{},true)
	want("hands off in creature-only combat",restricted.get("card")!="CHNL")
	ELCombatSearch.forget(d)
	var decision:=ELCombatSearch.think(d)
	want("pay for a summon on an empty board",decision.get("card"),"CHNL")
	want("pay the gap",decision.get("power"),9)
	want("legal payment",ELCombatSearch.apply(d,offer))
	want("paid nine",[hero.health,hero.mana],[34,9])
	want("already affordable",d.channel_opening().is_empty())
	var next:=ELCombatSearch.think(d)
	want("Mantis ready to summon",next.get("card"),"MTPT")
	want("legal summon",ELCombatSearch.apply(d,next))
	want("filled board",d.army(0).size(),1)
	want("no second payment",d.channel_opening().is_empty())
	ELCombatSearch.forget(d)

func opening_income() -> void:
	for first in 2:
		for left: String in ["D00", "D01"]:
			var players := [p.choice(left, 8), p.choice("D11", 8)]
			var options := {"players":players, "first_side":first, "card_ids":true}
			var d := ELAllodsDuel.new()
			want("starts in either seat", d.start(p, 344342, options))
			want("keeps supplied setup intact", not options.has("allods_opening"))
			want("only advanced pairs", d.setup.get("allods_opening"), left == "D01")
			for n in 6:
				var active: Dictionary = d.heroes[d.attacker]
				var bonus: bool = n in [1, 3] if left == "D01" else (n == 1 and d.second_battle())
				want("opening ether on turn %d" % n, active.mana - active.channels, int(bonus))
				if n == 0:
					var copy := d.search_copy()
					want("predict next opening", copy.end_phase())
					var snap := d.snapshot()
					var saved := ELAllodsDuel.new()
					want("save before receiving ether", saved.restore(p, {"format":"etherlords-duel", "version":1, "state":snap}))
					want("restored opening", saved.end_phase())
					want("AI predicts save", copy.heroes[1-first].mana, saved.heroes[1-first].mana)
					snap.setup.erase("allods_opening")
					var older := ELAllodsDuel.new()
					want("older save", older.restore(p, {"format":"etherlords-duel", "version":1, "state":snap}))
					want("older opening", older.end_phase())
					var second: Dictionary = older.heroes[1-first]
					want("old saves keep their opening", second.mana - second.channels, int(older.second_battle()))
				want("advance empty turn", d.end_phase())
	want("original in first seat", not ELAllodsDuel.paired_opening("PNameUSD", "D01"))
	want("original in second seat", not ELAllodsDuel.paired_opening("D01", "PNameUSD"))
	want("starter as opponent", not ELAllodsDuel.paired_opening("D01", "D00"))

func delayed_scores() -> void:
	var d := fresh()
	var target := spawn(d, 0, "IC11")
	want("empty starting score", d.delayed_worth(0), 0.0)
	play(d, "IS09", target)
	want("return worth a second cast", d.delayed_worth(0) > 0.8)
	d._enchant("IS09", 0, target, ELCatalog.rule(p, "IS09"))
	want("one return even with duplicate enchantment", d.delayed_worth(0), 1.04)
	d.creatures[target].origin = d.origin(target)
	d.creatures[target].owner = 1
	want("portal belongs to the original owner", d.delayed_worth(0), 1.04)
	want("stealing the wearer does not steal the return", d.delayed_worth(1), 0.0)
	d = fresh()
	play(d, "IE14")
	var empty := d.delayed_worth(0)
	spawn(d, 1, "IC01")
	want("screen a small attacker", d.delayed_worth(0) > empty)
	d = fresh()
	spawn(d, 0, "IC11")
	spawn(d, 1, "IC02")
	play(d, "IE15")
	var friendly := d.delayed_worth(0)
	spawn(d, 1, "IC09")
	want("ground enemies make Fire Wall safer", d.delayed_worth(0) > friendly)
	d = fresh()
	play(d, "IE11")
	want("Feeblemind hurts its target", d.delayed_worth(1) < 0.0)
	var before := d.delayed_worth(1)
	d.heroes[1].channels = 5
	d._give_card(1, "IC01")
	d._give_card(1, "IC02")
	var after := d.delayed_worth(1)
	want("Feeblemind hinders a multi-spell turn", after < before)
	d.heroes[1].hand = ["IC26", "IC27"]
	want("opposing card identities stay hidden", d.delayed_worth(1), after)
	# Cards that change no number on the table still have to look worth casting:
	# a card held in hand counts for about 0.8.
	for code: String in ["IE08", "IE12", "IE13", "IE16", "IE20", "IL11"]:
		if not p.definitions.has(code): continue
		d = fresh()
		var wearer := spawn(d, 0, "IC26")
		spawn(d, 1, "IC13")
		play(d, code, wearer)
		want(code + " seen by the computer", d.delayed_worth(0) > 0.8)
		d._enchant(code, 0, wearer, ELCatalog.rule(p, code))
		want(code + " second copy adds nothing", d.delayed_worth(0) < 2.0)
	d = fresh()
	var foe := spawn(d, 1, "IC14")
	play(d, "IE18", foe)
	want("Deceleration hurts a First Striker", d.delayed_worth(1) < -0.8)
	var single := fresh()
	var double := fresh()
	for table: ELAllodsDuel in [single, double]:
		spawn(table, 0, "IC26")
		spawn(table, 1, "IC26")
	play(single, "IE10", 3)
	play(double, "IE10+DU", 3)
	want("a longer Paralyse is worth more", double.delayed_worth(1) < single.delayed_worth(1))
	play(double, "IS10+DU", 2)
	want("a longer Invisibility is worth more", double.delayed_worth(0) > 0.8)
	single = fresh()
	double = fresh()
	for table: ELAllodsDuel in [single, double]:
		for i in 2: spawn(table, 1, "IC07")
	play(single, "IE15")
	play(double, "IE15+EF")
	want("a stronger Fire Wall is worth more", double.delayed_worth(0) > single.delayed_worth(0))

## Two positions from guided games. Both interactions matter late in a duel,
## especially when a creature's current health changes the correct guard.
func late_turns() -> void:
	var d:=fresh()
	var giant:=spawn(d,0,"IC26")
	play(d,"IE14")
	play(d,"IE14")
	d.end_phase()
	d.heroes[1].mana=15
	var g:=d.next_id
	play(d,"IC17")
	want("fresh Golem has no orders",not d.can_attack(g))
	for item in ["IE01","IE06","IE03","IE02"]:
		play(d,item,g)
	want("equipped Golem",[d.heroes[1].mana,d.creatures[g].power,d.creatures[g].toughness],[0,8,10])
	want("Gauntlets give immediate orders",d.toggle_attack(g))
	d.end_phase()
	var before: int=d.heroes[0].health
	play(d,"IS05+EF")
	play(d,"IS05")
	want("Hide absorbed one of six",d.creatures[g].damage,5)
	want("Cyclops guards",d.assign_block(giant,g))
	d.end_phase()
	want("Golem beat Cyclops through two Barriers",d.creatures.has(g) and not d.creatures.has(giant))
	want("blocked Lightning still hit hero",d.heroes[0].health,before-3)
	want("Golem still available",d.ready(g))

	d=fresh()
	d.heroes[1].health=6
	var unicorn:=spawn(d,0,"IC23")
	var sentry:=spawn(d,0,"IC25")
	var marksman:=spawn(d,0,"IC20")
	var archer:=spawn(d,0,"IC09",true)
	var troll:=spawn(d,1,"IC21")
	var deer:=spawn(d,1,"IC04")
	var guard:=spawn(d,1,"IC20")
	want("shot wounds Troll",d.use_ability(marksman,"island_bolt",troll))
	play(d,"IS01",deer)
	for id in [unicorn,sentry,archer]:
		want("Sentry lets the Archer join",d.toggle_attack(id))
	d.end_phase()
	want("Troll takes the smaller hit",d.assign_block(troll,sentry))
	want("the Deer takes the Unicorn",d.assign_block(deer,unicorn))
	want("hold Banshee for Archer",d.assign_block(guard,archer))
	d.end_phase()
	want("six health held",d.heroes[1].health,6)
	want("wounded Troll and Banshee stayed",d.creatures.has(troll) and d.creatures.has(guard))
	want("Sentry and Archer fell",not d.creatures.has(sentry) and not d.creatures.has(archer))
	want("only Deer traded for Unicorn's attack",not d.creatures.has(deer) and d.creatures.has(unicorn))

func enchanted(d: ELAllodsDuel, code: String, by: int, on: int) -> void:
	d._enchant(code,by,on,ELCatalog.rule(p,code))

## Declares every attacker, then the guards as [guard, attacker], and fights.
func fight(d: ELAllodsDuel, attackers: Array, guards: Array) -> void:
	for id: int in attackers: want("fight attack",d.toggle_attack(id))
	d.end_phase()
	for pair: Array in guards: want("fight guard",d.assign_block(pair[0],pair[1]))
	d.end_phase()

## Each case here once read differently on the card and on the table.
func printed_text() -> void:
	# "to a minimum of 0" applies after every bonus, never before one.
	var d:=fresh()
	var hyena:=spawn(d,1,"IC30")
	d._grow(hyena,3)
	enchanted(d,"IE09",0,hyena)
	enchanted(d,"IE09",0,hyena)
	want("two Weaken Blows on a grown Hyena",d.creatures[hyena].power,1)
	d=fresh()
	var goblin:=spawn(d,0,"IC01")
	spawn(d,0,"IC05")
	d.toggle_attack(goblin)
	d.end_phase()
	play(d,"IS07")
	want("Doll on a led Goblin",d.creatures[goblin].power,0)
	if p.id=="el2":
		# Growth is part of the body. The Colourless Plane does not undo it.
		d=fresh()
		hyena=spawn(d,1,"IC30")
		d._grow(hyena,3)
		d._damage(hyena,2)
		d.plane_change(hyena,true)
		want("wounded grown Hyena survives the plane",d.creatures.has(hyena))
	# The Hide takes one point, and a strong attacker pays that point.
	d=fresh()
	var cyclops:=spawn(d,0,"IC26")
	var guard:=spawn(d,1,"IC07")
	enchanted(d,"IE02",1,guard)
	fight(d,[cyclops],[[guard,cyclops]])
	want("8 power kills a 2/2 in a Hide",d.creatures.has(guard),false)
	want("trample left after the Hide",d.heroes[1].maximum-d.heroes[1].health,5)
	d=fresh()
	cyclops=spawn(d,0,"IC26")
	guard=spawn(d,1,"IC07")
	var other:=spawn(d,1,"IC07")
	enchanted(d,"IE02",1,guard)
	d._temporary(cyclops,-3)
	fight(d,[cyclops],[[guard,cyclops],[other,cyclops]])
	want("5 power through 2+1 and 2",[d.creatures.has(guard),d.creatures.has(other),d.heroes[1].maximum-d.heroes[1].health],[false,false,0])
	# "A creature it wounds": a point the Hide stopped wounds nobody.
	d=fresh()
	var spider:=spawn(d,0,"IC10")
	guard=spawn(d,1,"IC26")
	enchanted(d,"IE02",1,guard)
	fight(d,[spider],[[guard,spider]])
	want("Hide stops the Spider's bite",d.creatures.has(guard))
	d=fresh()
	spider=spawn(d,0,"IC10")
	guard=spawn(d,1,"IC26")
	fight(d,[spider],[[guard,spider]])
	want("Spider's bite without a Hide",d.creatures.has(guard),false)
	# Shown power follows orders and wounds as they change.
	d=fresh()
	goblin=spawn(d,0,"IC01")
	d.toggle_attack(goblin)
	play(d,"IC05")
	want("Pack Leader cast after the declaration",d.creatures[goblin].power,2)
	d=fresh()
	goblin=spawn(d,0,"IC01")
	guard=spawn(d,1,"IC07")
	other=spawn(d,1,"IC07")
	enchanted(d,"IE13",1,guard)
	enchanted(d,"IE08",1,other)
	d.toggle_attack(goblin)
	d.end_phase()
	d.assign_block(guard,goblin)
	want("Eagle Sight on guard",d.creatures[guard].power,3)
	d.use_ability(other,"island_bow",goblin)
	want("Eagle Sight after the attacker fell",d.creatures[guard].power,2)
	if p.lia:
		d=fresh()
		var boar:=spawn(d,1,"IL02")
		play(d,"IS01",boar)
		want("wounded Pyatak shows its power",d.creatures[boar].power,6)
		# Its attacker strikes first. A wound from that blow comes too late:
		# 3 power leaves the Armadillo Mother standing, 6 would not.
		d=fresh()
		boar=spawn(d,1,"IL02")
		var mother:=spawn(d,0,"IC16")
		fight(d,[mother],[[boar,mother]])
		want("a wound from the fight itself is too late",[d.creatures.has(boar),d.creatures.has(mother)],[true,true])
		# Wounded by the Barrier before the blows, it does get the bonus.
		d=fresh()
		boar=spawn(d,0,"IL02")
		enchanted(d,"IE14",1,1)
		fight(d,[boar],[])
		want("wounded before the blows",d.heroes[1].maximum-d.heroes[1].health,6)
	# Extra Area picks no target, so a magic screen does not matter.
	d=fresh()
	guard=spawn(d,1,"IC07")
	other=spawn(d,1,"IC01")
	enchanted(d,"ETAM",1,guard)
	want("screened creature cannot be chosen",d.valid_targets("IS02").has(guard),false)
	play(d,"IS02+AR")
	want("Extra Area rests a screened creature",[d.creatures[guard].resting,d.creatures[other].resting],[true,true])
	# The guard blocked and lived, however its attacker died.
	d=fresh()
	goblin=spawn(d,0,"IC01")
	guard=spawn(d,1,"IC07")
	enchanted(d,"IE04",1,guard)
	enchanted(d,"IE14",1,1)
	d.heroes[1].health-=5
	fight(d,[goblin],[[guard,goblin]])
	want("Helm pays when the Barrier strikes first",d.heroes[1].maximum-d.heroes[1].health,3)
	originals()

## Island text against cards from the two Etherlords games.
func originals() -> void:
	# A death wave is a creature's power, even when a sorcery set it off.
	var d:=mixed("PNameR3")
	var horror:=spawn(d,1,"WKHR")
	var ally:=spawn(d,0,"IC26")
	enchanted(d,"IE12",0,ally)
	d.creatures[horror].damage=d.creatures[horror].toughness-1
	play(d,"IS01",horror)
	want("Walking Horror's wave is no sorcery",d.creatures[ally].damage,3)
	# The Black ghosts are undead.
	d=mixed("PNameB3")
	ally=spawn(d,0,"IC26")
	var ghost:=spawn(d,1,"WRSP")
	if p.lia: enchanted(d,"IL10",0,ally)
	d.toggle_attack(ally)
	d.end_phase()
	want("ghost and Dead Man",d.block_problem(ghost,ally).is_empty(),not p.lia)
	# Banshee Cloak: the button and the rules agree.
	d=mixed("PNameR3",0)
	var priest:=spawn(d,0,"PTRS")
	ally=spawn(d,1,"IC26")
	enchanted(d,"IE01",1,ally)
	var power: String=d.abilities(priest).filter(func(a: Dictionary):return a.target=="enchantment")[0].key
	var bones: int=d.creatures[ally].enchantments[0].id
	want("dispel offered without a Cloak",d.ability_accepts_enchantment(priest,power,ally,bones))
	enchanted(d,"IE20",1,ally)
	want("dispel not offered on a Cloak",d.ability_accepts_enchantment(priest,power,ally,bones),false)
	want("dispel refused on a Cloak",d.use_ability(priest,power,ally,bones),false)
	if p.id=="el1":
		# First-game masteries answer every dispel, the island's own included.
		for code: String in ["IS18","IS19","IS20"]:
			d=mixed("PNameUSD")
			d.heroes[1].spec="ETEN"
			d.heroes[1].spec_level=20
			ally=spawn(d,0,"IC26")
			var curse: String="IE11" if code=="IS20" else "IE09"
			var on: int=0 if code=="IS20" else ally
			enchanted(d,curse,1,on)
			play(d,code,-1 if code=="IS20" else ally,d.entity(on).enchantments[0].id if code=="IS19" else -1)
			want(code+" lifts the curse",d.entity(on).enchantments,[])
			want(code+" and Eternal Enchantment returns it",d.heroes[1].hand,[curse])
	else:
		# A rune is a way to cast a spell: a copy in the hand is the spell, with
		# the rune still on it.
		d=fresh()
		d._give_card(0,"IE10+TG")
		want("woven rune",[d.heroes[0].hand,d.rune_at(0,0)],[["IE10"],"IE10+TG"])
