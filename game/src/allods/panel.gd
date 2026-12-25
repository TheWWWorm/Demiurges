class_name ELAllodsPanel
extends Control
## Controls shared by the Allods front end and in-battle spell offers.
## The host supplies its own Options stone, braid, header, button plates,
## combat glyphs and spell cells. Only the arrangement of those parts is new.
const INK := ELFrontMenu.INK
const SUB := ELMenuKit.BODY_INK
const DIM := ELMenuKit.NOTE_INK
const GOLD := ELMenuKit.TITLE_INK
const LIT := ELFrontMenu.INK_HOVER
const AQUA := ELExpeditionCardCell.COUNT_INK
const CORAL := Color("ffac8b")
const CENTER := HORIZONTAL_ALIGNMENT_CENTER
const SIZE := Vector2(1280,768)
const MANA := Rect2(31,192,20,20)
var sheet: Control
var shade: ColorRect
var kit: ELMenuKit
var look: ELListLook
var serif: Font
var body: Font
var _symbols: Texture2D
var _ether: Texture2D
var _styles := {}
var _plates := {}
var _source: ELProfile
var _russian:=false
var _margin := Vector2(96,6)

func _ready() -> void:
	auto_translate_mode=Node.AUTO_TRANSLATE_MODE_DISABLED
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_STOP
	shade=ColorRect.new()
	shade.color=Color.BLACK
	shade.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sheet=Control.new()
	sheet.size=SIZE
	add_child(sheet)
	var face:=SystemFont.new()
	face.font_names=PackedStringArray(["Times New Roman","Liberation Serif","DejaVu Serif","Noto Serif"])
	serif=face
	body=ELArtDropList.row_font()
	resized.connect(_fit)
	_fit()

func _t(value: String) -> String:
	return ELAllodsText.say(value,_russian)

func dress(source: ELProfile) -> void:
	if source==_source: return
	_source=source
	_russian=ELRemakeText.language(source)=="ru"
	kit=ELMenuKit.for_profile(source)
	theme=kit.theme()
	look=ELListLook.load(source)
	_plates=_menu_plates(source)
	var hud:=source.texture("Interface/black/combat_panel_1")
	_ether=_medallion(region(hud,MANA))
	_symbols=source.texture("Interface/combatsymbols")
	_styles.clear()
	if theme:
		_styles.frame=kit.panel_style("frame",Vector4.ZERO)
		_styles.stone=kit.panel_style("box",Vector4.ZERO)
		_styles.strip=kit._section_styles.strip
		_styles.plaque=theme.get_stylebox("tab_selected","TabContainer")
		_styles.slot=theme.get_stylebox("normal","LineEdit")
	_fit()

func _fit() -> void:
	if not is_instance_valid(sheet): return
	var bounds:=SIZE+_margin
	var factor:=minf(size.x/bounds.x,size.y/bounds.y)
	sheet.scale=Vector2.ONE*factor
	sheet.position=((size-SIZE*factor)*0.5).round()

## Kept from one battle to the next: only another game needs new ones.
static var _shared_plates := {}
static func _menu_plates(source: ELProfile) -> Dictionary:
	var key:=[source.root,source.id]
	if _shared_plates.get("key")!=key:
		_shared_plates={"key":key, "looks":ELFrontMenu.plates_of(source)}
	return _shared_plates.looks

static func region(atlas: Texture2D, cut: Rect2) -> Texture2D:
	if not atlas: return null
	var texture:=AtlasTexture.new()
	texture.atlas=atlas
	texture.region=cut
	texture.filter_clip=true
	return texture

## The ether sign cut out round. In the original panel it lies on a square of
## the panel's stone, which would show over a card's picture.
static func _medallion(cut: Texture2D) -> Texture2D:
	if cut==null: return null
	var picture:=cut.get_image()
	if picture==null or picture.is_empty(): return cut
	if picture.is_compressed(): picture.decompress()
	picture.convert(Image.FORMAT_RGBA8)
	picture.resize(128,128,Image.INTERPOLATE_CUBIC)
	for y in 128:
		for x in 128:
			var away:=Vector2(x-63.5,y-63.5).length()
			if away<=57.0: continue
			var tone:=picture.get_pixel(x,y)
			tone.a*=clampf((61.0-away)/4.0,0.0,1.0)
			picture.set_pixel(x,y,tone)
	picture.generate_mipmaps()
	return ImageTexture.create_from_image(picture)

static func clear(host: Node) -> void:
	for old in host.get_children():
		host.remove_child(old)
		old.queue_free()

