extends SceneTree
## Every Evil Islands prop that a campaign map or a prefab uses must be closed:
## from no side may a player look at the missing back of its faces.
##
##   godot --headless --path game --script ../tools/allods_props_check.gd [-- --part=0/4]
##
## Needs a saved Etherlords II path and the Evil Islands files.
const MOST := 0.2
const MAPS := "res://campaigns/allods/maps/"

func _initialize() -> void:
	var part := PackedStringArray(["0", "1"])
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--part="): part = arg.trim_prefix("--part=").split("/")
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json"))
	var host := ELProfile.new()
	host.mount("el2", str(saved.get("el2", "")) if saved is Dictionary else "")
	var profile := ELAllodsCampaignProfile.of(host)
	if profile == null or not profile.packs.has("EI"):
		printerr("Etherlords II and Evil Islands are required.")
		return quit(1)
	var text := FileAccess.get_file_as_string("res://campaigns/allods/kit.json")
	for file: String in DirAccess.get_files_at(MAPS): text += FileAccess.get_file_as_string(MAPS + file)
	var failed := 0
	var checked := 0
	var at := -1
	for name: String in ELAllodsCampaignScenery.PROPS:
		var prop: Array = ELAllodsCampaignScenery.PROPS[name]
		# Light and cloth made here show from both sides.
		if prop[5].has("form") or prop[1] in [ELAllodsCampaignScenery.PORTAL, ELAllodsCampaignScenery.WOVEN] or prop[5].get("plant", false): continue
		if not text.contains("\"" + ELAllodsCampaignScenery.PREFIX + name + "\""): continue
		at += 1
		if at % int(part[1]) != int(part[0]): continue
		var made: Dictionary = ELAllodsCampaignScenery._resources(profile.packs.EI.figures, name)
		if made.is_empty(): continue
		checked += 1
		var open := _open(made.figures.body.arrays)
		if open[0] >= MOST:
			failed += 1
			print("FAIL %s: %.0f%% of what is seen from %s has no back" % [name, open[0] * 100.0, open[1]])
	print("%d props checked, %d failed" % [checked, failed])
	quit(1 if failed > 0 or checked == 0 else 0)

## The greatest share of missing faces that an eye around the prop sees.
static func _open(arrays: Array) -> Array:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var shape := mesh.generate_triangle_mesh()
	if shape == null: return [0.0, ""]
	# A face with a twin that looks the other way shows from both sides.
	var known := {}
	for i in range(0, indices.size(), 3): known[_key(points[indices[i]], points[indices[i + 1]], points[indices[i + 2]])] = true
	var worst := 0.0
	var from := ""
	for turn in 12:
		for pitch: float in [0.5, 0.92, 1.3]:
			var yaw := turn * TAU / 12
			var eye := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * 30.0
			var seen := 0.0
			var backs := 0.0
			for i in range(0, indices.size(), 3):
				var a := points[indices[i]]
				var b := points[indices[i + 1]]
				var c := points[indices[i + 2]]
				var middle := (a + b + c) / 3.0
				if middle.y < 0.0: continue
				var across := (c - a).cross(b - a)
				var size := absf(across.dot((eye - middle).normalized()))
				if size < 0.01: continue
				var hit := shape.intersect_segment(eye, middle + (middle - eye).normalized() * 0.05)
				if hit.is_empty() or (hit.position as Vector3).distance_to(middle) > 0.06: continue
				seen += size
				if across.dot(eye - middle) >= 0.0 or known.has(_key(a, c, b)): continue
				var ahead := (middle - eye).normalized()
				if shape.intersect_segment(hit.position + ahead * 0.002, hit.position + ahead * 0.1).is_empty() and shape.intersect_segment(hit.position - ahead * 0.002, hit.position - ahead * 0.1).is_empty(): backs += size
			if seen > 0.3 and backs / seen > worst:
				worst = backs / seen
				from = "%d deg, pitch %.2f" % [turn * 30, pitch]
	return [worst, from]

static func _key(a: Vector3, b: Vector3, c: Vector3) -> String:
	if b < a and b < c: return "%.3v %.3v %.3v" % [b, c, a]
	if c < a and c < b: return "%.3v %.3v %.3v" % [c, a, b]
	return "%.3v %.3v %.3v" % [a, b, c]
