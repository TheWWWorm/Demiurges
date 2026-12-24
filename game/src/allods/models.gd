class_name ELAllodsModels
extends ELArchive
## Adapts the native EI skeleton and selected clips to the host's ELModel.
## Only read_files / texture access the mounted archives. Workers own their
## .mod, .bon, .anm and .adb bytes from then on.
const Looks = preload("res://src/allods/looks.gd")
var source: ELArchive
var offsets := {}
var height := 1.0
var rig_size := 1.0
var crystal_rig := false
var actor := ""
var root_part := ""
var flyer := false
var glider := false
# The origin of several four-legged rigs lies under the hind feet.
# Place the feet either side of the host's selection ring.
const FORE_OFFSET := {
	"IC04":0.22, "IC05":0.38, "IC06":0.26, "IC08":0.27, "IC14":0.46,
	"IC23":0.55, "IC30":0.22, "IL01":0.18, "IL02":0.42,
}
# EI samples one key per 55 ms engine tick. The host counts 30 frames a second.
const KEY_RATE := 1000.0/55.0/30.0
# ADB speed is the ground covered at 15 keys a second.
const STRIDE := 1000.0/55.0/15.0
# A gait is played no slower or faster than this. Past it the figure takes
# longer or shorter over the way instead.
const PACE_MIN := 0.75
const PACE_MAX := 2.3
# The slowest walk and the fastest run of the host's roster, as recorded.
const SLOWEST := 0.8
const FASTEST := 2.81
const BLEND_SECONDS := 0.12
# A blow lands hard. After it a fighter lowers its guard without haste.
const BLENDS := {"uhit":0.07, "udeath":0.09, "cidle":0.24, "ctapidle":0.24, "crun":0.16, "cwalk":0.16}
# Some wind up for two to four seconds and the Wisp fires in half of one.
# Host attacks take one to three seconds and land within 1.4.
const ATTACK_PACE := {"IC02":0.7, "IC05":1.2, "IC06":1.2, "IC08":1.3, "IC09":1.6, "IC20":1.6, "IC22":1.4, "IC24":0.8, "IC30":1.2, "D04":1.5}
# Keys of the wind-up to leave out: the Archer first takes a dart.
const ATTACK_START := {"IC09":22, "IC20":10, "D04":14}
# Host frames of the longest hit reaction. The next blow waits for it.
const HIT_FRAMES := 45.0
# Host frames to lie down or get up in. The next phase waits for them.
const TURN_FRAMES := 60.0
# How far forward and how high the weapon, claw or jaw is on the hit key, in
# the actor's own units. The Archer and Rick strike from where they stand.
const STRIKE := {
	"IC01":Vector2(1.42,0.17), "IC02":Vector2(0.53,1.43), "IC03":Vector2(1.17,1.48), "IC04":Vector2(1.42,0.86), "IC05":Vector2(1.94,0.55),
	"IC06":Vector2(1.45,0.49), "IC07":Vector2(2.34,0.51), "IC08":Vector2(0.86,0.28), "IC10":Vector2(1.21,0.03), "IC11":Vector2(1.05,0.68),
	"IC12":Vector2(1.49,0.84), "IC13":Vector2(0.68,1.43), "IC14":Vector2(1.31,0.87), "IC15":Vector2(0.61,2.01), "IC16":Vector2(1.01,0.02),
	"IC17":Vector2(1.23,0.88), "IC18":Vector2(2.86,1.22), "IC19":Vector2(2.03,0.91), "IC20":Vector2(1.22,0.76), "IC21":Vector2(1.45,0.76),
	"IC22":Vector2(0.74,0.75), "IC23":Vector2(1.69,0.92), "IC24":Vector2(1.45,0.60), "IC25":Vector2(0.71,1.69), "IC26":Vector2(1.89,0.51),
	"IC27":Vector2(1.15,2.13), "IC28":Vector2(1.09,0.71), "IC30":Vector2(2.18,0.59), "IL01":Vector2(1.53,1.29), "IL02":Vector2(1.76,1.28),
	"IL03":Vector2(0.80,1.22), "IL04":Vector2(1.60,0.92), "IL05":Vector2(1.22,1.14),
}
const FLYERS := ["IC02","IC03","IC13","IC15","IC25","IC27"]
# These float upright.
const GLIDERS := ["IC20","IC22","IC24"]
const LUNGE := 0.8
const SWOOP := 1.2
# A body lies on the ground for a moment. The host removes it with the clip.
const DEATH_REST := 14
const DEATH_FRAMES := 40
# Rick cannot die in EI. He keels over from his hit pose here.
const TOPPLE_KEYS := 22
const PLUNGE_KEYS := 16
const PLUNGE_REST := 0.45
const ANCHORS := ["numbers","soul","cast"]
const REST := "_rest"
# Keys the Skeleton's walk lacks at its end: it stops in the middle of a step.
const LOOP_GAP := {"IL05": {"cwalk":4}}
const LOOP_EASE := 3
const GAITS := ["crun","cwalk"]
# How far above their standing height all feet are when a runner is in the air,
# and how much higher than that or than the lowest one a foot may still stand.
const AIRBORNE := 0.10
const PLANTED := 0.05
# How much faster than over its feet a body may fly in between.
const AIR_PACE := 1.35
# How deep a foot may press into the ground in a gait.
const SUNK := 0.03
# How far a body may move to and fro within one stride.
const SWAY := 0.26
# The Scrab is as long as three men and heaves itself along.
const ROOMY := {"IC16":0.5}
# How far a hit figure's soles leave the ground, or go below it.
const HOP := 0.25
# How far its feet may carry it from its place.
const STEP_BACK := 0.4
# How far a falling body's middle may go, as a share of its height and in all.
# One that just topples needs half its height. How deep the fallen may lie.
const FALL := 0.5
const FALL_LEAST := 0.5
const FALL_MOST := 1.0
const LIE := 0.02
# Pieces that come off in a fall, and how far from the middle they may lie.
# At 0 a piece stays where it is and only gives way to the floor.
const LOOSE := {"IC02":{"bd00":1.0,"bd01":1.0,"bd02":1.0,"bd03":1.0,"bd04":1.0},
	"IC19":{"lh2":1.05,"rh2":1.05,"hd":0.0}, "IC20":{"diamond00":0.75,"lh2":1.0,"lh3":1.0,"rh2":1.0,"rh3":1.0}}
