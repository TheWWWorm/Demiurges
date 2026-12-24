extends RefCounted
## Only the island duel uses this spread. Keep the host's two opening homes.
## Leave room between the first four summons. Fill the outer tips,
## then the space behind the leader and the gaps on the flanks.
## Never move an existing model to make room for a new one. The two sides
## share one set of marks reflected through the centre, also in hot seat.
## Each pair gives distance down the field and lateral distance on either side.
const HOME := [Vector2.ZERO, Vector2(7.24, 5.97), Vector2(6.5, 8.18), Vector2(8.8, 0.94), Vector2(7.68, 4.31)]
const FRONT := [Vector2(3.4, 2.94), Vector2(4.76, 5.86), Vector2(3.85, 8.15), Vector2(3.35, 1.3), Vector2(3.66, 3.98)]

static func place(side: int, index: int, attacking: bool) -> Vector3:
	var p: Vector2 = FRONT[index >> 1] if attacking else HOME[index >> 1]
	var mark := Vector3(p.x, 0.0, p.y if index % 2 == 0 else -p.y)
	return -mark if side == 0 else mark

## Island rigs put the soul marker inside the chest. On the original
## heroes and Mantises that marker is at ground level, by the feet.
static func torso(model: ELModel) -> Vector3:
	var body: MeshInstance3D = model.parts.get("body")
	if body != null and body.mesh != null and body.is_visible_in_tree():
		return body.global_transform * model.posed_part_bounds("body").get_center()
	return model.parts.soul.global_position if model.parts.has("soul") else model.global_position

## Keep each native readout together. The same offset applies to drawing
## and icon hits. Leave an unobstructed label exactly on its marker.
static func separate(figures: Array, symbols: ELCombatSymbols, models: Dictionary) -> void:
	var camera := symbols.camera
	if figures.size() < 4 or not is_instance_valid(camera) or not camera.is_inside_tree(): return
	var occupied: Array[Rect2] = []
	var rows: Array[Dictionary] = []
	for figure: Dictionary in figures:
		if camera.is_position_behind(figure.top): continue
		var model: ELModel = models.get(figure.id)
		if model != null:
			var at := camera.unproject_position(torso(model))
			# Include a few pixels of travel between the label pass and
			# the next wingbeat, even when running at a low frame rate.
			occupied.append(Rect2(at - Vector2(15, 17), Vector2(30, 34)))
		var box := symbols.figure_rect(figure)
		if box.has_area(): rows.append({"figure":figure, "box":box})
	var body_count := occupied.size()
	# Start at the foot of the screen and keep each label over its owner.
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.box.position.y > b.box.position.y)
	for row: Dictionary in rows:
		var box: Rect2 = row.box
		var shift := _clearance(box, occupied, body_count)
		if not shift.is_zero_approx():
			row.figure.label_offset = shift
			box.position += shift
		occupied.append(box.grow(2.0))

## Keep a readout over its own figure. A neighbour directly above may
## need a small downward shift or a sidestep instead of a large lift.
static func _clearance(box: Rect2, obstacles: Array[Rect2], body_count: int) -> Vector2:
	var best := Vector2.ZERO
	var cost := INF
	var step := clampf(box.size.x * 0.4, 14.0, 22.0)
	for column in [0, -1, 1, -2, 2]:
		var move := step * float(column)
		if absf(move) * 1.3 >= cost: break
		for sign_y in [-1, 1]:
			var test := box
			test.position.x += move
			var clear := false
			for i in 4:
				var previous := test.position.y
				for other: Rect2 in obstacles:
					if test.intersects(other):
						test.position.y = other.position.y - box.size.y - 0.5 if sign_y < 0 else other.end.y
				if is_equal_approx(previous, test.position.y):
					clear = true
					break
			if not clear or test.position.y < 2.0: continue
			var delta := test.position - box.position
			if delta.is_zero_approx(): return Vector2.ZERO
			if delta.y < -maxf(44.0, box.size.y * 1.5) or delta.y > 24.0: continue
			var score := absf(move) * 1.3 + absf(delta.y)
			if score < cost:
				cost = score
				best = delta
	if is_inf(cost) and body_count > 0:
		# In a packed row relax the allowance for motion before putting
		# a label on a torso. Keep the full spacing between readouts.
		var tight := obstacles.duplicate()
		for i in body_count: tight[i] = tight[i].grow(-5.0)
		return _clearance(box, tight, 0)
	return best
