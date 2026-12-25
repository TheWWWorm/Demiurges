extends SceneTree
## Evil Islands' effects in the host's duel. Plays real casts, arrivals and
## triggers through the battle scene and checks that every card has its EI
## effect and sound, that the results show as it lands, that Space ends it,
## and that nothing stays behind. Set up like allods_check.gd:
##   godot --headless --fixed-fps 30 --path game --script ../tools/allods_effects_check.gd -- --with-lia
## Add --profile=el1 for one host, and with a graphics driver
## --images=<absolute folder> for a sheet of frames of each card
## (--cards=IS01,IC27 picks some, --stock shows the host's effects instead).

const FX := preload("res://src/allods/effects.gd")
const STEP := 1.0 / 30.0

var args := OS.get_cmdline_user_args()
var checks := 0
var failures := 0
var game: Node
var p: ELAllodsProfile
var d: ELAllodsDuel
var edition := ""
## Test parts of this host that ran to their end.
var parts := 0
const PARTS := 9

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
		var folders := {}
		if base.mount(host, roots[host]):
			folders = ELAllodsProfile.paths(base)
			p.open(base, folders, "--with-lia" in args)
		if p.id.is_empty() or p.packs.is_empty() or p.lia != ("--with-lia" in args):
			printerr("Cannot open pack ", base.error, " ", p.error, " ", p.add_on_error)
			quit(2)
			return
		count += 1
		parts = 0
		await _open()
		if option("images").is_empty():
			_tables()
			_missing(base, folders)
			_emitters()
			for card: String in p.definitions: await _cast(card, false)
			# One more target and an area strike several at once, and Economy
			# hurts the caster while he casts.
			for code: String in p.versions:
				if ELAllodsRunes.kind(code) in ["IRTG", "IRAR"] and (p.definitions[FX.base(code)].type != "Creature" or not FX.arrival(code).is_empty()): await _cast(code, false)
			for code: String in ["IS01+EN", "IS08+EN", "IC13+EN", "IC30+RA", "IC26+EF"]: await _cast(code, false)
			for card: String in ["IS01", "IS04", "IL06" if p.lia else "IS12", "IC27", "IC03"]: await _cast(card, true)
			await _summons()
			await _triggers()
			await _lasting()
			await _follow()
			await _blows()
			await _bounds()
			# An error inside a part above stops only that part.
			want("every part ran", parts, PARTS)
		else: await _sheets()
		game.queue_free()
		await process_frame
	print(count, " hosts, ", checks, " checks, ", failures, " failures")
	quit(1 if failures > 0 or count == 0 else 0)

func _open() -> void:
	game = load("res://scenes/duel.tscn").instantiate()
	game.demo = true
	root.add_child(game)
	await process_frame
	game._choose_game(edition)
	await process_frame
	if "--stock" in args:
		FX.bind(p)
		FX._live = {}

# Without a battle ------------------------------------------------------------

func _tables() -> void:
	FX.bind(p)
	var catalogue := ELCombatEffects.load_catalogue(p)
	for effect: String in FX.FX:
		want(effect + " has every sheet", FX.live([effect]))
		want(effect + " joins the effect list", catalogue.has(effect))
		want(effect + " hit cue", is_equal_approx(ELCombatEffects.effect_hit_delay(p, effect), 0.0 if effect == FX.SUMMON else int(FX.FX[effect].hit) * STEP))
		for slot: String in ["cast", "fly", "land"]:
			if FX.FX[effect].has(slot): want(effect + " " + slot + " sound", ELAudio.sound(p, FX.sound_path(FX.FX[effect][slot])) != null)
	for card: String in p.definitions:
		if card.begins_with("IC") or card.begins_with("IL0") and p.definitions[card].type == "Creature": continue
		var own := FX.cast(card)
		want(card + " casts an EI effect", not own.is_empty() and own.all(FX.is_ei))
	for card: String in FX.ARRIVALS: want(card + " arrives with an EI shot", FX.shoots(card))
	for card: String in FX.TRIGGERS_EI: want(card + " triggers an EI effect", FX.is_ei(FX.trigger(card)[0]))
	for card: String in FX.ABILITIES: want(card + " shoots an EI effect", FX.is_ei(FX.ability(card)[0][0]))
	for card: String in FX.BLOWS_EI: want(card + " blow is there", FX.live([FX.BLOWS_EI[card]]))
	# Two of these named their part with an underscore and fell back to the hands.
	for card: String in ELAllodsProfile.Looks.ACTORS:
		var look: Dictionary = ELAllodsProfile.Looks.ACTORS[card]
		if ELAllodsParticles.MUZZLES.has(look.model):
			want(card + " has the part its spells leave", ELAllodsParticles.MUZZLES[look.model][0] in look.parts.split(" "))
		var rests := ["ctapidle", "utap", "uuntap"].filter(func(clip: String) -> bool: return look.clips.has(clip)).size()
		want(card + " lies down and gets up again", rests in [0, 3])
	# The Troll's and the Golem's feet slid over the ground at their EI speed.
	# allods_animation_check.gd measures the feet of all.
	for card: String in ["IC17", "IC21"]:
		var slow := ELModel.new()
		want(card + " builds", slow.build(p, p.models.find_key(card), p.models.find_key(card), ""))
		var walk: Dictionary = slow.timing.get("cwalk", {})
		want(card + " walks at the pace of its legs", walk.get("speed", 9.0) < 1.05 and walk.get("key_rate", 0.0) > 1.2)
		slow.free()
	_weapons()
	parts += 1

