class_name ELFrontMenu
extends Control
## Original front-end screens (main menu, sub-menus, campaign choice, mission
## briefing / campaign map) composed from the mounted CutParts, Controls and
## text registries. The 1024x768 design is scaled uniformly to the window and
## letterboxed, so the original 4:3 art is never stretched.
signal duel_requested
signal allods_requested
signal campaign_requested(edition: String, scenario: Dictionary, difficulty: int)
signal load_requested
## Load game -> Single (first game): resume the single-mission save.
signal single_load_requested
## A campaign save chosen on a load list (ELSaveSlots row).
signal slot_load_requested(row: Dictionary)
## Hosted over a running game: the save chosen on the load list (after the
## T_MB_LOAD_GAME question); the screen has already closed.
signal slot_chosen(row: Dictionary)
## The Options screen closed: OK (true) or Cancel, and the command button
## pressed ("GOSave", "GOLoad", "GOMenu", "GOQuit", "Surrender" or "").
signal options_closed(applied: bool, command: String)
## Options volume sliders moved (or Cancel restored them): the host applies
## the music and effects volumes of `values` at once.
signal settings_previewed(values: Dictionary)
signal quit_requested
signal edition_requested(edition: String)
## The game choice's missing game: the host offers to add its files.
signal content_requested(edition: String)
## Duel screen Start: the match is begun (presets resolved); the view plays its rounds.
signal duel_match_requested(match: ELDuelMatch)
signal expedition_requested
signal arena_requested
signal autochess_requested
## Remake: the battle puzzles of the shown game (ELPuzzleMode).
signal puzzles_requested
signal network_requested(lan: bool)
signal rated_requested
signal strategy_requested(lan: bool)
## Round-result / duel-summary OK and Cancel.
signal duel_round_closed(proceed: bool)
## Tutorial -> Combat: the combat tutorial replay (second game).
signal combat_tutorial_requested
## Duel -> Replay -> Load: the chosen replay file plays back (second game).
signal replay_requested(path: String)
## A hosted screen (open_hosted) was left with OK, Close or Esc.
signal hosted_closed
## The menu's own music took over the sound (true) or gave it back (false):
## the host pauses whatever plays behind an opaque menu screen.
signal music_owner_changed(owned: bool)

## The developer console owns its shortcuts even when a front-end page covers play.
var console_captures: Callable

const DESIGN := Vector2(1024, 768)
const DIAMANDA_STAGE := preload("res://src/render/diamanda_menu_stage.gd")
var _diamanda_stage: Control
## A model file that could not be read: the original picture stays.
var _diamanda_unreadable := ""
const INK := Color("e6dcc0")
const INK_HOVER := Color("fff4d6")
const INK_DISABLED := Color("8a8478")
const TITLE_INK := Color("d9cba6")
const BODY_INK := Color("d8d2c0")
## Original front-end text colours: cream-gold headers and legend text, and
## the darker values of the first game's mission description.
const GOLD_INK := Color("d6bb88")
const VALUE_INK := Color("998c68")
const UNAVAILABLE := "Not available in the remake yet."
## OK action of the open inform_hosted box (none while a question is open).
var _inform_ok: Callable
## Screens built by ELMissionLoadScreen (SaveMissionScreen in its modes).
const SAVE_SCREENS := ["load_mission", "load_campaign", "load_strategy", "save_game", "load_game"]
const NO_REPLAYS := "Replays are not supported in the remake yet."
## The original master-server services are unavailable.
const NO_NETWORK := "This multiplayer mode is unavailable."
const NETWORK_CONTROLS := ["MSGameSpy", "MSGameSpyS", "MM_MP_MasterServBtn"]
## Screens built by ELReplayScreen (second game).
const REPLAY_SCREENS := ["replay_load", "replay_save"]
## Screen definitions per edition. "art" is the CutParts control group drawn as
## the background; "under" adds another group beneath it; "buttons" are the
## stacked text buttons in their registry order.
const SCREENS := {
	"el1": {
		"main": {"art": "MainMenu1", "buttons": ["NewGameButton", "LoadGameButton", "OptionsButton", "HallOfFameButton", "CreditsButton", "QuitButton"]},
		"new": {"art": "NewGame", "buttons": ["DuelButton", "CampaignButton", "SingleButton", "MultiplayerButton", "BackButton"], "back": "main"},
		"load": {"art": "LoadGame", "buttons": ["LGCampaign", "LGSingle", "LGBack"], "back": "main"},
		"campaigns": {"art": "SelectCampaign", "back": "new"},
		# Blazon choice over the campaign or Single panel frame.
		"blazon": {"art": "CISelectBlazon", "under": "SelectCampaign", "back": "campaigns"},
		"blazon_single": {"art": "CISelectBlazon", "under": "SelectMission", "back": "single"},
		# Campaign branch choice between chapters (no back).
		"branch": {"art": "SelectCampaignBranch"},
		"legend": {"art": "CampaignText", "under": "SelectCampaign", "back": "campaigns"},
		"mission": {"art": "CampaignInfo", "back": "campaigns"},
		"duel": {"art": "Duel", "exclude": ["Type2"], "back": "new"},
		# New game -> Multiplayer offers Duel and Strategy. The Duel connection
		# menu also opens the local Duel screen through Hot seat.
		"mp_type": {"art": "MultiplayerSelectType", "buttons": ["MSTDuel", "MSTStrategy", "MSTBack"], "back": "new"},
		"mp_start": {"art": "MultiplayerStart", "buttons": ["MSTCPIP", "MSLAN", "MSGameSpy", "MSHotSeat", "MSBack"], "back": "mp_type"},
		"mp_start_strategy": {"art": "MultiplayerStartStrategy", "buttons": ["MSTCPIPS", "MSLANS", "MSGameSpyS", "MSBackS"], "back": "mp_type"},
		"single": {"art": "SelectMission", "back": "new"},
		# Load game -> Campaign / Single: SaveMissionScreen in load mode.
		"load_campaign": {"art": "SaveMissionScreen", "back": "load"},
		"load_mission": {"art": "SaveMissionScreen", "back": "load"},
		"load_strategy": {"art": "SaveMissionScreen", "back": "mp_start_strategy"},
		# Hosted over a running game (adventure Options column Save / Load).
		"save_game": {"art": "SaveMissionScreen", "back": "main"},
		"load_game": {"art": "SaveMissionScreen", "back": "main"},
		# A message box alone over a running game (quick load question).
		"question": {"art": "", "back": "main", "overlay": true},
		"duel_editor": {"art": "EditHero", "back": "duel"},
		"duel_round": {"art": "RoundResult", "overlay": true},
		"duel_result": {"art": "", "overlay": true},
		"hall_of_fame": {"art": "HallOfFame", "back": "main"},
		"credits": {"art": "", "back": "main"},
		"options": {"art": "Options", "back": "main"},
		# Mission objectives over the map (Options GOInfo); Esc goes back.
		"objectives": {"art": "Objectives", "back": "main", "overlay": true},
	},
	"el2": {
		"main": {"art": "MM_MainMenuA6", "buttons": ["MM_SingleBtn", "MM_MultiplayerBtn", "MM_OptionsBtn", "MM_EncBtn", "MM_CreditsBtn", "MM_QuitBtn"]},
		"single": {"art": "MM_SingleGameScreenA6", "buttons": ["MM_SG_TutorialBtn", "MM_SG_DuelBtn", "MM_SG_CampaignBtn", "MM_SG_MissionBtn", "MM_SG_BackBtn"], "back": "main"},
		# The registry also lists MM_C_HOFBtn (no command); the original page
		# shows only New / Load / Back, so it is left out.
		"campaign_menu": {"art": "MM_CampaignScreenA6", "buttons": ["MM_C_NewBtn", "MM_C_LoadBtn", "MM_C_BackBtn"], "back": "single"},
		# CMMMissionScreen: New, Load, Back, Hall of Fame (scenario table).
		"mission_menu": {"art": "MM_MissionScreenA6", "buttons": ["MM_M_NewBtn", "MM_M_LoadBtn", "MM_M_BackBtn", "MM_M_HOFBtn"], "back": "single"},
		"hall_of_fame": {"art": "HallOfFame", "back": "mission_menu"},
		# Mission -> New: Select Mission replaces the menu screens.
		"select_mission": {"art": "SelectMission", "back": "mission_menu"},
		# Mission -> Load (mode 1): the save list over the Mission screen.
		"load_mission": {"art": "SaveMissionScreen", "under": "MM_MissionScreenA6", "back": "mission_menu"},
		# Campaign -> Load (mode 0): the campaign save list.
		"load_campaign": {"art": "SaveMissionScreen", "under": "MM_CampaignScreenA6", "back": "campaign_menu"},
		# Hosted over a running game (Esc menu Save / Load).
		"save_game": {"art": "SaveMissionScreen", "back": "main"},
		"load_game": {"art": "SaveMissionScreen", "back": "main"},
		"question": {"art": "", "back": "main", "overlay": true},
		# CMMTutorialScreen: adventure tutorial, combat tutorial replay, back.
		"tutorial": {"art": "MM_TutorialScreenA6", "buttons": ["MM_Tut_Adventure", "MM_Tut_Combat", "MM_Tut_BackBtn"], "back": "single"},
		"campaigns": {"art": "SelectCampaign", "exclude": ["Type2"], "back": "campaign_menu"},
		"legend": {"art": "CampaignText", "under": "MM_CampaignScreenA6", "back": "campaigns"},
		"map": {"art": "GlobalMapA6", "under": "MM_CampaignScreenA6", "back": "campaigns"},
		"duel_menu": {"art": "MM_DuelScreenA6", "buttons": ["MM_D_NewBtn", "MM_D_ReplayBtn", "MM_D_BackBtn"], "back": "single"},
		# Main -> Multiplayer opens the connection menu directly: Internet / LAN /
		# Master server / Hot seat / Back (the registry's
		# MM_MultiplayerScreenA6 page is not shown). Hot seat opens the Duel screen.
		"mp_start": {"art": "MultiplayerStart", "buttons": ["MSTCPIP", "MSLAN", "MSGameSpy", "MSHotSeat", "MSBack"], "back": "main"},
		"duel": {"art": "Duel", "exclude": ["Type2"], "back": "duel_menu"},
		# CReplayScreen: Duel -> Replay (load, Type3 art) and the final round
		# result's Save duel replay (save, Type4 art, over the battle).
		"replay_load": {"art": "ReplayScreen", "exclude": ["Type4"], "under": "MM_DuelScreenA6", "back": "duel_menu"},
		"replay_save": {"art": "ReplayScreen", "exclude": ["Type3"], "back": "duel_round", "overlay": true},
		"duel_editor": {"art": "EditPresetA6", "back": "duel"},
		"duel_round": {"art": "RoundResult", "overlay": true},
		"duel_result": {"art": "", "overlay": true},
		"credits": {"art": "", "back": "main"},
		"encyclopaedia": {"art": "Encyclopaedia", "back": "main"},
		"options": {"art": "Options", "back": "main"},
	},
}
## Remake actions for each original control; "" leaves the control disabled,
## "none" keeps it enabled without an effect (as the original does).
const ACTIONS := {
	"NewGameButton": "screen:new", "LoadGameButton": "screen:load", "OptionsButton": "options", "HallOfFameButton": "hall_of_fame", "CreditsButton": "credits", "QuitButton": "quit",
	"DuelButton": "screen:duel", "CampaignButton": "screen:campaigns", "SingleButton": "screen:single", "MultiplayerButton": "screen:mp_type", "BackButton": "back",
	"MSTDuel": "screen:mp_start", "MSTStrategy": "screen:mp_start_strategy", "MSTBack": "back",
	"MSTCPIP": "network", "MSLAN": "lan", "MSGameSpy": "", "MSHotSeat": "hot_seat", "MSBack": "back",
	"MSTCPIPS": "strategy", "MSLANS": "strategy_lan", "MSGameSpyS": "", "MSBackS": "back",
	"LGCampaign": "screen:load_campaign", "LGSingle": "screen:load_mission", "LGBack": "back",
	"MM_SingleBtn": "screen:single", "MM_MultiplayerBtn": "screen:mp_start", "MM_OptionsBtn": "options", "MM_EncBtn": "encyclopaedia", "MM_CreditsBtn": "credits", "MM_QuitBtn": "quit",
	"MM_SG_TutorialBtn": "screen:tutorial", "MM_SG_DuelBtn": "screen:duel_menu", "MM_SG_CampaignBtn": "screen:campaign_menu", "MM_SG_MissionBtn": "screen:mission_menu", "MM_SG_BackBtn": "back",
	# The combat tutorial is the replay Tutorial\Combat\combat_tutorial.rpl.
	"MM_Tut_Adventure": "tutorial_adventure", "MM_Tut_Combat": "tutorial_combat", "MM_Tut_BackBtn": "back",
	"MM_D_NewBtn": "screen:duel", "MM_D_ReplayBtn": "screen:replay_load", "MM_D_BackBtn": "back",
	# The campaign screen's Hall of Fame button has no command in the original.
	"MM_C_NewBtn": "screen:campaigns", "MM_C_LoadBtn": "screen:load_campaign", "MM_C_BackBtn": "back", "MM_C_HOFBtn": "none",
	# New opens Select Mission and Load the single-mission save list; both are
	# always enabled, as in the original, even when their lists are empty.
	"MM_M_NewBtn": "screen:select_mission", "MM_M_LoadBtn": "screen:load_mission", "MM_M_BackBtn": "back", "MM_M_HOFBtn": "hall_of_fame_scenario",
}
## Campaign portraits. The original stores each card picture as a 221/223 px
## wide block plus a bottom strip packed into shared textures; rectangles and
## the first game's strip order were measured from the textures by seam
## continuity.
const PORTRAITS := {
	"el1": {
		"Good": [["CAMPAIGN_PANEL_9", Rect2(0, 0, 221, 256), Vector2(0, 0)], ["CAMPAIGN_PANEL_9", Rect2(221, 0, 35, 83), Vector2(0, 256)],
			["CAMPAIGN_PANEL_9", Rect2(221, 83, 35, 83), Vector2(35, 256)], ["CAMPAIGN_PANEL_9", Rect2(221, 166, 35, 83), Vector2(70, 256)], ["CAMPAIGN_PANEL_11", Rect2(0, 0, 116, 83), Vector2(105, 256)]],
		"Evil": [["CAMPAIGN_PANEL_10", Rect2(0, 0, 221, 256), Vector2(0, 0)], ["CAMPAIGN_PANEL_10", Rect2(221, 0, 35, 83), Vector2(0, 256)],
			["CAMPAIGN_PANEL_10", Rect2(221, 83, 35, 83), Vector2(35, 256)], ["CAMPAIGN_PANEL_10", Rect2(221, 166, 35, 83), Vector2(70, 256)], ["CAMPAIGN_PANEL_11", Rect2(116, 0, 116, 83), Vector2(105, 256)]],
	},
	"el2": {
		"Green": [["CAMPAIGN_PANEL_01", Rect2(0, 0, 223, 256), Vector2(0, 0)], ["CAMPAIGN_PANEL_012", Rect2(0, 0, 223, 85), Vector2(0, 256)]],
		"Red": [["CAMPAIGN_PANEL_02", Rect2(0, 0, 223, 256), Vector2(0, 0)], ["CAMPAIGN_PANEL_012", Rect2(0, 86, 223, 85), Vector2(0, 256)]],
		"Black": [["CAMPAIGN_PANEL_03", Rect2(0, 0, 223, 256), Vector2.ZERO], ["CAMPAIGN_PANEL_034", Rect2(0, 0, 223, 85), Vector2(0, 256)]],
		"Blue": [["CAMPAIGN_PANEL_04", Rect2(0, 0, 223, 256), Vector2.ZERO], ["CAMPAIGN_PANEL_034", Rect2(0, 86, 223, 85), Vector2(0, 256)]],
		"White": [["CAMPAIGN_PANEL_05", Rect2(0, 0, 223, 256), Vector2.ZERO], ["CAMPAIGN_PANEL_034", Rect2(0, 172, 223, 84), Vector2(0, 256)]],
	},
}
## Card holes (1024 layout) and the original caption controls for each card.
const CARDS := {
	"el1": [{"id": "Good", "hole": Rect2(264, 173, 225, 341), "name": "SCGood"}, {"id": "Evil", "hole": Rect2(534, 173, 225, 341), "name": "SCEvil"}],
	"el2": [{"id": "Green", "hole": Rect2(246, 185, 223, 341), "name": "SCLeft", "title": "T_SC_CAMP_GREEN", "caption": "SCDesc1"},
		{"id": "Red", "hole": Rect2(556, 185, 223, 341), "name": "SCRight", "title": "T_SC_CAMP_RED", "caption": "SCDesc2"}],
}
## Second-game hero figures on interface/world_symbols_map, per campaign.
const MAP_FIGURES := {"Red": Rect2(10, 18, 16, 23), "Blue": Rect2(30, 20, 11, 21), "Green": Rect2(50, 19, 13, 22), "Black": Rect2(70, 17, 14, 24), "White": Rect2(90, 15, 19, 26)}

