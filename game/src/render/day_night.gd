class_name ELDayNight
extends CanvasLayer
## Visual time of day, shared by outdoor adventure maps and duels.
## The originals bake much of their light into unlit terrain and backdrops,
## so the cycle grades the finished world below the interface.
## The active scene's directional light follows a sun/moon arc, so figure
## shadows turn and lengthen as the light rises and sets. Game days and combat
## rules do not change; disabling the cycle restores the authored light.
## Keeping one clock on the view carries the same time into a map encounter.

const LAYER := -9 # After sharpening (-10), before every interface layer.
## Cycle lengths offered in Options, in minutes; the setting is an index.
const LENGTH_MINUTES := [3, 7, 10, 15]
const DEFAULT_LENGTH := 2
const CYCLE_SECONDS := 600.0 # The default length, used without settings.
const PREVIEW_PHASES := [0.5, 0.5, 0.75, 0.0, 0.25]
const MOON_ENERGY := 0.4
## Fade direct light near the horizon before handing shadows to the other
## body. The sky's existing grade carries dawn/dusk through this twilight.
const HORIZON_FADE := 0.22
## Longest step of the clock in one frame (seconds). A long frame (a stall
## while the game or driver compiles shaders) otherwise moved the sun several
## degrees at once: every shadow on the field jumped, and the path tracer's
## shadow history was cut everywhere a shadow edge passed.
const MAX_STEP := 0.1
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
## {light: DirectionalLight3D, sync: Callable(strength)} for the active world.
## sync updates map-specific relief, water and silhouette-shadow uniforms.
var scene_light: Callable
var phase := 0.5
var rect: ColorRect
var _shown_phase := -1.0
var _sun: DirectionalLight3D
var _authored_basis := Basis.IDENTITY
var _authored_energy := 1.0
var _last_energy := -1.0
var _sync_light: Callable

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
	# Before scene lighting and the path tracer read the directional light.
	process_priority = -50

func _process(delta: float) -> void:
	if settings == null or not bool(settings.values.get("day_night_cycle", true)) or not scene_context.is_valid():
		visible = false
		_restore_light()
		return
	apply(true, int(settings.values.get("day_night_preview", 0)), minf(delta, MAX_STEP), int(scene_context.call()))

func apply(enabled: bool, preview: int, delta: float, context: int) -> void:
	visible = enabled and context in [Context.OUTDOOR_PAUSED, Context.OUTDOOR_PLAYING]
	if not visible: _restore_light()
	if not enabled or context == Context.HIDDEN: return
	preview = clampi(preview, 0, PREVIEW_PHASES.size() - 1)
	if preview > 0: phase = PREVIEW_PHASES[preview]
	elif context in [Context.OUTDOOR_PLAYING, Context.ENCLOSED_PLAYING]: phase = fposmod(phase + maxf(delta, 0.0) / cycle_seconds(), 1.0)
	if not visible: return
	_update_light()
	if is_equal_approx(phase, _shown_phase): return
	_shown_phase = phase
	var look := palette(phase)
	var material := rect.material as ShaderMaterial
	material.set_shader_parameter("tint", look.tint)
	material.set_shader_parameter("saturation", look.saturation)

## The chosen length of a full day, in seconds.
func cycle_seconds() -> float:
	if settings == null: return CYCLE_SECONDS
	return seconds_for(int(settings.values.get("day_night_length", DEFAULT_LENGTH)))

static func seconds_for(length: int) -> float:
	return float(LENGTH_MINUTES[clampi(length, 0, LENGTH_MINUTES.size() - 1)]) * 60.0

func _exit_tree() -> void:
	_restore_light()

## Orbit in the scene's authored frame. At noon the light retains its exact
## original bearing and elevation. Sunrise and sunset lie on opposite sides
## of the horizon; the full moon follows the same arc half a day later.
static func celestial_light(time: float, noon: Vector3) -> Dictionary:
	noon = noon.normalized()
	if noon.y <= 0.0: noon = Vector3(noon.x, 0.65, noon.z).normalized()
	var east := Vector3.UP.cross(noon).normalized()
	if east.is_zero_approx(): east = Vector3.RIGHT
	var sun_angle := fposmod(time - 0.25, 1.0) * TAU
	var moon := sun_angle >= PI
	var arc := sun_angle - (PI if moon else 0.0)
	var height := maxf(sin(arc), 0.0)
	var strength := smoothstep(0.0, HORIZON_FADE, height) * (MOON_ENERGY if moon else 1.0)
	return {"direction": (east * cos(arc) + noon * height).normalized(), "strength": strength, "moon": moon}

func _update_light() -> void:
	if not scene_light.is_valid():
		_restore_light()
		return
	var target: Dictionary = scene_light.call()
	var light := target.get("light") as DirectionalLight3D
	if not is_instance_valid(light):
		_restore_light()
		return
	if light != _sun:
		_restore_light()
		_sun = light
		_authored_basis = light.basis
		_authored_energy = light.light_energy
		_last_energy = -1.0
		_sync_light = target.get("sync", Callable())
	# Options may change a map's base energy (e.g. toggling shadows). Keep
	# that new setting instead of restoring an obsolete value on exit.
	if _last_energy >= 0.0 and not is_equal_approx(light.light_energy, _last_energy):
		_authored_energy = light.light_energy
	var sky := celestial_light(phase, _authored_basis.z)
	var toward: Vector3 = sky.direction
	light.basis = Basis.looking_at(-toward, Vector3.FORWARD if absf(toward.y) > 0.99 else Vector3.UP)
	_last_energy = _authored_energy * float(sky.strength)
	light.light_energy = _last_energy
	if _sync_light.is_valid(): _sync_light.call(float(sky.strength))

func _restore_light() -> void:
	if is_instance_valid(_sun):
		_sun.basis = _authored_basis
		# Preserve another system's explicit energy change if no frame of the
		# cycle has consumed it yet. Spell colours are never owned here.
		if _last_energy < 0.0 or is_equal_approx(_sun.light_energy, _last_energy):
			_sun.light_energy = _authored_energy
		if _sync_light.is_valid(): _sync_light.call(1.0)
	_sun = null
	_sync_light = Callable()
	_last_energy = -1.0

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
