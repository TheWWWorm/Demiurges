// Evil Islands' travelling gusts and height-weighted bending, in world space.
// The scene supplies a pausable clock; roots and hidden zero-scale instances stay put.
uniform vec3 tree_phase = vec3(0.0);
uniform vec3 tree_root = vec3(0.0);
uniform float tree_amount = 1.0;

vec3 tree_vertex(vec3 vertex, mat4 model) {
#ifndef TREE_WIND_OFF
	mat3 basis = mat3(model);
	if (tree_amount > 0.0 && abs(determinant(basis)) > 0.000001) {
		vec3 root = (model * vec4(tree_root, 1.0)).xyz;
		vec3 world = (model * vec4(vertex, 1.0)).xyz;
		float height = max(world.y - root.y, 0.0);
		if (height > 0.05) {
			// TIME marks these as animated shadow casters, even though motion
			// uses the scene clock. The off variant contains no TIME access.
			vec3 phase = tree_phase + vec3(TIME * 0.0);
			float along = dot(root.xz, vec2(0.8, 0.6));
			// Each tree its own offset in the gust: neighbours do not lean in
			// step, so no bands of trees sweep across a turned camera.
			float own = 2.2 * sin(root.x * 1.731 + root.z * 2.377);
			float gust = (0.32 + 0.18 * sin(along * 0.78539816 - phase.x + root.x * 0.009 - own)
				+ 0.10 * sin(along * 0.36959914 - phase.y - 0.7 * own)) / 0.75;
			float bend = (0.012 * height + 0.0006 * height * height) * gust * tree_amount;
			// Two leaf ripples crossing in opposite directions, offset per tree:
			// a single ripple marched through every crown in step.
			float flutter = (0.6 * sin(phase.z + dot(world, vec3(1.7, 2.3, 1.1)) + own)
				+ 0.4 * sin(-phase.z + dot(world, vec3(-2.3, 1.3, 1.9)) - 1.3 * own)) * 0.018 * min(height, 2.0) * tree_amount;
			vec3 offset = vec3(0.8 * bend + flutter * 0.6, -bend * bend * 0.3 + flutter * 0.5, 0.6 * bend - flutter * 0.6);
			vertex += inverse(basis) * offset;
		}
	}
#endif
	return vertex;
}
