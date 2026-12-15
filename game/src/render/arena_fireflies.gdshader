shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;

uniform float night = 0.0;
varying float pulse;

void vertex() {
	float seed = INSTANCE_CUSTOM.x * 6.283185;
	float t = TIME * (0.65 + INSTANCE_CUSTOM.y * 0.55);
	vec3 drift = vec3(0.65 * sin(t + seed), 0.32 * sin(t * 1.4 + seed), 0.7 * cos(t * 0.79 + seed));
	vec4 center = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz + drift, 1.0);
	center.xy += VERTEX.xy;
	POSITION = PROJECTION_MATRIX * center;
	pulse = smoothstep(0.05, 0.95, 0.5 + 0.5 * sin(t * 2.2 + seed));
}

void fragment() {
	float d = length(UV * 2.0 - 1.0);
	float core = 1.0 - smoothstep(0.045, 0.16, d);
	float halo = pow(max(0.0, 1.0 - d), 3.0);
	ALBEDO = vec3(2.4, 2.6, 0.65) * core + vec3(0.29, 0.48, 0.04) * halo;
	ALPHA = night * pulse;
}
