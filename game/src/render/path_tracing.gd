class_name ELPathTracing
extends Node
## Experimental path-traced lighting for battles and the adventure map
## (desktop Forward+ on Vulkan with a ray-tracing GPU). F7 switches it on and
## off, Shift+F7 shows the traced light alone.
##
## The raster view keeps its geometry, textures, effects and backdrop. A
## ray pass after the opaque pass traces, per pixel, a soft sun shadow, light
## from glowing effects and diffuse bounces against a snapshot of the scene
## (figures' morph frames and placements are refreshed each frame), smooths
## the noise over time and space, and swaps the raster light for the traced
## light. Each scene registers its camera; tracing follows the current one.
##
## With NVIDIA DLSS upscaling and the "ray_reconstruction" setting (engines
## with the SDK, ELGraphicsSDK), DLSS Ray Reconstruction removes the noise
## instead: one fresh sample a pixel, no temporal or spatial smoothing, and the
## light handed over with four guides (path_trace_reconstruction.gd).
##
## The traced scene has fixed budgets (geometry ranges, objects, texture
## layers). Freed geometry is reused, a fragmented budget is packed by a
## rebuild, and what cannot fit at all keeps its raster light (warned once).
## limits_report holds the counts; --path-tracing-stats prints them.
##
## This is the gatherer: what is traced, and when it is told to the GPU. The
## tracer itself is the shared addon's (res://addons/godot_pathtracer, also used
## by other games: change it in its own repository), and how this game's sky,
## sun, lamps and painted surfaces look on it is path_trace_look.gd.

signal changed(active: bool)

const Effect := preload("res://addons/godot_pathtracer/pt_effect.gd")
const PtScene := preload("res://addons/godot_pathtracer/pt_scene.gd")
const Ranges := preload("res://addons/godot_pathtracer/pt_ranges.gd")
const Look := preload("res://src/render/path_trace_look.gd")
const Reconstruction := preload("res://src/render/path_trace_reconstruction.gd")

const LAYER_SIZE := 256
const LAYERS := 256
## A surface's flags, in its look and in the GPU's record of it (its own word,
## which Look reads; _shader_flags tells the addon what it must know).
const SURFACE_ALPHA := 1
const SURFACE_SCENERY := 2
const SURFACE_GROUND := 4
const SURFACE_EMISSION := 8
const SURFACE_EMISSION_MULTIPLY := 16
const SURFACE_FULLBRIGHT := 64
const SURFACE_SOFT_EMITTER := 128
const SURFACE_SOFT_CUTOUT := 256
const SURFACE_ARENA_RECEIVER := 131072
const SURFACE_NIGHT_WINDOWS := 262144
const SURFACE_PRIMARY_CULL_BACK := 2048
## Painted map scenery, which receives night illumination, shadows and lamps.
const SURFACE_UNLIT_SHADOWED := 8192
## Metal (ELFigure.metal_material), traced with a glossy reflection where
## its mask (in the emission layer's place) says.
const SURFACE_METAL := 16384
## A figure's feather, hair or cloth card (ELFigure.is_soft_part, cut out):
## thin, so it passes some sun to its far side and some through its cuts.
const SURFACE_THIN := 32768
## Scenery kept out of the sun's shadow rays (ELArena.shades_from_sun); every
## other ray still meets it.
const SURFACE_NO_SUN_SHADOW := 65536
const SURFACE_CLAMP_UV := 32
## Angular radius of the sun's disc (tangent), which sets shadow softness.
const SUN_RADIUS := ELPathTracingSupport.SUN_RADIUS
## Effect lights traced at once. Authored point lights have priority over glow.
const LIGHT_LIMIT := 64
## Light given off per unit of summed particle colour, and its reach.
const GLOW_STRENGTH := 1.0
## Brightest colour component one effect light may reach (not a spell's,
## which lights as its raster lamp: see _effect_lights). A dense aura sums
## to a very bright source (a hero's glowing weapon passes 8), which bleached
## the ground around it; capped, it still lights its surroundings.
const GLOW_LIMIT := 2.5
## A spell's patches closer than this are one light (ELGlowLights.merged,
## whose own distance suits the raster's few lamps). Merged that far, a
## summoning flash wrapped round a figure became one light inside the
## figure's body, which lit neither that figure nor much past it; its patches
## around the figure light it from every side, as in Demiurges 0.30.2.
const SPELL_MERGE := 1.0
## Brightest colour component one spell light may reach: a glow's own
## colour up to this, as in Demiurges 0.30.2 (the raster lamps' energy for
## the same glow is a good deal less, for want of a roll-off on bright
## ground). The composite rolls the added light off by the surface's own
## brightness (shouldered), so it no longer floods the snow.
const SPELL_LIGHT_LIMIT := 2.5
## The same for a spell's large fire (ELCombatEffects.FIRE_PATCHES: a bolt, a
## wall of fire, a summoning flash): as bright as Demiurges 0.30.2 gave it, a
## colour up to 8 falling off as 4 / d squared, which is this at
## SPELL_LAMP_REFERENCE (2.5) in the ray program. Capped as a lamp is, the flash
## of a creature summoned a few metres off left its summoner's side unlit.
const SPELL_FIRE_LIGHT_LIMIT := 5.12
## How far an effect's light carries, before its own size: two units are a
## metre, and a wall of fire lights the ground several metres around it, so
## a figure beside one stands in its light and throws a shadow from it.
const GLOW_REACH := 9.0
## The arena's own fires and glows (steady sources) are its lamps, hung high
## and far apart: their light carries across the ring.
const ARENA_GLOW_REACH := 14.0
## DLSS Ray Reconstruction is trusted with the unsmoothed light after this
## many frames in a row with a new evaluation, and given up after this many
## without one (see _ray_reconstruction_trusted).
const RR_TRUST_FRAMES := 8
const RR_STALL_FRAMES := 3
## Scene membership is re-read this often (seconds).
const SCAN_INTERVAL := 0.5
## The adventure map traces only the ground the camera sees and this much
## round it (world units; a map cell is 2): light bounced off the sides of what
## stands there reaches no further worth seeing. A revealed map otherwise sends
## every object on it to the ray scene each frame, and each costs about a
## microsecond.
const TRACE_MARGIN := 16.0
## Towards the sun it goes as far as something this tall throws its shadow.
const TRACE_HEIGHT := 12.0
const TRACE_SHADOW := 40.0
## The region moves in steps of this size, so a scrolling camera rarely
## changes what is traced.
const TRACE_STEP := 16.0
## Where rays along the view's edges that miss the ground are cut short.
const TRACE_FAR := 240.0

var enabled := false
var lighting_view := false
var settings: ELSettings
## Puts the on-screen messages into the game's language (English as given).
var translate: Callable

var _effect: Effect
var _attachment := preload("res://addons/godot_pathtracer/pt_compositor.gd").new()
var _reconstruction_compositor: Compositor
# Registered scenes: {camera, root, sun, environment, effects, arena}.
var _contexts: Array[Dictionary] = []
var _active := false     # tracing asked for on the current context
var _committed := false  # its GPU side is ready and the lighting switched over
var _snapshot_suspended := false # target Window cannot currently draw
## Why the GPU side could not be set up, once it failed ("" while it has not).
var failure_report := ""
var _camera: Camera3D
var _root: Node3D
var _sun: DirectionalLight3D
var _env: Environment
var _arena: ELArena
var _effects: ELCombatEffects
var _adventure_effects: Array[ELAdventureEffects] = []
## Each map effect provider's merged, shaped lights from its objects' glows (lamps,
## fires, crystals: they stay where they are), refreshed every
## MAP_GLOW_SECONDS: rebuilding them from the animated sprites every frame
## cost about 2 ms on a dense map. Figures' glows (a hero's sword) move with
## them and are read every frame.
var _merged_glows := {}
## The selected fixed lamps before authored lights are appended. Reuse
## only when no moving or fading glow competes for the same budget.
var _fixed_budget := -1
var _fixed_pairs := PackedFloat32Array()
var _map_glow_age := 0.0
const MAP_GLOW_SECONDS := 1.0 / 15.0
var _models: Array[ELModel] = []
## Animated map figures (idle creatures, walking heroes) change pose every
## frame and were read in full each time: about half the snapshot on a dense
## map. Each is read on every other frame; between, its last read is placed
## where its parts stand now (a pose one frame old, never a stale position).
## model id -> [snapshot serial, part names, placements, live indices, omitted names, moving offset].
var _animated_reads := {}
# The preceding moving list is immutable. A half-rate read can be two
# frames old, so compare transforms against the actual submission.
var _previous_moving := []
var _snapshot_serial := 0
var _static_nodes: Array[GeometryInstance3D] = []
var _wind_nodes: Array[MultiMeshInstance3D] = []
var _wind_ids := {}
## The map marks placement/fog changes. Keep those rows and their current
## region cut while only the wind pose changes, avoiding whole-map instance
## transform/color readbacks every frame. Entries leave with their batches.
var _wind_placements := {}
## Main-thread state only. Nothing here is shared with the render queue.
## The queue receives immutable group arrays and membership generations.
class WindBatch extends RefCounted:
	var initialized := false
	var multimesh: MultiMesh
	var transform := Transform3D.IDENTITY
	var count := -1
	var colours := false
	var root := Vector3.ZERO
	var revision: Variant
	var rows: Array = []
	var roots := PackedVector2Array()
	var region_known := false
	var region := Rect2()
	var shown: Array = []
	var group: Array = []
	var ids := PackedInt64Array()
	var live := {}
	var phase := Vector3.ZERO
	var epoch := -1
	var mesh: Mesh
	var look := {}
	var amount := 0.0
	var vertices := 0
	var appearance: WindSample
	var appearance_revision := -1
	var material: ShaderMaterial

class WindSample extends RefCounted:
	var frame := -1
	var moving := false
	var phase := Vector3.ZERO
	var amount := 0.0
	var root := Vector3.ZERO
	var values: Array = [Vector3.ZERO, 0.0, Vector3.ZERO]
	var values_frame := -1
	var authored: Material
	var painted := false
	var shared := false
	var look_frame := -1
	var look := {}
	var revision := 0
	var look_amount := 0.0

class WindLook extends RefCounted:
	var frame := -1
	var look := {}

var _wind_frame := 0
var _wind_samples := {}
var _wind_plain_looks := {}
var _wind_painted_looks := {}
var _wind_groups: Array = []
var _wind_group_key := PackedInt64Array()
var _wind_group_live := {}


var _next_wind_id := -1
var _static_entries := []
var _static_live := {}    # batch ids with at least one traced placement
## The scan's placements before the trace region is applied: the map's
## ground (always traced) and the instanced map objects (cut to the region).
var _static_ground := []
var _static_objects := []
var _static_cache := {}   # node id -> [global transform, count, entries, revision, MultiMesh id]
var _static_version := 0
## The adventure map's traced region (x, z in world units); empty traces all.
var _region := Rect2()
## Map objects (figures on the adventure map) unchanged since they were last
## read: model id -> [global transform, pose count, parts, part states, live
## ids, group]. A fully revealed map holds hundreds of them, nearly all still
## (off screen their poses wait), and reading every part each frame cost more
## than the tracing. A held model is read again when it moves, changes pose,
## swaps a part's mesh or material or shows or hides a part (HELD_PART_CHECK),
## and one model a frame in turn regardless.
var _held_models := {}
## Held objects' parts are compared every this many frames (a quarter each
## frame): a swapped material or a hidden part is traced a few frames late.
const HELD_PART_CHECK := 4
var _held_version := 0
## The held objects' group versions last sent, and the count that names them.
var _held_key := PackedInt64Array()
var _held_list := 0
var _verify_next := 0
var _scan := 0.0
## Last submitted source light. Abrupt previews must not reuse daylight's
## temporal history after the raster scene has already changed to night.
var _light_seen := PackedVector3Array()
var _sky_strength_seen := 1.0
## The figures' own lights as last traced: [place, extent, colour, reach].
var _figure_lights := []
## A spell's lights as last traced, the same way (see _steady_lights).
var _spell_lights := []
## Authored lamps whose raster contribution is temporarily owned by PT.
var _raster_lamps: Array[OmniLight3D] = []
var _last_light_bytes := PackedByteArray()
var _last_light_records := PackedFloat32Array()
var _track_lamp_colour := false
var _tracked_lamps := PackedInt32Array()
var _label: Label
var _label_time := 0.0
# Main-thread snapshot state, cleared together with the GPU side on a reset.
var _slots := {}          # node id -> {mesh, pose, look, flags}
var _stir_arrivals := false
var _layers := {}         # [texture, solid] -> [layer (-1 none), has alpha, optional pending colour mips]
var _texture_revision := 0
var _next_layer := 0
var _layer_keys := []     # layer -> its [texture, solid] key (null when free)
var _free_layers: Array[int] = [] # reusable at full capacity, may still hold cached keys
var _cold_layers: Array[int] = [] # unused at the last growth check, still cached
var _layer_released := PackedInt64Array() # snapshot of the last departing holder
const PENDING_LAYER := -2
var _collecting_layers := false
var _incoming_layers := {} # distinct new keys at an atlas boundary
var _incoming_materials := {} # slots waiting for those keys in this snapshot
var _averages := {}       # [texture, solid] -> linear average colour
# Layers handed out during the current snapshot, which no slot holds yet.
var _pinned := {}
# Material records re-sent because their texture gave its layer up.
var _layer_ops := []
var _retry_layers_pending := false
## Only slots currently using a fallback can need a material repair.
var _fallback_slots := {}
var _layer_counts := {"textures": 0, "evicted": 0, "given_up": 0, "without_layer": 0, "recovered": 0}
var _stats_clock := 0.0
static var _layers_warned := false
## The traced scene's budget as last read (geometry ranges, objects, texture
## layers, rebuilds), for the status file and --path-tracing-stats.
static var limits_report := {}
var _mesh_data := {}      # Mesh -> {vertex, index, uv}
var _rest_bytes: Variant = null # Mesh -> PackedByteArray for this snapshot only
var _morph_bytes := {} # Mesh -> [weight, frame, next frame, pose, source frames, optional packed inputs...]
var _benchmarking := false
# Development check (--path-tracing-fx=Effect): repeats an effect from the
# player's hero at the other every three seconds.
var _fx_name := ""
var _fx_clock := 1.0
var _fx_plays := 0
var _fx_shot := ""         # --path-tracing-fx-shot=file: a screenshot of the second play
var _fx_delay := 0.8       # --path-tracing-fx-delay=seconds after it starts
var _fx_shot_at := 0.0
var _snapshot_us := 0
## Opt-in CPU stage timings for repeatable developer benchmarks. Fine-grained
## counters are inclusive of their parent stage; disabled in normal play.
var snapshot_profile_us := {}
var snapshot_profile_counts := {}
## A full geometry clear invalidates admitted batch membership without
## traversing its placements. Individual removals invalidate their owner.
var _wind_epoch := 0
## Tree sway cost most of a dense map's traced frame: re-posing ~1500 trees
## and rebuilding their acceleration structures every frame (RTX 3090, dense
## map at night: 24 FPS, against 52-68 FPS with the traced trees still).
## The trees drawn on screen still sway every frame. The traced copy, which
## only casts their shadows and bounce light, is refreshed a few trees per
## frame so every tree is re-posed once per WIND_REFRESH_SECONDS; no frame
## pays for all of them. Between rescans the held tree groups are reused.
const WIND_REFRESH_SECONDS := 2.0
## Every frame may re-pose at least this many tree vertices, so a scene with
## few trees (a duel's arena) keeps its traced sway current about every frame.
const WIND_FLOOR_VERTICES := 10000.0
var _wind_cycle: Array = []
var _wind_cycle_vertices := 0
var _wind_cursor := 0
var _wind_budget := 0.0
var _wind_rest_epoch := -1
var _wind_reusable := false
var _profile_snapshot := false
## Diagnostic samples contain scalar IDs/numbers only, cleared each snapshot.
var _profile_model_stage := false
var _profile_model_blends := []
var _saved_msaa := -1
var _saved_aa := -1
## DLSS Ray Reconstruction this run, for the graphics status file: whether it
## was asked for last frame and how many frames' guides the engine took or
## refused.
static var ray_reconstruction_report := {}
## The addon's denoiser where the engine takes the guides, else null.
var _reconstruction: Reconstruction
# _ray_reconstruction_trusted: the evaluations counted last frame (-1 none
# yet), frames in a row with and without a new one, and the verdict.
var _rr_evaluations := -1
var _rr_steady := 0
var _rr_stalled := 0
var _rr_trusted := false

static func available() -> bool:
	return Effect.unavailable().is_empty()

func _ready() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	_label = Label.new()
	_label.position = Vector2(16, 12)
	_label.add_theme_font_size_override("font_size", 18)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 6)
	_label.visible = false
	layer.add_child(_label)
	if available():
		var setup := Look.setup(LIGHT_LIMIT, LAYERS, LAYER_SIZE)
		if Reconstruction.supported():
			_reconstruction = Reconstruction.new()
			setup.guides = true
			setup.denoiser = _reconstruction
		_effect = Effect.new(setup)
	enabled = available() and (OS.get_cmdline_user_args().has("--path-tracing") or (settings != null and bool(settings.values.get("path_tracing", false))))
	lighting_view = enabled and OS.get_cmdline_user_args().has("--path-tracing-light")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--path-tracing-fx="): _fx_name = arg.get_slice("=", 1)
		elif arg.begins_with("--path-tracing-fx-shot="): _fx_shot = arg.get_slice("=", 1)
		elif arg.begins_with("--path-tracing-fx-delay="): _fx_delay = float(arg.get_slice("=", 1))
		elif arg.begins_with("--path-tracing-fail="): Effect.test_failure = arg.get_slice("=", 1)
	# The GPU side is made while the game starts (the menus and loading
	# screens), not in a battle's first traced frames.
	if enabled: _effect.prepare_soon()
	_profile_snapshot = OS.get_cmdline_user_args().has("--path-tracing-profile")
	# Runs after the scenes' own cameras have moved each frame.
	process_priority = 1000

