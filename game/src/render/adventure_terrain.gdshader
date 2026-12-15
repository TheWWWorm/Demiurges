shader_type spatial;
// Lit only by the sun's shadow: the ground keeps its texture colour where the
// sun reaches it and darkens by `shadow_strength` in the silhouette shadows
// the original lays on the ground (the sun pass draws it then; without
// silhouettes, emission does); ambient light and highlights stay off.
render_mode cull_disabled, ambient_light_disabled, specular_disabled;
uniform float shadow_strength = 0.0;
// Linear illumination of the painted ground. PT supplies its own light and
// keeps this at one; local lamps below remain independent of daylight.
uniform float time_of_day_gain = 1.0;
uniform bool lava_enabled = false;
uniform sampler2D lava_emission : source_color, filter_linear, repeat_disable;
uniform vec2 lava_bounds = vec2(1.0);
// Actual daylight in the reflected viewport, including while PT keeps the
// terrain's raster gain neutral and relights it in its own composite.
uniform float reflection_light_gain = 1.0;
// The tracer lights the ground round the pooled lamps itself, independently of
// daylight. The nodes' lamps (ground_lights) it leaves to this shader.
uniform bool traced_lighting = false;
varying float shadow_weight;
uniform sampler2D tiles : source_color, filter_linear_mipmap, repeat_disable;
uniform int columns;
uniform float tile_side;
uniform float pitch;
uniform float tile_margin;
uniform vec2 atlas_size;
// Optional surface detail from the original painted texture. No geometry or
// extra assets; animated liquid tiles keep their original appearance.
uniform bool detail_enabled = false;
uniform vec3 detail_sun = vec3(0.6634, 0.6428, -0.3830);
// Generated landscapes use their world-scale fields across tile seams.
uniform bool wilderness_enabled = false;
uniform bool relief_enabled = false;
uniform sampler2D wilderness_detail : filter_linear, repeat_disable;
uniform vec2 wilderness_size = vec2(1.0);
// The optional water surface uses the original liquid masks for its shores.
uniform bool water_enabled = false;
uniform float water_level = 0.0;
uniform sampler2D shore_depth : filter_linear, repeat_disable;
uniform sampler2D water_weights : filter_linear, repeat_disable;
uniform vec2 water_atlas_size = vec2(1.0);
uniform bool water_reflection_enabled = false;
uniform sampler2D water_reflection : source_color, filter_linear, repeat_disable;
// World-space rectangles from active, authored EL2 rain particles.
uniform int water_rain_count = 0;
uniform vec4 water_rain_areas[64];
const float WATER_SIDE = 32.0;
const float WATER_PITCH = 34.0;
// Fog (ELFog) as the original's mist pass draws it: per map corner a mist
// opacity (unexplored 255, remembered 133, visible 0 of 255; a corner takes
// its most fogged tile), moving toward the new value at 150/255 a second
// (`fog_fade` is the change allowed since the masks last changed), spread
// over each cell's two triangles (adventure_fog.gdshaderinc). The mist
// texture (ELFogMist) repeats every 20 tiles and drifts along the rows.
// Coloured lamps of map objects (ELAdventureEffects.SPEC_LIGHTS): two entries
// each, (x, y north, radius, 0) in units and (r, g, b, 0).
uniform int ground_light_count = 0;
uniform vec4 ground_lights[64];
uniform sampler2D ground_light_falloff : filter_linear, repeat_disable;
uniform int object_light_count = 0;
uniform vec4 object_lights[16];

uniform bool fog_enabled = false;
uniform sampler2D fog_from : filter_linear, repeat_disable;
uniform sampler2D fog_to : filter_linear, repeat_disable;
uniform ivec2 fog_size = ivec2(1, 1);
uniform float fog_fade = 1.0;
uniform sampler2D fog_mist : filter_linear, repeat_enable;
uniform float fog_drift = 0.0;
const float MIST_SCALE = 0.05;
#include "res://src/render/adventure_fog.gdshaderinc"
// Second-game colourless zones for the current level (ELAdventureTerrain.colorless_layer):
// per cell a grey index (0 colour, 1 grey, n >= 2 weight tile n - 2) and quarter turns.
uniform bool clrless_enabled = false;
uniform sampler2D clrless_cells : filter_nearest, repeat_disable;
uniform sampler2D clrless_weights : filter_linear, repeat_disable;
uniform int clrless_columns = 1;
uniform vec2 clrless_atlas = vec2(1.0);
uniform ivec2 clrless_size = ivec2(1, 1);
const float CLRLESS_SIDE = 32.0;
const float CLRLESS_PITCH = 34.0;
varying vec2 cell;
varying float terrain_height;