## A figure that starts a blow a moment after its idle has no time to talk.
func _idles() -> void:
	var beast := ELModel.new()
	if not beast.build(p, p.models.find_key("IC18"), p.models.find_key("IC18"), ""): return
	root.add_child(beast)
	beast.set_meta("sound_directory", "island_ic18")
	var audio: ELBattleAudio = game.battle_audio
	for blow: bool in [true, false]:
		audio._voice_cues.clear()
		beast.play("cidle")
		want("an idle voice waits", audio._cue_voice(beast, "idle00"))
		if blow: beast.play("uattack")
		beast.frame = 9.0
		audio.requested.clear()
		audio._play_voice_cues()
		want("an idle voice " + ("gives way to a blow" if blow else "is heard"), audio.requested.is_empty(), blow)
	beast.free()

## An EI weapon sounds like itself on every material, near the host's level.
func _weapons() -> void:
	for card: String in FX.WEAPONS:
		if not p.definitions.has(card): continue
		var striker := ELModel.new()
		striker.template = p.models.find_key(card)
		var foe := Node3D.new()
		for skin: String in ["Body", "Stone", "Bone", "Metal", "Mail", "Wood", "Hitin", "Ether"]:
			foe.set_meta("skin_sound", skin)
			var sound: String = FX.hit_sound(p, striker, foe)
			want(card + " on " + skin, sound, "weapons/%s/%s/1" % [FX.WEAPONS[card], FX.MATERIALS.get(skin, "leather")])
			want(card + " is heard on " + skin, ELAudio.sound(p, FX.sound_path(sound)) != null)
			want(card + " has a level", FX.LEVELS.has("weapons/" + FX.WEAPONS[card]))
		striker.free()
		foe.free()

## Any one missing sheet or sound sends its cards back to the host's effects.
func _missing(base: ELProfile, folders: Dictionary) -> void:
	var bare := ELAllodsProfile.new()
	bare.open(base, folders, p.lia)
	bare.packs.EI.textures.entries.erase("firearrowsmoke.mmp")
	bare.packs.EI.sfx.entries.erase("magic/healing/start.wav")
	bare.packs.EI.textures.entries.erase(ELAllodsEmitter.SHEETS[0x2030] + ".mmp")
	bare.packs.EI.sfx.entries.erase(FX.sound_path(FX.FX[FX.SUMMON].cast).trim_prefix("@allods/"))
	FX.bind(bare)
	want("no arrow sheet, the host's stream", FX.cast("IS01"), FX.CAST.IS01)
	want("no arrow sheet, the host's arrival", FX.arrival("IC13"), FX.ARRIVALS.IC13)
	want("no arrow sheet, the Harpy strikes herself", FX.steps_in("IC13"))
	want("the Toad still spits", FX.steps_in("IC08"), false)
	want("a rune falls back with its spell", FX.cast("IS01+EF"), FX.CAST.IS01)
	want("other sheets still count", FX.cast("IS19"), ["ei:acid"])
	want("a missing sound leaves the effect", FX.cast("IS08"), ["ei:heal"])
	want("and is known to be missing", FX.has_sound(bare, "healing/start"), false)
	var host_summon := ELCombatEffects.Table.summon_effect(p.id, "")
	want("no lightning sheet, the host's summon", ELCombatEffects.Table.card_effects(bare, "IC01"), [host_summon])
	want("and its time", ELCombatEffects.summon_delay(bare, "IC01") > 0.0)
	want("no summon sound, the host's sound", not FX.has_sound(bare, FX.FX[FX.SUMMON].cast) and FX.stock(bare, FX.SUMMON) == host_summon)
	bare.set_meta("ei_noise", PackedByteArray())
	FX._bound = 0
	FX.bind(bare)
	want("no lightning tables, the host's lightning", FX.cast("IS05"), FX.CAST.IS05)
	want("no lightning tables, the host's ability", FX.ability("IC20"), FX.ABILITIES.IC20)
	FX.bind(p)
	want("the full pack is back", FX.cast("IS01"), ["ei:arrow"])
	parts += 1

