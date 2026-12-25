class_name ELAllodsChoices
extends ELAllodsPanel
## An offer consists of the same legal destinations that the AI sees.
## The whole upright card takes the choice. Never roll a second target here.
signal chosen(command: Dictionary)
signal cancelled
const PAGE:=5
## The two small cards of a choice between the plain spell and its runes. They
## leave the battlefield in sight, and grow only as far as a long text needs.
const VERSION:=Vector2(204,262)
const VERSION_PICTURE:=104.0
## A unit of the sheet is at least this many pixels of the window for them, and
## for fingers they are larger still.
const VERSION_PIXELS:=1.3
const VERSION_TOUCH:=1.5
var actions: Array=[]
var heading:=""
var battle: ELAllodsDuel
var offset:=0
var vision:=false
## Whether the plain card and the one with its runes are on offer.
var paired:=false
var _tiles: Array[Button]=[]
var _active: Button
## Holds the two small cards, their heading and button; null for other offers.
var _pair: Control

func _fit() -> void:
	super()
	if is_instance_valid(_pair): _pair.scale=Vector2.ONE*pair_scale(sheet.scale.x,ELTouchInput.enabled)

static func pair_scale(real: float, touch: bool) -> float:
	return clampf(VERSION_PIXELS/maxf(real,0.01),VERSION_TOUCH if touch else 1.0,2.0)

static func needed(d: ELAllodsDuel, index: int) -> bool:
	var cards: Array=d.heroes[d.active_side()].hand
	if index<0 or index>=cards.size(): return false
	# A card with runes always shows both versions, also when only one of them
	# can be cast: the other one says why not.
	return _picks(d,cards[index]) or not d.rune_at(d.active_side(),index).is_empty()

## Whether a card of the islands asks for more than a click on the field.
static func _picks(d: ELAllodsDuel, code: String) -> bool:
	return d.island(code) and (d.target_kind(code) in ["grave","enchantment","draw"] or ELAllodsProfile.base(code)=="IC11")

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
	paired=false
	actions.clear()
	offset=0
	shade.color=Color(0.018,0.008,0.002,0.57)
	_pair=null
	_margin=Vector2(-30,-44)
	_fit()

## The plain card and the card with all its runes side by side.
func _versions(d: ELAllodsDuel, index: int, made: String) -> void:
	var owner:=d.active_side()
	var held: String=d.heroes[owner].hand[index]
	_start(d,"Choose a spell")
	paired=true
	# Little of the field is covered, so it need not go dark.
	shade.color.a=0.3
	var legal:=d.island_commands(index)
	for code: String in [held,made]:
		var line:=read_card(d.catalogue(),code)
		line.price=d.cost(code)
		line.title=d.card_name(held)
		line.runes=ELAllodsRunes.kinds(code)
		line.tag=d.catalogue().rune_caption(code) if code==made else _t("Without runes")
		var moves:=legal.filter(func(move: Dictionary) -> bool: return move.card==code)
		if moves.is_empty():
			line.blocked=true
			line.hint=_t("Needs %d ether, you have %d")%[d.cost(code),d.available_mana(owner)] if d.available_mana(owner)<d.cost(code) else _t(d.version_error(index,code))
			line.move={}
		else:
			line.move=moves[0].duplicate()
			if _picks(d,code): line.move.pick=code
			# The next click selects a figure or a portrait in the arena.
			elif d.target_kind(code)!="none" and (line.move.target>=0 or not d.island(code)): line.move.target=-2
		actions.append(line)
	_render()

