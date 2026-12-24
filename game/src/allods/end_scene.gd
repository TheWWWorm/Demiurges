class_name ELAllodsEndScene
extends Node
## The pictures at the end of a mission of the Allods campaign, photographed
## from the player's own figures of Evil Islands.
##
## The scene is exposed many times and added up. Each exposure has one lamp with
## a plain shadow map: the sun or the lamp behind, somewhere within its size, or
## a bit of the sky. The lens stands elsewhere each time. The sum has soft
## shadows, dark corners and a depth of field, and is the same in every
## renderer: one that adds up the lamps itself does so in display values.
const Looks = preload("res://src/allods/looks.gd")
const Scenery = preload("res://src/allods/campaign_scenery.gd")

## How many exposures the sun, the lamp behind, the sky and the glow take.
const SHOTS := {"sun": 28, "rim": 14, "sky": 72, "glow": 22}
const LAMP_FAR := 40.0
## How long the exposures may hold up the loading screen, in milliseconds.
const FRAME := 60

## Places are in units of the duels, a man is about two high. x goes right, z
## to the viewer.
##   actors  [figure, clip, moment 0..1, place, turn in degrees, size, options],
##           with the lowest point at the place unless it "floats"
##   props   [name in campaign_scenery.gd, place, turn, size, options]
##   arms    [weapon, its sheet, place, turn], lying about
const SCENES := {
	"victory": {
		"eye": Vector3(0.4, 0.85, 9.0), "aim": Vector3(0.4, 1.74, 0.0), "view": 24.8, "centre": 0.12,
		"focus": 9.0, "lens": 0.014, "warm": 0.46, "exposure": 1.5,
		"reach": [Vector3(0, 330, 110), Vector3(158, 330, 110), Vector3(200, 275, 150), Vector3(768, 265, 150), Vector3(769, 265, 150), Vector3(770, 265, 150)],
		"leather": Color8(105, 44, 11),
		"sun": [Vector3(-0.95, 0.62, 0.35), Color(1.0, 0.80, 0.52), 3.4, 0.035],
		"rim": [Vector3(0.8, 0.45, -0.7), Color(0.55, 0.72, 1.0), 1.7, 0.08],
		"sky": [Color(0.50, 0.55, 0.70), Color(0.85, 0.50, 0.30), 0.26],
		"fill": Color(0.045, 0.028, 0.02), "face": Color(0.08, 0.055, 0.045),
		"haze": [Color(0.80, 0.43, 0.18, 0.7), 13.0, 60.0],
		"heaven": ["sky02", Color(0.40, 0.46, 0.58), Color(1.0, 0.62, 0.30)],
		"ground": ["stone05", Color(1.0, 0.90, 0.74), Rect2i(0, 40, 103, 180)],
		"stones": [[Vector3(0.4, 0, 3.0), Vector2(3.2, 1.0), 190, Vector2(0.02, 0.15)], [Vector3(0.0, 0, 0.8), Vector2(3.5, 1.6), 80, Vector2(0.03, 0.2)],
			[Vector3(-0.1, 0.0, -0.9), Vector2(1.1, 0.4), 12, Vector2(0.4, 0.8)], [Vector3(1.0, 0, -4.4), Vector2(5.0, 1.4), 60, Vector2(0.2, 0.9)],
			[Vector3(4.6, 1.2, -11.0), Vector2(3.6, 1.6), 70, Vector2(0.7, 3.2)], [Vector3(1.2, 0.0, -11.0), Vector2(3.0, 1.6), 40, Vector2(0.8, 2.6)], [Vector3(-2.2, 0.0, -10.5), Vector2(2.4, 1.6), 30, Vector2(0.6, 2.2)]],
		"actors": [
			["D00-4", "ucast01", 0.6, Vector3(0.0, 0.55, -0.9), 18.0, 1.0, {"weapon": ["sword03", "sw_03.0"]}],
			["IC27", "udeath", 1.0, Vector3(1.7, 0.0, 0.5), -62.0, 2.4, {"paint": {"tint": Color(1.0, 0.72, 0.6)}}],
		],
		"props": [
			["joon_plate_dark", Vector3(-0.6, 0.05, -1.3), 12.0, 1.0, {"paint": {"tint": Color(0.86, 0.66, 0.46)}}],
			["great_arch", Vector3(2.9, 0.9, -8.6), -20.0, 0.42, {"paint": {"tint": Color(0.86, 0.66, 0.46)}}],
			["joon_face_broken", Vector3(-1.0, -0.3, -8.0), 24.0, 0.5, {"paint": {"tint": Color(0.86, 0.66, 0.46)}}],
			["joon_colonnade_broken", Vector3(1.4, 0.0, -5.6), -14.0, 0.8, {"paint": {"tint": Color(0.86, 0.66, 0.46)}}],
			["joon_column_broken", Vector3(3.2, 0.0, -3.0), 25.0, 0.8, {"paint": {"tint": Color(0.86, 0.66, 0.46)}}],
		],
	},
	"defeat": {
		"eye": Vector3(0.4, 1.05, 9.0), "aim": Vector3(0.4, 1.32, 0.0), "view": 22.0, "centre": 0.12,
		"focus": 9.0, "lens": 0.014, "warm": 0.42, "exposure": 2.75, "flat": 0.25, "tile": 0.35,
		"reach": [Vector3(0, 355, 100), Vector3(158, 355, 100), Vector3(190, 310, 120), Vector3(320, 305, 120), Vector3(400, 265, 140), Vector3(768, 255, 150)],
		"leather": Color8(101, 38, 8),
		"sun": [Vector3(-0.7, 0.85, -0.5), Color(1.0, 0.50, 0.16), 4.2, 0.35, 0.8],
		"rim": [Vector3(0.55, 0.8, 0.75), Color(1.0, 0.62, 0.40), 1.5, 0.06],
		"sky": [Color(0.40, 0.30, 0.28), Color(0.85, 0.36, 0.14), 0.30],
		"fill": Color(0.03, 0.014, 0.008), "face": Color(0.09, 0.05, 0.035),
		"haze": [Color(0.30, 0.08, 0.02, 0.8), 11.0, 18.0],
		"heaven": ["sky01", Color(0.05, 0.03, 0.02), Color(0.08, 0.03, 0.01)],
		"ground": ["stones00", Color(0.95, 0.8, 0.66), Rect2i(128, 128, 128, 128)],
		"stones": [[Vector3(0.4, 0, 1.9), Vector2(3.2, 1.2), 130, Vector2(0.02, 0.13)], [Vector3(2.5, 0, -0.25), Vector2(1.9, 0.3), 60, Vector2(0.08, 0.6)], [Vector3(1.15, 0, -0.8), Vector2(0.3, 0.5), 14, Vector2(0.15, 0.6)], [Vector3(-0.3, 0, -3.6), Vector2(3.0, 0.8), 40, Vector2(0.1, 0.4)]],
		"actors": [
			["D00-3", "ucross10", 0.09, Vector3(-0.2, 0.0, 0.9), 42.0, 1.05, {"without": ["rh3.dagger03"], "dim": "rh3"}],
			["IC03", "cidle", 0.33, Vector3(0.42, -0.62, -1.9), -4.0, 1.4, {"floats": true, "paint": {"tint": Color(1.9, 1.6, 1.4)}}],
			["IC30", "ucross01", 0.33, Vector3(1.95, 0.84, -1.0), -68.0, 0.9, {}],
			["IC30", "uhit01", 0.33, Vector3(1.22, 0.0, 1.3), -62.0, 0.74, {}],
		],
		"props": [
			["joon_wall", Vector3(3.15, 0.0, -1.0), 6.0, 1.0, {"paint": {"tint": Color(0.50, 0.40, 0.33), "detail": 3.0}}],
			["joon_column_dark", Vector3(2.75, 0.0, -3.4), 25.0, 0.85, {}],
			["stone_arch", Vector3(0.6, 0.0, -5.4), 0.0, 0.75, {"paint": {"detail": 3.0}}],
			["iron_bars", Vector3(0.6, -1.6, -5.6), 0.0, 1.8, {}],
			["stone_wall", Vector3(-4.6, 0.0, -5.6), 0.0, 1.5, {"paint": {"detail": 3.0}}],
			["stone_wall", Vector3(4.6, 0.0, -6.4), 0.0, 1.5, {"paint": {"detail": 3.0}}],
			["bones", Vector3(0.75, 0.0, 2.0), 70.0, 0.5, {}],
		],
		"arms": [["sword03", "sw_03.0", Vector3(-0.98, 0.1, 1.6), Vector3(3, 70, 42)]],
		"fires": [[Vector3(0.42, 0.0, -1.5), Vector2(1.1, 1.5), 0.4], [Vector3(0.1, 0.0, -1.4), Vector2(0.6, 1.3), 0.4], [Vector3(-0.95, 0.0, -0.7), Vector2(0.7, 0.9), 0.5], [Vector3(-0.45, 0.0, -1.3), Vector2(0.6, 1.2), 0.5], [Vector3(0.2, 0.0, -1.2), Vector2(0.8, 1.15), 0.5], [Vector3(0.7, 0.0, -1.3), Vector2(0.9, 1.0), 0.5], [Vector3(1.05, 0.0, -2.2), Vector2(0.7, 1.3), 0.4], [Vector3(-1.15, 0.0, -0.2), Vector2(0.5, 0.5), 0.4]],
	},
}

