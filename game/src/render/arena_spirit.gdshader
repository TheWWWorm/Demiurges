shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never;

uniform sampler2D skin : source_color, filter_linear_mipmap, repeat_enable;
uniform float opacity = 0.0;

void fragment() {
	vec4 tex = texture(skin, UV);
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	vec3 mist = vec3(0.11, 0.79, 0.74) * (0.12 + 0.58 * edge);
	ALBEDO = tex.rgb * vec3(0.65, 0.90, 0.96) + (OUTPUT_IS_SRGB ? sqrt(mist) : mist);
	ALPHA = tex.a * opacity;
}
