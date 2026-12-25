class_name ELAllodsDuel
extends ELDuel
## Local rules for battles opened from the Allods table. The four original
## factions keep the host's targeting, AI commands, damage and lifecycle.
## All lasting state lives on heroes, creatures and attachments so a search
## copy, a rematch and a saved position agree. The fields below are scoped to
## resolving a single cast, not a second store of card state.
const Data = preload("res://src/allods/data.gd")
const Runes = preload("res://src/allods/runes.gd")
## A cast command names the runes in its power: this times ELAllodsRunes.number.
## What is left over belongs to the original spells paid with extra ether.
const RUNE_STEP := 1000
# "Spirit" is the ghosts of the original Black army.
const UNDEAD := ["Zombie","Ghoul","Skeleton","Banshee","Shadow","Curse","Spirit"]
var _forming := 0
var _growth := {}
var _rift := -1
var _sorcery := false
var _striker := -1
var _struck := false
var _sight_pick := {}
var _pool_of := -1
var _pool := 0
var _fighting := false
var _wounded: Array[int] = []
## The runes of the two books and the card each stands on, worked out when
## first asked for.
var _sockets: Array = [null,null]
## The version of a card ("IS01+EF") that is being checked or paid for. Hands,
## creatures and enchantments always hold the card itself.
var _casting := ""
## The side whose creatures the wave being resolved passes over, or -1.
var _sparing := -1

## Both advanced books use the same second-player allowance in either
## edition. Keep starters and original-faction opponents on the host rules.
static func paired_opening(left: String, right: String) -> bool:
	return left != "D00" and right != "D00" and Data.BOOKS.has(left) and Data.BOOKS.has(right)

## A deck of the ordinary Duel screen has no book; the starters are its decks
## below hero level 5.
static func _advanced(player: Dictionary) -> bool:
	if player.has("book"): return paired_opening(player.book, player.book)
	return int(player.get("level", 1)) >= 5

func start(data: ELProfile, seed_value := 212, options: Dictionary = {}) -> bool:
	if data is not ELAllodsProfile: return _fail("Evil Islands is required for this duel.")
	var players: Variant=options.get("players",[])
	if players is not Array or players.size()!=2: return _fail("Choose two duel books.")
	for player: Variant in players:
		if player is not Dictionary or not data.matches(player): return _fail("That book or formula is unavailable in this installation.")
	# Save the opening with this match. Older saves keep their original income.
	var settings := options.duplicate()
	settings.allods_opening = players[0].get("faction") == ELAllodsProfile.COLOR and players[1].get("faction") == ELAllodsProfile.COLOR \
		and not options.get("adventure", false) and _advanced(players[0]) and _advanced(players[1])
	if not super.start(data, seed_value, settings): return false
	for side in 2:
		# A campaign gives its characters their own names.
		if heroes[side].faction==ELAllodsProfile.COLOR and not options.get("adventure",false):
			heroes[side].title=data.text(heroes[side].template)
	return true

func restore(data: ELProfile, document: Dictionary) -> bool:
	if data is not ELAllodsProfile: return _fail("Evil Islands is required for this save.")
	var state: Variant=document.get("state")
	if state is not Dictionary or state.get("setup") is not Dictionary: return _fail("Incomplete Allods duel.")
	var players: Variant=state.setup.get("players")
	if players is not Array or players.size()!=2: return _fail("Missing saved duel books.")
	_modernise(state,players)
	for player: Variant in players:
		if player is not Dictionary or not data.matches(player):
			return _fail("This book needs additional cards. Check Lost in Astral in the Evil Islands settings.")
	if state.setup.has("allods_picks"):
		var picks: Variant=state.setup.allods_picks
		if picks is not Array or picks.size()!=2: return _fail("Invalid saved match.")
		var original: Array=ELDuelPresets.shipped(data).map(func(p: Dictionary):return p.id)
		for key: Variant in picks:
			if key is not String or (not data.books.has(key) and not original.has(key)):
				return _fail("The saved opponent is unavailable.")
	return super.restore(data,document)

## Battles saved with the runes of the first version of these cards.
static func _modernise(state: Dictionary, players: Array) -> void:
	for player: Variant in players:
		if player is Dictionary and player.get("formulas") is Array: player.formulas=player.formulas.map(func(code: Variant):return Runes.modern(code) if code is String else code)
	var bearers: Array=state.get("heroes",[]) if state.get("heroes") is Array else []
	if state.get("creatures") is Dictionary: bearers=bearers+state.creatures.values()
	for bearer: Variant in bearers:
		if bearer is not Dictionary: continue
		if bearer.get("hand_slots") is Array: bearer.hand_slots=bearer.hand_slots.map(func(slot: Variant):return ELSpellCharges.modern_slot(int(slot)) if slot is int or slot is float else slot)
		if str(bearer.get("rune","")).begins_with("IR"): bearer.rune=str(bearer.rune).right(2)
		for e: Variant in bearer.get("enchantments",[]) if bearer.get("enchantments") is Array else []:
			if e is Dictionary and str(e.get("rune","")).begins_with("IR"): e.rune=str(e.rune).right(2)
			if e is Dictionary and Runes.FORMER.has(e.get("card")):
				e.rune=Runes.set_of(Runes.FORMER[e.card])
				e.card=Runes.base(Runes.FORMER[e.card])

func _empty_search_copy() -> ELDuel:
	var copy:=ELAllodsDuel.new()
	copy._sockets=_sockets.duplicate()
	return copy

func catalogue() -> ELAllodsProfile:
	return profile as ELAllodsProfile

## Whether `card` or the card of this version comes from the islands.
func island(card: String) -> bool:
	return Data.CARDS.has(Runes.base(card))

func entry(card: String) -> Dictionary:
	return catalogue().about(card)

## The version the runes on the hand card `index` make of it, or "". A rune
## belongs to one card of the book and comes back with it in every cycle; a card
## without a page (one that was returned to the hand) has its rune noted in its
## place.
func rune_at(side: int, index: int) -> String:
	var hero: Dictionary=heroes[side]
	if index<0 or index>=hero.hand_slots.size(): return ""
	return page_rune(side,int(hero.hand_slots[index]),hero.hand[index])

func page_rune(side: int, page: int, card: String) -> String:
	if page<0: return ELSpellCharges.loose_rune(page,card)
	var runes: Array=setup.players[side].get("formulas",[])
	if runes.is_empty(): return ""
	if _sockets[side]==null or _sockets[side][0]!=runes or _sockets[side][1].size()!=heroes[side].deck.size():
		_sockets[side]=[runes.duplicate(),ELAllodsProfile.sockets(runes,heroes[side].deck)]
	return _sockets[side][1][page]

## The first game deals its cantrips without a page: such a card brings the
## rune of the page it came from.
func _drawn_slot(side: int, drawn: Dictionary, page: int) -> int:
	if int(drawn.slot)>=0 or heroes[side].deck[page]!=drawn.card: return int(drawn.slot)
	return ELSpellCharges.loose_page(page_rune(side,page,drawn.card))

func printed(card: String) -> int:
	return int(profile.table("CombatSpells").get(card,{}).get("Cost",0))

func cost(card: String) -> int:
	card=_meant(card)
	var base:=Runes.base(card)
	var price:=super.cost(base)
	if base!=card: price=maxi(0,price+printed(card)-printed(base))
	if heroes.size()==2 and _claw_ready(_me()) and printed(base)>=5: return maxi(0,price-int(heroes[_me()].get("claw_save",3)))
	return price

func _claw_ready(side: int) -> bool:
	return heroes[side].get("claw",-1)>=turn_serial

## `card`, or its version while that is being cast.
func _meant(card: String) -> String:
	return _casting if Runes.base(_casting)==card and not _casting.is_empty() else card

func _silenced(side: int) -> bool:
	return phase==Phase.ATTACK and side==attacker and _enchantment_count(side,"IE11")>0

func _hand_cast_error(side: int, card: String) -> String:
	card=_meant(card)
	var base:=Runes.base(card)
	var rune:=Runes.set_of(card)
	if _silenced(side) and heroes[side].get("cast_on",-1)==turn_serial:
		return "Feeblemind allows only one spell this attack."
	if base in ["IS05","IS07"] and attacks.is_empty(): return "There are no attackers."
	if base=="IS16" and _claw_ready(side): return "The Claw is already active."
	if base=="IS08" and heroes[side].health>=heroes[side].maximum: return "Your hero is at full health."
	var before:=_casting
	_casting=card if not rune.is_empty() else ""
	var reason:=super._hand_cast_error(side,base)
	_casting=before
	if not reason.is_empty() or rune.is_empty(): return reason
	if Runes.has(rune,"IREN") and int(heroes[side].health)<=Runes.toll(printed(base)): return "Your hero is too weak to pay with health."
	# Do not stop a one-click cast to offer an identical, pricier result. A
	# creature comes to the field either way.
	if is_summon(base): return ""
	var idle:=""
	for kind in Runes.kinds_in(rune):
		var why:=_idle(side,card,kind)
		if why.is_empty() and kind!="IREN": return ""
		if not why.is_empty(): idle=why
	return idle if not Runes.has(rune,"IREN") or cost(card)>=cost(base) else ""

