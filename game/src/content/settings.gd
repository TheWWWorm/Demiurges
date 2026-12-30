class_name ELSettings
extends RefCounted
## Player preferences. Each original game keeps its own settings, so every
## original option (and the volumes and movie mode) is stored per edition;
## `values` is the view of the active edition plus the shared remake-only
## settings. Call use_edition() when the active game changes.
##
## Shared remake settings: optional "menu_3d" (live Diamanda in both main menus; on by default on desktop),
## "ambience" volume, "shadows", optional "soft_shadows",
## optional "contact_shading" (short-range ambient shade on lit geometry in
## Forward+, automatically suppressed while path tracing supplies lighting),
## optional "terrain_detail" on maps and in battles, optional "enhanced_water"
## on adventure maps, optional "bloom" and "soft_particles" and "spell_light"
## (ELEffectLook: how effects look in battles and on maps; spell light is on
## by default and ELHardwareCheck turns it off on a slow device), second-game
## adventure "weather" particles, "helper_overlay" (remake-only English readouts,
## hints and shortcut buttons over the original screens; off by default),
## "antialiasing" (-1 automatic: 2x multisampling unless the renderer is a
## software one; 0 off; 1 2x; 2 4x multisampling of the 3D scenes);
## "render_scale" (30..100: the percentage of the window's width and height the
## 3D scenes are drawn at, then enlarged to it; the interface is always drawn at
## full size. An SDK upscaler sets its own and takes its place);
## "discord_activity" (the game and mode shown in the Discord desktop app);
## "renderer" (0 Compatibility, 1 Forward+ on Vulkan; applied at start) and
## "path_tracing" (traced lighting where the renderer and GPU allow it),
## "sky_light" (its sky strength, 0..2, 1 the default; lower gives deeper
## shade) and "light_bounces" (its diffuse rays per pixel, 1..4) and
## "show_fps" (a frame rate counter in a corner of the screen) and
## "hardware_check" (how far the first start's ELHardwareCheck has got);
## the Display page: "window_mode" (0 window, 1 borderless full screen, 2
## exclusive full screen), "window_width"/"window_height" (the window's size,
## 0 the default) and "frame_rate" (0 the display's refresh rate with
## V-Sync, -1 unlimited, otherwise a frame cap without V-Sync).
## Upscaling and frame generation (ELGraphicsSDK; only a Windows build whose
## engine includes the vendors' SDKs uses them, elsewhere they load and stay
## unused): "upscaler" (0 off, 1 AMD FSR, 2 NVIDIA DLSS), "upscale_quality"
## (0 full resolution: Native AA, DLAA with NVIDIA; 1 Quality, 2 Balanced, 3
## Performance),
## "frame_generation" (on or off; the upscaler's vendor, AMD without one) and
## "ray_reconstruction" (DLSS Ray Reconstruction for the path tracer).
## "duel_ai": the computer opponent in battle, both games (DUEL_AI_LEVELS:
## 0 Easy, 1 Original, 2 Smarter); "world_ai": computer players on the first
## game's map (WORLD_AI_LEVELS: 0 Original, 1 Smarter, 2 Living world). Files
## from before them carry "smart_ai" and "living_world" switches instead.
## "second_balance": the first game plays the cards both games share by the
## second game's values and rules (ELSecondBalance; needs Etherlords II).
## "astronomical_events": weekly events in solo EL1 adventures, on by default
## ("astronomical_events_on": a file saved before they were on by default
## lacks it and turns them on once). New games inherit this preference;
## saved games retain their own choice.
## "research_rules": the optional research ruleset (ELFirstResearch) in
## single-player EL1 missions (not the tutorial), off by default; inherited and retained
## as the weekly events are.
## "battle_interface": the battle panel's size (0 automatic, the sharpest
## size near the panel's former one; 1..4 one, one and a half, two or three
## screen pixels per original pixel; ELHudFrame.SIZES).
## "emotes": heroes and creatures speak in bubbles at their portraits in battle (ELDuelEmotes):
## the Smarter computer opponent's remarks and network players' emotes.
## "battle_gap", "battle_gap_2", "battle_gap_3": what the battle panel's
## readout panels show on a wide screen, first to third (each the slide of
## ELCombatGapPanel.SLIDES last chosen with its arrows; at first the
## spellbook, the heroes' graveyards and the adviser). "battle_readouts": off
## leaves that width as the plain strip, with no readouts.
## "battle_history": on (default), the battle's plays as a column at the
## left edge (ELBattleHistory) instead of the turn's cast icons.
## "camera_drag_lock": on, the automatic battle camera (its F1-F4 views)
## keeps the view and the right button does not turn it; off (default) the
## right button always turns the camera.
## "edge_rotate": second game's map, on: the left and right screen edges turn
## the camera, as in the original, and the top and bottom ones do nothing;
## off (default) every edge pans it.
## "sharper_icons" and "sharper_interface": icons, and the rest of the
## interface art, enlarged on this device by a small super-resolution
## network and drawn with more pixels at the same size (ELIconUpscale; on
## by default, unused where the build has no native library: the browser);
## "sharper_textures": opt-in 2x art for opaque 3D color textures.
## "sharper_declined": "version:factor" of the preparation prompt the player
## answered Later (it is not offered again for that screen size).
## "sharper_startup_all": the player accepted the startup offer for all art.
## Per edition (original Options screen order):
## "music"/"effects" volumes 0..1; "movies" the originals' Video key (0 none,
## 1 own size, 2 fitted); "blood"; "map_tooltips" (second game
## MouseOverTooltips); "autosave" (first game end-of-turn autosave);
## "heroes_voices"; "ambient_sounds"; "adventure_fast" (map movement 4x);
## "animated_objects"; "mouse_rotation"/"keyboard_rotation"/"mouse_scroll"/
## "keyboard_scroll" camera multipliers 0..2; "invert_rotation"; "gamma"
## -1..1; "audio_reverse"; "fog_animations"; "show_blazons"; "show_tutorial";
## "show_chat"; "use_spells"; "auto_camera"; "auto_camera_dynamics" 0..100;
## "auto_camera_view" 0..3, the battle camera view chosen with F1-F4 (the
## originals' AutoCameraView: kept for the next battles and written back);
## "hide_motion"; "hide_cast"; "combat_phases"; "heroes_casting";
## "creature_numbers"; "ability_icons"; "numbers_on_camera"; "attack_order";
## "visual_log". Several have no remake system yet and are only stored.
## "tutorial_events": the first game's shown tutorial events, one '0'/'1'
## per event id (settings.ini TutorialEvents); "show_tutorial" gates them.
## Version 4: sharpening became Off by default (the original ground is soft);
## older files still on the former default (light) move to Off.
## Version 5: one "upscaling" choice and a "frame_generation" switch replace
## "upscaler", "fsr_version", "upscale_quality" and the vendor of
## "frame_generation" (the FSR version follows the GPU).
## Version 6: the upscaler and its quality are separate choices again
## ("upscaler", "upscale_quality"); version 5 kept them in one "upscaling".
## (ELRendererChoice reads the renderer choices of this format at start-up.)
const SETTINGS_VERSION := ELRendererChoice.SETTINGS_VERSION
## The "duel_ai" and "world_ai" choices: caption, then what it does.
const DUEL_AI_LEVELS := [
	["Easy", "The original computer opponent, thinking less: it settles on its first idea for each move."],
	["Original", "The computer opponent of the original game."],
	["Smarter", "Judges positions steadily, looks at more replies and reads the fighting of the coming turns before it attacks or blocks."]]
