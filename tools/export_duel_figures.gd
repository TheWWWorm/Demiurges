extends SceneTree
## Renders every Etherlords II duel creature as animated sprite sheets for a
## standalone duel board (the Discord duel app): the creature's own model and
## skins, seen as the battle's standing view sees a figure at home, once on
## the foe's side and once on one's own, on a transparent background.
##
##   godot --path game --script ../tools/export_duel_figures.gd -- \
##       --out=<folder> [--el2=<game folder>] [--only=CODE,CODE] [--shard=I/N]
##
## Needs rendering, so do not pass --headless. Writes, per creature:
##   <out>/<CODE>-front.webp and <out>/<CODE>-back.webp: one row per clip
##     (idle, attack, hit, death, and rest, tap, untap where the model has them), FRAMES cells per row, all cells the same size;
##   <out>/<CODE>.json: {cell: [w, h], anchor: [x, y] (the feet, in cell pixels),
##     density (cell pixels per world unit), clips: {idle: {row, frames, fps,
##     loop, impact (attack: the frame the blow lands, or -1)}}}.
## Every creature is drawn at the same density, so a rat stays smaller than a
## dragon, and its feet sit at the anchor in every cell.

## Output pixels per world unit; frames are drawn SUPER times larger and shrunk.
const DENSITY := 52.0
const SUPER := 2
const CANVAS := 1280
## The battle's standing view (the first authored Default camera) looks down
## this steeply; export_duel_arenas.gd prints it.
const PITCH := 0.405
## The camera's turn from a figure standing at home, facing the arena's centre:
## the foe's figures show their front ("front"), one's own their back ("back").
const YAW_FRONT := 0.704
const YAW_BACK := -2.438
const FRAMES := 8
## Clip name in the model, and whether it loops.
## Resting creatures (tapped, or summoned this turn) stand in their resting
## idle, reached by lying down and left by getting up (view.gd _turn_figure).
const CLIPS := [["idle", "cidle", true], ["attack", "uattack", false], ["hit", "uhit", false], ["death", "udeath", false],
	["rest", "ctapidle", true], ["tap", "utap", false], ["untap", "uuntap", false]]
## A hero's clips: its three cast gestures (view.gd _cast_gesture) besides.
const HERO_CLIPS := [["idle", "cidle", true], ["summon", "usummon", false], ["enchant", "uenchantment", false], ["instant", "uinstant", false],
	["attack", "uattack", false], ["hit", "uhit", false], ["death", "udeath", false]]
## Heroes stand facing straight across (view.gd _facing), so the camera
## turns from them by these; and the second game draws hero figures half as
## large again (view.gd hero_figure_scale).
const HERO_YAW_FRONT := 0.369
const HERO_YAW_BACK := -2.773
const HERO_SCALE := 1.5
## Cropping looks at a copy shrunk this many times, where alpha under
## ALPHA_FLOOR counts as empty (faint particle wisps would widen every cell).
const PROBE := 8
const ALPHA_FLOOR := 0.12

var profile := ELProfile.new()

func _arg(name: String, fallback := "") -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--" + name + "="): return arg.substr(name.length() + 3)
	return fallback

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var folder := _arg("el2")
	if folder.is_empty() and FileAccess.file_exists("user://profiles.json"):
		var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json"))
		if saved is Dictionary: folder = String(saved.get("el2", ""))
	var out := _arg("out")
	if folder.is_empty() or out.is_empty() or not profile.mount("el2", folder):
		printerr("Pass --out=<folder> and --el2=<Etherlords II folder>")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(out)
	var codes: Array = []
	var only := _arg("only")
	if not only.is_empty(): codes.assign(only.split(","))
	else:
		# Every creature a duel can bring out: deck cards, and the creatures
		# spells summon (Maggot, Huntress, the Pale creatures...).
		for code: String in profile.table("CombatSpells"):
			if profile.table("CombatCreatures").has(code): codes.append(code)
		codes.sort()
	var heroes := _arg("heroes")
	if not heroes.is_empty():
		await _heroes(heroes, out)
		quit()
		return
	var shard := _arg("shard")
	if not shard.is_empty():
		var index := int(shard.get_slice("/", 0))
		var count := int(shard.get_slice("/", 1))
		codes = codes.filter(func(code: String) -> bool: return codes.find(code) % count == index)
	var done := 0
	for code: String in codes:
		if await _figure(code, out): done += 1
		else: printerr("export_duel_figures: no model for ", code)
	print("export_duel_figures: %d of %d creatures -> %s" % [done, codes.size(), out])
	quit()

