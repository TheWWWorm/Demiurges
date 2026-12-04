shader_type spatial;
// The map's hold-Alt highlight: the auto chess upgrade glow's colour and
// pulse as a rim over an object's own surfaces, added on top of them.
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled, fog_disabled;
uniform vec4 glow_color : source_color = vec4(0.84, 0.71, 0.43, 1.0);
uniform sampler2D source_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform bool use_source = false;
uniform vec4 skin_uv = vec4(1.0, 1.0, 0.0, 0.0);
uniform float strength = 1.0;

// A hair outward, so a separate copy over a batched building does not
// fight the original's depth.
void vertex() { VERTEX += NORMAL * 0.01; }

void fragment() {
	if (use_source && texture(source_texture, UV * skin_uv.xy + skin_uv.zw).a < 0.4) discard;
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = pow(1.0 - facing, 2.0);
	float pulse = 0.7 + 0.3 * sin(TIME * 4.0);
	ALBEDO = glow_color.rgb * (0.22 + 1.3 * rim) * pulse * strength;
}
