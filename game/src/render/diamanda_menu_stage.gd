extends Control
## Optional local hero showroom for both games' front menus. All original
## controls remain in ELFrontMenu; this is a real 3D viewport with a lit figure
## that plays its own idle clip, not a rendered character picture.
## The wheel, a pinch or a drag on the empty background moves the view.
## Desktop builds include the figure. External models can override it.
signal failed
const DESIGN := Vector2(1024,768)
const BUNDLED := "res://menu/diamanda.scn"
const ENV_MODEL := "DEMIURGES_DIAMANDA_MODEL"
## The figure is scaled to this height; the camera's numbers are in its units.
const HEIGHT := 3.0
const FOV := 22.0
const BASE_YAW := -PI/2.0-deg_to_rad(9.0)
## What the view shows from top to bottom, closest and farthest.
const NEAREST := 0.36
const FARTHEST := 4.4
const HOME_SPAN := 1.62
## The point of the figure the view is built around, and where on the screen
## (fractions of the picture) it stands at first.
const FOCUS := Vector3(0,2.17,0)
const HOME_PLACE := Vector2(0.690,0.500)
const DRAG_START := 5.0
## The rim lights cast no shadow and would shine through her head onto the
## side of her nose, so the parts of her face are on a layer they skip.
const FACE_PARTS: Array[StringName] = [&"Face",&"Lids",&"Eyes"]
const FACE_LAYER := 1 << 1
static var _visits := 0
static var _users := 0
static var _cached_key := ""
static var _cached_scene: PackedScene
static var _loading := -1
static var _loading_key := ""
static var _loaded: Array = []
## The view as the player left it, kept while the game runs.
static var _span := HOME_SPAN
static var _place := HOME_PLACE
static var _turn := 0.0
var _rotating := false
var _pivot := Vector3.ZERO
var _view: SubViewport
var _display: TextureRect
var _parchment := false
var _logo: TextureRect
var _camera: Camera3D
var _key_light: DirectionalLight3D
var _hero: Node3D
var _stage: Node3D
var _corners: Control
var _corner_wide := false
var _elapsed := 0.0
var _render_scale := 1.0
var _aspect := 1.7778
var _shown_span := HOME_SPAN
var _shown_place := HOME_PLACE
var _pressed := false
var _dragging := false
var _press_at := Vector2.ZERO
var _touches := {}
var _path := ""
var _appear := 1.0
var _studio_drawn := false
var _preview := false
var _slow := 0.0
var _saving := 1.0
var _target := Vector2i(1280,720)

## Override for an internal test or use the installation's normal user-data
## folder. A checkout may point to a local, ignored manifest beside `game/`.
static func model_path() -> String:
	# The dummy renderer cannot draw the stage or compile the logo shader.
	if DisplayServer.get_name() == "headless" or not OS.has_feature("pc") or OS.has_feature("web"): return ""
	var override := OS.get_environment(ENV_MODEL).strip_edges()
	if not override.is_empty(): return override if FileAccess.file_exists(override) else ""
	var in_user_data := "user://menu/diamanda.glb"
	if FileAccess.file_exists(in_user_data): return ProjectSettings.globalize_path(in_user_data)
	if FileAccess.file_exists(BUNDLED): return BUNDLED
	var local := ProjectSettings.globalize_path("res://").trim_suffix("/").trim_suffix("\\").get_base_dir().path_join("local")
	var manifest := local.path_join("diamanda-menu.json")
	if not FileAccess.file_exists(manifest): return ""
	var row: Variant = JSON.parse_string(FileAccess.get_file_as_string(manifest))
	if not row is Dictionary: return ""
	var relative := str(row.get("model", "")).replace("\\", "/")
	if relative.is_empty() or relative.is_absolute_path() or ".." in relative.split("/"): return ""
	var path := local.path_join(relative)
	return path if FileAccess.file_exists(path) else ""

static func clear_cache() -> void:
	_cached_scene = null
	_cached_key = ""

static func _key(path: String) -> String:
	return path + "|" + str(FileAccess.get_modified_time(path))

## Reads the file away from the main thread: it is large, and the menu keeps
## answering meanwhile.
static func _read(path: String, key: String, out: Array) -> void:
	# The bundled scene and explicitly configured development scenes use native
	# resources. Ordinary external GLBs still go through the glTF importer.
	if path.get_extension().to_lower() == "scn":
		out.append(ResourceLoader.load(path,"PackedScene",ResourceLoader.CACHE_MODE_IGNORE) as PackedScene)
		out.append(key)
		return
	var state := GLTFState.new()
	var document := GLTFDocument.new()
	var packed: PackedScene = null
	if document.append_from_file(path,state) == OK:
		var raw := document.generate_scene(state,60.0) as Node3D
		if raw != null:
			# The imported scene is ours; assign ownership before packing it so
			# returning from a submenu reuses the loaded geometry and textures.
			for child: Node in raw.find_children("*","",true,false): child.owner = raw
			packed = PackedScene.new()
			if packed.pack(raw) != OK: packed = null
			raw.free()
	out.append(packed)
	out.append(key)

static func _finish_loading() -> void:
	if _loading < 0: return
	WorkerThreadPool.wait_for_task_completion(_loading)
	_loading = -1
	if _loaded.size() == 2 and _loaded[0] != null:
		_cached_scene = _loaded[0]
		_cached_key = _loaded[1]
	# A completed work item can still hold its bound array. Release its scene too.
	_loaded.clear()

# Keep the programs across menu visits, without keeping any model or texture.
static var _programs: Dictionary[String, Shader] = {}

