shader_type spatial;
uniform sampler2D albedo_texture : source_color;
uniform bool flame = false;
uniform float window_gain = 0.0;

float flicker(float phase) {
	return sin(TIME * 5.3 + phase) * 0.65 + sin(TIME * 11.7 - phase * 3.0) * 0.35;
}

void vertex() {
	if (flame) {
		float bend = UV.y * UV.y;
		VERTEX.x += bend * (0.023 + 0.028 * flicker(UV.x));
		VERTEX.y += bend * 0.022 * flicker(UV.x + 1.4);
	}
}

void fragment() {
	float pulse = 0.93 + 0.07 * flicker(UV.x);
	if (flame) {
		if (window_gain < 0.01) discard;
		float core = smoothstep(0.0, 0.24, UV.y) * (1.0 - smoothstep(0.34, 0.98, UV.y));
		vec3 fire = mix(vec3(1.0, 0.19, 0.018), vec3(1.0, 0.89, 0.42), core);
		ALBEDO = vec3(0.0);
		EMISSION = fire * window_gain * pulse * 1.6;
	} else {
		float grain = texture(albedo_texture, UV).r;
		ALBEDO = vec3(0.94, 0.77, 0.54) * (0.91 + 0.09 * grain);
		ROUGHNESS = 0.72;
		EMISSION = vec3(1.0, 0.39, 0.095) * (0.048 + 0.62 * exp(-12.0 * UV.y)) * window_gain * pulse;
	}
}
