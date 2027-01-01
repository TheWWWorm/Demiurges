/* A real-time fight of Etherlords II creatures in C: Autochess battles and the
 * four-sided war. It is src/autochess/battle.gd over again and must give the
 * same fight to the last bit, because a browser without this library plays
 * with machines that have it: the same sums on 64-bit floats in the same
 * order, no fused multiply-add (build.py passes -ffp-contract=off), and only
 * sqrt among the functions that decide anything. atan2 turns a figure and
 * nothing else. Change one file, change the other, then run
 * tools/battle_native_check.gd.
 *
 * GDScript hands over the creatures once, asks for some ticks at a time and
 * gets back where everybody stands and what happened (see "The hand-over").
 */
#include <math.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

#include "include/gdextension_interface.h"

#if defined(_WIN32)
#define EL_EXPORT __declspec(dllexport)
#else
#define EL_EXPORT __attribute__((visibility("default")))
#endif

#define TICK 0.05
#define RETARGET 0.5
#define SIDES 5
#define CELL 3.0
#define PI 3.14159265358979323846
#define ITEM_GAP 0.8
#define POISONOUS_SHARE 0.33
#define FALLEN_SECONDS 10.0
#define LOOKAHEAD 6.0
#define BRUSH 0.9
#define APART 0.95
#define ROUTE_SECONDS 1.5
#define SHUT_SECONDS 2.0
#define LONG_WAY 80
#define LEAVE_BUILDING 4.0
#define LEAVE_SHUT 6.0
#define WAY_CELL 0.5
#define WAY_HALF 20
#define WAY_SIDE 41
#define WAY_CELLS 1681

enum { F_FLY = 1, F_BERSERK = 2, F_ELUSIVE = 4, F_TEAM = 8, F_LIFETAP = 16, F_DISENCHANT = 32, F_DESTROY = 64, F_TRAMPLE = 128,
	F_RESTLESS = 256, F_FIRST = 512, F_ETHER = 1024, F_SCREEN = 2048, F_OUTER = 4096 };
enum { K_NONE, K_BOLT, K_NOVA, K_EXECUTE, K_STUN, K_SILENCE, K_RALLY, K_DRAIN, K_DISPEL, K_REVIVE, /* the active ones */
	K_AURA, K_POISON, K_VENOM, K_WEAKEN, K_BURN, K_GROW, K_SILENCE_HIT, K_CORPSE_EATER, K_RISE, K_DEATH_AURA, K_SPORES, K_PARASITE, K_FATALIST };
enum { FILTER_ALL, FILTER_FLYING, FILTER_GROUND };
enum { AIM_CURRENT, AIM_FARTHEST, AIM_TOUGHEST, AIM_ATTACKER };
enum { PICK_WEAKEST, PICK_WEAKEST_ATTACK };
enum { MODE_TARGET, MODE_FRONTLINE, MODE_NEAR };
enum { SCOPE_NONE, SCOPE_MELEE, SCOPE_RANGED, SCOPE_FLYING, SCOPE_ALL };
enum { A_NONE, A_ATTACK, A_CAST };
/* Kinds of damage and, from D_ABILITY on, what an "ability" event names. */
enum { D_ATTACK, D_ABILITY, D_STORM, D_ROD, D_POISON, D_DESTROY, D_THORNS, D_TRAMPLE };
enum { N_VENOM, N_STORM, N_WARD, N_DUST, N_DEATH_AURA, N_SPORES, N_ROD, N_BOLT, N_NOVA, N_EXECUTE, N_STUN, N_SILENCE, N_RALLY, N_DRAIN, N_DISPEL, N_REVIVE, N_BLAST };
enum { E_ATTACK, E_CAST, E_HIT, E_MISS, E_ABILITY, E_DEATH, E_SPAWN, E_REVIVE, E_TEAM, E_HEAL, E_STUN, E_DISPEL, E_INTERRUPT, E_ITEM, E_END };

typedef struct { double dps, left; int source; } Poison;
typedef struct { double left, threshold; int source; } Venom;

/* What GDScript hands over of a creature, in this order (battle.gd _row). */
#define HANDED(X) \
	X(id) X(team) X(tier) X(rank) X(flags) X(has_item) X(echo) X(ranged) X(wall) X(flies) X(building) X(kind) X(has_fallback) \
	X(filter) X(aim) X(pick) X(mode) X(scope) X(rise_deaths) X(growth_limit) X(max_tier) X(attack_frames) X(attack_impact) \
	X(cast_frames) X(cast_impact) X(lane) X(step) X(focus) X(dispel_hit) X(storm_every) \
	X(x) X(y) X(facing) X(radius) X(hp) X(max_hp) X(damage) X(defense) X(interval) X(speed) X(reach) X(siege) X(ability_power) \
	X(cooldown) X(recharge) X(regen) X(rest_regen) X(evasion) X(first_hit_bonus) X(shield) X(bless_left) X(bless_attack) X(rod_left) \
	X(a_scale) X(a_cooldown) X(a_seconds) X(a_radius) X(a_threshold) X(a_share) X(a_attack) X(a_haste) X(a_health) X(a_heal) X(a_fallback) \
	X(lifesteal) X(g_poison) X(g_venom) X(paralyze) X(paralyze_seconds) X(thorns) X(storm) X(reflect) X(spell_guard) X(ward) X(dust) \
	X(dust_radius) X(command) X(knight) X(g_revive) X(rod) X(rod_every) X(rod_splash) X(aura_regen) X(aura_radius) \
	X(dead) X(life) X(revived) X(ward_used) X(dust_used) X(rise_used) X(death_mark) X(last_hurt) X(death_time) X(dealt) X(item_mark) X(dusted) X(stunned)
/* What changes from outside while the fight goes on (battle.gd change). */
#define CHANGED(X) \
	X(team) X(hp) X(max_hp) X(damage) X(defense) X(interval) X(reach) X(speed) X(shield) X(regen) X(focus) X(lane) X(step) X(haste) X(haste_left) X(ability_power)
/* What GDScript gets back of each creature (battle.gd _step_native). */
#define RETURNED(X) \
	X(id) X(team) X(x) X(y) X(facing) X(hp) X(max_hp) X(shield) X(action) X(moving) X(dead) X(dealt) X(target) X(action_target) \
	X(cooldown) X(stunned) X(death_time) X(revived) X(life) X(haste) X(haste_left) X(lane) X(step) X(rank) \
	X(damage) X(defense) X(interval) X(speed) X(regen) X(ability_power) X(last_hurt)

typedef struct Fighter {
	int id, team, tier, rank, flags, has_item, echo, ranged, wall, flies, building, kind, has_fallback, filter, aim, pick, mode, scope,
		rise_deaths, growth_limit, max_tier, attack_frames, attack_impact, cast_frames, cast_impact, lane, step, focus, dispel_hit, storm_every;
	double x, y, facing, radius, hp, max_hp, damage, defense, interval, speed, reach, siege, ability_power, cooldown, recharge, regen,
		rest_regen, evasion, first_hit_bonus, shield, bless_left, bless_attack, rod_left, a_scale, a_cooldown, a_seconds, a_radius,
		a_threshold, a_share, a_attack, a_haste, a_health, a_heal, a_fallback, lifesteal, g_poison, g_venom, paralyze, paralyze_seconds,
		thorns, storm, reflect, spell_guard, ward, dust, dust_radius, command, knight, g_revive, rod, rod_every, rod_splash, aura_regen, aura_radius;
	/* As the fight goes. */
	int routed, route_to, shut, action, action_target, target, moving, dead, life, revived, hits_dealt, growth, provoked, ward_used, dust_used, rise_used, ring, death_mark;
	double way_x, way_y, route_left, shut_left, last_hurt, action_left, impact_left, retarget, death_time, stunned, silenced, haste, haste_left,
		weakened, weakened_left, burn_left, dealt, dusted, item_mark;
	Poison *poisons;
	int poison_count, poison_room;
	Venom venom; /* One at a time: a second bite waits for the first. */
	int has_venom;
	int *struck;
	int struck_count, struck_room;
} Fighter;

typedef struct Chunk { struct Chunk *next; size_t used, size; _Alignas(16) char data[]; } Chunk;

typedef struct {
	int32_t way_mark[WAY_CELLS], way_cost[WAY_CELLS], way_from[WAY_CELLS];
	uint8_t way_shut[WAY_CELLS];
	int32_t *heap;
	int heap_count, heap_room;
	int detour;
} Ways;

typedef struct Battle {
	uint32_t magic;
	Fighter **units;
	int count, room;
	Fighter **index; /* by id */
	int index_room;
	double time, quiet;
	uint64_t rng_state, rng_inc;
	int finished, winner, deaths, next_id, ticks;
	double left, top, right, bottom, width, height;
	double sight, span;
	int all_seen, all_reached; /* sight, span without limit */
	int endless, route_limit, routes_left;
	double quiet_limit, time_limit, ranged_reach, widest;
	int commanded[SIDES], casts[SIDES];
	int lane_count;
	int *lane_start; /* first point of each lane, and one past the last lane */
	double *lane_points;
	int knights;
	Fighter knight[2];
	int columns, rows;
	int32_t *head, *next;
	int head_room, next_room;
	double *events;
	int event_numbers, event_room, event_count;
	Chunk *chunks;
	Ways ways;
} Battle;

#define MAGIC 0x454c4257u

static double maxf(double a, double b) { return a > b ? a : b; }
static double minf(double a, double b) { return a < b ? a : b; }
static double clampf(double v, double lo, double hi) { return v < lo ? lo : (v > hi ? hi : v); }
static int clampi(int v, int lo, int hi) { return v < lo ? lo : (v > hi ? hi : v); }
static int mini(int a, int b) { return a < b ? a : b; }

/* Scratch memory of one tick. */
static void *scratch(Battle *b, size_t size) {
	size = (size + 15) & ~(size_t)15;
	if (!b->chunks || b->chunks->used + size > b->chunks->size) {
		size_t room = size > 65536 ? size : 65536;
		Chunk *c = (Chunk *)malloc(sizeof(Chunk) + room);
		c->next = b->chunks;
		c->used = 0;
		c->size = room;
		b->chunks = c;
	}
	void *p = b->chunks->data + b->chunks->used;
	b->chunks->used += size;
	return p;
}

static void scratch_reset(Battle *b) {
	while (b->chunks && b->chunks->next) {
		Chunk *c = b->chunks;
		b->chunks = c->next;
		free(c);
	}
	if (b->chunks) b->chunks->used = 0;
}

typedef struct { Fighter **at; int count; } Group;

