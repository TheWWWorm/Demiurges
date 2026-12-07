class_name ELAdventureHud
extends Control
## First-game adventure screen composed from the mounted CutParts and Controls
## registries. Coordinates use the original 1024x768 layout: the side panel is
## right-anchored and the resource bar bottom-anchored, as the original 800x600
## controls are shifted for the larger resolution.
signal hero_selected(id: int)
## Double-click on a portrait opens that hero's HeroScreen (message 0x410).
signal hero_opened(id: int)
signal begin_requested
## The remake's X on the first game's pre-battle panel (neutral creatures only).
signal cancel_requested
## Buildings list (BuildingsMode): a click centres the map, a double click
## opens the BuildingScreen (messages 0x40f/0x410).
signal building_selected(id: int)
signal building_opened(id: int)
signal minimap_clicked(cell: Vector2)
## Global spells list (GlobalSpellsMode): GSType1..4 list the available spells
## acting on heroes, castles, buildings or resources; a click orders that
## spell without extra ether and GSMode opens the global spells screen.
signal spell_ordered(code: String)
signal spells_opened
## DiplomacyMode opens the full Diplomacy screen and leaves the column alone.
signal diplomacy_opened
const DESIGN_HEIGHT := 768.0
const PANEL_SHIFT := 224
const BOTTOM_SHIFT := 168
const SLOT_COUNT := 8
const MODES := {"HeroesMode": "heroes", "BuildingsMode": "buildings", "GlobalSpellsMode": "spells", "DiplomacyMode": "diplomacy", "OptionsMode": "options"}
const COLUMN := {"heroes": ["NextHero", "HeroInTower", "RemoveHero"], "options": ["Save", "Load", "DisconnectButton", "QuitToMainMenu", "QuitToWindows"],
	"buildings": ["BuildingType1", "BuildingType2", "BuildingType3", "BuildingType4", "BuildingType5"], "spells": ["GSType1", "GSType2", "GSType3", "GSType4", "GSMode"], "diplomacy": []}
const PLAYER_COLORS := {"Red": Color("d23a22"), "Green": Color("4fbf3a"), "Blue": Color("3a78e0"), "Black": Color("9a8fb8")}
const RACES := {"Red": 1, "Green": 2, "Blue": 3, "Black": 4}

var profile: ELProfile
var state: ELAdventureSession
var canvas: Control
var art: Control
var minimap: Control
var minimap_texture: ImageTexture
## True when the minimap shows the scenario's authored picture.
var minimap_picture := false
## Markers above the fog overlay; the overlay shows ELFog for the local player.
var minimap_marks: Control
## The camera marker, redrawn alone while the view moves.
var minimap_view: Control
var minimap_fog: TextureRect
var _fog_textures: Array[ImageTexture] = []
var _fog_revision := -1
var _fog_player := -1
var _fog_masks: Array[PackedByteArray] = []
const MINIMAP_FOG := """shader_type canvas_item;
uniform sampler2D seen : filter_nearest;
uniform int bit = 1;
void fragment() {
	int known = int(texture(TEXTURE, UV).r * 255.0 + 0.5);
	int now = int(texture(seen, UV).r * 255.0 + 0.5);
	if (((now >> bit) & 1) != 0) COLOR = vec4(0.0);
	else if (((known >> bit) & 1) != 0) COLOR = vec4(0.5, 0.5, 0.5, 0.5);
	else COLOR = vec4(0.0, 0.0, 0.0, 1.0);
}
"""
var slots: Array[PortraitSlot] = []
var buttons: Dictionary = {}
var dial: Dictionary = {}
var income_labels: Array[Label] = []
var stock_labels: Array[Label] = []
var day_label: Label
## A star after the resource cells while a week has an astronomical event.
var event_icon: EventIcon
## Research rules (ELFirstResearch): one more cell after the resources, the
## day's research points above the points held, as a resource's income and
## stock; a click asks for the Research screen. Set by set_research.
var research_cell: ResearchCell
const RESEARCH_GAP := 32
signal research_pressed
var _plate_row := {}
var tooltip: PanelContainer
var tooltip_title: Label
var tooltip_picture: TextureRect
var tooltip_body: Label
var tooltip_subject := -1
## A hero slot whose map tooltip the held right button shows (#286), or null.
var _slot_tip: PortraitSlot
var precombat: Control
var begin_button: CutButton
var cancel_button: CutButton
## The check mark (SelectOK) that starts the battle in place of the wide
## BeginCombat strip under the remake's free movement.
var accept_button: CutButton
var precombat_labels: Dictionary = {}
var precombat_portraits: Array[TextureRect] = []
var precombat_pair: Array = []
var remake_strip: VBoxContainer
var mode := "heroes"
## Free movement: the hero portraits show steps left / steps a day.
var free_steps := false
var tower_only := false
## BuildingType1..5 choice (0..4) or -1; the list shows that category only.
var building_kind := -1
var listing: Array[int] = []
## GSType filter (0..3) and the availability entries it lists.
var spell_kind := 0
var spell_listing: Array = []
var selected := -1
var roster: Array[int] = []
## First listed entry shown in slot 0: ScrollUp/ScrollDown move the column by
## one entry and are disabled at either end.
var first_entry := 0
var _scroll_key := ""
var _scroll_selected := -1
var scale_factor := 1.0
var right_shift := 0.0
var _paths: Dictionary = {}
var _rows: Dictionary = {}
var _pieces: Array[Dictionary] = []
var _precombat_pieces: Array[Dictionary] = []
var _cell_rects: Array[Rect2] = []
var _blockers: Array[Control] = []
var _italic: FontVariation
## Resource bar digits: the original draws them from ADV_SCREEN_2 (texture id
## 0x9c), 10x10 cells at y 246 indexed from '-', tinted #, 8 px apart,
## 35 px into the cell and 8 / 17 px below its top. The labels keep
## the texts (and the layout) but are drawn transparent.
var _digits: FontVariation
const DIGIT_CELL := 10
const DIGIT_ROW := 246
const DIGIT_ADVANCE := 8
var _digit_signature := ""
const DIGIT_SIZE := 9
const HEADER_INK := Color("d6bb88")
## Map info text: Arial Bold Italic, about 16 px cells in the original capture.
const TOOLTIP_SIZE := 15
var _bold: FontVariation
var _marker_state := PackedInt64Array()
var _marker_castles: Array[Dictionary] = []
var _marker_sites: Array[Dictionary] = []
var _marker_actors: Array[Dictionary] = []
var _building_counts := PackedInt32Array([0, 0, 0, 0, 0])
var _overview_income: Dictionary = {}
## Map objects the overview can count (heroes, monsters, castles and sites),
## in map order: a large map is mostly scenery, which the ten-a-second
## refresh need not walk. Session objects are only ever added (never
## erased), so the list is rebuilt when their count changes.
var _overview_ids: Array[int] = []
var _overview_size := -1
const OVERVIEW_GROUPS := ["mana_nodes", "mines", "laboratories", "factories", "forts", "additional_buildings", "buildings"]
var _art: ELAdventureArt
## Minimap markers (CMiniMap, table): castles,
## heroes and owned sites are TOOLTIP_1 sprites in the player's slot colour;
## the camera marker is ADV_SCREEN_2 (157,114) 30x30, turned to the view.
var _marks_sheet: Texture2D
var _view_sheet: Texture2D
var view_target := Vector3.ZERO
var view_yaw := 0.0
## Empty hero-column slot: ADV_PANEL1 (149,60) 74x49 one pixel left of the
## slot (matched against an original capture).
var _empty_slot: Dictionary = {}
## Hero state marks on the portraits: HERO_STATES 14x14 cells at the
## portrait's lower left (0, 37), drawn in this order: the crossed swords of
## an attack order (an enemy hero or creature, or an enemy castle), the same
## swords for a hero stopped on its way (interception), the shield of a hero
## inside a fort or a training camp, and the lock of an order to capture or
## use a mine, an ether node, an additional building or a fort.
var _states_sheet: Texture2D
const STATE_SWORDS := Rect2(0, 0, 14, 14)
const STATE_LOCK := Rect2(14, 0, 14, 14)
const STATE_SHIELD := Rect2(28, 0, 14, 14)
const STATE_AT := Vector2(0, 37)
const STATE_ORDER_GROUPS := ["mines", "mana_nodes", "additional_buildings", "forts"]
## Skills to learn: a 20x20 HERO_STATES mark at (52,30) on the portrait while
## the hero has unspent skill picks. The dark frame is drawn first and the lit
## frame over it on a timer, so the mark blinks.
const SKILL_MARK_DARK := Rect2(236, 0, 20, 20)
const SKILL_MARK_LIT := Rect2(216, 0, 20, 20)
const SKILL_MARK_AT := Vector2(52, 30)
const SKILL_MARK_BLINK := 0.5

## The HERO_STATES cells shown on `hero`'s portrait, in drawing order.
static func hero_states(source: ELAdventureSession, hero: Dictionary) -> Array[Rect2]:
	var marks: Array[Rect2] = []
	if hero.is_empty() or hero.get("type") != "hero" or not hero.get("alive", false): return marks
	var order: Dictionary = hero.get("strategy_order", {})
	var target := source.object(int(order.get("use", -1))) if not order.is_empty() and int(order.get("use", -1)) >= 0 else {}
	var attack := false
	var use := false
	if not target.is_empty() and target.get("alive", true):
		if ELFirstScenario.is_castle(target): attack = int(target.get("owner", 0)) != int(hero.get("owner", 0))
		elif target.get("type") in ["hero", "monster"]: attack = target.get("type") == "monster" or source.hostile(hero, target)
		else: use = target.get("group") in STATE_ORDER_GROUPS
	if attack: marks.append(STATE_SWORDS)
	if hero.get("intercepted", false): marks.append(STATE_SWORDS)
	if hero.get("fortified", false) or int(hero.get("camp", -1)) >= 0: marks.append(STATE_SHIELD)
	if use: marks.append(STATE_LOCK)
	return marks

