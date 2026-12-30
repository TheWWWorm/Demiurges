class_name ELArena
extends Node3D

var objects_loaded := 0
var errors: Array[String] = []
var scene_id := ""
var definition: Dictionary
var moving_layers: Array[ShaderMaterial] = []
var tree_wind := ELTreeWind.new()
var layer_speeds: Array[float] = []
var light: DirectionalLight3D
## The scene's ambient light (combat effects dim it with the sun).
var environment_settings: Environment
var _profile: ELProfile
var _ground: ELModel:
	set(value):
		if _ground == value: return
		_ground = value
		_ground_height_index = null
var _ground_height_index: ELGroundHeightIndex
var _sea: MeshInstance3D
var _streams: Array[ShaderMaterial] = []
var _ship_surface: MeshInstance3D
var _ship_original_mesh: Mesh
var _ship_deck_mesh: ArrayMesh
var _ground_materials: Dictionary = {}
var _detail_materials: Dictionary = {}
var _secondary_overlays: Dictionary = {}
var _secondary_sources := PackedFloat32Array()
var _secondary_traced := false
var _secondary_scenery: Array[ELModel] = []
var _camera_obstacles: Array[ELModel] = []
var _closeup_parts: Array[MeshInstance3D] = []
var _closeup_hidden: Array[MeshInstance3D] = []
## Tall scenery on the camera's side of the fight (within NEAR_SIDE_ANGLE of
## its bearing), set by clear_camera_view. Raster scenery casts no shadows;
## path tracing lets these cast none either, because they stand behind or
## beside the lens, mostly out of the picture, and from the standing views a
## pillar's traced sun shadow covered the near hero and floor in black.
var _near_side: Dictionary = {}
var _closeup_faces: Dictionary = {}
## Padding for near-plane intersections and shots that graze scenery.
const CAMERA_CLEARANCE := 0.25
## An enclosed hall's tall shell (the Dungeon's outer wall and its pillars),
## cut into sectors around the hall's centre when the arena is built. While
## the camera stands beyond the ring only the sectors on its side hide, like
## the arches; the far wall, with its niches of graves, stays in the picture.
var _hall_shell: Array[MeshInstance3D] = []
## Sectors the outer wall is cut into (twice the Dungeon's twelve arches).
const HALL_SHELL_SECTORS := 24
## A sector's middle in arena space (its mesh keeps the whole wall's
## vertices, so its bounds are the whole wall's).
const SECTOR_MIDDLE := &"hall_sector_middle"
## Secondary scenery at the ring's edge, found on first use.
var _edge_scenery: Array[Dictionary] = []
var _edge_scenery_found := false
## How far from the centre secondary scenery counts as standing at the ring.
const EDGE_SCENERY_RADIUS := 12.0
## A gate at the ring hides while the camera's bearing from the centre lies
## within this angle of its own (the Ether plane's four gates stand 90 apart).
const EDGE_SCENERY_ANGLE := deg_to_rad(35.0)
var _scenery: Dictionary = {}
## Scenery standing in the ring (not the backdrop), and its triangles in
## arena space once asked for: [{"box": Rect2 (x, z), "triangles": PackedVector3Array}].
var _solid_models: Array[ELModel] = []
var _solids: Array = []
## Scenery materials whose ambient plus sun light is limited to full brightness.
var _lit_materials: Array[ShaderMaterial] = []
# Window centres and radii on the 512px combat atlases. Repeated UVs
# illuminate every instance, including towers assembled from wall segments.
const WINDOWS := {
	"bluesettlement": [[113,120,7,13],[294,91,7,13],[28,232,6,12],[44,348,4,7],[375,171,2,6],[489,131,4,8],[472,41,8,4],[408,314,14,7],[123,446,7,12],[162,455,4,7],[205,455,4,7],[159,495,4,8],[237,496,4,8],[344,463,6,6],[428,396,4,8],[470,398,4,7],[471,440,4,7],[489,440,4,7]],
	"destroyedtownblue": [[60,313,8,11],[176,313,8,11],[239,117,2,7],[269,117,2,7],[322,117,2,7],[381,117,2,7]],
	"fortobject00": [[167,39,6,22], [42,191,2,5], [93,186,2,5], [143,194,2,5], [112,386,9,24,1], [321,382,9,26,1], [374,96,3,7], [404,96,3,7]],
	"vitals_obj00": [[414,196,21,4], [423,26,3,6], [42,191,2,5], [93,186,2,5], [112,386,9,24,1], [321,382,9,26,1], [286,282,3,5], [318,282,3,5], [367,282,3,5]],
	"chaots_obj00": [[33,28,3,4], [82,28,3,4], [146,113,3,5], [29,190,3,4], [179,189,3,4], [198,189,3,4], [250,158,3,4], [300,158,3,4], [149,413,3,4], [206,416,3,4], [165,492,3,4], [195,492,3,4], [262,493,3,4], [302,491,3,4]],
	"synth_obj01": [[280,446,10,23], [198,240,2,2], [215,240,2,2], [231,240,2,2], [275,240,2,2], [295,240,2,2], [335,240,2,2], [355,240,2,2], [372,240,2,2], [384,240,2,2], [399,240,2,2], [415,240,2,2]],
}
const Night := preload("res://src/render/arena_night.gd")
var _fireflies: MultiMeshInstance3D
const GraveSpirits := preload("res://src/render/arena_grave_spirits.gd")
var _spirits: GraveSpirits
var _window_masks := {}
var _window_materials: Array[ShaderMaterial] = []
var _window_lamps: Array[OmniLight3D] = []
var _window_gain := -1.0
var _ambient_seen := Color(-1, -1, -1)
# Omni lights in this arena's viewport, for the Compatibility sun pass
# (_sync_sun_pass_lamps). Rescanned after lights enter or leave the tree.
var _scene_lamps: Array[OmniLight3D] = []
var _scene_lamps_dirty := true
var _sun_pass_lamps := PackedVector4Array()
var _sun_pass_material_count := -1
var _daylight_seen := Vector3(-1, -1, -1)
const EDGE_FADE_START := 16.0
const EDGE_FADE_END := 27.5
const SKY_EXPOSURE_POWER := 1.25
## Where the darker rim of a night begins and ends (wider in a wider arena).
var edge_fade := Vector2(EDGE_FADE_START, EDGE_FADE_END)
var edge_parameters := Vector4(EDGE_FADE_START, EDGE_FADE_END, 1.0, 0.0)
var edge_world_to_local := Transform3D.IDENTITY
## Upper bound of ambient plus sun on scenery (1 = the originals' full brightness).
var light_limit := 1.0
## Matches ARENA_SUN_PASS_LAMPS in arena_light.gdshaderinc.
const SUN_PASS_LAMPS := 32
## The painted backdrop's average (linear) colour, its cloud and overlay
## layers included: what a mirror in the ring sees of it (ELPathTracing).
var backdrop_colour := Color.BLACK
var _backdrop_reference := Color.BLACK
## Painted skies keep their dark exposure independently of ordinary receivers.
var _backdrop_materials: Array[ShaderMaterial] = []
var _background_reference := Color.BLACK
var _sky_mask: Texture2D
var _sky_mask_coverage := 0.0
var sky_style := 2 # Internal comparison: 0 authored, 1 palette, 2 directional.
var _sky_phase_seen := -2.0
var _sky_style_seen := -1
var _sky_direction_seen := Vector3.ZERO
var _sky_origin_seen := Vector3.ZERO
var _sky_palette_style := 0
var _sky_palette_strength := 0.0
var _sky_palette_flat := Vector3.ONE
var _sky_palette_horizon := Vector3.ONE
var _sky_palette_zenith := Vector3.ONE
var _sky_sun_direction := Vector3.ZERO
var _sky_origin := Vector3.ZERO
var _sky_palette_revision := 0
static var _sky_mask_paths: Dictionary = {}
static var _sky_mask_manifest_read := false
static var _sky_shaders: Dictionary[bool, Shader] = {}
const LIT_SHADER := preload("res://src/render/arena_lit.gdshader")
const LIT_BLEND_SHADER := preload("res://src/render/arena_lit_blend.gdshader")
const GROUND_SHADER := preload("res://src/render/arena_ground.gdshader")
const SECONDARY_SHADER := preload("res://src/render/arena_secondary.gdshader")
const BACKDROP_SHADER :=preload("res://src/render/arena_backdrop.gdshader")
const SEA_SHADER := preload("res://src/render/arena_sea.gdshader")
## Both editions mark these ordinary waterfall/upper-stream sheets as Magic
## (FIG material 23) to bake their daylight in. They reflect scene light;
## unlike actual fire, lava or magic, they must not stay luminous at night.
const REFLECTED_WATER := {
	"coob69": "combatscenes/alpha32/w_ani1",
	"coob70": "combatscenes/alpha32/w_ani2",
	"coob250": "combatscenes/alpha32/w_ani4",
	"coob251": "combatscenes/alpha32/w_ani3",
}
## The city wall, stair and palm atlases also use Magic for their painted
## lighting. These verified ordinary scenery families receive scene light;
## an unknown Magic atlas remains fullbright until its role is established.
const REFLECTED_CITY_ATLASES := [
	"combatscenes/mask/chaots_obj00",
	"combatscenes/mask/chaots_obj01",
	"combatscenes/synth_obj01",
	"combatscenes/mask/synth_obj00",
]
const GroundFog := preload("res://src/render/arena_ground_fog.gd")
## Per-arena mist colour and opacity limit.
const GROUND_FOG_TINTS := {
	"Black.001": Color(0.67, 0.70, 0.69, 0.39), # Black Forest
	"Black.002": Color(0.65, 0.67, 0.65, 0.34), # Black Tombs
	"Green.002": Color(0.69, 0.74, 0.70, 0.48), # Lost City
}
## The original cutout pass accepts alpha bytes greater than 200.
const MASKED_ALPHA_CUTOFF := 201.0 / 255.0
## Enclosed halls: how far from the centre their ring of tall scenery starts.
## The Dungeon hall's arches stand 18.7 from the centre and its outer wall at
## 28. The camera zooms as far as anywhere else; once it stands beyond the
## ring, the arches on its side of the hall are hidden, since from there it
## sees their backs and cut pillars across the front of the picture (player
## report #71).
const CAMERA_RADIUS := {"Dungeon.001": 18.0, "KinetsCity.001": 12.0}
## Beyond the ring, an arch is hidden while its bearing from the hall's centre
## lies within this angle of the camera's (radians).
const NEAR_SIDE_ANGLE := deg_to_rad(75.0)
## Slender tall scenery (no wider than HANGING_WIDTH) whose lowest point
## hangs at least HANGING_CLEARANCE above the ground, such as the banners
## and chains of the White Lord's hall, hangs over the fight: it is hidden
## while it covers any place a hero or creature stands. The originals keep
## it in view; from the standing battle views a banner hung across the
## enemy's creatures (player report). Tree crowns and wide drapes, broader
## than this, keep the older test.
const HANGING_CLEARANCE := 2.0
const HANGING_WIDTH := 1.5
## Heights above the ground at which the places of the fight are checked.
const FIELD_HEIGHTS := [0.5, 1.5]
## Hanging tall scenery (model -> true), and the places of the fight in
## arena space; made on first use.
var _hanging: Dictionary = {}
var _hanging_found := false
var _field_points: Array[Vector3] = []
var _lit: Dictionary = {}
var _unlit: Dictionary = {}
var _ground_fog: GroundFog
## The painted sky, water and low mist retain their authored palette at the
## arena's ordinary light level, but follow the cycle and spell lighting.
var _atmosphere_reference := Vector3.ONE
var _atmosphere_seen := Vector3(-1.0, -1.0, -1.0)
var _water_sun_seen := Vector3.ZERO

