extends SceneTree
## Evil Islands' music and its sounds of defeat, in both host games' duels and
## on the campaign's maps: which track plays where, how one gives way to the
## next, that a fallen leader cries out once with the fall and the game-over
## sound follows it, and that the host's own music plays without the files.
## Set up like allods_check.gd:
##   godot --headless --fixed-fps 30 --path game --script ../tools/allods_music_check.gd
## Add --profile=el1 for one host, --quick for two leaders instead of all.

const Music := preload("res://src/allods/music.gd")

var args := OS.get_cmdline_user_args()
var checks := 0
var failures := 0
var game: Node
var p: ELAllodsProfile
var edition := ""
var parts := 0
## [seconds, path] of every sound asked for since the last battle began.
var heard: Array = []
var clock := 0.0

func want(label: String, got: Variant, expected: Variant = true) -> void:
	checks += 1
	if got == expected: return
	failures += 1
	printerr("FAIL ", edition, " ", label, " GOT ", got, " WANT ", expected)

func option(key: String) -> String:
	for arg in args:
		if arg.begins_with("--" + key + "="): return arg.trim_prefix("--" + key + "=")
	return ""

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var roots: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json"))
	var count := 0
	for host: String in ["el1", "el2"]:
		if not roots is Dictionary or not roots.has(host) or option("profile") not in ["", host]: continue
		edition = host
		var base := ELProfile.new()
		p = ELAllodsProfile.new()
		if base.mount(host, roots[host]): p.open(base, ELAllodsProfile.paths(base))
		if p.packs.is_empty():
			printerr("Cannot open pack ", base.error, " ", p.error)
			quit(2)
			return
		count += 1
		parts = 0
		game = load("res://scenes/duel.tscn").instantiate()
		game.demo = true
		root.add_child(game)
		await process_frame
		game._choose_game(edition)
		await process_frame
		_tables()
		await _battle()
		await _falls()
		await _without()
		if host == "el2": await _maps()
		want("every part ran", parts, 5 if host == "el2" else 4)
		game.queue_free()
		await process_frame
	Music.settle()
	print(count, " hosts, ", checks, " checks, ", failures, " failures")
	quit(1 if failures > 0 or count == 0 else 0)

func tick() -> void:
	game.ai_clock = -1000.0
	await process_frame
	clock += 1.0 / 30.0

func start(setup: Dictionary, two := false) -> ELAllodsDuel:
	var d := ELAllodsDuel.new()
	if not d.start(p, 3, setup): push_error(d.error)
	game.demo = false
	game.mode_select.select(1 if two else 0)
	game.hot_side = -1
	game.hot_pending = false
	game._hide_front_menu()
	game._start(p.id, d.setup, d)
	game.settings.values.auto_camera = false
	heard.clear()
	clock = 0.0
	game.battle_audio.sound_requested.connect(func(path: String): heard.append([clock, path]))
	return d

# The lists --------------------------------------------------------------------

func _tables() -> void:
	var names := {}
	var lists: Array = Music.FIGHTS.values() + Music.MAPS.values() + Music.TALKS.values() + Music.LAND_TALKS.values() + [Music.ASTRAL_FIGHTS]
	for chapter: Dictionary in ELAllodsCampaignProfile.chapters():
		var own: Dictionary = chapter.get("music", {})
		want("%s has music" % chapter.id, own.has("map") and own.has("island"))
		for key: String in ["map", "talk", "duels"]: lists += Dictionary(own.get(key, {})).values()
		lists.append(own.get("island", []))
		var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://campaigns/allods/maps/%s.json" % chapter.id))
		for area: Dictionary in layout.get("music", []):
			for color: String in area.themes: want("%s: %s is chosen" % [chapter.id, color], own.map.has(color))
		for key: String in own.get("duels", {}):
			want("%s: %s is somebody there" % [chapter.id, key], layout.mobs.values().any(func(mob: Dictionary) -> bool: return mob.get("title", "") == key))
	for list: Array in lists:
		for name: String in list: names[name] = true
	for name: String in names: want(name + " has a level", Music.LOUDNESS.has(name))
	var found := Music.files(p)
	want("the music is installed", found.has("battle"))
	for name: String in names:
		if not name.begins_with("j") and name != "winter": want(name + " is installed", found.has(name))
	for name: String in Music.FIGHTS.green + Music.FIGHTS.blue + Music.FIGHTS.red: want(name + " repeats where the game says", Music.loop_end(name) > 30.0)
	want("the game-over sound", ELAudio.sound(p, Music.GAME_OVER) != null)
	parts += 1

# A battle's music ---------------------------------------------------------------

