class_name ELAllodsEmitter
extends RefCounted
## One Evil Islands particle emitter, stepped once per 55 ms game tick. The
## types, their numbers and their tables are those of the original engine, as
## read in the owner's own remake. Positions here use the EI axes (x, y, z up)
## in EI metres. ELAllodsParticles owns the emitters, draws them, and answers
## where a carrier's body, feet, head and hands are.
##
## A particle is an array: 0-2 position, 3 size, 4-7 the same a tick ago,
## 8-0x10 the type's own vectors, 0x11 frame, 0x12 frame a tick ago, 0x13
## frame timer, 0x14 life, 0x15 mark, 0x16 colour (ARGB), 0x17 colour a tick
## ago, 0x18 finished. A control point holds 0-0xb floats, 0xc and 0xd counts.

const TICK := 0.055
const F_EMIT := 1      # still emitting
const F_CARRIER := 2   # emits only while its carrier is there
const F_KEEP := 4      # stays without particles
const F_BONE := 0x10   # sits on a part of the body, not at the feet
const W := 0xffffffff
const RGB := 0xffffff
const TAU_ := 6.2831855
const DEG := PI / 180.0

const T_EXPL_A := [255, 255, 207, 175, 128, 128, 128, 128, 128, 175, 207, 192, 128, 48, 0, 0]
const T_ACID_R := [0.0, 0.85, 0.93, 1.0, 0.97, 0.93, 0.87, 0.8, 0.73, 0.65, 0.55, 0.43, 0.3, 0.2, 0.0, 0.0]
const T_ACID_S := [1.1, 0.85, 0.93, 1.0, 0.97, 0.93, 0.87, 0.8, 0.73, 0.65, 0.55, 0.43, 0.3, 0.2, 0.0, 0.0]
const T_CLAY_IN := [0.0, 0.025, 0.056, 0.092, 0.136, 0.188, 0.251, 0.326, 0.417, 0.525, 0.656, 0.812, 1.0, 1.0, 1.0]
const T_CLAY_A := [0, 128, 255, 255, 255, 255, 255, 255, 255, 160, 80, 32, 0, 0, 0, 0]
const T_MOD_IN := [0, 32, 64, 128, 255, 255, 255, 255, 255, 255, 255, 128, 0, 0, 0, 0]
const T_MOD_OUT := [0, 128, 255, 255, 255, 255, 255, 255, 192, 128, 64, 32, 0, 0, 0, 0]
const T_CAST_A := [0, 255, 255, 255, 255, 255, 255, 255, 224, 192, 128, 64, 32, 16, 0, 0]
const T_CAST_DIV := [0, 32, 64, 112, 160, 208, 255, 255, 224, 192, 128, 64, 32, 16, 0, 0]
const T_CAST_CTL := [0, 32, 64, 112, 160, 208, 255, 0, 32, 64, 112, 160, 208, 255]
const T_BOLT_A := [0, 80, 176, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255]
const T_SPARK_A := [0, 64, 128, 255, 255, 255, 255, 255]
const T_FADE_IN := [0, 32, 64, 128, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255]
const T_SPHERE := [0.01, 0.02, 0.03, 0.035, 0.035, 0.035, 0.035, 0.035, 0.035, 0.035, 0.035, 0.035, 0.035, 0.03, 0.02, 0.01]
const T_ANTIMAGIC := [0.01, 0.015, 0.02, 0.03, 0.015, 0.01, 0.5, 0.3]
const T_ORBIT_A := [0, 0, 32, 64, 112, 160, 208, 255]

## Sheets of the types used here. Everything else about a type is in create().
const SHEETS := {
	0x2000: "firesmoke", 0x2002: "explosion", 0x2003: "tendrismoke", 0x2006: "healing",
	0x2007: "poisoncloud", 0x2009: "fireworks", 0x2010: "tendrismoke", 0x2011: "firearrowsmoke",
	0x200c: "acidray", 0x2012: "acidray", 0x2013: "stench", 0x2014: "link", 0x2015: "protectiona", 0x2016: "protectione",
	0x2017: "protectionf", 0x2018: "clayring", 0x2019: "teleport", 0x201a: "antimagic",
	0x201b: "stun", 0x201c: "stun", 0x201d: "stun", 0x201e: "stun", 0x201f: "stun", 0x2020: "stun",
	0x2021: "stun", 0x2022: "stun", 0x2023: "stun", 0x2024: "stun", 0x2025: "stun", 0x2026: "stun", 0x2027: "firesmoke", 0x2028: "casting8", 0x2029: "casting7", 0x202a: "casting4",
	0x202b: "casting2", 0x202c: "casting3", 0x202d: "casting6", 0x202e: "casting1",
	0x2030: "tendrilight", 0x2041: "firearrowsmoke", 0x2042: "acidray", 0x2043: "casting6",
	0x2044: "stun", 0x2045: "stun", 0x2046: "stun", 0x2048: "stun", 0x2049: "link",
	0x204a: "visionfog", 0x204b: "visionfog", 0x204c: "stun", 0x204d: "stun", 0x204e: "rikarrowsmoke",
}

var fx: Node3D            # ELAllodsParticles
var flags := F_EMIT
var type := 0
var ofs := Vector3.ZERO   # from the carrier, or the place itself
var carrier: RefCounted   # ELAllodsParticles.Bearer
var has_carrier := false
var wp := Vector3.ZERO    # place this tick
var dl := Vector3.ZERO    # motion this tick, with two unit vectors across it
var sd := Vector3.ZERO
var upv := Vector3.ZERO
var moved := 0.0
var cc := 100             # chance of a particle, percent
var d0 := 0               # attempts a tick
var d4 := 1000.0          # distance of one more attempt
var d8 := 500             # most particles alive
var dc := 16              # frames
var e4 := 10000           # ticks a frame
var ec := -1              # life of a particle, or the type's own number
var vmin := Vector3.ZERO
var vmax := Vector3.ZERO
var s := 1.0              # size
var a110 := 0.0
var m114 := 0.0
var k118 := 1.0
var k128 := 1.0
var c12c := 0
var v130 := Vector3.ZERO
var bone := 0
## Above 0 the clouds of 204a and 204b lie in a ring on the ground, this share of
## the carrier's reach wide, and `turn` is how far they go round it in a tick.
## Two spots glued to the feet read as burning toes in a duel seen from above.
var around := 0.0
var turn := 0.0
var wind := Vector3.ZERO
var wind_s := 0.0
var add := 0              # drawn additively
var cp: Array = []
var parts: Array = []
var spawn_fn: Callable
var upd_fn: Callable
var ctl_fn: Callable
var rng := RandomNumberGenerator.new()

func rnd() -> int:
	return rng.randi()

static func new_particle() -> Array:
	return [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0, 0, 0, 0, 0, W, W, 0]

static func new_control() -> Array:
	return [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0, 0]

func set_controls(n: int) -> void:
	cp.clear()
	for i in n: cp.append(new_control())

## Every size and spread of the type together.
func scale(k: float) -> void:
	vmin *= k
	vmax *= k
	s *= k
	k128 *= k
	a110 *= k
	d4 *= k

func attach(to: RefCounted) -> void:
	if to == null and carrier != null: ofs = wp
	carrier = to
	has_carrier = to != null

func ground(x: float, y: float) -> float:
	return fx.ground(x, y)

## Emits no more. It ends with its last particle.
func stop() -> void:
	flags &= ~(F_EMIT | F_KEEP)

func live() -> int:
	return parts.size()

## One game tick. False once the emitter is finished.
func update() -> bool:
	if has_carrier and not fx.carrier_valid(carrier): attach(null)
	var np := ofs
	if has_carrier: np += fx.carrier_point(self, carrier)
	dl = np - wp
	wp = np
	moved = dl.length()
	if moved <= 0.001:
		sd = Vector3.ZERO
		upv = Vector3.ZERO
	else:
		sd = Vector3(dl.y, -dl.x, 0.0)
		if sd.length() < 1e-10: sd = Vector3(dl.y - dl.z, -dl.x, dl.x)
		sd = sd.normalized()
		upv = dl.cross(sd).normalized()
	if ctl_fn.is_valid():
		for c: Array in cp: ctl_fn.call(self, c)
	# A particle that ended last tick goes now, once its fade has been drawn.
	var kept := 0
	for i in parts.size():
		var p: Array = parts[i]
		if p[0x18]: continue
		p[4] = p[0]
		p[5] = p[1]
		p[6] = p[2]
		p[0x17] = p[0x16]
		p[7] = p[3]
		p[0x12] = p[0x11]
		if not upd_fn.call(self, p):
			p[0x18] = 1
			p[0] = p[4]
			p[1] = p[5]
			p[2] = p[6]
			p[0x11] = p[0x12]
			p[3] = p[7]
			p[0x16] = p[0x17]
		parts[kept] = p
		kept += 1
	parts.resize(kept)
	return _emit()

func _emit() -> bool:
	var n := maxi(d0, roundi(moved / d4) if d4 != 0.0 else 0)
	if (flags & F_EMIT) and ((flags & F_CARRIER) == 0 or has_carrier):
		var spawned := 0
		for i in n:
			if parts.size() >= d8: break
			if int(rnd() % 100) >= cc: continue
			_spawn(spawned)
			spawned += 1
			# A type that emits nothing more this tick would try for ever.
			if n > 1000 and parts.size() < spawned: break
		if spawned == 0 and cc > 50 and n > 0 and parts.size() < d8: _spawn(0)
	if not has_carrier:
		if (flags & F_KEEP) == 0: return parts.size() != 0
	elif (flags & F_EMIT) == 0 and parts.is_empty():
		return false
	return true

func _spawn(idx: int) -> void:
	var p := new_particle()
	if spawn_fn.call(self, p, idx): push(p)

func push(p: Array) -> void:
	p[4] = p[0]
	p[5] = p[1]
	p[6] = p[2]
	p[7] = p[3]
	p[0x12] = p[0x11]
	p[0x17] = p[0x16]
	parts.append(p)