const WORLD_AI_LEVELS := [
	["Original", "Computer players on the map act as in the original game."],
	["Smarter", "Computer heroes choose skills, buy spells and runes, and cast global spells."],
	["Living world", "Smarter, and idle computer heroes patrol their lands, raid weakly held sites, escort a weaker hero to a siege and go back for runes; each computer player keeps its own temperament."]]
const SHARED := {"menu_3d": false, "ambience": 0.55, "shadows": true, "soft_shadows": false, "contact_shading": false, "weather": true, "helper_overlay": false, "antialiasing": -1, "render_scale": 100, "sharpening": 0, "terrain_detail": false, "enhanced_water": false, "bloom": false, "soft_particles": false, "spell_light": true, "discord_activity": true, "renderer": 0, "renderer_auto": true, "path_tracing": false, "sky_light": 1.0, "light_bounces": 2, "show_fps": false, "hardware_check": 0, "free_movement": true, "duel_ai": 2, "world_ai": 1, "battle_estimate": false, "cast_icons": true, "first_battle_dome": true, "first_battle_start_still": false, "first_shore_objects": true, "second_balance": false,
	"astronomical_events": true, "astronomical_events_on": true, "research_rules": false,
	"day_night_cycle": true, "day_night_preview": 0, "day_night_length": 2,
	"window_mode": 1, "window_width": 0, "window_height": 0, "frame_rate": 0,
	"upscaler": 0, "upscale_quality": 1, "frame_generation": false, "ray_reconstruction": false, "battle_interface": 0, "battle_gap": 0, "battle_gap_2": 2, "battle_gap_3": 1, "battle_readouts": true, "battle_history": true, "emotes": true, "camera_drag_lock": false, "edge_rotate": false,
	"sharper_icons": true, "sharper_interface": true, "sharper_textures": false, "sharper_declined": "", "sharper_startup_all": false}
