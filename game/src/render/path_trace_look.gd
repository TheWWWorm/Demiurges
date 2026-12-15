extends RefCounted
## This game's look on the shared path tracer (res://addons/godot_pathtracer,
## whose README lists the hooks; change it in its own repository): how its sky,
## sun, lamps, painted scenery, metal, lava and thin cards are lit, and how the
## traced light relights the lit raster. ELPathTracing fills frame.user[] and
## the lights in, in the order read here.
##
## The raster stays lit while tracing (its environment and lights are read by
## the game all the time), so the composite divides its light out again rather
## than follow the addon's raster contract.

const USER_VEC4 := 7
const USER_TEXTURES := 3   # the lava's radiance, the fog masks it lies under
const DEFORM_VEC4 := 5

## Tuning of the addon's programs.
const DEFINES := """
#define PT_RECTS 0
#define PT_SPOTS 0
#define PT_REUSE_FALLOFF 1
#define PT_WORLD_UV 0
#define PT_FINISH_MAPS 0
// Blended glow cards need the addon's soft opacity test on bounce rays.
#define PT_SOFT_CARDS 1
// Fullbright hits already provided their entire contribution as emission.
#define PT_STOP_BLACK 1
#define BOUNCE_REACH 60.0
// A traced tree, re-posed only now and then, can stand a little off the
// raster's: left untraced, such pixels flickered on moving foliage.
#define MATCH_FAR(d) max(0.25, 0.005 * (d))
// Bounces are lit by the effects without shadows, and not clamped.
#define LAMP_BOUNCE_SHADOWS 0
#define INDIRECT_CLAMP 1e6
// Light that moves on (a spell) cuts the history short, but the arena's
// torches and a figure's glow only flicker in place: counted, their light shimmered.
#define PT_SECONDARY_LAMP_HISTORY
#define EFFECT_CHANGE 0.15
#define EFFECT_FLOOR 0.2
// No reflections but metal's own (metal_shine), which the surface's light holds.
// The short history beside a spell leaves noise the usual strength kept.
#define FILTER_STRENGTH 20.0
"""

## frame.user[], and what the rays and the composite share.
const COMMON := """
#define DM_BACKDROP frame.user[0].rgb      // an arena's backdrop colour
#define SKY_SHARE frame.user[0].w          // how much of the ambient light the sky keeps
#define DM_GAIN frame.user[1].x            // painted scenery's linear gain: the time of day
#define DM_LIGHT_LIMIT frame.user[1].y     // the brightest light arena scenery takes
#define DM_DUSK frame.user[1].z            // how far a map's night has come
#define DM_SHADE_LIFT frame.user[1].w
#define DM_LAVA_MAP frame.user[2].xy       // authored map size in world units; zero without lava
#define DM_LAVA_FOG frame.user[3]          // fog cells, fade, enabled
#define DM_EDGE frame.user[4]              // an arena's radii start and end, endpoint gain, outdoors
#define DM_LOCAL_X frame.user[5]           // world to arena
#define DM_LOCAL_Z frame.user[6]

// What the composite has to know of a surface (PtSurface.tag).
const float TAG_LIT = 1.0;
const float TAG_SCENERY = 3.0;   // an arena's, its raster sun limited
const float TAG_GROUND = 4.0;    // a map's terrain, drawn in its plain colours
const float TAG_PAINTED = 5.0;   // a map's, its light painted on
const float TAG_LAVA = 6.0;
const float TAG_RASTER = 7.0;    // stays as drawn

const vec3 LUMINANCE = vec3(0.2126, 0.7152, 0.0722);

// The raster's sun: Lambert without the 1/pi Godot removes from directional
// energy, with scenery capped at the light limit.
vec3 sun_term(float n_dot_l, bool scenery) {
	if (frame.sun_color.w < 0.5) return vec3(0.0);
	vec3 sun = frame.sun_color.rgb * max(n_dot_l, 0.0);
	if (scenery) sun = min(sun, max(vec3(DM_LIGHT_LIMIT) - frame.ambient.rgb, vec3(0.0)));
	return sun;
}
"""