static func create(host: Node3D, kind: int, seed_value: int) -> ELAllodsEmitter:
	var e := ELAllodsEmitter.new()
	e.fx = host
	e.rng.seed = seed_value
	e.type = kind
	match kind:
		0x2000:
			e.ec = 15; e.dc = 15; e.vmin = Vector3(-0.2, -0.2, -1.0); e.vmax = Vector3(0.2, 0.2, 0.0)
			e.cc = 88; e.d0 = 1; e.d4 = 0.09; e.e4 = 1; e.s = 0.8; e.m114 = 0.94
			e.spawn_fn = sp_fireball; e.upd_fn = up_fireball
		0x2003, 0x2010:
			e.vmin = Vector3(-0.2, -0.2, 0.0); e.vmax = Vector3(0.2, 0.2, 0.0); e.cc = 88; e.d0 = 6
			e.ec = 32; e.dc = 15; e.e4 = 1; e.s = 0.8; e.a110 = 0.3; e.m114 = 0.85
			e.spawn_fn = sp_fire; e.upd_fn = up_fire
			if kind == 0x2010:
				e.d0 = 20; e.d8 = 1500
				e.set_controls(1)
				e.spawn_fn = sp_firewall; e.ctl_fn = ct_firewall
		0x2002:
			e.vmin = Vector3(-0.02, -0.02, -0.02); e.vmax = Vector3(0.02, 0.02, 0.02)
			e.d0 = 60; e.d8 = 600; e.ec = 15; e.e4 = 1; e.s = 0.6; e.a110 = 1.0; e.m114 = 0.8
			e.spawn_fn = sp_blast; e.upd_fn = up_blast; e.ctl_fn = ct_blast
			e.set_controls(15)
			for c: Array in e.cp:
				var d := Vector3.ZERO
				var l := 1.0
				for i in 10:
					d = Vector3(u2(e), rr(e, -1.0, 1.0), rr(e, -1.0, 1.0) + 0.7)
					l = d.length_squared()
					if l < 1.0: break
				d = d / maxf(sqrt(l), 0.0001)
				var k := float(e.rnd()) * 9.313226e-11 + 0.8
				c[3] = d.x * k * 0.8
				c[4] = d.y * k * 0.8
				c[5] = d.z * k * 0.8
				c[7] = 0.4
				c[8] = 0.7
				c[9] = float(e.rnd() % 6)
				c[0xa] = float(e.rnd() & 1)
		0x2006:
			e.add = 1; e.flags |= 3; e.d0 = 40; e.ec = 8; e.e4 = 1; e.s = 0.5
			e.spawn_fn = sp_healing; e.upd_fn = up_healing; e.ctl_fn = ct_healing
		0x2007:
			e.d0 = 1; e.d8 = 0x7fffffff; e.ec = 0xca4; e.dc = 15; e.e4 = 1
			e.spawn_fn = sp_fog; e.upd_fn = up_fog
		0x2009:
			e.vmin = Vector3(-0.1, -0.1, -0.02); e.vmax = Vector3(0.1, 0.1, 0.02); e.cc = 88; e.d0 = 20
			e.e4 = 100; e.a110 = 0.3; e.add = 1
			e.set_controls(3)
			e.spawn_fn = sp_fireworks; e.upd_fn = up_fireworks; e.ctl_fn = ct_fireworks
		0x2011, 0x204e:
			e.ec = 15; e.dc = 15; e.vmin = Vector3(-0.2, -0.2, -0.2); e.vmax = Vector3(0.2, 0.2, 0.2)
			e.d0 = 1; e.d4 = 0.06; e.e4 = 1; e.s = 0.3; e.m114 = 1.03
			e.spawn_fn = sp_arrow; e.upd_fn = up_arrow
		0x2012:
			e.ec = 15; e.dc = 15; e.vmin = Vector3(-1, -1, -1); e.vmax = Vector3(1, 1, 1)
			e.d0 = 1; e.d4 = 0.06; e.e4 = 1; e.s = 0.3
			e.spawn_fn = sp_acidray; e.upd_fn = up_acidray
		0x2013:
			e.flags |= 3; e.vmin = Vector3(-1, -1, -1); e.vmax = Vector3(1, 1, 1); e.cc = 80; e.d0 = 5
			e.ec = 45; e.dc = 15; e.e4 = 3
			e.spawn_fn = sp_stench; e.upd_fn = up_stench
		0x2014:
			e.vmin = Vector3(-0.2, -0.2, -0.2); e.vmax = Vector3(0.2, 0.2, 0.2); e.cc = 80
			e.v130 = Vector3(-10, 0, 0); e.d0 = 10; e.ec = 45; e.dc = 15; e.e4 = 3
			e.spawn_fn = sp_link; e.upd_fn = up_link; e.ctl_fn = ct_link
		0x2015, 0x2016, 0x2017, 0x201a:
			e.add = 1; e.flags |= 3; e.cc = 90; e.d0 = 1; e.ec = 4 if kind == 0x201a else 15
			e.dc = 15; e.vmin = Vector3(-0.2, -0.2, -1.0); e.vmax = Vector3(0.2, 0.2, 0.0); e.e4 = 1
			e.spawn_fn = sp_sphere; e.upd_fn = up_sphere
		0x2018:
			e.add = 1; e.d0 = 80; e.ec = 15; e.e4 = 2
			e.set_controls(10)
			for i in 10:
				var c: Array = e.cp[i]
				c[6] = sin(i * 0.62832)
				c[7] = cos(i * 0.62832)
				c[0xd] = 14
			e.spawn_fn = sp_clay; e.upd_fn = up_clay; e.ctl_fn = ct_clay
		0x2019:
			e.d0 = 20; e.d8 = 320; e.ec = 14; e.e4 = 1
			e.set_controls(1)
			e.spawn_fn = sp_teleport; e.upd_fn = up_teleport; e.ctl_fn = ct_teleport
		0x201b, 0x201c, 0x201d, 0x201e, 0x201f, 0x2020, 0x2021, 0x2022, 0x2023, 0x2024, 0x2025, 0x2026:
			e.flags |= 3; e.d0 = 80; e.ec = 14; e.e4 = 2
			e.spawn_fn = sp_modifier; e.upd_fn = up_modifier; e.ctl_fn = ct_modifier
		0x2027, 0x2028, 0x2029, 0x202a:
			e.flags |= 0x13; e.d0 = 20; e.ec = 5
			e.e4 = 5 if kind in [0x2027, 0x2029] else 1
			if kind == 0x202a: e.d0 = 6; e.add = 1
			e.spawn_fn = sp_castel; e.upd_fn = up_castel; e.ctl_fn = ct_castel
		0x202b, 0x202c, 0x202d, 0x202e:
			e.flags |= 3; e.vmin = Vector3(-0.04, -0.04, -0.04); e.vmax = Vector3(0.04, 0.04, 0.04)
			e.d0 = 10; e.e4 = 1; e.d8 = 600
			e.ec = 2 if kind in [0x202b, 0x202d] else 1
			e.spawn_fn = sp_orbit; e.upd_fn = up_orbit; e.ctl_fn = ct_orbit
		0x200c:
			e.d0 = 0x80; e.d8 = 400; e.e4 = 1; e.a110 = 1.0
			e.set_controls(1)
			e.spawn_fn = sp_column; e.upd_fn = up_column; e.ctl_fn = ct_column
		0x2030:
			e.ec = 15; e.dc = 15; e.vmin = Vector3(-0.2, -0.2, -0.2); e.vmax = Vector3(0.2, 0.2, 0.2)
			e.cc = 88; e.d0 = 250; e.d8 = 600; e.e4 = 1; e.add = 1
			e.set_controls(10)
			e.spawn_fn = sp_lblast; e.upd_fn = up_lblast; e.ctl_fn = ct_lblast
		0x2041, 0x2042:
			e.flags |= 0x13; e.bone = 7; e.d0 = 1; e.ec = 15
			e.spawn_fn = sp_star; e.upd_fn = up_star
		0x2043:
			e.add = 1; e.flags |= 0x13; e.bone = 7; e.d0 = 10; e.d8 = 300
			e.spawn_fn = sp_sparks; e.upd_fn = up_sparks
		0x2044, 0x2045, 0x2046, 0x204c:
			e.add = 1; e.flags |= 0x13; e.bone = 2; e.d0 = 3
			e.ec = {0x2044: 0, 0x2045: 1, 0x2046: 2, 0x204c: 3}[kind]
			e.spawn_fn = sp_vstar; e.upd_fn = up_vstar
		0x2048:
			e.add = 1; e.flags |= 0x13; e.bone = 7; e.d0 = 4; e.d8 = 300
			e.spawn_fn = sp_silence; e.upd_fn = up_silence
		0x2049:
			e.add = 1; e.flags |= 0x13; e.bone = 1; e.d0 = 5; e.d8 = 300
			e.spawn_fn = sp_feeble; e.upd_fn = up_feeble
		0x204a, 0x204b:
			e.add = 1; e.flags |= 3; e.d0 = 8; e.d8 = 300
			e.set_controls(2)
			for i in 2:
				e.cp[i][0xc] = -1
				e.cp[i][0xd] = i
			e.ec = 0xff if kind == 0x204a else 0xff0000
			e.spawn_fn = sp_feet; e.upd_fn = up_feet; e.ctl_fn = ct_feet
		0x204d:
			e.add = 1; e.flags |= 0x12; e.d0 = 1; e.d8 = 300
			e.spawn_fn = sp_wisp; e.upd_fn = up_wisp
		_:
			return null
	return e

static func u01(e: ELAllodsEmitter) -> float:
	return float(e.rnd()) * 2.3283064e-10

static func u2(e: ELAllodsEmitter) -> float:
	return float(e.rnd()) * 4.656613e-10 - 1.0

static func rr(e: ELAllodsEmitter, a: float, b: float) -> float:
	return a + (b - a) * u01(e)

static func ball(e: ELAllodsEmitter) -> Vector3:
	var v := Vector3.ZERO
	for i in 10:
		v = Vector3(u2(e), rr(e, -1.0, 1.0), rr(e, -1.0, 1.0))
		if v.length_squared() < 1.0:
			break
	return v

static func setp(p: Array, v: Vector3) -> void:
	p[0] = v.x
	p[1] = v.y
	p[2] = v.z

static func getp(p: Array) -> Vector3:
	return Vector3(p[0], p[1], p[2])

static func setv(p: Array, i: int, v: Vector3) -> void:
	p[i] = v.x
	p[i + 1] = v.y
	p[i + 2] = v.z

static func getv(p: Array, i: int) -> Vector3:
	return Vector3(p[i], p[i + 1], p[i + 2])

static func alpha(a: int, rgb := RGB) -> int:
	return (clampi(a, 0, 255) << 24) | rgb

static func a_of(p: Array) -> int:
	return (int(p[0x16]) >> 24) & 0xff

static func tab(t: Array, i: int) -> Variant:
	return t[clampi(i, 0, t.size() - 1)]

static func carrier_size(e: ELAllodsEmitter) -> Vector2:
	if not e.has_carrier:
		return Vector2(0.0, 0.1)
	return e.fx.carrier_size(e.carrier)

# FireBall 2000, the thrown ball

static func sp_fireball(e: ELAllodsEmitter, p: Array, idx: int) -> bool:
	p[0x16] = W
	p[0x14] = e.ec
	# The first two pictures are plain pale discs, a blank hole in a close-up.
	p[0x11] = 2
	p[0x13] = e.e4
	setp(p, e.wp)
	var h := e.s * 0.5
	var t := 0.0
	if idx == 0:
		p[0x15] = 1
		p[3] = e.s * 1.2
	else:
		p[3] = h
		p[0x15] = 0
		t = u01(e) - 1.0   # somewhere along this tick's path
	if e.moved <= 1e-5:
		setv(p, 8, Vector3.ZERO)
		return true
	setp(p, getp(p) + e.dl * t)
	var a := rr(e, e.vmin.x - h, e.vmax.x + h)
	var b := rr(e, e.vmin.y - h, e.vmax.y + h)
	var v := e.sd * a + e.upv * b
	setv(p, 8, v)
	if p[0x15] == 0:
		setp(p, getp(p) + v)
	return true

