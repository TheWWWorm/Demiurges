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
uniform float city_pane = 0.0;
uniform bool leaded_glass = false;
uniform float window_gain = 0.0;
uniform float alpha_cutoff = 0.5;
#include "res://src/render/arena_light.gdshaderinc"

void vertex() {
	arena_world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec4 base = texture(albedo_texture, UV) * albedo_tint;
	ALBEDO = arena_receiver_albedo(base.rgb, arena_world_position);
	if (city_pane > 0.0) {
		float transmission = 1.0;
		if (leaded_glass) {
			// The dark lead strips in the castle atlas interrupt the light.
			float blue = OUTPUT_IS_SRGB ? arena_to_linear(base.rgb).b : base.b;
			float edge = min(UV.x, 1.0 - UV.x);
			transmission = mix(0.065, 0.89, smoothstep(0.004, 0.13, blue))
				* mix(0.28, 1.0, smoothstep(0.0, 0.25, edge))
				* smoothstep(0.0, 0.35, UV.y) * (1.0 - smoothstep(0.8, 1.0, UV.y));
		}
		EMISSION = vec3(1.48, 0.61, 0.17) * city_pane * window_gain * transmission;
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
	DIFFUSE_LIGHT += arena_sun(LIGHT_COLOR, ATTENUATION, NORMAL, LIGHT, ALBEDO, LIGHT_IS_DIRECTIONAL, DIFFUSE_LIGHT);
}