static func _shared_shader(code: String, existing: Shader = null) -> Shader:
	if not _programs.has(code):
		if existing == null:
			existing = Shader.new()
			existing.code = code
		_programs[code] = existing
	return _programs[code]

## Called only after this Control is attached to the menu's canvas. The figure
## itself joins when its file is read; `failed` tells that it could not be.
func build(menu, path: String) -> bool:
	return _build(menu, path)

## Exercise the same sky, lights, MSAA, skinning and canvas shaders under
## the startup cover. Never wait for a slow disk or load an external override.
func prepare_preview() -> void:
	_preview = true
	_target = Vector2i(192,108)
	_build(null, BUNDLED)

func _build(menu, path: String) -> bool:
	if path.is_empty(): return false
	_path = path
	name = "Diamanda3DMenu"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if menu != null: _render_scale = clampf(float(menu.settings.values.get("render_scale",100))*0.01,0.5,1.0)
	_shown_span = _span
	_shown_place = _place
	_display = TextureRect.new()
	_display.name = "LiveHeroViewport"
	_display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_display.stretch_mode = TextureRect.STRETCH_SCALE
	_display.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(_display)
	_view = SubViewport.new()
	_view.name = "HeroRender"
	_view.size = _target
	_view.own_world_3d = true
	_view.transparent_bg = false
	_view.msaa_3d = Viewport.MSAA_4X
	_view.anisotropic_filtering_level = Viewport.ANISOTROPY_16X
	_view.positional_shadow_atlas_size = 0
	_display.add_child(_view)
	_display.texture = _view.get_texture()
	_stage = Node3D.new()
	_stage.name = "LiveStudio"
	_view.add_child(_stage)
	_hero = Node3D.new()
	_hero.name = "Diamanda"
	_hero.rotation.y = BASE_YAW
	_stage.add_child(_hero)
	_build_studio()
	if menu != null:
		_build_logo(menu._pieces,menu.edition == "el1")
		_build_corners(menu)
	else:
		_display.size = _target
		_build_logo([], false)
		_aim()
	var shader := _shared_shader("""
shader_type canvas_item;
uniform vec2 extent = vec2(1376.0,774.0);
uniform sampler2D loading_background : source_color, filter_linear;
uniform float reveal = 1.0;
uniform float curve = 1.0;
uniform float gain = 1.0;
float sd_box(vec2 p, vec2 h, float r) {
    vec2 q=abs(p)-(h-vec2(r));
    return length(max(q,vec2(0.0)))+min(max(q.x,q.y),0.0)-r;
}
void fragment() {
    vec2 px=UV*extent;
    float d=sd_box(px-extent*0.5,extent*0.5-vec2(38.0,26.0),96.0);
    float mask=1.0-smoothstep(-3.0,5.0,d);
    vec4 c=texture(TEXTURE,UV);
    if (reveal < 1.0) c=mix(texture(loading_background,UV),c,reveal);
    COLOR=vec4(min(pow(c.rgb,vec3(curve))*gain,vec3(1.0)),mask);
}
""")
	var mat := ShaderMaterial.new()
	mat.shader = shader
	# The two renderers draw the same light with different contrast.
	var vulkan := RenderingServer.get_current_rendering_method() == "forward_plus"
	mat.set_shader_parameter("curve",1.52 if vulkan else 0.90)
	mat.set_shader_parameter("gain",1.22 if vulkan else 1.0)
	_display.material = mat
	visibility_changed.connect(_shown)
	if menu != null: arrange(menu)
	_shown()
	if _cached_scene != null and _cached_key == _key(path): _place_model()
	else:
		if _loading < 0: _start_loading()
		if menu != null: RenderingServer.frame_post_draw.connect(_mark_studio_drawn, CONNECT_ONE_SHOT)
	return true

func _mark_studio_drawn() -> void:
	_studio_drawn = is_visible_in_tree() and not ready_to_show()

func _start_loading() -> void:
	clear_cache()
	_loaded = []
	_loading_key = _key(_path)
	_loading = WorkerThreadPool.add_task(_read.bind(_path,_loading_key,_loaded),false,"Main menu figure")
	# Quitting meanwhile waits for the reading thread.
	var window := get_tree().root
	if not window.tree_exiting.is_connected(_finish_loading): window.tree_exiting.connect(_finish_loading,CONNECT_ONE_SHOT)

func ready_to_show() -> bool:
	return _hero != null and _hero.get_child_count() > 0

func _place_model() -> bool:
	var model := _cached_scene.instantiate() as Node3D
	if model == null: return false
	_hero.add_child(model)
	var bounds := AABB()
	var seen := false
	for node: Node in model.find_children("*","MeshInstance3D",true,false):
		var part := node as MeshInstance3D
		if part.mesh == null: continue
		var box: AABB = _hero.global_transform.affine_inverse() * part.global_transform * part.mesh.get_aabb()
		bounds = bounds.merge(box) if seen else box
		seen = true
		part.extra_cull_margin = 1.0
		if part.name in FACE_PARTS: part.layers = FACE_LAYER
		for surface in part.mesh.get_surface_count():
			var surface_material := part.mesh.surface_get_material(surface)
			if _path == BUNDLED and surface_material is ShaderMaterial:
				var program: Shader = surface_material.shader
				if program != null: surface_material.shader = _shared_shader(program.code, program)
			var material := surface_material as BaseMaterial3D
			if material != null: material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if not seen or not is_finite(bounds.size.y) or bounds.size.y < 0.00001:
		_hero.remove_child(model)
		model.queue_free()
		clear_cache()
		return false
	var factor := HEIGHT / bounds.size.y
	model.scale = Vector3.ONE*factor
	# Rotate around her spine. The sculpt origin is behind the torso.
	_pivot = Vector3(0.095*factor,0,0)
	_rotate_hero()
	model.position = Vector3(0,-bounds.position.y*factor,0)
	# A rigged figure brings its idle clip; a plain sculpture just stands.
	for node: Node in model.find_children("*","AnimationPlayer",true,false):
		var player := node as AnimationPlayer
		for clip: StringName in player.get_animation_list():
			if clip == &"RESET": continue
			player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
			player.play(clip)
			break
	_hero.visible = true
	return true