static func up_fireball(e: ELAllodsEmitter, p: Array) -> bool:
	p[0x14] -= 1
	if p[0x14] == 0:
		return false
	p[0x13] -= 1
	if p[0x13] == 0:
		p[0x11] += 1
		if p[0x11] >= e.dc:
			return false
		p[0x13] = e.e4
	p[3] = e.m114 * p[3]
	if p[0x15] == 0:
		setp(p, getp(p) - getv(p, 8))
	else:
		p[0x15] = 0
		p[3] = p[3] * 0.5
	setv(p, 8, getv(p, 8) * 0.95)
	setp(p, getp(p) + getv(p, 8))
	return true

# Fire 2003 and the wall of it, 2010

static func sp_fire(e: ELAllodsEmitter, p: Array, _idx: int) -> bool:
	var k := 0.0
	p[0x16] = W
	p[0x14] = e.ec
	p[0x11] = 8 if e.type == 0x2004 else 0
	p[0x13] = e.e4
	p[3] = e.s
	if e.rnd() % 100 + 1 <= 40:
		p[3] = e.s * 0.5
		k = e.s * 0.3
	var vx := rr(e, e.vmin.x - k, e.vmax.x + k)
	var vy := rr(e, e.vmin.y - k, e.vmax.y + k)
	setv(p, 8, Vector3(vx, vy, 0.0) * 0.5)
	p[0] = e.wp.x + p[8]
	p[1] = e.wp.y + p[9]
	p[2] = e.wp.z + u01(e) * e.a110
	p[0xe] = 0.0
	p[0xf] = 0.0
	p[0x10] = e.a110
	return true

static func up_fire(e: ELAllodsEmitter, p: Array) -> bool:
	p[0x14] -= 1
	if p[0x14] == 0:
		return false
	p[0x13] -= 1
	if p[0x13] == 0:
		p[0x11] += 1
		if p[0x11] >= e.dc:
			return false
		p[0x13] = e.e4
		if p[0x11] > 7:
			if e.type == 0x2003 or e.type == 0x2010:
				return false
			p[0x13] = e.e4 << 2
			if (e.rnd() & 3) == 0:
				return false
		if p[0x11] == 8:
			p[0x10] = p[0x10] * 0.5
	p[2] = p[2] + p[0x10]
	if p[0x11] < 2:
		p[0] += p[8]
		p[1] += p[9]
		p[2] += p[10]
	if p[0x11] < 7:
		p[3] = e.m114 * p[3]
		return true
	p[3] = p[3] * 1.06
	var w: float = p[3] * e.wind_s * 0.15
	setp(p, getp(p) + e.wind * w)
	return true

static func sp_firewall(e: ELAllodsEmitter, p: Array, idx: int) -> bool:
	sp_fire(e, p, idx)
	var t := u2(e)
	p[0] = t * e.v130.x + p[0]
	var y: float = t * e.v130.y + p[1]
	p[1] = y
	p[2] = p[2] - e.wp.z + e.ground(p[0], y)
	return true

static func ct_firewall(e: ELAllodsEmitter, _c: Array) -> void:
	var n := maxi(6, roundi(e.v130.length() * 20.0 / maxf(e.k128, 0.01)))
	e.d0 = mini(n, e.d8 >> 4)

# FireBlast 2002, the ball's explosion

static func sp_blast(e: ELAllodsEmitter, p: Array, _idx: int) -> bool:
	var k := int(e.rnd() % 0x1d) - 0xe
	p[0x16] = W
	if e.live() == 0 and int(e.cp[0][0xc]) == 1:
		p[0x15] = -1
		setp(p, e.wp)
		p[0x11] = 15
		p[3] = 0.0
		return true
	if k >= 0:
		var c: Array = e.cp[k]
		p[0x11] = e.rnd() % 3
		if c[9] == 0.0:
			p[0x11] = 8
		var f := u01(e)
		var base := e.wp + Vector3(c[0], c[1], c[2])
		p[0] = base.x
		p[1] = base.y
		p[2] = base.z - f * c[5] * e.s
		p[3] = (float(c[6]) * 0.14285715 + 0.3) * (0.3 - f * 0.15) * (float(e.rnd()) * 1.8626451e-10 + 0.7)
		p[3] = p[3] * float(c[0xa] + 1.0) * e.s
		setv(p, 8, Vector3(rr(e, e.vmin.x, e.vmax.x), rr(e, e.vmin.y, e.vmax.y), rr(e, e.vmin.z, e.vmax.z)))
		p[0x15] = -2
		p[0xb] = p[3]
		p[0xc] = float(p[0x11])
		p[0xd] = float(e.rnd()) * 8.149072e-11 + 0.35
		return true
	p[0x14] = 0
	var v := ball(e)
	var q := 1.0 - v.length_squared()
	var cs: Array = e.cp[0]
	setp(p, e.wp + v * e.s * float(cs[6] if cs[6] != 0.0 else 1.0))
	p[3] = 0.0
	var lim := float(int(cs[0xc]) / 7) + 0.2
	p[0x15] = -2
	if q < lim:
		p[0x11] = 8
		p[0xb] = e.s * (float(e.rnd()) * 9.313226e-11 + 0.8) * 0.6
		p[0xc] = float(p[0x11])
		p[0xd] = float(e.rnd()) * 8.149072e-11 + 0.35
		return true
	p[0x11] = e.rnd() % 3
	p[0xb] = e.s * (float(e.rnd()) * 9.313226e-11 + 0.8) * 0.6
	p[0xc] = float(p[0x11])
	p[0xd] = (q * 0.35) / lim + float(e.rnd()) * 8.149072e-11 * 0.5 + 0.175
	return true

static func up_blast(e: ELAllodsEmitter, p: Array) -> bool:
	if p[0x15] < 0:
		if p[0x11] < 0xe and p[0x15] == -2:
			p[0x14] += 1
			setp(p, getp(p) + getv(p, 8))
			var sz: float = p[0xb]
			if p[0x11] < 8:
				p[3] = sz * 1.01
			else:
				p[3] = sz * 1.03
			p[0xc] = p[0xc] + p[0xd]
			p[0xd] = p[0xd] * 1.02
			p[0x11] = roundi(p[0xc])
			p[0xb] = p[3]
			var d := float(e.cp[0][8]) - 0.03
			setv(p, 8, getv(p, 8) * d)
			p[0x16] = alpha(tab(T_EXPL_A, p[0x11]))
			return true
		if p[0x15] == -1:
			# The flash: 2.3 s, blinking on alternate ticks while debris flies.
			if p[3] == 0.0:
				p[3] = e.s * 2.3
			else:
				p[3] = 0.0
			return int(e.cp[0][0xc]) < 3
		return false
	return false

static func ct_blast(e: ELAllodsEmitter, c: Array) -> void:
	c[0xc] = int(c[0xc]) + 1
	c[6] = c[6] + c[7]
	c[7] = c[8] * c[7]
	if c[0xc] > 6:
		e.flags &= ~F_EMIT
	c[0] += e.s * c[3]
	c[1] += e.s * c[4]
	c[2] += e.s * c[5]
	c[3] *= 0.75
	c[4] *= 0.75
	c[5] = c[5] * 0.75 - 0.03

# Healing 2006

static func sp_healing(e: ELAllodsEmitter, p: Array, _idx: int) -> bool:
	if e.cp.is_empty():
		if not e.has_carrier:
			return false
		var n := roundi(e.s * 6.0 + 2.0)
		e.d0 = n
		if n == 0:
			return false
		e.set_controls(n)
		var step := DEG * (360.0 / n)
		var cs := carrier_size(e)
		var r := cs.y
		var c0 := Vector3(0, 0, cs.x - r)
		var ang := 0.0
		var r11 := r * 1.1
		var h2 := r + r
		e.a110 = r11 * 0.027777778 + r11 * 0.027777778
		e.m114 = (e.s + 1.0) * 0.0069444445
		for c: Array in e.cp:
			c[0xc] = 0
			c[0xd] = 0x24
			var z := rr(e, h2 * -0.1, h2 * 0.1)
			c[6] = c0.x
			c[7] = c0.y
			c[8] = c0.z + z
			c[0] = c[6]
			c[1] = c[7]
			c[2] = c[8]
			c[3] = 0.0
			c[4] = ang
			c[5] = (h2 - z) * 0.027777778
			ang += step
		e.c12c = 0
		e.d0 = e.d0 * 3
	var n := e.cp.size()
	if n < e.c12c:
		# sparkle next to a random stream head
		var c: Array = e.cp[e.rnd() % n]
		p[0x16] = W
		p[0x11] = 8
		p[0x14] = 8
		p[0x13] = 1
		p[0x15] = -1
		var j: float = c[3] * 0.15
		p[0] = rr(e, -j, j) + c[0] + e.wp.x
		p[1] = rr(e, -j, j) + c[1] + e.wp.y
		p[2] = c[2] - u01(e) * -j + e.wp.z - j
		p[3] = (e.s + 1.0) * 0.07
		return true
	if e.c12c != n:
		var c: Array = e.cp[e.c12c]
		p[0x16] = W
		p[0x11] = 0
		p[0x14] = 36
		p[0x13] = 1
		p[0x15] = e.c12c
		p[0] = c[0] + e.wp.x
		p[1] = c[1] + e.wp.y
		p[2] = c[2] + e.wp.z
		p[3] = (e.s + 1.0) * 0.1
		e.c12c += 1
		return true
	e.c12c += 1
	return false

static func up_healing(e: ELAllodsEmitter, p: Array) -> bool:
	p[0x14] -= 1
	if p[0x14] == 0:
		if p[0x15] >= 0 and p[0x15] != 0x10000:
			p[0x15] = 0x10000   # the head ends as a fading sparkle
			p[0x14] = 8
			return true
		return false
	if p[0x15] == 0x10000:
		p[0x16] = alpha(a_of(p) - 30)
		return true
	if p[0x15] >= 0:
		p[0x11] += 1
		if p[0x11] > 7:
			p[0x11] = 0
		p[0x13] = 1
		if p[0x14] < 0x12:
			p[3] = p[3] - e.m114
		else:
			p[3] = e.m114 + p[3]
		var c: Array = e.cp[p[0x15]]
		p[0] = e.wp.x + c[0]
		p[1] = e.wp.y + c[1]
		p[2] = e.wp.z + c[2]
		return true
	p[0x11] += 1
	p[0x16] = alpha(a_of(p) - 30)
	return a_of(p) > 0

