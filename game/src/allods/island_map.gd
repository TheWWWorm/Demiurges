class_name ELAllodsIslandMap
extends Control
## The map before a chapter of the Allods campaign: Gipath in the astral, as
## the travel map of Evil Islands shows it, from the player's own files. The
## placing, the clouds and the marks follow Cursed Lands' travel_map.gd. The
## title, buttons and dialogs stay the second game's.
##
## campaign.json gives a chapter "island": {
##   "place": KEY of the place's name,
##   "at": [x, y],                 where the arrow stands, in the island's units
##   "route": [[x, y], ...],       the way there, walked before the arrow comes
##   "zones": ["ingm101", ...],    the pieces of the island it is about
##   "flags": [["red", x, y], ...] banners of the armies}
## A chapter that plays elsewhere leaves out all but the place: the island then
## rests in the astral, unmarked, and is named only under the pointer.
const Models = preload("res://src/allods/models.gd")
const ISLAND := "ingm1down"
## The pieces of the island and the names of its places.
const ZONES := {
	"ingm101": "AL_PLACE_RUINS", "ingm102": "AL_PLACE_WITCH_ROAD", "ingm103": "AL_PLACE_FOOTHILLS",
	"ingm104": "AL_PLACE_REMOTE", "ingm105": "AL_PLACE_CAVE", "ingm106": "AL_PLACE_MIDDLE",
	"ingm107": "AL_PLACE_RIVER", "ingm108": "AL_PLACE_SANDS", "ingm109": "AL_PLACE_DEAD_CITY",
}
## Houses: figure -> where it stands and its name.
const HOUSES := {
	"ingm2base": [Vector2(-2.749, -0.186), "AL_PLACE_VILLAGE"],
	"ingm2witchhouse": [Vector2(-2.785, 0.435), "AL_PLACE_WITCH"],
	"ingm2rick": [Vector2(-0.24, 0.691), "AL_PLACE_TKARIK"],
}
## Sheets drawn flat over the island: their places count from the top.
const FLAT := ["saveload"]
const ARROW := "ingm2arrow"
const BALL := "ingm2pointball"
const FLAG := "ingm5flag1"
const FLAGS := {"green": Color(0.45, 1.0, 0.35), "red": Color(1.0, 0.35, 0.25), "blue": Color(0.45, 0.65, 1.0), "black": Color(0.72, 0.66, 0.6)}

## The original's camera: its 800 by 600 screen spans TAN for 400 pixels, and
## the island hangs DISTANCE before the point MIDDLE.
const DISTANCE := 10.0
const TAN := 0.48157462
const TILT := 2.5132742
const MIDDLE := Vector2(400, 268)
const CLOUD_SIZE := 600.0 * 0.0025 * TAN * 25.0
## Height over the island, colour, speed and shift of each layer of clouds.
const CLOUDS := [[-0.5, Color8(0x9b, 0x00, 0xe1, 0x64), 0.01, 0.3, true], [0.7, Color8(0x9b, 0x00, 0x7d, 0x6e), 1.0 / 60.0, 0.6, false],
	[2.0, Color8(0x69, 0x0a, 0xc3, 0x5a), 1.0 / 30.0, 0.0, false]]
