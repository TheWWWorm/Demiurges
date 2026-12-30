class_name ELDayNight
extends Node
## Time of day, shared by outdoor adventure maps and duels. Illumination
## changes before rendering, including the path tracer's sky and bounces.
## Painted terrain and backdrops follow the scene through their materials;
## there is no screen filter over the world, spells or interface.
## The active scene's directional light follows a sun/moon arc, so figure
## shadows turn and lengthen as the light rises and sets. Game days and combat
## rules do not change; disabling the cycle restores the authored light.
## Keeping one clock on the view carries the same time into a map encounter.

## Cycle lengths offered in Options, in minutes; the setting is an index.
const LENGTH_MINUTES := [3, 7, 10, 15]
const DEFAULT_LENGTH := 2
const CYCLE_SECONDS := 600.0 # The default length, used without settings.
const PREVIEW_PHASES := [0.5, 0.5, 0.75, 0.0, 0.25]
## Ordinary map heroes must remain readable without a glowing weapon.
## The painted landscape and shaded figures share this modest night floor;
## local sources keep their own energy and the moon keeps directional shade.
const MOON_ENERGY := 0.08
const NIGHT_AMBIENT := 0.06
## The second game's map is lit brighter at night: at MOON_ENERGY and
## NIGHT_AMBIENT its villages, roads and forests sank into near black. The raster map's
## ground and scenery are painted and take the night level as their gain
## (the moon gives only their silhouette shadows), so both rise together;
## traced, the moon then gives the same picture. On e2mission11, 13 and 21
## the mean brightness at night rose by about half, raster and traced alike.
## The moon matches a battle's (ARENA_MOON_ENERGY).
const SECOND_MAP_MOON_ENERGY := 0.16
const SECOND_MAP_NIGHT_AMBIENT := 0.12
## Battles are lit at night by the moon itself: a cool directional light,
## the key light of the scene with its own shadows, over a low skylight.
## Their close camera and shaded figures use a separate night calibration
## from the adventure map's painted terrain and small actor presentation.
## The battle moon stands high (ARENA_MOON_ELEVATION), so it lights level
## ground nearly fully: at 0.25 the night read as an overcast day.
const ARENA_MOON_ENERGY := 0.17
const ARENA_NIGHT_AMBIENT := 0.06
## Display-encoded moonlight colour for battles. A cool tint loses luminance
## when linearised, so ARENA_MOON_ENERGY is set with this colour in mind.
const ARENA_MOON_COLOUR := Color(0.66, 0.76, 1.0)
## On the adventure map a lower, offset lunar path gives the night its own shadows. Reusing the
## noon bearing with nearly equal sun/ambient reductions made the painted
## scenery look like the daytime image behind a dimming filter.
const MOON_AZIMUTH := deg_to_rad(55.0)
const MOON_ELEVATION_SCALE := 0.65
## A battle's moon has its own path, given by the scene as the direction the
## player's standing view looks from ("moon_view"). It rides high on the
## viewer's side of the field, off to one side, so the hero facing the camera
## is lit from the front and the other from the side, not both backlit. It
## drifts across that side during the night, and never sinks low enough for
## walls, ship hulls or the horizon fade to put the whole field in shadow.
const ARENA_MOON_SIDE := Vector2(deg_to_rad(25.0), deg_to_rad(60.0))
const ARENA_MOON_ELEVATION := Vector2(deg_to_rad(52.0), deg_to_rad(64.0))
## A battle's moon is already up before the sun sets and stays until after
## sunrise. Across these windows of the clock the one directional light turns
## from sun to moon (and back), mixing their energy, colour and direction by
## each body's share, so twilight is never darker than the night after it.
const ARENA_DUSK := Vector2(0.69, 0.745)
const ARENA_DAWN := Vector2(0.26, 0.31)
## The tracer reads the same illumination factor for painted map scenery.
const LIGHT_GAIN := &"day_night_gain"
## Explicit clock phase for sky presentation and dusk fixtures. Illumination
## alone cannot distinguish twilight from a spell that temporarily dims light.
const LIGHT_PHASE := &"day_night_phase"
const SUN_DIRECTION := &"day_night_sun_direction"
## Fade direct light near the horizon before handing shadows to the other
## body. Ambient twilight continues while neither body lights the ground.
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
const OUTDOOR_ARENAS := ["green", "red", "black", "blue", "fort", "ship", "chaotscity", "vitalscity", "synthetscity", "kinetscity", "allods"]
var settings: ELSettings
## Context separates illumination from the shared clock: time still passes
## while playing underground, without changing the enclosed scene's lighting.
var scene_context: Callable
## {light, environment, sync: Callable(strength), time_of_day: Callable(gain)}.
## The callbacks update the map's relief, shadows and painted surfaces.
## A map whose hour never changes adds "fixed_phase": it is lit by that phase
## even with the cycle switched off, while the clock goes on for other scenes.
var scene_light: Callable
var phase := 0.5
var active := false
var _sun: DirectionalLight3D
var _environment: Environment
var _authored_basis := Basis.IDENTITY
var _authored_energy := 1.0
var _authored_ambient := 1.0
var _authored_colour := Color.WHITE
## Which body's colour the light shows: -1 untouched, 0 sun, 1 moon.
var _colour_body := -1
var _moon_colour := Color.WHITE
var _last_energy := -1.0
var _last_ambient := -1.0
var _last_strength := -1.0
var _last_gain := -1.0
var _sync_light: Callable
var _sync_time_of_day: Callable

