class_name ELFirstShoreDecor
extends Node3D
## Etherlords II shore pieces on first-game random maps (version 16): quays
## beside the harbors, moored ships, wrecks and flotsam. The generator only
## lists where they stand (the map's "first_decor" metadata); the pieces are
## the installed second game's own models and textures, read from its files
## like the EL2 ship (ELFirstNavalVisuals). Without the second game, or
## with "first_shore_objects" off, harbors keep their built-in pier.
## Version 18 ice uses the first game's own art in either case.
## These pieces have no collision or tooltip and leave routes unchanged.

## The second-game table each listed name is read from.
const ROWS := {"Dock": "AdditionalBuildings", "Ship_01": "TerrObj", "Ship_02": "TerrObj", "Ship_03": "TerrObj",
	"WaterDust_01": "TerrObj", "WaterDust_02": "TerrObj", "WaterDust_03": "TerrObj", "WaterDust_04": "TerrObj", "Barrel": "TerrObj"}
var map: ELAdventureMap
## {model, cell, level}: the fog of its centre cell shows it.
var pieces: Array[Dictionary] = []
## Harbor ids whose quay was drawn: their built-in pier stays away.
var docked: Dictionary = {}

## The second game's files when they hold the quay and every ship piece.
static func source(profile: ELProfile) -> ELProfile:
	if profile == null or profile.id != "el2": return null
	for name: String in ROWS:
		if profile.table(ROWS[name]).get(name, {}).is_empty(): return null
	return profile

## Version 16+ maps can omit a quay where the generator could not fit its
## full four-cell berth. Complete the drawing list on load so existing
## saves work too, without changing the map document or its fingerprint.
static func items(source_map: ELAdventureMap) -> Array:
	if source_map == null or source_map.profile == null or source_map.profile.id != "el1": return []
	var payload: Variant = source_map.get_meta("first_decor", {})
	if not payload is Dictionary or int(payload.get("version", 0)) != 1 or not payload.get("items") is Array: return []
	var ports: Array = source_map.get_meta("first_naval", {}).get("ports", [])
	if ports.is_empty(): return payload.items
	var listed: Array = payload.items
	var assigned := {}
	var occupied := {}
	for item: Variant in listed:
		if not item is Dictionary: continue
		if item.get("kind") == "dock": assigned[int(item.get("port", -1))] = true
		occupied[Vector2i(floori(item.get("x", 0.0)), floori(item.get("y", 0.0)))] = true
	if assigned.size() == ports.size(): return listed
	listed = listed.duplicate()
	# A piece of scenery can stand at the head of a skipped quay.
	# Keep the landing clear and favor the other bank in that case.
	for object: Dictionary in source_map.objects:
		occupied[Vector2i(object.x, object.y)] = true
	for port: Dictionary in ports:
		for cell: Array in [port.land, port.water]:
			occupied[Vector2i(cell[0], cell[1])] = true
	for port: Dictionary in ports:
		if assigned.has(int(port.id)): continue
		var quay := _fit_quay(source_map, port, occupied)
		occupied[Vector2i(floori(quay.x), floori(quay.y))] = true
		listed.append(quay)
	return listed

## Keep the deck alongside the landing. A road may run to the foot of
## the quay. At a map edge or in a narrow channel, shorten the model to
## the available water instead of extending it past the bank.
static func _fit_quay(source_map: ELAdventureMap, port: Dictionary, occupied: Dictionary) -> Dictionary:
	var land := Vector2i(port.land[0], port.land[1])
	var out := Vector2i(port.water[0], port.water[1]) - land
	var across := Vector2i(-out.y, out.x)
	var best := -INF
	var side := 1
	var reach := 1
	var scale_factor := 1.0
	for signum: int in [1, -1]:
		var foot := land + across * signum
		var length := 0
		for n in range(1, 4):
			var cell := foot + out * n
			if occupied.has(cell) or not ELFirstNaval.is_water(source_map, cell): break
			length = n
		# Prefer a free foot and clear water, then the longest berth.
		var score := float(length)
		if length > 0 and not occupied.has(foot): score += 4.0
		if not ELFirstNaval.is_water(source_map, foot): score += 0.5
		if score > best:
			best = score
			side = signum
			reach = maxi(1, length)
			scale_factor = (reach + 1) * 0.25
			# The full deck is nearly two cells wide. Leave space for
			# buildings immediately beside it on a cramped coastline.
			for n in range(reach + 1):
				if occupied.has(foot + out * n + across * side):
					scale_factor = minf(scale_factor, 0.75)
					break
	var at := Vector2(land) + Vector2.ONE * 0.5 + Vector2(out) * (reach * 0.5)
	at += Vector2(across) * side * (1.12 if scale_factor == 1.0 else 0.95)
	return {"kind": "dock", "name": "Dock", "port": int(port.id), "side": side,
		"turn": ELFirstRandomMapV2._decor_turn(out), "x": at.x, "y": at.y, "scale": scale_factor}