## A battle: its stage (arena and figures), arena, camera and effects.
func attach(stage: Node3D, arena: ELArena, camera: Camera3D, effects: ELCombatEffects = null) -> void:
	register(camera, stage, arena.light, arena.environment_settings, effects, arena)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--path-tracing-bench") and not _benchmarking: _benchmark(arg.get_slice("=", 1))

## A scene to trace while `camera` is the current one: everything drawn under
## `root`, lit by `sun` and `environment`. `effects` adds glowing effects;
## `arena` its scenery light limit.
func register(camera: Camera3D, root: Node3D, sun: DirectionalLight3D, environment: Environment, effects: ELCombatEffects = null, arena: ELArena = null) -> void:
	_contexts = _contexts.filter(func(c: Dictionary) -> bool: return is_instance_valid(c.camera) and c.camera != camera and is_instance_valid(c.root))
	_contexts.append({"camera": camera, "root": root, "sun": sun, "environment": environment, "effects": effects, "arena": arena})
	if _effect == null: return
	if camera.is_current(): _select_context(_contexts.back())

func _select_context(context: Dictionary) -> void:
	if not is_instance_valid(context.root) or not context.root.is_inside_tree():
		_deactivate()
		_camera = null
		return
	_switch(context)

func _switch(context: Dictionary) -> void:
	_deactivate()
	_camera = context.camera
	_root = context.root
	_sun = context.sun
	_env = context.environment
	_effects = context.effects if is_instance_valid(context.effects) else null
	_arena = context.arena if is_instance_valid(context.arena) else null
	_adventure_effects.clear()
	if _arena == null: _adventure_effects.assign(ELAdventureEffects.scene_providers(_root))
	_models.clear()
	_static_nodes.clear()
	_wind_nodes.clear()
	# A previously submitted frame may still be reading the old array.
	_static_entries = []
	_static_cache.clear()
	_held_models.clear()
	_animated_reads.clear()
	_scan = 0.0
	_reset()
	if enabled: _activate()

func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or key.keycode != KEY_F7: return
	if _effect == null:
		# Said even where no scene is traced (the Compatibility renderer has none).
		if RenderingServer.get_current_rendering_method() != "forward_plus" or RenderingServer.get_current_rendering_driver_name() != "vulkan":
			_say(_t("Path tracing needs Vulkan: choose Forward+ (Vulkan) in Options and restart the game"))
		else:
			_say(_t("Path tracing needs a GPU with hardware ray tracing"))
		get_viewport().set_input_as_handled()
		return
	if not is_instance_valid(_camera): return
	if key.shift_pressed:
		if not enabled: return
		lighting_view = not lighting_view
		_say(_t("Traced light only" if lighting_view else "Path tracing: on"))
	else:
		set_enabled(not enabled)
		if settings != null: settings.values.path_tracing = enabled
		_say(_t("Path tracing: on" if enabled else "Path tracing: off"))
	get_viewport().set_input_as_handled()

## Switches tracing on or off (where the renderer and GPU allow it).
func set_enabled(on: bool) -> void:
	on = on and _effect != null and _effect.state() not in [Effect.FAILED, Effect.RELEASED]
	if on == enabled: return
	enabled = on
	if not on: lighting_view = false
	if enabled: _activate()
	else: _deactivate()

## Whether the current scene is drawn traced (its GPU side ready and the
## lighting switched over).
func traced() -> bool:
	return _committed

func _t(text: String) -> String:
	return translate.call(text) if translate.is_valid() else text

func _say(text: String) -> void:
	_label.text = text + "   " + _t("(F7 on/off, Shift+F7 light view)")
	_label.visible = true
	_label_time = 3.0

## Shadow maps and multisampling give way to the traced shadows while on;
## everything returns to the scene's own settings when tracing stops. The
## GPU side is set up on the render thread first (its programs, buffers and
## images): the lighting switches over only once that has worked (_commit),
## and a failure leaves the raster lighting as it was (_give_up).
func _activate() -> void:
	if _effect == null: return
	_effect.prepare_soon()
	if _active or not is_instance_valid(_camera): return
	_active = true
	# The traced scene is rebuilt from scratch whenever tracing starts: the
	# scene may have changed meanwhile, and a stale copy lost its objects
	# (no shadows on a map after switching tracing off and on).
	_reset()
	_scan = 0.0
	_effect.enabled = true
	_effect.reset_history()
	if _effect.state() == Effect.READY: _commit()

func _commit() -> void:
	# Keep both passes on the camera's private compositor. Remove our second
	# pass before the addon checks for edits and restores the original.
	if _reconstruction_compositor != null and _camera.compositor != _reconstruction_compositor:
		_detach_reconstruction()
	_attachment.attach(_camera, _effect)
	if _reconstruction != null and _reconstruction_compositor == null:
		_reconstruction_compositor = _camera.compositor
		var effects := _reconstruction_compositor.compositor_effects
		effects.append_array(_reconstruction.passes())
		_reconstruction_compositor.compositor_effects = effects
	if _committed: return
	_committed = true
	var viewport := get_viewport()
	if _saved_msaa < 0:
		_saved_msaa = viewport.msaa_3d
		_saved_aa = viewport.screen_space_aa
	viewport.msaa_3d = Viewport.MSAA_DISABLED
	viewport.screen_space_aa = _traced_antialiasing()
	if is_instance_valid(_sun):
		_sun.set_meta("traced_shadow", _sun.shadow_enabled)
		_sun.shadow_enabled = false
	_sync_map_light()
	_bloom(true)
	changed.emit(true)

## After the display options were applied again (closing the original
## Options or a question box does this): the options' anti-aliasing becomes
## the one restored when tracing stops, and tracing keeps multisampling off,
## which the traced image cannot be composed onto.
func display_applied() -> void:
	if not _committed: return
	var viewport := get_viewport()
	_saved_msaa = viewport.msaa_3d
	_saved_aa = viewport.screen_space_aa
	viewport.msaa_3d = Viewport.MSAA_DISABLED
	viewport.screen_space_aa = _traced_antialiasing()
	_effect.reset_history()

func _traced_antialiasing() -> Viewport.ScreenSpaceAA:
	# Small changes in traced light make post AA switch abruptly between the
	# bright wood and the dark sides of Ship's thin rigging and railings.
	if is_instance_valid(_arena) and _arena.scene_id == "Ship.001": return Viewport.SCREEN_SPACE_AA_DISABLED
	# An SDK upscaler smooths the whole image itself.
	if settings != null and ELGraphicsSDK.active_upscaler(settings.values) != ELGraphicsSDK.OFF: return Viewport.SCREEN_SPACE_AA_DISABLED
	return Viewport.SCREEN_SPACE_AA_FXAA

## The GPU side could not be set up (or lost its images): tracing stops,
## the raster lighting and anti-aliasing come back, and nothing more is
## sent to the render thread.
func _give_up() -> void:
	_deactivate()
	enabled = false
	lighting_view = false
	failure_report = _effect.failure()
	push_warning("Path tracing stopped: " + failure_report)
	_say(_t("Path tracing could not start on this GPU"))

func _detach_reconstruction() -> void:
	if _reconstruction_compositor == null: return
	var effects := _reconstruction_compositor.compositor_effects
	for item: CompositorEffect in _reconstruction.passes(): effects.erase(item)
	_reconstruction_compositor.compositor_effects = effects
	_reconstruction_compositor = null

func _deactivate() -> void:
	_snapshot_suspended = false
	_detach_reconstruction()
	_attachment.detach()
	if not _active: return
	_active = false
	_effect.enabled = false
	if not _committed: return
	_committed = false
	var viewport := get_viewport()
	if _saved_msaa >= 0:
		viewport.msaa_3d = _saved_msaa as Viewport.MSAA
		viewport.screen_space_aa = _saved_aa as Viewport.ScreenSpaceAA
		_saved_msaa = -1
	if is_instance_valid(_sun) and _sun.has_meta("traced_shadow"):
		# A battle's shadows follow the options, which may change meanwhile.
		_sun.shadow_enabled = bool(settings.values.get("shadows", true)) if _arena != null and settings != null else bool(_sun.get_meta("traced_shadow"))
		_sun.remove_meta("traced_shadow")
	_sync_map_light()
	_restore_effect_lights()
	_bloom(false)
	changed.emit(false)

## The terrain keeps its painted base while the tracer relights it. Update
## that choice immediately when PT takes or releases the scene, even paused.
func _sync_map_light() -> void:
	if is_instance_valid(_root) and _root is ELAdventureScene:
		_root.sync_time_of_day(float(_env.get_meta(ELDayNight.LIGHT_GAIN, 1.0)) if _env != null else 1.0)

func _process(delta: float) -> void:
	if _label.visible:
		_label_time -= delta
		_label.visible = _label_time > 0.0
	if _effect == null: return
	if enabled: _effect.pump()
	var current := get_viewport().get_camera_3d()
	if current != _camera:
		for context: Dictionary in _contexts:
			if context.camera == current and is_instance_valid(current):
				_select_context(context)
				break
	if current == null or current != _camera or not is_instance_valid(_root) or not _root.is_inside_tree():
		# The adventure camera is a sibling of the world and can outlive it.
		# A camera without a live scene needs ordinary raster lighting.
		# Forget the selected camera, but keep its registration so returning
		# to it rebuilds the scene and history after any off-camera changes.
		_deactivate()
		_camera = null
		return
	if not _fx_name.is_empty(): _effect_check(delta)
	if _active:
		match _effect.state():
			Effect.READY: _commit()
			Effect.FAILED: _give_up()
	if not enabled or not _committed or not is_instance_valid(_root): return
	# Processing continues while Windows is minimized, but its compositor
	# may stop consuming updates. Keep the last pending deltas intact and
	# stop producing more until this camera's Window can draw again.
	if not _target_window_can_draw():
		_snapshot_suspended = true
		return
	if _snapshot_suspended: _resume_snapshot()
	var started := Time.get_ticks_usec()
	_snapshot(delta)
	_snapshot_us = Time.get_ticks_usec() - started

## Registered PT cameras currently belong to the main Window. This query
## does not imply that a future SubViewport is active or sampled.
func _target_window_can_draw() -> bool:
	var window := _camera.get_window()
	return is_instance_valid(window) and window.can_draw()

func _resume_snapshot() -> void:
	_snapshot_suspended = false
	# Objects, parts and in-place materials may have changed without a
	# snapshot. Re-read all visible content on the first drawable frame.
	# Slots/layers and their queued definitions stay in order; clearing the
	# operation mailbox alone would lose state the producer already knows.
	_scan = 0.0
	_held_models.clear()
	_animated_reads.clear()
	_static_cache.clear()
	_wind_placements.clear()
	_clear_glow_history()
	_effect.reset_history()

