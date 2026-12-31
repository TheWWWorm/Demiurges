class_name ELGlowLights
extends Node3D
## Light from glowing effects in the ordinary picture (the "spell_light"
## preference, a remake addition after Cursed Lands' spell lighting): the
## brightest glowing patches of the particle systems and effect models now
## showing each get a pooled lamp, so a fireball, an aura or a wall of fire
## lights the figures and scenery near it. The effects' own authored point
## lights are untouched. One spell lamp may cast a shadow, and in a battle
## every glowing weapon's lamp does. Path tracing traces the same glow
## itself, so these stay dark while it runs.

## Most lamps lit at once (the Compatibility renderer lights a surface with
## at most eight lamps, authored ones included).
const LIMIT := 6
## Patches this close together share one lamp: a dense effect is one source
## of light, not a floodlight of six.
const MERGE := 2.5
## The most energy a lamp gives, and how fast it gets there with the summed
## colour of its patches (energy = limit * (1 - exp(-colour * rise))): a faint
## aura gives a little light, a fireball most of the limit, and no effect
## bleaches the ground however dense it is.
const ENERGY_LIMIT := 0.9
## A passing spell (and a hero's cast) may give more: held to the standing
## fires' limit, a bolt or a cast hardly showed on the ground beside it.
const SPELL_ENERGY_LIMIT := 1.5
## A spell's own lamp goes further still. At SPELL_ENERGY_LIMIT it matched a
## glowing weapon's: two staffs beside the cast filled its shadow in, and the
## figures threw none from it.
const CAST_ENERGY_LIMIT := 3.5
const ENERGY_RISE := 0.2
## A lamp's reach: this, plus three times the patch's own extent. Two units
## are a metre, so a fire lights the ground a few metres around it.
const REACH := 8.0
## A spell's own lamp reaches further: at REACH a lightning bolt lit the
## creature it struck and hardly the hero beside it.
const SPELL_REACH := 14.0
## The brightest spell lamp casts a shadow, so a figure standing in front of
## a wall of fire throws one. The other spell and standing-fire lamps do not
## (a glowing weapon's lamp casts its own, see FIGURE_SHADOW_BLUR): a dozen
## shadow maps a frame would cost more than the picture gains, and the light of a dense effect comes
## from every side of it anyway. Measured on a 3090 Ti at 720p, through a
## fire wave in a dark arena, the one shadow costs about 0.05 ms a frame in
## Forward+; a device that cannot afford that has no spell light at all, as
## ELHardwareCheck turns the preference off below its full budget.
const SHADOW_LAMPS := 1
## A figure's own glowing particles (a Kinet hero's blade, which glows the
## whole battle) light only this share of what a spell would. At full
## strength and casting from one lamp at the chest, it stood inside the figure:
## it threw the wings' shadow across the hero's own body and the ground,
## jumping as the clip changed, and it lifted the snow of the Kinet arenas
## past the bloom threshold, so the hero stood in a white haze.
## Held to a quarter at half the reach, a Chaot hero's glowing axe lit
## nothing round it, and the hero stood black in a dark arena with a bright
## blue blade: the weapon's own light (kind 1) gives WEAPON_SHARE at
## WEAPON_REACH, with its own shadow (FIGURE_SHADOW_BLUR), and the spread
## glow keeps the rest.
const ATTACHED_SHARE := 0.25
const ATTACHED_REACH := 0.5
const WEAPON_SHARE := 1.0
const WEAPON_REACH := 1.0
## The highlight a weapon's lamp leaves on metal, and the energy it may reach
## (a spell's limit: at the standing fires' it still hardly showed on plate).
const WEAPON_SPECULAR := 0.5

## The share and reach factor of a figure's light of `kind` (1 its weapon,
## 2 the glow spread over it).
static func figure_share(kind: int) -> float:
	return WEAPON_SHARE if kind == 1 else (AURA_SHARE if kind == 2 else ATTACHED_SHARE)

static func figure_reach(kind: int) -> float:
	return WEAPON_REACH if kind == 1 else ATTACHED_REACH
## The glow spread over a figure (the sparkles on a Kinet hero's wings): a
## soft light that keeps the wings lit from within, as the old lamp at the
## chest did, without its shadows or its hopping.
const AURA_SHARE := 0.35

