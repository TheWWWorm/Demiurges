## Modified for the EL1 Naval Worlds release, 18 November 2026.
class_name ELAdventureDirector
extends RefCounted
## Advances the original command queue and tile movement independently of UI.
signal presentation(data: Dictionary)
signal encounter_finishing
signal encounter_finished(winner: int)
var state: ELAdventureSession
var grid: ELAdventureGrid
var dialogue: Dictionary = {}
## Direct script message boxes waiting for the current dialogue to close.
var boxes: Array[Dictionary] = []
## The running wait on the mission's action list, in seconds.
var action_wait := 0.0
## Second game: the mission's action list after the running action. A script
## wait (ExWaitCmd) and a quest reward (ExSendLootMessage: the Loot effect
## and its sound on the hero, a 30-tick wait, the effect's end, then the
## received-cards box) queue here. As in the original's mission update, the
## actions run one at a time, each once the one before has finished (a wait
## has run out, a box has been closed), and the command queue only runs once
## the list is empty: a scripted line after a reward waits for its box.
## Entries: {"kind": "wait", "ticks"}, {"kind": "action_effect", "name",
## "hero"}, {"kind": "action_effect_finished", "name"}, {"kind": "box", "box"}.
var actions: Array[Dictionary] = []
## The original's name for the reward effect and sound (one at a time).
const LOOT_ACTION := "SendLootMessageBonus"
## The reward effect plays this many mission ticks before the box opens.
const LOOT_ACTION_TICKS := 30
## Second game: a battle with no local side being shown before it resolves
## (the original MoveAndUse command): the ether dome
## rises and both figures play their Summon clip ("summon", as long as the
## longer clip; the view sets "remaining" from the figures); then the loser
## (both sides when there is no winner) takes BattleDefeat ("defeat", 7
## adventure ticks of 64 ms) and only then is the battle resolved and the
## loser killed. Map, commands and script steps
## wait meanwhile, as the original command queue does. {"encounter", "phase",
## "remaining"}; empty when none. Not saved: a save made meanwhile resolves it.
var auto_fight := {}
const AUTO_FIGHT_SUMMON := 1.5
const AUTO_FIGHT_DEFEAT := 7.0 * 0.064
var movement: Dictionary = {}
## Second-game portal and dock use, which hold the next order until arrival.
var travel: Dictionary = {}
const PORTAL_SECONDS := 40.0 / 15.0
const DOCK_FADE_SECONDS := 15.0 / 15.0
const DOCK_MESSAGE_SECONDS := 20.0 / 15.0
var strategy: Dictionary = {}
var monster_forecasts: Dictionary = {}
var monster_losses: Dictionary = {}
var strategy_shop_wait: Callable
## Empty in local play. Network planning keeps the map's viewing player and
## the set of human commanders separate.
var _strategic_players: Array[int] = []
## A network strategic game's director, on the host or a guest. Such a game
## never takes the single-player free movement (ELStrategy.free_mode), even
## on a guest whose restored checkpoint carries no commander binding.
var network_session := false
## Remake option: first-game heroes move at once, several times a day
## (ELStrategy.free_mode). The queue holds the rest of the computer players'
## day while it runs.
var free_movement := false
## Remake option: computer players pick skills, shop and cast global spells
## (ELFirstAIEconomy).
var smart_ai := false:
	set(value):
		smart_ai = value
		_sync_guard_balance()
## Remake switch (off by default): battles between computer and neutral sides
## are decided by an estimate of both sides' strength instead of the
## original's level rule (ELFirstAI.winner).
var battle_estimate := false
## Remake switch (off by default, smarter computer players only): computer
## heroes patrol, raid, escort, turn back to resupply and follow faction
## doctrines (ELFirstAIPlanner.living). A mission or the settings turn it on.
var living_world := false
## Solo EL1 option: forecast and play duels between computer heroes and neutral monsters.
var fight_neutral_monsters := false:
	set(value):
		fight_neutral_monsters = value
		_sync_guard_balance()
var free_queue: Array = []
## Commanders the computer took over from a player who left, each with the day
## whose night was already under way then (-1 when it was not).
var _strategic_ais: Dictionary[int, int] = {}
var _strategic_forfeits := {}
var _strategic_forfeit_day := -1
var _strategic_ready: Array[int] = []
var interception := ELInterception.new()
## Second game: completed player rounds (Hook_EndOfTurn's argument; saved).
var player_round := 0
var _woken := -1
## Options "fast adventure mode": map movement at four times the normal speed.
var fast_mode := false
var wait_remaining := 0.0
var error := ""
var notice := ""
## Why the last battle could not be prepared (diagnostics only; the player
## sees BATTLE_REFUSED). The original starts every battle it is asked to.
var battle_refusal := ""
const BATTLE_REFUSED := "This battle cannot be fought in the remake yet."
## Played when player 1's hero is stopped by a hostile zone.
const ENEMY_SOUND := "Buttons/Enemy.wav"
var encounter: ELAdventureEncounter
## First game: the cell each actor last stepped from (not saved). A declined
## neutral-creature battle (the remake's X) puts the hero back there.
var _stepped_from := {}
var shop: ELSpellShop
var rune_shop: ELRuneShop
var first_shop: ELFirstSpellShop
var _clock := 0.0
var _waiting := false
## Script commands were pending; the original calls Hook_AllCommandsFinished
## once the queue drains (EL2 command processor).
var _commands_pending := false
## The command being executed (by reference); restored from a save's
## "running" field (null after a load of an older save).
var _running: Variant = null

func _sync_guard_balance() -> void:
	if state == null: return
	# The guard relief is for computer heroes' way to their mines: a map
	# without another player (Evil Dale, Savage Desert) keeps its guards.
	var enabled := fight_neutral_monsters and ELFirstAIEconomy.applies(self) and state.players.keys().any(func(player: Variant) -> bool: return int(player) > 0 and int(player) != state.current_player)
	if enabled == state.balance_map_guards: return
	state.balance_map_guards = enabled
	if enabled: state.map.index_first_guard_sites()
	if grid != null and state.grid == grid: interception.rebuild(state, grid)

func build(session: ELAdventureSession) -> bool:
	state = session
	_sync_guard_balance()
	monster_forecasts.clear()
	monster_losses.clear()
	grid = ELAdventureGrid.new()
	if not grid.build(state.map, state.objects, true): return _fail(grid.error)
	state.grid = grid
	state.interception = interception
	# ExIsDesktopModalChild; the adventure view adds its own windows.
	state.desktop_modal = func() -> bool: return not dialogue.is_empty() or _shopping()
	interception.rebuild(state, grid)
	if not state.event.is_connected(_world_changed): state.event.connect(_world_changed)
	return true

## Opens an EL1 spell shop or component portal; Remote Use passes `remote`,
## which leaves the shop's owner unchanged.
func open_first_shop(hero_id: int, target_id: int, remote := false) -> void:
	if state.object(target_id).get("type") == "el1_spell_shop":
		var next := ELFirstSpellShop.new()
		if not next.open(state, hero_id, target_id, remote):
			presentation.emit({"kind": "notice", "text": next.error})
			return
		first_shop = next
		presentation.emit({"kind": "el1_spell_shop", "hero": hero_id, "shop": target_id})
	else:
		var next := ELRuneShop.new()
		if not next.open(state, hero_id, target_id, remote):
			presentation.emit({"kind": "notice", "text": next.error})
			return
		rune_shop = next
		presentation.emit({"kind": "rune_shop", "hero": hero_id, "shop": target_id})

func _world_changed(data: Dictionary) -> void:
	if data.kind == "message_box":
		boxes.append(data)
		_show_box()
		return
	# Scripted map loot goes on the mission's action list: a reward first plays
	# the Loot effect on the hero for 30 ticks, then its box opens; "no loot"
	# is the box alone. Battle loot is presented with the rest of the
	# encounter rewards after returning to the map.
	if data.kind == "loot" and state.map.profile.id == "el2" and encounter == null:
		var profile := state.map.profile
		var empty: bool = data.none
		if not empty:
			actions.append({"kind": "action_effect", "name": LOOT_ACTION, "hero": state.main_hero})
			actions.append({"kind": "wait", "ticks": float(LOOT_ACTION_TICKS)})
			actions.append({"kind": "action_effect_finished", "name": LOOT_ACTION})
		actions.append({"kind": "box", "box": {"speaker": -1, "text": profile.text("T_MB_RECEIVE_NO_LOOT" if empty else "T_MB_RECEIVE_LOOT"),
			"question": false, "hook": false, "box": "message" if empty else "loot",
			"items": ELSecondLoot.message_rows(profile, data.items), "script_loot": true, "action": true}})
		_run_actions()
		return
	if data.kind == "script_notice":
		presentation.emit({"kind": "notice", "text": str(data.text), "script": true, "colour": data.get("colour", Color.WHITE)})
		return
	if data.kind == "script_wait":
		# Waits run on the mission's action list at 15 ticks per second.
		actions.append({"kind": "wait", "ticks": float(data.ticks)})
		_run_actions()
		return
	if data.kind == "orient_to_point":
		var turned := state.object(data.id)
		presentation.emit({"kind": "orient", "id": int(data.id), "direction": Vector2(float(data.x) / 2.0 - 0.5 - turned.get("x", 0), float(data.y) / 2.0 - 0.5 - turned.get("y", 0))})
		return
	if data.kind == "remote_use":
		# Only the local caster sees the screen (the computer never casts).
		if _strategic_players.is_empty() and int(data.player) == state.current_player: open_first_shop(data.hero, data.shop, true)
		return
	if data.kind == "hero_placed":
		# A hero set down inside a hostile zone cannot move on that night.
		var placed := state.object(data.id)
		grid.update_actor(placed)
		interception.rebuild(state, grid)
		# Second game: only player 1's heroes get the stop flag.
		var stoppable: bool = state.map.profile.id != "el2" or placed.get("type") == "hero" and int(placed.get("owner", -1)) == 1
		if stoppable and guarded_tile(placed):
			placed.intercepted = true
			warn_danger(placed)
		return
	if data.kind == "object_killed" and ELGlobalSpells.applies(state) and state.object(data.id).get("type") == "hero": ELGlobalSpells.hero_died(state, state.object(data.id))
	# Second game: a fallen hero's keys return to their warding stones.
	if data.kind == "object_killed" and ELSecondGates.applies(state) and state.object(data.id).get("type") in ["hero", "monster"]: ELSecondGates.drop_keys(state, state.object(data.id))
	if data.kind not in ["object_changed", "object_killed", "object_created", "shape_changed"]: return
	# EL2 guard discs ignore passability. Taking a pile changes only its
	# footprint, so the grid and interception zones need no full rebuild.
	if data.get("pickup", false) and state.map.profile.id == "el2" and grid.release_pickup(int(data.id)): return
	var actor := state.object(data.id)
	if actor.get("type") in ["hero", "monster"]:
		# Removing a garrison first leaves its fort; the fort keeps its owner.
		if data.kind == "object_killed" and actor.get("fortified", false): ELForts.leave(state, actor.uid, false)
		# A hero lost inside a training camp frees it.
		if data.kind == "object_killed" and int(actor.get("camp", -1)) >= 0: ELAdditionalBuildings.release_camp(state, actor)
		grid.update_actor(actor)
		if interception.zones.has(int(data.id)) or ELInterception.guards_in(state, actor) or actor.get("fortified", false) or ELInterception.spell_fort(actor) or state.map.profile.id == "el2" and ELInterception.second_guard(actor): interception.rebuild(state, grid)
	else:
		grid.rebuild(state.objects)
		interception.rebuild(state, grid)

