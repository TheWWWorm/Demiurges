class_name ELMeleePlayback
extends Node
## Combat resolution as the originals show it (EL1, EL2).
##
## The rules settle every blow at once; the originals play them from a graph
## of visual events instead. This node holds the battle's events from the
## first strike on and plays them back in order:
##
## - Attackers are taken one after another. A blocked attacker runs to its
##   fight point on the centre line (the mean of where its lines to the
##   blockers cross it, stopped 0.75 short on its own side) while the first
##   blocker runs to it, stopping at the larger of their contact ranges
##   (CombatCreatures AtRange, scaled by the model in the second game). An
##   unblocked attacker runs to contact range of the defending hero.
## - The two face each other; blows are struck one at a time. Each blow's
##   attack clip lands its hit sound, the damage and the victim's hit or death
##   at the clip's impact frame; the next blow waits for both clips.
## - A blocker walks home when its exchange is over and the next blocker sets
##   off at once; an attacker walks home after its last blow and the next
##   attacker sets off at the same moment. The battle goes on once everyone
##   is home and has lain down to rest (or got up).
## - Space (skip_exchange) ends the current attacker's exchange at once: its
##   remaining blows land together, hits and deaths still heard; it then walks
##   home as usual while the next attacker sets off (both originals). Space
##   during the last walk home puts everyone home (lying down to rest) at
##   once; what follows the attacks plays as usual.
##
## Moves use the clip found by its original code (Run, else Walk) at twice the
## clip's recorded speed (2.0 without one), the clip at its native 30 fps; the
## second game scales both by the model. Returning wounded figures walk (first
## game: a third of their toughness lost; second game: attackers with any
## wound, blockers never); the wounds are the damage it still has, so a
## figure that regenerated runs. HideMotion (CombatFastMode) runs every move at 20
## units/s. The hero's contact radius is unconfirmed and uses a creature's
## usual range.
##
## Layout (EL1, EL2; constants): heroes stand
## at x ±3.75; a side's creatures take the first free of ten slots on an arc
## of radius 12.75 about x = -6 (mirrored for side 0), two per angle step,
## slots 6-9 a second row 1.5 further out. Home slots sit 1.5 further from the
## centre; front-line slots 3 closer in. A declared attacker or blocker runs to
## its front line after a random 0-0.1 s stagger (a blocker then faces its
## attacker); a withdrawn one walks back through it.
## Every walk home passes the front line, then the figure faces the enemy hero.

const FIGHT_BACKOFF := 0.75
const HERO_X := 3.75
const ARC_CENTRE := -6.0
const ARC_RADIUS := 12.75
const SECOND_ROW := 1.5
const HOME_OUT := 1.5
const FRONT_IN := 3.0
const SLOTS := 10
const IslandFormation := preload("res://src/allods/formation.gd")
const Islands := preload("res://src/allods/effects.gd")
enum Line { HOME, FRONT }
const HERO_RANGE := 1.5
const FAST_SPEED := 20.0
const FALLBACK_SPEED := 2.0
const WALK_CODE := 0x80140000
const RUN_CODE := 0x80100000
## Kinds that start the battle's next stage; they wait until everyone is home.
## The melee's destroy flags (stung bees, doomed and envenomed figures) are
## one: their deaths come once the figures are back in their slots (#396).
const AFTER_KINDS := ["phase", "turn_cleanup", "turn_pos_rune", "turn_neg_rune", "turn_stasis", "combat_end", "melee_destroy_cue"]

## The duel view (ELDuel view script): models, homes and event handling.
var view: Node
var queue: Array[Dictionary] = []
var _capturing := false
var _capture_finished := false
var _dispatching := false
var _running := false
var _serial := 0
## id -> {points: Array[Vector3], speed: float, finish: float (facing yaw or NAN)}
var _moves := {}
var _trails: Dictionary[int, MovementTrail] = {}
## The blows being played, the events after them, and the first blow whose
## events are not yet handled.
var _blows: Array[Dictionary] = []
var _after: Array[Dictionary] = []
var _next_blow := 0
## Damage each figure has taken in the blows shown so far, less any it
## regenerated (the rules clear combat damage before the playback ends).
var _wounds := {}
## An attacker keeps the stance it had when combat began until it gets home.
var _attacker_rest := {}
## The stance at the end of each exchange can be shown at home even when a
## timed effect still holds the full board stamp. Later stamps take over.
var _resolved_rest := {}
## Space asks to skip an exchange: taken by the next blow's attacker (before
## the first blow), or by everyone still walking home (after the last one).
var _skip_requested := false
## The attacker whose exchange is skipped: its remaining blows land at once
## (their hit sounds and deaths still play). -1 when none.
var _skip_attacker := -1
## The attacker whose blows are being played.
var _current_attacker := -1
## The blows are still being played (not yet the final walk home).
var _in_blows := false
## The figures are walking home after the last blow.
var _homing := false
## Figures whose exchange ends with the blow being played. A clip that ends
## before the walk home keeps its last frame (holds_pose) instead of dropping
## into the idle for the few frames until the figure sets off.
var _homeward := {}
## The timer a blow is waiting on (_wait).
var _timer: SceneTreeTimer
## The attackers and blockers of the combat being shown (id -> true). The
## shown board can still list them as declared after the playback has brought
## them home (a life drain's heal holds it until its effect arrives, which a
## skipped exchange leaves still in flight): they stay home rather than step
## out to the front line again. Each is forgotten once the shown board no
## longer declares it, and all of them once the shown board is of another
## turn: the rules end the turn with the combat, and an aggressive creature
## that blocked in it is declared at once as the next turn's attacker (#347).
var _fought := {}
## The turn (ELDuel.turn_serial) of the combat `_fought` comes from.
var _fought_turn := -1
## Longest wait for figures lying down or getting up before the turn goes on.
## Only a guard against a clip that never ends: the originals wait as long
## as the clips take.
const SETTLE_LIMIT := 10.0