## Renders the hero figures of every template a heroes index names
## (export_duel_art.gd's heroes.json): one figure per distinct look, H<n>,
## and <out>/heroes.json {template: figure}.
func _heroes(index_path: String, out: String) -> void:
	var index: Variant = JSON.parse_string(FileAccess.get_file_as_string(index_path))
	if not index is Dictionary:
		printerr("export_duel_figures: cannot read ", index_path)
		return
	var templates := {}
	for code: String in index.get("templates", {}): templates[code] = true
	for faction: Dictionary in index.get("factions", {}).values(): templates[String(faction.get("hero", ""))] = true
	var table := profile.table("HeroTemplates")
	var looks := {}
	var figures := {}
	for code: String in templates:
		var row: Dictionary = table.get(code, {})
		if row.is_empty() or String(row.get("Model", "")).is_empty(): continue
		var look := "%s|%s|%s" % [row.get("Model", ""), row.get("Texture", ""), row.get("Texture2", "")]
		if not looks.has(look):
			var key := "H%d" % looks.size()
			var view := ELWikiPreview.stage_hero(profile, code, Vector2i(CANVAS, CANVAS), true)
			looks[look] = key if view != null and await _figure(key, out, view, HERO_CLIPS, HERO_YAW_FRONT, HERO_YAW_BACK, HERO_SCALE) else ""
		if not String(looks[look]).is_empty(): figures[code] = looks[look]
	var file := FileAccess.open(out.path_join("heroes.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(figures))
	file.close()
	print("export_duel_figures: %d hero looks for %d templates -> %s" % [looks.size(), figures.size(), out])

## Renders one creature (or, given `view`, one staged hero); false when it has no model.
func _figure(code: String, out: String, view: SubViewport = null, clips: Array = CLIPS, yaw_front := YAW_FRONT, yaw_back := YAW_BACK, enlarge := 1.0) -> bool:
	if view == null: view = ELWikiPreview.stage(profile, code, Vector2i(CANVAS, CANVAS), true)
	if view == null: return false
	for node: Node in view.get_children():
		if node is WorldEnvironment: (node as WorldEnvironment).environment.background_mode = Environment.BG_CLEAR_COLOR
	root.add_child(view)
	var figure: ELModel = view.get_node("Model")
	figure.scale *= enlarge
	var pivot: Node3D = view.get_node("Pivot")
	var eye: Camera3D = pivot.get_node("Camera")
	eye.projection = Camera3D.PROJECTION_ORTHOGONAL
	eye.size = CANVAS / (DENSITY * SUPER)
	eye.near = 0.1
	eye.far = 400.0
	eye.position = Vector3(0, 0, 100)
	# Let the skins, particles and idle clip settle.
	for i in 10: await process_frame
	# The canvas centre looks at a point over the feet, so tall figures fit.
	var box := ELWikiPreview.envelope(figure)
	pivot.position = Vector3(0, box.get_center().y, 0)
	var shots := {}
	var meta := {}
	for facing: String in ["front", "back"]:
		pivot.rotation = Vector3(-PITCH, yaw_front if facing == "front" else yaw_back, 0)
		for i in 2: await process_frame
		var anchor := eye.unproject_position(Vector3.ZERO)
		meta["anchor_" + facing] = anchor
		for clip: Array in clips:
			if not figure.has_clip(clip[1]) or not figure.play(clip[1]): continue
			figure.playing = false
			var length := maxi(1, figure.clip_frames() - 1)
			if not meta.has(clip[0]):
				var record: Dictionary = figure.timing.get(clip[1], {})
				var impact := int(record.get("impact", -1))
				var seconds := figure.clip_seconds(clip[1])
				if seconds <= 0.0: seconds = length / 30.0
				meta[clip[0]] = {"frames": FRAMES, "fps": snappedf(FRAMES / maxf(seconds, 0.1), 0.01), "loop": clip[2],
					"impact": roundi(float(impact) / length * (FRAMES - 1)) if impact >= 0 and clip[0] == "attack" else -1}
			for f in FRAMES:
				# Looping clips leave out their last frame (it repeats the first).
				var at := float(f) / (FRAMES if clip[2] else FRAMES - 1) * length
				figure.apply_frame(at)
				for i in 2: await process_frame
				shots["%s/%s/%d" % [facing, clip[0], f]] = view.get_texture().get_image()
	figure.play("cidle")
	view.queue_free()
	if shots.is_empty(): return false
	# One crop for every frame of both facings: the union of what was drawn.
	var crop := Rect2i()
	var first := true
	for image: Image in shots.values():
		var used := _solid_rect(image)
		if used.size == Vector2i.ZERO: continue
		crop = used if first else crop.merge(used)
		first = false
	if first: return false
	crop = crop.grow(SUPER * 2).intersection(Rect2i(0, 0, CANVAS, CANVAS))
	var cell := Vector2i(ceili(crop.size.x / float(SUPER)), ceili(crop.size.y / float(SUPER)))
	var rows: Array = []
	for clip: Array in clips:
		if meta.has(clip[0]): rows.append(clip[0])
	var info := {"cell": [cell.x, cell.y], "density": DENSITY, "clips": {}, "anchor": {}}
	for row: int in rows.size():
		var clip_info: Dictionary = meta[rows[row]].duplicate()
		clip_info["row"] = row
		info.clips[rows[row]] = clip_info
	for facing: String in ["front", "back"]:
		var sheet := Image.create(cell.x * FRAMES, cell.y * rows.size(), false, Image.FORMAT_RGBA8)
		for row: int in rows.size():
			for f in FRAMES:
				var shot: Image = shots.get("%s/%s/%d" % [facing, rows[row], f])
				if shot == null: continue
				var piece := shot.get_region(crop)
				piece.resize(cell.x, cell.y, Image.INTERPOLATE_LANCZOS)
				sheet.blit_rect(piece, Rect2i(Vector2i.ZERO, cell), Vector2i(f * cell.x, row * cell.y))
		sheet.save_webp(out.path_join("%s-%s.webp" % [code, facing]), false, 0.66)
		var anchor: Vector2 = meta["anchor_" + facing]
		info.anchor[facing] = [roundi((anchor.x - crop.position.x) / SUPER), roundi((anchor.y - crop.position.y) / SUPER)]
	var file := FileAccess.open(out.path_join(code + ".json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(info))
	return true

## The box around the clearly drawn pixels of `image` (alpha over ALPHA_FLOOR),
## found on a shrunk copy and widened back by one probe cell.
func _solid_rect(image: Image) -> Rect2i:
	var probe := image.duplicate() as Image
	probe.resize(CANVAS / PROBE, CANVAS / PROBE, Image.INTERPOLATE_BILINEAR)
	var low := Vector2i(CANVAS, CANVAS)
	var high := Vector2i(-1, -1)
	for y in probe.get_height():
		for x in probe.get_width():
			if probe.get_pixel(x, y).a > ALPHA_FLOOR:
				low = Vector2i(mini(low.x, x), mini(low.y, y))
				high = Vector2i(maxi(high.x, x), maxi(high.y, y))
	if high.x < 0: return Rect2i()
	return Rect2i(low * PROBE, (high - low + Vector2i.ONE) * PROBE).grow(PROBE).intersection(Rect2i(0, 0, CANVAS, CANVAS))