## Whether a hostile guard area covers the tile `actor` stands on. First
## game: a standing hero blocks an area's spread, so a rebuilt area leaves out
## the tile of a hero set down inside it; the tile is measured as if the hero
## were not there (the areas are rebuilt as they were afterwards).
func guarded_tile(actor: Dictionary) -> bool:
	var at := Vector2i(int(actor.get("x", -1)), int(actor.get("y", -1)))
	if not interception.enemies(state, actor, at).is_empty(): return true
	if state.map.profile.id != "el1" or not grid.contains(at) or grid.occupied.get(int(actor.get("uid", -1)), Vector2i(-1, -1)) != at: return false
	var index := at.y * state.map.width + at.x
	grid.actor_blockers[index] -= 1
	grid._update_cell(at)
	interception.rebuild(state, grid)
	var guarded := not interception.enemies(state, actor, at).is_empty()
	grid.actor_blockers[index] += 1
	grid._update_cell(at)
	interception.rebuild(state, grid)
	return guarded

## Second game: a script end of turn passes the turn to each later living
## player in index order (each gets only Hook_Wake, then ends); after the last
## the round counter grows, Hook_EndOfTurn(round) runs and player 1 resumes.
## The travel day, income and the date are untouched.
## Player 1's hero stopped by a hostile zone: its ground ring pulses and
## Buttons\Enemy.wav plays until the turn boundary (EL1
## EL2).
func warn_danger(hero: Dictionary) -> void:
	if hero.get("type") != "hero" or int(hero.get("owner", -1)) != 1: return
	hero.danger_pulse = true
	ELUiSounds.play(state.map.profile, ENEMY_SOUND)

func end_player_turn() -> void:
	for actor: Dictionary in state.objects.values():
		if int(actor.get("owner", -1)) == state.current_player:
			if actor.get("intercepted", false): actor.intercepted = false
			actor.erase("danger_pulse")
	var next := -1
	var ids := state.players.keys()
	ids.sort()
	for id: Variant in ids:
		if int(id) > state.current_player and _player_alive(int(id)):
			next = int(id)
			break
	_woken = -1
	if next >= 0:
		state.current_player = next
	else:
		player_round += 1
		state.current_player = 1
		if not state.hook("Hook_EndOfTurn", [float(player_round)]): _fail(state.error)
	if ELFog.applies(state): ELFog.refresh(state)

func _player_alive(player: int) -> bool:
	for actor: Dictionary in state.objects.values():
		if actor.get("type") in ["hero", "monster"] and actor.get("alive", false) and int(actor.get("owner", -1)) == player: return true
	return false

func _busy(player: int) -> bool:
	for actor: Dictionary in state.objects.values():
		if int(actor.get("owner", -1)) == player and actor.get("alive", false) and not actor.get("orders", []).is_empty():
			var order: Variant = actor.orders[0]
			if not order is Dictionary or order.get("kind") != "RemoteUseHero": return true
	return false

## The local EL2 commander ends its turn when a remote plan is waiting and
## activates it when the next round starts. Keep that phase on the saved plan.
func _advance_remote_order() -> void:
	for id: int in state._mobs():
		var actor := state.object(id)
		if int(actor.owner) != 1 or not actor.alive or actor.orders.is_empty(): continue
		var order: Variant = actor.orders[0]
		if not order is Dictionary or order.get("kind") != "RemoteUseHero": continue
		if not order.has("resume_round"):
			order.resume_round = player_round + 1
			end_player_turn()
		elif player_round >= int(order.resume_round):
			state.commands.append(order.duplicate(true))
		return

## The most script ticks one frame runs to catch up after a long frame
## (below about 4 frames per second the scripts slow down instead).
const MAX_CATCH_UP := 4

## Seconds per script tick: the second game's 15 per second, the first
## game's 10.
func script_tick() -> float:
	return 1.0 / 15.0 if state.map.profile.id == "el2" else 0.1

## Some shipped chapters set up their opening scene in Hook_OnStep. Apply
## the initial placement, camera and fog while the map is covered. Keep the
## authored music, waits, movement and dialogue for the mission clock.
func prepare_opening_scene() -> bool:
	if not state.hook("Hook_Wake", [float(state.current_player)]) or not state.hook("Hook_OnStep"):
		return _fail(state.error)
	var music: Array[Dictionary] = []
	while not state.commands.is_empty() and dialogue.is_empty() and error.is_empty():
		var command: Dictionary = state.commands[0]
		var script_function := str(command.arguments[0]) if command.kind == "ExecuteScriptFunction" and not command.arguments.is_empty() else ""
		if script_function == "StartEmphasis":
			music.append(state.commands.pop_front())
			continue
		if not str(command.kind).begins_with("Camera") and not script_function in ["ExCameraUnlock", "ExCameraPitch", "ExCameraZoom", "ExHideExploration", "ExCameraInstantScrollToPos"]: break
		_execute(command)
	music.reverse()
	for command: Dictionary in music: state.commands.push_front(command)
	return error.is_empty()

func advance(delta: float) -> void:
	if not error.is_empty() or not state.outcome.is_empty() or encounter != null or _shopping(): return
	if not dialogue.is_empty(): return
	if not auto_fight.is_empty():
		_advance_auto_fight(delta)
		return
	var action_held := actions_running()
	if not action_held and not movement.is_empty(): _advance_movement(delta)
	if not dialogue.is_empty(): return
	if not travel.is_empty():
		_advance_travel(delta)
		return
	if encounter != null or _shopping(): return
	if not strategy.is_empty():
		ELStrategy.advance(self)
		return
	if action_held:
		action_wait = maxf(0.0, action_wait - delta)
		if is_zero_approx(action_wait): action_wait = 0.0
		# The wait has run out: the next action starts.
		if action_wait == 0.0: _run_actions()
	if _waiting and not action_held:
		# Never below zero, however long the frame: a save would be refused.
		wait_remaining = maxf(0.0, wait_remaining - delta)
		if wait_remaining > 0: return
		_waiting = false
		_finish_command()
	# The second game's mission update runs 15 times per second (
	# ExWaitCmd and the tutorial's "150 segments = 10 sec"), at a fixed
	# rate: a long frame runs the ticks it covers (up to MAX_CATCH_UP; the
	# rest is dropped), and the remainder carries over to the next frame.
	var tick := script_tick()
	_clock += delta
	var ticks := 0
	while _clock >= tick:
		if ticks >= MAX_CATCH_UP:
			_clock = fmod(_clock, tick)
			break
		_clock -= tick
		ticks += 1
		var wake := not action_held and movement.is_empty() and not _busy(state.current_player)
		if not state.step(wake):
			_fail(state.error)
			return
		if wake: _woken = state.current_player
		# A tick that opened a message, a battle or a shop, or ended the
		# mission, holds the ticks after it as the next frame would.
		if not dialogue.is_empty() or encounter != null or not auto_fight.is_empty() or _shopping() or not state.outcome.is_empty() or not travel.is_empty() or not error.is_empty():
			_clock = fmod(_clock, tick)
			break
	# A mission action can start during the step hook or a queued callback.
	# It suspends the storyboard and commander while step/post-step still tick.
	if action_held or actions_running() or not movement.is_empty(): return
	for budget in 32:
		if not state.commands.is_empty(): _commands_pending = true
		if state.commands.is_empty() or not dialogue.is_empty() or not movement.is_empty() or not travel.is_empty() or _waiting or not error.is_empty() or encounter != null or not auto_fight.is_empty() or _shopping(): break
		_execute(state.commands[0])
		if actions_running(): return
	if _commands_pending and state.commands.is_empty() and movement.is_empty() and travel.is_empty() and not _waiting and dialogue.is_empty() and error.is_empty() and encounter == null and auto_fight.is_empty():
		_commands_pending = false
		if not state.hook("Hook_AllCommandsFinished"): _fail(state.error)
	# A computer player's commander, once woken with no hero busy, queues its end
	# of turn at once; script commands run on their own queue.
	if state.map.profile.id == "el2":
		if state.current_player != 1 and _woken == state.current_player and error.is_empty() and encounter == null and travel.is_empty() and not _busy(state.current_player):
			end_player_turn()
		elif state.current_player == 1 and _map_idle() and movement.is_empty() and not _waiting:
			_advance_remote_order()

func acknowledge(answer := "OK") -> bool:
	if dialogue.is_empty(): return false
	var direct: bool = dialogue.get("direct", false)
	var hook: bool = dialogue.get("hook", true)
	dialogue.clear()
	if not direct: _finish_command()
	presentation.emit({"kind": "dialogue_closed"})
	# Queued Text and Question boxes and direct boxes report their answer
	# (the direct action box does not).
	if hook and not state.hook("Hook_OnCloseMessageBox", [answer]): return _fail(state.error)
	_show_box()
	# A closed action box lets the mission's next action start.
	_run_actions()
	return true

## Whether the mission's action list is busy: a wait running, an action box
## waiting or open, or actions left. The command queue waits meanwhile.
func actions_running() -> bool:
	return action_wait > 0.0 or not actions.is_empty() or _action_box()

func _action_box() -> bool:
	if dialogue.get("action", false): return true
	for box: Dictionary in boxes:
		if box.get("action", false): return true
	return false

## Starts the mission's next actions while none is running: an effect starts
## or ends at once, a wait runs until it is over, a box until it is closed.
func _run_actions() -> void:
	while action_wait <= 0.0 and not _action_box() and not actions.is_empty() and error.is_empty():
		var action: Dictionary = actions.pop_front()
		match str(action.kind):
			"wait": action_wait = maxf(0.0, float(action.ticks) / 15.0)
			"box":
				boxes.append(action.box)
				_show_box()
			_: presentation.emit(action.duplicate())

## Shows the next direct script box once no other dialogue is open.
func _show_box() -> void:
	if not dialogue.is_empty() or boxes.is_empty(): return
	var box: Dictionary = boxes.pop_front()
	var speaker := state.object(box.speaker)
	dialogue = {"actor": int(box.speaker), "title": speaker.get("title", speaker.get("name", "")), "text_id": "", "text": str(box.text),
		"question": bool(box.question), "arguments": [], "direct": true, "hook": bool(box.hook),
		"box": str(box.get("box", "text")), "speaker_box": bool(box.get("speaker_box", false))}
	if box.has("offset"): dialogue.offset = box.offset
	if box.has("items"): dialogue.items = box.items.duplicate(true)
	if box.get("created", false): dialogue.created = true
	if box.get("script_loot", false): dialogue.script_loot = true
	if box.get("action", false): dialogue.action = true
	presentation.emit({"kind": "dialogue", "dialogue": dialogue})

func can_move() -> bool:
	# Second game: the local player waits while other players take their turn.
	if state.map.profile.id == "el2" and state.current_player != 1: return false
	return not strategy_ready(state.current_player) and _map_idle()

func _map_idle() -> bool:
	return error.is_empty() and state.outcome.is_empty() and dialogue.is_empty() and state.commands.is_empty() and not actions_running() and not state.exclusive and encounter == null and auto_fight.is_empty() and not _shopping() and strategy.is_empty() and travel.is_empty()

