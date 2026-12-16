extends RefCounted
## A Kinet crossroads. Combine mounted art and hand-cut stone textures. Batch the
## new masonry by material within each independently removable facade.
const ASHLAR := preload("res://assets/arena/kinet-ashlar.webp")
const LIMESTONE := preload("res://assets/arena/kinet-limestone.webp")
# EL2 winged Kinet heads reach 3.89 at battle scale.
const BUILDING_SCALE := 0.95
const DOOR_HEIGHT := 4.18
const GROUND_STOREY := 4.62
const UPPER_STOREY := 2.96
# Plan origin is the road intersection (550,385). North is -X, east is -Z.
const PLAN_ORIGIN := Vector2(550,385)
const PLAN_SCALE := 10.0
const RADIUS := 54.5
const TERRAIN_RINGS := [34.0,37.0,40.0,43.0,46.0,50.0,RADIUS]
const HALL_OFFSET := Vector3(0.9,0,-6.07)
const HALL_SCALE := Vector3(1.62,0.86,0.86)*BUILDING_SCALE

enum { WALL, TILE, FLOOR, TIMBER, TRIM, DOOR, GLASS, SLATE, FLAG, IRON, PLINTH, COBALT, DIM, MEDIUM, LANTERN, STONE, BRASS, EFFIGY, WAX, FLAME,
	INDIGO, LINEN, OCHRE, JADE, MADDER, GILT, OAK, WICKER, CLAY, LEAF, APPLE, CONTACT }
var _contact_material: StandardMaterial3D
var _stone_aspect := 1.0
var _stage: ELArena
var _materials: Array[ShaderMaterial] = []
var _batch := {}

func build(stage: ELArena) -> void:
	_stage = stage
	var profile := stage._profile
	var paving := _square(profile)
	if paving == null:
		stage.errors.append("Cannot load Kinet city terrain")
		return
	var wall := ASHLAR
	var atlas := ELTexture.uncompressed(preload("res://assets/arena/kinet-market.webp").get_image())
	var beam := _patch(atlas,Rect2i(4,4,248,248))
	var masonry := ELTexture.uncompressed(preload("res://assets/arena/kinet-metals-stone.webp").get_image())
	var brass := _patch(masonry,Rect2i(4,4,248,248))
	var iron := _patch(masonry,Rect2i(260,4,248,248))
	var slate := _patch(masonry,Rect2i(4,260,248,248))
	var marble := _patch(masonry,Rect2i(260,260,248,248))
	var blue := ELTexture.uncompressed(preload("res://assets/arena/kinet-roof-glass.webp").get_image())
	var roof := _patch(blue,Rect2i(1,1,254,249))
	var glass := _patch(blue,Rect2i(260,4,248,248))
	var cobalt := _patch(blue,Rect2i(4,260,248,248))
	var lantern := _patch(blue,Rect2i(260,260,248,248))
	var door := preload("res://assets/arena/kinet-door.webp")
	var keep := ELTexture.uncompressed(profile.texture("CombatScenes/Mask/FortObject00").get_image())
	var flag := _patch(keep, Rect2i(450,252,52,256))
	var textures := [wall, roof, paving, beam, marble, door, glass, slate, flag, iron, wall, cobalt, glass, glass, lantern, LIMESTONE, brass, marble]
	var colours := ["e4efff","e3efff","ffffff","baa694","eef7ff","c2c8d2","8a95bb","ccd6df","ffffff","d5d9e4","667982","efffff","8a95bb","8a95bb","fff1d2","aba99e","fff2d6","f8f2e7"]
	for i in colours.size():
		var mat := ShaderMaterial.new()
		mat.shader = ELArena.LIT_SHADER
		mat.set_shader_parameter("albedo_texture", textures[i])
		mat.set_shader_parameter("albedo_tint", Color(colours[i]))
		if i in [WALL, TRIM, SLATE, PLINTH, COBALT, STONE, BRASS, FLAG, TILE, EFFIGY]:
			mat.set_shader_parameter("city_fill",0.9 if i == EFFIGY else 0.46)
		if i == WALL or i == TRIM:
			mat.set_shader_parameter("albedo_tint", Color(0.97,0.99,1.035) if i == WALL else Color(0.92,0.91,0.87))
		if i == FLAG:
			mat.set_shader_parameter("albedo_tint", Color(1.05,1.44,1.95))
		if i in [GLASS, DIM, MEDIUM, LANTERN]:
			mat.set_shader_parameter("city_pane", {DIM: 0.34, MEDIUM: 0.65}.get(i, 1.0))
			mat.set_shader_parameter("leaded_glass",i != LANTERN)
			stage._window_materials.append(mat)
		stage._lit_materials.append(mat)
		_materials.append(mat)
	for key in [WAX,FLAME]:
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://src/render/kinet_candle.gdshader")
		mat.set_shader_parameter("albedo_texture",marble)
		mat.set_shader_parameter("flame",key == FLAME)
		stage._window_materials.append(mat)
		_materials.append(mat)
	var weave := _patch(atlas,Rect2i(260,4,248,248))
	var finishes := {OAK:beam,WICKER:_patch(atlas,Rect2i(4,260,248,248)),
			CLAY:_patch(atlas,Rect2i(260,260,248,248))}
	var tints := ["5277ae","fff5dd","d99852","438e87","a44b43","f2bf75","b9afa1","dec59e","ffd3b7","669343","d23f28"]
	for i in tints.size():
		var mat := _materials[TRIM].duplicate() as ShaderMaterial
		mat.set_shader_parameter("albedo_texture",finishes.get(INDIGO+i,weave))
		mat.set_shader_parameter("albedo_tint",Color(tints[i]))
		_materials.append(mat)
		stage._lit_materials.append(mat)
	# Keep the entire fighting circle on a single mesh so the Compatibility
	# renderer never drops a hero's light halfway across the mosaic. Split
	# only the surrounding streets, which have separate local light budgets.
	var centre := _tool(FLOOR)
	for i in 128:
		_paving_triangle(centre,Vector3.ZERO,_rad(i*TAU/128,11,0),_rad((i+1)*TAU/128,11,0))
	stage._ground = _finish("MarketSquare",false)
	for sector in 16:
		var street := _tool(FLOOR)
		for i in range(sector*8,sector*8+8):
			var a := i*TAU/128
			var b := (i+1)*TAU/128
			var inner := 11.0
			for outer: float in TERRAIN_RINGS:
				_paving_triangle(street,_rad(a,inner,0),_rad(a,outer,0),_rad(b,outer,0))
				_paving_triangle(street,_rad(a,inner,0),_rad(b,outer,0),_rad(b,inner,0))
				inner = outer
		_flush(stage._ground,false)
	_hall()
	# Wall runs are measured to the centre of each corner tower.
	_rampart(0,26.8,30.8,0)
	_rampart(PI/2,30,27.2,6.8)
	_rampart(PI,28,30.8,8.5)
	_rampart(-PI/2,31.6,27.2,6.8)
	_gate(PI/2,30,false)
	_gate(PI,30.72,true)
	_gate(-PI/2,31.6,false)
	for x: float in [-29.2,30.72]:
		for z: float in [-25.92,26.8]:
			_tower(Vector3(x,0,z),false)
	# Roof outlines in the 1083 x 793 plan. The inn's two wings meet
	# along the west side of its long street-facing range.
	_row(Rect2(420,144,95,120),PI,3)
	_row(Rect2(333,196,87,91),PI/2,3)
	_row(Rect2(618,110,68,69),PI/2,1,0,INDIGO)
	_row(Rect2(706,169,61,83),PI/2,1,3,OCHRE)
	_row(Rect2(296,429,141,78),-PI/2,2)
	# Recess the shop entrance to keep the canopy clear of the front rank.
	_row(Rect2(433,535,88,131),PI,2,1,MADDER)
	_row(Rect2(579,513,144,73),-PI/2,2)
	_tower(_plan(Vector2(369,593)),true)
	_walk(Vector2(376,289),Vector2(376,363))
	_walk(Vector2(652,180),Vector2(652,363))
	_walk(Vector2(706,211),Vector2(660,211))
	_walk(Vector2(366,428),Vector2(366,407))
	_street_details()
	# Keep the entire crown off the eaves and leave both entrances clear.
	for point: Vector2 in [Vector2(302,414),Vector2(407,538),Vector2(588,616),
			Vector2(515,127),Vector2(314,254),Vector2(595,160),Vector2(710,264)]:
		_prop("BluePine1_1",_plan(point),0.0,3.0)
	# Sheltered groups of firs and half-buried rocks in the rear yards.
	for grove: Vector3 in [Vector3(318,310,4.2),Vector3(407,312,3.8),Vector3(776,285,4.7),
			Vector3(310,181,4.2),Vector3(363,151,6.1),Vector3(402,128,3.7),
			Vector3(583,218,4.8),Vector3(743,133,4.0),Vector3(784,221,4.5),
			Vector3(317,557,5.4),Vector3(343,643,4.6),Vector3(398,654,6.2),
			Vector3(615,615,4.4),Vector3(659,632,6.8),Vector3(703,610,4.1),
			Vector3(747,638,5.6),Vector3(764,552,6.0)]:
		_prop("BlueEl_1" if grove.z > 5 else "BluePine1_1",_plan(Vector2(grove.x,grove.y)),0.0,grove.z)
	for point: Vector2 in [Vector2(334,165),Vector2(602,190),Vector2(387,636),Vector2(637,611),Vector2(734,607)]:
		_prop("BlueStone_2",_plan(point)-Vector3.UP*0.25,point.y,1.15)
	# Frame the bends with staggered banks of firs beyond all three gates.
	for turn: float in [0,PI,-PI/2]:
		for fir: Vector3 in [Vector3(41,-7.2,7.2),Vector3(41.5,6.3,8.5),
				Vector3(41,-3.6,9.0),Vector3(42.8,9.4,6.8),Vector3(44,-0.5,7.5),
				Vector3(46.5,-5.7,10.0),Vector3(48,2.3,9.4),Vector3(49.8,5.7,6.2)]:
			var spot := Vector3(fir.x,0,fir.y).rotated(Vector3.UP,turn)
			spot.y = _surface_height(spot.length())-0.18
			_prop("BlueEl_1" if fir.z > 8 else "BluePine1_1",spot,turn,fir.z)
	for point: Vector2 in [Vector2(420,45),Vector2(454,52),Vector2(490,26),Vector2(614,32),
			Vector2(631,58),Vector2(665,48),Vector2(705,55),Vector2(240,206),Vector2(210,257),
			Vector2(183,473),Vector2(226,491),Vector2(212,541),Vector2(230,580),Vector2(400,734),
			Vector2(480,734),Vector2(604,760),Vector2(636,728),Vector2(651,746),Vector2(694,728),
			Vector2(852,196),Vector2(878,236),Vector2(864,298),Vector2(902,323),
			Vector2(898,418),Vector2(863,469),Vector2(900,480),Vector2(849,504),
			Vector2(871,524),Vector2(855,572)]:
		var tall := int(point.x)%3 != 0
		var at := _plan(point)
		# Leave the runners a clear strip between the towers and the trees.
		if maxf(absf(at.x),absf(at.z)) > 33.0:
			at *= 41.0/maxf(absf(at.x),absf(at.z))
		at.y = _surface_height(at.length())-0.1
		_prop("BlueEl_1" if tall else "BluePine1_1",at,point.y,7 if tall else 5)
	_outer_houses()
	_build_chase(stage,profile)
	_vigil(profile)