const EDITION := {"music": 0.55, "effects": 0.8, "movies": 2, "blood": true, "map_tooltips": true, "autosave": true,
	"heroes_voices": true, "ambient_sounds": true, "adventure_fast": false, "animated_objects": true,
	"mouse_rotation": 1.0, "keyboard_rotation": 1.0, "mouse_scroll": 1.0, "keyboard_scroll": 1.0,
	"invert_rotation": false, "gamma": 0.0, "audio_reverse": false, "fog_animations": true, "show_blazons": true,
	"show_tutorial": true, "show_chat": true, "use_spells": true, "auto_camera": true, "auto_camera_dynamics": 50, "auto_camera_view": 0,
	"hide_motion": false, "hide_cast": false, "combat_phases": true, "heroes_casting": true, "creature_numbers": true,
	"ability_icons": true, "numbers_on_camera": true, "attack_order": true, "visual_log": false, "tutorial_events": "", "hotkeys": {}}
## Shipped settings.ini values that differ from the common defaults.
const EDITION_DEFAULTS := {"el1": {}, "el2": {"auto_camera_dynamics": 96, "visual_log": true}}
## Value ranges: [min, max] for numbers; bools are checked by type.
const RANGES := {"music": [0.0, 1.0], "effects": [0.0, 1.0], "ambience": [0.0, 1.0], "mouse_rotation": [0.0, 2.0],
	"keyboard_rotation": [0.0, 2.0], "mouse_scroll": [0.0, 2.0], "keyboard_scroll": [0.0, 2.0], "gamma": [-1.0, 1.0],
	"auto_camera_dynamics": [0, 100], "auto_camera_view": [0, 3], "movies": [0, 2], "antialiasing": [-1, 2], "render_scale": [30, 100], "sharpening": [0, 2], "renderer": [0, 1], "hardware_check": [0, 3],
	"sky_light": [0.0, 2.0], "light_bounces": [1, 4], "day_night_preview": [0, 4], "day_night_length": [0, 3],
	"window_mode": [0, 2], "window_width": [0, 16384], "window_height": [0, 16384], "frame_rate": [-1, 1000], "upscale_quality": [0, 3],
	"battle_interface": [0, 4], "battle_gap": [0, 5], "battle_gap_2": [0, 5], "battle_gap_3": [0, 5], "duel_ai": [0, 2], "world_ai": [0, 2]}