## Hook_OnHeroCommandRun: a missing hook or a script error lets the
## order run; otherwise the native boolean of the result (nil and 0 false).
func _command_run_vetoed(actor: Dictionary) -> bool:
	if state.vm == null or not state.vm.has_function("Hook_OnHeroCommandRun"): return false
	var result := state.vm.invoke("Hook_OnHeroCommandRun", [float(actor.uid)])
	if not state.vm.error.is_empty():
		push_warning("Hook_OnHeroCommandRun: " + state.vm.error)
		state.vm.error = ""
		return false
	return not result.is_empty() and ELAdventureSession._truthy_flag(result[0])

func _shopping() -> bool:
	return shop != null or rune_shop != null or first_shop != null

## A hero at a mine or ether node of another player captures it (the first
## game plans the walk first). An own site does nothing and opens no window:
## the originals have none; the capture shows its message box.
func inspect_site(hero_id: int, site_id: int) -> bool:
	if not can_move() or not movement.is_empty(): return false
	var site := state.object(site_id)
	var owned: bool = not site.is_empty() and site.owner == state.current_player
	if owned: return false
	notice = ELResourceSites.visit_problem(state, hero_id, site_id, true)
	if not notice.is_empty():
		presentation.emit({"kind": "notice", "text": notice})
		return false
	if state.map.profile.id == "el1": return request_move(hero_id, Vector2i(site.x, site.y), site_id)
	if not ELResourceSites.capture(state, hero_id, site_id): return false
	if state.map.profile.id == "el2": ELAdventureClock.use_points(state, state.object(hero_id), 2)
	return true

func end_day() -> bool:
	if state.map.profile.id == "el1": return submit_strategy_turn(state.current_player, state.day)
	if not can_move() or not movement.is_empty():
		notice = "Finish the current action before waiting for the next day."
		return false
	notice = ""
	# The original calls the hook for its effects and discards its result. The
	# second game calls it only when a player round ends (end_player_turn).
	if state.map.profile.id != "el2" and state.vm != null and state.vm.has_function("Hook_EndOfTurn"):
		state.vm.invoke("Hook_EndOfTurn", [float(state.current_player)])
		if not state.vm.error.is_empty(): return _fail(state.vm.error)
	# The placement stop flag lasts until that player's turn boundary.
	for actor: Dictionary in state.objects.values():
		if int(actor.get("owner", -1)) == state.current_player:
			if actor.get("intercepted", false): actor.intercepted = false
			actor.erase("danger_pulse")
	return ELAdventureClock.end_player_day(state, state.current_player)

func request_move(id: int, destination: Vector2i, use_id := -1) -> bool:
	if state.map.profile.id == "el1": return plan_strategy_move(state.current_player, state.day, id, destination, use_id)
	if not can_move():
		notice = "Finish the current conversation first."
		return false
	var actor := state.object(id)
	if actor.is_empty() or actor.owner != state.current_player or not actor.alive: return false
	notice = ""
	if actor.get("fortified", false):
		# Second game: a garrison cannot step; using its own fort
		# again is how it leaves.
		if use_id >= 0 and use_id == int(actor.get("fort", -1)):
			use_object(id, use_id)
			return true
		notice = "Use the fort again to leave it."
		return false
	# The original accepts move orders into unexplored terrain even when
	# the fog keeps the cursor from previewing the order.
	return _begin_move(actor, destination, false, use_id)

## The hero panel's leave control: a fort garrison or a training-camp guest
## returns to the tile it entered from, immediately.
func leave_fort(id: int) -> bool:
	var actor := state.object(id)
	if state.map.profile.id != "el1" or not can_move() or not movement.is_empty() or actor.is_empty() or actor.owner != state.current_player: return false
	if int(actor.get("camp", -1)) >= 0:
		var camp := state.object(actor.camp)
		if not ELAdditionalBuildings.leave_camp(state, id): return false
		notice = ""
		presentation.emit({"kind": "notice", "text": "%s left the %s." % [actor.get("title", actor.name), ELAdditionalBuildings.title(state.map.profile, camp).to_lower()]})
		return true
	if not ELForts.leave(state, id): return false
	notice = ""
	presentation.emit({"kind": "notice", "text": "%s left the fort." % actor.get("title", actor.name)})
	return true

func upgrade_fort(id: int) -> bool:
	if state.map.profile.id != "el1" or not can_move() or not movement.is_empty(): return false
	notice = ELForts.upgrade_problem(state, id)
	if not notice.is_empty(): return false
	return ELForts.upgrade(state, id)

func cancel_order(id: int) -> bool:
	return cancel_strategy_move(state.current_player, state.day, id)

## Bind human commanders before accepting orders. Single-player keeps its
## original local commander and still lets the AI plan at night.
## `computers`: the commanders of a saved match the computer leads from now on.
func bind_strategy_players(players: Array[int], computers: Array[int] = []) -> bool:
	if not _strategic_players.is_empty() or not ELFirstScenario.applies(state) or bool(state.scenario.get("campaign", false)): return false
	if players.size() < 2 or not players.has(state.current_player) or not can_move() or not movement.is_empty(): return false
	if computers.has(state.current_player): return false
	var unique := {}
	for player: int in players:
		if unique.has(player) or not state.players.has(player): return false
		if not ELFirstScenario.alive(state, player) and not computers.has(player): return false
		unique[player] = true
	for player: int in computers:
		if not unique.has(player): return false
	_strategic_players.assign(players)
	for player: int in computers: _strategic_ais[player] = -1
	_sync_guard_balance()
	network_session = true
	return true

## A guest's director restored from the host's checkpoint: the seats of the
## network game, without bind_strategy_players' start-of-game conditions (a
## checkpoint may come mid-battle, at night or after an elimination). The
## guest only previews routes; the host decides every move.
func restore_network_seats(players: Array[int], computers: Array[int] = []) -> bool:
	if not ELFirstScenario.applies(state) or players.size() < 2: return false
	var unique := {}
	for player: int in players:
		if unique.has(player) or not state.players.has(player): return false
		unique[player] = true
	_strategic_players.assign(players)
	for player: int in computers: _strategic_ais[player] = -1
	_sync_guard_balance()
	network_session = true
	return true

func is_strategy_human(player: int) -> bool:
	return player == state.current_player if _strategic_players.is_empty() else not _strategic_ais.has(player) and _strategic_players.has(player)

## Orders already committed for this night keep the departed player's rules.
func is_human_strategy_order(player: int) -> bool:
	return is_strategy_human(player) or (_strategic_ais.get(player, -1) == state.day and not strategy.is_empty())

func strategy_commanders() -> Array[int]:
	var commanders: Array[int] = []
	for player: int in _strategic_players:
		if not _strategic_ais.has(player): commanders.append(player)
	return commanders

func strategy_seats() -> Array[int]:
	return _strategic_players.duplicate()

func replace_strategy_guest(player: int) -> void:
	var night := state.day if not strategy.is_empty() else -1
	_strategic_ais[player] = night
	# The others end the day again, now without this commander.
	_strategic_ready.clear()
	# Only battle records already queued at departure can be forfeited.
	if _strategic_forfeit_day != night: _strategic_forfeits.clear()
	_strategic_forfeit_day = night
	var from := int(strategy.index) if strategy.get("phase") == "combat" else 0
	for pair: Array in strategy.get("combats", []).slice(from):
		var first := int(pair[0])
		var second := int(pair[1])
		var first_left: bool = state.object(first).get("owner") == player
		var second_left: bool = state.object(second).get("owner") == player
		if first_left == second_left: continue
		var key := Vector2i(mini(first, second), maxi(first, second))
		# Both players are gone: two computer commanders fight it out.
		if _strategic_forfeits.has(key): _strategic_forfeits.erase(key)
		else: _strategic_forfeits[key] = second if first_left else first

func strategic_forfeit_winner(first: int, second: int) -> int:
	if _strategic_forfeit_day != state.day or strategy.get("phase") != "combat": return -1
	return int(_strategic_forfeits.get(Vector2i(mini(first, second), maxi(first, second)), -1))

func strategy_ready(player: int) -> bool:
	return _strategic_ready.has(player)

## Network hero orders apply to the authenticated commander, independently of
## the map's viewing seat. They use the existing inventory and skill rules.
func manage_strategy_hero(player: int, day: int, order: Array) -> String:
	if not _strategy_input(player, day) or not movement.is_empty(): return "This commander cannot change heroes now."
	if order.size() == 2 and order[0] in ELBuildingScreen.STRATEGIC_UPGRADES.values() and _strategy_number(order[1]):
		var id := int(order[1])
		var building := state.object(id)
		if (ELBuildingScreen.STRATEGIC_UPGRADES.get(building.get("type")) != order[0]
			or not building.get("alive", false) or not building.get("visible", false) or not building.get("enabled", false)):
			match order[0]:
				"upgrade_fort": return "This fort is unavailable."
				"upgrade_mine": return "This mine is unavailable."
				_: return "This shop is unavailable."
		var problem := ELBuildingScreen.upgrade_problem(state, player, id, true)
		if not problem.is_empty(): return problem
		return "" if ELBuildingScreen.upgrade(state, player, id, true) else "This building cannot be upgraded."
	if order.size() < 2 or not order[0] is String or not _strategy_number(order[1]): return "Invalid hero order."
	var id := int(order[1])
	var hero := state.object(id)
	if hero.get("type") != "hero" or hero.get("owner") != player or not hero.get("alive", false):
		return "That hero is unavailable."
	if order[0] == "dismiss_hero":
		if order.size() != 2: return "Invalid dismissal order."
		return "" if ELHeroExchange.dismiss(self, id, player) else "This hero cannot be dismissed."
	if order[0] == "leave_fort":
		if order.size() != 2: return "Invalid fort order."
		return "" if ELForts.leave(state, id) else "This hero cannot leave right now."
	if order.size() < 3: return "Invalid hero order."
	var previous_error := state.error
	var applied := false
	match order[0]:
		"reorder_spell":
			if order.size() != 6 or not ELLuaSave._integer(order[2], 0, hero.cards.size() - 1) or not ELLuaSave._integer(order[3], 0, hero.cards.size() - 1): return "Invalid spellbook order."
			var from := int(order[2])
			var to := int(order[3])
			if hero.cards[from] != order[4] or hero.cards[to] != order[5]: return "That spellbook slot has changed."
			applied = state.reorder_spell(id, from, to, player)
		"equip", "reserve":
			# An equip order may name the occupied book slot it goes over.
			if order.size() not in ([4, 5] if order[0] == "equip" else [4]) or not _strategy_code(order[2]) or not _strategy_number(order[3]) or (order.size() == 5 and not ELLuaSave._integer(order[4], 0, ELSpellInventory.BOOK_SIZE - 1)): return "Invalid spellbook order."
			var index := int(order[3])
			if order[0] == "equip":
				var slot := int(order[4]) if order.size() == 5 else -1
				if slot >= hero.cards.size(): return "That spellbook slot has changed."
				applied = state.move_spell(id, order[2], -1, index, player, slot)
			else:
				if index >= hero.cards.size() or hero.cards[index] != order[2]: return "That spellbook slot has changed."
				applied = state.move_spell(id, "", index, 0, player)
		"learn_skill":
			if order.size() != 3 or not _strategy_code(order[2]): return "Invalid skill order."
			ELHeroSkills.prepare(state.map.profile, hero)
			applied = state.choose_skill(id, order[2], player)
		"trade_spell":
			if order.size() != 7 or not ELLuaSave._integer(order[2], 0, hero.cards.size() - 1) or not _strategy_number(order[3]) or not ELLuaSave._integer(order[4], -1, 14): return "Invalid spellbook order."
			var target := state.object(int(order[3]))
			var dest := int(order[4])
			var other: String = target.cards[dest] if dest >= 0 and dest < target.get("cards", []).size() else ""
			if hero.cards[int(order[2])] != order[5] or other != order[6]: return "That spellbook slot has changed."
			return ELHeroExchange.trade_spell(self, id, int(order[2]), int(order[3]), dest, player)
		"transfer":
			if order.size() != 5 or not _strategy_number(order[2]) or not _strategy_number(order[3]) or not _strategy_number(order[4]): return "Invalid equipment order."
			var target := int(order[3])
			if target != id:
				var receiver := state.object(target)
				if not receiver.get("visible", false) or not receiver.get("placed", true) or receiver.get("fortified", false):
					return "That hero is unavailable."
				var problem := ELHeroExchange.exchange_problem(self, id, target, player)
				if not problem.is_empty(): return problem
			return "" if ELHeroExchange.transfer(state, id, int(order[2]), target, int(order[4]), player) else "That equipment cannot be moved."
		"buy_runes", "buy_spells":
			return strategy_purchase(player, hero, order)
		_: return "Unknown hero order."
	var reason := state.error
	state.error = previous_error
	return "" if applied else reason if not reason.is_empty() else "The hero order was refused."

