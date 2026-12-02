extends "res://../tools/duel_rules_check.gd"
## Independent ABI13 parity checks for accepted casting/payment audit fixes.
## Includes the user-approved recovery for FLIC/GIFT/OCLV target loss.
var assertions := 0
var failures: Array[String] = []
var reports: Array[Dictionary] = []

func _expect(ok: bool, label: String) -> void:
	assertions += 1
	if not ok:
		failures.append(profile.id+": "+label)
		push_error(failures.back())

func _casting_fixture(hand: Array, units: Array = [], own: Dictionary = {}, foe: Dictionary = {}) -> ELDuel:
	var a := {"health":20,"maximum":30,"mana":50,"channels":5,"hand":hand,"skills":{},"spec":"NONE","luck":0,"suppression":0}
	var b := {"health":20,"maximum":30,"mana":50,"channels":5,"hand":[],"skills":{},"spec":"NONE","luck":0,"suppression":0}
	a.merge(own,true);b.merge(foe,true)
	var d := Fixtures.build(profile,{"rng":212,"heroes":[a,b],"creatures":units})
	_expect(d != null,"fixture "+str(hand))
	if d != null: d.searching = true
	return d

func _cast_command(index := 0, target := -1, power := 0) -> Dictionary:
	return {"kind":"cast","index":index,"target":target,"grave":-1,"power":power}

func _ability_command(d: ELDuel, id: int, effect: String, target := -1, amount := -1) -> Dictionary:
	for a: Dictionary in d.abilities(id):
		if a.get("effect",a.key) == effect:
			return {"kind":"ability","id":id,"key":a.key,"target":target,"choice":-1,"amount":amount}
	return {}

func _run_case(d: ELDuel, name: String, command: Dictionary, move: Array = [], next_command: Dictionary = {}, next_move: Array = []) -> Dictionary:
	var start := d.search_copy()
	var before := _board(start)
	if move.is_empty(): move = _native_command(start,command)
	_expect(not command.is_empty() and not move.is_empty(),name+" command encoded")
	if command.is_empty() or move.is_empty(): return {}
	_expect(ELCombatSearch.apply(d,command),name+" live accepts: "+d.error)
	var moves: Array = [move]
	if not next_command.is_empty():
		_expect(ELCombatSearch.apply(d,next_command),name+" live accepts continuation: "+d.error)
		moves.append(next_move)
	var model := ELCombatBrain.fight(_context(start.active_side()),start,4,moves)
	_expect(not model.is_empty(),name+" native supplies result")
	if model.is_empty(): return {}
	_expect(int(model.get("limit",-1)) == 0,name+" native models completely")
	_expect(int(model.played) == moves.size(),name+" native accepts command line")
	var differences := _compare(d,model,before,true)
	# The shared comparer covers original creatures. Also compare creatures
	# created by Clone and Redeemer, whose native IDs are negative ordinals.
	var live_new: Array = []
	var model_new: Array = []
	for id: int in d.creatures:
		if not start.creatures.has(id):
			var c: Dictionary = d.creatures[id]
			live_new.append([int(c.power),int(c.toughness),int(c.damage),bool(c.resting)])
	for id: int in model.units:
		if id < 0 and int(model.units[id]) >= 0:
			var stats: Dictionary = model.stats[id]
			model_new.append([int(stats.power),int(stats.toughness),int(model.units[id]),bool(model.resting[id])])
	live_new.sort();model_new.sort()
	if live_new != model_new: differences.append("new creatures live="+str(live_new)+" native="+str(model_new))
	_expect(differences.is_empty(),name+": "+str(differences))
	if not differences.is_empty():
		reports.append({"edition":profile.id,"case":name,"move":move,"differences":differences,"live_health":[d.heroes[0].health,d.heroes[1].health],"native_health":model.health,"live_mana":[d.heroes[0].mana,d.heroes[1].mana],"native_mana":model.ether})
	return model

func _initialize() -> void:
	# Use the known forecast for this single-card deterministic draw control.
	ELCombatBrain.fight_blind = false
	ELCombatSearch.smart_engine_blind = false
	_expect(ELCombatBrain.VERSION == 13,"ABI13 selected")
	for edition: String in ["el1","el2"]:
		profile = ELProfile.new()
		_expect(profile.mount(edition,"C:/Program Files (x86)/Steam/steamapps/common/"+("Etherlords" if edition=="el1" else "Etherlords II")),edition+" data mount")
		_targets()
		_payments()
		_approved_target_loss()
		if edition == "el2":
			_second()
			_cruel()
	print("AUDIT_NATIVE_CASTING ",assertions," checks, ",failures.size()," failures")
	print(JSON.stringify({"failures":failures,"reports":reports}))
	quit(0 if failures.is_empty() else 1)

