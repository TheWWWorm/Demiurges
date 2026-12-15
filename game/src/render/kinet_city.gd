extends RefCounted
## A Kinet crossroads. All art comes from the mounted edition. Batch the
## new masonry by material within each independently removable facade.
const HALL_OFFSET := Vector3(0,0,-2.6)

enum { WALL, TILE, FLOOR, TIMBER, TRIM, DOOR, GLASS, SLATE, FLAG, IRON, PLINTH, COBALT, DIM, MEDIUM, LANTERN }
var _stage: ELArena
var _materials: Array[ShaderMaterial] = []
var _batch := {}

func build(stage: ELArena) -> void:
	_stage = stage
	var profile := stage._profile
	var castle := ELTexture.uncompressed(profile.texture("TerrainObjects/Alpha/BlueCastle00").get_image())
	var paving := _square(profile)
	if paving == null:
		stage.errors.append("Cannot load Kinet city terrain")
		return
	var wall := _patch(castle, Rect2i(283,408,108,66))
	if profile.id == "el2":
		var fort := ELTexture.uncompressed(profile.texture("TerrainObjects/DestroyedTownBlue").get_image())
		wall = _patch(fort, Rect2i(225,149,180,76))
	var roof := _patch(castle, Rect2i(292,345,84,48))
	var beam := _patch(castle, Rect2i(132,155,33,130))
	var door := _patch(ELTexture.uncompressed(profile.texture("CombatScenes/BlackObject02").get_image()), Rect2i(49,4,82,120))
	var keep := ELTexture.uncompressed(profile.texture("CombatScenes/Mask/FortObject00").get_image())
	var flag := _patch(keep, Rect2i(450,252,52,256))
	var marble := _patch(castle, Rect2i(283,408,108,66))
	# Original Kinet diamond leadwork. Crop inside the stone jambs.
	var glass := _patch(castle, Rect2i(171,7,12,30))
	var textures := [wall, roof, paving, beam, marble, door, glass, marble, flag, beam, marble, marble, glass, glass, marble]
	var colours := ["e4efff","739cee","ffffff","91785e","eef7ff","ffffff","ffffff","818fa2","ffffff","49495a","667982","3466b2","ffffff","ffffff","267298"]
	for i in colours.size():
		var mat := ShaderMaterial.new()
		mat.shader = ELArena.LIT_SHADER
		mat.set_shader_parameter("albedo_texture", textures[i])
		mat.set_shader_parameter("albedo_tint", Color(colours[i]))
		if i == WALL or i == TRIM:
			mat.set_shader_parameter("albedo_tint", Color(0.98,1.05,1.19))
		if i == FLAG:
			mat.set_shader_parameter("albedo_tint", Color(1.05,1.44,1.95))
		if i in [GLASS, DIM, MEDIUM, LANTERN]:
			mat.set_shader_parameter("city_pane", {DIM: 0.34, MEDIUM: 0.65}.get(i, 1.0))
			mat.set_shader_parameter("leaded_glass", i != LANTERN)
			stage._window_materials.append(mat)
		stage._lit_materials.append(mat)
		_materials.append(mat)
	_quad(FLOOR, Vector3(-29,0,-29), Vector3(29,0,-29), Vector3(29,0,29), Vector3(-29,0,29), Rect2(0,1,1,-1))
	stage._ground = _finish("MarketSquare", false)
	_hall()
	# Two perpendicular wings meet behind each square corner. Each wing
	# culls independently with the frontage it faces.
	for i in 4:
		var angle := PI*0.5*i
		_wing(angle,1)
		_wing(angle,-1)
	for turn: float in [PI/2, PI, -PI/2]:
		_gate(turn)
	# The arch frames a second street. Keep its silhouette offset from the
	# portcullis and break up the corners with uneven banks of snow and firs.
	for i in 4:
		var turn := PI * 0.5 * i
		if i != 0:
			_house([0,6,3,7][i],Vector3(-7.8,0,-24).rotated(Vector3.UP,turn),turn+PI/2)
			_house(1,Vector3(7.7,0,-23).rotated(Vector3.UP,turn),turn-PI/2)
			_prop("BlueEl_1",Vector3(-4.4,0,-20.4).rotated(Vector3.UP,turn),turn,9)
			_prop("BluePine1_1",Vector3(-2.8,0,-25).rotated(Vector3.UP,turn),turn,7.2)
			_prop("BlueEl_1",Vector3(0.1,0,-27).rotated(Vector3.UP,turn),turn+1.3,5.6)
			_prop("BlueStone_2",Vector3(-1.5,-0.25,-25.5).rotated(Vector3.UP,turn),turn,1.8)
		_house([3,5,1,8][i],Vector3(19.7,0,-18.4).rotated(Vector3.UP,turn),turn-PI/2)
		_house([8,3,7,5][i],Vector3(14,0,-21.5).rotated(Vector3.UP,turn),turn)