func _snapshot(delta: float) -> void:
	var measured_at := Time.get_ticks_usec() if _profile_snapshot else 0
	var stage_at := measured_at
	if _profile_snapshot:
		snapshot_profile_us = {"surface": 0, "update_slot": 0, "wind_deform": 0, "wind_parameters": 0, "morph_blend": 0,
			"collect_tree": 0, "scan_statics": 0, "model_held_validation": 0, "wind_checks": 0,
			"wind_placements": 0, "wind_classification": 0, "wind_validation": 0, "wind_append": 0}
		snapshot_profile_counts = {"surface": 0, "update_slot": 0, "wind_vertices": 0, "morph_vertices": 0, "pose_bytes": 0, "wind_fast_slots": 0, "wind_fast_poses": 0,
			"wind_active_batches": 0, "wind_cached_batches": 0, "wind_phase_ops": 0, "wind_group_builds": 0}
		snapshot_profile_us.merge({"model_surface": 0, "model_update_slot": 0, "model_classification": 0,
			"model_parts": 0, "model_held_append": 0, "model_assembly": 0, "model_morph_diagnostics": 0})
		snapshot_profile_counts.merge({"model_visible": 0, "model_in_region": 0, "model_full": 0,
			"model_held_hits": 0, "model_held_misses": 0, "model_pose_reuse": 0, "model_parts_seen": 0, "model_surface_calls": 0,
			"model_parts_accepted": 0, "model_slot_calls": 0, "model_slot_noops": 0,
			"model_define_ops": 0, "model_material_ops": 0, "model_pose_ops": 0,
			"model_state_rebuilds": 0, "model_group_reuse": 0, "model_group_new": 0,
			"model_morph_requests": 0, "model_morph_unique": 0, "model_morph_duplicates": 0,
			"model_morph_vertices_unique": 0, "model_morph_vertices_duplicate": 0})
	if _texture_revision != ELIconUpscale.texture_revision:
		_reset()
		_scan = 0.0
		_effect.reset_history()
	# Options or scene effects may turn the shadow map back on.
	if is_instance_valid(_sun) and _sun.shadow_enabled: _sun.shadow_enabled = false
	if _effect.take_overflow():
		# The render thread's ranges are fragmented: every object is sent anew
		# (the textures stay), packed, in this frame's batch.
		_clear_snapshot_slots()
		_held_models.clear()
		_animated_reads.clear()
		_effect.queue_reset(false)
		_scan = 0.0
	_scan -= delta
	_rest_bytes = {}
	_stir_arrivals = not _slots.is_empty()
	_pinned.clear()
	_collecting_layers = true
	var ops := []
	var region := _trace_region()
	var region_moved := region != _region
	var rescanned := false
	_region = region
	if _scan <= 0.0:
		_scan = SCAN_INTERVAL
		rescanned = true
		_models.clear()
		_static_nodes.clear()
		_wind_nodes.clear()
		var collect_at := Time.get_ticks_usec() if _profile_snapshot else 0
		_collect(_root)
		_prune_wind_batches()
		if _profile_snapshot: snapshot_profile_us.collect_tree += Time.get_ticks_usec() - collect_at
		var statics_at := Time.get_ticks_usec() if _profile_snapshot else 0
		_scan_statics(ops)
		if _profile_snapshot: snapshot_profile_us.scan_statics += Time.get_ticks_usec() - statics_at
	elif region_moved: _cut_statics(ops)
	if _profile_snapshot:
		snapshot_profile_us.collect_statics = Time.get_ticks_usec() - stage_at
		stage_at = Time.get_ticks_usec()
	var instances := []
	var groups := []
	var held_key := PackedInt64Array()
	var held_now := {}
	var live := _static_live.duplicate()
	if _profile_snapshot:
		snapshot_profile_us.static_liveness = Time.get_ticks_usec() - stage_at
		stage_at = Time.get_ticks_usec()
	if _wind_reusable and not rescanned and not region_moved and _wind_epoch == _wind_rest_epoch:
		# Membership is re-read with each rescan (SCAN_INTERVAL) or region
		# change; in between the held groups stand as they were.
		groups.append_array(_wind_groups)
		held_key.append_array(_wind_group_key)
		live.merge(_wind_group_live)
	else:
		_wind_rest_epoch = _wind_epoch
		var before := instances.size()
		_trace_wind_batches(ops, instances, live, groups, held_key)
		# Placements outside a held group travel in `instances` and must be
		# re-read each frame, so only fully grouped sway may be reused.
		_wind_reusable = instances.size() == before
	_refresh_wind(ops, delta)
	if _profile_snapshot:
		snapshot_profile_us.wind = Time.get_ticks_usec() - stage_at
		stage_at = Time.get_ticks_usec()
	if _profile_snapshot:
		_profile_model_stage = true
		_profile_model_blends.clear()
	var verify := _verify_next % maxi(_models.size(), 1)
	_verify_next += 1
	_snapshot_serial += 1
	var animated_now := {}
	# A figure's linked parts frequently wear the same material. Share a
	# direct override only for this snapshot so in-place edits stay visible.
	var model_looks := {}
	# Combat effects reject ordinary paint and can turn the same fullbright
	# override into a soft emitter. Keep their classifications separate.
	var effect_looks := {}
	# Linked figures repeat the same authored part names. Their soft-shadow
	# classification depends only on the name, not the pose or material.
	var soft_parts: Dictionary[String, bool] = {}
	var model_index := -1
	for model: ELModel in _models:
		model_index += 1
		if not is_instance_valid(model) or not model.is_visible_in_tree(): continue
		if _profile_snapshot: snapshot_profile_counts.model_visible += 1
		var parent := model.get_parent()
		var map_object := parent is ELAdventureScene
		var model_id := model.get_instance_id()
		if map_object and region.has_area() and not region.has_point(Vector2(model.global_position.x, model.global_position.z)):
			# Like wind placements, off-region figures release their GPU slots.
			# Keeping every visited model here pinned its textures forever,
			# starving later views even when their own footprint fitted.
			continue
		if _profile_snapshot: snapshot_profile_counts.model_in_region += 1
		if map_object and model_index != verify:
			var held: Array = _held_models.get(model_id, [])
			var held_at := Time.get_ticks_usec() if _profile_snapshot else 0
			var unchanged := not held.is_empty() and _still_held(model, held, (model_index + _verify_next) % HELD_PART_CHECK == 0)
			if _profile_snapshot: snapshot_profile_us.model_held_validation += Time.get_ticks_usec() - held_at
			if unchanged:
				var append_at := Time.get_ticks_usec() if _profile_snapshot else 0
				live.merge(held[4])
				groups.append(held[5])
				held_key.append(model_id)
				held_key.append(held[5][1])
				held_now[model_id] = held
				if _profile_snapshot:
					snapshot_profile_us.model_held_append += Time.get_ticks_usec() - append_at
					snapshot_profile_counts.model_held_hits += 1
				continue
			if _profile_snapshot: snapshot_profile_counts.model_held_misses += 1
			var read: Array = _animated_reads.get(model_id, [])
			# Meshless effect anchors and hidden pieces have no placements.
			# Confirm they're still absent before reusing the rest of the pose.
			if not read.is_empty() and read[0] == _snapshot_serial - 1 and (model_index + _snapshot_serial) % 2 == 1 \
				and read[1].size() + read[4].size() == model.parts.size() \
				and (read[4].is_empty() or _still_absent(model, read[4])):
				var names: Array = read[1]
				var previous: Array = read[2]
				var start := instances.size()
				for i in names.size():
					# A replacement can arrive before the previous part is
					# freed. Validate identity before reusing its slot.
					var current: Variant = model.parts.get(names[i])
					if not is_instance_valid(current): break
					var part := current as MeshInstance3D
					var entry: Array = previous[i]
					var id: int = entry[0]
					if part.get_instance_id() != id or not part.is_visible_in_tree() or part.mesh != _slots[id].mesh: break
					# Reuse the read's ray mask, but never mutate a queued placement.
					var transform := part.global_transform
					instances.append(entry if transform == entry[1] else [id, transform, entry[2], 255])
				if instances.size() == start + names.size():
					if read[5] != start:
						_shift_actor(ops, read, instances, start, start)
						read[5] = start
					live.merge(read[3])
					# Kept with its serial: the next frame reads it in full.
					animated_now[model_id] = read
					if _profile_snapshot: snapshot_profile_counts.model_pose_reuse += 1
					continue
				instances.resize(start) # A stale part requires a full read of this model.
		if _profile_snapshot:
			snapshot_profile_counts.model_full += 1
			snapshot_profile_counts.model_parts_seen += model.parts.size()
		var classify_at := Time.get_ticks_usec() if _profile_snapshot else 0
		var morphs: Dictionary = model._previous_morphs
		var effect := parent is ELCombatEffects
		var looks := effect_looks if effect else model_looks
		# Only map actors can be held as a group. Arena actors and effects
		# always submit every visible placement, directly in traversal order.
		var entries := [] if map_object else instances
		var entry_names: Array = [] if map_object else EMPTY_PARTS
		var entry_live := {} if map_object else live
		var no_sun_shadow := is_instance_valid(_arena) and not _arena.shades_from_sun(model)
		var parts_us := 0
		var omitted: Array = [] if map_object else EMPTY_PARTS
		var states: Array = [] if map_object else EMPTY_PARTS
		var state_index := 0
		if map_object: states.resize(model.parts.size() * 4)
		# Soft (blended) looks can fade in place, unseen by _still_held.
		var holdable := map_object
		for part_name: String in model.parts:
			var current: Variant = model.parts[part_name]
			if not is_instance_valid(current):
				holdable = false
				continue
			var node := current as MeshInstance3D
			var mesh := node.mesh
			var material := node.material_override
			var shown := node.is_visible_in_tree()
			# Keep the validation state as we read each part, including
			# hidden equipment and anchors that never reach slot assembly.
			if holdable:
				states[state_index] = mesh
				states[state_index + 1] = material
				states[state_index + 2] = shown
				states[state_index + 3] = node.transform
				state_index += 4
			if mesh == null or not shown:
				if map_object: omitted.append(part_name)
				continue
			var surface_at := Time.get_ticks_usec() if _profile_snapshot else 0
			var look: Dictionary
			var windy := false
			var cached: Variant = looks.get(material)
			if cached != null:
				look = cached
			else:
				windy = ELTreeWind.moving(material)
				look = _surface(node, effect)
				# Painted scenery shares a shader wrapper. Its standard base
				# fully determines the look, but the wrapper adds a shadow flag.
				# Key by the wrapper itself and keep wind and mesh fallbacks out.
				if not windy and (material is BaseMaterial3D and not material.has_meta(ELAdventureBakedLight.BASE) \
						or material is ShaderMaterial and material.has_meta(ELAdventureBakedLight.BASE) \
						and material.get_meta(ELAdventureBakedLight.BASE) is BaseMaterial3D):
					looks[material] = look
				if _profile_snapshot:
					snapshot_profile_counts.surface += 1
					snapshot_profile_counts.model_surface_calls += 1
			if _profile_snapshot:
				var surface_us := Time.get_ticks_usec() - surface_at
				snapshot_profile_us.surface += surface_us
				snapshot_profile_us.model_surface += surface_us
			if look.is_empty(): continue
			if windy: holdable = false
			if (int(look.flags) & SURFACE_SOFT_EMITTER) != 0: holdable = false
			var parts_at := Time.get_ticks_usec() if _profile_snapshot else 0
			var thin := false
			if look.has("cutoff"):
				if not soft_parts.has(part_name): soft_parts[part_name] = ELFigure.is_soft_part(part_name)
				thin = soft_parts[part_name]
			if thin or no_sun_shadow:
				# Per-part flags must not leak into another slot sharing this look.
				look = look.duplicate()
				if thin: look.flags |= SURFACE_THIN
				if no_sun_shadow: look.flags |= SURFACE_NO_SUN_SHADOW
			var frame := -1
			var next_frame := -1
			var weight := 0.0
			var pair: Variant = morphs.get(part_name)
			if pair != null and pair.size() == 2 and mesh.has_meta("morph_positions"):
				frame = pair[0]
				if pair[1] != frame:
					next_frame = pair[1]
					weight = node.get_blend_shape_value(next_frame)
			var id := node.get_instance_id()
			var wind := material as ShaderMaterial if windy else null
			var op_count := ops.size() if _profile_snapshot else 0
			var slot_at := Time.get_ticks_usec() if _profile_snapshot else 0
			var transform := node.global_transform
			# A linked rigid part can move without any slot work. Cached looks
			# exclude wind. An old morph or wind pose still needs a reset.
			var updated := false
			if cached != null and pair == null:
				var slot: Dictionary = _slots.get(id, EMPTY_SLOT)
				updated = not slot.is_empty() and slot.mesh == mesh and slot.pose == Vector3(-1, -1, 0) \
					and slot.wind_pose.is_empty() and slot.look == look and not slot.has("wind_owner")
			if not updated:
				updated = _update_slot(ops, id, mesh, frame, look, next_frame, weight, wind, transform)
			if _profile_snapshot:
				var slot_us := Time.get_ticks_usec() - slot_at
				snapshot_profile_us.update_slot += slot_us
				snapshot_profile_us.model_update_slot += slot_us
				snapshot_profile_counts.update_slot += 1
				snapshot_profile_counts.model_slot_calls += 1
				if ops.size() == op_count: snapshot_profile_counts.model_slot_noops += 1
			if updated:
				entry_live[id] = entries.size()
				if not map_object:
					var placed: Dictionary = _slots[id]
					if placed.moving_at != entries.size(): _shift_part(ops, id, placed, entries.size(), transform)
				entries.append([id, transform, _ray_mask(id), 255])
				if map_object: entry_names.append(part_name)
			if _profile_snapshot:
				parts_us += Time.get_ticks_usec() - parts_at
				snapshot_profile_counts.model_parts_accepted += 1
		if _profile_snapshot:
			snapshot_profile_us.model_parts += parts_us
			snapshot_profile_us.model_classification += Time.get_ticks_usec() - classify_at - parts_us
		if not map_object: continue
		var assembly_at := Time.get_ticks_usec() if _profile_snapshot else 0
		live.merge(entry_live)
		var prior: Array = _animated_reads.get(model_id, EMPTY_PARTS)
		var before: Array = _held_models.get(model_id, EMPTY_PARTS)
		if holdable:
			if _profile_snapshot: snapshot_profile_counts.model_state_rebuilds += 1
			var nodes := model.parts.values()
			if not before.is_empty() and before[5][2] == entries:
				# Read again in turn (or re-dressed in place): placed as it was.
				held_now[model_id] = [model.global_transform, model.sample_count, nodes, states, entry_live, before[5]]
				groups.append(before[5])
				held_key.append(model_id)
				held_key.append(before[5][1])
				if _profile_snapshot:
					snapshot_profile_us.model_assembly += Time.get_ticks_usec() - assembly_at
					snapshot_profile_counts.model_group_reuse += 1
				continue
			if _profile_snapshot: snapshot_profile_counts.model_group_new += 1
			_held_version += 1
			held_now[model_id] = [model.global_transform, model.sample_count, nodes, states, entry_live, [model_id, _held_version, entries]]
		# A held actor has no moving row on its first step. Match by ID
		# even if new equipment or a glow makes the actor ineligible for
		# grouping this frame.
		if not before.is_empty() and prior.is_empty():
			for previous: Array in before[5][2]:
				var index: int = entry_live.get(previous[0], -1)
				if index >= 0 and entries[index][1] != previous[1]: ops.append(["stir", previous[0]])
		# Read anew this frame (likely to change again): traced as moving.
		var start := instances.size()
		if not prior.is_empty() and (prior[5] != start or prior[1] != entry_names):
			_shift_actor(ops, prior, entries, 0, start)
		instances.append_array(entries)
		# Keep the row indices even for a rejected surface, but never reuse
		# an incomplete pose on the next snapshot.
		var serial := _snapshot_serial if entries.size() + omitted.size() == model.parts.size() else -1
		animated_now[model_id] = [serial, entry_names, entries, entry_live, omitted, start]
		if _profile_snapshot: snapshot_profile_us.model_assembly += Time.get_ticks_usec() - assembly_at
	_held_models = held_now
	_animated_reads = animated_now
	_previous_moving = instances
	_rest_bytes = null
	_morph_bytes.clear()
	if held_key != _held_key:
		_held_key = held_key
		_held_list += 1
	if _profile_snapshot:
		snapshot_profile_us.models = Time.get_ticks_usec() - stage_at
		_profile_model_stage = false
		# Residual includes filtering, loop/setup, profiler accounting and final
		# group-key work. Nested surface/slot timings must not be added again.
		snapshot_profile_us.model_outer = (
			snapshot_profile_us.models - snapshot_profile_us.model_held_validation
			- snapshot_profile_us.model_held_append - snapshot_profile_us.model_classification
			- snapshot_profile_us.model_parts - snapshot_profile_us.model_assembly)
		var diagnostic_at := Time.get_ticks_usec()
		var unique_morphs := {}
		for sample: Array in _profile_model_blends:
			# Preserve original weight, without approximate/quantized pose keys.
			var key := sample.slice(0, 4)
			if unique_morphs.has(key):
				snapshot_profile_counts.model_morph_duplicates += 1
				snapshot_profile_counts.model_morph_vertices_duplicate += sample[4]
			else:
				unique_morphs[key] = true
				snapshot_profile_counts.model_morph_vertices_unique += sample[4]
		snapshot_profile_counts.model_morph_requests = _profile_model_blends.size()
		snapshot_profile_counts.model_morph_unique = unique_morphs.size()
		_profile_model_blends.clear()
		snapshot_profile_us.model_morph_diagnostics = Time.get_ticks_usec() - diagnostic_at
		stage_at = Time.get_ticks_usec()
	# Everything live holds a slot, so equal counts mean nothing to free.
	if live.size() != _slots.size():
		var frees := []
		for id: int in _slots.keys():
			if not live.has(id):
				frees.append(["free", id])
				_forget_snapshot_slot(id)
				_retry_layers_pending = true
		# Retire this snapshot's departing geometry before admitting its new
		# meshes. The render queue can contain several snapshots and resets,
		# so this ordering belongs here, not in a global pass over that queue.
		frees.append_array(ops)
		ops = frees
	_collecting_layers = false
	if not _incoming_materials.is_empty(): _admit_layers(ops)
	# All surviving slots now describe the actual trace region. Repair
	# cached fallbacks only after stale holders have released their layers.
	if _retry_layers_pending: _retry_layers(ops)
	if _profile_snapshot:
		snapshot_profile_us.stale_slots = Time.get_ticks_usec() - stage_at
		stage_at = Time.get_ticks_usec()
	var sun_on := is_instance_valid(_sun) and _sun.is_visible_in_tree() and _sun.light_energy > 0.0 and not _sun.light_negative
	var sun := _sun.light_color.srgb_to_linear() * _sun.light_energy if sun_on else Color.BLACK
	var ambient := _env.ambient_light_color.srgb_to_linear() * _env.ambient_light_energy if _env != null else Color.BLACK
	var toward := _sun.global_transform.basis.z.normalized() if is_instance_valid(_sun) else Vector3.UP
	var gain := float(_env.get_meta(ELDayNight.LIGHT_GAIN, 1.0)) if _env != null else 1.0
	var arena_local := _arena.edge_world_to_local if _arena != null else Transform3D.IDENTITY
	var source_light := PackedVector3Array([Vector3(sun.r, sun.g, sun.b), Vector3(ambient.r, ambient.g, ambient.b), toward, Vector3.ONE * gain])
	var sky_strength := float(settings.values.get("sky_light", 1.0)) if settings != null else 1.0
	if sky_strength != _sky_strength_seen or lighting_changed(_light_seen, source_light): _effect.reset_history()
	_sky_strength_seen = sky_strength
	_light_seen = source_light
	var lights := _frame_light_records(_effect_lights(delta))
	if _profile_snapshot:
		snapshot_profile_us.lights = Time.get_ticks_usec() - stage_at
		stage_at = Time.get_ticks_usec()
	var map := _root is ELAdventureScene
	var edge := _arena.edge_parameters if _arena != null else Vector4.ZERO
	var sky_share := Look.sky_share(sky_strength, gain, map, edge.w > 0.5)
	var backdrop := _arena.backdrop_colour if _arena != null else Color.BLACK
	var lava := _map_lava_frame()
	# DLSS Ray Reconstruction: the light goes to it as traced, once it is trusted.
	var reconstruction := _ray_reconstruction()
	var unsmoothed := _ray_reconstruction_trusted(reconstruction)
	if _reconstruction != null:
		_reconstruction.requested = reconstruction
		_reconstruction.unsmoothed = unsmoothed
	var bounds: Vector2 = lava.get("bounds", Vector2.ZERO)
	var submission := {
		"statics": _static_entries,
		"static_version": _static_version,
		"groups": groups,
		"held_list": _held_list,
		"lights": lights,
		"track_lamp_colour": _track_lamp_colour,
		"sun_direction": Vector4(toward.x, toward.y, toward.z, SUN_RADIUS),
		"sun_color": Vector4(sun.r, sun.g, sun.b, 1.0 if sun_on else 0.0),
		# The last: the share of it past the last bounce.
		"ambient": Vector4(ambient.r, ambient.g, ambient.b, sky_share * 0.6),
		"tuning": Vector4(1.0, 0.0, 0.5, 0.0),
		"view_flags": (Effect.VIEW_LIGHT if lighting_view else 0) | (Effect.VIEW_MATCH if OS.get_cmdline_user_args().has("--path-tracing-debug") else 0) | (1 if unsmoothed else 0),
		# Effect light changes quickly: a shorter history keeps it from smearing.
		"history": 48 if lights.is_empty() else 12,
		"samples": 1, "filter_passes": 0 if unsmoothed else 3,
		"bounces": clampi(int(settings.values.get("light_bounces", 2)), 1, 4) if settings != null else 2,
		"user": [Vector4(backdrop.r, backdrop.g, backdrop.b, sky_share),
			Vector4(gain, _arena.light_limit if _arena != null else 1000.0,
				1.0 - smoothstep(0.10, 0.45, gain) if map and gain < 0.45 else 0.0, 1.5 * minf(sky_strength, 1.0) * gain),
			Vector4(bounds.x, bounds.y, 0.0, 0.0),
			lava.get("fog", Vector4.ZERO),
			edge,
			Vector4(arena_local.basis.x.x, arena_local.basis.y.x, arena_local.basis.z.x, arena_local.origin.x),
			Vector4(arena_local.basis.x.z, arena_local.basis.y.z, arena_local.basis.z.z, arena_local.origin.z)],
		"textures": [lava.get("texture"), lava.get("fog_from"), lava.get("fog_to")]}
	if not _tracked_lamps.is_empty(): submission.tracked_lamps = _tracked_lamps
	_effect.submit(ops, instances, submission)
	ray_reconstruction_report = _reconstruction.report() if _reconstruction != null else {}
	if _profile_snapshot:
		snapshot_profile_us.submit = Time.get_ticks_usec() - stage_at
		stage_at = Time.get_ticks_usec()
	_stats_clock -= delta
	if _stats_clock <= 0.0:
		_stats_clock = 2.0
		_update_limits()
	if _profile_snapshot:
		snapshot_profile_us.stats = Time.get_ticks_usec() - stage_at
		snapshot_profile_us.total = Time.get_ticks_usec() - measured_at
		snapshot_profile_counts.operations = ops.size()
		snapshot_profile_counts.instances = instances.size()
		snapshot_profile_counts.models = _models.size()
		snapshot_profile_counts.wind_batches = _wind_nodes.size()

## The terrain owns the cached authored lava mask. Hold its texture in the
## frame while the render thread borrows its RID; no per-frame pixel uploads.
## Fog remains a visibility boundary for both the surface and its radiance.
func _map_lava_frame() -> Dictionary:
	if not is_instance_valid(_root) or not _root is ELAdventureScene: return {}
	var terrain: ELAdventureTerrain = _root.terrain
	if not is_instance_valid(terrain) or terrain.lava_emission == null or terrain.lava_bounds.x <= 0.0 or terrain.lava_bounds.y <= 0.0: return {}
	var result := {"texture": terrain.lava_emission, "bounds": terrain.lava_bounds, "fog": Vector4.ZERO}
	var material := terrain.material
	if material != null and bool(material.get_shader_parameter("fog_enabled")):
		var from := material.get_shader_parameter("fog_from") as Texture2D
		var to := material.get_shader_parameter("fog_to") as Texture2D
		if from != null and to != null:
			var size: Vector2i = material.get_shader_parameter("fog_size")
			result.fog_from = from
			result.fog_to = to
			result.fog = Vector4(size.x, size.y, float(material.get_shader_parameter("fog_fade")), 1.0)
	return result

