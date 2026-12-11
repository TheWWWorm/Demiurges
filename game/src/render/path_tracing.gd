class_name ELPathTracing
extends Node
## Experimental path-traced lighting for battles and the adventure map
## (desktop Forward+ on Vulkan with a ray-tracing GPU). F7 switches it on and
## off, Shift+F7 shows the traced light alone.
##
## The raster view keeps its geometry, textures, effects and backdrop. A
## ray pass after the opaque pass traces, per pixel, a soft sun shadow, light
## from glowing effects and one diffuse bounce against a snapshot of the scene
## (figures' morph frames and placements are refreshed each frame), smooths
## the noise over time and space, and swaps the raster light for the traced
## light. Each scene registers its camera; tracing follows the current one.
##
## With NVIDIA DLSS upscaling and the "ray_reconstruction" setting (engines
## with the SDK, ELGraphicsSDK), DLSS Ray Reconstruction removes the noise
## instead: one fresh sample a pixel, no temporal or spatial smoothing, rays cast
## with the renderer's jittered camera, and the relit colour handed over with
## four guides at the internal size (diffuse albedo, specular albedo, world
## normal and roughness, specular hit distance).
##
## The traced scene has fixed budgets (geometry ranges, objects, texture
## layers). Freed geometry is reused, a fragmented budget is packed by a
## rebuild, and what cannot fit at all keeps its raster light (warned once).
## limits_report holds the counts; --path-tracing-stats prints them.

signal changed(active: bool)

const LAYER_SIZE := 256
const LAYER_MIPMAPS := 9
const LAYERS := 256
const SURFACE_ALPHA := 1
const SURFACE_SCENERY := 2
const SURFACE_GROUND := 4
const SURFACE_EMISSION := 8
const SURFACE_EMISSION_MULTIPLY := 16
const SURFACE_FULLBRIGHT := 64
const SURFACE_SOFT_EMITTER := 128
const SURFACE_SOFT_CUTOUT := 256
const SURFACE_ARENA_FLOOR := 512
const SURFACE_ARENA_SCENERY := 1024
const SURFACE_ARENA_RECEIVER := 131072
const SURFACE_PRIMARY_CULL_BACK := 2048
const SURFACE_PRIMARY_CULL_FRONT := 4096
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
const SUN_RADIUS := 0.02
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
## round it (world units; a map cell is 2): sun rays from tall objects and
## light bounced off their sides reach no further worth seeing. A revealed
## map otherwise sends every object on it to the ray scene each frame.
const TRACE_MARGIN := 40.0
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
## Each map effect provider's merged lights from its objects' glows (lamps,
## fires, crystals: they stay where they are), refreshed every
## MAP_GLOW_SECONDS: rebuilding them from the animated sprites every frame
## cost about 2 ms on a dense map. Figures' glows (a hero's sword) move with
## them and are read every frame.
var _merged_glows := {}
var _map_glow_age := 0.0
const MAP_GLOW_SECONDS := 1.0 / 15.0
var _models: Array[ELModel] = []
## Animated map figures (idle creatures, walking heroes) change pose every
## frame and were read in full each time: about half the snapshot on a dense
## map. Each is read on every other frame; between, its last read is placed
## where its parts stand now (a pose one frame old, never a stale position).
## model id -> [snapshot serial, part nodes, slot ids, live ids].
var _animated_reads := {}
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
var _static_cache := {}   # node id -> [global transform, instance count, entries]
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
## The figures' own lights as last traced: [place, extent, colour, reach].
var _figure_lights := []
## A spell's lights as last traced, the same way (see _steady_lights).
var _spell_lights := []
## Authored lamps whose raster contribution is temporarily owned by PT.
var _raster_lamps: Array[OmniLight3D] = []
var _label: Label
var _label_time := 0.0
# Main-thread snapshot state, cleared together with the GPU side on a reset.
var _slots := {}          # node id -> {mesh, pose, look, flags}
var _layers := {}         # [texture, solid] -> [layer (-1 none), has alpha]
var _texture_revision := 0
var _next_layer := 0
var _layer_keys := []     # layer -> its [texture, solid] key (null when free)
var _free_layers: Array[int] = []
var _averages := {}       # [texture, solid] -> linear average colour
# Layers handed out during the current snapshot, which no slot holds yet.
var _pinned := {}
# Material records re-sent because their texture gave its layer up.
var _layer_ops := []
var _retry_layers_pending := false
var _layer_counts := {"textures": 0, "evicted": 0, "given_up": 0, "without_layer": 0, "recovered": 0}
var _stats_clock := 0.0
static var _layers_warned := false
## The traced scene's budget as last read (geometry ranges, objects, texture
## layers, rebuilds), for the status file and --path-tracing-stats.
static var limits_report := {}
var _mesh_data := {}      # Mesh -> {vertex, index, uv}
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
# _ray_reconstruction_trusted: the evaluations counted last frame (-1 none
# yet), frames in a row with and without a new one, and the verdict.
var _rr_evaluations := -1
var _rr_steady := 0
var _rr_stalled := 0
var _rr_trusted := false

static func available() -> bool:
	if DisplayServer.get_name() == "headless": return false
	if RenderingServer.get_current_rendering_method() != "forward_plus": return false
	if RenderingServer.get_current_rendering_driver_name() != "vulkan": return false
	var rd := RenderingServer.get_rendering_device()
	return rd != null and rd.has_feature(RenderingDevice.SUPPORTS_RAYTRACING_PIPELINE)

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
	if available(): _effect = Effect.new()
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
	_contexts = _contexts.filter(func(c: Dictionary) -> bool: return is_instance_valid(c.camera) and c.camera != camera)
	_contexts.append({"camera": camera, "root": root, "sun": sun, "environment": environment, "effects": effects, "arena": arena})
	if _effect == null: return
	var compositor := Compositor.new()
	compositor.compositor_effects = [_effect]
	camera.compositor = compositor
	if camera.is_current(): _switch(_contexts.back())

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
	if is_instance_valid(_arena): _arena.set_secondary_traced(true)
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

func _deactivate() -> void:
	_snapshot_suspended = false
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
	if is_instance_valid(_arena): _arena.set_secondary_traced(false)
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
				_switch(context)
				break
	if not _fx_name.is_empty(): _effect_check(delta)
	if _active:
		match _effect.state():
			Effect.READY: _commit()
			Effect.FAILED: _give_up()
	if not enabled or not _committed or not is_instance_valid(_root) or current != _camera: return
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
			"model_held_hits": 0, "model_held_misses": 0, "model_parts_seen": 0, "model_surface_calls": 0,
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
	_pinned.clear()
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
	var model_index := -1
	for model: ELModel in _models:
		model_index += 1
		if not is_instance_valid(model) or not model.is_visible_in_tree(): continue
		if _profile_snapshot: snapshot_profile_counts.model_visible += 1
		var map_object := model.get_parent() is ELAdventureScene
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
			if not read.is_empty() and read[0] == _snapshot_serial - 1 and (model_index + _snapshot_serial) % 2 == 1:
				var nodes: Array = read[1]
				var ids: Array = read[2]
				var placed := []
				for i in nodes.size():
					var part: MeshInstance3D = nodes[i]
					if not is_instance_valid(part): break
					placed.append([ids[i], part.global_transform])
				if placed.size() == nodes.size():
					live.merge(read[3])
					instances.append_array(placed)
					# Kept with its serial: the next frame reads it in full.
					animated_now[model_id] = read
					if _profile_snapshot: snapshot_profile_counts.model_pose_reuse = int(snapshot_profile_counts.get("model_pose_reuse", 0)) + 1
					continue
		if _profile_snapshot:
			snapshot_profile_counts.model_full += 1
			snapshot_profile_counts.model_parts_seen += model.parts.size()
		var classify_at := Time.get_ticks_usec() if _profile_snapshot else 0
		var morphs: Dictionary = model._previous_morphs
		var effect := model.get_parent() is ELCombatEffects
		var arena_floor := is_instance_valid(_arena) and _arena.is_surface(model)
		var looks := {}
		# Soft (blended) looks can fade in place, unseen by _still_held.
		var holdable := map_object
		for part_name: String in model.parts:
			var node: MeshInstance3D = model.parts[part_name]
			if node.mesh == null or not node.is_visible_in_tree(): continue
			var surface_at := Time.get_ticks_usec() if _profile_snapshot else 0
			var look := _surface(node, effect)
			if _profile_snapshot:
				var surface_us := Time.get_ticks_usec() - surface_at
				snapshot_profile_us.surface += surface_us
				snapshot_profile_us.model_surface += surface_us
				snapshot_profile_counts.surface += 1
				snapshot_profile_counts.model_surface_calls += 1
			if look.is_empty(): continue
			looks[part_name] = look
			if ELTreeWind.moving(node.material_override): holdable = false
			if (int(look.flags) & SURFACE_SOFT_EMITTER) != 0: holdable = false
		if _profile_snapshot:
			snapshot_profile_us.model_classification += Time.get_ticks_usec() - classify_at
			snapshot_profile_counts.model_parts_accepted += looks.size()
		var parts_at := Time.get_ticks_usec() if _profile_snapshot else 0
		var entries := []
		var entry_nodes := []
		var entry_live := {}
		for part_name: String in looks:
			var node: MeshInstance3D = model.parts[part_name]
			var look: Dictionary = looks[part_name]
			if look.has("cutoff") and ELFigure.is_soft_part(part_name): look.flags |= SURFACE_THIN
			if arena_floor:
				look.flags |= SURFACE_ARENA_FLOOR
			elif is_instance_valid(_arena) and _arena.is_normal_secondary_receiver(model, node):
				look.flags |= SURFACE_ARENA_SCENERY
			if is_instance_valid(_arena) and not _arena.shades_from_sun(model): look.flags |= SURFACE_NO_SUN_SHADOW
			var mesh: Mesh = node.mesh
			var frame := -1
			var next_frame := -1
			var weight := 0.0
			var pair: Array = morphs.get(part_name, [])
			if pair.size() == 2 and mesh.has_meta("morph_positions"):
				frame = pair[0]
				if pair[1] != frame:
					next_frame = pair[1]
					weight = node.get_blend_shape_value(next_frame)
			var id := node.get_instance_id()
			var wind := node.material_override as ShaderMaterial if ELTreeWind.moving(node.material_override) else null
			var op_count := ops.size() if _profile_snapshot else 0
			var slot_at := Time.get_ticks_usec() if _profile_snapshot else 0
			var updated := _update_slot(ops, id, mesh, frame, look, next_frame, weight, wind, node.global_transform)
			if _profile_snapshot:
				var slot_us := Time.get_ticks_usec() - slot_at
				snapshot_profile_us.update_slot += slot_us
				snapshot_profile_us.model_update_slot += slot_us
				snapshot_profile_counts.update_slot += 1
				snapshot_profile_counts.model_slot_calls += 1
				if ops.size() == op_count: snapshot_profile_counts.model_slot_noops += 1
			if not updated: continue
			entry_live[id] = true
			entries.append([id, node.global_transform])
			entry_nodes.append(node)
		if _profile_snapshot: snapshot_profile_us.model_parts += Time.get_ticks_usec() - parts_at
		var assembly_at := Time.get_ticks_usec() if _profile_snapshot else 0
		live.merge(entry_live)
		if holdable:
			if _profile_snapshot: snapshot_profile_counts.model_state_rebuilds += 1
			var nodes := []
			var states := []
			for node: MeshInstance3D in model.parts.values():
				nodes.append(node)
				states.append_array([node.mesh, node.material_override, node.visible])
			var before: Array = _held_models.get(model_id, [])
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
		# Read anew this frame (likely to change again): traced as moving.
		instances.append_array(entries)
		if map_object:
			var ids := []
			for entry: Array in entries: ids.append(entry[0])
			animated_now[model_id] = [_snapshot_serial, entry_nodes, ids, entry_live]
		if _profile_snapshot: snapshot_profile_us.model_assembly += Time.get_ticks_usec() - assembly_at
	_held_models = held_now
	_animated_reads = animated_now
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
	# All surviving slots now describe the actual trace region. Repair
	# cached fallbacks only after stale holders have released their layers.
	if _retry_layers_pending: _retry_layers(ops)
	if _profile_snapshot:
		snapshot_profile_us.stale_slots = Time.get_ticks_usec() - stage_at
		stage_at = Time.get_ticks_usec()
	var sun_on := is_instance_valid(_sun) and _sun.is_visible_in_tree() and _sun.light_energy > 0.0
	var sun := _sun.light_color.srgb_to_linear() * _sun.light_energy if sun_on else Color.BLACK
	var ambient := _env.ambient_light_color.srgb_to_linear() * _env.ambient_light_energy if _env != null else Color.BLACK
	var toward := _sun.global_transform.basis.z.normalized() if is_instance_valid(_sun) else Vector3.UP
	var reconstruction := _ray_reconstruction()
	var gain := float(_env.get_meta(ELDayNight.LIGHT_GAIN, 1.0)) if _env != null else 1.0
	var arena_local := _arena.edge_world_to_local if _arena != null else Transform3D.IDENTITY
	var source_light := PackedVector3Array([Vector3(sun.r, sun.g, sun.b), Vector3(ambient.r, ambient.g, ambient.b), toward, Vector3.ONE * gain])
	if lighting_changed(_light_seen, source_light): _effect.reset_history()
	_light_seen = source_light
	var lights := _effect_lights(delta)
	var secondary_lights := _secondary_lights()
	if _profile_snapshot:
		snapshot_profile_us.lights = Time.get_ticks_usec() - stage_at
		stage_at = Time.get_ticks_usec()
	_effect.submit(ops, instances, {
		"profile": _profile_snapshot,
		"statics": _static_entries,
		"static_version": _static_version,
		"groups": groups,
		"held_list": _held_list,
		"lights": lights,
		"secondary_lights": secondary_lights,
		"sun_direction": Vector4(toward.x, toward.y, toward.z, SUN_RADIUS),
		"sun_color": Vector4(sun.r, sun.g, sun.b, 1.0 if sun_on else 0.0),
		"ambient": Vector4(ambient.r, ambient.g, ambient.b, _arena.light_limit if _arena != null else 1000.0),
		"lighting_view": lighting_view,
		"sky_light": float(settings.values.get("sky_light", 1.0)) if settings != null else 1.0,
		"backdrop": _arena.backdrop_colour if _arena != null else Color.BLACK,
		"time_of_day": Vector4(gain, gain, gain, gain),
		"map_lighting": _root is ELAdventureScene,
		"arena_edge": _arena.edge_parameters if _arena != null else Vector4.ZERO,
		"arena_local_x": Vector4(arena_local.basis.x.x, arena_local.basis.y.x, arena_local.basis.z.x, arena_local.origin.x),
		"arena_local_z": Vector4(arena_local.basis.x.z, arena_local.basis.y.z, arena_local.basis.z.z, arena_local.origin.z),
		"map_lava": _map_lava_frame(),
		"bounces": clampi(int(settings.values.get("light_bounces", 2)), 1, 4) if settings != null else 2,
		"ray_reconstruction": reconstruction,
		"ray_reconstruction_trusted": _ray_reconstruction_trusted(reconstruction)})
	ray_reconstruction_report = _effect.reconstruction_report()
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

