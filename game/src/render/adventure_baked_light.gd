class_name ELAdventureBakedLight
extends RefCounted
## Some map scenery parts are painted full-bright. Give those surfaces a
## scene-local daylight gain without changing their albedo or true emissions.
## Keeping the original material lets fog, tree wind and the tracer share it.
const BASE := &"day_night_base"
const BODY := """
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic;
uniform bool textured = true;
uniform vec4 albedo_tint : source_color = vec4(1.0);
uniform vec4 skin_uv = vec4(1.0, 1.0, 0.0, 0.0);
uniform float alpha_cutoff = 0.5;
uniform float time_of_day_gain = 1.0;
uniform bool emission_enabled = false;
uniform sampler2D emission_texture : source_color, filter_linear_mipmap_anisotropic;
uniform vec4 emission_tint : source_color = vec4(1.0);
uniform float emission_energy = 1.0;
vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}
vec3 to_display(vec3 c) {
	return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), c));
}
void fragment() {
	vec4 colour = (textured ? texture(albedo_texture, UV * skin_uv.xy + skin_uv.zw) : vec4(1.0)) * albedo_tint * COLOR;
	vec3 lit = (OUTPUT_IS_SRGB ? to_linear(colour.rgb) : colour.rgb) * time_of_day_gain;
	if (emission_enabled) {
		vec3 glow = texture(emission_texture, UV * skin_uv.xy + skin_uv.zw).rgb * emission_tint.rgb;
		lit += (OUTPUT_IS_SRGB ? to_linear(glow) : glow) * emission_energy;
	}
	ALBEDO = OUTPUT_IS_SRGB ? to_display(lit) : lit;
#ifdef BAKED_ALPHA
	ALPHA = colour.a;
#endif
#ifdef BAKED_CUTOUT
	ALPHA_SCISSOR_THRESHOLD = alpha_cutoff;
#endif
}
"""

var gain := 1.0
var _copies: Dictionary = {}
var _shaders: Dictionary = {}
var _shown: Dictionary = {}

static func base(material: Material) -> Material:
	return material.get_meta(BASE) if material != null and material.has_meta(BASE) else material

## The caller excludes units/effects. A tree can have a lit trunk and painted
## full-bright leaves, so adapt each eligible scenery part independently.
## Explicit emission and additive glow retain their own light.
func dress(model: ELModel) -> void:
	for part: MeshInstance3D in model.parts.values():
		if part.mesh == null or not part.visible: continue
		var source := part.material_override as StandardMaterial3D
		if source == null or not source.has_meta(ELFigure.AUTHORED_FULLBRIGHT) or source.blend_mode != BaseMaterial3D.BLEND_MODE_MIX: continue
		if source.emission_enabled and not source.has_meta(ELAdventureObjectLights.MASKED_EMISSION): continue
		part.material_override = material_for(source)

func material_for(source: StandardMaterial3D) -> ShaderMaterial:
	if _copies.has(source): return _copies[source]
	var material := ShaderMaterial.new()
	var modes := ["unshaded", ["cull_back", "cull_front", "cull_disabled"][source.cull_mode]]
	if source.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS: modes.append("depth_prepass_alpha")
	if source.depth_draw_mode == BaseMaterial3D.DEPTH_DRAW_DISABLED: modes.append("depth_draw_never")
	elif source.depth_draw_mode == BaseMaterial3D.DEPTH_DRAW_ALWAYS: modes.append("depth_draw_always")
	var code := "shader_type spatial;\nrender_mode %s;\n" % ", ".join(modes)
	if source.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED: code += "#define BAKED_ALPHA\n"
	if source.transparency in [BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR, BaseMaterial3D.TRANSPARENCY_ALPHA_HASH]: code += "#define BAKED_CUTOUT\n"
	code += BODY.replace("filter_linear_mipmap_anisotropic;", "filter_linear_mipmap_anisotropic, %s;" % ("repeat_enable" if source.texture_repeat else "repeat_disable"))
	if not _shaders.has(code):
		var shader := Shader.new()
		shader.code = code
		_shaders[code] = shader
	material.shader = _shaders[code]
	material.render_priority = source.render_priority
	material.set_meta(BASE, source)
	material.set_shader_parameter("albedo_texture", source.albedo_texture)
	material.set_shader_parameter("textured", source.albedo_texture != null)
	material.set_shader_parameter("albedo_tint", source.albedo_color)
	material.set_shader_parameter("skin_uv", Vector4(source.uv1_scale.x, source.uv1_scale.y, source.uv1_offset.x, source.uv1_offset.y))
	material.set_shader_parameter("alpha_cutoff", source.alpha_scissor_threshold)
	material.set_shader_parameter("emission_enabled", source.emission_enabled and source.emission_texture != null)
	material.set_shader_parameter("emission_texture", source.emission_texture)
	material.set_shader_parameter("emission_tint", source.emission)
	material.set_shader_parameter("emission_energy", source.emission_energy_multiplier)
	_copies[source] = material
	remember(material)
	return material

## Tree wind creates its own shader copy; fog can create another. Register
## each shared material once, never every placement in the map's MultiMeshes.
func remember(material: Material) -> void:
	if not material is ShaderMaterial: return
	var original := ELTreeWind.base(material)
	if not original.has_meta(BASE) or _shown.has(material): return
	_shown[material] = true
	material.set_shader_parameter("time_of_day_gain", gain)

func set_gain(value: float) -> void:
	if is_equal_approx(gain, value): return
	gain = value
	for material: ShaderMaterial in _shown: material.set_shader_parameter("time_of_day_gain", gain)
