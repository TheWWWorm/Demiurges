class_name ELAllodsParticles
extends Node3D
## Plays Evil Islands spells in the host's duel. One node under the battle's
## ELCombatEffects owns every emitter, bolt and mesh, so nothing hangs on a
## figure that may go first. It steps the emitters once per 55 ms game tick
## and lets the shader blend the two ticks.
##
## A cast is a Run: a few timed cues and what they started. Space ends the
## runs (finish). Looks an attached enchantment keeps (sync) are held apart
## and stay.

const Emitter := preload("res://src/allods/emitter.gd")
const Bolt := preload("res://src/allods/lightning.gd")
const TICK := 0.055
## Screen quad per unit of particle size, from the game's own projection.
const SIZE_K := 1.1099162
const FLOATS := 20
const MOST_TICKS := 8
## Magic passes the bloom threshold. Fog, smoke and the ball of fire do not.
const DULL := [0x2000, 0x2007, 0x2013]
## The solid white and yellow hearts of EI's flames would clip to a flat disc
## under the host's bloom. This keeps their colour.
const HEAT := Color(1.0, 0.84, 0.56)
const HOT := [0x2003, 0x2010]
## Persistent looks spread many small sprites over the whole battle.
const LASTING_MOST := 300
## The part of a rig its spells leave, with the side of the part's box.
const MUZZLES := {
	"unmodg": ["hd", Vector3(0, -0.25, 1)], "unmoto": ["jaw-bone", Vector3(0, -1, 1)],
	"unanwiba": ["chelust", Vector3(0, -1, 1)], "unmobe0": ["bd", Vector3(0, -1, 0.25)],
	"unmobe1": ["bd", Vector3(0, -1, 0.25)], "unmosh": ["hd", Vector3(0, -1, 0)],
	"unmoun": ["hd", Vector3(0, -1, 1)], "unmoba1": ["diamond00", Vector3.ZERO],
	"unmori": ["rh3.staff00", Vector3(0, -1, 0)], "unmosu": ["rh3", Vector3.ZERO],
	"unmocu": ["rh4", Vector3(-1, 0, 0)], "unmowi": ["bd01", Vector3.ZERO],
	"unanwide": ["hd", Vector3(0, 0, 1)], "unmoli": ["rh3.trident", Vector3(0, 0, 1)],
	"unmogo": ["rh3.pike00", Vector3(0, -1, 0)], "unmomi": ["lh3", Vector3.ZERO], "unmodr": ["rh3.tube00", Vector3(0, 1, 0)],
}
const HUES := {
	"fire": Vector3(1.0, 0.5, 0.2), "storm": Vector3(0.35, 0.65, 1.0), "acid": Vector3(0.35, 1.0, 0.48),
	"star": Vector3(0.48, 0.40, 1.0), "gold": Vector3(1.0, 0.75, 0.4), "rose": Vector3(0.85, 0.40, 0.75),
	"violet": Vector3(0.65, 0.40, 1.0), "pale": Vector3(0.7, 0.75, 1.0), "red": Vector3(1.0, 0.25, 0.2),
}

## A figure an effect stands on. Sizes in EI metres.
class Bearer extends RefCounted:
	var model: Node3D
	var height := 1.8
	var radius := 1.0
	var mouth := false   # bone 0 is where its spells leave
	var lift := 0.0      # its lowest part over the ground: it flies or leaps
	# How high its trunk is over its lowest part, on average.
	var stance := 0.0
	var seen := -100     # the frame `lift` and `height` are of

	func alive() -> bool:
		return is_instance_valid(model) and model.is_inside_tree()

class Item extends RefCounted:
	var emitter: ELAllodsEmitter
	var bolt: ELAllodsBolt
	var node: GeometryInstance3D
	var ticks := -1        # left before it stops emitting, -1 without end
	var hue := Vector3.ZERO
	var strength := 0.0
	var ends: Array = []   # a bolt's two places: Bearer or Vector3
	var path := {}         # a thrown emitter: from, to, start, length
	var age := 0
	var room := 0
	var centre := Vector3.ZERO
	var lasting := false
	var held := false      # the particles go where the figure goes
	var thick := 1.0       # drawn size over EI's, for its smallest stars

class Run extends RefCounted:
	var name := ""
	var elapsed := 0.0
	var hit := 0.0
	var cues: Array[Dictionary] = []
	var items: Array[Item] = []
	var opening: AudioStreamPlayer
	var loop: AudioStreamPlayer
	## A spell over many figures draws each of them with fewer particles.
	var share := 1.0
	var first := ""
	var flight := ""
	var ending := ""
	var landed := false
	var missiles: Array[Dictionary] = []   # {"node", "from", "to"}
	var left := Vector3.INF   # where a thrown spell leaves its caster (checks)

var effects: ELCombatEffects
var profile: ELAllodsProfile
## Metres of EI in units of the host.
var unit := 1.0
var runs: Array[Run] = []
## Looks of attached enchantments: key -> {"items", "model", "name"}.
var looks := {}
var fading: Array[Item] = []
var bearers := {}
## Effects started, newest last, and every sound asked for (checks).
var started: Array[String] = []
var landed_at: Array[Dictionary] = []
var chance := RandomNumberGenerator.new()
var _materials := {}
var _bolt_materials := {}
var _quad: QuadMesh
var _clock := 0.0
var _veils := {}
## Seconds until ELAllodsEffects.dress looks at the board again.
var dress_in := 0.0
static var _shaders := {}

func setup(owner_effects: ELCombatEffects, source: ELAllodsProfile) -> void:
	name = "IslandEffects"
	effects = owner_effects
	profile = source
	unit = source.field_scale
	# After the figures and the host's own effects have moved.
	process_priority = 2
	chance.randomize()
	_quad = QuadMesh.new()
	_quad.size = Vector2(2, 2)

# Places --------------------------------------------------------------------

static func to_ei(v: Vector3, scale_by: float) -> Vector3:
	return Vector3(v.x, -v.z, v.y) / scale_by

func ei(v: Vector3) -> Vector3:
	return to_ei(v, unit)