## Whether a held map object still shows what was read: the same place and
## pose and, when `parts`, part by part the same mesh, material and visibility
## (every part hangs from the model itself, which the caller found visible).
func _still_held(model: ELModel, held: Array, parts: bool) -> bool:
	if held[1] != model.sample_count or held[0] != model.global_transform: return false
	if not parts: return true
	var nodes: Array = held[2]
	if nodes.size() != model.parts.size(): return false
	var states: Array = held[3]
	var k := 0
	for node: Variant in nodes:
		if not is_instance_valid(node): return false
		var part := node as MeshInstance3D
		if part.mesh != states[k] or part.material_override != states[k + 1] or part.visible != states[k + 2]: return false
		k += 3
	return true

## Reads the budget (limits_report) and, with --path-tracing-stats, prints it.
func _update_limits() -> void:
	var report := _effect.limits()
	var held := {}
	var missing := {}
	var fallback_bindings := 0
	for slot: Dictionary in _slots.values():
		for layer: int in slot.get("layers", []):
			if layer >= 0: held[layer] = true
		var second: Texture2D = slot.look.get("emission_texture") if (int(slot.look.get("flags", 0)) & SURFACE_EMISSION) != 0 else slot.look.get("metal_texture")
		var keys := [[slot.look.texture, bool(slot.look.get("solid", false))], [second, false]]
		for i in 2:
			if keys[i][0] != null and int(slot.layers[i]) < 0:
				missing[keys[i]] = true
				fallback_bindings += 1
	report.layers = {"used": held.size(), "allocated": _next_layer - _free_layers.size(), "capacity": LAYERS}
	report.textures = _layer_counts.duplicate()
	# without_layer counts historical attempts/displacements. These two
	# report current live fallbacks, including repairs in this snapshot.
	report.textures.active_without_layer = missing.size()
	report.textures.active_fallback_bindings = fallback_bindings
	limits_report = report
	if not OS.get_cmdline_user_args().has("--path-tracing-stats") or report.is_empty() or not report.has("vertices"): return
	var line := "PTLIMITS"
	for name: String in ["vertices", "corners", "normals", "objects", "layers"]:
		var part: Dictionary = report[name]
		line += " %s=%d/%d/%d" % [name, part.used, part.allocated, part.capacity]
	line += " rebuilds=%d skipped=%d over_budget=%d textures=%d evicted=%d given_up=%d without_layer=%d" % [report.rebuilds, report.skipped,
		report.skipped_over_budget, report.textures.textures, report.textures.evicted, report.textures.given_up, report.textures.without_layer]
	print(line)

## DLSS Ray Reconstruction replaces the tracer's own smoothing: chosen, with
## DLSS upscaling rendering on an engine that takes the guides, and the
## ordinary picture shown (not the light view or the debug view).
func _ray_reconstruction() -> bool:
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
func _update_slot(ops: Array, id: int, mesh: Mesh, frame: int, look: Dictionary, next_frame := -1, weight := 0.0, wind: ShaderMaterial = null, transform := Transform3D.IDENTITY, wind_sample: Array = []) -> bool:
	var slot: Dictionary = _slots.get(id, {})
	# A generic update must revalidate any tracked batch's phase-only path.
	_invalidate_wind_owner(slot, id)
	var data := _arrays(mesh)
	if data.is_empty(): return false
	var vertices: PackedVector3Array = data.vertex
	if slot.is_empty() or slot.mesh != mesh or slot.look != look:
		if not slot.is_empty(): _retry_layers_pending = true
		var material := _material(look)
		# Records of slots whose texture gave its layer up here, in order.
		ops.append_array(_layer_ops)
		_layer_ops.clear()
		var record: PackedByteArray = material[0]
		var flags: int = material[1]
		var geometry_flags := SURFACE_ARENA_SCENERY
		if slot.is_empty() or slot.mesh != mesh or (slot.flags & geometry_flags) != (flags & geometry_flags):
			var normals := PackedByteArray()
			if (flags & SURFACE_ARENA_SCENERY) != 0:
				normals = _secondary_corner_normals(mesh, data.index)
			ops.append(["define", id, vertices.size(), data.index.to_byte_array(), data.uv.to_byte_array(), normals])
			if _profile_snapshot and _profile_model_stage: snapshot_profile_counts.model_define_ops += 1
			slot = {}
		ops.append(["material", id, record])
		if _profile_snapshot and _profile_model_stage: snapshot_profile_counts.model_material_ops += 1
		slot.look = look
		slot.flags = flags
		slot.layers = material[2]
		slot.mesh = mesh
		_slots[id] = slot
	var pose := Vector3(frame, next_frame, weight)
	if wind != null and wind_sample.is_empty():
		wind_sample = [wind.get_shader_parameter("tree_phase"), wind.get_shader_parameter("tree_amount"), wind.get_meta(ELTreeWind.ROOT)]
	var wind_pose := [wind_sample[0], wind_sample[1], wind_sample[2], transform] if wind != null else []
	var previous_wind: Array = slot.get("wind_pose", [])
	if slot.get("pose") != pose or previous_wind != wind_pose:
		# Keep the unbent pose in the existing source buffer. Wind-only frames
		# change constants, not vertices; the indexed-corner GPU pass applies
		# the same world-space bend before rebuilding this placement's BLAS.
		var positions := PackedByteArray()
		if slot.get("pose") != pose:
			var source: PackedVector3Array = vertices if frame < 0 else mesh.get_meta("morph_positions")[frame]
			var blended := false
			if next_frame >= 0 and weight > 0.0:
				var blend_at := Time.get_ticks_usec() if _profile_snapshot else 0
				# Match the raster mesh's normalized blend between the two frames.
				var next: PackedVector3Array = mesh.get_meta("morph_positions")[next_frame]
				if NATIVE:
					positions = blend_positions(source, next, weight)
					blended = true
				else:
					source = source.duplicate()
					for i in source.size(): source[i] = source[i].lerp(next[i], weight)
				if _profile_snapshot:
					snapshot_profile_us.morph_blend += Time.get_ticks_usec() - blend_at
					snapshot_profile_counts.morph_vertices += source.size()
					if _profile_model_stage:
						_profile_model_blends.append([mesh.get_instance_id(), frame, next_frame, weight, source.size()])
			if not blended: positions = source.to_byte_array()
		var wind_at := Time.get_ticks_usec() if _profile_snapshot else 0
		var parameters: PackedByteArray = slot.get("wind_parameters", PackedByteArray())
		if parameters.size() == 80 and wind_pose.is_empty() and previous_wind.is_empty():
			pass # An ordinary morph retains the immutable no-wind constants.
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
			snapshot_profile_counts.pose_bytes += positions.size()
			if wind != null: snapshot_profile_counts.wind_vertices += vertices.size()
		ops.append(["pose", id, positions, parameters])
		if _profile_snapshot and _profile_model_stage: snapshot_profile_counts.model_pose_ops += 1
		slot.pose = pose
		slot.wind_pose = wind_pose
		slot.wind_parameters = parameters
	return true

## The compiled helpers (native/el_path_trace.c) where the library loads;
## the GDScript beside each call is the reference and the fallback.
static var NATIVE := ClassDB.class_exists(&"ELNativePathTrace")

## Two morph frames blended as Vector3.lerp does, as float32 xyz bytes.
static func blend_positions(from: PackedVector3Array, to: PackedVector3Array, weight: float) -> PackedByteArray:
	if NATIVE: return ClassDB.class_call_static(&"ELNativePathTrace", &"blend", from.to_byte_array(), to.to_byte_array(), weight)
	var result := from.duplicate()
	for i in result.size(): result[i] = result[i].lerp(to[i], weight)
	return result.to_byte_array()

## The trailing 80 bytes of EXPAND's 96-byte push constant: three model
## rows, world-space root/amount, phase/padding. No additional GPU buffer.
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
	var cycle := []
	var active_groups := 0
	var membership_changed := false
	for node: MultiMeshInstance3D in _wind_nodes:
		var checks_at := Time.get_ticks_usec() if _profile_snapshot else 0
		if not is_instance_valid(node) or not node.is_visible_in_tree(): continue
		var material := node.material_override as ShaderMaterial
		if material == null: continue
		var sample := _wind_sample(material)
		if not sample.moving: continue
		var multimesh := node.multimesh
		var visible_count := multimesh.visible_instance_count
		var count := multimesh.instance_count if visible_count < 0 else visible_count
		var node_id := node.get_instance_id()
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
				ops.append(["wind_phase", held.ids, held.group[1], sample.phase])
				held.phase = sample.phase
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
				admitted.append(placed)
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
			ops.append(["wind_members", member_ids, _held_version, sample.phase])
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
		ops.append(["wind_phase", held.ids, held.group[1], phase])
		held.phase = phase
		if _profile_snapshot:
			snapshot_profile_counts.wind_phase_ops += 1
			snapshot_profile_counts.wind_fast_poses += held.ids.size()
			snapshot_profile_counts.wind_vertices += held.vertices * held.ids.size()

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

func _invalidate_wind_owner(slot: Dictionary, id: int) -> void:
	if slot.has("wind_owner"):
		var held: WindBatch = _wind_placements.get(slot.wind_owner)
		if held != null and held.live.has(id): held.group = []

func _forget_snapshot_slot(id: int) -> void:
	_invalidate_wind_owner(_slots.get(id, {}), id)
	_slots.erase(id)

func _clear_snapshot_slots() -> void:
	_slots.clear()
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
		var placed := [ids[i], transform]
		if multimesh.use_colors: placed.append(roundi(multimesh.get_instance_color(i).r * 255.0))
		rows.append(placed)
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


static func _secondary_corner_normals(mesh: Mesh, indices: PackedInt32Array) -> PackedByteArray:
	var normals: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
	var corners := PackedVector3Array()
	corners.resize(indices.size())
	for corner in indices.size():
		corners[corner] = normals[indices[corner]]
	return corners.to_byte_array()

## A surface's material record, its flags (with SURFACE_ALPHA where its
## texture's alpha cuts) and the two layers it samples: [record, flags, layers].
## A texture left without a layer (the array is full) is traced in its
## average colour and keeps its alpha classification, though without texels
## to test its cut is traced solid (cutouts take layers first, see _layer).
func _material(look: Dictionary) -> Array:
	var flags: int = look.get("flags", 0)
	var texture: Texture2D = look.texture
	var albedo := _layer(texture, look.get("solid", false))
	var cutoff: float = look.get("cutoff", 0.0)
	if cutoff > 1.0 or (cutoff > 0.0 and albedo[1]) or (flags & SURFACE_SOFT_EMITTER) != 0:
		flags |= SURFACE_ALPHA
	# Metal has no emission: that layer carries where its texels are metal.
	var second_texture: Texture2D = look.get("emission_texture") if (flags & SURFACE_EMISSION) != 0 else look.get("metal_texture")
	var second := _layer(second_texture)
	var shown := look.duplicate()
	if albedo[0] < 0 and texture != null:
		var average := _average(texture, look.get("solid", false))
		var tint: Color = look.get("tint", Color.WHITE)
		shown.tint = Color(tint.r * average.r, tint.g * average.g, tint.b * average.b, tint.a)
		# Metal judged from texel colours has none to judge: diffuse instead.
		if (flags & SURFACE_METAL) != 0 and second[0] < 0: flags &= ~SURFACE_METAL
	if second[0] < 0 and second_texture != null and (flags & SURFACE_EMISSION) != 0:
		var average := _average(second_texture, false)
		var emission: Color = look.get("emission", Color.BLACK)
		if (flags & SURFACE_EMISSION_MULTIPLY) != 0:
			shown.emission = Color(emission.r * average.r, emission.g * average.g, emission.b * average.b)
			flags &= ~SURFACE_EMISSION_MULTIPLY
		else:
			shown.emission = Color(emission.r + average.r, emission.g + average.g, emission.b + average.b)
	return [_material_record(shown, albedo[0], second[0], flags), flags, [albedo[0], second[0]]]

static func _material_record(look: Dictionary, layer: int, emission_layer: int, flags: int) -> PackedByteArray:
	var tint: Color = look.get("tint", Color.WHITE)
	var emission: Color = look.get("emission", Color.BLACK)
	var uv: Vector4 = look.get("uv", Vector4(1, 1, 0, 0))
	# The render thread fills the first corner. The remaining fields match Slot
	# in the ray shaders, with all vectors aligned to 16 bytes.
	var record := PackedInt32Array([0, layer, flags, emission_layer]).to_byte_array()
	record.append_array(PackedFloat32Array([
		tint.r, tint.g, tint.b, look.get("opacity", look.get("cutoff", 0.0)),
		emission.r, emission.g, emission.b, look.get("emission_energy", 0.0),
		uv.x, uv.y, uv.z, uv.w]).to_byte_array())
	return record