# A private performance tucked between the east curtain wall and the firs.
func _vigil(profile: ELProfile) -> void:
	var hero: Dictionary = profile.table("HeroTemplates").get("BlueWingedMale2",{})
	var spirit: Dictionary = profile.table("CombatCreatures").get("WLAR",{})
	if hero.is_empty() or spirit.is_empty(): return
	var romeo := ELModel.new()
	var juliet := ELModel.new()
	if not romeo.build(profile,hero.Model,"Heroes/"+hero.Texture) or not juliet.build(profile,spirit.Model,"Creatures/"+spirit.Texture) or not romeo.play("uinstant") or not juliet.play("cidle"):
		romeo.free()
		juliet.free()
		return
	_box(SLATE,Vector3.ZERO,Vector3(3.5,0.12,1.26))
	_box(PLINTH,Vector3.UP*0.12,Vector3(3.22,0.47,1.0))
	_box(BRASS,Vector3.UP*0.59,Vector3(3.34,0.05,1.08))
	_box(TRIM,Vector3.UP*0.64,Vector3(3.52,0.13,1.22))
	_box(COBALT,Vector3.UP*0.77,Vector3(3.36,0.06,1.1))
	for side: float in [-1,1]:
		for i in 3:
			var foot := Vector3(side*(1.92+0.29*i),0,0.32-0.21*i)
			_candle(foot,0.35+0.24*i+0.035*side,side*2.7+i*1.6)
	# A folded blue pall with a double gold border.
	for x: float in [-1.47,-1.39,1.39,1.47]:
		_box(BRASS,Vector3(x,0.83,0),Vector3(0.035,0.008,1.09))
	_box(COBALT,Vector3(0,0.27,0.62),Vector3(0.82,0.56,0.035))
	_crest(Vector3(0,0.52,0.646),0.17)
	var scene := _finish("Vigil",false)
	scene.position = Vector3(-1.6,0,-32.35)
	scene.rotation.y = PI
	romeo.name = "Romeo"
	juliet.name = "Juliet"
	scene.add_child(romeo)
	scene.add_child(juliet)
	romeo.set_process(false)
	juliet.set_process(false)
	romeo.apply_frame(0.15*(romeo.clip_frames()-1))
	romeo.parts.blade.hide()
	# Turn the head around its neck pivot toward the reclining spirit.
	var head := romeo.parts.head as MeshInstance3D
	head.basis = Basis(Vector3.UP,0.65)*Basis(Vector3.RIGHT,0.46)*head.basis
	romeo.rotation.y = -0.12
	romeo.position = Vector3(0.13,0,-0.41)
	juliet.rotation = Vector3(-1.48,-PI/2,-0.12)
	juliet.scale = Vector3.ONE*1.35
	juliet.position = Vector3(-1.37,0.89,0.0)
	# One pooled light for the six candles, tied to the arena night cycle.
	_lamp(scene,Vector3(0.55,1.85,1.0),3.7)

func _candle(foot: Vector3, height: float, phase: float) -> void:
	# Stepped brass foot, narrow stem and flared drip tray.
	_course(BRASS,foot,0.17,0.17,0.035,12)
	_course(IRON,foot+Vector3.UP*0.035,0.16,0.065,0.05,12)
	_course(BRASS,foot+Vector3.UP*0.085,0.066,0.054,0.065,12)
	_course(BRASS,foot+Vector3.UP*0.15,0.055,0.16,0.054,12)
	_course(BRASS,foot+Vector3.UP*0.204,0.16,0.154,0.026,12)
	_course(IRON,foot+Vector3.UP*0.23,0.154,0.081,0.002,12)
	var base := foot+Vector3.UP*0.23
	var top := base+Vector3.UP*height
	# V measures depth below the lip so the thin wax glows near the wick.
	for i in 16:
		var a := i*TAU/16
		var b := (i+1)*TAU/16
		var rim_a := top+_rad(a,0.095,0.013*sin(3*a+phase)+0.006*cos(5*a))
		var rim_b := top+_rad(b,0.095,0.013*sin(3*b+phase)+0.006*cos(5*b))
		_quad(WAX,base+_rad(a,0.098,0),base+_rad(b,0.098,0),rim_b,rim_a,Rect2(phase+i/16.0,0,1.0/16,height))
		_quad(WAX,rim_a,rim_b,top+_rad(b,0.02,-0.038),top+_rad(a,0.02,-0.038),Rect2(phase+i/16.0,0.04,1.0/16,-0.04))
	for i in 5:
		var angle := phase+i*TAU/5
		var drop := 0.08+0.18*absf(sin(angle*1.7))
		var bead := top+_rad(angle,0.09,-drop)
		_course(WAX,bead-Vector3.UP*0.022,0.001,0.022,0.022)
		_course(WAX,bead,0.022,0.012,0.04)
		_course(WAX,bead+Vector3.UP*0.04,0.012,0.019,drop-0.062)
	_course(IRON,top-Vector3.UP*0.04,0.018,0.01,0.102)
	# The flame has a rounded base and a tapering, wind-bent tip.
	var levels := [Vector2(0,0.012),Vector2(0.17,0.044),Vector2(0.38,0.041),Vector2(0.7,0.021),Vector2(1,0)]
	for j in range(1,levels.size()):
		var low: Vector2 = levels[j-1]
		var high: Vector2 = levels[j]
		for i in 10:
			var a := i*TAU/10
			var b := (i+1)*TAU/10
			var origin := top+Vector3.UP*0.045
			_quad(FLAME,origin+_rad(a,low.y,low.x*0.2),origin+_rad(b,low.y,low.x*0.2),
				origin+_rad(b,high.y,high.x*0.2),origin+_rad(a,high.y,high.x*0.2),
				Rect2(phase,high.x,0,low.x-high.x))

# Gibberling Run cameo. A single distance keeps the guard on the same
# trail through the bends, without adding either runner to the duel.
class WallChase extends Node3D:
	const SPEED := 5.4
	const GAP := 3.2
	var path := Curve3D.new()
	var distance := -10.0
	var runners: Array[ELModel] = []

	func _process(delta: float) -> void:
		if not is_visible_in_tree(): return
		var length := path.get_baked_length()
		distance = fposmod(distance+SPEED*delta,length)
		for i in runners.size():
			var d := fposmod(distance-i*GAP,length)
			var forward := path.sample_baked(fposmod(d+0.25,length))-path.sample_baked(fposmod(d-0.25,length))
			runners[i].position = path.sample_baked(d)
			runners[i].rotation.y = atan2(forward.x,forward.z)

func _build_chase(stage: ELArena, profile: ELProfile) -> void:
	var chase := WallChase.new()
	chase.name = "GibberlingRun"
	stage.add_child(chase)
	# Start at the east gate. Each quarter has two half-walls joined
	# by a circular arc around the watchtower.
	const CORNER := 8.0
	const STRAIGHT := 36.8-CORNER
	const ARC := CORNER*PI/2
	const QUARTER := STRAIGHT*2+ARC
	var samples := ceili(QUARTER/0.5)
	for side in 4:
		for step in samples:
			var d := step*QUARTER/samples
			var angle := clampf((d-STRAIGHT)/CORNER,0.0,PI/2)
			var point := Vector3(STRAIGHT-maxf(0,d-STRAIGHT-ARC),0,minf(d,STRAIGHT))
			point += _rad(angle,CORNER,0)
			point = point.rotated(Vector3.UP,-side*PI/2)
			point.y = _surface_height(point.length())
			chase.path.add_point(point)
	chase.path.add_point(chase.path.get_point_position(0))
	for id: String in ["GBBR","ORGD"]:
		var row: Dictionary = profile.table("CombatCreatures").get(id,{})
		if row.is_empty():
			chase.queue_free()
			return
		var model := ELModel.new()
		model.name = id
		chase.add_child(model)
		var second := "Creatures/"+str(row.SecTexture) if row.has("SecTexture") else ""
		if not model.build(profile,row.Model,"Creatures/"+row.Texture,second) or not model.play("crun"):
			chase.queue_free()
			return
		model.idle_specials = false
		model.scale = Vector3.ONE*float(row.get("Scale",1.0))
		var stride := float(model.timing.get("crun",{}).get("speed",0.0))*model.scale.x
		if stride > 0: model.speed = clampf(WallChase.SPEED/(2*stride),0.7,1.8)
		chase.runners.append(model)
	chase._process(0.0)