## Composes the panel and returns false when this edition has no matching art.
func build(source: ELAdventureSession) -> bool:
	state = source
	_overview_size = -1
	profile = state.map.profile
	_art = ELAdventureArt.new(state.map)
	for definition: Dictionary in profile.table("InterfaceTextures").values():
		_paths[definition.get("Name", "")] = "Interface/" + str(definition.get("Path", ""))
	for key: Variant in profile.table("CutParts"):
		var row: Dictionary = profile.table("CutParts")[key]
		var masks: Variant = row.get("Msk", [])
		row = row.duplicate()
		row.masks = masks if masks is Array else [masks]
		if not _rows.has(row.get("Ctrl", "")): _rows[row.get("Ctrl", "")] = []
		_rows[row.get("Ctrl", "")].append(row)
	if not _rows.has("AdvPanel") or not _rows.has("InfoFrame"): return false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Original DayText and map info text: Arial Bold, slanted for Italic
	# (Controls FontType Header Italic; face table).
	var base: SystemFont = ELArtDropList.row_font()
	var slanted: SystemFont = ELArtDropList.row_font()
	slanted.font_italic = true
	_italic = FontVariation.new()
	_italic.base_font = slanted
	var digit_face := SystemFont.new()
	digit_face.font_names = PackedStringArray(["Arial", "Liberation Sans", "Arimo", "DejaVu Sans"])
	digit_face.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	digit_face.hinting = TextServer.HINTING_NORMAL
	_digits = FontVariation.new()
	_digits.base_font = digit_face
	_digits.spacing_glyph = 1
	_bold = FontVariation.new()
	_bold.base_font = base
	_bold.variation_embolden = 0.6
	canvas = Control.new()
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(canvas)
	art = Control.new()
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(art)
	art.draw.connect(_draw_art)
	for blocker in 2:
		var stop := Control.new()
		stop.mouse_filter = Control.MOUSE_FILTER_STOP
		canvas.add_child(stop)
		_blockers.append(stop)
	remake_strip = VBoxContainer.new()
	remake_strip.add_theme_constant_override("separation", 4)
	canvas.add_child(remake_strip)
	_marks_sheet = profile.texture(_paths.get("TOOLTIP_1", ""))
	_view_sheet = profile.texture(_paths.get("ADV_SCREEN_2", ""))
	var panel_sheet := profile.texture(_paths.get("ADV_PANEL1", ""))
	if panel_sheet != null: _empty_slot = {"texture": panel_sheet, "source": Rect2(149, 60, 74, 49)}
	_states_sheet = profile.texture(_paths.get("HERO_STATES", ""))
	_build_minimap()
	_refresh_overview(state.current_player)
	_build_slots()
	_build_buttons()
	_build_bar()
	_build_tooltip()
	_build_precombat()
	resized.connect(_layout)
	_layout()
	return true

func cut(row: Dictionary, offset := Vector2.ZERO) -> Dictionary:
	var texture := profile.texture(_paths.get(row.get("Txt", ""), ""))
	if texture == null: return {}
	return {"texture": texture, "source": Rect2(row.TxtL, row.TxtT, row.TxtW, row.TxtH), "rect": Rect2(Vector2(row.ScrL, row.ScrT) + offset, Vector2(row.TxtW, row.TxtH))}

func rows(control: String, required: Array = [], excluded: Array = []) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for row: Dictionary in _rows.get(control, []):
		if required.all(func(mask: String): return row.masks.has(mask)) and not excluded.any(func(mask: String): return row.masks.has(mask)): result.append(row)
	return result

## The static frame: every 1024-resolution AdvPanel and InfoFrame piece.
func _layout_pieces() -> void:
	_pieces.clear()
	var panel := Vector2(PANEL_SHIFT + right_shift, 0)
	var bottom := Vector2(0, BOTTOM_SHIFT)
	for row: Dictionary in rows("AdvPanel", [], ["Res1"]) + rows("InfoFrame", [], ["Res1"]):
		var piece := cut(row, panel if row.Ctrl == "AdvPanel" else bottom)
		if not piece.is_empty(): _pieces.append(piece)
	# Wider windows extend the resource bar with its own separator piece.
	var separators := rows("InfoFrame", ["Res2"]).filter(func(row: Dictionary): return row.TxtW == 32)
	if not separators.is_empty() and right_shift > 0 and not cut(separators[0]).is_empty():
		var x := 871.0
		while x < 871.0 + right_shift:
			var piece := cut(separators[0], bottom)
			piece.rect.position.x = x
			piece.rect.size.x = minf(32, 871.0 + right_shift - x)
			piece.source.size.x = piece.rect.size.x
			_pieces.append(piece)
			x += 32

func _draw_art() -> void:
	for piece: Dictionary in _pieces: art.draw_texture_rect_region(piece.texture, piece.rect, piece.source)
	# Positions without a command in the current mode keep their plugs.
	var used: int = COLUMN[mode].size()
	for row: Dictionary in rows("AdvZaglushki", [], ["Res1"]):
		var piece := cut(row, Vector2(PANEL_SHIFT + right_shift, 9))
		if piece.is_empty() or int((row.ScrT - 173) / 53) < used: continue
		art.draw_texture_rect_region(piece.texture, piece.rect, piece.source)
	_draw_digits()

func _draw_digits() -> void:
	if _view_sheet == null: return
	for index in _cell_rects.size():
		for line in 2:
			var labels: Array[Label] = income_labels if line == 0 else stock_labels
			if index >= labels.size(): continue
			var at := _cell_rects[index].position + Vector2(35, 8 + 9 * line)
			draw_digits(art, at, labels[index].text)

func _layout() -> void:
	if size.y <= 0: return
	scale_factor = size.y / DESIGN_HEIGHT
	var width := size.x / scale_factor
	right_shift = width - 1024.0
	canvas.scale = Vector2(scale_factor, scale_factor)
	canvas.size = Vector2(width, DESIGN_HEIGHT)
	art.size = canvas.size
	_layout_pieces()
	var panel_x := 858.0 + right_shift
	_blockers[0].position = Vector2(panel_x, 0)
	_blockers[0].size = Vector2(width - panel_x, DESIGN_HEIGHT)
	_blockers[1].position = Vector2(0, 740)
	_blockers[1].size = Vector2(panel_x, 28)
	minimap.position = Vector2(859 + right_shift, 3)
	for index in slots.size(): slots[index].position = Vector2(883 + right_shift, 182 + 53 * index)
	for name: String in buttons: buttons[name].place(Vector2(right_shift, 0))
	for name: String in dial: dial[name].place(Vector2(right_shift, 0))
	for index in _cell_rects.size():
		var cell := _cell_rects[index]
		# Original digits: left edge 37 px into the cell, baselines 16 and
		# 25 px below its top (measured on an original 1024x768 capture).
		for line in 2:
			var label: Label = (income_labels if line == 0 else stock_labels)[index]
			label.size = Vector2(46, label.get_combined_minimum_size().y)
			label.position = cell.position + Vector2(37, (16.0 if line == 0 else 25.0) - _digits.get_ascent(DIGIT_SIZE))
	# DayText control: Left 646 + 224, Top 585 + 168, 150 x 15.
	day_label.size = Vector2(150, 15)
	day_label.position = Vector2(870 + right_shift, 753)
	# One knot of the bar's own separator between the last resource and it.
	if not _cell_rects.is_empty(): research_cell.position = Vector2(_cell_rects.back().end.x + RESEARCH_GAP, _cell_rects.back().position.y)
	research_cell.visible = research_cell.shown and research_fits()
	_place_event_icon()
	_place_precombat()
	remake_strip.position = Vector2(8, 8)
	remake_strip.size.x = 0
	art.queue_redraw()

## Map area left of the panel and above the bar, in window units.
func map_rect() -> Rect2:
	return Rect2(Vector2.ZERO, Vector2(858 + right_shift, 740) * scale_factor)

func _build_minimap() -> void:
	minimap = Control.new()
	minimap.size = Vector2(160, 160)
	minimap.clip_contents = true
	minimap.mouse_filter = Control.MOUSE_FILTER_STOP
	canvas.add_child(minimap)
	var map := state.map
	# The scenario's authored picture; without one the original builds the
	# image from the map cells, approximated here by terrain colours.
	var image := ELMinimapPicture.load_for(map)
	minimap_picture = image != null
	if image == null: image = terrain_image(profile, map)
	minimap_texture = ImageTexture.create_from_image(image)
	minimap.draw.connect(_draw_minimap)
	if ELFog.active(state, state.current_player):
		# The minimap image rows run north-up, so the fog masks are flipped.
		minimap_fog = TextureRect.new()
		minimap_fog.mouse_filter = Control.MOUSE_FILTER_IGNORE
		minimap_fog.stretch_mode = TextureRect.STRETCH_SCALE
		minimap_fog.flip_v = true
		minimap_fog.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var area := _minimap_area()
		minimap_fog.position = area.position
		minimap_fog.size = area.size
		var material := ShaderMaterial.new()
		material.shader = Shader.new()
		material.shader.code = MINIMAP_FOG
		material.set_shader_parameter("bit", state.current_player)
		minimap_fog.material = material
		minimap.add_child(minimap_fog)
		_sync_minimap_fog()
	minimap_marks = Control.new()
	minimap_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	minimap_marks.size = minimap.size
	minimap.add_child(minimap_marks)
	minimap_marks.draw.connect(_draw_minimap_marks)
	minimap_view = Control.new()
	minimap_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	minimap_view.size = minimap.size
	minimap.add_child(minimap_view)
	minimap_view.draw.connect(_draw_minimap_view)
	# A click moves the view; holding the button drags it across the map.
	minimap.gui_input.connect(func(event: InputEvent):
		var press: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
		var drag: bool = event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0
		if not press and not drag: return
		var area := _minimap_area()
		if press and not area.has_point(event.position): return
		var at: Vector2 = ((event.position - area.position) / area.size).clamp(Vector2.ZERO, Vector2.ONE)
		minimap_clicked.emit(Vector2(at.x * map.width, (1.0 - at.y) * map.height)))

## Terrain-colour image of the map, north row first.
## A clear blue, so water stands apart from the dark grass and snow shades.
const MINIMAP_WATER := Color(0.12, 0.27, 0.48)

static func terrain_image(data: ELProfile, map: ELAdventureMap) -> Image:
	var image := Image.create(maxi(1, map.width), maxi(1, map.height), false, Image.FORMAT_RGB8)
	var colors := terrain_colors(data)
	for y in map.height:
		for x in map.width:
			var color: Color = colors.get(map.tile(x, y), Color(0.25, 0.25, 0.22))
			# Water kinds' tiles show the bed under the water surface, a
			# muddy brown; paint the water the terrain shader draws instead.
			if (map.tile(x, y) & ~ELTileSet.GREY) in ELTileSet.WATER_KINDS: color = MINIMAP_WATER
			if map.roads.size() > y * map.width + x and map.roads[y * map.width + x] != 0: color = color.lerp(Color("8a6a44"), 0.6)
			image.set_pixel(x, map.height - 1 - y, color)
	return image

