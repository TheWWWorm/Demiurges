extends SceneTree
## Second-game adventure map reports from 0.40.0:
## - #438: a hero's weapon glow went out while the hero gestured. The map's
##   figures now load each clip's own CreaturesPFX file as the original's
##   mobile figure does (Special<n>.pfx for an idle variant); the installed
##   fixtures are in map_actor_idle_check.gd. Here: the clip-to-file rule.
## - #444: rain rings on enhanced water stood at every lattice point, two to a
##   cell. The shader thins them to a share of a coarser lattice's cycles.
## - #445: a teleporter in a colourless zone turned black. Its disc glows
##   through split-out emission (ELAdventureObjectLights), which the grey and
##   fog look copies dropped; they keep it now, greyed with the rest.
##
##   godot --headless --path game --script ../tools/issues_438_444_445_check.gd
const EL2 := "C:/Program Files (x86)/Steam/steamapps/common/Etherlords II"
var fails := 0

func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: fails += 1

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	_glow_look()
	_rain_rings()
	_clip_files()
	print("ISSUES 438/444/445: %s" % ("ok" if fails == 0 else "%d failures" % fails))
	quit(0 if fails == 0 else 1)

func _glow_look() -> void:
	var scene := ELAdventureScene.new()
	var image := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.1, 0.8, 0.7))
	var glow := ImageTexture.create_from_image(image)
	var material := StandardMaterial3D.new()
	material.albedo_texture = ImageTexture.create_from_image(image)
	material.emission_enabled = true
	material.emission = Color(1.0, 0.5, 0.0)
	material.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	material.emission_texture = glow
	var grey := scene._look_material(material, 1.0, true) as StandardMaterial3D
	check(grey != null and grey.emission_enabled and grey.emission_texture != null, "#445: a colourless object keeps its glow")
	if grey != null and grey.emission_texture != null:
		var texel := grey.emission_texture.get_image().get_pixel(0, 0)
		check(is_equal_approx(texel.r, texel.g) and is_equal_approx(texel.g, texel.b) and texel.r > 0.4, "#445: the glow turns grey, not black (%s)" % texel)
		check(is_equal_approx(grey.emission.r, grey.emission.b) and grey.emission.r > 0.4 and grey.emission_operator == BaseMaterial3D.EMISSION_OP_MULTIPLY, "#445: its tint is grey too")
	var fogged := scene._look_material(material, 0.5, false) as StandardMaterial3D
	check(fogged != null and fogged.emission_enabled and fogged.emission_texture == glow and is_equal_approx(fogged.emission.r, 0.5), "#445: a remembered object keeps its glow, dimmed with it")
	scene.free()

func _rain_rings() -> void:
	var code := FileAccess.get_file_as_string("res://src/render/adventure_terrain.gdshader")
	var share := code.find("const float RING_SHARE")
	check(share >= 0 and code.contains("if (hash.z >= RING_SHARE) continue;"), "#444: only some lattice points ring in a cycle")
	if share >= 0:
		var value := float(code.substr(share).get_slice("=", 1).get_slice(";", 0))
		check(value > 0.0 and value <= 0.25, "#444: rings are sparse (share %.2f)" % value)

func _clip_files() -> void:
	var profile := ELProfile.new()
	if not profile.mount("el2", EL2):
		print("SKIP: EL2 installed assets unavailable: " + profile.error)
		return
	check(ELFirstMapPresentation.actor_clip_file(profile, "he204", "cidle").to_lower() == "creaturespfx/he204/idle.pfx", "#438: the idle clip loads Idle.pfx")
	check(ELFirstMapPresentation.actor_clip_file(profile, "he204", "cspecial2").to_lower() == "creaturespfx/he204/special2.pfx", "#438: an idle variant loads its Special<n>.pfx")
	check(ELFirstMapPresentation.actor_clip_file(profile, "he204", "cwalk").to_lower() == "creaturespfx/he204/walk.pfx", "#438: walking loads Walk.pfx")
	check(ELFirstMapPresentation.actor_clip_file(profile, "he204", "udeath").is_empty() and ELFirstMapPresentation.actor_clip_file(profile, "he204", "cspecial9").is_empty(),
		"#438: a clip the map names no file for, or one without a file, has none")