const HOOKS := COMMON + """
// The game's own word of a slot: ELPathTracing.SURFACE_*.
#define SURFACE_SCENERY 2u
#define SURFACE_GROUND 4u
#define SURFACE_FULLBRIGHT 64u
#define SURFACE_UNLIT_SHADOWED 8192u
#define SURFACE_METAL 16384u
#define SURFACE_THIN 32768u
#define SURFACE_ARENA_RECEIVER 131072u
#define SURFACE_NIGHT_WINDOWS 262144u
uint surface_word(uint slot) { return slot == NO_SLOT ? 0u : slots[slot].more.z; }
bool is_fullbright(uint word) { return (word & (SURFACE_FULLBRIGHT | SURFACE_UNLIT_SHADOWED)) == SURFACE_FULLBRIGHT; }

// Separate contributions already counted by the diffuse path.
vec3 dm_sky_received = vec3(0.0);
vec3 dm_glow = vec3(0.0);          // light of glowing surfaces and lava the bounces met
int dm_hits = 0;
bool dm_sun_ray = false;           // the next shadow ray is the pixel's own to the sun
float dm_through = 1.0;            // what thin cards on it left of the sun
float dm_receiver = 0.0;           // the pixel's own surface: 1 the map's ground, 2 a figure; 0 a bounce
float dm_metal = 0.0;              // how metallic the pixel is
float dm_reflect = 0.0;            // how far its metal reflection ray went (guides)

float arena_edge_factor(vec3 point) {
	if (DM_EDGE.w < 0.5 || DM_EDGE.z >= 1.0) return 1.0;
	vec4 world = vec4(point, 1.0);
	float radius = length(vec2(dot(DM_LOCAL_X, world), dot(DM_LOCAL_Z, world)));
	return mix(1.0, DM_EDGE.z, smoothstep(DM_EDGE.x, DM_EDGE.y, radius));
}

// -- sky and sun ---------------------------------------------------------------

// The flat raster ambient becomes a sky: blue overhead and brightest low
// around the horizon, as hazy daylight is, so upright figures and walls
// facing away from the sun still see plenty of it; almost nothing from below.
// The maps light sky and sun about equally, which flattens everything;
// daylight is mostly sun. So the sky keeps SKY_SHARE of the ambient, and the
// sun takes over the rest on open, level ground, which stays as bright and
// keeps the colour the map gave it. Shade, walls and anything under cover
// lose that share and turn cool, lit by what they face. A clear sky still
// lights open shade at a fifth or so of full sun; a smaller share left
// figures with their backs to the sun nearly black.
const vec3 SKY_TINT = vec3(0.58, 0.86, 1.80);
const float ZENITH = 1.0, HORIZON = 1.4, GROUND = 0.08;

vec3 sky_light(vec3 direction) {
	if (direction.y <= 0.0) return frame.ambient.rgb * GROUND * SKY_SHARE;
	float h = sqrt(direction.y);
	return frame.ambient.rgb * SKY_SHARE * mix(HORIZON, ZENITH, h) * mix(vec3(1.0), SKY_TINT / dot(SKY_TINT, LUMINANCE), h);
}

// What a mirror sees past the scene. An arena stands inside a painted
// backdrop ring (not traced): low, a reflection shows the backdrop's own
// colour, and above the ring a sky of the backdrop's hue, so armour under a
// sea of lava shines orange, not daylight white. Elsewhere, the sky.
vec3 surroundings(vec3 direction) {
	vec3 backdrop = DM_BACKDROP;
	float bright = dot(backdrop, LUMINANCE);
	if (bright <= 1e-4 || direction.y <= 0.0) return sky_light(direction);
	// A backdrop painted nearly black has no hue to speak of.
	vec3 above = mix(sky_light(direction), backdrop / bright * dot(sky_light(direction), LUMINANCE), smoothstep(0.005, 0.03, bright));
	return mix(backdrop, above, smoothstep(0.35, 0.7, direction.y));
}

// What the sky gives open, level ground: sky_light() over the cosine-weighted
// hemisphere (with h = sqrt(cos), E[h] = 4/5 and E[h^2] = 2/3).
vec3 sky_on_level() {
	vec3 tint = SKY_TINT / dot(SKY_TINT, LUMINANCE) - 1.0;
	vec3 mean = HORIZON + 0.8 * ((ZENITH - HORIZON) + HORIZON * tint) + (2.0 / 3.0) * (ZENITH - HORIZON) * tint;
	return frame.ambient.rgb * SKY_SHARE * mean;
}

// Arena scenery caps its raster sun (painted light is already in its
// textures), which would flatten the sun's share again. The traced sun keeps
// its full cosine falloff and is scaled so open, level ground receives what
// the raster gave it there: the capped sun plus the ambient the sky gave up.
// Its colour is what that ground needs besides the blue sky to come out in
// the raster's light colour: so the sun still reads warm against the cool
// shade, but the ground keeps the colour the map lights it with. A fixed
// warm tint on the sun (neutral map light on the ice and snow fields too)
// turned snow and ice cream-coloured.
vec3 traced_sun(float n_dot_l, bool scenery) {
	if (frame.sun_color.w < 0.5) return vec3(0.0);
	float level = max(frame.sun_direction.y, 0.35);
	vec3 shown = sun_term(level, scenery);
	float bright = dot(shown, LUMINANCE) + (1.0 - SKY_SHARE) * dot(frame.ambient.rgb, LUMINANCE);
	vec3 colour = max(shown + frame.ambient.rgb - sky_on_level(), vec3(0.0));
	colour = dot(colour, LUMINANCE) > 1e-4 ? colour / dot(colour, LUMINANCE) : frame.sun_color.rgb / max(dot(frame.sun_color.rgb, LUMINANCE), 1e-4);
	return colour * bright * max(n_dot_l, 0.0) / level;
}

// A direction to a random point of the sun's disc.
vec3 sunwards(inout uint state) {
	vec3 sun = frame.sun_direction.xyz, t, b;
	basis(sun, t, b);
	float r = sqrt(random(state)) * frame.sun_direction.w, phi = 6.2831853 * random(state);
	return normalize(sun + (t * cos(phi) + b * sin(phi)) * r);
}

#define PT_HOOK_SKY
vec3 pt_hook_sky(vec3 direction, bool mirrored) {
	vec3 light = sky_light(direction);
	if (!mirrored) dm_sky_received += pt_path_weight * light;
	return light;
}

#define PT_HOOK_SUN
vec3 pt_hook_sun(float n_dot_l, uint slot) {
	vec3 light = traced_sun(n_dot_l, (surface_word(slot) & SURFACE_SCENERY) != 0u);
	if (dm_sun_ray) light *= dm_through;
	dm_sun_ray = false;
	return light;
}

// Feather and hair cards let the sun's light through by their coverage at a
// coarse mip, not by the cut at single texels: overlapping feather cards cast
// that cut on each other as fine, binary specks that changed with every frame
// of a wing's motion.
const float CARD_SHADOW_LOD = 3.0;

#define PT_HOOK_OPEN
bool pt_hook_open(Slot look, vec3 p) {
	if (!dm_sun_ray || !payload.shadow_ray || (look.more.z & SURFACE_THIN) == 0u || (look.geometry.z & SLOT_ALPHA) == 0u) return false;
	float coverage = surface_albedo(look, payload.uv, CARD_SHADOW_LOD).a;
	dm_through *= 1.0 - smoothstep(look.tint.a - 0.25, look.tint.a + 0.25, coverage);
	return dm_through >= 0.1;
}

// -- lamps ---------------------------------------------------------------------

// A light's record: place, radius; colour, reach; then for a spell's light
// (lights[light * 4 + 3].y above 0, above 1 a fire) its extent in x.
//
// Light falls off as Godot's point lights: a smooth window to the reach, over
// distance. A spell's falls off with the distance squared, as light from a
// small source does, giving its full colour at SPELL_LAMP_REFERENCE (over a
// metre). Closer than its own size or SPELL_NEAREST it gives no more: a low
// glow burned white spots into the ground beneath it. Fallen off as the
// raster lamp is, it lit the ground several metres off nearly as much as
// beside it: no pool around a spell, and the shadow a figure threw from it
// hardly showed.
const float SPELL_LAMP_REFERENCE = 2.5;
const float SPELL_NEAREST = 1.2;

// Compare the same signal on both sides of a change, even after the
// last fire goes out. Each fire counts once, independent of the shadow
// ray's random choice. Collect the unshadowed irradiance for rolloff
// at the same point and with the same falloff as the lamp selection.
#define PT_HOOK_LAMP_HISTORY
float dm_expected = 0.0;
float pt_hook_lamp_history(vec4 extra, float level) {
	dm_expected += level;
	// Ordinary spells track brightness where no moving fire dominates.
	// Keep them separate from the fire's brightness and colour signal.
	return extra.y > 1.5 ? level : (extra.y > 0.5 ? -level : 0.0);
}

#define PT_HOOK_FALLOFF
float pt_hook_falloff(uint light, float d) {
	float reach = lights[light * 4u + 1u].w;
	vec4 extra = lights[light * 4u + 3u];
	float x = d / max(reach, 1e-4);
	x *= x;
	x = clamp(1.0 - x * x, 0.0, 1.0);
	// A map node's lamp (extra.y below 0): the terrain shader already adds it
	// to the ground, under the mist, as the original does; a figure takes it
	// evenly through its reach, as from the raster lamp. Traced like other
	// lamps, its dark violet or blue hardly showed on sunlit ground (#457).
	if (extra.y < -0.5) return dm_receiver == 1.0 ? 0.0 : (dm_receiver == 2.0 ? x * x : x * x / max(d, lights[light * 4u].w));
	if (extra.y < 0.5) return x * x / max(d, lights[light * 4u].w);
	float near = SPELL_LAMP_REFERENCE / max(d, max(extra.x, SPELL_NEAREST));
	return x * x * near * near;
}

// The effects' light is rolled off before its shadows take it away: past
// EFFECT_LIGHT_KNEE (a spell's light a little over a metre away) towards
// EFFECT_LIGHT_ROOM more. Lamps crowding one place (a wall of fire, several
// spells at once) summed past what the composite can show, which then
// brought the light and a figure's shadow in it to the same brightness.
const float EFFECT_LIGHT_KNEE = 3.0;
const float EFFECT_LIGHT_ROOM = 3.0;

#define PT_HOOK_LAMPS
vec3 pt_hook_lamps(vec3 received, float level) {
	float expected = dm_expected;
	if (expected <= EFFECT_LIGHT_KNEE) return received;
	return received * (EFFECT_LIGHT_KNEE + EFFECT_LIGHT_ROOM * (1.0 - exp(-(expected - EFFECT_LIGHT_KNEE) / EFFECT_LIGHT_ROOM))) / expected;
}

// -- lava ----------------------------------------------------------------------

// Same corner interpolation and diagonal choice as adventure_fog.gdshaderinc.
// Hidden lava must neither remain bright nor illuminate revealed neighbours.
const int LAVA_FOG_DIAGONALS[16] = int[](0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 0, 0, 0, 0, 1, 0);
float lava_visibility(vec2 point) {
	if (DM_LAVA_FOG.w < 0.5) return 1.0;
	ivec2 base = ivec2(floor(point));
	vec2 local = point - vec2(base);
	ivec2 offsets[4] = ivec2[](ivec2(0, 0), ivec2(1, 0), ivec2(1, 1), ivec2(0, 1));
	float a[4];
	float target[4];
	for (int i = 0; i < 4; i++) {
		ivec2 at = clamp(base + offsets[i], ivec2(0), ivec2(DM_LAVA_FOG.xy));
		float from = texelFetch(user_textures[1], at, 0).r;
		target[i] = texelFetch(user_textures[2], at, 0).r;
		a[i] = from + clamp(target[i] - from, -DM_LAVA_FOG.z, DM_LAVA_FOG.z);
	}
	int mask = 0;
	for (int pass = 0; pass < 2 && mask == 0; pass++) {
		float level = pass == 0 ? 254.5 / 255.0 : 0.5 / 255.0;
		mask = (target[0] >= level ? 8 : 0) + (target[1] >= level ? 4 : 0)
			+ (target[2] >= level ? 1 : 0) + (target[3] >= level ? 2 : 0);
	}
	float s = local.x, t = local.y;
	float fog;
	if (LAVA_FOG_DIAGONALS[mask] == 0) {
		fog = s >= t ? a[0] + s * (a[1] - a[0]) + t * (a[2] - a[1])
			: a[0] + t * (a[3] - a[0]) + s * (a[2] - a[3]);
	} else {
		fog = s + t <= 1.0 ? a[0] + s * (a[1] - a[0]) + t * (a[3] - a[0])
			: a[2] + (1.0 - s) * (a[3] - a[2]) + (1.0 - t) * (a[1] - a[2]);
	}
	return clamp(1.0 - fog, 0.0, 1.0);
}

// The authored lava map: premultiplied radiance, stored sRGB, and coverage.
vec4 lava_texel(ivec2 at) {
	vec4 c = texelFetch(user_textures[0], clamp(at, ivec2(0), textureSize(user_textures[0], 0) - 1), 0);
	c.rgb = mix(pow((c.rgb + 0.055) / 1.055, vec3(2.4)), c.rgb / 12.92, lessThanEqual(c.rgb, vec3(0.04045)));
	return c;
}

float window_gain(uint word) {
	return (word & SURFACE_NIGHT_WINDOWS) != 0u ? 1.0 - smoothstep(0.15, 0.65, DM_GAIN) : 1.0;
}

vec4 ground_emission(uint word, vec3 point) {
	if ((word & SURFACE_GROUND) == 0u || any(lessThanEqual(DM_LAVA_MAP, vec2(0.0)))) return vec4(0.0);
	vec2 north = vec2(point.x, -point.z);
	vec2 uv = north / DM_LAVA_MAP;
	if (any(lessThan(uv, vec2(0.0))) || any(greaterThan(uv, vec2(1.0)))) return vec4(0.0);
	vec2 at = uv * vec2(textureSize(user_textures[0], 0)) - 0.5;
	ivec2 base = ivec2(floor(at));
	vec2 f = at - vec2(base);
	vec4 emission = mix(mix(lava_texel(base), lava_texel(base + ivec2(1, 0)), f.x),
		mix(lava_texel(base + ivec2(0, 1)), lava_texel(base + ivec2(1, 1)), f.x), f.y);
	if (emission.a <= 0.0) return vec4(0.0);
	return emission * lava_visibility(north * 0.5);
}

// -- metal ---------------------------------------------------------------------

// Metal (ELFigure.metal_material): how metallic its grey and gold texels
// are and its GGX width (roughness 0.4, squared twice). The raster colour
// the composite relights is not darker for being metallic: what the raster
// takes from metal's diffuse (ELFigure.METAL_METALLIC) its sky reflection
// gives back, so a metal texel comes out about as bright as matte paint.
// Undoing a darkening that is not there made masked texels two to three
// times too bright under the tracer (blown highlights, a gold cast), and the
// matte texels of the same plate (its painted shading) read as dark blotches.
const float METALNESS = 0.85;
const float METAL_ROUGHNESS = 0.4;
const float METAL_A2 = 0.0256;
// The darkest metal's reflection may make a texel, as a share of the light
// its paint gets as a matte surface. Armour faces the camera, so its mirror
// direction runs low, into the arena's backdrop colour; in a dark arena
// (Black.001's misty swamp) that left the masked texels of a plate nearly
// black beside their matte neighbours: dark blotches on helmets and
// breastplates. The paint already carries the plate's shading.
const float METAL_SHADE_FLOOR = 0.75;

// Where a texel is painted as metal: low saturation at a mid to high value,
// or a bright gold (as ELFigure._painted_metal judges it).
float metal_mask(vec3 c) {
	float high = max(c.r, max(c.g, c.b));
	float low = min(c.r, min(c.g, c.b));
	float saturation = high <= 0.0 ? 0.0 : (high - low) / high;
	float grey = smoothstep(0.38, 0.18, saturation) * smoothstep(0.15, 0.35, high);
	float hue = 0.0;
	if (high > low) {
		float d = high - low;
		if (high == c.r) hue = mod((c.g - c.b) / d, 6.0);
		else if (high == c.g) hue = (c.b - c.r) / d + 2.0;
		else hue = (c.r - c.g) / d + 4.0;
		hue /= 6.0;
	}
	float gold = smoothstep(0.45, 0.65, high) * (1.0 - smoothstep(0.02, 0.06, abs(hue - 0.12))) * smoothstep(0.25, 0.4, saturation);
	return max(grey, gold);
}

// How metallic a metal surface's texel is: its mask (ELMetalMasks,
// in the emission layer's place), else judged from its colour.
float metal_texels(Slot look, vec2 uv) {
	if ((look.geometry.z & SLOT_EMISSION) == 0u && look.geometry.w != NO_TEXTURE)
		return sample_layer(look.geometry.w, uv, 0.0, look.geometry.z).r;
	return metal_mask(surface_albedo(look, uv, 0.0).rgb);
}

float metal_d(float n_dot_h) {
	float d = n_dot_h * n_dot_h * (METAL_A2 - 1.0) + 1.0;
	return METAL_A2 / (3.14159265 * d * d);
}

float metal_g1(float n_dot_x) {
	return 2.0 * n_dot_x / (n_dot_x + sqrt(METAL_A2 + (1.0 - METAL_A2) * n_dot_x * n_dot_x));
}

// A GGX microfacet normal around n.
vec3 metal_half(vec3 n, inout uint state) {
	float u = random(state), phi = 6.2831853 * random(state);
	float cos_t = sqrt((1.0 - u) / (1.0 + (METAL_A2 - 1.0) * u));
	float sin_t = sqrt(max(0.0, 1.0 - cos_t * cos_t));
	vec3 t, b;
	basis(n, t, b);
	return normalize(t * sin_t * cos(phi) + b * sin_t * sin(phi) + n * cos_t);
}

// Metal's glossy light: the sun's highlight (metal_highlight) and one
// reflection of the sky or the scene, each hit lit by the sun. The composite
// multiplies by the raster colour, which stands in for metal's
// albedo-tinted reflectance.
vec3 metal_highlight(PtSurface s) {
	vec3 sun = frame.sun_direction.xyz;
	float n_dot_v = max(dot(s.normal, s.view), 1e-3), n_dot_l = dot(s.normal, sun);
	if (n_dot_l <= 0.0) return vec3(0.0);
	vec3 h = normalize(sun + s.view);
	return traced_sun(1.0, false) * metal_d(max(dot(s.normal, h), 0.0)) * metal_g1(n_dot_v) * metal_g1(n_dot_l) / (4.0 * n_dot_v);
}

vec3 metal_reflection(vec3 origin, PtSurface s, inout uint state) {
	vec3 normal = s.normal, v = s.view, sun = frame.sun_direction.xyz;
	float n_dot_v = max(dot(normal, v), 1e-3);
	vec3 h = metal_half(normal, state);
	vec3 r = reflect(-v, h);
	float n_dot_r = dot(normal, r);
	if (n_dot_r <= 0.0 || dot(s.geometric_normal, r) <= 0.0) return vec3(0.0);
	float weight = min(metal_g1(n_dot_v) * metal_g1(n_dot_r) * max(dot(v, h), 1e-3) / (n_dot_v * max(dot(normal, h), 1e-3)), 2.0);
	Payload seen = closest(origin, r, 60.0, RAY_ALL | RAY_GLOW, gl_RayFlagsNoneEXT, false);
	dm_reflect = seen.found != 0u ? seen.distance : 60.0;
	if (seen.found == 0u) return surroundings(r) * weight;
	uint slot = instance_slot(seen.instance);
	Slot look = slots[slot];
	vec3 colour = bounce_colour(look, seen.uv, 2.0) * float(instance_byte(seen.instance)) / 255.0;
	// Unlit map scenery carries painted light, not emission. Its material
	// flag also identifies it here, so it cannot illuminate night as a lamp.
	if (is_fullbright(look.more.z)) return colour * weight;
	vec3 at = origin + r * seen.distance;
	if ((look.more.z & SURFACE_ARENA_RECEIVER) != 0u) colour *= arena_edge_factor(at);
	vec4 lava = ground_emission(look.more.z, at);
	vec3 incoming = frame.ambient.rgb * SKY_SHARE * 0.6;
	float seen_n_dot_l = dot(seen.normal, sun);
	if (seen_n_dot_l > 0.0 && frame.sun_color.w > 0.5 && !occluded(at + seen.normal * 0.03, sun, 200.0, RAY_SUN))
		incoming += pt_hook_sun(seen_n_dot_l, slot);
	return (colour * incoming * (1.0 - lava.a) + surface_emission(look, seen.uv, 0.0) * window_gain(look.more.z) + lava.rgb) * weight;
}

// -- surfaces ------------------------------------------------------------------

// The share of the sun a thin card passes to its far side.
const float THIN_TRANSMISSION = 0.5;

#define PT_HOOK_SURFACE
void pt_hook_surface(inout PtSurface s) {
	uint word = surface_word(s.slot);
	s.emission *= window_gain(word);
	vec4 lava = ground_emission(word, s.position);
	if ((word & SURFACE_FULLBRIGHT) != 0u) s.tag = (word & SURFACE_UNLIT_SHADOWED) != 0u ? TAG_PAINTED : TAG_RASTER;
	else if ((word & SURFACE_GROUND) != 0u) s.tag = TAG_GROUND;
	else s.tag = (word & SURFACE_SCENERY) != 0u ? TAG_SCENERY : TAG_LIT;
	if (lava.a > 0.0) {
		// The composite keeps this share of the current animated raster
		// texel, rather than the lava map's first frame.
		s.tag = TAG_LAVA;
		s.emission = vec3(lava.a);
	}
	dm_expected = 0.0;
	dm_receiver = s.tag == TAG_GROUND || s.tag == TAG_PAINTED || s.tag == TAG_LAVA ? 1.0 : (s.tag == TAG_LIT ? 2.0 : 0.0);
	// A feather or hair card lit from behind passes part of the sun through
	// (seen from there, its side away from the sun). Lit only from the
	// front, a flapping wing's cards turned from full sun to deep shade
	// each time they swung past edge-on to the sun.
	if ((word & SURFACE_THIN) != 0u) s.through = THIN_TRANSMISSION;
	dm_sun_ray = s.tag != TAG_PAINTED && frame.sun_color.w > 0.5 && (s.through > 0.0 || dot(s.normal, frame.sun_direction.xyz) > 0.0);
}

// Unlit map scenery keeps its authored colour in the sun. Where the traced
// sun is blocked, it darkens by as much as the sky alone lights level ground
// compared with sun and sky, so a plant's shadow also falls on the plant. It
// receives the lamps besides.
#define PT_HOOK_SHADE
bool pt_hook_shade(PtSurface s, vec3 origin, uint mask, inout uint state, out vec3 light) {
	light = vec3(0.0);
	// What the traced scene does not hold keeps its raster light.
	if (s.fallback) return true;
	if (s.tag != TAG_PAINTED) return false;
	float shadow = 1.0;
	if (frame.sun_color.w > 0.5) {
		vec3 towards = sunwards(state);
		pt_seen_sun = 1.0;
		if (occluded(s.position + towards * (0.02 + s.distance * 0.001), towards, 200.0, RAY_SUN)) {
			float shade = dot(frame.ambient.rgb, LUMINANCE) * SKY_SHARE;
			float open = dot(traced_sun(max(frame.sun_direction.y, 0.0), false), LUMINANCE) + shade;
			shadow = clamp(shade / max(open, 1e-4), 0.0, 1.0);
			pt_seen_sun = 0.0;
		}
	}
	vec3 unused;
	light = vec3(DM_GAIN) * shadow + point_light(origin, s.normal, mask, state, pt_seen_lamps, s.view, 0.0, 0.04, unused);
	return true;
}

#define PT_HOOK_MIRROR
vec3 pt_hook_mirror(PtSurface s, vec3 origin, uint mask, inout uint state) {
	if (s.fallback || (surface_word(s.slot) & SURFACE_METAL) == 0u) return vec3(0.0);
	dm_metal = metal_texels(slots[s.slot], s.uv) * METALNESS;
	if (dm_metal <= 0.0) return vec3(0.0);
	bool sun_ray = dm_sun_ray;
	dm_sun_ray = false;
	vec3 seen = metal_reflection(origin, s, state);
	dm_sun_ray = sun_ray;
	return seen;
}

#define PT_HOOK_HIT
void pt_hook_hit(inout PtHit h) {
	uint word = surface_word(h.slot);
	h.emission *= window_gain(word);
	h.albedo *= float(h.instance_byte) / 255.0;
	if (is_fullbright(word)) {
		h.emission = h.albedo;
		h.albedo = vec3(0.0);
	} else {
		if ((word & SURFACE_ARENA_RECEIVER) != 0u) h.albedo *= arena_edge_factor(h.position);
		vec4 lava = ground_emission(word, h.position);
		h.emission += lava.rgb;
		h.albedo *= 1.0 - lava.a;
	}
	// Use the very same weight as the tracer, including Russian roulette.
	dm_glow += pt_path_weight * h.emission;
	dm_expected = 0.0;
	dm_receiver = 0.0;
	dm_hits++;
	if (dm_hits == BOUNCES) dm_sky_received += pt_path_weight * h.albedo * frame.ambient.rgb * frame.ambient.w;
}

// Painted arena scenery already carries its daylight: sun and sky may
// pass the raster's limit only a little, or sunlit slopes wash out.
const float SCENERY_HEADROOM = 1.1;

// What DLSS Ray Reconstruction is told of a surface (path_trace_reconstruction.gd):
// metal shines by its own reflection (pt_hook_mirror), the rest is matte.
#define PT_HOOK_GUIDES
vec4 pt_hook_guides(PtSurface s, vec4 material) {
	if (dm_metal <= 0.0) return vec4(1.0, 0.0, 0.0, 0.0);
	return vec4(METAL_ROUGHNESS, dm_metal, 1.0, dm_reflect);
}

#define PT_HOOK_LIGHTING
vec3 pt_hook_lighting(PtSurface s, PtLight light) {
	if (s.fallback || s.tag == TAG_PAINTED) return vec3(0.0);
	uint word = surface_word(s.slot);
	vec3 lighting = light.sun + max(light.indirect - dm_glow, vec3(0.0));
	// A small unresolved sky contribution keeps ordinary map figures
	// legible in deep night shade. Its hemisphere follows the surface:
	// upward faces see sky, undersides keep the dim ground contribution.
	// Top up sky alone; direct moonlight, lamps and emission keep their
	// complete contribution. Terrain and painted scenery retain shadows.
	if (s.tag == TAG_LIT && DM_DUSK > 0.0) {
		vec3 hemisphere = mix(sky_light(vec3(0.0, -1.0, 0.0)), sky_on_level(), clamp(s.normal.y * 0.5 + 0.5, 0.0, 1.0));
		lighting += max(hemisphere * DM_DUSK - dm_sky_received, vec3(0.0));
	}
	if (dm_metal > 0.0) {
		vec3 shine = light.mirrored;
		if (dot(light.sun, vec3(1.0)) > 0.0) shine += metal_highlight(s);
		lighting = mix(lighting, max(shine, lighting * METAL_SHADE_FLOOR), dm_metal);
	}
	if (s.tag == TAG_SCENERY) {
		float peak = max(max(lighting.r, lighting.g), lighting.b);
		lighting *= min(1.0, SCENERY_HEADROOM * DM_LIGHT_LIMIT / max(peak, 1e-4));
	}
	// Effect light comes on top, uncapped.
	return lighting + light.lamps + dm_glow;
}
"""