## A glowing weapon's lamp casts a shadow, day and night alike, so the
## hero's own body, wings and shield and the figures beside it keep its light
## off the ground behind them, as the traced glow does; unshadowed, it lit a
## bright pool all round each hero. The weapon itself does not shadow its
## lamp (its part stands on one of FIGURE_LAYERS, which only its own lamp
## leaves out, see ELCombatEffects._anchor_glowing_weapons): the lamp stands
## on or in the blade, staff or fist, and that part hid half its view. The
## lamp is FIGURE_LIGHT_SIZE across (_split), so what does shadow it fades
## out a short way off. The aura lamp (kind 2) stays unshadowed: it
## stands among the feathers of the wings it lights, and with a shadow the
## wings darkened each other in patches.
## Godot's own bias (0.1) and normal bias (1.0) show no acne on the figures
## and keep the feet on their shadows. The softening comes from the lamp's
## size (FIGURE_LIGHT_SIZE), which a blur multiplies: a blur of 3 with it
## left no shadow at all and cost about 0.5 ms a lamp; at 1 the shadows show
## and, on a 3090 Ti at 1280x800 with two Chaot heroes' lamps casting, the
## frame costs about 0.2 ms more than point lamps with the old blur of 3.
## The bright disc a sized light put on every plate is its highlight, which
## the point twin carries instead (_split).
## Only the battle's lamps do this (figure_shadows); the map's do not.
const FIGURE_SHADOW_BIAS := 0.1
const FIGURE_SHADOW_NORMAL_BIAS := 1.0
const FIGURE_SHADOW_BLUR := 1.0
## How wide a glowing weapon's lamp is (two units are a metre). A point
## standing for the glow threw every part beside it out across the ground as
## a hard wedge to the end of the lamp's reach (a Kinet hero's legs, the
## body in front of Mirabel's orb); the traced glow, being wider than those
## parts are near, passes round them, and their shadows go soft and pale a
## short way out. A lamp this size does the same: the shadow stays dark
## only right behind the part that casts it, a short shadow at the feet.
## At 0.6 those shadows were gone altogether, and FIGURE_SHADOW_BLUR
## widens the softening again (at a blur of 3 even 0.15 left none).
const FIGURE_LIGHT_SIZE := 0.4
## A single shadow map cannot see light wrapping around the hero from
## the rest of the glow. Leave some fill even in fully occluded samples.
const FIGURE_SHADOW_OPACITY := 0.65
## Traced figure lamps fall off as 1/d (pt_hook_falloff). The gentler
## spell falloff keeps even a sliver of shadow visible across the board.
const FIGURE_FALLOFF := 1.0
## The share of a weapon lamp's energy its point twin gives (_split).
const GLINT_SHARE := 0.05
## The render layers of glowing weapons (9 to 16), one each: a figure's own
## weapon lamp takes no shadow from its layer, every other lamp does. The
## battle's other layers: 1 the scene, 2 hidden labels, 17 the map's
## reflections, 18 the spell's own figure (SPELL_SOURCE_LAYER), 20 lit
## additive effects.
const FIGURE_LAYERS: Array[int] = [1 << 8, 1 << 9, 1 << 10, 1 << 11, 1 << 12, 1 << 13, 1 << 14, 1 << 15]
const ALL_LAYERS := 0xFFFFFFFF
## The figure a spell's glow stands in (the caster wrapped in its casting
## light, a creature in its blessing) takes no shadow from the spell's
## shadowing lamp: ELCombatEffects moves that figure's parts to this layer,
## which the lamp leaves out. The lamp hangs SPELL_LAMP_HEIGHT up, and a
## second-game hero reaches higher than that: its own wings and body, right
## at the lamp, threw hard wedges across the whole arena, as long as the
## lamp's reach, where the traced glow, all round the figure, casts none.
## The other figures still shadow it, and the figure still shadows every
## other light.
const SPELL_SOURCE_LAYER := 1 << 17
## A spell lamp's shadow settings (Godot's own), restored when a figure's
## lamp is recycled for a spell.
const SPELL_SHADOW := [0.1, 1.0, 1.0]
var figure_shadows := false
## Further layers the shadowing spell lamp leaves out: the weapon layer
## (FIGURE_LAYERS) of the figure its glow stands in, set by ELCombatEffects.
var spell_source_layers := 0