## Unmoving scenery (instanced map objects, the map's ground): its placements
## are gathered on each scan and sent only when they change.
func _scan_statics(ops: Array) -> void:
	var ground := []
	var objects := []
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
		if node is MultiMeshInstance3D:
			var multimesh: MultiMesh = node.multimesh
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
		if cached.is_empty() or cached[0] != node.global_transform or cached[1] != count or cached[3] != placement:
			var placed := []
			if node is MultiMeshInstance3D:
				var multimesh: MultiMesh = node.multimesh
				for i in count:
					var transform := multimesh.get_instance_transform(i)
					# The adventure map hides undiscovered objects with zero scale.
					if transform.basis == Basis.from_scale(Vector3.ZERO): continue
					var placement_row := [id, node.global_transform * transform]
					if fog_colours: placement_row.append(roundi(multimesh.get_instance_color(i).r * 255.0))
					placed.append(placement_row)
			else:
				placed.append([id, node.global_transform])
			cached = [node.global_transform, count, placed, placement]
			_static_cache[id] = cached
		if node is MultiMeshInstance3D and node.get_parent() is ELAdventureScene: objects.append_array(cached[2])
		else: ground.append_array(cached[2])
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
	for row: Array in entries: wanted[row[0]] = true
	var live := {}
	for node: GeometryInstance3D in _static_nodes:
		if not is_instance_valid(node) or not node.is_visible_in_tree(): continue
		var id := node.get_instance_id()
		if not wanted.has(id): continue
		# A region cut admits only newly seen batches. The normal scan still
		# refreshes in-place material edits, without allocating map-wide art.
		if refresh or not _slots.has(id):
			var look := _surface(node)
			var mesh: Mesh = node.multimesh.mesh if node is MultiMeshInstance3D else (node as MeshInstance3D).mesh
			if look.is_empty() or mesh == null or not _update_slot(ops, id, mesh, -1, look): continue
		live[id] = true
	_static_live = live
	entries = entries.filter(func(row: Array) -> bool: return live.has(row[0]))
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
	low = ((low - Vector2.ONE * TRACE_MARGIN) / TRACE_STEP).floor() * TRACE_STEP
	high = ((high + Vector2.ONE * TRACE_MARGIN) / TRACE_STEP).ceil() * TRACE_STEP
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
				if label == "Path trace begin": begin = rd.get_captured_timestamp_gpu_time(t)
				elif label == "Path trace end" and begin >= 0:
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

## The effects' light: each glowing particle system as one soft source, and
## the effects' own point lights. Only transparent additive models keep their
## raster light while the opaque pass traces it. Returns packed place/colour pairs.
func _effect_lights(delta := 0.0) -> PackedFloat32Array:
	var found := []
	var figure := []
	var part_at := Time.get_ticks_usec() if _profile_snapshot else 0
	var glows := _effects.glow_sources(ELCombatEffects.TRACED_SPELL_GLOW, false) if is_instance_valid(_effects) else []
	# One effect splits into patches; close ones are one source of light, as
	# the raster lamps already see them. Fewer, stronger lights make the one
	# shadow ray a pixel spends on them land on the light that matters.
	glows = ELGlowLights.merged(glows, SPELL_MERGE)
	if _profile_snapshot: snapshot_profile_us.lights_battle = Time.get_ticks_usec() - part_at
	var battle := glows.size()
	# The map's glows light as lamps do, where they are (no battle ground to
	# hang them over).
	var merged_now := {}
	_map_glow_age += delta
	var refresh := _map_glow_age >= MAP_GLOW_SECONDS or delta <= 0.0
	if refresh: _map_glow_age = 0.0
	for source: ELAdventureEffects in _adventure_effects:
		if not is_instance_valid(source): continue
		var raw_at := Time.get_ticks_usec() if _profile_snapshot else 0
		var merged: Variant = _merged_glows.get(source)
		if refresh or merged == null: merged = ELGlowLights.merged(source.glow_sources(false, true))
		merged_now[source] = merged
		glows.append_array(merged)
		var carried_at := Time.get_ticks_usec() if _profile_snapshot else 0
		var carried := source.glow_sources(true)
		if _profile_snapshot:
			snapshot_profile_us.lights_carried = int(snapshot_profile_us.get("lights_carried", 0)) + Time.get_ticks_usec() - carried_at
			snapshot_profile_counts.lights_carried = carried.size()
		if not carried.is_empty(): glows.append_array(ELGlowLights.merged(carried))
		if _profile_snapshot:
			snapshot_profile_us.lights_map_sources = int(snapshot_profile_us.get("lights_map_sources", 0)) + Time.get_ticks_usec() - raw_at
			snapshot_profile_counts.lights_map_effects = source.effects.size()
	_merged_glows = merged_now
	if _profile_snapshot:
		snapshot_profile_us.lights_glow = Time.get_ticks_usec() - part_at
		part_at = Time.get_ticks_usec()
	var spells := []
	for index in glows.size():
		var glow: Array = glows[index]
		var colour: Vector3 = glow[2] * GLOW_STRENGTH
		var peak := maxf(colour.x, maxf(colour.y, colour.z))
		var steady: bool = glow.size() > 3 and glow[3]
		var kind := int(glow[4]) if glow.size() > 4 else 0
		var extent := clampf(glow[1], 0.1, 3.0)
		var fire: bool = not steady and kind == 0 and glow.size() > 5 and glow[5]
		if not steady and kind == 0 and index < battle:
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
	found.append_array(_steady_lights(spells, _spell_lights, delta, SPELL_SETTLING, SPELL_FADE))
	found.append_array(_steady_figure_lights(figure, delta))
	if _profile_snapshot:
		snapshot_profile_us.lights_shape = Time.get_ticks_usec() - part_at
		snapshot_profile_counts.lights_glows = glows.size()
		part_at = Time.get_ticks_usec()
	var authored := []
	if is_instance_valid(_effects):
		for item: Dictionary in _effects.lights:
			if item.active: _authored_lamp(item.node, authored)
	var frustum: Array[Plane] = []
	if is_instance_valid(_camera): frustum = _camera.get_frustum()
	for source: ELAdventureEffects in _adventure_effects:
		if not is_instance_valid(source): continue
		for item: Dictionary in source._spec_lights.values(): _authored_lamp(item.node, authored, frustum, true)
		for omni: OmniLight3D in source.lights.values(): _authored_lamp(omni, authored, frustum)
	if is_instance_valid(_root) and _root is ELAdventureScene:
		for omni: OmniLight3D in _root.object_lights.lamps: _authored_lamp(omni, authored, frustum)
	if _profile_snapshot:
		snapshot_profile_us.lights_authored = Time.get_ticks_usec() - part_at
		snapshot_profile_counts.lights_authored = authored.size()
	# Large maps may contain more authored lamps than the ray budget. Keep
	# those nearest the camera, and never write past the fixed light buffer.
	if authored.size() > LIGHT_LIMIT:
		var eye := _camera.global_position if is_instance_valid(_camera) else Vector3.ZERO
		authored.sort_custom(func(a: Array, b: Array) -> bool: return (a[0] as Vector3).distance_squared_to(eye) < (b[0] as Vector3).distance_squared_to(eye))
		authored.resize(LIGHT_LIMIT)
	# Preserve authored light keys before filling the budget with inferred glow.
	var glow_limit := maxi(LIGHT_LIMIT - authored.size(), 0)
	if found.size() > glow_limit:
		found.sort_custom(func(a, b): return a[2].length_squared() > b[2].length_squared())
		found.resize(glow_limit)
	found.append_array(authored)
	var data := PackedFloat32Array()
	for light: Array in found:
		var p: Vector3 = light[0]
		var c: Vector3 = light[2]
		data.append_array([p.x, p.y, p.z, light[1], c.x, c.y, c.z, light[3]])
	return data

## The native map lamps also light the ground through a raster overlay.
## During PT both raster contributions are suppressed: these actual sources
## illuminate the traced ground and figures independently of time of day.
## A map node's lamp (`node`) lights the figures round it as its raster lamp
## does, evenly through its reach; the terrain itself still adds it to the
## ground in display space, under the mist, as the original does. Traced, a
## dark blue or violet lamp hardly showed on sunlit ground (#457). The ray
## program knows such a lamp by its negative reach (see node_lamp there).
func _authored_lamp(omni: OmniLight3D, sources: Array, frustum: Array[Plane] = [], node := false) -> void:
	if not is_instance_valid(omni): return
	if not omni.has_meta("cull_mask"):
		# Scripted lights can be created/freed repeatedly without leaving PT.
		# Reclaim their dead restoration entries when a new lamp is registered.
		for i in range(_raster_lamps.size() - 1, -1, -1):
			if not is_instance_valid(_raster_lamps[i]): _raster_lamps.remove_at(i)
		omni.set_meta("cull_mask", omni.light_cull_mask)
		omni.light_cull_mask &= ELCombatEffects.LIT_ADDITIVE_LAYER
		_raster_lamps.append(omni)
	# Native particle glow already supplies the ray light. Its pooled raster
	# lamp still needs suppression/restoration, but must not be added twice.
	if omni.get_meta(ELAdventureObjectLights.INFERRED_GLOW, false): return
	if not omni.is_visible_in_tree() or omni.light_energy <= 0.0: return
	for plane: Plane in frustum:
		if plane.distance_to(omni.global_position) > omni.omni_range: return
	var c := omni.light_color.srgb_to_linear() * omni.light_energy
	sources.append([omni.global_position, 0.15, Vector3(c.r, c.g, c.b), -omni.omni_range if node else omni.omni_range])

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
	var blend := 1.0 - exp(-delta / smoothing) if delta > 0.0 else 1.0
	var slow := 1.0 - exp(-delta / fade) if delta > 0.0 else 1.0
	var left := held.duplicate()
	var result := []
	for light: Array in lights:
		var nearest := -1
		for i in left.size():
			# A spell's fire (negative reach) only follows a fire.
			if (left[i][3] < 0.0) != (light[3] < 0.0): continue
			var d: float = left[i][0].distance_to(light[0])
			if d < FIGURE_MATCH and (nearest < 0 or d < left[nearest][0].distance_to(light[0])): nearest = i
		if nearest >= 0:
			var last: Array = left[nearest]
			left.remove_at(nearest)
			light = [last[0].lerp(light[0], blend), lerpf(last[1], light[1], blend), last[2].lerp(light[2], blend), lerpf(last[3], light[3], blend)]
		result.append(light)
	for last: Array in left:
		var colour: Vector3 = last[2].lerp(Vector3.ZERO, slow)
		if maxf(colour.x, maxf(colour.y, colour.z)) > 0.01: result.append([last[0], last[1], colour, last[3]])
	held.assign(result)
	return result

func _secondary_lights() -> PackedFloat32Array:
	return _effects.secondary_light_sources() if is_instance_valid(_effects) else PackedFloat32Array()

## Bloom on the scene's environment and HDR glowing particles while tracing
## (ELEffectLook); the bloom preference decides again when it stops.
func _bloom(on: bool) -> void:
	if _env == null:
		if is_instance_valid(_effects): _effects.set_glow(ELEffectLook.EFFECT_HDR if on or ELEffectLook.bloom else 1.0)
		return
	if on: _env.set_meta(ELEffectLook.TRACED, true)
	elif _env.has_meta(ELEffectLook.TRACED): _env.remove_meta(ELEffectLook.TRACED)
	ELEffectLook.sync(_env, _effects)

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
		var emitting := base.emission_enabled and base.emission_energy_multiplier > 0.0
		var soft := (fullbright or emitting) and base.blend_mode == BaseMaterial3D.BLEND_MODE_MIX and (effect or base.transparency in [
			BaseMaterial3D.TRANSPARENCY_ALPHA, BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS])
		if not soft and base.transparency not in [BaseMaterial3D.TRANSPARENCY_DISABLED, BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR]: return {}
		var look := {"texture": base.albedo_texture, "tint": base.albedo_color.srgb_to_linear(),
			"uv": Vector4(base.uv1_scale.x, base.uv1_scale.y, base.uv1_offset.x, base.uv1_offset.y),
			"flags": 0 if base.texture_repeat else SURFACE_CLAMP_UV}
		match base.cull_mode:
			BaseMaterial3D.CULL_BACK: look.flags |= SURFACE_PRIMARY_CULL_BACK
			BaseMaterial3D.CULL_FRONT: look.flags |= SURFACE_PRIMARY_CULL_FRONT
		var cutout := base.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		if cutout:
			look.cutoff = base.alpha_scissor_threshold / maxf(base.albedo_color.a, 0.000001)
		if fullbright: look.flags |= SURFACE_FULLBRIGHT
		elif base.metallic > 0.0:
			look.flags |= SURFACE_METAL
			look.metal_texture = base.metallic_texture
		if painted: look.flags |= SURFACE_UNLIT_SHADOWED
		if soft:
			if base.albedo_color.a <= 0.0: return {}
			look.flags |= SURFACE_SOFT_EMITTER
			if cutout: look.flags |= SURFACE_SOFT_CUTOUT
			else: look.opacity = base.albedo_color.a
		if base.emission_enabled and base.emission_energy_multiplier > 0.0:
			look.flags |= SURFACE_EMISSION
			if base.emission_operator == BaseMaterial3D.EMISSION_OP_MULTIPLY: look.flags |= SURFACE_EMISSION_MULTIPLY
			look.emission = base.emission.srgb_to_linear()
			look.emission_energy = base.emission_energy_multiplier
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
			result = {"vertex": vertex, "index": index, "uv": uv}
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
func _layer(texture: Texture2D, solid := false) -> Array:
	if texture == null: return [-1, false]
	var key := [texture, solid]
	if _layers.has(key):
		var known: Array = _layers[key]
		if known[0] >= 0: _pinned[known[0]] = true
		else: _retry_layers_pending = true
		return known
	_layer_counts.textures += 1
	var entry := [-1, false]
	var image := _layer_image(texture, solid)
	if image != null:
		var alpha := image.detect_alpha() != Image.ALPHA_NONE
		var layer := _free_layer(alpha)
		entry = [layer, alpha]
		if layer >= 0:
			if not image.has_mipmaps(): image.generate_mipmaps()
			_layer_keys[layer] = key
			_pinned[layer] = true
			_effect.queue_layer(layer, image.get_data())
		else:
			_layer_counts.without_layer += 1
			_retry_layers_pending = true
	_layers[key] = entry
	return entry