func _build_studio() -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("07080c")
	# Silver shows what surrounds it: tall soft windows in a hall of blue stone.
	var sky := Sky.new()
	var sky_shader := _shared_shader("""
shader_type sky;
float box(vec3 d, vec3 c, vec2 h, float s) {
    vec3 n=normalize(c); vec3 r=normalize(cross(vec3(0.0,1.0,0.0),n)); vec3 u=cross(n,r);
    float f=dot(d,n); vec2 p=vec2(dot(d,r),dot(d,u))/max(f,0.001);
    vec2 q=smoothstep(h+s,h-s,abs(p)); return f>0.0 ? q.x*q.y : 0.0;
}
void sky(){
    vec3 d=EYEDIR;
    vec3 c=mix(vec3(0.014,0.016,0.026),vec3(0.080,0.095,0.150),smoothstep(-0.3,0.9,d.y));
    c+=vec3(0.085,0.105,0.175)*exp(-pow((d.y-0.05)/0.45,2.0))*smoothstep(0.35,-0.8,d.z);
    c+=vec3(1.72,1.88,2.12)*box(d,vec3(-0.85,0.75,0.75),vec2(0.34,0.62),0.14);
    c+=vec3(0.55,0.76,1.15)*box(d,vec3(1.0,0.35,0.45),vec2(0.16,0.75),0.10);
    c+=vec3(0.95,1.30,1.95)*box(d,vec3(0.75,0.55,-0.8),vec2(0.30,0.55),0.14);
    c+=vec3(1.9,0.80,0.74)*box(d,vec3(-0.9,0.45,-0.7),vec2(0.24,0.6),0.12);
    c+=vec3(0.60,0.52,0.50)*box(d,vec3(0.05,0.1,1.0),vec2(0.55,0.10),0.12);
    COLOR=c;
}
""")
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = sky_shader
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 1.0
	env.ambient_light_energy = 0.55
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.05 if RenderingServer.get_current_rendering_method() == "forward_plus" else 0.95
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 1.05
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	if RenderingServer.get_current_rendering_method() == "forward_plus":
		env.ssao_enabled = true
		env.ssao_radius = 0.16
		env.ssao_intensity = 1.6
		env.ssao_light_affect = 0.15
	world.environment = env
	_stage.add_child(world)
	_build_floor()
	_build_hall()
	_build_motes()
	_directional("Window key",Vector3(-2.6,3.7,6.2),Color(1.0,0.92,0.85),0.66,true)
	_directional("Soft fill",Vector3(4.2,1.2,5.2),Color(1.0,0.84,0.80),0.24,false)
	_directional("Cold rim",Vector3(3.8,3.6,-4.6),Color(0.58,0.76,1.0),1.15,false)
	_directional("Window rim",Vector3(-4.6,3.0,-3.6),Color(1.0,0.62,0.58),0.8,false)
	_camera = Camera3D.new()
	_camera.name = "MenuCamera"
	_camera.fov = FOV
	_camera.keep_aspect = Camera3D.KEEP_HEIGHT
	_camera.near = 0.1
	_camera.far = 60
	_stage.add_child(_camera)
	_camera.current = true

func _build_floor() -> void:
	var ground := MeshInstance3D.new()
	ground.name = "StudioFloor"
	var plane := PlaneMesh.new()
	plane.size = Vector2(30,24)
	ground.mesh = plane
	ground.position.y = -0.004
	var shader := _shared_shader("""
shader_type spatial;
varying vec3 world_p;
void vertex(){ world_p=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; }
void fragment(){
    vec2 p=world_p.xz; float d=length(p);
    float ring=(1.0-smoothstep(0.008,0.024,abs(d-1.10)))+(1.0-smoothstep(0.006,0.018,abs(d-1.26)))*0.55;
    float glow=exp(-0.10*dot(p-vec2(0.0,-1.0),p-vec2(0.0,-1.0)));
    ALBEDO=vec3(0.010,0.011,0.016)+glow*vec3(0.030,0.033,0.048)+ring*vec3(0.016,0.018,0.026);
    EMISSION=glow*vec3(0.0060,0.0050,0.0085);
    ALPHA=exp(-0.10*d*d);
    ROUGHNESS=0.62;
}
""")
	var material := ShaderMaterial.new()
	material.shader = shader
	ground.material_override = material
	_stage.add_child(ground)