## Every emitter type a card uses runs, stays within bounds and ends.
func _emitters() -> void:
	var native := ELCombatEffects.new()
	native.profile = ELProfile.new()
	root.add_child(native)
	want("no stage outside an Allods battle", FX.stage(native) == null and native._islands == null)
	native.queue_free()
	var host := Host.new()
	var one := RefCounted.new()
	for kind: int in ELAllodsEmitter.SHEETS:
		if kind == 0x204d: continue
		var e := ELAllodsEmitter.create(host, kind, 7)
		e.scale(1.0)
		if e.flags & ELAllodsEmitter.F_CARRIER: e.attach(one)
		e.v130 = Vector3(3, 0, 0)
		var most := 0
		var sane := true
		var ended := false
		for tick in 400:
			if kind in [0x2000, 0x2011, 0x2012, 0x204e]: e.ofs = Vector3(minf(tick, 12) * 0.5, 0, 1)
			if tick == 40: e.stop()
			var running := e.update()
			most = maxi(most, e.parts.size())
			for q: Array in e.parts:
				if not Vector3(q[0], q[1], q[2]).is_finite() or Vector3(q[0], q[1], q[2]).length() > 40.0 or absf(q[3]) > 12.0: sane = false
			if not running:
				ended = true
				break
		want("emitter %x draws" % kind, most > 0)
		want("emitter %x stays in place" % kind, sane)
		want("emitter %x ends" % kind, ended)
	host.free()
	parts += 1

class Host extends Node3D:
	func carrier_valid(_c: Variant) -> bool: return true
	func carrier_point(_e: Variant, _c: Variant) -> Vector3: return Vector3(0, 0, 1)
	func carrier_size(_c: Variant) -> Vector2: return Vector2(0.9, 1.0)
	func carrier_height(_c: Variant) -> float: return 1.8
	func bone_point(_c: Variant, _part: String) -> Vector3: return Vector3.ZERO
	func ground(_x: float, _y: float) -> float: return 0.0

# In a battle -----------------------------------------------------------------

func fresh() -> void:
	d = ELAllodsDuel.new()
	if not d.start(p, 3, {"players": [p.choice("D01", 5), p.choice("D07", 5)], "first_side": 0}): push_error(d.error)
	for h: Dictionary in d.heroes:
		h.mana = 60
		h.channels = 60
	game.demo = false
	game.mode_select.select(0)
	game.hot_side = -1
	game.hot_pending = false
	game._hide_front_menu()
	game._start(p.id, d.setup, d)
	game.settings.values.auto_camera = false
	game.settings.values.hide_cast = false
	game.settings.values.hide_motion = false
	for i in 4: await tick()

func tick() -> void:
	# The computer's side never moves on its own here.
	game.ai_clock = -1000.0
	await process_frame

func spawn(side: int, code: String) -> int:
	var id := d.next_id
	d._summon(side, code)
	d.creatures[id].sick = false
	return id

func settled() -> bool:
	return (not game._cast_busy() and not game._shown_held() and game._arrivals.is_empty() and game._effect_cast.is_empty()
		and game._battle_cues.is_empty())

func settle() -> void:
	for i in 600:
		await tick()
		if i > 4 and settled(): return
	want("presentation settles", false)

func stage() -> ELAllodsParticles:
	return game.effects._islands

## Children that belong to nothing running or lasting.
func strays() -> int:
	var on := stage()
	if on == null: return 0
	var known := 0
	for look: Dictionary in on.looks.values(): known += look.items.size()
	var alive := 0
	for child: Node in on.get_children():
		if not child.is_queued_for_deletion(): alive += 1
	return alive - known

var first := -1
var second := -1
var target := -1
var other := -1

## A board where `code` has something to do, up to its phase.
func table(code: String) -> int:
	await fresh()
	var base := FX.base(code)
	first = spawn(0, "IC07")
	second = spawn(0, "IC26")
	target = spawn(1, "IC07" if base == "IS02" else "IC12")
	other = spawn(1, "IC07" if base == "IS02" else "IC14")
	for h: Dictionary in d.heroes: h.grave = ["IC01", "IC08", "IC03"]
	d.heroes[0].health -= 6
	d.creatures[second].resting = true
	if base == "IS15":
		d.creatures[other].resting = true
		d.creatures[target].resting = ELAllodsRunes.is_version(code)
	if base == "IS06" and ELAllodsRunes.is_version(code): d.creatures[first].sick = true
	if base in ["IS18", "IS19", "IS20"]:
		d._enchant("IE09", 1, first, ELCatalog.rule(p, "IE09"))
		d._enchant("IE07", 1, target, ELCatalog.rule(p, "IE07"))
		if ELAllodsRunes.is_version(code): d._enchant("IE07", 1, other, ELCatalog.rule(p, "IE07"))
		d._enchant("IE11", 1, 0, ELCatalog.rule(p, "IE11"))
	if not d.phase_allows(code):
		d.toggle_attack(first)
		if base in ["IS05", "IS07"] and code != "IS05+AR":
			d.creatures[second].resting = false
			d.toggle_attack(second)
		d.end_phase()
	await settle()
	for h: Dictionary in d.heroes:
		while not h.hand.is_empty(): d._take_card(h.id, 0)
	var side := d.active_side()
	d._give_card(side, code)
	return side