## Retry only after the snapshot's live set is complete. Known failed keys
## stay non-allocating in _layer: alpha displacement calls _material while
## its chosen layer is still being transferred, so an implicit retry there
## would recursively steal/reuse that same layer. Here only genuinely free
## layers may be reused, and no pixels are read while the array is full.
func _retry_layers(ops: Array) -> void:
	_retry_layers_pending = false
	if _layer_counts.without_layer == 0: return
	var missing := {}
	var affected := {}
	for id: int in _slots:
		var slot: Dictionary = _slots[id]
		var look: Dictionary = slot.look
		var second: Texture2D = look.get("emission_texture") if (int(look.get("flags", 0)) & SURFACE_EMISSION) != 0 else look.get("metal_texture")
		var keys := [[look.texture, bool(look.get("solid", false))], [second, false]]
		for i in 2:
			if keys[i][0] == null or int(slot.layers[i]) >= 0: continue
			missing[keys[i]] = true
			affected[id] = true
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
			_pinned[known[0]] = true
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
		if not image.has_mipmaps(): image.generate_mipmaps()
		_layers[key] = [layer, known[1]]
		_layer_keys[layer] = key
		_pinned[layer] = true
		_effect.queue_layer(layer, image.get_data())
		_layer_counts.recovered += 1
		repaired[key] = true
	if not repaired.is_empty():
		for id: int in affected:
			var slot: Dictionary = _slots[id]
			var material := _material(slot.look)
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
		var average := _average_of(image)
		image = Image.create(LAYER_SIZE, LAYER_SIZE, false, Image.FORMAT_RGBA8)
		image.fill(average)
	else:
		image.resize(LAYER_SIZE, LAYER_SIZE, Image.INTERPOLATE_BILINEAR)
	return image

## An RGBA8 image's average colour (as stored, opaque).
static func _average_of(image: Image) -> Color:
	var small := image.duplicate() as Image
	if small.has_mipmaps(): small.clear_mipmaps()
	small.resize(16, 16, Image.INTERPOLATE_BILINEAR)
	small.resize(1, 1, Image.INTERPOLATE_BILINEAR)
	var average := small.get_pixel(0, 0)
	average.a = 1.0
	return average

## A texture's average colour in linear light, for tracing it without a layer.
func _average(texture: Texture2D, solid: bool) -> Color:
	var key := [texture, solid]
	if not _averages.has(key):
		var image := _layer_image(texture, solid)
		_averages[key] = _average_of(image).srgb_to_linear() if image != null else Color.WHITE
	return _averages[key]

## A layer for a new texture: unused, else one no slot holds any more, else
## (for a texture whose alpha cuts) one holding a texture that does not cut.
## -1 when there is none.
func _free_layer(alpha: bool) -> int:
	if _next_layer < LAYERS:
		_next_layer += 1
		_layer_keys.resize(LAYERS)
		return _next_layer - 1
	if not _free_layers.is_empty(): return _free_layers.pop_back()
	var held := _pinned.duplicate()
	for slot: Dictionary in _slots.values():
		for layer: int in slot.get("layers", []):
			if layer >= 0: held[layer] = true
	for layer in LAYERS:
		if held.has(layer): continue
		_layers.erase(_layer_keys[layer])
		_layer_keys[layer] = null
		_layer_counts.evicted += 1
		# Any other unheld layer is free as well.
		for other in range(layer + 1, LAYERS):
			if held.has(other) or _layer_keys[other] == null: continue
			_layers.erase(_layer_keys[other])
			_layer_keys[other] = null
			_free_layers.append(other)
			_layer_counts.evicted += 1
		return layer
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
		var material := _material(slot.look)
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

func _reset() -> void:
	_texture_revision = ELIconUpscale.texture_revision
	_figure_lights.clear()
	_spell_lights.clear()
	_clear_snapshot_slots()
	_layers.clear()
	_next_layer = 0
	_layer_keys.clear()
	_free_layers.clear()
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
	if _effect != null: _effect.release()


## First-fit ranges of a fixed-size buffer (vertices, corners). Freed ranges
## merge with their free neighbours, and a range ending at the top lowers it,
## so a scene whose objects come and go keeps reusing the same space.
class Ranges extends RefCounted:
	var capacity := 0
	## Units held by live ranges.
	var used := 0
	## The end of the highest live range.
	var high := 0
	var _holes: Array[Vector2i] = []   # free [start, size] below `high`, by start

	func _init(units: int) -> void:
		capacity = units

	func clear() -> void:
		used = 0
		high = 0
		_holes.clear()

	## The start of `size` free units, or -1 when no free run is that long.
	func allocate(size: int) -> int:
		if size <= 0: return 0
		for i in _holes.size():
			var hole := _holes[i]
			if hole.y < size: continue
			if hole.y == size: _holes.remove_at(i)
			else: _holes[i] = Vector2i(hole.x + size, hole.y - size)
			used += size
			return hole.x
		if high + size > capacity: return -1
		var start := high
		high += size
		used += size
		return start

	func release(start: int, size: int) -> void:
		if size <= 0: return
		used -= size
		var at := 0
		while at < _holes.size() and _holes[at].x < start: at += 1
		var hole := Vector2i(start, size)
		# Merge with the free run after it, then the one before it.
		if at < _holes.size() and hole.x + hole.y == _holes[at].x:
			hole.y += _holes[at].y
			_holes.remove_at(at)
		if at > 0 and _holes[at - 1].x + _holes[at - 1].y == hole.x:
			at -= 1
			hole = Vector2i(_holes[at].x, _holes[at].y + hole.y)
			_holes.remove_at(at)
		if hole.x + hole.y >= high: high = hole.x
		else: _holes.insert(at, hole)

	## Whether `size` more units would fit once the live ranges were packed.
	func fits_packed(size: int) -> bool:
		return used + size <= capacity

	func largest_free() -> int:
		var best := capacity - high
		for hole in _holes: best = maxi(best, hole.y)
		return best

	func report() -> Dictionary:
		return {"used": used, "allocated": high, "capacity": capacity, "holes": _holes.size()}


