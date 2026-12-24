class_name ELIconUpscale
extends RefCounted
## Sharper icons, interface art, and opaque 3D color textures, prepared locally.
##
## The original games' icons (spells, heroes' portraits, skills, global
## spells, artefacts, states, buildings) and interface art (screens, panels,
## frames, buttons, the battle and map panels) are drawn at a few hundred
## pixels a sheet. Each sheet can be enlarged four times by a small
## super-resolution network (Real-ESRGAN realesr-general-x4v3, its weights
## in native/models/, run by ELNativeAssets.upscale), reduced (Lanczos) to
## the factor the screen needs (its size against the 1440 x 900 layout,
## rounded up, at most 3) and kept in the user folder as lossless WebP
## (user://upscaled/<edition>/), with a manifest of the sheets done. Nothing
## upscaled is ever shipped.
##
## The work is an explicit step, never done during play: the "Preparing
## sharper art" screen (ELSharperArtScreen) runs Preparation, which the
## player starts from a prompt (first start, a switch turned on, the cache
## missing or stale for the screen) or from Options; it shows its progress,
## can be cancelled (what is done is kept) and resumed.
##
## During play only finished pictures are used, when a sheet's texture is
## first made (ELProfile, on the loading screens' worker threads where they
## prefetch): the texture gets the sharp picture with a size override of
## the original size, so every region, margin, slice and layout in original
## pixels keeps working and the art is drawn at the same size on screen,
## only with more pixels. A sheet without a finished picture stays original
## until the next preparation. Code that reads a sheet's pixels uses
## image_of(), which gives the original image. At 1440 x 900 or smaller
## nothing changes on screen.
##
## Opaque 3D textures always use 2x. On Windows preparation tries Vulkan
## first and retries on the CPU if the backend is unavailable or fails.
## Without the native library (the browser) nothing is offered.
##
## Each edition's content (ELProfile.icon_upscale) has its own.

## Bump when the network, its weights or the way pictures are made change:
## kept pictures are then prepared again.
const VERSION := 2
const MODEL := "res://native/models/realesr-general-x4v3.bin"
const FOLDER := "user://upscaled"
## The meta of an upscaled texture that holds its original image.
const ORIGINAL := &"el_original_image"
const KIND_NONE := 0
const KIND_ICON := 1
const KIND_INTERFACE := 2
const KIND_TEXTURE := 3
const SETTINGS := ["sharper_icons", "sharper_interface", "sharper_textures"]
## Color textures in the original texture archive. Keep cutouts and data maps
## out of preparation, and check decoded alpha before running the network.
const TEXTURE_FOLDERS := ["creatures/", "heroes/", "combatscenes/"]
## Sheets of icons (archive entries under these folders, or these files).
const ICON_FOLDERS := ["interface/spells/", "interface/heroes/", "interface/skills/", "interface/globalspells/",
	"interface/artifacts/", "interface/affects/", "interface/buildings/"]
const ICON_FILES := ["interface/combatsymbols.mmp", "interface/hero_states.mmp", "interface/symbols.mmp", "interface/world_symbols_map.mmp"]
## The first game's MessageBox and tooltips repeat this part of their atlas.
const TOOLTIP_FILL := Rect2i(150, 50, 50, 50)
## Never upscaled: digits and tiny glyphs, plain fills, light maps and the
## selection rings drawn in the 3D scenes.
const SKIPPED := ["interface/combat_text", "interface/big_states", "interface/lightmap", "interface/solid_", "interface/test",
	"interface/selection"]
## The layout every factor is measured against (project viewport size).
const LAYOUT := Vector2(1440, 900)
## The largest factor kept: three times is as sharp as a 4K screen shows the
## layout (2.4 times), and a fourth costs nearly twice the memory for what
## only a 5K screen would show.
const MAX_FACTOR := 3
## Seconds a megapixel of sheets takes on one thread, for the estimate
## before anything was measured (a desktop processor with AVX2; ARM
## handhelds about twice as long), and the time to write a sheet.
const SECONDS_PER_MEGAPIXEL := 110.0
const SECONDS_PER_MEGAPIXEL_ARM := 240.0
const SECONDS_PER_SHEET := 0.15
## Bytes a kept picture takes per pixel (lossless WebP of the games' art).
const BYTES_PER_PIXEL := 1.0

static var native := ClassDB.class_exists(&"ELNativeAssets") and ClassDB.class_has_method(&"ELNativeAssets", &"upscale")
## The settings (ELSettings.values) the switches are read from.
static var preferences: Dictionary = {}
static var _all: Array[WeakRef] = []
static var _weights := PackedByteArray()
static var _weights_read := false
## Set by checks: the factor used instead of the screen's and the window's.
static var forced_factor := 0
## Set by checks: where pictures are kept instead of FOLDER.
static var forced_folder := ""
## Worker tasks started by preparations, ever (checks: none during play),
## and sharp pictures loaded for textures with their total time.
static var tasks_started := 0
static var loads := 0
static var load_usec := 0
## Existing 3D texture resources changed in place. The ray tracer keeps a
## separate copy of their pixels and needs to refresh it.
static var texture_revision := 0

var edition := ""
## The kept pictures: the manifest of the screen's factor.
var manifest := {}
## Textures made from sheets, grouped by archive entry (including aliases).
var _known := {}
## Where the edition's textures come from: [archive, entries] and their
## files' sizes and dates (a manifest made from other files is stale).
var _archive: ELArchive
var _identity := ""
## The content the art tables are read from, and how its sheets are cut into
## pieces (parts_of()).
var _profile: WeakRef
var _parts := {}
var _parts_read := false

func _init(edition_id: String) -> void:
	edition = edition_id
	_all.append(weakref(self))