static func title(id: String) -> String:
	if ELAllodsArenas.PLACES.has(id): return ELAllodsArenas.title(id)
	var names := {"Green": "Vital forest", "Red": "Chaot desert", "Black": "Synthet wasteland", "Blue": "Kinet mountains",
		"Fort": "Fortress", "Ether": "Ether plane", "Dungeon": "Dungeon", "White": "White Lord's arena",
		"Ship": "Ship", "ChaotsCity": "Chaot city", "VitalsCity": "Vital city", "SynthetsCity": "Synthet city", "KinetsCity": "Kinet city"}
	var key := id.get_slice(".", 0)
	return String(names.get(key, key)) + (" · " + str(int(id.get_slice(".", 1))) if key in ["Green", "Red", "Black", "Blue"] else "")

func build(profile: ELProfile, arena_id := "Green.001") -> bool:
	_profile = profile
	scene_id = arena_id
	var place := ELAllodsArenas.PLACES.has(arena_id) and ELAllodsArenas.new().build(self, arena_id)
	if not place:
		arena_id = ELAllodsArenas.stand_in(arena_id)
		scene_id = arena_id
		definition = profile.table("CombatSceneDB").get(arena_id, {})
	if definition.is_empty():
		errors.append("Missing arena " + arena_id)
		return false
	if definition.get("CustomCity", false):
		preload("res://src/render/kinet_city.gd").new().build(self)
	elif not place:
		_ground = _add_model(profile, "cosu%d" % int(definition.SurfaceFigure), "CombatScenes/" + definition.SurfaceTexture)
	var ids: Array = definition.Objects
	var textures: Array = definition.Textures
	var transforms: Array = definition.PosRot
	var types: Array = definition.get("ObjectTypes", [])
	for i in ids.size():
		# Pieces painted on the backdrop's own sheet extend the backdrop (its
		# mist and distant valleys, reaching beyond the ring): drawn unlit and
		# behind everything else, like the backdrop itself.
		var model := _add_model(profile, "coob%d" % int(ids[i]), "CombatScenes/" + textures[i], ELArchive.key(str(textures[i])) == ELArchive.key(str(definition.get("Background", ""))))
		if model == null:
			continue
		var at := i * 7
		model.position = ELFigure.vector(Vector3(transforms[at], transforms[at + 1], transforms[at + 2]))
		# PosRot stores an axis and angle in radians after each position.
		var axis := ELFigure.vector(Vector3(transforms[at + 3], transforms[at + 4], transforms[at + 5]))
		if not axis.is_zero_approx(): model.quaternion = Quaternion(axis.normalized(), transforms[at + 6])
		var id := int(ids[i])
		if not _scenery.has(id): _scenery[id] = model
		if ELArchive.key(str(textures[i])) != ELArchive.key(str(definition.get("Background", ""))):
			_solid_models.append(model)
			for part: MeshInstance3D in model.parts.values():
				if part.mesh != null: _closeup_parts.append(part)
		# Only authored tall scenery can clear the camera's viewing corridor.
		# Low pieces include whole hills supporting separately placed trees;
		# their wide bounds can cross the view without blocking the action.
		if i < types.size():
			if types[i] == "H": _camera_obstacles.append(model)
			if types[i] == "S": _secondary_scenery.append(model)
	_dress_trees()
	_build_hall_shell()
	_build_background(profile)
	var environment := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("222927")
	_background_reference = env.background_color
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	var ambient: Array = definition.AmbColor
	env.ambient_light_color = Color(ambient[0] / 255.0, ambient[1] / 255.0, ambient[2] / 255.0)
	env.ambient_light_energy = 0.38
	environment.environment = env
	environment_settings = env
	add_child(environment)
	light = DirectionalLight3D.new()
	var sun: Array = definition.SunColor
	light.light_color = Color(sun[0] / 255.0, sun[1] / 255.0, sun[2] / 255.0)
	light.light_energy = 0.85
	light.shadow_enabled = true
	light.directional_shadow_max_distance = 65.0
	# Four cascades on desktop Forward+, two on the lighter renderers. The
	# two-split layout needs a wider near region than the four-split layout.
	var four_splits := RenderingServer.get_current_rendering_method() == "forward_plus" and not OS.has_feature("mobile") and not OS.has_feature("web")
	light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if four_splits else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	light.directional_shadow_split_1 = 0.08 if four_splits else 0.28
	light.directional_shadow_split_2 = 0.28
	light.directional_shadow_split_3 = 0.60
	light.directional_shadow_blend_splits = true
	# The sun shines down along the SunDirection line, whichever way the vector
	# points: the original throws figure shadows along it, away from the sun
	# (a wasteland arena points it along -Z, the forest arena along +Z).
	var direction: Array = definition.SunDirection
	add_child(light)
	var toward := ELFigure.vector(Vector3(direction[0], direction[1], direction[2])).normalized()
	if toward.y > 0.0: toward = -toward
	light.look_at_from_position(-toward * 10.0, Vector3.ZERO, Vector3.UP if absf(toward.y) < 0.99 else Vector3.FORWARD)
	_atmosphere_reference = _surface_light()
	if arena_id == "Ship.001": _build_sea(-toward)
	if _ground != null and GROUND_FOG_TINTS.has(arena_id):
		_ground_fog = GroundFog.new()
		_ground_fog.name = "GroundFog"
		_ground_fog.build(GROUND_FOG_TINTS[arena_id], ground_height(0.0, 0.0))
		add_child(_ground_fog)
	if arena_id == "Black.002" and not _window_lamps.is_empty():
		_spirits = GraveSpirits.new()
		add_child(_spirits)
		_spirits.build(profile, _window_lamps)
	if arena_id in ["Green.001", "Green.002", "VitalsCity.001"]:
		_fireflies = Night.fireflies(self)
		add_child(_fireflies)
	_sync_light()
	return errors.is_empty()

## Turn the authored battlefield with its physical sides. Duel models and
## camera tracks stay in the local player's battle-seat coordinates.
func reverse_sides() -> void:
	basis *= Basis(Vector3.LEFT, Vector3.UP, Vector3.FORWARD)
	if _sea != null: (_sea.material_override as ShaderMaterial).set_shader_parameter("sun_direction", light.global_basis.z)

func stir_ground_fog(from: Vector3, to: Vector3, creature_scale: float) -> void:
	if _ground_fog == null: return
	var unplace := transform.affine_inverse()
	var start := unplace * from
	var finish := unplace * to
	_ground_fog.stir(Vector2(start.x, start.z), Vector2(finish.x, finish.z), creature_scale)

## Ship's flat surface combines the deck with the sea. Most of the sea uses
## a planar atlas mapping, while the planks have bespoke UVs.
func _build_sea(sun_direction: Vector3) -> void:
	if _ground == null: return
	var part := _ground.parts.get("surface") as MeshInstance3D
	if part == null or part.mesh == null: return
	var texture := part.get_meta("albedo", null) as Texture2D
	if texture == null: return
	var arrays := part.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var deck := PackedInt32Array()
	var water := PackedInt32Array()
	for i in range(0, indices.size(), 3):
		var sea_triangle := true
		var centre_z := 0.0
		for j in range(i, i + 3):
			var vertex := vertices[indices[j]]
			centre_z += vertex.z / 3.0
			var projected := Vector2(0.500163, 0.5) - Vector2(vertex.z, vertex.x) * 0.0171833
			sea_triangle = sea_triangle and projected.distance_squared_to(uvs[indices[j]]) <= 0.0001 * 0.0001
		# The strip either side of the hull uses different UVs. The sea shader
		# keeps its wood texels under the rails and replaces the open water.
		if sea_triangle or absf(centre_z - 0.0095) > 10.0: water.append_array(indices.slice(i, i + 3))
		else: deck.append_array(indices.slice(i, i + 3))
	if deck.is_empty() or water.is_empty(): return
	_ship_surface = part
	_ship_original_mesh = part.mesh
	_ship_deck_mesh = ArrayMesh.new()
	arrays[Mesh.ARRAY_INDEX] = deck
	_ship_deck_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var sea_mesh := ArrayMesh.new()
	sea_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _sea_surface(vertices, uvs, water))
	_sea = MeshInstance3D.new()
	_sea.mesh = sea_mesh
	_sea.extra_cull_margin = 0.4
	_sea.transform = part.transform
	_sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = SEA_SHADER
	material.set_shader_parameter("sun_direction", sun_direction)
	material.set_shader_parameter("ship_atlas", texture)
	_sea.material_override = material
	_ground.add_child(_sea)
	set_water(false)