## Whether a lamp may cast one. The Compatibility renderer draws the glowing
## sprites beside a shadowing omni light as opaque white squares, and a
## shadow costs twelve times there what it does in Forward+, so its lamps
## light without casting. Spell light itself works in both.
static func shadows_available() -> bool:
	return RenderingServer.get_current_rendering_method() != "gl_compatibility"
## Lamps fall off gently (Godot's inverse-distance power), so the ground a
## low effect touches does not burn out.
const FALLOFF := 0.35
## Sudden changes are spread over about this long (seconds): the glowing
## patches of a particle system regroup from frame to frame.
const SMOOTHING := 0.08
## Beyond two units a source without an identity starts a new lamp. A
## known figure can jump that far on a slow frame or when skipping a fight.
const MATCH_DISTANCE_SQUARED := 4.0
## A figure's lamp fades this slowly (seconds) when its glow is gone, and
## keeps its place among the LIMIT meanwhile: a Kinet hero's wing sparkles
## leave a gap of a few frames each time the idle clip starts over, and the
## lamp went out and came back with it.
const FIGURE_FADE := 0.5
## An unlit figure must be this much brighter to take a continuing
## figure's lamp. Even the idle glow of identical Fingus varies slightly
## as their particles regroup. Reassigning the last lamp on each crossing
## extinguished one figure's light and restarted another's fade-in.
const FIGURE_SWITCH_RATIO := 1.1

## A continuing spell keeps its shadow unless another lamp is substantially
## brighter, and only after holding it SHADOW_HOLD seconds. Small particle
## flickers must not trade the shadow every frame: at a quarter brighter
## and no hold, a battle's shadow hopped from lamp to lamp a few dozen
## times, each time swinging every figure's shadow round at once.
const SHADOW_SWITCH_RATIO := 1.6
const SHADOW_HOLD := 0.75
## A shadow handed on fades out over this long (seconds) and the next fades
## in, rather than the figures' shadows snapping to a new direction.
const SHADOW_FADE := 0.2
## Spell lamps hang at least this high over `floor_height` (two units are a
## metre). A spell's glowing patches sit at a figure's waist or lower, often
## inside it: a lamp there, below the top of the figure beside it, threw that
## figure's shadow out to the end of its reach, across half the ring. Just
## over a figure's head, a figure beside the spell throws a shadow about as
## long as it is tall. Hung higher (6), the shadow fell under the figure and
## hid from the overhead camera.
const SPELL_LAMP_HEIGHT := 4.5
## A spell lamp eases to where its glow now stands over this long (seconds):
## its patches regroup as the sparks come and go, and the lamp followed them
## up to a metre in one frame, dragging the shadow with it.
const SPELL_SETTLING := 0.3

## The ground the spell lamps hang over (the battle arena's, set by
## ELCombatEffects); NAN leaves them where their glow is.
var floor_height := NAN
var _pool: Array[OmniLight3D] = []
var _shadow_lamp: OmniLight3D
## The lamp that should cast next, while _shadow_lamp's shadow fades out.
var _shadow_next: OmniLight3D
var _shadow_held := 0.0

## Match before cutting to the budget. A continuing figure gets preference
## only in the ranking, never more energy or priority over a spell. Leave
## every lamp without a selected match in `free` for reuse or fading.
func _choose(sources: Array, free: Array[OmniLight3D]) -> Array[Dictionary]:
	var held := 0
	for lamp: OmniLight3D in free:
		if lamp.visible and lamp.get_meta(&"figure", false): held += 1
	var figures := 0
	var spells := 0
	var choices: Array[Dictionary] = []
	for source: Array in merged(sources):
		var rank := _rank(source)
		if rank == 1: figures += 1
		elif rank == 0: spells += 1
		var nearest: OmniLight3D = null
		var at := _hung(source)
		# Late summons stand close enough to claim a neighbour's lamp by
		# proximity alone. Combat provides the model ID as well as the kind.
		var carrier := int(source[7]) if rank == 1 and source.size() > 7 else 0
		var distance := INF if carrier != 0 else MATCH_DISTANCE_SQUARED
		for candidate: OmniLight3D in free:
			if not candidate.visible or int(candidate.get_meta(&"source_rank", -1)) != rank: continue
			if rank == 1 and int(candidate.get_meta(&"figure_kind", 0)) != int(source[4]): continue
			if rank == 1 and int(candidate.get_meta(&"carrier", 0)) != carrier: continue
			var gap := candidate.global_position.distance_squared_to(at)
			if gap <= distance:
				nearest = candidate
				distance = gap
		var score: float = source[2].length_squared()
		if rank == 1 and nearest != null: score *= FIGURE_SWITCH_RATIO * FIGURE_SWITCH_RATIO
		choices.append({"source": source, "lamp": nearest, "rank": rank, "score": score, "carrier": carrier})
		if nearest != null: free.erase(nearest)
	# Spells first, then figures, then standing fires. Keep a fading figure
	# through short gaps only when that does not displace an incoming spell.
	choices.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.rank != b.rank: return a.rank < b.rank
		return a.score > b.score)
	var reserved := mini(maxi(0, held - figures), maxi(0, LIMIT - spells - figures))
	while choices.size() > LIMIT - reserved:
		var dropped: Dictionary = choices.pop_back()
		if dropped.lamp != null: free.append(dropped.lamp)
	return choices

