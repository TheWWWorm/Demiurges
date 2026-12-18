shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, diffuse_lambert, specular_disabled;
// Arena scenery in soft alpha (Alpha32 sheets such as running water): blended
// over what lies beneath, as the originals draw it, instead of cut out at half
// alpha. Lit as arena_lit.
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 albedo_tint : source_color = vec4(1.0);
#include "res://src/render/arena_light.gdshaderinc"

uniform bool running_water = false;
#include "res://src/render/water_ripples.gdshaderinc"

void vertex() {
	arena_world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = UV;
	float light_shift = 1.0;
	if (running_water) {
		// Project downward motion onto the waterfall and smaller ripples
		// across the upper streams. The original frames still carry flow.
		vec2 stream = arena_world_position.xz + vec2(0.0, arena_world_position.y);
		vec4 ripple = water_ripples(stream + vec2(0.0, TIME * 0.55));
		uv += ripple.yz * 0.017;
		light_shift += ripple.w + 0.25 * smoothstep(0.14, 0.7, ripple.x);
	}
	vec4 base = texture(albedo_texture, uv) * albedo_tint;
	base.rgb *= light_shift;
	ALBEDO = arena_receiver_albedo(base.rgb, arena_world_position);
	ALPHA = base.a;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	DIFFUSE_LIGHT += arena_sun(LIGHT_COLOR, ATTENUATION, NORMAL, LIGHT, ALBEDO, LIGHT_IS_DIRECTIONAL, DIFFUSE_LIGHT, arena_world_position, mat3(INV_VIEW_MATRIX) * NORMAL);
}
