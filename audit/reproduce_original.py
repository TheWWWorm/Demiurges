"""Run bounded original-engine checks using the supplied inspection harnesses.

Requires pefile and unicorn. No extracted data or original instructions are
included here. Run with python -B; only --output is written by this script.
EL2 probes use the historical inspection executable, version 1.01. In particular
DUEL-008's survival result is historical and is reversed by final 1.03 source.
"""

import argparse
import hashlib
import json
from pathlib import Path
import sys

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("--inspection", required=True, type=Path)
parser.add_argument("--dependencies", type=Path, help="Optional existing pefile/unicorn site-packages")
parser.add_argument("--output", type=Path)
parser.add_argument("--lifeguard-only", action="store_true", help="Run only the four DUEL-010 cases")
args = parser.parse_args()
sys.dont_write_bytecode = True
sys.path.insert(0, str(args.inspection.resolve()))
if args.dependencies:
    sys.path.insert(0, str(args.dependencies.resolve()))

from native_combat_world import code_int
from verify_native_spell_casts import Casts
from verify_native_spell_durations import Durations
from verify_native_spec_casts import SpecCasts, FIELDS
from verify_native_artifact_uses import Artifacts
from verify_native_creature_abilities import Abilities


class ArtifactSpecs(Artifacts, SpecCasts):
    pass


observations = []


def record(finding, edition, case, expected, actual):
    row = dict(finding=finding, edition=edition, case=case, expected=expected,
               actual=actual, matches=expected == actual,
               reference_version="EL1 inspection" if edition == "el1" else "EL2 1.01")
    if finding == "DUEL-008":
        row["historical_only"] = True
        row["final_103_expected"] = "Quick Fix removal directly kills; Lifeguard cannot save the creature."
    observations.append(row)
    print(json.dumps(row), flush=True)


def cast(probe, side, card, targets):
    probe.c.set_phase(2, side)
    probe.c.add_card(side, card)
    assert probe.cast(side, card, targets), (card, targets)


def hand(probe, side):
    c = probe.c
    return [c.w.code(row + 4) for row in probe.lst(c.heroes[side], c.spec["hand"])]


def quick_fix(edition):
    r = Casts(edition)
    r.board("graveyard")
    previous = {c["id"] for c in r.snapshot()["army"][0]}
    cast(r, 0, "QKFX", [0, 0])
    raised = next(c["id"] for c in r.snapshot()["army"][0] if c["id"] not in previous)
    cast(r, 0, "UNSM", [raised])
    record("DUEL-001", edition, "Quick Fix then Unsummon",
           {"hand": ["GBAT", "QKFX"]}, {"hand": hand(r, 0)})


def payment_target(edition):
    r = Casts(edition)
    for card in ("CANV", "CNBL", "CLON"):
        r.board("plain")
        cast(r, 0, "REDR", [2])
        cast(r, 0, "MNTH", [])
        r.c.hero(0, health=20, mana=50)
        cast(r, 0, card, [2])
        result = r.snapshot()
        health = [22, 18] if card == "CANV" else [22, 20] if card == "CNBL" else [20, 20]
        record("DUEL-002", edition, card + " target dies during payment",
               {"health": health, "own_creatures": int(card == "CLON")},
               {"health": result["health"], "own_creatures": len(result["army"][0])})


def deaths(edition):
    r = Durations(edition)
    if edition == "el1":
        for copies in (1, 2):
            r.board("plain")
            for card in ["MNBN"] * copies + ["ETCH"]:
                r.c.hero(0, mana=30)
                cast(r, 0, card, [])
            r.c.hero(0, health=3, mana=5)
            r.c.hero(1, health=7)
            assert r.end_turn()
            record("DUEL-003", edition, str(copies) + " Mana Burns",
                   {"enemy_health": 2, "finished": True},
                   {"enemy_health": r.snapshot()["health"][1],
                    "finished": r.c.w.get(r.c.state + r.c.spec["phase"]) == 4})
    for initial_health in (1, 2, 3):
        r.board("plain")
        for card in ("SPWB", "SFGS"):
            r.c.hero(0, mana=30)
            cast(r, 0, card, [])
        r.c.hero(0, health=initial_health, mana=0)
        r.c.hero(1, health=20)
        assert r.end_turn()
        record("DUEL-004", edition, "gas and web at " + str(initial_health) + " health",
               {"health": [initial_health, 18], "finished": initial_health == 1},
               {"health": r.snapshot()["health"],
                "finished": r.c.w.get(r.c.state + r.c.spec["phase"]) == 4})


def bless(edition):
    r = ArtifactSpecs(edition)
    r.spec_code = "GBLP"
    artifact = next(k for k, v in r.rows.items() if v["SpellType"] == "WNBL")
    r.prepare(artifact, "plain")
    assert r.use(0, 0, [3])
    assert r.c.execute(r.c.command("NextPhase", 0))
    target = next(c for c in r.snapshot()["army"][1] if c["id"] == 3)
    record("DUEL-005", edition, "Scroll of Blessing with successful GBLP roll",
           {"stats": [6, 6]}, {"stats": [target["power"], target["toughness"]]})


