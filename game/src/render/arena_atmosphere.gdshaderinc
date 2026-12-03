// Unshaded palette colours use display encoding in Compatibility and
// linear encoding in the forward renderers. Apply light changes in linear
// terms in both, without baking the arena's ordinary light into its art.
uniform vec3 scene_light_gain = vec3(1.0);
#include "res://src/render/arena_edge.gdshaderinc"

vec3 arena_display_to_linear(vec3 colour) {
	vec3 c = max(colour, vec3(0.0));
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

vec3 arena_linear_to_display(vec3 linear) {
	return mix(linear * 12.92, 1.055 * pow(linear, vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), linear));
}

vec3 arena_atmosphere_gain(vec3 colour, vec3 light_gain) {
	vec3 gain = clamp(light_gain, vec3(0.0), vec3(2.0));
	if (all(equal(gain, vec3(1.0)))) return colour;
	if (OUTPUT_IS_SRGB) {
		vec3 linear = arena_display_to_linear(colour);
		linear *= gain;
		return arena_linear_to_display(linear);
	}
	return colour * gain;
}

vec3 arena_atmosphere_light(vec3 colour) {
	return arena_atmosphere_gain(colour, scene_light_gain);
}
