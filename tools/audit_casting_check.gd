extends SceneTree
## Focused regression checks for the accepted casting audit resolutions.
const Fixtures = preload("res://../tools/duel_fixtures.gd")
var checks := 0
var failures: Array[String] = []

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		push_error(label)

func board(p: ELProfile, hand: Array, units: Array = [], own: Dictionary = {}, foe: Dictionary = {}) -> ELDuel:
	var a := {"health":20, "mana":50, "channels":5, "hand":hand, "skills":{}, "spec":"NONE", "luck":0, "suppression":0}
	var b := {"health":20, "mana":50, "channels":5, "skills":{}, "spec":"NONE", "luck":0, "suppression":0}
	a.merge(own, true)
	b.merge(foe, true)
	var duel := Fixtures.build(p, {"rng":212, "heroes":[a,b], "creatures":units})
	if duel == null: failures.append(p.id+" invalid fixture "+str(hand))
	return duel

func ability(d: ELDuel, id: int, effect: String) -> String:
	for a: Dictionary in d.abilities(id):
		if a.get("effect", a.key) == effect: return a.key
	return ""

func _initialize() -> void:
	var profiles := {}
	for edition in ["el1", "el2"]:
		var p := ELProfile.new()
		check(p.mount(edition, "C:/Program Files (x86)/Steam/steamapps/common/" + ("Etherlords" if edition == "el1" else "Etherlords II")), edition+" mount")
		profiles[edition] = p
		common(p)
		approved_target_loss(p)
		if "--integrated" in OS.get_cmdline_user_args(): detached_targets(p)
	second(profiles.el2)
	var d := board(profiles.el1, [])
	check(not d.phase_allows("CMBN", ELDuel.Phase.DEFENCE), "DUEL009 EL1 original phase control")
	ELSecondBalance.apply(profiles.el1, profiles.el2, true)
	check(d.phase_allows("CMBN", ELDuel.Phase.DEFENCE), "DUEL009 imported card defence phase")
	ELSecondBalance.apply(profiles.el1, null, false)
	print(JSON.stringify({"checks":checks, "failures":failures}))
	quit(0 if failures.is_empty() else 1)

