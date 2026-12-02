/* Focused native-only callback boundary, supplementing public-command replays.
 * Compile from the repository with gcc -std=c11 -O0 -pthread ... -lm. */
#include "../../../game/native/el_duel_brain.c"
#include <assert.h>
#include <stdio.h>

int main(void) {
    int cases = 0;
    for (int edition = 0; edition < 2; edition++) {
        for (int reaction = 0; reaction < 3; reaction++) {
            Search x = {0};
            State s = {0};
            x.edition = edition;
            x.spec[1] = SPEC_ATMF;
            s.rules = &x;
            s.second = edition;
            s.health[0] = 20;
            s.health[1] = 5;
            s.fallen[1] = 1;
            s.he[1][HE_LFGR] = s.he[1][HE_ENBR] = s.he[1][HE_ETCH] = 1;
            s.he[0][HE_ETCH] = 1;
            if (reaction == 1) s.he[0][HE_FDBK] = 1;
            if (reaction == 2) s.he[0][HE_LNRD] = 1;
            int reflected = reaction ? 2 : (edition ? 4 : 2);
            int dealt = hurt_hero_by(&s, 0, 2, -1, 0);
            assert(dealt == (reaction ? 0 : 2));
            assert(s.health[0] == (reaction ? 20 : 18));
            assert(s.health[1] == 5 - reflected);
            assert(s.fallen[1] && s.he[1][HE_LFGR] == 1);
            assert(s.credit[1] == 0 && s.revived[1] == 0);
            cases++;
        }
    }
    printf("APPROVED_NATIVE_CALLBACKS %d cases: fallen recipients lose visible health without protection, reflection or revival\n", cases);
    return 0;
}
