class_name ELAllodsCampaignCard
extends RefCounted
## The story campaign on the second game's campaign choice: its page is
## authored for one card or for two, so with three each card stands in the
## one-card page's own frame, a little smaller. The page without the Evil
## Islands files is the original one.
const ID := ELAllodsCampaignProfile.CAMPAIGN
const TITLE := {"en": "THE ALLODS", "ru": "АЛЛОДЫ"}
const SCALE := 0.92
const STEP := 252.0
## In the panel's pixels: the authored frame, its picture hole, and clean
## stone to cover the full-size frame with.
const FRAME := Rect2(272, 76, 256, 390)
const STONE := Rect2(8, 76, 256, 390)
const HOLE := Rect2(400, 185, 223, 341)
const ORDER := ["Green", "Red", ID]
const PICTURE := Vector2i(446, 682)
const PORTRAIT := {"clip": "cidle01", "part": "hd", "phase": 0.14, "span": 2.75, "yaw": 24, "pitch": -5, "roll": 2, "y": -0.2, "strength": 1.25}
const FIGURE := {"clip": "cidle01", "phase": 0.14, "span": 1.02, "yaw": 12, "pitch": 6, "y": 0.0}
const INK := Color("4a5f9c")
## Zak in the opening movie of the player's own Evil Islands: he lies on the
## stones, so the card is cut out of the frame at an angle. A movie of another
## length is another cut, and leaves the card to the model.
const MOVIE := "intro.bik"
const MOVIE_FRAMES := 1992
const MOVIE_FRAME := 1647
const MOVIE_SIZE := Vector2i(640, 272)
## The corners the frame does not reach repeat its edge in shadow; the movie's
## daylight is toned down to the painted cards beside it.
const CUT := """
shader_type canvas_item;
const vec2 frame = vec2(640.0, 272.0);
const vec2 middle = vec2(326.0, 112.0);
const float tall = 372.0;
const float turn = 0.62;
uniform sampler2D still : filter_linear, repeat_disable;
void fragment() {
	vec2 card = vec2((UV.x - 0.5) * 446.0 / 682.0, UV.y - 0.5) * tall;
	vec2 at = middle + vec2(card.x * cos(turn) - card.y * sin(turn), card.x * sin(turn) + card.y * cos(turn));
	vec2 beyond = max(max(-at, at - frame), 0.0);
	vec2 inside = frame - abs(frame - abs(at));
	vec3 c = textureLod(still, clamp(inside / frame, 0.002, 0.998), 0.0).rgb;
	c = pow(c, vec3(1.45)) * vec3(1.0, 0.93, 0.84);
	c *= 1.0 - pow(min(max(beyond.x, beyond.y) / 45.0, 1.0), 0.7);
	vec2 off = (UV - vec2(0.5, 0.44)) * vec2(1.15, 1.0);
	c *= 1.0 - smoothstep(0.30, 0.68, length(off)) * 0.88;
	COLOR = vec4(c, 1.0);
}
"""
## Brings the photographed model to the painted cards beside it: brush
## strokes (a Kuwahara filter), deep shadows, one tint and dark edges.
const PAINT := """
shader_type canvas_item;
uniform vec3 shade : source_color = vec3(0.10, 0.12, 0.22);
uniform vec3 glow : source_color = vec3(1.0, 0.86, 0.62);
void fragment() {
	vec3 best = vec3(0.0);
	float least = 1e9;
	for (int q = 0; q < 4; q++) {
		vec2 way = vec2(q % 2 == 0 ? 1.0 : -1.0, q < 2 ? 1.0 : -1.0);
		vec3 sum = vec3(0.0);
		vec3 squares = vec3(0.0);
		for (int y = 0; y <= 4; y++) for (int x = 0; x <= 4; x++) {
			vec3 c = texture(TEXTURE, UV + vec2(float(x), float(y)) * way * TEXTURE_PIXEL_SIZE).rgb;
			sum += c;
			squares += c * c;
		}
		sum /= 25.0;
		float spread = dot(squares / 25.0 - sum * sum, vec3(1.0));
		if (spread < least) { least = spread; best = sum; }
	}
	float light = dot(best, vec3(0.3, 0.59, 0.11));
	light = smoothstep(0.02, 1.12, light);
	vec3 toned = mix(shade * (0.25 + light), glow, light * light);
	vec3 color = mix(best * (0.35 + 0.75 * light), toned, 0.55);
	vec2 off = (UV - vec2(0.5, 0.40)) * vec2(1.25, 1.0);
	color *= 1.0 - smoothstep(0.18, 0.72, length(off)) * 0.88;
	COLOR = vec4(color, 1.0);
}
"""

static var _pictures := {}

## Only when it really opens: a damaged Evil Islands folder leaves the page
## with its own two cards instead of an empty frame.
static func offered(menu: ELFrontMenu) -> bool:
	return menu.edition == "el2" and not menu._campaign_offer and ELAllodsCampaignProfile.installed(menu.profile) and ELAllodsCampaignProfile.of(menu.profile) != null

