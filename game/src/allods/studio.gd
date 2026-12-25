class_name ELAllodsStudio
extends RefCounted
## When the optional local high-resolution folio is absent, photograph the
## installed models on the GPU. Nothing extracted is installed or exported.
const Looks = preload("res://src/allods/looks.gd")
const FOCUS := {
	"IC01": {"clip":"cidle01", "phase":0.25, "yaw":32, "pitch":9, "part":"hd", "span":1.42, "y":-0.09, "roll":2, "x":-0.02, "strength":0.9},
	"IC02": {"clip":"cidle", "phase":0.323, "yaw":28, "pitch":14, "span":1.75, "roll":-2, "strength":1.41, "part":"bd01", "x":0.026, "y":-0.04},
	"IC03": {"clip":"cflight02", "phase":0.4, "yaw":16, "part":"hd", "pitch":-40, "span":1.88, "y":-0.069, "x":-0.042, "roll":-4, "strength":0.94},
	"IC04": {"clip":"cidle", "phase":0.25, "yaw":42, "pitch":2, "part":"hd", "span":0.635, "y":-0.39, "roll":3, "x":-0.103, "strength":1.09},
	"IC05": {"clip":"uattack01", "phase":0.37, "yaw":38, "pitch":-3, "part":"hd", "span":1.36, "y":-0.106, "roll":3, "x":-0.044, "strength":0.89},
	"IC06": {"clip":"cidle", "phase":0.46, "yaw":-29, "pitch":8, "part":"hd", "span":1.4, "y":-0.065, "roll":-5, "x":0.045, "strength":0.98},
	"IC07": {"clip":"uattack", "phase":0.47, "yaw":31, "pitch":-5, "part":"hd", "span":1.32, "y":-0.077, "roll":-6, "x":-0.033},
	"IC08": {"clip":"cidle", "phase":0.25, "yaw":25, "pitch":8, "part":"hd", "span":1.42, "y":-0.082, "roll":-10, "x":-0.037},
	"IC09": {"clip":"uattack", "phase":0.7, "yaw":-24, "pitch":3, "part":"hd", "span":1.29, "y":-0.123, "x":0.048, "roll":-3, "strength":0.92},
	"IC10": {"clip":"uattack", "phase":0.62, "yaw":20, "pitch":19, "part":"hd", "span":1.3, "y":0.028, "x":-0.04, "roll":11},
	"IC11": {"clip":"cidle01", "phase":0.255, "yaw":-28, "pitch":3, "part":"hd", "span":1.21, "y":-0.119, "x":0.038, "roll":-5, "strength":0.98},
	"IC12": {"clip":"uattack01", "phase":0.14, "yaw":24, "pitch":1, "part":"hd", "span":1.67, "y":-0.08, "x":-0.046, "roll":10, "strength":0.93},
	"IC13": {"clip":"uattack", "phase":0.48, "yaw":-23, "pitch":10, "part":"hd", "span":1.4, "y":-0.11, "roll":-3},
	"IC14": {"clip":"cidle", "phase":0.46, "yaw":-41, "pitch":5, "part":"hd", "span":1.29, "y":-0.075, "x":0.048, "roll":4, "strength":0.84},
	"IC15": {"clip":"uattack", "phase":0.32, "yaw":25, "pitch":3, "part":"hd", "span":1.33, "y":-0.095, "x":0.009, "roll":11, "strength":0.87},
	"IC16": {"clip":"cidle01", "phase":0.285, "yaw":-36, "pitch":1, "part":"hd", "span":1.46, "y":-0.09, "roll":7, "x":0.06},
	"IC17": {"clip":"uattack", "phase":0.35, "yaw":34, "pitch":8, "span":0.66, "y":0.213, "roll":-4, "x":-0.006},
	"IC18": {"clip":"cidle", "phase":0.25, "yaw":11, "pitch":4, "part":"hd", "span":1.39, "y":-0.096, "x":0.027, "roll":0, "strength":0.95},
	"IC19": {"clip":"cidle", "phase":0.46, "yaw":-11, "pitch":3, "part":"hd", "span":3.04, "y":-0.229, "strength":0.88, "x":-0.042},
	"IC20": {"clip":"cidle", "phase":0.46, "yaw":-25, "pitch":6, "span":0.666, "y":0.236, "roll":-9, "x":0.082, "strength":0.89},
	"IC21": {"clip":"uattack", "phase":0.285, "yaw":34, "pitch":4, "part":"hd", "span":1.6, "y":-0.089, "roll":3, "x":-0.032},
	"IC22": {"clip":"uattack", "phase":0.48, "yaw":-21, "pitch":2, "span":0.774, "y":0.143, "roll":6, "x":-0.046},
	"IC23": {"clip":"cidle01", "phase":0.25, "yaw":26, "pitch":-11, "part":"hd", "span":0.916, "y":-0.083, "roll":2, "x":0.054},
	"IC24": {"clip":"cidle", "phase":0.42, "yaw":-17, "pitch":7, "part":"hd", "span":2.28, "y":-0.137, "x":0.005, "roll":8, "strength":0.93},
	"IC25": {"clip":"cidle", "phase":0.25, "yaw":34, "pitch":-6, "part":"hd", "span":1.45, "y":-0.09, "x":-0.012, "roll":7, "strength":0.93},
	"IC26": {"clip":"uattack02", "phase":0.64, "yaw":28, "pitch":5, "part":"hd", "span":1.45, "y":-0.09, "roll":-4, "x":0},
	"IC27": {"clip":"uattack", "phase":0.32, "yaw":41, "pitch":3, "part":"hd", "span":1.253, "y":-0.026, "roll":-9, "x":-0.023},
	"IC28": {"clip":"cidle01", "phase":0.25, "yaw":30, "pitch":4, "part":"hd", "span":1.21, "y":-0.08, "roll":5, "x":-0.021},
	"IC29": {"clip":"cidle", "phase":0.25, "yaw":21, "pitch":1, "part":"hd", "span":1.05, "y":-0.18, "roll":2, "x":0, "strength":0.94},
	"IC30": {"clip":"uattack01", "phase":0.36, "yaw":17, "pitch":-8, "part":"hd", "span":1.27, "y":-0.052, "x":0.013, "roll":8, "strength":1.08},
	"IS07": {"yaw":162, "pitch":-23, "roll":163, "span":1.1, "strength":0.96, "y":0.04},
	"IS13": {"yaw":192, "pitch":39, "roll":-159, "x":-0.193, "y":0.51, "span":0.6, "strength":1.15},
	"IS14": {"yaw":165, "pitch":16, "roll":150, "span":1.04, "strength":0.8, "y":-0.02},
	"IS15": {"yaw":25, "pitch":2, "roll":-173, "span":1.13, "strength":0.86, "y":0.04},
	"IS16": {"yaw":148, "pitch":4, "roll":-162, "span":1.16, "y":0.04},
	"IS17": {"yaw":174, "pitch":6, "roll":-179, "span":1.07, "y":0.04},
	"IS18": {"yaw":144, "pitch":-5, "roll":-161, "span":1.08, "strength":0.93, "y":0.04},
	"IS20": {"yaw":33, "pitch":6, "roll":23, "span":1.1, "strength":0.84},
	"IE01": {"yaw":-39, "pitch":22, "roll":-10, "span":1.13, "strength":0.88},
	"IE02": {"yaw":65, "pitch":16, "roll":12, "span":1.14, "strength":0.95},
	"IE03": {"yaw":14, "pitch":-24, "roll":95, "x":-0.38, "y":0.54, "span":0.58, "strength":1},
	"IE04": {"yaw":167, "pitch":4, "roll":-174, "span":1.1, "strength":0.9, "x":0, "y":-0},
	"IE05": {"yaw":150, "pitch":10, "roll":-164, "span":1.13, "strength":0.86, "y":0.04},
	"IE06": {"yaw":65, "pitch":21, "roll":-148, "span":1.1, "strength":0.83, "x":0, "y":-0},
	"IE07": {"span":1.0, "x":0, "y":0, "yaw":-169, "pitch":8, "roll":-179},
	"IE08": {"yaw":158, "pitch":4, "roll":171, "span":1.1, "strength":0.92, "y":0.04},
	"IE20": {"yaw":-163, "pitch":-17, "roll":151, "span":1.1, "y":0.04},
	"IL01": {"clip":"uattack02", "phase":0.64, "yaw":26, "pitch":5, "part":"hd", "span":1.33, "y":-0.063, "roll":-4, "x":-0.051, "strength":1},
	"IL02": {"clip":"uattack02", "phase":0.48, "yaw":-31, "pitch":-10, "part":"hd", "span":1.26, "y":-0.06, "x":0},
	"IL03": {"clip":"uattack", "phase":0.622, "yaw":-8, "part":"hd", "pitch":13, "span":2, "y":-0.131, "x":-0.09, "roll":-6, "strength":0.94, "fov":15},
	"IL04": {"clip":"ucast03", "phase":0.26, "yaw":21, "pitch":10, "part":"hd", "span":1.49, "y":-0.1, "roll":9, "x":-0.046, "strength":0.94},
	"IL05": {"clip":"cidle", "phase":0.29, "yaw":-36, "pitch":1, "part":"hd", "span":1.47, "y":-0.086, "roll":-7, "x":0.045},
	"IL08": {"yaw":172, "pitch":-7, "roll":-179, "span":1.07, "y":0.04},
	"IL09": {"span":0.93, "yaw":-155, "pitch":-18, "x":0, "y":-0, "roll":-106, "strength":0.95},
	"IL12": {"yaw":22, "pitch":4, "roll":172, "span":1.13, "strength":1.11, "y":0.04},
	"D00": {"clip":"cidle01", "part":"hd", "phase":0.14, "span":1.55, "yaw":19, "pitch":7, "y":-0.07},
	"D02": {"clip":"cidle01", "part":"hd", "phase":0.14, "span":1.55, "yaw":19, "pitch":7, "y":-0.07},
	"D03": {"clip":"cidle01", "part":"hd", "phase":0.14, "span":1.55, "yaw":19, "pitch":7, "y":-0.07},
	"D04": {"clip":"cidle01", "part":"hd", "phase":0.14, "span":1.55, "yaw":19, "pitch":7, "y":-0.07},
	"D05": {"clip":"cidle01", "part":"hd", "phase":0.14, "span":1.55, "yaw":19, "pitch":7, "y":-0.07},
	"D06": {"clip":"cidle01", "part":"hd", "phase":0.14, "span":1.55, "yaw":19, "pitch":7, "y":-0.07},
	"D07": {"clip":"cidle01", "part":"hd", "phase":0.14, "span":1.05, "yaw":19, "pitch":7, "y":-0.07},
	"D08": {"clip":"cidle01", "part":"hd", "phase":0.14, "span":1.55, "yaw":19, "pitch":7, "y":-0.07},
	"D09": {"clip":"cidle01", "part":"hd", "phase":0.14, "span":1.55, "yaw":19, "pitch":7, "y":-0.07},
	"D10": {"clip":"cidle01", "part":"hd", "phase":0.14, "span":1.55, "yaw":19, "pitch":7, "y":-0.07},
	"D11": {"clip":"cidle01", "part":"hd", "phase":0.14, "span":1.05, "yaw":19, "pitch":7, "y":-0.07},
	"D12": {"clip":"cidle01", "part":"hd", "phase":0.14, "span":1.55, "yaw":19, "pitch":7, "y":-0.07},
	"D13": {"clip":"cidle01", "part":"hd", "phase":0.14, "span":1.55, "yaw":-19, "pitch":7, "y":-0.07},
	"D14": {"clip":"cidle01", "part":"hd", "phase":0.14, "span":1.55, "yaw":19, "pitch":7, "y":-0.07},
}