func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Before scene lighting and the path tracer read the directional light.
	process_priority = -50

func _process(delta: float) -> void:
	if settings == null or not bool(settings.values.get("day_night_cycle", true)) or not scene_context.is_valid():
		if settings != null and scene_context.is_valid() and _stands_still(int(scene_context.call())):
			active = true
			_update_light()
			return
		active = false
		_restore_light()
		return
	apply(true, int(settings.values.get("day_night_preview", 0)), minf(delta, MAX_STEP), int(scene_context.call()))

func apply(enabled: bool, preview: int, delta: float, context: int) -> void:
	active = enabled and context in [Context.OUTDOOR_PAUSED, Context.OUTDOOR_PLAYING]
	if not active: _restore_light()
	if not enabled or context == Context.HIDDEN: return
	preview = clampi(preview, 0, PREVIEW_PHASES.size() - 1)
	if preview > 0: phase = PREVIEW_PHASES[preview]
	elif context in [Context.OUTDOOR_PLAYING, Context.ENCLOSED_PLAYING]: phase = fposmod(phase + maxf(delta, 0.0) / cycle_seconds(), 1.0)
	if not active: return
	_update_light()

## Whether the scene shown now has an hour of its own.
func _stands_still(context: int) -> bool:
	return context in [Context.OUTDOOR_PAUSED, Context.OUTDOOR_PLAYING] and scene_light.is_valid() and float(scene_light.call().get("fixed_phase", -1.0)) >= 0.0

## The chosen length of a full day, in seconds.
func cycle_seconds() -> float:
	if settings == null: return CYCLE_SECONDS
	return seconds_for(int(settings.values.get("day_night_length", DEFAULT_LENGTH)))

static func seconds_for(length: int) -> float:
	return float(LENGTH_MINUTES[clampi(length, 0, LENGTH_MINUTES.size() - 1)]) * 60.0

func _exit_tree() -> void:
	_restore_light()