func _minimap_area() -> Rect2:
	var map := state.map
	var fit := 160.0 / maxf(1, maxf(map.width, map.height))
	var area := Vector2(map.width, map.height) * fit
	return Rect2((Vector2(160, 160) - area) * 0.5, area)

## Average colour of each terrain kind's first full tile.
static func terrain_colors(data: ELProfile) -> Dictionary:
	var result := {}
	var tiles := data.terrain_tiles if data != null else null
	if tiles == null: return result
	for kind: int in tiles.types:
		var groups: Array = tiles.types[kind].full
		if groups.is_empty() or groups[0].ids.is_empty(): continue
		var id: int = groups[0].ids[0]
		if id < 0 or id >= tiles.pixels.size(): continue
		var bytes: PackedByteArray = tiles.pixels[id]
		var sum := Vector3.ZERO
		var count := 0
		for at in range(0, bytes.size() - 2, 3 * 37):
			sum += Vector3(bytes[at], bytes[at + 1], bytes[at + 2])
			count += 1
		if count > 0: result[kind] = Color(sum.x / count / 255.0, sum.y / count / 255.0, sum.z / count / 255.0)
	return result

func _sync_minimap_fog() -> void:
	if minimap_fog == null: return
	if ELFog.revision(state) == _fog_revision and _fog_player == state.current_player: return
	_fog_revision = ELFog.revision(state)
	if _fog_player != state.current_player:
		_fog_player = state.current_player
		(minimap_fog.material as ShaderMaterial).set_shader_parameter("bit", _fog_player)
	# The console's open_fog lifts the fog without exploring anything.
	minimap_fog.visible = ELFog.active(state, state.current_player)
	if minimap_marks != null: minimap_marks.queue_redraw()
	if not minimap_fog.visible: return
	var size := state.map.width * state.map.height
	var masks: Array[PackedByteArray] = [state.explored, state.fog.get("visible", PackedByteArray())]
	for index in masks.size():
		if masks[index].size() != size:
			masks[index] = PackedByteArray()
			masks[index].resize(size)
		# Movement frequently changes current sight without changing explored
		# ground. Upload only the mask whose bytes actually changed.
		if _fog_masks.size() > index and _fog_masks[index] == masks[index]: continue
		var image := Image.create_from_data(maxi(1, state.map.width), maxi(1, state.map.height), false, Image.FORMAT_R8, masks[index])
		if _fog_textures.size() <= index:
			_fog_textures.append(ImageTexture.create_from_image(image))
			_fog_masks.append(masks[index].duplicate())
			if index == 0: minimap_fog.texture = _fog_textures[0]
			else: (minimap_fog.material as ShaderMaterial).set_shader_parameter("seen", _fog_textures[1])
		else:
			_fog_textures[index].update(image)
			_fog_masks[index] = masks[index].duplicate()

func _draw_minimap() -> void:
	minimap.draw_rect(Rect2(Vector2.ZERO, minimap.size), Color.BLACK)
	minimap.draw_texture_rect(minimap_texture, _minimap_area(), false)

## Marker order and rules of the original: every living
## player's castle, then citadels, mana nodes, mines, NewBuildings and forts
## (owner colour, unowned black), each only once explored, then heroes on tiles the local
## player sees (the neutral player's creatures as white crosses),
## then the camera marker at the view target, turned to the view direction.
func _draw_minimap_marks() -> void:
	var area := _minimap_area()
	var map := state.map
	var cell := area.size / Vector2(maxf(1, map.width), maxf(1, map.height))
	# Sprite size set: maps under 100 cells wide get the large sprites.
	var size_index := 0 if map.width < 100 else (1 if map.width < 140 else 2)
	var footprints: Dictionary = state.grid.footprints if state.grid != null else {}
	for item: Dictionary in _marker_castles:
		if not item.get("alive", false) or not ELFirstScenario.is_castle(item) or not state.players.has(int(item.get("owner", 0))) or not minimap_known(item): continue
		_draw_mark(1, int(item.owner), item, footprints, area, cell, size_index)
	for item: Dictionary in _marker_sites:
		if not item.get("alive", false) or not item.get("visible", true) or not item.get("placed", true): continue
		var group := str(item.get("group", ""))
		if (group in ["mana_nodes", "mines", "laboratories", "factories", "forts"] or (group == "additional_buildings" and str(item.get("name", "")).ends_with("Citadel"))) and minimap_known(item):
			var owner := int(item.get("owner", 0))
			_draw_mark(2, owner if state.players.has(owner) else 7, item, footprints, area, cell, size_index)
	for item: Dictionary in _marker_actors:
		if not item.get("alive", false) or not item.get("visible", true) or not item.get("placed", true) or item.get("type") not in ["hero", "monster"] or item.get("fortified", false): continue
		if not ELFog.visible(state, state.current_player, Vector2i(item.x, item.y)): continue
		var owner := int(item.get("owner", 0))
		_draw_mark(0, owner if state.players.has(owner) else 0, item, footprints, area, cell, size_index)

## A castle or site marker shows once the local player has explored any cell
## of the building, as the map draws it; the black unexplored overlay never
## gives away what stands under it. The console's open_fog shows them all.
func minimap_known(item: Dictionary) -> bool:
	return ELFog.object_state(state, state.current_player, item) != ELFog.UNEXPLORED

func _draw_minimap_view() -> void:
	if _view_sheet == null: return
	var area := _minimap_area()
	var map := state.map
	var cell := area.size / Vector2(maxf(1, map.width), maxf(1, map.height))
	var at := area.position + Vector2(view_target.x / ELAdventureTerrain.CELL, map.height + view_target.z / ELAdventureTerrain.CELL) * cell
	minimap_view.draw_set_transform(at.floor(), -view_yaw)
	minimap_view.draw_texture_rect_region(_view_sheet, Rect2(-15, -15, 30, 30), Rect2(157, 114, 30, 30))
	minimap_view.draw_set_transform(Vector2.ZERO)

## Sprite cell of the original table: kind 0 hero, 1 castle, 2 site; colour is
## the player slot (1 red, 2 yellow, 3 green, 4 violet, 5 light blue, 6 blue,
## 7 black, 0 grey), row = 8 - colour.
static func mark_source(kind: int, colour: int, size_index: int) -> Rect2:
	if kind == 0 and colour == 0: return Rect2(49, 129, 3, 3)
	var row := 7 - ((colour - 1) if colour != 0 else 7)
	match [size_index, kind]:
		[0, 0], [1, 0]: return Rect2(2, 0x42 + 16 * row, 4, 4)
		[0, 1]: return Rect2(8, 0x37 + 16 * row, 11, 15)
		[0, 2]: return Rect2(0x15, 0x3e + 16 * row, 7, 8)
		[1, 1]: return Rect2(30, 0x3a + 13 * row, 9, 12)
		[1, 2]: return Rect2(41, 0x3f + 13 * row, 5, 7)
		[2, 0]: return Rect2(48, 0x43 + 8 * row, 3, 3)
		[2, 1]: return Rect2(59, 0x41 + 8 * row, 5, 5)
	return Rect2(53, 0xb6 if row == 7 else 0x42 + 8 * row, 4, 4)

## Centred on the object's footprint (heroes on their cell).
func _draw_mark(kind: int, colour: int, item: Dictionary, footprints: Dictionary, area: Rect2, cell: Vector2, size_index: int) -> void:
	var size: Vector2i = footprints.get(int(item.get("uid", -1)), {}).get("size", Vector2i.ONE) if kind != 0 else Vector2i.ONE
	var centre := Vector2(float(item.x) + size.x * 0.5, float(state.map.height) - float(item.y) - size.y * 0.5)
	var source := mark_source(kind, colour, size_index)
	var at := (area.position + centre * cell - source.size * 0.5).floor()
	if _marks_sheet != null: minimap_marks.draw_texture_rect_region(_marks_sheet, Rect2(at, source.size), source)
	else: minimap_marks.draw_rect(Rect2(at, source.size), PLAYER_COLORS.get(state.players.get(int(item.get("owner", 0)), {}).get("color", ""), Color("c8c8b8")))

## The camera's target (world units) and turn; the marker follows them.
func set_view(target: Vector3, yaw: float) -> void:
	if target.is_equal_approx(view_target) and is_equal_approx(yaw, view_yaw): return
	view_target = target
	view_yaw = yaw
	if minimap_view != null: minimap_view.queue_redraw()

func _build_slots() -> void:
	for index in SLOT_COUNT:
		var slot := PortraitSlot.new()
		slot.size = Vector2(71, 49)
		slot.empty = _empty_slot
		canvas.add_child(slot)
		slot.pressed.connect(func():
			if slot.hero < 0: return
			if mode == "buildings": building_selected.emit(slot.hero)
			elif mode == "spells":
				if slot.hero < spell_listing.size(): spell_ordered.emit(str(spell_listing[slot.hero].code))
			else: hero_selected.emit(slot.hero))
		slot.gui_input.connect(func(event: InputEvent):
			if event is InputEventMouseButton and event.double_click and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and slot.hero >= 0 and not slot.disabled:
				if mode == "buildings": building_opened.emit(slot.hero)
				elif mode != "spells": hero_opened.emit(slot.hero)
			_column_wheel(event)
			# The held right button shows a listed hero's map tooltip, as it does
			# over the hero on the map (remake convenience, #286).
			if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
				if event.pressed and mode == "heroes" and slot.hero >= 0: _show_slot_tip(slot)
				elif not event.pressed and _slot_tip != null: _hide_slot_tip())
		slot.mouse_exited.connect(func(): if _slot_tip == slot: _hide_slot_tip())
		slots.append(slot)