## Context, caption, then the default keys for each edition ([KEY_NONE]: the
## action has no key until the player gives it one). Empty means the
## action is unavailable in that edition.
const HOTKEYS := {
	"end_phase": ["Battle", "End phase", [KEY_MASK_CTRL | KEY_E], [KEY_TAB]],
	"attack_all": ["Battle", "Attack with all ready creatures", [KEY_MASK_ALT | KEY_A], [KEY_MASK_ALT | KEY_A]],
	"auto_combat": ["Battle", "Toggle auto combat", [KEY_MASK_ALT | KEY_C], [KEY_MASK_ALT | KEY_C]],
	"skip": ["Battle", "Skip battle animation", [KEY_SPACE], [KEY_SPACE]],
	"battle_save": ["Battle", "Quick save", [KEY_F5], [KEY_F5]],
	"battle_load": ["Battle", "Quick load", [KEY_F9], [KEY_F9]],
	"reset_camera": ["Battle", "Reset camera", [KEY_R], [KEY_R]],
	"first_person": ["Battle", "First-person view (walk the field)", [KEY_F], [KEY_F]],
	"combat_log": ["Battle", "Combat log", [KEY_L], [KEY_L]],
	"emotes": ["Battle", "Speak to the opponent", [KEY_T], [KEY_T]],
	"artifacts": ["Battle", "Show artifacts", [], [KEY_A]],
	"hand": ["Battle", "Show spells in hand", [], [KEY_H]],
	"enchantments": ["Battle", "Show enchantments", [], [KEY_E]],
	"graveyard": ["Battle", "Show graveyard", [], [KEY_G]],
	"battle_slot_1": ["Battle", "Spell or artifact slot 1", [], [KEY_1]],
	"battle_slot_2": ["Battle", "Spell or artifact slot 2", [], [KEY_2]],
	"battle_slot_3": ["Battle", "Spell or artifact slot 3", [], [KEY_3]],
	"battle_slot_4": ["Battle", "Spell or artifact slot 4", [], [KEY_4]],
	"battle_slot_5": ["Battle", "Spell or artifact slot 5", [], [KEY_5]],
	"battle_slot_6": ["Battle", "Spell or artifact slot 6", [], [KEY_6]],
	"battle_remake_menu": ["Battle", "Remake menu…", [KEY_F11], [KEY_F11]],
	"end_day": ["Map", "End turn or day", [KEY_MASK_CTRL | KEY_E, KEY_N], [KEY_MASK_CTRL | KEY_E]],
	"inventory": ["Map", "Spellbook or inventory", [KEY_I], [KEY_I]],
	"skills": ["Map", "Skills", [KEY_K], [KEY_K]],
	"skill_offer_1": ["Map", "Level-up skill choice 1", [], [KEY_1]],
	"skill_offer_2": ["Map", "Level-up skill choice 2", [], [KEY_2]],
	"skill_offer_3": ["Map", "Level-up skill choice 3", [], [KEY_3]],
	"notebook": ["Map", "Notebook", [], [KEY_N]],
	"global_spells": ["Map", "Global spells", [KEY_G], []],
	"cancel_order": ["Map", "Cancel hero order", [KEY_BACKSPACE], []],
	"map_save": ["Map", "Quick save", [KEY_F5], [KEY_F5]],
	"map_load": ["Map", "Quick load", [KEY_F8, KEY_F9], [KEY_F8, KEY_F9]],
	"step_down_left": ["Map", "Step down-left", [KEY_KP_1], []],
	"step_down": ["Map", "Step down", [KEY_KP_2], []],
	"step_down_right": ["Map", "Step down-right", [KEY_KP_3], []],
	"step_left": ["Map", "Step left", [KEY_KP_4], []],
	"step_right": ["Map", "Step right", [KEY_KP_6], []],
	"step_up_left": ["Map", "Step up-left", [KEY_KP_7], []],
	"step_up": ["Map", "Step up", [KEY_KP_8], []],
	"step_up_right": ["Map", "Step up-right", [KEY_KP_9], []],
	"center_hero": ["Map", "Center on hero", [KEY_HOME], [KEY_HOME, KEY_H]],
	"map_first_person": ["Map", "First-person view (walk the map)", [KEY_F], [KEY_F]],
	"map_remake_menu": ["Map", "Remake menu…", [KEY_F11], [KEY_F11]],
	"shop_confirm": ["Shops", "Confirm trade", [KEY_ENTER, KEY_KP_ENTER], [KEY_ENTER, KEY_KP_ENTER]],
	"shop_buy": ["Shops", "Stage a purchase", [KEY_B], []],
	"shop_undo": ["Shops", "Undo purchase or put back spell", [KEY_U], [KEY_BACKSPACE]],
}
const HOTKEY_MODIFIERS := KEY_MASK_CTRL | KEY_MASK_ALT | KEY_MASK_SHIFT | KEY_MASK_META

