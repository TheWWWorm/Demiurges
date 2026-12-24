extends SceneTree
## The battlefields made of places of Evil Islands, in both host games: every
## one is built and is not its stand-in, its floor is level and free, nothing
## stands between the fighters and any camera of a battle, every thing is whole,
## rests on something and does not show its hollow side, and saves, replays and
## the campaign find their arena. Set up like allods_check.gd:
##   godot --headless --path game --script ../tools/allods_arenas_check.gd
## Add --profile=el1 for one host, --arena=Allods.Ruins for one place. With
## EI_REFERENCE pointing nowhere it checks the stand-ins instead.

const FLOOR := 12.9
const PITCHES := [0.3, 0.45, 0.7, 1.05]
const DISTANCES := [11.0, 24.0, 40.0]
const TURNS := 24
## Share of a thing's visible surface that may be the inside of an open shell.
const HOLLOW := 0.2
## A cloth hung over an edge is one sheet, as it should be.
const SHEETS := ["stst159"]

var args := OS.get_cmdline_user_args()
var checks := 0
var failures := 0
var edition := ""

func want(label: String, got: Variant, expected: Variant = true) -> void:
	checks += 1
	if got == expected: return
	failures += 1
	printerr("FAIL ", edition, " ", label, " GOT ", got, " WANT ", expected)

func option(key: String) -> String:
	for arg in args:
		if arg.begins_with("--" + key + "="): return arg.trim_prefix("--" + key + "=")
	return ""

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var roots: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json"))
	var count := 0
	for host: String in ["el1", "el2"]:
		if not roots is Dictionary or not roots.has(host) or option("profile") not in ["", host]: continue
		edition = host
		var base := ELProfile.new()
		if not base.mount(host, roots[host]):
			printerr("Cannot open ", base.error)
			quit(2)
			return
		count += 1
		var there := ELAllodsArenas.offered(base)
		if there.is_empty(): _without(base)
		else:
			want("places offered", there.size(), ELAllodsArenas.PLACES.size())
			for id: String in there:
				if option("arena") in ["", id]: _place(base, id)
			_campaign(base)
		if option("arena").is_empty(): await _choice(host)
	print(count, " hosts, ", checks, " checks, ", failures, " failures")
	quit(1 if failures > 0 or count == 0 else 0)

## Without the maps a saved arena shows the original one it stands in for.
func _without(base: ELProfile) -> void:
	for id: String in ELAllodsArenas.PLACES:
		want(id + " is known without its map", ELAllodsArenas.known(base, id))
		var stage := ELArena.new()
		root.add_child(stage)
		want(id + " stand-in", stage.build(base, id))
		want(id + " shows", stage.scene_id, ELAllodsArenas.stand_in(id))
		stage.free()

## The Duel screen's arena arrows: through every entry both ways, the game's own
## first and in their old order, named in both languages, and the same with Evil
## Islands switched off.
func _choice(host: String) -> void:
	var before := ELAllodsProfile.settings()
	ELAllodsProfile.remember({"active": null, "enabled": null})
	var view: Node = load("res://scenes/duel.tscn").instantiate()
	view.demo = true
	root.add_child(view)
	for i in 3: await process_frame
	view._choose_game(host)
	view.demo = false
	view._show_front_menu()
	var ui: ELDuelScreen = view.front_menu.duel_ui
	view.front_menu.show_screen("duel")
	for i in 3: await process_frame
	var new_ones := false
	for active: bool in [true, false]:
		ELAllodsProfile.remember({"active": null if active else false})
		var base: ELProfile = view.profiles[host]
		var added := ELAllodsArenas.offered(base)
		ui.refresh_pool()
		if not active:
			want("none offered when switched off", added.size(), 0)
			if new_ones: want("an arena that is gone becomes Random", ui.arena_id(), ELDuelMatch.RANDOM)
		elif not added.is_empty(): new_ones = true
		want("the list is the game's own, then the new", ui.arenas(), ELDuelMatch.arenas(base) + added)
		ui.state().arena = 0
		for step: int in [1, -1]:
			var met: Array[String] = []
			var labels := PackedStringArray()
			for i in ui.arenas().size() + 1:
				met.append(ui.arena_id())
				labels.append(ui.arena_label())
				want("the arena shows its name", ui.menu.labels.DuArena.text, ui.arena_label())
				ui.change_arena(step)
			var order := ui.arenas()
			if step < 0: order.reverse()
			order.push_front(ELDuelMatch.RANDOM)
			want("arrows by %d with Evil Islands %s" % [step, active], met, order)
			want("they end where they began", ui.state().arena, 0)
			if step > 0: print(host, " Evil Islands ", active, ": ", ", ".join(labels))
		if active: ui.state().arena = ui.arenas().size()
	var spoken := TranslationServer.get_locale()
	for id: String in ELAllodsArenas.PLACES:
		for language: String in ["en", "ru"]:
			TranslationServer.set_locale(language)
			want(id + " is named in " + language, ELAllodsArenas.title(id), ELAllodsArenas.PLACES[id].names[1 if language == "ru" else 0])
	TranslationServer.set_locale(spoken)
	ELAllodsProfile.remember({"active": before.get("active"), "enabled": before.get("enabled")})
	view.queue_free()
	await process_frame