## The hall behind her: courses of cold blue stone, clustered columns, and one
## tall leaded window glowing red with a painted medallion. Drawn and lit by
## its shader, not a picture; two nearer piers move against it.
func _build_hall() -> void:
	var shader := _shared_shader("""
shader_type spatial;
render_mode unshaded;
uniform float strength = 1.0;
uniform float pier = 0.0;
uniform vec2 origin = vec2(0.0);
varying vec2 at;
const float WX=-0.36;
const float HALF=0.80;
void vertex(){ at=VERTEX.xy+origin; }
// Whole numbers, so neighbouring cells agree exactly on every graphics card.
float hash(vec2 p){ uvec2 q=uvec2(ivec2(round(p*64.0)))*uvec2(1597334673u,3812015801u); uint n=(q.x^q.y)*1597334673u; n^=n>>15u; n*=2246822519u; n^=n>>13u; return float(n>>8u)/16777216.0; }
float noise(vec2 p){ vec2 i=floor(p),f=fract(p); f=f*f*(3.0-2.0*f); return mix(mix(hash(i),hash(i+vec2(1.0,0.0)),f.x),mix(hash(i+vec2(0.0,1.0)),hash(i+vec2(1.0,1.0)),f.x),f.y); }
float fbm(vec2 p){ float v=0.0,a=0.5; for(int i=0;i<5;i++){ v+=a*noise(p); p=p*2.03+vec2(17.1,9.2); a*=0.5; } return v; }
// Distance to the nearest edge of a hexagon of width 1, tall as in old glazing.
float hexes(vec2 p, out vec2 id){
    p.y/=1.32; vec2 r=vec2(1.0,1.7320508); vec2 h=r*0.5;
    vec2 a=mod(p,r)-h; vec2 b=mod(p-h,r)-h; vec2 g=dot(a,a)<dot(b,b)?a:b; id=p-g; g=abs(g);
    return 0.5-max(dot(g,normalize(r)),g.x);
}
vec3 mosaic(vec2 q, out float lead){
    vec2 c=floor(q); float a=9.0,b=9.0; vec2 id=c;
    for(int y=-1;y<=1;y++) for(int x=-1;x<=1;x++){ vec2 o=c+vec2(float(x),float(y)); float d=length(o+0.15+0.7*vec2(hash(o),hash(o+7.7))-q); if(d<a){b=a;a=d;id=o;} else if(d<b) b=d; }
    lead=smoothstep(0.02,0.12,b-a); float t=hash(id+3.1);
    vec3 k=t<0.34?vec3(0.10,0.26,0.62):(t<0.56?vec3(0.72,0.46,0.13):(t<0.74?vec3(0.62,0.66,0.70):(t<0.88?vec3(0.60,0.10,0.09):vec3(0.12,0.40,0.42))));
    return k*(0.65+0.6*hash(id+9.0));
}
// Colour of the glass; `bar` is 0 on iron and lead.
vec3 window(vec2 p, out float bar){
    vec2 q=p-vec2(WX,0.0); vec2 id; float w=fwidth(p.x);
    float e=hexes(q*vec2(5.6,4.7),id); float lead=smoothstep(0.030,0.045+w*6.0,e);
    vec3 c=mix(vec3(0.52,0.15,0.14),vec3(0.70,0.34,0.32),0.25+0.5*hash(floor(id*7.0+0.5))+0.35*(noise(p*5.0)-0.5));
    c=mix(c,vec3(0.80,0.56,0.55),smoothstep(0.42,0.78,fbm(p*vec2(1.5,0.8)+vec2(8.0,2.0)))*0.75);
    // Dust and age: streaks down the panes, darker in the corners of each.
    c*=(0.50+0.85*fbm(p*vec2(7.0,1.6)+3.0))*(0.80+0.35*noise(p*46.0))*mix(0.55,1.0,smoothstep(0.03,0.22,e));
    c*=mix(0.22,1.10,smoothstep(0.1,3.4,p.y));
    vec2 m=p-vec2(WX+0.20,3.34); float r=length(m);
    // A red ring with the painted medallion in it.
    float ml; vec3 paint=mosaic(m*17.0+0.9*vec2(sin(m.y*21.0),cos(m.x*19.0)),ml);
    float inside=smoothstep(0.012+w,0.0,r-0.47);
    paint=mix(paint,vec3(dot(paint,vec3(0.33))),0.22)*(0.50+0.80*fbm(p*6.0)); c=mix(c,paint*0.95,inside); lead=mix(lead,ml,inside);
    float ring=smoothstep(0.012+w,0.0,abs(r-0.545)-0.055); c=mix(c,vec3(0.66,0.060,0.045)*(0.45+0.75*fbm(p*7.0)),ring); lead=mix(lead,1.0,ring);
    lead*=smoothstep(0.0,0.014+w,abs(abs(r-0.545)-0.068)-0.006);
    float col=abs(mod(q.x+HALF,HALF*2.0/3.0)-HALF/3.0)-HALF/3.0;
    float iron=smoothstep(0.016,0.022+w,-col)*smoothstep(0.016,0.022+w,abs(mod(p.y+0.18,0.74)-0.37));
    bar=lead*iron; return c;
}
void fragment(){
    vec2 p=at; float x=p.x;
    vec2 q=p-vec2(WX,0.0); float bay=abs(q.x)-HALF;
    vec3 n=vec3(0.0,0.0,1.0); float occ=1.0; float round_=0.0;
    // Clusters of three shafts with a strip of plain wall between them.
    float u=pier>0.5?x:mod(x-WX+0.92+0.62,1.24)-0.62; float shaft=0.0;
    float wide=pier>0.5?0.42:0.36;
    if(abs(u)<wide){
        float k=wide*2.0/5.0; float v=(mod(u+wide,k)-k*0.5)/(k*0.5); shaft=1.0;
        n=normalize(vec3(v*0.95,0.0,sqrt(max(1.0-v*v*0.90,0.02)))); occ*=mix(0.30,1.0,smoothstep(1.0,0.70,abs(v)));
        float whole=u/wide; n=normalize(n+vec3(whole*0.7,0.0,0.0));
    } else occ*=mix(0.38,1.0,smoothstep(0.0,0.16,abs(u)-wide));
    // Courses of stone, bonded; the shafts have only their drum joints.
    float ch=shaft>0.5?0.42:0.21; float row=floor(p.y/ch); vec2 b=vec2(x+mod(row,2.0)*0.23+hash(vec2(row,2.0))*0.05,p.y);
    float bl=0.46; vec2 f=vec2(shaft>0.5?bl*0.5:mod(b.x,bl),mod(b.y,ch)); vec2 id=vec2(shaft>0.5?floor((u+wide)*6.0):floor(b.x/bl),row);
    vec2 ed=min(f,vec2(bl,ch)-f); float wob=(fbm(p*9.0)-0.5)*0.014; float joint=smoothstep(0.004,0.020,min(ed.x,ed.y)+wob);
    float e=0.010; float h0=fbm(p*6.5),hx=fbm((p+vec2(e,0.0))*6.5),hy=fbm((p+vec2(0.0,e))*6.5);
    n=normalize(n+vec3(h0-hx,h0-hy,0.0)*3.2+vec3(0.0,(smoothstep(0.03,0.0,f.y)-smoothstep(0.03,0.0,ch-f.y))*-0.35,0.0));
    float soot=smoothstep(0.30,0.72,fbm(p*vec2(2.2,0.42)+vec2(3.0,1.0)))*0.62+smoothstep(0.42,0.70,fbm(p*vec2(9.0,1.1)+31.0))*0.30;
    vec3 stone=mix(vec3(0.098,0.112,0.140),vec3(0.190,0.192,0.218),fbm(p*1.7+5.0))*(0.62+0.60*hash(id))*(0.45+1.05*h0)*(1.0-soot)*(0.82+0.36*noise(p*70.0))*mix(0.25,1.0,joint)*occ;
    stone=mix(stone,stone*vec3(0.95,0.76,0.80),smoothstep(0.45,0.75,fbm(p*vec2(3.0,0.7)+11.0))*0.6);
    // Cold light from high on the left, the window's red on the stone near it.
    vec3 cold=vec3(0.86,0.98,1.22)*max(dot(n,normalize(vec3(-0.55,0.55,0.62))),0.0)*1.25+vec3(0.17,0.19,0.25);
    float near_=exp(-max(bay,0.0)*1.5)*smoothstep(-0.5,2.5,p.y);
    vec3 red=vec3(1.30,0.34,0.30)*near_*(0.12+0.75*max(dot(n,normalize(vec3(-sign(q.x)*0.85,0.1,0.5))),0.0))*(pier>0.5?0.25:1.0);
    vec3 c=stone*(cold*mix(0.45,1.10,smoothstep(0.0,4.2,p.y))+red*0.75);
    float breath=0.94+0.05*sin(TIME*0.31)+0.03*sin(TIME*0.53+p.y);
    if(pier<0.5&&bay<0.13){
        float bar; vec3 g=window(p,bar);
        // The splay of the opening, then the glass.
        float splay=smoothstep(0.13,0.0,bay); vec3 frame=vec3(0.090,0.095,0.130)*mix(1.2,0.35,splay)+vec3(0.22,0.05,0.045)*splay*smoothstep(0.0,3.0,p.y)*step(0.0,q.x);
        vec3 iron=vec3(0.012,0.010,0.014);
        c=bay<0.0?mix(iron,g*0.92*breath,bar)*smoothstep(0.0,-0.05,bay):frame*(0.7+0.5*h0);
    }
    // Pale mist that stands in the light and drifts.
    vec2 d=vec2(p.x*0.85+p.y*0.32,p.y*0.16); float beam=smoothstep(0.25,0.95,fbm(vec2(d.x*1.7+TIME*0.010,d.y)+2.0));
    float mist=fbm(p*0.75+vec2(TIME*0.018,-TIME*0.008));
    vec2 hd=(p-vec2(0.75,2.35))*vec2(0.62,0.95);
    float halo=exp(-dot(hd,hd)*0.75);
    c+=(vec3(0.115,0.124,0.150)*beam*smoothstep(0.4,3.8,p.y)+vec3(0.080,0.082,0.100)*mist*mist*1.5+vec3(0.150,0.158,0.185)*halo*(0.35+1.0*mist))*(pier>0.5?0.5:1.0);
    c+=vec3(0.10,0.030,0.032)*exp(-dot(q-vec2(0.0,2.9),q-vec2(0.0,2.9))*0.42)*0.55;
    // Deeper towards the menu's side and the floor.
    c*=mix(0.38,1.0,smoothstep(-3.6,-0.9,p.x))*mix(0.28,1.0,smoothstep(0.1,2.2,p.y));
    ALBEDO=c*strength;
}
""")
	var vulkan := RenderingServer.get_current_rendering_method() == "forward_plus"
	for part: Array in [["HallWall",Vector2(30,16),Vector3(0,3.0,-6.0),0.0],["NearPierLeft",Vector2(0.84,16),Vector3(-2.75,3.0,-4.2),1.0],["NearPierRight",Vector2(0.84,16),Vector3(2.62,3.0,-4.2),1.0]]:
		var wall := MeshInstance3D.new()
		wall.name = part[0]
		var quad := QuadMesh.new()
		quad.size = part[1]
		wall.mesh = quad
		wall.position = part[2]
		wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var material := ShaderMaterial.new()
		material.shader = shader
		material.set_shader_parameter("pier",part[3])
		material.set_shader_parameter("origin",Vector2(0.0,3.0))
		material.set_shader_parameter("strength",0.50 if vulkan else 0.92)
		wall.material_override = material
		_stage.add_child(wall)