## A normal cycle moves too little per frame to discard accumulated rays.
## Preview jumps and scene-light flashes do: reusing the old illumination
## against the new raster denominator briefly overexposes the scene.
static func lighting_changed(previous: PackedVector3Array, current: PackedVector3Array) -> bool:
	if previous.size() != 4 or current.size() != 4: return true
	if previous[2].dot(current[2]) < 0.995: return true
	for i in [0, 1, 3]:
		if previous[i].distance_to(current[i]) > 0.15 * maxf(maxf(previous[i].length(), current[i].length()), 0.01): return true
	return false

static func _still_absent(model: ELModel, omitted: Array) -> bool:
	for key: String in omitted:
		var current: Variant = model.parts.get(key)
		if not is_instance_valid(current): return false
		var part := current as MeshInstance3D
		if part.mesh != null and part.is_visible_in_tree(): return false
	return true

## Whether a held map object still shows what was read: the same place and
## pose and, when `parts`, the same nodes, meshes, materials, visibility and
## local transforms. Equipment and scripted placement can change between poses.
func _still_held(model: ELModel, held: Array, parts: bool) -> bool:
	if held[1] != model.sample_count or held[0] != model.global_transform: return false
	if not parts: return true
	var nodes: Array = held[2]
	if nodes.size() != model.parts.size(): return false
	var states: Array = held[3]
	var k := 0
	for name: String in model.parts:
		var node: Variant = model.parts[name]
		if not is_instance_valid(node) or node != nodes[k / 4]: return false
		var part := node as MeshInstance3D
		if part.mesh != states[k] or part.material_override != states[k + 1] \
			or part.is_visible_in_tree() != states[k + 2] or part.transform != states[k + 3]: return false
		k += 4
	return true

## Reads the budget (limits_report) and, with --path-tracing-stats, prints it.
func _update_limits() -> void:
	var counts := _effect.limits()
	var report := {"vertices": {"used": int(counts.get("vertices", 0)), "capacity": Look.VERTICES},
		"corners": {"used": int(counts.get("corners", 0)), "capacity": Look.CORNERS},
		"objects": {"used": int(counts.get("slots", 0)), "capacity": Look.OBJECTS}}
	for name: String in ["rebuilds", "skipped", "skipped_total"]: report[name] = int(counts.get(name, 0))
	if counts.has("skipped_over_budget"): report.skipped_over_budget = counts.skipped_over_budget
	var held := _held_layers({}, LAYERS)
	var missing := {}
	var fallback_bindings := 0
	for id: int in _fallback_slots:
		var slot: Dictionary = _slots[id]
		fallback_bindings += _missing_layers(slot.look, slot.layers, missing)
	# Reusable layers still hold their texture until actually overwritten.
	var allocated := _next_layer if _free_layers.is_empty() else _layer_keys.size() - _layer_keys.count(null)
	report.layers = {"used": held.size(), "allocated": allocated, "capacity": LAYERS}
	if counts.has("layer_storage"): report.layers.gpu_storage = counts.layer_storage
	report.textures = _layer_counts.duplicate()
	# without_layer counts historical attempts/displacements. These two
	# report current live fallbacks, including repairs in this snapshot.
	report.textures.active_without_layer = missing.size()
	report.textures.active_fallback_bindings = fallback_bindings
	limits_report = report
	if not OS.get_cmdline_user_args().has("--path-tracing-stats"): return
	var line := "PTLIMITS"
	for name: String in ["vertices", "corners", "objects", "layers"]:
		var part: Dictionary = report[name]
		line += " %s=%d/%d" % [name, part.used, part.capacity]
	line += " rebuilds=%d skipped=%d textures=%d evicted=%d given_up=%d without_layer=%d" % [report.rebuilds, report.skipped,
		report.textures.textures, report.textures.evicted, report.textures.given_up, report.textures.without_layer]
	print(line)

## DLSS Ray Reconstruction replaces the tracer's own smoothing: chosen, with
## DLSS upscaling rendering on an engine that takes the guides, and the
## ordinary picture shown (not the light view or the debug view).
func _ray_reconstruction() -> bool:
	if _reconstruction == null: return false
	if settings == null or lighting_view or not bool(settings.values.get("ray_reconstruction", false)): return false
	if OS.get_cmdline_user_args().has("--path-tracing-debug"): return false
	return ELGraphicsSDK.ray_reconstruction_active(settings.values)

## Whether DLSS Ray Reconstruction is denoising the frames it is handed
## (`requested`: the guides go to it). The engine shows the internal-size
## picture itself where DLSS does not run a frame: while Streamline starts in
## the background, while NVIDIA's runtime first sets the feature up for a new
## game executable (seconds, after every update), for a context's first
## frames or after an error. Handed the unsmoothed single sample meant for the
## reconstruction, those frames showed a noisy, blocky trace. Until its
## evaluations count up frame after frame (RR_TRUST_FRAMES) the tracer keeps
## its own smoothing and sends the smoothed light with the guides, and goes
## back to it when the count stalls (RR_STALL_FRAMES). Without the count
## (an engine that does not report it) the reconstruction is trusted.
func _ray_reconstruction_trusted(requested: bool) -> bool:
	if not requested:
		_rr_trusted = false
		_rr_steady = 0
		_rr_stalled = 0
		return false
	var count: Variant = ELGraphicsSDK.status(ELGraphicsSDK.NVIDIA).get("rr_evaluations")
	if not (count is int or count is float): return true
	if int(count) > _rr_evaluations:
		_rr_steady += 1
		_rr_stalled = 0
	elif _rr_evaluations >= 0:
		_rr_stalled += 1
		_rr_steady = 0
	_rr_evaluations = int(count)
	if _rr_trusted and _rr_stalled >= RR_STALL_FRAMES: _rr_trusted = false
	elif not _rr_trusted and _rr_steady >= RR_TRUST_FRAMES: _rr_trusted = true
	return _rr_trusted

## Defines a slot for a node's mesh (and the morph pose it shows) when new or
## changed. False when the mesh has nothing to trace.
func _update_slot(ops: Array, id: int, mesh: Mesh, frame: int, look: Dictionary, next_frame := -1, weight := 0.0, wind: ShaderMaterial = null, transform := Transform3D.IDENTITY, wind_sample: Array = STILL_POSE) -> bool:
	var slot: Dictionary = _slots.get(id, EMPTY_SLOT)
	# A generic update must revalidate any tracked batch's phase-only path.
	if slot.has("wind_owner"): _invalidate_wind_owner(slot.wind_owner, id)
	var defined: bool = not slot.is_empty() and slot.mesh == mesh
	var changed: bool = not defined or slot.look != look
	var pose := Vector3(frame, next_frame, weight)
	# Rigid parts can move every frame while reusing all their slot data.
	# The caller still submits the transform. Leaving wind needs a deform op.
	if not changed and wind == null and slot.wind_pose.is_empty():
		if slot.pose == pose: return true
		# Animated figures already have their topology, material and no-wind
		# constants. Only the morph positions need to cross the render queue.
		if frame >= 0:
			var bytes := _pose_bytes(mesh, frame, next_frame, weight)
			slot.pose = pose
			if not bytes.is_empty():
				ops.append(["pose", id, bytes])
				if _profile_snapshot and _profile_model_stage: snapshot_profile_counts.model_pose_ops += 1
			return true
	var data := _arrays(mesh)
	if data.is_empty(): return false
	var vertices: PackedVector3Array = data.vertex
	var record := PackedByteArray()
	var arrival := false
	if changed:
		arrival = _stir_arrivals and slot.is_empty()
		if not slot.is_empty():
			_note_layer_release(slot.layers)
			_retry_layers_pending = true
		var material := _material(look, id)
		# Records of slots whose texture gave its layer up here, in order.
		ops.append_array(_layer_ops)
		_layer_ops.clear()
		record = material[0]
		if not defined: slot = {"moving_at": -1}
		slot.look = look
		slot.flags = material[1]
		slot.layers = material[2]
		slot.mesh = mesh
		_slots[id] = slot
	if wind != null and wind_sample.is_empty():
		wind_sample = [wind.get_shader_parameter("tree_phase"), wind.get_shader_parameter("tree_amount"), wind.get_meta(ELTreeWind.ROOT)]
	var wind_pose := [wind_sample[0], wind_sample[1], wind_sample[2], transform] if wind != null else STILL_POSE
	var previous_wind: Array = slot.get("wind_pose", STILL_POSE)
	var positions := PackedByteArray()
	var parameters := PackedByteArray()
	var posed: bool = slot.get("pose") != pose or previous_wind != wind_pose
	if posed:
		# Keep the unbent pose in the existing source buffer. Wind-only frames
		# change constants, not vertices; the deform hook (Look.DEFORM) applies
		# the same world-space bend before rebuilding this placement's BLAS.
		if slot.get("pose") != pose:
			positions = _pose_bytes(mesh, frame, next_frame, weight, vertices)
		var wind_at := Time.get_ticks_usec() if _profile_snapshot else 0
		parameters = slot.get("wind_parameters", NO_WIND)
		if wind == null:
			parameters = NO_WIND
		elif parameters.size() == 80 and wind_pose.size() == 4 and previous_wind.size() == 4 \
			and wind_pose[1] == previous_wind[1] and wind_pose[2] == previous_wind[2] and wind_pose[3] == previous_wind[3]:
			# Placements, roots and amplitude normally stay fixed. Preserve
			# their exact float32 prefix and change only this 30 Hz phase.
			# Explicit duplication keeps earlier queued snapshots immutable.
			if wind_pose[0] != previous_wind[0]:
				parameters = parameters.duplicate()
				var phase: Vector3 = wind_pose[0]
				parameters.encode_float(64, phase.x)
				parameters.encode_float(68, phase.y)
				parameters.encode_float(72, phase.z)
		else:
			parameters = _wind_parameters(wind, transform, wind_sample)
		if _profile_snapshot:
			snapshot_profile_us.wind_parameters += Time.get_ticks_usec() - wind_at
			if wind != null: snapshot_profile_counts.wind_vertices += vertices.size()
		slot.pose = pose
		slot.wind_pose = wind_pose
	if not defined:
		ops.append(["define", id, positions, vertices.size(), data.index_bytes, data.uv_bytes, wind != null or mesh.has_meta("morph_positions")])
		# A fresh blocker can shadow a resting receiver. Mark it before
		# the material so its flag rides the normal slot upload.
		if arrival and (slot.flags & SURFACE_SOFT_EMITTER) == 0: ops.append(["stir", id])
		if _profile_snapshot and _profile_model_stage: snapshot_profile_counts.model_define_ops += 1
	if not record.is_empty():
		ops.append(["material", id, record])
		if _profile_snapshot and _profile_model_stage: snapshot_profile_counts.model_material_ops += 1
	if defined and not positions.is_empty():
		ops.append(["pose", id, positions])
		if _profile_snapshot and _profile_model_stage: snapshot_profile_counts.model_pose_ops += 1
	# (a new slot stands still until told otherwise)
	if posed and parameters != slot.get("wind_parameters", NO_WIND): ops.append(["deform", id, parameters])
	if posed: slot.wind_parameters = parameters
	return true

func _pose_bytes(mesh: Mesh, frame: int, next_frame: int, weight: float, rest: Variant = null) -> PackedByteArray:
	var positions: PackedByteArray
	if frame >= 0:
		var blending := next_frame >= 0 and weight > 0.0
		var blend_at := Time.get_ticks_usec() if _profile_snapshot else 0
		# Figures playing the same clip can request identical morphs. Keep
		# only the first exact sample per mesh so independent animation clocks
		# cannot grow a list of weights, or inherit a nearby figure's pose.
		var first: Variant = _morph_bytes.get(mesh) if _rest_bytes != null else null
		var same_pair: bool = first != null and first[1] == frame and first[2] == next_frame
		if same_pair and first[0] == weight:
			positions = first[3]
		elif same_pair and blending and NATIVE:
			# Only retain packed input frames when a second weight actually
			# needs them. A shared pose or single figure needs no extra storage.
			if first.size() == 5:
				var frames: Array = first[4]
				first.append(frames[frame].to_byte_array())
				first.append(frames[next_frame].to_byte_array())
			positions = ClassDB.class_call_static(&"ELNativePathTrace", &"blend", first[5], first[6], weight)
			if _profile_snapshot: snapshot_profile_counts.morph_vertices += positions.size() / 12
		else:
			# Independent weights still use the same clip's source frames.
			var frames: Array = first[4] if first != null else mesh.get_meta("morph_positions")
			var source: PackedVector3Array = frames[frame]
			positions = blend_positions(source, frames[next_frame], weight) if blending else source.to_byte_array()
			if first == null and _rest_bytes != null: _morph_bytes[mesh] = [weight, frame, next_frame, positions, frames]
			if _profile_snapshot and blending: snapshot_profile_counts.morph_vertices += source.size()
		if _profile_snapshot and blending:
			snapshot_profile_us.morph_blend += Time.get_ticks_usec() - blend_at
			if _profile_model_stage:
				_profile_model_blends.append([mesh.get_instance_id(), frame, next_frame, weight, positions.size() / 12])
	elif _rest_bytes != null:
		# Copies of a model or tree share immutable rest geometry. Their
		# transforms, wind parameters and animated morphs remain independent.
		if not _rest_bytes.has(mesh): _rest_bytes[mesh] = rest.to_byte_array()
		positions = _rest_bytes[mesh]
	else: positions = rest.to_byte_array()
	if _profile_snapshot: snapshot_profile_counts.pose_bytes += positions.size()
	return positions

## Slots without wind share immutable defaults, including ordinary morphs.
const STILL_POSE := []
const EMPTY_PARTS := []
const EMPTY_SLOT := {}
static var NO_WIND := _wind_parameters(null, Transform3D.IDENTITY)

## The renderer already compares same-index moves. For shifted map actors
## use the previous read's name-independent indices, including equipment.
func _shift_actor(ops: Array, prior: Array, entries: Array, first: int, start: int) -> void:
	var indices: Dictionary = prior[3]
	var base: int = prior[5]
	for i in range(first, entries.size()):
		var entry: Array = entries[i]
		var index: int = indices.get(entry[0], -1)
		if index < 0 or index + base == start + i - first or entry[2] == Effect.RAY_GLOW: continue
		if entry[1] != _previous_moving[index + base][1]: ops.append(["stir", entry[0]])

## Arena parts have no grouped read. Each owns one unique moving slot.
func _shift_part(ops: Array, id: int, slot: Dictionary, at: int, transform: Transform3D) -> void:
	var before: int = slot.moving_at
	slot.moving_at = at
	if before < 0 or before >= _previous_moving.size(): return
	var row: Array = _previous_moving[before]
	if row[0] == id and row[1] != transform and row[2] != Effect.RAY_GLOW: ops.append(["stir", id])

## Which rays meet an object (Effect.RAY_*).
func _ray_mask(id: int) -> int:
	var flags: int = _slots[id].flags
	if (flags & SURFACE_SOFT_EMITTER) != 0: return Effect.RAY_GLOW
	if (flags & SURFACE_NO_SUN_SHADOW) != 0: return Effect.RAY_NO_SUN
	return Effect.RAY_GEOMETRY

## The compiled helpers (native/el_path_trace.c) where the library loads;
## the GDScript beside each call is the reference and the fallback.
static var NATIVE := ClassDB.class_exists(&"ELNativePathTrace")

## Two morph frames blended as Vector3.lerp does, as float32 xyz bytes.
static func blend_positions(from: PackedVector3Array, to: PackedVector3Array, weight: float) -> PackedByteArray:
	if NATIVE: return ClassDB.class_call_static(&"ELNativePathTrace", &"blend", from.to_byte_array(), to.to_byte_array(), weight)
	var result := from.duplicate()
	for i in result.size(): result[i] = result[i].lerp(to[i], weight)
	return result.to_byte_array()

## A slot's 80 bytes for Look.DEFORM: three model rows, world-space
## root/amount, phase/padding.
## A zero amount bypasses the matrix, including singular fog-hidden poses.
static func _wind_parameters(wind: ShaderMaterial, transform: Transform3D, sample: Array = []) -> PackedByteArray:
	if wind == null:
		var off := PackedByteArray()
		off.resize(80)
		return off
	var basis := transform.basis
	var origin := transform.origin
	var root: Vector3 = transform * (wind.get_meta(ELTreeWind.ROOT) as Vector3 if sample.is_empty() else sample[2] as Vector3)
	var phase: Vector3 = wind.get_shader_parameter("tree_phase") if sample.is_empty() else sample[0]
	var amount: float = wind.get_shader_parameter("tree_amount") if sample.is_empty() else sample[1]
	return PackedFloat32Array([
		basis.x.x, basis.y.x, basis.z.x, origin.x,
		basis.x.y, basis.y.y, basis.z.y, origin.y,
		basis.x.z, basis.y.z, basis.z.z, origin.z,
		root.x, root.y, root.z, amount,
		phase.x, phase.y, phase.z, 0.0]).to_byte_array()

