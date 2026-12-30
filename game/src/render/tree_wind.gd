class_name ELTreeWind
extends RefCounted
## Scene-local wind, adapted from EI's Figure foliage and WeatherWind sway.
## Shared materials keep adventure MultiMeshes batched; the tracer samples
## the same displacement for each placement, including mirrored instances.
const BASE := &"tree_wind_base"
const ROOT := &"tree_wind_root"
const INCLUDE := "#include \"res://src/render/tree_wind.gdshaderinc\"\n"
const STANDARD := """
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 albedo_tint : source_color = vec4(1.0);
uniform vec4 skin_uv = vec4(1.0, 1.0, 0.0, 0.0);
uniform vec3 emission_tint : source_color = vec3(0.0);
uniform bool emission_multiply = false;
uniform float alpha_cutoff = 0.5;
void fragment() {
	vec4 skin = texture(albedo_texture, UV * skin_uv.xy + skin_uv.zw);
	vec4 color = skin * albedo_tint * COLOR;
	ALBEDO = color.rgb;
	ALPHA = color.a;
#ifndef TREE_BLEND
	ALPHA_SCISSOR_THRESHOLD = alpha_cutoff;
#endif
	EMISSION = emission_tint * (emission_multiply ? skin.rgb : vec3(1.0));
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
"""

var enabled := true
var seconds := 0.0
var phase := Vector3.ZERO
var _materials := {}
## Source code -> shader, shared by every scene, so a map or battlefield
## opened later compiles none again.
static var _shaders := {}

static func accepts(row: Dictionary) -> bool:
	var title := (str(row.get("METitle", "")) + " " + str(row.get("Model", ""))).to_lower()
	for rigid: String in ["stump", "log", "fallen", "mushroom"]:
		if rigid in title: return false
	for plant: String in ["tree", "forest", "bush", "pine", "blueel", ".fir", "telagrtr", "telabktr", "telabltr", "telaretr"]:
		if plant in title: return true
	return false

static func base(material: Material) -> Material:
	return material.get_meta(BASE) if material != null and material.has_meta(BASE) else material

static func moving(material: Material) -> bool:
	return material != null and material.has_meta(BASE)

func step(delta: float) -> void:
	if not enabled or _materials.is_empty(): return
	seconds += delta
	# Both the raster and traced geometry sample the same 30 Hz pose.
	var time := floorf(seconds * 30.0) / 30.0
	var next := Vector3(fposmod(time * 0.6375, TAU), fposmod(time * 0.6375 * 0.47, TAU), fposmod(time * 2.6, TAU))
	if next == phase: return
	phase = next
	for material: ShaderMaterial in _materials.values(): material.set_shader_parameter("tree_phase", phase)

func set_enabled(on: bool) -> void:
	if enabled == on: return
	enabled = on
	for material: ShaderMaterial in _materials.values():
		material.shader = _shader(base(material))
		material.set_shader_parameter("tree_amount", 1.0 if enabled else 0.0)

func dress(model: ELModel, no_receive_shadows := false, root_override: Variant = null) -> void:
	var bounds := local_bounds(model)
	var root := Vector3(0.0, bounds.position.y, 0.0)
	if root_override is Vector3: root = root_override
	for part: MeshInstance3D in model.parts.values():
		if part.mesh == null: continue
		if no_receive_shadows and part.material_override is BaseMaterial3D: part.material_override.disable_receive_shadows = true
		part.material_override = material_for(part.material_override, part.transform.affine_inverse() * root)
		part.extra_cull_margin = maxf(part.extra_cull_margin, 1.0)

## Templates can be hidden or detached, and arena figures already placed.
## Roots belong to model space, independent of either state.
static func local_bounds(model: ELModel) -> AABB:
	var bounds := AABB()
	var found := false
	for name: String in model.parts:
		var part: MeshInstance3D = model.parts[name]
		if part.mesh == null or not part.visible: continue
		var box := part.transform * model.posed_part_bounds(name)
		bounds = bounds.merge(box) if found else box
		found = true
	return bounds

