class_name ELDayNight
extends CanvasLayer
## Visual time of day, shared by outdoor adventure maps and duels.
## The originals bake much of their light into unlit terrain and backdrops,
## so the cycle grades the finished world below the interface.
## It does not change game days, combat rules, or the authored sun/shadows.
## Keeping one clock on the view carries the same time into a map encounter.

const LAYER := -9 # After sharpening (-10), before every interface layer.
const CYCLE_SECONDS := 180.0
const PREVIEW_PHASES := [0.5, 0.5, 0.75, 0.0, 0.25]
enum Context { HIDDEN, OUTDOOR_PAUSED, OUTDOOR_PLAYING, ENCLOSED_PLAYING, ENCLOSED_PAUSED }
## Surface battlefields have a solar cycle. Dungeon and White are enclosed
## halls, and Ether is another plane. Unknown/custom arena families retain
## their authored lighting until explicitly classified as outdoors.
const OUTDOOR_ARENAS := ["green", "red", "black", "blue", "fort", "ship", "chaotscity", "vitalscity", "synthetscity"]
const SHADER := """
shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_nearest, repeat_disable;
uniform vec3 tint = vec3(1.0);
uniform float saturation = 1.0;
void fragment() {
	vec3 colour = textureLod(screen, SCREEN_UV, 0.0).rgb;
	float luminance = dot(colour, vec3(0.2126, 0.7152, 0.0722));
	colour = mix(vec3(luminance), colour, saturation);
	// Retain some brightness in highlights, so night still has readable
	// figures and bright magic, while black fog stays black.
	vec3 gain = mix(tint, vec3(1.0), smoothstep(0.65, 1.0, luminance) * 0.18);
	COLOR = vec4(colour * gain, 1.0);
}
"""

var settings: ELSettings
## Context separates the visible palette from the shared clock: time still
## passes while playing underground, without recolouring the enclosed scene.
var scene_context: Callable
var phase := 0.5
var rect: ColorRect
var _shown_phase := -1.0

func _init() -> void:
	layer = LAYER
	# Read the sharpened image, rather than reusing its earlier screen copy.
	var copy := BackBufferCopy.new()
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	add_child(copy)
	rect = ColorRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	var shader := Shader.new()
	shader.code = SHADER
	var material := ShaderMaterial.new()
	material.shader = shader
	rect.material = material
	add_child(rect)
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS

func _process(delta: float) -> void:
	if settings == null or not bool(settings.values.get("day_night_cycle", true)) or not scene_context.is_valid():
		visible = false
		return
	apply(true, int(settings.values.get("day_night_preview", 0)), delta, int(scene_context.call()))

func apply(enabled: bool, preview: int, delta: float, context: int) -> void:
	visible = enabled and context in [Context.OUTDOOR_PAUSED, Context.OUTDOOR_PLAYING]
	if not enabled or context == Context.HIDDEN: return
	preview = clampi(preview, 0, PREVIEW_PHASES.size() - 1)
	if preview > 0: phase = PREVIEW_PHASES[preview]
	elif context in [Context.OUTDOOR_PLAYING, Context.ENCLOSED_PLAYING]: phase = fposmod(phase + maxf(delta, 0.0) / CYCLE_SECONDS, 1.0)
	if not visible: return
	if is_equal_approx(phase, _shown_phase): return
	_shown_phase = phase
	var look := palette(phase)
	var material := rect.material as ShaderMaterial
	material.set_shader_parameter("tint", look.tint)
	material.set_shader_parameter("saturation", look.saturation)

static func outdoor_arena(arena_id: String) -> bool:
	return arena_id.strip_edges().get_slice(".", 0).to_lower() in OUTDOOR_ARENAS

static func world_context(outdoors: bool, paused: bool) -> int:
	if outdoors: return Context.OUTDOOR_PAUSED if paused else Context.OUTDOOR_PLAYING
	return Context.ENCLOSED_PAUSED if paused else Context.ENCLOSED_PLAYING

static func palette(time: float) -> Dictionary:
	# A daylight plateau and smooth dawn/dusk avoid a constant coloured cast.
	var hours := [0.0, 0.16, 0.25, 0.37, 0.63, 0.75, 0.84, 1.0]
	var night := Vector3(0.36, 0.48, 0.72)
	var colours := [night, night, Vector3(0.98, 0.78, 0.70), Vector3.ONE,
		Vector3.ONE, Vector3(1.0, 0.62, 0.44), night, night]
	var saturation := [0.78, 0.78, 0.93, 1.0, 1.0, 0.94, 0.78, 0.78]
	var at := fposmod(time, 1.0)
	for i in hours.size() - 1:
		if at > hours[i + 1]: continue
		var blend := smoothstep(float(hours[i]), float(hours[i + 1]), at)
		return {"tint": (colours[i] as Vector3).lerp(colours[i + 1], blend),
			"saturation": lerpf(saturation[i], saturation[i + 1], blend)}
	return {"tint": night, "saturation": 0.78}
