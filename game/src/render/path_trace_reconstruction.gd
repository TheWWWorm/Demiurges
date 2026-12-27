extends CompositorEffect
## DLSS Ray Reconstruction for the path tracer: the shared addon's denoiser
## (its setup "denoiser"), run on the render thread after the rays.
##
## While the player has chosen it and DLSS upscales the frame, it writes the
## four guides at the internal size (diffuse albedo, specular albedo, world
## normal and roughness, specular hit distance) and hands them to the engine
## (RenderSceneBuffersRD.set_dlss_ray_reconstruction, engines with the SDK).
## It leaves the picture to the addon: with the tracer's history and
## smoothing off (ELPathTracing._ray_reconstruction_trusted) the addon
## composes the light as traced, and DLSS removes its noise as it upscales.
##
## The guides come from the raster colour before relighting (albedo plus
## emission), the addon's "primary" (emission, tag), "surface" (normal) and
## "material" (roughness, metal, f0, reflection length; Look's
## pt_hook_guides) images.

const Effect := preload("res://addons/godot_pathtracer/pt_effect.gd")
const SHADERS := preload("res://addons/godot_pathtracer/pt_shaders.gd")
const Look := preload("res://src/render/path_trace_look.gd")

## Set on the main thread each frame: whether the guides go to DLSS.
var requested := false
## And whether the light goes unsmoothed (a new run of trusted frames resets
## DLSS's history).
var unsmoothed := false

var _mutex := Mutex.new()
var _counts := {"requested": false, "submitted_frames": 0, "refused_frames": 0, "resets": 0, "guides_failed": false}
# Render thread only.
var _rd: RenderingDevice
var _shader := RID()
var _pipeline := RID()
var _state := 0   # 0 untried, 1 ready, -1 failed
## The four guides, then the picture before transparency.
var _images: Array[RID] = []
const OPAQUE_IMAGE := 4
var _size := Vector2i.ZERO
var _nearest := RID()
var _was := false
var _unsmoothed_was := false
var _highlight_shader := RID()
var _highlight_pipeline := RID()
var _pending_color := RID()

## The opaque guides still describe the floor when a transparent spell
## crosses it. RR then carries dark ground into the moving flame at night.
## After transparency, fade those guides toward the unlit background values
## where Godot's reactive mask (scene alpha) and a bright effect coincide.
## The effect is what transparency added to the picture before it (OPAQUE):
## judged by the whole colour, snow lit by a spell under a faint card counted
## as flame, lost its normals and albedo, and its rays' noise came through as
## crawling grain, most of all while the spell faded over still bright ground.
## It must also outweigh the surface behind it, whose light still needs them.
## Average over 3x3 pixels so isolated noisy rays do not punch holes in the
## guides. Leave the actual HDR colour and bloom alone.
const HIGHLIGHTS := """
#version 460
layout(local_size_x = 8, local_size_y = 8) in;
layout(set = 0, binding = 0, rgba16f) uniform readonly image2D color;
layout(set = 0, binding = 1, rgba16f) uniform image2D diffuse;
layout(set = 0, binding = 2, rgba16f) uniform image2D normals;
layout(set = 0, binding = 3, rgba16f) uniform readonly image2D opaque;
void main() {
	ivec2 p = ivec2(gl_GlobalInvocationID.xy);
	if (any(greaterThanEqual(p, imageSize(color)))) return;
	vec4 c = imageLoad(color, p);
	if (c.a < 0.15) return;
	vec3 shown = vec3(0.0), added = vec3(0.0);
	for (int y = -1; y <= 1; ++y) for (int x = -1; x <= 1; ++x) {
		ivec2 q = clamp(p + ivec2(x, y), ivec2(0), imageSize(color) - 1);
		vec3 rgb = imageLoad(color, q).rgb;
		shown += rgb;
		added += max(rgb - imageLoad(opaque, q).rgb, vec3(0.0));
	}
	float effect = max(added.r, max(added.g, added.b));
	float share = effect / max(max(shown.r, max(shown.g, shown.b)), 1e-4);
	float weight = smoothstep(0.15, 0.65, c.a) * smoothstep(0.45, 1.25, effect / 9.0) * smoothstep(0.5, 0.8, share);
	if (weight <= 0.0) return;
	imageStore(diffuse, p, mix(imageLoad(diffuse, p), vec4(1.0), weight));
	imageStore(normals, p, mix(imageLoad(normals, p), vec4(0.0, 0.0, 0.0, 1.0), weight));
}
"""

