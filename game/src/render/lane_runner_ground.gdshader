shader_type spatial;
// The lane runner's ground (ELLaneRunner): the road, its shoulders and the
// land beside it, from the game's terrain tiles, in two zones that meet at
// `boundary` (road coordinates: world z minus `travel`). Before the boundary
// (behind it, larger coordinates) the "a" tiles, past it the "b" tiles,
// blended along a ragged edge. The land mixes two tiles by a noise and every
// tile is shaded by a larger copy of itself, so the repeat does not show.
render_mode diffuse_lambert, specular_disabled;

uniform sampler2D road_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D shoulder_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D land_a1 : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D land_a2 : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D road_b : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D shoulder_b : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D land_b1 : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D land_b2 : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float travel = 0.0;
uniform float boundary = -1000.0;
uniform float road_half = 1.5;
uniform float shoulder = 0.6;
uniform vec3 tint = vec3(0.8, 0.8, 0.78);

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec3 tile(sampler2D source, vec2 at) {
	vec3 colour = texture(source, at).rgb;
	vec3 broad = texture(source, at * 0.137 + vec2(0.31, 0.17)).rgb;
	return colour * (0.72 + 0.56 * dot(broad, vec3(0.3333)));
}

void fragment() {
	vec2 at = vec2(world.x, world.z - travel);
	float wide = texture(noise, at * 0.021).r;
	float fine = texture(noise, at * 0.13 + vec2(0.5)).r;
	// Past the boundary (smaller coordinates) the second zone.
	float zone = smoothstep(5.0, -5.0, at.y - boundary + (wide - 0.5) * 18.0);
	float side = abs(at.x) + (fine - 0.5) * 0.3;
	float mixing = smoothstep(0.38, 0.62, wide);
	vec3 road = mix(tile(road_a, at), tile(road_b, at), zone);
	vec3 shoulders = mix(tile(shoulder_a, at / 0.7), tile(shoulder_b, at / 0.7), zone);
	vec3 land_a = mix(tile(land_a1, at / 2.0), tile(land_a2, at / 2.0), mixing);
	vec3 land_b = mix(tile(land_b1, at / 2.0), tile(land_b2, at / 2.0), mixing);
	vec3 land = mix(land_a, land_b, zone);
	vec3 colour = mix(road, shoulders, smoothstep(road_half - 0.06, road_half + 0.06, side));
	colour = mix(colour, land, smoothstep(road_half + shoulder - 0.2, road_half + shoulder + 0.3, side));
	// The road's edge sinks a little into shade.
	colour *= 1.0 - 0.18 * (1.0 - smoothstep(0.0, 0.12, abs(side - road_half)));
	ALBEDO = colour * tint;
	ROUGHNESS = 1.0;
}