## Every surface: the skin enlarged with a soft filter, a fine grain that the
## small skins lack, and light from the scene's lamps.
const SURFACE := """
shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_schlick_ggx, ambient_light_disabled;
uniform sampler2D skin : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint = vec4(1.0);
uniform vec3 fill = vec3(0.0);
uniform vec3 shining = vec3(0.0);
uniform bool glowing = false;
uniform float grain = 0.0;
uniform float grain_size = 60.0;
uniform float tile = 1.0;
uniform float detail = 0.0;
uniform float rough = 0.85;
uniform float shine = 0.25;
uniform float metal = 0.0;
uniform bool cut = true;
uniform vec4 haze = vec4(0.0);
uniform vec2 haze_reach = vec2(20.0, 80.0);
varying vec3 spot;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.1, 0.17, 0.13));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}
float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
float relief(vec3 p) {
	return noise(p) * 0.6 + noise(p * 2.3) * 0.4;
}
vec4 soft(vec2 uv) {
	vec2 size = vec2(textureSize(skin, 0));
	vec2 at = uv * size - 0.5;
	vec2 f = fract(at);
	at -= f;
	vec4 n = vec4(1.0, 2.0, 3.0, 4.0);
	vec4 a = n - f.x;
	vec4 b = n - f.y;
	vec4 sx = a * a * a;
	vec4 sy = b * b * b;
	vec4 wx = vec4(sx.x, sx.y - 4.0 * sx.x, sx.z - 4.0 * sx.y + 6.0 * sx.x, 0.0);
	vec4 wy = vec4(sy.x, sy.y - 4.0 * sy.x, sy.z - 4.0 * sy.y + 6.0 * sy.x, 0.0);
	wx.w = 6.0 - wx.x - wx.y - wx.z;
	wy.w = 6.0 - wy.x - wy.y - wy.z;
	vec4 c = at.xxyy + vec2(-0.5, 1.5).xyxy;
	vec4 s = vec4(wx.xz + wx.yw, wy.xz + wy.yw);
	vec4 o = (c + vec4(wx.yw, wy.yw) / s) / size.xxyy;
	vec2 m = s.xz / (s.xz + s.yw);
	vec2 dx = dFdx(uv);
	vec2 dy = dFdy(uv);
	return mix(mix(textureGrad(skin, o.yw, dx, dy), textureGrad(skin, o.xw, dx, dy), m.x),
		mix(textureGrad(skin, o.yz, dx, dy), textureGrad(skin, o.xz, dx, dy), m.x), m.y);
}
void vertex() {
	spot = VERTEX;
}
void fragment() {
	vec2 uv = UV * tile;
	vec4 color = mix(soft(uv), texture(skin, uv), 0.35);
	// Large things carry the sheet once more at a finer size.
	if (detail > 0.0) color.rgb *= 0.55 + 0.9 * smoothstep(0.0, 0.8, texture(skin, uv.yx * detail).g);
	if (cut && color.a < 0.5) discard;
	vec3 n = normalize(FRONT_FACING ? NORMAL : -NORMAL);
	vec3 at = spot * grain_size;
	float bump = relief(at);
	float blot = noise(at * 0.13);
	if (grain > 0.0) {
		vec3 slope = vec3(relief(at + vec3(0.3, 0, 0)), relief(at + vec3(0, 0.3, 0)), relief(at + vec3(0, 0, 0.3))) - bump;
		slope = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(slope + 1e-6, 0.0)).xyz) * length(slope);
		n = normalize(n - grain * 1.4 * (slope - dot(slope, n) * n));
	}
	NORMAL = n;
	ALBEDO = color.rgb * tint.rgb * (1.0 + grain * (bump - 0.5) * 0.35 + grain * (blot - 0.5) * 0.25);
	ROUGHNESS = rough;
	SPECULAR = shine;
	METALLIC = metal;
	float far = clamp((length(VERTEX) - haze_reach.x) / haze_reach.y, 0.0, 1.0) * haze.a;
	EMISSION = glowing ? ALBEDO * (fill + shining) * (1.0 - far) + haze.rgb * far : vec3(0.0);
	ALBEDO *= glowing ? 0.0 : 1.0 - far;
	if (glowing) SPECULAR = 0.0;
}
"""