static func available(source_map: ELAdventureMap, second: ELProfile) -> bool:
	var listed := items(source_map)
	return not listed.is_empty() and (source(second) != null or listed.any(func(it: Variant) -> bool: return it is Dictionary and it.get("kind") == "ice"))

## Builds each piece from its source. `added` receives each animated
## model (ELAdventureScene._add_animated). Returns the pieces built.
func build(source_map: ELAdventureMap, second: ELProfile, added: Callable = Callable()) -> int:
	map = source_map
	for piece: Dictionary in pieces: piece.model.free()
	pieces.clear()
	docked.clear()
	second = source(second)
	for item: Variant in items(map):
		if not item is Dictionary: continue
		var name := str(item.get("name", ""))
		var ice := name.begins_with("BlueIce_") and str(item.get("kind", "")) == "ice"
		if not ice and (second == null or not ROWS.has(name)): continue
		var profile := map.profile if ice else second
		var row: Dictionary = profile.table("TerrObj" if ice else ROWS[name]).get(name, {})
		if row.is_empty(): continue
		var anim := ELAdventureArt.animated_texture(row)
		var model := ELModel.new()
		model.name = "Shore_%s_%d" % [name, pieces.size()]
		if not model.build(profile, str(row.get("Model", "")), "TerrainObjects/" + str(row.get("TextureName", row.get("Texture", ""))), "",
				"TerrainObjects/" + anim if not anim.is_empty() else ""):
			model.free()
			continue
		var at := Vector2(float(item.get("x", 0.0)), float(item.get("y", 0.0)))
		add_child(model)
		model.position = ELAdventureScene.world_position(at.x - 0.5, at.y - 0.5)
		model.position.y = map.surface_height(at)
		if ice:
			# Consecutive slabs can share an edge. Offset their planes
			# as the adventure scene does for the original ice.
			model.position.y += ELAdventureScene.ice_lift(ceili(at.x) - 1, ceili(at.y) - 1)
		# Turns count clockwise from map north; the models face local +Z.
		model.rotation.y = deg_to_rad(180.0 - float(item.get("turn", 0)))
		if model.clips.has("cidle") and added.is_valid(): added.call(model)
		model.hide()
		if str(item.get("kind", "")) == "dock":
			model.scale = Vector3.ONE * float(item.get("scale", 1.0))
			docked[int(item.get("port", -1))] = int(item.get("side", 1))
		pieces.append({"model": model, "cell": Vector2i(floori(at.x), floori(at.y)), "level": -1, "ice": ice})
	return pieces.size()

## Shows a piece once its centre cell has been explored, dimmed while it is
## only remembered. `dim` is ELAdventureScene._dim_model.
func set_fog(tiles: PackedByteArray, dim: Callable = Callable()) -> void:
	if map == null: return
	var valid := tiles.is_empty() or tiles.size() == map.width * map.height
	for piece: Dictionary in pieces:
		var level := 255
		if valid:
			var cell: Vector2i = piece.cell.clamp(Vector2i.ZERO, Vector2i(map.width - 1, map.height - 1))
			level = 0 if tiles.is_empty() else tiles[cell.y * map.width + cell.x]
		if piece.level == level: continue
		piece.level = level
		var model: ELModel = piece.model
		model.visible = level < 255
		if dim.is_valid(): dim.call(model, 1.0 if level == 0 else ELAdventureScene.FOG_DIM)