func world(v: Vector3) -> Vector3:
	return ELFigure.vector(v) * unit

func ground(x: float, y: float) -> float:
	if not is_instance_valid(effects) or not is_instance_valid(effects._arena): return 0.0
	return effects._arena.ground_height(x * unit, -y * unit) / unit

func rnd() -> int:
	return chance.randi()

func bearer(model: Node3D) -> Bearer:
	var id := model.get_instance_id()
	if not bearers.has(id) or not bearers[id].alive():
		bearers[id] = Bearer.new()
		bearers[id].model = model
	_lift(bearers[id])
	return bearers[id]

func carrier_valid(one: Bearer) -> bool:
	return one.alive()

func carrier_size(one: Bearer) -> Vector2:
	if one.alive(): _lift(one)
	return Vector2(one.height * 0.5, one.radius)

func carrier_height(one: Bearer) -> float:
	return one.height

func carrier_point(e: ELAllodsEmitter, one: Bearer) -> Vector3:
	if e.flags & Emitter.F_BONE: return spot(one, e.bone)
	return ei(one.model.global_position) + Vector3(0, 0, _lift(one))

## How high the lowest part of a figure is, in EI metres. What wraps a bat or a
## leaping toad must not stay on the ground under it. Its height is taken anew
## as well: a creature arrives crouched and stands up later.
func _lift(one: Bearer) -> float:
	if one.seen == Engine.get_process_frames() or not one.model is ELModel: return one.lift
	var model: ELModel = one.model
	var box := AABB()
	for part: String in model.parts:
		var node: MeshInstance3D = model.parts[part]
		if node.mesh == null or not node.visible or "." in part or part in ELModel.EFFECT_ANCHORS: continue
		var bounds := node.global_transform * model.posed_part_bounds(part)
		box = box.merge(bounds) if box.has_volume() else bounds
	if not box.has_volume(): return one.lift
	var low := maxf(box.position.y, model.global_position.y)
	var height := clampf(box.end.y - low, 0.8 * unit, 5.0 * unit) / unit
	# A raised arm must not make its aura jump.
	var fresh := one.seen < Engine.get_process_frames() - 30
	one.height = height if fresh else lerpf(one.height, height, 0.04)
	# Wings, tails and spears reach far past the body an effect wraps.
	one.radius = clampf(box.size.length() * 0.5 / unit, 0.5 * one.height, 0.68 * one.height)
	one.lift = (low - model.global_position.y) / unit
	# The trunk tells how far a figure rose. Its feet leave the ground at every
	# running step, and what wraps it must not hop with them.
	var trunk := _part(model, ["bd"], Vector3.ZERO)
	if trunk != Vector3.INF:
		var stance := (trunk.y - low) / unit
		one.stance = stance if fresh else lerpf(one.stance, stance, 0.04)
		one.lift = maxf(0.0, (trunk.y - model.global_position.y) / unit - one.stance)
	one.seen = Engine.get_process_frames()
	return one.lift

## Bone 0 is the hands or the mouth that casts, 1 the head, 2 just over it,
## 7 the body.
func spot(one: Bearer, bone: int) -> Vector3:
	if not one.alive(): return Vector3.ZERO
	match bone:
		0:
			if one.mouth: return ei(muzzle(one.model))
		1, 2:
			var head := _part(one.model, ["hd", "head"], Vector3.ZERO)
			var at := ei(head) if head != Vector3.INF else ei(one.model.global_position) + Vector3(0, 0, _lift(one) + one.height * 0.9)
			# Skulls differ: a mark set by the middle of one sinks into the next.
			if bone == 2: at.z = (_top(one.model) / unit if head != Vector3.INF else at.z) + 0.15
			return at
	var body := _part(one.model, ["bd", "body"], Vector3.ZERO)
	if body != Vector3.INF:
		# Bodies of beasts hang low or reach far. Stay over the feet, except
		# under a flyer, whose body is wherever its wings carry it.
		var place := ei(one.model.global_position)
		var at := ei(body)
		var share := 1.0 if at.z > place.z + 0.7 * one.height else 0.5
		return Vector3(lerpf(place.x, at.x, share), lerpf(place.y, at.y, share), maxf(at.z, place.z + 0.35 * one.height))
	# The Wisp is a swarm of stones without a body among them.
	if one.model is ELModel and profile.models.has((one.model as ELModel).template): return ei(ELCombatEffects.anchor(one.model, "soul"))
	return ei(one.model.global_position) + Vector3(0, 0, _lift(one) + one.height * 0.55)

func bone_point(one: Bearer, part: String) -> Vector3:
	if not one.alive(): return Vector3.ZERO
	var at := _part(one.model, [part], Vector3.ZERO)
	if at != Vector3.INF: return ei(at)
	# Other rigs name their feet differently: stand either side of the middle.
	var aside := one.model.global_basis.x.normalized() * (0.18 if part == "ll3" else -0.18) * one.radius * unit
	return ei(one.model.global_position + aside)

## The highest point of a figure's head, in the host's units.
func _top(model: ELModel) -> float:
	var part: String = "hd" if model.parts.has("hd") else "head"
	return (model.parts[part].global_transform * model.posed_part_bounds(part)).end.y

func _part(model: Node3D, names: Array, side: Vector3) -> Vector3:
	if not model is ELModel: return Vector3.INF
	for part: String in names:
		var node: MeshInstance3D = (model as ELModel).parts.get(part)
		if node == null or node.mesh == null: continue
		# A mesh that changes shape has one box for the whole clip.
		var box := (model as ELModel).posed_part_bounds(part)
		# The side is given on the rig's own axes, z up.
		var along := ELFigure.vector(side)
		return node.global_transform * (box.get_center() + along * box.size * 0.5)
	return Vector3.INF