const DIP := 0.05
# The Observatory Dragon's neck has five links. Its visual centre often
# lands on the first two, just in front of the chest and between the wings.
const BODY_PARTS := ["hd","bd","hp","nc","nc1","nc2","nc3","nc4","nc5"]
var forward_offset := 0.0
var standing_root := 0.0
var anatomy := {}
# Each part's outermost points and its figure, and how the standing body
# lies over its place: what a fall is measured from.
var shell := {}
var home := {}
# The lowest part of each leg and the ground a whole stride covers.
var feet := {}
var strides := {}
# How high their soles are in the first pose of the idle.
var standing_soles := 0.0
# The same way by its ADB speed.
var ground := {}

static func folder(code: String) -> String:
	return "LiA" if code.begins_with("IL") or code in ["D12", "D13", "D14"] else "EI"

static func read_files(profile: ELAllodsProfile, code: String) -> Dictionary:
	var look: Dictionary = Looks.ACTORS[code]
	var pack: Dictionary = profile.packs[folder(code)]
	var model: String = look.model
	return {"island":look, "actor":code.get_slice("-",0), "rig_size":ELAllodsProfile.RIG_SIZE.get(code,ELAllodsProfile.LEADER_SIZE), "figures":pack.figures.read(model+".mod"), "bones":pack.figures.read(model+".bon"),
		"animations":pack.figures.read(model+".anm"), "timing":pack.database.read(model+".adb")}

static func picture(bytes: PackedByteArray) -> Image:
	var img := ELTexture.decode(bytes)
	if img and bytes.decode_u32(16) == 0x8888: img.flip_y()
	return img

static func layer(pack: Dictionary, mask: String, key: String) -> Image:
	var data: PackedByteArray = pack.redress.read(mask+key+".mmp")
	if data.is_empty(): data = pack.textures.read(key+".mmp")
	# Firez uses a top-down 8888 atlas in the LiA redress archive. Its
	# head and hair must line up with the other human armour sheets.
	if mask=="unhuma" and key=="skin_43": return ELTexture.decode(data)
	return picture(data)

static func texture(packs: Dictionary, code: String, secondary: bool) -> Texture2D:
	var look: Dictionary = Looks.ACTORS[code]
	var pack: Dictionary = packs[folder(code)]
	var layers: Array = look.get("second",[]) if secondary else look.layers
	var images: Array[Image] = []
	var size := Vector2i.ZERO
	for part: String in layers:
		var image := layer(pack,look.get("mask",look.model),part)
		if not image: continue
		images.append(image)
		size = size.max(image.get_size())
	var composed: Image
	for image in images:
		if image.get_size()!=size: image.resize(size.x,size.y,Image.INTERPOLATE_BILINEAR)
		if composed: composed.blend_rect(image,Rect2i(Vector2i.ZERO,size),Vector2i.ZERO)
		else: composed=image
	if not composed: return null
	composed.generate_mipmaps()
	var result := ImageTexture.create_from_image(composed)
	if code in ["IC02","IC03","IC20","IC24"]: result.set_meta("alpha32",true)
	return result

## Native body shape uses the eight corners of strength, bulk and height.
## Coordinates are laid out four vertices at a time in FIG8, contiguous in BON.
static func _mix8(values: PackedFloat32Array, at: int, step: int, shape: Vector3) -> float:
	var low := lerpf(lerpf(values[at],values[at+step],shape.y),
		lerpf(values[at+2*step],values[at+3*step],shape.y),shape.x)
	var high := lerpf(lerpf(values[at+4*step],values[at+5*step],shape.y),
		lerpf(values[at+6*step],values[at+7*step],shape.y),shape.x)
	return lerpf(low,high,shape.z)

static func figure(bytes: PackedByteArray, shape: Vector3) -> Dictionary:
	if bytes.size()<40 or bytes.decode_u32(0)!=0x38474946: return ELFigure.parse(bytes)
	var start := 40+8*40
	var end := start+bytes.decode_u32(4)*3*8*16
	if end>bytes.size(): return {}
	# Fill just the first corner read by ELFigure. Normals, UVs and the
	# source vertex indices for animated membranes stay as authored.
	var values := bytes.slice(start,end).to_float32_array()
	for block in range(0,values.size(),32):
		for lane in 4:
			var i := block+lane
			bytes.encode_float(start+i*4,_mix8(values,i,4,shape))
	return ELFigure.parse(bytes)