## Heads: light creeps round them, and part of it ignores the hard shadow of
## fringe and chin, so that the small painted face stays readable.
const SKIN := """
uniform float open = 0.0;
void light() {
	float turned = clamp((dot(NORMAL, LIGHT) + 0.35) / 1.82, 0.0, 1.0);
	DIFFUSE_LIGHT += turned * mix(ATTENUATION, 1.0, open) * LIGHT_COLOR / PI;
}
"""

## The sky behind everything: the original's sheet between two colours.
const HEAVEN := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform sampler2D sheet : source_color, filter_linear, repeat_enable;
uniform vec3 above : source_color;
uniform vec3 below : source_color;
uniform float power = 1.0;
uniform bool glowing = false;
void fragment() {
	// The sheet is small and packed in blocks: a wide soft sample hides both.
	vec3 clouds = vec3(0.0);
	float all = 0.0;
	for (int y = -3; y <= 3; y++) for (int x = -3; x <= 3; x++) {
		float w = exp(-float(x * x + y * y) / 5.0);
		clouds += w * texture(sheet, vec2(UV.x * 1.3, UV.y * 0.62) + vec2(float(x), float(y)) * 1.1 / vec2(textureSize(sheet, 0))).rgb;
		all += w;
	}
	clouds /= all;
	float light = dot(clouds, vec3(0.3, 0.5, 0.2));
	float low = smoothstep(0.35, 1.0, UV.y);
	vec3 color = mix(above * mix(vec3(light), clouds, 0.35) * 1.5, below * (0.75 + 0.35 * light), low);
	ALBEDO = glowing ? color * power : vec3(0.0);
}
"""

## Flames on a sheet that faces the viewer.
const FLAME := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform float seed = 0.0;
uniform float power = 1.0;
uniform bool glowing = false;
float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
float noise(vec2 x) {
	vec2 i = floor(x);
	vec2 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float cloud(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += a * noise(p);
		p = p * 2.07 + vec2(3.1, 1.7);
		a *= 0.5;
	}
	return v;
}
void fragment() {
	float up = 1.0 - UV.y;
	vec2 at = vec2(UV.x * 5.0 + seed * 7.0, up * 2.4 - seed * 3.0);
	vec2 bend = vec2(cloud(at + 4.0), cloud(at + 9.0)) - 0.5;
	float tongues = cloud(vec2(at.x * 1.6, at.y * 0.75) + bend * 1.9);
	float side = 1.0 - pow(abs(UV.x * 2.0 - 1.0), 2.4);
	float heat = tongues * 1.9 * side - up * 1.15 + 0.12 * side;
	heat = clamp(heat * smoothstep(0.0, 0.08, up) - 0.4 * smoothstep(0.7, 1.0, up), 0.0, 1.0);
	vec3 color = vec3(0.62, 0.10, 0.01) * smoothstep(0.02, 0.4, heat) + vec3(0.35, 0.24, 0.01) * smoothstep(0.3, 0.75, heat) + vec3(0.1, 0.16, 0.05) * smoothstep(0.65, 1.0, heat);
	ALBEDO = glowing ? color * power : vec3(0.0);
}
"""

const AVERAGE := """
shader_type canvas_item;
render_mode blend_add, unshaded;
uniform float share = 1.0;
uniform bool encoded = false;
void fragment() {
	vec3 c = texture(TEXTURE, UV).rgb;
	if (encoded) c = mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
	COLOR = vec4(c * share, 1.0);
}
"""

## The bright parts, spread wide.
const BLOOM := """
shader_type canvas_item;
render_mode blend_disabled, unshaded;
uniform vec2 way = vec2(1.0, 0.0);
uniform float least = 0.0;
void fragment() {
	vec3 sum = vec3(0.0);
	float all = 0.0;
	for (int i = -20; i <= 20; i++) {
		float w = exp(-float(i * i) / 110.0);
		sum += max(texture(TEXTURE, UV + way * float(i)).rgb - least, vec3(0.0)) * w;
		all += w;
	}
	COLOR = vec4(sum / all, 1.0);
}
"""

## From light to paper: the warm brown range of the original's pictures.
const DEVELOP := """
shader_type canvas_item;
render_mode blend_disabled, unshaded;
uniform sampler2D bloom : filter_linear;
uniform float exposure = 1.0;
uniform float warm = 0.35;
uniform float crisp = 1.6;
// The hero's head, x and y, and its radius in the picture's height: hardly sharpened.
uniform vec3 head = vec3(-9.0, -9.0, 0.1);
void fragment() {
	vec2 step = TEXTURE_PIXEL_SIZE;
	vec3 near = texture(TEXTURE, UV + step * vec2(1.2, 0.5)).rgb + texture(TEXTURE, UV + step * vec2(-0.5, 1.2)).rgb
		+ texture(TEXTURE, UV + step * vec2(-1.2, -0.5)).rgb + texture(TEXTURE, UV + step * vec2(0.5, -1.2)).rgb;
	vec3 here = texture(TEXTURE, UV).rgb;
	vec2 away = (UV - head.xy) / vec2(TEXTURE_PIXEL_SIZE.x / TEXTURE_PIXEL_SIZE.y, 1.0) / head.z;
	vec3 c = max(here + (here - near * 0.25) * crisp * mix(0.2, 1.0, smoothstep(0.8, 1.3, length(away))), here * 0.4) * exposure + texture(bloom, UV).rgb * 0.55;
	// Highlights roll off towards yellow instead of breaking off.
	c = 1.0 - exp(-c * 1.35);
	c = pow(c, vec3(1.0 / 2.2));
	c = mix(c, c * c * (3.0 - 2.0 * c), 0.55);
	float light = dot(c, vec3(0.32, 0.53, 0.15));
	vec3 tone = mix(vec3(0.07, 0.015, 0.0), vec3(0.50, 0.21, 0.035), smoothstep(0.0, 0.34, light));
	tone = mix(tone, vec3(0.93, 0.57, 0.18), smoothstep(0.30, 0.66, light));
	tone = mix(tone, vec3(1.0, 0.92, 0.56), smoothstep(0.62, 1.0, light));
	c = mix(c, tone, warm);
	c = clamp(mix(vec3(dot(c, vec3(0.32, 0.53, 0.15))), c, 1.18), 0.0, 1.0);
	COLOR = vec4(c, 1.0);
}
"""