func _campaign(base: ELProfile) -> void:
	for chapter: String in ELAllodsArenas.SPOTS:
		for spot: Array in ELAllodsArenas.SPOTS[chapter]:
			want(chapter + " battles at " + str(spot.slice(0, 2)), ELAllodsArenas.on_map(base, chapter, Vector2i(spot[0], spot[1]), "Green.001"), spot[4])
	want("an original map keeps its arena", ELAllodsArenas.on_map(base, "", Vector2i.ZERO, "Ship.001"), "Ship.001")

func _place(base: ELProfile, id: String) -> void:
	var whole := ELArena.new()
	root.add_child(whole)
	want(id + " is built", whole.build(base, id))
	want(id + " is itself", whole.scene_id, id)
	want(id + " errors", whole.errors, [])
	want(id + " has a name", ELAllodsArenas.title(id) != id)
	var level := 0.0
	for x in range(-13, 14):
		for z in range(-13, 14):
			if Vector2(x, z).length() <= FLOOR: level = maxf(level, absf(whole.ground_height(x, z)))
	want(id + " floor is level (%.3f)" % level, level < 0.05)
	for side in 2:
		for index in 8: want("%s place %d of side %d is free" % [id, index, side], whole.clear_spot(_flat(ELMeleePlayback.slot_position(side, index, ELMeleePlayback.Line.HOME, true)), 0.9))
	whole.free()
	# The same place once more with its list of things.
	var stage := ELArena.new()
	stage._profile = base
	stage.scene_id = id
	root.add_child(stage)
	var maker := ELAllodsArenas.new()
	want(id + " things", maker.build(stage, id))
	var things: Array[Dictionary] = []
	for one: Dictionary in maker.standing:
		var body := ArrayMesh.new()
		body.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, one.figure.arrays)
		var box: AABB = one.where * body.get_aabb()
		things.append({"name": "%s at (%.0f, %.0f)" % [one.thing.model, one.where.origin.x, one.where.origin.z], "one": one, "box": box, "shape": body.generate_triangle_mesh(), "back": one.where.affine_inverse()})
	_whole(id, base, maker, things)
	_rests(id, maker, things)
	_dressed(id, maker, things)
	_lamps(id, stage)
	_views(id, stage, things)
	stage.free()

## Everything a place is dressed with by name found room there.
func _dressed(id: String, maker: ELAllodsArenas, things: Array[Dictionary]) -> void:
	var there := things.map(func(entry: Dictionary) -> Dictionary: return entry.one.thing)
	for thing: Dictionary in maker._added():
		if thing.strewn: continue
		want("%s has its %s at %s" % [id, thing.model, thing.at], there.any(func(one: Dictionary) -> bool: return one.kind == "prop" and one.model == thing.model and one.at.is_equal_approx(thing.at)))

## The Compatibility renderer lights a mesh with eight lamps. No piece of the
## land takes more than five, which leaves three for spells.
func _lamps(id: String, stage: ELArena) -> void:
	want(id + " has light at night", stage._window_lamps.size() > 1)
	for name: String in stage._ground.parts:
		var box: AABB = (stage._ground.parts[name] as MeshInstance3D).mesh.get_aabb()
		var count := 0
		for lamp in stage._window_lamps:
			if AABB(lamp.position - Vector3.ONE * lamp.omni_range, Vector3.ONE * lamp.omni_range * 2.0).intersects(box): count += 1
		want("%s %s is lit by few lamps (%d)" % [id, name, count], count <= 5)

static func _flat(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)

