"""Reconcile mounted spell rules and original registries without claiming review coverage."""

import argparse
from collections import Counter
import json
from pathlib import Path

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("--inspection", required=True, type=Path)
parser.add_argument("--mounted", required=True, type=Path)
parser.add_argument("--output", type=Path, default=Path("audit/inventory.json"))
args = parser.parse_args()


def registry(path):
    return {entry[0]: dict(entry[1]) for entry in json.loads(path.read_text(encoding="utf-8"))}


def truth(value):
    return str(value).lower() in ("true", "1")


fields = ("Color", "Class", "IsArtifact", "Support", "Use", "UseIn", "Cost", "OriginalCost", "Rarity", "Ability")
mounted = {(r["edition"], r["code"]): r for r in json.loads(args.mounted.read_text(encoding="utf-8"))["cards"]}
records = []
for edition, folder in (("el1", "etherlords1"), ("el2", "etherlords2")):
    spells = registry(args.inspection / "results" / folder / "regs__CombatSpells.json")
    creatures = registry(args.inspection / "results" / folder / "regs__CombatCreatures.json")
    codes = sorted(set(spells) | {code for ed, code in mounted if ed == edition})
    for code in codes:
        current = mounted.get((edition, code), {})
        original = spells.get(code, {})
        row = current.get("spell", original)
        artifact = truth(original.get("IsArtifact", False)) or truth(row.get("IsArtifact", False))
        color = str(row.get("Color", original.get("Color", "")))
        owner = color.lower() if color in ("Red", "Green", "Black", "Blue") and not artifact else "white-artifacts"
        records.append(dict(edition=edition, code=code, owner=owner, color=color, artifact=artifact,
                            spell_class=row.get("Class", ""),
                            reference_present=code in spells, current_present=bool(current),
                            original_spell={k: original[k] for k in fields if k in original},
                            original_creature={k: creatures[code][k] for k in ("Power", "Toughness", "Race", "Flags") if k in creatures.get(code, {})},
                            current=current))

counts = Counter(r["owner"] for r in records)
output = dict(scope="All CombatSpells registry records in either original or mounted edition; includes creatures, artifacts, and support/internal rows.",
              review_status_location="coverage/*.json; this inventory contains no mutable review status",
              reference_versions={"el1": "inspection baseline", "el2": "1.01 registry, with 1.03 implementation and executable verification required"},
              current_count=len(mounted), total=len(records), counts_by_owner=dict(counts), cards=records)
args.output.write_text(json.dumps(output, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
print(json.dumps(dict(total=len(records), current=len(mounted), by_owner=dict(counts))))
