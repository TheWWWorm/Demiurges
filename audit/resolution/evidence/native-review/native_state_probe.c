/* Authored audit probe; includes the repository implementation at compile time.
 * No original-game source or binary is copied into this evidence directory. */
#ifdef REVIEW_WORKTREE
#include "../../../../build/audit-fixes/worktrees/native/game/native/el_duel_brain.c"
#else
#include "../../../../game/native/el_duel_brain.c"
#endif
#include <assert.h>
#include <stdio.h>

static void copy_hash_capacity(void) {
    Search x = {0};
    State a = {0}, b;
    a.rules = &x;
    a.n = 1;
    a.u[0].id = 4;
    a.u[0].listener_order = 19;
    a.u[0].army_order = 3;
    a.u[0].base_flags = F_FLY;
    a.u[0].base_regeneration = 2;
    a.u[0].base_power = 4;
    a.u[0].base_toughness = 5;
    a.u[0].aura_leave = 1;
    a.next_enchantment = 33;
    a.next_army_order = 4;
    a.hero_enchs = 1;
    a.hero_ench[0].id = 22;
    a.hero_ench[0].kind = HE_PERSONAL;
    a.hero_ench[0].holder = 0;
    a.hero_ench[0].caster = 1;
    a.hero_ench[0].used = 2;
    a.hero_ench[0].members = 1;
    a.hero_ench[0].temporary_flags = F_FLY;
    a.hero_ench[0].skip_end = 1;
    a.hero_ench[0].worth = 3;
    a.hero_ench[0].forest = 2;
    a.enchs = 1;
    a.ench[0].id = 28;
    a.ench[0].power = 5;
    a.ench[0].flags = F_FLY;
    a.fallen[1] = 1;
    memset(&b, 0x7f, sizeof(b));
    copy_position(&b, &a);
    assert(state_key(&a) == state_key(&b));
    assert(memcmp(a.u, b.u, sizeof(Unit)) == 0);
    assert(memcmp(a.hero_ench, b.hero_ench, sizeof(a.hero_ench)) == 0);
    assert(memcmp(a.ench, b.ench, sizeof(Ench)) == 0);
    assert(b.next_enchantment == 33 && b.next_army_order == 4 && b.fallen[1] == 1);
    int changed = 0;
#define HASH_FIELD(field) do { copy_position(&b, &a); b.field++; assert(state_key(&a) != state_key(&b)); changed++; } while (0)
    HASH_FIELD(next_enchantment);
    HASH_FIELD(next_army_order);
    HASH_FIELD(leave_depth);
    HASH_FIELD(batch_dispel);
    HASH_FIELD(in_end_callbacks);
    HASH_FIELD(hero_ench[0].id);
    HASH_FIELD(hero_ench[0].caster);
    HASH_FIELD(hero_ench[0].used);
    HASH_FIELD(hero_ench[0].members);
    HASH_FIELD(hero_ench[0].temporary_flags);
    HASH_FIELD(hero_ench[0].skip_end);
    HASH_FIELD(hero_ench[0].worth);
    HASH_FIELD(hero_ench[0].forest);
    HASH_FIELD(ench[0].id);
    HASH_FIELD(ench[0].power);
    HASH_FIELD(ench[0].flags);
    HASH_FIELD(u[0].listener_order);
    HASH_FIELD(u[0].army_order);
    HASH_FIELD(u[0].base_flags);
    HASH_FIELD(u[0].base_regeneration);
    HASH_FIELD(u[0].base_power);
    HASH_FIELD(u[0].base_toughness);
    HASH_FIELD(u[0].aura_leave);
    HASH_FIELD(fallen[1]);
#undef HASH_FIELD
    copy_position(&b, &a);
    b.hero_enchs = MAX_HERO_ENCH;
    assert(hero_record(&b, 0, HE_ENRG, 0, 1, 1, 0) == NULL && b.limit);
    copy_position(&b, &a);
    b.enchs = MAX_ENCH;
    assert(note_ench(&b, 0, &b.u[0], 0, EN_PLAIN, 1, 1, 0, 0, 0) == NULL && b.limit);
    copy_position(&b, &a);
    b.next_enchantment = ENCH_TOKEN;
    assert(hero_record(&b, 0, HE_ENRG, 0, 1, 1, 0) != NULL && b.limit);
    printf("copy/hash/capacity: %d field changes alter hash; active records preserved; three overflow guards pass\n", changed);
}

