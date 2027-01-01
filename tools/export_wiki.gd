extends SceneTree
## Exports the encyclopedia of the installed games for the hosted wiki
## (tools/build_wiki.py packages it). The pages are built by the engine's own
## ELWikiCatalog from both games at once, exactly as the in-game wiki builds
## them: one page per card, both editions merged.
##
##   godot --path game --script /abs/tools/export_wiki.gd -- --wiki-language=ru ##     --wiki-el1="/path/to/Etherlords" --wiki-el2="/path/to/Etherlords II" ##     --wiki-output=/path/to/repo/wiki/catalog [--wiki-images=/path/to/repo/wiki/catalog/images]
##
## Without --wiki-el1/--wiki-el2 the Steam copies are used.
## --wiki-el1-texts=<text.res> and --wiki-el1-regs=<regs.res> (and the same for
## el2) replace a game's text and table archives, for example with those of
## another language edition, without changing the installation.
## --wiki-pages-from=<export.json> builds only the pages of another export, so
## language editions match. --wiki-images renders the creatures (needs
## rendering, so omit --headless) and saves the card icons of each game into
## <images>/<game>/; pictures already there are kept unless --wiki-images-all.
## It also renders the story heroes that guide pages list (`heroes:` front
## matter, ELWikiData) as <images>/<game>/hero-<row>.webp, and the map objects
## of their `!objects` lines (ELWikiPreview.stage_object) as
## <images>/<game>/object-<table>-<row>.webp (512 px). Without
## --wiki-output only the pictures are made and no export is written;
## --wiki-signs-only saves just the ability symbols (sign-<flag>.png),
## --wiki-heroes-only skips the cards, --wiki-objects-only the cards and heroes.

const MODEL_SIZE := 768
const OBJECT_SIZE := 512
## Card icons (`Icon/<code>` entries, 50 px cells), castle spell pictures
## (`GlobalSpell/<code>`, 70 x 50) and hero portraits (`Portrait/<index>`,
## 100 x 70) are shown enlarged.
const ICON_SIZE := Vector2i(150, 150)
const GLOBAL_SPELL_SIZE := Vector2i(210, 150)
const PORTRAIT_SIZE := Vector2i(200, 140)
const STAGE_SIZE := Vector2i(1536, 1536)
## How much farther than a tight fit of the model's meshes the camera stands.
const EXPORT_ROOM := 1.5

func _initialize() -> void:
	_run.call_deferred()

func _arg(name: String, fallback := "") -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--%s=" % name): return arg.get_slice("=", 1).strip_edges().trim_prefix("\"").trim_suffix("\"")
	return fallback

func _flag(name: String) -> bool:
	return ("--" + name) in OS.get_cmdline_user_args()

func _fail(message: String) -> void:
	printerr("export_wiki: ", message)
	quit(1)

## The game `edition` from its folder, with replaced archives; null on failure.
func _mount(edition: String, folder: String) -> ELProfile:
	var profile := ELProfile.new()
	if not profile.mount(edition, folder):
		_fail("%s: %s" % [edition, profile.error])
		return null
	var texts := _arg("wiki-%s-texts" % edition)
	if not texts.is_empty():
		var archive := ELArchive.open(texts)
		if not archive.error.is_empty():
			_fail(texts + ": " + archive.error)
			return null
		profile.texts.clear()
		for entry: String in archive.entries: profile.texts.merge(ELText.parse(archive.read(entry)), true)
	var regs := _arg("wiki-%s-regs" % edition)
	if not regs.is_empty():
		var tables := ELArchive.open(regs)
		if not tables.error.is_empty():
			_fail(regs + ": " + tables.error)
			return null
		profile.archives["regs"] = tables
		profile.tables.clear()
	return profile