## Lays the picture on the original's page: soft torn edges, and bare leather
## where the original's own scene would show beside the ornament.
const MOUNT := """
shader_type canvas_item;
render_mode blend_disabled, unshaded;
uniform vec2 page;
uniform vec2 corner;
uniform bool wide;
uniform vec3 reach[6];
uniform vec3 leather;
float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
float noise(vec2 x) {
	vec2 i = floor(x);
	vec2 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y) - 0.5;
}
void fragment() {
	// In the 1024 x 768 layout of the original.
	vec2 at = corner + UV * page;
	vec2 edge = vec2(330.0, 110.0);
	for (int i = 0; i < 5; i++) if (at.y >= reach[i].x) edge = mix(reach[i].yz, reach[i + 1].yz, clamp((at.y - reach[i].x) / (reach[i + 1].x - reach[i].x), 0.0, 1.0));
	float torn = 62.0 * noise(at / 60.0) + 36.0 * noise(at / 22.0 + 7.0) + 20.0 * noise(at / 7.0 + 3.0) + 8.0 * noise(at / 2.5);
	vec2 far = wide ? vec2(1200.0, 771.0) : vec2(1024.0, 768.0);
	float top = wide ? at.y + 3.0 : at.y;
	float depth = min(min(top, far.y - at.y), far.x - at.x);
	float shown = smoothstep(edge.x, edge.x + edge.y, at.x + torn) * smoothstep(wide ? 22.0 : 16.0, wide ? 78.0 : 70.0, depth + torn * 0.45);
	float bare = smoothstep(edge.x - 14.0, edge.x + 20.0, at.x) * smoothstep(18.0, wide ? 40.0 : 46.0, depth);
	float thread = 1.0 + 0.16 * (noise(vec2(at.x * 0.09, at.y * 1.3)) + noise(vec2(at.x * 1.3, at.y * 0.09)) + noise(at * 1.1));
	vec3 picture = texture(TEXTURE, UV).rgb * mix(1.0, thread, 0.6);
	vec3 hide = leather * thread * (1.0 + 0.35 * noise(at / 90.0));
	float cover = 1.0 - (1.0 - bare) * (1.0 - shown);
	COLOR = vec4(mix(hide, picture, shown / max(cover, 0.001)), cover);
}
"""

## Size of the pictures kept, twice the widened original's.
const SIZE := Vector2i(2752, 1548)
## Raised when a scene changes, so that kept pictures are taken anew.
const TAKE := 6
## Where the pictures are kept; a check may point it elsewhere.
static var folder := "user://allods"
static var _writing: Array[int] = []

var profile: ELAllodsProfile
var scene := {}
var view: SubViewport
var average: SubViewport
var camera: Camera3D
var taken := 0
var _sheet: TextureRect
var _lamp: SpotLight3D
var _paints: Array[ShaderMaterial] = []
var _heads: Array[ShaderMaterial] = []
var _face: MeshInstance3D
var _plan: Array[Array] = []
var _rng := RandomNumberGenerator.new()
var _surface: Shader
var _skin: Shader
var _flame: Shader
var _noise: FastNoiseLite
var _haze := Color(0, 0, 0, 0)

## The two pictures' files: with the widened page, and on the 4:3 page.
static func path(from: ELAllodsProfile, name: String, wide: bool) -> String:
	return "%s/%s%s-%s.webp" % [folder, name, "-wide" if wide else "", _stamp(from)]

## Other files of Evil Islands, another renderer or a changed scene: new pictures.
static func _stamp(from: ELAllodsProfile) -> String:
	var files: Array = [TAKE, SIZE, RenderingServer.get_current_rendering_method()]
	for archive: String in ["figures", "textures", "redress"]:
		var file: String = str(from.packs.EI.root).path_join(archive + ".res")
		files.append_array([FileAccess.get_size(file), FileAccess.get_modified_time(file)])
	return "%08x" % hash(files)

## The picture kept for `name`, null when there is none.
static func kept(from: ELAllodsProfile, name: String, wide: bool) -> Image:
	_settle()
	var file := path(from, name, wide)
	return Image.load_from_file(file) if _whole(file) else null

## Whether the file is there up to its last byte: a WebP says its length.
static func _whole(file: String) -> bool:
	var stored := FileAccess.open(file, FileAccess.READ)
	if stored == null or stored.get_length() < 64: return false
	if stored.get_buffer(4) != "RIFF".to_ascii_buffer(): return false
	return stored.get_32() + 8 == stored.get_length()

## Takes the pictures that are not there yet. Once for an installation, behind
## a loading screen; without them the original's pictures are shown.
static func prepare(parent: Node, from: ELAllodsProfile, progress := Callable()) -> void:
	if DisplayServer.get_name() == "headless" or not from.packs.has("EI"): return
	_settle()
	var names := SCENES.keys()
	for i in names.size():
		var name: String = names[i]
		if _whole(path(from, name, true)) and _whole(path(from, name, false)): continue
		DirAccess.make_dir_recursive_absolute(folder)
		for old: String in DirAccess.get_files_at(folder):
			if old.begins_with(name + "-") and ".webp" in old: DirAccess.remove_absolute(folder.path_join(old))
		var sheets := await photograph(parent, from, name, SIZE, func(done: float) -> void:
			if progress.is_valid(): progress.call((i + done) / names.size()))
		if sheets.is_empty() or _dark(sheets[true]): continue
		# The map can load meanwhile.
		for wide: bool in sheets: _writing.append(WorkerThreadPool.add_task(_keep.bind(sheets[wide], path(from, name, wide))))

## Under another name until it is whole.
static func _keep(sheet: Image, file: String) -> void:
	if sheet.save_webp(file + ".part", true, 0.92) == OK: DirAccess.rename_absolute(file + ".part", file)

static func _settle() -> void:
	for task in _writing: WorkerThreadPool.wait_for_task_completion(task)
	_writing.clear()

