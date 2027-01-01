class_name ELExpeditionLook
extends RefCounted
## The Expedition's shared visual pieces: its inks, plates and glyphs, the
## pictures of relics and opponents, and small readouts built from them.

const INK := Color("ece4d0")
const MUTED := Color("b9ad92")
const GOLD := Color("e0b667")
const TITLE := Color("e6cd9a")
const WARN := Color("f0a384")
const GOOD := Color("a9d39b")
const LIFE := Color("e8766b")
const ETHER := Color("8fd3ff")
const LINE := Color("5e503a")
const FILL := Color("12100df0")
const ROOM := {
	"fight": Color("d59a6a"), "elite": Color("ef7f58"), "event": Color("86bccb"),
	"rest": Color("9fcb8c"), "boss": Color("f3bd5e"), "shop": Color("ead06f"), "treasure": Color("c9a2ea"),
}
const FACTION := {"Red": Color("ed8b74"), "Blue": Color("8fc0ee"), "Green": Color("a5d99a"), "Black": Color("c2a7e6"), "White": Color("efe8da")}
## The Expedition's own items, each with its own picture: travel artifacts,
## relics, then guardians' legacies. A saved battle keeps an artifact's place
## in this list, so add at the end and never reorder.
const ITEMS: Array[String] = [
	"mndp", "unsm", "repr", "prfy", "enlh", "aslt",
	"amber_seed", "silver_scale", "glass_compass", "hunters_badge", "merchant_seal", "travel_rations",
	"pilgrims_flask", "aether_prism", "duelists_crest", "ember_purse", "purifier_stone", "twin_seal",
	"blood_crown", "living_heart", "prismatic_quill", "wayfarer_compass",
	"harmony_fork", "burning_lens", "inkwell", "clan_banner", "elder_mask", "handlers_whistle",
	"war_drum", "ogre_belt", "book_clasp", "restless_hourglass", "echoing_bell", "tomb_lantern",
	"burin", "motley_cover", "ether_pump", "spiked_gauntlet", "beast_collar",
]
## ELProfile.icon_at gives these pictures from here on, above every sheet cell
## of the games (and the runes of ELAllodsProfile).
const ICON_BASE := 90000

static var _serif: Font

static func serif() -> Font:
	if _serif == null:
		var font := SystemFont.new()
		font.font_names = PackedStringArray(["Georgia", "Liberation Serif", "Times New Roman", "Noto Serif", "serif"])
		font.font_weight = 600
		_serif = font
	return _serif

static func plate(fill: Color, border: Color, pad := 10.0, width := 1, radius := 4) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(width)
	style.set_corner_radius_all(radius)
	style.content_margin_left = pad
	style.content_margin_right = pad
	style.content_margin_top = pad * 0.7
	style.content_margin_bottom = pad * 0.7
	return style

static func label(value: String, points: int, ink := INK, wrap := true) -> Label:
	var result := Label.new()
	result.text = value
	result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.add_theme_font_size_override("font_size", points)
	result.add_theme_color_override("font_color", ink)
	return result

## The mark of a card that the item under the pointer works on.
const REACHED := Color("7fe0ff")

static func draw_reached(on: CanvasItem, area: Rect2) -> void:
	on.draw_rect(area.grow(3.0), Color(REACHED, 0.22), false, 4.0)
	on.draw_rect(area, REACHED, false, 2.5)

static func heading(value: String, points: int, ink := TITLE, wrap := true) -> Label:
	var result := label(value, points, ink, wrap)
	result.add_theme_font_override("font", serif())
	result.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	result.add_theme_constant_override("shadow_offset_x", 1)
	result.add_theme_constant_override("shadow_offset_y", 2)
	return result

static func image(texture: Texture2D, side: Vector2, cover := false) -> TextureRect:
	var result := TextureRect.new()
	result.texture = texture
	result.custom_minimum_size = side
	result.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	result.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED if cover else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	result.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return result

static func item_path(id: String) -> String:
	return "res://assets/expedition/item-%s.webp" % id.replace("_", "-")

## The picture of a travel artifact, a relic or a legacy, or null for others.
static func item_icon(id: String) -> Texture2D:
	return load(item_path(id)) if id in ITEMS else null

static func item_index(id: String) -> int:
	return ICON_BASE + ITEMS.find(id) if id in ITEMS else -1

static func item_at(index: int) -> Texture2D:
	return item_icon(ITEMS[index - ICON_BASE]) if index >= ICON_BASE and index < ICON_BASE + ITEMS.size() else null