func _run() -> void:
	var language := _arg("wiki-language", "en")
	var output := _arg("wiki-output")
	if output.is_empty() and _arg("wiki-images").is_empty():
		_fail("needs --wiki-output and/or --wiki-images (and --wiki-el1/--wiki-el2 without Steam copies)")
		return
	var folders := ELContentLibrary.steam_folders()
	var profiles := {}
	for edition: String in ELWikiCatalog.EDITIONS:
		var folder := _arg("wiki-" + edition, str(folders.get(edition, "")))
		if folder.is_empty(): continue
		var profile := _mount(edition, folder)
		if profile == null: return
		profiles[edition] = profile
	if profiles.is_empty():
		_fail("no game found; pass --wiki-el1 and --wiki-el2")
		return
	# --wiki-pages-from=<another export>: build exactly that export's pages.
	var only := {}
	var reference := _arg("wiki-pages-from")
	if not reference.is_empty():
		var other: Variant = JSON.parse_string(FileAccess.get_file_as_string(reference))
		if not other is Dictionary:
			_fail("cannot read " + reference)
			return
		for page: Dictionary in other.pages: only[page.key] = true
	var catalog := ELWikiCatalog.build(profiles, language, only)
	if not output.is_empty():
		var data := {"games": profiles.keys(), "language": language, "pages": catalog.pages}
		DirAccess.make_dir_recursive_absolute(output)
		var path := output.path_join("%s.json" % language)
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string(JSON.stringify(data, "", true) + "
")
		file.close()
		print("export_wiki: %d pages from %s -> %s" % [catalog.pages.size(), ", ".join(profiles.keys()), path])
	var images := _arg("wiki-images")
	if not images.is_empty():
		for edition: String in profiles: await _images(profiles[edition], catalog, images.path_join(edition))
	quit(0)

func _images(profile: ELProfile, catalog: ELWikiCatalog, folder: String) -> void:
	if DisplayServer.get_name() == "headless":
		printerr("export_wiki: images need rendering; run without --headless")
		return
	DirAccess.make_dir_recursive_absolute(folder)
	var redo := _flag("wiki-images-all")
	# The ability symbols, three times their 16 pixels.
	for entry: Array in ELEncyclopaedia.ABILITY_ICONS:
		var sign_path := folder.path_join("sign-%s.png" % str(entry[0]).to_lower())
		var symbol := ELEncyclopaedia.ability_symbol(profile, entry[0])
		if symbol == null or (not redo and FileAccess.file_exists(sign_path)): continue
		var sheet := symbol.atlas.get_image()
		if sheet.is_compressed(): sheet.decompress()
		sheet.convert(Image.FORMAT_RGBA8)
		var cell := sheet.get_region(Rect2i(symbol.region))
		cell.resize(48, 48, Image.INTERPOLATE_LANCZOS)
		cell.save_png(sign_path)
	if _flag("wiki-signs-only"): return
	var icons := 0
	var models := 0
	# --wiki-heroes-only renders just the story heroes.
	var guides_only := _flag("wiki-heroes-only") or _flag("wiki-objects-only")
	for page: Dictionary in [] if guides_only else catalog.pages:
		var code := str(page.get("card", ""))
		if code.is_empty() or not profile.id in page.get("games", []): continue
		var icon_path := folder.path_join("icon-%s.png" % code)
		if redo or not FileAccess.file_exists(icon_path):
			var icon := profile.card_icon(code)
			var picture := icon.get_image() if icon != null else null
			if picture != null and not picture.is_empty():
				picture.save_png(icon_path)
				icons += 1
		var model_path := folder.path_join("%s.webp" % code)
		if page.get("kind") != "creature" or not profile.id in page.get("models", []): continue
		if not redo and _image_at_size(model_path, MODEL_SIZE): continue
		if await _render(ELWikiPreview.stage(profile, code, STAGE_SIZE), model_path): models += 1
		else: printerr("export_wiki: no model for ", code)
	# The story heroes of the guide pages.
	var heroes := 0
	var seen := {}
	for row: Dictionary in [] if _flag("wiki-objects-only") else ELWikiData.PAGES.get("en", []):
		for hero: Array in row.get("heroes", []):
			if hero[0] != profile.id or seen.has(hero[1]): continue
			seen[hero[1]] = true
			var hero_path := folder.path_join("hero-%s.webp" % _slug(hero[1]))
			if not redo and _image_at_size(hero_path, MODEL_SIZE): continue
			# Heroes carry faint glows; a firmer threshold frames the figure itself.
			if await _render(ELWikiPreview.stage_hero(profile, hero[1], STAGE_SIZE), hero_path, 0.12): heroes += 1
			else: printerr("export_wiki: no hero ", hero[1])
	# The map objects of the guides' `!objects` lines, seen from above as on the map.
	var objects := 0
	for row: Dictionary in ELWikiData.PAGES.get("en", []):
		for object: Array in row.get("objects", []):
			if object[0] != profile.id or seen.has("object:" + object[1]): continue
			seen["object:" + object[1]] = true
			var object_path := folder.path_join("object-%s.webp" % _slug(object[1]))
			if ELWikiPreview.is_flat(object[1]):
				# A card icon or a portrait: the picture itself, enlarged.
				var side: Vector2i = {"Icon": ICON_SIZE, "GlobalSpell": GLOBAL_SPELL_SIZE}.get(object[1].get_slice("/", 0), PORTRAIT_SIZE)
				if not redo and FileAccess.file_exists(object_path) and Image.load_from_file(object_path).get_size() == side: continue
				var texture := ELWikiPreview.flat_picture(profile, object[1])
				if texture == null:
					printerr("export_wiki: no picture ", object[1])
					continue
				var picture := texture.get_image()
				picture.resize(side.x, side.y, Image.INTERPOLATE_LANCZOS)
				if picture.save_webp(object_path) == OK: objects += 1
				continue
			if not redo and _image_at_size(object_path, OBJECT_SIZE): continue
			if await _render(ELWikiPreview.stage_object(profile, object[1], STAGE_SIZE), object_path, 0.05, OBJECT_SIZE, ELWikiPreview.object_pitch(object[1])): objects += 1
			else: printerr("export_wiki: no map object ", object[1])
	print("export_wiki: %d icons, %d creature, %d hero and %d map object pictures -> %s" % [icons, models, heroes, objects, folder])

## The file-name form of a table row ("NewBuildings/CommonLab@0" ->
## "newbuildings-commonlab-0"), as tools/build_wiki.py names the pictures.
func _slug(value: String) -> String:
	return RegEx.create_from_string("[^a-z0-9]+").sub(value.to_lower(), "-", true).trim_prefix("-").trim_suffix("-")

## Renders a staged figure into `path` (`size` px WebP); false without a stage.
func _render(view: SubViewport, path: String, threshold := 0.025, size := MODEL_SIZE, pitch := ELWikiPreview.PITCH) -> bool:
	if view == null: return false
	root.add_child(view)
	# Let the idle clip and its particles run for a moment.
	for i in 12: await process_frame
	# Framed by the model's own outline with room for its particles (flames,
	# glows); the crop then squares the picture around what was drawn.
	ELWikiPreview.frame(view, ELWikiPreview.YAW, pitch, ELWikiPreview.closest_zoom(view) * EXPORT_ROOM)
	for i in 3: await process_frame
	var shot := _cropped(view.get_texture().get_image(), size, threshold)
	var saved := shot.save_webp(path, true, 0.9)
	view.queue_free()
	return saved == OK

func _image_at_size(path: String, side: int) -> bool:
	if not FileAccess.file_exists(path): return false
	var image := Image.load_from_file(path)
	return image != null and image.get_size() == Vector2i(side, side)

## The square around the drawn creature (pixels unlike the background), with a
## margin, scaled to `size`.
func _cropped(image: Image, size: int, threshold := 0.025) -> Image:
	image.convert(Image.FORMAT_RGB8)
	var background := image.get_pixel(0, 0)
	var low := Vector2i(image.get_width(), image.get_height())
	var high := Vector2i(-1, -1)
	for y in range(0, image.get_height(), 2):
		for x in range(0, image.get_width(), 2):
			var c := image.get_pixel(x, y)
			if absf(c.r - background.r) + absf(c.g - background.g) + absf(c.b - background.b) < threshold: continue
			low = Vector2i(mini(low.x, x), mini(low.y, y))
			high = Vector2i(maxi(high.x, x), maxi(high.y, y))
	if high.x < 0:
		image.resize(size, size, Image.INTERPOLATE_LANCZOS)
		return image
	var side := int(maxf(high.x - low.x, high.y - low.y) * 1.16) + 4
	var centre := (low + high) / 2
	var square := Image.create(side, side, false, Image.FORMAT_RGB8)
	square.fill(background)
	square.blit_rect(image, Rect2i(centre - Vector2i(side, side) / 2, Vector2i(side, side)), Vector2i.ZERO)
	square.resize(size, size, Image.INTERPOLATE_LANCZOS)
	return square