## Open an independent draft. The authority uses the same draft rules with
## the authenticated commander, even when its own shop screen is open.
func strategy_shop_trade(player: int, hero_id: int, shop_id: int, remote := false) -> RefCounted:
	var hero := state.object(hero_id)
	var target := state.object(shop_id)
	if hero.get("owner") != player or hero.get("type") != "hero" or not hero.get("alive", false) or target.is_empty(): return null
	if remote:
		if ELGlobalSpells.held(hero) or not ELFog.explored(state, player, Vector2i(target.x, target.y)): return null
	else:
		if not hero.get("visible", false) or not hero.get("placed", true) or hero.get("fortified", false) or int(hero.get("camp", -1)) >= 0: return null
		if not target.get("placed", true) or target.owner != player or not ELFog.shown(state, player, target) or not ELStrategy.adjacent(self, hero, target): return null
	if target.type == "rune_shop":
		var runes := ELRuneShop.new()
		if runes.open(state, hero_id, shop_id, true, player): return runes
	elif target.type == "el1_spell_shop":
		var spells := ELFirstSpellShop.new()
		if spells.open(state, hero_id, shop_id, true, player): return spells
	return null

func strategy_purchase(player: int, hero: Dictionary, order: Array, remote := false) -> String:
	if order.size() < 3 or not _strategy_number(order[2]) or hero.is_empty(): return "Invalid shop order."
	var plain_size: int = 3 + hero.cards.size()
	if order.size() not in [plain_size, plain_size + 1]: return "Invalid shop order."
	var permutation: Array = []
	if order.size() > plain_size:
		var encoded: Variant = order.back()
		if not encoded is String or encoded.length() != hero.cards.size(): return "Invalid spellbook order."
		for i in encoded.length(): permutation.append("0123456789abcdef".find(encoded.substr(i, 1)))
		if not ELSpellInventory.valid_slot_order(permutation, hero.cards.size()): return "Invalid spellbook order."
	var trade := strategy_shop_trade(player, hero.uid, int(order[2]), remote)
	if order[0] == "buy_runes" and trade is ELRuneShop:
		for slot in hero.cards.size():
			if not ELLuaSave._integer(order[slot + 3], 0, 15): return "Invalid rune purchase."
			if not trade.set_amount(slot, int(order[slot + 3])): return trade.error
	elif order[0] == "buy_spells" and trade is ELFirstSpellShop:
		for slot in hero.cards.size():
			var card: Variant = order[slot + 3]
			if not card is String or (not card.is_empty() and card.length() != 4): return "Invalid spell purchase."
			if not card.is_empty() and not trade.replace(slot, card): return trade.error
	else: return "Move next to a shop you control first."
	return "" if trade.commit(permutation) else trade.error

static func _strategy_number(value: Variant) -> bool:
	return ELLuaSave._integer(value, 0, 0x7fffffff)

static func _strategy_code(value: Variant) -> bool:
	return value is String and value.length() <= 32 and value.is_valid_identifier()

func manage_strategy_spell(player: int, day: int, order: Array) -> String:
	if not _strategy_input(player, day) or not movement.is_empty(): return "This commander cannot use global spells now."
	if order.size() < 2: return "Invalid global spell order."
	var previous := state.error
	if order[0] == "global_dispel":
		if order.size() != 2 or not _strategy_number(order[1]): return "Invalid global spell order."
		var dispelled := ELGlobalSpells.dispel(state, player, int(order[1]))
		var problem := state.error
		state.error = previous
		return "" if dispelled else problem
	if not order[1] is String: return "Invalid global spell order."
	var code: String = order[1]
	var applied := false
	if order[0] == "global_produce":
		var cost := ELGlobalSpells.ether_cost(state, player, code)
		if order.size() != 3 or not ELLuaSave._integer(order[2], 0, 1000000 - cost): return "Invalid global spell order."
		applied = ELGlobalSpells.produce(state, player, code, int(order[2]))
	else:
		if ELGlobalSpells.data(state, player).production.get("code") != code: return "The current global spell has changed."
		if order[0] == "global_cast":
			var targets := order.slice(2)
			for id: Variant in targets:
				if not _strategy_number(id): return "Invalid global spell order."
			applied = ELGlobalSpells.cast(state, player, targets)
		elif order[0] == "global_cancel":
			if order.size() != 2: return "Invalid global spell order."
			applied = ELGlobalSpells.cancel(state, player)
		else:
			return "Invalid global spell order."
	var reason := state.error
	state.error = previous
	return "" if applied else reason if not reason.is_empty() else "The global spell order was refused."

func manage_strategy_diplomacy(player: int, day: int, order: Array) -> String:
	if not _strategy_input(player, day): return "This commander cannot use diplomacy now."
	return ELDiplomacy.strategic_order(state, player, order)

func _strategy_input(player: int, day: int, ending := false) -> bool:
	if state.map.profile.id != "el1" or not is_strategy_human(player) or day != state.day: return false
	if not _map_idle() or ((ending or not _strategic_players.is_empty()) and not movement.is_empty()):
		notice = "Finish the current action before waiting for the next day." if ending else "Finish the current conversation first."
		return false
	if strategy_ready(player):
		notice = "This commander has ended the turn."
		return false
	return _strategic_players.is_empty() or ELFirstScenario.alive(state, player)

func plan_strategy_move(player: int, day: int, id: int, destination: Vector2i, use_id := -1, step_now := false) -> bool:
	if not _strategy_input(player, day): return false
	var actor := state.object(id)
	if actor.is_empty() or actor.owner != player or not actor.alive: return false
	notice = ""
	if not _strategic_players.is_empty():
		if actor.type != "hero" or not actor.visible: return false
		if use_id >= 0:
			var target := state.object(use_id)
			if target.is_empty() or not target.alive or not target.visible or not target.enabled or not target.get("placed", true) or not ELFog.shown(state, player, target): return false
			var size: Vector2i = grid.footprints.get(use_id, {}).get("size", Vector2i.ONE)
			if not Rect2i(target.x, target.y, size.x, size.y).has_point(destination): return false
	# Free movement: choosing the planned destination again sets off at once.
	if ELStrategy.free_mode(self) and actor.type == "hero":
		var order: Dictionary = actor.get("strategy_order", {})
		if not order.is_empty() and int(order.use) == use_id and (use_id >= 0 or Vector2i(order.destination[0], order.destination[1]) == destination):
			return ELStrategy.act(self, actor)
	if not ELStrategy.plan(self, actor, destination, use_id): return false
	# A direction key confirms its adjacent destination in one press.
	if step_now and ELStrategy.free_mode(self): return ELStrategy.act(self, actor)
	return true

func cancel_strategy_move(player: int, day: int, id: int) -> bool:
	if not _strategy_input(player, day): return false
	var actor := state.object(id)
	if actor.is_empty() or actor.owner != player: return false
	if not _strategic_players.is_empty() and (actor.type != "hero" or not actor.alive or not actor.visible): return false
	actor.strategy_order = {}
	notice = ""
	presentation.emit({"kind": "route", "id": id, "path": []})
	presentation.emit({"kind": "notice", "text": notice})
	return true

## Free movement (remake): the local player's hero walking its route stops on
## the tile it is stepping onto (#171). The rest of the order is dropped, the
## movement points it did not spend stay, and the player plans again.
func stop_free_walk() -> bool:
	if movement.is_empty() or not movement.get("strategic", false) or strategy.get("free", "") != "act": return false
	var actor := state.object(int(movement.id))
	if actor.is_empty() or int(actor.get("owner", -1)) != state.current_player: return false
	var last := int(movement.index) + (1 if float(movement.progress) > 0.0 else 0)
	if last < movement.path.size() - 1: movement.path.resize(last + 1)
	actor.strategy_order = {}
	presentation.emit({"kind": "route", "id": actor.uid, "path": movement.path.slice(movement.index)})
	if int(movement.index) >= movement.path.size() - 1: _complete_movement(false)
	return true

func submit_strategy_turn(player: int, day: int) -> bool:
	if not _strategy_input(player, day, true): return false
	notice = ""
	if _strategic_players.is_empty(): return ELStrategy.begin(self)
	_strategic_ready.append(player)
	for commander: int in strategy_commanders():
		if ELFirstScenario.alive(state, commander) and not strategy_ready(commander):
			presentation.emit({"kind": "strategy_ready", "player": player})
			return true
	var begun := ELStrategy.begin(self)
	if begun: _strategic_ready.clear()
	return begun

func _begin_move(actor: Dictionary, destination: Vector2i, queued: bool, use_id := -1, use_at_end := true) -> bool:
	# Second game: Hook_OnHeroCommandRun(hero) as the order executes (
	# ), for player clicks and scripted moves alike; a true result
	# discards the order and the hero stays put.
	if state.map.profile.id == "el2" and _command_run_vetoed(actor):
		if queued: _finish_command()
		return queued
	var from := Vector2i(actor.x, actor.y)
	# A new order while this hero is between two tiles finishes that step
	# and goes on from the next tile, so the figure never jumps back.
	var stepping: Vector2i = from
	var progress := 0.0
	if not queued and not movement.is_empty() and int(movement.id) == int(actor.uid) and float(movement.progress) > 0.0:
		stepping = movement.path[int(movement.index) + 1]
		progress = float(movement.progress)
	# Second game: routes avoid hostile guard zones where they can.
	var avoid := interception.hostile_cells(state, actor) if state.map.profile.id == "el2" else ([] as Array[Vector2i])
	var path := grid.approach(stepping, state.object(use_id), actor.get("ship", false), avoid) if use_id >= 0 else grid.path(stepping, destination, actor.get("ship", false), avoid)
	if stepping != from:
		if path.is_empty() or path[0] != stepping:
			progress = 0.0
			path = grid.approach(from, state.object(use_id), actor.get("ship", false), avoid) if use_id >= 0 else grid.path(from, destination, actor.get("ship", false), avoid)
		else:
			path.insert(0, from)
	if path.is_empty() and not queued and use_id < 0 and state.map.profile.id == "el2":
		# If a ground order has no unobstructed route, the first enemy in
		# the way becomes the target. Stop on the adjacent tile to fight it.
		var blocked := _ground_route_to_enemy(actor, from, destination)
		if not blocked.is_empty():
			path = blocked.path
			use_id = blocked.target
	if path.is_empty():
		notice = "No route to that location."
		if queued:
			# Second game: a scripted move without a route completes at once and
			# the hero stays put; the queue carries on.
			if state.map.profile.id == "el2":
				notice = ""
				_finish_command()
				return true
			return _fail("The scenario could not find a route for %s to %s." % [actor.name, destination])
		return false
	if not movement.is_empty(): state.object(movement.id).orders.clear()
	movement = {"id": actor.uid, "path": path, "index": 0, "progress": progress, "queued": queued, "use": use_id if use_at_end else -1}
	if state.map.profile.id == "el2" and use_id >= 0: movement.target = use_id
	actor.orders.assign(["move"])
	presentation.emit({"kind": "route", "id": actor.uid, "path": path})
	if path.size() == 1: _complete_movement()
	return true