func _patch(source: Image, rect: Rect2i) -> Texture2D:
	var scale := Vector2(source.get_size()) / 512.0
	var patch := source.get_region(Rect2i(Vector2(rect.position)*scale, Vector2(rect.size)*scale))
	patch.generate_mipmaps()
	return ImageTexture.create_from_image(patch)

# Use the adventure renderer's corner transitions and original snow and
# cobble variations, with deterministic flips independent of duel RNG.
func _square(profile: ELProfile) -> Texture2D:
	const KEY := "__kinet_square__"
	if profile._textures.has(KEY): return profile._textures[KEY]
	if profile.terrain_tiles == null:
		var data := ELTileSet.new()
		if not data.load_file(profile.file("Resources/tileset.tsr")): return null
		profile.terrain_tiles = data
	var tiles := profile.terrain_tiles
	var side := tiles.side - ELTileSet.BORDER * 2
	var image := Image.create_empty(24 * side, 24 * side, false, Image.FORMAT_RGB8)
	var area := Rect2i(ELTileSet.BORDER, ELTileSet.BORDER, side, side)
	var rng := RandomNumberGenerator.new()
	rng.seed = 33
	for y in range(-12,12):
		for x in range(-12,12):
			var corners: Array[int] = []
			for offset in [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.ONE, Vector2i.DOWN]:
				var p: Vector2i = Vector2i(x,y) + offset
				# Each road bends right beyond its gateway.
				var bend := maxi(0,maxi(absi(p.x),absi(p.y))-9)
				var street := absi(p.y-signi(p.x)*bend) <= 1 or (p.y > 0 and absi(p.x+bend) <= 1)
				var plaza := absi(p.y) <= 4 and absi(p.x) <= 4 and absi(p.x) + absi(p.y) <= 6
				corners.append(6 if street or plaza else 4)
			var plan := tiles.plan(corners, rng.randi_range(0,2))
			if plan.is_empty(): plan = tiles.plan(corners)
			if plan.is_empty(): return null
			var tile := tiles.compose(plan)
			if corners.count(corners[0]) == 4:
				if rng.randi() % 2: tile.flip_x()
				if rng.randi() % 2: tile.flip_y()
			image.blit_rect(tile, area, Vector2i(x+12,y+12)*side)
	# Soften the cobbles to the resolution of the original combat sheets.
	# Broad worn patches and contact shade hold the props to the ground
	# even when dynamic shadows are disabled.
	image.resize(768,768,Image.INTERPOLATE_LANCZOS)
	_inlay(image)
	image.resize(1024,1024,Image.INTERPOLATE_BILINEAR)
	var shade := Image.create_empty(128,128,false,Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.frequency = 0.075
	for j in 128:
		for i in 128:
			var at := (Vector2(i,j) + Vector2.ONE*0.5 - Vector2(64,64)) * (58.0/128.0)
			var corner := smoothstep(3.0,6.0,minf(absf(at.x),absf(at.y)))
			var edge := maxf(absf(at.x),absf(at.y))
			var shadow := corner * smoothstep(6.7,10.5,edge) + smoothstep(10.5,15.5,edge)
			if absf(at.x)<5.0: shadow += smoothstep(10.0,12.0,HALL_OFFSET.z-at.y)
			# Soften the shadow along the snow line.
			var cloud := noise.get_noise_2d(i,j)
			var dirt := 0.10 + 0.16 * cloud
			var axis := minf(absf(at.x),absf(at.y))
			var gate := Vector2(maxf(2.4-axis,0),maxf(absf(edge-16.0)-2.5,0))
			var steps := Vector2(maxf(absf(at.x)-5.9,0),maxf(9.0-HALL_OFFSET.z+at.y,0))
			dirt += 0.39*(1.0-smoothstep(0.0,2.1,minf(gate.length(),steps.length())))
			shadow *= 0.88 + 0.55 * cloud
			shade.set_pixel(i,j,Color(0.09,0.12,0.19,clampf(dirt + 0.28 * shadow,0.0,0.7)))
	shade.resize(1024,1024,Image.INTERPOLATE_BILINEAR)
	image.convert(Image.FORMAT_RGBA8)
	image.blend_rect(shade,Rect2i(0,0,1024,1024),Vector2i.ZERO)
	image.generate_mipmaps()
	profile._textures[KEY] = ImageTexture.create_from_image(image)
	return profile._textures[KEY]

# Follow the relief in the original cobbles to their bright centres.
# Select whole stones for the mosaic before filtering and casting shadows.
func _inlay(image: Image) -> void:
	var scale := image.get_width() / 58.0
	var extent := ceili(6.5 * scale)
	var centre := Vector2i.ONE * extent
	var origin := image.get_size() / 2 - centre
	var area := image.get_region(Rect2i(origin,centre*2))
	var colours := {}
	for y in range(1,extent*2-1):
		for x in range(1,extent*2-1):
			var at := Vector2i(x,y)
			var stone := at
			for step in 5:
				var next := stone
				var high := area.get_pixelv(stone).r
				for offset: Vector2i in [Vector2i.LEFT,Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN]:
					var value := area.get_pixelv(stone+offset).r
					if value > high:
						next = stone+offset
						high = value
				if next == stone or next.x <= 0 or next.y <= 0 or next.x >= extent*2-1 or next.y >= extent*2-1: break
				stone = next
			if not colours.has(stone):
				colours[stone] = _stone_colour(Vector2(stone-centre)/scale)
			var tint: Color = colours[stone]
			if tint == Color.WHITE: continue
			var base := area.get_pixelv(at)
			var relief := smoothstep(0.14,0.39,base.r)
			image.set_pixelv(origin+at,base.lerp(base*tint,relief))

func _stone_colour(point: Vector2) -> Color:
	var radius := point.length()
	if absf(radius-5.48) < 0.23: return Color(0.95,1.34,1.88)
	if radius > 5.2: return Color.WHITE
	var angle := wrapf(point.angle()+PI/8,0,PI/4)-PI/8
	var peak := 5.15 if cos(point.angle()*4)>0 else 4.1
	if radius*(cos(angle)/peak+absf(sin(angle))/1.42) > 1.0: return Color.WHITE
	if angle > 0: return Color(1.38,1.71,2.14)
	return Color(0.68,1.09,1.74)

func _prop(key: String, spot: Vector3, turn: float, height: float) -> void:
	var row: Dictionary = _stage._profile.table("TerrObj")[key]
	var model := _stage._add_model(_stage._profile, row.Model, "TerrainObjects/" + row.TextureName)
	if model == null: return
	var box := ELTreeWind.local_bounds(model)
	model.scale = Vector3.ONE * (height / box.size.y)
	model.rotation.y = turn
	model.position = spot - model.basis * Vector3(box.get_center().x,box.position.y,box.get_center().z)
	_stage._camera_obstacles.append(model)
	_stage._solid_models.append(model)
	for part: MeshInstance3D in model.parts.values():
		if part.mesh == null: continue
		_stage._closeup_parts.append(part)
		if key.begins_with("BlueSettlement") or key == "KFortTower01":
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

func _house(number: int, spot: Vector3, turn: float) -> void:
	var key := "BlueSettlement%02d" % number
	if _stage._profile.table("TerrObj").has(key):
		_prop(key, spot, turn, [11.7,7.6,11.4,12.5,12.6,12.1,14.2,12.6][number-1])
		return
	# The first edition has no BlueSettlement kit.
	var h := 5.3 + 0.8 * (number % 3)
	_box(WALL, Vector3(0,0,0), Vector3(5.8,h,5.4))
	_box(PLINTH,Vector3.ZERO,Vector3(6,0.8,5.6))
	_box(TIMBER,Vector3(0,h-0.3,0),Vector3(6.1,0.3,5.7))
	_roof(Vector3(0,h,0),3.2,3.0,4.2)
	_lancet(Vector3(0,h+0.35,3.02),Vector3.LEFT,0.49,1.85)
	for x: float in [-1.85,1.85]:
		_lancet(Vector3(x,1.6,2.72),Vector3.LEFT,0.41,2.3)
	_box(TIMBER,Vector3(0,0,2.83),Vector3(1.8,3.45,0.4))
	_quad(DOOR,Vector3(0.75,0,3.05),Vector3(-0.75,0,3.05),Vector3(-0.75,3.2,3.05),Vector3(0.75,3.2,3.05))
	var house := _finish("House")
	house.position = spot
	house.rotation.y = turn
	if number % 2: _lamp(house,Vector3(0,2.2,3.4))

func _lamp(model: ELModel, pos: Vector3) -> void:
	if _stage._window_lamps.size() >= 24: return
	var lamp := OmniLight3D.new()
	lamp.light_color = Color("ffae60")
	lamp.position = pos
	lamp.omni_range = 5.0
	lamp.omni_attenuation = 1.2
	lamp.visible = false
	model.add_child(lamp)
	_stage._window_lamps.append(lamp)

func _finish(label: String, tall := true) -> ELModel:
	var model := ELModel.new()
	model.name = label
	_stage.add_child(model)
	for key: int in _batch:
		var mesh := _commit(_batch[key])
		var part := MeshInstance3D.new()
		part.mesh = mesh
		part.material_override = _materials[key]
		part.set_meta("albedo", _materials[key].get_shader_parameter("albedo_texture"))
		if not tall: part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		model.add_child(part)
		model.parts[str(key)] = part
		if tall: _stage._closeup_parts.append(part)
	_batch.clear()
	if tall:
		_stage._solid_models.append(model)
		_stage._camera_obstacles.append(model)
	_stage.objects_loaded += 1
	return model

func _commit(tool: SurfaceTool) -> ArrayMesh:
	tool.generate_normals()
	tool.index()
	var mesh := tool.commit()
	mesh.set_meta("source_arrays", mesh.surface_get_arrays(0))
	return mesh

func _tool(key: int) -> SurfaceTool:
	if not _batch.has(key):
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tool.set_smooth_group(-1)
		_batch[key] = tool
	return _batch[key]

func _quad(key: int, a: Vector3, b: Vector3, c: Vector3, d: Vector3, uv := Rect2(0, 0, 1, 1)) -> void:
	var t := _tool(key)
	var lo := uv.position
	var hi := uv.end
	if a != b:
		t.set_uv(Vector2(lo.x, hi.y))
		t.add_vertex(a)
		t.set_uv(hi)
		t.add_vertex(b)
		t.set_uv(Vector2(hi.x, lo.y))
		t.add_vertex(c)
	if c != d:
		t.set_uv(Vector2(lo.x, hi.y))
		t.add_vertex(a)
		t.set_uv(Vector2(hi.x, lo.y))
		t.add_vertex(c)
		t.set_uv(lo)
		t.add_vertex(d)

func _rad(angle: float, radius: float, y: float) -> Vector3:
	return Vector3(cos(angle) * radius, y, sin(angle) * radius)

func _course(key: int, centre: Vector3, r0: float, r1: float, height: float, sides := 8) -> void:
	for i in sides:
		var a := TAU * (i - 0.5) / sides
		var b := TAU * (i + 0.5) / sides
		var width := maxf(r0,r1) * TAU / sides
		var uv := Rect2(i * width / 4.0, 0, width / 4.0, maxf(0.13, height / 4.0))
		_quad(key, centre + _rad(a,r0,0), centre + _rad(b,r0,0), centre + _rad(b,r1,height), centre + _rad(a,r1,height), uv)

func _lancet(foot: Vector3, side: Vector3, half: float, height: float, pane := GLASS) -> void:
	var up := Vector3.UP * height * 0.76
	var x := side * half
	var top := foot + Vector3.UP * height
	# One continuous UV field through the pointed head of the window.
	_quad(pane,foot-x,foot+x,foot+x+up,foot-x+up,Rect2(0,0.24,1,0.76))
	var tool := _tool(pane)
	tool.set_uv(Vector2(0,0.24))
	tool.add_vertex(foot-x+up)
	tool.set_uv(Vector2(1,0.24))
	tool.add_vertex(foot+x+up)
	tool.set_uv(Vector2(0.5,0))
	tool.add_vertex(top)
	var bar := side * 0.032
	var offset := Vector3.UP.cross(side) * 0.018
	var mid := foot + offset
	for sign_x: float in [-1,1]:
		var edge := mid + sign_x * x
		_quad(TRIM, edge-bar*2, edge+bar*2, edge+bar*2+up, edge-bar*2+up)
		_quad(TRIM, edge+up-bar*2, edge+up+bar*2, top+offset+bar*2, top+offset-bar*2)

func _box(key: int, foot: Vector3, size: Vector3) -> void:
	var x := Vector3.RIGHT * size.x * 0.5
	var z := Vector3.BACK * size.z * 0.5
	var y := Vector3.UP * size.y
	var uv := Rect2(0,0,size.x/3.5,size.y/2.5)
	if foot.y > 0.0:
		_quad(key,foot-x+z,foot+x+z,foot+x-z,foot-x-z,Rect2(0,0,size.x/3.5,size.z/2.5))
	_quad(key,foot+x+z,foot-x+z,foot-x+z+y,foot+x+z+y,uv)
	_quad(key,foot-x-z,foot+x-z,foot+x-z+y,foot-x-z+y,uv)
	_quad(key,foot+x-z,foot+x+z,foot+x+z+y,foot+x-z+y,Rect2(0,0,size.z/3.5,size.y/2.5))
	_quad(key,foot-x+z,foot-x-z,foot-x-z+y,foot-x+z+y,Rect2(0,0,size.z/3.5,size.y/2.5))
	_quad(key,foot-x-z+y,foot+x-z+y,foot+x+z+y,foot-x+z+y,Rect2(0,0,size.x/3.5,size.z/2.5))

func _roof(foot: Vector3, half: float, deep: float, height: float) -> void:
	var x := Vector3.RIGHT * half
	var z := Vector3.BACK * deep
	var peak := foot + Vector3.UP * height
	for side: float in [-1,1]:
		var a := foot + (x+z)*side
		var b := foot + (x-z)*side
		_quad(TILE,b,a,peak+z*side,peak-z*side,Rect2(0,0,deep,1.8))
		var border := Vector3.BACK*0.055*side
		var apex := peak+z*side+border
		var end := a+border
		var inner := end - x*side*0.08
		var ridge := apex - Vector3.UP*0.42
		_quad(TIMBER,end,inner,ridge,apex)
		_quad(TIMBER,foot+(z-x)*side+border,apex,ridge,foot+(z-x*0.92)*side+border)
		var gable := _tool(TRIM)
		gable.set_uv(Vector2(0,height/2.5))
		gable.add_vertex(a)
		gable.set_uv(Vector2(half*2/3.5,height/2.5))
		gable.add_vertex(foot+(z-x)*side)
		gable.set_uv(Vector2(half/3.5,0))
		gable.add_vertex(peak+z*side)
	_box(TIMBER,peak,Vector3(0.13,0.12,deep*2.08))

func _banner(centre: Vector3, width: float, length: float) -> void:
	_box(TIMBER,centre,Vector3(width+0.38,0.12,0.15))
	var edge := Vector3.RIGHT * width * 0.5
	var bottom := centre + Vector3(0,-length,0.1)
	_quad(FLAG,bottom+edge,bottom-edge,centre-edge,centre+edge,Rect2(0,1,1,-1))

# A white stone diamond set in a blue frieze, facing the square.
func _crest(at: Vector3, size: float) -> void:
	var x := Vector3.RIGHT*size
	var y := Vector3.UP*size
	_quad(TRIM,at+x,at-y,at-x,at+y)
	var gem := at+Vector3.BACK*0.025
	_quad(COBALT,gem+x*0.6,gem-y*0.6,gem-x*0.6,gem+y*0.6)

func _wing(turn: float, side: float) -> void:
	# The two ends step down from the hall or gate towards a shared corner.
	var height := 6.35 if side > 0 else 5.85
	var span := 8.6 if side > 0 else 4.8
	var mid := side*(7.95+span*0.5)
	var base := Vector3(mid,0,-14.65)
	_box(WALL,base,Vector3(span,height,3.8))
	_box(PLINTH,base,Vector3(span+0.04,0.73,3.94))
	_box(TRIM,base+Vector3.UP*0.73,Vector3(span+0.1,0.16,4.1))
	_box(SLATE,base+Vector3.UP*3.1,Vector3(span+0.1,0.23,4.08))
	_box(COBALT,base+Vector3.UP*(height-0.44),Vector3(span+0.08,0.44,4.08))
	_box(TRIM,base+Vector3.UP*height,Vector3(span+0.13,0.2,4.28))
	for bay in 3:
		var x := side*(8.84+bay*1.52)
		if bay == 1:
			_box(SLATE,Vector3(x,0,-12.52),Vector3(1.48,2.93,0.28))
			_box(TRIM,Vector3(x,2.93,-12.48),Vector3(1.72,0.17,0.55))
			_quad(DOOR,Vector3(x+0.59,0.28,-12.36),Vector3(x-0.59,0.28,-12.36),Vector3(x-0.59,2.82,-12.36),Vector3(x+0.59,2.82,-12.36))
			_box(SLATE,Vector3(x,0,-12.06),Vector3(1.68,0.16,0.84))
			_box(TRIM,Vector3(x,0.16,-12.25),Vector3(1.52,0.14,0.41))
		else:
			_lancet(Vector3(x,1.17,-12.71),Vector3.LEFT,0.36,1.58,DIM if bay == 2 else GLASS)
		var pane: int = [DIM,GLASS,MEDIUM][bay] if side > 0 else [MEDIUM,DIM,DIM][bay]
		_lancet(Vector3(x,3.55,-12.71),Vector3.LEFT,0.45,height-4.25,pane)
		_crest(Vector3(x,height-0.22,-12.59),0.18)
	for x: float in [8.14,12.56]:
		_box(TRIM,Vector3(x*side,0.89,-12.71),Vector3(0.32,height-1.33,0.28))
	# Long slate pitch across the street-facing wall.
	var left := Vector3(mid-span*0.5-0.11,height+0.2,-12.43)
	var right := left+Vector3.RIGHT*(span+0.22)
	var slope := Vector3(0,2.95,-2.22)
	var back := Vector3.FORWARD*4.44
	var uv := Rect2(0,0,span/2.5,1.55)
	_quad(TILE,right,left,left+slope,right+slope,uv)
	_quad(TILE,left+back,right+back,right+slope,left+slope,uv)
	_quad(TRIM,left,left+back,left+slope,left+slope)
	_quad(TRIM,right+back,right,right+slope,right+slope)
	_box(SLATE,base+Vector3.UP*(height+3.12),Vector3(span+0.34,0.16,0.22))
	if side > 0:
		# Octagonal corner turret rises through the join of the roof pitches.
		var turret := Vector3(14.65,7.3,-14.65)
		_course(WALL,turret,1.48,1.48,3.28)
		_course(COBALT,turret+Vector3.UP*3.28,1.5,1.74,0.32)
		_course(TILE,turret+Vector3.UP*3.6,1.76,0.12,3.9)
		_course(TRIM,turret+Vector3.UP*7.5,0.18,0,0.67)
		for direction: Vector3 in [Vector3.BACK,Vector3.LEFT]:
			_lancet(turret+direction*1.39+Vector3.UP*2, direction.cross(Vector3.UP),0.28,1.01,DIM)
	var wing := _finish("Gallery")
	wing.rotation.y = turn
	_lamp(wing,Vector3(side*10.36,2,-12.1))

func _hall() -> void:
	_box(PLINTH,Vector3(0,0,-18),Vector3(16,2.4,10))
	for i in 12:
		_box(SLATE,Vector3(0,i*0.2,-11.2-i*0.15),Vector3(9,0.2,3.8-i*0.3))
		_box(TRIM,Vector3(0,i*0.2+0.1,-9.41-i*0.3),Vector3(9,0.1,0.36))
	_box(TRIM,Vector3(0,2.18,-18),Vector3(16.2,0.22,10))
	_box(WALL,Vector3(0,2.4,-20),Vector3(16,6.6,6))
	for side: float in [-1,1]:
		for i in range(1,4):
			var base := Vector3(side*4.97,0,-9.8-i*0.94)
			_box(PLINTH,base,Vector3(1,1.05+i*0.58,1))
			_box(TRIM,base+Vector3.UP*(1.05+i*0.58),Vector3(1.13,0.18,1.1))
		var post := Vector3(side*4.97,2.39,-11.68)
		_box(SLATE,post,Vector3(0.64,0.12,0.64))
		_box(LANTERN,post+Vector3.UP*0.12,Vector3(0.42,0.65,0.42))
		_course(COBALT,post+Vector3.UP*0.77,0.53,0,0.42,4)
		for x: float in [2.4,5.9]:
			var foot := Vector3(side*x,2.4,-14)
			_box(SLATE,foot,Vector3(1.5,0.42,1.5))
			_course(TRIM,foot+Vector3.UP*0.42,0.75,0.54,0.33)
			_course(WALL,foot+Vector3.UP*0.75,0.54,0.44,4.7)
			_course(TRIM,foot+Vector3.UP*5.45,0.46,0.78,0.45)
			_box(SLATE,foot+Vector3.UP*5.9,Vector3(1.6,0.36,1.6))
		_banner(Vector3(4.14*side,8.5,-13.35),1.86,5.45)
		_box(SLATE,Vector3(side*1.89,2.4,-16.82),Vector3(0.31,5.14,0.45))
		_box(TRIM,Vector3(side*1.89,2.4,-16.68),Vector3(0.18,5.14,0.26))
		_box(COBALT,Vector3(side*2.4,2.87,-14),Vector3(1.26,0.12,1.26))
		_box(WALL,Vector3(side*7.45,2.4,-15.58),Vector3(1.12,6.26,3.05))
		_lancet(Vector3(side*7.45,3.55,-14.03),Vector3.LEFT,0.35,3.72,DIM)
		for x: float in [3.4,4.95]:
			_lancet(Vector3(x*side,3.3,-16.97),Vector3.LEFT,0.59,4.1)
		var x := 1.73 if side > 0 else 0.0
		_quad(DOOR,Vector3(x,2.4,-16.95),Vector3(x-1.73,2.4,-16.95),Vector3(x-1.73,7.3,-16.95),Vector3(x,7.3,-16.95),Rect2((1-side)*0.5,0,side,1))
	_box(TRIM,Vector3(0,7.44,-16.76),Vector3(4.52,0.26,0.64))
	_box(COBALT,Vector3(0,7.7,-16.81),Vector3(4.23,0.76,0.48))
	_crest(Vector3(0,8.08,-16.54),0.35)
	_box(COBALT,Vector3(0,8.66,-18),Vector3(16.2,0.52,10.4))
	for i in range(-5,6):
		_crest(Vector3(i*1.46,8.92,-12.76),0.23)
	_box(TRIM,Vector3(0,9.18,-18),Vector3(16.5,0.2,10.8))
	_roof(Vector3(0,9.38,-18),8.35,5.5,4.8)
	for i in range(-2,3):
		_lancet(Vector3(i*0.97,9.64,-12.47),Vector3.LEFT,0.35,3.2-abs(i)*0.74)
	for side: float in [-1,1]:
		var foot := Vector3(5.05*side,0,-9.87)
		_box(SLATE,foot,Vector3(2.26,0.28,2.26))
		_box(PLINTH,foot+Vector3.UP*0.28,Vector3(1.92,1.34,1.92))
		_box(TRIM,foot+Vector3.UP*1.62,Vector3(2.24,0.24,2.24))
		_box(COBALT,foot+Vector3(0,0.28,0.97),Vector3(0.84,1.34,0.05))
		_crest(foot+Vector3(0,0.95,1.01),0.38)
		_guardian(foot+Vector3.UP*1.86+HALL_OFFSET,side)
	var hall := _finish("Hall")
	hall.position = HALL_OFFSET
	for side: float in [-1,1]:
		_lamp(hall,Vector3(side*3,4,-15.6))
		_lamp(hall,Vector3(side*4.97,2.95,-11.72))

# Pose the Aviak once. A stone effigy has no animation or duel actor.
func _guardian(foot: Vector3, side: float) -> void:
	var profile := _stage._profile
	var row: Dictionary = profile.table("CombatCreatures").get("AVEL",{})
	if row.is_empty(): return
	var statue := _stage._add_model(profile,row.Model,"Creatures/"+row.Texture)
	if statue == null: return
	if statue.play("cspecial1"):
		statue.apply_frame(floorf(statue.clip_frames()*0.25))
	statue.set_process(false)
	# The loose chain catches the stair lantern like a strip of gold.
	# Omit it on the frozen instances only, leaving the creature intact.
	if statue.parts.has("x_chain"):
		statue.parts["x_chain"].mesh = null
	var bounds := ELTreeWind.local_bounds(statue)
	statue.scale = Vector3.ONE * (4.0 / bounds.size.y)
	statue.rotation.y = -side*0.32
	statue.position = foot + Vector3(0,-0.025,-0.15) - statue.basis * Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)
	for part: MeshInstance3D in statue.parts.values():
		if part.mesh == null: continue
		part.material_override = _materials[TRIM]
		part.set_meta("albedo",_materials[TRIM].get_shader_parameter("albedo_texture"))
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		_stage._closeup_parts.append(part)
	_stage._solid_models.append(statue)
	_stage._camera_obstacles.append(statue)

