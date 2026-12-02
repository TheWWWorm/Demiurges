"""EL2 1.03 source-derived MDWP ordering. This does not execute the 1.03 binary.

006b5d30 discards each victim card through 00755f30, then runs one BMWM
trial (00756510); after emptying the hand it deals the accumulated damage.
00755f30's WEAK/CLIG retort picks three caster cards using the same LCG.
"""
import json
from pathlib import Path

OUT = Path(__file__).parent
CHANCE = 0.209999993443489

def replay(original_order):
    state, damage = 212, 0
    hand = ['ZAPP', 'STRG', 'SHSK', 'PSBR', 'MGHT']
    trace = []
    def random15(event):
        nonlocal state
        state = (state * 0x343fd + 0x269ec3) & 0xffffffff
        word = (state >> 16) & 0x7fff
        trace.append(dict(event=event, state=state, random15=word))
        return word
    def trial():
        nonlocal damage
        success = random15('BMWM') / 32767.0 < CHANCE
        trace[-1]['success'] = success
        damage += 3 * success
    if original_order: trial()  # First victim card is ordinary ZAPP.
    for i in range(3):
        index = random15('WEAK retort') % len(hand)
        trace[-1]['discarded'] = hand.pop(index)
    trial()
    if not original_order: trial()
    return dict(health=20-damage, caster_hand=hand, rng=state, trace=trace)

expected, implemented = replay(True), replay(False)
live = json.loads((OUT/'bmwm-retort-live.json').read_text())
assert implemented['health'] == live['live_health']
assert implemented['caster_hand'] == live['live_caster_hand']
assert implemented['rng'] == live['live_rng']
assert expected['health'] == 14 and expected['caster_hand'] == ['STRG','PSBR']
result = dict(finding='BLACK-MDWP-BMWM-ORDER', edition='el2',
              evidence_type='Final 1.03 source-derived LCG trace plus current live execution; not final-binary execution',
              original_refs=['EL2 1.03 006b5d30:35-45', 'EL2 1.03 00755f30:78-99', 'EL2 1.03 00756330'],
              current_refs=['game/src/duel/state.gd:1468'],
              seed=212, chance=CHANCE, expected=expected, implemented=implemented,
              live={k:v for k,v in live.items() if k != 'events'},
              native_scope='Native intentionally abstracts random discards and specialization RNG; do not claim this exact seeded live ordering from its expected-value result.')
(OUT/'bmwm-retort-expected.json').write_text(json.dumps(result, indent=2)+'\n')
print(json.dumps(result))