## Whether this build can sharpen anything: the native library, the weights,
## and not the browser.
static func available() -> bool:
	return native and not OS.has_feature("web") and OS.get_processor_count() >= 2

## Whether the device has the cores to prepare it in a few minutes (the
## switches' default; fewer cores leave them for the player to turn on).
static func recommended() -> bool:
	return available() and OS.get_processor_count() >= 4

## Uses `values` (ELSettings.values) for the switches.
static func use(values: Dictionary) -> void:
	preferences = values

static func enabled(kind: int) -> bool:
	if not available() or kind == KIND_NONE: return false
	if kind == KIND_ICON: return bool(preferences.get("sharper_icons", recommended()))
	if kind == KIND_TEXTURE: return bool(preferences.get("sharper_textures", false))
	return bool(preferences.get("sharper_interface", recommended()))

## Which kind an archive entry (lower case, as ELArchive.key gives it) is.
static func kind_of(entry: String) -> int:
	if not entry.ends_with(".mmp"): return KIND_NONE
	if not entry.begins_with("interface/"):
		for folder: String in TEXTURE_FOLDERS:
			if not entry.begins_with(folder): continue
			if entry.contains("/alpha") or entry.contains("/lightmap") or entry.contains("/noise/"): return KIND_NONE
			var stem := entry.get_file().get_basename()
			for suffix: String in ["_mask", "_normal", "_specular", "_roughness", "_metallic", "_height", "_ao", "_n", "_s"]:
				if stem.ends_with(suffix): return KIND_NONE
			return KIND_TEXTURE
		return KIND_NONE
	for prefix: String in SKIPPED:
		if entry.begins_with(prefix): return KIND_NONE
	if entry in ICON_FILES: return KIND_ICON
	for folder: String in ICON_FOLDERS:
		if entry.begins_with(folder): return KIND_ICON
	return KIND_INTERFACE

## How many times its original size a picture needs at `size` (window or
## screen pixels): 1 at the layout's own size or smaller, at most MAX_FACTOR.
static func factor_for(size: Vector2) -> int:
	if forced_factor > 0: return forced_factor
	if size.x <= 0.0 or size.y <= 0.0: return 1
	var scale := minf(size.x / LAYOUT.x, size.y / LAYOUT.y)
	return clampi(ceili(scale - 0.05), 1, MAX_FACTOR)

## The factor of the window now: at 1 the originals are drawn.
static func window_factor() -> int:
	if DisplayServer.get_name() == "headless": return factor_for(Vector2.ZERO)
	return factor_for(Vector2(DisplayServer.window_get_size()))

## The factor pictures are prepared at: the screen's, the largest the
## window can get.
static func target_factor() -> int:
	if DisplayServer.get_name() == "headless": return factor_for(Vector2.ZERO)
	return factor_for(Vector2(DisplayServer.screen_get_size(DisplayServer.window_get_current_screen())))

static func cache_factor(all_art := false) -> int:
	return maxi(2, target_factor()) if all_art or enabled(KIND_TEXTURE) else target_factor()

static func sheet_factor(entry: String, factor: int) -> int:
	return 2 if kind_of(entry) == KIND_TEXTURE else factor

## The image a texture was made from: the original even when the texture
## draws a sharp picture. For code that reads a sheet's pixels.
static func image_of(texture: Texture2D) -> Image:
	if texture == null: return null
	if texture.has_meta(ORIGINAL): return texture.get_meta(ORIGINAL)
	return texture.get_image()

## The network's weights (read once).
static func weights() -> PackedByteArray:
	if not _weights_read:
		_weights_read = true
		if FileAccess.file_exists(MODEL): _weights = FileAccess.get_file_as_bytes(MODEL)
	return _weights

## Threads a preparation runs the network on: all cores but one (it is the
## task in front of the player), at least one.
static func threads() -> int:
	return clampi(OS.get_processor_count() - 1, 1, 64)

static func root_folder() -> String:
	return forced_folder if not forced_folder.is_empty() else FOLDER

func folder() -> String:
	return root_folder().path_join(edition)

func manifest_path(factor: int) -> String:
	return folder().path_join("manifest.x%d.json" % factor)

## Reads the manifest of the target factor (after the content is mounted).
func mount(profile: ELProfile) -> void:
	_archive = profile.archives.get("textures")
	_profile = weakref(profile)
	_parts.clear()
	_parts_read = false
	var parts := PackedStringArray()
	for path: String in profile.mounted_layers.get("textures", []):
		var file := profile.file(path)
		parts.append("%s:%d:%d" % [path, FileAccess.get_size(file) if not file.is_empty() else 0, FileAccess.get_modified_time(file) if not file.is_empty() else 0])
	_identity = "|".join(parts)
	manifest = read_manifest(cache_factor())

func read_manifest(factor: int) -> Dictionary:
	var empty := {"version": VERSION, "factor": factor, "identity": _identity, "sheets": {}}
	if factor < 2 or not FileAccess.file_exists(manifest_path(factor)): return empty
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(manifest_path(factor)))
	if not parsed is Dictionary or int(parsed.get("version", 0)) != VERSION or int(parsed.get("factor", 0)) != factor or not parsed.get("sheets") is Dictionary:
		return empty
	return parsed

func write_manifest() -> bool:
	if DirAccess.make_dir_recursive_absolute(folder()) != OK: return false
	return ELSafeFile.write_text(manifest_path(int(manifest.factor)), JSON.stringify(manifest))

## Check the WebP envelope without decoding all the cached art.
static func _kept_picture(path: String) -> bool:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null: return false
	var header := file.get_buffer(16)
	return header.size() == 16 and header.slice(0, 4).get_string_from_ascii() == "RIFF" \
		and header.decode_u32(4) + 8 == file.get_length() and header.slice(8).get_string_from_ascii() == "WEBPVP8L"