func move(code: String, side: int) -> Dictionary:
	var actions := d.island_commands(0).filter(func(line: Dictionary) -> bool: return line.card == code)
	if actions.is_empty(): return {}
	for line: Dictionary in actions:
		if int(line.get("target", -1)) == (target if side == 0 else first): return line
	return actions[0]

## What the screen shows of everyone's wounds.
func wounds() -> Dictionary:
	var shown := {}
	for id: int in game.models:
		if id < 2: shown[id] = -game.shown_health(id)
		elif game.models[id].get_meta("dying", false): shown[id] = 1000
		else: shown[id] = game.shown_damage(id)
	return shown

func worse(before: Dictionary) -> bool:
	var now := wounds()
	for id: int in before:
		# What the caster paid himself shows as he casts.
		if id == payer: continue
		if not now.has(id) or now[id] > before[id]: return true
	return false

## The hero who casts with Economy, or -1.
var payer := -1

## The part a hero's spells leave from.
func _hand(side: int) -> String:
	var rig: String = ELAllodsProfile.Looks.ACTORS[p.models[game.models[side].template]].model
	return ELAllodsParticles.MUZZLES.get(rig, ["rh3"])[0]

func _cast(code: String, skip: bool) -> void:
	var side: int = await table(code)
	var action := move(code, side)
	want(code + " can be cast " + (d.version_error(0, code) if action.is_empty() else ""), not action.is_empty())
	if action.is_empty(): return
	var effects: Array = FX.cast(code)
	var shot := FX.arrival(code)
	var summon := d.is_summon(code)
	var before := wounds()
	payer = side if ELAllodsRunes.kind(code) == "IREN" else -1
	var harm := []
	var note := func(event: Dictionary) -> void:
		if event.get("kind") in ["damage", "exile"] and int(event.get("target", -1)) != side: harm.append(event.kind)
	d.event.connect(note)
	want(code + " resolves", ELCombatSearch.apply(d, action))
	var hurt := not harm.is_empty()
	# A banished figure stands in the curse for a moment before it goes.
	var late := 0.45 if harm.has("exile") else 0.1
	var landed := -1.0
	var showed := -1.0
	var left := Vector3.INF
	var began: float = game.elapsed
	if skip:
		for i in 28 if not summon else 90:
			await tick()
			if summon and stage() != null and not stage().runs.is_empty(): break
		game._skip_battle_presentation(true)
		want(code + " skipped, its results show", worse(before))
		want(code + " skipped, no effect runs", stage() == null or stage().runs.is_empty())
		await tick()
		want(code + " skipped, no node stays", strays(), 0)
		await settle()
		want(code + " after a skip nothing runs", stage() == null or stage().runs.is_empty())
		return
	for i in 900:
		await tick()
		var on := stage()
		if on != null and not summon:
			for run in on.runs:
				if left == Vector3.INF and run.left != Vector3.INF:
					left = run.left
					var hand := INF
					var node: MeshInstance3D = game.models[side].parts[_hand(side)]
					for point: Vector3 in node.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]: hand = minf(hand, (node.global_transform * point).distance_to(left))
					want(code + " leaves the caster's hand", hand < 0.15 * on.unit, true)
					if "--hands" in args: print("HAND ", code, " %.2f" % hand)
		if on != null and landed < 0.0:
			for one: Dictionary in on.landed_at:
				if one.name == (shot if summon else effects[0]): landed = game.elapsed
		if showed < 0.0 and worse(before): showed = game.elapsed
		if i > 20 and settled() and (on == null or on.runs.is_empty()): break
	if "--times" in args and hurt: print("TIME ", code, " lands %.3f shows %.3f" % [landed - began, showed - began])
	if hurt and (not summon or not shot.is_empty()):
		want(code + " lands", landed >= 0.0)
		want(code + " hurts as it lands (%.2f, %.2f)" % [landed - began, showed - began], showed >= landed - 0.05 and showed <= landed + late)
	if not summon and FX.is_ei(effects[0]):
		want(code + " played", game.effects.requested.has(effects[0]))
		want(code + " is heard", game.battle_audio.requested.has(FX.sound_path(FX.FX[effects[0]].cast)))
		if not CARRIED.has(FX.base(code)): want(code + " stock effect stays away", FX.CAST[FX.base(code)].any(func(cue: String) -> bool: return game.effects.requested.has(cue)), false)
	want(code + " ends", stage() == null or stage().runs.is_empty())
	await tick()
	want(code + " leaves no node", strays(), 0)

