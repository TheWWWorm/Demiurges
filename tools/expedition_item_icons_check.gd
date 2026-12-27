extends SceneTree
## Every item made for the Expedition (travel artifact, relic, legacy) has a
## picture of its own, no two alike, and every screen asks for it by the item.
## Synthetic tables; no original files and no checkpoint are used.
## godot --headless --path game --script ../tools/expedition_item_icons_check.gd

const Fixture := preload("expedition_fixture.gd")
const FOLDER := "user://expedition_item_icons_check"
const SIDE := 64
## Mean difference per colour channel (0-255) below which two tiles are one
## picture; the shared background alone keeps different objects above it.
const ALIKE := 12.0
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok: return
	failures += 1
	printerr("FAIL: ", label)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var made: Array[String] = []
	for row: Dictionary in ELExpeditionArtifacts.DEFINITIONS: made.append(str(row.id))
	made.append_array(ELExpeditionContent.RELICS.keys())
	made.append_array(ELExpeditionContent.KEYSTONES.keys())
	for id: String in made: check(ELExpeditionLook.ITEMS.count(id) == 1, id + ": listed once among the pictured items")
	check(ELExpeditionLook.ITEMS.size() == made.size(), "No picture without an item")
	var small := {}
	for id: String in made:
		var path := ELExpeditionLook.item_path(id)
		check(ResourceLoader.exists(path), id + ": the picture is there")
		var picture := ELExpeditionLook.item_icon(id)
		check(picture != null and picture.get_size() == Vector2(SIDE, SIDE), id + ": loads as a %d x %d tile" % [SIDE, SIDE])
		var image := Image.load_from_file(ProjectSettings.globalize_path(path))
		if image == null: continue
		check(image.detect_alpha() == Image.ALPHA_NONE, id + ": fills its tile like the original icons")
		image.convert(Image.FORMAT_RGB8)
		small[id] = image.get_data()
	var closest := 255.0
	var pair := ""
	for one: String in small:
		for two: String in small:
			if one >= two: continue
			var gap := _gap(small[one], small[two])
			if gap < closest: pair = one + " and " + two
			closest = minf(closest, gap)
			check(gap > ALIKE, "%s and %s show different pictures (%.1f)" % [one, two, gap])
	check(ELExpeditionLook.item_icon("RingOfHealing") == null and ELExpeditionLook.item_at(ELExpeditionLook.ICON_BASE + made.size()) == null, "Anything else has no Expedition picture")
	_duel_and_screen()
	print("EXPEDITION ITEM ICONS: %d items, %d checks, %d failures; closest pair %s, %.1f" % [made.size(), checks, failures, pair, closest])
	quit(0 if failures == 0 else 1)

func _gap(one: PackedByteArray, two: PackedByteArray) -> float:
	var total := 0
	for index in mini(one.size(), two.size()): total += absi(one[index] - two[index])
	return float(total) / maxf(1.0, one.size())

func _duel_and_screen() -> void:
	var profile := Fixture.profile_at(FOLDER)
	for row: Dictionary in ELExpeditionArtifacts.DEFINITIONS:
		profile.tables.CombatSpells[row.card] = {"Class": "Sorcery", "Color": "Green", "Cost": 1, "Rarity": "Common", "Use": "+", "UseIn": "Attack", "Name": row.card}
	for row: Dictionary in ELExpeditionArtifacts.DEFINITIONS:
		var id := str(row.id)
		var entry := ELExpeditionArtifacts.battle_entry(profile, id, 2)
		if entry.is_empty():
			check(false, id + ": a duel entry")
			continue
		var index := int(ELSecondArtifacts.custom_definition(profile, entry.custom).icon)
		check(profile.icon_at(index) == ELExpeditionLook.item_icon(id), id + ": the duel's artifact list draws the item's picture")
		check(ELExpeditionArtifacts.remaining_charges(profile, id, 2, [entry]) == 2, id + ": its duel entry is accepted")
		entry.custom.icon = -1
		check(ELExpeditionArtifacts.remaining_charges(profile, id, 2, [entry]) == 2, id + ": a battle saved up to 0.56.0 is accepted")
		entry.custom.icon = index + 1
		check(ELExpeditionArtifacts.remaining_charges(profile, id, 2, [entry]) == -1, id + ": another item's picture is refused")
	var run := ELExpeditionRun.new()
	check(run.create(profile, ELExpeditionRun.starters(profile)[0].id, 15000), "A run starts: " + run.error)
	run.field_artifact = "mndp"
	run.field_charges = 1
	run.artifact_project = "unsm"
	run.relics.assign(ELExpeditionContent.RELICS.keys())
	run.keystones.assign(ELExpeditionContent.KEYSTONES.keys())
	var screen := ELExpeditionScreen.new()
	root.add_child(screen)
	screen.build(profile)
	screen.show_run(run)
	var seen := {}
	for row: Dictionary in screen._gear_rows():
		if row.kind not in ["relic", "legacy", "artifact", "project"]: continue
		seen[row.id] = true
		check(row.icon != null and row.icon == ELExpeditionLook.item_icon(str(row.id)), "%s: the dock shows the %s's picture" % [row.id, row.kind])
	check(seen.size() == ELExpeditionContent.RELICS.size() + ELExpeditionContent.KEYSTONES.size() + 2, "The dock shows every item held")
	for option: Dictionary in [{"id": "project:repr", "title": "", "field_recipe": "repr"}, {"id": "claim_artifact:aslt", "title": "", "field_recipe": "aslt"},
			{"id": "relic:amber_seed", "title": "", "relic": "amber_seed"}, {"id": "keystone:blood_crown", "title": "", "keystone": "blood_crown"}]:
		check(screen._spec(option).get("icon") == ELExpeditionLook.item_icon(str(option.id).get_slice(":", 1)), str(option.id) + ": the offer shows its picture")
	screen.queue_free()
	Fixture.clean(FOLDER)
