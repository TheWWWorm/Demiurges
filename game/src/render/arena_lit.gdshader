shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;
// Arena scenery: the original texture, lit as arena_light describes.
// One-sided, as D3D-era back-face culling draws it (like the backdrop ring):
// the authored standing view (Default1) stands outside the walls of closed
// arenas such as the first game's «Круг времени» and looks in through their
// backs; drawn double-sided, the near wall filled the screen with darkness.
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 albedo_tint : source_color = vec4(1.0);
uniform sampler2D window_mask : hint_default_black, filter_linear_mipmap, repeat_enable;
uniform vec3 glyph_light = vec3(0.0);
uniform bool portico = false;
varying vec3 local_point;
uniform float city_fill = 0.0;
uniform float city_pane = 0.0;
uniform bool leaded_glass = false;
uniform float window_gain = 0.0;
uniform float alpha_cutoff = 0.5;
#include "res://src/render/arena_light.gdshaderinc"

void vertex() {
	local_point = VERTEX;
	arena_world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// Ambient occlusion in hall mesh coordinates. The recessed wall receives
// less skylight than the column fronts, especially under the cornice.
float portico_exposure(vec3 p) {
	p.x = abs(p.x);
	float porch = smoothstep(2.15, 2.4, p.y) * (1.0 - smoothstep(8.35, 9.0, p.y));
	float recess = 1.0 - smoothstep(-17.5, -12.8, p.z);
	float canopy = smoothstep(5.2, 8.6, p.y);
	float exposure = 1.0 - porch * (0.32 * recess + 0.38 * canopy);
	float column = min(abs(p.x - 2.4), abs(p.x - 5.9));
	float base = length(vec3(max(column - 0.54, 0.0), p.y - 2.4, max(abs(p.z + 14.0) - 0.54, 0.0)));
	float statue = length((p - vec3(6.04, 1.99, -10.65)) * vec3(1.0, 1.7, 0.7));
	return exposure * mix(0.42, 1.0, smoothstep(0.0, 0.88, min(base, statue)));
}

void fragment() {
	vec4 base = texture(albedo_texture, UV) * albedo_tint;
	ALBEDO = arena_receiver_albedo(base.rgb, arena_world_position);
	if (portico) {
		ALBEDO *= mix(1.0, portico_exposure(local_point), smoothstep(0.04, 0.32, daylight.r));
	}
	if (city_pane > 0.0) {
		float transmission = 1.0;
		if (leaded_glass) {
			// The dark lead strips interrupt the light.
			float blue = OUTPUT_IS_SRGB ? arena_to_linear(base.rgb).b : base.b;
			float edge = min(UV.x, 1.0 - UV.x);
			transmission = mix(0.065, 0.89, smoothstep(0.004, 0.13, blue))
				* mix(0.28, 1.0, smoothstep(0.0, 0.25, edge))
				* smoothstep(0.0, 0.35, UV.y) * (1.0 - smoothstep(0.8, 1.0, UV.y));
		} else {
			// Preserve the variation of amber lantern glass after dark.
			float amber = OUTPUT_IS_SRGB ? arena_to_linear(base.rgb).g : base.g;
			transmission = mix(0.32, 1.0, smoothstep(0.18, 0.69, amber));
		}
		vec3 candle = vec3(1.48, 0.61, 0.17) * city_pane * window_gain * transmission;
		EMISSION = OUTPUT_IS_SRGB ? arena_to_srgb(candle) : candle;
	} else if (window_gain > 0.0) {
		vec2 pane = texture(window_mask, UV).rg;
		// Retain the painted grille in front of the light.
		vec3 linear_base = OUTPUT_IS_SRGB ? arena_to_linear(base.rgb) : base.rgb;
		float shade = dot(linear_base, vec3(0.3333));
		float glass = (pane.r - pane.g) * (1.0 - smoothstep(0.018, 0.16, shade));
		glass += pane.g * (1.0 - smoothstep(0.001, 0.012, shade));
		EMISSION = (glyph_light.b > 0.0 ? glyph_light * pane.r : vec3(1.65, 0.65, 0.15) * glass) * window_gain;
	}
	ALPHA = base.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_cutoff;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL && city_fill > 0.0) {
		// Diffuse sky and snow reflection from the open square. A fixed world
		// direction keeps the modelling on the stone stable as the camera turns.
		vec3 n = mat3(INV_VIEW_MATRIX) * NORMAL;
		float sky = max(dot(n, normalize(vec3(0.62, 0.83, 0.32))), 0.0);
		float snow = max(dot(n, normalize(vec3(-0.75, -0.45, 0.55))), 0.0);
		float direct = ATTENUATION * max(dot(NORMAL, LIGHT), 0.0);
		float day = smoothstep(0.04, 0.32, daylight.r);
		vec3 bounce = sky * vec3(0.64, 0.86, 1.36) + snow * vec3(0.86, 0.61, 0.39);
		vec3 fill = city_fill * day * bounce * (1.0 - direct);
		DIFFUSE_LIGHT += arena_directional(LIGHT_COLOR / PI * (direct + fill), ALBEDO, arena_world_position, n);
	} else {
		DIFFUSE_LIGHT += arena_sun(LIGHT_COLOR, ATTENUATION, NORMAL, LIGHT, ALBEDO, LIGHT_IS_DIRECTIONAL, DIFFUSE_LIGHT, arena_world_position, mat3(INV_VIEW_MATRIX) * NORMAL);
	}
}
