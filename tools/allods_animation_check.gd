extends SceneTree
## How Evil Islands' figures move and cast in the host's duel. Measures every
## actor against its own files and in real battles: clips made for another
## stance or weapon, steps taken in a hit, feet that slide or leave the
## ground, loops that jump, and spells that do not leave the hand or miss the
## body. Set up like allods_check.gd:
##   godot --headless --fixed-fps 60 --path game --script ../tools/allods_animation_check.gd -- --with-lia
## --profile=el1 takes one host, --actors=D00,IC17 some figures, --table
## prints every figure's numbers.

const FX := preload("res://src/allods/effects.gd")
const Looks := preload("res://src/allods/looks.gd")
const STEP := 1.0 / 30.0
## The ADB code of a clip: its action, stance and modifier.
const ACTIONS := {"cwalk": 5, "crun": 4, "uhit": 8, "udeath": 7, "uattack": 2}
const STANDING_HIT := 24
## A death with no side, from behind and from the front. The others fall
## while walking or running, or to a side.
const STANDING_DEATHS := [24, 25, 26]
## The bits of an ADB code's weapons that fit what a figure holds.
const HELD := {"dagger": 0x05, "pike": 0x08, "bw": 0x20, "sword": 0x12, "axe": 0x12, "club": 0x12}
## Steps in a hit: how far both feet may wander, in heights of the figure.
# A hit figure's soles stay this near the ground, and its feet this near the
# place they stood on. The body may lean further.
const HIT_HOP := 0.35
const HIT_WAY := 0.45
# How deep or high the fallen may lie, and how far from the place they stood on.
const LIE := 0.06
const FALLEN := 0.2
const LOOSE := {"IC19": ["lh2", "rh2"], "IC20": ["diamond00"], "IC02": ["bd00", "bd01", "bd02", "bd03", "bd04"]}
const IDLE_JUMP := 0.3
const HIT_STEPS := 0.35
## The share of its way a standing foot may slip in a gait.
const SLIP := 0.15
## A bounding beast's paws touch the ground for two or three frames. Held
## there exactly, they would jerk its body to and fro.
const BOUND_SLIP := 0.4
const SWAY := 0.3
# The Scrab, as long as three men, leaps along: half its run is in the air.
const BIG := ["IC16"]
## A foot in the air or in the ground, in metres.
const FLOAT := 0.12
const SINK := 0.22
## How far the foot that carries a walker may press into the floor.
const SUNK := 0.13
const LOOP_JUMP := 0.02
const HAND := 0.15
## These never put a foot down.
const HOVER := ["IC02", "IC03", "IC13", "IC15", "IC20", "IC22", "IC24", "IC25", "IC27"]

## An error inside a check ends that check without a word.
class Errors extends Logger:
	var found := 0
	func _log_error(_function: String, _file: String, _line: int, _code: String, _rationale: String, _notify: bool, type: int, _traces: Array[ScriptBacktrace]) -> void:
		if type == ERROR_TYPE_SCRIPT: found += 1

var errors := Errors.new()
var args := OS.get_cmdline_user_args()
var checks := 0
var failures := 0
var edition := ""
var p: ELAllodsProfile
var game: Node
var d: ELAllodsDuel
var parts := 0
var sunk := 0.0
var sway := 0.0
const PARTS := 4

func want(label: String, good: bool, note := "") -> void:
	checks += 1
	if good: return
	failures += 1
	printerr("FAIL ", edition, " ", label, " ", note)

func option(key: String) -> String:
	for arg in args:
		if arg.begins_with("--" + key + "="): return arg.trim_prefix("--" + key + "=")
	return ""

func _initialize() -> void:
	OS.add_logger(errors)
	_run.call_deferred()

