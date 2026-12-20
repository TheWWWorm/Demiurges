extends SceneTree
## Test actual research screens with the installed first game's assets.
## godot --headless --path game --script ../tools/first_research_layout_check.gd

var problems := {}
var cases := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var profile := ELProfile.new()
	var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json")) if FileAccess.file_exists("user://profiles.json") else null
	if paths is not Dictionary or not paths.has("el1") or not profile.mount("el1", paths.el1):
		print("SKIP: no first-game files configured")
		quit()
		return
	var state := ELAdventureSession.new()
	state.map = ELAdventureMap.new()
	state.map.profile = profile
	for color: String in ELFirstResearchTree.BANNERS:
		state.players[1] = {"color": color}
		ELFirstResearch.configure(state, true)
		var record := ELFirstResearch.data(state, 1)
		var viewport := SubViewport.new()
		viewport.size = Vector2i(1440, 900)
		root.add_child(viewport)
		var view := ELFirstResearchView.new()
		viewport.add_child(view)
		# Include wide and stacked branches, a three-way join and a mixed-tier fork.
		view.selected = {"Blue": "CHCM", "Green": "TRSN", "Red": "ORGD", "Black": "REPR"}[color]
		view.build(state, 1)
		for resolution: Vector2i in [Vector2i(1440, 900), Vector2i(800, 600), Vector2i(1024, 768), Vector2i(1280, 720), Vector2i(2560, 1080), Vector2i(3840, 2160)]:
			viewport.size = resolution
			for i in 4: await process_frame
			_check(view, (view.size * view.scale).distance_to(Vector2(resolution)) < 1, color + " did not resize")
			var screen := Rect2(Vector2.ZERO, Vector2(resolution))
			var buy := view._action.get_child(0) as Button
			_check(view, buy != null and buy.is_visible_in_tree() and screen.encloses(buy.get_global_rect()), color + " purchase button clipped")
			_check(view, screen.encloses(view._canvas.get_global_rect()), color + " tree clipped")
			# One fresh tree, then one with a repeat price under every icon.
			var fresh: Array = record.learned
			_geometry(view)
			record.learned = view._cells.keys()
			view.refresh()
			_geometry(view)
			record.learned = fresh
			view.refresh()
		viewport.queue_free()
		await process_frame
	state.close()
	for message: String in problems: print("FAIL: ", message, " at ", problems[message])
	print("RESEARCH LAYOUT: %d cases, %d failure(s)" % [cases, problems.size()])
	quit(0 if problems.is_empty() else 1)

func _check(view: ELFirstResearchView, ok: bool, message: String) -> void:
	if not ok: problems[message] = view.get_viewport().size

func _centered(view: ELFirstResearchView, code: String, peers: Array) -> void:
	if peers.size() < 2: return
	var left := INF
	var right := -INF
	for peer: String in peers:
		var x := view._picture(view._cells[peer]).get_center().x
		left = minf(left, x)
		right = maxf(right, x)
	var center := view._picture(view._cells[code]).get_center().x
	_check(view, absf(center - (left + right) * 0.5) <= 0.51, code + " off center")

func _geometry(view: ELFirstResearchView) -> void:
	cases += 1
	var tiles := {}
	var expected := {}
	for banner: Dictionary in ELFirstResearch.banners(view.state, view.player):
		for at: Dictionary in banner.spells.values():
			var code: String = at.code
			_check(view, view._cells.has(code), code + " missing")
			if not view._cells.has(code): continue
			var slot := view._picture(view._cells[code])
			var tier: Rect2 = view._tiers[at.layer]
			var bounds := Rect2(view._cloths[at.banner].position.x, tier.position.y, view._cloths[at.banner].size.x, tier.size.y)
			_check(view, view._at(slot.get_center()) == code, code + " not selectable")
			var copies: int = view._facts[code].copies
			if copies > 0 and copies < ELFirstResearch.COPIES: slot.size.y += ELFirstResearchView.PRICE_HEIGHT
			_check(view, bounds.encloses(slot), code + " outside its tier")
			for other: String in tiles:
				_check(view, not slot.intersects(tiles[other]), code + " overlaps " + other)
			tiles[code] = slot
			_centered(view, code, at.parents)
			_centered(view, code, at.children)
			for parent: String in at.parents: expected[[parent, code]] = true
	# All paths must run up, clear of other cards and unrelated paths.
	var segments: Array[Dictionary] = []
	for line in view._links:
		var edge: String = line.source + "->" + line.target
		_check(view, expected.erase([line.source, line.target]), edge + " unexpected")
		var path: PackedVector2Array = line.path
		_check(view, path[0].y > path[-1].y, edge + " reversed")
		for i in range(1, path.size()):
			var rect := Rect2(path[i - 1], path[i] - path[i - 1]).abs().grow(1)
			for code: String in tiles:
				_check(view, not rect.intersects(tiles[code]), edge + " touches " + code)
			for other in segments:
				if other.source == line.source or other.target == line.target: continue
				_check(view, not rect.intersects(other.rect), edge + " crosses " + other.edge)
			segments.append({"source": line.source, "target": line.target, "rect": rect, "edge": edge})
	_check(view, expected.is_empty(), "Missing lines " + str(expected.keys()))
