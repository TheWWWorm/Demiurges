extends RefCounted
## Pixel coordinates refer to the installed combat sheets, before mipmapping.
## The village is painted into the upper strip of the 1024px sky atlas.
const VILLAGE := [
	Vector2(660, 27), Vector2(665, 27), Vector2(670, 27), Vector2(676, 27),
	Vector2(574, 36), Vector2(587, 36), Vector2(574, 23), Vector2(587, 23),
	Vector2(543, 20), Vector2(517, 20),
]

static func village_mask() -> Texture2D:
	var mask := Image.create_empty(1024, 1024, false, Image.FORMAT_R8)
	for at: Vector2 in VILLAGE:
		for y in range(int(at.y) - 5, int(at.y) + 6):
			for x in range(int(at.x) - 4, int(at.x) + 5):
				var d := ((Vector2(x, y) - at) / Vector2(1.0, 1.45)).length()
				var glow := 1.0 - smoothstep(0.5, 1.4, d) + 0.20 * (1.0 - smoothstep(0.0, 4.0, d))
				mask.set_pixel(x, y, Color(maxf(mask.get_pixel(x, y).r, glow), 0, 0))
	mask.generate_mipmaps()
	return ImageTexture.create_from_image(mask)

## Follow the incisions instead of lighting every crack in the sandstone.
const GLYPHS := [
	[175, 353, 184, 356, 189, 361], [175, 353, 173, 367, 182, 372, 174, 381, 170, 376, 173, 367],
	[189, 369, 195, 374], [198, 364, 202, 361],
	[164, 408, 171, 400, 180, 404, 190, 410, 195, 418, 185, 415, 177, 411, 168, 412, 164, 408],
	[196, 401, 204, 394, 207, 397, 201, 404],
	[162, 432, 176, 432, 193, 440, 181, 446, 186, 450],
	[169, 450, 174, 460, 181, 461], [197, 441, 201, 453, 191, 452],
]

static func rune_mask() -> Texture2D:
	var mask := Image.create_empty(512, 512, false, Image.FORMAT_R8)
	for stroke: Array in GLYPHS:
		for i in range(2, stroke.size(), 2):
			var a := Vector2(stroke[i-2], stroke[i-1])
			var b := Vector2(stroke[i], stroke[i+1])
			for y in range(int(minf(a.y, b.y)) - 5, int(maxf(a.y, b.y)) + 6):
				for x in range(int(minf(a.x, b.x)) - 5, int(maxf(a.x, b.x)) + 6):
					var p := Vector2(x, y)
					var d := p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))
					var glow := 1.0 - smoothstep(0.55, 1.9, d) + 0.22 * (1.0 - smoothstep(0.0, 5.0, d))
					mask.set_pixel(x, y, Color(maxf(mask.get_pixel(x, y).r, glow), 0, 0))
	mask.generate_mipmaps()
	return ImageTexture.create_from_image(mask)

## The tomb lids have dark engraved letters. The upright stones use pale
## lettering on both faces. Keep the borders, cracks and other UV islands dark.
static func grave_mask(texture: Texture2D) -> Texture2D:
	var mask := Image.create_empty(512, 512, false, Image.FORMAT_R8)
	var image := ELTexture.uncompressed(texture.get_image())
	if image != null and image.get_size() == mask.get_size():
		for region: Rect2i in [Rect2i(58, 233, 142, 12), Rect2i(58, 294, 142, 11),
				Rect2i(58, 247, 11, 45), Rect2i(190, 247, 10, 45), Rect2i(292, 149, 23, 39)]:
			var pale := region.position.x > 250
			for y in range(region.position.y, region.end.y):
				for x in range(region.position.x, region.end.x):
					var shade := image.get_pixel(x, y).get_luminance()
					# The painted lighting changes across each lid. Compare
					# each cut to nearby stone instead of a fixed black level.
					var surrounding := 0.0
					for dy in range(-2, 3):
						for dx in range(-2, 3):
							surrounding += image.get_pixel(x + dx, y + dy).get_luminance()
					var contrast := shade - surrounding / 25.0
					var ink := smoothstep(0.015, 0.075, contrast if pale else -contrast)
					mask.set_pixel(x, y, Color(ink, 0, 0))
	mask.generate_mipmaps()
	return ImageTexture.create_from_image(mask)

static func fireflies(arena: Node3D) -> MultiMeshInstance3D:
	var swarm := MultiMeshInstance3D.new()
	swarm.name = "Fireflies"
	swarm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = preload("res://src/render/arena_fireflies.gdshader")
	swarm.material_override = material
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 0.52
	var mesh := MultiMesh.new()
	mesh.transform_format = MultiMesh.TRANSFORM_3D
	mesh.use_custom_data = true
	mesh.mesh = quad
	var lakeside: bool = arena.scene_id == "Green.001"
	mesh.instance_count = 132 if lakeside else 96
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(arena.scene_id)
	for i in mesh.instance_count:
		var angle := TAU * float(i / 6) / 16.0 + rng.randf_range(-0.15, 0.15)
		var spot := Vector2.from_angle(angle) * rng.randf_range(11.5, 17.0)
		var y: float = arena.ground_height(spot.x, spot.y) + rng.randf_range(0.55, 2.4)
		if i >= 96:
			# The lake is painted on the far ring. Hover in little groups
			# between the banks, beyond the ordinary forest fireflies.
			var bearing := -2.18 + 0.18 * float((i - 96) / 9) + rng.randf_range(-0.09, 0.09)
			spot = Vector2.from_angle(bearing) * rng.randf_range(19.0, 25.0)
			y = arena.ground_height(spot.x, spot.y) + rng.randf_range(0.7, 1.9)
		mesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(spot.x, y, spot.y)))
		mesh.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), 0))
	swarm.multimesh = mesh
	swarm.extra_cull_margin = 1.2
	swarm.visible = false
	return swarm