func _run() -> void:
	var roots: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json"))
	var count := 0
	for host: String in ["el1", "el2"]:
		if not roots is Dictionary or not roots.has(host) or option("profile") not in ["", host]: continue
		edition = host
		var base := ELProfile.new()
		p = ELAllodsProfile.new()
		if base.mount(host, roots[host]): p.open(base, ELAllodsProfile.paths(base), "--with-lia" in args)
		if p.id.is_empty() or p.packs.is_empty() or p.lia != ("--with-lia" in args):
			printerr("Cannot open pack ", base.error, " ", p.error, " ", p.add_on_error)
			quit(2)
			return
		count += 1
		parts = 0
		game = load("res://scenes/duel.tscn").instantiate()
		game.demo = true
		root.add_child(game)
		await process_frame
		game._choose_game(edition)
		await process_frame
		FX.bind(p)
		_codes()
		_bodies()
		_muzzles()
		await _battles()
		# An error inside a part above stops only that part.
		want("every part ran", parts == PARTS, "%d of %d" % [parts, PARTS])
		game.queue_free()
		await process_frame
	want("no script errors", errors.found == 0, str(errors.found))
	print(count, " hosts, ", checks, " checks, ", failures, " failures")
	quit(1 if failures > 0 or count == 0 else 0)

func actors() -> Array[String]:
	var only := option("actors").split(",", false)
	var result: Array[String] = []
	for code: String in Looks.ACTORS:
		if (only.is_empty() or code in only) and p.models.find_key(code) != null: result.append(code)
	return result

func figure(code: String) -> ELModel:
	var model := ELModel.new()
	if not model.build(p, p.models.find_key(code), p.models.find_key(code), ""): want(code + " builds", false, model.error)
	root.add_child(model)
	model.set_process(false)
	return model

func pose(model: ELModel, at: float) -> void:
	model.set_process(false)
	model._blend_left = 0.0
	model.apply_frame(at)

# The files --------------------------------------------------------------------

## Clip name -> [action, stance, modifier, weapons] from the actor's ADB.
func codes(code: String) -> Dictionary:
	var bytes: PackedByteArray = p.packs[ELAllodsModels.folder(code)].database.read(Looks.ACTORS[code].model + ".adb")
	var result := {}
	for index in bytes.decode_u32(4):
		var at := 44 + 88 * index
		var value := bytes.decode_u32(at + 0x14)
		result[bytes.slice(at, at + 16).get_string_from_ascii().to_lower()] = [(value >> 18) & 15, (value >> 15) & 7, (value >> 22) & 255, value & 0x7fff]
	return result

func _codes() -> void:
	for code in actors():
		var look: Dictionary = Looks.ACTORS[code]
		var known := codes(code)
		var archive := ELArchive.from_bytes(p.packs[ELAllodsModels.folder(code)].figures.read(look.model + ".anm"))
		var weapon := 0
		for part: String in look.parts.split(" "):
			for kind: String in HELD:
				if part.get_slice(".", 1).begins_with(kind) or (kind == "bw" and part.begins_with("bw")): weapon = HELD[kind]
		for clip: String in look.clips:
			var native: String = look.clips[clip]
			want("%s %s is in the model" % [code, clip], archive.has(native) and known.has(native), native)
			if not known.has(native) or clip == "snapshot": continue
			var own: Array = known[native]
			var kind := clip.trim_suffix("_rest")
			if clip == "cwalk" and own[0] == ACTIONS.cwalk: want("%s walks unhurt" % code, own[2] == 0, "%s has modifier %d" % [native, own[2]])
			if clip == "uhit": want("%s is hit where it stands" % code, own[2] == STANDING_HIT and own[1] != 1, "%s has modifier %d" % [native, own[2]])
			if clip == "udeath" and own[0] == ACTIONS.udeath: want("%s dies where it stands" % code, own[2] in STANDING_DEATHS and own[1] != 1, "%s has modifier %d" % [native, own[2]])
			if clip.ends_with("_rest"): want("%s %s starts at rest" % [code, clip], own[1] == 1 and own[0] == ACTIONS[kind], native)
			if weapon > 0 and own[3] != 0 and code.begins_with("D"):
				want("%s %s fits its weapon" % [code, clip], own[3] & weapon != 0, "%s is for %02x" % [native, own[3]])
		if look.clips.has("ctapidle"): want(code + " can be hurt lying down", look.clips.has("uhit_rest") and look.clips.has("udeath_rest"))
	parts += 1

# The figures --------------------------------------------------------------------

