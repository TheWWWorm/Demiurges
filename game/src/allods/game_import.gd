class_name ELAllodsGameImport
extends Node
## Unpacks Evil Islands or Lost in Astral from what the player has instead of
## an installed game: the GOG installer, a Cursed Lands data pack (.eipack) or
## the Lost in Astral discs. Everything is read, nothing is run, and only the
## files used here are kept. The copy is unpacked into a folder of its own and
## counts only once it is complete and passed the check an installed game
## passes, so a failed or cancelled import changes nothing.
##
## Adapted from the Cursed Lands engine (TheWWWorm, PrivateDataImport, Apache-2.0).
signal progress(text: String, fraction: float)
signal completed(key: String, folder: String)
signal failed(message: String)
const INSTALLER := "Unpacking the installer"
const DISCS := "Reading the discs"
const PACK := "Reading the data pack"
var busy := false
var cancelled := false
var _job: RefCounted
var _stage := ""


func _exit_tree() -> void:
	cancelled = true
	if _job != null:
		_job.cancel()
		_job.wait_to_finish()
		_job = null
	if not _stage.is_empty(): ELContentLibrary.remove_tree(_stage)


func import_files(paths: PackedStringArray) -> void:
	if busy: return
	busy = true
	cancelled = false
	_stage = ELAllodsGameFiles.import_base().path_join("allods-import-%d" % Time.get_ticks_usec())
	var error := ""
	if DirAccess.make_dir_recursive_absolute(_stage) != OK: error = "Could not create the import folder."
	else: error = await _unpack(paths)
	if not is_inside_tree(): return
	if cancelled: error = "Import cancelled."
	var key := ELAllodsGameFiles.kind(_stage) if error.is_empty() else ""
	if error.is_empty(): error = _check(key)
	var target := ELAllodsGameFiles.import_base().path_join("allods-%s-%d" % [key.to_lower(), int(Time.get_unix_time_from_system() * 1000.0)])
	if error.is_empty() and DirAccess.rename_absolute(_stage, target) != OK: error = "Could not store the imported game files."
	if not error.is_empty(): ELContentLibrary.remove_tree(_stage)
	_stage = ""
	busy = false
	if error.is_empty(): completed.emit(key, target)
	else: failed.emit(error)


## The same check as for an installed game. Its archives are closed on return,
## so the folder can be renamed.
func _check(key: String) -> String:
	if key.is_empty(): return "These files are not a complete copy of the game."
	return str(ELAllodsProfile.read_pack(_stage, key == "LiA").get("error", ""))


func _unpack(paths: PackedStringArray) -> String:
	if paths.is_empty(): return "The selected file could not be opened."
	if DirAccess.dir_exists_absolute(paths[0]): return await _run(ELAstralDiscs.open(paths), DISCS)
	var file := FileAccess.open(paths[0], FileAccess.READ)
	if file == null: return "The selected file could not be opened."
	var head := file.get_buffer(8).get_string_from_ascii()
	if head == ELAllodsGameFiles.PACK_MAGIC: return await _pack(file)
	file.close()
	if head.begins_with("MZ"): return await _run(ELInnoSetup.open(paths[0], true), INSTALLER)
	return await _run(ELAstralDiscs.open(paths), DISCS)


func _run(job: RefCounted, title: String) -> String:
	if not job.error.is_empty(): return job.error
	_job = job
	job.extract(_stage)
	while not job.finished():
		if cancelled: job.cancel()
		progress.emit(title, job.progress())
		await get_tree().process_frame
		if not is_inside_tree(): return ""
	_job = null
	return job.failure()


func _pack(file: FileAccess) -> String:
	var header := file.get_32()
	if header < 2 or header > 4194304 or header + 12 > file.get_length(): return "The data pack is damaged."
	var index: Variant = JSON.parse_string(file.get_buffer(header).get_string_from_utf8())
	if not index is Dictionary or index.size() > 20000: return "The data pack is damaged."
	var wanted := {}
	var total := 0
	for name: Variant in index:
		var entry: Variant = index[name]
		if not name is String or not entry is Dictionary: return "The data pack is damaged."
		if not ELAllodsGameFiles.wanted(name.to_lower()): continue
		var offset := int(entry.get("offset", -1))
		var size := int(entry.get("size", -1))
		if offset < 0 or size < 0 or header + 12 + offset + size > file.get_length() or wanted.has(name.to_lower()): return "The data pack is damaged."
		wanted[name.to_lower()] = [offset, size]
		total += size
	var done := 0
	for name: String in wanted:
		var target := ELContentLibrary.inside(_stage, name)
		if target.is_empty(): return "The data pack is damaged."
		DirAccess.make_dir_recursive_absolute(target.get_base_dir())
		var output := FileAccess.open(target, FileAccess.WRITE)
		if output == null: return "Could not write the imported files."
		file.seek(header + 12 + int(wanted[name][0]))
		var left: int = wanted[name][1]
		while left > 0:
			var bytes := file.get_buffer(mini(left, 4194304))
			output.store_buffer(bytes)
			if bytes.is_empty() or output.get_error() != OK:
				output.close()
				return "The data pack is damaged." if bytes.is_empty() else "Not enough space to import the game files."
			left -= bytes.size()
			done += bytes.size()
			progress.emit(PACK, float(done) / maxf(1.0, total))
			await get_tree().process_frame
			if cancelled or not is_inside_tree():
				output.close()   # an open file would keep the folder
				return ""
	return ""
