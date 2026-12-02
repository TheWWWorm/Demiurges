"""Read-only bounded execution against inspection's original EL1 / EL2 1.01 images.
No 1.03 parity is inferred from this output.
"""
import json
import sys
from pathlib import Path
sys.dont_write_bytecode = True
ROOT = "/mnt/wsl/PHYSICALDRIVE0p2/home/llm2x/Documents/etherlords/inspection"
sys.path[:0] = [ROOT, ROOT + "/oracle-env/lib/python3.12/site-packages"]
from verify_native_spell_durations import Durations

rows = []

def cast(r, side, card, targets):
    r.c.set_phase(2, side)
    r.c.add_card(side, card)
    assert r.cast(side, card, targets), (card, targets)

def remove(r, holder, card, side=0):
    e = next(e for h, code, e in r.enchantments() if h == holder and code == card)
    cast(r, side, "PRFY", [r.c.w.sget(e + 4)])

def board(r, creature="GROG"):
    c = r.c
    c.new_battle(lcg=212)
    for side in (0, 1):
        c.hero(side, health=20, mana=100, channels=3, level=1)
        c.w.put(c.heroes[side] + 8, 20)
        c.w.put(c.heroes[side] + (0x68 if r.edition == "el1" else 0x74), 0xffffffff)
    c.set_phase(2, 0)
    for side in (0, 1):
        c.creature(c.summon(side, creature), sick=False)

def record(r, case, extra=None):
    row = {"edition": r.edition, "version": "inspection baseline (EL2 1.01)", "case": case, "state": r.snapshot()}
    if extra: row.update(extra)
    rows.append(row)
    print(json.dumps(row), flush=True)

for edition in ("el1", "el2"):
    r = Durations(edition)
    board(r)
    for _ in range(2): cast(r, 0, "CLFR", [2])
    for _ in range(2): remove(r, 2, "CLFR")
    r.c.set_phase(2, 0)
    attack = bool(r.c.execute(r.c.command("Attack", 0, 2)))
    assert r.c.execute(r.c.command("NextPhase", 0))
    block = bool(r.c.execute(r.c.command("Block", 1, 3, 2)))
    assert r.c.execute(r.c.command("NextPhase", 1))
    record(r, "CLFR twice, dispel both, attack ground blocker", {"attack": attack, "block": block})

    board(r)
    for _ in range(2): cast(r, 0, "HAST", [])
    remove(r, 0, "HAST")
    r.c.set_phase(2, 0)
    assert r.c.execute(r.c.command("Attack", 0, 2))
    assert r.c.execute(r.c.command("NextPhase", 0))
    assert r.c.execute(r.c.command("Block", 1, 3, 2))
    assert r.c.execute(r.c.command("NextPhase", 1))
    record(r, "HAST twice, dispel one, attack equal blocker")

    board(r)
    for _ in range(2): cast(r, 0, "IMMB", [2])
    remove(r, 2, "IMMB")
    assert r.end_turn()
    assert r.end_turn()
    record(r, "IMMB twice, dispel one, pass two turns")

    for forest in ("DNFR", "DRFR", "ANFR"):
        board(r, "STRT")
        for _ in range(2): cast(r, 1, forest, [])
        remove(r, 1, forest)
        r.c.set_phase(2, 0)
        attack = bool(r.c.execute(r.c.command("Attack", 0, 2)))
        record(r, forest + " twice, dispel one, attack 1-power rat", {"attack": attack})

    board(r)
    for _ in range(2): cast(r, 0, "FURY", [])
    remove(r, 0, "FURY")
    r.c.set_phase(2, 0)
    assert r.c.execute(r.c.command("NextPhase", 0))
    assert r.c.execute(r.c.command("NextPhase", 1))
    in_defence = r.c.w.get(r.c.state + r.c.spec["phase"]) == 3
    if in_defence: assert r.c.execute(r.c.command("NextPhase", 0))
    record(r, "FURY twice, dispel one, enemy must attack", {"forced_defence": in_defence})

    board(r)
    cast(r, 0, "TRAD", [2, 2])
    record(r, "TRAD names same sacrifice and victim")

    board(r, "STRT")
    cast(r, 0, "DELS", [3])
    cast(r, 0, "WEAK", [3])
    record(r, "DELS then WEAK reaches zero swapped toughness")

    board(r, "STRT")
    cast(r, 0, "REDR", [2])
    cast(r, 0, "MNTH", [])
    r.c.hero(0, health=20, mana=50)
    cast(r, 0, "WNFL", [5])
    record(r, "base and X payments under thorns and redirection")

    board(r)
    cast(r, 1, "ETCH", [])
    cast(r, 0, "WETX", [])
    r.c.hero(0, health=20, mana=50)
    r.c.hero(1, health=20, mana=50)
    r.c.set_phase(2, 0)
    assert r.c.execute(r.c.command("NextPhase", 0))
    record(r, "earlier ETCH expires before later WETX tick")

    if edition == "el2":
        for spell in ("ANHL", "FRNT"):
            board(r)
            cast(r, 0, "LFGR", [2])
            cast(r, 0, spell, [])
            record(r, spell + " preserves Lifeguard protected creature")

    if edition == "el1":
        board(r)
        for _ in range(2): cast(r, 0, "TRLB", [])
        remove(r, 0, "TRLB")
        record(r, "TRLB twice, dispel one")

Path("/mnt/c/projects/Demiurges/build/audit-full/native-model/original-interactions.json").write_text(json.dumps({"cases": rows}, indent=2) + "\n")