## A side's slot position in remake axes (original x, -y).
static func slot_position(side: int, index: int, line: Line, islands := false) -> Vector3:
	if islands and index >= 0 and index < SLOTS and (index >= 2 or line == Line.FRONT):
		return IslandFormation.place(side, index, line == Line.FRONT)
	var step := acos(11.55 / 12.75) / 4.0
	var pair := (index % SLOTS) >> 1
	var radius := ARC_RADIUS + SECOND_ROW * float(index / SLOTS)
	var first := 0
	if pair >= 3:
		radius += SECOND_ROW
		first = 1
		pair -= 3
	var angle := float(first + 2 * pair + 2) * step
	if line == Line.FRONT: radius -= FRONT_IN
	var x := cos(angle) * radius + ARC_CENTRE + (HOME_OUT if line == Line.HOME else 0.0)
	var y := sin(angle) * radius * (1.0 if index % 2 == 1 else -1.0)
	if side == 0:
		x = -x
		y = -y
	return Vector3(x, 0, -y)

static func hero_position(side: int) -> Vector3:
	return Vector3(-HERO_X if side == 0 else HERO_X, 0, 0)

## Attack or block declared: the creature runs to its front-line slot after
## a short stagger. A blocker then faces the attacker it blocks; at the
## exchange it sets off from there, clear of its own hero.
func step_out(id: int, facing := -1) -> void:
	var c: Dictionary = view.shown_creature(id)
	if not _has(id) or c.is_empty(): return
	var front := _front_of(id)
	var yaw := _yaw_at(front, int(c.owner))
	if facing >= 0: yaw = _yaw_to(front, _front_of(facing))
	_move(id, [front], true, yaw, randf() * 0.1)

## The figures the shown board declares (`declared`) less those that already
## fought in the combat just shown; those it no longer lists are forgotten.
## `turn` is the shown board's turn: a later turn's declarations are new.
func not_fought(declared: Array[int], turn: int) -> Array[int]:
	if turn != _fought_turn: _fought.clear()
	for known: int in _fought.keys():
		if not declared.has(known): _fought.erase(known)
	var rest: Array[int] = []
	for id: int in declared:
		if not _fought.has(id): rest.append(id)
	return rest

## A blocker already out turns to the attacker it now blocks.
func face_block(id: int, attacker: int) -> void:
	if not _has(id): return
	var yaw := _yaw_to(_position(id), _front_of(attacker))
	if _moves.has(id): _moves[id].finish = yaw
	else: view.models[id].rotation.y = yaw

## Where a declared attacker stands: its front-line slot.
func _front_of(id: int) -> Vector3:
	var c: Dictionary = view.shown_creature(id)
	if not _has(id) or c.is_empty(): return _position(id)
	return slot_position(int(c.owner), int(view.models[id].get_meta("slot", 0)), Line.FRONT, view.profile is ELAllodsProfile)

func _yaw_to(at: Vector3, target: Vector3) -> float:
	return atan2(target.x - at.x, target.z - at.z)

## Attack withdrawn: back through the front line to its home slot.
func step_back(id: int) -> void:
	var c := _returning_creature(id)
	if not _has(id) or c.is_empty(): return
	_move(id, _home_path(id, int(c.owner)), true, _yaw_at(view.homes[id], int(c.owner)))

func change_side(id: int, side: int) -> void:
	_move(id, [view.homes[id]], true, _yaw_at(view.homes[id], side))

func _home_path(id: int, side: int) -> Array:
	var slot := int(view.models[id].get_meta("slot", 0))
	var front := slot_position(side, slot, Line.FRONT, view.profile is ELAllodsProfile)
	var path: Array = []
	# Only a figure that has left its front line walks back through it.
	if flat_distance(_position(id), view.homes[id]) > flat_distance(front, view.homes[id]) + 0.01: path.append(front)
	path.append(view.homes[id])
	return path