func _battle() -> void:
	for pair: Array in [["Green.001", "green"], ["Blue.001", "blue"], ["Red.001", "red"], ["Black.001", "black"]]:
		start({"players": [p.choice("D01", 5), p.choice("D07", 5)], "first_side": 0, "arena": pair[0]})
		var audio: ELBattleAudio = game.battle_audio
		want(pair[0] + " has the land's tracks", audio.playlist != null and audio.playlist.names == Music.FIGHTS[pair[1]], true)
		want(pair[0] + " leaves the host's", audio.tracks.is_empty())
		for i in 40: await tick()
		want(pair[0] + " plays", audio.music.playing and audio.playlist.name in Music.FIGHTS[pair[1]])
		want(pair[0] + " repeats", audio.music.stream.loop)
	var audio: ELBattleAudio = game.battle_audio
	var first := audio.playlist.name
	var level: float = audio.music.volume_db
	want("at the common level", snappedf(level - float(audio.music.get_meta("trim")), 0.01), snappedf(linear_to_db(ELAudio.option_gain(float(audio.settings.music), edition)) - 6.0, 0.01))
	audio.playlist.left = 0.05
	for i in 600:
		await tick()
		if audio.playlist.name != first: break
	var old: AudioStreamPlayer = audio._island_out
	want("the next track follows", audio.playlist.name != first and audio.music.playing and old.playing)
	for i in 60: await tick()
	want("both are heard half way", audio.music.volume_db - audio._music_db(audio.music) < -2.0 and old.volume_db - audio._music_db(old) < -2.0 and old.playing)
	for i in 70: await tick()
	want("one is left", audio.music.playing and not old.playing and is_equal_approx(audio.music.volume_db, audio._music_db(audio.music)))
	audio.apply_volumes({"music": 0.0})
	want("the slider silences it", audio.music.volume_db < -60.0)
	audio.apply_volumes({"music": 0.55})
	if p.lia:
		start({"players": [p.choice("D01", 5), p.choice("D13", 5)], "first_side": 0, "arena": "Green.001", "allods_picks": ["D01", "D13"]})
		want("Lost in Astral has its own", game.battle_audio.playlist.names, Array(Music.ASTRAL_FIGHTS, TYPE_STRING, "", null))
	parts += 1

# A leader falls -----------------------------------------------------------------

func count(part: String) -> int:
	return heard.filter(func(row: Array) -> bool: return str(row[1]).containsn(part)).size()

func at(part: String) -> float:
	for row: Array in heard:
		if str(row[1]).containsn(part): return row[0]
	return -1.0

## The battle ends with `side` struck dead (2: both); true once it is over.
func fall(d: ELAllodsDuel, side: int) -> void:
	for i in 20: await tick()
	heard.clear()
	clock = 0.0
	Music.mourned = -100000
	for each in 2:
		if side in [each, 2]: d.heroes[each].health = 0
	d._check_winner()
	game._refresh()
	for i in 600:
		await tick()
		if i > 4 and not game.ending.is_empty() and game.ending_over(): break
	want("the battle is over", game.ending_over())

func _falls() -> void:
	var codes: Array = Array(p.leaders)
	if "--quick" in args: codes = ["D00", "D13" if p.lia else "D09"]
	for code: String in codes:
		var d := start({"players": [p.choice(code, 5), p.choice("D07", 5)], "first_side": 0})
		await fall(d, 0)
		var fell: ELModel = game.models[0]
		var cue := int(fell.timing.get("udeath", {}).get("sound", 0))
		var cry := at("/death-")
		want(code + " cries out once", count("island_%s/death-" % code.to_lower()), 1)
		want(code + " is heard", game.battle_audio.played.any(func(path: String) -> bool: return path.contains("/death-")))
		want(code + " cries with the fall", cry >= 0.0 and cry < maxf(0.4, cue / 15.0 + 0.4) and cry < fell.clip_seconds("udeath"))
		want(code + ": the game-over sound once", count("gameover"), 1)
		var over := maxf(fell.clip_seconds("udeath"), cry + game.battle_audio.cry_seconds)
		want(code + ": it follows the fall and the cry", at("gameover") >= over - 0.1 and at("gameover") < over + 0.4)
		want(code + ": no fanfare over it", count("victory.wav"), 0)
		if "--quick" in args or code in ["D00", "D12"]: print(edition, " ", code, " cry %.2f s for %.2f s, clip %.2f s, game over %.2f s, end %.2f s" % [cry, game.battle_audio.cry_seconds, fell.clip_seconds("udeath"), at("gameover"), clock])
	# The computer's leader falls: its cry, and no game over.
	var d := start({"players": [p.choice("D00", 5), p.choice("D09", 5)], "first_side": 0})
	await fall(d, 1)
	want("a beaten leader cries out", count("island_d09/death-"), 1)
	want("a won duel is no game over", count("gameover"), 0)
	# Both fall.
	d = start({"players": [p.choice("D00", 5), p.choice("D09", 5)], "first_side": 0})
	await fall(d, 2)
	want("both cry out", [count("island_d00/death-"), count("island_d09/death-")], [1, 1])
	want("a draw is a game over", count("gameover"), 1)
	# Two players at one screen: nobody's game is over alone.
	d = start({"players": [p.choice("D00", 5), p.choice("D09", 5)], "first_side": 0}, true)
	await fall(d, 0)
	want("two players hear the cry", count("island_d00/death-"), 1)
	want("two players hear no game over", count("gameover"), 0)
	game.mode_select.select(0)
	# The result picture adds nothing to a sound that still plays.
	Music.mourned = Time.get_ticks_msec()
	want("the picture is silent after it", Music.defeat_sound(p, "x.wav"), "")
	Music.mourned = -100000
	want("the picture alone plays it", Music.defeat_sound(p, "x.wav"), Music.GAME_OVER)
	parts += 1