## Why a rune of this kind would change nothing at the moment, or "".
func _idle(side: int, version: String, kind: String) -> String:
	var base:=Runes.base(version)
	if kind=="IRAR" and Runes.WIDER.has(base): return "No enemy reserves would also be hit." if base=="IS05" and army(1-side).size()<=attacks.size() else ""
	if kind in ["IRTG","IRAR"] and _most_together(side,version,kind)<2: return "This rune needs a second eligible creature."
	if kind=="IRFI" and base=="IS03" and army(side).is_empty(): return "There are no allies to spare."
	return ""

## The most creatures of one army (or graves) that `card` could reach at once.
func _most_together(side: int, version: String, rune: String) -> int:
	var card:=Runes.base(version)
	if target_kind(card)=="grave": return valid_grave_targets(version,side).size()
	var ids: Array=_reach(side,card,Runes.set_of(version)) if rune=="IRAR" and island(card) and target_kind(card)=="creature" else valid_targets(version)
	var most:=0
	for owner in 2: most=maxi(most,ids.filter(func(id: int):return id>=2 and creatures[id].owner==owner).size())
	return most

## A rune is one way to cast a card, never a card of its own: an enhanced one
## goes back to a hand as its card, with the rune on it.
func hand_card(card: String) -> String:
	return super.hand_card(Runes.base(card))

func _give_card(side: int, card: String, slot := -1, front := false) -> void:
	super._give_card(side,card,ELSpellCharges.loose_page(card) if slot==-1 else slot,front)

func _eternal_return(e: Dictionary) -> void:
	super._eternal_return(e)
	var hand: Array=heroes[int(e.owner)].hand
	if not e.has("rune"): return
	for i in hand.size():
		if hand[i]==e.card and heroes[int(e.owner)].hand_slots[i]==-1:
			heroes[int(e.owner)].hand_slots[i]=ELSpellCharges.loose_page(Runes.dressed(e.card,e.rune))
			return

## The numbers an enchantment works with, by the runes it was cast with.
func _amount(e: Dictionary, key: String) -> int:
	return Runes.value(e.card,key,str(e.get("rune","")))

## How many runes of a kind a creature or an enchantment came with.
func _borne(thing: Dictionary, kind: String) -> int:
	return Runes.count(thing.rune,kind) if thing.has("rune") else 0

func _bears(thing: Dictionary, kind: String) -> bool:
	return thing.has("rune") and Runes.has(thing.rune,kind)

## The active enchantments `card` on `id`.
func _worn(id: int, card: String) -> Array:
	if not _enchantment_active(id,card): return []
	return entity(id).get("enchantments",[]).filter(func(e: Dictionary):return e.card==card)

func _sum(id: int, card: String, key: String) -> int:
	return _worn(id,card).reduce(func(total: int, e: Dictionary):return total+_amount(e,key),0)

func coloured_enchantment(card: String) -> bool:
	return island(card) or super.coloured_enchantment(card)

func _masked(source: String, target: int, id := -1) -> bool:
	if _enchantment_count(target,"IE20")>0: return true
	if _enchantment_count(target,"IL10")==0: return false
	return profile.table("CombatCreatures").get(source,{}).get("Race","") in UNDEAD or (id>=2 and _enchantment_count(id,"IL11")>0)

func _target_error(card: String, target: int) -> String:
	card=_meant(card)
	var base:=Runes.base(card)
	if not island(card): return super._target_error(base,target)
	var row:=entry(card)
	var side:=_me()
	match row.get("target","none"):
		"none": return ""
		"draw": return "" if target==-1 else "Choose a draw."
		"grave":
			if target not in [0,1] or (base!="IL01" and target!=side): return "Choose a graveyard."
			return "" if not valid_grave_targets(card,target).is_empty() else "There is no eligible creature in that graveyard."
		"enchantment":
			if target<2 or valid_enchantment_targets(card,target).is_empty(): return "Choose a removable creature enchantment."
			return ""
	if not creatures.has(target) or not targetable(target) or has_flag(target,"NoAffect"): return "Select an affected creature."
	if row.target=="enemy" and creatures[target].owner!=side and row.type=="Creature" and _masked(base,target): return "This guard is hidden from the creature."
	return _unsuited(base,target,side,Runes.set_of(card))

## Why the card means nothing for this creature, wherever it is aimed, or "".
func _unsuited(card: String, target: int, side: int, rune := "") -> String:
	var c: Dictionary=creatures[target]
	if Data.CARDS[card].target=="ally":
		if c.owner!=side: return "Choose an ally."
		if card=="IS09" and origin(target)!=side: return "Teleportation needs a creature you own."
		if card=="IS09" and _enchantment_count(target,"IS09"): return "This ally already has a portal."
		if card=="IS06" and (_paralysed(target) or ready(target)): return "Choose a resting or newly summoned ally."
		return ""
	if c.owner==side: return "Choose an enemy creature."
	if card=="IS02" and not ready(target): return "Choose a ready creature with 2 power or less."
	if card=="IS02" and c.power>Runes.value(card,"limit",rune): return "Choose a ready creature with 2 power or less." if not Runes.has(rune,"IREF") else "This creature is too strong for it."
	if card=="IS15" and not c.resting: return "Choose a resting enemy."
	if card=="IS13" and c.power<=0: return "Choose a creature with positive power."
	return ""

## Everything a card with Extra Area gets to. It picks nobody, so a magic screen
## or a cloak is no help against it.
func _reach(side: int, card: String, rune := "") -> Array:
	return creatures.keys().filter(func(id: int):return _affected(id) and _unsuited(card,id,side,rune).is_empty())

func valid_grave_targets(card: String, side := -1) -> Array[int]:
	card=_meant(card)
	var base:=Runes.base(card)
	if not island(card): return super.valid_grave_targets(base,side)
	var result: Array[int]=[]
	if side not in [0,1] or (side!=_me() and base!="IL01"): return result
	var limit:=2 if base=="IL05" else (Runes.value(base,"limit",Runes.set_of(card)) if base=="IL08" else 999)
	if base in ["IL05","IL08"] and army(_me()).size()>=(9 if base=="IL05" else 10): return result
	for i in heroes[side].grave.size():
		var victim: String=heroes[side].grave[i]
		if is_summon(victim) and printed(victim)<=limit: result.append(i)
	return result

func valid_enchantment_targets(card: String, target := -1) -> Array[int]:
	card=Runes.base(card)
	var candidates:=super.valid_enchantment_targets(card,target)
	if card!="IS19": return candidates
	var result: Array[int]=[]
	for key in candidates:
		var host:=find_enchantment(key)
		if host>=2 and not in_plane(host) and (target<0 or host==target): result.append(key)
	return result

## Whether the version reaches further creatures and so needs one to start from.
func _several(card: String) -> bool:
	var rune:=Runes.set_of(card)
	return Runes.has(rune,"IRTG") or Runes.has(rune,"IRAR")

func valid_targets(card: String) -> Array[int]:
	card=_meant(card)
	if not island(card):
		var hosts:=super.valid_targets(Runes.base(card))
		return hosts.filter(func(id: int) -> bool:return id>=2) if _several(card) else hosts
	var options: Array[int]=[]
	var row:=entry(card)
	if not row.has("target") or row.target=="draw": return [-1]
	if row.target=="grave":
		for owner in 2:
			if _target_error(card,owner).is_empty(): options.append(owner)
	else:
		for id: int in creatures:
			if _target_error(card,id).is_empty(): options.append(id)
	# A Cast summon is always playable. -1 means the arriving Shaman herself
	# or the absence of a legal recipient. It never dismisses a valid shot.
	if Runes.base(card)=="IC11" or (row.type=="Creature" and options.is_empty()): options.append(-1)
	return options