## The yaw that faces the opposing hero from where a figure stands.
func _enemy_yaw(id: int, side: int) -> float:
	return _yaw_at(_position(id), side)

func _yaw_at(at: Vector3, side: int) -> float:
	var target: Vector3 = view.models[1 - side].position if _has(1 - side) else hero_position(1 - side)
	return atan2(target.x - at.x, target.z - at.z)

static func flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

## Whether a figure about to walk home keeps the last frame of its clip.
func holds_pose(id: int) -> bool:
	return _homeward.has(id)

## Figures that held their attack pose but are not setting off after all take
## up their idle as usual.
func _release(held: Array) -> void:
	for id: int in held:
		if _has(id) and not _moves.has(id) and not view.models[id].playing: view._animation_done(view.models[id].clip, id)

func busy() -> bool:
	return _running or _capturing

## The current combat batch is complete. Any later actions wait in the cast
## queue, including while the deferred playback start is still pending.
func blocks_cast_queue() -> bool:
	return _capture_finished or _running

## An event the playback hands back to the view is being handled.
func dispatching() -> bool:
	return _dispatching

## Whether the playback is moving this figure (its run/walk clip must stay).
func moving(id: int) -> bool:
	return _moves.has(id)

func has_moves() -> bool:
	return not _moves.is_empty()

## Space during the attacks: the current attacker's remaining blows land at
## once (their hit sounds and deaths still play); it walks home while the next
## attacker sets off as usual, so each press skips one attacker. During the
## final walk home all figures are home at once, resting ones already lying
## down. What follows the attacks (deaths after them, the next phase) plays as
## usual. False once the figures are home (the caller finishes the playback
## then).
func skip_exchange() -> bool:
	if not _capturing and not _in_blows and not _homing: return false
	if _in_blows and _current_attacker >= 0: _skip_attacker = _current_attacker
	else: _skip_requested = true
	if _timer != null: _timer.time_left = 0.0
	return true

## Whether `attacker`'s blows land at once: a pending skip is taken by it.
func _take_skip(attacker: int) -> bool:
	if _skip_requested:
		_skip_requested = false
		_skip_attacker = attacker
	return _skip_attacker >= 0 and _skip_attacker == attacker

## A skip is waiting to be taken or holds for the current attacker.
func _skip_pending() -> bool:
	return _skip_requested or (_skip_attacker >= 0 and _skip_attacker == _current_attacker)

## Everyone out on the field is home at once; a resting figure is already
## lying down (no tap clip).
func _snap_home() -> void:
	view._skipping_presentation = true
	finish_moves()
	view._skipping_presentation = false

func finish_moves() -> void:
	for id: int in _moves.keys(): _arrive(id)

## Whether a figure stands away from its home slot (at its fight point or on
## the front line): it stays on its feet until it has walked home.
func away(id: int) -> bool:
	return _has(id) and view.homes.has(id) and flat_distance(_position(id), view.homes[id]) > 0.05

func shown_resting(id: int, resting: bool, serial: int) -> bool:
	if _attacker_rest.has(id): return bool(_attacker_rest[id])
	var resolved: Dictionary = _resolved_rest.get(id, {})
	if not resolved.is_empty() and serial < int(resolved.serial): return bool(resolved.resting)
	return resting

## Capture from the start of combat, including effects resolved before any blow.
func capture(data: Dictionary) -> bool:
	if _dispatching: return false
	if not busy() and not data.get("kind") in ["combat_start", "strike"]: return false
	if data.kind == "strike" and not data.has("attacking"): stamp_strike(data)
	if data.kind != "combat_start": queue.append(data)
	if data.kind == "combat_end": _capture_finished = true
	if data.kind == "combat_start":
		_fought.clear()
		var shown: Dictionary = data.get("shown", {})
		_fought_turn = int(shown.get("turn", view.duel.turn_serial))
		for id: int in shown.get("attacks", []): _fought[id] = true
		for id: int in shown.get("blocks", {}): _fought[id] = true
	if not busy():
		_resolved_rest.clear()
		if data.kind == "combat_start":
			for id: int in data.shown.attacks:
				_attacker_rest[id] = data.shown.creatures.get(id, {}).get("resting", false)
		_capturing = true
		call_deferred("_start")
	return true

## Records what the strike needs once the rules have moved on: the attacking
## side and each figure's contact range and wounds rule inputs.
func stamp_strike(strike: Dictionary) -> void:
	var duel: ELDuel = view.duel
	strike.attacking = int(duel.attacker)
	for key: String in ["from", "to"]:
		var id := int(strike[key])
		var c: Dictionary = duel.creatures.get(id, {})
		strike[key + "_owner"] = int(c.get("owner", id)) if id >= 2 else id
		strike[key + "_range"] = float(view.profile.table("CombatCreatures").get(str(c.get("card", "")), {}).get("AtRange", HERO_RANGE)) if id >= 2 else HERO_RANGE

