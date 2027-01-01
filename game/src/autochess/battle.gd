class_name ELAutochessBattle
extends RefCounted
## One real-time fight, simulated in fixed ticks without the scene tree, so
## every board of a round can run at once (and the same inputs give the same
## fight on every machine). Creatures walk to the nearest enemy and round
## whoever stands in their way, attack on their original attack clip's impact
## frame, use their adapted abilities on a recharge and die with their own
## death clip. Walls stand still and only answer the blows they take.
## Presentation reads `units` and the `events` list.
##
## Autochess sets up two armies on one board. A larger fight (ELThronesWar)
## has more sides, lanes to march along, buildings, and creatures that arrive
## while it goes on.
##
## native/el_battle.c is the same fight in C, for speed: both must give the same
## result to the last bit (tools/battle_native_check.gd), because a browser
## without the library plays with machines that have it. So the numbers that
## decide a fight are 64-bit floats, never Vector2s, and both sides do the same
## sums in the same order. Change one, change the other.

const TICK := 0.05
const QUIET_LIMIT := ELAutochessRules.QUIET_DRAW_SECONDS
const TIME_LIMIT := ELAutochessRules.BATTLE_SECONDS
const RETARGET := 0.5
const PROJECTILE_SPEED := 22.0
const SIDES := 5
const KNIGHT := "RDKN"

class Fighter:
	var id := 0
	## The way round whoever stands between it and its goal: a point to walk
	## to, and how long until it looks for the way again.
	var routed := false
	var way_x := 0.0
	var way_y := 0.0
	var route_left := 0.0
	## The enemy the way leads to.
	var route_to := -1
	## An enemy it found no way to, or only a long one, passed over for a while.
	var shut := -1
	var shut_left := 0.0
	var team := 0
	var code := ""
	var family := -1
	var rank := 0
	var tier := 1
	var uid := 0
	var item := ""
	var creep := false
	var echo := false
	var x := 0.0
	var y := 0.0
	var pos: Vector2:
		get: return Vector2(x, y)
		set(value):
			x = value.x
			y = value.y
	var facing := 0.0
	var radius := 0.7
	var hp := 1.0
	var max_hp := 1.0
	var damage := 1.0
	var defense := 0.0
	var interval := 1.35
	var speed := 3.0
	var ranged := false
	var reach := 1.5
	var flags: Array[String] = []
	var ability := {}
	var ability_power := 0.0
	var cooldown := 0.0
	var recharge := 1.0
	var regen := 0.0
	## Original Regeneration (n): recovery while out of the fight.
	var rest_regen := 0.0
	var last_hurt := -10.0
	var venoms: Array = []
	var evasion := 0.0
	var first_hit_bonus := 0.0
	var attack_frames := 40
	var attack_impact := 20
	var cast_frames := 0
	var cast_impact := 0
	# Action in progress: "", "attack", "cast".
	var action := ""
	var action_left := 0.0
	var impact_left := -1.0
	var action_target := -1
	var target := -1
	var retarget := 0.0
	var moving := false
	var dead := false
	## Counts the creature's lives: a death or a return to life starts a new
	## one, so effects begun in an earlier life stop when it changes.
	var life := 0
	var death_time := 0.0
	var revived := false
	var stunned := 0.0
	var silenced := 0.0
	var haste := 0.0
	var haste_left := 0.0
	var weakened := 0.0
	var weakened_left := 0.0
	var burn_left := 0.0
	var shield := 0.0
	var bless_left := 0.0
	var bless_attack := 0.0
	var poisons: Array = []
	var hits_dealt := 0
	var growth := 0
	var struck: Dictionary = {}
	## Walls ("NoAttack") and buildings never move. For a wall: the enemy whose
	## blow is still to be answered.
	var wall := false
	var provoked := -1
	var flies := false
	## A building: a target of its own kind, hurt `siege` times as much by a blow.
	var building := false
	var siege := 1.0
	## A tower's chosen target (-1: whoever is nearest).
	var focus := -1
	## The lane it marches along (-1: none) and the next point of it.
	var lane := -1
	var step := 0
	var dealt := 0.0
	var gear := {}
	var ward_used := false
	var dust_used := false
	var rod_left := 0.0
	var dusted := 0.0
	var rise_used := false

var profile: ELProfile
var units: Array[Fighter] = []
var events: Array[Dictionary] = []
const ITEM_GAP := 0.8
## Poisonous creatures: poison as a share of each blow (over 3 s).
const POISONOUS_SHARE := 0.33
var _item_marks := {}
var time := 0.0
var quiet := 0.0
var finished := false
var winner := -2
var round_number := 1
var rng := RandomNumberGenerator.new()
var deaths := 0
var commanded := [false, false, false, false, false]
var _accumulator := 0.0
var _next_id := 1
var _death_marks := {}
var _ticks := 0
var _movers: Array = []

## What a larger fight sets before its first creature arrives.
var bounds := ELAutochessRules.FIELD
## How far a creature sees enemies, and how far an ability reaches (metres).
var sight := INF
var span := INF
## Points of each lane, in marching order: [[x, y], ...].
var lanes: Array = []
## Goes on until somebody ends it; the fallen are cleared away.
var endless := false
## Ways round others looked for in one tick.
var route_limit := 4
var _routes_left := 0
var _index := {}
var _ring := {}
## The neighbour grid: the first creature of each cell and the next of each
## creature, by place in `units`.
const CELL := 3.0
var _columns := 1
var _rows := 1
var _head := PackedInt32Array()
var _next := PackedInt32Array()
var _widest := 1.0
## Ability usage counts by team, for tests and balance reports.
var casts := [0, 0, 0, 0, 0]

## `home`/`visitor` are formations (ELAutochessRules.formation): `home` on
## team 0 at its own points, `visitor` already mirrored for team 1.
func setup(data: ELProfile, home: Array, visitor: Array, seed_value: int, round_index := 1) -> void:
	open(data, seed_value, round_index)
	for placement: Dictionary in home: _add(placement, 0)
	for placement: Dictionary in visitor: _add(placement, 1)
	_apply_bell(units)
	_enter(units)
	if _alive(0).is_empty() or _alive(1).is_empty(): _finish()

## An empty field.
func open(data: ELProfile, seed_value: int, round_index := 1) -> void:
	_close_native()
	profile = data
	round_number = round_index
	rng.seed = seed_value
	units.clear()
	events.clear()
	_index.clear()
	_item_marks.clear()
	time = 0.0
	quiet = 0.0
	finished = false
	winner = -2
	deaths = 0
	_next_id = 1
	_death_marks.clear()
	_ticks = 0
	_widest = 1.0

## A group that arrives together: alliances and auras count within it.
func arrive(placements: Array, team: int) -> Array[Fighter]:
	var group: Array[Fighter] = []
	for placement: Dictionary in placements: group.append(_add(placement, team))
	_apply_bell(group)
	welcome(group)
	return group

## A creature that is in no table, such as a hero or a building: whoever asks
## fills it in and then enlists it.
func raise(team: int, code: String) -> Fighter:
	var f := Fighter.new()
	f.id = _next_id
	_next_id += 1
	f.team = team
	f.code = code
	f.facing = PI * 0.5 if team == 0 else -PI * 0.5
	return f

func enlist(f: Fighter) -> void:
	_widest = maxf(_widest, f.radius)
	_index[f.id] = f
	units.append(f)
	welcome([f])

## Takes a creature out of the fight: no death, no reward.
func dismiss(u: Fighter) -> void:
	u.dead = true
	u.life += 1
	u.hp = 0.0
	u.action = ""
	u.moving = false
	u.death_time = time
	_emit("death", {"u": u.id, "s": -1})
	if _handle != 0: ClassDB.class_call_static(LIBRARY, &"put", _handle, PackedFloat64Array([4.0, u.id]))

## The fight takes over creatures put into `units` from outside.
func welcome(group: Array[Fighter]) -> void:
	if _handle == 0:
		_enter(group)
		return
	_hand_over(group)
	for u: Fighter in group:
		if String(u.ability.get("kind", "")) == "death_aura": ClassDB.class_call_static(LIBRARY, &"put", _handle, PackedFloat64Array([3.0, u.id]))
	_step_native(0)

## Hurts (and stuns) the enemies of `team` round a point, but no building: a
## spell from outside the fight, in the name of the creature `source`.
func blast(team: int, source: int, x: float, y: float, radius: float, amount: float, seconds: float) -> void:
	if _handle != 0:
		ClassDB.class_call_static(LIBRARY, &"put", _handle, PackedFloat64Array([2.0, team, source, x, y, radius, amount, seconds]))
		_step_native(0)
		return
	var hit: Array[int] = []
	for o: Fighter in units:
		if o.dead or o.team == team or o.building: continue
		var dx := o.x - x
		var dy := o.y - y
		if sqrt(dx * dx + dy * dy) <= radius: hit.append(o.id)
	_emit("ability", {"u": source, "t": hit, "a": "blast"})
	for id: int in hit:
		if seconds > 0.0: _stun(unit(id), seconds)
		_harm(unit(id), amount, source, "ability")

func _add(placement: Dictionary, team: int, echo := false) -> Fighter:
	var f := _make(placement, team, echo)
	_widest = maxf(_widest, f.radius)
	_index[f.id] = f
	units.append(f)
	return f