func _build_buttons() -> void:
	for name: String in MODES:
		var button := CutButton.from_rows(self, name, Vector2(PANEL_SHIFT, BOTTOM_SHIFT))
		canvas.add_child(button)
		button.tooltip_text = profile.text("CtrlTt" + name)
		if name == "DiplomacyMode": button.pressed.connect(func(): diplomacy_opened.emit())
		else: button.pressed.connect(func(): set_mode(MODES[name]))
		dial[name] = button
	dial.NextTurn = CutButton.from_rows(self, "NextTurn", Vector2(PANEL_SHIFT, BOTTOM_SHIFT))
	dial.NextTurn.tooltip_text = profile.text("CtrlTtNextTurn") + "  [N]"
	canvas.add_child(dial.NextTurn)
	# The column's scroll arrows (AdvPanel children; ScrollDown sits on the
	# lower panel, 167 px down).
	for name: String in ["ScrollUp", "ScrollDown"]:
		var arrow := CutButton.from_rows(self, name, Vector2(PANEL_SHIFT - (2 if name == "ScrollUp" else 1), 0 if name == "ScrollUp" else 167))
		arrow.disabled = true
		canvas.add_child(arrow)
		buttons[name] = arrow
		arrow.pressed.connect(scroll.bind(-1 if name == "ScrollUp" else 1))
		arrow.gui_input.connect(_column_wheel)
	for list: Array in COLUMN.values():
		for name: String in list:
			var button := CutButton.from_rows(self, name, Vector2(PANEL_SHIFT, 9))
			button.tooltip_text = profile.text("CtrlTt" + name)
			button.disabled = true
			canvas.add_child(button)
			buttons[name] = button
	for kind in ELBuildingScreen.CATEGORIES:
		buttons["BuildingType%d" % (kind + 1)].pressed.connect(func(): building_kind = kind)
	for kind in ELGlobalSpellsView.KINDS.size():
		buttons["GSType%d" % (kind + 1)].pressed.connect(func(): spell_kind = kind)
	buttons.GSMode.pressed.connect(func(): spells_opened.emit())
	set_mode("heroes")

func set_mode(value: String) -> void:
	# Entering the global spells mode selects GSType1 at once.
	if value == "spells" and mode != "spells": spell_kind = 0
	mode = value
	for name: String in dial: dial[name].active = MODES.get(name, "") == mode
	for list_mode: String in COLUMN:
		for name: String in COLUMN[list_mode]: buttons[name].visible = list_mode == mode
	art.queue_redraw()

func _build_bar() -> void:
	var cells := rows("InfoFrame", ["Res2"]).filter(func(row: Dictionary): return row.TxtW == 79)
	cells.sort_custom(func(a: Dictionary, b: Dictionary): return a.ScrL < b.ScrL)
	var kinds := ELResources.types(profile.id)
	for index in cells.size():
		var row: Dictionary = cells[index]
		var rect := Rect2(row.ScrL, row.ScrT + BOTTOM_SHIFT, row.TxtW, row.TxtH)
		_cell_rects.append(rect)
		for line in 2:
			var label := Label.new()
			label.add_theme_font_size_override("font_size", DIGIT_SIZE)
			label.add_theme_font_override("font", _digits)
			label.add_theme_color_override("font_color", HEADER_INK)
			label.add_theme_constant_override("line_spacing", 0)
			label.size = Vector2(46, 13)
			label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
			label.mouse_filter = Control.MOUSE_FILTER_IGNORE
			label.self_modulate = Color(1, 1, 1, 0)
			canvas.add_child(label)
			(income_labels if line == 0 else stock_labels).append(label)
		var hint := Control.new()
		hint.position = rect.position
		hint.size = rect.size
		hint.mouse_filter = Control.MOUSE_FILTER_PASS
		hint.tooltip_text = profile.text("CtrlTtInfoFrame_8") if index >= kinds.size() else profile.text("CtrlTtInfoFrame_1").replace("%s", profile.text("T_RESOURCE_NAME_%d" % (index + 1)))
		canvas.add_child(hint)
	day_label = DayLabel.new()
	day_label.size = Vector2(150, 15)
	day_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	day_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	day_label.add_theme_font_override("font", _italic)
	day_label.add_theme_font_size_override("font_size", ELFrontMenu.cell_em(15))
	day_label.add_theme_color_override("font_color", HEADER_INK)
	day_label.tooltip_text = profile.text("CtrlTtDayText")
	day_label.mouse_filter = Control.MOUSE_FILTER_PASS
	canvas.add_child(day_label)
	event_icon = EventIcon.new()
	event_icon.size = Vector2(22, 22)
	event_icon.visible = false
	canvas.add_child(event_icon)
	if not cells.is_empty(): _plate_row = cells.back()
	research_cell = ResearchCell.new()
	research_cell.hud = self
	# Three of the bar's 32 px separator tiles wide, so none is cut by it.
	research_cell.size = Vector2(96, _cell_rects.back().size.y if not _cell_rects.is_empty() else 28.0)
	research_cell.visible = false
	research_cell.pressed.connect(func() -> void: research_pressed.emit())
	canvas.add_child(research_cell)

## Shows (or hides, with `shown` false) the research cell of the bar.
func set_research(shown: bool, points := 0, income := 0, icon: Texture2D = null, tip := "") -> void:
	research_cell.shown = shown
	research_cell.points = points
	research_cell.income = income
	research_cell.icon = icon
	research_cell.tooltip_text = tip
	research_cell.visible = shown and research_fits()
	research_cell.queue_redraw()
	_place_event_icon()

## Whether the bar has a free place for the research cell (wide windows).
func research_fits() -> bool:
	return not _cell_rects.is_empty() and _cell_rects.back().end.x + RESEARCH_GAP + research_cell.size.x <= 858.0 + right_shift

## The first free bar tile after the resources (and the research cell);
## beside the date when the bar has none (narrow windows).
func _place_event_icon() -> void:
	var bar_end: float = _cell_rects.back().end.x if not _cell_rects.is_empty() else 0.0
	if research_cell != null and research_cell.visible: bar_end = research_cell.position.x + research_cell.size.x
	event_icon.position = Vector2(bar_end + 6, 743) if bar_end + 30 <= 858.0 + right_shift else Vector2(870 + right_shift, 751)

## Draws a number in the bar's own digits (the original's sheet has the
## digits and a minus only).
func draw_digits(target: CanvasItem, at: Vector2, text: String) -> void:
	if _view_sheet == null: return
	for character in text:
		var code := character.unicode_at(0) - 0x2d
		if code >= 0 and code <= 12: target.draw_texture_rect_region(_view_sheet, Rect2(at, Vector2(DIGIT_CELL, DIGIT_CELL)), Rect2(code * DIGIT_CELL, DIGIT_ROW, DIGIT_CELL, DIGIT_CELL), HEADER_INK)
		at.x += DIGIT_ADVANCE

class ResearchCell extends BaseButton:
	var hud: ELAdventureHud
	var shown := false
	var points := 0
	var income := 0
	var icon: Texture2D
	func _init() -> void:
		focus_mode = Control.FOCUS_NONE
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
	func _draw() -> void:
		# The digit plate of a resource's cell, without that resource's picture.
		var piece := hud.cut(hud._plate_row)
		if not piece.is_empty():
			# Its ends as they are, its middle stretched to the cell's width.
			var source := Rect2(piece.source.position + Vector2(30, 0), piece.source.size - Vector2(30, 0))
			var cap := 14.0
			draw_texture_rect_region(piece.texture, Rect2(30, 0, cap, size.y), Rect2(source.position, Vector2(cap, source.size.y)))
			draw_texture_rect_region(piece.texture, Rect2(30 + cap, 0, size.x - 30 - cap * 2, size.y), Rect2(source.position + Vector2(cap, 0), Vector2(source.size.x - cap * 2, source.size.y)))
			draw_texture_rect_region(piece.texture, Rect2(size.x - cap, 0, cap, size.y), Rect2(Vector2(source.end.x - cap, source.position.y), Vector2(cap, source.size.y)))
		# The original has no picture for research: a flask, in the dark round
		# frame the resources' pictures have.
		var centre := Vector2(15, size.y / 2.0)
		draw_circle(centre, 12.5, Color("3d3323"))
		draw_circle(centre, 11.5, Color("0b0d0c"))
		var at := centre - Vector2(8, 9)
		var glass := PackedVector2Array([Vector2(6, 1), Vector2(10, 1), Vector2(10, 7), Vector2(15, 16), Vector2(1, 16), Vector2(6, 7)])
		var liquid := PackedVector2Array([Vector2(4.3, 10), Vector2(11.7, 10), Vector2(15, 16), Vector2(1, 16)])
		for index in glass.size(): glass[index] += at
		for index in liquid.size(): liquid[index] += at
		draw_colored_polygon(liquid, ELFirstResearch.FREE_INK)
		glass.append(glass[0])
		draw_polyline(glass, Color("d9f2e4"), 1.2, true)
		draw_line(at + Vector2(4.5, 1), at + Vector2(11.5, 1), Color("d9f2e4"), 1.4, true)
		hud.draw_digits(self, Vector2(35, 8), str(income))
		hud.draw_digits(self, Vector2(35, 17), str(points))
		if is_hovered(): draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.12))
	func _make_custom_tooltip(for_text: String) -> Object:
		return ELHeroScreenView.wrapped_tooltip(for_text)

## A gold star, as the battle and global spell histories mark these events.
class EventIcon extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_PASS
	func _draw() -> void:
		var points := PackedVector2Array()
		var centre := size / 2.0
		for i in 10:
			var r := (size.y * 0.47) if i % 2 == 0 else size.y * 0.21
			var angle := -PI / 2 + i * PI / 5
			points.append(centre + Vector2(cos(angle), sin(angle)) * r)
		draw_colored_polygon(points, Color("e2c46a"))
		points.append(points[0])
		draw_polyline(points, Color(0, 0, 0, 0.9), 1.2, true)
	func _make_custom_tooltip(for_text: String) -> Object:
		return ELHeroScreenView.wrapped_tooltip(for_text)

## The date counter; its tooltip may carry a week's event, so lines wrap.
class DayLabel extends Label:
	func _make_custom_tooltip(for_text: String) -> Object:
		return ELHeroScreenView.wrapped_tooltip(for_text)

## The original counter: day within a seven-day week, then the week number.
static func day_text(source: ELProfile, day: int) -> String:
	var number := maxi(1, day)
	var format := source.text("CtrlDayText")
	if format == "CtrlDayText": format = "%d Day, %d Week"
	return format % [(number - 1) % 7 + 1, (number - 1) / 7 + 1]

func _build_tooltip() -> void:
	tooltip = new_tip_panel()
	canvas.add_child(tooltip)
	tooltip_title = tooltip.get_child(0).get_child(0)
	tooltip_picture = tooltip.get_child(0).get_child(1).get_child(0)
	tooltip_body = tooltip.get_child(0).get_child(1).get_child(1)