func _start() -> void:
	if not _capturing: return
	_capturing = false
	_running = true
	_serial += 1
	_play(_serial)

## Ends the playback at once: every held event is handled and the figures
## stand at home (a new battle, a load, or a check that needs the result).
func finish() -> void:
	_clear_trails()
	if not busy(): return
	_serial += 1
	_capturing = false
	_reset_skip()
	var held := _homeward.keys()
	_homeward.clear()
	finish_moves()
	var rest: Array[Dictionary] = []
	for index in range(_next_blow, _blows.size()): rest.append_array(_blows[index].events)
	rest.append_array(_after)
	rest.append_array(queue.filter(func(data: Dictionary) -> bool: return data.kind != "strike"))
	_blows.clear()
	_after.clear()
	queue.clear()
	for data: Dictionary in rest:
		if data.kind == "turn_cleanup": _place_home()
		_dispatch(data)
	_place_home()
	_release(held)
	_running = false
	_capture_finished = false
	view._refresh()

func _reset_skip() -> void:
	_skip_requested = false
	_skip_attacker = -1
	_current_attacker = -1
	_in_blows = false
	_homing = false

func _place_home() -> void:
	_attacker_rest.clear()
	for id: int in view.homes:
		var c := _returning_creature(id)
		if _has(id) and not c.is_empty():
			view.models[id].position = view.homes[id]
			view.models[id].rotation.y = _enemy_yaw(id, int(c.owner))

## Drops the playback without handling anything (the battle is being replaced).
func abort() -> void:
	_clear_trails()
	_serial += 1
	_capturing = false
	_capture_finished = false
	_running = false
	_reset_skip()
	_homeward.clear()
	for id: int in _moves:
		if view.models.has(id):
			view.models[id].speed = 1.0
			view.battle_audio.stop_glide(view.models[id])
	_moves.clear()
	_blows.clear()
	_after.clear()
	queue.clear()
	_attacker_rest.clear()
	_resolved_rest.clear()
	_fought.clear()

func skipping_blow() -> bool:
	return _dispatching and _skip_pending()

func _dispatch(data: Dictionary) -> void:
	if data.kind == "damage": _wounds[int(data.target)] = int(_wounds.get(int(data.target), 0)) + int(data.amount)
	# A regeneration clears the figure's damage: it runs home unhurt (#385).
	if data.kind == "regenerate": _wounds.erase(int(data.target))
	if data.kind == "attack_resolved": _resolved_rest[int(data.id)] = {"serial": int(data.shown.serial), "resting": bool(data.resting)}
	_dispatching = true
	view._event(data)
	_dispatching = false