func _make(placement: Dictionary, team: int, echo := false) -> Fighter:
	var code := String(placement.code)
	var index := int(placement.get("family", -1))
	var unit_tier := int(placement.get("tier", ELAutochessRules.tier(index) if index >= 0 else 1))
	var star := int(placement.get("rank", 0))
	var values := ELAutochessRules.stats(profile, code, unit_tier, star, index)
	var row := ELAutochessRules.original(profile, code)
	var f := Fighter.new()
	f.siege = float(placement.get("siege", 1.0))
	f.id = _next_id
	_next_id += 1
	f.team = team
	f.code = code
	f.family = index
	f.rank = star
	f.tier = unit_tier
	f.uid = int(placement.get("uid", 0))
	f.item = String(placement.get("item", "")) if not echo else ""
	f.creep = bool(placement.get("creep", false))
	f.echo = echo
	f.x = float(placement.point[0])
	f.y = float(placement.point[1])
	f.facing = float(placement.get("facing", PI * 0.5 if team == 0 else -PI * 0.5))
	f.lane = int(placement.get("lane", -1))
	f.step = int(placement.get("step", 0))
	f.radius = clampf(0.36 * float(row.get("AtRange", 1.5)) * float(row.get("Scale", 1.0)), 0.5, 1.25) * float(placement.get("wide", 1.0))
	f.max_hp = float(values.health)
	f.hp = f.max_hp
	f.damage = float(values.damage)
	f.defense = float(values.defense)
	f.interval = float(values.interval)
	f.speed = float(values.speed)
	f.ranged = String(values.role) == "Ranged"
	f.reach = float(values.reach)
	f.flags = values.flags
	f.wall = "NoAttack" in f.flags and not f.ranged
	f.flies = "Fly" in f.flags
	f.ability = values.ability
	# On a long road somebody else watches over the Fatalist's time (ELThronesWar).
	if bool(placement.get("patient", false)) and String(f.ability.get("kind", "")) == "fatalist":
		f.ability = f.ability.duplicate()
		f.ability["patience"] = float(f.ability.seconds)
		f.ability["seconds"] = 1e9
	f.ability_power = float(values.ability_power)
	f.cooldown = float(f.ability.get("start", 2.0))
	if "NSS" in f.flags: f.cooldown *= 0.5
	f.rest_regen = float(values.regen) * 0.015
	var clips := ELAutochessAbilities.clip_info(profile, code)
	f.attack_frames = int(clips.get("attack", 40))
	f.attack_impact = int(clips.get("attack_impact", f.attack_frames / 2))
	f.cast_frames = int(clips.get("cast", 0))
	f.cast_impact = int(clips.get("cast_impact", 0))
	return f

## Alliances, auras and items are fixed at the bell.
func _apply_bell(group: Array[Fighter]) -> void:
	for team in SIDES:
		var army := group.filter(func(u: Fighter) -> bool: return u.team == team and not u.creep)
		var rows: Array = []
		for u: Fighter in army: rows.append({"deployed": true, "family": u.family})
		var levels := ELAutochessAlliances.levels(profile, rows)
		for u: Fighter in army:
			var traits := ELAutochessAlliances.traits(profile, u.family)
			for key: String in levels:
				if key not in traits: continue
				var level := int(levels[key])
				match key:
					"chaots": u.damage *= 1.0 + 0.1 * level
					"kinets":
						u.recharge *= 1.0 + 0.2 * level
						u.interval /= 1.0 + 0.1 * level
					"vitals": u.regen += 0.01 * level
					"synthets": u.defense += 3.0 * level
					"flyers": u.evasion = 0.15 * level
					"strikers": u.first_hit_bonus = 0.3 * level
	# Each creature form's aura counts once per team.
	var seen := [{}, {}, {}, {}, {}]
	for source: Fighter in group:
		var a := source.ability
		if a.get("kind", "") != "aura" or seen[source.team].has(source.code): continue
		seen[source.team][source.code] = true
		for u: Fighter in group:
			if not _receives_support(u, source, String(a.scope)): continue
			u.damage *= 1.0 + float(a.get("attack", 0.0))
			u.max_hp *= 1.0 + float(a.get("health", 0.0))
			u.interval /= 1.0 + float(a.get("haste", 0.0))
			u.recharge *= 1.0 + float(a.get("recharge", 0.0))
			if a.get("elusive", false) and "Elusive" not in u.flags: u.flags.append("Elusive")
	# Items: flat values after percentage bonuses.
	for u: Fighter in group:
		if u.item.is_empty(): continue
		var g: Dictionary = ELAutochessArtifacts.RULES.get(u.item, {})
		u.gear = g
		u.max_hp += float(g.get("health", 0))
		u.max_hp = maxf(1.0, u.max_hp * (1.0 + float(g.get("fury_health", 0.0))))
		u.hp = u.max_hp
		u.damage += float(g.get("damage", 0))
		u.damage *= 1.0 + float(g.get("fury_attack", 0.0))
		u.defense += float(g.get("defense", 0))
		u.interval /= 1.0 + float(g.get("haste", 0.0))
		u.regen += float(g.get("regen", 0.0))
		if g.get("elusive", false) and "Elusive" not in u.flags: u.flags.append("Elusive")
		if g.get("first_strike", false) and "FS" not in u.flags: u.flags.append("FS")
		if g.get("ether_shield", false) and "NoTarget" not in u.flags: u.flags.append("NoTarget")
		if g.has("bless_attack"):
			u.bless_left = float(g.bless_seconds)
			u.bless_attack = float(g.bless_attack)
			u.shield += float(g.bless_shield)
		if g.has("rod"): u.rod_left = float(g.rod_every)
		if g.has("unity"):
			var other_lines := {}
			for o: Fighter in group:
				if o.team == u.team and o.family >= 0 and o.family != u.family: other_lines[o.family] = true
			var bonus := float(g.unity) + float(g.unity_per) * mini(other_lines.size(), int(g.unity_cap))
			u.damage *= 1.0 + bonus
			u.max_hp *= 1.0 + bonus
			u.hp = u.max_hp
	for u: Fighter in group:
		if u.item.is_empty(): continue
		var g := u.gear
		if g.has("aura_attack"):
			for o: Fighter in _allies_near(u, float(g.aura_radius), true, group):
				o.damage *= 1.0 + float(g.aura_attack)
				o.max_hp *= 1.0 + float(g.aura_health)
				o.hp = o.max_hp
		if g.has("shield_aura"):
			for o: Fighter in _allies_near(u, float(g.aura_radius), true, group): o.shield += float(g.shield_aura)
		if g.has("dominance"):
			for o: Fighter in group:
				if o.team != u.team: continue
				o.damage *= 1.0 + float(g.dominance)
				o.max_hp *= 1.0 + float(g.dominance)
				o.hp = o.max_hp
	for u: Fighter in group:
		u.max_hp = ceilf(u.max_hp)
		u.hp = u.max_hp
		u.damage = snappedf(u.damage, 0.1)

## A walking horror's aura of death strikes every creature as it enters.
func _enter(group: Array[Fighter]) -> void:
	for u: Fighter in group:
		if String(u.ability.get("kind", "")) == "death_aura": _death_aura(u)

func _receives_support(ally: Fighter, source: Fighter, scope: String) -> bool:
	if ally.dead or ally.team != source.team: return false
	match scope:
		"melee": return not ally.ranged
		"ranged": return ally.ranged
		"flying": return "Fly" in ally.flags
		"all": return true
	return false

func _allies_near(source: Fighter, radius: float, include_self: bool, among: Array[Fighter] = units) -> Array[Fighter]:
	var found: Array[Fighter] = []
	for o: Fighter in among:
		if o.dead or o.team != source.team: continue
		if o == source and not include_self: continue
		if _far(o, source) <= radius: found.append(o)
	return found

func unit(id: int) -> Fighter:
	return _index.get(id)

## The distance between two creatures.
func _far(a: Fighter, b: Fighter) -> float:
	var dx := a.x - b.x
	var dy := a.y - b.y
	return sqrt(dx * dx + dy * dy)

## The living enemies of `u` that an ability of its can reach.
func _enemies(u: Fighter) -> Array[Fighter]:
	var found: Array[Fighter] = []
	for o: Fighter in units:
		if not o.dead and o.team != u.team and (span == INF or _far(o, u) <= span): found.append(o)
	return found

func _alive(team: int) -> Array[Fighter]:
	var found: Array[Fighter] = []
	for u: Fighter in units:
		if not u.dead and u.team == team: found.append(u)
	return found

## Advances by `delta` real seconds of battle time; returns true once over.
func advance(delta: float) -> bool:
	if finished: return true
	_accumulator += delta
	var ticks := 0
	while _accumulator >= TICK:
		_accumulator -= TICK
		ticks += 1
	_run(ticks)
	return finished

func run_to_end() -> void:
	while not finished: _run(4000)

func _run(ticks: int) -> void:
	if ticks <= 0: return
	if native and _start_native():
		_step_native(ticks)
		return
	for i in ticks:
		if finished: break
		_tick()

## Marks a visible item proc, at most once per ITEM_GAP per carrier.
func _item_used(u: Fighter) -> void:
	if u == null or u.item.is_empty(): return
	if time - float(_item_marks.get(u.id, -9.0)) < ITEM_GAP: return
	_item_marks[u.id] = time
	_emit("item", {"u": u.id, "g": u.item})

func _emit(kind: String, values: Dictionary) -> void:
	values["k"] = kind
	values["time"] = time
	events.append(values)

func _tick() -> void:
	time += TICK
	quiet += TICK
	for u: Fighter in units.duplicate():
		if u.dead: continue
		_status(u)
	_sort_places()
	_count_rings()
	_routes_left = route_limit
	# Every creature decides from the same positions; alternating the order
	# keeps either side from acting first in a tick.
	var order := units.duplicate()
	if _ticks % 2 == 1: order.reverse()
	_ticks += 1
	_movers.clear()
	for u: Fighter in order:
		if u.dead: continue
		_think(u)
	for pair: Array in _movers:
		var mover: Fighter = pair[0]
		var goal: Fighter = pair[1]
		if mover.dead: continue
		if goal == null: _march(mover)
		elif not goal.dead: _walk(mover, goal.x, goal.y, _contact(mover, goal), goal)
	_sort_places()
	_separate()
	if endless:
		if _ticks % 20 == 0: _clear_fallen()
	else: _check_end()