# Short walks of uneven stone slabs between the doorsteps and the roads.
func _walk(start: Vector2, end: Vector2) -> void:
	var a := _plan(start)
	var delta := _plan(end)-a
	var count := maxi(1,roundi(delta.length()/0.76))
	var along := delta.normalized().abs()
	var across := along.cross(Vector3.UP).abs()
	for i in count:
		var centre := a+delta*((i+0.5)/count)
		var shift := 0.18*sin(i*3.7+start.x)
		for side: float in [-1,1]:
			var width := 0.8-shift*side
			var foot := centre+across*(shift+side*width*0.5)
			var size := across*(width-0.035)+along*(delta.length()/count-0.04)
			_box(STONE if (i+int(side))%3 else TRIM,foot,size+Vector3.UP*0.045)

	# Paving stays visible when the orbit camera cuts away a nearby house.
	_finish("DoorstepPath",false)

func _outer_houses() -> void:
	# Batch the distant gables by street. Keep the chase lane and gate axes open.
	for street in 4:
		for i in 6:
			var variant := (i+street*2)%5
			var half := 3.2+0.18*(variant%3)
			var height := 9.6+variant*0.94
			var base := Vector3((i-2.5)*7.9,-1.9,-45.5-(variant%2)*1.6)
			_box(WALL,base,Vector3(half*2,height,5.6))
			var eave := base+Vector3.UP*height
			_box(COBALT,eave-Vector3.UP*0.25,Vector3(half*2+0.2,0.26,5.8))
			_roof(eave,half+0.32,3.15,2.4+variant*0.27)
			var stack := eave+Vector3(half*0.61,0,-1.3)
			_box(PLINTH,stack,Vector3(0.74,3.2,0.72))
			_box(TRIM,stack+Vector3.UP*3.2,Vector3(0.88,0.21,0.86))
			_lancet(eave+Vector3(0,0.32,3.17),Vector3.LEFT,0.43,1.35,DIM)
			for bay in 3:
				_lancet(eave+Vector3((bay-1)*1.86,-2.8,2.83),Vector3.LEFT,0.48,1.94,
						MEDIUM if (bay+variant)%3 == 0 else DIM)
		var row := _finish("OuterStreet",false)
		row.rotation.y = street*PI/2

# Round spars and lashings follow the tension lines of the canvas.
func _spar(key: int, start: Vector3, end: Vector3, radius: float) -> void:
	var axis := (end-start).normalized()
	var u := axis.cross(Vector3.BACK if absf(axis.z) < 0.9 else Vector3.UP).normalized()*radius
	var v := axis.cross(u)
	for i in 8:
		var a := u*cos(i*TAU/8)+v*sin(i*TAU/8)
		var b := u*cos((i+1)*TAU/8)+v*sin((i+1)*TAU/8)
		_quad(key,start+a,end+a,end+b,start+b,Rect2(0,i/16.0,start.distance_to(end)/2,0.07))
		_quad(key,end,end,end+b,end+a)

func _canvas(x: float, t: float, width: float) -> Vector3:
	var fold := 0.037*sin(x*14)+0.018*cos(x*23)
	var dip := 0.12*cos(x*PI/width)
	return Vector3(x,4.55-0.8*t-0.29*sin(PI*t)-t*dip+fold*(0.2+t),0.14+2.35*t)

func _awning(width: float, stripe: int) -> void:
	var panels := 9 if width > 7 else 7
	var cuts := panels*6
	_box(OAK,Vector3(0,4.32,0.2),Vector3(width,0.21,0.36))
	for i in cuts:
		var x := width*(float(i)/cuts-0.5)
		var right := x+width/cuts
		var fabric := stripe if i%12 < 6 else LINEN
		var a := _canvas(x,0,width)
		var b := _canvas(right,0,width)
		for j in 8:
			var c := _canvas(x,(j+1)/8.0,width)
			var d := _canvas(right,(j+1)/8.0,width)
			_quad(fabric,d,c,a,b,Rect2((i%6)/6.0,j/8.0,1.0/6,0.125))
			a = c
			b = d
		var hem_a := a+Vector3(0,-0.23+0.03*cos(x*7),0.045)
		var hem_b := b+Vector3(0,-0.23+0.03*cos(right*7),0.045)
		_quad(fabric,hem_b,hem_a,a,b,Rect2((i%6)/6.0,0.85,1.0/6,0.15))
		_quad(OCHRE,hem_b-Vector3.UP*0.033,hem_a-Vector3.UP*0.033,hem_a,hem_b)
	_spar(OAK,Vector3(-width/2,3.54,2.38),Vector3(width/2,3.54,2.38),0.073)
	for side: float in [-1,1]:
		var post := Vector3(side*(width/2-0.1),0,2.36)
		_spar(OAK,post,post+Vector3.UP*3.94,0.084)
		_spar(OAK,post+Vector3(0,2.47,-0.02),post+Vector3(0,3.8,-1.23),0.056)
		_spar(OAK,post+Vector3(0,3.56,0.22),post+Vector3(0,4.37,-2.16),0.06)
		for j in 4:
			_course(WICKER,post+Vector3.UP*(3.34+j*0.054),0.119,0.119,0.048,10)
		_box(STONE,post,Vector3(0.26,0.28,0.26))

# Turn the body, flared lip and recessed mouth from a single profile.
func _vessel(foot: Vector3, glaze: int, height: float, radius: float, handles: bool) -> void:
	var profile := [Vector2(0.54,0),Vector2(0.59,0.08),Vector2(0.77,0.19),
		Vector2(0.98,0.36),Vector2(1,0.49),Vector2(0.99,0.54),Vector2(0.86,0.65),
		Vector2(0.52,0.75),Vector2(0.38,0.83),Vector2(0.38,0.93),Vector2(0.53,0.97),
		Vector2(0.53,1),Vector2(0.33,1),Vector2(0.3,0.88),Vector2(0.0,0.86)]
	for i in profile.size()-1:
		var a: Vector2 = profile[i]
		var b: Vector2 = profile[i+1]
		var key := GILT if i in [0,4,9,10,11] else IRON if i >= 12 else glaze
		_course(key,foot+Vector3.UP*a.y*height,radius*a.x,radius*b.x,height*(b.y-a.y),14)
	if handles:
		for side: float in [-1,1]:
			var last := foot+Vector3(side*radius*0.39,height*0.86,0)
			for i in range(1,9):
				var angle := i*PI/8
				var next := foot+Vector3(side*radius*(0.39+0.62*i/8+0.58*sin(angle)),height*(0.68+0.18*cos(angle)),0)
				var tangent := (next-last).normalized()
				var across := tangent.cross(Vector3.BACK)*0.036
				var depth := Vector3.BACK*0.036
				for offset: Vector3 in [across,depth,-across,-depth]:
					var edge := tangent.cross(offset)
					_quad(GILT,last+offset-edge,last+offset+edge,next+offset+edge,next+offset-edge)
				last = next

# The bolts lie end-on, so the hollow cores and binding bands face the street.
func _bolt(at: Vector3, dye: int, radius: float) -> void:
	for i in 12:
		var a := Vector3(cos(i*TAU/12),sin(i*TAU/12),0)*radius
		var b := Vector3(cos((i+1)*TAU/12),sin((i+1)*TAU/12),0)*radius
		var back := Vector3.FORWARD*0.88
		_quad(dye,at+a,at+b,at+b+back,at+a+back)
		for depth: float in [0.14,0.65]:
			var band := at+Vector3.FORWARD*depth
			var end := band+Vector3.FORWARD*0.046
			_quad(GILT,band+a*1.03,band+b*1.03,end+b*1.03,end+a*1.03)
		for ring in 4:
			var outer: float = [1.0,0.83,0.44,0.27][ring]
			var inner: float = [0.83,0.44,0.27,0.0][ring]
			var key: int = [dye,LINEN,OCHRE,IRON][ring]
			_quad(key,at+b*outer,at+a*outer,at+a*inner,at+b*inner)

# A shallow woven rim with a filled interior, so the top reads from the orbit camera.
func _basket(foot: Vector3, r: float, fruit: int) -> void:
	_contact(foot,r*1.6,r*1.45)
	_course(WICKER,foot,r*0.68,r,r*0.91,16)
	var rim := foot+Vector3.UP*r*0.91
	_course(WICKER,rim,r,r*1.04,r*0.1,16)
	_course(WICKER,rim+Vector3.UP*r*0.1,r*1.04,r*0.89,0.008,16)
	_course(OAK,rim+Vector3.UP*r*0.08,r,0,0.01,16)
	for layer in 3:
		var count := 9-layer*4
		for i in count:
			var p := rim+_rad(i*TAU/count+layer*0.51,r*(0.68-0.34*layer),r*(0.05+layer*0.3))
			var size := r*(0.19+0.02*sin(i*3.4))
			var skin := OCHRE if i%5 == 3 else fruit
			_course(skin,p,size*0.72,size,size,7)
			_course(skin,p+Vector3.UP*size,size,size*0.67,size*0.68,7)
			_course(skin,p+Vector3.UP*size*1.68,size*0.67,0,size*0.15,7)