func material_for(source: Material, root: Vector3) -> Material:
	if source == null: return source
	if source is not StandardMaterial3D and source is not ShaderMaterial: return source
	var key := [source, root]
	if _materials.has(key): return _materials[key]
	var material := ShaderMaterial.new()
	material.shader = _shader(source)
	material.render_priority = source.render_priority
	material.set_meta(BASE, source)
	material.set_meta(ROOT, root)
	if source is StandardMaterial3D:
		material.set_shader_parameter("albedo_texture", source.albedo_texture)
		material.set_shader_parameter("albedo_tint", source.albedo_color)
		material.set_shader_parameter("skin_uv", Vector4(source.uv1_scale.x, source.uv1_scale.y, source.uv1_offset.x, source.uv1_offset.y))
		material.set_shader_parameter("alpha_cutoff", source.alpha_scissor_threshold)
		material.set_shader_parameter("emission_tint", source.emission * source.emission_energy_multiplier if source.emission_enabled else Color.BLACK)
		material.set_shader_parameter("emission_multiply", source.emission_operator == BaseMaterial3D.EMISSION_OP_MULTIPLY)
	else:
		for uniform: Dictionary in source.shader.get_shader_uniform_list():
			material.set_shader_parameter(uniform.name, source.get_shader_parameter(uniform.name))
	material.set_shader_parameter("tree_root", root)
	material.set_shader_parameter("tree_phase", phase)
	material.set_shader_parameter("tree_amount", 1.0 if enabled else 0.0)
	_materials[key] = material
	return material

func _shader(source: Material) -> Shader:
	var code: String
	if source is StandardMaterial3D:
		var cull: String = ["cull_back", "cull_front", "cull_disabled"][source.cull_mode]
		code = "shader_type spatial;\nrender_mode %s, diffuse_lambert, specular_disabled%s%s;\n" % [cull, ", shadows_disabled" if source.disable_receive_shadows else "", ", unshaded" if source.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED else ""]
		if source.transparency in [BaseMaterial3D.TRANSPARENCY_ALPHA, BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS]: code += "#define TREE_BLEND\n"
		code += INCLUDE + STANDARD + "\nvoid vertex() { VERTEX = tree_vertex(VERTEX, MODEL_MATRIX); }\n"
	else:
		# Deform before authored vertex lighting (the arena's secondary pass).
		code = source.shader.code.replace("shader_type spatial;", "shader_type spatial;\n" + INCLUDE)
		if "void vertex() {" in code:
			code = code.replace("void vertex() {", "void vertex() {\n\tVERTEX = tree_vertex(VERTEX, MODEL_MATRIX);")
		else: code += "\nvoid vertex() { VERTEX = tree_vertex(VERTEX, MODEL_MATRIX); }\n"
	if not enabled: code = "#define TREE_WIND_OFF\n" + code
	if not _shaders.has(code):
		var shader := Shader.new()
		shader.code = code
		_shaders[code] = shader
	return _shaders[code]

## CPU reference for the raster and ray-scene GPU deformation checks.
## Uniforms, world-space phase, root height and inverse basis match both.
static func vertices(source: PackedVector3Array, transform: Transform3D, material: ShaderMaterial) -> PackedVector3Array:
	var amount: float = material.get_shader_parameter("tree_amount")
	if amount <= 0.0 or absf(transform.basis.determinant()) <= 0.000001: return source
	var root: Vector3 = transform * (material.get_meta(ROOT) as Vector3)
	var phases: Vector3 = material.get_shader_parameter("tree_phase")
	var along := root.x * 0.8 + root.z * 0.6
	var own := 2.2 * sin(root.x * 1.731 + root.z * 2.377)
	var gust := (0.32 + 0.18 * sin(along * 0.78539816 - phases.x + root.x * 0.009 - own) + 0.10 * sin(along * 0.36959914 - phases.y - 0.7 * own)) / 0.75
	var inverse := transform.basis.inverse()
	var result := source.duplicate()
	for i in source.size():
		var world := transform * source[i]
		var height := maxf(world.y - root.y, 0.0)
		if height <= 0.05: continue
		var bend := (0.012 * height + 0.0006 * height * height) * gust * amount
		var flutter := (0.6 * sin(phases.z + world.dot(Vector3(1.7, 2.3, 1.1)) + own) + 0.4 * sin(-phases.z + world.dot(Vector3(-2.3, 1.3, 1.9)) - 1.3 * own)) * 0.018 * minf(height, 2.0) * amount
		result[i] += inverse * Vector3(0.8 * bend + flutter * 0.6, -bend * bend * 0.3 + flutter * 0.5, 0.6 * bend - flutter * 0.6)
	return result