/* Godot's RandomNumberGenerator.randf(): two PCG32 numbers. */
static uint32_t pcg(Battle *b) {
	uint64_t old = b->rng_state;
	b->rng_state = old * 6364136223846793005ull + b->rng_inc;
	uint32_t x = (uint32_t)(((old >> 18u) ^ old) >> 27u), rot = (uint32_t)(old >> 59u);
	return (x >> rot) | (x << ((32u - rot) & 31u));
}

static double randf(Battle *b) {
	uint32_t exponent = pcg(b);
	if (exponent == 0) return 0.0;
	int zeros = __builtin_clz(exponent);
	return (double)(float)ldexp((double)(pcg(b) | 0x80000001u), -32 - zeros);
}

/* ---------------------------------------------------------------- events */

static double *note(Battle *b, int kind, int numbers) {
	if (b->event_numbers + numbers + 2 > b->event_room) {
		b->event_room = (b->event_numbers + numbers + 2) * 2 + 256;
		b->events = (double *)realloc(b->events, sizeof(double) * (size_t)b->event_room);
	}
	double *e = b->events + b->event_numbers;
	b->event_numbers += numbers + 2;
	b->event_count++;
	e[0] = kind;
	e[1] = b->time;
	return e + 2;
}

static void note_1(Battle *b, int kind, double v) { note(b, kind, 1)[0] = v; }

static void note_ability(Battle *b, int name, const Fighter *u, Group t) {
	double *e = note(b, E_ABILITY, 3 + t.count);
	e[0] = name;
	e[1] = u ? u->id : -1;
	e[2] = t.count;
	for (int i = 0; i < t.count; i++) e[3 + i] = t.at[i]->id;
}

static void note_one(Battle *b, int name, const Fighter *u, Fighter *t) {
	Group g = { &t, 1 };
	note_ability(b, name, u, g);
}

static void item_used(Battle *b, Fighter *u) {
	if (!u || !u->has_item) return;
	if (b->time - u->item_mark < ITEM_GAP) return;
	u->item_mark = b->time;
	note_1(b, E_ITEM, u->id);
}

/* ------------------------------------------------------------- creatures */

static Fighter *unit(const Battle *b, int id) { return id > 0 && id < b->index_room ? b->index[id] : NULL; }

static double far_from(const Fighter *a, const Fighter *o) {
	double dx = a->x - o->x, dy = a->y - o->y;
	return sqrt(dx * dx + dy * dy);
}

static void begin(Fighter *f) {
	f->route_to = f->shut = f->action_target = f->target = f->provoked = -1;
	f->impact_left = -1.0;
}

static void append(Battle *b, Fighter *f) {
	if (b->count == b->room) {
		b->room = b->room * 2 + 64;
		b->units = (Fighter **)realloc(b->units, sizeof(Fighter *) * (size_t)b->room);
	}
	b->units[b->count++] = f;
	if (f->id >= b->index_room) {
		int room = f->id * 2 + 64;
		b->index = (Fighter **)realloc(b->index, sizeof(Fighter *) * (size_t)room);
		memset(b->index + b->index_room, 0, sizeof(Fighter *) * (size_t)(room - b->index_room));
		b->index_room = room;
	}
	b->index[f->id] = f;
	if (f->id >= b->next_id) b->next_id = f->id + 1;
	b->widest = maxf(b->widest, f->radius);
}

static void release(Fighter *f) {
	free(f->poisons);
	free(f->struck);
	free(f);
}

static int has_struck(const Fighter *u, int id) {
	for (int i = u->struck_count - 1; i >= 0; i--)
		if (u->struck[i] == id) return 1;
	return 0;
}

static void strikes(Fighter *u, int id) {
	/* Only these ever ask. */
	if (!(u->first_hit_bonus > 0.0 || (u->flags & F_FIRST)) || has_struck(u, id)) return;
	if (u->struck_count == u->struck_room) {
		u->struck_room = u->struck_room * 2 + 8;
		u->struck = (int *)realloc(u->struck, sizeof(int) * (size_t)u->struck_room);
	}
	u->struck[u->struck_count++] = id;
}

static int in_span(const Battle *b, const Fighter *o, const Fighter *u) { return b->all_reached || far_from(o, u) <= b->span; }

static Group enemies(Battle *b, const Fighter *u) {
	Group g = { (Fighter **)scratch(b, sizeof(Fighter *) * (size_t)(b->count + 1)), 0 };
	for (int i = 0; i < b->count; i++) {
		Fighter *o = b->units[i];
		if (!o->dead && o->team != u->team && in_span(b, o, u)) g.at[g.count++] = o;
	}
	return g;
}

static Group nobody(Battle *b) {
	Group g = { (Fighter **)scratch(b, sizeof(Fighter *) * (size_t)(b->count + 1)), 0 };
	return g;
}

static int receives_support(const Fighter *ally, const Fighter *source, int scope) {
	if (ally->dead || ally->team != source->team) return 0;
	switch (scope) {
	case SCOPE_MELEE: return !ally->ranged;
	case SCOPE_RANGED: return ally->ranged;
	case SCOPE_FLYING: return (ally->flags & F_FLY) != 0;
	case SCOPE_ALL: return 1;
	}
	return 0;
}

static Fighter *nearest_enemy(const Battle *b, const Fighter *around, double radius, int team, const Fighter *exclude) {
	Fighter *best = NULL;
	double best_distance = radius;
	for (int i = 0; i < b->count; i++) {
		Fighter *o = b->units[i];
		if (o->dead || o->team == team || o == exclude) continue;
		double distance = far_from(o, around);
		if (distance <= best_distance) {
			best_distance = distance;
			best = o;
		}
	}
	return best;
}

static double contact(const Fighter *u, const Fighter *other) {
	if (u->ranged) return u->reach + (other->building ? other->radius : 0.0);
	return u->radius + other->radius + 0.45;
}

/* ------------------------------------------------------ the neighbour grid */

static void sort_places(Battle *b) {
	b->columns = (int)(b->width / CELL) + 1;
	b->rows = (int)(b->height / CELL) + 1;
	int cells = b->columns * b->rows;
	if (cells > b->head_room) {
		b->head_room = cells;
		b->head = (int32_t *)realloc(b->head, sizeof(int32_t) * (size_t)cells);
	}
	if (b->count > b->next_room) {
		b->next_room = b->count * 2;
		b->next = (int32_t *)realloc(b->next, sizeof(int32_t) * (size_t)b->next_room);
	}
	memset(b->head, 0xff, sizeof(int32_t) * (size_t)cells);
	for (int i = b->count - 1; i >= 0; i--) {
		const Fighter *u = b->units[i];
		if (u->dead) continue;
		int cell = clampi((int)((u->y - b->top) / CELL), 0, b->rows - 1) * b->columns + clampi((int)((u->x - b->left) / CELL), 0, b->columns - 1);
		b->next[i] = b->head[cell];
		b->head[cell] = i;
	}
}

typedef struct { int left, right, top, bottom; } Cells;

static Cells around(const Battle *b, double x, double y, double radius) {
	Cells c;
	c.left = clampi((int)((x - radius - b->left) / CELL), 0, b->columns - 1);
	c.right = clampi((int)((x + radius - b->left) / CELL), 0, b->columns - 1);
	c.top = clampi((int)((y - radius - b->top) / CELL), 0, b->rows - 1);
	c.bottom = clampi((int)((y + radius - b->top) / CELL), 0, b->rows - 1);
	return c;
}

#define EACH_AROUND(b, c, i) \
	for (int row_ = (c).top; row_ <= (c).bottom; row_++) \
		for (int column_ = (c).left; column_ <= (c).right; column_++) \
			for (int i = (b)->head[row_ * (b)->columns + column_]; i >= 0; i = (b)->next[i])

static void count_rings(Battle *b) {
	for (int i = 0; i < b->count; i++) b->units[i]->ring = 0;
	for (int i = 0; i < b->count; i++) {
		const Fighter *f = b->units[i];
		if (f->dead || f->ranged || f->target < 0) continue;
		Fighter *o = unit(b, f->target);
		if (o && !o->dead && far_from(f, o) <= contact(f, o) + 0.3) o->ring++;
	}
}

/* ---------------------------------------------------------------- damage */

static double harm(Battle *b, Fighter *target, double amount, int source, int kind, int ranged);
static void die(Battle *b, Fighter *target, int source);

static void heal(Battle *b, Fighter *u, double amount) {
	if (u->dead || amount <= 0.0 || u->burn_left > 0.0) return;
	double before = u->hp;
	u->hp = minf(u->max_hp, u->hp + amount);
	if (u->hp - before >= 1.0) {
		double *e = note(b, E_HEAL, 2);
		e[0] = u->id;
		e[1] = round(u->hp - before);
	}
}

static void poison(Fighter *target, double total, double seconds, int source) {
	if (total <= 0.0 || seconds <= 0.0) return;
	if (target->poison_count == target->poison_room) {
		target->poison_room = target->poison_room * 2 + 4;
		target->poisons = (Poison *)realloc(target->poisons, sizeof(Poison) * (size_t)target->poison_room);
	}
	Poison p = { total / seconds, seconds, source };
	target->poisons[target->poison_count++] = p;
}

static void stun(Battle *b, Fighter *target, double seconds) {
	if (target->dead) return;
	target->stunned = maxf(target->stunned, seconds);
	double *e = note(b, E_STUN, 2);
	e[0] = target->id;
	e[1] = seconds;
}

static void dispel(Battle *b, Fighter *target) {
	if (target->shield <= 0.0 && target->haste <= 0.0 && target->bless_attack <= 0.0) return;
	target->shield = 0.0;
	target->haste = 0.0;
	target->haste_left = 0.0;
	target->bless_attack = 0.0;
	target->bless_left = 0.0;
	note_1(b, E_DISPEL, target->id);
}

static void after_wound(Battle *b, Fighter *target) {
	if (target->ward != 0.0 && !target->ward_used && target->hp < target->max_hp * 0.4) {
		target->ward_used = 1;
		note_one(b, N_WARD, target, target);
		item_used(b, target);
		heal(b, target, target->max_hp * target->ward);
	}
	if (target->dust != 0.0 && !target->dust_used && target->hp < target->max_hp * 0.5) {
		target->dust_used = 1;
		Group hit = nobody(b);
		for (int i = 0; i < b->count; i++) {
			Fighter *o = b->units[i];
			if (o->dead || o->team == target->team || (o->flags & F_SCREEN) || far_from(o, target) > target->dust_radius) continue;
			o->dusted = target->dust;
			hit.at[hit.count++] = o;
		}
		note_ability(b, N_DUST, target, hit);
		item_used(b, target);
	}
	for (int i = 0; i < b->count; i++) {
		Fighter *holder = b->units[i];
		if (holder->dead || holder->team == target->team || holder->command == 0.0 || b->commanded[holder->team]) continue;
		if (target->tier >= 5 || target->hp > target->max_hp * holder->command || (target->flags & F_ETHER)) continue;
		b->commanded[holder->team] = 1;
		target->team = holder->team;
		target->target = -1;
		target->action = A_NONE;
		target->facing += PI;
		double *e = note(b, E_TEAM, 3);
		e[0] = target->id;
		e[1] = target->team;
		e[2] = holder->id;
		item_used(b, holder);
		break;
	}
}