func _ground_route_to_enemy(actor: Dictionary, from: Vector2i, destination: Vector2i) -> Dictionary:
	var ship := bool(actor.get("ship", false))
	if grid.passability(destination, ship, false) < 0: return {}
	var search := grid.water if ship else grid.land
	var enemies := {}
	for id: int in grid.occupied:
		var cell: Vector2i = grid.occupied[id]
		var unit := state.object(id)
		if not unit.get("enabled", false) or not state.hostile(actor, unit): continue
		if grid.actor_blockers[cell.y * state.map.width + cell.x] != 1 or grid.passability(cell, ship, false) < 0: continue
		enemies[cell] = id
		search.set_point_solid(cell, false)
	if enemies.is_empty(): return {}
	var route := grid.path(from, destination, ship)
	for cell: Vector2i in enemies: search.set_point_solid(cell, true)
	for i in range(1, route.size()):
		if enemies.has(route[i]): return {"path": route.slice(0, i), "target": enemies[route[i]]}
	return {}

## Travel in tiles per second. Second-game figures receive a six-unit-per-second
## map speed override, or four times that in accelerated mode.
func movement_speed(actor: Dictionary) -> float:
	if state.map.profile.id == "el1": return 16.0 if fast_mode else 4.0
	if fast_mode: return 12.0
	return 4.5 if actor.get("ship", false) and ELSecondBuildings.has_beacon(actor) else 3.0

func _advance_movement(delta: float) -> void:
	var actor := state.object(movement.id)
	if actor.is_empty() or not actor.alive or actor.orders.is_empty():
		_complete_movement(false)
		return
	var travel := delta * movement_speed(actor)
	var second := state.map.profile.id == "el2"
	var fog_viewer := 1 if second else state.current_player
	for budget in 64:
		var index: int = movement.index
		var from := Vector2(movement.path[index])
		var to := Vector2(movement.path[index + 1])
		var cost := ELFirstNaval.step_cost(grid, Vector2i(from), Vector2i(to)) if grid.naval else grid.passability(Vector2i(to), actor.get("ship", false))
		if movement.get("strategic", false) and not interception.can_step(state, grid, actor, Vector2i(to)):
			_complete_movement(false)
			return
		# Second game: the next tile was taken after the route was made (another
		# figure stepped there). Go round it from here, or stop; a scripted
		# move that stops still completes its command.
		if second and cost < 0:
			if not _reroute(actor):
				_complete_movement(false)
				return
			continue
		var distance := from.distance_to(to)
		var remaining: float = distance * (1.0 - movement.progress)
		# Hidden EL2 steps spend no animation time, including on AI turns.
		if (second or movement.get("strategic", false)) and not ELFog.visible(state, fog_viewer, Vector2i(from)) and not ELFog.visible(state, fog_viewer, Vector2i(to)):
			if second: remaining = 0.0
			else: travel = maxf(travel, remaining)
		if travel < remaining:
			movement.progress += travel / distance
			presentation.emit({"kind": "actor_moving", "id": actor.uid, "position": from.lerp(to, movement.progress), "moving": true})
			return
		travel -= remaining
		movement.progress = 0.0
		movement.index += 1
		_stepped_from[int(actor.uid)] = Vector2i(from)
		actor.x = int(to.x)
		actor.y = int(to.y)
		var changed_ship := false
		if grid.naval:
			var ship := ELFirstNaval.is_water(state.map, Vector2i(to))
			changed_ship = ship != bool(actor.get("ship", false))
			actor.ship = ship
		var moved := grid.update_actor(actor)
		if state.map.profile.id == "el2":
			# Each step refreshes the owner's sight once: a step that changed
			# the occupied cell already did so through the grid's signal.
			if not moved: ELFog.moved(state, actor)
			# A guard's area moves with it (and widens once it has moved), as
			# a rebuild or a load would place it.
			if interception.zones.has(int(actor.uid)) or ELInterception.second_guard(actor): interception.rebuild(state, grid)
			ELAdventureClock.use_points(state, actor, 1)
		elif movement.get("strategic", false):
			actor.ap -= cost
			ELStrategy.entered(self, actor)
		if not second: ELRestoredStory.stepped(state, actor)
		if changed_ship:
			state.event.emit({"kind": "object_changed", "id": actor.uid})
			presentation.emit({"kind": "dock", "hero": actor.uid, "ship": bool(actor.ship)})
		presentation.emit({"kind": "actor_moving", "id": actor.uid, "position": to, "moving": true, "step": true})
		# Second game: every cell change runs Hook_OnStep at once, whichever
		# figure moved, as in the original, so the library's interception
		# and the scripts' position checks see each tile the figure enters,
		# however long the frame. The hook may stop the move (a soft abort or
		# a kill), replace it, or open a message or a battle.
		if second:
			if not state.hook("Hook_OnStep"):
				_fail(state.error)
				return
			if movement.is_empty() or int(movement.id) != int(actor.uid): return
			if not actor.get("alive", false) or actor.orders.is_empty():
				_complete_movement(false)
				return
			if int(movement.index) < movement.path.size() - 1 and (not dialogue.is_empty() or encounter != null or not auto_fight.is_empty() or _shopping() or not self.travel.is_empty() or not state.outcome.is_empty() or actions_running()): return
		if actor.get("intercepted", false) or int(movement.index) >= movement.path.size() - 1:
			_complete_movement()
			return

## Second game: a new route from the moving figure's tile to the same goal
## (beside its target object, or the last tile of the old route). False when
## there is none or its first step is taken too.
func _reroute(actor: Dictionary) -> bool:
	var here := Vector2i(actor.x, actor.y)
	var ship: bool = actor.get("ship", false)
	var target := state.object(int(movement.get("target", -1)))
	var avoid := interception.hostile_cells(state, actor)
	var path := grid.approach(here, target, ship, avoid) if not target.is_empty() else grid.path(here, movement.path[-1], ship, avoid)
	if path.size() < 2 or path[0] != here or grid.passability(path[1], ship) < 0: return false
	movement.path = path
	movement.index = 0
	movement.progress = 0.0
	presentation.emit({"kind": "route", "id": actor.uid, "path": path})
	return true

func _complete_movement(use := true) -> void:
	if movement.is_empty(): return
	var finished := movement
	movement = {}
	var actor := state.object(finished.id)
	if not actor.is_empty():
		actor.orders.clear()
		if finished.get("strategic", false):
			ELStrategy.after_movement(self, actor)
			var order: Dictionary = actor.get("strategy_order", {})
			if not order.is_empty() and order.use < 0 and Vector2i(actor.x, actor.y) == Vector2i(order.destination[0], order.destination[1]): actor.strategy_order = {}
		presentation.emit({"kind": "actor_moving", "id": actor.uid, "position": Vector2(actor.x, actor.y), "moving": false})
	if finished.queued: _finish_command()
	if use and int(finished.use) >= 0 and _in_use_range(actor, state.object(int(finished.use))): use_object(int(finished.id), int(finished.use))

## Second game: the use after a move checks the range again, as the
## original's use action does: a target a script moved meanwhile, or a stop
## short of it, is not used from afar (the command still completes). A
## remote use goes through RemoteUseHero, not here.
func _in_use_range(actor: Dictionary, target: Dictionary) -> bool:
	if (state.map.profile.id != "el2" and not grid.naval) or actor.is_empty() or target.is_empty(): return true
	return ELStrategy.adjacent(self, actor, target)