## Orbit in the scene's authored frame. At noon the light retains its exact
## original bearing and elevation. The moon follows its own lower, offset
## arc. Each body's strength reaches zero before the horizon handoff.
static func celestial_light(time: float, noon: Vector3, moon_energy := MOON_ENERGY) -> Dictionary:
	noon = noon.normalized()
	if noon.y <= 0.0: noon = Vector3(noon.x, 0.65, noon.z).normalized()
	var sun_angle := fposmod(time - 0.25, 1.0) * TAU
	var moon := sun_angle >= PI
	var arc := sun_angle - (PI if moon else 0.0)
	if moon:
		if Vector2(noon.x, noon.z).is_zero_approx():
			noon = Vector3(0.0, MOON_ELEVATION_SCALE, -sqrt(1.0 - MOON_ELEVATION_SCALE * MOON_ELEVATION_SCALE))
		else:
			noon = Vector3(noon.x, noon.y * MOON_ELEVATION_SCALE, noon.z).normalized()
		noon = noon.rotated(Vector3.UP, MOON_AZIMUTH)
	var east := Vector3.UP.cross(noon).normalized()
	if east.is_zero_approx(): east = Vector3.RIGHT
	var height := maxf(sin(arc), 0.0)
	var strength := smoothstep(0.0, HORIZON_FADE, height) * (moon_energy if moon else 1.0)
	return {"direction": (east * cos(arc) + noon * height).normalized(), "strength": strength, "moon": moon}

## A battle's light at `time`: the sun on its usual arc, and the moon on the
## battle's own high path (see ARENA_MOON_SIDE), blended where both are up.
## `view` is the horizontal direction toward the standing camera, in the
## light's parent frame. "mix" is the moon's share of the light (0 by day).
static func arena_light(time: float, noon: Vector3, view: Vector3, moon_energy := ARENA_MOON_ENERGY) -> Dictionary:
	var sun := celestial_light(time, noon, 0.0)
	var sun_strength := float(sun.strength)
	var t := fposmod(time, 1.0)
	var moon_weight := smoothstep(ARENA_DUSK.x, ARENA_DUSK.y, t) if t >= 0.5 else 1.0 - smoothstep(ARENA_DAWN.x, ARENA_DAWN.y, t)
	var moon_strength := moon_weight * moon_energy
	var total := sun_strength + moon_strength
	var mix := moon_strength / total if total > 0.0 else 1.0
	var direction: Vector3 = sun.direction
	if mix > 0.0:
		var moon := arena_moon_direction(t, noon, view)
		direction = moon if mix >= 1.0 else direction.slerp(moon, mix).normalized()
	return {"direction": direction, "strength": total, "moon": mix >= 0.5, "mix": mix}

## The battle moon's direction (toward the moon) at `time`.
static func arena_moon_direction(time: float, noon: Vector3, view: Vector3) -> Vector3:
	view = Vector3(view.x, 0.0, view.z)
	if view.is_zero_approx(): view = Vector3.BACK
	view = view.normalized()
	# Stand on the same side of the view as the authored sun, so the painted
	# backdrop's light and the figures' shading roughly agree.
	var side := 1.0 if view.cross(Vector3(noon.x, 0.0, noon.z)).y >= 0.0 else -1.0
	# The path runs from the start of dusk to the end of dawn.
	var night := clampf(fposmod(time - ARENA_DUSK.x, 1.0) / (1.0 - ARENA_DUSK.x + ARENA_DAWN.y), 0.0, 1.0)
	var bearing := side * lerpf(ARENA_MOON_SIDE.x, ARENA_MOON_SIDE.y, night)
	var elevation := lerpf(ARENA_MOON_ELEVATION.x, ARENA_MOON_ELEVATION.y, sin(night * PI))
	var horizontal := view.rotated(Vector3.UP, bearing)
	return (horizontal * cos(elevation) + Vector3.UP * sin(elevation)).normalized()