static func _kept_sheet(record: Variant, path: String) -> bool:
	if not record is Array or record.size() != 2 or not record[1] is String: return false
	var name: String = record[1]
	return name.is_empty() or (name == name.get_file() and _kept_picture(path.path_join(name)))

## The sheets of the edition the switches ask for: archive entries, sorted
## (icons first).
func eligible(all_art := false) -> Array[String]:
	var result: Array[String] = []
	if _archive == null: return result
	var names: Array = _archive.entries.keys()
	names.sort()
	for kind: int in [KIND_ICON, KIND_INTERFACE, KIND_TEXTURE]:
		if not all_art and not enabled(kind): continue
		if kind != KIND_TEXTURE and target_factor() < 2: continue
		for entry: String in names:
			if kind_of(entry) == kind: result.append(entry)
	return result

## How far the kept pictures are: {done, total, stale (the game's files
## changed since), factor, bytes (on disk, every factor)}.
func status() -> Dictionary:
	return count_status(status_job())

## What status() needs, read here (on the main thread, quickly): the sheets
## wanted and the manifest's record of each. count_status() then checks the
## kept pictures, which opens every one of them (more than a second with a
## few thousand) and can run in a thread.
func status_job() -> Dictionary:
	var factor := cache_factor()
	var current := manifest if int(manifest.get("factor", 0)) == factor else read_manifest(factor)
	var sheets: Dictionary = current.get("sheets", {})
	var wanted := eligible()
	var records := []
	records.resize(wanted.size())
	for i in wanted.size(): records[i] = sheets.get(wanted[i])
	return {"factor": factor, "folder": folder(), "records": records.duplicate(true),
		"stale": String(current.get("identity", "")) != _identity and not sheets.is_empty()}

static func count_status(job: Dictionary) -> Dictionary:
	var done := 0
	for record: Variant in job.records:
		if _kept_sheet(record, job.folder): done += 1
	return {"done": done, "total": job.records.size(), "stale": job.stale, "factor": job.factor, "bytes": disk_bytes(job.folder)}

## Whether the kept pictures cover every sheet the switches ask for.
func complete() -> bool:
	var state := status()
	return int(state.factor) < 2 or (int(state.done) >= int(state.total) and not state.stale)

static func disk_bytes(path: String) -> int:
	var total := 0
	if not DirAccess.dir_exists_absolute(path): return 0
	for file: String in DirAccess.get_files_at(path): total += FileAccess.get_size(path.path_join(file))
	return total

## Removes every kept picture and manifest of the edition.
func clear() -> void:
	var path := folder()
	if DirAccess.dir_exists_absolute(path):
		for file: String in DirAccess.get_files_at(path): DirAccess.remove_absolute(path.path_join(file))
	manifest = read_manifest(cache_factor())
	restore_all()

## Removes kept files the current manifest does not name (other factors,
## replaced sheets): after a finished preparation.
func prune() -> void:
	var keep := {manifest_path(int(manifest.factor)).get_file(): true}
	for entry: String in manifest.sheets: keep[String(manifest.sheets[entry][1])] = true
	var path := folder()
	if not DirAccess.dir_exists_absolute(path): return
	for file: String in DirAccess.get_files_at(path):
		if not keep.has(file): DirAccess.remove_absolute(path.path_join(file))

## Where a sheet's sharp picture is, for a texture about to be made, or ""
## (the kind switched off, a small window, no finished picture). Main thread.
func sharp_path(entry: String) -> String:
	var kind := kind_of(entry)
	if not enabled(kind) or (kind != KIND_TEXTURE and window_factor() < 2): return ""
	var found: Variant = manifest.get("sheets", {}).get(entry)
	if not found is Array or found.size() < 2 or String(found[1]).is_empty(): return ""
	return folder().path_join(String(found[1]))

## The digest a sheet's picture is kept under (its stored bytes).
static func digest(bytes: PackedByteArray) -> String:
	var hashing := HashingContext.new()
	hashing.start(HashingContext.HASH_MD5)
	hashing.update(var_to_bytes([VERSION, bytes.size()]))
	hashing.update(bytes)
	return hashing.finish().hex_encode().substr(0, 16)

## Reads a kept picture for a sheet: its stored bytes must match the
## digest it was kept under and its size the original's times `factor`.
## `image` and `parts` (parts_of()) say which edges and outlines to mend.
## Null otherwise. Touches nothing shared: worker threads may call it.
static func load_sharp(path: String, bytes: PackedByteArray, original: Vector2i, image: Image = null, parts := {}) -> Image:
	if path.is_empty() or not FileAccess.file_exists(path): return null
	var name := path.get_file()
	var words := name.split(".")
	if words.size() < 4 or words[words.size() - 3] != digest(bytes): return null
	var started := Time.get_ticks_usec()
	var picture := Image.load_from_file(path)
	if picture == null or picture.get_width() % original.x != 0 or picture.get_width() / original.x < 2 or picture.get_size() != original * (picture.get_width() / original.x): return null
	picture.convert(Image.FORMAT_RGBA8)
	if image != null and not parts.is_empty(): mend(image, picture, parts)
	picture.generate_mipmaps()
	loads += 1
	load_usec += Time.get_ticks_usec() - started
	return picture

## Frames, buttons and backgrounds are cut into pieces that meet on screen, on
## one sheet or several. The network knows nothing of the pieces: whatever lies
## beside one on its sheet runs into the edge, and the outline of a cutout
## keeps the steps of the original's pixels. This mends the pieces' edges and
## outlines. `parts` is a sheet's entry of find_parts(). Worker threads may
## call it.
static func mend(original: Image, sharp: Image, parts: Dictionary) -> void:
	var source := ELTexture.readable(original)
	if source == null: return
	source.clear_mipmaps()
	source.convert(Image.FORMAT_RGBA8)
	join_edges(source, sharp, parts.get("joins", []))
	keep_plain(source, sharp, parts.get("plain", []))
	if source.detect_alpha() == Image.ALPHA_BIT: smooth_outlines(source, sharp, parts.get("cutouts", []))