## Wind-deformed instances need independent poses. Only the current trace
## region is expanded, at the same 30 Hz as raster wind; rest meshes and
## material records stay cached, and leaving the region releases the slots.
func _trace_wind_batches(ops: Array, instances: Array, live: Dictionary, groups: Variant = null, group_key: Variant = null) -> void:
	_wind_frame += 1
	var standalone := _rest_bytes == null
	if standalone: _rest_bytes = {}
	var cycle := []
	var active_groups := 0
	var membership_changed := false
	for node: MultiMeshInstance3D in _wind_nodes:
		var checks_at := Time.get_ticks_usec() if _profile_snapshot else 0
		if not is_instance_valid(node) or not node.is_visible_in_tree(): continue
		var multimesh := node.multimesh
		var node_id := node.get_instance_id()
		if multimesh == null or multimesh.mesh == null:
			# Region cuts revisit nodes between scans. Streaming can clear
			# either resource and refill it later at the same revision.
			_wind_placements.erase(node_id)
			continue
		var material := node.material_override as ShaderMaterial
		if material == null: continue
		var sample := _wind_sample(material)
		if not sample.moving: continue
		var visible_count := multimesh.visible_instance_count
		var count := multimesh.instance_count if visible_count < 0 else visible_count
		var ids: Array = _wind_ids.get(node_id, [])
		if not _wind_ids.has(node_id): _wind_ids[node_id] = ids
		while ids.size() < count:
			ids.append(_next_wind_id)
			_next_wind_id -= 1
		var revision: Variant = node.get_meta(ELAdventureScene.PLACEMENT_REVISION, false)
		var tracked: bool = not (revision is bool and not revision) or node.has_meta(ELAdventureScene.PLACEMENT_REVISION)
		if _profile_snapshot: snapshot_profile_us.wind_checks += Time.get_ticks_usec() - checks_at
		var placement_at := Time.get_ticks_usec() if _profile_snapshot else 0
		var held: WindBatch
		var shown: Array
		if tracked:
			held = _wind_batch_state(node, material, ids, count, node_id, multimesh, sample.root, revision)
			shown = held.shown
		else:
			_wind_placements.erase(node_id)
			shown = _wind_untracked_placements(node, material, ids, count)
		if _profile_snapshot: snapshot_profile_us.wind_placements += Time.get_ticks_usec() - placement_at
		if shown.is_empty(): continue
		var surface_at := Time.get_ticks_usec() if _profile_snapshot else 0
		var look := _wind_surface(node, material, sample)
		if _profile_snapshot:
			var elapsed := Time.get_ticks_usec() - surface_at
			snapshot_profile_us.surface += elapsed
			snapshot_profile_us.wind_classification += elapsed
			snapshot_profile_counts.surface += 1
		if look.is_empty(): continue
		var validate_at := Time.get_ticks_usec() if _profile_snapshot else 0
		if _profile_snapshot: snapshot_profile_counts.wind_active_batches += 1
		var same_appearance := false
		if held != null:
			same_appearance = sample.shared and held.appearance == sample and held.appearance_revision == sample.revision
			if not same_appearance and held.look == look and held.amount == sample.amount:
				same_appearance = true
				held.appearance = sample
				held.appearance_revision = sample.revision
		if held != null: held.material = material
		var cached := held != null and not held.group.is_empty() and held.epoch == _wind_epoch \
			and held.mesh == multimesh.mesh and same_appearance
		if _profile_snapshot: snapshot_profile_us.wind_validation += Time.get_ticks_usec() - validate_at
		if cached:
			if _profile_snapshot:
				snapshot_profile_counts.wind_cached_batches += 1
				snapshot_profile_counts.wind_fast_slots += held.ids.size()
			# The snapshot's groups re-pose a slice per frame (_refresh_wind).
			if groups == null and held.phase != sample.phase:
				_sway(ops, held, sample.phase)
				if _profile_snapshot:
					snapshot_profile_counts.wind_phase_ops += 1
					snapshot_profile_counts.wind_fast_poses += held.ids.size()
					snapshot_profile_counts.wind_vertices += held.vertices * held.ids.size()
		else:
			var admitted := []
			var ids_live := {}
			var member_ids := PackedInt64Array()
			for placed: Array in shown:
				var id: int = placed[0]
				var transform: Transform3D = placed[1]
				var slot_at := Time.get_ticks_usec() if _profile_snapshot else 0
				var updated := _update_slot(ops, id, multimesh.mesh, -1, look, -1, 0.0, material, transform, sample.values)
				if _profile_snapshot:
					snapshot_profile_us.update_slot += Time.get_ticks_usec() - slot_at
					snapshot_profile_counts.update_slot += 1
				if not updated: continue
				ids_live[id] = true
				var mask := _ray_mask(id)
				admitted.append(placed if placed[2] == mask else [id, transform, mask, placed[3]])
				member_ids.append(id)
				if held != null: _slots[id].wind_owner = node_id
			if held == null:
				live.merge(ids_live)
				instances.append_array(admitted)
				continue
			_held_version += 1
			if _profile_snapshot: snapshot_profile_counts.wind_group_builds += 1
			held.group = [node_id, _held_version, admitted]
			held.ids = member_ids
			held.live = ids_live
			held.phase = sample.phase
			held.epoch = _wind_epoch
			held.mesh = multimesh.mesh
			held.look = look
			held.amount = sample.amount
			held.vertices = _arrays(multimesh.mesh).get("vertex", PackedVector3Array()).size()
			held.appearance = sample
			held.appearance_revision = sample.revision
		var append_at := Time.get_ticks_usec() if _profile_snapshot else 0
		if groups == null:
			# Preserve generic callers' original interleaving with untracked rows.
			live.merge(held.live)
			instances.append_array(held.group[2])
		else:
			cycle.append(held)
			if active_groups == _wind_groups.size():
				_wind_groups.append(held.group)
				membership_changed = true
			elif _wind_groups[active_groups][1] != held.group[1]:
				_wind_groups[active_groups] = held.group
				membership_changed = true
			active_groups += 1
		if _profile_snapshot: snapshot_profile_us.wind_append += Time.get_ticks_usec() - append_at
	if standalone: _rest_bytes = null
	if groups != null:
		var append_at := Time.get_ticks_usec() if _profile_snapshot else 0
		if active_groups != _wind_groups.size():
			_wind_groups.resize(active_groups)
			membership_changed = true
		_wind_cycle = cycle
		_wind_cycle_vertices = 0
		for batch: WindBatch in cycle: _wind_cycle_vertices += batch.vertices * batch.ids.size()
		if membership_changed:
			if _profile_snapshot: snapshot_profile_counts["wind_aggregate_rebuilds"] = int(snapshot_profile_counts.get("wind_aggregate_rebuilds", 0)) + 1
			# Do not mutate arrays/dictionaries held by prior snapshot consumers.
			_wind_group_key = PackedInt64Array()
			_wind_group_live = {}
			for group: Array in _wind_groups:
				_wind_group_key.append(group[0])
				_wind_group_key.append(group[1])
				for placed: Array in group[2]: _wind_group_live[placed[0]] = true
		groups.append_array(_wind_groups)
		group_key.append_array(_wind_group_key)
		live.merge(_wind_group_live)
		if _profile_snapshot: snapshot_profile_us.wind_append += Time.get_ticks_usec() - append_at

## Re-poses the next held tree groups whose share of the sway budget is due:
## all of them once per WIND_REFRESH_SECONDS, a similar vertex count each frame.
func _refresh_wind(ops: Array, delta: float) -> void:
	if _wind_cycle.is_empty() or _wind_cycle_vertices <= 0: return
	_wind_budget = minf(_wind_budget + maxf(_wind_cycle_vertices * delta / WIND_REFRESH_SECONDS, WIND_FLOOR_VERTICES), float(_wind_cycle_vertices))
	var visited := 0
	while _wind_budget > 0.0 and visited < _wind_cycle.size():
		_wind_cursor %= _wind_cycle.size()
		var held: WindBatch = _wind_cycle[_wind_cursor]
		_wind_cursor += 1
		visited += 1
		_wind_budget -= held.vertices * held.ids.size()
		if held.group.is_empty() or not is_instance_valid(held.material): continue
		var phase: Variant = held.material.get_shader_parameter("tree_phase")
		if not phase is Vector3 or phase == held.phase: continue
		_sway(ops, held, phase)
		if _profile_snapshot:
			snapshot_profile_counts.wind_phase_ops += 1
			snapshot_profile_counts.wind_fast_poses += held.ids.size()
			snapshot_profile_counts.wind_vertices += held.vertices * held.ids.size()

## Re-poses a batch's trees in the wind as it blows at `phase`. The slot keeps
## what was sent, so that its next full check compares with the truth. (A
## copy: a queued snapshot still holds the last one.)
func _sway(ops: Array, held: WindBatch, phase: Vector3) -> void:
	held.phase = phase
	for id in held.ids:
		if not _slots.has(id): continue
		var slot: Dictionary = _slots[id]
		var pose: Array = slot.wind_pose
		if pose.is_empty(): continue
		var parameters: PackedByteArray = slot.wind_parameters.duplicate()
		parameters.encode_float(64, phase.x)
		parameters.encode_float(68, phase.y)
		parameters.encode_float(72, phase.z)
		slot.wind_parameters = parameters
		# Only the parameter bytes are queued. The pose belongs to this slot.
		pose[0] = phase
		ops.append(["deform", id, parameters])

## ShaderMaterial setters do not emit Resource.changed. Read each unique
## wrapper's current parameters on every snapshot, never on a change signal.
func _wind_sample(material: ShaderMaterial) -> WindSample:
	var sample: WindSample = _wind_samples.get(material)
	if sample == null:
		sample = WindSample.new()
		_wind_samples[material] = sample
	if sample.frame == _wind_frame: return sample
	if _profile_snapshot: snapshot_profile_counts["wind_unique_materials"] = int(snapshot_profile_counts.get("wind_unique_materials", 0)) + 1
	sample.frame = _wind_frame
	sample.moving = material.has_meta(ELTreeWind.BASE)
	if not sample.moving: return sample
	sample.root = material.get_meta(ELTreeWind.ROOT)
	return sample

## Sample a shared authored BaseMaterial once per current snapshot. Its
## ordinary and painted wrappers retain distinct flags. Node-dependent
## custom shader surfaces retain the original per-node classification.
func _wind_surface(node: MultiMeshInstance3D, material: ShaderMaterial, sample: WindSample) -> Dictionary:
	# Off-region batches need only their root for the region cut. Preserve
	# the original lazy phase/surface read for materials with no shown rows.
	if sample.values_frame != _wind_frame:
		sample.values_frame = _wind_frame
		sample.phase = material.get_shader_parameter("tree_phase")
		sample.amount = material.get_shader_parameter("tree_amount")
		sample.values[0] = sample.phase
		sample.values[1] = sample.amount
		sample.values[2] = sample.root
		var authored := material.get_meta(ELTreeWind.BASE) as Material
		sample.painted = authored != null and authored.has_meta("day_night_base")
		if sample.painted: authored = authored.get_meta("day_night_base")
		sample.authored = authored
		sample.shared = authored is BaseMaterial3D
	if not sample.shared: return _surface(node)
	if sample.look_frame == _wind_frame: return sample.look
	var looks := _wind_painted_looks if sample.painted else _wind_plain_looks
	var source: WindLook = looks.get(sample.authored)
	if source == null:
		source = WindLook.new()
		looks[sample.authored] = source
	if source.frame != _wind_frame:
		if _profile_snapshot: snapshot_profile_counts["wind_unique_sources"] = int(snapshot_profile_counts.get("wind_unique_sources", 0)) + 1
		source.frame = _wind_frame
		source.look = _surface(node)
	if sample.look != source.look or sample.look_amount != sample.amount:
		sample.revision += 1
		sample.look = source.look
		sample.look_amount = sample.amount
	sample.look_frame = _wind_frame
	return sample.look

func _invalidate_wind_owner(owner: int, id: int) -> void:
	var held: WindBatch = _wind_placements.get(owner)
	if held != null and held.live.has(id): held.group = []

func _forget_snapshot_slot(id: int) -> void:
	var slot: Dictionary = _slots.get(id, EMPTY_SLOT)
	if slot.has("wind_owner"): _invalidate_wind_owner(slot.wind_owner, id)
	if not slot.is_empty(): _note_layer_release(slot.layers)
	_fallback_slots.erase(id)
	_slots.erase(id)

func _clear_snapshot_slots() -> void:
	_slots.clear()
	_previous_moving = []
	_fallback_slots.clear()
	_wind_epoch += 1

func _wind_batch_placements(node: MultiMeshInstance3D, material: ShaderMaterial, ids: Array, count: int) -> Array:
	var id := node.get_instance_id()
	var revision: Variant = node.get_meta(ELAdventureScene.PLACEMENT_REVISION, false)
	if revision is bool and not revision and not node.has_meta(ELAdventureScene.PLACEMENT_REVISION):
		_wind_placements.erase(id)
		return _wind_untracked_placements(node, material, ids, count)
	return _wind_batch_state(node, material, ids, count, id, node.multimesh, material.get_meta(ELTreeWind.ROOT), revision).shown

func _wind_batch_state(node: MultiMeshInstance3D, material: ShaderMaterial, ids: Array, count: int, id: int, multimesh: MultiMesh, root: Vector3, revision: Variant) -> WindBatch:
	var held: WindBatch = _wind_placements.get(id)
	if held == null:
		held = WindBatch.new()
		_wind_placements[id] = held
	var transform := node.global_transform
	var colours := multimesh.use_colors
	if not held.initialized or held.multimesh != multimesh or held.transform != transform or held.count != count \
		or held.colours != colours or held.root != root or typeof(held.revision) != typeof(revision) or held.revision != revision:
		var data := _read_wind_batch(node, material, ids, count)
		held.initialized = true
		held.multimesh = multimesh
		held.transform = transform
		held.count = count
		held.colours = colours
		held.root = root
		held.revision = revision
		held.rows = data.rows
		held.roots = data.roots
		held.region_known = false
		held.group = []
	if not held.region_known or held.region != _region:
		var shown := []
		for i in held.rows.size():
			if not _region.has_area() or _region.has_point(held.roots[i]): shown.append(held.rows[i])
		if held.shown != shown: held.group = []
		held.region_known = true
		held.region = _region
		held.shown = shown
	return held

func _wind_untracked_placements(node: MultiMeshInstance3D, material: ShaderMaterial, ids: Array, count: int) -> Array:
	var data := _read_wind_batch(node, material, ids, count)
	var shown := []
	for i in data.rows.size():
		if not _region.has_area() or _region.has_point(data.roots[i]): shown.append(data.rows[i])
	return shown

func _read_wind_batch(node: MultiMeshInstance3D, material: ShaderMaterial, ids: Array, count: int) -> Dictionary:
	var rows := []
	var roots := PackedVector2Array()
	var multimesh := node.multimesh
	var origin: Vector3 = material.get_meta(ELTreeWind.ROOT)
	for i in count:
		var transform := node.global_transform * multimesh.get_instance_transform(i)
		if absf(transform.basis.determinant()) <= 0.000001: continue
		var root: Vector3 = transform * origin
		rows.append([ids[i], transform, Effect.RAY_GEOMETRY, roundi(multimesh.get_instance_color(i).r * 255.0) if multimesh.use_colors else 255])
		roots.append(Vector2(root.x, root.z))
	return {"rows": rows, "roots": roots}

func _prune_wind_batches() -> void:
	var present := {}
	var materials := {}
	var sources := {}
	for node: MultiMeshInstance3D in _wind_nodes:
		if not is_instance_valid(node): continue
		present[node.get_instance_id()] = true
		var material := node.material_override as ShaderMaterial
		if material == null: continue
		if materials.has(material): continue
		materials[material] = true
		var authored := ELTreeWind.base(material)
		if authored != null and authored.has_meta("day_night_base"): authored = authored.get_meta("day_night_base")
		if authored != null: sources[authored] = true
	for id: int in _wind_ids.keys():
		if not present.has(id): _wind_ids.erase(id)
	for id: int in _wind_placements.keys():
		if not present.has(id): _wind_placements.erase(id)
	for material: Material in _wind_samples.keys():
		if not materials.has(material): _wind_samples.erase(material)
	for source: Material in _wind_plain_looks.keys():
		if not sources.has(source): _wind_plain_looks.erase(source)
	for source: Material in _wind_painted_looks.keys():
		if not sources.has(source): _wind_painted_looks.erase(source)

## A surface's material record, its flags (with SURFACE_ALPHA where its
## texture's alpha cuts) and the two layers it samples: [record, flags, layers].
## A texture left without a layer (the array is full) is traced in its
## average colour and keeps its alpha classification, though without texels
## to test its cut is traced solid (cutouts take layers first, see _layer).
## Supply the slot ID for committed bindings, omit it for standalone records.
func _material(look: Dictionary, slot_id: Variant = null) -> Array:
	var flags: int = look.get("flags", 0)
	var texture: Texture2D = look.texture
	var albedo := _layer(texture, look.get("solid", false))
	var cutoff: float = look.get("cutoff", 0.0)
	if cutoff > 1.0 or (cutoff > 0.0 and albedo[1]) or (flags & SURFACE_SOFT_EMITTER) != 0:
		flags |= SURFACE_ALPHA
	# Metal has no emission: that layer carries where its texels are metal.
	var second_texture: Texture2D = look.get("emission_texture") if (flags & SURFACE_EMISSION) != 0 else look.get("metal_texture")
	var second := _layer(second_texture, false, (flags & SURFACE_EMISSION) != 0)
	if albedo[0] == PENDING_LAYER or second[0] == PENDING_LAYER:
		# The ray mask uses the authored flags. No partial material record
		# crosses the render queue, even for an albedo + emission pair.
		_incoming_materials[slot_id] = _profile_model_stage
		return [PackedByteArray(), flags, [albedo[0], second[0]]]
	if slot_id != null:
		if (albedo[0] < 0 and texture != null) or (second[0] < 0 and second_texture != null):
			_fallback_slots[slot_id] = true
		else:
			_fallback_slots.erase(slot_id)
	# Only these two colours change on fallback. Keep the cached look intact
	# without copying its entire dictionary for each material update.
	var tint: Color = look.get("tint", Color.WHITE)
	var emission: Color = look.get("emission", Color.BLACK)
	if albedo[0] < 0 and texture != null:
		var average := _average(texture, look.get("solid", false))
		tint = Color(tint.r * average.r, tint.g * average.g, tint.b * average.b, tint.a)
		# Metal judged from texel colours has none to judge: diffuse instead.
		if (flags & SURFACE_METAL) != 0 and second[0] < 0: flags &= ~SURFACE_METAL
	if second[0] < 0 and second_texture != null and (flags & SURFACE_EMISSION) != 0:
		var average := _average(second_texture, false)
		if (flags & SURFACE_EMISSION_MULTIPLY) != 0:
			emission = Color(emission.r * average.r, emission.g * average.g, emission.b * average.b)
			flags &= ~SURFACE_EMISSION_MULTIPLY
		else:
			emission = Color(emission.r + average.r, emission.g + average.g, emission.b + average.b)
	return [_material_record(look, albedo[0], second[0], flags, tint, emission), flags, [albedo[0], second[0]]]