## The sunset remains in the sun's sky direction after the physical lamp
## hands over to the moon. Continue that solar orbit below the horizon.
static func solar_direction(time: float, noon: Vector3) -> Vector3:
	noon = noon.normalized()
	if noon.y <= 0.0: noon = Vector3(noon.x, 0.65, noon.z).normalized()
	var east := Vector3.UP.cross(noon).normalized()
	if east.is_zero_approx(): east = Vector3.RIGHT
	var angle := fposmod(time - 0.25, 1.0) * TAU
	return (east * cos(angle) + noon * sin(angle)).normalized()

func _update_light() -> void:
	if not scene_light.is_valid():
		_restore_light()
		return
	var target: Dictionary = scene_light.call()
	var light := target.get("light") as DirectionalLight3D
	if not is_instance_valid(light):
		_restore_light()
		return
	var environment := target.get("environment") as Environment
	if light != _sun or environment != _environment:
		_restore_light()
		_sun = light
		_authored_basis = light.basis
		_authored_energy = light.light_energy
		_last_energy = -1.0
		_last_strength = -1.0
		_last_gain = -1.0
		_sync_light = target.get("sync", Callable())
		_sync_time_of_day = target.get("time_of_day", Callable())
		_authored_colour = light.light_color
		_colour_body = -1
		_environment = environment
		if _environment != null: _authored_ambient = _environment.ambient_light_energy
	var hour := float(target.get("fixed_phase", -1.0))
	if hour < 0.0: hour = phase
	# Options may change a map's base energy (e.g. toggling shadows). Keep
	# that new setting instead of restoring an obsolete value on exit.
	if _last_energy >= 0.0 and not is_equal_approx(light.light_energy, _last_energy):
		_authored_energy = light.light_energy
	var parent_basis := light.global_basis * light.basis.inverse() if light.is_inside_tree() else Basis.IDENTITY
	var sky: Dictionary
	if target.has("moon_view"):
		var view: Vector3 = parent_basis.inverse() * (target.moon_view as Vector3)
		sky = arena_light(hour, _authored_basis.z, view, float(target.get("moon_energy", ARENA_MOON_ENERGY)))
	else:
		sky = celestial_light(hour, _authored_basis.z, float(target.get("moon_energy", MOON_ENERGY)))
	_update_colour(light, float(sky.get("mix", 1.0 if sky.moon else 0.0)), target)
	var toward: Vector3 = sky.direction
	var basis := Basis.looking_at(-toward, Vector3.FORWARD if absf(toward.y) > 0.99 else Vector3.UP)
	if light.is_inside_tree():
		# Read from the parent, not from the light's own turned basis: its
		# rounding would move a light that stands still.
		var above := light.get_parent() as Node3D
		var frame := above.global_basis if above != null else Basis.IDENTITY
		var held := ELShadowGrid.steady(light, frame * basis, light.get_viewport().get_camera_3d())
		if held != frame * basis: basis = frame.inverse() * held
	var moved := light.basis != basis
	if moved: light.basis = basis
	var strength := float(sky.strength)
	_last_energy = _authored_energy * strength
	if not is_equal_approx(light.light_energy, _last_energy): light.light_energy = _last_energy
	var gain := ambient_strength(hour, float(target.get("night_ambient", NIGHT_AMBIENT)))
	if _environment != null:
		if _last_ambient >= 0.0 and not is_equal_approx(_environment.ambient_light_energy, _last_ambient):
			_authored_ambient = _environment.ambient_light_energy
		_last_ambient = _authored_ambient * gain
		if not is_equal_approx(_environment.ambient_light_energy, _last_ambient): _environment.ambient_light_energy = _last_ambient
		if float(_environment.get_meta(LIGHT_GAIN, -1.0)) != gain: _environment.set_meta(LIGHT_GAIN, gain)
		if float(_environment.get_meta(LIGHT_PHASE, -1.0)) != hour: _environment.set_meta(LIGHT_PHASE, hour)
		var solar := (parent_basis * solar_direction(hour, _authored_basis.z)).normalized()
		if _environment.get_meta(SUN_DIRECTION, Vector3.ZERO) != solar: _environment.set_meta(SUN_DIRECTION, solar)
	# Fixed previews and paused clocks keep the same light. Rewriting its
	# transform and the map uniforms every frame dirties otherwise idle render
	# state; live changes still arrive on the exact frame that they occur.
	if _sync_light.is_valid() and (moved or _last_strength != strength): _sync_light.call(strength)
	if _sync_time_of_day.is_valid() and _last_gain != gain: _sync_time_of_day.call(gain)
	_last_strength = strength
	_last_gain = gain