## How far the colours of an edge are brought back to the original's, by the
## original's pixels from it.
const JOIN_BAND := [1.0, 0.9, 0.5, 0.2]
## Differences up to this are the original's compression, not a fault: only
## their average along the edge counts.
const JOIN_NOISE := 10.0

## Each join: [the piece's Rect2i, its Side, from, to] in original pixels.
## The detail of the sharp picture stays. Its outer pixel, which the
## neighbour on the sheet has run into, takes the detail of the next one, and
## the colours are shifted until they average the original's as they do further
## inside the piece.
static func join_edges(source: Image, sharp: Image, joins: Array) -> void:
	var factor := sharp.get_width() / source.get_width()
	var whole := Rect2i(Vector2i.ZERO, source.get_size())
	for join: Array in joins:
		var piece: Rect2i = join[0]
		if not whole.encloses(piece): continue
		var side: int = join[1]
		var upright := side == SIDE_LEFT or side == SIDE_RIGHT
		var far := side == SIDE_RIGHT or side == SIDE_BOTTOM
		var across := piece.size.x if upright else piece.size.y
		var from: int = join[2]
		var length := int(join[3]) - from
		if across < 2 or length < 1: continue
		var depth := mini(JOIN_BAND.size(), across)
		# A strip along the edge, `line` original pixels away from it.
		var strip := func(line: int, lines: int) -> Rect2i:
			var start := across - line - lines if far else line
			return Rect2i(piece.position + (Vector2i(start, from) if upright else Vector2i(from, start)), Vector2i(lines, length) if upright else Vector2i(length, lines))
		var next: Rect2i = strip.call(1, 1)
		var detail := sharp.get_region(Rect2i(next.position * factor, next.size * factor))
		detail.resize(1 if upright else length * factor, length * factor if upright else 1, Image.INTERPOLATE_LANCZOS)
		detail.resize(next.size.x * factor, next.size.y * factor, Image.INTERPOLATE_NEAREST)
		sharp.blit_rect(detail, Rect2i(Vector2i.ZERO, detail.get_size()), (strip.call(0, 1) as Rect2i).position * factor)
		# Two more lines tell how the network draws this piece anyway.
		var wide := depth + 2 if across >= depth + 2 else depth
		var place: Rect2i = strip.call(0, wide)
		var wanted := source.get_region(place).get_data()
		var small := sharp.get_region(Rect2i(place.position * factor, place.size * factor))
		small.resize(place.size.x, place.size.y, Image.INTERPOLATE_LANCZOS)
		var shift := small.get_data()
		var stride := (wide if upright else 1) * 4
		var usual := PackedInt32Array()
		usual.resize(length * 3)
		for line in range(wide - 1, -1, -1):
			var row := wide - 1 - line if far else line
			var first := (row if upright else row * length) * 4
			if line < depth:
				_shift_line(wanted, shift, first, stride, length, JOIN_BAND[line], usual)
				continue
			for along in length:
				var at := first + along * stride
				for c in 3:
					if wanted[at + 3] > 0: usual[along * 3 + c] += (wanted[at + c] - shift[at + c]) / 2
				shift[at + 3] = 0
		var colours := Image.create_from_data(place.size.x, place.size.y, false, Image.FORMAT_RGBA8, shift)
		colours.resize(place.size.x * factor, place.size.y * factor, Image.INTERPOLATE_BILINEAR)
		sharp.blend_rect(colours, Rect2i(Vector2i.ZERO, colours.get_size()), place.position * factor)

## Turns one line of `shift` (the sharp picture at the original's size) into
## the colour and opacity that, laid over it, give the original's average.
static func _shift_line(wanted: PackedByteArray, shift: PackedByteArray, first: int, stride: int, length: int, share: float, usual: PackedInt32Array) -> void:
	var off := PackedInt32Array()
	off.resize(length * 3)
	# Sums of the differences so far, for averages over the neighbours.
	var red := PackedInt32Array()
	red.resize(length + 1)
	var green := red.duplicate()
	var blue := red.duplicate()
	for along in length:
		var at := first + along * stride
		if wanted[at + 3] > 0:
			for c in 3:
				var change := wanted[at + c] - shift[at + c]
				var common := usual[along * 3 + c]
				off[along * 3 + c] = change - clampi(common, mini(change, 0), maxi(change, 0))
		red[along + 1] = red[along] + off[along * 3]
		green[along + 1] = green[along] + off[along * 3 + 1]
		blue[along + 1] = blue[along] + off[along * 3 + 2]
	for along in length:
		var at := first + along * stride
		if wanted[at + 3] == 0:
			shift[at + 3] = 0
			continue
		var low := maxi(0, along - 3)
		var high := mini(length, along + 4)
		var count := float(high - low)
		var r := shift[at]
		var g := shift[at + 1]
		var b := shift[at + 2]
		var change_r := _step(off[along * 3], (red[high] - red[low]) / count) * share
		var change_g := _step(off[along * 3 + 1], (green[high] - green[low]) / count) * share
		var change_b := _step(off[along * 3 + 2], (blue[high] - blue[low]) / count) * share
		if absf(change_r) + absf(change_g) + absf(change_b) < 3.0:
			shift[at + 3] = 0
			continue
		# As little paint as can carry the change, so the detail shows through.
		var opacity := clampf(maxf(maxf(_share(change_r, r), _share(change_g, g)), _share(change_b, b)), 0.1, 1.0)
		shift[at] = clampi(roundi(r + change_r / opacity), 0, 255)
		shift[at + 1] = clampi(roundi(g + change_g / opacity), 0, 255)
		shift[at + 2] = clampi(roundi(b + change_b / opacity), 0, 255)
		shift[at + 3] = roundi(opacity * 255.0)