## Whether a driver gave back an empty picture.
static func _dark(image: Image) -> bool:
	var middle := image.get_region(Rect2i(image.get_size() / 2, image.get_size() / 4))
	middle.resize(1, 1, Image.INTERPOLATE_LANCZOS)
	return middle.get_pixel(0, 0).get_luminance() < 0.02

## {true: the picture for the widened page, false: for the 4:3 page}, both
## see-through where the page stays. Empty when something is missing.
static func photograph(parent: Node, from: ELAllodsProfile, name: String, size: Vector2i, progress := Callable()) -> Dictionary:
	if DisplayServer.get_name() == "headless" or not SCENES.has(name) or not from.packs.has("EI"): return {}
	var studio := ELAllodsEndScene.new()
	studio.profile = from
	studio.scene = SCENES[name]
	parent.add_child(studio)
	var sheets := {}
	if studio._build(size):
		# Many exposures to a frame of the screen, which shows only the loading.
		await parent.get_tree().process_frame
		var began := Time.get_ticks_msec()
		for i in studio._plan.size() + 1:
			studio._expose(i - 1)
			RenderingServer.force_draw(false)
			if Time.get_ticks_msec() - began < FRAME: continue
			if progress.is_valid(): progress.call(float(i) / studio._plan.size())
			studio.average.render_target_update_mode = SubViewport.UPDATE_DISABLED
			await parent.get_tree().process_frame
			began = Time.get_ticks_msec()
		sheets = await studio._develop()
	studio.queue_free()
	return sheets

func _build(size: Vector2i) -> bool:
	_rng.seed = 7
	_surface = Shader.new()
	_surface.code = SURFACE
	_skin = Shader.new()
	_skin.code = SURFACE + SKIN
	_flame = Shader.new()
	_flame.code = FLAME
	average = SubViewport.new()
	average.size = size
	average.disable_3d = true
	# Clears to black, not to the project's grey.
	average.transparent_bg = true
	average.use_hdr_2d = true
	average.render_target_clear_mode = SubViewport.CLEAR_MODE_ONCE
	average.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(average)
	view = SubViewport.new()
	view.size = size
	view.own_world_3d = true
	view.use_hdr_2d = true
	view.msaa_3d = Viewport.MSAA_2X
	view.anisotropic_filtering_level = Viewport.ANISOTROPY_16X
	view.positional_shadow_atlas_size = 4096
	view.positional_shadow_atlas_16_bits = false
	for quadrant in 4: view.set_positional_shadow_atlas_quadrant_subdiv(quadrant, Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_DISABLED if quadrant > 0 else Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_1)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	average.add_child(view)
	_sheet = TextureRect.new()
	_sheet.texture = view.get_texture()
	_sheet.size = size
	_sheet.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	var mix := ShaderMaterial.new()
	mix.shader = Shader.new()
	mix.shader.code = AVERAGE
	mix.set_shader_parameter("encoded", RenderingServer.get_current_rendering_method() == "gl_compatibility")
	_sheet.material = mix
	average.add_child(_sheet)

	camera = Camera3D.new()
	var air := Environment.new()
	air.background_mode = Environment.BG_COLOR
	air.background_color = Color.BLACK
	air.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	camera.environment = air
	camera.near = 0.2
	camera.far = 400.0
	view.add_child(camera)
	camera.look_at_from_position(scene.eye, scene.aim)
	_haze = scene.haze[0]
	_hang_lamp()
	for kind: String in SHOTS: for i in int(SHOTS[kind]): _plan.append([kind, i])
	if not _heaven(): return false
	if not _ground(): return false
	for row: Array in scene.actors:
		if not _actor(row): return false
	for row: Array in scene.props:
		if not _prop(row): return false
	for row: Array in scene.get("arms", []):
		var arm := _weapon(row[0], row[1])
		if arm == null: return false
		arm.position = row[2]
		arm.rotation_degrees = row[3]
		view.add_child(arm)
	for row: Array in scene.get("fires", []): _fire(row)
	return true

func _hang_lamp() -> void:
	var lamp := SpotLight3D.new()
	lamp.spot_range = LAMP_FAR * 2.0
	lamp.spot_attenuation = 0.0
	lamp.spot_angle = 17.0
	lamp.spot_angle_attenuation = 0.01
	lamp.shadow_enabled = true
	lamp.shadow_bias = 0.002
	lamp.shadow_normal_bias = 0.5
	lamp.shadow_blur = 0.0
	view.add_child(lamp)
	_lamp = lamp

func _paint(texture: Texture2D, options := {}) -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = _surface
	paint.set_shader_parameter("skin", texture)
	paint.set_shader_parameter("fill", scene.fill)
	paint.set_shader_parameter("haze", _haze)
	paint.set_shader_parameter("haze_reach", Vector2(scene.haze[1], scene.haze[2]))
	for key: String in options: paint.set_shader_parameter(key, options[key])
	_paints.append(paint)
	return paint

## A sheet, or the part `piece` of it made to repeat by mirroring it.
func _picture(name: String, piece := Rect2i()) -> Texture2D:
	var image := ELAllodsModels.picture(profile.packs.EI.textures.read(name + ".mmp"))
	if image == null: return null
	image = ELTexture.readable(image)
	if piece.has_area():
		var one := image.get_region(piece)
		one.clear_mipmaps()
		image = Image.create_empty(piece.size.x * 2, piece.size.y * 2, false, one.get_format())
		for corner in 4:
			image.blit_rect(one, Rect2i(Vector2i.ZERO, piece.size), Vector2i(corner % 2, corner / 2) * piece.size)
			one.flip_x()
			if corner == 1: one.flip_y()
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

func _heaven() -> bool:
	var sheet := _picture(scene.heaven[0])
	if sheet == null: return false
	var wall := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(230, 80)
	wall.mesh = quad
	wall.position = Vector3(0, 32, -120)
	var paint := ShaderMaterial.new()
	paint.shader = Shader.new()
	paint.shader.code = HEAVEN
	paint.set_shader_parameter("sheet", sheet)
	paint.set_shader_parameter("above", scene.heaven[1])
	paint.set_shader_parameter("below", scene.heaven[2])
	wall.material_override = paint
	_paints.append(paint)
	wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.add_child(wall)
	return true