func use_object(hero_id: int, target_id: int, defender := -1) -> void:
	var actor := state.object(hero_id)
	var target := state.object(target_id)
	var corpse: bool = state.map.profile.id == "el2" and target.get("type") == "corpse"
	# A lair's creature waits off the map; its battle is still fought.
	if actor.is_empty() or target.is_empty() or not (target.alive or corpse) or not (target.visible or target.has("dungeon")) or not target.enabled or encounter != null or _shopping() or not travel.is_empty(): return
	if grid.naval and not ELFirstNaval.interaction_mode(grid, Vector2i(actor.x, actor.y), target):
		if actor.owner == state.current_player: presentation.emit({"kind": "notice", "text": "Land at a harbor before visiting objects on shore."})
		return
	if corpse and hero_id != state.main_hero: return
	if state.vm != null:
		var command_count := state.commands.size()
		var result := state.vm.invoke("Hook_OnPreUse", [float(target_id), float(hero_id)])
		if not state.vm.error.is_empty():
			_fail(state.vm.error)
			return
		# Pre-use conversations turn their participants toward each other
		# whether the hook allows the ordinary use to proceed or replaces it.
		if state.map.profile.id == "el2" and target.type in ["hero", "monster"]:
			var speaks := state.commands.slice(command_count).any(func(command: Dictionary) -> bool:
				return command.kind in ["Text", "Question"] and not command.arguments.is_empty() and int(command.arguments[0]) == target_id)
			if speaks or dialogue.get("actor", -1) == target_id: _face_opponents(actor, target)
		if not result.is_empty() and not ELAdventureSession._truthy_flag(result[0]):
			return
	# Looting is wholly scripted through Hook_OnPreUse.
	if corpse: return
	if target.type in ["hero", "monster"] and state.hostile(actor, target):
		_begin_encounter(actor, target, defender)
	else:
		if ELResourceSites.TYPES.has(target.group):
			inspect_site(hero_id, target_id)
		elif target.type == "fort" and state.map.profile.id == "el2" and int(actor.get("fort", -1)) == target_id:
			if ELForts.leave(state, hero_id): ELAdventureClock.use_points(state, actor, ELSecondBuildings.USE_COST)
		elif target.type == "fort":
			var garrison := state.object(target.garrison)
			var assault: bool = state.map.profile.id == "el2" and garrison.get("alive", false) and state.hostile(actor, garrison)
			var problem := ELForts.enter_problem(state, hero_id, target_id, assault)
			if not problem.is_empty() or not ELStrategy.adjacent(self, actor, target):
				if actor.owner == state.current_player: presentation.emit({"kind": "notice", "text": problem if not problem.is_empty() else "Move next to this fort first."})
				return
			if assault: _begin_encounter(actor, garrison, -1, target_id)
			elif ELForts.enter(state, hero_id, target_id) and state.map.profile.id == "el2":
				ELAdventureClock.use_points(state, actor, ELSecondBuildings.USE_COST)
		elif target.group == "resource_cuts":
			if not state.collect_resources(hero_id, target_id): presentation.emit({"kind": "notice", "text": state.error})
		elif target.type in ["el1_spell_shop", "rune_shop"]:
			if _strategic_players.is_empty(): open_first_shop(hero_id, target_id)
			elif is_human_strategy_order(actor.owner):
				ELBuildings.capture(state, target, actor.owner)
				if is_strategy_human(actor.owner):
					state.event.emit({"kind": "strategy_shop_visit", "hero": hero_id, "shop": target_id, "player": actor.owner})
		elif target.type == "spell_shop":
			var next := ELSpellShop.new()
			if not next.open(state, hero_id, target_id):
				presentation.emit({"kind": "notice", "text": next.error})
				return
			shop = next
			presentation.emit({"kind": "spell_shop", "hero": hero_id, "shop": target_id})
			# Hook_OnDialogOpen("SpellShop") once the screen is up; its
			# result is ignored.
			if not state.hook("Hook_OnDialogOpen", ["SpellShop"]): _fail(state.error)
		elif ELMapPickups.is_pickup(target) and (state.map.profile.id == "el1" or target.group == "artefacts"): ELMapPickups.take(self, actor, target)
		elif state.map.profile.id == "el1" and ELAdditionalBuildings.supported(target): ELAdditionalBuildings.visit(self, actor, target)
		elif target.type == "townbunker" and state.map.profile.id == "el1": ELFirstScenario.town_bunker(self, actor)
		elif ELSecondGates.applies(state) and (ELSecondGates.is_gate(target) or ELSecondGates.is_warding(target)):
			if ELStrategy.adjacent(self, actor, target): ELSecondGates.use(self, actor, target)
			elif actor.owner == state.current_player: presentation.emit({"kind": "notice", "text": "Move next to this building first."})
		elif ELSecondGates.applies(state) and target.group == "additional_buildings" and target.name == ELFog.EL2_LAKE:
			if ELStrategy.adjacent(self, actor, target): _lake(actor, target)
			elif actor.owner == 1: presentation.emit({"kind": "notice", "text": "Move next to this building first."})
		elif ELSecondArtifacts.applies(state.map.profile) and ELSecondArtifacts.is_building(target): ELSecondArtifacts.visit(self, actor, target)
		elif ELSecondGates.applies(state) and not ELBattlegrounds.affect(state, target).is_empty():
			if not ELStrategy.adjacent(self, actor, target):
				if actor.owner == state.current_player: presentation.emit({"kind": "notice", "text": "Move next to this building first."})
			elif not ELBattlegrounds.use(self, actor, target) and actor.owner == state.current_player: presentation.emit({"kind": "notice", "text": "This building cannot be used now."})
		elif ELSecondBuildings.applies(state, target):
			if not ELStrategy.adjacent(self, actor, target):
				if actor.owner == 1: presentation.emit({"kind": "notice", "text": "Move next to this building first."})
			elif not ELSecondBuildings.use(self, actor, target) and actor.owner == 1: presentation.emit({"kind": "notice", "text": "This building cannot be used now."})
		elif target.type == "teleport": _teleport(actor, target)
		elif state.map.profile.id == "el2" and ELSecondBuildings.is_tunnel(target): _use_tunnel(actor, target)
		elif target.type == "dock":
			var ship: bool = not actor.get("ship", false)
			var exit := grid.dock_exit(target, ship)
			if exit.x >= 0:
				if state.map.profile.id == "el2": _begin_travel("dock", actor, target, target.uid, exit, DOCK_FADE_SECONDS)
				else: _arrive_dock(actor, exit, ship)
			else: presentation.emit({"kind": "notice", "text": "There is no room to leave this dock."})
		else: presentation.emit({"kind": "use_object", "hero": hero_id, "target": target_id})

func _begin_encounter(actor: Dictionary, target: Dictionary, defender := -1, assault_fort := -1, remote_use := false) -> void:
	var next := ELAdventureEncounter.new()
	next.remote = remote_use
	if not next.prepare(state, int(actor.uid), int(target.uid), defender):
		_refuse_battle(next.error)
		return
	next.assault_fort = assault_fort
	if next.auto and state.map.profile.id == "el2":
		auto_fight = {"encounter": next, "phase": "summon", "remaining": AUTO_FIGHT_SUMMON}
		presentation.emit({"kind": "auto_fight", "hero": next.attacker(), "opponent": next.target()})
		return
	encounter = next
	if not next.unsupported_artifacts.is_empty() and state.current_player in [int(actor.owner), int(target.owner)]:
		var names: Array[String] = []
		for name: String in next.unsupported_artifacts: names.append(ELMapPickups.artifact_title(state.map.profile, name))
		notice = "Not usable in battle yet: " + ", ".join(names)
		presentation.emit({"kind": "notice", "text": notice})
	if next.scripted_winner >= 0 or next.auto:
		finish_encounter()
		return
	_face_opponents(actor, target)
	presentation.emit({"kind": "encounter", "hero": actor.uid, "opponent": target.uid, "remote_use": remote_use})

## A hero about to fight turns to its opponent: a guard's zone stops the hero
## on whatever tile the route reached, facing along the route, not at the
## creature (player report #138). In the second game the creature or hero
## attacked turns to its attacker too, as the original's guard turns to the
## hero in its zone (CIntercept, 0x6814da; #165); a first-game creature keeps
## its own facing.
func _face_opponents(first: Dictionary, second: Dictionary) -> void:
	var turning := ["hero", "monster"] if state.map.profile.id == "el2" else ["hero"]
	for pair: Array in [[first, second], [second, first]]:
		var actor: Dictionary = pair[0]
		var other: Dictionary = pair[1]
		if actor.get("type") not in turning or not actor.get("placed", true) or not other.get("placed", true): continue
		if int(actor.get("x", -1)) < 0 or int(other.get("x", -1)) < 0: continue
		var direction := Vector2(float(other.x) - float(actor.x), float(other.y) - float(actor.y))
		if direction.length_squared() > 0.0: presentation.emit({"kind": "orient", "id": int(actor.uid), "direction": direction})

func _advance_auto_fight(delta: float) -> void:
	auto_fight.remaining = float(auto_fight.remaining) - delta
	if float(auto_fight.remaining) > 0.0: return
	var next: ELAdventureEncounter = auto_fight.encounter
	if auto_fight.phase == "summon":
		auto_fight.phase = "defeat"
		auto_fight.remaining = AUTO_FIGHT_DEFEAT
		# With no winner both sides take the defeat.
		var losers: Array[int] = [next.hero_id, next.opponent_id]
		if next.scripted_winner >= 0: losers.erase(next.scripted_winner)
		presentation.emit({"kind": "auto_fight_defeat", "losers": losers})
		return
	resolve_auto_fight()

## Ends a shown battle with no local side at once (also before a save).
func resolve_auto_fight() -> void:
	if auto_fight.is_empty(): return
	encounter = auto_fight.encounter
	auto_fight = {}
	presentation.emit({"kind": "auto_fight_end"})
	finish_encounter()

## EL2 Lake: scry the matching ReflectingEyes and show the visitor's local
## owner the Lake message every time.
func _lake(actor: Dictionary, lake: Dictionary) -> void:
	# The Lake is always usable and pays the shared 2-point use price.
	ELAdventureClock.use_points(state, actor, ELSecondBuildings.USE_COST)
	ELFog.scry(state, actor, lake)
	if int(actor.owner) != 1: return
	var row: Dictionary = state.map.profile.table("AdditionalBuildings").get(ELFog.EL2_LAKE, {})
	var key := str(row.get("Message1", ""))
	presentation.emit({"kind": "building_message", "hero": actor.uid, "building": lake.uid, "title": state.map.profile.text(str(row.get("ELKName", lake.name))),
		"text": state.map.profile.text(key), "resources": [], "skill": "", "key": key})

## A two-coordinate EL2 portal has no receiver object.
static func teleport_coordinates(source: Dictionary) -> Vector2i:
	var params := str(ELXml.value(source.get("node", {}), "params"))
	var parts := params.replace(",", " ").replace("\t", " ").replace("\n", " ").split(" ", false)
	if parts.size() != 2 or not parts[0].is_valid_int() or not parts[1].is_valid_int(): return Vector2i(-1, -1)
	return Vector2i(parts[0].to_int(), parts[1].to_int())

func _teleport(actor: Dictionary, source: Dictionary) -> bool:
	var second := state.map.profile.id == "el2"
	var time := PORTAL_SECONDS if second and (int(actor.owner) == 1 or ELFog.object_state(state, 1, source) == ELFog.VISIBLE) else 0.0
	if second:
		var coordinates := teleport_coordinates(source)
		if grid.contains(coordinates):
			var exit := grid.find_landing(Rect2i(coordinates, Vector2i.ONE).grow(1), coordinates, actor.get("ship", false))
			if exit.x < 0: return false
			_begin_travel("teleport", actor, source, -1, exit, time)
			return true
	var name := ELXml.value(source.node, "params")
	var receivers: Array[Dictionary] = []
	for target: Dictionary in state.objects.values():
		if target.uid != source.uid and target.type in ["teleport", "teleportreceiver"] and ELXml.value(target.node, "params") == name: receivers.append(target)
	if receivers.is_empty():
		presentation.emit({"kind": "notice", "text": "This teleport has no destination."})
		return false
	state.seed_value = (state.seed_value * 0x343fd + 0x269ec3) & 0xffffffff
	var target: Dictionary = receivers[((state.seed_value >> 16) & 0x7fff) % receivers.size()]
	var offsets := [Vector2i(1, 2), Vector2i(2, 0), Vector2i(0, -1), Vector2i(-1, 1)]
	var origin := Vector2i(target.x, target.y)
	var preferred: Vector2i = origin + offsets[(int(target.rotation) >> 2) & 3]
	if second:
		var size: Vector2i = grid.footprints.get(int(target.uid), {}).get("size", Vector2i.ONE)
		var exit := grid.find_landing(Rect2i(origin, size).grow(1), preferred, actor.get("ship", false))
		if exit.x < 0: return false
		_begin_travel("teleport", actor, source, target.uid, exit, time)
		return true
	var destination := Vector2i(-1, -1)
	var distance := INF
	for radius in 9:
		for y in range(-radius, radius + 1):
			for x in range(-radius, radius + 1):
				var point := preferred + Vector2i(x, y)
				if grid.passability(point, actor.get("ship", false)) < 0: continue
				var free := true
				for id: int in state._mob_ids:
					var mob := state.object(id)
					if mob.uid != actor.uid and mob.visible and Vector2i(mob.x, mob.y) == point: free = false
				if free and preferred.distance_squared_to(point) < distance:
					destination = point
					distance = preferred.distance_squared_to(point)
		if destination.x >= 0: break
	if destination.x < 0: return false
	state._native([float(actor.uid), float(destination.x), float(destination.y)], "ExJumpToPos")
	presentation.emit({"kind": "teleport", "hero": actor.uid, "source": source.uid, "target": target.uid})
	return true

func _begin_travel(kind: String, actor: Dictionary, source: Dictionary, target_id: int, destination: Vector2i, time: float) -> void:
	travel = {"kind": kind, "hero": int(actor.uid), "source": int(source.uid), "target": target_id,
		"x": destination.x, "y": destination.y, "remaining": time, "arrived": false}
	presentation.emit({"kind": "travel_phase"})
	if time <= 0.0: _advance_travel(0.0)