## The three cards in the form of ELFrontMenu.CARDS.
static func cards(menu: ELFrontMenu) -> Array:
	var result: Array = menu.CARDS.el2.duplicate(true)
	result.append({"id": ID, "name": "SCCenter", "heading": ELAllodsCampaignProfile.say(TITLE, menu.profile), "caption": "SCDesc3"})
	for card: Dictionary in result:
		card.hole = Rect2(HOLE.get_center() - HOLE.size * 0.5 * SCALE + _shift(card.id), HOLE.size)
		card.scale = SCALE
	return result

static func _shift(id: String) -> Vector2:
	return Vector2((ORDER.find(id) - 1) * STEP, 0)

## Where a text of the one-card page goes for card `id`.
static func area(id: String, rect: Rect2) -> Rect2:
	var center := HOLE.get_center() + Vector2(0, (rect.get_center().y - HOLE.get_center().y) * SCALE) + _shift(id)
	return Rect2(center - rect.size * 0.5, rect.size)

## The one-card page's art with its frame repeated for every card.
static func add_frames(menu: ELFrontMenu) -> void:
	var page := menu.shift("SelectCampaign")
	var sheet: Image = _pictures.get("page")
	if sheet == null:
		sheet = Image.create_empty(768, 512, false, Image.FORMAT_RGBA8)
		for piece: Dictionary in menu._pieces:
			if not piece.get("masks", []).has("Type2"): continue
			var tile := ELTexture.readable(menu._backing_sheet(piece.texture).get_image())
			sheet.blit_rect(tile, Rect2i(piece.source), Vector2i(piece.rect.position - page))
		_pictures.page = sheet
	var texture := ImageTexture.create_from_image(sheet)
	menu._pieces.append({"texture": texture, "source": STONE, "rect": Rect2(page + FRAME.position, STONE.size)})
	for id: String in ORDER:
		menu._pieces.append({"texture": texture, "source": FRAME, "rect": Rect2(HOLE.get_center() + (page + FRAME.position - HOLE.get_center()) * SCALE + _shift(id), FRAME.size * SCALE)})

## Zak's picture for the card and his figure for the world map, taken from
## the installed movie and models once a session. `done` gets the texture, and is not
## called without a GPU.
static func picture(menu: ELFrontMenu, small: bool, done: Callable) -> void:
	var key := "figure" if small else "card"
	if not _pictures.has(key):
		var overlay := ELAllodsCampaignProfile.of(menu.profile)
		if overlay == null: return
		var still: Image = null if small else await _still(menu, overlay)
		var image: Image = still if still != null else await ELAllodsStudio.painting(menu, overlay, "D00", Vector2i(160, 240) if small else PICTURE, FIGURE if small else PORTRAIT, Color.TRANSPARENT if small else INK)
		if image == null or image.is_empty(): return
		if small:
			image = image.get_region(image.get_used_rect())
			image.resize(maxi(1, roundi(image.get_width() * 26.0 / image.get_height())), 26, Image.INTERPOLATE_LANCZOS)
		else:
			if still == null: image = await _paint(menu, image, PAINT)
			image.generate_mipmaps()
		_pictures[key] = ImageTexture.create_from_image(image)
	# The screen that asked may be gone by now.
	if done.is_valid(): done.call(_pictures[key])

## The card cut from the movie, or null.
static func _still(menu: ELFrontMenu, overlay: ELAllodsCampaignProfile) -> Image:
	var folder: String = overlay.packs.EI.root
	if folder.get_file().to_lower() == "res": folder = folder.get_base_dir()
	var movies := ELContentLibrary._child(folder, "movies")
	if movies.is_empty(): return null
	folder = folder.path_join(movies)
	for file in DirAccess.get_files_at(folder):
		if file.to_lower() != MOVIE: continue
		var movie := ELBink.new()
		if not movie.open(folder.path_join(file)) or movie.frame_count != MOVIE_FRAMES or Vector2i(movie.width, movie.height) != MOVIE_SIZE: return null
		var from := MOVIE_FRAME
		while from > 0 and not movie.is_keyframe(from): from -= 1
		for index in range(from, MOVIE_FRAME + 1):
			if not movie.decode_frame(movie.frame_data(index)): return null
		return await _paint(menu, Image.create_empty(PICTURE.x, PICTURE.y, false, Image.FORMAT_RGBA8), CUT, movie.rgb_image())
	return null

## `image` through a shader, with `still` as its second picture.
static func _paint(menu: ELFrontMenu, image: Image, code: String, still: Image = null) -> Image:
	var view := SubViewport.new()
	view.size = image.get_size()
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var rect := TextureRect.new()
	rect.texture = ImageTexture.create_from_image(image)
	var paint := ShaderMaterial.new()
	paint.shader = Shader.new()
	paint.shader.code = code
	if still != null: paint.set_shader_parameter("still", ImageTexture.create_from_image(still))
	rect.material = paint
	view.add_child(rect)
	menu.add_child(view)
	await menu.get_tree().process_frame
	await RenderingServer.frame_post_draw
	var result := view.get_texture().get_image()
	view.queue_free()
	return result