func _herbs(hook: Vector3, peppers: bool) -> void:
	var knot := hook-Vector3.UP*0.32
	_spar(WICKER,hook,knot,0.017)
	for i in 12:
		var a := i*2.4
		var tip := knot+_rad(a,0.08+0.13*sin(a*3),-0.28-i*0.046)
		var x := _rad(a+PI/2,0.071,0)
		var mid := knot.lerp(tip,0.65)+_rad(a,0.07,0)
		_quad(LEAF,tip,mid-x,knot,mid+x)
		_quad(LEAF,tip,mid+x,knot,mid-x)
		if peppers:
			_course(APPLE,tip,0.008,0.064,0.19,6)
			_course(APPLE,tip+Vector3.UP*0.19,0.064,0,0.055,6)
	_course(WICKER,knot-Vector3.UP*0.11,0.062,0.045,0.082)

func _cloth_stack(base: Vector3, dye: int) -> void:
	for i in 5:
		var centre := base+Vector3(0.038*sin(i*3.7),i*0.114,0.038*cos(i*2.4))
		var fabric: int = [MADDER,JADE,LINEN,INDIGO,dye][i]
		_box(fabric,centre,Vector3(0.66,0.11,0.69))
		var fold := centre+Vector3(0,0.055,0.344)
		_spar(fabric,fold-Vector3.RIGHT*0.33,fold+Vector3.RIGHT*0.33,0.055)

func _table(centre: Vector3, span: float) -> void:
	_contact(centre,span*0.96,1.43)
	for side: float in [-1,1]:
		for end: float in [-1,1]:
			var leg := centre+Vector3(side*(span/2-0.16),0,end*0.44)
			_box(OAK,leg,Vector3(0.13,1.12,0.13))
			_box(IRON,leg+Vector3.UP*0.81,Vector3(0.15,0.065,0.15))
		_box(OAK,centre+Vector3(0,0.91,side*0.51),Vector3(span,0.19,0.11))
	for j in 4:
		_box(OAK,centre+Vector3(0,1.1,(j-1.5)*0.303),Vector3(span,0.105,0.294))

# Keep the soft contact pass with the facade, out of the solid geometry.
func _contact(at: Vector3, width: float, depth: float) -> void:
	var x := Vector3.RIGHT*width
	var z := Vector3.BACK*depth
	var centre := at+Vector3.UP*0.014
	_quad(CONTACT,centre-x-z,centre+x-z,centre+x+z,centre-x+z)

func _flush_contacts(row: ELModel, placement: Transform3D) -> void:
	if _contact_material == null:
		var mask := Image.create_empty(64,64,false,Image.FORMAT_RGBA8)
		for y in 64:
			for x in 64:
				var r := Vector2(x-31.5,y-31.5).length()/32
				mask.set_pixel(x,y,Color(0.035,0.023,0.02,0.65*(1.0-smoothstep(0.24,1.0,r))))
		mask.generate_mipmaps()
		_contact_material = StandardMaterial3D.new()
		_contact_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_contact_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_contact_material.albedo_texture = ImageTexture.create_from_image(mask)
	var shade := MeshInstance3D.new()
	shade.mesh = _commit(_batch[CONTACT])
	_batch.erase(CONTACT)
	shade.material_override = _contact_material
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shade.transform = placement
	row.add_child(shade)

func _drape(at: Vector3, fabric: int) -> void:
	for i in 16:
		var a := at+Vector3((i-8)*0.051,0,0.04*sin(i*1.22))
		var b := at+Vector3((i-7)*0.051,0,0.04*sin((i+1)*1.22))
		var c := a+Vector3(0,-0.73+0.06*cos(i*0.42),0.065)
		var d := b+Vector3(0,-0.73+0.06*cos((i+1)*0.42),0.065)
		var hem := Vector3.UP*0.044
		var uv := Rect2(i/16.0,0,1.0/16,1)
		_quad(fabric,b,a,a+Vector3.FORWARD,b+Vector3.FORWARD,uv)
		_quad(fabric,d+hem,c+hem,a,b,uv)
		_quad(OCHRE,d,c,c+hem,d+hem)

func _wares(centre: Vector3, side: float, dye: int) -> void:
	var table := centre+Vector3.UP*1.205
	if side < 0:
		_drape(table+Vector3(0.13,0.012,0.66),LINEN if dye != INDIGO else JADE)
	var pottery := dye == INDIGO or (dye == MADDER and side < 0)
	if pottery:
		_vessel(table+Vector3(0.32*side,0,-0.23),CLAY,1.06,0.32,true)
		_vessel(table+Vector3(-0.33*side,0,-0.22),JADE,0.76,0.27,false)
		for j in 3:
			var glaze: int = [CLAY,LINEN,OCHRE][j]
			_vessel(table+Vector3((j-1)*0.42,0,0.32),glaze,0.43+j*0.089,0.17,j==1)
		var jar := centre+Vector3(side*0.39,0,0.77)
		_contact(jar,0.51,0.48)
		_vessel(jar,CLAY,0.92,0.3,true)
	else:
		_cloth_stack(table+Vector3(side*0.43,0,0.08),dye)
		for j in 3:
			var bolt := table+Vector3(-side*(0.14+0.31*j),0.16,0.56-0.05*j)
			var fabric: int = [MADDER,JADE,INDIGO][j]
			_bolt(bolt,fabric,0.154)
			if j < 2:
				_bolt(bolt+Vector3(-side*0.15,0.263,-0.1),LINEN if j == 0 else dye,0.154)
		_basket(centre+Vector3(side*0.41,0,0.79),0.34,LEAF)
	_basket(centre+Vector3(-side*0.33,0,1.13),0.44,APPLE if side > 0 else OCHRE)

# Open timber stalls straddle the original threshold. Keep them in the house
# mesh group so camera cutaways remove the whole storefront together.
func _storefront(width: float, dye: int) -> void:
	_awning(width-0.08,dye)
	var inner := 1.15
	var outer := width*0.5-0.23
	var span := outer-inner
	for side: float in [-1,1]:
		var centre := Vector3(side*(inner+outer)*0.5,0,0)
		_box(OAK,centre,Vector3(span,3.54,0.25))
		_box(DIM,centre+Vector3(0,1.11,0.15),Vector3(span-0.16,2.2,0.06))
		for bar in 3:
			_box(OAK,centre+Vector3((bar-1)*span/4,1.11,0.19),Vector3(0.054,2.2,0.09))
		_box(OAK,centre+Vector3(0,2.86,0.22),Vector3(span,0.11,0.09))
		_box(OAK,centre+Vector3(0,1.76,0.46),Vector3(span,0.11,0.59))
		for j in 3:
			var at := centre+Vector3((j-1)*span*0.29,1.87,0.48)
			if dye == OCHRE:
				_bolt(at+Vector3(0,0.24,0.38),MADDER if j == 1 else JADE,0.24)
			else:
				_vessel(at,CLAY if j != 1 else LINEN,0.65+j*0.12,0.215,false)
		var table := centre+Vector3.BACK*1.66
		_table(table,span)
		_wares(table,side,dye)
		_herbs(centre+Vector3(0.17*side,3.52,2.38),side > 0)
		_herbs(centre+Vector3(-0.46*side,3.52,2.38),side < 0)

func _street_details() -> void:
	# Hewn limestone benches on flared piers beside the lanterns.
	for site: Vector3 in [Vector3(339,314,0),Vector3(378,538,PI),Vector3(611,250,-PI/2)]:
		for side: float in [-1,1]:
			var pier := Vector3(side*0.91,0,0)
			_course(STONE,pier,0.52,0.32,0.23)
			_course(TRIM,pier+Vector3.UP*0.23,0.32,0.45,0.39)
			_course(COBALT,pier+Vector3.UP*0.26,0.35,0.37,0.07)
		_box(SLATE,Vector3.UP*0.62,Vector3(2.8,0.1,0.92))
		_box(BRASS,Vector3.UP*0.69,Vector3(2.88,0.04,0.98))
		_box(TRIM,Vector3.UP*0.72,Vector3(2.97,0.24,1.05))
		var post := Vector3(1.95,0,0)
		_box(PLINTH,post,Vector3(0.55,0.39,0.55))
		_box(SLATE,post+Vector3.UP*0.38,Vector3(0.62,0.09,0.62))
		_course(BRASS,post+Vector3.UP*0.47,0.26,0.15,0.24)
		_course(IRON,post+Vector3.UP*0.39,0.16,0.08,2.48)
		for height: float in [0.71,2.62,2.79]:
			_course(BRASS,post+Vector3.UP*height,0.18,0.17,0.066)
		_course(BRASS,post+Vector3.UP*2.87,0.15,0.39,0.18,4)
		_box(LANTERN,post+Vector3.UP*3.05,Vector3(0.44,0.61,0.44))
		for height: float in [3.05,3.54,3.64]:
			_box(IRON,post+Vector3.UP*height,Vector3(0.51,0.04,0.51))
		for x: float in [-0.22,0.22]:
			for z: float in [-0.22,0.22]:
				_box(IRON,post+Vector3(x,3.05,z),Vector3(0.045,0.61,0.045))
				_spar(BRASS,post+Vector3(x,3.06,z),post+Vector3(-x,3.54,z),0.018)
				_spar(BRASS,post+Vector3(x,3.06,z),post+Vector3(x,3.54,-z),0.018)
		_course(COBALT,post+Vector3.UP*3.66,0.55,0,0.42,4)
		_course(BRASS,post+Vector3.UP*4.01,0.1,0.04,0.19)
		var bench := _finish("StreetBench")
		bench.set_meta("sightline_only",true)
		bench.position = _plan(Vector2(site.x,site.y))
		bench.rotation.y = site.z