## Dust in the window's light, drifting slowly.
func _build_motes() -> void:
	var motes := CPUParticles3D.new()
	motes.name = "Motes"
	motes.amount = 46
	motes.lifetime = 14.0
	motes.preprocess = 14.0
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	motes.emission_box_extents = Vector3(2.6,1.7,1.5)
	motes.position = Vector3(0,1.9,-0.4)
	motes.direction = Vector3(0.3,1.0,0.0)
	motes.spread = 60.0
	motes.gravity = Vector3.ZERO
	motes.initial_velocity_min = 0.02
	motes.initial_velocity_max = 0.075
	motes.scale_amount_min = 0.35
	motes.scale_amount_max = 1.0
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0,0.25,0.75,1.0])
	fade.colors = PackedColorArray([Color(1,1,1,0),Color(1,1,1,1),Color(1,1,1,1),Color(1,1,1,0)])
	motes.color_ramp = fade
	var tints := Gradient.new()
	tints.colors = PackedColorArray([Color(0.70,0.80,1.0),Color(1.0,0.82,0.78)])
	motes.color_initial_ramp = tints
	var dot := QuadMesh.new()
	dot.size = Vector2(0.030,0.030)
	var shader := _shared_shader("""
shader_type spatial;
render_mode unshaded,blend_add,depth_draw_never,shadows_disabled;
void vertex(){
    float s=length(MODEL_MATRIX[0].xyz);
    MODELVIEW_MATRIX=VIEW_MATRIX*mat4(vec4(INV_VIEW_MATRIX[0].xyz*s,0.0),vec4(INV_VIEW_MATRIX[1].xyz*s,0.0),vec4(INV_VIEW_MATRIX[2].xyz*s,0.0),MODEL_MATRIX[3]);
}
void fragment(){ float d=length(UV-0.5)*2.0; float a=smoothstep(1.0,0.0,d); ALBEDO=COLOR.rgb*COLOR.a*a*a*0.55; }
""")
	var material := ShaderMaterial.new()
	material.shader = shader
	dot.material = material
	motes.mesh = dot
	motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stage.add_child(motes)