## Where a figure's spell leaves it: the rig's own mouth, staff or hand. EI
## takes the right hand of every human and orc. Else the host's cast point.
func muzzle(model: Node3D) -> Vector3:
	if model is ELModel:
		var code: String = profile.models.get((model as ELModel).template.to_lower(), "")
		var rig := String(ELAllodsProfile.Looks.ACTORS.get(code, {}).get("model", ""))
		if MUZZLES.has(rig):
			var at := _part(model, [MUZZLES[rig][0]], MUZZLES[rig][1])
			if at != Vector3.INF: return at
		var hand := _part(model, ["rh3"], Vector3.ZERO)
		if hand != Vector3.INF: return hand
	return ELCombatEffects.anchor(model, "cast")

func body(model: Node3D) -> Vector3:
	return spot(bearer(model), 7)

# Casts ---------------------------------------------------------------------

## Starts one effect of ELAllodsEffects.FX. Returns whether it drew anything.
func launch(effect: String, spec: Dictionary, bindings: Dictionary, visible_now := true) -> int:
	started.append(effect)
	if started.size() > 80: started.pop_front()
	var run := Run.new()
	run.name = effect
	run.hit = float(spec.get("hit", 0)) / ELParticleFile.FPS
	run.ending = spec.get("land", "")
	run.first = spec.get("cast", "")
	run.flight = spec.get("fly", "")
	if spec.has("cast"):
		if ELAllodsEffects.has_sound(profile, spec.cast): run.opening = _sound(spec.cast)
		else: _stock_sound(ELAllodsEffects.stock(profile, effect))
	if spec.has("fly"): run.loop = _sound(spec.fly, true)
	runs.append(run)
	var from: Array = _figures(bindings, ["Start", "Source", "Caster"])
	var to: Array = _figures(bindings, ["Finish", "Target"])
	if to.is_empty(): to = from
	run.share = clampf(3.0 / maxf(to.size(), 1.0), 0.35, 1.0)
	if visible_now and not to.is_empty(): call("_play_" + String(spec.do), run, spec, from, to)
	if spec.get("veil", false): _at(run, run.hit, func() -> void:
		for model: Variant in to:
			if is_instance_valid(model): model.set_meta("ei_unseen", true))
	_at(run, run.hit, _land.bind(run))
	return maxi(1, to.size())

static func _figures(bindings: Dictionary, names: Array) -> Array:
	for key: String in names:
		if bindings.has(key): return (bindings[key] as Array).filter(func(m: Variant) -> bool: return is_instance_valid(m))
	return []

func _at(run: Run, seconds: float, action: Callable) -> void:
	run.cues.append({"at": seconds, "action": action})

## The moment the rules' results show. The particles of an impact start a
## tick earlier, because the picture runs one tick behind the simulation.
func _land(run: Run) -> void:
	run.landed = true
	landed_at.append({"name": run.name, "at": run.elapsed, "hit": run.hit})
	if landed_at.size() > 40: landed_at.pop_front()
	_hush(run)
	_drop_missiles(run)
	_sound(run.ending)

func _hush(run: Run) -> void:
	if _sounding(run.loop, run.flight): run.loop.stop()
	run.loop = null

## A voice still playing its own sound: the mixer may have given it another.
static func _sounding(voice: AudioStreamPlayer, entry: String) -> bool:
	return is_instance_valid(voice) and voice.playing and voice.get_meta("path", "") == ELAllodsEffects.sound_path(entry)

## A thrown spell with its trail, then the star or the explosion it ends in.
func _play_throw(run: Run, spec: Dictionary, from: Array, to: Array) -> void:
	var source := ei(muzzle(from[0])) if not from.is_empty() else body(to[0]) + Vector3(0, 0, 6)
	if not from.is_empty(): run.left = world(source)
	for target: Node3D in to:
		var item := emit(spec.type, source, spec.size, null, {"apart": spec.get("apart", 1.0)}, run)
		if item == null: continue
		item.hue = HUES[spec.hue]
		item.strength = spec.get("glow", 5.0)
		item.path = {"from": source, "to": bearer(target), "length": run.hit}
		_at(run, run.hit - TICK, _arrive.bind(run, spec, item, target))
		_flight_lamp(run, spec, world(source), world(body(target)))

## A dart or an arrow: the game's own mesh, moved every drawn frame.
func _play_missile(run: Run, spec: Dictionary, from: Array, to: Array) -> void:
	var made := ELAllodsEffects.missile(profile)
	if made.is_empty() or from.is_empty(): return
	run.ending = ELAllodsEffects.weapon_sound(String(spec.land).get_slice("/", 1), to[0])
	for target: Node3D in to:
		var node := MeshInstance3D.new()
		node.top_level = true
		node.mesh = made[0]
		node.material_override = made[1]
		add_child(node)
		run.left = world(ei(muzzle(from[0])))
		run.missiles.append({"node": node, "from": world(ei(muzzle(from[0]))), "to": bearer(target), "size": Vector3(spec.thick, spec.thick, 1.0) * float(spec.size) * unit})
	_fly(run)

func _fly(run: Run) -> void:
	var share := clampf(run.elapsed / maxf(run.hit, 0.001), 0.0, 1.0)
	for one: Dictionary in run.missiles:
		if one.to.alive(): one.at = world(spot(one.to, 7))
		var end: Vector3 = one.get("at", one.from)
		var way: Vector3 = end - one.from
		if way.length() < 0.01: continue
		var up := Vector3.UP if absf(way.normalized().y) < 0.98 else Vector3.RIGHT
		one.node.global_transform = Transform3D(Basis.looking_at(way, up, true).scaled_local(one.size), one.from.lerp(end, share))

func _drop_missiles(run: Run) -> void:
	for one: Dictionary in run.missiles:
		if is_instance_valid(one.node):
			one.node.visible = false
			one.node.queue_free()
	run.missiles.clear()

func _arrive(run: Run, spec: Dictionary, item: Item, target: Node3D) -> void:
	item.path = {}
	item.emitter.stop()
	if not is_instance_valid(target): return
	var fit := _fit(spec, bearer(target))
	if spec.has("star"):
		var star := emit(spec.star, Vector3.ZERO, spec.star_size * fit, bearer(target), {}, run)
		if star != null:
			star.hue = HUES[spec.hue]
			star.strength = spec.get("glow", 5.0) * 1.6
	if spec.has("burst"): _burst(run, spec, target, fit)