# Split long water edges at their midpoints. Both adjacent triangles split
# the same edge, preserving the original UV seams and hull outline.
static func _sea_surface(vertices: PackedVector3Array, uvs: PackedVector2Array, water: PackedInt32Array) -> Array:
	var points := vertices.duplicate()
	var tex := uvs.duplicate()
	var indices := PackedInt32Array()
	var pending := water.duplicate()
	var midpoints := {}
	while not pending.is_empty():
		var count := pending.size()
		var a := pending[count-3]
		var b := pending[count-2]
		var c := pending[count-1]
		pending.resize(count-3)
		var ab := points[a].distance_squared_to(points[b])
		var bc := points[b].distance_squared_to(points[c])
		var ca := points[c].distance_squared_to(points[a])
		if maxf(ab,maxf(bc,ca)) <= 1.44:
			indices.append(a)
			indices.append(b)
			indices.append(c)
			continue
		var first := a
		if bc > ab and bc >= ca:
			a = b
			b = c
			c = first
		elif ca > ab:
			a = c
			c = b
			b = first
		var edge := Vector2i(mini(a,b),maxi(a,b))
		if not midpoints.has(edge):
			midpoints[edge] = points.size()
			points.append((points[a]+points[b])*0.5)
			tex.append((tex[a]+tex[b])*0.5)
		var mid: int = midpoints[edge]
		pending.append_array(PackedInt32Array([a,mid,c,mid,b,c]))
	var result := []
	result.resize(Mesh.ARRAY_MAX)
	result[Mesh.ARRAY_VERTEX] = points
	result[Mesh.ARRAY_TEX_UV] = tex
	result[Mesh.ARRAY_INDEX] = indices
	return result

func set_water(enabled: bool) -> void:
	for stream in _streams: stream.set_shader_parameter("running_water", enabled)
	if _sea == null: return
	_ship_surface.mesh = _ship_deck_mesh if enabled else _ship_original_mesh
	_sea.visible = enabled

func is_surface(model: ELModel) -> bool:
	return model == _ground

## Whether this scenery casts a traced sun shadow (see _near_side).
func shades_from_sun(model: ELModel) -> bool:
	return not _near_side.has(model)

func is_normal_secondary_receiver(model: ELModel, part: MeshInstance3D) -> bool:
	var material := ELTreeWind.base(part.material_override) as ShaderMaterial
	return model in _secondary_scenery and material != null and material.shader == LIT_SHADER

func set_secondary_lights(sources: PackedFloat32Array) -> void:
	if _secondary_sources == sources: return
	_secondary_sources = sources
	_update_secondary_overlays()

func set_secondary_traced(traced: bool) -> void:
	if _secondary_traced == traced: return
	_secondary_traced = traced
	_update_secondary_overlays()

func _update_secondary_overlays() -> void:
	if _secondary_traced or _secondary_sources.is_empty():
		for part: MeshInstance3D in _secondary_overlays:
			if is_instance_valid(part) and part.material_overlay == _secondary_overlays[part]:
				part.material_overlay = null
		return
	var sources := PackedVector4Array()
	# The shader accepts two vectors for each combat light slot.
	sources.resize(ELCombatEffects.LIGHT_POOL * 2)
	for i in _secondary_sources.size() / 4:
		var at := 4 * i
		sources[i] = Vector4(_secondary_sources[at], _secondary_sources[at + 1],
			_secondary_sources[at + 2], _secondary_sources[at + 3])
	if is_instance_valid(_ground):
		_update_secondary_model(_ground, sources)
	for model: ELModel in _secondary_scenery:
		if is_instance_valid(model):
			_update_secondary_model(model, sources)

func _update_secondary_model(model: ELModel, sources: PackedVector4Array) -> void:
	for part: MeshInstance3D in model.parts.values():
		var base := part.material_override as ShaderMaterial
		if base == null or not part.has_meta("albedo"): continue
		var detail: bool = base == _detail_materials.get(part)
		var normal_aware := model != _ground
		if normal_aware:
			if not is_normal_secondary_receiver(model, part): continue
		elif not detail and base.shader != LIT_SHADER: continue
		var overlay: ShaderMaterial = _secondary_overlays.get(part)
		if part.material_overlay != null and part.material_overlay != overlay: continue
		if overlay == null:
			overlay = ShaderMaterial.new()
			overlay.shader = SECONDARY_SHADER
			overlay.render_priority = Material.RENDER_PRIORITY_MIN
			overlay.set_shader_parameter("base_texture", part.get_meta("albedo"))
			if ELTreeWind.moving(base): overlay = tree_wind.material_for(overlay, base.get_meta(ELTreeWind.ROOT))
			_secondary_overlays[part] = overlay
			_lit_materials.append(overlay)
			_edge_material(overlay)
		var tint: Color = Color.WHITE if detail else base.get_shader_parameter("albedo_tint")
		overlay.set_shader_parameter("base_alpha", tint.a)
		overlay.set_shader_parameter("alpha_cutoff", 0.5 if detail else base.get_shader_parameter("alpha_cutoff"))
		overlay.set_shader_parameter("two_sided", detail)
		overlay.set_shader_parameter("normal_aware", normal_aware)
		overlay.set_shader_parameter("sources", sources)
		overlay.set_shader_parameter("source_count", _secondary_sources.size() / 8)
		if part.material_overlay != overlay: part.material_overlay = overlay

func scenery(id: int) -> ELModel:
	return _scenery.get(id)

func set_shadow_filter(soft: bool) -> void:
	# Forward+ supports contact-hardening shadows. Use the traced sun's
	# angular radius and let distance from the caster widen the penumbra.
	var disc := soft and RenderingServer.get_current_rendering_method() == "forward_plus"
	light.light_angular_distance = rad_to_deg(atan(ELPathTracingSupport.SUN_RADIUS)) if disc else 0.0
	light.shadow_blur = 2.0 if soft and not disc else 1.0

## Keeps the scenery's light limit in step with the ambient light, which
## combat effects dim and restore.
func _sync_light() -> void:
	if environment_settings == null: return
	_sync_windows()
	# At grazing angles a thin limb projects across most of the board.
	# Fade only its raster silhouette, keeping sky and light direction intact.
	if light != null and light.shadow_enabled:
		# Keep the sunset silhouette near full strength until the shadow
		# extends about three times the caster's height.
		var opacity := lerpf(0.4, 1.0, smoothstep(0.08, 0.35, light.basis.z.y))
		if not is_equal_approx(light.shadow_opacity, opacity): light.shadow_opacity = opacity
	_sync_atmosphere_light()
	var ambient := environment_settings.ambient_light_color * environment_settings.ambient_light_energy
	# Only the Compatibility renderer adds a shadowed sun in a display-encoded pass.
	var encoded := light != null and light.visible and light.shadow_enabled and ELEffectLook.encoded_sun_pass(environment_settings)
	ambient.a = light_limit + (1000.0 if encoded else 0.0)
	_sync_sun_pass_lamps(encoded)
	# Daylight on level ground (spell lamps roll off by what it already gives
	# a surface; a scene-light effect dims the sun with it).
	var daylight := _surface_light()
	var to_local := (global_transform if is_inside_tree() else transform).affine_inverse()
	var endpoint := pow(clampf(maxf(_atmosphere_seen.x, maxf(_atmosphere_seen.y, _atmosphere_seen.z)), 0.0, 1.0), SKY_EXPOSURE_POWER)
	var enabled := ELDayNight.outdoor_arena(scene_id) and environment_settings.has_meta(ELDayNight.LIGHT_GAIN)
	var edge := Vector4(edge_fade.x, edge_fade.y, endpoint, 1.0 if enabled else 0.0)
	if ambient == _ambient_seen and daylight == _daylight_seen and edge == edge_parameters and to_local == edge_world_to_local: return
	_ambient_seen = ambient
	_daylight_seen = daylight
	edge_parameters = edge
	edge_world_to_local = to_local
	# The colour is given in display encoding; shaders light in linear terms.
	var linear := environment_settings.ambient_light_color.srgb_to_linear() * environment_settings.ambient_light_energy
	var level := Vector3(linear.r, linear.g, linear.b)
	for material: ShaderMaterial in _lit_materials:
		material.set_shader_parameter("ambient_light", level)
		material.set_shader_parameter("light_limit", light_limit)
		material.set_shader_parameter("encoded_sun_pass", encoded)
		material.set_shader_parameter("daylight", daylight)
		_edge_material(material)
	if is_instance_valid(_sea): _edge_material(_sea.material_override)
	if is_instance_valid(_ground_fog): _edge_material(_ground_fog.material_override)

func _enter_tree() -> void:
	get_tree().node_added.connect(_on_tree_node_changed)
	get_tree().node_removed.connect(_on_tree_node_changed)
	_scene_lamps_dirty = true

func _exit_tree() -> void:
	get_tree().node_added.disconnect(_on_tree_node_changed)
	get_tree().node_removed.disconnect(_on_tree_node_changed)

func _on_tree_node_changed(node: Node) -> void:
	if node is OmniLight3D: _scene_lamps_dirty = true