static func place(host: Control, child: Control, area: Rect2) -> void:
	child.position=area.position
	child.size=area.size
	child.mouse_filter=Control.MOUSE_FILTER_IGNORE
	host.add_child(child)

func panel(host: Control, area: Rect2, material:="stone") -> Panel:
	var box:=Panel.new()
	if _styles.has(material): box.add_theme_stylebox_override("panel",_styles[material])
	place(host,box,area)
	return box

# A Label inside a Control may grow beyond its requested bounds. Measure
# wrapped lines at the intended width, including line spacing, before sizing.
func _text_height(font: Font, value: String, width: float, px: int) -> float:
	var height:=font.get_multiline_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,width-2,px).y
	return height+ceilf(height/maxf(1.0,font.get_height(px)))

func label(host: Control, area: Rect2, value: String, px:=17, ink:=INK, title:=false, align:=HORIZONTAL_ALIGNMENT_LEFT, wrap:=false) -> Label:
	value=_t(value)
	var out:=ELMenuKit.heading(value,px) if title else Label.new()
	out.text=value
	out.clip_text=true
	out.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	out.horizontal_alignment=align
	out.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	out.add_theme_font_override("font",serif if title else body)
	out.add_theme_color_override("font_color",ink)
	out.add_theme_color_override("font_shadow_color",Color(0,0,0,0.93))
	out.add_theme_constant_override("shadow_offset_x",1)
	out.add_theme_constant_override("shadow_offset_y",1)
	out.add_theme_constant_override("line_spacing",1)
	out.add_theme_font_size_override("font_size",px)
	place(host,out,area)
	if not value.is_empty() and not wrap:
		var face:=serif if title else body
		while px>11 and face.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>area.size.x-1:
			px-=1
		out.add_theme_font_size_override("font_size",px)
	elif wrap:
		while px>12 and _text_height(serif if title else body,value,area.size.x,px)>area.size.y:
			px-=1
			out.add_theme_font_size_override("font_size",px)
	return out

func strip(host: Control, area: Rect2, text: String, px:=18, ink:=GOLD, material:="strip") -> Label:
	panel(host,area,material)
	return label(host,area.grow_individual(-8,0,-8,0),text,px,ink,true,CENTER)

static func art(host: Control, area: Rect2, picture: Texture2D, stretch:=TextureRect.STRETCH_SCALE) -> TextureRect:
	var node:=TextureRect.new()
	node.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode=stretch
	node.texture=picture
	place(host,node,area)
	return node

