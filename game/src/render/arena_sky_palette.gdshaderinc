// Palette prototypes affect masked sky texels only. They preserve the
// already-lit luminance: a warm horizon never lifts dark painted terrain.
uniform sampler2D sky_mask : filter_linear, repeat_disable;
uniform bool sky_mask_enabled = false;
uniform int sky_palette_style = 0;
uniform float sky_palette_strength = 0.0;
uniform vec3 sky_palette_flat = vec3(1.0);
uniform vec3 sky_palette_horizon = vec3(1.0);
uniform vec3 sky_palette_zenith = vec3(1.0);
uniform vec3 sky_sun_direction = vec3(0.0, 0.0, -1.0);
uniform vec3 sky_origin = vec3(0.0);
const vec3 SKY_LUMA = vec3(0.2126, 0.7152, 0.0722);

float sky_atlas_height(vec2 atlas_uv) {
	vec2 pixel = atlas_uv * 1024.0;
	float foot = pixel.y < 342.0 ? 4.0 : (pixel.y < 680.5 ? 345.0 : 685.0);
	return clamp(pixel.x >= 686.0 ? (1017.0 - pixel.x) / 331.0 : (pixel.y - foot) / 331.0, 0.0, 1.0);
}

vec3 arena_sky_palette(vec3 lit, float height, vec3 direction, float mask) {
	if (sky_palette_style == 0 || sky_palette_strength <= 0.0 || mask <= 0.0) return lit;
	vec3 linear = OUTPUT_IS_SRGB ? arena_display_to_linear(lit) : lit;
	float luminance = dot(linear, SKY_LUMA);
	vec3 palette = sky_palette_flat;
	if (sky_palette_style == 2) {
		vec2 horizontal = direction.xz / max(length(direction.xz), 0.0001);
		vec2 sun = sky_sun_direction.xz / max(length(sky_sun_direction.xz), 0.0001);
		// Sunset also warms the opposite low sky. The authored ring only
		// reaches about 35 degrees above the horizon, not the true zenith;
		// keep that reflected warmth in the high sky gaps above forest trees.
		float facing = 0.50 + 0.50 * smoothstep(-0.15, 0.85, dot(horizontal, sun));
		vec3 above = mix(sky_palette_horizon, sky_palette_zenith, smoothstep(0.25, 1.3, height));
		palette = mix(sky_palette_zenith, above, facing);
		// Pale clouds and mist catch sunset light even above the tree line.
		// Clear blue gaps keep the cooler elevation gradient. Relative chroma
		// is independent of exposure, so this cannot brighten a dark backdrop.
		float peak_source = max(linear.r, max(linear.g, linear.b));
		float pale = min(linear.r, min(linear.g, linear.b)) / max(peak_source, 0.000001);
		float cloud = smoothstep(0.48, 0.82, pale);
		palette = mix(palette, sky_palette_horizon, cloud * 0.75);
	}
	vec3 changed = luminance * palette;
	// Compress chroma at the display gamut boundary, conserving luminance.
	float peak = max(changed.r, max(changed.g, changed.b));
	float saturation = min(1.0, max(1.0 - luminance, 0.0) / max(peak - luminance, 0.000001));
	changed = vec3(luminance) + (changed - vec3(luminance)) * saturation;
	linear = mix(linear, changed, clamp(mask * sky_palette_strength, 0.0, 1.0));
	return OUTPUT_IS_SRGB ? arena_linear_to_display(linear) : linear;
}