## Shows `sources` ([[world centre, extent, summed linear colour, steady,
## attached], ...], as the effects' glow_sources give them), merged into
## lamps, brightest first up to LIMIT. A spell comes before the arena's own
## standing fires and the figures' own glow: their light is painted into the
## scenery already, or stands there all battle, while a spell's is the light
## the picture is missing, and they would otherwise take the whole budget in
## an arena ringed with braziers.
func show_sources(sources: Array, delta: float) -> void:
	var free: Array[OmniLight3D] = _pool.duplicate()
	var blend := 1.0 - exp(-delta / SMOOTHING) if delta > 0.0 else 1.0
	var slow := 1.0 - exp(-delta / FIGURE_FADE) if delta > 0.0 else 1.0
	var settle := 1.0 - exp(-delta / SPELL_SETTLING) if delta > 0.0 else 1.0
	var shadow_candidates: Array[OmniLight3D] = []
	for choice: Dictionary in _choose(sources, free):
		var source: Array = choice.source
		var attached := _attached(source)
		var colour: Vector3 = source[2]
		var peak := maxf(colour.x, maxf(colour.y, colour.z))
		var centre := _hung(source)
		var spell := not _steady(source)
		var lamp: OmniLight3D = choice.lamp
		var fresh := lamp == null
		if fresh:
			for candidate: OmniLight3D in free:
				if not candidate.visible:
					lamp = candidate
					break
			if lamp == null and _pool.size() < LIMIT:
				lamp = OmniLight3D.new()
				lamp.shadow_enabled = false
				lamp.light_specular = 0.0
				lamp.omni_attenuation = FALLOFF
				lamp.visible = false
				add_child(lamp)
				_pool.append(lamp)
			if lamp == null:
				# All slots exist: recycle an unmatched fading lamp, keeping a
				# figure's steady aura in preference to a departed spell or fire.
				for candidate: OmniLight3D in free:
					if lamp == null or _retire_before(candidate, lamp): lamp = candidate
			free.erase(lamp)
		var tint := colour / peak
		var wanted := Color(tint.x, tint.y, tint.z).linear_to_srgb()
		var weapon := attached and int(source[4]) == 1
		var energy := energy_limit(source) * (1.0 - exp(-peak * ENERGY_RISE))
		var reach := (REACH if _steady(source) else SPELL_REACH) + clampf(float(source[1]), 0.1, 3.0) * 3.0
		if attached:
			energy *= figure_share(int(source[4]))
			reach *= figure_reach(int(source[4]))
		# A weapon's light glints on the armour beside it. Armour is painted
		# as metal, which takes little diffuse light: lit without a highlight,
		# a Chaot warrior in plate stayed black beside her glowing mace.
		lamp.light_specular = WEAPON_SPECULAR if weapon else 0.0
		lamp.set_meta(&"figure", attached)
		lamp.set_meta(&"figure_kind", int(source[4]) if attached else 0)
		lamp.set_meta(&"source_rank", choice.rank)
		lamp.set_meta(&"carrier", choice.carrier)
		if fresh:
			# A recycled lamp belongs to a new source. Do not drag its old
			# colour/position or shadow across the intervening ground.
			if lamp == _shadow_lamp or lamp == _shadow_next:
				lamp.shadow_enabled = false
				if lamp == _shadow_lamp: _shadow_lamp = null
				if lamp == _shadow_next: _shadow_next = null
			lamp.global_position = centre
			lamp.light_color = wanted
			_set_energy(lamp, energy * blend)
			lamp.omni_range = reach
			lamp.visible = true
		else:
			# Keep one lamp on a fast weapon. Leaving a fading copy at each
			# previous pose lit the ground twice and displaced other figures.
			if choice.carrier != 0 and lamp.global_position.distance_squared_to(centre) > MATCH_DISTANCE_SQUARED:
				lamp.global_position = centre
			else:
				lamp.global_position = lamp.global_position.lerp(centre, settle if spell else blend)
			lamp.light_color = lamp.light_color.lerp(wanted, blend)
			_set_energy(lamp, lerpf(_energy(lamp), energy, blend))
			lamp.omni_range = lerpf(lamp.omni_range, reach, blend)
		# A weapon lamp casts once its figure has a layer of its own (the
		# seventh entry, see ELCombatEffects._anchor_glowing_weapons).
		var own_layer := int(source[6]) if source.size() > 6 else 0
		var casting := weapon and own_layer != 0 and figure_shadows and shadows_available()
		if casting:
			if lamp.shadow_caster_mask != ALL_LAYERS & ~own_layer:
				lamp.shadow_bias = FIGURE_SHADOW_BIAS
				lamp.shadow_normal_bias = FIGURE_SHADOW_NORMAL_BIAS
				lamp.shadow_blur = FIGURE_SHADOW_BLUR
				lamp.shadow_caster_mask = ALL_LAYERS & ~own_layer
			lamp.shadow_opacity = FIGURE_SHADOW_OPACITY
			lamp.omni_attenuation = FIGURE_FALLOFF
			lamp.shadow_enabled = true
			lamp.set_meta(&"weapon_shadow", true)
			_split(lamp, true)
		elif lamp.get_meta(&"weapon_shadow", false):
			_split(lamp, false)
			lamp.set_meta(&"weapon_shadow", false)
			lamp.shadow_enabled = false
			lamp.omni_attenuation = FALLOFF
			lamp.shadow_bias = SPELL_SHADOW[0]
			lamp.shadow_normal_bias = SPELL_SHADOW[1]
			lamp.shadow_blur = SPELL_SHADOW[2]
		if not casting: lamp.shadow_caster_mask = spell_mask()
		if spell: shadow_candidates.append(lamp)
	for lamp: OmniLight3D in free:
		if not lamp.visible: continue
		var figure: bool = lamp.get_meta(&"figure", false)
		_set_energy(lamp, lerpf(_energy(lamp), 0.0, slow if figure else blend))
		if _energy(lamp) < 0.01:
			lamp.visible = false
			lamp.shadow_enabled = false
			_split(lamp, false)
			lamp.set_meta(&"figure", false)
	_sync_shadows(shadow_candidates, delta)