## A blow's flash follows the size of what it hits.
func _fit(spec: Dictionary, one: Bearer) -> float:
	return clampf(one.height / 1.8, 0.6, 1.3) if spec.get("fit", false) else 1.0

func _burst(run: Run, spec: Dictionary, target: Node3D, fit := 1.0) -> void:
	var at := body(target)
	at.z = ground(at.x, at.y) + minf(1.0, bearer(target).height * 0.5)
	var ball := emit(spec.burst, at, spec.burst_size * fit, null, {}, run)
	if ball != null:
		ball.hue = HUES[spec.hue]
		ball.strength = 12.0

## Bolts from the caster to each figure.
func _play_bolt(run: Run, spec: Dictionary, from: Array, to: Array) -> void:
	for target: Node3D in to:
		var above: bool = spec.get("above", false) or from.is_empty()
		var source: Variant = body(target) + Vector3(-1.0, 0.8, 3.5) if above else _mouthed(from[0])
		strike(source, bearer(target), spec, run, to.size())
		if not above: run.left = world(spot(source, 0))
		_flash(run, spec, world(body(target)))

func _mouthed(model: Node3D) -> Bearer:
	var one := bearer(model)
	one.mouth = true
	return one

## The sky's stroke, struck twice three ticks apart, and the blast it leaves.
func _play_sky(run: Run, spec: Dictionary, _from: Array, to: Array) -> void:
	for target: Node3D in to:
		_at(run, run.hit - TICK, _stroke.bind(run, spec, target, to.size(), true))
		_at(run, run.hit + TICK * 2, _stroke.bind(run, spec, target, to.size(), false))

func _stroke(run: Run, spec: Dictionary, target: Node3D, count: int, first: bool) -> void:
	if not is_instance_valid(target): return
	var foot := body(target)
	foot.z = ground(foot.x, foot.y)
	var item := bolt(foot + Vector3(0, 0, spec.get("sky", 20.0)), foot - Vector3(0, 0, 1.5), -float(spec.power), false, 2 if count > 3 else 4, run)
	if item != null: item.ticks = 3
	if not first: return
	var blast := emit(0x2030, foot, spec.size, null, {}, run)
	if blast != null:
		blast.hue = HUES.storm
		blast.strength = 11.0
	_flash(run, spec, world(foot + Vector3(0, 0, 1.0)))

## A cloud over everyone it touches.
func _play_cloud(run: Run, spec: Dictionary, _from: Array, to: Array) -> void:
	var sides := {}
	for target: Node3D in to:
		var at := ei(target.global_position)
		(sides.get_or_add(int(target.get_meta("slot_side", 0)), []) as Array).append(at)
	for key: int in sides:
		var places: Array = sides[key]
		var middle := Vector3.ZERO
		for at: Vector3 in places: middle += at / places.size()
		var reach := 0.0
		for at: Vector3 in places: reach = maxf(reach, Vector2(at.x - middle.x, at.y - middle.y).length())
		var item := emit(spec.type, middle, clampf(reach + 1.2, spec.size, 5.5), null, {"k118": spec.get("density", 1.0)}, run)
		if item != null: item.ticks = roundi(float(spec.secs) / TICK)

## Something that stands on each figure, or around it, for a while.
func _play_wear(run: Run, spec: Dictionary, _from: Array, to: Array) -> void:
	for target: Node3D in to:
		for part: Array in spec.parts:
			# type, size, seconds, delay
			_at(run, float(part[3]) if part.size() > 3 else 0.0, _wear.bind(run, spec, part, target))
		if spec.get("lamp", false): _flash(run, spec, world(body(target)))

func _wear(run: Run, spec: Dictionary, part: Array, target: Node3D) -> void:
	if not is_instance_valid(target): return
	var options := {"seconds": part[2]}
	if part.size() > 4: options.merge(part[4])
	var item := emit(part[0], Vector3.ZERO, part[1], _mouthed(target) if options.get("hands", false) else bearer(target), options, run)
	if item != null:
		item.hue = HUES[spec.hue]
		item.strength = spec.get("glow", 3.0)

## Rings and columns that stand on the ground under a figure.
func _play_ground(run: Run, spec: Dictionary, _from: Array, to: Array) -> void:
	for target: Node3D in to:
		# Under a flyer, not metres below it.
		var foot := ei(target.global_position) + Vector3(0, 0, _lift(bearer(target)))
		for part: Array in spec.parts:
			_at(run, float(part[3]) if part.size() > 3 else 0.0, _stand.bind(run, spec, part, foot))
		if spec.get("lamp", false): _flash(run, spec, world(body(target)))

## The lightning a creature arrives in: of one size for all of them, as the
## host's summons are, and down to the ground also under a flyer.
func _play_storm(run: Run, spec: Dictionary, _from: Array, to: Array) -> void:
	for target: Node3D in to:
		var foot := ei(target.global_position)
		# It crackles over the ground, then strikes three times, each stroke on
		# a way of its own.
		for crackle in 3: _at(run, run.hit * (0.35 + 0.2 * crackle), _crackle.bind(run, spec, foot))
		for stroke in 3: _at(run, run.hit + TICK * (stroke * 4 - 1), _descend.bind(run, spec, foot, stroke))
		# A glimmer gathers, the stroke lights the place up, and it dies away.
		var places := PackedVector3Array()
		var levels := PackedFloat32Array()
		var hit := int(spec.hit)
		for i in int(spec.frames):
			places.append(target.global_position + Vector3(0, 2.3, 0))
			var left := 1.0 - float(i - hit) / float(int(spec.frames) - hit)
			levels.append(float(spec.light) * (0.2 * i / hit if i < hit else left * left))
		_lamp(places, spec.reach / unit, HUES[spec.hue], levels)

func _crackle(run: Run, spec: Dictionary, foot: Vector3) -> void:
	var turn := TAU * (rnd() % 360) / 360.0
	var item := bolt(foot + Vector3(cos(turn), sin(turn), 0.5) * 1.3, foot + Vector3(0, 0, 0.15), 1.2, false, 1, run)
	if item == null: return
	item.ticks = 2
	item.hue = HUES[spec.hue]
	item.strength = 3.0