## The relit picture before transparency, for HIGHLIGHTS.
const OPAQUE := """
#version 460
layout(local_size_x = 8, local_size_y = 8) in;
layout(set = 0, binding = 0, rgba16f) uniform readonly image2D color;
layout(set = 0, binding = 1, rgba16f) uniform writeonly image2D opaque;
void main() {
	ivec2 p = ivec2(gl_GlobalInvocationID.xy);
	if (all(lessThan(p, imageSize(color)))) imageStore(opaque, p, imageLoad(color, p));
}
"""

## Runs OPAQUE just before transparency: a compositor effect has one place in
## the frame, so this one stands beside its owner on the camera's compositor.
class OpaqueCopy extends CompositorEffect:
	var copy: Callable
	func _init(run: Callable) -> void:
		effect_callback_type = EFFECT_CALLBACK_TYPE_PRE_TRANSPARENT
		copy = run
	func _render_callback(_type: int, data: RenderData) -> void: copy.call(data)

var _opaque_copy: OpaqueCopy
var _opaque_shader := RID()
var _opaque_pipeline := RID()
var _opaque_ready := false

func _init() -> void:
	effect_callback_type = EFFECT_CALLBACK_TYPE_POST_TRANSPARENT
	_opaque_copy = OpaqueCopy.new(_copy_opaque)

## The effects to stand on the camera's compositor.
func passes() -> Array[CompositorEffect]: return [_opaque_copy, self]

func _copy_opaque(data: RenderData) -> void:
	_opaque_ready = false
	if not _pending_color.is_valid() or not _opaque_pipeline.is_valid(): return
	var buffers := data.get_render_scene_buffers() as RenderSceneBuffersRD
	if buffers == null or buffers.get_color_layer(0) != _pending_color: return
	_dispatch(_opaque_shader, _opaque_pipeline, [_image(0, _pending_color), _image(1, _images[OPAQUE_IMAGE])])
	_opaque_ready = true

func _dispatch(shader: RID, pipeline: RID, bindings: Array[RDUniform]) -> void:
	var list := _rd.compute_list_begin()
	_rd.compute_list_bind_compute_pipeline(list, pipeline)
	_rd.compute_list_bind_uniform_set(list, UniformSetCacheRD.get_cache(shader, 0, bindings), 0)
	_rd.compute_list_dispatch(list, (_size.x + 7) / 8, (_size.y + 7) / 8, 1)
	_rd.compute_list_end()

func _render_callback(_type: int, data: RenderData) -> void:
	# Only touch guides accepted for this view in the opaque pass.
	var color := _pending_color
	var ready := _opaque_ready
	_pending_color = RID()
	_opaque_ready = false
	if not ready or not color.is_valid() or not _highlight_pipeline.is_valid(): return
	var buffers := data.get_render_scene_buffers() as RenderSceneBuffersRD
	if buffers == null or buffers.get_color_layer(0) != color: return
	_dispatch(_highlight_shader, _highlight_pipeline, [_image(0, color), _image(1, _images[0]), _image(2, _images[2]), _image(3, _images[OPAQUE_IMAGE])])

