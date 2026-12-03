extends SceneTree
## Bounded fireball ownership, cycle/placement and real native source checks.
const NightLights := preload("res://src/render/arena_night_lights.gd")
var checks := 0
var failures := 0

func _initialize() -> void: _run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	print(("PASS: " if ok else "FAIL: ") + message)
	if not ok: failures += 1

func _run() -> void:
	var fires := NightLights.new()
	root.add_child(fires)
	fires.build(null, "Red.001", func(x: float, z: float) -> float: return x * 0.1 + z * 0.02)
	check(fires.lamps.size() == NightLights.COUNT and fires.flames.size() == NightLights.COUNT and NightLights.COUNT <= 2, "two reusable arena fires leave six Compatibility light slots for native spell effects")
	check(not fires.visible and not fires.is_processing(), "building a scene does not create visible daytime fire")
	var safe := true
	for lamp: OmniLight3D in fires.lamps:
		var radius := Vector2(lamp.position.x, lamp.position.z).length()
		safe = safe and radius - NightLights.FIRE_SIZE * 0.5 > 12.134
		var ground := lamp.position.x * 0.1 + lamp.position.z * 0.02
		safe = safe and absf(lamp.position.y - ground - NightLights.HEIGHT) < 0.001
	check(safe, "hovering source bounds stay outside every creature slot and above their actual local ground")
	check(NightLights.strength_at(0.5) == 0.0 and NightLights.strength_at(0.7) == 0.0 and NightLights.strength_at(0.75) == 1.0 and NightLights.strength_at(0.79) == 1.0 and NightLights.strength_at(0.0) == 1.0, "golden hour stays clear, while the start of evening and night request full fire strength")
	check(NightLights.strength_at(0.25) == 0.0 and NightLights.strength_at(0.25 - 0.00000001) == 0.0 and NightLights.strength_at(0.75 - 0.00000001) == 1.0 and NightLights.strength_at(1.75) == 1.0 and NightLights.strength_at(-0.25) == 1.0, "dawn requests zero and wrapped quarter-day boundaries are stable against floating-point noise")
	fires.set_cycle(true, 0.0)
	check(fires.target_strength == 1.0 and fires.strength == 0.0 and fires.lamps.all(func(lamp: OmniLight3D) -> bool: return lamp.light_energy == 0.0), "entering an already-dark arena sets a target without instantly creating full-strength fire or light")
	fires._process(0.01)
	check(fires.strength == 0.0 and _matched_strength(fires), "sub-interval frames do not rewrite the sprite or light before the bounded 20 Hz fade update")
	_advance(fires, NightLights.FADE_SECONDS * 0.1)
	check(fires.strength > 0.0 and fires.strength < 0.15, "the first fraction of the transition brings in only a faint fire")
	_advance(fires, NightLights.FADE_SECONDS * 0.4)
	check(absf(fires.strength - 0.5) < 0.02 and _matched_strength(fires), "halfway through entry, sprite and real light share the same half-strength fade")
	_advance(fires, NightLights.FADE_SECONDS * 0.5 + NightLights.UPDATE_STEP)
	check(fires.visible and fires.lamps.all(func(lamp: OmniLight3D) -> bool: return lamp.is_visible_in_tree() and lamp.light_energy > 0.0), "the nighttime visuals and their real local lamps activate together")
	check(fires.strength == 1.0 and NightLights.FADE_SECONDS >= 1.0 and NightLights.FADE_SECONDS <= 2.0, "evening entry reaches full visible and emitted strength in one to two seconds")
	fires.set_cycle(true, 0.5)
	check(fires.target_strength == 0.0 and fires.strength == 1.0, "jumping back to daytime starts a fade rather than popping the fires away")
	_advance(fires, NightLights.FADE_SECONDS * 0.35)
	var reversing := fires.strength
	fires.set_cycle(true, 0.0)
	check(fires.strength == reversing and fires.target_strength == 1.0, "changing a preview during a fade reverses from its current value without a jump")
	_advance(fires, NightLights.FADE_SECONDS * 0.4)
	check(fires.strength == 1.0 and _matched_strength(fires), "a reversed fade restores matching sprite and light strength")
	fires.set_cycle(true, 0.5)
	_advance(fires, NightLights.FADE_SECONDS + 0.1)
	check(fires.strength == 0.0 and not fires.visible and not fires.is_processing() and _matched_strength(fires), "a completed dawn/day fade reaches zero and stops all fire processing")
	fires.set_cycle(true, 0.0)
	_advance(fires, NightLights.FADE_SECONDS)
	fires.set_shadows(false)
	check(fires.lamps.all(func(lamp: OmniLight3D) -> bool: return not lamp.shadow_enabled), "the Shadows preference disables every fire shadow without losing illumination")
	fires.set_shadows(true)
	check(fires.lamps.filter(func(lamp: OmniLight3D) -> bool: return lamp.shadow_enabled).size() <= NightLights.SHADOW_LIMIT and (ELGlowLights.shadows_available() or fires.lamps.all(func(lamp: OmniLight3D) -> bool: return not lamp.shadow_enabled)), "raster fire shadows obey both the small budget and Compatibility exclusion")
	var ids := fires.lamps.map(func(lamp: OmniLight3D) -> int: return lamp.get_instance_id())
	var visuals := fires.flames.map(func(flame: MeshInstance3D) -> int: return flame.get_instance_id())
	var materials := fires.materials.map(func(material: ShaderMaterial) -> int: return material.get_instance_id())
	var stable := true
	for i in 2000:
		fires._process(0.05)
		for j in fires.lamps.size():
			stable = stable and fires.lamps[j].position == fires.flames[j].position and absf(fires.lamps[j].position.y - fires._origins[j].y) <= NightLights.BOB + 0.001
	check(stable and ids == fires.lamps.map(func(lamp: OmniLight3D) -> int: return lamp.get_instance_id()) and visuals == fires.flames.map(func(flame: MeshInstance3D) -> int: return flame.get_instance_id()) and materials == fires.materials.map(func(material: ShaderMaterial) -> int: return material.get_instance_id()), "a long animation reuses all nodes/materials with small bounded bob and matching light positions")
	var covered := true
	for side in 2:
		var hero := ELMeleePlayback.hero_position(side) + Vector3.UP * 1.5
		var incoming := 0.0
		for lamp: OmniLight3D in fires.lamps:
			var distance := hero.distance_to(lamp.position)
			var window := clampf(1.0 - pow(distance / lamp.omni_range, 4.0), 0.0, 1.0)
			incoming += lamp.light_energy * window * window / distance
		covered = covered and incoming > 0.20
	check(covered, "both ordinary hero positions lie inside meaningful local illumination, independently of glowing weapons")
	var tracer := ELPathTracing.new()
	var traced := []
	for lamp: OmniLight3D in fires.lamps: tracer._authored_lamp(lamp, traced)
	check(traced.size() == NightLights.COUNT and fires.lamps.all(func(lamp: OmniLight3D) -> bool: return lamp.light_cull_mask == ELCombatEffects.LIT_ADDITIVE_LAYER), "PT receives one source per fire and suppresses its raster contribution")
	tracer._restore_effect_lights()
	check(fires.lamps.all(func(lamp: OmniLight3D) -> bool: return not lamp.has_meta("cull_mask") and lamp.light_cull_mask != ELCombatEffects.LIT_ADDITIVE_LAYER), "leaving PT restores the same visible raster lamps")
	fires.set_cycle(false, 0.0)
	check(not fires.visible and not fires.is_processing() and fires.target_strength == 0.0 and fires.lamps.all(func(lamp: OmniLight3D) -> bool: return not lamp.visible and lamp.light_energy == 0.0), "disabling the cycle immediately cancels the fade and clears every source")
	fires.set_cycle(true, 0.5)
	check(not fires.visible, "daylight keeps all fires hidden")
	fires.build(null, "Dungeon.001")
	fires.set_cycle(true, 0.0)
	check(not fires.visible and not fires.outdoors, "enclosed arenas retain their authored lighting and never receive outdoor night fires")
	fires.build(null, "Blue.001")
	fires.set_cycle(true, 0.0)
	check(ids == fires.lamps.map(func(lamp: OmniLight3D) -> int: return lamp.get_instance_id()), "changing the arena setup reuses the bounded lamp pool")
	tracer.free()
	fires.free()
	_native_assets()
	print("ARENA NIGHT LIGHTS: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _advance(fires: NightLights, seconds: float) -> void:
	for i in int(round(seconds / NightLights.UPDATE_STEP)): fires._process(NightLights.UPDATE_STEP)

func _matched_strength(fires: NightLights) -> bool:
	for i in fires.lamps.size():
		if not is_equal_approx(float(fires.materials[i].get_shader_parameter("night_strength")), fires.strength): return false
		var wave := fires._clock + float(i) * 2.31
		var flicker := 1.0 + 0.035 * sin(wave * 2.3) + 0.015 * sin(wave * 5.7)
		if not is_equal_approx(fires.lamps[i].light_energy / (NightLights.ENERGY * flicker), fires.strength): return false
	return true

func _native_assets() -> void:
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json")) if FileAccess.file_exists("user://profiles.json") else null
	var paths: Dictionary = saved if saved is Dictionary else {}
	if paths.is_empty(): print("SKIP: original fire sheets require installed games in user://profiles.json")
	for edition: String in paths:
		var profile := ELProfile.new()
		if not profile.mount(edition, paths[edition]): continue
		var fires := NightLights.new()
		fires.build(profile, "Red.001")
		check(fires.native_flame and fires.materials[0].get_shader_parameter("flame_atlas") == profile.texture("Effects/SpellShop"), edition + ": the prototype uses the real native fireball atlas")
		var image := ELTexture.uncompressed(profile.texture("Effects/SpellShop").get_image())
		var bright := 0
		for y in range(image.get_height() / 4, image.get_height() / 2):
			for x in image.get_width():
				var colour := image.get_pixel(x, y)
				if colour.r > 0.5 and colour.r - colour.b > 0.2: bright += 1
		check(bright > image.get_width() * image.get_height() / 32, edition + ": selected cells contain actual warm flame, outside the smoke rows")
		fires.free()
		var arena := ELArena.new()
		root.add_child(arena)
		var built := arena.build(profile, "Red.001")
		arena.set_process(false)
		if built:
			arena.environment_settings.set_meta(ELDayNight.LIGHT_PHASE, 0.75)
			arena._process(0.0)
		check(built and is_instance_valid(arena.night_lights) and arena.night_lights.target_strength == 1.0 and arena.night_lights.strength == 0.0, edition + ": the actual arena requests full fire at evening start without bypassing the entry fade")
		if built: _advance(arena.night_lights, NightLights.FADE_SECONDS)
		check(built and is_equal_approx(arena.night_lights.strength, arena.night_lights.target_strength), edition + ": an actual arena's short entry fade settles at full evening strength")
		if built:
			arena.environment_settings.remove_meta(ELDayNight.LIGHT_PHASE)
			arena._process(0.0)
		check(built and not arena.night_lights.visible, edition + ": removing active-cycle metadata hides the real arena fires")
		arena.free()