# ADB speeds are measured in each world's units. In EI they range from
# 0.11 for a hovering Banshee to 13.52 for a Dragon. Use the host roster's
# walk and run ranges. E2 applies its own scale in ELMeleePlayback.
static func travel_speed(name: String, raw: float, size: float) -> float:
	var speed:=raw*size
	return clampf(0.60*speed,1.2,FASTEST) if name=="crun" else clampf(speed,SLOWEST,1.5)

## The sound frame of each clip, zero when it is silent.
static func sound_frames(bytes: PackedByteArray) -> Dictionary:
	var result := {}
	if bytes.size()<44: return result
	for index in mini(bytes.decode_u32(4),int((bytes.size()-44)/88.0)):
		var at := 44+88*index
		result[bytes.slice(at,at+16).get_string_from_ascii().to_lower()]=bytes.decode_u32(at+0x44)
	return result

## One ADB record in the host's 30 Hz frames. ELModel samples the keys back
## through key_rate, so its clock, impact and release marks need no change.
static func host_record(actor: String, name: String, native: Dictionary, sound: int, size: float, height_factor := 1.0, stride := 0.0) -> Dictionary:
	var record := native.duplicate()
	name=name.trim_suffix(REST)
	var pace := 1.0
	var start := 0
	record.code=0 # Host codes have a different meaning. Use the named clip.
	if name in ["crun","cwalk"]:
		record.code=ELMeleePlayback.RUN_CODE if name=="crun" else ELMeleePlayback.WALK_CODE
		var own: float = native.speed*size*height_factor*STRIDE
		record.speed=travel_speed(name,native.speed,size)
		if stride>0.0:
			own=stride*KEY_RATE*30.0/maxf(1.0,native.frames)
			# Never outside the host's own walks and runs. A long bound is played slower.
			record.speed=clampf(clampf(record.speed,own*PACE_MIN*0.5,own*PACE_MAX*0.5),SLOWEST,FASTEST)
			pace=2.0*record.speed/own
		else: pace=stride_pace(record.speed,own)
	elif name=="uattack":
		pace=ATTACK_PACE.get(actor,1.0)
		start=ATTACK_START.get(actor,0)
	elif name=="uhit":
		pace=clampf(native.frames/KEY_RATE/HIT_FRAMES,1.0,1.5)
	elif name in ["utap","uuntap"]:
		# A dog turns about for four seconds before it lies down.
		pace=clampf(native.frames/KEY_RATE/TURN_FRAMES,1.0,2.0)
	var rate := KEY_RATE*pace
	var host := func(key: int) -> int: return maxi(1,roundi((key-start)/rate))
	record.key_rate=rate
	record.key_start=start
	record.frames=host.call(native.frames)
	# A loop closes on its last key exactly, or each round would hitch.
	if name.begins_with("c") and start==0: record.key_rate=float(native.frames)/record.frames
	var events: Array[int]=[]
	for key: int in native.events: events.append(mini(host.call(key),record.frames))
	record.events=events
	record.impact=host.call(native.impact) if native.impact>=0 else -1
	record.mark=host.call(native.mark) if native.mark>0 else 0
	record.sound=host.call(sound) if sound>0 else 0
	# Lead a silent attack's borrowed swing into its blow.
	if name=="uattack" and sound<=0 and record.impact>0: record.sound=maxi(1,record.impact-5)
	if name=="udeath": record.frames=maxi(record.frames+DEATH_REST,DEATH_FRAMES)
	return record

## The step an attacker takes into its blow, in its own space, so the hit key
## touches the target from any contact distance. A long-armed opponent keeps a
## short one beyond its reach, and EI's flyers cast from above.
static func lunge(actor: String, distance: float, target_height: float) -> Vector3:
	if not STRIKE.has(actor): return Vector3.ZERO
	var tip: Vector2 = STRIKE[actor]
	var drop := clampf(target_height-tip.y,-SWOOP,0.0) if actor in FLYERS else 0.0
	return Vector3(0,drop,clampf(distance-tip.x,0.0,LUNGE))

## The clip's cadence for a ground speed, both in units per second, so the
## feet hold the ground. A few hovering actors barely move in EI. Keep their beat close to authored.
static func stride_pace(travel: float, authored: float) -> float:
	return clampf(2.0*travel/maxf(authored,0.01),PACE_MIN,PACE_MAX)

## The gait of a figure that crosses the adventure map at `travel` units per
## second: its clip and the speed to play it at. The map is crossed at a jog:
## a walk would have to hurry to twice its beat, which looks like a limp.
static func map_gait(model: ELModel, travel: float) -> Array:
	var clips: ELAllodsModels = model._animations
	var best := ["cidle",1.0]
	var nearest := INF
	for name: String in GAITS:
		if not clips.has(name) or not model.timing.has(name): continue
		var record: Dictionary = model.timing[name]
		var own: float = clips.strides.get(name,0.0)*model.fps/maxf(1.0,record.frames)
		if own<=0.0: own=2.0*float(record.speed)
		var pace := travel/maxf(own*model.scale.x,0.01)
		if absf(log(pace))>=nearest: continue
		nearest=absf(log(pace))
		best=[name,clampf(pace,0.5,2.0)]
	return best