func _directional(title: String, from: Vector3, color: Color, strength: float, shadow: bool) -> void:
	var light := DirectionalLight3D.new()
	light.name = title
	light.light_color = color
	light.light_energy = strength
	light.shadow_enabled = shadow
	light.shadow_blur = 0.8
	light.shadow_bias = 0.03
	light.shadow_normal_bias = 2.2
	light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	light.directional_shadow_max_distance = 26.0
	_stage.add_child(light)
	light.position = from+Vector3(0,1.6,0)
	light.look_at(Vector3(0,1.6,0))
	if shadow: _key_light = light
	elif from.z < 0.0: light.light_cull_mask &= ~FACE_LAYER

func arrange(menu) -> void:
	if _display == null or _view == null: return
	var wide: bool = menu._wide_texture != null and menu.use_wide_texture(menu.size,menu._wide_texture)
	var extent: Vector2 = menu._wide_texture.get_size() if wide else DESIGN
	position = (DESIGN-extent)*0.5
	size = extent
	_display.position = Vector2.ZERO
	_display.size = extent
	(_display.material as ShaderMaterial).set_shader_parameter("extent",extent)
	var pixel_ratio := maxf(1.0,float(get_tree().root.get_texture().get_width())/maxf(menu.size.x,1.0))
	var width := clampi(roundi(extent.x*menu.scale_factor*_render_scale*pixel_ratio),640,2560)
	_target = Vector2i(width,roundi(float(width)*extent.y/extent.x))
	_fit_view()
	_aspect = extent.x/extent.y
	_logo.size=Vector2(_logo.texture.get_size())*(1.02/3.0 if _parchment else 0.91/3.0)
	_logo.position=Vector2(size.x*0.245-_logo.size.x*0.5,-8.0 if _parchment else 43.0)
	_corner_wide = wide
	_corners.queue_redraw()
	_aim()

func _fit_view() -> void:
	_view.size = Vector2i(Vector2(_target)*_saving)

## Six original menu items keep their original height and captions. Align in
## one left column; the game's persistent bottom row remains unchanged.
func left_x(width: float) -> float:
	return roundf(maxf(position.x+48.0,position.x+size.x*0.245-width*0.5))

func _shown() -> void:
	var active := is_visible_in_tree()
	set_process(active)
	if not active: _let_go()
	if is_instance_valid(_view):
		_view.process_mode = Node.PROCESS_MODE_INHERIT if active else Node.PROCESS_MODE_DISABLED
		_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED

func _process(delta: float) -> void:
	if _camera == null: return
	if not ready_to_show():
		if _loading >= 0:
			if not WorkerThreadPool.is_task_completed(_loading): return
			_finish_loading()
		if _cached_scene == null or _cached_key != _key(_path) or not _place_model():
			set_process(false)
			failed.emit()
			return
		# The viewport still holds the previous frame until the next draw.
		# Capture it once so the studio stays lit as the figure appears.
		if _studio_drawn:
			var background := _view.get_texture().get_image()
			if background != null and not background.is_empty():
				_appear = 0.0
				var mat := _display.material as ShaderMaterial
				mat.set_shader_parameter("loading_background", ImageTexture.create_from_image(background))
				mat.set_shader_parameter("reveal", 0.0)
	elif _appear < 1.0:
		# A long upload frame must not consume the entire transition.
		_appear = minf(1.0, _appear + minf(delta, 1.0 / 30.0) / 0.42)
		var mat := _display.material as ShaderMaterial
		mat.set_shader_parameter("reveal", smoothstep(0.0, 1.0, _appear))
		if _appear >= 1.0: mat.set_shader_parameter("loading_background", null)
	_elapsed += delta
	var ease_in := 1.0-exp(-delta*11.0)
	# Zooming feels even when it follows the ratio, not the distance.
	_shown_span = exp(lerpf(log(_shown_span),log(_span),ease_in))
	_shown_place = _shown_place.lerp(_place,ease_in)
	_aim()
	if _preview:
		# A single draw with the model is enough for the startup cover.
		_view.render_target_update_mode = SubViewport.UPDATE_ONCE
		set_process(false)
		return
	# A computer that cannot keep up gets fewer pixels, never a choppy figure.
	_slow = lerpf(_slow,1.0 if delta > 0.024 else 0.0,minf(delta,0.1)*0.8)
	if _slow > 0.6 and _saving > 0.45:
		_saving = maxf(0.45,_saving*0.8)
		_slow = 0.0
		_fit_view()

