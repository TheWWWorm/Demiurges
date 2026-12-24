class_name ELAllodsChoices
extends ELAllodsPanel
## An offer consists of the same legal destinations that the AI sees.
## The whole upright card takes the choice. Never roll a second target here.
signal chosen(command: Dictionary)
signal cancelled
const PAGE:=5
var actions: Array=[]
var heading:=""
var battle: ELAllodsDuel
var offset:=0
var vision:=false
var _tiles: Array[Button]=[]
var _active: Button

static func needed(d: ELAllodsDuel, index: int) -> bool:
	var cards: Array=d.heroes[d.active_side()].hand
	if index<0 or index>=cards.size(): return false
	var key: String=cards[index]
	if not d.island(key): return false
	if d.target_kind(key) in ["grave","enchantment","draw"] or key=="IC11": return true
	# A card with a rune always shows both versions, also when only one of them
	# can be cast: the other one says why not.
	return not d.rune_at(d.active_side(),index).is_empty()

## Question the Dead always draws two. In an island duel the identity of
## our payment matters only if we can bring that creature back later.
## Preserve the choice against native spells and never read an enemy hand.
static func _spend_oldest(d: ELAllodsDuel, owner: int) -> bool:
	if d.heroes[1-owner].faction!=ELAllodsProfile.COLOR: return false
	var hero: Dictionary=d.heroes[owner]
	for code in ["IL05","IL08","IL09"]:
		if code in hero.deck or code in hero.hand: return false
	return true

func _start(d: ELAllodsDuel, title: String, peek:=false) -> void:
	dress(d.catalogue())
	battle=d
	heading=title
	vision=peek
	actions.clear()
	offset=0
	shade.color=Color(0.018,0.008,0.002,0.57)
	_margin=Vector2(-30,-44)
	_fit()

func offer(d: ELAllodsDuel, index: int) -> void:
	var owner:=d.active_side()
	var held: String=d.heroes[owner].hand[index]
	var targets:=d.target_kind(held)
	_start(d,{"IS11":"Clairvoyance   ·   Take a spell","IC11":"Choose who to strengthen",
		"IS19":"Acid Blast   ·   Choose an enchantment"}.get(held,
		d.card_name(held)+"   ·   "+_t("Choose a creature") if targets=="grave" else "Choose a spell"))
	var legal:=d.island_commands(index)
	if held=="IS14" and not legal.is_empty() and _spend_oldest(d,owner):
		_choose(legal[0])
		return
	var offered:={}
	for move: Dictionary in legal:
		var key: String=move.card
		var id: int=move.target
		var slot: int=move.grave
		var line: Dictionary
		if key=="IS11":
			var pick: Dictionary=d.draw_menu(owner)[slot]
			line=read_card(d.catalogue(),pick.card)
			if not pick.rune.is_empty(): line.hint=_t("Rune: %s")%d.catalogue().rune_caption(pick.rune)
		elif targets=="grave" and id>=0:
			var grave: Array=d.heroes[id].grave
			var card: String=grave[slot]
			var identity:=str(id)+"/"+card
			if offered.has(identity): continue
			offered[identity]=true
			line=read_card(d.catalogue(),card)
			line.hint=_t("Your graveyard" if id==owner else "Enemy graveyard")
			if grave.count(card)>1: line.hint+="   ×"+str(grave.count(card))
		elif key=="IS19":
			line=read_card(d.catalogue(),d._enchantment_by_id(id,slot).card)
			var wearer: Dictionary=d.creatures[id]
			line.erase("price")
			line.badges=[wearer.card]
			line.tag=_t("On %s")%d.card_name(wearer.card)
			line.tag+="   ·   %d/%d"%[wearer.power,wearer.toughness-wearer.damage]
			line.hint=_t("Your ally" if wearer.owner==owner else "Enemy creature")
			line.hint+=" #"+str(_rank(id))+"   ·   "+_t("1 damage")
		elif key=="IC11":
			line=read_card(d.catalogue(),d.creatures[id].card if id>=2 else held)
			if id>=2:
				var c: Dictionary=d.creatures[id]
				line.stats=Vector2i(c.power,c.toughness-c.damage)
				line.damaged=c.damage>0
				line.tag=_status(id)+"   ·   #"+str(_rank(id))
				line.badges=[]
				for effect: Dictionary in c.enchantments:
					line.badges.append(effect.card)
			else: line.tag="The new Shaman"
			# The player pays for the Shaman once. The figures on offer
			# are already in play, so don't quote their summoning costs.
			line.erase("price")
			line.text="Strengthen until your next turn."
			line.hint="+2/+2    →    %d/%d"%[line.stats.x+2,line.stats.y+2]
		else:
			if offered.has(key): continue
			offered[key]=true
			line=read_card(d.catalogue(),key)
			line.price=d.cost(key)
			line.title=d.card_name(held)
			line.tag=_t("Rune: %s")%d.catalogue().rune_caption(key) if move.power else _t("Without the rune")
			if d.target_kind(key)=="creature":
				move=move.duplicate()
				move.target=-2 # Next click selects a figure directly in the arena.
		line.move=move
		actions.append(line)
	var rune:=d.rune_at(owner,index)
	for code: String in [held,rune]:
		if rune.is_empty() or offered.has(code): continue
		var line:=read_card(d.catalogue(),code)
		line.price=d.cost(code)
		line.title=d.card_name(held)
		line.tag=_t("Rune: %s")%d.catalogue().rune_caption(code) if code==rune else _t("Without the rune")
		line.blocked=true
		line.hint=_t("Needs %d ether, you have %d")%[d.cost(code),d.available_mana(owner)] if d.available_mana(owner)<d.cost(code) else _t(d.version_error(index,code))
		line.move={}
		if code==held: actions.push_front(line)
		else: actions.append(line)
	# Grave copies are grouped by owner and identity. Resolve a sole option
	# directly, after grouping. Show Acid Blast even with one enchantment
	# so the player can see which creature will be wounded before casting.
	if actions.size()==1 and held!="IS19" and (targets=="grave" or actions[0].move.target==-1):
		_choose(actions[0].move)
		return
	_render()