const FALLEN_SECONDS := 10.0

func _clear_fallen() -> void:
	var kept: Array[Fighter] = []
	for u: Fighter in units:
		if u.dead and time - u.death_time > FALLEN_SECONDS:
			_index.erase(u.id)
			_death_marks.erase(u.id)
		else: kept.append(u)
	units = kept

## Puts every living creature into its cell of the neighbour grid.
func _sort_places() -> void:
	_columns = int(bounds.size.x / CELL) + 1
	_rows = int(bounds.size.y / CELL) + 1
	_head.resize(_columns * _rows)
	_head.fill(-1)
	_next.resize(units.size())
	for i in range(units.size() - 1, -1, -1):
		var u := units[i]
		if u.dead: continue
		var cell := clampi(int((u.y - bounds.position.y) / CELL), 0, _rows - 1) * _columns + clampi(int((u.x - bounds.position.x) / CELL), 0, _columns - 1)
		_next[i] = _head[cell]
		_head[cell] = i

## Places in `units` of the living in the cells within `radius` of a point, cell
## after cell. Some of them stand a little further away.
func _around(x: float, y: float, radius: float) -> PackedInt32Array:
	var found := PackedInt32Array()
	var left := clampi(int((x - radius - bounds.position.x) / CELL), 0, _columns - 1)
	var right := clampi(int((x + radius - bounds.position.x) / CELL), 0, _columns - 1)
	var top := clampi(int((y - radius - bounds.position.y) / CELL), 0, _rows - 1)
	var bottom := clampi(int((y + radius - bounds.position.y) / CELL), 0, _rows - 1)
	for row in range(top, bottom + 1):
		for column in range(left, right + 1):
			var i := _head[row * _columns + column]
			while i >= 0:
				found.append(i)
				i = _next[i]
	return found

## How many melee creatures stand round each enemy they fight.
func _count_rings() -> void:
	_ring.clear()
	for f: Fighter in units:
		if f.dead or f.ranged or f.target < 0: continue
		var o := unit(f.target)
		if o != null and not o.dead and _far(f, o) <= _contact(f, o) + 0.3: _ring[o.id] = int(_ring.get(o.id, 0)) + 1

func _status(u: Fighter) -> void:
	u.stunned = maxf(0.0, u.stunned - TICK)
	u.shut_left = maxf(0.0, u.shut_left - TICK)
	u.silenced = maxf(0.0, u.silenced - TICK)
	u.dusted = maxf(0.0, u.dusted - TICK)
	if u.haste_left > 0.0:
		u.haste_left -= TICK
		if u.haste_left <= 0.0: u.haste = 0.0
	if u.weakened_left > 0.0:
		u.weakened_left -= TICK
		if u.weakened_left <= 0.0: u.weakened = 0.0
	if u.bless_left > 0.0:
		u.bless_left -= TICK
		if u.bless_left <= 0.0: u.bless_attack = 0.0
	u.burn_left = maxf(0.0, u.burn_left - TICK)
	if u.burn_left <= 0.0 and u.hp < u.max_hp:
		var rate := u.regen
		# Regeneration closes wounds between blows: it works only after two
		# seconds without damage, so it decides long fights, not duels.
		if time - u.last_hurt >= 2.0: rate += u.rest_regen
		if rate > 0.0: u.hp = minf(u.max_hp, u.hp + u.max_hp * rate * TICK)
	# Item aura regeneration.
	if u.gear.has("aura_regen"):
		for o: Fighter in _allies_near(u, float(u.gear.aura_radius), false):
			if o.burn_left <= 0.0: o.hp = minf(o.max_hp, o.hp + o.max_hp * float(u.gear.aura_regen) * TICK)
	if String(u.ability.get("kind", "")) == "parasite":
		u.hp -= u.max_hp * float(u.ability.share) * TICK
		if u.hp <= 0.0:
			u.hp = 1.0
	# Original Fatalist died at the end of a turn in which it took no damage.
	if String(u.ability.get("kind", "")) == "fatalist" and time - maxf(u.last_hurt, 0.0) >= float(u.ability.seconds):
		_die(u, -1)
		return
	var life := u.life
	var kept: Array = []
	for poison: Dictionary in u.poisons:
		var amount := float(poison.dps) * TICK
		poison.left = float(poison.left) - TICK
		if amount > 0.0: _harm(u, amount, int(poison.source), "poison")
		# A lethal tick may have brought the creature straight back (a revive
		# item): the new life starts clean, so this pass ends here.
		if u.dead or u.life != life: return
		if float(poison.left) > 0.0: kept.append(poison)
	u.poisons = kept
	# Original venom killed a creature at the end of the combat phase. Here
	# it finishes a badly wounded creature when it runs its course.
	var venoms: Array = []
	for venom: Dictionary in u.venoms:
		venom.left = float(venom.left) - TICK
		if float(venom.left) > 0.0:
			venoms.append(venom)
			continue
		if u.tier < 5 and u.rank < 2 and u.hp <= u.max_hp * float(venom.threshold):
			_emit("ability", {"u": int(venom.source), "t": [u.id], "a": "venom"})
			_harm(u, u.hp + u.shield + 1.0, int(venom.source), "destroy")
			return
	u.venoms = venoms
	if u.cooldown > 0.0: u.cooldown -= TICK * u.recharge
	if u.rod_left > 0.0: u.rod_left -= TICK

func _think(u: Fighter) -> void:
	if u.action != "":
		_continue_action(u)
		return
	if u.stunned > 0.0:
		u.moving = false
		return
	if u.wall:
		if u.ranged: _shoot(u)
		else: _stand(u)
		return
	u.retarget -= TICK
	var current := unit(u.target)
	# Bloodthirsty creatures press the attack on their enemy until it falls.
	var pressing := "Berserk" in u.flags and current != null and not current.dead and current.team != u.team and _far(u, current) <= _contact(u, current) + 0.5
	if current == null or current.dead or current.team == u.team or (u.retarget <= 0.0 and not pressing):
		_choose_target(u)
		current = unit(u.target)
	if current == null:
		if u.lane >= 0: _movers.append([u, null])
		else: u.moving = false
		return
	# Abilities first, when ready.
	if u.cooldown <= 0.0 and u.silenced <= 0.0 and String(u.ability.get("kind", "")) in ELAutochessAbilities.ACTIVE and _can_cast(u):
		_start_cast(u, current)
		return
	if u.rod_left <= 0.0 and u.gear.has("rod") and _far(u, current) <= ELAutochessRules.RANGED_REACH + 2.0:
		_rod(u, current)
	if _far(u, current) <= _contact(u, current):
		u.moving = false
		u.routed = false
		u.facing = atan2(current.x - u.x, current.y - u.y)
		if u.dusted <= 0.0: _start_attack(u, current)
		return
	_movers.append([u, current])

## A wall holds its place. It strikes only an enemy who has just struck it and
## stands within its reach, one blow for a blow: archers shoot it unpunished. It
## keeps its broad side to the other army and does not turn.
func _stand(u: Fighter) -> void:
	u.moving = false
	u.target = -1
	if u.rod_left <= 0.0 and u.gear.has("rod"):
		var near := _nearest_enemy(u, ELAutochessRules.RANGED_REACH + 2.0, u.team, u)
		if near != null: _rod(u, near)
	if u.provoked < 0 or u.dusted > 0.0: return
	var enemy := unit(u.provoked)
	u.provoked = -1
	if enemy == null or enemy.dead or enemy.team == u.team or u.damage <= 0.0: return
	u.target = enemy.id
	_start_attack(u, enemy)

## A tower shoots at its chosen target or the nearest enemy within its reach.
func _shoot(u: Fighter) -> void:
	u.moving = false
	var enemy := unit(u.focus)
	if enemy == null or enemy.dead or enemy.team == u.team or _far(u, enemy) > u.reach: enemy = _nearest_enemy(u, u.reach, u.team, u)
	u.target = enemy.id if enemy != null else -1
	if enemy != null and u.dusted <= 0.0: _start_attack(u, enemy)

func _contact(u: Fighter, other: Fighter) -> float:
	if u.ranged: return u.reach + (other.radius if other.building else 0.0)
	return u.radius + other.radius + 0.45

## On along the lane: to its next point, then the one after.
func _march(u: Fighter) -> void:
	var points: Array = lanes[u.lane]
	while u.step < points.size():
		var dx := float(points[u.step][0]) - u.x
		var dy := float(points[u.step][1]) - u.y
		if dx * dx + dy * dy > 9.0: break
		u.step += 1
	if u.step >= points.size():
		u.moving = false
		return
	_walk(u, float(points[u.step][0]), float(points[u.step][1]), 2.0, null)

## Whether two bodies cannot share a place: both on the ground or both in the
## air. A flying wall bars both ways.
func _collide(a: Fighter, b: Fighter) -> bool:
	return a.flies == b.flies or (a.flies and a.wall) or (b.flies and b.wall)

## How far ahead a walker looks for bodies in its way (metres), and how much of
## their width it minds; a little less than they push each other apart, or a
## walker beside a body could never pass it.
const LOOKAHEAD := 6.0
const BRUSH := 0.9
const APART := 0.95
const ROUTE_SECONDS := 1.5
const SHUT_SECONDS := 2.0
## A way this much longer than the straight one (in twentieths of a metre)
## sends the walker to another enemy, if one is not much further.
const LONG_WAY := 80
var _detour := 0