## Mean square of a sound over each tenth of a second, at its level in a battle.
func _tenths(path: String, decibels := 0.0) -> PackedFloat32Array:
	var sound := ELAudio.sound(p, path)
	var result := PackedFloat32Array()
	if sound == null: return result
	var step := 2 * (2 if sound.stereo else 1)
	var width := sound.mix_rate / 10
	for from in range(0, sound.data.size() / step, width):
		var sum := 0.0
		for i in range(from, mini(from + width, sound.data.size() / step)): sum += pow(sound.data.decode_s16(i * step) / 32768.0, 2.0)
		result.append(sum / width * db_to_linear(decibels) * db_to_linear(decibels))
	return result

## The Allods arrive in an effect of their own, in the time, the length and the
## loudness of the host's four, and in the same one for a wisp and a troll.
func _summons() -> void:
	var spec: Dictionary = FX.FX[FX.SUMMON]
	var table: Script = ELCombatEffects.Table
	var longest := 0
	var loudest := 0.0
	var quietest := 1.0
	for color: String in ["Red", "Green", "Blue", "Black"]:
		var host_own: String = table.summon_effect(p.id, color)
		want(color + " keeps its summon", host_own, color + "Summon")
		longest = maxi(longest, ELCombatEffects.fx_frames(p, host_own))
		var peak := sqrt(Array(_tenths(game.battle_audio.effect_sound(host_own))).max())
		loudest = maxf(loudest, peak)
		quietest = minf(quietest, peak)
	want("the summon is no longer than the host's", spec.frames <= longest)
	var mix := _tenths(FX.sound_path(spec.cast), FX.level(spec.cast))
	var low := _tenths(FX.sound_path(spec.land), FX.level(spec.land))
	want("the summon has both sounds", not mix.is_empty() and not low.is_empty())
	for i in low.size():
		var at := i + roundi(int(spec.hit) * STEP * 10.0)
		if at < mix.size(): mix[at] += low[i]
	var peak := sqrt(Array(mix).max())
	want("the summon is as loud as the host's (%.3f in %.3f to %.3f)" % [peak, quietest, loudest], peak >= quietest and peak <= loudest)
	for card: String in p.definitions:
		if p.definitions[card].type != "Creature": continue
		want(card + " has the Allods summon", table.card_effects(p, card), [FX.SUMMON])
		want(card + " appears on its cue", is_equal_approx(ELCombatEffects.summon_delay(p, card), int(spec.hit) * STEP))
	# One of the host's own, called by the same hero, and three sizes of EI's.
	var native := ""
	for card: String in p.table("CombatSpells"):
		var row: Dictionary = p.table("CombatSpells")[card]
		if native.is_empty() and row.get("Class", "") == "Creature" and row.get("Color", "") == "Green" and p.table("CombatCreatures").has(card): native = card
	for card: String in ["IC02", "IC21", "IC27", native]:
		await fresh()
		game.effects.requested.clear()
		game.battle_audio.requested.clear()
		var id := spawn(1 if card == "IC21" else 0, card)
		var began := -1.0
		var stood := -1.0
		var ended := -1.0
		var struck := -1.0
		var strokes := {}
		var crackles := {}
		for i in 150:
			await tick()
			if began < 0.0 and game.effects.requested.any(func(effect: String) -> bool: return effect.ends_with("ummon")): began = game.elapsed
			if stood < 0.0 and game.models.has(id) and game.models[id].visible: stood = game.elapsed
			var on := stage()
			if on == null or on.runs.is_empty():
				if began >= 0.0 and ended < 0.0: ended = game.elapsed
				continue
			for item in on.runs[0].items:
				if item.bolt == null: continue
				struck = game.elapsed
				var steep: bool = item.bolt.a.z - item.bolt.b.z > float(FX.FX[FX.SUMMON].sky) * 0.9
				(strokes if steep else crackles)[item.get_instance_id()] = Vector2(item.centre.x - game.models[id].global_position.x, item.centre.z - game.models[id].global_position.z).length()
		if card == native:
			want(card + " keeps its colour's summon", game.effects.requested.has("GreenSummon") and not game.effects.requested.has(FX.SUMMON))
			continue
		want(card + " arrives in the Allods summon", game.effects.requested.count(FX.SUMMON), 1)
		want(card + " stands there on the cue (%.2f)" % (stood - began), absf(stood - began - int(spec.hit) * STEP) <= 0.07)
		want(card + " is struck in time (%.2f)" % (struck - began), struck > stood and struck - began <= int(spec.frames) * STEP + 0.07)
		want(card + " summon leaves only stars for a moment (%.2f)" % (ended - began), ended > struck and ended - began <= int(spec.frames) * STEP + 0.4)
		want(card + " is struck three times, after some crackling (%d)" % crackles.size(), strokes.size() == 3 and crackles.size() >= 2)
		want(card + " stands where the lightning struck", strokes.values().all(func(away: float) -> bool: return away < 0.1))
		for slot: String in ["cast", "land"]: want(card + " is heard, " + slot, game.battle_audio.requested.has(FX.sound_path(spec[slot])))
		want(card + " without the host's sound", game.battle_audio.requested.has(game.battle_audio.effect_sound(table.summon_effect(p.id, ""))), false)
		want(card + " summon leaves no node", strays(), 0)
	parts += 1

