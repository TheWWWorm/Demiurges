class_name ELAllodsBolt
extends RefCounted
## Evil Islands lightning: one main ribbon and its branches between two
## points, bent by the noise tables of gfx.res/lightning.dat (32 tables of 400
## values, 0-15 coarse and 16-31 fine) and capped with a ball of light. A
## positive `power` is a cast bolt, zero the standing wall of lightning, a
## negative one a stroke from the sky without a cap.

const TABLES := 32
const VALUES := 400
const BRANCHES: Array[float] = [0.2, 0.3, 0.5, 0.8, 0.9, 0.9]
## Half the ribbon's width in metres for one unit of its width: the game's
## 15 pixels at the distance its camera kept.
const WIDTH := 0.034

static var _tables: Array[PackedFloat32Array] = []

var a := Vector3.ZERO      # EI axes, EI metres
var b := Vector3.ZERO
var power := 5.0
var red := false           # the Curse's lightning
var steps := 32
## The game bends a steep bolt far less than a level one. This makes up for it.
var bend := 1.0
var rng := RandomNumberGenerator.new()
var _amp := 1.0
var _ribbons: Array[Dictionary] = []
var _tick := 0

## Whether the noise tables could be read (once a session).
static func load_tables(bytes: PackedByteArray) -> bool:
	if not _tables.is_empty(): return true
	if bytes.size() < TABLES * VALUES * 4: return false
	for i in TABLES: _tables.append(bytes.slice(i * VALUES * 4, (i + 1) * VALUES * 4).to_float32_array())
	return true

func _init(from: Vector3, to: Vector3, strength: float, branches: int, seed_value: int) -> void:
	a = from
	b = to
	power = strength
	rng.seed = seed_value
	_amp = 1.5 if power > 0.0 else (2.0 if power == 0.0 else 1.0)
	_ribbons.append(_ribbon(0.0, Vector3.ZERO, 4.0 if power == 0.0 else absf(power) * (1.5 if power < 0.0 else 1.0)))
	var length := (b - a).length()
	for i in mini(branches, BRANCHES.size()):
		if power == 0.0:
			var aside := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * 0.05 * length
			_ribbons.append(_ribbon(0.0, aside, 2.45 + rng.randf() * 2.8))
		else:
			_ribbons.append(_ribbon(BRANCHES[i], Vector3.ZERO, (0.7 + rng.randf() * 0.8) * absf(power) * 0.5))

func _ribbon(share: float, aside: Vector3, width: float) -> Dictionary:
	return {"share": share, "aside": aside, "width": width, "band": (rng.randi() & 3) * 0.25,
		"keys": [[_key(), _key(), _key()], [_key(), _key(), _key()]]}

func _key() -> Array:
	var turn := rng.randf() * TAU
	return [rng.randi() % 16, rng.randi() % 16, cos(turn) * _amp, sin(turn) * _amp]

func tick() -> void:
	_tick += 1
	if _tick % 4 != 0: return
	for ribbon: Dictionary in _ribbons:
		for keys: Array in ribbon.keys:
			keys.pop_front()
			keys.append(_key())

func _points(ribbon: Dictionary, frac: float) -> PackedVector3Array:
	var from: Vector3 = b.lerp(a, ribbon.share) if ribbon.share > 0.0 else a
	from += ribbon.aside
	var d: Vector3 = b + ribbon.aside - from
	var across := Vector3(d.y + 0.0666 * d.z, 0.013 * d.z - d.x, -0.0666 * d.x - 0.013 * d.y)
	across *= bend
	var other := d.cross(across).normalized() * across.length()
	var t := fmod(_tick + frac, 4.0) / 4.0
	var blend := [0.5 - t + t * t * 0.5, t + 0.5 - t * t, t * t * 0.5]
	# The game samples 48 points on a short bolt. Fewer ribbon steps still
	# read the same stretch of the tables.
	var stride := 48.0 / steps
	var offsets: Array[PackedFloat32Array] = []
	for axis in 2:
		var line := PackedFloat32Array()
		line.resize(steps + 1)
		var fine := _tables[16 + rng.randi() % 16]
		for i in steps + 1: line[i] = fine[int(i * stride)]
		for k in 3:
			var key: Array = ribbon.keys[axis][k]
			var first := _tables[key[0]]
			var second := _tables[key[1]]
			var kx: float = blend[k] * key[2]
			var ky: float = blend[k] * key[3]
			for i in steps + 1:
				var at := int(i * stride)
				line[i] += kx * first[at] + ky * second[at]
		offsets.append(line)
	var out := PackedVector3Array()
	out.resize(steps + 1)
	for i in steps + 1:
		out[i] = from + d * (float(i) / steps) + across * offsets[0][i] + other * offsets[1][i]
	return out