var values := {}
var edition := ""
var _editions := {}

func _init() -> void:
	values = SHARED.duplicate()
	values.menu_3d = OS.has_feature("pc") and not OS.has_feature("web")
	values.merge(EDITION, true)
	# ELHardwareCheck never runs on the web or a handheld, so there is nothing
	# there to weigh spell light against the device: it starts off instead.
	if OS.has_feature("web") or OS.has_feature("mobile"): values.spell_light = false
	# Sharper icons need the native library and a few cores to spare.
	if not ELIconUpscale.recommended():
		values.sharper_icons = false
		values.sharper_interface = false

static func defaults(id: String) -> Dictionary:
	var result := EDITION.duplicate()
	result.merge(EDITION_DEFAULTS.get(id, {}), true)
	return result

## Switches the per-edition part of `values` to `id`, keeping the current
## edition's values for later.
func use_edition(id: String) -> void:
	if id == edition or id.is_empty(): return
	if not edition.is_empty(): _editions[edition] = _edition_part()
	else:
		# Values changed before any edition was chosen belong to both editions.
		var flat := defaults("")
		for each: String in ["el1", "el2"]:
			var part: Dictionary = _editions.get(each, defaults(each))
			for key: String in EDITION:
				if key != "hotkeys" and values[key] != flat[key]: part[key] = values[key]
			_editions[each] = part
	edition = id
	var part: Dictionary = _editions.get(id, defaults(id))
	for key: String in EDITION: values[key] = part.get(key, defaults(id)[key])
	ELUiSounds.use_volumes(values)

## The stored values of one edition (the active one reads `values`).
func edition_values(id: String) -> Dictionary:
	if id == edition: return _edition_part()
	return _editions.get(id, defaults(id)).duplicate()

## The 3D multisampling the "antialiasing" preference (`choice`) asks for on
## the video adapter named `adapter`.
static func multisampling(choice: int, adapter: String) -> Viewport.MSAA:
	if choice < 0: choice = 0 if adapter.to_lower().contains("llvmpipe") or adapter.to_lower().contains("software") else 1
	return [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][clampi(choice, 0, 2)]