## A plate of the main menu. Its caps and height belong together, so the whole
## button is scaled to the height of `area` and only the middle grows longer.
func button(host: Control, area: Rect2, caption: String, call: Callable, chosen:=false, px:=18, hint:="") -> Button:
	var b:=Button.new()
	var factor:=1.0
	var sides:=22.0
	b.text=_t(caption)
	b.toggle_mode=chosen
	b.button_pressed=chosen
	b.clip_text=true
	if not _plates.is_empty():
		ELGameChoice._dress(b,_plates)
		factor=area.size.y/_plates.normal.texture.get_height()
		sides=(_plates.normal.content_margin_left+_plates.normal.content_margin_right)*factor
	while px>12 and serif.get_string_size(b.text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>area.size.x-sides:
		px-=1
	b.add_theme_font_override("font",serif)
	b.add_theme_font_size_override("font_size",roundi(px/factor))
	b.tooltip_text=_t(hint)
	if call.is_valid(): b.pressed.connect(call)
	place(host,b,Rect2(area.position,area.size/factor))
	b.scale=Vector2.ONE*factor
	b.focus_mode=Control.FOCUS_ALL
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.mouse_filter=Control.MOUSE_FILTER_STOP
	ELUiSounds.bind(b,_source,kit.art.button)
	return b

func hot(host: Control, area: Rect2, call: Callable, hint:="") -> Button:
	var b:=Button.new()
	b.tooltip_text=_t(hint)
	var blank:=StyleBoxEmpty.new()
	for state: String in ["normal","hover","pressed","hover_pressed","disabled"]:
		b.add_theme_stylebox_override(state,blank)
	var highlight:=StyleBoxFlat.new()
	highlight.draw_center=false
	highlight.set_border_width_all(2)
	highlight.border_color=ELMenuKit.HOVER_INK
	b.add_theme_stylebox_override("focus",highlight)
	b.accessibility_name=_t(hint)
	if call.is_valid(): b.pressed.connect(call)
	place(host,b,area)
	b.mouse_filter=Control.MOUSE_FILTER_STOP
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	return b

func icon(host: Control, origin: Vector2, key: String, call: Callable, tip:="") -> Button:
	var b:=Button.new()
	kit.icon_button(b,key,_t(tip))
	place(host,b,Rect2(origin,b.custom_minimum_size))
	b.mouse_filter=Control.MOUSE_FILTER_STOP
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.pressed.connect(call)
	return b

func stats(host: Control, center: Vector2, pair: Vector2i, px: int, damaged:=false) -> void:
	var glyphs:=ELCombatSymbols.number_row(pair.x,pair.y,damaged,false)
	if not _symbols or mini(pair.x,pair.y)<0:
		label(host,Rect2(center.x-45,center.y-15,90,30),"%s / %s"%[ELEncyclopaedia.stat_text(pair.x),ELEncyclopaedia.stat_text(pair.y)],px,LIT,false,CENTER)
		return
	var left:=(center.x-glyphs.size()*px*0.5)
	for i in glyphs.size():
		var tile:=region(_symbols,ELCombatSymbols.cell_rect(int(glyphs[i][0])))
		art(host,Rect2(left+i*px,center.y-px*0.5,px,px),tile)

## The cost of a card in its ether sign, `side` wide.
func pip(host: Control, x: float, y: float, value: int, side:=24) -> void:
	var extent:=Rect2(x,y,side,side)
	if _ether: art(host,extent,_ether)
	var number:=label(host,extent,str(value),roundi(side*0.6),Color("ffffdf"),false,CENTER)
	number.add_theme_font_override("font",ELCombatTooltip.face())
	number.add_theme_constant_override("outline_size",maxi(3,roundi(side/7.0)))
	number.add_theme_color_override("font_outline_color",Color("130b04"))

func cell(host: Control, pos: Vector2, width: int, code: String, on_press: Callable, active:=false, copies:=-1, hint:="") -> ELExpeditionCardCell:
	var tile:=ELExpeditionCardCell.make(_source,code,width)
	tile.position=pos
	tile.size=Vector2.ONE*width
	tile.tooltip_text=_t(hint)
	tile.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	tile.toggle_mode=true
	tile.button_pressed=active
	tile.clip_contents=false
	host.add_child(tile)
	if code.is_empty(): return tile
	if _source is ELAllodsProfile:
		var texture:=(_source as ELAllodsProfile).art(code)
		if texture: tile.icon=texture
	if on_press.is_valid(): tile.pressed.connect(on_press)
	if copies>=0: tile.set_count(str(copies))
	ELUiSounds.bind(tile,_source,"DuSortRace")
	if look.hover:
		var border:=art(tile,Rect2(0,0,width,width),look.hover)
		border.visible=active
		tile.mouse_entered.connect(border.show)
		if not active: tile.mouse_exited.connect(border.hide)
	return tile

## The battle choice, spellbook reader and research preview share a face.
## Prices, wound totals and cost changes are supplied by the active rules.
func face(host: Control, area: Rect2, data: Dictionary, full:=true) -> Control:
	var w:=area.size.x
	var h:=area.size.y
	var compact:=w<276
	var node:=panel(host,area,"frame")
	var inner:=Rect2(16,23,w-32,h-46)
	var hint:=str(data.get("hint",""))
	var text:=_t(str(data.get("text","")))
	var accent:=str(data.get("tag",""))
	var label_height:=35 if compact else 41
	var lines:=h-69-label_height-(34 if not hint.is_empty() else 0)-(25 if not accent.is_empty() else 0)
	var px:=16 if compact else (18 if full else 16)
	var edge:=inner.size.x-12
	if not text.is_empty():
		# Keep the picture prominent while reserving enough room for every rule.
		while px>13 and _text_height(body,text,w-48,px)>lines-minf(w*0.64,h*0.51):
			px-=1
		edge=floorf(minf(edge,maxf(minf(w*0.54,h*0.45),lines-maxf(30,_text_height(body,text,w-48,px)))))
	edge=minf(edge,data.get("picture",edge))
	var x:=roundf((w-edge)/2.0)
	var y:=29
	panel(node,Rect2(x-4,y-4,edge+8,edge+8),"slot")
	var image: Texture2D=data.get("art")
	if image: art(node,Rect2(x,y,edge,edge),image,TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
	# Reuse the combat icons to distinguish two copies with different gear.
	var badges: Array=data.get("badges",[])
	for i in mini(4,badges.size()):
		var slot:=Rect2(x+4,y+4+i*36,34,34)
		if look.frame: art(node,slot,look.frame)
		else: panel(node,slot,"slot")
		if i==3 and badges.size()>4:
			label(node,slot,"+"+str(badges.size()-i),16,LIT,false,CENTER)
		else:
			var texture:=_source.card_icon(badges[i])
			if texture: art(node,slot.grow(-2),texture)
	var stats_on:=data.has("stats")
	var portrait:=Rect2(x-1,y-1,edge+2,edge+2)
	if look.hover:
		var rim:=NinePatchRect.new()
		rim.texture=look.hover.atlas
		rim.region_rect=look.hover.region
		rim.draw_center=false
		for side in 4: rim.set_patch_margin(side,8)
		place(node,rim,portrait.grow(3))
	if data.get("price",-1)>=0: pip(node,x-7,y-7,int(data.price),32)
	if stats_on:
		var around:=Rect2(w*0.5-47,y+edge-24,94,29)
		panel(node,around,"strip")
		stats(node,around.get_center(),data.stats,22,data.get("damaged",false))
	var top:=y+edge+7
	var header:=Rect2(15,top,w-30,label_height)
	panel(node,header,"plaque")
	label(node,header.grow_individual(-8,0,-8,0),str(data.title),19 if compact else 22,LIT,true,CENTER)
	top+=label_height
	if not accent.is_empty():
		_ability_line(node,Rect2(17,top+2,w-34,24),accent,14 if compact else 16,str(data.get("code","")))
		top+=25
	var base:=h-28
	if not hint.is_empty():
		base-=34
		strip(node,Rect2(18,base+1,w-36,31),hint,17,AQUA)
	var height:=maxf(28,base-top-5)
	var desc:=label(node,Rect2(24,top+2,w-48,height),text,px,SUB,false,CENTER,true)
	desc.name="Rules"
	if desc.get_line_count()*(desc.get_line_height()+1)>height+1:
		desc.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		desc.max_lines_visible=maxi(1,int(height/(desc.get_line_height()+1)))
	return node

func _line_width(text: String, px: int) -> float:
	return body.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x+3

## The kind of the card, with the symbols its figure will wear in battle.
func _ability_line(host: Control, area: Rect2, text: String, px: int, code: String) -> void:
	var row:=ELAllodsSymbols.card_row(_source,code) if not code.is_empty() else []
	var side:=area.size.y-2
	var used:=row.size()*(side+2)+(3 if not row.is_empty() else 0)
	var space:=area.size.x-used
	if _line_width(text,px)>space: text=text.replace("   ·   "," · ")
	while px>11 and _line_width(text,px)>space: px-=1
	# A long name comes first: the symbols it has no room for stay away.
	while not row.is_empty() and _line_width(text,px)>space:
		row.pop_front()
		used=row.size()*(side+2)+(3 if not row.is_empty() else 0)
		space=area.size.x-used
	var wide:=minf(space,_line_width(text,px))
	var x:=roundf(area.position.x+(area.size.x-used-wide)*0.5)
	for symbol: int in row:
		var picture:=art(host,Rect2(x,area.position.y+1,side,side),ELAllodsSymbols.picture(symbol,_symbols))
		picture.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		picture.tooltip_text=ELAllodsSymbols.wrapped(ELAllodsSymbols.card_tip(_source,symbol))
		# Hovering explains the symbol; a press still reaches the card.
		picture.mouse_filter=Control.MOUSE_FILTER_PASS
		x+=side+2
	label(host,Rect2(area.position.x+(area.size.x+used-wide)*0.5,area.position.y,wide,area.size.y),text,px,GOLD,false,CENTER)

func read_card(p: ELAllodsProfile, code: String) -> Dictionary:
	var row: Dictionary=p.table("CombatSpells").get(code,{})
	var unit: Dictionary=p.table("CombatCreatures").get(ELAllodsProfile.base(code),{})
	var info: Dictionary=p.about(code)
	var text:=str(info.get("text",p.card_description(code)))
	var picture:=p.art(code)
	var tag:=_t(str(info.get("race",info.get("type",row.get("Class","")))))
	var keyword:=str(info.get("timing",""))
	if keyword in ["Cast","Death","Action","Aura","Attack","Defence","Either"]:
		tag+="   ·   "+_t(keyword)
	var data:={"code":code,"title":p.text(str(row.get("Name",code))),"text":text,"tag":tag,
		"price":int(row.get("Cost",0)),"art":picture if picture else p.card_icon(code)}
	if not unit.is_empty():
		data.stats=Vector2i(int(unit.get("Power",-1)),int(unit.get("Toughness",-1)))
		# A creature arrives larger with one of the runes.
		data.stats+=Vector2i.ONE*ELAllodsRunes.size(int(p.table("CombatSpells")[ELAllodsProfile.base(code)].Cost))*ELAllodsRunes.count(ELAllodsRunes.set_of(code),"IREF")
	return data
