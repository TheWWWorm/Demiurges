"""Read-only EL1 original probe for BLUE-006's order-sensitive healing.

Run from the repository with python -B audit/resolution/evidence/water_link_order.py.
Requires the inspection native harness and its existing Unicorn dependencies;
ETHERLORDS_INSPECTION can override the research-tree path. This executes the
original EL1 code in the inspection emulator; no original files are changed.
"""
import json
import os
import sys
from pathlib import Path

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[3]
SRC = Path(os.environ.get(
    "ETHERLORDS_INSPECTION",
    r"\\wsl.localhost\Ubuntu\mnt\wsl\PHYSICALDRIVE0p2\home\llm2x\Documents\etherlords\inspection",
))
sys.path[:0] = [str(ROOT / "build/audit-research-20261202/el2_audit_libs"), str(SRC)]
from verify_native_spec_casts import SpecCasts, FIELDS

cases = [
    ("SHSK", False, ["SHSK", "WTLK"], 22),
    ("SHSK", False, ["WTLK", "SHSK"], 26),
    ("STAT", True, ["STAT", "WTLK"], 24),
    ("STAT", True, ["WTLK", "STAT"], 25),
]
results = []
for modifier, mastery, order, expected in cases:
    r = SpecCasts("el1")
    r.spec_code = "UWLS"
    r.board("plain")
    c = r.c
    if not mastery:
        c.w.put(c.heroes[0] + FIELDS["el1"]["spec"], 0)
    initial = r.snapshot()["health"][0]
    accepted = []
    for code in order + ["RIFT"]:
        c.add_card(0, code)
        c.w.put(c.state + c.spec["lcg"], 212)
        ok = bool(r.cast(0, code, [2]))
        accepted.append({"card": code, "accepted": ok})
        assert ok, (modifier, mastery, order, code)
    health = r.snapshot()["health"][0]
    results.append({
        "edition": "el1", "modifier": modifier, "UWLS": mastery,
        "cast_order": order + ["RIFT"], "initial_health": initial,
        "final_health": health, "expected_health": expected,
        "commands": accepted,
    })
    assert health == expected, results[-1]

output = {
    "finding": "BLUE-006", "original_version": "EL1 inspection executable",
    "meaning": "Own modifier removal can occur before or after Water Link's leave listener; healing is registration-order dependent in original EL1.",
    "cases": results,
}
destination = Path(__file__).with_name("water-link-order.json")
destination.write_text(json.dumps(output, indent=2) + "\n", encoding="utf-8")
print(json.dumps(output, indent=2))