func _paving_triangle(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	for point: Vector3 in [a,b,c]:
		tool.set_uv(Vector2.ONE*0.5+Vector2(point.x,point.z)/(2*RADIUS))
		# A shallow crest hides the road's outer edge from the battle camera.
		tool.add_vertex(point+Vector3.UP*_rise(point.length()))

# The paved mesh interpolates the crest between concentric rings.
func _surface_height(distance: float) -> float:
	var inner := 0.0
	for outer: float in TERRAIN_RINGS:
		if distance <= outer:
			return lerpf(_rise(inner),_rise(outer),inverse_lerp(inner,outer,distance))
		inner = outer
	return _rise(distance)

func _rise(distance: float) -> float:
	return 1.65*smoothstep(34,42,distance)-3.4*smoothstep(42,53,distance)

func _plan(point: Vector2) -> Vector3:
	var delta := (point-PLAN_ORIGIN)/PLAN_SCALE
	return Vector3(delta.y,0,-delta.x)

func _rampart(turn: float, distance: float, extent: float, opening: float) -> void:
	for side: float in [-1,1]:
		var span := extent-opening
		var base := Vector3(side*(opening+span/2),0,-distance)
		_box(WALL,base,Vector3(span,6.6,3.3))
		_box(PLINTH,base,Vector3(span,1.2,3.5))
		_box(COBALT,base+Vector3.UP*6.2,Vector3(span,0.44,3.5))
		_box(TRIM,base+Vector3.UP*6.64,Vector3(span,0.28,3.7))
		for j in int(span/2.5):
			var merlon := Vector3(side*(opening+1.25+j*2.5),6.92,-distance)
			_box(WALL,merlon,Vector3(1.4,1.1,3.3))
			_box(SLATE,merlon+Vector3.UP*1.1,Vector3(1.54,0.17,3.44))
		var wall := _finish("CurtainWall")
		wall.rotation.y = turn
		wall.scale.y = 0.58

func _tower(spot: Vector3, belfry: bool) -> void:
	var h := 12.6 if belfry else 8.4
	_course(PLINTH,Vector3.ZERO,2.52,2.25,1.3)
	_course(WALL,Vector3.UP*1.3,2.25,2.25,h-1.3)
	_course(TRIM,Vector3.UP*(h-3.6),2.4,2.4,0.21)
	for i in 8:
		var face := _rad(i*PI/4,1,0)
		_lancet(face*2.09+Vector3.UP*(h-3.1),face.cross(Vector3.UP),0.51,2.42,GLASS if belfry else DIM)
	_course(COBALT,Vector3.UP*h,2.28,2.65,0.52)
	_course(TRIM,Vector3.UP*(h+0.52),2.65,2.65,0.22)
	_course(TILE,Vector3.UP*(h+0.74),2.8,1.55,1.45)
	_course(TILE,Vector3.UP*(h+2.19),1.55,0.12,4.1)
	_course(BRASS,Vector3.UP*(h+6.29),0.19,0,1.2)
	_course(BRASS,Vector3.UP*(h+2.17),1.63,1.55,0.12)
	var tower := _finish("Belfry" if belfry else "Watchtower")
	tower.position = spot
	tower.scale = (Vector3(1.0,0.8,1.0) if belfry else Vector3(1.68,0.94,1.68))*BUILDING_SCALE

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
	# A finer terrain grid narrows the three-tile roads. Keep the plaza
	# radius and the end of the hall approach fixed in world coordinates.
	const HALF_GRID := 32
	var image := Image.create_empty(2 * HALF_GRID * side, 2 * HALF_GRID * side, false, Image.FORMAT_RGB8)
	var area := Rect2i(ELTileSet.BORDER, ELTileSet.BORDER, side, side)
	# Blend a circular edge across the tiles rather than snapping it to
	# their corners. Continue the street texture through the junctions.
	const PLAZA_RADIUS := 10.0
	var edge_noise := FastNoiseLite.new()
	edge_noise.frequency = 0.16
	var tile_width := RADIUS/HALF_GRID
	var rng := RandomNumberGenerator.new()
	rng.seed = 33
	for y in range(-HALF_GRID,HALF_GRID):
		for x in range(-HALF_GRID,HALF_GRID):
			var centre := (Vector2(x,y)+Vector2.ONE*0.5)*tile_width
			var inside := centre.length() < PLAZA_RADIUS-1.6
			var corners: Array[int] = []
			for offset in [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.ONE, Vector2i.DOWN]:
				var p: Vector2i = Vector2i(x,y) + offset
				# Bend the approaches beyond the gatehouses into the forest.
				var bend := roundi(7.0*smoothstep(20,31,maxi(absi(p.x),absi(p.y))))
				var street := absi(p.y-bend*signi(p.x)) <= 1 or (p.y * RADIUS / HALF_GRID >= -16.0 and absi(p.x+bend) <= 1)
				corners.append(6 if street or inside else 4)
			var plan := tiles.plan(corners, rng.randi_range(0,2))
			if plan.is_empty(): plan = tiles.plan(corners)
			if plan.is_empty(): return null
			var tile := tiles.compose(plan)
			if corners.count(corners[0]) == 4:
				if rng.randi() % 2: tile.flip_x()
				if rng.randi() % 2: tile.flip_y()
			var dest := Vector2i(x+HALF_GRID,y+HALF_GRID)*side
			image.blit_rect(tile, area, dest)
			if not inside and centre.length() <= PLAZA_RADIUS+1.6 and 4 in corners:
				var cobble := tiles.compose(tiles.plan([6,6,6,6],rng.randi_range(0,2)))
				for j in side:
					for i in side:
						var pixel := Vector2i(i,j)
						var point := (Vector2(dest+pixel)+Vector2.ONE*0.5)*tile_width/side-Vector2.ONE*RADIUS
						var d := point.length()+0.23*edge_noise.get_noise_2d(dest.x+i,dest.y+j)
						var weight := 1.0-smoothstep(PLAZA_RADIUS-0.18,PLAZA_RADIUS+0.18,d)
						image.set_pixelv(dest+pixel,image.get_pixelv(dest+pixel).lerp(cobble.get_pixelv(area.position+pixel),weight))
	# Soften the cobbles to the resolution of the original combat sheets.
	# Broad worn patches and contact shade hold the props to the ground
	# even when dynamic shadows are disabled.
	image.resize(2144,2144,Image.INTERPOLATE_LANCZOS)
	_inlay(image)
	var shade := Image.create_empty(128,128,false,Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.frequency = 0.075
	for j in 128:
		for i in 128:
			var at := (Vector2(i,j) + Vector2.ONE*0.5 - Vector2(64,64)) * (2*RADIUS/128.0)
			var edge := maxf(absf(at.x),absf(at.y))
			var shadow := smoothstep(11,30,edge)
			var cloud := noise.get_noise_2d(i,j)
			var dirt := 0.10 + 0.16 * cloud
			var steps := Vector2((at.x-HALL_OFFSET.x)/10.0,(at.y+16.48)/3.8)
			dirt += 0.32*(1.0-smoothstep(0.94,1.22,steps.length()))
			shadow *= 0.88 + 0.55 * cloud
			shade.set_pixel(i,j,Color(0.09,0.12,0.19,clampf(dirt + 0.28 * shadow,0.0,0.7)))
	shade.resize(2144,2144,Image.INTERPOLATE_BILINEAR)
	image.convert(Image.FORMAT_RGBA8)
	image.blend_rect(shade,Rect2i(0,0,2144,2144),Vector2i.ZERO)
	image.generate_mipmaps()
	profile._textures[KEY] = ImageTexture.create_from_image(image)
	return profile._textures[KEY]

# Follow the relief in the original cobbles to their bright centres.
# Select whole stones for the mosaic before filtering and casting shadows.
func _inlay(image: Image) -> void:
	var scale := image.get_width() / (2*RADIUS)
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

func _prop(key: String, spot: Vector3, turn: float, height: float, stretch := Vector3.ONE) -> void:
	var row: Dictionary = _stage._profile.table("TerrObj")[key]
	var model := _stage._add_model(_stage._profile, row.Model, "TerrainObjects/" + row.TextureName)
	if model == null: return
	var box := ELTreeWind.local_bounds(model)
	model.scale = stretch * (height / box.size.y)
	model.rotation.y = turn
	model.position = spot - model.basis * Vector3(box.get_center().x,box.position.y,box.get_center().z)
	_stage._camera_obstacles.append(model)
	_stage._solid_models.append(model)
	for part: MeshInstance3D in model.parts.values():
		if part.mesh == null: continue
		_stage._closeup_parts.append(part)
		if key.begins_with("BlueSettlement") or key == "KFortTower01":
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

func _lamp(model: ELModel, pos: Vector3, reach := 6.4) -> void:
	if _stage._window_lamps.size() >= 24: return
	var lamp := OmniLight3D.new()
	lamp.light_color = Color("ffad5c")
	lamp.position = pos
	lamp.omni_range = reach
	lamp.omni_attenuation = 1.06
	lamp.visible = false
	model.add_child(lamp)
	_stage._window_lamps.append(lamp)

func _finish(label: String, tall := true) -> ELModel:
	var model := ELModel.new()
	model.name = label
	_stage.add_child(model,true)
	_flush(model,tall)
	if tall:
		_stage._solid_models.append(model)
		_stage._camera_obstacles.append(model)
	_stage.objects_loaded += 1
	return model

func _flush(model: ELModel, tall: bool, placement := Transform3D.IDENTITY) -> void:
	for key: int in _batch:
		var mesh := _commit(_batch[key])
		var part := MeshInstance3D.new()
		part.transform = placement
		part.mesh = mesh
		var material := _materials[key] as ShaderMaterial
		if model.name in ["Hall","HallTerrace"] and key in [WALL,TRIM,STONE,SLATE,PLINTH,BRASS,DOOR]:
			material = material.duplicate() as ShaderMaterial
			material.set_shader_parameter("portico",true)
			_stage._lit_materials.append(material)
		part.material_override = material
		part.set_meta("albedo", _materials[key].get_shader_parameter("albedo_texture"))
		if not tall: part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		model.add_child(part)
		model.parts[str(model.parts.size())] = part
		if tall: _stage._closeup_parts.append(part)
	_batch.clear()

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
	# Project each shingled face along the pitch. The apex shares the
	# centre of the base UV span so the courses stay level on tapered roofs.
	var half := maxf(r0,r1)*sin(PI/sides)
	var slope := Vector2(height,(r0-r1)*cos(PI/sides)).length()
	for i in sides:
		var a := TAU * (i - 0.5) / sides
		var b := TAU * (i + 0.5) / sides
		if key == TILE:
			var surface := _tool(TILE)
			var rim := centre+_rad(a,r0,0)
			var peak := centre+_rad(b,r1,height)
			var points := [rim,centre+_rad(b,r0,0),peak]
			if r1 > 0: points.append_array([rim,peak,centre+_rad(a,r1,height)])
			var tangent := _rad(i*TAU/sides+PI/2,1,0)
			for point: Vector3 in points:
				var u := ((point-centre).dot(tangent)+half)/2.5
				surface.set_uv(Vector2(u,slope/1.6 if point.y == centre.y else 0.0))
				surface.add_vertex(point)
			continue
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
	var bar := side * 0.022
	var offset := Vector3.UP.cross(side) * 0.018
	var mid := foot + offset
	var rail := Vector3.UP*0.024
	_quad(TRIM,mid-x-rail*2,mid+x-rail*2,mid+x,mid-x)
	for sign_x: float in [-1,1]:
		var edge := mid + sign_x * x
		_quad(STONE, edge-bar*2, edge+bar*2, edge+bar*2+up, edge-bar*2+up)
		_quad(STONE, edge+up-bar*2, edge+up+bar*2, top+offset+bar*2, top+offset-bar*2)

func _box(key: int, foot: Vector3, size: Vector3) -> void:
	var x := Vector3.RIGHT * size.x * 0.5
	var z := Vector3.BACK * size.z * 0.5
	var y := Vector3.UP * size.y
	# Compensate for the hall’s wider local X axis on the masonry.
	var repeat_size := 1.1 if key in [IRON,BRASS,COBALT,WICKER] else 2.5
	var uv := Rect2(0,0,size.x*_stone_aspect/repeat_size,size.y/repeat_size)
	var side_uv := Rect2(0,0,size.z/repeat_size,size.y/repeat_size)
	var cap_uv := Rect2(0,0,uv.size.x,side_uv.size.x)
	if key == LANTERN:
		uv = Rect2(0,0,1,1)
		side_uv = uv
		cap_uv = uv
	if foot.y > 0.0:
		_quad(key,foot-x+z,foot+x+z,foot+x-z,foot-x-z,cap_uv)
	_quad(key,foot+x+z,foot-x+z,foot-x+z+y,foot+x+z+y,uv)
	_quad(key,foot-x-z,foot+x-z,foot+x-z+y,foot-x-z+y,uv)
	_quad(key,foot+x-z,foot+x+z,foot+x+z+y,foot+x-z+y,side_uv)
	_quad(key,foot-x+z,foot-x-z,foot-x-z+y,foot-x+z+y,side_uv)
	_quad(key,foot-x-z+y,foot+x-z+y,foot+x+z+y,foot-x+z+y,cap_uv)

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
		gable.set_uv(Vector2(half*2*_stone_aspect/2.5,height/2.5))
		gable.add_vertex(foot+(z-x)*side)
		gable.set_uv(Vector2(half*_stone_aspect/2.5,0))
		gable.add_vertex(peak+z*side)
	_box(TIMBER,peak,Vector3(0.13,0.12,deep*2.08))

func _banner(centre: Vector3, width: float, length: float) -> void:
	_box(TIMBER,centre,Vector3(width+0.38,0.12,0.15))
	var edge := Vector3.RIGHT * width * 0.5
	var bottom := centre + Vector3(0,-length,0.1)
	_quad(FLAG,bottom+edge,bottom-edge,centre-edge,centre+edge,Rect2(0,1,1,-1))

# A white stone diamond set in a blue frieze, facing the square.
func _crest(at: Vector3, size: float) -> void:
	var x := Vector3.RIGHT*size/_stone_aspect
	var y := Vector3.UP*size
	_quad(TRIM,at+x,at-y,at-x,at+y)
	var gem := at+Vector3.BACK*0.025
	_quad(COBALT,gem+x*0.6,gem-y*0.6,gem-x*0.6,gem+y*0.6)

# Model the frontages in world units. The plan determines the bay count,
# never the scale of doors, windows or masonry.
func _row(outline: Rect2, turn: float, floors: int, shop_face := -1, dye := INDIGO) -> void:
	var centre := _plan(outline.get_center())
	var size := outline.size/PLAN_SCALE
	var span := (size.y if turn == PI else size.x)-0.44
	var depth := (size.x if turn == PI else size.y)-0.56
	# The inn alone has a third storey under its roof.
	var levels := mini(floors,2)
	var height := GROUND_STOREY+(levels-1)*UPPER_STOREY+0.12
	var body := Vector3(span,height,depth)
	_box(WALL,Vector3.ZERO,body)
	_box(PLINTH,Vector3.ZERO,Vector3(span+0.09,0.42,depth+0.09))
	_box(TRIM,Vector3.UP*0.42,Vector3(span+0.14,0.08,depth+0.14))
	for level in range(1,levels):
		var belt := GROUND_STOREY+(level-1)*UPPER_STOREY
		_box(SLATE,Vector3.UP*belt,Vector3(span+0.16,0.12,depth+0.16))
		_box(TRIM,Vector3.UP*(belt+0.12),Vector3(span+0.22,0.05,depth+0.22))
	_box(BRASS,Vector3.UP*(height-0.27),Vector3(span+0.19,0.05,depth+0.19))
	_box(COBALT,Vector3.UP*(height-0.22),Vector3(span+0.18,0.22,depth+0.18))
	_box(TRIM,Vector3.UP*height,Vector3(span+0.26,0.11,depth+0.26))
	var lamps: Array[Vector3] = []
	for i in 4:
		var normal := Vector3.BACK.rotated(Vector3.UP,i*PI/2).round()
		var width := span if i%2 == 0 else depth
		var face := normal*body*0.5
		var street_end := i%2 == 1 and floors == 2 and centre.dot(normal.rotated(Vector3.UP,turn)) < 0
		var entrance := i == shop_face if floors == 1 and shop_face >= 0 else i == 0 or street_end
		_frontage(face,normal,width,levels,entrance,lamps,i == shop_face)
	# A projecting central gable breaks up the long eave above the front door.
	if floors == 2:
		_roof(Vector3(0,height+0.12,depth/2-0.7),1.53,1.16,1.58)
		_crest(Vector3(0,height+0.62,depth/2+0.48),0.23)
	# The pitch rises independently of the wall height.
	var half := depth/2+0.28
	var rise := 2.78 if floors == 3 else 2.15 if floors == 2 else 1.64
	var left := Vector3(-span/2-0.22,height+0.11,half)
	var right := left+Vector3.RIGHT*(span+0.44)
	var slope := Vector3(0,rise,-half)
	var back := Vector3.FORWARD*(2*half)
	# Hip the ends of the long street houses so slate faces the square too.
	var hip := half*0.78 if floors == 2 else 0.0
	var inset := Vector3.RIGHT*hip
	var ridge_left := left+slope+inset
	var ridge_right := right+slope-inset
	var tiles := _tool(TILE)
	for point: Vector3 in [right,left,ridge_left,right,ridge_left,ridge_right,
			left+back,right+back,ridge_right,left+back,ridge_right,ridge_left]:
		tiles.set_uv(Vector2(point.x/2.5,0.0 if point.y > left.y else slope.length()/1.6))
		tiles.add_vertex(point)
	_box(SLATE,Vector3.UP*(height+rise+0.08),Vector3(span+0.58-2*hip,0.12,0.16))
	for side: float in [-1,1]:
		var end := left if side < 0 else right
		var peak := ridge_left if side < 0 else ridge_right
		var surface := _tool(TILE if hip > 0 else TRIM)
		for point: Vector3 in [end,end+back,peak] if side < 0 else [end+back,end,peak]:
			if hip > 0:
				surface.set_uv(Vector2(point.z/2.5,0.0 if point == peak else Vector2(hip,rise).length()/1.6))
			else:
				surface.set_uv(Vector2(point.z,-point.y)/3.2)
			surface.add_vertex(point)
		if hip == 0:
			var gable := Vector3(side*(span/2+0.24),height+0.25,0)
			_lancet(gable,Vector3.BACK*side,0.45,rise*0.67,DIM)
		var stack := Vector3(span*0.32*side,height+rise-0.55,-0.5)
		_box(PLINTH,stack,Vector3(0.74,1.26,0.51))
		_box(TRIM,stack+Vector3.UP*1.26,Vector3(0.83,0.11,0.6))
		for x: float in [-0.18,0.18]:
			_course(IRON,stack+Vector3(x,1.37,0),0.13,0.11,0.36)
	# Recess the upper rooms into the slate pitch.
	if floors == 3:
		var count := maxi(2,roundi(span/4.0))
		for i in count:
			var foot := Vector3(((i+0.5)/count-0.5)*span,height+0.42,half-0.56)
			_box(TRIM,foot+Vector3.FORWARD*0.92,Vector3(1.69,1.52,1.84))
			_roof(foot+Vector3(0,1.52,-0.92),0.98,1.06,0.72)
			_lancet(foot+Vector3(0,0.19,0.025),Vector3.LEFT,0.44,1.24,DIM)
			_box(SLATE,foot+Vector3(0,0.09,0),Vector3(1.25,0.1,0.2))
	var row := _finish("Townhouse")
	if shop_face >= 0:
		var basis := Basis(Vector3.UP,shop_face*PI/2)
		_storefront(span if shop_face%2 == 0 else depth,dye)
		var placement := Transform3D(basis,basis.z*body*0.5)
		_flush_contacts(row,placement)
		_flush(row,true,placement)
	row.rotation.y = turn
	row.scale = Vector3.ONE*BUILDING_SCALE
	# Scale both wings about their shared corner to preserve the L.
	if floors == 3:
		var join := _plan(Vector2(420,264))
		centre = join+(centre-join)*BUILDING_SCALE
	row.position = centre
	for lamp in lamps: _lamp(row,lamp)

func _frontage(face: Vector3, normal: Vector3, width: float, levels: int, entry: bool, lamps: Array[Vector3], shop: bool) -> void:
	var across := normal.cross(Vector3.UP)
	var height := GROUND_STOREY+(levels-1)*UPPER_STOREY
	for side: float in [-1,1]:
		var pier := face+across*side*(width/2-0.14)
		_box(TRIM,pier+Vector3.UP*0.5,Vector3(0.28,height-0.6,0.28))
		for j in int((height-0.6)/0.54):
			var block := pier+normal*0.04+Vector3.UP*(0.5+j*0.54)
			_box(STONE,block,across.abs()*(0.48 if j%2 else 0.32)+normal.abs()*0.23+Vector3.UP*0.31)
	if entry:
		var foot := face+normal*0.19+Vector3.UP*0.16
		var x := across*0.98
		var y := Vector3.UP*DOOR_HEIGHT
		_box(SLATE,face,across.abs()*2.28+normal.abs()*0.36+Vector3.UP*4.4)
		_box(TRIM,face+Vector3.UP*4.4,across.abs()*2.55+normal.abs()*0.52+Vector3.UP*0.18)
		_quad(DOOR,foot-x,foot+x,foot+x+y,foot-x+y)
		for side: float in [-1,1]:
			var jamb := face+across*side*1.08+normal*0.2
			_box(TRIM,jamb,across.abs()*0.16+normal.abs()*0.18+Vector3.UP*4.4)
			for h: float in [0.16,4.14]:
				_box(STONE,jamb+Vector3.UP*h,across.abs()*0.24+normal.abs()*0.27+Vector3.UP*0.24)
		_box(SLATE,face+normal*0.3,across.abs()*2.55+normal.abs()*0.65+Vector3.UP*0.16)
		var lantern := face+across*1.25+normal*0.36+Vector3.UP*2.46
		_box(IRON,lantern+Vector3.UP*0.46-normal*0.18,normal.abs()*0.44+Vector3(0.08,0.08,0.08))
		_course(IRON,lantern+Vector3.UP*0.32,0.26,0.06,0.14,4)
		_box(LANTERN,lantern,Vector3(0.24,0.32,0.24))
		_box(IRON,lantern-Vector3.UP*0.07,Vector3(0.32,0.07,0.32))
		lamps.append(face+normal*2.85+Vector3.UP*2.64 if shop else lantern+normal*0.86)
		if width > 12:
			lamps.append(face-across*3.6+normal*1.24+Vector3.UP*2.35)
	# Plan both storeys on the same axes. Reserve a full bay above the
	# entry instead of distributing the two rows independently.
	var opening := 1.55 if entry else 0.0
	var available := width/2-opening-0.24
	var bays := maxi(1,roundi(available/1.76)) if available > 1.04 else 0
	var pitch := available/maxi(1,bays)
	if entry and width > 9:
		for side: float in [-1,1]:
			var pier := face+across*side*1.43+normal*0.1
			_box(TRIM,pier,across.abs()*0.19+normal.abs()*0.22+Vector3.UP*(height-0.16))
			for y: float in [0.42,GROUND_STOREY,height-0.38]:
				_box(STONE,pier+Vector3.UP*y,across.abs()*0.32+normal.abs()*0.33+Vector3.UP*0.18)
	for level in levels:
		if shop and level == 0: continue
		var sill := face+normal*0.025+Vector3.UP*(1.12 if level == 0 else GROUND_STOREY+0.34)
		var pane_height := 2.82 if level == 0 else UPPER_STOREY-0.68
		var half_width := minf(0.49,pitch*0.31)
		for i in range(-bays,bays+1):
			if i == 0 and (not entry or level == 0): continue
			var offset := signi(i)*(opening+pitch*(absi(i)-0.5))
			var at := sill+across*offset
			var pane: int = [DIM,GLASS,MEDIUM][(i+bays+level)%3]
			var radius := 0.53 if i == 0 else half_width
			_lancet(at,across,radius,pane_height,pane)
			_box(TRIM,at-Vector3.UP*0.12,across.abs()*(2*radius+0.23)+normal.abs()*0.27+Vector3.UP*0.12)
	var gems := maxi(2,roundi(width/1.65))
	for i in gems:
		var gem := face+across*((i+0.5)/gems-0.5)*width+normal*0.1+Vector3.UP*(height+0.01)
		var dx := across*0.09
		var dy := Vector3.UP*0.09
		_quad(BRASS,gem-dx,gem-dy,gem+dx,gem+dy)

func _hall() -> void:
	_stone_aspect = HALL_SCALE.x/HALL_SCALE.y
	_box(PLINTH,Vector3(0,0,-18),Vector3(16,2.18,10))
	# Concentric elliptical treads meet the straight edge of the landing.
	for i in 12:
		var y := 0.2*i
		var centre := Vector3(0,y,-13)
		var radius := Vector3(6.2-0.26*i,0,4.4-0.36*i)
		for j in 24:
			var a := centre+radius*_rad(j*PI/24,1,0)
			var b := centre+radius*_rad((j+1)*PI/24,1,0)
			var rise := Vector3.UP*0.2
			var lip := Vector3.UP*0.042
			_quad(SLATE,a,b,b+rise-lip,a+rise-lip,Rect2(j*0.2,0,0.2,0.08))
			_quad(TRIM,a+rise-lip,b+rise-lip,b+rise,a+rise,Rect2(j*0.2,0,0.2,0.02))
			# Continuous planar mapping avoids pinching a tile into each wedge.
			var tread := _tool(TRIM)
			for point: Vector3 in [a,b,centre]:
				tread.set_uv(Vector2(point.x,point.z)*0.46)
				tread.add_vertex(point+rise)
	_box(WALL,Vector3(0,2.18,-18),Vector3(16.0,0.22,10))
	for side: float in [-1,1]:
		for i in range(1,4):
			var base := Vector3(side*4.97,0,-9.8-i*0.94)
			_box(PLINTH,base,Vector3(1,1.05+i*0.58,1))
			_box(TRIM,base+Vector3.UP*(1.05+i*0.58),Vector3(1.13,0.18,1.1))
		var post := Vector3(side*4.97,2.39,-11.68)
		_box(SLATE,post,Vector3(0.64,0.12,0.64))
		_box(LANTERN,post+Vector3.UP*0.12,Vector3(0.42,0.65,0.42))
		for dx: float in [-0.21,0.21]:
			for dz: float in [-0.21,0.21]:
				_box(IRON,post+Vector3(dx,0.12,dz),Vector3(0.045,0.65,0.045))
		_box(BRASS,post+Vector3.UP*0.73,Vector3(0.53,0.05,0.53))
		_course(COBALT,post+Vector3.UP*0.77,0.53,0,0.42,4)
	for side: float in [-1,1]:
		var foot := Vector3(6.04*side,0,-10.65)
		_box(SLATE,foot,Vector3(2.26,0.28,2.26))
		_box(PLINTH,foot+Vector3.UP*0.28,Vector3(1.92,1.34,1.92))
		# Stepped cap and recessed brass line give the pale stone a crisp edge.
		_box(STONE,foot+Vector3.UP*0.28,Vector3(2.08,0.12,2.08))
		_box(SLATE,foot+Vector3.UP*1.49,Vector3(2.04,0.11,2.04))
		_box(BRASS,foot+Vector3.UP*1.6,Vector3(2.09,0.04,2.09))
		_box(TRIM,foot+Vector3.UP*1.64,Vector3(2.24,0.16,2.24))
		_box(STONE,foot+Vector3.UP*1.8,Vector3(2.17,0.06,2.17))
		_box(COBALT,foot+Vector3(0,0.4,0.97),Vector3(0.84,1.09,0.05))
		_crest(foot+Vector3(0,0.95,1.01),0.38)
		_course(SLATE,foot+Vector3.UP*1.86,0.83,0.77,0.11,12)
		_course(TRIM,foot+Vector3.UP*1.97,0.77,0.0,0.025,12)
	# The road always terminates at the steps, even when the camera
	# cuts away the tall hall. Keep the low terrace and its lamps separate.
	for side: float in [-1,1]:
		_box(SLATE,Vector3(side*7.85,2.4,-18),Vector3(0.26,0.12,9.98))
		_box(SLATE,Vector3(side*2.88,2.4,-15),Vector3(0.09,0.025,4))
		_box(BRASS,Vector3(side*2.77,2.4,-15),Vector3(0.045,0.03,4))
	var terrace := _finish("HallTerrace",false)
	terrace.position = HALL_OFFSET
	terrace.scale = HALL_SCALE
	terrace.set_meta("keep_foundation",true)
	_stage._solid_models.append(terrace)
	_box(WALL,Vector3(0,2.4,-20),Vector3(16,6.6,6))
	for side: float in [-1,1]:
		for x: float in [2.4,5.9]:
			var foot := Vector3(side*x,2.4,-14)
			_box(SLATE,foot,Vector3(1.15,0.42,1.15))
			_course(TRIM,foot+Vector3.UP*0.42,0.57,0.36,0.33)
			# Fluted stone shafts catch the skylight between the banners.
			for j in 48:
				var a := j*TAU/48
				var b := (j+1)*TAU/48
				var ra := 0.365 if j%3 != 1 else 0.328
				var rb := 0.365 if (j+1)%3 != 1 else 0.328
				_quad(TRIM,foot+_rad(a,ra,0.75),foot+_rad(b,rb,0.75),foot+_rad(b,rb-0.058,5.45),foot+_rad(a,ra-0.058,5.45),Rect2(j/48.0,0,1.0/48,1.6))
			for y: float in [0.78,5.28]:
				_course(SLATE,foot+Vector3.UP*y,0.41,0.41,0.15)
				_course(BRASS,foot+Vector3.UP*(y+0.04),0.42,0.42,0.06)
			_course(TRIM,foot+Vector3.UP*5.45,0.32,0.59,0.45)
			_box(SLATE,foot+Vector3.UP*5.9,Vector3(1.24,0.36,1.24))
		_banner(Vector3(4.14*side,8.5,-13.35),1.86,5.45)
		_box(SLATE,Vector3(side*0.91,2.4,-16.82),Vector3(0.16,5.86,0.45))
		_box(TRIM,Vector3(side*0.91,2.4,-16.68),Vector3(0.09,5.86,0.26))
		_box(BRASS,Vector3(side*2.4,2.87,-14),Vector3(1.0,0.12,1.0))
		_box(WALL,Vector3(side*7.45,2.4,-15.58),Vector3(1.12,6.26,3.05))
		_lancet(Vector3(side*7.45,3.55,-14.03),Vector3.LEFT,0.35,3.72,DIM)
		for x: float in [1.53,3.35,4.14,4.93]:
			_lancet(Vector3(x*side,3.3,-16.97),Vector3.LEFT,0.29,3.6)
	_quad(DOOR,Vector3(0.83,2.4,-16.95),Vector3(-0.83,2.4,-16.95),Vector3(-0.83,8.22,-16.95),Vector3(0.83,8.22,-16.95))
	_box(TRIM,Vector3(0,8.22,-16.76),Vector3(2.15,0.26,0.64))
	_box(COBALT,Vector3(0,8.66,-18),Vector3(16.2,0.52,10.4))
	for i in range(-5,6):
		_crest(Vector3(i*1.46,8.92,-12.76),0.23)
	_box(TRIM,Vector3(0,9.18,-18),Vector3(16.5,0.2,10.8))
	_roof(Vector3(0,9.38,-18),8.35,5.5,4.8)
	for i in range(-2,3):
		_lancet(Vector3(i*0.97,9.64,-12.47),Vector3.LEFT,0.35,3.2-abs(i)*0.74)
	_stone_aspect = 1.0
	var hall := _finish("Hall")
	hall.position = HALL_OFFSET
	hall.scale = HALL_SCALE
	for side: float in [-1,1]:
		_guardian(terrace,Vector3(6.04*side,1.99,-10.65),side)
		_lamp(hall,Vector3(side*3,5.1,-15.3))
		_lamp(terrace,Vector3(side*4.97,3.56,-10.65))

# Retain the painted relief of the feathers, face and hands in stone.
# The two heroes have different UV layouts. Preserve their feather cutouts.
func _carving(profile: ELProfile, texture: String) -> Texture2D:
	var key := "__kinet_carving__"+texture
	if profile._textures.has(key): return profile._textures[key]
	var source := profile.texture(texture)
	if source == null: return LIMESTONE
	var image := ELTexture.uncompressed(source.get_image())
	if image == null: return LIMESTONE
	if image.has_mipmaps(): image.clear_mipmaps()
	var grain := FastNoiseLite.new()
	grain.frequency = 0.24
	for y in image.get_height():
		for x in image.get_width():
			var pixel := image.get_pixel(x,y)
			var relief := pixel.get_luminance()
			var tone := 0.48+0.49*sqrt(relief)+0.04*grain.get_noise_2d(x,y)
			image.set_pixel(x,y,Color(tone,tone,tone,pixel.a))
	image.generate_mipmaps()
	profile._textures[key] = ImageTexture.create_from_image(image)
	return profile._textures[key]

# Some narrow side faces in the source figures share an entire UV edge.
# Unfold only those triangles into a small patch of the carving, leaving
# the shared animated mesh and its painted front faces untouched.
func _carved_mesh(source: ArrayMesh, frame: int) -> ArrayMesh:
	var arrays: Array = source.get_meta("source_arrays")
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var seams := {}
	for i in range(0,indices.size(),3):
		var a := uv[indices[i]]
		var b := uv[indices[i+1]]
		var c := uv[indices[i+2]]
		if absf((b-a).cross(c-a)) < 1e-10: seams[i] = true
	if seams.is_empty(): return source
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	if source.has_meta("morph_positions"):
		var frames: Array = source.get_meta("morph_positions")
		var pose := mini(frame,frames.size()-1)
		vertices = frames[pose]
		normals = source.surface_get_blend_shape_arrays(0)[pose][Mesh.ARRAY_NORMAL]
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0,indices.size(),3):
		var origin := uv[indices[i]]
		for j in 3:
			var index := indices[i+j]
			var tex := uv[index]
			if seams.has(i):
				tex = origin+Vector2(0.009 if j == 1 else 0.0,0.009 if j == 2 else 0.0)
			surface.set_uv(tex)
			surface.set_normal(normals[index])
			surface.add_vertex(vertices[index])
	surface.index()
	var mesh := surface.commit()
	mesh.set_meta("source_arrays",mesh.surface_get_arrays(0))
	return mesh

# Pose each winged Kinet once, independently of the live combatants.
func _guardian(terrace: ELModel, pedestal: Vector3, side: float) -> void:
	var profile := _stage._profile
	var hero := "BlueWingedMale1" if side < 0 else "BlueWingedFemale1"
	var row: Dictionary = profile.table("HeroTemplates").get(hero,{})
	if row.is_empty():
		_stage.errors.append("Missing Kinet guardian "+hero)
		return
	var texture: String = "Heroes/"+row.Texture
	var statue := _stage._add_model(profile,row.Model,texture)
	if statue == null: return
	statue.name = "Guardian"+hero
	var material := _materials[EFFIGY].duplicate() as ShaderMaterial
	var stone := _carving(profile,texture)
	material.set_shader_parameter("albedo_texture",stone)
	_stage._lit_materials.append(material)
	var pose := 0
	if statue.play("cidle"):
		pose = floori(statue.clip_frames()*0.25)
		statue.apply_frame(pose)
	statue.set_process(false)
	var bounds := ELTreeWind.local_bounds(statue)
	statue.scale = Vector3.ONE * (4.25 / bounds.size.y)
	statue.rotation.y = -side*0.43
	statue.position = terrace.transform*pedestal-Vector3.UP*(bounds.position.y*statue.scale.y+0.02)
	for part: MeshInstance3D in statue.parts.values():
		if part.mesh == null: continue
		part.mesh = _carved_mesh(part.mesh,pose)
		part.material_override = material
		part.set_meta("albedo",stone)
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		_stage._closeup_parts.append(part)
	# Only the statue itself can obstruct a shot, independently of the hall.
	statue.reparent(terrace, true)
	_stage._solid_models.append(statue)
	_stage._camera_obstacles.append(statue)

func _gate(turn: float, distance: float, main: bool) -> void:
	# The arch mesh is authored around Z = -16.
	var size := Vector3(1.05,1.06,1.48) if main else Vector3(0.88,0.98,0.94)
	var offset := Vector3.FORWARD*(distance-16.0*size.z)
	# Open, vaulted passage with a raised grille. The towers overlap the
	# ends of the arch so there are no cracks from oblique cameras.
	for side: float in [-1,1]:
		var base := Vector3(5.35*side,0,-16)
		if _stage._profile.table("TerrObj").has("KFortTower01"):
			_prop("KFortTower01",(base*size+offset).rotated(Vector3.UP,turn),turn,9.4*size.y,size/size.y)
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
		var foot := Vector3(j*0.43,5.21,-14.5)
		_box(IRON,foot,Vector3(0.13,2.04,0.15))
		_course(IRON,foot-Vector3.UP*0.48,0,0.17,0.48,4)
	for y: float in [5.46,6.09]:
		_box(IRON,Vector3(0,y,-14.49),Vector3(5,0.12,0.18))
	var gate := _finish("TownGate")
	gate.rotation.y = turn
	gate.scale = size
	gate.position = offset.rotated(Vector3.UP,turn)
	for side: float in [-1,1]: _lamp(gate,Vector3(side*3.1,2.75,-12.25))