static double harm(Battle *b, Fighter *target, double amount, int source, int kind, int ranged) {
	if (target->dead || amount <= 0.0) return 0.0;
	int life = target->life;
	Fighter *dealer = unit(b, source);
	int magic = kind == D_ABILITY || kind == D_STORM || kind == D_ROD;
	if (magic && (target->flags & F_OUTER)) amount *= 0.75;
	if (magic && target->spell_guard != 0.0) {
		amount *= 1.0 - target->spell_guard;
		item_used(b, target);
	}
	if (magic && target->reflect != 0.0 && dealer && dealer->team != target->team) {
		item_used(b, target);
		harm(b, dealer, amount * target->reflect, target->id, D_THORNS, 0);
		if (target->dead || target->life != life) return 0.0;
	}
	double absorbed = minf(target->shield, amount);
	target->shield -= absorbed;
	amount -= absorbed;
	double lost = minf(target->hp, amount);
	if (kind != D_POISON) target->last_hurt = b->time;
	target->hp -= amount;
	if (dealer && dealer->team != target->team) {
		dealer->dealt += lost + absorbed;
		if (lost + absorbed > 0.0) b->quiet = 0.0;
	}
	if (kind != D_POISON || target->hp <= 0.0) {
		double *e = note(b, E_HIT, 5);
		e[0] = target->id;
		e[1] = source;
		e[2] = round(lost + absorbed);
		e[3] = kind;
		e[4] = ranged;
	}
	if (target->hp <= 0.0) die(b, target, source);
	else after_wound(b, target);
	return lost;
}

static void restore(Battle *b, Fighter *u, double share) {
	u->dead = 0;
	u->life++;
	u->hp = maxf(1.0, ceil(u->max_hp * share));
	u->action = A_NONE;
	u->target = -1;
	u->provoked = -1;
	u->stunned = 0.0;
	u->poison_count = 0;
	u->has_venom = 0;
	u->revived = 1;
	note_1(b, E_REVIVE, u->id);
}

static void death_aura(Battle *b, Fighter *u) {
	double amount = u->ability_power * u->a_scale;
	Group hit = nobody(b);
	for (int i = 0; i < b->count; i++) {
		Fighter *o = b->units[i];
		if (o->dead || o == u || (o->flags & F_SCREEN) || !in_span(b, o, u)) continue;
		hit.at[hit.count++] = o;
	}
	note_ability(b, N_DEATH_AURA, u, hit);
	for (int i = 0; i < hit.count; i++)
		if (!hit.at[i]->dead) harm(b, hit.at[i], amount, u->id, D_ABILITY, 0);
}

static void spores(Battle *b, Fighter *u) {
	Fighter *enemy = nearest_enemy(b, u, u->reach, u->team, u);
	if (!enemy || (enemy->flags & F_ETHER)) return;
	note_one(b, N_SPORES, u, enemy);
	harm(b, enemy, u->ability_power * u->a_scale, u->id, D_ABILITY, 0);
}

static void die(Battle *b, Fighter *target, int source) {
	if (target->dead) return;
	target->dead = 1;
	target->life++;
	target->hp = 0.0;
	target->action = A_NONE;
	target->moving = 0;
	target->poison_count = 0;
	target->has_venom = 0;
	target->death_time = b->time;
	b->deaths++;
	target->death_mark = b->deaths;
	double *e = note(b, E_DEATH, 2);
	e[0] = target->id;
	e[1] = source;
	for (int i = 0; i < b->count; i++) {
		Fighter *o = b->units[i];
		if (o->dead) continue;
		if (o->kind == K_CORPSE_EATER && far_from(o, target) <= o->a_radius) heal(b, o, o->max_hp * o->a_heal);
		if (o->target == target->id) o->target = -1;
	}
	if (target->kind == K_DEATH_AURA) death_aura(b, target);
	if (target->kind == K_SPORES) spores(b, target);
	if (target->knight != 0.0 && !target->echo && b->knights) {
		Fighter *k = (Fighter *)malloc(sizeof(Fighter));
		*k = b->knight[mini(target->rank, 1)];
		k->id = b->next_id;
		k->team = target->team;
		k->x = target->x;
		k->y = target->y;
		k->lane = target->lane;
		k->step = target->step;
		append(b, k);
		k->max_hp = ceil(target->max_hp * target->knight);
		k->hp = k->max_hp;
		k->facing = target->facing;
		note_1(b, E_SPAWN, k->id);
		item_used(b, target);
	} else if (target->g_revive != 0.0 && !target->revived) {
		target->revived = 1;
		restore(b, target, target->g_revive);
		item_used(b, target);
	}
	for (int i = 0; i < b->count; i++) {
		Fighter *o = b->units[i];
		if (!o->dead || o->rise_used || o->kind != K_RISE || o == target) continue;
		if (b->deaths - (o->death_mark < 0 ? b->deaths : o->death_mark) >= o->rise_deaths) {
			o->rise_used = 1;
			restore(b, o, o->a_health);
		}
	}
}

static void rod(Battle *b, Fighter *u, Fighter *target) {
	if (target->flags & F_ETHER) return;
	u->rod_left = u->rod_every;
	Group hit = nobody(b);
	hit.at[hit.count++] = target;
	if (u->rod_splash != 0.0)
		for (int i = 0; i < b->count; i++) {
			Fighter *o = b->units[i];
			if (!o->dead && o->team != u->team && o != target && !(o->flags & F_SCREEN) && in_span(b, o, u)) hit.at[hit.count++] = o;
		}
	note_ability(b, N_ROD, u, hit);
	item_used(b, u);
	harm(b, target, u->rod, u->id, D_ROD, 0);
	for (int i = 1; i < hit.count; i++)
		if (!hit.at[i]->dead) harm(b, hit.at[i], u->rod_splash, u->id, D_ROD, 0);
}

/* ------------------------------------------------------------- abilities */

static int nova_match(const Fighter *o, int filter) {
	if (filter == FILTER_FLYING) return (o->flags & F_FLY) != 0;
	if (filter == FILTER_GROUND) return !(o->flags & F_FLY);
	return 1;
}

static int targeted_ability(const Fighter *u) {
	return u->kind == K_BOLT || u->kind == K_EXECUTE || u->kind == K_SILENCE || u->kind == K_DRAIN || u->kind == K_DISPEL || (u->kind == K_STUN && u->mode == MODE_TARGET);
}

static Fighter *ability_target(Battle *b, const Fighter *u) {
	int shield = targeted_ability(u) ? F_ETHER : F_SCREEN;
	Group all = enemies(b, u), open = nobody(b);
	for (int i = 0; i < all.count; i++)
		if (!(all.at[i]->flags & shield)) open.at[open.count++] = all.at[i];
	if (!open.count) return NULL;
	Fighter *best = NULL;
	switch (u->kind) {
	case K_EXECUTE:
		for (int i = 0; i < open.count; i++) {
			Fighter *o = open.at[i];
			if (!best) best = o;
			else if (u->pick == PICK_WEAKEST_ATTACK && o->damage < best->damage) best = o;
			else if (u->pick == PICK_WEAKEST && o->hp / o->max_hp < best->hp / best->max_hp) best = o;
		}
		return best;
	case K_BOLT:
		if (u->aim == AIM_FARTHEST) {
			for (int i = 0; i < open.count; i++)
				if (!best || far_from(open.at[i], u) > far_from(best, u)) best = open.at[i];
			return best;
		}
		if (u->aim == AIM_TOUGHEST) {
			for (int i = 0; i < open.count; i++)
				if (!best || open.at[i]->hp > best->hp) best = open.at[i];
			return best;
		}
		if (u->aim == AIM_ATTACKER)
			for (int i = 0; i < open.count; i++) {
				Fighter *o = open.at[i];
				if (o->action == A_ATTACK && o->action_target >= 0) {
					const Fighter *t = unit(b, o->action_target);
					if (t && t->team == u->team) return o;
				}
			}
		break;
	case K_STUN:
		if (u->mode == MODE_FRONTLINE) {
			for (int i = 0; i < open.count; i++)
				if (!open.at[i]->ranged && open.at[i]->action == A_ATTACK) return open.at[i];
			return NULL;
		}
		break;
	}
	for (int i = 0; i < open.count; i++)
		if (open.at[i]->id == u->target) return open.at[i];
	for (int i = 0; i < open.count; i++)
		if (!best || far_from(open.at[i], u) < far_from(best, u)) best = open.at[i];
	return best;
}

static Fighter *revive_candidate(const Battle *b, const Fighter *u) {
	Fighter *best = NULL;
	for (int i = 0; i < b->count; i++) {
		Fighter *o = b->units[i];
		if (!o->dead || o->team != u->team || o->revived || o->echo || o == u || !in_span(b, o, u)) continue;
		if (b->time - o->death_time < 1.0) continue;
		if (o->tier > u->max_tier) continue;
		if (!best || o->tier * 3 + o->rank > best->tier * 3 + best->rank) best = o;
	}
	return best;
}