## One step towards a point, until `stop` metres from it: straight if nobody
## stands between, else round them. Whoever walks is no obstacle: walkers
## push past each other (_separate).
func _walk(u: Fighter, goal_x: float, goal_y: float, stop: float, other: Fighter) -> void:
	var dx := goal_x - u.x
	var dy := goal_y - u.y
	var length := sqrt(dx * dx + dy * dy)
	if length < 0.001: return
	var left := maxf(0.0, length - stop)
	var pace := minf(u.speed * TICK, left + 0.05)
	var hx := dx / length
	var hy := dy / length
	u.route_left -= TICK
	var goal_id := other.id if other != null else -1
	if u.route_to != goal_id:
		u.routed = false
		u.route_left = 0.0
		u.route_to = goal_id
	var ahead := minf(left, LOOKAHEAD)
	var bodies := _standing(u, ahead + u.radius + _widest, other)
	if _open_way(u, bodies, hx, hy, ahead): u.routed = false
	else:
		if u.routed:
			var wx := u.way_x - u.x
			var wy := u.way_y - u.y
			var far := sqrt(wx * wx + wy * wy)
			if far < 0.3 or not _open_way(u, bodies, wx / far, wy / far, minf(far, ahead)): u.route_left = 0.0
		if u.route_left <= 0.0 and _routes_left > 0:
			_routes_left -= 1
			u.route_left = ROUTE_SECONDS
			u.routed = _find_way(u, goal_x, goal_y, stop, other)
			if other != null and (not u.routed or (_detour > LONG_WAY and u.shut_left <= 0.0)):
				# Ringed by others, or a long way round: look for another enemy,
				# and wait here if there is no way at all.
				if u.shut_left <= 0.0: u.retarget = 0.0
				u.shut = other.id
				u.shut_left = SHUT_SECONDS
		if u.routed:
			hx = u.way_x - u.x
			hy = u.way_y - u.y
			var away := sqrt(hx * hx + hy * hy)
			if away > 0.001:
				hx /= away
				hy /= away
		elif u.shut_left > 0.0 and other != null and u.shut == other.id:
			u.moving = false
			u.facing = atan2(dx, dy)
			return
	u.x = clampf(u.x + hx * pace, bounds.position.x, bounds.end.x)
	u.y = clampf(u.y + hy * pace, bounds.position.y, bounds.end.y)
	u.facing = atan2(hx, hy)
	u.moving = pace > 0.0001

## The bodies round `u` that will not step aside: walls, buildings, and
## whoever is in the middle of a blow or stunned.
func _standing(u: Fighter, radius: float, other: Fighter) -> Array[Fighter]:
	var found: Array[Fighter] = []
	for i: int in _around(u.x, u.y, radius):
		var b := units[i]
		if b != u and b != other and not b.dead and (b.wall or b.action != "" or b.stunned > 0.0) and _collide(u, b): found.append(b)
	return found

## Whether `u` can walk `length` metres in a direction between the bodies.
func _open_way(u: Fighter, bodies: Array[Fighter], hx: float, hy: float, length: float) -> bool:
	for b: Fighter in bodies:
		var ox := b.x - u.x
		var oy := b.y - u.y
		var along := ox * hx + oy * hy
		if along <= 0.0: continue
		var t := minf(along, length)
		ox -= hx * t
		oy -= hy * t
		var wide := (u.radius + b.radius) * BRUSH
		if ox * ox + oy * oy < wide * wide: return false
	return true

## The search for a way: a square of cells round the walker, a fine raster that
## a wide body fits through only where there is room for it.
const WAY_CELL := 0.5
const WAY_HALF := 20
const WAY_SIDE := 41
const WAY_CELLS := 1681
const WAY_STEPS := [[1, 0, 10], [0, 1, 10], [-1, 0, 10], [0, -1, 10], [1, 1, 14], [-1, 1, 14], [-1, -1, 14], [1, -1, 14]]
var _way_shut := PackedByteArray()
var _way_cost := PackedInt32Array()
var _way_from := PackedInt32Array()
var _heap := PackedInt32Array()

## Looks for the way to within `stop` metres of the goal (A*) and keeps the
## furthest point of it that can be walked to in a line. False if nothing
## leads any nearer.
func _find_way(u: Fighter, goal_x: float, goal_y: float, stop: float, other: Fighter) -> bool:
	var reach := WAY_HALF * WAY_CELL
	var bodies := _standing(u, reach + u.radius + _widest, other)
	_way_shut.resize(WAY_CELLS)
	_way_shut.fill(0)
	_way_cost.resize(WAY_CELLS)
	_way_cost.fill(1 << 30)
	_way_from.resize(WAY_CELLS)
	_way_from.fill(-1)
	var left := u.x - reach
	var top := u.y - reach
	for b: Fighter in bodies:
		var wide := (u.radius + b.radius) * BRUSH
		var x0 := clampi(int((b.x - wide - left) / WAY_CELL), 0, WAY_SIDE)
		var x1 := clampi(int((b.x + wide - left) / WAY_CELL) + 1, 0, WAY_SIDE - 1)
		var y0 := clampi(int((b.y - wide - top) / WAY_CELL), 0, WAY_SIDE)
		var y1 := clampi(int((b.y + wide - top) / WAY_CELL) + 1, 0, WAY_SIDE - 1)
		for cy in range(y0, y1 + 1):
			for cx in range(x0, x1 + 1):
				var ox := left + cx * WAY_CELL - b.x
				var oy := top + cy * WAY_CELL - b.y
				if ox * ox + oy * oy < wide * wide: _way_shut[cy * WAY_SIDE + cx] = 1
	var start := WAY_HALF * WAY_SIDE + WAY_HALF
	_way_shut[start] = 0
	_way_cost[start] = 0
	_heap.clear()
	var first := _way_left(start, left, top, goal_x, goal_y, stop)
	_heap_push(first * 4096 + start)
	var best := start
	var best_left := first
	var found := -1
	# A goal beyond the square is reached by leaving the square.
	var beyond := absf(goal_x - u.x) - stop > reach or absf(goal_y - u.y) - stop > reach
	while not _heap.is_empty():
		var key := _heap_pop()
		var cell := key & 4095
		if _way_shut[cell] == 2: continue
		_way_shut[cell] = 2
		var cx := cell % WAY_SIDE
		var cy := cell / WAY_SIDE
		var to_go := _way_left(cell, left, top, goal_x, goal_y, stop)
		if to_go < best_left:
			best_left = to_go
			best = cell
		if to_go == 0 or (beyond and (cx == 0 or cy == 0 or cx == WAY_SIDE - 1 or cy == WAY_SIDE - 1)):
			found = cell
			break
		for way: Array in WAY_STEPS:
			var nx: int = cx + way[0]
			var ny: int = cy + way[1]
			if nx < 0 or ny < 0 or nx >= WAY_SIDE or ny >= WAY_SIDE: continue
			var next := ny * WAY_SIDE + nx
			if _way_shut[next] != 0: continue
			if way[2] == 14 and (_way_shut[cy * WAY_SIDE + nx] == 1 or _way_shut[ny * WAY_SIDE + cx] == 1): continue
			var px := left + nx * WAY_CELL
			var py := top + ny * WAY_CELL
			if px < bounds.position.x or px > bounds.end.x or py < bounds.position.y or py > bounds.end.y: continue
			var cost: int = _way_cost[cell] + way[2]
			if cost >= _way_cost[next]: continue
			_way_cost[next] = cost
			_way_from[next] = cell
			_heap_push((cost + _way_left(next, left, top, goal_x, goal_y, stop)) * 4096 + next)
	if found < 0:
		if best_left > first - 20: return false
		found = best
	if found == start: return false
	_detour = _way_cost[found] + _way_left(found, left, top, goal_x, goal_y, stop) - first
	var path := PackedInt32Array()
	while found != start:
		path.append(found)
		found = _way_from[found]
	# The path runs from its end to its beginning.
	for n in mini(path.size(), 14):
		var cell := path[path.size() - 1 - n]
		var px := left + (cell % WAY_SIDE) * WAY_CELL
		var py := top + (cell / WAY_SIDE) * WAY_CELL
		var ox := px - u.x
		var oy := py - u.y
		var length := sqrt(ox * ox + oy * oy)
		if n > 0 and not _open_way(u, bodies, ox / length, oy / length, length): break
		u.way_x = px
		u.way_y = py
	return true

## What is left from a cell to the goal, in tenths of a cell.
func _way_left(cell: int, left: float, top: float, goal_x: float, goal_y: float, stop: float) -> int:
	var dx := left + (cell % WAY_SIDE) * WAY_CELL - goal_x
	var dy := top + (cell / WAY_SIDE) * WAY_CELL - goal_y
	return int(maxf(0.0, sqrt(dx * dx + dy * dy) - stop) * 20.0)

func _heap_push(key: int) -> void:
	var i := _heap.size()
	_heap.append(key)
	while i > 0:
		var above := (i - 1) >> 1
		if _heap[above] <= key: break
		_heap[i] = _heap[above]
		i = above
	_heap[i] = key

func _heap_pop() -> int:
	var result := _heap[0]
	var last := _heap.size() - 1
	var key := _heap[last]
	_heap.resize(last)
	if last == 0: return result
	var i := 0
	while true:
		var below := i * 2 + 1
		if below >= last: break
		if below + 1 < last and _heap[below + 1] < _heap[below]: below += 1
		if _heap[below] >= key: break
		_heap[i] = _heap[below]
		i = below
	_heap[i] = key
	return result