## The end of each leg that comes to the ground in the clip shown.
func feet(model: ELModel) -> Array[String]:
	var last := {}
	for part: String in model.parts:
		if model.parts[part].mesh == null or "." in part or not part.right(1).is_valid_int(): continue
		var leg := part.left(-1)
		if leg not in ["ll", "rl", "lh", "rh"] and not leg.begins_with("leg"): continue
		if int(part.right(1)) > int(String(last.get(leg, "0")).right(1)): last[leg] = part
	var result: Array[String] = []
	result.assign(last.values())
	return result

## A part's vertices as they show now, a cloak's bent ones too.
func own_box(model: ELModel, part: String) -> AABB:
	var node: MeshInstance3D = model.parts[part]
	var points: PackedVector3Array = node.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var bent: Array = node.mesh.get_meta("morph_positions", [])
	var frames: Array = model._previous_morphs.get(part, [])
	if not bent.is_empty() and not frames.is_empty():
		var next: PackedVector3Array = bent[frames[1]]
		var weight := node.get_blend_shape_value(frames[1]) if frames[0] != frames[1] else 0.0
		points = (bent[frames[0]] as PackedVector3Array).duplicate()
		for i in points.size(): points[i] = points[i].lerp(next[i], weight)
	points = node.transform * points
	var box := AABB(points[0], Vector3.ZERO)
	for point in points: box = box.expand(point)
	return box

## The whole body without what it holds.
func extent(model: ELModel) -> AABB:
	var box := AABB()
	for part: String in model.parts:
		if model.parts[part].mesh == null or "." in part or part in ELModel.EFFECT_ANCHORS: continue
		box = own_box(model, part) if not box.has_volume() else box.merge(own_box(model, part))
	return box

func corners(model: ELModel, part: String) -> PackedVector3Array:
	var node: MeshInstance3D = model.parts[part]
	return node.transform * (node.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array)

static func lowest(points: PackedVector3Array) -> int:
	var best := 0
	for i in points.size():
		if points[i].y < points[best].y: best = i
	return best