static func ct_healing(e: ELAllodsEmitter, c: Array) -> void:
	c[0xd] = int(c[0xd]) - 1
	if c[0xd] == 0:
		e.flags &= ~F_EMIT
		return
	if c[0xd] < 0x12:
		c[3] = c[3] - e.a110
	else:
		c[3] = e.a110 + c[3]
	c[4] = c[4] + DEG * 10.0
	c[0] = sin(c[4]) * c[3] + c[6]
	c[1] = cos(c[4]) * c[3] + c[7]
	c[2] = c[5] + c[2]

# PoisonFog 2007

static func sp_fog(e: ELAllodsEmitter, _p: Array, _idx: int) -> bool:
	if e.live() != 0:
		return false
	var r := e.s
	var n := int(r)
	for iy in range(-n, n + 1):
		for ix in range(-n, n + 1):
			var x := u01(e) * 0.5 - 0.25 + ix
			var y := u01(e) * 0.5 - 0.25 + iy
			if x * x + y * y >= r * r:
				continue
			var q := new_particle()
			q[0] = x + e.ofs.x
			q[1] = y + e.ofs.y
			q[3] = float(e.rnd()) * 1.1641532e-10 + 1.0 - 0.25
			q[2] = e.ground(q[0], q[1]) + q[3]
			q[0x16] = W if e.type == 0x2008 else alpha(mini(255, roundi(e.k118 * 160.0)))
			q[0x14] = e.ec
			q[0x11] = e.rnd() % e.dc
			q[0x13] = e.e4
			e.push(q)
	return false

static func up_fog(e: ELAllodsEmitter, p: Array) -> bool:
	p[0x13] -= 1
	if p[0x13] == 0:
		p[0x11] += 1
		if p[0x11] >= e.dc:
			p[0x11] = 0
		p[0x13] = e.e4
	if (e.flags & F_EMIT) == 0:
		var a := a_of(p)
		if a < 10:
			return false
		var k := maxi(1, roundi(e.k118 * 4.5))
		p[0x16] = alpha(a - k, 0xffaf7f if e.type == 0x2008 else RGB)
	return true

# Fireworks 2009

static func sp_fireworks(e: ELAllodsEmitter, p: Array, _idx: int) -> bool:
	var ci := e.rnd() % e.cp.size()
	p[0x16] = W
	setp(p, e.wp)
	if e.live() == 0:
		p[3] = 0.0
		p[0x15] = 1
		p[0x11] = 15
		return true
	p[0x15] = 0
	var c: Array = e.cp[ci]
	p[0x11] = e.rnd() % 12
	var sz := e.s * 0.2
	p[0x14] = 20
	if int(c[0xd]) > 0:
		p[0x14] = 0x7fffffff
		var yaw: float = DEG * (float(e.rnd()) * 9.313226e-09 - 20.0) + c[0]
		var pitch: float = DEG * (float(e.rnd()) * 4.656613e-09 - 10.0) + c[1]
		var sp: float = float(e.rnd()) * 4.656613e-11 + c[2] - 0.1
		p[0xe] = sin(yaw) * sin(pitch) * sp * e.a110
		p[0xf] = cos(yaw) * sin(pitch) * sp * e.a110
		p[0x10] = cos(pitch) * sp * e.a110
		p[0] = rr(e, e.vmin.x, e.vmax.x) + p[0]
		p[1] = rr(e, e.vmin.y, e.vmax.y) + p[1]
		p[2] = rr(e, e.vmin.z, e.vmax.z) + p[2]
		p[3] = 0.0
		p[8] = sz
		return true
	p[0x14] = 1
	p[0xe] = 0.0
	p[0xf] = 0.0
	p[0x10] = 0.0
	p[0] = rr(e, e.vmin.x * 0.5, e.vmax.x * 0.5) + p[0]
	p[1] = rr(e, e.vmin.y * 0.5, e.vmax.y * 0.5) + p[1]
	p[3] = e.s * 0.01
	return true

static func up_fireworks(e: ELAllodsEmitter, p: Array) -> bool:
	if p[0x15] != 0:
		if (e.flags & F_EMIT) == 0:
			p[3] = 0.0
			return false
		p[3] = (float(e.rnd()) * 6.2864277e-11 + 0.03) * e.s
		return true
	if a_of(p) < 10:
		return false
	p[0x14] -= 1
	if p[0x14] < 1:
		return false
	var sz: float = p[8]
	p[8] = sz * 0.9
	setp(p, getp(p) + getv(p, 0xe))
	var f: int = p[0x11]
	p[0x11] = ((f + 1) & 3) | (f & ~3)
	p[3] = sz * 0.9
	p[0x16] = alpha(a_of(p) - 9)
	p[0x10] = p[0x10] - e.a110 * 0.06
	return true

static func ct_fireworks(e: ELAllodsEmitter, c: Array) -> void:
	if int(c[0xd]) < 1:
		c[0xc] = int(c[0xc]) - 1
		if int(c[0xc]) < 1:
			c[0xd] = e.rnd() % 7 + 1
			c[0] = DEG * float(e.rnd()) * 8.381903e-08
			c[1] = DEG * float(e.rnd()) * 2.3283064e-09
			c[2] = float(e.rnd()) * 1.3969838e-10 + 0.4
	else:
		c[0xd] = int(c[0xd]) - 1
		if c[0xd] == 0:
			c[0xc] = e.rnd() % 0x22 + 3

# FireArrow 2011 and Tka Rik's 204e

static func sp_arrow(e: ELAllodsEmitter, p: Array, idx: int) -> bool:
	p[0x16] = W
	p[0x14] = e.ec
	p[0x13] = e.e4
	setp(p, e.wp)
	p[3] = 1.0
	var t := 0.0
	if idx == 0 and e.c12c == 0:
		e.c12c = 1
		p[0x15] = 2   # the head
		p[0x11] = 0
		p[3] = e.s * 0.4
	else:
		p[3] = e.s * 0.2
		t = u01(e) - 1.0
		p[0x15] = 0
		if e.rnd() % 100 > 0x46:
			p[0x15] = 1
		p[0x11] = (e.rnd() & 1) + 2
	if e.moved <= 1e-5:
		setv(p, 8, Vector3.ZERO)
		return true
	setp(p, getp(p) + e.dl * t)
	var a := rr(e, e.vmin.x, e.vmax.x)
	var b := rr(e, e.vmin.y, e.vmax.y)
	var v := e.sd * a + e.upv * b
	setv(p, 8, v)
	if p[0x15] == 0:
		setp(p, getp(p) + v)
	return true

static func up_arrow(e: ELAllodsEmitter, p: Array) -> bool:
	if p[0x15] == 2:
		setp(p, e.dl + e.wp)
		p[0x11] = e.rnd() % 3
		return (e.flags & F_EMIT) != 0
	p[0x14] -= 1
	if p[0x14] == 0:
		return false
	p[0x13] -= 1
	if p[0x13] == 0:
		p[0x11] += 1
		if p[0x11] >= e.dc:
			return false
		p[0x13] = e.e4
	if p[0x15] == 0:
		p[3] = p[3] * 1.4 if p[0x11] < 6 else e.m114 * p[3]
		setp(p, getp(p) - getv(p, 8))
		setv(p, 8, getv(p, 8) * 1.1)
		setp(p, getp(p) + getv(p, 8))
		return true
	if p[0x11] < 6:
		p[3] = p[3] * 1.4
	setv(p, 8, getv(p, 8) * 0.95)
	return true

# AcidRay 2012

static func sp_acidray(e: ELAllodsEmitter, p: Array, _idx: int) -> bool:
	p[0x16] = W
	p[0x14] = e.ec
	p[0x13] = e.e4
	setp(p, e.wp)
	p[3] = 1.0
	var t := u01(e) - 1.0
	p[0x15] = 0
	p[0x11] = e.rnd() & 1
	if e.moved <= 1e-5:
		setv(p, 8, Vector3.ZERO)
	else:
		setp(p, getp(p) + e.dl * t)
		setv(p, 8, e.sd * u2(e) + e.upv * u2(e))
	setv(p, 0xe, getp(p))
	var age: int = e.ec - p[0x14]
	setp(p, getv(p, 0xe) + getv(p, 8) * e.s * float(tab(T_ACID_R, age)))
	p[3] = float(tab(T_ACID_S, age)) * e.s
	return true

static func up_acidray(e: ELAllodsEmitter, p: Array) -> bool:
	p[0x14] -= 1
	if p[0x14] == 0:
		return false
	var age: int = e.ec - p[0x14]
	setp(p, getv(p, 0xe) + getv(p, 8) * e.s * float(tab(T_ACID_R, age)))
	p[3] = float(tab(T_ACID_S, age)) * e.s
	p[0x13] -= 1
	if p[0x13] == 0:
		p[0x11] += 1
		if p[0x11] >= e.dc:
			return false
		p[0x13] = e.e4
	return true

# Stench 2013

static func sp_stench(e: ELAllodsEmitter, p: Array, _idx: int) -> bool:
	if e.cp.is_empty():
		if not e.has_carrier:
			return false
		var cs := carrier_size(e)
		e.set_controls(1)
		e.cp[0][2] = cs.x
		e.cp[0][6] = cs.y * 0.3
		e.cp[0][8] = cs.y + cs.y
		e.d0 = maxi(1, roundi(e.s * 5.0))
	var c: Array = e.cp[0]
	var rad: float = c[6]
	var h: float = c[8]
	var r := u01(e) * rad
	var a := u01(e) * TAU_
	var turn := (r * 0.3) / maxf(rad, 0.0001)
	p[0x16] = W
	p[0x11] = 0
	p[0x14] = e.ec
	p[0x13] = e.e4
	setv(p, 8, Vector3(sin(a) * r, cos(a) * r, 0.0))
	p[0xe] = sin(turn)
	p[0xf] = cos(turn)
	p[0x10] = rr(e, h * 0.02, h * 0.03)
	setp(p, e.wp + Vector3(c[0], c[1], c[2]) + getv(p, 8))
	p[3] = rad * 0.7 * e.s
	return true

static func up_stench(e: ELAllodsEmitter, p: Array) -> bool:
	p[0x14] -= 1
	if p[0x14] == 0:
		return false
	p[0x13] -= 1
	if p[0x13] == 0:
		p[0x11] += 1
		if p[0x11] >= e.dc:
			return false
		p[0x13] = e.e4
	setp(p, getp(p) - getv(p, 8))
	var vx: float = p[8]
	p[8] = p[0xf] * vx - p[9] * p[0xe]
	p[9] = p[9] * p[0xf] + vx * p[0xe]
	p[10] = p[0x10] + p[10]
	p[0x10] = p[0x10] * 1.02
	setp(p, getp(p) + getv(p, 8))
	p[3] = p[3] * 1.01
	if p[0x14] < 8:
		p[0x16] = alpha(a_of(p) - 32)
	return true