static void ability(Battle *b, Fighter *u, Fighter *target) {
	if (u->dead) return;
	if (targeted_ability(u) && (!target || target->dead || target->team == u->team || (target->flags & F_ETHER))) {
		target = ability_target(b, u);
		if (!target) return;
	}
	double power = u->ability_power * u->a_scale;
	switch (u->kind) {
	case K_BOLT:
		note_one(b, N_BOLT, u, target);
		harm(b, target, power, u->id, D_ABILITY, 0);
		break;
	case K_NOVA: {
		Group all = enemies(b, u), hit = nobody(b);
		for (int i = 0; i < all.count; i++)
			if (nova_match(all.at[i], u->filter) && !(all.at[i]->flags & F_SCREEN)) hit.at[hit.count++] = all.at[i];
		double amount = power;
		if (!hit.count && u->has_fallback) {
			for (int i = 0; i < all.count; i++)
				if (!(all.at[i]->flags & F_SCREEN)) hit.at[hit.count++] = all.at[i];
			amount = u->ability_power * u->a_fallback;
		}
		note_ability(b, N_NOVA, u, hit);
		for (int i = 0; i < hit.count; i++)
			if (!hit.at[i]->dead) harm(b, hit.at[i], amount, u->id, D_ABILITY, 0);
		break;
	}
	case K_EXECUTE:
		note_one(b, N_EXECUTE, u, target);
		if (target->tier < 5 && target->hp <= target->max_hp * u->a_threshold) harm(b, target, target->hp + target->shield + 1.0, u->id, D_DESTROY, 0);
		else harm(b, target, power, u->id, D_ABILITY, 0);
		break;
	case K_STUN: {
		Group hit = nobody(b);
		if (u->mode == MODE_FRONTLINE) {
			Group all = enemies(b, u);
			for (int i = 0; i < all.count; i++) {
				Fighter *o = all.at[i];
				const Fighter *t = unit(b, o->target);
				if (!o->ranged && !(o->flags & F_SCREEN) && t && t->team == u->team && far_from(o, t) < 4.0) hit.at[hit.count++] = o;
			}
		} else if (u->mode == MODE_NEAR) {
			if (!target || target->dead) target = ability_target(b, u);
			if (!target) return;
			Group all = enemies(b, u);
			for (int i = 0; i < all.count; i++)
				if (!(all.at[i]->flags & F_SCREEN) && far_from(all.at[i], target) <= u->a_radius) hit.at[hit.count++] = all.at[i];
		} else hit.at[hit.count++] = target;
		note_ability(b, N_STUN, u, hit);
		for (int i = 0; i < hit.count; i++) {
			stun(b, hit.at[i], u->a_seconds);
			harm(b, hit.at[i], power, u->id, D_ABILITY, 0);
		}
		break;
	}
	case K_SILENCE:
		note_one(b, N_SILENCE, u, target);
		target->silenced = maxf(target->silenced, u->a_seconds);
		target->cooldown = maxf(target->cooldown, 1.0);
		harm(b, target, power, u->id, D_ABILITY, 0);
		break;
	case K_RALLY: {
		Group hit = nobody(b);
		for (int i = 0; i < b->count; i++) {
			Fighter *o = b->units[i];
			if (!receives_support(o, u, u->scope) || !in_span(b, o, u)) continue;
			o->haste = maxf(o->haste, u->a_haste);
			o->haste_left = u->a_seconds;
			hit.at[hit.count++] = o;
		}
		note_ability(b, N_RALLY, u, hit);
		break;
	}
	case K_DRAIN: {
		note_one(b, N_DRAIN, u, target);
		double lost = harm(b, target, power, u->id, D_ABILITY, 0);
		heal(b, u, lost);
		break;
	}
	case K_DISPEL:
		note_one(b, N_DISPEL, u, target);
		dispel(b, target);
		harm(b, target, power, u->id, D_ABILITY, 0);
		break;
	case K_REVIVE: {
		Fighter *fallen = revive_candidate(b, u);
		if (!fallen) return;
		note_one(b, N_REVIVE, u, fallen);
		restore(b, fallen, u->a_health);
		break;
	}
	}
}

static int can_cast(Battle *b, const Fighter *u) {
	switch (u->kind) {
	case K_REVIVE: return revive_candidate(b, u) != NULL;
	case K_RALLY:
		for (int i = 0; i < b->count; i++)
			if (receives_support(b->units[i], u, u->scope) && in_span(b, b->units[i], u)) return 1;
		return 0;
	case K_NOVA: {
		for (int i = 0; i < b->count; i++) {
			const Fighter *o = b->units[i];
			if (!o->dead && o->team != u->team && in_span(b, o, u) && !(o->flags & F_SCREEN) && (nova_match(o, u->filter) || u->has_fallback)) return 1;
		}
		return 0;
	}
	case K_EXECUTE: case K_BOLT: case K_STUN: case K_SILENCE: case K_DRAIN: case K_DISPEL: return ability_target(b, u) != NULL;
	}
	return 0;
}

/* --------------------------------------------------------------- blows */

static void start_attack(Battle *b, Fighter *u, Fighter *other) {
	double speed = 1.0 + u->haste;
	double total = u->interval / speed;
	double clip = (double)u->attack_frames / 30.0;
	double impact = (double)u->attack_impact / 30.0;
	if (clip > total) impact *= total / clip;
	if ((u->flags & F_FIRST) && !has_struck(u, other->id)) {
		impact = minf(impact, 0.12);
		if (other->action == A_ATTACK && other->impact_left > 0.0 && !(other->flags & F_FIRST)) {
			other->impact_left += 0.35;
			other->action_left += 0.35;
		}
	}
	u->action = A_ATTACK;
	u->action_left = total;
	u->impact_left = impact;
	u->action_target = other->id;
	double *e = note(b, E_ATTACK, 4);
	e[0] = u->id;
	e[1] = other->id;
	e[2] = total;
	e[3] = clip > 0 ? minf(1.0, total / clip) : 1.0;
}

static void start_cast(Battle *b, Fighter *u, const Fighter *current) {
	int frames = u->cast_frames > 0 ? u->cast_frames : u->attack_frames;
	int impact = u->cast_frames > 0 ? u->cast_impact : u->attack_impact;
	double speed = 1.0 + u->haste;
	double total = maxf(0.6, (double)frames / 30.0) / speed;
	const Fighter *target = ability_target(b, u);
	u->action = A_CAST;
	u->action_left = total;
	u->impact_left = (double)impact / 30.0 / speed;
	u->action_target = target ? target->id : current->id;
	if (target) u->facing = atan2(target->x - u->x, target->y - u->y);
	u->cooldown = u->a_cooldown;
	if (u->flags & F_RESTLESS) {
		u->impact_left = minf(u->impact_left, 0.2);
		u->action_left = minf(total, 0.45);
	}
	b->casts[u->team]++;
	double *e = note(b, E_CAST, 4);
	e[0] = u->id;
	e[1] = u->action_target;
	e[2] = total;
	e[3] = u->cast_frames > 0;
}

static double attack_damage(const Battle *b, const Fighter *u, const Fighter *target) {
	double raw = u->damage * (1.0 - u->weakened) * (1.0 + u->bless_attack);
	raw *= 1.0 + 0.05 * u->growth;
	if (u->first_hit_bonus > 0.0 && !has_struck(u, target->id)) raw *= 1.0 + u->first_hit_bonus;
	if (u->flags & F_TEAM) {
		int partners = 0;
		for (int i = 0; i < b->count; i++) {
			const Fighter *o = b->units[i];
			if (o != u && !o->dead && o->team == u->team && o->target == target->id) partners++;
		}
		raw *= 1.0 + 0.15 * mini(2, partners);
	}
	if (target->building) raw *= u->siege;
	return raw;
}

static void strike(Battle *b, Fighter *u, Fighter *target) {
	if (target->wall && !target->ranged && target->provoked < 0 && far_from(u, target) <= contact(target, u) + 1.2) target->provoked = u->id;
	if (target->evasion > 0.0 && !(u->flags & F_FLY) && randf(b) < target->evasion) {
		strikes(u, target->id);
		double *e = note(b, E_MISS, 3);
		e[0] = target->id;
		e[1] = u->id;
		e[2] = u->ranged;
		return;
	}
	double raw = attack_damage(b, u, target);
	strikes(u, target->id);
	u->hits_dealt++;
	double before = target->hp;
	int life = target->life;
	double dealt = harm(b, target, maxf(raw * 0.2, raw - target->defense), u->id, D_ATTACK, u->ranged);
	if ((u->flags & F_LIFETAP) && dealt > 0.0) heal(b, u, dealt * 0.25);
	if (u->lifesteal != 0.0 && dealt > 0.0) {
		heal(b, u, dealt * u->lifesteal);
		item_used(b, u);
	}
	if (!target->dead && target->life == life && !(target->flags & F_SCREEN)) {
		if (u->dispel_hit) item_used(b, u);
		if ((u->flags & F_DISENCHANT) || u->dispel_hit) dispel(b, target);
		switch (u->kind) {
		case K_POISON: poison(target, raw * u->a_share, u->a_seconds, u->id); break;
		case K_VENOM:
			poison(target, raw * u->a_share, u->a_seconds, u->id);
			if (!target->has_venom) {
				Venom v = { u->a_seconds, u->a_threshold, u->id };
				target->venom = v;
				target->has_venom = 1;
			}
			break;
		case K_WEAKEN:
			target->weakened = maxf(target->weakened, u->a_attack);
			target->weakened_left = u->a_seconds;
			break;
		case K_BURN: target->burn_left = maxf(target->burn_left, u->a_seconds); break;
		case K_SILENCE_HIT: target->silenced = maxf(target->silenced, u->a_seconds); break;
		}
		if ((u->flags & F_DESTROY) && u->kind != K_POISON && u->kind != K_VENOM) poison(target, raw * POISONOUS_SHARE, 3.0, u->id);
		if (u->g_poison != 0.0) {
			poison(target, raw * u->g_poison, 3.0, u->id);
			item_used(b, u);
		}
		if (u->g_venom != 0.0 && !target->has_venom) {
			Venom v = { 4.0, u->g_venom, u->id };
			target->venom = v;
			target->has_venom = 1;
			item_used(b, u);
		}
		if (u->paralyze != 0.0 && randf(b) < u->paralyze) {
			stun(b, target, u->paralyze_seconds);
			item_used(b, u);
		}
	}
	if (u->kind == K_GROW) u->growth = mini(u->growth_limit, u->growth + 1);
	if (!u->ranged && target->thorns != 0.0 && !u->dead) {
		item_used(b, target);
		harm(b, u, target->thorns, target->id, D_THORNS, 0);
	}
	if (u->storm != 0.0 && u->hits_dealt % u->storm_every == 0) {
		Fighter *other = nearest_enemy(b, target, 4.0, u->team, target);
		if (other && !(other->flags & F_SCREEN)) {
			note_one(b, N_STORM, u, other);
			item_used(b, u);
			harm(b, other, u->storm, u->id, D_STORM, 0);
		}
	}
	if (target->life != life && (u->flags & F_TRAMPLE)) {
		double excess = maxf(0.0, raw - before) + raw * 0.25;
		Fighter *next = nearest_enemy(b, target, 2.6, u->team, target);
		if (next && excess > 0.0) harm(b, next, maxf(excess * 0.2, excess - next->defense), u->id, D_TRAMPLE, 0);
	}
}

static void continue_action(Battle *b, Fighter *u) {
	if (u->stunned > 0.0 && u->impact_left > 0.0) {
		u->action = A_NONE;
		u->impact_left = -1.0;
		note_1(b, E_INTERRUPT, u->id);
		return;
	}
	u->action_left -= TICK;
	if (u->impact_left > 0.0) {
		u->impact_left -= TICK;
		if (u->impact_left <= 0.0) {
			Fighter *target = unit(b, u->action_target);
			if (target && target->team == u->team) target = NULL;
			if (u->action == A_ATTACK) {
				if (target && !target->dead && far_from(u, target) <= contact(u, target) + 1.2) strike(b, u, target);
			} else ability(b, u, target);
		}
	}
	if (u->action_left <= 0.0) {
		u->action = A_NONE;
		u->impact_left = -1.0;
	}
}

