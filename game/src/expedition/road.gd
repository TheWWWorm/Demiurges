class_name ELExpeditionRoad
extends Control
## The act's route: a dotted line across the act's own map, from the left up
## to the gate its guardian holds. Rooms are medallions on it. A round
## one is a fight and shows who waits there once it is within reach; a
## six-sided one is not. Picking a room only selects it.

signal picked(id: String)

const MEDAL := 56.0
const GUARDIAN := 84.0
## Each act's map, and where on it the guardian's gate stands.
const PAINTINGS := [
	["res://assets/expedition/map-1.webp", Vector2(0.604, 0.150)],
	["res://assets/expedition/map-2.webp", Vector2(0.612, 0.145)],
	["res://assets/expedition/map-3.webp", Vector2(0.604, 0.150)],
]

var profile: ELProfile
var run: ELExpeditionRun
var russian := false
var selected := ""
var open: Array = []
var _points := {}
var _rows: Array = []
var _time := 0.0

const RETURNING := Color("ff5a48")

static func painting(act: int) -> Array: return PAINTINGS[clampi(act - 1, 0, 2)]

## Where the painting lies on a canvas of `space` so its castle gate stands
## over the end of the road and no edge shows.
static func painting_rect(act: int, space: Vector2, compact: bool) -> Rect2:
	var gate: Vector2 = painting(act)[1]
	var end := space.x * (0.88 if compact else 0.64)
	var top := 40.0
	var wide := maxf(end / gate.x, (space.x - end) / (1.0 - gate.x))
	wide = maxf(wide, (space.y - top) * 1.5)
	return Rect2(end - gate.x * wide, top, wide, wide / 1.5)

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func show_run(source: ELProfile, active: ELExpeditionRun, in_russian: bool, reachable: Array, chosen: String, guardian_point: Vector2) -> void:
	profile = source
	run = active
	russian = in_russian
	open = reachable
	selected = chosen
	_rows = active.route()
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_place(guardian_point)
	for line: Array in _rows:
		for room: Dictionary in line:
			var medal := Medal.new()
			medal.road = self
			medal.room = room
			medal.name = "Room_" + str(room.id)
			var side := GUARDIAN if room.kind == "boss" else MEDAL
			medal.size = Vector2(side, side)
			medal.position = _points[room.id] - medal.size * 0.5
			medal.reachable = room.id in open
			medal.passed = room.id in run.visited
			medal.current = room.id == run.current
			var foe := {}
			medal.returning = run.building() and run.returns_at(room.id)
			# Whoever ended the last journey is known from afar.
			if room.kind == "boss" or medal.reachable or medal.passed or medal.returning: foe = run.opponent_at(room.id)
			medal.face = ELExpeditionLook.foe_face(profile, foe) if not foe.is_empty() else null
			medal.foe = str(foe.get("title", ""))
			medal.named = ELExpeditionPastSelf.is_one(foe)
			medal.detour = medal.reachable and run.evolved() and run.is_detour(room.id)
			var floor_now := 0
			for earlier: Array in _rows:
				for place: Dictionary in earlier:
					if place.id == run.current: floor_now = int(place.floor)
			medal.missed = not medal.passed and not medal.reachable and int(room.floor) <= floor_now
			medal.focus_mode = Control.FOCUS_ALL if medal.reachable or room.kind == "boss" else Control.FOCUS_NONE
			medal.accessibility_name = medal.caption() + (" · " + medal.foe if not medal.foe.is_empty() and medal.foe != medal.caption() else "")
			medal.pressed.connect(func(): picked.emit(str(room.id)))
			add_child(medal)
	queue_redraw()

func select(id: String) -> void:
	selected = id
	queue_redraw()
	for child: Node in get_children(): (child as Control).queue_redraw()

func medal_of(id: String) -> Button: return get_node_or_null("Room_" + id) as Button