static func parse(files: Dictionary) -> Dictionary:
	var look: Dictionary = files.island
	var mod := ELArchive.from_bytes(files.figures)
	var bon := ELArchive.from_bytes(files.bones)
	var clips := ELAllodsModels.new()
	clips.rig_size=files.rig_size
	clips.crystal_rig=look.model=="unmowi"
	clips.actor=files.actor
	clips.flyer=files.actor in FLYERS
	clips.glider=files.actor in GLIDERS
	clips.forward_offset=FORE_OFFSET.get(files.actor,0.0)
	clips.source = ELArchive.from_bytes(files.animations)
	for archive: ELArchive in [mod,bon,clips.source]:
		if not archive.error.is_empty(): return {"error":look.model+" / "+archive.error}
	var links := ELFigure.hierarchy(mod.read(look.model))
	var shape := Vector3(look.shape[0],look.shape[1],look.shape[2])
	var needed := {}
	var selected := {}
	for pair: String in look.parts.split(" "):
		var part := pair.get_slice("=",0)
		selected[part]=pair.get_slice("=",1) if "=" in pair else part
		needed[part]=true
	# Hair is authored separately from the animated hierarchy.
	if look.has("hair"):
		links=links.filter(func(link: Array) -> bool: return link[0]!=look.hair)
		links.append([look.hair,"hd"])
		selected[look.hair]=look.hair
		needed[look.hair]=true
	for i in range(links.size()-1,-1,-1):
		if needed.has(links[i][0]): needed[links[i][1]]=true
	var tree := []
	var figures := {}
	var meshes := {}
	for link: Array in links:
		var name: String = link[0]
		if not needed.has(name): continue
		tree.append(link)
		var v := bon.read(name).to_float32_array()
		var pos := Vector3.ZERO
		if v.size()>=24:
			for axis in 3: pos[axis]=_mix8(v,axis,3,shape)
		clips.offsets[name]=ELFigure.vector(pos)*clips.rig_size
		if not selected.has(name): continue
		var fig := figure(mod.read(selected[name]),shape)
		if fig.is_empty() or fig.triangles==0: continue
		fig.texture_slot=2 if look.get("held",[]).has(name) else 1
		fig.material_id=ELFigure.MATERIAL_MAGIC if look.model=="unmowi" else 0
		figures[name]=fig
		meshes["base/"+name]=ELFigure.mesh(fig)
		clips._note_foot(name,fig.arrays[Mesh.ARRAY_VERTEX])
		if "." not in name: clips.shell[name]=[_outer(fig.arrays[Mesh.ARRAY_VERTEX]),fig]
		if name in BODY_PARTS or look.model=="unmowi":
			clips.anatomy[name]=meshes["base/"+name].get_aabb()
	var adb: PackedByteArray = files.timing
	if adb.size()>=44 and adb.decode_float(36)>0:
		clips.height=lerpf(adb.decode_float(32),adb.decode_float(40),shape.z)/adb.decode_float(36)
	for name: String in look.clips:
		if clips.source.has(look.clips[name]): clips.entries[name]=look.clips[name]
	if not clips.has("cidle") or figures.is_empty(): return {"error":"No idle pose for "+str(look.model)}
	# Ground travel is played by the host. A locomotion clip moves about the
	# resting pivot, also when its own middle lies ahead (notably the Hyena's).
	var idle:=ELArchive.from_bytes(clips.source.read(clips.entries.cidle))
	var root: PackedVector3Array=_track(idle.read(tree[0][0])).position_keys
	if not root.is_empty(): clips.standing_root=root[0].z*clips.height*clips.rig_size
	var db := ELModel.animation_table(adb)
	var cues := sound_frames(adb)
	var timing := {}
	var legs := clips._leg_links(tree)
	if not legs.is_empty(): clips._stand(clips.decode("cidle",legs,true))
	clips._home(clips.decode("cidle",tree,true))
	for name: String in clips.entries:
		var native: String = clips.entries[name]
		if not db.has(native): continue
		var record: Dictionary = db[native].duplicate()
		record.frames+=int(LOOP_GAP.get(files.actor,{}).get(name,0))
		if name in GAITS and not legs.is_empty():
			clips.ground[name]=record.speed*clips.rig_size*clips.height*record.frames/15.0
			clips.decode(name,legs,true)
		timing[name]=host_record(files.actor,name,record,int(cues.get(native,0)),clips.rig_size,clips.height,clips.strides.get(name,0.0))
	for tag: String in ANCHORS: tree.append([tag,""])
	return {"links":tree, "figures":figures, "meshes":meshes, "animations":clips, "clips":{}, "timing":timing}

## Insert the empty scale channel present in an Etherlords track. Both
## formats then share the same quaternion, translation and morph decoder.
static func _track(bytes: PackedByteArray) -> Dictionary:
	if bytes.size()>=8:
		var p := 4+bytes.decode_u32(0)*16
		if p+4<=bytes.size():
			p += 4+bytes.decode_u32(p)*12
			if p<=bytes.size():
				var parsed := ELFigure.track(bytes.slice(0,p)+PackedByteArray([0,0,0,0])+bytes.slice(p))
				if not parsed.is_empty(): return parsed
	var empty := PackedByteArray()
	empty.resize(20)
	empty.fill(0)
	return ELFigure.track(empty)