def ether_trade():
    r = SpecCasts("el1")
    for spec in ("MSEN", "ETEN"):
        r.spec_code = "NONE"
        r.board("plain")
        c, f = r.c, FIELDS["el1"]
        c.w.put(c.heroes[1] + f["spec"], code_int(spec))
        c.w.put(c.heroes[1] + f["level"], 20)
        c.w.put(c.heroes[1] + f["luck"], 3)
        cast(r, 1, "STRG", [3])
        e = next(e for holder, code, e in r.enchantments() if holder == 3 and code == "STRG")
        cast(r, 0, "ETTD", [2, c.w.sget(e + 4)])
        record("DUEL-006", "el1", "Ether Trade against " + spec,
               {"strength_remains": spec == "MSEN", "hand": ["STRG"] if spec == "ETEN" else []},
               {"strength_remains": any(holder == 3 and code == "STRG" for holder, code, _ in r.enchantments()), "hand": hand(r, 1)})


def regeneration(edition):
    r = Durations(edition)
    for removed in (1, 2):
        r.board("plain")
        for _ in range(2):
            cast(r, 0, "SLRP", [2])
        for _ in range(removed):
            e = next(e for holder, code, e in r.enchantments() if holder == 2 and code == "SLRP")
            cast(r, 0, "PRFY", [r.c.w.sget(e + 4)])
        cast(r, 0, "CLIG", [2])
        record("DUEL-007", edition, "remove " + str(removed) + " Self Repair copies",
               {"survives": removed == 1}, {"survives": any(c["id"] == 2 for c in r.snapshot()["army"][0])})


def quick_fix_guard():
    r = Casts("el2")
    r.board("graveyard")
    previous = {c["id"] for c in r.snapshot()["army"][0]}
    cast(r, 0, "QKFX", [0, 0])
    raised = next(c["id"] for c in r.snapshot()["army"][0] if c["id"] not in previous)
    cast(r, 0, "LFGR", [raised])
    e = next(e for holder, code, e in r.enchantments() if holder == raised and code == "QKFX")
    cast(r, 0, "PRFY", [r.c.w.sget(e + 4)])
    record("DUEL-008", "el2", "dispel Quick Fix protected by Lifeguard",
           {"survives": True, "enchantments": []},
           {"survives": any(c["id"] == raised for c in r.snapshot()["army"][0]),
            "enchantments": [code for holder, code, _ in r.enchantments() if holder == raised]})


def lifeguard_mecho():
    r = Abilities("el2")
    for card in ("BRMC", "MAHO", "MYHO", "GBAT"):
        _, creature = r.prepare(card, "plain")
        cast(r, 0, "LFGR", [4])
        if card == "GBAT":
            cast(r, 0, "SGHT", [creature])
            cast(r, 0, "LSST", [4])
        for command in (r.c.command("Attack", 0, creature), r.c.command("NextPhase", 0),
                        r.c.command("Block", 1, 4, creature), r.c.command("NextPhase", 1)):
            assert r.c.execute(command)
        creatures = {c["id"]: c for army in r.snapshot()["army"] for c in army}
        expected = {"bat_survives": True, "attacker_survives": False}
        actual = {"bat_survives": 4 in creatures, "attacker_survives": creature in creatures}
        if card == "GBAT":
            expected["stats"] = [6, 5]
            actual["stats"] = [creatures[4]["power"], creatures[4]["toughness"]] if 4 in creatures else []
        record("DUEL-010", "el2", "Lifeguard absorbs " + ("SGHT" if card == "GBAT" else card) + " hit", expected, actual)


if not args.lifeguard_only:
    for edition in ("el1", "el2"):
        quick_fix(edition)
        payment_target(edition)
        deaths(edition)
        bless(edition)
        regeneration(edition)
    ether_trade()
    quick_fix_guard()
lifeguard_mecho()

failures = sum(not row["matches"] for row in observations)
reference_hashes = {}
for edition, folder, executable in (("el1", "etherlords1", "Etherlords.exe"), ("el2", "etherlords2", "Etherlords2.exe")):
    reference_hashes[edition] = hashlib.sha256((args.inspection / "extracted" / folder / "app" / executable).read_bytes()).hexdigest()
result = dict(observations=observations, failures=failures, executable_sha256=reference_hashes,
              reference_versions={"el1": "EL1 inspection", "el2": "EL2 1.01"},
              final_103_note="Historical EL2 replay results require final-source verification; DUEL-008 differs in 1.03.")
if args.output:
    args.output.write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8")
print(f"AUDIT ORIGINAL: {len(observations)} cases, {failures} failures")
raise SystemExit(int(failures > 0))