## Applies the display preferences to the window's viewport.
static func apply_display(viewport: Viewport, preferences: Dictionary) -> void:
	if viewport == null: return
	viewport.msaa_3d = multisampling(int(preferences.get("antialiasing", -1)), RenderingServer.get_video_adapter_name())
	# Compatibility uses the wider 13-tap filter at High; Low and Medium both
	# use the same 5-tap filter. Keep the project default when the option is off.
	var shadow_quality := RenderingServer.SHADOW_QUALITY_SOFT_HIGH if preferences.get("soft_shadows", false) else int(ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/soft_shadow_filter_quality", RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW))
	RenderingServer.directional_soft_shadow_filter_set_quality(shadow_quality)
	ELShadowGrid.use_quality(bool(preferences.get("soft_shadows", false)))
	apply_render_scale(viewport, int(preferences.get("render_scale", 100)))
	# An SDK upscaler on the window replaces the smoothing (stock engines: none).
	ELGraphicsSDK.apply_upscaling(viewport, preferences)

## The 3D scene is drawn at `percent` of the window's width and height and
## enlarged; the interface over it keeps the window's own pixels. Forward+
## enlarges with FSR 1, which keeps edges crisper than plain filtering.
static func apply_render_scale(viewport: Viewport, percent: int) -> void:
	# While an SDK upscaler runs, the scale is its own; this one returns after it.
	if viewport.has_meta(ELGraphicsSDK.SAVED_SCALING): viewport.set_meta(ELGraphicsSDK.SAVED_SCALING, [scaling_mode(percent), scale_of(percent)])
	else:
		viewport.scaling_3d_mode = scaling_mode(percent) as Viewport.Scaling3DMode
		viewport.scaling_3d_scale = scale_of(percent)

static func scale_of(percent: int) -> float:
	return clampi(percent, RANGES.render_scale[0], RANGES.render_scale[1]) / 100.0

static func scaling_mode(percent: int) -> int:
	return Viewport.SCALING_3D_MODE_FSR if percent < 100 and RenderingServer.get_current_rendering_method() == "forward_plus" else Viewport.SCALING_3D_MODE_BILINEAR

## Window mode, window size and frame rate (the remake's Display page).
static func apply_window(preferences: Dictionary) -> void:
	if OS.has_feature("web") or OS.has_feature("mobile") or DisplayServer.get_name() == "headless": return
	var screen := DisplayServer.window_get_current_screen()
	match int(preferences.get("window_mode", SHARED.window_mode)):
		1:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		2:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
		_:
			if DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			var wanted := Vector2i(int(preferences.get("window_width", 0)), int(preferences.get("window_height", 0)))
			if wanted.x > 0 and wanted.y > 0 and DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_WINDOWED:
				var usable := DisplayServer.screen_get_usable_rect(screen)
				wanted = wanted.min(usable.size)
				if DisplayServer.window_get_size() != wanted:
					DisplayServer.window_set_size(wanted)
					DisplayServer.window_set_position(usable.position + (usable.size - wanted) / 2)
	var rate := int(preferences.get("frame_rate", 0))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if rate == 0 else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = maxi(0, rate)

## Windows can move a borderless fullscreen window off its monitor bounds.
## Godot only reapplies the bounds when entering fullscreen from another mode.
static func restore_borderless_window() -> void:
	var mode := DisplayServer.window_get_mode()
	if mode == DisplayServer.WINDOW_MODE_MINIMIZED: return
	var screen := DisplayServer.window_get_current_screen()
	if mode == DisplayServer.WINDOW_MODE_FULLSCREEN:
		if DisplayServer.window_get_position() == DisplayServer.screen_get_position(screen) and DisplayServer.window_get_size() == DisplayServer.screen_get_size(screen): return
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		if DisplayServer.window_get_current_screen() != screen:
			DisplayServer.window_set_current_screen(screen)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)

## Window sizes offered on the Display page: common ones that fit the screen,
## and the screen's own.
static func window_sizes() -> Array[Vector2i]:
	var screen := DisplayServer.screen_get_size(DisplayServer.window_get_current_screen())
	var result: Array[Vector2i] = []
	for size: Vector2i in [Vector2i(1024, 768), Vector2i(1280, 720), Vector2i(1280, 800), Vector2i(1280, 1024), Vector2i(1366, 768),
			Vector2i(1440, 900), Vector2i(1600, 900), Vector2i(1680, 1050), Vector2i(1920, 1080), Vector2i(1920, 1200),
			Vector2i(2560, 1080), Vector2i(2560, 1440), Vector2i(2560, 1600), Vector2i(3440, 1440), Vector2i(3840, 2160)]:
		if size.x <= screen.x and size.y <= screen.y: result.append(size)
	if screen.x > 0 and not result.has(screen): result.append(screen)
	return result

## Frame rates offered: 0 (the display's own, V-Sync), caps and -1 (none).
const FRAME_RATES := [0, 30, 60, 75, 90, 100, 120, 144, 165, 180, 240, 360, -1]

func _edition_part() -> Dictionary:
	var part := {}
	for key: String in EDITION: part[key] = values.get(key, EDITION[key])
	return part

static func _clean(key: String, value: Variant, fallback: Variant) -> Variant:
	if key == "hotkeys":
		var result := {}
		if value is Dictionary:
			for action: String in HOTKEYS:
				var code: Variant = value.get(action)
				if (code is int or code is float) and is_finite(float(code)) and float(code) == floor(float(code)) and code > 0 and code <= 0x7fffffff:
					result[action] = int(code)
		return result
	if fallback is bool: return value if value is bool else fallback
	if fallback is String: return value if value is String and value.length() <= 256 and value.replace("0", "").replace("1", "").is_empty() else fallback
	if not (value is int or value is float) or not is_finite(float(value)): return fallback
	var bounds: Array = RANGES.get(key, [])
	if fallback is int:
		var number := int(value)
		return clampi(number, int(bounds[0]), int(bounds[1])) if not bounds.is_empty() else number
	return clampf(float(value), float(bounds[0]), float(bounds[1])) if not bounds.is_empty() else float(value)