## The clip to show for `name`: a figure that lies or sits down is hurt and
## dies where it is, not after a jump to its feet. `shown` and `past` are the
## clip under way and how much of it has gone.
func take(name: String, clip: String, shown: String, past: float) -> String:
	if name not in ["uhit","udeath"] or not entries.has(name+REST): return name
	var down := clip=="ctapidle" or (clip=="utap" and past>0.5) or (clip=="uuntap" and past<0.3) or (shown.ends_with(REST) and past<1.0)
	return name+REST if down else name

## `measure` only wants the stride of a gait, from the legs alone.
func decode(name: String, links: Array, measure := false) -> Dictionary:
	# Keep the five crystals' orbit and flight height. At the duel camera
	# distance each individual stone would otherwise be just 3–6 pixels.
	var mesh_size:=rig_size * (1.85 if crystal_rig and name!="snapshot" else 1.0)
	var package := ELArchive.from_bytes(source.read(entries[name]))
	var tracks := {}
	# A runner's body surges within each stride while its feet hold the ground,
	# so it keeps all of that. A flyer has no feet down and surges too far.
	var sway := 0.2 if flyer else 1.0
	for link: Array in links:
		var part: String = link[0]
		if part in ANCHORS: continue
		var parent: Dictionary = tracks.get(link[1],{})
		var track := _track(package.read(part))
		var local: Array[Quaternion] = track.rotation_keys
		var root: PackedVector3Array = track.position_keys
		var rotation: Array[Quaternion] = []
		var position := PackedVector3Array()
		var n := maxi(1,local.size())
		var middle := 0.0
		if parent.is_empty():
			n=maxi(n,root.size())
			if name in GAITS and root.size()>1:
				# The Rat's run and the Golem's walk end beside where they began.
				var drift := root[-1]-root[0]
				drift.y=0.0
				for key in root.size(): root[key]-=drift*float(key)/float(root.size()-1)
			for key in root: middle+=key.z*height*rig_size/root.size()
		else: n=maxi(n,parent.rotation_keys.size())
		for frame in n:
			var q := Quaternion.IDENTITY if local.is_empty() else local[mini(frame,local.size()-1)]
			var offset: Vector3 = offsets[part]
			# EI uses key * parent, and rotation of a bone by its parent.
			# Only the root's translation keys displace the skeleton.
			if not parent.is_empty():
				var i := mini(frame,parent.rotation_keys.size()-1)
				var base: Quaternion = parent.rotation_keys[i]
				offset = parent.position_keys[i]+base*offset
				q = (q*base).normalized()
			elif not root.is_empty():
				offset=root[mini(frame,root.size()-1)]*height*rig_size
			if parent.is_empty():
				root_part=part
				if name in GAITS and not root.is_empty():
					offset.z=standing_root+(offset.z-middle)*sway
				offset.z-=forward_offset
			rotation.append(q)
			position.append(offset)
		# Poses are flattened. Scale each mesh once, alongside the bone and
		# root displacements, so even vertex morphs use the same units.
		track.scale_keys=PackedVector3Array([Vector3.ONE*mesh_size])
		track.rotation_keys=rotation
		track.position_keys=position
		track.rotation_count=maxi(track.rotation_count,n)
		track.position_count=maxi(track.position_count,n)
		track.still=n==1 and not track.morph_frames
		tracks[part]=track
	if name=="udeath" and entries[name]=="uhit": _topple(tracks)
	if name=="udeath" and entries[name]=="cdeath": _plunge(tracks)
	if name in GAITS:
		_close(tracks,int(LOOP_GAP.get(actor,{}).get(name,0)))
		if not feet.is_empty(): _tread(name,tracks)
	if name=="uhit" and not feet.is_empty() and not measure: _land(tracks)
	if name.begins_with("udeath") and not measure: _settle(tracks)
	if not measure: _anchors(tracks)
	return tracks

## The end of each leg, as "ll3" or "leg2_r4". The arms of a two-legged
## figure never come near the ground and drop out in _tread.
func _note_foot(part: String, points: PackedVector3Array) -> void:
	if flyer or glider or "." in part: return
	var digit := part.right(1)
	if not digit.is_valid_int(): return
	var leg := part.left(-1)
	if leg not in ["ll","rl","lh","rh"] and not (leg.begins_with("leg") and "_" in leg): return
	if feet.has(leg) and int(feet[leg][0].right(1))>int(digit): return
	feet[leg]=[part,points]

func _stand(tracks: Dictionary) -> void:
	standing_soles=INF
	for leg: String in feet: standing_soles=minf(standing_soles,_lowest(_sole(tracks,leg,0)))

## The points of a foot in one key.
func _sole(tracks: Dictionary, leg: String, key: int) -> PackedVector3Array:
	var track: Dictionary = tracks[feet[leg][0]]
	var turn: Quaternion = track.rotation_keys[mini(key,track.rotation_keys.size()-1)]
	return Transform3D(Basis(turn).scaled(track.scale_keys[0]),track.position_keys[mini(key,track.position_keys.size()-1)])*(feet[leg][1] as PackedVector3Array)