## Uneven ground in the skin of the original's rocks.
func _ground() -> bool:
	var skin := _picture(scene.ground[0], scene.ground[2])
	if skin == null: return false
	_noise = FastNoiseLite.new()
	_noise.seed = 4
	_noise.frequency = 0.05
	_noise.fractal_octaves = 5
	_stones(skin)
	var side := 220
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	for z in side + 1:
		for x in side + 1:
			var along := float(x) / side * 2.0 - 1.0
			var deep := float(z) / side
			var at := Vector2(along * (6.0 + 60.0 * deep * deep), 9.0 - 100.0 * deep * deep - 12.0 * deep)
			vertices.append(Vector3(at.x, _rise(at), at.y))
			uvs.append(at * float(scene.get("tile", 0.16)))
	var indices := PackedInt32Array()
	for z in side:
		for x in side:
			var i := z * (side + 1) + x
			indices.append_array([i, i + side + 1, i + 1, i + 1, i + side + 1, i + side + 2])
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in vertices.size():
		tool.set_uv(uvs[i])
		tool.add_vertex(vertices[i])
	for i in indices: tool.add_index(i)
	tool.generate_normals()
	var body := MeshInstance3D.new()
	body.mesh = tool.commit()
	body.material_override = _paint(skin, {"tint": scene.ground[1], "grain": 1.0, "grain_size": 14.0, "cut": false, "rough": 0.95})
	view.add_child(body)
	return true

## The ground's height there; "flat" makes a floor of it.
func _rise(at: Vector2) -> float:
	var rise := _noise.get_noise_2d(at.x * 3.0, at.y * 3.0) * 0.22 + _noise.get_noise_2d(at.x * 14.0, at.y * 14.0) * 0.05
	return rise * float(scene.get("flat", 1.0)) + maxf(0.0, -at.y - 14.0) * 0.03

## Broken rock lying about: balls cut flat at random.
func _stones(skin: Texture2D) -> void:
	# The sheet and the grain keep about one size on rocks of any size.
	var paints: Array[ShaderMaterial] = []
	for i in 3: paints.append(_paint(skin, {"tint": scene.ground[1], "grain": 1.0, "grain_size": [18.0, 26.0, 60.0][i], "tile": [1.0, 2.0, 5.0][i], "detail": [0.0, 2.7, 2.7][i], "cut": false, "rough": 0.95}))
	var rough := FastNoiseLite.new()
	rough.seed = 9
	rough.frequency = 1.6
	rough.fractal_octaves = 4
	var kinds: Array[ArrayMesh] = []
	for kind in 9:
		var cuts: Array[Vector4] = []
		for cut in 13:
			var way := Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn()).normalized()
			cuts.append(Vector4(way.x, way.y, way.z, _rng.randf_range(0.5, 0.95)))
		var ball := SphereMesh.new()
		ball.radial_segments = 72
		ball.rings = 40
		var arrays := ball.get_mesh_arrays()
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tool.set_smooth_group(-1)
		for i in vertices.size():
			var way := vertices[i].normalized()
			var far := 1.0
			for cut in cuts:
				var toward := way.dot(Vector3(cut.x, cut.y, cut.z))
				if toward > 0.05: far = minf(far, cut.w / toward)
			vertices[i] = way * (far + rough.get_noise_3dv(way * 1.0 + Vector3(kind * 3.0, 0, 0)) * 0.16)
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for t in range(0, indices.size(), 3):
			var a := vertices[indices[t]]
			var b := vertices[indices[t + 1]]
			var c := vertices[indices[t + 2]]
			var side := (b - a).cross(c - a).abs()
			for point: Vector3 in [a, b, c]:
				var flat := Vector2(point.x, point.y)
				if side.x > side.y and side.x > side.z: flat = Vector2(point.z, point.y)
				elif side.y > side.z: flat = Vector2(point.x, point.z)
				tool.set_uv(flat * 0.35 + Vector2(kind * 0.13, kind * 0.37))
				tool.add_vertex(point)
		tool.generate_normals()
		kinds.append(tool.commit())
	for field: Array in scene.get("stones", []):
		for i in int(field[2]):
			var stone := MeshInstance3D.new()
			stone.mesh = kinds[_rng.randi() % kinds.size()]
			var size := lerpf(field[3].x, field[3].y, pow(_rng.randf(), 2.5))
			stone.position = field[0] + Vector3(_rng.randfn() * field[1].x * 0.5, size * 0.28, _rng.randfn() * field[1].y * 0.5)
			stone.position.y += _rise(Vector2(stone.position.x, stone.position.z))
			stone.basis = Basis.from_euler(Vector3(_rng.randf(), _rng.randf() * TAU, _rng.randf())).scaled(Vector3(1.0, 0.7, 0.9) * size)
			stone.material_override = paints[0 if size < 0.3 else 1 if size < 1.0 else 2]
			view.add_child(stone)

func _actor(row: Array) -> bool:
	var key: String = row[0]
	if not Looks.ACTORS.has(key) or not profile.packs.has(ELAllodsModels.folder(key)): return false
	var figure := ELModel.new()
	var template := "island_" + key.to_lower()
	if not figure.build(profile, template, template, template + "-kit" if Looks.ACTORS[key].has("second") else ""):
		figure.free()
		return false
	view.add_child(figure)
	var clips: ELAllodsModels = figure._animations
	var name := "still_" + str(row[1])
	if clips.source.has(row[1]): clips.entries[name] = row[1]
	figure.play(name)
	figure.playing = false
	figure.set_process(false)
	figure.apply_frame((figure.clip_frames() - 1) * float(row[2]))
	clips.entries.erase(name)
	figure.clips.erase(name)
	var place := Node3D.new()
	view.add_child(place)
	place.position = row[3]
	place.rotation_degrees.y = row[4]
	place.scale = Vector3.ONE * float(row[5])
	var options: Dictionary = row[6]
	var low := INF
	var paints := {}
	for part: String in figure.parts:
		var node: MeshInstance3D = figure.parts[part]
		if node.mesh == null or part in options.get("without", []): continue
		if "." in part and options.has("weapon") and part.begins_with("rh3."):
			var arm := _weapon(options.weapon[0], options.weapon[1], key)
			if arm == null: return false
			arm.transform = node.transform
			place.add_child(arm)
			continue
		var held: bool = "." in part and not part.begins_with("hr.")
		var mesh := _still(node)
		if mesh == null: continue
		var body := MeshInstance3D.new()
		body.mesh = mesh if held else _rounded(mesh, 4, 0.4 if part == "hd" else 0.75)
		body.transform = node.transform
		if not held:
			for surface in mesh.get_surface_count():
				for point: Vector3 in mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]: low = minf(low, (node.transform * point).y)
		var worn := node.material_override as StandardMaterial3D
		if worn == null: worn = node.get_surface_override_material(0) as StandardMaterial3D
		if worn == null: continue
		var head: bool = part.begins_with("hd") or part.begins_with("hr.")
		var dim: bool = part == options.get("dim", "")
		var look := [worn.albedo_texture, held, head, dim]
		if not paints.has(look):
			# No grain on the living: it would pit the skin like stone.
			paints[look] = _paint(worn.albedo_texture, {"rough": 0.35 if held else 0.8, "shine": 0.6 if held else 0.3, "metal": 0.35 if held else 0.0}.merged(options.get("paint", {}), true))
			if dim: paints[look].set_shader_parameter("tint", Color(0.62, 0.58, 0.55))
			if head and key.begins_with("D"):
				if part == "hd": _face = body
				paints[look].shader = _skin
				paints[look].set_shader_parameter("shining", scene.face)
				_heads.append(paints[look])
		body.material_override = paints[look]
		place.add_child(body)
	if low < INF and not options.get("floats", false): place.position.y -= low * float(row[5])
	figure.queue_free()
	return true