func _whole(id: String, base: ELProfile, maker: ELAllodsArenas, things: Array[Dictionary]) -> void:
	var figures: ELArchive = ELAllodsProfile.for_duels(base).packs.EI.figures
	for entry in things:
		var thing: Dictionary = entry.one.thing
		var raw := ELAllodsCampaignScenery.parts_of(figures, thing.model)
		var known := {}
		for link: Array in raw.links:
			want("%s %s: %s hangs on a part that is there" % [id, entry.name, link[0]], str(link[1]).is_empty() or known.has(link[1]))
			known[link[0]] = true
		for part: String in thing.parts: want("%s %s has its %s" % [id, entry.name, part], raw.parts.has(part) and known.has(part))
		# Nothing reaches into the fight.
		var points: PackedVector3Array = entry.one.where * (entry.one.figure.arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		var indices: PackedInt32Array = entry.one.figure.arrays[Mesh.ARRAY_INDEX]
		var near := INF
		for i in range(0, indices.size(), 3):
			for side in 3:
				var from := points[indices[i + side]]
				var to := points[indices[i + (side + 1) % 3]]
				if minf(from.y, to.y) < 6.0: near = minf(near, Geometry2D.get_closest_point_to_segment(Vector2.ZERO, _flat(from), _flat(to)).length())
		want("%s %s stays outside the fight (%.1f)" % [id, entry.name, near], near > FLOOR)

## Every part touches the ground, or something that does.
func _rests(id: String, maker: ELAllodsArenas, things: Array[Dictionary]) -> void:
	var parts: Array[Dictionary] = []
	for entry in things:
		var points: PackedVector3Array = entry.one.where * (entry.one.figure.arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		for piece: Vector2i in entry.one.figure.pieces:
			var box := AABB(points[piece.x], Vector3.ZERO)
			var rests := false
			for i in range(piece.x, piece.x + piece.y):
				box = box.expand(points[i])
				var at := maker._turn.inverse() * Vector3(points[i].x, 0, points[i].z) / maker.SCALE
				if points[i].y < maker._height(maker._middle.x + at.x, maker._middle.y - at.z) + 0.15: rests = true
			parts.append({"name": entry.name, "box": box.grow(0.12), "rests": rests})
	var more := true
	while more:
		more = false
		for part in parts:
			if part.rests: continue
			for other in parts:
				if other.rests and (other.box as AABB).intersects(part.box):
					part.rests = true
					more = true
					break
	for part in parts: want("%s %s rests on something" % [id, part.name], part.rests)

func _views(id: String, stage: ELArena, things: Array[Dictionary]) -> void:
	var target := Vector3(0, 0.6, -0.5)
	var marks: Array[Vector3] = []
	for side in 2:
		marks.append(ELMeleePlayback.hero_position(side) + Vector3.UP * 1.6)
		for index in 6: marks.append(ELMeleePlayback.slot_position(side, index, ELMeleePlayback.Line.HOME, true) + Vector3.UP)
	var hidden := {}
	var hollow := {}
	var ground := ArrayMesh.new()
	for name: String in stage._ground.figures: ground.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, stage._ground.figures[name].arrays)
	var land := ground.generate_triangle_mesh()
	for turn in TURNS:
		for pitch: float in PITCHES:
			for distance: float in DISTANCES:
				var yaw := -0.38 + turn * TAU / TURNS
				var eye := target + Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * distance
				if eye.y < 1.0: continue
				stage.clear_camera_view(eye, target)
				for entry in things:
					if entry.one.node != null and not entry.one.node.visible: continue
					var box: AABB = entry.box
					var from: Vector3 = entry.back * eye
					for mark in marks:
						if box.intersects_segment(eye, mark) == null: continue
						if not (entry.shape as TriangleMesh).intersect_segment(from, entry.back * mark).is_empty(): hidden[entry.name] = "%.2f %.2f %.0f" % [yaw, pitch, distance]
					if turn % 3 != 0 or box.size.length() < 2.0 or str(entry.one.thing.model).begins_with("nafl") or entry.one.thing.model in SHEETS: continue
					var share := _hollow(entry, from, eye, land)
					if share > float(hollow.get(entry.name, [0.0])[0]): hollow[entry.name] = [share, "%.2f %.2f %.0f" % [yaw, pitch, distance]]
	for entry in things:
		want("%s %s does not hide the fight" % [id, entry.name], hidden.get(entry.name, ""), "")
		var worst: Array = hollow.get(entry.name, [0.0, ""])
		want("%s %s is not seen from its hollow side (%.2f from %s)" % [id, entry.name, worst[0], worst[1]], float(worst[0]) < HOLLOW)

## How much of what the eye sees of a thing is the back of its faces.
static func _hollow(entry: Dictionary, eye: Vector3, outside: Vector3, land: TriangleMesh) -> float:
	var points: PackedVector3Array = entry.one.figure.arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = entry.one.figure.arrays[Mesh.ARRAY_INDEX]
	var shape: TriangleMesh = entry.shape
	var seen := 0.0
	var backs := 0.0
	for i in range(0, indices.size(), 3):
		var a := points[indices[i]]
		var b := points[indices[i + 1]]
		var c := points[indices[i + 2]]
		var middle := (a + b + c) / 3.0
		var across := (c - a).cross(b - a)
		var size := absf(across.dot((eye - middle).normalized()))
		if size < 0.05: continue
		var hit := shape.intersect_segment(eye, middle + (middle - eye).normalized() * 0.05)
		if hit.is_empty() or (hit.position as Vector3).distance_to(middle) > 0.06: continue
		var open: Vector3 = entry.one.where * (middle + (eye - middle).normalized() * 0.1)
		if not land.intersect_segment(outside, open).is_empty(): continue
		seen += size
		if across.dot(eye - middle) >= 0.0: continue
		# Cloth and boards are two sheets back to back.
		var ahead := (middle - eye).normalized()
		if shape.intersect_segment(hit.position + ahead * 0.002, hit.position + ahead * 0.1).is_empty() and shape.intersect_segment(hit.position - ahead * 0.002, hit.position - ahead * 0.1).is_empty(): backs += size
	return backs / seen if seen > 1.0 else 0.0