static func _material_record(look: Dictionary, layer: int, emission_layer: int, flags: int, tint: Color, emission: Color) -> PackedByteArray:
	var uv: Vector4 = look.get("uv", Vector4(1, 1, 0, 0))
	# The render thread fills the first corner. The remaining fields match Slot
	# in the addon's shaders, with all vectors aligned to 16 bytes.
	var record := PackedByteArray()
	record.resize(80)
	record.encode_s32(0, 0)
	record.encode_s32(4, layer)
	record.encode_s32(8, _shader_flags(flags))
	record.encode_s32(12, emission_layer)
	record.encode_float(16, tint.r)
	record.encode_float(20, tint.g)
	record.encode_float(24, tint.b)
	record.encode_float(28, look.get("opacity", look.get("cutoff", 0.0)))
	record.encode_float(32, emission.r)
	record.encode_float(36, emission.g)
	record.encode_float(40, emission.b)
	record.encode_float(44, look.get("emission_energy", 0.0))
	record.encode_float(48, uv.x)
	record.encode_float(52, uv.y)
	record.encode_float(56, uv.z)
	record.encode_float(60, uv.w)
	record.encode_s32(64, -1)
	record.encode_s32(68, -1)
	record.encode_s32(72, flags)
	record.encode_s32(76, 0)
	return record

## What the addon has to know of a surface's flags. (A soft emitter lets rays
## through by chance, as its opacity says.)
static func _shader_flags(flags: int) -> int:
	var soft := (flags & (SURFACE_SOFT_EMITTER | SURFACE_SOFT_CUTOUT)) == SURFACE_SOFT_EMITTER
	var result := Effect.SURFACE_THIN if soft else 0
	if (flags & SURFACE_ALPHA) != 0 and not soft: result |= Effect.SURFACE_ALPHA
	if (flags & SURFACE_EMISSION) != 0: result |= Effect.SURFACE_EMISSION
	if (flags & SURFACE_EMISSION_MULTIPLY) != 0: result |= Effect.SURFACE_EMISSION_MULTIPLY
	if (flags & SURFACE_CLAMP_UV) != 0: result |= Effect.SURFACE_CLAMP_UV
	if (flags & SURFACE_PRIMARY_CULL_BACK) != 0: result |= Effect.SURFACE_PRIMARY_CULL_BACK
	return result

## Unmoving scenery (instanced map objects, the map's ground): its placements
## are gathered on each scan and sent only when they change.
func _scan_statics(ops: Array) -> void:
	var ground := []
	var objects := []
	var scanned := {}
	for node: GeometryInstance3D in _static_nodes:
		var id := node.get_instance_id()
		var mesh: Mesh = node.multimesh.mesh if node is MultiMeshInstance3D else (node as MeshInstance3D).mesh
		if mesh == null: continue
		var cached: Array = _static_cache.get(id, [])
		var count := 1
		var fog_colours := false
		# Instances change in place too: map objects hidden under the fog are
		# shown by their instance transforms, which the count does not see.
		var placement := 0
		var batch_id := 0
		if node is MultiMeshInstance3D:
			var multimesh: MultiMesh = node.multimesh
			batch_id = multimesh.get_instance_id()
			count = multimesh.instance_count if multimesh.visible_instance_count < 0 else multimesh.visible_instance_count
			var wrapped := ELTreeWind.base(node.material_override)
			var material := ELAdventureBakedLight.base(wrapped) as BaseMaterial3D
			# Painted map shaders multiply COLOR directly. Read that wrapper
			# contract without mutating its shared original material flags.
			var painted_colours := wrapped != null and wrapped.has_meta(ELAdventureBakedLight.BASE)
			fog_colours = node.get_parent() is ELAdventureScene and multimesh.use_colors and (painted_colours or (material != null and material.vertex_color_use_as_albedo))
			# The map records updates as they are written. Static batches need
			# no render-server buffer readback just to check whether they moved.
			if node.has_meta(ELAdventureScene.PLACEMENT_REVISION):
				placement = int(node.get_meta(ELAdventureScene.PLACEMENT_REVISION)) * 2 + int(fog_colours)
			else: placement = hash([multimesh.buffer, fog_colours])
		# A replacement MultiMesh can start at the same revision and count.
		if cached.is_empty() or cached[0] != node.global_transform or cached[1] != count or cached[3] != placement or cached[4] != batch_id:
			var placed := []
			if node is MultiMeshInstance3D:
				var multimesh: MultiMesh = node.multimesh
				for i in count:
					var transform := multimesh.get_instance_transform(i)
					# The adventure map hides undiscovered objects with zero scale.
					if transform.basis == Basis.from_scale(Vector3.ZERO): continue
					placed.append([id, node.global_transform * transform, Effect.RAY_GEOMETRY, roundi(multimesh.get_instance_color(i).r * 255.0) if fog_colours else 255])
			else:
				placed.append([id, node.global_transform, Effect.RAY_GEOMETRY, 255])
			cached = [node.global_transform, count, placed, placement, batch_id]
		scanned[id] = cached
		if node is MultiMeshInstance3D and node.get_parent() is ELAdventureScene: objects.append_array(cached[2])
		else: ground.append_array(cached[2])
	# Release retired batches without mutating previously submitted rows.
	_static_cache = scanned
	_static_ground = ground
	_static_objects = objects
	_cut_statics(ops, true)

## The scanned placements within the trace region, sent when they change.
func _cut_statics(ops: Array, refresh := false) -> void:
	var entries := _static_ground.duplicate()
	if not _region.has_area(): entries.append_array(_static_objects)
	else:
		for row: Array in _static_objects:
			var at: Vector3 = (row[1] as Transform3D).origin
			if _region.has_point(Vector2(at.x, at.z)): entries.append(row)
	var wanted := {}
	var last_id := 0
	for row: Array in entries:
		if row[0] == last_id: continue
		last_id = row[0]
		wanted[last_id] = true
	var live := {}
	var masks := {}
	for node: GeometryInstance3D in _static_nodes:
		if not is_instance_valid(node) or not node.is_visible_in_tree(): continue
		var id := node.get_instance_id()
		if not wanted.has(id): continue
		if not refresh and node is MultiMeshInstance3D:
			# A camera cut between scans must not bind stale placements to
			# a newly streamed batch, or dereference a cleared MultiMesh.
			var batch: MultiMesh = node.multimesh
			if batch == null or batch.mesh == null or batch.get_instance_id() != _static_cache[id][4]: continue
		# A region cut admits only newly seen batches. The normal scan still
		# refreshes in-place material edits, without allocating map-wide art.
		if refresh or not _slots.has(id):
			var look := _surface(node)
			var mesh: Mesh = node.multimesh.mesh if node is MultiMeshInstance3D else (node as MeshInstance3D).mesh
			if look.is_empty() or mesh == null or not _update_slot(ops, id, mesh, -1, look): continue
		live[id] = true
		var mask := _ray_mask(id)
		if mask != Effect.RAY_GEOMETRY: masks[id] = mask
	_static_live = live
	# All cached rows use RAY_GEOMETRY. Most cuts therefore need no more
	# work. Compact exceptions in the new list, never editing shared rows.
	if live.size() != wanted.size() or not masks.is_empty():
		var kept := 0
		for i in entries.size():
			var row: Array = entries[i]
			var id: int = row[0]
			if not live.has(id): continue
			if masks.has(id): entries[kept] = [id, row[1], masks[id], row[3]]
			elif kept != i: entries[kept] = row
			kept += 1
		entries.resize(kept)
	if entries != _static_entries:
		_static_entries = entries
		_static_version += 1

## The adventure map's trace region: where the view's corners and centre meet
## the ground, grown by TRACE_MARGIN and snapped out to TRACE_STEP. Empty in
## battles, which trace everything.
func _trace_region() -> Rect2:
	if is_instance_valid(_arena) or not _root is ELAdventureScene or not is_instance_valid(_camera): return Rect2()
	var size := _camera.get_viewport().get_visible_rect().size
	var low := Vector2(INF, INF)
	var high := Vector2(-INF, -INF)
	for corner: Vector2 in [Vector2.ZERO, Vector2(size.x, 0), Vector2(0, size.y), size, size * 0.5]:
		var origin := _camera.project_ray_origin(corner)
		var direction := _camera.project_ray_normal(corner)
		var reach := TRACE_FAR
		if direction.y < -0.0001: reach = minf(reach, -origin.y / direction.y)
		var at := origin + direction * maxf(reach, 0.0)
		low = Vector2(minf(low.x, at.x), minf(low.y, at.z))
		high = Vector2(maxf(high.x, at.x), maxf(high.y, at.z))
	var margin := Vector2.ONE * TRACE_MARGIN
	var sunward := Vector2.ZERO
	if is_instance_valid(_sun) and _sun.is_inside_tree():
		var sun := _sun.global_transform.basis.z.normalized()
		sunward = (Vector2(sun.x, sun.z) * TRACE_HEIGHT / maxf(sun.y, 0.05)).limit_length(TRACE_SHADOW)
	low -= margin.max(-sunward)
	high += margin.max(sunward)
	low = (low / TRACE_STEP).floor() * TRACE_STEP
	high = (high / TRACE_STEP).ceil() * TRACE_STEP
	return Rect2(low, high - low)

func _effect_check(delta: float) -> void:
	if not is_instance_valid(_effects) or not is_instance_valid(_root) or not is_instance_valid(_camera): return
	var heroes: Array[ELModel] = []
	for child in _root.get_children():
		if child is ELModel and child.has_meta("voice"): heroes.append(child)
	if heroes.size() < 2: return
	# A fixed side view of both heroes, after the battle camera has moved.
	var from := heroes[0].global_position
	var to := heroes[1].global_position
	var middle := (from + to) * 0.5
	var span := from.distance_to(to)
	_camera.global_position = middle + (to - from).normalized().cross(Vector3.UP) * span * 0.9 + Vector3(0, span * 0.45, 0)
	_camera.look_at(middle)
	_camera.fov = 55.0
	_fx_clock -= delta
	if _fx_shot_at > 0.0:
		_fx_shot_at -= delta
		if _fx_shot_at <= 0.0:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(_fx_shot)
			get_tree().quit()
	if _fx_clock > 0.0: return
	_fx_clock = 3.0
	_fx_plays += 1
	var played := _effects.play(_fx_name, {"Start": [heroes[0]], "Caster": [heroes[0]], "Source": [heroes[0]], "Target": [heroes[1]], "Finish": [heroes[1]]})
	print("Effect check: %s parts=%d" % [_fx_name, played])
	if _fx_plays == 2 and not _fx_shot.is_empty(): _fx_shot_at = _fx_delay

## Development measurement (--path-tracing-bench): alternates raster and
## traced windows in the current scene and prints GPU and CPU frame costs.
func _benchmark(window_size: String) -> void:
	_benchmarking = true
	if window_size.contains("x"):
		get_window().mode = Window.MODE_WINDOWED
		get_window().size = Vector2i(int(window_size.get_slice("x", 0)), int(window_size.get_slice("x", 1)))
	var viewport := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport, true)
	var rd := RenderingServer.get_rendering_device()
	await get_tree().create_timer(15.0).timeout
	var totals := {false: [], true: []}
	for round in 6:
		enabled = round % 2 == 1
		if enabled: _activate()
		else: _deactivate()
		for i in 60: await get_tree().process_frame
		var gpu := 0.0; var cpu := 0.0; var trace := 0.0; var snap := 0.0; var traced := 0
		for i in 120:
			await RenderingServer.frame_post_draw
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(viewport)
			cpu += RenderingServer.viewport_get_measured_render_time_cpu(viewport)
			snap += _snapshot_us / 1000.0 if enabled else 0.0
			var begin := -1
			for t in rd.get_captured_timestamps_count():
				var label := rd.get_captured_timestamp_name(t)
				if label == "PT begin": begin = rd.get_captured_timestamp_gpu_time(t)
				elif label == "PT end" and begin >= 0:
					trace += (rd.get_captured_timestamp_gpu_time(t) - begin) / 1000000.0
					traced += 1
		totals[enabled].append([gpu / 120.0, cpu / 120.0, trace / maxf(traced, 1), snap / 120.0])
	var size := Vector2(_effect._size)
	for on: bool in [false, true]:
		var rows: Array = totals[on]
		var mean := [0.0, 0.0, 0.0, 0.0]
		for row: Array in rows:
			for k in 4: mean[k] += row[k] / rows.size()
		print("PTBENCH %dx%d %s gpu_frame_ms=%.3f render_cpu_ms=%.3f trace_gpu_ms=%.3f snapshot_cpu_ms=%.3f slots=%d instances=%d" % [
			size.x, size.y, "on " if on else "off", mean[0], mean[1], mean[2], mean[3], _slots.size(), _static_entries.size()])
	get_tree().quit()

func _authored_lamps() -> Array:
	var part_at := Time.get_ticks_usec() if _profile_snapshot else 0
	var authored := []
	var previous_lamps := _raster_lamps.size()
	if is_instance_valid(_effects):
		for item: Dictionary in _effects.lights:
			if item.active: _authored_lamp(item.node, authored)
	var frustum: Array[Plane] = []
	if is_instance_valid(_camera): frustum = _camera.get_frustum()
	for source: ELAdventureEffects in _adventure_effects:
		if not is_instance_valid(source): continue
		for item: Dictionary in source._spec_lights.values(): _authored_lamp(item.node, authored, frustum, true)
		for omni: OmniLight3D in source.lights.values(): _authored_lamp(omni, authored, frustum)
	if is_instance_valid(_arena):
		for omni: OmniLight3D in _arena._window_lamps: _authored_lamp(omni, authored, frustum)
	if is_instance_valid(_root) and _root is ELAdventureScene:
		for omni: OmniLight3D in _root.object_lights.lamps: _authored_lamp(omni, authored, frustum)
	if previous_lamps > 0 and _raster_lamps.size() > previous_lamps:
		# Scripted lights can be created/freed repeatedly without leaving PT.
		# Check the old restoration list once per batch, not once per new lamp.
		var kept := 0
		for i in _raster_lamps.size():
			if i < previous_lamps and not is_instance_valid(_raster_lamps[i]): continue
			if kept != i: _raster_lamps[kept] = _raster_lamps[i]
			kept += 1
		if kept != _raster_lamps.size(): _raster_lamps.resize(kept)
	if _profile_snapshot:
		snapshot_profile_us.lights_authored = Time.get_ticks_usec() - part_at
		snapshot_profile_counts.lights_authored = authored.size()
	# Large maps may contain more authored lamps than the ray budget. Keep
	# those nearest the camera, and never write past the fixed light buffer.
	if authored.size() > LIGHT_LIMIT:
		var eye := _camera.global_position if is_instance_valid(_camera) else Vector3.ZERO
		authored = _rank_lights(authored, LIGHT_LIMIT, true, eye)
	return authored

## The effects' light: each glowing particle system as one soft source, and
## the effects' own point lights. Only transparent additive models keep their
## raster light while the opaque pass traces it. Returns packed place/colour pairs.
func _effect_lights(delta := 0.0) -> PackedFloat32Array:
	var authored := _authored_lamps()
	var glow_limit := LIGHT_LIMIT - authored.size()
	var found := []
	var figure := []
	var part_at := Time.get_ticks_usec() if _profile_snapshot else 0
	var glows := _effects.glow_sources(ELCombatEffects.TRACED_SPELL_GLOW, false) if is_instance_valid(_effects) else []
	# One effect splits into patches; close ones are one source of light, as
	# the raster lamps already see them. Fewer, stronger lights make the one
	# shadow ray a pixel spends on them land on the light that matters.
	glows = ELGlowLights.merged(glows, SPELL_MERGE)
	if _profile_snapshot: snapshot_profile_us.lights_battle = Time.get_ticks_usec() - part_at
	var spells := []
	var glow_count := glows.size()
	if not glows.is_empty(): _shape_glows(glows, found, figure, spells, true)
	# The map's glows light as lamps do, where they are (no battle ground to
	# hang them over).
	var merged_now := {}
	var fixed_count := 0
	_map_glow_age += delta
	var refresh := _map_glow_age >= MAP_GLOW_SECONDS or delta <= 0.0
	if refresh: _map_glow_age = 0.0
	for source: ELAdventureEffects in _adventure_effects:
		if not is_instance_valid(source): continue
		var raw_at := Time.get_ticks_usec() if _profile_snapshot else 0
		# Stationary map patches have no fade history. Drop their cache
		# while the budget is full so the first available frame reads them
		# afresh. Carried lights must keep settling even when not submitted.
		if glow_limit > 0:
			var merged: Variant = _merged_glows.get(source)
			if refresh or merged == null:
				# Objects only supply ordinary map lamps. Their extent, colour
				# and reach stay fixed for the same interval as their positions.
				merged = []
				_shape_glows(ELGlowLights.merged(source.glow_sources(false, true)), merged, figure, spells, false)
			merged_now[source] = merged
			found.append_array(merged)
			fixed_count += merged.size()
			glow_count += merged.size()
		var carried_at := Time.get_ticks_usec() if _profile_snapshot else 0
		var carried := source.glow_sources(true)
		if _profile_snapshot:
			snapshot_profile_us.lights_carried = int(snapshot_profile_us.get("lights_carried", 0)) + Time.get_ticks_usec() - carried_at
			snapshot_profile_counts.lights_carried = carried.size()
		if not carried.is_empty():
			var moving := ELGlowLights.merged(carried)
			_shape_glows(moving, found, figure, spells, false)
			glow_count += moving.size()
		if _profile_snapshot:
			snapshot_profile_us.lights_map_sources = int(snapshot_profile_us.get("lights_map_sources", 0)) + Time.get_ticks_usec() - raw_at
			snapshot_profile_counts.lights_map_effects = source.effects.size()
	# Collection order decides equal-brightness ties across providers.
	if _fixed_budget >= 0 and (refresh or _fixed_budget != glow_limit or merged_now.keys() != _merged_glows.keys()):
		_fixed_budget = -1
	_merged_glows = merged_now
	if _profile_snapshot:
		snapshot_profile_us.lights_glow = Time.get_ticks_usec() - part_at
		part_at = Time.get_ticks_usec()
	found.append_array(_steady_lights(spells, _spell_lights, delta, SPELL_SETTLING, SPELL_FADE))
	found.append_array(_steady_figure_lights(figure, delta))
	if _profile_snapshot:
		snapshot_profile_us.lights_shape = Time.get_ticks_usec() - part_at
		snapshot_profile_counts.lights_glows = glow_count
	# Preserve authored light keys before filling the budget with inferred glow.
	if fixed_count > 0 and found.size() == fixed_count:
		if _fixed_budget != glow_limit:
			if fixed_count > glow_limit: found = _rank_lights(found, glow_limit, false)
			_fixed_pairs = _pack_light_pairs(found)
			_fixed_budget = glow_limit
		# Packed arrays are shared by reference. Never append to the cache.
		return _pack_light_pairs(authored, _fixed_pairs.duplicate())
	if glow_limit == 0:
		# Held lights still settle above so they can return without a jump.
		# There are no glow records to rank or upload this frame.
		found.clear()
	elif found.size() > glow_limit:
		found = _rank_lights(found, glow_limit, false)
	found.append_array(authored)
	return _pack_light_pairs(found)