## The Compatibility renderer draws a shadowed sun in a pass of its own, over
## a surface that already holds the lamps. Give that pass the lamps (window
## lights, glowing figures, spells) so it can add only the sun's share.
func _sync_sun_pass_lamps(encoded: bool) -> void:
	var data := PackedVector4Array()
	if encoded and is_visible_in_tree():
		if _scene_lamps_dirty:
			_scene_lamps_dirty = false
			_scene_lamps.clear()
			for node in get_viewport().find_children("*", "OmniLight3D", true, false):
				_scene_lamps.append(node as OmniLight3D)
		var centre := global_position
		var lamps := []
		for lamp: OmniLight3D in _scene_lamps:
			if not is_instance_valid(lamp) or not lamp.is_visible_in_tree() or lamp.light_energy == 0.0 or lamp.omni_range <= 0.0: continue
			# Arena scenery sits on the first render layer.
			if lamp.get_viewport() != get_viewport() or not (lamp.light_cull_mask & 1): continue
			var reach := maxf(0.0, lamp.global_position.distance_to(centre) - lamp.omni_range)
			lamps.append([reach / (lamp.omni_range * absf(lamp.light_energy)), lamp])
		if lamps.size() > SUN_PASS_LAMPS:
			lamps.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
			lamps.resize(SUN_PASS_LAMPS)
		for entry: Array in lamps:
			var lamp: OmniLight3D = entry[1]
			var tone := lamp.light_color.srgb_to_linear() * lamp.light_energy
			var at := lamp.global_position
			data.append(Vector4(at.x, at.y, at.z, 1.0 / lamp.omni_range))
			data.append(Vector4(tone.r, tone.g, tone.b, lamp.omni_attenuation))
	# Materials made later (ground detail, secondary overlays) need the list too.
	if data == _sun_pass_lamps and _lit_materials.size() == _sun_pass_material_count: return
	_sun_pass_lamps = data
	_sun_pass_material_count = _lit_materials.size()
	var padded := data.duplicate()
	padded.resize(SUN_PASS_LAMPS * 2)
	for material: ShaderMaterial in _lit_materials:
		material.set_shader_parameter("sun_pass_lamps", padded)
		material.set_shader_parameter("sun_pass_lamp_count", data.size() / 2)

func _edge_material(material: ShaderMaterial) -> void:
	material.set_shader_parameter("arena_edge", edge_parameters)
	material.set_shader_parameter("arena_world_to_local", edge_world_to_local)

func edge_factor(world: Vector3) -> float:
	if edge_parameters.w < 0.5 or edge_parameters.z >= 1.0: return 1.0
	var local := edge_world_to_local * world
	return lerpf(1.0, edge_parameters.z, smoothstep(edge_parameters.x, edge_parameters.y, Vector2(local.x, local.z).length()))

## Light falling onto a level patch of ground, in linear colour. This is
## only a palette multiplier for the unlit atmosphere, not another light
## on the opaque scene. In particular it does not interfere with tracing.
func _surface_light() -> Vector3:
	var ambient := Color.BLACK
	if environment_settings != null:
		ambient = environment_settings.ambient_light_color.srgb_to_linear() * environment_settings.ambient_light_energy
	var sun := Color.BLACK
	if is_instance_valid(light) and light.visible:
		sun = light.light_color.srgb_to_linear() * maxf(0.0, light.light_energy) * maxf(light.basis.z.normalized().y, 0.0)
	var level := Vector3(ambient.r + sun.r, ambient.g + sun.g, ambient.b + sun.b)
	return level.clamp(Vector3.ZERO, Vector3.ONE * maxf(light_limit, 0.0))

static func atmosphere_gain(current: Vector3, reference: Vector3) -> Vector3:
	# A black channel in the original lighting has no meaningful ratio.
	# Use the overall brightness there, avoiding coloured spikes or NaNs.
	var weights := Vector3(0.2126, 0.7152, 0.0722)
	var mean := current.dot(weights) / maxf(reference.dot(weights), 0.0001)
	if reference.length_squared() < 0.00000001: mean = 1.0
	var gain := Vector3.ZERO
	for axis in 3:
		gain[axis] = current[axis] / reference[axis] if reference[axis] > 0.0001 else mean
	# Retain the full dimming range; large authored light flashes cannot
	# turn the water or mist into an unbounded HDR light source.
	return gain.clamp(Vector3.ZERO, Vector3.ONE * 2.0)

## The original sky atlases contain daylight gradients and white clouds.
## Moonlit surface exposure alone left those whites visibly daylit. Give
## the sky its own stronger, smooth low-light response, keeping
## the authored day/flash gain and colour ratios exact. Water, mist, ordinary
## scenery and actual emitted light retain their separate scene response.
static func sky_gain(scene_gain: Vector3) -> Vector3:
	var exposure := clampf(maxf(scene_gain.x, maxf(scene_gain.y, scene_gain.z)), 0.0, 1.0)
	return scene_gain * pow(exposure, SKY_EXPOSURE_POWER)

static func sky_phase_weights(phase: float) -> Vector3:
	if phase < 0.0: return Vector3.ZERO
	var height := sin((fposmod(phase, 1.0) - 0.25) * TAU)
	var golden := smoothstep(-0.10, 0.10, height) * (1.0 - smoothstep(0.35, 0.70, height))
	var evening := smoothstep(-0.28, -0.04, height) * (1.0 - smoothstep(0.08, 0.30, height))
	var night := 1.0 - smoothstep(-0.30, -0.02, height)
	return Vector3(golden, evening, night)

static func _sky_tint(colour: Color) -> Vector3:
	var linear := colour.srgb_to_linear()
	var rgb := Vector3(linear.r, linear.g, linear.b)
	return rgb / maxf(rgb.dot(Vector3(0.2126, 0.7152, 0.0722)), 0.000001)

static func sky_palette(weights: Vector3, region := 0) -> Vector3:
	var total := weights.x + weights.y + weights.z
	if total <= 0.0: return Vector3.ONE
	var golden := Color(1.0, 0.68, 0.40) if region != 2 else Color(0.45, 0.62, 0.82)
	var evening := Color(0.78, 0.48, 0.50) if region == 0 else (Color(0.94, 0.54, 0.47) if region == 1 else Color(0.25, 0.32, 0.52))
	return (_sky_tint(golden) * weights.x + _sky_tint(evening) * weights.y + _sky_tint(Color(0.24, 0.34, 0.58)) * weights.z) / total

static func sky_palette_strength(weights: Vector3) -> float:
	# Overlapping twilight phases blend their strengths instead of adding
	# up to a fully replaced orange/purple sky at the sunset boundary.
	return weights.dot(Vector3(0.68, 0.70, 0.75)) / maxf(1.0, weights.x + weights.y + weights.z)

static func sky_tone_linear(colour: Color, palette: Vector3, strength: float) -> Color:
	if strength <= 0.0: return colour
	var linear := Vector3(colour.r, colour.g, colour.b)
	var luminance := linear.dot(Vector3(0.2126, 0.7152, 0.0722))
	var changed := palette * luminance
	var peak := maxf(changed.x, maxf(changed.y, changed.z))
	var saturation := minf(1.0, maxf(1.0 - luminance, 0.0) / maxf(peak - luminance, 0.000001))
	changed = Vector3.ONE * luminance + (changed - Vector3.ONE * luminance) * saturation
	linear = linear.lerp(changed, clampf(strength, 0.0, 1.0))
	return Color(linear.x, linear.y, linear.z, colour.a)

func set_sky_style(style: int) -> void:
	sky_style = clampi(style, 0, 2)
	_sync_atmosphere_light()

func _sky_material_palette(material: ShaderMaterial) -> void:
	material.set_shader_parameter("sky_palette_style", _sky_palette_style)
	material.set_shader_parameter("sky_palette_strength", _sky_palette_strength)
	material.set_shader_parameter("sky_palette_flat", _sky_palette_flat)
	material.set_shader_parameter("sky_palette_horizon", _sky_palette_horizon)
	material.set_shader_parameter("sky_palette_zenith", _sky_palette_zenith)
	material.set_shader_parameter("sky_sun_direction", _sky_sun_direction)
	material.set_shader_parameter("sky_origin", _sky_origin)
	material.set_shader_parameter("sky_mask_enabled", _sky_mask != null)
	if _sky_mask != null: material.set_shader_parameter("sky_mask", _sky_mask)

func _sync_sky_palette() -> bool:
	var phase := float(environment_settings.get_meta(ELDayNight.LIGHT_PHASE, -1.0))
	# The physical lamp becomes the moon at sunset. The golden horizon must
	# continue following the sun below the horizon rather than jump with it.
	var direction: Vector3 = environment_settings.get_meta(ELDayNight.SUN_DIRECTION, Vector3.FORWARD) if sky_style == 2 else _sky_sun_direction
	var origin := (global_position if is_inside_tree() else position) if sky_style == 2 else _sky_origin
	if phase == _sky_phase_seen and sky_style == _sky_style_seen and direction == _sky_direction_seen and origin == _sky_origin_seen: return false
	_sky_phase_seen = phase
	_sky_style_seen = sky_style
	_sky_direction_seen = direction
	_sky_origin_seen = origin
	var weights := sky_phase_weights(phase)
	var style := sky_style if phase >= 0.0 else 0
	var strength := sky_palette_strength(weights) if style > 0 else 0.0
	var flat := sky_palette(weights)
	var horizon := sky_palette(weights, 1)
	var zenith := sky_palette(weights, 2)
	var changed := style != _sky_palette_style or strength != _sky_palette_strength or flat != _sky_palette_flat or horizon != _sky_palette_horizon or zenith != _sky_palette_zenith
	var directional := style == 2 and strength > 0.0 and not horizon.is_equal_approx(zenith)
	changed = changed or (directional and (direction != _sky_sun_direction or origin != _sky_origin))
	if directional:
		_sky_sun_direction = direction
		_sky_origin = origin
	if not changed: return false
	_sky_palette_style = style
	_sky_palette_strength = strength
	_sky_palette_flat = flat
	_sky_palette_horizon = horizon
	_sky_palette_zenith = zenith
	_sky_palette_revision += 1
	for material: ShaderMaterial in _backdrop_materials: _sky_material_palette(material)
	for material: ShaderMaterial in _unlit.values(): _sky_material_palette(material)
	if is_instance_valid(_sea): _sky_material_palette(_sea.material_override)
	return true