func _cast_error(side: int, card: String, rule: Dictionary, target: int, grave_index: int) -> String:
	card=_meant(card)
	var base:=Runes.base(card)
	if not island(card):
		if target in [0,1] and _several(card): return "Choose an eligible creature."
		return super._cast_error(side,base,rule,target,grave_index)
	if is_summon(base):
		if army(side).size()>=10: return "A hero can control at most ten creatures."
		if target==-1 and valid_targets(card).has(-1): return ""
	if base=="IS11":
		var offers:=draw_menu(side)
		if offers.is_empty(): return "No spells remain to draw."
		if grave_index<0 or grave_index>=offers.size(): return "Choose one offered spell."
	if target_kind(card)=="grave" and not valid_grave_targets(card,target).has(grave_index): return "Choose an eligible creature."
	if base=="IS19" and not valid_enchantment_targets(card,target).has(grave_index): return "Choose an enchantment."
	return _target_error(card,target)

func _cast_surcharge(card: String, rule: Dictionary, target: int, choice: int) -> int:
	return super._cast_surcharge(Runes.base(card),rule,target,choice)

func _spell_has_option(side: int, card: String, rule: Dictionary, legal: Callable) -> bool:
	if not island(card): return super._spell_has_option(side,Runes.base(card),rule,legal)
	for target: int in valid_targets(card):
		for choice: int in _picks(card,target):
			if legal.call(target,choice): return true
	return false

func _picks(card: String, target: int) -> Array:
	if Runes.base(card)=="IS11": return range(draw_menu(_me()).size())
	if target==-1: return [-1]
	if Runes.base(card)=="IS19": return valid_enchantment_targets(card,target)
	if target_kind(card)=="grave": return valid_grave_targets(card,target)
	return [-1]

## All commands used by the single-choice panel and the computer for a card of
## the islands or one with a rune: `card` is the version they cast.
func island_commands(index: int, first_only := false) -> Array:
	var result: Array=[]
	var side:=active_side()
	var hero: Dictionary=heroes[side]
	if phase==Phase.FINISHED or index<0 or index>=hero.hand.size() or hand_uses(side,index)==0: return result
	var held: String=hero.hand[index]
	var made:=rune_at(side,index)
	if made.is_empty() and not island(held): return result
	for code: String in [held,made]:
		if code.is_empty() or not _hand_cast_error(side,code).is_empty(): continue
		var power:=RUNE_STEP*Runes.number(Runes.set_of(code))
		_spell_has_option(side,code,ELCatalog.rule(profile,code),func(target: int, choice: int) -> bool:
			if not _legal_cast_option(side,code,ELCatalog.rule(profile,code),target,choice): return false
			result.append({"kind":"cast","index":index,"card":code,"target":target,"grave":choice,"power":power})
			return first_only)
		if first_only and not result.is_empty(): break
	return result

## The version a cast command names, or its card.
func version_of(command: Dictionary) -> String:
	return Runes.dressed(command.card,Runes.by_number(int(command.power)/RUNE_STEP))

## Why the version `code` of the hand card `index` cannot be cast now, or "".
func version_error(index: int, code: String) -> String:
	var side:=active_side()
	var reason:=_hand_cast_error(side,code)
	if not reason.is_empty(): return reason
	var rule:=ELCatalog.rule(profile,code)
	return "" if _spell_has_option(side,code,rule,func(target: int, choice: int):return _legal_cast_option(side,code,rule,target,choice)) else "There is no target for it."

func can_cast_from_hand(index: int) -> bool:
	var hand: Array=heroes[active_side()].hand
	if index>=0 and index<hand.size() and (island(hand[index]) or not rune_at(active_side(),index).is_empty()):
		if not island_commands(index,true).is_empty(): return true
		if island(hand[index]): return false
	return super.can_cast_from_hand(index)

func _cast_now(hand_index: int, target := -1, grave_index := -1, extra_ether := 0) -> bool:
	var side:=active_side()
	var hero: Dictionary=heroes[side]
	if hand_index<0 or hand_index>=hero.hand.size(): return _fail("Choose a spell.")
	var card: String=hero.hand[hand_index]
	var rune:=Runes.by_number(extra_ether/RUNE_STEP) if extra_ether>=RUNE_STEP else ""
	if rune.is_empty() and not island(card): return super._cast_now(hand_index,target,grave_index,extra_ether)
	if card=="IS11":
		var offers:=draw_menu(side)
		if grave_index<0 or grave_index>=offers.size(): return _fail("Choose an available draw.")
		_sight_pick=offers[grave_index]
	if extra_ether==0: return super._cast_now(hand_index,target,grave_index,0)
	var version:=rune_at(side,hand_index)
	if version.is_empty() or Runes.set_of(version)!=rune or extra_ether%RUNE_STEP!=0: return _fail("That formula was not prepared.")
	# The card is cast as itself; its price, targets and effect ask _meant.
	_casting=version
	var ok:=super._cast_now(hand_index,target,grave_index,0)
	_casting=""
	return ok

## A cast shows the runes it was made with.
func _emit(data: Dictionary) -> void:
	if data.get("kind")=="cast" and not _casting.is_empty(): data.rune=Runes.set_of(_casting)
	super._emit(data)

## Clairvoyance previews up to three slots without changing the cycle. Only the
## chosen slot is committed. In the first game spent slots expose their actual
## underlying cantrip. Second-game charges already in hand are reserved.
func draw_menu(side: int, gear_only := false) -> Array:
	var hero: Dictionary=heroes[side]
	var pool: Dictionary={"deck":hero.deck, "hand_slots":hero.hand_slots, "drawn":hero.drawn.duplicate(),
		"spell_uses":hero.spell_uses,"free_casts":hero.get("free_casts",[]),"rune_under":hero.get("rune_under",[])}
	var first:=profile.id=="el1"
	var remaining:=ELSpellCharges.available(pool)
	var count:=0
	var live:=0
	for i in pool.deck.size():
		if first or remaining[i]>0:
			live+=1
			if not pool.drawn.has(i): count+=1
	var reset:=count==0
	if reset:
		pool.drawn.clear()
		count=live
	var rng:=RandomNumberGenerator.new()
	rng.seed=rng_state
	var roll:=func(size: int) -> int: return rng.randi_range(0,size-1)
	var offers: Array=[]
	var copies: Array=[]
	var names: Array=[]
	# A cycle boundary should not turn a choice of three into "take this
	# last card". Fill the remaining places from the next cycle, excluding
	# the slots already offered. Only taking such a slot starts a new cycle.
	var preview:=live if count<3 and not gear_only else count
	for trial in preview:
		if trial==count:
			pool.drawn=pool.drawn.slice(pool.drawn.size()-count)
			reset=true
		var pick: Dictionary
		if first:
			pick=ELSpellCharges.choose_el1(pool,profile.table("CombatSpells"),roll)
			if pick.is_empty(): continue
		else:
			var index:=ELSpellCharges.choose(pool,roll)
			if index<0: break
			pick={"card":pool.deck[index],"slot":index}
		pick.index=pool.drawn.back()
		if first: pick.slot=_drawn_slot(side,pick,pick.index)
		pick.reset=reset
		if gear_only:
			if entry(pick.card).get("gear",false): return [pick]
			continue
		# A copy with a rune on it is another offer than one without.
		pick.rune=page_rune(side,int(pick.slot),pick.card)
		if names.has(pick.card+pick.rune): copies.append(pick)
		else:
			names.append(pick.card+pick.rune)
			offers.append(pick)
		if offers.size()==3: break
	return (offers+copies).slice(0,3)

func _choose_draw(side: int, pick: Dictionary, source: String) -> void:
	if pick.is_empty(): return
	random_index(1)
	if pick.reset: heroes[side].drawn.clear()
	heroes[side].drawn.append(pick.index)
	_give_card(side,pick.card,pick.slot,true)
	_emit({"kind":"draw","side":side,"card":pick.card,"source_card":source})

# Spell resolution -----------------------------------------------------------