const GUIDES := """
layout(local_size_x = 8, local_size_y = 8) in;
layout(set = 1, binding = 0, rgba16f) uniform readonly image2D raster_color;
layout(set = 1, binding = 1, rgba16f) uniform readonly image2D primary_surface;
layout(set = 1, binding = 2, rgba16f) uniform readonly image2D surface_normal;
layout(set = 1, binding = 3, rgba16f) uniform readonly image2D material;
layout(set = 1, binding = 4, rgba16f) uniform writeonly image2D rr_diffuse_albedo;
layout(set = 1, binding = 5, rgba16f) uniform writeonly image2D rr_specular_albedo;
layout(set = 1, binding = 6, rgba16f) uniform writeonly image2D rr_normal_roughness;
layout(set = 1, binding = 7, r16f) uniform writeonly image2D rr_hit_distance;
layout(set = 1, binding = 8) uniform sampler2D depth_buffer;

const float TAG_RASTER = 7.0;
const float TAG_LAVA = 6.0;

// At unit F0 the split-sum GGX fit adds its scale and bias. The two
// view-dependent terms cancel, leaving (1.04 - 0.04) + (-0.572 + 0.022) * r.
float metal_lobe(float roughness) {
	return 1.0 - 0.55 * roughness;
}

void main() {
	ivec2 pixel = ivec2(gl_GlobalInvocationID.xy);
	ivec2 size = ivec2(frame.info.yz);
	if (pixel.x >= size.x || pixel.y >= size.y) return;
	vec3 c = imageLoad(raster_color, pixel).rgb;
	vec4 primary = imageLoad(primary_surface, pixel);
	vec4 surface = imageLoad(surface_normal, pixel);
	vec4 look = imageLoad(material, pixel);
	float depth = texelFetch(depth_buffer, pixel, 0).r;
	vec3 albedo = vec3(1.0), specular = vec3(0.0), normal = vec3(0.0);
	float roughness = 1.0, hit = 0.0;
	if (depth > 0.0) {
		// The composite relights the raster colour less its emission
		// (Look's pt_hook_composite); what it leaves as drawn is all albedo.
		albedo = c;
		if (surface.w > 0.0) normal = surface.xyz;
		float tag = primary.a;
		if (tag >= 0.5 && tag != TAG_RASTER && surface.w > 0.0) {
			vec3 emission = tag == TAG_LAVA ? c * clamp(primary.rgb, vec3(0.0), vec3(1.0)) : min(primary.rgb, c);
			albedo = c - emission;
			roughness = look.x;
			float metal = look.y;
			if (metal > 0.0) {
				// Metal's shine takes `metal` of the light: that share of the albedo is
				// specular, weighted by its GGX lobe's directional albedo (the colour
				// is the reflectance, F0 = 1 scaled by it).
				specular = albedo * metal * metal_lobe(roughness);
				albedo *= 1.0 - metal;
				hit = look.w;
			}
		}
	}
	imageStore(rr_diffuse_albedo, pixel, vec4(clamp(albedo, vec3(0.0), vec3(1.0)), 1.0));
	imageStore(rr_specular_albedo, pixel, vec4(clamp(specular, vec3(0.0), vec3(1.0)), 1.0));
	imageStore(rr_normal_roughness, pixel, vec4(normal, roughness));
	imageStore(rr_hit_distance, pixel, vec4(hit));
}
"""

## The program's source, for checks.
static func source() -> String:
	return "#version 460\n#define PT_USER_VEC4 %d\n" % Look.USER_VEC4 + SHADERS.FRAME + GUIDES

## Whether this engine takes the guides.
static func supported() -> bool:
	return ClassDB.class_has_method(&"RenderSceneBuffersRD", &"set_dlss_ray_reconstruction")

## A copy of the counters (main thread), for the graphics status file.
func report() -> Dictionary:
	_mutex.lock()
	var result := _counts.duplicate()
	_mutex.unlock()
	return result

## The addon's denoiser call (render thread). Always false: the addon composes
## the picture.
func denoise(effect: Effect, buffers: RenderSceneBuffersRD, _scene: RenderSceneData, size: Vector2i) -> bool:
	_pending_color = RID()
	var asked := requested
	var raw := unsmoothed
	_mutex.lock()
	_counts.requested = asked
	_mutex.unlock()
	if not asked or buffers.get_view_count() != 1 or not buffers.has_method("set_dlss_ray_reconstruction") or not _prepare(size):
		_was = false
		return false
	var color := buffers.get_color_layer(0)
	var depth := RDUniform.new()
	depth.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
	depth.binding = 8
	depth.add_id(_nearest)
	depth.add_id(buffers.get_depth_layer(0))
	var uniforms: Array[RDUniform] = [_image(0, color), _image(1, effect.image("primary")), _image(2, effect.image("surface")), _image(3, effect.image("material")),
		_image(4, _images[0]), _image(5, _images[1]), _image(6, _images[2]), _image(7, _images[3]), depth]
	var frame_only: Array[RDUniform] = [effect.frame_uniform()]
	var list := _rd.compute_list_begin()
	_rd.compute_list_bind_compute_pipeline(list, _pipeline)
	_rd.compute_list_bind_uniform_set(list, UniformSetCacheRD.get_cache(_shader, 0, frame_only), 0)
	_rd.compute_list_bind_uniform_set(list, UniformSetCacheRD.get_cache(_shader, 1, uniforms), 1)
	_rd.compute_list_dispatch(list, (size.x + 7) / 8, (size.y + 7) / 8, 1)
	_rd.compute_list_end()
	var reset := not _was or (raw and not _unsmoothed_was)
	var taken := bool(buffers.call("set_dlss_ray_reconstruction", _images[0], _images[1], _images[2], _images[3], reset))
	_mutex.lock()
	_counts.submitted_frames += 1 if taken else 0
	_counts.refused_frames += 0 if taken else 1
	_counts.resets += 1 if taken and reset else 0
	_mutex.unlock()
	_was = taken
	if taken: _pending_color = color
	_unsmoothed_was = raw and taken
	return false