static func _model(profile: ELAllodsProfile, key: String, shot: Dictionary) -> Node3D:
	if Looks.ITEMS.has(key):
		var pack: Dictionary=profile.packs[ELAllodsModels.folder(key)]
		var model: String=Looks.ITEMS[key]
		var fig:=ELAllodsModels.figure(pack.figures.read(model+".fig"),Vector3.ZERO)
		var tex:=ELAllodsModels.layer(pack,"unhuma",profile.definitions[key].skin)
		if fig.is_empty() or not tex: return null
		var item:=MeshInstance3D.new()
		item.mesh=ELFigure.mesh(fig)
		var mat:=ELFigure.material(ImageTexture.create_from_image(tex))
		var k:=4.0
		if model.begins_with("initwe") or model.begins_with("initarhl"): k=2.0
		elif model.begins_with("initar"): k=1.0
		mat.uv1_scale=Vector3(k,k,1)
		mat.uv1_offset=Vector3(0,1.0-k,0)
		item.material_override=mat
		return item
	var figure:=ELModel.new()
	var template:="island_"+key.to_lower()
	var second:=template+"-kit" if Looks.ACTORS[key].has("second") else ""
	if not figure.build(profile,template,template,second):
		figure.free()
		return null
	if shot.has("clip"): figure.play("snapshot")
	figure.frame=(figure.clip_frames()-1)*float(shot.get("phase",0.05))
	figure.apply_frame(figure.frame)
	figure.playing=false
	figure.set_process(false)
	return figure