func _apply_spell_effect(side: int, card: String, rule: Dictionary, target: int, grave_index: int, extra_ether: int, traps: Array[Dictionary], specs: bool, cast_target: Dictionary = {}, post_specs := false) -> void:
	var version:=_meant(card)
	var rune:=Runes.set_of(version)
	# What follows from the cast is not itself cast with the runes.
	_casting=""
	if not rune.is_empty(): rule=ELCatalog.rule(profile,version)
	if Runes.has(rune,"IREN"): _pay_with_health(side,Runes.toll(printed(card)))
	if phase==Phase.ATTACK: heroes[side].cast_on=turn_serial
	if printed(card)>=5: _drop_claw(side)
	var was_sorcery:=_sorcery
	_sorcery=profile.table("CombatSpells").get(card,{}).get("Class")=="Sorcery"
	_forming+=1
	if rule.effect=="summon":
		var arriving:=next_id
		super._apply_spell_effect(side,card,rule,target,grave_index,extra_ether,traps,specs,cast_target,post_specs)
		if creatures.has(arriving):
			if not rune.is_empty(): _dress(arriving,card,rune)
			if island(card) and not in_plane(arriving): _entrance(side,card,arriving,target,grave_index,rune)
	elif not rule.get("island",false):
		var first: Dictionary=creatures.get(target,{})
		var army_of:=int(first.get("owner",-1))
		var before:=_sparing
		_sparing=side if Runes.has(rune,"IRFI") else -1
		super._apply_spell_effect(side,card,rule,target,grave_index,extra_ether,traps,specs,cast_target,post_specs)
		_sparing=before
		if _several(version) and army_of>=0: _repeat(side,card,rule,target,army_of,99 if Runes.has(rune,"IRAR") else Runes.count(rune,"IRTG"))
	else:
		var cause:=_discard_cause
		_discard_cause=side
		_island_spell(side,card,rule,target,grave_index,rune)
		_discard_cause=cause
		# The host still resolves Data Attraction, traps and mastery after
		# the card. Do not execute a second copy of an enchantment or dispel.
		super._apply_spell_effect(side,card,{"effect":"island"},target,grave_index,extra_ether,traps,specs,cast_target,post_specs)
	_sorcery=was_sorcery
	_end_group()

## Economy: the part of the price paid in health. Nothing prevents it, and
## a hero who could not live through it may not cast the card.
func _pay_with_health(side: int, amount: int) -> void:
	heroes[side].health-=amount
	_emit({"kind":"damage","target":side,"amount":amount})

func _drop_claw(side: int) -> void:
	heroes[side].erase("claw")
	heroes[side].erase("claw_save")

## What its runes give the creature they were cast with.
func _dress(id: int, card: String, rune: String) -> void:
	creatures[id].rune=rune
	if Runes.has(rune,"IREF"): _grow(id,Runes.size(printed(card))*Runes.count(rune,"IREF"))
	else: _refresh_stats(creatures[id])

## An original spell with Extra Targets or Extra Area, on the other creatures of
## the army it was aimed at, `most` of them at random.
func _repeat(side: int, card: String, rule: Dictionary, target: int, owner: int, most: int) -> void:
	var others:=valid_targets(card).filter(func(id: int):return id>=2 and id!=target and creatures[id].owner==owner)
	for id: int in _drawn_from(others,most):
		if not creatures.has(id): continue
		_site(id)
		match rule.effect:
			"damage": _damage(id,int(rule.amount))
			"hunger": if creatures[id].power>0: _damage(id,int(creatures[id].power))
			"destroy": _destroy(id,rule.get("no_regeneration",false))
			"enchant": _enchant(card,side,id,rule)
			"unsummon":
				_give_card(origin(id),creatures[id].card)
				_remove_creature(id,"unsummon")

## `most` of `choices` at random, all of them when there are no more.
func _drawn_from(choices: Array, most: int) -> Array:
	if most>=choices.size() and most>1: return choices
	var left:=choices.duplicate()
	var result: Array=[]
	while result.size()<most and not left.is_empty(): result.append(left.pop_at(random_index(left.size())))
	return result

func damage_targets(card: String, side: int, target := -1) -> Array[int]:
	var reached: Array=super.damage_targets(card,side,target)
	if _sparing>=0: reached=reached.filter(func(id: int):return id!=_sparing and (id<2 or creatures[id].owner!=_sparing))
	var result: Array[int]=[]
	result.assign(reached)
	return result

## The creatures a targeted card works on: the chosen one, with Extra Targets
## others at random, with Extra Area all it can reach. `gone`: never this one.
func _chosen(side: int, card: String, target: int, rune: String, gone := -1) -> Array:
	if Runes.has(rune,"IRAR") and not Runes.WIDER.has(card): return _reach(side,card,rune)
	var result: Array=[target] if creatures.has(target) else []
	var further:=Runes.count(rune,"IRTG")
	if further>0 and not result.is_empty():
		var others: Array=creatures.keys().filter(func(id: int):return id!=target and id!=gone and _target_error(card,id).is_empty())
		if card=="IS18":
			# Not one that has nothing to be freed of, while another has.
			var bound:=others.filter(func(id: int):return creatures[id].enchantments.any(func(e: Dictionary):return int(e.owner)!=side))
			if bound.size()>=further: others=bound
			elif not bound.is_empty():
				result.append_array(bound)
				further-=bound.size()
				others=others.filter(func(id: int):return id not in bound)
		result.append_array(_drawn_from(others,further))
	return result

func _entrance(side: int, card: String, arriving: int, target: int, slot: int, rune := "") -> void:
	if card=="IC11":
		var strong: Array=_chosen(side,card,arriving if target<0 else target,rune,arriving)
		for id: int in strong: _temporary(id,2,2,[],side if Runes.has(rune,"IRDU") else 1-side,Runes.count(rune,"IRDU"),arriving)
	elif card in ["IC03","IC08","IC13","IC23","IC29"]:
		for id: int in _chosen(side,card,target,rune):
			if not creatures.has(id): continue
			if not searching: _arrival_cue(arriving,card,id)
			match card:
				"IC08": _damage(id,1)
				"IC13": _damage(id,2)
				"IC23": _damage(id,6 if creatures[id].resting else 3)
				"IC03": _remove_creature(id,"exile")
				"IC29": _destroy(id,true)
	match card:
		"IC22","IC27","IL04":
			for enemy: Dictionary in army(1-side):
				if not _affected(enemy.id): continue
				if not searching: _arrival_cue(arriving,card,enemy.id)
				var damage:=1
				if card=="IC27": damage=4 if has_flag(enemy.id,"Fly") else 2
				_damage(enemy.id,damage)
				if card=="IL04" and _affected(enemy.id): _temporary(enemy.id,-1,0,[],1-side if Runes.has(rune,"IRDU") else -1,Runes.count(rune,"IRDU")-1,-1,false)
		"IC28": _loot(side,"IS17",card)
		"IL01":
			if target>=0 and slot>=0:
				heroes[target].grave.remove_at(slot)
				_grow(arriving,1)
				for again in Runes.count(rune,"IRTG"):
					var rest: Array=[]
					for owner in 2:
						for i in valid_grave_targets(card,owner): rest.append([owner,i])
					if rest.is_empty(): break
					var pick: Array=rest[random_index(rest.size())]
					heroes[pick[0]].grave.remove_at(pick[1])
					_grow(arriving,1)
		"IL05":
			if slot>=0 and target==side:
				_raise(side,slot,-1)
				for again in Runes.count(rune,"IRTG"): _raise(side,_another(side,card),-1)

## A random creature of the own graveyard that `card` could still take, or -1.
func _another(side: int, card: String) -> int:
	var left:=valid_grave_targets(card,side)
	return left[random_index(left.size())] if not left.is_empty() else -1

func _arrival_cue(arriving: int, card: String, target: int) -> void:
	event.emit({"kind":"island_arrival","target":target,"arrival":arriving,"card":card})

func _affected(id: int) -> bool:
	return creatures.has(id) and not has_flag(id,"NoAffect") and not in_plane(id)

## `until`: the turn at whose end the creature dies again, or -1.
func _raise(side: int, slot: int, until: int) -> void:
	if army(side).size()>=10 or slot<0 or slot>=heroes[side].grave.size(): return
	var card: String=heroes[side].grave.pop_at(slot)
	var id:=next_id
	_revive(side,card)
	if until>=0 and creatures.has(id):
		creatures[id].sick=false
		creatures[id].scroll=until

## `longer`: how many more of the turns it could end in it outlives. The current
## one counts, unless `now` is false.
func _temporary(id: int, power := 0, health := 0, flags: Array = [], expires := -1, longer := 0, arrival := -1, now := true) -> void:
	if not _affected(id): return
	var c: Dictionary=creatures[id]
	if not c.has("temporary"): c.temporary=[]
	var buff:={"id":next_enchantment,"kind":"island","power":power,"toughness":health,"flags":flags,
		"until_turn_of":attacker if expires<0 else expires}
	if longer>0 and now: buff.skip_end=turn_serial
	if longer>int(now): buff.keep=longer-int(now)
	next_enchantment+=1
	c.temporary.append(buff)
	_refresh_stats(c)
	_emit({"kind":"island_buff","arrival":arrival,"target":id,"power":power,"toughness":health,"card":_log_source_card})

func _heal(side: int, amount: int, card: String) -> void:
	var h: Dictionary=heroes[side]
	var gain:=mini(amount,int(h.maximum)-int(h.health))
	if gain<=0 or hero_fallen(side): return
	h.health+=gain
	_emit({"kind":"heal","target":side,"amount":gain,"card":card})

