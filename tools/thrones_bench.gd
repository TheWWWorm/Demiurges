extends SceneTree
## Four Thrones played out by four computers: how long wars last, who wins,
## whether the early leader always does and whether anybody comes back from a
## lost barracks.
##
##   godot --headless --path game --script ../tools/thrones_bench.gd -- --el2="C:/Games/Etherlords II" [--games=8] [--from=0] [--shard=0/1] [--verbose] [--even]
##
## --even: four alike in race, hero and gifts, to compare the seats.

const R := preload("res://src/autochess/thrones_rules.gd")

func _arg(name: String, fallback: String) -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--" + name + "="): return arg.trim_prefix("--" + name + "=")
	return fallback

func _initialize() -> void:
	var profile := ELProfile.new()
	if not profile.mount("el2", _arg("el2", "")):
		printerr("Etherlords II is required: pass --el2=<folder>")
		quit(2)
		return
	var verbose := "--verbose" in OS.get_cmdline_user_args()
	var shard := _arg("shard", "0/1").split("/")
	var start := int(_arg("from", "0"))
	for game in range(start, start + int(_arg("games", "8"))):
		if game % int(shard[1]) != int(shard[0]): continue
		var war := ELThronesWar.new()
		var colors := R.COLORS.duplicate()
		for turn in game % 4: colors.push_back(colors.pop_front())
		if game % 8 >= 4: colors.reverse()
		var even := "--even" in OS.get_cmdline_user_args()
		var heroes := []
		if even:
			colors.fill(R.COLORS[game % 4])
			heroes.resize(R.SIDES)
			heroes.fill(R.heroes_of(profile, colors[0])[(game / 4) % 4])
		war.begin(profile, 100 + game, colors, heroes)
		var bots: Array[ELThronesBot] = []
		for index in R.SIDES: bots.append(ELThronesBot.new(war, index, game / 4 if even else index + game / 4))
		for bot in bots: bot.rides = "--no-heroes" not in OS.get_cmdline_user_args()
		# Four alike are also shown the same gifts and take the same two.
		if even: for bot in bots:
			war.players[bot.index].offered.assign(war.players[0].offered)
			var first := game % R.BOONS_SHOWN
			bot.wishes.assign([war.players[0].offered[first], war.players[0].offered[(first + 1 + game / R.BOONS_SHOWN % (R.BOONS_SHOWN - 1)) % R.BOONS_SHOWN]])
		var leaders := {}
		var first_lost := -1
		# Who is weakest at minute 10, and who was strongest then.
		var behind := -1
		var lost_at := 0.0
		var fallen := []
		var peak := 0
		var most := 0.0
		var spent := 0
		var steps := 0
		# Heroes: seconds in the saddle and how often they fell; and what was
		# conquered, learnt and evolved.
		var ridden := 0.0
		var fell := 0
		var out := {}
		var owners := war.outposts.map(func(o: ELThronesWar.Outpost) -> int: return o.owner)
		var taken := 0
		var third_at := 0.0
		while not war.finished:
			for bot in bots: bot.advance(0.25)
			var begun := Time.get_ticks_usec()
			war.advance(0.25)
			var took := Time.get_ticks_usec() - begun
			spent += took
			steps += 1
			most = maxf(most, took / 1000.0)
			peak = maxi(peak, war.battle.units.filter(func(u: ELAutochessBattle.Fighter) -> bool: return not u.dead and not u.building).size())
			for minute: int in [5, 10, 15]:
				if leaders.has(minute) or war.time < minute * 60.0: continue
				leaders[minute] = war._strongest()
				if minute != 10: continue
				for index in R.SIDES:
					if behind < 0 or war.strength(index) < war.strength(behind): behind = index
			for p in war.players:
				for hero: ELThronesWar.Hero in p.heroes:
					if hero.id >= 0: ridden += 0.25
					elif int(out.get(hero, -1)) >= 0: fell += 1
					out[hero] = hero.id
				if third_at <= 0.0 and p.houses.any(func(h: ELThronesWar.House) -> bool: return h.places.any(func(o: ELThronesWar.Place) -> bool: return o.copies >= 9)): third_at = war.time / 60.0
			for n in war.outposts.size():
				if war.outposts[n].owner == owners[n]: continue
				owners[n] = war.outposts[n].owner
				taken += 1
			for index in R.SIDES:
				var p := war.players[index]
				if first_lost < 0 and p.houses.any(func(h: ELThronesWar.House) -> bool: return h.id < 0):
					first_lost = index
					lost_at = war.time / 60.0
				if not p.alive and index not in fallen: fallen.append(index)
			if verbose and fmod(war.time, 60.0) < 0.1:
				var line := "%2d min" % roundi(war.time / 60.0)
				for index in R.SIDES:
					var p := war.players[index]
					var castle := war.battle.unit(p.castle)
					line += " | %s %4d earned %4d castle %3d%% houses %s heroes %s" % [p.color, war.strength(index), p.earned, 100.0 * castle.hp / castle.max_hp if castle != null else 0.0,
						"".join(p.houses.map(func(h: ELThronesWar.House) -> String: return str(h.places.size()) if h.id >= 0 else "x")), ",".join(p.heroes.map(func(h: ELThronesWar.Hero) -> String: return str(h.level)))]
				print(line, " | ", war.battle.units.size(), " heart ", war.heart)
		var won := war.players[war.winner]
		var place := func(index: int) -> int: return 1 if war.players[index].alive else 4 - fallen.find(index)
		print("GAME ", JSON.stringify({"game": game, "minutes": snappedf(war.time / 60.0, 0.1), "winner": won.color, "seat": war.winner, "manner": (war.winner + game / 4) % 4, "hero": won.heroes[0].name if not won.heroes.is_empty() else "", "leader5": leaders.get(5, -1) == war.winner, "leader10": leaders.get(10, -1) == war.winner,
			"leader15": leaders.get(15, -1) == war.winner, "lost": war.players.map(func(o: ELThronesWar.Player) -> int: return o.lost), "rebuilt": war.players.map(func(o: ELThronesWar.Player) -> int: return o.rebuilt), "place_first_loss": place.call(first_lost) if first_lost >= 0 else 0, "place_behind": place.call(behind) if behind >= 0 else 0, "place_ahead": place.call(leaders[10]) if leaders.has(10) else 0, "burnt": war.players.filter(func(o: ELThronesWar.Player) -> bool: return o.burnt).size(), "first_loss": snappedf(lost_at, 0.1), "came_back": first_lost == war.winner, "fallen": fallen.map(func(i: int) -> float: return snappedf(war.players[i].fell_at / 60.0, 0.1)), "last": fallen.map(func(i: int) -> String: return war.players[i].color),
			"strengths": war.players.map(func(o: ELThronesWar.Player) -> Array: return [o.color, roundi(o.earned)]), "gifts": war.players.map(func(o: ELThronesWar.Player) -> Array: return [o.color, o.boons, 1 if o.alive else 4 - fallen.find(war.players.find(o))]), "extra": {"hero_life": snappedf(ridden / maxf(1.0, fell), 0.1), "hero_falls": fell, "heroes": war.players.reduce(func(sum: int, o: ELThronesWar.Player) -> int: return sum + o.heroes.size(), 0), "taken": taken, "third_at": snappedf(third_at, 0.1),
			"thirds": war.players.reduce(func(sum: int, o: ELThronesWar.Player) -> int: return sum + o.houses.reduce(func(s: int, h: ELThronesWar.House) -> int: return s + h.places.filter(func(x: ELThronesWar.Place) -> bool: return x.copies >= 9).size(), 0), 0),
			"learnt": war.players.reduce(func(sum: int, o: ELThronesWar.Player) -> int: return sum + o.research.values().reduce(func(a: int, b: int) -> int: return a + b, 0), 0), "castles": war.players.reduce(func(sum: int, o: ELThronesWar.Player) -> int: return sum + o.castle_level, 0), "towers": war.players.reduce(func(sum: int, o: ELThronesWar.Player) -> int: return sum + o.houses.reduce(func(s: int, h: ELThronesWar.House) -> int: return s + h.tower_level, 0), 0)}, "peak": peak, "ms_step": snappedf(spent / 1000.0 / steps, 0.01), "worst_ms": snappedf(most, 0.1)}))
	quit()
