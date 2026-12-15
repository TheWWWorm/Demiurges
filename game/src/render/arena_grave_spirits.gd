extends Node3D
## Ambient Kinet apparitions. No duel actors, battle events or gameplay rolls.
var _rng := RandomNumberGenerator.new()
var _graves: Array[OmniLight3D] = []
var _pool: Array[ELModel] = []
var _materials := {}
var _wall: ELModel
var _wall_skins: Array[Texture2D] = []
var _active: ELModel
var _source: OmniLight3D
var _wait := 0.0
var _elapsed := 0.0
var _duration := 0.0
var _bend := 0.0
var _reach := 0.0

func build(profile: ELProfile, graves: Array[OmniLight3D]) -> void:
	_rng.randomize()
	_graves.assign(graves)
	_wait = _rng.randf_range(3.0, 9.0)
	for code: String in ["WRSP", "SHSP", "CLSP", "WZSP", "WLAR", "WLBZ", "WLWD", "WLFC"]:
		var row: Dictionary = profile.table("CombatCreatures").get(code, {})
		if row.is_empty(): continue
		# The four Kinet walls share a rig. Give that silhouette one
		# place in the draw, then pick its skin for this appearance.
		if row.get("Race") == "Wall":
			var texture := profile.texture("Creatures/" + row.Texture)
			if texture == null: continue
			_wall_skins.append(texture)
			if _wall != null: continue
		var spirit := ELModel.new()
		add_child(spirit)
		spirit.visible = false
		spirit.idle_specials = false
		if not spirit.build(profile, row.Model, "Creatures/" + row.Texture):
			spirit.free()
			continue
		if row.get("Race") == "Wall": _wall = spirit
		spirit.set_process(false)
		spirit.scale = Vector3.ONE * 0.78
		spirit.speed = 0.55
		var skins := {}
		for part: MeshInstance3D in spirit.parts.values():
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var mat := part.material_override as StandardMaterial3D
			if mat == null or mat.albedo_texture == null: continue
			if not skins.has(mat):
				var ghost := ShaderMaterial.new()
				ghost.shader = preload("res://src/render/arena_spirit.gdshader")
				ghost.set_shader_parameter("skin", mat.albedo_texture)
				skins[mat] = ghost
			part.material_override = skins[mat]
		_materials[spirit] = skins.values()
		_pool.append(spirit)

func _rest() -> void:
	_active.hide()
	_active.set_process(false)
	_active = null
	_wait = _rng.randf_range(12.0, 32.0)

func step(delta: float, night: float) -> void:
	if _pool.is_empty(): return
	if night <= 0.001:
		if _active != null: _rest()
		return
	if _active == null:
		_wait -= delta * night
		if _wait > 0.0: return
		_source = _graves[_rng.randi_range(0, _graves.size() - 1)]
		if not _source.is_visible_in_tree():
			_wait = 1.0
			return
		_active = _pool[_rng.randi_range(0, _pool.size() - 1)]
		if _active == _wall:
			var skin := _wall_skins[_rng.randi_range(0, _wall_skins.size() - 1)]
			for mat: ShaderMaterial in _materials[_wall]: mat.set_shader_parameter("skin", skin)
		_active.play("cwalk" if _active.has_clip("cwalk") else "cidle")
		_active.show()
		_elapsed = 0.0
		_duration = _rng.randf_range(7.0, 11.0)
		_reach = _rng.randf_range(1.6, 3.2)
		_bend = _rng.randf_range(0.8, 1.8) * (-1.0 if _rng.randf() < 0.5 else 1.0)
	_elapsed += delta
	if _elapsed >= _duration or not _source.is_visible_in_tree():
		_rest()
		return
	# Rise through the stone, drift along a curved path and dissolve.
	var t := _elapsed / _duration
	var rise := smoothstep(0.0, 0.24, t)
	var u := clampf((t - 0.14) / 0.86, 0.0, 1.0)
	var origin := to_local(_source.global_position)
	var inward := Vector3(-origin.x, 0, -origin.z).normalized()
	var across := inward.cross(Vector3.UP)
	var at := origin + inward * (_reach * u) + across * (_bend * sin(PI * u))
	var floor_y: float = get_parent().ground_height(at.x, at.z)
	at.y = lerpf(origin.y - 1.8, maxf(floor_y + 0.5, origin.y + 0.22 - u * 0.45), rise)
	at.y += 0.15 * sin(_elapsed * 2.0) + 0.45 * smoothstep(0.75, 1.0, t)
	_active.position = at
	var direction := inward * _reach + across * (_bend * PI * cos(PI * u))
	_active.rotation.y = atan2(direction.x, direction.z)
	var opacity := 0.62 * night * rise * (1.0 - smoothstep(0.68, 1.0, t))
	for mat: ShaderMaterial in _materials[_active]:
		mat.set_shader_parameter("opacity", opacity)