## Cards whose rules bring an effect of the host with them: a draw, a rune.
const CARRIED := ["IS11", "IS14", "IS20", "IE17", "IL08", "IL09", "IL10"]

func _triggers() -> void:
	for card: String in ["IE15", "IE14", "IC15", "IE03"]:
		await table("IS01")
		var victim := 1 if card == "IE03" else target
		var before := wounds()
		stage_reset()
		d._trigger_damage(card, victim, 1, first if card == "IE03" else -1)
		var landed := -1.0
		var showed := -1.0
		for i in 90:
			await tick()
			if landed < 0.0 and stage() != null and not stage().landed_at.is_empty(): landed = game.elapsed
			if showed < 0.0 and worse(before): showed = game.elapsed
		want(card + " trigger lands", landed >= 0.0)
		want(card + " trigger hurts as it lands", absf(showed - landed) <= 0.12)
		want(card + " trigger leaves no node", strays(), 0)
	# The Banshee's own bolt, and the Crossbow's in defence.
	for card: String in ["IC20", "IE08"]:
		await table("IS01")
		var shooter := spawn(0, "IC20")
		if card == "IE08": shooter = target
		var victim := first if card == "IE08" else target
		await settle()
		d.toggle_attack(first)
		if card == "IE08":
			d._enchant("IE08", 1, shooter, ELCatalog.rule(p, "IE08"))
			d.end_phase()
		await settle()
		stage_reset()
		stage().started.clear()
		var before := wounds()
		want(card + " shoots", d.use_ability(shooter, "island_bow" if card == "IE08" else "island_bolt", victim))
		var landed := -1.0
		var showed := -1.0
		for i in 150:
			await tick()
			if landed < 0.0 and stage() != null and not stage().landed_at.is_empty(): landed = game.elapsed
			if showed < 0.0 and worse(before): showed = game.elapsed
		want(card + " shot is EI's own", stage().started, [FX.ABILITIES_EI[card][0][0]])
		want(card + " shot lands", landed >= 0.0)
		want(card + " shot hurts as it lands (%.2f, %.2f)" % [landed, showed], absf(showed - landed) <= 0.12)
		want(card + " shot leaves no node", strays(), 0)
	# Deaths leave something of their own, once.
	for card: String in FX.DEATHS_EI:
		var dying := spawn(1, card)
		await settle()
		game._show_hit({"kind": "death", "target": dying})
		await tick()
		want(card + " leaves its mark", game.effects.requested.back(), FX.DEATHS_EI[card])
		for i in 60: await tick()
		want(card + " mark ends", strays(), 0)
	parts += 1

func stage_reset() -> void:
	if stage() != null: stage().landed_at.clear()

## A lasting look goes where its figure goes: on foot, in a leap, on wings.
func _follow() -> void:
	for pair: Array in [["IC10", "IE11"], ["IC12", "IE06"], ["IC12", "IE12"], ["IC08", "IE12"], ["IC15", "IE12"], ["IC18", "IE16"], ["IC23", "IE13"], ["IC20", "IE12"]]:
		await fresh()
		var one := spawn(0, pair[0])
		await settle()
		d._enchant(pair[1], 0, one, ELCatalog.rule(p, pair[1]))
		for i in 60: await tick()
		# It arrived crouched. What wraps it must have grown with it.
		if pair[1] == "IE12":
			# Over some wing beats: one frame says little about a flyer.
			var off := 0.0
			for i in 180:
				await tick()
				var stands := reach_of(game.models[one])
				var ward: Variant = stage().looks["%d|antimagic" % one].items[0]
				off += (ward.centre.y + ward.node.position.y - stands.get_center().y) / stands.size.y / 180.0
			want("%s stands in the middle of its ward (%.2f)" % [pair[0], off], absf(off) < 0.2)
		d.toggle_attack(one)
		d.end_phase()
		d.end_phase()
		var worst := 0.0
		# How far it shifts up and down against the trunk.
		var above := -INF
		var below := INF
		var steps := 0
		for i in 600:
			await tick()
			if not game.models.has(one) or steps > 60: break
			if not game.melee.moving(one): continue
			steps += 1
			var model: ELModel = game.models[one]
			var box := reach_of(model)
			for key: String in stage().looks:
				if not key.begins_with("%d|" % one): continue
				for item: Variant in stage().looks[key].items:
					if item.emitter.parts.is_empty(): continue
					var at: Vector3 = item.centre + item.node.position
					worst = maxf(worst, at.distance_to(at.clamp(box.position, box.end)))
					var over: float = at.y - model.parts["bd"].global_position.y
					above = maxf(above, over)
					below = minf(below, over)
		want("%s runs" % pair[0], steps > 20)
		want("%s keeps %s on it (%.2f)" % [pair[0], pair[1], worst], worst < 0.35)
		if pair[1] == "IE12": want("%s has a steady ward (%.2f)" % [pair[0], above - below], above - below < 0.6)
	parts += 1