## The most a source's lamp gives: a spell CAST_ENERGY_LIMIT, a glowing
## weapon SPELL_ENERGY_LIMIT, anything else standing ENERGY_LIMIT.
static func energy_limit(source: Array) -> float:
	if not _steady(source): return CAST_ENERGY_LIMIT
	return SPELL_ENERGY_LIMIT if _attached(source) and int(source[4]) == 1 else ENERGY_LIMIT


## A lamp's energy as the fading and matching see it: a split weapon lamp
## (_split) shares it with its glint twin.
static func _energy(lamp: OmniLight3D) -> float:
	return float(lamp.get_meta(&"energy", lamp.light_energy))

static func _set_energy(lamp: OmniLight3D, energy: float) -> void:
	lamp.set_meta(&"energy", energy)
	var twin: OmniLight3D = lamp.get_meta(&"twin") if lamp.has_meta(&"twin") else null
	var split := twin != null and twin.visible
	lamp.light_energy = energy * (1.0 - GLINT_SHARE) if split else energy
	if split: twin.light_energy = energy * GLINT_SHARE

## Splits a casting weapon lamp in two (or joins it back, `on` false). The
## lamp itself becomes the glow's broad light: FIGURE_LIGHT_SIZE across, so
## its shadows soften with distance as the traced glow's do, and without a
## highlight, which a light that size spreads into a white blot over the
## blade it stands in. A point twin at the same place keeps the weapon's
## glints on metal exactly as before: GLINT_SHARE of the energy, with the
## specular raised so its highlight is the whole lamp's at WEAPON_SPECULAR.
## Their light on the ground adds up to the single lamp's.
func _split(lamp: OmniLight3D, on: bool) -> void:
	var twin: OmniLight3D = lamp.get_meta(&"twin") if lamp.has_meta(&"twin") else null
	if on and twin == null:
		twin = OmniLight3D.new()
		twin.shadow_enabled = false
		twin.light_size = 0.0
		lamp.add_child(twin)
		lamp.set_meta(&"twin", twin)
	if twin == null: return
	var energy := _energy(lamp)
	twin.visible = on
	lamp.light_size = FIGURE_LIGHT_SIZE if on else 0.0
	if on:
		lamp.light_specular = 0.0
		twin.light_color = lamp.light_color
		twin.omni_range = lamp.omni_range
		twin.omni_attenuation = lamp.omni_attenuation
		twin.light_specular = WEAPON_SPECULAR / GLINT_SHARE
	_set_energy(lamp, energy)

