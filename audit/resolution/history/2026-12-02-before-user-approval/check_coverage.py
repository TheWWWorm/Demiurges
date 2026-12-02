"""Validate the per-card audit ledgers and render their actual review coverage.

An imported card, passing baseline replay, or unresolved source question is not a
completed review. This tool checks bookkeeping; it cannot establish that the
recorded source analysis is correct.
"""

import argparse
from collections import Counter, defaultdict
import json
from pathlib import Path
import re
import sys


FINDING_FILES = [
    "README.md", "shared-findings.md", "red-findings.md", "red-lifecycle-notes.md",
    "blue-findings.md", "green-findings.md", "black-findings.md",
    "white-artifacts-findings.md", "native-model-findings.md",
]


def canonical_finding(value):
    return re.sub(r"^DUEL[ -]?(\d{3}).*$", r"DUEL-\1", str(value))


def finding_index(audit, errors):
    findings = {}
    pattern = re.compile(r"^## ((?:DUEL[ -]\d{3}|(?:RED|BLUE|GREEN|BLACK|WHITE|LIFECYCLE|NM)-[A-Z0-9-]+))\b(.*)$")
    for filename in FINDING_FILES:
        path = audit / filename
        if not path.exists():
            errors.append(f"Missing findings document {filename}")
            continue
        for line in path.read_text(encoding="utf-8-sig").splitlines():
            match = pattern.match(line)
            if not match:
                continue
            identifier = canonical_finding(match[1])
            if identifier in findings:
                errors.append(f"Duplicate finding definition {identifier}")
            heading = line[3:]
            anchor = "".join(c for c in heading.lower() if c.isalnum() or c in "_- ").replace(" ", "-")
            findings[identifier] = (filename, anchor, match[2].strip(" —-"))
    lines = ["# Duel source-audit findings", "",
             f"**{len(findings)} distinct baseline findings.** Shared corroborations and affected-card counts are not additional findings.", "",
             "Current fix and deferral status is recorded separately in [the resolution index](resolution/SUMMARY.md). "
             "The linked reports preserve the original audit evidence; an original-game discrepancy is not automatically an implementation defect.", "",
             "Generated from the finding definitions by `python -B audit/check_coverage.py`. "
             "Each linked report gives scope, expected/current behavior, source evidence and reproduction details.", "",
             "| ID | Incorrect behavior |", "| --- | --- |"]
    for identifier, (filename, anchor, title) in findings.items():
        lines.append(f"| [{identifier}]({filename}#{anchor}) | {title.replace('|', '/')} |")
    (audit / "FINDINGS.md").write_text("\n".join(lines) + "\n", encoding="utf-8")
    return findings