func _loot(side: int, card: String, source: String) -> void:
	_give_card(side,card,-1,true)
	_emit({"kind":"draw","side":side,"card":Runes.base(card),"source_card":source,"island_gift":true})

func _purge(id: int, side: int) -> void:
	for e: Dictionary in entity(id).get("enchantments",[]).duplicate():
		if e.owner!=side and dispellable(id,e,true): _dispel(id,e.id)

# Presentation receives only the sites actually chosen by this cast.
# It must never choose a target or read another random number itself.
func _site(id: int, full := false) -> void:
	if not searching and id>=0: event.emit({"kind":"island_site","target":id,"full":full})

func _island_spell(side: int, card: String, rule: Dictionary, target: int, choice: int, rune: String) -> void:
	var foe:=1-side
	var longer:=Runes.count(rune,"IRDU")
	if rule.effect=="enchant":
		for id: int in (_chosen(side,card,target,rune) if target_kind(card)=="creature" else [target]):
			if entity(id).is_empty(): continue
			_site(id)
			_enchant(card,side,id,rule)
			if not rune.is_empty() and not entity(id).is_empty() and entity(id).enchantments.size()>0 and entity(id).enchantments[-1].card==card: entity(id).enchantments[-1].rune=rune
			if creatures.has(id) and card=="IE10":
				creatures[id].resting=true
				_unassign(id)
		if card=="IL10":
			for n in Runes.value(card,"draw",rune): _draw(side,"",card)
		return
	match card:
		"IS01":
			for id: int in _chosen(side,card,target,rune):
				_site(id)
				_damage(id,Runes.value(card,"hit",rune))
		"IS02":
			for id: int in _chosen(side,card,target,rune):
				_site(id)
				creatures[id].resting=true
				if longer>0: creatures[id].cold=longer if longer>1 else true
		"IS03","IS04","IS12":
			var full: Array=_chosen(side,card,target,rune) if card=="IS04" else []
			for id: int in creatures.keys():
				if not creatures.has(id) or ((card!="IS03" or Runes.has(rune,"IRFI")) and creatures[id].owner!=foe): continue
				if _affected(id): _site(id,full.has(id))
				_damage(id,Runes.value(card,"hit" if card!="IS04" or full.has(id) else "rest",rune))
		"IS05","IS07":
			var ids: Array=attacks.duplicate()
			if Runes.has(rune,"IRAR"): ids=army(foe).map(func(c: Dictionary):return c.id)
			for id: int in ids:
				if _affected(id): _site(id)
				if card=="IS07": _temporary(id,-Runes.value(card,"blunt",rune),0,[],-1,longer)
				else: _damage(id,Runes.value(card,"hit",rune))
		"IS06":
			for id: int in _chosen(side,card,target,rune):
				if _affected(id) and not _paralysed(id):
					_site(id)
					creatures[id].resting=false
					creatures[id].sick=false
					if longer>0: _temporary(id,0,0,["Restless"])
		"IS08": _heal(side,Runes.value(card,"heal",rune),card)
		"IS10":
			for id: int in _chosen(side,card,target,rune):
				_site(id)
				_temporary(id,0,0,["Elusive"],side,longer)
		"IS11":
			_choose_draw(side,_sight_pick,card)
			_sight_pick={}
			for n in Runes.value(card,"draw",rune): _draw(side,"",card)
		"IS13":
			for id: int in _chosen(side,card,target,rune):
				if creatures.has(id):
					_site(id)
					_damage(foe,maxi(0,creatures[id].power)+Runes.value(card,"more",rune))
		"IS14":
			var gone:=1
			heroes[side].grave.remove_at(choice)
			for again in Runes.count(rune,"IRTG"):
				var second:=_another(side,card)
				if second>=0:
					heroes[side].grave.remove_at(second)
					gone+=1
			for i in gone*Runes.value(card,"draw",rune): _draw(side,"",card)
		"IS15":
			for id: int in _chosen(side,card,target,rune):
				_site(id)
				creatures[id].cold=longer+1 if longer>0 else true
		"IS16":
			# The next turn of the same hero is two turns away.
			heroes[side].claw=turn_serial+2*longer
			heroes[side].claw_save=Runes.value(card,"save",rune)
		"IS17":
			for n in Runes.value(card,"draw",rune):
				var found:=draw_menu(side,true)
				if not found.is_empty(): _choose_draw(side,found[0],card)
				else: _draw(side,"",card)
		"IS18":
			for id: int in _chosen(side,card,target,rune):
				_site(id)
				_purge(id,side)
			_heal(side,Runes.value(card,"heal",rune),card)
		"IS19": _dissolve(target,choice,rune)
		"IS20":
			for id in 2: _purge(id,side)
			if Runes.has(rune,"IRAR"):
				for id: int in creatures.keys():
					if creatures.has(id): _purge(id,side)
			for n in Runes.value(card,"draw",rune): _draw(side,"",card)
		"IE17":
			_look(side)
			if longer>0: heroes[side].look_again=longer
			for n in Runes.value(card,"draw",rune): _draw(side,"",card)
		"IL06":
			for id: int in _chosen(side,card,target,rune):
				_site(id)
				_rift=id
				_damage(id,Runes.value(card,"hit",rune))
				_rift=-1
		"IL07":
			for id: int in _chosen(side,card,target,rune):
				_site(id)
				_destroy(id,true)
		"IL08":
			var until:=turn_serial+2*longer
			_raise(side,choice,until)
			for again in Runes.count(rune,"IRTG"): _raise(side,_another(side,card),until)
		"IL09":
			_loot(side,heroes[side].grave.pop_at(choice),card)
			for again in Runes.count(rune,"IRTG"):
				var second:=_another(side,card)
				if second>=0: _loot(side,heroes[side].grave.pop_at(second),card)
			_heal(side,Runes.value(card,"heal",rune),card)

## Acid Blast on one enchantment, and with a rune on the newest one of another
## creature of that army, or of all of them.
func _dissolve(target: int, choice: int, rune: String) -> void:
	var picked: Array=[[target,choice]]
	var further:=Runes.count(rune,"IRTG")
	if further>0 or Runes.has(rune,"IRAR"):
		var others: Array=[]
		for key: int in valid_enchantment_targets("IS19"):
			var host:=find_enchantment(key)
			if host==target or creatures[host].owner!=creatures[target].owner: continue
			others=others.filter(func(pair: Array):return pair[0]!=host)
			others.append([host,key])
		picked+=_drawn_from(others,further if further>0 else 99)
	for pair: Array in picked:
		_site(pair[0])
		_dispel(pair[0],pair[1])
		_damage(pair[0],Runes.value("IS19","hit",rune))

func _look(side: int) -> void:
	heroes[side].vision=heroes[1-side].hand.duplicate()
	heroes[side].vision_turn=turn_serial
	_emit({"kind":"island_vision","side":side})

# Damage, burial, loot and the order of simultaneous deaths -----------------

func _kill(id: int) -> void:
	if id==_rift:
		_remove_creature(id,"exile")
		return
	super._kill(id)

func _damage(target: int, amount: int, combat := false, no_regeneration := false, linked := true, bypass := false, destroying := false) -> int:
	if target>=2 and amount>0 and not destroying and _affected_for_damage(target,combat,bypass):
		if _sorcery and not combat and _enchantment_count(target,"IE12")>0:
			_emit({"kind":"barrier","target":target,"amount":0})
			return 0
		for e: Dictionary in _worn(target,"IE02"):
			var soaked:=mini(amount,_spare(e))
			if soaked<=0: continue
			amount-=soaked
			e.soaked=soaked+(int(e.get("soaked",1)) if e.get("absorbed",-1)==turn_serial else 0)
			e.absorbed=turn_serial
			_emit({"kind":"barrier","target":target,"amount":amount})
		if amount<=0: return 0
	var dealt:=super._damage(target,amount,combat,no_regeneration,linked,bypass,destroying)
	if combat and target>=2 and dealt>0 and _striker>=2: _struck=true
	if not _fighting and creatures.has(target) and creatures[target].card=="IL02": _refresh_stats(creatures[target])
	return dealt

## A death or another trigger during a sorcery is not itself a sorcery.
func _trigger_damage(card: String, target: int, amount: int, source := -1) -> void:
	var before:=_sorcery
	_sorcery=profile.table("CombatSpells").get(card,{}).get("Class")=="Sorcery"
	super._trigger_damage(card,target,amount,source)
	_sorcery=before

func _affected_for_damage(id: int, combat: bool, bypass: bool) -> bool:
	return creatures.has(id) and (combat or not has_flag(id,"NoAffect")) and (bypass or not in_plane(id))