## Where a source's lamp hangs: a spell's no lower than SPELL_LAMP_HEIGHT.
func _hung(source: Array) -> Vector3:
	var centre: Vector3 = source[0]
	if not _steady(source) and not is_nan(floor_height): centre.y = maxf(centre.y, floor_height + SPELL_LAMP_HEIGHT)
	return centre

static func _retire_before(a: OmniLight3D, b: OmniLight3D) -> bool:
	var a_figure: bool = a.get_meta(&"figure", false)
	var b_figure: bool = b.get_meta(&"figure", false)
	if a_figure != b_figure: return not a_figure
	return _energy(a) < _energy(b)

## One spell lamp casts (SHADOW_LAMPS); the weapons' lamps keep their own.
## A delta of 0 hands the shadow on at once.
func _sync_shadows(candidates: Array[OmniLight3D], delta := 0.0) -> void:
	var best: OmniLight3D = null
	if shadows_available() and SHADOW_LAMPS > 0:
		for lamp: OmniLight3D in candidates:
			if best == null or lamp.light_energy > best.light_energy: best = lamp
		var holding := _shadow_lamp if _shadow_next == null else _shadow_next
		if best != null and holding != null and candidates.has(holding):
			var settled := delta <= 0.0 or _shadow_held >= SHADOW_HOLD
			if not settled or best.light_energy <= holding.light_energy * SHADOW_SWITCH_RATIO: best = holding
	_shadow_held += delta
	if best != (_shadow_lamp if _shadow_next == null else _shadow_next): _shadow_held = 0.0
	var step := 1.0 if delta <= 0.0 else delta / SHADOW_FADE
	if best != _shadow_lamp and _shadow_lamp != null and _shadow_lamp.visible and _shadow_lamp.shadow_enabled:
		# Fade the current shadow out first; the next one waits.
		_shadow_next = best
		_shadow_lamp.shadow_opacity = maxf(_shadow_lamp.shadow_opacity - step, 0.0)
		if _shadow_lamp.shadow_opacity <= 0.0:
			_shadow_lamp.shadow_enabled = false
			_shadow_lamp = best
			_shadow_next = null
			if best != null:
				best.shadow_opacity = 0.0 if delta > 0.0 else 1.0
				best.shadow_enabled = true
	else:
		if best != _shadow_lamp and best != null:
			best.shadow_opacity = 0.0 if delta > 0.0 else 1.0
		_shadow_lamp = best
		_shadow_next = null
		if best != null:
			best.shadow_enabled = true
			best.shadow_opacity = minf(best.shadow_opacity + step, 1.0)
	for lamp: OmniLight3D in _pool:
		if lamp != _shadow_lamp and lamp.shadow_enabled and not lamp.get_meta(&"weapon_shadow", false): lamp.shadow_enabled = false

static func _rank(source: Array) -> int:
	if _attached(source): return 1
	return 2 if source.size() > 3 and source[3] else 0

static func _steady(source: Array) -> bool:
	return (source.size() > 3 and source[3]) or _attached(source)

static func _attached(source: Array) -> bool:
	return source.size() > 4 and int(source[4]) > 0

static func _merge_cell(p: Vector3, size: float) -> Vector2i:
	return Vector2i(floori(p.x / size), floori(p.z / size))