# Link 2014

static func sp_link(e: ELAllodsEmitter, p: Array, _idx: int) -> bool:
	if e.cp.is_empty():
		e.set_controls(4)
		var len := e.v130.length()
		e.cp[0][6] = len
		e.cp[0][7] = 1.0 / maxf(len, 0.0001)
		var a := Vector3(e.v130.y, -e.v130.x, 0.0)
		if a.length() < 1e-10:
			a = Vector3(e.v130.y - e.v130.z, -e.v130.x, e.v130.x)
		a = a.normalized()
		var b := a.cross(e.v130).normalized()
		var d := e.v130 / maxf(len, 0.0001)
		e.cp[1][6] = d.x; e.cp[1][7] = d.y; e.cp[1][8] = d.z
		e.cp[2][6] = a.x; e.cp[2][7] = a.y; e.cp[2][8] = a.z
		e.cp[3][6] = b.x; e.cp[3][7] = b.y; e.cp[3][8] = b.z
		e.cp[0][0xd] = 0xff
	p[0x16] = RGB
	var x := u2(e)
	var y := u2(e)
	setv(p, 8, Vector3(x * e.vmin.x, y * e.vmin.y, u2(e) * e.vmin.z))
	var r := sqrt(x * x + y * y)
	p[0xb] = cos(r * 0.2)
	p[0xc] = sin(r * 0.2)
	if (e.rnd() & 3) != 0 or r >= 0.5:
		p[0xf] = rr(e, 0.17, 0.25) * e.k118
		p[0x10] = rr(e, 0.1, 0.12) * e.s
	else:
		p[0xf] = rr(e, 0.1, 0.12) * e.k118
		p[0x10] = rr(e, 0.1, 0.125) * e.s
	p[0xe] = 0.0
	p[3] = p[0x10]
	p[0x11] = e.rnd() % (e.dc + 1)
	setp(p, e.wp)
	return true

static func up_link(e: ELAllodsEmitter, p: Array) -> bool:
	p[0x11] = (p[0x11] + 1) % e.dc
	var along: float = p[0xf] + p[0xe]
	p[0xe] = along
	var c0: Array = e.cp[0]
	if c0[6] < along:
		return false
	var t: float = along * c0[7]
	var vx: float = p[8]
	var vy: float = p[9]
	var sp: float = vx * p[0xc] + vy * p[0xb]
	p[8] = p[0xb] * vx - vy * p[0xc]
	p[9] = sp
	var d := Vector3(e.cp[1][6], e.cp[1][7], e.cp[1][8])
	var a := Vector3(e.cp[2][6], e.cp[2][7], e.cp[2][8])
	var b := Vector3(e.cp[3][6], e.cp[3][7], e.cp[3][8])
	var arc: float = 0.9 * c0[6] * (0.25 - (t - 0.5) * (t - 0.5))
	var pos: Vector3 = e.wp + e.v130 * t + a * p[8] + b * sp + d * p[10] + Vector3(0, 0, arc)
	setp(p, pos)
	p[3] = p[0x10]
	p[0x16] = alpha(mini(int(c0[0xd]), roundi(minf(t, 1.0 - t) * 4.0 * 255.0)))
	return true

static func ct_link(e: ELAllodsEmitter, c: Array) -> void:
	if (e.flags & F_EMIT) == 0:
		c[0xd] = int(c[0xd]) - 0x10
	c[0xd] = maxi(0, int(c[0xd]))

# Protection spheres 2015-2017 and 201a

static func _sphere_base(e: ELAllodsEmitter) -> void:
	var cs := carrier_size(e)
	var rad := cs.y * 1.2
	if e.cp.is_empty():
		e.set_controls(2)
		e.cp[1][6] = cos(0.01)
		e.cp[1][7] = sin(0.01)
		e.cp[1][0] = 0.0
		e.cp[1][1] = 0.0
		e.cp[1][2] = 0.0
		e.cp[0][2] = cs.x
		e.cp[0][6] = rad
	var c: Array = e.cp[0]
	c[2] = cs.x * 0.1 + c[2] * 0.9
	c[6] = c[6] * 0.9 + rad * 0.1
	e.d0 = roundi(e.s * (24.0 if e.type == 0x201a else 6.0))
	var m: Array = e.cp[1]
	m[0] = m[0] * 0.7 + e.dl.x
	m[1] = m[1] * 0.7 + e.dl.y
	m[2] = m[2] * 0.7 + e.dl.z
	c[8] = Vector3(m[0], m[1], m[2]).length()
	if c[8] < 0.01:
		c[8] = 0.0

static func _sphere_squash(e: ELAllodsEmitter, v: Vector3) -> Vector3:
	var c: Array = e.cp[0]
	var m: Array = e.cp[1]
	if c[8] <= 0.01:
		return v
	var dir := Vector3(m[0], m[1], m[2]) / float(c[8])
	var k := clampf(-v.dot(dir) / maxf(v.length(), 0.0001), 0.0, 1.0)
	return v - dir * v.dot(dir) * k * minf(c[8], 1.0)

static func _sphere_size(e: ELAllodsEmitter, p: Array) -> void:
	var rad: float = e.cp[0][6]
	match e.type:
		0x2017: p[3] = float(tab(T_SPHERE, p[0x14])) * p[0xe] * rad * 2.0
		0x201a: p[3] = float(tab(T_ANTIMAGIC, p[0x14])) * p[0xe] * rad
		0x2016: p[3] = float(tab(T_SPHERE, p[0x14])) * p[0xe] * rad
		_: p[3] = float(tab(T_SPHERE, p[0x14])) * p[0xe] * rad * 1.6

static func sp_sphere(e: ELAllodsEmitter, p: Array, idx: int) -> bool:
	if idx == 0:
		if not e.has_carrier:
			return false
		_sphere_base(e)
	if e.cp.is_empty():
		return false
	var rad: float = e.cp[0][6]
	var k: float
	if e.rnd() % 11 == 0:
		k = u01(e) + (2.5 if e.type == 0x201a else 3.5 if e.type == 0x2016 else 1.5)
	else:
		k = float(e.rnd()) * 1.3969838e-10 + 0.7
	p[0xe] = k
	var v := ball(e)
	v = v * ((rad * 0.65) / maxf(v.length(), 0.0001))
	setv(p, 8, v)
	p[0x16] = W
	p[0x11] = e.rnd() % 11
	p[0x14] = e.ec
	p[0x13] = 1
	setp(p, e.wp + Vector3(0, 0, e.cp[0][2]) + _sphere_squash(e, v))
	_sphere_size(e, p)
	return true

static func up_sphere(e: ELAllodsEmitter, p: Array) -> bool:
	p[0x14] -= 1
	if p[0x14] == 0:
		return false
	p[0x11] = (p[0x11] + 1) % e.dc
	var cs: float = e.cp[1][6]
	var sn: float = e.cp[1][7]
	var vx: float = p[8]
	p[8] = cs * vx - sn * p[9]
	p[9] = vx * sn + cs * p[9]
	setp(p, e.wp + Vector3(0, 0, e.cp[0][2]) + _sphere_squash(e, getv(p, 8)))
	_sphere_size(e, p)
	return true

# ClayRing 2018

static func sp_clay(e: ELAllodsEmitter, p: Array, idx: int) -> bool:
	var k: int = e.cp[0][0xd]
	p[0x16] = alpha(tab(T_CLAY_A, k))
	p[0x14] = e.ec
	p[0x11] = 1
	p[0x13] = e.e4
	if k == 0xd and idx < e.cp.size():
		setv(p, 8, Vector3.ZERO)
		p[3] = 0.2
		p[0x11] = 0
		p[0x15] = idx
		return true
	var c: Array = e.cp[e.rnd() % e.cp.size()]
	p[0x14] = 5
	var t := u01(e)
	var cur := Vector3(c[0], c[1], c[2])
	var prev := Vector3(c[3], c[4], c[5])
	setv(p, 8, cur * t + prev * (1.0 - t))
	p[0xb] = float(e.rnd()) * 4.656613e-11 - 0.1
	p[0xc] = float(e.rnd()) * 4.656613e-11 - 0.1
	p[0xd] = float(e.rnd()) * 4.656613e-11 - 0.1
	setp(p, getv(p, 8))
	p[3] = 0.1
	p[0x15] = -1
	return true

static func up_clay(e: ELAllodsEmitter, p: Array) -> bool:
	p[0x14] -= 1
	if p[0x14] == 0:
		return false
	if p[0x11] == 0 and p[0x15] >= 0:
		if int(e.cp[0][0xd]) < 0: return false
		p[0x16] = alpha(tab(T_CLAY_A, e.cp[0][0xd]))
		var c: Array = e.cp[p[0x15]]
		setp(p, Vector3(c[0], c[1], c[2]))
		p[3] = 0.2
		p[0x14] = 2
		return true
	p[0x13] -= 1
	if p[0x13] == 0:
		p[0x11] += 1
		if p[0x11] >= e.dc:
			return false
		p[0x13] = e.e4
	p[0xb] *= 0.9
	p[0xc] *= 0.9
	p[0xd] *= 0.9
	p[0] = p[8] + p[0xb]
	p[1] = p[9] + p[0xc]
	p[2] = p[10] + p[0xd]
	p[3] = p[3] * 0.9
	p[0x16] = alpha(a_of(p) - 0x30)
	return true

static func ct_clay(e: ELAllodsEmitter, c: Array) -> void:
	c[0xd] = int(c[0xd]) - 1
	var k: int = c[0xd]
	if k < 0:
		e.flags &= ~F_EMIT
		return
	c[3] = c[0]
	c[4] = c[1]
	c[5] = c[2]
	var f: float
	if e.s >= 0.0:
		f = float(tab(T_CLAY_IN, 13 - k))
	else:
		f = float(tab(T_CLAY_IN, k))
	var sz := absf(e.s)
	c[0] = sz * c[6] * f + e.wp.x
	c[1] = sz * c[7] * f + e.wp.y
	c[2] = maxf(e.ground(c[0], c[1]), e.ofs.z) + 1.0
	var x: float = c[6]
	c[6] = c[7] * 0.31225 + c[6] * 0.95
	c[7] = c[7] * 0.95 - x * 0.31225
	if c[3] == 0.0 and c[4] == 0.0:
		c[3] = c[0]
		c[4] = c[1]
		c[5] = c[2]

# Teleport 2019

