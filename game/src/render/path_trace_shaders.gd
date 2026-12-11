class_name ELPathTraceShaders
extends RefCounted
## GLSL sources of the experimental path-traced battle lighting
## (ELPathTracing). They are compiled when the effect starts, so they need no
## import step and use the running device's ray-query support.

## The frame block, shared by the ray and filter programs.
const FRAME := """
#version 460
// A storage buffer rather than a uniform block: Godot 4.7 declares ray-stage
// descriptors with the wrong stage mask, which uniform blocks do not survive.
layout(set = 0, binding = 0, std430) readonly buffer Frame {
	mat4 inv_projection;    // device clip (y down, reversed 0..1 depth) to view
	mat4 camera;            // view to world
	mat4 previous_view_projection;
	vec4 camera_position;
	vec4 previous_camera_position;
	vec4 sun_direction;     // towards the sun; w = tan of the sun's angular radius
	vec4 sun_color;         // linear colour times energy; w = 1 while the sun shines
	vec4 ambient;           // linear ambient; w = scenery light limit
	uvec4 info;             // frame, width, height, flags (1 history reset, 2 light view, 4 debug, 8 Ray Reconstruction guides, 16 adventure map)
	uvec4 counts;           // diffuse lights, longest history, secondary lights, diffuse rays
	vec4 tuning;            // x = sky strength (1 the default; settings "sky_light"); yzw = an arena's backdrop colour
	vec4 time_of_day;       // rgb = painted scenery's linear gain; w = daylight shade adaptation
	vec4 lava_map;          // xy = authored map width/depth in world units; zero when absent
	vec4 lava_fog;          // xy = fog cell dimensions, z = fade, w = enabled
	vec4 arena_edge;        // local radii start/end, endpoint gain, outdoor arena
	vec4 arena_local_x;     // world -> arena local X row
	vec4 arena_local_z;     // world -> arena local Z row
} frame;

float arena_edge_factor(vec3 point) {
	if (frame.arena_edge.w < 0.5 || frame.arena_edge.z >= 1.0) return 1.0;
	vec4 world = vec4(point, 1.0);
	float radius = length(vec2(dot(frame.arena_local_x, world), dot(frame.arena_local_z, world)));
	return mix(1.0, frame.arena_edge.z, smoothstep(frame.arena_edge.x, frame.arena_edge.y, radius));
}

// Raster-equivalent sun term: Lambert without the 1/pi Godot removes from
// directional energy, with scenery capped at the light limit.
vec3 sun_term(float n_dot_l, bool scenery) {
	if (frame.sun_color.w < 0.5) return vec3(0.0);
	vec3 sun = frame.sun_color.rgb * max(n_dot_l, 0.0);
	if (scenery) sun = min(sun, max(vec3(frame.ambient.w) - frame.ambient.rgb, vec3(0.0)));
	return sun;
}
"""

## The traced scene snapshot, read by every ray stage.
const SCENE := FRAME + """
#extension GL_EXT_ray_tracing : require
layout(set = 0, binding = 1) uniform accelerationStructureEXT scene;
layout(set = 0, binding = 2, std430) readonly buffer Corners { float corners[]; };
layout(set = 0, binding = 3, std430) readonly buffer CornerUVs { vec2 corner_uvs[]; };
struct Slot {
	uvec4 geometry;   // first corner, albedo layer, flags, emission layer
	vec4 tint;        // linear RGB, alpha cutoff or soft emitter opacity
	vec4 emission;    // linear RGB, energy
	vec4 uv;          // UV scale XY and offset ZW
};
layout(set = 0, binding = 4, std430) readonly buffer Slots { Slot slots[]; };
layout(set = 0, binding = 5) uniform sampler2DArray albedo;
// Diffuse lights: place and soft radius, linear RGB and reach. Secondary
// lights follow them: place, display RGB and reach.
layout(set = 0, binding = 6, std430) readonly buffer Lights { vec4 lights[]; };
layout(set = 0, binding = 7, std430) readonly buffer CornerNormals { uint corner_normals[]; };
// Cached map-aligned authored lava: premultiplied linear radiance and
// coverage, sampled through its sRGB view. Fog uses the terrain's live masks.
layout(set = 0, binding = 8) uniform sampler2D map_lava;
layout(set = 0, binding = 9) uniform sampler2D lava_fog_from;
layout(set = 0, binding = 10) uniform sampler2D lava_fog_to;

const uint SLOT_ALPHA = 1u;
const uint SLOT_SCENERY = 2u;
const uint SLOT_GROUND = 4u;
const uint SLOT_EMISSION = 8u;
const uint SLOT_EMISSION_MULTIPLY = 16u;
const uint SLOT_CLAMP_UV = 32u;
const uint SLOT_FULLBRIGHT = 64u;
const uint SLOT_SOFT_EMITTER = 128u;
const uint SLOT_SOFT_CUTOUT = 256u;
const uint SLOT_ARENA_FLOOR = 512u;
const uint SLOT_ARENA_SCENERY = 1024u;
const uint SLOT_ARENA_RECEIVER = 131072u;
const uint SLOT_UNLIT_SHADOWED = 8192u;
const uint SLOT_METAL = 16384u;
const uint SLOT_THIN = 32768u;

float arena_receiver_gain(Slot look, vec3 point) {
	if ((look.geometry.z & SLOT_ARENA_RECEIVER) == 0u) return 1.0;
	return arena_edge_factor(point);
}
// Instance masks (ELPathTracing._update_material): solid geometry that casts
// the sun's shadow, soft emitters, and solid scenery that casts none.
const uint RAY_SUN_BLOCKER = 1u;
const uint RAY_SOFT_EMITTER = 2u;
const uint RAY_SOLID = 5u;
const uint NO_TEXTURE = 0xffffffffu;

struct Payload {
	vec3 normal;     // world space, facing the ray's origin
	float distance;
	vec2 uv;
	uint instance;
	uint found;
	uint alpha_seed;
	float opacity_sample;
	bool shadow_ray;
	bool include_secondary;
	vec3 secondary;
	vec2 bary;       // the hit stage's report, resolved by resolve_hit
	uint primitive;
	uint instance_id;
	mat4x3 to_world;
};

uint hash(uint x) {
	x ^= x >> 16; x *= 0x7feb352du; x ^= x >> 15; x *= 0x846ca68bu; x ^= x >> 16;
	return x;
}

uint instance_slot(uint index) { return index & 0xffffu; }
float instance_tint(uint index) { return float(index >> 16u) / 255.0; }

vec3 corner(uint index) {
	return vec3(corners[index * 3u], corners[index * 3u + 1u], corners[index * 3u + 2u]);
}

vec2 surface_uv(uint slot, uint primitive, vec2 bary) {
	uint first = slots[slot].geometry.x + primitive * 3u;
	vec2 uv = corner_uvs[first] * (1.0 - bary.x - bary.y) + corner_uvs[first + 1u] * bary.x + corner_uvs[first + 2u] * bary.y;
	return uv * slots[slot].uv.xy + slots[slot].uv.zw;
}

vec4 sample_layer(uint layer, vec2 uv, float lod, uint flags) {
	if ((flags & SLOT_CLAMP_UV) != 0u) {
		vec2 edge = 0.5 / vec2(textureSize(albedo, int(lod)).xy);
		uv = clamp(uv, edge, 1.0 - edge);
	}
	return textureLod(albedo, vec3(uv, float(layer)), lod);
}

vec4 surface_albedo(Slot look, vec2 uv, float lod) {
	return look.geometry.y == NO_TEXTURE ? vec4(1.0) : sample_layer(look.geometry.y, uv, lod, look.geometry.z);
}

vec3 surface_emission(Slot look, vec2 uv, float lod) {
	if ((look.geometry.z & SLOT_EMISSION) == 0u) return vec3(0.0);
	vec3 tex = look.geometry.w == NO_TEXTURE ? vec3(0.0) : sample_layer(look.geometry.w, uv, lod, look.geometry.z).rgb;
	vec3 radiance = (look.geometry.z & SLOT_EMISSION_MULTIPLY) != 0u ? look.emission.rgb * tex : look.emission.rgb + tex;
	return radiance * look.emission.w;
}

// Same corner interpolation and diagonal choice as adventure_fog.gdshaderinc.
// Hidden lava must neither remain bright nor illuminate revealed neighbours.
const int LAVA_FOG_DIAGONALS[16] = int[](0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 0, 0, 0, 0, 1, 0);
float lava_visibility(vec2 point) {
	if (frame.lava_fog.w < 0.5) return 1.0;
	ivec2 base = ivec2(floor(point));
	vec2 local = point - vec2(base);
	ivec2 offsets[4] = ivec2[](ivec2(0, 0), ivec2(1, 0), ivec2(1, 1), ivec2(0, 1));
	float a[4];
	float target[4];
	for (int i = 0; i < 4; i++) {
		ivec2 at = clamp(base + offsets[i], ivec2(0), ivec2(frame.lava_fog.xy));
		float from = texelFetch(lava_fog_from, at, 0).r;
		target[i] = texelFetch(lava_fog_to, at, 0).r;
		a[i] = from + clamp(target[i] - from, -frame.lava_fog.z, frame.lava_fog.z);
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

vec4 ground_emission(Slot look, vec3 point) {
	if ((look.geometry.z & SLOT_GROUND) == 0u || any(lessThanEqual(frame.lava_map.xy, vec2(0.0)))) return vec4(0.0);
	vec2 north = vec2(point.x, -point.z);
	vec2 uv = north / frame.lava_map.xy;
	if (any(lessThan(uv, vec2(0.0))) || any(greaterThan(uv, vec2(1.0)))) return vec4(0.0);
	vec4 emission = textureLod(map_lava, uv, 0.0);
	if (emission.a <= 0.0) return vec4(0.0);
	return emission * lava_visibility(north * 0.5);
}
"""