## A scene may give the moon its own colour. Without a battle moon path it
## changes at the horizon handoff, where neither body lights the ground; on
## a battle's path it follows the moon's share of the light ("mix") through
## twilight. A spell that tints the scene light ("colour_busy") owns the
## colour while it plays; the moon's colour returns once it ends, and a
## handoff waits for it.
func _update_colour(light: DirectionalLight3D, mix: float, target: Dictionary) -> void:
	if not target.has("moon_colour"):
		if _colour_body == 1: light.light_color = _authored_colour
		_colour_body = -1
		return
	var busy: Callable = target.get("colour_busy", Callable())
	if busy.is_valid() and bool(busy.call()): return
	if mix <= 0.0:
		if _colour_body == 1: light.light_color = _authored_colour
		_colour_body = 0
		return
	# The sun's colour is read only in full daylight, never mid-blend, so a
	# daytime change (e.g. a completed scene-light spell) stays the sun's.
	if _colour_body != 1: _authored_colour = light.light_color
	_moon_colour = target.moon_colour
	_colour_body = 1
	var wanted := _moon_colour
	if mix < 1.0: wanted = _authored_colour.srgb_to_linear().lerp(_moon_colour.srgb_to_linear(), mix).linear_to_srgb()
	if light.light_color != wanted: light.light_color = wanted

func _restore_light() -> void:
	if is_instance_valid(_sun):
		if _sun.basis != _authored_basis: _sun.basis = _authored_basis
		if _colour_body == 1: _sun.light_color = _authored_colour
		# Preserve another system's explicit energy change if no frame of the
		# cycle has consumed it yet. Spell colours are never owned here.
		if _last_energy < 0.0 or is_equal_approx(_sun.light_energy, _last_energy):
			_sun.light_energy = _authored_energy
	if _environment != null:
		if _last_ambient < 0.0 or is_equal_approx(_environment.ambient_light_energy, _last_ambient):
			_environment.ambient_light_energy = _authored_ambient
		_environment.remove_meta(LIGHT_GAIN)
		_environment.remove_meta(LIGHT_PHASE)
		_environment.remove_meta(SUN_DIRECTION)
	if _sync_light.is_valid(): _sync_light.call(1.0)
	if _sync_time_of_day.is_valid(): _sync_time_of_day.call(1.0)
	_sun = null
	_colour_body = -1
	_environment = null
	_sync_light = Callable()
	_sync_time_of_day = Callable()
	_last_energy = -1.0
	_last_ambient = -1.0
	_last_strength = -1.0
	_last_gain = -1.0

static func outdoor_arena(arena_id: String) -> bool:
	return arena_id.strip_edges().get_slice(".", 0).to_lower() in OUTDOOR_ARENAS

static func world_context(outdoors: bool, paused: bool) -> int:
	if outdoors: return Context.OUTDOOR_PAUSED if paused else Context.OUTDOOR_PLAYING
	return Context.ENCLOSED_PAUSED if paused else Context.ENCLOSED_PLAYING

static func ambient_strength(time: float, night_ambient := NIGHT_AMBIENT) -> float:
	# Skylight fades through twilight, including just below the horizon.
	# Work in light energy, not display RGB, and keep an exact daylight plateau.
	var height := sin((fposmod(time, 1.0) - 0.25) * TAU)
	return lerpf(night_ambient, 1.0, smoothstep(-0.15, 0.4, height))