## The points a Troll Hide will still take off the next hit.
func _absorbs(id: int) -> int:
	return _worn(id,"IE02").reduce(func(total: int, e: Dictionary):return total+_spare(e),0)

func _spare(hide: Dictionary) -> int:
	return _amount(hide,"absorb")-(int(hide.get("soaked",1)) if hide.get("absorbed",-1)==turn_serial else 0)

## The host asks this once as it sets an attacker's whole damage.
func _doubles(id: int) -> bool:
	var twice:=super._doubles(id)
	if attacks.has(id):
		_pool_of=id
		_pool=maxi(0,creatures[id].power)*(2 if twice else 1)
	return twice

func _strike(source: int, target: int, amount: int, poisoned: Array[int]) -> void:
	if source==_pool_of:
		# The host gives a guard no more than its health and Stone Skin take.
		# A strong attacker has to spend a point on the Hide as well, or no
		# single creature could ever kill its wearer.
		if target>=2: amount+=_absorbs(target)
		amount=mini(amount,_pool)
		_pool-=amount
	# A hit the Hide stops completely leaves no wound to poison.
	var soaked:=target>=2 and not poisoned.has(target) and _absorbs(target)>=amount-2*_enchantment_count(target,"STSK")
	_striker=source
	_struck=false
	var wearer: Dictionary=creatures.get(source,{})
	var spears:=_worn(source,"IE03").map(func(e: Dictionary):return _amount(e,"hit")) if not wearer.is_empty() else []
	super._strike(source,target,amount,poisoned)
	_striker=-1
	if soaked: poisoned.erase(target)
	if _struck and not spears.is_empty() and wearer.get("shocked",-1)!=turn_serial:
		wearer.shocked=turn_serial
		for hit: int in spears: _trigger_damage("IE03",1-int(wearer.owner),hit,source)
	_struck=false

func _death_listener(dead: Dictionary, event_entry: Dictionary, returned: Dictionary) -> void:
	var who:=int(dead.owner)
	if event_entry.get("creature",false) and event_entry.target==dead.id:
		for c: Dictionary in creatures.values():
			if c.card=="IC30" and _affected(c.id): _growth[c.id]=int(_growth.get(c.id,0))+1
		var info:=entry(dead.card)
		if info.has("drop"): _loot(who,info.drop,dead.card)
		match dead.card:
			"IC01","IC18":
				for n in (2 if dead.card=="IC18" else 1): _draw(who,"",dead.card)
			"IC04": heroes[who].deer=int(heroes[who].get("deer",0))+2
			"IC15":
				_forming+=1
				for c: Dictionary in army(1-who):
					if has_flag(c.id,"Fly") or Runes.has(str(dead.get("rune","")),"IRAR"): _trigger_damage("IC15",c.id,1)
				_end_group()
	elif event_entry.target==dead.id and event_entry.has("effect"):
		var card: String=event_entry.effect.card
		if card=="IS09" and not returned.done:
			var owner:=int(dead.get("origin",who))
			var grave: Array=heroes[owner].grave
			var at:=grave.rfind(dead.card)
			if at>=0:
				grave.remove_at(at)
				returned.done=true
				_loot(owner,Runes.dressed(dead.card,str(dead.get("rune",""))),card)
			return
		if card=="IL12":
			_hero_damage_kind=2
			_trigger_damage(card,1-who if _bears(event_entry.effect,"IRFI") else who,_amount(event_entry.effect,"loss"))
			return
	super._death_listener(dead,event_entry,returned)

func _remove_creature(id: int, kind: String) -> void:
	if not creatures.has(id): return
	var code: String=creatures[id].card
	_forming+=1
	super._remove_creature(id,kind)
	if code in ["IC05","IC25"]: _refresh_armies()
	_end_group()

## Orders decide some bonuses. Refresh them when an order ends without the
## player's own click, or appears after the attackers were chosen.
func _summon(side: int, card: String, after_death := -1) -> void:
	super._summon(side,card,after_death)
	if card=="IC05":
		for id: int in attacks: _refresh_stats(creatures[id])

func _unassign(id: int) -> void:
	var released:=blocks.keys().filter(func(guard: int):return guard==id or blocks[guard]==id)
	if attacks.has(id): released.append(id)
	super._unassign(id)
	for unit: int in released:
		if creatures.has(unit): _refresh_stats(creatures[unit])

func _sync_attacks() -> void:
	var before:=attacks.duplicate()
	super._sync_attacks()
	if attacks==before: return
	for id: int in before+attacks:
		if creatures.has(id): _refresh_stats(creatures[id])

func _grow(id: int, by: int) -> void:
	if not creatures.has(id): return
	var c: Dictionary=creatures[id]
	c.growth=int(c.get("growth",0))+by
	_refresh_stats(c)
	_emit({"kind":"island_buff","target":id,"power":by,"toughness":by,"card":c.card})

func _end_group() -> void:
	_forming-=1
	if _forming>0 or _growth.is_empty(): return
	var pending:=_growth
	_growth={}
	for id: int in pending: _grow(id,pending[id])

# Combat and duration -------------------------------------------------------

func _paralysed(id: int) -> bool:
	return _enchantment_count(id,"IE10")>0

func cannot_rise(id: int) -> bool:
	return super.cannot_rise(id) or _paralysed(id) or creatures.get(id,{}).has("cold")

func regeneration_cost(id: int) -> int:
	var price:=super.regeneration_cost(id)
	for e: Dictionary in _worn(id,"IE16"):
		var own:=_amount(e,"ether")
		price=own if price==0 else mini(price,own)
	return price

func _hasty(c: Dictionary) -> bool:
	if c.flags.has("NoAffect") or c.get("plane",false): return false
	if _bears(c,"IRRA") or _enchantment_count(c.id,"IE06")>0: return true
	for other: Dictionary in creatures.values():
		if other.owner==c.owner and other.card=="IC25" and not other.get("plane",false): return true
	return false

func ready(id: int) -> bool:
	if not creatures.has(id): return false
	var c: Dictionary=creatures[id]
	return not c.resting and not _paralysed(id) and (not c.sick or _hasty(c))

func can_attack(id: int, declared := false) -> bool:
	var c: Dictionary=creatures.get(id,{})
	if c.is_empty() or _paralysed(id): return false
	if c.card=="IC17" and not c.enchantments.any(func(e: Dictionary):return e.owner==c.owner and _enchantment_active(id,e.card)): return false
	return super.can_attack(id,declared)

func block_problem(blocker: int, target: int) -> String:
	var problem:=super.block_problem(blocker,target)
	if not problem.is_empty(): return problem
	if _enchantment_count(blocker,"IE07")>0: return "The Stone Maul prevents blocking."
	if attacks.size()==1 and _enchantment_count(target,"IE19")>0 and creatures[blocker].power<creatures[target].power:
		return "Only a guard with at least as much power can block this lone attacker."
	if _enchantment_count(target,"IL10")>0 and (race(blocker) in UNDEAD or _enchantment_count(blocker,"IL11")>0):
		return "This guard cannot see through Dead Man."
	return ""

func _refresh_stats(c: Dictionary) -> void:
	super._refresh_stats(c)
	if c.get("plane",false): return
	var flags: Array[String]=[]
	if c.card=="IC06" or _enchantment_count(c.id,"IL11")>0: flags.append("InterceptElusive")
	if c.card=="IC09" or _enchantment_count(c.id,"IE13")+_enchantment_count(c.id,"IL11")>0: flags.append("InterceptFly")
	if _enchantment_count(c.id,"IE05")>0: flags.append("NoAttack")
	if _bears(c,"IRRA") or _enchantment_count(c.id,"IE06")>0: flags.append("NSS")
	if blocks.has(c.id):
		if c.card=="IC12" or (c.card=="IC09" and has_flag(blocks[c.id],"Fly")): flags.append("FS")
	if not flags.is_empty():
		if not c.has("granted"): c.granted=flags
		else: c.granted.append_array(flags)

func has_flag(id: int, flag: String) -> bool:
	if flag=="FS" and creatures.has(id):
		if _enchantment_count(id,"IE18")>0: return false
		if blocks.has(id) and _enchantment_count(blocks[id],"IE18")>0: return true
		for guard: int in blocks:
			if blocks[guard]==id and _enchantment_count(guard,"IE18")>0: return true
	return super.has_flag(id,flag)

