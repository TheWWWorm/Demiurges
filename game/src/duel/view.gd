## Modified for the EL1 Naval Worlds release, 18 November 2026.
extends Node3D
## Runtime composition: profile-owned content -> rules -> scene and controls.

const ACCENT := Color("e0af68")
const INK := Color("e5e3da")
const MUTED := Color("a8b4b1")
const TRANSLATION_USERS := &"remake_translation_users"
var profiles: Dictionary = {}
var profile: ELProfile:
	set(value):
		profile = value
		# The remake's own screens follow the language of the game in use.
		ELRemakeText.use(_shown_profile())
## Heading of the X dialog: ether for most spells, health for Channel.
var power_heading: Label
var duel: ELDuel
var allods: ELAllodsSession
var stage: Node3D
var camera: Camera3D
var models: Dictionary = {}
## The first game's White Lord in his last battle: his shells and descent.
var white_lord: ELWhiteLordArmour
var labels: Dictionary = {}
## The last rules record of each creature shown, for rows during playback.
var homes: Dictionary = {}
var ui: Control
var header: HBoxContainer
var hand: HBoxContainer
## Right-button strip preview (see _right_button).
var strip_preview := -1
var right_down := false
var right_from := Vector2.ZERO
## The original list look for hand and artifact slots (ELListLook) and the
## layer behind the card rail that shows the frame tile in its empty slots.
var list_look: ELListLook
var list_look_profile: ELProfile
var hand_frames: Control
var status: Label
var phase_label: Label
const PHASE_CAPTION_FONT_SIZE := 15
var _phase_caption_rect := Rect2()
var hero_buttons: Array[Button] = []
var end_button: Button
## The end-of-phase socket's original art and shutter, drawn under end_button
## (which keeps the text mode of the post-battle "Continue" control).
var end_face: ELCutPartButton
var attack_button: ELCutPartButton
## The battle tooltips in the original frame (ELCombatTooltip).
var combat_tip: ELCombatTooltip
## The heroes' remarks at their portraits (option "emotes"): what the
## computer opponent remarks on, and the bubbles with the choice of six.
var duel_emotes := ELDuelEmotes.new()
var emote_view: ELDuelEmoteView
var game_console: ELGameConsole
var touch_input: ELTouchInput
## Auto combat: the computer plays the human side until stopped (CombatMenu3
## starts it, AutoCombatOff or CombatMenu3 again stops it).
var auto_combat := false
## Hot seat: the side whose player confirmed the hand-over box (-1 none yet)
## and whether a hand-over box is waiting.
var hot_side := -1
var hot_pending := false
## Hot seat: each side's own camera [target, yaw, pitch, distance] ([] before
## that player's first turn of the round).
var hot_views := [[], []]
var auto_button: ELCutPartButton
## The original game-menu button, top right: the first game's Options wrench
## (DisconnectButton art) or the second game's Esc-menu button. Right-click
## opens the remake menu. Without original art the text button stands in.
var game_menu_button: ELCutPartButton
## Whether this edition's corner menu control has its original art.
var _game_menu_art := false
var menu_button: Button
const GAME_MENU_ART := {"el1": ["DisconnectButton", Rect2(740, 279, 52, 49)], "el2": ["AdvPanelOptionsBtn", Rect2(595, 549, 56, 40)]}
var auto_off_button: ELCutPartButton
var profile_select: OptionButton
var mode_select: OptionButton
var log_text: RichTextLabel
var logs: Array[String] = []
var notice: Label
var selection := -1
## Hand rail cards seen at the last refresh ("side:key:card"), for the drop-in.
var _rail_seen := {}
var _rail_seen_side := -1
var _rail_seen_duel: WeakRef = null
var selection_power := 0
## The original X choice in the combat panel (ManaOk / ManaCancel /
## IncreaseMana / DecreaseMana); `power_amount` is its value.
var power_dialog: ELCombatManaPanel
var power_amount: Range
var power_preview: Label
var pending_power: Dictionary = {}
var exchange_target := -1
var selected_creature := -1
## The phase the selection was clicked in (_phase_mark); see _target.
var selection_phase := ""
var ai_clock := 0.0
var ai_frame_budget := ELPracticeAI.FrameBudget.new()
var demo := false
var updating := false
## Full panel rebuilds (_refresh) and strip rebuilds (_fill_strip) so far,
## read by the many-enchantments check to keep per-frame work bounded.
var refresh_count := 0
var strip_fill_count := 0
## Figure effects started this frame, by effect and figure (_figure_effect).
const SAME_FRAME_EFFECTS := 3
var _figure_effect_frame := -1
var _figure_effects_now := {}
var launch_profile := "el1"
## Starts as the launched game does (front end, start-up offers) though the
## scene is not the main one: for checks that drive the real start.
var launch_as_game := false
var capture_path := ""
var capture_after := 3.0
## Debug: "--open-options=WHERE:PAGE" opens the merged Options screen at start
## (WHERE "menu" over the main menu, "battle" over the battle; "remake" opens
## the remake menu instead), for screenshots with --capture.
var _debug_options := ""
## Debug: "--campaign-probe=MODE" drives the campaign screens for
## screenshots (ELCampaignProbe).
var _campaign_probe := ""
var elapsed := 0.0
var content_setup: ELContentSetup
var arena: ELArena
## Experimental path-traced battle lighting (F7), where the renderer allows it.
## ELPathTracing, or null where the engine has none (ELPathTracingSupport).
var path_tracing: Node
## Optional DLSS / FSR upscaling and frame generation (Windows SDK builds).
var graphics_sdk: ELGraphicsSDK
## Updates the Graphics page's Ray Reconstruction row (while it is shown).
var _ray_reconstruction_refresh := Callable()
## The game and mode shown in the Discord desktop app (optional).
var discord: ELDiscordPresence
const TwitchChat := preload("res://src/twitch/chat.gd")
var twitch: TwitchChat
var hud: ELHudFrame
## Original Hand / Artifacts radio pair and the side counters (ELCombatRail).
var rail: ELCombatRail
## The battle panel's extra width on wide screens: one readout panel
## (ELCombatGapPanel) for every GAP_PANEL_WIDTH of it, side by side, each
## with its own remembered slide (GAP_KEYS); and the adviser one of the
## slides shows. `gap_panel` is the first.
const GAP_KEYS := ["battle_gap", "battle_gap_2", "battle_gap_3"]
const GAP_PANEL_WIDTH := 256.0
var gap_panels: Array[ELCombatGapPanel] = []
## The second camera the panels' "watch" readout shows (ELCombatWatch).
var combat_watch: ELCombatWatch
## The panels' "runner" readout (ELLaneRunner), built on first showing.
var lane_runner: ELLaneRunner
var gap_panel: ELCombatGapPanel
var advisor := ELCombatAdvisor.new()
var hud_root: Control
var hero_values: Array[Label] = []
var hero_names: Array[Label] = []
var portraits: Array[TextureRect] = []
var menu: PanelContainer
var card_scroll: ScrollContainer
var camera_yaw := -0.38
var camera_pitch := 0.7
var camera_distance := 24.0
## The named camera effect playing over the view, if any (see _start_shake).
var camera_shake := {}
## The orbit's centre; the original's default view sets it with the angles.
var camera_target := Vector3(0, 0.6, -0.5)
const PITCH_LIMITS := Vector2(0.3, 1.05)
## The wheel's zoom range. The near end comes a little closer to the
## figures than the original's 15 (from where a creature filled a tenth of
## the screen), without going in among them.
const DISTANCE_LIMITS := Vector2(11, 40)
## First-person view (the "first_person" hotkey), made on first use.
var free_look: ELFreeLook
var orbiting := false
## Options AutoCamera: authored close-ups of casts, fights and the winner.
var auto_camera: ELAutoCamera
## Height above a framed figure's feet that the automatic camera keeps on screen.
const FRAMED_HEIGHT := 0.7
const EffectTable := preload("res://src/duel/combat_sound_table.gd")
const SharpenLayer := preload("res://src/render/sharpen_layer.gd")
## The current fight already had its chance of a close-up.
var fight_shot := false
## The local side's creatures in the last committed attack (the fight-over
## replay frames those still on the field).
var declared_attackers: Array[int] = []
## The side whose committed attack still waits for its declaration shot, or -1:
## both originals play it when the fight begins, after the defender's answer,
## at the attackers still on the field (none left, no shot).
var own_attack_pending := -1
## A hit hero shows in solid red for a moment.
const HERO_HIT_FLASH := Color(1.0, 0.25, 0.2)
var setup_panel: ELDuelSetup
var match_options: Dictionary = {}
var ability_selection: Dictionary = {}
var inspector: PanelContainer
var inspector_rows: VBoxContainer
var inspect_graveyard := false
var selection_ring: ELSelectionRing
var battle_audio: ELBattleAudio
var settings := ELSettings.new()
var settings_dialog: AcceptDialog
## The original interface pieces the settings dialog is drawn with (null:
## the game lacks them, and the dialog keeps the remake's flat look).
var _settings_kit: ELMenuKit
## The original Options screen over a battle (its own hosted front-end canvas).
var options_host: ELFrontMenu
var options_layer: CanvasLayer
var blood: ELCombatBlood
## Spell and summon particle effects (Effects.xml) of the running battle.
var effects: ELCombatEffects
## Readies the battle's casts in the background as it opens.
var battle_warmup: ELBattleWarmup
## The cast whose effects start once its action has resolved:
## {card, side, target, affected: figure ids the action touched, hit: seconds
## until the figures it hits react, artifact: used from an artifact}.
var _effect_cast: Dictionary = {}
## Creatures a hero is summoning in the second game, hidden until the caster
## shot (or, without the automatic camera, the casting gesture) is over:
## {card, side, ids, since, camera, gesture, shown_at (-1 until the card's
## effect starts at them)}.
var _arrivals: Array[Dictionary] = []
## A battle script's summon being shown ({card, side}), or empty: its creature
## rises in the card's summon effect like a cast one, without a hero gesture.
var _script_summon: Dictionary = {}
## The spells inscriptions are about to cast, in order: {card, side}.
var _inscribed_casts: Array[Dictionary] = []
## The ability being shown: {"all": seconds until its effects start (the
## hero's release, the creature's action key frame), every result waits for
## it; "hits": figure id -> seconds until its effect strikes that figure}.
## Kept for the ability's own (synchronous) events only.
var _ability_hit: Dictionary = {}
## The EL2 damage reducer starts BlueFeedback on the protected hero before
## the reflected hit lands on the opposite hero.
## Like ability hit cues, this scopes only synchronous presentation events.
var _feedback_hit: Dictionary = {}
## EL2 BlackRedirect's authored Monster Hit cue (frame 25) belongs to the
## creature(s) absorbing the hero's damage, not to the protected hero.
var _redirect_hit: Dictionary = {}
## A trigger effect with its own hit cue (EL2 Pale Warp's PlaneWarp, frame
## 90): the victim's hit or death waits for it.
var _trigger_hit: Dictionary = {}
## Hit reactions waiting for their effect's cue frame, per figure id; the
## serial drops reactions of an earlier battle.
var _hits_waiting: Dictionary = {}
## When each waiting result lands per figure id, on the view's clock
## (`elapsed`, which the cue timers also run on): what the hit sets off (a
## regeneration, the specialisation behind it) shows after it, not before.
var _figure_due: Dictionary = {}
## When the last result handed to the timeline in this frame shows (on the
## view's clock): a result that names no figure (a specialisation, a side's
## ether) follows it.
var _frame_due := {"frame": -1, "due": 0.0}
## While positive, the effects and sounds an action starts wait this many
## seconds (_fx, _sfx): its visuals are worked out from the rules as they
## stand when it is used and shown when its key moment comes.
var _visual_delay := 0.0
var _battle_cues: Dictionary[int, Dictionary] = {}
var _next_battle_cue := 0
## Live floating captions per figure, stacked so they never overlap.
var _floating: Dictionary = {}
var campaign_setup: ELCampaignSetup
var campaign_view: ELAdventureView
var front_layer: CanvasLayer
var front_menu: ELFrontMenu
## Start-up movies while they play (null afterwards).
var movie_layer: CanvasLayer
var movie_player: ELMoviePlayer
## Original Duel mode match in progress (ELDuelMatch); null outside it.
var duel_match: ELDuelMatch
var online: ELOnlineGames
var network_duel: ELNetworkDuel
var strategic_session: ELStrategicSession
var _strategic_lobby: ELStrategicLobby
var _strategic_room: ELStrategicRoom
var _strategic_lan := false
var _strategic_playable := false
var _strategic_clock: ELFirstClock
var _network_clock: ELFirstClock
## The deck change between two rounds (a local match's or the online one's).
var _round_deck: ELRoundEndDuelView
var _network_battle_chat: ELNetworkChat
var _network_chat_button: Button
var _network_unread := 0
var _network_lobby: ELNetworkLobby
var _network_editor_open := false
var expedition_run: ELExpeditionRun
var _expedition_screen: ELExpeditionScreen
var _expedition_layer: CanvasLayer
var _expedition_rivals: ELExpeditionRivals
var _expedition_battle: ELDuel
var _expedition_save_error := ""
var arena_run: ELArenaRun
var _arena_screen: ELArenaScreen
var _arena_layer: CanvasLayer
var _arena_battle: ELDuel
var _arena_save_error := ""
var _autochess_layer: CanvasLayer
var _autochess_lobby: ELAutochessLobby
var _autochess_screen: ELAutochessScreen
## The duel's own interface layers hidden while autochess is open (they draw
## over every 3D scene, autochess included).
var _autochess_hidden: Array[CanvasLayer] = []
## Plays combat resolution blow by blow (ELMeleePlayback); lives with the stage.
var melee: ELMeleePlayback
var front_line: Array[int] = []
## Blockers on the front line: blocker -> the attacker it faces.
var front_faces: Dictionary = {}
## First game: declared attackers that regenerated before combat. The rules keep
## them declared but they no longer fight, so their figures walk back to the rear
## line (as the second game shows them) until the attack is over.
var regenerated_home: Dictionary = {}
## The Duel mode match's report (option VisualLog), or null.
var duel_report: ELDuelReport
var match_round_recorded := false
var match_clock := 0.0
var match_result_shown := false
var _match_starting := false
## Second-game combat tutorial (ELCombatTutorial) while its battle is shown.
var combat_tutorial: ELCombatTutorial
## Battle puzzles (remake): the list, the strip over a puzzle's battle and
## its result (ELPuzzleMode); "--puzzle=N" opens puzzle N ("Nh" with its
## hint, "Nr" with the result of an attempt out of turns), "--puzzle=list" the list.
var puzzle_mode: ELPuzzleMode
var _debug_puzzle := ""
var tutorial_panel: ELCombatTutorialPanel
var tutorial_quit: ConfirmationDialog
## First game: the contextual tutorial panel over battles.
var first_tutorial: ELFirstTutorialPanel
## Second game: the original Esc menu in battle (Esc key).
var esc_menu: ELCombatEscMenu
## Second game: the Duel mode match's recording (Save duel replay) and the
## replay being played back (Duel -> Replay) with its TutPlayer panel.
var match_recording: ELDuelRecording
var replay_player: ELDuelReplayPlayer
var replay_panel: ELCombatTutorialPanel
var replay_quit: ConfirmationDialog
## The replay player's Inventory screen (RoundEndDuelScreen) and the hero it shows.
var replay_inventory: ELRoundEndDuelView
var replay_inventory_side := -1
## Seconds the finished round stays on screen before its result panel.
const ROUND_RESULT_DELAY := 1.6
## Played once as each battle is set up (both games).
const BATTLE_START_SOUND := "Buttons/Combat02.wav"
## Original cursors (ELCursors): the character under the pointer when the
## pointer reached the battlefield rather than a panel, and the cursor asked for.
var combat_hover := -1
## The last hint's time (msec, -1 for none or a notice) and the hand item it
## describes; hints go after HINT_SECONDS (_expire_hint).
const HINT_SECONDS := 5.0
var _hint_ms := -1
var _hint_control: Control
## Original combat readouts: figure numbers, icons and order marks; phase
## banners and cast messages.
var symbols: ELCombatSymbols
var notices: ELCombatNotices
## The battle's plays along the left edge (setting "battle_history").
var battle_history: ELBattleHistory
var _history_round := 0
## What the history knows of each character id it may name after the rules
## removed it: {id: {card, owner}}, noted as the rules report them.
var _history_seen := {}
var _shown_duel_of_history: ELDuel
## Second-game map battles: the map hero's affect icons, top right.
var affect_strip: ELAffectStrip
## The opponent-turn banner shows once per opponent turn.
var _enemy_banner_shown := false
var _control_tips: Dictionary = {}
var cursor_name := ""

func _enter_tree() -> void:
	add_to_group(TRANSLATION_USERS)

func _ready() -> void:
	if get_tree().current_scene == self and DisplayServer.get_name() != "headless": _announce_ready.call_deferred()
	# The first start's renderer probe (a hidden copy of the game) only reports.
	if get_tree().current_scene == self and ELHardwareCheck.run_probe(get_tree()): return
	# The window close button quits through ELAudio.quiet_quit (only when
	# this is the running game, not a scripted check).
	if get_tree().current_scene == self: get_tree().auto_accept_quit = false
	# Dialogs never stop the window's close button (see _watch_window).
	if get_tree().current_scene == self: get_tree().node_added.connect(_watch_window)
	# The Options screen's remake pages come from here.
	ELOptionsScreen.remake_host = self
	# The public name; the project name keeps the existing user-data folder.
	if get_tree().current_scene == self: get_window().title = "Demiurges"
	# The session marker and log lines for crash reports (the running game).
	if get_tree().current_scene == self and ELCrashReport.instance == null:
		var report := ELCrashReport.new()
		report.options_summary = _options_summary
		report.graphics_diagnostics = func() -> Dictionary:
			return graphics_sdk.diagnostic_report() if is_instance_valid(graphics_sdk) and ELGraphicsSDK.engine_has_sdk() else {}
		report.battle_diagnostics = _battle_diagnostics
		get_tree().root.add_child.call_deferred(report)
	settings.load_file()
	if get_tree().current_scene == self:
		# After a start that ended unexpectedly on Vulkan, Compatibility again
		# (said once), and after one that ended in play, the effect extras off.
		# The launcher tests Vulkan, names the renderer itself and offers
		# Compatibility after a failed start, so its choice stays.
		var stepped_back := not OS.get_cmdline_user_args().has(ELRendererChoice.LAUNCHER_START_ARG) and ELCrashReport.renderer_fallback(settings.values)
		stepped_back = ELCrashReport.effects_fallback(settings.values) or stepped_back
		if stepped_back: settings.save_file()
	ELEffectLook.use(settings.values)
	ELIconUpscale.use(settings.values)
	# The chosen renderer needs the game started with it.
	if _ensure_renderer(): return
	ELSettings.apply_display(get_viewport(), settings.values)
	if get_tree().current_scene == self:
		ELSettings.apply_window(settings.values)
		if DisplayServer.get_name() == "Windows":
			get_window().size_changed.connect(_queue_borderless_check)
			_queue_borderless_check()
	# Touch gestures and the touch bar; inactive without a touch screen.
	add_to_group("touch_camera")
	touch_input = ELTouchInput.new()
	add_child(touch_input)
	game_console = ELGameConsole.new()
	game_console.game = self
	online = ELOnlineGames.new()
	add_child(online)
	online.build(self)
	add_child(game_console)
	# Options gamma over every screen (front end, map, battle, movies).
	var gamma := ELGammaLayer.new()
	gamma.settings = settings
	add_child(gamma)
	# Optional sharpening of the 3D scenes, under every interface layer.
	var sharpen: CanvasLayer = SharpenLayer.new()
	sharpen.settings = settings
	add_child(sharpen)
	var day_night := ELDayNight.new()
	day_night.name = "DayNight"
	day_night.settings = settings
	day_night.scene_context = _day_night_context
	day_night.scene_light = _day_night_light
	add_child(day_night)
	_update_fps_counter()
	path_tracing = ELPathTracingSupport.create()
	if path_tracing != null:
		path_tracing.settings = settings
		path_tracing.translate = _t
		add_child(path_tracing)
	graphics_sdk = ELGraphicsSDK.new()
	graphics_sdk.settings = settings
	graphics_sdk.scene_blockers = _frame_generation_blockers
	graphics_sdk.upscaling_changed.connect(_apply_display_options)
	add_child(graphics_sdk)
	discord = ELDiscordPresence.new()
	discord.source = _discord_activity
	add_child(discord)
	twitch = TwitchChat.new()
	twitch.translate = _t
	add_child(twitch)
	# The game chosen last time starts again (unless the command line picks one).
	if settings.edition in ELContentLibrary.EDITIONS: launch_profile = settings.edition
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--profile="):
			launch_profile = arg.get_slice("=", 1)
		elif arg.begins_with("--capture="):
			capture_path = arg.trim_prefix("--capture=")
		elif arg.begins_with("--capture-after="):
			capture_after = float(arg.get_slice("=", 1))
		elif arg.begins_with("--open-options="):
			_debug_options = arg.trim_prefix("--open-options=")
		elif arg.begins_with("--campaign-probe="):
			_campaign_probe = arg.trim_prefix("--campaign-probe=")
		elif arg.begins_with("--puzzle="):
			_debug_puzzle = arg.trim_prefix("--puzzle=")
		elif arg == "--demo":
			demo = true
	_load_profiles()
	_use_second_balance()
	ELRemakeText.use(_shown_profile())
	_build_ui()
	if profiles.is_empty():
		status.text = "Choose a game folder to begin. Original content is required."
		if get_tree().current_scene == self and not demo and capture_path.is_empty(): _content_menu.call_deferred()
		return
	var launched := get_tree().current_scene == self or launch_as_game
	var first := launch_profile if profiles.has(launch_profile) else String(profiles.keys()[0])
	# The launched game opens on its own front end, which covers the whole
	# window: no battle is built until one is played. Scripted checks, captures
	# and the debug openers start on a battle as before.
	var menu_first := launched and not demo and capture_path.is_empty() and _debug_options.is_empty() and _debug_puzzle.is_empty() and _campaign_probe.is_empty() and ELFrontMenu.supports(profiles[first])
	if menu_first: _choose_game(first)
	else: _start(first, {}, null, -1, launched and not demo and capture_path.is_empty())
	if not _debug_options.is_empty(): _open_debug_options.call_deferred()
	if not _debug_puzzle.is_empty(): _open_debug_puzzle.call_deferred()
	if not _campaign_probe.is_empty():
		var probe := ELCampaignProbe.new()
		probe.view = self
		probe.mode = _campaign_probe
		add_child(probe)
	# The original front end opens when the game itself is launched, after the
	# edition's start-up movies; scripted checks that instantiate this scene
	# keep the direct duel setup.
	if demo or not capture_path.is_empty(): return
	if launched and ELHardwareCheck.pending(settings): _check_hardware()
	if launched: _offer_crash_report.call_deferred()
	if launched: _offer_sharper_art.call_deferred()
	if menu_first and "--allods" in OS.get_cmdline_user_args() and _show_front_menu():
		_open_allods(true)
		return
	if launched and _play_startup_movies(): return
	if not (launched and _show_front_menu()): _open_setup()

## Signals an actual drawn game frame, after scene construction and asset loading.
## The launcher and startup measurements distinguish this from process creation.
func _announce_ready() -> void:
	await RenderingServer.frame_post_draw
	print("[launcher] game-ready")

## The first start's hardware check: Forward+ where Vulkan runs (the game
## starts again on it), then the extras the GPU keeps at 60 frames per second.
func _check_hardware() -> void:
	var check := ELHardwareCheck.new()
	check.settings = settings
	check.profile = profile
	add_child(check)
	check.finished.connect(func(restart: bool):
		check.queue_free()
		if restart:
			OS.create_process(OS.get_executable_path(), _relaunch_args(true))
			get_tree().quit()
			return
		_apply_settings(), CONNECT_ONE_SHOT)
	check.begin(_relaunch_args)

## After a session that ended unexpectedly: the box to save or copy its report.
func _offer_crash_report() -> void:
	await get_tree().process_frame
	ELCrashReportBox.offer(ui)

## The player's options in a report: the remake settings that change drawing.
func _options_summary() -> String:
	var parts := PackedStringArray()
	for key: String in ["renderer", "path_tracing", "antialiasing", "render_scale", "upscaler", "fsr_version", "upscale_quality", "frame_generation", "ray_reconstruction", "sharpening", "terrain_detail", "enhanced_water", "day_night_cycle", "day_night_preview", "day_night_length", "contact_shading", "bloom", "soft_particles", "spell_light", "shadows", "soft_shadows", "weather", "auto_camera", "helper_overlay"]:
		if settings.values.has(key): parts.append("%s=%s" % [key, settings.values[key]])
	return " ".join(parts)

## Start-up logos and intro of the launched edition (both originals play them
## before their first main menu, in silence otherwise); the menu follows when
## the last one ends or is skipped. False when there is nothing to show.
func _play_startup_movies() -> bool:
	if not ELMoviePlayer.enabled or ELMoviePlayer.mode == 0 or profile == null or not ELFrontMenu.supports(profile): return false
	var items := ELMoviePlayer.startup_items(profile)
	if items.is_empty(): return false
	movie_layer = CanvasLayer.new()
	movie_layer.layer = 20
	add_child(movie_layer)
	movie_player = ELMoviePlayer.new()
	movie_layer.add_child(movie_player)
	_pause_battle_audio(true)
	movie_player.finished.connect(func():
		movie_layer.queue_free()
		movie_layer = null
		movie_player = null
		if not _show_front_menu():
			_pause_battle_audio(false)
			_open_setup(), CONNECT_ONE_SHOT)
	movie_player.play_list(items)
	return true

func _exit_tree() -> void:
	if ELOptionsScreen.remake_host == self: ELOptionsScreen.remake_host = null
	if _arena_battle != null and arena_run != null: arena_run.save_battle(_arena_battle)
	elif arena_run != null: arena_run.persist()
	if _expedition_battle != null: expedition_run.save_battle(_expedition_battle)
	elif expedition_run != null and not _expedition_save_error.is_empty(): expedition_run.persist()
	remove_from_group(TRANSLATION_USERS)
	if not get_tree().has_group(TRANSLATION_USERS): ELRemakeText.release()
	if network_duel != null: network_duel.close(true)
	ELMoviePlayer.shutdown()
	ELPracticeAI.finish()
	advisor.finish()
	duel_emotes.finish()
	if _sharper_check_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_sharper_check_task)
		_sharper_check_task = -1
	for task: int in _sharper_status_tasks: WorkerThreadPool.wait_for_task_completion(task)
	_sharper_status_tasks.clear()

## The engine drops the window's close request while the window has an
## exclusive dialog, so the close button did nothing while one was open. A
## dialog over the game is shown as an ordinary one instead, and a blocker
## under it keeps the game behind it from being clicked (a click there gives
## the dialog back its focus).
var _modal_windows: Array[Window] = []
var _modal_blocker: CanvasLayer

func _watch_window(node: Node) -> void:
	if not node is Window or node == get_tree().root: return
	# A window inside a dialog is that dialog's business.
	if node.get_parent() is Window: return
	var window := node as Window
	# A window whose parent moves to another place enters the tree again.
	if window.has_meta("watched"): return
	window.set_meta("watched", true)
	window.visibility_changed.connect(_window_shown.bind(window))
	window.tree_exiting.connect(func(): _forget_modal(window))

func _window_shown(window: Window) -> void:
	if window.visible and window.exclusive:
		window.exclusive = false
		window.set_meta("modal", true)
	if not window.has_meta("modal"): return
	if window.visible:
		if not _modal_windows.has(window): _modal_windows.append(window)
	else: _forget_modal(window)
	_update_modal_blocker()

func _forget_modal(window: Window) -> void:
	_modal_windows.erase(window)
	_update_modal_blocker.call_deferred()

func _update_modal_blocker() -> void:
	_modal_windows = _modal_windows.filter(func(window: Window) -> bool: return is_instance_valid(window) and window.visible)
	if _modal_windows.is_empty():
		if _modal_blocker != null: _modal_blocker.hide()
		return
	if _modal_blocker == null:
		_modal_blocker = CanvasLayer.new()
		_modal_blocker.name = "ModalBlocker"
		_modal_blocker.layer = 128
		add_child(_modal_blocker)
		var cover := Control.new()
		cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		cover.mouse_filter = Control.MOUSE_FILTER_STOP
		cover.gui_input.connect(func(event: InputEvent):
			if event is InputEventMouseButton and event.pressed and not _modal_windows.is_empty():
				_modal_windows.back().grab_focus())
		_modal_blocker.add_child(cover)
	_modal_blocker.show()

var _borderless_check_pending := false

func _queue_borderless_check() -> void:
	if _borderless_check_pending or int(settings.values.window_mode) != 1: return
	if DisplayServer.get_name() != "Windows" or Engine.is_embedded_in_editor(): return
	# Native window changes can emit more notifications during the repair.
	_borderless_check_pending = true
	_check_borderless_window.call_deferred()

func _check_borderless_window() -> void:
	if get_window().has_focus() and int(settings.values.window_mode) == 1:
		ELSettings.restore_borderless_window()
	_borderless_check_pending = false

## Android Back acts as Esc (close a window, cancel, open the game menu);
## the project does not quit on it.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_POSITION_CHANGED or what == NOTIFICATION_WM_WINDOW_FOCUS_IN:
		if is_node_ready() and is_inside_tree() and get_tree().current_scene == self:
			_queue_borderless_check()
		return
	if what == NOTIFICATION_WM_CLOSE_REQUEST and not get_tree().auto_accept_quit:
		if not _save_expedition_before_exit(): return
		if ELCrashReport.instance != null: ELCrashReport.instance.clean_exit()
		ELAudio.quiet_quit(get_tree())
		return
	if what != NOTIFICATION_WM_GO_BACK_REQUEST: return
	ELTouchInput.tap_key(KEY_ESCAPE)

func _load_profiles() -> void:
	var config := {}
	var local := "res://.local_profiles.json"
	if FileAccess.file_exists(local):
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(local))
		if data is Dictionary: config.merge(data, true)
	# Installed folders the player chose on this computer.
	config.merge(ELContentLibrary.linked_folders(), true)
	for arg in OS.get_cmdline_user_args():
		for edition in ["el1", "el2"]:
			if arg.begins_with("--" + edition + "-path="):
				config[edition] = arg.trim_prefix("--" + edition + "-path=")
	for edition: String in config:
		var root: String = config[edition]
		if not root.is_absolute_path():
			root = ProjectSettings.globalize_path("res://").path_join(root)
		var data := ELProfile.new()
		if edition in ["el1", "el2"] and data.mount(edition, root):
			profiles[edition] = data
		else:
			push_warning(data.error)
	# Editions the player imported on this device (installer or data pack).
	var imported := ELContentLibrary.managed_roots()
	for edition: String in imported:
		if profiles.has(edition): continue
		var data := ELProfile.new()
		if data.mount(edition, imported[edition]):
			profiles[edition] = data
		else:
			push_warning(data.error)
	# First start with nothing set up: Steam copies found on this computer are
	# linked as if the player had chosen their folders.
	if profiles.is_empty():
		var found := ELContentLibrary.steam_folders()
		for edition: String in found:
			var data := ELProfile.new()
			if data.mount(edition, found[edition]):
				profiles[edition] = data
				ELContentLibrary.link_folder(edition, found[edition])

var _practice_restart_seed := -1
var _encounter_start: Dictionary = {}
## The checkpoint at the start of the first White Lord battle (#410).
var _white_lord_start: Dictionary = {}
## The game in use with no battle built for it (the front end's choice): the
## battle of another game, if one stands, is put away.
func _choose_game(edition: String) -> void:
	if profile != null and profile.id == edition and duel != null:
		return
	_drop_battle()
	profile = profiles[edition]
	_use_edition(edition)

## Puts the battle away: its scene, figures and state, and the modes that
## played it (a match, the tutorial, a puzzle, a replay). Nothing is shown in
## its place; the screen that follows (the front end) covers the window.
func _drop_battle() -> void:
	if not _match_starting:
		duel_match = null
		_drop_duel_report()
	if combat_tutorial != null: _close_combat_tutorial()
	if puzzle_mode != null: puzzle_mode.close()
	_close_round_deck()
	if replay_player != null: _close_replay()
	if esc_menu != null: esc_menu.hide()
	if is_instance_valid(melee): melee.abort()
	melee = null
	if power_dialog != null: _hide_power_panel()
	if stage != null:
		remove_child(stage)
		stage.queue_free()
	stage = null
	arena = null
	camera = null
	effects = null
	blood = null
	battle_audio = null
	battle_warmup = null
	selection_ring = null
	duel = null
	models.clear()
	# A battle left in the middle of a spell has nobody to show its hits on.
	_battle_cues.clear()
	_arrival_results.clear()
	_departed.clear()
	_last_stamp = {}
	labels.clear()
	homes.clear()
	logs.clear()
	_log_stale = true
	selection = -1
	ability_selection.clear()
	auto_combat = false
	# Its panel, cards and portraits are neither drawn nor run.
	if hud_root != null:
		hud_root.hide()
		hud_root.process_mode = Node.PROCESS_MODE_DISABLED

## The battle stays (a map encounter's, to come back to) but stops while the
## map shows.
func _park_battle() -> void:
	if stage == null: return
	stage.hide()
	stage.process_mode = Node.PROCESS_MODE_DISABLED
	if is_instance_valid(battle_audio):
		for player: Node in battle_audio.get_children():
			if player is AudioStreamPlayer or player is AudioStreamPlayer3D: player.stream_paused = true
		battle_audio.paused = true

## `battle_seed` < 0: a new seed each battle, except in --demo (and the
## checks that run it), which keep the fixed one so a battle can be repeated.
func _start(edition: String, options: Dictionary = {}, restored: ELDuel = null, battle_seed := -1, preview := false) -> void:
	if battle_seed < 0: battle_seed = 212 if demo else randi() & 0x7fffffff
	if _arena_battle != null and restored != _arena_battle:
		_notice("Return to the main menu to pause the Arena run first.")
		return
	if _campaign_battle() != null and restored != _campaign_battle():
		_notice("Finish or surrender the campaign battle first.")
		return
	# Any battle not started by the Duel mode match ends that match.
	if not _match_starting:
		duel_match = null
		_drop_duel_report()
	if combat_tutorial != null and (restored == null or restored != combat_tutorial.duel): _close_combat_tutorial()
	if puzzle_mode != null and (restored == null or restored != puzzle_mode.duel()): puzzle_mode.close()
	if replay_player != null and (restored == null or restored != replay_player.duel): _close_replay()
	if esc_menu != null: esc_menu.hide()
	# A new first-game battle takes the card balance chosen in Options; a
	# resumed one (a map encounter, a save, a puzzle) the one it began with.
	if edition == "el1": _use_second_balance(restored)
	var source := ELAllodsProfile.for_players(profiles[edition], options.get("players", [])) if restored == null else null
	if restored == null and source == null:
		_notice(ELAllodsText.say(NEEDS_ISLANDS, ELRemakeText.language(profiles[edition]) == "ru"))
		return
	var next_duel: ELDuel = restored if restored != null else (ELAllodsDuel.new() if source is ELAllodsProfile else ELDuel.new())
	if restored == null and not next_duel.start(source, battle_seed, options):
		_notice(next_duel.error)
		return
	if next_duel is ELAllodsDuel and allods == null:
		# Its spell choices are asked on this layer.
		allods = ELAllodsSession.new()
		add_child(allods)
	var kind := "campaign" if restored != null and restored == _campaign_battle() else ("restored" if restored != null else "duel")
	ELCrashReport.trace("battle start %s %s: %s" % [edition, kind, " vs ".join(next_duel.heroes.map(func(h: Dictionary) -> String: return "%s %s" % [h.get("faction", "?"), h.get("hero", "")]))])
	ELCrashReport.where("battle %s %s" % [edition, kind])
	if setup_panel != null: setup_panel.hide()
	if is_instance_valid(melee): melee.abort()
	melee = null
	own_attack_pending = -1
	if stage != null:
		remove_child(stage)
		stage.queue_free()
	models.clear()
	_departed.clear()
	_last_stamp = {}
	white_lord = null
	labels.clear()
	homes.clear()
	logs.clear()
	_log_stale = true
	selection = -1
	selection_power = 0
	pending_power.clear()
	if power_dialog != null: _hide_power_panel()
	exchange_target = -1
	selected_creature = -1
	ability_selection.clear()
	ai_clock = 0
	auto_combat = false
	profile = next_duel.profile if next_duel is ELAllodsDuel else profiles[edition]
	if duel != next_duel: ai_frame_budget = ELPracticeAI.FrameBudget.new()
	duel = next_duel
	_practice_restart_seed = battle_seed if restored == null else -1
	match_options = duel.setup.duplicate(true)
	stage = Node3D.new()
	add_child(stage)
	arena = ELArena.new()
	stage.add_child(arena)
	_use_edition(edition)
	var arena_profile := profile
	var arena_id := String(match_options.get("arena", "Green.001"))
	# First-game fights at sea borrow the second game's ship arena.
	if edition == "el1" and bool(match_options.get("ship_battle", false)) and profiles.has("el2") and profiles["el2"].table("CombatSceneDB").has("Ship.001"):
		arena_profile = profiles["el2"]
		arena_id = "Ship.001"
	if not arena.build(arena_profile, arena_id):
		status.text = "Arena failed: " + "; ".join(arena.errors)
		return
	# The local defender uses the left battle seat. Keep both heroes on their
	# original sides of the authored battlefield when the seats were swapped
	# (and a fort's hero in the gates, ELAdventureEncounter.arena_reversed).
	if kind == "campaign" and campaign_view.director.encounter.arena_reversed():
		arena.reverse_sides()
	arena.light.shadow_enabled = settings.values.shadows
	arena.set_shadow_filter(settings.values.soft_shadows)
	arena.set_detail(bool(settings.values.terrain_detail))
	arena.set_water(bool(settings.values.enhanced_water))
	arena.tree_wind.set_enabled(bool(settings.values.get("animated_objects", true)))
	ELEffectLook.use(settings.values)
	ELEffectLook.sync(arena.environment_settings)
	blood = ELCombatBlood.new()
	stage.add_child(blood)
	blood.build(profile, arena, battle_seed, edition)
	blood.set_enabled(bool(settings.values.blood))
	effects = ELCombatEffects.new()
	stage.add_child(effects)
	effects.build(profile)
	_effect_cast = {}
	_arrivals.clear()
	_script_summon = {}
	_inscribed_casts.clear()
	_feedback_hit.clear()
	_redirect_hit.clear()
	_hits_waiting.clear()
	_figure_due.clear()
	_frame_due = {"frame": -1, "due": 0.0}
	_battle_cues.clear()
	_arrival_results.clear()
	_stasis_until = 0.0
	presentation.reset()
	_drain_started = false
	_ending_waiting = {}
	battle_audio = ELBattleAudio.new()
	stage.add_child(battle_audio)
	if duel != null: battle_audio.setup = duel.setup
	if profile is ELAllodsProfile and not preview: ELBattleAudio.IslandMusic.fetch(profile, get_tree())
	battle_audio.build(profile, arena.definition, settings.values, preview, arena.transform)
	effects.set_arena(arena, battle_audio.play)
	if front_menu != null and front_menu.music_owned(): _pause_battle_audio(true)
	camera = Camera3D.new()
	# Map and battle scenes can coexist while one is hidden. Their cameras
	# must select the same environment their lights and path tracer update.
	camera.environment = arena.environment_settings
	stage.add_child(camera)
	camera.fov = auto_camera_angle()
	camera.current = true
	battle_audio.listener = camera
	combat_watch.attach(get_viewport().find_world_3d(), camera, arena.ground_height)
	if path_tracing != null: path_tracing.attach(stage, arena, camera, effects)
	auto_camera = ELAutoCamera.new(profile, battle_seed)
	# Both originals start every battle's camera on the view last chosen with
	# F1-F4 (the AutoCameraView option, written back with the settings).
	auto_camera.view_index = int(settings.values.get("auto_camera_view", 0))
	_default_view()
	fight_shot = false
	ending = {}
	for side in 2:
		var model := ELModel.new()
		stage.add_child(model)
		var combatant: Dictionary = duel.heroes[side]
		var hero: Dictionary = profile.table("Shapes")[combatant.shape] if not String(combatant.get("shape", "")).is_empty() else profile.table("HeroTemplates")[combatant.template]
		if combatant.has("monster_name"): hero = ELFirstMonsters.appearance(profile, combatant.monster_name, combatant.monster_difficulty)
		var directory := "Creatures/" if combatant.get("kind", "hero") == "monster" else "Heroes/"
		# A combat creature row names its second texture SecTexture, a hero
		# row Texture2; without it a monster standing as the opposing side had
		# its second material painted with the first texture (#118).
		var second := String(hero.get("Texture2", hero.get("SecTexture", "")))
		if not model.build(profile, hero.Model, directory + hero.Texture, directory + second if not second.is_empty() else ""):
			push_error(model.error)
		model.position = ELMeleePlayback.hero_position(side)
		model.scale = Vector3.ONE * float(hero.get("FigureScale", hero_figure_scale(profile.id, String(hero.get("Model", "")))))
		model.set_meta("sound_directory", hero.get("SndDir", ""))
		model.set_meta("skin_sound", hero.get("SkinSndType", ""))
		if model.template.begins_with("island_"): model.set_meta("attack_sound", hero.get("AttackSndType", ""))
		# Hero figures (he* models) speak their hits and casts from voice/.
		model.set_meta("voice", combatant.get("kind", "hero") != "monster" and String(hero.get("Model", "")).to_lower().begins_with("he"))
		model.set_meta("blood", hero.get("Blood", ""))
		model.position.y = arena.ground_height(model.position.x, model.position.z)
		model.rotation.y = _facing(side)
		models[side] = model
		homes[side] = model.position
		model.animation_finished.connect(_animation_done.bind(side))
		_hear_idle(model)
		effects.attach(model)
		if ELWhiteLordArmour.wears(profile, model):
			white_lord = ELWhiteLordArmour.new()
			stage.add_child(white_lord)
			white_lord.setup(profile, model, side, directory + hero.Texture, int(combatant.get("maximum", combatant.health)), int(combatant.health))
		if duel.phase == ELDuel.Phase.FINISHED:
			model.play(victory_clip(model) if duel.winner == side else "udeath")
		_add_label(side)
		var face := -1 if combatant.has("monster_name") else int(hero.Face)
		portraits[side].texture = _monster_portrait(combatant) if face < 0 else profile.portrait(face)
		portraits[side].set_meta("face", face)
	if profile is ELAllodsProfile: _fill_allods_pictures()
	hud.build(profile)
	hud_root.show()
	hud_root.process_mode = Node.PROCESS_MODE_INHERIT
	if battle_history != null:
		# The column's frame: the panel's phase caption oval (ELHudFrame).
		var oval := {}
		for piece: Dictionary in hud.pieces:
			if is_equal_approx(piece.destination.position.x, ELHudFrame.CAPTION_LEFT) and is_equal_approx(piece.destination.end.x, ELHudFrame.CAPTION_RIGHT): oval = piece
		battle_history.set_frame(oval)
		battle_history.set_symbols(profile.texture("Interface/combatsymbols"))
		# The open card wears the battle tooltips' frame (ELCombatTooltip).
		var tip_pieces := ELCombatTooltip.FIRST_FRAME if profile.id == "el1" else ELSecondMapTooltip.square_pieces(ELSecondMapTooltips.PANEL_SOURCE, ELSecondMapTooltips.PANEL_BORDER)
		battle_history.set_tooltip_frame(profile.texture(ELSecondMapTooltips.PANEL_TEXTURE), tip_pieces)
		battle_history.set_arrow_sheet(profile.texture("Interface/black/tooltip1"))
		var attack_cursor := ELCursors.cursor(profile, "attack")
		battle_history.set_cursor(attack_cursor.images[0] if not attack_cursor.get("images", []).is_empty() else null)
	symbols.build(profile)
	symbols.camera = camera
	notices.build(profile)
	notices.show_turn(duel.active_side(), duel.turn_serial)
	_enemy_banner_shown = false
	auto_button.build(profile, "CombatMenu3", Rect2(619, 542, 47, 49))
	attack_button.build(profile, "CombatMenu1", Rect2(509, 542, 47, 49))
	end_face.build(profile, "CombatMenu2", Rect2(564, 544, 47, 46))
	for button: ELCutPartButton in [attack_button, auto_button, end_face]: button.set_process(true)
	combat_tip.setup(profile)
	auto_off_button.build(profile, "AutoCombatOff", Rect2(735, 10, 45, 44), "Type1")
	auto_off_button.visible = false
	var art: Array = GAME_MENU_ART.get(profile.id, [])
	if not art.is_empty(): game_menu_button.build(profile, art[0], art[1])
	_game_menu_art = not art.is_empty() and game_menu_button.has_art()
	game_menu_button.visible = _game_menu_art
	menu_button.visible = not _game_menu_art
	rail.build(profile)
	advisor.reset()
	for i in gap_panels.size():
		gap_panels[i].build(profile)
		gap_panels[i].show_slide(int(settings.values.get(GAP_KEYS[i], 0)))
		gap_panels[i].readouts = bool(settings.values.get("battle_readouts", true))
	if power_dialog != null: power_dialog.build(profile)
	_layout_hud()
	for c: Dictionary in duel.creatures.values(): _spawn_creature(c)
	# What either side may cast is decoded in the background while the
	# battle opens, so first casts do not stall (ELBattleWarmup).
	battle_warmup = ELBattleWarmup.new()
	stage.add_child(battle_warmup)
	battle_warmup.blood = blood
	battle_warmup.arena = arena
	battle_warmup.begin(profile, duel, models, effects, battle_audio)
	# The battle draws the adventure map's ground rings at half size: one
	# under the selected character, one under the character at the pointer.
	selection_ring = ELSelectionRing.new()
	selection_ring.spread = 0.5
	stage.add_child(selection_ring)
	if selection_ring.setup(profile): selection_ring.set_layers(1 << (ELCombatWatch.HIDDEN_LAYER - 1))
	else: selection_ring.textures.clear()
	front_line = []
	front_faces = {}
	regenerated_home = {}
	melee = ELMeleePlayback.new()
	melee.view = self
	stage.add_child(melee)
	duel.changed.connect(_refresh)
	duel.event.connect(_on_duel_event)
	if battle_history != null and duel != _shown_duel_of_history:
		battle_history.clear()
		_history_seen.clear()
		_history_round = 0
		_note_history_round(duel.round_number)
		_shown_duel_of_history = duel
	duel.combat_started.connect(_on_combat_started)
	duel.attack_resolved.connect(_on_attack_resolved)
	duel.turn_cleanup.connect(_on_turn_cleanup)
	duel.combat_finished.connect(_on_combat_finished)
	profile_select.select(0 if edition == "el1" else 1)
	_notice("Select a spell or a ready creature. Right-drag to orbit · Wheel to zoom · R resets the camera." if helper_overlay() else "")
	_refresh()
	# Both games open every battle (map encounters, duels, hot seat, network)
	# with Buttons/Combat02.wav on the effects volume, once, as the battle is
	# set up; a loaded or replayed battle does not repeat it, and the menu's
	# background battle is silent (its audio is paused).
	if (restored == null or kind == "campaign") and duel.turn_serial <= 1 and duel.phase != ELDuel.Phase.FINISHED and not duel.has_meta("start_sound"):
		if not preview:
			duel.set_meta("start_sound", true)
			battle_audio.play(BATTLE_START_SOUND)
			# The White Lord comes down out of his column (#408); a loaded
			# battle finds him down already.
			if is_instance_valid(white_lord): white_lord.enter()
			if _notice_icons():
				# The opening turn settles before the view subscribes to its events.
				for entry: Dictionary in duel.history:
					if entry.kind == "disturbance": notices.add_disturbance(int(entry.side))
					elif entry.kind == "spec": _specialisation_notice(int(entry.side), String(entry.spec))
		_opening_script_summons()
		if edition == "el1" and not preview: _opening_global_spells()
	_begin_emotes((restored == null or kind == "campaign") and duel.turn_serial <= 1)

var _melee_shown := false
var _tutorial_end_clock := 0.0

func _process(delta: float) -> void:
	elapsed += delta
	if duel != null:
		var now := Time.get_ticks_usec()
		var previous_limit := ai_frame_budget.limit
		ai_frame_budget.observe(now, ELPracticeAI.thinking(duel), ai_frame_budget.target_usec(now))
		if previous_limit != ai_frame_budget.limit:
			ELPracticeAI.update_frame_workers(duel, ai_frame_budget.limit)
	_expire_hint()
	_show_log()
	if gap_panel != null and advisor.tick(): _show_advice()
	if combat_watch != null and combat_watch.step(delta): _show_watch()
	if lane_runner != null: _step_runner(delta)
	_update_strategic_clock()
	if _strategic_battle():
		var playable := strategic_session.battle_started and strategic_session.relay.can_play()
		if playable != _strategic_playable:
			_strategic_playable = playable
			_refresh()
		if duel.phase == ELDuel.Phase.FINISHED and ending_over() and _strategic_presentation_idle():
			_return_from_encounter()
	if network_duel != null:
		if _round_deck != null and network_duel.building_sealed(): _round_deck.show_time(network_duel.sealed_deck.deck_time_remaining())
		network_duel.poll(not _melee_busy() and not _cast_busy() and _arrivals.is_empty() and _effect_cast.is_empty(), _expire_network_phase)
		if network_duel != null and match_result_shown and front_menu.screen == "duel_round":
			var deck_seconds := network_duel.deck_time_remaining()
			front_menu.duel_ui.show_deck_time(deck_seconds)
			if _round_deck != null: _round_deck.show_time(deck_seconds)
	_update_network_clock()
	_update_network_chat()
	_step_emotes()
	_update_cursor()
	# The phase oval and the shutters follow a fight starting and ending.
	if duel != null and phase_label != null and _melee_busy() != _melee_shown:
		_melee_shown = _melee_busy()
		_refresh_phase_caption()
	# The end-of-phase and attack controls follow every condition of the
	# player's turn (a fight, a summon or effect finishing, a closed window),
	# not only the moments a full refresh runs: the original's controls are
	# open whenever the player may act.
	_refresh_buttons()
	# A finished duel's outcome waits for its last clip (the fallen hero's
	# death is always shown).
	if _campaign_battle() != null and (_campaign_battle().phase != ELDuel.Phase.FINISHED or ending_over()) and not campaign_view.director.watch_encounter().is_empty():
		# A chapter outcome reached during the duel ends the battle, through
		# the same fade as any other map battle.
		_close_campaign_battle()
		return
	if duel != null:
		ai_clock += delta
		# Nobody acts while a map battle fades to black.
		if _battle_fade != null: ai_clock = -1000.0
		if not presentation.events.is_empty(): _step_cast_queue()
		_step_corner_menu()
		# Figures that have just appeared join the front line they were declared to.
		_step_front_line()
		if presentation.dirty or (presentation.was_held and not _shown_held()): _refresh()
		_show_hero_stats()
		# The computer, a replay and the tutorial's recorded side act only once
		# the previous action has been shown (fight and cast alike). A replay
		# and the tutorial keep their own pace on this clock; the computer
		# acts as soon as the screen is idle and its think is done
		# (_ai_may_act), and only a negative clock holds it.
		if _melee_busy() or _cast_busy(): ai_clock = minf(ai_clock, 0.85 - 0.25)
		if duel is ELAllodsDuel and allods and duel_match == null and _campaign_battle() == null and not allods.result_shown and duel.phase == ELDuel.Phase.FINISHED and ending_over() and not _presentation_held() and not _cast_busy() and not _overlay_open():
			allods.on_result(duel)
			return
		if duel == _arena_battle and duel.phase == ELDuel.Phase.FINISHED and ending_over() and not _presentation_held() and not _cast_busy() and not _overlay_open():
			_finish_arena_battle()
			return
		if duel == _expedition_battle and duel.phase == ELDuel.Phase.FINISHED and ending_over() and not _presentation_held() and not _cast_busy() and not _overlay_open():
			_finish_expedition_battle()
			return
		if duel_match != null and duel.phase == ELDuel.Phase.FINISHED and not _melee_busy(): _watch_match_round(delta)
		if network_duel != null and network_duel.match_state != null and duel.phase == ELDuel.Phase.FINISHED:
			match_clock += delta
			if match_clock >= ROUND_RESULT_DELAY and ending_over() and not _presentation_held() and not _overlay_open():
				_show_network_round()
		# The tutorial battle closes by itself too, once its result has been read.
		if combat_tutorial != null and duel == combat_tutorial.duel and duel.phase == ELDuel.Phase.FINISHED and not _melee_busy() and ending_over() and not _overlay_open():
			_tutorial_end_clock += delta
			if _tutorial_end_clock >= ROUND_RESULT_DELAY + 2.0:
				_tutorial_end_clock = 0.0
				_leave_combat_tutorial()
		else: _tutorial_end_clock = 0.0
		if _in_puzzle(): puzzle_mode.step(delta, ending_over() and not _presentation_held() and not _cast_busy())
		if replay_player != null:
			# A duel replay plays its recorded actions at the battle's pace.
			if replay_player.playing and duel == replay_player.duel and not _overlay_open() and not _melee_busy() and ai_clock >= 0.85:
				ai_clock = 0.0
				replay_player.step()
		elif combat_tutorial != null:
			# The computer side replays its recorded commands.
			if duel.phase != ELDuel.Phase.FINISHED and not _overlay_open() and not _melee_busy() and ai_clock >= 0.85 and combat_tutorial.opponent_due():
				ai_clock = 0.0
				combat_tutorial.step_opponent()
		elif _strategic_battle():
			if strategic_session.battle_started and _strategic_presentation_idle() and ai_clock >= 0.85:
				ai_clock = 0.0
				strategic_session.relay.step_neutral_ai(ai_frame_budget.limit)
		elif network_duel == null and duel.phase != ELDuel.Phase.FINISHED and not _overlay_open() and ai_clock >= 0.0 and _ai_may_act() and (demo or (mode_select.selected == 0 and not _human_side()) or (auto_combat and _human_side())):
			ai_clock = 0.0
			# Without "use spells", auto combat uses no artifacts or spell charges (hero abilities stay).
			var auto := auto_combat and _human_side() and not demo
			# Remake option "smarter computer players": in both games the computer
			# opponent judges steadily, searches wider and reads the fighting of
			# the coming turns (ELCombatSearch, ELCombatBrain).
			# (Built as a typed array: an untyped literal cannot be assigned to it.)
			var smart: Array[int] = []
			# A puzzle is always defended by the smarter player.
			# Campaign and scenario battles use their saved AI choice.
			# Standalone duels use Options, including for the player's auto combat.
			var level := _duel_ai_level()
			if not demo and ((not _human_side() and (level >= 2 or _in_puzzle())) or (auto and level >= 2)): smart.append(duel.active_side())
			ELCombatSearch.original_budget = ELCombatSearch.EASY_BUDGET if level == 0 and not demo and not _human_side() and not _in_puzzle() else ELCombatSearch.BUDGET
			duel.smart_sides = smart
			ELPracticeAI.step(duel, auto and not bool(settings.values.get("use_spells", true)), ai_frame_budget.limit)
		if free_look == null or not free_look.active:
			_step_auto_camera(delta)
			_step_keyboard_camera(delta)
		_step_ending(delta)
		if not _arrivals.is_empty(): _step_arrivals()
		_step_shake(delta)
		var figures: Array = []
		# NumbersOnCamera off hides the figure marks while a close-up plays.
		var numbers := bool(settings.values.get("creature_numbers", true)) and not (auto_camera != null and auto_camera.active() and not bool(settings.values.get("numbers_on_camera", true)))
		var attacks: Array = presentation.snapshot.attacks if _display_active() else duel.attacks
		var blocks: Dictionary = presentation.snapshot.blocks if _display_active() else duel.blocks
		# The White Lord's shells follow the health the screen shows (#409).
		if is_instance_valid(white_lord): white_lord.show_health(shown_health(white_lord.side))
		var adopt := twitch != null and not twitch.roster.viewers.is_empty() and not demo and replay_player == null
		var eligible := []
		var side := _history_side() if adopt else -1
		for id: int in labels:
			if not models.has(id) or not is_instance_valid(models[id]):
				continue
			var label: Label3D = labels[id]
			var model: ELModel = models[id]
			var top := _numbers_point(model)
			if id < 2:
				# The column hides the White Lord during his entrance (#466).
				if is_instance_valid(white_lord) and id == white_lord.side and model.playing and model.clip == model.clip_for_code(ELWhiteLordArmour.INCOMING_CODE):
					label.text = ""
					continue
				# The hero panels show health; the floating readout is helper-only.
				label.text = "%d HP" % shown_health(id) if helper_overlay() and (ending.is_empty() or int(ending.get("winner", -1)) == id) else ""
				var hero := shown_hero(id)
				# The winner keeps the number through the celebration, as the
				# original does; the loser's goes with the last blow (#508).
				if numbers and (ending.is_empty() or int(ending.get("winner", -1)) == id):
					var health := int(hero.health)
					figures.append({"id": id, "top": top, "numbers": ELCombatSymbols.number_row(0, health, health < int(hero.get("maximum", hero.health)), true), "icons": _hero_symbols(id), "order": []})
			elif not model.get_meta("dying", false):
				var c := shown_creature(id)
				if c.is_empty(): continue
				var resting := _shown_resting(id, c)
				_refresh_figure_pose(id, model, c, resting)
				# Remake-only state words (helper overlay); the original marks are glyphs.
				var parts: Array[String] = []
				if helper_overlay():
					if resting and not c.sick: parts.append("RESTING")
				label.text = "  •  ".join(parts)
				label.modulate = ACCENT if not _with_links(id, _listed(c.get("enchantments", []))).is_empty() else INK
				# Pale aspect: the figure's opacity pulses 0.2-0.6 (1.8 s triangle wave).
				# A creature killed in the plane stays pale until its death is shown;
				# one the rules have sent there fades when that is shown.
				if shown_plane(id):
					if helper_overlay(): label.text += ("  •  " if not label.text.is_empty() else "") + "PALE"
					model.set_opacity(0.2 + 0.4 * (1.0 - absf(fmod(elapsed, 1.8) / 0.9 - 1.0)))
					model.set_meta("pale", true)
				elif model.get_meta("pale", false):
					model.set_opacity(1.0)
					model.set_meta("pale", false)
				# Options ShowCreatureNumbers (all rows), ShowIcons, ShowOrder.
				if adopt and model.visible and int(c.owner) == side:
					eligible.append(id)
					if not numbers: figures.append({"id": id, "top": top})
				if numbers and model.visible:
					var blocked := int(blocks.get(id, -1))
					var stats := _shown_creature_stats(id, c)
					figures.append({"id": id, "top": top,
						"numbers": ELCombatSymbols.number_row(int(stats.power), int(stats.toughness) - shown_damage(id), shown_damage(id) > 0, false),
						"icons": creature_icons(id) if bool(settings.values.get("ability_icons", true)) else [],
						"order": ELCombatSymbols.order_row(attacks.find(id) + 1, attacks.find(blocked) + 1 if blocked >= 0 else 0) if bool(settings.values.get("attack_order", true)) else []})
			label.position = top + Vector3(0, 0.35, 0)
		if adopt:
			twitch.roster.update(duel.get_instance_id(), eligible)
			for figure: Dictionary in figures:
				var tag: String = twitch.roster.tag(figure.id)
				if not tag.is_empty(): figure.viewer = tag
		if profile is ELAllodsProfile and is_instance_valid(effects): EffectTable.Islands.dress(effects, self, delta)
		if is_instance_valid(symbols):
			if profile is ELAllodsProfile: ELMeleePlayback.IslandFormation.separate(figures, symbols, models)
			symbols.figures = figures
		if is_instance_valid(selection_ring):
			# As in the original, the selected character keeps its ring while
			# the pointer rests on another one, which gets the dimmer, smaller
			# hover ring; a character both selected and hovered shows one ring.
			var hovered := combat_hover if models.has(combat_hover) and not _overlay_open() and not duel.entity(combat_hover).is_empty() else -1
			if hovered >= 0 and _choosing_burnout_sacrifice() and not ELCursors.burnout_sacrifice(duel, hovered): hovered = -1
			var chosen := selected_creature if models.has(selected_creature) and not _inspected_entity(selected_creature).is_empty() else -1
			var lift := Vector3(0, 0.05, 0)
			selection_ring.colour = ELSelectionRing.colour_index(String(duel.heroes[_ring_side()].get("faction", "")))
			selection_ring.show_rings(delta, hovered, models[hovered].position + lift if hovered >= 0 else Vector3.ZERO, ELSelectionRing.NO_SIZE,
				chosen, models[chosen].position + lift if chosen >= 0 else Vector3.ZERO, ELSelectionRing.NO_SIZE)
	if not capture_path.is_empty() and elapsed >= capture_after:
		var output := capture_path
		capture_path = ""
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(output)
		if duel != null:
			var report := FileAccess.open(output.get_basename() + ".json", FileAccess.WRITE)
			report.store_string(JSON.stringify({"state": duel.snapshot(), "events": duel.history,
				"models": models.size(), "profile_assets_read": profile.asset_reads,
				"sounds": battle_audio.requested if is_instance_valid(battle_audio) else []}, "\t"))
		ELAudio.quiet_quit(get_tree())

func _input(event: InputEvent) -> void:
	if allods and allods.blocking(): return
	# The first-person view takes every event while it is on: the hotkey
	# again or Esc leaves it.
	if free_look != null and free_look.active:
		get_viewport().set_input_as_handled()
		if event is InputEventKey and event.pressed and not event.echo and profile != null and ELSettings.hotkey_action(settings, profile.id, "Battle", event) == "first_person":
			free_look.leave()
			return
		free_look.handle(event)
		return
	# While the runner readout is shown it owns the arrow keys (they turn
	# the camera otherwise).
	if event is InputEventKey and event.keycode in ELLaneRunner.ARROWS and _runner_takes_keys():
		get_viewport().set_input_as_handled()
		if event.pressed and not event.echo: lane_runner.press(event.keycode)
		return
	# ScrollContainer passes a wheel notch on at either end of its range.
	# The hand owns these notches even there, so none can reach arena zoom.
	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT] and not _overlay_open():
		var forward: bool = event.button_index in [MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_RIGHT]
		if _wheel_over(card_scroll, event.position):
			if event.pressed: rail._step_hand(1 if forward else -1)
			get_viewport().set_input_as_handled()
			return
		# The icon strip above it (graveyard, enchantments) takes the wheel
		# over its whole width, gaps between icons included, and also when
		# its icons all fit: neither may reach the camera zoom.
		if rail != null and _wheel_over(rail.strip, event.position):
			if event.pressed: rail.strip.scroll(1 if forward else -1)
			get_viewport().set_input_as_handled()
			return
	if _network_battle_chat != null and _network_battle_chat.visible and event is InputEventKey:
		if event.keycode == KEY_ESCAPE:
			if event.pressed and not event.echo: _set_network_chat_open(false)
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and duel != null and is_processing_unhandled_input() and not _overlay_open():
		if event.keycode >= KEY_F1 and event.keycode <= KEY_F4 and not (event.shift_pressed or event.ctrl_pressed or event.alt_pressed or event.meta_pressed) and battle_camera_presets_active():
			get_viewport().set_input_as_handled()
			if event.pressed and not event.echo:
				auto_camera.view_index = event.keycode - KEY_F1
				_default_view()
				if int(settings.values.get("auto_camera_view", 0)) != auto_camera.view_index:
					settings.values.auto_camera_view = auto_camera.view_index
					settings.save_file()
			return
		if event.pressed and not event.echo and event.keycode in [KEY_ENTER, KEY_KP_ENTER] and _network_chat_button != null and _network_chat_button.visible:
			_set_network_chat_open(true)
			get_viewport().set_input_as_handled()
			return
		var action := ELSettings.hotkey_action(settings, profile.id, "Battle", event)
		if not action.is_empty():
			get_viewport().set_input_as_handled()
			if not event.pressed or (event.echo and action != "skip"): return
			match action:
				"end_phase":
					if _human_turn() or ((_campaign_battle() != null or duel_match != null or combat_tutorial != null or network_duel != null or _expedition_battle != null or _arena_battle != null or _in_puzzle()) and duel.phase == ELDuel.Phase.FINISHED):
						_hotkey_click(end_face, false)
						_end_phase()
				"attack_all":
					_hotkey_click(attack_button)
					_attack_all()
				"auto_combat":
					_hotkey_click(auto_off_button if auto_combat else auto_button)
					_toggle_auto()
				"skip": _skip_battle_step(event.echo)
				"battle_save": _save_duel()
				"battle_load": _ask_load_duel()
				"battle_remake_menu":
					if (not demo and network_duel == null and strategic_session == null
							and not (duel.phase == ELDuel.Phase.FINISHED and _campaign_battle() != null)):
						menu.show()
						_refresh()
				"reset_camera": _default_view()
				"first_person": _toggle_free_look()
				"combat_log": log_text.visible = not log_text.visible
				"emotes":
					if emote_view.choice_open(): emote_view.close_choice()
					else: emote_view.open_choice(true)
				"artifacts", "hand", "enchantments", "graveyard":
					# As a click on the panel tab, its sound included.
					if rail != null and rail.tabs.has(action.capitalize()): rail.tabs[action.capitalize()].pressed.emit()
					elif rail != null and action in ["artifacts", "hand"]: rail._select(action == "artifacts")
					elif rail != null: rail.select_strip(action == "graveyard")
				_:
					if action.begins_with("battle_slot_"): _press_battle_slot(int(action.get_slice("_", 2)) - 1)
			return
	# A move that a panel takes never reaches _unhandled_input: no character.
	if event is InputEventMouseMotion: combat_hover = -1
	# A hand card held by the pointer follows it whichever control is under it.
	if not _hand_drag.is_empty(): _hand_drag_track(event)
	# A release over a panel still ends the preview and the turn.
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and not event.pressed and right_down and duel != null:
		_right_button(event)

## True when the pointer at `at` (viewport) is over the shown `control`,
## whatever scale the battle panel is drawn at.
func _wheel_over(control: Control, at: Vector2) -> bool:
	if control == null or not control.is_visible_in_tree(): return false
	return (control.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, control.size)).has_point(at)

## Both originals play a battle button's click sound when its hotkey works
## it too (player report #363). A shut button, which the key cannot work,
## stays silent; `check_shut` false takes the end-of-phase face, which only
## mirrors the control under it.
func _hotkey_click(button: BaseButton, check_shut := true) -> void:
	if button == null or not is_instance_valid(button) or not button.is_visible_in_tree(): return
	if check_shut and button.disabled: return
	ELUiSounds.play(profile, str(button.get_meta("ui_sound", "")))

func _press_battle_slot(index: int) -> void:
	if not _human_turn() or card_scroll == null: return
	var visible_cards := card_scroll.get_global_rect()
	for button: Node in hand.get_children():
		if not button is TextureButton or not button.is_visible_in_tree(): continue
		if not visible_cards.has_point(button.get_global_rect().get_center()): continue
		if index == 0:
			if not button.disabled: button.pressed.emit()
			return
		index -= 1

func _unhandled_input(event: InputEvent) -> void:
	if allods and allods.blocking(): return
	if game_console != null and game_console.visible: return
	if _network_battle_chat != null and _network_battle_chat.visible: return
	if event is InputEventKey and event.pressed and not event.echo and menu != null and menu.is_visible_in_tree():
		if event.keycode == KEY_ESCAPE or (profile != null and ELSettings.hotkey_action(settings, profile.id, "Battle", event) == "battle_remake_menu"):
			get_viewport().set_input_as_handled()
			_close_remake_menu()
			return
	if duel == null:
		return
	# The tutorial panel takes every key and click while it is open.
	if first_tutorial != null and first_tutorial.handle_input(event): return
	if event is InputEventMouseMotion: combat_hover = _character_at(event.position)
	if power_dialog != null and power_dialog.visible:
		# The X choice holds the battle: Enter takes the value, Esc cancels.
		if event is InputEventKey and event.pressed and not event.echo:
			if event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
				get_viewport().set_input_as_handled()
				_confirm_power()
			elif event.keycode == KEY_ESCAPE: _cancel_power()
		return
	if event is InputEventKey and event.pressed:
		if event.keycode == KEY_ESCAPE and esc_menu != null and esc_menu.visible:
			_close_esc_menu()
			return
		if event.keycode == KEY_ESCAPE and _wants_esc_menu():
			_open_game_menu()
			return
		if event.keycode == KEY_MENU and not event.echo:
			if esc_menu != null and esc_menu.visible:
				_close_esc_menu()
				return
			_hand_drag_cancel()
			selection = -1
			selection_power = 0
			exchange_target = -1
			selected_creature = -1
			ability_selection.clear()
			if _wants_esc_menu(): _open_game_menu()
			else: _refresh()
			return
		if event.keycode == KEY_ESCAPE:
			_hand_drag_cancel()
			selection = -1
			selection_power = 0
			exchange_target = -1
			selected_creature = -1
			ability_selection.clear()
			_hint("Selection cancelled.")
			if setup_panel != null and setup_panel.visible: setup_panel.hide()
			_refresh()
		# First game: H opens the tutorial.
		elif event.keycode == KEY_H and profile != null and profile.id == "el1" and not demo and not _overlay_open(): _first_tutorial_panel().open_history()
	if _overlay_open(): return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			_right_button(event)
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_wheel_zoom(event.button_index == MOUSE_BUTTON_WHEEL_UP, event.position)
	if event is InputEventMouseMotion and right_down: _right_button(event)
	if event is InputEventMouseMotion and orbiting:
		camera_yaw -= event.relative.x * 0.006
		camera_pitch = clampf(camera_pitch + event.relative.y * 0.005, PITCH_LIMITS.x, PITCH_LIMITS.y)
		_update_camera()
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var nearest := _character_at(event.position)
		# A dying creature's figure is selected to read it, nothing more (#427).
		var dying := _character_at(event.position, true) if nearest < 0 and selection < 0 and ability_selection.is_empty() else -1
		if dying >= 2 and not _departed_creature(dying).is_empty() and not (_hot_seat() and hot_pending):
			selected_creature = dying
			inspect_graveyard = false
			_refresh()
			return
		if nearest < 0: _clear_inspection()
		if nearest >= 0:
			_target(nearest)
			if event.double_click and _human_turn() and nearest >= 2 and duel.phase == ELDuel.Phase.ATTACK and selection < 0 and ability_selection.is_empty():
				if not duel.toggle_attack(nearest): _hint(duel.error)
			# A double click on a defending creature withdraws it from its block
			# (player report #84).
			elif event.double_click and _human_turn() and duel.phase == ELDuel.Phase.DEFENCE and selection < 0 and ability_selection.is_empty() and duel.blocks.has(nearest):
				if not duel.assign_block(nearest, int(duel.blocks[nearest])): _hint(duel.error)
				_refresh()

## Actions, hover and inspection share the visible figure's posed part bounds.
## A small screen-space margin helps with narrow limbs at distant zooms;
## direct hits take precedence, and overlapping figures pick the nearer one.
## With `inspect`, a dying creature's figure counts too (it can be read,
## never targeted, #427).
func _character_at(at: Vector2, inspect := false) -> int:
	var nearest := -1
	var distance := INF
	if duel == null or camera == null: return nearest
	var limb := -1
	var limb_distance := INF
	var limb_central := false
	var torso := -1
	var torso_distance := INF
	var hollow := -1
	var hollow_distance := INF
	var assisted := -1
	var assisted_distance := INF
	var islands := duel is ELAllodsDuel
	var origin := camera.project_ray_origin(at)
	var direction := camera.project_ray_normal(at)
	var view := camera.global_transform.affine_inverse()
	var margin := camera.project_position(at + Vector2(6, 0), 1.0).distance_to(camera.project_position(at, 1.0))
	for id: int in models:
		if id >= 2 and not duel.creatures.has(id) and not (inspect and _departed.has(id)):
			continue
		var model: ELModel = models[id]
		if not model.is_visible_in_tree() or camera.is_position_behind(model.global_position): continue
		var island_rig := model.template.begins_with("island_") and not model.has_meta("pick_radius")
		var native_rig := islands and not island_rig and model.parts.has("body")
		# When two large body bounds overlap, prefer the torso the ray
		# passes through centrally. This still requires a real part hit.
		var central := false
		if island_rig or native_rig:
			var body := ELMeleePlayback.IslandFormation.torso(model) - origin
			var radius := 0.30 * model.scale.x
			central = body.cross(direction).length_squared() <= radius * radius
		# The Wisp's glowing centre has no mesh. Compare its depth with
		# solid hits so a figure behind it cannot intercept the click.
		# Gaps between the outer crystals only get a fallback hit.
		if model.has_meta("pick_radius"):
			var centre: Vector3 = model.parts.soul.global_position
			var along := direction.dot(centre - origin)
			var radius := float(model.get_meta("pick_radius")) * model.scale.x
			var offset_sq := centre.distance_squared_to(origin + along * direction)
			if along >= camera.near and offset_sq <= radius * radius:
				if along < hollow_distance:
					hollow_distance = along
					hollow = id
				if along < distance and offset_sq <= radius * radius * 0.25:
					distance = along
					nearest = id
		for name: String in model.parts:
			var part: MeshInstance3D = model.parts[name]
			if part.mesh == null or not part.is_visible_in_tree(): continue
			var bounds := model.posed_part_bounds(name)
			if bounds.size.is_zero_approx(): continue
			var pose := part.global_transform
			if is_zero_approx(pose.basis.determinant()): continue
			var inverse := pose.affine_inverse()
			var local_origin := inverse * origin
			var local_direction := inverse.basis * direction
			var hit: Variant = bounds.intersects_ray(local_origin, local_direction)
			if hit != null:
				var depth := direction.dot(pose * (hit as Vector3) - origin)
				# Extended wings and arms can cross a neighbour. If two
				# overlap, prefer the animal whose body the user aimed at.
				if (island_rig and name not in ELAllodsModels.BODY_PARTS) or (native_rig and name not in ["body", "head"]):
					if depth >= camera.near and ((central and not limb_central) or (central == limb_central and depth < limb_distance)):
						limb_distance = depth
						limb_central = central
						limb = id
					continue
				if central and depth >= camera.near and depth < torso_distance:
					torso_distance = depth
					torso = id
				if depth >= camera.near and depth < distance:
					distance = depth
					nearest = id
				continue
			if nearest >= 0 or limb >= 0 or hollow >= 0: continue
			var depth := maxf(0.0, -(view * pose.origin).z)
			var padding := margin * (1.0 if camera.projection == Camera3D.PROJECTION_ORTHOGONAL else depth)
			var local_padding := Vector3.ONE * padding / pose.basis.get_scale().abs().max(Vector3.ONE * 0.0001)
			bounds.position -= local_padding
			bounds.size += local_padding * 2.0
			hit = bounds.intersects_ray(local_origin, local_direction)
			if hit != null:
				depth = direction.dot(pose * (hit as Vector3) - origin)
				if depth >= camera.near and depth < assisted_distance:
					assisted_distance = depth
					assisted = id
	if torso >= 0: return torso
	if nearest >= 0: return nearest
	if hollow >= 0 and not limb_central: return hollow
	if limb >= 0: return limb
	return assisted

## Requests the original cursor for the battle or menu on screen. The
## adventure map, while shown, picks its own.
func _update_cursor() -> void:
	if profile == null or (campaign_view != null and campaign_view.visible): return
	var wanted := "default"
	if _human_turn() and _target_ready(combat_hover):
		var selected := selected_creature if duel.phase == ELDuel.Phase.DEFENCE or selection_phase == _phase_mark() else -1
		wanted = ELCursors.combat(duel, combat_hover, ELCursors.combat_pending(duel, selection, ability_selection, exchange_target), selected)
	# The autochess screen (an Etherlords II mode whichever game is chosen)
	# asks for its own: the hand over movable creatures.
	var owner := profile
	if _autochess_layer != null and _autochess_layer.visible and profiles.el2 != null:
		owner = profiles.el2
		wanted = _autochess_screen.cursor_name if _autochess_screen != null and _autochess_screen.visible else "default"
	cursor_name = wanted
	ELCursorDriver.request(owner, wanted)

## Touch gestures (remake addition) with the mouse camera's limits: one
## finger turns as a right drag does, two fingers turn, tilt and zoom.
func touch_camera_ready() -> bool:
	return duel != null and camera != null and camera.current and not _overlay_open() and not (campaign_view != null and campaign_view.visible)

func touch_pan(from: Vector2, to: Vector2) -> void:
	touch_orbit(-(to.x - from.x) * 0.006, (to.y - from.y) * 0.005)

func touch_orbit(turn: float, tilt: float) -> void:
	camera_yaw += turn
	camera_pitch = clampf(camera_pitch + tilt, PITCH_LIMITS.x, PITCH_LIMITS.y)
	_update_camera()

func touch_zoom(factor: float) -> void:
	camera_distance = clampf(camera_distance / factor, DISTANCE_LIMITS.x, DISTANCE_LIMITS.y)
	_update_camera()

func touch_bar_keys() -> Array:
	# Menu: the game menu (Surrender, Save, Load) in one tap, whatever is
	# selected (Back cancels a selection first).
	var keys := [["Menu", KEY_MENU], ["Camera", KEY_R]]
	if profile != null and profile.id == "el1": keys.append(["Tutorial", KEY_H])
	return keys

## F1-F4 choose the original camera presets. The original offers them only with the
## automatic camera; the remake keeps them for the free camera too (player report #64).
func battle_camera_presets_active() -> bool:
	return is_processing_unhandled_input() and auto_camera != null and camera != null and touch_camera_ready() and ending.is_empty()

func _step_keyboard_camera(delta: float) -> void:
	if not is_processing_unhandled_input() or not touch_camera_ready() or not ending.is_empty(): return
	# The original turns the camera by keys only with the automatic camera off;
	# the remake lets the arrows turn it either way, like the mouse (report #64).
	var zoom := float(Input.is_physical_key_pressed(KEY_PAGEDOWN)) - float(Input.is_physical_key_pressed(KEY_PAGEUP))
	var turn := float(Input.is_physical_key_pressed(KEY_LEFT)) - float(Input.is_physical_key_pressed(KEY_RIGHT))
	var tilt := float(Input.is_physical_key_pressed(KEY_UP)) - float(Input.is_physical_key_pressed(KEY_DOWN))
	if _runner_takes_keys():
		turn = 0.0
		tilt = 0.0
	if profile.id == "el2": tilt = -tilt
	if zoom == 0.0 and turn == 0.0 and tilt == 0.0: return
	var rotation_speed := float(settings.values.get("keyboard_rotation", 1.0)) * delta
	camera_yaw += turn * rotation_speed
	camera_pitch = clampf(camera_pitch + tilt * rotation_speed, PITCH_LIMITS.x, PITCH_LIMITS.y)
	camera_distance = clampf(camera_distance + zoom * 12.0 * delta, DISTANCE_LIMITS.x, DISTANCE_LIMITS.y)
	_update_camera()

## The view's own centre (_default_view), where zooming out takes it back.
var _home_target := Vector3(0, 0.6, -0.5)

## A wheel notch: in, toward the middle of the battlefield (the view's own
## centre), wherever the pointer is; out, back toward that centre too,
## which it reaches by the default distance.
func _wheel_zoom(closer: bool, _at: Vector2) -> void:
	var before := camera_distance
	camera_distance = clampf(camera_distance + (-1.3 if closer else 1.3), DISTANCE_LIMITS.x, DISTANCE_LIMITS.y)
	if camera_distance != before and camera != null:
		if closer:
			# The share of the way the notch closes in brings a panned view
			# the same share back over the middle.
			camera_target = camera_target.lerp(_home_target, (before - camera_distance) / before)
		else:
			var home := clampf((camera_distance - before) / maxf(24.0 - before, 0.01), 0.0, 1.0)
			camera_target = camera_target.lerp(_home_target, home)
	_update_camera()

## Enters or leaves the first-person view: the battle panels hide while
## the walker has the camera, and the player's own view comes back after.
func _toggle_free_look() -> void:
	if camera == null or arena == null: return
	if free_look == null:
		free_look = ELFreeLook.new()
		add_child(free_look)
		free_look.left.connect(func() -> void:
			if is_instance_valid(ui): ui.visible = true
			if camera != null: _update_camera())
	if free_look.active:
		free_look.leave()
		return
	if auto_camera != null: auto_camera.stop()
	# The eye at the player's hero's own eyes, so the field is seen as the
	# hero would see it.
	var hero: ELModel = models.get(_history_side()) if duel != null else null
	var eye := _eye_height(hero) if is_instance_valid(hero) else ELFreeLook.EYE
	free_look.hint = _free_look_hint()
	free_look.enter(camera, arena.ground_height, eye)
	# What the battle camera hid as standing in its way is part of the field
	# the walker sees; leaving the view hides it again (_update_camera).
	arena.show_all_scenery()
	if is_instance_valid(ui): ui.visible = false

## The first-person view's controls line, naming the hotkey as bound.
func _free_look_hint() -> String:
	return ELFreeLook.hint_for(settings, profile, "first_person", _shown_profile())

## The player's own view; any manual camera change ends an automatic close-up.
func _update_camera() -> void:
	if auto_camera != null: auto_camera.stop()
	camera.fov = auto_camera_angle()
	_place_orbit()

## This edition's battle view angle (vertical degrees).
func auto_camera_angle() -> float:
	return auto_camera.view_angle if auto_camera != null else (ELAutoCamera.SECOND_VIEW_FOV if profile != null and profile.id == "el2" else ELAutoCamera.VIEW_FOV)

## The selected original standing view, seen from the player's side.
func _default_view() -> void:
	var original: Dictionary = auto_camera.standing_view() if auto_camera != null else {}
	if original.is_empty(): original = {"target": Vector3(0, 0.6, -0.5), "yaw": -0.38, "pitch": 0.7, "distance": 24.0}
	camera_target = original.target
	_home_target = camera_target
	camera_yaw = original.yaw
	# Hot seat, second player: the same view from the other end (the first
	# game's combat yaw is 80 or 260 degrees by side).
	if _hot_seat() and hot_side == 1:
		camera_target = Vector3(-camera_target.x, camera_target.y, -camera_target.z)
		camera_yaw += PI
	camera_pitch = clampf(original.pitch, PITCH_LIMITS.x, PITCH_LIMITS.y)
	camera_distance = clampf(original.distance, DISTANCE_LIMITS.x, DISTANCE_LIMITS.y)
	_update_camera()

## A saved orbit, when the save has one; otherwise the default view stays.
func _restore_orbit(saved: Array) -> void:
	if saved.size() != 3: return
	camera_yaw = saved[0]
	camera_pitch = saved[1]
	camera_distance = saved[2]
	_update_camera()

func _place_orbit() -> void:
	# The first-person view holds the camera until it is left.
	if free_look != null and free_look.active: return
	var target := camera_target
	var offset := Vector3(sin(camera_yaw) * cos(camera_pitch), sin(camera_pitch), cos(camera_yaw) * cos(camera_pitch)) * camera_distance
	camera.position = target + offset
	camera.look_at(target)
	# The zoom stays free everywhere; an enclosed hall hides what stands
	# between the camera and the fight instead (ELArena.clear_camera_view).
	arena.clear_camera_view(camera.position, target)

## The size a hero-slot figure is drawn at (EL1, EL2): the
## second game draws every hero half as large again, and a figure that is not
## a hero model (a monster standing as the opposing side) a further quarter;
## the first game enlarges only those monster figures, by half.
static func hero_figure_scale(edition: String, model_name: String) -> float:
	var hero_model := model_name.to_lower().begins_with("he")
	if edition == "el2": return 1.5 * (1.0 if hero_model else 1.25)
	return 1.0 if hero_model else 1.5

func _facing(side: int) -> float:
	# The imported characters face local +Z, toward the opposing side after rotation.
	return PI / 2 if side == 0 else -PI / 2

## A click on a hero's portrait. A long press opens that hero's choice of
## emotes instead (option "emotes") and does nothing a click does.
func _portrait_pressed(side: int) -> void:
	if _portrait_spoke: return
	_target(side)

func _portrait_down(side: int) -> void:
	_portrait_spoke = false
	_portrait_held = side
	_portrait_since = Time.get_ticks_msec()

## How long a portrait is pressed before that is a long press.
const PORTRAIT_HOLD_MSEC := 400
## The portrait pressed now, or -1; since when; and whether that press has
## already opened a choice.
var _portrait_held := -1
var _portrait_since := 0
var _portrait_spoke := false
## The portrait under a finger held down: its hero card shows meanwhile, the
## choice opens as the finger lifts.
var _finger_portrait := -1

func _step_portrait_hold() -> void:
	if ELTouchInput.enabled and touch_input != null:
		if touch_input.holding():
			_finger_portrait = -1
			for side in hero_buttons.size():
				if (hero_buttons[side].get_global_transform_with_canvas() * Rect2(Vector2.ZERO, hero_buttons[side].size)).has_point(touch_input.hold_position()): _finger_portrait = side
		elif _finger_portrait >= 0:
			if touch_input.fingers.is_empty() and emote_view.open_to_talk: emote_view.portrait_held(_finger_portrait)
			_finger_portrait = -1
	if _portrait_held < 0: return
	var button := hero_buttons[_portrait_held]
	if button.get_draw_mode() not in [BaseButton.DRAW_PRESSED, BaseButton.DRAW_HOVER_PRESSED] or not emote_view.open_to_talk: _portrait_held = -1
	elif Time.get_ticks_msec() - _portrait_since >= PORTRAIT_HOLD_MSEC:
		_portrait_spoke = true
		emote_view.portrait_held(_portrait_held)
		_portrait_held = -1

func _target(id: int) -> void:
	if not _human_turn():
		# Outside my turn a click only shows that character's enchantments
		# on the upper strip (so an enemy hero's «Дым» can be read).
		if duel != null and not demo and (id < 2 or duel.creatures.has(id)):
			selected_creature = id
			# A graveyard shown stays shown from one hero to the other (#280).
			inspect_graveyard = inspect_graveyard and id < 2
			_refresh()
		return
	if not _target_ready(id): return
	if not ability_selection.is_empty():
		if ability_selection.target == "enchantment":
			selected_creature = id
			inspect_graveyard = false
			_hint("Choose the enchantment to remove on the upper strip.")
		elif (ability_selection.get("key", "").begins_with("combine") or not str(ability_selection.get("second", "")).is_empty()) and not ability_selection.has("first"):
			var recycling: bool = str(ability_selection.get("key", "")).begins_with("recycle")
			var refused := duel.recycle_error(int(ability_selection.source), id, -1, int(ability_selection.get("cost", 1))) if recycling else ""
			if not refused.is_empty(): _hint(refused)
			elif not recycling and (not duel.creatures.has(id) or duel.creatures[id].owner != duel.active_side()): _hint("Choose one of your creatures to sacrifice.")
			else:
				ability_selection.first = id
				_hint("Now choose a creature in the Ether to send away. Esc cancels." if recycling else ("Now choose a creature or hero to burn. Esc cancels." if ability_selection.get("second") == "any" else "Now choose the creature that receives its strength. Esc cancels."))
		elif ability_selection.has("first"):
			if duel.use_ability(ability_selection.source, ability_selection.key, ability_selection.first, id): ability_selection.clear()
			else: _hint(duel.error)
		elif ability_selection.target == "grave":
			if id < 2:
				selected_creature = id
				inspect_graveyard = true
				_hint("Choose a creature in this graveyard. Esc cancels.")
			else: _hint("Click a hero portrait to open that graveyard.")
		elif ability_selection.has("power_after"):
			if (ability_selection.target == "hero") != (id < 2): _hint("Select a %s." % str(ability_selection.target))
			else:
				var chosen: Dictionary = ability_selection
				ability_selection = {}
				_open_ability_power(int(chosen.source), chosen.power_after, id)
		elif duel.use_ability(ability_selection.source, ability_selection.key, id, -1, int(ability_selection.get("amount", -1))):
			ability_selection.clear()
		else: _hint(duel.error)
	elif selection >= 0:
		var card: String = duel.heroes[duel.active_side()].hand[selection]
		var effect: String = ELCatalog.rule(profile, card).get("effect", "")
		if effect == "dispel":
			var invalid := duel._target_error(card, id)
			# A creature's water links are picked on it, though its caster's hero holds them.
			if not invalid.is_empty() and duel.creatures.has(id):
				for link: Dictionary in duel.water_links(id):
					var holder := _enchantment_holder(id, int(link.id))
					if holder != id and duel.valid_enchantment_targets(card, holder).has(int(link.id)): invalid = ""
			if not invalid.is_empty(): _hint(invalid)
			else:
				selected_creature = id
				inspect_graveyard = false
				_hint("Choose the enchantment to remove on the upper strip. Esc cancels.")
		elif effect == "trade" and exchange_target < 2:
			var invalid := duel._target_error(card, id)
			if not invalid.is_empty(): _hint(invalid)
			else:
				exchange_target = id
				_hint("Choose a character, then the enchantment to remove. Esc cancels.")
		elif effect == "trade":
			selected_creature = id
			inspect_graveyard = false
			_hint("Choose the enchantment to remove on the upper strip. Esc cancels.")
		elif effect == "swap" and exchange_target < 2:
			var invalid := duel._target_error(card, id)
			if not invalid.is_empty(): _hint(invalid)
			else:
				exchange_target = id
				_hint("Now choose the creature to destroy. Esc cancels.")
		elif effect == "swap":
			if duel.cast(selection, exchange_target, id, selection_power):
				selection = -1
				exchange_target = -1
				_hint("Spell cast.")
			else: _hint(duel.error)
		elif effect == "pale_revival" and exchange_target < 2:
			# Pale revival: a creature in the plane, then a creature in either graveyard.
			var invalid := duel._target_error(card, id)
			if not invalid.is_empty(): _hint(invalid)
			elif duel.valid_grave_targets(card).is_empty(): _hint("No graveyard holds a creature to return.")
			else:
				exchange_target = id
				# Either graveyard: the hero is clicked first, as in the
				# original (player report #402).
				_hint("Now click a hero portrait and choose a creature in that graveyard. Esc cancels.")
		elif effect in ["reanimate", "repair", "pale_revival"]:
			if id >= 2: _hint("Click a hero portrait to open that graveyard.")
			else:
				selected_creature = id
				inspect_graveyard = true
				_hint("Choose a creature in this graveyard. Esc cancels.")
		elif effect == "exchange":
			var invalid := duel._target_error(card, id)
			if not invalid.is_empty(): _hint(invalid)
			elif duel.valid_grave_targets(card).is_empty(): _hint("Your graveyard contains no creature to return.")
			else:
				exchange_target = id
				selected_creature = duel.active_side()
				inspect_graveyard = true
				_hint("Choose the creature to return from your graveyard. Esc cancels.")
		elif duel.variable_power(card) and _target_before_power(card):
			# Shield of Force, Ether Power, Fresh Wind: the target, then X.
			var invalid := duel._target_error(card, id)
			if not invalid.is_empty(): _hint(invalid)
			else:
				var index := selection
				selection = -1
				_open_power(index, id)
		elif duel.cast(selection, id, -1, selection_power):
			selection = -1
			selection_power = 0
			_hint("Spell cast.")
		else:
			_hint(duel.error)
	# Likewise a click on an attacker orders a block only when the selected
	# creature is an own defender that can block it (the block cursor's rule);
	# otherwise the attacker is selected, with no refusal shown, as in the
	# original (#377).
	elif duel.phase == ELDuel.Phase.DEFENCE and duel.creatures.has(selected_creature) and duel.creatures[selected_creature].owner == 1 - duel.attacker \
			and duel.attacks.has(id) and duel.block_problem(selected_creature, id).is_empty():
		if not duel.assign_block(selected_creature, id): _hint(duel.error)
	# A click on the enemy hero sends the selected creature in only when it is
	# an own creature, not yet attacking, that may attack now (the attack
	# cursor's rule); with any other selection (an enemy creature, one
	# already attacking or unable to) the focus moves to that hero, as in the
	# original (player report #377).
	elif duel.phase == ELDuel.Phase.ATTACK and id == 1 - duel.attacker and selected_creature >= 2 and selection_phase == _phase_mark() \
			and duel.creatures.has(selected_creature) and not duel.attacks.has(selected_creature) and duel.can_attack(selected_creature):
		if not duel.toggle_attack(selected_creature): _hint(duel.error)
	else:
		selected_creature = id
		selection_phase = _phase_mark()
		inspect_graveyard = inspect_graveyard and id < 2
	_refresh()

## The cursor and clicks share the same readiness checks.
func _target_ready(id: int) -> bool:
	# Selected spells and abilities validate against the settled rules.
	if selection < 0 and ability_selection.is_empty() and (_display_lagging() or not _hits_waiting.is_empty()): return false
	return id < 2 or not models.has(id) or not bool(models[id].get_meta("arriving", false))

## Only attack orders require a selection made in the current phase.
func _phase_mark() -> String:
	return "%d:%d:%d" % [duel.round_number, duel.attacker, duel.phase] if duel != null else ""

func _cast_card(index: int) -> void:
	if _human_turn(true) and duel.can_cast_from_hand(index): _leave_power(index)
	if not _human_turn() or (game_console != null and game_console.enemy_hand(duel)) or not duel.can_cast_from_hand(index):
		return
	var card: String = duel.heroes[duel.active_side()].hand[index]
	ability_selection.clear()
	exchange_target = -1
	selection_power = 0
	if duel is ELAllodsDuel and allods and (duel.island(card) or not duel.rune_at(duel.active_side(), index).is_empty()) and allods.card_pressed(duel, index): return
	if duel.variable_power(card) and not _target_before_power(card):
		selection = -1
		_open_power(index)
		_refresh()
		return
	_aim_card(index)

## Casts a hand card or asks for its target. `power` names the rune it is cast
## with (ELAllodsDuel), if any.
func _aim_card(index: int, power := 0) -> void:
	var card: String = duel.heroes[duel.active_side()].hand[index]
	selection_power = power
	if duel.target_kind(card) != "none":
		selection = -1 if selection == index else index
		var wanted := "hero portrait to open its graveyard" if duel.target_kind(card) == "grave" else duel.target_kind(card)
		_hint("Select a %s for %s. Esc cancels." % [wanted, duel.card_name(card)])
		# A spell that takes a creature from the own graveyard only opens it
		# at once (player report #123); one that can use either graveyard
		# (Quick Fix) waits for a hero portrait, as in the original (#402).
		var rule := ELCatalog.rule(profile, card)
		var own_only: bool = rule.get("effect", "") == "repair" or (rule.get("effect", "") == "reanimate" and rule.get("own_grave", false))
		if selection == index and duel.target_kind(card) == "grave" and own_only:
			var side := duel.active_side()
			if not duel.valid_grave_targets(card, side).is_empty():
				selected_creature = side
				inspect_graveyard = true
				_hint("Choose a creature in this graveyard. Esc cancels.")
	else:
		if not duel.cast(index, -1, -1, power):
			_hint(duel.error)
		selection = -1
	_refresh()

# --- Hand card dragging (remake addition) ---------------------------------------
# A hand card can be dragged out of the rail and dropped where a click would
# send it: a targeted spell onto its creature or hero (or onto a hero for a
# graveyard choice, which then continues as after a click), an untargeted
# spell or a summon onto the battlefield. A drop on the panel, back on the
# rail or on a character the spell cannot take casts nothing. A mouse drag
# starts after DRAG_SLOP design pixels; on touch, where a drag along the rail
# scrolls it, only when the finger leaves the rail upward.

## Pointer travel (design pixels) that turns a press on a hand card into a drag.
const HAND_DRAG_SLOP := 6.0
## Height of the bottom panel (design pixels); drops on it cast nothing.
const HAND_DROP_PANEL := 120.0
## {} or the held card: index, card, from (viewport point), started,
## untargeted, deferred (a mouse click whose cast waits for the release),
## button.
var _hand_drag: Dictionary = {}
## Set while a release that ended a drag goes on to the card's button, so the
## button does not take it as a click.
var _hand_drag_swallow := false
var _hand_drag_icon: TextureRect

func _bind_hand_drag(button: TextureButton) -> void:
	if button.has_meta("hand_drag"): return
	button.set_meta("hand_drag", true)
	button.gui_input.connect(_hand_button_input.bind(button))

## The press on a hand card (and the button's view of the release ending it).
func _hand_button_input(event: InputEvent, button: TextureButton) -> void:
	if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT: return
	if not event.pressed:
		if _hand_drag_swallow:
			_hand_drag_swallow = false
			button.accept_event()
		return
	_hand_drag_swallow = false
	_hand_drag_cancel()
	if button.disabled or not button.has_meta("hand_index") or not _human_turn(true): return
	if game_console != null and game_console.enemy_hand(duel): return
	var index := int(button.get_meta("hand_index"))
	var cards: Array = duel.heroes[duel.active_side()].hand
	if index < 0 or index >= cards.size() or cards[index] != button.get_meta("card", ""): return
	_leave_power(index)
	if not _human_turn(): return
	var card: String = cards[index]
	# A card with a rune can be dropped on its target; the version is chosen then.
	var runed: bool = duel is ELAllodsDuel and not duel.rune_at(duel.active_side(), index).is_empty()
	if duel is ELAllodsDuel and not runed and ELAllodsChoices.needed(duel, index): return
	# A card that asks for X first opens its choice on the press as before.
	if duel.variable_power(card) or not duel.can_cast_from_hand(index): return
	var untargeted := duel.target_kind(card) == "none"
	_hand_drag = {"index": index, "card": card, "from": button.get_global_transform_with_canvas() * event.position,
		"started": false, "untargeted": untargeted, "deferred": false, "button": weakref(button), "runed": runed}
	if (untargeted or runed) and button.action_mode == BaseButton.ACTION_MODE_BUTTON_PRESS:
		# A mouse press would cast it at once; the cast waits for the release,
		# a click on the card or a drop on the battlefield.
		_hand_drag.deferred = true
		button.accept_event()

## Pointer moves and the release while a hand card is held (from _input).
func _hand_drag_track(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var at: Vector2 = event.position
		if not _hand_drag.started:
			if not event.button_mask & MOUSE_BUTTON_MASK_LEFT: return
			if not _hand_drag_leaves(at): return
			if not _hand_drag_start(): return
		_hand_drag_follow(at)
		return
	if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT or event.pressed: return
	var drag := _hand_drag
	_hand_drag_cancel()
	if drag.started:
		_hand_drag_swallow = true
		_hand_drop(drag, event.position)
	elif drag.deferred:
		var button: TextureButton = drag.button.get_ref()
		if button != null and button.is_visible_in_tree() and (button.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, button.size)).has_point(event.position):
			ELUiSounds.play(profile, ELCombatStrip.SOUND)
			_cast_card(drag.index)

## True once the held card has travelled far enough to be dragged.
func _hand_drag_leaves(at: Vector2) -> bool:
	var to_hud := hud_root.get_global_transform_with_canvas().affine_inverse()
	if ELTouchInput.enabled:
		return (to_hud * at).y < card_scroll.position.y
	return (to_hud * at).distance_to(to_hud * Vector2(_hand_drag.from)) > HAND_DRAG_SLOP

## Picks the held card up: a targeted spell becomes the selection the targeting
## cursor and highlights follow. False when it can no longer be played.
func _hand_drag_start() -> bool:
	var cards: Array = duel.heroes[duel.active_side()].hand
	var index: int = _hand_drag.index
	if not _human_turn() or index >= cards.size() or cards[index] != _hand_drag.card or not duel.can_cast_from_hand(index):
		_hand_drag_cancel()
		return false
	if not _hand_drag.untargeted and selection != index:
		if _hand_drag.runed:
			ability_selection.clear()
			exchange_target = -1
			selection_power = 0
			selection = index
			_refresh()
		else: _cast_card(index)
		if selection != index:
			_hand_drag_cancel()
			return false
	_hand_drag.started = true
	if _hand_drag_icon == null:
		_hand_drag_icon = TextureRect.new()
		_hand_drag_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_hand_drag_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_hand_drag_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_hand_drag_icon.modulate.a = 0.85
		_hand_drag_icon.size = Vector2.ONE * ELListLook.ITEM_SIZE
	if _hand_drag_icon.get_parent() != hud_root:
		if _hand_drag_icon.get_parent() != null: _hand_drag_icon.get_parent().remove_child(_hand_drag_icon)
		hud_root.add_child(_hand_drag_icon)
	hud_root.move_child(_hand_drag_icon, -1)
	_hand_drag_icon.texture = profile.card_icon(_hand_drag.card)
	_hand_drag_icon.show()
	return true

## The card picture under the pointer and the character it would land on.
func _hand_drag_follow(at: Vector2) -> void:
	if _hand_drag_icon != null:
		_hand_drag_icon.position = hud_root.get_global_transform_with_canvas().affine_inverse() * at - _hand_drag_icon.size * 0.5
	var target := _hand_drop_target(at)
	combat_hover = target if target >= 0 else -1

## What a drop at viewport point `at` lands on: a hero portrait's side, a
## character on the battlefield, -1 for open ground, -2 for the panel.
func _hand_drop_target(at: Vector2) -> int:
	if _overlay_open(): return -2
	for side in hero_buttons.size():
		var portrait: Button = hero_buttons[side]
		if portrait.is_visible_in_tree() and (portrait.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, portrait.size)).has_point(at): return side
	var local := hud_root.get_global_transform_with_canvas().affine_inverse() * at
	if local.y >= hud_root.size.y - HAND_DROP_PANEL: return -2
	return _character_at(at)

## Drops the dragged card at viewport point `at`.
func _hand_drop(drag: Dictionary, at: Vector2) -> void:
	var index: int = drag.index
	var cards: Array = duel.heroes[duel.active_side()].hand
	var playable: bool = _human_turn() and index < cards.size() and cards[index] == drag.card
	var target := _hand_drop_target(at) if playable else -2
	if drag.runed and target != -2 and allods:
		selection = -1
		ELUiSounds.play(profile, ELCombatStrip.SOUND)
		allods.card_pressed(duel, index, target)
		return
	if drag.untargeted:
		if target == -2: _hint("Cast cancelled.")
		else:
			ELUiSounds.play(profile, ELCombatStrip.SOUND)
			_cast_card(index)
		return
	if selection != index:
		_refresh()
		return
	if target < 0:
		selection = -1
		_hint("Selection cancelled.")
		_refresh()
		return
	# A drop is the target click; one that took the card no step further
	# (a character the spell cannot take) puts the card back.
	var before: Array = [exchange_target, selected_creature, inspect_graveyard, cards.size()]
	_target(target)
	var aimed := target == int(before[1]) and duel._target_error(str(drag.card), target).is_empty()
	if selection == index and not aimed and before == [exchange_target, selected_creature, inspect_graveyard, duel.heroes[duel.active_side()].hand.size()]:
		selection = -1
		_refresh()

## Drops the held card without casting it.
func _hand_drag_cancel() -> void:
	_hand_drag = {}
	if _hand_drag_icon != null: _hand_drag_icon.hide()

## Whether a pay-X spell takes its target before X. The original asks in
## the order of the spell's target kinds: PSBR and SHFR [1, 5], FRWN
## [0, 5] name the target first, Comet (FireBall class) [5, 4] asks X first.
func _target_before_power(card: String) -> bool:
	return str(ELCatalog.rule(profile, card).get("target", "")) in ["creature", "hero"]

## `target` >= 0: the target was chosen already, confirming X casts the spell.
func _open_power(index: int, target := -1) -> void:
	var card: String = duel.heroes[duel.active_side()].hand[index]
	pending_power = {"duel": duel, "side": duel.active_side(), "turn": duel.turn_serial, "index": index, "card": card, "target": target}
	power_heading.text = duel.card_name(card) + (" · health to pay (X)" if ELCatalog.rule(profile, card).get("x_source") == "health" else " · extra ether (X)")
	# Both games open the choice at the most the hero can pay (ether after
	# the card's cost); Channel, paid in health, opens at 1.
	var health: bool = ELCatalog.rule(profile, card).get("x_source") == "health"
	# With the value the box names what is chosen (T_SPELL_PARAM11/12 ether,
	# 23/24 health; player report #104).
	power_dialog.open(0, duel.maximum_power(card), 1 if health else duel.maximum_power(card), param_prompt(11 if health else 5, " "))
	_preview_power()
	_show_power_panel()

func _preview_power(_value := 0.0) -> void:
	if pending_power.is_empty(): return
	if pending_power.has("ability"):
		power_preview.text = "Pay %d ether · %d left after use" % [int(power_amount.value), duel.available_mana(duel.active_side()) - int(power_amount.value)]
		return
	var card: String = pending_power.card
	var amount := int(power_amount.value)
	var channel_loss := duel.channel_cost(card) if amount > 0 else 0
	var rule := ELCatalog.rule(profile, card)
	var target_text: String = {"enemy": "Enemy creatures", "all": "All creatures", "ground": "All creatures without flying", "flying": "All flying creatures", "heroes": "Both heroes"}.get(rule.get("scope", "enemy"), "")
	if rule.effect == "damage": target_text = "A creature or hero of your choice"
	var result := "%d damage" % amount
	if rule.effect == "draw":
		target_text = "The chosen hero"
		result = "draws %d cards" % amount
	elif rule.effect == "enchant":
		target_text = "The chosen creature"
		result = ("+%d health" if rule.get("stat") == "toughness" else "+%d power") % amount
	if rule.get("x_source") == "health":
		# Channel pays X in health: X damage to the caster, X (+4 in the first game) ether, the opponent heals X.
		var side := duel.active_side()
		var gain := amount + (0 if duel.second_rules(card) else 4)
		power_preview.text = "You take %d damage · opponent heals %d\n+%d ether · %d ether total\nAfter casting: %d health · %d ether" % [amount, amount, gain, duel.cost(card), duel.heroes[side].health - amount, duel.heroes[side].mana - duel.cost(card) + gain]
		return
	power_preview.text = "%s\n%s · %d ether total\nAfter casting: %d ether · %d channels" % [target_text, result, duel.cost(card) + amount, duel.heroes[duel.active_side()].mana - duel.cost(card) - amount, duel.heroes[duel.active_side()].channels - channel_loss]
	if duel.channel_cost(card) > 0: power_preview.text += "\nRequires %d channels; sacrifices them when X is greater than zero." % duel.channel_cost(card)

## Pay-X creature abilities reuse the spell power dialog.
## `target` >= 0: the target was chosen already, confirming X uses the ability.
func _open_ability_power(source: int, ability: Dictionary, target := -1) -> void:
	pending_power = {"duel": duel, "side": duel.active_side(), "turn": duel.turn_serial, "source": source, "ability": ability, "target": target}
	power_heading.text = str(ability.name) + " · ether to pay (X)"
	var available := duel.available_mana(duel.active_side())
	power_dialog.open(int(ability.get("minimum", 0)), available, available, param_prompt(5, " "))
	_preview_power()
	_show_power_panel()

func _power_tooltip() -> void:
	if power_dialog.readout != null: power_dialog.readout.tooltip_text = power_heading.text + "\n" + power_preview.text

func _show_power_panel() -> void:
	_power_tooltip()
	phase_label.hide()
	power_dialog.show()
	power_dialog.layout()

func _hide_power_panel() -> void:
	power_dialog.close()
	phase_label.show()

func _confirm_power() -> void:
	var choice := pending_power.duplicate()
	pending_power.clear()
	_hide_power_panel()
	if choice.has("ability"):
		if choice.duel != duel or choice.side != duel.active_side() or choice.turn != duel.turn_serial or not _human_turn(): return
		var amount := int(power_amount.value)
		if choice.ability.target == "none" or int(choice.get("target", -1)) >= 0:
			if not duel.use_ability(choice.source, choice.ability.key, int(choice.get("target", -1)), -1, amount): _hint(duel.error)
		else:
			ability_selection = {"source": choice.source, "key": choice.ability.key, "target": choice.ability.target, "amount": amount}
			_hint("%s · %d ether: choose a %s. Esc cancels." % [choice.ability.name, amount, "hero" if choice.ability.target == "hero" else str(choice.ability.target)])
		_refresh()
		return
	if choice.is_empty() or choice.duel != duel or choice.side != duel.active_side() or choice.turn != duel.turn_serial or not _human_turn(): return
	var cards: Array = duel.heroes[duel.active_side()].hand
	if choice.index >= cards.size() or cards[choice.index] != choice.card:
		_hint("The selected spell changed. Select it again.")
		_refresh()
		return
	selection_power = int(power_amount.value)
	if duel.target_kind(choice.card) == "none" or int(choice.get("target", -1)) >= 0:
		if not duel.cast(choice.index, int(choice.get("target", -1)), -1, selection_power): _hint(duel.error)
		selection_power = 0
	else:
		selection = choice.index
		_hint("%s · %d damage. Select a creature or hero. Esc cancels." % [duel.card_name(choice.card), selection_power])
	_refresh()

## Picking a hand card leaves an open X choice, as in the originals (#487).
## The spell the choice is for keeps it.
func _leave_power(index: int) -> void:
	if power_dialog == null or not power_dialog.visible or int(pending_power.get("index", -1)) == index: return
	pending_power.clear()
	_hide_power_panel()

func _cancel_power() -> void:
	pending_power.clear()
	selection = -1
	selection_power = 0
	_hide_power_panel()
	_hint("Spell selection cancelled.")
	_refresh()

## `beside_power`: whether the X choice being open is no obstacle (the hand).
func _human_turn(beside_power := false) -> bool:
	if _strategic_battle() and (not strategic_session.battle_started or not strategic_session.relay.can_play()): return false
	return duel != null and replay_player == null and not demo and not auto_combat and not _overlay_open(beside_power) and duel.phase != ELDuel.Phase.FINISHED and _human_side() and not hot_pending and not _melee_busy() and (not _hot_seat() or hot_side == duel.active_side())

# --- Hot seat (MultiplayerStart -> HotSeat) -----------------------------------

## Both sides are local human players taking the screen in turn.
func _hot_seat() -> bool:
	if duel == null or replay_player != null or combat_tutorial != null or demo: return false
	if duel is ELAllodsDuel and duel_match == null: return duel.setup.get("local_two", false)
	return duel_match != null and duel_match.hot_seat

## Hand-over (EL1, EL2): whenever the
## side that must act changes, the hand, rail and selection are hidden and a
## modal box with OK names the next player; that player's hand and controls
## appear only after OK. No box while the same side continues. The remake
## also shows it at each round start and after loading a save.
func _check_handover() -> void:
	if not _hot_seat() or hot_pending or _shown_phase() == ELDuel.Phase.FINISHED: return
	if _shown_active_side() == hot_side or _shown_active_side() != duel.active_side(): return
	hot_pending = true
	selection = -1
	selection_power = 0
	exchange_target = -1
	selected_creature = -1
	ability_selection.clear()
	call_deferred("_show_handover")

## T_MB_HOT_SEAT_DUEL_WAIT ("player %d") while the side's name is the default
## hero caption, else T_MB_HOT_SEAT_DUEL_WAIT_COMBAT with the name.
func _handover_text(side: int) -> String:
	var name := String(duel_match.names[side]) if duel_match != null else ""
	if duel is ELAllodsDuel and duel_match == null:
		name = str(duel.heroes[side].get("title", ""))
		if name == str(duel.heroes[1 - side].get("title", "")): name = ""
	var plain := profile.text("CtrlDUMyHero" if side == 0 else "CtrlDUEnemyHero")
	if name.is_empty() or name == plain: return profile.text("T_MB_HOT_SEAT_DUEL_WAIT").replace("%d", str(side + 1))
	return profile.text("T_MB_HOT_SEAT_DUEL_WAIT_COMBAT").replace("%s", name)

func _show_handover() -> void:
	if not hot_pending or duel == null: return
	var host := _battle_host()
	if host == null:
		_confirm_handover()
		return
	host.inform_hosted(_handover_text(duel.active_side()), _confirm_handover)
	options_layer.show()
	host.show()

func _confirm_handover() -> void:
	if not hot_pending: return
	hot_pending = false
	var leaving := hot_side
	hot_side = duel.active_side() if duel != null else -1
	_hand_camera_over(leaving, hot_side)
	_place_hero_boxes()
	_refresh()

## Hot seat: each player keeps their own camera. The view of the player
## leaving is kept and the new player's own comes back; a player's first
## view is the standing view from their end (EL1: per-side
## view records saved and restored).
func _hand_camera_over(leaving: int, arriving: int) -> void:
	if camera == null or arriving < 0 or leaving == arriving: return
	if leaving >= 0: hot_views[leaving] = [camera_target, camera_yaw, camera_pitch, camera_distance]
	var saved: Array = hot_views[arriving]
	if saved.is_empty():
		# The first player of a round (or of a loaded save) keeps the view
		# the battle opened with.
		if leaving >= 0 or arriving != 0: _default_view()
		return
	camera_target = saved[0]
	camera_yaw = saved[1]
	camera_pitch = saved[2]
	camera_distance = saved[3]
	_update_camera()

## The acting side is played from this screen (not by the practice opponent).
func _human_side() -> bool:
	return _local_side(duel.active_side())

## Starts auto combat on the player's turn, or stops it at any time; starting
## cancels any half-made selection and the attackers or blockers chosen so far
## (ELPracticeAI.release_assignments). Not offered in the recorded tutorial.
func _toggle_auto() -> void:
	if network_duel != null or strategic_session != null: return
	if auto_combat:
		_set_auto(false)
	elif _human_turn() and combat_tutorial == null and not _hot_seat() and not _in_puzzle():
		selection = -1
		selection_power = 0
		exchange_target = -1
		selected_creature = -1
		ability_selection.clear()
		# The computer takes the phase over from scratch: attackers sent
		# without a tax and blockers assigned by hand are taken back, so that
		# its lookahead chooses them again.
		ELPracticeAI.release_assignments(duel)
		_set_auto(true)

func _set_auto(on: bool) -> void:
	auto_combat = on
	auto_off_button.visible = on
	_refresh()

func _end_phase() -> void:
	if duel == _arena_battle and _arena_battle != null and duel.phase == ELDuel.Phase.FINISHED:
		if ending_over(): _finish_arena_battle()
		return
	if duel == _expedition_battle and duel.phase == ELDuel.Phase.FINISHED:
		if ending_over(): _finish_expedition_battle()
		return
	if network_duel != null and duel.phase == ELDuel.Phase.FINISHED:
		if ending_over(): _show_network_round()
		return
	if _campaign_battle() != null and duel.phase == ELDuel.Phase.FINISHED:
		# A fallen hero's death is always shown; only the winner's victory
		# clip may be cut (_skip_victory).
		if ending_over(): _close_campaign_battle()
		else: _skip_victory()
		return
	if duel_match != null and duel.phase == ELDuel.Phase.FINISHED:
		_continue_match()
		return
	if combat_tutorial != null and duel.phase == ELDuel.Phase.FINISHED:
		_leave_combat_tutorial()
		return
	if _in_puzzle() and duel.phase == ELDuel.Phase.FINISHED:
		puzzle_mode.show_result()
		return
	selection = -1
	selection_power = 0
	exchange_target = -1
	ai_clock = 0.0
	ability_selection.clear()
	# Both original editions have separate own-attack declaration shots for
	# the group the player commits, not for each selection/recall click; the
	# shot itself waits for the fight (_auto_attack_own).
	var own_attack_side := int(duel.attacker)
	var committing: Array[int] = []
	if profile.id in ["el1", "el2"] and duel.phase == ELDuel.Phase.ATTACK and _local_side(own_attack_side):
		for id: int in duel.attacks:
			if models.has(id): committing.append(id)
	if not duel.end_phase():
		_hint(duel.error)
	elif not committing.is_empty():
		declared_attackers = committing
		own_attack_pending = own_attack_side

## Space in battle (held, it repeats): one step of the presentation at a
## time. During a fight it ends the current attacker's exchange: its blows
## land together and it walks home while the next attacker sets off (during
## the last walk home everyone is home at once, resting figures lying down);
## what follows the attacks (deaths after them, the next phase) plays as
## usual. Otherwise the casts and walks being shown end. Sounds are never cut: attack hits,
## deaths and spell sounds still play (a spell's held sounds start at once).
## The death of a hero is never skipped; the winner's victory clip may be, by
## a fresh press: Space held on from skipping what came before (`repeat`, the
## key's auto-repeat) leaves it to play.
func _skip_battle_step(repeat := false) -> void:
	if not ending.is_empty() or not _ending_waiting.is_empty():
		if not repeat: _skip_victory()
		return
	if _melee_busy():
		if not melee.skip_exchange(): melee.finish()
		return
	_skip_battle_presentation(true)

## The end of a won battle: Space or the end button end the winner's victory
## clip at once (the figure stands idle). The battle closes no later than
## the clip would have ended, and not before the winner's fanfare has
## played out (#272); the fanfare is never cut, nor is a fallen hero's
## death clip.
func _skip_victory() -> void:
	if ending.is_empty() or String(ending.stage) != "victory": return
	var winner := int(ending.winner)
	if ending.has("clip") and models.has(winner) and models[winner].clip == String(ending.clip) and models[winner].has_clip("cidle"):
		models[winner].play("cidle")
	ending.erase("clip")
	ending.length = minf(float(ending.length), maxf(float(ending.clock), float(ending.get("fanfare", 0.0))))

## Ends the presentation being shown at once (checks and loads use it for
## the whole queue). With `keep_sounds` (Space) it stops at a fight, which
## Space then takes one exchange at a time, and the skipped sounds still play.
func _skip_battle_presentation(keep_sounds := false) -> void:
	if (_melee_busy() or _cast_busy() or not _arrivals.is_empty() or not _effect_cast.is_empty()
		or not _battle_cues.is_empty() or (auto_camera != null and auto_camera.active())
		or (is_instance_valid(melee) and melee.has_moves())):
		_skipping_presentation = true
		# Without `keep_sounds` the skipped events' sounds are dropped, not
		# left to play long after them (player report #141); with it the
		# sounds held for a gesture start now instead.
		var audio_on := is_instance_valid(battle_audio)
		if audio_on:
			if keep_sounds: battle_audio.release_held()
			else:
				battle_audio.cut()
				battle_audio.silenced = true
		var remaining := presentation.events.size() + 1
		for _step in remaining:
			if keep_sounds and _melee_busy(): break
			if _melee_busy(): melee.finish()
			if not _effect_cast.is_empty(): _start_cast_effects()
			_step_arrivals(true)
			presentation.cast_until = elapsed
			if presentation.events.is_empty(): break
			_step_cast_queue()
		_finish_battle_cues()
		_step_front_line()
		if is_instance_valid(melee) and not _melee_busy(): melee.finish_moves()
		if camera != null: _update_camera()
		for id: int in models.keys():
			var clip: String = models[id].clip
			if clip in ACTION_CLIPS or clip in ["utap", "uuntap"]:
				_animation_done(clip, id)
		if audio_on and not keep_sounds:
			battle_audio.silenced = false
			battle_audio.cut()
		_skipping_presentation = false
		_sync_shown()
		_refresh()
	# A fallen hero's death effect plays out.
	if effects != null and ending.is_empty(): effects.finish_transients()

## The fight of the player's committed attack begins (its first blow is about
## to be shown): the declaration shot at the declared attackers still on the
## field. The first blow's AttackCombat shot follows it (_auto_fight).
func _auto_attack_own(attacking: int, creatures: Dictionary) -> void:
	var side := own_attack_pending
	own_attack_pending = -1
	# A fight of the other side's turn: the player's attackers never fought.
	if attacking != side or not _auto_camera_on(): return
	var middle := Vector3.ZERO
	var slots: Array[int] = []
	for id: int in declared_attackers:
		if creatures.has(id) and models.has(id):
			middle += models[id].position
			slots.append(int(models[id].get_meta("slot", 0)))
	if slots.is_empty(): return
	auto_camera.attack_own(side, middle / slots.size(), int(settings.values.get("auto_camera_dynamics", 50)), slots)

func _spawn_creature(c: Dictionary, previous := -1) -> void:
	var original: Dictionary = profile.table("CombatCreatures")[c.card]
	var model := ELModel.new()
	stage.add_child(model)
	if not model.build(profile, original.Model, "Creatures/" + original.Texture, "Creatures/" + original.SecTexture if original.has("SecTexture") else ""):
		push_error(model.error)
	model.scale = Vector3.ONE * float(original.get("Scale", 1.0))
	model.set_meta("sound_directory", original.get("SndDir", ""))
	model.set_meta("attack_sound", original.get("AttackSndType", ""))
	model.set_meta("skin_sound", original.get("SkinSndType", ""))
	model.set_meta("blood", original.get("Blood", ""))
	models[c.id] = model
	_assign_creature_home(int(c.id), int(c.owner), previous)
	model.position = homes[c.id]
	# A new creature faces the centre of the arena.
	model.rotation.y = atan2(-model.position.x, -model.position.z)
	# EL2 puts the creature into its idle with the ready/resting state before
	# showing it.
	# The summoning gesture on Pale and neutral figures belongs to caster use.
	if profile.id == "el2": _play_figure_idle(model, c, bool(c.resting))
	if profile is ELAllodsProfile: EffectTable.Islands.attach(effects, model, String(c.card), profile)
	model.animation_finished.connect(_animation_done.bind(c.id))
	model.frame_event.connect(_footfall.bind(c.id))
	_hear_idle(model)
	if is_instance_valid(effects): effects.attach(model)
	_add_label(c.id)

## Assigns a free slot on the side currently shown by the battle playback.
func _assign_creature_home(id: int, side: int, previous := -1) -> void:
	var occupied: Array[int] = []
	for other: int in models:
		if other != id and other != previous and not models[other].get_meta("dying", false) and int(models[other].get_meta("slot_side", -1)) == side:
			occupied.append(int(models[other].get_meta("slot", 0)))
	# Water Link can return before the old figure starts falling (#467).
	var slot := 0
	if models.has(previous) and models[previous].get_meta("slot_side", -1) == side:
		slot = int(models[previous].get_meta("slot", 0))
		if occupied.has(slot): slot = 0
	while occupied.has(slot): slot += 1
	var model: ELModel = models[id]
	model.set_meta("slot", slot)
	model.set_meta("slot_side", side)
	# The original's arc of home slots; combat ordering lives only in ELDuel.
	var home := ELMeleePlayback.slot_position(side, slot, ELMeleePlayback.Line.HOME, profile is ELAllodsProfile)
	home.y = arena.ground_height(home.x, home.z)
	homes[id] = home

## First-game figure entrance, separate from the card's summoning effect.
func _enter(id: int) -> void:
	if profile.id != "el1": return
	var summoned: ELModel = models[id]
	if summoned.has_clip("usummon") and summoned.play("usummon"):
		battle_audio.unit(summoned, "summon")

## Holds a hero's summon effects until the caster has been shown.
func _hold_arrival(pending: Dictionary) -> bool:
	var ids: Array[int] = []
	for id: int in pending.get("affected", []):
		# A creature the spell brings back or copies has its own arrival.
		if _arrivals.any(func(other: Dictionary) -> bool: return id in other.ids): continue
		if models.has(id) and models[id].get_meta("arriving", false): ids.append(id)
	if ids.is_empty(): return false
	var side := int(pending.side)
	var second := profile.id == "el2"
	var gesture := 0.0
	if pending.artifact: gesture = float(pending.get("gesture", 0.0))
	elif models.has(side) and not bool(settings.values.get("hide_cast", false)):
		gesture = maxf(0.0, models[side].clip_seconds(_cast_clip(side, String(pending.card)))) if second else _summon_mark(side, String(pending.card))
	var buffs: Array = pending.get("arrival_buffs", [])
	var previous: Dictionary = pending.get("arrival_stats", {})
	var stats := {}
	for cue: Dictionary in buffs:
		var target := int(cue.target)
		if previous.has(target): stats[target] = previous[target]
	_arrivals.append({"card": String(pending.card), "side": side, "ids": ids, "since": elapsed,
		"camera": second and auto_camera != null and auto_camera.showing_caster(),
		"gesture": gesture,
		"buffs": buffs, "stats": stats,
		"shown_at": -1.0})
	if pending.has("shot_results"): _arrivals[-1].shot_results = pending.shot_results
	return true

## Keeps what an Evil Islands creature's shot does until that shot lands: the
## rules settle it with the summon, before the creature stands there to fire.
func _hold_for_shot(data: Dictionary) -> bool:
	if _skipping_presentation or not is_inside_tree() or data.kind == "island_arrival" or int(data.get("arrival", -1)) >= 0: return false
	var place: Dictionary = _effect_cast
	for arrival: Dictionary in _arrivals:
		if not place.has("shot_results"): place = arrival
	if not place.has("shot_results"): return false
	var id := _result_figure(data)
	if id >= 0: _hits_waiting[id] = int(_hits_waiting.get(id, 0)) + 1
	if data.kind != "exile" and data.has("shown"): presentation.wait_for(int(data.shown.serial))
	place.shot_results.append(data)
	return true

func _land_shot(results: Array) -> void:
	for data: Dictionary in results:
		if data.kind == "exile": _finish_exile(int(data.target))
		else: _late_result(data, _result_figure(data))

## Keeps the death (or hit) of a creature that is still arriving, and what
## follows from it in the same moment, until its summon has been seen: a
## creature Rage kills on arrival appears, takes the enchantment's marks and
## only then falls (#493).
func _hold_for_arrival(data: Dictionary) -> bool:
	if _skipping_presentation or not is_inside_tree(): return false
	var id := _result_figure(data)
	var owner := -1
	if id >= 2 and data.kind in ["damage", "death"] and models.has(id) and models[id].get_meta("arriving", false): owner = id
	elif int(_arrival_held.frame) == Engine.get_process_frames() and _arrival_results.has(int(_arrival_held.id)): owner = int(_arrival_held.id)
	if owner < 0: return false
	if id >= 0: _hits_waiting[id] = int(_hits_waiting.get(id, 0)) + 1
	if data.has("shown"): presentation.wait_for(int(data.shown.serial))
	_arrival_results.get_or_add(owner, []).append(data)
	_arrival_held = {"frame": Engine.get_process_frames(), "id": owner}
	return true

func _land_arrival_results(id: int) -> void:
	var results: Array = _arrival_results.get(id, [])
	_arrival_results.erase(id)
	for data: Dictionary in results: _late_result(data, _result_figure(data))

## The arriving creature strikes: its attack clip, one shot at everyone it
## hits as the clip reaches its key frame, and the results where that lands.
func _fire_arrival_shot(arrival: Dictionary, instant: bool) -> void:
	var results: Array = arrival.get("shot_results", [])
	var shots: Array = arrival.buffs.filter(func(cue: Dictionary) -> bool: return cue.kind == "island_arrival" and EffectTable.Islands.shoots(cue.card))
	if instant or shots.is_empty():
		_land_shot(results)
		return
	arrival.buffs = arrival.buffs.filter(func(cue: Dictionary) -> bool: return cue not in shots)
	var shooter: ELModel = models.get(int(shots[0].arrival))
	var leaves := 0.2
	if shooter != null and _action_clips_shown() and shooter.template.begins_with("island_") and shooter.play("uattack"):
		battle_audio.unit(shooter, "attack")
		leaves = maxf(leaves, _ability_start({}, int(shots[0].arrival)))
	var effect: String = EffectTable.Islands.arrival(shots[0].card)
	var struck: Array = []
	for cue: Dictionary in shots:
		if models.has(int(cue.target)): struck.append(models[int(cue.target)])
	var lands := leaves + ELCombatEffects.effect_hit_delay(profile, effect)
	_schedule_battle_cue(leaves, _fx_now.bind(effect, {"Start": [shooter], "Finish": struck}))
	_schedule_battle_cue(lands, _land_shot.bind(results))
	presentation.cast_until = maxf(presentation.cast_until, elapsed + lands + 0.3)

## A side that opens the battle may have its script summon creatures (the
## Musician's four dragons) before the view listens: they rise one after
## another in their summon effects as the battle opens, not stand there already.
func _opening_script_summons() -> void:
	var wait := 0.0
	var scripted := ""
	for entry: Dictionary in duel.history:
		if entry.get("kind") == "script_cast":
			scripted = String(entry.get("card", "")) if duel.is_summon(String(entry.get("card", ""))) else ""
		elif entry.get("kind") == "summon" and not scripted.is_empty() and String(entry.creature.get("card", "")) == scripted:
			scripted = ""
			var id := int(entry.creature.get("id", -1))
			if not models.has(id) or not duel.creatures.has(id): continue
			_script_arrival(id, wait)
			wait += maxf(_summon_effect_seconds(String(entry.creature.card)), ELCombatEffects.summon_delay(profile, String(entry.creature.card))) + 0.2

## The first game's global spells act before the view listens, also in the map
## battles they are cast for (#489). Their effects play as the battle opens,
## one after another: the lightning strikes the opposing hero, the snake rises
## in its summon effect, Hostile Environment settles on its caster. Channel
## Warp has no effect of its own in the original either.
func _opening_global_spells() -> void:
	var wait := 0.5
	for i in duel.history.size():
		var entry: Dictionary = duel.history[i]
		if entry.get("kind") != "global_spell": continue
		var caster := int(entry.side)
		match str(entry.get("spell", "")):
			"LGWR":
				var hurt := {}
				for later: Dictionary in duel.history.slice(i + 1):
					if later.get("kind") == "global_spell": break
					if later.get("kind") == "damage" and int(later.get("target", -1)) == 1 - caster:
						hurt = {"kind": "damage", "target": 1 - caster, "amount": int(later.amount)}
						break
				_schedule_battle_cue(wait, _opening_effect.bind("RedLightning", 1 - caster))
				if not hurt.is_empty():
					# The hero still shows the life the bolt takes.
					if not _display_active(): _sync_shown()
					presentation.snapshot.heroes[1 - caster].health = int(presentation.snapshot.heroes[1 - caster].health) + int(hurt.amount)
					_hits_waiting[1 - caster] = int(_hits_waiting.get(1 - caster, 0)) + 1
					_schedule_battle_cue(wait + ELCombatEffects.effect_hit_delay(profile, "RedLightning"), _late_result.bind(hurt, 1 - caster))
				wait += _effect_travel("RedLightning", 1.5) + 0.2
			"HSTL":
				_schedule_battle_cue(wait, _opening_effect.bind("PosEnchantment", caster))
				wait += 1.0
			"FRGF":
				for later: Dictionary in duel.history.slice(i + 1):
					if later.get("kind") != "summon": continue
					var id := int(later.get("creature", {}).get("id", -1))
					if duel.creatures.has(id):
						_script_arrival(id, wait)
						wait += _summon_effect_seconds(String(later.creature.card)) + 0.2
					break
	if wait > 0.5: presentation.cast_until = maxf(presentation.cast_until, elapsed + wait)

func _opening_effect(effect: String, id: int) -> void:
	if not models.has(id): return
	battle_audio.effect(effect, models[id])
	_figure_effect(effect, id)

## A creature a battle script summoned (the Musician's four dragons): hidden,
## then shown in its card's summon effect after `wait` seconds, with its own
## entrance, as a cast summon is but without the hero's gesture.
func _script_arrival(id: int, wait: float) -> void:
	_creature_arrival(duel.creatures.get(id, {}), wait)

## Water Link also waits for the previous figure's death clip to start. Use its event's
## creature: the rules may already have moved past this queued arrival.
func _creature_arrival(c: Dictionary, wait: float, after_death := -1) -> void:
	if c.is_empty() or not models.has(int(c.id)): return
	var id := int(c.id)
	models[id].visible = false
	models[id].set_meta("arriving", true)
	if labels.has(id): labels[id].hide()
	_arrivals.append({"card": String(c.card), "side": int(c.owner), "ids": [id], "since": elapsed, "camera": false,
		"gesture": wait, "after_death": after_death, "buffs": [], "stats": {}, "shown_at": -1.0})

## A second-game spell-jammer a sorcery springs from its trap (only traps
## put them into play).
func _trap_jammer(c: Dictionary) -> bool:
	return profile.id == "el2" and String(c.get("card", "")).begins_with("OSJ") and String(_effect_cast.get("card", "")) != String(c.card)

## The spell-jammers a sorcery sprang: hidden until the hero's cast and the
## spell's effects have run their course, then each in its summon effect.
## Both originals queue each trap's summon behind everything shown before
## it, so a second jammer follows the first one's summon effect.
func _hold_trap_jammers(pending: Dictionary) -> void:
	var cast_left := maxf(0.0, presentation.cast_until - elapsed)
	var wait := maxf(cast_left, _card_effect_seconds(String(pending.card)))
	for id: int in pending.trap_jammers:
		_script_arrival(id, wait)
		if duel.creatures.has(id): wait += _summon_effect_seconds(String(duel.creatures[id].card))

## Seconds the longest effect a cast of `card` names plays.
func _card_effect_seconds(card: String) -> float:
	var frames := 0
	for effect: Variant in ELCombatEffects.Table.card_effects(profile, card):
		frames = maxi(frames, ELCombatEffects.fx_frames(profile, String(effect)))
	return float(frames) / ELParticleFile.FPS

## The Pale Ripple's +1/+1 recipients when it lands: the caster's creatures
## outside the Colourless Plane, as the event's displayed stamp lists them.
func _ripple_recipients(data: Dictionary, side: int) -> Array[int]:
	var out: Array[int] = []
	var listed: Dictionary = data.get("shown", {}).get("creatures", {})
	if listed.is_empty():
		for c: Dictionary in duel.army(side):
			if not duel.in_plane(int(c.id)): out.append(int(c.id))
		return out
	for id: int in listed:
		var c: Dictionary = listed[id]
		if id >= 2 and int(c.owner) == side and not bool(c.plane): out.append(id)
	return out

## Seconds from the start of a hero's summoning gesture to its mark frame,
## where the first game starts the summoned creature's effect.
func _summon_mark(side: int, card: String) -> float:
	if bool(settings.values.get("hide_cast", false)): return 0.0
	var model: ELModel = models[side]
	var clip: Dictionary = model.timing.get(_cast_clip(side, card), {})
	var mark := int(clip.get("mark", -1))
	return mark / (model.fps * maxf(model.speed, 0.01)) if mark > 0 else 0.0

## Starts held summon effects once the caster shot ends, and shows each
## creature at the effect's summon cue.
func _step_arrivals(instant := false) -> void:
	for arrival: Dictionary in _arrivals.duplicate():
		var waited := elapsed - float(arrival.since)
		if float(arrival.shown_at) < 0.0:
			# The old figure can still be awaiting a spell's impact or a melee
			# blow. Both originals start the summon effect at the owner's side
			# as its death clip starts, so the new figure appears while the
			# old one is still falling (#393, #403).
			var previous := int(arrival.get("after_death", -1))
			if models.has(previous) and not instant:
				if not models[previous].get_meta("dying", false): continue
			elif models.has(previous):
				# Skipping this arrival also finishes its preceding death. If
				# the impact was still held, play the death sound before removal.
				if not models[previous].get_meta("dying", false): _show_hit({"kind": "death", "target": previous})
				_remove_model(previous)
			var caster_shown := bool(arrival.camera) and auto_camera != null and auto_camera.showing_caster()
			if not instant and (caster_shown or waited < float(arrival.gesture)) and waited < 8.0: continue
			var targets: Array = []
			for id: int in arrival.ids:
				if models.has(id): targets.append(models[id])
			if not targets.is_empty():
				var caster: ELModel = models.get(int(arrival.side))
				battle_audio.spell(String(arrival.card), caster, targets[0])
				if is_instance_valid(effects): effects.cast(String(arrival.card), {"Start": [caster], "Target": targets})
				# Both originals place the creature, then queue its summon
				# effect and every enchantment's per-creature callback behind
				# that placement: the auras' cues start with the summon
				# effect, at the creature still to appear, not when it shows.
				# An Evil Islands creature strikes once it stands there.
				var later: Array = []
				arrival.ends = elapsed + _summon_effect_seconds(String(arrival.card))
				for cue: Dictionary in arrival.buffs:
					if EffectTable.Islands.waits(cue): later.append(cue)
					else:
						_show_aura_cue(cue)
						for effect: String in EffectTable.AURA_EFFECTS.get(String(cue.get("card", "")), []): arrival.ends = maxf(arrival.ends, elapsed + _effect_travel(effect, 2.5))
				arrival.buffs = later
				# The next action (a cast, an ability, the end of the phase) waits
				# for the summon's own effect, not only for its creature to appear.
				if not instant: presentation.cast_until = maxf(presentation.cast_until, elapsed + _summon_effect_seconds(String(arrival.card)))
			# The creature's close-up starts with its summoning effect, just
			# before it appears (the original queues it at the figure's creation).
			if not instant and _auto_camera_on() and auto_camera != null: auto_camera.summoned(_camera_targets(arrival.ids, int(arrival.side)))
			arrival.shown_at = elapsed + ELCombatEffects.summon_delay(profile, String(arrival.card))
		if not instant and elapsed < float(arrival.shown_at): continue
		_arrivals.erase(arrival)
		for id: int in arrival.ids:
			if not models.has(id):
				_land_arrival_results(id)
				continue
			models[id].visible = true
			models[id].remove_meta("arriving")
			if labels.has(id): labels[id].visible = not models[id].get_meta("dying", false)
			# Its own particles, held while it was hidden.
			if is_instance_valid(effects): effects.attach(models[id])
			_enter(id)
			if not _arrival_results.has(id): continue
			# The summon effect and the auras' marks end and the entrance clip
			# is over first.
			var seen := maxf(float(arrival.get("ends", 0.0)) - elapsed, models[id].clip_seconds("usummon") if models[id].clip == "usummon" else 0.0)
			if instant or seen <= 0.0: _land_arrival_results(id)
			else:
				presentation.cast_until = maxf(presentation.cast_until, elapsed + minf(seen, 3.0))
				_schedule_battle_cue(minf(seen, 3.0), _land_arrival_results.bind(id))
		if arrival.has("shot_results"): _fire_arrival_shot(arrival, instant)
		for cue: Dictionary in arrival.buffs:
			_show_aura_cue(cue)

## Seconds a summon card's effects play (the longest of them), at most 2.
func _summon_effect_seconds(card: String) -> float:
	var frames := 0
	for effect: Variant in ELCombatEffects.Table.card_effects(profile, card):
		frames = maxi(frames, ELCombatEffects.fx_frames(profile, String(effect)))
	return minf(float(frames) / ELParticleFile.FPS, 2.0)

## Live rules resolve the summon immediately. Keep the visible stats from
## before its buffs until the source is on screen. Otherwise the stats of
## the displayed state: a growth, a buff or a curse shows when the blow or
## spell that makes it does (_note_shown).
func _shown_creature_stats(id: int, creature: Dictionary) -> Dictionary:
	for arrival: Dictionary in _arrivals:
		if arrival.stats.has(id): return arrival.stats[id]
	return presentation.snapshot.creatures.get(id, creature) if _display_active() else creature

func _show_aura_cue(cue: Dictionary) -> void:
	var target := int(cue.target)
	if not models.has(target): return
	if cue.kind == "island_arrival":
		var impact: String = EffectTable.Islands.arrival(cue.card)
		if EffectTable.Islands.is_ei(impact):
			if models.has(int(cue.arrival)) and is_instance_valid(effects):
				effects.play(impact, {"Start": [models[int(cue.arrival)]], "Finish": [models[target]]})
		elif not impact.is_empty():
			_figure_effect(impact, target)
			battle_audio.effect(impact, models[target])
		return
	if cue.kind == "island_buff":
		if cue.power != 0 or cue.toughness != 0:
			_float_text(target, "%+d / %+d" % [cue.power, cue.toughness], Color("91dcc2") if cue.power >= 0 else Color("ffc5a4"), true)
		var own: String = EffectTable.Islands.buff(cue.card)
		if cue.power > 0 and not own.is_empty(): _figure_effect(own, target)
		elif cue.power > 0:
			_figure_effect("PosAttack", target)
			if cue.toughness > 0: _figure_effect("PosDefence", target)
			battle_audio.effect("PosAttack", models[target])
		return
	if cue.kind == "war_banner_shift":
		var prefix := "Pos" if int(cue.amount) > 0 else "Neg"
		for effect: String in [prefix + "Attack", prefix + "Defence"]:
			battle_audio.effect(effect)
			_figure_effect(effect, target)
	else:
		for effect: String in EffectTable.AURA_EFFECTS.get(String(cue.card), []):
			battle_audio.effect(effect, models[target])
			_figure_effect(effect, target)

## Declared attackers and blockers step out to their front-line slots (a
## blocker then turns to the attacker it blocks); withdrawn ones walk back.
## Once blows are shown the playback brings everyone home.
func _step_front_line() -> void:
	if not is_instance_valid(melee): return
	var declared: Array[int] = []
	var faces := {}
	if not melee.busy() and _shown_phase() != ELDuel.Phase.FINISHED:
		var attacks: Array = presentation.snapshot.attacks if _display_active() else duel.attacks
		var blocks: Dictionary = presentation.snapshot.blocks if _display_active() else duel.blocks
		for id: int in regenerated_home.keys():
			if not attacks.has(id): regenerated_home.erase(id)
		declared.assign(attacks.filter(func(id: int) -> bool: return not regenerated_home.has(id)))
		for id: int in blocks:
			if attacks.has(int(blocks[id])) and not declared.has(id):
				declared.append(id)
				faces[id] = int(blocks[id])
		# The rules declare an aggressive creature as it is summoned; its
		# figure steps out only once it has appeared and played its entrance
		# (one still waiting for its summon is not on the field yet).
		declared.assign(declared.filter(func(id: int) -> bool:
			return models.has(id) and not models[id].get_meta("arriving", false) and models[id].clip != "usummon"))
		# Figures home from the combat just shown stay there while the shown
		# board still lists them (a life drain's heal holds it), but not into
		# the next turn (#347).
		declared.assign(melee.not_fought(declared, int(presentation.snapshot.get("turn", duel.turn_serial)) if _display_active() else duel.turn_serial))
	if not melee.busy():
		for id: int in declared:
			if not front_line.has(id): melee.step_out(id, int(faces.get(id, -1)))
			elif faces.has(id) and int(front_faces.get(id, -1)) != int(faces[id]): melee.face_block(id, int(faces[id]))
		for id: int in front_line:
			if not declared.has(id): melee.step_back(id)
	front_line = declared
	front_faces = faces

## Combat playback (ELMeleePlayback): true while blows are still being shown.
func _melee_busy() -> bool:
	return is_instance_valid(melee) and melee.busy()

## Set while Space skips the presentation: nothing waits then.
var _skipping_presentation := false
var presentation := ELDuelPresentation.new()
## A life drain's effect has just started: the next heal shows when it arrives.
var _drain_started := false
## The newest display stamp of a rules event.
var _last_stamp: Dictionary = {}
## Creatures the rules have removed whose figures are still on screen (a
## death being shown): id -> the last shown record with its card, owner and
## enchantments. As in both originals, such a creature can still be
## inspected (selected, its strip and tooltip read) until its figure goes
## (#427); nothing can target it.
var _departed: Dictionary = {}
## View clock at which the turn's Stasis sign has played.
var _stasis_until := 0.0
## Results that reach a creature still arriving: creature id -> Array of events.
## They show once its summon has been seen.
var _arrival_results: Dictionary = {}
## The frame and creature of the last one held.
var _arrival_held := {"frame": -1, "id": -1}
## The duel's result event while a loser's hit still waits for its cue.
var _ending_waiting: Dictionary = {}

## The previous action is still on screen: a cast's gesture and cue, a
## summon waiting for its effect, or a summoned creature's entrance clip.
func _presenting(kind := "") -> bool:
	if _skipping_presentation: return false
	if elapsed < presentation.cast_until or not _arrivals.is_empty(): return true
	# An inscription answers what is seen: the blow or the death before it lands first.
	if kind == "boon" and not _hits_waiting.is_empty(): return true
	for id: int in models:
		if id >= 2 and is_instance_valid(models[id]) and models[id].visible and models[id].clip == "usummon": return true
	# The next phase also waits for figures lying down or getting up (#237:
	# a creature home from a fight fell asleep and woke in the same moment).
	if kind == "phase" and figures_turning(): return true
	return false

## A creature is playing its tap or untap clip (lying down to rest or
## getting up).
func figures_turning() -> bool:
	for id: int in models:
		if id < 2 or not is_instance_valid(models[id]) or not models[id].visible: continue
		var model: ELModel = models[id]
		if model.playing and model.clip in ["utap", "uuntap"] and not model.get_meta("dying", false): return true
	return false

## Whether the computer side (the opponent, or the player's side in auto
## combat) may be asked for its next command. Both originals ask their
## computer driver on the first frame of the battle loop once every visual
## the earlier commands started has finished, and the driver answers as soon
## as its think (on a worker thread) is done: there is no fixed pause
## between its commands, nor before it ends a phase it has nothing to do in.
## So the computer waits until every visual the previous action started has
## finished (the fight, the cast, the summon, its effects, the action and hurt
## clips, and the results still held for them), and for a think still running,
## but for no clock.
func _ai_may_act() -> bool:
	return (not _presentation_held() and not _cast_busy() and not _presenting() and _effect_cast.is_empty()
		and _hits_waiting.is_empty() and _battle_cues.is_empty() and not _action_clips_playing()
		and not ELPracticeAI.thinking(duel))

const ACTION_CLIPS := ["uattack", "uhit", "usummon", "uenchantment", "uinstant"]

## A figure still plays a clip an action started (its strike, an ability,
## the hurt flinch).
func _action_clips_playing() -> bool:
	for id: int in models:
		var model = models[id]
		if is_instance_valid(model) and model.visible and String(model.clip) in ACTION_CLIPS: return true
	return false

## A cast is still being shown, or casts wait for their turn.
func _cast_busy() -> bool:
	return presentation.cast_busy(elapsed)

## The corner menu control (and its hover tooltip) steps aside while a
## cast is being shown, so nothing of the HUD's hints covers a spell's
## full-screen effect; Esc still opens the menu.
func _step_corner_menu() -> void:
	if game_menu_button == null or menu_button == null: return
	var casting := not _effect_cast.is_empty() or _cast_busy()
	var shown := _game_menu_art and not casting
	if game_menu_button.visible != shown:
		game_menu_button.visible = shown
		if not shown: game_menu_button.modulate.a = 0.0
	var plain := not _game_menu_art and not casting
	if menu_button.visible != plain: menu_button.visible = plain

## Events the rules have settled but the screen has not shown yet.
func _presentation_held() -> bool:
	return _melee_busy() or not presentation.events.is_empty()

## The shown health and wounds lag the rules: as above, or a figure's hit
## still waits for the cue frame of the effect that deals it.
func _shown_held() -> bool:
	return _presentation_held() or not _hits_waiting.is_empty() or not _ending_waiting.is_empty() or _display_lagging()

## A presented change still waits for its hit or effect cue.
func _display_lagging() -> bool:
	return presentation.display_lagging()

## Stamp the rules' event before the rest of the action can change its values.
func _on_duel_event(data: Dictionary) -> void:
	if data.get("kind") == "island_vision" and allods and duel is ELAllodsDuel:
		allods.vision.call_deferred(duel, int(data.side))
	if data.get("kind") == "phase":
		# Clear input as the rules change phase. The queued phase notice may
		# play after the player has already picked a spell in the new phase.
		# Keep the selected figure for defence; _refresh drops figures that
		# left play. Attack orders still require a selection in this phase.
		selection = -1
		selection_power = 0
		exchange_target = -1
		ability_selection.clear()
		if not pending_power.is_empty():
			pending_power.clear()
			_hide_power_panel()
	if duel != null:
		data = data.duplicate()
		# A turn's start: what the last one did, remarked on when this shows.
		if data.get("kind") == "phase" and data.get("phase") == "attack": data.emote_note = ELDuelEmotes.note(duel) if _computer_speaks() else {}
		# A presentation cue (a combat power's effect, a camera request) shows
		# no values of its own: what the rules change around it shows with
		# the event that reports the change (a drain's heal after its effect).
		var kind := String(data.get("kind", ""))
		if _campaign_battle() == duel and strategic_session == null and kind in ["cast", "discard"]:
			var source := " from " + str(data.source_card) if data.has("source_card") else ""
			ELCrashReport.trace("battle %s: side %s, card %s%s, turn %d" % [kind, data.get("side", "?"), data.get("card", "?"), source, duel.turn_serial])
		# A creature the rules remove keeps its figure through its death:
		# its last shown record stays readable until the figure goes (#427).
		if kind in ["death", "exile", "unsummon"] and int(data.get("target", -1)) >= 2 and models.has(int(data.target)):
			var gone := int(data.target)
			var record: Dictionary = _last_stamp.get("creatures", {}).get(gone, presentation.snapshot.get("creatures", {}).get(gone, {})).duplicate()
			record.id = gone
			record.card = String(data.get("target_card", ""))
			record.owner = int(data.get("owner", record.get("owner", -1)))
			record.origin = int(data.get("original_owner", record.owner))
			_departed[gone] = record
		if not (kind.ends_with("_cue") or kind in ["combat_ability", "camera_cue", "combat_event", "attack_tax_effect"]):
			data.shown = presentation.stamp(duel, _ability_marks)
			_last_stamp = data.shown
		if kind == "strike" and is_instance_valid(melee): melee.stamp_strike(data)
		# Blast's OuterBlast shows only on a Pale target; note it before the
		# spell resolves, as its 3 damage can remove the creature.
		if kind == "cast" and profile.id == "el2" and data.get("card") == "OBLS": data.pale_target = duel.pale(int(data.get("target", -1)))
		# The Pale Hammer destroys a Pale creature but sends any other home.
		if kind == "cast" and profile.id == "el2" and data.get("card") == "OCLV": data.pale_target = duel.pale(int(data.get("target", -1)))
		# A life drain heals when its DrainLife effect reaches the hero.
		if data.get("kind") == "heal" and _drain_started: data.drain = true
		_drain_started = (data.get("kind") == "combat_ability" and data.get("key") == "Lifetap") or data.get("kind") == "bat_drain_cue" \
			or (_drain_started and not data.get("kind") in ["heal", "strike", "phase", "cast", "artifact", "ability"])
	if duel != null: _history_remember(data)
	# An ability may be shown after the rules have already removed its user
	# (a creature that dies of its own ability while an earlier action, such as
	# its summon, is still on screen): note who used it as it happens.
	if duel != null and data.get("kind") == "ability" and int(data.get("source", -1)) >= 2 and duel.creatures.has(int(data.source)):
		data = data.duplicate()
		data.user_card = String(duel.creatures[int(data.source)].card)
		data.owner_card = _ability_owner_card(int(data.source), String(data.get("ability", "")))
		if profile.id == "el2": data.notice_card = _ability_card_of(int(data.source), String(data.ability))
	_event(data)

func _on_combat_started() -> void:
	_on_duel_event({"kind": "combat_start", "attacking": duel.attacker})

func _on_attack_resolved(id: int, resting: bool) -> void:
	_on_duel_event({"kind": "attack_resolved", "id": id, "resting": resting})

func _on_turn_cleanup() -> void:
	_on_duel_event({"kind": "turn_cleanup"})

func _on_combat_finished() -> void:
	_on_duel_event({"kind": "combat_end"})

func _step_cast_queue() -> void:
	if presentation.drain_events(melee, _presenting, _event): _refresh()

## Seconds a cast's presentation holds the next one: the hero's gesture, and
## the card effect's hit or summon cue.
func _cast_seconds(data: Dictionary) -> float:
	var seconds := 0.0
	var side := int(data.get("side", -1))
	var card := String(data.get("card", ""))
	var hidden := bool(settings.values.get("hide_cast", false))
	if data.kind == "cast" and models.has(side) and not hidden:
		seconds = maxf(models[side].clip_seconds(_cast_clip(side, card)), 0.0)
	var release := _cast_release(side, card) if data.kind == "cast" else 0.0
	if data.kind == "artifact" and not hidden:
		var clip := _artifact_clip(side, card)
		if not clip.is_empty():
			seconds = maxf(models[side].clip_seconds(clip), 0.0)
			release = _gesture_release(models[side], clip)
	var cue := ELCombatEffects.summon_delay(profile, card) if duel.is_summon(card) else release + ELCombatEffects.hit_delay(profile, card)
	return clampf(maxf(seconds, cue + 0.3), 0.8, 6.0)

func _sync_shown() -> void:
	if duel != null: presentation.sync(duel, _ability_marks)

## Whether the screen shows the displayed state rather than the rules'.
func _display_active() -> bool:
	return not presentation.snapshot.is_empty() and _shown_held()

func _shown_phase() -> ELDuel.Phase:
	return presentation.snapshot.phase if _display_active() else duel.phase

func _shown_active_side() -> int:
	return int(presentation.snapshot.active) if _display_active() else duel.active_side()

func shown_hero(side: int) -> Dictionary:
	return presentation.snapshot.heroes[side] if _display_active() else duel.heroes[side]

func shown_creature(id: int) -> Dictionary:
	return presentation.snapshot.creatures.get(id, {}) if _display_active() else duel.creatures.get(id, {})

## The enchantments the shown board lists, in both games: a mark that each
## blow leaves on the hero (a snake's venom) joins the strip as that blow
## lands, not all of the combat's at once with the first one (#398).
func _shown_enchantments(id: int) -> Array:
	var record: Dictionary = shown_hero(id) if id < 2 else shown_creature(id)
	# A dying creature still shows what it wore (#427).
	if id >= 2 and record.is_empty(): record = _departed_creature(id)
	var worn: Array = record.get("enchantments", [])
	return _with_links(id, _listed(worn))

## The enchantments of `worn` that the enchantment strip shows: not those
## that register no strip entry in the original games (ELCatalog.UNLISTED:
## Fury, the Pouch of Dust, Pale Ripple, the marks creatures leave...).
## They still count for the rules, a mass dispel included; only the strip,
## its counter and the tooltips leave them out (player reports #337, #357).
## A water link is held by its caster's hero but drawn on the creature it
## names (see _with_links), so a hero's list leaves it out.
func _listed(worn: Array) -> Array:
	return worn.filter(func(e: Dictionary) -> bool: return not e.has("link") and not ELCatalog.unlisted(profile, String(e.card)))

## `worn` (creature `id`'s listed enchantments) with the water links that name
## it. Both originals keep a link in the caster's hero's list for the rules
## (a disenchanting strike on that hero breaks it, a mass dispel shows its
## removal there) but draw its icon on the linked creature, where a targeted
## dispel picks it (player report #383). Links join in cast order.
func _with_links(id: int, worn: Array) -> Array:
	if id < 2: return worn
	var result := worn
	var copied := false
	for side in 2:
		var hero: Dictionary = shown_hero(side)
		for e: Dictionary in hero.get("enchantments", []):
			if not e.has("link") or int(e.link) != id: continue
			if not copied:
				result = worn.duplicate()
				copied = true
			var at := result.size()
			for index in result.size():
				if int(result[index].id) > int(e.id):
					at = index
					break
			result.insert(at, e)
	return result

## The character holding enchantment `enchantment_id` for the rules when the
## strip of `subject` shows it: a water link shown on its creature belongs to
## the caster's hero.
func _enchantment_holder(subject: int, enchantment_id: int) -> int:
	if subject < 2: return subject
	var holder := duel.find_enchantment(enchantment_id)
	if holder in [0, 1] and int(duel._enchantment_by_id(holder, enchantment_id).get("link", -1)) == subject: return holder
	return subject

func _shown_resting(id: int, creature: Dictionary) -> bool:
	var resting := bool(creature.get("resting", false))
	var serial := int(presentation.snapshot.serial) if _display_active() else presentation.serial
	return melee.shown_resting(id, resting, serial) if is_instance_valid(melee) else resting

func shown_health(side: int) -> int:
	return int(shown_hero(side).health)

## A hero's ether as the screen shows it (see shown_health).
func shown_ether(side: int) -> int:
	return int(shown_hero(side).mana)

## A hero's ether channels as the screen shows them (see shown_health).
func shown_channels(side: int) -> int:
	return int(shown_hero(side).channels)

## A creature's damage as the screen shows it (see shown_health).
func shown_damage(id: int) -> int:
	return int(shown_creature(id).get("damage", 0))

## Whether a creature shows in pale aspect (the Colourless Plane): it fades
## when the event that sends it there is shown, not when the rules settle it.
func shown_plane(id: int) -> bool:
	return bool(shown_creature(id).get("plane", false))

## Notes that a presented event's values are on screen. Damage and deaths
## count when their hit is shown (_show_hit, `landed`); any other change waits
## for the cue of the cast, ability or drain effect that makes it. A stamp
## never shows ahead of an earlier one still waiting (_flush_display).
func _note_shown(data: Dictionary, landed := false) -> void:
	var stamp: Dictionary = data.get("shown", {})
	if stamp.is_empty(): return
	if not landed and data.get("kind") in ["damage", "death"]: return
	if not landed:
		var delay := _display_delay(data)
		if delay > 0.0 and is_inside_tree() and not _skipping_presentation:
			presentation.wait_for(int(stamp.serial))
			_schedule_battle_cue(delay, _release_display.bind(stamp))
			return
	presentation.present(stamp, _watched_enchantments)

## Seconds until a presented non-damage change shows: the cue of the cast or
## ability effect that makes it, or a life drain's arrival at its hero.
func _display_delay(data: Dictionary) -> float:
	if data.get("kind") in ["cast", "artifact", "ability", "summon", "strike", "phase", "combat_start", "attack_resolved", "turn_cleanup", "combat_end", "combat_event", "camera_cue"]: return 0.0
	var delay := _hit_delay(data)
	return delay

## Seconds the DrainLife effect takes to reach the healed hero: its hit cue,
## else its length (at most 2 s).
func _drain_seconds() -> float:
	return _effect_travel("DrainLife", 2.0)

func _release_display(stamp: Dictionary) -> void:
	presentation.release(stamp, _watched_enchantments)

func _watched_enchantments() -> Array[int]:
	return [selected_creature, _strip_subject()] if profile.id == "el2" else []

func _event(data: Dictionary) -> void:
	if presentation.hold_event(data, melee, _presenting): return
	if data.kind == "island_site":
		if not _effect_cast.is_empty():
			var sites: Array = _effect_cast.get_or_add("island_sites", [])
			if data.target not in sites: sites.append(data.target)
			if data.get("full", false): _effect_cast.get_or_add("island_full", []).append(data.target)
		return
	if own_attack_pending >= 0 and data.get("kind") in ["combat_start", "strike"] and not _melee_busy():
		_auto_attack_own(int(data.get("attacking", duel.attacker)), data.get("shown", {}).get("creatures", duel.creatures))
	# Blows and what follows them wait for the combat playback.
	if data.get("kind") == "combat_start": _note_shown(data)
	if is_instance_valid(melee) and melee.capture(data): return
	if data.get("kind") == "combat_start": return
	var result := _is_result(data)
	if not result: _note_shown(data)
	if data.has("shown") and is_instance_valid(notices):
		notices.show_turn(int(data.shown.active), int(data.shown.turn))
	_note_history(data)
	if data.has("emote_note"): _emote_turn(data.emote_note)
	if data.get("kind") in ["attack_resolved", "turn_cleanup", "combat_end"]: return
	_log_battle_outcome(data)
	if data.get("kind") in ELDuelPresentation.CAST_KINDS: presentation.cast_until = elapsed + _cast_seconds(data)
	if not _effect_cast.is_empty():
		if profile.id == "el1" and _effect_cast.card == "FRNT" and data.kind == "fury_result":
			_effect_cast.fury_attempts = int(data.get("attempts", 0))
			_effect_cast.fury_attacker = int(data.get("attacker", duel.attacker))
		if profile.id == "el2" and _effect_cast.card == "FRNT" and data.kind == "fury_result":
			_effect_cast.fury_deaths = int(data.get("deaths", 0))
			_effect_cast.fury_recipient = int(data.get("target", 1 - int(_effect_cast.side)))
		if data.kind == "forest_creature_cue" and _effect_cast.card in ["DNFR", "DRFR", "ANFR"]:
			_effect_cast.forest_targets.append(int(data.target))
		if profile.id in ["el1", "el2"] and _effect_cast.card == "FOGG" and data.kind == "fog_creature_cue":
			_effect_cast.fog_targets.append(int(data.target))
		if profile.id in ["el1", "el2"] and _effect_cast.card == "FRST":
			if data.kind == "firestorm_victim_cue":
				_effect_cast.firestorm_targets.append(int(data.target))
			elif data.kind == "firestorm_channel_cue":
				_effect_cast.firestorm_loss = int(data.get("amount", 0)) < 0 and int(data.get("side", -1)) == int(_effect_cast.side)
		if profile.id in ["el1", "el2"] and _effect_cast.card == "FRWA" and data.kind == "fire_wave_victim_cue":
			_effect_cast.fire_wave_targets.append(int(data.target))
		if profile.id in ["el1", "el2"] and _effect_cast.card == "LGST" and data.kind in ["lightning_storm_damage_cue", "lightning_storm_bless_cue"]:
			_effect_cast.lightning_sites.append({"target": int(data.target), "blessed": data.kind == "lightning_storm_bless_cue"})
		if profile.id in ["el1", "el2"] and _effect_cast.card == "WNFL" and data.kind == "winds_flame_victim_cue":
			_effect_cast.winds_flame_targets.append(int(data.target))
		if profile.id == "el2" and _effect_cast.card == "SNOV" and data.kind == "supernova_channel_cue":
			_effect_cast.supernova_loss = int(data.get("amount", 0)) == -1 and int(data.get("side", -1)) == int(_effect_cast.side)
		if profile.id == "el1" and _effect_cast.card == "SNOV" and data.kind == "supernova_global_cue":
			_effect_cast.supernova_global = int(data.get("side", -1)) == int(_effect_cast.side)
		if profile.id in ["el1", "el2"] and _effect_cast.card == "ANHL" and data.kind in ["annihilation_creature_cue", "annihilation_hero_cue"]:
			_effect_cast.annihilation_sites.append(int(data.target))
		if profile.id in ["el1", "el2"] and _effect_cast.card in ["CRHG", "RVHG"] and data.kind == "hunger_victim_cue":
			_effect_cast.hunger_sites.append(int(data.target))
		if _effect_cast.has("cleanse_holders") and data.kind == "disenchant" and not _effect_cast.cleanse_holders.has(int(data.target)):
			_effect_cast.cleanse_holders.append(int(data.target))
		# Both original Tap Life callbacks (EL1, EL2)
		# skip their life-line/rune cues if damage failed, e.g. Feedback.
		# The untagged caster heal occurs only after successful damage;
		# unrelated ability/revival heals carry a card or spec field.
		if profile.id in ["el1", "el2"] and _effect_cast.card == "TPLF" and data.kind == "heal" and int(data.get("target", -1)) == int(_effect_cast.side) and not data.has("card") and not data.has("spec"):
			_effect_cast.tap_life_landed = true
			# The original DrainLife sound belongs to a successful hit, not the
			# earlier cast event. Play when that hit's heal is confirmed.
			if profile.id in ["el1", "el2"] and models.has(int(_effect_cast.side)) and models.has(1 - int(_effect_cast.side)):
				battle_audio.spell("TPLF", models[int(_effect_cast.side)],
					models[1 - int(_effect_cast.side)])
		if _effect_cast.has("ripple_victims"):
			if data.kind == "damage" and not _effect_cast.ripple_victims.has(int(data.target)):
				_effect_cast.ripple_victims.append(int(data.target))
			# Its +1/+1 lands on the caster's creatures in the Ether; those in
			# the Colourless Plane (either side's) gain nothing.
			elif data.kind == "enchant" and String(data.get("card", "")) == "ORPL":
				_effect_cast.ripple_buffed = _ripple_recipients(data, int(_effect_cast.side))
		var touched := int(data.creature.id) if data.kind == "summon" else int(data.get("target", -1))
		# A spell-jammer that the spell springs from a trap arrives after it.
		if data.kind == "summon" and _trap_jammer(data.creature): touched = -1
		# A creature Water Link returns is not the spell's summon: the spell's
		# effects still play at the creature it struck, and the return waits
		# for that death in its own summon effect (#403).
		if data.kind == "summon" and int(data.get("after_death", -1)) >= 2: touched = -1
		if data.kind in ["summon", "damage", "heal", "enchant", "disenchant", "death", "plane"] and touched >= 0 and not _effect_cast.affected.has(touched):
			_effect_cast.affected.append(touched)
		# A later action in the same frame no longer waits for the cast's cue.
		if data.kind in ["strike", "phase", "ability", "combat_ability"]: _effect_cast.hit = 0.0
	if result:
		_hold_result(data)
		return
	_show_event(data)

## What the screen does for an event: its effects, clips, numbers, captions
## and sounds. A result (_is_result) comes here when its anchor is reached,
## together with the values it changes; anything else at once.
func _show_event(data: Dictionary) -> void:
	match data.kind:
		"script_notice": _script_notice(data)
		"discard":
			if data.get("source_card") == "BATT" and data.get("reason") == "death" and not _hot_seat() and _local_side(int(data.side)):
				_notice(_t("The dying Bat made you discard %s.") % duel.card_name(data.card))
		"army_changed":
			var id := int(data.target)
			var side := int(data.side)
			if models.has(id):
				_assign_creature_home(id, side)
				front_line.erase(id)
				front_faces.erase(id)
				melee.change_side(id, side)
		"summon":
			var c: Dictionary = data.creature
			_spawn_creature(c, int(data.get("after_death", -1)))
			# The second game's summoning hero finishes its gesture first, the
			# first game's reaches its gesture's mark; the creature then appears
			# in the card's effect at its own spot.
			if int(data.get("after_death", -1)) >= 2:
				_creature_arrival(c, 0.0, int(data.after_death))
			elif profile.id in ["el1", "el2"] and models.has(c.id) and not _effect_cast.is_empty() and String(_effect_cast.card) == String(c.card) and duel.is_summon(String(c.card)):
				models[c.id].visible = false
				models[c.id].set_meta("arriving", true)
				labels[c.id].hide()
			elif models.has(c.id) and _trap_jammer(c):
				# A spell-jammer trap answers the sorcery once the hero's gesture
				# and the spell's own effects are over, in its summon effect.
				if _effect_cast.is_empty(): _script_arrival(int(c.id), 0.0)
				else:
					models[c.id].visible = false
					models[c.id].set_meta("arriving", true)
					if labels.has(c.id): labels[c.id].hide()
					if not _effect_cast.has("trap_jammers"): _effect_cast.trap_jammers = []
					_effect_cast.trap_jammers.append(int(c.id))
			elif models.has(c.id) and String(_script_summon.get("card", "")) == String(c.card) and int(_script_summon.side) == int(c.owner):
				_script_summon = {}
				_script_arrival(int(c.id), 0.0)
			elif profile.id in ["el1", "el2"] and models.has(c.id):
				# Every creature enters in its own summon effect, whatever puts it
				# there: a jumper back from the graveyard (#488), a revival, a copy,
				# a brood. One an action makes waits for that action's effects.
				_script_arrival(int(c.id), maxf(_cast_remaining("release"), float(_ability_hit.get("all", 0.0))))
			var source_card := str(data.get("source_card", ""))
			if not source_card.is_empty() and source_card != String(c.card):
				_log(_t("%s puts %s into play during %s.") % [_side_name(c.owner), duel.card_name(c.card), duel.card_name(source_card)])
			else: _log(_t("%s summons %s.") % [_side_name(c.owner), duel.card_name(c.card)])
		"cast":
			var summon := duel.is_summon(data.card)
			var animation := _cast_clip(int(data.side), String(data.card))
			# Options "Hide casting animations" skips the hero's gesture and
			# the voice that goes with it; the spell's own sounds remain.
			if not bool(settings.values.get("hide_cast", false)):
				if not animation.is_empty(): models[data.side].play(animation)
				# The caster's voice starts with its gesture.
				battle_audio.unit(models[data.side], (animation if not animation.is_empty() else _cast_gesture(String(data.card))).trim_prefix("u"))
			# The spell's own sounds wait, like its effects, for the gesture's release.
			battle_audio.hold(_cast_release(int(data.side), String(data.card)))
			# Original EL1 Fury registers GreenDamage only after it counts at
			# least one attempted creature hit. Its sound follows that cue too.
			if summon:
				# The summon sound starts with the effect at the creature's slot.
				pass
			elif data.card == "FURY":
				# The aura's sound comes from its affected creatures at release.
				pass
			elif profile.id == "el1" and data.card == "FRNT":
				battle_audio.effect("GreenForceNature", models[data.side] if models.has(data.side) else null)
			elif profile.id == "el2" and data.card == "FRNT":
				# Original EL2 Draw is absent when Fury destroys no creature.
				# Queue its original audio alongside the conditional particle.
				battle_audio.effect("GreenForceNature", models[data.side] if models.has(data.side) else null)
			elif profile.id == "el1" and data.card == "ASLT":
				# Original Assault@ has one unconditional caster
				# PosSorcery; its other sounds belong to guarded army callbacks.
				battle_audio.effect("PosSorcery")
			elif profile.id in ["el1", "el2"] and data.card == "FLOD":
				# EL1 Flood@ and EL2 Flood@ register a single
				# caster NegEnchantment; guarded creature callbacks
				# EL1@ and EL2@ own their CantUntap sounds.
				battle_audio.effect("NegEnchantment")
			elif profile.id == "el1" and data.card == "ERBN":
				# EarthBondsEnchantment@ registers NegEnchantment
				# at its enchanted creature; @ separately registers
				# CantUntap for each creature of that holder's race.
				battle_audio.effect("NegEnchantment")
			elif profile.id == "el2" and data.card == "ERBN":
				# Original EL2 EarthBondsEnchantment attach@ queues
				# the chosen holder's NegEnchantment only; apply@
				# requests the separate creature CantUntap sounds per race match.
				battle_audio.effect("NegEnchantment")
			elif profile.id in ["el1", "el2"] and data.card == "SMOK":
				# Original SmokeEnchantment attach (EL1, EL2) registers one
				# caster NegEnchantment. Its separate guarded creature modifier
				# @ requests CantUntap only for applicable figures.
				battle_audio.effect("NegEnchantment")
			elif profile.id in ["el1", "el2"] and data.card == "CNAR":
				# Original CondensedAirEnchantment attach (EL1, EL2) requests
				# only caster NegEnchantment; the @ creature callback
				# supplies individual CantUntap sounds for eligible flyers.
				battle_audio.effect("NegEnchantment")
			elif profile.id in ["el1", "el2"] and data.card == "MDBL":
				# Both originals play their named FX/sound for each
				# hero whose post-shield hand-size damage is positive.
				pass
			elif profile.id in ["el1", "el2"] and data.card == "FOGG":
				# BlueFog is unconditional; the original CantAttack callback
				# supplies one creature-bound cue/sound for each live figure.
				battle_audio.effect("BlueFog")
			elif profile.id == "el2" and data.card == "ENLH" and int(data.get("enlightenment_count", -1)) == 0:
				# Original ENLH has no Discard/Draw sites if its hand is empty.
				# The hero's own casting-gesture sound still plays above.
				pass
			elif profile.id == "el2" and data.card == "ENFR":
				# The release presents both effects at each hero.
				pass
			elif profile.id in ["el1", "el2"] and data.card == "BRRL" and int(data.get("broken_reality_ether", 0)) <= 0:
				# Both original callbacks bypass LoseMana and BlackDamage
				# registrations for zero ether; the cast gesture still plays.
				pass
			elif profile.id in ["el1", "el2"] and data.card == "FRST":
				# Both originals register Firestorm FX/audio at conditional
				# wave/victim sites rather than an unconditional cast (X=0).
				# EL2 alone adds the caster channel-loss effect.
				pass
			elif profile.id in ["el1", "el2"] and data.card == "FRWA":
				# Both original Fire Waves play one caster Start wave and
				# separate victim-bound damage effects/audio, not a generic
				# sound on an empty opposing board.
				pass
			elif profile.id in ["el1", "el2"] and data.card == "LGST":
				# Both original Lightning Storms branch per living creature: damage
				# gets RedLightning, Storm Mastery rescue gets three positive
				# stat effects. Neither is an unconditional cast sound.
				pass
			elif profile.id in ["el1", "el2"] and data.card == "WNFL":
				# Both originals queue Fireball and FireballExpl for each
				# affected flying creature, never a generic caster sound.
				# X=0 and an empty eligible set have no named FX/audio.
				pass
			elif profile.id in ["el1", "el2"] and data.card == "SNOV":
				# Both originals skip RedSuperNova for X=0; EL2 alone
				# registers an additional LoseMana after channel payment.
				# Neither named sound belongs to the unconditional cast.
				pass
			elif profile.id in ["el1", "el2"] and data.card == "ANHL":
				# Both originals' per-creature/positive-opposing-hero registrations
				# supply the original FX sound, not a generic once-per-cast cue.
				pass
			elif profile.id in ["el1", "el2"] and data.card in ["CRHG", "RVHG"]:
				# Both originals queue one Hunger effect/sound per positive-power
				# victim, not one unconditional caster sound.
				pass
			elif profile.id in ["el1", "el2"] and data.card in ["DECN", "CLSN"]:
				# Disenchant sounds come with each holder's effect at release.
				pass
			elif profile.id == "el2" and data.card == "OBLS":
				# Blast's (OBLS) two effects are each conditional; their sounds
				# come with them at release.
				pass
			elif profile.id == "el2" and data.card in ["OCLV", "ORPL"]:
				# The Pale Hammer's death or recall and the Pale Ripple's hits
				# and gains each sound with their own effect at release.
				pass
			elif profile.id == "el2" and data.card in WARD_CARDS:
				for name: String in _ward_effects(String(data.card), int(data.get("target", -1))):
					battle_audio.effect(name)
			elif profile.id in ["el1", "el2"] and data.card == "GRUN":
				# Both original GreaterUnsummon callbacks queue BlueDeath/Draw
				# separately for EACH creature it actually returns, not once
				# unconditionally at the casting hero.
				pass
			elif profile.id in ["el1", "el2"] and data.card == "DPGS":
				# Original EL1 and EL2
				# separate caster cues from the creature callback's
				# creature-bound negative attack/rune cues on each affected
				# figure. No unconditional NegAttack sound at an empty board.
				pass
			elif profile.id in ["el1", "el2"] and data.card == "DRGS":
				# Both original Drowsy Gas versions have separate caster and per-creature FX
				# registrations; sound follows those sites, not the generic cast.
				pass
			elif profile.id in ["el1", "el2"] and data.card == "FRGS":
				# Both originals' Frenzy Gas have separate caster and creature
				# effect sites; the named audio follows those actual figure sites.
				pass
			elif profile.id in ["el1", "el2"] and data.card == "REPR":
				# Original Repair in both editions binds BlackDamage to the
				# opposing hero; the own-grave action target is not that source.
				battle_audio.spell(data.card, models.get(int(data.side)),
					models.get(1 - int(data.side)))
			elif data.card == "JRRG":
				# Both originals put BlackDamage at the opposing hero. The
				# untargeted revive action has no model for its audio source.
				battle_audio.spell(data.card, models.get(int(data.side)),
					models.get(1 - int(data.side)))
			elif profile.id in ["el1", "el2"] and data.card == "AMNS":
				# Both originals use two hero-bound Discard sounds. EL2 alone
				# adds caster Draw; a generic sound loses one Discard instance.
				battle_audio.amnesia(models.get(0), models.get(1), models.get(int(data.side)))
			elif data.card in ["PWTP", "LQRL"]:
				# Both transfers start DrainMana at the donor and finish at the caster.
				battle_audio.spell(data.card, models.get(int(data.side)),
					models.get(1 - int(data.side)))
			elif data.card == "INCR":
				# Its automatic target is the hero losing the channel.
				battle_audio.spell(data.card, models.get(int(data.side)),
					models.get(1 - int(data.side)))
			elif data.card == "CHNL":
				# EL2's gain sounds follow the successful trade's heal event.
				if profile.id == "el1":
					battle_audio.spell(data.card, models.get(int(data.side)),
						models.get(1 - int(data.side)))
				elif int(data.get("power", 0)) > 0:
					battle_audio.effect("LoseLife", models.get(int(data.side)))
			elif data.card in ["MNBR", "MNST"] and profile.id != "el2":
				battle_audio.shared_mana_gain(models.get(0), models.get(1))
			elif profile.id in ["el1", "el2"] and data.card == "TPLF":
				# Original Tap Life in both editions registers DrainLife/runes only
				# after positive damage. The cast event precedes the untagged
				# heal, whose event handler starts the genuine bound sound.
				pass
			else:
				battle_audio.spell(data.card, models.get(int(data.side)), models.get(int(data.get("target", -1))))
			# Particles start after the action resolves, when the figures it
			# touched (a summoned creature, the damaged ones) are known.
			_pend_cast_effects(data, false)
			if not data.get("script", false): _cast_notice(int(data.side), _worn_version(data))
			# First game: the local player's cast by spell class.
			if profile.id == "el1" and not demo and (data.side == 0 or mode_select.selected == 1 or _hot_seat()):
				var spell_class := str(profile.table("CombatSpells").get(data.card, {}).get("Class", ""))
				if ELFirstTutorial.CAST_EVENTS.has(spell_class): _first_tutorial_panel().fire(ELFirstTutorial.CAST_EVENTS[spell_class])
		"damage", "death":
			_show_hit(data)
		"exile":
			# Both original Exile effects (EL1@, EL2@)
			# bind BlackExile to their selected Target. Their shipped
			# Monsters Hit callback is frame 90 (30 fps): keep the original
			# creature model as the effect anchor until then, although the
			# creature has already left gameplay state. Both original
			# Disintegrations chain the creature's removal after their
			# RedFireStream from the caster (Start) to it (Finish): it stays
			# until the stream ends. Other exiles clean up just after the
			# deferred cast effects receive their target.
			var id := int(data.target)
			var delay := 0.0
			if profile.id in ["el1", "el2"] and _effect_cast.get("card", "") == "EXIL" and int(_effect_cast.get("target", -1)) == id:
				delay = float(_effect_cast.get("hit", 0.0))
			elif profile.id in ["el1", "el2"] and _effect_cast.get("card", "") == "DSIG" and int(_effect_cast.get("target", -1)) == id:
				delay = float(_effect_cast.get("release", 0.0)) + float(ELCombatEffects.fx_frames(profile, "RedFireStream")) / ELParticleFile.FPS
			elif duel is ELAllodsDuel and EffectTable.Islands.base(String(_effect_cast.get("card", ""))) == "IL06":
				# The Astral Rift's bolt is seen to strike before its victim goes.
				delay = _cast_remaining("hit") + 0.35
			elif profile is ELAllodsProfile and _hold_for_shot(data): return
			if delay > 0.0 and models.has(id) and is_inside_tree():
				_hits_waiting[id] = int(_hits_waiting.get(id, 0)) + 1
				_schedule_battle_cue(delay, _finish_exile.bind(id))
			else:
				call_deferred("_remove_model", id)
		"heal":
			if data.get("card") == "CHNL": _show_trade_heal(int(data.target), int(data.amount), data.get("trade", {}))
			else: _float_number(data.target, -int(data.amount))
			# Complicity's regeneration hook (EL1, EL2)
			# plays GainLife once at each healed holder's hero, with the
			# regeneration.
			if data.get("card") == "COPL" and profile.id in ["el1", "el2"] and models.has(int(data.target)):
				_show_complicity(int(data.target))
		"aura_cue", "war_banner_shift", "island_arrival", "island_buff":
			var arrival := int(data.get("arrival", -1))
			var waiting := _arrivals.filter(func(pending: Dictionary) -> bool: return arrival in pending.ids and float(pending.shown_at) < 0.0)
			if data.kind == "island_arrival" and EffectTable.Islands.shoots(data.card) and models.has(arrival) and models[arrival].get_meta("arriving", false):
				var place: Dictionary = waiting[0] if not waiting.is_empty() else _effect_cast
				if not place.is_empty() and not place.has("shot_results"): place.shot_results = []
			if not waiting.is_empty():
				waiting[0].buffs.append(data)
			elif _effect_cast.has("arrival_buffs") and models.has(arrival) and models[arrival].get_meta("arriving", false):
				_effect_cast.arrival_buffs.append(data)
			elif _effect_cast.has("fury_buffs") and data.get("card", "") == "FURY" and arrival < 0:
				_effect_cast.fury_buffs.append(data)
			else:
				_show_aura_cue(data)
		"bat_drain_cue":
			# Vampire Bat (EL1, EL2):
			# DrainLife runs from the opposing hero to the bats' own hero.
			var bat_side := int(data.side)
			if models.has(bat_side) and models.has(1 - bat_side):
				battle_audio.effect("DrainLife")
				if is_instance_valid(effects) and not _skip_drain():
					effects.play("DrainLife", {"Start": [models[1 - bat_side]], "Finish": [models[bat_side]]})
		"spwb_gain_life_cue":
			# Both originals' Spiritual Web graveyard callback
			# queues one GainLife particle and authored sound at the owning
			# hero per active copy, not at the dead creature or its controller
			# (the first game's too, #423).
			if profile.id in ["el1", "el2"] and models.has(int(data.side)):
				battle_audio.effect("GainLife")
				_figure_effect("GainLife", int(data.side))
		"wtlk_el1_gain_life_cue":
			# EL1 Water Link left-play – registers a
			# Target/GainLife at each link owner before possible reanimation,
			# not at the departing creature, its controller or grave origin.
			if profile.id == "el1" and models.has(int(data.side)):
				battle_audio.effect("GainLife")
				_figure_effect("GainLife", int(data.side))
		"wtlk_el2_gain_life_cue":
			# EL2 Water Link - independently registers
			# original Target/GainLife on each owning hero on death to grave,
			# regardless of the later optional return of the creature.
			if profile.id == "el2" and models.has(int(data.side)):
				battle_audio.effect("GainLife")
				_figure_effect("GainLife", int(data.side))
		"baso_death_draw_cue":
			# EL1 BASO left-play registers Target/Draw at the
			# departing creature's current controller, not the BASO caster,
			# enchantment holder, original owner or dead model.
			if profile.id == "el1" and models.has(int(data.side)):
				battle_audio.effect("Draw")
				_figure_effect("Draw", int(data.side))
		"baso_el2_death_draw_cue":
			# Original EL2 BASO slot6 queues its own Target/Draw
			# on the departing creature's current controller, after the
			# unchanged per-copy card draw. EL1 has a separate original slot.
			if profile.id == "el2" and models.has(int(data.side)):
				battle_audio.effect("Draw")
				_figure_effect("Draw", int(data.side))
		"disturbance":
			# EL1's turn entry plays RedLightning at the damaged hero only when
			# the ether disturbance is positive (before hero damage);
			# EL2 binds it the same way.
			if _notice_icons() and is_instance_valid(notices): notices.add_disturbance(int(data.side))
			if profile.id in ["el1", "el2"] and int(data.amount) > 0 and models.has(int(data.side)):
				battle_audio.effect("RedLightning")
				_figure_effect("RedLightning", int(data.side))
			_log("Ether disturbance deals %d damage to %s." % [data.amount, _side_name(data.side)])
		"mind_blast_cue":
			# EL1 - and EL2 -
			# visit hero 0 then 1. Each successful
			# positive hit gets its own original Target effect and sound;
			# the generic caster-bound spell playback is suppressed below.
			if profile.id in ["el1", "el2"] and models.has(int(data.target)):
				battle_audio.effect("BlueMindBlast", models[int(data.target)])
				_figure_effect("BlueMindBlast", int(data.target))
		"turn_stasis":
			# Start-of-turn global Stasis marker (EL1 -, EL2).
			if profile.id in ["el1", "el2"] and models.has(int(data.side)):
				battle_audio.effect("BlueStasis", models[int(data.side)])
				_figure_effect("BlueStasis", int(data.side))
				_stasis_until = elapsed + minf(float(ELCombatEffects.fx_frames(profile, "BlueStasis")) / ELParticleFile.FPS, 2.5)
		"turn_pos_rune":
			# Positive player-modifier indicator (EL1 -, EL2).
			if profile.id in ["el1", "el2"] and models.has(int(data.side)):
				battle_audio.effect("PosRune")
				_figure_effect("PosRune", int(data.side))
		"turn_neg_rune":
			# Negative player-modifier indicator (EL1 -, EL2).
			if profile.id in ["el1", "el2"] and models.has(int(data.side)):
				battle_audio.effect("NegRune")
				_figure_effect("NegRune", int(data.side))
		"turn_creature_pos_rune", "turn_creature_neg_rune":
			# Per-creature modifier rune indicators (EL1 -, EL2).
			if profile.id in ["el1", "el2"] and models.has(int(data.target)):
				var name := "PosRune" if data.kind == "turn_creature_pos_rune" else "NegRune"
				battle_audio.effect(name)
				_figure_effect(name, int(data.target))
		"attack_tax_effect":
			# The attack assignment's nonzero mana tax, at the attacker
			# (EL1, EL2).
			var taxed := int(data.get("target", data.side))
			if profile.id in ["el1", "el2"] and models.has(taxed):
				battle_audio.effect("LoseMana")
				_figure_effect("LoseMana", taxed)
		"walking_horror_hit":
			if profile.id in ["el1", "el2"] and models.has(int(data.target)):
				battle_audio.effect("BlackDamage")
				_figure_effect("BlackDamage", int(data.target))
		"bless_expire":
			# EL1 - and EL2 detach effects
			# target the creature losing WandOfBless's temporary +4/+4;
			# Bless and Combine's turn-end removal plays the same three.
			if profile.id in ["el1", "el2"] and models.has(int(data.target)):
				for name: String in ["NegAttack", "NegDefence", "NegRune"]:
					battle_audio.effect(name)
					_figure_effect(name, int(data.target))
		"devour_gain_cue":
			# The devourer's prey died: its hero's gain shows at that hero.
			var gain_side := int(data.side)
			if profile.id == "el2" and DEVOUR_GAINS.has(String(data.card)) and models.has(gain_side):
				var gain_effect := String(DEVOUR_GAINS[String(data.card)])
				battle_audio.effect(gain_effect)
				_figure_effect(gain_effect, gain_side)
		"devour_growth":
			# EL2 Devourer1/2Enchantment attach binds
			# Target to the Devourer that killed its prey.
			if models.has(int(data.target)):
				for name: String in ["PosAttack", "PosDefence", "PosRune"]:
					battle_audio.effect(name)
					_figure_effect(name, int(data.target))
		"lightning_storm_bless_expire":
			# EL1@ and EL2@ both queue three negative
			# Target effects at the former +3/+3 recipient.
			if profile.id in ["el1", "el2"] and models.has(int(data.target)):
				for name: String in ["NegAttack", "NegDefence", "NegRune"]:
					battle_audio.effect(name)
					_figure_effect(name, int(data.target))
		"twisted_decay", "overload_decay":
			# Both originals' Twisted Enhancement (EL1, EL2)
			# and Overload (EL1, EL2) end-of-turn callbacks
			# play three Target-bound cues on the decaying creature.
			if profile.id in ["el1", "el2"] and models.has(int(data.target)):
				for name: String in ["NegAttack", "NegDefence", "NegRune"]:
					battle_audio.effect(name)
					_figure_effect(name, int(data.target))
		"alpha_strike_death":
			# AlphaStrikeEnchantment removal (EL1, EL2) ends
			# with BlackDeath at its holder, before the ordinary death
			# animation/removal.
			if profile.id in ["el1", "el2"] and models.has(int(data.target)):
				battle_audio.effect("BlackDeath")
				_figure_effect("BlackDeath", int(data.target))
		"quick_fix_return":
			# QuickFixEnchantment leave-play callback (EL1, EL2
			# ): card returns to the enchantment caster and Draw plays
			# at Target.
			if profile.id in ["el1", "el2"] and models.has(int(data.side)):
				battle_audio.effect("Draw")
				_figure_effect("Draw", int(data.side))
		"delusion_return":
			# EL2 DelusionEnchantment leave-play callback:
			# each returned Delusion draws an original particle/audio cue at
			# its caster even if another player controlled its creature.
			if profile.id == "el2" and models.has(int(data.side)):
				battle_audio.effect("Draw")
				_figure_effect("Draw", int(data.side))
		"mana_vortex_cue":
			# The original MNTX creature-spell callback (both games)
			# emits Target/GainMana on the enchanted hero, not the summoner.
			if profile.id in ["el1", "el2"] and models.has(int(data.side)):
				battle_audio.effect("GainMana")
				_figure_effect("GainMana", int(data.side))
		"sacr_mana_gain_cue":
			# EL1 SACR activated-ability original registers
			# GainMana on its casting hero after sacrifice and ether change.
			if profile.id == "el1" and models.has(int(data.side)):
				battle_audio.effect("GainMana")
				_figure_effect("GainMana", int(data.side))
		"sptr_upkeep_cue":
			# Thirsty Creatures shows LoseMana (effect and sound) at the
			# paying hero each turn start in both originals, not its caster.
			if profile.id in ["el1", "el2"] and models.has(int(data.side)):
				battle_audio.effect("LoseMana")
				_figure_effect("LoseMana", int(data.side))
		"eten_return_draw_cue":
			# EL1 Eternal Enchantment: successful
			# dispel return queues Target/Draw at the enchantment's caster.
			if profile.id == "el1" and models.has(int(data.side)):
				battle_audio.effect("Draw")
				_figure_effect("Draw", int(data.side))
		"script_cast":
			# Battle scripts cast silently and for free; name the spell so the effect reads.
			var inscribed := _inscribed_casts.find_custom(func(cast: Dictionary) -> bool: return cast.card == data.card and cast.side == int(data.side))
			if inscribed >= 0:
				_inscribed_casts.remove_at(inscribed)
				_show_inscribed_cast(data)
			else: _float_text(data.side, duel.card_name(data.card), Color("c9a6ff"), true)
			_script_summon = {"card": String(data.card), "side": int(data.side)} if duel.is_summon(String(data.card)) else {}
			_log("A battlefield power casts %s for %s." % [duel.card_name(data.card), _side_name(data.side)])
		"boon":
			_show_inscription(data)
			_log("The inscription of %s works for %s." % [duel.card_name(data.card), _side_name(data.side)])
		"script_card":
			_log("A battlefield power gives %s to %s." % [duel.card_name(data.card), _side_name(data.side)])
		"script_unsupported":
			_log("Scripted spell %s is not supported yet and has no effect." % duel.card_name(data.card))
		"channels":
			_log("%s %s %d ether channels." % [_side_name(data.side), "gains" if data.amount > 0 else "loses", absi(data.amount)])
		"ether":
			_log("%s %s %d ether." % [_side_name(data.side), "gains" if data.amount > 0 else "loses", absi(data.amount)])
		"upkeep":
			_log("%s pays %d ether for %s." % [_side_name(data.side), data.amount, duel.card_name(data.card)])
		"trigger":
			# Both original SFGS end-turn callbacks bind BlackDamage at each
			# affected victim. Other trigger sounds remain unbound.
			if profile.id in ["el1", "el2"] and String(data.card) == "SFGS":
				battle_audio.trigger(data.card, models.get(int(data.target)))
			elif profile.id == "el2" and String(data.card) == "PLWP":
				battle_audio.effect("PlaneWarp")
			else:
				battle_audio.trigger(data.card)
			if is_instance_valid(effects) and models.has(data.target):
				var owner := int(data.target) if int(data.target) < 2 else int(duel.entity(data.target).get("owner", 0))
				if profile.id == "el2" and String(data.card) == "PLWP":
					# The warp links a second event to PlaneWarp's end
					# (link mode 1) and hangs OutplaneSpellDeath and the kill on
					# it: the burst and its sound come when the skull arrives,
					# with the death, not when it sets off.
					var delay := ELCombatEffects.effect_hit_delay(profile, "PlaneWarp")
					var victim: ELModel = models[data.target]
					if models.has(int(data.get("source", -1))):
						effects.play("PlaneWarp", {"Start": [models[int(data.source)]], "Finish": [victim], "Target": [victim]})
					var burst := func() -> void:
						battle_audio.effect("OutplaneSpellDeath")
						if is_instance_valid(effects) and is_instance_valid(victim): effects.play("OutplaneSpellDeath", {"Finish": [victim], "Target": [victim]})
					if delay > 0.0 and is_inside_tree() and not _skipping_presentation: _schedule_battle_cue(delay, burst)
					else: burst.call()
				elif data.has("source") and models.has(int(data.source)):
					# A drawn-from figure (Mechozaurus drain): Start there, Finish at the target.
					effects.trigger(data.card, {"Start": [models[int(data.source)]], "Finish": [models[data.target]], "Target": [models[data.target]]})
				else:
					effects.trigger(data.card, {"Target": [models[data.target]], "Start": [models.get(1 - owner)]})
			if data.amount == 0:
				_log(_t("%s triggers on %s.") % [duel.card_name(data.card), _log_target(data)])
		"skill":
			var skill := ELHeroSkills.definition(profile, data.skill, int(duel.heroes[data.side].skills[data.skill]))
			_log("%s draws an extra spell with %s." % [_side_name(data.side), profile.text(str(skill.get("Name", data.skill)))])
		"enchant":
			_float_text(data.target, "%+d / %+d" % [data.power, data.toughness] if data.power != 0 or data.toughness != 0 else duel.card_name(data.card), Color("91dcc2"), true)
			# EL1 CombineEnchantment@ and EL2@ each
			# queue four original Target effects on the surviving combined
			# creature, not on the hero receiving the initial CMBN card.
			if profile.id in ["el1", "el2"] and String(data.card) == "CMBN" and int(data.target) >= 2 and models.has(int(data.target)):
				for name: String in ["PosAttack", "PosDefence", "Trample", "PosRune"]:
					battle_audio.effect(name)
					_figure_effect(name, int(data.target))
			# Both originals' Grass Snake and Lake Snake enchantments queue three
			# Target effects as they attach: the snake's +1/+1 on a hit on the
			# hero, the struck creature's -1/-1 (player report #241).
			elif profile.id in ["el1", "el2"] and String(data.card) in ["GRSN", "LASN"] and models.has(int(data.target)):
				var cues: Array = ["PosAttack", "PosDefence", "PosRune"] if String(data.card) == "GRSN" else ["NegAttack", "NegDefence", "NegRune"]
				for name: String in cues:
					battle_audio.effect(name)
					_figure_effect(name, int(data.target))
		"unsummon":
			# EL1 Unsummon@, LesserUnsummon@ and
			# EL2 Unsummon@, LesserUnsummon@ bind BlueDeath to the departing
			# creature and Draw to its owner. The model stays until the queued
			# cast effects start at the hero's release frame.
			var creature_id := int(data.target)
			# The Pale Hammer's recall of an ordinary creature shows the same way.
			var unsummon_fx: bool = (profile.id in ["el1", "el2"] and _effect_cast.get("card", "") in ["UNSM", "LSUS"]) \
				or (profile.id == "el2" and _effect_cast.get("card", "") == "OCLV")
			if profile.id in ["el1", "el2"] and _effect_cast.get("card", "") == "GRUN":
				# The original mass callback queues each creature's own BlueDeath
				# and its ORIGINAL owner's Draw before removing the model.
				# The event's owner may instead be a temporary controller.
				var original_owners: Dictionary = _effect_cast.get("grun_original_owners", {})
				_effect_cast.grun_sites.append({"creature": creature_id,
					"owner": int(original_owners.get(creature_id, data.get("owner", -1)))})
			elif unsummon_fx and int(_effect_cast.get("target", -1)) == creature_id:
				# The Hammer hands the card to the creature's original owner.
				var receiver: Variant = data.get("original_owner", data.get("owner", -1)) if _effect_cast.card == "OCLV" else data.get("owner", -1)
				_effect_cast.return_owner = int(receiver)
			else:
				_remove_model(creature_id)
			if models.has(creature_id): models[creature_id].set_meta("returning", true)
		"plane":
			_log("%s %s the Colourless Plane." % [duel.card_name(duel.entity(data.target).get("card", "")), "enters" if data.enter else "leaves"])
			# The change shows when the effect making it reaches the figure,
			# with its fade.
			_show_plane_change(data)
		"spec":
			var side := int(data.side)
			var name := _spec_name(data.spec)
			# A specialisation set off by a hit still on its way (Rat
			# Immortality on a bolt's victim) shows when that hit lands.
			_show_spec_cue(side, name)
			if _notice_icons(): _specialisation_notice(side, String(data.spec))
			# The play history column lists the specialisation with its icon:
			# no line of text over the battle as well (it still goes to the log).
			if is_instance_valid(battle_history) and battle_history.visible: _log(_format_text("T_SPEC_WORKED", [name, _hero_name(side)]))
			else: _announce("T_SPEC_WORKED", [name, _hero_name(side)], side)
		"global_spell":
			var spell := profile.text(str(profile.table("GlobalSpells").get(data.spell, {}).get("Name", data.spell)))
			_float_text(data.side, spell, Color("9fc4ff"), true)
			_log("Global spell %s of %s takes effect." % [spell, _side_name(data.side)])
		"dissipate":
			_log("%s dissipates instead of dying." % duel.card_name(duel.entity(data.target).get("card", "")))
		"lifeguard":
			battle_audio.effect("LifeguardAbility")
			_figure_effect("LifeguardAbility", data.target)
			_float_text(data.target, "Protected", Color("91dcc2"), true)
		"regenerate":
			# The regeneration follows the hit that brought it on.
			_show_regeneration(int(data.target), regeneration_effect(data))
			if profile.id == "el1" and front_line.has(int(data.target)) and not _melee_busy() \
					and (presentation.snapshot.attacks if _display_active() else duel.attacks).has(int(data.target)):
				regenerated_home[int(data.target)] = true
		"disenchant":
			_float_text(data.target, "Disenchanted", Color("91dcc2"), true)
		"artifact":
			_announce("T_USE_ARTIFACT", [_hero_name(data.side), str(data.get("title", duel.card_name(data.card)))], int(data.side))
			if profile.id == "el2" and is_instance_valid(notices): _artifact_notice(data)
			# Using an artifact (#322): the hero plays the gesture of its
			# spell's kind with its voice, as for a cast, and the artifact's
			# effects (its spell's cast visual) and their sounds start at the
			# gesture's release; a summoning one's arrival waits for the gesture.
			var gesture := _artifact_gesture(int(data.side), String(data.card))
			battle_audio.hold(0.0 if duel.is_summon(String(data.card)) else gesture)
			# Both originals register WRBN hero PosEnchantment once; original
			# per-creature PosAttack/PosDefence effects and WAV belong to each
			# positive-kin non-exempt target, not the general spell sound list.
			if profile.id in ["el1", "el2"] and data.card == "WRBN":
				battle_audio.effect("PosEnchantment")
			elif data.card in ["MNBR", "MNST"] and profile.id != "el2":
				battle_audio.shared_mana_gain(models.get(0), models.get(1))
			elif data.card in ["PWTP", "LQRL", "JRRG", "INCR"]:
				battle_audio.spell(data.card, models.get(int(data.side)), models.get(1 - int(data.side)))
			elif data.card != "FURY" and not duel.is_summon(data.card):
				battle_audio.spell(data.card)
			_pend_cast_effects(data, true, gesture)
		"ability":
			# A hero's ability comes from an enchantment on it (T_USE_ENCHANTMENT);
			# a creature's is its own (T_USE_ABILITY).
			var source := int(data.get("source", data.side))
			var told := ""
			if source < 2: told = _format_text("T_USE_ENCHANTMENT", [_hero_name(source), String(data.get("name", String(data.ability).capitalize()))])
			else: told = _format_text("T_USE_ABILITY", [duel.card_name(String(data.get("user_card", duel.entity(source).get("card", ""))))])
			# First game with cast icons: an ability shows as its icon in the
			# cast list, either side's (player report #124).
			if profile.id == "el1" and bool(settings.values.get("cast_icons", true)) and is_instance_valid(notices) and not String(data.ability).begins_with("artifact:"):
				_log(told)
				var card := _ability_card_of(source, String(data.ability))
				# A creature gone with its ability (a sacrifice) still names its card.
				if card.is_empty() and source >= 2: card = String(data.get("user_card", ""))
				var texture := _ability_icon(card)
				if texture != null: notices.add_icon(texture, card, int(data.side))
			elif source < 2:
				_announce("T_USE_ENCHANTMENT", [_hero_name(source), String(data.get("name", String(data.ability).capitalize()))], int(data.side))
			else: _announce("T_USE_ABILITY", [duel.card_name(String(data.get("user_card", duel.entity(source).get("card", ""))))], int(data.side))
			if profile.id == "el2" and is_instance_valid(notices): _second_ability_notice(data, source)
			# Both originals' hero ability command (both games)
			# queues the hero's PlayAnimation 7, its instant gesture, ahead of
			# the ability's own effects (Healing's GainLife, Fireball...).
			var release := 0.0
			if source < 2 and models.has(source) and not String(data.ability).begins_with("artifact:") and not bool(settings.values.get("hide_cast", false)):
				var hero: ELModel = models[source]
				if hero.has_clip("uinstant") and hero.play("uinstant"):
					battle_audio.unit(hero, "instant")
					presentation.cast_until = maxf(presentation.cast_until, elapsed + clampf(hero.clip_seconds("uinstant"), 0.0, 4.0))
					release = _gesture_release(hero, "uinstant")
			# As a cast's: the ability's effects and their sounds start at the
			# gesture's release frame, and what they do to a figure (a plane
			# change, a hit) waits for the effect to reach it (_hit_delay).
			# Started at once, they ran under the hero's voice and changed the
			# figures before the effect got there (#310).
			# A creature's ability starts its action clip. In both originals
			# every effect and result of the ability hangs on that clip's key
			# frame (a few on its end), and a result its effect carries waits
			# for that effect's own hit marker after it (#339, #365). The
			# effects are worked out from the rules now and start then.
			var start := release
			if source >= 2 and _start_ability_action(data, source): start = _ability_start(data, source)
			_time_ability(data, source, start)
			_visual_delay = start if start > 0.0 and is_inside_tree() and not _skipping_presentation else 0.0
			_ability_effects(data)
			_visual_delay = 0.0
			_hold_drained_enchantment(data, source, start)
			_auto_ability(data)
			# The next action waits for the creature's own action clip.
			var user := int(data.get("source", -1))
			if user >= 2 and models.has(user) and models[user].clip.begins_with("u") and models[user].clip != "usummon":
				presentation.cast_until = maxf(presentation.cast_until, elapsed + clampf(models[user].clip_seconds(models[user].clip), 0.0, 4.0))
		"trigger_cue":
			# A trigger's original effect without damage (Outer Cripple's draw).
			battle_audio.trigger(data.card)
			if is_instance_valid(effects) and models.has(int(data.target)):
				effects.trigger(data.card, {"Target": [models[int(data.target)]]})
		"camera_cue":
			_auto_cue(data)
		"combat_ability":
			_combat_ability(data)
		"redirect":
			# The hero's damage leaves it for each creature that takes it instead.
			battle_audio.effect(EffectTable.REDIRECT)
			var shields: Array = []
			for id: int in data.get("creatures", []):
				if models.has(id): shields.append(models[id])
			if is_instance_valid(effects) and models.has(data.target) and not shields.is_empty():
				effects.play(EffectTable.REDIRECT, {"Start": [models[data.target]], "Finish": shields})

		"feedback":
			battle_audio.effect(EffectTable.FEEDBACK)
			_figure_effect(EffectTable.FEEDBACK, int(data.target))

		"chain_mirror":
			# Original EL2 Ethereal Chain creates RedDamage at the *receiving*
			# hero, before the reflected hit. Game-state damage is unchanged.
			if profile.id == "el2" and models.has(int(data.target)):
				battle_audio.effect("RedDamage")
				_figure_effect("RedDamage", int(data.target))
		"barrier":
			battle_audio.effect(EffectTable.BARRIER)
			_figure_effect(EffectTable.BARRIER, int(data.target))
		"stoneskin":
			battle_audio.effect(EffectTable.STONESKIN)
			_figure_effect(EffectTable.STONESKIN, int(data.target))
		"strike":
			# The combat playback presents held blows itself.
			if is_instance_valid(melee): return
			if not fight_shot and models.has(data.from) and models.has(data.to): _auto_fight(int(data.from), int(data.to))
			if models.has(data.from) and models.has(data.to):
				var model: ELModel = models[data.from]
				battle_audio.unit(model, "attack")
				battle_audio.hit(model, models[data.to])
				model.play("uattack")
				var start: Vector3 = homes[data.from]
				var destination: Vector3 = models[data.to].position
				var tween := model.create_tween()
				tween.tween_property(model, "position", start.lerp(destination, 0.6), 0.26)
				tween.tween_property(model, "position", start, 0.36)
		"phase":
			fight_shot = false
			_phase_notice(int(data.side), String(data.phase) == "attack", int(data.round))
			if profile.id == "el2" and not bool(settings.values.get("combat_phases", true)):
				ai_clock = maxf(ai_clock, 0.85)
		"victory", "duel_draw":
			# A loser whose deciding hit still waits for its effect's cue frame
			# falls when that hit lands (_late_hit).
			if _ending_hits_waiting(data): _ending_waiting = data
			else: _show_ending(data)

## The duel's result: the loser falls (both heroes in a draw) and the
## ending begins.
func _show_ending(data: Dictionary) -> void:
	if data.kind == "victory":
		_bleed(1 - data.side)
		# Both editions' defeated heroes have original udeath and their
		# own SndDir/death.wav. A lethal hero emits a result event, not
		# creature death, so _show_hit does not start this figure sound.
		if profile.id in ["el1", "el2"]: battle_audio.unit(models[1 - int(data.side)], "death")
		models[1 - data.side].play("udeath")
		_hero_death_effect(1 - int(data.side))
		# The winner's clip, camera and fanfare follow once the death
		# clip ends (_step_ending).
		_begin_ending(int(data.side))
		if combat_tutorial != null: _tutorial_result()
		else: _hint("%s wins. Start a new duel or change game profile." % _side_name(data.side))
		_log("%s wins the duel." % _side_name(data.side))
		return
	for side in 2:
		_bleed(side)
		# Each edition's fallen figure has its own original death sound;
		# a mutual lethal result does not emit creature death events.
		if profile.id in ["el1", "el2"]: battle_audio.unit(models[side], "death")
		models[side].play("udeath")
		_hero_death_effect(side)
	_begin_ending(-1)
	selection = -1
	selection_power = 0
	_hint("Both heroes have fallen. The duel is a draw.")
	_log("The duel ends in a draw.")

## A specialisation's cue and name over its hero (both originals bind the
## Specialisation cue to the activating hero).
func _show_spec_cue(side: int, name: String) -> void:
	if models.has(side):
		_figure_effect("Specialisation", side)
		battle_audio.effect("Specialisation")
	_float_text(side, name, Color("e8c66a"), true)

## The effect a regeneration shows with (#354): a combat blow's is RegenEffect,
## any other damage's the Regeneration effect, as both originals play them.
## An edition without that effect keeps RegenEffect.
func regeneration_effect(data: Dictionary) -> String:
	var name := String(data.get("effect", "RegenEffect"))
	if name != "RegenEffect" and is_instance_valid(effects) and effects.definition(name).is_empty(): return "RegenEffect"
	return name

func _show_regeneration(id: int, effect := "RegenEffect") -> void:
	if not models.has(id): return
	battle_audio.effect(effect)
	_figure_effect(effect, id)
	_float_text(id, "Regeneration", Color("91dcc2"), true)

func _show_complicity(side: int) -> void:
	if not models.has(side): return
	battle_audio.effect("GainLife")
	_figure_effect("GainLife", side)

## Only a campaign's main hero has the lord's ether burst. Other heroes and
## neutral creatures keep their death animation without a summoning effect.
func hero_death_effect_name(side: int) -> String:
	if profile == null or profile.id != "el2" or duel == null or side < 0 or side > 1: return ""
	if not _local_side(side): return ""
	if duel.heroes[side].get("kind", "hero") != "hero": return ""
	if bool(duel.setup.get("adventure", false)):
		var players: Array = duel.setup.get("players", [])
		var was_main := str(duel.heroes[side].get("shape", "")).contains("MainHero")
		if players.size() != 2 or not bool(players[side].get("main_hero", was_main)): return ""
	var name := "%sLordDeath" % String(duel.heroes[side].get("faction", "")).capitalize()
	return name if is_instance_valid(effects) and not effects.definition(name).is_empty() else ""

func _hero_death_effect(side: int) -> void:
	var name := hero_death_effect_name(side)
	if name.is_empty() or not models.has(side): return
	battle_audio.effect(name, models[side])
	_figure_effect(name, side)

## The original phase notices (EL1, EL2): the local side's
## attack shows the attack banner and announces the turn number; its defence
## shows the defence banner; the opponent's phases show «ХОД ПРОТИВНИКА» once
## until the local side attacks or defends again. Option CombatPhases gates
## the banners, and each banner sounds as it settles.
func _phase_notice(side: int, attack: bool, round_number: int) -> void:
	var local := _local_side(side)
	var band := -1
	if local:
		band = 0 if attack else 1
		_enemy_banner_shown = false
		if attack:
			_announce("T_TURN_NUMBER", [round_number], -1)
	elif not _enemy_banner_shown:
		band = 2
		_enemy_banner_shown = true
	if band >= 0 and bool(settings.values.get("combat_phases", true)) and is_instance_valid(notices): notices.show_banner(band)

## Whether `side` is played at this screen (both sides in a local two-player battle).
## The side whose race colour the ground rings take: the local player's (the
## one taking the turn when both sides are local).
func _ring_side() -> int:
	var active := duel.active_side()
	return active if _local_side(active) or not _local_side(1 - active) else 1 - active

func _local_side(side: int) -> bool:
	if _strategic_battle(): return side == strategic_session.relay.local_side
	if network_duel != null and network_duel.live: return side == network_duel.local_side
	if replay_player != null and replay_player.duel == duel: return side == replay_player.local_side()
	var local := game_console.player_side(duel) if game_console != null else _battle_player_side(duel)
	return side == local or _hot_seat() or (mode_select != null and mode_select.selected == 1 and combat_tutorial == null)

## Both heroes' casts go into the text log and the icon list. The first
## game uses on-screen text instead when "cast_icons" is off. `card` may be the
## version its runes made: it is named with them.
func _cast_notice(side: int, card: String) -> void:
	if profile.id == "el2" or (profile.id == "el1" and bool(settings.values.get("cast_icons", true))):
		_log(_format_text("T_CASTING", [_hero_name(side), duel.card_name(card)]))
		if is_instance_valid(notices) and (profile.id == "el1" or _rival_notice(side)): notices.add_icon(profile.card_icon(card), card, side)
		return
	_announce("T_CASTING", [_hero_name(side), duel.card_name(card)], side)

## Whether the battle shows the top-left notice icons: always in the second
## game, with the "cast_icons" setting in the first. Both clear the list when
## a new side acts or a turn starts (#227, first game #257).
func _notice_icons() -> bool:
	return profile.id == "el2" or (profile.id == "el1" and bool(settings.values.get("cast_icons", true)))

func _specialisation_notice(side: int, code: String) -> void:
	if not is_instance_valid(notices): return
	notices.add_specialisation(side, _spec_text(code, "Desc", _spec_name(code)))

## The specialisation's icon, as the notice icons show it: the first
## game's Mastery skill icon, the second game's own or rival specialisation.
func _specialisation_icon(side: int) -> Texture2D:
	if profile.id == "el1": return ELBuildingMessageView.skill_icon(profile, ELCombatNotices.FIRST_SPECIALISATION_SKILL, 0)
	return profile.icon_at(ELCombatNotices.OWN_SPECIALISATION_ICON if side == _displayed_side() else ELCombatNotices.RIVAL_SPECIALISATION_ICON)

## The second game's notice icons show only the opponent's casts, abilities
## and artifact uses (not those of the side at this screen); ether
## disturbance and specialisations show for both sides.
func _rival_notice(side: int) -> bool:
	return side != _displayed_side()

## The picture of a used artifact in the battle history: a travel artifact of
## the Expedition has its own, any other shows its spell's.
func _history_artifact(name: String, card: String) -> Texture2D:
	var own := ELExpeditionLook.item_icon(name.trim_prefix(ELExpeditionArtifacts.NAME_PREFIX)) if name.begins_with(ELExpeditionArtifacts.NAME_PREFIX) else null
	return own if own != null else profile.card_icon(card)

## The opponent's artifact use joins the second game's battle icons as its
## spell: the spell's icon and the hand card's tooltip.
func _artifact_notice(data: Dictionary) -> void:
	if not _rival_notice(int(data.side)): return
	var card := String(data.card)
	notices.add_icon(profile.card_icon(card), card, int(data.side))

func _second_ability_notice(data: Dictionary, source: int) -> void:
	var side := int(data.side)
	if not _rival_notice(side): return
	if source < 2:
		var enchantment := String(data.get("enchantment_card", ""))
		if not enchantment.is_empty(): notices.add_icon(profile.card_icon(enchantment), enchantment, side)
		return
	var card := String(data.get("notice_card", ""))
	if card.is_empty(): return
	var row: Dictionary = profile.table("CombatSpells").get(card, {})
	var description := _original_text(String(row.get("AbilityText", "")), "")
	notices.add_icon(_ability_icon(card), card, side, description)

## The hero's name in the original messages: its own title, the hot-seat
## player's name, else the edition's duel captions («Ваш герой» /
## «Герой противника» in the first game, «Мой герой» / «Противник» in the second).
func _hero_name(side: int) -> String:
	if duel != null and duel.heroes[side].has("title"): return str(duel.heroes[side].title)
	if duel_match != null and _hot_seat() and not String(duel_match.names[side]).is_empty(): return String(duel_match.names[side])
	var keys := ["CtrlDUMyHero", "CtrlDUEnemyHero"] if profile.id == "el1" else ["CtrlDuMyHero", "CtrlDuEnemyHero"]
	# "My hero" is the viewer's, who is not always side 0 (a campaign battle
	# may seat the player second).
	var caption := _original_text(keys[0] if side == _history_side() else keys[1], "")
	return caption if not caption.is_empty() else _side_name(side)

## An original message text with its %s / %d fields filled in order.
func _format_text(key: String, args: Array) -> String:
	var text := _original_text(key, key)
	for value: Variant in args:
		var at := text.find("%")
		while at >= 0 and at + 1 < text.length() and not text[at + 1] in ["s", "d"]: at = text.find("%", at + 1)
		if at < 0 or at + 1 >= text.length(): break
		text = text.substr(0, at) + str(value) + text.substr(at + 2)
	return text.strip_edges()

## The first game's message list (options CastMessages and ShowChat): own side
## teal, opponent red, the turn number gold; every message also goes to the log.
func _announce(key: String, args: Array, side: int) -> void:
	var text := _format_text(key, args)
	_log(text)
	if profile.id != "el1" or not is_instance_valid(notices): return
	if not bool(settings.values.get("heroes_casting", true)) or not bool(settings.values.get("show_chat", true)): return
	var colour := Color8(0xff, 0xda, 0x45) if side < 0 else (Color8(0x00, 0xde, 0xc6) if _local_side(side) else Color8(0xff, 0x00, 0x00))
	notices.add_line(text, colour)

## A battle script's ExMessageToScreen: the second game's screen message list
## (option ShowChatMessages, on by default), the same list as on the map; in
## battle it runs below the notice icons. White unless the script gives a
## colour. Mods use it to tell the player about an enemy's special rules.
func _script_notice(data: Dictionary) -> void:
	var text := String(data.get("text", "")).strip_edges()
	if text.is_empty(): return
	_log(text)
	if not is_instance_valid(notices) or not bool(settings.values.get("show_chat", true)): return
	notices.add_line(text, data.get("colour", Color.WHITE), false, ELSecondAdventureHud.MESSAGE_LIFE)

## Starts the pending cast's particles. Start = the casting hero; the target
## point = the chosen target, else the figures the cast touched, else the
## caster; effects without points sit at the arena origin.
## Starts the previous pending cast's effects and makes `data` (a cast or an
## artifact use) the pending one. Hits of a non-summon wait for the cue frame
## of the card's effect.
## `gesture`: for an artifact's use, the seconds to its hero's gesture release.
func _pend_cast_effects(data: Dictionary, artifact: bool, gesture := 0.0) -> void:
	if _effect_cast.is_empty(): call_deferred("_present_cast")
	else: _start_cast_effects()
	var card := String(data.card)
	# A spell leaves the hero's hand at its gesture's release frame: its
	# effects start there and its hits count from there. A summon's arrival
	# waits for the gesture instead (_hold_arrival).
	var release := (0.0 if duel.is_summon(card) else gesture) if artifact else _cast_release(int(data.side), card)
	var hit := 0.0 if duel.is_summon(card) else release + ELCombatEffects.hit_delay(profile, card)
	# Incursion has an automatic target for LoseMana and its camera shot.
	var target := 1 - int(data.side) if card == "INCR" else int(data.get("target", -1))
	_effect_cast = {"card": card, "side": data.side, "target": target, "affected": [], "hit": hit, "release": release, "artifact": artifact, "gesture": gesture, "power": int(data.get("power", 0)), "tap_life_landed": false, "at": elapsed}
	if duel is ELAllodsDuel and is_instance_valid(effects): EffectTable.Islands.charge(effects, models.get(int(data.side)), card, release)
	if card == "FURY": _effect_cast.fury_buffs = []
	if duel.is_summon(card):
		_effect_cast.arrival_buffs = []
		_effect_cast.arrival_stats = data.get("shown", {}).get("creatures", {})
	if profile.id in ["el1", "el2"] and card == "GRUN":
		# Snapshot original ownership before synchronous mass removal. An
		# enchantment may have lent a creature to the other controller.
		_effect_cast.grun_original_owners = {}
		_effect_cast.grun_sites = []
		for creature: Dictionary in duel.creatures.values():
			_effect_cast.grun_original_owners[int(creature.id)] = duel.origin(int(creature.id))
	if profile.id in ["el1", "el2"] and card == "FRST":
		_effect_cast.firestorm_targets = []
		_effect_cast.firestorm_loss = false
	if profile.id in ["el1", "el2"] and card == "FRWA":
		_effect_cast.fire_wave_targets = []
	if profile.id in ["el1", "el2"] and card == "LGST":
		_effect_cast.lightning_sites = []
	if profile.id in ["el1", "el2"] and card == "WNFL":
		_effect_cast.winds_flame_targets = []
	if profile.id == "el2" and card == "SNOV":
		_effect_cast.supernova_loss = false
	if profile.id == "el1" and card == "SNOV":
		_effect_cast.supernova_global = false
	if profile.id in ["el1", "el2"] and card == "ANHL":
		_effect_cast.annihilation_sites = []
	if profile.id in ["el1", "el2"] and card in ["CRHG", "RVHG"]:
		_effect_cast.hunger_sites = []
	if profile.id in ["el1", "el2"] and card in ["DECN", "CLSN"]:
		_effect_cast.cleanse_holders = []
	if profile.id == "el2" and card == "OBLS":
		_effect_cast.cleanse_holders = []
		_effect_cast.pale_target = bool(data.get("pale_target", false))
	if profile.id == "el2" and card == "OCLV":
		_effect_cast.pale_target = bool(data.get("pale_target", false))
		# Its Pale victim's figure may already be falling at the release.
		_effect_cast.hammer_figure = models.get(target)
	if profile.id == "el2" and card == "ORPL":
		_effect_cast.ripple_victims = []
		_effect_cast.ripple_buffed = []
	if profile.id == "el1" and card == "FRNT":
		_effect_cast.fury_attempts = 0
		_effect_cast.fury_attacker = int(duel.attacker)
	if profile.id == "el2" and card == "FRNT":
		_effect_cast.fury_deaths = 0
		_effect_cast.fury_recipient = 1 - int(data.side)
	if profile.id in ["el1", "el2"] and card == "FOGG":
		_effect_cast.fog_targets = []
	if card in ["DNFR", "DRFR", "ANFR"]:
		_effect_cast.forest_targets = []
	# The caster's creatures as the spell is cast: Immolation can kill some
	# of them before their cues start, and the cues still belong to them.
	if ARMY_AURA_CUES.get(profile.id, []).has(card):
		_effect_cast.aura_army = _army_at(data, int(data.side))
	# Fatal Disease's creatures as it is cast (see _start_cast_effects).
	if profile.id in ["el1", "el2"] and card == "FTDS" and not artifact:
		var diseased := _army_at(data, 1 - int(data.side))
		if duel.second_rules("FTDS"): diseased.append_array(_army_at(data, int(data.side)))
		_effect_cast.disease_army = diseased
	if profile.id in ["el1", "el2"] and card == "CANV":
		_effect_cast.devour_power = int(data.get("devour_power", 0))
	if profile.id == "el2" and card == "ENLH":
		_effect_cast.enlightenment_count = int(data.get("enlightenment_count", -1))
	if profile.id in ["el1", "el2"] and card == "BRRL":
		_effect_cast.broken_reality_ether = int(data.get("broken_reality_ether", 0))
	if profile.id in ["el1", "el2"] and card == "TRAD":
		var second := int(data.get("second", -1))
		_effect_cast.second = second
		# Snapshot the second creature's controller before synchronous destruction.
		_effect_cast.beneficiary = int(duel.creatures[second].owner) if duel.creatures.has(second) else -1

## Rule events the screen shows as results of the action being shown:
## everything an action does to a figure or a side once its visual reaches
## them. Both originals build each action as a graph of visual events
## (the hero's gesture, the creature's action clip, the spell's effect, the
## damage, the hurt clip, the reaction effects, the number and the counter)
## where each result hangs on the moment that delivers it: the gesture's
## release, the action clip's key frame or the effect's hit marker. A hit's
## reactions (Energy Barrier, Stone Skin, Lifeguard, a regeneration) hang on
## the same moment as the hit. The rules here settle at once, so each
## result is held as a whole until its anchor (_result_delay): its values,
## its effects, its clip and its number show together, never one before the
## other. The actions themselves, and the events that only set up how a cast
## or an arrival is presented, are not results.
const NOT_RESULTS := ["cast", "artifact", "ability", "phase", "script_cast", "boon", "combat_start", "strike", "summon",
	"attack_resolved", "turn_cleanup", "combat_end", "army_changed", "unsummon", "exile", "victory", "duel_draw",
	"camera_cue", "aura_cue", "war_banner_shift"]

func _is_result(data: Dictionary) -> bool:
	return duel != null and not String(data.get("kind", "")) in NOT_RESULTS

## The figure a result shows on: its target, else none (a side's ether, a
## specialisation), which then follows the results before it in this frame.
func _result_figure(data: Dictionary) -> int:
	return int(data.get("target", -1)) if data.has("target") else -1

## Seconds until a result shows: when the visual delivering it reaches its
## figure (_hit_delay), and never before a result on the same figure that
## is still waiting (a death after its blow, a regeneration after the hit
## that brought it on, the reflected hit after Feedback).
func _result_delay(data: Dictionary) -> float:
	if _skipping_presentation or not is_inside_tree(): return 0.0
	var delay := _hit_delay(data)
	if data.get("kind") == "heal" and data.get("card") == "CHNL":
		# Ether Trade's heal follows the reflected hit and the spell's release.
		delay = maxf(delay, _cast_remaining("release"))
	# A combat life drain heals when its DrainLife effect reaches the hero.
	if bool(data.get("drain", false)) and not _skip_drain(): delay = maxf(delay, _drain_seconds())
	# An unpaid Stasis is dispelled once the turn's Stasis sign has played (#486).
	if data.get("kind") == "trigger_cue" and data.get("card") == "STSI": delay = maxf(delay, _stasis_until - elapsed)
	var id := _result_figure(data)
	var after := elapsed
	if id >= 0: after = float(_figure_due.get(id, elapsed)) if _hits_waiting.has(id) else elapsed
	elif int(_frame_due.frame) == Engine.get_process_frames(): after = float(_frame_due.due)
	return maxf(delay, after - elapsed)

## Hands a result to the timeline: shown now, or held (its values with it)
## until its anchor.
func _hold_result(data: Dictionary) -> void:
	if data.get("kind") == "heal" and data.get("card") == "CHNL" and _effect_cast.get("card") == "CHNL": data.trade = _effect_cast
	if profile is ELAllodsProfile and _hold_for_shot(data): return
	if _hold_for_arrival(data): return
	var delay := _result_delay(data)
	_anchor_followers(data, delay)
	if delay <= 0.0:
		_land_result(data)
		return
	var id := _result_figure(data)
	var due := elapsed + delay
	if id >= 0:
		_hits_waiting[id] = int(_hits_waiting.get(id, 0)) + 1
		_figure_due[id] = maxf(float(_figure_due.get(id, 0.0)), due)
	var frame := Engine.get_process_frames()
	_frame_due = {"frame": frame, "due": maxf(due, float(_frame_due.due) if int(_frame_due.frame) == frame else 0.0)}
	if data.has("shown"): presentation.wait_for(int(data.shown.serial))
	_schedule_battle_cue(delay, _late_result.bind(data, id))

func _late_result(data: Dictionary, id: int) -> void:
	if id >= 0 and _hits_waiting.has(id):
		_hits_waiting[id] = int(_hits_waiting[id]) - 1
		if int(_hits_waiting[id]) <= 0: _hits_waiting.erase(id)
	if data.has("shown"): presentation.resolve_wait(int(data.shown.serial))
	_land_result(data)
	if id >= 0 and _hits_waiting.has(id): return
	_settle_action(id)
	_show_waiting_ending()

## An action clip that ended while a result still waited for its figure holds
## its last frame (_animation_done). A result without a hurt or death clip,
## such as a Pale enchanter's own Mystic, must send the figure back to its
## idle, or the computer waits for that clip for ever (_ai_may_act).
func _settle_action(id: int) -> void:
	var model: ELModel = models.get(id)
	if is_instance_valid(model) and not model.playing and String(model.clip) in ACTION_CLIPS: _animation_done(model.clip, id)

func _land_result(data: Dictionary) -> void:
	_note_shown(data, true)
	_show_event(data)

## Results that send an effect of their own on to another figure set when
## that figure is reached, counted from their own anchor: the hit Feedback
## reflects at BlueFeedback's hit marker, the creatures Redirection shields
## at its stream's marker, a Plane Warp's victim when the skull arrives.
func _anchor_followers(data: Dictionary, delay: float) -> void:
	match String(data.get("kind", "")):
		"feedback":
			if profile.id in ["el1", "el2"] and int(data.target) in [0, 1]:
				var cue := ELCombatEffects.effect_hit_delay(profile, EffectTable.FEEDBACK)
				if cue > 0.0 or delay > 0.0:
					if _feedback_hit.is_empty(): call_deferred("_clear_feedback_hit")
					_feedback_hit = {"target": 1 - int(data.target), "hit": delay + cue}
		"redirect":
			if profile.id == "el2" and not (data.get("creatures", []) as Array).is_empty():
				var cue := ELCombatEffects.effect_hit_delay(profile, EffectTable.REDIRECT)
				if cue > 0.0 or delay > 0.0:
					if _redirect_hit.is_empty(): call_deferred("_clear_redirect_hit")
					_redirect_hit = {"targets": (data.creatures as Array).duplicate(), "hit": delay + cue}
		"trigger":
			if profile.id == "el2" and String(data.get("card", "")) == "PLWP" and models.has(int(data.get("target", -1))):
				var cue := ELCombatEffects.effect_hit_delay(profile, "PlaneWarp")
				if cue > 0.0 or delay > 0.0:
					if _trigger_hit.is_empty(): call_deferred("_clear_trigger_hit")
					_trigger_hit = {"target": int(data.target), "hit": delay + cue}
			elif profile is ELAllodsProfile and models.has(int(data.get("target", -1))):
				var own: Array = EffectTable.Islands.trigger(String(data.get("card", "")))
				if not own.is_empty() and EffectTable.Islands.is_ei(own[0]):
					if _trigger_hit.is_empty(): call_deferred("_clear_trigger_hit")
					_trigger_hit = {"target": int(data.target), "hit": delay + ELCombatEffects.effect_hit_delay(profile, own[0])}

## Seconds left until the pending cast's `key` moment ("hit" or "release"),
## counted from the cast's own event.
func _cast_remaining(key: String) -> float:
	if _effect_cast.is_empty(): return 0.0
	var since := elapsed - float(_effect_cast.get("at", elapsed))
	return maxf(0.0, float(_effect_cast.get(key, 0.0)) - since)

## Seconds from now until the visual that reaches `data`'s target gets
## there: the pending cast's hit, the ability's key moment (and the hit of
## its effect on its target), or the feedback, redirect or trigger effect
## aimed at that figure.
func _hit_delay(data: Dictionary) -> float:
	var delay := _cast_remaining("hit")
	var id := int(data.get("target", -1))
	# EL2 RodofColossus@- applies nine damage to its
	# selected figure and one to the rest of that figure's side, but queues
	# just ONE ColosusLeg Target. The original MonstersHit@14
	# belongs only to that selected figure; splash victims have no impact
	# cue and must react immediately. Game-state damage is already settled.
	if bool(_effect_cast.get("artifact", false)) and _effect_cast.get("card", "") == "RDCL" and id != int(_effect_cast.get("target", -1)):
		delay = 0.0
	delay = maxf(delay, float(_ability_hit.get("all", 0.0)))
	if _ability_hit.get("hits", {}).has(id): delay = float(_ability_hit.hits[id])
	if int(_feedback_hit.get("target", -1)) == id:
		delay = float(_feedback_hit.get("hit", 0.0))
	if _redirect_hit.get("targets", []).has(id):
		delay = float(_redirect_hit.get("hit", 0.0))
	if int(_trigger_hit.get("target", -1)) == id:
		delay = float(_trigger_hit.get("hit", 0.0))
	return delay

## Seconds an inscription's sign shows before what it does begins.
const INSCRIPTION_LEAD := 0.55

## An inscription at work: a sign at the card's figure (the
## creature that came or fell, else the caster), and for a plain hit a bolt
## from there to the hero it strikes. What it casts follows on its own.
func _show_inscription(data: Dictionary) -> void:
	for called: Array in data.casts: _inscribed_casts.append({"card": String(called[0]), "side": int(data.side)})
	if _skipping_presentation or not is_inside_tree(): return
	var source := int(data.get("source", data.side))
	if not models.has(source): source = int(data.side)
	if not models.has(source): return
	var sign_effect := "NegRune" if data.on == "death" else "PosRune"
	_figure_effect(sign_effect, source)
	battle_audio.effect(sign_effect, models[source])
	presentation.cast_until = maxf(presentation.cast_until, elapsed + INSCRIPTION_LEAD)
	var victim := int(data.whom)
	if int(data.hurts) <= 0 or not models.has(victim): return
	var lands := INSCRIPTION_LEAD + _effect_travel("Fireball", 1.0)
	_schedule_battle_cue(INSCRIPTION_LEAD, _fx_now.bind("Fireball", {"Start": [models[source]], "Finish": [models[victim]]}))
	_schedule_battle_cue(INSCRIPTION_LEAD, _sfx_now.bind("Fireball", models[source]))
	_schedule_battle_cue(lands, _fx_now.bind("FireballExpl", {"Finish": [models[victim]]}))
	_schedule_battle_cue(lands, _sfx_now.bind("FireballExpl", models[victim]))
	if not _melee_busy(): _schedule_battle_cue(INSCRIPTION_LEAD, _watch_bolt.bind(victim))
	if _trigger_hit.is_empty(): call_deferred("_clear_trigger_hit")
	_trigger_hit = {"target": victim, "hit": lands}
	presentation.cast_until = maxf(presentation.cast_until, elapsed + lands + 0.3)

## The automatic camera turns to the hero an inscription's bolt strikes.
func _watch_bolt(victim: int) -> void:
	var side := 1 - victim
	if not _auto_camera_on() or auto_camera == null or not models.has(side) or not models.has(victim): return
	# It does not wait for the close-up of the creature that has just come.
	auto_camera.stop()
	auto_camera.cast("sorcery", side, models[side].position, _camera_targets([victim], side), _local_side(side), 100, {},
		_effect_travel("Fireball", 1.0), 0.4, true)

## A spell an inscription casts plays that spell's own effect, without the
## hero's gesture; its results wait for the effect as after any cast. A
## creature it calls comes in its own summon effect (_script_summon).
func _show_inscribed_cast(data: Dictionary) -> void:
	var card := String(data.card)
	if duel.is_summon(card) or _skipping_presentation or not is_inside_tree(): return
	if card in ["JRRG", "PWTP", "LQRL", "INCR"]: battle_audio.spell(card, models.get(int(data.side)), models.get(1 - int(data.side)))
	else: battle_audio.spell(card)
	_pend_cast_effects(data, true)
	presentation.cast_until = maxf(presentation.cast_until, elapsed + ELCombatEffects.hit_delay(profile, card) + 0.6)

func _schedule_battle_cue(delay: float, action: Callable) -> void:
	_next_battle_cue += 1
	_battle_cues[_next_battle_cue] = {"due": Time.get_ticks_usec() + roundi(delay * 1000000.0), "action": action}
	get_tree().create_timer(delay).timeout.connect(_run_battle_cue.bind(_next_battle_cue))

func _run_battle_cue(id: int) -> void:
	if not _battle_cues.has(id): return
	var action: Callable = _battle_cues[id].action
	_battle_cues.erase(id)
	action.call()

## The original effect manager delivers any remaining markers before release.
func _finish_battle_cues() -> void:
	var ids := _battle_cues.keys()
	ids.sort_custom(func(a: int, b: int) -> bool:
		var left: int = _battle_cues[a].due
		var right: int = _battle_cues[b].due
		return a < b if left == right else left < right)
	for id: int in ids: _run_battle_cue(id)
	# Every held result has shown: nothing later waits behind them.
	_figure_due.clear()
	_frame_due = {"frame": -1, "due": 0.0}

func _clear_feedback_hit() -> void:
	_feedback_hit.clear()

func _show_trade_heal(target: int, amount: int, pending: Dictionary) -> void:
	# If the release and heal are due together, play the release first.
	if not pending.is_empty() and is_same(_effect_cast, pending): _start_cast_effects()
	_float_number(target, -amount)
	if pending.is_empty(): return
	battle_audio.effect("GainMana", models.get(1 - target))
	_figure_effect("GainMana", 1 - target)
	battle_audio.effect("GainLife", models.get(target))
	_figure_effect("GainLife", target)

func _clear_redirect_hit() -> void:
	_redirect_hit.clear()

func _clear_trigger_hit() -> void:
	_trigger_hit.clear()

## The duel's result shows once no loser's hit waits any longer: the loser
## falls when the blow (or spell) that defeats it lands.
func _show_waiting_ending() -> void:
	if _ending_waiting.is_empty() or _ending_hits_waiting(_ending_waiting): return
	var data := _ending_waiting
	_ending_waiting = {}
	_show_ending(data)

func _ending_hits_waiting(data: Dictionary) -> bool:
	for side in 2:
		if (data.kind == "duel_draw" or side != int(data.side)) and _hits_waiting.has(side): return true
	return false

func _finish_exile(id: int) -> void:
	_hits_waiting.erase(id)
	_remove_model(id)

## A figure's hit (clip, sound, number) or death (blood, clip, removal).
func _show_hit(data: Dictionary) -> void:
	var id := int(data.target)
	if not models.has(id): return
	var model: ELModel = models[id]
	if data.kind == "damage":
		# A hero already lying defeated keeps its death pose (the ending has
		# begun); earlier blows of the deciding combat still hurt it.
		if not (id < 2 and not ending.is_empty()):
			# A death in the same frame replaces the hurt sound (and clip).
			battle_audio.hurt(model)
			# An EI figure hit on its way keeps its stride: the standing hit
			# would slide it over the ground in one pose until it arrives.
			if not (id >= 2 and profile is ELAllodsProfile and is_instance_valid(melee) and melee.moving(id)): model.play("uhit")
			if id < 2: model.flash(HERO_HIT_FLASH, 0.1)
		_float_number(id, int(data.amount))
		return
	_bleed(id)
	if twitch != null and not demo and replay_player == null: twitch.roster.died(id)
	model.set_meta("dying", true)
	# A figure that dies on its way (a blocker the beholder mastery destroys
	# while it steps out) falls where it stands.
	if is_instance_valid(melee): melee.halt(id)
	battle_audio.unit(model, "death")
	if labels.has(id): labels[id].hide()
	if not model.play("udeath"): _remove_model(id)

## Seconds from the start of a hero's casting gesture to its release frame,
## where a (non-summon) spell's effects start. Zero for summons (their
## arrival waits for the gesture itself) and when gestures are hidden.
## The gesture a cast of `card` asks of its caster: the summoning,
## enchantment or instant clip. Both originals pick it by the spell's own
## class in CombatSpells (Creature, Enchantment, Sorcery), not by what the
## spell does: a sorcery that leaves a lasting effect (Rage, Fog, Mirror,
## Planar Seal and the like) still plays the sorcery gesture (#325, #326),
## and an enchantment with a one-off effect (Quick Fix) the enchantment one.
## A card without a class falls back to its rule's effect.
func _cast_gesture(card: String) -> String:
	match str(profile.table("CombatSpells").get(card, {}).get("Class", "")):
		"Creature": return "usummon"
		"Enchantment": return "uenchantment"
		"Sorcery": return "uinstant"
	if duel.is_summon(card): return "usummon"
	return "uenchantment" if ELCatalog.rule(profile, card).get("effect") == "enchant" else "uinstant"

## The clip the caster in hero slot `side` plays for `card`: the gesture
## itself, else its instant cast clip, else its attack clip (the order the
## winner's celebration falls back in, see victory_clip). Hero figures have
## all three gestures; a monster standing as the opposing side is a
## creature figure, often with an instant clip only (Pteros, the dragons)
## or an attack clip only (Shadow Wolf), and without the fallback it stood
## still through all its casts. "" when the figure has none of them.
func _cast_clip(side: int, card: String) -> String:
	if not models.has(side): return ""
	var model: ELModel = models[side]
	for name: String in [_cast_gesture(card), "uinstant", "uattack"]:
		if model.has_clip(name): return name
	return ""

func _cast_release(side: int, card: String) -> float:
	if duel.is_summon(card) or not models.has(side) or bool(settings.values.get("hide_cast", false)): return 0.0
	return _gesture_release(models[side], _cast_clip(side, card))

## The clip the figure in hero slot `side` plays to use an artifact whose
## spell is `card`: both originals pick it as for casting that spell (its
## summoning, instant or enchantment gesture, by the spell's kind), with the
## same fallback to the instant and then the attack clip; "" when it has
## none of them.
func _artifact_clip(side: int, card: String) -> String:
	return _cast_clip(side, card)

## Starts the artifact-use gesture of the hero in slot `side` with its
## voice. Returns the seconds to its release frame, where the spell's
## effects start, or for a summoning artifact the seconds its arrival waits
## for, as a cast's (0 with casting animations hidden).
func _artifact_gesture(side: int, card: String) -> float:
	if bool(settings.values.get("hide_cast", false)): return 0.0
	var clip := _artifact_clip(side, card)
	if clip.is_empty() or not models[side].play(clip): return 0.0
	battle_audio.unit(models[side], clip.trim_prefix("u"))
	if duel.is_summon(card): return maxf(0.0, models[side].clip_seconds(clip)) if profile.id == "el2" else _summon_mark(side, card)
	return _gesture_release(models[side], clip)

## A creature's entry into or exit from the Colourless Plane: its effect,
## sound and caption.
func _show_plane_change(data: Dictionary) -> void:
	battle_audio.effect("OutPlaneEntry" if data.enter else "OutPlaneExit")
	_figure_effect("OutPlaneEntry" if data.enter else "OutPlaneExit", int(data.target))
	_float_text(int(data.target), "Pale aspect" if data.enter else "Manifests", Color("c9d4dd"), true)

## Seconds from the start of a figure's gesture clip to its release mark.
func _gesture_release(model: ELModel, clip_name: String) -> float:
	var clip: Dictionary = model.timing.get(clip_name, {})
	var mark := int(clip.get("mark", -1))
	if mark <= 0 or mark >= int(clip.get("frames", 0)): return 0.0
	return mark / (model.fps * maxf(model.speed, 0.01))

## When an ability reaches each figure it acts on, from the moment its
## effects start (`start`: a hero's gesture release, a creature's action
## key frame): every result waits for that moment, and its target for the
## effect's hit there. For Transfer Aspects the first choice is reached as
## the stream leaves it and the second as it arrives there (the stream has
## no hit cue: its length). Measured on a recording of the original: the
## voice, then the exchange's sound and the manifestation 1.5 s later, the
## entry 4.4 s after that.
func _time_ability(data: Dictionary, source: int, start: float) -> void:
	var target := int(data.get("target", -1))
	var hits := {}
	var card := _shown_ability_card(data)
	var drained := _drained_enchantment_arrival(data, source, start)
	if drained > 0.0:
		# Every result of the ability waits for its PaleDrainEncantment to
		# reach the user: the enchantment's removal, the ether, the plane.
		if target >= 0: hits[target] = drained
		if _ability_hit.is_empty(): call_deferred("_clear_ability_hit")
		_ability_hit = {"all": drained, "hits": hits}
		return
	if source >= 2:
		var aim := int(data.get("hit_target", target)) if profile.id == "el2" and card == "BROT" else target
		if aim >= 0 and aim != source: hits[aim] = start + _ability_landing(card, String(data.get("ability", "")))
	elif profile.id == "el2" and card == "OEXC":
		hits[target] = start
		var entering := int(data.get("hit_target", -1))
		if entering >= 0: hits[entering] = start + _effect_travel("OuterExchange")
	elif profile.id == "el2" and card == "RNST":
		# RainOfStoneAbility strikes every opposing creature; its
		# RedRainOfStones has Monsters Hit@35.
		for victim: Dictionary in duel.army(1 - int(data.side)):
			hits[int(victim.id)] = start + ELCombatEffects.ability_hit_delay(profile, card)
	elif profile.id == "el2" and card == "BROT":
		# Burnout's fireball strikes its second selection at its hit cue.
		if target >= 0: hits[target] = start
		var victim := int(data.get("hit_target", -1))
		if victim >= 0: hits[victim] = start + ELCombatEffects.ability_hit_delay(profile, card)
	else:
		var items := EffectTable.ability_effects(profile.id, card)
		var cue := ELCombatEffects.effect_hit_delay(profile, String(items[0][0])) if not items.is_empty() and not items[0].is_empty() else 0.0
		if card == "FRBL": cue = ELCombatEffects.ability_hit_delay(profile, card)
		if target >= 0: hits[target] = start + cue
	if start <= 0.0 and hits.values().all(func(seconds: float) -> bool: return seconds <= 0.0): return
	if _ability_hit.is_empty(): call_deferred("_clear_ability_hit")
	_ability_hit = {"all": start, "hits": hits}

## Abilities of the second game's Pale enchanters that draw an enchantment
## to their user with PaleDrainEncantment before anything else happens.
const PALE_DRAIN_ABILITIES := ["mystic", "absorb", "weave", "transpose"]

## Seconds from now until the second game's PaleDrainEncantment of a Pale
## enchanter's ability reaches its user, 0 for any other ability. The
## originals hang the enchantment's removal or copy, the ether, the card
## and their Disenchant, GainMana and Draw on that moment, not on the
## action's key frame (#384).
func _drained_enchantment_arrival(data: Dictionary, source: int, start: float) -> float:
	if profile.id != "el2" or source < 2 or not String(data.get("ability", "")) in PALE_DRAIN_ABILITIES: return 0.0
	if not models.has(source) or not models.has(int(data.get("target", -1))): return 0.0
	return start + _effect_travel("PaleDrainEncantment", 4.0)

## A Pale enchanter's copied or taken card has no event of its own: the
## screen keeps showing the ability's own values (its ether paid, its user
## resting) until the drain reaches the user, and the next action waits
## for what follows it.
func _hold_drained_enchantment(data: Dictionary, source: int, start: float) -> void:
	var arrival := _drained_enchantment_arrival(data, source, start)
	if arrival <= 0.0 or not is_inside_tree() or _skipping_presentation: return
	var stamp: Dictionary = data.get("shown", {})
	if not stamp.is_empty():
		presentation.wait_for(int(stamp.serial))
		_schedule_battle_cue(arrival, _release_display.bind(stamp))
	var after := 0.0
	for item: Array in EffectTable.ability_effects(profile.id, _shown_ability_card(data)):
		if not item.is_empty() and String(item[0]) != "PaleDrainEncantment":
			after = maxf(after, float(ELCombatEffects.fx_frames(profile, String(item[0]))) / ELParticleFile.FPS)
	presentation.cast_until = maxf(presentation.cast_until, elapsed + clampf(arrival + minf(after, 2.0), 0.0, 6.0))

## Seconds an effect takes to reach its Finish figure: its hit cue, else
## its length (at most `longest`). The original's Transfer Aspects stream
## runs its whole length (4.4 s) before the second creature enters the plane.
func _effect_travel(effect: String, longest := INF) -> float:
	var cue := ELCombatEffects.effect_hit_delay(profile, effect)
	if cue > 0.0: return cue
	return minf(float(ELCombatEffects.fx_frames(profile, effect)) / ELParticleFile.FPS, longest)

## Once the cast's events are in: the camera's spell shots start with the
## gesture, the effects at its release frame.
func _present_cast() -> void:
	if _effect_cast.is_empty(): return
	_auto_cast(_effect_cast)
	_effect_cast.camera_shown = true
	var release := float(_effect_cast.get("release", 0.0))
	if release <= 0.0 or not is_inside_tree():
		_start_cast_effects()
		return
	var pending := _effect_cast
	get_tree().create_timer(release).timeout.connect(func() -> void:
		# A later cast may already have started this one's effects.
		if is_same(_effect_cast, pending): _start_cast_effects())

func _start_cast_effects() -> void:
	var pending := _effect_cast
	_effect_cast = {}
	# Tremor and Earthquake also queue the named camera effect "Tremor1"
	# (EL1, EL2): a shake over the
	# current view, with or without the automatic camera.
	if profile.id in ["el1", "el2"] and pending.get("card", "") in ["TREM", "ERQA"]: _start_shake()
	if not pending.get("camera_shown", false): _auto_cast(pending)
	if pending.has("trap_jammers"): _hold_trap_jammers(pending)
	if not pending.is_empty() and _hold_arrival(pending): return
	if pending.has("shot_results"): _land_shot(pending.shot_results)
	if pending.is_empty() or not is_instance_valid(effects): return
	if duel is ELAllodsDuel and duel.island(pending.card) and not duel.is_summon(pending.card):
		EffectTable.Islands.play(effects, models, pending)
		return
	if pending.card == "FURY":
		for cue: Dictionary in pending.fury_buffs:
			_show_aura_cue(cue)
		return
	# Original EL1 GreaterUnsummon@ and EL2@ register
	# Target/BlueDeath on EACH successfully returned creature, then
	# Target/Draw on that creature's original owner, before hard removal.
	# The empty/exempt board has no named FX or effect WAV. Model cleanup
	# remains deferred only until these original-art sites are started.
	if profile.id in ["el1", "el2"] and pending.card == "GRUN":
		for site: Dictionary in pending.get("grun_sites", []):
			var creature := int(site.creature)
			var owner := int(site.owner)
			if models.has(creature):
				effects.play("BlueDeath", {"Target": [models[creature]]})
				battle_audio.effect("BlueDeath")
			if models.has(owner):
				effects.play("Draw", {"Target": [models[owner]]})
				battle_audio.effect("Draw")
			_remove_model(creature)
		return
	# EL1 Assault@ registers caster PosSorcery. Its aura callback
	#  checks each creature's controller against the caster
	#  before queuing all five creature Target cues.
	# No friendly creatures means no creature effects or their sounds.
	if profile.id == "el1" and pending.card == "ASLT":
		var caster := int(pending.side)
		if models.has(caster):
			effects.play("PosSorcery", {"Target": [models[caster]]})
		for creature: Dictionary in duel.army(caster):
			var id := int(creature.id)
			if not models.has(id): continue
			for name: String in ["PosAttack", "PosDefence", "Trample", "Berserk", "PosRune"]:
				effects.play(name, {"Target": [models[id]]})
				battle_audio.effect(name)
		return
	# Original EL1 Flood cast@ and EL2 attach@ register
	# only hero-targeted NegEnchantment. Their individual creature
	# callbacks (EL1 slot11@, EL2 slot13@) conditionally
	# register Target/CantUntap, never a generic casting-hero cue.
	# EL2 checks [figure]+8 == 0 before registration; the original
	# property's precise semantics remain unproved by live original
	# runtime, so reuse the already-ported ground/NoAffect eligibility.
	if profile.id in ["el1", "el2"] and pending.card == "FLOD":
		var caster := int(pending.side)
		if models.has(caster):
			effects.play("NegEnchantment", {"Target": [models[caster]]})
		for creature: Dictionary in duel.creatures.values():
			var id := int(creature.id)
			if not models.has(id) or duel.has_flag(id, "Fly") or duel.has_flag(id, "NoAffect"): continue
			effects.play("CantUntap", {"Target": [models[id]]})
			battle_audio.effect("CantUntap")
		return
	# Original EL1 Earth Bonds attaches NegEnchantment to the chosen
	# creature; its @ callback compares that holder's
	# race with each creature before Target/CantUntap.
	# Apply the remake's existing NoAffect exemption without changing stats.
	if profile.id == "el1" and pending.card == "ERBN":
		var holder := int(pending.target)
		if not duel.creatures.has(holder): return
		if models.has(holder):
			effects.play("NegEnchantment", {"Target": [models[holder]]})
		for creature: Dictionary in duel.creatures.values():
			var id := int(creature.id)
			if not models.has(id) or duel.race(id) != duel.race(holder) or duel.has_flag(id, "NoAffect"): continue
			effects.play("CantUntap", {"Target": [models[id]]})
			battle_audio.effect("CantUntap")
		return
	# EL2's independent EarthBondsEnchantment attach@ binds NegEnchantment to the
	# enchanted holder. Creature callback@ compares that holder's race to each live
	# creature before registering its own Target/CantUntap; no unconditional
	# caster/other-race cue.
	if profile.id == "el2" and pending.card == "ERBN":
		var holder := int(pending.target)
		if not duel.creatures.has(holder): return
		if models.has(holder):
			effects.play("NegEnchantment", {"Target": [models[holder]]})
		for creature: Dictionary in duel.creatures.values():
			var id := int(creature.id)
			if not models.has(id) or duel.race(id) != duel.race(holder) or duel.has_flag(id, "NoAffect"): continue
			effects.play("CantUntap", {"Target": [models[id]]})
			battle_audio.effect("CantUntap")
		return
	# EL2 SmokeEnchantment attach@ queues one caster-bound NegEnchantment, while
	# its creature callback@ checks original figure fields before Target/CantUntap.
	# Use the already ported Smoke eligibility: live in-plane figures of either
	# flying status, excluding NoAffect. EL1's Smoke callback tests one figure
	# field before the same Target/CantUntap (EL1 has no plane, so in_plane is
	# always false there).
	if profile.id in ["el1", "el2"] and pending.card == "SMOK":
		var caster := int(pending.side)
		if models.has(caster):
			effects.play("NegEnchantment", {"Target": [models[caster]]})
		for creature: Dictionary in duel.creatures.values():
			var id := int(creature.id)
			if not models.has(id) or duel.in_plane(id) or duel.has_flag(id, "NoAffect"): continue
			effects.play("CantUntap", {"Target": [models[id]]})
			battle_audio.effect("CantUntap")
		return
	# EL2 CondensedAirEnchantment attach@ registers the caster's
	# Target/NegEnchantment; per-creature slot13@ tests the figure's
	# flyer property before its own Target/CantUntap registration. Use the
	# existing in-plane and NoAffect exclusions, without changing untap
	# gameplay. There is no creature cue on empty or ground-only fields.
	# EL1 tests the figure's flying stat the same way.
	if profile.id in ["el1", "el2"] and pending.card == "CNAR":
		var caster := int(pending.side)
		if models.has(caster):
			effects.play("NegEnchantment", {"Target": [models[caster]]})
		for creature: Dictionary in duel.creatures.values():
			var id := int(creature.id)
			if not models.has(id) or duel.in_plane(id) or not duel.has_flag(id, "Fly") or duel.has_flag(id, "NoAffect"): continue
			effects.play("CantUntap", {"Target": [models[id]]})
			battle_audio.effect("CantUntap")
		return
	# Both originals' Mind Blast registers conditional effects on each damaged hero
	# before resolution; no unconditional caster effect remains.
	if profile.id in ["el1", "el2"] and pending.card == "MDBL": return
	# Original EL1@ and EL2@ bypass both Target
	# effect sites when the selected hero had no ether after payment.
	if profile.id in ["el1", "el2"] and pending.card == "BRRL" and int(pending.get("broken_reality_ether", 0)) <= 0:
		return
	# Both original Fog casts (EL1@, EL2@) register an
	# unconditional BlueFog and then Target/CantAttack for each creature
	# in the combat list, including the opposing army.
	# The generic targetless cast incorrectly plays CantAttack on the hero,
	# including when the arena is empty.
	# The forests: the enchantment glow on the caster's hero, the forest
	# itself only on each opposing creature it stops (none when no creature
	# is weak enough), as in both originals.
	if pending.card in ["DNFR", "DRFR", "ANFR"]:
		var names: Array = EffectTable.cast_effects(profile.id, pending.card)
		var hero := int(pending.side)
		if models.has(hero) and names.size() > 0: effects.play(names[0], {"Target": [models[hero]]})
		for id: int in pending.get("forest_targets", []):
			if not models.has(id) or names.size() < 2: continue
			effects.play(names[1], {"Target": [models[id]]})
			battle_audio.effect(names[1], models[id])
		return
	if profile.id in ["el1", "el2"] and pending.card == "FOGG":
		var caster := int(pending.side)
		if models.has(caster): effects.play("BlueFog", {"Target": [models[caster]]})
		for id: int in pending.get("fog_targets", []):
			if not models.has(id): continue
			effects.play("CantAttack", {"Target": [models[id]]})
			# Both originals' CantAttack SOUN source follows this creature's Target.
			battle_audio.effect("CantAttack", models[id])
		return
	# Original EL1 Annihilation@ and EL2@ register a
	# Target/RedAnihilation per non-plane creature in side order, then
	# cue that side's *opposing* hero iff its total creature power is
	# positive. Empty armies register no named effect in either edition.
	if profile.id in ["el1", "el2"] and pending.card == "ANHL":
		for id: int in pending.get("annihilation_sites", []):
			if not models.has(id): continue
			effects.play("RedAnihilation", {"Target": [models[id]]})
			battle_audio.effect("RedAnihilation", models[id])
		return
	# EL1 RavagingHunger@ / CurseOfHunger@ and
	# EL2@ / @ register separate Target/Hunger sites
	# at positive-power creatures before dealing damage.
	# A generic cast otherwise requests one Hunger sound and leaves
	# an incorrect caster-bound effect on an empty battlefield.
	# Decontamination and Cleansing (both games) collect
	# the holders of the enchantments they removed and queue one
	# Target/Disenchant at each; nothing at all when nothing was removed.
	if profile.id in ["el1", "el2"] and pending.card in ["DECN", "CLSN"]:
		for id: int in pending.get("cleanse_holders", []):
			if not models.has(id): continue
			effects.play("Disenchant", {"Target": [models[id]]})
			battle_audio.effect("Disenchant", models[id])
		return
	# The original Blast (OBLS) plays Disenchant at its target only when the
	# latest enchantment there can be removed, and OuterBlast only when the
	# target is Pale; a plain creature without enchantments gets neither.
	if profile.id == "el2" and pending.card == "OBLS":
		var id := int(pending.target)
		if not models.has(id): return
		if pending.get("cleanse_holders", []).has(id):
			effects.play("Disenchant", {"Target": [models[id]]})
			battle_audio.effect("Disenchant", models[id])
		if pending.get("pale_target", false):
			effects.play("OuterBlast", {"Target": [models[id]]})
			battle_audio.effect("OuterBlast", models[id])
		return
	# The Pale Hammer (OCLV): OutplaneSpellDeath at a Pale creature it
	# destroys; an ordinary creature is recalled as Unsummon recalls it,
	# BlueDeath as it leaves and Draw at the hero its card goes back to.
	if profile.id == "el2" and pending.card == "OCLV":
		var id := int(pending.target)
		if pending.get("pale_target", false):
			var victim: Variant = models.get(id, pending.get("hammer_figure"))
			if is_instance_valid(victim):
				effects.play("OutplaneSpellDeath", {"Target": [victim]})
				battle_audio.effect("OutplaneSpellDeath", victim)
			return
		if not pending.has("return_owner"): return
		var owner := int(pending.return_owner)
		if models.has(id):
			effects.play("BlueDeath", {"Target": [models[id]]})
			battle_audio.effect("BlueDeath", models[id])
		if models.has(owner):
			effects.play("Draw", {"Target": [models[owner]]})
			battle_audio.effect("Draw", models[owner])
		_remove_model(id)
		return
	# The Pale Ripple (ORPL): both originals play OuterRipple once, bound to
	# no figure (a whole-field effect), whether or not any creature is in
	# the Colourless Plane; then the 3 damage at each creature there, and
	# the +1/+1's PosAttack, PosDefence and PosRune at each of the
	# caster's creatures in the Ether, which alone gain it.
	if profile.id == "el2" and pending.card == "ORPL":
		effects.play("OuterRipple", {})
		battle_audio.effect("OuterRipple")
		var buffed: Array = []
		for id: int in pending.get("ripple_buffed", []):
			if models.has(id): buffed.append(id)
		for name: String in ["PosAttack", "PosDefence", "PosRune"]:
			if buffed.is_empty(): break
			battle_audio.effect(name, models[buffed[0]])
			for id: int in buffed: _figure_effect(name, id)
		return
	if profile.id in ["el1", "el2"] and pending.card in ["CRHG", "RVHG"]:
		for id: int in pending.get("hunger_sites", []):
			if not models.has(id): continue
			effects.play("Hunger", {"Target": [models[id]]})
			# Both originals attach Hunger's sound to each living victim.
			battle_audio.effect("Hunger", models[id])
		return
	# Both originals' DepressGasEnchantment cast sites (EL1,
	# EL2) register BlackDepressGas and a NegRune at the caster.
	# Creature callbacks (EL1, EL2) register a Target
	# NegAttack and NegRune for each affected creature as it loses power.
	# Generic targetless playback wrongly collapses those into one pair
	# at the casting hero, even with no figures in the battle.
	# Bound to initial cast only; future aura recalculation/arrival cues
	# are not inferred here. Original -2 rules and saves remain untouched.
	if profile.id in ["el1", "el2"] and pending.card == "DPGS":
		var caster := int(pending.side)
		if models.has(caster):
			for effect: String in ["BlackDepressGas", "NegRune"]:
				effects.play(effect, {"Target": [models[caster]]})
				if effect == "BlackDepressGas":
					battle_audio.effect(effect, models[caster])
				else:
					battle_audio.effect(effect)
		for creature: Dictionary in duel.creatures.values():
			var id := int(creature.id)
			if not models.has(id) or duel.has_flag(id, "NoAffect"): continue
			for effect: String in ["NegAttack", "NegRune"]:
				effects.play(effect, {"Target": [models[id]]})
				battle_audio.effect(effect)
		return
	# Original DrowsyGasEnchantment (EL1, EL2)
	# queues caster-bound BlackDrowsyGas/NegRune. Creature callbacks
	# (EL1, EL2) queue a
	# separate NegAttack/NegRune per living figure. Unlike DPGS, DRGS
	# changes power for NoAffect creatures in the current original-backed
	# rule, so the initial-cast creature cues cover them too. Later aura
	# arrivals/recounts/removals are not inferred from this cast path.
	if profile.id in ["el1", "el2"] and pending.card == "DRGS":
		var caster := int(pending.side)
		if models.has(caster):
			for effect: String in ["BlackDrowsyGas", "NegRune"]:
				effects.play(effect, {"Target": [models[caster]]})
				if effect == "BlackDrowsyGas":
					battle_audio.effect(effect, models[caster])
				else:
					battle_audio.effect(effect)
		for creature: Dictionary in duel.creatures.values():
			var id := int(creature.id)
			if not models.has(id): continue
			for effect: String in ["NegAttack", "NegRune"]:
				effects.play(effect, {"Target": [models[id]]})
				battle_audio.effect(effect)
		return
	# Original EL1 FrenzyGasEnchantment@ / creature callback@
	# and EL2@ / @ bind BlackFrenzyGas/NegRune to the
	# casting hero and NegDefence/NegRune to each eligible creature.
	# Follow the existing NoAffect defence rule; later aura transitions
	# are not inferred from this initial-cast path.
	if profile.id in ["el1", "el2"] and pending.card == "FRGS":
		var caster := int(pending.side)
		if models.has(caster):
			for effect: String in ["BlackFrenzyGas", "NegRune"]:
				effects.play(effect, {"Target": [models[caster]]})
				if effect == "BlackFrenzyGas":
					battle_audio.effect(effect, models[caster])
				else:
					battle_audio.effect(effect)
		for creature: Dictionary in duel.creatures.values():
			var id := int(creature.id)
			if not models.has(id) or duel.has_flag(id, "NoAffect"): continue
			for effect: String in ["NegDefence", "NegRune"]:
				effects.play(effect, {"Target": [models[id]]})
				battle_audio.effect(effect)
		return
	# Original EL2 Enlightenment@- returns before either
	# Target/Discard or Target/Draw when the hand
	# contains no other card. Positive counts play each effect once at caster.
	if profile.id == "el2" and pending.card == "ENLH" and int(pending.get("enlightenment_count", -1)) == 0:
		return
	if profile.id == "el2" and pending.card == "ENFR":
		for hero in 2:
			if not models.has(hero): continue
			for effect: String in EffectTable.cast_effects(profile.id, pending.card):
				effects.play(effect, {"Target": [models[hero]]})
				battle_audio.effect(effect, models[hero])
		return
	# Both WarBanner enchantments apply PosEnchantment to their hero and
	# PosAttack/PosDefence to each non-exempt creature with positive kin.
	# EL1:; EL2:.
	# The original counts same-race creatures on both armies.
	if profile.id in ["el1", "el2"] and pending.get("artifact", false) and pending.card == "WRBN":
		var hero := int(pending.side)
		if models.has(hero): effects.play("PosEnchantment", {"Target": [models[hero]]})
		var exempt: Array = []
		for enchantment: Dictionary in duel.heroes[hero].enchantments:
			if enchantment.card == "WRBN": exempt = enchantment.get("exempt", [])
		for creature: Dictionary in duel.creatures.values():
			var id := int(creature.id)
			if not models.has(id) or exempt.has(id) or duel._kin(creature) <= 0: continue
			effects.play("PosAttack", {"Target": [models[id]]})
			effects.play("PosDefence", {"Target": [models[id]]})
			battle_audio.effect("PosAttack")
			battle_audio.effect("PosDefence")
		return
	# StrengthOfTheWoodsEnchantment: the hero takes PosEnchantment (EL1
	# EL2); the ally-only modifier callback (EL1,
	# EL2) binds PosAttack and PosRune to each of that hero's
	# creatures.
	if profile.id in ["el1", "el2"] and pending.card == "STWO":
		var owner := int(pending.side)
		if models.has(owner): effects.play("PosEnchantment", {"Target": [models[owner]]})
		for creature: Dictionary in duel.army(owner):
			var id := int(creature.id)
			if not models.has(id): continue
			for name: String in ["PosAttack", "PosRune"]:
				effects.play(name, {"Target": [models[id]]})
		return
	# Fatal Disease (#366): its attach callback plays nothing at the hero;
	# the per-creature callback plays GreenFatalDesease at each creature it
	# stops: in the first game the opponent's, in the second every creature.
	if pending.has("disease_army"):
		for id: int in pending.disease_army:
			if models.has(id): effects.play("GreenFatalDesease", {"Target": [models[id]]})
		return
	# The army enchantments of both games (#332, #366) work the same way: the
	# attach callback plays PosEnchantment on the caster's hero (Assault, a
	# sorcery, its PosSorcery), and the per-creature modifier callback, which
	# only passes creatures under that hero's control, plays the stat cues on
	# each of them. Played as a generic cast, they all piled up on the hero.
	if _effect_cast_is_army_aura(pending):
		var names: Array = EffectTable.cast_effects(profile.id, pending.card)
		var hero := int(pending.side)
		if models.has(hero) and not names.is_empty(): effects.play(names[0], {"Target": [models[hero]]})
		for id: int in pending.get("aura_army", []):
			if not models.has(id): continue
			for name: String in names.slice(1):
				effects.play(name, {"Target": [models[id]]})
		return
	# DominantRodEnchantment: the hero takes PosEnchantment (EL1,
	# EL2), and its ally-only modifier callback (EL1,
	# EL2) binds the three stat cues to each creature under that
	# hero's control, not to the hero.
	if profile.id in ["el1", "el2"] and pending.card == "DMRD":
		var hero := int(pending.side)
		if models.has(hero): effects.play("PosEnchantment", {"Target": [models[hero]]})
		for creature: Dictionary in duel.army(hero):
			var id := int(creature.id)
			if not models.has(id): continue
			for name: String in ["PosAttack", "PosDefence", "PosRune"]:
				effects.play(name, {"Target": [models[id]]})
		return
	# Both PouchOfDustEnchantment callbacks (EL1,
	# EL2) queue Target-bound CantAttack and NegRune for
	# creatures across both armies, not for the casting hero.
	if profile.id in ["el1", "el2"] and pending.card == "PCDU":
		for creature: Dictionary in duel.creatures.values():
			var id := int(creature.id)
			if not models.has(id): continue
			effects.play("CantAttack", {"Target": [models[id]]})
			effects.play("NegRune", {"Target": [models[id]]})
		return
	# RodOfDefence: the cast (EL1, EL2) plays PosSorcery
	# on the defending hero; RodOfDefenceEnchantment's modifier callback
	# (EL1, EL2) attaches its +3 health cues to each
	# that hero's creatures (including different races). A generic
	# targetless cast otherwise puts all three on the hero.
	if profile.id in ["el1", "el2"] and pending.get("artifact", false) and pending.card == "RDDF":
		var hero := int(pending.side)
		if models.has(hero): effects.play("PosSorcery", {"Target": [models[hero]]})
		for creature: Dictionary in duel.army(hero):
			var id := int(creature.id)
			if not models.has(id): continue
			effects.play("PosDefence", {"Target": [models[id]]})
			effects.play("PosRune", {"Target": [models[id]]})
		return
	# Steal Reality transfers a channel from the opposing hero to the caster,
	# then marks the donor and recipient with separate runes.
	if pending.card == "LQRL":
		var caster := int(pending.side)
		var donor := 1 - caster
		if models.has(caster) and models.has(donor):
			effects.play("DrainMana", {"Start": [models[donor]], "Finish": [models[caster]]})
			effects.play("NegRune", {"Target": [models[donor]]})
			effects.play("PosRune", {"Target": [models[caster]]})
		return
	# Both originals' Powertap (EL1, EL2) drains the
	# opposing hero: Start is the donor, Finish the caster. Their Target
	# runes mark the gained ether on the caster and lost ether on the donor.
	# Generic targetless casts otherwise collapse all three at the caster.
	if profile.id in ["el1", "el2"] and pending.card == "PWTP":
		var caster := int(pending.side)
		var donor := 1 - caster
		if models.has(caster) and models.has(donor):
			effects.play("DrainMana", {"Start": [models[donor]], "Finish": [models[caster]]})
			effects.play("PosRune", {"Target": [models[caster]]})
			effects.play("NegRune", {"Target": [models[donor]]})
		return
	# EL1 plays all three Channel effects on release. EL2 plays the gains only
	# when the trade heals its opponent.
	if profile.id in ["el1", "el2"] and pending.card == "CHNL":
		var caster := int(pending.side)
		if profile.id == "el2":
			if int(pending.power) > 0: _figure_effect("LoseLife", caster)
			return
		if models.has(caster):
			effects.play("LoseLife", {"Target": [models[caster]]})
			effects.play("GainMana", {"Target": [models[caster]]})
		if models.has(1 - caster):
			effects.play("GainLife", {"Target": [models[1 - caster]]})
		return
	# Both originals' Amnesia (EL1, EL2) loop both
	# hero records and queue a Discard Target cue for each, even when a
	# hand is empty. Only EL2 adds a caster Draw.
	# Generic targetless playback otherwise puts one Discard at caster.
	if profile.id in ["el1", "el2"] and pending.card == "AMNS":
		for hero in 2:
			if models.has(hero): effects.play("Discard", {"Target": [models[hero]]})
		if profile.id == "el2":
			var caster := int(pending.side)
			if models.has(caster): effects.play("Draw", {"Target": [models[caster]]})
		return
	# Both originals' Repair (EL1, EL2) binds
	# PosSorcery/Draw to the caster, but BlackDamage to 1 - side.
	# The generic graveyard-target cast collapsed all three onto the caster.
	if profile.id in ["el1", "el2"] and pending.card == "REPR":
		var caster := int(pending.side)
		var opponent := 1 - caster
		if models.has(caster) and models.has(opponent):
			effects.play("PosSorcery", {"Target": [models[caster]]})
			effects.play("BlackDamage", {"Target": [models[opponent]]})
			effects.play("Draw", {"Target": [models[caster]]})
		return
	# Both originals' BodyExchange cast cues have separate target points:
	# EL1 --; EL2 -
	# -. PosSorcery belongs to the casting hero; BlackDamage
	# to the sacrificed live creature, not the returned graveyard creature.
	# The generic two-target cast incorrectly puts both on the sacrifice.
	if profile.id in ["el1", "el2"] and pending.card == "BDEX":
		var caster := int(pending.side)
		var sacrificed := int(pending.target)
		if models.has(caster): effects.play("PosSorcery", {"Target": [models[caster]]})
		if models.has(sacrificed): effects.play("BlackDamage", {"Target": [models[sacrificed]]})
		return
	# Both original Cannibalism casts (EL1, EL2) queue
	# RedDamage at the sacrificed creature (EL1, EL2)
	# and GainLife at its casting hero (EL1, EL2).
	# The generic target-only cast wrongly places the heal at the victim.
	if profile.id in ["el1", "el2"] and pending.card == "CNBL":
		var sacrificed := int(pending.target)
		var caster := int(pending.side)
		if models.has(sacrificed): effects.play("RedDamage", {"Target": [models[sacrificed]]})
		if models.has(caster): effects.play("GainLife", {"Target": [models[caster]]})
		return
	# Both originals' Polymorph casts bind RedDamage to the destroyed
	# creature and GainLife to the hero whose health is set, the caster
	# (#425). The generic target-only cast put the heal on the creature.
	if profile.id in ["el1", "el2"] and pending.card == "PLMR":
		var victim := int(pending.target)
		var caster := int(pending.side)
		if models.has(victim): effects.play("RedDamage", {"Target": [models[victim]]})
		if models.has(caster): effects.play("GainLife", {"Target": [models[caster]]})
		return
	# Both original Reanimate callbacks bind PosSorcery to the caster and
	# BlackDamage to the opposing hero.
	if pending.card == "JRRG":
		var caster := int(pending.side)
		var victim := 1 - caster
		if models.has(caster): effects.play("PosSorcery", {"Target": [models[caster]]})
		if models.has(victim): effects.play("BlackDamage", {"Target": [models[victim]]})
		return
	# Tap Life in both originals (EL1, EL2):
	# DrainLife starts at the damaged opponent and finishes at the caster.
	# PosRune marks the recipient, NegRune the donor; a nonpositive hit
	# never creates them (X=0 and Feedback are both visually silent).
	if profile.id in ["el1", "el2"] and pending.card == "TPLF":
		var caster := int(pending.side)
		var victim := 1 - caster
		if int(pending.power) > 0 and bool(pending.tap_life_landed) and models.has(caster) and models.has(victim):
			effects.play("DrainLife", {"Start": [models[victim]], "Finish": [models[caster]]})
			effects.play("PosRune", {"Target": [models[caster]]})
			effects.play("NegRune", {"Target": [models[victim]]})
		return
	# EL1 Unsummon / Lesser Unsummon and EL2
	# Unsummon / Lesser Unsummon create two distinct Target effects:
	# BlueDeath on the departing creature, Draw on its owner.
	if profile.id in ["el1", "el2"] and pending.card in ["UNSM", "LSUS"]:
		if not pending.has("return_owner"): return
		var creature := int(pending.target)
		var owner := int(pending.return_owner)
		if models.has(creature): effects.play("BlueDeath", {"Target": [models[creature]]})
		if models.has(owner): effects.play("Draw", {"Target": [models[owner]]})
		_remove_model(creature)
		return
	# Trade in both originals: EL1 / EL2 bind separate
	# GreenDamage Targets to the sacrificed and second creature, followed
	# by GainLife at the second creature's current controller. Gameplay,
	# cost, health, creature removal and save state remain synchronous.
	if profile.id in ["el1", "el2"] and pending.card == "TRAD":
		for victim: int in [int(pending.target), int(pending.get("second", -1))]:
			if models.has(victim): effects.play("GreenDamage", {"Target": [models[victim]]})
		var owner := int(pending.get("beneficiary", -1))
		if models.has(owner): effects.play("GainLife", {"Target": [models[owner]]})
		return
	# Both originals' Carnivorous bind GreenDamage to the eaten
	# creature, GainLife (then, in the second game, Draw) to the caster,
	# and another GreenDamage to the opposing hero only when the eaten
	# creature's power was > 0 (#424). State destruction/heal/draw stay
	# synchronous.
	if profile.id in ["el1", "el2"] and pending.card == "CANV":
		var meal := int(pending.target)
		var caster := int(pending.side)
		if models.has(meal): effects.play("GreenDamage", {"Target": [models[meal]]})
		if models.has(caster):
			effects.play("GainLife", {"Target": [models[caster]]})
			if profile.id == "el2": effects.play("Draw", {"Target": [models[caster]]})
		if int(pending.get("devour_power", 0)) > 0 and models.has(1 - caster):
			effects.play("GreenDamage", {"Target": [models[1 - caster]]})
		return
	# EL1 FuryOfNature@: unconditional Target/GreenForceNature
	#  at the caster; Target/GreenDamage only
	# after a positive attempted-hit count at the attacking
	# hero, including defence-phase casts. Do not borrow EL2's Draw cue.
	if profile.id == "el1" and pending.card == "FRNT":
		var caster := int(pending.side)
		var attacker := int(pending.get("fury_attacker", duel.attacker))
		if models.has(caster):
			effects.play("GreenForceNature", {"Target": [models[caster]]})
		if int(pending.get("fury_attempts", 0)) > 0 and models.has(attacker):
			effects.play("GreenDamage", {"Target": [models[attacker]]})
			battle_audio.effect("GreenDamage")
		return
	# EL2 FuryOfNature@ first registers GreenForceNature;
	# - then counts actually destroyed creatures.
	# After the draw loop, - registers exactly one
	# opponent-bound Draw cue when that count is positive.
	if profile.id == "el2" and pending.card == "FRNT":
		var caster := int(pending.side)
		var receiver := int(pending.get("fury_recipient", 1 - caster))
		if models.has(caster):
			effects.play("GreenForceNature", {"Target": [models[caster]]})
		if int(pending.get("fury_deaths", 0)) > 0 and models.has(receiver):
			effects.play("Draw", {"Target": [models[receiver]]})
			battle_audio.effect("Draw")
		return
	# EL1 Firestorm@ and EL2@ both skip effect sites
	# for X=0: positive X starts one caster wave, then RedDamage per
	# opposing creature. Only EL2 adds caster LoseMana after channels.
	# The former generic cast collapsed named effects onto the caster.
	if profile.id in ["el1", "el2"] and pending.card == "FRST":
		if int(pending.power) <= 0: return
		var caster := int(pending.side)
		if models.has(caster):
			effects.play("RedFireWave", {"Start": [models[caster]]})
			battle_audio.effect("RedFireWave", models[caster])
		for id: int in pending.get("firestorm_targets", []):
			if not models.has(id): continue
			effects.play("RedDamage", {"Target": [models[id]]})
			# Both editions' original Firestorm callbacks register the per-creature
			# Target/RedDamage sound; use the live model for the first SOUN key.
			battle_audio.effect("RedDamage", models[id])
		if profile.id == "el2" and bool(pending.get("firestorm_loss", false)) and models.has(caster):
			effects.play("LoseMana", {"Target": [models[caster]]})
			battle_audio.effect("LoseMana", models[caster])
		return
	# EL1 FireWave@ registers Start/RedFireWave,
	# then one creature Target/RedDamage in its nonempty
	# victim loop; EL2 has the same sites.
	# Empty/friendly-only armies still have the caster wave, but no
	# invented RedDamage on the caster (unlike Firestorm's X guard).
	if profile.id in ["el1", "el2"] and pending.card == "FRWA":
		var caster := int(pending.side)
		if models.has(caster):
			effects.play("RedFireWave", {"Start": [models[caster]]})
			battle_audio.effect("RedFireWave", models[caster])
		for id: int in pending.get("fire_wave_targets", []):
			if not models.has(id): continue
			effects.play("RedDamage", {"Target": [models[id]]})
			# Other/unbound and Firestorm RedDamage calls remain unchanged.
			battle_audio.effect("RedDamage", models[id])
		return
	# Both LightningStorms iterate both armies in original order.
	# EL1@ and EL2@ queue RedLightning per struck figure;
	# successful RLSS rescue instead grants +3/+3 and queues three positive
	# Target effects (EL1@, EL2@).
	# No board and failed/absent mastery have no fabricated caster cues.
	if profile.id in ["el1", "el2"] and pending.card == "LGST":
		for site: Dictionary in pending.get("lightning_sites", []):
			var id := int(site.target)
			if not models.has(id): continue
			var names: Array = ["PosAttack", "PosDefence", "PosRune"] if site.blessed else ["RedLightning"]
			for name: String in names:
				effects.play(name, {"Target": [models[id]]})
				# Both originals bind Lightning Storm's RedLightning SOUN to
				# this actual victim, not the caster or global effect origin.
				if name == "RedLightning":
					battle_audio.effect(name, models[id])
				else:
					battle_audio.effect(name)
		return
	# EL1 WindsOfFlame@ and EL2@ both return before
	# these effects at X=0. For positive X the original loop queues Fireball with the
	# caster's Start and that figure's Finish, followed by FireballExpl
	# at the same figure's Finish. Grounded/empty fields queue no pair.
	# Popadanie@39 delays only the hit presentation, not damage rules.
	if profile.id in ["el1", "el2"] and pending.card == "WNFL":
		if int(pending.power) <= 0: return
		var caster := int(pending.side)
		if not models.has(caster): return
		for id: int in pending.get("winds_flame_targets", []):
			if not models.has(id): continue
			effects.play("Fireball", {"Start": [models[caster]], "Finish": [models[id]]})
			battle_audio.effect("Fireball")
			effects.play("FireballExpl", {"Finish": [models[id]]})
			battle_audio.effect("FireballExpl", models[id])
		return
	# EL1 Supernova@ skips its only RedSuperNova site for
	# X=0; positive X queues one untargeted effect before damage.
	# EL2's later channel-loss callback is separate.
	if profile.id == "el1" and pending.card == "SNOV":
		if bool(pending.get("supernova_global", false)):
			effects.play("RedSuperNova", {})
			battle_audio.effect("RedSuperNova")
		return
	# EL2 Supernova@ has no visual registrations at X=0.
	# Positive X registers one untargeted RedSuperNova screen effect
	# then a Target/LoseMana at its paying caster
	# after the one-channel deduction, not at every
	# creature damaged by its all-armies shock.
	if profile.id == "el2" and pending.card == "SNOV":
		if int(pending.power) <= 0: return
		effects.play("RedSuperNova", {})
		battle_audio.effect("RedSuperNova")
		var caster := int(pending.side)
		if bool(pending.get("supernova_loss", false)) and models.has(caster):
			effects.play("LoseMana", {"Target": [models[caster]]})
			battle_audio.effect("LoseMana")
		return
	# EL2 Stone Skin, Energy Barrier and Lifeguard: the creature enchantment's
	# apply (STSK) queues Target/PosRune and the card's own effect,
	# the hero enchantment's attach (STSK) only Target/PosEnchantment.
	if profile.id == "el2" and pending.card in WARD_CARDS:
		var holder := int(pending.target)
		if models.has(holder):
			for name: String in _ward_effects(String(pending.card), holder):
				effects.play(name, {"Target": [models[holder]]})
		return
	# The original callbacks visit both heroes for Ether Breeze and Ether Storm
	# (until the second game's update 1.03 made them creature enchantments).
	if pending.card in ["MNBR", "MNST"] and profile.id != "el2":
		for hero in 2:
			_figure_effect("GainMana", hero)
		return
	# Catastrophe anchors its single eruption and flash at the caster.
	if pending.card == "CTST":
		_figure_effect("RedCatstrophe", int(pending.side))
		return
	var recipients: Array = [pending.target] if int(pending.target) >= 0 else pending.affected
	var targets: Array = []
	for id: int in recipients:
		if models.has(id): targets.append(models[id])
	# A cast with no recipient uses the caster. A removed recipient keeps
	# its point unbound, so its effect cannot jump to another figure.
	if recipients.is_empty() and models.has(pending.side): targets.append(models[pending.side])
	effects.cast(String(pending.card), {"Start": [models.get(pending.side)], "Target": targets})

## Army enchantments whose cast effects split between the caster's hero (the
## first) and each creature it controls (the rest): Endurance of the Woods,
## Jyhad, Haste, Vitality, Dominancy, Assault, Immolation, Blockade and
## Crystal Ball. Strength of the Woods has its own branch in both games.
## The first game registers them the same way (#366).
const ARMY_AURA_CUES := {"el1": ["ENWO", "JYHD", "HAST", "VTLY", "DOMN", "ASLT", "IMML", "BLKD", "CRBL"],
	"el2": ["ENWO", "JYHD", "HAST", "VTLY", "DOMN", "ASLT", "IMML", "BLKD", "CRBL"]}

func _effect_cast_is_army_aura(pending: Dictionary) -> bool:
	return not pending.get("artifact", false) and pending.has("aura_army") and ARMY_AURA_CUES.get(profile.id, []).has(String(pending.card))

## Creatures controlled by `side` as the event `data` was stamped (the live
## army when it carries no stamp).
func _army_at(data: Dictionary, side: int) -> Array[int]:
	var out: Array[int] = []
	var listed: Dictionary = data.get("shown", {}).get("creatures", {})
	if listed.is_empty():
		for c: Dictionary in duel.army(side): out.append(int(c.id))
		return out
	for id: int in listed:
		if id >= 2 and int(listed[id].owner) == side: out.append(id)
	return out

## EL2 enchantments with a creature and a hero form (Stone Skin, Energy
## Barrier, Lifeguard) and the effects each form starts on its holder.
const WARD_CARDS := {"STSK": "StoneSkin", "ENBR": "EnergyBarrier", "LFGR": "Lifeguard"}

static func _ward_effects(card: String, holder: int) -> Array[String]:
	if holder < 2: return ["PosEnchantment"]
	return ["PosRune", String(WARD_CARDS[card])]

func _auto_camera_on() -> bool:
	return auto_camera != null and camera != null and bool(settings.values.get("auto_camera", true))

## Close-ups for a resolved spell: the caster, then the creature(s) it touched.
## Sorcery whose camera event carries effect lengths: [main, extra] effects.
const CAMERA_CAST_LENGTH := {"PWTP": ["DrainMana"], "TPLF": ["DrainLife"], "FRWA": ["RedFireWave", "RedDamage"],
	"ZAPP": ["RedZap"], "COMT": ["RedComet", "RedComet"]}

## Cards whose camera kind differs from the one their rules suggest: the
## camera event each original sends for them (artifacts included).
const CAMERA_KIND := {
	"el1": {"ALST": "sorcery", "FOGG": "sorcery", "FDBK": "sorcery", "SMGS": "enchantment", "INCR": "enchantment",
		"LQRL": "enchantment", "MNFL": "enchantment", "GIFT": "enchantment", "BLNC": "enchantment", "JUST": "enchantment",
		"WRBN": "enchantment", "WNPZ": "enchantment", "RDCM": "enchantment", "RDIS": "enchantment", "DMRD": "enchantment", "RDDF": "enchantment"},
	"el2": {"ALST": "sorcery", "FOGG": "sorcery", "FDBK": "sorcery", "ESWS": "sorcery", "ELKS": "sorcery", "SMGS": "enchantment",
		"INCR": "enchantment", "LQRL": "enchantment", "MNFL": "enchantment", "GIFT": "enchantment", "BLNC": "enchantment", "JUST": "enchantment",
		"WRBN": "enchantment", "RDCM": "enchantment", "RDIS": "enchantment", "DMRD": "enchantment", "RDDF": "enchantment"}}
## Abilities that send a spell camera event, by the card granting them. The
## caster is the user's controlling hero; the figures are the user and its target.
const CAMERA_ABILITY_SORCERY := ["BEHD", "BHWR", "BLDG", "BROT", "CAFG", "CCLP", "ENRG", "FRBL", "GIFG", "GRDG", "GRFG", "KBSH", "LMWK", "MOBE",
	"MOTI", "ORSH", "RNST", "RPST", "RVHL", "RZMN", "SACR", "SEHL", "SPFG", "SPLK", "SWHL", "VBAT", "WLIF", "WLLV", "WLWD", "WZSP"]
const CAMERA_ABILITY := {
	"el1": {"sorcery": CAMERA_ABILITY_SORCERY, "enchantment": ["CMBN"]},
	"el2": {"sorcery": CAMERA_ABILITY_SORCERY + ["CTMN", "SWMN", "FMFI", "MLFI", "PHWL", "PTRS", "RFPT", "WLDT",
		"OUD1", "OUD2", "OUD3", "OUE1", "OUE2", "OUE3", "OUS1", "OUS2", "OUS3"], "enchantment": ["CMBN"]}}

## Ability camera figure lists other than the user and its target: the user
## alone, the user and its hero, the user and both heroes, the hero alone,
## none, the target alone, Burnout's sacrifice and second target, a halo
## (with both heroes only when ether moves), or every enemy creature the
## stones strike (the event comes before the damage).
const CAMERA_ABILITY_FIGURES := {"MOBE": "user", "MOTI": "user", "WLIF": "user", "WLLV": "user", "WLWD": "user", "WZSP": "user",
	"ORSH": "user_hero", "LMWK": "user_hero", "VBAT": "user_heroes", "CMBN": "hero", "RPST": "none", "SPLK": "target",
	"BROT": "targets", "RVHL": "halo", "SEHL": "halo", "SWHL": "halo", "RNST": "enemies"}

func _camera_targets(ids: Array, side: int) -> Array:
	# Heroes count as targets too (the original's flags tell hero from
	# creature); a creature brings its home slot.
	var targets: Array = []
	for id: int in ids:
		if not models.has(id): continue
		if id < 2: targets.append({"at": models[id].position, "side": id, "hero": true})
		else: targets.append({"at": models[id].position, "side": int(duel.entity(id).get("owner", side)), "slot": int(models[id].get_meta("slot", 0)), "card": String(duel.entity(id).get("card", ""))})
	return targets

## Close-ups for a used ability that sends a camera event in the original.
func _auto_ability(data: Dictionary) -> void:
	var source := int(data.get("source", data.side))
	if not _auto_camera_on() or not CAMERA_ABILITY.has(profile.id): return
	var card := _shown_ability_card(data)
	var kind := ""
	for k: String in CAMERA_ABILITY[profile.id]:
		if card in CAMERA_ABILITY[profile.id][k]: kind = k
	if kind.is_empty(): return
	var side := source if source < 2 else int(duel.entity(source).get("owner", data.side))
	var target := int(data.get("target", -1))
	var figures: Array = [] if source < 2 else [source]
	if target >= 0 and target != source and not CAMERA_ABILITY_FIGURES.has(card): figures.append(target)
	# Some lists hold other figures than the user and its target.
	match CAMERA_ABILITY_FIGURES.get(card, ""):
		"hero": figures = [side]
		"none": figures = []
		"target": figures = [target] if target >= 0 else []
		"targets": figures = [target, int(data.get("hit_target", -1))].filter(func(id: int) -> bool: return id >= 0)
		"user_hero": figures.append(side)
		"user_heroes": figures.append_array([1 - side, side])
		"halo":
			if int(duel.heroes[1 - side].mana) > 0: figures.append_array([1 - side, side])
		"enemies": figures = duel.army(1 - side).map(func(c: Dictionary) -> int: return int(c.id))
	# The Fireball hands the camera its flight and explosion lengths.
	var length := -1.0
	var extra := 0.0
	if card == "FRBL":
		length = ELCombatEffects.fx_frames(profile, "Fireball") * 0.033
		extra = ELCombatEffects.fx_frames(profile, "FireballExpl") * 0.033
	if not models.has(side): return
	auto_camera.cast(kind, side, models[side].position, _camera_targets(figures, side), _local_side(side),
		int(settings.values.get("auto_camera_dynamics", 50)), models[side].timing, length, extra)

## An enchantment's own camera request: a spell shot by the hero over the
## given figures (none for card returns, Barbed Souls' draw, a trap springing
## or Mana Thorns; the shielding creatures for Redirect; both heroes for
## Feedback and Ethereal Chain), or a fight shot at a hero Irritation kills.
func _auto_cue(data: Dictionary) -> void:
	var side := int(data.side)
	if not _auto_camera_on() or not models.has(side): return
	var dynamics := int(settings.values.get("auto_camera_dynamics", 50))
	if data.get("shot", "sorcery") == "fight": auto_camera.combat(side, models[side].position, dynamics)
	else: auto_camera.cast("sorcery", side, models[side].position, _camera_targets(data.get("figures", []), side), _local_side(side), dynamics, models[side].timing)

func _auto_cast(pending: Dictionary) -> void:
	if pending.is_empty() or not _auto_camera_on() or not models.has(pending.side): return
	var card := String(pending.card)
	var kind := "summon" if duel.is_summon(card) else ("enchantment" if ELCatalog.rule(profile, card).get("effect") == "enchant" else "sorcery")
	kind = CAMERA_KIND.get(profile.id, {}).get(card, kind)
	var figures: Array = [pending.target] if int(pending.target) >= 0 else pending.affected
	# Carnivorous with a meal that had power also strikes the opposing hero
	# (GreenDamage there, #424): the shots keep that hero in view as well.
	if profile.id in ["el1", "el2"] and card == "CANV" and int(pending.get("devour_power", 0)) > 0:
		figures = figures + [1 - int(pending.side)]
	var targets := _camera_targets(figures, int(pending.side))
	# Sorcery that hands the camera its effect's length (both games): the
	# effect's frames at 33 ms each, plus a second effect for Fire Wave and
	# Comet. Comet striking a hero it kills always shows that hero.
	var length := -1.0
	var extra := 0.0
	var forced := false
	if kind == "sorcery" and CAMERA_CAST_LENGTH.has(card):
		var pair: Array = CAMERA_CAST_LENGTH[card]
		length = ELCombatEffects.fx_frames(profile, String(pair[0])) * 0.033
		if pair.size() > 1: extra = ELCombatEffects.fx_frames(profile, String(pair[1])) * 0.033
		forced = card == "COMT" and int(pending.target) in [0, 1] and int(duel.heroes[int(pending.target)].health) <= 0
	auto_camera.cast(kind, int(pending.side), models[pending.side].position, targets, _local_side(int(pending.side)), int(settings.values.get("auto_camera_dynamics", 50)), models[pending.side].timing, length, extra, forced)

## The end of a battle, as both originals queue it: the
## fallen hero's death clip; then the winner's fanfare and camera and its
## victory clip; when that clip ends the battle is
## over (GameOver): a campaign battle returns to the map by itself, a duel
## round shows its result. Stages: "dying", "victory", "over".
var ending := {}

func _begin_ending(winner: int) -> void:
	var length := 0.0
	for side in 2:
		if side != winner and models.has(side): length = maxf(length, maxf(models[side].clip_seconds("udeath"), 0.0))
	# The game-over sound waits for the end of the cry.
	if _own_islander_fell(winner): length = maxf(length, battle_audio.cry_seconds)
	ending = {"winner": winner, "stage": "dying", "clock": 0.0, "length": length}
	_emote_ending(winner)
	ELCrashReport.trace("battle over: %s, round %d" % ["side %d wins" % winner if winner >= 0 else "draw", duel.round_number if duel != null else -1])

## True once the end sequence has played (or none is running).
func ending_over() -> bool:
	if not _ending_waiting.is_empty(): return false
	return ending.is_empty() or ending.stage == "over"

## The clip a winning hero celebrates with: its victory clip, else (as the
## originals fall back by clip code, EL2, EL1) its instant
## cast clip, else its attack clip; "" when it has none of them.
static func victory_clip(model: ELModel) -> String:
	for code: int in [0x38c0000, 0x1cc0000, 0x2880000]:
		var name := model.clip_for_code(code)
		if not name.is_empty(): return name
	for name: String in ["uvictory", "uinstant", "uattack"]:
		if model.has_clip(name): return name
	return ""

func _step_ending(delta: float) -> void:
	if ending.is_empty() or ending.stage == "over": return
	ending.clock += delta
	if ending.clock < float(ending.length): return
	if ending.stage == "dying":
		var winner := int(ending.winner)
		ending.stage = "victory"
		ending.clock = 0.0
		ending.length = 0.0
		# The player's own Evil Islands hero has fallen: that game's own sound
		# takes the place of the opponent's fanfare, and plays on past the battle.
		var mourned := _own_islander_fell(winner)
		if mourned:
			ELBattleAudio.IslandMusic.mourned = Time.get_ticks_msec()
			ending.fanfare = battle_audio.play_detached(ELBattleAudio.IslandMusic.GAME_OVER)
		if winner >= 0 and models.has(winner):
			var model: ELModel = models[winner]
			# The fanfare of the winner's colour, for a hero figure (he*) only.
			# Both originals end the battle (GameOver) when the winner's
			# victory clip ends, whatever the fanfare: it plays on, never cut,
			# past the battle's close.
			if String(model.template).begins_with("he") and not mourned:
				var fanfare := ELBattleAudio.victory_fanfare(profile, duel.heroes[winner])
				ending.fanfare = battle_audio.play_detached(fanfare)
				if float(ending.fanfare) > 0.0: ending.fanfare = minf(float(ending.fanfare), ELAudio.audible_length(ELAudio.sound(profile, fanfare)))
			# The winner camera follows the player's own win only (both originals).
			if _auto_camera_on() and _local_side(winner): auto_camera.victory(winner, model.position)
			var clip := victory_clip(model)
			if not clip.is_empty() and model.play(clip):
				battle_audio.unit(model, "victory")
				ending.clip = clip
				ending.length = maxf(model.clip_seconds(clip), 0.0)
		return
	ending.stage = "over"
	# GameOver: a campaign battle closes and the map fades back in.
	if _campaign_battle() != null and duel.phase == ELDuel.Phase.FINISHED: _close_campaign_battle()

func _own_islander_fell(winner: int) -> bool:
	if not profile is ELAllodsProfile or not (profile as ELAllodsProfile).has_sound(ELBattleAudio.IslandMusic.GAME_OVER): return false
	if winner >= 0 and _local_side(winner): return false
	for side in 2:
		if side != winner and _local_side(side) and models.has(side) and String(models[side].get_meta("sound_directory", "")).begins_with("island_"): return true
	return false

## A map battle that is over fades to black, and the map then fades in from
## the black (#329), in both games. The second game's after-battle step
## darkens the whole screen by 17 of 255 each mission tick (15 a second), so
## in 1 s; at full black it applies the battle's results (experience,
## trophies, the loser's removal) and fades the map in over 1000 ms. The
## first game's original switched straight back to the map; it takes the
## second game's fade too, so the two games end their battles alike. Online
## map battles keep their shared return.
const BATTLE_FADE_OUT_SECONDS := 1.0
var _battle_fade: ColorRect

## Every way a campaign battle ends (the last clip, a click past it, a
## surrender, a chapter outcome) returns to the map through here.
func _close_campaign_battle() -> void:
	if _battle_fade != null: return
	if _battle_lost_to_picture(): _lose_battle_to_picture()
	elif _battle_fades_out(): _fade_out_battle()
	else: _return_from_encounter()

func _battle_fades_out() -> bool:
	return campaign_view != null and not _strategic_battle()

## Second game: a battle not won by the player ends in the defeat picture,
## which fades in over the battle itself, without the fade to black (#462).
func _battle_lost_to_picture() -> bool:
	return _battle_fades_out() and campaign_view.state.map.profile.id == "el2" and campaign_view.state.outcome.is_empty() \
		and duel.phase == ELDuel.Phase.FINISHED and duel.winner != _battle_player_side(duel)

func _lose_battle_to_picture() -> void:
	var map := campaign_view
	if DisplayServer.get_name() != "headless": map.battle_frame = get_viewport().get_texture().get_image()
	_return_from_encounter()
	map.battle_frame = null
	# A loss that ends the chapter at once has no such picture.
	if map.visible and map.lose_battle == null: map.fade_in_after_battle()

func _fade_out_battle() -> void:
	_clear_battle_fade()
	set_process_unhandled_input(false)
	var layer := CanvasLayer.new()
	layer.name = "BattleFade"
	layer.layer = 100
	add_child(layer)
	var curtain := ColorRect.new()
	curtain.color = Color(0, 0, 0, 0)
	curtain.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(curtain)
	curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_battle_fade = curtain
	var fade := curtain.create_tween()
	fade.tween_property(curtain, "color:a", 1.0, BATTLE_FADE_OUT_SECONDS)
	fade.tween_callback(func() -> void:
		if _battle_fade != curtain: return
		_return_from_encounter()
		_clear_battle_fade())

func _clear_battle_fade() -> void:
	if _battle_fade == null: return
	_battle_fade.get_parent().queue_free()
	_battle_fade = null

## The first blow of a fight: the close-up the player's own attack
## declaration shot left for it, if any.
func _auto_fight(from: int, to: int, at := Vector3.INF) -> void:
	fight_shot = true
	if not _auto_camera_on() or from < 2 or not models.has(from) or not models.has(to): return
	auto_camera.first_blow(at)

## The fight a first-blow close-up showed is over: the declaration shot again
## at the attackers still on the field, then back to the player's view.
func _auto_fight_over() -> void:
	if auto_camera == null: return
	if auto_camera.replay.is_empty():
		# A declaration shot still waiting for a blow that was never shown.
		if not auto_camera.fight.is_empty(): auto_camera.release()
		return
	if not _auto_camera_on() or duel.phase == ELDuel.Phase.FINISHED:
		auto_camera.replay = {}
		return
	var middle := Vector3.ZERO
	var count := 0
	for id: int in declared_attackers:
		if duel.creatures.has(id) and models.has(id):
			middle += models[id].position
			count += 1
	auto_camera.fight_over(middle / count if count > 0 else Vector3.INF)

## The original's named camera effect (EL1, applied each frame
##  in every camera mode): the track's motion relative to its first
## key is added to whatever view is current, and it ends on its last key
## with nothing queued after it. Tremor1 moves at most a third of a unit.
func _start_shake(track := "Tremor1.cmf") -> void:
	var source: Dictionary = auto_camera.track(track) if auto_camera != null else {}
	if source.is_empty() or camera == null or source.positions.size() < 2: return
	camera_shake = {"track": source, "time": 0.0, "base": camera.global_transform, "applied": camera.global_transform}

func _step_shake(delta: float) -> void:
	if camera_shake.is_empty() or camera == null or (free_look != null and free_look.active): return
	# A view placed since the last frame is the new base; otherwise undo the offset.
	var base: Transform3D = camera_shake.base if camera.global_transform.is_equal_approx(camera_shake.applied) else camera.global_transform
	camera_shake.time += delta
	var source: Dictionary = camera_shake.track
	var frame: float = camera_shake.time * ELAutoCamera.RATE
	var last: int = source.positions.size() - 1
	if frame >= last:
		camera.global_transform = base
		camera_shake = {}
		return
	var i := int(frame)
	var weight := frame - i
	# Tracks are turned half round into this camera's frame (side-0 placement).
	var turn := Quaternion(Vector3.UP, PI)
	var first: Quaternion = source.rotations[0]
	var now: Quaternion = (source.rotations[i] as Quaternion).slerp(source.rotations[i + 1], weight)
	var offset: Vector3 = turn * ((source.positions[i] as Vector3).lerp(source.positions[i + 1], weight) - source.positions[0])
	var spin := turn * (now * first.inverse()) * turn.inverse()
	var shaken := Transform3D(Basis(spin) * base.basis, base.origin + offset)
	camera.global_transform = shaken
	camera_shake.base = base
	camera_shake.applied = shaken

func _step_auto_camera(delta: float) -> void:
	if auto_camera == null or camera == null or not auto_camera.active(): return
	var pose := auto_camera.step(delta)
	if pose.is_empty():
		_update_camera()
	elif pose.get("orbit", false):
		camera.fov = pose.fov
		_place_orbit()
	else:
		var lift := Vector3(0, FRAMED_HEIGHT, 0)
		var with: Array = pose.with.map(func(point: Vector3) -> Vector3: return point + lift)
		var at: Vector3 = ELAutoCamera.clear_of_frame(pose.position, pose.rotation, pose.fov, Vector2(camera.get_viewport().get_visible_rect().size), camera_safe_rect(), pose.anchor + lift, with)
		camera.global_transform = Transform3D(Basis(pose.rotation), at)
		camera.fov = pose.fov
		with.push_front(pose.anchor + lift)
		arena.clear_camera_view(at, pose.focus, with)

## The part of the battle screen (viewport pixels) not covered by the interface
## frame: the hero columns and corner pieces, the card rail and the top line,
## less a margin so a framed figure is seen whole rather than at the edge.
func camera_safe_rect() -> Rect2:
	var screen := Vector2(camera.get_viewport().get_visible_rect().size) if camera != null else Vector2.ZERO
	if hud_root == null or not hud_root.is_visible_in_tree(): return Rect2(Vector2.ZERO, screen).grow_individual(-screen.x * 0.08, -screen.y * 0.08, -screen.x * 0.08, -screen.y * 0.08)
	var to_screen := hud_root.get_global_transform_with_canvas()
	var size := hud_root.size
	var area := Rect2(to_screen * Vector2(95, 40), Vector2.ZERO).expand(to_screen * Vector2(size.x - 95, size.y - 120))
	return area.grow_individual(-area.size.x * 0.06, -area.size.y * 0.06, -area.size.x * 0.06, -area.size.y * 0.06)

## The card whose ability a character used: a hero's comes from the enchantment
## granting it, a creature's from its own card or the enchantment on it. Empty
## for artifacts and the shared pale-plane abilities.
func _ability_owner_card(source: int, key: String) -> String:
	if source < 2:
		if key.begins_with("artifact:"): return ""
		for e: Dictionary in duel.heroes[source].get("enchantments", []):
			if str(e.get("id", "")) == key.get_slice(":", 1): return String(e.card)
		return ""
	for card: String in ENCHANTMENT_ABILITIES:
		if ENCHANTMENT_ABILITIES[card] == key: return card
	var card := String(duel.entity(source).get("card", ""))
	if card.is_empty() or not duel.creatures.has(source): return ""
	for ability: Dictionary in duel.abilities(source):
		if ability.key == key: return "" if ability.get("pale", false) and String(ability.get("name", "")) != duel.ability_name(card) else card
	return ""

## The card whose ability an ability event shows, as noted when it was used.
func _shown_ability_card(data: Dictionary) -> String:
	if data.has("owner_card"): return String(data.owner_card)
	return _ability_owner_card(int(data.get("source", data.side)), String(data.ability))

## Whether figures play the summoning, instant and enchantment action clips
## (PlayAnimation 6, 7 and 8) a cast, an artifact or a creature ability asks
## for: both originals skip them all, for heroes and creatures alike, with
## the option Hide casting animations, and the clip's own sound with them.
func _action_clips_shown() -> bool:
	return not bool(settings.values.get("hide_cast", false))

## Abilities every pale creature shares, by remake key.
const PALE_COMMON_ABILITIES := ["dissipate", "sinister", "cruel", "fiendish", "mystic", "cryptic", "courtesy"]
## The hero effect each Pale devourer's kill adds (EffectTable.ABILITY).
const DEVOUR_GAINS := {"OUD1": "GainLife", "OUD2": "GainLife", "OUD3": "GainMana"}

## Effects and sounds of a used ability, drawn between the user and its target.
## Starts the user's action clip for a creature's ability (PlayAnimation 7
## in both originals) with its sound; true when the figure set off.
func _start_ability_action(data: Dictionary, source: int) -> bool:
	if not models.has(source): return false
	# Each common pale ability first queues its user's action animation:
	# Dissipation, Sinister, Cruel, Fiendish, Mystic, Cryptic Manifestation
	# and Final Courtesy.
	if profile.id == "el2" and data.ability in PALE_COMMON_ABILITIES:
		var user: ELModel = models[source]
		if _action_clips_shown() and user.has_clip("uinstant") and user.play("uinstant"):
			battle_audio.unit(user, "instant")
			return true
		return false
	var card := _shown_ability_card(data)
	if card.is_empty(): return false
	var started := false
	# The active creature actions listed below have original uinstant clips
	# and original source figure WAVs. Start only their successful live cues,
	# never passive powers or save-restored creatures.
	if ((profile.id == "el1" and card == "MNTS" and data.ability == "tap_target")
		or (profile.id == "el2" and card == "MNTS" and data.ability == "tap_target")
		or (profile.id == "el1" and card == "MTSC" and data.ability == "tap_walls")
		or (profile.id == "el2" and card == "MTSC" and data.ability == "tap_walls")
		or (profile.id in ["el1", "el2"] and card == "MTPT" and data.ability == "tap_race")
		or (profile.id == "el1" and card == "ORSH" and data.ability in ["ether", "orc_rite"])
		# Update 1.03 OrcShamanAbility also queues the
		# shaman's PlayAnimation 7 before its dispel.
		or (profile.id == "el2" and card == "ORSH" and data.ability in ["ether", "orc_rite"])
		or (profile.id == "el2" and card == "OUS1" and data.ability == "channel_ether")
		or (profile.id == "el2" and card == "OUS2" and data.ability == "ether_plea")
		or (profile.id == "el2" and card == "OUS3" and data.ability == "pale_heal")
		or (profile.id == "el2" and card == "OUD1" and data.ability == "pale_devour")
		or (profile.id == "el2" and card == "OUD2" and data.ability == "pale_devour")
		or (profile.id == "el2" and card == "OUD3" and data.ability == "pale_devour")
		# EL2 Enchanter1Ability@: only successful paid Absorb
		# of a real enchantment has the original EgipetBird action/WAV.
		or (profile.id == "el2" and card == "OUE1" and data.ability == "absorb")
		# EL2 Enchanter2Ability@: successful paid Weave copies an
		# enchantment and plays the genuine EgipetSnake living-source cue.
		or (profile.id == "el2" and card == "OUE2" and data.ability == "weave")
		# EL2 Enchanter3Ability@: successful paid Transpose dispels
		# the target enchantment into hand and animates its EgipetCrocodile source.
		or (profile.id == "el2" and card == "OUE3" and data.ability == "transpose")
		or (profile.id == "el1" and card == "SHSP" and data.ability == "rouse")
		or (profile.id == "el2" and card == "SHSP" and data.ability == "rouse")
		or (profile.id == "el1" and card == "CLSP" and data.ability == "recall_spirit")
		or (profile.id == "el1" and card == "LMMN" and data.ability == "recall_lamia")
		or (profile.id == "el1" and card == "PTRS" and data.ability == "dispel")
		or (profile.id == "el1" and card == "BHWR" and data.ability == "gaze")
		or (profile.id == "el1" and card == "BEHD" and data.ability == "gaze")
		or (profile.id == "el1" and card == "FMFI" and data.ability == "necromancy")
		or (profile.id == "el1" and card == "MLFI" and data.ability == "necromancy")
		or (profile.id == "el1" and card == "BUDG" and data.ability == "breath")
		or (profile.id == "el1" and card == "GRDG" and data.ability == "wall_break")
		or (profile.id == "el2" and card == "GRDG" and data.ability == "wall_break")
		or (profile.id == "el1" and card == "GRFG" and data.ability == "sting")
		or (profile.id == "el1" and card == "CCLP" and data.ability == "sting")
		or (profile.id == "el1" and card == "WZSP" and data.ability == "spirit_flight")
		or (profile.id == "el2" and card == "LMWK" and data.ability == "draw")
		or (profile.id == "el1" and card == "LMWK" and data.ability == "draw")
		or (profile.id in ["el1", "el2"] and card == "VBAT" and data.ability == "bat_drain")
		or (profile.id == "el1" and card == "RVHL" and data.ability == "siphon")
		or (profile.id == "el2" and card == "RVHL" and data.ability == "siphon")
		or (profile.id == "el1" and card == "SEHL" and data.ability == "siphon")
		or (profile.id == "el2" and card == "SEHL" and data.ability == "siphon")
		or (profile.id == "el1" and card == "SWHL" and data.ability == "siphon")
		or (profile.id == "el2" and card == "SWHL" and data.ability == "siphon")
		or (profile.id == "el1" and card == "BLDG" and data.ability == "slay")
		or (profile.id == "el2" and card == "BLDG" and data.ability == "slay")
		or (profile.id in ["el1", "el2"] and card == "RDDG" and data.ability == "breath")
		or (profile.id == "el2" and card == "BUDG" and data.ability == "breath")
		or (profile.id == "el1" and card == "AVMK" and data.ability == "shoot")
		or (profile.id in ["el1", "el2"] and card == "WNHR" and data.ability == "hunt")
		or (profile.id == "el2" and card == "AVMK" and data.ability == "shoot")
		or (profile.id == "el2" and card == "CCLP" and data.ability == "sting")
		or (profile.id == "el2" and card == "GRFG" and data.ability == "sting")
		or (profile.id == "el1" and card == "GIFG" and data.ability == "sting")
		or (profile.id == "el2" and card == "GIFG" and data.ability == "sting")
		or (profile.id == "el2" and card == "BEHD" and data.ability == "gaze")
		or (profile.id == "el2" and card == "BHWR" and data.ability == "gaze")
		or (profile.id == "el1" and card == "DMRT" and data.ability == "recall_rat")
		or (profile.id == "el2" and card == "DMRT" and data.ability == "recall_rat")
		or (profile.id == "el1" and card == "DRAT" and data.ability == "gnaw")
		or (profile.id == "el2" and card == "DRAT" and data.ability == "gnaw")
		or (profile.id == "el1" and card == "PRAT" and data.ability == "plague")
		or (profile.id == "el2" and card == "PRAT" and data.ability == "plague")
		or (profile.id == "el2" and card == "CLSP" and data.ability == "recall_spirit")
		or (profile.id == "el2" and card == "LMMN" and data.ability == "recall_lamia")
		or (profile.id == "el2" and card == "PTRS" and data.ability == "dispel")
		or (profile.id == "el2" and card == "FMFI" and data.ability == "necromancy")
		or (profile.id == "el2" and card == "MLFI" and data.ability == "necromancy")
		or (profile.id == "el2" and card == "WZSP" and data.ability == "spirit_flight")
		# Spitting and Carnivorous Fingus spores and the Reinforced Pteros gaze:
		# EL2 queue the action; EL1 plays
		# it for every successful creature ability.
		or (card in ["SPFG", "CAFG"] and data.ability == "spores")
		or (card == "RFPT" and data.ability == "disenchant")):
		var actor: ELModel = models[source]
		if _action_clips_shown() and actor.has_clip("uinstant") and actor.play("uinstant"):
			battle_audio.unit(actor, "instant")
			started = true
	# Wall of Lava, Wall of Hellfire and Wall of Wind (#318): both originals
	# queue the wall's action animation (PlayAnimation 7) ahead of its
	# PosAttack or PosDefence. Their figures have no instant clip, and the
	# originals' clip lookup falls back by code to the attack clip (as the
	# winner's celebration does, victory_clip), heard with its own sound; a
	# figure without either plays nothing.
	elif card in ["WLLV", "WLIF", "WLWD"] and data.ability in ["lava_power", "hellfire_health"] and _action_clips_shown():
		var wall: ELModel = models[source]
		for clip: String in ["uinstant", "uattack"]:
			if wall.has_clip(clip):
				if wall.play(clip):
					battle_audio.unit(wall, clip.trim_prefix("u"))
					started = true
				break
	# EI's casters and archers have one attack clip for every shot. The
	# Banshee's bolt and a crossbow's arrow leave on its impact frame.
	if data.ability in ["island_bolt", "island_bow"] and _action_clips_shown() and models[source].template.begins_with("island_") and models[source].play("uattack"):
		battle_audio.unit(models[source], "attack")
		started = true
	# Both editions' Kobold Shaman (cr206) has a 58-frame uinstant but no
	# figure instant.wav: it swings its staff without a sound of its own, and
	# its RedZap leaves the staff at the swing's impact frame.
	if card == "KBSH" and data.ability == "sting" and _action_clips_shown():
		var shaman: ELModel = models[source]
		if shaman.has_clip("uinstant") and shaman.play("uinstant"): started = true
	return started

## Abilities whose effects and results the second game hangs on the end of
## the user's action clip rather than its key frame: the Pale warlocks'
## ether, plea and healing, and Final Courtesy.
const ACTION_END_ABILITIES := {"el2": ["channel_ether", "ether_plea", "pale_heal", "courtesy"]}

## Seconds from now until the key moment of the action clip the ability's
## user has just started: its impact frame (the clip's end when it marks
## none, or for ACTION_END_ABILITIES).
func _ability_start(data: Dictionary, source: int) -> float:
	var actor: ELModel = models.get(source)
	if actor == null or not actor.playing: return 0.0
	var at := actor.clip_frames()
	if not ACTION_END_ABILITIES.get(profile.id, []).has(String(data.get("ability", ""))):
		var impact := int(actor.timing.get(actor.clip, {}).get("impact", -1))
		if impact >= 0 and impact < at: at = impact
	return maxf(0.0, (at - actor.frame) / (actor.fps * maxf(actor.speed, 0.01)))

func _ability_effects(data: Dictionary) -> void:
	var source := int(data.get("source", data.side))
	var side := int(data.side)
	# Common pale abilities have no owner card but three bind effects: Cruel
	#  streams PaleDrainLife from the Shifter (Start) to the creature
	# it destroys (Finish); Mystic streams PaleDrainEncantment
	# the enchantment's holder to the Enchanter; Final Courtesy
	# plays Draw at its owner's hero. Dissipation, Sinister, Fiendish and
	# Cryptic Manifestation have none.
	if profile.id == "el2" and source >= 2 and data.ability in ["cruel", "mystic", "courtesy"]:
		var target := int(data.get("target", -1))
		var name := {"cruel": "PaleDrainLife", "mystic": "PaleDrainEncantment", "courtesy": "Draw"}[data.ability] as String
		var binding := {}
		match data.ability:
			"cruel": if models.has(source) and models.has(target): binding = {"Start": [models[source]], "Finish": [models[target]]}
			"mystic": if models.has(source) and models.has(target): binding = {"Start": [models[target]], "Finish": [models[source]]}
			"courtesy": if models.has(side): binding = {"Target": [models[side]]}
		if not binding.is_empty():
			_sfx(name)
			if is_instance_valid(effects): _fx(name, binding)
		return
	var card := _shown_ability_card(data)
	if card.is_empty() or not models.has(source): return
	# Original EL1 SeaHaloAbility - registers DrainMana
	# only when ether moves: Start on the opposing donor hero,
	# Finish on the recipient hero. The zero-ether ability still
	# succeeds and rests its BlueHalo but skips this particle/audio cue.
	# River Halo and Swamp Halo share this code: the same guard and the same
	# donor-to-recipient hero binding.
	# The second game's halos bind the same way (River Halo,
	# skipped when no ether moves).
	if source >= 2 and card in ["SEHL", "RVHL", "SWHL"] and data.ability == "siphon":
		if int(duel.heroes[1 - side].mana) > 0 and models.has(1 - side) and models.has(side):
			_sfx("DrainMana")
			if is_instance_valid(effects):
				_fx("DrainMana", {"Start": [models[1 - side]], "Finish": [models[side]]})
		return
	# The successful ability event is synchronous, before target rest changes.
	# Patriarch cues only awake, non-sick enemies of the selected race.
	# Sick matches still pay/rest; EL2 excludes creatures in the Colourless Plane.
	if profile.id in ["el1", "el2"] and source >= 2 and card == "MTPT" and data.ability == "tap_race":
		var race := duel.race(int(data.target))
		for enemy: Dictionary in duel.army(1 - side):
			var target := int(enemy.id)
			if profile.id == "el2" and duel.in_plane(target): continue
			if not enemy.resting and not enemy.sick and duel.race(target) == race and models.has(target):
				_play_ability([["NegSorcery", "at"]], source, side, target, false)
		return
	# Both original Mantis Scribes select awake opposing Walls (EL1
	# –; EL2 –). Sick Walls still
	# pay/rest, but the original Target/NegSorcery is queued separately
	# for each awake non-sick Wall before the synchronous rest change.
	# A magic screen does not protect a non-targeted bystander.
	if profile.id in ["el1", "el2"] and source >= 2 and card == "MTSC" and data.ability == "tap_walls":
		for enemy: Dictionary in duel.army(1 - side):
			var target := int(enemy.id)
			if not enemy.resting and not enemy.sick and duel.race(target) == "Wall" and models.has(target):
				_play_ability([["NegSorcery", "at"]], source, side, target, false)
		return
	# Both original KoboldElderAbility callbacks (EL1 –,
	# EL2 –) bind Target/PosSorcery to each newly
	# readied allied Kobold, not the Elder. The event precedes untap.
	if profile.id in ["el1", "el2"] and source >= 2 and card == "KBEL" and data.ability == "rally":
		for ally: Dictionary in duel.army(side):
			var target := int(ally.id)
			if ally.card != "KBEL" and ally.resting and duel.race(target) == "Kobold" and models.has(target):
				_play_ability([["PosSorcery", "at"]], source, side, target, false)
		return
	# Vampire Bat's DrainLife follows the damage (bat_drain_cue).
	if card == "VBAT" and data.ability == "bat_drain": return
	var items := EffectTable.ability_effects(profile.id, card)
	# The first game on the second game's balance: the shaman's rite takes
	# the enchantment off (the second game's Disenchant; the first game has
	# no LoseMana for the channel), not the old rest's GainMana.
	if profile.id == "el1" and card == "ORSH" and data.ability == "orc_rite": items = [["Disenchant", "at"]]
	# The Pale Reaper, Destroyer and Slayer stream PaleDrainLife to their prey;
	# their hero's GainLife or GainMana waits for the kill (devour_gain_cue).
	if profile.id == "el2" and card in DEVOUR_GAINS and data.ability == "pale_devour":
		items = items.filter(func(item: Array) -> bool: return String(item[0]) != String(DEVOUR_GAINS[card]))
	if card == EffectTable.ILLUSION_CARD and data.has("grave"): items = EffectTable.illusion_effects(int(data.grave))
	# EL2 Burnout's first selection is the creature being sacrificed;
	# original - starts RedDamage there. The later
	# Fireball/FireballExpl points and their impact use the second
	# selection (onwards). EL1 presentation stays unchanged.
	var visual_target := int(data.get("target", -1))
	if profile.id == "el2" and card == "BROT": visual_target = int(data.get("hit_target", visual_target))
	# Fingus spores: the spit leaves at the action's key frame and, unless
	# the fingus mastery saves it, the fingus falls at that same moment.
	if source >= 2 and card in ["SPFG", "CAFG"] and data.ability == "spores":
		_play_ability(items, source, side, visual_target, true)
		return
	if profile.id == "el1" and card == "BROT":
		# The first game's Burnout: RedDamage on the sacrifice (skipped when
		# mastery spares it), then the Fireball flies from the sacrifice to
		# the second target and FireballExpl bursts there.
		var sacrifice: ELModel = models.get(int(data.target))
		var victim: ELModel = models.get(int(data.get("hit_target", -1)))
		if sacrifice != null and not data.get("spared", false):
			_sfx("RedDamage")
			if is_instance_valid(effects): _fx("RedDamage", {"Target": [sacrifice]})
		if sacrifice != null and victim != null:
			_sfx("Fireball")
			_sfx("FireballExpl", victim)
			if is_instance_valid(effects):
				_fx("Fireball", {"Start": [sacrifice], "Finish": [victim]})
				_fx("FireballExpl", {"Finish": [victim]})
	elif profile.id == "el2" and card == "OEXC":
		# OuterExchangeAbility: Start = the creature leaving the
		# Colourless Plane (first choice), Finish = the one entering it.
		var leaving: ELModel = models.get(int(data.target))
		var entering: ELModel = models.get(int(data.get("hit_target", -1)))
		_sfx("OuterExchange")
		if leaving != null and entering != null and is_instance_valid(effects):
			_fx("OuterExchange", {"Start": [leaving], "Finish": [entering]})
	elif profile.id == "el2" and card == "BROT":
		# Two different figure bindings in the original ability sequence:
		# its sacrifice glows, then the fireball flies to the damage victim.
		for item: Array in items:
			_play_ability([item], source, side, int(data.target) if String(item[0]) == "RedDamage" else visual_target, true)
	elif profile.id in ["el1", "el2"] and card == "RPST" and source == side:
		# The first game's StationAbility binds the same way (PosSorcery and
		# Draw at its own side, BlackDamage at 1 - side).
		# StationAbility: PosSorcery and Draw are Target-bound to
		# the casting hero; BlackDamage uses 1 - side.
		# The grave choice is not a figure. Generic playback placed all
		# three at the caster instead of showing the opposing hero's hit.
		for item: Array in items:
			_play_ability([item], source, side, 1 - side if String(item[0]) == "BlackDamage" else side, false)
	elif _drained_enchantment_arrival(data, source, _visual_delay) > 0.0:
		# The Spelleater, Spellweaver and Spellshifter: the drain streams
		# from the enchantment's holder to the user first; its Disenchant,
		# GainMana and Draw start once it has arrived (#384).
		var shown_delay := _visual_delay
		var arrival := _drained_enchantment_arrival(data, source, shown_delay) if is_inside_tree() and not _skipping_presentation else 0.0
		for item: Array in items:
			if String(item[0]) != "PaleDrainEncantment": _visual_delay = arrival
			_play_ability([item], source, side, visual_target, true)
			_visual_delay = shown_delay
	else:
		# Attach the own-edition first-key impact WAV source to that victim; leave the
		# separate Fireball projectile unpositioned. EL2's two later original-index
		# effect-name references have not been proven to request additional
		# simultaneous audio at ability start.
		var play := _play_ability.bind(items, source, side, visual_target, true,
			profile.id in ["el1", "el2"] and card == "FRBL",
			profile.id == "el2" and ((card == "ORSH" and data.ability == "ether")
				or (card == "OUS1" and data.ability == "channel_ether")))
		play.call()

## When a creature ability's effect strikes its target, counted from the
## action's key moment, where the effect starts: by default at the
## effect's own hit marker. These shots instead strike as they leave
## ("launch": the Kobold Shaman's RedZap, as the originals' Zap hangs its
## damage on the effect's start) or once the effect has played out
## ("finish").
const ABILITY_LANDINGS := {
	"el1": {"KBSH": ["sting", "launch"]},
	"el2": {"KBSH": ["sting", "launch"], "CCLP": ["sting", "finish"], "BLDG": ["slay", "launch"],
		"GRDG": ["wall_break", "launch"], "WNHR": ["hunt", "finish"]},
}

func _ability_landing(card: String, ability: String) -> float:
	var shot: Array = ABILITY_LANDINGS.get(profile.id, {}).get(card, [])
	if not shot.is_empty() and String(shot[0]) == ability:
		match String(shot[1]):
			"launch": return 0.0
			"finish":
				var items := EffectTable.ability_effects(profile.id, card)
				return ELCombatEffects.fx_frames(profile, String(items[0][0])) / ELParticleFile.FPS if not items.is_empty() else 0.0
	if profile is ELAllodsProfile and EffectTable.Islands.ABILITIES_EI.has(card): return ELCombatEffects.ability_hit_delay(profile, card)
	# The first game's creature effects keep their start, except the giant
	# fingus's FingusSpit and the spores (MonstersHit at frame 10).
	if profile.id == "el1" and not (card == "GIFG" or ability == "spores"): return 0.0
	return ELCombatEffects.ability_hit_delay(profile, card)

func _clear_ability_hit() -> void:
	_ability_hit.clear()

## Skipped melee still dispatches its damage and healing, without a flight delay.
func _skip_drain() -> bool:
	return _skipping_presentation or (is_instance_valid(melee) and melee.skipping_blow())

## A combat power's effects and sounds, drawn at (or towards) the figure it struck.
func _combat_ability(data: Dictionary) -> void:
	var source := int(data.get("source", -1))
	if not models.has(source): return
	_play_ability(EffectTable.combat_effects(profile.id, String(data.get("key", ""))), source, int(data.get("side", 0)), int(data.get("target", -1)), false)

## Plays [[effect, binding], ...] between `source` and `target`; with
## `hero_effects`, life/ether/card effects are drawn at the acting hero.
func _play_ability(items: Array, source: int, side: int, target: int, hero_effects: bool, frbl_victim_sound := false, hero_gainmana_source := false) -> void:
	var user: ELModel = models.get(source)
	if user == null: return
	var aim: ELModel = models.get(target, models.get(1 - side))
	for item: Array in items:
		if item.size() < 2: continue
		var effect := String(item[0])
		var at: ELModel = models.get(side) if hero_effects and EffectTable.HERO_EFFECTS.has(effect) else models.get(target, user)
		if hero_gainmana_source and effect == "GainMana" and models.has(side):
			# EL2 ORSH@ and OUS1@ bind their own
			# Target/GainMana to the receiving hero. This magic effect
			# has a separate sound source from the creature's instant.wav.
			_sfx(effect, models[side])
		elif frbl_victim_sound and effect == "FireballExpl" and is_instance_valid(aim):
			_sfx(effect, aim)
		elif effect == "Discard" and is_instance_valid(at):
			_sfx(effect, at)
		else:
			_sfx(effect)
		if not is_instance_valid(effects) or (effect == "DrainLife" and _skip_drain()): continue
		match String(item[1]):
			"line": if aim != null: _fx(effect, {"Start": [user], "Finish": [aim]})
			"to_user": if aim != null: _fx(effect, {"Start": [aim], "Finish": [user]})
			"start": _fx(effect, {"Start": [user]})
			# Original RainOfStoneAbility binds Start to the opposing hero;
			# falling rocks belong over that side, not the caster.
			"enemy_start": if models.has(1 - side): _fx(effect, {"Start": [models[1 - side]]})
			"finish": if aim != null: _fx(effect, {"Finish": [aim]})
			_: if at != null: _fx(effect, {"Target": [at]})

## Starts a named effect, after the visual delay of the action being shown.
func _fx(effect: String, bindings: Dictionary) -> void:
	if _visual_delay > 0.0 and is_inside_tree():
		_schedule_battle_cue(_visual_delay, _fx_now.bind(effect, bindings))
	else: _fx_now(effect, bindings)

func _fx_now(effect: String, bindings: Dictionary) -> void:
	if not is_instance_valid(effects): return
	var live := {}
	for point: String in bindings:
		var figures: Array = (bindings[point] as Array).filter(func(figure: Variant) -> bool: return is_instance_valid(figure))
		if not figures.is_empty(): live[point] = figures
	if not live.is_empty() or bindings.is_empty(): effects.play(effect, live)

## An effect's sound, after the visual delay of the action being shown.
func _sfx(effect: String, source: Node3D = null) -> void:
	if _visual_delay > 0.0 and is_inside_tree():
		_schedule_battle_cue(_visual_delay, _sfx_now.bind(effect, source))
	else: _sfx_now(effect, source)

func _sfx_now(effect: String, source: Node3D) -> void:
	battle_audio.effect(effect, source if is_instance_valid(source) else null)

func _figure_effect(effect: String, id: int) -> void:
	if not is_instance_valid(effects) or not models.has(id): return
	# Many copies of one enchantment answer one event together (a dozen Mana
	# Vortexes on a summon): copies of one effect on one figure in the same
	# frame draw over each other, so only the first few are played.
	var key := "%s|%d" % [effect, id]
	var frame := Engine.get_process_frames()
	if _figure_effect_frame != frame:
		_figure_effect_frame = frame
		_figure_effects_now.clear()
	var started := int(_figure_effects_now.get(key, 0))
	if started >= SAME_FRAME_EFFECTS: return
	_figure_effects_now[key] = started + 1
	effects.play(effect, {"Target": [models[id]]})

## A figure's idle sounds (original EL1/EL2 figure sound loader, EL2
## ): idle00.wav with every cycle of the plain idle, as it
## starts and each time it repeats, and idleNN.wav with idle variant N. The
## resting idle has none.
func _hear_idle(model: ELModel) -> void:
	model.animation_started.connect(_idle_sound.bind(model))
	model.animation_looped.connect(_idle_sound.bind(model))

func _idle_sound(clip: String, model: ELModel) -> void:
	var action := ""
	if clip == "cidle": action = "idle00"
	elif clip.begins_with("cspecial") and clip.trim_prefix("cspecial").is_valid_int():
		action = "idle%02d" % int(clip.trim_prefix("cspecial"))
	if action.is_empty() or not is_instance_valid(battle_audio): return
	if model.template.begins_with("island_"):
		battle_audio.unit(model, action)
		return
	var path: String = battle_audio.unit_path(model, action)
	if not path.is_empty() and ELAudio.sound(profile, path) != null: battle_audio.play(path)

## A moving creature's walk or run clip reached a footfall.
func _footfall(clip: String, id: int) -> void:
	if models.has(id) and is_instance_valid(melee) and melee.stepping(id, clip): battle_audio.step(models[id])

func _animation_done(clip: String, id: int) -> void:
	if not models.has(id) or (_hits_waiting.has(id) and not _arrival_results.has(id)) or models[id].get_meta("returning", false):
		return
	if is_instance_valid(melee) and melee.moving(id): return
	var model: ELModel = models[id]
	if model.get_meta("dying", false):
		if clip != "udeath" and model.clip == "udeath" and model.playing: return
		_remove_model(id)
		return
	var c := shown_creature(id)
	if id >= 2 and c.is_empty():
		if not _shown_held() and not duel.creatures.has(id): _remove_model(id)
		return
	# A figure about to walk home after its exchange keeps its last frame
	# until it sets off, rather than a flash of its idle.
	if is_instance_valid(melee) and melee.holds_pose(id): return
	# A battle settles before its blows are shown: only the heroes keep their
	# end poses, creatures still finish their moves and lie down at home.
	if _shown_phase() == ELDuel.Phase.FINISHED and id < 2:
		return
	# A fallen hero keeps its death pose once the ending has begun, even while
	# the shown state still lags the result (a later hit or cue still waits) (#266).
	if id < 2 and not ending.is_empty() and int(ending.winner) != id:
		return
	var resting := _shown_resting(id, c)
	# Home again after a fight (a move's end): the figure's own tap clip, then
	# its resting idle (_turn_figure), rather than a jump into the pose.
	if resting and clip.is_empty() and _tap_clips() and not _skipping_presentation and model.has_clip("utap") and model.has_clip("ctapidle") and model.base_clip() != "ctapidle":
		if model.play("utap"):
			battle_audio.unit(model, "tap")
			return
	# A figure that rose (or was put to rest) while it was lying down (or
	# getting up) turns back with its own clip instead of jumping into the
	# other idle (a skip settles it at once).
	var asleep := resting or bool(c.get("sick", false))
	if not _skipping_presentation and _tap_clips() and ((clip == "utap" and not asleep) or (clip == "uuntap" and asleep)):
		var turn := "uuntap" if clip == "utap" else "utap"
		if model.has_clip(turn) and model.play(turn):
			battle_audio.unit(model, turn.trim_prefix("u"))
			return
	_play_figure_idle(model, c, resting)

## Options "Hide movement" (the originals' fast combat mode) also drops the
## tap and untap clips and their sounds: a figure changes idle at once.
func _tap_clips() -> bool:
	return not bool(settings.values.get("hide_motion", false))

func _play_figure_idle(model: ELModel, creature: Dictionary, resting: bool) -> void:
	var clip := "ctapidle" if resting or creature.get("sick", false) else "cidle"
	if not model.play(clip) and clip != "cidle": model.play("cidle")

func _refresh_figure_pose(id: int, model: ELModel, creature: Dictionary, resting: bool) -> void:
	if not model.visible or not model.clip.begins_with("c"): return
	if is_instance_valid(melee) and (melee.moving(id) or (_melee_busy() and melee.away(id))): return
	var desired := "ctapidle" if resting or creature.sick else "cidle"
	if model.base_clip() != desired and model.has_clip(desired): _turn_figure(model, desired, resting)

## Blood at a dying figure, when the preference allows it; the second game
## colours it by the figure's material.
func _bleed(id: int) -> void:
	if is_instance_valid(blood) and models.has(id) and bool(settings.values.blood):
		blood.burst(ELCombatBlood.body_point(models[id]), String(models[id].get_meta("blood", "")))

func _remove_model(id: int) -> void:
	if not models.has(id): return
	models[id].queue_free()
	models.erase(id)
	labels[id].queue_free()
	labels.erase(id)
	homes.erase(id)
	# A dead creature's figure is gone: it can no longer be inspected (#427).
	if _departed.has(id):
		_departed.erase(id)
		if duel != null and not duel.creatures.has(id):
			var shown_here := selected_creature == id or strip_preview == id
			if selected_creature == id:
				selected_creature = -1
				inspect_graveyard = false
			if strip_preview == id: strip_preview = -1
			if shown_here: call_deferred("_refresh")

## A creature the rules have removed while its figure still shows its death
## (see _departed): its last shown record, else {}.
func _departed_creature(id: int) -> Dictionary:
	if id < 2 or duel == null or duel.creatures.has(id) or not models.has(id): return {}
	return _departed.get(id, {})

## What inspection reads for a character: the rules' record, or a dying
## figure's last shown one (#427).
func _inspected_entity(id: int) -> Dictionary:
	if duel == null or id < 0: return {}
	var entity := duel.entity(id)
	return entity if not entity.is_empty() else _departed_creature(id)

func _add_label(id: int) -> void:
	var label := Label3D.new()
	label.font_size = 28
	label.outline_size = 9
	label.pixel_size = 0.008
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	# For the main view alone (the battle camera readout leaves it out).
	label.layers = 1 << (ELCombatWatch.HIDDEN_LAYER - 1)
	stage.add_child(label)
	labels[id] = label

## The overlay rows drawn over a figure this frame, or {} (for checks).
func figure_rows(id: int) -> Dictionary:
	if not is_instance_valid(symbols): return {}
	for figure: Dictionary in symbols.figures:
		if int(figure.get("id", -1)) == id: return figure
	return {}

## Height of a figure's top above its feet: its posed parts' bounds, as the
## original measures the figure each frame.
## Where a hero's eyes are, above its feet: a little way up its head piece
## where the figure has one (the Kinet hero's wings and the staffs reach far
## above the head, so the whole figure's top put the eye over the wing tips),
## else a share of its body piece's height (staffs raised in a cast pose
## reach far above it), else of the whole figure's.
func _eye_height(model: ELModel) -> float:
	return ELFreeLook.eye_height(model)

func _figure_height(model: ELModel) -> float:
	return ELFreeLook.figure_height(model)

## The creature's state and ability icons in the original order (icon bits
## T_CREATURE_ICON_01..21); the second game adds the last three.
func creature_icons(id: int) -> Array:
	var c := shown_creature(id)
	if c.is_empty() or (models.has(id) and models[id].get_meta("dying", false)): return []
	var result: Array = []
	if _shown_resting(id, c): result.append(ELCombatSymbols.ICON_CODES[0])
	# An island creature given Haste need not wait.
	if c.sick and not (duel is ELAllodsDuel and duel.creatures.has(id) and duel._hasty(duel.creatures[id])): result.append(ELCombatSymbols.ICON_CODES[1])
	var stats := _shown_creature_stats(id, c)
	result.append_array(stats.marks if stats.has("marks") else _ability_marks(id, c))
	return result

func _ability_marks(id: int, c: Dictionary) -> Array:
	var owned: Array = []
	owned.append_array(c.get("flags", []))
	owned.append_array(c.get("granted", []))
	# Robbery comes from the creature's own Discard(n) or from an enchantment
	# that grants it (Thief), as the rules count it on a hit.
	var robber: bool = owned.any(func(flag: Variant) -> bool: return String(flag).begins_with("Discard(")) \
		or c.get("enchantments", []).any(func(e: Variant) -> bool: return ELCatalog.granted_discard(profile, String(e.get("card", ""))) > 0)
	var marks: Array = [owned.has("NoAttack"), owned.has("Fly"), owned.has("FS"),
		owned.has("Trample"), owned.has("Restless"), owned.has("Lifetap"), duel.regeneration_cost(id) > 0,
		robber, owned.has("Disenchant"), owned.has("Destroy"),
		duel.cannot_rise(id), owned.has("UB"), owned.has("NSS"), owned.has("Berserk"), owned.has("TeamAttack"), ELCatalog.evasive(str(c.get("card", "")), owned)]
	# The second game's spell-silencing icon has a text but no mechanic: no
	# released creature silences spells (Pale spell-jammers included), so it never shows.
	if profile.id == "el2": marks.append_array([duel.pale(id), duel.in_plane(id)])
	var result: Array = []
	for bit in marks.size():
		if marks[bit]: result.append(ELCombatSymbols.ICON_CODES[bit + 2])
	if duel is ELAllodsDuel: return ELAllodsSymbols.creature_row(duel, id, c, result)
	if ELExpeditionBuilds.falls_loud(duel, int(c.get("owner", -1)), str(c.get("card", ""))): result.append(ELAllodsSymbols.code_of("death"))
	return result

## What waits on a hero of an island duel. While the screen is behind the
## rules the last row stays, so it does not tell of a spell not yet shown.
var _hero_symbol_rows := {}
func _hero_symbols(side: int) -> Array:
	if duel is not ELAllodsDuel or not bool(settings.values.get("ability_icons", true)): return []
	if _hero_symbol_rows.get("duel") != duel.get_instance_id(): _hero_symbol_rows = {"duel": duel.get_instance_id()}
	if not _display_active(): _hero_symbol_rows[side] = ELAllodsSymbols.hero_row(duel, side)
	return _hero_symbol_rows.get(side, [])

## Where a figure's marks hang: the original reads the model's animated
## "numbers" node; a model without one, or whose clip leaves it
## at the feet, uses the top of its meshes.
func _numbers_point(model: ELModel) -> Vector3:
	var part: Node3D = model.parts.get("numbers")
	if part != null and model.clips.get(model._take, {}).has("numbers"):
		var mesh: Mesh = model._mesh_cache.get("base/numbers")
		var at := part.global_transform * mesh.get_aabb().get_center() if mesh != null else part.global_position
		if at.y - model.global_position.y > 0.15: return model.position + (at - model.global_position)
	return model.position + Vector3(0, _figure_height(model), 0)

## The original flying number over a figure: damage red, healing (negative) green.
func _float_number(id: int, amount: int) -> void:
	if not models.has(id) or not is_instance_valid(symbols) or not is_instance_valid(models[id]): return
	symbols.add_number(models[id].position + Vector3(0, _figure_height(models[id]), 0), amount, id)

## A rising caption over a figure. Captions that name a spell, ability or
## state have no original counterpart and show only with the helper overlay;
## numbers always show. Captions over one figure stack upward, never overlapping.
func _float_text(id: int, text: String, color: Color, remake_only := false) -> void:
	if not models.has(id) or not is_instance_valid(models[id]) or not is_instance_valid(stage) or text.is_empty() or (remake_only and not helper_overlay()):
		return
	var live: Array = _floating.get(id, []).filter(func(node) -> bool: return is_instance_valid(node) and not node.is_queued_for_deletion())
	var label := Label3D.new()
	label.text = text
	label.font_size = 52
	label.pixel_size = 0.01
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.modulate = color
	label.no_depth_test = true
	label.layers = 1 << (ELCombatWatch.HIDDEN_LAYER - 1)
	stage.add_child(label)
	label.position = models[id].position + Vector3(0, 2 + 0.7 * live.size(), 0)
	live.append(label)
	_floating[id] = live
	var tween := label.create_tween()
	tween.tween_property(label, "position:y", label.position.y + 1.5, 0.9)
	tween.tween_callback(label.queue_free)

## A card dropping into the hand rail. The original steps its inserter
## actions once per rendered frame (EL2 ``/``): the new card
## starts 50 px above its place and transparent; a drawn card is opaque on the
## next frame and falls 25 px per frame; a returned card fades in at half alpha
## over two frames before it falls. One step here is a 60 Hz frame.
static func rail_drop(button: Control, back: bool) -> Tween:
	const STEP := 1.0 / 60.0
	button.modulate.a = 0.0
	var tween := button.create_tween()
	# The rail's container places its cards again when the hand changes size;
	# keep the current rise through that.
	var box := button.get_parent() as Container
	var keep := func() -> void: button.position.y = -float(button.get_meta("rail_rise", 0.0))
	if box != null:
		box.sort_children.connect(keep)
		var release := func() -> void: if box.sort_children.is_connected(keep): box.sort_children.disconnect(keep)
		tween.finished.connect(release)
		button.tree_exiting.connect(release)
	var put := func(alpha: float, rise: float) -> void:
		button.modulate.a = alpha
		button.set_meta("rail_rise", rise)
		button.position.y = -rise
	tween.tween_interval(STEP)
	if back:
		tween.tween_callback(put.bind(0.5, 50.0))
		tween.tween_interval(STEP)
	tween.tween_callback(put.bind(1.0, 25.0))
	tween.tween_interval(STEP)
	tween.tween_callback(put.bind(1.0, 0.0))
	return tween

## A card that stays in the hand slides from `shift` pixels away to its
## place, at the rail's 11 px per 60 Hz frame (AbilitieScroll slide).
static func rail_slide(button: Control, shift: float) -> Tween:
	var box := button.get_parent() as Container
	var state := {"base": NAN, "shift": shift}
	var apply := func() -> void:
		if not is_nan(float(state.base)): button.position.x = float(state.base) + float(state.shift)
	var keep := func() -> void:
		state.base = button.position.x
		apply.call()
	if box != null: box.sort_children.connect(keep)
	var tween := button.create_tween()
	var step := func(value: float) -> void:
		state.shift = value
		apply.call()
	tween.tween_method(step, shift, 0.0, clampf(absf(shift) / 660.0, 0.08, 0.6)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	var release := func() -> void: if box != null and box.sort_children.is_connected(keep): box.sort_children.disconnect(keep)
	tween.finished.connect(release)
	button.tree_exiting.connect(release)
	# Both callbacks close over state. Keep them on the button instead of
	# inside that dictionary, or every slide retains its own Tween.
	button.set_meta("rail_slide", {"position": state, "tween": tween, "release": release})
	return tween

## Stops a card's running slide; returns how far it still stood from its place.
static func rail_slide_stop(button: Control) -> float:
	var state: Dictionary = button.get_meta("rail_slide", {})
	if state.is_empty(): return 0.0
	button.remove_meta("rail_slide")
	var tween: Tween = state.get("tween")
	if tween == null or not tween.is_valid() or not tween.is_running(): return 0.0
	tween.kill()
	(state.release as Callable).call()
	return float(state.position.shift)

## The picture of a card leaving the hand shrinks and fades where it stood.
func _rail_leave(card: Dictionary) -> void:
	var rect: Rect2 = card.rect
	if rect.size.x <= 0.0 or card.texture == null: return
	var ghost := TextureRect.new()
	ghost.texture = card.texture
	ghost.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ghost.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hand_frames.add_child(ghost)
	var scale := hand_frames.get_global_transform().get_scale()
	ghost.position = (rect.position - hand_frames.global_position) / scale
	ghost.size = rect.size / scale
	ghost.pivot_offset = ghost.size * 0.5
	var tween := ghost.create_tween().set_parallel()
	tween.tween_property(ghost, "scale", Vector2(0.2, 0.2), 10.0 / 60.0)
	tween.tween_property(ghost, "modulate:a", 0.0, 10.0 / 60.0)
	tween.chain().tween_callback(ghost.queue_free)

func _refresh() -> void:
	if duel == null or updating:
		return
	presentation.dirty = false
	presentation.was_held = _shown_held()
	if not presentation.was_held: _sync_shown()
	refresh_count += 1
	# A selected creature that left play is no longer selected, once its
	# figure is gone (both originals keep it through its death, #427).
	if selected_creature >= 2 and not duel.creatures.has(selected_creature) and _departed_creature(selected_creature).is_empty(): selected_creature = -1
	_check_handover()
	_step_front_line()
	updating = true
	# Where each card stood, so the cards that stay slide to their new places.
	var was := {}
	var kept := {}
	for child in hand.get_children():
		if child.has_meta("rail_id"):
			var key := String(child.get_meta("rail_id"))
			was[key] = {"index": was.size(), "rect": Rect2(child.global_position, child.size * child.get_global_transform().get_scale()), "texture": (child as TextureButton).texture_normal}
			if not child.is_queued_for_deletion(): kept[key] = child
			continue
		hand.remove_child(child)
		child.queue_free()
	var active := _shown_active_side()
	var displayed := _displayed_side()
	notices.viewer_side = displayed
	if battle_history != null: battle_history.viewer_side = _history_side()
	# Hot seat: the confirmed player's side; nothing while a hand-over waits.
	var concealed := (_hot_seat() and hot_pending) or (_strategic_battle() and strategic_session.relay.local_side < 0)
	var peek := game_console != null and game_console.enemy_hand(duel)
	var hand_side := 1 - displayed if peek else displayed
	var hero := shown_hero(hand_side)
	var live: Dictionary = duel.heroes[hand_side]
	var live_keys := ELDuel._hand_view(live)
	var keys := ELDuel._hand_view(hero)
	# The original rail holds one icon per hand card (EL2 ``, one
	# CSpellInserter per hand entry); copies are not grouped.
	var showing_artifacts := rail != null and rail.artifacts_shown
	var order: Array[int] = []
	if not showing_artifacts and not concealed: order = ELDuel.hand_order(hero)
	# A card that joins the hand the rail already shows drops in; a rebuilt rail
	# (another side, the artifact list, a hand-over) does not (EL2 ``
	# sets the inserter's instant flag while it rebuilds).
	var tracked: bool = hero.get("hand_view") is Array and hero.hand_view.size() == hero.hand.size()
	var seen := {}
	# A loaded or new battle is a rebuild too.
	var same_duel: bool = _rail_seen_duel != null and _rail_seen_duel.get_ref() == duel
	var animate: bool = tracked and _rail_seen_side == hand_side and same_duel
	var old_min := INF
	for id: String in _rail_seen: old_min = minf(old_min, float(id.get_slice(":", 0)))
	var place := 0
	# Combat tutorial: the spell the script awaits blinks in the hand.
	var blink_index := combat_tutorial.awaited_hand_index() if combat_tutorial != null and duel == combat_tutorial.duel and hand_side == 0 and not concealed else -1
	for i: int in order:
		var card: String = hero.hand[i]
		# The rail may still show a spell the rules have already discarded.
		# Match the displayed copy to the live hand before binding any input.
		var index := live_keys.find(keys[i])
		if hand_side != duel.active_side() or index < 0 or live.hand[index] != card or live.hand_slots[index] != hero.hand_slots[i]: index = -1
		var uses := ELDuel.hand_copy_uses(hero, i)
		var rail_id := "%d:%s" % [int(keys[i]), card] if tracked else ""
		var reused: TextureButton = kept.get(rail_id) if animate and kept.has(rail_id) else null
		if reused != null: kept.erase(rail_id)
		var button := reused if reused != null else TextureButton.new()
		if reused != null:
			# A card that stays keeps its button (and any running slide or drop).
			for child in button.get_children():
				button.remove_child(child)
				child.queue_free()
			for signal_name: String in ["pressed", "mouse_entered", "mouse_exited"]:
				for connection: Dictionary in button.get_signal_connection_list(signal_name):
					button.disconnect(signal_name, connection.callable)
		button.custom_minimum_size = Vector2.ONE * ELListLook.ITEM_SIZE
		button.texture_normal = profile.card_icon(card)
		button.ignore_texture_size = true
		button.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		# A mouse press picks the visible card before it can slide away.
		# Touch waits for release so a drag can still scroll the hand.
		button.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE if ELTouchInput.enabled else BaseButton.ACTION_MODE_BUTTON_PRESS
		var price := "%d + X" % duel.cost(card) if duel.variable_power(card) and ELCatalog.rule(profile, card).get("x_source") != "health" else str(duel.cost(card))
		button.tooltip_text = card_tooltip(card)
		if duel is ELAllodsDuel:
			ELAllodsSession.mark_overflow(button, place >= 5 and not peek and hand_side == duel.attacker and duel.phase != ELDuel.Phase.FINISHED, duel.catalogue().russian)
			if not peek: ELAllodsRuneBar.mark_hand(button, duel, hand_side, int(hero.hand_slots[i]), card)
		if helper_overlay():
			button.tooltip_text += "\n%s ether" % price
			if uses >= 0:
				var unit := "rune" if profile.id == "el1" else "charge"
				button.tooltip_text += "\n%d %s%s left in this spellbook copy." % [uses, unit, "" if uses == 1 else "s"]
			else:
				button.tooltip_text += "\nUnlimited cantrip." if profile.id == "el1" and profile.table("CombatSpells")[card].get("Rarity") == "Cantrip" else "\nReturned or created spell: no spellbook charge required."
		button.set_meta("card", card)
		button.set_meta("hand_index", index)
		button.set_meta("charges", uses)
		button.disabled = peek or not _human_turn(true) or not duel.can_cast_from_hand(index)
		_list_look().dress(button)
		if not peek and index >= 0 and index == selection: _selection_outline(button)
		if not peek and index >= 0 and index == blink_index: _tutorial_blink(button)
		# Remake readout: the cost, only with the helper overlay.
		if helper_overlay():
			var mana := _label(price.replace(" ", ""), 13, ACCENT)
			mana.position = Vector2(2, 1)
			mana.mouse_filter = Control.MOUSE_FILTER_IGNORE
			button.add_child(mana)
		# The original prints the spellbook slot's remaining charges (runes in the
		# first game) at the icon's lower right in its glyph digits, 0..1000, none
		# for a generated card (EL2 ``, EL1 ``; both step 8 px).
		if uses >= 0 and uses <= 1000:
			var charges := _list_look().number(uses, false)
			# A copy with none left, which cannot be cast, counts in red (#433).
			if uses == 0: charges.ink = ELRunes.SPENT_INK
			charges.set_meta("charge_label", true)
			button.add_child(charges)
		# Both games' hand list: a card that can be picked plays the list's
		# card-turn sound (picking a targeted spell to aim, picking it again,
		# casting an untargeted one), a greyed one the error sound.
		_bind_list_sound(button)
		_bind_hand_drag(button)
		button.pressed.connect(_cast_card.bind(index))
		button.mouse_entered.connect(_hover_hint.bind(_t(button.tooltip_text).replace("\n", " — "), button))
		button.mouse_exited.connect(_hover_hint_left.bind(button))
		if reused == null: hand.add_child(button)
		hand.move_child(button, place)
		place += 1
		if tracked:
			var id := rail_id
			button.set_meta("rail_id", id)
			if animate and was.has(id) and int(was[id].index) != seen.size():
				# A card that stays moves over to its new place, continuing from
				# where a slide still running had brought it.
				var left := rail_slide_stop(button)
				rail_slide(button, float(int(was[id].index) - seen.size()) * ELListLook.PITCH + left)
			seen[id] = true
			if animate and not _rail_seen.has(id):
				# Drawn cards enter at the left, returned ones at the right.
				var back := float(keys[i]) > old_min
				button.set_meta("rail_drop", rail_drop(button, back))
				if rail != null: rail.reveal_hand(back)
	# A card that left (cast, discarded) shrinks away where it stood while
	# the others close the gap (the first game steps a leaving card for ten
	# ticks before the list drops it).
	if animate and hand_frames != null:
		for id: String in was:
			if not seen.has(id): _rail_leave(was[id])
	for button: Node in kept.values():
		hand.remove_child(button)
		button.queue_free()
	_rail_seen = seen
	_rail_seen_side = hand_side if tracked and not showing_artifacts and not concealed else -1
	_rail_seen_duel = weakref(duel)
	if showing_artifacts and not concealed: _fill_artifact_rail(displayed)
	if hand_frames != null: hand_frames.queue_redraw()
	if rail != null:
		var tallies: Array = []
		for side in 2:
			var h := shown_hero(side)
			tallies.append([h.grave.size(), _listed(h.enchantments).size(), h.hand.size(), h.get("artifacts", []).size()])
		var left := _hud_left_side()
		rail.set_counts(tallies[left], tallies[1 - left])
	_fill_gap(concealed)
	_show_hero_stats()
	for side in 2:
		hero_names[side].text = _side_name(side)
		# The original prints no name over the portraits (a right click names the hero).
		hero_names[side].visible = helper_overlay()
		hero_names[side].modulate = ACCENT if side == active else INK
		# Original value tooltips: CombatTt1/3/5 for the displayed hero, 2/4/6 for the opponent.
		var tips: Array[String] = []
		for index: int in ([1, 3, 5] if side == displayed else [2, 4, 6]): tips.append(_control_tip("CombatTt%d" % index))
		hero_buttons[side].tooltip_text = "\n".join(tips)
		if emote_view != null and side == emote_view.own and emote_view.open_to_talk:
			var key := _emote_key()
			hero_buttons[side].tooltip_text += "\n" + (_t("Speak to the opponent (%s)") % key if not key.is_empty() else _t("Speak to the opponent"))
		if helper_overlay():
			var shown := shown_hero(side)
			hero_buttons[side].tooltip_text += "\n%s\n%d / %d health · %d ether · %d channels\n%d cards in hand · %d creatures in the graveyard\nClick this portrait to target the hero." % [_side_name(side), shown.health, shown.maximum, shown.mana, shown.channels, shown.hand.size(), shown.grave.size()]
	# The battle title line is a remake readout (helper overlay only).
	status.text = "%s · %s vs %s" % [profile.title, ELCatalog.faction_name(duel.heroes[0].faction), ELCatalog.faction_name(duel.heroes[1].faction)] if helper_overlay() else ""
	_refresh_phase_caption()
	# The phase control is the original panel's end-phase socket; its icon is
	# part of the panel art. Only the post-battle return control carries text.
	# The originals have no post-battle control: a finished battle closes by
	# itself once its winner's clip has played (GameOver; _step_ending).
	end_button.text = ""
	_place_end_button()
	end_button.disabled = not _human_turn()
	# The original control tooltips (CombatMenu2 end of phase, CombatMenu1 attack with all).
	end_button.tooltip_text = _control_tip("CombatMenu2")
	attack_button.tooltip_text = _control_tip("CombatMenu1")
	if helper_overlay():
		end_button.tooltip_text += "\n" + ("End attack [Space]" if duel.phase == ELDuel.Phase.ATTACK else "Resolve battle [Space]")
		attack_button.tooltip_text += "\nAttack with all ready creatures"
	_refresh_buttons()
	if auto_combat and duel.phase == ELDuel.Phase.FINISHED:
		auto_combat = false
		auto_off_button.visible = false
	# Hot seat has no auto combat (unavailable in HotSeat in the original).
	auto_button.disabled = network_duel != null or strategic_session != null or (not auto_combat and (not _human_turn() or combat_tutorial != null or _hot_seat() or _in_puzzle()))
	_refresh_inspector()
	updating = false

## The heroes' health, ether and channels on the panel (health as shown).
func _show_hero_stats() -> void:
	if duel == null or hero_values.size() < 2: return
	var stats: Array = []
	for side in 2:
		var h: Dictionary = duel.heroes[side]
		stats.append([shown_health(side), shown_ether(side), shown_channels(side)])
		var text := "%d   %d   %d" % stats[side]
		if hero_values[side].text != text: hero_values[side].text = text
	var left := _hud_left_side()
	if left != _placed_left: _place_hero_boxes()
	if rail != null: rail.set_stats(stats[left], stats[1 - left])

## The panel buttons' availability (their shutters close when unavailable).
## Attack with all is open only while one of the side's creatures can still
## be sent.
func _refresh_buttons() -> void:
	if duel == null or attack_button == null: return
	end_button.disabled = not (_human_turn() or (network_duel != null and network_duel.live and duel.phase == ELDuel.Phase.FINISHED and ending_over() and not _overlay_open()))
	# Attack all passes over creatures with no power (in both games, see
	# _attack_all), so those alone leave it shut (player report #128).
	var available := duel.phase == ELDuel.Phase.ATTACK and duel.army(duel.active_side()).any(func(c: Dictionary) -> bool: return duel.can_declare_attack(c.id) and int(c.power) > 0)
	attack_button.disabled = not _human_turn() or not available
	# Keep the original shutter where available. Without its art, hide the
	# inactive control rather than leaving the swords exposed.
	attack_button.visible = available or attack_button.has_shutter()
	_refresh_hand_buttons()

## What the hand cards' castable state depends on. A full refresh can run while
## the player may not act (a tutorial message is open, a fight is playing), or
## before an effect has changed the ether; the hand follows when this changes.
var _hand_key := []

## Re-checks which hand cards may be cast whenever the turn, the ether or the
## board changes, so no card stays greyed out after its moment has passed.
func _refresh_hand_buttons() -> void:
	if hand == null: return
	var peek := game_console != null and game_console.enemy_hand(duel)
	var side := duel.active_side()
	var hero: Dictionary = duel.heroes[side]
	var key := [_human_turn(true), peek, duel.phase, side, duel.turn_serial, int(hero.mana), int(hero.channels), hero.hand.size(), duel.creatures.size(), hand.get_child_count()]
	if key == _hand_key: return
	_hand_key = key
	for child in hand.get_children():
		if not (child is TextureButton and child.has_meta("hand_index")) or child.is_queued_for_deletion(): continue
		(child as TextureButton).disabled = peek or not _human_turn(true) or not duel.can_cast_from_hand(int(child.get_meta("hand_index")))

func _attack_all() -> void:
	if not _human_turn() or duel.phase != ELDuel.Phase.ATTACK: return
	var army := duel.army(duel.active_side())
	# Attack all passes over creatures whose current power is 0 or less, as
	# the second game's does (the first game's sent them too); they can
	# still be sent alone.
	# Declare ordinary attackers first so their guards can follow.
	for guards: bool in [false, true]:
		for c: Dictionary in army:
			if int(c.power) <= 0: continue
			if duel.has_flag(c.id, "TeamAttack") == guards and duel.can_declare_attack(c.id): duel.toggle_attack(c.id)

## A creature put to rest by an action, or rising from rest, plays the figure's own tap
## or untap clip (with its sound and clip particles) before the idle it ends
## in; figures without the clip (or with Hide movement) change idle at once.
func _turn_figure(model: ELModel, desired: String, resting: bool) -> void:
	var from := model.base_clip()
	# A newly summoned figure simply waits in its resting idle.
	var clip := "utap" if desired == "ctapidle" and from == "cidle" and resting else ("uuntap" if desired == "cidle" and from == "ctapidle" else "")
	if not clip.is_empty() and _tap_clips() and model.has_clip(desired) and model.play(clip):
		battle_audio.unit(model, clip.trim_prefix("u"))
		return
	model.play(desired)

func _list_look() -> ELListLook:
	if list_look == null or list_look_profile != profile:
		list_look = ELListLook.load(profile)
		list_look_profile = profile
	return list_look

## Neither original marks the chosen card or artifact on the rail (its
## buttons show Push only while held; the target prompt and cursor carry the
## choice), so the remake's accent outline is a helper-overlay readout.
func _selection_outline(button: Control) -> void:
	if not helper_overlay(): return
	var outline := ReferenceRect.new()
	outline.border_color = ACCENT
	outline.border_width = 2
	outline.editor_only = false
	outline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(outline)
	outline.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

## Combat tutorial: the awaited spell's hand card blinks, lit in one half of
## each 500 ms period (the period of the second game's blinking elements).
const TUTORIAL_BLINK_PERIOD := 0.5

func _tutorial_blink(button: Control) -> void:
	var blink := Control.new()
	blink.name = "TutorialBlink"
	blink.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# The phase follows the clock, so a rebuilt hand keeps the same rhythm.
	blink.draw.connect(func():
		if tutorial_blink_lit(): _draw_blink_cell(blink, Rect2(Vector2.ZERO, blink.size)))
	# A timer (the button may join the hand only after this) redraws it.
	var clock := Timer.new()
	clock.wait_time = TUTORIAL_BLINK_PERIOD * 0.1
	clock.autostart = true
	clock.timeout.connect(blink.queue_redraw)
	blink.add_child(clock)
	button.add_child(blink)
	blink.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

static func tutorial_blink_lit() -> bool:
	return Time.get_ticks_msec() % int(TUTORIAL_BLINK_PERIOD * 1000.0) < int(TUTORIAL_BLINK_PERIOD * 500.0)

func _draw_blink_cell(target: CanvasItem, area: Rect2) -> void:
	target.draw_rect(area, Color(1.0, 0.95, 0.7, 0.3))
	target.draw_rect(area.grow(-1.0), Color8(0xf2, 0xc9, 0x4c), false, 2.0)

## The frame tile in every card-rail slot past the last card or artifact
## (the original hand slots show their Type1 HERO_PANEL_3 layer when empty).
func _draw_hand_frames() -> void:
	if hand == null or profile == null or duel == null: return
	var shown := hand.get_child_count()
	var offset := float(card_scroll.scroll_horizontal) if card_scroll != null else 0.0
	_list_look().draw_frames(hand_frames, Vector2(-offset, 0), shown, ceili((hand_frames.size.x + offset) / ELListLook.PITCH))

## The original Artifacts rail: the displayed hero's artifacts in the card
## slots with their icon and charges, greyed while the use gate refuses them;
## a click starts the use exactly like the hero's artifact command.
func _fill_artifact_rail(displayed: int) -> void:
	var commands := {}
	for ability: Dictionary in duel.abilities(displayed):
		if ability.get("effect") == "artifact": commands[int(ability.artifact)] = ability
	var items: Array = shown_hero(displayed).get("artifacts", [])
	for index in items.size():
		var item: Dictionary = items[index]
		var button := TextureButton.new()
		button.custom_minimum_size = Vector2.ONE * ELListLook.ITEM_SIZE
		var icon := int(item.custom.get("icon", -1)) if item.has("custom") else -1
		button.texture_normal = profile.icon_at(icon) if icon >= 0 else profile.card_icon(item.spell)
		button.ignore_texture_size = true
		button.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		var key := "artifact:%d" % index
		var reason := duel.artifact_error(displayed, index)
		button.tooltip_text = ELCombatRail.artifact_tooltip(profile, item, duel.artifact_title(item)) + ("\n" + reason if not reason.is_empty() else "")
		button.set_meta("artifact_index", index)
		button.set_meta("charges", int(item.charges))
		button.disabled = not _human_turn() or not commands.has(index) or not duel.can_use_ability(displayed, key)
		_list_look().dress(button)
		if ability_selection.get("key") == key: _selection_outline(button)
		# The original prints the charges at the icon's lower right in its
		# glyph digits (ELListLook.number).
		var charges := _list_look().number(int(item.charges), profile.id == "el1")
		charges.set_meta("charge_label", true)
		button.add_child(charges)
		_bind_list_sound(button)
		if commands.has(index): button.pressed.connect(_select_ability.bind(displayed, commands[index]))
		button.mouse_entered.connect(_hover_hint.bind(button.tooltip_text.replace("\n", " — "), button))
		button.mouse_exited.connect(_hover_hint_left.bind(button))
		hand.add_child(button)

## The hand/artifact list's item sounds (both games' list control): the
## card-turn sound for a pick, the error sound for a greyed item. A reused
## hand button loses its "pressed" connections on every refill, so that one
## is connected again; the error check is connected once.
func _bind_list_sound(button: TextureButton) -> void:
	button.pressed.connect(func(): ELUiSounds.play(profile, ELCombatStrip.SOUND))
	if button.has_meta("list_error_sound"): return
	button.set_meta("list_error_sound", true)
	button.gui_input.connect(func(event: InputEvent):
		if button.disabled and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			ELUiSounds.play(profile, ELUiSounds.ERROR))

func _side_name(side: int) -> String:
	if side == 1 and arena_run != null and duel == _arena_battle:
		return str(arena_run.opponent.get("name", "Arena AI"))
	if duel != null and duel.heroes[side].has("title"): return str(duel.heroes[side].title)
	if duel_match != null and _hot_seat() and not String(duel_match.names[side]).is_empty(): return String(duel_match.names[side])
	return "Player 1" if side == 0 else ("Practice AI" if mode_select.selected == 0 else "Player 2")

## Remake setting "helper_overlay" (default off): remake-only English readouts
## and hints over the original combat screen.
func helper_overlay() -> bool:
	return settings != null and bool(settings.values.get("helper_overlay", false))

## The phase box in the original texts (EL1, EL2): while a
## spell or ability waits for its target, the two-line T_SPELL_PARAM prompt
## for the kind of target; else T_ATTACK_CAST_PHASE in the local side's attack,
## T_BLOCK_PHASE in its defence, T_ENEMY_TURN in the opponent's phases and
## T_WAIT during a hot-seat hand-over. After the battle: T_WINNER with the
## winner's name, or the edition's draw text.
func phase_caption() -> String:
	var phase := _shown_phase()
	if phase == ELDuel.Phase.FINISHED:
		if duel.winner >= 0: return _original_text("T_WINNER", "%s wins").replace("%s", _hero_name(duel.winner))
		return _original_text("T_RR_DUEL_DRAW" if profile.id == "el2" else "T_VL_MATCH_DRAW", "Draw")
	if hot_pending: return _original_text("T_WAIT", "Wait")
	# While a fight plays out the original oval reads T_WAIT («Подождите…»).
	if _melee_busy(): return _original_text("T_WAIT", "Wait")
	var kind := target_prompt_kind()
	if kind >= 0: return param_prompt(kind, "\n")
	if not _local_side(_shown_active_side()): return _original_text("T_ENEMY_TURN", "Enemy turn")
	return _original_text("T_ATTACK_CAST_PHASE" if phase == ELDuel.Phase.ATTACK else "T_BLOCK_PHASE", "Attack" if phase == ELDuel.Phase.ATTACK else "Defence")

## A winner's name can be longer than the phase oval. Fit it inside the
## oval's narrower center and keep the complete result as a tooltip.
func _refresh_phase_caption() -> void:
	var text := phase_caption() if duel != null else ""
	var finished := duel != null and _shown_phase() == ELDuel.Phase.FINISHED
	var bounds := _phase_caption_rect
	var font_size := PHASE_CAPTION_FONT_SIZE if hud == null or not hud.caption_moved else 12
	if finished and bounds.has_area():
		bounds = bounds.grow_individual(-16.0, 0.0, -16.0, 0.0)
		var font := phase_label.get_theme_font("font")
		while font_size > 10 and font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, bounds.size.x, font_size).y > bounds.size.y - 6.0:
			font_size -= 1
	if phase_label.get_theme_font_size("font_size") != font_size:
		phase_label.add_theme_font_size_override("font_size", font_size)
	phase_label.max_lines_visible = 2 if finished else -1
	phase_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS if finished else TextServer.OVERRUN_NO_TRIMMING
	phase_label.mouse_filter = Control.MOUSE_FILTER_PASS if finished else Control.MOUSE_FILTER_IGNORE
	phase_label.text = text
	phase_label.tooltip_text = text if finished else ("%s's phase" % _side_name(_shown_active_side()) if duel != null and helper_overlay() else "")
	phase_label.position = bounds.position
	phase_label.size = bounds.size

## The original two-part prompt of a target or X step (EL2 numeric text ids
## 2k+9 and 2k+10): T_SPELL_PARAM, T_SPELL_PARAM02.. by kind;
## 5 is X in ether, 11 X in health.
func param_prompt(kind: int, separator: String) -> String:
	var first := _original_text("T_SPELL_PARAM" if kind == 0 else "T_SPELL_PARAM%02d" % (2 * kind + 1), "")
	var second := _original_text("T_SPELL_PARAM%02d" % (2 * kind + 2), "")
	return first if second.is_empty() else first + separator + second

func _choosing_burnout_sacrifice() -> bool:
	return not ability_selection.has("first") and str(ability_selection.get("key", "")).begins_with("burnout:")

## The original target parameter kind of the pending spell or ability, or -1:
## 0 hero, 1 creature, 2 own creature, 3 enemy creature, 4 creature or hero,
## 7 any graveyard, 8 own graveyard, 10 enchantment. Once the first target
## of a two-target spell or ability is chosen, the kind of its second one
## (player report #352: Weird Exchange then reads «Укажите создание»).
func target_prompt_kind() -> int:
	if not _human_turn(): return -1
	var target := ""
	var rule := {}
	if not ability_selection.is_empty():
		target = String(ability_selection.get("target", "none"))
		if ability_selection.has("first"):
			# Combine and Transfer Aspects: a creature; Burnout: a creature or hero.
			return 4 if ability_selection.get("second") == "any" else 1
		if _choosing_burnout_sacrifice(): return 2
	elif selection >= 0 and selection < duel.heroes[duel.active_side()].hand.size():
		var card: String = duel.heroes[duel.active_side()].hand[selection]
		rule = ELCatalog.rule(profile, card)
		target = String(rule.get("target", "none"))
		if card == "CHCM": return 3
		if exchange_target >= 2:
			match String(rule.get("effect", "")):
				"swap": return 1
				"trade": return 10
				"exchange": return 8
				"pale_revival": return 7
	match target:
		"hero": return 0
		"any": return 4
		"enchantment": return 10
		"grave": return 8 if rule.get("effect") in ["repair", "exchange"] else 7
		"creature":
			if rule.get("own", false) or rule.get("effect") in ["trade", "exchange"]: return 2
			return 1
	return -1

func _original_text(key: String, fallback: String) -> String:
	var value := profile.text(key) if profile != null else key
	return fallback if value.is_empty() or value == key else value

## The original hand card tooltip, both games: "<type>: <name>" (T_SPELL_TYPE
## creature with its strength and health, _TYPE2 sorcery, _TYPE3 enchantment),
## then T_COST with the cost in T_MANA, then the description.
func card_tooltip(card: String, side := -1) -> String:
	var owner := _displayed_side() if side < 0 else side
	# What an Expedition hero has made of the card since it was printed.
	var lines := PackedStringArray([ELCombatTooltip.spell_text(profile, card, duel.cost(card), duel.card_name(card), _hand_text(card, owner))])
	lines.append_array(ELExpeditionBuilds.rules_lines(duel, owner, card))
	lines.append_array(ELExpeditionBuilds.duel_lines(duel, owner, card))
	return "\n".join(lines)

## A card's text as `side` would cast it from the hand now: the numbers its
## spell potency has raised stand between asterisks.
func _hand_text(card: String, side: int) -> String:
	return ELBattleBoons.told(profile, card, ELBattleBoons.potency(duel, side), ELBattleBoons.venom(duel, side))

## The text of an enchantment in play, by the strength it was cast with.
func _worn_text(enchantment: Dictionary) -> String:
	var more := ELBattleBoons.grown(duel, enchantment)
	return ELBattleBoons.told(profile, String(enchantment.card) if more > 0 else _worn_version(enchantment), more, true)

## A graveyard card's tooltip: as in the hand (type, name, strength and
## health, cost), with the cost as it would be paid now, so a warding's
## surcharge or a Lamia summoner's discount shows as in the hand (#279, #397).
func _grave_tooltip(card: String) -> String:
	return card_tooltip(card)

## The original tooltip for a battle control, or {} for its plain text: a
## hand card's type, name, strength and cost lines (EL2 layout as
## seen in the original), a portrait's hero card, a value box's own line.
func _displayed_side() -> int:
	if _strategic_battle(): return maxi(0, strategic_session.relay.local_side)
	if network_duel != null and network_duel.live: return network_duel.local_side
	if replay_player != null and replay_player.duel == duel: return replay_player.local_side()
	var local := game_console.player_side(duel) if game_console != null else _battle_player_side(duel)
	var side := local if mode_select.selected == 0 and not demo else _shown_active_side()
	if _hot_seat() and hot_side >= 0: side = hot_side
	return side

## Whose plays the history rims blue: the player's own side, fixed for the
## battle. Hot seat, a watched battle and a demo have no one side, so the
## first hero (side 0) keeps blue and the colours do not swap each turn.
func _history_side() -> int:
	if _strategic_battle(): return maxi(0, strategic_session.relay.local_side)
	if network_duel != null and network_duel.live: return network_duel.local_side
	if replay_player != null and replay_player.duel == duel: return replay_player.local_side()
	if _hot_seat() or demo or mode_select.selected != 0: return 0
	return game_console.player_side(duel) if game_console != null else _battle_player_side(duel)

func _tip_content(control: Control, at: Vector2) -> Dictionary:
	if duel == null or profile == null: return {}
	if control.has_meta("hero_side"):
		var side := int(control.get_meta("hero_side"))
		var own := side == _displayed_side()
		# The value boxes under the portrait name their own value.
		if at.y >= control.size.y - 22:
			var index := clampi(int(at.x / (control.size.x / 3.0)), 0, 2)
			return ELCombatTooltip.text_content(_control_tip("CombatTt%d" % ([1, 3, 5] if own else [2, 4, 6])[index]))
		if at.y > 60: return {}
		return _hero_tip(side, control)
	return {}

## A first-game monster's picture, in battle as on the map: its Monsters
## `Icon` cell of the hero photo sheets (else its creature card's icon).
func _monster_portrait(combatant: Dictionary) -> Texture2D:
	var row := ELFirstMonsters.definition(profile, str(combatant.monster_name), int(combatant.get("monster_difficulty", 0)))
	if row.has("Icon"): return profile.portrait(int(row.Icon))
	return profile.card_icon(str(row.get("Creature", "")))

func _hero_tip(side: int, control: Control = null) -> Dictionary:
	var hero: Dictionary = duel.heroes[side]
	var own := side == _displayed_side()
	var role := ("CtrlDUMyHero" if own else "CtrlDUEnemyHero") if profile.id == "el1" else ("CtrlDuMyHero" if own else "CtrlDuEnemyHero")
	var title := _original_text(role, _side_name(side)) if control != null else _side_name(side)
	var health := "%s: %d" % [_original_text("CtrlTTCombatTt1" if profile.id == "el2" else "CtrlTtCombatTt1", "Health"), shown_health(side)]
	# A map battle names the hero's own level, not the one
	# difficulty gave it for the battle (player report #110).
	var level := "%s: %d" % [_original_text("T_LEVEL", "Level"), int(hero.get("map_level", hero.get("level", 1)))]
	# First game: the name over the portrait, then Level and Health on lines
	# of their own, and nothing else (a monster's skills and pack bonus are
	# not listed).
	if profile.id == "el1":
		var first_lines: Array = [level, health]
		# The remake adds the player's own specialisation, which the first
		# game showed nowhere in battle (both sides' when a match is watched).
		var first_spec := str(hero.get("spec", "NONE"))
		if first_spec != "NONE" and (own or demo or replay_player != null):
			var spec_name := _spec_text(first_spec, "Name", "")
			if not spec_name.strip_edges().is_empty(): first_lines.append(spec_name)
			var spec_about := _spec_text(first_spec, "Desc", "")
			if not spec_about.is_empty(): first_lines.append(spec_about)
		if control != null and helper_overlay(): first_lines.append_array(control.atr(control.tooltip_text).split("\n"))
		first_lines.append_array(_enchantment_lines(hero))
		return ELCombatTooltip.hero_content(profile.id, portraits[side].texture, title, first_lines)
	var lines: Array = [" · ".join([health, level])]
	if control != null and helper_overlay(): lines.append_array(control.atr(control.tooltip_text).split("\n"))
	# The opposing hero's skills stay hidden while a player sits at the
	# screen, as in the original (player report #136): only a match watched
	# without a player lists both sides'.
	var skills := PackedStringArray()
	var shown: Dictionary = hero.get("skills", {}) if own or demo or replay_player != null else {}
	for code: String in shown:
		var rank := int(hero.skills[code])
		var skill := ELHeroSkills.definition(profile, code, rank)
		var name := _original_text(str(skill.get("Name", "")), "")
		if not name.is_empty(): skills.append("%s %s%s" % [name, ["I", "II", "III"][rank], _artifact_use_note(side) if code == "ARTF" else ""])
	if not skills.is_empty(): lines.append(", ".join(skills))
	var code := str(hero.get("spec", "NONE"))
	if code != "NONE":
		var name := _spec_text(code, "Name", "")
		# The shared artifact count goes on the skill when it is listed,
		# else on Expert Artificer; Rebirth works once per battle here.
		if code == "ARTF" and not shown.has("ARTF"): name += _artifact_use_note(side)
		elif code == "RVVE": name += " " + _t("(%d left)") % (0 if hero.get("revived", false) else 1)
		if not name.strip_edges().is_empty(): lines.append(name)
		var description := _spec_text(code, "Desc", "")
		if not description.is_empty(): lines.append(description)
	# The enchantment list is a first-game remake addition only: the second
	# game's hero tooltip ends with the specialization, as in the original
	# (player reports #230, #274); its enchantments are read on the strip.
	return ELCombatTooltip.hero_content(profile.id, portraits[side].texture, title, lines)

## " (N left)": the artifact activations the hero has left this battle,
## for the Artificer skill and Expert Artificer lines of its tooltip.
func _artifact_use_note(side: int) -> String:
	return " " + _t("(%d left)") % maxi(0, duel.artifact_limit(side) - int(duel.heroes[side].get("artifact_uses", 0)))

## The tooltip of a state or ability icon over a figure, both games: the
## icon's caption and its description (T_CREATURE_ICON_<n>C, "\n",
## T_CREATURE_ICON_<n>), as in both originals.
func icon_tip_text(bit: int, id := -1) -> String:
	if bit >= ELCombatSymbols.ICON_CODES.size():
		if duel is not ELAllodsDuel: return "\n".join(_death_lines(id))
		return ELAllodsSymbols.tip(duel, id, ELCombatSymbols.code_of_bit(bit))
	var number := bit + 1
	var caption := _original_text("T_CREATURE_ICON_%02dC" % number, "")
	var body := _original_text("T_CREATURE_ICON_%02d" % number, "")
	return (caption + "\n" + body).strip_edges()

## The Death effects an Expedition hero has written on creature `id`'s card.
func _death_lines(id: int) -> Array[String]:
	var entity := _inspected_entity(id) if id >= 2 else {}
	if entity.is_empty(): return []
	return ELExpeditionBuilds.rules_lines(duel, int(entity.get("owner", -1)), String(entity.get("card", "")), "death")

## The figure icon under a screen point (ELCombatSymbols.icon_at), else {}.
func _icon_at(at: Vector2) -> Dictionary:
	return symbols.icon_at(at) if is_instance_valid(symbols) else {}

func _figure_tip(at: Vector2) -> Dictionary:
	if duel == null or orbiting or (_hot_seat() and hot_pending): return {}
	# An icon over a figure names its own state or ability, not the figure.
	var icon := _icon_at(at)
	if not icon.is_empty():
		var text := icon_tip_text(int(icon.bit), int(icon.id))
		if not text.is_empty():
			var tip := ELCombatTooltip.text_content(text)
			tip.figure_id = 1000000 + int(icon.id) * 64 + int(icon.bit)
			tip.icon_bit = int(icon.bit)
			return tip
	var id := _character_at(at, true)
	if id < 0: return {}
	var content: Dictionary
	if id < 2:
		content = _hero_tip(id)
	else: content = ELCombatTooltip.text_content(_creature_tip_text(id))
	content.figure_id = id
	return content

## A creature figure's tooltip text: name and stats, cost line, description.
func _creature_tip_text(id: int) -> String:
	var creature := _inspected_entity(id)
	var card := _worn_version(creature)
	# Both games show the printed card (the second game's variable X/X
	# included): neither the live stats nor the creature's enchantments.
	# The cost line is the card's current cost, as in the hand (#397).
	var printed := card_tooltip(card, int(creature.get("owner", -1)))
	# A generated puzzle's advice names exact pieces and their wounds.
	var piece := _puzzle_piece_reference(id)
	if piece.is_empty(): return printed
	var facts := PackedStringArray([piece])
	var stats := _shown_creature_stats(id, creature)
	var damage_facts := _creature_damage_facts(int(stats.toughness), shown_damage(id))
	if not damage_facts.is_empty(): facts.append(damage_facts)
	return printed + "\n\n" + "\n".join(facts)

## Remaining health alone hides how a wounded creature survives a change
## of toughness. These are visible state facts, using presentation timing
## so a pending hit is not disclosed before its ordinary health readout.
func _creature_damage_facts(toughness: int, damage: int) -> String:
	if damage <= 0: return ""
	return _t("Toughness: %d · Damage taken: %d") % [toughness, damage]

## A generated puzzle's optional advice names exact pieces. Keep that
## reference inspectable even when two creatures have the same card and stats.
func _puzzle_piece_reference(id: int) -> String:
	if id < 2 or puzzle_mode == null or puzzle_mode.run == null or puzzle_mode.duel() != duel: return ""
	if puzzle_mode.run.entry.get("generated") is not Dictionary: return ""
	return _t("Puzzle piece #%d") % id

## Enchantment copies may differ in age or remaining uses while sharing a
## name. Their reference stays attached to the actual copy as the strip sorts.
func _puzzle_enchantment_reference(id: int) -> String:
	if id < 1 or puzzle_mode == null or puzzle_mode.run == null or puzzle_mode.duel() != duel: return ""
	if puzzle_mode.run.entry.get("generated") is not Dictionary: return ""
	return _t("Puzzle enchantment #%d") % id

## A remake addition to a figure's tooltip: each enchantment on it, by name
## with its card text, so spells cast on a creature or hero can be read
## without selecting it. Copies of one card share a line with their count
## ("Name ×12: text"), in the order the first copy came, so a dozen copies
## do not fill the screen (player report).
func _enchantment_lines(entity: Dictionary) -> PackedStringArray:
	var counts := {}
	for enchantment: Dictionary in _listed(entity.get("enchantments", [])):
		var kind := [_worn_version(enchantment), _worn_text(enchantment)]
		counts[kind] = int(counts.get(kind, 0)) + 1
	var lines := PackedStringArray()
	for kind: Array in counts:
		var card: String = kind[0]
		var copies := int(counts[kind])
		var mark := _mark_text(card)
		if not mark.is_empty():
			lines.append(mark + (" ×%d" % copies if copies > 1 else ""))
			continue
		var about: String = kind[1]
		lines.append(duel.card_name(card) + (" ×%d" % copies if copies > 1 else "") + (": " + about if not about.is_empty() and about != card else ""))
	return lines

## A first-game snake's venom on a hero is an enchantment of the snake's
## own card. That card's AbilityIcon and AbilityText describe the venom,
## and they are shown for it, not the snake's portrait and card text
## (player report #271). The first game's Distortion Wall paralysis is
## likewise a mark of the wall's own card on the hero: the original shows
## the wall's AbilityIcon and its "Paralysis" text, not the wall (#422; the
## second game has its own EWLD card for it). "" for any other
## enchantment. (A grass snake's growth and a lake snake's weakening are
## not listed at all, see _listed; other creature cards' AbilityText is an
## activated ability's, not a mark's.)
func _mark_text(card: String) -> String:
	if card not in ["TRSN", "SWSN", "WLDT"]: return ""
	var row: Dictionary = profile.table("CombatSpells").get(card, {})
	if int(row.get("AbilityIcon", 0)) <= 0: return ""
	var text := str(row.get("AbilityText", ""))
	return "" if text.is_empty() else profile.text(text)

## A control enchantment's tooltip lines (a remake addition): whose hero cast it, and why it has
## no effect when an older one is overruled by the latest or it sleeps in the Colourless Plane.
## Its strip icon also sits in the battle history's side frame: blue for the viewer's, red for
## the opponent's.
func _control_note(subject: int, enchantment: Dictionary) -> String:
	var note := ELRemakeText.t("Cast by your hero." if int(enchantment.owner) == _history_side() else "Cast by the opposing hero.", profile)
	if profile.id == "el2" and duel.in_plane(subject):
		note += "\n" + ELRemakeText.t("Asleep: control has no effect in the Colourless Plane.", profile)
	else:
		var latest := -1
		for e: Dictionary in duel.creatures[subject].enchantments:
			if e.card in ELCatalog.CONTROL: latest = int(e.id)
		if latest != int(enchantment.id): note += "\n" + ELRemakeText.t("Overruled: only the latest control enchantment has effect.", profile)
	return note

## An enchantment's icon: a creature mark's AbilityIcon, else the card's.
func _enchantment_icon(card: String) -> Texture2D:
	return profile.icon_at(int(profile.table("CombatSpells")[card].AbilityIcon)) if not _mark_text(card).is_empty() else profile.card_icon(card)

## The card of an enchantment or a creature, or the version of it that an Allods rune made:
## that one has a name and a text of its own.
static func _worn_version(enchantment: Dictionary) -> String:
	return ELAllodsRunes.dressed(String(enchantment.card), str(enchantment.get("rune", "")))

## An enchantment's name and card text (a creature mark's own text alone).
func _enchantment_tip(card: String, about := "") -> String:
	var mark := _mark_text(card)
	return mark if not mark.is_empty() else "%s\n%s" % [duel.card_name(card), about if not about.is_empty() else profile.card_description(card)]

## An original control's tooltip text from the Controls table, else "".
func _control_tip(control: String) -> String:
	if profile == null: return ""
	var key := profile.id + ":" + control
	if not _control_tips.has(key):
		_control_tips[key] = ""
		for row: Dictionary in profile.table("Controls").values():
			if str(row.get("Name", "")) == control and not str(row.get("ToolTip", "")).is_empty(): _control_tips[key] = profile.text(str(row.ToolTip))
	return String(_control_tips[key])

## A battle, save or setup message: always shown.
func _notice(text: String) -> void:
	notice.text = text
	notice.visible = true
	_hint_ms = -1
	_hint_control = null

## A remake prompt, refusal or hover readout in combat. The original has none
## (only the cursor and the phase box prompt), so it shows with the helper
## overlay only. It goes after HINT_SECONDS unless a target is still awaited
## (see _expire_hint).
func _hint(text: String) -> void:
	notice.text = text
	notice.visible = helper_overlay()
	_hint_ms = Time.get_ticks_msec()
	_hint_control = null

## A hand or artifact item's readout while the pointer is over it; it goes
## when the pointer leaves (on a touch screen, where a tap leaves the pointer
## on the item, after HINT_SECONDS like any hint).
func _hover_hint(text: String, control: Control) -> void:
	_hint(text)
	_hint_control = control

func _hover_hint_left(control: Control) -> void:
	if _hint_control != control: return
	_hint_control = null
	_hint_ms = -1
	notice.visible = false

func _expire_hint() -> void:
	if _hint_ms < 0 or notice == null or not notice.visible: return
	if Time.get_ticks_msec() - _hint_ms < HINT_SECONDS * 1000.0: return
	if not ELTouchInput.enabled and is_instance_valid(_hint_control) and get_viewport().gui_get_hovered_control() == _hint_control: return
	if selection >= 0 or not ability_selection.is_empty() or (power_dialog != null and power_dialog.visible) or not _hand_drag.is_empty(): return
	_hint_ms = -1
	_hint_control = null
	notice.visible = false

## A tap or click on open ground (no figure, nothing awaiting a target): the
## selected character's readouts, its tooltip and the remake notice go.
func _clear_inspection() -> void:
	if selection >= 0 or not ability_selection.is_empty() or (power_dialog != null and power_dialog.visible) or (_hot_seat() and hot_pending): return
	if combat_tip != null: combat_tip.hide_tip()
	if notice != null: notice.visible = false
	_hint_ms = -1
	_hint_control = null
	if selected_creature >= 0:
		selected_creature = -1
		inspect_graveyard = false
		_refresh()

func _spec_name(code: String) -> String:
	return _spec_text(code, "Name", code)

func _spec_text(code: String, field: String, fallback: String) -> String:
	var specs := profile.table("HeroesSpecs")
	var value := _original_text(str(specs.get(code, {}).get(field, "")), "")
	# Some Etherlords II releases leave the alternate Dragon Skin text blank.
	if value.is_empty() and code == "DRSL":
		value = _original_text(str(specs.get("DRSK", {}).get(field, "")), "")
	return fallback if value.is_empty() else value

func _log_target(data: Dictionary) -> String:
	var target := int(data.get("target", -1))
	if target in [0, 1]: return _hero_name(target)
	var card := str(data.get("target_card", duel.entity(target).get("card", "")))
	return duel.card_name(card) if not card.is_empty() else _t("Creature")

## Log outcomes once, as the battle presents them. Only the current player's
## private hand is named. Hot-seat players share this log across handovers.
func _log_battle_outcome(data: Dictionary) -> void:
	var line := ""
	var source := str(data.get("source_card", ""))
	match String(data.kind):
		"draw", "discard", "return_card":
			var side := int(data.side)
			var hero := _hero_name(side)
			var reveal := not demo and not _hot_seat() and _local_side(side)
			var card := duel.card_name(data.card) if reveal else ""
			match String(data.kind):
				"draw":
					line = _t("%s draws %s.") % [hero, card] if reveal else _t("%s draws a spell.") % hero
				"return_card":
					line = _t("%s returns %s to hand.") % [hero, card] if reveal else _t("%s returns a spell to hand.") % hero
				"discard":
					if source == "BATT" and data.get("reason") == "death":
						if reveal: _log(_t("The dying Bat made you discard %s.") % card)
						else: _log(_t("The dying Bat makes %s discard a spell.") % hero)
						return
					line = _t("%s discards %s.") % [hero, card] if reveal else _t("%s discards a spell.") % hero
					if data.get("hand_limit", false):
						_log(_t("%s (five-spell hand limit)") % line)
						return
		"discard_answer":
			line = _t("%s triggers when discarded.") % duel.card_name(data.card)
		"damage":
			line = _t("%s takes %d damage.") % [_log_target(data), data.amount]
		"heal":
			if data.amount > 0: line = _t("%s recovers %d health.") % [_log_target(data), data.amount]
			elif data.amount < 0: line = _t("%s loses %d health.") % [_log_target(data), -int(data.amount)]
			if data.has("card"): source = str(data.card)
			if data.get("skill") == "REGN": line = _t("%s regenerates 1 health.") % _log_target(data)
		"death":
			line = _t("%s dies.") % _log_target(data)
		"exile":
			line = _t("%s is exiled.") % _log_target(data)
		"unsummon":
			var owner := int(data.get("original_owner", data.get("owner", -1)))
			if owner in [0, 1]: line = _t("%s returns to the hand of %s.") % [_log_target(data), _hero_name(owner)]
		"army_changed":
			line = _t("%s comes under the control of %s.") % [_log_target(data), _hero_name(data.side)]
		"enchant":
			line = _t("%s takes effect on %s.") % [duel.card_name(data.card), _log_target(data)]
		"disenchant":
			line = _t("%s is removed from %s.") % [duel.card_name(data.card), _log_target(data)]
		"grave_removed":
			line = _t("%s leaves the graveyard of %s.") % [duel.card_name(data.card), _hero_name(data.side)]
		"regenerate":
			line = _t("%s regenerates.") % _log_target(data)
		"rest":
			line = _t("%s is forced to rest.") % _log_target(data)
		"barrier":
			line = _t("Energy Barrier reduces the damage to %s.") % _log_target(data)
		"lifeguard":
			line = _t("Lifeguard protects %s from the hit.") % _log_target(data)
		"feedback":
			line = _t("Damage aimed at %s is reflected.") % _log_target(data)
		"redirect":
			line = _t("Damage aimed at %s is redirected to its creatures.") % _log_target(data)
	if line.is_empty(): return
	if not source.is_empty() and not (data.kind == "enchant" and source == data.get("card")):
		line = _t("%s (during %s)") % [line, duel.card_name(source)]
	_log(line)

## Notes the card and owner of every character an event names, while the
## rules still hold it, for the play history shown later.
func _history_remember(data: Dictionary) -> void:
	for field: String in ["source", "target", "from", "to", "id"]:
		var id := int(data.get(field, -1)) if data.get(field) is int or data.get(field) is float else -1
		if id >= 2 and duel.creatures.has(id):
			_history_seen[id] = {"card": String(duel.creatures[id].card), "owner": int(duel.creatures[id].owner)}
	if data.get("kind") == "summon" and data.get("creature") is Dictionary:
		var c: Dictionary = data.creature
		_history_seen[int(c.id)] = {"card": String(c.get("card", "")), "owner": int(c.get("owner", -1))}
	if data.get("kind") == "ability" and int(data.get("source", -1)) >= 0 and not data.has("history_card"):
		data.history_card = _ability_card_of(int(data.source), String(data.get("ability", "")))

## A character's picture and name for the play history.
func _history_face(id: int, fallback_card := "") -> Array:
	if id in [0, 1]: return [portraits[id].texture if id < portraits.size() else null, _hero_name(id)]
	var card := String(_history_seen.get(id, {}).get("card", fallback_card))
	if card.is_empty(): card = String(duel.entity(id).get("card", ""))
	if card.is_empty(): return [null, _t("Creature")]
	return [profile.card_icon(card), duel.card_name(card)]

func _history_owner(id: int) -> int:
	if id in [0, 1]: return id
	if duel.creatures.has(id): return int(duel.creatures[id].owner)
	return int(_history_seen.get(id, {}).get("owner", -1))

func _note_history_round(number: int) -> void:
	if number <= _history_round: return
	_history_round = number
	battle_history.begin(-1, "round", -1, null, _t("Round %d") % number, "")
	battle_history.close()

## Feeds the play history (ELBattleHistory) with an event as it is shown:
## casts, abilities, artifacts and attacks open a play, and what they do to
## characters until the next play or phase goes on it.
func _note_history(data: Dictionary) -> void:
	if battle_history == null or duel == null or profile == null: return
	# Start-of-round effects can arrive before the attack phase notice. Use
	# the event's stamp so queued plays stay on the right side of the marker.
	_note_history_round(int(data.get("shown", {}).get("round", data.get("round", 0))))
	var kind := String(data.get("kind", ""))
	match kind:
		"combat_event", "astronomical_effect":
			var code := str(data.get("code", ""))
			if code not in ELAstronomicalEvents.CODES or not duel.setup.get("astronomical_events", false): return
			battle_history.begin(int(data.get("side", -1)), "astronomical", -1, null, _t("Astronomical event"), ELAstronomicalEvents.description(profile, code))
			if kind == "combat_event": battle_history.close()
		"astronomical_result":
			if battle_history.current_entry().get("kind") != "astronomical": return
			var detail := ""
			match str(data.get("code", "")):
				"ADMN": detail = _t("Ether channels: +%d") % int(data.amount)
				"CRDS": detail = _t("Creature survived" if data.survived else "Creature destroyed")
				"CRRG": detail = _t("Returned from graveyard")
				"ENDS": detail = _t("Dispelled: %s" if data.success else "Resisted dispel: %s") % duel.card_name(str(data.enchantment))
			_history_change(int(data.get("target", -1)), {"detail": detail}, str(data.get("target_card", "")))
			battle_history.close()
		"cast":
			if data.get("script", false) and int(data.get("side", -1)) < 0: return
			var card := String(data.get("card", ""))
			var version := _worn_version(data)
			battle_history.begin(int(data.get("side", -1)), "cast", -1, profile.card_icon(card), duel.card_name(version), _history_text(version, int(data.get("side", -1)), not data.get("script", false)))
			battle_history.current_entry().card = card
			if not duel.is_summon(card): _history_target(int(data.get("target", -1)), card)
		"artifact":
			var card := String(data.get("card", ""))
			var title := String(data.get("title", data.get("artifact", duel.card_name(card))))
			battle_history.begin(int(data.get("side", -1)), "artifact", int(data.get("side", -1)), _history_artifact(str(data.get("artifact", "")), card), title, _history_text(card))
			_history_target(int(data.get("target", -1)), card)
		"ability":
			var source := int(data.get("source", -1))
			if source < 0: return
			var card := String(data.get("history_card", data.get("notice_card", data.get("user_card", ""))))
			var row: Dictionary = profile.table("CombatSpells").get(card, {})
			var icon_index := int(row.get("AbilityIcon", 0))
			var icon: Texture2D = profile.icon_at(icon_index) if icon_index > 0 else (profile.card_icon(card) if not card.is_empty() else _history_face(source)[0])
			var title := _t(String(data.get("name", ""))) if not String(data.get("name", "")).is_empty() else duel.card_name(card)
			var about := profile.text(str(row.get("AbilityText", "")))
			var user: String = _history_face(source, String(data.get("user_card", "")))[1]
			battle_history.begin(_history_owner(source), "ability", source, icon, title, user + ("
" + about if not about.is_empty() and about != title else ""))
			var target := int(data.get("target", -1))
			if target != source: _history_target(target, "")
		"strike":
			var from := int(data.get("from", -1))
			var to := int(data.get("to", -1))
			if from < 0 or to < 0 or battle_history.current_attack(from, to) >= 0: return
			var face := _history_face(from)
			var card := String(_history_seen.get(from, {}).get("card", duel.entity(from).get("card", "")))
			battle_history.begin(_history_owner(from), "attack", from, face[0], face[1], profile.card_description(card) if not card.is_empty() else "")
			_history_target(to, "")
		"damage":
			_history_change(int(data.get("target", -1)), {"delta": -int(data.get("amount", 0))}, String(data.get("target_card", "")))
		"heal":
			if int(data.get("amount", 0)) != 0: _history_change(int(data.get("target", -1)), {"delta": int(data.amount)}, String(data.get("target_card", "")))
		"death", "exile":
			_history_change(int(data.get("target", -1)), {"died": true}, String(data.get("target_card", "")))
		"summon":
			if data.get("creature") is Dictionary:
				var c: Dictionary = data.creature
				# A creature card's own summon is the play itself, not its target.
				var play := battle_history.current_entry()
				if play.get("kind") == "cast" and play.get("card") == String(c.get("card", "")):
					battle_history.forget_target(int(c.id))
				else: _history_change(int(c.id), {"summoned": true}, String(c.get("card", "")))
		"boon":
			var told := ": ".join(ELExpeditionBuilds.answer_text(profile, data, String(data.card)))
			var id := int(data.get("source", data.side))
			var lines := PackedStringArray([battle_history.target_detail(id), told])
			_history_change(id, {"detail": "\n".join(lines).strip_edges()}, String(data.card) if id >= 2 else "")
		"enchant":
			_history_change(int(data.get("target", -1)), {"enchanted": true}, "")
		"disenchant":
			# Which enchantment a dispel took, not only whose (#456).
			if not data.get("dispelled", false): return
			var id := int(data.get("target", -1))
			var lines := PackedStringArray([battle_history.target_detail(id), _t("Dispelled: %s") % duel.card_name(str(data.get("card", "")))])
			_history_change(id, {"detail": "\n".join(lines).strip_edges()}, str(data.get("target_card", "")))
		"spec":
			var side := int(data.get("side", -1))
			if side not in [0, 1]: return
			var code := String(data.get("spec", ""))
			battle_history.insert(side, "spec", side, _specialisation_icon(side), _spec_name(code), _spec_text(code, "Desc", ""))
		"phase", "turn_cleanup", "combat_end", "upkeep":
			battle_history.close()

## A card's text for the play history: its description, unless that only
## repeats the name.
func _history_text(card: String, side := -1, from_hand := false) -> String:
	var about := _hand_text(card, side) if from_hand else profile.card_description(card)
	var lines := PackedStringArray([] if about.is_empty() or about == card or about == duel.card_name(card) else [about])
	if side >= 0: lines.append_array(ELExpeditionBuilds.rules_lines(duel, side, card))
	return "\n".join(lines)

func _history_target(target: int, card: String) -> void:
	if target < 0 or (target >= 2 and _history_face(target)[0] == null): return
	_history_change(target, {}, "")

func _history_change(id: int, change: Dictionary, card: String) -> void:
	if id < 0 or not battle_history.has_current(): return
	var face := _history_face(id, card)
	battle_history.touch(id, face[0], face[1], change, _history_owner(id))

## The battle log (L) keeps the whole battle, up to LOG_LINES lines, and
## scrolls with the wheel or its bar; it follows the newest line unless the
## player has scrolled up to read.
const LOG_LINES := 1000
## Lines were logged that the log's text box does not hold yet (_show_log).
var _log_stale := false

func _log(text: String) -> void:
	logs.append(text)
	if logs.size() > LOG_LINES:
		logs.pop_front()
	_log_stale = true

## Brings the log's text box up to date, while it is shown and at most once a
## frame (_process): setting its text lays out every kept line again, which
## took tens of milliseconds for each logged line of a long battle, and many
## copies of one enchantment log a line each for one event.
func _show_log() -> void:
	if not _log_stale or log_text == null or not log_text.visible: return
	_log_stale = false
	log_text.text = "\n".join(logs)

func _style(fill: Color, border := Color("344441")) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	return style

func _label(text: String, size := 18, color := INK) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label

func _button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(action)
	return button

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	ui = Control.new()
	layer.add_child(ui)
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var theme := Theme.new()
	theme.default_font_size = 16
	for kind in ["Button", "OptionButton"]:
		theme.set_stylebox("normal", kind, _style(Color("161913e8"), Color("66523a")))
		theme.set_stylebox("hover", kind, _style(Color("353329"), ACCENT))
		theme.set_stylebox("pressed", kind, _style(Color("483b2e"), ACCENT))
		theme.set_stylebox("disabled", kind, _style(Color("17171188")))
		theme.set_color("font_color", kind, INK)
		theme.set_color("font_disabled_color", kind, Color("81918b"))
	ui.theme = theme
	symbols = ELCombatSymbols.new()
	ui.add_child(symbols)
	notices = ELCombatNotices.new()
	notices.describe_card = card_tooltip
	# Its tooltips are drawn by the battle overlay, like the panel's.
	notices.theme = ELCombatTooltip.hidden_theme()
	ui.add_child(notices)
	affect_strip = ELAffectStrip.new()
	affect_strip.battle_tooltips = true
	affect_strip.theme = ELCombatTooltip.hidden_theme()
	ui.add_child(affect_strip)
	battle_history = ELBattleHistory.new()
	battle_history.visible = bool(settings.values.get("battle_history", true))
	notices.icons_hidden = battle_history.visible
	ui.add_child(battle_history)
	status = _label("Choose your original game content from Menu.", 14, Color("e9e4d4"))
	status.position = Vector2(20, 16)
	status.add_theme_color_override("font_shadow_color", Color.BLACK)
	status.add_theme_constant_override("shadow_offset_y", 1)
	status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(status)
	menu_button = _button("Menu", func(): menu.visible = not menu.visible)
	ui.add_child(menu_button)
	menu_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	menu_button.offset_left = -112
	menu_button.offset_right = -16
	menu_button.offset_top = 12
	menu_button.offset_bottom = 46
	menu = PanelContainer.new()
	ui.add_child(menu)
	menu.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	menu.offset_left = -310
	menu.offset_right = -16
	menu.offset_top = 56
	# Longer (translated) captions widen it to the left, not off the screen.
	menu.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	menu.add_theme_stylebox_override("panel", _style(Color("111710f5")))
	menu.visible = false
	menu.visibility_changed.connect(func():
		if menu.visible: ELUiSounds.cover(menu, _shown_profile())
		if menu.visible: menu.move_to_front())
	var menu_scroll := ScrollContainer.new()
	menu_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	menu_scroll.follow_focus = true
	menu.add_child(menu_scroll)
	var menu_rows := VBoxContainer.new()
	menu_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu_rows.add_theme_constant_override("separation", 8)
	menu_scroll.add_child(menu_rows)
	var fit_menu := func():
		var height := menu_rows.get_combined_minimum_size().y + menu.get_theme_stylebox("panel").get_minimum_size().y
		menu.offset_bottom = minf(menu.offset_top + height, ui.size.y - 16.0)
	ui.resized.connect(fit_menu)
	menu_rows.minimum_size_changed.connect(fit_menu, CONNECT_DEFERRED)
	# The title and a close button (Esc closes it too).
	var menu_head := HBoxContainer.new()
	menu_rows.add_child(menu_head)
	var menu_title := _label("DUEL", 20, ACCENT)
	menu_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu_head.add_child(menu_title)
	var menu_close := _button("×", _close_remake_menu)
	menu_close.name = "Close"
	menu_close.tooltip_text = "Close (Esc)"
	menu_close.custom_minimum_size = Vector2(34, 30)
	menu_close.add_theme_font_size_override("font_size", 20)
	menu_head.add_child(menu_close)
	profile_select = OptionButton.new()
	profile_select.add_item("Etherlords I", 0)
	profile_select.add_item("Etherlords II", 1)
	for i in 2:
		profile_select.set_item_disabled(i, not profiles.has("el1" if i == 0 else "el2"))
	profile_select.item_selected.connect(func(i: int):
		if _arena_battle != null:
			profile_select.select(1)
			_notice("Return to the main menu to pause the Arena run first.")
			return
		demo = false
		_start("el1" if i == 0 else "el2")
		menu.hide())
	menu_rows.add_child(profile_select)
	# Internal two-local-sides switch for prepared checks. Not shown: local
	# two-player play goes through the original HotSeat duel and its hand-over.
	mode_select = OptionButton.new()
	mode_select.add_item("Practice AI")
	mode_select.add_item("Two local sides")
	mode_select.item_selected.connect(func(_i: int): _refresh())
	mode_select.visible = false
	menu_rows.add_child(mode_select)
	menu_rows.add_child(_button("Main menu", _show_front_menu))
	menu_rows.add_child(_button("Duel screen…", _open_duel_screen))
	menu_rows.add_child(_button("Practice setup / Spellbooks…", _open_setup))
	menu_rows.add_child(_button("Campaigns…", _open_campaigns))
	menu_rows.add_child(_button("Save duel [F5]", _save_duel))
	menu_rows.add_child(_button("Load duel [F9]", _load_duel))
	menu_rows.add_child(_button("Surrender campaign battle", _surrender_encounter))
	menu_rows.add_child(_button("Surrender duel round", _surrender_round))
	menu_rows.add_child(_button("Watch / stop demo", func():
		if _arena_battle != null:
			_notice("Return to the main menu to pause the Arena run first.")
			return
		if _campaign_battle() != null:
			_notice("Finish or surrender the campaign battle first.")
			return
		demo = not demo
		if demo and profile != null: _start(profile.id, match_options)
		menu.hide()
		_refresh()))
	menu_rows.add_child(_button("Game files…", _content_menu))
	menu_rows.add_child(_button("Options…", _open_battle_options))
	menu_rows.add_child(_button("Show / hide battle log [L]", func():
		log_text.visible = not log_text.visible
		menu.hide()))
	menu_rows.add_child(_label("Right-drag: orbit   Wheel: zoom\nR: reset camera   Space: end phase", 13, MUTED))
	log_text = RichTextLabel.new()
	ui.add_child(log_text)
	log_text.add_theme_font_size_override("normal_font_size", 14)
	log_text.add_theme_color_override("default_color", Color("e5e7d9"))
	log_text.add_theme_color_override("font_shadow_color", Color.BLACK)
	log_text.add_theme_constant_override("shadow_offset_x", 1)
	log_text.add_theme_constant_override("shadow_offset_y", 1)
	# Scrollable (wheel and bar); while shown it takes the pointer over its
	# own corner only.
	log_text.scroll_active = true
	log_text.scroll_following = true
	log_text.mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := StyleBoxFlat.new()
	shade.bg_color = Color(0, 0, 0, 0.35)
	shade.set_content_margin_all(4)
	log_text.add_theme_stylebox_override("normal", shade)
	log_text.visible = false
	hud_root = Control.new()
	hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# The battle panel's controls (hand cards, tabs, strip, buttons) answer the
	# mouse and their hotkeys only, as in both originals: a click must not
	# leave one focused for Enter or Space to work again (player report #362).
	hud_root.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	ui.add_child(hud_root)
	hud = ELHudFrame.new()
	hud_root.add_child(hud)
	rail = ELCombatRail.new()
	hud_root.add_child(rail)
	rail.tab_selected.connect(func(_artifacts: bool): _refresh())
	rail.strip_selected.connect(func(graveyard: bool):
		inspect_graveyard = graveyard
		_refresh())
	rail.strip_item.connect(_strip_pressed)
	for key: String in GAP_KEYS:
		var panel := ELCombatGapPanel.new()
		hud_root.add_child(panel)
		gap_panels.append(panel)
		panel.slide_changed.connect(_gap_slide_chosen.bind(key))
	gap_panel = gap_panels[0]
	combat_watch = ELCombatWatch.new()
	add_child(combat_watch)
	lane_runner = ELLaneRunner.new()
	add_child(lane_runner)
	for side in 2:
		var portrait := TextureRect.new()
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_SCALE
		portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hud_root.add_child(portrait)
		portraits.append(portrait)
		var button := _button("", _portrait_pressed.bind(side))
		button.button_down.connect(_portrait_down.bind(side))
		# The original portraits show no hover or press highlight.
		for style: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
			button.add_theme_stylebox_override(style, StyleBoxEmpty.new())
		button.focus_mode = Control.FOCUS_NONE
		button.set_meta("hero_side", side)
		hud_root.add_child(button)
		hero_buttons.append(button)
		var values := _label("", 13)
		values.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		values.mouse_filter = Control.MOUSE_FILTER_IGNORE
		# The rail draws the values in the original's boxes; this text stays
		# as the values' plain record.
		values.visible = false
		hud_root.add_child(values)
		hero_values.append(values)
		var name_label := _label("", 12)
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_label.add_theme_color_override("font_shadow_color", Color.BLACK)
		name_label.add_theme_constant_override("shadow_offset_y", 1)
		name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hud_root.add_child(name_label)
		hero_names.append(name_label)
	# Godot's own tooltips stay invisible over the battle panel; ELCombatTooltip
	# draws them in the original frame.
	hud_root.theme = ELCombatTooltip.hidden_theme()
	phase_label = _label("DUEL", PHASE_CAPTION_FONT_SIZE, ELCombatRail.COUNT_COLOR)
	phase_label.clip_text = true
	# The original caption: bold Arial in the counts' gold, cap height 10 px
	# at 1024x768 ("Фаза атаки" in the second game's oval).
	var phase_font := SystemFont.new()
	phase_font.font_names = PackedStringArray(["Arial", "Liberation Sans", "Arimo", "DejaVu Sans"])
	phase_font.font_weight = 700
	# A distance field, drawn smooth: sharp at every battle interface size
	# (the panel is enlarged in whole pixels).
	phase_font.multichannel_signed_distance_field = true
	phase_font.msdf_pixel_range = 16
	phase_font.msdf_size = 48
	phase_label.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	phase_label.add_theme_font_override("font", phase_font)
	phase_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	phase_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	phase_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hud_root.add_child(phase_label)
	attack_button = ELCutPartButton.new()
	attack_button.pressed.connect(_attack_all)
	attack_button.tooltip_text = "Attack with all ready creatures"
	end_face = ELCutPartButton.new()
	end_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_root.add_child(end_face)
	end_button = _button("", _end_phase)
	auto_button = ELCutPartButton.new()
	auto_button.pressed.connect(_toggle_auto)
	auto_button.disabled = true
	hud_root.add_child(auto_button)
	auto_off_button = ELCutPartButton.new()
	auto_off_button.pressed.connect(func(): _set_auto(false))
	auto_off_button.visible = false
	hud_root.add_child(auto_off_button)
	game_menu_button = ELCutPartButton.new()
	game_menu_button.visible = false
	# Neither original battle screen has a menu control (no Controls entry
	# under CombatScreen); the remake's access stays in the corner but its art
	# shows only while the pointer is over it.
	game_menu_button.modulate.a = 0.0
	game_menu_button.mouse_entered.connect(func(): game_menu_button.modulate.a = 1.0)
	game_menu_button.mouse_exited.connect(func(): game_menu_button.modulate.a = 0.0)
	game_menu_button.pressed.connect(_open_game_menu)
	game_menu_button.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			menu.visible = not menu.visible
			game_menu_button.accept_event())
	hud_root.add_child(game_menu_button)
	attack_button.disabled = true
	end_button.disabled = true
	end_face.mirror = end_button
	# The click lands on end_button, not on the socket art that carries the
	# original control (CombatMenu2) and its sound: play that sound here.
	end_button.pressed.connect(func(): if is_instance_valid(end_face) and profile != null: ELUiSounds.play(profile, str(end_face.get_meta("ui_sound", ""))))
	for button: ELCutPartButton in [attack_button, auto_button, end_face]:
		button.shutter = true
		button.push_on_hover = true
		button.dim_disabled = false
		button.focus_mode = Control.FOCUS_NONE
	hud_root.add_child(attack_button)
	end_button.focus_mode = Control.FOCUS_NONE
	hud_root.add_child(end_button)
	notice = _label("", 12, INK)
	notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notice.add_theme_color_override("font_shadow_color", Color.BLACK)
	notice.add_theme_constant_override("shadow_offset_y", 1)
	notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_root.add_child(notice)
	hand_frames = Control.new()
	hand_frames.clip_contents = true
	hand_frames.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hand_frames.draw.connect(_draw_hand_frames)
	hud_root.add_child(hand_frames)
	card_scroll = ScrollContainer.new()
	card_scroll.mouse_force_pass_scroll_events = false
	card_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	hud_root.add_child(card_scroll)
	card_scroll.get_h_scroll_bar().value_changed.connect(func(_value: float): hand_frames.queue_redraw())
	hand = HBoxContainer.new()
	# Cards sit on the panel's 53 px slots.
	hand.add_theme_constant_override("separation", ELListLook.ITEM_GAP)
	card_scroll.add_child(hand)
	card_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	rail.hand_scroll = card_scroll
	combat_tip = ELCombatTooltip.new()
	affect_strip.inspect_requested.connect(combat_tip.inspect_control)
	combat_tip.describe = _tip_content
	combat_tip.describe_figure = _figure_tip
	combat_tip.blocked = func() -> bool: return _overlay_open() or orbiting
	combat_tip.touch = touch_input
	hud_root.add_child(combat_tip)
	emote_view = ELDuelEmoteView.new()
	emote_view.chosen.connect(_emote_chosen)
	emote_view.mute_toggled.connect(func():
		_emote_muted = not _emote_muted
		if _emote_muted: emote_view.hush(1 - emote_view.own))
	ui.add_child(emote_view)
	ui.resized.connect(_layout_hud)
	# 4:3 windows share one stretched canvas size; the pixel floor follows the window.
	get_window().size_changed.connect(_layout_hud)
	inspector = PanelContainer.new()
	ui.add_child(inspector)
	inspector.add_theme_stylebox_override("panel", _style(Color("111710ed")))
	inspector.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	inspector.offset_left = 20
	inspector.offset_right = 350
	inspector.offset_top = -430
	inspector.offset_bottom = -180
	var inspector_scroll := ScrollContainer.new()
	inspector_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	inspector.add_child(inspector_scroll)
	inspector_rows = VBoxContainer.new()
	inspector_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inspector_scroll.add_child(inspector_rows)
	inspector.hide()
	power_dialog = ELCombatManaPanel.new()
	power_dialog.name = "ManaPanel"
	hud_root.add_child(power_dialog)
	power_amount = power_dialog.amount
	# The spell and value the choice is for, and what it will do, are remake
	# readouts on the X/limit tooltip.
	power_heading = _label("", 15)
	power_heading.hide()
	power_preview = _label("", 15)
	power_preview.hide()
	hud_root.add_child(power_heading)
	hud_root.add_child(power_preview)
	power_dialog.changed.connect(func(_value: int):
		_preview_power()
		_power_tooltip())
	power_dialog.confirmed.connect(_confirm_power)
	power_dialog.cancelled.connect(_cancel_power)
	_layout_hud()

## The remake menu (top right) closes: its close button or Esc.
func _close_remake_menu() -> void:
	if menu == null or not menu.visible: return
	menu.hide()
	_refresh()

func _overlay_open(beside_power := false) -> bool:
	if allods and allods.blocking(): return true
	if game_console != null and game_console.visible: return true
	if _network_battle_chat != null and _network_battle_chat.visible: return true
	if ELWikiScreen.is_open(): return true
	if puzzle_mode != null and puzzle_mode.blocking(): return true
	if _expedition_screen != null and _expedition_screen.visible: return true
	if _arena_screen != null and _arena_screen.visible: return true
	return (first_tutorial != null and first_tutorial.visible) or (options_host != null and options_host.is_visible_in_tree()) or movie_player != null or (front_menu != null and front_menu.is_visible_in_tree()) or (setup_panel != null and setup_panel.visible) or (menu != null and menu.visible) or (settings_dialog != null and settings_dialog.visible) or (campaign_setup != null and campaign_setup.visible) or (not beside_power and power_dialog != null and power_dialog.visible) or (tutorial_quit != null and tutorial_quit.visible) or (esc_menu != null and esc_menu.visible) or (replay_quit != null and replay_quit.visible) or replay_inventory != null or _round_deck != null

func _console_visibility(opened: bool) -> void:
	if opened and _network_battle_chat != null and _network_battle_chat.visible:
		_set_network_chat_open(false)
	if campaign_view != null: campaign_view.console_open = opened
	if not opened and (campaign_view == null or not campaign_view.visible): _refresh()

func _console_refresh() -> void:
	selection = -1
	selection_power = 0
	exchange_target = -1
	selected_creature = -1
	ability_selection.clear()
	_refresh()

## First game: the tutorial panel of battles (one per view, sharing the
## settings' tutorial with the map).
func _first_tutorial_panel() -> ELFirstTutorialPanel:
	if first_tutorial == null or first_tutorial.profile != profile:
		if first_tutorial != null: first_tutorial.queue_free()
		first_tutorial = ELFirstTutorialPanel.new()
		ui.add_child(first_tutorial)
		first_tutorial.build(profile, ELFirstTutorial.for_settings(settings), ELFirstTutorial.COMBAT)
	first_tutorial.set_volume(float(settings.values.get("effects", 1.0)))
	return first_tutorial

## A battle opened for a player (campaign, Duel mode, practice): the first
## game's combat screen event.
func _first_tutorial_battle() -> void:
	if first_tutorial != null: first_tutorial.close()
	if duel == null or profile == null or profile.id != "el1" or demo: return
	_first_tutorial_panel().fire("COMBAT_SCREEN")

## The game's Options screen (the original pages and the remake's) from a
## place without an Options button of its own, on `page`. Without the
## original art, the remake's pages open in a dialog of their own.
func _open_settings(page := "graphics") -> void:
	menu.hide()
	if profile != null and ELFrontMenu.supports(profile):
		var host := _battle_host()
		if host != null:
			host.open_hosted("options", true, "settings")
			host.options_ui.show_page(page)
			options_layer.show()
			host.show()
			return
	_open_settings_dialog()

## The remake's pages in a dialog (no original Options art).
func _open_settings_dialog() -> void:
	if settings_dialog != null: settings_dialog.queue_free()
	settings_dialog = AcceptDialog.new()
	settings_dialog.title = _t("Options")
	settings_dialog.ok_button_text = _t("Close")
	_settings_kit = null
	_settings_menu = null
	settings_dialog.theme = _settings_theme()
	add_child(settings_dialog)
	ELUiSounds.cover(settings_dialog, _shown_profile())
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	settings_dialog.add_child(body)
	var tabs := TabContainer.new()
	tabs.name = "Pages"
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tabs.custom_minimum_size = Vector2(660, 520)
	body.add_child(tabs)
	remake_session(null, "open")
	for row: Array in remake_pages(null):
		var scroll := ScrollContainer.new()
		scroll.name = str(row[0])
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		tabs.add_child(scroll)
		tabs.set_tab_title(tabs.get_tab_count() - 1, str(row[1]))
		var margin := MarginContainer.new()
		margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for side: String in ["left", "right", "top", "bottom"]: margin.add_theme_constant_override("margin_" + side, 12)
		scroll.add_child(margin)
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 14)
		margin.add_child(column)
		build_remake_page(null, str(row[0]), column, null)
	var tools := HBoxContainer.new()
	tools.add_theme_constant_override("separation", 10)
	body.add_child(tools)
	build_remake_page(null, "tools", tools, null)
	settings_dialog.visibility_changed.connect(func():
		if not settings_dialog.visible: remake_session(null, "apply")
		_refresh())
	settings_dialog.popup_centered(Vector2i(720, 660))
	_refresh()

# --- The remake's pages of the Options screen (ELOptionsScreen.remake_host) ---

## The menu whose Options screen shows the remake's pages being built (null
## in the dialog).
var _settings_menu: ELFrontMenu
## The settings when the Options screen opened: Cancel puts them back.
var _settings_before := {}
var _astronomy_wanted := false
var _research_wanted := false
## The page a restart or Game files leaves from: the Options screen is closed
## with OK first, so its original pages are kept too.
func _leave_settings() -> void:
	if is_instance_valid(_settings_menu) and _settings_menu.screen == "options" and _settings_menu.is_visible_in_tree():
		_settings_menu.options_ui.accept()
	elif settings_dialog != null and settings_dialog.visible: settings_dialog.hide()

## [id, title, parent page] of the remake's pages; "path_tracing" is reached
## from Graphics.
func remake_pages(_menu: ELFrontMenu) -> Array:
	var pages := []
	pages.append(["display", _t("Display"), ""])
	pages.append(["graphics", _t("Graphics"), ""])
	pages.append(["path_tracing", _t("Path tracing"), "graphics"])
	pages.append(["sound", _t("Sound and movies"), ""])
	pages.append(["interface", _t("Interface"), ""])
	pages.append(["gameplay", _t("Gameplay"), ""])
	pages.append(["hotkeys", _t("Hotkeys"), ""])
	if not ELGraphicsSDK.credits_bbcode().is_empty(): pages.append(["about", _t("About"), ""])
	return pages

## Fills the remake's page `id` into `column` (dressed in `kit`, the original
## art, when there is one).
func build_remake_page(owner: ELFrontMenu, id: String, column: Control, kit: ELMenuKit) -> void:
	_settings_menu = owner
	_settings_kit = kit
	_page_refreshers = []
	match id:
		"display": _display_page(column)
		"graphics": _graphics_page(column)
		"path_tracing": _path_tracing_page(column)
		"sound": _sound_page(column)
		"interface": _interface_page(column)
		"gameplay": _gameplay_page(column)
		"hotkeys": _hotkeys_page(column)
		"about": _about_page(column)
		"tools": _settings_tools(column)
	# Lists no wider than about half the frame, so a page never grows past it.
	if kit != null: ELMenuKit.refit(column, LIST_WIDEST)
	# Shown again later (pages are kept while the screen is open): what other
	# pages may have changed is brought up to date.
	if not _page_refreshers.is_empty():
		var refreshers := _page_refreshers
		column.set_meta("refresh", func():
			for refresher: Callable in refreshers:
				if refresher.is_valid(): refresher.call())

## The widest a setting's list gets on the Options screen's remake pages
## (design pixels; the frame's inside is about 550 wide).
const LIST_WIDEST := 250.0

## What the page being built updates when it is shown again.
var _page_refreshers: Array[Callable] = []

func _on_page_shown(refresher: Callable) -> void:
	_page_refreshers.append(refresher)

## The Options screen opened ("open"), was left with OK ("apply") or Cancel
## ("cancel"): the remake's settings as they were at the start come back.
func remake_session(_owner: ELFrontMenu, phase: String) -> void:
	match phase:
		"open":
			var adventure := _ai_game()
			_astronomy_wanted = ELAstronomicalEvents.enabled(adventure) if adventure != null else bool(settings.values.get("astronomical_events", true))
			_research_wanted = ELFirstResearch.enabled(adventure) if adventure != null else bool(settings.values.get("research_rules", false))
			_settings_before = {"values": settings.values.duplicate(true), "light_view": is_instance_valid(path_tracing) and path_tracing.lighting_view, "ai": ELAIChoice.of(_ai_game()),
				"hotkeys": {"el1": settings.hotkey_overrides("el1").duplicate(), "el2": settings.hotkey_overrides("el2").duplicate()}}
		"apply":
			var adventure := _ai_game()
			if adventure != null and ELAstronomicalEvents.enabled(adventure) != _astronomy_wanted:
				campaign_view.configure_astronomy(_astronomy_wanted)
			if adventure != null and ELFirstResearch.allowed(adventure) and ELFirstResearch.enabled(adventure) != _research_wanted:
				campaign_view.configure_research(_research_wanted)
			ELCrashReport.trace("settings: " + _options_summary())
			ELGraphicsSDK.write_owner_file(settings.values)
			if _settings_menu == null and not settings.save_file(): _notice(_t("Could not save preferences."))
		"cancel":
			if _settings_before.is_empty(): return
			var before: Dictionary = _settings_before.values
			for key: String in ELSettings.SHARED: settings.values[key] = before[key]
			ELAIChoice.store(_ai_game(), Dictionary(_settings_before.get("ai", {})))
			if before.has("movies"): settings.values.movies = before.movies
			for id: String in ["el1", "el2"]: settings.set_hotkeys(id, _settings_before.hotkeys[id])
			ELSettings.apply_window(settings.values)
			if is_instance_valid(path_tracing):
				path_tracing.set_enabled(bool(settings.values.path_tracing))
				path_tracing.lighting_view = bool(_settings_before.light_view) and path_tracing.enabled
			ELGraphicsSDK.write_owner_file(settings.values)
			_update_fps_counter()
			_apply_settings()
			for upscaler: ELIconUpscale in _upscalers(): upscaler.apply_all()
	if phase != "open": _settings_before = {}

## Export log and Game files, beside OK / Cancel.
func _settings_tools(row: Control) -> void:
	var export_log := Button.new()
	export_log.name = "ExportLog"
	export_log.text = _t("Export log…")
	export_log.focus_mode = Control.FOCUS_NONE
	export_log.tooltip_text = _t("Save or copy the game's log with the system information, to send it with a bug report.")
	export_log.pressed.connect(func(): ELUiSounds.cover(ELCrashReportBox.open(self, {}), _shown_profile()))
	row.add_child(export_log)
	# Adding, removing or switching games, outside a running campaign.
	if campaign_view == null and _campaign_battle() == null:
		var game_files := Button.new()
		game_files.name = "GameFiles"
		game_files.text = _t("Game files…")
		game_files.focus_mode = Control.FOCUS_NONE
		game_files.tooltip_text = _t("Add Etherlords or Etherlords II, remove one, or switch between them.")
		game_files.pressed.connect(func():
			_leave_settings()
			_open_content_setup())
		row.add_child(game_files)

func _hotkeys_page(page: VBoxContainer) -> void:
	var controls := HBoxContainer.new()
	page.add_child(controls)
	var edition_pick := OptionButton.new()
	edition_pick.add_item(_t("Etherlords I"))
	edition_pick.add_item(_t("Etherlords II"))
	edition_pick.select(1 if settings.edition == "el2" else 0)
	controls.add_child(edition_pick)
	var reset := _button(_t("Reset defaults"), func():
		settings.reset_hotkeys("el2" if edition_pick.selected == 1 else "el1")
		edition_pick.item_selected.emit(edition_pick.selected))
	controls.add_child(reset)
	var status := _label("", 14, ACCENT)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(status)
	var rows := VBoxContainer.new()
	page.add_child(rows)
	edition_pick.item_selected.connect(func(index: int): _show_hotkeys(rows, status, "el2" if index == 1 else "el1"))
	edition_pick.item_selected.emit(edition_pick.selected)

func _show_hotkeys(rows: VBoxContainer, status: Label, id: String) -> void:
	for child: Node in rows.get_children():
		rows.remove_child(child)
		child.queue_free()
	status.text = _t("Select a shortcut and press a new key or key combination. Esc cancels.")
	for group: String in ["Battle", "Map", "Shops"]:
		var box := _settings_box(rows, group)
		for action: String in ELSettings.HOTKEYS:
			var defaults := ELSettings.hotkey_defaults(id, action)
			if ELSettings.HOTKEYS[action][0] != group or defaults.is_empty(): continue
			var row := HBoxContainer.new()
			box.add_child(row)
			var caption := _label(_t(ELSettings.HOTKEYS[action][1]), 15 if _settings_kit != null else 16, ELMenuKit.BODY_INK if _settings_kit != null else INK)
			caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			row.add_child(caption)
			var field := HotkeyField.new()
			field.name = action
			field.custom_minimum_size.x = 172
			field.prompt = _t("Press a key…")
			field.unassigned = _t("Unassigned")
			field.show_keys(settings.hotkey_overrides(id).get(action), defaults)
			field.chosen.connect(func(code: int):
				var problem := settings.set_hotkey(id, action, code)
				status.text = _t(problem) if not problem.is_empty() else _t("Shortcut updated.")
				field.show_keys(settings.hotkey_overrides(id).get(action), defaults))
			row.add_child(field)

class HotkeyField extends Button:
	signal chosen(code: int)
	var prompt := ""
	## Shown for an action without a key (KEY_NONE).
	var unassigned := "Unassigned"
	var _caption := ""
	var _waiting := false

	## Waiting for a key: screens that take keys leave them to the field.
	func captures_keys() -> bool:
		return _waiting

	func _ready() -> void:
		pressed.connect(func():
			_waiting = true
			text = prompt
			grab_focus())
		focus_exited.connect(_finish)

	func show_keys(custom: Variant, defaults: Array) -> void:
		var keys: Array = [custom] if custom != null else defaults
		var names: PackedStringArray = []
		for key: int in keys: names.append(unassigned if key == KEY_NONE else OS.get_keycode_string(key))
		_caption = " / ".join(names)
		_finish()

	func _finish() -> void:
		_waiting = false
		text = _caption

	func _gui_input(event: InputEvent) -> void:
		if not _waiting or not event is InputEventKey: return
		accept_event()
		if not event.pressed or event.echo: return
		if event.keycode == KEY_ESCAPE:
			_finish()
			return
		if event.keycode in [KEY_CTRL, KEY_ALT, KEY_SHIFT, KEY_META]: return
		var code: int = event.get_keycode_with_modifiers() if event.keycode != 0 else event.get_physical_keycode_with_modifiers()
		_finish()
		chosen.emit(code)

## Display: the game window (computers only: mode, size, frame rate), the
## picture (upscaling and frame generation where the build has them,
## anti-aliasing, sharpening) and the frame rate counter.
func _display_page(page: VBoxContainer) -> void:
	var desktop := not (OS.has_feature("web") or OS.has_feature("mobile"))
	var window_box := _window_rows(page) if desktop else null
	var picture := _settings_box(page, "Picture")
	# Optional smoothing of 3D edges; automatic keeps it off on software rendering.
	var smoothing := OptionButton.new()
	smoothing.name = "Antialiasing"
	for caption: String in ["Automatic", "Off", "2x", "4x"]: smoothing.add_item(_t(caption))
	smoothing.select(int(settings.values.antialiasing) + 1)
	smoothing.item_selected.connect(func(index: int):
		settings.values.antialiasing = index - 1
		ELSettings.apply_display(get_viewport(), settings.values)
		if is_instance_valid(path_tracing): path_tracing.display_applied())
	var scale_row := _render_scale_row(picture)
	_upscaling_rows(picture, smoothing, scale_row)
	_settings_row(picture, "Anti-aliasing", "Smooths the edges of the 3D map and battle scenes. Automatic uses 2x unless the graphics are rendered in software. Path tracing uses its own smoothing.", smoothing)
	var sharpen := OptionButton.new()
	sharpen.name = "Sharpening"
	for caption: String in ["Off", "Light", "Strong"]: sharpen.add_item(_t(caption))
	sharpen.select(int(settings.values.sharpening))
	sharpen.item_selected.connect(func(index: int): settings.values.sharpening = index)
	_settings_row(picture, "Sharpening", "Sharpens the textures of the 3D map and battle scenes. The interface is not changed.", sharpen)
	if ELIconUpscale.available(): _sharper_art_rows(picture)
	var fps_toggle := CheckButton.new()
	fps_toggle.name = "ShowFps"
	fps_toggle.button_pressed = bool(settings.values.get("show_fps", false))
	fps_toggle.toggled.connect(func(enabled: bool):
		settings.values.show_fps = enabled
		_update_fps_counter())
	_settings_row(window_box if window_box != null else picture, "Frame rate counter", "Shows frames per second in the top right corner.", fps_toggle)

## Rendering resolution: how much of the window's resolution the 3D scenes are
## drawn at. The interface keeps all of it.
func _render_scale_row(box: VBoxContainer) -> HSlider:
	var slider := HSlider.new()
	slider.name = "RenderScale"
	slider.custom_minimum_size.x = 160
	slider.min_value = ELSettings.RANGES.render_scale[0]
	slider.max_value = ELSettings.RANGES.render_scale[1]
	slider.step = 5
	slider.value = int(settings.values.render_scale)
	var number := _label("%d%%" % slider.value, 15, ELMenuKit.BODY_INK if _settings_kit != null else INK)
	number.custom_minimum_size.x = 44
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	slider.value_changed.connect(func(value: float):
		settings.values.render_scale = int(value)
		number.text = "%d%%" % value
		_apply_display_options())
	_settings_row(box, "Rendering resolution", RENDER_SCALE_HELP, slider, number)
	return slider

const RENDER_SCALE_HELP := "Draws the 3D map and battle scenes at this share of the screen's resolution and enlarges them. Lower is faster on older computers and softer; the interface stays sharp. FSR and DLSS set their own resolution instead."

## Sharper art switches, cache status, and preparation controls.
func _sharper_art_rows(box: VBoxContainer) -> void:
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 8)
	var refresh := func(): _show_sharper_art_status(_row_note(buttons))
	for key: String in ELIconUpscale.SETTINGS:
		var toggle := CheckButton.new()
		toggle.name = key.to_pascal_case()
		toggle.button_pressed = bool(settings.values.get(key, false))
		toggle.toggled.connect(func(enabled: bool):
			settings.values[key] = enabled
			ELIconUpscale.use(settings.values)
			for upscaler: ELIconUpscale in _upscalers(): upscaler.apply_all()
			refresh.call()
			# Switched on with art still to prepare: offer the preparation.
			if enabled and not _sharper_art_complete(): _open_sharper_art(true, refresh))
		if key == "sharper_icons":
			_settings_row(box, "Sharper icons", "Spell icons, portraits, skills and other icons, enlarged once on this computer by a small AI model (Real-ESRGAN) and drawn with more pixels at the same size. Seen on screens larger than 1440 × 900. The art is prepared in one step with a progress bar, never during play; until then the original icons show.", toggle)
		elif key == "sharper_interface":
			_settings_row(box, "Sharper interface", "The same for the rest of the interface art: screens, panels, frames and buttons.", toggle)
		else:
			_settings_row(box, "Sharper textures", "Prepares 2× color textures for opaque creature and hero skins and battle scenery. Works at any screen size and uses more video memory.", toggle)
	var prepare := Button.new()
	prepare.name = "PrepareSharperArt"
	prepare.text = _t("Prepare now")
	prepare.pressed.connect(func(): _open_sharper_art(false, refresh))
	buttons.add_child(prepare)
	var clear := Button.new()
	clear.name = "ClearSharperArt"
	clear.text = _t("Clear")
	clear.pressed.connect(func():
		for upscaler: ELIconUpscale in _upscalers(): upscaler.clear()
		refresh.call())
	buttons.add_child(clear)
	_settings_row(box, "Prepared sharper art", "The enlarged art kept on this computer for this screen's size, and the disk space it takes. Prepare now enlarges what is missing (it can be cancelled; what is done is kept); Clear removes it all.", buttons)
	_row_note(buttons).name = "SharperArtStatus"
	refresh.call()

## Every mounted game's ELIconUpscale.
func _upscalers() -> Array:
	var result := []
	for edition: String in profiles:
		var data: ELProfile = profiles[edition]
		if data != null and data.icon_upscale != null: result.append(data.icon_upscale)
	return result

func _sharper_art_complete() -> bool:
	for upscaler: ELIconUpscale in _upscalers():
		if not upscaler.complete(): return false
	return true

## Status line reads running in threads (waited for when the game closes).
var _sharper_status_tasks: Array[int] = []

## Fills `note` with the prepared art's status line. Counting the kept
## pictures opens every one of them (more than a second with a few thousand,
## longer on a start whose files are not cached yet), so it runs in a thread
## and the line says it is checking meanwhile: done in the frame the Display
## page was built, it froze the Options screen just after it opened. Only the
## latest read fills the line.
func _show_sharper_art_status(note: Label) -> void:
	note.text = _t("Checking the prepared art…")
	note.show()
	var jobs := []
	for upscaler: ELIconUpscale in _upscalers(): jobs.append(upscaler.status_job())
	var states := []
	var task := WorkerThreadPool.add_task(func():
		for job: Dictionary in jobs: states.append(ELIconUpscale.count_status(job)), false, "Sharper art status")
	_sharper_status_tasks.append(task)
	note.set_meta("status_task", task)
	while not WorkerThreadPool.is_task_completed(task) and is_inside_tree(): await get_tree().process_frame
	if not _sharper_status_tasks.has(task): return
	WorkerThreadPool.wait_for_task_completion(task)
	_sharper_status_tasks.erase(task)
	if is_instance_valid(note) and int(note.get_meta("status_task", -1)) == task: note.text = _sharper_art_status(states)

## The status line of the prepared art from each game's count_status():
## ready at a factor, or the sheets done of the total, with the disk space
## taken.
func _sharper_art_status(states: Array) -> String:
	var done := 0
	var total := 0
	var bytes := 0
	var stale := false
	for state: Dictionary in states:
		done += int(state.done)
		total += int(state.total)
		bytes += int(state.bytes)
		stale = stale or bool(state.stale)
	var megabytes := _t("%d MB") % roundi(bytes / 1048576.0)
	if ELIconUpscale.cache_factor() < 2: return _t("Not needed at this screen size") + " · " + megabytes
	if stale: return _t("The games' files changed: prepare again") + " · " + megabytes
	if total == 0: return _t("No art selected") + " · " + megabytes
	if done >= total: return _t("Ready") + " · " + megabytes
	return _t("%d of %d sheets ready") % [done, total] + " · " + megabytes

## The "Preparing sharper art" screen, as a prompt first when `ask`.
func _open_sharper_art(ask: bool, then := Callable(), all_art := false) -> void:
	var screen := ELSharperArtScreen.open(self, _upscalers(), _shown_profile(), ask, all_art)
	if all_art:
		screen.starting.connect(func():
			for key: String in ELIconUpscale.SETTINGS: settings.values[key] = true
			settings.values.sharper_declined = ""
			settings.values.sharper_startup_all = true
			ELIconUpscale.use(settings.values)
			if not settings.save_file(): _notice(_t("Could not save preferences.")), CONNECT_ONE_SHOT)
	screen.on_later = func(_why: String):
		settings.values.sharper_declined = "%d:%d" % [ELIconUpscale.VERSION, ELIconUpscale.cache_factor()]
		if _settings_before.is_empty(): settings.save_file()
	screen.closed.connect(func(_complete: bool):
		if then.is_valid(): then.call())

## The start's sharper art check running in a thread (-1 for none).
var _sharper_check_task := -1

## Whether the start offers to prepare the sharper art: some of it is not
## prepared yet (`all_art`: the textures too, when the rest is). Runs in a
## thread: reads the kept pictures, nothing of the scene.
static func _sharper_art_wanted(upscalers: Array, all_art: bool) -> bool:
	for upscaler: ELIconUpscale in upscalers:
		if not upscaler.complete(): return true
	if not all_art or ELIconUpscale.enabled(ELIconUpscale.KIND_TEXTURE): return false
	if not ELIconUpscale.enabled(ELIconUpscale.KIND_ICON) or not ELIconUpscale.enabled(ELIconUpscale.KIND_INTERFACE): return false
	return int(ELIconUpscale.estimate(upscalers, true).sheets) > 0

## Offer missing selected art or the 3D sheets skipped by the old startup
## prompt. After acceptance, use the player's chosen switches on later starts.
func _offer_sharper_art() -> void:
	if not ELIconUpscale.available() or ELIconUpscale.cache_factor() < 2 or not _campaign_probe.is_empty(): return
	if String(settings.values.get("sharper_declined", "")) == "%d:%d" % [ELIconUpscale.VERSION, ELIconUpscale.cache_factor()]: return
	var all_art := not bool(settings.values.sharper_startup_all)
	# The check reads the header of every kept picture (thousands of files,
	# about two seconds): in a thread while the movies play, not in front of
	# the first frames.
	var wanted := [false]
	var upscalers := _upscalers()
	_sharper_check_task = WorkerThreadPool.add_task(func(): wanted[0] = _sharper_art_wanted(upscalers, all_art), false, "Sharper art check")
	while not WorkerThreadPool.is_task_completed(_sharper_check_task): await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(_sharper_check_task)
	_sharper_check_task = -1
	if not wanted[0]: return
	# Over the main menu, after the start-up movies.
	for i in 1200:
		if front_menu != null and front_menu.is_visible_in_tree() and (movie_layer == null or not is_instance_valid(movie_layer)) and not online.busy() and network_duel == null and duel_match == null: break
		await get_tree().create_timer(0.25).timeout
	if online.busy(): return
	_open_sharper_art(true, Callable(), all_art)

## The game window's mode, size and frame rate (computers only).
func _window_rows(page: VBoxContainer) -> VBoxContainer:
	var box := _settings_box(page, "Game window")
	var mode := OptionButton.new()
	mode.name = "WindowMode"
	for caption: String in ["Window", "Borderless full screen", "Exclusive full screen"]: mode.add_item(_t(caption))
	mode.select(int(settings.values.window_mode))
	_settings_row(box, "Window mode", "Borderless full screen switches quickly between programs; exclusive full screen gives the display to the game alone.", mode)
	var sizes := ELSettings.window_sizes()
	var resolution := OptionButton.new()
	resolution.name = "Resolution"
	resolution.add_item(_t("Default"))
	var chosen := Vector2i(int(settings.values.window_width), int(settings.values.window_height))
	resolution.select(0)
	for i in sizes.size():
		resolution.add_item("%d × %d" % [sizes[i].x, sizes[i].y])
		if sizes[i] == chosen: resolution.select(i + 1)
	resolution.disabled = int(settings.values.window_mode) != 0
	_settings_row(box, "Resolution", "The window's size. Full screen always uses the display's own resolution.", resolution)
	var hertz := roundi(DisplayServer.screen_get_refresh_rate(DisplayServer.window_get_current_screen()))
	var rate := OptionButton.new()
	rate.name = "FrameRate"
	for value: int in ELSettings.FRAME_RATES:
		match value:
			0: rate.add_item(_t("V-Sync (%d Hz)") % hertz if hertz > 0 else _t("Display refresh rate (V-Sync)"))
			-1: rate.add_item(_t("Unlimited"))
			_: rate.add_item(_t("%d frames per second") % value)
	rate.select(maxi(0, ELSettings.FRAME_RATES.find(int(settings.values.frame_rate))))
	_settings_row(box, "Frame rate", "V-Sync follows the display's refresh rate without tearing. A higher cap or unlimited lowers input delay on fast displays.", rate)
	mode.item_selected.connect(func(index: int):
		settings.values.window_mode = index
		resolution.disabled = index != 0
		ELSettings.apply_window(settings.values))
	resolution.item_selected.connect(func(index: int):
		var size: Vector2i = sizes[index - 1] if index > 0 else Vector2i.ZERO
		settings.values.window_width = size.x
		settings.values.window_height = size.y
		if size == Vector2i.ZERO and DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_WINDOWED:
			var usable := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
			var default := Vector2i(int(ProjectSettings.get_setting("display/window/size/viewport_width", 1440)), int(ProjectSettings.get_setting("display/window/size/viewport_height", 900))).min(usable.size)
			DisplayServer.window_set_size(default)
			DisplayServer.window_set_position(usable.position + (usable.size - default) / 2)
		ELSettings.apply_window(settings.values))
	rate.item_selected.connect(func(index: int):
		settings.values.frame_rate = int(ELSettings.FRAME_RATES[index])
		ELSettings.apply_window(settings.values))
	return box

## The renderer, first on the Graphics page: what everything below runs on.
func _renderer_row(page: VBoxContainer) -> void:
	var box := _settings_box(page, "Renderer")
	var renderer := OptionButton.new()
	renderer.name = "Renderer"
	for caption: String in ["Compatibility (default)", "Forward+ (Vulkan)"]: renderer.add_item(_t(caption))
	renderer.select(int(settings.values.renderer))
	var running := 1 if RenderingServer.get_current_rendering_method() == "forward_plus" else 0
	var restart := Button.new()
	restart.name = "Restart"
	restart.text = _t("Restart now")
	restart.visible = int(settings.values.renderer) != running
	_settings_row(box, "Renderer", "Path tracing needs Forward+ (Vulkan). Compatibility runs on more computers. A change takes effect after a restart.", renderer, restart)
	renderer.item_selected.connect(func(index: int):
		settings.values.renderer = index
		settings.values.renderer_auto = false
		restart.visible = index != running)
	# Choosing DLSS or FSR on the Display page also chooses Forward+.
	_on_page_shown(func():
		renderer.select(int(settings.values.renderer))
		restart.visible = int(settings.values.renderer) != running)
	restart.pressed.connect(_restart_from_settings)

## Graphics: the renderer, the scene, and the way to path tracing.
func _graphics_page(page: VBoxContainer) -> void:
	_renderer_row(page)
	var scene := _settings_box(page, "Scene")
	var shadows := CheckButton.new()
	shadows.name = "Shadows"
	shadows.button_pressed = settings.values.shadows
	_settings_row(scene, "Shadows", "Shadows of figures in battles and of trees, rocks and buildings on maps.", shadows)
	var soft_shadows := CheckButton.new()
	soft_shadows.name = "SoftShadows"
	soft_shadows.button_pressed = bool(settings.values.soft_shadows)
	soft_shadows.disabled = not bool(settings.values.shadows)
	_settings_row(scene, "Soft shadows", "Softer shadow edges. May reduce performance on slower devices.", soft_shadows)
	shadows.toggled.connect(func(enabled: bool):
		settings.values.shadows = enabled
		soft_shadows.disabled = not enabled
		_apply_settings())
	soft_shadows.toggled.connect(func(enabled: bool):
		settings.values.soft_shadows = enabled
		_apply_settings())
	var contact_shading := CheckButton.new()
	contact_shading.name = "ContactShading"
	contact_shading.button_pressed = bool(settings.values.get("contact_shading", false))
	contact_shading.disabled = not ELEffectLook.ContactShading.available()
	contact_shading.toggled.connect(func(enabled: bool):
		settings.values.contact_shading = enabled
		_apply_settings())
	_settings_row(scene, "Contact shading", "Subtle shade where lit figures meet the ground and nearby surfaces. Requires Forward+; switches off during path tracing. Unlit scenery is unchanged.", contact_shading)
	var terrain_detail := CheckButton.new()
	terrain_detail.name = "TerrainDetail"
	terrain_detail.button_pressed = bool(settings.values.terrain_detail)
	terrain_detail.toggled.connect(func(enabled: bool):
		settings.values.terrain_detail = enabled
		if is_instance_valid(arena): arena.set_detail(enabled)
		if campaign_view != null: campaign_view.apply_settings()
		if is_instance_valid(_autochess_screen): _autochess_screen.apply_settings(settings.values))
	_settings_row(scene, "Terrain detail", "Subtle surface detail on map terrain and battle ground. May reduce performance on slower devices.", terrain_detail)
	var enhanced_water := CheckButton.new()
	enhanced_water.name = "EnhancedWater"
	enhanced_water.button_pressed = settings.values.enhanced_water
	enhanced_water.toggled.connect(func(enabled: bool):
		settings.values.enhanced_water = enabled
		if is_instance_valid(arena): arena.set_water(enabled)
		if campaign_view != null: campaign_view.apply_settings()
		if is_instance_valid(_autochess_screen): _autochess_screen.apply_settings(settings.values))
	_settings_row(scene, "Enhanced water", "Adds reflections, ripples, shoreline foam and rain rings to map water, and animated waves to the Ship arena.", enhanced_water)
	# How effects look (ELEffectLook), in battles and on maps.
	for row: Array in [
			["bloom", "Bloom", "Bloom", "Fire, lightning, auras and other glowing effects shine with a soft glow."],
			["soft_particles", "SoftParticles", "Soft particles", "Smoke, fire and magic fade softly where they meet the ground and figures instead of ending in a hard line."],
			["spell_light", "SpellLight", "Spell light", "In battles, glowing effects light the figures and scenery near them. May reduce performance on slower devices."]]:
		var key: String = row[0]
		var toggle := CheckButton.new()
		toggle.name = row[1]
		toggle.button_pressed = bool(settings.values[key])
		toggle.toggled.connect(func(enabled: bool):
			settings.values[key] = enabled
			_apply_settings())
		_settings_row(scene, row[2], row[3], toggle)
	var weather := CheckButton.new()
	weather.name = "Weather"
	weather.button_pressed = settings.values.weather
	weather.toggled.connect(func(enabled: bool):
		settings.values.weather = enabled
		if campaign_view != null: campaign_view.apply_settings())
	_settings_row(scene, "Map weather", "Rain, snow and other weather particles on adventure maps.", weather)
	var day_night := CheckButton.new()
	day_night.name = "DayNightCycle"
	day_night.button_pressed = bool(settings.values.get("day_night_cycle", true))
	_settings_row(scene, "Day/night cycle", "A visual cycle on outdoor maps and battlefields. Dungeons, enclosed halls and the Ether plane keep their own lighting. Game turns and days stay the same.", day_night)
	var time_preview := OptionButton.new()
	time_preview.name = "DayNightPreview"
	for caption: String in ["Live cycle", "Day", "Sunset", "Night", "Dawn"]: time_preview.add_item(_t(caption))
	time_preview.select(clampi(int(settings.values.get("day_night_preview", 0)), 0, 4))
	time_preview.disabled = not day_night.button_pressed
	time_preview.item_selected.connect(func(index: int): settings.values.day_night_preview = index)
	var cycle_length := OptionButton.new()
	cycle_length.name = "DayNightLength"
	for minutes: int in ELDayNight.LENGTH_MINUTES: cycle_length.add_item(_t("%d minutes") % minutes)
	cycle_length.select(clampi(int(settings.values.get("day_night_length", ELDayNight.DEFAULT_LENGTH)), 0, ELDayNight.LENGTH_MINUTES.size() - 1))
	cycle_length.disabled = not day_night.button_pressed
	cycle_length.item_selected.connect(func(index: int): settings.values.day_night_length = index)
	day_night.toggled.connect(func(enabled: bool):
		settings.values.day_night_cycle = enabled
		time_preview.disabled = not enabled
		cycle_length.disabled = not enabled)
	_settings_row(scene, "Time of day preview", "Hold a time of day to compare its appearance, or let the cycle run. The interface keeps its original colours.", time_preview)
	_settings_row(scene, "Day length", "How long one full day and night lasts in the live cycle.", cycle_length)
	# The Options screen's combat page has the original blood box.
	if _settings_menu == null:
		var blood_toggle := CheckButton.new()
		blood_toggle.name = "Blood"
		blood_toggle.button_pressed = settings.values.blood
		blood_toggle.toggled.connect(func(enabled: bool):
			settings.values.blood = enabled
			if is_instance_valid(blood): blood.set_enabled(enabled))
		_settings_row(scene, "Combat blood", "Blood when figures are hit or die in battle.", blood_toggle)
	# Path tracing has a page of its own (in the dialog, a tab).
	if _settings_menu != null:
		var traced := _settings_box(page, "Path tracing", true)
		var open := Button.new()
		open.name = "PathTracingPage"
		open.text = _t("Path tracing…")
		open.focus_mode = Control.FOCUS_NONE
		var owner := _settings_menu
		open.pressed.connect(func(): owner.options_ui.show_page("path_tracing"))
		var state := func() -> String: return _t("Path tracing: on") if bool(settings.values.path_tracing) and ELPathTracingSupport.available() else _t("Path tracing: off")
		_settings_row(traced, state.call(), "Path-traced lighting, sky light, light bounces and DLSS Ray Reconstruction.", open)
		var caption: Label = open.get_meta("row_caption")
		var status := _label(_path_tracing_status(), 13, ELMenuKit.NOTE_INK if _settings_kit != null else (ACCENT if ELPathTracingSupport.available() else MUTED))
		status.name = "PathTracingStatus"
		status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		traced.add_child(status)
		_on_page_shown(func(): caption.text = state.call())

## Path tracing: the switch, light view, sky light, bounces,
## Ray Reconstruction and what this computer supports.
func _path_tracing_page(page: VBoxContainer) -> void:
	# What this computer supports heads the page; the renderer is on Graphics.
	var support := VBoxContainer.new()
	support.add_theme_constant_override("separation", 10)
	page.add_child(support)
	var status := _label(_path_tracing_status(), 14, ELMenuKit.TITLE_INK if _settings_kit != null else (ACCENT if ELPathTracingSupport.available() else MUTED))
	status.name = "PathTracingStatus"
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	support.add_child(status)
	var traced := _settings_box(page, "Lighting", true)
	var toggle := CheckButton.new()
	toggle.name = "PathTracing"
	toggle.button_pressed = bool(settings.values.path_tracing)
	toggle.disabled = not ELPathTracingSupport.available()
	_settings_row(traced, "Path-traced lighting", "Real shadows, sky light, light bounced between surfaces and light from fire and spells, on maps and in battles. Costs about 2–3 ms a frame on a fast ray-tracing GPU. F7 switches it in the game.", toggle)
	var light_view := CheckButton.new()
	light_view.name = "LightView"
	light_view.button_pressed = is_instance_valid(path_tracing) and path_tracing.lighting_view
	light_view.disabled = toggle.disabled or not toggle.button_pressed
	var sky := HSlider.new()
	sky.name = "SkyLight"
	sky.custom_minimum_size.x = 160
	sky.max_value = 200
	sky.step = 5
	sky.value = float(settings.values.sky_light) * 100
	var sky_number := _label("%d%%" % sky.value, 15, ELMenuKit.BODY_INK if _settings_kit != null else INK)
	sky_number.custom_minimum_size.x = 44
	sky_number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	sky.value_changed.connect(func(value: float):
		settings.values.sky_light = value / 100.0
		sky_number.text = "%d%%" % value)
	_settings_row(traced, "Sky light", "How much the sky lights shade. Lower gives deeper, more contrasting shadows; higher gives softer, brighter shade. Sunlit ground stays the same.", sky, sky_number)
	var bounces := HSlider.new()
	bounces.name = "LightBounces"
	bounces.custom_minimum_size.x = 160
	bounces.min_value = 1
	bounces.max_value = 4
	bounces.value = int(settings.values.light_bounces)
	var bounce_number := _label(str(int(bounces.value)), 15, ELMenuKit.BODY_INK if _settings_kit != null else INK)
	bounce_number.custom_minimum_size.x = 44
	bounce_number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	bounces.value_changed.connect(func(value: float):
		settings.values.light_bounces = int(value)
		bounce_number.text = str(int(value)))
	_settings_row(traced, "Light bounces", "How many times light bounces between surfaces. More fills in corners and shade with reflected colour and costs more time a frame.", bounces, bounce_number)
	_ray_reconstruction_row(traced)
	# A debugging view, kept apart from the lighting settings.
	var debug := _settings_box(page, "Debug")
	_settings_row(debug, "Show light only", "A debugging view: draws the traced light without textures, to see what the path tracer does (Shift+F7). Not kept after a restart.", light_view)
	_on_page_shown(func():
		if _ray_reconstruction_refresh.is_valid(): _ray_reconstruction_refresh.call())
	toggle.toggled.connect(func(on: bool):
		settings.values.path_tracing = on
		light_view.disabled = not on
		if not on: light_view.button_pressed = false
		if is_instance_valid(path_tracing): path_tracing.set_enabled(on)
		if _ray_reconstruction_refresh.is_valid(): _ray_reconstruction_refresh.call())
	light_view.toggled.connect(func(on: bool):
		if is_instance_valid(path_tracing): path_tracing.lighting_view = on and path_tracing.enabled)

## The remake's own interface settings: its overlays and the battle screen
## (with map tooltips in the dialog, which has no original pages).
func _interface_page(page: VBoxContainer) -> void:
	var merged := _settings_menu != null
	var screens := _settings_box(page, "Screens")
	if not merged:
		var tooltip_toggle := CheckButton.new()
		tooltip_toggle.name = "MapTooltips"
		tooltip_toggle.button_pressed = settings.values.map_tooltips
		tooltip_toggle.toggled.connect(func(enabled: bool): settings.values.map_tooltips = enabled)
		_settings_row(screens, "Map tooltips on hover", "Second game: an object's tooltip when the cursor rests on it. The right mouse button shows it either way.", tooltip_toggle)
	var helper_toggle := CheckButton.new()
	helper_toggle.name = "HelperOverlay"
	helper_toggle.button_pressed = helper_overlay()
	helper_toggle.toggled.connect(func(enabled: bool):
		settings.values.helper_overlay = enabled
		_apply_settings())
	_settings_row(screens, "Remake helper overlay", "Remake-only readouts, hints and shortcut buttons over the original screens.", helper_toggle)
	var menu_3d := CheckButton.new()
	menu_3d.name = "Menu3D"
	menu_3d.button_pressed = bool(settings.values.get("menu_3d",false))
	menu_3d.toggled.connect(func(enabled: bool): settings.values.menu_3d = enabled)
	_settings_row(screens,"3D main menu","Show Diamanda on both games' main menus. Scroll or pinch to zoom, drag to move, right-drag to rotate and middle-click to reset. Without a local model, the original menu remains.",menu_3d)
	var battle := _settings_box(page, "Battle")
	_battle_interface_rows(battle)

## The ambience volume (with music and effects in the dialog; in the merged
## screen they are on the original General page) and the movies.
func _sound_page(page: VBoxContainer) -> void:
	var merged := _settings_menu != null
	var volumes := _settings_box(page, "Sound")
	var captions := {"music": ["Music", "The menu, map and battle music."], "ambience": ["Ambience", "Remake-only background sounds of maps and battles."], "effects": ["Effects", "Spells, blows, voices and the interface."]}
	for key: String in (["ambience"] if merged else ["music", "ambience", "effects"]):
		var slider := HSlider.new()
		slider.name = key.capitalize()
		slider.custom_minimum_size.x = 160
		slider.min_value = 0
		slider.max_value = 100
		slider.value = float(settings.values[key]) * 100
		var number := _label("%d%%" % slider.value, 15, ELMenuKit.BODY_INK if _settings_kit != null else INK)
		number.custom_minimum_size.x = 44
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		slider.value_changed.connect(func(value: float):
			settings.values[key] = value / 100.0
			number.text = "%d%%" % value
			if is_instance_valid(battle_audio): battle_audio.apply_volumes(settings.values)
			if is_instance_valid(_autochess_screen): _autochess_screen.apply_volumes(settings.values)
			if front_menu != null: front_menu.apply_volumes(settings.values))
		_settings_row(volumes, captions[key][0], captions[key][1], slider, number)
	var video := _settings_box(page, "Video")
	# The originals' Video key: no movies, own size, or fitted (shipped).
	var movie_mode := OptionButton.new()
	movie_mode.name = "MovieMode"
	for caption: String in ["Off", "Original size", "Fit to screen"]: movie_mode.add_item(_t(caption))
	movie_mode.select(int(settings.values.movies))
	movie_mode.item_selected.connect(func(index: int):
		settings.values.movies = index
		ELMoviePlayer.mode = index)
	_settings_row(video, "Movies", "The games' intro and story movies.", movie_mode)

const EDGE_ROTATE_HELP := "Etherlords II adventure map: the mouse pointer at the left or right edge of the screen turns the camera, as in the original, and the top and bottom edges do nothing, so the camera keeps following your hero. Off: every screen edge moves the camera."

## The computer players, the map camera and the rules of the first game;
## Discord.
func _gameplay_page(page: VBoxContainer) -> void:
	var opponents := _settings_box(page, "Computer players")
	# A campaign or single scenario keeps its own levels: during one these
	# change that game's (ELAIChoice), otherwise the Options choice.
	var ai_game := _ai_game()
	var ai_values: Dictionary = ELAIChoice.of(ai_game) if ai_game != null else settings.values
	var ai_changed := func(_index: int):
		if ai_game != null: ELAIChoice.store(ai_game, ai_values)
	_settings_row(opponents, "Duel AI", DUEL_AI_HELP, ELAIChoice.values_picker(ai_values, "duel_ai", profile, ai_changed))
	var world_pick := ELAIChoice.values_picker(ai_values, "world_ai", profile, ai_changed)
	_settings_row(opponents, "World AI", WORLD_AI_HELP, world_pick)
	if ai_game != null and ai_game.fight_neutral_monsters:
		world_pick.disabled = true
		_set_row_note(world_pick, world_pick.get_meta("row_note"), WORLD_AI_HELP, PackedStringArray([_t(ELAIChoice.MONSTER_LOCK)]))
	var map_box := _settings_box(page, "Map")
	var edge_toggle := CheckButton.new()
	edge_toggle.name = "EdgeRotate"
	edge_toggle.button_pressed = bool(settings.values.get("edge_rotate", false))
	edge_toggle.toggled.connect(func(enabled: bool): settings.values.edge_rotate = enabled)
	_settings_row(map_box, "Screen edges turn the camera (Etherlords II)", EDGE_ROTATE_HELP, edge_toggle)
	var first := _settings_box(page, "Etherlords I")
	var astronomy_toggle := CheckButton.new()
	astronomy_toggle.name = "AstronomicalEvents"
	astronomy_toggle.button_pressed = _astronomy_wanted if not _settings_before.is_empty() else (ELAstronomicalEvents.enabled(ai_game) if ai_game != null else bool(settings.values.get("astronomical_events", true)))
	astronomy_toggle.disabled = strategic_session != null or (ai_game != null and ai_game.tutorial)
	astronomy_toggle.toggled.connect(func(enabled: bool):
		_astronomy_wanted = enabled
		settings.values.astronomical_events = enabled)
	_settings_row(first, "Astronomical events", ELAstronomicalEvents.HELP, astronomy_toggle)
	var research_toggle := CheckButton.new()
	research_toggle.name = "ResearchRules"
	research_toggle.button_pressed = _research_wanted if not _settings_before.is_empty() else (ELFirstResearch.enabled(ai_game) if ai_game != null else bool(settings.values.get("research_rules", false)))
	# The tutorial has no research.
	research_toggle.disabled = strategic_session != null or (ai_game != null and not ELFirstResearch.allowed(ai_game))
	research_toggle.toggled.connect(func(enabled: bool):
		_research_wanted = enabled
		settings.values.research_rules = enabled)
	_settings_row(first, "Research rules", ELFirstResearch.HELP, research_toggle)
	var free_toggle := CheckButton.new()
	free_toggle.name = "FreeMovement"
	free_toggle.button_pressed = bool(settings.values.get("free_movement", true))
	free_toggle.toggled.connect(func(enabled: bool):
		settings.values.free_movement = enabled)
	_settings_row(first, "Free movement", "First game, single player: heroes move as soon as you confirm a route and may move several times a day until their movement points run out; computer players move their heroes the same way when you end the day. Off: the original orders, carried out together at night.", free_toggle)
	var balance_toggle := CheckButton.new()
	balance_toggle.name = "SecondBalance"
	balance_toggle.button_pressed = bool(settings.values.get("second_balance", false))
	# A battle keeps the balance it began with; an online duel needs both players on the same one.
	balance_toggle.disabled = not (profiles.has("el1") and profiles.has("el2")) or _second_balance_locked()
	balance_toggle.toggled.connect(func(enabled: bool):
		settings.values.second_balance = enabled
		if not _second_balance_locked(): _use_second_balance())
	_settings_row(first, "Etherlords II card balance", SECOND_BALANCE_HELP, balance_toggle)
	var dome_toggle := CheckButton.new()
	dome_toggle.name = "FirstBattleDome"
	dome_toggle.button_pressed = bool(settings.values.get("first_battle_dome", true))
	dome_toggle.disabled = not profiles.has("el2")
	dome_toggle.toggled.connect(func(enabled: bool): settings.values.first_battle_dome = enabled)
	_settings_row(first, "Etherlords II battle dome", "First game: when a battle is about to start on the map, the second game's ether dome rises over both sides, with its sound. Needs Etherlords II installed; applies from the next map loaded.", dome_toggle)
	var still_toggle := CheckButton.new()
	still_toggle.name = "FirstBattleStartStill"
	still_toggle.button_pressed = bool(settings.values.get("first_battle_start_still", false))
	still_toggle.toggled.connect(func(enabled: bool):
		settings.values.first_battle_start_still = enabled
		if campaign_view != null and is_instance_valid(campaign_view): campaign_view.battle_start_still = enabled)
	_settings_row(first, "No battle start zoom and dimming", BATTLE_START_STILL_HELP, still_toggle)
	var shore_toggle := CheckButton.new()
	shore_toggle.name = "FirstShoreObjects"
	shore_toggle.button_pressed = bool(settings.values.get("first_shore_objects", true))
	shore_toggle.disabled = not profiles.has("el2")
	shore_toggle.toggled.connect(func(enabled: bool): settings.values.first_shore_objects = enabled)
	_settings_row(first, "Etherlords II shore objects", "First game, random maps: the second game's quays beside the harbors, moored ships, wrecks and flotsam decorate the shores. Decoration only: the map and its routes are the same either way. Needs Etherlords II installed; applies from the next map loaded.", shore_toggle)
	var sharing := _settings_box(page, "Sharing")
	var discord_toggle := CheckButton.new()
	discord_toggle.name = "DiscordActivity"
	discord_toggle.button_pressed = bool(settings.values.discord_activity)
	discord_toggle.disabled = not ClassDB.class_exists("ELDiscordIpc")
	discord_toggle.toggled.connect(func(enabled: bool):
		settings.values.discord_activity = enabled
		if is_instance_valid(discord): discord.enabled = enabled)
	_settings_row(sharing, "Discord activity", "Shows in the Discord desktop app which game you play and what you are doing: the menu screen, the mission, day and hero on a map, the kind of battle with its opponent, turn and both heroes' life, or the remake mode and its progress. Player and save names are never shared; off clears it.", discord_toggle)

	if twitch != null:
		var section := _settings_box(page, "Twitch · Adopt a Creature")
		var panel := preload("res://src/twitch/panel.gd").new()
		panel.build(twitch, _t)
		section.add_child(panel)

const EMOTES_HELP := "Heroes and creatures may speak in battle, in a bubble at their portrait. The Smarter computer opponent greets you now and then and remarks on turns that swing the duel, yours and its own, sometimes dryly when it is far ahead; in a network duel you and your opponent choose from six emotes with a long press on your own portrait. A long press on the opponent's lets you mute them for that duel. Off: nobody speaks, and what a network opponent says is not shown."

const HISTORY_HELP := "In battle, a column at the left edge lists every play of the battle, the newest on top: spells, abilities, artifacts and attacks, framed blue for yours and red for the opponent's. Point at one (or tap it) to see the card and what it did to each character; the mouse wheel or a drag scrolls back. It replaces the icons of the turn's spells at the top left. Off: those icons, as in the original."

## The battle screen's rows: the battle panel's size (setting
## "battle_interface", ELHudFrame.SIZES), applied at once, with sizes too big
## for the screen offered disabled; play history, the panel's readouts, the
## opponent's spells as icons and the automatic camera's lock.
func _battle_interface_rows(box: Control) -> void:
	var size_pick := OptionButton.new()
	size_pick.name = "BattleInterface"
	for caption: String in ["Automatic", "Small (1×)", "Medium (1.5×)", "Large (2×)", "Largest (3×)"]: size_pick.add_item(_t(caption))
	var screen := Vector2(get_window().size) if is_inside_tree() else Vector2.ZERO
	for i in ELHudFrame.SIZES.size():
		if screen.x > 0.0 and ELHudFrame.interface_scale(i + 1, screen) < float(ELHudFrame.SIZES[i]): size_pick.set_item_disabled(i + 1, true)
	size_pick.select(clampi(int(settings.values.get("battle_interface", 0)), 0, ELHudFrame.SIZES.size()))
	size_pick.item_selected.connect(func(index: int):
		settings.values.battle_interface = index
		_layout_hud())
	_settings_row(box, "Battle interface size", "The size of the battle panel at the bottom of the screen. Smaller sizes keep the original art at its own proportions and show more spell slots across the screen. 1×, 2× and 3× draw each original pixel as a sharp square. Automatic picks the sharpest size close to the panel's usual size on this screen. On touch screens the slots never get too small to tap.", size_pick)
	var readouts_toggle := CheckButton.new()
	readouts_toggle.name = "BattleReadouts"
	readouts_toggle.button_pressed = bool(settings.values.get("battle_readouts", true))
	readouts_toggle.toggled.connect(func(enabled: bool):
		settings.values.battle_readouts = enabled
		for panel in gap_panels:
			panel.readouts = enabled
			panel.layout()
		# Without readouts a narrow gap may take the phase caption.
		_layout_hud()
		if duel != null: _refresh())
	var history_toggle := CheckButton.new()
	history_toggle.name = "BattleHistory"
	history_toggle.button_pressed = bool(settings.values.get("battle_history", true))
	history_toggle.toggled.connect(func(enabled: bool):
		settings.values.battle_history = enabled
		if battle_history != null: battle_history.visible = enabled
		if notices != null: notices.icons_hidden = enabled)
	_settings_row(box, "Play history", HISTORY_HELP, history_toggle)
	var emotes_toggle := CheckButton.new()
	emotes_toggle.name = "Emotes"
	emotes_toggle.button_pressed = bool(settings.values.get("emotes", true))
	emotes_toggle.toggled.connect(func(enabled: bool):
		settings.values.emotes = enabled
		if not enabled and emote_view != null: emote_view.clear())
	_settings_row(box, "Emotes", EMOTES_HELP, emotes_toggle)
	_settings_row(box, "Battle panel readouts", "On a wide screen, the free width of the battle panel beside the spells shows readouts switched with its arrows: the spellbook, the battle adviser with the chances to win, both heroes' graveyards and enchantments, and the battle camera. Off: that width stays an empty strip.", readouts_toggle)
	var icons_toggle := CheckButton.new()
	icons_toggle.name = "CastIcons"
	icons_toggle.button_pressed = bool(settings.values.get("cast_icons", true))
	icons_toggle.toggled.connect(func(enabled: bool): settings.values.cast_icons = enabled)
	_settings_row(box, "Opponent's spells as icons", "First game, in battle: the opponent's spells show as icons at the top left, as in the second game, instead of red messages, and your own spells are not listed. Point at an icon for the spell's description. Off: the original messages.", icons_toggle)
	var lock_toggle := CheckButton.new()
	lock_toggle.name = "CameraDragLock"
	lock_toggle.button_pressed = bool(settings.values.get("camera_drag_lock", false))
	lock_toggle.toggled.connect(func(enabled: bool): settings.values.camera_drag_lock = enabled)
	_settings_row(box, "Automatic camera keeps the view", "In battle, with the automatic camera on: dragging with the right mouse button does not turn the camera, so only the automatic camera and its F1–F4 views move it. Off: the right button always turns the camera.", lock_toggle)

## A restart asked for from the settings: the Options screen closes with OK
## first, so its original pages are kept too.
func _restart_from_settings() -> void:
	_leave_settings()
	_restart_game()

## The optional frame rate counter (setting "show_fps"), above every screen.
var _fps_layer: CanvasLayer
var _fps_label: Label

func _update_fps_counter() -> void:
	var on := bool(settings.values.get("show_fps", false))
	if on and _fps_layer == null:
		_fps_layer = CanvasLayer.new()
		_fps_layer.layer = 120
		add_child(_fps_layer)
		_fps_label = Label.new()
		_fps_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		_fps_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_fps_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		_fps_label.offset_left = -260
		_fps_label.offset_right = -8
		_fps_label.offset_top = 4
		_fps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_fps_label.add_theme_font_size_override("font_size", 16)
		_fps_label.add_theme_color_override("font_color", Color("e6dcc0"))
		_fps_label.add_theme_color_override("font_outline_color", Color.BLACK)
		_fps_label.add_theme_constant_override("outline_size", 5)
		_fps_layer.add_child(_fps_label)
		var timer := Timer.new()
		timer.wait_time = 0.5
		timer.autostart = true
		timer.timeout.connect(func():
			# With frame generation: the frames shown and the frames rendered.
			_fps_label.text = graphics_sdk.fps_text(_t) if is_instance_valid(graphics_sdk) else "%d FPS" % roundi(Engine.get_frames_per_second()))
		_fps_layer.add_child(timer)
	if _fps_layer != null: _fps_layer.visible = on

## `text` in the language of the game being played (see ELRemakeText).
func _t(text: String) -> String:
	return ELRemakeText.t(text, _shown_profile())

## The game whose language the remake's screens use: the one being played,
## else the one the game starts with.
func _shown_profile() -> ELProfile:
	if profile != null: return profile
	return profiles.get(launch_profile) if profiles.has(launch_profile) else null

## What the path tracing status line says on this computer.
func _path_tracing_status() -> String:
	if ELPathTracingSupport.available(): return _t("Ready on %s.") % RenderingServer.get_video_adapter_name()
	if RenderingServer.get_current_rendering_method() != "forward_plus": return _t("Not available with the Compatibility renderer: choose Forward+ (Vulkan) as the renderer and restart.")
	return _t("Not available: %s has no ray-tracing support in Vulkan.") % RenderingServer.get_video_adapter_name()

## The display options again (an SDK upscaler started or stopped).
func _apply_display_options() -> void:
	ELSettings.apply_display(get_viewport(), settings.values)
	if is_instance_valid(path_tracing): path_tracing.display_applied()

## What stops frame generation now: anything over the map or battle (menus,
## dialogs, the console), movies, loading screens, or no map or battle shown.
func _frame_generation_blockers() -> Array:
	var blockers := []
	if _overlay_open(): blockers.append("menu")
	if movie_layer != null and movie_layer.visible: blockers.append("movie")
	for child: Node in get_children():
		if child is ChapterLoading and child.visible: blockers.append("loading")
	var map_shown := campaign_view != null and campaign_view.is_visible_in_tree() and not campaign_view.paused
	var battle_shown := stage != null and stage.visible
	var autochess_shown := _autochess_layer != null and _autochess_layer.visible and _autochess_lobby != null and not _autochess_lobby.visible
	if not (map_shown or battle_shown or autochess_shown): blockers.append("no_scene")
	return blockers

## Only the active outdoor adventure/battle world receives the lighting cycle.
## Pauses retain its lighting and stop the clock; fixed previews still work.
func _day_night_context() -> int:
	if front_menu != null and front_menu.is_visible_in_tree(): return 0
	if movie_layer != null and movie_layer.visible: return 0
	if _autochess_layer != null and _autochess_layer.visible: return 0
	if campaign_view != null and campaign_view.is_visible_in_tree():
		# Adventure maps are surface terrain; entering a tunnel/dungeon opens
		# its separate battle arena, classified below by the rendered scene.
		return ELDayNight.world_context(true, campaign_view.paused or campaign_view.extras_open() or _overlay_open())
	if is_instance_valid(stage) and stage.is_visible_in_tree() and is_instance_valid(camera) and camera.current:
		return ELDayNight.world_context(is_instance_valid(arena) and ELDayNight.outdoor_arena(arena.scene_id), _overlay_open())
	return 0

## Match the world selected above. ELDayNight restores the previous world's
## authored light when entering an enclosed arena or hiding its scene.
func _day_night_light() -> Dictionary:
	if campaign_view != null and campaign_view.is_visible_in_tree() and is_instance_valid(campaign_view.world):
		var map_light := {"light": campaign_view.world.sun, "environment": campaign_view.world.environment,
			"sync": campaign_view.world.sync_sun_direction, "time_of_day": campaign_view.world.sync_time_of_day}
		if campaign_view.state != null and campaign_view.state.map.profile.id == "el2":
			map_light.moon_energy = ELDayNight.SECOND_MAP_MOON_ENERGY
			map_light.night_ambient = ELDayNight.SECOND_MAP_NIGHT_AMBIENT
			var story: ELProfile = campaign_view.state.map.profile
			if story is ELAllodsCampaignProfile: map_light.fixed_phase = story.fixed_phase(campaign_view.state.map.id)
		return map_light
	if is_instance_valid(arena): return {"light": arena.light, "environment": arena.environment_settings,
		"night_ambient": ELDayNight.ARENA_NIGHT_AMBIENT, "moon_energy": ELDayNight.ARENA_MOON_ENERGY,
		"moon_colour": ELDayNight.ARENA_MOON_COLOUR, "moon_view": _arena_moon_view(),
		"colour_busy": func() -> bool: return is_instance_valid(effects) and bool(effects.scene_light.active)}
	return {}

## The horizontal direction (world space) the battle's standing view looks
## from, which places the moon on the viewer's side of the field. It is the
## first player's authored view, read once per arena, so the moon does not
## turn with the orbiting camera or a hot-seat swap.
var _moon_view_key := []
var _moon_view := Vector3.BACK
func _arena_moon_view() -> Vector3:
	var key := [arena.get_instance_id(), auto_camera.get_instance_id() if auto_camera != null else 0]
	if key != _moon_view_key:
		_moon_view_key = key
		var original: Dictionary = auto_camera.standing_view() if auto_camera != null else {}
		var yaw := float(original.get("yaw", -0.38))
		var frame := stage.global_basis if is_instance_valid(stage) and stage.is_inside_tree() else Basis.IDENTITY
		_moon_view = (frame * Vector3(sin(yaw), 0.0, cos(yaw))).normalized()
	return _moon_view

## DLSS Ray Reconstruction for the path tracer, under its other options. Only
## an engine with NVIDIA's SDK shows it; it is greyed out, with the reason,
## until path tracing and DLSS upscaling can both run.
func _ray_reconstruction_row(box: VBoxContainer) -> void:
	_ray_reconstruction_refresh = Callable()
	if not ELGraphicsSDK.compiled(ELGraphicsSDK.NVIDIA): return
	var values: Dictionary = settings.values
	var toggle := CheckButton.new()
	toggle.name = "RayReconstruction"
	toggle.button_pressed = bool(values.ray_reconstruction)
	_settings_row(box, "DLSS Ray Reconstruction", ELGraphicsSDK.RAY_RECONSTRUCTION_HELP, toggle)
	var note := _row_note(toggle)
	toggle.toggled.connect(func(on: bool):
		var before := values.duplicate()
		values.ray_reconstruction = on
		# A launcher start that left Ray Reconstruction out offers a restart.
		var message := ELGraphicsSDK.restart_message(before, values)
		if not message.is_empty(): _offer_restart(message, values))
	_ray_reconstruction_refresh = func():
		if not is_instance_valid(toggle): return
		var reason := _t(ELGraphicsSDK.ray_reconstruction_reason(values, ELPathTracingSupport.available() and bool(values.path_tracing)))
		toggle.disabled = not reason.is_empty()
		_set_row_note(toggle, note, ELGraphicsSDK.RAY_RECONSTRUCTION_HELP, PackedStringArray([reason]) if not reason.is_empty() else PackedStringArray())
	_ray_reconstruction_refresh.call()

## Upscaling (the upscaler: NVIDIA DLSS, or AMD FSR with the version this GPU
## gets), its quality, and frame generation (the upscaler's vendor), above
## Anti-aliasing (ELGraphicsSDK). Only an engine with the vendors' SDKs shows
## them. Choices this computer cannot use are greyed out and a line under the
## row says why; a change that needs another vendor set up offers a restart.
func _upscaling_rows(box: VBoxContainer, smoothing: OptionButton, scale_slider: HSlider) -> void:
	if not ELGraphicsSDK.engine_has_sdk(): return
	var values: Dictionary = settings.values
	var upscaler := OptionButton.new()
	upscaler.name = "Upscaler"
	for vendor: int in ELGraphicsSDK.UPSCALERS: upscaler.add_item(ELGraphicsSDK.upscaler_name(vendor, _t), vendor)
	_settings_row(box, "Upscaling", ELGraphicsSDK.UPSCALING_HELP, upscaler)
	var upscaler_note := _row_note(upscaler)
	var quality := OptionButton.new()
	quality.name = "UpscaleQuality"
	for level in 4: quality.add_item(ELGraphicsSDK.quality_name(level, ELGraphicsSDK.NVIDIA, _t), level)
	_settings_row(box, "Upscale quality", ELGraphicsSDK.QUALITY_HELP, quality)
	var generation := CheckButton.new()
	generation.name = "FrameGeneration"
	_settings_row(box, "Frame generation", ELGraphicsSDK.FRAME_GENERATION_HELP, generation)
	var generation_note := _row_note(generation)
	var restart_row := HBoxContainer.new()
	restart_row.name = "UpscalingRestartRow"
	restart_row.add_theme_constant_override("separation", 12)
	box.add_child(restart_row)
	var hint := _label("", 14, ELMenuKit.TITLE_INK if _settings_kit != null else ACCENT)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	restart_row.add_child(hint)
	var restart := Button.new()
	restart.name = "UpscalingRestart"
	restart.text = _t("Restart now")
	restart.focus_mode = Control.FOCUS_NONE
	restart_row.add_child(restart)
	var refresh := func():
		# Choices sharing a reason (the renderer, a missing SDK) say it once.
		var reasons := {}
		for i in upscaler.item_count:
			var reason := _t(ELGraphicsSDK.upscaling_reason(upscaler.get_item_id(i)))
			upscaler.set_item_disabled(i, not reason.is_empty())
			upscaler.set_item_tooltip(i, reason)
			if not reason.is_empty():
				if not reasons.has(reason): reasons[reason] = PackedStringArray()
				reasons[reason].append(upscaler.get_item_text(i))
		var lines := PackedStringArray()
		for reason: String in reasons:
			lines.append(reason if reasons[reason].size() == upscaler.item_count - 1 else ", ".join(reasons[reason]) + ": " + reason)
		var vendor := ELGraphicsSDK.upscaler_of(values)
		upscaler.select(maxi(0, upscaler.get_item_index(vendor)))
		_set_row_note(upscaler, upscaler_note, ELGraphicsSDK.UPSCALING_HELP, lines)
		quality.set_item_text(0, ELGraphicsSDK.quality_name(0, vendor, _t))
		quality.select(ELGraphicsSDK.quality_of(values))
		quality.disabled = vendor == ELGraphicsSDK.OFF
		var on := bool(values.frame_generation)
		var reason := _t(ELGraphicsSDK.frame_generation_reason(values))
		generation.set_pressed_no_signal(on)
		# Switching off always works.
		generation.disabled = not on and not reason.is_empty()
		var uses := _t("With these settings: %s.") % _t(ELGraphicsSDK.generation_name(values))
		_set_row_note(generation, generation_note, ELGraphicsSDK.FRAME_GENERATION_HELP, PackedStringArray([reason if not reason.is_empty() else uses]))
		smoothing.disabled = ELGraphicsSDK.active_upscaler(values) != ELGraphicsSDK.OFF
		scale_slider.editable = not smoothing.disabled
		restart_row.visible = ELGraphicsSDK.needs_restart(values)
		if restart_row.visible:
			hint.text = _t(ELGraphicsSDK.NEED_RESTART) % ELGraphicsSDK.VENDOR_NAMES[ELGraphicsSDK.OWNER_NAMES.find(ELGraphicsSDK.wanted_owner(values))]
	var changed := func(before: Dictionary):
		ELGraphicsSDK.normalize(values)
		# The SDKs run only with Forward+ on Vulkan.
		if not ELGraphicsSDK.wanted_owner(values).is_empty() and int(values.renderer) != 1:
			values.renderer = 1
			values.renderer_auto = false
		ELGraphicsSDK.write_owner_file(values)
		_apply_display_options()
		refresh.call()
		if _ray_reconstruction_refresh.is_valid(): _ray_reconstruction_refresh.call()
		var message := ELGraphicsSDK.restart_message(before, values)
		if not message.is_empty(): _offer_restart(message, values)
	upscaler.item_selected.connect(func(index: int):
		var before := values.duplicate()
		values.upscaler = upscaler.get_item_id(index)
		changed.call(before))
	quality.item_selected.connect(func(index: int):
		var before := values.duplicate()
		values.upscale_quality = quality.get_item_id(index)
		changed.call(before))
	generation.toggled.connect(func(on: bool):
		var before := values.duplicate()
		values.frame_generation = on
		changed.call(before))
	restart.pressed.connect(_restart_from_settings)
	refresh.call()
	_on_page_shown(refresh)

## The message that a choice needs a restart (the vendor's SDK is set up when
## the game starts), with Restart now and Later.
func _offer_restart(message: String, values: Dictionary) -> void:
	var vendor: String = ELGraphicsSDK.VENDOR_NAMES[maxi(0, ELGraphicsSDK.OWNER_NAMES.find(ELGraphicsSDK.wanted_owner(values)))]
	var box := ConfirmationDialog.new()
	box.name = "RestartNeeded"
	box.title = _t(ELGraphicsSDK.RESTART_TITLE)
	box.ok_button_text = _t("Restart now")
	box.cancel_button_text = _t("Later")
	var kit := _settings_kit
	var look: Theme = kit.theme() if kit != null else null
	box.theme = look if look != null else _settings_theme()
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 10)
	box.add_child(rows)
	if look != null:
		# The original frame has no title bar: the title heads the box.
		box.borderless = true
		rows.add_child(ELMenuKit.heading(box.title))
	var text := _label(_t(message) % vendor, 16, ELMenuKit.BODY_INK if look != null else INK)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size.x = 400
	rows.add_child(text)
	box.confirmed.connect(_restart_from_settings)
	box.canceled.connect(box.queue_free)
	add_child(box)
	box.popup_centered(Vector2i(480, 0))

## An option list with these (translated) captions.
func _choice_button(button_name: String, captions: Array) -> OptionButton:
	var button := OptionButton.new()
	button.name = button_name
	for caption: String in captions: button.add_item(_t(caption))
	return button

## The status line under a setting's row.
func _row_note(control: Control) -> Label:
	return control.get_meta("row_note") as Label

## A row's status line: only `reasons` (why choices are greyed out, what a
## setting uses now), hidden when there are none. The explanation stays with
## the row's (?).
func _set_row_note(_control: Control, note: Label, _description: String, reasons: PackedStringArray) -> void:
	note.text = "\n".join(reasons)
	note.visible = not note.text.is_empty()

## About: the credits of the graphics technologies this build includes.
func _about_page(page: VBoxContainer) -> void:
	var box := _settings_box(page, "Graphics technologies")
	var credits := RichTextLabel.new()
	credits.name = "GraphicsCredits"
	credits.bbcode_enabled = true
	credits.fit_content = true
	credits.scroll_active = false
	credits.custom_minimum_size.x = 0 if _settings_menu != null else 560
	credits.add_theme_color_override("default_color", ELMenuKit.BODY_INK if _settings_kit != null else INK)
	credits.text = ELGraphicsSDK.credits_bbcode(_t)
	credits.meta_clicked.connect(func(meta: Variant) -> void: OS.shell_open(str(meta)))
	box.add_child(credits)

## A titled group of settings; `featured` frames it in the accent colour.
func _settings_box(page: VBoxContainer, title: String, featured := false) -> VBoxContainer:
	if _settings_kit != null: return _settings_kit.section(page, _t(title), featured)
	var panel := PanelContainer.new()
	panel.name = title.replace(" ", "")
	var style := _style(Color("2a2519f0") if featured else Color("1d201ae0"), ACCENT if featured else Color("4a4032"))
	style.set_content_margin_all(12)
	style.set_corner_radius_all(4)
	panel.add_theme_stylebox_override("panel", style)
	page.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)
	column.add_child(_label(_t(title), 19, ACCENT))
	return column

## One setting: its name and a (?) with its explanation, then its control
## (and an optional extra) on one line; under them a status line that stays
## hidden until _set_row_note gives it something to say.
## Options help of the computer players' strength (ELAIChoice).
const DUEL_AI_HELP := "How strong the computer opponent is in battle, in both games. Easy: the original opponent thinking less. Original: as in the original games. Smarter: judges positions steadily, looks at more replies and reads the fighting of the coming turns before it attacks or blocks. Puzzles are always defended by the smarter opponent. Each campaign and single scenario keeps its own choice: a new game takes it from its difficulty (Original on the lowest, otherwise the choice here), and during a game this changes that game's."
const WORLD_AI_HELP := "First game, single player: how the computer players act on the map. Original: as in the original game. Smarter: computer heroes also pick skills as they level up, buy spells and runes at shops, and computer players cast global spells. Living world: smarter, and idle computer heroes patrol their lands, raid weakly held sites, escort a weaker hero to a siege and go back for runes; each computer player keeps its own temperament (story heroes and neutral creatures act as before). Each campaign and single scenario keeps its own choice: a new game takes it from its difficulty (Original on the lowest, otherwise the choice here), and during a game this changes that game's at once."

func _settings_row(box: VBoxContainer, title: String, description: String, control: Control, extra: Control = null) -> void:
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	box.add_child(row)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 10)
	row.add_child(line)
	var original := _settings_kit != null
	var help_text := _t(description)
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 6)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(heading)
	var caption := _label(_t(title), 15 if original else 16, ELMenuKit.BODY_INK if original else INK)
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	heading.add_child(caption)
	control.set_meta("row_caption", caption)
	# Only the (?) explains the setting: hovering the row or its control
	# shows nothing.
	if not description.is_empty():
		var help := _help_button(help_text)
		help.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		heading.add_child(help)
	control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(control)
	if extra != null:
		extra.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(extra)
	var note := _label("", 12 if original else 13, ELMenuKit.NOTE_INK if original else MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.visible = false
	row.add_child(note)
	control.set_meta("row_note", note)

## A small round (?) button: resting the pointer on it shows `text` in a box
## under its row; a click or tap keeps the box until the next click (touch
## screens have no hover). The engine's tooltip is not used: it goes where
## the pointer is and may leave the Options frame.
func _help_button(text: String) -> Button:
	var help := Button.new()
	help.name = "Help"
	help.text = "?"
	help.set_meta("help_text", text)
	help.focus_mode = Control.FOCUS_NONE
	help.custom_minimum_size = Vector2(22, 22)
	help.add_theme_font_size_override("font_size", 13)
	if _help_styles.is_empty():
		for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
			var round := StyleBoxFlat.new()
			round.bg_color = Color("3a3020") if state.begins_with("hover") else Color("1c1812")
			round.border_color = Color("c9b07a") if state != "normal" else Color("8a7350")
			round.set_border_width_all(1)
			round.set_corner_radius_all(11)
			round.content_margin_left = 6
			round.content_margin_right = 6
			round.content_margin_top = 0
			round.content_margin_bottom = 0
			_help_styles[state] = round
	for state: String in _help_styles: help.add_theme_stylebox_override(state, _help_styles[state])
	for key: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		help.add_theme_color_override(key, ELMenuKit.TITLE_INK)
	help.pressed.connect(func(): _show_help(help))
	help.mouse_entered.connect(func():
		_help_hovered = help
		await get_tree().create_timer(0.4).timeout
		if _help_hovered == help and is_instance_valid(help) and help.is_visible_in_tree(): _hover_help(help))
	for ended: Signal in [help.mouse_exited, help.visibility_changed, help.tree_exiting]:
		ended.connect(func():
			if _help_hovered == help: _help_hovered = null
			_hide_hover_help())
	return help

## The (?) buttons' looks, shared; the (?) under the pointer; the box shown
## while it rests there.
var _help_styles := {}
var _help_hovered: Control
var _help_layer: CanvasLayer
var _help_hover_box: PanelContainer

## Where a setting's help goes (window pixels): under the row of its (?), or
## above it when there is no room below, from the row's left edge and no
## wider than the page; always inside the page's visible area, so it never
## covers the (?) or leaves the Options frame.
func _help_place(button: Control, text: String) -> Dictionary:
	var line: Control = button.get_parent().get_parent() if button.get_parent() != null and button.get_parent().get_parent() is Control else button
	var to_window := line.get_global_transform_with_canvas()
	var scale := clampf(to_window.get_scale().y, 0.6, 2.0)
	var row := to_window * Rect2(Vector2.ZERO, line.size)
	var bounds := get_viewport().get_visible_rect()
	var area: Node = line.get_parent()
	while area != null and not area is ScrollContainer: area = area.get_parent()
	if area is ScrollContainer:
		bounds = (area as Control).get_global_transform_with_canvas() * Rect2(Vector2.ZERO, (area as Control).size)
	var margin := 6.0 * scale
	var pad := 9.0 * scale
	var font_size := roundi(15.0 * scale)
	var font := button.get_theme_font("font", "Label")
	var left := clampf(row.position.x, bounds.position.x + margin, bounds.end.x - margin - 80.0 * scale)
	var width := bounds.end.x - margin - left
	# A short text gets a box of its own width.
	width = minf(width, font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + 2.0 * pad + 4.0)
	var height := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, width - 2.0 * pad, font_size).y + 2.0 * pad
	var gap := 3.0 * scale
	var below := row.end.y + gap
	var above := row.position.y - gap - height
	var top := below
	if below + height > bounds.end.y:
		top = above if above >= bounds.position.y or row.position.y - bounds.position.y > bounds.end.y - row.end.y else below
	top = clampf(top, bounds.position.y, maxf(bounds.position.y, bounds.end.y - height))
	return {"rect": Rect2(left, top, width, height), "font_size": font_size, "pad": pad}

## The help box's look and text for `place` (see _help_place).
func _help_box(text: String, place: Dictionary) -> PanelContainer:
	var box := PanelContainer.new()
	box.name = "HelpBox"
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color("101210f4")
	style.border_color = Color("8a7350")
	style.set_border_width_all(1)
	style.set_content_margin_all(place.pad)
	box.add_theme_stylebox_override("panel", style)
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.custom_minimum_size.x = place.rect.size.x - 2.0 * place.pad
	label.add_theme_font_size_override("font_size", place.font_size)
	label.add_theme_color_override("font_color", ELMenuKit.BODY_INK)
	box.add_child(label)
	return box

## The help of the (?) under the pointer, over everything, until it leaves.
func _hover_help(button: Control) -> void:
	_hide_hover_help()
	var text := str(button.get_meta("help_text", ""))
	if text.is_empty(): return
	if _help_layer == null:
		_help_layer = CanvasLayer.new()
		_help_layer.layer = 126
		add_child(_help_layer)
	var place := _help_place(button, text)
	_help_hover_box = _help_box(text, place)
	_help_hover_box.position = place.rect.position
	_help_hover_box.size = place.rect.size
	_help_layer.add_child(_help_hover_box)

func _hide_hover_help() -> void:
	if is_instance_valid(_help_hover_box): _help_hover_box.queue_free()
	_help_hover_box = null

## The help of a clicked or tapped (?), until the next click.
func _show_help(button: Control) -> void:
	_hide_hover_help()
	var text := str(button.get_meta("help_text", ""))
	if text.is_empty(): return
	var place := _help_place(button, text)
	var popup := PopupPanel.new()
	popup.name = "HelpPopup"
	var box := _help_box(text, place)
	popup.add_theme_stylebox_override("panel", box.get_theme_stylebox("panel"))
	var label := box.get_child(0)
	box.remove_child(label)
	box.free()
	popup.add_child(label)
	add_child(popup)
	popup.popup_hide.connect(popup.queue_free)
	popup.popup(Rect2i(Vector2i(place.rect.position.round()), Vector2i(place.rect.size.ceil())))

## The settings dialog's look: the game's dark panels and gold accents.
func _settings_theme() -> Theme:
	var theme := Theme.new()
	theme.default_font_size = 16
	var window := _style(Color("14161ef8"), Color("66523a"))
	window.set_content_margin_all(14)
	theme.set_stylebox("panel", "AcceptDialog", window)
	# The frame round the dialog, its title bar included.
	var frame := _style(Color("14161ef8"), Color("66523a"))
	frame.expand_margin_top = 34
	frame.expand_margin_left = 6
	frame.expand_margin_right = 6
	frame.expand_margin_bottom = 6
	for kind in ["embedded_border", "embedded_unfocused_border"]: theme.set_stylebox(kind, "Window", frame)
	theme.set_color("title_color", "Window", ACCENT)
	theme.set_font_size("title_font_size", "Window", 18)
	# Switches: a gold track when on, a dark one when off.
	var none := StyleBoxEmpty.new()
	for state in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]: theme.set_stylebox(state, "CheckButton", none)
	theme.set_icon("checked", "CheckButton", _switch_icon(true, false))
	theme.set_icon("unchecked", "CheckButton", _switch_icon(false, false))
	theme.set_icon("checked_disabled", "CheckButton", _switch_icon(true, true))
	theme.set_icon("unchecked_disabled", "CheckButton", _switch_icon(false, true))
	for kind in ["Button", "OptionButton"]:
		theme.set_stylebox("normal", kind, _style(Color("161913e8"), Color("66523a")))
		theme.set_stylebox("hover", kind, _style(Color("353329"), ACCENT))
		theme.set_stylebox("pressed", kind, _style(Color("483b2e"), ACCENT))
		theme.set_stylebox("disabled", kind, _style(Color("17171188")))
		theme.set_color("font_color", kind, INK)
		theme.set_color("font_disabled_color", kind, Color("81918b"))
	theme.set_stylebox("panel", "TabContainer", _style(Color("181a14f0"), Color("4a4032")))
	theme.set_stylebox("tab_selected", "TabContainer", _style(Color("2a2519"), ACCENT))
	theme.set_stylebox("tab_unselected", "TabContainer", _style(Color("16181288"), Color("3a3328")))
	theme.set_stylebox("tab_hovered", "TabContainer", _style(Color("26241c"), Color("66523a")))
	theme.set_color("font_selected_color", "TabContainer", ACCENT)
	theme.set_color("font_unselected_color", "TabContainer", MUTED)
	theme.set_color("font_hovered_color", "TabContainer", INK)
	return theme

## A switch drawn for the settings dialog: a rounded track with its knob
## at the right (on, gold) or left (off, dark); faded when disabled.
static func _switch_icon(on: bool, disabled: bool) -> Texture2D:
	const W := 46
	const H := 24
	var image := Image.create(W, H, false, Image.FORMAT_RGBA8)
	var track := ACCENT.darkened(0.15) if on else Color("3a3a34")
	var knob := Color("f4ecd8") if on else Color("9aa39f")
	var edge := Color("66523a")
	var radius := H * 0.5
	var centre := Vector2(W - radius if on else radius, radius)
	for y in H:
		for x in W:
			var p := Vector2(x + 0.5, y + 0.5)
			# Distance to the track's capsule (a segment between the end centres).
			var nearest := Vector2(clampf(p.x, radius, W - radius), radius)
			var d := p.distance_to(nearest) - radius
			var colour := Color(0, 0, 0, 0)
			if d < 0.0: colour = edge if d > -1.2 else track
			colour.a *= clampf(0.5 - d, 0.0, 1.0)
			var k := p.distance_to(centre) - (radius - 3.5)
			if k < 0.0: colour = colour.blend(Color(knob, clampf(0.5 - k, 0.0, 1.0)))
			if disabled: colour.a *= 0.4
			image.set_pixel(x, y, colour)
	return ImageTexture.create_from_image(image)

## Starts the game again (for a new renderer) and closes this one.
func _restart_game() -> void:
	if not _save_expedition_before_exit(): return
	settings.save_file()
	ELGraphicsSDK.write_owner_file(settings.values)
	OS.create_process(OS.get_executable_path(), _relaunch_args(false))
	get_tree().quit()

## This game's command line with the chosen renderer in place of any named
## one; `marked` adds the note that stops a second automatic restart.
func _relaunch_args(marked: bool) -> PackedStringArray:
	var has_sdk := ELGraphicsSDK.engine_has_sdk()
	return ELRendererChoice.relaunch_args(ELRendererChoice.wants_vulkan(settings.values, has_sdk),
		ELGraphicsSDK.wanted_owner(settings.values) if has_sdk else null, marked)

## At start: when the chosen renderer is not the one running, the game
## starts again with it (once; a renderer that cannot start is not retried,
## and a renderer named on the command line wins). The start-up screen
## (ELRendererChoice.restart_early) already starts again for a saved
## renderer choice it can read; this covers the rest.
func _ensure_renderer() -> bool:
	if get_tree().current_scene != self or OS.has_feature("web") or OS.has_feature("mobile"): return false
	# The upscaler's vendor is set up when the engine starts: a changed
	# choice (or a missing file) restarts the game once, like the renderer.
	ELGraphicsSDK.write_owner_file(settings.values)
	if OS.has_feature("editor"): return false
	if OS.get_cmdline_user_args().has("--renderer-restarted") or OS.get_cmdline_user_args().has(ELRendererChoice.LAUNCHER_START_ARG) or OS.get_cmdline_args().has("--rendering-method"): return false
	var forward := ELRendererChoice.wants_vulkan(settings.values, ELGraphicsSDK.engine_has_sdk())
	var wanted := "forward_plus" if forward else "gl_compatibility"
	if RenderingServer.get_current_rendering_method() == wanted and not ELGraphicsSDK.needs_restart(settings.values): return false
	OS.create_process(OS.get_executable_path(), _relaunch_args(true))
	get_tree().quit()
	return true

## The active game's preferences (each original keeps its own settings).
func _use_edition(edition: String) -> void:
	settings.use_edition(edition)
	ELMoviePlayer.mode = int(settings.values.movies)

## Options (or the remake dialog) changed the preferences: every running part
## takes the new values.
func _apply_settings() -> void:
	ELMoviePlayer.mode = int(settings.values.movies)
	if is_instance_valid(discord): discord.enabled = bool(settings.values.discord_activity)
	ELSettings.apply_display(get_viewport(), settings.values)
	if is_instance_valid(path_tracing): path_tracing.display_applied()
	if is_instance_valid(arena) and arena.light != null:
		# Options can change while tracing owns this light. Keep raster
		# shadows off until tracing releases it, but remember the new choice.
		if arena.light.has_meta("traced_shadow"):
			arena.light.set_meta("traced_shadow", bool(settings.values.shadows))
			arena.light.shadow_enabled = false
		else:
			arena.light.shadow_enabled = settings.values.shadows
		arena.set_shadow_filter(settings.values.soft_shadows)
		arena.set_detail(bool(settings.values.terrain_detail))
		arena.set_water(bool(settings.values.enhanced_water))
		arena.tree_wind.set_enabled(bool(settings.values.get("animated_objects", true)))
	ELEffectLook.use(settings.values)
	ELIconUpscale.use(settings.values)
	if is_instance_valid(arena): ELEffectLook.sync(arena.environment_settings, effects)
	if is_instance_valid(blood): blood.set_enabled(bool(settings.values.blood))
	_layout_hud()
	_preview_volumes(settings.values)
	if campaign_view != null: campaign_view.apply_settings()
	if is_instance_valid(_autochess_screen): _autochess_screen.apply_settings(settings.values)
	_refresh()

## What Discord shows: the game, the screen or mode, and what is happening in
## it (ELDiscordStatus). No player or save names.
func _discord_activity() -> Dictionary:
	discord.enabled = bool(settings.values.get("discord_activity", true))
	return ELDiscordStatus.describe(self)

func _preview_volumes(values: Dictionary) -> void:
	if is_instance_valid(_arena_screen): _arena_screen.apply_volumes(values)
	if is_instance_valid(battle_audio): battle_audio.apply_volumes(values)
	if is_instance_valid(_autochess_screen): _autochess_screen.apply_volumes(values)
	if front_menu != null: front_menu.apply_volumes(values)
	if campaign_view != null: campaign_view.preview_volumes(values)

## See `_debug_options`.
func _open_debug_options() -> void:
	await get_tree().create_timer(0.5).timeout
	var where := _debug_options.get_slice(":", 0)
	var page := _debug_options.get_slice(":", 1) if _debug_options.contains(":") else "general"
	var then := _debug_options.get_slice(":", 2) if _debug_options.count(":") >= 2 else ""
	var host: ELFrontMenu = null
	match where:
		"menu":
			if not _show_front_menu(): return
			front_menu.options_ui.open("menu", page)
			host = front_menu
		"battle":
			_open_battle_options()
			if options_host != null: options_host.options_ui.show_page(page)
			host = options_host
		"remake":
			menu.show()
	# A third part opens a list of the page ("OptionButtonName"), the first
	# setting's help box ("help") or tooltip ("hover"), or the restart message
	# ("restart").
	if then.is_empty() or host == null: return
	await get_tree().create_timer(0.5).timeout
	if then == "restart":
		_offer_restart(ELGraphicsSDK.RESTART_FRAME_GENERATION, {"frame_generation": true})
		return
	# Hidden pages are kept too: the shown page is searched.
	var shown: Node = host.options_ui.remake_panel if is_instance_valid(host.options_ui.remake_panel) else host.canvas
	# "end": the page scrolled to its last rows.
	if then == "end":
		for scroll: Node in shown.find_children("*", "ScrollContainer", true, false):
			if scroll.is_visible_in_tree(): scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)
		return
	if then in ["help", "hover"]:
		var help := shown.find_child("Help", true, false)
		if not help is Button: return
		if then == "help":
			help.pressed.emit()
			return
		# The pointer rests on the (?): its tooltip shows.
		var at: Vector2 = help.get_global_transform_with_canvas() * (help.size * 0.5)
		get_viewport().warp_mouse(at)
		var motion := InputEventMouseMotion.new()
		motion.position = at
		motion.global_position = at
		Input.parse_input_event(motion)
		return
	var found := shown.find_child(then, true, false)
	if found is OptionButton: found.show_popup()

## The original Options screen over the battle, on its combat page; its
## Surrender concedes the campaign battle or the Duel mode round.
func _open_battle_options() -> void:
	menu.hide()
	var host := _battle_host()
	if host == null: return
	host.open_hosted("options", true, "combat")
	options_layer.show()
	host.show()

## The original screens hosted over the battle (Options, and in the second
## game the Esc menu's Load, Encyclopaedia and questions).
func _battle_host() -> ELFrontMenu:
	if profile == null or not ELFrontMenu.supports(profile):
		_notice("The original Options art is unavailable.")
		return null
	if options_host != null and options_host.edition != profile.id:
		options_layer.queue_free()
		options_host = null
	if options_host == null:
		options_layer = CanvasLayer.new()
		options_layer.layer = 6
		add_child(options_layer)
		options_host = ELFrontMenu.new()
		options_host.console_captures = _battle_host_keys
		options_host.settings = settings
		options_layer.add_child(options_host)
		var options_profile: ELProfile = profiles[profile.id] if profile is ELAllodsProfile else profile
		if not options_host.build({profile.id: options_profile}, profile.id):
			options_layer.queue_free()
			options_host = null
			return
		options_host.settings_previewed.connect(_preview_volumes)
		options_host.hosted_closed.connect(func():
			options_host.hide()
			options_layer.hide()
			_apply_settings()
			var command := options_host.options_ui.last_command
			options_host.options_ui.last_command = ""
			# First game: the general page's Load, Main menu and Quit work in a
			# battle as on the map (player report #65).
			match command:
				"Surrender": _ask_surrender()
				"GOLoad": _esc_load()
				"GOMenu": _esc_exit_to_menu()
				"GOQuit": _quit_after_expedition_save()
			# Another box replaced a waiting hand-over: show it again.
			if hot_pending: call_deferred("_show_handover"))
		options_host.slot_chosen.connect(_load_slot)
	options_host.options_ui.last_command = ""
	return options_host

func _surrender_battle() -> void:
	if network_duel != null:
		if not network_duel.surrender(): _notice("You can concede when it is your action.")
	elif _arena_battle != null:
		if duel.phase == ELDuel.Phase.FINISHED: return
		duel.heroes[0].health = 0
		duel._check_winner()
		_save_arena_battle(_arena_battle.get_instance_id())
	elif _expedition_battle != null:
		duel.heroes[0].health = 0
		duel._check_winner()
		_save_expedition_battle(_expedition_battle.get_instance_id())
	elif _campaign_battle() != null: _surrender_encounter()
	elif duel_match != null: _surrender_round()
	else: _notice("Surrender ends campaign battles and Duel mode rounds.")

func _open_setup() -> void:
	if expedition_run != null and expedition_run.refined() and not _expedition_save_error.is_empty():
		_show_expedition()
		return
	if _arena_battle != null:
		_notice("Return to the main menu to pause the Arena run first.")
		return
	if _campaign_battle() != null:
		_notice("Finish or surrender the campaign battle first.")
		return
	if profiles.is_empty():
		_content_menu()
		return
	# The setup panel stands over a battle of the chosen game.
	if duel == null: _start(profile.id if profile != null else (launch_profile if profiles.has(launch_profile) else String(profiles.keys()[0])), {}, null, -1, true)
	menu.hide()
	if setup_panel != null:
		ui.remove_child(setup_panel)
		setup_panel.queue_free()
	setup_panel = ELDuelSetup.new()
	ui.add_child(setup_panel)
	setup_panel.add_theme_stylebox_override("panel", _style(Color("111710fc"), ACCENT))
	setup_panel.build(profiles, profile.id if profile != null else launch_profile, match_options)
	setup_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	setup_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	setup_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	setup_panel.begin.connect(func(edition: String, options: Dictionary, mode: int):
		demo = false
		mode_select.select(0)
		_start(edition, options)
		_first_tutorial_battle())
	setup_panel.resume_requested.connect(func(): _load_duel(setup_panel.chosen_edition()))
	setup_panel.campaign_requested.connect(_open_campaigns)
	setup_panel.visibility_changed.connect(_refresh)
	_refresh()

func _open_campaigns(from_map := false) -> void:
	if arena_run != null:
		_notice("Return to the main menu to pause the Arena run first.")
		return
	if _campaign_battle() != null:
		_notice("Finish or surrender the campaign battle first.")
		return
	if profiles.is_empty(): return
	if from_map and (campaign_view == null or strategic_session != null): return
	menu.hide()
	if setup_panel != null: setup_panel.hide()
	_close_campaign_setup()
	campaign_setup = ELCampaignSetup.new()
	if from_map:
		campaign_view.show_remake_picker(campaign_setup)
		campaign_setup.closed.connect(campaign_view.close_remake_menu)
	else: ui.add_child(campaign_setup)
	campaign_setup.settings = settings
	var edition := campaign_view.state.map.profile.id if from_map else (profile.id if profile != null else launch_profile)
	campaign_setup.build(profiles, edition)
	campaign_setup.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	campaign_setup.grow_horizontal = Control.GROW_DIRECTION_BOTH
	campaign_setup.grow_vertical = Control.GROW_DIRECTION_BOTH
	campaign_setup.begin.connect(_begin_campaign)
	campaign_setup.resume_requested.connect(func(): _resume_campaign(false, ELSingleScenario.campaign_file(campaign_setup.chosen_edition())))
	campaign_setup.closed.connect(_close_campaign_setup)

func _close_campaign_setup() -> void:
	if campaign_setup == null: return
	campaign_setup.hide()
	campaign_setup.queue_free()
	campaign_setup = null

## The mounted games as `scenario` (a chapter row, a progress or a save's) is
## played: the story campaign with Evil Islands brings its own second game.
func _chapter_profiles(scenario: Variant) -> Dictionary:
	return ELAllodsCampaignProfile.profiles_for(profiles, scenario)

func _begin_campaign(edition: String, scenario: Dictionary, difficulty: int, restored: Dictionary = {}, online: ELStrategicSession = null) -> void:
	if arena_run != null:
		_notice("Return to the main menu to pause the Arena run first.")
		return
	ELCrashReport.trace("map load %s %s (difficulty %d%s)" % [edition, scenario.get("script", scenario.get("file_name", "?")), difficulty, ", from a save" if not restored.is_empty() else ""])
	ELCrashReport.where("map %s %s" % [edition, scenario.get("script", scenario.get("file_name", "?"))])
	if campaign_view != null: campaign_view.close_remake_menu()
	_close_campaign_setup()
	_notice("Loading chapter…")
	# The original goes straight from the briefing to the map: no battle
	# scene or earlier map stays on screen while the chapter builds.
	var cover := _loading_cover(profiles[edition])
	var games := _chapter_profiles(restored.state.scenario if not restored.is_empty() else scenario)
	var stage_was_visible := stage != null and stage.visible
	if stage != null: stage.hide()
	set_process(false)
	set_process_unhandled_input(false)
	# A second-game chapter chosen from the chapter list joins the campaign
	# order at its row (no carried data); menu chapters bring their progress.
	if edition == "el2" and restored.is_empty() and not scenario.has(ELSecondCampaign.KEY) and scenario.has("campaign") and profiles.has(edition):
		var progress := ELSecondCampaign.for_chapter(games[edition], str(scenario.campaign), scenario, difficulty)
		if not progress.is_empty():
			if ELAIChoice.valid(scenario.get("ai")): progress.ai = ELAIChoice.normalized(scenario.ai)
			scenario = scenario.duplicate()
			scenario[ELSecondCampaign.KEY] = progress
	var previous := campaign_view
	if previous != null: previous.paused = true
	await get_tree().process_frame
	# Before the map: its panels show these portraits.
	if games[edition] is ELAllodsProfile: await ELAllodsStudio.prepare(self, games[edition])
	cover.panel.stage = 2
	cover.panel.queue_redraw()
	if games[edition] is ELAllodsCampaignProfile:
		await ELAllodsEndScene.prepare(self, games[edition], func(done: float) -> void: cover.panel.show_progress(done * 0.15, false))
	await get_tree().process_frame
	if online != null and (online != strategic_session or not online.link.live):
		cover.queue_free()
		_release_menu_music()
		return
	campaign_view = ELAdventureView.new()
	campaign_view.strategic_session = online
	campaign_view.loading_progress = cover.panel.show_progress
	if edition == "el1" and profiles.has("el2"): campaign_view.naval_source = profiles["el2"]
	if edition == "el1" and profiles.has("el2") and bool(settings.values.get("first_shore_objects", true)): campaign_view.decor_source = profiles["el2"]
	# First game: the second game's battle dome, borrowed when it is installed.
	if edition == "el1" and profiles.has("el2") and bool(settings.values.get("first_battle_dome", true)): campaign_view.dome_source = profiles["el2"]
	campaign_view.battle_start_still = bool(settings.values.get("first_battle_start_still", false))
	add_child(campaign_view)
	_use_edition(edition)
	if not campaign_view.build(games[edition], scenario, settings, difficulty, restored):
		cover.queue_free()
		_release_menu_music()
		if stage != null: stage.visible = stage_was_visible
		_notice(campaign_view.error)
		campaign_view.queue_free()
		campaign_view = previous
		if previous != null: previous.paused = false
		else:
			set_process(true)
			set_process_unhandled_input(true)
		if online != null: online.link.abort("The strategic map view could not be opened.")
		return
	if previous != null:
		remove_child(previous)
		previous.queue_free()
	if path_tracing != null:
		path_tracing.register(campaign_view.camera, campaign_view.world, campaign_view.world.sun, campaign_view.world.environment)
	# The map stands still while the battle shaders compile under the cover.
	var was_paused := campaign_view.paused
	campaign_view.paused = true
	await _warm_battle_shaders(edition)
	if not is_instance_valid(campaign_view):
		cover.queue_free()
		_release_menu_music()
		return
	campaign_view.paused = was_paused
	cover.queue_free()
	_release_menu_music()
	# A battle behind the front end (one left from before the menu) is not
	# coming back; the map's encounters build their own.
	if front_menu != null and _campaign_battle() == null: _drop_battle()
	_park_battle()
	ui.hide()
	campaign_view.leave_requested.connect(_leave_campaign)
	campaign_view.campaigns_requested.connect(_open_campaigns.bind(true))
	campaign_view.resume_requested.connect(func(): _resume_campaign(false, ELSaveSlots.quick_load_path(campaign_view.state), edition))
	campaign_view.slot_requested.connect(_load_slot)
	campaign_view.encounter_requested.connect(_begin_map_encounter)
	campaign_view.chapter_requested.connect(func(next: Dictionary):
		if edition == "el1": _show_chapter_info(next, campaign_view.state.difficulty)
		else: _begin_campaign(edition, next, campaign_view.state.difficulty))
	campaign_view.campaign_map_requested.connect(_show_campaign_map)
	if campaign_view.director.encounter != null:
		var encounter := campaign_view.director.encounter
		_begin_encounter(encounter.hero_id, encounter.opponent_id, restored.is_empty())
		if online == null or not online.observes_battle():
			var combat_view: Dictionary = restored.camera.get("battle", {})
			var session := ELMatchSave.session(combat_view)
			_restore_orbit(session.camera)
	elif online != null:
		online.view_opened()
		campaign_view._refresh_hero_info()

## The menu's interface music, kept through a chapter's loading screen, stops
## once the map is up (or the loading failed).
func _release_menu_music() -> void:
	if front_menu != null: front_menu.release_music()

## A map battle the player opens (the pre-battle panel's Begin). It opens
## at once, with no loading screen: the shaders and pipelines its first
## frames need were compiled under the chapter's loading screen
## (_warm_battle_shaders).
func _begin_map_encounter(hero: int, opponent: int) -> void:
	_begin_encounter(hero, opponent)

## The games whose battle shaders this run has compiled, with or without
## path tracing (_warm_battle_shaders).
static var _battle_shaders_warmed := {}
## The hidden battle is drawn until WARM_BATTLE_QUICK frames in a row come
## back within WARM_BATTLE_FRAME_USEC (its pipelines are made: with the
## render thread apart from the game's, the first frames are handed over
## before they are drawn), at least WARM_BATTLE_FRAMES and at most
## WARM_BATTLE_MS.
const WARM_BATTLE_FRAMES := 3
const WARM_BATTLE_QUICK := 3
const WARM_BATTLE_FRAME_USEC := 40000
const WARM_BATTLE_MS := 10000

## The first battle of a run compiled the shaders and pipelines of
## everything a battle draws (the arena's ground, sky and water, the
## figures, their traced looks) in its opening frames: about 2 s of a
## frozen picture on an RTX 3090 Ti after an update of the game or the
## graphics driver, 0.3 s with warm caches, and none in later battles.
## Under the chapter's loading screen, once a run and game, a battlefield
## with two heroes is drawn out of sight until its frames come quickly
## (5 s after an update with path tracing, 0.7 s otherwise), so the map's
## battles open at once, with no loading screen of their own.
## The front end starts it too, behind its menus, for the battles opened from
## there (duels, the Arena, puzzles).
func _warm_battle_shaders(edition: String) -> void:
	var key := edition + ("|traced" if path_tracing != null and path_tracing.enabled else "")
	if _battle_shaders_warmed.has(key) or DisplayServer.get_name() == "headless" or not profiles.has(edition): return
	if RenderingServer.get_current_rendering_method() == "dummy": return
	_battle_shaders_warmed[key] = true
	var source: ELProfile = profiles[edition]
	var started := Time.get_ticks_msec()
	var main := get_viewport()
	var port := SubViewport.new()
	port.name = "BattleShaderWarmup"
	port.own_world_3d = true
	# Pipelines follow the target's formats, not its size: the window's.
	port.size = Vector2i(320, 180)
	port.msaa_3d = main.msaa_3d
	port.screen_space_aa = main.screen_space_aa
	port.use_hdr_2d = main.use_hdr_2d
	port.use_debanding = main.use_debanding
	# Temporal smoothing draws the motion vectors DLSS, FSR and TAA read
	# (their own shader variants); the upscalers stay the window's alone.
	port.use_taa = RenderingServer.get_current_rendering_method() != "gl_compatibility"
	port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(port)
	var hidden_arena := ELArena.new()
	port.add_child(hidden_arena)
	# A Kinet battlefield: its water has looks of its own besides the ground,
	# sky and scenery every battlefield draws.
	var arena_id := "Blue.002" if edition == "el1" else "Blue.001"
	if hidden_arena.build(source, arena_id):
		hidden_arena.light.shadow_enabled = settings.values.shadows
		hidden_arena.set_shadow_filter(settings.values.soft_shadows)
		hidden_arena.set_detail(bool(settings.values.terrain_detail))
		hidden_arena.set_water(bool(settings.values.enhanced_water))
		hidden_arena.tree_wind.set_enabled(bool(settings.values.get("animated_objects", true)))
		var lens := Camera3D.new()
		lens.environment = hidden_arena.environment_settings
		lens.fov = ELAutoCamera.SECOND_VIEW_FOV if edition == "el2" else ELAutoCamera.VIEW_FOV
		port.add_child(lens)
		lens.position = Vector3(0, 10, 20)
		lens.look_at(Vector3(0, 0.6, -0.5))
		lens.current = true
		# A traced battle draws without the sun's shadow maps and with the
		# normal and roughness pass and the motion vectors the tracer reads.
		if path_tracing != null and path_tracing.enabled:
			hidden_arena.light.shadow_enabled = false
			var asks := CompositorEffect.new()
			asks.effect_callback_type = CompositorEffect.EFFECT_CALLBACK_TYPE_POST_OPAQUE
			asks.needs_normal_roughness = true
			asks.needs_motion_vectors = true
			lens.compositor = Compositor.new()
			lens.compositor.compositor_effects = [asks]
		# Two heroes, as a battle opens: a figure's look is the same
		# shader whatever its model and texture.
		var heroes: Array = source.table("HeroTemplates").values()
		for side in mini(2, heroes.size()):
			var hero: Dictionary = heroes[side]
			var figure := ELModel.new()
			port.add_child(figure)
			var second := String(hero.get("Texture2", ""))
			if figure.build(source, String(hero.get("Model", "")), "Heroes/" + String(hero.get("Texture", "")), "Heroes/" + second if not second.is_empty() else ""):
				figure.position = ELMeleePlayback.hero_position(side)
				figure.position.y = hidden_arena.ground_height(figure.position.x, figure.position.z)
				figure.rotation.y = _facing(side)
				figure.play("cidle")
		var quick := 0
		var drawn := 0
		var last := Time.get_ticks_usec()
		var times: Array[String] = []
		while (drawn < WARM_BATTLE_FRAMES or quick < WARM_BATTLE_QUICK) and Time.get_ticks_msec() - started < WARM_BATTLE_MS:
			await RenderingServer.frame_post_draw
			var now := Time.get_ticks_usec()
			# Only a frame that drew the battle counts (the render thread
			# draws the hidden view some frames after it is set up).
			var objects := RenderingServer.viewport_get_render_info(port.get_viewport_rid(), RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_OBJECTS_IN_FRAME)
			times.append("%d/%d" % [(now - last) / 1000, objects])
			if objects > 0:
				quick = quick + 1 if now - last < WARM_BATTLE_FRAME_USEC else 0
				drawn += 1
			last = now
		print_verbose("Battle shader warm-up frames (ms): " + ", ".join(times))
	port.queue_free()
	print_verbose("Battle shaders for %s compiled under the loading screen in %d ms" % [edition, Time.get_ticks_msec() - started])

## The loading screen with the original progress-panel artwork. The original
## shows it on black; the remake puts the edition's main-menu picture behind
## it (ELFrontMenu.backdrop).
func _loading_cover(source: ELProfile) -> ChapterLoading:
	var layer := ChapterLoading.new()
	layer.layer = 100
	layer.name = "ChapterLoading"
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.mouse_filter = Control.MOUSE_FILTER_STOP
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(black)
	var picture := ELFrontMenu.backdrop(source)
	if picture != null:
		black.add_child(picture)
		picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.panel = LoadingPanel.new()
	black.add_child(layer.panel)
	layer.panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.panel.build(source)
	add_child(layer)
	return layer

class ChapterLoading extends CanvasLayer:
	var panel: LoadingPanel

class LoadingPanel extends Control:
	const DESIGN := Vector2(1024, 768)
	var pieces: Array[Dictionary] = []
	var stage := 1

	## Fills the bar to `fraction` (0..1) of its pieces and shows it at once:
	## the chapter is built in one long call, so the frame is drawn here.
	func show_progress(fraction: float, immediate := true) -> void:
		var last := 1
		for piece: Dictionary in pieces: last = maxi(last, int(piece.step))
		var next := clampi(1 + roundi(clampf(fraction, 0.0, 1.0) * (last - 1)), 1, last)
		if next <= stage: return
		stage = next
		queue_redraw()
		if immediate and DisplayServer.get_name() != "headless": RenderingServer.force_draw(false)

	func build(source: ELProfile) -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var offset := Vector2.ZERO
		for row: Dictionary in source.table("Controls").values():
			if row.get("Name") == "ProgressBar":
				offset = Vector2(float(row.get("ShiftX", 0)), float(row.get("ShiftY", 0)))
				break
		var textures := {}
		for row: Dictionary in source.table("InterfaceTextures").values():
			if str(row.get("Name", "")).begins_with("PROGRESS_PANEL_"):
				textures[row.Name] = source.texture("Interface/" + str(row.Path).replace("\\", "/"))
		for row: Dictionary in source.table("CutParts").values():
			if row.get("Ctrl") != "ProgressBar" or textures.get(row.Txt) == null: continue
			var raw: Variant = row.get("Msk", [])
			var masks: Array = raw if raw is Array else [raw]
			var step := 0
			for mask: String in masks:
				if mask.begins_with("Type"): step = int(mask.substr(4))
				elif mask == "Phase1": step = 9
			var cut := Rect2(row.TxtL, row.TxtT, row.TxtW, row.TxtH)
			var bounds := Rect2(offset + Vector2(row.ScrL, row.ScrT), Vector2(row.get("ScrW", row.TxtW), row.get("ScrH", row.TxtH)))
			pieces.append({"step": step, "texture": textures[row.Txt], "cut": cut, "bounds": bounds})
		pieces.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.step < b.step)
		if not pieces.is_empty(): return
		var caption := Label.new()
		caption.text = "Loading…"
		caption.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		add_child(caption)

	func _draw() -> void:
		var factor := minf(size.x / DESIGN.x, size.y / DESIGN.y)
		var offset := (size - DESIGN * factor) * 0.5
		var shown := _composed()
		if not shown.is_empty():
			var area: Rect2 = shown.area
			draw_texture_rect(shown.texture, Rect2(offset + area.position * factor, area.size * factor), false)
			return
		for piece: Dictionary in pieces:
			if int(piece.step) > stage: break
			var bounds: Rect2 = piece.bounds
			draw_texture_rect_region(piece.texture, Rect2(offset + bounds.position * factor, bounds.size * factor), piece.cut)

	## The panel's pieces up to `stage` in one picture whose black surround
	## (the art is made for a black screen) fades out a few pixels from the
	## ornament, so the menu picture behind shows around it; the dark bands
	## between its rails stay.
	## Kept across loading screens (by stage and the pieces' textures): the
	## fade is worked out pixel by pixel, a noticeable part of every load.
	static var _cache := {}
	func _composed() -> Dictionary:
		var key := str(stage)
		for piece: Dictionary in pieces:
			if int(piece.step) > stage: break
			key += "/%d" % piece.texture.get_instance_id()
		if _cache.has(key): return _cache[key]
		var area := Rect2()
		for piece: Dictionary in pieces:
			area = piece.bounds if area.size == Vector2.ZERO else area.merge(piece.bounds)
		var result := {}
		if area.size.x >= 1 and area.size.y >= 1:
			# Room around the art for the fade.
			area = Rect2(area.position.floor(), area.end.ceil() - area.position.floor()).grow(12)
			var picture := Image.create_empty(int(area.size.x), int(area.size.y), false, Image.FORMAT_RGBA8)
			picture.fill(Color.BLACK)
			for piece: Dictionary in pieces:
				if int(piece.step) > stage: break
				var source := ELTexture.readable(ELIconUpscale.image_of(piece.texture))
				if source == null: continue
				var part := source.get_region(Rect2i(piece.cut))
				var bounds: Rect2 = piece.bounds
				if Vector2i(bounds.size) != part.get_size() and bounds.size.x >= 1 and bounds.size.y >= 1: part.resize(int(bounds.size.x), int(bounds.size.y))
				picture.blend_rect(part, Rect2i(Vector2i.ZERO, part.get_size()), Vector2i(bounds.position - area.position))
			_fade_surround(picture)
			result = {"texture": ImageTexture.create_from_image(picture), "area": area}
		# Both editions' stages fit; replaced textures start a fresh set.
		if _cache.size() > 64: _cache.clear()
		_cache[key] = result
		return result

	## Opaque where the art is lit or near it, fading to clear over a few
	## pixels (worked on CELL px cells REACH cells round, then smoothed up).
	static func _fade_surround(picture: Image) -> void:
		const DARK := 28
		const CELL := 4
		const REACH := 2
		var width := picture.get_width()
		var height := picture.get_height()
		var data := picture.get_data()
		var columns := ceili(width / float(CELL))
		var rows := ceili(height / float(CELL))
		var lit := PackedByteArray()
		lit.resize(width * height)
		var cover := PackedFloat32Array()
		cover.resize(columns * rows)
		for y in height:
			for x in width:
				var at := (y * width + x) * 4
				if maxi(data[at], maxi(data[at + 1], data[at + 2])) > DARK:
					lit[y * width + x] = 1
					cover[(y / CELL) * columns + x / CELL] = 1.0
		var near := PackedFloat32Array()
		near.resize(columns * rows)
		for row in rows:
			for column in columns:
				var most := 0.0
				for dy in range(-REACH, REACH + 1):
					for dx in range(-REACH, REACH + 1):
						var x := column + dx
						var y := row + dy
						if x >= 0 and y >= 0 and x < columns and y < rows: most = maxf(most, cover[y * columns + x] * clampf(REACH + 0.5 - Vector2(dx, dy).length(), 0.0, 1.0))
				near[row * columns + column] = most
		var grid := PackedByteArray()
		grid.resize(columns * rows)
		for index in near.size(): grid[index] = int(clampf(near[index], 0.0, 1.0) * 255.0)
		var fade := Image.create_from_data(columns, rows, false, Image.FORMAT_L8, grid)
		fade.resize(width, height, Image.INTERPOLATE_BILINEAR)
		var alpha := fade.get_data()
		for index in width * height:
			data[index * 4 + 3] = 255 if lit[index] else alpha[index]
		picture.set_data(width, height, false, Image.FORMAT_RGBA8, data)

## True while a campaign battle is on screen.
func director_battle_open() -> bool:
	return _campaign_battle() != null and stage != null and stage.visible

func _campaign_battle() -> ELDuel:
	return campaign_view.director.encounter.battle if campaign_view != null and campaign_view.director != null and campaign_view.director.encounter != null else null

const BATTLE_START_STILL_HELP := "First game: Begin opens the battle at once, without the original's short count in which the camera moves in on both sides and the map darkens, and without the map brightening again after the battle. Off: as in the original."
const SECOND_BALANCE_HELP :="First game: every spell and creature the second game also has is played as in Etherlords II (update 1.03): its cost, power, toughness, abilities, description and rules, so both games share one balance, and the battle rules outside the cards follow Etherlords II too. Heroes, artifacts, runes and global spells stay as they are; puzzles keep the original balance and rules. Needs Etherlords II installed. Takes effect from the next battle; online, both players need the same choice."

## Whether the first game's card balance must stay as it is for now: during
## a battle in progress, which keeps the balance it began with, and an online
## duel, whose players agreed on theirs.
func _second_balance_locked() -> bool:
	if network_duel != null or strategic_session != null or _campaign_battle() != null or _in_puzzle(): return true
	return duel != null and duel.profile != null and duel.profile.id == "el1" and duel.phase != ELDuel.Phase.FINISHED and not (front_menu != null and front_menu.is_visible_in_tree())

## Puts the first game on the second game's card balance or back on its own
## (ELSecondBalance): as Options chooses, or as `battle` began, or with
## `plain` its own (puzzles).
func _use_second_balance(battle: ELDuel = null, plain := false) -> void:
	if not profiles.has("el1"): return
	var wanted := bool(settings.values.get("second_balance", false)) and not plain
	if battle != null: wanted = bool(battle.setup.get("second_balance", false))
	ELSecondBalance.apply(profiles.el1, profiles.get("el2"), wanted)

## The game being played on the map, whose own computer players' strength
## Options changes (ELAIChoice); null outside one and in a network game.
func _ai_game() -> ELAdventureSession:
	if campaign_view == null or strategic_session != null or campaign_view.state == null: return null
	return campaign_view.state if not ELAIChoice.of(campaign_view.state).is_empty() else null

## The duel opponent's level: the game's in its battles, else the Options choice.
func _duel_ai_level() -> int:
	# All Arena opponents use the strongest available engine, independent of
	# the user's campaign/practice difficulty preference.
	if _arena_battle != null and duel == _arena_battle: return 2
	var game := _ai_game()
	return ELAIChoice.duel_level(game if game != null and duel != null and duel == _campaign_battle() else null, settings)

func _battle_player_side(battle: ELDuel) -> int:
	if battle != null and battle == _campaign_battle(): return campaign_view.director.encounter.player_side()
	return 0

func _begin_encounter(_hero: int, _opponent: int, fresh := true) -> void:
	var battle := _campaign_battle()
	if battle == null: return
	if strategic_session != null and strategic_session.observes_battle():
		strategic_session.view_opened()
		campaign_view._refresh_hero_info()
		return
	campaign_view.set_suspended(true)
	demo = false
	menu.hide()
	mode_select.select(0)
	mode_select.disabled = true
	profile_select.disabled = true
	# A map battle, new or loaded from a save, draws afresh from here (an
	# online map keeps the shared random state).
	if strategic_session == null: battle.reseed()
	_encounter_start = {}
	if fresh and strategic_session == null and not campaign_view.state.tutorial:
		var codec := ELAdventureSave.new()
		_encounter_start = codec.encode(campaign_view.director, campaign_view.camera_state()).duplicate(true)
	# The last step's White Lord battles restart together (#410): a restart in
	# the second one goes back to the start of the first, as in the original.
	if strategic_session == null and ELFirstScenario.white_lord_battle(campaign_view.state, _hero, _opponent):
		# Copies: the map's return clears the battle's own checkpoint.
		if int(campaign_view.director.strategy.get("index", 0)) <= 1:
			if not _encounter_start.is_empty(): _white_lord_start = _encounter_start.duplicate(true)
		elif not _white_lord_start.is_empty(): _encounter_start = _white_lord_start.duplicate(true)
	else: _white_lord_start = {}
	if battle is ELAllodsDuel and allods == null:
		# The choices of island spells (visions, modes, graveyards) live there.
		allods = ELAllodsSession.new()
		add_child(allods)
	_start(battle.profile.id, battle.setup, battle)
	ui.show()
	_show_map_affects()
	_first_tutorial_battle()
	set_process(true)
	set_process_unhandled_input(true)
	if _strategic_battle(): strategic_session.view_opened()
	_notice("Defeat %s to continue. F5 saves both the battle and campaign." % _side_name(1 - _battle_player_side(battle)) if helper_overlay() else "")
	if not battle.load_note.is_empty(): _notice(battle.load_note)

## Second game: the map hero's affect icons stay at the top right over its
## battles, as on the map (ELAffectStrip).
func _show_map_affects() -> void:
	if campaign_view == null or campaign_view.state.map.profile.id != "el2":
		affect_strip.clear()
		return
	if affect_strip.profile != campaign_view.state.map.profile: affect_strip.setup(campaign_view.state.map.profile)
	affect_strip.show_hero(campaign_view.state, campaign_view.state.main_hero)

func _return_from_encounter() -> void:
	if _campaign_battle() == null or (duel.phase != ELDuel.Phase.FINISHED and campaign_view.state.outcome.is_empty()): return
	# A battle that faded to black hands the black to the map, which fades in.
	# The curtain is up before the results are applied, so the reports they
	# queue (experience, trophies) wait for the map to be uncovered.
	if _battle_fade != null and not _strategic_battle(): campaign_view.fade_in_after_battle()
	if _strategic_battle():
		if not ending_over() or not strategic_session.finish_battle(): return
	elif not campaign_view.director.finish_encounter():
		_notice(campaign_view.director.error)
		return
	_encounter_start.clear()
	_clear_battle_fade()
	# The map's next battles take the balance chosen in Options again.
	if strategic_session == null: _use_second_balance()
	menu.hide()
	_park_battle()
	ui.hide()
	affect_strip.clear()
	mode_select.disabled = false
	profile_select.disabled = false
	set_process(false)
	set_process_unhandled_input(false)
	campaign_view.set_suspended(false)
	ELCrashReport.where("map %s (after a battle)" % campaign_view.state.map.profile.id)

func _surrender_encounter() -> void:
	if _campaign_battle() == null:
		_notice("There is no active campaign battle.")
		return
	if _strategic_battle():
		if not strategic_session.relay.surrender(): _notice("You can concede when it is your action.")
		return
	if duel.phase != ELDuel.Phase.FINISHED:
		duel.heroes[_battle_player_side(duel)].health = 0
		duel._check_winner()
		# The surrendering hero falls first: the ending (death clip, the
		# winner's clip) returns to the map when it is over, as after a
		# battle lost by blows (player report #139).
		if models.has(_battle_player_side(duel)):
			_refresh()
			return
	_close_campaign_battle()

## `newest` (the front menu's Load) also considers the second game's
## between-chapter autosave and opens whichever save is more recent.
## `manual` is a campaign or single-mission save; empty means the campaign
## save of `edition` (each edition keeps its own).
func _resume_campaign(newest := false, manual := "", edition := "") -> void:
	if strategic_session != null: return
	if edition.is_empty(): edition = front_menu.edition if front_menu != null and not front_menu.edition.is_empty() else (profile.id if profile != null else "el1")
	if manual.is_empty(): manual = ELSingleScenario.campaign_file(edition)
	var automatic := ELSecondCampaign.newest_autosave(profiles)
	if newest and edition == "el2" and profiles.has("el2") and not automatic.is_empty() and (not FileAccess.file_exists(manual) or FileAccess.get_modified_time(automatic) >= FileAccess.get_modified_time(manual)):
		var progress := ELSecondCampaign.read(automatic)
		if not progress.is_empty():
			_show_campaign_map(progress)
			return
	var codec := ELAdventureSave.new()
	var restored := _read_chapter(codec, codec.read_document(manual))
	if restored.is_empty():
		ELCrashReport.trace("load refused: " + codec.error)
		# Loading from the menus, which hid themselves: a refused save brings
		# them back with the reason instead of leaving the player on the duel
		# behind them (#73).
		if campaign_view == null and front_menu != null and front_layer != null and not front_layer.visible and front_menu.duel_ui != null:
			_show_front_menu_layer()
			front_menu.duel_ui.show_message(codec.error)
			return
		_release_menu_music()
		if campaign_view != null: campaign_view.notice.text = codec.error
		else: _notice(codec.error)
		return
	restored.state.reroll_pending_skill_offers()
	_begin_campaign(restored.state.map.profile.id, {"file_name": restored.state.map.id, "script": restored.state.script_name}, restored.state.difficulty, restored)

## Decodes an adventure save with the games it was played on, or says which
## one is missing.
func _read_chapter(codec: ELAdventureSave, document: Variant) -> Dictionary:
	if document is Dictionary:
		var objects: Variant = document.get("objects")
		var refusal := ELAllodsCampaignProfile.refusal(profiles, document.get("scenario"), objects if objects is Array else [])
		if not refusal.is_empty():
			codec.error = refusal
			return {}
		return codec.decode(document, _chapter_profiles(document.get("scenario")))
	return codec.decode(document, profiles) if codec.error.is_empty() else {}

## A row of a save list (ELSaveSlots): an adventure save, or the second game's
## between-chapter campaign autosave, which opens the next chapter's map.
func _load_slot(row: Dictionary) -> void:
	if row.get("kind") == ELSaveSlots.KIND_STRATEGIC:
		_stage_strategic_save(row)
		return
	if strategic_session != null: return
	ELCrashReport.trace("load %s" % String(row.get("path", "?")).get_file())
	if row.get("type") == ELSaveSlots.PROGRESS:
		var progress := ELSecondCampaign.read(str(row.path))
		if not progress.is_empty():
			_show_campaign_map(progress)
			return
		ELCrashReport.trace("load refused: the campaign autosave could not be read")
		# As for a refused map save (#73): the hidden menus come back with the
		# reason instead of leaving the player on the duel behind them.
		if campaign_view == null and front_menu != null and front_layer != null and not front_layer.visible and front_menu.duel_ui != null:
			_show_front_menu_layer()
			front_menu.duel_ui.show_message(_t("The campaign autosave could not be read."))
			return
		if campaign_view != null: campaign_view.notice.text = "The campaign autosave could not be read."
		else: _notice("The campaign autosave could not be read.")
		return
	_resume_campaign(false, str(row.path), str(row.get("edition", "")))

## Second game: leave the finished chapter for the next chapter's global map.
## Without the original front end, the chapter starts directly.
func _show_campaign_map(progress: Dictionary) -> void:
	var refusal := ELAllodsCampaignProfile.refusal(profiles, progress, ELAllodsCampaignProfile.carried_heroes(progress))
	if not refusal.is_empty() and campaign_view != null:
		campaign_view.notice.text = refusal
		return
	if campaign_view != null: _leave_campaign()
	if not refusal.is_empty():
		if front_menu != null or _show_front_menu():
			_show_front_menu_layer()
			front_menu.duel_ui.show_message(refusal)
		else: _notice(refusal)
		return
	if (front_menu != null or _show_front_menu()) and front_menu.show_campaign_map(progress):
		_show_front_menu_layer()
		return
	var row := ELSecondCampaign.chapter(_chapter_profiles(progress)["el2"], progress) if profiles.has("el2") else {}
	if not row.is_empty(): _begin_campaign("el2", row, int(progress.difficulty))

## First game: the next chapter goes through the campaign info screen (its
## description, movie and voiced briefing) as after every chapter result in
## the original. Without the front end, the chapter starts directly.
func _show_chapter_info(next: Dictionary, difficulty: int) -> void:
	if campaign_view != null: _leave_campaign()
	if front_menu != null or _show_front_menu():
		if front_menu.edition != "el1": front_menu.use_edition("el1")
	if front_menu != null and front_menu.edition == "el1" and front_menu.show_chapter_info(next, difficulty):
		_show_front_menu_layer()
		return
	_begin_campaign("el1", next, difficulty)

func _show_front_menu_layer() -> void:
	menu.hide()
	if setup_panel != null: setup_panel.hide()
	_close_campaign_setup()
	front_layer.show()
	front_menu.show()
	ELCrashReport.where("menu")

func _leave_campaign() -> void:
	_close_campaign_setup()
	if affect_strip != null: affect_strip.clear()
	if strategic_session != null and strategic_session.link.live and not strategic_session.link.is_host:
		if strategic_session._leaving: return
		campaign_view.paused = true
		await strategic_session.leave_guest()
	_close_strategic_session()
	remove_child(campaign_view)
	campaign_view.queue_free()
	campaign_view = null
	# The map's last encounter is over; the front end follows with no battle
	# behind it. Without the front end the duel setup needs one.
	if front_menu != null: _drop_battle()
	if stage != null:
		stage.show()
		stage.process_mode = Node.PROCESS_MODE_INHERIT
		camera.current = true
		for player: Node in battle_audio.get_children():
			if player is AudioStreamPlayer or player is AudioStreamPlayer3D: player.stream_paused = false
		battle_audio.paused = false
	ui.show()
	set_process(true)
	set_process_unhandled_input(true)
	_refresh()
	if front_menu != null and not _show_front_menu(): _open_setup()

func _save_duel() -> void:
	if _arena_battle != null:
		_save_arena_battle(_arena_battle.get_instance_id())
		if _arena_save_error.is_empty(): _notice("Arena saved. Resume it from Draft Arena on the main menu.")
		return
	if strategic_session != null:
		_notice("Network matches cannot be saved here.")
		return
	if _expedition_battle != null:
		_notice("The expedition saves itself at every room and during battles.")
		return
	if network_duel != null:
		_notice("Network duels cannot be saved.")
		return
	if duel == null: return
	ELCrashReport.trace("battle save")
	menu.hide()
	if _campaign_battle() != null:
		var view := campaign_view.camera_state()
		view.battle = {"camera": [camera_yaw, camera_pitch, camera_distance]}
		# The original saves only on the map; the remake also keeps the battle,
		# in the quick-save slot.
		var failed := ELSaveSlots.write(ELSaveSlots.quick_name(campaign_view.state.map.profile), campaign_view.director, view)
		_notice("Campaign and battle saved. Press F9 to resume." if failed.is_empty() else failed)
		return
	if combat_tutorial != null:
		_notice("The combat tutorial cannot be saved.")
		return
	if _in_puzzle():
		_notice("A puzzle cannot be saved.")
		return
	var session := {"mode": mode_select.selected, "camera": [camera_yaw, camera_pitch, camera_distance]}
	if duel is ELAllodsDuel and duel_match == null:
		var saved := duel.save_file(ELAllodsProfile.save_path(profile.id), session)
		_notice(ELAllodsText.say("Allods duel saved. Press F9 to resume.", duel.catalogue().russian) if saved else duel.error)
		_refresh()
		return
	if duel_match != null: session.duel_match = duel_match.snapshot()
	# Each edition has its own quick save; an older shared one first goes to
	# the edition it holds, so it is not overwritten by the other game's duel.
	ELMatchSave.migrate_quick_save()
	_notice("Duel saved. Press F9 to resume." if duel.save_file(ELMatchSave.quick_save_path(duel.profile.id), session) else duel.error)
	_refresh()

## The open quick-load question (a second F9 answers it).
var _quick_load_box: Control

## F9 in a battle asks T_MB_LOAD_GAME first, as F8 / F9 do on the map
## (ELAdventureView.ask_quick_load), so a stray key no longer throws the
## battle away (player report #442): OK loads the quick save, Cancel or Esc
## keeps playing. A refused load or a missing quick save says so without the
## question; without the original question box the load runs at once.
func _ask_load_duel() -> void:
	if _arena_battle != null or strategic_session != null or _expedition_battle != null or network_duel != null:
		_load_duel()
		return
	var path := ""
	if _campaign_battle() != null:
		path = ELSaveSlots.quick_load_path(campaign_view.state)
	elif duel is ELAllodsDuel and duel_match == null:
		path = ELAllodsProfile.save_path(profile.id)
	else:
		ELMatchSave.migrate_quick_save()
		path = ELMatchSave.quick_save_path(duel.profile.id if duel != null and duel.profile != null else (profile.id if profile != null else launch_profile))
	if path.is_empty() or not FileAccess.file_exists(path) or profile == null or not ELFrontMenu.supports(profile):
		_load_duel()
		return
	_ask_battle("T_MB_LOAD_GAME", _load_duel)
	if options_host == null:
		_load_duel()
		return
	_quick_load_box = options_host.duel_ui.message

## Keys reaching the battle's original screens: a second F9 confirms the
## quick-load question, as the original's T_MB_LOAD_GAME box does on the map;
## the console keeps its own key.
func _battle_host_keys(event: InputEventKey) -> bool:
	if (event.pressed and not event.echo and _quick_load_box != null and options_host != null and options_host.duel_ui != null
			and options_host.duel_ui.message_open() and options_host.duel_ui.message == _quick_load_box
			and ELSettings.hotkey_action(settings, profile.id, "Battle", event) == "battle_load"):
		var ok: BaseButton = options_host.buttons.get("MBOK")
		if ok != null and is_instance_valid(ok):
			_quick_load_box = null
			get_viewport().set_input_as_handled()
			ok.pressed.emit()
			return true
	return game_console.reserves_key(event)

## Loads the quick save of `wanted`, or of the edition being played.
func _load_duel(wanted := "") -> void:
	if _arena_battle != null:
		_notice("Resume the Arena run from Draft Arena on the main menu.")
		return
	if strategic_session != null:
		_notice("Leave the network match before loading.")
		return
	if _expedition_battle != null:
		_notice("Resume the expedition from the main menu.")
		return
	if network_duel != null:
		_notice("Leave the network duel before loading a save.")
		return
	menu.hide()
	ELCrashReport.trace("battle load")
	if duel is ELAllodsDuel and allods and duel_match == null and _campaign_battle() == null and wanted.is_empty():
		allods.load_game()
		return
	if _campaign_battle() != null:
		_resume_campaign(false, ELSaveSlots.quick_load_path(campaign_view.state), campaign_view.state.map.profile.id)
		return
	if wanted.is_empty(): wanted = duel.profile.id if duel != null and duel.profile != null else (profile.id if profile != null else launch_profile)
	ELMatchSave.migrate_quick_save()
	var path := ELMatchSave.quick_save_path(wanted)
	var document: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if not path.is_empty() and FileAccess.file_exists(path) else null
	if document is not Dictionary:
		_notice("No readable duel save was found.")
		return
	if document.get("state") is not Dictionary:
		_notice("The duel save is incomplete.")
		return
	var edition := String(document.get("state", {}).get("profile", ""))
	if not profiles.has(edition):
		_notice("Import the original game edition used by this save.")
		return
	var source: ELProfile = profiles[edition]
	var setup: Variant = document.state.get("setup")
	var players: Variant = setup.get("players") if setup is Dictionary else null
	if players is Array and players.any(func(player: Variant) -> bool: return player is Dictionary and player.get("faction") == ELAllodsProfile.COLOR):
		# The Allods tables follow the card balance the battle began with.
		if edition == "el1": ELSecondBalance.apply(profiles.el1, profiles.get("el2"), bool(setup.get("second_balance", false)))
		source = ELAllodsProfile.for_players(source, players)
		if source == null:
			_notice(ELAllodsText.say(NEEDS_ISLANDS, ELRemakeText.language(profiles[edition]) == "ru"))
			return
		await _allods_pictures(edition)
	var restored: ELDuel = ELAllodsDuel.new() if source is ELAllodsProfile else ELDuel.new()
	if not restored.restore(source, document):
		_notice(restored.error)
		return
	var session := ELMatchSave.session(document.get("session"))
	mode_select.select(session.mode)
	demo = false
	# A Duel mode match saved mid-round continues with its tallies.
	var saved_match: Variant = document.get("session", {}).get("duel_match") if document.get("session") is Dictionary else null
	var restored_match: ELDuelMatch = null
	if saved_match is Dictionary:
		restored_match = ELDuelMatch.new()
		if not restored_match.restore(source, saved_match) or restored_match.finished(): restored_match = null
	_match_starting = restored_match != null
	# A loaded battle draws afresh, save a Duel mode match, whose recording
	# replays its rounds from their seeds.
	if restored_match == null: restored.reseed()
	_start(edition, restored.setup, restored)
	_restore_orbit(session.camera)
	_match_starting = false
	duel_match = restored_match
	# The original opens the report only when a match starts, not on a load.
	_drop_duel_report()
	# Hot seat: a load always hands the screen over again (the box first).
	hot_side = -1
	hot_pending = false
	hot_views = [[], []]
	_refresh()
	# A round that had already ended was recorded before the save.
	match_round_recorded = restored.phase == ELDuel.Phase.FINISHED
	match_clock = 0.0
	match_result_shown = false
	_notice(restored.load_note if not restored.load_note.is_empty() else "Saved duel restored.")

func _refresh_inspector() -> void:
	_fill_strip()
	if inspector == null: return
	for child in inspector_rows.get_children():
		inspector_rows.remove_child(child)
		child.queue_free()
	var entity := duel.entity(selected_creature)
	# Remake readout: every command it offers is also on the strip, rails or field.
	inspector.visible = not entity.is_empty() and not _overlay_open() and helper_overlay()
	# A hidden readout is not built: with dozens of enchantments its rows
	# cost more than the rest of the refresh.
	if entity.is_empty() or not inspector.visible: return
	var title := _side_name(selected_creature) if selected_creature < 2 else duel.card_name(_worn_version(entity))
	inspector_rows.add_child(_label(title, 18, ACCENT))
	if selected_creature < 2 and entity.get("spec", "NONE") != "NONE":
		var row: Dictionary = profile.table("HeroesSpecs").get(entity.spec, {})
		var spec_line := _label("Specialization: %s\n%s" % [_spec_name(entity.spec), profile.text(str(row.get("Desc", "")))], 13)
		spec_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		spec_line.custom_minimum_size.x = 290
		spec_line.set_meta("spec", entity.spec)
		inspector_rows.add_child(spec_line)
	if selected_creature >= 2:
		var flags: Array[String] = []
		for flag: String in entity.flags: flags.append(_t(ELCatalog.flag_name(flag)))
		var shown := _shown_creature_stats(selected_creature, entity)
		var stats := "%d / %d · %s" % [int(shown.power), int(shown.toughness) - shown_damage(selected_creature), ", ".join(flags)]
		var damage_facts := _creature_damage_facts(int(shown.toughness), shown_damage(selected_creature))
		if not damage_facts.is_empty(): stats += "\n" + damage_facts
		var piece := _puzzle_piece_reference(selected_creature)
		if not piece.is_empty(): stats += "\n" + piece
		if shown_plane(selected_creature): stats += "\nPale aspect: common magic cannot affect it; it cannot attack or block."
		var line := _label(stats, 13)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.custom_minimum_size.x = 290
		inspector_rows.add_child(line)
		if duel.can_attack(selected_creature):
			var compulsory := duel.has_flag(selected_creature, "Berserk") and duel.attacks.has(selected_creature)
			var attack_price := duel.attack_cost(selected_creature)
			var attack_text := "Attack" + (" · %d ether" % attack_price if attack_price > 0 else "")
			var command := _button("Must attack" if compulsory else ("Recall" if duel.attacks.has(selected_creature) else attack_text), func():
				if _human_turn() and not duel.toggle_attack(selected_creature): _hint(duel.error))
			command.set_meta("attack", selected_creature)
			command.tooltip_text = "Ether is paid when the creature is sent to attack. Recalling it does not refund the cost." if attack_price > 0 else ""
			command.disabled = not _human_turn() or compulsory
			inspector_rows.add_child(command)
		for ability: Dictionary in duel.abilities(selected_creature):
			var price := " · %d ether" % ability.cost if ability.cost >= 0 else " · X ether"
			if ability.has("health_cost"): price += " + %d health" % ability.health_cost
			var button := _button("%s%s" % [_t(str(ability.name)), _t(price)], _select_ability.bind(selected_creature, ability))
			button.set_meta("ability", ability.key)
			button.disabled = not _human_turn() or not duel.can_use_ability(selected_creature, ability.key)
			inspector_rows.add_child(button)
		for effect: Dictionary in entity.get("temporary", []):
			if effect.kind == "illusion": inspector_rows.add_child(_label("Shadows: until the opponent's turn ends", 12, ACCENT))
	else:
		# While a graveyard entry or enchantment is being chosen here, the hero's
		# commands are hidden so the choices stay in view on compact screens.
		var choosing: bool = (inspect_graveyard and (not ability_selection.is_empty() or selection >= 0)) or ability_selection.get("target") == "enchantment"
		var listed: Array[Dictionary] = [] if choosing else duel.abilities(selected_creature)
		for ability: Dictionary in listed:
			var text := "%s · %d ether" % [ability.name, ability.cost]
			if ability.effect == "artifact": text = "%s · artifact · %d charges" % [ability.name, ability.charges]
			var button := _button(text, _select_ability.bind(selected_creature, ability))
			button.set_meta("ability", ability.key)
			var reference := _puzzle_enchantment_reference(int(ability.get("enchantment", -1)))
			if not reference.is_empty():
				button.text += "\n" + reference
				button.tooltip_text = reference
			button.disabled = not _human_turn() or not duel.can_use_ability(selected_creature, ability.key, listed)
			if ability.effect == "artifact":
				var reason := duel.artifact_error(selected_creature, int(ability.artifact))
				button.tooltip_text = duel.profile.text(String(duel.profile.table("CombatSpells")[ability.card].get("ToolTip", ""))) + ("\n" + reason if not reason.is_empty() else "")
			inspector_rows.add_child(button)
		inspector_rows.add_child(_button("Enchantments" if inspect_graveyard else "Graveyard (%d)" % entity.grave.size(), func():
			inspect_graveyard = not inspect_graveyard
			_refresh_inspector()))
	var list_scroll := ScrollContainer.new()
	list_scroll.custom_minimum_size = Vector2(290, 90)
	inspector_rows.add_child(list_scroll)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_scroll.add_child(rows)
	if inspect_graveyard and selected_creature < 2:
		for index in range(entity.grave.size() - 1, -1, -1):
			var card: String = entity.grave[index]
			var choice := _grave_choice(index)
			var row: Control = _label(duel.card_name(card), 14) if choice.is_empty() else _button(duel.card_name(card), choice.action)
			if not choice.is_empty():
				row.set_meta("grave_index", index)
				(row as Button).disabled = not choice.enabled
			row.tooltip_text = _grave_tooltip(card)
			rows.add_child(row)
	else:
		for enchantment: Dictionary in _shown_enchantments(selected_creature):
			var row := _button(duel.card_name(_worn_version(enchantment)), _remove_selected_enchantment.bind(selected_creature, int(enchantment.id)))
			row.set_meta("enchantment", enchantment.id)
			var reference := _puzzle_enchantment_reference(int(enchantment.id))
			if not reference.is_empty(): row.text += "\n" + reference
			if enchantment.card == "STSI":
				var next_turn := duel.turn_serial + (2 if enchantment.owner == duel.attacker else 1)
				row.text += "\nNext upkeep: %d ether" % duel.stasis_upkeep(enchantment, next_turn)
			row.tooltip_text = _enchantment_tip(enchantment.card) if not _mark_text(enchantment.card).is_empty() else _worn_text(enchantment)
			if not reference.is_empty(): row.tooltip_text = reference + "\n" + row.tooltip_text
			row.disabled = not _removal_allowed(enchantment)
			row.add_theme_color_override("font_disabled_color", INK)
			rows.add_child(row)
		for line: String in _death_lines(selected_creature): rows.add_child(_label(line, 14))

## What a click on graveyard entry `index` of the selected hero does while a
## spell or ability waits for one: {action, enabled}, or {} when nothing does.
func _grave_choice(index: int) -> Dictionary:
	var held: String = duel.heroes[duel.active_side()].hand[selection] if selection >= 0 and selection < duel.heroes[duel.active_side()].hand.size() else ""
	var revival: bool = not held.is_empty() and ELCatalog.rule(profile, held).get("effect") == "pale_revival"
	if selection >= 0 and exchange_target >= 2 and (selected_creature == duel.active_side() or revival):
		return {"action": _select_grave_creature.bind(index), "enabled": _human_turn() and duel.valid_grave_targets(held).has(selected_creature * ELDuel.GRAVE_SIDE + index if revival else index)}
	if ability_selection.get("target") == "grave":
		return {"action": _select_grave_entry.bind(index), "enabled": _human_turn() and duel.grave_ability_targets(ability_selection.source, ability_selection.key, selected_creature).has(index)}
	if ability_selection.is_empty() and not held.is_empty() and ELCatalog.rule(profile, held).get("effect") in ["reanimate", "repair"]:
		return {"action": _reanimate.bind(index), "enabled": _human_turn() and duel.valid_grave_targets(held, selected_creature).has(index)}
	return {}

## Whether the pending spell or ability may take this enchantment of the
## selected character.
func _removal_allowed(enchantment: Dictionary, subject := selected_creature) -> bool:
	if not _human_turn(): return false
	var choice := int(enchantment.id)
	var holder := _enchantment_holder(subject, choice)
	if not ability_selection.is_empty():
		return ability_selection.target == "enchantment" and duel.ability_accepts_enchantment(ability_selection.source, ability_selection.key, holder, choice)
	var side := duel.active_side()
	if selection < 0 or selection >= duel.heroes[side].hand.size(): return false
	var card: String = duel.heroes[side].hand[selection]
	var rule := ELCatalog.rule(profile, card)
	if rule.get("effect") == "trade":
		if exchange_target < 2: return false
		holder = exchange_target
	elif rule.get("effect") != "dispel": return false
	return duel._legal_cast_option(side, card, rule, holder, choice)

## Enchantments whose own ability a creature uses from the strip.
const ENCHANTMENT_ABILITIES := {"ENFL": "wake", "WNPZ": "unparalyze", "IMMB": "awaken", "IE08": "island_bow"}

## The ability an enchantment of the selected character grants, or {}.
## `listed` is the character's duel.abilities when the caller already has
## them (one list for a whole strip, not one per enchantment).
func _enchantment_ability(enchantment: Dictionary, subject := -2, listed: Variant = null) -> Dictionary:
	if subject == -2: subject = selected_creature
	for ability: Dictionary in (listed if listed is Array else duel.abilities(subject)):
		if subject < 2 and int(ability.get("enchantment", -1)) == int(enchantment.id): return ability
		if subject >= 2 and ability.key == ENCHANTMENT_ABILITIES.get(enchantment.card, ""): return ability
	return {}

## A character's enchantments in strip order. Both originals list them in
## cast order for every character; the remake (players' suggestions) sorts
## only the characters of the side at this screen: enchantments whose ability
## can still be used this round first, then the harmful ones (cast by the
## other side: poisons, curses), then the rest, and abilities already used
## this round at the right end. The other side's characters keep cast order,
## so the strip does not tell which of their abilities were used. Within each
## group the oldest stays first.
##
## Enchantments keep their places while a creature changes hands (player
## report #353). A creature is sorted for, and an enchantment counts as
## harmful against, the side it came into play for, not its current master,
## and every control enchantment, whoever cast it, stands with the harmful
## ones in the order cast, so a new one joins at the end of them instead of
## pushing in before the other hero's. Only the current master's screen
## moves the abilities used this round to the right end.
func _strip_enchantments(subject: int) -> Array[Dictionary]:
	var entity := _inspected_entity(subject) if subject >= 0 else {}
	var result: Array[Dictionary] = []
	if entity.is_empty(): return result
	var holder := subject if subject < 2 else (duel.origin(subject) if duel.creatures.has(subject) else int(entity.get("origin", entity.get("owner", -1))))
	var master := subject if subject < 2 else int(entity.get("owner", -1))
	var ranked: Array = []
	var enchantments := _shown_enchantments(subject)
	var sorted := holder == _displayed_side()
	var listed: Array = duel.abilities(subject) if sorted else []
	for index in enchantments.size():
		var enchantment: Dictionary = enchantments[index]
		var rank := 0
		if sorted:
			var ability := _enchantment_ability(enchantment, subject, listed)
			var harmful: bool = int(enchantment.get("owner", holder)) != holder or enchantment.card in ELCatalog.CONTROL
			if ability.is_empty(): rank = 1 if harmful else 2
			else: rank = 3 if bool(ability.get("used", false)) and master == holder else 0
		ranked.append([rank, index, enchantment])
	ranked.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	for entry: Array in ranked: result.append(entry[2])
	return result

## A selected creature's own abilities, shown on the upper strip after its
## enchantments with the card's AbilityIcon; those an enchantment grants are
## reached through that enchantment's icon instead.
func _strip_abilities() -> Array[Dictionary]:
	var subject := _strip_subject()
	var result: Array[Dictionary] = []
	if subject < 2 or not duel.creatures.has(subject): return result
	for ability: Dictionary in duel.abilities(subject):
		# An enchantment's ability starts from its icon; first-game
		# enfeeblement is no enchantment, so its break ability is listed here.
		var granted_by: String = ENCHANTMENT_ABILITIES.find_key(ability.key) if ENCHANTMENT_ABILITIES.values().has(ability.key) else ""
		if granted_by.is_empty() or duel._enchantment_count(subject, granted_by) == 0: result.append(ability)
		# Stacked first-game enfeeblements each show their own break, as the
		# original lists one ability per enfeeblement.
		if ability.key == "wake":
			var status := int(duel.creatures[subject].get("enfeebled", 0))
			for k in (status if duel._enchantment_count(subject, "ENFL") > 0 else status - 1): result.append(ability)
	return result

## The CombatSpells row whose ability icon and text stand for `ability`.
func _ability_card(ability: Dictionary) -> String:
	return _ability_card_of(_strip_subject(), String(ability.key))

## The card whose icon and text stand for ability `key` of character `subject`.
func _ability_card_of(subject: int, key: String) -> String:
	if key == "island_bolt": return "IC20"
	var ability := {"key": key}
	if subject in [0, 1]:
		# A hero's ability is "<effect>:<enchantment id>": the enchantment's card.
		var enchantment := int(key.get_slice(":", 1)) if key.contains(":") else -1
		for e: Dictionary in duel.heroes[subject].enchantments:
			if int(e.id) == enchantment: return String(e.card)
		return ""
	if ability.key == "dissipate": return "AOUP"
	if ability.key == "courtesy": return "AOLS"
	if ENCHANTMENT_ABILITIES.values().has(ability.key): return String(ENCHANTMENT_ABILITIES.find_key(ability.key))
	if not duel.creatures.has(subject): return ""
	var manifest: Dictionary = ELCatalog.PALE_RACE_ABILITIES.get(duel.race(subject), {})
	if manifest.get("key", "") == ability.key: return String(manifest.text)
	return String(duel.creatures[subject].card)

## The icon of an ability: its AbilityIcon, else its card's icon; null for none.
func _ability_icon(card: String) -> Texture2D:
	if card.is_empty(): return null
	var icon := int(profile.table("CombatSpells").get(card, {}).get("AbilityIcon", 0))
	return profile.icon_at(icon) if icon > 0 else profile.card_icon(card)

## The upper icon strip: the selected character's enchantments, or the
## selected hero's graveyard, oldest first. An entry is offered while the
## pending spell or ability can take it; with nothing pending, an
## enchantment that grants the character's own ability starts that ability.
## Whose list the upper strip shows: the selection, or while the right
## button is held (without turning the camera) the character under the
## pointer; in Graveyard mode only a hero (EL2, EL1).
func _strip_subject() -> int:
	if strip_preview >= 0 and _inspected_entity(strip_preview).size() > 0 and (not inspect_graveyard or strip_preview < 2): return strip_preview
	return selected_creature

## Right button: held still it previews the hovered character's strip
## list; dragged past 6 px it turns the camera (remake convenience, as on
## the adventure map; the original turns the battle camera at the edges).
func _right_button(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		# A right click (no camera drag) drops the spell or ability waiting for
		# its target, as Esc does (player report #81).
		var clicked: bool = not event.pressed and right_down and not orbiting
		right_down = event.pressed
		right_from = event.position
		orbiting = false
		if clicked and _human_turn() and (selection >= 0 or not ability_selection.is_empty()) and not (power_dialog != null and power_dialog.visible):
			selection = -1
			selection_power = 0
			exchange_target = -1
			ability_selection.clear()
			_hint("Selection cancelled.")
			_refresh()
		# With nothing waiting for a target, a right click on the arena clears
		# the selected creature or hero (player report #142).
		elif clicked and selected_creature >= 0 and not _overlay_open() and not (power_dialog != null and power_dialog.visible) and not (_hot_seat() and hot_pending):
			selected_creature = -1
			inspect_graveyard = false
			_refresh()
		_set_strip_preview(_strip_preview_at(event.position) if event.pressed else -1)
	elif event is InputEventMouseMotion and right_down:
		# The right button always turns the camera, unless the player asked the
		# automatic camera (its F1-F4 views) to keep the view (setting
		# "camera_drag_lock", player report #117).
		if not orbiting and event.position.distance_to(right_from) > 6.0 and not (_auto_camera_on() and bool(settings.values.get("camera_drag_lock", false))):
			orbiting = true
			_set_strip_preview(-1)
		elif not orbiting:
			_set_strip_preview(_strip_preview_at(event.position))

## The character whose strip a held right button previews: none while the
## pointer is on a figure's icon, whose own tooltip shows instead.
func _strip_preview_at(at: Vector2) -> int:
	return -1 if not _icon_at(at).is_empty() else _character_at(at, true)

func _set_strip_preview(id: int) -> void:
	if id == strip_preview: return
	strip_preview = id
	_fill_strip()

func _fill_strip() -> void:
	var subject := _strip_subject()
	if rail == null or rail.strip == null or duel == null: return
	strip_fill_count += 1
	rail.show_strip(inspect_graveyard)
	var list: Array[Dictionary] = []
	var entity := _inspected_entity(subject) if subject >= 0 else {}
	var shown := -1 if entity.is_empty() or (inspect_graveyard and subject >= 2) or (_hot_seat() and hot_pending) else subject
	# A dying creature's list is read only (#427).
	var departed := subject >= 2 and not duel.creatures.has(subject)
	if shown >= 0 and inspect_graveyard:
		var tips := {}
		for index in entity.grave.size():
			var card: String = entity.grave[index]
			var choice := _grave_choice(index)
			if not tips.has(card): tips[card] = _grave_tooltip(card)
			list.append({"icon": profile.card_icon(card), "tooltip": tips[card],
				"enabled": choice.get("enabled", false), "meta": {"grave_index": index, "card": card}})
	elif shown >= 0:
		var pending := (selection >= 0 or not ability_selection.is_empty()) and not departed
		# A creature's own abilities come first and its enchantments follow on
		# their right, as in the original (player report #103).
		var owned: bool = subject >= 2 and int(entity.get("owner", -1)) == duel.active_side()
		for ability: Dictionary in _strip_abilities():
			var card := _ability_card(ability)
			var tip := _t(String(ability.name))
			var about := profile.text(str(profile.table("CombatSpells").get(card, {}).get("AbilityText", "")))
			if profile.id == "el2" and int(ability.get("cost", -1)) >= 0 and profile.text("T_ENCHANTMENT_COST_TT").count("%") == 2:
				tip = profile.text("T_ENCHANTMENT_COST_TT") % [tip, int(ability.cost)]
			# The second game shows a free ability's text alone, with no name
			# or cost line (player report #90).
			if profile.id == "el2" and int(ability.get("cost", -1)) == 0 and not about.is_empty(): tip = about
			elif not about.is_empty() and about != tip: tip += "\n" + about
			var icon := int(profile.table("CombatSpells").get(card, {}).get("AbilityIcon", 0))
			list.append({"icon": profile.icon_at(icon) if icon > 0 else profile.card_icon(card), "tooltip": tip,
				"enabled": not pending and owned and _human_turn() and duel.can_use_ability(subject, ability.key), "meta": {"ability": ability.key, "card": card}})
		var listed := duel.abilities(subject)
		for enchantment: Dictionary in _strip_enchantments(subject):
			var ability := _enchantment_ability(enchantment, subject, listed)
			var tip := duel.card_name(_worn_version(enchantment))
			if profile.id == "el2" and not ability.is_empty() and int(ability.get("cost", -1)) >= 0 and profile.text("T_ENCHANTMENT_COST_TT").count("%") == 2:
				tip = profile.text("T_ENCHANTMENT_COST_TT") % [tip, int(ability.cost)]
			# A creature's combat mark reads as its own text (#271).
			var mark := _mark_text(enchantment.card)
			if not mark.is_empty(): tip = mark
			var reference := _puzzle_enchantment_reference(int(enchantment.id))
			if not reference.is_empty(): tip += "\n" + reference
			# The card's text too, so a spell on a character can be read.
			var about := _worn_text(enchantment) if mark.is_empty() else ""
			if not about.is_empty() and about != enchantment.card: tip += "\n" + about
			var own: bool = subject == duel.active_side() or (subject >= 2 and int(entity.get("owner", -1)) == duel.active_side())
			var enabled: bool = _removal_allowed(enchantment, subject) if pending else (not ability.is_empty() and own and _human_turn() and duel.can_use_ability(subject, ability.key, listed))
			var rim: Variant = null
			if subject >= 2 and enchantment.card in ELCatalog.CONTROL and not departed:
				rim = ELBattleHistory.OWN_FRAME if int(enchantment.owner) == _history_side() else ELBattleHistory.RIVAL_FRAME
				tip += "\n" + _control_note(subject, enchantment)
			list.append({"icon": _enchantment_icon(enchantment.card), "tooltip": tip, "enabled": enabled, "meta": {"enchantment": int(enchantment.id), "card": enchantment.card, "rim": rim}})
	var signature := "%d:%s:" % [shown, inspect_graveyard]
	for item: Dictionary in list: signature += str(item.meta.get("card", "")) + ","
	rail.strip.set_items(list, signature)
	if hud != null: hud.strip_shown = not list.is_empty()

## A readout panel's slide chosen with its arrows: kept for the next battle.
func _gap_slide_chosen(index: int, key: String) -> void:
	settings.values[key] = index
	if not settings.save_file(): _notice("Could not save preferences.")
	_refresh()

## The readout panels' slides (ELCombatGapPanel): the shown hero's spellbook,
## both graveyards, both heroes' enchantments and the adviser.
func _fill_gap(concealed: bool) -> void:
	if gap_panel == null or duel == null or profile == null: return
	var own := _displayed_side()
	var book: Array = []
	var hero := shown_hero(own)
	if not concealed and hero.get("spell_uses", []).size() == hero.deck.size():
		var left := ELSpellCharges.available(hero)
		var total := 0
		for charges: int in left: total += maxi(0, charges)
		for slot in hero.deck.size():
			var card: String = hero.deck[slot]
			var uses := int(hero.spell_uses[slot])
			var tip := card_tooltip(card)
			# Research rules: this slot still has its free cast, shown as the
			# mark beside the runes and not counted among them.
			var free: Array = duel.heroes[own].get("free_casts", [])
			var marked: bool = slot < free.size() and free[slot] == true and uses > 0
			if uses >= 0: tip += "\n" + ELRemakeText.t("Charges left: %d", profile) % (uses - 1 if marked else uses)
			if marked: tip += "\n" + ELRemakeText.t(ELFirstResearch.FREE_TIP, profile)
			var held: int = hero.hand_slots.count(slot)
			if held > 0: tip += "\n" + ELRemakeText.t("In hand: %d", profile) % held
			# The second game draws a slot as often as it has charges to give.
			if profile.id == "el2" and total > 0 and left[slot] > 0: tip += "\n" + ELRemakeText.t("Chance to be drawn next: %d%%", profile) % roundi(100.0 * left[slot] / total)
			book.append({"icon": profile.card_icon(card), "tooltip": tip, "count": (maxi(0, left[slot] - 1) if marked else left[slot]) if uses >= 0 else -1, "dim": left[slot] == 0, "spent": uses >= 0 and left[slot] == 0, "free": marked})
	for panel in gap_panels: panel.set_content("book", book)
	var graves: Array = []
	var auras: Array = []
	# A long battle buries hundreds of copies of a few cards (a bee loop):
	# each card's cell is made once per fill, not once per copy.
	var grave_cells := {}
	var aura_cells := {}
	for side: int in [own, 1 - own]:
		var h := shown_hero(side)
		var buried: Array = []
		for i in range(h.grave.size() - 1, -1, -1):
			var card: String = h.grave[i]
			if not grave_cells.has(card): grave_cells[card] = {"icon": profile.card_icon(card), "tooltip": _grave_tooltip(card), "count": -1, "dim": false}
			buried.append(grave_cells[card])
		var worn: Array = []
		var listed := _listed(h.enchantments)
		for i in range(listed.size() - 1, -1, -1):
			var card := _worn_version(listed[i])
			if not aura_cells.has(card): aura_cells[card] = {"icon": _enchantment_icon(card), "tooltip": _enchantment_tip(card), "count": -1, "dim": false}
			if listed[i].has("might"):
				worn.append(aura_cells[card].merged({"tooltip": _enchantment_tip(card, _worn_text(listed[i]))}, true))
				continue
			worn.append(aura_cells[card])
		var face: Texture2D = portraits[side].texture if side < portraits.size() else null
		graves.append({"face": face, "name": _side_name(side), "cells": buried})
		auras.append({"face": face, "name": _side_name(side), "cells": worn})
	for panel in gap_panels:
		panel.set_content("graves", graves)
		panel.set_content("auras", auras)
	# The adviser reads the battle only while its slide is shown somewhere.
	var advised := gap_panels.any(func(panel: ELCombatGapPanel) -> bool: return panel.visible and panel.roomy() and ELCombatGapPanel.SLIDES[panel.slide] == "advice")
	if _advice_refusal().is_empty() and advised:
		var by_hand := not demo and not auto_combat and replay_player == null and not concealed and duel.phase != ELDuel.Phase.FINISHED and _local_side(duel.active_side())
		advisor.observe(duel, by_hand, own)
	else: advisor.reset()
	_show_advice()
	_fill_watch(own)

## The battle camera readout (ELCombatWatch): the figures it visits, the
## local side's hero and creatures first, and the size of its picture. It
## renders only while a panel shows it.
func _fill_watch(own: int) -> void:
	var showing: ELCombatGapPanel = null
	for panel in gap_panels:
		if panel.visible and panel.roomy() and ELCombatGapPanel.SLIDES[panel.slide] == "watch": showing = panel
	combat_watch.active = showing != null
	if showing == null: return
	var pixels: Vector2 = showing.get_global_transform_with_canvas().get_scale() * get_viewport().get_final_transform().get_scale()
	combat_watch.set_pixels(showing.watch_rect().size * pixels)
	var list: Array = []
	for side: int in [own, 1 - own]:
		if not models.has(side) or not models.has(1 - side) or not is_instance_valid(models[side]) or not is_instance_valid(models[1 - side]): continue
		var facing: Vector3 = models[1 - side].position - models[side].position
		list.append({"id": side, "node": models[side], "facing": facing})
		for c: Dictionary in duel.army(side):
			if models.has(c.id) and is_instance_valid(models[c.id]): list.append({"id": int(c.id), "node": models[c.id], "facing": facing})
	combat_watch.set_subjects(list)
	_show_watch()

## The runner readout (ELLaneRunner): plays while a panel shows it, built
## from this battle's game the first time, and stopped otherwise.
func _step_runner(delta: float) -> void:
	var showing: ELCombatGapPanel = null
	if duel != null and stage != null and stage.is_visible_in_tree():
		for panel in gap_panels:
			if panel.is_visible_in_tree() and panel.roomy() and ELCombatGapPanel.SLIDES[panel.slide] == "runner": showing = panel
	if showing == null:
		lane_runner.set_active(false)
		return
	if lane_runner.built and lane_runner.get_meta("profile", null) != profile:
		# Another game's battle: its own art.
		lane_runner.queue_free()
		lane_runner = ELLaneRunner.new()
		add_child(lane_runner)
	if not lane_runner.built:
		lane_runner.set_meta("profile", profile)
		lane_runner.build(profile)
	var held := false
	if not lane_runner.active and _runner_takes_keys(true):
		for key: int in ELLaneRunner.ARROWS: held = held or Input.is_physical_key_pressed(key)
	lane_runner.set_active(true, held)
	var pixels: Vector2 = showing.get_global_transform_with_canvas().get_scale() * get_viewport().get_final_transform().get_scale()
	lane_runner.set_pixels(showing.watch_rect().size * pixels)
	lane_runner.step(delta)
	var shown := {"texture": lane_runner.texture(), "score": lane_runner.score(), "over": lane_runner.over_shown()}
	for panel in gap_panels: panel.set_content("runner", shown)

## Whether the arrow keys go to the runner: its readout is shown and the
## battle takes keys (no menu, dialog, console or chat over it).
## `opening`: asked before the runner is active.
func _runner_takes_keys(opening := false) -> bool:
	if lane_runner == null or (not lane_runner.active and not opening): return false
	if duel == null or not is_processing_unhandled_input() or _overlay_open(): return false
	if free_look != null and free_look.active: return false
	return true

func _show_watch() -> void:
	if combat_watch == null: return
	var watch := {"texture": combat_watch.viewport.get_texture()}
	for panel in gap_panels: panel.set_content("watch", watch)

func _advice_refusal() -> String:
	if network_duel != null or strategic_session != null: return "Not offered in network battles"
	if _in_puzzle(): return "Not offered in puzzles"
	if combat_tutorial != null: return "Not offered in the tutorial"
	return ""

func _show_advice() -> void:
	if gap_panel == null or duel == null or profile == null: return
	var refusal := _advice_refusal()
	var lines := PackedStringArray([ELRemakeText.t("The chance to win, yours and the opponent's,\nas the smarter computer opponent reads the battle.\nBoth sides are taken to play well from here.", profile)])
	var last := advisor.last
	if refusal.is_empty() and not last.is_empty():
		lines.append(ELRemakeText.t("Your last move: %s (%s)", profile) % [_advice_words(last.move), ELRemakeText.t(ELCombatGapPanel.GRADE_NAMES[int(last.grade)], profile)])
		if int(last.grade) != ELCombatAdvisor.Grade.BEST:
			if roundi(float(last.loss)) > 0: lines.append(ELRemakeText.t("It lowered the estimate by %d points against the best move.", profile) % roundi(float(last.loss)))
			lines.append(ELRemakeText.t("The adviser preferred: %s", profile) % _advice_words(last.best))
	var own := _displayed_side()
	var advice := {"available": refusal.is_empty(), "faces": [portraits[own].texture, portraits[1 - own].texture], "names": [_side_name(own), _side_name(1 - own)], "reason": ELRemakeText.t(refusal, profile), "chance": advisor.chance, "known": advisor.known,
		"grade": int(last.get("grade", -1)) if refusal.is_empty() else -1, "loss": float(last.get("loss", 0.0)), "pending": advisor.pending, "tooltip": "\n".join(lines)}
	for panel in gap_panels: panel.set_content("advice", advice)

## A move as the adviser describes it (ELCombatAdvisor._describe), in words.
func _advice_words(about: Dictionary) -> String:
	var who := ""
	if about.has("creature"): who = duel.card_name(String(about.creature))
	elif about.has("hero"): who = _side_name(int(about.hero))
	var kind := String(about.get("kind", ""))
	if kind == "cast": return duel.card_name(String(about.get("card", "")))
	if kind == "end_phase": return ELRemakeText.t("ending the phase", profile)
	var words := "an ability" if kind == "ability" else ("blocking" if kind.begins_with("block") else "attacking")
	if who.is_empty(): return ELRemakeText.t(words, profile)
	return "%s (%s)" % [ELRemakeText.t(words, profile), who]

func _strip_pressed(index: int) -> void:
	var subject := _strip_subject()
	var entity := duel.entity(subject) if subject >= 0 else {}
	if entity.is_empty(): return
	if inspect_graveyard:
		if subject >= 2 or index >= entity.grave.size(): return
		var choice := _grave_choice(index)
		if not choice.is_empty() and choice.enabled: choice.action.call()
		return
	# Own abilities first, then the enchantments (see _fill_strip).
	var own := _strip_abilities()
	if index < own.size():
		if selection >= 0 or not ability_selection.is_empty(): return
		var chosen: Dictionary = own[index]
		if subject >= 2 and int(entity.owner) == duel.active_side() and _human_turn() and duel.can_use_ability(subject, chosen.key): _select_ability(subject, chosen)
		return
	index -= own.size()
	var ordered := _strip_enchantments(subject)
	if index >= ordered.size(): return
	var enchantment: Dictionary = ordered[index]
	if selection >= 0 or not ability_selection.is_empty():
		if _removal_allowed(enchantment, subject): _remove_selected_enchantment(subject, int(enchantment.id))
		return
	var ability := _enchantment_ability(enchantment, subject)
	if not ability.is_empty() and _human_turn() and duel.can_use_ability(subject, ability.key): _select_ability(subject, ability)

## Graveyard abilities that may take a creature from either hero's graveyard
## (the rest use the own one only).
const EITHER_GRAVE_ABILITIES := ["gnaw", "sinister", "necromancy"]

func _select_ability(source: int, ability: Dictionary) -> void:
	if not _human_turn() or not duel.can_use_ability(source, ability.key): return
	selection = -1
	selection_power = 0
	exchange_target = -1
	ability_selection.clear()
	# A pay-X ability with a hero or creature target names it before X, as
	# pay-X spells do: the Plague Rat asks for the graveyard's hero first
	# (player report #311).
	if ability.get("variable", false) and String(ability.target) in ["creature", "hero"]:
		ability_selection = {"source": source, "key": ability.key, "target": ability.target, "power_after": ability}
		_hint("%s: choose a %s. Esc cancels." % [ability.name, str(ability.target)])
		_refresh()
		return
	if ability.get("variable", false):
		_open_ability_power(source, ability)
		return
	if ability.target == "none":
		if not duel.use_ability(source, ability.key): _hint(duel.error)
	else:
		ability_selection = {"source": source, "key": ability.key, "target": ability.target, "second": ability.get("second", "")}
		var wanted := "a creature or hero" if ability.target == "any" else ("a hero's graveyard" if ability.target == "grave" else "a " + str(ability.target))
		_hint("%s: choose %s. Esc cancels." % [ability.name, wanted])
		# An ability that takes a creature from the own graveyard only opens
		# it at once (player report #123); one that can use either graveyard
		# (Corpse Eater, the necromancers, the Pale samurai) waits for a hero
		# portrait, as in the original (#402).
		if ability.target == "grave" and String(ability.key) not in EITHER_GRAVE_ABILITIES:
			var side := duel.active_side()
			if not duel.grave_ability_targets(source, ability.key, side).is_empty():
				selected_creature = side
				inspect_graveyard = true
				_hint("%s: choose a creature in this graveyard. Esc cancels." % ability.name)
	_refresh()

func _select_grave_entry(index: int) -> void:
	if not _human_turn() or ability_selection.get("target") != "grave": return
	if duel.use_ability(ability_selection.source, ability_selection.key, selected_creature, index):
		ability_selection.clear()
		inspect_graveyard = false
	else: _hint(duel.error)
	_refresh()

func _reanimate(index: int) -> void:
	if not _human_turn() or selection < 0: return
	if duel.cast(selection, selected_creature, index, selection_power):
		selection = -1
		inspect_graveyard = false
		_hint("Creature returned to play.")
	else: _hint(duel.error)
	_refresh()

func _select_grave_creature(index: int) -> void:
	if not _human_turn() or selection < 0 or exchange_target < 2: return
	var hand_index := selection
	var sacrifice := exchange_target
	# Pale revival names the graveyard as well as the entry.
	var revival: bool = ELCatalog.rule(profile, duel.heroes[duel.active_side()].hand[hand_index]).get("effect") == "pale_revival"
	selection = -1
	exchange_target = -1
	if duel.cast(hand_index, sacrifice, selected_creature * ELDuel.GRAVE_SIDE + index if revival else index, selection_power):
		_hint("Creature returned to play.")
	else:
		selection = hand_index
		exchange_target = sacrifice
		_hint(duel.error)
	_refresh()

func _remove_selected_enchantment(target: int, enchantment_id: int) -> void:
	# A water link picked on its creature is removed from the caster's hero.
	target = _enchantment_holder(target, enchantment_id)
	if selection >= 0 and ability_selection.is_empty():
		var hand_index := selection
		var effect: String = ELCatalog.rule(profile, duel.heroes[duel.active_side()].hand[hand_index]).get("effect", "")
		var holder := exchange_target if effect == "trade" else target
		if duel.cast(hand_index, holder, enchantment_id, selection_power):
			selection = -1
			exchange_target = -1
			_hint("Enchantment removed.")
		else: _hint(duel.error)
		_refresh()
		return
	if ability_selection.is_empty(): return
	if duel.use_ability(ability_selection.source, ability_selection.key, target, enchantment_id):
		ability_selection.clear()
	else: _hint(duel.error)
	_refresh()

## The hero panels' places: the left (displayed) panel holds the hero whose
## turn the screen shows, the mirrored right one the opponent. In a hot-seat
## duel they change places with the player at the screen, as the camera does.
func _place_hero_boxes() -> void:
	if hud_root == null or portraits.size() < 2: return
	var w := hud_root.size.x
	var h := hud_root.size.y
	var left := _hud_left_side()
	_placed_left = left
	for side in 2:
		var x := 0.0 if side == left else w - 80
		# The panel's portrait window: 75x56, one pixel further out on the mirrored right panel.
		portraits[side].position = Vector2(x + (3 if side == left else 2), h - 112)
		portraits[side].size = Vector2(75, 56)
		# A portrait not drawn one to one is filtered smoothly at every size.
		var picture: Texture2D = portraits[side].texture
		portraits[side].texture_filter = CanvasItem.TEXTURE_FILTER_PARENT_NODE if picture == null or picture.get_size() == Vector2(75, 56) else CanvasItem.TEXTURE_FILTER_LINEAR
		hero_buttons[side].position = Vector2(x, h - 115)
		hero_buttons[side].size = Vector2(80, 115)
		hero_values[side].position = Vector2(x + 1, h - 20)
		hero_values[side].size = Vector2(77, 20)
		hero_names[side].position = Vector2(x - 5, h - 137)
		hero_names[side].size = Vector2(90, 20)
	_place_emotes()

## Where the heroes' remarks point: the portrait windows, on the screen.
func _place_emotes() -> void:
	if emote_view == null or hud_root == null or portraits.size() < 2: return
	var windows: Array[Rect2] = []
	for side in 2: windows.append(Rect2(hud_root.position + portraits[side].position * hud_root.scale, portraits[side].size * hud_root.scale))
	emote_view.place(windows[0], windows[1], hud_root.scale.x)
	_place_network_chat()

## The side whose hero panel stands on the left now.
var _placed_left := 0

## The side whose hero fills the panel's left (own) column: the first side,
## or in a hot-seat duel the player now at the screen.
func _hud_left_side() -> int:
	return 1 if _hot_seat() and hot_side == 1 else 0

func _layout_hud() -> void:
	if hud_root == null:
		return
	# The panel is drawn at a clean size of the original art in screen pixels
	# (the Interface page's battle interface size; never below one to one: a
	# 1024x768 window gets the original 1024 panel, 800x600 its 800 panel).
	# The panel then spans the screen in whole original pixels, its bottom
	# edge on the screen's, and a smaller size shows more card slots.
	var unit := get_viewport().get_final_transform().get_scale().x * ui.get_global_transform_with_canvas().get_scale().x
	if unit <= 0.0: unit = 1.0
	var screen := (ui.size * unit).round()
	var pixels := ELHudFrame.interface_scale(int(settings.values.get("battle_interface", 0)), screen, _touch_dpi())
	# No stub of a gap too narrow to hold anything.
	pixels = ELHudFrame.snap_scale(profile, screen, pixels)
	var factor := pixels / unit
	hud_root.scale = Vector2.ONE * factor
	hud_root.texture_filter = ELHudFrame.interface_filter(pixels)
	if notices != null:
		notices.ui_scale = factor
		notices.queue_redraw()
		# Reserve the full width so the text stays put as cast rows fill up.
		log_text.position = Vector2(notices.icon_column_right() + 12.0, 56.0)
		log_text.size = Vector2(minf(470.0, maxf(0.0, ui.size.x - log_text.position.x - 16.0)), 145.0)
	if affect_strip != null: affect_strip.ui_scale = factor
	if battle_history != null: battle_history.ui_scale = factor
	hud_root.size = (screen / pixels - Vector2.ONE * 0.001).ceil()
	hud_root.position = Vector2(0.0, (screen.y - hud_root.size.y * pixels) / unit)
	hud.size = hud_root.size
	hud.queue_redraw()
	rail.size = hud_root.size
	rail.layout()
	if power_dialog != null:
		power_dialog.size = hud_root.size
		power_dialog.layout()
	_place_hero_boxes()
	var w := hud_root.size.x
	var h := hud_root.size.y
	# The extra width between the rail and the caption holds the readouts.
	var gap := ELHudFrame.gap_rect(profile, hud_root.size)
	var readout: bool = gap_panels[0].readouts and gap.size.x >= ELCombatGapPanel.MIN_WIDTH
	hud.caption_moved = ELHudFrame.caption_in_gap(profile, hud_root.size, readout)
	if ELHudFrame.wide_layout(profile, w):
		# The original's 1024 layout: the oval (488,535)-(729,600) beside the buttons.
		# A narrow extra width widens the oval instead of a strip (#164).
		var stretch := ELHudFrame.caption_stretch(profile, w)
		_phase_caption_rect = Rect2(w - 524 - stretch, h - 57, 217 + stretch, 46)
	elif hud.caption_moved:
		# A gap with no readout (a phone's panel just over 800 wide): the
		# caption sits in its strip, smaller, and the box above the buttons goes.
		_phase_caption_rect = Rect2(gap.position + Vector2(4, 3), Vector2(gap.size.x - 8, gap.size.y - 10))
	else:
		_phase_caption_rect = Rect2(w - 296, h - 109, 118, 43)
	_refresh_phase_caption()
	# The original 1024 places: CombatMenu1 (509,542) and CombatMenu2
	# (564,544) of the 800 panel moved right by 224 and down by 168.
	attack_button.position = Vector2(w - 291, h - 58)
	end_face.position = Vector2(w - 236, h - 56)
	auto_button.position = Vector2(w - 181, h - 58)
	# The original top-right place (735,10 of 800) holds the remake's Menu
	# button, so the stop control sits just to its left.
	auto_off_button.position = Vector2(w - 165, 10)
	game_menu_button.position = Vector2(w - 16 - game_menu_button.size.x, 10)
	_place_end_button()
	# The remake's notice line sits above the upper icon strip.
	notice.position = Vector2(134, h - 160)
	notice.size = Vector2(w - 445, 37)
	var rail_rect := rail.hand_rect()
	card_scroll.position = rail_rect.position
	card_scroll.size = rail_rect.size
	hand_frames.position = rail_rect.position
	hand_frames.size = rail_rect.size
	hand_frames.queue_redraw()
	var shown := clampi(int(gap.size.x / GAP_PANEL_WIDTH), 1, gap_panels.size())
	var share := floorf(gap.size.x / shown)
	for i in gap_panels.size():
		var panel := gap_panels[i]
		panel.visible = i < shown and gap.size.x > 0.0
		panel.position = gap.position + Vector2(i * share, 0)
		# The last one takes the odd pixels.
		panel.size = Vector2(gap.size.x - share * (shown - 1) if i == shown - 1 else share, gap.size.y)
		panel.layout()

## A phone's or tablet's screen density, so that the battle panel's slots stay
## big enough for a finger; 0 elsewhere.
func _touch_dpi() -> float:
	if not DisplayServer.is_touchscreen_available() or not (OS.has_feature("mobile") or OS.has_feature("web")): return 0.0
	return float(DisplayServer.screen_get_dpi())

func _place_end_button() -> void:
	if hud_root == null or end_button == null: return
	var w := hud_root.size.x
	var h := hud_root.size.y
	var plain := end_button.text.is_empty()
	# The socket's art (end_face) shows its states; only the text control is styled.
	end_button.add_theme_stylebox_override("normal", StyleBoxEmpty.new() if plain else _style(Color("111710ed"), ACCENT))
	end_button.add_theme_stylebox_override("hover", StyleBoxEmpty.new() if plain else _style(Color(0.9, 0.7, 0.3, 0.13), ACCENT))
	end_button.add_theme_stylebox_override("pressed", StyleBoxEmpty.new() if plain else _style(Color(0.9, 0.7, 0.3, 0.3), ACCENT))
	end_button.add_theme_stylebox_override("hover_pressed", StyleBoxEmpty.new() if plain else _style(Color(0.9, 0.7, 0.3, 0.3), ACCENT))
	end_button.add_theme_stylebox_override("disabled", StyleBoxEmpty.new() if plain else _style(Color(0, 0, 0, 0.3), Color.TRANSPARENT))
	if end_face != null: end_face.visible = plain
	if end_button.text.is_empty():
		end_button.position = Vector2(w - 235, h - 55)
		end_button.size = Vector2(46, 46)
	else:
		# Above the panel, clear of the sockets and the enemy portrait.
		end_button.size = Vector2(maxf(150, end_button.get_minimum_size().x), 34)
		end_button.position = Vector2(w - 182 - end_button.size.x, h - 154)

## Game files screen: which games are present, adding or removing one, and
## switching between them.
func _content_menu() -> void:
	_open_content_setup()

## Game files import screen (ELContentSetup) over everything else; `edition`
## is the game shown first.
func _open_content_setup(edition := "") -> void:
	if arena_run != null:
		_notice("Return to the main menu to pause the Arena run first.")
		return
	if content_setup != null: return
	if campaign_view != null or _campaign_battle() != null:
		_notice("Leave the campaign before changing game files.")
		return
	if menu != null: menu.hide()
	var layer := CanvasLayer.new()
	layer.layer = 40
	add_child(layer)
	content_setup = ELContentSetup.new()
	for each: String in profiles: content_setup.mounted[each] = profiles[each].root
	content_setup.kit = ELMenuKit.for_profile(profile)
	ELUiSounds.cover(content_setup, profile)
	if edition.is_empty(): edition = profile.id if profile != null else launch_profile
	content_setup.selected = edition if edition in ELContentLibrary.EDITIONS else "el1"
	layer.add_child(content_setup)
	var changed := [false]
	var close := func():
		layer.queue_free()
		content_setup = null
	content_setup.closed.connect(func():
		close.call()
		# With nothing mounted the screen comes back; after a removal the
		# front end is built again for the games that are left.
		if profiles.is_empty(): _content_menu.call_deferred()
		elif changed[0] or profile == null: _restart_after_content_change(profile.id if profile != null else ""))
	content_setup.removed.connect(func(removed_edition: String):
		changed[0] = true
		profiles.erase(removed_edition)
		if profile != null and profile.id == removed_edition: profile = null)
	content_setup.chosen.connect(func(chosen: String):
		close.call()
		_restart_after_content_change(chosen))
	content_setup.opened.connect(func(opened_edition: String, folder: String):
		var imported := ELProfile.new()
		if not imported.mount(opened_edition, folder):
			status.text = imported.error
			content_setup._status.text = imported.error
			return
		profiles[opened_edition] = imported
		close.call()
		if profile_select != null: profile_select.set_item_disabled(0 if opened_edition == "el1" else 1, false)
		_restart_after_content_change(opened_edition))

## After an import, a removal or a choice: a fresh start on the chosen edition,
## which is remembered for the next start.
func _restart_after_content_change(edition := "") -> void:
	if profiles.is_empty():
		_content_menu.call_deferred()
		return
	if not profiles.has(edition): edition = String(profiles.keys()[0])
	# The front end lists the mounted editions; build it again for the new set.
	if front_layer != null:
		front_layer.queue_free()
		front_layer = null
		front_menu = null
	if profile_select != null:
		for i in 2: profile_select.set_item_disabled(i, not profiles.has("el1" if i == 0 else "el2"))
	_start(edition, {}, null, -1, true)
	_remember_edition()
	if not _show_front_menu(): _open_setup()

## The game in use is the one the next start opens.
func _remember_edition() -> void:
	if not settings.save_file(): _notice("Could not save preferences.")

## Original front end (ELFrontMenu) over the remake's duel and campaign flows.
func _show_front_menu() -> bool:
	if campaign_view != null or profiles.is_empty(): return false
	if not _save_expedition_before_exit(): return false
	var edition := profile.id if profile != null else launch_profile
	if not profiles.has(edition) or not ELFrontMenu.supports(profiles[edition]): return false
	# A round just played still has its result to show.
	if duel is ELAllodsDuel and not (front_menu == null and duel_match != null and match_round_recorded):
		_drop_battle()
		profile = profiles[edition]
		_use_second_balance()
	# Never discard a live Arena action/result after a failed checkpoint.
	if arena_run != null:
		if _arena_battle != null:
			if _arena_battle.phase == ELDuel.Phase.FINISHED:
				if not arena_run.resolve_battle(_arena_battle):
					_arena_save_error = arena_run.error
					_show_arena()
					return false
			elif not arena_run.save_battle(_arena_battle):
				_arena_save_error = arena_run.error
				_show_arena()
				return false
		elif not arena_run.persist():
			_arena_save_error = arena_run.error
			_show_arena()
			return false
	_arena_battle = null
	arena_run = null
	_arena_save_error = ""
	if _arena_screen != null and _arena_screen.visible:
		_arena_screen.hide()
		_arena_screen.show_run(null)
	_close_round_deck()
	_drop_network_chat()
	# Leaving an arranged duel or a table's match for the menu gives it up.
	if network_duel != null and online.active():
		online.give_up()
		online.back.call_deferred()
	if online.bot_match != null:
		online.bot_finished(duel_match != online.bot_match)
		duel_match = null
		online.back.call_deferred()
	if network_duel != null:
		if front_menu != null: front_menu.replay_ui.recording = null
		network_duel.close()
		network_duel = null
	game_console.refresh_chat()
	if _network_lobby != null: _close_network_lobby()
	remove_from_group(&"live_network_duel")
	if _expedition_battle != null and (expedition_run == null or not expedition_run.refined()):
		_save_expedition_battle(_expedition_battle.get_instance_id())
	_expedition_battle = null
	expedition_run = null
	_expedition_save_error = ""
	if _expedition_screen != null: _expedition_screen.hide()
	if front_menu == null:
		front_layer = CanvasLayer.new()
		front_layer.layer = 5
		add_child(front_layer)
		front_menu = ELFrontMenu.new()
		front_menu.console_captures = game_console.reserves_key
		front_menu.interface_music = true
		front_menu.music_owner_changed.connect(_pause_battle_audio)
		front_layer.add_child(front_menu)
		if not front_menu.build(profiles, edition):
			front_layer.queue_free()
			front_layer = null
			front_menu = null
			return false
		front_menu.duel_requested.connect(func():
			_hide_front_menu()
			_open_setup())
		front_menu.duel_match_requested.connect(_begin_duel_match)
		front_menu.duel_ui.wait_for_pictures = func(): await _allods_pictures(front_menu.edition)
		front_menu.allods_requested.connect(_open_allods)
		front_menu.expedition_requested.connect(_open_expedition)
		front_menu.arena_requested.connect(_open_arena)
		front_menu.autochess_requested.connect(_open_autochess)
		front_menu.puzzles_requested.connect(_open_puzzles)
		front_menu.network_requested.connect(_open_network_lobby)
		front_menu.rated_requested.connect(func(): online.open_rated(front_menu.edition))
		var reserved := front_menu.console_captures
		front_menu.console_captures = func(event: InputEvent) -> bool: return (network_duel != null and network_duel.building_sealed()) or online.busy() or (reserved.is_valid() and bool(reserved.call(event)))
		front_menu.strategy_requested.connect(func(lan: bool): _open_strategic_lobby("", "", {}, lan))
		front_menu.combat_tutorial_requested.connect(_begin_combat_tutorial)
		front_menu.replay_requested.connect(_begin_replay)
		front_menu.duel_round_closed.connect(_duel_round_closed)
		front_menu.campaign_requested.connect(func(chosen: String, scenario: Dictionary, difficulty: int):
			_hide_front_menu(true)
			await _begin_campaign(chosen, scenario, difficulty)
			if campaign_view == null: _show_front_menu())
		front_menu.load_requested.connect(func():
			_hide_front_menu(true)
			_resume_campaign(true, "", front_menu.edition))
		front_menu.single_load_requested.connect(func():
			_hide_front_menu(true)
			_resume_campaign(false, ELSingleScenario.SAVE, front_menu.edition))
		front_menu.slot_load_requested.connect(func(row: Dictionary):
			if row.get("kind") != ELSaveSlots.KIND_STRATEGIC: _hide_front_menu(true)
			_load_slot(row))
		front_menu.settings = settings
		front_menu.settings_previewed.connect(_preview_volumes)
		front_menu.options_closed.connect(func(_applied: bool, _command: String): _apply_settings())
		front_menu.quit_requested.connect(_quit_after_expedition_save)
		front_menu.edition_requested.connect(func(chosen: String):
			demo = false
			_choose_game(chosen)
			_remember_edition()
			_warm_battle_shaders(chosen))
		front_menu.content_requested.connect(func(chosen: String): _open_content_setup(chosen))
	elif front_menu.edition != edition: front_menu.use_edition(edition)
	else: front_menu.show_screen("main")
	menu.hide()
	if setup_panel != null: setup_panel.hide()
	_close_campaign_setup()
	front_layer.show()
	front_menu.show()
	# Park the Arena checkpoint before unveiling a normal practice duel.
	if duel != null and duel.setup.has("arena_run_id"): _start(edition, {}, null, -1, true)
	ELCrashReport.where("menu")
	_refresh()
	_warm_battle_shaders(edition)
	return true

## The menu's interface music replaces the battle's music and ambience behind
## an opaque menu screen; the map's own pause rules apply during a campaign.
func _pause_battle_audio(paused: bool) -> void:
	if is_instance_valid(notices): notices.sound_enabled = not paused
	if campaign_view != null or not is_instance_valid(battle_audio): return
	battle_audio.process_mode = Node.PROCESS_MODE_DISABLED if paused else Node.PROCESS_MODE_INHERIT
	battle_audio.paused = paused
	for player: Node in battle_audio.get_children():
		if player is AudioStreamPlayer or player is AudioStreamPlayer3D: player.stream_paused = paused

## `keep_music`: a chapter loads next; the menu's music plays on through its
## loading screen (see _release_menu_music).
func _hide_front_menu(keep_music := false) -> void:
	if front_menu == null: return
	front_menu.hold_music = keep_music
	front_menu.hide()
	front_layer.hide()

func _open_network_lobby(lan := false) -> void:
	if _network_lobby != null or online.busy(): return
	_network_lobby = ELNetworkLobby.new()
	add_child(_network_lobby)
	_network_lobby.build(front_menu.profile, lan)
	_network_lobby.requested.connect(_connect_network_duel)
	_network_lobby.preset_confirmed.connect(_confirm_network_preset)
	_network_lobby.table_requested.connect(func(code: String):
		_network_lobby.hide()
		if code.is_empty(): online.host_table()
		else: online.join_table(code))
	_network_lobby.edit_requested.connect(_open_network_editor)
	_network_lobby.visibility_changed.connect(func():
		if _network_lobby != null and not _network_lobby.visible and not _network_editor_open: _close_network_lobby())
	_network_lobby.popup_centered(_network_lobby.min_size)

func _open_network_editor(preset: Dictionary, cap: int) -> void:
	if _network_lobby == null or _network_editor_open: return
	_network_editor_open = true
	_network_lobby.hide()
	var done := _return_from_network_editor.bind(front_menu.screen)
	front_menu.duel_ui.open_editor(preset, String(preset.id), done, cap)

func _return_from_network_editor(saved_id: String, previous_screen: String) -> void:
	if _network_lobby == null: return
	_network_editor_open = false
	front_menu.show_screen(previous_screen)
	_network_lobby.reload_presets(saved_id)
	_network_lobby.popup_centered(_network_lobby.min_size)

func _connect_network_duel(hosting: bool, address: String, port: int, deck: String, battlefield: String, resource_level: int, rounds: int, turn_seconds: int, deck_seconds: int, sealed: int) -> void:
	if network_duel != null: return
	network_duel = ELNetworkDuel.new()
	network_duel.message.connect(_network_lobby.set_status)
	network_duel.offer_received.connect(_network_lobby.show_offer)
	network_duel.sealed_dealt.connect(_open_sealed_build)
	network_duel.sealed_confirmed.connect(_close_sealed_build)
	network_duel.chat_opened.connect(func(): _network_lobby.show_chat(network_duel))
	network_duel.chat_posted.connect(_network_chat_posted)
	network_duel.started.connect(_begin_network_duel)
	network_duel.round_ready.connect(_wait_for_network_round)
	network_duel.closed.connect(_network_closed)
	network_duel.connection_notice.connect(func(text: String): _notice(ELRemakeText.t(text, network_duel.profile)))
	var data := front_menu.profile
	if _network_lobby.relay_mode: network_duel.relay_room = ELRelayPeer.new_code() if hosting else address
	var result := network_duel.host(data, port, deck, battlefield, resource_level, rounds, _network_lobby.lan_mode, turn_seconds, deck_seconds, sealed) if hosting else network_duel.join(data, address, port)
	if result != OK:
		_network_lobby.set_status("Could not open the connection. %s" % error_string(result))
		network_duel = null
		return
	_network_lobby.set_waiting(true)
	if hosting and _network_lobby.relay_mode:
		DisplayServer.clipboard_set(network_duel.relay_room)
		_network_lobby.set_status("Room code: %s (copied). Waiting for a player." % network_duel.relay_room)

func _confirm_network_preset(deck: String) -> void:
	if network_duel == null: return
	if network_duel.confirm_preset(deck) != OK:
		_network_lobby.set_status("This hero preset is no longer available for this match.")
		return
	_network_lobby.set_waiting(true)
	_network_lobby.set_status("Checking the match setup…")

## Both players of a sealed duel build their decks at once, over the menu.
func _open_sealed_build() -> void:
	if front_menu == null: return
	var confirm := func(): network_duel.confirm_sealed()
	var opened := false
	if online.active():
		online.hide_windows()
		opened = _open_sealed_screen(network_duel.sealed_deck, confirm, func():
			online.give_up()
			online.back())
	elif _network_lobby != null:
		_network_editor_open = true
		_network_lobby.hide()
		opened = _open_sealed_screen(network_duel.sealed_deck, confirm, _close_network_lobby)
	else: return
	# Without the original art the suggested deck plays.
	if not opened: confirm.call_deferred()

## The deck screen of a sealed duel over the menu. False without its art.
func _open_sealed_screen(deck: ELSealedDeck, confirm: Callable, leave: Callable) -> bool:
	_close_round_deck()
	var screen := ELRoundEndDuelView.new()
	if not screen.edit(deck.profile, deck, ""):
		screen.free()
		return false
	front_layer.add_child(screen)
	_round_deck = screen
	screen.accepted.connect(confirm)
	var leaving := [false]
	screen.surrendered.connect(func():
		# The first press only warns: there is no way back in.
		if not leaving[0]:
			leaving[0] = true
			screen.say("Press again to leave the duel.")
			return
		_close_round_deck()
		leave.call())
	return true

func _close_sealed_build() -> void:
	_close_round_deck()
	_return_to_network_lobby()
	if _network_lobby != null: _network_lobby.set_status("Waiting for the other player to build a deck.")

func _return_to_network_lobby() -> void:
	if _network_lobby == null or not _network_editor_open: return
	_network_editor_open = false
	_network_lobby.popup_centered(_network_lobby.min_size)

func _close_network_lobby() -> void:
	var lobby := _network_lobby
	_network_lobby = null
	_network_editor_open = false
	lobby.queue_free()
	if network_duel != null and not network_duel.live:
		network_duel.close()
		network_duel = null

func _begin_network_duel(battle: ELDuel) -> void:
	_close_round_deck()
	if _network_lobby != null: _close_network_lobby()
	_hide_front_menu()
	if not is_in_group(&"live_network_duel"): add_to_group(&"live_network_duel")
	demo = false
	match_clock = 0.0
	match_result_shown = false
	mode_select.select(0)
	_start(network_duel.profile.id, {}, battle)
	if network_duel.can_chat() and _network_battle_chat == null: _build_network_chat()

# --- Emotes --------------------------------------------------------------------

## The opponent is muted for this duel (every round of a network match).
var _emote_muted := false
## The network duel or map battle whose emotes the view listens to.
var _emote_link: Object = null
## A remark of the computer opponent waiting for its moment: {id, at}.
var _emote_due := {}
var _emote_ready_ms := 0
## Seconds before the opponent greets, and answers the player.
const EMOTE_GREETING_DELAY := 1.6
const EMOTE_ANSWER_DELAY := 1.1
## Between the player's own emotes to the computer; a network duel keeps its own.
const EMOTE_PAUSE_MSEC := 3000

## A battle opens: `fresh` at its very start, false for one that goes on.
func _begin_emotes(fresh: bool) -> void:
	if emote_view == null: return
	emote_view.profile = profile
	emote_view.clear()
	_emote_due = {}
	_emote_ready_ms = 0
	# The rounds of one network match stay muted, another duel does not.
	if network_duel == null or network_duel != _emote_link: _emote_muted = false
	_find_emote_link()
	var greeting := duel_emotes.begin(duel, 1 - _history_side(), fresh)
	if not greeting.is_empty(): _emote_due = {"id": greeting, "at": elapsed + EMOTE_GREETING_DELAY}

## The network duel or shared map battle being shown carries its players' emotes.
func _find_emote_link() -> void:
	var link: Object = network_duel if network_duel != null else (strategic_session.relay if _strategic_battle() else null)
	if link == _emote_link: return
	_emote_link = link
	if link != null and link.has_signal("emote_received") and not link.is_connected("emote_received", _emote_received):
		link.connect("emote_received", _emote_received)

## Why nobody speaks in this battle, or whether the computer does: see
## ELDuelEmotes.allowed.
func _emote_context() -> Dictionary:
	var game := _ai_game()
	return {"option": bool(settings.values.get("emotes", true)), "level": _duel_ai_level(),
		"watched": demo or mode_select.selected != 0, "auto": auto_combat, "replay": replay_player != null,
		"tutorial": combat_tutorial != null or (game != null and game.tutorial and duel == _campaign_battle()),
		"puzzle": _in_puzzle(), "network": network_duel != null or strategic_session != null, "hot_seat": _hot_seat()}

func _computer_speaks() -> bool:
	return duel != null and emote_view != null and duel_emotes.speaker >= 0 and not _emote_muted and ELDuelEmotes.allowed(_emote_context())

## The computer opponent says `id` (never waited for).
func _computer_says(id: String) -> void:
	if id.is_empty() or not _computer_speaks(): return
	var side := duel_emotes.speaker
	emote_view.say(side, _t(duel_emotes.words(id, String(duel.heroes[side].get("faction", "")), ELCreatureLines.leader(profile, duel.heroes[side]))))

## A new turn shows: the one before it is weighed, and spoken of when that is done.
func _emote_turn(noted: Dictionary) -> void:
	duel_emotes.turned(noted, not _computer_speaks())

func _emote_ending(winner: int) -> void:
	if emote_view == null: return
	emote_view.close_choice()
	_emote_due = {}
	duel_emotes.drop()
	_computer_says(duel_emotes.finished(winner))

## Another player's emote: only that it is one of the six is taken from it.
func _emote_received(side: int, id: String) -> void:
	if duel == null or emote_view == null or side not in [0, 1] or not ELDuelEmotes.valid(id): return
	if not bool(settings.values.get("emotes", true)) or side == emote_view.own or _emote_muted: return
	_hero_says(side, id)

## A player's hero says `id`: the same line on every screen, in each one's language.
func _hero_says(side: int, id: String) -> void:
	emote_view.say(side, _t(ELDuelEmotes.line(id, String(duel.heroes[side].get("faction", "")), profile.id, hash("%d %s %d" % [side, id, duel.turn_serial]) % 1000)))

func _emote_chosen(id: String) -> void:
	if duel == null or not ELDuelEmotes.valid(id): return
	var own := emote_view.own
	if own < 0 or not bool(settings.values.get("emotes", true)): return
	if _emote_link != null:
		if not _emote_link.has_method("send_emote"): return
		# Too soon after the last one: the choice stays open.
		if not _emote_link.send_emote(id):
			emote_view.open_choice()
			return
	else:
		if not _computer_speaks() and not _emote_muted: return
		if Time.get_ticks_msec() < _emote_ready_ms:
			emote_view.open_choice()
			return
		_emote_ready_ms = Time.get_ticks_msec() + EMOTE_PAUSE_MSEC
		var answer := duel_emotes.answer(id) if not _emote_muted else ""
		if not answer.is_empty(): _emote_due = {"id": answer, "at": elapsed + EMOTE_ANSWER_DELAY}
	ELUiSounds.play(profile, ELCombatStrip.SOUND)
	_hero_says(own, id)

## Whether a long press on a portrait (or the hotkey) lets the player speak now.
func _step_emotes() -> void:
	if emote_view == null: return
	_find_emote_link()
	var own := -1
	var talk := false
	if duel != null and duel.phase != ELDuel.Phase.FINISHED and bool(settings.values.get("emotes", true)) and not _overlay_open():
		if _emote_link != null:
			own = int(_emote_link.get("local_side"))
			talk = own >= 0 and _emote_link.has_method("can_emote") and _emote_link.can_emote()
		elif _computer_speaks() or (_emote_muted and ELDuelEmotes.allowed(_emote_context())):
			own = _history_side()
			talk = true
	emote_view.set_speakers(own, talk, _emote_muted)
	_step_portrait_hold()
	_computer_says(duel_emotes.heard())
	if not _emote_due.is_empty() and elapsed >= float(_emote_due.at):
		var id: String = _emote_due.id
		_emote_due = {}
		_computer_says(id)

func _emote_key() -> String:
	if ELTouchInput.enabled or profile == null: return ""
	var code := int(settings.hotkey_overrides(profile.id).get("emotes", ELSettings.hotkey_defaults(profile.id, "emotes")[0]))
	return "" if code == KEY_NONE else OS.get_keycode_string(code)

func _build_network_chat() -> void:
	_network_battle_chat = ELNetworkChat.new()
	ui.add_child(_network_battle_chat)
	_network_battle_chat.build(network_duel)
	ELUiSounds.cover(_network_battle_chat, network_duel.profile)
	_network_battle_chat.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_network_battle_chat.hide()
	_network_chat_button = Button.new()
	_network_chat_button.focus_mode = Control.FOCUS_NONE
	_network_chat_button.text = tr("Chat")
	_network_chat_button.tooltip_text = tr("Chat with your opponent (Enter)")
	_network_chat_button.pressed.connect(func():
		if _network_battle_chat.visible or not _overlay_open(): _set_network_chat_open(not _network_battle_chat.visible))
	ui.add_child(_network_chat_button)
	ELUiSounds.bind(_network_chat_button, network_duel.profile)
	_network_chat_button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_place_network_chat()

## The chat and its button stand over the hand, beside the hero panel: clear
## of the portrait, of the control in its corner and of what the hero says,
## at every battle interface size.
func _place_network_chat() -> void:
	if _network_battle_chat == null or _network_chat_button == null or hud_root == null: return
	var left := 138.0 * hud_root.scale.x
	var base := -68.0 * hud_root.scale.x
	for row: Array in [[_network_chat_button, 0.0, 32.0, 112.0], [_network_battle_chat, 40.0, 154.0, 430.0]]:
		var control: Control = row[0]
		control.offset_left = left
		control.offset_right = left + float(row[3])
		control.offset_bottom = base - float(row[1])
		control.offset_top = control.offset_bottom - float(row[2])

func _network_chat_posted(side: int, line: String) -> void:
	if network_duel.profile.id == "el1":
		game_console.refresh_chat()
		if _network_battle_chat != null and _network_chat_button.visible and is_instance_valid(notices) and bool(settings.values.get("show_chat", true)):
			var own := side == network_duel.local_side
			notices.add_line("%s  %s" % [ELNetworkChat.speaker(own), line], Color("d6bb88") if own else Color("a8cdf2"), true)
	if _network_battle_chat == null or _network_battle_chat.visible or side == network_duel.local_side: return
	_network_unread = mini(_network_unread + 1, ELNetworkDuel.MAX_CHAT_HISTORY)
	_network_chat_button.text = "%s (%d)" % [tr("Chat"), _network_unread]

func _set_network_chat_open(open: bool) -> void:
	if _network_battle_chat == null: return
	_network_battle_chat.visible = open
	game_console.set_process_input(not open or profile.id == "el1")
	if open:
		_network_unread = 0
		_network_chat_button.text = tr("Chat")
		_network_battle_chat.entry.grab_focus()
	else:
		_network_battle_chat.entry.release_focus()

func _update_network_chat() -> void:
	if _network_chat_button == null: return
	var available := (network_duel != null and network_duel.can_chat() and network_duel.live
		and duel != null and duel.phase != ELDuel.Phase.FINISHED)
	_network_chat_button.visible = available
	if not available and _network_battle_chat.visible: _set_network_chat_open(false)

func _drop_network_chat() -> void:
	if _network_battle_chat == null: return
	_set_network_chat_open(false)
	_network_battle_chat.queue_free()
	_network_chat_button.queue_free()
	_network_battle_chat = null
	_network_chat_button = null
	_network_unread = 0

func _show_network_round() -> void:
	if match_result_shown or front_menu == null: return
	var result := network_duel.match_state
	if result.played == 0: return
	match_result_shown = true
	var names: Array = []
	for side in 2:
		var preset: Dictionary = result.presets[side]
		var label := String(preset.get("name", ""))
		names.append(label if not label.is_empty() else _side_name(side))
	if not network_duel.names.is_empty(): names = network_duel.names.duplicate()
	var local := network_duel.local_side
	ELHallOfFame.record_duel(profile, result, names, local)
	if result.finished() and online.active(): online.duel_finished(result.result(local))
	var last := 0 if duel.winner < 0 else (1 if duel.winner == local else -1)
	network_duel.begin_round_selection()
	front_menu.replay_ui.recording = network_duel.recording if result.finished() else null
	front_menu.duel_ui.show_round(result, names, last, result.finished(), local, network_duel.deck_time_remaining())
	_show_front_menu_layer()

## Whether the online player has a reserve spell to exchange.
func _network_reserve() -> bool:
	if network_duel.sealed_deck != null: return true
	return profile.id == "el2" and network_duel.round_preset().reserve.values().any(func(count: int): return count > 0)

func _close_round_deck() -> void:
	if _round_deck == null: return
	_round_deck.queue_free()
	_round_deck = null

func _wait_for_network_round() -> void:
	_close_round_deck()
	if front_menu.screen == "duel_round":
		front_menu.duel_ui.wait_for_network_round()
		_show_front_menu_layer()

func _network_closed(reason: String) -> void:
	game_console.refresh_chat()
	if network_duel.match_state != null and network_duel.match_state.finished(): return
	_close_round_deck()
	network_duel = null
	if _network_lobby != null:
		_return_to_network_lobby()
		_network_lobby.set_waiting(false)
		_network_lobby.set_status(reason)
	elif _show_front_menu():
		front_menu.show_screen("mp_start")
		front_menu.inform_hosted(ELRemakeText.t(reason, front_menu.profile), func(): pass)

func _stage_strategic_save(row: Dictionary) -> void:
	if _strategic_lobby != null or _strategic_room != null or not profiles.has("el1"): return
	var restored := ELSaveSlots.read_strategy(str(row.path), profiles.el1)
	if restored.has("error"):
		if campaign_view != null: campaign_view._remark(restored.error)
		else: front_menu.refuse(restored.error, 360.0)
		return
	if campaign_view != null: await _leave_campaign()
	if restored.local_authority:
		_new_strategic_session().resume_local(restored)
		return
	front_menu.show_screen("load_strategy")
	var details := ELSaveSlots.current_row(restored.state)
	details.name = row.get("name", "")
	_open_strategic_lobby(str(row.path), ELSaveSlots.info(profiles.el1, details), restored, _strategic_lan)

func _open_strategic_lobby(save_path := "", details := "", restored: Dictionary = {}, lan := false) -> void:
	if _strategic_lobby != null or strategic_session != null: return
	_strategic_lan = lan
	_strategic_lobby = ELStrategicLobby.new()
	add_child(_strategic_lobby)
	_strategic_lobby.pending_save = restored
	_strategic_lobby.build(front_menu.profile, save_path, details, lan)
	_strategic_lobby.requested.connect(_connect_strategic)
	_strategic_lobby.load_requested.connect(func():
		_drop_strategic_lobby()
		front_menu.show_screen("load_strategy"))
	var lobby_id := _strategic_lobby.get_instance_id()
	_strategic_lobby.visibility_changed.connect(func():
		if _strategic_lobby == null or _strategic_lobby.get_instance_id() != lobby_id or _strategic_lobby.visible: return
		_drop_strategic_lobby()
		if strategic_session != null and not strategic_session.link.live: _close_strategic_session())
	_strategic_lobby.popup_centered(_strategic_lobby.min_size)

func _connect_strategic(hosting: bool, address: String, port: int, map_id: String, difficulty: int) -> void:
	if strategic_session != null: return
	var restored := _strategic_lobby.pending_save
	if hosting and not _strategic_lobby.save_path.is_empty() and restored.is_empty():
		restored = ELSaveSlots.read_strategy(_strategic_lobby.save_path, front_menu.profile)
		if restored.has("error"):
			_strategic_lobby.set_status(restored.error)
			return
	_strategic_lobby.pending_save = {}
	var session := _new_strategic_session()
	var relay := _strategic_lobby.relay_mode
	if relay: session.link.relay_room = ELRelayPeer.new_code() if hosting else address
	session.link.player_name = _strategic_lobby.player_name()
	ELLadder.keep_table_name(session.link.player_name)
	var result: Error
	if not restored.is_empty(): result = session.host_saved(restored, port, _strategic_lan)
	elif hosting: result = session.link.host(session.profile, map_id, port, _strategic_lobby.open_seats(), difficulty, randi() & 0x7fffffff, 1,
		_strategic_lobby.turn_limit(), _strategic_lobby.combat_limit(), _strategic_lan)
	else: result = session.link.join(session.profile, address, port)
	if result != OK:
		_close_strategic_session()
		_strategic_lobby.set_status("Could not open the connection. %s" % error_string(result))
		return
	if hosting:
		if relay: DisplayServer.clipboard_set(session.link.relay_room)
		_open_strategic_room()
	else: _strategic_lobby.set_waiting(true)

## The host's room is there at once, a guest's when the host lets it in.
func _open_strategic_room() -> void:
	if _strategic_room != null or strategic_session == null or not strategic_session.link.in_room(): return
	_strategic_room = ELStrategicRoom.new()
	add_child(_strategic_room)
	_strategic_room.build(strategic_session.profile, strategic_session.link, strategic_session.begin)
	_strategic_room.left.connect(func():
		_close_strategic_session()
		_drop_strategic_room()
		_open_strategic_lobby("", "", {}, _strategic_lan))
	_drop_strategic_lobby()
	_strategic_room.popup_centered(_strategic_room.min_size)

func _drop_strategic_room() -> void:
	if _strategic_room == null: return
	var room := _strategic_room
	_strategic_room = null
	room.hide()
	room.queue_free()

func _new_strategic_session() -> ELStrategicSession:
	var session := ELStrategicSession.new()
	session.profile = front_menu.profile
	session.presentation_ready = _strategic_presentation_idle
	session.message.connect(_strategic_message)
	session.link.roster_changed.connect(_open_strategic_room)
	session.takeover_notice.connect(func(_text: String):
		if session.link.local_authority and is_in_group(&"live_network_duel"): remove_from_group(&"live_network_duel"))
	var session_id := session.get_instance_id()
	session.closed.connect(func(reason: String):
		if strategic_session != null and strategic_session.get_instance_id() == session_id: _strategic_closed(reason))
	session.world_ready.connect(func(restored: Dictionary):
		if strategic_session != null and strategic_session.get_instance_id() == session_id: _open_strategic_world(restored))
	strategic_session = session
	add_child(session)
	return session

func _open_strategic_world(restored: Dictionary) -> void:
	_drop_strategic_lobby()
	_drop_strategic_room()
	_hide_front_menu()
	if not strategic_session.link.local_authority: add_to_group(&"live_network_duel")
	var spell_selection := {}
	var diplomacy_selection := {}
	var summon_playback := {}
	var resume_hero := -1
	var resume_building := -1
	if campaign_view != null:
		restored.camera = campaign_view.camera_state()
		if restored.get("strategic_refresh", false):
			summon_playback = campaign_view.summon_playback()
			if campaign_view.global_spells != null: spell_selection = campaign_view.global_spells.selection_state()
			if campaign_view.diplomacy != null: diplomacy_selection = campaign_view.diplomacy.selection_state()
			var panel := campaign_view.hero_screen
			if panel != null and not panel.exchange: resume_hero = panel.heroes[0]
			if campaign_view.building_screen != null: resume_building = campaign_view.building_screen.building_id
	var state: ELAdventureSession = restored.state
	await _begin_campaign("el1", {"file_name": state.map.id}, state.difficulty, restored, strategic_session)
	if campaign_view == null or campaign_view.state != state: return
	campaign_view.resume_summon_playback(summon_playback)
	if restored.get("recruit", -1) >= 0: campaign_view.focus_recruit(restored.recruit)
	for cue: Array in restored.get("summons", []): campaign_view.present_summon(int(cue[0]), cue[1])
	if not spell_selection.is_empty():
		campaign_view.open_global_spells(campaign_view.global_spell_waiting)
		if campaign_view.global_spells != null: campaign_view.global_spells.restore_selection(spell_selection)
	elif not diplomacy_selection.is_empty():
		campaign_view.open_diplomacy()
		if campaign_view.diplomacy != null: campaign_view.diplomacy.restore_selection(diplomacy_selection)
	elif resume_hero >= 0: campaign_view.open_hero_screen(resume_hero)
	elif resume_building >= 0: campaign_view.open_building_screen(resume_building)

func _drop_strategic_lobby() -> void:
	if _strategic_lobby == null: return
	var lobby := _strategic_lobby
	_strategic_lobby = null
	lobby.hide()
	lobby.queue_free()

func _close_strategic_session() -> void:
	if strategic_session == null: return
	strategic_session.queue_free()
	strategic_session = null
	_strategic_playable = false
	if is_in_group(&"live_network_duel"): remove_from_group(&"live_network_duel")

func _strategic_message(message: String) -> void:
	if _strategic_room != null: _strategic_room.say(message)
	elif _strategic_lobby != null: _strategic_lobby.set_status(message)
	elif campaign_view != null: campaign_view._remark(message)

func _strategic_closed(reason: String) -> void:
	_close_strategic_session()
	if _strategic_room != null and campaign_view == null:
		_drop_strategic_room()
		_open_strategic_lobby("", "", {}, _strategic_lan)
	if _strategic_lobby != null:
		_strategic_lobby.set_waiting(false)
		_strategic_lobby.set_status(reason)
		return
	if campaign_view != null: _leave_campaign()
	else:
		if stage != null: stage.show()
		set_process(true)
		set_process_unhandled_input(true)
	if _show_front_menu():
		front_menu.show_screen("mp_type")
		front_menu.inform_hosted(reason, func(): pass)

func _strategic_battle() -> bool:
	return strategic_session != null and duel != null and strategic_session.relay.duel == duel

func _update_strategic_clock() -> void:
	var seconds := strategic_session.relay.clock_remaining() if _strategic_battle() else -1
	if _strategic_clock == null:
		if seconds < 0: return
		_strategic_clock = ELFirstClock.new()
		ui.add_child(_strategic_clock)
		_strategic_clock.build(profile, true)
	_strategic_clock.show_seconds(seconds)

func _update_network_clock() -> void:
	var seconds := network_duel.clock_remaining() if network_duel != null else -1
	if _network_clock == null:
		if seconds < 0: return
		_network_clock = ELFirstClock.new()
		ui.add_child(_network_clock)
		_network_clock.build(profile, true)
	_network_clock.show_seconds(seconds)

func _expire_network_phase() -> void:
	if power_dialog != null and power_dialog.visible:
		pending_power.clear()
		_hide_power_panel()
	_end_phase()

func _strategic_presentation_idle() -> bool:
	if not _strategic_battle(): return true
	return not _melee_busy() and not _cast_busy() and _arrivals.is_empty() and _effect_cast.is_empty() and ending_over()

## The nine-hero autochess mode (Etherlords II only): its own lobby, screen,
## battlefield and camera, over the hidden battle stage.
func _open_autochess() -> void:
	if not profiles.has("el2"): return
	_hide_front_menu()
	if _autochess_layer == null:
		_autochess_layer = CanvasLayer.new()
		_autochess_layer.layer = 5
		add_child(_autochess_layer)
		_autochess_lobby = ELAutochessLobby.new()
		_autochess_layer.add_child(_autochess_lobby)
		_autochess_lobby.build(profiles.el2)
		_autochess_lobby.left.connect(_close_autochess)
		_autochess_lobby.begin.connect(_begin_autochess)
		_autochess_lobby.hero_changed.connect(func(id: String):
			if _autochess_screen != null and _autochess_lobby.visible: _autochess_screen.show_backdrop(id))
	if stage != null: stage.hide()
	_pause_battle_audio(true)
	_autochess_layer.show()
	for child: Node in get_children():
		if child is CanvasLayer and child.visible and child not in [_autochess_layer, options_layer, movie_layer, _fps_layer]:
			child.hide()
			_autochess_hidden.append(child)
	_autochess_screen_ready()
	if _autochess_screen.loaded_all:
		_autochess_lobby.open()
		_autochess_screen.show_backdrop(_autochess_lobby.hero)
		return
	# A loading screen first: everything is read and prepared once, so the
	# landing and the games after it play without pauses.
	_autochess_lobby.hide()
	_autochess_screen.loaded.connect(func():
		if _autochess_screen == null or not _autochess_layer.visible: return
		_autochess_lobby.open()
		_autochess_screen.show_backdrop(_autochess_lobby.hero), CONNECT_ONE_SHOT)
	_autochess_screen.load_everything()

## The screen doubles as the landing's backdrop: the chosen hero's field.
func _autochess_screen_ready() -> void:
	if _autochess_screen != null: return
	_autochess_screen = ELAutochessScreen.new()
	if twitch != null: _autochess_screen.adoptions = twitch.roster
	_autochess_layer.add_child(_autochess_screen)
	_autochess_layer.move_child(_autochess_screen, 0)
	_autochess_screen.path_tracing = path_tracing
	_autochess_screen.build(profiles.el2, settings.values)
	_autochess_screen.options_requested.connect(_open_settings)
	_autochess_screen.left.connect(func():
		_autochess_lobby.open()
		_autochess_screen.show_backdrop(_autochess_lobby.hero))

func _begin_autochess(game: ELAutochessMatch, seat: int, online: ELAutochessOnline) -> void:
	_autochess_screen_ready()
	_autochess_lobby.hide()
	# The volumes as they stand now (they may have changed since the screen was built).
	_autochess_screen.apply_volumes(settings.values)
	_autochess_screen.show_match(game, seat, online)

func _close_autochess(to_menu := true) -> void:
	# The screen stays, with everything it loaded, for the next visit.
	if _autochess_screen != null: _autochess_screen.suspend()
	if _autochess_layer != null: _autochess_layer.hide()
	for layer: CanvasLayer in _autochess_hidden:
		if is_instance_valid(layer): layer.show()
	_autochess_hidden.clear()
	if stage != null:
		stage.show()
		camera.current = true
		if path_tracing != null and is_instance_valid(arena): path_tracing.attach(stage, arena, camera, effects)
	_pause_battle_audio(false)
	if to_menu: _show_front_menu()

## Draft Arena owns its run; each encounter uses the ordinary duel engine.
func _open_arena() -> void:
	if not profiles.has("el2"): return
	_hide_front_menu()
	if _arena_screen != null and (_arena_screen.profile != profiles.el2 or _arena_screen.profile_generation != profiles.el2.generation or not _arena_screen.uses_current_language()):
		_arena_layer.hide()
		_arena_layer.queue_free()
		_arena_screen = null
	if _arena_screen == null:
		_arena_layer = CanvasLayer.new()
		_arena_layer.layer = 5
		add_child(_arena_layer)
		_arena_screen = ELArenaScreen.new()
		_arena_screen.hide()
		_arena_layer.add_child(_arena_screen)
		_arena_screen.build(profiles.el2)
		_arena_screen.started.connect(_new_arena)
		_arena_screen.resumed.connect(_resume_arena)
		_arena_screen.hero_chosen.connect(_arena_hero)
		_arena_screen.card_picked.connect(_arena_pick)
		_arena_screen.loadout_picked.connect(_arena_loadout)
		_arena_screen.battle_requested.connect(_start_arena_battle)
		_arena_screen.continued.connect(_arena_continue)
		_arena_screen.retired.connect(_arena_retire)
		_arena_screen.save_retried.connect(_retry_arena_save)
		_arena_screen.left.connect(func(): _show_front_menu())
	# A saved run opens directly, as its Resume button did; the landing page
	# is only for starting a run (or when the save cannot be read).
	if arena_run == null and _arena_save_error.is_empty() and ELArenaRun.has_save():
		var saved := ELArenaRun.new()
		if saved.restore(profiles.el2):
			arena_run = saved
			_show_arena()
			if arena_run.phase == "battle": _start_arena_battle()
			return
		_show_arena()
		_arena_screen.message(saved.error)
		return
	_show_arena()

func _new_arena(run_seed: int, rules: int, level: int) -> void:
	if not _arena_save_error.is_empty():
		_arena_screen.message(_arena_save_error)
		return
	var next := ELArenaRun.new()
	if run_seed < 0: run_seed = randi() & 0x7fffffff
	if not next.create(profiles.el2, run_seed, rules, Vector2i.ONE * level) or not next.persist():
		_arena_screen.message(next.error)
		return
	arena_run = next
	_arena_battle = null
	_show_arena()

func _resume_arena() -> void:
	var saved := ELArenaRun.new()
	if not saved.restore(profiles.el2):
		_arena_screen.message(saved.error)
		return
	arena_run = saved
	_arena_save_error = ""
	if arena_run.phase == "battle": _start_arena_battle()
	else: _show_arena()

func _arena_hero(faction: String) -> void:
	if arena_run == null or not _arena_save_error.is_empty(): return
	var ok := arena_run.choose_hero(faction)
	var failure := arena_run.error
	_show_arena()
	if not ok: _arena_screen.message(failure)

func _arena_pick(index: int) -> void:
	if arena_run == null or not _arena_save_error.is_empty(): return
	var ok := arena_run.pick(index)
	var failure := arena_run.error
	_show_arena()
	if not ok: _arena_screen.message(failure)

func _arena_loadout(index: int) -> void:
	if arena_run == null or not _arena_save_error.is_empty(): return
	var ok := arena_run.choose_loadout(index)
	var failure := arena_run.error
	_show_arena()
	if not ok: _arena_screen.message(failure)

func _arena_continue() -> void:
	if arena_run == null or not _arena_save_error.is_empty(): return
	var ok := arena_run.continue_run()
	var failure := arena_run.error
	_show_arena()
	if not ok: _arena_screen.message(failure)
	# The result's one button also enters the next duel.
	else: _start_arena_battle()

func _arena_retire() -> void:
	if arena_run == null or not _arena_save_error.is_empty(): return
	var ok := arena_run.retire()
	var failure := arena_run.error
	if ok: _arena_battle = null
	_show_arena()
	if not ok: _arena_screen.message(failure)

func _show_arena() -> void:
	if _arena_screen == null: return
	_arena_screen.show_run(arena_run, _arena_save_error)
	_pause_battle_audio(true)
	_arena_screen.apply_volumes(settings.values)
	_arena_screen.show()
	if menu != null: menu.hide()
	if esc_menu != null: esc_menu.hide()

func _start_arena_battle() -> void:
	if arena_run == null or not _arena_save_error.is_empty(): return
	var battle := arena_run.build_battle()
	if battle == null:
		_arena_screen.message(arena_run.error)
		return
	_arena_battle = battle
	if battle.phase == ELDuel.Phase.FINISHED:
		_finish_arena_battle()
		return
	_arena_screen.hide()
	demo = false
	mode_select.select(0)
	battle.smart_sides.assign([1])
	_start("el2", {}, battle)
	_pause_battle_audio(false)
	var battle_id := battle.get_instance_id()
	battle.changed.connect(_save_arena_battle.bind(battle_id), CONNECT_DEFERRED)
	_save_arena_battle(battle_id)

func _save_arena_battle(battle_id: int) -> void:
	if _arena_battle == null or arena_run == null or arena_run.phase != "battle" or _arena_battle.get_instance_id() != battle_id: return
	if not arena_run.save_battle(_arena_battle):
		_arena_save_error = arena_run.error
		# Stop advancing before another action can outrun a failed checkpoint.
		_show_arena()

func _finish_arena_battle() -> void:
	if _arena_battle == null or arena_run == null: return
	if not arena_run.resolve_battle(_arena_battle):
		_arena_save_error = arena_run.error
		_show_arena()
		return
	_arena_battle = null
	_arena_save_error = ""
	_set_auto(false)
	_show_arena()

func _retry_arena_save() -> void:
	if arena_run == null: return
	if _arena_battle != null and _arena_battle.phase == ELDuel.Phase.FINISHED:
		_finish_arena_battle()
		return
	var ok := arena_run.save_battle(_arena_battle) if _arena_battle != null else arena_run.persist()
	if not ok:
		_arena_save_error = arena_run.error
		_show_arena()
		return
	_arena_save_error = ""
	if _arena_battle != null:
		_arena_screen.hide()
		_pause_battle_audio(false)
		_refresh()
	else: _show_arena()

func _open_expedition() -> void:
	if not profiles.has("el2"): return
	_hide_front_menu()
	if _expedition_screen == null:
		_expedition_layer = CanvasLayer.new()
		_expedition_layer.layer = 5
		add_child(_expedition_layer)
		_expedition_screen = ELExpeditionScreen.new()
		_expedition_layer.add_child(_expedition_screen)
		_expedition_screen.build(profiles.el2)
		_expedition_rivals = ELExpeditionRivals.new()
		_expedition_rivals.profile = profiles.el2
		_expedition_layer.add_child(_expedition_rivals)
		_expedition_screen.rivals = _expedition_rivals
		_expedition_screen.started.connect(_new_expedition)
		_expedition_screen.resumed.connect(_resume_expedition)
		_expedition_screen.node_chosen.connect(_expedition_node)
		_expedition_screen.choice_made.connect(_expedition_choice)
		_expedition_screen.save_retried.connect(_retry_expedition_save)
		_expedition_screen.retried.connect(_retry_expedition)
		_expedition_screen.daily_started.connect(_new_daily_expedition)
		_expedition_screen.left.connect(func(): _show_front_menu())
		_expedition_screen.set_aside.connect(_set_expedition_aside)
	_show_expedition()

func _new_expedition(preset: String, run_seed := ELExpeditionScreen.RANDOM_SEED, difficulty := "standard") -> void:
	var next := ELExpeditionRun.new()
	if run_seed == ELExpeditionScreen.RANDOM_SEED: run_seed = randi() & 0x7fffffff
	if not next.create(profiles.el2, preset, run_seed, ELExpeditionRun.SAVE_VERSION, difficulty, ELExpeditionLegacy.waiting(profiles.el2)):
		_expedition_screen.message(next.error)
		return
	_store_new_expedition(next)

func _retry_expedition() -> void:
	if expedition_run == null or not _expedition_save_error.is_empty(): return
	var next := expedition_run.retry(ELExpeditionLegacy.waiting(profiles.el2))
	if next != null: _store_new_expedition(next)

func _new_daily_expedition(date: String) -> void:
	var next := ELExpeditionDaily.create(profiles.el2, date)
	if next != null: _store_new_expedition(next)

func _store_new_expedition(next: ELExpeditionRun) -> void:
	if not next.persist():
		if expedition_run != null: _show_expedition()
		_expedition_screen.message(next.error)
		return
	expedition_run = next
	_show_expedition()

func _resume_expedition() -> void:
	var saved := ELExpeditionRun.new()
	if not saved.restore(profiles.el2):
		_expedition_screen.message(saved.error)
		return
	expedition_run = saved
	if expedition_run.phase == "battle": _start_expedition_battle()
	else: _show_expedition()

## Esc on the road: the start page of the Expedition, not the main menu.
func _set_expedition_aside() -> void:
	if expedition_run == null or _expedition_battle != null: return
	if not _save_expedition_before_exit(): return
	expedition_run = null
	_show_expedition()

func _expedition_node(id: String) -> void:
	if expedition_run == null or not _expedition_save_error.is_empty(): return
	var previous := expedition_run.snapshot()
	if expedition_run.choose_node(id) and _expedition_checkpoint(previous) and expedition_run.phase == "battle":
		_start_expedition_battle()

func _expedition_choice(id: String) -> void:
	if expedition_run == null or not _expedition_save_error.is_empty(): return
	var previous := expedition_run.snapshot()
	if expedition_run.choose(id) and _expedition_checkpoint(previous) and expedition_run.phase == "battle":
		_start_expedition_battle()

func _show_expedition() -> void:
	ELCrashReport.where("expedition")
	_expedition_screen.show_run(expedition_run, _expedition_save_error)
	_expedition_screen.show()
	if expedition_run == null or not ELExpeditionLegacy.outbox().is_empty(): _expedition_rivals.refresh(_expedition_screen.trial())
	_pause_battle_audio(true)
	if expedition_run != null and expedition_run.refined() and not _expedition_save_error.is_empty():
		if menu != null: menu.hide()
		if esc_menu != null: esc_menu.hide()

func _expedition_checkpoint(previous: Dictionary = {}) -> bool:
	var saved := expedition_run.persist()
	var opened: Array[String] = []
	if saved:
		ELExpeditionTrials.note(expedition_run)
		opened = ELExpeditionTrials.note_act(expedition_run)
		ELExpeditionLegacy.note(expedition_run)
	var failure := expedition_run.error
	# A room choice must be durable before proceeding. A settled duel has
	# already happened, so retain its result and offer a save retry instead.
	var reverted := not saved and not previous.is_empty() and expedition_run.restore_snapshot(profiles.el2, previous)
	_expedition_save_error = "" if saved or reverted else failure
	_show_expedition()
	if reverted: _expedition_screen.message(failure)
	elif not opened.is_empty(): _expedition_screen.message(ELExpeditionBooks.news(profiles.el2, opened))
	return saved

func _start_expedition_battle(fresh := false) -> void:
	if expedition_run != null and expedition_run.refined() and not _expedition_save_error.is_empty(): return
	var battle := expedition_run.build_battle(fresh)
	if battle == null:
		_expedition_screen.message(expedition_run.error)
		return
	_expedition_battle = battle
	if battle.phase == ELDuel.Phase.FINISHED:
		_finish_expedition_battle()
		return
	_expedition_screen.hide()
	demo = false
	mode_select.select(0)
	_start("el2", {}, battle)
	var battle_id := battle.get_instance_id()
	battle.changed.connect(_save_expedition_battle.bind(battle_id), CONNECT_DEFERRED)
	_save_expedition_battle(battle_id)

func _save_expedition_battle(battle_id: int) -> void:
	if _expedition_battle == null or expedition_run == null or _expedition_battle.get_instance_id() != battle_id: return
	if not expedition_run.save_battle(_expedition_battle):
		if expedition_run.refined():
			_expedition_save_error = expedition_run.error
			# The live duel is newer than its durable checkpoint. Keep it intact
			# and block further commands until that same state can be saved.
			_show_expedition()
		else: _notice(expedition_run.error)

func _retry_expedition_save() -> void:
	if expedition_run == null: return
	if not expedition_run.refined():
		_expedition_checkpoint()
		return
	if _expedition_battle != null:
		if not expedition_run.save_battle(_expedition_battle):
			_expedition_save_error = expedition_run.error
			_show_expedition()
			return
		_expedition_save_error = ""
		if _expedition_battle.phase == ELDuel.Phase.FINISHED:
			_finish_expedition_battle()
			return
		_expedition_screen.hide()
		_pause_battle_audio(false)
		_refresh()
	elif _expedition_checkpoint() and expedition_run.phase == "battle":
		_start_expedition_battle()

## A menu/quit must never discard a v11 action or settled result that has not
## reached disk. Finished duels can be saved intact and settled after Resume.
func _save_expedition_before_exit() -> bool:
	if expedition_run == null or not expedition_run.refined(): return true
	var saved := expedition_run.save_battle(_expedition_battle) if _expedition_battle != null else expedition_run.persist()
	if not saved:
		_expedition_save_error = expedition_run.error
		_show_expedition()
		return false
	_expedition_save_error = ""
	return true

func _quit_after_expedition_save() -> void:
	if _save_expedition_before_exit(): ELAudio.quiet_quit(get_tree())

func _finish_expedition_battle() -> void:
	if expedition_run != null and expedition_run.refined():
		if _expedition_battle == null: return
		if not _expedition_save_error.is_empty():
			_show_expedition()
			return
		if not expedition_run.resolve_battle(_expedition_battle):
			_expedition_save_error = expedition_run.error
			_show_expedition()
			return
		_expedition_battle = null
		_expedition_checkpoint()
		return
	var battle := _expedition_battle
	_expedition_battle = null
	if expedition_run.resolve_battle(battle): _expedition_checkpoint()
	else:
		_show_expedition()
		_expedition_screen.message(expedition_run.error)

# --- Original Duel mode match ------------------------------------------------

## Opens the original Duel screen (the remake practice setup when the
## edition's front-end art is missing).
func _open_duel_screen(hot_seat := false) -> void:
	if _campaign_battle() != null:
		_notice("Finish or surrender the campaign battle first.")
		return
	if not _show_front_menu():
		_open_setup()
		return
	# After a hot-seat duel: the hot-seat Duel screen for player 1.
	if hot_seat: front_menu.duel_ui.start_hot_seat()
	else: front_menu.show_screen("duel")

func _open_allods(lobby := false) -> void:
	if _campaign_battle() != null or network_duel != null or strategic_session != null: return
	if allods == null:
		allods = ELAllodsSession.new()
		add_child(allods)
	if lobby: allods.open_lobby(profiles[front_menu.edition])
	else: allods.open(profiles[front_menu.edition])

const NEEDS_ISLANDS := "This duel needs Evil Islands. Switch it on in the main menu."

## The usual loading screen until the Allods cards and heroes of `edition`'s
## duels are photographed; the Duel screen has started that already.
func _allods_pictures(edition: String) -> void:
	var source: ELProfile = profiles[edition]
	var books := ELAllodsProfile.for_duels(source)
	if books == null or books.photographed() or DisplayServer.get_name() == "headless": return
	var cover := _loading_cover(source)
	var caption := _label("", 22, Color("ffe5b8"))
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.add_theme_constant_override("outline_size", 6)
	caption.add_theme_color_override("font_outline_color", Color("130902dc"))
	cover.panel.add_child(caption)
	caption.set_anchors_and_offsets_preset(Control.PRESET_HCENTER_WIDE)
	caption.anchor_top = 0.66
	caption.anchor_bottom = 0.66
	var progress := func(done: int, total: int):
		caption.text = ELAllodsText.say("Preparing portraits   %d / %d", books.russian) % [done + 1, total]
		cover.panel.show_progress(float(done + 1) / total, false)
	if front_menu != null and front_menu.profile == source:
		front_menu.duel_ui.find_books()
		await front_menu.duel_ui.photograph(progress)
	else:
		await ELAllodsStudio.prepare(self, books, progress)
		books._icons.clear()
	cover.hide()
	cover.queue_free()

## The menus take the pictures before a battle. One that begins without them
## (from a script or over the network) gets them while it runs, heroes first.
func _fill_allods_pictures() -> void:
	var books := profile as ELAllodsProfile
	var shown := duel
	var fill := func(_done := 0, _total := 0):
		if duel != shown: return
		for side in 2:
			if portraits[side].texture == null and int(portraits[side].get_meta("face", -1)) >= 0: portraits[side].texture = books.portrait(portraits[side].get_meta("face"))
	if not await ELAllodsStudio.prepare(self, books, fill): return
	books._icons.clear()
	fill.call()
	if duel == shown: _refresh()

func _allods_match(wanted: ELDuelMatch) -> bool:
	return wanted.presets.any(func(preset: Dictionary) -> bool: return preset.get("faction") == ELAllodsProfile.COLOR)

func _begin_duel_match(started: ELDuelMatch) -> void:
	if _allods_match(started): await _allods_pictures(started.edition)
	duel_match = started
	# The second game records every round of a Duel mode match.
	match_recording = ELDuelRecording.new() if started.edition == "el2" else null
	# The report opens only at a match's start, when the option is on.
	_drop_duel_report()
	if bool(settings.values.get("visual_log", false)): duel_report = ELDuelReport.new()
	demo = false
	mode_select.select(0)
	_hide_front_menu()
	_play_match_round()

## Every round is a fresh battle from the same presets; its first attacker
## is the round's own coin flip (ELDuelMatch.round_first_side).
## A retry can supply a new battle seed and a new first attacker (0 or 1) for
## the current round.
func _play_match_round(battle_seed := -1, first_side := -1) -> void:
	var edition := duel_match.edition
	hot_side = -1
	hot_pending = false
	hot_views = [[], []]
	match_round_recorded = false
	match_clock = 0.0
	match_result_shown = false
	var previous := duel
	_match_starting = true
	if battle_seed < 0: battle_seed = (duel_match.seed_value + duel_match.played * 0x39) & 0x7fffffff
	# The Allods tables are built on the card balance this battle will have.
	if edition == "el1" and _allods_match(duel_match): _use_second_balance()
	var source := ELAllodsProfile.for_players(profiles[edition], duel_match.presets)
	if allods: allods.tray.hide()
	var options := duel_match.round_options(source if source != null else profiles[edition])
	if first_side in [0, 1]: options.first_side = first_side
	_start(edition, options, null, battle_seed)
	_match_starting = false
	if match_recording != null and duel != null and duel != previous:
		match_recording.track(duel, battle_seed)
		if duel_match.played == 0: _label_recording()
	if duel_report != null and duel != null and duel != previous:
		if duel_match.played == 0: duel_report.open(source, duel_match, duel, _match_names())
		duel_report.round_start(duel_match.played + 1, duel)
	_first_tutorial_battle()
	if duel == null or duel == previous:
		duel_match = null
		_open_duel_screen()

func _match_names() -> Array:
	if duel_match.hot_seat: return duel_match.names.duplicate()
	return [String(duel_match.presets[0].get("name", "")), String(duel_match.presets[1].get("name", ""))]

## Records a finished round once, then shows its result after a short pause.
func _watch_match_round(delta: float) -> void:
	if not match_round_recorded:
		match_round_recorded = true
		match_clock = 0.0
		match_result_shown = false
		duel_match.record(duel.winner)
		ELHallOfFame.record_duel(profile, duel_match, _match_names())
		if match_recording != null: match_recording.finish_round(duel)
		if duel_report != null:
			duel_report.round_end(duel.winner)
			if duel_match.finished(): _finish_duel_report()
		_refresh()
		return
	if front_menu != null and front_menu.is_visible_in_tree(): return
	var single := duel_match.rounds < 2 and duel_match.edition != "el2"
	# The second game shows the round result after every round.
	if not single and front_menu == null: return
	match_clock += delta
	# The result follows the end of the battle (the winner's clip), and
	# never sooner than the remake's short pause. A single first-game battle
	# ends the original way (GameOver): back to the Duel screen by itself.
	if match_clock >= ROUND_RESULT_DELAY and ending_over() and not match_result_shown:
		match_result_shown = true
		if single: _continue_match()
		else: _show_round_result()

func _show_round_result() -> void:
	if duel_match == null or not match_round_recorded: return
	if front_menu == null and not _show_front_menu(): return
	var last := 0 if duel.winner < 0 else (1 if duel.winner == 0 else -1)
	if duel_match.edition == "el2":
		front_menu.replay_ui.recording = match_recording
		front_menu.duel_ui.show_round(duel_match, _match_names(), last, duel_match.finished())
	elif duel_match.finished(): front_menu.duel_ui.show_result(duel_match, _match_names())
	else: front_menu.duel_ui.show_round(duel_match, _match_names(), last)
	_show_front_menu_layer()

## The sides of a local match whose players may change their deck between
## rounds: both in hot seat, else the player's; those with a reserve spell.
func _local_deck_sides() -> Array[int]:
	var sides: Array[int] = []
	if duel_match == null: return sides
	if duel_match == online.bot_match and online.bot_deck != null: return [0]
	for side: int in ([0, 1] if duel_match.hot_seat else [0]):
		if ELLocalRoundDeck.available(duel_match, side): sides.append(side)
	return sides

## OK on a round's result: as in the original, each player of this computer
## changes the deck on the round-end screen, one after the other, and then the
## next round begins (player report #501).
func _change_decks(sides: Array[int]) -> void:
	_hide_front_menu()
	if sides.is_empty(): return _begin_next_round()
	var host := _battle_host() if duel_match != null and duel_match.hot_seat else null
	if host == null: return _open_round_deck(sides)
	host.inform_hosted(_handover_text(sides[0]), _open_round_deck.bind(sides))
	options_layer.show()
	host.show()

func _open_round_deck(sides: Array[int]) -> void:
	_close_round_deck()
	var side := sides[0]
	var played: ELDuelMatch = duel_match if network_duel == null else network_duel.match_state
	if played == null: return
	var link: Object = network_duel
	if network_duel != null and network_duel.sealed_deck != null: link = network_duel.sealed_deck
	if link == null and duel_match == online.bot_match: link = online.bot_deck
	if link == null: link = ELLocalRoundDeck.new(profile, duel, duel_match, side)
	var title := str(played.names[side]) if played.hot_seat else str(played.presets[side].get("name", ""))
	if title.is_empty(): title = _side_name(side)
	var screen := ELRoundEndDuelView.new()
	if not screen.edit(profile, link, title, str(played.templates[side])):
		screen.free()
		return _begin_next_round()
	ui.add_child(screen)
	_round_deck = screen
	screen.accepted.connect(func():
		if sides.size() > 1: _open_round_deck(sides.slice(1))
		else: _begin_next_round())
	screen.surrendered.connect(func(): _ask_battle("T_MB_SURRENDER", func():
		if _round_deck == null: return
		_close_round_deck()
		_show_front_menu_layer()
		_duel_round_closed(false)))

func _begin_next_round() -> void:
	_close_round_deck()
	if network_duel != null: return network_duel.continue_round()
	if online.bot_match != null and online.bot_match == duel_match: online.bot_round()
	_play_match_round()

## Continue after a finished round (end button / Space): the result panel for
## a multi-round match, the Duel screen after a single-round duel.
func _continue_match() -> void:
	if duel_match == null: return
	if duel_match.rounds < 2 and duel_match.edition != "el2":
		var hot := duel_match.hot_seat
		duel_match = null
		_open_duel_screen(hot)
	else: _show_round_result()

func _duel_round_closed(proceed: bool) -> void:
	if network_duel != null and network_duel.match_state != null:
		if proceed and not network_duel.match_state.finished():
			var sides: Array[int] = []
			if _network_reserve(): sides.append(network_duel.local_side)
			_change_decks(sides)
		else:
			var arranged := not online.meeting.is_empty()
			if _show_front_menu(): front_menu.show_screen("mp_start")
			if arranged: online.back()
		return
	if duel_match == null: return
	if proceed and not duel_match.finished():
		_change_decks(_local_deck_sides())
		return
	# Second game: OK on the end-of-duel panel, then the match summary.
	if proceed and duel_match.edition == "el2" and front_menu.screen == "duel_round" and duel_match.rounds >= 2:
		front_menu.duel_ui.show_result(duel_match, _match_names())
		return
	if not proceed and not duel_match.finished() and duel_match == online.bot_match:
		online.bot_finished(true)
		duel_match = null
		if _show_front_menu(): front_menu.show_screen("mp_start")
		return online.back()
	if not proceed and not duel_match.finished():
		# Ending early still shows the summary of the rounds played.
		duel_match.rounds = maxi(duel_match.played, 1)
		_finish_duel_report()
		if duel_match.rounds >= 2:
			front_menu.duel_ui.show_result(duel_match, _match_names())
			return
	if online.bot_match == duel_match:
		if _show_front_menu(): front_menu.show_screen("mp_start")
		return
	var hot := duel_match.hot_seat
	duel_match = null
	_open_duel_screen(hot)

func _finish_duel_report() -> void:
	if duel_report != null and duel_match != null: duel_report.finish(duel_match)
	duel_report = null

func _drop_duel_report() -> void:
	if duel_report != null: duel_report.close()
	duel_report = null

## Surrender concedes only the current round.
func _surrender_round() -> void:
	menu.hide()
	if duel_match == null or duel == null or duel.phase == ELDuel.Phase.FINISHED:
		_notice("There is no Duel mode round in progress.")
		return
	# Hot seat: the player holding the screen concedes.
	var side := (hot_side if hot_side >= 0 else duel.active_side()) if _hot_seat() else 0
	if match_recording != null: match_recording.note_surrender(duel, side)
	duel.heroes[side].health = 0
	duel._check_winner()
	_refresh()

# --- Battle puzzles (remake) ----------------------------------------------------

func _in_puzzle() -> bool:
	return puzzle_mode != null and puzzle_mode.active()

func _puzzle_mode_ready() -> void:
	if puzzle_mode != null: return
	puzzle_mode = ELPuzzleMode.new()
	puzzle_mode.games = profiles
	add_child(puzzle_mode)
	puzzle_mode.play_requested.connect(_begin_puzzle)
	puzzle_mode.generated_requested.connect(_begin_generated_puzzle)
	puzzle_mode.left.connect(_leave_puzzles)
	puzzle_mode.keys_taken = func() -> bool: return (game_console != null and game_console.visible) or (options_layer != null and options_layer.visible)

## Main menu -> Puzzles: the list of the shown game's puzzles, over the menu.
func _open_puzzles() -> void:
	var edition := front_menu.edition if front_menu != null else (profile.id if profile != null else "")
	if not profiles.has(edition): return
	_puzzle_mode_ready()
	# Puzzles are made for each game's own balance.
	_use_second_balance(null, true)
	puzzle_mode.open_list(profiles[edition])

## A puzzle's position as a battle of its own: the player has the first
## hero, the computer defends, and ELPuzzleMode follows the turns.
func _begin_puzzle(index: int) -> void:
	if puzzle_mode == null or puzzle_mode.profile == null: return
	if _campaign_battle() != null:
		_notice("Finish or surrender the campaign battle first.")
		return
	var source := puzzle_mode.profile
	_use_second_balance(null, true)
	var attempt := ELPuzzles.Run.new()
	if not attempt.begin(source, index):
		_notice(attempt.error)
		return
	_start_puzzle_attempt(source, attempt)

## Generated challenges bypass the authored catalog. Retrying uses the
## exact checked snapshot, and completion never changes collection totals.
func _begin_generated_puzzle(entry: Dictionary) -> void:
	if puzzle_mode == null: return
	if _campaign_battle() != null:
		_notice("Finish or surrender the campaign battle first.")
		return
	var edition := String(entry.get("state", {}).get("profile", ""))
	if not profiles.has(edition):
		_notice("This challenge code needs a game that is not installed.")
		return
	var source: ELProfile = profiles[edition]
	_use_second_balance(null, true)
	var attempt := ELPuzzles.Run.new()
	if not attempt.begin_entry(source, entry, false):
		puzzle_mode.open_list(source)
		puzzle_mode._select_puzzle_tab(true)
		puzzle_mode._random_error(attempt.error)
		return
	_start_puzzle_attempt(source, attempt)

func _start_puzzle_attempt(source: ELProfile, attempt: ELPuzzles.Run) -> void:
	_hide_front_menu()
	demo = false
	mode_select.select(0)
	# The mode holds the attempt already, so the battle start keeps it.
	puzzle_mode.run = attempt
	_start(source.id, {}, attempt.duel)
	if duel != attempt.duel:
		puzzle_mode.close()
		return
	puzzle_mode.begin(source, attempt)
	_refresh()

## Leave on the strip, or Back on the list opened from the main menu.
func _leave_puzzles() -> void:
	_use_second_balance()
	ELRemakeText.use(_shown_profile())
	if front_menu != null and front_menu.is_visible_in_tree(): return
	if not _show_front_menu(): _open_setup()

## See `_debug_puzzle`.
func _open_debug_puzzle() -> void:
	await get_tree().create_timer(0.5).timeout
	if profile == null: return
	_puzzle_mode_ready()
	puzzle_mode.profile = profile
	if _debug_puzzle == "list": puzzle_mode.open_list(profile)
	else:
		_begin_puzzle(int(_debug_puzzle) - 1)
		if _debug_puzzle.ends_with("r") and _in_puzzle():
			puzzle_mode.run.outcome = "failed"
			puzzle_mode.run.reason = "turns"
		elif _debug_puzzle.ends_with("h") and _in_puzzle(): puzzle_mode.show_hint()

# --- Second-game combat tutorial ------------------------------------------------

## Tutorial screen -> Combat: the recorded battle in tutorial mode.
## The computer side replays its commands; only the awaited command is
## accepted from the player; each command's note is the panel text.
func _begin_combat_tutorial() -> void:
	if not profiles.has("el2"): return
	if _campaign_battle() != null:
		_notice("Finish or surrender the campaign battle first.")
		return
	var tutorial := ELCombatTutorial.new()
	var battle := ELDuel.new()
	if not tutorial.load_from(profiles.el2) or not tutorial.begin(battle):
		_notice(tutorial.error)
		return
	_hide_front_menu()
	demo = false
	mode_select.select(0)
	_start("el2", {}, battle)
	if duel != battle: return
	combat_tutorial = tutorial
	tutorial.note_changed.connect(func(): call_deferred("_tutorial_note"))
	tutorial.diverged.connect(func(message: String):
		_log(message)
		_notice(message))
	if tutorial_panel == null:
		tutorial_panel = ELCombatTutorialPanel.new()
		ui.add_child(tutorial_panel)
		tutorial_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		tutorial_panel.build(profiles.el2)
		tutorial_panel.close_requested.connect(_ask_quit_combat_tutorial)
		tutorial_quit = ConfirmationDialog.new()
		tutorial_quit.exclusive = true
		ui.add_child(tutorial_quit)
		tutorial_quit.confirmed.connect(_leave_combat_tutorial)
	tutorial_panel.show()
	_tutorial_note()

## The awaited command's note; "#d" also selects that spell.
func _tutorial_note() -> void:
	if combat_tutorial == null or tutorial_panel == null: return
	tutorial_panel.set_text(combat_tutorial.note_text())
	var index := combat_tutorial.preselected_index()
	if index >= 0 and not combat_tutorial.opponent_due() and duel.active_side() == 0:
		var card: String = duel.heroes[0].hand[index]
		if duel.target_kind(card) != "none" and not duel.variable_power(card): selection = index
	if duel.phase == ELDuel.Phase.FINISHED: _tutorial_result()
	_refresh()

## The original's round-result text for the local hero (T_RR_DUEL_*).
func _tutorial_result() -> void:
	var key := "T_RR_DUEL_WIN" if duel.winner == 0 else ("T_RR_DUEL_DRAW" if duel.winner < 0 else "T_RR_DUEL_LOSE")
	_notice(profiles.el2.text(key).strip_edges())

## Close button: T_COMBAT_TUTORIAL_QUIT confirmation.
func _ask_quit_combat_tutorial() -> void:
	if combat_tutorial == null: return
	tutorial_quit.dialog_text = profiles.el2.text(ELCombatTutorial.QUIT_TEXT)
	tutorial_quit.popup_centered()

## Leaving or finishing returns to the Tutorial screen.
func _leave_combat_tutorial() -> void:
	_close_combat_tutorial()
	if front_menu != null: front_menu.set_return_screen("tutorial")
	if not _show_front_menu(): _open_setup()

func _close_combat_tutorial() -> void:
	if combat_tutorial != null and duel == combat_tutorial.duel: duel.gate = null
	combat_tutorial = null
	if tutorial_panel != null: tutorial_panel.hide()
	if tutorial_quit != null: tutorial_quit.hide()

## Names and portraits the replay list shows: my hero, the enemy hero.
## The battle on screen for the report (ELCrashReport.battle_diagnostics).
func _battle_diagnostics() -> Dictionary:
	if duel == null or duel.phase == ELDuel.Phase.FINISHED: return {}
	var result := {"duel_ai": int(settings.values.get("duel_ai", 2)), "state": duel.snapshot()}
	if match_recording != null and match_recording.tracking(duel) and not match_recording.rounds.is_empty():
		var round: Dictionary = match_recording.rounds[-1]
		result.recording = {"edition": match_recording.edition, "local_side": match_recording.local_side, "seed": round.get("seed", 0),
			"options": round.get("options", {}), "actions": round.get("actions", [])}
	return result

func _label_recording() -> void:
	match_recording.label_heroes(duel, _match_names())

# --- Second-game duel replays ---------------------------------------------------

## Duel -> Replay -> Load: the recorded battle plays back with the original
## replay player panel; nothing else acts on it.
func _begin_replay(path: String) -> void:
	if not profiles.has("el2"): return
	if _campaign_battle() != null:
		_notice("Finish or surrender the campaign battle first.")
		return
	var player := ELDuelReplayPlayer.new()
	var battle: ELDuel = null
	if player.load_file(profiles.el2, path):
		if player.profile is ELAllodsProfile: await _allods_pictures("el2")
		battle = player.new_battle()
	if battle == null or not player.begin(battle):
		if front_menu != null and front_menu.is_visible_in_tree(): front_menu.duel_ui.show_message(player.error, Callable(), false, 300.0)
		else: _notice(player.error)
		return
	_hide_front_menu()
	demo = false
	mode_select.select(0)
	_start("el2", {}, battle)
	if duel != battle: return
	replay_player = player
	player.changed.connect(_replay_changed)
	player.diverged.connect(func(message: String):
		_log(message)
		_notice(message))
	if replay_panel == null:
		replay_panel = ELCombatTutorialPanel.new()
		replay_panel.name = "ReplayPanel"
		ui.add_child(replay_panel)
		replay_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		replay_panel.build(profiles.el2, true)
		replay_panel.close_requested.connect(_ask_quit_replay)
		replay_panel.play_toggled.connect(func(on: bool):
			if replay_player != null: replay_player.set_playing(on))
		replay_panel.rewind_requested.connect(_rewind_replay)
		replay_panel.inventory_requested.connect(func():
			if replay_player != null: _open_replay_inventory(replay_player.local_side()))
		replay_panel.comment_edited.connect(func(text: String):
			if replay_player != null and replay_player.set_comment(text): replay_panel.text_box.text = text)
		replay_panel.save_requested.connect(_save_replay_copy)
		replay_panel.comment_pause_toggled.connect(func(on: bool):
			if replay_player != null: replay_player.pause_at_comment = on)
		replay_panel.step_requested.connect(func(mode: int):
			if replay_player != null: replay_player.play_step(mode))
		replay_quit = ConfirmationDialog.new()
		replay_quit.exclusive = true
		ui.add_child(replay_quit)
		replay_quit.confirmed.connect(_leave_replay)
	player.pause_at_comment = bool(replay_panel.checked.get("TP_TextPause", false))
	replay_panel.editor = false
	replay_panel.set_text("")
	replay_panel.show()
	_replay_changed()

## Rewind (TP_Back): the same battle from its start, paused.
func _rewind_replay() -> void:
	if replay_player == null: return
	var battle := replay_player.new_battle()
	if not replay_player.begin(battle):
		_notice(replay_player.error)
		return
	_start("el2", {}, battle)
	_replay_changed()

func _replay_changed() -> void:
	if replay_player == null or replay_panel == null: return
	replay_panel.set_at_start(replay_player.index == 0 and replay_player.duel == duel)
	# The comment of the next command (recorded or written in the editor).
	replay_panel.set_text(replay_player.comment())
	replay_panel.set_editable(replay_player.error.is_empty() and not replay_player.done())
	replay_panel.set_checked("TP_Play", replay_player.playing)
	for mode in 3: replay_panel.set_checked("TP_Pause%dE" % (mode + 1), replay_player.playing and replay_player.step_mode == mode + 1)
	if replay_player.duel == duel and duel.phase == ELDuel.Phase.FINISHED:
		var key := "T_RR_DUEL_WIN" if duel.winner == replay_player.local_side() else ("T_RR_DUEL_DRAW" if duel.winner < 0 else "T_RR_DUEL_LOSE")
		_notice(profiles.el2.text(key).strip_edges())
	_refresh()

## Close (TP_Close / TP_CloseE): T_REPLAY_QUIT, then the Duel menu.
func _ask_quit_replay() -> void:
	if replay_player == null: return
	replay_player.set_playing(false)
	replay_quit.dialog_text = profiles.el2.text("T_REPLAY_QUIT").strip_edges()
	replay_quit.popup_centered()

func _leave_replay() -> void:
	_close_replay()
	if _show_front_menu(): front_menu.show_screen("duel_menu")
	else: _open_setup()

## Inventory (TP_Inventory): the first hero's round-end screen,
## read-only; its Close shows the second hero, whose Close returns to the
## replay. Playback stays paused meanwhile.
func _open_replay_inventory(side: int) -> void:
	_close_replay_inventory()
	if replay_player == null or duel != replay_player.duel or side > 1: return
	replay_player.set_playing(false)
	var labels: Array = replay_player.data.get("labels", [])
	var players: Array = replay_player.data.get("options", {}).get("players", [])
	var local := replay_player.local_side()
	var label := side ^ local
	var title := str(labels[label]) if label < labels.size() and not str(labels[label]).is_empty() else str(duel.heroes[side].template)
	var reserve: Dictionary = players[side].get("reserve", {}) if side < players.size() and players[side] is Dictionary else {}
	var screen := ELRoundEndDuelView.new()
	if not screen.build(profiles.el2, duel.heroes[side], reserve, title):
		screen.free()
		_notice("The original round-end screen art is unavailable.")
		return
	ui.add_child(screen)
	replay_inventory = screen
	replay_inventory_side = side
	screen.closed.connect(func():
		if side == local: _open_replay_inventory(1 - local)
		else: _close_replay_inventory())

## Save changes (TP_SaveE): the replay save screen over the battle, saving
## the replay with its edited comments under a chosen name.
func _save_replay_copy() -> void:
	if replay_player == null: return
	replay_player.set_playing(false)
	var host := _battle_host()
	if host == null: return
	options_layer.show()
	host.show()
	host.replay_ui.recording = replay_player.to_recording()
	host.open_hosted("replay_save", true)

func _close_replay_inventory() -> void:
	if replay_inventory != null: replay_inventory.queue_free()
	replay_inventory = null
	replay_inventory_side = -1

func _close_replay() -> void:
	_close_replay_inventory()
	if replay_player != null: replay_player.release()
	replay_player = null
	if replay_panel != null: replay_panel.hide()
	if replay_quit != null: replay_quit.hide()

# --- Second-game Esc menu --------------------------------------------------------

## Esc opens the original game menu once nothing is being chosen (a half-made
## choice is cancelled first). The first game's battle screen has no menu of its
## own: the original reaches Options only from the map panel's wrench (AdvPanel
## command 0x7c), so its battles open Options on the combat page, which holds
## Surrender, Save, Load and the exits.
func _wants_esc_menu() -> bool:
	if profile == null or profile.id not in ["el1", "el2"] or demo or _overlay_open(): return false
	# A won or lost map battle is on its way back to the map: Options opened
	# now would stay over the map.
	if duel != null and duel.phase == ELDuel.Phase.FINISHED and _campaign_battle() != null: return false
	return selection < 0 and exchange_target < 0 and selected_creature < 0 and ability_selection.is_empty()

func _open_game_menu() -> void:
	if profile == null: return
	if profile.id == "el1": _open_battle_options()
	elif esc_menu != null and esc_menu.visible: _close_esc_menu()
	else: _open_esc_menu()

func _open_esc_menu() -> void:
	if esc_menu == null or esc_menu.profile != profile:
		if esc_menu != null: esc_menu.queue_free()
		esc_menu = ELCombatEscMenu.new()
		if not esc_menu.build(profile):
			esc_menu.free()
			esc_menu = null
			_notice("The original Esc menu art is unavailable.")
			return
		ui.add_child(esc_menu)
		esc_menu.closed.connect(_close_esc_menu)
		esc_menu.surrender_requested.connect(_ask_surrender)
		esc_menu.load_requested.connect(_esc_load)
		esc_menu.encyclopaedia_requested.connect(func():
			var host := _battle_host()
			if host == null: return
			host.open_hosted("encyclopaedia", true)
			options_layer.show()
			host.show())
		esc_menu.options_requested.connect(_open_battle_options)
		esc_menu.exit_requested.connect(func(): _ask_battle("T_MB_QUIT_TO_MM", _esc_exit_to_menu))
		esc_menu.quit_requested.connect(func(): _ask_battle("T_MB_QUIT_TO_WIN", _quit_after_expedition_save))
		esc_menu.remake_menu_requested.connect(func():
			_close_esc_menu()
			menu.show())
	menu.hide()
	# Surrender is disabled while a replay plays.
	esc_menu.open(replay_player == null)
	_refresh()

func _close_esc_menu() -> void:
	if esc_menu != null: esc_menu.hide()
	_refresh()

## The original question box over the battle; OK runs `on_ok`.
func _ask_battle(key: String, on_ok: Callable, on_retry: Callable = Callable()) -> void:
	var host := _battle_host()
	if host == null: return
	host.ask_hosted(profile.text(key).strip_edges(), on_ok, on_retry)
	options_layer.show()
	host.show()

func _ask_surrender() -> void:
	var retry := Callable()
	if _can_retry_battle(): retry = _retry_battle
	_ask_battle("T_MB_SURRENDER", _esc_surrender, retry)

func _can_retry_battle() -> bool:
	if _arena_battle != null: return false
	# Evolved Expedition runs commit to each duel. Older checkpoints retain
	# their original restart behavior, and retrying a finished run is separate.
	if _expedition_battle != null and expedition_run != null and expedition_run.evolved(): return false
	if duel == null or duel.phase == ELDuel.Phase.FINISHED or demo or replay_player != null or combat_tutorial != null or network_duel != null or strategic_session != null: return false
	if _campaign_battle() != null: return not _encounter_start.is_empty()
	return duel_match != null or _expedition_battle != null or _practice_restart_seed >= 0 or duel is ELAllodsDuel

func _retry_battle() -> void:
	if not _can_retry_battle(): return
	_close_esc_menu()
	if _campaign_battle() != null:
		var checkpoint := _encounter_start
		var codec := ELAdventureSave.new()
		var restored := codec.decode(checkpoint, _chapter_profiles(checkpoint.get("scenario")))
		if restored.is_empty():
			_notice(codec.error)
			return
		var state: ELAdventureSession = restored.state
		# The map comes back as it was when the encounter began, but the
		# battle is dealt anew from the same setup with a fresh seed, so the
		# opening hands and later draws differ from the abandoned attempt.
		_redeal_encounter(restored.director.encounter)
		await _begin_campaign(state.map.profile.id, {"file_name": state.map.id, "script": state.script_name}, state.difficulty, restored)
		if _campaign_battle() != null and campaign_view.state == state:
			_encounter_start = checkpoint
	elif _expedition_battle != null:
		_start_expedition_battle(true)
	else:
		var battle_seed := randi() & 0x7fffffff
		while battle_seed == _practice_restart_seed:
			battle_seed = randi() & 0x7fffffff
		# A new coin flip for the first attacker, as a new practice battle
		# (ELDuelSetup) or Duel mode round takes one.
		var first := randi() & 1
		if duel is ELAllodsDuel and allods and duel_match == null:
			allods.retry(battle_seed, first)
			return
		if duel_match == null:
			var options := match_options.duplicate(true)
			options.first_side = first
			_start(profile.id, options, null, battle_seed)
			return
		if match_recording != null and match_recording.tracking(duel):
			match_recording.untrack()
			match_recording.rounds.pop_back()
		_play_match_round(battle_seed, first)

## Restarts a restored map encounter's battle from its own setup with a new
## seed, as a new battle takes a fresh random value. A few seeds are tried so
## the opening hands differ from the checkpoint's whenever the books allow it.
## The old battle stays if the setup cannot start again.
static func _redeal_encounter(encounter: ELAdventureEncounter) -> void:
	var old: ELDuel = encounter.battle if encounter != null else null
	if old == null: return
	var hands := old.heroes.map(func(hero: Dictionary) -> Array: return hero.hand)
	# The checkpoint's mission variables already hold what the battle scripts'
	# set-up wrote; running it again must not write them twice.
	var variables: ELLuaVM.Table = encounter.state.variables if encounter.state != null else null
	var kept: Dictionary = variables.values.duplicate() if variables != null else {}
	var chosen: ELDuel = null
	for attempt in 8:
		var next := ELAdventureEncounter.new_battle(old.profile)
		next.attach_session(encounter.state)
		# Who moves first is decided again as for a new battle: the home
		# terrain when it favours one side, otherwise the new seed's coin flip.
		var battle_seed := randi() & 0x7fff
		var options := old.setup
		var first := encounter.first_side_for(old.setup, battle_seed)
		if first != int(old.setup.get("first_side", 0)):
			options = old.setup.duplicate(true)
			options.first_side = first
		var started := next.start(old.profile, battle_seed, options)
		if variables != null and variables.values != kept:
			variables.values.clear()
			variables.values.merge(kept)
		if not started:
			if next.scripts != null: next.scripts.close()
			break
		if chosen != null and chosen.scripts != null: chosen.scripts.close()
		chosen = next
		if next.heroes.map(func(hero: Dictionary) -> Array: return hero.hand) != hands: break
	if chosen == null: return
	if old.scripts != null: old.scripts.close()
	encounter.battle = chosen

func _esc_surrender() -> void:
	_close_esc_menu()
	if network_duel != null or _expedition_battle != null or _arena_battle != null or _campaign_battle() != null or duel_match != null: _surrender_battle()
	elif duel != null and duel.phase != ELDuel.Phase.FINISHED and replay_player == null and combat_tutorial == null:
		# A practice battle: the player's side concedes.
		duel.heroes[0].health = 0
		duel._check_winner()
		_refresh()

## Load: the save list of the running kind of game (campaign or single mission).
func _esc_load() -> void:
	if _arena_battle != null:
		_notice("Resume the Arena run from Draft Arena on the main menu.")
		return
	if strategic_session != null:
		_notice("Leave the network match before loading.")
		return
	if _expedition_battle != null:
		_notice("Resume the expedition from the main menu.")
		return
	if network_duel != null:
		_notice("Leave the network duel before loading a save.")
		return
	var host := _battle_host()
	if host == null: return
	var kind := ELSaveSlots.kind_of(campaign_view.state) if campaign_view != null else ELSaveSlots.KIND_SINGLE
	host.open_hosted("load_game", true, kind)
	options_layer.show()
	host.show()

func _esc_exit_to_menu() -> void:
	_close_esc_menu()
	if campaign_view != null:
		_leave_campaign()
		return
	_close_combat_tutorial()
	_close_replay()
	if puzzle_mode != null: puzzle_mode.close()
	duel_match = null
	# Which original quit paths write the result block is unconfirmed: the report stops.
	_drop_duel_report()
	_set_auto(false)
	_show_front_menu()