static func sp_teleport(e: ELAllodsEmitter, p: Array, _idx: int) -> bool:
	p[0x16] = W
	p[0x14] = e.ec
	p[0x11] = 0
	p[0x13] = e.e4
	var sz := absf(e.s)
	var f := (u01(e) + 1.0) * u01(e) * 0.5
	var a := float(e.rnd()) * 1.4629215e-09
	p[0] = sz * f * sin(a) + e.wp.x
	p[1] = sz * f * cos(a) + e.wp.y
	p[3] = 0.0
	p[2] = (float(e.rnd()) * 4.656613e-11 - 0.4) * sz + e.wp.z
	p[0xb] = (2.0 - f) * 0.2
	if u01(e) <= f:
		p[0x11] = e.rnd() & 3
	else:
		p[0x11] = e.rnd() % 12 + 4
	if e.s <= 0.0:
		p[0x16] = RGB
		p[8] = 0.8333333
		p[0x15] = 19
		p[10] = ((1.0 - f) + 3.0) * sz * 2.25
	else:
		p[8] = 1.2
		p[0x15] = 0
		p[10] = ((1.0 - f) + 3.0) * sz * 0.15
	p[2] = p[10] + p[2]
	return true

static func up_teleport(e: ELAllodsEmitter, p: Array) -> bool:
	p[0x14] -= 1
	if p[0x14] == 0:
		return false
	p[0x13] -= 1
	if p[0x13] == 0:
		p[0x11] += 1
		if p[0x11] == 4:
			p[0x11] = 0
		if p[0x11] == 0x10:
			p[0x11] = 4
		p[0x13] = e.e4
	p[2] = p[2] - p[10]
	p[10] = p[8] * p[10]
	p[2] = p[10] + p[2]
	p[3] = 0.0 if p[0x14] == 1 else p[0xb]
	p[0x16] = alpha(mini(255, a_of(p) + int(p[0x15])))
	return true

static func ct_teleport(e: ELAllodsEmitter, c: Array) -> void:
	c[0xd] = int(c[0xd]) + 1
	if int(c[0xd]) > 0x23:
		e.flags &= ~F_EMIT

# Column 200c: acid that shoots up, falls and splashes over the ground

static func sp_column(e: ELAllodsEmitter, p: Array, _idx: int) -> bool:
	var k := int(e.cp[0][0xd])
	var a := u01(e) * TAU_
	var r := u01(e) * e.s * 0.2
	p[0xe] = sin(a) * e.s * 0.2
	p[0xf] = cos(a) * e.s * 0.2
	setp(p, e.wp + Vector3(sin(a) * r, cos(a) * r, u01(e) * 2.0 * e.s))
	p[3] = e.s * 0.2
	p[0x10] = (11 - k) * e.s * 0.1
	p[0x14] = 41 - k
	p[0x15] = 0
	p[0x11] = k / 3
	p[0x16] = alpha(mini(255, 1 << mini(2 * k, 8)))
	return true

static func up_column(e: ELAllodsEmitter, p: Array) -> bool:
	p[0x14] -= 1
	if p[0x14] <= 0: return false
	if p[0x15] == 0:
		p[0x10] = p[0x10] * 0.85 - 0.055
		p[2] += p[0x10]
		p[0x16] = alpha(mini(255, a_of(p) + 48))
		if p[0x10] < 0.0 and p[2] < e.s * 0.5 + e.wp.z:
			p[0x15] = 1
			p[0xe] *= absf(p[0x10])
			p[0xf] *= absf(p[0x10])
		return true
	if p[0x11] >= 14: return false
	p[0x11] += 1
	p[0] += p[0xe]
	p[1] += p[0xf]
	p[0xe] *= 0.85
	p[0xf] *= 0.85
	p[3] *= 1.13
	p[0x16] = alpha(a_of(p) - 16)
	return true

static func ct_column(e: ELAllodsEmitter, c: Array) -> void:
	c[0xd] = int(c[0xd]) + 1
	if e.d0 > 8: e.d0 >>= 1
	if int(c[0xd]) >= 13: e.flags &= ~F_EMIT

# Modifier 201b: symbols that close in, or burst out

static func sp_modifier(e: ELAllodsEmitter, p: Array, idx: int) -> bool:
	p[0x16] = W
	p[0x14] = e.ec
	p[0x13] = e.e4
	if e.cp.is_empty():
		if not e.has_carrier:
			return false
		var n := maxi(1, int(absf(e.s)))
		e.set_controls(n)
		var cs := carrier_size(e)
		var rad := cs.y + cs.y
		var zoff := cs.y
		var axis := Vector3(0, 0, 1)
		e.vmin.x = zoff
		for c: Array in e.cp:
			c[0xd] = 0
			var v := Vector3.ZERO
			for i in 20:
				v = Vector3(u2(e), u2(e), u2(e))
				v -= axis * axis.dot(v)
				if v.length_squared() > 0.0:
					break
			var k := rad / maxf(v.length(), 0.0001)
			if e.s < 0.0:
				k *= 0.04347826
			v *= k
			c[6] = v.x
			c[7] = v.y
			c[8] = v.z
			c[0] = v.x + e.wp.x
			c[1] = v.y + e.wp.y
			c[2] = v.z + e.wp.z + zoff
			c[3] = c[0]
			c[4] = c[1]
			c[5] = c[2]
	if int(e.cp[0][0xd]) == 0 and idx < e.cp.size():
		# a head per control point
		p[0x11] = e.type - 0x201b
		p[0x15] = idx
		var c: Array = e.cp[idx]
		setp(p, Vector3(c[0], c[1], c[2]))
		p[3] = 0.125 if e.s >= 0.0 else 0.2
		return true
	var c: Array = e.cp[e.rnd() % e.cp.size()]
	var t := u01(e)
	var cur := Vector3(c[0], c[1], c[2])
	var prev := Vector3(c[3], c[4], c[5])
	setv(p, 8, cur * t + prev * (1.0 - t))
	p[0xb] = float(e.rnd()) * 1.8626451e-11 - 0.04
	p[0xc] = float(e.rnd()) * 1.8626451e-11 - 0.04
	p[0xd] = float(e.rnd()) * 1.8626451e-11 - 0.04
	setp(p, getv(p, 8))
	p[3] = 0.06
	p[0x11] = 12 + (e.rnd() & 3)
	p[0x15] = -1
	return true

static func up_modifier(e: ELAllodsEmitter, p: Array) -> bool:
	p[0x14] -= 1
	if p[0x14] == 0:
		return false
	if p[0x11] < 0xc and p[0x15] >= 0:
		var c: Array = e.cp[p[0x15]]
		setp(p, Vector3(c[0], c[1], c[2]))
		if e.s < 0.0:
			p[3] = p[3] * 0.9345794
			p[0x16] = alpha(tab(T_MOD_OUT, c[0xd]))
		else:
			p[3] = p[3] * 1.07
			p[0x16] = alpha(tab(T_MOD_IN, c[0xd]))
		return true
	p[0x13] -= 1
	if p[0x13] == 0:
		p[0x11] += 1
		if p[0x11] >= e.dc:
			p[0x11] = 12
		p[0x13] = e.e4
	p[0xb] *= 0.9
	p[0xc] *= 0.9
	p[0xd] *= 0.9
	p[0] = p[0xb] + p[8]
	p[1] = p[0xc] + p[9]
	p[2] = p[0xd] + p[10]
	p[3] = p[3] * 0.9
	p[0x16] = alpha(a_of(p) - 0x30)
	return true

static func ct_modifier(e: ELAllodsEmitter, c: Array) -> void:
	c[0xd] = int(c[0xd]) + 1
	if int(c[0xd]) > 10:
		e.flags &= ~F_EMIT
		return
	c[3] = c[0]
	c[4] = c[1]
	c[5] = c[2]
	c[0] = e.wp.x + c[6]
	c[1] = e.wp.y + c[7]
	c[2] = e.wp.z + c[8] + e.vmin.x
	var k := 0.71428573 if e.s >= 0.0 else 1.4
	c[6] *= k
	c[7] *= k
	c[8] *= k

# Charging up fire, lightning, acid and divination 2027-202a

static func sp_castel(e: ELAllodsEmitter, p: Array, _idx: int) -> bool:
	if e.cp.is_empty():
		if not e.has_carrier:
			return false
		var h: float = e.fx.carrier_height(e.carrier)
		var rad := (h * 2.0 if e.type == 0x202a else h * 3.0) * 0.8
		e.set_controls(e.ec + 1)
		var c0: Array = e.cp[0]
		c0[0xc] = 0xff
		c0[0xd] = 6
		c0[6] = rad
		if e.type == 0x202a:
			c0[7] = 0.07
			c0[3] = 1.05
		else:
			c0[7] = 0.08
			c0[3] = 1.07
		c0[0] = 1.0
		for i in range(1, e.ec + 1):
			var c: Array = e.cp[i]
			var a := ball(e) * 10.0
			c[6] = a.x
			c[7] = a.y
			c[8] = a.z
			var b := ball(e) * 0.1
			c[9] = b.x
			c[0xa] = b.y
			c[0xb] = b.z
			c[0] = 0.0
		if e.type == 0x202a:
			# the centre glow
			p[0x16] = RGB
			p[0x11] = 0
			p[0x15] = 1
			setp(p, e.wp)
			p[3] = 0.0
			return true
	var c0: Array = e.cp[0]
	p[0x16] = RGB
	p[0x11] = 14
	p[0x14] = 13
	p[0x15] = 0
	p[0x13] = 1
	var v := Vector3.ZERO
	for i in 20:
		v = Vector3(u2(e), u2(e), u2(e))
		var l := v.length_squared()
		if l <= 1.0 and l > 0.0:
			break
	var k := e.rnd() % (e.e4 * e.ec + 1)
	if k > 0:
		var c: Array = e.cp[(k - 1) % e.ec + 1]
		v += Vector3(c[6], c[7], c[8])
	v = v.normalized()
	setv(p, 8, v)
	var rad: float = c0[6] * 0.6
	p[0xb] = rad
	p[0xc] = rad * (0.03846154 if e.type == 0x202a else 0.07692308)
	p[0xd] = c0[3]
	setp(p, e.wp + v * rad)
	p[3] = (float(e.rnd()) * 1.862645e-10 + 0.6) * c0[7] * rad
	return true

static func up_castel(e: ELAllodsEmitter, p: Array) -> bool:
	var c0: Array = e.cp[0]
	if int(c0[0xc]) == 0:
		return false
	if p[0x15] != 0:
		setp(p, e.wp)
		p[3] = (float(e.rnd()) * 6.984918e-11 + 0.85) * c0[6] * 0.3
		p[0x16] = alpha(int(c0[0xc]))
		return true
	p[0x14] -= 1
	if p[0x14] == 0:
		return false
	var t: Array = T_CAST_DIV if e.type == 0x202a else T_CAST_A
	p[0x16] = alpha(mini(int(tab(t, p[0x14])), int(c0[0xc])))
	if e.type == 0x2027 and (p[0x14] & 3) == 0:
		p[0x11] += 1
	p[0xb] = p[0xb] - p[0xc]
	p[0x11] -= 1
	if p[0x11] < 0:
		p[0x11] = 0
	setp(p, e.wp + getv(p, 8) * float(p[0xb]))
	p[3] = p[3] * p[0xd]
	return true