## The relighting: reflected colour * traced / raster lighting, plus emission.
const COMPOSITE_HOOKS := COMMON + """
// Traced light against the raster's, through a tone curve as eyes or a
// camera take daylight: shade (a ratio below 1) is lifted and full daylight
// and anything brighter, such as spell light, pass unchanged. The curve meets
// the identity smoothly at 1, so nothing ends brighter than in the sun.
// It eases off with a weaker sky and at night, without lifting darkness as
// if the camera were still viewing daylight.
vec3 exposed(vec3 ratio) {
	float q = dot(ratio, LUMINANCE);
	if (q <= 0.0 || q >= 1.0) return ratio;
	return ratio * (1.0 + DM_SHADE_LIFT * (1.0 - q) * (1.0 - q));
}

// A surface lit past its raster colour (spell light, mostly) rolls off above
// SURFACE_KNEE (or its own painted brightness, if higher) towards
// SURFACE_CEILING, as in Demiurges 0.30.2: grass, sand, stone and a figure's
// skin take a spell's light nearly whole, and a figure beside a summoning
// flash lights up on that side. Only the light added past the raster colour
// is scaled down, so the texture and its colours stay under it (scaling the
// whole colour, or easing each channel off below white, dulled the sunlit
// sand of the desert arenas). Snow and ice stand near white in the raster:
// with that room the same light burned them white and past the bloom
// threshold, so paint brighter than BRIGHT_PAINT keeps only BRIGHT_ROOM over
// its own brightness, and a spell tints it instead. Shade (a ratio below 1)
// passes unchanged.
const float SURFACE_KNEE = 0.75;
const float SURFACE_CEILING = 1.1;
const vec2 BRIGHT_PAINT = vec2(0.5, 0.8);
const float BRIGHT_ROOM = 0.06;
vec3 shouldered(vec3 painted, vec3 ratio) {
	vec3 lit = painted * ratio;
	vec3 base = painted * min(ratio, vec3(1.0));
	float y = dot(lit, LUMINANCE);
	float paint = dot(painted, LUMINANCE);
	float knee = max(paint, SURFACE_KNEE);
	float room = mix(max(SURFACE_CEILING - knee, 0.05), BRIGHT_ROOM, smoothstep(BRIGHT_PAINT.x, BRIGHT_PAINT.y, paint));
	if (y <= knee) return lit;
	float goal = knee + room * (1.0 - exp(-(y - knee) / room));
	float floor_y = dot(base, LUMINANCE);
	float added = y - floor_y;
	if (added <= 1e-5) return lit;
	float kept = clamp((goal - floor_y) / added, 0.0, 1.0);
	return base + (lit - base) * kept;
}

// The light the raster drew a surface in. The adventure ground already draws
// at full texture colour when the raster shadow map is off; painted map
// objects receive their gain in their raster material.
vec3 raster_light(float tag, vec3 normal) {
	if (tag == TAG_PAINTED) return vec3(DM_GAIN);
	if (tag == TAG_GROUND || tag == TAG_LAVA) return vec3(1.0);
	return frame.ambient.rgb + sun_term(dot(normal, frame.sun_direction.xyz), tag == TAG_SCENERY);
}

#define PT_HOOK_COMPOSITE
vec3 pt_hook_composite(PtPixel p) {
	if (p.tag < 0.5 || p.tag == TAG_RASTER) return p.raster;
	vec3 emission = p.tag == TAG_LAVA ? p.raster * clamp(p.emission, vec3(0.0), vec3(1.0)) : min(p.emission, p.raster);
	// Retain the albedo of dark surfaces: a daylight-sized denominator
	// floor suppressed spell light once real ambient energy fell at night.
	vec3 ratio = exposed(p.light / max(raster_light(p.tag, p.normal), vec3(0.0001)));
	return shouldered(p.raster - emission, ratio) + emission;
}
"""

