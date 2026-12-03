class_name ELArenaNightLights
extends Node3D
## A small prototype of hovering fire at the sides of an outdoor duel.
## The native flame sprites are visuals only; each owns exactly one Omni
## shared with PT through its authored-light path. There are no particles,
## per-frame images, scene scans or light/material allocations.
const FIRE_SHADER := preload("res://src/render/arena_night_fire.gdshader")
const COUNT := 2
## Opposite corners keep one source on each side of the heroes. These stay
## fixed in arena space; they never follow the camera or a moving creature.
const ANCHORS := [Vector2(-10.0, 10.0), Vector2(8.0, -11.5)]
const HEIGHT := 4.4
const BOB := 0.14
const FIRE_SIZE := 2.4
const ENERGY := 2.6
const REACH := 27.0
const LIGHT_COLOUR := Color(1.0, 0.67, 0.32)
const UPDATE_STEP := 0.05
## Evening entry and preview jumps reach full visual/light strength quickly
## but continuously; dawn reverses the same short transition.
const FADE_SECONDS := 1.5
## Two new lamps leave six Compatibility slots for the existing spell pool.
const SHADOW_LIMIT := 2
var lamps: Array[OmniLight3D] = []
var flames: Array[MeshInstance3D] = []
var materials: Array[ShaderMaterial] = []
var strength := 0.0
var target_strength := 0.0
var outdoors := false
var native_flame := false
var _origins := PackedVector3Array()
var _clock := 0.0
var _pending := 0.0
var _shadows := true

func _init() -> void:
	visible = false
	set_process(false)
	# Cycle/arena lighting synchronizes first; PT then consumes these lamps.
	process_priority = 10

func _ready() -> void:
	set_process(maxf(strength, target_strength) > 0.0001)

## Called once after the arena ground is built. Rebuilding the helper reuses
## its same nodes and materials. Enclosed/custom arenas retain their light.
func build(profile: ELProfile, arena_id: String, ground_height: Callable = Callable()) -> void:
	outdoors = ELDayNight.outdoor_arena(arena_id)
	set_cycle(false, 0.5)
	if not outdoors: return
	var atlas := profile.texture("Effects/SpellShop") if profile != null else null
	native_flame = atlas != null
	if flames.is_empty():
		var mesh := QuadMesh.new()
		mesh.size = Vector2.ONE * FIRE_SIZE
		for i in COUNT:
			var material := ShaderMaterial.new()
			material.shader = FIRE_SHADER
			# Like native combat sprites, draw after the distant transparent
			# sky layers (1..3). Depth testing still lets real scenery hide it.
			material.render_priority = 10
			material.set_shader_parameter("fire_seed", float(i) * 1.73)
			material.set_shader_parameter("night_strength", 0.0)
			materials.append(material)
			var flame := MeshInstance3D.new()
			flame.mesh = mesh
			flame.material_override = material
			flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			flame.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			add_child(flame)
			flames.append(flame)
			var lamp := OmniLight3D.new()
			lamp.light_color = LIGHT_COLOUR
			lamp.light_energy = 0.0
			lamp.omni_range = REACH
			lamp.omni_attenuation = 1.0
			lamp.light_specular = 0.35
			lamp.shadow_enabled = _shadows and i < SHADOW_LIMIT and ELGlowLights.shadows_available()
			lamp.shadow_bias = 0.04
			lamp.shadow_normal_bias = 0.3
			add_child(lamp)
			lamps.append(lamp)
	_origins.resize(COUNT)
	for i in COUNT:
		var at := Vector3(ANCHORS[i].x, 0, ANCHORS[i].y)
		var floor_y := float(ground_height.call(at.x, at.z)) if ground_height.is_valid() else 0.0
		at.y = (floor_y if is_finite(floor_y) else 0.0) + HEIGHT
		_origins[i] = at
		flames[i].position = at
		lamps[i].position = at
		materials[i].set_shader_parameter("flame_atlas", atlas)
		materials[i].set_shader_parameter("native_flame", native_flame)

## The start of evening requests full light. Only the temporal fade controls
## its appearance, without a second long solar-height ramp toward night.
## Spell dimming does not activate it: callers pass the active cycle state.
static func strength_at(phase: float) -> float:
	# Snap sub-millisecond clock noise at the quarter-day boundaries.
	var time := snappedf(fposmod(phase, 1.0), 0.000001)
	return 0.0 if time >= 0.25 and time < 0.75 else 1.0

## The scene forwards its Shadows preference; the renderer cap still wins.
func set_shadows(enabled: bool) -> void:
	if _shadows == enabled: return
	_shadows = enabled
	for i in lamps.size():
		lamps[i].shadow_enabled = enabled and i < SHADOW_LIMIT and ELGlowLights.shadows_available()

func set_cycle(enabled: bool, phase: float) -> void:
	if not enabled or not outdoors:
		var changed := strength > 0.0 or target_strength > 0.0
		target_strength = 0.0
		strength = 0.0
		_pending = 0.0
		visible = false
		set_process(false)
		if changed:
			_apply_strength()
			_update_lamps()
		return
	target_strength = strength_at(phase)
	# A newly active helper starts processing while its shader/light strength
	# is still zero. It must not be hidden from its own fade-in update.
	visible = maxf(strength, target_strength) > 0.0001
	set_process(visible)

func _process(delta: float) -> void:
	if maxf(strength, target_strength) <= 0.0 or not is_visible_in_tree(): return
	_clock = fposmod(_clock + maxf(delta, 0.0), 1200.0)
	_pending += maxf(delta, 0.0)
	if _pending < UPDATE_STEP: return
	var elapsed := _pending - fmod(_pending, UPDATE_STEP)
	_pending = fmod(_pending, UPDATE_STEP)
	var next := move_toward(strength, target_strength, elapsed / FADE_SECONDS)
	if next != strength:
		strength = next
		_apply_strength()
	_update_lamps()
	if strength <= 0.0 and target_strength <= 0.0:
		visible = false
		set_process(false)

func _apply_strength() -> void:
	for material: ShaderMaterial in materials:
		material.set_shader_parameter("night_strength", strength)

func _update_lamps() -> void:
	for i in lamps.size():
		var wave := _clock + float(i) * 2.31
		var at := _origins[i]
		at.y += sin(wave * 0.85) * BOB
		flames[i].position = at
		lamps[i].position = at
		# Low-amplitude changes keep the flame alive without strobing shadows.
		var flicker := 1.0 + 0.035 * sin(wave * 2.3) + 0.015 * sin(wave * 5.7)
		lamps[i].light_energy = ENERGY * strength * flicker
		lamps[i].visible = strength > 0.0001