static func _lowest(points: PackedVector3Array) -> float:
	var y := INF
	for point in points: y=minf(y,point.y)
	return y

## The legs' share of the skeleton, enough to measure a stride.
func _leg_links(tree: Array) -> Array:
	var wanted := {}
	for leg: String in feet: wanted[feet[leg][0]]=true
	for i in range(tree.size()-1,-1,-1):
		if wanted.has(tree[i][0]): wanted[tree[i][1]]=true
	return tree.filter(func(link: Array) -> bool: return wanted.has(link[0]))

## Finds what the feet on the ground do in each key of a gait. EI's bodies
## lurch and stop within a stride. The host moves them at an even speed, so
## the body takes that unevenness on itself and the feet hold the ground.
func _tread(name: String, tracks: Dictionary) -> void:
	var low := {}
	var along := {}
	var keys := 1
	for leg: String in feet: keys=maxi(keys,tracks[feet[leg][0]].position_keys.size())
	for leg: String in feet:
		var depth := PackedFloat32Array()
		var moved := PackedFloat32Array()
		var before := PackedVector3Array()
		for key in keys:
			var sole := _sole(tracks,leg,key)
			var y := _lowest(sole)
			# A foot rolls from the heel to the toe. The point it stands on tells.
			if key>0:
				var best := 0
				for i in sole.size():
					if before[i].y+sole[i].y<before[best].y+sole[best].y: best=i
				moved.append(before[best].z-sole[best].z)
			before=sole
			depth.append(y)
		low[leg]=depth
		along[leg]=moved
	var steps := PackedFloat32Array()
	var sunk := PackedFloat32Array()
	var known := 0.0
	var count := 0
	for key in keys-1:
		var lowest := INF
		for leg: String in low: lowest=minf(lowest,(low[leg][key]+low[leg][key+1])*0.5)
		var step := -INF
		var held := standing_soles
		if lowest<standing_soles+AIRBORNE:
			for leg: String in low:
				var y: float = (low[leg][key]+low[leg][key+1])*0.5
				if y>=maxf(lowest,standing_soles)+PLANTED or along[leg][key]<=step: continue
				step=along[leg][key]
				held=y
			step=maxf(step,0.0)
			known+=step
			count+=1
		steps.append(step)
		sunk.append(maxf(0.0,standing_soles-SUNK-held))
	if count==0: return
	# With all feet in the air a runner covers the rest of its ADB way.
	var even := known/count
	if count<steps.size(): even=clampf((ground.get(name,0.0)-known)/(steps.size()-count),even,even*AIR_PACE)
	var stride := 0.0
	for key in steps.size():
		if steps[key]<0.0: steps[key]=even
		stride+=steps[key]
	strides[name]=stride
	even=stride/steps.size()
	var ahead := PackedFloat32Array([0.0])
	var mean := 0.0
	for step in steps:
		ahead.append(ahead[-1]+step-even)
		mean+=ahead[-1]/steps.size()
	# A bounding beast would lurch half a metre to and fro over its ring. It
	# keeps near it, and its paws give way a little under the bound instead.
	var trunk: PackedVector3Array = tracks[root_part].position_keys
	var sway := PackedFloat32Array()
	for key in keys: sway.append(trunk[mini(key,trunk.size()-1)].z+ahead[key])
	var ends := Vector2(Array(sway).min(),Array(sway).max())
	var held := minf(1.0,ROOMY.get(actor,SWAY)/maxf(ends.y-ends.x,0.001))
	if held<1.0:
		var middle := (ends.x+ends.y)*0.5
		for key in keys: ahead[key]+=(sway[key]-middle)*(held-1.0)
		mean=middle-standing_root+forward_offset
	# A heavy foot that rolls off would sink into the floor. The body rises,
	# evenly from one foot to the other.
	var lift := PackedFloat32Array()
	for key in keys: lift.append((sunk[posmod(key-2,keys-1)]+sunk[posmod(key-1,keys-1)]+sunk[key%(keys-1)]+sunk[(key+1)%(keys-1)])*0.25)
	for part: String in tracks:
		var track: Dictionary = tracks[part]
		var moved := PackedVector3Array()
		var count_keys := maxi(keys,track.position_keys.size())
		for key in count_keys: moved.append(track.position_keys[mini(key,track.position_keys.size()-1)]+Vector3(0,lift[mini(key,keys-1)],ahead[mini(key,keys-1)]-mean))
		track.position_keys=moved
		track.position_count=maxi(track.position_count,moved.size())
		track.still=false

## A blow makes some of EI's figures leap: the Toad a metre up and then through
## the floor, the Goblin a metre back. In a duel ring that reads as running
## off, so they hop where they stand. A body that only leans keeps its feet.
func _land(tracks: Dictionary) -> void:
	var keys := 1
	for leg: String in feet: keys=maxi(keys,tracks[feet[leg][0]].position_keys.size())
	var moved := PackedVector3Array()
	var start := Vector3.ZERO
	var far := 0.0
	for key in keys:
		var sole := INF
		var middle := Vector3.ZERO
		for leg: String in feet:
			var points := _sole(tracks,leg,key)
			sole=minf(sole,_lowest(points))
			var part := Vector3.ZERO
			for point in points: part+=point
			middle+=part/points.size()/feet.size()
		if key==0: start=middle
		var way := middle-start
		sole-=standing_soles
		# Softly, or a flat cut would hang the figure in the air.
		way.y=(HOP*(1.0-exp(-sole/HOP)) if sole>0.0 else maxf(sole,-DIP))-sole
		moved.append(way)
		far=maxf(far,Vector2(way.x,way.z).length())
	var less := minf(1.0,STEP_BACK/maxf(far,0.001))-1.0
	for key in keys: moved[key]*=Vector3(less,1.0,less)
	for part: String in tracks: _shift(tracks[part],moved)