func _bodies() -> void:
	for code in actors():
		var model := figure(code)
		var height := 1.0
		model.play("cidle")
		pose(model, 0.0)
		var box := AABB()
		for part: String in model.parts:
			if model.parts[part].mesh != null and part not in ELModel.EFFECT_ANCHORS: box = box.merge(model.parts[part].transform * model.posed_part_bounds(part))
		height = maxf(box.end.y, 0.5)
		var legs := feet(model)
		var line := code
		# The figure stands on the ground.
		var stand := 0.0
		if code not in HOVER:
			var lows := PackedFloat32Array()
			for at in [0, 20]:
				pose(model, at)
				var low := INF
				for part in legs:
					var points := corners(model, part)
					low = minf(low, points[lowest(points)].y)
				lows.append(low)
			stand = lows[0]
			want(code + " stands on the ground", lows[0] < FLOAT and lows[0] > -SINK, "%.2f" % lows[0])
			line += " stands %.2f" % lows[0]
		# A hit rocks the body over feet that stay.
		if code not in HOVER and model.play("uhit"):
			var wander := {}
			var before := {}
			var lift := {}
			var hop := 0.0
			var start := Vector3.ZERO
			var carried := 0.0
			for at in model.clip_frames():
				pose(model, at)
				var sole := INF
				var middle := Vector3.ZERO
				for part in legs:
					var points := corners(model, part)
					sole = minf(sole, points[lowest(points)].y)
					for point in points: middle += point / points.size() / legs.size()
				if at == 0: start = middle
				carried = maxf(carried, Vector2(middle.x - start.x, middle.z - start.z).length())
				hop = maxf(hop, sole - stand)
				for part in legs:
					if part.begins_with("lh") or part.begins_with("rh"): continue
					var node: MeshInstance3D = model.parts[part]
					var here := node.transform * node.mesh.get_aabb().get_center()
					if before.has(part): wander[part] = float(wander.get(part, 0.0)) + Vector2(here.x - before[part].x, here.z - before[part].z).length()
					before[part] = here
					lift[part] = maxf(lift.get(part, -INF), here.y)
			var steps: float = wander.values().min() / height if not wander.is_empty() else 0.0
			line += " hit steps %.2f hops %.2f" % [steps, hop]
			want(code + " does not leap off in its hit", hop < HIT_HOP, "%.2f" % hop)
			want(code + " keeps its place in its hit", carried < HIT_WAY, "%.2f" % carried)
			if String(Looks.ACTORS[code].model).begins_with("unhu") or String(Looks.ACTORS[code].model).begins_with("unor"):
				want(code + " does not walk in its hit", steps < HIT_STEPS, "%.2f" % steps)
		# The fallen lie on the floor, neither in it nor over it, and where they fell.
		for clip: String in ["udeath", "udeath_rest"]:
			if not model.has_clip(clip) or not model.play(clip): continue
			var deepest := INF
			for at in range(0, model.clip_frames(), 2):
				pose(model, at)
				deepest = minf(deepest, extent(model).position.y)
			pose(model, model.clip_frames() - 1)
			var lies := extent(model)
			want("%s %s stays out of the floor" % [code, clip], deepest > minf(stand, 0.0) - LIE, "%.2f" % deepest)
			want("%s %s ends on the floor" % [code, clip], absf(lies.position.y) < LIE, "%.2f" % lies.position.y)
			var trunk := INF
			for part: String in ["bd", "hp"]:
				if model.parts.has(part): trunk = minf(trunk, own_box(model, part).position.y)
			if trunk < INF: want("%s %s is not held up by a hand or a stone" % [code, clip], trunk < 0.35, "%.2f" % trunk)
			var off := Vector2(maxf(maxf(lies.position.x, -lies.end.x), 0.0), maxf(maxf(lies.position.z, -lies.end.z), 0.0)).length()
			want("%s %s falls at its place" % [code, clip], off < FALLEN, "%.2f away" % off)
			for part: String in LOOSE.get(code, []):
				want("%s %s keeps %s near" % [code, clip, part], own_box(model, part).get_center().distance_to(lies.get_center()) < 1.6)
				want("%s %s drops %s" % [code, clip, part], absf(own_box(model, part).position.y) < LIE)
			line += " %s lies %.2f off %.2f" % [clip, lies.position.y, off]
		# Loops close, and feet hold the ground under a figure that travels.
		for clip: String in ["cidle", "ctapidle", "cspecial1", "cspecial2", "cwalk", "crun"]:
			if not model.has_clip(clip) or not model.play(clip): continue
			var frames := model.clip_frames() - 1
			pose(model, 0.0)
			var starts := {}
			for part: String in model.parts: starts[part] = model.parts[part].position
			pose(model, frames)
			var jump := 0.0
			for part: String in model.parts:
				if model.parts[part].mesh != null: jump = maxf(jump, starts[part].distance_to(model.parts[part].position))
			if clip.begins_with("cspecial"):
				# The next idle follows with a blend, so this only has to come back near.
				want("%s %s comes back" % [code, clip], jump < IDLE_JUMP * maxf(1.0, height), "ends %.2f away" % jump)
				continue
			want("%s %s closes" % [code, clip], jump < LOOP_JUMP * maxf(1.0, height), "jumps %.2f" % jump)
			if code in HOVER or clip not in ["cwalk", "crun"]: continue
			var slip := gait(model, clip, legs, stand)
			line += " %s slips %.0f%%" % [clip, slip * 100]
			want("%s %s holds the ground" % [code, clip], slip < (SLIP if clip == "cwalk" else BOUND_SLIP + (0.1 if code in BIG else 0.0)), "slips %.0f%%" % (slip * 100))
			line += " sinks %.2f sways %.2f" % [sunk, sway]
			want("%s %s keeps over its ring" % [code, clip], sway < SWAY * (2.0 if code in BIG else 1.0), "sways %.2f" % sway)
			want("%s %s stays on the ground" % [code, clip], sunk < SUNK, "sinks %.2f" % sunk)
		if "--table" in args: print(line)
		model.free()
	parts += 1