func offer(d: ELAllodsDuel, index: int, picked:="") -> void:
	var owner:=d.active_side()
	var made:=d.rune_at(owner,index)
	if picked.is_empty() and not made.is_empty():
		_versions(d,index,made)
		return
	var code: String=d.heroes[owner].hand[index] if picked.is_empty() else picked
	var held:=ELAllodsProfile.base(code)
	var targets:=d.target_kind(code)
	_start(d,{"IS11":"Clairvoyance   ·   Take a spell","IC11":"Choose who to strengthen",
		"IS19":"Acid Blast   ·   Choose an enchantment"}.get(held,
		d.card_name(held)+"   ·   "+_t("Choose a creature") if targets=="grave" else "Choose a spell"))
	var legal:=d.island_commands(index).filter(func(move: Dictionary) -> bool: return move.card==code)
	if held=="IS14" and not legal.is_empty() and _spend_oldest(d,owner):
		_choose(legal[0])
		return
	var offered:={}
	for move: Dictionary in legal:
		var id: int=move.target
		var slot: int=move.grave
		var line: Dictionary
		if held=="IS11":
			var pick: Dictionary=d.draw_menu(owner)[slot]
			line=read_card(d.catalogue(),pick.card)
			if not pick.rune.is_empty():
				line.runes=ELAllodsRunes.kinds(pick.rune)
				line.hint=d.catalogue().rune_caption(pick.rune)
				line.note=line.hint
				if line.runes.size()>1 and _line_width(line.hint,14)>230: line.hint=_t("Runes: %d")%line.runes.size()
		elif targets=="grave" and id>=0:
			var grave: Array=d.heroes[id].grave
			var card: String=grave[slot]
			var identity:=str(id)+"/"+card
			if offered.has(identity): continue
			offered[identity]=true
			line=read_card(d.catalogue(),card)
			line.hint=_t("Your graveyard" if id==owner else "Enemy graveyard")
			if grave.count(card)>1: line.hint+="   ×"+str(grave.count(card))
		elif held=="IS19":
			line=read_card(d.catalogue(),d._enchantment_by_id(id,slot).card)
			var wearer: Dictionary=d.creatures[id]
			line.erase("price")
			line.badges=[wearer.card]
			line.tag=_t("On %s")%d.card_name(wearer.card)
			line.tag+="   ·   %d/%d"%[wearer.power,wearer.toughness-wearer.damage]
			line.hint=_t("Your ally" if wearer.owner==owner else "Enemy creature")
			line.hint+=" #"+str(_rank(id))+"   ·   "+_t("%d damage")%ELAllodsRunes.value(held,"hit",ELAllodsRunes.set_of(code))
		else:
			line=read_card(d.catalogue(),d.creatures[id].card if id>=2 else code)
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
			line.text="Strengthen until your next turn." if not ELAllodsRunes.has(ELAllodsRunes.set_of(code),"IRDU") else str(d.entry(code).text)
			line.hint="+2/+2    →    %d/%d"%[line.stats.x+2,line.stats.y+2]
		line.move=move
		actions.append(line)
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
	var host:=sheet
	_pair=null
	if paired:
		_pair=Control.new()
		_pair.pivot_offset=SIZE*0.5
		place(sheet,_pair,Rect2(Vector2.ZERO,SIZE))
		host=_pair
		_fit()
	var n:=mini(PAGE,actions.size()-offset)
	var w:=minf(338,floorf((1176.0-(n-1)*23)/maxi(1,n)))
	var h:=maxf(428,w+156) if n>3 else w+164
	if n==0: h=60
	if paired:
		w=VERSION.x
		h=VERSION.y
		for item: Dictionary in actions: h=maxf(h,_version_room(item))
	var gap:=18 if paired else (34 if n<4 else 23)
	var left:=roundf((SIZE.x-n*w-(n-1)*gap)*0.5)
	var top:=roundf((SIZE.y-h)/2)
	if n==0: top=SIZE.y*0.5
	var banner:=Rect2(320,top-36,640,30) if paired else Rect2(320,top-83,640,56)
	var title:=label(host,banner,heading,20 if paired else 34,LIT,true,CENTER)
	title.add_theme_constant_override("outline_size",6)
	title.add_theme_color_override("font_outline_color",Color("140901cc"))
	for i in n:
		var item: Dictionary=actions[i+offset]
		var area:=Rect2(left+i*(w+gap),top,w,h)
		var b:=hot(host,area,_choose.bind(item.move))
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
		var card:=_version(b,Rect2(Vector2.ZERO,area.size),item) if paired else face(b,Rect2(Vector2.ZERO,area.size),item)
		if item.has("note"):
			b.tooltip_text=item.note
			for picture in card.get_children():
				if picture is TextureRect and picture.size.x>100:
					ELAllodsRuneBar.add_runes(picture,battle.catalogue(),pick_code(item),Rect2(Vector2.ZERO,picture.size))
					break
		if item.get("blocked",false):
			card.modulate=Color(0.55,0.55,0.55)
			var why:=Rect2(13,h-17-REASON,w-26,REASON)
			panel(b,why,"strip")
			label(b,why.grow_individual(-5,0,-5,0),item.hint,12,CORAL,false,CENTER,true)
			b.disabled=true
			b.focus_mode=Control.FOCUS_NONE
			b.mouse_default_cursor_shape=Control.CURSOR_ARROW
		var rules:=card.get_node("Rules") as Label
		if rules.max_lines_visible>0: attached.insert(0,_t(item.text))
		if not attached.is_empty(): b.tooltip_text="\n".join(attached)
		if not vision:
			var key_label:=label(b,Rect2(40,1 if paired else 0,w-80,20 if paired else 22),str(i+1),14 if paired else 17,LIT,true,CENTER)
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
	if paired: button(host,Rect2(568,top+h+12,144,31),"Cancel   ·   Esc",cancel,false,14)
	else: button(sheet,Rect2(539,y,202,43),"Close" if vision else "Cancel   ·   Esc",cancel)
	for tile in _tiles:
		if tile.disabled: continue
		tile.grab_focus()
		break