func _play(serial: int) -> void:
	# Split the events into what precedes the blows, each blow's results,
	# and the turn transition once the figures return to their slots.
	_blows.clear()
	_after.clear()
	_next_blow = 0
	_wounds.clear()
	var blows := _blows
	var after := _after
	var before: Array[Dictionary] = []
	for data: Dictionary in queue:
		if data.kind == "strike" and after.is_empty(): blows.append({"strike": data, "events": []})
		elif after.is_empty() and not data.kind in AFTER_KINDS:
			if blows.is_empty(): before.append(data)
			else: blows[-1].events.append(data)
		else: after.append(data)
	queue.clear()
	_dispatch_all(before)
	# Each attacker's blockers, for its fight point.
	var blockers := {}
	for blow: Dictionary in blows:
		var pair := _pair(blow.strike)
		if pair.y >= 2:
			if not blockers.has(pair.x): blockers[pair.x] = []
			if not blockers[pair.x].has(pair.y): blockers[pair.x].append(pair.y)
	var engaged := {}
	var fight_point := {}
	# Material hits already heard in a skipped exchange: its blows land
	# together, and each pair of figures is heard once.
	var heard := {}
	_in_blows = true
	for index in blows.size():
		var blow: Dictionary = blows[index]
		var strike: Dictionary = blow.strike
		var from := int(strike.from)
		var to := int(strike.to)
		var pair := _pair(strike)
		# The exchange is over when the next blow is another pair.
		var next := _pair(blows[index + 1].strike) if index + 1 < blows.size() else Vector2i(-1, -1)
		# The attacker already set off home during this blow's last wait.
		var sent_home := false
		_current_attacker = pair.x
		if _take_skip(pair.x):
			# Skipped before it set off: no approach and no attack clip.
			if engaged.get(pair.x, -1) != pair.y:
				if engaged.has(pair.x) and engaged[pair.x] >= 2: _go_home(int(engaged[pair.x]), true, strike)
				engaged[pair.x] = pair.y
		elif pair.y < 2:
			# Unblocked (or trampling on): run to the defending hero.
			if engaged.has(pair.x) and engaged[pair.x] >= 2: _go_home(int(engaged[pair.x]), false, strike)
			engaged[pair.x] = pair.y
			if _has(pair.x) and _has(pair.y):
				var reach := maxf(float(strike.from_range if from == pair.x else strike.to_range), HERO_RANGE) * _scale(pair.x)
				_move(pair.x, [_contact(_position(pair.y), _position(pair.x), reach)], true)
				if not await _moved([pair.x], serial): return
		elif engaged.get(pair.x, -1) != pair.y:
			# A new blocker meets the attacker at its fight point.
			if engaged.has(pair.x) and engaged[pair.x] >= 2: _go_home(int(engaged[pair.x]), true, strike)
			engaged[pair.x] = pair.y
			if not fight_point.has(pair.x) and _has(pair.x):
				fight_point[pair.x] = _fight_point(pair.x, blockers.get(pair.x, []))
				_move(pair.x, [fight_point[pair.x]], true)
			if _has(pair.y):
				var reach := maxf(_range_of(strike, pair.x) * _scale(pair.x), _range_of(strike, pair.y) * _scale(pair.y))
				var target: Vector3 = fight_point.get(pair.x, _position(pair.x))
				_move(pair.y, [_contact(target, _position(pair.y), reach)], true)
			if not await _moved([pair.x, pair.y], serial): return
			_face(pair.x, pair.y)
			_face(pair.y, pair.x)
		if _take_skip(pair.x):
			# A skipped blow lands at once. Its material hit (the attacker's
			# own attack sound for a figure without one) is still heard once
			# per pair, as are any deaths it causes.
			_dispatch(strike)
			var key := Vector2i(from, to)
			if _has(from) and _has(to) and not heard.has(key):
				heard[key] = true
				if view.battle_audio.hit_path(view.models[from], view.models[to]).is_empty(): view.battle_audio.unit(view.models[from], "attack")
				else: view.battle_audio.hit(view.models[from], view.models[to])
			_next_blow = index + 1
			_dispatch_all(blow.events)
		else:
			# The blow: attack clip, then at impact the hit sound and its results.
			_face(from, to)
			_dispatch(strike)
			# The fight close-up starts as the first blow is struck (the
			# original's Camera(3)), framed on the two figures.
			if not view.fight_shot and _has(from) and _has(to): view._auto_fight(from, to, (_position(from) + _position(to)) * 0.5)
			if _has(from):
				var model: ELModel = view.models[from]
				view.battle_audio.unit(model, "attack")
				model.play("uattack")
				if view.profile is ELAllodsProfile and _has(to): _lunge(model, view.models[to])
				var length := maxf(model.clip_seconds("uattack"), 0.0)
				var impact := float(model.timing.get("uattack", {}).get("impact", -1)) / 30.0
				if impact < 0.0 or impact > length: impact = length * 0.5
				# A skip during the swing lands this blow at once, with its sound.
				if not await _wait(impact, serial): return
				# Tka Rik and EI's casters never touch: the blow is what they let go.
				var flight := 0.0
				if view.profile is ELAllodsProfile and _has(to) and not _skip_pending(): flight = Islands.blow(view.effects, model, view.models[to])
				if flight > 0.0:
					impact += flight
					if not await _wait(flight, serial): return
				if _has(to):
					heard[Vector2i(from, to)] = true
					if flight <= 0.0: view.battle_audio.hit(model, view.models[to])
				_next_blow = index + 1
				_dispatch_all(blow.events)
				var own_rest := maxf(length - impact, 0.0)
				var rest := own_rest
				if _has(to) and blow.events.any(func(e: Dictionary) -> bool: return e.kind == "damage" and int(e.get("target", -1)) == to):
					rest = maxf(rest, maxf(view.models[to].clip_seconds("uhit"), 0.0))
				# The wait runs to the end of the victim's hit clip, often past
				# the striker's own clip: a figure this blow sends home keeps the
				# last frame of its clip and sets off from it.
				if next.x != pair.x: _homeward[pair.x] = true
				if pair.y >= 2 and (next.x != pair.x or next.y != pair.y): _homeward[pair.y] = true
				# An attacker done with its last blow sets off as its own clip
				# ends, not after the victim's hit clip: standing frozen in its
				# last frame for that long (0.4 s at a hero) read as a stutter
				# before the walk home.
				if from == pair.x and next.x != pair.x and rest > own_rest + 0.05:
					if not await _wait(own_rest, serial): return
					_go_home(pair.x, false, strike)
					sent_home = true
					rest -= own_rest
				if not await _wait(rest, serial): return
			else:
				_next_blow = index + 1
				_dispatch_all(blow.events)
		var held := _homeward.keys()
		_homeward.clear()
		if next.x != pair.x:
			if pair.y >= 2: _go_home(pair.y, true, strike)
			if not sent_home: _go_home(pair.x, false, strike)
			engaged.erase(pair.x)
		elif next.y != pair.y and pair.y >= 2 and engaged.get(pair.x, -1) == pair.y:
			_go_home(pair.y, true, strike)
			engaged[pair.x] = -1
		_release(held)
	_in_blows = false
	_current_attacker = -1
	_skip_attacker = -1
	# After the last blow (or a hero's death, which stops the combat) every
	# living figure goes home. A blocker with no blow of its own can still
	# be on its way out when the exchange is skipped.
	for id: int in view.models.keys():
		if id < 2 or not view.homes.has(id): continue
		var home: Vector3 = view.homes[id]
		var move: Dictionary = _moves.get(id, {})
		if not move.is_empty() and flat_distance(move.points[-1], home) <= 0.05: continue
		var out := away(id)
		if not out and move.is_empty(): continue
		var c := _returning_creature(id)
		if c.is_empty(): continue
		var yaw := _yaw_at(home, int(c.owner))
		if out:
			_move(id, _home_path(id, int(c.owner)), int(_wounds.get(id, 0)) == 0, yaw)
		else:
			# It hasn't left home yet. Settle its stance without starting a walk.
			move.points.clear()
			move.finish = yaw
			_arrive(id)
	_homing = true
	if not await _moved(_moves.keys(), serial): return
	_homing = false
	if _skip_requested: _snap_home()
	_skip_requested = false
	# A figure home again lies down (or gets up) before the turn goes on: the
	# next phase never cuts its tap clip short.
	if not await _settled(serial): return
	_attacker_rest.clear()
	view._auto_fight_over()
	var rest := after.duplicate()
	_blows.clear()
	_after.clear()
	_dispatch_all(rest)
	_running = false
	_capture_finished = false
	if not queue.is_empty():
		# Events that arrived meanwhile without a strike of their own.
		var late := queue.duplicate()
		queue.clear()
		_dispatch_all(late)
	view._refresh()