func _advance_travel(delta: float) -> void:
	travel.remaining = maxf(0.0, float(travel.remaining) - delta)
	if travel.remaining > 0.00001: return
	var actor := state.object(travel.hero)
	if not actor.get("alive", false):
		_end_travel()
		return
	if not travel.arrived:
		travel.arrived = true
		var exit := Vector2i(travel.x, travel.y)
		if travel.kind == "dock":
			_arrive_dock(actor, exit, not actor.get("ship", false))
			travel.remaining = DOCK_MESSAGE_SECONDS if int(actor.owner) == 1 else 0.0
		else:
			state._native([float(actor.uid), float(exit.x), float(exit.y)], "ExJumpToPos")
			presentation.emit({"kind": "teleport", "hero": actor.uid, "source": travel.source, "target": travel.target})
			var target := state.object(travel.target)
			var visible := int(actor.owner) == 1 or (ELFog.visible(state, 1, exit) if target.is_empty() else ELFog.object_state(state, 1, target) == ELFog.VISIBLE)
			travel.remaining = PORTAL_SECONDS if visible else 0.0
		ELAdventureClock.use_points(state, actor, ELSecondBuildings.USE_COST)
		if travel.remaining > 0.0:
			presentation.emit({"kind": "travel_phase"})
			return
	_end_travel()

func _arrive_dock(actor: Dictionary, exit: Vector2i, ship: bool) -> void:
	actor.ship = ship
	ELSecondBuildings.refresh_travel(actor)
	state._native([float(actor.uid), float(exit.x), float(exit.y)], "ExJumpToPos")
	presentation.emit({"kind": "dock", "hero": actor.uid, "ship": ship})

func _end_travel() -> void:
	var finished := travel
	travel = {}
	presentation.emit({"kind": "travel_finished", "hero": finished.hero})
	var actor := state.object(finished.hero)
	if finished.kind == "dock" and finished.arrived and actor.get("alive", false) and int(actor.owner) == 1:
		var key := "BldngMsg1Dock" if actor.get("ship", false) else "BldngMsg2Dock"
		presentation.emit({"kind": "building_message", "hero": actor.uid, "building": finished.source, "text": state.map.profile.text(key), "key": key})

func _use_tunnel(actor: Dictionary, source: Dictionary) -> void:
	var route := ELSecondBuildings.params(source).get_slice(";", 0)
	if route.is_empty(): return
	var exits: Array[Dictionary] = []
	for target: Dictionary in state.objects.values():
		if int(target.uid) == int(source.uid) or not ELSecondBuildings.is_tunnel(target) or ELSecondBuildings.params(target).get_slice(";", 0) != route: continue
		var cell := grid.tunnel_exit(target, actor.get("ship", false))
		if cell.x >= 0: exits.append({"id": target.uid, "cell": cell})
	if exits.is_empty(): return
	var guard := state.object(source.get("guard"))
	if guard.get("alive", false):
		guard.tunnel_source = int(source.uid)
		# The battle offer opens at once: the second game shows no message box
		# for a guarded tunnel (player report #247).
		_begin_encounter(actor, guard)
		return
	state.seed_value = (state.seed_value * 0x343fd + 0x269ec3) & 0xffffffff
	var exit: Dictionary = exits[((state.seed_value >> 16) & 0x7fff) % exits.size()]
	ELAdventureClock.use_points(state, actor, ELSecondBuildings.USE_COST)
	state._native([float(actor.uid), float(exit.cell.x), float(exit.cell.y)], "ExJumpToPos")
	presentation.emit({"kind": "tunnel", "hero": actor.uid, "source": source.uid, "target": exit.id})

## A Warrior of the Realm battle with a human commander. Keep the viewing
## player's usual slot if involved, otherwise put the remote commander first.
func start_ethereal(attacker: int, defender: int) -> void:
	var attacker_owner := int(state.object(attacker).owner)
	var defender_owner := int(state.object(defender).owner)
	var local_first := attacker_owner == state.current_player or (defender_owner != state.current_player and is_strategy_human(attacker_owner))
	var next := ELAdventureEncounter.new()
	next.ethereal_defender = defender
	if not next.prepare(state, attacker if local_first else defender, defender if local_first else attacker, defender):
		_refuse_battle(next.error)
		return
	encounter = next
	_face_opponents(state.object(attacker), state.object(defender))
	presentation.emit({"kind": "encounter", "hero": next.hero_id, "opponent": next.opponent_id})

## A battle the remake cannot prepare (missing content or an unported rule)
## leaves the map as it was; the internal reason goes to the log, not the HUD.
func _refuse_battle(reason: String) -> void:
	battle_refusal = reason
	push_warning("Battle not started: " + reason)
	notice = BATTLE_REFUSED
	presentation.emit({"kind": "notice", "text": notice})

func finish_encounter() -> bool:
	if encounter == null: return false
	var interrupted := not state.outcome.is_empty()
	encounter_finishing.emit()
	if not encounter.finish():
		encounter_finished.emit(-1)
		return _fail(encounter.error)
	var battle := {"hero": encounter.attacker(), "opponent": encounter.target(), "winner": encounter.winner}
	var report := encounter.report
	var encounter_lost := encounter.lose_screen
	var assault_fort := encounter.assault_fort
	encounter = null
	# The fort action resumes after battle resolution clears its garrison.
	if assault_fort >= 0 and battle.winner == battle.hero and state.outcome.is_empty():
		if ELForts.enter(state, battle.hero, assault_fort):
			ELAdventureClock.use_points(state, state.object(battle.hero), ELSecondBuildings.USE_COST)
	# The local winner sees the experience gained: after a creature, with the
	# loot under it as resource rows; after a hero, the experience alone.
	var first := state.map.profile.id == "el1"
	var hero_loot: Array = report.get("artifacts", [])
	# Second game: the experience line after any won
	# battle; after a creature with trophies, T_MB_LOOT_MONSTER_2 and the
	# trophies under it.
	var show: bool = not report.is_empty() and (report.get("monster", false) or first or state.map.profile.id == "el2" or not hero_loot.is_empty())
	if not interrupted and show and int(state.object(report.hero).get("owner", -1)) == state.current_player:
		var profile := state.map.profile
		var text := ELAdditionalBuildings.format(profile, "T_MB_LOOT_MONSTER_OR_HERO_1", [int(report.experience)])
		var message := {"kind": "building_message", "hero": report.hero, "building": -1, "title": "", "text": text, "resources": report.resources, "skill": "", "key": "", "loot": true}
		if first:
			message.box = "first"
			if report.get("monster", false):
				message.text += "\n" + profile.text("T_MB_LOOT_MONSTER_2")
				message.rows = report.resources
			elif not hero_loot.is_empty():
				# Player request #414: the artifacts taken from a defeated hero,
				# named under the game's own (otherwise unused) loot caption and
				# pictured under the text.
				var names: PackedStringArray = []
				var taken: Array[String] = []
				for item: Dictionary in hero_loot:
					names.append(ELMapPickups.artifact_title(profile, str(item.get("name", ""))))
					taken.append(str(item.get("name", "")))
				message.text = "\n".join(PackedStringArray([text.strip_edges(), profile.text("T_MB_LOOT_HERO_2").strip_edges()]) + names)
				message.artifacts = taken
			# Research rules: the points the win paid, as one more row
			# under the loot (ELFirstMessageBox draws its picture).
			if int(report.get("research", 0)) > 0:
				var rows: Array = message.get("rows", []).duplicate()
				rows.append([ELFirstMessageBox.RESEARCH_ROW, int(report.research)])
				message.rows = rows
		else:
			message.key = "T_MB_LOOT_MONSTER_OR_HERO_1"
			message.resources = []
			var trophies: Array = report.get("resources", [])
			if report.get("monster", false) and not trophies.is_empty():
				message.text = "\n".join(PackedStringArray([text, profile.text("T_MB_LOOT_MONSTER_2")] + Array(ELSecondLoot.lines(profile, trophies))))
			message.trophies = trophies.duplicate(true)
		presentation.emit(message)
	if not interrupted and encounter_lost: presentation.emit({"kind": "lose_battle", "hero": battle.hero, "opponent": battle.opponent})
	var opponent := state.object(battle.opponent)
	if state.outcome.is_empty() and battle.winner == battle.hero and opponent.has("tunnel_source") and not opponent.alive:
		var source := state.object(opponent.tunnel_source)
		if not source.is_empty():
			ELSecondBuildings.clear_tunnel_guards(state, source)
			_use_tunnel(state.object(battle.hero), source)
	if not interrupted: ELFirstScenario.evaluate(self, battle)
	encounter_finished.emit(int(battle.winner))
	return true

## Whether the prepared battle may be called off. First game: also a battle
## with another player's hero, when the local player's own move led to it
## (#503). A battle begun by a computer player's move or at night may not.
func battle_declinable() -> bool:
	if encounter == null: return false
	encounter.own_attack = false
	if state.map.profile.id == "el1" and encounter.ethereal_defender < 0 and strategy.get("free", "") == "act" and strategy.get("phase", "") == "combat":
		for id: int in strategy.actors:
			if id in [encounter.hero_id, encounter.opponent_id] and int(state.object(id).get("owner", -1)) == state.current_player: encounter.own_attack = true
	return encounter.declinable()

## The pre-battle panel's Cancel declines the prepared battle (second game;
## first game against a neutral creature or a hero the player attacked).
func decline_encounter() -> bool:
	if not battle_declinable(): return false
	var sides := [encounter.hero_id, encounter.opponent_id]
	var stood := {}
	for id: int in sides: stood[id] = Vector2i(int(state.object(id).get("x", -1)), int(state.object(id).get("y", -1)))
	if not encounter.decline(): return _fail(encounter.error)
	encounter = null
	# Second game: the campaign's Hook_OnBattleFinishing returns the main hero
	# to its last legal place, but many custom maps have no such hook and left
	# the hero in the zone, where the next step started the battle again
	# (player report #61). A hero still inside a hostile zone steps back too.
	for id: int in sides:
		var hero := state.object(id)
		if hero.get("type") == "hero" and int(hero.get("owner", -1)) == state.current_player:
			# A last legal place never recorded (-1, -1) or taken since (the guard
			# that walked up stands there) is no place: the hero stays where it
			# fought and steps out from there.
			if _misplaced(hero) and grid.contains(stood[id]): _place_back(hero, stood[id])
			_step_out_of_zone(hero)
			if state.map.profile.id == "el1" and not hero.get("intercepted", false): hero.erase("danger_pulse")
	for id: int in sides if state.map.profile.id == "el1" else []:
		var other := state.object(id)
		# The hero left alone may move again on its own turn.
		if other.get("type") == "hero" and int(other.get("owner", -1)) != state.current_player and not guarded_tile(other):
			other.intercepted = false
			other.erase("danger_pulse")
	return true

## Off the map, or on a tile another living figure holds.
func _misplaced(hero: Dictionary) -> bool:
	var at := Vector2i(int(hero.get("x", -1)), int(hero.get("y", -1)))
	if not grid.contains(at): return true
	for other: Dictionary in state.objects.values():
		if other.get("uid") != hero.get("uid") and other.get("type") in ["hero", "monster"] and other.get("alive", false) and other.get("placed", true) \
				and not other.get("fortified", false) and Vector2i(int(other.get("x", -2)), int(other.get("y", -2))) == at: return true
	return false

