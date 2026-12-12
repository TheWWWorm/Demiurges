extends SceneTree
## Run with Godot 4.8 --rendering-driver vulkan --path game --script ../tools/path_tracing_guides_check.gd
## Checks the metal guide against the original split-sum fit without requiring DLSS.

const Reconstruction := preload("res://src/render/path_trace_reconstruction.gd")
const PROBE := """
layout(local_size_x = 8, local_size_y = 8) in;
layout(set = 0, binding = 0, std430) buffer Results { float errors[]; };
void main() {
	uvec2 pixel = gl_GlobalInvocationID.xy;
	float roughness = float(pixel.x) / 255.0;
	float n_dot_v = max(float(pixel.y) / 255.0, 1e-3);
	vec4 r = roughness * vec4(-1.0, -0.0275, -0.572, 0.022) + vec4(1.0, 0.0425, 1.04, -0.04);
	float a004 = min(r.x * r.x, exp2(-9.28 * n_dot_v)) * r.x + r.y;
	vec2 lobe = vec2(-1.04, 1.04) * a004 + r.zw;
	errors[pixel.y * 256u + pixel.x] = abs(metal_lobe(roughness) - (lobe.x + lobe.y));
}
"""

func _initialize() -> void:
	var rd := RenderingServer.create_local_rendering_device()
	if rd == null:
		push_error("A local rendering device is required")
		quit(1)
		return
	var passed := _check(rd)
	rd.free()
	quit(0 if passed else 1)

func _check(rd: RenderingDevice) -> bool:
	var source := RDShaderSource.new()
	source.source_compute = Reconstruction.source()
	var guides := rd.shader_compile_spirv_from_source(source)
	if not guides.compile_error_compute.is_empty():
		push_error(guides.compile_error_compute)
		return false
	var start := Reconstruction.GUIDES.find("float metal_lobe(")
	var end := Reconstruction.GUIDES.find("void main()")
	if start < 0 or end <= start: return false
	source.source_compute = "#version 460\n" + Reconstruction.GUIDES.substr(start, end - start) + PROBE
	var probe := rd.shader_compile_spirv_from_source(source)
	if not probe.compile_error_compute.is_empty():
		push_error(probe.compile_error_compute)
		return false
	var shader := rd.shader_create_from_spirv(probe)
	var pipeline := rd.compute_pipeline_create(shader)
	var output := rd.storage_buffer_create(256 * 256 * 4)
	var results := rd.uniform_set_create([Reconstruction.Effect._storage(0, output)], shader, 0)
	var commands := rd.compute_list_begin()
	rd.compute_list_bind_compute_pipeline(commands, pipeline)
	rd.compute_list_bind_uniform_set(commands, results, 0)
	rd.compute_list_dispatch(commands, 32, 32, 1)
	rd.compute_list_end()
	rd.submit()
	rd.sync()
	var errors := rd.buffer_get_data(output).to_float32_array()
	for rid: RID in [results, pipeline, shader, output]: rd.free_rid(rid)
	var largest := 0.0
	for error in errors:
		if not is_finite(error): return false
		largest = maxf(largest, error)
	print("Metal guide on %s, %d samples, max absolute error %.10f" % [rd.get_device_name(), errors.size(), largest])
	return errors.size() == 65536 and largest < 0.000001