## The map tooltip's panel (hidden): the title over the picture and the text
## beside it. Other screens reuse it for the same content (fill_tip).
func new_tip_panel() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", tooltip_style())
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rows_box := VBoxContainer.new()
	rows_box.add_theme_constant_override("separation", 3)
	panel.add_child(rows_box)
	var title := Label.new()
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", _italic)
	title.add_theme_font_size_override("font_size", TOOLTIP_SIZE)
	title.add_theme_color_override("font_color", Color("e2d29a"))
	rows_box.add_child(title)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 12)
	rows_box.add_child(columns)
	var picture := TextureRect.new()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	columns.add_child(picture)
	# A building's upgrade dashes over its picture (content "marks", #416).
	var marks := ELUpgradeMarks.Overlay.new()
	marks.profile = profile
	picture.add_child(marks)
	var body := Label.new()
	body.add_theme_font_override("font", _italic)
	body.add_theme_font_size_override("font_size", TOOLTIP_SIZE)
	body.add_theme_color_override("font_color", Color("e2d29a"))
	body.add_theme_constant_override("line_spacing", -1)
	body.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	columns.add_child(body)
	panel.hide()
	return panel

## Fills a new_tip_panel() with describe() content and shows it at its laid-out
## size; false (and hidden) for content with nothing to show.
static func fill_tip(panel: PanelContainer, content: Dictionary) -> bool:
	if content.is_empty() or (content.get("picture") == null and ELTooltipWidth.blank(str(content.get("title", ""))) and ELTooltipWidth.blank(str(content.get("text", "")))):
		panel.hide()
		return false
	var title: Label = panel.get_child(0).get_child(0)
	var picture: TextureRect = panel.get_child(0).get_child(1).get_child(0)
	var body: Label = panel.get_child(0).get_child(1).get_child(1)
	title.text = content.title
	title.visible = not str(content.title).is_empty()
	body.text = content.text
	ELTooltipWidth.fit(body)
	picture.texture = content.picture
	picture.custom_minimum_size = content.picture_size
	if picture.get_child_count() > 0 and picture.get_child(0) is ELUpgradeMarks.Overlay:
		var marks: ELUpgradeMarks.Overlay = picture.get_child(0)
		marks.show_marks(marks.profile, int(content.get("marks", 0)) if content.picture != null else 0)
	# A wrapped text's height is measured at the label's own width, which the
	# panel sets only later: still the width of the tooltip before (a
	# monster's 90 px), a building's two lines measured as ten and the panel
	# stretched below them (#168). The label takes its width first; its height
	# is measured again at that width once it has it.
	var width := body.get_minimum_size().x if body.autowrap_mode == TextServer.AUTOWRAP_OFF else body.custom_minimum_size.x
	body.size = Vector2(width, 0)
	body.update_minimum_size()
	panel.reset_size()
	panel.show()
	return true

static func tooltip_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.13, 0.145, 0.13, 0.94)
	style.border_color = Color("8a857a")
	style.set_border_width_all(1)
	style.shadow_color = Color(0, 0, 0, 0.6)
	style.shadow_size = 2
	style.content_margin_left = 12
	style.content_margin_right = 14
	style.content_margin_top = 4
	style.content_margin_bottom = 7
	return style

## Original tooltip content for a castle, hero or neutral creature. `known`
## shows a castle's owner and state even where the fog hides them (the
## GlobalSpells castle column, which lists every living castle).
func describe(item: Dictionary, art_row: Dictionary, known := false) -> Dictionary:
	if item.is_empty() or not item.get("alive", false): return {}
	var lines: Array[String] = []
	if ELFirstScenario.is_castle(item):
		var color := str(state.players.get(int(item.owner), {}).get("color", art_row.get("MagicColor", "")))
		var castle: Dictionary = state.scenario.get("castles", {}).get(int(item.owner), {})
		var race := profile.text("T_RACE_NAME_%d" % int(RACES.get(color, 1)))
		var income := int(item.node.get("attrs", {}).get("mana_income", 6))
		var body := profile.text("T_CASTLE_TT_2")
		if body == "T_CASTLE_TT_2": body = "Owner: %s\nEnergy: %d\nMaximum energy: %d\nEther income: %d"
		var icon := int(art_row.get("Icon", -1))
		# A castle only remembered tells nothing of its owner or its state (#390).
		if not known and not ELFog.seen(state, state.current_player, item):
			return {"title": profile.text("T_CASTLE_TT_1").replace("%s", race), "text": "",
				"picture": building_icon(icon) if icon >= 0 else null, "picture_size": Vector2(70, 50)}
		var text := body % [ELFirstScenario.player_name(state, int(item.owner)), int(castle.get("health", 0)), int(castle.get("max", 0)), income]
		# The global spells acting on the castle, which the remake makes work
		# (Decay stops its regeneration, the shields absorb attacks...).
		var acting: Array[String] = []
		for entry: Dictionary in ELGlobalSpells.acting_on(state, int(item.owner)):
			var name := ELGlobalSpells.title(profile, str(entry.spell.code))
			if not acting.has(name): acting.append(name)
		if not acting.is_empty(): text += "
" + ELRemakeText.t("Spells on the castle: %s", profile) % ", ".join(acting)
		if ELGlobalSpells.on_castle(state, int(item.owner), ELGlobalSpells.DECAY):
			text += "
" + ELRemakeText.t("Does not regenerate energy (%s)", profile) % ELGlobalSpells.title(profile, ELGlobalSpells.DECAY)
		return {"title": profile.text("T_CASTLE_TT_1").replace("%s", race), "text": text,
			"picture": building_icon(icon) if icon >= 0 else null, "picture_size": Vector2(70, 50)}
	if item.get("type") == "hero":
		lines.append("%s: %s" % [profile.text("T_OWNER"), ELFirstScenario.player_name(state, int(item.owner))])
		lines.append("%s: %d" % [profile.text("T_LEVEL"), int(item.get("level", 1))])
		lines.append("%s: %d" % [profile.text("T_LIFE"), int(item.get("health", 0))])
		lines.append("%s: %d" % [profile.text("T_SIGHT"), ELStrategy.sight(item)])
		return {"title": str(item.get("title", item.name)), "text": "\n".join(lines), "picture": profile.portrait(int(art_row.get("Face", 0))), "picture_size": Vector2(100, 70)}
	if item.get("group") == "additional_buildings" and profile.id == "el1":
		var row := ELAdditionalBuildings.definition(profile, item)
		var body := profile.text(str(row.get("ToolTip", "")))
		if body == str(row.get("ToolTip", "")): body = ""
		if item.get("addition_version") == ELAdditionalBuildings.VERSION and item.name in ELAdditionalBuildings.OWNED and int(item.owner) >= 0:
			body = ("%s\n%s: %s" % [body, profile.text("T_OWNER"), ELFirstScenario.player_name(state, int(item.owner))]).strip_edges()
		var icon := int(row.get("Icon", -1))
		return {"title": ELAdditionalBuildings.title(profile, item), "text": body, "picture": building_icon(icon) if icon >= 0 else null, "picture_size": Vector2(70, 50) if icon >= 0 else Vector2.ZERO}
	if profile.id == "el1":
		var site := describe_site(item, art_row)
		if not site.is_empty():
			# Upgrade dashes on the picture (its picture and model already
			# follow the level, seen or only remembered).
			site.marks = ELUpgradeMarks.count(profile, item)
			return site
	if item.get("group") == "artefacts" and profile.id == "el1":
		return {"title": ELMapPickups.artifact_title(profile, str(item.name)), "text": "", "picture": null, "picture_size": Vector2.ZERO}
	if item.get("group") == "global_spells" and profile.id == "el1":
		var kind := "T_GLOBAL_SPELL_PART" if item.name == ELMapPickups.PART else "T_GLOBAL_SPELL_FULL"
		return {"title": profile.text(kind), "text": "", "picture": null, "picture_size": Vector2.ZERO}
	if item.get("type") == "monster":
		lines.append("%s: %d" % [profile.text("T_LEVEL"), state.combat_level(item)])
		lines.append("%s: %d" % [profile.text("T_LIFE"), state.combat_health(item)])
		return {"title": str(item.get("title", item.name)), "text": "\n".join(lines), "picture": profile.portrait(int(art_row.get("Icon", 0))), "picture_size": Vector2(100, 70)}
	return {}

## First game: original tooltips of mines, mana nodes, forts, shops and
## resource piles (T_MINE_TT, T_MANA_NODE_TT, T_FORT_TT, T_PLUSHKA).
func describe_site(item: Dictionary, art_row: Dictionary) -> Dictionary:
	var icon := int(art_row.get("Icon", -1))
	var picture: Texture2D = building_icon(icon) if icon >= 0 else null
	var picture_size := Vector2(70, 50) if icon >= 0 else Vector2.ZERO
	match str(item.get("group", "")):
		"mines":
			var amounts := ELResourceSites.production(profile, item)
			var kinds := ELResources.types(profile.id)
			for index in kinds.size():
				if int(amounts[kinds[index]]) > 0:
					return {"title": ELResourceSites.title(profile, item), "text": _format(profile.text("T_MINE_TT"), [int(amounts[kinds[index]]), profile.text("T_RESOURCE_NAME_%d" % (index + 1))]),
						"picture": picture, "picture_size": picture_size}
			return {"title": ELResourceSites.title(profile, item), "text": "", "picture": picture, "picture_size": picture_size}
		"mana_nodes":
			# The amount is the node's yield for the player looking at it.
			var color := str(state.players.get(state.current_player, {}).get("color", ""))
			return {"title": ELResourceSites.title(profile, item), "text": _format(profile.text("T_MANA_NODE_TT"), [ELResourceSites.mana_production(item, color)]),
				"picture": picture, "picture_size": picture_size}
		"forts":
			var title := ELForts.title(profile, item)
			var lines: Array[String] = []
			# A fort only remembered tells nothing of its owner or garrison (#390).
			if not ELFog.seen(state, state.current_player, item): return {"title": title, "text": "", "picture": picture, "picture_size": picture_size}
			if int(item.get("owner", -1)) > 0: lines.append("%s: %s" % [profile.text("T_OWNER"), ELFirstScenario.player_name(state, int(item.owner))])
			var hero := state.object(int(item.get("garrison", -1)))
			if not hero.is_empty() and hero.get("alive", false):
				lines.append(_format(profile.text("T_FORT_TT"), [title]))
				lines.append("%s: %d" % [profile.text("T_LEVEL"), int(hero.get("level", 1))])
				lines.append("%s: %d" % [profile.text("T_LIFE"), int(hero.get("health", 0))])
				lines.append("%s: %d" % [profile.text("T_SIGHT"), ELStrategy.sight(hero)])
			return {"title": title, "text": "\n".join(lines), "picture": picture, "picture_size": picture_size}
		"laboratories", "factories":
			var row := ELBuildings.definition(profile, item)
			if row.is_empty(): row = art_row
			var description := profile.text(str(row.get("ELKDesc", "")))
			if description == str(row.get("ELKDesc", "")): description = ""
			# Research rules: the points a spell shop gives its owner each day.
			if item.get("type") == "el1_spell_shop" and ELFirstResearch.enabled(state):
				description += ("\n" if not description.is_empty() else "") + ELRemakeText.t("Research: +%d a day to its owner.", profile) % ELFirstResearch.shop_income(item)
			return {"title": profile.text(str(row.get("ELKName", row.get("Name", "")))), "text": description, "picture": picture, "picture_size": picture_size}
		"resource_cuts":
			var amounts := ELResources.read_node(profile.id, ELXml.child(item.node, "resources"))
			var kinds := ELResources.types(profile.id)
			var text := profile.text("T_PLUSHKA")
			for index in kinds.size():
				if int(amounts[kinds[index]]) > 0: text += "\n   %d %s" % [int(amounts[kinds[index]]), profile.text("T_RESOURCE_NAME_%d" % (index + 1))]
			return {"title": "", "text": text, "picture": null, "picture_size": Vector2.ZERO}
	return {}