static func _step(off: int, mean: float) -> float:
	var rest := off - mean
	return mean + signf(rest) * maxf(0.0, absf(rest) - JOIN_NOISE)

static func _share(change: float, value: int) -> float:
	return change / maxf(1.0, 255.0 - value) if change > 0.0 else -change / maxf(1.0, value)

## Narrow strips a control repeats side by side: too small for the network,
## which draws an edge around each. They are the original's, only smoother.
static func keep_plain(source: Image, sharp: Image, pieces: Array) -> void:
	var factor := sharp.get_width() / source.get_width()
	for piece: Rect2i in pieces:
		if not Rect2i(Vector2i.ZERO, source.get_size()).encloses(piece): continue
		var strip := source.get_region(piece)
		strip.resize(piece.size.x * factor, piece.size.y * factor, Image.INTERPOLATE_BILINEAR)
		sharp.blit_rect(strip, Rect2i(Vector2i.ZERO, strip.get_size()), piece.position * factor)

## Rounds the steps off the outline of pieces cut out with on-or-off alpha.
static func smooth_outlines(source: Image, sharp: Image, pieces: Array) -> void:
	var factor := sharp.get_width() / source.get_width()
	var width := sharp.get_width()
	var pixels := PackedByteArray()
	for piece: Rect2i in pieces:
		if not Rect2i(Vector2i.ZERO, source.get_size()).encloses(piece): continue
		var shape := source.get_region(piece)
		if shape.detect_alpha() == Image.ALPHA_NONE or shape.is_invisible(): continue
		# The alpha as a grey picture. Growing it twice and shrinking it back
		# blurs it a little, with the piece's own edges as they are.
		var data := shape.get_data()
		for at in range(0, data.size(), 4):
			var solid := data[at + 3]
			data[at] = solid
			data[at + 1] = solid
			data[at + 2] = solid
			data[at + 3] = 255
		var grey := Image.create_from_data(piece.size.x, piece.size.y, false, Image.FORMAT_RGBA8, data)
		grey.convert(Image.FORMAT_L8)
		for step in 4:
			grey.resize(piece.size.x * 2, piece.size.y * 2, Image.INTERPOLATE_BILINEAR)
			grey.resize(piece.size.x, piece.size.y, Image.INTERPOLATE_BILINEAR)
		var coarse := grey.get_data()
		grey.resize(piece.size.x * factor, piece.size.y * factor, Image.INTERPOLATE_BILINEAR)
		var soft := grey.get_data()
		if pixels.is_empty(): pixels = sharp.get_data()
		var across := piece.size.x * factor
		for cell in coarse.size():
			# Well inside or outside the shape there is nothing to do.
			var rough := coarse[cell]
			if rough < 6 or rough > 249: continue
			var left := cell % piece.size.x * factor
			var top := cell / piece.size.x * factor
			for y in range(top, top + factor):
				var to := ((piece.position.y * factor + y) * width + piece.position.x * factor + left) * 4 + 3
				for x in factor:
					var value := soft[y * across + left + x]
					# About one pixel of the sharp picture from clear to solid.
					pixels[to + x * 4] = 0 if value < 86 else 255 if value > 169 else (value - 85) * 3
	if not pixels.is_empty(): sharp.set_data(width, sharp.get_height(), false, Image.FORMAT_RGBA8, pixels)

## How a sheet is cut into pieces (find_parts()). Main thread.
func parts_of(entry: String) -> Dictionary:
	if not entry.begins_with("interface/"): return {}
	if not _parts_read:
		_parts_read = true
		var profile: ELProfile = _profile.get_ref() if _profile != null else null
		if profile != null: _parts = find_parts(profile.table("InterfaceTextures"), profile.table("CutParts"))
	return _parts.get(entry, {})

## Reads the tables only: {archive entry: {joins: the edges that meet another
## piece of the same screen or control (join_edges), plain: the strips of the
## drop-down lists, cutouts: every other piece}}.
static func find_parts(textures: Dictionary, cut_parts: Dictionary) -> Dictionary:
	var entries := {}
	for row: Dictionary in textures.values():
		entries[str(row.get("Name", ""))] = ELArchive.key("Interface/" + str(row.get("Path", "")) + ".mmp")
	var result := {}
	var known := {}
	# Where pieces start, by control and by their left (then top) edge.
	var pieces: Array[Dictionary] = []
	var starts := {}
	for row: Dictionary in cut_parts.values():
		var entry: String = entries.get(str(row.get("Txt", "")), "")
		if entry.is_empty() or not row.has("ScrL"): continue
		var piece := {"entry": entry, "control": str(row.get("Ctrl", "")), "source": Rect2i(int(row.TxtL), int(row.TxtT), int(row.TxtW), int(row.TxtH)),
			"place": Rect2i(int(row.ScrL), int(row.ScrT), int(row.TxtW), int(row.TxtH))}
		if not piece.source.has_area(): continue
		var kind := "plain" if String(piece.control).ends_with("TexturesCtrl") else "cutouts"
		if not known.has([entry, piece.source]):
			known[[entry, piece.source]] = true
			result.get_or_add(entry, {}).get_or_add(kind, []).append(piece.source)
		if kind == "plain": continue
		pieces.append(piece)
		for axis in 2: starts.get_or_add([piece.control, axis, piece.place.position[axis]], []).append(piece)
	var found := {}
	for piece: Dictionary in pieces:
		for axis in 2:
			for next: Dictionary in starts.get([piece.control, axis, piece.place.end[axis]], []):
				var from := maxi(piece.place.position[1 - axis], next.place.position[1 - axis])
				var to := mini(piece.place.end[1 - axis], next.place.end[1 - axis])
				if from >= to: continue
				for end: Array in [[piece, SIDE_RIGHT if axis == 0 else SIDE_BOTTOM], [next, SIDE_LEFT if axis == 0 else SIDE_TOP]]:
					var origin: int = end[0].place.position[1 - axis]
					var join := [end[0].source, end[1], from - origin, to - origin]
					found.get_or_add(end[0].entry, {})[join] = true
	for entry: String in found: result[entry].joins = _merged(found[entry].keys())
	return result