var profile: ELProfile
var profiles: Dictionary = {}
var edition := ""
var screen := ""
var canvas: Control
var art: Control
var scale_factor := 1.0
var buttons: Dictionary = {}
var labels: Dictionary = {}
var cards: Array[CardButton] = []
var text_box: RichTextLabel
var selected_campaign := ""
var _campaign_offer := false
var difficulty := 1
var campaign_data: ELCampaign
## Times New Roman: the menu buttons (Controls FontType "Times").
var serif: Font
## Arial and Arial Bold: every other control (see face_for).
var arial: Font
var arial_bold: Font
var courier: Font
var _paths: Dictionary = {}
var _rows: Dictionary = {}
var _controls: Dictionary = {}
var _pieces: Array[Dictionary] = []
## Art masks left undrawn for now (the duel setup shows only the chosen hero
## slot's frame, Type3 or Type4).
var hidden_masks: Array = []
var _legend_next := ""
## Second game: the adventure tutorial returns to the Tutorial screen (
## reopens it when mission is set); the host's next "main" becomes it.
var _return_screen := ""
## The second game's adventure tutorial map and script (catalogue entry).
const TUTORIAL_ADVENTURE := "Tutorial/Adventure/e2tutorial"
## Remake: both games on the main menu (ELGameChoice), under the buttons.
var _choice: ELGameChoice
## The choice's place on the 1024x768 menu: centred under the last button.
const CHOICE_TOP := 676.0
## Space between the decorative side frames at the difficulty strip's height.
const AI_CHOICES_WIDTH := 800.0
## Second-game campaign progress shown on the global map (ELSecondCampaign).
var second: Dictionary = {}
## Duel screen, preset editor and round results (ELDuelScreen).
var duel_ui: ELDuelScreen
## Single mission choice of both games (ELSingleScreen) and the second game's
## single-mission save list (ELMissionLoadScreen).
var single_ui: ELSingleScreen
## First game: player name and blazon (campaign screen, blazon choice).
var blazon_ui: ELBlazonScreen
var branch_ui: ELBranchScreen
## The screen shown before the current one.
var previous_screen := ""
var mission_load_ui: ELMissionLoadScreen
## Second-game duel replay list (load) and replay saving (ELReplayScreen).
var replay_ui: ELReplayScreen
## First-game Hall of Fame, credits of both games, second-game Encyclopaedia.
var hall_ui: ELHallOfFameScreen
var credits_ui: ELCreditsScreen
var encyclopaedia_ui: ELEncyclopaediaScreen
var options_ui: ELOptionsScreen
## First game: the mission objectives panel and the running mission's texts
## (objective, win_condition, lose_condition), set by the map that hosts it.
var objectives_ui: ELFirstObjectivesScreen
var mission_texts: Dictionary = {}
## Preferences edited by the Options screen; the host sets its own, otherwise
## the menu reads and writes `settings_path`.
var settings: ELSettings
var settings_path := "user://settings.json"
## The computer players' strength for the game being set up on the screens
## with a difficulty choice (ELAIChoice): the chapter before's levels, else
## the difficulty's when the dropdowns first show; a difficulty change puts
## that difficulty's back. It goes with the chapter row ("ai"); the Options
## choices are not changed here. Forgotten on leaving those screens.
var ai_levels: Dictionary = {}
var _ai_picks: Dictionary = {}
var _fight_monsters: CheckBox
var _weekly_events: Variant = null
## Research rules (ELFirstResearch) for the mission being set up: the global
## preference until the box is touched, as the weekly events.
var _research_rules: Variant = null
var _weekly_checkbox: CheckBox
## Screens a game is set up on, which keep `ai_levels`.
const AI_SCREENS := ["campaigns", "legend", "mission", "map", "branch", "blazon", "blazon_single", "single", "select_mission"]
## Interface music, credits music and the Hall of Fame fanfare.
var _audio: AudioStreamPlayer
## The voiced campaign description and mission briefing (first game: the
## campaign text and campaign info screens; second game: the campaign
## description and the campaign map's briefing), over the interface music.
var briefing: ELBriefingVoice
## Second game: the voice the next description screen speaks.
var _legend_voice := ""
## First game: the chapter the campaign info screen shows after a chapter
## result (empty: the campaign's first chapter).
var chapter := {}
## The game's own front end (not a screen hosted over the map): its screens
## play interface.mp3. Showing the main menu or a sub-menu starts it unless it
## already plays (no restart); it repeats the whole track. Credits switch to
## the credits music and the Hall of Fame stops it for its fanfare, so the menu
## shown after them starts interface music from the beginning. Hiding the menu
## (a battle or the map takes over) cuts it. Every switch is a cut, no fade.
## Round results over the battle leave the battle's music alone.
var interface_music := false
## Hidden for a chapter's loading screen: the interface music keeps playing
## (and keeps the battle's music paused) until the host lets it go with
## release_music(), once the map plays its own. Showing the menu again ends it.
var hold_music := false
## File playing as music ("" for none or a sound) and its volume channel.
var _music_path := ""
var _channel := ""
var _music_owned := false
## Hosted over the game: one extras screen (the second game's Encyclopaedia
## from the adventure Esc menu, the first game's Hall of Fame after a won
## mission) whose OK/Close/Esc emits hosted_closed instead of showing the main
## menu. `_over_game` keeps the map visible around the panel.
var hosted := false
var _over_game := false
## The Gibberling run (ELLaneRunnerScreen) has a main-menu portrait shortcut.
## The original hidden gesture still works: five clicks or taps on
## empty background of the main menu in a row (each within SECRET_GAP
## seconds of the one before, anywhere, with no click elsewhere between)
## open it over the whole window. Clicks are counted by serial: every press
## anywhere counts one in `_presses`, and the background's own only follow on
## when no other press came between.
const SECRET_CLICKS := 5
const SECRET_GAP := 1.0
var runner_screen: ELLaneRunnerScreen
var _runner_button: ELLaneRunnerButton
## Remake: the settings of the optional Evil Islands content (ELAllodsTable).
var _allods_button: Button
var _presses := 0
var _secret_press := -10
var _secret_count := 0
var _secret_time := 0.0

## Composes the menu for one mounted edition; returns false when its original
## front-end art is not present.
func build(available: Dictionary, initial: String) -> bool:
	profiles = available
	ELWikiScreen.profiles = available
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var system := SystemFont.new()
	system.font_names = PackedStringArray(["Times New Roman", "Liberation Serif", "DejaVu Serif", "Noto Serif", "serif"])
	serif = system
	arial = ELArtDropList.row_font()
	arial.font_weight = 400
	arial_bold = ELArtDropList.row_font()
	var mono := SystemFont.new()
	mono.font_names = PackedStringArray(["Courier New", "Liberation Mono", "Cousine", "DejaVu Sans Mono", "monospace"])
	courier = mono
	canvas = Control.new()
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.size = DESIGN
	add_child(canvas)
	_choice = ELGameChoice.new()
	_choice.expedition_available = available.has("el2")
	_choice.expedition_requested.connect(func(): expedition_requested.emit())
	_choice.arena_requested.connect(func(): arena_requested.emit())
	_choice.autochess_requested.connect(func(): autochess_requested.emit())
	_choice.puzzles_available = true
	_choice.puzzles_requested.connect(func(): puzzles_requested.emit())
	_choice.selected.connect(func(chosen: String):
		edition_requested.emit(chosen)
		use_edition(chosen))
	_choice.missing.connect(func(chosen: String): content_requested.emit(chosen))
	add_child(_choice)
	_runner_button = ELLaneRunnerButton.new()
	_runner_button.pressed.connect(open_runner)
	add_child(_runner_button)
	if OS.has_feature("pc"): # the Evil Islands folder is chosen on a computer
		_allods_button = Button.new()
		_allods_button.name = "EvilIslands"
		_allods_button.custom_minimum_size = Vector2(176, 52)
		_allods_button.add_theme_font_size_override("font_size", _choice.font_size)
		ELGameChoice.plain(_allods_button)
		_allods_button.pressed.connect(func(): allods_requested.emit())
		add_child(_allods_button)
	resized.connect(_layout)
	duel_ui = ELDuelScreen.new(self)
	single_ui = ELSingleScreen.new(self)
	blazon_ui = ELBlazonScreen.new(self)
	branch_ui = ELBranchScreen.new(self)
	mission_load_ui = ELMissionLoadScreen.new(self)
	replay_ui = ELReplayScreen.new(self)
	hall_ui = ELHallOfFameScreen.new(self)
	credits_ui = ELCreditsScreen.new(self)
	encyclopaedia_ui = ELEncyclopaediaScreen.new(self)
	options_ui = ELOptionsScreen.new(self)
	objectives_ui = ELFirstObjectivesScreen.new(self)
	_audio = AudioStreamPlayer.new()
	add_child(_audio)
	briefing = ELBriefingVoice.new()
	add_child(briefing)
	if not use_edition(initial): return false
	_warm_other_games()
	return true

static func supports(source: ELProfile) -> bool:
	var group: String = SCREENS.get(source.id, {}).get("main", {}).get("art", "")
	if group.is_empty(): return false
	for row: Dictionary in source.table("CutParts").values():
		if row.get("Ctrl", "") == group: return true
	return false

## Per mounted game: whether it has the menu art, and its texture paths, art
## rows and controls (_paths, _rows, _controls), worked out once so switching
## games in the menu does not redo them.
var _supported: Dictionary = {}
var _indexed: Dictionary = {}

func _supports_cached(source: ELProfile) -> bool:
	if not _supported.has(source): _supported[source] = supports(source)
	return _supported[source]

func use_edition(id: String) -> bool:
	if not profiles.has(id) or not _supports_cached(profiles[id]): return false
	edition = id
	profile = profiles[id]
	if not _indexed.has(profile): _indexed[profile] = _index(profile)
	_paths = _indexed[profile].paths
	_rows = _indexed[profile].rows
	_controls = _indexed[profile].controls
	var playable := {}
	for each: String in profiles:
		if _supports_cached(profiles[each]): playable[each] = true
	var main_buttons: Array = SCREENS.get(edition, {}).get("main", {}).get("buttons", [])
	_choice.wiki_hint = _caption(main_buttons[0]) if not main_buttons.is_empty() else ""
	_choice.show_state(id, playable)
	_layout.call_deferred()
	selected_campaign = ""
	ELUiSounds.cover(self, profile)
	ELSingleScenario.SAVE = ELSingleScenario.save_file(id)
	if single_ui != null: single_ui.reset()
	if duel_ui != null: duel_ui.reset()
	if credits_ui != null:
		credits_ui.pages = []
		credits_ui.entries = []
	if hall_ui != null: hall_ui.tables = {}
	show_screen("main")
	return true

static func _index(source: ELProfile) -> Dictionary:
	return _index_tables(source.table("InterfaceTextures"), source.table("CutParts"), source.table("Controls"))

## Reads the tables only, so a worker thread may run it on published tables.
static func _index_tables(textures: Dictionary, cut_parts: Dictionary, control_rows: Dictionary) -> Dictionary:
	var paths := {}
	var rows := {}
	var controls := {}
	for definition: Dictionary in textures.values():
		paths[definition.get("Name", "")] = "Interface/" + str(definition.get("Path", "")).replace("\\", "/")
	for row: Dictionary in cut_parts.values():
		var masks: Variant = row.get("Msk", [])
		var copy := row.duplicate()
		copy.masks = masks if masks is Array else [masks]
		if not rows.has(row.get("Ctrl", "")): rows[row.get("Ctrl", "")] = []
		rows[row.get("Ctrl", "")].append(copy)
	for row: Dictionary in control_rows.values():
		controls[str(row.get("Name", ""))] = row
	_add_multiplayer_pages(rows, controls)
	return {"paths": paths, "rows": rows, "controls": controls}

## The first game's early releases (1.0) have one Multiplayer page without
## Strategy and Hot seat. The later pages are laid out like their New game
## page: [page or button, the one it copies, its caption].
const LATER_PAGES := [
	["MultiplayerSelectType", "NewGame", ""], ["MSTDuel", "DuelButton", "CtrlDuelButton"],
	["MSTStrategy", "CampaignButton", "CtrlMSTStrategy"], ["MSTBack", "SingleButton", "CtrlMSBack"],
	["MultiplayerStartStrategy", "NewGame", ""], ["MSTCPIPS", "DuelButton", "CtrlMSTCPIP"],
	["MSLANS", "CampaignButton", "CtrlMSLAN"], ["MSGameSpyS", "SingleButton", "CtrlMSGameSpy"],
	["MSBackS", "BackButton", "CtrlMSBack"],
	["MSTCPIP", "DuelButton", "CtrlMSTCPIP"], ["MSLAN", "CampaignButton", "CtrlMSLAN"],
	["MSGameSpy", "SingleButton", "CtrlMSGameSpy"], ["MSHotSeat", "MultiplayerButton", "CtrlMSHotSeat"],
	["MSBack", "BackButton", "CtrlMSBack"],
]

static func _add_multiplayer_pages(rows: Dictionary, controls: Dictionary) -> void:
	if controls.has("MultiplayerSelectType"): return
	for page: Array in LATER_PAGES:
		if not controls.has(page[1]) or not rows.has(page[1]): return
	for page: Array in LATER_PAGES:
		rows[page[0]] = rows[page[1]]
		var control: Dictionary = Dictionary(controls[page[1]]).duplicate()
		control.Name = page[0]
		if page[2] != "": control.Text = page[2]
		controls[page[0]] = control

# Warm-up of the other games' menus -------------------------------------------

## The menu of every other mounted game is made ready in the background, the
## way ELBattleWarmup readies a battle (archive reads here, parsing and
## decoding on worker threads, publishing here), so the first switch to it
## does not parse its tables, decode its main-menu art and music, or load its
## widescreen frame on the click.
var _warm_jobs: Array[Dictionary] = []
## Main-thread steps still to take, one per frame (archive reads, the
## buttons' sound and check-plate lookups).
var _warm_steps: Array[Callable] = []
var _music_streams: Dictionary = {}
var _wide_textures: Dictionary = {}
var _wide_requests: Dictionary = {}

func _warm_other_games() -> void:
	for each: String in profiles:
		var source: ELProfile = profiles[each]
		if source == profile or not _supports_cached(source): continue
		_warm_tables(source)
		var music := source.file("Resources/Music/interface.mp3")
		if not music.is_empty() and not _music_streams.has(music):
			_warm_run("music " + music, func(result: Dictionary): result.stream = _music_stream(music),
				func(result: Dictionary): if not _music_streams.has(music): _music_streams[music] = result.stream)
		if WIDE_FRAMES.has(each) and not _wide_textures.has(each) and ResourceLoader.exists(WIDE_FRAMES[each]):
			if ResourceLoader.load_threaded_request(WIDE_FRAMES[each]) == OK: _wide_requests[each] = WIDE_FRAMES[each]
	set_process(not _warm_jobs.is_empty() or not _wide_requests.is_empty())

## Parses the game's menu tables on a worker, then indexes them on another.
func _warm_tables(source: ELProfile) -> void:
	var missing: Array[String] = []
	for name: String in ["InterfaceTextures", "CutParts", "Controls"]:
		if not source.tables.has(name): missing.append(name)
	if missing.is_empty():
		_warm_index(source)
		return
	var bytes := {}
	for name: String in missing: bytes[name] = source.read("regs", name + ".reg")
	_warm_run("tables " + source.id, func(result: Dictionary):
			for name: String in bytes: result[name] = ELRegistry.parse(bytes[name]),
		func(result: Dictionary):
			for name: String in result: source.adopt_table(name, result[name])
			_warm_index(source))

func _warm_index(source: ELProfile) -> void:
	if _indexed.has(source):
		_warm_art(source)
		return
	var textures := source.table("InterfaceTextures")
	var cut_parts := source.table("CutParts")
	var controls := source.table("Controls")
	_warm_run("index " + source.id, func(result: Dictionary): result.index = _index_tables(textures, cut_parts, controls),
		func(result: Dictionary):
			if not _indexed.has(source): _indexed[source] = result.index
			_warm_art(source))

## Queues the main-menu art of the game (its pieces, buttons and frame corners).
func _warm_art(source: ELProfile) -> void:
	var index: Dictionary = _indexed[source]
	var wanted := {}
	for control: String in [SCREENS[source.id].main.art] + Array(SCREENS[source.id].main.get("buttons", [])):
		for row: Dictionary in index.rows.get(control, []):
			var path: String = index.paths.get(str(row.get("Txt", "")), "")
			if not path.is_empty(): wanted[path] = true
	if source.id == "el2":
		for name: String in ["_MAIN_PANEL_17", "_MAIN_PANEL_20"]:
			if index.paths.has(name): wanted[index.paths[name]] = true
	for path: String in wanted: _warm_steps.append(_warm_texture.bind(source, path))
	_warm_steps.append(func(): ELUiSounds.sound_of(source, ""))
	_warm_steps.append(func(): ELCheckEnter.is_check(source, ""))
	set_process(true)