void vertex() {
	cell = vec2(VERTEX.x, -VERTEX.z) / 2.0;
	terrain_height = VERTEX.y;
	if (!relief_enabled) {
		NORMAL = vec3(0.0, 1.0, 0.0);
	}
}

vec3 to_srgb(vec3 c) {
	return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), c));
}

vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

#include "res://src/render/water_ripples.gdshaderinc"

vec2 rain_ring_slope(vec2 point) {
	float rain = 0.0;
	for (int i = 0; i < water_rain_count; i++) {
		vec4 area = water_rain_areas[i];
		vec2 inside = area.zw - abs(point - area.xy);
		rain = max(rain, smoothstep(0.0, 2.5, min(inside.x, inside.y)));
	}
	if (rain <= 0.0) return vec2(0.0);
	// The rings stay in world space as the original tile frames and UVs change.
	// A ring fits within reach of the four surrounding lattice points.
	// The original's rings are only the rain particles' own splashes, a few
	// scattered over the view (#444). A ring at every lattice point each cycle
	// covered the water in a regular grid, two to a cell: here a point of a
	// coarser lattice rings in RING_SHARE of its cycles, at a new place each time.
	const float RING_GRID = 0.55;
	const float RING_SHARE = 0.15;
	vec2 grid = point * RING_GRID;
	vec2 base = floor(grid);
	vec2 slope = vec2(0.0);
	for (int i = 0; i < 4; i++) {
		vec2 site = base + vec2(float(i % 2), float(i / 2));
		float phase = fract(sin(dot(site, vec2(19.71, 81.7))) * 27417.37);
		float cycle = floor(TIME * 1.23 + phase);
		vec3 key = vec3(site, mod(cycle, 997.0));
		vec3 hash = fract(sin(vec3(dot(key, vec3(91.31, 57.61, 12.97)), dot(key, vec3(74.17, 113.9, 47.53)), dot(key, vec3(37.19, 23.11, 71.3)))) * 27417.37);
		if (hash.z >= RING_SHARE) continue;
		// Measured on the former 1.18-per-unit lattice, so the rings keep their size.
		vec2 offset = (grid - site - (hash.xy - 0.5) * 0.70) / RING_GRID * 1.18;
		float distance = length(offset);
		float age = fract(TIME * 1.23 + phase);
		float radius = mix(0.03, 0.43, age);
		float band = (distance - radius) * 13.0;
		float envelope = (1.0 - smoothstep(0.5, 1.0, abs(band))) * smoothstep(0.0, 0.15, age) * (1.0 - age);
		slope += offset / max(distance, 0.001) * sin(band * 3.14159) * envelope;
	}
	return slope * rain;
}