## Spans of one edge that touch or overlap, as one: a pixel is joined once.
static func _merged(joins: Array) -> Array:
	var edges := {}
	for join: Array in joins: edges.get_or_add([join[0], join[1]], []).append([join[2], join[3]])
	var result := []
	for edge: Array in edges:
		var spans: Array = edges[edge]
		spans.sort()
		var last: Array = spans[0]
		for span: Array in spans.slice(1):
			if span[0] <= last[1]: last[1] = maxi(last[1], span[1])
			else:
				result.append([edge[0], edge[1], last[0], last[1]])
				last = span
		result.append([edge[0], edge[1], last[0], last[1]])
	return result

## A texture just made from an archive entry (ELProfile._texture_store),
## with its sharp picture when one was loaded (`sharp`, else null).
func adopt(entry: String, texture: ImageTexture, image: Image, sharp: Image) -> void:
	var kind := kind_of(entry)
	if kind == KIND_NONE or texture == null or image == null: return
	if not _known.has(entry):
		_known[entry] = {"textures": [], "image": image}
	_known[entry].textures.append(weakref(texture))
	if sharp != null: _show(entry, sharp)

func _show(entry: String, sharp: Image) -> void:
	var known: Dictionary = _known[entry]
	var image: Image = known.image
	if edition == "el1" and entry == "interface/black/tooltip.mmp":
		_restore_tooltip_fill(image, sharp)
	for ref: WeakRef in known.textures:
		var texture: ImageTexture = ref.get_ref()
		if texture == null or texture.has_meta(ORIGINAL): continue
		# Preserve logical atlas coordinates even for replacement artwork.
		var logical_size := Vector2i(texture.get_size())
		texture.set_image(sharp)
		texture.set_size_override(logical_size)
		texture.set_meta(ORIGINAL, image)
	known.sharp = sharp

## Sharpening the atlas introduces dark bands at the edges of its fill tile.
## Keep the original fill pixels so the repeated copies still meet cleanly.
static func _restore_tooltip_fill(original: Image, sharp: Image) -> void:
	if not Rect2i(Vector2i.ZERO, original.get_size()).encloses(TOOLTIP_FILL): return
	var source := ELTexture.readable(original)
	if source == null: return
	var factor := sharp.get_width() / original.get_width()
	var fill := source.get_region(TOOLTIP_FILL)
	fill.resize(TOOLTIP_FILL.size.x * factor, TOOLTIP_FILL.size.y * factor, Image.INTERPOLATE_BILINEAR)
	sharp.clear_mipmaps()
	sharp.blit_rect(fill, Rect2i(Vector2i.ZERO, fill.get_size()), TOOLTIP_FILL.position * factor)
	sharp.generate_mipmaps()

## The sharp picture a texture shows, or null (checks).
func shown(entry: String) -> Image:
	return _known.get(entry, {}).get(&"sharp")

## Gives every texture made so far its original image back.
func restore_all() -> void:
	for entry: String in _known: _restore(entry)

func _restore(entry: String) -> void:
	var known: Dictionary = _known[entry]
	if not known.has(&"sharp"): return
	for ref: WeakRef in known.textures:
		var texture: ImageTexture = ref.get_ref()
		if texture == null or not texture.has_meta(ORIGINAL): continue
		var logical_size := Vector2i(texture.get_size())
		texture.set_image(known.image)
		texture.set_size_override(logical_size)
		texture.remove_meta(ORIGINAL)
	known.erase(&"sharp")
	if kind_of(entry) == KIND_TEXTURE: texture_revision += 1

## Brings textures made so far in line with the switches and the kept
## pictures: after a preparation or a switch was changed, while a screen
## of the player's choosing is in front (reads pictures on this thread).
func apply_all() -> void:
	var factor := cache_factor()
	if int(manifest.get("factor", 0)) != factor: manifest = read_manifest(factor)
	for entry: String in _known:
		var known: Dictionary = _known[entry]
		known.textures = known.textures.filter(func(ref: WeakRef): return ref.get_ref() != null)
		if known.textures.is_empty(): continue
		var path := sharp_path(entry)
		if path.is_empty():
			_restore(entry)
			continue
		if known.has(&"sharp"): continue
		var bytes := _archive.read(entry) if _archive != null else PackedByteArray()
		var sharp := load_sharp(path, bytes, Vector2i(known.image.get_size()), known.image, parts_of(entry))
		if sharp != null:
			_show(entry, sharp)
			if kind_of(entry) == KIND_TEXTURE: texture_revision += 1

## Every live edition's upscaler.
static func all() -> Array[ELIconUpscale]:
	var result: Array[ELIconUpscale] = []
	for ref: WeakRef in _all.duplicate():
		var upscaler: ELIconUpscale = ref.get_ref()
		if upscaler == null: _all.erase(ref)
		else: result.append(upscaler)
	return result