static void identities_and_grants(void) {
    Search x = {0};
    State s = {0};
    s.rules = &x;
    s.n = 1;
    s.u[0].owner = 1;
    s.u[0].toughness = s.u[0].raw = 5;
    s.u[0].flags = F_FLY;
    s.u[0].regeneration = 2;
    s.enchs = 2;
    s.ench[0] = (Ench){.id=100, .unit=0, .kind=EN_PLAIN, .code=17, .price=2, .ready=1000, .flags=F_FLY, .regen=2};
    s.ench[1] = (Ench){.id=101, .unit=0, .kind=EN_PLAIN, .code=17, .price=6, .ready=5000, .flags=F_FLY, .regen=2};
    assert(ench_price(&x, &s, 0, ENCH_TOKEN+100, 1) == 2);
    assert(ench_price(&x, &s, 0, ENCH_TOKEN+101, 1) == 6);
    Dispel choices[4];
    assert(dispel_choices(&x, &s, 0, choices, 4) == 2);
    assert(choices[0].what == ENCH_TOKEN+101 && choices[1].what == ENCH_TOKEN+100);
    assert(every_ench(&s, choices, 4) == 2);
    assert(choices[0].what == ENCH_TOKEN+100 && choices[1].what == ENCH_TOKEN+101);
    forget_ench(&s, 0);
    restore_grants(&s, 0, F_FLY, 1);
    assert((s.u[0].flags & F_FLY) && s.u[0].regeneration == 2);
    forget_ench(&s, 0);
    restore_grants(&s, 0, F_FLY, 1);
    assert(!(s.u[0].flags & F_FLY) && s.u[0].regeneration == 0);
    HeroEnch *e = hero_record(&s, 1, HE_OST1, 1, 18, 3, 1);
    assert(e);
    x.charm[HE_OST1].fixed = 2;
    assert(ench_price(&x, &s, -2, ENCH_TOKEN+e->id, 3) == 3);
    assert(ench_price(&x, &s, -2, ENCH_TOKEN+e->id, 1) == -1);
    printf("identities/grants: duplicate copies remain distinct; stronger heuristic choice retained; duplicate grants survive; trap copy is allowed\n");
}

static void import_records(void) {
    const int size = FIXED + UNIT_FIELDS + ENCH_FIELDS;
    int32_t *in = calloc((size_t)size, sizeof(*in));
    assert(in);
    in[0] = 13;
    in[11] = 1;
    in[15] = 1;
    in[30] = 33;
    in[40] = 1;
    int32_t *h = in + 41;
    h[0]=22; h[1]=0; h[2]=HE_PERSONAL; h[3]=1;
    h[6]=1|4; h[7]=2; h[8]=3; h[9]=F_FLY; h[10]=1; h[11]=1;
    int32_t *u = in + FIXED;
    u[0]=4; u[1]=0; u[2]=4; u[3]=5; u[11]=-1;
    u[75]=F_FLY; u[76]=2; u[77]=19; u[78]=1; u[79]=4; u[80]=5;
    int32_t *e = u + UNIT_FIELDS;
    e[0]=0; e[1]=1; e[2]=EN_PLAIN; e[3]=17; e[4]=2;
    e[8]=F_FLY; e[12]=2; e[13]=28;
    Search x;
    State s;
    int phase, turns, develop;
    assert(read_state(in, size, &x, &s, &phase, &turns, &develop));
    assert(s.next_enchantment == 33 && s.hero_enchs == 1 && s.enchs == 1);
    assert(s.hero_ench[0].id == 22 && s.hero_ench[0].caster == 1 && s.hero_ench[0].used == 2);
    assert(s.hero_ench[0].members == 1 && s.hero_ench[0].temporary_flags == F_FLY && s.hero_ench[0].skip_end == 1);
    assert(s.u[0].id == 4 && s.u[0].listener_order == 19);
    assert(s.u[0].base_flags == F_FLY && s.u[0].base_regeneration == 2);
    assert(s.u[0].aura_leave == 1 && s.u[0].base_power == 4 && s.u[0].base_toughness == 5);
    assert(s.ench[0].id == 28 && s.ench[0].flags == F_FLY && s.ench[0].regen == 2);
    free(in);
    printf("ABI import: real IDs, listener order, base fields, temporary member/expiry/flag metadata preserved\n");
}