func _warm_texture(source: ELProfile, path: String) -> void:
	var key := ELArchive.key(path)
	if source._textures.has(key): return
	var found := source._texture_source(key)
	if PackedByteArray(found.bytes).is_empty(): return
	_warm_run("texture " + key, func(result: Dictionary): result.decoded = ELProfile._texture_decode(found),
		func(result: Dictionary):
			if not source._textures.has(key) and not result.decoded.is_empty(): source._texture_store(key, result.decoded))

func _warm_run(what: String, work: Callable, done: Callable) -> void:
	var result := {}
	_warm_jobs.append({"task": WorkerThreadPool.add_task(work.bind(result), false, "Menu " + what), "done": done, "result": result, "what": what})
	set_process(true)

## A job the menu needs now: waits for it and publishes it at once.
func _finish_warm_job(what: String) -> void:
	for job: Dictionary in _warm_jobs:
		if job.what != what: continue
		WorkerThreadPool.wait_for_task_completion(job.task)
		_warm_jobs.erase(job)
		job.done.call(job.result)
		return

func _process(_delta: float) -> void:
	# One finished job and one archive read a frame keep each frame short.
	for job: Dictionary in _warm_jobs:
		if not WorkerThreadPool.is_task_completed(job.task): continue
		WorkerThreadPool.wait_for_task_completion(job.task)
		_warm_jobs.erase(job)
		job.done.call(job.result)
		break
	if not _warm_steps.is_empty(): _warm_steps.pop_front().call()
	for each: String in _wide_requests.keys():
		var path: String = _wide_requests[each]
		if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS: continue
		_wide_requests.erase(each)
		var loaded := ResourceLoader.load_threaded_get(path)
		if loaded is Texture2D and not _wide_textures.has(each): _wide_textures[each] = loaded
	if _warm_jobs.is_empty() and _warm_steps.is_empty() and _wide_requests.is_empty(): set_process(false)

func _exit_tree() -> void:
	for job: Dictionary in _warm_jobs: WorkerThreadPool.wait_for_task_completion(job.task)
	_warm_jobs.clear()
	# The small plates and their font belong to this menu.
	if _small_plates.values().has(ELGameChoice._looks): ELGameChoice.use_looks({})

## Texture-backed piece in 1024-layout coordinates.
func cut(row: Dictionary, offset := Vector2.ZERO) -> Dictionary:
	var texture := texture_named(str(row.get("Txt", "")))
	if texture == null: return {}
	return {"texture": texture, "source": Rect2(row.TxtL, row.TxtT, row.TxtW, row.TxtH), "rect": Rect2(Vector2(row.ScrL, row.ScrT) + offset, Vector2(row.TxtW, row.TxtH))}

func texture_named(key: String) -> Texture2D:
	return profile.texture(_paths.get(key, "")) if _paths.has(key) else null

func rows(control: String, required: Array = [], excluded: Array = []) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for row: Dictionary in _rows.get(control, []):
		if required.all(func(mask: String): return row.masks.has(mask)) and not excluded.any(func(mask: String): return row.masks.has(mask)): result.append(row)
	return result

## Screen offset of a control: its own shift plus its parent panel's.
func shift(control: String) -> Vector2:
	var row: Dictionary = _controls.get(control, {})
	var result := _own_shift(control, row)
	var parent_name := str(row.get("Parent", ""))
	var parent: Dictionary = _controls.get(parent_name, {})
	if not parent.is_empty(): result += _own_shift(parent_name, parent)
	return result

## Panels the original draws elsewhere than their registry shift says: the
## second game's campaign map panel shows at 112,84 at 1024x768 (the
## registry gives 112,14), so art and controls sit 70 px lower.
## The Encyclopaedia panel and its mode popup likewise show at 112,84
## (frame top y=84, popup under EncCurMode).
const SHIFT_OVERRIDES := {"el2": {"GlobalMapA6": Vector2(112, 84), "Encyclopaedia": Vector2(112, 84), "EncPopup": Vector2(112, 84)}}

func _own_shift(control: String, row: Dictionary) -> Vector2:
	var fixed: Variant = SHIFT_OVERRIDES.get(edition, {}).get(control)
	if fixed != null: return fixed
	return Vector2(float(row.get("ShiftX", 0)), float(row.get("ShiftY", 0)))

func text(key: String) -> String:
	return profile.text(key)

func show_screen(target: String) -> void:
	if target in ["main", "campaign_menu"]: _campaign_offer = false
	if target == "main" and not _return_screen.is_empty() and SCREENS.get(edition, {}).has(_return_screen): target = _return_screen
	_return_screen = ""
	_choice.visible = target == "main" and not hosted
	_runner_button.visible = target == "main" and not hosted
	_runner_button.tooltip_text = ELRemakeText.t("Gibberling run", profile)
	if _allods_button != null:
		_allods_button.visible = _runner_button.visible
		var russian := ELRemakeText.language(profile) == "ru"
		_allods_button.text = ELAllodsText.say("Evil Islands (beta)", russian)
		_allods_button.tooltip_text = ELAllodsText.say("Allods decks and campaign from your copy of Evil Islands", russian)
	if briefing != null: briefing.stop_voice()
	if target != "mission": chapter = {}
	if not target in AI_SCREENS:
		ai_levels.clear()
		_weekly_events = null
		_research_rules = null
	_ai_picks.clear()
	_fight_monsters = null
	_weekly_checkbox = null
	previous_screen = screen
	screen = target
	if single_ui != null: single_ui.close_picture()
	buttons.clear()
	labels.clear()
	cards.clear()
	text_box = null
	_diamanda_stage = null
	for child in canvas.get_children():
		canvas.remove_child(child)
		child.queue_free()
	# In-game menus share these button looks and release theirs on exit.
	# Reclaim this menu's cached art on every return, even when the edition
	# did not change; a later exit of the old host then cannot clear it.
	ELGameChoice.use_looks(small_plates())
	# These screens show their tooltips in the original's frame (ELCombatTooltip),
	# on a rest of the pointer or a right click.
	canvas.theme = ELCombatTooltip.hidden_theme() if target == "duel_editor" or (target == "map" and edition == "el2") else null
	art = Control.new()
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.size = DESIGN
	art.draw.connect(_draw_art)
	canvas.add_child(art)
	var definition: Dictionary = SCREENS[edition][target]
	_add_wide_frame(target, definition.has("under"))
	hidden_masks = []
	_add_art(target)
	if target == "main":
		if not hosted and bool(option_settings().values.get("menu_3d",false)):
			var model := DIAMANDA_STAGE.model_path()
			if not model.is_empty() and model != _diamanda_unreadable:
				var live_menu := DIAMANDA_STAGE.new()
				canvas.add_child(live_menu)
				if live_menu.build(self,model):
					_diamanda_stage = live_menu
					live_menu.failed.connect(_diamanda_failed.bind(model),CONNECT_DEFERRED)
				else:
					canvas.remove_child(live_menu)
					live_menu.queue_free()
			else: DIAMANDA_STAGE.clear_cache()
		else: DIAMANDA_STAGE.clear_cache()
	if not target in ["credits", "hall_of_fame"] and (not playing_interface() or (target != "map" and music_path() == _island_music)): stop_audio()
	if definition.has("buttons"): _build_text_buttons(definition.buttons)
	_add_version([definition.get("under", ""), definition.art, SCREENS[edition].main.art if target in ["encyclopaedia", "options"] and not hosted else ""])
	match target:
		"campaigns": _build_campaigns()
		"legend": _build_legend()
		"mission": _build_mission()
		"map": _build_map()
		"duel": duel_ui.build_screen()
		# The second game's "single" is the Single game sub-menu; its mission
		# choice is "select_mission".
		"single", "select_mission":
			if target == single_ui.screen_name(): single_ui.build_screen()
		"blazon", "blazon_single": blazon_ui.build_dialog()
		"branch": branch_ui.build()
		"load_mission":
			mission_load_ui.prepare("load", ELSaveSlots.KIND_SINGLE)
			mission_load_ui.build_screen()
		"load_campaign":
			mission_load_ui.prepare("load", ELSaveSlots.KIND_CAMPAIGN)
			mission_load_ui.build_screen()
		"load_strategy":
			mission_load_ui.prepare("load", ELSaveSlots.KIND_STRATEGIC)
			mission_load_ui.build_screen()
		"save_game", "load_game": mission_load_ui.build_screen()
		"replay_load", "replay_save": replay_ui.build_screen()
		"duel_editor": duel_ui.build_editor()
		"duel_round": duel_ui.build_round()
		"duel_result": duel_ui.build_result()
		"hall_of_fame": hall_ui.build_screen()
		"credits": credits_ui.build_screen()
		"encyclopaedia": encyclopaedia_ui.build_screen()
		"options": options_ui.build_screen()
		"objectives": objectives_ui.build_screen()
	_layout()
	art.queue_redraw()
	queue_redraw()
	sync_music()

## The screen's art pieces (its "under" sheet or the main-menu art around
## it, then its own sheet less the masks its page hides).
func _add_art(target: String) -> void:
	var definition: Dictionary = SCREENS[edition][target]
	_pieces.clear()
	if definition.has("under"): _add_group(definition.under, [])
	# Options opened from the front end keeps the main-menu art around its
	# panel, as the original does (over a running game the game shows instead).
	# The second game's Encyclopaedia, opened from the main menu, also keeps
	# the main-menu art and its version line around the panel;
	# so does the second game's Options.
	elif target == "options" and not hosted or target == "encyclopaedia" and edition == "el2" and not hosted: _add_group(SCREENS[edition].main.art, [])
	_frame_after = _pieces.size() if definition.has("under") else -1
	var excluded: Array = definition.get("exclude", []).duplicate()
	var three_cards := target == "campaigns" and ELAllodsCampaignCard.offered(self)
	if three_cards or target == "campaigns" and edition == "el2" and _campaign_offer:
		excluded.erase("Type2")
		excluded.append("Type1")
	_add_group(definition.art, excluded + (duel_ui.art_exclude(target) if duel_ui != null else []) + (encyclopaedia_ui.art_exclude(target) if encyclopaedia_ui != null else []) + (options_ui.art_exclude(target) if options_ui != null else []))
	if three_cards: ELAllodsCampaignCard.add_frames(self)

## The art again for the shown screen (an Options page switch: the page's
## panel changes, its controls stay).
func rebuild_art() -> void:
	_add_art(screen)

## The art pieces as they are, and back (Options keeps one set per page).
func art_state() -> Array:
	return [_pieces.duplicate(), _frame_after]

func restore_art(state: Array) -> void:
	_pieces = state[0].duplicate()
	_frame_after = state[1]
	art.queue_redraw()

## Screens drawn over the battle (round results) keep it visible around the panel.
func overlay() -> bool:
	if hosted and _over_game: return true
	return bool(SCREENS.get(edition, {}).get(screen, {}).get("overlay", false))

func _add_group(group: String, excluded: Array) -> void:
	var offset := shift(group)
	var list := rows(group, [], ["Res1"] + excluded)
	list.sort_custom(func(a: Dictionary, b: Dictionary): return _layer(a) < _layer(b))
	var continuous_backing := edition == "el2" and group in ["SelectCampaign", "GlobalMapA6"]
	for row: Dictionary in list:
		var piece := cut(row, offset)
		if piece.is_empty(): continue
		piece.masks = row.masks
		if continuous_backing: piece.continuous_backing = true
		_pieces.append(piece)

static func _layer(row: Dictionary) -> int:
	for index in [3, 2, 1]:
		if row.masks.has("Last%d" % index): return index
	return 2 if row.masks.has("Last") else 0

# --- Widescreen frame -----------------------------------------------------------
# Remake art: each game's main-menu frame widened to 16:9. The 4:3 design sits
# in its middle, with extra artwork around all four sides.

const WIDE_FRAMES := {"el1": "res://assets/widescreen/etherlords-main-menu-frame-overlay.png",
	"el2": "res://assets/widescreen/etherlords-ii-main-menu-frame-overlay.png"}
## Narrower side bars than this (design pixels) keep the plain 4:3 screen.
const WIDE_MINIMUM := 48.0
## Front-end screens drawn on the main-menu frame (the frame's pixels under
## the widened art match the main menu's exactly). Panels drawn over the
## main-menu art (the replay list reaches into the frame) take it beneath them.
## Not the second game's in-game save and load sheets (a frame of their own,
## over the running game).
const WIDE_SCREENS := {
	"el1": ["main", "new", "load", "campaigns", "duel", "single", "options", "hall_of_fame", "mp_type", "mp_start",
		"mp_start_strategy", "load_campaign", "load_mission", "load_strategy", "load_game", "save_game",
		"blazon", "blazon_single", "legend", "mission", "branch", "duel_editor"],
	"el2": ["main", "single", "campaign_menu", "mission_menu", "tutorial", "duel_menu", "campaigns", "select_mission",
		"load_campaign", "load_mission", "replay_load", "hall_of_fame", "duel", "mp_start", "encyclopaedia", "options",
		"legend", "map", "duel_editor"],
}
var _wide_frame: Control
var _wide_texture: Texture2D
var _wide_corners: Array[Texture2D] = []
## A panel over the main-menu art (the screen's "under" sheet) takes the
## frame beneath it: drawn by the art after this many pieces (-1: on top).
var _frame_after := -1
var _frame_in_art := false

func _add_wide_frame(target: String, under_panel := false) -> void:
	_wide_frame = null
	_frame_in_art = false
	# A hosted screen over the running game (overlay) keeps its 4:3 sheet; one
	# opened after the game, such as the Hall of Fame of a won mission, takes
	# the widescreen frame as it does from the main menu.
	if overlay() or not WIDE_FRAMES.has(edition) or not target in WIDE_SCREENS.get(edition, []): return
	if not ResourceLoader.exists(WIDE_FRAMES[edition]): return
	if not _wide_textures.has(edition): _wide_textures[edition] = load(WIDE_FRAMES[edition])
	_wide_texture = _wide_textures[edition]
	_wide_corners = _menu_corners(profile)
	if under_panel:
		_frame_in_art = true
		return
	_wide_frame = Control.new()
	_wide_frame.name = "WideFrame"
	_wide_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wide_frame.size = DESIGN
	_wide_frame.draw.connect(_draw_wide_frame)
	canvas.add_child(_wide_frame)

func _draw_wide_frame(target: CanvasItem = null) -> void:
	if target == null: target = _wide_frame
	if scale_factor <= 0.0 or target == null: return
	if use_wide_texture(size, _wide_texture): _draw_menu_frame(target, _wide_texture, _wide_corners)

static func use_wide_texture(window: Vector2, texture: Texture2D) -> bool:
	var factor := minf(window.x / DESIGN.x, window.y / DESIGN.y)
	return texture != null and factor > 0.0 and (window.x / factor - DESIGN.x) * 0.5 >= WIDE_MINIMUM

static func artwork_scale(window: Vector2, texture: Texture2D) -> float:
	var extent := texture.get_size() if use_wide_texture(window, texture) else DESIGN
	return minf(window.x / extent.x, window.y / extent.y)

static func draw_wide_texture(target: CanvasItem, texture: Texture2D, tint := Color.WHITE) -> void:
	var extent := texture.get_size()
	target.draw_texture_rect(texture, Rect2((DESIGN - extent) * 0.5, extent), false, tint)

## The stock EL2 menu tiles contain the complete gargoyle outlines. Sample
## them from the mounted game so the widescreen art keeps both statues intact.
static func _menu_corners(source: ELProfile) -> Array[Texture2D]:
	var corners: Array[Texture2D] = []
	if source.id != "el2": return corners
	for name: String in ["_MAIN_PANEL_17", "_MAIN_PANEL_20"]:
		var found: Texture2D
		for row: Dictionary in source.table("InterfaceTextures").values():
			if row.get("Name") != name: continue
			found = source.texture("Interface/" + String(row.Path).replace("\\", "/"))
			break
		corners.append(found)
	return corners

static func _draw_menu_frame(target: CanvasItem, texture: Texture2D, corners: Array[Texture2D]) -> void:
	draw_wide_texture(target, texture)
	var outer := (texture.get_width() - DESIGN.x) * 0.5
	var outline := PackedVector2Array([Vector2(34, 575), Vector2(57, 573), Vector2(65, 577), Vector2(65, 594),
		Vector2(55, 601), Vector2(55, 622), Vector2(71, 640), Vector2(70, 646), Vector2(63, 650),
		Vector2(97, 673), Vector2(108, 691), Vector2(101, 703), Vector2(103, 714), Vector2(95, 717),
		Vector2(112, 742), Vector2(34, 742)])
	for index in corners.size():
		if corners[index] == null: continue
		var points := PackedVector2Array()
		var uvs := PackedVector2Array()
		for point: Vector2 in outline:
			if index == 0:
				points.append(Vector2(point.x - outer, point.y))
				uvs.append((point - Vector2(0, 512)) / 256.0)
			else:
				points.append(Vector2(DESIGN.x + outer - point.x, point.y))
				uvs.append(Vector2(1.0 - point.x / 256.0, (point.y - 512.0) / 256.0))
		target.draw_polygon(points, PackedColorArray([Color.WHITE]), uvs, corners[index])