# Without the files --------------------------------------------------------------

func _without() -> void:
	var kept := Music._found
	Music._found = {}
	start({"players": [p.choice("D01", 5), p.choice("D07", 5)], "first_side": 0, "arena": "Green.001"})
	var audio: ELBattleAudio = game.battle_audio
	want("the host's music plays instead", audio.playlist == null and audio.music.playing and str(audio.tracks).containsn("co_green"))
	Music._found = kept
	parts += 1

# The campaign's maps -------------------------------------------------------------

func _maps() -> void:
	var story := ELAllodsCampaignProfile.of(game.profiles.el2)
	if story == null:
		want("the campaign opens", ELAllodsCampaignProfile.problem, "")
		return
	var chapters := ELAllodsCampaignProfile.chapters()
	for row in chapters.size():
		var chapter: Dictionary = chapters[row]
		var audio := ELAdventureAudio.new()
		root.add_child(audio)
		audio.chapter = chapter
		var preferences := ELSettings.new()
		audio.build(story, preferences)
		for color: String in chapter.music.map:
			want("%s %s starts" % [chapter.id, color], audio.start_theme("ad_" + color + ("" if color == "Colorless" else "01"), 2.0, 2.0))
			want("the session's name stays", audio.theme.begins_with("ad_"))
			for i in 200:
				await process_frame
				if audio.background.stream != null: break
			want("%s %s plays its own" % [chapter.id, color], audio.background.playing and audio.island.name in chapter.music.map[color])
			for i in 80: await process_frame
			want("%s %s is faded in" % [chapter.id, color], is_equal_approx(audio.background.volume_db, audio.music_db() + float(audio.background.get_meta("trim"))))
		# A conversation holds the theme and gives it back.
		var playing := audio.island.name
		audio._start_emphasis(["green_s"], Vector2.ONE)
		want("a conversation has its track", audio.emphasis.playing and audio.emphasis.stream.loop and audio.background.stream_paused)
		for i in 40: await process_frame
		want("the theme waits", audio.island.name, playing)
		audio._stop_emphasis()
		for i in 40: await process_frame
		want("the theme comes back", audio.background.playing and not audio.background.stream_paused and not audio.emphasis.playing)
		if audio.island.names.size() > 1:
			audio.island.left = 0.0
			for i in 200:
				await process_frame
				if audio.island.name != playing: break
			want("one track gives way to the next", audio.island.name != playing and audio.fading.playing and audio.background.playing)
			for i in 130: await process_frame
			want("and is gone", audio.fading.stream == null)
		audio.cut_music()
		want("it can be cut", not audio.background.playing and audio.island == null)
		var session := ELAdventureSession.new()
		session.ambience = {"theme": "ad_" + str(chapter.music.map.keys()[0]) + "01", "fade_out": 0.6, "sounds": {}}
		audio.restore(session)
		for i in 200:
			await process_frame
			if audio.background.stream != null: break
		want("a loaded game has its music", audio.background.playing and audio.theme == session.ambience.theme)
		audio.queue_free()
		await process_frame
	want("the island map has a track", chapters.all(func(chapter: Dictionary) -> bool: return not Music.island(story, chapter).is_empty()))
	want("a named opponent has one", Music.battle(story, {"Music": "co_red01"}, {"adventure": 1, "players": [{"title": story.text("AL_N_CURSE")}]}), Array(["evil"], TYPE_STRING, "", null))
	want("others have the land's", Music.battle(story, {"Music": "co_red01"}, {"adventure": 1, "players": [{"title": "x"}]}), Array(Music.FIGHTS.red, TYPE_STRING, "", null))
	parts += 1