## Fills `mesh` for a camera: surface 0 the ribbons, surface 1 the caps.
func draw(mesh: ArrayMesh, camera: Camera3D, unit: float, frac: float, materials: Array) -> void:
	mesh.clear_surfaces()
	var eye := camera.global_position
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	var colours := PackedColorArray()
	var indices := PackedInt32Array()
	var clear := Color(1, 1, 1, 0)
	for ribbon: Dictionary in _ribbons:
		var points := _points(ribbon, frac)
		for i in points.size(): points[i] = ELFigure.vector(points[i]) * unit
		var last := points.size() - 1
		var length := points[0].distance_to(points[last]) / unit
		var repeat := length * 0.6 if power >= 0.0 else 0.0
		var band: float = ribbon.band if power >= 0.0 else 0.0
		var half: float = ribbon.width * WIDTH * unit
		var first := vertices.size()
		for i in last + 1:
			var along := points[mini(i + 1, last)] - points[maxi(i - 1, 0)]
			var side := along.cross(eye - points[i])
			side = side.normalized() * half if side.length_squared() > 1e-9 else Vector3.ZERO
			vertices.append(points[i] + side)
			vertices.append(points[i] - side)
			var u := float(i) / last * repeat if repeat > 0.0 else 0.875
			uvs.append(Vector2(u, band + 0.004))
			uvs.append(Vector2(u, band + 0.246))
			var tint := clear if i == 0 or i == last else Color.WHITE
			colours.append(tint)
			colours.append(tint)
			if i > 0:
				var k := first + i * 2
				indices.append_array([k - 2, k - 1, k, k, k - 1, k + 1])
	_surface(mesh, vertices, uvs, colours, indices, materials[0])
	if power < 0.0: return
	var size := (b - a).length() * 0.11
	if power > 0.0: size = clampf(size, 0.35, 0.55)
	size *= unit
	vertices = PackedVector3Array()
	uvs = PackedVector2Array()
	colours = PackedColorArray()
	indices = PackedInt32Array()
	# Eight layers add up. Added as displayed colours they fill sooner.
	var layer := 0.17 if RenderingServer.get_current_rendering_method() == "gl_compatibility" else 0.34
	for end: Vector3 in ([b, a] if power == 0.0 else [b]):
		var at := ELFigure.vector(end) * unit
		var towards := (eye - at).normalized()
		var phase := _tick + roundi(end.x * 15.0)
		for i in 8:
			var f := i * 0.125
			var centre := at + towards * f * size
			var half := sqrt(1.0 - f * f) * size * 1.1099162
			var right := camera.global_basis.x * half
			var up := camera.global_basis.y * half
			var frame := posmod(phase + i * 2, 15)
			var corner := Vector2((frame & 3) * 0.25 + 0.002, 0.75 - (frame >> 2) * 0.25 + 0.002)
			var k := vertices.size()
			vertices.append_array([centre - right + up, centre + right + up, centre - right - up, centre + right - up])
			uvs.append_array([corner, corner + Vector2(0.246, 0), corner + Vector2(0, 0.246), corner + Vector2(0.246, 0.246)])
			for n in 4: colours.append(Color(1, 1, 1, layer))
			indices.append_array([k, k + 1, k + 2, k + 2, k + 1, k + 3])
	_surface(mesh, vertices, uvs, colours, indices, materials[1])

static func _surface(mesh: ArrayMesh, vertices: PackedVector3Array, uvs: PackedVector2Array, colours: PackedColorArray, indices: PackedInt32Array, material: Material) -> void:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_INDEX] = indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(mesh.get_surface_count() - 1, material)