## The hit stage only reports which triangle was hit and where. Godot's ray
## pipeline leaves the scene's buffers reading as zeros there, so the ray
## generation stage resolves the surface (resolve_hit).
const CLOSEST_HIT := SCENE + """
layout(location = 0) rayPayloadInEXT Payload payload;
hitAttributeEXT vec2 bary;

void main() {
	payload.distance = gl_HitTEXT;
	payload.instance = uint(gl_InstanceCustomIndexEXT);
	payload.found = 1u;
	payload.bary = bary;
	payload.primitive = uint(gl_PrimitiveID);
	payload.instance_id = uint(gl_InstanceID);
	payload.to_world = gl_ObjectToWorldEXT;
}
"""

const MISS := SCENE + """
layout(location = 0) rayPayloadInEXT Payload payload;
void main() {
	payload.found = 0u;
}
"""

## Expands a slot's indexed vertices (and once, its UVs) into the unindexed
## triangle corners that the acceleration structures read. The source keeps
## the current unbent morph pose; wind matches tree_wind.gdshaderinc here.
const EXPAND := """
#version 450
layout(local_size_x = 64) in;
layout(set = 0, binding = 0, std430) readonly buffer Source { float source[]; };
layout(set = 0, binding = 1, std430) readonly buffer Indices { uint indices[]; };
layout(set = 0, binding = 2, std430) writeonly buffer Corners { float corners[]; };
layout(set = 0, binding = 3, std430) readonly buffer SourceUVs { vec2 source_uvs[]; };
layout(set = 0, binding = 4, std430) writeonly buffer CornerUVs { vec2 corner_uvs[]; };

// One immutable upload holds slot lookup pairs,96-byte records, a shared
// phase palette and cached64-corner workgroup jobs. Header offsets are words.
layout(set = 0, binding = 5, std430) readonly buffer ExpandBatch { uint batch[]; };
struct Push {
	uint first_vertex;
	uint first_index;
	uint first_corner;
	uint count;     // corners; bit 31 also expands the UVs
	vec4 model_x;
	vec4 model_y;
	vec4 model_z;
	vec4 root_amount;
	vec4 phase;
};
Push push;

vec4 batch_vec4(uint word) {
	return uintBitsToFloat(uvec4(batch[word], batch[word + 1u], batch[word + 2u], batch[word + 3u]));
}

void batch_push(uint slot) {
	uint lookup = batch[0] + slot * 2u;
	uint record = batch[1] + batch[lookup] * 24u;
	uint phase = batch[2] + batch[lookup + 1u] * 4u;
	push.first_vertex = batch[record];
	push.first_index = batch[record + 1u];
	push.first_corner = batch[record + 2u];
	push.count = batch[record + 3u];
	push.model_x = batch_vec4(record + 4u);
	push.model_y = batch_vec4(record + 8u);
	push.model_z = batch_vec4(record + 12u);
	push.root_amount = batch_vec4(record + 16u);
	push.phase = batch_vec4(phase);
}

vec3 wind_vertex(vec3 vertex) {
	float amount = push.root_amount.w;
	if (amount <= 0.0) return vertex;
	mat3 basis = transpose(mat3(push.model_x.xyz, push.model_y.xyz, push.model_z.xyz));
	if (abs(determinant(basis)) <= 0.000001) return vertex;
	vec3 world = basis * vertex + vec3(push.model_x.w, push.model_y.w, push.model_z.w);
	vec3 root = push.root_amount.xyz;
	float height = max(world.y - root.y, 0.0);
	if (height <= 0.05) return vertex;
	float along = dot(root.xz, vec2(0.8, 0.6));
	float own = 2.2 * sin(root.x * 1.731 + root.z * 2.377);
	float gust = (0.32 + 0.18 * sin(along * 0.78539816 - push.phase.x + root.x * 0.009 - own)
		+ 0.10 * sin(along * 0.36959914 - push.phase.y - 0.7 * own)) / 0.75;
	float bend = (0.012 * height + 0.0006 * height * height) * gust * amount;
	float flutter = (0.6 * sin(push.phase.z + dot(world, vec3(1.7, 2.3, 1.1)) + own)
		+ 0.4 * sin(-push.phase.z + dot(world, vec3(-2.3, 1.3, 1.9)) - 1.3 * own)) * 0.018 * min(height, 2.0) * amount;
	vec3 offset = vec3(0.8 * bend + flutter * 0.6, -bend * bend * 0.3 + flutter * 0.5, 0.6 * bend - flutter * 0.6);
	return vertex + inverse(basis) * offset;
}

void main() {
	uint job = batch[3] + gl_WorkGroupID.x * 2u;
	batch_push(batch[job]);
	uint k = batch[job + 1u] + gl_LocalInvocationID.x;
	uint count = push.count & 0x7fffffffu;
	if (k >= count) return;
	uint v = push.first_vertex + indices[push.first_index + k];
	uint o = push.first_corner + k;
	vec3 vertex = wind_vertex(vec3(source[v * 3u], source[v * 3u + 1u], source[v * 3u + 2u]));
	corners[o * 3u] = vertex.x;
	corners[o * 3u + 1u] = vertex.y;
	corners[o * 3u + 2u] = vertex.z;
	if ((push.count & 0x80000000u) != 0u) corner_uvs[o] = source_uvs[v];
}
"""