## The mean speed over the ground of the feet that stand on it, as a share of
## the figure's own. Half frames are 1/60 s.
func gait(model: ELModel, clip: String, legs: Array[String], stand: float) -> float:
	var frames := model.clip_frames() - 1
	var travel := 2.0 * float(model.timing[clip].speed) * STEP
	var before := {}
	var steps: Array[Vector2] = []
	var depth := 0.0
	var trunk: Node3D = model.parts["hp" if model.parts.has("hp") else "bd"]
	var ends := Vector2(INF, -INF)
	sunk = 0.0
	for half in frames * 2 + 1:
		pose(model, half * 0.5)
		ends = Vector2(minf(ends.x, trunk.position.z), maxf(ends.y, trunk.position.z))
		var low := INF
		var stands: Array[Vector2] = []
		for part in legs:
			var points := corners(model, part)
			if before.has(part):
				var old: PackedVector3Array = before[part]
				var best := -1
				for i in points.size():
					if best < 0 or points[i].y + old[i].y < points[best].y + old[best].y: best = i
				var y := (points[best].y + old[best].y) * 0.5
				low = minf(low, y)
				stands.append(Vector2(y, points[best].z - old[best].z))
			before[part] = points
		# In a walk the other foot passes just above the ground. One holds it.
		var slid := INF
		for one in stands:
			if one.x >= maxf(low, stand) + 0.05 or absf(one.y * 2.0 + travel) >= absf(slid): continue
			slid = one.y * 2.0 + travel
			depth = one.x
		if absf(slid) < travel * 0.1: sunk = maxf(sunk, stand - depth)
		if low < INF: steps.append(Vector2(low, slid))
	var total := 0.0
	var count := 0
	for one in steps:
		if one.x > stand + 0.06: continue
		total += absf(one.y)
		count += 1
	sway = ends.y - ends.x
	return total / maxf(count * travel, 0.0001)

# Hands --------------------------------------------------------------------------

## Whatever a spell leaves, at the frame it leaves it.
func _muzzles() -> void:
	var on := ELAllodsParticles.new()
	on.profile = p
	on.unit = p.field_scale
	for code in actors():
		var hero := code.begins_with("D")
		if not hero and not FX.BLOWS_EI.has(code) and not FX.ARRIVALS_EI.has(code): continue
		var model := figure(code)
		var clip := "uinstant" if model.has_clip("uinstant") else "uattack"
		model.play(clip)
		var record: Dictionary = model.timing[clip]
		pose(model, float(record.mark if hero or int(record.impact) <= 0 else record.impact))
		var rig: String = Looks.ACTORS[code].model
		var part: String = ELAllodsParticles.MUZZLES.get(rig, ["rh3"])[0]
		var from := on.muzzle(model)
		var near := INF
		for point in corners(model, part): near = minf(near, point.distance_to(from))
		if not model._previous_morphs.get(part, []).is_empty():
			var box: AABB = model.parts[part].transform * model.posed_part_bounds(part)
			near = from.distance_to(from.clamp(box.position, box.end))
		want("%s casts from its %s" % [code, part], near < HAND, "%.2f away" % near)
		# The hand is out, not at the hip: the clip is a cast.
		if "--table" in args: print(code, " ", clip, " casts from ", part, " %.2f away, at %.2f" % [near, from.y])
		model.free()
	on.free()
	parts += 1

# Battles -----------------------------------------------------------------------

func tick() -> void:
	game.ai_clock = -1000.0
	await process_frame

func fresh(leader: String) -> void:
	d = ELAllodsDuel.new()
	if not d.start(p, 3, {"players": [p.choice(leader, 5), p.choice("D07", 5)], "first_side": 0}): push_error(d.error)
	for h: Dictionary in d.heroes:
		h.mana = 60
		h.channels = 60
	game.demo = false
	game.mode_select.select(0)
	game.hot_side = -1
	game.hot_pending = false
	game._hide_front_menu()
	game._start(p.id, d.setup, d)
	game.settings.values.auto_camera = false
	game.settings.values.hide_cast = false
	game.settings.values.hide_motion = false
	for i in 4: await tick()

func spawn(side: int, code: String) -> int:
	var id := d.next_id
	d._summon(side, code)
	d.creatures[id].sick = false
	return id

func settle() -> void:
	for i in 900:
		await tick()
		if i > 4 and not game._cast_busy() and not game._shown_held() and game._arrivals.is_empty() and game._effect_cast.is_empty() and game._battle_cues.is_empty() and not game.melee.busy() and not game.melee.has_moves(): return
	want("presentation settles", false)

func cast(code: String, target: int) -> bool:
	for h: Dictionary in d.heroes:
		while not h.hand.is_empty(): d._take_card(h.id, 0)
	d._give_card(0, code)
	for line: Dictionary in d.island_commands(0):
		if line.card == code and int(line.get("target", target)) == target: return ELCombatSearch.apply(d, line)
	return false