func _descend(run: Run, spec: Dictionary, foot: Vector3, stroke: int) -> void:
	var turn := TAU * (rnd() % 360) / 360.0
	var above := foot + Vector3(cos(turn) * 1.5, sin(turn) * 1.5, spec.sky)
	var item := bolt(above, foot + Vector3(0, 0, 0.2), float(spec.power) * (1.0 - 0.3 * stroke), false, 5 - stroke, run)
	if item != null:
		item.bolt.bend = spec.bend
		item.ticks = 3 if stroke == 0 else 2
		item.hue = HUES[spec.hue]
		item.strength = 6.0
	if stroke > 0: return
	var blast := emit(0x2030, foot, spec.size, null, {"rate": 0.5}, run)
	if blast != null:
		blast.hue = HUES[spec.hue]
		blast.strength = 5.0

func _stand(run: Run, spec: Dictionary, part: Array, foot: Vector3) -> void:
	var options := {"seconds": part[2]}
	if part.size() > 4: options.merge(part[4])
	var item := emit(part[0], foot + Vector3(0, 0, options.get("lift", 0.0)), part[1], null, options, run)
	if item != null:
		item.hue = HUES[spec.hue]
		item.strength = spec.get("glow", 3.0)

## A stream of stars from one figure into another.
func _play_stream(run: Run, spec: Dictionary, from: Array, to: Array) -> void:
	if from.is_empty(): return
	for target: Node3D in to:
		var a := body(from[0])
		var span := body(target) - a
		# Its slowest stars need the whole flight to cross.
		var item := emit(0x2014, a, spec.size, null, {"v130": span, "k118": span.length() * TICK / (0.2 * run.hit), "seconds": spec.secs}, run)
		if item != null:
			item.hue = HUES[spec.hue]
			item.strength = 4.0

## The light that gathers in a caster's hands.
func charge(kind: int, caster: ELModel, seconds: float) -> void:
	var run := Run.new()
	run.name = "charge"
	runs.append(run)
	var bone := {"bone": 0} if kind <= 0x202a else {}
	bone.seconds = maxf(seconds - 0.1, 0.1)
	var item := emit(kind, Vector3.ZERO, 0.55 if kind <= 0x2029 else 0.9, _mouthed(caster), bone, run)
	if item == null: return
	item.hue = HUES[ELAllodsEffects.CHARGE_HUES[kind]]
	item.strength = 4.0

# Building blocks -----------------------------------------------------------

## One emitter. `at` is its place, or its offset from `one`.
func emit(kind: int, at: Vector3, size: float, one: Bearer, options: Dictionary, run: Run = null) -> Item:
	var e: ELAllodsEmitter = Emitter.create(self, kind, rnd())
	if e == null or _material(kind) == null: return null
	e.scale(size)
	e.k118 = options.get("k118", 1.0)
	if options.has("v130"): e.v130 = options.v130
	if options.has("bone"): e.bone = options.bone
	if options.has("frame"): e.ec = options.frame
	e.around = options.get("around", 0.0)
	e.turn = options.get("turn", 0.0)
	if options.has("colour"): e.ec = options.colour
	e.ofs = at
	if one != null: e.attach(one)
	e.wp = at + (carrier_point(e, one) if one != null else Vector3.ZERO)
	var share := run.share if run != null else 1.0
	e.d0 = maxi(1, roundi(e.d0 * float(options.get("rate", 1.0)) * share))
	e.d4 *= float(options.get("apart", 1.0)) / share
	e.d8 = roundi(e.d8 * share)
	var item := Item.new()
	item.emitter = e
	item.thick = options.get("thick", 1.0)
	item.centre = world(e.wp)
	if options.get("seconds", -1.0) >= 0.0: item.ticks = maxi(1, roundi(options.seconds / TICK))
	var node := MultiMeshInstance3D.new()
	node.top_level = true
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	node.material_override = _material(kind)
	node.custom_aabb = AABB(item.centre - Vector3.ONE, Vector3.ONE * 2)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = _quad
	node.multimesh = mm
	add_child(node)
	item.node = node
	if run != null: run.items.append(item)
	return item

## One lightning bolt between two places (Bearer: the hands or the body).
func bolt(from: Vector3, to: Vector3, power: float, red: bool, branches: int, run: Run = null) -> Item:
	var looks_like := _bolt_material(red)
	if looks_like.is_empty(): return null
	var item := Item.new()
	item.bolt = Bolt.new(from, to, power, branches, rnd())
	item.bolt.red = red
	item.centre = world(to)
	var node := MeshInstance3D.new()
	node.top_level = true
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.mesh = ArrayMesh.new()
	node.extra_cull_margin = 4.0
	add_child(node)
	item.node = node
	if run != null: run.items.append(item)
	return item

func strike(from: Variant, to: Variant, spec: Dictionary, run: Run, count: int) -> Item:
	var item := bolt(_end(from, 0), _end(to, 7), spec.power, spec.get("red", false), 3 if count > 3 else 6, run)
	if item == null: return null
	item.ends = [from, to]
	item.ticks = int(spec.get("ticks", 8))
	item.hue = HUES[spec.hue]
	item.strength = 9.0
	if spec.has("spark"):
		var blast := emit(0x2043, Vector3.ZERO, spec.spark * _fit(spec, to), to, {}, run) if to is Bearer else null
		if blast != null: blast.hue = item.hue
	return item

func _end(place: Variant, bone: int) -> Vector3:
	return spot(place, bone) if place is Bearer else place

## The host's own effect lamp, which the arena, the figures and path tracing
## already know. Keys run at 30 a second: place, reach, two colours, on.
func _lamp(places: PackedVector3Array, reach: float, hue: Vector3, levels: PackedFloat32Array) -> void:
	if not effects.lights_enabled: return
	var track := PackedFloat32Array()
	for i in places.size():
		var p := places[i]
		var c := hue * levels[i]
		track.append_array([p.x, -p.z, p.y, reach * unit, c.x, c.y, c.z, c.x * 0.5, c.y * 0.5, c.z * 0.5, 1.0])
	if track.is_empty(): return
	effects._spawn_light(track, Transform3D.IDENTITY)
	effects._sync_arena_secondary()

