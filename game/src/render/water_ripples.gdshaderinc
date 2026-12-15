vec3 ripple_corner(vec2 lattice, vec2 offset) {
	vec3 seed = fract(lattice.xyx * vec3(0.1031, 0.1030, 0.0973));
	seed += dot(seed, seed.yzx + 33.33);
	vec2 gradient = 2.0 * fract((seed.xx + seed.yz) * seed.zy) - 1.0;
	float falloff = max(0.5 - dot(offset, offset), 0.0);
	float falloff2 = falloff * falloff;
	float height = dot(gradient, offset);
	return falloff2 * falloff * vec3(falloff * height, falloff * gradient - 8.0 * height * offset);
}

// Simplex height and slope, with a different gradient at each vertex.
vec3 ripple_field(vec2 point) {
	const float SKEW = 0.3660254;
	const float UNSKEW = 0.2113249;
	vec2 lattice = floor(point + (point.x + point.y) * SKEW);
	vec2 offset = point - lattice + (lattice.x + lattice.y) * UNSKEW;
	vec2 step_to_corner = offset.x > offset.y ? vec2(1.0, 0.0) : vec2(0.0, 1.0);
	return 70.0 * (ripple_corner(lattice, offset)
		+ ripple_corner(lattice + step_to_corner, offset - step_to_corner + UNSKEW)
		+ ripple_corner(lattice + 1.0, offset - 1.0 + 2.0 * UNSKEW));
}

// Long crossing swells. Return height and its horizontal derivatives so
// the moving silhouette and the reflected sky travel together.
vec3 water_swell(vec2 point) {
	vec2 a = vec2(0.39, 0.81);
	vec2 b = vec2(-0.88, 0.57);
	float u = dot(point, a) - 1.18 * TIME;
	float v = dot(point, b) - 0.91 * TIME;
	return vec3(0.12 * sin(u) + 0.065 * sin(v), 0.12 * cos(u) * a + 0.065 * cos(v) * b);
}

// Crest height, two upward-normal components and the brightness variation.
vec4 water_ripples(vec2 point) {
	mat2 swell_basis = mat2(vec2(0.92, 0.39), vec2(-0.39, 0.92));
	mat2 chop_basis = mat2(vec2(0.61, -0.79), vec2(0.79, 0.61));
	vec2 swell_scale = vec2(0.44, 1.20);
	vec2 chop_scale = vec2(1.45, 3.20);
	vec2 bent = point + 0.42 * sin(point.yx * vec2(0.44, 0.63) + vec2(0.17, -0.25) * TIME);
	vec3 swell = ripple_field((transpose(swell_basis) * bent) * swell_scale + TIME * vec2(0.12, -0.38));
	vec3 chop = ripple_field((transpose(chop_basis) * point) * chop_scale + vec2(17.3, 8.9) + TIME * vec2(-0.33, 0.71));
	vec3 long_wave = water_swell(point);
	float crest_height = 1.55 * long_wave.x + 0.64 * swell.x + 0.24 * chop.x;
	vec2 slope = 0.048 * (swell_basis * (swell.yz * swell_scale))
		+ 0.011 * (chop_basis * (chop.yz * chop_scale));
	return vec4(crest_height, -slope - long_wave.yz, 0.18 * swell.x + 0.06 * chop.x + 0.86 * long_wave.x);
}