static func _frame(camera: Camera3D, model: Node3D, shot: Dictionary) -> void:
	var basis:=Basis(Vector3.RIGHT,PI/2) if model is MeshInstance3D else Basis.IDENTITY
	basis*=Basis(Vector3.UP,deg_to_rad(shot.get("yaw",22.0)))*Basis(Vector3.RIGHT,-deg_to_rad(shot.get("pitch",7.0)))*Basis(Vector3.BACK,deg_to_rad(shot.get("roll",0.0)))
	var all:=AABB()
	var detail:=AABB()
	var targets: Dictionary=model.parts if model is ELModel else {"item":model}
	var transform:=Transform3D(basis.inverse(),Vector3.ZERO)
	for part: String in targets:
		var mesh: MeshInstance3D=targets[part]
		if mesh.mesh==null: continue
		var bounds: AABB=model.posed_part_bounds(part) if model is ELModel else mesh.get_aabb()
		var box: AABB=transform*mesh.transform*bounds
		if not (model is ELModel and model._previous_morphs.has(part)):
			var points: PackedVector3Array=(transform*mesh.transform)*mesh.mesh.get_faces()
			if points.is_empty(): continue
			box=AABB(points[0],Vector3.ZERO)
			for p in points: box=box.expand(p)
		all=box if all.size==Vector3.ZERO else all.merge(box)
		if part==shot.get("part","") or (part.begins_with("hr.") and shot.get("part","")=="hd"):
			detail=box if detail.size==Vector3.ZERO else detail.merge(box)
	if detail.size==Vector3.ZERO: detail=all
	var width:=maxf(0.001,maxf(detail.size.x,detail.size.y)*float(shot.get("span",1.33)))
	var aim:=detail.get_center()+Vector3(shot.get("x",0.0),shot.get("y",-0.04),0.0)*width
	camera.near=maxf(0.001,0.005*width)
	camera.far=maxf(12,all.size.length()*14)
	var fov:=float(shot.get("fov",25.0 if model is ELModel else 0.0))
	if fov==0:
		camera.projection=Camera3D.PROJECTION_ORTHOGONAL
		camera.size=width
		aim.z+=all.size.length()*3
	else:
		camera.projection=Camera3D.PROJECTION_PERSPECTIVE
		camera.fov=fov
		aim.z+=width*0.5/tan(deg_to_rad(fov*0.5))+detail.size.z*0.49*float(shot.get("depth",0.7))
	camera.transform=Transform3D(basis,basis*aim)