static void repaired_instance_consumers(void) {
    Search x = {0};
    State s = {0};
    s.rules = &x;
    s.n = 1;
    s.u[0].owner = 0;
    s.u[0].flags = F_RESTING;
    s.u[0].blocks = -1;
    s.u[0].toughness = s.u[0].raw = 5;
    s.health[0] = s.health[1] = 20;
    s.ether[0] = 20;
    s.next_enchantment = 10;
    lay_charm(&x, &s, 0, HE_ENRG);
    lay_charm(&x, &s, 0, HE_ENRG);
    s.hero_ench[1].used = 1;
    s.used[0][HE_ENRG] = 1;
    x.spec[0] = SPEC_BENG;
    x.spec_p[0] = 1.0;
    assert(use_hero_ability(&x, &s, HE_ENRG, 0, 0));
    assert(s.hero_ench[0].used == 0 && s.hero_ench[1].used == 1 && s.used[0][HE_ENRG] == 1);
    dispel(&x, &s, -1, ENCH_TOKEN+11, 0);
    assert(s.hero_enchs == 1 && s.hero_ench[0].id == 10 && s.used[0][HE_ENRG] == 0);

    memset(&s, 0, sizeof(s));
    memset(&x, 0, sizeof(x));
    s.rules = &x;
    s.next_enchantment = 10;
    lay_charm_from(&x, &s, 0, HE_ENVM, 0);
    lay_charm_from(&x, &s, 0, HE_ENRG, 1);
    strip_hero_own(&s, 0, 1);
    assert(s.hero_enchs == 1 && s.hero_ench[0].id == 11 && s.hero_ench[0].caster == 1);
    assert(s.he[0][HE_ENVM] == 0 && s.he[0][HE_ENRG] == 1);

    memset(&s, 0, sizeof(s));
    memset(&x, 0, sizeof(x));
    s.rules = &x;
    s.second = 1;
    s.health[0] = s.health[1] = 20;
    s.ether[0] = 20;
    s.held[0] = 1;
    s.next_enchantment = 10;
    x.edition = 1;
    x.hand[0][0] = (Card){.effect=EFF_CLEANSE, .cost=1, .printed=1, .uses=-1};
    HeroEnch *a = hero_record(&s, 0, HE_FOREST, 0, 20, 1, 0);
    HeroEnch *b = hero_record(&s, 0, HE_FOREST, 0, 21, 2, 0);
    assert(a && b);
    a->forest = 1;
    b->forest = 2;
    s.forest[0] = 2;
    assert(cast_card(&x, &s, 0, 0, NO_TARGET, 0));
    assert(s.ether[0] == 17 && s.hero_enchs == 0);
    printf("instance consumers: mastery clears the reused copy; own-only stripping uses caster; Cleanse pays for both forests\n");
}

static void regeneration_roll_case(int second, int mastery, int disease, int pale_revival) {
    Search x = {0};
    State s = {0};
    s.rules = &x;
    s.second = second;
    x.edition = second;
    s.health[0] = s.health[1] = 20;
    s.ether[0] = 10;
    s.next_enchantment = 10;
    s.n = 1;
    s.u[0].owner = 0;
    s.u[0].blocks = -1;
    s.u[0].kind = 1;
    s.u[0].toughness = s.u[0].raw = s.u[0].base_toughness = 2;
    s.u[0].power = s.u[0].base_power = 1;
    s.u[0].damage = 2;
    s.u[0].regeneration = s.u[0].base_regeneration = 1;
    s.u[0].mastery = (int8_t)mastery;
    s.u[0].listener_order = 1;
    x.spec[0] = mastery;
    x.spec_p[0] = 0.25;
    x.pool[0] = (Card){.effect=EFF_SUMMON, .kind=1, .cost=1, .printed=1, .power=1, .toughness=2, .regeneration=1};
    if (disease) lay_charm_from(&x, &s, 1, HE_FTDS, 1);
    if (pale_revival) {
        s.u[0].flags = F_PLANE;
        s.u[0].damage = 0;
        s.held[0] = 1;
        s.grave[0] = s.known[0] = 1;
        s.graves[0][0] = 2;
        x.pool[1] = (Card){.effect=EFF_SUMMON, .kind=2, .cost=1, .printed=1, .power=1, .toughness=1};
        x.hand[0][0] = (Card){.effect=EFF_PALE_REVIVAL, .cost=0, .choice=1, .uses=-1};
        assert(cast_card(&x, &s, 0, 0, 0, 0));
    } else finish_unit(&s, 0);
    if (disease) {
        assert(s.credit[0] == 0.0 && (s.u[0].flags & F_DEAD));
    } else {
        assert(s.credit[0] == 0.25 && !(s.u[0].flags & F_DEAD));
        assert(s.u[0].damage == 0 && (s.u[0].flags & F_REGENERATED));
    }
}

