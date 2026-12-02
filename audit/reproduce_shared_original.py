"""Probe shared hero-damage interactions on the original inspection binaries.

EL2 here is the historical 1.01 binary. Final 1.03 is checked separately in the
source references in shared-findings.md; in particular its ETCH multiplier is 2.
Only --output is written, and no original assets or instructions are included.
"""

import argparse
import json
from pathlib import Path
import sys

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("--inspection", required=True, type=Path)
parser.add_argument("--dependencies", type=Path)
parser.add_argument("--output", type=Path)
args = parser.parse_args()
sys.dont_write_bytecode = True
sys.path.insert(0, str(args.inspection.resolve()))
if args.dependencies:
    sys.path.insert(0, str(args.dependencies.resolve()))

from native_combat_world import code_int
from verify_native_spec_casts import SpecCasts, FIELDS

rows = []
for edition in ("el1", "el2"):
    probe = SpecCasts(edition)
    for mastery, enchantments in (("ATMF", ("REDR", "ETCH", "FDBK")),
                                  ("WRBD", ("none", "ENBR", "LFGR", "PALN"))):
        for enchantment in enchantments:
            if edition == "el2" and enchantment == "FDBK":
                continue  # Not an ordinary hand spell in the target edition.
            if enchantment != "none" and enchantment not in probe.spells:
                continue
            probe.spec_code = "NONE"
            probe.board("plain")
            c, fields = probe.c, FIELDS[edition]
            if enchantment != "none":
                c.add_card(0, enchantment)
                targets = [2] if enchantment == "REDR" else [3] if enchantment == "PALN" else [1] if mastery == "WRBD" else []
                assert probe.cast(0, enchantment, targets)
            c.w.put(c.heroes[0] + fields["spec"], code_int(mastery))
            c.w.put(c.heroes[0] + fields["level"], 20)
            c.w.put(c.heroes[0] + fields["luck"], 3)
            for side in (0, 1):
                c.hero(side, health=20, mana=50)
            rng = c.state + (0x4c if edition == "el1" else 0x50)
            c.w.put(rng, 212)
            c.set_phase(2, 1)
            c.add_card(1, "ZAPP")
            assert probe.cast(1, "ZAPP", [0])
            result = probe.snapshot()
            tick_id, side = (2, 0) if mastery == "ATMF" else (3, 1)
            row = dict(finding="DUEL-011" if mastery == "ATMF" else "DUEL-012",
                       edition=edition, reference_version="EL1 inspection" if edition == "el1" else "EL2 1.01",
                       mastery=mastery, enchantment=enchantment, health=result["health"],
                       tick=next((x for x in result["army"][side] if x["id"] == tick_id), None),
                       enchantments=[(holder, code) for holder, code, _ in probe.enchantments()],
                       rng=c.w.get(rng))
            rows.append(row)
            print(json.dumps(row), flush=True)

if args.output:
    args.output.write_text(json.dumps(dict(scope=__doc__, observations=rows), indent=2) + "\n", encoding="utf-8")