func _draw_art() -> void:
	# Over a battle the dim covers the whole window (see _draw), not only the 4:3 art.
	if not overlay(): art.draw_rect(Rect2(Vector2.ZERO, DESIGN), Color.BLACK)
	for index in _pieces.size():
		if _frame_in_art and index == _frame_after: _draw_wide_frame(art)
		var piece: Dictionary = _pieces[index]
		if not hidden_masks.is_empty() and hidden_masks.any(func(mask: String): return piece.get("masks", []).has(mask)): continue
		if piece.get("continuous_backing", false):
			art.draw_texture_rect_region(_backing_sheet(piece.texture), piece.rect, piece.source)
			continue
		art.draw_texture_rect_region(piece.texture, piece.rect, piece.source)

## These backings are continuous paintings split into atlas tiles. Sharpening
## each sheet separately changes the shades at the joins, even beyond their
## edges. Keep the original backing while the controls and portraits use art
## at the selected sharpness.
static func _backing_sheet(texture: Texture2D) -> Texture2D:
	if not texture.has_meta(ELIconUpscale.ORIGINAL): return texture
	const CACHE := &"continuous_menu_backing"
	if not texture.has_meta(CACHE):
		texture.set_meta(CACHE, ImageTexture.create_from_image(texture.get_meta(ELIconUpscale.ORIGINAL)))
	return texture.get_meta(CACHE)

## Remake: the edition's main-menu picture without its buttons (the art and the
## widescreen frame, scaled and centred as the menu fills the window), for the
## chapter loading screen. Null when the edition has no front-end art.
static func backdrop(source: ELProfile) -> Backdrop:
	if source == null or not supports(source): return null
	var result := Backdrop.new()
	result.build(source, SCREENS[source.id].main.art)
	return result

class Backdrop extends Control:
	var pieces: Array[Dictionary] = []
	var wide: Texture2D
	var corners: Array[Texture2D] = []

	func build(source: ELProfile, group: String) -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var paths := {}
		for definition: Dictionary in source.table("InterfaceTextures").values():
			paths[definition.get("Name", "")] = "Interface/" + str(definition.get("Path", "")).replace("\\", "/")
		var controls := {}
		for row: Dictionary in source.table("Controls").values():
			controls[str(row.get("Name", ""))] = row
		var offset := Vector2.ZERO
		var name_at := group
		for depth in 2:
			var row: Dictionary = controls.get(name_at, {})
			offset += Vector2(float(row.get("ShiftX", 0)), float(row.get("ShiftY", 0)))
			name_at = str(row.get("Parent", ""))
		var rows: Array[Dictionary] = []
		for row: Dictionary in source.table("CutParts").values():
			if row.get("Ctrl", "") != group: continue
			var masks: Variant = row.get("Msk", [])
			var copy := row.duplicate()
			copy.masks = masks if masks is Array else [masks]
			if copy.masks.has("Res1") or not paths.has(str(row.get("Txt", ""))): continue
			rows.append(copy)
		rows.sort_custom(func(a: Dictionary, b: Dictionary): return ELFrontMenu._layer(a) < ELFrontMenu._layer(b))
		for row: Dictionary in rows:
			var texture := source.texture(paths[str(row.Txt)])
			if texture == null: continue
			pieces.append({"texture": texture, "source": Rect2(row.TxtL, row.TxtT, row.TxtW, row.TxtH), "rect": Rect2(Vector2(row.ScrL, row.ScrT) + offset, Vector2(row.TxtW, row.TxtH))})
		if WIDE_FRAMES.has(source.id) and ResourceLoader.exists(WIDE_FRAMES[source.id]):
			wide = load(WIDE_FRAMES[source.id])
			corners = ELFrontMenu._menu_corners(source)
		resized.connect(queue_redraw)

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color.BLACK)
		var factor := ELFrontMenu.artwork_scale(size, wide)
		if factor <= 0.0: return
		draw_set_transform((size - DESIGN * factor) * 0.5, 0.0, Vector2(factor, factor))
		for piece: Dictionary in pieces:
			draw_texture_rect_region(piece.texture, piece.rect, piece.source)
		if ELFrontMenu.use_wide_texture(size, wide): ELFrontMenu._draw_menu_frame(self, wide, corners)

## The width (1024 layout) the game choice row keeps clear at each side for
## the frame's lower corner pieces.
const CHOICE_CORNERS := 92.0

func _layout() -> void:
	if canvas == null or size.x <= 0 or size.y <= 0: return
	scale_factor = artwork_scale(size, _wide_texture if _frame_in_art or is_instance_valid(_wide_frame) else null)
	canvas.scale = Vector2(scale_factor, scale_factor)
	canvas.position = (size - DESIGN * scale_factor) * 0.5
	if is_instance_valid(_wide_frame): _wide_frame.queue_redraw()
	if _frame_in_art and is_instance_valid(art): art.queue_redraw()
	if is_instance_valid(_diamanda_stage):
		_diamanda_stage.call("arrange",self)
		for button: BaseButton in buttons.values():
			if is_instance_valid(button): button.position.x = float(_diamanda_stage.call("left_x",button.size.x))
	if labels.get("island") is ELAllodsIslandMap: labels.island.arrange(size, canvas.position, scale_factor)
	_place_version()
	if _choice != null:
		_choice.size = _choice.get_combined_minimum_size()
		# Extra standalone modes still fit on a narrow window and in translation,
		# between the frame's lower corner pieces.
		var room := size.x - CHOICE_CORNERS * 2.0 * scale_factor
		var choice_scale := minf(scale_factor, maxf(1.0, room) / maxf(1.0, _choice.size.x))
		_choice.scale = Vector2(choice_scale, choice_scale)
		_choice.position = Vector2((size.x - _choice.size.x * choice_scale) * 0.5, canvas.position.y + CHOICE_TOP * scale_factor).floor()
	if _runner_button != null:
		_runner_button.size = Vector2.ONE * ELLaneRunnerButton.SIDE * scale_factor
		var margin := ELLaneRunnerButton.MARGIN * scale_factor
		_runner_button.position = Vector2(size.x - margin - _runner_button.size.x, margin).floor()
		# The classic picture keeps the two shortcuts in opposite corners.
		if _allods_button != null:
			_allods_button.size = _allods_button.get_combined_minimum_size()
			if is_instance_valid(_diamanda_stage):
				# Autochess is the last cell. The HBox may still be sorting on resize.
				var last := _choice.get_child(-1) as Control
				var center := _choice.position.x + (_choice.size.x - last.get_combined_minimum_size().x * 0.5) * _choice.scale.x
				_allods_button.scale = _choice.scale
				var extent := _allods_button.size * _choice.scale
				_allods_button.position = Vector2(center - extent.x * 0.5, _choice.position.y - extent.y - 8.0 * _choice.scale.y).round()
			else:
				var wide := use_wide_texture(size, _wide_texture)
				var part := scale_factor * (1.0 if wide else minf(0.78, 154.0 / _allods_button.size.x))
				_allods_button.scale = Vector2.ONE * part
				var edge := (size.x - (_wide_texture.get_width() if wide else int(DESIGN.x)) * scale_factor) * 0.5 + (margin if wide else 50.0 * scale_factor)
				_allods_button.position = Vector2(edge, margin + (_runner_button.size.y - _allods_button.size.y * part) * 0.5).floor()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.35) if overlay() else Color.BLACK)

# --- Stacked text buttons ----------------------------------------------------

## Stacked menu buttons repeat their 34 px middle piece between the two 53 px
## caps. Tile counts measured on the originals at 1024x768: first game main menu 7 (344 px), its sub-menus 5 (276 px);
## every second-game menu 6 (310 px). Captions are the Controls FontSize 24
## GDI cell (a 21 px em) in the original cream-gold.
const BUTTON_TILE := 34.0
const BUTTON_INK := Color("d6bb88")

func button_tiles(target: String) -> int:
	if edition == "el2": return 6
	return 7 if target == "main" else 5

func _build_text_buttons(names: Array) -> void:
	var font_size := cell_em(24)
	var widest := 0.0
	for control: String in names:
		widest = maxf(widest, face_for(control).get_string_size(_caption(control), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
	# A longer caption (other localisations) adds whole middle tiles.
	var tiles := button_tiles(screen)
	while 140.0 + BUTTON_TILE * (tiles - 1) < widest + 72.0: tiles += 1
	var width := 140.0 + BUTTON_TILE * (tiles - 1)
	for control: String in names:
		var button := TextButton.make(self, control, width, font_size)
		if button == null: continue
		canvas.add_child(button)
		buttons[control] = button
		if is_instance_valid(_diamanda_stage):
			button.position.x = float(_diamanda_stage.call("left_x",button.size.x))
			button.focus_mode = Control.FOCUS_ALL
			button.focus_entered.connect(button.queue_redraw)
			button.focus_exited.connect(button.queue_redraw)
		_wire(button, control)

## Second game: each menu page's `*_Version` text control (MM_Version,
## MM_SG_Version, MM_C_Version, MSVersion, ...) shows T_MAIN_MENU_VERSION from
## the installed text tables, not its own empty Ctrl text (sets
## MM_Version's text from T_MAIN_MENU_VERSION; every other page pairs its
## control name with the same key). Pages drawn over another page (the campaign
## map over the Campaign page) keep the lower page's line, as the original does.
## Remake: the line sits in the frame's bottom-right corner (see
## _place_version), below the remake's game choice row and every button,
## instead of the control's place beside the stacked buttons.
const VERSION_KEY := "T_MAIN_MENU_VERSION"
## Gap between the version line and the frame's outer edges (1024 layout).
const VERSION_MARGIN := Vector2(10, 4)
var _version_label: Label

func _add_version(groups: Array) -> void:
	_version_label = null
	var value := text(VERSION_KEY)
	if value == VERSION_KEY or value.strip_edges().is_empty(): return
	for control: String in _controls:
		var row: Dictionary = _controls[control]
		if not control.ends_with("Version") or str(row.get("Type", "")) != "Text" or not groups.has(str(row.get("Parent", ""))): continue
		var label := _label("version", value.strip_edges(), control_rect(control), int(row.get("FontSize", 16)), GOLD_INK, HORIZONTAL_ALIGNMENT_RIGHT)
		label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		_version_label = label
		_place_version()
		return

## The version line in the bottom-right corner of the frame shown: the
## widescreen frame's outer columns when they are drawn, otherwise the 4:3
## art's own corner. The frame's lower edge is the art's (taller windows add
## black bars under it).
func _place_version() -> void:
	if not is_instance_valid(_version_label) or scale_factor <= 0.0: return
	var right := DESIGN.x
	if _wide_texture != null and (is_instance_valid(_wide_frame) or _frame_in_art):
		var side := (size.x / scale_factor - DESIGN.x) * 0.5
		if side >= WIDE_MINIMUM: right += minf(side, floorf((_wide_texture.get_size().x - DESIGN.x) * 0.5))
	var extent := _version_label.get_combined_minimum_size()
	_version_label.size = extent
	_version_label.position = Vector2(right, DESIGN.y) - VERSION_MARGIN - extent

func _caption(control: String) -> String:
	var row: Dictionary = _controls.get(control, {})
	return text(str(row.get("Text", "Ctrl" + control))).replace("  ", " ")

func _wire(button: BaseButton, control: String) -> void:
	var action: String = ACTIONS.get(control, "")
	# The remake keeps Load game -> Campaign / Single and Campaign -> Load
	# disabled while their list is empty (Mission -> Load always opens).
	if control in ["LGCampaign", "MM_C_LoadBtn"] and ELSaveSlots.list(profile, ELSaveSlots.KIND_CAMPAIGN).is_empty():
		button.disabled = true
		button.tooltip_text = "No saved campaign."
		return
	if control == "LGSingle" and ELSaveSlots.list(profile, ELSaveSlots.KIND_SINGLE).is_empty():
		button.disabled = true
		button.tooltip_text = "No saved mission."
		return
	if action == "tutorial_combat" and profile.file(ELCombatTutorial.PATH).is_empty():
		button.disabled = true
		button.tooltip_text = "The combat tutorial replay is missing from the game content."
		return
	# Browsers play online through room codes only; LAN games need the desktop or mobile game.
	if action == "lan" and OS.has_feature("web"):
		button.disabled = true
		button.tooltip_text = "LAN duels require the desktop or mobile game. Use TCP/IP with an online room code."
		return
	if action == "strategy_lan" and OS.has_feature("web"):
		button.disabled = true
		button.tooltip_text = "LAN strategic games require the desktop or mobile game. Use TCP/IP with an online room code."
		return
	# The duel page's button for finding opponents opens the rated games.
	if control == "MSGameSpy": action = "rated"
	if action.is_empty():
		button.disabled = true
		button.tooltip_text = NO_REPLAYS if control == "MM_D_ReplayBtn" else (NO_NETWORK if control in NETWORK_CONTROLS else UNAVAILABLE)
		return
	if action == "none": return
	button.pressed.connect(func(): _run(action))

func _run(action: String) -> void:
	if action.begins_with("screen:"):
		show_screen(action.trim_prefix("screen:"))
		return
	match action:
		"back": go_back()
		"duel": duel_requested.emit()
		"hot_seat": duel_ui.start_hot_seat()
		"network", "lan": network_requested.emit(action == "lan")
		"rated": rated_requested.emit()
		"strategy", "strategy_lan": strategy_requested.emit(action == "strategy_lan")
		"options": options_ui.open("menu")
		"quit": quit_requested.emit()
		"load": load_requested.emit()
		"load_single": single_load_requested.emit()
		"hall_of_fame": hall_ui.open()
		"hall_of_fame_scenario": hall_ui.open("scenario")
		"credits": credits_ui.open()
		"encyclopaedia": encyclopaedia_ui.open()
		"tutorial_adventure": start_tutorial()
		"tutorial_combat":
			_return_screen = "tutorial"
			combat_tutorial_requested.emit()

## Single game -> Tutorial -> Adventure: the tutorial map
## difficulty 0, outside any campaign; leaving it shows the Tutorial screen again.
## The Tutorial screen is shown again when the host next asks for "main".
func set_return_screen(target: String) -> void:
	_return_screen = target

func start_tutorial() -> void:
	_return_screen = "tutorial"
	campaign_requested.emit("el2", {"file_name": TUTORIAL_ADVENTURE, "script": TUTORIAL_ADVENTURE, "tutorial": true}, 0)

## Opens one extras screen for a host ("encyclopaedia" or "hall_of_fame";
## `kind` picks the Hall of Fame table).
func open_hosted(target: String, over_game: bool, kind := "") -> void:
	hosted = true
	_over_game = over_game
	_choice.hide()
	match target:
		"encyclopaedia": encyclopaedia_ui.open()
		"hall_of_fame": hall_ui.open(kind)
		"credits": credits_ui.open()
		# `kind` is the save kind of the running game; the host set
		# mission_load_ui.saver / current for the save mode.
		"save_game", "load_game":
			mission_load_ui.prepare("save" if target == "save_game" else "load", kind, true)
			show_screen(target)
		# `kind` is where it is shown: "adventure" or "combat" (combat page first).
		"options": options_ui.open(kind if not kind.is_empty() else "adventure", "combat" if kind == "combat" else "general")
		# The replay editor's Save changes; the host set replay_ui.recording.
		"replay_save": show_screen("replay_save")

## A question box alone over a running game (the quick load's
## T_MB_LOAD_GAME): OK leaves and runs `on_ok`; Cancel or Esc only leaves.
func ask_hosted(question: String, on_ok: Callable, on_retry: Callable = Callable()) -> void:
	_inform_ok = Callable()
	hosted = true
	_over_game = true
	_choice.hide()
	show_screen("question")
	var retry := Callable()
	if on_retry.is_valid():
		retry = func():
			leave_screen()
			on_retry.call()
	duel_ui.show_message(question, func():
		leave_screen()
		on_ok.call(), true, 200.0, leave_screen, retry)

## A message box with OK alone over a running game (the hot-seat hand-over
## box): OK, Enter, Space or Esc closes it and then runs `on_ok`.
func inform_hosted(message: String, on_ok: Callable) -> void:
	hosted = true
	_over_game = true
	_choice.hide()
	show_screen("question")
	_inform_ok = on_ok
	duel_ui.show_message(message, _close_inform)

func _close_inform() -> void:
	var done := _inform_ok
	_inform_ok = Callable()
	duel_ui.close_message()
	leave_screen()
	if done.is_valid(): done.call()

## Leaves an extras screen: back to the main menu, or to the host.
func leave_screen() -> void:
	if not hosted:
		show_screen("main")
		return
	hosted = false
	stop_audio()
	hosted_closed.emit()

func go_back() -> bool:
	if screen == "duel_editor":
		duel_ui.cancel_editor()
		return true
	if screen in ["duel_round", "duel_result"]: return false
	if hosted and screen in REPLAY_SCREENS:
		leave_screen()
		return true
	# Back from the hot-seat Duel screen returns to the connection menu.
	if screen == "duel" and duel_ui.hot_stage >= 0:
		duel_ui.leave_hot_seat()
		show_screen("mp_start")
		return true
	var target: String = SCREENS[edition][screen].get("back", "")
	# Between chapters the map steps back to the campaign menu, not the choice.
	if screen == "map" and _between_chapters(): target = "campaign_menu"
	if screen == "legend" and not _legend_next.is_empty() and _legend_next != "mission": target = _legend_next
	if target.is_empty(): return false
	if target == "main" and hosted: leave_screen()
	else: show_screen(target)
	return true

## The live scene's file turned out unreadable: back to the original picture.
func _diamanda_failed(model: String) -> void:
	_diamanda_unreadable = model
	if screen == "main" and is_instance_valid(_diamanda_stage): show_screen("main")

## Whether a finger at `at` (window coordinates) rests on something to press.
func _over_button(at: Vector2) -> bool:
	for node: Node in find_children("*","BaseButton",true,false):
		var button := node as BaseButton
		if button.is_visible_in_tree() and button.get_global_rect().has_point(at): return true
	return false

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree(): return
	# The full-screen run takes everything while it is open.
	if runner_screen != null and is_instance_valid(runner_screen): return
	if event is InputEventMouseButton and event.pressed: _presses += 1
	if (event is InputEventScreenTouch or event is InputEventScreenDrag) and screen == "main" and is_instance_valid(_diamanda_stage):
		if event is InputEventScreenDrag or not event.pressed or not _over_button(event.position):
			if _diamanda_stage.call("touch",event,self): get_viewport().set_input_as_handled()
		return
	# Keys belong to the menu while it covers the game (Esc steps back).
	if event is InputEventKey:
		# Confirming a load can synchronously remove this menu and its mission.
		var viewport := get_viewport()
		if console_captures.is_valid() and console_captures.call(event): return
		# An open message box answers its keys first.
		if event.pressed and not event.echo and duel_ui != null and duel_ui.message_key(event.keycode):
			viewport.set_input_as_handled()
			return
		# Text entry (the preset name) keeps its keys.
		var focus := viewport.gui_get_focus_owner()
		if focus != null and focus in [_runner_button, _allods_button] and focus.is_visible_in_tree() and event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_TAB]: return
		if focus is LineEdit and focus.is_visible_in_tree() and event.keycode != KEY_ESCAPE: return
		# A shortcut field of the Options screen's remake pages waits for a key.
		if focus != null and focus.is_visible_in_tree() and focus.has_method("captures_keys") and focus.captures_keys(): return
		if _diamanda_menu_key(event):
			viewport.set_input_as_handled()
			return
		viewport.set_input_as_handled()
		# Credits take every key (page turns, or any key closes).
		if screen == "credits":
			credits_ui.key(event)
			return
		if screen == "hall_of_fame":
			hall_ui.key(event)
			return
		if event.pressed and not event.echo and event.keycode in [KEY_ENTER, KEY_KP_ENTER] and press_default(): return
		if screen in ["blazon", "blazon_single"] and event.pressed and event.keycode != KEY_ESCAPE:
			blazon_ui.key(event.keycode)
			return
		if screen == "question" and _inform_ok.is_valid() and event.pressed and not event.echo and event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_ESCAPE]:
			_close_inform()
			return
		if screen == "campaigns" and event.pressed and not event.echo and campaign_key(event.keycode): return
		if event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
			if screen == "encyclopaedia" and encyclopaedia_ui.escape(): return
			if single_ui != null and single_ui.close_picture(): return
			if screen == "options":
				options_ui.close()
				return
			if screen in SAVE_SCREENS and mission_load_ui.escape(): return
			if screen in REPLAY_SCREENS and replay_ui.escape(): return
			if screen == "question":
				duel_ui.close_message()
				leave_screen()
				return
			go_back()