## The wind in the trees, as tree_wind.gdshaderinc bends the raster's: a
## slot's three model rows, its world-space root and the wind's amount, its
## phase (ELPathTracing._wind_parameters). Zeros leave the mesh alone.
const DEFORM := """
#define PT_HOOK_DEFORM
vec3 pt_hook_deform(vec3 vertex, vec2 uv, uint slot) {
	uint at = slot * 5u;
	vec4 root_amount = deforms[at + 3u];
	float amount = root_amount.w;
	if (amount <= 0.0) return vertex;
	vec4 model_x = deforms[at], model_y = deforms[at + 1u], model_z = deforms[at + 2u];
	vec3 phase = deforms[at + 4u].xyz;
	mat3 basis = transpose(mat3(model_x.xyz, model_y.xyz, model_z.xyz));
	if (abs(determinant(basis)) <= 0.000001) return vertex;
	vec3 world = basis * vertex + vec3(model_x.w, model_y.w, model_z.w);
	vec3 root = root_amount.xyz;
	float height = max(world.y - root.y, 0.0);
	if (height <= 0.05) return vertex;
	float along = dot(root.xz, vec2(0.8, 0.6));
	float own = 2.2 * sin(root.x * 1.731 + root.z * 2.377);
	float gust = (0.32 + 0.18 * sin(along * 0.78539816 - phase.x + root.x * 0.009 - own)
		+ 0.10 * sin(along * 0.36959914 - phase.y - 0.7 * own)) / 0.75;
	float bend = (0.012 * height + 0.0006 * height * height) * gust * amount;
	float flutter = (0.6 * sin(phase.z + dot(world, vec3(1.7, 2.3, 1.1)) + own)
		+ 0.4 * sin(-phase.z + dot(world, vec3(-2.3, 1.3, 1.9)) - 1.3 * own)) * 0.018 * min(height, 2.0) * amount;
	vec3 offset = vec3(0.8 * bend + flutter * 0.6, -bend * bend * 0.3 + flutter * 0.5, 0.6 * bend - flutter * 0.6);
	return vertex + inverse(basis) * offset;
}
"""