func _dispatch_all(events: Array) -> void:
	for data: Dictionary in events: _dispatch(data)

## (attacker, opponent) of a blow: the attacking side's creature first.
func _pair(strike: Dictionary) -> Vector2i:
	if int(strike.from_owner) == int(strike.attacking): return Vector2i(int(strike.from), int(strike.to))
	return Vector2i(int(strike.to), int(strike.from))

func _range_of(strike: Dictionary, id: int) -> float:
	return float(strike.from_range) if int(strike.from) == id else float(strike.to_range)

func _has(id: int) -> bool:
	return view.models.has(id) and is_instance_valid(view.models[id])

func _position(id: int) -> Vector3:
	return view.models[id].position if _has(id) else Vector3.ZERO

## Second game: ranges and speeds follow the model's scale.
func _scale(id: int) -> float:
	if view.profile.id != "el2" or not _has(id): return 1.0
	return view.models[id].scale.x

## `distance` from `target` toward `from` (stay put when already closer).
func _contact(target: Vector3, from: Vector3, distance: float) -> Vector3:
	var offset := Vector3(from.x - target.x, 0, from.z - target.z)
	if offset.length() <= distance or offset.length() < 0.001: return from
	return target + offset.normalized() * distance

## The mean of where the attacker's lines to its blockers cross the centre
## line, stopped 0.75 short toward the attacker.
func _fight_point(attacker: int, defenders: Array) -> Vector3:
	var a := _position(attacker)
	var sum := 0.0
	for id: int in defenders:
		var b := _position(id)
		if absf(b.x - a.x) > 0.001: sum += a.z + (0.0 - a.x) * (b.z - a.z) / (b.x - a.x)
	var point := Vector3(0, 0, sum / maxf(defenders.size(), 1))
	var back := Vector3(a.x - point.x, 0, a.z - point.z)
	return point + back.normalized() * FIGHT_BACKOFF if back.length() > 0.001 else point

func _face(id: int, target: int) -> void:
	if not _has(id) or not _has(target): return
	var direction := _position(target) - _position(id)
	if Vector2(direction.x, direction.z).length() > 0.001: view.models[id].rotation.y = atan2(direction.x, direction.z)

## An EI figure steps or swoops into its blow. The originals strike from the
## contact distance alone.
func _lunge(model: ELModel, target: ELModel) -> void:
	if not view.profile.models.has(model.template) or not Islands.steps_in(view.profile.models[model.template]): return
	var size := maxf(model.scale.x, 0.01)
	model.lunge = ELAllodsModels.lunge(view.profile.models[model.template], flat_distance(model.position, target.position) / size,
		(IslandFormation.torso(target).y - model.position.y) / size)

func _returning_creature(id: int) -> Dictionary:
	if _has(id) and view.models[id].get_meta("dying", false): return {}
	return view.shown_creature(id)