static func _pack_light_pairs(found: Array, data := PackedFloat32Array()) -> PackedFloat32Array:
	var offset := data.size()
	data.resize(offset + found.size() * 8)
	for light: Array in found:
		var p: Vector3 = light[0]
		var c: Vector3 = light[2]
		data[offset] = p.x
		data[offset + 1] = p.y
		data[offset + 2] = p.z
		data[offset + 3] = light[1]
		data[offset + 4] = c.x
		data[offset + 5] = c.y
		data[offset + 6] = c.z
		data[offset + 7] = light[3]
		offset += 8
	return data

static func _shape_glows(glows: Array, found: Array, figure: Array, spells: Array, battle: bool) -> void:
	for glow: Array in glows:
		var colour: Vector3 = glow[2] * GLOW_STRENGTH
		var peak := maxf(colour.x, maxf(colour.y, colour.z))
		var steady: bool = glow.size() > 3 and glow[3]
		var kind := int(glow[4]) if glow.size() > 4 else 0
		var extent := clampf(glow[1], 0.1, 3.0)
		var fire: bool = not steady and kind == 0 and glow.size() > 5 and glow[5]
		if not steady and kind == 0 and battle:
			# A spell is a light where its glow is, falling off with the
			# distance squared, as a lamp or a torch held beside a figure is:
			# far brighter than daylight next to it, so it outshines the sun's
			# shadows there and throws the figures' own shadows away from it,
			# and fainter a few metres off. It gives its glow's colour (up to
			# SPELL_LIGHT_LIMIT) at SPELL_LAMP_REFERENCE in the ray program,
			# with its raster lamp's reach. Hung over
			# the battle ground as the raster lamp is and falling off as gently,
			# it lit the ground metres away as much as beside it and put each
			# figure's shadow under its feet, so neither showed. Lit at several
			# times daylight with no roll-off, a spell flooded the snow it stood
			# on; the composite now rolls added light off by the surface's own
			# brightness (shouldered). The ray program reads a spell's light
			# from a negative extent; a spell's fire keeps a negative reach,
			# which only marks it as light that moves on (EFFECT_CHANGE).
			var lamp := colour * minf(1.0, (SPELL_FIRE_LIGHT_LIMIT if fire else SPELL_LIGHT_LIMIT) / maxf(peak, 1e-4))
			var lamp_reach := ELGlowLights.SPELL_REACH + extent * 3.0
			var at: Vector3 = glow[0]
			spells.append([at, -extent, lamp, -lamp_reach if fire else lamp_reach])
			continue
		if peak > GLOW_LIMIT: colour *= GLOW_LIMIT / peak
		var reach := (ARENA_GLOW_REACH if steady else GLOW_REACH) + extent * 3.0
		# A figure's own glow (a Kinet hero's blade and wings) lights at the
		# raster lamps' share and reach: at a spell's strength it lifted the
		# snow of the Kinet arenas into a white haze around the hero.
		if kind > 0:
			# The same energy as the figure's raster lamp (ELGlowLights): its
			# share of a spell's lamp, never more than a spell of its colour.
			var weapon := kind == 1
			var energy := (ELGlowLights.SPELL_ENERGY_LIMIT if weapon else ELGlowLights.ENERGY_LIMIT) * (1.0 - exp(-maxf(peak, 0.0) * ELGlowLights.ENERGY_RISE))
			colour = glow[2] / maxf(peak, 1e-4) * energy * ELGlowLights.figure_share(kind)
			reach *= ELGlowLights.figure_reach(kind)
			figure.append([glow[0], extent, colour, reach])
			continue
		found.append([glow[0], extent, colour, reach])

## Compute each distance or brightness once. Native vector sorting orders
## ties by the collection index so equally ranked lights keep their order.
static func _rank_lights(lights: Array, limit: int, nearest: bool, eye := Vector3.ZERO) -> Array:
	var order := PackedVector2Array()
	order.resize(lights.size())
	for i in lights.size():
		var light: Array = lights[i]
		var key := (light[0] as Vector3).distance_squared_to(eye) if nearest else -(light[2] as Vector3).length_squared()
		order[i] = Vector2(key, i)
	order.sort()
	var selected := []
	for i in limit: selected.append(lights[int(order[i].y)])
	return selected

## The native map lamps also light the ground through a raster overlay.
## During PT both raster contributions are suppressed: these actual sources
## illuminate the traced ground and figures independently of time of day.
## A map node's lamp (`node`) lights the figures round it as its raster lamp
## does, evenly through its reach; the terrain itself still adds it to the
## ground in display space, under the mist, as the original does. Traced, a
## dark blue or violet lamp hardly showed on sunlit ground (#457). It is
## passed on with a negative reach, and its record says so (_light_records).
func _authored_lamp(omni: OmniLight3D, sources: Array, frustum: Array[Plane] = [], node := false) -> void:
	if not is_instance_valid(omni): return
	if not omni.has_meta("cull_mask"):
		omni.set_meta("cull_mask", omni.light_cull_mask)
		omni.light_cull_mask &= ELCombatEffects.LIT_ADDITIVE_LAYER
		_raster_lamps.append(omni)
	# Native particle glow already supplies the ray light. Its pooled raster
	# lamp still needs suppression/restoration, but must not be added twice.
	if omni.get_meta(ELAdventureObjectLights.INFERRED_GLOW, false): return
	if not omni.is_visible_in_tree() or omni.light_negative: return
	var energy := omni.light_energy
	if energy <= 0.0: return
	var at := omni.global_position
	var reach := omni.omni_range
	for plane: Plane in frustum:
		if plane.distance_to(at) > reach: return
	var c := omni.light_color.srgb_to_linear() * energy
	sources.append([at, 0.15, Vector3(c.r, c.g, c.b), -reach if node else reach])

## Effect lights, steadied as the raster lamps are (ELGlowLights): a Kinet
## hero's wing sparkles regroup from frame to frame and leave a gap of a few
## frames each time the idle clip starts over, and a spell's glowing patches
## regroup as its sparks come and go. Traced as they came, the light hopped
## about and blinked out, and the shadows it threw swung about with it. Each
## light eases towards where its glow now stands over `smoothing` seconds and
## fades over `fade` when it is gone. `held` is the list as last traced,
## updated in place.
const FIGURE_MATCH := 1.5
## A spell's lights ease and fade as its raster lamp does
## (ELGlowLights.SPELL_SETTLING).
const SPELL_SETTLING := ELGlowLights.SPELL_SETTLING
const SPELL_FADE := 0.25
func _steady_figure_lights(lights: Array, delta: float) -> Array:
	return _steady_lights(lights, _figure_lights, delta, ELGlowLights.SMOOTHING, ELGlowLights.FIGURE_FADE)

func _steady_lights(lights: Array, held: Array, delta: float, smoothing: float, fade: float) -> Array:
	if held.is_empty():
		held.assign(lights)
		return lights.duplicate()
	var blend := 1.0 - exp(-delta / smoothing) if delta > 0.0 else 1.0
	var slow := 1.0 - exp(-delta / fade) if delta > 0.0 else 1.0
	var left := held.duplicate()
	# Decode the previous positions once, outside the nearest-light search.
	# Keep both lists in collection order for equal distances and fading.
	var positions := PackedVector3Array()
	var fires := PackedByteArray()
	if not lights.is_empty():
		for candidate: Array in left:
			positions.append(candidate[0])
			fires.append(int(candidate[3] < 0.0))
	var result := []
	for light: Array in lights:
		var nearest := -1
		var closest := FIGURE_MATCH
		var at: Vector3 = light[0]
		var fire := int(light[3] < 0.0)
		for i in left.size():
			# A spell's fire (negative reach) only follows a fire.
			if fires[i] != fire: continue
			var d := positions[i].distance_to(at)
			if d < closest:
				closest = d
				nearest = i
				if d == 0.0: break
		if nearest >= 0:
			var last: Array = left[nearest]
			left.remove_at(nearest)
			positions.remove_at(nearest)
			fires.remove_at(nearest)
			light = [last[0].lerp(light[0], blend), lerpf(last[1], light[1], blend), last[2].lerp(light[2], blend), lerpf(last[3], light[3], blend)]
		result.append(light)
	for last: Array in left:
		var colour: Vector3 = last[2].lerp(Vector3.ZERO, slow)
		if maxf(colour.x, maxf(colour.y, colour.z)) > 0.01: result.append([last[0], last[1], colour, last[3]])
	held.assign(result)
	return result

## _effect_lights as the addon takes them: place and radius, colour and reach,
## no spot, then what Look.HOOKS reads: a spell's light (negative extent) is 1
## there and its fire (negative reach) 2.
##
## A spell's light is nearly a point (SPELL_SHADOW_SIZE across, not the glow's
## extent): spread over a glow a metre or more across, or even over a cube a
## metre wide, the shadow of a figure beside it blurred to a faint smudge. A
## spell plays on a figure, its glow centred in the figure's body: a shadow ray
## stops SPELL_BODY_CLEARANCE short of the light (or its extent, if wider),
## outside that body, which otherwise shadowed the whole ground around it from
## its own spell.
const SPELL_SHADOW_SIZE := 0.15
const SPELL_BODY_CLEARANCE := 0.8

## Unchanged map lights keep their upload records. Compare the compact bytes
## exactly, including signed zeros, and never modify a previously queued frame.
func _frame_light_records(lights: PackedFloat32Array) -> PackedFloat32Array:
	var bytes := lights.to_byte_array()
	if bytes != _last_light_bytes:
		_last_light_bytes = bytes
		var packed := _expand_light_records(bytes)
		_last_light_records = packed[0]
		_track_lamp_colour = packed[1]
		_tracked_lamps = packed[2]
	return _last_light_records

static func _light_records(lights: PackedFloat32Array) -> PackedFloat32Array:
	return _expand_light_records(lights.to_byte_array())[0]

static func _expand_light_records(bytes: PackedByteArray) -> Array:
	var tracked := PackedInt32Array()
	if bytes.is_empty(): return [PackedFloat32Array(), false, tracked]
	var pairs := bytes.to_vector4_array()
	# Two vec4s per light. Use sparse indices for up to half the lights,
	# otherwise the addon can scan the contiguous records directly.
	var sparse_limit := pairs.size() / 4
	var records := PackedVector4Array()
	records.resize(pairs.size() * 2)
	for at in range(0, pairs.size(), 2):
		var offset := at * 2
		var position := pairs[at]
		var colour := pairs[at + 1]
		var extent := absf(position.w)
		var spell := position.w < 0.0
		var reach := colour.w
		# (shadow rays end up to 0.7 of the radius from the middle)
		position.w = SPELL_SHADOW_SIZE / 0.7 if spell else extent
		colour.w = absf(reach)
		var kind := (2.0 if reach < 0.0 else 1.0) if spell else (-1.0 if reach < 0.0 else 0.0)
		# Only a moving fire opts into pt_hook_lamp_history.
		if kind > 1.5: tracked.append(at >> 1)
		records[offset] = position
		records[offset + 1] = colour
		records[offset + 2] = Vector4(0, 0, 0, -2)
		records[offset + 3] = Vector4(extent, kind, maxf(extent, SPELL_BODY_CLEARANCE) if spell else 0.0, 0)
	var track := not tracked.is_empty()
	if tracked.size() > sparse_limit: tracked.clear()
	return [records.to_byte_array().to_float32_array(), track, tracked]

## Bloom on the scene's environment and HDR glowing particles while tracing
## (ELEffectLook); the bloom preference decides again when it stops.
func _bloom(on: bool) -> void:
	if _env == null:
		if is_instance_valid(_effects): _effects.set_glow(ELEffectLook.EFFECT_HDR if on or ELEffectLook.bloom else 1.0)
		return
	if on: _env.set_meta(ELEffectLook.TRACED, true)
	elif _env.has_meta(ELEffectLook.TRACED): _env.remove_meta(ELEffectLook.TRACED)
	ELEffectLook.sync(_env, _effects if is_instance_valid(_effects) else null)

func _restore_effect_lights() -> void:
	for omni: OmniLight3D in _raster_lamps:
		if not is_instance_valid(omni) or not omni.has_meta("cull_mask"): continue
		omni.light_cull_mask = omni.get_meta("cull_mask")
		omni.remove_meta("cull_mask")
	_raster_lamps.clear()

## Figures (ELModel, traced part by part each frame) and unmoving scenery
## (instanced objects and the map's ground) under `node`.
func _collect(node: Node) -> void:
	for child in node.get_children():
		# Ambient dressing is raster-only and should not consume ray geometry,
		# even when the renderer scans an arena rebuilt from its cache.
		if child.has_meta("raster_only"): continue
		if child is ELCombatEffects:
			for pool: Array[Dictionary] in [child.objects, child.arena_objects]:
				for item: Dictionary in pool:
					if not item.magic_materials.is_empty(): _models.append(item.node)
			continue
		if child is ELAdventureEffects: continue
		if child is ELModel:
			_models.append(child)
			continue
		if child is Node3D and not (child as Node3D).visible: continue
		if child is MultiMeshInstance3D and (child as MultiMeshInstance3D).multimesh != null and (child as MultiMeshInstance3D).multimesh.mesh != null:
			if ELTreeWind.moving(child.material_override): _wind_nodes.append(child)
			else: _static_nodes.append(child)
		elif child is MeshInstance3D and node is ELAdventureTerrain:
			_static_nodes.append(child)
		_collect(child)

## Authored full-bright blends and effects participate in diffuse bounces only.
func _surface(node: GeometryInstance3D, effect := false) -> Dictionary:
	var material := ELTreeWind.base(node.material_override)
	# Map-owned night materials retain their authored surface for the ray
	# scene. The gain belongs to illumination, never to the cached albedo.
	var painted := material != null and material.has_meta("day_night_base")
	if painted:
		material = material.get_meta("day_night_base")
	if material == null:
		if node is MeshInstance3D and node.mesh != null and node.mesh.get_surface_count() > 0:
			material = node.get_active_material(0)
		elif node is MultiMeshInstance3D and node.multimesh != null and node.multimesh.mesh != null:
			var mesh: Mesh = node.multimesh.mesh
			if mesh.get_surface_count() > 0: material = mesh.surface_get_material(0)
	if material is BaseMaterial3D:
		var base := material as BaseMaterial3D
		var fullbright := base.has_meta(ELFigure.AUTHORED_FULLBRIGHT)
		if effect and not fullbright: return {}
		if base.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED and not fullbright: return {}
		var windows := base.has_meta(ELAdventureObjectLights.NIGHT_WINDOWS)
		var emitting := base.emission_enabled and (windows or base.emission_energy_multiplier > 0.0)
		var transparency := base.transparency
		var cutout := transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		var soft := (fullbright or emitting) and base.blend_mode == BaseMaterial3D.BLEND_MODE_MIX and (
			effect or transparency == BaseMaterial3D.TRANSPARENCY_ALPHA or transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS)
		if not soft and not cutout and transparency != BaseMaterial3D.TRANSPARENCY_DISABLED: return {}
		var colour := base.albedo_color
		var scale := base.uv1_scale
		var offset := base.uv1_offset
		var look := {"texture": base.albedo_texture, "tint": colour.srgb_to_linear(),
			"uv": Vector4(scale.x, scale.y, offset.x, offset.y),
			"flags": 0 if base.texture_repeat else SURFACE_CLAMP_UV}
		if base.cull_mode == BaseMaterial3D.CULL_BACK: look.flags |= SURFACE_PRIMARY_CULL_BACK
		if cutout:
			look.cutoff = base.alpha_scissor_threshold / maxf(colour.a, 0.000001)
		if fullbright: look.flags |= SURFACE_FULLBRIGHT
		elif base.metallic > 0.0:
			look.flags |= SURFACE_METAL
			look.metal_texture = base.metallic_texture
		if painted: look.flags |= SURFACE_UNLIT_SHADOWED
		if soft:
			if colour.a <= 0.0: return {}
			look.flags |= SURFACE_SOFT_EMITTER
			if cutout: look.flags |= SURFACE_SOFT_CUTOUT
			else: look.opacity = colour.a
		if emitting:
			look.flags |= SURFACE_EMISSION
			if base.emission_operator == BaseMaterial3D.EMISSION_OP_MULTIPLY: look.flags |= SURFACE_EMISSION_MULTIPLY
			look.emission = base.emission.srgb_to_linear()
			if windows: look.flags |= SURFACE_NIGHT_WINDOWS
			look.emission_energy = 1.0 if windows else base.emission_energy_multiplier
			look.emission_texture = base.emission_texture
		return look
	if material is ShaderMaterial and node.has_meta("albedo"):
		# Blended scenery (soft-alpha water sheets) keeps its raster light, as
		# effects do: as solid surfaces they shut the light off what lies below.
		var shader := material as ShaderMaterial
		if shader.shader == ELArena.LIT_BLEND_SHADER: return {}
		var texture := node.get_meta("albedo") as Texture2D
		if texture == null: return {}
		var look := {"texture": texture, "flags": SURFACE_SCENERY}
		if shader.shader in [ELArena.LIT_SHADER, ELArena.GROUND_SHADER]: look.flags |= SURFACE_ARENA_RECEIVER
		if shader.shader == ELArena.LIT_SHADER:
			look.flags |= SURFACE_PRIMARY_CULL_BACK
			var authored: Variant = shader.get_shader_parameter("albedo_tint")
			var tint: Color = authored if authored is Color else Color.WHITE
			var cutoff: Variant = shader.get_shader_parameter("alpha_cutoff")
			look.tint = tint.srgb_to_linear()
			look.cutoff = (cutoff if cutoff is float else 0.5) / maxf(tint.a, 0.000001)
		return look
	# The map's ground: its tile atlas gives one average colour for bounces.
	if node.get_parent() is ELAdventureTerrain and material is ShaderMaterial:
		var tiles := (material as ShaderMaterial).get_shader_parameter("tiles") as Texture2D
		if tiles == null: return {}
		return {"texture": tiles, "flags": SURFACE_GROUND, "solid": true}
	return {}