func _approved_target_loss() -> void:
	var spells: Array = ["FLIC","GIFT","OCLV"] if profile.id=="el2" else ["FLIC"]
	for spell: String in spells:
		for survives: bool in [false,true]:
			var label := "approved "+spell+(" survivor" if survives else " lost")
			var trap := profile.id=="el2" and String(profile.table("CombatSpells")[spell].Class)=="Sorcery"
			var d := _casting_fixture([spell,"ZAPP"],[{"owner":0,"card":"TIWR","damage":1,"enchantments":["REDR"]}],
				{"enchantments":["MNTH"],"spec":"CEXC","spec_level":20,"level":20,"luck":3},{"enchantments":["OST3"] if trap else []})
			if survives: _expect(d.cast_free(0,"SHSK",[2],false),label+" Shell Skin setup")
			d.rng_state=212
			d.heroes[0].deck=["STRT"];d.heroes[0].spell_uses=[1];d.setup.puzzle_fixed_hands=false
			d.expected_specs=true;d.fair_specs=true
			var command := _cast_command(0,2)
			var move: Array = []
			if spell=="FLIC":
				for e: Dictionary in d.creatures[2].enchantments:
					if e.card=="REDR":
						command.grave=int(e.id)
						move=[3,0,0,ELCombatBrain.enchantment_name(d,2,e)]
			var base := d.cost(spell)
			var extra := int(profile.table("CombatSpells").REDR.Cost) if spell=="FLIC" and survives else 0
			var following := d.cost("ZAPP")
			# Two fair CEXC trials draw once. The second spell therefore proves
			# that the first completed its post-cast hook even with no target.
			_run_case(d,label,command,move,_cast_command(0,1),[3,1,-2,0])
			var expected_hand: Array = ["TIWR","STRT"] if spell=="OCLV" and survives else ["STRT"]
			_expect(d.heroes[0].hand==expected_hand,label+" spends cast, keeps CEXC and never duplicates target")
			_expect(d.heroes[0].mana==50-base-extra-following and d.heroes[0].health==20-extra-following,label+" actual payment")
			_expect(d.heroes[0].grave==([] if survives else ["TIWR"]),label+" grave result")
			if not survives or spell=="OCLV": _expect(not d.creatures.has(2),label+" stays removed")
			elif spell=="GIFT": _expect(d.creatures.has(2) and d.creatures[2].owner==1 and d.origin(2)==1,label+" permanent transfer control")
			else: _expect(d.creatures.has(2) and not d.creatures[2].enchantments.any(func(e: Dictionary) -> bool: return e.card=="REDR"),label+" dispel control")
			if trap:
				var redeemers := d.army(1).filter(func(c: Dictionary) -> bool: return c.card=="OSJ3")
				_expect(redeemers.size()==1 and redeemers[0].power==base+extra,label+" Redeemer only counts paid ether")
	if profile.id!="el2": return
	var taxed := _casting_fixture(["FLIC"],[{"owner":0,"card":"TIWR","enchantments":["REDR"]}],{"enchantments":["MNTH","LSWR"]},{"enchantments":["OST3"]})
	var selected: Dictionary = taxed.creatures[2].enchantments[0]
	var taxed_command := _cast_command(0,2)
	taxed_command.grave=int(selected.id)
	_run_case(taxed,"approved FLIC retains paid Ward tax",taxed_command,[3,0,0,ELCombatBrain.enchantment_name(taxed,2,selected)])
	_expect(taxed.heroes[0].mana==46 and taxed.heroes[0].hand.is_empty() and taxed.heroes[0].grave==["TIWR"],"FLIC retains ordinary tax while skipping unavailable surcharge")
	if profile.id=="el2": _expect(taxed.army(1).size()==1 and taxed.army(1)[0].power==4,"FLIC Redeemer retains paid Ward tax")
	for copies in [1,2]:
		var worn: Array = ["MNTH","LFGR"] if copies==1 else ["MNTH","LFGR","LFGR"]
		var d := _casting_fixture(["FLIC","ZAPP"],[],{"enchantments":worn,"spec":"CEXC","spec_level":20,"level":20,"luck":3})
		d.heroes[0].deck=["STRT"];d.heroes[0].spell_uses=[1];d.setup.puzzle_fixed_hands=false
		d.expected_specs=true;d.fair_specs=true
		var chosen: Dictionary = d.heroes[0].enchantments[1]
		var command := _cast_command(0,0)
		command.grave=int(chosen.id)
		_run_case(d,"approved FLIC consumed hero copy "+str(copies),command,[3,0,-1,ELCombatBrain.enchantment_name(d,0,chosen)],_cast_command(0,1),[3,1,-2,0])
		_expect(d.heroes[0].mana==47 and d.heroes[0].health==(19 if copies==1 else 20) and d.heroes[0].hand==["STRT"],"consumed exact hero copy skips surcharge and preserves sibling for later hit")
	var d := _casting_fixture(["OCLV"],[{"owner":0,"card":"SMFX"}])
	_run_case(d,"approved OCLV Pale survivor control",_cast_command(0,2))
	_expect(not d.creatures.has(2) and d.heroes[0].grave==["SMFX"] and d.heroes[0].hand.is_empty(),"OCLV Pale control destroys without hand return")