func _flash(_run: Run, spec: Dictionary, at: Vector3) -> void:
	var places := PackedVector3Array()
	var levels := PackedFloat32Array()
	var length := int(spec.get("fade", 12))
	for i in length:
		places.append(at)
		levels.append(1.0 - float(i) / length)
	_lamp(places, spec.get("reach", 3.0), HUES[spec.hue], levels)

func _flight_lamp(run: Run, spec: Dictionary, from: Vector3, to: Vector3) -> void:
	var places := PackedVector3Array()
	var levels := PackedFloat32Array()
	var frames := roundi(run.hit * ELParticleFile.FPS)
	for i in frames:
		places.append(from.lerp(to, float(i) / frames))
		levels.append(0.55)
	var length := int(spec.get("fade", 12))
	for i in length:
		places.append(to)
		levels.append(1.0 - float(i) / length)
	_lamp(places, spec.get("reach", 2.5), HUES[spec.hue], levels)

func _stock_sound(effect: String) -> void:
	if effect.is_empty() or not effects._arena_sound.is_valid(): return
	var audio := effects._arena_sound.get_object() as ELBattleAudio
	if audio == null: return
	var hold := audio._held_until
	audio._held_until = 0
	audio.effect(effect)
	audio._held_until = hold

# Sounds go through the battle's own mixer: its volume, pause and silence.
func _sound(entry: String, loop := false) -> AudioStreamPlayer:
	if entry.is_empty() or not effects._arena_sound.is_valid() or not ELAllodsEffects.has_sound(profile, entry): return null
	var path := ELAllodsEffects.sound_path(entry)
	var audio := effects._arena_sound.get_object() as ELBattleAudio
	# The picture has waited for the gesture already: its sound comes with it.
	var hold := audio._held_until if audio != null else 0
	if audio != null: audio._held_until = 0
	var heard: bool = effects._arena_sound.call(path, 1.0, loop)
	if audio != null: audio._held_until = hold
	if not heard: return null
	if audio == null or not is_instance_valid(audio._last_voice) or audio._last_voice.get_meta("path", "") != path: return null
	var voice := audio._last_voice
	voice.volume_db = minf(voice.volume_db + ELAllodsEffects.level(entry), 0.0)
	return voice

# Looks that stay -----------------------------------------------------------

## Brings the lasting looks in line with `wanted`: key -> {"name", "model"}.
func sync(wanted: Dictionary) -> void:
	for key: String in looks.keys():
		var worn: Dictionary = looks[key]
		if wanted.has(key) and is_instance_valid(worn.model) and wanted[key].name == worn.name and wanted[key].model == worn.model: continue
		for item: Item in worn.items:
			_let_go(item)
		looks.erase(key)
	for key: String in wanted:
		if looks.has(key): continue
		var one: Dictionary = wanted[key]
		looks[key] = {"name": one.name, "model": one.model, "items": _dress(one.name, one.model)}

func _let_go(item: Item) -> void:
	if item.emitter != null: item.emitter.stop()
	else: item.ticks = mini(item.ticks, 0) if item.ticks >= 0 else 0
	fading.append(item)

func _dress(look: String, model: Node3D) -> Array[Item]:
	var made: Array[Item] = []
	var spec: Dictionary = ELAllodsEffects.LOOKS[look]
	var one := bearer(model)
	var facing := ei(model.global_position + model.global_basis.z.normalized()) - ei(model.global_position)
	facing = Vector3(facing.x, facing.y, 0).normalized()
	var across := Vector3(facing.y, -facing.x, 0)
	for part: Array in spec.get("parts", []):
		var options: Dictionary = part[2] if part.size() > 2 else {}
		var item := emit(part[0], Vector3(0, 0, options.get("lift", 0.0)), part[1], one, options)
		if item == null: continue
		item.emitter.d8 = mini(item.emitter.d8, LASTING_MOST)
		made.append(item)
	if spec.has("wall"):
		# A wall of flame across the hero's front.
		var place := ei(model.global_position) + facing * float(spec.away)
		place.z = ground(place.x, place.y)
		var item := emit(0x2010, place, spec.wall, null, {"v130": across * float(spec.half)})
		if item != null:
			item.emitter.d8 = spec.most
			made.append(item)
	if spec.has("fence"):
		var place := ei(model.global_position) + facing * float(spec.away)
		place.z = ground(place.x, place.y) + float(spec.lift)
		var item := bolt(place - across * float(spec.half), place + across * float(spec.half), 0.0, false, 2)
		if item != null:
			item.bolt.steps = 20
			made.append(item)
	for item: Item in made:
		item.lasting = true
		item.held = item.emitter != null and item.emitter.has_carrier
		item.hue = HUES[spec.hue]
		item.strength = spec.get("glow", 1.5)
	return made

## Fades a figure towards `alpha`. The host's Colourless Plane keeps its own pulse.
func veil(model: ELModel, on: bool, delta: float) -> void:
	var id := model.get_instance_id()
	if not on and not _veils.has(id): return
	if model.get_meta("pale", false):
		_veils.erase(id)
		return
	var now := move_toward(float(_veils.get(id, 1.0)), ELAllodsEffects.VEILED if on else 1.0, delta * 1.6)
	if now == float(_veils.get(id, 1.0)): return
	model.set_opacity(now)
	if now >= 1.0: _veils.erase(id)
	else: _veils[id] = now

# The clock -----------------------------------------------------------------

func _process(delta: float) -> void:
	advance(delta)

## Steps the simulation without needing a drawn frame.
func advance(delta: float) -> void:
	if runs.is_empty() and looks.is_empty() and fading.is_empty():
		_clock = 0.0
		return
	_clock = minf(_clock + delta, TICK * MOST_TICKS)
	for run: Run in runs.duplicate(): _step_run(run, delta)
	while _clock >= TICK:
		_clock -= TICK
		_tick()
	_draw(clampf(_clock / TICK, 0.0, 1.0))