def validate_extra_ledgers(audit, cards, findings, errors):
    summaries = {}
    complete = True

    def check_rows(label, rows, key, required, expected=None):
        nonlocal complete
        seen = set()
        counts = Counter()
        for row in rows:
            identity = tuple(row.get(part) for part in key)
            if identity in seen:
                errors.append(f"{label}: duplicate {identity}")
            seen.add(identity)
            status = row.get("status", "pending")
            counts[status] += 1
            if status not in {"checked", "issue", "intentional_difference", "unresolved", "pending"}:
                errors.append(f"{label}: invalid status {status!r} for {identity}")
            if status in {"unresolved", "pending"}:
                complete = False
            else:
                for field in required:
                    if not row.get(field):
                        errors.append(f"{label}: completed {identity} lacks {field}")
            identifiers = row.get("issues", row.get("findings", []))
            if status == "issue" and not identifiers:
                errors.append(f"{label}: issue {identity} has no finding")
            for identifier in identifiers:
                if canonical_finding(identifier) not in findings:
                    errors.append(f"{label}: unknown finding {identifier!r} for {identity}")
        if expected is not None and seen != expected:
            errors.append(f"{label}: key set differs (missing={len(expected-seen)}, extra={len(seen-expected)})")
        summaries[label] = dict(total=len(rows), statuses=dict(counts))

    shared_path = audit / "coverage/shared-systems.json"
    if shared_path.exists():
        shared = json.loads(shared_path.read_text(encoding="utf-8-sig"))
        check_rows("shared-systems", shared, ("system",), ("checks", "original_refs", "implementation_refs"))
        if len(shared) != 18:
            errors.append("shared-systems: expected the 18 enumerated function groups")
    else:
        errors.append("Missing shared-systems ledger")
        complete = False
    native_path = audit / "coverage/native-model.json"
    if native_path.exists():
        native = json.loads(native_path.read_text(encoding="utf-8-sig"))
        for group, key, required in [
            ("systems", ("system",), ("checks", "current_refs")),
            ("families", ("family",), ("checks", "current_refs")),
            ("cards", ("edition", "code"), ("original_refs", "current_refs")),
        ]:
            check_rows("native-" + group, native.get(group, []), key, required, set(cards) if group == "cards" else None)
        expected_families = sum(native.get("totals", {}).get("enum_counts", {}).values())
        if not expected_families or len(native.get("families", [])) != expected_families:
            errors.append("native-families: enum count does not match reviewed family count")
        families = {row["family"] for row in native.get("families", [])}
        for row in native.get("cards", []):
            if set(row.get("families", [])) - families:
                errors.append(f"native-cards: unknown family for {row['edition']}:{row['code']}")
    else:
        errors.append("Missing native-model ledger")
        complete = False
    return summaries, complete


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--audit", type=Path, default=Path(__file__).resolve().parent)
    parser.add_argument("--require-complete", action="store_true")
    args = parser.parse_args()
    audit = args.audit
    inventory = json.loads((audit / "inventory.json").read_text(encoding="utf-8-sig"))
    cards = {(row["edition"], row["code"]): row for row in inventory["cards"]}
    errors = []
    findings = finding_index(audit, errors)
    if len(cards) != inventory["total"]:
        errors.append("Inventory total does not match unique edition/code keys.")
    owners = sorted(inventory["counts_by_owner"])
    reviews = {}
    statuses = {"checked", "issue", "intentional_difference", "unresolved"}
    complete_statuses = statuses - {"unresolved"}
    for owner in owners:
        path = audit / "coverage" / (owner + ".json")
        if not path.exists():
            continue
        content = json.loads(path.read_text(encoding="utf-8-sig"))
        rows = content if isinstance(content, list) else content.get("cards", [])
        for row in rows:
            key = (row.get("edition"), row.get("code"))
            label = ":".join(str(part) for part in key)
            if key not in cards:
                errors.append(f"{owner}: unknown card {label}")
                continue
            if cards[key]["owner"] != owner:
                errors.append(f"{owner}: {label} belongs to {cards[key]['owner']}")
            if key in reviews:
                errors.append(f"{owner}: duplicate review {label}")
            status = row.get("status")
            if status not in statuses:
                errors.append(f"{owner}: invalid status {status!r} for {label}")
            if status in complete_statuses:
                for field in ("original_refs", "implementation_refs", "checks"):
                    if not isinstance(row.get(field), list) or not row[field]:
                        errors.append(f"{owner}: completed {label} lacks {field}")
                if status == "issue" and not row.get("issues"):
                    errors.append(f"{owner}: issue {label} has no finding identifier")
                if status == "intentional_difference" and not row.get("notes"):
                    errors.append(f"{owner}: intentional difference {label} has no explanation")
            reviews[key] = row
            for identifier in row.get("issues", []):
                if canonical_finding(identifier) not in findings:
                    errors.append(f"{owner}: unknown finding {identifier!r} for {label}")

    extra_summaries, extra_complete = validate_extra_ledgers(audit, cards, findings, errors)

    counts = defaultdict(Counter)
    for key, card in cards.items():
        counts[card["owner"]][reviews.get(key, {}).get("status", "pending")] += 1
    total = sum(counts.values(), Counter())
    completed = sum(total[status] for status in complete_statuses)
    lines = [
        "# Full spell audit coverage", "",
        f"**{completed} of {len(cards)} registry records have completed source-review entries.** "
        f"{total['unresolved']} have unresolved review work and {total['pending']} have no entry yet.", "",
        "The scope includes both editions, creature cards and abilities, artifacts, and internal/support rows. "
        "EL2 comparisons must account for the final 1.03 executable. The original 1.01 replay corpus alone does not establish 1.03 parity.", "",
        "`checked` records a source comparison with no issue found in the documented checks. "
        "It does not prove that every possible interaction is correct. `issue` links a confirmed discrepancy; "
        "`intentional_difference` records a documented departure. `unresolved` and `pending` remain unfinished.", "",
        "Generated with `python -B audit/check_coverage.py`. Use `--require-complete` to fail on unfinished card, shared-system or native-model entries. "
        "The checker validates records, not the substance of the research. "
        "Shared-system and native-model ledgers are tracked separately and are also required before the audit is complete.", "",
        "| Assignment | Total | Checked | Issue | Intentional difference | Unresolved | Pending |",
        "| --- | ---: | ---: | ---: | ---: | ---: | ---: |",
    ]
    for owner in owners:
        c = counts[owner]
        label = f"[{owner}](coverage/{owner}.json)" if (audit / "coverage" / (owner + ".json")).exists() else owner
        lines.append(f"| {label} | {sum(c.values())} | {c['checked']} | {c['issue']} | {c['intentional_difference']} | {c['unresolved']} | {c['pending']} |")
    lines.extend(["", "## Shared systems and simulation", ""])
    for name in ("shared-systems", "native-model"):
        path = audit / "coverage" / (name + ".json")
        if path.exists():
            lines.append(f"- [{name}](coverage/{name}.json): review the recorded checks and outstanding work.")
        else:
            lines.append(f"- {name}: ledger not yet written.")
    lines.extend(["", "| Review group | Total | Checked | Issue | Intentional difference | Unresolved | Pending |",
                  "| --- | ---: | ---: | ---: | ---: | ---: | ---: |"])
    for name, summary in extra_summaries.items():
        c = Counter(summary["statuses"])
        lines.append(f"| {name} | {summary['total']} | {c['checked']} | {c['issue']} | {c['intentional_difference']} | {c['unresolved']} | {c['pending']} |")
    lines.extend(["", f"[All {len(findings)} confirmed findings](FINDINGS.md). Card counts above are affected records, not unique defects."])
    if errors:
        lines.extend(["", "## Bookkeeping errors", ""])
        lines.extend("- " + error for error in errors)
    for owner in owners:
        lines.extend(["", "## " + owner, "", "| Edition | Code | Class | Status | Findings |", "| --- | --- | --- | --- | --- |"])
        for key, card in sorted(cards.items()):
            if card["owner"] != owner:
                continue
            row = reviews.get(key, {})
            issues = ", ".join(str(issue) for issue in row.get("issues", []))
            lines.append(f"| {key[0]} | {key[1]} | {card['spell_class']} | {row.get('status', 'pending')} | {issues.replace('|', '/')} |")
    (audit / "COVERAGE.md").write_text("\n".join(lines) + "\n", encoding="utf-8")
    result = dict(total=len(cards), completed=completed, statuses=dict(total), shared_and_native=extra_summaries,
                  findings=len(findings), errors=errors)
    print(json.dumps(result, indent=2))
    return 1 if errors else 2 if args.require_complete and (completed != len(cards) or not extra_complete) else 0


if __name__ == "__main__":
    sys.exit(main())