## Where a figure is now, without its weapon.
func reach_of(model: ELModel) -> AABB:
	var box := AABB()
	for part: String in model.parts:
		if model.parts[part].mesh == null or "." in part or part in ELModel.EFFECT_ANCHORS: continue
		var bounds: AABB = model.parts[part].global_transform * model.posed_part_bounds(part)
		box = box.merge(bounds) if box.has_volume() else bounds
	return box

func _lasting() -> void:
	await table("IS01")
	for card: String in FX.LOOKS_BY_CARD:
		if not p.definitions.has(card): continue
		var holder := 0 if card in ["IE14", "IE15"] else (1 if card == "IE11" else first)
		d._enchant(card, 0, holder, ELCatalog.rule(p, card))
	await settle()
	for i in 20: await tick()
	for card: String in FX.LOOKS_BY_CARD:
		if not p.definitions.has(card): continue
		var holder := 0 if card in ["IE14", "IE15"] else (1 if card == "IE11" else first)
		want(card + " stays on its figure", stage().looks.has("%d|%s" % [holder, FX.LOOKS_BY_CARD[card]]))
	want("lasting looks are all there is", strays(), 0)
	var held: int = stage().looks.size()
	game._skip_battle_presentation(true)
	want("Space leaves lasting looks", stage().looks.size(), held)
	var most := 0
	for look: Dictionary in stage().looks.values():
		for item: Variant in look.items:
			if item.emitter != null: most += item.emitter.parts.size()
	want("lasting looks stay small (%d)" % most, most < 900)
	d._temporary(first, 0, 0, ["Elusive"], 0)
	for i in 40: await tick()
	want("an invisible figure is translucent", is_equal_approx(stage()._veils.get(game.models[first].get_instance_id(), 1.0), FX.VEILED))
	d.creatures[first].temporary.clear()
	for id: int in [0, 1, first]: d.entity(id).enchantments.clear()
	game._sync_shown()
	for i in 90: await tick()
	want("looks go with their enchantments", stage().looks.is_empty() and stage().fading.is_empty())
	want("and the figure is solid again", stage()._veils.is_empty())
	want("nothing stays", stage().get_child_count(), 0)
	parts += 1

## Tka Rik's staff never reaches and EI's casters carry nothing that hits: the
## spell leaves on the hit frame and the damage shows as it lands, whether he
## attacks, blocks or meets the hero.
func _blows() -> void:
	for role: String in ["attacks", "blocks", "strikes the hero", "is skipped"]: await _blow("IC29", role)
	for card: String in FX.BLOWS_EI:
		if card != "IC29": await _blow(card, "attacks")
	await _blow("IC09", "is skipped")
	# A weapon that does hit keeps its lunge and has EI's own sound.
	await _blow("IC12", "attacks")
	_idles()
	parts += 1

func _blow(card: String, role: String) -> void:
	var spell: String = FX.BLOWS_EI.get(card, "")
	await fresh()
	var rick := spawn(1 if role == "blocks" else 0, card)
	var foe := spawn(0 if role == "blocks" else 1, "IC07")
	if role == "strikes the hero": d.creatures.erase(foe)
	await settle()
	stage_reset()
	if stage() != null: stage().started.clear()
	game.battle_audio.requested.clear()
	var before := wounds()
	var hurt := 1 if role == "strikes the hero" else foe
	d.toggle_attack(foe if role == "blocks" else rick)
	d.end_phase()
	# Nobody here can block a flyer: it goes for the hero.
	if role in ["attacks", "is skipped"] and not d.assign_block(foe, rick): hurt = 1
	if role == "blocks": want(card + " blocks", d.assign_block(rick, foe))
	d.end_phase()
	var left := -1.0
	var landed := -1.0
	var showed := -1.0
	var leant := false
	for i in 900:
		await tick()
		var on := stage()
		if game.models.has(rick) and game.models[rick].lunge != Vector3.ZERO: leant = true
		if left < 0.0 and on != null and on.started.has(spell):
			left = game.elapsed
			if role == "is skipped": game._skip_battle_presentation(true)
		if landed < 0.0 and on != null and on.landed_at.any(func(one: Dictionary) -> bool: return one.name == spell): landed = game.elapsed
		if showed < 0.0 and (not wounds().has(hurt) or wounds()[hurt] > before[hurt]): showed = game.elapsed
		if i > 30 and not game._melee_busy() and settled(): break
	if spell.is_empty():
		want(card + " strikes with its own weapon", game.battle_audio.requested.has(FX.sound_path("weapons/slash/leather/1")))
		want(card + " steps in", leant)
		return
	want(card + " " + role + " with its spell", left >= 0.0)
	if card not in FX.STABS: want(card + " stands as it casts", leant, false)
	if role != "is skipped":
		want(card + " " + role + ", hurt as it lands (%.2f, %.2f, %.2f)" % [left, landed, showed], landed > left and absf(showed - landed) <= 0.12)
	want(card + " " + role + ", one spell a blow", stage().started.count(spell), 1)
	for i in 60: await tick()
	want(card + " " + role + ", no node stays", strays(), 0)