## Sources within MERGE of a brighter one joined to it (colours summed, the
## centre weighted by brightness, the wider extent kept), brightest first.
## A transient spell never merges into a standing fire: they have different
## priorities and shadow policies even when their patches overlap.
## A source may carry further entries (such as whether it is one of the
## arena's own standing lights); the joined source keeps the brightest one's.
## `spell_merge` is the distance a spell's own patches join at (path tracing
## keeps a wall of fire as many lights along its length, so a figure beside it
## stands in front of one and throws its shadow).
static func merged(sources: Array, spell_merge := MERGE) -> Array:
	var ordered := sources.duplicate()
	ordered.sort_custom(func(a: Array, b: Array) -> bool: return a[2].length_squared() > b[2].length_squared())
	var result := []
	var weights := PackedFloat32Array()
	# Most candidates on a large map are far apart. Keep the current
	# centres typed so the distance scan can skip reading the lamp rows.
	var centres := PackedVector3Array()
	# Index widely scattered patches only once a linear search becomes
	# costly. Use the map plane to prune, then test exact 3D distances.
	var cells: Dictionary[Vector2i, Array] = {}
	var cell_size := 4.0 * maxf(MERGE, absf(spell_merge))
	var indexed := false
	for source: Array in ordered:
		var colour: Vector3 = source[2]
		var weight := colour.x + colour.y + colour.z
		if weight <= 0.0 or maxf(colour.x, maxf(colour.y, colour.z)) <= 0.001: continue
		var match_index := -1
		var steady := _steady(source)
		var reach := MERGE if steady else spell_merge
		var reach_squared := reach * reach
		var at: Vector3 = source[0]
		# A figure's lights never merge, so no existing result can accept one.
		if not _attached(source):
			if not indexed and centres.size() >= 96 and ordered.size() >= 192:
				indexed = true
				for i in centres.size():
					cells.get_or_add(_merge_cell(centres[i], cell_size), []).append(i)
			if indexed:
				# A bucket's iteration order can change as a centre moves.
				# Keep the earliest eligible row across every touched cell.
				# Include boundary ties after float32 distance rounding.
				var r := absf(reach) * 1.000001
				var left := floori((at.x - r) / cell_size)
				var right := floori((at.x + r) / cell_size)
				for z in range(floori((at.z - r) / cell_size), floori((at.z + r) / cell_size) + 1):
					for x in range(left, right + 1):
						var key := Vector2i(x, z)
						if not cells.has(key): continue
						for i: int in cells[key]:
							if match_index >= 0 and i >= match_index: continue
							if centres[i].distance_squared_to(at) > reach_squared: continue
							if not _attached(result[i]) and _steady(result[i]) == steady: match_index = i
			else:
				for i in centres.size():
					if centres[i].distance_squared_to(at) > reach_squared: continue
					if _attached(result[i]) or _steady(result[i]) != steady: continue
					match_index = i
					break
		if match_index >= 0:
			var i := match_index
			var lamp: Array = result[i]
			var p := centres[i]
			var next := (p * weights[i] + at * weight) / (weights[i] + weight)
			if indexed:
				var old_cell := _merge_cell(p, cell_size)
				var new_cell := _merge_cell(next, cell_size)
				if new_cell != old_cell:
					cells[old_cell].erase(i)
					cells.get_or_add(new_cell, []).append(i)
			lamp[0] = next
			centres[i] = next
			lamp[1] = maxf(lamp[1], source[1])
			lamp[2] += colour
			weights[i] += weight
		else:
			if indexed: cells.get_or_add(_merge_cell(at, cell_size), []).append(result.size())
			var lamp := [source[0], source[1], colour]
			lamp.append_array(source.slice(3))
			result.append(lamp)
			weights.append(weight)
			centres.append(at)
	result.sort_custom(func(a: Array, b: Array) -> bool: return a[2].length_squared() > b[2].length_squared())
	return result

## Lamps lit now, for checks.
## The shadow mask of a spell lamp: every layer but the spell's own figure's.
func spell_mask() -> int:
	return ALL_LAYERS & ~SPELL_SOURCE_LAYER & ~spell_source_layers

## The spell lamp whose shadow now shows (fading in or out), or null.
func spell_shadow_lamp() -> OmniLight3D:
	for lamp: OmniLight3D in [_shadow_lamp, _shadow_next]:
		if lamp != null and lamp.visible and lamp.shadow_enabled: return lamp
	return null

func lit() -> int:
	var count := 0
	for lamp: OmniLight3D in _pool:
		if lamp.visible: count += 1
	return count