## A click on the menu itself is one on empty background: buttons and
## other controls stop theirs.
func _gui_input(event: InputEvent) -> void:
	if screen == "main" and is_instance_valid(_diamanda_stage) and _diamanda_stage.call("pointer",event,self):
		# Moving the view is no click on the background.
		_secret_count = 0
		_secret_press = -10
		accept_event()
		return
	if event is not InputEventMouseButton or not event.pressed or event.button_index != MOUSE_BUTTON_LEFT: return
	if screen != "main" or hosted or (runner_screen != null and is_instance_valid(runner_screen)): return
	var now := Time.get_ticks_msec() / 1000.0
	var running := _presses == _secret_press + 1 and now - _secret_time <= SECRET_GAP
	_secret_count = _secret_count + 1 if running else 1
	_secret_press = _presses
	_secret_time = now
	if _secret_count >= SECRET_CLICKS:
		_secret_count = 0
		open_runner()

## Opens the full-screen Gibberling run over the menu (this game's art;
## both games have the creatures and map pieces it uses).
func open_runner() -> ELLaneRunnerScreen:
	if runner_screen != null and is_instance_valid(runner_screen): return runner_screen
	runner_screen = ELLaneRunnerScreen.new()
	add_child(runner_screen)
	if _audio != null: _audio.stream_paused = true
	runner_screen.open(profile, option_settings().values)
	runner_screen.closed.connect(func():
		runner_screen = null
		if _audio != null: _audio.stream_paused = false
		sync_music())
	return runner_screen

## The check (OK) button of each screen, which Enter presses as the original
## dialogs' default button does (Esc stays the X / back button).
## The duel setup (DuStart) and the second game's chapter map (GMA6Start)
## take Enter too (player report #133).
const DEFAULT_BUTTONS := ["SBOK", "SCBOK", "CTOK", "CIStart", "SMStart", "MOOK", "OptionsOK", "OP_OK", "EHOK", "DuStart", "GMA6Start"]

## Enter: the save list's Load or Save, or the screen's check button when it
## is shown and enabled (any other check plate on the menu too, see
## ELCheckEnter). False when the screen has none.
## The optional left-hand 3D front menu can be traversed without a pointer.
## Original screens keep their prior keyboard behavior and signal wiring.
func _diamanda_menu_key(event: InputEventKey) -> bool:
	if not is_instance_valid(_diamanda_stage) or screen != "main" or not event.pressed or event.echo: return false
	var available: Array[BaseButton] = []
	for button: BaseButton in buttons.values():
		if is_instance_valid(button) and not button.disabled and button.is_visible_in_tree(): available.append(button)
	if available.is_empty(): return false
	var focus := get_viewport().gui_get_focus_owner()
	var at := available.find(focus)
	if event.keycode in [KEY_UP,KEY_DOWN,KEY_TAB]:
		var step := -1 if event.keycode == KEY_UP or (event.keycode == KEY_TAB and event.shift_pressed) else 1
		var next := (available.size()-1 if step < 0 else 0) if at < 0 else posmod(at+step,available.size())
		available[next].grab_focus()
		return true
	if at >= 0 and event.keycode in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:
		available[at].pressed.emit()
		return true
	return false

func press_default() -> bool:
	if screen in SAVE_SCREENS and mission_load_ui != null:
		mission_load_ui.confirm()
		return true
	for control: String in DEFAULT_BUTTONS:
		var button: BaseButton = buttons.get(control)
		if button == null or not is_instance_valid(button) or not button.is_visible_in_tree(): continue
		if not button.disabled: button.pressed.emit()
		return true
	var check := ELCheckEnter.target(get_viewport(), self)
	if check == null: return false
	ELCheckEnter.press(check)
	return true

# --- Shared panel helpers ----------------------------------------------------

func _square(control: String) -> CutButton:
	var button := CutButton.make(self, control, shift(control))
	if button == null: return null
	canvas.add_child(button)
	buttons[control] = button
	var tip: String = str(_controls.get(control, {}).get("ToolTip", ""))
	if not tip.is_empty() and text(tip) != tip: button.tooltip_text = text(tip)
	return button

## The face a control's text is drawn in. Both games read the Controls
## FontType keywords (EL1 ``, EL2 ``): Times or Courier pick
## that face, anything else is Arial; Header, Dark and Bold make it bold
## (face table {Arial, Courier New, Times New Roman}, ``).
func face_for(control: String) -> Font:
	# Captions built under a generic key: nearly every text control is
	# Header, Dark or Bold, so Arial Bold.
	if not _controls.has(control): return arial_bold
	var keywords: Variant = _controls.get(control, {}).get("FontType", [])
	var words: Array = keywords if keywords is Array else [keywords]
	if words.has("Times"): return serif
	if words.has("Courier"): return courier
	return arial_bold if words.has("Header") or words.has("Dark") or words.has("Bold") else arial

## Controls FontSize is the GDI cell height (CreateFontA with a positive
## height); Arial's cell is 1.117 em, so a 17 px cell is a 15 px em.
static func cell_em(cell: int) -> int:
	return maxi(1, roundi(cell / 1.117))

func _label(key: String, value: String, rect: Rect2, size_px: int, color := TITLE_INK, align := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var label := Label.new()
	label.text = value
	label.horizontal_alignment = align
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.clip_text = false
	label.add_theme_font_override("font", face_for(key))
	label.add_theme_font_size_override("font_size", cell_em(size_px))
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 1)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(label)
	ELMenuKit.place_text(label, rect)
	labels[key] = label
	return label

## Remake addition to the screens with a difficulty choice: the computer
## players' strength (ELAIChoice) as a strip of captioned dropdowns under the
## dialog, at the main menu's extra-mode row (`top`, CHOICE_TOP) and in its plates,
## leaving the original dialog as it is. Only the keys that matter in this
## game are shown (the second game has no map computer players to choose for).
## They show and change `ai_levels`.
func add_ai_choices(top := CHOICE_TOP, research_choice := false) -> Control:
	if option_settings() == null: return null
	if not ELAIChoice.valid(ai_levels): reset_ai()
	var strip := VBoxContainer.new()
	strip.name = "AiChoices"
	strip.add_theme_constant_override("separation", 6)
	var kit := ELMenuKit.for_profile(profile) if profile != null else null
	if kit != null: strip.theme = kit.theme()
	if arial != null: strip.add_theme_font_override("font", arial)
	var ai_row := HBoxContainer.new()
	ai_row.alignment = BoxContainer.ALIGNMENT_CENTER
	ai_row.add_theme_constant_override("separation", 26)
	strip.add_child(ai_row)
	for key: String in ["duel_ai", "world_ai"]:
		if not ELAIChoice.applies(key, edition): continue
		var pair := HBoxContainer.new()
		pair.add_theme_constant_override("separation", 8)
		ai_row.add_child(pair)
		var caption := Label.new()
		caption.text = ELRemakeText.t(ELAIChoice.caption(key), profile)
		caption.add_theme_font_size_override("font_size", 16)
		caption.add_theme_color_override("font_color", ELGameChoice.INK)
		caption.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
		caption.add_theme_constant_override("shadow_offset_x", 1)
		caption.add_theme_constant_override("shadow_offset_y", 1)
		caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		pair.add_child(caption)
		var pick := ELAIChoice.values_picker(ai_levels, key, profile)
		_ai_picks[key] = pick
		pick.custom_minimum_size = Vector2(184, 32)
		pick.add_theme_font_size_override("font_size", 16)
		pair.add_child(pick)
		pick.alignment = HORIZONTAL_ALIGNMENT_CENTER
		if kit == null: ELGameChoice.plain(pick)
	if edition == "el1":
		var rules := HBoxContainer.new()
		rules.alignment = BoxContainer.ALIGNMENT_CENTER
		rules.add_theme_constant_override("separation", 26)
		strip.add_child(rules)
		var monsters := HBoxContainer.new()
		monsters.add_theme_constant_override("separation", 4)
		rules.add_child(monsters)
		_fight_monsters = ELAIChoice.monster_checkbox(ai_levels, _ai_picks.world_ai)
		_fight_monsters.text = ELRemakeText.t(ELAIChoice.MONSTER_LABEL, profile)
		_fight_monsters.add_theme_font_size_override("font_size", 16)
		_fight_monsters.custom_minimum_size.y = 30
		monsters.add_child(_fight_monsters)
		var help := Button.new()
		help.name = "NeutralMonsterHelp"
		help.text = "?"
		help.tooltip_text = ELRemakeText.t("Help", profile)
		var help_text := ELRemakeText.t(ELAIChoice.MONSTER_HELP, profile)
		help.pressed.connect(func(): duel_ui.show_message(help_text, Callable(), false, 380.0))
		help.custom_minimum_size = Vector2(26, 30)
		help.add_theme_font_size_override("font_size", 16)
		for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
			help.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		monsters.add_child(help)
		_weekly_checkbox = CheckBox.new()
		_weekly_checkbox.name = "WeeklyEvents"
		_weekly_checkbox.text = ELRemakeText.t("Weekly events", profile)
		_weekly_checkbox.tooltip_text = ELRemakeText.t(ELAstronomicalEvents.HELP, profile)
		_weekly_checkbox.custom_minimum_size.y = 30
		_weekly_checkbox.add_theme_font_size_override("font_size", 16)
		for state: String in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
			_weekly_checkbox.add_theme_color_override(state, ELGameChoice.INK)
		_weekly_checkbox.button_pressed = weekly_events_choice()
		_weekly_checkbox.toggled.connect(func(on: bool): _weekly_events = on)
		rules.add_child(_weekly_checkbox)
		labels["weekly_events"] = _weekly_checkbox
		# First-game missions, campaign or single, but not the tutorial.
		if research_choice:
			var research := CheckBox.new()
			research.name = "ResearchRules"
			research.text = ELRemakeText.t("Research rules", profile)
			research.tooltip_text = ELRemakeText.t(ELFirstResearch.HELP, profile)
			research.custom_minimum_size.y = 30
			research.add_theme_font_size_override("font_size", 16)
			for state: String in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
				research.add_theme_color_override(state, ELGameChoice.INK)
			research.button_pressed = research_rules_choice()
			research.toggled.connect(func(on: bool): _research_rules = on)
			rules.add_child(research)
			labels["research_rules"] = research
	_show_ai()
	canvas.add_child(strip)
	# Resolve the inherited original-game theme before measuring its arrow.
	if kit != null:
		for pick: OptionButton in _ai_picks.values(): ELGameChoice._center_dropdown(pick)
	var size := strip.get_combined_minimum_size()
	strip.size = size
	if edition == "el1": top = minf(top, 666.0)
	var scale_to_fit := minf(1.0, minf(AI_CHOICES_WIDTH / maxf(size.x, 1.0), (DESIGN.y - 30.0 - top) / maxf(size.y, 1.0)))
	strip.scale = Vector2.ONE * scale_to_fit
	var drawn_size := size * scale_to_fit
	strip.position = Vector2(roundf((DESIGN.x - drawn_size.x) * 0.5), top)
	labels["ai_choices"] = strip
	return strip

func research_rules_choice() -> bool:
	if _research_rules == null:
		var preferences := option_settings()
		_research_rules = bool(chapter.get("research_rules", preferences.values.get("research_rules", false) if preferences != null else false))
	return bool(_research_rules)

## A new mission takes the global preference once; changing difficulty does
## not discard the mission's checkbox, and the global setting is untouched.
func weekly_events_choice() -> bool:
	if _weekly_events == null:
		var preferences := option_settings()
		_weekly_events = bool(chapter.get("astronomical_events", preferences.values.get("astronomical_events", true) if preferences != null else false))
	return bool(_weekly_events)

## Text control rectangle from the Controls registry, in the 1024 layout.
func control_rect(control: String) -> Rect2:
	var row: Dictionary = _controls.get(control, {})
	return Rect2(Vector2(float(row.get("Left", 0)), float(row.get("Top", 0))) + shift(control), Vector2(float(row.get("Width", 0)), float(row.get("Height", 0))))

func _text_box(rect: Rect2, value: String, size_px := 17, ink := BODY_INK, bbcode := false) -> RichTextLabel:
	text_box = RichTextLabel.new()
	text_box.bbcode_enabled = bbcode
	text_box.text = value
	text_box.position = rect.position
	text_box.size = rect.size
	text_box.scroll_active = true
	text_box.add_theme_font_override("normal_font", arial)
	text_box.add_theme_font_size_override("normal_font_size", size_px)
	text_box.add_theme_color_override("default_color", ink)
	if bbcode:
		text_box.add_theme_font_override("bold_font", arial_bold)
		text_box.add_theme_font_size_override("bold_font_size", size_px)
	text_box.get_v_scroll_bar().modulate = Color(1, 1, 1, 0)
	canvas.add_child(text_box)
	return text_box

## Plain text inside BBCode: opening brackets escaped.
static func _bb(value: String) -> String:
	return value.replace("[", "[lb]")

## One scrolled line of the description and info boxes, in pixels.
const TEXT_LINE := 20.0

func scroll_text(lines: int) -> void:
	if text_box == null: return
	var bar := text_box.get_v_scroll_bar()
	bar.value = clampf(bar.value + lines * TEXT_LINE, bar.min_value, bar.max_value)

## The current text box's original up/down arrows (three lines a press) and
## the scroller thumb in the column between them (labels.text_thumb).
func text_arrows(up_control: String, down_control: String) -> ELListThumb:
	var up := _square(up_control)
	var down := _square(down_control)
	if up != null: up.pressed.connect(scroll_text.bind(-3))
	if down != null: down.pressed.connect(scroll_text.bind(3))
	var thumb := ELListThumb.for_text(canvas, text_box, up, down, ELListThumb.art(profile), TEXT_LINE)
	if thumb != null: labels["text_thumb"] = thumb
	return thumb