static func ct_castel(e: ELAllodsEmitter, c: Array) -> void:
	if c[0] == 0.0:
		c[6] = c[9] + c[6]
		c[7] = c[0xa] + c[7]
		c[8] = c[0xb] + c[8]
		c[9] = (c[9] * 0.95 + u01(e) * 0.2 - 0.1) - c[6] * 0.0005
		c[0xa] = (c[0xa] * 0.95 + u01(e) * 0.2 - 0.1) - c[7] * 0.0005
		c[0xb] = (c[0xb] * 0.95 + u01(e) * 0.2 - 0.1) - c[8] * 0.0005
	elif (e.flags & F_EMIT) == 0 or not e.has_carrier:
		if int(c[0xd]) > 0:
			c[0xd] = int(c[0xd]) - 1
		c[0xc] = tab(T_CAST_CTL, int(c[0xd]))

# Charging up the other schools 202b-202e

static func sp_orbit(e: ELAllodsEmitter, p: Array, _idx: int) -> bool:
	if e.cp.size() >= e.ec:
		var ci := e.rnd() % e.ec
		var o: Array = e.cp[ci]
		p[0x16] = W
		p[0x11] = 12
		p[0x14] = 28
		p[0x13] = 1
		p[0x15] = ci
		var f := u01(e)
		p[0xc] = 1.03
		p[0xd] = (float(e.rnd()) * 8.149073e-11 + 0.85) * float(o[5]) * 0.03
		var v := Vector3(rr(e, e.vmin.x, e.vmax.x), rr(e, e.vmin.y, e.vmax.y), rr(e, e.vmin.z, e.vmax.z))
		var prev := Vector3(o[9], o[0xa], o[0xb])
		var cur := Vector3(o[0], o[1], o[2])
		setp(p, prev + v)
		setv(p, 8, cur * (1.0 - f) + prev * f + v)
		p[3] = (float(e.rnd()) * 1.862645e-10 + 0.6) * e.s * 0.2
		return true
	if not e.has_carrier:
		return false
	var cs := carrier_size(e)
	var rad := cs.y * 0.5
	var h: float = e.fx.carrier_height(e.carrier)
	var i := e.cp.size()
	e.cp.append(new_control())
	var o: Array = e.cp[i]
	var ang := (i * PI + i * PI) / e.ec
	var z := h * 0.4
	var turn := 0.3
	var dir := 1.0
	match e.type:
		0x202c:
			turn = 0.5
			z = h * 1.6
			dir = -1.0
		0x202e:
			turn = 0.5
	o[0xc] = 0
	o[0xd] = 1
	o[6] = cos(ang) * rad
	o[7] = sin(ang) * rad
	o[8] = z
	o[0] = e.wp.x + o[6]
	o[1] = e.wp.y + o[7]
	o[2] = e.wp.z + o[8]
	o[9] = o[0]
	o[0xa] = o[1]
	o[0xb] = o[2]
	o[3] = cos(turn)
	o[4] = sin(turn)
	o[5] = dir * h
	p[0x16] = W
	p[0x11] = 0
	p[0x14] = 6
	p[0x13] = 1
	p[0x15] = -1 - i
	setp(p, Vector3(o[0], o[1], o[2]))
	p[3] = 0.0
	return true

static func up_orbit(e: ELAllodsEmitter, p: Array) -> bool:
	if p[0x15] < 0:
		var o: Array = e.cp[-1 - int(p[0x15])]
		setp(p, Vector3(o[0], o[1], o[2]))
		p[3] = (float(e.rnd()) * 9.313226e-11 + 0.8) * e.s * 0.4
		if (e.flags & F_EMIT) == 0 or not e.has_carrier:
			if p[0x14] < 0:
				return false
			p[0x16] = alpha(tab(T_ORBIT_A, p[0x14] + 1))
			p[0x14] -= 1
		return true
	p[0x14] -= 1
	if p[0x14] == 0:
		return false
	if p[0x14] < 7:
		p[0x16] = alpha(tab(T_ORBIT_A, p[0x14]))
	p[0x11] += 1
	if p[0x11] == 0x10:
		p[0x11] = 0xc
	setp(p, getv(p, 8))
	p[3] = p[3] * 0.97
	p[10] = p[10] + p[0xd]
	p[0xd] = p[0xc] * p[0xd]
	return true

static func ct_orbit(e: ELAllodsEmitter, c: Array) -> void:
	var x: float = c[6]
	c[9] = c[0]
	c[0xa] = c[1]
	c[0xb] = c[2]
	c[6] = c[7] * c[4] + c[6] * c[3]
	c[7] = c[3] * c[7] - x * c[4]
	c[0] = e.wp.x + c[6]
	c[1] = e.wp.y + c[7]
	c[2] = e.wp.z + c[8]

# LightningBlast 2030

static func sp_lblast(e: ELAllodsEmitter, p: Array, _idx: int) -> bool:
	if e.cp[0][9] == 0.0:   # first spawn: place the bolt points (set)
		for c: Array in e.cp:
			var r := rr(e, 0.0, 1.0)
			var a := rr(e, 0.0, 6.2831855)
			var v := Vector3(sin(a) * r, cos(a) * r, 0.0) * e.s
			var q := e.wp + v * 0.3
			q.z = e.ground(q.x, q.y)
			var d := Vector3(v.x, v.y, 0.5)
			d = d / sqrt(v.x * v.x + v.y * v.y + 0.25)
			c[0] = q.x
			c[1] = q.y
			c[2] = q.z
			c[3] = d.x * 0.5
			c[4] = d.y * 0.5
			c[5] = d.z * 0.5
			c[6] = q.x
			c[7] = q.y
			c[8] = q.z
			c[9] = 1.0
			c[0xc] = 0
			c[0xd] = 0
	var n := e.cp.size()
	var c0: Array = e.cp[0]
	p[0x16] = W
	if int(c0[0xc]) < n * 2:
		# the bolt points and their glows
		var i := int(c0[0xc]) / 2
		p[0x11] = 0
		p[0x14] = 10
		p[0x13] = int(c0[0xc]) & 1
		p[0x15] = i + 1
		var c: Array = e.cp[i]
		setp(p, Vector3(c[0], c[1], c[2]))
		p[3] = 0.0
		p[0xb] = 0.1
		c0[0xc] = int(c0[0xc]) + 1
		if p[0x13] != 0:
			p[0xb] = (float(e.rnd()) * 2.0954757e-10 + 0.5) * e.s * 0.2
			p[0x11] = (e.rnd() & 3) + 0xc
		else:
			p[0xb] = e.s * 0.4
		p[3] = p[0xb]
		return true
	p[0x15] = 0
	if e.live() < 200 and int(c0[0xd]) < 5:
		# ground sparks around the centre
		p[0x16] = alpha(0x3f)
		p[0x11] = 8
		var f := 1.0 - u01(e) * u01(e)
		var a := float(e.rnd()) * 1.4621765e-09
		setv(p, 0xe, Vector3(cos(a) * f, sin(a) * f, 0.0) * (e.s * 0.3))
		p[0] = e.cp[0][0] + p[0xe]
		p[1] = e.cp[0][1] + p[0xf]
		p[2] = (1.0 - f) * e.s * 0.1 + float(e.cp[0][2])
		p[3] = 0.0
		p[0x13] = 0
		p[0x14] = roundi(9.0 - f * 3.0)
		p[0xb] = (2.0 - f) * (float(e.rnd()) * 9.313226e-12 + 0.1) * e.s
		return true
	# a spark along a falling bolt segment
	var c: Array = e.cp[e.rnd() % n]
	p[0x11] = 1
	p[0x14] = 6
	p[0x13] = 1
	p[0xb] = float(e.rnd()) * 2.3283064e-12 * 3.0 + 0.06
	var f := u01(e)
	setp(p, Vector3(c[0], c[1], c[2]))
	p[3] = 0.0
	setv(p, 8, Vector3(c[0], c[1], c[2]) * f + Vector3(c[6], c[7], c[8]) * (1.0 - f))
	return true

static func up_lblast(e: ELAllodsEmitter, p: Array) -> bool:
	p[0x14] -= 1
	if p[0x14] < 0:
		return false
	if p[0x15] == 0:
		p[0x16] = ((int(tab(T_BOLT_A, p[0x14])) << 22) & 0xff000000) | RGB
		if p[0x13] != 0:
			p[0x11] += 1
			setp(p, getv(p, 8))
			p[3] = p[0xb]
			p[0xb] = p[0xb] * 0.9
			return true
		var f: int = p[0x11]
		p[0x11] = ((f + 1) & 3) | (f & ~3)
		setp(p, getp(p) + getv(p, 0xe))
		p[3] = p[0xb]
		p[0xb] = p[0xb] * 0.9
		setv(p, 0xe, getv(p, 0xe) * 0.6)
		return true
	var c: Array = e.cp[int(p[0x15]) - 1]
	if p[0x13] == 0:
		setp(p, Vector3(c[0], c[1], c[2]))
		p[3] = p[0xb]
		return true
	setp(p, Vector3(c[0], c[1], c[2]))
	if p[3] == 0.0:
		e.d0 = 0x32
		p[3] = p[0xb]
	else:
		p[3] = 0.0
	return true

static func ct_lblast(e: ELAllodsEmitter, c: Array) -> void:
	e.d0 = 0x32
	c[6] = c[0]
	c[7] = c[1]
	c[8] = c[2]
	c[0xd] = int(c[0xd]) + 1
	c[0] += c[3]
	c[1] += c[4]
	c[2] += c[5]
	c[5] = c[5] - 0.075
	if int(c[0xd]) > 9:
		e.flags &= ~F_EMIT

# FireStar and AcidStar 2041, 2042

static func sp_star(e: ELAllodsEmitter, p: Array, _idx: int) -> bool:
	p[0x16] = W
	p[0x14] = 3
	p[0x11] = e.ec
	setp(p, e.wp)
	p[3] = e.s
	e.flags &= ~F_EMIT
	return true

static func up_star(e: ELAllodsEmitter, p: Array) -> bool:
	p[0x14] -= 1
	if p[0x14] < 0:
		return false
	setp(p, e.wp)
	p[3] = p[3] * 0.9
	return true

# Sparks 2043

static func sp_sparks(e: ELAllodsEmitter, p: Array, _idx: int) -> bool:
	if e.live() == 0:
		p[0x16] = W
		setp(p, e.wp)
		p[3] = 0.0
		p[0x11] = 0
		p[0x15] = 1
		return true
	e.flags &= ~F_EMIT
	p[0x16] = W
	var k := float(e.rnd()) * 1.3969838e-10 + 0.8
	var v := ball(e).normalized()
	var sp := k * e.s * k * 0.2
	setv(p, 0xe, v * sp)
	setp(p, e.wp + getv(p, 0xe) * u01(e))
	p[3] = (float(e.rnd()) * 9.313226e-11 + 0.8) * e.s * 0.2
	p[0x14] = 6
	p[0x15] = 0
	p[0x11] = e.rnd() % 3 + 1
	return true