## Per pixel: matches the raster surface to the traced scene, then traces a
## soft sun shadow and a diffuse path of up to BOUNCES hits (each lit by the
## sun and the effects; a ray that escapes sees the sky), and accumulates the
## result over frames.
const RAYGEN := SCENE + """
layout(location = 0) rayPayloadEXT Payload payload;
layout(set = 1, binding = 0) uniform sampler2D depth_buffer;
layout(set = 1, binding = 1) uniform sampler2D normal_roughness;
layout(set = 1, binding = 2, rgba16f) uniform readonly image2D previous_light;
layout(set = 1, binding = 3, rgba16f) uniform readonly image2D previous_guide;
layout(set = 1, binding = 4, rgba16f) uniform writeonly image2D light_out;   // rgb lighting, a history length
layout(set = 1, binding = 5, rgba16f) uniform writeonly image2D guide_out;   // world normal, signed distance (0 = not traced)
layout(set = 1, binding = 6, rgba16f) uniform writeonly image2D primary_out; // raster emission, ground flag
layout(set = 1, binding = 7, rgba16f) uniform writeonly image2D secondary_out;
// The sun's visibility over recent frames (r) and how many (g). Where it
// changes (a shadow passing over), the lighting history is cut short, so a
// fast figure's shadow is not averaged away into the sunlit ground.
layout(set = 1, binding = 8, rgba16f) uniform readonly image2D previous_sun;
layout(set = 1, binding = 9, rgba16f) uniform writeonly image2D sun_out;


// Diffuse rays per pixel path (settings "light_bounces", 1 to 4).
#define BOUNCES int(frame.counts.w)
// Sun visibility: frames remembered, the change that counts as a shadow
// arriving or leaving (a penumbra's coin-flip samples stay under it), and the
// lighting history kept then.
#define SUN_HISTORY 8.0
#define SUN_CHANGE 0.7
#define SUN_CHANGE_HISTORY 1.0
// The same for effect light, by its unshadowed level here: the share it may
// change by from one frame to the next before the history is cut, the
// history kept then, and the level below which a change does not count
// (a far, faint glow).
#define EFFECT_CHANGE 0.15
#define EFFECT_CHANGE_HISTORY 3.0
#define EFFECT_FLOOR 0.2
const float SCENERY_HEADROOM = 1.1;
// The flat raster ambient becomes a sky: blue overhead and brightest low
// around the horizon, as hazy daylight is, so upright figures and walls
// facing away from the sun still see plenty of it; almost nothing from below. The maps light sky and sun
// about equally, which flattens everything; daylight is mostly sun. So the
// sky keeps SKY_SHARE of the ambient, and the sun takes over the rest on
// open, level ground, which stays as bright and keeps the colour the map gave
// it. Shade, walls and anything under cover lose that share and turn cool,
// lit by what they face. A clear sky still lights open shade at a fifth or so
// of full sun; a smaller share left figures with their backs to the sun
// nearly black.
const vec3 SKY_TINT = vec3(0.58, 0.86, 1.80);
// Scaled by the player's sky strength: less sky, deeper and cooler shade.
// Preserve every arena's authored redistribution and exact map daylight.
// At night, maps keep more ambient in the sky instead of transferring it
// to the moon, so blocked moonlight does not erase painted cliff detail.
float sky_share() {
	float authored = (frame.arena_edge.w > 0.5 ? mix(0.50, 0.28, smoothstep(0.10, 0.45, frame.time_of_day.w)) : 0.28) * frame.tuning.x;
	if ((frame.info.w & 16u) == 0u || frame.time_of_day.w >= 0.45) return authored;
	float share = mix(0.65, 0.28, smoothstep(0.10, 0.45, frame.time_of_day.w));
	// The sky setting reaches 2.0. Moving more than all ambient out of the
	// moon term would make sunlight negative near a horizon handoff.
	return min(share * frame.tuning.x, 1.0);
}
#define SKY_SHARE sky_share()
const float ZENITH = 1.0, HORIZON = 1.4, GROUND = 0.08;
const vec3 LUMINANCE = vec3(0.2126, 0.7152, 0.0722);

vec3 sky(vec3 direction) {
	if (direction.y <= 0.0) return frame.ambient.rgb * GROUND * SKY_SHARE;
	float h = sqrt(direction.y);
	return frame.ambient.rgb * SKY_SHARE * mix(HORIZON, ZENITH, h) * mix(vec3(1.0), SKY_TINT / dot(SKY_TINT, LUMINANCE), h);
}

// What a mirror sees past the scene. An arena stands inside a painted
// backdrop ring (not traced): low, a reflection shows the backdrop's own
// colour, and above the ring a sky of the backdrop's hue, so armour under a
// sea of lava shines orange, not daylight white. Elsewhere, the sky.
vec3 surroundings(vec3 direction) {
	vec3 backdrop = frame.tuning.yzw;
	float bright = dot(backdrop, LUMINANCE);
	if (bright <= 1e-4 || direction.y <= 0.0) return sky(direction);
	// A backdrop painted nearly black has no hue to speak of.
	vec3 above = mix(sky(direction), backdrop / bright * dot(sky(direction), LUMINANCE), smoothstep(0.005, 0.03, bright));
	return mix(backdrop, above, smoothstep(0.35, 0.7, direction.y));
}

// What the sky gives open, level ground: sky() over the cosine-weighted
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
vec3 sunlight(float n_dot_l, bool scenery) {
	if (frame.sun_color.w < 0.5) return vec3(0.0);
	float level = max(frame.sun_direction.y, 0.35);
	vec3 shown = sun_term(level, scenery);
	float bright = dot(shown, LUMINANCE) + (1.0 - SKY_SHARE) * dot(frame.ambient.rgb, LUMINANCE);
	vec3 colour = max(shown + frame.ambient.rgb - sky_on_level(), vec3(0.0));
	colour = dot(colour, LUMINANCE) > 1e-4 ? colour / dot(colour, LUMINANCE) : frame.sun_color.rgb / max(dot(frame.sun_color.rgb, LUMINANCE), 1e-4);
	return colour * bright * max(n_dot_l, 0.0) / level;
}

// The arena's vertex light at one corner of a hit triangle, from the
// secondary lights.
vec3 secondary_at(mat4x3 to_world, mat3 normal_matrix, uint normal_index, vec3 local_point, bool normal_aware) {
	vec3 point = to_world * vec4(local_point, 1.0);
	vec3 normal = vec3(0.0);
	if (normal_aware) {
		vec3 local_normal = uintBitsToFloat(uvec3(corner_normals[normal_index],
			corner_normals[normal_index + 1u], corner_normals[normal_index + 2u]));
		normal = normalize(normal_matrix * local_normal);
	}
	vec3 result = vec3(0.0);
	for (uint i = 0u; i < frame.counts.z; i++) {
		uint at = 2u * (frame.counts.x + i);
		vec3 position = lights[at].xyz;
		vec4 colour = lights[at + 1u];
		if (normal_aware && distance(position, to_world[3]) > colour.w + 10.0) continue;
		vec3 offset = position - point;
		float distance_squared = dot(offset, offset);
		float weight = max(1.0 - distance_squared / (colour.w * colour.w), 0.0);
		if (normal_aware) {
			weight *= distance_squared > 0.0 ? max(dot(normal, offset) * inversesqrt(distance_squared), 0.0) : 0.0;
		}
		result = max(result, colour.rgb * weight);
	}
	// The original packs this color per vertex before interpolating it.
	return roundEven(result * 255.0) / 255.0;
}

// Coverage is needed for every candidate, including cutout cards that the
// ray passes through. Leave triangle normals and vertex light until a hit
// is accepted, so rejected foliage does not reconstruct an unused surface.
void resolve_coverage(inout Payload hit) {
	uint slot = instance_slot(hit.instance);
	uint flags = slots[slot].geometry.z;
	if (!hit.shadow_ray || (flags & SLOT_ALPHA) != 0u)
		hit.uv = surface_uv(slot, hit.primitive, hit.bary);
	if ((flags & (SLOT_SOFT_EMITTER | SLOT_SOFT_CUTOUT)) == SLOT_SOFT_EMITTER) {
		uint sample_id = hash(hit.alpha_seed ^ hash(hit.instance_id) ^ hash(hit.primitive));
		hit.opacity_sample = float(sample_id >> 8) / 16777216.0;
	}
}

// Completes the accepted hit: its normal facing the ray and the arena's
// vertex light. Shadow rays only need the coverage already resolved above.
void resolve_hit(inout Payload hit, vec3 direction) {
	if (hit.shadow_ray) return;
	uint slot = instance_slot(hit.instance);
	uint flags = slots[slot].geometry.z;
	uint first = slots[slot].geometry.x + hit.primitive * 3u;
	vec3 a = corner(first), b = corner(first + 1u), c = corner(first + 2u);
	mat3 linear = mat3(hit.to_world);
	vec3 n = cross(linear * (b - a), linear * (c - a));
	n = length(n) > 0.0 ? normalize(n) : -direction;
	hit.normal = dot(n, direction) > 0.0 ? -n : n;
	if (hit.include_secondary) {
		hit.secondary = vec3(0.0);
		if ((flags & (SLOT_ARENA_FLOOR | SLOT_ARENA_SCENERY)) != 0u) {
			bool normal_aware = (flags & SLOT_ARENA_SCENERY) != 0u;
			mat3 normal_matrix = transpose(inverse(linear));
			uint normal_base = normal_aware ? corner_normals[slot] + hit.primitive * 9u : 0u;
			vec3 va = secondary_at(hit.to_world, normal_matrix, normal_base, a, normal_aware);
			vec3 vb = secondary_at(hit.to_world, normal_matrix, normal_base + 3u, b, normal_aware);
			vec3 vc = secondary_at(hit.to_world, normal_matrix, normal_base + 6u, c, normal_aware);
			hit.secondary = va * (1.0 - hit.bary.x - hit.bary.y) + vb * hit.bary.x + vc * hit.bary.y;
		}
	}
}

Payload closest(vec3 origin, vec3 direction, float max_distance, uint mask, uint alpha_seed, bool include_secondary, uint flags, bool shadow_ray) {
	payload.alpha_seed = alpha_seed;
	payload.include_secondary = include_secondary;
	payload.shadow_ray = shadow_ray;
	// Test coverage in raygen. On Vulkan, the any-hit path can accept whole
	// cutout triangles, leaving foliage cards and transparent parts in shadows.
	// Advance past each rejected hit to find the next surface on this ray.
	float start = 0.0;
	for (int i = 0; i < 32 && start < max_distance; i++) {
		traceRayEXT(scene, flags, mask, 0, 0, 0, origin, start, direction, max_distance, 0);
		if (payload.found == 0u) return payload;
		resolve_coverage(payload);
		Slot look = slots[instance_slot(payload.instance)];
		if ((look.geometry.z & SLOT_ALPHA) != 0u) {
			float alpha = surface_albedo(look, payload.uv, 0.0).a;
			bool soft = (look.geometry.z & (SLOT_SOFT_EMITTER | SLOT_SOFT_CUTOUT)) == SLOT_SOFT_EMITTER;
			if (!(soft ? payload.opacity_sample < alpha * look.tint.a : alpha >= look.tint.a)) {
				start = payload.distance + 0.0001;
				continue;
			}
		}
		resolve_hit(payload, direction);
		return payload;
	}
	payload.found = 0u;
	return payload;
}

bool occluded(vec3 origin, vec3 direction, float max_distance) {
	return closest(origin, direction, max_distance, RAY_SOLID, 0u, false, gl_RayFlagsNoneEXT, true).found != 0u;
}

// The sun's shadow ray, which some scenery does not stop (RAY_SUN_BLOCKER).
bool sun_occluded(vec3 origin, vec3 direction, float max_distance) {
	return closest(origin, direction, max_distance, RAY_SUN_BLOCKER, 0u, false, gl_RayFlagsNoneEXT, true).found != 0u;
}

// How much of the sun reaches a point along `direction`. Feather and hair
// cards (SLOT_THIN) let light through by their coverage at a coarse mip, not
// by the cut at single texels: overlapping feather cards cast that cut on each
// other as fine, binary specks that changed with every frame of a wing's
// motion. Anything else blocks the sun outright, as `occluded` does.
const float CARD_SHADOW_LOD = 3.0;
// The share of the sun a thin card passes to its far side.
const float THIN_TRANSMISSION = 0.5;
float sun_transmission(vec3 origin, vec3 direction, float max_distance) {
	float light = 1.0;
	float start = 0.0;
	for (int i = 0; i < 32 && start < max_distance; i++) {
		payload.alpha_seed = 0u;
		payload.include_secondary = false;
		payload.shadow_ray = true;
		traceRayEXT(scene, gl_RayFlagsNoneEXT, RAY_SUN_BLOCKER, 0, 0, 0, origin, start, direction, max_distance, 0);
		if (payload.found == 0u) return light;
		resolve_coverage(payload);
		Slot look = slots[instance_slot(payload.instance)];
		uint flags = look.geometry.z;
		if ((flags & SLOT_ALPHA) == 0u) return 0.0;
		bool soft = (flags & (SLOT_SOFT_EMITTER | SLOT_SOFT_CUTOUT)) == SLOT_SOFT_EMITTER;
		if (soft || (flags & SLOT_THIN) == 0u) {
			float alpha = surface_albedo(look, payload.uv, 0.0).a;
			if (soft ? payload.opacity_sample < alpha * look.tint.a : alpha >= look.tint.a) return 0.0;
		} else {
			float coverage = surface_albedo(look, payload.uv, CARD_SHADOW_LOD).a;
			light *= 1.0 - smoothstep(look.tint.a - 0.25, look.tint.a + 0.25, coverage);
			if (light < 0.02) return 0.0;
		}
		start = payload.distance + 0.0001;
	}
	return light;
}

float random(inout uint state) {
	state = hash(state);
	return float(state >> 8) / 16777216.0;
}

void basis(vec3 n, out vec3 t, out vec3 b) {
	float s = n.z >= 0.0 ? 1.0 : -1.0;
	float a = -1.0 / (s + n.z);
	float c = n.x * n.y * a;
	t = vec3(1.0 + s * n.x * n.x * a, s * c, -s * n.x);
	b = vec3(c, s + n.y * n.y * a, -n.y);
}

// A spell's light (a negative extent) falls off with the distance squared,
// as light from a small source does, giving its full colour at
// SPELL_LAMP_REFERENCE (over a metre), inside a window to its reach. Closer than
// its own size or SPELL_NEAREST it gives no more: a low glow burned white
// spots into the ground beneath it. Fallen off as the raster
// lamp is (Godot's omni attenuation, the distance to the power 0.35), it lit
// the ground several metres off nearly as much as beside it: no pool around
// a spell, and the shadow a figure threw from it, filled by its light all
// around, hardly showed.
const float SPELL_LAMP_REFERENCE = 2.5;
const float SPELL_NEAREST = 1.2;
float lamp_falloff(float d, float reach, float radius) {
	float x = d / abs(reach);
	x *= x;
	x = clamp(1.0 - x * x, 0.0, 1.0);
	float near = SPELL_LAMP_REFERENCE / max(d, max(radius, SPELL_NEAREST));
	return x * x * near * near;
}

// Any other effect light falls off as Godot's point lights: a smooth window
// to the reach, over distance. (A negative reach only marks a spell's fire as
// light that moves on, see EFFECT_CHANGE.)
float light_falloff(float d, float reach, float radius, bool lamp) {
	if (lamp) return lamp_falloff(d, reach, radius);
	float x = d / abs(reach);
	x *= x;
	x = clamp(1.0 - x * x, 0.0, 1.0);
	return x * x / max(d, radius);
}

// A spell's light (a negative extent, see ELPathTracing._effect_lights) is
// nearly a point (SPELL_SHADOW_SIZE across, not the glow's extent): spread
// over a glow a metre or more across, or even over a cube a metre wide, the
// shadow of a figure beside it blurred to a faint smudge. A spell plays on a
// figure, its glow centred in the figure's body: a shadow ray stops
// SPELL_BODY_CLEARANCE short of the light (or its extent, if wider), outside
// that body, which otherwise shadowed the whole ground around it from its
// own spell.
const float SPELL_SHADOW_SIZE = 0.15;
const float SPELL_BODY_CLEARANCE = 0.8;
// The effects' light is rolled off before its shadows take it away: past
// EFFECT_LIGHT_KNEE (a spell's light a little over a metre away) towards
// EFFECT_LIGHT_ROOM more. Lamps crowding one place (a wall of fire, several
// spells at once) summed past what the composite can show, which then
// brought the light and a figure's shadow in it to the same brightness: the
// shadow was gone. The composite's own roll-off (shouldered) keeps them
// apart now, so this only tames the crowds.
const float EFFECT_LIGHT_KNEE = 3.0;
const float EFFECT_LIGHT_ROOM = 3.0;

// Light from the effects (fire, glows, spell lights) at a point: one light
// chosen in proportion to what it would give here, then a ray towards a
// random point of it (when shadowed), weighted back to the whole sum.
// `level` is what the spells' fires among them give here unshadowed, without
// noise.
// A map node's lamp has a positive extent and a negative reach. The terrain
// shader already adds it to the ground (ON_GROUND); figures (ON_FIGURE) take
// it evenly through its reach and without shadows, as from the raster lamp.
const int ON_OTHER = 0;
const int ON_GROUND = 1;
const int ON_FIGURE = 2;
bool node_lamp(vec4 place, vec4 colour) { return place.w > 0.0 && colour.w < 0.0; }
float effect_falloff(float d, vec4 place, vec4 colour, int receiver) {
	if (receiver == ON_FIGURE && node_lamp(place, colour)) {
		float x = d / -colour.w;
		x *= x;
		x = clamp(1.0 - x * x, 0.0, 1.0);
		return x * x;
	}
	return light_falloff(d, colour.w, abs(place.w), place.w < 0.0);
}
vec3 effect_light(vec3 p, vec3 n, bool shadowed, int receiver, inout uint state, inout float level) {
	level = 0.0;
	uint count = frame.counts.x;
	if (count == 0u) return vec3(0.0);
	float total = 0.0, chosen_weight = 0.0;
	// What the lights give here unshadowed (their brightness by the cosine
	// at their centres), for the roll-off. The choosing weight leans towards
	// a light the point faces only edgewise, so it runs well past this.
	float expected = 0.0;
	uint chosen = 0u;
	for (uint i = 0u; i < count; i++) {
		vec4 place = lights[i * 2u], colour = lights[i * 2u + 1u];
		if (receiver == ON_GROUND && node_lamp(place, colour)) continue;
		float extent = abs(place.w);
		vec3 to = place.xyz - p;
		float d = length(to);
		float facing = dot(n, to) / max(d, 1e-4);
		float bright = dot(colour.rgb, vec3(0.3, 0.6, 0.1)) * effect_falloff(d, place, colour, receiver);
		float w = bright * max(facing + extent / max(d, extent), 0.0);
		if (w <= 0.0) continue;
		expected += bright * max(facing, 0.0);
		total += w;
		// Only a spell's fire moves on (see EFFECT_CHANGE): the arena's torches
		// and a figure's glow flicker in place, and counted, they cut the
		// history short wherever they shone, so their light shimmered.
		if (colour.w < 0.0 && place.w < 0.0) level += w;
		if (random(state) * total < w) { chosen = i; chosen_weight = w; }
	}
	if (total <= 0.0) return vec3(0.0);
	vec4 place = lights[chosen * 2u], colour = lights[chosen * 2u + 1u];
	float extent = abs(place.w);
	bool lamp = place.w < 0.0;
	vec3 jitter = vec3(random(state), random(state), random(state)) * 2.0 - 1.0;
	float spread = lamp ? SPELL_SHADOW_SIZE : extent * 0.7;
	vec3 target = place.xyz + jitter * spread;
	vec3 to = target - p;
	float d = length(to);
	vec3 direction = to / max(d, 1e-4);
	float n_dot_l = dot(n, direction);
	if (n_dot_l <= 0.0) return vec3(0.0);
	if (shadowed && !(receiver == ON_FIGURE && node_lamp(place, colour)) && occluded(p, direction, max(d - (lamp ? max(extent, SPELL_BODY_CLEARANCE) : extent), 0.01))) return vec3(0.0);
	float kept = expected > EFFECT_LIGHT_KNEE ? (EFFECT_LIGHT_KNEE + EFFECT_LIGHT_ROOM * (1.0 - exp(-(expected - EFFECT_LIGHT_KNEE) / EFFECT_LIGHT_ROOM))) / expected : 1.0;
	return colour.rgb * effect_falloff(d, place, colour, receiver) * n_dot_l * total / chosen_weight * kept;
}

// Unlit map scenery keeps its authored colour in the sun. Where the traced
// sun is blocked, it darkens by as much as the sky alone lights level ground
// compared with sun and sky, so a plant's shadow also falls on the plant.
float unlit_shadow(vec3 point, float lift, inout uint state) {
	if (frame.sun_color.w < 0.5) return 1.0;
	vec3 sun = frame.sun_direction.xyz;
	vec3 t, b;
	basis(sun, t, b);
	float r = sqrt(random(state)) * frame.sun_direction.w, phi = 6.2831853 * random(state);
	vec3 towards = normalize(sun + (t * cos(phi) + b * sin(phi)) * r);
	if (!sun_occluded(point + towards * lift, towards, 200.0)) return 1.0;
	float shade = dot(frame.ambient.rgb, LUMINANCE) * SKY_SHARE;
	float open = dot(sunlight(max(sun.y, 0.0), false), LUMINANCE) + shade;
	return clamp(shade / max(open, 1e-4), 0.0, 1.0);
}

// Metal (ELFigure.metal_material): how metallic its grey and gold texels
// are and its GGX width (roughness 0.4, squared twice). The raster colour
// the composite relights is not darker for being metallic: what the raster
// takes from metal's diffuse (ELFigure.METAL_METALLIC) its sky reflection
// gives back, so a metal texel comes out about as bright as matte paint.
// Undoing a darkening that is not there made masked texels two to three
// times too bright under the tracer (blown highlights, a gold cast), and the
// matte texels of the same plate (its painted shading) read as dark blotches.
const float METALNESS = 0.85;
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

float ggx_d(float n_dot_h, float a2) {
	float d = n_dot_h * n_dot_h * (a2 - 1.0) + 1.0;
	return a2 / (3.14159265 * d * d);
}

float smith_g1(float n_dot_x, float a2) {
	return 2.0 * n_dot_x / (n_dot_x + sqrt(a2 + (1.0 - a2) * n_dot_x * n_dot_x));
}

// A GGX microfacet normal around n.
vec3 ggx_half(vec3 n, float a2, inout uint state) {
	float u = random(state), phi = 6.2831853 * random(state);
	float cos_t = sqrt((1.0 - u) / (1.0 + (a2 - 1.0) * u));
	float sin_t = sqrt(max(0.0, 1.0 - cos_t * cos_t));
	vec3 t, b;
	basis(n, t, b);
	return normalize(t * sin_t * cos(phi) + b * sin_t * sin(phi) + n * cos_t);
}

// Metal's glossy light: the sun's highlight and one reflection of the sky or
// the scene, each hit lit by the sun. The composite multiplies by the raster
// colour, which stands in for metal's albedo-tinted reflectance.
// `hit_distance` becomes the reflection ray's length (the ray's reach when it
// escapes; left as it was when no ray is cast).
vec3 metal_shine(vec3 origin, vec3 normal, vec3 geometric_normal, vec3 view_direction, bool sun_visible, inout uint state, inout float hit_distance) {
	vec3 v = -view_direction;
	float n_dot_v = max(dot(normal, v), 1e-3);
	vec3 sun = frame.sun_direction.xyz;
	vec3 shine = vec3(0.0);
	float n_dot_l = dot(normal, sun);
	if (sun_visible && n_dot_l > 0.0) {
		vec3 h = normalize(sun + v);
		shine += sunlight(1.0, false) * ggx_d(max(dot(normal, h), 0.0), METAL_A2) * smith_g1(n_dot_v, METAL_A2) * smith_g1(n_dot_l, METAL_A2) / (4.0 * n_dot_v);
	}
	vec3 h = ggx_half(normal, METAL_A2, state);
	vec3 r = reflect(view_direction, h);
	float n_dot_r = dot(normal, r);
	if (n_dot_r <= 0.0 || dot(geometric_normal, r) <= 0.0) return shine;
	float weight = min(smith_g1(n_dot_v, METAL_A2) * smith_g1(n_dot_r, METAL_A2) * max(dot(v, h), 1e-3) / (n_dot_v * max(dot(normal, h), 1e-3)), 2.0);
	Payload seen = closest(origin, r, 60.0, RAY_SOLID | RAY_SOFT_EMITTER, state, false, gl_RayFlagsNoneEXT, false);
	hit_distance = seen.found == 0u ? 60.0 : seen.distance;
	if (seen.found == 0u) return shine + surroundings(r) * weight;
	Slot look = slots[instance_slot(seen.instance)];
	vec3 colour = look.tint.rgb * surface_albedo(look, seen.uv, 2.0).rgb * instance_tint(seen.instance);
	// Unlit map scenery carries painted light, not emission. Its material
	// flag also identifies it here, so it cannot illuminate night as a lamp.
	if ((look.geometry.z & (SLOT_FULLBRIGHT | SLOT_UNLIT_SHADOWED)) == SLOT_FULLBRIGHT) return shine + colour * weight;
	vec3 seen_normal = dot(seen.normal, r) > 0.0 ? -seen.normal : seen.normal;
	vec3 hit_point = origin + r * seen.distance;
	colour *= arena_receiver_gain(look, hit_point);
	vec4 lava = ground_emission(look, hit_point);
	vec3 p = hit_point + seen_normal * 0.03;
	vec3 incoming = frame.ambient.rgb * SKY_SHARE * 0.6;
	float seen_n_dot_l = dot(seen_normal, sun);
	if (seen_n_dot_l > 0.0 && frame.sun_color.w > 0.5 && !sun_occluded(p, sun, 200.0))
		incoming += sunlight(seen_n_dot_l, (look.geometry.z & SLOT_SCENERY) != 0u);
	return shine + (colour * incoming * (1.0 - lava.a) + surface_emission(look, seen.uv, 2.0) + lava.rgb) * weight;
}

vec3 decode_normal(vec4 encoded) {
	return normalize(encoded.xyz * 2.0 - 1.0);
}

void main() {
	ivec2 pixel = ivec2(gl_LaunchIDEXT.xy);
	ivec2 size = ivec2(frame.info.yz);
	vec2 uv = (vec2(pixel) + 0.5) / vec2(size);
	float depth = texelFetch(depth_buffer, pixel, 0).r;
	if (depth <= 0.0) {
		imageStore(light_out, pixel, vec4(0.0));
		imageStore(guide_out, pixel, vec4(0.0));
		return;
	}
	vec4 view = frame.inv_projection * vec4(uv * 2.0 - 1.0, depth, 1.0);
	view.xyz /= view.w;
	vec3 world = (frame.camera * vec4(view.xyz, 1.0)).xyz;
	vec3 normal = normalize(mat3(frame.camera) * decode_normal(texelFetch(normal_roughness, pixel, 0)));
	vec3 eye = frame.camera_position.xyz;
	float distance_to_eye = length(world - eye);
	vec3 view_direction = (world - eye) / max(distance_to_eye, 1e-4);
	// Rasterization already resolved texture coverage and chose the visible
	// surface. Look up its material at that depth so a cutout in front of it
	// cannot leave an unlit silhouette around the model.
	// Feather and hair cards overlap closer than that depth tolerance: the
	// first card in it may be cut away right here (the raster saw through
	// it), so its normal and texture would light this pixel. Pass such cuts.
	// Swaying trees are re-posed in the tracer a few per frame, so a traced
	// tree can stand a few centimetres from the raster's. A miss in the
	// tight window looks again in a wider one: left untraced, such pixels
	// flickered on moving foliage and swept across it with the refresh.
	float tolerance = max(0.005, 0.0008 * distance_to_eye);
	Payload first;
	for (int attempt = 0; attempt < 2; attempt++) {
		float window = max(distance_to_eye - tolerance, 0.0);
		first.found = 0u;
		for (int i = 0; i < 8; i++) {
			payload.shadow_ray = false;
			payload.include_secondary = frame.counts.z > 0u;
			traceRayEXT(scene, gl_RayFlagsCullBackFacingTrianglesEXT, RAY_SOLID, 0, 0, 0,
				eye, window, view_direction, distance_to_eye + tolerance, 0);
			if (payload.found == 0u) {
				// All cut away at this texel's detail: the raster's filtered
				// coverage kept it, so the first card stands.
				payload = first;
				break;
			}
			resolve_coverage(payload);
			if (first.found == 0u) first = payload;
			Slot seen = slots[instance_slot(payload.instance)];
			if ((seen.geometry.z & (SLOT_ALPHA | SLOT_SOFT_EMITTER)) != SLOT_ALPHA || surface_albedo(seen, payload.uv, 0.0).a >= seen.tint.a) break;
			window = payload.distance + 0.0001;
			if (i == 7) payload = first;
		}
		if (payload.found != 0u) break;
		tolerance = max(0.25, 0.005 * distance_to_eye);
	}
	// The first-card fallback must resolve the same surface as an accepted
	// hit, after the depth-window loop has chosen which candidate to keep.
	if (payload.found != 0u) resolve_hit(payload, view_direction);
	Payload primary = payload;
	if ((frame.info.w & 4u) != 0u) {
		imageStore(light_out, pixel, vec4(float(primary.found), primary.found != 0u ? primary.distance / max(distance_to_eye, 0.001) * 0.5 : 0.0, distance_to_eye / 50.0, 1.0));
		imageStore(guide_out, pixel, vec4(0.0, 0.0, 1.0, 1.0));
		imageStore(primary_out, pixel, vec4(0.0));
		imageStore(sun_out, pixel, vec4(0.0));
		return;
	}
	if (primary.found == 0u) {
		imageStore(light_out, pixel, vec4(0.0));
		imageStore(guide_out, pixel, vec4(0.0));
		imageStore(sun_out, pixel, vec4(0.0));
		return;
	}
	Slot primary_look = slots[instance_slot(primary.instance)];
	// Unlit scenery's raster material already includes its daylight gain.
	// It receives shadows and local light; true magic keeps its emission.
	bool unlit = (primary_look.geometry.z & SLOT_FULLBRIGHT) != 0u;
	if (unlit && (primary_look.geometry.z & SLOT_UNLIT_SHADOWED) == 0u) {
		imageStore(light_out, pixel, vec4(0.0));
		imageStore(guide_out, pixel, vec4(0.0));
		imageStore(sun_out, pixel, vec4(0.0));
		return;
	}
	bool scenery = (primary_look.geometry.z & SLOT_SCENERY) != 0u;
	bool ground = (primary_look.geometry.z & SLOT_GROUND) != 0u || unlit;
	vec4 primary_surface = vec4(surface_emission(primary_look, primary.uv, 0.0), unlit ? 2.0 : (ground ? 1.0 : 0.0));
	vec4 lava = ground_emission(primary_look, eye + view_direction * primary.distance);
	// Flag 3 carries coverage instead of a fixed RGB emission value. The
	// composite preserves the current animated raster texel, not frame zero.
	if (lava.a > 0.0) primary_surface = vec4(vec3(lava.a), 3.0);
	imageStore(primary_out, pixel, primary_surface);
	if (frame.counts.z > 0u) imageStore(secondary_out, pixel, vec4(primary.secondary, 0.0));
	// A smoothed vertex normal can face away from the camera near a low-poly
	// silhouette while still pointing out of its triangle. Left so, it sends
	// lighting rays into the model and draws a black rim; it is mirrored to
	// the side the surface faces. Mirrored, not reversed: thin blades (the
	// wings of Gamma-200F "Tricker", he103) carry vertex normals that lie
	// almost in their plane. Reversed, such a normal swapped sides with each
	// small turn of the wing, so a blade went from sunlit to black and back
	// from one frame to the next; mirrored, it changes no more than the turn.
	vec3 geometric_normal = primary.normal;
	float facing = dot(normal, geometric_normal);
	if (facing < 0.0) normal = normalize(normal - 2.0 * facing * geometric_normal);
	uint state = hash(uint(pixel.x) * 1973u + uint(pixel.y) * 9277u + frame.info.x * 26699u);
	vec3 origin = eye + view_direction * primary.distance + geometric_normal * (0.02 + distance_to_eye * 0.001);

	vec3 lighting = vec3(0.0);
	vec3 effects = vec3(0.0);
	// The metal reflection's share of this pixel's light and its ray length,
	// for the Ray Reconstruction guides.
	float specular_share = 0.0;
	float specular_distance = 0.0;
	// This frame's sun sample (0 shadowed, 1 lit; below 0 where the sun does
	// not reach the surface anyway).
	float sun_now = -1.0;
	// What the effects give this pixel unshadowed (effect_light's level).
	float effect_now = 0.0;
	if (unlit) {
		float shadow = unlit_shadow(eye + view_direction * primary.distance, 0.02 + distance_to_eye * 0.001, state);
		lighting = frame.time_of_day.rgb * shadow;
		effects = effect_light(origin, normal, true, ON_OTHER, state, effect_now);
		if (frame.sun_color.w > 0.5) sun_now = shadow >= 0.999 ? 1.0 : 0.0;
	} else {
		// Sun: soft shadow through a cone of the sun's angular size.
		vec3 sun = frame.sun_direction.xyz;
		float n_dot_l = dot(normal, sun);
		bool sun_visible = false;
		// A feather or hair card lit from behind passes part of the sun through
		// (seen from there, its side away from the sun). Lit only from the
		// front, a flapping wing's cards turned from full sun to deep shade
		// each time they swung past edge-on to the sun.
		vec3 sun_origin = origin;
		float sun_share = 1.0;
		if (n_dot_l < 0.0 && (primary_look.geometry.z & SLOT_THIN) != 0u) {
			n_dot_l = -n_dot_l;
			sun_origin = origin - geometric_normal * 2.0 * (0.02 + distance_to_eye * 0.001);
			sun_share = THIN_TRANSMISSION;
		}
		if (n_dot_l > 0.0 && frame.sun_color.w > 0.5) {
			vec3 t, b;
			basis(sun, t, b);
			float r = sqrt(random(state)) * frame.sun_direction.w, phi = 6.2831853 * random(state);
			vec3 towards = normalize(sun + (t * cos(phi) + b * sin(phi)) * r);
			float sun_seen = sun_transmission(sun_origin, towards, 200.0) * sun_share;
			sun_visible = sun_seen > 0.5;
			sun_now = sun_seen / max(sun_share, 1e-4);
			lighting += sunlight(n_dot_l, scenery) * sun_seen;
		}

		effects = effect_light(origin, normal, true, ground ? ON_GROUND : ON_FIGURE, state, effect_now);

		// A cosine-weighted diffuse path. Each hit passes on its albedo's colour
		// and adds the sun and effect light reaching it; an escaping ray sees the
		// sky. Past the last hit, a share of the sky stands in for the rest.
		vec3 sky_received = vec3(0.0);
		{
			vec3 throughput = vec3(1.0);
			vec3 p = origin, n = normal;
			for (int i = 0; i < BOUNCES; i++) {
				vec3 t, b;
				basis(n, t, b);
				float r = sqrt(random(state)), phi = 6.2831853 * random(state);
				vec3 direction = normalize(t * r * cos(phi) + b * r * sin(phi) + n * sqrt(max(0.0, 1.0 - r * r)));
				Payload bounce = closest(p, direction, 60.0, RAY_SOLID | RAY_SOFT_EMITTER, state, false, gl_RayFlagsNoneEXT, false);
				if (bounce.found == 0u) {
					vec3 received = throughput * sky(direction);
					lighting += received;
					sky_received += received;
					break;
				}
				Slot hit_look = slots[instance_slot(bounce.instance)];
				vec3 reflected_colour = hit_look.tint.rgb * surface_albedo(hit_look, bounce.uv, 2.0).rgb * instance_tint(bounce.instance);
				if ((hit_look.geometry.z & (SLOT_FULLBRIGHT | SLOT_UNLIT_SHADOWED)) == SLOT_FULLBRIGHT) {
					effects += throughput * reflected_colour;
					break;
				}
				vec4 hit_lava = ground_emission(hit_look, p + direction * bounce.distance);
				reflected_colour *= arena_receiver_gain(hit_look, p + direction * bounce.distance);
				effects += throughput * (surface_emission(hit_look, bounce.uv, 2.0) + hit_lava.rgb);
				throughput *= reflected_colour * (1.0 - hit_lava.a);
				if (hit_lava.a >= 0.999) break;
				bool hit_scenery = (hit_look.geometry.z & SLOT_SCENERY) != 0u;
				vec3 hit_normal = dot(bounce.normal, direction) > 0.0 ? -bounce.normal : bounce.normal;
				p = p + direction * bounce.distance + hit_normal * 0.03;
				n = hit_normal;
				vec3 incoming = vec3(0.0);
				float hit_n_dot_l = dot(n, sun);
				if (hit_n_dot_l > 0.0 && frame.sun_color.w > 0.5 && !sun_occluded(p, sun, 200.0))
					incoming += sunlight(hit_n_dot_l, hit_scenery);
				float bounce_level;
				incoming += effect_light(p, n, false, ON_OTHER, state, bounce_level);
				if (i == BOUNCES - 1) {
					vec3 residual_sky = frame.ambient.rgb * SKY_SHARE * 0.6;
					incoming += residual_sky;
					sky_received += throughput * residual_sky;
				}
				lighting += throughput * incoming;
			}
		}
		// A small unresolved sky contribution keeps ordinary map figures
		// legible in deep night shade. Its hemisphere follows the surface:
		// upward faces see sky, undersides keep the dim ground contribution.
		// Top up sky alone; direct moonlight, lamps and emission keep their
		// complete contribution. Terrain and painted scenery retain shadows.
		if (!ground && !scenery && (frame.info.w & 16u) != 0u && frame.time_of_day.w < 0.45) {
			float dusk = 1.0 - smoothstep(0.10, 0.45, frame.time_of_day.w);
			vec3 hemisphere = mix(sky(vec3(0.0, -1.0, 0.0)), sky_on_level(), clamp(normal.y * 0.5 + 0.5, 0.0, 1.0));
			lighting += max(hemisphere * dusk - sky_received, vec3(0.0));
		}
		if ((primary_look.geometry.z & SLOT_METAL) != 0u) {
			float raster_mask = metal_texels(primary_look, primary.uv);
			float metal = raster_mask * METALNESS;
			if (metal > 0.0) {
				vec3 shine = max(metal_shine(origin, normal, geometric_normal, view_direction, sun_visible, state, specular_distance), lighting * METAL_SHADE_FLOOR);
				specular_share = metal;
				lighting = mix(lighting, shine, metal);
			}
		}
	}
	// Painted arena scenery already carries its daylight: sun and sky may
	// pass the raster's limit only a little, or sunlit slopes wash out.
	// Effect light comes on top, uncapped.
	if (scenery) {
		float peak = max(max(lighting.r, lighting.g), lighting.b);
		lighting *= min(1.0, SCENERY_HEADROOM * frame.ambient.w / max(peak, 1e-4));
	}
	lighting += effects;

	// Temporal accumulation, reprojected through the previous camera and
	// rejected where the surface there differs (moved, uncovered).
	vec4 clip = frame.previous_view_projection * vec4(world, 1.0);
	float history = 0.0;
	vec3 previous = vec3(0.0);
	vec4 sun_sum = vec4(0.0);
	if (clip.w > 0.0 && (frame.info.w & 1u) == 0u) {
		vec2 at = (clip.xy / clip.w * 0.5 + 0.5) * vec2(size) - 0.5;
		ivec2 base = ivec2(floor(at));
		vec2 f = at - vec2(base);
		float expected = length(world - frame.previous_camera_position.xyz);
		float total = 0.0;
		vec4 sum = vec4(0.0);
		for (int i = 0; i < 4; i++) {
			ivec2 q = base + ivec2(i & 1, i >> 1);
			if (q.x < 0 || q.y < 0 || q.x >= size.x || q.y >= size.y) continue;
			vec4 guide = imageLoad(previous_guide, q);
			if (guide.w == 0.0 || (guide.w < 0.0) != scenery) continue;
			if (abs(abs(guide.w) - expected) > 0.03 * expected + 0.05 || dot(guide.xyz, normal) < 0.85) continue;
			float w = ((i & 1) == 1 ? f.x : 1.0 - f.x) * ((i >> 1) == 1 ? f.y : 1.0 - f.y);
			sum += imageLoad(previous_light, q) * w;
			sun_sum += imageLoad(previous_sun, q) * w;
			total += w;
		}
		if (total > 0.05) {
			sum /= total;
			previous = sum.rgb;
			history = sum.a;
			sun_sum /= total;
		}
	}
	// A shadow arrived or left: the old light no longer holds here.
	float sun_seen_before = sun_sum.r, sun_frames = sun_sum.g;
	if (sun_now >= 0.0 && sun_frames >= 1.0 && abs(sun_now - sun_seen_before) > SUN_CHANGE) {
		history = min(history, SUN_CHANGE_HISTORY);
		sun_frames = min(sun_frames, 1.0);
	}
	// An effect's light moved on (a wall of fire sweeping past, a fireball
	// flying by): the old light no longer holds here either, nor the shadows
	// its figures threw, and held over the history they trailed behind it.
	float effect_before = sun_sum.b;
	float effect_change = abs(effect_now - effect_before) / max(max(effect_now, effect_before), EFFECT_FLOOR);
	if (sun_sum.a > 0.5 && effect_change > EFFECT_CHANGE) history = min(history, effect_change > 2.0 * EFFECT_CHANGE ? 1.0 : EFFECT_CHANGE_HISTORY);
	if (sun_now >= 0.0) {
		sun_frames = min(sun_frames + 1.0, SUN_HISTORY);
		imageStore(sun_out, pixel, vec4(mix(sun_seen_before, sun_now, 1.0 / sun_frames), sun_frames, effect_now, 1.0));
	} else {
		imageStore(sun_out, pixel, vec4(0.0, 0.0, effect_now, 1.0));
	}
	history = min(history + 1.0, float(frame.counts.y));
	vec3 result = mix(previous, lighting, 1.0 / history);
	imageStore(light_out, pixel, vec4(result, history));
	imageStore(guide_out, pixel, vec4(normal, scenery ? -distance_to_eye : distance_to_eye));
	if ((frame.info.w & 8u) != 0u) {
		// For the guides: the metal share as a negative surface flag (ground,
		// flagged 1, is never metal) and the reflection's length.
		if (!ground) primary_surface.a = -specular_share;
		imageStore(primary_out, pixel, primary_surface);
		imageStore(secondary_out, pixel, vec4(frame.counts.z > 0u ? primary.secondary : vec3(0.0), specular_distance));
	}
}
"""