## The work a preparation of `upscalers` would do: {sheets (left to
## work out), pixels, seconds (estimate), bytes (estimated disk use of the
## finished set)}.
static func estimate(upscalers: Array, all_art := false) -> Dictionary:
	var sheets := 0
	var pixels := 0
	var output_pixels := 0
	for upscaler: ELIconUpscale in upscalers:
		var factor := cache_factor(all_art)
		var current := upscaler.manifest if int(upscaler.manifest.get("factor", 0)) == factor else upscaler.read_manifest(factor)
		var kept: Dictionary = current.sheets if String(current.get("identity", "")) == upscaler._identity else {}
		for entry: String in upscaler.eligible(all_art):
			var location := upscaler._archive.locate(entry)
			# From the stored size (16- or 32-bit pixels, mipmaps), or a 256 x
			# 256 sheet when it is not known.
			var size := 65536
			if location.size() == 3 and int(location[2]) > 76: size = maxi(1, (int(location[2]) - 76) / 3)
			var scale := sheet_factor(entry, target_factor())
			output_pixels += size * scale * scale
			if upscaler._kept_sheet(kept.get(entry), upscaler.folder()): continue
			sheets += 1
			pixels += size
	var per_megapixel := SECONDS_PER_MEGAPIXEL_ARM if OS.has_feature("arm64") or OS.has_feature("arm32") else SECONDS_PER_MEGAPIXEL
	return {"sheets": sheets, "pixels": pixels, "seconds": pixels / 1000000.0 * per_megapixel / threads() + sheets * SECONDS_PER_SHEET,
		"bytes": int(output_pixels * BYTES_PER_PIXEL)}

## A worker thread's part of a preparation: a sheet's picture at `factor`,
## kept as lossless WebP under the digest of its stored bytes, or read back
## when a picture with that digest is already kept. Fills job.file (the
## kept file's name) and job.stats.
static func prepare_sheet(job: Dictionary) -> void:
	var flags: Array = job.flags
	if flags[0]: return
	var stats: Dictionary = job.stats
	var bytes: PackedByteArray = job.bytes if job.has("bytes") else ELMetalMasks.read_location(job.location)
	if bytes.is_empty(): return
	var key := digest(bytes)
	var factor := clampi(int(job.factor), 2, 4)
	var name := "%s.%s.x%d.webp" % [String(job.entry).get_basename().validate_filename(), key, factor]
	var path := String(job.folder).path_join(name)
	job.digest = key
	if _kept_picture(path):
		job.file = name
		stats.cached = true
		return
	var image: Image = job.image if job.has("image") else ELTexture.decode(bytes)
	# Not a picture the game draws (a sheet of another format), or larger
	# than the network takes: kept as it is, and counted as done.
	if image == null or image.get_width() > 4096 or image.get_height() > 4096 or image.get_width() * image.get_height() > 4194304:
		job.file = ""
		return
	image = image.duplicate()
	if image.is_compressed() and image.decompress() != OK: return
	image.clear_mipmaps()
	image.convert(Image.FORMAT_RGBA8)
	if kind_of(job.entry) == KIND_TEXTURE and (bytes.decode_u32(32) == 1 or image.detect_alpha() != Image.ALPHA_NONE):
		job.file = ""
		return
	if flags[0] or not native: return
	var model: PackedByteArray = job.weights
	if model.is_empty(): return
	var started := Time.get_ticks_usec()
	var pixels := image.get_data()
	var expected := image.get_width() * image.get_height() * 64
	var out := PackedByteArray()
	if job.get("gpu", false):
		out = ClassDB.class_call_static(&"ELNativeAssets", &"upscale_gpu", model, pixels, image.get_width(), image.get_height())
		stats.gpu = out.size() == expected
	if out.size() != expected:
		if flags[0]: return
		out = ClassDB.class_call_static(&"ELNativeAssets", &"upscale", model, pixels, image.get_width(), image.get_height(), int(job.threads))
	stats.compute_usec = Time.get_ticks_usec() - started
	stats.pixels = image.get_width() * image.get_height()
	if out.size() != expected: return
	var picture := Image.create_from_data(image.get_width() * 4, image.get_height() * 4, false, Image.FORMAT_RGBA8, out)
	if factor < 4: picture.resize(image.get_width() * factor, image.get_height() * factor, Image.INTERPOLATE_LANCZOS)
	DirAccess.make_dir_recursive_absolute(job.folder)
	# Written aside first: a run that ends half way keeps no broken picture,
	# and two games running at once never write the same file.
	var part := "%s.%08x.part" % [path, randi()]
	if picture.save_webp(part, false) != OK or not _kept_picture(part):
		DirAccess.remove_absolute(part)
		return
	if DirAccess.rename_absolute(part, path) != OK:
		DirAccess.remove_absolute(part)
		if not _kept_picture(path): return
	job.file = name