func _load_sky_mask(profile: ELProfile) -> void:
	if not _sky_mask_manifest_read:
		var path := "res://assets/sky_masks/mask_manifest.json"
		if FileAccess.file_exists(path):
			var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
			if parsed is Dictionary: _sky_mask_paths = parsed.get("scenes", parsed)
		_sky_mask_manifest_read = true
	var sky_id := "Blue.001" if definition.get("CustomCity", false) else str(definition.get("Sky", scene_id))
	var name := str(_sky_mask_paths.get(profile.id + ":" + sky_id, ""))
	if name.is_empty(): return
	var key := "__sky_mask__/" + name
	if not profile._textures.has(key): profile._textures[key] = load("res://assets/sky_masks/" + name)
	_sky_mask = profile._textures[key]
	if _sky_mask == null: return
	if _sky_mask.has_meta("sky_coverage"):
		_sky_mask_coverage = float(_sky_mask.get_meta("sky_coverage"))
	else:
		var image := _sky_mask.get_image().duplicate()
		if image.is_compressed(): image.decompress()
		image.clear_mipmaps()
		image.resize(32, 32, Image.INTERPOLATE_BILINEAR)
		var sum := 0.0
		for y in 32:
			for x in 32: sum += image.get_pixel(x, y).r
		_sky_mask_coverage = sum / 1024.0
		_sky_mask.set_meta("sky_coverage", _sky_mask_coverage)
	for material: ShaderMaterial in _unlit.values(): _sky_material_palette(material)

func _sync_atmosphere_light() -> void:
	if environment_settings == null: return
	var gain := atmosphere_gain(_surface_light(), _atmosphere_reference)
	var palette_changed := _sync_sky_palette()
	if not gain.is_equal_approx(_atmosphere_seen) or palette_changed:
		_atmosphere_seen = gain
		var sky := sky_gain(gain)
		for material: ShaderMaterial in _backdrop_materials:
			material.set_shader_parameter("scene_light_gain", sky)
		for material: ShaderMaterial in _unlit.values():
			material.set_shader_parameter("scene_light_gain", sky)
		# Mirrors must see the same darkened sky as the camera. This average
		# is already linear; applying the material's sRGB conversion here
		# would brighten the reflection again.
		backdrop_colour = _backdrop_reference * Color(sky.x, sky.y, sky.z)
		# This shared reflection colour remains an approximation: global mask
		# coverage and an upper-sky weighted palette stand in for per-ray sky
		# sampling, just as the authored cloud average uses global alpha.
		var reflected_palette := _sky_palette_flat if _sky_palette_style == 1 else _sky_palette_horizon.lerp(_sky_palette_zenith, 0.7)
		backdrop_colour = backdrop_colour.lerp(sky_tone_linear(backdrop_colour, reflected_palette, _sky_palette_strength), _sky_mask_coverage)
		environment_settings.background_color = atmosphere_colour(_background_reference, sky)
		if _sky_palette_strength > 0.0:
			var background_palette := _sky_palette_flat if _sky_palette_style == 1 else _sky_palette_zenith
			environment_settings.background_color = sky_tone_linear(environment_settings.background_color.srgb_to_linear(), background_palette, _sky_palette_strength).linear_to_srgb()
		if is_instance_valid(_sea):
			(_sea.material_override as ShaderMaterial).set_shader_parameter("scene_light_gain", gain)
			(_sea.material_override as ShaderMaterial).set_shader_parameter("scene_sky_gain", sky)
		if is_instance_valid(_ground_fog): _ground_fog.set_light(gain)
	if is_instance_valid(_sea) and is_instance_valid(light):
		var direction := light.basis.z.normalized()
		if not direction.is_equal_approx(_water_sun_seen):
			_water_sun_seen = direction
			(_sea.material_override as ShaderMaterial).set_shader_parameter("sun_direction", direction)

## A display-encoded material tint scaled by linear illumination. Alpha is
## coverage, not brightness; leave it and the exact authored daylight intact.
static func atmosphere_colour(colour: Color, gain: Vector3) -> Color:
	if gain.is_equal_approx(Vector3.ONE): return colour
	return (colour.srgb_to_linear() * Color(gain.x, gain.y, gain.z)).linear_to_srgb()

## Optional close-up ground grain using the arena's authored detail texture
## and world-space tile size. Missing detail art keeps the original material.
## Materials are created on demand; Off restores the exact original material.
func set_detail(enabled: bool) -> void:
	if _ground == null: return
	if enabled and _detail_materials.is_empty():
		var name := str(definition.get("DetailTextureName", ""))
		if name.is_empty(): return
		var texture := _profile.texture("CombatScenes/" + name)
		if texture == null: return
		# These original maps are dark grain, not neutral-grey detail maps.
		# Centre their signal so the option preserves the arena's brightness.
		# On a copy: resizing the texture's own image would leave the detail
		# sheet one pixel wide for everything that reads it later.
		var average: Image = texture.get_image().duplicate()
		average.clear_mipmaps()
		average.resize(1, 1, Image.INTERPOLATE_LANCZOS)
		var neutral := average.get_pixel(0, 0)
		for part: MeshInstance3D in _ground.parts.values():
			var base := part.material_override
			if part.mesh == null or base == null or not part.has_meta("albedo"): continue
			_ground_materials[part] = base
			var detail := ShaderMaterial.new()
			detail.shader = GROUND_SHADER
			detail.set_shader_parameter("base_texture", part.get_meta("albedo"))
			_lit_materials.append(detail)
			_ambient_seen = Color(-1, -1, -1)
			detail.set_shader_parameter("detail_texture", texture)
			detail.set_shader_parameter("detail_neutral", (neutral.r + neutral.g + neutral.b) / 3.0)
			detail.set_shader_parameter("detail_tile_size", maxf(0.01, float(definition.get("DetailTextureTileSize", 2.0))))
			_detail_materials[part] = detail
	for part: MeshInstance3D in _ground_materials:
		part.material_override = _detail_materials[part] if enabled else _ground_materials[part]
	_update_secondary_overlays()

func ground_height(x: float, z: float) -> float:
	# Presentation helpers and cached arenas need not keep the ground as
	# child zero. Use the actual surface, including a partially built arena.
	var surface := _ground
	if not is_instance_valid(surface) or surface.figures.is_empty(): return 0.0
	if _ground_height_index == null:
		_ground_height_index = ELGroundHeightIndex.new()
		_ground_height_index.build(surface.figures)
	var local := transform.affine_inverse() * Vector3(x, 0, z)
	return _ground_height_index.height(local.x, local.z)

## Whether a figure `radius` wide stands clear at `spot` (x, z): no scenery
## (rocks, walls, trees, bushes) rises between its knees and its head inside
## that circle, and the ground there is not a slope or a cliff.
func clear_spot(spot: Vector2, radius: float, height := 3.0) -> bool:
	var floor_height := ground_height(spot.x, spot.y)
	for angle in 8:
		var around := spot + Vector2.from_angle(angle * TAU / 8.0) * radius
		if absf(ground_height(around.x, around.y) - floor_height) > 0.6: return false
	var local := transform.affine_inverse() * Vector3(spot.x, 0, spot.y)
	spot = Vector2(local.x, local.z)
	var low := floor_height + 0.35
	var high := floor_height + height
	var reach := Rect2(spot - Vector2.ONE * radius, Vector2.ONE * radius * 2.0)
	for solid: Dictionary in _solid_list():
		if not (solid.box as Rect2).intersects(reach): continue
		var triangles: PackedVector3Array = solid.triangles
		for i in range(0, triangles.size(), 3):
			var a := triangles[i]
			var b := triangles[i + 1]
			var c := triangles[i + 2]
			if minf(a.x, minf(b.x, c.x)) > reach.end.x or maxf(a.x, maxf(b.x, c.x)) < reach.position.x: continue
			if minf(a.z, minf(b.z, c.z)) > reach.end.y or maxf(a.z, maxf(b.z, c.z)) < reach.position.y: continue
			if minf(a.y, minf(b.y, c.y)) > high or maxf(a.y, maxf(b.y, c.y)) < low: continue
			# The surface over the spot itself.
			var va := Vector2(a.x, a.z)
			var determinant := (Vector2(b.x, b.z) - va).cross(Vector2(c.x, c.z) - va)
			if absf(determinant) > 0.00001:
				var u := (spot - va).cross(Vector2(c.x, c.z) - va) / determinant
				var v := (Vector2(b.x, b.z) - va).cross(spot - va) / determinant
				if u >= 0.0 and v >= 0.0 and u + v <= 1.0:
					var over := a.y + (b.y - a.y) * u + (c.y - a.y) * v
					if over > low and over < high: return false
			# Its edges crossing the circle (upright cards and walls).
			for edge: Array in [[a, b], [b, c], [c, a]]:
				var from: Vector3 = edge[0]
				var to: Vector3 = edge[1]
				var flat := Vector2(to.x - from.x, to.z - from.z)
				var along := 0.0 if flat.length_squared() < 0.000001 else clampf((spot - Vector2(from.x, from.z)).dot(flat) / flat.length_squared(), 0.0, 1.0)
				var closest := from.lerp(to, along)
				if Vector2(closest.x, closest.z).distance_to(spot) > radius: continue
				# The edge's highest and lowest point within the circle are
				# near its closest point; its ends cover upright edges.
				var top := maxf(closest.y, maxf(from.y, to.y) if flat.length() < radius * 2.0 else closest.y)
				var bottom := minf(closest.y, minf(from.y, to.y) if flat.length() < radius * 2.0 else closest.y)
				if top > low and bottom < high: return false
	return true

func _solid_list() -> Array:
	if not _solids.is_empty() or _solid_models.is_empty(): return _solids
	for model: ELModel in _solid_models:
		if not is_instance_valid(model): continue
		# Attached scenery (such as the Kinet guardians) inherits the
		# building transform. Collision triangles stay in arena space.
		var placement := model.transform
		var parent := model.get_parent()
		while parent is Node3D and parent != self:
			placement = (parent as Node3D).transform * placement
			parent = parent.get_parent()
		var triangles := PackedVector3Array()
		var low := Vector2.INF
		var high := -Vector2.INF
		for part: MeshInstance3D in model.parts.values():
			if part.mesh == null: continue
			var place := placement * part.transform
			for surface in part.mesh.get_surface_count():
				var arrays := part.mesh.surface_get_arrays(surface)
				var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(vertices.size()))
				for index in indices:
					var point := place * vertices[index]
					triangles.append(point)
					low = low.min(Vector2(point.x, point.z))
					high = high.max(Vector2(point.x, point.z))
		if not triangles.is_empty(): _solids.append({"box": Rect2(low, high - low), "triangles": triangles})
	return _solids