func _status(id: int) -> String:
	if battle.attacks.has(id): return _t("Attacking")
	var creature: Dictionary=battle.creatures[id]
	if creature.resting: return _t("Resting")
	if battle.can_attack(id): return _t("Ready")
	if creature.sick and not battle.ready(id): return _t("Just summoned")
	return _t("Cannot attack")

func _rank(id: int) -> int:
	var army:=battle.army(battle.creatures[id].owner)
	for i in army.size():
		if army[i].id==id: return i+1
	return 0

func reveal(d: ELAllodsDuel, side: int) -> void:
	_start(d,"Field of Vision   ·   Enemy hand",true)
	for code: String in d.heroes[side].get("vision",[]):
		var item:=read_card(d.catalogue(),code)
		item.move={}
		actions.append(item)
	if actions.is_empty(): heading="The enemy hand is empty"
	_render()

func _render() -> void:
	show()
	clear(sheet)
	_tiles.clear()
	_active=null
	var n:=mini(PAGE,actions.size()-offset)
	var w:=minf(338,floorf((1176.0-(n-1)*23)/maxi(1,n)))
	var h:=maxf(428,w+156) if n>3 else w+164
	if n==0: h=60
	var gap:=34 if n<4 else 23
	var left:=roundf((SIZE.x-n*w-(n-1)*gap)*0.5)
	var top:=roundf((SIZE.y-h)/2)
	if n==0: top=SIZE.y*0.5
	var banner:=Rect2(320,top-83,640,56)
	var title:=label(sheet,banner,heading,34,LIT,true,CENTER)
	title.add_theme_constant_override("outline_size",6)
	title.add_theme_color_override("font_outline_color",Color("140901cc"))
	for i in n:
		var item: Dictionary=actions[i+offset]
		var area:=Rect2(left+i*(w+gap),top,w,h)
		var b:=hot(sheet,area,_choose.bind(item.move))
		_tiles.append(b)
		var name_parts: Array=[item.title,_t(item.get("tag",""))]
		if item.has("price"): name_parts.append(str(item.price)+" "+_t("ether"))
		if item.has("stats"): name_parts.append("%d / %d"%[item.stats.x,item.stats.y])
		name_parts.append(_t(item.text))
		if item.has("hint"): name_parts.append(_t(item.hint))
		var attached:=PackedStringArray()
		for code: String in item.get("badges",[]):
			attached.append(battle.card_name(code))
		if not attached.is_empty(): name_parts.append(", ".join(attached))
		b.accessibility_name=". ".join(name_parts.map(func(part: String) -> String: return part.trim_suffix(".")))
		b.add_theme_stylebox_override("focus",StyleBoxEmpty.new())
		b.name="Choice"+str(i)
		b.pivot_offset=area.size*0.5
		var card:=face(b,Rect2(Vector2.ZERO,area.size),item)
		if item.get("blocked",false):
			card.modulate=Color(0.5,0.5,0.5)
			strip(b,Rect2(18,h-61,w-36,31),item.hint,17,CORAL)
			b.disabled=true
			b.focus_mode=Control.FOCUS_NONE
			b.mouse_default_cursor_shape=Control.CURSOR_ARROW
		var rules:=card.get_node("Rules") as Label
		if rules.max_lines_visible>0: attached.insert(0,_t(item.text))
		if not attached.is_empty(): b.tooltip_text="\n".join(attached)
		if not vision:
			var key_label:=label(b,Rect2(40,0,w-80,22),str(i+1),17,LIT,true,CENTER)
			key_label.add_theme_constant_override("outline_size",4)
		if not b.disabled: b.mouse_entered.connect(b.grab_focus)
		b.focus_entered.connect(_light.bind(b,true))
		b.focus_exited.connect(_light.bind(b,false))
		ELUiSounds.bind(b,battle.profile,"DuEdit")
		if is_inside_tree():
			card.pivot_offset=area.size*0.5
			card.scale=Vector2(0.90,0.90)
			card.modulate.a=0.1
			var t:=card.create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
			t.tween_property(card,"scale",Vector2.ONE,0.15).set_delay(i*0.025)
			t.tween_property(card,"modulate:a",1.0,0.12).set_delay(i*0.025)
	var y:=top+h+31
	if actions.size()>PAGE:
		var page:="%d / %d"%[int(offset/PAGE)+1,ceili(float(actions.size())/PAGE)]
		button(sheet,Rect2(331,y,175,43),"‹    Previous",_turn.bind(-PAGE)).disabled=offset==0
		button(sheet,Rect2(774,y,175,43),"Next    ›",_turn.bind(PAGE)).disabled=offset+PAGE>=actions.size()
		label(sheet,Rect2(955,y,82,43),page,19,LIT,true,CENTER)
	button(sheet,Rect2(539,y,202,43),"Close" if vision else "Cancel   ·   Esc",cancel)
	for tile in _tiles:
		if tile.disabled: continue
		tile.grab_focus()
		break