func _place(end: Vector2) -> void:
	_points.clear()
	var start := Vector2(size.x * 0.115, size.y * 0.70)
	var steps := maxi(1, _rows.size() - 1)
	for index in _rows.size():
		var line: Array = _rows[index]
		var along := float(index) / steps
		# The road rises slowly, then climbs the castle's hill.
		var middle := Vector2(lerpf(start.x, end.x, along), lerpf(start.y, end.y + 28.0, along * (0.72 + 0.28 * along)))
		var spread := lerpf(size.y * 0.225, size.y * 0.185, along)
		# A room's name hangs under it, and must not slip off the map.
		middle.y = minf(middle.y, size.y - 64.0 - (line.size() - 1) * 0.5 * spread)
		for column in line.size():
			var room: Dictionary = line[column]
			var noise := (hash(str(room.id) + str(run.seed_value)) % 1000) / 1000.0 - 0.5
			var at := middle + Vector2(noise * 14.0, (column - (line.size() - 1) * 0.5) * spread + noise * 12.0)
			_points[room.id] = end if room.kind == "boss" else at

func start_point() -> Vector2: return Vector2(size.x * 0.03, size.y * 0.70)

func _curve(from: Vector2, to: Vector2) -> PackedVector2Array:
	var pull := Vector2((to.x - from.x) * 0.45, 0)
	var points := PackedVector2Array()
	for step in 25: points.append(from.bezier_interpolate(from + pull, to - pull, to, step / 24.0))
	return points

func _process(delta: float) -> void:
	if not is_visible_in_tree() or open.is_empty(): return
	_time += delta
	queue_redraw()

func _draw() -> void:
	if run == null or _points.is_empty(): return
	var links := []
	if not _rows.is_empty():
		for room: Dictionary in _rows[0]:
			var first: bool = not run.visited.is_empty() and run.visited[0] == room.id
			links.append([start_point(), _points[room.id], "gone" if first else ("open" if room.id in open else "missed")])
	for line: Array in _rows:
		for room: Dictionary in line:
			for next: String in room.get("next", []):
				if not _points.has(next): continue
				var at := run.visited.find(room.id)
				var state := "ahead"
				if at >= 0 and at + 1 < run.visited.size() and run.visited[at + 1] == next: state = "gone"
				elif room.id == run.current and next in open: state = "open"
				elif at >= 0 or _missed(room): state = "missed"
				links.append([_points[room.id], _points[next], state])
	if run.evolved() and _points.has(run.current):
		for id: String in open:
			if run.is_detour(id): links.append([_points[run.current], _points[id], "detour"])
	# The first game's campaign maps mark a journey with a row of ink dots.
	for link: Array in links:
		var points := _curve(link[0], link[1])
		match link[2]:
			"gone": _dots(points, Color("f0bd5a"), 5.0, 0.0)
			"open": _dots(points, Color("ffe9b8"), 5.0, 1.6)
			"detour": _dots(points, Color("8fe6da"), 4.5, 1.2)
			"ahead": _dots(points, Color("3a2620"), 4.2, 0.0)
			"missed": _dots(points, Color("3a262059"), 3.2, 0.0)
	draw_circle(start_point(), 9.0, Color("000000b0"), true, -1.0, true)
	draw_circle(start_point(), 6.0, ELExpeditionLook.GOLD, true, -1.0, true)

func _missed(room: Dictionary) -> bool:
	var medal := get_node_or_null("Room_" + str(room.id)) as Medal
	return medal != null and medal.missed

## Dots along a line; `swell` sends a slow wave of larger ones along it.
func _dots(points: PackedVector2Array, ink: Color, radius: float, swell: float) -> void:
	var length := 0.0
	for index in points.size() - 1: length += points[index].distance_to(points[index + 1])
	var count := maxi(1, roundi(length / 15.0))
	var step := length / count
	var ahead := step * 0.5
	var bright := ink.get_luminance() > 0.4
	var walked := 0.0
	for index in points.size() - 1:
		var part := points[index].distance_to(points[index + 1])
		while ahead <= walked + part and part > 0.0:
			var at := points[index].lerp(points[index + 1], (ahead - walked) / part)
			var size_now := radius + swell * maxf(0.0, sin(ahead * 0.045 - _time * 3.0))
			if bright: draw_circle(at, size_now + 2.0, Color("2a1a12e0"), true, -1.0, true)
			draw_circle(at, size_now, ink, true, -1.0, true)
			ahead += step
		walked += part