## Approved recovery: losing a target during base payment spends the cast,
## skips the unavailable effect and its surcharge, and keeps post-cast hooks.
func approved_target_loss(p: ELProfile) -> void:
	var spells: Array = ["FLIC", "GIFT", "OCLV"] if p.id == "el2" else ["FLIC"]
	for spell: String in spells:
		for survives: bool in [false, true]:
			for presented: bool in [false, true]:
				var label := p.id+" approved "+spell+(" survivor" if survives else " lost")+(" script" if presented else " hand")
				var trap := p.id == "el2" and String(p.table("CombatSpells")[spell].Class) == "Sorcery"
				var d := board(p, [] if presented else [spell], [{"owner":0,"card":"TIWR","damage":1,"enchantments":["REDR"]}],
					{"enchantments":["MNTH"],"spec":"CEXC","spec_level":20,"level":20,"luck":3}, {"enchantments":["OST3"] if trap else []})
				# Fixture enchantments carry zero numeric bonuses. Apply the real
				# spell so the survivor has Shell Skin's full toughness bonus.
				if survives: check(d.cast_free(0,"SHSK",[2],false),label+" Shell Skin setup")
				d.rng_state=212
				d.heroes[0].deck=["STRT"];d.heroes[0].spell_uses=[1];d.setup.puzzle_fixed_hands=false
				var choice := -1
				if spell == "FLIC":
					for e: Dictionary in d.creatures[2].enchantments:
						if e.card == "REDR": choice=int(e.id)
				var base := d.cost(spell)
				var extra := int(p.table("CombatSpells").REDR.Cost) if spell == "FLIC" and survives else 0
				var granted := int(p.table("CombatSpells")[spell].Cost) if presented else 0
				check(d.cast_free(0,spell,[2,choice],true) if presented else d.cast(0,2,choice),label+" accepted")
				var expected_hand: Array = ["TIWR", "STRT"] if spell == "OCLV" and survives else ["STRT"]
				check(d.heroes[0].hand==expected_hand,label+" consumes cast and completes CEXC draw without duplicating target")
				check(d.heroes[0].mana==50+granted-base-extra and d.heroes[0].health==20-extra,label+" pays only available effect")
				check(d.heroes[0].grave==([] if survives else ["TIWR"]),label+" grave records exactly one death")
				if not survives or spell == "OCLV":
					check(not d.creatures.has(2),label+" target stays removed")
				elif spell == "FLIC":
					check(d.creatures.has(2) and d.creatures[2].damage==1+base and d.creatures[2].enchantments.size()==1 and d.creatures[2].enchantments[0].card=="SHSK",label+" removes surviving selected enchantment")
				else:
					check(d.creatures.has(2) and d.creatures[2].owner==1 and d.origin(2)==1 and d.creatures[2].sick and d.creatures[2].enchantments.any(func(e: Dictionary) -> bool: return e.card=="GIFT"),label+" survivor transfers permanently")
				if trap:
					var redeemers := d.army(1).filter(func(c: Dictionary) -> bool: return c.card=="OSJ3")
					check(redeemers.size()==1 and redeemers[0].power==base+extra,label+" post-cast trap uses actual payment")
	if p.id != "el2": return
	# A skipped removal surcharge does not refund an ordinary casting tax.
	var taxed := board(p,["FLIC"],[{"owner":0,"card":"TIWR","enchantments":["REDR"]}],{"enchantments":["MNTH","LSWR"]},{"enchantments":["OST3"] if p.id=="el2" else []})
	var taxed_price := taxed.cost("FLIC")
	check(taxed.cast(0,2,int(taxed.creatures[2].enchantments[0].id)),p.id+" approved taxed FLIC accepted")
	check(taxed_price==4 and taxed.heroes[0].mana==46 and taxed.heroes[0].hand.is_empty() and taxed.heroes[0].grave==["TIWR"],p.id+" approved FLIC retains paid Ward tax")
	if p.id=="el2": check(taxed.army(1).size()==1 and taxed.army(1)[0].power==4,"EL2 approved FLIC Redeemer retains Ward tax")
	# The holder may survive while base payment consumes the selected copy.
	for copies in [1,2]:
		var worn: Array = ["MNTH","LFGR"] if copies==1 else ["MNTH","LFGR","LFGR"]
		var d := board(p,["FLIC"],[],{"enchantments":worn,"spec":"CEXC","spec_level":20,"level":20,"luck":3})
		d.heroes[0].deck=["STRT"];d.heroes[0].spell_uses=[1];d.setup.puzzle_fixed_hands=false
		var choice: int = d.heroes[0].enchantments[1].id
		check(d.cast(0,0,choice),"EL2 approved FLIC consumed hero enchantment accepted "+str(copies))
		check(d.heroes[0].mana==48 and d.heroes[0].health==20 and d.heroes[0].hand==["STRT"] and d.find_enchantment(choice)<0,"EL2 approved FLIC consumed hero enchantment skips surcharge and keeps draw "+str(copies))
		check(d.heroes[0].enchantments.filter(func(e: Dictionary) -> bool: return e.card=="LFGR").size()==copies-1,"EL2 approved FLIC preserves unselected duplicate "+str(copies))
	# The existing Pale branch still destroys instead of returning or dissipating.
	var d := board(p,["OCLV"],[{"owner":0,"card":"SMFX"}])
	check(d.cast(0,2) and not d.creatures.has(2) and d.heroes[0].grave==["SMFX"] and d.heroes[0].hand.is_empty(),"EL2 approved OCLV Pale survivor control")