## One preparation run over some editions' upscalers: start(), then poll()
## once a frame until it returns true. cancel() stops it after the sheets
## being worked out (what is done is kept; a later run resumes).
class Preparation:
	extends RefCounted
	## Sheets worked out at once, each on its share of all cores but one: a
	## small sheet keeps few threads busy, and one job's picture is written
	## while the other's is worked out.
	const JOBS := 2
	## Manifests are written after this many finished sheets (and at the end).
	const SAVE_EVERY := 16

	var upscalers: Array = []
	## Every sheet the switches ask for: [upscaler, entry]; the next to start.
	var _plan: Array = []
	var _next := 0
	var _running := {}
	var _flags := [false]
	var _unsaved := 0
	var total := 0
	var done := 0
	## Sheets kept already when the run began (not counted in its speed).
	var skipped := 0
	var computed := 0
	var unchanged := 0
	var failed := 0
	var save_failed := false
	var gpu_sheets := 0
	var use_gpu := OS.has_feature("windows") and ClassDB.class_has_method(&"ELNativeAssets", &"upscale_gpu")
	var started_usec := 0
	var finished := false
	var cancelled := false
	## Set by checks: at most this many sheets of each edition (0: all).
	var limit := 0
	## Pixels worked out and the time since the first was started, for the
	## remaining time.
	var _pixels_done := 0
	var _pixels_left := 0
	var _work_usec := 0

	func _init(of: Array) -> void:
		upscalers = of

	func start() -> void:
		started_usec = Time.get_ticks_usec()
		for upscaler: ELIconUpscale in upscalers:
			var factor := ELIconUpscale.cache_factor()
			if factor < 2: continue
			# A new factor, or the game's files changed: a fresh manifest, and
			# sheets whose stored bytes did not change keep their pictures.
			if int(upscaler.manifest.get("factor", 0)) != factor or String(upscaler.manifest.get("identity", "")) != upscaler._identity:
				var stored := upscaler.read_manifest(factor)
				# Kept pictures are named by their sheets' bytes: those still on
				# disk are found again by prepare_sheet without the network.
				var kept: Dictionary = stored.sheets if String(stored.get("identity", "")) == upscaler._identity else {}
				upscaler.manifest = {"version": VERSION, "factor": factor, "identity": upscaler._identity, "sheets": kept}
			var sheets: Dictionary = upscaler.manifest.sheets
			var wanted := upscaler.eligible()
			if limit > 0: wanted = wanted.slice(0, limit)
			for entry: String in wanted:
				total += 1
				if upscaler._kept_sheet(sheets.get(entry), upscaler.folder()):
					done += 1
					skipped += 1
					if String(sheets[entry][1]).is_empty(): unchanged += 1
					continue
				sheets.erase(entry)
				var location := upscaler._archive.locate(entry)
				if location.size() < 3 or int(location[2]) <= 0:
					# An in-memory archive (an imported data pack): read here.
					_plan.append([upscaler, entry, upscaler._archive.read(entry)])
				else: _plan.append([upscaler, entry, location])
				_pixels_left += maxi(1, (int(location[2]) - 76) / 3) if location.size() == 3 else 65536

	func cancel() -> void:
		cancelled = true
		_flags[0] = true

	## Starts and finishes sheets; true once the run is over (finished or
	## cancelled and its running sheets done).
	func poll() -> bool:
		if finished: return true
		for task: int in _running.keys():
			if not WorkerThreadPool.is_task_completed(task): continue
			WorkerThreadPool.wait_for_task_completion(task)
			_finish(_running[task])
			_running.erase(task)
		while not cancelled and _running.size() < JOBS and _next < _plan.size():
			var item: Array = _plan[_next]
			var retry := item.size() > 3
			if retry and not _running.is_empty(): break
			_next += 1
			var upscaler: ELIconUpscale = item[0]
			var job := {"entry": item[1], "flags": _flags, "factor": ELIconUpscale.sheet_factor(item[1], int(upscaler.manifest.factor)), "folder": upscaler.folder(), "gpu": use_gpu and not retry,
				"weights": ELIconUpscale.weights(), "threads": ceili(ELIconUpscale.threads() / float(JOBS)), "stats": {}, "upscaler": upscaler, "item": item}
			if item[2] is PackedByteArray: job.bytes = item[2]
			else: job.location = item[2]
			ELIconUpscale.tasks_started += 1
			_running[WorkerThreadPool.add_task(ELIconUpscale.prepare_sheet.bind(job), false, "Preparing sharper art")] = job
		if _running.is_empty() and (cancelled or _next >= _plan.size()):
			for upscaler: ELIconUpscale in upscalers:
				if int(upscaler.manifest.get("factor", 0)) < 2: continue
				if not upscaler.write_manifest():
					save_failed = true
					upscaler.manifest = upscaler.read_manifest(int(upscaler.manifest.factor))
				# Only a saved, finished set replaces every other factor's pictures.
				elif not cancelled and upscaler.complete(): upscaler.prune()
			finished = true
		return finished

	func _finish(job: Dictionary) -> void:
		var upscaler: ELIconUpscale = job.upscaler
		var stats: Dictionary = job.stats
		if stats.has("gpu") and not stats.gpu: use_gpu = false
		if job.has("file"):
			upscaler.manifest.sheets[job.entry] = [job.digest, job.file]
			done += 1
			if String(job.file).is_empty(): unchanged += 1
			if stats.has("compute_usec"):
				computed += 1
				if stats.get("gpu", false): gpu_sheets += 1
		elif not cancelled:
			# Retry once on the CPU, after the other sheets, without a second
			# job competing for memory.
			var item: Array = job.item
			if item.size() == 3: _plan.append(item + [true])
			else: failed += 1
		if stats.has("pixels"):
			_pixels_done += int(stats.pixels)
			_work_usec = Time.get_ticks_usec() - started_usec
		_unsaved += 1
		if _unsaved >= SAVE_EVERY:
			_unsaved = 0
			upscaler.write_manifest()

	func complete() -> bool:
		return finished and not cancelled and not save_failed and done == total

	## Seconds the run has taken.
	func elapsed() -> float:
		return (Time.get_ticks_usec() - started_usec) / 1000000.0

	## Seconds still to go: measured speed once sheets were worked out, the
	## estimate before.
	func remaining() -> float:
		var left := maxi(_pixels_left - _pixels_done, 0)
		if _pixels_done > 0 and _work_usec > 0: return left * (_work_usec / 1000000.0) / _pixels_done
		var per_megapixel := ELIconUpscale.SECONDS_PER_MEGAPIXEL_ARM if OS.has_feature("arm64") else ELIconUpscale.SECONDS_PER_MEGAPIXEL
		return left / 1000000.0 * per_megapixel / ELIconUpscale.threads()