## Bodies keep apart: ground creatures from each other, flyers from other
## flyers (they pass over the ground), everyone from flying walls. Two passes,
## so a crowd settles too. Nobody pushes a wall, and of two walkers the
## smaller gives way more.
func _separate() -> void:
	for _pass in 2:
		for i in units.size():
			var a := units[i]
			if a.dead: continue
			for j: int in _around(a.x, a.y, a.radius + _widest):
				if j <= i: continue
				var b := units[j]
				if a.wall and b.wall: continue
				# On a field seen from above, nobody comes to rest over another.
				var aloft := not _collide(a, b)
				if aloft and (not endless or a.moving or b.moving): continue
				var dx := b.x - a.x
				var dy := b.y - a.y
				var distance := sqrt(dx * dx + dy * dy)
				var wanted := (a.radius + b.radius) * APART
				if distance >= wanted: continue
				if distance > 0.001:
					dx /= distance
					dy /= distance
				else:
					dx = 0.0
					dy = 1.0 if a.id < b.id else -1.0
				var push := wanted - distance
				# A creature in the middle of a blow holds its ground; two
				# of them still ease apart, slowly.
				var a_fixed := a.wall or a.action != ""
				var b_fixed := b.wall or b.action != ""
				var a_share := 0.0
				var b_share := 0.0
				if a.wall: b_share = 1.0
				elif b.wall: a_share = 1.0
				elif (a_fixed and b_fixed) or aloft:
					a_share = 0.125
					b_share = 0.125
				elif a_fixed: b_share = 1.0
				elif b_fixed: a_share = 1.0
				else:
					a_share = b.radius * b.radius / (a.radius * a.radius + b.radius * b.radius)
					b_share = 1.0 - a_share
				a.x -= dx * push * a_share
				a.y -= dy * push * a_share
				b.x += dx * push * b_share
				b.y += dy * push * b_share
	for u: Fighter in units:
		if u.wall: continue
		u.x = clampf(u.x, bounds.position.x, bounds.end.x)
		u.y = clampf(u.y, bounds.position.y, bounds.end.y)

## How much further away a building, or an enemy it found no way to, seems.
const LEAVE_BUILDING := 4.0
const LEAVE_SHUT := 6.0

func _choose_target(u: Fighter) -> void:
	u.retarget = RETARGET
	var best: Fighter = null
	var best_score := INF
	var elusive := "Elusive" in u.flags or "UB" in u.flags
	var among: Array = units if sight == INF else Array(_around(u.x, u.y, sight)).map(func(i: int) -> Fighter: return units[i])
	for o: Fighter in among:
		if o.dead or o.team == u.team: continue
		var score := _far(u, o)
		if score > sight: continue
		if o.building: score += LEAVE_BUILDING
		if elusive:
			# Unblockable creatures slip past the front line to the casters.
			if not endless: score -= (o.x if u.team == 0 else -o.x) * 1.5
			if o.ranged: score -= 4.0
		if u.shut_left > 0.0 and o.id == u.shut: score += LEAVE_SHUT
		if o.id == u.target: score -= 1.5
		elif not u.ranged and not elusive:
			# An enemy already ringed by friends is worth less than a free one
			# a little further away, so melee creatures spread out instead of
			# queueing behind each other.
			var ringed := int(_ring.get(o.id, 0))
			if ringed >= 2: score += 1.5 * (ringed - 1)
		if score < best_score:
			best_score = score
			best = o
	u.target = best.id if best != null else -1

## Temporary attack speed (a rally) shortens the gesture once, when it
## starts: its duration and impact are fixed then and count down in battle
## time, so a rally ending mid-swing does not change that swing.
func _start_attack(u: Fighter, other: Fighter) -> void:
	var speed := (1.0 + u.haste)
	var total := u.interval / speed
	var clip := float(u.attack_frames) / 30.0
	var impact := float(u.attack_impact) / 30.0
	if clip > total: impact *= total / clip
	# First strike: the opening blow on each enemy lands at once and throws
	# that enemy's own swing off balance.
	if "FS" in u.flags and not u.struck.has(other.id):
		impact = minf(impact, 0.12)
		if other.action == "attack" and other.impact_left > 0.0 and "FS" not in other.flags:
			other.impact_left += 0.35
			other.action_left += 0.35
	u.action = "attack"
	u.action_left = total
	u.impact_left = impact
	u.action_target = other.id
	_emit("attack", {"u": u.id, "t": other.id, "d": total, "s": minf(1.0, total / clip) if clip > 0 else 1.0})

func _can_cast(u: Fighter) -> bool:
	var a := u.ability
	match String(a.kind):
		"revive": return _revive_candidate(u) != null
		"rally": return units.any(func(o: Fighter) -> bool: return _receives_support(o, u, String(a.scope)) and (span == INF or _far(o, u) <= span))
		"nova":
			return _enemies(u).any(func(o: Fighter) -> bool: return not _magic_screen(o) and (_nova_match(o, String(a.filter)) or a.has("fallback")))
		"execute", "bolt", "stun", "silence", "drain", "dispel": return _ability_target(u) != null
	return false

func _start_cast(u: Fighter, current: Fighter) -> void:
	var frames := u.cast_frames if u.cast_frames > 0 else u.attack_frames
	var impact := u.cast_impact if u.cast_frames > 0 else u.attack_impact
	var speed := (1.0 + u.haste)
	var total := maxf(0.6, float(frames) / 30.0) / speed
	var target := _ability_target(u)
	u.action = "cast"
	u.action_left = total
	u.impact_left = float(impact) / 30.0 / speed
	u.action_target = target.id if target != null else current.id
	if target != null: u.facing = atan2(target.x - u.x, target.y - u.y)
	u.cooldown = float(u.ability.get("cooldown", 8.0))
	# Tireless creatures use abilities without resting.
	if "Restless" in u.flags:
		u.impact_left = minf(u.impact_left, 0.2)
		u.action_left = minf(total, 0.45)
	casts[u.team] += 1
	_emit("cast", {"u": u.id, "t": u.action_target, "d": total, "clip": "uinstant" if u.cast_frames > 0 else "uattack", "a": String(u.ability.kind)})

func _continue_action(u: Fighter) -> void:
	if u.stunned > 0.0:
		# A stun interrupts the gesture before its blow lands.
		if u.impact_left > 0.0:
			u.action = ""
			u.impact_left = -1.0
			_emit("interrupt", {"u": u.id})
			return
	u.action_left -= TICK
	if u.impact_left > 0.0:
		u.impact_left -= TICK
		if u.impact_left <= 0.0:
			var target := unit(u.action_target)
			# A creature that changed sides (Ring of Command) during the
			# gesture is an ally now: the blow does not land on it, and an
			# ability picks another target.
			if target != null and target.team == u.team: target = null
			if u.action == "attack":
				if target != null and not target.dead and _far(u, target) <= _contact(u, target) + 1.2: _strike(u, target)
			else:
				_ability(u, target)
	if u.action_left <= 0.0:
		u.action = ""
		u.impact_left = -1.0

func _attack_damage(u: Fighter, target: Fighter) -> float:
	var raw := u.damage * (1.0 - u.weakened) * (1.0 + u.bless_attack)
	raw *= 1.0 + 0.05 * u.growth
	if not u.struck.has(target.id) and u.first_hit_bonus > 0.0: raw *= 1.0 + u.first_hit_bonus
	if "TeamAttack" in u.flags:
		var partners := units.filter(func(o: Fighter) -> bool: return o != u and not o.dead and o.team == u.team and o.target == target.id).size()
		raw *= 1.0 + 0.15 * mini(2, partners)
	if target.building: raw *= u.siege
	return raw

func _strike(u: Fighter, target: Fighter) -> void:
	# The first blow not yet answered is the one a wall answers.
	if target.wall and not target.ranged and target.provoked < 0 and _far(u, target) <= _contact(target, u) + 1.2: target.provoked = u.id
	if target.evasion > 0.0 and "Fly" not in u.flags and rng.randf() < target.evasion:
		u.struck[target.id] = true
		_emit("hit", {"u": target.id, "s": u.id, "v": 0, "miss": true, "ranged": u.ranged})
		return
	var raw := _attack_damage(u, target)
	u.struck[target.id] = true
	u.hits_dealt += 1
	var before := target.hp
	var life := target.life
	var dealt := _harm(target, maxf(raw * 0.2, raw - target.defense), u.id, "attack", u.ranged)
	if "Lifetap" in u.flags and dealt > 0.0: _heal(u, dealt * 0.25)
	if u.gear.has("lifesteal") and dealt > 0.0:
		_heal(u, dealt * float(u.gear.lifesteal))
		_item_used(u)
	var a := u.ability
	var kind := String(a.get("kind", ""))
	if _same_life(target, life) and not _magic_screen(target):
		if u.gear.get("dispel_hit", false): _item_used(u)
		if "Disenchant" in u.flags or u.gear.get("dispel_hit", false): _dispel(target)
		match kind:
			"poison": _poison(target, raw * float(a.share), float(a.seconds), u.id)
			"venom":
				_poison(target, raw * float(a.share), float(a.seconds), u.id)
				if target.venoms.is_empty(): target.venoms.append({"left": float(a.seconds), "threshold": float(a.threshold), "source": u.id})
			"weaken":
				target.weakened = maxf(target.weakened, float(a.attack))
				target.weakened_left = float(a.seconds)
			"burn": target.burn_left = maxf(target.burn_left, float(a.seconds))
			"silence_hit": target.silenced = maxf(target.silenced, float(a.seconds))
		# A creature's own poison replaces its Poisonous flag.
		if "Destroy" in u.flags and kind not in ["poison", "venom"]:
			_poison(target, raw * POISONOUS_SHARE, 3.0, u.id)
		if u.gear.has("poison"):
			_poison(target, raw * float(u.gear.poison), 3.0, u.id)
			_item_used(u)
		if u.gear.has("venom") and target.venoms.is_empty():
			target.venoms.append({"left": 4.0, "threshold": float(u.gear.venom), "source": u.id})
			_item_used(u)
		if u.gear.has("paralyze") and rng.randf() < float(u.gear.paralyze):
			_stun(target, float(u.gear.paralyze_seconds))
			_item_used(u)
	if kind == "grow": u.growth = mini(int(a.limit), u.growth + 1)
	# Thorns: melee hits on a spiked carrier.
	if not u.ranged and target.gear.has("thorns") and not u.dead:
		_item_used(target)
		_harm(u, float(target.gear.thorns), target.id, "thorns")
	if u.gear.has("storm") and u.hits_dealt % int(u.gear.storm_every) == 0:
		var other := _nearest_enemy(target, 4.0, u.team, target)
		if other != null and not _magic_screen(other):
			_emit("ability", {"u": u.id, "t": [other.id], "a": "storm"})
			_item_used(u)
			_harm(other, float(u.gear.storm), u.id, "storm")
	# Trample: a killing blow carries on into the next enemy.
	if target.life != life and "Trample" in u.flags:
		var excess := maxf(0.0, raw - before) + raw * 0.25
		var next := _nearest_enemy(target, 2.6, u.team, target)
		if next != null and excess > 0.0: _harm(next, maxf(excess * 0.2, excess - next.defense), u.id, "trample")