func _backdrop_foot(point: Vector3) -> Vector3:
	if _ground == null or _ground.figures.is_empty(): return point
	var nearest := Vector3.ZERO
	var distance := INF
	for figure: Dictionary in _ground.figures.values():
		var vertices: PackedVector3Array = figure.arrays[Mesh.ARRAY_VERTEX]
		for vertex in vertices:
			var distance_squared := point.distance_squared_to(vertex)
			if distance_squared < distance:
				distance = distance_squared
				nearest = vertex
	# The backdrop shares the ground's outline, with a small overlap at its foot.
	return nearest - Vector3(signf(nearest.x), 1.0, signf(nearest.z)) * 0.01

func _build_background(profile: ELProfile) -> void:
	_load_sky_mask(profile)
	# The original engine wraps four atlas panels around a twelve-segment ring.
	var corners := [
		[Vector2(8, 348), Vector2(678, 348), Vector2(678, 679), Vector2(8, 679)],
		[Vector2(8, 8), Vector2(678, 8), Vector2(678, 339), Vector2(8, 339)],
		[Vector2(686, 8), Vector2(686, 678), Vector2(1017, 678), Vector2(1017, 8)],
		[Vector2(8, 689), Vector2(678, 689), Vector2(678, 1020), Vector2(8, 1020)]]
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	vertices.resize(32)
	uvs.resize(32)
	var city := bool(definition.get("CustomCity", false))
	var radius: float = preload("res://src/render/kinet_city.gd").RADIUS if city else definition.get("Radius", 28.5)
	# A place of Evil Islands ends in hills and dips: its ring has a level foot.
	var place := definition.has("Radius")
	# A panel that must not be seen gives way to another, ~n mirrored.
	var panels: Array = definition.get("Panels", [0, 1, 2, 3])
	for panel in 4:
		var section := 3 - panel
		var mirrored: bool = panels[panel] < 0
		var quad: Array = corners[~panels[panel] if mirrored else panels[panel]]
		for j in 4:
			var angle := (section * 3 + j) * PI / 6.0
			var x := cos(angle) * radius
			var z := -sin(angle) * radius
			var index := section * 4 + j
			vertices[index] = Vector3(x, definition.Foot, z) if place else _backdrop_foot(Vector3(x, -2.0 if city else 0.0, z))
			vertices[index + 16] = vertices[index] + Vector3(0, radius * 0.72 if place else (radius*1.12 if city else 20), 0)
			# Vital City exposes a white strip at the forest floor. Extend
			# the lower edge beneath the ground, keeping the skyline fixed.
			if scene_id == "VitalsCity.001": vertices[index].y -= 0.25
			var f := (3 - j if mirrored else j) / 3.0
			uvs[index] = Vector2(lerpf(quad[2].x, quad[3].x, f) / 1024.0, 1 - lerpf(quad[3].y, quad[2].y, f) / 1024.0)
			uvs[index + 16] = Vector2(lerpf(quad[1].x, quad[0].x, f) / 1024.0, 1 - lerpf(quad[0].y, quad[1].y, f) / 1024.0)
			if j < 3:
				indices.append_array([index, index + 1, index + 17, index, index + 17, index + 16])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var backdrop := MeshInstance3D.new()
	backdrop.mesh = mesh
	backdrop.material_override = _sky_material(profile.texture("CombatScenes/" + definition.Background))
	# The ring faces inward and is drawn one-sided, as in the original: a view
	# from just outside it (EL2's default view) does not see the near wall.
	backdrop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(backdrop)
	var seen := ELCombatEffects._texture_glow(profile.texture("CombatScenes/" + definition.Background))
	var average := Vector3(seen.x, seen.y, seen.z)
	# Original backdrop draw order: atlas, two independently scrolling halves
	# of BackGroundLayer (the cloud layer), then BackGroundOverlay, which uses
	# the backdrop's atlas UVs. All use this same ring. From the ring's foot to
	# its top, the first half spans image rows 0.5-1, the second rows 0-0.5.
	var clouds_name := String(definition.get("BackGroundLayer", ""))
	if not clouds_name.is_empty():
		var clouds := profile.texture("CombatScenes/" + clouds_name)
		if clouds != null:
			for layer in 2:
				var moving_uvs := uvs.duplicate()
				for section in 4:
					for j in 4:
						var at := section * 4 + j
						moving_uvs[at] = Vector2(j / 3.0, 0.5 - layer * 0.5)
						moving_uvs[at + 16] = Vector2(j / 3.0, 1.0 - layer * 0.5)
				var layer_arrays := arrays.duplicate()
				layer_arrays[Mesh.ARRAY_TEX_UV] = moving_uvs
				var material := _background_layer(layer_arrays, clouds, layer + 1)
				if layer == 0:
					var over := ELCombatEffects._texture_glow(clouds)
					average = Vector3(over.x, over.y, over.z) + average * (1.0 - over.w)
				moving_layers.append(material)
				layer_speeds.append(float(definition.get("RotSpeed%d" % (layer + 1), 0.0)) * 2.0 / PI)
	var front_name := String(definition.get("BackGroundOverlay", ""))
	if not front_name.is_empty():
		var front := profile.texture("CombatScenes/" + front_name)
		if front != null:
			_background_layer(arrays, front, 3)
			var over := ELCombatEffects._texture_glow(front)
			average = Vector3(over.x, over.y, over.z) + average * (1.0 - over.w)
	# Mist between a place of Evil Islands and the painted distance.
	var haze := str(definition.get("Haze", ""))
	if not haze.is_empty():
		var mist := Image.create_empty(4, 64, false, Image.FORMAT_RGBA8)
		for row in 64: mist.fill_rect(Rect2i(0, row, 4, 1), Color(Color(haze), 0.92 * (1.0 - smoothstep(0.02, 0.42, row / 63.0))))
		var mist_uvs := uvs.duplicate()
		for i in 16:
			mist_uvs[i] = Vector2(0.5, 0.01)
			mist_uvs[i + 16] = Vector2(0.5, 0.99)
		var mist_arrays := arrays.duplicate()
		mist_arrays[Mesh.ARRAY_TEX_UV] = mist_uvs
		_background_layer(mist_arrays, ImageTexture.create_from_image(mist), 4)
	backdrop_colour = Color(average.x, average.y, average.z)
	_backdrop_reference = backdrop_colour

## The ring and its transparent layers share the distant backdrop's colour
## conversion, but keep their actual depth and one-sided faces. Multiplying
## StandardMaterial3D.albedo_color would dim in display space in Compatibility.
func _sky_material(texture: Texture2D, blend := false) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = sky_shader(blend)
	material.set_shader_parameter("albedo_texture", texture)
	material.set_shader_parameter("albedo_tint", Color.WHITE)
	material.set_shader_parameter("uv_offset", Vector2.ZERO)
	material.set_shader_parameter("scene_light_gain", Vector3.ONE)
	_sky_material_palette(material)
	if not blend and scene_id == "VitalsCity.001":
		_village_windows(material)
	_backdrop_materials.append(material)
	return material

static func sky_shader(blend: bool) -> Shader:
	if not _sky_shaders.has(blend):
		var shader := Shader.new()
		shader.code = "#define BACKDROP_RING\n" + ("#define BACKDROP_BLEND\n" if blend else "") + BACKDROP_SHADER.code
		_sky_shaders[blend] = shader
	return _sky_shaders[blend]

func _background_layer(arrays: Array, texture: Texture2D, order: int) -> ShaderMaterial:
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := _sky_material(texture, true)
	material.render_priority = order
	node.material_override = material
	add_child(node)
	return material

func _process(delta: float) -> void:
	if is_visible_in_tree(): tree_wind.step(delta)
	_sync_light()
	if _spirits != null and is_visible_in_tree(): _spirits.step(delta, _window_gain)
	for i in moving_layers.size():
		var material := moving_layers[i]
		var offset: Vector2 = material.get_shader_parameter("uv_offset")
		offset.x = fposmod(offset.x + delta * layer_speeds[i], 1.0)
		material.set_shader_parameter("uv_offset", offset)

## Where an enclosed hall's ring of tall scenery starts (INF: no hall).
func camera_radius() -> float:
	return float(CAMERA_RADIUS.get(scene_id, INF))

