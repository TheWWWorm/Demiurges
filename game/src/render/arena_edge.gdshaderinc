// Only ordinary arena receivers use this world-space fade. The playable
// centre, authored daylight, enclosed arenas and genuine emitters stay intact.
uniform vec4 arena_edge = vec4(16.0, 27.5, 1.0, 0.0);
uniform mat4 arena_world_to_local = mat4(1.0);
varying vec3 arena_world_position;

float arena_edge_factor(vec3 world) {
	if (arena_edge.w < 0.5 || arena_edge.z >= 1.0) return 1.0;
	vec3 local = (arena_world_to_local * vec4(world, 1.0)).xyz;
	return mix(1.0, arena_edge.z, smoothstep(arena_edge.x, arena_edge.y, length(local.xz)));
}