## The creature is still alive in the life it had when an effect began.
func _same_life(u: Fighter, life: int) -> bool:
	return not u.dead and u.life == life

func _nearest_enemy(around: Fighter, radius: float, team: int, exclude: Fighter) -> Fighter:
	var best: Fighter = null
	var best_distance := radius
	for o: Fighter in units:
		if o.dead or o.team == team or o == exclude: continue
		var distance := _far(o, around)
		if distance <= best_distance:
			best_distance = distance
			best = o
	return best

func _ether_protected(target: Fighter) -> bool:
	return "NoTarget" in target.flags

func _magic_screen(target: Fighter) -> bool:
	return "NoAffect" in target.flags

func _poison(target: Fighter, total: float, seconds: float, source: int) -> void:
	if total <= 0.0 or seconds <= 0.0: return
	target.poisons.append({"dps": total / seconds, "left": seconds, "source": source})

func _stun(target: Fighter, seconds: float) -> void:
	if target.dead: return
	target.stunned = maxf(target.stunned, seconds)
	_emit("stun", {"u": target.id, "d": seconds})

func _dispel(target: Fighter) -> void:
	if target.shield <= 0.0 and target.haste <= 0.0 and target.bless_attack <= 0.0: return
	target.shield = 0.0
	target.haste = 0.0
	target.haste_left = 0.0
	target.bless_attack = 0.0
	target.bless_left = 0.0
	_emit("dispel", {"u": target.id})

func _heal(u: Fighter, amount: float) -> void:
	if u.dead or amount <= 0.0 or u.burn_left > 0.0: return
	var before := u.hp
	u.hp = minf(u.max_hp, u.hp + amount)
	if u.hp - before >= 1.0: _emit("heal", {"u": u.id, "v": roundi(u.hp - before)})

## Applies damage after shields; returns the health actually lost.
func _harm(target: Fighter, amount: float, source: int, kind: String, ranged := false) -> float:
	if target.dead or amount <= 0.0: return 0.0
	var life := target.life
	var dealer := unit(source)
	if kind in ["ability", "storm", "rod"] and "Outerplanar" in target.flags: amount *= 0.75
	if kind in ["ability", "storm", "rod"] and target.gear.has("spell_guard"):
		amount *= 1.0 - float(target.gear.spell_guard)
		_item_used(target)
	if kind in ["ability", "storm", "rod"] and target.gear.has("reflect") and dealer != null and dealer.team != target.team:
		_item_used(target)
		_harm(dealer, amount * float(target.gear.reflect), target.id, "thorns")
		# The reflected blow can set off more (a dying Walking Horror's
		# aura); if that already ended this life, this hit has nothing left.
		if target.dead or target.life != life: return 0.0
	var absorbed := minf(target.shield, amount)
	target.shield -= absorbed
	amount -= absorbed
	var lost := minf(target.hp, amount)
	if kind != "poison": target.last_hurt = time
	target.hp -= amount
	if dealer != null and dealer.team != target.team:
		dealer.dealt += lost + absorbed
		if lost + absorbed > 0.0: quiet = 0.0
	if kind != "poison" or target.hp <= 0.0:
		_emit("hit", {"u": target.id, "s": source, "v": roundi(lost + absorbed), "kind": kind, "ranged": ranged})
	if target.hp <= 0.0:
		_die(target, source)
	else:
		_after_wound(target)
	return lost

func _after_wound(target: Fighter) -> void:
	if target.gear.has("ward") and not target.ward_used and target.hp < target.max_hp * 0.4:
		target.ward_used = true
		_emit("ability", {"u": target.id, "t": [target.id], "a": "ward"})
		_item_used(target)
		_heal(target, target.max_hp * float(target.gear.ward))
	if target.gear.has("dust") and not target.dust_used and target.hp < target.max_hp * 0.5:
		target.dust_used = true
		var hit: Array[int] = []
		for o: Fighter in units:
			if o.dead or o.team == target.team or _magic_screen(o) or _far(o, target) > float(target.gear.dust_radius): continue
			o.dusted = float(target.gear.dust)
			hit.append(o.id)
		_emit("ability", {"u": target.id, "t": hit, "a": "dust"})
		_item_used(target)
	# Ring of Command: one wounded enemy changes sides.
	for holder: Fighter in units:
		if holder.dead or holder.team == target.team or not holder.gear.has("command") or commanded[holder.team]: continue
		if target.tier >= 5 or target.hp > target.max_hp * float(holder.gear.command) or _ether_protected(target): continue
		commanded[holder.team] = true
		target.team = holder.team
		target.target = -1
		target.action = ""
		target.facing += PI
		_emit("team", {"u": target.id, "team": target.team, "s": holder.id})
		_item_used(holder)
		break

## Once per life: a creature already dead is not killed again.
func _die(target: Fighter, source: int) -> void:
	if target.dead: return
	target.dead = true
	target.life += 1
	target.hp = 0.0
	target.action = ""
	target.moving = false
	target.poisons.clear()
	target.venoms.clear()
	target.death_time = time
	deaths += 1
	_death_marks[target.id] = deaths
	_emit("death", {"u": target.id, "s": source})
	for o: Fighter in units:
		if o.dead: continue
		if String(o.ability.get("kind", "")) == "corpse_eater" and _far(o, target) <= float(o.ability.radius):
			_heal(o, o.max_hp * float(o.ability.heal))
		if o.target == target.id: o.target = -1
	if String(target.ability.get("kind", "")) == "death_aura": _death_aura(target)
	if String(target.ability.get("kind", "")) == "spores": _spores(target)
	if target.gear.has("knight") and not target.echo:
		var knight := _add({"code": KNIGHT, "tier": 3, "rank": mini(target.rank, 1), "point": [target.x, target.y], "lane": target.lane, "step": target.step, "family": -1}, target.team, true)
		knight.max_hp = ceilf(target.max_hp * float(target.gear.knight))
		knight.hp = knight.max_hp
		knight.facing = target.facing
		_emit("spawn", {"u": knight.id})
		_item_used(target)
	elif target.gear.has("revive") and not target.revived:
		target.revived = true
		_restore(target, float(target.gear.revive))
		_item_used(target)
	# Hoppers rise again after enough creatures have fallen.
	for o: Fighter in units:
		if not o.dead or o.rise_used or String(o.ability.get("kind", "")) != "rise" or o == target: continue
		if deaths - int(_death_marks.get(o.id, deaths)) >= int(o.ability.deaths):
			o.rise_used = true
			_restore(o, float(o.ability.health))

func _restore(u: Fighter, share: float) -> void:
	u.dead = false
	u.life += 1
	u.hp = maxf(1.0, ceilf(u.max_hp * share))
	u.action = ""
	u.target = -1
	u.provoked = -1
	u.stunned = 0.0
	u.poisons.clear()
	u.venoms.clear()
	u.revived = true
	_emit("revive", {"u": u.id})

func _death_aura(u: Fighter) -> void:
	var amount := u.ability_power * float(u.ability.scale)
	var hit: Array[int] = []
	for o: Fighter in units:
		if o.dead or o == u or _magic_screen(o) or (span != INF and _far(o, u) > span): continue
		hit.append(o.id)
	_emit("ability", {"u": u.id, "t": hit, "a": "death_aura"})
	for id: int in hit:
		var o := unit(id)
		if o != null and not o.dead: _harm(o, amount, u.id, "ability")

## A dying fingus bursts over the nearest enemy.
func _spores(u: Fighter) -> void:
	var enemy := _nearest_enemy(u, u.reach, u.team, u)
	if enemy == null or _ether_protected(enemy): return
	_emit("ability", {"u": u.id, "t": [enemy.id], "a": "spores"})
	_harm(enemy, u.ability_power * float(u.ability.scale), u.id, "ability")

func _rod(u: Fighter, target: Fighter) -> void:
	if _ether_protected(target): return
	u.rod_left = float(u.gear.rod_every)
	var hit: Array[int] = [target.id]
	if u.gear.has("rod_splash"):
		for o: Fighter in units:
			if not o.dead and o.team != u.team and o != target and not _magic_screen(o) and (span == INF or _far(o, u) <= span): hit.append(o.id)
	_emit("ability", {"u": u.id, "t": hit, "a": "rod", "item": u.item})
	_item_used(u)
	_harm(target, float(u.gear.rod), u.id, "rod")
	for i in range(1, hit.size()):
		var o := unit(hit[i])
		if o != null and not o.dead: _harm(o, float(u.gear.rod_splash), u.id, "rod")

func _nova_match(o: Fighter, filter: String) -> bool:
	match filter:
		"flying": return "Fly" in o.flags
		"ground": return "Fly" not in o.flags
	return true

func _is_targeted_ability(a: Dictionary) -> bool:
	return a.kind in ["bolt", "execute", "silence", "drain", "dispel"] or (a.kind == "stun" and a.mode == "target")