func clear_camera_view(camera_position: Vector3, target: Vector3, framed: Array = []) -> void:
	# Hide tall scenery between the camera and the central play area. Terrain
	# and small scenery stay visible, including the ground under distant trees.
	var ring := camera_radius()
	var outside := Vector2(camera_position.x, camera_position.z)
	var beyond := is_finite(ring) and outside.length() > ring
	for sector: MeshInstance3D in _hall_shell:
		var middle: Vector3 = global_transform * (sector.get_meta(SECTOR_MIDDLE) as Vector3)
		sector.visible = not (beyond and absf(Vector2(middle.x, middle.z).angle_to(outside)) < NEAR_SIDE_ANGLE)
	# A gate at the ring's edge hides whenever the camera stands beyond it on
	# its side: the view passes over its top but it still covers the fight.
	for gate: Dictionary in _edge_scenery_models():
		var bearing: Vector2 = gate.bearing
		(gate.model as ELModel).visible = not (outside.length() > bearing.length() and absf(bearing.angle_to(outside)) < EDGE_SCENERY_ANGLE)
	_near_side.clear()
	for child: ELModel in _camera_obstacles:
		if child.has_meta(ELAllodsArenas.STANDS):
			child.visible = not ELAllodsArenas.obscures(child, transform.affine_inverse() * camera_position)
			continue
		var obscures := false
		var bearing := Vector2(child.global_position.x, child.global_position.z)
		var centre := Vector3.ZERO
		var pieces := 0
		for part: MeshInstance3D in child.parts.values():
			if part.mesh == null: continue
			centre += (part.global_transform * part.mesh.get_aabb()).get_center()
			pieces += 1
		if pieces > 0: bearing = Vector2(centre.x, centre.z) / pieces
		# Slender street lamps only need the intersection tests below.
		if not child.has_meta("sightline_only") and bearing.length() > 0.01 and absf(bearing.angle_to(outside)) < NEAR_SIDE_ANGLE:
			_near_side[child] = true
			if beyond: obscures = true
		# A box crossing the line of sight is only a hint: a city quarter or a
		# ship's rigging is one wide mesh whose box can take in the middle of
		# the arena from every side. It hides only if its triangles stand
		# across that line or in front of a place of the fight; otherwise the
		# far side's buildings vanished whenever the camera looked at them.
		var focus := target + Vector3(0, 1.5, 0)
		for part: MeshInstance3D in child.parts.values():
			if obscures or part.mesh == null:
				continue
			var box: AABB = part.global_transform * part.mesh.get_aabb()
			if box.size.y <= 2.0 or box.intersects_segment(camera_position, focus) == null: continue
			var to_local := part.global_transform.affine_inverse()
			obscures = _camera_ray_hits(part, to_local * camera_position, to_local * focus) or _part_covers_field(part, camera_position)
		if not obscures and _hanging_models().has(child): obscures = _covers_field(child, camera_position)
		child.visible = not obscures

	# Close-ups can put the lens inside a bank or decoration too low to
	# affect the orbit camera. Test each part in its own bounds, including
	# rotated scenery. Keep the backdrop and the arena surface intact.
	var hidden: Array[MeshInstance3D] = []
	if not framed.is_empty():
		for part: MeshInstance3D in _closeup_parts:
			if not part.visible and part not in _closeup_hidden: continue
			if not part.get_parent().is_visible_in_tree(): continue
			var to_local := part.global_transform.affine_inverse()
			var origin := to_local * camera_position
			for point: Vector3 in framed:
				var focus := to_local * point
				var eye := origin + (origin - focus).normalized() * CAMERA_CLEARANCE
				if not _camera_ray_hits(part, eye, focus): continue
				hidden.append(part)
				break
	for part: MeshInstance3D in _closeup_hidden:
		if part not in hidden: part.show()
	for part: MeshInstance3D in hidden: part.hide()
	_closeup_hidden = hidden

## Brings back everything clear_camera_view hid for the battle camera (the
## hall's shell, the gates, tall scenery and close-up pieces): the
## first-person walker stands among them and should see them all. The next
## clear_camera_view hides them again for the battle view.
func show_all_scenery() -> void:
	for sector: MeshInstance3D in _hall_shell: sector.visible = true
	for gate: Dictionary in _edge_scenery_models(): (gate.model as ELModel).visible = true
	for child: ELModel in _camera_obstacles:
		if is_instance_valid(child): child.visible = true
	_near_side.clear()
	for part: MeshInstance3D in _closeup_hidden:
		if is_instance_valid(part): part.show()
	_closeup_hidden.clear()

## Slender tall scenery hanging clear of the ground (HANGING_CLEARANCE).
func _hanging_models() -> Dictionary:
	if _hanging_found: return _hanging
	_hanging_found = true
	for model: ELModel in _camera_obstacles:
		if not is_instance_valid(model): continue
		var bounds := AABB()
		var found := false
		for part: MeshInstance3D in model.parts.values():
			if part.mesh == null: continue
			var box: AABB = part.global_transform * part.mesh.get_aabb()
			bounds = bounds.merge(box) if found else box
			found = true
		if not found or maxf(bounds.size.x, bounds.size.z) > HANGING_WIDTH: continue
		var centre := bounds.get_center()
		if bounds.position.y - ground_height(centre.x, centre.z) >= HANGING_CLEARANCE: _hanging[model] = true
	return _hanging

## Whether a model's triangles stand between the camera and a place of the
## fight: either hero's, or a creature's at home or on the front line.
func _covers_field(model: ELModel, camera_position: Vector3) -> bool:
	for part: MeshInstance3D in model.parts.values():
		if part.mesh != null and _part_covers_field(part, camera_position): return true
	return false

## Whether one part's triangles stand between the camera and a place of the fight.
func _part_covers_field(part: MeshInstance3D, camera_position: Vector3) -> bool:
	if _field_points.is_empty():
		var places: Array[Vector3] = [ELMeleePlayback.hero_position(0), ELMeleePlayback.hero_position(1)]
		for side in 2:
			for slot in ELMeleePlayback.SLOTS * 2:
				for line: ELMeleePlayback.Line in [ELMeleePlayback.Line.HOME, ELMeleePlayback.Line.FRONT]:
					places.append(ELMeleePlayback.slot_position(side, slot, line, _profile is ELAllodsProfile))
		for place: Vector3 in places:
			for height: float in FIELD_HEIGHTS:
				_field_points.append(Vector3(place.x, ground_height(place.x, place.z) + height, place.z))
	var to_local := part.global_transform.affine_inverse()
	var eye := to_local * camera_position
	for point: Vector3 in _field_points:
		if _camera_ray_hits(part, eye, to_local * point): return true
	return false

## The boxes of banks and trees can cover much of the arena. Test their
## triangles so a shot through an opening doesn't hide the whole piece.
func _camera_ray_hits(part: MeshInstance3D, eye: Vector3, focus: Vector3) -> bool:
	if part.mesh.get_aabb().grow(0.001).intersects_segment(eye, focus) == null: return false
	if not _closeup_faces.has(part):
		var buckets := {}
		var faces := part.mesh.get_faces()
		for i in range(0, faces.size(), 3):
			var a := faces[i]
			var b := faces[i + 1]
			var c := faces[i + 2]
			var centre := (a + b + c) / 3.0
			var cell := Vector2i(floori(centre.x / 4.0), floori(centre.z / 4.0))
			var bounds := AABB(a, Vector3.ZERO).expand(b).expand(c)
			var bucket: Dictionary = buckets.get_or_add(cell, {"box": bounds, "faces": PackedVector3Array()})
			bucket.box = (bucket.box as AABB).merge(bounds)
			bucket.faces.append(a)
			bucket.faces.append(b)
			bucket.faces.append(c)
		_closeup_faces[part] = buckets.values()
	for bucket: Dictionary in _closeup_faces[part]:
		if (bucket.box as AABB).grow(0.001).intersects_segment(eye, focus) == null: continue
		var faces: PackedVector3Array = bucket.faces
		for i in range(0, faces.size(), 3):
			if Geometry3D.segment_intersects_triangle(eye, focus, faces[i], faces[i + 1], faces[i + 2]) != null:
				return true
	return false

## Secondary scenery standing out at the ring (the Ether plane's gates under
## its columns) rather than in the middle: [{"model", "bearing" (x, z)}].
func _edge_scenery_models() -> Array[Dictionary]:
	if _edge_scenery_found: return _edge_scenery
	_edge_scenery_found = true
	for model: ELModel in _secondary_scenery:
		if not is_instance_valid(model): continue
		var centre := Vector3.ZERO
		var pieces := 0
		for part: MeshInstance3D in model.parts.values():
			if part.mesh == null: continue
			centre += (part.global_transform * part.mesh.get_aabb()).get_center()
			pieces += 1
		if pieces == 0: continue
		var bearing := Vector2(centre.x, centre.z) / pieces
		if bearing.length() > EDGE_SCENERY_RADIUS: _edge_scenery.append({"model": model, "bearing": bearing})
	return _edge_scenery

## The tall pieces of an enclosed hall that are not its arches: from beyond
## the ring their pillars stand across the picture. The outer wall is one
## mesh all the way round, so each tall part is cut into sectors by the
## bearing of its triangles from the centre; hiding the whole wall took the
## far side's niches with it whenever the camera zoomed out past the ring.
func _build_hall_shell() -> void:
	if not is_finite(camera_radius()): return
	for model: ELModel in _solid_models:
		if model in _camera_obstacles or model == _ground or not is_instance_valid(model): continue
		# Low walkable foundations are solid, but should never be sliced
		# into camera-facing wall sectors.
		if model.has_meta("keep_foundation"): continue
		for part_name: String in model.parts.keys():
			var part: MeshInstance3D = model.parts[part_name]
			var to_arena := model.transform * part.transform
			if part.mesh == null or (to_arena * part.mesh.get_aabb()).size.y <= 2.0: continue
			var sectors := _shell_sectors(part, to_arena)
			if sectors.is_empty(): continue
			var at := _closeup_parts.find(part)
			if at >= 0: _closeup_parts.remove_at(at)
			model.parts.erase(part_name)
			for k in sectors.size():
				var piece := sectors[k]
				var piece_name := "%s_%d" % [part_name, k]
				piece.name = piece_name
				part.add_sibling(piece)
				model.parts[piece_name] = piece
				_closeup_parts.append(piece)
				_hall_shell.append(piece)
			part.get_parent().remove_child(part)
			part.queue_free()

## A tall shell part as MeshInstance3D sectors sharing its vertices and look.
func _shell_sectors(part: MeshInstance3D, to_arena: Transform3D) -> Array[MeshInstance3D]:
	var built: Array[MeshInstance3D] = []
	var source := part.mesh
	if not source is ArrayMesh: return built
	var mesh_sectors: Array[ArrayMesh] = []
	var sums: Array[Vector3] = []
	var counts := PackedInt32Array()
	counts.resize(HALL_SHELL_SECTORS)
	for k in HALL_SHELL_SECTORS:
		mesh_sectors.append(ArrayMesh.new())
		sums.append(Vector3.ZERO)
	for surface in source.get_surface_count():
		if source.surface_get_primitive_type(surface) != Mesh.PRIMITIVE_TRIANGLES: return []
		var arrays := source.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if indices.is_empty():
			indices.resize(vertices.size())
			for v in vertices.size(): indices[v] = v
		var split: Array[PackedInt32Array] = []
		split.resize(HALL_SHELL_SECTORS)
		for t in range(0, indices.size() - 2, 3):
			var centre := to_arena * ((vertices[indices[t]] + vertices[indices[t + 1]] + vertices[indices[t + 2]]) / 3.0)
			var k := int(fposmod(atan2(centre.z, centre.x) / TAU, 1.0) * HALL_SHELL_SECTORS) % HALL_SHELL_SECTORS
			split[k].append_array([indices[t], indices[t + 1], indices[t + 2]])
			sums[k] += centre
			counts[k] += 1
		for k in HALL_SHELL_SECTORS:
			if split[k].is_empty(): continue
			var piece := arrays.duplicate()
			piece[Mesh.ARRAY_INDEX] = split[k]
			mesh_sectors[k].add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, piece)
			mesh_sectors[k].surface_set_material(mesh_sectors[k].get_surface_count() - 1, source.surface_get_material(surface))
	for k in HALL_SHELL_SECTORS:
		if mesh_sectors[k].get_surface_count() == 0: continue
		var piece := part.duplicate() as MeshInstance3D
		piece.mesh = mesh_sectors[k]
		piece.set_meta(SECTOR_MIDDLE, sums[k] / counts[k])
		built.append(piece)
	return built