## printf-style original text; a text with fewer fields keeps its own words.
static func _format(text: String, values: Array) -> String:
	var fields := text.count("%d") + text.count("%s")
	if fields == 0: return text
	return text % values.slice(0, fields) if fields <= values.size() else text

## Resource picture: the icon at the left of that resource's bar cell.
func resource_icon(kind: String) -> Texture2D:
	var index := ELResources.types(profile.id).find(kind)
	var cells := rows("InfoFrame", ["Res2"]).filter(func(row: Dictionary): return row.TxtW == 79)
	cells.sort_custom(func(a: Dictionary, b: Dictionary): return a.ScrL < b.ScrL)
	if index < 0 or index >= cells.size(): return null
	var row: Dictionary = cells[index]
	var texture := profile.texture(_paths.get(row.get("Txt", ""), ""))
	if texture == null: return null
	var atlas := AtlasTexture.new()
	atlas.atlas = texture
	atlas.region = Rect2(row.TxtL, row.TxtT, 30, row.TxtH)
	atlas.filter_clip = true
	return atlas

## Building pictures: five sheets of 3 x 5 cells of 70 x 50, row-major.
func building_icon(index: int) -> Texture2D:
	var atlas := AtlasTexture.new()
	atlas.atlas = profile.texture("Interface/Buildings/Icon_%d" % (index / 15 + 1))
	atlas.region = Rect2((index % 15 % 3) * 70, (index % 15 / 3) * 50, 70, 50)
	atlas.filter_clip = true
	return atlas

## Shows the tooltip near a window position; an empty description hides it.
func show_tooltip(id: int, content: Dictionary, at: Vector2) -> void:
	if not fill_tip(tooltip, content):
		tooltip_subject = -1
		return
	tooltip_subject = id
	var local := at / scale_factor + Vector2(18, 18)
	var limit := Vector2(858 + right_shift, 740)
	var extent := tooltip.get_combined_minimum_size()
	if local.x + extent.x > limit.x: local.x = maxf(0, at.x / scale_factor - extent.x - 12)
	if local.y + extent.y > limit.y: local.y = maxf(0, at.y / scale_factor - extent.y - 12)
	tooltip.position = local

## The second game's pre-battle sizes (ELSecondPrecombatView): the question
## and names, and the values and captions (#134).
const PRECOMBAT_NAME_SIZE := 20
const PRECOMBAT_STAT_SIZE := 17
## The portraits: the black window inside each ornate frame of the panel art
## (measured on the 1024 layout), filled as the panel's stats view does, with
## a 94x50 cut at (3, 9) of the 100x70 photo cell. The whole cell drawn over
## the frame hid it (player report on the "Accept battle?" panel).
const PRECOMBAT_PORTRAITS := [Rect2(40, 73, 94, 50), Rect2(335, 73, 94, 50)]
const PRECOMBAT_PORTRAIT_CUT := Vector2(3, 9)

func _build_precombat() -> void:
	precombat = Control.new()
	precombat.mouse_filter = Control.MOUSE_FILTER_STOP
	precombat.size = Vector2(614, 182)
	canvas.add_child(precombat)
	for row: Dictionary in rows("PrecombatScreen", ["Res2"]):
		var piece := cut(row)
		if not piece.is_empty(): _precombat_pieces.append(piece)
	precombat.draw.connect(_draw_precombat)
	# Colours and sizes as the second game's panel (ELSecondPrecombatView,
	# player report #134): the question and the names in its tan at 20 px,
	# the values in its white and their captions in tan at 17 px, all with
	# its shadow. They had the first game's 20 and 15 px GDI cells (Controls
	# FontSize) in white and grey; the names stay at least as large as the
	# enlargement of #45.
	var heading := _text_label(Rect2(160, 0, 320, 25), PRECOMBAT_NAME_SIZE, ELSecondPrecombatView.TAN, _bold)
	precombat_labels.heading = heading
	precombat_labels.names = []
	precombat_labels.values = []
	precombat_labels.captions = []
	for side in 2:
		var name := _text_label(Rect2(12, 32, 320, 21) if side == 0 else Rect2(320, 32, 310, 21), PRECOMBAT_NAME_SIZE, ELSecondPrecombatView.TAN, _bold)
		precombat_labels.names.append(name)
		var portrait := TextureRect.new()
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_SCALE
		portrait.position = PRECOMBAT_PORTRAITS[side].position
		portrait.size = PRECOMBAT_PORTRAITS[side].size
		portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		precombat.add_child(portrait)
		precombat_portraits.append(portrait)
		var values: Array[Label] = []
		var captions: Array[Label] = []
		for line in 3:
			var value := _text_label(Rect2(0, 0, 33, 17), PRECOMBAT_STAT_SIZE, ELSecondPrecombatView.WHITE, _bold)
			values.append(value)
			var caption := _text_label(Rect2(0, 0, 100, 17), PRECOMBAT_STAT_SIZE, ELSecondPrecombatView.TAN, _bold)
			caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			captions.append(caption)
		precombat_labels.values.append(values)
		precombat_labels.captions.append(captions)
	begin_button = CutButton.new()
	begin_button.hud = self
	var free := rows("BeginCombat", ["Free", "Type1"], ["Light"])
	var push := rows("BeginCombat", ["Push", "Type1"], ["Light"])
	var light := rows("BeginCombat", ["Free", "Light"])
	begin_button.parts = {"normal": cut(free[0]) if not free.is_empty() else {}, "pressed": cut(push[0]) if not push.is_empty() else {}, "hover": cut(light[0]) if not light.is_empty() else {}}
	begin_button.tooltip_text = profile.text("CtrlTtBeginCombat")
	begin_button.place(Vector2.ZERO)
	begin_button.pressed.connect(func(): begin_requested.emit())
	precombat.add_child(begin_button)
	# Remake addition, with free movement only: the second game's pair of a
	# check mark (SelectOK art) and a cross (SelectCancel art) at the panel's
	# lower right instead of the wide strip; the cross (or Esc) leaves a
	# neutral creature alone. The original orders keep the original panel,
	# whose battle cannot be declined (player report #137).
	accept_button = CutButton.from_rows(self, "SelectOK", Vector2.ZERO)
	accept_button.tooltip_text = profile.text("CtrlTtBeginCombat")
	accept_button.place(Vector2.ZERO)
	accept_button.place(ACCEPT_AT - accept_button.position)
	accept_button.pressed.connect(func(): begin_requested.emit())
	precombat.add_child(accept_button)
	accept_button.hide()
	cancel_button = CutButton.from_rows(self, "SelectCancel", Vector2.ZERO)
	cancel_button.tooltip_text = ELRemakeText.t("Leave this creature alone", profile)
	cancel_button.place(Vector2.ZERO)
	cancel_button.place(CANCEL_AT - cancel_button.position)
	cancel_button.pressed.connect(func(): cancel_requested.emit())
	precombat.add_child(cancel_button)
	cancel_button.hide()
	precombat.hide()

## A line of the precombat panel, added to it.
func _text_label(rect: Rect2, font_size: int, color: Color, font: Font) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_override("font", font)
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 1)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	precombat.add_child(label)
	ELMenuKit.place_text(label, rect)
	return label

func _draw_precombat() -> void:
	# The right half has two value boxes, Level and Life, hero or creature.
	for piece: Dictionary in _precombat_pieces: precombat.draw_texture_rect_region(piece.texture, piece.rect, piece.source)

## The "Combat N of M" panel shown before a queued battle starts.
## Where the remake's X sits on the 614x182 pre-battle panel: at the lower
## right, just inside the frame (its inner edges are x 37 and 601).
const CANCEL_AT := Vector2(558, 136)
## The check mark at the lower left, mirroring the X about the panel art's
## middle (x 319), as the second game's panel has PreCombatBegin and
## PreCombatCancel at its two ends.
const ACCEPT_AT := Vector2(40, 136)

## `choice`: the check mark (and the cross when `declinable`) instead of the
## original wide strip, for the remake's free movement.
func show_precombat(hero_id: int, opponent_id: int, number: int, total: int, declinable := false, choice := false) -> void:
	tooltip.hide()
	if begin_button != null: begin_button.visible = not choice
	if accept_button != null: accept_button.visible = choice
	if cancel_button != null: cancel_button.visible = choice and declinable
	precombat_pair = [hero_id, opponent_id]
	var format := profile.text("CtrlBattleNumText")
	if format == "CtrlBattleNumText": format = "Combat %d of %d"
	# The check mark and cross ask the second game's question (its BattleNumText).
	precombat_labels.heading.text = ELRemakeText.t("Accept battle?", profile) if choice else format % [number, total]
	for side in 2:
		var actor := state.object(precombat_pair[side])
		var row := _art.portrait_row(actor)
		precombat_labels.names[side].text = str(actor.get("title", actor.get("name", "")))
		var photo := profile.portrait(int(row.get("Face" if actor.get("type") == "hero" else "Icon", 0))) as AtlasTexture
		if photo != null:
			photo.region = Rect2(photo.region.position + PRECOMBAT_PORTRAIT_CUT, PRECOMBAT_PORTRAITS[side].size)
		precombat_portraits[side].texture = photo
		var hero: bool = actor.get("type") == "hero"
		var entries: Array = [["T_LEVEL", state.combat_level(actor)], ["T_LIFE", state.combat_health(actor)]]
		# The right-hand side lists Level and Life alone, hero or creature
		# (the original builds that view with its two-line flag; #374).
		if hero and side == 0: entries.append(["T_SIGHT", ELStrategy.sight(actor)])
		var box_x := 156.0 if side == 0 else 449.0
		var top := 67.0 if side == 0 else 77.0
		for line in 3:
			var value: Label = precombat_labels.values[side][line]
			var caption: Label = precombat_labels.captions[side][line]
			value.visible = line < entries.size()
			caption.visible = value.visible
			if not value.visible: continue
			value.position = Vector2(box_x, top + line * 23)
			caption.position = Vector2(box_x + 39, top + line * 23)
			value.text = str(entries[line][1])
			caption.text = profile.text(entries[line][0])
	precombat.show()
	precombat.queue_redraw()

