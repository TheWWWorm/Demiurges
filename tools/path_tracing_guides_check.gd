extends SceneTree
## Run with Godot 4.8 --rendering-driver vulkan --path game --script ../tools/path_tracing_guides_check.gd
## Checks metal and transparent effect guides without requiring DLSS.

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
	var passed := _check(rd) and _check_highlights(rd)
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

func _check_highlights(rd: RenderingDevice) -> bool:
	var source := RDShaderSource.new()
	source.source_compute = Reconstruction.HIGHLIGHTS
	var spirv := rd.shader_compile_spirv_from_source(source)
	if not spirv.compile_error_compute.is_empty():
		push_error(spirv.compile_error_compute)
		return false
	# Non-multiple of eight. Each stripe is a full 3x3 neighbourhood.
	var color := Image.create_empty(21, 3, false, Image.FORMAT_RGBAH)
	var opaque := Image.create_empty(21, 3, false, Image.FORMAT_RGBAH) # Before transparency
	color.fill_rect(Rect2i(0, 0, 3, 3), Color(2, 1, 0, 1)) # Flame
	color.fill_rect(Rect2i(3, 0, 3, 3), Color(2, 1, 0, 0)) # Bright opaque
	color.fill_rect(Rect2i(6, 0, 6, 3), Color(0, 0, 0, 1)) # Dark smoke
	color.set_pixel(10, 1, Color(2, 1, 0, 1)) # One noisy sample
	opaque.fill_rect(Rect2i(3, 0, 3, 3), Color(2, 1, 0, 0))
	color.fill_rect(Rect2i(12, 0, 3, 3), Color(6.2, 6.1, 6, 1)) # Faint card over snow a spell lights
	opaque.fill_rect(Rect2i(12, 0, 3, 3), Color(6, 6, 6, 1))
	color.fill_rect(Rect2i(15, 0, 3, 3), Color(8, 7, 6, 1)) # Bright card, but the snow outshines it
	opaque.fill_rect(Rect2i(15, 0, 3, 3), Color(6, 6, 6, 1))
	color.fill_rect(Rect2i(18, 0, 3, 3), Color(8, 4, 0.5, 1)) # Flame over dimly lit ground
	opaque.fill_rect(Rect2i(18, 0, 3, 3), Color(0.5, 0.5, 0.5, 1))
	var format := RDTextureFormat.new()
	format.width = color.get_width()
	format.height = color.get_height()
	format.format = RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT
	format.usage_bits = RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT
	var images: Array[RID] = []
	var bindings: Array[RDUniform] = []
	var pixels := color.duplicate() as Image
	for i in 4:
		if i == 1: pixels.fill(Color.BLACK)
		if i == 2: pixels.fill(Color.GREEN)
		if i == 3: pixels = opaque
		images.append(rd.texture_create(format, RDTextureView.new(), [pixels.get_data()]))
		bindings.append(Reconstruction._image(i, images[i]))
	var shader := rd.shader_create_from_spirv(spirv)
	var pipeline := rd.compute_pipeline_create(shader)
	var uniforms := rd.uniform_set_create(bindings, shader, 0)
	var commands := rd.compute_list_begin()
	rd.compute_list_bind_compute_pipeline(commands, pipeline)
	rd.compute_list_bind_uniform_set(commands, uniforms, 0)
	rd.compute_list_dispatch(commands, 3, 1, 1)
	rd.compute_list_end()
	rd.submit()
	rd.sync()
	var passed := rd.texture_get_data(images[0], 0) == color.get_data()
	for i in [1, 2]:
		pixels.set_data(21, 3, false, Image.FORMAT_RGBAH, rd.texture_get_data(images[i], 0))
		for x in [1, 19]:
			passed = passed and pixels.get_pixel(x, 1) == (Color.WHITE if i == 1 else Color.BLACK)
		for x in [4, 7, 10, 13, 16]:
			passed = passed and pixels.get_pixel(x, 1) == (Color.BLACK if i == 1 else Color.GREEN)
	for rid: RID in [uniforms, pipeline, shader]: rd.free_rid(rid)
	for rid in images: rd.free_rid(rid)
	print("Only bright transparent effects change the guides, not lit ground under them, HDR color preserved: ", passed)
	return passed