func _ability_target(u: Fighter) -> Fighter:
	var a := u.ability
	var targeted := _is_targeted_ability(a)
	var enemies := _enemies(u).filter(func(o: Fighter) -> bool: return not (_ether_protected(o) if targeted else _magic_screen(o)))
	if enemies.is_empty(): return null
	var current := unit(u.target)
	match String(a.kind):
		"execute":
			var best: Fighter = null
			var pick := String(a.get("pick", "weakest"))
			for o: Fighter in enemies:
				if best == null: best = o
				elif pick == "weakest_attack" and o.damage < best.damage: best = o
				elif pick == "weakest" and o.hp / o.max_hp < best.hp / best.max_hp: best = o
			return best
		"bolt":
			match String(a.get("target", "")):
				"farthest":
					var best: Fighter = null
					for o: Fighter in enemies:
						if best == null or _far(o, u) > _far(best, u): best = o
					return best
				"toughest":
					var best: Fighter = null
					for o: Fighter in enemies:
						if best == null or o.hp > best.hp: best = o
					return best
				"attacker":
					for o: Fighter in enemies:
						if o.action == "attack" and o.action_target >= 0 and unit(o.action_target) != null and unit(o.action_target).team == u.team: return o
		"stun":
			if String(a.mode) == "frontline":
				for o: Fighter in enemies:
					if not o.ranged and o.action == "attack": return o
				return null
	if current in enemies: return current
	var nearest: Fighter = null
	for o: Fighter in enemies:
		if nearest == null or _far(o, u) < _far(nearest, u): nearest = o
	return nearest

func _ability(u: Fighter, target: Fighter) -> void:
	if u.dead: return
	var a := u.ability
	if _is_targeted_ability(a) and (target == null or target.dead or target.team == u.team or _ether_protected(target)):
		target = _ability_target(u)
		if target == null: return
	var power := u.ability_power * float(a.get("scale", 1.0))
	match String(a.kind):
		"bolt":
			_emit("ability", {"u": u.id, "t": [target.id], "a": "bolt"})
			_harm(target, power, u.id, "ability")
		"nova":
			var hit: Array[int] = []
			for o: Fighter in _enemies(u):
				if _nova_match(o, String(a.filter)) and not _magic_screen(o): hit.append(o.id)
			var amount := power
			if hit.is_empty() and a.has("fallback"):
				for o: Fighter in _enemies(u):
					if not _magic_screen(o): hit.append(o.id)
				amount = u.ability_power * float(a.fallback)
			_emit("ability", {"u": u.id, "t": hit, "a": "nova"})
			for id: int in hit:
				var o := unit(id)
				if o != null and not o.dead: _harm(o, amount, u.id, "ability")
		"execute":
			var threshold := float(a.threshold)
			_emit("ability", {"u": u.id, "t": [target.id], "a": "execute"})
			if target.tier < 5 and target.hp <= target.max_hp * threshold: _harm(target, target.hp + target.shield + 1.0, u.id, "destroy")
			else: _harm(target, power, u.id, "ability")
		"stun":
			var hit: Array[Fighter] = []
			match String(a.mode):
				"frontline":
					for o: Fighter in _enemies(u):
						if not o.ranged and not _magic_screen(o) and unit(o.target) != null and unit(o.target).team == u.team and _far(o, unit(o.target)) < 4.0: hit.append(o)
				"near_target":
					if target == null or target.dead: target = _ability_target(u)
					if target == null: return
					for o: Fighter in _enemies(u):
						if not _magic_screen(o) and _far(o, target) <= float(a.radius): hit.append(o)
				_:
					hit.append(target)
			var ids: Array[int] = []
			for o: Fighter in hit: ids.append(o.id)
			_emit("ability", {"u": u.id, "t": ids, "a": "stun"})
			for o: Fighter in hit:
				_stun(o, float(a.seconds))
				_harm(o, power, u.id, "ability")
		"silence":
			_emit("ability", {"u": u.id, "t": [target.id], "a": "silence"})
			target.silenced = maxf(target.silenced, float(a.seconds))
			target.cooldown = maxf(target.cooldown, 1.0)
			_harm(target, power, u.id, "ability")
		"rally":
			var ids: Array[int] = []
			for o: Fighter in units:
				if not _receives_support(o, u, String(a.scope)) or (span != INF and _far(o, u) > span): continue
				o.haste = maxf(o.haste, float(a.haste))
				o.haste_left = float(a.seconds)
				ids.append(o.id)
			_emit("ability", {"u": u.id, "t": ids, "a": "rally"})
		"drain":
			_emit("ability", {"u": u.id, "t": [target.id], "a": "drain"})
			var lost := _harm(target, power, u.id, "ability")
			_heal(u, lost)
		"dispel":
			_emit("ability", {"u": u.id, "t": [target.id], "a": "dispel"})
			_dispel(target)
			_harm(target, power, u.id, "ability")
		"revive":
			var fallen := _revive_candidate(u)
			if fallen == null: return
			_emit("ability", {"u": u.id, "t": [fallen.id], "a": "revive"})
			_restore(fallen, float(a.health))

func _revive_candidate(u: Fighter) -> Fighter:
	var a := u.ability
	var best: Fighter = null
	for o: Fighter in units:
		if not o.dead or o.team != u.team or o.revived or o.echo or o == u or (span != INF and _far(o, u) > span): continue
		if time - o.death_time < 1.0: continue
		if o.tier > int(a.max_tier): continue
		if best == null or o.tier * 3 + o.rank > best.tier * 3 + best.rank: best = o
	return best

func _check_end() -> void:
	var home := _alive(0).size()
	var visitor := _alive(1).size()
	if home == 0 or visitor == 0 or time >= TIME_LIMIT or quiet >= QUIET_LIMIT: _finish()

func _finish() -> void:
	finished = true
	var home := _alive(0).size()
	var visitor := _alive(1).size()
	if home > 0 and visitor == 0: winner = 0
	elif visitor > 0 and home == 0: winner = 1
	else: winner = -1
	_emit("end", {"winner": winner})

## Player damage of the surviving recruits of `team` (summons/creeps: 0).
func survivor_damage(team: int) -> int:
	var total := 0
	for u: Fighter in _alive(team):
		if u.echo: continue
		if u.creep: total += 1 + (u.tier + 2 * clampi(u.rank, 0, 2)) / 3
		elif u.family >= 0: total += ELAutochessRules.survivor_damage(u.family, u.rank)
	return total

## Damage dealt by each recruit uid of `team` (the damage panel).
func damage_by_uid(team: int) -> Dictionary:
	var result := {}
	for u: Fighter in units:
		if u.team != team and not (u.echo and u.team == team): continue
		if u.uid > 0: result[u.uid] = int(result.get(u.uid, 0)) + roundi(u.dealt)
	return result

## A compact state for scouting/online replicas.
func snapshot() -> Dictionary:
	var rows: Array = []
	for u: Fighter in units:
		rows.append([u.id, u.team, u.code, u.rank, snappedf(u.x, 0.01), snappedf(u.y, 0.01), snappedf(u.facing, 0.01),
			roundi(u.hp), roundi(u.max_hp), u.action, 1 if u.dead else 0, 1 if u.moving else 0, roundi(u.shield), u.uid, u.family, u.item])
	return {"time": snappedf(time, 0.01), "units": rows, "finished": finished, "winner": winner}

## The same fight in C (native/el_battle.c) where its library is there, which
## is not the case in a browser. It keeps the creatures once they are handed
## over: after each run this side learns where they stand and what happened.
## Checks that step through a fight with _tick, or look into a creature, set
## `native` to false.
var native := true
var _handle := 0

const LIBRARY := &"ELNativeBattle"
const KINDS := ["", "bolt", "nova", "execute", "stun", "silence", "rally", "drain", "dispel", "revive", "aura", "poison", "venom",
	"weaken", "burn", "grow", "silence_hit", "corpse_eater", "rise", "death_aura", "spores", "parasite", "fatalist"]
const FLAG_BITS := {"Fly": 1, "Berserk": 2, "Elusive": 4, "UB": 4, "TeamAttack": 8, "Lifetap": 16, "Disenchant": 32, "Destroy": 64, "Trample": 128, "Restless": 256, "FS": 512, "NoTarget": 1024, "NoAffect": 2048, "Outerplanar": 4096}
const HARMS := ["attack", "ability", "storm", "rod", "poison", "destroy", "thorns", "trample"]
const DEEDS := ["venom", "storm", "ward", "dust", "death_aura", "spores", "rod", "bolt", "nova", "execute", "stun", "silence", "rally",
	"drain", "dispel", "revive", "blast"]
## Numbers the library returns of each creature, and before them all.
const RETURNED := 31
const REPORT_HEAD := 11 + 2 * SIDES
## The step of Godot's random numbers, which it keeps to itself.
const RANDOM_STEP := 2885390081777926815

static func has_library() -> bool:
	return ClassDB.class_exists(LIBRARY)

func _notification(what: int) -> void:
	# No method of its own can be called any more.
	if what == NOTIFICATION_PREDELETE and _handle != 0: ClassDB.class_call_static(LIBRARY, &"end", _handle)

func _close_native() -> void:
	if _handle != 0: ClassDB.class_call_static(LIBRARY, &"end", _handle)
	_handle = 0

