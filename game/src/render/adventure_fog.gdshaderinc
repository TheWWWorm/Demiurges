// The adventure fog's opacity at a map point, shared by the ground and the
// ground shadows. Needs the fog_from, fog_to, fog_size and fog_fade uniforms.
//
// As the original's mist pass draws it, each map cell is a quad whose four
// corners carry the corner opacities, split into two triangles and
// interpolated linearly across each triangle (not bilinearly across the
// quad). The diagonal is chosen from the cell's fogged corners: the
// unexplored ones (255) when there are any, otherwise the not-visible ones.
// A lone fogged corner, or a lone clear one, gets a triangle of its own, so
// the fog's outline runs diagonally through the cell instead of following its
// square sides; two opposite fogged corners join their clear corners. Edge
// patterns look the same either way.
//
// Corners: 0 (x, y), 1 (x + 1, y), 2 (x + 1, y + 1), 3 (x, y + 1); mask bits
// 8, 4, 1, 2. Diagonal 0 joins corners 0-2, diagonal 1 corners 1-3.
const int FOG_DIAGONALS[16] = int[](0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 0, 0, 0, 0, 1, 0);

float fog_corner(ivec2 at) {
	at = clamp(at, ivec2(0), fog_size);
	float from = texelFetch(fog_from, at, 0).r;
	return from + clamp(texelFetch(fog_to, at, 0).r - from, -fog_fade, fog_fade);
}

int fog_corner_mask(ivec2 at, float level) {
	at = clamp(at, ivec2(0), fog_size);
	return texelFetch(fog_to, at, 0).r >= level ? 1 : 0;
}

float fog_opacity(vec2 point) {
	ivec2 base = ivec2(floor(point));
	vec2 local = point - vec2(base);
	ivec2 c0 = base;
	ivec2 c1 = base + ivec2(1, 0);
	ivec2 c2 = base + ivec2(1, 1);
	ivec2 c3 = base + ivec2(0, 1);
	float a0 = fog_corner(c0);
	float a1 = fog_corner(c1);
	float a2 = fog_corner(c2);
	float a3 = fog_corner(c3);
	// 254.5 / 255: only the unexplored level; 0.5 / 255: any fog.
	int mask = 0;
	for (int pass = 0; pass < 2 && mask == 0; pass++) {
		float level = pass == 0 ? 254.5 / 255.0 : 0.5 / 255.0;
		mask = fog_corner_mask(c0, level) * 8 + fog_corner_mask(c1, level) * 4
			+ fog_corner_mask(c2, level) + fog_corner_mask(c3, level) * 2;
	}
	float s = local.x;
	float t = local.y;
	if (FOG_DIAGONALS[mask] == 0) {
		if (s >= t) return a0 + s * (a1 - a0) + t * (a2 - a1);
		return a0 + t * (a3 - a0) + s * (a2 - a3);
	}
	if (s + t <= 1.0) return a0 + s * (a1 - a0) + t * (a3 - a0);
	return a2 + (1.0 - s) * (a3 - a2) + (1.0 - t) * (a1 - a2);
}