## The few points of a part that can touch the ground or reach furthest.
static func _outer(points: PackedVector3Array) -> PackedVector3Array:
	var found := {}
	for x in [-1,0,1]:
		for y in [-1,0,1]:
			for z in [-1,0,1]:
				if x==0 and y==0 and z==0: continue
				var way := Vector3(x,y,z)
				var best := points[0]
				for point in points:
					if point.dot(way)>best.dot(way): best=point
				found[best]=true
	return PackedVector3Array(found.keys())

## The body in one key: its lowest and highest point and its middle.
func _bulk(tracks: Dictionary, key: int, only := "") -> Dictionary:
	var low := INF
	var high := -INF
	var middle := Vector3.ZERO
	var count := 0
	for part: String in shell:
		if not tracks.has(part) or only not in ["",part]: continue
		# A piece that comes off must not hold the body over the floor.
		if only.is_empty() and actor!="IC02" and LOOSE.get(actor,{}).has(part): continue
		var track: Dictionary = tracks[part]
		var points: PackedVector3Array = shell[part][0]
		var frames: int = track.get("morph_frames",0)
		if frames>0:
			# Cloaks, wings and sacks change shape, so every point counts.
			var figure: Dictionary = shell[part][1]
			var known: int = track.morph_vertices
			var moved := (track.data as PackedByteArray).slice(int(track.morph_offset)+mini(key,frames-1)*known*12,int(track.morph_offset)+(mini(key,frames-1)+1)*known*12).to_float32_array()
			points=(figure.arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
			for i in points.size():
				var index: int = figure.source_indices[i]
				if index<known: points[i]+=Vector3(moved[index*3],moved[index*3+2],-moved[index*3+1])
		var turn: Quaternion = track.rotation_keys[mini(key,track.rotation_keys.size()-1)]
		var place := Transform3D(Basis(turn).scaled(track.scale_keys[0]),track.position_keys[mini(key,track.position_keys.size()-1)])
		var box := AABB(place*points[0],Vector3.ZERO)
		for point in place*points: box=box.expand(point)
		low=minf(low,box.position.y)
		high=maxf(high,box.end.y)
		middle+=box.get_center()
		count+=1
	return {"low":low,"high":high,"middle":middle/maxi(count,1)}

func _home(tracks: Dictionary) -> void:
	home=_bulk(tracks,0)

## EI throws its dead across the field and leaves them partly in its soft
## ground. Beside a duel ring they come down near their place, on the floor.
func _settle(tracks: Dictionary) -> void:
	var keys := 1
	for part: String in tracks: keys=maxi(keys,maxi(tracks[part].position_keys.size(),int(tracks[part].get("morph_frames",0))))
	var lows := PackedFloat32Array()
	var ways := PackedVector3Array()
	var far := 0.0
	for key in keys:
		var body := _bulk(tracks,key)
		var way: Vector3 = body.middle-home.middle
		way.y=0.0
		lows.append(body.low)
		ways.append(way)
		far=maxf(far,way.length())
	var reach := clampf((home.high-home.low)*FALL,FALL_LEAST,FALL_MOST)
	var less := minf(1.0,reach/maxf(far,0.001))-1.0
	var lift := PackedFloat32Array()
	# Whoever stood on the ground is not thrown high.
	var hovers: bool = crystal_rig or home.low>HOP
	for key in keys:
		var low := lows[key]
		var deep := minf(-LIE,lerpf(home.low,-LIE,minf(key/6.0,1.0)))
		if low<deep: lift.append(deep-low)
		elif low>0.0 and not hovers: lift.append(HOP*(1.0-exp(-low/HOP))-low)
		else: lift.append(0.0)
	var left := lows[-1]+lift[-1]
	for key in keys:
		var way := ways[key]*less
		var near := (lift[maxi(key-1,0)]+lift[key]+lift[mini(key+1,keys-1)])/3.0
		way.y=maxf(lift[key],near) if lift[key]>0.0 else near
		if left>LIE: way.y-=left*smoothstep(0.0,1.0,float(key)/(keys-1))
		ways[key]=way
	for part: String in tracks: _shift(tracks[part],ways)
	var body := _bulk(tracks,keys-1)
	for part: String in LOOSE.get(actor,{}):
		var piece := _bulk(tracks,keys-1,part)
		var off: Vector3 = piece.middle-body.middle
		off.y=0.0
		var draw: Vector3 = off*(minf(1.0,LOOSE[actor][part]/maxf(off.length(),0.001))-1.0)-Vector3.UP*(piece.low+LIE)
		if LOOSE[actor][part]==0.0: draw=Vector3.ZERO
		var falls := PackedVector3Array()
		for key in keys:
			var fall := draw*pow(clampf(2.0*key/(keys-1),0.0,1.0),2.0)
			fall.y=maxf(fall.y,-LIE-_bulk(tracks,key,part).low)
			falls.append(fall)
		_shift(tracks[part],falls)

static func _shift(track: Dictionary, ways: PackedVector3Array) -> void:
	var placed := PackedVector3Array()
	for key in maxi(ways.size(),track.position_keys.size()):
		placed.append(track.position_keys[mini(key,track.position_keys.size()-1)]+ways[mini(key,ways.size()-1)])
	track.position_keys=placed
	track.position_count=maxi(track.position_count,placed.size())
	track.still=false

## Leads a gait's last keys into its first, after `gap` more of them.
static func _close(tracks: Dictionary, gap: int) -> void:
	for part: String in tracks:
		var track: Dictionary=tracks[part]
		var last: int=track.position_keys.size()-1
		if last<LOOP_EASE or track.rotation_keys.size()!=last+1: continue
		var ease := gap if gap>0 else LOOP_EASE
		if gap>0:
			for key in gap:
				track.position_keys.append(track.position_keys[last])
				track.rotation_keys.append(track.rotation_keys[last])
			track.position_count=maxi(track.position_count,last+gap+1)
			track.rotation_count=maxi(track.rotation_count,last+gap+1)
			last+=gap
		var shift: Vector3=track.position_keys[0]-track.position_keys[last]
		var turn: Quaternion=track.rotation_keys[0]*(track.rotation_keys[last] as Quaternion).inverse()
		for key in range(last-ease+1,last+1):
			var share := float(key-last+ease)/ease
			track.position_keys[key]+=shift*share
			track.rotation_keys[key]=(Quaternion.IDENTITY.slerp(turn,share)*track.rotation_keys[key]).normalized()

## Turns a hit pose into a fall on the back, heels on the ground.
static func _topple(tracks: Dictionary) -> void:
	for part: String in tracks:
		var track: Dictionary=tracks[part]
		var rotation: Array[Quaternion]=[]
		var position:=PackedVector3Array()
		for key in TOPPLE_KEYS:
			var fallen:=clampf(float(key-3)/float(TOPPLE_KEYS-8),0.0,1.0)
			var lean:=Quaternion(Vector3.RIGHT,-PI*0.48*fallen*fallen)
			var q: Quaternion=track.rotation_keys[mini(key,track.rotation_keys.size()-1)]
			var p: Vector3=track.position_keys[mini(key,track.position_keys.size()-1)]
			rotation.append((lean*q).normalized())
			position.append(lean*p+Vector3(0,0.16*fallen*fallen,0))
		track.rotation_keys=rotation
		track.position_keys=position
		track.rotation_count=TOPPLE_KEYS
		track.position_count=TOPPLE_KEYS
		track.still=false

## The Curse dies on the wing in its one death clip. Drop it from the air
## on its face, turning about the hips.
static func _plunge(tracks: Dictionary) -> void:
	var hips: PackedVector3Array=tracks.hp.position_keys.duplicate()
	for part: String in tracks:
		var track: Dictionary=tracks[part]
		for key in track.position_keys.size():
			var fallen:=clampf(float(key-2)/float(PLUNGE_KEYS),0.0,1.0)
			fallen*=fallen
			var pivot:=hips[mini(key,hips.size()-1)]
			var lean:=Quaternion(Vector3.RIGHT,PI*0.4*fallen)
			var rest:=Vector3(pivot.x,lerpf(pivot.y,PLUNGE_REST,fallen),pivot.z)
			track.position_keys[key]=rest+lean*(track.position_keys[key]-pivot)
			track.rotation_keys[key]=(lean*track.rotation_keys[key]).normalized()

## EI has no Etherlords marker nodes. Build them in the same coordinate
## space as the visible parts. Keep the readout over the head and torso
## through each clip, clear of the icon row. A wing beat or a raised club
## should not send the numbers flying.
func _anchors(tracks: Dictionary) -> void:
	var positions:={"numbers":PackedVector3Array(),"soul":PackedVector3Array(),"cast":PackedVector3Array()}
	var count:=1
	for part: String in anatomy:
		count=maxi(count,tracks[part].position_keys.size())
	for i in count:
		var body:=AABB()
		var head:=AABB()
		for part: String in anatomy:
			var track: Dictionary=tracks[part]
			var at:=mini(i,track.position_keys.size()-1)
			var basis:=Basis(track.rotation_keys[mini(at,track.rotation_keys.size()-1)]).scaled(track.scale_keys[0])
			var piece: AABB=Transform3D(basis,track.position_keys[at])*anatomy[part]
			if part=="hd": head=piece
			body=piece if not body.has_volume() else body.merge(piece)
		var centre:=body.get_center()
		positions.soul.append(centre)
		positions.cast.append(head.get_center() if head.has_volume() else centre+Vector3(0,0.12,0.18))
		# A Foxbat's body is shorter than its two rows of symbols. Leave
		# room for both and for the upward beat of its idle animation.
		centre.y=maxf(centre.y+0.78,body.end.y+0.34+minf(0.16,body.size.z*0.10))
		positions.numbers.append(centre)
	for tag: String in ANCHORS:
		var node:=_track(PackedByteArray())
		node.position_keys=positions[tag]
		node.position_count=count
		node.still=count==1
		tracks[tag]=node