func _step_run(run: Run, delta: float) -> void:
	run.elapsed += delta
	if not run.missiles.is_empty(): _fly(run)
	var due: Array[Dictionary] = []
	# Within a quarter of a frame, so that rounding never costs a whole one.
	for cue: Dictionary in run.cues:
		if cue.at <= run.elapsed + 0.008: due.append(cue)
	due.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.at < b.at)
	for cue: Dictionary in due:
		run.cues.erase(cue)
		cue.action.call()

func _tick() -> void:
	for run: Run in runs.duplicate():
		_tick_items(run.items, run)
		if run.items.is_empty() and run.cues.is_empty():
			_hush(run)
			runs.erase(run)
	for key: String in looks: _tick_items(looks[key].items, null)
	_tick_items(fading, null)

func _tick_items(items: Array[Item], run: Run) -> void:
	for item: Item in items.duplicate():
		item.age += 1
		if item.ticks > 0: item.ticks -= 1
		var ended := item.ticks == 0
		if item.bolt != null:
			if ended:
				_free_item(item)
				items.erase(item)
				continue
			item.bolt.tick()
			if item.ends.size() == 2:
				if not item.ends[0] is Bearer or item.ends[0].alive(): item.bolt.a = _end(item.ends[0], 0)
				if not item.ends[1] is Bearer or item.ends[1].alive(): item.bolt.b = _end(item.ends[1], 7)
				item.centre = world(item.bolt.b)
			continue
		if ended: item.emitter.stop()
		if not item.path.is_empty():
			# Drawn a tick late, so it is simulated a tick ahead.
			var share := clampf((run.elapsed + TICK) / maxf(item.path.length, TICK), 0.0, 1.0)
			if item.path.to.alive(): item.path.at = spot(item.path.to, 7)
			item.emitter.ofs = (item.path.from as Vector3).lerp(item.path.get("at", item.path.from), share)
		if item.held and item.emitter.has_carrier and item.emitter.carrier.alive():
			var way := carrier_point(item.emitter, item.emitter.carrier) + item.emitter.ofs - item.emitter.wp
			for p: Array in item.emitter.parts: Emitter.setp(p, Emitter.getp(p) + way)
		if not item.emitter.update():
			_free_item(item)
			items.erase(item)
		else:
			_fill(item)

func _free_item(item: Item) -> void:
	if is_instance_valid(item.node):
		item.node.visible = false
		item.node.queue_free()

## Space: spells in flight are over. The look of an enchantment stays.
func finish() -> void:
	for run: Run in runs:
		_hush(run)
		# The results have just been shown. Its blow is still heard, unless
		# the skip silenced the spell itself.
		if not run.landed and _sounding(run.opening, run.first): _sound(run.ending)
		for item: Item in run.items: _free_item(item)
		_drop_missiles(run)
	runs.clear()
	for item: Item in fading: _free_item(item)
	fading.clear()

func clear() -> void:
	finish()
	for key: String in looks:
		for item: Item in looks[key].items: _free_item(item)
	looks.clear()

func active() -> int:
	return runs.size()

# Drawing -------------------------------------------------------------------

func _fill(item: Item) -> void:
	var e := item.emitter
	var count := e.parts.size()
	var mm := (item.node as MultiMeshInstance3D).multimesh
	if count == 0:
		mm.visible_instance_count = 0
		return
	if item.room < count:
		item.room = maxi(32, nearest_po2(count))
		mm.instance_count = item.room
	var order: Array = e.parts
	if e.add == 0 and count > 1: order = _far_first(e.parts)
	var b := PackedFloat32Array()
	b.resize(item.room * FLOATS)
	var low := Vector3.INF
	var high := -Vector3.INF
	var sum := Vector3.ZERO
	var most := 0.0
	var at := 0
	for p: Array in order:
		var x0: float = p[4] * unit
		var y0: float = p[6] * unit
		var z0: float = -p[5] * unit
		var x1: float = p[0] * unit
		var y1: float = p[2] * unit
		var z1: float = -p[1] * unit
		b[at] = x0 - x1
		b[at + 1] = y0 - y1
		b[at + 2] = z0 - z1
		b[at + 3] = x1
		b[at + 7] = y1
		b[at + 11] = z1
		b[at + 4] = p[7] * item.thick
		b[at + 5] = p[3] * item.thick
		var c0: int = p[0x17]
		var c1: int = p[0x16]
		b[at + 6] = ((c0 >> 24) & 255) / 255.0
		b[at + 8] = ((c0 >> 16) & 255) / 255.0
		b[at + 9] = ((c0 >> 8) & 255) / 255.0
		b[at + 10] = (c0 & 255) / 255.0
		b[at + 12] = ((c1 >> 16) & 255) / 255.0
		b[at + 13] = ((c1 >> 8) & 255) / 255.0
		b[at + 14] = (c1 & 255) / 255.0
		b[at + 15] = ((c1 >> 24) & 255) / 255.0
		# Four by four pictures, the first at the bottom left.
		b[at + 16] = int(p[0x12]) & 3
		b[at + 17] = 3 - ((int(p[0x12]) & 15) >> 2)
		at += FLOATS
		var here := Vector3(x1, y1, z1)
		low = low.min(here).min(Vector3(x0, y0, z0))
		high = high.max(here).max(Vector3(x0, y0, z0))
		sum += here
		most = maxf(most, maxf(absf(p[3]), absf(p[7])))
	mm.buffer = b
	mm.visible_instance_count = count
	item.centre = sum / count
	var margin := Vector3.ONE * (most * item.thick * SIZE_K * unit + 0.1)
	if low.is_finite() and high.is_finite(): item.node.custom_aabb = AABB(low - margin, high - low + margin * 2)

func _far_first(parts: Array) -> Array:
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	if camera == null: return parts
	var ahead := ei(-camera.global_basis.z * unit)
	var keys := PackedVector2Array()
	keys.resize(parts.size())
	for i in parts.size():
		var p: Array = parts[i]
		keys[i] = Vector2(-(p[0] * ahead.x + p[1] * ahead.y + p[2] * ahead.z), i)
	keys.sort()
	var result := []
	result.resize(parts.size())
	for i in keys.size(): result[i] = parts[int(keys[i].y)]
	return result