func _targets() -> void:
	for modifier in ["","STRG","SHSK"]:
		for spell in ["CNBL","CANV","CLON","PLMR"]:
			var hand: Array = ["REDR","MNTH",spell] if modifier.is_empty() else [modifier,"REDR","MNTH",spell]
			var d := _casting_fixture(hand,[{"owner":0,"card":"TIWR"}])
			if not modifier.is_empty(): _expect(d.cast(0,2),spell+" modifier setup")
			_expect(d.cast(0,2) and d.cast(0),spell+" payment setup")
			d.creatures[2].damage=d.creatures[2].toughness-1
			d.heroes[0].health=20;d.heroes[0].mana=50
			_run_case(d,"retained "+spell+" "+modifier,_cast_command(0,2))
			if spell == "CLON": _expect(d.army(0).size()==1 and d.army(0)[0].power==2 and d.army(0)[0].toughness==2,"Clone expected printed stats")
			elif spell == "PLMR": _expect(d.heroes[0].health==(4 if profile.id=="el2" else 2),"Polymorph post-detach expected health")
			else: _expect(d.heroes[0].health==22 and (spell!="CANV" or d.heroes[1].health==18),spell+" post-detach expected health")

func _payments() -> void:
	var d := _casting_fixture([],[{"owner":0,"card":"WLIF","damage":9,"enchantments":["REDR"]}],{"enchantments":["MNTH"]})
	_run_case(d,"WLIF boost before payment",_ability_command(d,2,"hellfire_health",-1,1),[7,0,-99,1])
	_expect(d.creatures.has(2) and d.creatures[2].toughness==11 and d.creatures[2].damage==10,"WLIF expected survival")
	d = _casting_fixture(["DSIG"],[{"owner":0,"card":"WLIF","enchantments":["REDR"]}],{"enchantments":["MNTH"]})
	_run_case(d,"DSIG exile before surcharge",_cast_command(0,2))
	_expect(d.heroes[0].health==14 and d.heroes[0].mana==43 and d.heroes[0].grave.is_empty(),"DSIG expected result")
	var thorns: Array = ["MNTH","MNTH","MNTH"] if profile.id=="el2" else ["MNTH","MNTH","MNTH","MNTH","MNTH"]
	d = _casting_fixture([],[{"owner":0,"card":"TIWR"}],{"health":5 if profile.id=="el2" else 3,"mana":30,"channels":3,"enchantments":["SPLK","SPWB","SPWB","SPWB"]},{"enchantments":thorns})
	_run_case(d,"SPLK sacrifice before payment",_ability_command(d,0,"spirit_lock",2),[8,ELCombatBrain.HERO_KEYS.find("spirit_lock"),0,0])
	_expect(d.heroes[0].health==(2 if profile.id=="el2" else 1) and d.heroes[0].mana==(28 if profile.id=="el2" else 29),"SPLK expected survival")
	if profile.id=="el1":
		d = _casting_fixture(["HEAL"],[],{"health":5,"mana":30,"enchantments":["MNTH"]})
		_run_case(d,"HEAL gain before X payment",_cast_command(0,-1,10))
		_expect(d.heroes[0].health==4 and d.heroes[0].mana==19,"HEAL expected survival")