## Front-end music (Resources/Music/<name>.mp3) at the music volume, repeating
## the whole track. It starts at once (a cut, no fade).
func play_music(name: String) -> bool:
	var path := profile.file("Resources/Music/" + name + ".mp3")
	if path.is_empty() or _audio == null: return false
	_finish_warm_job("music " + path)
	if not _music_streams.has(path): _music_streams[path] = _music_stream(path)
	_play(_music_streams[path], "music")
	_music_path = path
	return true

static func _music_stream(path: String) -> AudioStreamMP3:
	var stream := AudioStreamMP3.new()
	stream.data = FileAccess.get_file_as_bytes(path)
	stream.loop = true
	return stream

## Music from a file outside the archives (a custom map's own track).
func play_music_file(path: String, stream: AudioStream) -> void:
	if _audio == null or stream == null: return
	_play(stream, "music")
	_music_path = path

## One interface sound from the sound archive at the effects volume.
func play_sound(path: String) -> bool:
	var stream := ELAudio.sound(profile, path) if _audio != null else null
	if stream == null: return false
	_play(stream, "effects")
	return true

func _play(stream: AudioStream, channel: String) -> void:
	var preferences := option_settings() if settings != null else ELSettings.new()
	if settings == null:
		preferences.load_file(settings_path)
		preferences.use_edition(edition)
	_audio.stop()
	_music_path = ""
	_music_trim = 0.0
	_channel = channel
	_audio.stream = stream
	_audio.volume_db = _channel_db(preferences.values)
	_audio.play()

## Music sits at the level of the battle and map music.
func _channel_db(values: Dictionary) -> float:
	return linear_to_db(maxf(ELAudio.option_gain(float(values.get(_channel, 0.0)), edition), 0.0001)) - (6.0 if _channel == "music" else 0.0)

## Volume sliders changed while the menu plays.
func apply_volumes(values: Dictionary) -> void:
	ELUiSounds.use_volumes(values)
	if is_instance_valid(runner_screen) and runner_screen.audio != null: runner_screen.audio.apply_volumes(values)
	if briefing != null and values.has("effects"): briefing.set_volume(float(values.effects))
	if _audio != null and not _channel.is_empty(): _audio.volume_db = _channel_db(values) + _music_trim

## Remake setting "helper_overlay": remake-only English explanations.
func helper_overlay() -> bool:
	var values := option_settings()
	return values != null and bool(values.values.get("helper_overlay", false))

## A refusal the original has no text for: the explanation with the helper
## overlay, otherwise only the original Error sound.
func refuse(text: String, width := 300.0) -> void:
	if helper_overlay() and duel_ui != null: duel_ui.show_message(text, Callable(), false, width)
	elif profile != null: ELUiSounds.play(profile, ELUiSounds.ERROR)

## The preferences of the shown edition (the host's, or read from the file).
func option_settings() -> ELSettings:
	if settings == null:
		settings = ELSettings.new()
		settings.load_file(settings_path)
	settings.use_edition(edition)
	return settings

func preview_volumes(values: Dictionary) -> void:
	apply_volumes(values)
	settings_previewed.emit(values)

func stop_audio() -> void:
	_music_path = ""
	if _audio != null and _audio.playing: _audio.stop()

## The music file playing now ("" for none).
func music_path() -> String:
	return _music_path if _audio != null and _audio.playing else ""

func playing_interface() -> bool:
	if profile == null or music_path().is_empty(): return false
	return music_path() == profile.file("Resources/Music/interface.mp3") or music_path() == _island_music

## The island map of the Allods campaign has a track of Evil Islands. The
## interface music plays on until it is read; it then stays through the
## chapter's loading as the interface music does.
var _island_music := ""
var _island_wanted := ""
var _island_due := false
var _music_trim := 0.0

func _start_island_music(source: ELProfile) -> void:
	var music := ELAdventureAudio.IslandMusic
	music.fetch(source, get_tree())
	var row := int(Dictionary(_first_scenario().get(ELSecondCampaign.KEY, {})).get("row", 0))
	var chapters := ELAllodsCampaignProfile.chapters()
	var track: String = music.island(source, chapters[row] if row >= 0 and row < chapters.size() else {})
	if track.is_empty() or not interface_music or hosted: return
	var path: String = music.files(source)[track]
	_island_wanted = path
	if music_path() == path: return
	var end: float = music.loop_end(track)
	_island_due = true
	_warm_run("music " + path, func(result: Dictionary): music.read(path, end, result), func(result: Dictionary):
		if path != _island_wanted: return
		_island_due = false
		if screen != "map" or not is_visible_in_tree() or not result.get("stream") is AudioStreamMP3 or (_audio.playing and not playing_interface()): return
		play_music_file(path, result.stream)
		_music_trim = music.trim(track, music.MENU_LEVEL)
		_audio.volume_db += _music_trim
		_island_music = path
		ELCrashReport.trace("island map music: %s" % track))
	set_process(true)

## True while an opaque screen of the game's own menu holds the sound.
func music_owned() -> bool:
	return _music_owned

## Applies the interface-music contract to the screen now shown.
func sync_music() -> void:
	if is_visible_in_tree(): hold_music = false
	var held := hold_music and interface_music and not hosted and playing_interface()
	var owned := interface_music and not hosted and (is_visible_in_tree() or held) and not overlay()
	if owned != _music_owned:
		_music_owned = owned
		music_owner_changed.emit(owned)
	if not interface_music or hosted: return
	if is_instance_valid(runner_screen):
		if _audio != null: _audio.stream_paused = true
		return
	if not is_visible_in_tree():
		if not held: stop_audio()
		return
	if not owned:
		if playing_interface(): stop_audio()
		return
	if screen in ["credits", "hall_of_fame"] or playing_interface() or (screen == "map" and _island_due): return
	play_music("interface")

## Ends hold_music: a hidden menu stops the interface music.
func release_music() -> void:
	if not hold_music: return
	hold_music = false
	if _audio != null: sync_music()

func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and _audio != null:
		sync_music()
		if briefing != null and not is_visible_in_tree(): briefing.stop_voice()

func _campaign(id: String) -> ELCampaign:
	var data := ELCampaign.new()
	var source := _campaign_source(id)
	return data if source != null and data.load_campaign(source, id) else null

## The mounted game a campaign is read from: the story campaign with Evil
## Islands brings its own chapters, texts and voices. Null when it cannot be
## opened.
func _campaign_source(id: String) -> ELProfile:
	return ELAllodsCampaignProfile.of(profile) if edition == "el2" and id == ELAllodsCampaignProfile.CAMPAIGN else profile

# --- Campaign choice ---------------------------------------------------------

func _build_campaigns() -> void:
	if edition == "el1":
		_label("caption", text("CtrlSCCaption"), control_rect("SCCaption"), 17)
	else:
		_label("caption", text("CtrlSCHdr"), control_rect("SCHdr"), 17)
	var choices: Array = CARDS[edition]
	if edition == "el2" and _campaign_offer:
		choices = [{"id": str(second.current), "hole": Rect2(400, 185, 223, 341), "name": "SCCenter", "title": "T_SC_CAMP_" + str(second.current).to_upper(), "caption": "SCDesc3"}]
	var three_cards := ELAllodsCampaignCard.offered(self)
	if three_cards: choices = ELAllodsCampaignCard.cards(self)
	for card: Dictionary in choices:
		var data := _campaign(card.id)
		if data == null: continue
		var button := CardButton.new()
		button.menu = self
		button.campaign = card.id
		button.pieces = []
		for part: Array in PORTRAITS[edition].get(card.id, []):
			var texture := texture_named(part[0])
			if texture != null: button.pieces.append({"texture": texture, "source": part[1], "at": part[2]})
		button.position = card.hole.position
		button.size = card.hole.size
		button.scale = Vector2.ONE * float(card.get("scale", 1.0))
		button.tooltip_text = data.title
		canvas.add_child(button)
		if card.id == ELAllodsCampaignCard.ID:
			ELAllodsCampaignCard.picture(self, false, button.show_picture)
		cards.append(button)
		# Both games play swapcampaign.wav when another card is chosen.
		ELUiSounds.silence(button)
		button.pressed.connect(func():
			if selected_campaign != card.id: ELUiSounds.play(profile, "Buttons/swapcampaign.wav")
			select_campaign(card.id))
		button.gui_input.connect(func(event: InputEvent):
			if event is InputEventMouseButton and event.double_click and event.button_index == MOUSE_BUTTON_LEFT: _confirm_campaign())
		var title: String = card.heading if card.has("heading") else text(card.title) if card.has("title") else data.title
		_label("card_" + card.id, title, control_rect(card.name) if not three_cards else ELAllodsCampaignCard.area(card.id, control_rect("SCCenter")), 17)
		if card.has("caption"):
			# Regular Arial ~15 px centred under its card, gold at its card's
			# opacity (grey until chosen; measured on the original).
			var below := control_rect(card.caption)
			# The original keeps each caption on one line (wider than the 160 px control).
			below.size.x = maxf(below.size.x, 300.0)
			below.position.x = card.hole.get_center().x - below.size.x * 0.5
			if three_cards: below = ELAllodsCampaignCard.area(card.id, Rect2(control_rect("SCDesc3").position, Vector2(ELAllodsCampaignCard.STEP - 4.0, below.size.y)))
			var caption := _label("caption_" + card.id, data.title, below, 16, GOLD_INK)
			caption.add_theme_font_override("font", arial)
			caption.add_theme_font_size_override("font_size", 15)
			caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			caption.vertical_alignment = VERTICAL_ALIGNMENT_TOP
			button.caption = caption
	var back := _square("SCBack")
	if back != null: back.pressed.connect(go_back)
	var start := _square("SCStart")
	if start != null:
		start.pressed.connect(_confirm_campaign)
		start.disabled = selected_campaign.is_empty()
	var info := _square("SCInfo")
	if info != null:
		info.disabled = selected_campaign.is_empty()
		info.pressed.connect(func(): _open_legend("campaigns"))
	if edition == "el1":
		# Every visit starts with no side chosen and Start disabled; coming
		# back from the blazon choice keeps the side.
		if previous_screen != "blazon":
			selected_campaign = ""
			ELPlayerProfile.choose_starter_blazon()
		blazon_ui.build_campaign()
		select_campaign(selected_campaign, true)
	else:
		# The original opens with no campaign chosen (Info and Start dimmed);
		# coming back from the campaign description keeps the choice.
		if previous_screen != "legend": selected_campaign = ""
		select_campaign(selected_campaign, true)

## Chooses a campaign card (id "" for none): the chosen card fades up, the
## others back down (`at_once` skips the fade, when the screen opens).
func select_campaign(id: String, at_once := false) -> void:
	selected_campaign = id
	if edition == "el1" and blazon_ui != null: blazon_ui.side_chosen(id)
	for card: CardButton in cards:
		card.chosen = card.campaign == id
		card.fade.choose(card.chosen, at_once)
		card.refresh()
	for control: String in ["SCStart", "SCInfo"]:
		if buttons.has(control): buttons[control].disabled = id.is_empty()

## Remake keys on the campaign choice: Left / Right choose the card beside
## the chosen one (as a click would), Enter starts the chosen campaign.
func campaign_key(keycode: int) -> bool:
	if keycode in [KEY_ENTER, KEY_KP_ENTER]:
		if selected_campaign.is_empty(): return false
		_confirm_campaign()
		return true
	if not keycode in [KEY_LEFT, KEY_RIGHT] or cards.is_empty(): return false
	var at := -1
	for index in cards.size():
		if cards[index].campaign == selected_campaign: at = index
	var next := (0 if keycode == KEY_RIGHT else cards.size() - 1) if at < 0 else clampi(at + (1 if keycode == KEY_RIGHT else -1), 0, cards.size() - 1)
	if next != at: cards[next].pressed.emit()
	return true

func _confirm_campaign() -> void:
	if selected_campaign.is_empty(): return
	campaign_data = _campaign(selected_campaign)
	if campaign_data == null: return
	if edition == "el2" and _campaign_offer:
		use_ai(ELAIChoice.from_scenario({ELSecondCampaign.KEY: second}))
		_campaign_offer = false
		if ELSecondCampaign.is_interlude(second): start_campaign()
		else: show_screen("map")
		return
	difficulty = 1
	ai_levels.clear()
	_weekly_events = null
	_research_rules = null
	if edition == "el1": _open_legend("mission")
	else:
		if selected_campaign == ELSecondCampaign.STANDALONE: second = ELSecondCampaign.new_story(difficulty)
		else:
			second = ELSecondCampaign.new_game(difficulty)
			ELSecondCampaign.begin(second, selected_campaign)
		show_screen("map")

## Second game: the global map for the chapter the progress points at, after a
## chapter result or when the between-chapter autosave is loaded.
func show_campaign_map(progress: Dictionary) -> bool:
	if not ELSecondCampaign.valid(progress) or str(progress.current).is_empty(): return false
	if edition != "el2" and not use_edition("el2"): return false
	var data := _campaign(str(progress.current))
	if data == null or int(progress.row) >= data.scenarios.size(): return false
	second = ELSecondCampaign.normalized(progress)
	campaign_data = data
	selected_campaign = data.id
	difficulty = int(second.difficulty)
	use_ai(ELAIChoice.from_scenario({ELSecondCampaign.KEY: second}))
	_campaign_offer = int(second.counter) > 0 and int(second.index) == 0 and int(second.row) == 0 and Dictionary(second.intermission).is_empty()
	show_screen("campaigns" if _campaign_offer else "map")
	return true

func _between_chapters() -> bool:
	return edition == "el2" and not second.is_empty() and (int(second.counter) > 0 or int(second.index) > 0 or not Dictionary(second.intermission).is_empty())

## Campaign legend: the campaign description on the CampaignText panel.
func _open_legend(next: String) -> void:
	if campaign_data == null or campaign_data.id != selected_campaign: campaign_data = _campaign(selected_campaign)
	if campaign_data == null: return
	_legend_next = next
	_legend_voice = ELBriefingVoice.text_file(campaign_data.description_key) if edition == "el2" else ""
	show_screen("legend")

func _build_legend() -> void:
	var body := campaign_data.description if campaign_data != null else ""
	if edition == "el2":
		_label("caption", text("CtrlCTHdr"), control_rect("CTHdr"), 17)
		_story_box(_story_column(control_rect("CTScrollBounds")), body, STORY_INK_SECOND)
		text_arrows("CTUp", "CTDown")
		# The original's text window speaks its text key at once.
		if briefing != null: briefing.start(_campaign_source(selected_campaign), _legend_voice, _effects_volume())
		_legend_voice = ""
	else:
		# The original keeps the campaign-choice title over the legend.
		_label("caption", text("CtrlSCCaption"), control_rect("SCCaption"), 17)
		# The first-game CTText control carries no rectangle; column, size and
		# colour measured on the original (Arial-like
		# 19 px, 22 px pitch, cream-gold, left ~240, wrapping at ~780).
		_story_box(STORY_COLUMN_FIRST, body, GOLD_INK)
		if campaign_data != null and briefing != null:
			briefing.start(profile, ELBriefingVoice.campaign_file(campaign_data.guid), _effects_volume())
	var back := _square("CTBack")
	if back != null: back.pressed.connect(go_back)
	var ok := _square("CTOK")
	if ok != null: ok.pressed.connect(func():
		if _legend_next == "mission": show_screen("mission")
		else: show_screen(_legend_next))

## Remake: the campaign description (and the second game's chapter briefing on
## the same panel) is set alike in both games, after the first game's measured
## page: a 532 px column of 19 px text at a 22 px pitch, paragraphs apart,
## scrolling when longer than the panel. The second game's own CTScrollBounds
## rectangle filled the dark panel edge to edge in small type; its column is
## now the first game's width, centred in that rectangle, with the same top
## and bottom margins, in the second game's grey-parchment header ink.
const STORY_SIZE := 19
const STORY_PITCH := 22.0
const STORY_COLUMN_FIRST := Rect2(240, 149, 532, 460)
const STORY_MARGIN := Vector2(24, 20)
const STORY_INK_SECOND := TITLE_INK

## The column inside the second game's text bounds: at most the first game's
## width, centred, never wider than the bounds less the side margins.
static func _story_column(bounds: Rect2) -> Rect2:
	var width := minf(STORY_COLUMN_FIRST.size.x, bounds.size.x - 2.0 * STORY_MARGIN.x)
	var height := bounds.size.y - 2.0 * STORY_MARGIN.y
	if width <= 0.0 or height <= 0.0: return bounds
	return Rect2(Vector2(floorf(bounds.get_center().x - width * 0.5), bounds.position.y + STORY_MARGIN.y), Vector2(width, height))

func _story_box(rect: Rect2, value: String, ink: Color) -> RichTextLabel:
	var box := _text_box(rect, _story_text(value), STORY_SIZE, ink)
	box.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.clip_contents = true
	# Arial's 19 px line is about 21.8 px; the original pitch is 22.
	box.add_theme_constant_override("line_separation", maxi(0, roundi(STORY_PITCH - arial.get_height(STORY_SIZE))))
	return box

