class_name ELShadowGrid
## Keeps the sun's raster shadows still. A shadow map is a grid of texels
## laid over the ground. The engine holds that grid in place while the camera
## moves, measured from the world's origin; but the day's sun turns a little
## every frame, and a hundred metres from the origin the smallest turn slides
## the grid by a texel or more: every shadow edge there jumped to another
## place each frame. Here the grid is held at a point near what the camera
## looks at instead: the light leans by a few hundredths of a degree, far
## less than anyone sees, so that this point keeps its place on the texels.
## Around it the grid then turns as slowly as the sun does.
##
## The parts of the view with a map of their own (splits) are sized so that
## the texels of each are twice as large as those of the part before it: held
## for the largest, the point is held for all of them.

## Spacing of the points the grid may be held at. Moving from one to the next
## shifts the texels once, while the view itself is moving.
const CELL := 16.0
## The most the light may lean, in radians.
const LEAN := 0.004
## The size of the sun's shadow map: the project's, unless `use_quality` chose more.
static var usual := int(ProjectSettings.get_setting_with_override("rendering/lights_and_shadows/directional_shadow/size"))
static var atlas := usual

## The filter and map size for this computer. `soft` is the player's wish for
## softer edges. A graphics card of its own has the memory and speed for maps
## with texels half as large; the filter then takes enough samples to leave no
## grain, which crawled over the shadows as the view moved.
static func use_quality(soft: bool) -> void:
	if RenderingServer.get_current_rendering_method() != "forward_plus": return
	# Web exports omit RenderingDevice. Resolve the enum only on Forward+.
	var discrete := ClassDB.class_get_integer_constant("RenderingDevice", "DEVICE_TYPE_DISCRETE_GPU")
	var strong := int(RenderingServer.get_video_adapter_type()) == discrete
	var quality := RenderingServer.SHADOW_QUALITY_SOFT_HIGH if strong else RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM
	if soft: quality = RenderingServer.SHADOW_QUALITY_SOFT_ULTRA if strong else RenderingServer.SHADOW_QUALITY_SOFT_HIGH
	RenderingServer.directional_soft_shadow_filter_set_quality(quality)
	RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM if strong else RenderingServer.SHADOW_QUALITY_SOFT_LOW)
	var size := usual * 2 if strong else usual
	if size == atlas: return
	atlas = size
	RenderingServer.directional_shadow_atlas_set_size(size, true)

## `turned` (a global basis for `light`) leaned so that the shadow grid keeps
## its place near what `camera` looks at. Sizes the light's splits first.
static func steady(light: DirectionalLight3D, turned: Basis, camera: Camera3D) -> Basis:
	if not light.shadow_enabled or not is_instance_valid(camera) or not camera.is_inside_tree(): return turned
	if camera.projection != Camera3D.PROJECTION_PERSPECTIVE: return turned
	var unit := fit(light, camera)
	var place := focus(camera)
	if unit <= 0.0 or place == Vector3.ZERO: return turned
	var result := turned.orthonormalized()
	for pass_index in 3:
		var across := result.x.dot(place)
		var up := result.y.dot(place)
		var wanted := Vector2(snappedf(across, unit) - across, snappedf(up, unit) - up)
		# The smallest turn that moves the place by `wanted` over the grid.
		var first := result.x.cross(place)
		var second := result.y.cross(place)
		var a := first.dot(first)
		var b := first.dot(second)
		var c := second.dot(second)
		var whole := a * c - b * b
		if whole < 0.000001 * a * c or whole <= 0.0: return turned
		var turn := first * ((c * wanted.x - b * wanted.y) / whole) + second * ((a * wanted.y - b * wanted.x) / whole)
		var angle := turn.length()
		if angle > LEAN: return turned
		if angle < 0.0000001: break
		result = (Basis(turn / angle, angle) * result).orthonormalized()
	return result

## The point of the ground plane the view centres on, to the nearest CELL.
static func focus(camera: Camera3D) -> Vector3:
	var from := camera.global_position
	var ahead := -camera.global_basis.z
	var far := clampf(from.y / -ahead.y, 0.0, 60.0) if ahead.y < -0.05 else 30.0
	return Vector3(snappedf(from.x + ahead.x * far, CELL), 0.0, snappedf(from.z + ahead.z * far, CELL))

static var _fitted := {}

## Sizes the splits (see above) and returns the snapping step of the largest,
## in metres: 0 when there is none to hold.
static func fit(light: DirectionalLight3D, camera: Camera3D) -> float:
	var size := Vector2(camera.get_viewport().get_texture().get_size())
	if size.x < 1.0 or size.y < 1.0: return 0.0
	var aspect := size.x / size.y
	var reach := minf(light.directional_shadow_max_distance, camera.far)
	var key := [light.get_instance_id(), aspect, camera.fov, camera.keep_aspect, camera.near, reach, light.light_angular_distance,
		light.directional_shadow_mode, light.directional_shadow_blend_splits, light.directional_shadow_pancake_size, atlas]
	if _fitted.get("key") == key: return _fitted.unit
	var half := tan(deg_to_rad(camera.fov) * 0.5)
	if camera.keep_aspect == Camera3D.KEEP_WIDTH: half /= aspect
	var corner := half * half * (1.0 + aspect * aspect)
	var count: int = {DirectionalLight3D.SHADOW_ORTHOGONAL: 1, DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS: 2}.get(light.directional_shadow_mode, 4)
	var side := atlas / (1.0 if count == 1 else 2.0)
	var ends: Array[float] = [camera.near]
	for i in count: ends.append(camera.near + (reach - camera.near) * pow(0.5, count - 1 - i))
	var step := func(index: int, end: float) -> float:
		var start := ends[maxi(index - 1, 0)] if light.directional_shadow_blend_splits else ends[index]
		var radius := sqrt(pow((end - start) * 0.5, 2.0) + corner * end * end) * side / (side - 2.0)
		if light.light_angular_distance > 0.0: radius += tan(deg_to_rad(light.light_angular_distance)) * (radius * 2.0 + light.directional_shadow_pancake_size)
		return radius * 4.0 / side
	# Each split's start depends on the ends before it, so settle in rounds.
	var unit := 0.0
	for round_index in 12:
		unit = step.call(count - 1, reach)
		for i in count - 1:
			var wanted := unit * pow(0.5, count - 1 - i)
			var low := ends[i]
			var high := reach
			for half_step in 40:
				var middle := (low + high) * 0.5
				if step.call(i, middle) < wanted: low = middle
				else: high = middle
			ends[i + 1] = high
	for i in count - 1: light.set("directional_shadow_split_%d" % (i + 1), (ends[i + 1] - camera.near) / (reach - camera.near))
	_fitted = {"key": key, "unit": unit}
	return unit

## How far shadows need to reach so that they cover the ground up to the top
## edge of a view looking down on it. In steps, so that a slow zoom does not
## lay the grid anew every frame.
static func reach_of(camera: Camera3D, least: float, most: float) -> float:
	var ahead := -camera.global_basis.z
	var down := -ahead.y - tan(deg_to_rad(camera.fov) * 0.5) * camera.global_basis.y.y
	if down <= 0.01: return most
	# The shadows fade out over the last fifth.
	var wanted := camera.global_position.y / down * 1.2
	return clampf(pow(1.2, ceilf(log(maxf(wanted, 1.0)) / log(1.2))), least, most)