func _gate(turn: float) -> void:
	# Open, vaulted passage with a raised grille. The towers overlap the
	# ends of the arch so there are no cracks from oblique cameras.
	for side: float in [-1,1]:
		var base := Vector3(5.35*side,0,-16)
		if _stage._profile.table("TerrObj").has("KFortTower01"):
			_prop("KFortTower01",base.rotated(Vector3.UP,turn),turn,9.4)
		else:
			_box(WALL,base,Vector3(5.2,9.4,5.2))
			_box(PLINTH,base,Vector3(5.45,1.2,5.45))
			_box(TIMBER,base+Vector3.UP*5.4,Vector3(5.6,0.4,5.6))
			_lancet(base+Vector3(0,6.2,2.62),Vector3.LEFT,0.6,2.5)
		_box(TIMBER,base+Vector3.UP*9.21,Vector3(5.8,0.57,5.8))
		_box(SLATE,base+Vector3.UP*9.03,Vector3(4.5,0.32,4.5))
		_course(TILE,base+Vector3.UP*9.78,4.1,0,6,4)
		_banner(base+Vector3(0,6.2,3.12),1.68,4.92)
		var bracket := Vector3(side*3.1,2.4,-12.84)
		_box(IRON,bracket+Vector3(0,0.82,-0.74),Vector3(0.13,0.12,1.8))
		_box(IRON,bracket,Vector3(0.48,0.13,0.48))
		_box(LANTERN,bracket+Vector3.UP*0.13,Vector3(0.35,0.49,0.35))
		_course(IRON,bracket+Vector3.UP*0.62,0.45,0.09,0.23,4)
		_box(WALL,Vector3(3.21*side,0,-16),Vector3(1.62,3.6,4.8))
		_box(PLINTH,Vector3(3.19*side,0,-16),Vector3(1.75,0.8,5))
		_box(TRIM,Vector3(3.19*side,3.26,-16),Vector3(1.75,0.34,5))
	var origin := Vector3(0,3.6,-13.6)
	var depth := Vector3.FORWARD*4.8
	for i in 15:
		var a := i * PI / 15
		var b := (i+1) * PI / 15
		var u := Vector3(cos(a),sin(a),0)
		var v := Vector3(cos(b),sin(b),0)
		var p := origin + u*2.4
		var q := origin + v*2.4
		var s := origin + u*3.06
		var t := origin + v*3.06
		_quad(SLATE,p,p+depth,q+depth,q,Rect2(0,0,1.5,0.22))
		var face := _tool(WALL)
		var upper_p := Vector3(p.x,7.3,p.z)
		var upper_q := Vector3(q.x,7.3,q.z)
		for point: Vector3 in [p,q,upper_q,p,upper_q,upper_p]:
			face.set_uv(Vector2(point.x/3.5,(7.3-point.y)/2.5))
			face.add_vertex(point)
		var lip := Vector3.BACK*0.012
		_quad(SLATE,p+lip,q+lip,t+lip,s+lip,Rect2(0,0,0.24,0.25))
		_quad(TRIM,p.lerp(q,0.035)+2*lip,q.lerp(p,0.035)+2*lip,t.lerp(s,0.035)+2*lip,s.lerp(t,0.035)+2*lip,Rect2(0,0,0.28,0.3))
	_box(COBALT,Vector3(0,7.3,-16),Vector3(7,0.38,5.2))
	for i in range(-2,3):
		_crest(Vector3(i*1.27,7.49,-13.36),0.17)
	for j in 5: _box(TRIM,Vector3(1.38*(j-2),7.68,-13.87),Vector3(0.82,0.96,0.75))
	for j in range(-5,6):
		var foot := Vector3(j*0.43,4.32,-14.5)
		_box(IRON,foot,Vector3(0.13,2.9,0.15))
		_course(IRON,foot-Vector3.UP*0.48,0,0.17,0.48,4)
	for y: float in [4.57,5.33]:
		_box(IRON,Vector3(0,y,-14.49),Vector3(5,0.12,0.18))
	var gate := _finish("TownGate")
	gate.rotation.y = turn
	for side: float in [-1,1]: _lamp(gate,Vector3(side*3.1,2.75,-12.42))