/* ------------------------------------------------------- a tick, in parts */

static void status(Battle *b, Fighter *u) {
	u->stunned = maxf(0.0, u->stunned - TICK);
	u->shut_left = maxf(0.0, u->shut_left - TICK);
	u->silenced = maxf(0.0, u->silenced - TICK);
	u->dusted = maxf(0.0, u->dusted - TICK);
	if (u->haste_left > 0.0) {
		u->haste_left -= TICK;
		if (u->haste_left <= 0.0) u->haste = 0.0;
	}
	if (u->weakened_left > 0.0) {
		u->weakened_left -= TICK;
		if (u->weakened_left <= 0.0) u->weakened = 0.0;
	}
	if (u->bless_left > 0.0) {
		u->bless_left -= TICK;
		if (u->bless_left <= 0.0) u->bless_attack = 0.0;
	}
	u->burn_left = maxf(0.0, u->burn_left - TICK);
	if (u->burn_left <= 0.0 && u->hp < u->max_hp) {
		double rate = u->regen;
		if (b->time - u->last_hurt >= 2.0) rate += u->rest_regen;
		if (rate > 0.0) u->hp = minf(u->max_hp, u->hp + u->max_hp * rate * TICK);
	}
	if (u->aura_regen != 0.0)
		for (int i = 0; i < b->count; i++) {
			Fighter *o = b->units[i];
			if (o->dead || o->team != u->team || o == u || far_from(o, u) > u->aura_radius) continue;
			if (o->burn_left <= 0.0) o->hp = minf(o->max_hp, o->hp + o->max_hp * u->aura_regen * TICK);
		}
	if (u->kind == K_PARASITE) {
		u->hp -= u->max_hp * u->a_share * TICK;
		if (u->hp <= 0.0) u->hp = 1.0;
	}
	if (u->kind == K_FATALIST && b->time - maxf(u->last_hurt, 0.0) >= u->a_seconds) {
		die(b, u, -1);
		return;
	}
	int life = u->life;
	/* A poison's blow can add no other poison, but may end this life. */
	int kept = 0, count = u->poison_count;
	for (int i = 0; i < count; i++) {
		Poison p = u->poisons[i];
		double amount = p.dps * TICK;
		p.left = p.left - TICK;
		if (amount > 0.0) harm(b, u, amount, p.source, D_POISON, 0);
		if (u->dead || u->life != life) return;
		if (p.left > 0.0) u->poisons[kept++] = p;
	}
	u->poison_count = kept;
	if (u->has_venom) {
		u->venom.left = u->venom.left - TICK;
		if (!(u->venom.left > 0.0)) {
			if (u->tier < 5 && u->rank < 2 && u->hp <= u->max_hp * u->venom.threshold) {
				Fighter bitten;
				bitten.id = u->venom.source;
				note_one(b, N_VENOM, &bitten, u);
				harm(b, u, u->hp + u->shield + 1.0, u->venom.source, D_DESTROY, 0);
				return;
			}
			u->has_venom = 0;
		}
	}
	if (u->cooldown > 0.0) u->cooldown -= TICK * u->recharge;
	if (u->rod_left > 0.0) u->rod_left -= TICK;
}

static double target_score(const Battle *b, const Fighter *u, const Fighter *o, int elusive) {
	double score = far_from(u, o);
	if (score > b->sight) return HUGE_VAL;
	if (o->building) score += LEAVE_BUILDING;
	if (elusive) {
		if (!b->endless) score -= (u->team == 0 ? o->x : -o->x) * 1.5;
		if (o->ranged) score -= 4.0;
	}
	if (u->shut_left > 0.0 && o->id == u->shut) score += LEAVE_SHUT;
	if (o->id == u->target) score -= 1.5;
	else if (!u->ranged && !elusive && o->ring >= 2) score += 1.5 * (o->ring - 1);
	return score;
}

static void choose_target(Battle *b, Fighter *u) {
	u->retarget = RETARGET;
	const Fighter *best = NULL;
	double best_score = HUGE_VAL;
	int elusive = (u->flags & F_ELUSIVE) != 0;
#define CONSIDER(o) \
	if (!(o)->dead && (o)->team != u->team) { \
		double score = target_score(b, u, (o), elusive); \
		if (score < best_score) { best_score = score; best = (o); } \
	}
	if (b->all_seen) {
		for (int i = 0; i < b->count; i++) CONSIDER(b->units[i])
	} else {
		Cells c = around(b, u->x, u->y, b->sight);
		EACH_AROUND(b, c, i) CONSIDER(b->units[i])
	}
#undef CONSIDER
	u->target = best ? best->id : -1;
}

typedef struct { Fighter *mover, *goal; } Move;

static void stand(Battle *b, Fighter *u) {
	u->moving = 0;
	u->target = -1;
	if (u->rod_left <= 0.0 && u->rod != 0.0) {
		Fighter *near = nearest_enemy(b, u, b->ranged_reach + 2.0, u->team, u);
		if (near) rod(b, u, near);
	}
	if (u->provoked < 0 || u->dusted > 0.0) return;
	Fighter *enemy = unit(b, u->provoked);
	u->provoked = -1;
	if (!enemy || enemy->dead || enemy->team == u->team || u->damage <= 0.0) return;
	u->target = enemy->id;
	start_attack(b, u, enemy);
}

static void shoot(Battle *b, Fighter *u) {
	u->moving = 0;
	Fighter *enemy = unit(b, u->focus);
	if (!enemy || enemy->dead || enemy->team == u->team || far_from(u, enemy) > u->reach) enemy = nearest_enemy(b, u, u->reach, u->team, u);
	u->target = enemy ? enemy->id : -1;
	if (enemy && u->dusted <= 0.0) start_attack(b, u, enemy);
}

static void think(Battle *b, Fighter *u, Move *moves, int *move_count) {
	if (u->action != A_NONE) {
		continue_action(b, u);
		return;
	}
	if (u->stunned > 0.0) {
		u->moving = 0;
		return;
	}
	if (u->wall) {
		if (u->ranged) shoot(b, u);
		else stand(b, u);
		return;
	}
	u->retarget -= TICK;
	Fighter *current = unit(b, u->target);
	int pressing = (u->flags & F_BERSERK) && current && !current->dead && current->team != u->team && far_from(u, current) <= contact(u, current) + 0.5;
	if (!current || current->dead || current->team == u->team || (u->retarget <= 0.0 && !pressing)) {
		choose_target(b, u);
		current = unit(b, u->target);
	}
	if (!current) {
		if (u->lane >= 0) {
			Move m = { u, NULL };
			moves[(*move_count)++] = m;
		} else u->moving = 0;
		return;
	}
	if (u->cooldown <= 0.0 && u->silenced <= 0.0 && u->kind >= K_BOLT && u->kind <= K_REVIVE && can_cast(b, u)) {
		start_cast(b, u, current);
		return;
	}
	if (u->rod_left <= 0.0 && u->rod != 0.0 && far_from(u, current) <= b->ranged_reach + 2.0) rod(b, u, current);
	if (far_from(u, current) <= contact(u, current)) {
		u->moving = 0;
		u->routed = 0;
		u->facing = atan2(current->x - u->x, current->y - u->y);
		if (u->dusted <= 0.0) start_attack(b, u, current);
		return;
	}
	Move m = { u, current };
	moves[(*move_count)++] = m;
}

/* --------------------------------------------------------------- walking */

static int collide(const Fighter *a, const Fighter *o) { return a->flies == o->flies || (a->flies && a->wall) || (o->flies && o->wall); }

static Group standing(Battle *b, const Fighter *u, double radius, const Fighter *other) {
	Group g = nobody(b);
	Cells c = around(b, u->x, u->y, radius);
	EACH_AROUND(b, c, i) {
		Fighter *o = b->units[i];
		if (o != u && o != other && !o->dead && (o->wall || o->action != A_NONE || o->stunned > 0.0) && collide(u, o)) g.at[g.count++] = o;
	}
	return g;
}

static int open_way(const Fighter *u, Group bodies, double hx, double hy, double length) {
	for (int i = 0; i < bodies.count; i++) {
		const Fighter *o = bodies.at[i];
		double ox = o->x - u->x, oy = o->y - u->y;
		double along = ox * hx + oy * hy;
		if (along <= 0.0) continue;
		double t = minf(along, length);
		ox -= hx * t;
		oy -= hy * t;
		double wide = (u->radius + o->radius) * BRUSH;
		if (ox * ox + oy * oy < wide * wide) return 0;
	}
	return 1;
}

static int way_left(int cell, double left, double top, double goal_x, double goal_y, double stop) {
	double dx = left + (cell % WAY_SIDE) * WAY_CELL - goal_x;
	double dy = top + (cell / WAY_SIDE) * WAY_CELL - goal_y;
	return (int)(maxf(0.0, sqrt(dx * dx + dy * dy) - stop) * 20.0);
}

static void heap_push(Ways *w, int32_t key) {
	if (w->heap_count == w->heap_room) {
		w->heap_room = w->heap_room * 2 + 1024;
		w->heap = (int32_t *)realloc(w->heap, sizeof(int32_t) * (size_t)w->heap_room);
	}
	int i = w->heap_count++;
	while (i > 0) {
		int above = (i - 1) >> 1;
		if (w->heap[above] <= key) break;
		w->heap[i] = w->heap[above];
		i = above;
	}
	w->heap[i] = key;
}

static int32_t heap_pop(Ways *w) {
	int32_t result = w->heap[0];
	int last = --w->heap_count;
	if (last == 0) return result;
	int32_t key = w->heap[last];
	int i = 0;
	for (;;) {
		int below = i * 2 + 1;
		if (below >= last) break;
		if (below + 1 < last && w->heap[below + 1] < w->heap[below]) below++;
		if (w->heap[below] >= key) break;
		w->heap[i] = w->heap[below];
		i = below;
	}
	w->heap[i] = key;
	return result;
}