## Distance from a point to the nearest part of a figure as it stands.
func reach(model: ELModel, at: Vector3) -> float:
	var near := INF
	var whole := AABB()
	for part: String in model.parts:
		var node: MeshInstance3D = model.parts[part]
		if node.mesh == null or part in ELModel.EFFECT_ANCHORS: continue
		var box := node.global_transform * model.posed_part_bounds(part)
		whole = box if whole.size == Vector3.ZERO else whole.merge(box)
		near = minf(near, at.distance_to(at.clamp(box.position, box.end)))
	# The Wisp is a swarm of stones: the middle of it is the body.
	if p.models.get(model.template) == "IC02": return at.distance_to(at.clamp(whole.position, whole.end))
	return near

func _battles() -> void:
	var leaders := actors().filter(func(code: String) -> bool: return code.begins_with("D"))
	# Every leader throws a fire arrow and a bolt of lightning.
	for leader: String in leaders:
		await fresh(leader)
		var foe := spawn(1, "IC26")
		await settle()
		for card: String in ["IS01", "IS04"]:
			if not game.models.has(foe): break
			var found := cast(card, foe)
			want("%s can cast %s" % [leader, card], found)
			if found: await _shot(leader + " " + card, 0, foe)
			await settle()
	# Small, big and flying targets, and a hero.
	for code: String in ["IC02", "IC16", "IC08", "IC17", "IC15", "IC27", "IC18"]:
		if code not in actors(): continue
		await fresh("D00")
		var foe := spawn(1, code)
		await settle()
		if cast("IS01", foe): await _shot("a shot at " + code, 0, foe)
		await settle()
	await _hits()
	parts += 1

## Follows one thrown spell from the hand to the body.
func _shot(label: String, from: int, to: int) -> void:
	var path := {}
	var hand := INF
	var land := INF
	var last := Vector3.INF
	var target: ELModel = game.models[to]
	for i in 400:
		await tick()
		var on: ELAllodsParticles = game.effects._islands
		if on == null or not is_instance_valid(target): continue
		for run in on.runs:
			for item in run.items:
				if item.path.has("at") and item.path.from == path.get("from"): last = on.world(item.path.at)
				if not item.path.is_empty() and path.is_empty():
					path = item.path
					# The original heroes throw from their own cast point.
					var code: String = p.models.get(game.models[from].template, "")
					if code.is_empty():
						hand = ELCombatEffects.anchor(game.models[from], "cast").distance_to(on.world(path.from))
						continue
					var part: String = ELAllodsParticles.MUZZLES.get(Looks.ACTORS[code].model, ["rh3"])[0]
					var node: MeshInstance3D = game.models[from].parts[part]
					# From the mesh, not its box: the box of a long weapon is wide.
					for point: Vector3 in node.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]: hand = minf(hand, (node.global_transform * point).distance_to(on.world(path.from)))
			if run.landed and last != Vector3.INF: land = reach(target, last)
		if land < INF: break
	want(label + " leaves the hand", hand < HAND, "%.2f away" % hand)
	want(label + " lands on the body", land < HAND, "%.2f away" % land)
	if "--table" in args: print(label, " leaves %.2f from the hand, lands %.2f from the body" % [hand, land])

## A figure that lies is hurt lying, and one on its way keeps running.
func _hits() -> void:
	await fresh("D00")
	var rester := spawn(1, "IC12")
	d.creatures[rester].resting = true
	var runner := spawn(0, "IC12")
	await settle()
	for i in 240:
		await tick()
		if game.models[rester].clip == "ctapidle": break
	want("a figure rests", game.models[rester].clip == "ctapidle", game.models[rester].clip)
	game._show_hit({"kind": "damage", "target": rester, "amount": 1})
	want("it is hurt where it lies", game.models[rester]._take == "uhit_rest", game.models[rester]._take)
	game.melee._move(runner, [game.models[runner].position + Vector3(3, 0, 0)], true)
	await tick()
	game._show_hit({"kind": "damage", "target": runner, "amount": 1})
	want("a runner keeps its stride", game.models[runner].clip in ["crun", "cwalk"], game.models[runner].clip)
	await settle()