## Edge-aware a-trous smoothing of the lighting; the last pass relights the
## raster colour: reflected colour * traced / raster lighting, plus emission.
const FILTER := FRAME + """
layout(local_size_x = 8, local_size_y = 8) in;
layout(set = 1, binding = 0, rgba16f) uniform readonly image2D source;
layout(set = 1, binding = 1, rgba16f) uniform readonly image2D guide;
layout(set = 1, binding = 2, rgba16f) uniform writeonly image2D target;
layout(set = 1, binding = 3, rgba16f) uniform image2D color;
layout(set = 1, binding = 4, rgba16f) uniform readonly image2D primary_surface;
layout(set = 1, binding = 5, rgba16f) uniform readonly image2D secondary_light;
layout(push_constant, std430) uniform Push {
	int step;
	int last;
	int pad0;
	int pad1;
} push;

#ifdef RAY_RECONSTRUCTION
// Compiled only for DLSS Ray Reconstruction (ELPathTracing adds the define):
// one composing pass of the unsmoothed light, which also writes the guides.
// The composed colour is albedo times light plus emission, so the raster
// colour before relighting is the albedo guide. On metal, the ray program's
// shine takes `metal` of that light (the raster colour is not darker for
// being metallic, see METALNESS):
// that share of the albedo is specular, weighted by the GGX lobe's
// directional albedo. The shine uses the colour as a constant reflectance
// (no Fresnel), so the environment term is taken at F0 = 1 and scaled by the
// colour. The hit distance is the reflection ray's length.
layout(set = 1, binding = 6, rgba16f) uniform writeonly image2D rr_diffuse_albedo;
layout(set = 1, binding = 7, rgba16f) uniform writeonly image2D rr_specular_albedo;
layout(set = 1, binding = 8, rgba16f) uniform writeonly image2D rr_normal_roughness;
layout(set = 1, binding = 9, r16f) uniform writeonly image2D rr_hit_distance;
layout(set = 1, binding = 10) uniform sampler2D rr_depth;
layout(set = 1, binding = 11) uniform sampler2D rr_raster_normal;

// As the ray program's metal: METALNESS and the roughness
// of its GGX width.
const float RR_METALNESS = 0.85;
const float RR_METAL_ROUGHNESS = 0.4;

// The split-sum environment term (an analytic fit): scale and bias of F0.
vec2 environment_brdf(float n_dot_v, float roughness) {
	const vec4 c0 = vec4(-1.0, -0.0275, -0.572, 0.022);
	const vec4 c1 = vec4(1.0, 0.0425, 1.04, -0.04);
	vec4 r = roughness * c0 + c1;
	float a004 = min(r.x * r.x, exp2(-9.28 * n_dot_v)) * r.x + r.y;
	return vec2(-1.04, 1.04) * a004 + r.zw;
}

// `normal` is the traced world normal, or zero to use the raster's. `metal`
// is the shine's share of the light, `hit_distance` its ray length.
void store_guides(ivec2 pixel, vec3 albedo, vec3 normal, float metal, float hit_distance) {
	float roughness = 1.0;
	vec3 specular = vec3(0.0);
	float depth = texelFetch(rr_depth, pixel, 0).r;
	if (depth <= 0.0) {
		// The sky is drawn after this pass.
		albedo = vec3(1.0);
		normal = vec3(0.0);
		metal = 0.0;
	} else {
		vec4 raster = texelFetch(rr_raster_normal, pixel, 0);
		roughness = clamp(min(raster.a, 1.0 - raster.a) * (255.0 / 127.0), 0.0, 1.0);
		if (dot(normal, normal) == 0.0) normal = normalize(mat3(frame.camera) * normalize(raster.xyz * 2.0 - 1.0));
		if (metal > 0.0) {
			vec2 uv = (vec2(pixel) + 0.5) / vec2(frame.info.yz);
			vec4 view = frame.inv_projection * vec4(uv * 2.0 - 1.0, depth, 1.0);
			vec3 world = (frame.camera * vec4(view.xyz / view.w, 1.0)).xyz;
			float n_dot_v = max(dot(normal, normalize(frame.camera_position.xyz - world)), 1e-3);
			float mask = metal / RR_METALNESS;
			vec3 base = albedo;
			vec2 lobe = environment_brdf(n_dot_v, RR_METAL_ROUGHNESS);
			specular = base * metal * (lobe.x + lobe.y);
			albedo = base * (1.0 - metal);
			roughness = mix(roughness, RR_METAL_ROUGHNESS, clamp(mask, 0.0, 1.0));
		}
	}
	imageStore(rr_diffuse_albedo, pixel, vec4(clamp(albedo, vec3(0.0), vec3(1.0)), 1.0));
	imageStore(rr_specular_albedo, pixel, vec4(clamp(specular, vec3(0.0), vec3(1.0)), 1.0));
	imageStore(rr_normal_roughness, pixel, vec4(normal, roughness));
	imageStore(rr_hit_distance, pixel, vec4(metal > 0.0 ? hit_distance : 0.0));
}
#endif

const float KERNEL[3] = float[](3.0 / 8.0, 1.0 / 4.0, 1.0 / 16.0);

vec3 to_display(vec3 linear) {
	return mix(1.055 * pow(linear, vec3(1.0 / 2.4)) - 0.055, 12.92 * linear, lessThanEqual(linear, vec3(0.0031308)));
}

vec3 to_linear(vec3 display) {
	return mix(pow((display + 0.055) / 1.055, vec3(2.4)), display / 12.92, lessThanEqual(display, vec3(0.04045)));
}

// Traced light against the raster's, through a tone curve as eyes or a
// camera take daylight: shade (a ratio below 1) is lifted and full daylight
// and anything brighter, such as spell light, pass unchanged. The curve meets
// the identity smoothly at 1, so nothing ends brighter than in the sun.
// It eases off with a weaker sky and at night, without lifting darkness as
// if the camera were still viewing daylight.
#define SHADE_LIFT (1.5 * min(frame.tuning.x, 1.0) * frame.time_of_day.w)
vec3 exposed(vec3 ratio) {
	float q = dot(ratio, vec3(0.2126, 0.7152, 0.0722));
	if (q <= 0.0 || q >= 1.0) return ratio;
	return ratio * (1.0 + SHADE_LIFT * (1.0 - q) * (1.0 - q));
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
// and metal pass unchanged.
const float SURFACE_KNEE = 0.75;
const float SURFACE_CEILING = 1.1;
const vec2 BRIGHT_PAINT = vec2(0.5, 0.8);
const float BRIGHT_ROOM = 0.06;
vec3 shouldered(vec3 painted, vec3 ratio) {
	vec3 lit = painted * ratio;
	vec3 base = painted * min(ratio, vec3(1.0));
	const vec3 LUMA = vec3(0.2126, 0.7152, 0.0722);
	float y = dot(lit, LUMA);
	float paint = dot(painted, LUMA);
	float knee = max(paint, SURFACE_KNEE);
	float room = mix(max(SURFACE_CEILING - knee, 0.05), BRIGHT_ROOM, smoothstep(BRIGHT_PAINT.x, BRIGHT_PAINT.y, paint));
	if (y <= knee) return lit;
	float goal = knee + room * (1.0 - exp(-(y - knee) / room));
	float floor_y = dot(base, LUMA);
	float added = y - floor_y;
	if (added <= 1e-5) return lit;
	float kept = clamp((goal - floor_y) / added, 0.0, 1.0);
	return base + (lit - base) * kept;
}

void main() {
	ivec2 pixel = ivec2(gl_GlobalInvocationID.xy);
	ivec2 size = ivec2(frame.info.yz);
	if (pixel.x >= size.x || pixel.y >= size.y) return;
	vec4 g = imageLoad(guide, pixel);
	vec4 center = imageLoad(source, pixel);
	if (g.w == 0.0) {
		if (push.last == 0) imageStore(target, pixel, center);
		else if ((frame.info.w & 2u) != 0u) imageStore(color, pixel, vec4(0.02, 0.02, 0.03, 1.0));  // untraced
#ifdef RAY_RECONSTRUCTION
		// Untraced (unlit scenery): its raster colour is all albedo.
		else store_guides(pixel, imageLoad(color, pixel).rgb, vec3(0.0), 0.0, 0.0);
#endif
		return;
	}
#ifdef RAY_RECONSTRUCTION
	// The reconstruction removes the noise: the light stays as traced.
	vec3 filtered = center.rgb;
#else
	float d = abs(g.w);
	float luminance = dot(center.rgb, vec3(0.299, 0.587, 0.114));
	float sigma = 0.3 * (luminance + 0.05) * mix(4.0, 1.0, clamp(center.a / 16.0, 0.0, 1.0));
	vec3 sum = vec3(0.0);
	float total = 0.0;
	for (int y = -2; y <= 2; y++) {
		for (int x = -2; x <= 2; x++) {
			ivec2 q = pixel + ivec2(x, y) * push.step;
			if (q.x < 0 || q.y < 0 || q.x >= size.x || q.y >= size.y) continue;
			vec4 gq = imageLoad(guide, q);
			if (gq.w == 0.0) continue;
			vec3 s = imageLoad(source, q).rgb;
			float w = KERNEL[abs(x)] * KERNEL[abs(y)];
			w *= pow(max(dot(gq.xyz, g.xyz), 0.0), 32.0);
			w *= exp(-abs(abs(gq.w) - d) / (0.01 * d * float(push.step) + 0.02));
			w *= exp(-abs(dot(s, vec3(0.299, 0.587, 0.114)) - luminance) / sigma);
			sum += s * w;
			total += w;
		}
	}
	vec3 filtered = total > 0.0 ? sum / total : center.rgb;
#endif
	if (push.last == 0) {
		imageStore(target, pixel, vec4(filtered, center.a));
		return;
	}
	bool scenery = g.w < 0.0;
	vec4 c = imageLoad(color, pixel);
	if ((frame.info.w & 2u) != 0u) c.rgb = filtered * 0.5;  // lighting view
	else {
		vec4 surface = imageLoad(primary_surface, pixel);
		// The adventure ground already draws at full texture colour when the
		// raster shadow map is off. Keep its water, fog and detail in that colour.
		// Painted map objects receive their gain in their raster material;
		// terrain remains at full paint under PT, including its lamp overlays.
		vec3 raster = surface.a > 1.5 && surface.a < 2.5 ? frame.time_of_day.rgb : (surface.a > 0.5 ? vec3(1.0) : frame.ambient.rgb + sun_term(dot(g.xyz, frame.sun_direction.xyz), scenery));
		vec3 emission = surface.a > 2.5 ? c.rgb * clamp(surface.rgb, vec3(0.0), vec3(1.0)) : min(surface.rgb, c.rgb);
#ifdef RAY_RECONSTRUCTION
		store_guides(pixel, c.rgb - emission, g.xyz, max(-surface.a, 0.0), imageLoad(secondary_light, pixel).a);
#endif
		vec3 painted = c.rgb - emission;
		// Retain the albedo of dark surfaces: a daylight-sized denominator
		// floor suppressed spell light once real ambient energy fell at night.
		vec3 ratio = exposed(filtered / max(raster, vec3(0.0001)));
		// Metal keeps its traced highlights (surface.a is minus its share).
		c.rgb = (surface.a < 0.0 ? painted * ratio : shouldered(painted, ratio)) + emission;
		if (frame.counts.z > 0u && (frame.info.w & 4u) == 0u) {
			vec3 secondary = imageLoad(secondary_light, pixel).rgb;
			if (any(greaterThan(secondary, vec3(0.0)))) {
				// Native D3D adds the encoded vertex color after texturing.
				vec3 base = clamp(c.rgb, 0.0, 1.0);
				float edge = 1.0;
				if (scenery && frame.arena_edge.w > 0.5 && frame.arena_edge.z < 1.0) {
					vec2 uv = (vec2(pixel) + 0.5) / vec2(size);
					vec4 ray = frame.inv_projection * vec4(uv * 2.0 - 1.0, 1.0, 1.0);
					vec3 direction = normalize(mat3(frame.camera) * (ray.xyz / ray.w));
					edge = arena_edge_factor(frame.camera_position.xyz + direction * abs(g.w));
				}
				c.rgb += (to_linear(min(to_display(base) + secondary, vec3(1.0))) - base) * edge;
			}
		}
	}
	imageStore(color, pixel, c);
}
"""

## The guide pass enables its extra output bindings in the filter shader.
static func reconstruction_filter() -> String:
	return FILTER.replace("#version 460", "#version 460\n#define RAY_RECONSTRUCTION")