## A cutout against the original sky and rune sheet. The model stays
## in 3D while the viewport is exposed, including its animated subparts.
const BACKDROP := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform sampler2D clouds : filter_linear, source_color;
uniform sampler2D runes : filter_linear;
uniform vec3 ink : source_color;
uniform float runic = 0.1;
uniform bool wisp = false;
uniform float haze = 0.0;

float spark(vec2 xy, vec2 at, float width) {
	vec2 delta = abs(xy-at);
	float d = dot(delta,delta) / (width*width);
	float cross_light = exp(-24.0*delta.x*delta.y/(width*width));
	return exp(-d*0.45)*cross_light + 0.24*exp(-d*0.12);
}

void vertex() {
	POSITION = vec4(VERTEX.xy, CLIP_SPACE_FAR, 1.0);
}
void fragment() {
	vec2 delta = UV-vec2(0.5);
	float light = clamp(1.0-1.85*dot(delta,delta),0.0,1.0);
	float cloud = texture(clouds,vec2(UV.x*0.65+0.15,0.43-UV.y*0.36)).g;
	vec2 glyph = vec2(UV.x*0.62,0.99-UV.y*0.44);
	float etching = length(texture(runes,glyph).rgb);
	vec3 color = ink * (0.25 + light * (0.55 + cloud*0.75) + light*runic*etching);
	// Behind a thing lies a brighter sky than behind a creature.
	color = mix(color, mix(ink, vec3(0.6,0.64,0.72), 0.08 + cloud*0.3) * (0.35 + light*0.75) * (0.6 + cloud*1.2), haze);
	if (wisp) {
		float glow = exp(-14.0*dot(delta,delta));
		float spots = spark(UV,vec2(0.76,0.24),0.065) + spark(UV,vec2(0.22,0.62),0.047);
		spots += spark(UV,vec2(0.71,0.78),0.025) + spark(UV,vec2(0.18,0.34),0.021);
		color += vec3(0.18,0.8,0.45)*(glow+spots) + vec3(0.44,0.62,0.39)*spots*spots;
	}
	ALBEDO = color;
}
"""

static func _backdrop(view: SubViewport, profile: ELAllodsProfile) -> ShaderMaterial:
	var panel:=MeshInstance3D.new()
	var plane:=QuadMesh.new()
	plane.size=Vector2(2,2)
	panel.mesh=plane
	panel.extra_cull_margin=100.0
	panel.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat:=ShaderMaterial.new()
	mat.shader=Shader.new()
	mat.shader.code=BACKDROP
	panel.material_override=mat
	view.add_child(panel)
	var runes:=ELAllodsModels.picture(profile.packs.EI.textures.read("modifiers.mmp"))
	var sky:=ELAllodsModels.picture(profile.packs.EI.textures.read("sky03.mmp"))
	if runes: mat.set_shader_parameter("runes",ImageTexture.create_from_image(runes))
	if sky: mat.set_shader_parameter("clouds",ImageTexture.create_from_image(sky))
	return mat

## The colour of the sky behind a thing, blue where none is given.
const SKIES := {"IE01":"6a9068", "IE02":"6a9480", "IE04":"b87482", "IE05":"4a968c", "IE06":"5a94a0", "IE07":"b08a50", "IE20":"8a78b4", "IL08":"8c4894",
	"IL12":"7c80b8", "IS07":"b88446", "IS13":"b05666", "IS14":"3c8a74", "IS16":"7c78b4", "IS17":"6c9078", "IS18":"4a968c"}

## A viewport with the camera, sky and lights every picture is taken with.
static func _room(parent: Node, profile: ELAllodsProfile, size: Vector2i) -> Dictionary:
	var view:=SubViewport.new()
	view.size=size
	view.own_world_3d=true
	view.msaa_3d=Viewport.MSAA_4X
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	parent.add_child(view)
	var camera:=Camera3D.new()
	var env:=Environment.new()
	var background:=_backdrop(view,profile)
	env.background_mode=Environment.BG_COLOR
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color(1.0,0.93,0.98)
	env.ambient_light_energy=0.73
	camera.environment=env
	view.add_child(camera)
	var light:=DirectionalLight3D.new()
	view.add_child(light)
	var rim:=DirectionalLight3D.new()
	rim.light_color=Color("aeebff")
	rim.light_energy=1.15
	view.add_child(rim)
	return {"view":view,"camera":camera,"background":background,"light":light,"rim":rim}

## One large picture of a character for a menu, or its figure alone on a
## transparent ground when `ink` has no alpha. Null without a GPU.
static func painting(parent: Node, profile: ELAllodsProfile, key: String, size: Vector2i, shot: Dictionary, ink: Color) -> Image:
	if DisplayServer.get_name()=="headless": return null
	var model:=_model(profile,key,shot)
	if not model: return null
	var room:=_room(parent,profile,size)
	var view: SubViewport=room.view
	if ink.a==0:
		view.transparent_bg=true
		room.camera.environment.background_mode=Environment.BG_CLEAR_COLOR
		for child in view.get_children():
			if child is MeshInstance3D: child.hide()
	view.add_child(model)
	model.set_process(false)
	_frame(room.camera,model,shot)
	room.light.light_energy=1.32*float(shot.get("strength",1))
	room.light.basis=room.camera.basis*Basis.from_euler(Vector3(-0.54,0.55,0))
	room.rim.basis=room.camera.basis*Basis.from_euler(Vector3(-0.4,-2.35,0))
	room.background.set_shader_parameter("ink",ink)
	room.background.set_shader_parameter("runic",0.30)
	await parent.get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image:=view.get_texture().get_image()
	view.queue_free()
	return image

## Heroes are taken in the shape of the original portraits, so the head sits in
## them as it does there; everything else is square like the spell pictures.
const HERO_SHOT := Vector2i(600,420)
const CARD_SHOT := Vector2i(500,500)

## Whether any picture had to be taken.
static func prepare(parent: Node, profile: ELAllodsProfile, progress:=Callable()) -> bool:
	var pending: Array[String]=[]
	for key in profile.leaders:
		if profile.face(key)==null: pending.append(key)
	for key: String in profile.definitions:
		if profile.art(key)==null: pending.append(key)
	for code: String in profile.fighters():
		if not profile._portraits.has("@"+code): pending.append("@"+code)
	if pending.is_empty() or DisplayServer.get_name()=="headless": return false
	var room:=_room(parent,profile,CARD_SHOT)
	var view: SubViewport=room.view
	var camera: Camera3D=room.camera
	var background: ShaderMaterial=room.background
	var light: DirectionalLight3D=room.light
	var rim: DirectionalLight3D=room.rim
	for i in pending.size():
		# "@" asks for a creature as a hero: the opponents on the campaign's map.
		var fighter:=pending[i].begins_with("@")
		var key:=pending[i].trim_prefix("@")
		if progress.is_valid(): progress.call(i,pending.size())
		# Zak in armour ("D00-2") is taken as Zak is, to stay the same man.
		var hero:=key[0] in "DV"
		var wide:=hero or fighter
		view.size=HERO_SHOT if wide else CARD_SHOT
		var shot: Dictionary=FOCUS.get("D00" if key[0]=="V" else key.get_slice("-",0),{"part":"hd","span":1.6,"y":-0.1})
		# Card art is filled by the head; the map's panels cut a portrait's edges.
		if fighter and not hero: shot=shot.merged({"span":float(shot.get("span",1.33))*1.3},true)
		var model:=_model(profile,key,shot)
		if not model: continue
		view.add_child(model)
		model.set_process(false)
		_frame(camera,model,shot)
		light.light_energy=1.32*float(shot.get("strength",1))
		light.basis=camera.basis*Basis.from_euler(Vector3(-0.54,0.55,0))
		rim.basis=camera.basis*Basis.from_euler(Vector3(-0.4,-2.35,0))
		var tint:=Color("423059") if hero else (Color("583574") if model is ELModel else Color(SKIES.get(key,"5a78a8")))
		background.set_shader_parameter("ink",tint)
		background.set_shader_parameter("runic",0.30 if model is ELModel else 0.0)
		background.set_shader_parameter("wisp",key=="IC02")
		background.set_shader_parameter("haze",0.0 if model is ELModel else 1.0)
		await parent.get_tree().process_frame
		await RenderingServer.frame_post_draw
		var image:=view.get_texture().get_image()
		if image and not image.is_empty():
			image.resize(400 if wide else 320,280 if wide else 320,Image.INTERPOLATE_LANCZOS)
			if not wide: image.adjust_bcs(0.9,1.22,1.12 if model is ELModel else 1.4)
			if wide: profile._portraits[pending[i]]=ImageTexture.create_from_image(image)
			else: profile._art[key]=ImageTexture.create_from_image(image)
		view.remove_child(model)
		model.free()
	view.queue_free()
	return true
