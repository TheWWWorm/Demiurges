shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;

// Original SpellShop cells 8..11 are four bright swirling fireballs.
// Cells 0..7 are smoke/a spark and never enter this effect.
uniform sampler2D flame_atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform bool native_flame = false;
uniform float fire_seed = 0.0;
uniform float night_strength : hint_range(0.0, 1.0) = 0.0;

void vertex() {
	// Spherical billboard: four vertices per source, no emitter simulation.
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

vec4 flame_cell(float frame, vec2 uv) {
	float cell = 8.0 + mod(frame, 4.0);
	vec2 tile = vec2(mod(cell, 4.0), 3.0 - floor(cell / 4.0));
	// Stay inside each native cell so mip/filter skirts cannot show smoke.
	return texture(flame_atlas, (tile + mix(vec2(0.015), vec2(0.985), uv)) * 0.25);
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float flame_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), f.x), mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	if (night_strength <= 0.0001) discard;
	vec2 p = (UV - vec2(0.5)) * 2.0;
	float edge = 1.0 - smoothstep(0.82, 1.0, length(p));
	vec3 colour;
	float opacity;
	if (native_flame) {
		float frame = TIME * 7.0 + fire_seed;
		vec4 fire = mix(flame_cell(floor(frame), UV), flame_cell(floor(frame) + 1.0, UV), smoothstep(0.0, 1.0, fract(frame)));
		colour = fire.rgb;
		opacity = fire.a * edge;
	} else {
		// Asset-free fallback still has ragged, rising flame detail rather
		// than an opaque orange sphere. Installed games use the native art.
		float t = TIME + fire_seed;
		float noise = flame_noise(p * 4.5 + vec2(0.0, t * 1.7));
		noise += flame_noise(p * 9.0 + vec2(t * 0.17, t * 3.0)) * 0.45;
		float radius = length(p) + (noise - 0.7) * 0.26;
		float core = 1.0 - smoothstep(0.05, 0.67, radius);
		float body = (1.0 - smoothstep(0.52, 0.83, radius)) * edge;
		colour = mix(vec3(0.7, 0.035, 0.002), vec3(1.0, 0.43, 0.025), smoothstep(0.0, 0.6, core));
		colour = mix(colour, vec3(1.0, 0.95, 0.6), smoothstep(0.4, 0.95, core));
		opacity = body;
	}
	// Unshaded additive passes emit their ALBEDO directly. EMISSION alone
	// is discarded by this path, leaving an invisible but working lamp.
	ALBEDO = colour * 1.8;
	ALPHA = opacity * night_strength;
}
