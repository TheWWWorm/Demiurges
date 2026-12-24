extends SceneTree
## The French texts of the remake: the table fits the English texts it is
## looked up by, and with a French Etherlords I in this user folder the
## accents, the language and the game's own texts come through unharmed.
##   godot --headless --path game --script ../tools/french_text_check.gd

var failures := 0

func _expect(condition: bool, what: String) -> void:
	if condition: return
	failures += 1
	print("FAIL ", what)

func _marks(text: String) -> PackedStringArray:
	var out := PackedStringArray()
	for found: RegExMatch in RegEx.create_from_string("%[+]?[-0-9.]*[dsf%]").search_all(text): out.append(found.get_string())
	return out

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var table: Dictionary = ELRemakeFrench.TEXTS
	for key: String in table:
		var said: String = table[key]
		_expect(_marks(key) == _marks(said), "other placeholders: " + key.left(80))
		_expect(key.count("\n") == said.count("\n"), "other line ends: " + key.left(80))
		_expect(said.strip_edges() == said or key.strip_edges() != key, "stray spaces: " + key.left(80))
	var missing := 0
	for key: String in ELRemakeText.RU:
		if table.has(key): continue
		missing += 1
		if missing <= 40: print("not in French yet: ", key.left(110))
	print("texts %d, not in French yet %d" % [table.size(), missing])
	_expect(ELRemakeText.say("Turn 3 of 5", "fr") == "Tour 3 sur 5", "a text with numbers: " + ELRemakeText.say("Turn 3 of 5", "fr"))
	_check_puzzles()
	var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json"))
	var profile := ELProfile.new()
	var mounted: bool = paths is Dictionary and paths.has("el1") and profile.mount("el1", str(paths.el1))
	if not mounted or ELRemakeText.language(profile) != "fr":
		print("no French Etherlords I here: its own texts are not checked")
	else: _check_game(profile)
	print("french_text_check: %d failures" % failures)
	quit(1 if failures > 0 else 0)

## Every sentence of the first game's puzzles has its French one, with the
## same numbers in it.
func _check_puzzles() -> void:
	var said: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://puzzles/fr.json"))
	var pack: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://puzzles/el1.json"))
	_expect(said is Dictionary and pack is Dictionary, "the puzzle texts can be read")
	if said is not Dictionary or pack is not Dictionary: return
	var numbers := RegEx.create_from_string("[0-9]+")
	var sentences := RegEx.create_from_string("(?<=[.!?]) (?=[A-Z0-9])")
	var count := 0
	for puzzle: Dictionary in pack.puzzles:
		var texts: Array = [puzzle.title, puzzle.category]
		texts.append_array(puzzle.hero_names)
		for part: String in [puzzle.briefing, puzzle.explanation] + Array(puzzle.hints):
			texts.append_array(Array(sentences.sub(part, "\n", true).split("\n")))
		for text: String in texts:
			count += 1
			if not said.has(text):
				_expect(false, "puzzle text not in French: " + text.left(90))
				continue
			var english := []
			var french := []
			for found: RegExMatch in numbers.search_all(text): english.append(found.get_string())
			for found: RegExMatch in numbers.search_all(str(said[text])): french.append(found.get_string())
			english.sort()
			french.sort()
			_expect(english == french, "other numbers: " + text.left(90))
	print("puzzle texts %d" % count)

func _check_game(profile: ELProfile) -> void:
	var accents := 0
	var changed := 0
	var started := Time.get_ticks_usec()
	for key: String in profile.texts:
		var text := str(profile.texts[key])
		_expect(not RegEx.create_from_string("[\\x{0400}-\\x{04FF}\\x{0080}-\\x{009F}]").search(text), "decoded with the wrong code page: " + key)
		if RegEx.create_from_string("[éèçàêœùî]").search(text) != null: accents += 1
		var said := ELRemakeText.say(text, "fr")
		if said != text:
			changed += 1
			print("changed  ", key, ": ", text.left(70), " -> ", said.left(70))
	print("game texts %d, with accents %d, changed %d, %d ms" % [profile.texts.size(), accents, changed, (Time.get_ticks_usec() - started) / 1000])
	_expect(accents > 500, "accented texts: %d" % accents)