## The shared Vital forest assets split each tree into a trunk (33..43)
## and crown (49..59). They must bend about the same root. The ruined
## forest uses three whole tree/crown figures; its ivy-covered walls stay rigid.
func _dress_trees() -> void:
	for id in range(33, 44):
		var trunk: ELModel = _scenery.get(id)
		if trunk == null: continue
		var box := ELTreeWind.local_bounds(trunk)
		var root := Vector3(box.get_center().x, box.position.y, box.get_center().z)
		_dress_tree(trunk, root)
		var crown: ELModel = _scenery.get(id + 16)
		if crown != null: _dress_tree(crown, crown.to_local(trunk.to_global(root)))
	for id: int in [214, 215, 216]:
		var tree: ELModel = _scenery.get(id)
		if tree == null: continue
		var box := ELTreeWind.local_bounds(tree)
		_dress_tree(tree, Vector3(box.get_center().x, box.position.y, box.get_center().z))

func _dress_tree(model: ELModel, root: Vector3) -> void:
	tree_wind.dress(model, false, root)
	for part: MeshInstance3D in model.parts.values():
		if ELTreeWind.moving(part.material_override) and ELTreeWind.base(part.material_override) is ShaderMaterial:
			_lit_materials.append(part.material_override)

static func reflected_water(model_name: String, texture_name: String, material: StandardMaterial3D) -> bool:
	# Exact imported assets, not a blanket rule for Magic or transparent
	# scenery. Custom explicitly emissive/additive replacements retain light.
	if material == null or material.emission_enabled or material.blend_mode != BaseMaterial3D.BLEND_MODE_MIX: return false
	var key := ELArchive.key(model_name)
	return REFLECTED_WATER.has(key) and REFLECTED_WATER[key] == ELArchive.key(texture_name)

static func reflected_scenery(model_name: String, texture_name: String, material: StandardMaterial3D) -> bool:
	if material == null or material.emission_enabled or material.blend_mode != BaseMaterial3D.BLEND_MODE_MIX: return false
	if reflected_water(model_name, texture_name, material): return true
	return ELArchive.key(model_name).begins_with("coob") and ELArchive.key(texture_name) in REFLECTED_CITY_ATLASES

func _village_windows(material: ShaderMaterial) -> void:
	if not _window_masks.has("village"): _window_masks.village = Night.village_mask()
	material.set_shader_parameter("window_mask", _window_masks.village)
	_window_materials.append(material)

func _windows(part: MeshInstance3D, atlas: String, material: ShaderMaterial) -> void:
	var runes := atlas == "redobjects00"
	var graves := atlas == "blackobject02"
	if (not runes and not graves and not WINDOWS.has(atlas)) or material.shader != LIT_SHADER or part.mesh == null: return
	if graves and not _window_masks.has(atlas):
		_window_masks[atlas] = Night.grave_mask(material.get_shader_parameter("albedo_texture"))
	if runes and not _window_masks.has(atlas):
		_window_masks[atlas] = Night.rune_mask()
	if not _window_masks.has(atlas):
		var mask := Image.create_empty(512, 512, false, Image.FORMAT_RG8)
		for pane: Array in WINDOWS[atlas]:
			var center := Vector2(pane[0], pane[1])
			var radius := Vector2(pane[2], pane[3])
			for y in range(pane[1] - pane[3], pane[1] + pane[3] + 1):
				for x in range(pane[0] - pane[2], pane[0] + pane[2] + 1):
					var distance := ((Vector2(x, y) - center) / radius).length()
					var strength := 1.0 - smoothstep(0.55, 1.15, distance)
					# The second channel marks windows with an iron grille.
					mask.set_pixel(x, y, Color(strength, strength if pane.size() > 4 else 0.0, 0))
		mask.generate_mipmaps()
		_window_masks[atlas] = ImageTexture.create_from_image(mask)
	if not _window_materials.has(material):
		material.set_shader_parameter("window_mask", _window_masks[atlas])
		if graves: material.set_shader_parameter("glyph_light", Vector3(0.15, 1.35, 1.05))
		elif runes: material.set_shader_parameter("glyph_light", Vector3(0.13, 0.88, 3.0))
		_window_materials.append(material)
	# Kinet gatehouses already have lanterns on both sides of each arch.
	# Reserve the remaining local lights for the houses around the square.
	if definition.get("CustomCity", false): return
	# Keep the emitting panes on every wall. Group nearby windows for the
	# more expensive light spill and parent each light to its visible mesh.
	var points: Array = WINDOWS.get(atlas, [])
	if runes: points = [[184, 406]]
	if graves: points = [[127, 269], [305, 165]]
	for pane: Array in points:
		for at in ELAdventureObjectLights._source_points(part, Vector2(pane[0], pane[1]) / 512.0):
			if _window_lamps.size() >= 24: return
			if atlas in ["bluesettlement", "destroyedtownblue"] and _window_lamps.any(func(l: OmniLight3D) -> bool: return l.get_parent() == part): return
			var nearby := false
			for lamp in _window_lamps:
				if lamp.get_parent() == part and (part.transform * lamp.position).distance_squared_to(at) < 6.25:
					nearby = true
					break
			if nearby: continue
			var lamp := OmniLight3D.new()
			lamp.light_color = Color("529aff") if runes else Color("ffae60")
			if graves: lamp.light_color = Color("63ead3")
			lamp.light_energy = 0.0
			lamp.omni_range = 2.4 if graves else 4.5
			lamp.omni_attenuation = 1.25
			lamp.visible = false
			lamp.position = part.transform.affine_inverse() * at
			part.add_child(lamp)
			_window_lamps.append(lamp)

func _sync_windows() -> void:
	if _window_materials.is_empty() and _fireflies == null and _window_lamps.is_empty(): return
	var gain := sky_phase_weights(float(environment_settings.get_meta(ELDayNight.LIGHT_PHASE, -1.0))).z
	gain = maxf(gain, float(definition.get("LampGain", 0.0)))
	if is_equal_approx(gain, _window_gain): return
	_window_gain = gain
	if scene_id == "Green.002" and _ground_fog != null:
		_ground_fog.material_override.set_shader_parameter("mist_glow", gain)
	if _fireflies != null:
		_fireflies.visible = gain > 0.001
		_fireflies.material_override.set_shader_parameter("night", gain)
	for material in _window_materials: material.set_shader_parameter("window_gain", gain)
	for lamp in _window_lamps:
		lamp.visible = gain > 0.001
		lamp.light_energy = gain * (0.45 if _spirits != null else 1.6)

func _add_model(profile: ELProfile, model_name: String, texture_name: String, backdrop := false) -> ELModel:
	var model := ELModel.new()
	add_child(model)
	if not model.build(profile, model_name, texture_name):
		errors.append(model.error)
		model.queue_free()
		return null
	# The old scenery uses large crossed cards with lighting painted into the
	# texture. Projecting their geometry casts solid wedges across the arena.
	# Keep dynamic shadows on combatants; scenery retains its original shading.
	for part: MeshInstance3D in model.parts.values():
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var standard := part.material_override as StandardMaterial3D
		if standard == null: continue
		if backdrop:
			if not _unlit.has(standard):
				var far := ShaderMaterial.new()
				far.shader = BACKDROP_SHADER
				far.set_shader_parameter("albedo_texture", standard.albedo_texture)
				if scene_id == "VitalsCity.001": _village_windows(far)
				_unlit[standard] = far
			part.material_override = _unlit[standard]
			continue
		if (model_name.begins_with("coob") or definition.get("CustomCity", false)) and standard.albedo_texture != null and standard.albedo_texture.has_meta(ELTexture.ONE_BIT_ALPHA):
			standard.alpha_scissor_threshold = MASKED_ALPHA_CUTOFF
		if not definition.get("CustomCity", false) and standard.has_meta(ELFigure.AUTHORED_FULLBRIGHT) and not reflected_scenery(model_name, texture_name, standard):
			# Unclassified Magic parts keep their authored light. Match the
			# one-sided scenery while preserving genuine emission and effects.
			standard.cull_mode = BaseMaterial3D.CULL_BACK
			if standard.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS:
				standard.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				standard.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
				standard.render_priority = -1
			continue
		if not _lit.has(standard):
			var lit := ShaderMaterial.new()
			# Soft-alpha sheets (Alpha32: the Mines' running water) blend.
			var soft: bool = not definition.get("CustomCity", false) and standard.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
			lit.shader = LIT_BLEND_SHADER if soft else LIT_SHADER
			if soft:
				lit.render_priority = -1
				if reflected_water(model_name, texture_name, standard): _streams.append(lit)
			lit.set_shader_parameter("albedo_texture", standard.albedo_texture)
			lit.set_shader_parameter("albedo_tint", standard.albedo_color)
			if not soft: lit.set_shader_parameter("alpha_cutoff", standard.alpha_scissor_threshold)
			_lit[standard] = lit
			_lit_materials.append(lit)
		part.material_override = _lit[standard]
		_windows(part, ELArchive.key(texture_name).get_file(), _lit[standard])
		part.set_meta("albedo", standard.albedo_texture)
	objects_loaded += 1
	return model
