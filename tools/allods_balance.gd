extends SceneTree
## Worker for tools/allods_balance.py. Runs the game's ordinary Godot rules
## search on both sides, with the same deterministic position budget.
## No approximated exchanges, injected cards or privileged expansion player.
var p: ELAllodsProfile
var pool: Dictionary={}
var budget:=80
var limit:=80
var traces:=false
var plan: Dictionary={}
var data_file: FileAccess
var overrides: Dictionary={}
var failed:=false

## A campaign hero may own a rune for every card, a duel deck holds five.
class ManyRunes extends ELAllodsProfile:
	func _runes_match(choice_data: Dictionary, cards: Array) -> bool:
		return fitting(choice_data.get("formulas",[]),cards).size()==choice_data.get("formulas",[]).size()

func _initialize() -> void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=2:
		printerr("Pass jobs.json and output.jsonl after --")
		quit(2)
		return
	plan=JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	var mounts: Variant=JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json"))
	budget=int(plan.get("budget",80))
	# Also applies to a fresh request after reconsidering a block. Without
	# these defaults that rare retry would use the live game's time limit.
	ELCombatSearch.original_budget=budget
	ELCombatSearch.search_ms=0
	if plan.get("smart",false): ELCombatSearch.smart_budget=budget
	limit=int(plan.get("limit",80))
	traces=bool(plan.get("traces",false))
	var edition:=str(plan.edition)
	var base:=ELProfile.new()
	if mounts is not Dictionary or not base.mount(edition,str(mounts.get(edition,""))):
		printerr("Host unavailable ",edition)
		quit(2)
		return
	p=ManyRunes.new() if plan.get("tuning",{}).get("campaign",false) else ELAllodsProfile.new()
	var roots:=ELAllodsProfile.paths(base)
	if not p.open(base,roots,plan.with_lia) or p.lia!=plan.with_lia:
		printerr(p.error,p.add_on_error)
		quit(2)
		return
	for preset: Dictionary in ELDuelPresets.shipped(p): pool[preset.id]=preset
	overrides=plan.get("tuning",{})
	for k: String in overrides.get("cards",{}):
		var c: Dictionary=overrides.cards[k]
		if c.has("cost"):
			p.tables.CombatSpells[k].Cost=int(c.cost)
			p.tables.CombatSpells[k].OriginalCost=int(c.cost)
		if c.has("damage"):
			p.definitions[k]=p.definitions[k].duplicate()
			p.definitions[k].damage=int(c.damage)
		if p.tables.CombatCreatures.has(k):
			if c.has("power"): p.tables.CombatCreatures[k].Power=int(c.power)
			if c.has("toughness"): p.tables.CombatCreatures[k].Toughness=int(c.toughness)
		else:
			var rule: Dictionary=p.tables.CombatSpells[k].AllodsRule
			for field in ["power","toughness"]:
				if c.has(field): rule[field]=int(c[field])
			if c.has("both"):
				if c.both: rule.phase="both"
				else: rule.erase("phase")
				p.tables.CombatSpells[k].UseIn="Both" if c.both else "Attack"
	data_file=FileAccess.open(args[1],FileAccess.WRITE)
	if not data_file:
		quit(2)
		return
	# The reporter needs the words and prices of the runes' versions.
	var words:=args[1].get_base_dir().path_join("versions-%s.json"%edition)
	if not FileAccess.file_exists(words):
		var known:={}
		for code: String in p.versions: known[code]={"spell":ELAllodsProfile.base(code),"name":p.rune_caption(code),"cost":int(p.table("CombatSpells")[code].Cost),"text":p.versions[code].text}
		var list:=FileAccess.open(words,FileAccess.WRITE)
		if list: list.store_string(JSON.stringify(known))
	var started:=Time.get_ticks_msec()
	var done:=0
	for job: Array in plan.jobs:
		if failed: break
		for first in 2:
			var result:=battle(job,first)
			data_file.store_line(JSON.stringify(result))
			data_file.flush()
			done+=1
			if failed: break
		if done%32==0: print(edition," ",done," matches, ",Time.get_ticks_msec()-started," ms")
	data_file.close()
	print(edition," finished ",done," matches in ",Time.get_ticks_msec()-started," ms")
	quit(1 if failed else 0)

## The computer is shy of paying health for ether. With the tuning "thrift" the
## left hero takes Economy's price whenever he keeps that share of his health.
func _save_ether(d: ELAllodsDuel, cmd: Dictionary) -> void:
	if cmd.get("kind")!="cast" or int(cmd.get("power",0))!=0: return
	var version:=d.rune_at(0,int(cmd.index))
	if ELAllodsRunes.kind(version)!="IREN" or not d.version_error(int(cmd.index),version).is_empty(): return
	if d.heroes[0].health-ELAllodsRunes.toll(int(p.tables.CombatSpells[ELAllodsRunes.base(version)].Cost))>=d.heroes[0].maximum*float(overrides.thrift): cmd.power=ELAllodsDuel.RUNE_STEP*ELAllodsRunes.number("EN")