## The card an offer of Clairvoyance would give, with the runes on it.
func pick_code(item: Dictionary) -> String:
	return ELAllodsRunes.make(ELAllodsProfile.base(item.code),item.runes)

## Room for the reason why a card cannot be cast now.
const REASON:=32
const VERSION_INK:=13

func _names_room(item: Dictionary) -> float:
	return _text_height(body,item.tag,VERSION.x-38,12)+2 if not item.runes.is_empty() else 20.0

## The height a version needs for its whole text.
func _version_room(item: Dictionary) -> float:
	var room:=26+VERSION_PICTURE+(18.0 if item.has("stats") else 6.0)+27+3+_names_room(item)
	room+=_text_height(body,_t(item.text),VERSION.x-38,VERSION_INK)+8+18
	return room+(REASON+2 if item.get("blocked",false) else 0)

## One of the two versions of a card: its picture with the runes in a ring, its
## cost and name, the names of the runes and the whole text.
func _version(host: Control, area: Rect2, data: Dictionary) -> Control:
	var w:=area.size.x
	var node:=panel(host,area,"frame")
	var picture:=Rect2(roundf((w-VERSION_PICTURE)/2),26,VERSION_PICTURE,VERSION_PICTURE)
	panel(node,picture.grow(3),"slot")
	if data.art: art(node,picture,data.art,TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
	if not data.runes.is_empty(): ELAllodsRuneBar.add_runes(node,battle.catalogue(),data.code,picture,0.0,true)
	pip(node,picture.position.x-29,picture.position.y-1,int(data.price),22)
	var top:=picture.end.y+6
	if data.has("stats"):
		var around:=Rect2(w*0.5-31,picture.end.y-3,62,19)
		panel(node,around,"strip")
		stats(node,around.get_center(),data.stats,15)
		top+=12
	panel(node,Rect2(13,top,w-26,27),"plaque")
	label(node,Rect2(17,top,w-34,27),str(data.title),16,LIT,true,CENTER)
	top+=27+3
	var names:=_names_room(data)
	if data.runes.is_empty(): _ability_line(node,Rect2(14,top,w-28,names),data.tag,12,data.code)
	else: label(node,Rect2(19,top,w-38,names),data.tag,12,GOLD,false,CENTER,true)
	top+=names
	var base:=area.size.y-18-(REASON+2 if data.get("blocked",false) else 0)
	var rules:=label(node,Rect2(19,top,w-38,base-top),_t(data.text),VERSION_INK,SUB,false,CENTER,true)
	rules.name="Rules"
	return node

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
	if move.has("pick"):
		offer(battle,move.index,move.pick)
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