static func hotkey_defaults(id: String, action: String) -> Array:
	return HOTKEYS[action][3 if id == "el2" else 2]

func hotkey_overrides(id: String) -> Dictionary:
	return values.hotkeys if id == edition else _editions.get(id, {}).get("hotkeys", {})

static func hotkey_action(preferences: ELSettings, id: String, group: String, event: InputEventKey) -> String:
	var overrides := preferences.hotkey_overrides(id) if preferences != null and event.device != InputEvent.DEVICE_ID_EMULATION else {}
	var logical := int(event.get_keycode_with_modifiers())
	var physical := int(event.get_physical_keycode_with_modifiers())
	for action: String in HOTKEYS:
		var defaults := hotkey_defaults(id, action)
		if HOTKEYS[action][0] != group or defaults.is_empty(): continue
		var keys: Array = [overrides[action]] if overrides.has(action) else defaults
		# KEY_NONE marks an action without a key: nothing presses it.
		if keys.has(KEY_NONE) and keys.size() == 1: continue
		if logical in keys or physical in keys: return action
	return ""

func set_hotkey(id: String, action: String, code: int) -> String:
	var group: String = HOTKEYS[action][0]
	var key := code & ~HOTKEY_MODIFIERS
	if key in [0, KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META, KEY_ESCAPE, KEY_F1, KEY_F2, KEY_F3, KEY_F4, KEY_F6, KEY_F7, KEY_F10, KEY_QUOTELEFT,
			KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_PAGEUP, KEY_PAGEDOWN] or (group == "Map" and (key in [KEY_W, KEY_A, KEY_S, KEY_D] or (id == "el1" and key == KEY_H))):
		return "This key is reserved."
	if (group != "Battle" and key == KEY_TAB) or (group == "Battle" and key in [KEY_ENTER, KEY_KP_ENTER]): return "This key is reserved."
	var overrides := hotkey_overrides(id).duplicate()
	for other: String in HOTKEYS:
		if other == action or HOTKEYS[other][0] != group: continue
		var defaults := hotkey_defaults(id, other)
		if defaults.is_empty(): continue
		if code in ([overrides[other]] if overrides.has(other) else defaults): return "This shortcut is already assigned."
	overrides[action] = code
	_set_hotkeys(id, overrides)
	return ""

func reset_hotkeys(id: String) -> void:
	_set_hotkeys(id, {})

## Puts back an edition's custom shortcuts (as hotkey_overrides() gave them).
func set_hotkeys(id: String, overrides: Dictionary) -> void:
	_set_hotkeys(id, overrides.duplicate())

func _set_hotkeys(id: String, overrides: Dictionary) -> void:
	if id == edition: values.hotkeys = overrides
	else:
		if not _editions.has(id): _editions[id] = defaults(id)
		_editions[id].hotkeys = overrides