## The host sums everything before it stops at zero. Hand it these bonuses as
## one more temporary effect, so weakening counts against them too.
func creature_stats(c: Dictionary, additional_gas := 0) -> Vector2i:
	var bonus:=_bonus(c)
	if bonus==Vector2i.ZERO: return super.creature_stats(c,additional_gas)
	var trial:=c.duplicate()
	trial.temporary=c.get("temporary",[])+[{"power":bonus.x,"toughness":bonus.y}]
	return super.creature_stats(trial,additional_gas)

func _bonus(c: Dictionary) -> Vector2i:
	var permanent:=int(c.get("growth",0))
	var result:=Vector2i(permanent,permanent)
	if c.get("plane",false): return result
	# Wounds taken in the fight itself come too late.
	if c.card=="IL02" and (_wounded.has(c.id) if _fighting else c.damage>0): result.x+=3
	if blocks.has(c.id): result.x+=_sum(c.id,"IE13","guard")
	if attacks.has(c.id) and not c.flags.has("NoAffect"):
		for other: Dictionary in creatures.values():
			if other.id!=c.id and other.owner==c.owner and other.card=="IC05" and not other.get("plane",false) \
				and (printed(c.card) in [1,2] or _bears(other,"IRAR")): result.x+=1
	return result

func _assign_block_now(blocker: int, target: int) -> bool:
	if not super._assign_block_now(blocker,target): return false
	if creatures.has(blocker): _refresh_stats(creatures[blocker])
	return true

func _toggle_attack_now(id: int) -> bool:
	if not super._toggle_attack_now(id): return false
	if creatures.has(id): _refresh_stats(creatures[id])
	return true

func _resolve_attacks() -> void:
	# A guard whose attacker falls has still blocked it, so remember the
	# assignments before the Barrier strikes.
	var guards:=blocks.keys()
	for e: Dictionary in _worn(1-attacker,"IE14") if not attacks.is_empty() else []:
		_forming+=1
		for id: int in army(attacker).map(func(c: Dictionary):return c.id) if _bears(e,"IRAR") else attacks.duplicate():
			if _affected(id): _trigger_damage("IE14",id,_amount(e,"hit"))
		_end_group()
	_refresh_armies()
	_wounded.assign(creatures.keys().filter(func(id: int):return creatures[id].damage>0))
	_fighting=true
	super._resolve_attacks()
	_fighting=false
	_pool_of=-1
	if phase==Phase.FINISHED: return
	for id: int in guards:
		if not creatures.has(id): continue
		for e: Dictionary in _worn(id,"IE04"): _heal(creatures[id].owner,_amount(e,"heal"),"IE04")
	# The Scroll's destruction and any real Death drops precede hand trimming.
	for c: Dictionary in creatures.values():
		if c.get("scroll",-1)==turn_serial:
			c.erase("scroll")
			_destroy(c.id)

func _turn_enchantments(at_start: bool) -> void:
	if at_start and setup.get("allods_opening", false) and attacker != first_side():
		# E2 already pays the first instalment as part of normal income.
		var turn: int = heroes[attacker].turns
		if turn == 2 or (turn == 1 and not second_battle()):
			heroes[attacker].mana += 1
	if not at_start:
		# Extra Duration put on more than once outlives this end as well.
		for c: Dictionary in creatures.values():
			for buff: Dictionary in c.get("temporary",[]):
				if int(buff.get("keep",0))<1 or buff.get("until_turn_of")!=attacker or int(buff.get("skip_end",-1))==turn_serial: continue
				buff.keep-=1
				buff.skip_end=turn_serial
	super._turn_enchantments(at_start)
	if at_start:
		var bonus:=int(heroes[attacker].get("deer",0))
		heroes[attacker].erase("deer")
		if bonus>0: _change_ether(attacker,bonus)
		for c: Dictionary in army(attacker):
			if c.get("cold") is int and c.cold>1: c.cold-=1
			else: c.erase("cold")
		for e: Dictionary in heroes[attacker].enchantments.duplicate():
			if e.card!="IE15": continue
			_forming+=1
			for c: Dictionary in creatures.values():
				if _bears(e,"IRFI") and c.owner==attacker: continue
				if _affected(c.id) and (_bears(e,"IRAR") or not has_flag(c.id,"Fly")): _trigger_damage(e.card,c.id,_amount(e,"hit"))
			_end_group()
		var looks:=int(heroes[attacker].get("look_again",0))
		if looks>0:
			if looks>1: heroes[attacker].look_again=looks-1
			else: heroes[attacker].erase("look_again")
			_look(attacker)
	else:
		for holder: int in [attacker]+creatures.keys():
			if holder>=2 and (not creatures.has(holder) or creatures[holder].owner!=attacker): continue
			for e: Dictionary in entity(holder).get("enchantments",[]).duplicate():
				if e.card not in ["IE10","IE11"] or int(e.born)>=turn_serial: continue
				if int(e.get("lasting",0))<_borne(e,"IRDU"):
					e.lasting=int(e.get("lasting",0))+1
					continue
				_remove_enchantment(holder,e.id,false)
		if heroes[attacker].get("claw",-1)<=turn_serial: _drop_claw(attacker)
		heroes[attacker].erase("vision")
		heroes[attacker].erase("vision_turn")
	_refresh_armies()

# Activated powers ---------------------------------------------------------

func abilities(id: int) -> Array[Dictionary]:
	var result:=super.abilities(id)
	if not creatures.has(id): return result
	if creatures[id].card=="IC20":
		result.append({"key":"island_bolt","effect":"island_bolt","card":"IC20","target":"creature","cost":1,
			"name":card_name("IC20"),"phase":"attack","ready":true,"amount":2})
	if _enchantment_count(id,"IE08")>0:
		result.append({"key":"island_bow","effect":"island_bow","card":"IE08","target":"creature","cost":0,
			"name":card_name("IE08"),"phase":"defence","ready":true,"amount":_bow(id)})
	return result

func _bow(id: int) -> int:
	return _worn(id,"IE08").reduce(func(most: int, e: Dictionary):return maxi(most,_amount(e,"hit")),0)

func _first_creature_target_error(id: int, definition: Dictionary, target: int) -> String:
	if creatures.has(target) and creatures[id].owner!=creatures[target].owner and _masked(creatures[id].card,target,id):
		return "This creature is hidden from the attacker."
	if definition.key in ["island_bolt","island_bow"]:
		if not _affected(target) or not targetable(target) or creatures[target].owner==creatures[id].owner: return "Choose an enemy creature."
		if definition.key=="island_bow" and not attacks.has(target): return "Choose an attacker."
		return ""
	return super._first_creature_target_error(id,definition,target)

## The same shield for the other kinds of creature ability, so a button does
## not light up for a target the rules then refuse.
func _dispel_ability_error(side: int, key: String, holder: int, enchantment: Dictionary) -> String:
	return _cloaked(side,holder) if _cloaked(side,holder) else super._dispel_ability_error(side,key,holder,enchantment)

func _pale_enchantment_error(side: int, d: Dictionary, holder: int, chosen: Dictionary) -> String:
	return _cloaked(side,holder) if _cloaked(side,holder) else super._pale_enchantment_error(side,d,holder,chosen)

func _pale_creature_target_error(id: int, ability: Dictionary, target: int) -> String:
	if creatures.has(target) and creatures[id].owner!=creatures[target].owner and _masked(creatures[id].card,target,id):
		return "This creature is hidden from the attacker."
	return super._pale_creature_target_error(id,ability,target)

func _cloaked(side: int, holder: int) -> String:
	if creatures.has(holder) and creatures[holder].owner!=side and _enchantment_count(holder,"IE20")>0: return "This creature is hidden from the attacker."
	return ""

func can_use_ability(id: int, key: String, listed: Variant = null) -> bool:
	if id>=2 and _silenced(active_side()): return false
	if key in ["island_bolt","island_bow"]:
		if not creatures.has(id) or attacks.has(id) or blocks.has(id): return false
		if key=="island_bow" and phase!=Phase.DEFENCE: return false
	return super.can_use_ability(id,key,listed)