## One room on the road.
class Medal extends Button:
	var road: ELExpeditionRoad
	var room := {}
	var face: Texture2D
	var foe := ""
	## A player's hero holds the gate: the map says whose.
	var named := false
	var reachable := false
	var passed := false
	var missed := false
	var current := false
	var detour := false
	var returning := false
	var _beat := 0.0

	func _init() -> void:
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for state: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			add_theme_stylebox_override(state, StyleBoxEmpty.new())

	func _ready() -> void:
		for event: Signal in [mouse_entered, mouse_exited, focus_entered, focus_exited]: event.connect(queue_redraw)
		set_process(reachable)

	func _process(delta: float) -> void:
		_beat += delta
		queue_redraw()

	func caption() -> String:
		if returning: return "Вернувшийся враг" if road.russian else "Returning enemy"
		if named and not foe.is_empty(): return foe
		var kind: Array = ELExpeditionPresenter.KIND.get(room.kind, [room.kind, room.kind])
		return kind[int(road.russian)]

	func _has_point(point: Vector2) -> bool: return point.distance_to(size * 0.5) <= size.x * 0.5 + 6.0

	func _outline(radius: float) -> PackedVector2Array:
		var points := PackedVector2Array()
		if room.kind in ["fight", "boss"]:
			for index in 48: points.append(size * 0.5 + Vector2.from_angle(TAU * index / 48.0) * radius)
		elif room.kind == "elite":
			for index in 16: points.append(size * 0.5 + Vector2.from_angle(TAU * index / 16.0 - PI * 0.5) * radius * (1.14 if index % 2 == 0 else 0.93))
		else:
			for index in 6: points.append(size * 0.5 + Vector2.from_angle(TAU * index / 6.0 - PI * 0.5) * radius * 1.06)
		return points

	func _draw() -> void:
		var middle := size * 0.5
		var radius := size.x * 0.5 - 3.0
		var kind := str(room.kind)
		var ink: Color = ELExpeditionLook.ROOM.get(kind, ELExpeditionLook.GOLD)
		var chosen := road.selected == str(room.id)
		var lit := is_hovered() or has_focus(true)
		var bright := reachable or passed or kind == "boss" or returning
		var fade := 0.42 if missed else (1.0 if bright or lit else 0.82)
		if reachable:
			var swell := 0.5 + 0.5 * sin(_beat * 3.2)
			for ring in 4: draw_circle(middle, radius + 5.0 + ring * 3.5 + swell * 2.0, Color(1.0, 0.83, 0.45, 0.13 - ring * 0.025), true, -1.0, true)
		draw_circle(middle + Vector2(0, 4), radius + 3.0, Color(0, 0, 0, 0.42 * fade), true, -1.0, true)
		draw_colored_polygon(_outline(radius), Color(Color("14171a") if not passed else Color("3a2d17"), fade))
		var pictured := false
		if face != null and not missed:
			pictured = ELExpeditionLook.draw_face(self, face, middle, radius - 3.0, Color(1, 1, 1, 1) if not passed or current else Color(0.55, 0.5, 0.42))
		if not pictured: ELExpeditionLook.draw_icon(self, kind, middle, radius * 0.74, Color(1, 1, 1, fade) if bright or lit else Color(0.78, 0.75, 0.70, fade))
		var rim := _outline(radius)
		rim.append(rim[0])
		draw_polyline(rim, Color(ink if reachable or kind == "boss" else (ELExpeditionLook.GOLD if passed else Color("7f6f54")), fade), 3.5 if reachable or kind == "boss" else 2.0, true)
		if returning and not missed and not passed:
			# A broken red ring: this one has a score with the hero.
			for part in 6: draw_arc(middle, radius + 7.0, TAU * part / 6.0 + 0.12, TAU * (part + 1) / 6.0 - 0.12, 10, ELExpeditionRoad.RETURNING, 4.0, true)
		if chosen or lit:
			var outer := _outline(radius + 5.0)
			outer.append(outer[0])
			draw_polyline(outer, Color("fff4d6") if chosen else ELExpeditionLook.GOLD, 3.5 if chosen else 2.0, true)
		if passed and not current:
			var tick := middle + Vector2(radius * 0.68, radius * 0.62)
			draw_circle(tick, 9.0, Color("1d1609"), true, -1.0, true)
			draw_circle(tick, 7.5, ELExpeditionLook.GOLD, true, -1.0, true)
			draw_polyline(PackedVector2Array([tick + Vector2(-3.6, 0), tick + Vector2(-1, 3), tick + Vector2(4, -3.4)]), Color("1d1609"), 2.0, true)
		elif pictured and kind != "boss":
			# The kind of fight stays readable under a portrait.
			var badge := middle + Vector2(radius * 0.70, -radius * 0.66)
			draw_circle(badge, 11.0, Color("0f0d0a"), true, -1.0, true)
			draw_arc(badge, 11.0, 0, TAU, 24, ink, 1.5, true)
			ELExpeditionLook.draw_icon(self, kind, badge, 9.5)
		elif kind == "boss" and pictured:
			var crown := Vector2(middle.x, middle.y - radius - 6.0)
			ELExpeditionLook.draw_icon(self, "boss", crown, 15.0)
		if current:
			var token := middle + Vector2(-radius * 0.72, -radius * 0.72)
			draw_circle(token, 19.0, Color("0f0d0a"), true, -1.0, true)
			var hero := ELExpeditionLook.hero_face(road.profile, ELDuelPresets.default_template(road.profile, str(road.run.preset.get("faction", ""))))
			if hero == null or not ELExpeditionLook.draw_face(self, hero, token, 17.0): draw_circle(token, 8.0, ELExpeditionLook.GOLD, true, -1.0, true)
			draw_arc(token, 17.5, 0, TAU, 32, Color("ffe2a0"), 2.5, true)
		if missed: return
		var old := returning and not passed
		var text := caption()
		if detour: text = ("Обход · " if road.russian else "Detour · ") + text
		var font := get_theme_font("font", "Label")
		var points := 14 if reachable or kind == "boss" else 13
		var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x
		var plate := Rect2(middle.x - wide * 0.5 - 6, size.y + 3, wide + 12, 19)
		draw_style_box(ELExpeditionLook.plate(Color(0.05, 0.05, 0.045, 0.80), Color.TRANSPARENT, 0.0, 0, 4), plate)
		draw_string(font, plate.position + Vector2(6, 14), text, HORIZONTAL_ALIGNMENT_LEFT, -1, points, ELExpeditionRoad.RETURNING.lightened(0.35) if old else Color("fff0cf") if reachable or chosen else ELExpeditionLook.MUTED)

## The rooms of a journey in one line, for the journal and the result.
class Trail extends Control:
	var rooms: Array = []
	var ended := false

	func _draw() -> void:
		var step := minf(54.0, size.x / maxf(1.0, rooms.size()))
		for index in rooms.size():
			var at := Vector2(20 + index * step, size.y * 0.5)
			if index > 0: draw_line(at - Vector2(step - 16, 0), at - Vector2(16, 0), ELExpeditionLook.GOLD, 2.0, true)
			var ink: Color = ELExpeditionLook.ROOM.get(rooms[index].kind, ELExpeditionLook.GOLD)
			var last := ended and index == rooms.size() - 1
			draw_circle(at, 16.0, Color("14171a"), true, -1.0, true)
			draw_arc(at, 16.0, 0, TAU, 32, ELExpeditionLook.LIFE if last else ink, 3.0 if last else 1.5, true)
			ELExpeditionLook.draw_icon(self, str(rooms[index].kind), at, 13.0)