## The opponent's face from the original portraits, or null.
static func foe_face(profile: ELProfile, foe: Dictionary) -> Texture2D:
	if str(foe.get("shape", "")).is_empty(): return hero_face(profile, str(foe.get("hero", "")))
	var face := int(profile.table("Shapes").get(str(foe.get("shape", "")), {}).get("Face", -1))
	return face_picture(profile, face)

static func face_picture(profile: ELProfile, face: int) -> Texture2D:
	if face < 0: return null
	var picture := profile.portrait(face) as AtlasTexture
	return picture if picture != null and picture.atlas != null else null

static func hero_face(profile: ELProfile, template: String) -> Texture2D:
	return face_picture(profile, int(profile.table("HeroTemplates").get(template, {}).get("Face", -1)))

## The live model of an opponent (a creature by its spell code, a hero by its
## faction's figure), or null where nothing can be rendered.
static func foe_figure(profile: ELProfile, foe: Dictionary) -> ELAutochessFigure:
	if DisplayServer.get_name() == "headless": return null
	var code := str(profile.table("Shapes").get(str(foe.get("shape", "")), {}).get("SpellCode", ""))
	if str(foe.get("kind", "")) == "monster" and profile.table("CombatCreatures").has(code): return figure(profile, code)
	return null

static func figure(profile: ELProfile, code: String, hero := false, scale_group := {}) -> ELAutochessFigure:
	if DisplayServer.get_name() == "headless": return null
	var result := ELAutochessFigure.new()
	result.relative = false
	result.zoom = 0.92
	result.scale_group = scale_group
	if hero: result.show_hero(profile, code)
	else: result.show_code(profile, code)
	if is_instance_valid(result.view): return result
	result.queue_free()
	return null

## A spell's ether cost on a round plate.
static func draw_cost(canvas: CanvasItem, profile: ELProfile, code: String, at: Vector2, radius: float) -> void:
	var cost := ELEncyclopaedia.cost(profile, code)
	var text := "X" if cost < 0 else str(cost)
	canvas.draw_circle(at, radius + 1.5, Color("000000d8"), true, -1.0, true)
	canvas.draw_circle(at, radius, Color("173247"), true, -1.0, true)
	canvas.draw_arc(at, radius - 0.5, 0, TAU, 32, Color("5fb4e0"), 1.5, true)
	var points := int(radius * 1.25)
	var wide := serif().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x
	canvas.draw_string(serif(), at + Vector2(-wide * 0.5, points * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, points, Color("e4f6ff"))

## A portrait cut to a circle, or false where there is none to draw.
static func draw_face(canvas: CanvasItem, face: Texture2D, at: Vector2, radius: float, tint := Color.WHITE) -> bool:
	var atlas := face as AtlasTexture
	if atlas == null or atlas.atlas == null: return false
	var whole := atlas.atlas.get_size()
	var side := atlas.region.size.y
	var middle := atlas.region.get_center()
	var points := PackedVector2Array()
	var places := PackedVector2Array()
	for index in 40:
		var turn := Vector2.from_angle(TAU * index / 40.0)
		points.append(at + turn * radius)
		places.append((middle + turn * side * 0.49) / whole)
	canvas.draw_colored_polygon(points, tint, places, atlas.atlas)
	return true

## The painted emblem of a room, a price or a service. `radius` is half its
## height; `tint` fades or darkens it, its own colours stay.
static func draw_icon(canvas: CanvasItem, kind: String, at: Vector2, radius: float, tint := Color.WHITE) -> void:
	var picture := icon(kind)
	if picture != null: canvas.draw_texture_rect(picture, Rect2(at - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false, tint)

static var _icons := {}

static func icon(kind: String) -> Texture2D:
	# Kept: a canvas draws the texture later and holds no reference to it.
	if not _icons.has(kind):
		var path := "res://assets/expedition/icon-%s.webp" % kind
		_icons[kind] = load(path) if ResourceLoader.exists(path) else null
	return _icons[kind]

## An emblem as a control.
class Sign extends Control:
	var kind := ""

	static func make(sign_kind: String, side: float) -> Sign:
		var result := Sign.new()
		result.kind = sign_kind
		result.custom_minimum_size = Vector2.ONE * side
		result.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		result.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return result

	func _draw() -> void:
		ELExpeditionLook.draw_icon(self, kind, size * 0.5, minf(size.x, size.y) * 0.5)