## Reads the file. A file from before per-edition settings (flat keys) gives
## its values to both editions. With no active edition, the edition that was
## active when the file was saved becomes active.
func load_file(path := "user://settings.json") -> void:
	if not FileAccess.file_exists(path): return
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if raw is not Dictionary: return
	var shared: Dictionary = raw.get("shared", raw) if raw.get("shared") is Dictionary else raw
	var version: Variant = raw.get("version", 0)
	if (version is int or version is float) and version < SETTINGS_VERSION: shared = migrate_upscaling(shared, int(version))
	for key: String in SHARED: values[key] = _clean(key, shared.get(key), values[key])
	if not shared.has("astronomical_events_on"): values.astronomical_events = true
	# Saved before this was recorded: Compatibility may have been the game's own
	# step back, so the launcher picks once more; Vulkan was chosen.
	if shared.has("renderer") and not shared.has("renderer_auto"): values.renderer_auto = int(values.renderer) == 0
	# Before the AI choices: a "smarter computer players" switch and a
	# "living world" switch.
	if not shared.has("duel_ai") and shared.get("smart_ai") is bool: values.duel_ai = 2 if shared.smart_ai else 1
	if not shared.has("world_ai") and shared.get("smart_ai") is bool:
		values.world_ai = 0 if not shared.smart_ai else (2 if shared.get("living_world") == true else 1)
	ELGraphicsSDK.normalize(values)
	var current := edition
	var legacy: bool = (version is int or version is float) and version < SETTINGS_VERSION
	if (version is int or version is float) and version < 4 and int(values.sharpening) == 1: values.sharpening = 0
	for id: String in ["el1", "el2"]:
		var source: Variant = raw.get(id) if raw.get(id) is Dictionary else raw
		var part := defaults(id)
		for key: String in EDITION: part[key] = _clean(key, source.get(key), part[key])
		# Older files saved EL2's bright default even when Gamma was untouched.
		# The Options slider uses steps of 0.02, so it could not set this value.
		if legacy and id == "el2" and is_equal_approx(float(part.gamma), 0.071429):
			part.gamma = EDITION.gamma
		_editions[id] = part
	# Without an active edition, the edition active when the file was saved
	# becomes the active one.
	var shown := current if not current.is_empty() else str(raw.get("edition", ""))
	if _editions.has(shown):
		edition = shown
		var part: Dictionary = _editions[shown]
		for key: String in EDITION: values[key] = part[key]
	else:
		# No edition yet: a value both editions share is shown (a file saved
		# before any edition was chosen holds the same values in both).
		var flat := defaults("")
		for key: String in EDITION:
			values[key] = _editions.el1[key] if _editions.el1[key] == _editions.el2[key] else flat[key]
	ELUiSounds.use_volumes(values)

## Older upscaling settings (file `version`). Before version 5:
## "frame_generation" was 0 off, 1 AMD, 2 NVIDIA (the vendors never mixed)
## and becomes a switch; "fsr_version" goes (FSR follows the GPU). Version 5:
## "upscaling" (0 off, else the vendor times ten plus the quality) becomes
## "upscaler" and "upscale_quality". Returns a copy.
static func migrate_upscaling(shared: Dictionary, version: int) -> Dictionary:
	var result := shared.duplicate()
	var number := func(key: String, fallback: int) -> int:
		var value: Variant = shared.get(key)
		return int(value) if (value is int or value is float) and is_finite(float(value)) else fallback
	if version == 5:
		var code: int = number.call("upscaling", 0)
		var vendor := code / 10 if code > 0 else 0
		result.upscaler = vendor if vendor in [ELGraphicsSDK.AMD, ELGraphicsSDK.NVIDIA] and code % 10 <= 3 else 0
		result.upscale_quality = code % 10 if result.upscaler != 0 else 1
		result.erase("upscaling")
		return result
	var upscaler: int = number.call("upscaler", 0)
	var generation: int = number.call("frame_generation", 0)
	# Only the pairs the older settings allowed keep frame generation on.
	result.frame_generation = (generation == ELGraphicsSDK.NVIDIA and upscaler == ELGraphicsSDK.NVIDIA) \
		or (generation == ELGraphicsSDK.AMD and upscaler != ELGraphicsSDK.NVIDIA)
	result.erase("fsr_version")
	return result

func save_file(path := "user://settings.json") -> bool:
	ELUiSounds.use_volumes(values)
	var data := {"version": SETTINGS_VERSION, "shared": {}}
	for key: String in SHARED: data.shared[key] = values[key]
	# Values set before any edition was chosen belong to both editions.
	for id: String in ["el1", "el2"]:
		data[id] = edition_values(id) if not edition.is_empty() else _edition_part()
		if edition.is_empty() and _editions.has(id): data[id].hotkeys = hotkey_overrides(id)
	if not edition.is_empty(): data["edition"] = edition
	# A failed write keeps the previous settings.
	return ELSafeFile.write_text(path, JSON.stringify(data))