static int find_way(Battle *b, Fighter *u, double goal_x, double goal_y, double stop, const Fighter *other) {
	static const int STEPS[8][3] = { { 1, 0, 10 }, { 0, 1, 10 }, { -1, 0, 10 }, { 0, -1, 10 }, { 1, 1, 14 }, { -1, 1, 14 }, { -1, -1, 14 }, { 1, -1, 14 } };
	Ways *w = &b->ways;
	double reach = WAY_HALF * WAY_CELL;
	Group bodies = standing(b, u, reach + u->radius + b->widest, other);
	memset(w->way_shut, 0, sizeof(w->way_shut));
	for (int i = 0; i < WAY_CELLS; i++) w->way_cost[i] = 1 << 30;
	memset(w->way_from, 0xff, sizeof(w->way_from));
	double left = u->x - reach, top = u->y - reach;
	for (int i = 0; i < bodies.count; i++) {
		const Fighter *o = bodies.at[i];
		double wide = (u->radius + o->radius) * BRUSH;
		int x0 = clampi((int)((o->x - wide - left) / WAY_CELL), 0, WAY_SIDE), x1 = clampi((int)((o->x + wide - left) / WAY_CELL) + 1, 0, WAY_SIDE - 1);
		int y0 = clampi((int)((o->y - wide - top) / WAY_CELL), 0, WAY_SIDE), y1 = clampi((int)((o->y + wide - top) / WAY_CELL) + 1, 0, WAY_SIDE - 1);
		for (int cy = y0; cy <= y1; cy++)
			for (int cx = x0; cx <= x1; cx++) {
				double ox = left + cx * WAY_CELL - o->x, oy = top + cy * WAY_CELL - o->y;
				if (ox * ox + oy * oy < wide * wide) w->way_shut[cy * WAY_SIDE + cx] = 1;
			}
	}
	int start = WAY_HALF * WAY_SIDE + WAY_HALF;
	w->way_shut[start] = 0;
	w->way_cost[start] = 0;
	w->heap_count = 0;
	int first = way_left(start, left, top, goal_x, goal_y, stop);
	heap_push(w, first * 4096 + start);
	int best = start, best_left = first, found = -1;
	int beyond = fabs(goal_x - u->x) - stop > reach || fabs(goal_y - u->y) - stop > reach;
	while (w->heap_count) {
		int cell = heap_pop(w) & 4095;
		if (w->way_shut[cell] == 2) continue;
		w->way_shut[cell] = 2;
		int cx = cell % WAY_SIDE, cy = cell / WAY_SIDE;
		int to_go = way_left(cell, left, top, goal_x, goal_y, stop);
		if (to_go < best_left) {
			best_left = to_go;
			best = cell;
		}
		if (to_go == 0 || (beyond && (cx == 0 || cy == 0 || cx == WAY_SIDE - 1 || cy == WAY_SIDE - 1))) {
			found = cell;
			break;
		}
		for (int s = 0; s < 8; s++) {
			int nx = cx + STEPS[s][0], ny = cy + STEPS[s][1];
			if (nx < 0 || ny < 0 || nx >= WAY_SIDE || ny >= WAY_SIDE) continue;
			int next = ny * WAY_SIDE + nx;
			if (w->way_shut[next] != 0) continue;
			if (STEPS[s][2] == 14 && (w->way_shut[cy * WAY_SIDE + nx] == 1 || w->way_shut[ny * WAY_SIDE + cx] == 1)) continue;
			double px = left + nx * WAY_CELL, py = top + ny * WAY_CELL;
			if (px < b->left || px > b->right || py < b->top || py > b->bottom) continue;
			int cost = w->way_cost[cell] + STEPS[s][2];
			if (cost >= w->way_cost[next]) continue;
			w->way_cost[next] = cost;
			w->way_from[next] = cell;
			heap_push(w, (cost + way_left(next, left, top, goal_x, goal_y, stop)) * 4096 + next);
		}
	}
	if (found < 0) {
		if (best_left > first - 20) return 0;
		found = best;
	}
	if (found == start) return 0;
	w->detour = w->way_cost[found] + way_left(found, left, top, goal_x, goal_y, stop) - first;
	int path[WAY_CELLS], length = 0;
	while (found != start) {
		path[length++] = found;
		found = w->way_from[found];
	}
	for (int n = 0; n < mini(length, 14); n++) {
		int cell = path[length - 1 - n];
		double px = left + (cell % WAY_SIDE) * WAY_CELL, py = top + (cell / WAY_SIDE) * WAY_CELL;
		double ox = px - u->x, oy = py - u->y;
		double away = sqrt(ox * ox + oy * oy);
		if (n > 0 && !open_way(u, bodies, ox / away, oy / away, away)) break;
		u->way_x = px;
		u->way_y = py;
	}
	return 1;
}

static void walk(Battle *b, Fighter *u, double goal_x, double goal_y, double stop, const Fighter *other) {
	double dx = goal_x - u->x, dy = goal_y - u->y;
	double length = sqrt(dx * dx + dy * dy);
	if (length < 0.001) return;
	double left = maxf(0.0, length - stop);
	double pace = minf(u->speed * TICK, left + 0.05);
	double hx = dx / length, hy = dy / length;
	u->route_left -= TICK;
	int goal_id = other ? other->id : -1;
	if (u->route_to != goal_id) {
		u->routed = 0;
		u->route_left = 0.0;
		u->route_to = goal_id;
	}
	double ahead = minf(left, LOOKAHEAD);
	Group bodies = standing(b, u, ahead + u->radius + b->widest, other);
	if (open_way(u, bodies, hx, hy, ahead)) u->routed = 0;
	else {
		if (u->routed) {
			double wx = u->way_x - u->x, wy = u->way_y - u->y;
			double far = sqrt(wx * wx + wy * wy);
			if (far < 0.3 || !open_way(u, bodies, wx / far, wy / far, minf(far, ahead))) u->route_left = 0.0;
		}
		if (u->route_left <= 0.0 && b->routes_left > 0) {
			b->routes_left--;
			u->route_left = ROUTE_SECONDS;
			u->routed = find_way(b, u, goal_x, goal_y, stop, other);
			if (other && (!u->routed || (b->ways.detour > LONG_WAY && u->shut_left <= 0.0))) {
				if (u->shut_left <= 0.0) u->retarget = 0.0;
				u->shut = other->id;
				u->shut_left = SHUT_SECONDS;
			}
		}
		if (u->routed) {
			hx = u->way_x - u->x;
			hy = u->way_y - u->y;
			double away = sqrt(hx * hx + hy * hy);
			if (away > 0.001) {
				hx /= away;
				hy /= away;
			}
		} else if (u->shut_left > 0.0 && other && u->shut == other->id) {
			u->moving = 0;
			u->facing = atan2(dx, dy);
			return;
		}
	}
	u->x = clampf(u->x + hx * pace, b->left, b->right);
	u->y = clampf(u->y + hy * pace, b->top, b->bottom);
	u->facing = atan2(hx, hy);
	u->moving = pace > 0.0001;
}

static void march(Battle *b, Fighter *u) {
	if (u->lane >= b->lane_count) return;
	const double *points = b->lane_points + 2 * b->lane_start[u->lane];
	int count = b->lane_start[u->lane + 1] - b->lane_start[u->lane];
	while (u->step < count) {
		double dx = points[u->step * 2] - u->x, dy = points[u->step * 2 + 1] - u->y;
		if (dx * dx + dy * dy > 9.0) break;
		u->step++;
	}
	if (u->step >= count) {
		u->moving = 0;
		return;
	}
	walk(b, u, points[u->step * 2], points[u->step * 2 + 1], 2.0, NULL);
}

static void separate(Battle *b) {
	for (int pass = 0; pass < 2; pass++)
		for (int i = 0; i < b->count; i++) {
			Fighter *a = b->units[i];
			if (a->dead) continue;
			Cells c = around(b, a->x, a->y, a->radius + b->widest);
			EACH_AROUND(b, c, j) {
				if (j <= i) continue;
				Fighter *o = b->units[j];
				if (a->wall && o->wall) continue;
				/* On a field seen from above, nobody comes to rest over another. */
				int aloft = !collide(a, o);
				if (aloft && (!b->endless || a->moving || o->moving)) continue;
				double dx = o->x - a->x, dy = o->y - a->y;
				double distance = sqrt(dx * dx + dy * dy);
				double wanted = (a->radius + o->radius) * APART;
				if (distance >= wanted) continue;
				if (distance > 0.001) {
					dx /= distance;
					dy /= distance;
				} else {
					dx = 0.0;
					dy = a->id < o->id ? 1.0 : -1.0;
				}
				double push = wanted - distance;
				int a_fixed = a->wall || a->action != A_NONE, o_fixed = o->wall || o->action != A_NONE;
				double a_share = 0.0, o_share = 0.0;
				if (a->wall) o_share = 1.0;
				else if (o->wall) a_share = 1.0;
				else if ((a_fixed && o_fixed) || aloft) a_share = o_share = 0.125;
				else if (a_fixed) o_share = 1.0;
				else if (o_fixed) a_share = 1.0;
				else {
					a_share = o->radius * o->radius / (a->radius * a->radius + o->radius * o->radius);
					o_share = 1.0 - a_share;
				}
				a->x -= dx * push * a_share;
				a->y -= dy * push * a_share;
				o->x += dx * push * o_share;
				o->y += dy * push * o_share;
			}
		}
	for (int i = 0; i < b->count; i++) {
		Fighter *u = b->units[i];
		if (u->wall) continue;
		u->x = clampf(u->x, b->left, b->right);
		u->y = clampf(u->y, b->top, b->bottom);
	}
}

static void clear_fallen(Battle *b) {
	int kept = 0;
	for (int i = 0; i < b->count; i++) {
		Fighter *u = b->units[i];
		if (u->dead && b->time - u->death_time > FALLEN_SECONDS) {
			b->index[u->id] = NULL;
			release(u);
		} else b->units[kept++] = u;
	}
	b->count = kept;
}

static void check_end(Battle *b) {
	int home = 0, visitor = 0;
	for (int i = 0; i < b->count; i++) {
		if (b->units[i]->dead) continue;
		if (b->units[i]->team == 0) home++;
		else if (b->units[i]->team == 1) visitor++;
	}
	if (home && visitor && b->time < b->time_limit && b->quiet < b->quiet_limit) return;
	b->finished = 1;
	b->winner = home && !visitor ? 0 : visitor && !home ? 1 : -1;
	note_1(b, E_END, b->winner);
}

static void tick(Battle *b) {
	scratch_reset(b);
	b->time += TICK;
	b->quiet += TICK;
	int count = b->count; /* Whoever appears meanwhile waits for the next tick. */
	for (int i = 0; i < count; i++)
		if (!b->units[i]->dead) status(b, b->units[i]);
	sort_places(b);
	count_rings(b);
	b->routes_left = b->route_limit;
	count = b->count;
	int backwards = b->ticks % 2 == 1;
	b->ticks++;
	Move *moves = (Move *)scratch(b, sizeof(Move) * (size_t)(count + 1));
	int move_count = 0;
	for (int i = 0; i < count; i++) {
		Fighter *u = b->units[backwards ? count - 1 - i : i];
		if (!u->dead) think(b, u, moves, &move_count);
	}
	for (int i = 0; i < move_count; i++) {
		Fighter *mover = moves[i].mover, *goal = moves[i].goal;
		if (mover->dead) continue;
		if (!goal) march(b, mover);
		else if (!goal->dead) walk(b, mover, goal->x, goal->y, contact(mover, goal), goal);
	}
	sort_places(b);
	separate(b);
	if (b->endless) {
		if (b->ticks % 20 == 0) clear_fallen(b);
	} else check_end(b);
}