## Puts the camera so that FOCUS appears at the chosen place of the picture.
func _aim() -> void:
	if _camera == null: return
	var sway := Vector2(sin(_elapsed*0.21),sin(_elapsed*0.16+1.0)*0.5)*0.012*_shown_span
	var away := _shown_span*0.5/tan(deg_to_rad(FOV*0.5))
	var aside := Vector2((0.5-_shown_place.x)*_shown_span*_aspect,(_shown_place.y-0.5)*_shown_span)
	_camera.position = FOCUS+Vector3(aside.x+sway.x,aside.y+sway.y,away)
	_camera.rotation = Vector3(0.0,sway.x*0.6/away,0.0)
	# The shadow map covers only what is near her, so its edges stay fine.
	_key_light.directional_shadow_max_distance = away+2.4

## Zooms by `factor` (above 1 comes closer) about a point of the picture.
func zoom(factor: float, point: Vector2) -> void:
	var at := point/size
	var before := _span
	_span = clampf(_span/factor,NEAREST,FARTHEST)
	_place = at+(_place-at)*(before/_span)
	_keep_in_sight()

func pan(by: Vector2) -> void:
	_place += by/size
	_keep_in_sight()

func _rotate_hero() -> void:
	_hero.rotation.y = BASE_YAW + _turn
	_hero.position = _pivot.rotated(Vector3.UP,BASE_YAW) - _hero.basis * _pivot

func reset_view() -> void:
	_turn = 0.0
	_rotate_hero()
	_span = HOME_SPAN
	_place = HOME_PLACE

## Some of her always stays in the picture.
func _keep_in_sight() -> void:
	var half := Vector2(0.55/_aspect,0.0)/_span
	var above := (FOCUS.y-0.2)/_span
	var below := (HEIGHT-FOCUS.y-0.1)/_span
	_place.x = clampf(_place.x,0.10-half.x,0.90+half.x)
	_place.y = clampf(_place.y,0.15-above,0.85+below)

func _let_go() -> void:
	_rotating = false
	_pressed = false
	_dragging = false
	_touches.clear()

## The menu hands over what happens on its empty background, in its own
## coordinates. True when the view took it.
func pointer(event: InputEvent, menu) -> bool:
	var here := func(at: Vector2) -> Vector2: return (at-menu.canvas.position)/menu.scale_factor-position
	if event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				if event.pressed: zoom(pow(1.13 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0/1.13,event.factor if event.factor > 0.0 else 1.0),here.call(event.position))
				return true
			MOUSE_BUTTON_RIGHT:
				_let_go()
				_rotating = event.pressed
				return true
			MOUSE_BUTTON_MIDDLE:
				if event.pressed: reset_view()
				return true
			MOUSE_BUTTON_LEFT:
				_pressed = event.pressed and _touches.size() < 2
				_press_at = event.position
				var moved := _dragging
				_dragging = false
				return moved
		return false
	if event is InputEventMouseMotion and _rotating:
		_rotating = bool(event.button_mask & MOUSE_BUTTON_MASK_RIGHT)
		if _rotating:
			_turn = wrapf(_turn + TAU * event.relative.x / (size.x * menu.scale_factor),-PI,PI)
			_rotate_hero()
			return true
	if event is InputEventMouseMotion and _pressed:
		if not (event.button_mask & MOUSE_BUTTON_MASK_LEFT) or _touches.size() > 1:
			_pressed = false
			_dragging = false
			return false
		if not _dragging and event.position.distance_to(_press_at) < DRAG_START: return false
		pan((event.position-_press_at if not _dragging else event.relative)/menu.scale_factor)
		_dragging = true
		return true
	if event is InputEventMagnifyGesture:
		zoom(event.factor,here.call(event.position))
		return true
	if event is InputEventPanGesture:
		pan(-event.delta*14.0)
		return true
	return false

## Two fingers: their distance zooms, their middle moves her. One finger
## arrives as the mouse does.
func touch(event: InputEvent, menu) -> bool:
	var here := func(at: Vector2) -> Vector2: return (at-menu.canvas.position)/menu.scale_factor-position
	if event is InputEventScreenTouch:
		if event.pressed: _touches[event.index] = event.position
		else: _touches.erase(event.index)
		if _touches.size() > 1:
			_pressed = false
			_dragging = false
		return _touches.size() > 1
	if event is InputEventScreenDrag and _touches.has(event.index):
		if _touches.size() == 2:
			var other: Vector2 = Vector2.ZERO
			for index: int in _touches:
				if index != event.index: other = _touches[index]
			var was: Vector2 = _touches[event.index]
			var spread := was.distance_to(other)
			var middle: Vector2 = (event.position+other)*0.5
			pan((event.position-was)*0.5/menu.scale_factor)
			if spread > 8.0: zoom(event.position.distance_to(other)/spread,here.call(middle))
		_touches[event.index] = event.position
		return _touches.size() > 1
	return false

# Keep instant returns and edition changes cheap. An abandoned load must
# also be joined, without blocking the next screen on disk I/O.
static func _release_unused(visit: int) -> void:
	if visit != _visits or _users > 0: return
	if _loading >= 0:
		if not WorkerThreadPool.is_task_completed(_loading):
			var tree := Engine.get_main_loop() as SceneTree
			tree.process_frame.connect(_release_unused.bind(visit),CONNECT_ONE_SHOT)
			return
		_finish_loading()
	clear_cache()