func hide_precombat() -> void:
	precombat.hide()
	precombat_pair.clear()
	precombat_low = false
	_place_precombat()

## Whether the pre-battle panel stands at the foot of the map area instead of
## its original place in the middle: the remake's borrowed battle dome rises
## at the centre of the view, where the panel would cover it.
var precombat_low := false

## The pre-battle panel's place: its original one, or above the bottom bar.
func _place_precombat() -> void:
	if precombat == null: return
	precombat.position = Vector2(116 + right_shift * 0.5, 740 - precombat.size.y - 10 if precombat_low else 286)

## Moves the open pre-battle panel to the foot of the map area (see precombat_low).
func lower_precombat() -> void:
	precombat_low = true
	_place_precombat()

## The map tooltip belongs to the world: leaving the map area hides it.
func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and tooltip.visible and _slot_tip == null:
		var local: Vector2 = event.position / scale_factor
		var strip := Rect2(remake_strip.position, remake_strip.size)
		if not map_rect().has_point(event.position) or strip.has_point(local) or (precombat.visible and Rect2(precombat.position, precombat.size).has_point(local)): show_tooltip(-1, {}, event.position)

## The mouse wheel over the column's slots or arrows scrolls it an entry a
## notch, as its arrows do (remake convenience, #278): heroes, buildings by
## kind (mines, shops and the rest) and global spells alike.
func _column_wheel(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]): return
	get_viewport().set_input_as_handled()
	if _slot_tip != null: _hide_slot_tip()
	scroll(-1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1)

func _show_slot_tip(slot: PortraitSlot) -> void:
	var item := state.object(slot.hero)
	if item.is_empty(): return
	_slot_tip = slot
	show_tooltip(slot.hero, describe(item, _art.resolve(item).get("row", {})), get_viewport().get_mouse_position())
	_place_slot_tip.call_deferred(slot)

## The column's tooltip opens to the left of the slot, level with it (the
## map's placement would run off the screen's right edge); placed once the
## panel has its laid-out size.
func _place_slot_tip(slot: PortraitSlot) -> void:
	if _slot_tip != slot or not tooltip.visible: return
	var extent := tooltip.size
	tooltip.position = Vector2(maxf(0.0, slot.position.x - extent.x - 6.0), clampf(slot.position.y, 0.0, maxf(0.0, 740.0 - extent.y)))

func _hide_slot_tip() -> void:
	_slot_tip = null
	show_tooltip(-1, {}, Vector2.ZERO)

## Moves the column by one entry (-1 up, +1 down) within the listed entries.
func scroll(step: int) -> void:
	first_entry = clampi(first_entry + step, 0, maxi(0, _entry_count() - SLOT_COUNT))

func _entry_count() -> int:
	match mode:
		"spells": return spell_listing.size()
		"buildings": return listing.size()
	return roster.size()

## Per-frame refresh; only rebuilds pieces when visible data changed.
func refresh(selected_hero: int, budget: Dictionary, can_act: bool) -> void:
	var player: int = state.current_player
	selected = selected_hero
	_refresh_overview(player)
	var wallet: Dictionary = state.players.get(player, {}).get("resources", {})
	var income := _overview_income
	var kinds := ELResources.types(profile.id)
	for index in income_labels.size():
		if index < kinds.size():
			income_labels[index].text = str(int(income.get(kinds[index], 0)))
			stock_labels[index].text = str(int(wallet.get(kinds[index], 0)))
		else:
			income_labels[index].text = str(int(budget.get("income", 0)))
			stock_labels[index].text = str(int(budget.get("available", 0)))
	day_label.text = day_text(profile, state.day)
	# With astronomical events on, the date also names this week's event, so
	# it can be read again after its announcement has been dismissed.
	var week_event := ELAstronomicalEvents.current_text(state)
	day_label.tooltip_text = profile.text("CtrlTtDayText") + ("" if week_event.is_empty() else "\n\n" + week_event)
	event_icon.visible = not week_event.is_empty() and not str(state.astronomy.get("code", "")).is_empty()
	event_icon.tooltip_text = week_event
	var digits := ""
	for label: Label in income_labels + stock_labels: digits += label.text + "/"
	if digits != _digit_signature:
		_digit_signature = digits
		art.queue_redraw()
	var hero := state.object(selected)
	buttons.NextHero.disabled = not can_act or roster.size() < 2
	buttons.HeroInTower.disabled = false
	buttons.HeroInTower.active = tower_only
	buttons.RemoveHero.disabled = not can_act or not (hero.get("fortified", false) or int(hero.get("camp", -1)) >= 0)
	buttons.Save.disabled = false
	buttons.Load.disabled = false
	buttons.QuitToMainMenu.disabled = false
	buttons.DisconnectButton.disabled = false
	dial.NextTurn.disabled = not can_act
	# Buildings mode lists the chosen category of the player's buildings.
	for kind in ELBuildingScreen.CATEGORIES:
		var button: CutButton = buttons["BuildingType%d" % (kind + 1)]
		var count := _building_counts[kind]
		button.disabled = count == 0
		button.active = kind == building_kind
	spell_listing.clear()
	var spells := ELGlobalSpells.applies(state)
	for kind in ELGlobalSpellsView.KINDS.size():
		var button: CutButton = buttons["GSType%d" % (kind + 1)]
		button.disabled = not spells
		button.active = kind == spell_kind
	buttons.GSMode.disabled = not spells
	if spells and mode == "spells":
		for entry: Dictionary in ELMapPickups.availability(state, player):
			if ELGlobalSpells.row(profile, str(entry.code)).get("Type") == ELGlobalSpellsView.KINDS[spell_kind]: spell_listing.append(entry)
	# A new list starts at its top; a newly selected hero is scrolled into view.
	var key := "%s/%d/%d/%s" % [mode, building_kind, spell_kind, tower_only]
	if key != _scroll_key:
		_scroll_key = key
		first_entry = 0
	var count := _entry_count()
	if selected != _scroll_selected:
		_scroll_selected = selected
		var at := roster.find(selected)
		if mode not in ["spells", "buildings"] and at >= 0 and (at < first_entry or at >= first_entry + SLOT_COUNT): first_entry = at - (SLOT_COUNT - 1 if at >= first_entry + SLOT_COUNT else 0)
	first_entry = clampi(first_entry, 0, maxi(0, count - SLOT_COUNT))
	buttons.ScrollUp.disabled = first_entry <= 0
	buttons.ScrollDown.disabled = first_entry + SLOT_COUNT >= count
	for slot_index in slots.size():
		var index := slot_index + first_entry
		if mode == "spells":
			var entry: Dictionary = spell_listing[index] if index < spell_listing.size() else {}
			var picture := ELGlobalSpellsView.entry_icon(profile, entry) if not entry.is_empty() else -1
			slots[slot_index].disabled = not can_act or entry.is_empty()
			if slots[slot_index].hero != (index if not entry.is_empty() else -1) or slots[slot_index].icon_index != picture:
				slots[slot_index].set_hero(-1, null, false)
				slots[slot_index].set_hero(index if not entry.is_empty() else -1, ELGlobalSpellsView.icon(profile, picture) if picture >= 0 else null, false)
				slots[slot_index].tooltip_text = ELGlobalSpells.title(profile, str(entry.code)) if not entry.is_empty() else ""
			slots[slot_index].icon_index = picture
			continue
		if mode == "buildings":
			var building: int = listing[index] if index < listing.size() else -1
			slots[slot_index].disabled = building < 0
			var picture := ELBuildingScreen.icon(profile, state.object(building)) if building >= 0 else -1
			if slots[slot_index].hero != building or slots[slot_index].icon_index != picture:
				slots[slot_index].set_hero(-1, null, false)
				slots[slot_index].set_hero(building, building_icon(picture) if picture >= 0 else null, false)
			slots[slot_index].icon_index = picture
			# The building's upgrade dashes follow its level (#416).
			slots[slot_index].set_marks(profile, ELUpgradeMarks.count(profile, state.object(building)) if building >= 0 else 0)
			continue
		# A slot that showed a building or spell picture is cleared first.
		if slots[slot_index].icon_index >= 0: slots[slot_index].set_hero(-1, null, false)
		slots[slot_index].icon_index = -1
		var id: int = roster[index] if index < roster.size() else -1
		slots[slot_index].disabled = not can_act or id < 0
		slots[slot_index].set_hero(id, profile.portrait(int(_art.portrait_row(state.object(id)).get("Face", 0))) if id >= 0 and slots[slot_index].hero != id else null, id == selected)
		var walker := state.object(id) if id >= 0 else {}
		slots[slot_index].set_steps("%d/%d" % [int(walker.get("ap", 0)), int(walker.get("strategy_capacity", walker.get("base_ap", 0)))] if free_steps and not walker.is_empty() else "")
		slots[slot_index].set_states(_states_sheet, hero_states(state, walker))
		slots[slot_index].set_skill_mark(not walker.is_empty() and walker.get("type") == "hero" and walker.get("alive", false) and int(walker.get("skill_points", 0)) > 0)
	_sync_minimap_fog()
	if tooltip.visible and tooltip_subject >= 0 and not state.object(tooltip_subject).get("alive", false): tooltip.hide()