## The programs, the four guides and the opaque copy at `size` (render thread).
func _prepare(size: Vector2i) -> bool:
	if _state == 0:
		_state = -1
		_rd = RenderingServer.get_rendering_device()
		if _rd != null:
			var program := RDShaderSource.new()
			program.source_compute = source()
			var spirv := _rd.shader_compile_spirv_from_source(program)
			if spirv.compile_error_compute.is_empty():
				_shader = _rd.shader_create_from_spirv(spirv, "Path trace reconstruction guides")
				if _shader.is_valid(): _pipeline = _rd.compute_pipeline_create(_shader)
			else: push_error("Ray Reconstruction guides: " + spirv.compile_error_compute)
			program.source_compute = HIGHLIGHTS
			spirv = _rd.shader_compile_spirv_from_source(program)
			if spirv.compile_error_compute.is_empty():
				_highlight_shader = _rd.shader_create_from_spirv(spirv, "Reconstruction highlights")
				if _highlight_shader.is_valid(): _highlight_pipeline = _rd.compute_pipeline_create(_highlight_shader)
			else: push_error("Ray Reconstruction highlights: " + spirv.compile_error_compute)
			program.source_compute = OPAQUE
			spirv = _rd.shader_compile_spirv_from_source(program)
			if spirv.compile_error_compute.is_empty():
				_opaque_shader = _rd.shader_create_from_spirv(spirv, "Reconstruction opaque copy")
				if _opaque_shader.is_valid(): _opaque_pipeline = _rd.compute_pipeline_create(_opaque_shader)
			else: push_error("Ray Reconstruction opaque copy: " + spirv.compile_error_compute)
			var sampler := RDSamplerState.new()
			_nearest = _rd.sampler_create(sampler)
		if _pipeline.is_valid(): _state = 1
		else:
			_mutex.lock()
			_counts.guides_failed = true
			_mutex.unlock()
	if _state < 0: return false
	if size != _size:
		_free_images()
		for i in 5:
			var format := RDTextureFormat.new()
			format.width = size.x
			format.height = size.y
			format.format = RenderingDevice.DATA_FORMAT_R16_SFLOAT if i == 3 else RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT
			format.usage_bits = RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT
			var image := _rd.texture_create(format, RDTextureView.new())
			if not image.is_valid():
				_free_images()
				return false
			_images.append(image)
		_size = size
	return true

func _free_images() -> void:
	for rid in _images: if rid.is_valid(): _rd.free_rid(rid)
	_images.clear()
	_size = Vector2i.ZERO

## Frees what it made (render thread).
func release() -> void:
	if _rd == null: return
	_free_images()
	for rid: RID in [_pipeline, _shader, _nearest, _highlight_pipeline, _highlight_shader, _opaque_pipeline, _opaque_shader]:
		if rid.is_valid(): _rd.free_rid(rid)
	_highlight_pipeline = RID()
	_highlight_shader = RID()
	_opaque_pipeline = RID()
	_opaque_shader = RID()
	_opaque_ready = false
	_pending_color = RID()
	_pipeline = RID()
	_shader = RID()
	_nearest = RID()
	_state = 0

static func _image(binding: int, texture: RID) -> RDUniform:
	var uniform := RDUniform.new()
	uniform.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
	uniform.binding = binding
	uniform.add_id(texture)
	return uniform