/* ---------------------------------------------------------- the hand-over */

enum { ROW_NEW, ROW_CHANGE, ROW_BLAST, ROW_ENTER, ROW_DISMISS };

static int handed_count(void) {
	int n = 0;
#define X(field) n++;
	HANDED(X)
#undef X
	return n;
}

static void read_fighter(Fighter *f, const double *v) {
	memset(f, 0, sizeof(*f));
#define X(field) f->field = (__typeof__(f->field))*v++;
	HANDED(X)
#undef X
	begin(f);
}

static void battle_free(Battle *b) {
	for (int i = 0; i < b->count; i++) release(b->units[i]);
	free(b->units);
	free(b->index);
	free(b->lane_start);
	free(b->lane_points);
	free(b->head);
	free(b->next);
	free(b->events);
	free(b->ways.heap);
	while (b->chunks) {
		Chunk *c = b->chunks;
		b->chunks = c->next;
		free(c);
	}
	b->magic = 0;
	free(b);
}

static uint64_t from_halves(double low, double high) { return (uint64_t)low | ((uint64_t)high << 32); }

/* time, quiet, the random numbers' state and step, deaths, next id, ticks,
 * bounds, sight, span, endless, route limit, limits, reach, commanded, casts,
 * lanes (each its count and points), knights. */
static Battle *battle_new(const double *v, int64_t size) {
	if (size < 36) return NULL;
	const double *end = v + size;
	Battle *b = (Battle *)calloc(1, sizeof(Battle));
	if (!b) return NULL;
	b->magic = MAGIC;
	b->winner = -2;
	b->widest = 1.0;
	b->time = *v++;
	b->quiet = *v++;
	b->rng_state = from_halves(v[0], v[1]);
	b->rng_inc = from_halves(v[2], v[3]);
	v += 4;
	b->deaths = (int)*v++;
	b->next_id = (int)*v++;
	b->ticks = (int)*v++;
	b->left = *v++;
	b->top = *v++;
	b->right = *v++;
	b->bottom = *v++;
	b->width = *v++;
	b->height = *v++;
	b->sight = *v++;
	b->span = *v++;
	b->all_seen = isinf(b->sight) != 0;
	b->all_reached = isinf(b->span) != 0;
	b->endless = (int)*v++;
	b->route_limit = (int)*v++;
	b->quiet_limit = *v++;
	b->time_limit = *v++;
	b->ranged_reach = *v++;
	for (int i = 0; i < SIDES; i++) b->commanded[i] = (int)*v++;
	for (int i = 0; i < SIDES; i++) b->casts[i] = (int)*v++;
	b->lane_count = (int)*v++;
	b->lane_start = (int *)calloc((size_t)b->lane_count + 1, sizeof(int));
	b->lane_points = (double *)malloc(sizeof(double) * (size_t)(end - v + 1));
	int points = 0;
	for (int i = 0; i < b->lane_count; i++) {
		int n = v < end ? (int)*v++ : 0;
		b->lane_start[i] = points;
		for (int k = 0; k < n * 2 && v < end; k++) b->lane_points[points * 2 + k] = *v++;
		points += n;
	}
	b->lane_start[b->lane_count] = points;
	if (end - v >= 2 * handed_count()) {
		read_fighter(&b->knight[0], v);
		read_fighter(&b->knight[1], v + handed_count());
		b->knights = 1;
	}
	return b;
}

static void battle_put(Battle *b, const double *v, int64_t size) {
	const double *end = v + size;
	int fields = handed_count();
	scratch_reset(b);
	while (v < end) {
		int op = (int)*v++;
		if (op == ROW_NEW) {
			if (end - v < fields) return;
			Fighter *f = (Fighter *)malloc(sizeof(Fighter));
			read_fighter(f, v);
			v += fields;
			if (f->team < 0 || f->team >= SIDES || f->id <= 0 || unit(b, f->id)) release(f);
			else append(b, f);
		} else if (op == ROW_CHANGE) {
			if (end - v < 1) return;
			Fighter *f = unit(b, (int)*v++), none;
			if (!f) {
				memset(&none, 0, sizeof(none));
				f = &none;
			}
#define X(field) if (v < end) f->field = (__typeof__(f->field))*v++;
			CHANGED(X)
#undef X
		} else if (op == ROW_ENTER) {
			/* The aura of death of one that has just come. */
			if (end - v < 1) return;
			Fighter *f = unit(b, (int)*v++);
			if (f && !f->dead && f->kind == K_DEATH_AURA) death_aura(b, f);
		} else if (op == ROW_DISMISS) {
			if (end - v < 1) return;
			Fighter *f = unit(b, (int)*v++);
			if (f && !f->dead) {
				f->dead = 1;
				f->life++;
				f->hp = 0.0;
				f->action = A_NONE;
				f->moving = 0;
				f->death_time = b->time;
			}
		} else if (op == ROW_BLAST) {
			if (end - v < 7) return;
			int team = (int)v[0], source = (int)v[1];
			double x = v[2], y = v[3], radius = v[4], amount = v[5], seconds = v[6];
			v += 7;
			Group hit = nobody(b);
			for (int i = 0; i < b->count; i++) {
				Fighter *o = b->units[i];
				if (o->dead || o->team == team || o->building) continue;
				double dx = o->x - x, dy = o->y - y;
				if (sqrt(dx * dx + dy * dy) <= radius) hit.at[hit.count++] = o;
			}
			Fighter from;
			from.id = source;
			note_ability(b, N_BLAST, &from, hit);
			for (int i = 0; i < hit.count; i++) {
				if (seconds > 0.0) stun(b, hit.at[i], seconds);
				harm(b, hit.at[i], amount, source, D_ABILITY, 0);
			}
		} else return;
	}
}

static int returned_count(void) {
	int n = 0;
#define X(field) n++;
	RETURNED(X)
#undef X
	return n;
}

#define REPORT_HEAD (11 + 2 * SIDES)

static int64_t report_size(const Battle *b) { return REPORT_HEAD + (int64_t)returned_count() * b->count + b->event_numbers; }

static void report(Battle *b, double *v) {
	*v++ = b->time;
	*v++ = b->quiet;
	*v++ = b->finished;
	*v++ = b->winner;
	*v++ = b->deaths;
	*v++ = b->next_id;
	*v++ = b->ticks;
	*v++ = (double)(uint32_t)b->rng_state;
	*v++ = (double)(uint32_t)(b->rng_state >> 32);
	*v++ = b->count;
	*v++ = b->event_count;
	for (int i = 0; i < SIDES; i++) *v++ = b->commanded[i];
	for (int i = 0; i < SIDES; i++) *v++ = b->casts[i];
	for (int i = 0; i < b->count; i++) {
		const Fighter *f = b->units[i];
#define X(field) *v++ = (double)f->field;
		RETURNED(X)
#undef X
	}
	if (b->event_numbers) memcpy(v, b->events, sizeof(double) * (size_t)b->event_numbers);
	b->event_numbers = b->event_count = 0;
}

/* ------------------------------------------------------------ Godot binding */

static GDExtensionInterfaceGetProcAddress get_proc;
static GDExtensionClassLibraryPtr library;

static GDExtensionInterfaceVariantGetType variant_get_type;
static GDExtensionInterfacePackedFloat64ArrayOperatorIndex packed_index;
static GDExtensionInterfacePackedFloat64ArrayOperatorIndexConst packed_index_const;
static GDExtensionInterfaceStringNameNewWithLatin1Chars string_name_new;
static GDExtensionInterfaceStringNewWithLatin1Chars string_new;
static GDExtensionInterfaceClassdbRegisterExtensionClass6 register_class;
static GDExtensionInterfaceClassdbRegisterExtensionClassMethod register_method;
static GDExtensionInterfaceClassdbUnregisterExtensionClass unregister_class;
static GDExtensionPtrConstructor packed_new, packed_copy;
static GDExtensionPtrDestructor packed_free, string_name_free, string_free;
static GDExtensionPtrBuiltInMethod packed_size, packed_resize;
static GDExtensionTypeFromVariantConstructorFunc int_from_variant, packed_from_variant;
static GDExtensionVariantFromTypeConstructorFunc variant_from_int, variant_from_pba;

/* Opaque storage for builtin types (64-bit builds: PackedFloat64Array 16 bytes,
 * StringName and String 8). */
typedef struct { _Alignas(8) uint8_t data[16]; } Packed;
typedef struct { _Alignas(8) uint8_t data[8]; } Name;
typedef struct { _Alignas(8) uint8_t data[8]; } Text;

static int64_t packed_length(const Packed *p) {
	int64_t n = 0;
	packed_size((GDExtensionTypePtr)p, NULL, &n, 0);
	return n;
}

static Battle *battle_of(int64_t handle) {
	Battle *b = (Battle *)(intptr_t)handle;
	return b && b->magic == MAGIC ? b : NULL;
}

static int64_t native_begin(const Packed *header) {
	int64_t n = packed_length(header);
	return n > 0 ? (int64_t)(intptr_t)battle_new(packed_index_const(header, 0), n) : 0;
}

static int64_t native_put(int64_t handle, const Packed *rows) {
	Battle *b = battle_of(handle);
	int64_t n = packed_length(rows);
	if (!b) return 0;
	if (n > 0) battle_put(b, packed_index_const(rows, 0), n);
	return 1;
}

/* Runs up to `ticks` and builds the report in `result` (uninitialised). */
static void native_run(int64_t handle, int64_t ticks, Packed *result) {
	Battle *b = battle_of(handle);
	packed_new(result, NULL);
	if (!b) return;
	for (int64_t i = 0; i < ticks && !b->finished; i++) tick(b);
	int64_t want = report_size(b), err = 0;
	const GDExtensionConstTypePtr args[1] = { &want };
	packed_resize(result, args, &err, 1);
	if (err == 0) report(b, packed_index(result, 0));
}

static int64_t native_end(int64_t handle) {
	Battle *b = battle_of(handle);
	if (b) battle_free(b);
	return b != NULL;
}

/* Calls: ptrcall passes the values themselves, call passes Variants. */
enum { M_BEGIN, M_PUT, M_RUN, M_END, METHODS };