## The render-thread half: owns every GPU resource and runs the passes.
class Effect extends CompositorEffect:
	const SHADERS := preload("res://src/render/path_trace_shaders.gd")
	# The dense two-castle map requests 1.35M vertices along its camera route.
	# Keep its full geometry; only the position/UV pools grow (+10 MiB).
	const VERTEX_CAPACITY := 3 << 19
	const CORNER_CAPACITY := 3 << 20
	const SLOT_CAPACITY := 8192
	const EXPAND_RECORD_BYTES := 96
	const EXPAND_LAYOUT_ENTRIES := 4
	# Header, lookup pairs, records, worst-case phase palette and one job
	# pair per64 corners, rounding each independent slot up.
	const EXPAND_BATCH_BYTES := 16 + SLOT_CAPACITY * (8 + EXPAND_RECORD_BYTES + 16) + (CORNER_CAPACITY / 64 + SLOT_CAPACITY) * 8
	const NORMAL_HEADER_BYTES := SLOT_CAPACITY * 4
	const SLOT_BYTES := 64
	const FRAME_BYTES := 416
	const DOUBLE_SIDED := RenderingDevice.ACCELERATION_STRUCTURE_INSTANCE_TRIANGLE_FACING_CULL_DISABLE_BIT
	const REBUILD_INTERVAL := 120
	## state(): the GPU side not tried yet, set up, or failed for good.
	const UNTRIED := 0
	const READY := 1
	const FAILED := -1
	const RELEASED := -2
	## Checks: "prepare" or "resize" makes that step fail as a GPU without
	## the memory would (--path-tracing-fail=...).
	static var test_failure := ""

	# Render-owned. Main-thread requests travel with their submitted frame.
	var history_reset := true
	# Main-owned staging: texture uploads precede that snapshot's mesh ops.
	# Reset boundaries also flush this staging even if no frame follows yet.
	var _pending_ops := []
	var _pending_history_reset := true
	var _closed := false
	var _mutex := Mutex.new()
	var _ops := []
	var _instances := []
	var _frame := {}
	# A geometry rebuild asked of the main thread (take_overflow).
	var _overflow := false
	var _stats := {}
	var _profiling := false
	var _profile_work := {}
	var _profile_report := {}

	func profile_report() -> Dictionary:
		_mutex.lock()
		var result := _profile_report.duplicate()
		_mutex.unlock()
		return result

	var _rd: RenderingDevice
	var _ready_state := UNTRIED   # written on the render thread under _mutex
	# The programs' SPIR-V by name, once compiled (under _mutex), the worker
	# task compiling them (-1 none), and whether _setup waits on the render thread.
	var _spirv := {}
	var _spirv_task := -1
	var _setup_queued := false
	var _failure := ""
	var _expand_shader := RID()
	var _expand_pipeline := RID()
	var _trace_shader := RID()
	var _trace_pipeline := RID()
	var _filter_shader := RID()
	var _filter_pipeline := RID()
	var _source := RID()
	var _source_uv := RID()
	var _indices := RID()
	var _corners := RID()
	var _corner_uv := RID()
	var _corner_normals := RID()
	var _normal_capacity := 0
	var _slot_buffer := RID()
	var _frame_buffer := RID()
	var _expand_batch_buffer := RID()
	var _expand_lookup := PackedInt32Array()
	# Render-owned bounded cache. Layouts contain numeric IDs and immutable
	# bytes only, never scene objects or RIDs. One phase entry per dirty slot
	# preserves even partial/legacy membership updates without shared state.
	var _expand_layouts: Array[Dictionary] = []
	var _expand_layout_bytes := 0
	var _expand_layout_serial := 0
	var _expand_bound_layout := -1
	var _light_buffer := RID()
	var _albedo := RID()
	var _linear := RID()
	var _nearest := RID()
	var _map_sampler := RID()
	var _map_fallback := RID()
	var _tlas := RID()
	var _sbt := RID()
	var _hit_range := 0
	var _tlas_capacity := 0
	var _images: Array[RID] = []   # light 0/1, guide 0/1, filter 0/1, primary surface, secondary, sun 0/1
	var _size := Vector2i.ZERO
	var _parity := 0
	var _frame_number := 0
	var _previous_view_projection := Projection.IDENTITY
	var _previous_camera := Vector3.ZERO
	# Allocation state. Corners index the index, corner, corner UV and corner
	# normal buffers alike (one entry per triangle corner).
	var _vertex_ranges := ELPathTracing.Ranges.new(VERTEX_CAPACITY)
	var _corner_ranges := ELPathTracing.Ranges.new(CORNER_CAPACITY)
	var _normal_ranges := ELPathTracing.Ranges.new(CORNER_CAPACITY)
	var _slots := {}   # id -> {index, vertex, first_index, corner, corners, vertices, normal, normals, blas, geometry}
	# Objects left out because the scene does not fit even packed: they keep
	# their raster light until the next rebuild. Warned about once a run.
	var _skipped := {}
	# Capacity rejections retain only their sizes, not geometry byte arrays.
	# A real resident release can make a still-live rejected mesh fit later.
	var _capacity_skips := {}   # id -> Vector3i(vertices, corners, normals)
	var _capacity_released := false
	var _skipped_total := 0
	var _warned := false
	# A rebuild packs the ranges again (the main thread sends every object
	# anew). Asked for when a define fits only once packed, at most once per
	# REBUILD_INTERVAL callbacks; one wanted sooner waits for it.
	var _rebuilds := 0
	var _rebuild_wanted := false
	var _callbacks := 0
	var _last_rebuild := -REBUILD_INTERVAL
	var _free_indices: Array[int] = []
	var _next_slot := 0
	var _dirty: Array[int] = []
	var _dirty_ids := {}   # membership only; _dirty preserves submission order
	var _pending_layers := []
	# Unmoving scenery: its entries and their reusable instance descriptions.
	var _statics := []
	var _static_version := -1
	var _static_dirty := true
	## Map object id -> [group version, its described instances].
	var _group_lists := {}
	## _static_list plus the held objects, for the held list numbered _steady_for.
	var _steady_list: Array[RDAccelerationStructureInstance] = []
	var _steady_for := -1
	var _static_list: Array[RDAccelerationStructureInstance] = []
	# DLSS Ray Reconstruction: the guide-writing composing program (compiled
	# on first use), its four guides at the internal size, and counters.
	var _rr_shader := RID()
	var _rr_pipeline := RID()
	var _rr_state := 0   # 0 untried, 1 ready, -1 failed
	var _rr_images: Array[RID] = []   # diffuse albedo, specular albedo, normal/roughness, hit distance
	var _rr_size := Vector2i.ZERO
	var _rr_was := false
	# The last frame went to Ray Reconstruction unsmoothed (trusted).
	var _rr_trusted_was := false
	var _rr_counts := {"requested": false, "submitted_frames": 0, "refused_frames": 0, "resets": 0, "guides_failed": false}

	func _init() -> void:
		effect_callback_type = EFFECT_CALLBACK_TYPE_POST_OPAQUE
		needs_normal_roughness = true
		enabled = false

	## Whether the GPU side is set up (main thread; UNTRIED, READY or FAILED).
	func state() -> int:
		_mutex.lock()
		var result := _ready_state
		_mutex.unlock()
		return result

	## Why the GPU side failed, or "".
	func failure() -> String:
		_mutex.lock()
		var result := _failure
		_mutex.unlock()
		return result

	## Main thread: one immutable packet in the RenderingServer command stream,
	## after this frame's scene writes and before its draw. Publishing straight
	## to the mailbox could feed the next main frame into the previous draw.
	func submit(ops: Array, instances: Array, frame: Dictionary) -> void:
		if _closed or state() == FAILED:
			_pending_ops = []
			return
		var pending := _pending_ops
		_pending_ops = []
		pending.append_array(ops)
		var reset := _pending_history_reset
		_pending_history_reset = false
		_enqueue_render(_accept_packet.bind(pending, instances, frame, reset))

	## Main thread; the next published frame owns this request.
	func reset_history() -> void:
		if not _closed: _pending_history_reset = true

	## Single submission seam also lets checks control command execution order.
	func _enqueue_render(command: Callable) -> void:
		RenderingServer.call_on_render_thread(command)

	## Render thread only. Callers must never mutate a published container.
	func _accept_packet(ops: Array, instances: Array, frame: Dictionary, reset: bool) -> void:
		_mutex.lock()
		if _ready_state not in [FAILED, RELEASED]:
			_ops.append_array(ops)
			_instances = instances
			_frame = frame
			if reset: history_reset = true
		_mutex.unlock()

	func queue_layer(layer: int, data: PackedByteArray) -> void:
		if not _closed and state() != FAILED: _pending_ops.append(["layer", layer, data])

	## `full`: everything, history included; otherwise the geometry only (the
	## objects are sent again right after it).
	func queue_reset(full := true) -> void:
		if _closed or state() == FAILED: return
		var pending := _pending_ops
		_pending_ops = []
		pending.append(["reset", full])
		if full: _pending_history_reset = true
		# A context switch can happen after its snapshot callback. Deliver
		# the reset before the newly selected camera draws, even without a
		# replacement frame, instead of leaving the prior scene's geometry.
		_enqueue_render(_accept_ops.bind(pending))

	func _accept_ops(ops: Array) -> void:
		_mutex.lock()
		if _ready_state not in [FAILED, RELEASED]: _ops.append_array(ops)
		_mutex.unlock()

	## Render thread: frees whatever was made, drops the queued updates and
	## marks the effect failed for good.
	func _fail(reason: String) -> void:
		push_warning("Path tracing: " + reason)
		_free_all()
		_mutex.lock()
		_ready_state = FAILED
		_failure = reason
		_ops = []
		_instances = []
		_frame = {}
		_mutex.unlock()

	func take_overflow() -> bool:
		_mutex.lock()
		var result := _overflow
		_overflow = false
		_mutex.unlock()
		return result

	func release() -> void:
		if _closed: return
		_closed = true
		enabled = false
		_pending_ops = []
		_pending_history_reset = false
		_mutex.lock()
		var task := _spirv_task
		_spirv_task = -1
		_mutex.unlock()
		if task >= 0: WorkerThreadPool.wait_for_task_completion(task)
		# A named-method Callable holds only an ObjectID. Keep the effect alive
		# through this FIFO retirement and every render command before it.
		_enqueue_render(_retire.bind(self))

	## Render thread: past queued draws/packets may finish, but no surviving
	## camera can resurrect a released effect after its GPU resources go.
	func _retire(_keep_alive: RefCounted = null) -> void:
		if _ready_state == RELEASED: return
		_free_all()
		_mutex.lock()
		_ready_state = RELEASED
		_setup_queued = false
		_ops = []
		_instances = []
		_frame = {}
		_spirv = {}
		_mutex.unlock()

	## A copy of the Ray Reconstruction counters (main thread).
	func reconstruction_report() -> Dictionary:
		_mutex.lock()
		var result := _rr_counts.duplicate()
		_mutex.unlock()
		return result

	## Main thread: sets the GPU side up ahead of the first traced frame. The
	## programs are compiled on a worker thread, then the pipelines and
	## buffers are made on the render thread (pump) between frames. Made in
	## the first traced frame instead, a battle opened with seconds of stalls
	## whenever the driver had no compiled copy of the ray pipeline: after
	## every update of the game, its engine or the graphics driver.
	func prepare_soon() -> void:
		if _closed: return
		_mutex.lock()
		var start := _spirv_task < 0 and _spirv.is_empty()
		if start: _spirv_task = WorkerThreadPool.add_task(_compile_programs, false, "Path trace programs")
		_mutex.unlock()

	## Main thread, each frame: hands the setup to the render thread once the
	## programs are compiled.
	func pump() -> void:
		if _closed: return
		if _spirv_task >= 0 and WorkerThreadPool.is_task_completed(_spirv_task):
			WorkerThreadPool.wait_for_task_completion(_spirv_task)
			_mutex.lock()
			_spirv_task = -1
			_mutex.unlock()
		_mutex.lock()
		if _setup_queued or _ready_state != UNTRIED or _spirv.is_empty():
			_mutex.unlock()
			return
		_setup_queued = true
		_mutex.unlock()
		_enqueue_render(_setup)

	## Worker thread: the four programs' SPIR-V (the composing program of Ray
	## Reconstruction too, so turning it on later does not stall either).
	func _compile_programs() -> void:
		var compiled := {}
		var device := RenderingServer.get_rendering_device()
		if device != null:
			for program: Array in [["expand", SHADERS.EXPAND], ["filter", SHADERS.FILTER], ["rr", SHADERS.reconstruction_filter()]]:
				var source := RDShaderSource.new()
				source.language = RenderingDevice.SHADER_LANGUAGE_GLSL
				source.source_compute = program[1]
				compiled[program[0]] = device.shader_compile_spirv_from_source(source)
			var rays := RDShaderSource.new()
			rays.language = RenderingDevice.SHADER_LANGUAGE_GLSL
			rays.set_stage_source(RenderingDevice.SHADER_STAGE_RAYGEN, SHADERS.RAYGEN)
			rays.set_stage_source(RenderingDevice.SHADER_STAGE_CLOSEST_HIT, SHADERS.CLOSEST_HIT)
			rays.set_stage_source(RenderingDevice.SHADER_STAGE_MISS, SHADERS.MISS)
			compiled["trace"] = device.shader_compile_spirv_from_source(rays)
		compiled["done"] = true
		_mutex.lock()
		_spirv = compiled
		_mutex.unlock()

	## Render thread: the compiled programs, waiting for (or doing) the
	## compile when it has not finished.
	## (Only the main thread waits for the task: compiled here meanwhile, the
	## task's copy is dropped.)
	func _programs() -> Dictionary:
		_mutex.lock()
		var compiled := _spirv
		_mutex.unlock()
		if compiled.is_empty():
			_compile_programs()
			_mutex.lock()
			compiled = _spirv
			_mutex.unlock()
		return compiled

	## Render thread: makes the GPU side once (READY or FAILED).
	func _setup() -> void:
		_mutex.lock()
		_setup_queued = false
		var ready := _ready_state
		_mutex.unlock()
		if ready != UNTRIED: return
		var started := Time.get_ticks_usec()
		# The forced failure comes after everything was made, so that
		# freeing it is checked too.
		if _prepare() and test_failure != "prepare":
			_mutex.lock()
			_ready_state = READY
			_mutex.unlock()
			print_verbose("Path tracing: GPU side set up in %.1f ms" % ((Time.get_ticks_usec() - started) / 1000.0))
		else:
			_fail("the GPU resources could not be created")

	func _render_callback(_type: int, render_data: RenderData) -> void:
		if _ready_state == UNTRIED: _setup()
		if _ready_state != READY: return
		_mutex.lock()
		var ops := _ops
		_ops = []
		var instances := _instances
		var frame := _frame
		_mutex.unlock()
		_profiling = bool(frame.get("profile", false))
		if _profiling: _profile_work = {"expand_dispatch": 0, "blas": 0, "dirty_slots": 0}
		var apply_at := Time.get_ticks_usec() if _profiling else 0
		if not frame.is_empty() and int(frame.static_version) != _static_version:
			_static_version = int(frame.static_version)
			_statics = frame.statics
			_static_dirty = true
		if not _apply_ops(ops) or frame.is_empty(): return
		if _profiling: _profile_work.apply_ops = Time.get_ticks_usec() - apply_at
		var buffers := render_data.get_render_scene_buffers() as RenderSceneBuffersRD
		var scene := render_data.get_render_scene_data()
		if buffers == null or scene == null: return
		var size := buffers.get_internal_size()
		if size.x <= 0 or size.y <= 0: return
		if size != _size and not _resize(size):
			_fail("the %d×%d images could not be created" % [size.x, size.y])
			return
		_rd.capture_timestamp("Path trace begin")
		_run(instances, buffers, scene, frame, size)
		_rd.capture_timestamp("Path trace end")
		if _profiling:
			_mutex.lock()
			_profile_report = _profile_work.duplicate()
			_mutex.unlock()

	## Scene updates (morphs, acceleration structures), tracing and filtering.
	func _run(instances: Array, buffers: RenderSceneBuffersRD, scene: RenderSceneData, frame: Dictionary, size: Vector2i) -> void:
		var stage_at := Time.get_ticks_usec() if _profiling else 0
		_expand()
		if _profiling:
			_profile_work.expand = Time.get_ticks_usec() - stage_at
			stage_at = Time.get_ticks_usec()
			_rd.capture_timestamp("PT scene begin")
		if not _build_scene(instances, frame.get("groups", []), int(frame.get("held_list", -1))): return
		if _profiling:
			_rd.capture_timestamp("PT scene end")
			_profile_work.scene = Time.get_ticks_usec() - stage_at
			stage_at = Time.get_ticks_usec()
			_rd.capture_timestamp("PT trace begin")
		_trace(buffers, scene, frame, size)
		if _profiling:
			_rd.capture_timestamp("PT trace end")
			_profile_work.trace = Time.get_ticks_usec() - stage_at

	# -- setup --------------------------------------------------------------

	func _prepare() -> bool:
		_rd = RenderingServer.get_rendering_device()
		if _rd == null or not _rd.has_feature(RenderingDevice.SUPPORTS_RAYTRACING_PIPELINE): return false
		var programs := _programs()
		var compute: Array = [RenderingDevice.SHADER_STAGE_COMPUTE]
		var made: Array[RID] = [_create(programs.get("expand"), compute, "Path trace expand"),
			_create(programs.get("filter"), compute, "Path trace filter"),
			_create(programs.get("trace"), [RenderingDevice.SHADER_STAGE_RAYGEN,
				RenderingDevice.SHADER_STAGE_CLOSEST_HIT, RenderingDevice.SHADER_STAGE_MISS], "Path trace")]
		for shader in made:
			if not shader.is_valid(): return false
		_expand_shader = made[0]; _filter_shader = made[1]; _trace_shader = made[2]
		_expand_pipeline = _rd.compute_pipeline_create(_expand_shader)
		_filter_pipeline = _rd.compute_pipeline_create(_filter_shader)
		var program := RDPipelineShader.new()
		program.shader = _trace_shader
		var group := RDHitGroup.new()
		group.closest_hit_shader = program
		_trace_pipeline = _rd.raytracing_pipeline_create([program], [program], [group], 1)
		if not _trace_pipeline.is_valid(): return false
		_sbt = _rd.hit_sbt_create(_trace_pipeline, 1)
		if not _sbt.is_valid(): return false
		_hit_range = _rd.hit_sbt_range_alloc(_sbt, 1)
		_rd.hit_sbt_range_update(_sbt, _hit_range, 0, [0])
		_source = _rd.storage_buffer_create(VERTEX_CAPACITY * 12)
		_expand_batch_buffer = _rd.storage_buffer_create(EXPAND_BATCH_BYTES)
		_source_uv = _rd.storage_buffer_create(VERTEX_CAPACITY * 8)
		_indices = _rd.storage_buffer_create(CORNER_CAPACITY * 4)
		_corner_uv = _rd.storage_buffer_create(CORNER_CAPACITY * 8)
		_corner_normals = _rd.storage_buffer_create(NORMAL_HEADER_BYTES)
		if not _corner_normals.is_valid(): return false
		_corners = _rd.vertex_buffer_create(CORNER_CAPACITY * 12, PackedByteArray(),
			RenderingDevice.BUFFER_CREATION_ACCELERATION_STRUCTURE_BUILD_INPUT_READ_ONLY_BIT |
			RenderingDevice.BUFFER_CREATION_DEVICE_ADDRESS_BIT | RenderingDevice.BUFFER_CREATION_AS_STORAGE_BIT)
		_slot_buffer = _rd.storage_buffer_create(SLOT_CAPACITY * SLOT_BYTES)
		_frame_buffer = _rd.storage_buffer_create(FRAME_BYTES)
		var authored_limit := ELCombatEffects.LIGHT_POOL
		_light_buffer = _rd.storage_buffer_create((maxi(ELPathTracing.LIGHT_LIMIT, authored_limit) + authored_limit) * 32)
		var format := RDTextureFormat.new()
		format.texture_type = RenderingDevice.TEXTURE_TYPE_2D_ARRAY
		format.width = ELPathTracing.LAYER_SIZE
		format.height = ELPathTracing.LAYER_SIZE
		format.array_layers = ELPathTracing.LAYERS
		format.mipmaps = ELPathTracing.LAYER_MIPMAPS
		format.format = RenderingDevice.DATA_FORMAT_R8G8B8A8_SRGB
		format.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_UPDATE_BIT
		_albedo = _rd.texture_create(format, RDTextureView.new())
		var sampler := RDSamplerState.new()
		sampler.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
		sampler.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
		sampler.mip_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
		sampler.repeat_u = RenderingDevice.SAMPLER_REPEAT_MODE_REPEAT
		sampler.repeat_v = RenderingDevice.SAMPLER_REPEAT_MODE_REPEAT
		_linear = _rd.sampler_create(sampler)
		_nearest = _rd.sampler_create(RDSamplerState.new())
		var map_sampler := RDSamplerState.new()
		map_sampler.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
		map_sampler.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
		map_sampler.repeat_u = RenderingDevice.SAMPLER_REPEAT_MODE_CLAMP_TO_EDGE
		map_sampler.repeat_v = RenderingDevice.SAMPLER_REPEAT_MODE_CLAMP_TO_EDGE
		_map_sampler = _rd.sampler_create(map_sampler)
		var empty_map := RDTextureFormat.new()
		empty_map.width = 1
		empty_map.height = 1
		empty_map.format = RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM
		empty_map.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT
		_map_fallback = _rd.texture_create(empty_map, RDTextureView.new(), [PackedByteArray([0, 0, 0, 0])])
		for rid: RID in [_expand_pipeline, _trace_pipeline, _filter_pipeline, _expand_batch_buffer, _source, _source_uv, _indices, _corner_uv, _corner_normals, _corners, _slot_buffer, _frame_buffer, _light_buffer, _albedo, _linear, _nearest, _map_sampler, _map_fallback]:
			if not rid.is_valid(): return false
		# Engines with DLSS Ray Reconstruction (see _trace); a failure only
		# leaves it off.
		if ClassDB.class_has_method(&"RenderSceneBuffersRD", &"set_dlss_ray_reconstruction"): _rr_program()
		return true

	func _create(spirv: RDShaderSPIRV, stages: Array, label: String) -> RID:
		if spirv == null: return RID()
		for stage: int in stages:
			var error := spirv.get_stage_compile_error(stage)
			if not error.is_empty():
				push_error("%s: %s" % [label, error])
				return RID()
		return _rd.shader_create_from_spirv(spirv, label)

	## The ten full-size images (light, guide and filter pairs, surfaces, sun
	## pair). False, with none kept, when any could not be made.
	func _resize(size: Vector2i) -> bool:
		for rid in _images: if rid.is_valid(): _rd.free_rid(rid)
		_images.clear()
		_size = Vector2i.ZERO
		var format := RDTextureFormat.new()
		format.width = size.x
		format.height = size.y
		format.format = RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT
		format.usage_bits = RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT
		for i in 10:
			var image := RID() if test_failure == "resize" and i == 6 else _rd.texture_create(format, RDTextureView.new())
			if not image.is_valid() or _rd.texture_clear(image, Color(0, 0, 0, 0), 0, 1, 0, 1) != OK:
				if image.is_valid(): _rd.free_rid(image)
				for made in _images: _rd.free_rid(made)
				_images.clear()
				return false
			_images.append(image)
		_size = size
		history_reset = true
		return true

	# -- scene snapshot -----------------------------------------------------

	func _apply_ops(ops: Array) -> bool:
		for op: Array in ops:
			match op[0]:
				"reset": _clear_scene(op[1])
				"layer":
					if _rd.texture_update(_albedo, op[1], op[2]) != OK: push_warning("Path tracing: texture layer upload failed")
				"define": _define(op)
				"material": _update_material(op[1], op[2])
				"pose": _pose(op[1], op[2], op[3])
				"wind_members": _wind_members(op[1], op[2], op[3])
				"wind_phase": _wind_phase(op[1], op[2], op[3])
				"free":
					if _free_slot(op[1]): _capacity_released = true
					_skipped.erase(op[1])
					_capacity_skips.erase(op[1])
		# Test final occupancy, after replacements and all queued snapshots.
		# An unchanged over-budget view does no scan or repeated rebuild.
		if _capacity_released:
			_capacity_released = false
			if not _rebuild_wanted and _slots.size() < SLOT_CAPACITY:
				for size: Vector3i in _capacity_skips.values():
					if _vertex_ranges.fits_packed(size.x) and _corner_ranges.fits_packed(size.y) and _normal_ranges.fits_packed(size.z):
						_rebuild_wanted = true
						break
		_callbacks += 1
		if _rebuild_wanted and _callbacks - _last_rebuild >= REBUILD_INTERVAL:
			_rebuild_wanted = false
			_last_rebuild = _callbacks
			_rebuilds += 1
			_mutex.lock()
			_overflow = true
			_mutex.unlock()
		if not ops.is_empty(): _publish_stats()
		return true

	## `full`: the whole traced scene starts again (its history too). Otherwise
	## only the geometry, which the main thread sends again in the same batch.
	func _clear_scene(full := true) -> void:
		for id: int in _slots.keys(): _free_slot(id)
		_group_lists.clear()
		_static_list.clear()
		_steady_list.clear()
		_steady_for = -1
		_static_dirty = true
		_expand_lookup.clear()
		_invalidate_expand_layout(&"reset")
		_vertex_ranges.clear()
		_corner_ranges.clear()
		_normal_ranges.clear()
		_next_slot = 0
		_free_indices.clear()
		_dirty.clear()
		_dirty_ids.clear()
		_skipped.clear()
		_capacity_skips.clear()
		_capacity_released = false
		_rebuild_wanted = false
		if full: history_reset = true

	func _define(op: Array) -> void:
		_invalidate_expand_layout(&"define")
		var id: int = op[1]
		if _free_slot(id): _capacity_released = true
		_skipped.erase(id)
		_capacity_skips.erase(id)
		var vertices: int = op[2]
		var index_bytes: PackedByteArray = op[3]
		var uv_bytes: PackedByteArray = op[4]
		var normals: PackedByteArray = op[5]
		var corners := index_bytes.size() / 4
		if corners == 0 or corners % 3 != 0: return
		var normal_corners := normals.size() / 12
		var slot_room := not _free_indices.is_empty() or _next_slot < SLOT_CAPACITY
		var vertex := _vertex_ranges.allocate(vertices) if slot_room else -1
		var corner := _corner_ranges.allocate(corners) if vertex >= 0 else -1
		var normal := _normal_ranges.allocate(normal_corners) if corner >= 0 else -1
		if normal < 0 or not _grow_normals():
			if normal >= 0: _normal_ranges.release(normal, normal_corners)
			if corner >= 0: _corner_ranges.release(corner, corners)
			if vertex >= 0: _vertex_ranges.release(vertex, vertices)
			# Space that packing would free: a rebuild is asked for, and the
			# object waits for it untraced while the rest goes on as it was.
			var packed := slot_room and _vertex_ranges.fits_packed(vertices) and _corner_ranges.fits_packed(corners) and _normal_ranges.fits_packed(normal_corners)
			if packed and normal >= 0:
				# Packed ranges fit but the normals buffer could not grow.
				packed = false
			# A buffer/driver failure is not cured by freeing other geometry.
			if normal < 0: _capacity_skips[id] = Vector3i(vertices, corners, normal_corners)
			if packed: _rebuild_wanted = true
			_skip(id, not packed)
			return
		var slot_index: int = _free_indices.pop_back() if not _free_indices.is_empty() else _next_slot
		if slot_index == _next_slot: _next_slot += 1
		var slot := {"index": slot_index, "vertex": vertex, "first_index": corner, "corner": corner,
			"corners": corners, "vertices": vertices, "normal": normal, "normals": normal_corners, "uv": true, "posed": false,
			"wind": ELPathTracing._wind_parameters(null, Transform3D.IDENTITY), "blas": RID()}
		_slots[id] = slot
		_rd.buffer_update(_indices, slot.first_index * 4, index_bytes.size(), index_bytes)
		_rd.buffer_update(_source_uv, slot.vertex * 8, mini(uv_bytes.size(), vertices * 8), uv_bytes)
		if normal_corners > 0:
			var start := NORMAL_HEADER_BYTES + normal * 12
			var offset := PackedInt32Array([start / 4]).to_byte_array()
			_rd.buffer_update(_corner_normals, start, normals.size(), normals)
			_rd.buffer_update(_corner_normals, slot_index * 4, offset.size(), offset)
		var geometry := RDAccelerationStructureGeometry.new()
		geometry.flags = RenderingDevice.ACCELERATION_STRUCTURE_GEOMETRY_OPAQUE_BIT
		geometry.vertex_buffer = _corners
		geometry.vertex_offset = slot.corner * 12
		geometry.vertex_stride = 12
		geometry.vertex_count = corners
		geometry.vertex_format = RenderingDevice.DATA_FORMAT_R32G32B32_SFLOAT
		var geometries: Array[RDAccelerationStructureGeometry] = [geometry]
		slot.blas = _rd.blas_create(geometries, RenderingDevice.ACCELERATION_STRUCTURE_PREFER_FAST_TRACE_BIT)
		if not slot.blas.is_valid():
			_free_slot(id)
			_skip(id, true)

	## Leaves an object out of the traced scene (it keeps its raster light).
	## `for_good`: it cannot fit even packed, said once a run.
	func _skip(id: int, for_good: bool) -> void:
		if not _skipped.has(id): _skipped_total += 1
		_skipped[id] = for_good
		if for_good and not _warned:
			_warned = true
			push_warning("Path tracing: the scene is larger than the traced geometry budget (vertices %d/%d, corners %d/%d, objects %d/%d); what does not fit keeps its raster light" % [
				_vertex_ranges.used, _vertex_ranges.capacity, _corner_ranges.used, _corner_ranges.capacity, _slots.size(), SLOT_CAPACITY])

	## Binding 7 starts with a word offset for every slot, followed by the
	## normal-aware receivers' corner normals (each in the order of its
	## expanded triangles). It grows to hold the highest allocated range.
	func _grow_normals() -> bool:
		var required := _normal_ranges.high * 12
		if required <= _normal_capacity: return true
		var capacity := mini(maxi(required, _normal_capacity * 2), CORNER_CAPACITY * 12)
		var grown := _rd.storage_buffer_create(NORMAL_HEADER_BYTES + capacity)
		if not grown.is_valid(): return false
		if _rd.buffer_copy(_corner_normals, grown, 0, 0, NORMAL_HEADER_BYTES + _normal_capacity) != OK:
			_rd.free_rid(grown)
			return false
		_rd.free_rid(_corner_normals)
		_corner_normals = grown
		_normal_capacity = capacity
		return true

	## The budget for ELPathTracing.limits_report.
	func _publish_stats() -> void:
		var over := 0
		for value: bool in _skipped.values(): over += 1 if value else 0
		var stats := {"vertices": _vertex_ranges.report(), "corners": _corner_ranges.report(), "normals": _normal_ranges.report(),
			"objects": {"used": _slots.size(), "allocated": _next_slot, "capacity": SLOT_CAPACITY},
			"rebuilds": _rebuilds, "skipped": _skipped.size(), "skipped_over_budget": over, "skipped_total": _skipped_total}
		_mutex.lock()
		_stats = stats
		_mutex.unlock()

	## A copy of the geometry budget (main thread).
	func limits() -> Dictionary:
		_mutex.lock()
		var result := _stats.duplicate(true)
		_mutex.unlock()
		return result

	func _update_material(id: int, record: PackedByteArray) -> void:
		var slot: Dictionary = _slots.get(id, {})
		if slot.is_empty(): return
		var flags := record.decode_u32(8)
		# Instance masks: 1 solid, 2 soft emitter, 4 solid but no sun shadow.
		var mask := 2 if (flags & ELPathTracing.SURFACE_SOFT_EMITTER) != 0 else (4 if (flags & ELPathTracing.SURFACE_NO_SUN_SHADOW) != 0 else 1)
		var facing := DOUBLE_SIDED
		# Vulkan's ray-facing test sees Godot's raster fronts with reversed winding.
		if (flags & ELPathTracing.SURFACE_PRIMARY_CULL_BACK) != 0:
			facing = RenderingDevice.ACCELERATION_STRUCTURE_INSTANCE_TRIANGLE_FLIP_FACING_BIT
		elif (flags & ELPathTracing.SURFACE_PRIMARY_CULL_FRONT) != 0:
			facing = 0
		if slot.get("mask", 1) != mask or slot.get("facing", DOUBLE_SIDED) != facing: _static_dirty = true
		slot.mask = mask
		slot.facing = facing
		record.encode_u32(0, slot.corner)
		_rd.buffer_update(_slot_buffer, slot.index * SLOT_BYTES, SLOT_BYTES, record)

	func _pose(id: int, positions: PackedByteArray, wind: PackedByteArray) -> void:
		var slot: Dictionary = _slots.get(id, {})
		if slot.is_empty(): return
		if not positions.is_empty():
			_rd.buffer_update(_source, slot.vertex * 12, mini(positions.size(), slot.vertices * 12), positions)
		var previous: PackedByteArray = slot.get("wind", PackedByteArray())
		if previous != wind:
			# The cached record uses only transform/root/amplitude (64 bytes).
			# EXPAND substitutes phase.xyz from the current per-slot palette;
			# the last wind float is unused padding. Legacy push/fallback caches
			# still refresh on every change, including phase-only rewinds.
			if previous.size() != 80 or wind.size() != 80 or previous.slice(0, 64) != wind.slice(0, 64):
				_invalidate_expand_layout(&"wind")
				slot.erase("expand_record")
			elif _profiling:
				_profile_work.expand_phase_only_poses = int(_profile_work.get("expand_phase_only_poses", 0)) + 1
			slot.erase("expand_push")
			slot.erase("base_wind_phase")
		slot.wind = wind
		slot.erase("wind_phase")
		slot.erase("wind_member_version")
		if not _dirty_ids.has(id):
			_dirty.append(id)
			_dirty_ids[id] = true

	## IDs are immutable snapshot membership. A binding belongs to a slot
	## generation, so even an accidentally late phase cannot affect reused IDs.
	func _wind_members(ids: PackedInt64Array, version: int, phase: Variant = null) -> void:
		for id in ids:
			var slot: Dictionary = _slots.get(id, {})
			if slot.is_empty(): continue
			slot.wind_member_version = version
			if phase == null: continue
			# Main-thread slot constants deliberately keep their last full
			# validation. A rewind to that old phase can emit no generic pose,
			# so every new binding also supplies the authoritative current phase.
			var wind: PackedByteArray = slot.wind
			var before: Vector3 = slot.wind_phase if slot.has("wind_phase") else Vector3(wind.decode_float(64), wind.decode_float(68), wind.decode_float(72))
			if before == phase: continue
			slot.wind_phase = phase
			if not _dirty_ids.has(id):
				_dirty.append(id)
				_dirty_ids[id] = true

	func _wind_phase(ids: PackedInt64Array, version: int, phase: Vector3) -> void:
		for id in ids:
			var slot: Dictionary = _slots.get(id, {})
			if slot.get("wind_member_version", -1) != version: continue
			if slot.get("wind_phase") == phase: continue
			slot.wind_phase = phase
			if not _dirty_ids.has(id):
				_dirty.append(id)
				_dirty_ids[id] = true

	## Render-owned 96-byte EXPAND template. Transform/root/amplitude and
	## source offsets stay exact; phase changes touch only the three floats.
	## No per-tree byte packing occurs on the main thread's fast path.
	func _expand_push(slot: Dictionary) -> PackedByteArray:
		var count: int = slot.corners | (0x80000000 if slot.uv else 0)
		var wind: PackedByteArray = slot.wind
		var phase: Vector3 = slot.wind_phase if slot.has("wind_phase") else Vector3(wind.decode_float(64), wind.decode_float(68), wind.decode_float(72))
		var push: PackedByteArray = slot.get("expand_push", PackedByteArray())
		if push.is_empty():
			push = PackedInt32Array([slot.vertex, slot.first_index, slot.corner, count]).to_byte_array()
			push.append_array(wind)
		elif slot.expand_phase == phase and slot.expand_count == count:
			return push
		else:
			# Keep any earlier buffer returned to the dispatch/test immutable.
			push = push.duplicate()
		push.encode_u32(12, count)
		push.encode_float(80, phase.x)
		push.encode_float(84, phase.y)
		push.encode_float(88, phase.z)
		slot.expand_push = push
		slot.expand_phase = phase
		slot.expand_count = count
		return push

	func _free_slot(id: int) -> bool:
		var slot: Dictionary = _slots.get(id, {})
		if slot.is_empty(): return false
		_invalidate_expand_layout(&"free")
		_static_dirty = true
		if slot.blas.is_valid(): _rd.free_rid(slot.blas)
		_vertex_ranges.release(slot.vertex, slot.vertices)
		_corner_ranges.release(slot.corner, slot.corners)
		_normal_ranges.release(slot.normal, slot.normals)
		_free_indices.append(slot.index)
		_slots.erase(id)
		_dirty.erase(id)
		_dirty_ids.erase(id)
		return true

	## Cached source offsets and transform/root/amplitude retain the original
	##96-byte layout. The shader substitutes the separately shared phase.
	func _expand_record(slot: Dictionary) -> PackedByteArray:
		var count: int = slot.corners | (0x80000000 if slot.uv else 0)
		var record: PackedByteArray = slot.get("expand_record", PackedByteArray())
		if record.is_empty():
			record = PackedInt32Array([slot.vertex, slot.first_index, slot.corner, count]).to_byte_array()
			record.append_array(slot.wind)
		elif slot.expand_record_count == count:
			return record
		else:
			record = record.duplicate()
			record.encode_u32(12, count)
		slot.expand_record = record
		slot.expand_record_count = count
		return record

	## Built once per slot lifetime, never per frame or per triangle corner.
	func _expand_jobs(slot: Dictionary) -> PackedInt32Array:
		if slot.has("expand_jobs"): return slot.expand_jobs
		var count: int = (slot.corners + 63) / 64
		var jobs := PackedInt32Array()
		jobs.resize(count * 2)
		for group in count:
			jobs[group * 2] = slot.index
			jobs[group * 2 + 1] = group * 64
		slot.expand_jobs = jobs
		return jobs

	## Native packed-array appends copy whole records/jobs. Only one small
	## lookup pair is written per dirty slot; phase floats are encoded once
	## per distinct phase, even when thousands of placements share it.
	func _expand_batch_data() -> Dictionary:
		if _expand_lookup.size() != SLOT_CAPACITY * 2: _expand_lookup.resize(SLOT_CAPACITY * 2)
		var records := PackedByteArray()
		var jobs := PackedInt32Array()
		var phases := PackedFloat32Array()
		var phase_indices := {}
		var count := 0
		for id in _dirty:
			var slot: Dictionary = _slots[id]
			var phase: Vector3
			if slot.has("wind_phase"):
				phase = slot.wind_phase
			else:
				if not slot.has("base_wind_phase"):
					var wind: PackedByteArray = slot.wind
					slot.base_wind_phase = Vector3(wind.decode_float(64), wind.decode_float(68), wind.decode_float(72))
				phase = slot.base_wind_phase
			if not phase_indices.has(phase):
				phase_indices[phase] = phases.size() / 4
				phases.append_array([phase.x, phase.y, phase.z, 0.0])
			_expand_lookup[slot.index * 2] = count
			_expand_lookup[slot.index * 2 + 1] = phase_indices[phase]
			records.append_array(_expand_record(slot))
			jobs.append_array(_expand_jobs(slot))
			count += 1
		var record_at := 4 + _expand_lookup.size()
		var phase_at := record_at + records.size() / 4
		var jobs_at := phase_at + phases.size()
		var data := PackedInt32Array([4, record_at, phase_at, jobs_at]).to_byte_array()
		data.append_array(_expand_lookup.to_byte_array())
		data.append_array(records)
		data.append_array(phases.to_byte_array())
		data.append_array(jobs.to_byte_array())
		assert(data.size() <= EXPAND_BATCH_BYTES)
		return {"bytes": data, "workgroups": jobs.size() / 2, "records": count, "phases": phase_indices.size()}

	func _invalidate_expand_layout(reason: StringName = &"other") -> void:
		if _profiling:
			# Reason counters count calls, including a no-op after an earlier
			# invalidation. The separate eviction count measures actual loss.
			var key := StringName("expand_invalidate_" + String(reason))
			_profile_work[key] = int(_profile_work.get(key, 0)) + 1
			if not _expand_layouts.is_empty() or _expand_bound_layout >= 0:
				_profile_work.expand_layout_evictions = int(_profile_work.get("expand_layout_evictions", 0)) + 1
		_expand_layouts.clear()
		_expand_layout_bytes = 0
		_expand_bound_layout = -1

	## Cache exact ordered worklists. A frame's immutable layout can be reused
	## when phase or source vertex positions change; both are read separately.
	## Four entries cover recurring animation worklists. The additional byte
	## bound is twice the existing maximum upload size, even at full capacity.
	func _expand_layout(ids: PackedInt64Array) -> Dictionary:
		for i in _expand_layouts.size():
			var cached: Dictionary = _expand_layouts[i]
			if cached.ids == ids:
				_expand_layouts.remove_at(i)
				_expand_layouts.append(cached)
				return cached
		var lookup := PackedInt32Array()
		lookup.resize(SLOT_CAPACITY * 2)
		var records := PackedByteArray()
		var jobs := PackedInt32Array()
		for i in ids.size():
			var slot: Dictionary = _slots[ids[i]]
			lookup[slot.index * 2] = i
			lookup[slot.index * 2 + 1] = i
			records.append_array(_expand_record(slot))
			jobs.append_array(_expand_jobs(slot))
		var record_at := 4 + lookup.size()
		var phase_at := record_at + records.size() / 4
		var jobs_at := phase_at + ids.size() * 4
		var bytes := PackedInt32Array([4, record_at, phase_at, jobs_at]).to_byte_array()
		bytes.append_array(lookup.to_byte_array())
		bytes.append_array(records)
		bytes.resize(bytes.size() + ids.size() * 16)
		bytes.append_array(jobs.to_byte_array())
		assert(bytes.size() <= EXPAND_BATCH_BYTES)
		_expand_layout_serial += 1
		var layout := {"serial": _expand_layout_serial, "ids": ids, "bytes": bytes,
			"phase_at": phase_at * 4, "workgroups": jobs.size() / 2, "records": ids.size()}
		while not _expand_layouts.is_empty() and (_expand_layouts.size() >= EXPAND_LAYOUT_ENTRIES or _expand_layout_bytes + bytes.size() > EXPAND_BATCH_BYTES * 2):
			var retired: Dictionary = _expand_layouts.pop_front()
			_expand_layout_bytes -= retired.bytes.size()
		_expand_layouts.append(layout)
		_expand_layout_bytes += bytes.size()
		return layout

	## No record/job concatenation on a layout hit. Fixed per-slot phase
	## entries avoid a new allocator or assumptions about shared membership.
	func _expand_cached_data() -> Dictionary:
		var ids := PackedInt64Array(_dirty)
		var previous_builds := _expand_layout_serial
		var layout := _expand_layout(ids)
		var phases := PackedVector4Array()
		phases.resize(ids.size())
		for i in ids.size():
			var slot: Dictionary = _slots[ids[i]]
			var phase: Vector3
			if slot.has("wind_phase"):
				phase = slot.wind_phase
			else:
				if not slot.has("base_wind_phase"):
					var wind: PackedByteArray = slot.wind
					slot.base_wind_phase = Vector3(wind.decode_float(64), wind.decode_float(68), wind.decode_float(72))
				phase = slot.base_wind_phase
			phases[i] = Vector4(phase.x, phase.y, phase.z, 0.0)
		return {"layout": layout, "phase_bytes": phases.to_byte_array(), "upload_layout": layout.serial != _expand_bound_layout,
			"cache_hit": _expand_layout_serial == previous_builds}

	func _expand() -> void:
		if _dirty.is_empty(): return
		var stage_at := Time.get_ticks_usec() if _profiling else 0
		if _profiling:
			_profile_work.dirty_slots = _dirty.size()
			_rd.capture_timestamp("PT expand begin")
		var batch := _expand_cached_data()
		var layout: Dictionary = batch.layout
		if _profiling:
			_profile_work.expand_pack = Time.get_ticks_usec() - stage_at
			_profile_work.expand_layout_hit = int(batch.cache_hit)
			_profile_work.expand_layout_builds = int(not batch.cache_hit)
			_profile_work.expand_structural_upload_bytes = layout.bytes.size() if batch.upload_layout else 0
			_profile_work.expand_phase_upload_bytes = batch.phase_bytes.size()
			_profile_work.expand_upload_bytes = batch.phase_bytes.size() + (layout.bytes.size() if batch.upload_layout else 0)
		if batch.upload_layout: _rd.buffer_update(_expand_batch_buffer, 0, layout.bytes.size(), layout.bytes)
		_rd.buffer_update(_expand_batch_buffer, layout.phase_at, batch.phase_bytes.size(), batch.phase_bytes)
		_expand_bound_layout = layout.serial
		var uniforms: Array[RDUniform] = [_storage(0, _source), _storage(1, _indices), _storage(2, _corners), _storage(3, _source_uv), _storage(4, _corner_uv), _storage(5, _expand_batch_buffer)]
		var set := UniformSetCacheRD.get_cache(_expand_shader, 0, uniforms)
		var list := _rd.compute_list_begin()
		_rd.compute_list_bind_compute_pipeline(list, _expand_pipeline)
		_rd.compute_list_bind_uniform_set(list, set, 0)
		_rd.compute_list_dispatch(list, layout.workgroups, 1, 1)
		var wrote_uv := false
		for id in _dirty:
			var slot: Dictionary = _slots[id]
			wrote_uv = wrote_uv or slot.uv
			slot.uv = false
		if wrote_uv: _invalidate_expand_layout(&"uv")
		_rd.compute_list_end()
		if _profiling:
			_rd.capture_timestamp("PT expand end")
			_profile_work.expand_dispatch = Time.get_ticks_usec() - stage_at
			stage_at = Time.get_ticks_usec()
			_rd.capture_timestamp("PT blas begin")
		for id in _dirty:
			var slot: Dictionary = _slots[id]
			if _rd.blas_build(slot.blas) == OK:
				if not slot.posed: _static_dirty = true
				slot.posed = true
		if _profiling:
			_rd.capture_timestamp("PT blas end")
			_profile_work.blas = Time.get_ticks_usec() - stage_at
		_dirty.clear()
		_dirty_ids.clear()

	func _build_scene(instances: Array, groups: Array, held_list: int) -> bool:
		var describe_at := Time.get_ticks_usec() if _profiling else 0
		if _static_dirty:
			_static_dirty = false
			_static_list = _describe(_statics)
			_group_lists.clear()
			_steady_for = -1
		if held_list != _steady_for:
			_steady_for = held_list
			_steady_list = _held_instances(groups)
		var list := _steady_list.duplicate()
		list.append_array(_describe(instances))
		if _profiling: _profile_work.describe = Time.get_ticks_usec() - describe_at
		if list.is_empty(): return false
		if list.size() > _tlas_capacity:
			if _tlas.is_valid(): _rd.free_rid(_tlas)
			_tlas_capacity = maxi(1024, nearest_po2(list.size()))
			_tlas = _rd.tlas_create(_tlas_capacity, RenderingDevice.ACCELERATION_STRUCTURE_PREFER_FAST_BUILD_BIT)
		var build_at := Time.get_ticks_usec() if _profiling else 0
		var built := _tlas.is_valid() and _rd.tlas_build(_tlas, list) == OK
		if _profiling: _profile_work.tlas_submit = Time.get_ticks_usec() - build_at
		return built

	## The unmoving scenery and the held map objects, each object's instances
	## described again only when its group version changed.
	func _held_instances(groups: Array) -> Array[RDAccelerationStructureInstance]:
		var list := _static_list.duplicate()
		# Held map objects keep their described instances while their
		# version (and every slot) is unchanged.
		var described := {}
		for group: Array in groups:
			var held: Array = _group_lists.get(group[0], [])
			if held.is_empty() or held[0] != group[1]: held = [group[1], _describe(group[2])]
			described[group[0]] = held
			list.append_array(held[1])
		_group_lists = described
		return list

	func _describe(entries: Array) -> Array[RDAccelerationStructureInstance]:
		var list: Array[RDAccelerationStructureInstance] = []
		for entry: Array in entries:
			var slot: Dictionary = _slots.get(entry[0], {})
			if slot.is_empty() or not slot.posed: continue
			# Vulkan's 24-bit custom index carries the 16-bit slot and an
			# 8-bit grayscale fog multiplier. All instances still share the BLAS.
			var tint := clampi(int(entry[2]), 0, 255) if entry.size() > 2 else 255
			var facing: int = slot.get("facing", DOUBLE_SIDED)
			# Synthetic wind IDs each own one placement. Rebuilding its BLAS
			# changes vertices, not this descriptor. Keep the exact descriptor
			# until an input changes; never reuse it across slot lifetimes.
			var wind := int(entry[0]) < 0
			var held: Array = slot.get("wind_instance", []) if wind else []
			if held.size() == 8 and held[0] == entry[1] and held[1] == tint and held[2] == slot.index \
				and held[3] == slot.mask and held[4] == facing and held[5] == slot.blas and held[6] == _hit_range:
				list.append(held[7])
				continue
			var instance := RDAccelerationStructureInstance.new()
			instance.transform = entry[1]
			instance.id = slot.index | (tint << 16)
			instance.mask = slot.mask
			instance.flags = facing
			instance.blas = slot.blas
			instance.hit_sbt_range = _hit_range
			if wind: slot.wind_instance = [entry[1], tint, slot.index, slot.mask, facing, slot.blas, _hit_range, instance]
			list.append(instance)
		return list

	# -- passes -------------------------------------------------------------

	func _trace(buffers: RenderSceneBuffersRD, scene: RenderSceneData, frame: Dictionary, size: Vector2i) -> void:
		var camera := scene.get_cam_transform()
		var projection := scene.get_cam_projection()
		# DLSS Ray Reconstruction: the engine checks the guides (size, format,
		# DLSS on this view) before any ray is cast; they are filled below,
		# ahead of the upscale. Refused, this frame renders as without it.
		var rr := false
		# Until DLSS shows it evaluates them (ELPathTracing._ray_reconstruction_trusted),
		# the guides go with the tracer's own smoothed light: a frame DLSS does
		# not run shows the internal picture as it is.
		var trusted := bool(frame.get("ray_reconstruction_trusted", true))
		var rr_reset := history_reset or not _rr_was or (trusted and not _rr_trusted_was)
		if bool(frame.get("ray_reconstruction", false)) and buffers.get_view_count() == 1 \
				and buffers.has_method("set_dlss_ray_reconstruction") and _rr_ready(size):
			rr = bool(buffers.call("set_dlss_ray_reconstruction", _rr_images[0], _rr_images[1], _rr_images[2], _rr_images[3], rr_reset))
			_mutex.lock()
			_rr_counts.submitted_frames += 1 if rr else 0
			_rr_counts.refused_frames += 0 if rr else 1
			_rr_counts.resets += 1 if rr and rr_reset else 0
			_mutex.unlock()
		_mutex.lock()
		_rr_counts.requested = bool(frame.get("ray_reconstruction", false))
		_mutex.unlock()
		# The camera projection already carries the renderer's depth correction
		# and its jitter (the jittered picture the raster drew, which the
		# reconstruction works on). get_ray_projection lacks the correction:
		# every primary ray missed with it, so nothing was traced and the
		# reconstruction showed the raster without traced shadows.
		var view_projection := projection * Projection(camera.affine_inverse())
		var flags := (1 if history_reset else 0) | (2 if frame.lighting_view else 0) | (4 if OS.get_cmdline_user_args().has("--path-tracing-debug") else 0)
		# Ray Reconstruction gets one fresh sample a pixel (no accumulation),
		# and the tracer's history starts again when it stops.
		var unsmoothed := rr and trusted
		if unsmoothed or _rr_trusted_was: flags |= 1
		# The ray program keeps the metal share and reflection length for the guides.
		if rr: flags |= 8
		if bool(frame.get("map_lighting", false)): flags |= 16
		_rr_was = rr
		_rr_trusted_was = unsmoothed
		history_reset = false
		var data := PackedByteArray()
		data.resize(FRAME_BYTES)
		var at := 0
		for matrix: Projection in [projection.inverse(), Projection(camera), _previous_view_projection]:
			for column: Vector4 in [matrix.x, matrix.y, matrix.z, matrix.w]:
				at = _put4(data, at, column)
		at = _put4(data, at, Vector4(camera.origin.x, camera.origin.y, camera.origin.z, 1.0))
		at = _put4(data, at, Vector4(_previous_camera.x, _previous_camera.y, _previous_camera.z, 1.0))
		for key in ["sun_direction", "sun_color", "ambient"]: at = _put4(data, at, frame[key])
		var lights: PackedFloat32Array = frame.lights
		var light_count := lights.size() / 8
		if light_count > 0: _rd.buffer_update(_light_buffer, 0, lights.size() * 4, lights.to_byte_array())
		var secondary: PackedFloat32Array = frame.secondary_lights
		var secondary_count := secondary.size() / 8
		if secondary_count > 0: _rd.buffer_update(_light_buffer, lights.size() * 4, secondary.size() * 4, secondary.to_byte_array())
		# Effect light changes quickly: a shorter history keeps it from smearing.
		for value in [_frame_number, size.x, size.y, flags, light_count, 12 if light_count > 0 else 48, secondary_count, frame.bounces]:
			data.encode_u32(at, value)
			at += 4
		var backdrop: Color = frame.backdrop
		at = _put4(data, at, Vector4(frame.sky_light, backdrop.r, backdrop.g, backdrop.b))
		at = _put4(data, at, frame.time_of_day)
		var lava: Dictionary = frame.get("map_lava", {})
		var lava_texture := _map_texture(lava.get("texture"), true)
		var bounds: Vector2 = lava.get("bounds", Vector2.ZERO) if lava_texture != _map_fallback else Vector2.ZERO
		at = _put4(data, at, Vector4(bounds.x, bounds.y, 0.0, 0.0))
		at = _put4(data, at, lava.get("fog", Vector4.ZERO))
		for key in ["arena_edge", "arena_local_x", "arena_local_z"]:
			at = _put4(data, at, frame.get(key, Vector4.ZERO))
		_rd.buffer_update(_frame_buffer, 0, FRAME_BYTES, data)
		_previous_view_projection = view_projection
		_previous_camera = camera.origin
		_frame_number += 1

		var albedo := RDUniform.new()
		albedo.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
		albedo.binding = 5
		albedo.add_id(_linear)
		albedo.add_id(_albedo)
		var tlas := RDUniform.new()
		tlas.uniform_type = RenderingDevice.UNIFORM_TYPE_ACCELERATION_STRUCTURE
		tlas.binding = 1
		tlas.add_id(_tlas)
		var frame_uniform := RDUniform.new()
		frame_uniform.uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
		frame_uniform.binding = 0
		frame_uniform.add_id(_frame_buffer)
		var common: Array[RDUniform] = [frame_uniform, tlas, _storage(2, _corners), _storage(3, _corner_uv), _storage(4, _slot_buffer), albedo, _storage(6, _light_buffer), _storage(7, _corner_normals),
			_sampled(8, lava_texture, _map_sampler), _sampled(9, _map_texture(lava.get("fog_from")), _nearest), _sampled(10, _map_texture(lava.get("fog_to")), _nearest)]

		var previous := _parity
		var current := 1 - _parity
		_parity = current
		var light: Array[RID] = [_images[0], _images[1]]
		var guide: Array[RID] = [_images[2], _images[3]]
		var depth := RDUniform.new()
		depth.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
		depth.binding = 0
		depth.add_id(_nearest)
		depth.add_id(buffers.get_depth_layer(0))
		var normal := RDUniform.new()
		normal.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
		normal.binding = 1
		normal.add_id(_nearest)
		normal.add_id(buffers.get_texture("forward_clustered", "normal_roughness"))
		var trace_set: Array[RDUniform] = [depth, normal, _image(2, light[previous]), _image(3, guide[previous]),
			_image(4, light[current]), _image(5, guide[current]), _image(6, _images[6]), _image(7, _images[7]),
			_image(8, _images[8 + previous]), _image(9, _images[8 + current])]
		var groups := Vector3i((size.x + 7) / 8, (size.y + 7) / 8, 1)
		var rays := _rd.raytracing_list_begin()
		_rd.raytracing_list_bind_raytracing_pipeline(rays, _trace_pipeline)
		_rd.raytracing_list_bind_uniform_set(rays, UniformSetCacheRD.get_cache(_trace_shader, 0, common), 0)
		_rd.raytracing_list_bind_uniform_set(rays, UniformSetCacheRD.get_cache(_trace_shader, 1, trace_set), 1)
		_rd.raytracing_list_trace_rays(rays, 0, _sbt, size.x, size.y, 1)
		_rd.raytracing_list_end()

		var frame_only: Array[RDUniform] = [frame_uniform]
		var color := buffers.get_color_layer(0)
		if unsmoothed:
			_reconstruction_pass(buffers, frame_only, light[current], guide[current], color, groups)
			return
		var passes := [[light[current], _images[4], 1, 0], [_images[4], _images[5], 2, 0], [_images[5], _images[4], 4, 1]]
		# Not yet trusted: the last smoothing pass is the guide pass, on the
		# smoothed light.
		if rr: passes.pop_back()
		for step: Array in passes:
			var filter_set: Array[RDUniform] = [_image(0, step[0]), _image(1, guide[current]), _image(2, step[1]), _image(3, color), _image(4, _images[6]), _image(5, _images[7])]
			var push := PackedInt32Array([step[2], step[3], 0, 0]).to_byte_array()
			var list := _rd.compute_list_begin()
			_rd.compute_list_bind_compute_pipeline(list, _filter_pipeline)
			_rd.compute_list_bind_uniform_set(list, UniformSetCacheRD.get_cache(_filter_shader, 0, frame_only), 0)
			_rd.compute_list_bind_uniform_set(list, UniformSetCacheRD.get_cache(_filter_shader, 1, filter_set), 1)
			_rd.compute_list_set_push_constant(list, push, push.size())
			_rd.compute_list_dispatch(list, groups.x, groups.y, 1)
			_rd.compute_list_end()
		if rr: _reconstruction_pass(buffers, frame_only, _images[5], guide[current], color, groups)

	## With DLSS Ray Reconstruction: one composing pass of the unsmoothed light
	## (the same relighting as the last smoothing pass), writing the guides.
	func _reconstruction_pass(buffers: RenderSceneBuffersRD, frame_only: Array[RDUniform], light: RID, guide: RID, color: RID, groups: Vector3i) -> void:
		var depth := RDUniform.new()
		depth.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
		depth.binding = 10
		depth.add_id(_nearest)
		depth.add_id(buffers.get_depth_layer(0))
		var normal := RDUniform.new()
		normal.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
		normal.binding = 11
		normal.add_id(_nearest)
		normal.add_id(buffers.get_texture("forward_clustered", "normal_roughness"))
		var filter_set: Array[RDUniform] = [_image(0, light), _image(1, guide), _image(2, _images[4]), _image(3, color), _image(4, _images[6]), _image(5, _images[7]),
			_image(6, _rr_images[0]), _image(7, _rr_images[1]), _image(8, _rr_images[2]), _image(9, _rr_images[3]), depth, normal]
		var push := PackedInt32Array([4, 1, 0, 0]).to_byte_array()
		var list := _rd.compute_list_begin()
		_rd.compute_list_bind_compute_pipeline(list, _rr_pipeline)
		_rd.compute_list_bind_uniform_set(list, UniformSetCacheRD.get_cache(_rr_shader, 0, frame_only), 0)
		_rd.compute_list_bind_uniform_set(list, UniformSetCacheRD.get_cache(_rr_shader, 1, filter_set), 1)
		_rd.compute_list_set_push_constant(list, push, push.size())
		_rd.compute_list_dispatch(list, groups.x, groups.y, 1)
		_rd.compute_list_end()

	## The guide program and the four guides at `size` (made when first needed).
	func _rr_ready(size: Vector2i) -> bool:
		_rr_program()
		if _rr_state < 0: return false
		if size != _rr_size:
			_free_rr_images()
			for i in 4:
				var format := RDTextureFormat.new()
				format.width = size.x
				format.height = size.y
				format.format = RenderingDevice.DATA_FORMAT_R16_SFLOAT if i == 3 else RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT
				format.usage_bits = RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT
				var image := _rd.texture_create(format, RDTextureView.new())
				if not image.is_valid():
					_free_rr_images()
					return false
				_rr_images.append(image)
			_rr_size = size
		return true

	## The guide-writing composing program and its pipeline, made once (with
	## the rest of the GPU side, so turning Ray Reconstruction on does not
	## stall a battle while the driver compiles it).
	func _rr_program() -> void:
		if _rr_state != 0: return
		_rr_state = -1
		_rr_shader = _create(_programs().get("rr"), [RenderingDevice.SHADER_STAGE_COMPUTE], "Path trace reconstruction guides")
		if _rr_shader.is_valid(): _rr_pipeline = _rd.compute_pipeline_create(_rr_shader)
		if _rr_pipeline.is_valid(): _rr_state = 1
		else:
			_mutex.lock()
			_rr_counts.guides_failed = true
			_mutex.unlock()

	func _free_rr_images() -> void:
		for rid in _rr_images: if rid.is_valid(): _rd.free_rid(rid)
		_rr_images.clear()
		_rr_size = Vector2i.ZERO

	static func _put4(data: PackedByteArray, at: int, v: Vector4) -> int:
		data.encode_float(at, v.x)
		data.encode_float(at + 4, v.y)
		data.encode_float(at + 8, v.z)
		data.encode_float(at + 12, v.w)
		return at + 16

	func _map_texture(texture: Texture2D, srgb := false) -> RID:
		if texture != null:
			var rid := RenderingServer.texture_get_rd_texture(texture.get_rid(), srgb)
			if rid.is_valid(): return rid
		return _map_fallback

	static func _sampled(binding: int, texture: RID, sampler: RID) -> RDUniform:
		var uniform := RDUniform.new()
		uniform.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
		uniform.binding = binding
		uniform.add_id(sampler)
		uniform.add_id(texture)
		return uniform

	static func _storage(binding: int, buffer: RID) -> RDUniform:
		var uniform := RDUniform.new()
		uniform.uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
		uniform.binding = binding
		uniform.add_id(buffer)
		return uniform

	static func _image(binding: int, texture: RID) -> RDUniform:
		var uniform := RDUniform.new()
		uniform.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
		uniform.binding = binding
		uniform.add_id(texture)
		return uniform

	func _free_all() -> void:
		if _rd == null: return
		_clear_scene()
		var owned: Array[RID] = [_tlas, _sbt, _expand_pipeline, _trace_pipeline, _filter_pipeline, _expand_shader, _trace_shader, _filter_shader,
			_expand_batch_buffer, _source, _source_uv, _indices, _corner_uv, _corner_normals, _corners, _slot_buffer, _frame_buffer, _light_buffer, _albedo, _linear, _nearest, _map_sampler, _map_fallback]
		owned.append_array(_images)
		_free_rr_images()
		owned.append_array([_rr_pipeline, _rr_shader])
		for rid in owned:
			if rid.is_valid(): _rd.free_rid(rid)
		_images.clear()
		_rr_shader = RID()
		_rr_pipeline = RID()
		_rr_state = 0
		_rr_was = false
		_rr_trusted_was = false
		_tlas = RID()
		_sbt = RID()
		_tlas_capacity = 0
		_normal_capacity = 0
		_size = Vector2i.ZERO
		for rid_name: StringName in [&"_expand_shader", &"_expand_pipeline", &"_trace_shader", &"_trace_pipeline", &"_filter_shader", &"_filter_pipeline",
				&"_expand_batch_buffer", &"_source", &"_source_uv", &"_indices", &"_corners", &"_corner_uv", &"_corner_normals", &"_slot_buffer", &"_frame_buffer", &"_light_buffer",
				&"_albedo", &"_linear", &"_nearest", &"_map_sampler", &"_map_fallback"]:
			set(rid_name, RID())
		_mutex.lock()
		_ready_state = UNTRIED
		_mutex.unlock()