func _draw(share: float) -> void:
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	for kind: int in _materials:
		if _materials[kind] == null: continue
		_materials[kind].set_shader_parameter("share", share)
		_materials[kind].set_shader_parameter("glow", 1.0 if kind in DULL else minf(ELCombatEffects.glow_level, 1.35))
	for red: bool in _bolt_materials:
		for material: ShaderMaterial in _bolt_materials[red]:
			material.set_shader_parameter("glow", minf(ELCombatEffects.glow_level, 1.35))
	if camera == null: return
	for list: Array[Item] in _all_items():
		for item: Item in list:
			# Between two ticks a running figure gets half a metre ahead.
			if item.held and item.emitter.has_carrier and item.emitter.carrier.alive():
				item.node.position = world(carrier_point(item.emitter, item.emitter.carrier) + item.emitter.ofs - item.emitter.wp)
			if item.bolt != null and (not item.lasting or Engine.get_process_frames() % 2 == 0 or item.age == 0):
				item.bolt.draw(item.node.mesh, camera, unit, share, _bolt_materials[item.bolt.red])

func _all_items() -> Array:
	var lists := []
	for run: Run in runs: lists.append(run.items)
	for key: String in looks: lists.append(looks[key].items)
	lists.append(fading)
	return lists

## Light the running effects give, in ELCombatEffects.glow_sources' form.
func glow_sources() -> Array:
	var result := []
	if not is_visible_in_tree(): return result
	for list: Array[Item] in _all_items():
		for item: Item in list:
			if item.strength <= 0.0 or item.hue == Vector3.ZERO: continue
			if item.emitter != null and item.emitter.parts.is_empty(): continue
			# An enchantment's own glow lights like a figure's aura: faintly
			# and without a shadow of its own.
			var fullness := clampf(item.emitter.parts.size() / 12.0, 0.15, 1.0) if item.emitter != null else 1.0
			result.append([item.centre + (item.node.position if item.held else Vector3.ZERO), 0.5 * unit, item.hue * item.strength * fullness, false, 2 if item.lasting else 0])
	return result

func _material(kind: int) -> ShaderMaterial:
	if _materials.has(kind): return _materials[kind]
	var sheet: String = Emitter.SHEETS.get(kind, "")
	var picture := ELAllodsEffects.sheet(profile, sheet)
	if picture == null:
		_materials[kind] = null
		return null
	var probe: ELAllodsEmitter = Emitter.create(self, kind, 1)
	var material := ShaderMaterial.new()
	material.shader = _shader("add" if probe.add == 1 else "mix")
	ELParticleFile.set_atlas(material, picture, Vector2(4, 4))
	material.set_shader_parameter("size_unit", SIZE_K * unit)
	material.set_shader_parameter("heat", HEAT if kind in HOT else Color.WHITE)
	material.render_priority = 10
	_materials[kind] = material
	return material

func _bolt_material(red: bool) -> Array:
	if _bolt_materials.has(red): return _bolt_materials[red]
	var made := []
	for file: String in (["demonlightning", "demonlight"] if red else ["lightning", "smtglight"]):
		var picture := ELAllodsEffects.sheet(profile, file)
		if picture == null: return []
		var material := ShaderMaterial.new()
		material.shader = _shader("bolt")
		material.set_shader_parameter("sheet", picture)
		material.render_priority = 11
		made.append(material)
	if not Bolt.load_tables(ELAllodsEffects.noise(profile)): return []
	_bolt_materials[red] = made
	return made

static func _shader(kind: String) -> Shader:
	if not _shaders.has(kind):
		var code := BOLT_SHADER if kind == "bolt" else SHADER.replace("BLEND", "blend_" + kind).replace("SPRITE_ADD", "sprite_add" if kind == "add" else "")
		_shaders[kind] = ELParticleFile.make_sprite_shader(code)
	return _shaders[kind]

## A quad per particle, facing the camera. The instance's origin is its place
## now, so that the node can carry them all; its rows hold the way back to the
## place a tick ago, both sizes and its colour a tick ago. COLOR is the
## colour now, INSTANCE_CUSTOM the picture's column and row.
const SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform, BLEND;
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 grid = vec2(4.0);
uniform float share = 1.0;
uniform float glow = 1.0;
uniform vec4 heat : source_color = vec4(1.0);
uniform float size_unit = 1.11;
varying vec4 tint;
varying float reach;
varying flat vec2 cell;
SOFT_FUNCTION
ADD_FUNCTION
ATLAS_FUNCTION
void vertex() {
	mat4 m = MODEL_MATRIX;
	vec3 centre = m[3].xyz + vec3(m[0][0], m[1][0], m[2][0]) * (1.0 - share);
	reach = abs(mix(m[0][1], m[1][1], share)) * size_unit;
	tint = mix(vec4(m[0][2], m[1][2], m[2][2], m[2][1]), COLOR, share);
	vec4 seen = VIEW_MATRIX * vec4(centre, 1.0);
	VERTEX = seen.xyz + vec3(VERTEX.xy * reach, 0.0);
	NORMAL = vec3(0.0, 0.0, 1.0);
	cell = INSTANCE_CUSTOM.xy;
	UV = (UV + cell) / grid;
}
void fragment() {
	vec4 texel = sprite_atlas(atlas, UV, cell, grid);
	ALBEDO = texel.rgb * tint.rgb * heat.rgb * glow;
	ALPHA = SPRITE_ADD(clamp(texel.a * tint.a, 0.0, 1.0) * sprite_soft(SCREEN_UV, VERTEX.z, INV_PROJECTION_MATRIX, reach));
}
"""

const BOLT_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_add;
uniform sampler2D sheet : source_color, filter_linear_mipmap, repeat_enable;
uniform float glow = 1.0;
ADD_FUNCTION
void fragment() {
	vec4 texel = texture(sheet, UV);
	ALBEDO = texel.rgb * COLOR.rgb * glow;
	ALPHA = sprite_add(texel.a * COLOR.a);
}
"""