func options(key: String, level: int, mode: String) -> Dictionary:
	var result: Dictionary
	if p.books.has(key):
		var slots:=p.deck_slots(key)
		for swap: Array in overrides.get("books",{}).get(key,[]):
			var idx:=slots.find(swap[0])
			if idx<0: continue
			slots[idx]=swap[1]
		var runes: Array=overrides.get("formulas",{}).get(key,p.books[key].recipes).duplicate()
		runes.assign(ELAllodsProfile.fitting(runes,slots))
		result=p.choice(key,level,slots,runes if mode!="plain" else [])
	else:
		result=ELDuelPresets.choice(p,pool[key])
	if p.books.has(key) and overrides.get("skills",{}).has(key):
		result.skills={}
		for code: String in overrides.skills[key]: result.skills[code]=int(overrides.skills[key][code])
	if p.books.has(key) and overrides.get("untrained",false):
		result.skills={"PRVD":0} if p.id=="el2" and level>=6 else {}
	if mode in ["even","plain","cross","control"]:
		result.level=level
		result.skills={"PRVD":0} if p.id=="el2" and level>=6 else {}
		result.specialization="NONE"
		result.erase("artifacts")
		result.erase("rune_uses")
		if result.has("deck"): result.cards=ELCatalog.deck(p,result.deck)
		result.erase("deck")
	return result