func _place_back(hero: Dictionary, cell: Vector2i) -> void:
	hero.x = cell.x
	hero.y = cell.y
	if grid.naval: hero.ship = ELFirstNaval.is_water(state.map, cell)
	grid.update_actor(hero)
	state.event.emit({"kind": "object_changed", "id": hero.uid})

## After the remake's X (first game) or a declined battle the map's script
## did not undo (second game, #61): a hero inside a hostile guard zone goes
## back to the cell it entered from, as the second game's library returns
## its main hero to its last legal place. Failing that, to the nearest free
## tile no hostile zone covers that it can walk to: a guard that walked up
## (its zone reaches three tiles), a fort garrison, a portal exit, a bridge or
## a corner may leave no such tile next to the hero, and a hero kept in the
## zone had to fight (the next step or tick intercepted it again).
const STEP_OUT_REACH := 8
func _step_out_of_zone(hero: Dictionary) -> void:
	var here := Vector2i(int(hero.x), int(hero.y))
	if interception.enemies(state, hero, here).is_empty() or hero.get("fortified", false):
		hero.intercepted = false
		return
	var ship: bool = hero.get("ship", false)
	var from: Vector2i = _stepped_from.get(int(hero.uid), Vector2i(-1, -1))
	var candidates: Array[Vector2i] = []
	if (from - here).abs().x <= 1 and (from - here).abs().y <= 1 and from != here: candidates.append(from)
	# Breadth first over walkable tiles: the nearest ring with a free tile wins;
	# within it, the tile nearest the one the hero came from.
	var visited := {here: true}
	var ring: Array[Vector2i] = [here]
	for depth in STEP_OUT_REACH:
		var next: Array[Vector2i] = []
		var free: Array[Vector2i] = []
		for cell: Vector2i in ring:
			for offset: Vector2i in ELInterception.DIRECTIONS:
				var point := cell + offset
				if visited.has(point) or not grid.contains(point) or grid.passability(point, ship and not grid.naval) < 0: continue
				if grid.naval and not ELFirstNaval.connected(grid, cell, point): continue
				visited[point] = true
				next.append(point)
				if interception.enemies(state, hero, point).is_empty(): free.append(point)
		if not free.is_empty():
			if from.x >= 0: free.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.distance_squared_to(from) < b.distance_squared_to(from))
			candidates.append(free[0])
			break
		ring = next
		if ring.is_empty(): break
	for cell: Vector2i in candidates:
		if grid.passability(cell, ship and not grid.naval) < 0 or not interception.enemies(state, hero, cell).is_empty(): continue
		if grid.naval and cell == from and not ELFirstNaval.connected(grid, here, cell): continue
		hero.x = cell.x
		hero.y = cell.y
		if grid.naval: hero.ship = ELFirstNaval.is_water(state.map, cell)
		hero.intercepted = false
		_stepped_from.erase(int(hero.uid))
		grid.update_actor(hero)
		if state.map.profile.id == "el2": ELFog.moved(state, hero)
		presentation.emit({"kind": "actor_moving", "id": hero.uid, "position": Vector2(cell), "moving": false})
		state.event.emit({"kind": "object_changed", "id": hero.uid})
		return

## Mid-duel chapter checks; the duel view leaves the battle once an outcome is set.
func watch_encounter() -> String:
	if encounter == null or encounter.battle == null: return ""
	var white := ELFirstScenario.white_lord_check(self, encounter)
	if not white.is_empty(): return white
	return ELFirstScenario.duel_check(self, encounter.battle, encounter.watch_side)

func _execute(command: Dictionary) -> void:
	_running = command
	var args: Array = command.arguments
	var kind: String = command.kind
	var first: Variant = args[0] if not args.is_empty() else null
	match kind:
		"EndOfTurn":
			if state.map.profile.id == "el2": end_player_turn()
			else: ELAdventureClock.end_player_day(state, state.current_player if first == null or int(first) == -1 else int(first))
			_finish_command()
		"Wait":
			wait_remaining = maxf(0, float(first) / 1000.0)
			_waiting = true
		"Text", "Question":
			var actor := state.object(first)
			# Second game: a set third argument journals the line when it shows
			# as a notebook phrase.
			if args.size() > 2 and ELSecondNotebook.lua_flag(args[2]): ELSecondNotebook.add_phrase(state, args[1], first, true)
			# Second game: a speaker TextDialog; a question whose fourth argument is
			# set offers Move/Explore instead of Yes/No, with no portrait when the
			# speaker is not a hero.
			var move := kind == "Question" and args.size() > 3 and ELSecondNotebook.lua_flag(args[3])
			# ExAddCommandText's optional fourth argument names the line's text
			# key when the second is already formatted text (chapter 41's
			# "%d days" line, player report #248); its voice is that key's.
			var text_id := str(args[1])
			if kind == "Text" and args.size() > 3 and args[3] is String and not str(args[3]).is_empty(): text_id = str(args[3])
			dialogue = {"actor": int(first), "title": actor.get("title", actor.get("name", "")), "text_id": text_id,
				"text": state.map.profile.text(str(args[1])), "question": kind == "Question", "arguments": args.duplicate(),
				"box": "text", "speaker_box": not move or actor.get("type") == "hero", "move": move}
			presentation.emit({"kind": "dialogue", "dialogue": dialogue})
		"MoveToObject":
			var actor := state.object(first)
			var goal := state.object(args[1]) if args.size() > 1 else {}
			if actor.is_empty() or goal.is_empty():
				_fail("Missing actor in scenario command: " + str(first))
				return
			_begin_move(actor, Vector2i(goal.x, goal.y), true, int(goal.uid), false)
		"Moving", "MoveAndUseObject":
			var actor := state.object(first)
			# Second game: a killed unit is no longer on the map either.
			if actor.is_empty() or (state.map.profile.id == "el2" and not actor.get("alive", true)):
				# Second game: "Hero not found" is only logged; the command finishes.
				if state.map.profile.id == "el2":
					push_warning("Scenario move for a missing hero: " + str(first))
					_finish_command()
				else: _fail("Missing actor in scenario command: " + str(first))
				return
			var target := state.object(args[1]) if kind == "MoveAndUseObject" else {}
			if kind == "MoveAndUseObject" and target.is_empty():
				_fail("Missing destination in scenario command.")
				return
			_begin_move(actor, Vector2i(int(args[1]), int(args[2])) if kind == "Moving" else Vector2i(target.x, target.y), true, int(args[1]) if kind == "MoveAndUseObject" else -1)
		"RemoteUseHero":
			var actor := state.object(first)
			var target := state.object(args[1]) if args.size() > 1 else {}
			_finish_command()
			var plan: Variant = actor.get("orders", []).front() if not actor.get("orders", []).is_empty() else null
			if not plan is Dictionary or plan.get("kind") != kind or plan.get("arguments") != args: return
			actor.orders.clear()
			if actor.alive and target.get("alive", false) and not _command_run_vetoed(actor):
				_begin_encounter(actor, target, int(target.uid), -1, true)
		"ExecuteScriptFunction":
			_finish_command()
			# A script function, or a native called by name; anything else is
			# reported instead of skipped.
			if state.vm.has_function(str(first)):
				if not state.hook(str(first), args.slice(1)): _fail(state.error)
			elif state._bindings().has(str(first)):
				state._native(args.slice(1), str(first))
				if not state.vm.error.is_empty(): _fail(state.vm.error)
			else: _fail("Scenario command calls an unknown function: " + str(first))
		# Queued observations call the direct natives and complete at once.
		"JumpToPos", "TakeObject", "KillHero", "PlaceObject", "AddArtefact", "AddSpell", "StartObservation", "FinishObservation":
			state._native(args, "Ex" + kind)
			_finish_command()
		"Win", "Lose":
			state._native([1.0 if kind == "Win" else 0.0], "ExWinLoseMission")
			_finish_command()
		"MobOrient", "MobOrientToObject", "MobOrientToPoint":
			var actor := state.object(first)
			var direction := Vector2.ZERO
			if kind == "MobOrient": direction = Vector2(float(args[1]), float(args[2]))
			elif kind == "MobOrientToObject":
				var target := state.object(args[1])
				if not target.is_empty(): direction = Vector2(target.x - actor.x, target.y - actor.y)
			else: direction = Vector2(float(args[1]) / 2.0 - 0.5 - actor.get("x", 0), float(args[2]) / 2.0 - 0.5 - actor.get("y", 0))
			presentation.emit({"kind": "orient", "id": int(first), "direction": direction})
			_finish_command()
		"CameraToObject", "CameraToPos", "CameraRotate", "CameraRotateToObject", "CameraRotateToPos", "CameraAttach":
			presentation.emit({"kind": kind, "arguments": args.duplicate()})
			_finish_command()
		# Queued effects and sounds act like the direct natives and complete at
		# once; a StartEffect has no loop count.
		"StartEffect":
			ELSecondAmbience.start_effect(state, args.slice(0, 5), true)
			_finish_command()
		"StartSound":
			ELSecondAmbience.start_sound(state, args)
			_finish_command()
		"FinishEffect":
			ELSecondAmbience.finish_effect(state, first)
			_finish_command()
		"FinishSound":
			ELSecondAmbience.cancel_sound(state, first)
			_finish_command()
		"StartLight":
			ELSecondAmbience.start_light(state, args)
			_finish_command()
		"FinishLight":
			ELSecondAmbience.finish_light(state, first)
			_finish_command()
		"OrientEffectByObject":
			ELSecondAmbience.orient_effect(state, first, args[1] if args.size() > 1 else null)
			_finish_command()
		# The queued affect takes (hero, name, id); the direct native (hero, id, name).
		"StartAffect":
			state._native([first, args[2] if args.size() > 2 else "", args[1] if args.size() > 1 else ""], "ExStartAffect")
			_finish_command()
		"FinishAffect":
			state._native(args, "ExFinishAffect")
			_finish_command()
		_: _fail("Unsupported scenario command: " + kind)

## Whether a queued command is in flight: a wait, a queued message (a direct
## script box is no command) or a scripted move.
func command_in_flight() -> bool:
	return _waiting or (not dialogue.is_empty() and not dialogue.get("direct", false)) or movement.get("queued", false)

## Which command the one in flight is, for a save: "head" while it is still
## the queue's first command, "detached" once a script cleared or replaced
## the queue under it, "" when none is in flight. A director restored from a
## save without this field finishes the queue's head.
func running_command() -> String:
	if not command_in_flight(): return ""
	if _running == null: return "head" if not state.commands.is_empty() else "detached"
	return "head" if not state.commands.is_empty() and is_same(state.commands[0], _running) else "detached"

## Restores running_command() after a load; false for an inconsistent save.
func restore_running(kind: Variant) -> bool:
	_running = null
	if kind == null or not command_in_flight(): return kind == null or kind is String
	match kind:
		"head":
			if state.commands.is_empty(): return false
			_running = state.commands[0]
		# A stand-in that is never in the queue: finishing it pops nothing.
		"detached": _running = {"detached": true}
		_: return false
	return true

## Ends the running command. A script that aborted the queue while a move,
## wait or message was in flight must not lose the first of its new commands.
func _finish_command() -> void:
	if not state.commands.is_empty() and (_running == null or is_same(state.commands[0], _running)): state.commands.pop_front()
	_running = null

func _fail(message: String) -> bool:
	error = message
	presentation.emit({"kind": "error", "text": message})
	return false