func _second() -> void:
	for unit in ["TIWR","WLIF"]:
		var blast := _casting_fixture(["OBLS","ZAPP"],[{"owner":0,"card":unit,"damage":1,"enchantments":["REDR"]}],{"enchantments":["MNTH"],"spec":"CEXC","spec_level":20,"level":20,"luck":3})
		blast.heroes[0].deck=["STRT"];blast.heroes[0].spell_uses=[1];blast.setup.puzzle_fixed_hands=false
		blast.expected_specs=true;blast.fair_specs=true
		# The first fair CEXC trial accrues credit; the second draws. This
		# proves that a dead-target OBLS still reaches its post-cast hook.
		_run_case(blast,"OBLS target lifetime "+unit,_cast_command(0,2),[],_cast_command(0,1),[3,1,-2,0])
		_expect(blast.heroes[0].hand==["STRT"],"OBLS keeps post-cast draw")
	var draw_control := _casting_fixture(["ZAPP","ZAPP"],[],{"spec":"CEXC","spec_level":20,"level":20,"luck":3})
	draw_control.heroes[0].deck=["STRT"];draw_control.heroes[0].spell_uses=[1];draw_control.setup.puzzle_fixed_hands=false
	draw_control.expected_specs=true;draw_control.fair_specs=true
	_run_case(draw_control,"CEXC ordinary spell draw control",_cast_command(0,1),[],_cast_command(0,1),[3,1,-2,0])
	_expect(draw_control.heroes[0].hand==["STRT"],"CEXC draw control expected")
	var d := _casting_fixture(["ANHL"],[{"owner":0,"card":"TIWR"},{"owner":0,"card":"WLIF","damage":5,"enchantments":["REDR"]},{"owner":1,"card":"TIWR"},{"owner":1,"card":"GBAT"}],{"enchantments":["MNTH"]})
	_run_case(d,"ANHL snapshot before surcharge",_cast_command())
	_expect(d.heroes[0].health==13 and d.heroes[1].health==17,"ANHL expected health")
	d = _casting_fixture(["BRGR"],[{"owner":0,"card":"TIWR"},{"owner":1,"card":"WKHR","damage":6,"enchantments":["REDR"]}],{"grave":["STRT"]},{"grave":["STRT"]})
	_run_case(d,"BRGR completes each graveyard",_cast_command())
	_expect(d.heroes[0].grave==["TIWR"] and d.heroes[1].grave.is_empty(),"BRGR new earlier grave survives")
	d = _casting_fixture(["TPLF"],[],{"health":10},{"enchantments":["ENBR"]})
	_run_case(d,"TPLF actual damage after barrier",_cast_command(0,-1,5))
	_expect(d.heroes[0].health==12 and d.heroes[1].health==18,"TPLF expected healing")
	for ward in ["","LSWR","GSWR"]:
		d = _casting_fixture(["ZAPP"],[],{"enchantments":[] if ward.is_empty() else [ward]},{"enchantments":["OST3"]})
		_run_case(d,"OST3 total paid "+ward,_cast_command(0,1))
		var size: int = {"":1,"LSWR":3,"GSWR":2}[ward]
		_expect(d.army(1).size()==1 and d.army(1)[0].power==size and d.army(1)[0].toughness==size,"OST3 retains ward costs")
	d = _casting_fixture(["COMT"],[],{}, {"enchantments":["OST3"]})
	var total := d.cost("COMT")+3
	_run_case(d,"OST3 total paid includes X",_cast_command(0,1,3))
	_expect(d.army(1).size()==1 and d.army(1)[0].power==total,"OST3 includes X")
	d = _casting_fixture(["DSIG"],[{"owner":1,"card":"TIWR"}],{}, {"enchantments":["OST3"]})
	total = d.cost("DSIG")+int(profile.table("CombatSpells").TIWR.Cost)
	_run_case(d,"OST3 includes deferred DSIG surcharge",_cast_command(0,2))
	_expect(d.army(1).size()==1 and d.army(1)[0].power==total,"OST3 includes target cost")

func _cruel() -> void:
	for code in ["OUS1","OUS2","OUS3"]:
		var d := _casting_fixture([],[{"card":code,"owner":0,"resting":true},{"card":"STRT","owner":0}])
		var move: Array = [11,0,1,ELCombatBrain.PALE_KEYS.find("cruel") << 16]
		var start := d.search_copy()
		_expect(not d.use_ability(2,"cruel",3),code+" live rejects bright Cruel")
		_expect(not _native_moves(start,0,true).has(move),code+" native list rejects bright Cruel")
		var rejected := ELCombatBrain.fight(_context(0),start,4,[move])
		_expect(not rejected.is_empty() and int(rejected.get("played",-1))==0,code+" native direct command rejects bright Cruel")
		if not rejected.is_empty(): _expect(_compare(d,rejected,_board(start),true).is_empty(),code+" rejected Cruel leaves state unchanged")
		d.creatures[2].plane=true
		_expect(_native_moves(d,0,true).has(move),code+" native lists Plane Cruel")
		_run_case(d,code+" Plane Cruel control",{"kind":"ability","id":2,"key":"cruel","target":3,"choice":-1,"amount":-1},move)
		_expect(not d.creatures.has(3) and not d.in_plane(2),code+" Plane Cruel sacrifices and manifests")