func _start_native() -> bool:
	if _handle != 0: return true
	# A fight already begun on this side stays here.
	if not has_library() or _ticks > 0 or units.any(func(u: Fighter) -> bool: return u.action != "" or not u.poisons.is_empty() or not u.venoms.is_empty()):
		native = false
		return false
	var head := PackedFloat64Array([time, quiet, rng.state & 0xffffffff, (rng.state >> 32) & 0xffffffff, RANDOM_STEP & 0xffffffff, RANDOM_STEP >> 32,
		deaths, _next_id, _ticks, bounds.position.x, bounds.position.y, bounds.end.x, bounds.end.y, bounds.size.x, bounds.size.y, sight, span,
		float(endless), route_limit, QUIET_LIMIT, TIME_LIMIT, ELAutochessRules.RANGED_REACH])
	for team in SIDES: head.append(float(commanded[team]))
	for team in SIDES: head.append(casts[team])
	head.append(lanes.size())
	for points: Array in lanes:
		head.append(points.size())
		for point: Array in points: head.append_array([float(point[0]), float(point[1])])
	# A fallen carrier of the Rod of Knights leaves a knight: one for a
	# one-star carrier, one for the rest.
	for star in 2:
		var next_id := _next_id
		head.append_array(_row(_make({"code": KNIGHT, "tier": 3, "rank": star, "point": [0.0, 0.0], "family": -1}, 0, true)))
		_next_id = next_id
	_handle = ClassDB.class_call_static(LIBRARY, &"begin", head)
	if _handle == 0:
		native = false
		return false
	_hand_over(units)
	return true

func _hand_over(group: Array[Fighter]) -> void:
	var rows := PackedFloat64Array()
	for u: Fighter in group:
		rows.append(0.0)
		rows.append_array(_row(u))
	ClassDB.class_call_static(LIBRARY, &"put", _handle, rows)

func _row(f: Fighter) -> PackedFloat64Array:
	var a := f.ability
	var g := f.gear
	var kind := String(a.get("kind", ""))
	var bits := 0
	for flag: String in f.flags: bits |= int(FLAG_BITS.get(flag, 0))
	return PackedFloat64Array([
		f.id, f.team, f.tier, f.rank, bits, 0.0 if f.item.is_empty() else 1.0, float(f.echo), float(f.ranged), float(f.wall), float(f.flies),
		float(f.building), KINDS.find(kind), float(a.has("fallback")), maxi(0, ["all", "flying", "ground"].find(String(a.get("filter", "")))),
		maxi(0, ["", "farthest", "toughest", "attacker"].find(String(a.get("target", "")))),
		maxi(0, ["weakest", "weakest_attack"].find(String(a.get("pick", "weakest")))),
		maxi(0, ["target", "frontline", "near_target"].find(String(a.get("mode", "")))),
		maxi(0, ["", "melee", "ranged", "flying", "all"].find(String(a.get("scope", "")))), float(a.get("deaths", 0)), float(a.get("limit", 0)),
		float(a.get("max_tier", 0)), f.attack_frames, f.attack_impact, f.cast_frames, f.cast_impact, f.lane, f.step, f.focus,
		float(g.get("dispel_hit", 0.0)), float(g.get("storm_every", 0.0)), f.x, f.y, f.facing, f.radius, f.hp, f.max_hp, f.damage, f.defense, f.interval,
		f.speed, f.reach, f.siege, f.ability_power, f.cooldown, f.recharge, f.regen, f.rest_regen, f.evasion, f.first_hit_bonus, f.shield, f.bless_left,
		f.bless_attack, f.rod_left, float(a.get("scale", 1.0)), float(a.get("cooldown", 8.0)), float(a.get("seconds", 0.0)), float(a.get("radius", 0.0)),
		float(a.get("threshold", 0.0)), float(a.get("share", 0.0)), float(a.get("attack", 0.0)), float(a.get("haste", 0.0)), float(a.get("health", 0.0)),
		float(a.get("heal", 0.0)), float(a.get("fallback", 0.0)), float(g.get("lifesteal", 0.0)), float(g.get("poison", 0.0)), float(g.get("venom", 0.0)),
		float(g.get("paralyze", 0.0)), float(g.get("paralyze_seconds", 0.0)), float(g.get("thorns", 0.0)), float(g.get("storm", 0.0)),
		float(g.get("reflect", 0.0)), float(g.get("spell_guard", 0.0)), float(g.get("ward", 0.0)), float(g.get("dust", 0.0)),
		float(g.get("dust_radius", 0.0)), float(g.get("command", 0.0)), float(g.get("knight", 0.0)), float(g.get("revive", 0.0)), float(g.get("rod", 0.0)),
		float(g.get("rod_every", 0.0)), float(g.get("rod_splash", 0.0)), float(g.get("aura_regen", 0.0)), float(g.get("aura_radius", 0.0)),
		float(f.dead), f.life, float(f.revived), float(f.ward_used), float(f.dust_used), float(f.rise_used), int(_death_marks.get(f.id, -1)),
		f.last_hurt, f.death_time, f.dealt, float(_item_marks.get(f.id, -9.0)), f.dusted, f.stunned])

## Tells the fight what somebody outside it has changed of a creature: its
## side, health, blows, tower's target or lane.
func change(f: Fighter) -> void:
	if _handle == 0: return
	ClassDB.class_call_static(LIBRARY, &"put", _handle, PackedFloat64Array([1.0, f.id,
		f.team, f.hp, f.max_hp, f.damage, f.defense, f.interval, f.reach, f.speed, f.shield, f.regen, f.focus, f.lane, f.step, f.haste, f.haste_left,
		f.ability_power]))

func _step_native(ticks: int) -> void:
	var v: PackedFloat64Array = ClassDB.class_call_static(LIBRARY, &"run", _handle, ticks)
	time = v[0]
	quiet = v[1]
	finished = v[2] != 0.0
	winner = int(v[3])
	deaths = int(v[4])
	_ticks = int(v[6])
	rng.state = int(v[7]) | (int(v[8]) << 32)
	var count := int(v[9])
	for team in SIDES:
		commanded[team] = v[11 + team] != 0.0
		casts[team] = int(v[11 + SIDES + team])
	units.clear()
	var at := REPORT_HEAD
	for i in count:
		var id := int(v[at])
		var u: Fighter = _index.get(id)
		if u == null:
			_next_id = id
			u = _make({"code": KNIGHT, "tier": 3, "rank": int(v[at + 23]), "point": [0.0, 0.0], "family": -1}, int(v[at + 1]), true)
			_index[id] = u
		u.team = int(v[at + 1])
		u.x = v[at + 2]
		u.y = v[at + 3]
		u.facing = v[at + 4]
		u.hp = v[at + 5]
		u.max_hp = v[at + 6]
		u.shield = v[at + 7]
		u.action = ["", "attack", "cast"][int(v[at + 8])]
		u.moving = v[at + 9] != 0.0
		u.dead = v[at + 10] != 0.0
		u.dealt = v[at + 11]
		u.target = int(v[at + 12])
		u.action_target = int(v[at + 13])
		u.cooldown = v[at + 14]
		u.stunned = v[at + 15]
		u.death_time = v[at + 16]
		u.revived = v[at + 17] != 0.0
		u.life = int(v[at + 18])
		u.haste = v[at + 19]
		u.haste_left = v[at + 20]
		u.lane = int(v[at + 21])
		u.step = int(v[at + 22])
		u.damage = v[at + 24]
		u.defense = v[at + 25]
		u.interval = v[at + 26]
		u.speed = v[at + 27]
		u.regen = v[at + 28]
		u.ability_power = v[at + 29]
		u.last_hurt = v[at + 30]
		units.append(u)
		at += RETURNED
	_next_id = int(v[5])
	if endless and _index.size() > count:
		_index.clear()
		for u: Fighter in units: _index[u.id] = u
	for i in int(v[10]): at = _hear(v, at)

## One event of the library's report; returns where the next begins.
func _hear(v: PackedFloat64Array, at: int) -> int:
	var e := {"time": v[at + 1]}
	var kind := int(v[at])
	at += 2
	e["u"] = int(v[at])
	match kind:
		0:
			e.merge({"k": "attack", "t": int(v[at + 1]), "d": v[at + 2], "s": v[at + 3]})
			at += 4
		1:
			e.merge({"k": "cast", "t": int(v[at + 1]), "d": v[at + 2], "clip": "uinstant" if v[at + 3] != 0.0 else "uattack", "a": _ability_kind(e.u)})
			at += 4
		2:
			e.merge({"k": "hit", "s": int(v[at + 1]), "v": int(v[at + 2]), "kind": HARMS[int(v[at + 3])], "ranged": v[at + 4] != 0.0})
			at += 5
		3:
			e.merge({"k": "hit", "s": int(v[at + 1]), "v": 0, "miss": true, "ranged": v[at + 2] != 0.0})
			at += 3
		4:
			var hit: Array[int] = []
			var deed: String = DEEDS[int(v[at])]
			e.u = int(v[at + 1])
			for i in int(v[at + 2]): hit.append(int(v[at + 3 + i]))
			e.merge({"k": "ability", "t": hit, "a": deed})
			if deed == "rod": e["item"] = _item_of(e.u)
			at += 3 + hit.size()
		5:
			e.merge({"k": "death", "s": int(v[at + 1])})
			at += 2
		6:
			e["k"] = "spawn"
			at += 1
		7:
			e["k"] = "revive"
			at += 1
		8:
			e.merge({"k": "team", "team": int(v[at + 1]), "s": int(v[at + 2])})
			at += 3
		9:
			e.merge({"k": "heal", "v": int(v[at + 1])})
			at += 2
		10:
			e.merge({"k": "stun", "d": v[at + 1]})
			at += 2
		11:
			e["k"] = "dispel"
			at += 1
		12:
			e["k"] = "interrupt"
			at += 1
		13:
			e.merge({"k": "item", "g": _item_of(e.u)})
			at += 1
		14:
			e = {"k": "end", "time": e.time, "winner": int(v[at])}
			at += 1
	events.append(e)
	return at

func _ability_kind(id: int) -> String:
	var u := unit(id)
	return String(u.ability.get("kind", "")) if u != null else ""

func _item_of(id: int) -> String:
	var u := unit(id)
	return u.item if u != null else ""