vec3 water_surface(vec3 original, vec2 weights, vec3 view, vec2 screen_uv, mat3 view_basis, float ripple_fade, float pixel_footprint, bool srgb) {
	float bog = clamp(weights.g / weights.r, 0.0, 1.0);
	// Leave the exposed slope as wet earth above the moving water.
	float bank_height = terrain_height - water_level;
	float coverage = weights.r * (1.0 - smoothstep(0.06, 0.41, bank_height) * (1.0 - bog));
	// Drift broad ripples and smaller chop in different directions through
	// world space. Both continue across the original terrain tile edges.
	vec2 point = cell * 2.0;
	vec4 ripple = water_ripples(point);
	float crest_height = ripple.x;
	float wind = ripple_fade * mix(1.0, 0.36, bog);
	vec2 slope = ripple.yz * vec2(1.0, -1.0) * wind;
	vec2 depth_uv = (cell + 0.5) / vec2(textureSize(shore_depth, 0));
	float coast = textureLod(shore_depth, depth_uv, 0.0).r * (255.0 / 8.0);
	float channel = smoothstep(0.4, 4.8, coast + ripple.x * 0.22);
	vec2 rain = vec2(0.0);
	if (water_rain_count > 0 && ripple_fade > 0.0 && coverage > 0.4) {
		rain = rain_ring_slope(point) * vec2(1.0, -1.0) * ripple_fade * smoothstep(0.4, 0.95, coverage) * 0.24;
	}
	slope += rain;
	vec3 normal = normalize(vec3(slope.x, 1.0, slope.y));
	vec3 sun = normalize(detail_sun);
	float grazing = 1.0 - clamp(dot(normal, view), 0.0, 1.0);
	// Clear water still reflects the sky from the map's steep default view.
	float fresnel = mix(0.055 + 0.48 * pow(grazing, 2.5), 0.18 * pow(grazing, 4.0), bog);
	// Bog's duckweed has no sun glint. Keep it on the water share of mixed tiles.
	// Broaden undersampled glints and reduce their peak to keep their energy
	// bounded. The footprint was measured before the water coverage branch:
	// normal derivatives inside it would be undefined across shoreline quads.
	vec3 half_vector = sun + view;
	float normal_spread = min(pixel_footprint * 0.35, 0.22);
	float normal_variance = normal_spread * normal_spread;
	float shininess = 1.0 / (1.0 / 45.0 + normal_variance * 2.0);
	float glint = pow(max(dot(normal, half_vector / max(length(half_vector), 0.0001)), 0.0), shininess)
		* (shininess / 45.0) * ripple_fade * (1.0 - bog);
	float crest = smoothstep(0.12, 0.62, crest_height) * ripple_fade * (1.0 - bog);
	// Short washes recede from the bank, broken up along the shore.
	float wash = coast + 0.20 * crest_height + 0.13 * sin(1.9 * TIME + ripple.x);
	float shore = (1.0 - smoothstep(0.12, 0.39, abs(wash - 0.83))) * coverage;
	float foam = shore * smoothstep(-0.19, 0.45, crest_height) * ripple_fade * (1.0 - bog);
	// Rain rings catch the sky even at steep view angles. Foam masks the reflection.
	fresnel += min(length(rain) * 0.6, 0.18) * (1.0 - foam);
	// Match the linear water lighting in both renderers. Compatibility
	// supplies the terrain sample in display space.
	vec3 base = srgb ? to_linear(original) : original;
	float sky_height = clamp(reflect(-view, normal).y, 0.0, 1.0);
	vec3 sky = to_linear(mix(vec3(0.63, 0.72, 0.77), vec3(0.39, 0.61, 0.80), sky_height));
	if (water_reflection_enabled && bog < 1.0) {
		vec2 offset = (view_basis * vec3(slope.x, 0.0, slope.y)).xy * 0.043;
		vec2 uv = vec2(1.0 - screen_uv.x, screen_uv.y) + offset;
		vec2 edge = min(uv, 1.0 - uv);
		vec4 mirror = texture(water_reflection, uv);
		float reflected = mirror.a * smoothstep(0.0, 0.025, min(edge.x, edge.y)) * (1.0 - bog);
		// The transparent viewport stores premultiplied edges.
		vec3 reflected_colour = clamp(mirror.rgb / max(mirror.a, 0.001), 0.0, 1.0);
		if (srgb) reflected_colour = to_linear(reflected_colour);
		// The reflected viewport already sees the scene's night lighting.
		// Undo the gain applied to this painted ground below for this sample.
		reflected_colour /= max(reflection_light_gain, 0.0001);
		sky = mix(sky, reflected_colour, reflected);
		fresnel = mix(fresnel, max(fresnel, 0.40), reflected);
	}
	vec3 sparkle = to_linear(vec3(0.66, 0.79, 0.85));
	float ring_light = dot(rain, sun.xz);
	vec3 shallows = to_linear(vec3(0.24, 0.52, 0.49));
	vec3 deep = to_linear(vec3(0.064, 0.195, 0.265));
	vec3 liquid = mix(shallows, deep, sqrt(channel));
	float clear = 1.0 - bog;
	// A shallow shelf catches moving bands of refracted light. Slope
	// shading keeps the swells visible outside the sun reflection.
	float caustic = smoothstep(0.56, 0.96, 1.0 - abs(ripple.x * 2.7 + ripple.y));
	float facing = clamp(dot(normal, sun) - sun.y, -0.5, 0.5);
	liquid *= 1.0 + wind * (ripple.w + facing * 1.4 + (1.0 - channel) * caustic * 0.28);
	liquid = mix(liquid, base * (1.0 + ripple.w * wind * 0.36), bog);
	vec3 waves = liquid * (1.0 + ring_light);
	vec3 water = mix(waves, sky, fresnel) + sparkle * (0.32 * glint + 0.062 * crest + 0.26 * foam + 0.4 * max(ring_light, 0.0));
	// Contact shadow on the wet bank follows the authored shore mask.
	float bank = 4.0 * coverage * (1.0 - coverage) * clear;
	vec3 enhanced = mix(base, water, coverage) * (1.0 - 0.45 * bank);
	return srgb ? to_srgb(enhanced) : enhanced;
}