func _light(b: Button, on: bool) -> void:
	if not b.is_inside_tree(): return
	if on and _active and _active!=b: _light(_active,false)
	if on: _active=b
	elif _active==b: _active=null
	b.z_index=1 if on else 0
	b.modulate=Color(1.17,1.14,1.07) if on else Color.WHITE
	b.scale=Vector2.ONE*(1.038 if on else 1.0)

func _turn(n: int) -> void:
	if offset+n<0 or offset+n>=actions.size(): return
	offset+=n
	_render()

func _choose(move: Dictionary) -> void:
	if vision:
		cancel()
		return
	hide()
	battle=null
	chosen.emit(move)

func cancel() -> void:
	hide()
	battle=null
	cancelled.emit()

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree(): return
	if event.is_action_pressed("ui_cancel") or (event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_RIGHT):
		get_viewport().set_input_as_handled()
		cancel()
	elif event is InputEventKey and event.pressed and not event.echo:
		var number:=int(event.keycode)-KEY_1
		if number>=0 and number<_tiles.size() and not vision:
			get_viewport().set_input_as_handled()
			if not _tiles[number].disabled: _choose(actions[offset+number].move)
		elif event.keycode in [KEY_PAGEUP,KEY_PAGEDOWN]:
			get_viewport().set_input_as_handled()
			_turn(-PAGE if event.keycode==KEY_PAGEUP else PAGE)
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		get_viewport().set_input_as_handled()
		_turn(-PAGE if event.button_index==MOUSE_BUTTON_WHEEL_UP else PAGE)