## Effects switched off, a battle left in mid-flight and the next one.
func _bounds() -> void:
	var side: int = await table("IS04")
	game.effects.set_enabled(false)
	var before := wounds()
	want("switched off, a spell is cast", ELCombatSearch.apply(d, move("IS04", side)))
	d._enchant("IE15", 0, 0, ELCatalog.rule(p, "IE15"))
	var most := 0
	for i in 90:
		await tick()
		if stage() != null: most = maxi(most, stage().get_child_count())
	want("switched off, nothing is drawn", most, 0)
	want("switched off, wounds still show", worse(before))
	side = await table("IS04")
	for card: String in ["IE14", "IE15"]: d._enchant(card, 0, 0, ELCatalog.rule(p, card))
	d._enchant("IE16", 0, first, ELCatalog.rule(p, "IE16"))
	await settle()
	for i in 10: await tick()
	want("looks stand before leaving", stage().looks.size(), 3)
	want("a spell is cast before leaving", ELCombatSearch.apply(d, move("IS04", side)))
	for i in 120:
		await tick()
		if stage().runs.any(func(run: Variant) -> bool: return run.name == "ei:fireball"): break
	var old := stage()
	want("a fireball flies as the battle is left", old.runs.is_empty(), false)
	game.demo = true
	game._start(edition, {})
	for i in 3: await tick()
	want("its effects went with it", is_instance_valid(old), false)
	want("a native battle has none", game.effects._islands == null and not game.profile is ELAllodsProfile)
	want("nor its sounds", game.battle_audio.voices.any(func(voice: AudioStreamPlayer) -> bool: return voice.playing and String(voice.get_meta("path", "")).begins_with("@allods")), false)
	for i in 20: await tick()
	want("a native battle stays so", game.effects._islands == null)
	await table("IS01")
	d._enchant("IE15", 0, 0, ELCatalog.rule(p, "IE15"))
	await settle()
	for i in 10: await tick()
	want("the next battle has its own", stage() != null and stage().profile == p and stage().unit == p.field_scale and stage().looks.size() == 1)
	parts += 1

# Pictures --------------------------------------------------------------------

func _sheets() -> void:
	var folder := option("images")
	DirAccess.make_dir_recursive_absolute(folder)
	var cards := Array(option("cards").split(",", false))
	if cards.is_empty(): cards = FX.CAST_EI.keys() + FX.ARRIVALS_EI.keys() + ["IC11"]
	for card: String in cards:
		if not p.definitions.has(card): continue
		var side: int = await table(card)
		var action := move(card, side)
		if action.is_empty() or not ELCombatSearch.apply(d, action): continue
		if d.is_summon(card):
			for i in 300:
				await tick()
				if (stage() != null and not stage().runs.is_empty()) or ("--stock" in args and game._arrivals.is_empty()): break
		else:
			for i in maxi(0, roundi(float(game._effect_cast.get("release", 0.0)) * 30.0) - 4): await tick()
		var shots: Array[Image] = []
		for k in 12:
			await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			var size := Vector2(image.get_size())
			image = image.get_region(Rect2i(size * Vector2(0.26, 0.15), size * Vector2(0.5, 0.666)))
			image.resize(480, 360, Image.INTERPOLATE_LANCZOS)
			shots.append(image)
			for i in 4: await tick()
		var sheet := Image.create_empty(1920, 1080, false, shots[0].get_format())
		for k in shots.size(): sheet.blit_rect(shots[k], Rect2i(0, 0, 480, 360), Vector2i((k % 4) * 480, (k / 4) * 360))
		want(card + " sheet", sheet.save_png(folder.path_join("%s-%s%s.png" % [edition, card, "-stock" if "--stock" in args else ""])), OK)