func _enter_tree() -> void:
	_users += 1
	_visits += 1

func _exit_tree() -> void:
	_users -= 1
	if _users == 0:
		get_tree().create_timer(1.5,true,false,true).timeout.connect(_release_unused.bind(_visits))

## The native localized logo lives inside the original atlas; use the actual
## source pixels on this screen instead of drawing substitute lettering.
func _build_logo(source_pieces: Array, first: bool) -> void:
	_parchment = first
	var rect := Rect2(192,45,640,164) if first else Rect2(298,78,472,64)
	_logo = TextureRect.new()
	_logo.name = "NativeTitleFromAtlas"
	_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_logo.stretch_mode = TextureRect.STRETCH_SCALE
	_logo.size = rect.size
	add_child(_logo)
	var title_view := SubViewport.new()
	title_view.size = Vector2i(8,8) if source_pieces.is_empty() else Vector2i(rect.size*3.0)
	title_view.transparent_bg = true
	title_view.disable_3d = true
	title_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	_logo.add_child(title_view)
	var drawing := Control.new()
	drawing.position = -rect.position*3.0
	drawing.scale = Vector2.ONE*3.0
	drawing.size = DESIGN
	var pieces := source_pieces.duplicate()
	drawing.draw.connect(func():
		for piece: Dictionary in pieces: drawing.draw_texture_rect_region(piece.texture,piece.rect,piece.source))
	title_view.add_child(drawing)
	_logo.texture = title_view.get_texture()
	var shader := _shared_shader("""
shader_type canvas_item;
uniform bool parchment;
float letter(vec3 c) {
    return smoothstep(0.59,0.77,c.r)*smoothstep(0.14,0.23,c.r-c.g)*smoothstep(0.09,0.15,c.g-c.b);
}
float ink(sampler2D atlas,vec2 uv) {
    vec2 p=uv*vec2(640.0,164.0);
    if(p.x<140.0 || p.x>474.0 || p.y<49.0 || p.y>99.0) return 0.0;
    vec2 d=vec2(0.7/640.0,0.7/164.0);
    float r=texture(atlas,uv).r*0.4+0.15*(texture(atlas,uv+d).r+texture(atlas,uv-d).r+texture(atlas,uv+vec2(d.x,-d.y)).r+texture(atlas,uv+vec2(-d.x,d.y)).r);
    return 1.0-smoothstep(0.252,0.312,r+0.027*smoothstep(390.0,465.0,p.x));
}
void fragment(){
    vec3 c=texture(TEXTURE,UV).rgb;
    float a=letter(c);
    vec2 px=TEXTURE_PIXEL_SIZE*vec2(4.0,4.0);
    float outline=max(max(letter(texture(TEXTURE,UV+vec2(px.x,0)).rgb),letter(texture(TEXTURE,UV-vec2(px.x,0)).rgb)),max(letter(texture(TEXTURE,UV+vec2(0,px.y)).rgb),letter(texture(TEXTURE,UV-vec2(0,px.y)).rgb)));
    float alpha=max(a,outline*0.3)*smoothstep(0.0,0.015,UV.x)*smoothstep(0.0,0.015,1.0-UV.x)*smoothstep(0.0,0.04,UV.y)*smoothstep(0.0,0.06,1.0-UV.y);
    COLOR=vec4(mix(vec3(0.10,0.048,0.022),c,smoothstep(0.0,0.6,a)),alpha);
    if (parchment) {
        float glyph=ink(TEXTURE,UV);
        vec2 dy=vec2(0.0,px.y);
        float bevel=ink(TEXTURE,UV+dy)-ink(TEXTURE,UV-dy);
        vec3 gold=mix(vec3(0.83,0.46,0.17),vec3(1.0,0.89,0.6),smoothstep(0.0,1.0,(0.61-UV.y)*3.3));
        COLOR=vec4(mix(vec3(0.065,0.03,0.014),gold+bevel*0.29,glyph),max(glyph,ink(TEXTURE,UV-1.6*dy)));
    }
}
""")
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("parchment",first)
	_logo.material = mat

## Keep the existing metal corner figures over the scene at wide aspect.
func _build_corners(menu) -> void:
	_corners = Control.new()
	_corners.name = "NativeCornerFigures"
	_corners.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_corners)
	var corners: Array = menu._wide_corners.duplicate()
	var outline := PackedVector2Array([Vector2(34,575),Vector2(57,573),Vector2(65,577),Vector2(65,594),Vector2(55,601),Vector2(55,622),Vector2(71,640),Vector2(70,646),Vector2(63,650),Vector2(97,673),Vector2(108,691),Vector2(101,703),Vector2(103,714),Vector2(95,717),Vector2(112,742),Vector2(34,742)])
	_corners.draw.connect(func():
		if not _corner_wide: return
		for index in corners.size():
			if corners[index] == null: continue
			var points := PackedVector2Array()
			var uvs := PackedVector2Array()
			for point: Vector2 in outline:
				if index == 0:
					points.append(point-position-Vector2((size.x-DESIGN.x)*0.5,0))
					uvs.append((point-Vector2(0,512))/256.0)
				else:
					points.append(Vector2(DESIGN.x+(size.x-DESIGN.x)*0.5-point.x,point.y)-position)
					uvs.append(Vector2(1.0-point.x/256.0,(point.y-512.0)/256.0))
			_corners.draw_polygon(points,PackedColorArray([Color.WHITE]),uvs,corners[index]))