## A weapon of the people of Evil Islands by itself.
func _weapon(part: String, sheet: String, key := "D00") -> MeshInstance3D:
	var skin := _picture(sheet)
	var packed: PackedByteArray = ELArchive.from_bytes(profile.packs.EI.figures.read("unhuma.mod")).read("rh3." + part)
	if skin == null or packed.is_empty(): return null
	var form: Array = Looks.ACTORS[key].shape
	var arm := MeshInstance3D.new()
	arm.mesh = ELFigure.mesh(ELAllodsModels.figure(packed, Vector3(form[0], form[1], form[2])))
	arm.material_override = _paint(skin, {"grain": 0.1, "grain_size": 95.0, "rough": 0.3, "shine": 0.7, "metal": 0.5})
	return arm

## A part's mesh as its clip has bent it, wings and tails among them.
static func _still(node: MeshInstance3D) -> ArrayMesh:
	var mesh := node.mesh as ArrayMesh
	if mesh == null or mesh.get_surface_count() == 0: return null
	return node.bake_mesh_from_current_blend_shape_mix() if mesh.get_blend_shape_count() > 0 else mesh

func _prop(row: Array) -> bool:
	var name: String = row[0]
	if not Scenery.load_art(profile, [Scenery.PREFIX + name]).is_empty(): return false
	var resources: Dictionary = profile.model_resources[ELArchive.key(Scenery._figure_name(name))]
	var skin: Texture2D = profile._textures[ELArchive.key("TerrainObjects/" + Scenery._skin(name))]
	var options: Dictionary = row[4]
	var body := MeshInstance3D.new()
	body.mesh = resources.meshes["base/body"]
	body.position = row[1]
	body.rotation_degrees = Vector3(0, row[2], 0) if not options.has("lean") else Vector3(options.lean.x, row[2], options.lean.y)
	body.scale = Vector3.ONE * float(row[3])
	body.material_override = _paint(skin, {"grain": 1.5, "grain_size": 20.0, "rough": 0.9}.merged(options.get("paint", {}), true))
	view.add_child(body)
	return true

## The mesh with every triangle bent after its corners' normals, so the
## outline of a figure made for a small screen is round.
static func _rounded(mesh: ArrayMesh, steps := 4, bend_by := 0.75) -> ArrayMesh:
	var arrays := mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	if indices.is_empty(): for i in vertices.size(): indices.append(i)
	# Corners that share a place bend alike, or the surface would tear.
	var joined := {}
	for i in vertices.size():
		var key := vertices[i].snapped(Vector3.ONE * 0.0005)
		joined[key] = joined.get(key, Vector3.ZERO) + normals[i]
	var bend := PackedVector3Array()
	for i in vertices.size():
		var sum: Vector3 = joined[vertices[i].snapped(Vector3.ONE * 0.0005)]
		bend.append(sum.normalized() if sum.length() > 0.2 else Vector3.ZERO)
	var points := PackedVector3Array()
	var ways := PackedVector3Array()
	var places := PackedVector2Array()
	var order := PackedInt32Array()
	for t in range(0, indices.size(), 3):
		var a := indices[t]
		var b := indices[t + 1]
		var c := indices[t + 2]
		var pa := vertices[a]
		var pb := vertices[b]
		var pc := vertices[c]
		var first := points.size()
		for i in steps + 1:
			for j in steps + 1 - i:
				var v := float(i) / steps
				var w := float(j) / steps
				var u := 1.0 - v - w
				var flat := pa * u + pb * v + pc * w
				# Phong tessellation: the point as seen from each corner's plane.
				var bent := (flat - bend[a] * (flat - pa).dot(bend[a])) * u + (flat - bend[b] * (flat - pb).dot(bend[b])) * v + (flat - bend[c] * (flat - pc).dot(bend[c])) * w
				points.append(flat.lerp(bent, bend_by))
				ways.append((normals[a] * u + normals[b] * v + normals[c] * w).normalized())
				places.append(uvs[a] * u + uvs[b] * v + uvs[c] * w)
		var row := first
		for i in steps:
			var wide := steps + 1 - i
			for j in wide - 1:
				order.append_array([row + j, row + wide + j, row + j + 1])
				if j < wide - 2: order.append_array([row + j + 1, row + wide + j, row + wide + j + 1])
			row += wide
	var result := ArrayMesh.new()
	var built := []
	built.resize(Mesh.ARRAY_MAX)
	built[Mesh.ARRAY_VERTEX] = points
	built[Mesh.ARRAY_NORMAL] = ways
	built[Mesh.ARRAY_TEX_UV] = places
	built[Mesh.ARRAY_INDEX] = order
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, built)
	return result

## A few sheets of flames, one behind the other.
func _fire(row: Array) -> void:
	for i in 4:
		var sheet := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = row[1] * _rng.randf_range(0.8, 1.1)
		sheet.mesh = quad
		sheet.position = row[0] + Vector3(_rng.randf_range(-0.2, 0.2) * quad.size.x, quad.size.y * 0.5, (i - 1.5) * 0.18)
		sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var paint := ShaderMaterial.new()
		paint.shader = _flame
		paint.set_shader_parameter("seed", _rng.randf() * 10.0)
		paint.set_shader_parameter("power", row[2])
		sheet.material_override = paint
		_paints.append(paint)
		view.add_child(sheet)