static func up_sparks(e: ELAllodsEmitter, p: Array) -> bool:
	if p[0x15] == 0:
		p[0x14] -= 1
		if p[0x14] < 0:
			return false
		p[0x16] = alpha(tab(T_SPARK_A, p[0x14]))
		setp(p, getp(p) + getv(p, 0xe))
		p[3] = p[3] * 0.9
		setv(p, 0xe, getv(p, 0xe) * 0.6)
		p[0x11] += 1
		return p[0x11] < 16
	if p[3] == 0.0:
		p[3] = (float(e.rnd()) * 9.313226e-11 + 0.8) * e.s * 0.55
		return true
	p[3] = 0.0
	return false

# Symbols over a head 2044-2046, 204c

static func sp_vstar(e: ELAllodsEmitter, p: Array, _idx: int) -> bool:
	var n := e.live()
	if n > 4 or (n > 0 and e.ec != 1):
		return false
	p[0x16] = RGB
	p[0x11] = e.ec
	setp(p, e.wp)
	p[3] = 0.0
	if e.ec != 1:
		return true
	var a := TAU_ * 0.2 * n
	setv(p, 8, Vector3(cos(a), sin(a), 0.0) * 0.5)
	setp(p, getp(p) + getv(p, 8))
	return true

static func up_vstar(e: ELAllodsEmitter, p: Array) -> bool:
	var sz: float = p[3]
	p[0x16] = W
	setp(p, e.wp)
	var k := 0.3
	if e.ec == 1:
		k = 0.17
		var vx: float = p[8]
		p[8] = vx * cos(0.07) - p[9] * sin(0.07)
		p[9] = p[9] * cos(0.07) + vx * sin(0.07)
		setp(p, getp(p) + getv(p, 8))
	if e.type == 0x204c:
		p[2] = p[2] + 0.7
	var s2 := sz * 0.95 + (float(e.rnd()) * 4.1909515e-10 + 0.1) * e.s * k * 0.05
	if (e.flags & F_EMIT) == 0 or not e.has_carrier:
		s2 = s2 * 0.95
		e.s = 0.0
		if s2 < 0.03:
			p[3] = 0.0
			p[0x16] = RGB
			return false
	p[3] = s2
	return true

# Regeneration 2048

static func sp_silence(e: ELAllodsEmitter, p: Array, _idx: int) -> bool:
	var n := e.live()
	if n < 2:
		p[0x16] = RGB
		p[0x11] = 6
		setp(p, e.wp)
		p[3] = 0.0
		var ph := 3.1416 if n == 0 else 0.0
		p[8] = ph
		p[0xb] = ph
		p[9] = 0.1
		p[0xc] = 0.12
		p[0xd] = 1.0
		p[0x15] = 1
		return true
	var o: Array = e.parts[e.rnd() & 1]
	var f := u01(e)
	var v := ball(e)
	var r: float = o[3]
	p[3] = 0.0
	setp(p, v * r * 0.8 + getp(o) - getv(o, 0xe) * f)
	p[0x16] = W
	p[0x11] = 6
	p[0x15] = 0
	p[0x14] = 7
	p[8] = (float(e.rnd()) * 9.313226e-11 + 0.8) * e.s * 0.08
	return true

static func up_silence(e: ELAllodsEmitter, p: Array) -> bool:
	if (e.flags & F_EMIT) == 0 or not e.has_carrier:
		if p[0x15] != 0:
			e.s = e.s * 0.85
		if e.s < 0.02:
			p[3] = 0.0
			p[0x16] = RGB
			return false
	if p[0x15] != 0:
		var r: float = p[0xd]
		if e.carrier != null:
			r = carrier_size(e).y * 0.5
			p[0xd] = r
		var a := Vector3(cos(p[8]), sin(p[8]), sin(p[0xb]) * 0.5)
		var k := r / maxf(a.length(), 0.0001)
		var pos := Vector3(k * a.x + e.wp.x, k * a.y + e.wp.y, r * 0.5 + k * a.z + e.wp.z)
		setv(p, 0xe, pos - getp(p))
		setp(p, pos)
		p[0x16] = W
		p[8] = p[9] + p[8]
		p[0xb] = p[0xc] + p[0xb]
		p[3] = (float(e.rnd()) * 4.656614e-11 + 0.9) * e.s * 0.22
		return true
	p[0x14] -= 1
	if p[0x14] < 1:
		p[3] = 0.0
		return false
	p[3] = p[8]
	p[8] = p[8] * 0.8
	return true

# FeebleMind 2049

static func sp_feeble(e: ELAllodsEmitter, p: Array, _idx: int) -> bool:
	e.d0 = roundi(e.s + e.s)
	p[0x16] = RGB
	p[0x11] = e.rnd() & 0xf
	setp(p, e.wp)
	p[3] = 0.0
	p[0x14] = 20
	var a := u01(e) * 6.2831855
	setv(p, 8, Vector3(cos(a) * 0.05, sin(a) * 0.05, 0.0))
	setp(p, getp(p) + getv(p, 8))
	p[0xd] = (float(e.rnd()) * 4.656614e-11 + 0.9) * e.s * 0.035
	return true

static func up_feeble(_e: ELAllodsEmitter, p: Array) -> bool:
	p[0x14] -= 1
	if p[0x14] < 0:
		return false
	p[0x16] = alpha(tab(T_FADE_IN, p[0x14]))
	setp(p, getp(p) - getv(p, 8))
	var vx: float = p[8]
	p[8] = (p[9] * sin(0.07) + vx * cos(0.07)) * 1.1
	p[9] = (p[9] * cos(0.07) - vx * sin(0.07)) * 1.1
	p[0] += p[8]
	p[1] += p[9]
	p[3] = p[0xd]
	p[0x11] = (p[0x11] + 1) & 0xf
	p[2] = p[10] + p[2] + 0.05
	p[0xd] = p[0xd] * 1.04
	return true

# Clouds at the feet 204a, 204b

const RING_LIFE := 16
const RING_ALPHA := 120.0

static func sp_feet(e: ELAllodsEmitter, p: Array, _idx: int) -> bool:
	if e.around > 0.0:
		p[0x16] = RGB
		p[0x11] = e.rnd() & 0xf
		p[0x14] = RING_LIFE
		p[3] = 0.0
		p[8] = e.s * (0.75 + 0.5 * u01(e))
		p[9] = u01(e) * TAU_
		p[0xa] = carrier_size(e).y * e.around * (0.85 + 0.3 * u01(e))
		p[0xb] = e.turn * (0.7 + 0.6 * u01(e))
		setp(p, e.wp + Vector3(cos(p[9]) * p[0xa], sin(p[9]) * p[0xa], 0.05))
		return true
	e.d0 = roundi(e.s * 8.0)
	p[0x16] = RGB
	p[0x11] = e.rnd() & 0xf
	var ci := e.rnd() & 1
	var c: Array = e.cp[ci]
	if int(c[0xc]) < 0:
		setp(p, e.wp)
	else:
		setp(p, Vector3(c[0], c[1], c[2]))
	p[3] = 0.0
	var v := Vector3.ZERO
	for i in 10:
		v = Vector3(u2(e), u2(e), 0.0)
		if v.length_squared() < 1.0:
			break
	setv(p, 0xe, v * e.s * 0.02)
	p[0xb] = 0.0
	p[9] = 1.0
	p[0xc] = 0.0
	p[0x14] = 10
	p[0xd] = 0.0
	p[0x15] = ci
	p[8] = e.s * e.s * 0.4 * 0.25
	p[2] = p[8] * 1.2 + p[2]
	return true

static func up_feet(e: ELAllodsEmitter, p: Array) -> bool:
	p[0x14] -= 1
	if p[0x14] < 0:
		return false
	if e.around > 0.0:
		var past := 1.0 - float(p[0x14]) / RING_LIFE
		p[9] += p[0xb]
		setp(p, e.wp + Vector3(cos(p[9]) * p[0xa], sin(p[9]) * p[0xa], 0.05 + past * 0.12))
		p[3] = p[8] * (0.6 + past * 0.6)
		p[0x16] = (int(RING_ALPHA * sin(PI * past)) << 24) | (e.ec & RGB)
		return true
	if ((e.flags & F_EMIT) == 0 or not e.has_carrier) and p[0x14] > 8:
		p[0x14] = 8
	p[0x16] = (int(tab(T_FADE_IN, p[0x14])) << 24) | (e.ec & RGB)
	p[0xb] = p[0xe] + p[0xb]
	p[0xc] = p[0xf] + p[0xc]
	p[0xd] = p[0x10] + p[0xd]
	var c: Array = e.cp[p[0x15]]
	var w: float = p[9]
	p[1] = (1.0 - w) * p[1] + (p[0xc] + c[1]) * w
	p[0] = (1.0 - w) * p[0] + (p[0xb] + c[0]) * w
	p[2] = (1.0 - w) * p[2] + (p[0xd] + c[2]) * w
	p[3] = p[8]
	p[8] = p[8] * 0.8
	p[9] = p[9] * 0.98
	setv(p, 0xe, getv(p, 0xe) * 0.9)
	return true

static func ct_feet(e: ELAllodsEmitter, c: Array) -> void:
	var q: Vector3 = e.fx.bone_point(e.carrier, "ll3" if int(c[0xd]) == 0 else "rl3") if e.carrier else e.wp
	c[0] = q.x
	c[1] = q.y
	c[2] = q.z
	c[0xc] = 0

# The Wisp's stars 204d

static func sp_wisp(e: ELAllodsEmitter, p: Array, _idx: int) -> bool:
	p[0x16] = RGB
	p[0x11] = 3
	# The native ball is centred on the whole figure, with radius 0.8 times
	# its union radius. Stars stay at their birth position, not on a crystal.
	var radius := carrier_size(e).y * 0.8
	var v := Vector3.ZERO
	for i in 10:
		v = Vector3(float(e.rnd()) * 4.656612874161595e-10 - 1.0,
			float(e.rnd()) * 4.656612874161595e-10 - 1.0, rr(e, -1.0, 1.0))
		if v.length_squared() < 1.0: break
	setp(p, e.wp + v * radius)
	p[3] = 0.0
	p[8] = float(e.rnd()) * 1.3969837789817515e-10 + 0.699999988079071
	p[0x14] = 20
	if not e.has_carrier:
		e.stop(); e.attach(null)
		return false
	return true

static func up_wisp(e: ELAllodsEmitter, p: Array) -> bool:
	p[0x14] -= 1
	if p[0x14] < 0:
		p[0x16] = RGB; p[3] = 0.0
		return false
	p[0x16] = W
	p[3] = (float(e.rnd()) * 9.313226580990458e-11 + 0.800000011920929) * e.s * p[8]
	if not e.has_carrier: e.stop(); e.attach(null)
	return true