## Story text as the column shows it: Windows line ends and stray edges
## removed, each paragraph followed by a blank line.
static func _story_text(value: String) -> String:
	var paragraphs := PackedStringArray()
	for paragraph: String in value.replace("\r\n", "\n").replace("\r", "\n").split("\n\n"):
		var line := paragraph.strip_edges()
		if not line.is_empty(): paragraphs.append(line)
	return "\n\n".join(paragraphs)

# --- First game: mission description ----------------------------------------

func _build_mission() -> void:
	_label("caption", text("CtrlCICaption"), control_rect("CICaption"), 17)
	var scenario := _first_scenario()
	var header := _map_header(str(scenario.get("file_name", "")))
	var name_rect := control_rect("CIMissName")
	_label("mission_name", text(header.get("title", "")), name_rect, 18)
	# Story, then the objective headers (CIMissObj1/Win1/Lose1, FontType Header:
	# centred bold gold) over their values (regular Arial), with a blank
	# line between sections (measured on the original).
	var parts: Array[String] = []
	for key: String in ["description"]:
		if not header.get(key, "").is_empty(): parts.append(_bb(text(header[key])))
	for pair: Array in [["CtrlCIMissObj1", "objective"], ["CtrlCIMissWin1", "win_condition"], ["CtrlCIMissLose1", "lose_condition"]]:
		if not header.get(pair[1], "").is_empty():
			parts.append("[center][b][color=#%s]%s[/color][/b][/center]\n%s" % [GOLD_INK.to_html(false), _bb(text(pair[0])), _bb(text(header[pair[1]]))])
	_text_box(control_rect("CIMissDesc"), "\n\n".join(parts), 15, VALUE_INK, true)
	text_box.add_theme_constant_override("line_separation", 3)
	text_arrows("CIScrollRU", "CIScrollRD")
	for index in 5:
		var radio := _square("CIDiff%d" % (index + 1))
		if radio == null: continue
		radio.active = index == difficulty
		radio.pressed.connect(func(): set_difficulty(index))
	# A campaign mission may take the Research rules too; the tutorial not.
	add_ai_choices(CHOICE_TOP, edition == "el1" and not bool(scenario.get("tutorial", false)))
	var start := _square("CIStart")
	if start != null:
		start.pressed.connect(start_campaign)
		var back := Button.new()
		back.name = "CIBack"
		back.text = ELRemakeText.t("Back", profile)
		back.position = start.position - Vector2(104, 0)
		back.size = Vector2(92, start.size.y)
		back.focus_mode = Control.FOCUS_NONE
		ELGameChoice.plain(back)
		ELUiSounds.bind(back, profile)
		back.pressed.connect(go_back)
		canvas.add_child(back)
		buttons[back.name] = back
	if edition == "el1":
		_add_chapter_movie(scenario)
		_add_chapter_players(scenario)
		if briefing != null: briefing.start(profile, ELBriefingVoice.mission_file(scenario), _effects_volume(), ELBriefingVoice.INFO_DELAY, text_box)

## First game: the chapter's own movie (`movie` of its campaign row, the
## campaign map drawing the route to it) plays once in the screen's left frame
## and stays on its last frame. Silent; no movie when the Video setting is off.
const CHAPTER_MOVIE_RECT := Rect2(163, 113, 346, 537)

func _add_chapter_movie(scenario: Dictionary) -> void:
	var movie := str(scenario.get("movie", ""))
	if movie.is_empty(): return
	var player := ELMoviePlayer.new()
	player.name = "ChapterMovie"
	player.embedded = true
	player.position = CHAPTER_MOVIE_RECT.position
	player.size = CHAPTER_MOVIE_RECT.size
	canvas.add_child(player)
	labels["chapter_movie"] = player
	player.play(ELMoviePlayer.item(profile, movie))

## First game: the chapter's players in the 2x4 slot grid. The campaign info
## screen fills the Single screen's player-slot panel from the chapter map's
## header and puts the human in the row's `player` slot
## (with player - 1), so each map player shows its race plate,
## controller, relation to the human, blazon and name; the human cell shows the
## player's name and blazon. Display only here [A: no slot or blazon clicks].
func _add_chapter_players(scenario: Dictionary) -> void:
	var entry := ELSingleScenario.read_header(profile, str(scenario.get("file_name", "")))
	if entry.get("players", []).is_empty(): return
	var slots := ELSingleSlots.new()
	slots.setup(self)
	slots.name = "ChapterPlayers"
	slots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(slots)
	labels["players"] = slots
	slots.show_entry(entry)
	var human := int(scenario.get("player", 1))
	for slot in slots.count():
		if int(slots.player(slot).get("id", -1)) == human: slots.human = slot
	slots._sync_edits()
	var name := str(scenario.get("player_name", ""))
	for slot in slots.edits.size():
		var edit: LineEdit = slots.edits[slot]
		edit.editable = false
		edit.focus_mode = Control.FOCUS_NONE
		edit.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if slot == slots.human and not name.is_empty(): edit.text = name.left(ELPlayerProfile.SLOT_NAME_LIMIT)

func _first_scenario() -> Dictionary:
	if edition == "el1" and not chapter.is_empty(): return chapter.duplicate()
	if campaign_data == null or campaign_data.scenarios.is_empty(): return {}
	if edition == "el2" and not second.is_empty() and second.current == campaign_data.id:
		second.difficulty = clampi(difficulty, 0, ELSecondCampaign.DIFFICULTIES - 1)
		var source := _campaign_source(campaign_data.id)
		return ELSecondCampaign.chapter(source, second) if source != null else {}
	var row: Dictionary = campaign_data.scenarios[0].duplicate()
	row.campaign = campaign_data.id
	if edition == "el1":
		# The typed name and chosen blazon go with the campaign.
		row.player_name = ELPlayerProfile.current_name(profile)
		row.logo = ELPlayerProfile.blazon.x
		row.colour = ELPlayerProfile.blazon.y
	return row

## Scenario header fields from the original map document.
func _map_header(map_id: String) -> Dictionary:
	var path := profile.file(ELSingleScenario.map_path(map_id) + ".map")
	if path.is_empty(): return {}
	var head := FileAccess.get_file_as_bytes(path).slice(0, 8192).get_string_from_ascii()
	var result := {}
	for key: String in ["title", "objective", "win_condition", "lose_condition", "description"]:
		var start := head.find("<" + key + ">")
		var stop := head.find("</" + key + ">")
		if start >= 0 and stop > start: result[key] = head.substr(start + key.length() + 2, stop - start - key.length() - 2).strip_edges()
	return result

## First game: the campaign info screen for the chapter that follows a chapter
## result (the scenario row carries its campaign), with the difficulty kept.
## A row with "branch_choices" (two candidate chapters) shows the branch
## choice first.
func show_chapter_info(scenario: Dictionary, chosen_difficulty: int) -> bool:
	if edition == "el1" and scenario.get("branch_choices", []).size() == 2:
		branch_ui.open(scenario.branch_choices, chosen_difficulty)
		return true
	if edition != "el1" or scenario.is_empty() or str(scenario.get("campaign", "")).is_empty(): return false
	campaign_data = _campaign(str(scenario.campaign))
	if campaign_data == null: return false
	selected_campaign = campaign_data.id
	difficulty = clampi(chosen_difficulty, 0, 4)
	chapter = scenario.duplicate()
	_weekly_events = scenario.get("astronomical_events", null)
	use_ai(ELAIChoice.from_scenario(scenario))
	show_screen("mission")
	return true

func _effects_volume() -> float:
	var preferences := option_settings() if settings != null else ELSettings.new()
	if settings == null:
		preferences.load_file(settings_path)
		preferences.use_edition(edition)
	return float(preferences.values.get("effects", 1.0))

func set_difficulty(index: int) -> void:
	difficulty = index
	reset_ai()
	for control: String in buttons:
		if control.begins_with("CIDiff") or control.begins_with("GMA6Diff"):
			buttons[control].active = int(control.right(1)) - 1 == index

func start_campaign() -> void:
	var scenario := _first_scenario()
	if scenario.is_empty(): return
	campaign_requested.emit(edition, with_ai(scenario), difficulty)

## The difficulty's computer players' strength (ELAIChoice.defaults) in
## `ai_levels`, shown on the dropdowns.
func reset_ai() -> void:
	ai_levels.merge(ELAIChoice.defaults(difficulty, option_settings()), true)
	_show_ai()

## `levels` (a chapter's carried ones) in `ai_levels`, else the difficulty's.
func use_ai(levels: Dictionary) -> void:
	ai_levels.clear()
	if ELAIChoice.valid(levels):
		ai_levels.merge(ELAIChoice.normalized(levels), true)
		_show_ai()
	else: reset_ai()

func _show_ai() -> void:
	for key: String in _ai_picks:
		if is_instance_valid(_ai_picks[key]): ELAIChoice.display(_ai_picks[key], int(ai_levels[key]))
	if is_instance_valid(_fight_monsters):
		ELAIChoice.display_monsters(_fight_monsters, _ai_picks.world_ai, ai_levels)

## A chapter row being begun with the levels shown (`ai_levels`).
func with_ai(row: Dictionary) -> Dictionary:
	if not ELAIChoice.valid(ai_levels): reset_ai()
	var result := row.duplicate()
	result.ai = ELAIChoice.normalized(ai_levels)
	if edition == "el1":
		if _weekly_events == null and row.has("astronomical_events"): _weekly_events = bool(row.astronomical_events)
		result.astronomical_events = weekly_events_choice()
		if not bool(row.get("tutorial", false)): result.research_rules = research_rules_choice()
	return result

# --- Second game: campaign map -------------------------------------------------

func _build_map() -> void:
	var scenario := _first_scenario()
	var source := _campaign_source(campaign_data.id)
	if source == null:
		show_screen.call_deferred("campaigns")
		return
	# The Allods campaign crosses its own island, as Evil Islands shows it.
	var island := ELAllodsIslandMap.make(self, int(Dictionary(scenario.get(ELSecondCampaign.KEY, {})).get("row", 0)))
	var heading := control_rect("GMA6Header")
	var lower := 0.0
	if island != null:
		canvas.add_child(island)
		labels["island"] = island
		_start_island_music(source)
		art.visible = false
		heading.position.y += ELAllodsIslandMap.TITLE_UP
		lower = ELAllodsIslandMap.BUTTONS_DOWN
	_label("caption", source.text(str(scenario.get("header", "CtrlGMA6Header"))), heading, 18)
	var clip_rect := control_rect("GMA6MapClip")
	var bytes := profile.read("textures", "interface/globalmap/globalmap.mmp")
	var image := Image.new()
	# The world map is stored as a plain BMP inside the texture archive.
	if island == null and not bytes.is_empty() and image.load_bmp_from_buffer(bytes) == OK:
		var map := MapView.new()
		map.map = ImageTexture.create_from_image(image)
		map.position = clip_rect.position
		map.size = clip_rect.size
		map.clip_contents = true
		var progress: Dictionary = scenario.get(ELSecondCampaign.KEY, {})
		var paths := journey(campaign_data.id, int(progress.get("index", 0)), int(progress.get("row", 0)), Array(progress.get("played", [])))
		for part in paths.size():
			if part < paths.size() - 1: map.past.append_array(paths[part])
			else: map.current = paths[part]
		# No journey file: the hero stands at the row's own map point.
		map.marker = map.current[-1] if not map.current.is_empty() else Vector2(float(scenario.get("map_x", 0)), float(scenario.get("map_y", 0)))
		if map.current.is_empty(): map.current.append(map.marker)
		map.started = Time.get_ticks_msec()
		var symbols := profile.texture("Interface/world_symbols_map")
		if symbols != null and MAP_FIGURES.has(campaign_data.id):
			map.figure = symbols
			map.figure_rect = MAP_FIGURES[campaign_data.id]
		if campaign_data.id == ELAllodsCampaignCard.ID:
			ELAllodsCampaignCard.picture(self, true, map.show_figure)
		# The towns and places named on the map (#153).
		map.locations = map_locations(profile)
		map.mouse_filter = Control.MOUSE_FILTER_PASS if not map.locations.is_empty() else Control.MOUSE_FILTER_IGNORE
		canvas.add_child(map)
		labels["map"] = map
	var back := _square("GMA6Back")
	if back != null: back.pressed.connect(go_back)
	for index in 3:
		var radio := _square("GMA6Diff%d" % (index + 1))
		if radio == null: continue
		radio.active = index == difficulty
		radio.pressed.connect(func(): set_difficulty(index))
	# The campaign map's dialog reaches lower than the others.
	add_ai_choices(CHOICE_TOP + 14.0 + lower)
	var briefing := _square("GMA6Briefing")
	if briefing != null: briefing.pressed.connect(_open_briefing)
	var start := _square("GMA6Start")
	if start != null: start.pressed.connect(start_campaign)
	for button: Control in buttons.values(): button.position.y += lower
	# The buttons' and places' tooltips in the original frame, also on a right
	# click (#153).
	var tips := ELCombatTooltip.new()
	canvas.add_child(tips)
	tips.setup(profile)

## Second game: the places named on the campaign map, from regs
## GlobalMap\GlobalMap.reg: an int count, then per place its rectangle (left,
## top, right, bottom, ints in map clip pixels) and its tooltip key
## (MT_GMAP_TT_*), zero-terminated. [{rect, text}]; empty when unreadable.
static func map_locations(source: ELProfile) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var bytes := source.read("regs", "globalmap/globalmap.reg")
	if bytes.size() < 4: return result
	var count := bytes.decode_u32(0)
	var at := 4
	for index in mini(count, 256):
		if at + 16 > bytes.size(): break
		var left := bytes.decode_s32(at)
		var top := bytes.decode_s32(at + 4)
		var right := bytes.decode_s32(at + 8)
		var bottom := bytes.decode_s32(at + 12)
		at += 16
		var end := bytes.find(0, at)
		if end < 0: break
		var key := bytes.slice(at, end).get_string_from_ascii()
		at = end + 1
		var label := source.text(key)
		if right > left and bottom > top and not label.is_empty() and label != key:
			result.append({"rect": Rect2(left, top, right - left, bottom - top), "text": label})
	return result

## Second game: the journey on the campaign map. Each chapter has a point list
## in regs `GlobalMap\<campaign><n>.reg` (int count, then x, y pairs in map
## clip pixels). The screen loads the files of the chapters played so far and
## the current one: earlier files are drawn as grey dots, the
## current file as red dots, and the hero figure stands centred on the current
## file's last point. White's third to fifth chapters have an "a"
## file for the order 52 then 53 and a "b" file for 53 then 52 (the paths end
## at those missions' map places). Returns one point list per file.
func journey(campaign: String, index: int, row: int, played: Array = []) -> Array:
	var result: Array = []
	# White: was mission 52 (row 2) played before 53 (row 3)? Known from the
	# current row while the pair is played, and from the rows already won after
	# it; a progress without that record assumes the "a" order.
	var order := "a"
	if index == 2 or index == 3: order = "a" if (row == 2) == (index == 2) else "b"
	elif index > 3 and played.size() > 2: order = "a" if int(played[2]) == 2 else "b"
	for chapter in index + 1:
		var name := campaign + str(chapter + 1)
		if campaign == ELSecondCampaign.FINAL and chapter >= 2: name += order
		var source := _campaign_source(campaign)
		if source == null: return result
		var bytes := source.read("regs", "GlobalMap/%s.reg" % name)
		if bytes.size() < 4: continue
		var count := bytes.decode_s32(0)
		var points: Array[Vector2] = []
		for point in clampi(count, 0, (bytes.size() - 4) / 8):
			points.append(Vector2(bytes.decode_s32(4 + point * 8), bytes.decode_s32(8 + point * 8)))
		if not points.is_empty(): result.append(points)
	return result

func _open_briefing() -> void:
	var source := _campaign_source(campaign_data.id)
	if source == null:
		show_screen("campaigns")
		return
	var scenario := _first_scenario()
	_legend_voice = ELBriefingVoice.text_file(str(scenario.get("briefing", "")))
	# The island has the words beside it: the narrator reads them there.
	if labels.get("island") is ELAllodsIslandMap:
		if briefing != null: briefing.start(source, _legend_voice, _effects_volume())
		_legend_voice = ""
		return
	show_screen("legend")
	labels.caption.text = source.text(str(scenario.get("header", "")))
	text_box.text = _story_text(source.text(str(scenario.get("briefing", ""))))
	_legend_next = "map"

## Original multi-part text button: left cap, stretched middle, right cap,
## pressed variant and lit overlay, with the caption from the text tables.
## Remake: the main menu buttons' art at SMALL_PLATE of their size, for the
## remake's own buttons under the menus (ELGameChoice.plain): the resting,
## lit and pushed looks of the page's first button, composed at their
## narrowest (both caps and one middle piece) into nine-patch plates whose
## caps keep their size and whose middle repeats. Made once per game.
const SMALL_PLATE := 0.9
var _small_plates: Dictionary = {}

## The same plates for a screen that has no menu of its own beside it.
static func plates_of(source: ELProfile) -> Dictionary:
	if source == null or not supports(source): return {}
	var menu := ELFrontMenu.new()
	menu.edition = source.id
	menu.profile = source
	var index := _index(source)
	menu._paths = index.paths
	menu._rows = index.rows
	menu._controls = index.controls
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Times New Roman", "Liberation Serif", "DejaVu Serif", "Noto Serif", "serif"])
	menu.serif = font
	menu.arial = font
	menu.arial_bold = font
	menu.courier = font
	var looks := menu.small_plates()
	menu.free()
	return looks

