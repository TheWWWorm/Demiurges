class_name ELAstralDiscs
extends RefCounted
## Lost in Astral from its discs. The first disc holds the game in
## InstallShield 6 cabinets (data1.hdr, data2.cab …); the second only speech
## and movies, which are not used here, so the first is enough. Nothing is
## run: the cabinets are read where they lie, in an ISO image or a folder.
##
## Adapted from the Cursed Lands engine (TheWWWorm, EIAstralDiscImport,
## Apache-2.0). Cabinet layout: Unshield (MIT, see THIRD_PARTY_NOTICES.md).

const SIGNATURE := 0x28635349
const DAMAGED := "The disc's installer data is damaged."
var error := ""
var files: Array[Dictionary] = []
var _thread: Thread
var _mutex := Mutex.new()
var _cancelled := false
var _failure := ""
var _written := 0
var _total := 0


static func open(paths: PackedStringArray) -> ELAstralDiscs:
	var job := ELAstralDiscs.new()
	job.error = job._read(paths)
	return job


func _read(paths: PackedStringArray) -> String:
	var second := false
	for path in paths:
		var disc := ELDiscArchive.open(path)
		if not disc.error.is_empty(): return disc.error
		if disc.files.has("data1.hdr") and disc.files.has("data2.cab"): return _cabinet(disc)
		second = second or disc.files.has("res/speech.res")
	if second: return "This is the second disc of Lost in Astral. Choose the first one, with data1.cab on it."
	return "These are not the discs of Lost in Astral."


func _cabinet(disc: ELDiscArchive) -> String:
	var h := disc.read("data1.hdr")
	if h.size() < 512 or h.decode_u32(0) != SIGNATURE or (h.decode_u32(4) >> 12) & 15 != 6:
		return "These are not the discs of Lost in Astral."
	var base := int(h.decode_u32(12))
	if base + 48 > h.size(): return DAMAGED
	var table := base + int(h.decode_u32(base + 12))
	var count := int(h.decode_u32(base + 40))
	var dirs := int(h.decode_u32(base + 28))
	var entries := table + int(h.decode_u32(base + 44))
	if count <= 0 or count > 20000 or dirs <= 0 or dirs > 2000 or table + dirs * 4 > h.size() or entries + count * 87 > h.size(): return DAMAGED
	var directories: Array[String] = []
	for i in dirs: directories.append(_string(h, table + int(h.decode_u32(table + i * 4))))
	var seen := {}
	var volumes := {}
	for i in count:
		var at := entries + i * 87
		var flags := int(h.decode_u16(at))
		var offset := int(h.decode_u64(at + 18))
		if flags & 8 or offset == 0: continue   # deleted entries and the installer's own files
		var dir := int(h.decode_u16(at + 62))
		if dir >= dirs: return DAMAGED
		var name := directories[dir].replace("\\", "/").to_lower().path_join(_string(h, table + int(h.decode_u32(at + 58))).to_lower())
		if not ELAllodsGameFiles.wanted(name): continue
		if seen.has(name) or ELContentLibrary.safe_relative(name).is_empty(): return "The disc image contains an invalid file path."
		seen[name] = true
		if flags & ~4: return DAMAGED   # compressed or plain; these discs have no split files
		var volume := "data%d.cab" % h.decode_u16(at + 85)
		if not disc.files.has(volume): return "The disc's %s is missing." % volume
		var cabinet: Dictionary = disc.files[volume]
		if not volumes.has(volume):
			var source := FileAccess.open(cabinet.path, FileAccess.READ)
			if source == null: return "Cannot open the disc image."
			source.seek(cabinet.offset)
			var signature := source.get_buffer(8)
			if signature.size() != 8 or signature.decode_u32(0) != SIGNATURE or signature.decode_u32(4) != h.decode_u32(4): return DAMAGED
			volumes[volume] = true
		var size := int(h.decode_u64(at + 2))
		var packed := int(h.decode_u64(at + 10)) if flags & 4 else size
		if size < 0 or size > 2147483648 or packed < 0 or offset < 0 or offset + packed > int(cabinet.size): return "The disc image is incomplete."
		files.append({"name": name, "source": cabinet.path, "offset": int(cabinet.offset) + offset,
			"size": size, "packed": packed, "compressed": bool(flags & 4), "md5": h.slice(at + 26, at + 42)})
		_total += size
	for name: String in ELAllodsGameFiles.REQUIRED:
		if not seen.has(name): return "These are not the discs of Lost in Astral."
	return ""