func common(p: ELProfile) -> void:
	var prefix := p.id+" "
	for code in ["CNBL", "CANV", "CLON", "PLMR"]:
		var d := board(p, [code], [{"owner":0,"card":"TIWR","enchantments":["REDR"]}], {"enchantments":["MNTH"]})
		check(d.cast(0,2), prefix+"DUEL002 "+code+" accepted")
		if code == "CLON": check(d.army(0).size()==1 and d.army(0)[0].card=="TIWR", prefix+"DUEL002 clone survives target loss")
		elif code == "PLMR": check(d.heroes[0].health==(4 if p.id=="el2" else 2), prefix+"DUEL002 polymorph uses retained stats")
		else:
			check(d.heroes[0].health==22, prefix+"DUEL002 "+code+" heals")
			if code == "CANV": check(d.heroes[1].health==18, prefix+"DUEL002 sacrifice also damages")
	var d := board(p, [], [{"owner":0,"card":"WLIF","damage":9,"enchantments":["REDR"]}], {"enchantments":["MNTH"]})
	check(d.use_ability(2,"hellfire_health",-1,-1,1), prefix+"WLIF accepted")
	check(d.creatures.has(2) and d.creatures[2].toughness==11 and d.creatures[2].damage==10, prefix+"WLIF boost precedes payment")
	d = board(p,["DSIG"],[{"owner":0,"card":"WLIF","enchantments":["REDR"]}],{"enchantments":["MNTH"]})
	check(d.cast(0,2) and d.heroes[0].health==14 and d.heroes[0].mana==43 and d.heroes[0].grave.is_empty(),prefix+"DSIG exile precedes extra payment")
	for seed in [1,2,212]:
		# Native add_card prep inserts at the front; match its actual starting rail.
		d = board(p,["CURS"],[],{}, {"hand":["GROG","GBAT","AVAS","KBWR","TIWR"]})
		d.rng_state=seed
		check(d.cast(0,1),prefix+"CURS accepted")
		var expected: Array = {1:["GROG","KBWR"],2:["KBWR","TIWR"],212:["GBAT","TIWR"]}[seed]
		var actual: Array=d.heroes[1].hand.duplicate();actual.sort();expected.sort()
		check(actual==expected and d.rng_state!=seed,prefix+"CURS random survivors "+str(seed)+" got "+str(actual))
	d = board(p,["LSUS"],[{"owner":0,"card":"LMWD"},{"owner":0,"card":"LMWD"},{"owner":1,"card":"LMMN"}])
	check(not d.cast(0,4) and d.creatures.has(4),prefix+"LSUS rejects discounted expensive card")
	d = board(p,["SHSK","SLRP","HUNG","RIFT"],[{"owner":1,"card":"STRT"}],{"spec":"UHGW","spec_level":20,"level":20,"luck":3})
	check(d.cast(0,2) and d.cast(0,2),prefix+"Hunger buff setup")
	check(d.cast(0,2) and d.has_flag(2,"NoRegen"),prefix+"Hunger mastery creates lasting status")
	check(d.cast(0,2) and not d.creatures.has(2) and d.heroes[1].mana==50,prefix+"Hunger prevents later regeneration")
	d = board(p,["SHSK","HUNG"],[{"owner":1,"card":"STRT"}],{"spec":"UHGW","spec_level":20,"level":20,"luck":3})
	check(d.cast(0,2),prefix+"Hunger expiry buff setup")
	check(d.cast(0,2),prefix+"Hunger expiry setup")
	check(d.end_phase() and not d.has_flag(2,"NoRegen"),prefix+"Hunger expires at opposing-controller turn end")
	d = board(p,["BLSS","PALN"],[{"owner":0,"card":"CAFG"}])
	check(d.cast(0,2) and d.cast(0,2) and d.use_ability(2,"spores",2),prefix+"CAFG self target accepted")
	check(d.heroes[0].health==16 and not d.creatures.has(2),prefix+"CAFG self damage reaches Pain Link")
	d = board(p,["BRRL"],[],{}, {"mana":5,"spec":"RMBD","spec_level":20,"level":20,"luck":3})
	check(d.cast(0,1) and d.heroes[1].health==15 and d.heroes[1].mana==0,prefix+"BRRL ignores unrelated mastery")
	check(d.rng_state==212,prefix+"BRRL consumes no RMBD rolls")
	var thorns: Array = ["MNTH","MNTH","MNTH"] if p.id=="el2" else ["MNTH","MNTH","MNTH","MNTH","MNTH"]
	d = board(p,[],[{"owner":0,"card":"TIWR"}],{"health":5 if p.id=="el2" else 3,"mana":30,"channels":3,"enchantments":["SPLK","SPWB","SPWB","SPWB"]}, {"enchantments":thorns})
	check(d.use_ability(0,ability(d,0,"spirit_lock"),2),prefix+"SPLK accepted")
	check(d.heroes[0].health==(2 if p.id=="el2" else 1) and d.heroes[0].mana==(28 if p.id=="el2" else 29),prefix+"SPLK sacrifice before payment")
	if p.id=="el1":
		d = board(p,["HEAL"],[],{"health":5,"mana":30,"enchantments":["MNTH"]})
		check(d.cast(0,-1,-1,10) and d.heroes[0].health==4 and d.heroes[0].mana==19,"EL1 HEAL applies before extra payment")
	# These audit differences conflict with the card text and remain unchanged.
	d = board(p,["JRRG"],[],{"grave":["GBAT","TIWR"]})
	check(d.cast(0) and d.heroes[0].hand==["TIWR"],prefix+"deferred JRRG keeps last-creature rule")
	d = board(p,["FOGG"],[],{"spec":"CEXC","spec_level":20,"level":20,"luck":3})
	d.heroes[0].deck=["STRT"];d.heroes[0].spell_uses=[1]
	d.phase=ELDuel.Phase.DEFENCE;d.attacker=1;d.setup.puzzle_fixed_hands=false
	check(d.cast(0) and d.heroes[0].hand==["STRT"],prefix+"deferred CEXC still applies to defence spells")

