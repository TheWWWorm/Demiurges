shader_type spatial;
#ifdef BACKDROP_BLEND
render_mode unshaded, cull_back, blend_mix, depth_draw_never;
#elif defined(BACKDROP_RING)
render_mode unshaded, cull_back;
#else
render_mode unshaded, cull_disabled;
#endif
// Arena pieces painted on the backdrop's own sheet (distant valleys and mist
// around the field). They belong to the backdrop: unlit like it, and drawn at
// the far depth, so every other part of the scene, the backdrop ring
// included, stays in front of them and they only fill what lies behind.
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 albedo_tint : source_color = vec4(1.0);
uniform sampler2D window_mask : hint_default_black, filter_linear_mipmap, repeat_disable;
uniform float window_gain = 0.0;
uniform vec2 uv_offset = vec2(0.0);
#include "res://src/render/arena_atmosphere.gdshaderinc"
#include "res://src/render/arena_sky_palette.gdshaderinc"
varying vec2 sky_atlas_uv;
varying vec3 sky_world_position;

void vertex() {
	sky_world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
#ifdef BACKDROP_RING
	sky_atlas_uv = UV2;
#else
	sky_atlas_uv = UV;
#endif
#ifndef BACKDROP_RING
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	// Keep just inside the renderer's reverse-Z far plane.
	POSITION.z = POSITION.w * mix(CLIP_SPACE_FAR, 1.0, 0.000005);
#endif
}

void fragment() {
	vec4 base = texture(albedo_texture, UV + uv_offset) * albedo_tint;
	vec3 lit = arena_atmosphere_light(base.rgb);
	float mask = sky_mask_enabled && sky_palette_strength > 0.0 ? texture(sky_mask, sky_atlas_uv).r : 0.0;
	ALBEDO = arena_sky_palette(lit, sky_atlas_height(sky_atlas_uv), sky_world_position - sky_origin, mask);
	if (window_gain > 0.0) {
		ALBEDO += vec3(2.4, 1.0, 0.22) * texture(window_mask, UV).r * window_gain;
	}
#ifdef BACKDROP_RING
	ALPHA = base.a;
#ifndef BACKDROP_BLEND
	ALPHA_SCISSOR_THRESHOLD = 0.5;
#endif
#endif
}