func small_plates() -> Dictionary:
	if _small_plates.has(profile): return _small_plates[profile]
	var looks := {}
	var main: Array = SCREENS.get(edition, {}).get("main", {}).get("buttons", [])
	var button: TextButton = TextButton.make(self, main[0], 140.0, 16) if not main.is_empty() else null
	if button != null:
		var layers := {"normal": ["normal"], "hover": ["normal", "hover"], "pressed": ["pressed"], "hover_pressed": ["pressed", "hover_pressed"]}
		var caps := Vector2.ZERO
		for part: Dictionary in button.states.get("normal", []):
			if part.type == "Type5": caps.x = part.rect.size.x
			if part.type == "Type7": caps.y = part.rect.size.x
		for look: String in layers:
			var picture := Image.create(140, 57, false, Image.FORMAT_RGBA8)
			for layer: String in layers[look]: _paint_parts(picture, button, button.states.get(layer, []), look.contains("pressed"))
			if picture.is_invisible(): continue
			picture.resize(roundi(140 * SMALL_PLATE), roundi(57 * SMALL_PLATE), Image.INTERPOLATE_LANCZOS)
			var style := StyleBoxTexture.new()
			style.texture = ImageTexture.create_from_image(picture)
			style.texture_margin_left = ceilf(caps.x * SMALL_PLATE)
			style.texture_margin_right = ceilf(caps.y * SMALL_PLATE)
			style.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
			var padding := maxf(16.0, maxf(caps.x, caps.y) * SMALL_PLATE * 0.6)
			style.content_margin_left = padding
			style.content_margin_right = padding
			style.content_margin_top = 3
			style.content_margin_bottom = 3
			looks[look] = style
		button.free()
		if looks.has("normal") and looks.has("hover") and looks.has("pressed"):
			if not looks.has("hover_pressed"): looks.hover_pressed = looks.pressed
			var dim: StyleBoxTexture = looks.normal.duplicate()
			dim.modulate_color = Color(0.6, 0.6, 0.6)
			looks.disabled = dim
			looks.font = face_for(main[0])
		else: looks = {}
	_small_plates[profile] = looks
	return looks

## Paints a TextButton state's pieces into `picture` as the button draws
## them at its narrowest (TextButton._draw_parts).
func _paint_parts(picture: Image, button: TextButton, parts: Array, pushed: bool) -> void:
	for part: Dictionary in parts:
		var texture: Texture2D = part.texture
		var image := texture.get_image()
		if image == null: continue
		if image.is_compressed(): image.decompress()
		image.convert(Image.FORMAT_RGBA8)
		var inset := TextButton.SHARP_PRESSED_INSET if pushed and texture.has_meta(ELIconUpscale.ORIGINAL) else 0.0
		# Trimmed as TextButton._draw_parts trims them: the caps lose only their
		# inner join, and the middle piece widens over both joins, so the
		# repeated middle of the plate carries no blank columns.
		var source: Rect2 = part.source
		var rect: Rect2 = part.rect
		var x := rect.position.x - button.design_left
		var width := rect.size.x
		match part.type:
			"Type6":
				source = source.grow_individual(-inset, 0, -inset, 0)
				x -= inset
				width += inset * 2.0
			"Type7":
				source = source.grow_individual(-inset, 0, 0, 0)
				x += inset
				width -= inset
			_:
				source = source.grow_individual(0, 0, -inset, 0)
				width -= inset
		var scale := Vector2(image.get_size()) / Vector2(texture.get_size()).max(Vector2.ONE)
		var region := Rect2i(Vector2i((source.position * scale).round()), Vector2i((source.size * scale).round()))
		if region.size.x <= 0 or region.size.y <= 0: continue
		var piece := image.get_region(region)
		var drawn := Vector2i(roundi(width), roundi(rect.size.y))
		if drawn.x <= 0 or drawn.y <= 0: continue
		piece.resize(drawn.x, drawn.y, Image.INTERPOLATE_BILINEAR)
		var y := rect.position.y - button.position.y + button._top_shift()
		picture.blend_rect(piece, Rect2i(Vector2i.ZERO, piece.get_size()), Vector2i(roundi(x), roundi(y)))

class TextButton extends BaseButton:
	# The pressed atlas separates its pieces with blank columns. Sharpening
	# bleeds those edges into the face, so trim the joins before repeating it.
	const SHARP_PRESSED_INSET := 4.0

	var menu: ELFrontMenu
	var caption := ""
	var font_size := 24
	var states: Dictionary = {}
	var design_left := 375.0

	static func make(owner: ELFrontMenu, control: String, width: float, size_px: int) -> TextButton:
		var lefts := owner.rows(control, ["Free", "Type5"], ["Light"])
		if lefts.is_empty(): return null
		var button := TextButton.new()
		button.menu = owner
		button.name = control
		button.caption = owner._caption(control)
		button.font_size = size_px
		button.focus_mode = Control.FOCUS_NONE
		ELUiSounds.bind(button, owner.profile, control)
		button.design_left = float(lefts[0].ScrL)
		for state: String in ["normal", "pressed", "hover", "hover_pressed"]:
			var required: Array = {"normal": ["Free"], "pressed": ["Push"], "hover": ["Free", "Light"], "hover_pressed": ["Push", "Light"]}[state]
			var excluded: Array = [] if state.begins_with("hover") else ["Light"]
			var parts: Array[Dictionary] = []
			for type: String in ["Type5", "Type6", "Type7"]:
				var found := owner.rows(control, required + [type], excluded)
				if found.is_empty(): continue
				var piece := owner.cut(found[0])
				if piece.is_empty(): continue
				piece.type = type
				parts.append(piece)
			button.states[state] = parts
		var offset := owner.shift(control)
		button.size = Vector2(width, 57)
		button.position = Vector2(roundf((DESIGN.x - width) * 0.5), float(lefts[0].ScrT) + offset.y)
		return button

	func _draw() -> void:
		var mode := get_draw_mode()
		var pushed := mode == DRAW_PRESSED or mode == DRAW_HOVER_PRESSED
		var tint := Color(0.6, 0.6, 0.6) if disabled else Color.WHITE
		_draw_parts(states.get("pressed" if pushed else "normal", []), tint, pushed)
		if not disabled and (mode == DRAW_HOVER or mode == DRAW_HOVER_PRESSED or has_focus()):
			_draw_parts(states.get("hover_pressed" if pushed else "hover", []), Color.WHITE, pushed)
		# The original keeps the caption colour on hover (the Light overlay lights the slab).
		var color := INK_DISABLED if disabled else BUTTON_INK
		var font := menu.face_for(name)
		var text_size := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		var baseline := (size.y - text_size.y) * 0.5 + font.get_ascent(font_size) + (1.0 if pushed else 0.0)
		var at := Vector2((size.x - text_size.x) * 0.5, baseline)
		draw_string(font, at + Vector2(1, 1), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(0, 0, 0, 0.85))
		draw_string(font, at, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)

	## Caps keep their size and distance from the edges; the middle stretches.
	func _draw_parts(parts: Array, tint: Color, pushed: bool) -> void:
		var right_edge := design_left + 140.0
		for part: Dictionary in parts:
			var rect: Rect2 = part.rect
			var source: Rect2 = part.source
			var x: float = rect.position.x - design_left
			var width: float = rect.size.x
			var y: float = rect.position.y - position.y + _top_shift()
			var inset := SHARP_PRESSED_INSET if pushed and part.texture.has_meta(ELIconUpscale.ORIGINAL) else 0.0
			if part.type == "Type6":
				# The middle piece repeats (the last copy cut to fit).
				x -= inset
				source.position.x += inset
				source.size.x -= inset * 2.0
				var span := width + size.x - 140.0 + inset * 2.0
				var done := 0.0
				while done < span - 0.01:
					var piece := minf(width, span - done)
					var sample := source
					sample.size.x *= piece / width
					draw_texture_rect_region(part.texture, Rect2(Vector2(x + done, y), Vector2(piece, rect.size.y)), sample, tint)
					done += piece
				continue
			if part.type == "Type7":
				x = size.x - (right_edge - rect.position.x) + inset
				source.position.x += inset
			source.size.x -= inset
			draw_texture_rect_region(part.texture, Rect2(Vector2(x, y), Vector2(width - inset, rect.size.y)), source, tint)

	func _top_shift() -> float:
		return menu.shift(name).y

## Square original button (back, confirm, radio, scroll arrows).
class CutButton extends BaseButton:
	var parts: Dictionary = {}
	var active := false:
		set(value):
			active = value
			queue_redraw()
	var _origin := Vector2.ZERO

	static func make(owner: ELFrontMenu, control: String, offset: Vector2) -> CutButton:
		var free := owner.rows(control, ["Free"], ["Light"])
		var all := owner.rows(control)
		if all.is_empty(): return null
		var button := CutButton.new()
		button.name = control
		button.focus_mode = Control.FOCUS_NONE
		ELUiSounds.bind(button, owner.profile, control)
		# Some rows carry no Free/Push mask (scroll arrows list Free/Push/Light).
		# A state may be composed of several pieces with identical masks (the race
		# sort button's four quarters); pieces at the same position are alternatives.
		var pick := func(required: Array, excluded: Array) -> Dictionary:
			var found := owner.rows(control, required, excluded)
			if found.is_empty(): return {}
			var head := owner.cut(found[0], offset)
			if head.is_empty(): return {}
			var extra: Array = []
			var seen := [head.rect.position]
			for row: Dictionary in found.slice(1):
				if row.masks.size() != found[0].masks.size() or not row.masks.all(func(m: Variant): return found[0].masks.has(m)): continue
				var piece := owner.cut(row, offset)
				if piece.is_empty() or seen.has(piece.rect.position): continue
				seen.append(piece.rect.position)
				extra.append(piece)
			head.extra = extra
			return head
		button.parts = {"normal": pick.call(["Free"], ["Light"]), "pressed": pick.call(["Push"], ["Light"]),
			"hover": pick.call(["Light", "Free"], []), "hover_pressed": pick.call(["Light", "Push"], []),
			"disabled": pick.call(["Disabled"], [])}
		if button.parts.hover.is_empty(): button.parts.hover = pick.call(["Light"], [])
		if button.parts.hover_pressed.is_empty(): button.parts.hover_pressed = button.parts.hover
		# The second game's long scroll bars (the deck editor's EPScroll*) list
		# their resting look only as Free+Light, beside Push and Disabled: that
		# is the resting look. The first row alone was half of one state, so
		# the bar showed its active and inactive halves side by side (#304).
		if button.parts.normal.is_empty() and not button.parts.disabled.is_empty(): button.parts.normal = pick.call(["Free"], [])
		if free.is_empty() and button.parts.normal.is_empty(): button.parts.normal = owner.cut(all[0], offset)
		var bounds := Rect2()
		var first := true
		for part: Dictionary in button.parts.values():
			if part.is_empty(): continue
			for piece: Dictionary in [part] + part.get("extra", []):
				bounds = piece.rect if first else bounds.merge(piece.rect)
				first = false
		button._origin = bounds.position
		button.position = bounds.position
		button.size = bounds.size
		return button

	func _draw() -> void:
		var mode := get_draw_mode()
		var pushed := mode == DRAW_PRESSED or mode == DRAW_HOVER_PRESSED or active
		var base: Dictionary = parts.get("pressed", {}) if pushed and not parts.get("pressed", {}).is_empty() else parts.get("normal", {})
		# The original's own inactive art where the control has one.
		if disabled and not parts.get("disabled", {}).is_empty():
			_piece(parts.disabled, Color.WHITE)
			return
		var tint := Color(0.5, 0.5, 0.5) if disabled else Color.WHITE
		_piece(base, tint)
		if not disabled and (mode == DRAW_HOVER or mode == DRAW_HOVER_PRESSED):
			_piece(parts.get("hover_pressed", {}) if pushed else parts.get("hover", {}), Color.WHITE)

	func _piece(part: Dictionary, tint: Color) -> void:
		if part.is_empty(): return
		for piece: Dictionary in [part] + part.get("extra", []):
			draw_texture_rect_region(piece.texture, Rect2(piece.rect.position - _origin, piece.rect.size), piece.source, tint)

## Campaign portrait card; the chosen card is shown at full brightness.
## A campaign card: its picture pieces blended over the panel at the card's
## opacity (ELCardFade), and the caption under it (second game) at the same
## opacity.
class CardButton extends BaseButton:
	var menu: ELFrontMenu
	var campaign := ""
	var pieces: Array = []
	var chosen := false
	var fade := ELCardFade.new()
	var caption: Label

	func _ready() -> void:
		focus_mode = Control.FOCUS_NONE
		# Deferred: the hover state is set after the signal.
		mouse_entered.connect(refresh, CONNECT_DEFERRED)
		mouse_exited.connect(refresh, CONNECT_DEFERRED)
		refresh()

	## One whole picture for the card, in place of the original's pieces.
	func show_picture(texture: Texture2D) -> void:
		pieces = [{"texture": texture, "source": Rect2(Vector2.ZERO, texture.get_size()), "at": Vector2.ZERO, "whole": true}]
		refresh()

	func hovered() -> bool:
		return get_draw_mode() == DRAW_HOVER or get_draw_mode() == DRAW_HOVER_PRESSED

	## The opacity drawn now (0..1).
	func shown() -> float:
		return fade.shown(hovered() and not disabled)

	func refresh() -> void:
		if is_instance_valid(caption): caption.modulate.a = shown()
		set_process(fade.moving())
		queue_redraw()

	func _process(delta: float) -> void:
		fade.advance(delta)
		refresh()

	func _draw() -> void:
		var picture := Vector2(0, 0)
		for piece: Dictionary in pieces: picture.x = maxf(picture.x, piece.at.x + piece.source.size.x)
		for piece: Dictionary in pieces: picture.y = maxf(picture.y, piece.at.y + piece.source.size.y)
		var origin := ((size - picture) * 0.5).floor()
		var tint := Color(1, 1, 1, shown())
		if pieces.size() == 1 and pieces[0].has("whole"):
			draw_texture_rect(pieces[0].texture, Rect2(Vector2.ZERO, size), false, tint)
			return
		for piece: Dictionary in pieces:
			draw_texture_rect_region(piece.texture, Rect2(origin + piece.at, piece.source.size), piece.source, tint)

## Second-game world map with the campaign hero standing at the mission.
class MapView extends Control:
	var map: Texture2D
	var figure: Texture2D
	var figure_rect := Rect2()
	## The hero's point (map clip pixels).
	var marker := Vector2.ZERO
	## The named places (map_locations), for their tooltips.
	var locations: Array[Dictionary] = []

	## The smallest place under `at` (places overlap: the valleys of fire lie
	## inside larger lands).
	func _get_tooltip(at: Vector2) -> String:
		var found := ""
		var least := INF
		for place: Dictionary in locations:
			var rect: Rect2 = place.rect
			if rect.has_point(at) and rect.get_area() < least:
				least = rect.get_area()
				found = str(place.text)
		return found
	## Journey dots: earlier chapters' (all shown) and the current chapter's
	## (one more every 1/3 s, `> 0x14d` ms; the hero appears with the last).
	var past: Array[Vector2] = []
	var current: Array[Vector2] = []
	var started := 0
	## WORLD_SYMBOLS_MAP 7x7 dots: red for the current path, grey for earlier ones.
	const DOT_CURRENT := Rect2(10, 0, 7, 7)
	const DOT_PAST := Rect2(30, 0, 7, 7)
	const DOT_STEP_MS := 334

	func show_figure(texture: Texture2D) -> void:
		figure = texture
		figure_rect = Rect2(Vector2.ZERO, texture.get_size())
		queue_redraw()

	func shown_dots() -> int:
		return mini(current.size(), int((Time.get_ticks_msec() - started) / DOT_STEP_MS))

	func hero_visible() -> bool:
		return not current.is_empty() and shown_dots() == current.size()

	## Original centring: the rect moves by -(size / 2) in integer pixels.
	static func centred(point: Vector2, rect: Rect2) -> Rect2:
		return Rect2(point - Vector2(int(rect.size.x) / 2, int(rect.size.y) / 2), rect.size)

	func _process(_delta: float) -> void:
		# Redraw while the current path is still being revealed.
		queue_redraw()
		if shown_dots() >= current.size(): set_process(false)

	func _draw() -> void:
		if map == null: return
		# The map is drawn from its left edge (no scrolling, as in the
		# original's Green and Red first chapters).
		draw_texture_rect_region(map, Rect2(Vector2.ZERO, size), Rect2(Vector2.ZERO, size))
		if figure == null: return
		for point: Vector2 in past: draw_texture_rect_region(figure, centred(point, DOT_PAST), DOT_PAST)
		for dot in shown_dots(): draw_texture_rect_region(figure, centred(current[dot], DOT_CURRENT), DOT_CURRENT)
		if figure_rect.size.x > 0 and hero_visible():
			draw_texture_rect_region(figure, centred(marker, figure_rect), figure_rect)