static func _string(data: PackedByteArray, at: int) -> String:
	if at < 0 or at >= data.size(): return ""
	var end := data.find(0, at)
	return data.slice(at, end).get_string_from_ascii() if end >= at and end - at <= 1024 else ""


func extract(destination: String) -> void:
	_thread = Thread.new()
	_thread.start(_work.bind(destination))


func progress() -> float:
	_mutex.lock()
	var done := _written
	_mutex.unlock()
	return float(done) / maxf(1.0, _total)


func failure() -> String:
	return _failure


func cancel() -> void:
	_mutex.lock()
	_cancelled = true
	_mutex.unlock()


func finished() -> bool:
	if _thread != null and _thread.is_alive(): return false
	wait_to_finish()
	return true


func wait_to_finish() -> void:
	if _thread != null: _thread.wait_to_finish()
	_thread = null


func _is_cancelled() -> bool:
	_mutex.lock()
	var result := _cancelled
	_mutex.unlock()
	return result


func _work(destination: String) -> void:
	for entry in files:
		if _is_cancelled(): return
		_failure = _extract_file(entry, destination)
		if not _failure.is_empty(): return


func _extract_file(entry: Dictionary, destination: String) -> String:
	var source := FileAccess.open(entry.source, FileAccess.READ)
	if source == null: return "Cannot open the disc image."
	var path := ELContentLibrary.inside(destination, entry.name)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var output := FileAccess.open(path, FileAccess.WRITE)
	if output == null: return "Could not write the imported files."
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_MD5)
	source.seek(entry.offset)
	var left := int(entry.packed)
	var written := 0
	while left > 0:
		if _is_cancelled(): return ""
		var bytes: PackedByteArray
		if entry.compressed:
			if left < 2: return DAMAGED
			var size := source.get_16()
			left -= 2
			if size == 0 or size > left: return DAMAGED
			var compressed := source.get_buffer(size)
			if compressed.size() != size: return "The disc image is incomplete."
			bytes = _inflate(compressed)
			if bytes.is_empty(): return DAMAGED
			left -= size
		else:
			var size := mini(left, 1048576)
			bytes = source.get_buffer(size)
			if bytes.size() != size: return "The disc image is incomplete."
			left -= size
		written += bytes.size()
		if written > int(entry.size): return DAMAGED
		output.store_buffer(bytes)
		if output.get_error() != OK: return "Not enough space to import the game files."
		hash.update(bytes)
		_mutex.lock()
		_written += bytes.size()
		_mutex.unlock()
	output.close()
	return "" if written == int(entry.size) and hash.finish() == entry.md5 else DAMAGED


## InstallShield stores independent raw DEFLATE blocks (up to 64 KiB) without
## a zlib header or checksum. Godot's streaming inflater gets the header it
## expects; the cabinet's MD5 validates the complete file.
static func _inflate(bytes: PackedByteArray) -> PackedByteArray:
	var stream := StreamPeerGZIP.new()
	if stream.start_decompression(true, 131072) != OK: return PackedByteArray()
	var wrapped := PackedByteArray([0x78, 0x9c])
	wrapped.append_array(bytes)
	wrapped.append(0)   # some blocks omit a final padding byte
	var result := stream.put_partial_data(wrapped)
	var size := stream.get_available_bytes()
	if result[0] != OK or result[1] != wrapped.size() or size <= 0 or size > 65536: return PackedByteArray()
	return stream.get_data(size)[1]