static void ptrcall(void *method, GDExtensionClassInstancePtr instance, const GDExtensionConstTypePtr *args, GDExtensionTypePtr ret) {
	(void)instance;
	switch ((intptr_t)method) {
	case M_BEGIN: *(int64_t *)ret = native_begin((const Packed *)args[0]); break;
	case M_PUT: *(int64_t *)ret = native_put(*(const int64_t *)args[0], (const Packed *)args[1]); break;
	case M_RUN:
		/* `ret` holds a constructed PackedFloat64Array: replace it. */
		packed_free(ret);
		native_run(*(const int64_t *)args[0], *(const int64_t *)args[1], (Packed *)ret);
		break;
	case M_END: *(int64_t *)ret = native_end(*(const int64_t *)args[0]); break;
	}
}

#define T_INT GDEXTENSION_VARIANT_TYPE_INT
#define T_PACKED GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT64_ARRAY
static const GDExtensionVariantType ARGS[METHODS][2] = {
	{ T_PACKED, GDEXTENSION_VARIANT_TYPE_NIL }, { T_INT, T_PACKED }, { T_INT, T_INT }, { T_INT, GDEXTENSION_VARIANT_TYPE_NIL },
};
static const int ARG_COUNT[METHODS] = { 1, 2, 2, 1 };

static void call(void *method, GDExtensionClassInstancePtr instance, const GDExtensionConstVariantPtr *args, GDExtensionInt count, GDExtensionVariantPtr ret, GDExtensionCallError *error) {
	(void)instance;
	int m = (int)(intptr_t)method;
	error->error = GDEXTENSION_CALL_OK;
	if (count != ARG_COUNT[m]) {
		error->error = count < ARG_COUNT[m] ? GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS : GDEXTENSION_CALL_ERROR_TOO_MANY_ARGUMENTS;
		error->expected = ARG_COUNT[m];
		return;
	}
	for (int i = 0; i < ARG_COUNT[m]; i++) {
		if (variant_get_type(args[i]) != ARGS[m][i]) {
			error->error = GDEXTENSION_CALL_ERROR_INVALID_ARGUMENT;
			error->argument = i;
			error->expected = ARGS[m][i];
			return;
		}
	}
	int64_t numbers[2] = { 0, 0 }, result = 0;
	Packed packed, out;
	int has_packed = 0;
	for (int i = 0; i < ARG_COUNT[m]; i++) {
		if (ARGS[m][i] == T_INT) int_from_variant(&numbers[i], (GDExtensionVariantPtr)args[i]);
		else {
			packed_from_variant(&packed, (GDExtensionVariantPtr)args[i]);
			has_packed = 1;
		}
	}
	if (m == M_RUN) {
		native_run(numbers[0], numbers[1], &out);
		variant_from_pba(ret, &out);
		packed_free(&out);
	} else {
		if (m == M_BEGIN) result = native_begin(&packed);
		else if (m == M_PUT) result = native_put(numbers[0], &packed);
		else result = native_end(numbers[0]);
		variant_from_int(ret, &result);
	}
	if (has_packed) packed_free(&packed);
}

static Name class_name, parent_name, empty_name;
static Text empty_text;

static GDExtensionPropertyInfo info(GDExtensionVariantType type, Name *name) {
	GDExtensionPropertyInfo p;
	p.type = type;
	p.name = name;
	p.class_name = &empty_name;
	p.hint = 0;
	p.hint_string = &empty_text;
	p.usage = 6; /* PROPERTY_USAGE_DEFAULT */
	return p;
}

static void add_method(int m, const char *name, const char *arg0, const char *arg1, GDExtensionVariantType ret) {
	Name method, a0, a1;
	string_name_new(&method, name, 0);
	string_name_new(&a0, arg0, 0);
	string_name_new(&a1, arg1 ? arg1 : "", 0);
	GDExtensionPropertyInfo args[2] = { info(ARGS[m][0], &a0), info(ARGS[m][1], &a1) };
	GDExtensionClassMethodArgumentMetadata meta[2] = {
		ARGS[m][0] == GDEXTENSION_VARIANT_TYPE_INT ? GDEXTENSION_METHOD_ARGUMENT_METADATA_INT_IS_INT64 : GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE,
		ARGS[m][1] == GDEXTENSION_VARIANT_TYPE_INT ? GDEXTENSION_METHOD_ARGUMENT_METADATA_INT_IS_INT64 : GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE,
	};
	GDExtensionPropertyInfo ret_info = info(ret, &empty_name);
	GDExtensionClassMethodInfo mi;
	memset(&mi, 0, sizeof(mi));
	mi.name = &method;
	mi.method_userdata = (void *)(intptr_t)m;
	mi.call_func = call;
	mi.ptrcall_func = ptrcall;
	mi.method_flags = GDEXTENSION_METHOD_FLAG_STATIC;
	mi.has_return_value = 1;
	mi.return_value_info = &ret_info;
	mi.return_value_metadata = ret == GDEXTENSION_VARIANT_TYPE_INT ? GDEXTENSION_METHOD_ARGUMENT_METADATA_INT_IS_INT64 : GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE;
	mi.argument_count = (uint32_t)ARG_COUNT[m];
	mi.arguments_info = args;
	mi.arguments_metadata = meta;
	register_method(library, &class_name, &mi);
	string_name_free(&method);
	string_name_free(&a0);
	string_name_free(&a1);
}

static void free_instance(void *userdata, GDExtensionClassInstancePtr instance) {
	(void)userdata;
	(void)instance;
}

static void initialize(void *userdata, GDExtensionInitializationLevel level) {
	(void)userdata;
	if (level != GDEXTENSION_INITIALIZATION_SCENE) return;
	string_name_new(&class_name, "ELNativeBattle", 0);
	string_name_new(&parent_name, "Object", 0);
	string_name_new(&empty_name, "", 0);
	string_new(&empty_text, "");
	GDExtensionClassCreationInfo6 ci;
	memset(&ci, 0, sizeof(ci));
	ci.is_abstract = 1;
	ci.is_exposed = 1;
	ci.free_instance_func = free_instance;
	register_class(library, &class_name, &parent_name, &ci);
	add_method(M_BEGIN, "begin", "header", NULL, T_INT);
	add_method(M_PUT, "put", "handle", "rows", T_INT);
	add_method(M_RUN, "run", "handle", "ticks", T_PACKED);
	add_method(M_END, "end", "handle", NULL, T_INT);
}

static void deinitialize(void *userdata, GDExtensionInitializationLevel level) {
	(void)userdata;
	if (level != GDEXTENSION_INITIALIZATION_SCENE) return;
	unregister_class(library, &class_name);
	string_name_free(&class_name);
	string_name_free(&parent_name);
	string_name_free(&empty_name);
	string_free(&empty_text);
}

#define LOAD(var, type, name) var = (type)get_proc(name); if (!var) return 0

EL_EXPORT GDExtensionBool el_battle_init(GDExtensionInterfaceGetProcAddress p_get_proc_address, GDExtensionClassLibraryPtr p_library, GDExtensionInitialization *r_initialization) {
	get_proc = p_get_proc_address;
	library = p_library;
	LOAD(variant_get_type, GDExtensionInterfaceVariantGetType, "variant_get_type");
	LOAD(packed_index, GDExtensionInterfacePackedFloat64ArrayOperatorIndex, "packed_float64_array_operator_index");
	LOAD(packed_index_const, GDExtensionInterfacePackedFloat64ArrayOperatorIndexConst, "packed_float64_array_operator_index_const");
	LOAD(string_name_new, GDExtensionInterfaceStringNameNewWithLatin1Chars, "string_name_new_with_latin1_chars");
	LOAD(string_new, GDExtensionInterfaceStringNewWithLatin1Chars, "string_new_with_latin1_chars");
	LOAD(register_class, GDExtensionInterfaceClassdbRegisterExtensionClass6, "classdb_register_extension_class6");
	LOAD(register_method, GDExtensionInterfaceClassdbRegisterExtensionClassMethod, "classdb_register_extension_class_method");
	LOAD(unregister_class, GDExtensionInterfaceClassdbUnregisterExtensionClass, "classdb_unregister_extension_class");
	GDExtensionInterfaceVariantGetPtrConstructor get_constructor;
	GDExtensionInterfaceVariantGetPtrDestructor get_destructor;
	GDExtensionInterfaceVariantGetPtrBuiltinMethod get_method;
	GDExtensionInterfaceGetVariantToTypeConstructor get_to_type;
	GDExtensionInterfaceGetVariantFromTypeConstructor get_from_type;
	LOAD(get_constructor, GDExtensionInterfaceVariantGetPtrConstructor, "variant_get_ptr_constructor");
	LOAD(get_destructor, GDExtensionInterfaceVariantGetPtrDestructor, "variant_get_ptr_destructor");
	LOAD(get_method, GDExtensionInterfaceVariantGetPtrBuiltinMethod, "variant_get_ptr_builtin_method");
	LOAD(get_to_type, GDExtensionInterfaceGetVariantToTypeConstructor, "get_variant_to_type_constructor");
	LOAD(get_from_type, GDExtensionInterfaceGetVariantFromTypeConstructor, "get_variant_from_type_constructor");
	packed_new = get_constructor(GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT64_ARRAY, 0);
	packed_copy = get_constructor(GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT64_ARRAY, 1);
	packed_free = get_destructor(GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT64_ARRAY);
	string_name_free = get_destructor(GDEXTENSION_VARIANT_TYPE_STRING_NAME);
	string_free = get_destructor(GDEXTENSION_VARIANT_TYPE_STRING);
	Name size_name, resize_name;
	string_name_new(&size_name, "size", 0);
	string_name_new(&resize_name, "resize", 0);
	packed_size = get_method(GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT64_ARRAY, &size_name, 3173160232);
	packed_resize = get_method(GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT64_ARRAY, &resize_name, 848867239);
	string_name_free(&size_name);
	string_name_free(&resize_name);
	int_from_variant = get_to_type(GDEXTENSION_VARIANT_TYPE_INT);
	packed_from_variant = get_to_type(GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT64_ARRAY);
	variant_from_int = get_from_type(GDEXTENSION_VARIANT_TYPE_INT);
	variant_from_pba = get_from_type(GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT64_ARRAY);
	if (!packed_new || !packed_copy || !packed_free || !string_name_free || !string_free || !packed_size || !packed_resize
			|| !int_from_variant || !packed_from_variant || !variant_from_int || !variant_from_pba)
		return 0;
	r_initialization->minimum_initialization_level = GDEXTENSION_INITIALIZATION_SCENE;
	r_initialization->userdata = NULL;
	r_initialization->initialize = initialize;
	r_initialization->deinitialize = deinitialize;
	return 1;
}