func battle(job: Array, first: int) -> Dictionary:
	var key:=str(job[0])
	var other:=str(job[1])
	var seed_value:=int(job[2])
	var mode:=str(job[3])
	var level:=int(job[4])
	if level<1: level=int(pool[other].level)
	var choices:=[options(key,level,mode),options(other,level,mode)]
	var d:=ELAllodsDuel.new()
	var record:={"edition":p.id,"left":key,"right":other,"first":first,"seed":seed_value,"mode":mode,"level":level}
	if not d.start(p,seed_value,{"players":choices,"first_side":first,"card_ids":true}):
		record.error=d.error
		printerr(record)
		failed=true
		return record
	if plan.get("smart",false): d.smart_sides.assign([0,1])
	record.smart=bool(plan.get("smart",false))
	record.budget=budget
	record.levels=[d.heroes[0].level,d.heroes[1].level]
	var cycles_start:=ELPracticeAI.cycles
	var steps:=0
	var positions:=0
	var verified:=0
	var plays:=[[],[]]
	var starts:=[0,0]
	var idle:=[0,0]
	var choices_at_start:=[0,0]
	var no_body:=[0,0]
	var late:=[0,0]
	var high:=[0,0]
	var defences:=[0,0]
	var blocks:=[0,0]
	var strikes:=[0,0]
	var power_uses:=[0,0]
	var first_body:=[0,0]
	var first_attack:=[0,0]
	var pay:=[0,0]
	var available:=[0,0]
	var lead:=0
	var changes:=0
	var trace: Array=[]
	var stamp:=-1
	var deficit:=[0,0]
	var consecutive:=[0,0]
	var longest:=[0,0]
	var last_phase:=-1
	var phase_steps:=0
	var spell_or_attack:=false
	var since_event:=0
	var worst_drop:=[0,0]
	var before:=[d.heroes[0].health,d.heroes[1].health]
	var moments:=Moments.new()
	var regular_sequence:=[[],[]]
	while d.phase!=ELDuel.Phase.FINISHED and d.turn_serial<=limit and steps<500:
		var side:=d.active_side()
		var h: Dictionary=d.heroes[side]
		if stamp!=d.turn_serial:
			stamp=d.turn_serial
			phase_steps=0
			spell_or_attack=false
			starts[side]+=1
			var unique:={}
			var units:=false
			for i in h.hand.size():
				var c: String=h.hand[i]
				if not unique.has(c) and d.can_cast_from_hand(i): unique[c]=true
				if d.is_summon(c) and d.cost(c)<=h.mana: units=true
			if unique.size()>=2: choices_at_start[side]+=1
			if starts[side]<=3 and d.army(side).is_empty() and not units: no_body[side]+=1
			if h.mana>=6: high[side]+=1
			available[side]+=h.mana
			regular_sequence[side].append([])
		var attack:=d.phase==ELDuel.Phase.ATTACK
		if last_phase!=stamp*2+d.phase:
			last_phase=stamp*2+d.phase
			moments.read_hand(d,side)
		phase_steps+=1
		var ask:=ELCombatSearch.request(d)
		ask.original_budget=budget
		ask.deadline_usec=0
		var stats:={}
		var cmd:=ELCombatSearch.think(d,stats,false,ask)
		positions+=int(stats.get("positions",0))
		if side==0 and overrides.has("thrift"): _save_ether(d,cmd)
		var previous:=int(h.mana)
		var serial:=d.accepted_serial
		moments.before(d,cmd,side)
		ELPracticeAI.send(d,cmd,false,ask)
		moments.after(d,stamp)
		if phase_steps>72 or d.accepted_serial==serial or ELPracticeAI.refused or ELPracticeAI.empty:
			record.error="Rejected / stalled %s %s" % [cmd,d.error]
			record.accepted=d.accepted.slice(-16)
			printerr(record)
			failed=true
			return record
		cmd=d.accepted.back()
		if traces:
			trace.append([stamp,side,cmd,previous,h.mana,d.heroes[0].health,d.heroes[1].health,d.history.slice(since_event)])
			since_event=d.history.size()
		if cmd.kind!="end_phase":
			pay[side]+=maxi(0,previous-int(h.mana))
			if attack: spell_or_attack=true
		match cmd.kind:
			"cast":
				var card: String=cmd.card
				if int(cmd.power)>=ELAllodsDuel.RUNE_STEP: card=ELAllodsRunes.dressed(card,ELAllodsRunes.by_number(int(cmd.power)/ELAllodsDuel.RUNE_STEP))
				plays[side].append(card)
				if attack: regular_sequence[side].back().append(card)
				if d.printed(card)>=6: late[side]+=1
				if not attack: defences[side]+=1
				if d.is_summon(card) and first_body[side]==0: first_body[side]=starts[side]
			"attack":
				strikes[side]+=1
				if first_attack[side]==0: first_attack[side]=starts[side]
			"block": blocks[side]+=1
			"ability": power_uses[side]+=1
			"end_phase":
				if attack:
					if not spell_or_attack:
						idle[side]+=1
						consecutive[side]+=1
						longest[side]=maxi(longest[side],consecutive[side])
					else: consecutive[side]=0
		if d.turn_serial!=stamp or d.phase==ELDuel.Phase.FINISHED:
			if plan.get("verify",false) and d.phase!=ELDuel.Phase.FINISHED:
				var reload:=ELAllodsDuel.new()
				var text:=JSON.stringify(d.snapshot(),"",true,true)
				var doc:={"format":"etherlords-duel","version":1,"state":JSON.parse_string(text)}
				if not reload.restore(p,doc) or JSON.stringify(reload.snapshot(),"",true,true)!=text:
					record.error="Turn %d save mismatch %s"%[stamp,reload.error]
					printerr(record)
					failed=true
					return record
				verified+=1
			var diff:=int(d.heroes[0].health)-int(d.heroes[1].health)
			if signi(diff)!=lead and diff!=0:
				if lead!=0: changes+=1
				lead=signi(diff)
			deficit[0]=maxi(deficit[0],-diff)
			deficit[1]=maxi(deficit[1],diff)
			for i in 2:
				worst_drop[i]=maxi(worst_drop[i],before[i]-d.heroes[i].health)
				before[i]=d.heroes[i].health
		steps+=1
	record.merge({"cycles":ELPracticeAI.cycles-cycles_start,"winner":d.winner,"turns":d.turn_serial,"cap":d.phase!=ELDuel.Phase.FINISHED,"hp":before,
		"steps":steps,"positions":positions,"verified":verified,"bodies":first_body,"attacks":first_attack,"plays":plays,"starts":starts,
		"idle":idle,"longest":longest,"options":choices_at_start,"early_empty":no_body,"late":late,"high":high,
		"defence":defences,"blocks":blocks,"swings":strikes,"abilities":power_uses,"spent":pay,"available":available,
		"changes":changes,"deficit":deficit,"burst":worst_drop,"sequence":regular_sequence,"moments":moments.counts,"held":[moments.in_hand[0].keys(),moments.in_hand[1].keys()],
		"playable":[moments.legal[0].keys(),moments.legal[1].keys()]})
	if traces: record.trace=trace
	return record