func _arrays(mesh: Mesh) -> Dictionary:
	if _mesh_data.has(mesh): return _mesh_data[mesh]
	var result := {}
	if mesh.get_surface_count() > 0:
		# Figure meshes keep the arrays they were built from; reading a
		# surface back waits on the GPU.
		var arrays: Array = mesh.get_meta("source_arrays") if mesh.has_meta("source_arrays") else mesh.surface_get_arrays(0)
		var vertex: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if index.is_empty():
			index.resize(vertex.size() - vertex.size() % 3)
			for i in index.size(): index[i] = i
		var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] if arrays[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
		if uv.size() != vertex.size(): uv.resize(vertex.size())
		if not vertex.is_empty() and not index.is_empty():
			result = {"vertex": vertex, "index": index, "uv": uv, "index_bytes": index.to_byte_array(), "uv_bytes": uv.to_byte_array()}
	_mesh_data[mesh] = result
	return result

## The texture-array layer holding a texture (uploaded on first use), and
## whether its alpha cuts anything out. `solid` stores its average colour only.
##
## Past LAYERS textures, a layer no slot uses any more is taken over. When
## every layer is in use, a texture whose alpha cuts takes the layer of one
## that does not (that one is traced in its average colour from then on, and
## its slots' records are sent again), so cutout shadows stay right. A
## texture left without a layer keeps its alpha classification.
func _layer(texture: Texture2D, solid := false, colour := true) -> Array:
	if texture == null: return [-1, false]
	var key := [texture, solid]
	if _layers.has(key):
		var known: Array = _layers[key]
		if known[0] >= 0:
			_pin_cached_layer(known[0])
			if colour and known.size() > 2:
				# Metal masks only sample level zero. If a colour user turns
				# up later, filter the existing layer once without a reupload.
				_effect.queue_colour_mips(known[0])
				known.resize(2)
		else: _retry_layers_pending = true
		return known
	# Wait until all returning textures, including later wind batches
	# and actors, have claimed their layers before selecting a victim.
	if _collecting_layers and (_next_layer == LAYERS / 2 or _next_layer == LAYERS):
		_incoming_layers[key] = true
		return [PENDING_LAYER, false]
	_layer_counts.textures += 1
	var entry := [-1, false]
	var image := _layer_image(texture, solid)
	if image != null:
		var alpha := image.detect_alpha() != Image.ALPHA_NONE
		var layer := _free_layer(alpha)
		entry = [layer, alpha]
		if layer >= 0:
			_layer_keys[layer] = key
			_pinned[layer] = true
			_upload_layer(entry, image, solid, colour)
		else:
			# _material falls back to this prepared image's linear average.
			# Reuse it before discarding it to avoid a second texture read
			# and resize. Metal masks have no average-colour fallback.
			if colour and not _averages.has(key):
				_averages[key] = PtScene.linear_mean(image)
			_layer_counts.without_layer += 1
			_retry_layers_pending = true
	_layers[key] = entry
	return entry

## Authored levels already carry the game's colour and alpha coverage.
## Only generated, nonuniform colour maps need the linear mip filter.
func _upload_layer(entry: Array, image: Image, solid: bool, colour: bool) -> void:
	var generated := not image.has_mipmaps()
	if generated: image.generate_mipmaps()
	var filter := generated and not solid and not bool(entry[1]) and _effect.linear_mips
	if filter and not colour: entry.append(true)
	_effect.queue_layer(entry[0], image.get_data(), filter and colour)

func _pin_cached_layer(layer: int) -> void:
	_pinned[layer] = true
	if not _cold_layers.is_empty(): _cold_layers.erase(layer)
	if not _free_layers.is_empty(): _free_layers.erase(layer)

func _admit_layers(ops: Array) -> void:
	# Recheck the whole live set before spending the last few idle layers
	# from a previous cut on a batch that might already require growth.
	if _cold_layers.size() < _incoming_layers.size(): _cold_layers.clear()
	for id: int in _incoming_materials:
		var slot: Dictionary = _slots.get(id, EMPTY_SLOT)
		if slot.is_empty(): continue
		var material := _material(slot.look, id)
		ops.append_array(_layer_ops)
		_layer_ops.clear()
		slot.layers = material[2]
		slot.flags = material[1]
		ops.append(["material", id, material[0]])
		if _profile_snapshot and _incoming_materials[id]: snapshot_profile_counts.model_material_ops += 1
	_incoming_materials.clear()
	_incoming_layers.clear()

## Most slots need no repair. Allocate texture keys only for missing bindings.
## Each value says whether any binding needs the texture as colour.
static func _missing_layers(look: Dictionary, layers: Array, missing: Dictionary) -> int:
	var count := 0
	if layers[0] < 0 and look.texture != null:
		missing[[look.texture, bool(look.get("solid", false))]] = true
		count += 1
	if layers[1] < 0 and (look.has("emission_texture") or look.has("metal_texture")):
		var colour := (int(look.get("flags", 0)) & SURFACE_EMISSION) != 0
		var second: Texture2D = look.get("emission_texture") if colour else look.get("metal_texture")
		if second != null:
			if colour: missing[[second, false]] = true
			else: missing.get_or_add([second, false], false)
			count += 1
	return count

## Retry only after the snapshot's live set is complete. Known failed keys
## stay non-allocating in _layer: alpha displacement calls _material while
## its chosen layer is still being transferred, so an implicit retry there
## would recursively steal/reuse that same layer. Here only genuinely free
## layers may be reused, and no pixels are read while the array is full.
func _retry_layers(ops: Array) -> void:
	_retry_layers_pending = false
	if _layer_counts.without_layer == 0 or _fallback_slots.is_empty(): return
	var missing := {}
	# Repacking a recovered material removes it from the index. Iterate
	# a snapshot of the affected IDs and leave resident slots untouched.
	var affected := _fallback_slots.keys()
	for id: int in affected:
		var slot: Dictionary = _slots[id]
		_missing_layers(slot.look, slot.layers, missing)
	if missing.is_empty(): return
	# Every newly admitted texture is now represented by a slot. Their
	# current layers, rather than temporary allocation pins, own residency.
	_pinned.clear()
	var keys := missing.keys()
	keys.sort_custom(func(a: Array, b: Array) -> bool: return bool(_layers.get(a, [-1, false])[1]) and not bool(_layers.get(b, [-1, false])[1]))
	var repaired := {}
	for key: Array in keys:
		var known: Array = _layers.get(key, [-1, false])
		if known[0] >= 0:
			_pin_cached_layer(known[0])
			repaired[key] = true
			continue
		# false deliberately forbids displacing a live opaque layer for an
		# alpha mask during repair. Existing active classifications stay put.
		var layer := _free_layer(false)
		if layer < 0: break
		var image := _layer_image(key[0], key[1])
		if image == null:
			_free_layers.append(layer)
			continue
		_layers[key] = [layer, known[1]]
		_layer_keys[layer] = key
		_pinned[layer] = true
		_upload_layer(_layers[key], image, key[1], missing[key])
		_layer_counts.recovered += 1
		repaired[key] = true
	if not repaired.is_empty():
		for id: int in affected:
			var slot: Dictionary = _slots[id]
			var material := _material(slot.look, id)
			if slot.layers == material[2] and slot.flags == material[1]: continue
			slot.layers = material[2]
			slot.flags = material[1]
			ops.append(["material", id, material[0]])
	# Rebinding a partially recovered material can observe another known
	# fallback. Its retry already ran above; wait for another residency change.
	_retry_layers_pending = false
	# A camera cut may need layers that this same snapshot just released.
	# Warn only if the final active footprint still cannot fit, not while
	# stale previous-region holders temporarily occupy the array.
	if not _layers_warned:
		for key: Array in keys:
			if int(_layers.get(key, [-1, false])[0]) >= 0: continue
			_layers_warned = true
			push_warning("Path tracing: more than %d textures in the trace region; the rest are traced in their average colour" % LAYERS)
			break

## A texture as one RGBA8 layer (mipmaps not yet made, unless authored).
## `solid` fills the layer with its average colour.
func _layer_image(texture: Texture2D, solid: bool) -> Image:
	var image := texture.get_image()
	if image == null: return null
	var authored := _authored_layer(texture, image) if not solid else null
	if authored != null: return authored
	image = image.duplicate()
	if image.is_compressed(): image.decompress()
	image.clear_mipmaps()
	image.convert(Image.FORMAT_RGBA8)
	if solid:
		# The atlas stores sRGB. Round once when writing the flat texel.
		var average := Color.hex(PtScene.linear_mean(image).linear_to_srgb().to_rgba32())
		image = Image.create(LAYER_SIZE, LAYER_SIZE, false, Image.FORMAT_RGBA8)
		image.fill(average)
	else:
		image.resize(LAYER_SIZE, LAYER_SIZE, Image.INTERPOLATE_BILINEAR)
	return image

## A texture's average colour in linear light, for tracing it without a layer.
func _average(texture: Texture2D, solid: bool) -> Color:
	var key := [texture, solid]
	if not _averages.has(key):
		var image := _layer_image(texture, solid)
		_averages[key] = PtScene.linear_mean(image) if image != null else Color.WHITE
	return _averages[key]

func _held_layers(held: Dictionary, stop_at: int) -> Dictionary:
	for id: int in _slots:
		if held.size() >= stop_at: break
		var layers: Array = _slots[id].layers
		if layers[0] >= 0: held[layers[0]] = true
		if layers[1] >= 0: held[layers[1]] = true
	return held

## Unchanged materials can stay visible for many cuts without another
## texture request. Date departures instead of touching every live slot.
## Shared layers remain protected by the live set until the last release.
func _note_layer_release(layers: Array) -> void:
	if _next_layer > LAYERS / 2: return
	if _layer_released.is_empty(): _layer_released.resize(LAYERS / 2)
	if layers[0] >= 0: _layer_released[layers[0]] = _snapshot_serial
	if layers[1] >= 0: _layer_released[layers[1]] = _snapshot_serial

## The last doubling adds 42.7 MiB. If at least 16 layers are idle
## after a camera move, spend those layers first. Evict on demand
## so a return to a cached region can still reuse its uploads.
func _reuse_before_growth() -> int:
	# Repeated trips between regions can churn a small atlas. Once a
	# full array's worth of uploads has passed, allow normal growth.
	if _layer_counts.evicted >= _next_layer:
		_cold_layers.clear()
		return -1
	if _cold_layers.is_empty():
		if _effect.limits().get("layer_storage", 0) > _next_layer: return -1
		# Don't evict and then grow in the same cut when the incoming
		# working set is already larger than the half-size atlas.
		var threshold := _next_layer - maxi(16, _incoming_layers.size())
		if threshold < 0: return -1
		var held := _held_layers(_pinned.duplicate(), threshold + 1)
		if held.size() > threshold: return -1
		for i in range(_next_layer - 1, -1, -1):
			if not held.has(i): _cold_layers.append(i)
		if not _layer_released.is_empty():
			# Pop oldest first with a deterministic layer tie break. Pack
			# both into one integer to sort only on idle-list replenishment.
			for j in _cold_layers.size():
				_cold_layers[j] -= _layer_released[_cold_layers[j]] * LAYERS
			_cold_layers.sort()
			for j in _cold_layers.size(): _cold_layers[j] = posmod(_cold_layers[j], LAYERS)
			# The batch consumes the tail. If even its newest victim was
			# visible on the previous cut and another batch this size would
			# not fit in the remaining idle space, grow before overwriting it.
			var spare := _cold_layers.size() - _incoming_layers.size()
			if spare < _incoming_layers.size() and _layer_released[_cold_layers[spare]] == _snapshot_serial:
				_cold_layers.clear()
				return -1
	return _take_idle_layer(_cold_layers)

func _take_idle_layer(idle: Array[int]) -> int:
	var layer: int = idle.pop_back()
	if _layer_keys[layer] != null:
		_layers.erase(_layer_keys[layer])
		_layer_keys[layer] = null
		_layer_counts.evicted += 1
	return layer

## A layer for a new texture: unused, else one no slot holds any more, else
## (for a texture whose alpha cuts) one holding a texture that does not cut.
## -1 when there is none.
func _free_layer(alpha: bool) -> int:
	if _next_layer == LAYERS / 2:
		var reused := _reuse_before_growth()
		if reused >= 0: return reused
	if _next_layer < LAYERS:
		_next_layer += 1
		_layer_keys.resize(LAYERS)
		return _next_layer - 1
	if not _free_layers.is_empty(): return _take_idle_layer(_free_layers)
	var held := _held_layers(_pinned.duplicate(), LAYERS)
	if held.size() < LAYERS:
		# Leave cached keys usable until their bytes are overwritten.
		for layer in range(LAYERS - 1, -1, -1):
			if not held.has(layer): _free_layers.append(layer)
		return _take_idle_layer(_free_layers)
	if not alpha: return -1
	# Prefer a ground's single colour, then any texture without a cut.
	var chosen := -1
	for layer in LAYERS:
		var key: Variant = _layer_keys[layer]
		if _pinned.has(layer) or key == null or bool(_layers[key][1]): continue
		if chosen < 0 or bool(key[1]): chosen = layer
		if bool(key[1]): break
	if chosen < 0: return -1
	var given: Array = _layer_keys[chosen]
	_layers[given] = [-1, false]
	_layer_keys[chosen] = null
	_layer_counts.given_up += 1
	_layer_counts.without_layer += 1
	_retry_layers_pending = true
	for id: int in _slots:
		var slot: Dictionary = _slots[id]
		if not (slot.get("layers", []) as Array).has(chosen): continue
		var material := _material(slot.look, id)
		slot.layers = material[2]
		slot.flags = material[1]
		_layer_ops.append(["material", id, material[0]])
	return chosen

## Keep a prepared mask at the ray atlas's resolution. Authored levels take
## priority, followed by the coverage-preserving chain made when a cutout
## texture loads. Resizing its full-resolution mask here would erase the
## thin silhouettes that the raster mipmaps preserve. Reuse those bytes;
## no mask filtering or coverage search belongs on the tracing hot path.
static func _authored_layer(texture: Texture2D, image: Image) -> Image:
	if image == null or image.get_width() != image.get_height(): return null
	if image.is_compressed() or image.get_format() != Image.FORMAT_RGBA8: return null
	# Metadata can outlive a replaced image. A traced array layer needs the
	# complete mip chain; a base-only image must use the ordinary fallback.
	if not image.has_mipmaps(): return null
	var levels := int(texture.get_meta(ELTexture.AUTHORED_MASK_MIPS,
		texture.get_meta(ELTexture.COVERAGE_MASK_MIPS, 0)))
	levels = mini(levels, image.get_mipmap_count() + 1)
	var side := image.get_width()
	for level in levels:
		if side == LAYER_SIZE:
			return Image.create_from_data(side, side, true, Image.FORMAT_RGBA8, image.get_data().slice(image.get_mipmap_offset(level)))
		side /= 2
	return null

## Glow refresh and fading advance only when we submit a snapshot. After
## a gap, the first visible frame must sample the current effects afresh.
func _clear_glow_history() -> void:
	_merged_glows.clear()
	_fixed_budget = -1
	_fixed_pairs = PackedFloat32Array()
	_map_glow_age = 0.0
	_figure_lights.clear()
	_spell_lights.clear()

func _reset() -> void:
	_texture_revision = ELIconUpscale.texture_revision
	_clear_glow_history()
	_clear_snapshot_slots()
	_layers.clear()
	_next_layer = 0
	_layer_keys.clear()
	_free_layers.clear()
	_cold_layers.clear()
	_layer_released.clear()
	_averages.clear()
	_pinned.clear()
	_layer_ops.clear()
	_retry_layers_pending = false
	for key: String in _layer_counts: _layer_counts[key] = 0
	_mesh_data.clear()
	_static_entries = []
	_static_live.clear()
	_static_ground = []
	_static_objects = []
	_static_cache.clear()
	_wind_ids.clear()
	_wind_placements.clear()
	_wind_samples.clear()
	_wind_plain_looks.clear()
	_wind_painted_looks.clear()
	_wind_groups = []
	_wind_group_key = PackedInt64Array()
	_wind_group_live = {}
	_wind_cycle = []
	_wind_cycle_vertices = 0
	_next_wind_id = -1
	_held_models.clear()
	_animated_reads.clear()
	_static_version += 1
	_effect.queue_reset()

func _exit_tree() -> void:
	if _effect != null:
		_deactivate()
		_effect.release()
	if _reconstruction != null: RenderingServer.call_on_render_thread(_reconstruction.release)