static void fatal_disease_and_fallen(void) {
    const int masteries[2] = { SPEC_RRTR, SPEC_GFNR };
    for (int second = 0; second < 2; second++)
        for (int k = 0; k < 2; k++)
            for (int disease = 0; disease < 2; disease++)
                regeneration_roll_case(second, masteries[k], disease, 0);
    for (int k = 0; k < 2; k++)
        for (int disease = 0; disease < 2; disease++)
            regeneration_roll_case(1, masteries[k], disease, 1);
    printf("Fatal Disease: 12 RRTR/GFNR cases pass; disease skips credit consumption in both finish_unit and Pale Revival, controls consume credit\n");

    for (int fallen = 0; fallen < 2; fallen++) {
        Search x = {0};
        State s = {0};
        s.rules = &x;
        s.health[0] = 5;
        s.health[1] = 20;
        s.fallen[0] = (int8_t)fallen;
        x.spec[0] = SPEC_ATMF;
        x.spec_p[0] = 0.25;
        int landed = hurt_hero_by(&s, 0, 3, -1, 0);
        assert(s.health[0] == 2 && s.health[1] == 20);
        assert(s.credit[0] == (fallen ? 0.0 : 0.25));
        assert(landed == (fallen ? 0 : 3));
        assert(s.fallen[0] == fallen);
    }
    Search x = {0};
    State s = {0};
    s.rules = &x;
    s.health[0] = 5;
    s.health[1] = 20;
    s.fallen[0] = 1;
    s.n = 1;
    s.u[0].owner = 1;
    s.u[0].flags = F_LIFETAP;
    lay_charm(&x, &s, 0, HE_FDBK);
    lay_charm(&x, &s, 0, HE_ETCH);
    lay_charm(&x, &s, 0, HE_LFGR);
    assert(hurt_hero_by(&s, 0, 3, 0, 0) == 0);
    assert(s.health[0] == 2 && s.health[1] == 20 && s.fallen[0] == 1);
    assert(s.he[0][HE_FDBK] == 1 && s.he[0][HE_ETCH] == 1 && s.he[0][HE_LFGR] == 1);
    assert(s.hero_enchs == 3 && s.credit[0] == 0.0);
    printf("positive-health fallen: no mastery roll, reflection, guard use, or lifetap; raw health still decreases and defeat remains latched\n");
}

static void explicit_temporary_expiry(void) {
    for (int expiry = 1; expiry <= 2; expiry++) {
        Search x = {0};
        State s = {0};
        s.rules = &x;
        x.no_draws = 1;
        s.health[0] = s.health[1] = 20;
        s.n = 1;
        int owner = expiry == 1 ? 1 : 0;
        s.attacker = 1 - owner;
        s.u[0].owner = (int8_t)owner;
        s.u[0].blocks = -1;
        s.u[0].power = s.u[0].base_power = 1;
        s.u[0].toughness = s.u[0].raw = s.u[0].base_toughness = 1;
        s.u[0].flags = F_BERSERK;
        s.u[0].passing = 1;
        s.u[0].passing_flags = F_BERSERK;
        s.next_enchantment = 10;
        HeroEnch *e = hero_record(&s, owner, HE_PERSONAL, 1, 0, 0, 1);
        assert(e);
        e->used = (int8_t)expiry;
        e->members = 1;
        e->temporary_flags = F_BERSERK;
        e->forest = 0;
        end_turn(&x, &s);
        assert(s.attacker == owner && s.hero_enchs == 1);
        assert(s.hero_ench[0].used == expiry && (s.u[0].flags & F_BERSERK));
        end_turn(&x, &s);
        assert(s.hero_enchs == 0 && !(s.u[0].flags & F_BERSERK));
    }
    printf("temporary expiry: explicit until_turn_of and keeper modes survive turn-start ability reset and expire on the correct next end\n");
}

int main(void) {
    printf("ABI 13 representation probe; HeroEnch fields=%d, Unit fields=%d\n", HERO_ENCH_FIELDS, UNIT_FIELDS);
    copy_hash_capacity();
    identities_and_grants();
    import_records();
    repaired_instance_consumers();
    fatal_disease_and_fallen();
    explicit_temporary_expiry();
    puts("PASS");
    return 0;
}