## One pass replaces the separate hero, income, five building-category and
## minimap scans. Read current dictionaries every refresh, so script changes
## do not depend on a separate cache-invalidation event being emitted.
func _refresh_overview(player: int) -> void:
	roster.clear()
	listing.clear()
	_building_counts.fill(0)
	_overview_income = ELResources.empty(profile.id)
	_marker_castles.clear()
	_marker_sites.clear()
	_marker_actors.clear()
	var marks := PackedInt64Array([player, ELFog.revision(state)])
	for id: int in state.players:
		marks.append(id)
		marks.append(hash(state.players[id].get("color", "")))
	if state.objects.size() != _overview_size:
		_overview_size = state.objects.size()
		_overview_ids.clear()
		for id: int in state.objects:
			var item: Dictionary = state.objects[id]
			if item.get("type") in ["hero", "monster"] or str(item.get("group", "")) in OVERVIEW_GROUPS: _overview_ids.append(id)
	for id: int in _overview_ids:
		var item: Dictionary = state.objects[id]
		var type := str(item.get("type", ""))
		var group := str(item.get("group", ""))
		var alive: bool = item.get("alive", false)
		var owner := int(item.get("owner", -1))
		if alive and owner == player:
			if type == "hero" and item.get("visible", true) and (not tower_only or ELGlobalSpells.held(item)):
				roster.append(id)
			var category := ELBuildingScreen.category(item) if profile.id == "el1" else -1
			if category >= 0:
				_building_counts[category] += 1
				if category == building_kind: listing.append(id)
			if group == "mines":
				var amounts := ELResourceSites.production(profile, item)
				for kind: String in _overview_income:
					_overview_income[kind] = mini(ELResources.MAX_AMOUNT, int(_overview_income[kind]) + int(amounts[kind]))
		var marker := 0
		if ELFirstScenario.is_castle(item):
			_marker_castles.append(item)
			marker |= 1
		if group in ["mana_nodes", "mines", "laboratories", "factories", "forts"] or (group == "additional_buildings" and str(item.get("name", "")).ends_with("Citadel")):
			_marker_sites.append(item)
			marker |= 2
		if type == "hero" or type == "monster":
			_marker_actors.append(item)
			marker |= 4
		if marker == 0: continue
		# Include visibility/placement/fortification changes too; the old key
		# missed them, leaving a stale marker until movement or fog changed.
		var flags := int(alive) | (int(item.get("visible", true)) << 1) | (int(item.get("placed", true)) << 2) | (int(item.get("fortified", false)) << 3)
		marks.append(id)
		marks.append(int(item.get("x", 0)))
		marks.append(int(item.get("y", 0)))
		marks.append(owner)
		marks.append(flags)
		marks.append(marker)
	if marks != _marker_state:
		_marker_state = marks
		if minimap_marks != null: minimap_marks.queue_redraw()

## Original button art: optional normal, pushed and hover-light pieces.
class CutButton extends BaseButton:
	var hud: ELAdventureHud
	var parts: Dictionary = {}
	var active := false:
		set(value):
			if active == value: return
			active = value
			queue_redraw()
	var _origin := Vector2.ZERO

	static func from_rows(owner: ELAdventureHud, control: String, offset: Vector2) -> CutButton:
		var button := CutButton.new()
		button.hud = owner
		var free := owner.rows(control, ["Free"], ["Light", "Type2"])
		var push := owner.rows(control, ["Push"], ["Light", "Type2"])
		var light := owner.rows(control, ["Light", "Free"])
		var light_push := owner.rows(control, ["Light", "Push"])
		button.parts = {"normal": owner.cut(free[0], offset) if not free.is_empty() else {}, "pressed": owner.cut(push[0], offset) if not push.is_empty() else {},
			"hover": owner.cut(light[0], offset) if not light.is_empty() else {}, "hover_pressed": owner.cut(light_push[0], offset) if not light_push.is_empty() else {}}
		button.name = control
		ELUiSounds.bind(button, owner.profile, control)
		return button

	## Bounds follow the union of the pieces, shifted with the panel.
	func place(shift: Vector2) -> void:
		var bounds := Rect2()
		var first := true
		for part: Dictionary in parts.values():
			if part.is_empty(): continue
			bounds = part.rect if first else bounds.merge(part.rect)
			first = false
		_origin = bounds.position
		position = bounds.position + shift
		size = bounds.size
		queue_redraw()

	## The dial's sectors overlap as rectangles: a point counts only where the
	## button's own art is opaque, so a click reaches the sector under it.
	func _has_point(point: Vector2) -> bool:
		if not Rect2(Vector2.ZERO, size).has_point(point): return false
		var part: Dictionary = parts.get("normal", {})
		if part.is_empty() or part.texture == null: return true
		var local: Vector2 = point + _origin - part.rect.position
		if not Rect2(Vector2.ZERO, part.rect.size).has_point(local): return false
		var image := _image(part.texture)
		if image == null: return true
		var source: Rect2 = part.source
		var at := Vector2i(source.position + local * source.size / part.rect.size)
		if at.x < 0 or at.y < 0 or at.x >= image.get_width() or at.y >= image.get_height(): return true
		return image.get_pixelv(at).a > 0.1

	## The art's pixels, kept on the texture for the next hit test.
	static func _image(texture: Texture2D) -> Image:
		if texture.has_meta("hit_image"): return texture.get_meta("hit_image")
		var image := ELTexture.uncompressed(ELIconUpscale.image_of(texture))
		texture.set_meta("hit_image", image)
		return image

	func _draw() -> void:
		var mode := get_draw_mode()
		var pushed := mode == DRAW_PRESSED or mode == DRAW_HOVER_PRESSED or active
		var base: Dictionary = parts.get("pressed", {}) if pushed and not parts.get("pressed", {}).is_empty() else parts.get("normal", {})
		var tint := Color(0.55, 0.55, 0.55) if disabled else Color.WHITE
		if not base.is_empty(): draw_texture_rect_region(base.texture, Rect2(base.rect.position - _origin, base.rect.size), base.source, tint)
		if not disabled and (mode == DRAW_HOVER or mode == DRAW_HOVER_PRESSED):
			var light: Dictionary = parts.get("hover_pressed", {}) if pushed and not parts.get("hover_pressed", {}).is_empty() else parts.get("hover", {})
			if not light.is_empty(): draw_texture_rect_region(light.texture, Rect2(light.rect.position - _origin, light.rect.size), light.source)

## Hero portrait in the side panel. The original shows the middle of the
## 100x70 photo unscaled (source 15,9) and frames the selected hero with a
## 3 px border in the ADV_SCREEN_2 frame colour (255,204,153 at 60 %); an
## empty slot shows the panel's knot tile.
class PortraitSlot extends BaseButton:
	const FRAME := Color(1.0, 0.8, 0.6, 0.6)
	var hero := -1
	## Building-icon index while the slot lists a building.
	var icon_index := -1
	var picture: Texture2D
	var current := false
	var empty: Dictionary = {}
	## Free movement: steps left / steps a day, bottom right.
	var steps := ""

	func set_steps(text: String) -> void:
		if text == steps: return
		steps = text
		queue_redraw()

	## Hero state marks: HERO_STATES cells drawn at the lower left.
	var states: Array[Rect2] = []
	var state_sheet: Texture2D

	func set_states(sheet: Texture2D, marks: Array[Rect2]) -> void:
		if sheet == state_sheet and marks == states: return
		state_sheet = sheet
		states = marks
		queue_redraw()

	## Unspent skill picks: the blinking SKILL_MARK cells.
	var skill_mark := false

	func set_skill_mark(shown: bool) -> void:
		if shown == skill_mark: return
		skill_mark = shown
		set_process(shown)
		queue_redraw()

	func _ready() -> void:
		set_process(skill_mark)

	func _process(_delta: float) -> void:
		if skill_mark: queue_redraw()

	## Upgrade dashes of a listed building (ELUpgradeMarks).
	var marks := 0
	var marks_profile: ELProfile

	func set_marks(source: ELProfile, value: int) -> void:
		if value == marks and source == marks_profile: return
		marks = value
		marks_profile = source
		queue_redraw()

	func set_hero(id: int, texture: Texture2D, is_selected: bool) -> void:
		if id != hero:
			hero = id
			picture = texture
			tooltip_text = ""
			states = []
			marks = 0
			if skill_mark: set_skill_mark(false)
			queue_redraw()
		if is_selected != current:
			current = is_selected
			queue_redraw()

	func _draw() -> void:
		if hero < 0 or picture == null:
			if not empty.is_empty(): draw_texture_rect_region(empty.texture, Rect2(Vector2(-1, 0), empty.source.size), empty.source)
			return
		if picture.get_size() == Vector2(100, 70): draw_texture_rect_region(picture, Rect2(Vector2.ZERO, size), Rect2(Vector2(15, 9), size))
		else: draw_texture_rect(picture, Rect2(Vector2.ZERO, size), false)
		if marks > 0: ELUpgradeMarks.draw(self, marks_profile, marks, Rect2(Vector2.ZERO, size))
		if current:
			for edge: Rect2 in [Rect2(0, 0, size.x, 3), Rect2(0, size.y - 3, size.x, 3), Rect2(0, 3, 3, size.y - 6), Rect2(size.x - 3, 3, 3, size.y - 6)]: draw_rect(edge, FRAME)
		elif get_draw_mode() == DRAW_HOVER: draw_rect(Rect2(Vector2(0.5, 0.5), size - Vector2.ONE), Color("a09880"), false, 1.0)
		if state_sheet != null:
			for cell: Rect2 in states:
				# Clipped to the slot (49 px high: the top 12 rows of the cell).
				var shown := Vector2(cell.size.x, minf(cell.size.y, size.y - ELAdventureHud.STATE_AT.y))
				draw_texture_rect_region(state_sheet, Rect2(ELAdventureHud.STATE_AT, shown), Rect2(cell.position, shown))
		if skill_mark and state_sheet != null:
			# The steps readout takes the lower right corner, so the mark moves
			# to the upper right while it is shown.
			var at := ELAdventureHud.SKILL_MARK_AT if steps.is_empty() else Vector2(ELAdventureHud.SKILL_MARK_AT.x, 0)
			var shown := Vector2(ELAdventureHud.SKILL_MARK_DARK.size.x, minf(ELAdventureHud.SKILL_MARK_DARK.size.y, size.y - at.y))
			draw_texture_rect_region(state_sheet, Rect2(at, shown), Rect2(ELAdventureHud.SKILL_MARK_DARK.position, shown))
			if fmod(Time.get_ticks_msec() / 1000.0, ELAdventureHud.SKILL_MARK_BLINK * 2.0) < ELAdventureHud.SKILL_MARK_BLINK:
				draw_texture_rect_region(state_sheet, Rect2(at, shown), Rect2(ELAdventureHud.SKILL_MARK_LIT.position, shown))
		if not steps.is_empty():
			var font := get_theme_default_font()
			var width := font.get_string_size(steps, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			var box := Rect2(size - Vector2(width + 8, 16), Vector2(width + 6, 14))
			draw_rect(box, Color(0, 0, 0, 0.65))
			var tint := Color("f6e7a8") if not steps.begins_with("0/") else Color(1.0, 0.45, 0.4)
			draw_string(font, box.position + Vector2(3, 11), steps, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, tint)