func _aim_lamp(lamp: SpotLight3D, from: Vector3, spread: float) -> void:
	var way := (from.normalized() + Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn()) * spread).normalized()
	var middle: Vector3 = scene.get("lit", Vector3(0.5, 1.0, -1.5))
	lamp.spot_angle = 17.0
	lamp.spot_range = LAMP_FAR * 2.0
	lamp.spot_attenuation = 0.0
	lamp.look_at_from_position(middle + way * LAMP_FAR, middle, Vector3.UP if absf(way.y) < 0.99 else Vector3.RIGHT)

## One exposure of the plan. -1 only fills the shadow map and is not kept.
func _expose(index: int) -> void:
	var kind: String = _plan[maxi(index, 0)][0]
	var turn: int = _plan[maxi(index, 0)][1]
	var count: int = SHOTS[kind]
	var glowing := kind == "glow"
	if turn == 0: for paint in _paints: paint.set_shader_parameter("glowing", glowing)
	_lamp.visible = not glowing
	# A near fire fades with the way, which `open` would undo.
	for paint in _heads: paint.set_shader_parameter("open", 0.65 if kind != "sun" or scene.sun.size() < 5 else 0.0)
	if kind == "sky":
		# Even over the half of the world above the ground.
		var up := (turn + 0.5) / count
		var side := sqrt(1.0 - up * up)
		var way := TAU * fposmod(turn * 0.6180339887, 1.0)
		_aim_lamp(_lamp, Vector3(cos(way) * side, up, sin(way) * side), 0.0)
		_lamp.light_color = (scene.sky[1] as Color).lerp(scene.sky[0], sqrt(up))
		_lamp.light_energy = scene.sky[2] * 2.0
	elif not glowing and scene[kind].size() > 4:
		# A fire: near, and as big as its flames.
		var at: Vector3 = scene[kind][0] + Vector3(_halton(turn, 2) - 0.5, _halton(turn, 3) - 0.5, _halton(turn, 5) - 0.5) * 2.0 * float(scene[kind][3])
		_lamp.look_at_from_position(at, scene.get("lit", Vector3(0.7, 0.8, 0.0)))
		_lamp.spot_angle = 80.0
		_lamp.spot_range = 9.0
		_lamp.spot_attenuation = scene[kind][4]
		_lamp.light_color = scene[kind][1]
		_lamp.light_energy = scene[kind][2]
	elif not glowing:
		_aim_lamp(_lamp, scene[kind][0], scene[kind][3])
		_lamp.light_color = scene[kind][1]
		_lamp.light_energy = scene[kind][2]
	var place := Vector2(_halton(turn, 2), _halton(turn, 3)) - Vector2(0.5, 0.5)
	place /= Vector2(view.size)
	var angle := TAU * fposmod(turn * 0.6180339887 + 0.37, 1.0)
	var lens := Vector2(cos(angle), sin(angle)) * sqrt((turn + 0.5) / count) * float(scene.lens)
	var tall: float = 2.0 * camera.near * tan(deg_to_rad(scene.view) * 0.5)
	var wide := tall * view.size.x / view.size.y
	camera.look_at_from_position(scene.eye, scene.aim)
	camera.position += camera.basis * Vector3(lens.x, lens.y, 0)
	camera.set_frustum(tall, Vector2((place.x - float(scene.centre)) * wide, place.y * tall) - lens * camera.near / float(scene.focus), camera.near, camera.far)
	# Drawn within the frame, before the tree passes new places on.
	camera.force_update_transform()
	_lamp.force_update_transform()
	average.render_target_update_mode = SubViewport.UPDATE_ALWAYS if index >= 0 else SubViewport.UPDATE_DISABLED
	(_sheet.material as ShaderMaterial).set_shader_parameter("share", 1.0 / count)

static func _halton(index: int, base: int) -> float:
	var result := 0.0
	var part := 1.0
	var left := index + 1
	while left > 0:
		part /= base
		result += part * (left % base)
		left /= base
	return result

func _develop() -> Dictionary:
	average.render_target_update_mode = SubViewport.UPDATE_DISABLED
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var small := Vector2i(average.size.x / 6, average.size.y / 6)
	var across := _pass(average.get_texture(), small, BLOOM, {"way": Vector2(1.0 / small.x, 0), "least": 0.55})
	var down := _pass(across.get_texture(), small, BLOOM, {"way": Vector2(0, 1.0 / small.y)})
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var last := _pass(average.get_texture(), average.size, DEVELOP, {"bloom": down.get_texture(), "warm": scene.get("warm", 0.35), "exposure": scene.get("exposure", 1.0), "head": _head()}, false)
	var one := float(average.size.x) / 1376.0
	var values := {"reach": PackedVector3Array(scene.reach), "leather": scene.leather, "page": Vector2(1376, 774), "corner": Vector2(-176, -3), "wide": true}
	var whole := _pass(last.get_texture(), average.size, MOUNT, values, false)
	var narrow := _pass(last.get_texture(), Vector2i(Vector2(1024, 768) * one), MOUNT, values.merged({"wide": false}, true), false)
	var sheet: TextureRect = narrow.get_child(0)
	sheet.size = average.size
	sheet.position = Vector2(-176, -3) * one
	for i in 3: await RenderingServer.frame_post_draw
	return {true: whole.get_texture().get_image(), false: narrow.get_texture().get_image()}

## Where the hero's head is in the picture, and how big.
func _head() -> Vector3:
	if _face == null: return Vector3(-9, -9, 0.1)
	var box := _face.global_transform * _face.get_aabb()
	var middle := camera.unproject_position(box.get_center())
	var side := camera.unproject_position(box.get_center() + camera.basis.x * box.get_longest_axis_size() * 0.8)
	return Vector3(middle.x / view.size.x, middle.y / view.size.y, middle.distance_to(side) / view.size.y)

func _pass(from: Texture2D, size: Vector2i, code: String, values: Dictionary, light := true) -> SubViewport:
	var room := SubViewport.new()
	room.size = size
	room.disable_3d = true
	room.use_hdr_2d = light
	room.transparent_bg = true
	room.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(room)
	var sheet := TextureRect.new()
	sheet.texture = from
	sheet.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sheet.size = size
	var paint := ShaderMaterial.new()
	paint.shader = Shader.new()
	paint.shader.code = code
	for key: String in values: paint.set_shader_parameter(key, values[key])
	sheet.material = paint
	room.add_child(sheet)
	return room