## A figure's walk home after its exchange; it faces the enemy once there.
func _go_home(id: int, blocker: bool, strike: Dictionary) -> void:
	if not _has(id) or not view.homes.has(id): return
	var c := _returning_creature(id)
	if c.is_empty(): return
	var wounds := int(_wounds.get(id, 0))
	var run := true
	if view.profile.id == "el1": run = wounds * 3 < int(c.get("toughness", 1))
	elif not blocker: run = wounds == 0
	_move(id, _home_path(id, int(c.owner)), run, _yaw_at(view.homes[id], int(c.owner)))

## Starts a move along `points` with the original clip and speed.
func _move(id: int, points: Array, run: bool, finish_yaw := NAN, delay := 0.0) -> void:
	if not _has(id) or points.is_empty(): return
	var model: ELModel = view.models[id]
	var fast := bool(view.settings.values.get("hide_motion", false))
	var run_clip := model.clip_for_code(RUN_CODE) if run or fast else ""
	var clip := run_clip
	if clip.is_empty(): clip = model.clip_for_code(WALK_CODE)
	if clip.is_empty() and (run or fast): clip = "crun" if model.has_clip("crun") else ""
	if clip.is_empty(): clip = "cwalk" if model.has_clip("cwalk") else ""
	var recorded := float(model.timing.get(clip, {}).get("speed", 0.0))
	var natural_speed := 2.0 * (recorded if recorded > 0.0 else FALLBACK_SPEED) * _scale(id)
	var speed := FAST_SPEED if fast else natural_speed
	# Accelerated travel keeps the authored run rate. Walk-only figures
	# need a faster cycle to keep pace with the accelerated path.
	var cadence := maxf(1.0, speed / maxf(natural_speed, 0.01)) if fast and run_clip.is_empty() else 1.0
	var path: Array[Vector3] = []
	for point: Vector3 in points: path.append(Vector3(point.x, 0, point.z))
	# The original names the move Run only when the figure has a clip under
	# the run code; otherwise it walks (and loops walk.wav).
	_moves[id] = {"points": path, "speed": speed, "finish": finish_yaw, "delay": delay, "clip": clip, "run": not run_clip.is_empty(), "cadence": cadence, "fast": fast}
	if delay <= 0.0: _set_off(id)

## The move's clip and its looping ground sound start together.
func _set_off(id: int) -> void:
	var move: Dictionary = _moves[id]
	var model: ELModel = view.models[id]
	model.speed = float(move.cadence)
	if not str(move.clip).is_empty() and model.clip != move.clip: model.play(move.clip)
	view.battle_audio.glide(model, bool(move.run))

## Stops a figure's move where it stands, without its arrival (a figure
## whose death is being shown).
func halt(id: int) -> void:
	if not _moves.has(id): return
	_moves.erase(id)
	if view.models.has(id) and is_instance_valid(view.models[id]):
		view.models[id].speed = 1.0
		view.battle_audio.stop_glide(view.models[id])

## Whether the figure is moving with this clip (its footfalls sound).
func stepping(id: int, clip: String) -> bool:
	return _moves.has(id) and float(_moves[id].delay) <= 0.0 and str(_moves[id].clip) == clip

func _process(delta: float) -> void:
	for id: int in _trails.keys():
		var trail := _trails[id]
		if not trail.advance(delta) and not _moves.has(id):
			trail.queue_free()
			_trails.erase(id)
	for id: int in _moves.keys():
		if not _has(id):
			_moves.erase(id)
			if view.models.has(id): view.battle_audio.stop_glide(view.models[id])
			continue
		var move: Dictionary = _moves[id]
		var model: ELModel = view.models[id]
		if float(move.delay) > 0.0:
			move.delay = float(move.delay) - delta
			if float(move.delay) > 0.0: continue
			_set_off(id)
		var step := float(move.speed) * delta
		var leave_trail := bool(move.fast) and model.is_visible_in_tree()
		var from := model.position
		while step > 0.0 and not move.points.is_empty():
			var goal: Vector3 = move.points[0]
			var flat := Vector3(goal.x - model.position.x, 0, goal.z - model.position.z)
			var distance := flat.length()
			if distance > 0.001:
				if leave_trail:
					_sample_trail(id, model)
					leave_trail = false
				model.rotation.y = atan2(flat.x, flat.z)
			if distance <= step:
				model.position = Vector3(goal.x, model.position.y, goal.z)
				step -= distance
				move.points.pop_front()
			else:
				model.position += flat.normalized() * step
				step = 0.0
		model.position.y = view.arena.ground_height(model.position.x, model.position.z)
		if id >= 2 and model.is_visible_in_tree() and not model.get_meta("pale", false):
			view.arena.stir_ground_fog(from, model.position, model.scale.x)
		if move.points.is_empty(): _arrive(id)

func _sample_trail(id: int, model: ELModel) -> void:
	if not _trails.has(id):
		var trail := MovementTrail.new()
		add_child(trail)
		_trails[id] = trail
	_trails[id].sample(model)

func _clear_trails() -> void:
	for trail: MovementTrail in _trails.values():
		trail.hide()
		trail.queue_free()
	_trails.clear()