const CLOUD_SECONDS := 8.0
const CLOUD_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform sampler2D now : filter_linear, repeat_enable;
uniform sampler2D next : filter_linear, repeat_enable;
uniform float fade = 0.0;
uniform vec4 tint : source_color;
uniform vec2 shift = vec2(0.0);
uniform bool turned = false;
float clouds(sampler2D noise, vec2 at) {
	float v = texture(noise, (at / 8.0 + 0.5) / 32.0).r + texture(noise, (at / 4.0 + 0.5) / 32.0).g * 0.5
		+ texture(noise, (at / 2.0 + 0.5) / 32.0).b * 0.25 + texture(noise, (at + 0.5) / 32.0).a * 0.125;
	return clamp(v * 255.0 - 112.0, 0.0, 255.0);
}
void fragment() {
	vec2 at = ((turned ? vec2(UV.x, 1.0 - UV.y) : UV) + shift) * 256.0;
	float v = mix(clouds(now, at), clouds(next, at), fade);
	ALBEDO = tint.rgb;
	ALPHA = tint.a * (1.0 - pow(248.0 / 255.0, max(0.0, v - 119.0)));
}
"""
const NIGHT := Color8(0, 0, 10)
## Pieces the chapter is not about are dimmed, as the original dims the ones
## its hero is done with.
const DIM := 0.5
const GLOW := Color(0.55, 1.0, 0.45)
const DOT_SECONDS := 0.16
const DOT_STEP := 0.13

## The dialog's title bar and button bar in the menu's 1024 by 768 page, and
## how far each moves out of the picture's way.
const TITLE_BAR := Rect2(112, 84, 800, 28)
const BUTTON_BAR := Rect2(112, 612, 800, 72)
const TITLE_UP := -74.0
const BUTTONS_DOWN := 14.0
const FRAME_SOURCE := Rect2(2, 249, 178, 5)
## Evil Islands' arrows that turn the island while held: source and way.
const TURNS := [[Rect2(81, 55, 48, 48), 1.0], [Rect2(134, 55, 48, 48), -1.0]]
const TURN_SPEED := PI * 0.25
const INK := Color8(0xe4, 0xd7, 0xa7)

var menu: ELFrontMenu
var overlay: ELAllodsCampaignProfile
var chapter := {}
var angle := 0.0
var view: SubViewport
var camera: Camera3D
## Each named thing: {name, node, bright, mats, zone}
var places: Array[Dictionary] = []
var hovered := -1

var _screen: TextureRect
var _pivot: Node3D
var _arrow: Node3D
var _spot := Vector3.ZERO
var _dots: Array[Node3D] = []
var _layers: Array[ShaderMaterial] = []
var _noise: Array[ImageTexture] = []
var _fade := 0.0
var _time := 0.0
var _dragging := false
var _pointer := Vector2.INF
var _turning := 0.0
var _pressed := false
var _turn_boxes: Array[Rect2] = []
var _voices := {}
var _textures := {}
var _rng := RandomNumberGenerator.new()
var _trim: Control
var _frame: Texture2D
var _island_label: Label
var _place_label: Label
var _story: Label

# --- Making it ----------------------------------------------------------------

## The map for the row a menu is about to play, or null in the second game's
## own campaigns and when a piece of the island is missing.
static func make(owner: ELFrontMenu, row: int) -> ELAllodsIslandMap:
	if owner.campaign_data == null or owner.campaign_data.id != ELAllodsCampaignProfile.CAMPAIGN: return null
	var chapters := ELAllodsCampaignProfile.chapters()
	if chapters.is_empty(): return null
	row = clampi(row, 0, chapters.size() - 1)
	var source := ELAllodsCampaignProfile.of(owner.profile)
	if source == null: return null
	for figure: String in [ISLAND, ARROW, BALL, FLAG] + ZONES.keys() + HOUSES.keys():
		if not source.packs.EI.figures.has(figure + ".fig"): return null
	for sheet: String in ["gipatmap", "gipatmapg", "gipatsys", "ingossys"]:
		if not source.packs.EI.textures.has(sheet + ".mmp"): return null
	var map := ELAllodsIslandMap.new()
	map.name = "IslandMap"
	map.menu = owner
	map.overlay = source
	map.chapter = chapters[row]
	map._build(chapters.slice(0, row))
	return map

func _build(past: Array) -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	view = SubViewport.new()
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_4X
	view.anisotropic_filtering_level = Viewport.ANISOTROPY_8X
	view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(view)
	_screen = TextureRect.new()
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_screen.texture = view.get_texture()
	add_child(_screen)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = NIGHT
	view.add_child(world)
	camera = Camera3D.new()
	camera.fov = rad_to_deg(2.0 * atan(0.75 * TAN))
	camera.near = 0.5
	camera.far = 100.0
	view.add_child(camera)
	# Evil Islands looks along +z with y down.
	var space := Node3D.new()
	space.basis = Basis(Vector3.RIGHT, Vector3.DOWN, Vector3.FORWARD)
	view.add_child(space)
	_pivot = Node3D.new()
	_pivot.position = Vector3((MIDDLE.x * 0.0025 - 1.0) * TAN * DISTANCE, (MIDDLE.y * 0.0025 - 0.75) * TAN * DISTANCE, DISTANCE)
	space.add_child(_pivot)
	_turn()

	var here: Dictionary = chapter.get("island", {})
	_figure(ISLAND, "gipatmapg", Vector3.ZERO, 1.0)
	for zone: String in ZONES:
		var bright: bool = zone in here.get("zones", [])
		_name_place(_figure(zone, "gipatmap", Vector3.ZERO, 1.0), ZONES[zone], bright, true)
	for house: String in HOUSES:
		_name_place(_figure(house, "gipatsys", _ground(HOUSES[house][0]), 0.3), HOUSES[house][1], true, false)
	for flag: Array in here.get("flags", []):
		var banner := _figure(FLAG, "ingossys", _ground(Vector2(flag[1], flag[2])), 0.3)
		if _body(banner) != null: (_body(banner).material_override as StandardMaterial3D).albedo_texture = _pale_sheet()
		_paint(banner, FLAGS.get(flag[0], Color.WHITE))
	for row: Dictionary in past:
		for point in _steps(row.get("island", {}).get("route", [])): _paint(_figure(BALL, "gipatsys", point, 0.16), Color(0.5, 0.5, 0.55))
	for point in _steps(here.get("route", [])):
		var dot := _figure(BALL, "gipatsys", point, 0.22)
		dot.visible = false
		_dots.append(dot)
	if here.has("at"):
		_spot = _ground(Vector2(here.at[0], here.at[1]))
		_dots.append(_figure(BALL, "gipatsys", _spot, 0.6))
		_dots[-1].visible = false
		_arrow = _figure(ARROW, "gipatsys", _spot, 0.7)
		_arrow.visible = false
	_build_clouds()
	_build_words()
	for sound: String in ["wind", "zone", "move"]:
		if not overlay.packs.EI.has("sfx"): break
		var stream := ELAudio.decode_wav(overlay.packs.EI.sfx.read("buttons/globalmap/%s.wav" % sound))
		if stream == null: continue
		var player := AudioStreamPlayer.new()
		player.stream = stream
		player.volume_db = linear_to_db(maxf(ELAudio.option_gain(menu._effects_volume(), "el2"), 0.0001)) - 4.0
		if sound != "zone": ELAudio.loop_whole(stream)
		player.autoplay = sound == "wind"
		add_child(player)
		_voices[sound] = player

func _sheet(name: String) -> Texture2D:
	if not _textures.has(name):
		var image := Models.picture(overlay.packs.EI.textures.read(name + ".mmp"))
		if image == null: return null
		if image.is_compressed(): image.decompress()
		if name in FLAT: image.flip_y()
		else: image.generate_mipmaps()
		_textures[name] = ImageTexture.create_from_image(image)
	return _textures[name]

## The banners' sheet without its colours, for the armies' own.
func _pale_sheet() -> Texture2D:
	if not _textures.has("pale"):
		var image := _sheet("ingossys").get_image()
		image.clear_mipmaps()
		image.convert(Image.FORMAT_RGBA8)
		var bytes := image.get_data()
		for i in range(0, bytes.size(), 4):
			var light := mini(255, int(maxi(bytes[i], maxi(bytes[i + 1], bytes[i + 2])) * 1.35))
			for c in 3: bytes[i + c] = light
		image = Image.create_from_data(image.get_width(), image.get_height(), false, Image.FORMAT_RGBA8, bytes)
		image.generate_mipmaps()
		_textures.pale = ImageTexture.create_from_image(image)
	return _textures.pale

func _figure(name: String, sheet: String, at: Vector3, size_factor: float) -> Node3D:
	var place := Node3D.new()
	place.name = name
	place.position = at
	_pivot.add_child(place)
	var figure := Models.figure(overlay.packs.EI.figures.read(name + ".fig"), Vector3.ZERO)
	if figure.is_empty(): return place
	var body := MeshInstance3D.new()
	# From the engine's space back into the island's.
	body.basis = Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN).scaled(Vector3.ONE * size_factor)
	body.mesh = ELFigure.mesh(figure)
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.albedo_texture = _sheet(sheet)
	paint.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	paint.alpha_scissor_threshold = 0.5
	body.material_override = paint
	place.add_child(body)
	return place

static func _body(place: Node3D) -> MeshInstance3D:
	return place.get_child(0) as MeshInstance3D if place.get_child_count() > 0 else null

static func _paint(place: Node3D, color: Color) -> void:
	var body := _body(place)
	if body != null: (body.material_override as StandardMaterial3D).albedo_color = color

func _name_place(node: Node3D, key: String, bright: bool, zone: bool) -> void:
	places.append({"name": overlay.text(key), "node": node, "bright": bright, "zone": zone})
	_light(places.size() - 1)

func _light(index: int) -> void:
	var place := places[index]
	var color := Color.WHITE if place.bright else Color(DIM, DIM, DIM)
	if index == hovered: color = GLOW if place.bright else GLOW * 0.75
	color.a = 1.0
	_paint(place.node, color)

## The point of the island under x, y.
func _ground(at: Vector2) -> Vector3:
	var top := _height(at)
	return Vector3(at.x, at.y, top if top > -INF else 0.25)

func on_island(at: Vector2) -> bool:
	return _height(at) > -INF

func _height(at: Vector2) -> float:
	var top := -INF
	for place in _pivot.get_children():
		if not (str(place.name) == ISLAND or ZONES.has(str(place.name))): continue
		var body := _body(place)
		if body == null: continue
		var back := body.transform.affine_inverse()
		var hit := _hit(body, back * Vector3(at.x, at.y, 9.0), back.basis * Vector3(0, 0, -1))
		if not hit.is_empty(): top = maxf(top, (body.transform * (hit.position as Vector3)).z)
	return top

static func _hit(body: MeshInstance3D, from: Vector3, way: Vector3) -> Dictionary:
	if not body.has_meta("solid"): body.set_meta("solid", body.mesh.generate_triangle_mesh())
	var solid: TriangleMesh = body.get_meta("solid")
	return solid.intersect_ray(from, way.normalized()) if solid != null else {}

## The dots of a way, at even steps over the ground.
func _steps(route: Array) -> Array[Vector3]:
	var result: Array[Vector3] = []
	var left := 0.0
	for index in range(1, route.size()):
		var from := Vector2(route[index - 1][0], route[index - 1][1])
		var to := Vector2(route[index][0], route[index][1])
		var length := from.distance_to(to)
		while left < length:
			result.append(_ground(from.lerp(to, left / length)))
			left += DOT_STEP
		left -= length
	return result

func _build_clouds() -> void:
	_noise = [_noise_frame(), _noise_frame()]
	var shader := Shader.new()
	shader.code = CLOUD_SHADER
	for layer: Array in CLOUDS:
		var sheet := QuadMesh.new()
		sheet.size = Vector2.ONE * CLOUD_SIZE * 1.6
		var body := MeshInstance3D.new()
		body.mesh = sheet
		body.position.z = layer[0]
		body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var paint := ShaderMaterial.new()
		paint.shader = shader
		paint.set_shader_parameter("tint", layer[1])
		paint.set_shader_parameter("turned", layer[4])
		paint.set_shader_parameter("now", _noise[0])
		paint.set_shader_parameter("next", _noise[1])
		body.material_override = paint
		_pivot.add_child(body)
		_layers.append(paint)

## Four grids of smoothed noise, one in each channel.
func _noise_frame() -> ImageTexture:
	var bytes := PackedByteArray()
	bytes.resize(4096)
	for channel in 4:
		var raw := PackedFloat32Array()
		raw.resize(1024)
		for i in 1024: raw[i] = _rng.randf()
		for i in 1024:
			var side := raw[(i - 32) & 1023] + raw[(i - 1) & 1023] + raw[(i + 1) & 1023] + raw[(i + 32) & 1023]
			var corner := raw[(i - 33) & 1023] + raw[(i - 31) & 1023] + raw[(i + 31) & 1023] + raw[(i + 33) & 1023]
			bytes[i * 4 + channel] = int((raw[i] / 4.0 + side / 8.0 + corner / 16.0) * 255.0)
	return ImageTexture.create_from_image(Image.create_from_data(32, 32, false, Image.FORMAT_RGBA8, bytes))

# --- Words and trim -------------------------------------------------------------

func _build_words() -> void:
	_frame = _sheet("saveload") if overlay.packs.EI.textures.has("saveload.mmp") else null
	_trim = Control.new()
	_trim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_trim.draw.connect(_draw_trim)
	add_child(_trim)
	_island_label = _words(17, HORIZONTAL_ALIGNMENT_CENTER)
	_place_label = _words(17, HORIZONTAL_ALIGNMENT_LEFT)
	_story = _words(15, HORIZONTAL_ALIGNMENT_LEFT)
	_story.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_story.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_story.text = overlay.text(str(chapter.get("briefing", "")))
	_say_place()

func _words(size_px: int, align: HorizontalAlignment) -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = align
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", menu.arial_bold if size_px > 15 else menu.arial)
	label.add_theme_font_size_override("font_size", size_px)
	label.add_theme_color_override("font_color", INK)
	label.add_theme_color_override("font_shadow_color", Color.BLACK)
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 1)
	_trim.add_child(label)
	return label

## The island's name, and under it that of the place under the pointer.
func _say_place() -> void:
	_place_label.text = overlay.text(str(chapter.get("island", {}).get("place", "")))
	var named := _arrow != null or hovered >= 0
	_island_label.text = overlay.text("AL_PLACE_GIPATH") + ("\n" + str(places[hovered].name) if hovered >= 0 else "") if named else ""
	_trim.queue_redraw()

## The menu's page fills the window's height; the map fills the window.
func arrange(window: Vector2, page: Vector2, factor: float) -> void:
	scale = Vector2.ONE / factor
	position = -page / factor
	size = window
	view.size = Vector2i(window.max(Vector2(16, 16)).ceil())
	_screen.size = view.size
	_trim.scale = Vector2.ONE * factor
	_trim.position = page
	var left := -page.x / factor
	var right := left + window.x / factor
	# The words stand beside the island where there is room, else under it.
	var wide := right - left >= 1240.0
	_boxes.clear()
	_turn_boxes = [Rect2(right - 116, ELFrontMenu.DESIGN.y - 68, 48, 48), Rect2(right - 68, ELFrontMenu.DESIGN.y - 68, 48, 48)]
	_boxes.append(Rect2(left + 20, 20 if wide else 50, 236, 54))
	_island_label.position = _boxes[0].position
	_island_label.size = _boxes[0].size
	var width := minf(330.0, (right - left - 1024.0) * 0.5 + 160.0) if wide else 700.0
	_story.size = Vector2(width - 28, 0)
	var tall := _story.get_theme_font("font").get_multiline_string_size(_story.text, HORIZONTAL_ALIGNMENT_LEFT, width - 28, 15).y + 8.0
	var box := Rect2(right - width - 20, 62, width, tall + 46) if wide else Rect2(162, BUTTON_BAR.position.y + BUTTONS_DOWN - tall - 52, width, tall + 42)
	_boxes.push_front(box)
	_place_label.position = box.position + Vector2(14, 6)
	_place_label.size = Vector2(width - 28, 26)
	_story.position = box.position + Vector2(14, 34)
	_story.size = Vector2(width - 28, tall)
	_trim.queue_redraw()

var _boxes: Array[Rect2] = []

func _draw_trim() -> void:
	for bar: Array in [[TITLE_BAR, TITLE_UP], [BUTTON_BAR, BUTTONS_DOWN]]:
		for index in range(maxi(menu._frame_after, 0), menu._pieces.size()):
			var piece: Dictionary = menu._pieces[index]
			var part: Rect2 = (piece.rect as Rect2).intersection(bar[0])
			if not part.has_area(): continue
			var source := Rect2(piece.source.position + (part.position - piece.rect.position), part.size)
			_trim.draw_texture_rect_region(menu._backing_sheet(piece.texture), Rect2(part.position + Vector2(0, bar[1]), part.size), source)
	for box in _boxes:
		if box == _boxes[1] and _island_label.text.is_empty(): continue
		_trim.draw_rect(box, Color(0, 0, 0, 0xa0 / 255.0))
		_draw_frame(box.grow(4))

	if _frame != null:
		for index in TURNS.size(): _trim.draw_texture_rect_region(_frame, _turn_boxes[index], TURNS[index][0], Color.WHITE if _turning == TURNS[index][1] else Color(0.85, 0.85, 0.85))

func _draw_frame(box: Rect2) -> void:
	if _frame == null:
		_trim.draw_rect(box, Color(0.43, 0.36, 0.2), false, 2.0)
		return
	var wide := 5.0
	var ways := [[box.position + Vector2(0, wide * 0.5), Vector2(box.end.x, box.position.y + wide * 0.5)],
		[Vector2(box.position.x, box.end.y - wide * 0.5), box.end - Vector2(0, wide * 0.5)],
		[box.position + Vector2(wide * 0.5, 0), Vector2(box.position.x + wide * 0.5, box.end.y)],
		[Vector2(box.end.x - wide * 0.5, box.position.y), box.end - Vector2(wide * 0.5, 0)]]
	var uv := Rect2(FRAME_SOURCE.position / 256.0, FRAME_SOURCE.size / 256.0)
	var corners := PackedVector2Array([uv.position, Vector2(uv.end.x, uv.position.y), uv.end, Vector2(uv.position.x, uv.end.y)])
	for way: Array in ways:
		var side: Vector2 = (way[1] - way[0]).normalized().orthogonal() * wide * 0.5
		_trim.draw_primitive(PackedVector2Array([way[0] - side, way[1] - side, way[1] + side, way[0] + side]),
			PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE]), corners, _frame)

# --- Living -----------------------------------------------------------------------

func _turn() -> void:
	_pivot.basis = Basis(Vector3.RIGHT, TILT) * Basis(Vector3.BACK, angle)

## Held arrows and arrow keys turn the island.
func _hold(way: float) -> void:
	if way == _turning: return
	_turning = way
	if _voices.has("move"): _voices.move.playing = way != 0.0
	_trim.queue_redraw()

func turn_at(at: Vector2) -> float:
	var spot := (at - _trim.position) / _trim.scale
	for index in _turn_boxes.size():
		if _frame != null and _turn_boxes[index].has_point(spot): return TURNS[index][1]
	return 0.0

func arrived() -> bool:
	return _time >= _dots.size() * DOT_SECONDS

func _process(delta: float) -> void:
	_time += delta
	var keys := float(Input.is_key_pressed(KEY_LEFT)) - float(Input.is_key_pressed(KEY_RIGHT)) if get_window().has_focus() else 0.0
	if not _pressed: _hold(keys)
	if _turning != 0.0:
		angle = fposmod(angle + delta * _turning * TURN_SPEED, TAU)
		_turn()
	for index in _dots.size(): _dots[index].visible = _time >= (index + 1) * DOT_SECONDS
	if _arrow != null:
		_arrow.visible = arrived()
		_arrow.position = _spot + Vector3(0, 0, 0.5 - cos(_time * 5.0) * 0.2)
	_fade += delta / CLOUD_SECONDS
	if _fade >= 1.0:
		_fade = fmod(_fade, 1.0)
		_noise = [_noise[1], _noise_frame()]
		for layer in _layers:
			layer.set_shader_parameter("now", _noise[0])
			layer.set_shader_parameter("next", _noise[1])
	for index in _layers.size():
		_layers[index].set_shader_parameter("fade", _fade)
		_layers[index].set_shader_parameter("shift", Vector2(fmod(_time * float(CLOUDS[index][2]), 1.0), CLOUDS[index][3]))
	if _pointer != Vector2.INF and not _dragging:
		_hover(place_at(_pointer))
		_pointer = Vector2.INF

func _hover(index: int) -> void:
	if index == hovered: return
	var before := hovered
	hovered = index
	if before >= 0: _light(before)
	if index >= 0:
		_light(index)
		if _voices.has("zone"): _voices.zone.play()
	_say_place()

## The named place under a point of the window: a house before its zone.
func place_at(at: Vector2) -> int:
	var from := camera.project_ray_origin(at)
	var way := camera.project_ray_normal(at)
	var found := -1
	var least := INF
	for index in places.size():
		var body := _body(places[index].node)
		if body == null: continue
		var back := body.global_transform.affine_inverse()
		var hit := _hit(body, back * from, back.basis * way)
		if hit.is_empty(): continue
		var far := from.distance_to(body.global_transform * (hit.position as Vector3)) - (0.0 if places[index].zone else 5.0)
		if far < least:
			least = far
			found = index
	return found

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		var way := turn_at(event.position) if event.pressed and event.button_index == MOUSE_BUTTON_LEFT else 0.0
		_pressed = way != 0.0
		if _pressed: ELUiSounds.play(menu.profile, ELUiSounds.DEFAULT)
		_hold(way)
		_dragging = event.pressed and not _pressed
		accept_event()
	elif event is InputEventMouseMotion:
		if _dragging:
			angle = fposmod(angle + event.relative.x / 300.0, TAU)
			_turn()
		elif not _pressed: _pointer = event.position

func _notification(what: int) -> void:
	# The menu waits hidden behind a mission, and the wind with it.
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		set_process(is_visible_in_tree())
		if not is_visible_in_tree():
			_pressed = false
			_dragging = false
			if _trim != null: _hold(0.0)
		for sound: String in _voices: _voices[sound].stream_paused = not is_visible_in_tree()
	if what == NOTIFICATION_MOUSE_EXIT and not places.is_empty() and _place_label != null: _hover(-1)