## The geometry budget. The dense two-castle map requests 1.35M vertices
## along its camera route; its full geometry fits.
const VERTICES := 3 << 19
const CORNERS := 3 << 20
const OBJECTS := 8192

## For the addon's Effect.new().
static func setup(lights: int, layers: int, layer_size: int) -> Dictionary:
	return {"defines": DEFINES, "hooks": HOOKS, "composite_hooks": COMPOSITE_HOOKS, "deform": DEFORM,
		# Figures and trees move all the time: told of it by the raster's motion
		# vectors, the tracer keeps too short a history of their light to settle.
		"motion": false,
		# metal_shine is already included in the lighting.
		"specular": false,
		"user_vec4": USER_VEC4, "user_textures": USER_TEXTURES, "deform_vec4": DEFORM_VEC4, "open_flags": 0,
		"vertices": VERTICES, "corners": CORNERS, "objects": OBJECTS, "lights": lights, "layers": layers, "layer_size": layer_size}

## How much of the raster's ambient light the traced sky keeps, the sun taking
## the rest over (see sky_light in the hooks). `strength` is the player's sky
## setting, 0 to 2: less sky, deeper and cooler shade. Outdoor arenas keep
## their authored redistribution, maps their daylight; at night maps keep more
## in the sky, so that blocked moonlight does not erase painted cliff detail.
static func sky_share(strength: float, gain: float, map: bool, outdoor_arena: bool) -> float:
	var day := smoothstep(0.10, 0.45, gain)
	if map and gain < 0.45:
		# Moving more than all ambient out of the moon's share would make its
		# light negative near a horizon handoff.
		return minf(lerpf(0.65, 0.28, day) * strength, 1.0)
	return (lerpf(0.50, 0.28, day) if outdoor_arena else 0.28) * strength