func _use_ability(id: int, ability: String, target := -1, enchantment_id := -1, amount := -1) -> bool:
	if id>=2 and _silenced(active_side()): return _fail("Feeblemind prevents creature abilities this attack.")
	if id>=2 and creatures.has(id) and creatures.has(target) and creatures[id].owner!=creatures[target].owner and _masked(creatures[id].card,target,id):
		return _fail("This creature is hidden from the attacker.")
	if ability not in ["island_bolt","island_bow"]: return super._use_ability(id,ability,target,enchantment_id,amount)
	if not can_use_ability(id,ability): return _fail("That creature cannot fire now.")
	var problem:=_first_creature_target_error(id,{"key":ability},target)
	if not problem.is_empty(): return _fail(problem)
	var side:=active_side()
	var card:="IC20" if ability=="island_bolt" else "IE08"
	creatures[id].resting=true
	if card=="IC20": _spend_ether(side,1)
	_emit({"kind":"ability","side":side,"source":id,"ability":ability,"name":card_name(card),"target":target})
	var hits: Array=[target]
	var further:=_borne(creatures[id],"IRTG")
	if card=="IC20" and (further>0 or _bears(creatures[id],"IRAR")):
		var others:=army(1-int(creatures[id].owner)).map(func(c: Dictionary):return c.id).filter(func(other: int):return other!=target and _affected(other))
		if further>0: others=others.filter(func(other: int):return _first_creature_target_error(id,{"key":ability},other).is_empty())
		hits+=_drawn_from(others,further if further>0 else 99)
	var amount_now:=2 if card=="IC20" else _bow(id)
	for hit: int in hits:
		if hit!=target: _site(hit)
		_damage(hit,amount_now)
	_finish_action()
	return true

## Mixed E2 duels only. A Channel payment heals the enemy as well as
## damaging its caster. A short search can reject every payment before
## looking at the summon. Only consider this if the AI would otherwise pass.
func channel_opening() -> Dictionary:
	if profile.id!="el2" or phase!=Phase.ATTACK: return {}
	var hero: Dictionary=heroes[attacker]
	var index: int=hero.hand.find("CHNL")
	if index<0 or int(hero.turns)>2 or not army(attacker).is_empty(): return {}
	if not can_cast_from_hand(index): return {}
	# Keep at least two thirds of our life. Pay just enough for the
	# largest untargeted creature we can afford, then resume normal play.
	var need:=0
	var body:=""
	for card: String in hero.hand:
		if not is_summon(card) or target_kind(card)!="none": continue
		var price:=cost(card)
		if price<=available_mana(attacker): return {}
		var gap:=price-available_mana(attacker)+cost("CHNL")
		if gap>need and gap*3<=int(hero.health):
			need=gap
			body=card
	if need==0: return {}
	var trial:=search_copy()
	var possible:=trial.cast(index,-1,-1,need) and trial.phase==Phase.ATTACK
	if possible:
		var slot: int=trial.heroes[attacker].hand.find(body)
		possible=slot>=0 and trial.can_cast_from_hand(slot)
	if trial.scripts!=null and trial.scripts.search_only: trial.scripts.close()
	if not possible: return {}
	return {"kind":"cast","index":index,"card":"CHNL","target":-1,"grave":-1,"power":need}

## Ordering only. The regular rules search applies each command on a copy
## and values the result, including healing, trades and possible blocks.
func cast_priority(move: Dictionary) -> float:
	var card: String=move.card
	var c: Dictionary=creatures.get(move.target,{})
	var code:=Runes.base(card)
	var rune:=Runes.set_of(card)
	if is_summon(code):
		if code=="IC11" and not c.is_empty() and ready(c.id): return 1.03
		return 0.81+minf(0.18,printed(code)*0.02)
	if phase==Phase.DEFENCE: return 0.92
	if code=="IS13" and not c.is_empty() and heroes[c.owner].health<=c.power: return 1.3
	if code=="IS16":
		for candidate: String in heroes[attacker].hand:
			if printed(candidate)>=5 and cost(candidate)-3<=available_mana(attacker)-cost(code): return 0.97
		return 0.0
	if code in ["IS04","IS12","IL07","IL08"]: return 0.87
	if code in ["IS01","IL06"] and not c.is_empty(): return 0.9 if c.toughness-c.damage<=maxi(2,Runes.value(code,"hit",rune)) else 0.35
	if code=="IS02": return _dazzle_priority(card)
	if code in ["IS11","IS17","IE17","IS14"]: return 0.6
	if code=="IS19" and not c.is_empty():
		return 0.02 if _enchantment_by_id(c.id,move.grave).get("owner")==_me() else 0.55
	return 0.56

## Fireworks only pay before an attack, and best when nobody is left to block.
func _dazzle_priority(card: String) -> float:
	var side:=_me()
	var force:=0
	for unit: Dictionary in army(side):
		if ready(unit.id) and not has_flag(unit.id,"NoAttack"): force+=int(unit.power)
	var rune:=Runes.set_of(card)
	if force==0: return 0.5 if Runes.has(rune,"IRDU") else 0.05
	var guards:=army(1-side).filter(func(unit: Dictionary) -> bool: return ready(unit.id)).size()
	if guards>(_reach(side,"IS02",rune).size() if Runes.has(rune,"IRAR") else 1+Runes.count(rune,"IRTG")): return 0.6
	return 1.3 if force>=heroes[1-side].health else 1.02

## Credit ongoing effects the host's score for stats and hand size cannot see.
## One card in hand is worth roughly 0.8. Use public board state and counts,
## without reading the opponent's spells or the outcome of future draws.
func delayed_worth(side: int) -> float:
	var worth := 0.0
	var hero: Dictionary = heroes[side]
	for effect: Dictionary in hero.enchantments:
		match effect.card:
			"IE11":
				# Feeblemind restricts the wearer on their next attack.
				worth -= (1.8 if hero.hand.size() > 1 and hero.channels >= 3 else 0.6) * (1.0 + 0.6 * maxi(0, _borne(effect, "IRDU") - int(effect.get("lasting", 0))))
			"IE14":
				# One point before blows is most valuable against a swarm.
				var threat := 0.0
				for unit: Dictionary in creatures.values():
					if unit.owner == side or not _affected(unit.id) or has_flag(unit.id, "NoAttack"): continue
					threat += 0.7 if unit.toughness <= 1 else 0.22
				worth += (0.68 + minf(threat, 1.2)) * (1.0 + 0.7 * _borne(effect, "IREF")) * (1.25 if _bears(effect, "IRAR") else 1.0)
			"IE15":
				# A normal Fire Wall hits friendly ground creatures as well.
				var net := 0
				for unit: Dictionary in creatures.values():
					if not _affected(unit.id) or (not _bears(effect, "IRAR") and has_flag(unit.id, "Fly")): continue
					if unit.owner != side: net += 1
					elif not _bears(effect, "IRFI"): net -= 1
				worth += 0.95 + (0.5 + 0.4 * _borne(effect, "IREF")) * clampi(net, -3, 3)
	for unit: Dictionary in creatures.values():
		if unit.enchantments.is_empty() or origin(unit.id) != side: continue
		if _enchantment_count(unit.id, "IS09") > 0:
			# A portal returns at most one card, even after a change of control.
			var trigger: bool = entry(unit.card).get("timing", "") in ["Cast", "Death"]
			worth += 1.04 if trigger else 0.79
	for unit: Dictionary in army(side): worth += _kept_worth(unit)
	return worth

## Protection, sight and a second turn's hold change no number the host adds
## up, so the computer saw a spent card and no gain, and kept these cards in
## hand. Count them once, by the size of the body that carries them.
func _kept_worth(unit: Dictionary) -> float:
	var worth := 0.0
	var size := minf(1.0, float(unit.power + unit.toughness) / 10.0)
	var counted := {}
	for e: Dictionary in unit.enchantments:
		if counted.has(e.card) or not _enchantment_active(unit.id, e.card): continue
		counted[e.card] = true
		match e.card:
			"IE08": worth += 1.2 + 0.7 * _borne(e, "IREF")
			"IE12", "IE20": worth += 0.6 + 0.6 * size
			"IE13":
				if unit.card != "IC09" and not has_flag(unit.id, "Fly") and _foe_has(unit.owner, ["Fly"]): worth += 1.2
			"IL11":
				if _foe_has(unit.owner, ["Fly", "Elusive"]): worth += 1.2
			"IE16":
				if not unit.flags.any(func(f: String): return f.begins_with("Regen")): worth += 0.7 + size
			"IE18": worth -= (1.4 if unit.flags.has("FS") else 0.7) + 0.5 * size
			"IE10":
				worth -= (0.4 + 0.8 * size) * maxi(0, _borne(e, "IRDU") - int(e.get("lasting", 0)))
			"IL12":
				if _bears(e, "IRFI"): worth += 0.4
	# Invisibility's longer rune still holds for the next attack.
	for effect: Dictionary in unit.get("temporary", []):
		if effect.get("flags", []).has("Elusive") and int(effect.get("skip_end", -9)) >= turn_serial - 1: worth += (0.3 + 0.7 * size) * (1 + int(effect.get("keep", 0)))
	return worth

func _foe_has(side: int, flags: Array) -> bool:
	return army(1 - side).any(func(c: Dictionary): return flags.any(func(f: String): return c.flags.has(f)))