## Track opportunities separately from purchases and actual board events.
## A return to hand counts only after a real death. A doubled Unicorn bolt,
## a wounded Pyatak, etc. must be played in the relevant board state.
class Moments:
	var counts:=[{},{}]
	var in_hand:=[{},{}]
	var legal:=[{},{}]
	var last_shot:={}
	var arrived:={}
	var ids:={}
	var history_index:=0

	func mark(side: int, code: String) -> void:
		if side in [0,1]: counts[side][code]=counts[side].get(code,0)+1

	func read_hand(d: ELAllodsDuel, side: int) -> void:
		var h: Dictionary=d.heroes[side]
		for i in h.hand.size():
			var code: String=h.hand[i]
			if not d.island(code): continue
			in_hand[side][code]=true
			if not legal[side].has(code) and d.can_cast_from_hand(i): legal[side][code]=true
		if d.phase==ELDuel.Phase.DEFENCE and not d.attacks.is_empty():
			for defender: Dictionary in d.army(side):
				if d._enchantment_count(defender.id,"IE08"):
					mark(side,"bow_equipped")
					if d.can_use_ability(defender.id,"island_bow"): mark(side,"bow_ready")
				if d._enchantment_count(defender.id,"IE04") and d.ready(defender.id):
					mark(side,"helm_ready")
					if h.health<h.maximum: mark(side,"helm_wounded")
		if d.phase==ELDuel.Phase.DEFENCE and d.attacks.size()>0 and h.hand.has("IS05"):
			mark(side,"lightning_held")
			if h.mana>=d.cost("IS05"): mark(side,"lightning_funded")

	func before(d: ELAllodsDuel, cmd: Dictionary, side: int) -> void:
		if cmd.get("kind")=="end_phase" and d.phase==ELDuel.Phase.ATTACK:
			for id: int in d.attacks:
				var c: Dictionary=d.creatures[id]
				if arrived.get(id,-1)==d.turn_serial:
					if d._enchantment_count(id,"IE06"): mark(side,"fresh_gloves")
					mark(side,"haste")
				if c.card=="IC17": mark(side,"golem")
				if c.get("scroll",-1)==d.turn_serial: mark(side,"scroll")
				if c.card=="IL02" and c.damage>0: mark(side,"boar")
				if d.has_flag(id,"Fly"): mark(side,"air")
				if d._enchantment_count(id,"IE19") and d.attacks.size()==1: mark(side,"quiet")
				if d._enchantment_count(id,"IL10"): mark(side,"disguised")
				if d._enchantment_count(id,"IE03"): mark(side,"spear")
		if cmd.get("kind")=="end_phase" and d.phase==ELDuel.Phase.DEFENCE:
			for id: int in d.blocks:
				if d._enchantment_count(id,"IE04"): mark(side,"helm_block")
		if cmd.get("kind")!="cast": return
		var target: int=cmd.get("target",-1)
		var code: String=d.heroes[side].hand[cmd.index]
		if d.island(code) and int(cmd.get("power",0))>0: code="IR%02d"%int(cmd.power)
		if code=="IC11": mark(side,"ally" if target>=2 else "self")
		if code=="IC23" and d.creatures.get(target,{}).get("resting",false): mark(side,"double_bolt")
		if ELAllodsProfile.base(code)=="IS05" and d.attacks.size()>=2: mark(side,"lightning_mass")
		if code=="IS07" and d.attacks.size()>=2: mark(side,"doll_mass")
		if code=="IS20":
			for h: Dictionary in d.heroes:
				if h.enchantments.any(func(e: Dictionary):return e.owner!=side and d.dispellable(h.id,e,true)):
					mark(side,"unlocked")
					break
		if d.heroes[side].get("claw",-1)==d.turn_serial and d.printed(ELAllodsProfile.base(code))>=5:
			mark(side,"discount")

	func after(d: ELAllodsDuel, stamp: int) -> void:
		for i in range(history_index,d.history.size()):
			var event: Dictionary=d.history[i]
			var card:=str(event.get("card",""))
			var source:=str(event.get("source_card",""))
			var target:=int(event.get("target",-1))
			var side:=int(event.get("side",-1))
			match event.kind:
				"summon":
					var c: Dictionary=event.creature
					arrived[c.id]=stamp
					ids[c.id]=int(c.owner)
				"draw":
					if source=="IS09": mark(side,"portal")
					if source=="IL09": mark(side,"rod")
					if event.get("island_gift",false): mark(side,"loot")
				"island_buff":
					if card=="IC30": mark(ids.get(target,-1),"hyena")
					if card=="IL01": mark(ids.get(target,-1),"rat")
				"ability":
					if event.get("ability")=="island_bow": mark(side,"bow")
					if event.get("ability")=="island_bolt":
						var id: int=event.source
						mark(side,"bolt")
						if last_shot.get(id,-1)==stamp: mark(side,"volley")
						last_shot[id]=stamp
				"heal":
					if card=="IE04": mark(target,"helm")
				"trigger":
					if card=="IE03" and target in [0,1]: mark(1-target,"shock")
					if card=="IE14": mark(d.attacker if d.turn_serial!=stamp else 1-d.attacker,"barrier")
		history_index=d.history.size()