func second(p: ELProfile) -> void:
	for unit in ["TIWR", "WLIF"]:
		var blast := board(p,["OBLS"],[{"owner":0,"card":unit,"damage":1,"enchantments":["REDR"]}],{"enchantments":["MNTH"],"spec":"CEXC","spec_level":20,"level":20,"luck":3})
		blast.heroes[0].deck=["STRT"];blast.heroes[0].spell_uses=[1]
		blast.setup.puzzle_fixed_hands=false
		var price := blast.cost("OBLS")
		check(blast.cast(0,2),"DUEL002 OBLS target lifetime accepted "+unit)
		check(blast.heroes[0].hand==["STRT"] and blast.heroes[0].mana==50-price and blast.heroes[0].health==20,"DUEL002 OBLS completes post-cast draw "+unit)
		check((not blast.creatures.has(2) and blast.heroes[0].grave==["TIWR"]) if unit=="TIWR" else (blast.creatures.has(2) and blast.creatures[2].enchantments.is_empty()),"DUEL002 OBLS missing/live target result "+unit)
	var d := board(p,["STRT","ZAPP"],[{"owner":0,"card":"WKHR","damage":8,"enchantments":["REDR"]},{"owner":1,"card":"BATT"}],{"enchantments":["MNTH"]})
	check(d.cast(1,1) and d.heroes[0].hand.is_empty() and d.heroes[1].health==19,"DUEL014 consume accepted hand card before payment")
	d = board(p,["ANHL"],[{"owner":0,"card":"TIWR"},{"owner":0,"card":"WLIF","damage":5,"enchantments":["REDR"]},{"owner":1,"card":"TIWR"},{"owner":1,"card":"GBAT"}],{"enchantments":["MNTH"]})
	check(d.cast(0) and d.heroes[0].health==13 and d.heroes[1].health==17,"ANHL snapshots before extra payment")
	d = board(p,["BRGR"],[{"owner":0,"card":"TIWR"},{"owner":1,"card":"WKHR","damage":6,"enchantments":["REDR"]}],{"grave":["STRT"]},{"grave":["STRT"]})
	check(d.cast(0) and d.heroes[0].grave==["TIWR"] and d.heroes[1].grave.is_empty(),"BRGR completes each graveyard before next hero")
	for kind in ["KBEL","SHSP"]:
		var ally := "KBSH" if kind=="KBEL" else "WRSP"
		d = board(p,[],[{"owner":0,"card":kind},{"owner":0,"card":ally,"resting":true},{"owner":0,"card":ally,"resting":true}])
		check(d.plane_change(3,true),kind+" Plane setup")
		check(d.use_ability(2,"rally" if kind=="KBEL" else "rouse"),kind+" ready ability accepted")
		check(d.creatures[3].resting and not d.creatures[4].resting,kind+" skips Plane and wakes Ether control")
	d = board(p,["LSUS"],[{"owner":1,"card":"TIWR"}],{"enchantments":["LCWR"]})
	check(d.cast(0,2) and not d.creatures.has(2),"LSUS accepts warded cheap card")
	d = board(p,["LSST","LFGR","TWST"],[{"owner":0,"card":"TIWR"}])
	check(d.cast(0,2) and d.cast(0,2) and d.cast(0,2),"TWST Lifeguard setup and cast")
	check(d.creatures.has(2) and d.heroes[0].health==17,"TWST survivor retains its power bonus")
	d = board(p,["TPLF"],[],{"health":10},{"enchantments":["ENBR"]})
	check(d.cast(0,-1,-1,5) and d.heroes[0].health==12 and d.heroes[1].health==18,"TPLF heals actual damage after barrier")
	d = board(p,["MDWP","ZAPP","STRG","SHSK","PSBR","MGHT"],[],{"spec":"BMWM","spec_level":1,"level":1},{"hand":["ZAPP","WEAK"]})
	check(d.cast(0,1) and d.heroes[1].health==14 and d.heroes[0].hand==["STRG","PSBR"] and d.rng_state==5837627,"MDWP interleaves mastery with each discard reaction")
	for ward in ["", "LSWR", "STSI"]:
		d = board(p,[],[],{"mana":5,"enchantments":[] if ward.is_empty() else [ward]})
		check(d.cast_free(0,"ZAPP",[1],true),"DUEL016 script cast "+ward)
		check(d.heroes[0].mana=={"":5,"LSWR":3,"STSI":4}[ward],"DUEL016 printed grant "+ward)
	d = board(p,[],[],{"spec":"CEXC","spec_level":20,"level":20,"luck":3,"deck":["STRT"],"spell_uses":[1]})
	d.setup.puzzle_fixed_hands=false
	check(d.cast_free(0,"ZAPP",[1],false) and d.heroes[0].hand==["STRT"],"DUEL018 plain script runs post-cast specialization")
	d = board(p,["PALN"],[{"owner":0,"card":"BRMZ"}])
	check(not d.cast(0,2),"DUEL019 hand cast still rejects NoTarget")
	check(d.cast_free(0,"PALN",[2],false) and d.creatures[2].enchantments.any(func(e: Dictionary) -> bool: return e.card=="PALN"),"DUEL019 plain script can attach to NoTarget")
	d = board(p,[],[{"owner":1,"card":"TIWR"}])
	check(not d.cast_free(0,"CANV",[2],false),"DUEL019 preserves effect-specific ownership restrictions")
	d = board(p,["LSST"],[{"owner":0,"card":"ORSH"},{"owner":1,"card":"TIWR"}],{"channels":3,"enchantments":["STSI"]})
	check(d.cast(0,3),"deferred ORSH target setup")
	check(d.use_ability(2,ability(d,2,"orc_rite"),3,int(d.creatures[3].enchantments[0].id)) and d.heroes[0].channels==2,"deferred ORSH still pays channel sacrifice in Stasis")

## Run after the lifecycle worker's departure cleanup is merged. The native
## full-command controls read these stats after STRG/SHSK have detached.
func detached_targets(p: ELProfile) -> void:
	for modifier in ["STRG","SHSK"]:
		for code in ["CNBL","CANV","CLON","PLMR"]:
			var d := board(p,[modifier,"REDR","MNTH",code],[{"owner":0,"card":"TIWR"}])
			check(d.cast(0,2) and d.cast(0,2) and d.cast(0),p.id+" lifetime buff setup "+modifier)
			d.creatures[2].damage=d.creatures[2].toughness-1
			d.heroes[0].health=20;d.heroes[0].mana=50
			check(d.cast(0,2),p.id+" buffed lifetime accepted "+code)
			if code=="CLON": check(d.army(0).size()==1 and d.army(0)[0].power==2 and d.army(0)[0].toughness==2,p.id+" post-departure clone")
			elif code=="PLMR": check(d.heroes[0].health==(4 if p.id=="el2" else 2),p.id+" post-detach polymorph stats")
			else: check(d.heroes[0].health==22 and (code!="CANV" or d.heroes[1].health==18),p.id+" post-detach sacrifice stats "+code)