## Keeps three short-lived snapshots of a running figure. The mesh and skin
## are shared with the live model; each copy keeps its own pose and opacity.
class MovementTrail extends Node3D:
	const INTERVAL := 0.04
	const LIFETIME := 0.14
	const SAMPLE_COUNT := 3
	const OPACITY := 0.27

	var _samples: Array[Dictionary] = []
	var _next := 0
	var _cooldown := 0.0

	func advance(delta: float) -> bool:
		_cooldown -= delta
		var visible_sample := false
		for snapshot: Dictionary in _samples:
			var node: Node3D = snapshot.node
			if not node.visible: continue
			snapshot.age += delta
			var opacity := OPACITY * maxf(0.0, 1.0 - float(snapshot.age) / LIFETIME)
			node.visible = opacity > 0.0
			visible_sample = visible_sample or node.visible
			if node.visible:
				for material: StandardMaterial3D in snapshot.materials.values():
					material.albedo_color.a = opacity * float(material.get_meta("source_alpha"))
		return visible_sample

	func sample(model: ELModel) -> void:
		if _cooldown > 0.0: return
		_cooldown = INTERVAL
		if _next == _samples.size():
			var node := Node3D.new()
			add_child(node)
			_samples.append({"node": node, "parts": {}, "materials": {}, "age": 0.0})
		var snapshot := _samples[_next]
		_next = (_next + 1) % SAMPLE_COUNT
		snapshot.age = 0.0
		snapshot.node.show()
		for name: String in model.parts:
			var part: MeshInstance3D = model.parts[name]
			var ghost: MeshInstance3D = snapshot.parts.get(name)
			if part.mesh == null or not part.is_visible_in_tree():
				if ghost != null: ghost.hide()
				continue
			var source := part.get_active_material(0) as StandardMaterial3D
			if source == null:
				if ghost != null: ghost.hide()
				continue
			if ghost == null:
				ghost = MeshInstance3D.new()
				ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				snapshot.node.add_child(ghost)
				snapshot.parts[name] = ghost
			if ghost.mesh == part.mesh:
				for index: int in ghost.get_meta("morphs", []): ghost.set_blend_shape_value(index, 0.0)
			else:
				ghost.mesh = part.mesh
			var morphs: Array = model._previous_morphs.get(name, [])
			for index: int in morphs: ghost.set_blend_shape_value(index, part.get_blend_shape_value(index))
			# A snapshot owns the indices of its frozen pose. The live model
			# reuses its pair as it moves through subsequent animation frames.
			ghost.set_meta("morphs", morphs.duplicate())
			var material: StandardMaterial3D = snapshot.materials.get(source)
			if material == null:
				material = source.duplicate()
				material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
				snapshot.materials[source] = material
			material.set_meta("source_alpha", source.albedo_color.a)
			material.albedo_color.a = source.albedo_color.a * OPACITY
			ghost.material_override = material
			ghost.global_transform = part.global_transform
			ghost.show()

## A move's end: the final facing, then the figure's resting clip.
func _arrive(id: int) -> void:
	var move: Dictionary = _moves.get(id, {})
	_moves.erase(id)
	if view.models.has(id): view.battle_audio.stop_glide(view.models[id])
	if not _has(id): return
	var model: ELModel = view.models[id]
	model.speed = 1.0
	if not move.is_empty() and not move.points.is_empty():
		var goal: Vector3 = move.points[-1]
		model.position = Vector3(goal.x, view.arena.ground_height(goal.x, goal.z), goal.z)
	if not move.is_empty() and not is_nan(float(move.finish)): model.rotation.y = float(move.finish)
	if not away(id): _attacker_rest.erase(id)
	view._animation_done("", id)

## Waits for the figures' moves; a skip of the exchange ends the wait.
func _moved(ids: Array, serial: int) -> bool:
	while serial == _serial and is_inside_tree() and not ((_in_blows or _homing) and _skip_pending()) and ids.any(func(id: Variant) -> bool: return _moves.has(int(id))):
		await get_tree().process_frame
	return serial == _serial

## Waits `seconds` of game time on a scene timer, so the blow's results land
## at the same point of the frame as the timed effect cues they go with; a
## skip of the exchange runs the timer out at once (skip_exchange).
func _wait(seconds: float, serial: int) -> bool:
	if seconds > 0.0 and is_inside_tree() and not _skip_pending():
		_timer = get_tree().create_timer(seconds, false)
		await _timer.timeout
		_timer = null
	return serial == _serial

## Waits while a figure plays its tap or untap clip (at most SETTLE_LIMIT).
func _settled(serial: int) -> bool:
	var left := SETTLE_LIMIT
	while left > 0.0 and serial == _serial and is_inside_tree() and view.figures_turning():
		await get_tree().process_frame
		left -= get_process_delta_time()
	return serial == _serial