void fragment() {
	// Rounded: a perspective view interpolates the per-cell constants with
	// small errors, and truncation would pick the neighbouring atlas tile.
	int frame = int(floor(TIME * 10.0)) % max(1, int(round(UV2.y)));
	int index = int(round(UV2.x)) + frame;
	vec2 start = vec2(float(index % columns), float(index / columns)) * pitch + vec2(tile_margin);
	vec2 tex_uv = (start + UV * tile_side) / atlas_size;
	// Filter fine ground detail as it recedes instead of sampling only the
	// full-resolution tiles. The four-texel gutter remains separate through
	// level two; coarser atlas levels would mix unrelated neighbouring tiles.
	vec2 footprint_x = dFdx(UV) * tile_side;
	vec2 footprint_y = dFdy(UV) * tile_side;
	float footprint = max(length(footprint_x), length(footprint_y));
	float terrain_lod = clamp(log2(max(footprint, 1.0)), 0.0, 2.0);
	ALBEDO = textureLod(tiles, tex_uv, terrain_lod).rgb;
	if (relief_enabled) {
		vec3 ground_normal = normalize(mat3(INV_VIEW_MATRIX) * NORMAL);
		float slope = dot(ground_normal - vec3(0.0, 1.0, 0.0), normalize(vec3(-0.55, 0.72, 0.42)));
		ALBEDO *= 1.0 + clamp(slope * 0.82, -0.32, 0.23);
	}
	if (wilderness_enabled) {
		vec2 field_uv = (cell + vec2(0.5)) / wilderness_size;
		vec3 field = texture(wilderness_detail, field_uv).rgb;
		vec3 uphill = texture(wilderness_detail, field_uv + vec2(1.65, 1.05) / wilderness_size).rgb;
		vec3 downhill = texture(wilderness_detail, field_uv - vec2(1.65, 1.05) / wilderness_size).rgb;
		float slope_light = relief_enabled ? 0.0 : clamp((uphill.g - downhill.g) * 0.39, -0.15, 0.16);
		float wooded = smoothstep(0.25, 0.82, field.r);
		float bank = field.b * (1.0 - min(uphill.b, downhill.b));
		float variation = 1.0 + slope_light + (field.g - 0.53) * 0.20 - wooded * 0.18 - bank * 0.11;
		vec3 tint = mix(vec3(1.035, 1.01, 0.94), vec3(0.86, 0.97, 0.95), wooded);
		ALBEDO *= mix(vec3(1.0), tint * variation, smoothstep(0.45, 0.98, field.b));
	}
	if (detail_enabled && int(round(UV2.y)) == 1) {
		vec2 dx = dFdx(UV);
		vec2 dy = dFdy(UV);
		float edge = min(min(UV.x, UV.y), min(1.0 - UV.x, 1.0 - UV.y)) * tile_side;
		// Fade before the source texels become too small, and at tile borders
		// where the atlas gutter cannot describe the neighbouring ground.
		float fade = (1.0 - smoothstep(1.25, 3.5, footprint)) * smoothstep(0.0, 2.0, edge);
		if (fade > 0.0) {
			vec2 px = 1.0 / atlas_size;
			vec3 left = textureLod(tiles, tex_uv - vec2(px.x, 0.0), terrain_lod).rgb;
			vec3 right = textureLod(tiles, tex_uv + vec2(px.x, 0.0), terrain_lod).rgb;
			vec3 down = textureLod(tiles, tex_uv - vec2(0.0, px.y), terrain_lod).rgb;
			vec3 up = textureLod(tiles, tex_uv + vec2(0.0, px.y), terrain_lod).rgb;
			vec3 weights = vec3(0.2126, 0.7152, 0.0722);
			vec2 slope = vec2(dot(right - left, weights), dot(up - down, weights));
			vec3 normal = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
			vec3 p2 = cross(dFdy(VERTEX), normal);
			vec3 p1 = cross(normal, dFdx(VERTEX));
			vec3 tangent = p2 * dx.x + p1 * dy.x;
			vec3 bitangent = p2 * dx.y + p1 * dy.y;
			float scale = inversesqrt(max(max(dot(tangent, tangent), dot(bitangent, bitangent)), 1e-12));
			vec3 relief = normalize(normal - (tangent * slope.x + bitangent * slope.y) * scale * 1.4);
			vec3 sun = normalize((VIEW_MATRIX * vec4(detail_sun, 0.0)).xyz);
			float light = clamp(dot(relief - normal, sun) * 0.7, -0.08, 0.08);
			vec3 lo = min(ALBEDO, min(min(left, right), min(down, up)));
			vec3 hi = max(ALBEDO, max(max(left, right), max(down, up)));
			vec3 enhanced = clamp(ALBEDO + (ALBEDO - (left + right + down + up) * 0.25) * 0.3, lo, hi);
			ALBEDO = mix(ALBEDO, enhanced * (1.0 + light), fade);
		}
	}
	// Wet earth darkens where the bank dips below the inland grade.
	float wet_bank = smoothstep(0.015, 0.34, -terrain_height) * smoothstep(0.0, 0.14, terrain_height - water_level);
	ALBEDO *= 1.0 - wet_bank * (OUTPUT_IS_SRGB ? 0.24 : 0.45);
	if (water_enabled) {
		vec2 water_start = vec2(float(index % columns), float(index / columns)) * WATER_PITCH + vec2(1.0);
		vec2 weights = texture(water_weights, (water_start + UV * WATER_SIDE) / water_atlas_size).rg;
		float ripple_fade = 1.0 - smoothstep(0.035, 0.19, length(dFdx(cell)) + length(dFdy(cell)));
		float water_footprint = 2.0 * max(length(dFdx(cell)), length(dFdy(cell)));
		if (weights.r > 0.0) {
			ALBEDO = water_surface(ALBEDO, weights, mat3(INV_VIEW_MATRIX) * VIEW,
				SCREEN_UV, mat3(VIEW_MATRIX), ripple_fade, water_footprint, OUTPUT_IS_SRGB);
		}
	}
	if (clrless_enabled) {
		ivec2 at = clamp(ivec2(floor(cell)), ivec2(0), clrless_size - ivec2(1));
		vec4 grey = texelFetch(clrless_cells, at, 0);
		int kind = int(grey.r * 255.0 + 0.5) + int(grey.g * 255.0 + 0.5) * 256;
		if (kind > 0) {
			float weight = 1.0;
			if (kind > 1) {
				// The weight tile is stored in its canonical corner order; turn
				// the cell-local position the way the terrain mesh turns its UVs.
				vec2 local = clamp(cell - vec2(at), vec2(0.0), vec2(1.0));
				int turns = int(grey.b * 255.0 + 0.5);
				for (int i = 0; i < turns; i++) local = vec2(local.y, 1.0 - local.x);
				int tile = kind - 2;
				vec2 origin = vec2(float(tile % clrless_columns), float(tile / clrless_columns)) * CLRLESS_PITCH + vec2(1.0);
				weight = texture(clrless_weights, (origin + local * CLRLESS_SIDE) / clrless_atlas).r;
			}
			// Grey is the plain mean of the 8-bit colour channels.
			vec3 colour = OUTPUT_IS_SRGB ? ALBEDO : to_srgb(ALBEDO);
			colour = mix(colour, vec3((colour.r + colour.g + colour.b) / 3.0), weight);
			ALBEDO = OUTPUT_IS_SRGB ? colour : to_linear(colour);
		}
	}
	float lava = lava_enabled ? texture(lava_emission, cell * 2.0 / lava_bounds).a : 0.0;
	vec3 daylight = (OUTPUT_IS_SRGB ? to_linear(ALBEDO) : ALBEDO) * mix(time_of_day_gain, 1.0, lava);
	ALBEDO = OUTPUT_IS_SRGB ? to_srgb(daylight) : daylight;
	if (object_light_count > 0 && !traced_lighting) {
		vec3 point = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
		vec3 added = vec3(0.0);
		for (int i = 0; i < object_light_count; i++) {
			vec4 lamp = object_lights[i * 2];
			vec3 toward = lamp.xyz - point;
			float distance = length(toward);
			float reach = max(1.0 - distance / lamp.w, 0.0);
			added += object_lights[i * 2 + 1].rgb * reach * reach * max(toward.y / max(distance, 0.01), 0.0);
		}
		vec3 base = OUTPUT_IS_SRGB ? to_linear(ALBEDO) : ALBEDO;
		vec3 painted = textureLod(tiles, tex_uv, terrain_lod).rgb;
		if (OUTPUT_IS_SRGB) painted = to_linear(painted);
		base += painted * added;
		ALBEDO = OUTPUT_IS_SRGB ? to_srgb(base) : base;
	}
	if (ground_light_count > 0) {
		// Object lamps: a quad per lamp with the falloff texture, added in
		// display space over the ground, under the mist.
		vec2 point = cell * 2.0;
		vec3 added = vec3(0.0);
		for (int i = 0; i < ground_light_count; i++) {
			vec4 lamp = ground_lights[i * 2];
			vec2 offset = (point - lamp.xy) / lamp.z;
			if (abs(offset.x) >= 1.0 || abs(offset.y) >= 1.0) continue;
			float reach = texture(ground_light_falloff, vec2(offset.x, -offset.y) * 0.5 + 0.5).a;
			added += ground_lights[i * 2 + 1].rgb * reach;
		}
		// The tracer still has to bring this colour down to the hour's light,
		// so the lamps are added to the ground as lit and scaled up with it.
		float daylight_left = traced_lighting ? max(reflection_light_gain, 0.02) : 1.0;
		vec3 ground = (OUTPUT_IS_SRGB ? to_linear(ALBEDO) : ALBEDO) * daylight_left;
		vec3 colour = min(to_srgb(ground) + added, vec3(1.0));
		ALBEDO = OUTPUT_IS_SRGB ? colour : to_linear(colour) / daylight_left;
	}
	if (fog_enabled) {
		float alpha = fog_opacity(cell);
		vec3 mist = texture(fog_mist, cell * MIST_SCALE + vec2(0.0, fog_drift)).rgb;
		mist = to_srgb(to_linear(mist) * time_of_day_gain);
		// Blended in display space, as the original's alpha blend.
		vec3 shown = mix(OUTPUT_IS_SRGB ? ALBEDO : to_srgb(ALBEDO), mist, alpha);
		ALBEDO = OUTPUT_IS_SRGB ? shown : to_linear(shown);
		// The mist is drawn over the shadows.
		shadow_weight = shadow_strength * (1.0 - alpha);
	} else {
		shadow_weight = shadow_strength;
	}
	// Up, whichever side of the double-sided ground mesh is drawn.
	if (!relief_enabled) {
		NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	}
	// With silhouettes on, the shadowed sun gives the whole colour in its own
	// pass: splitting it between this pass and the sun's (added together after
	// display encoding by the compatibility renderer) would brighten the ground.
	EMISSION = shadow_strength > 0.0 ? vec3(0.0) : ALBEDO;
}

void light() {
	// The original darkens the ground by shadow_strength as shown on screen;
	// this light is linear, so the shown factor is decoded from display space.
	if (LIGHT_IS_DIRECTIONAL && shadow_strength > 0.0) DIFFUSE_LIGHT += vec3(pow(1.0 - shadow_weight + shadow_weight * ATTENUATION, 2.2));
}
