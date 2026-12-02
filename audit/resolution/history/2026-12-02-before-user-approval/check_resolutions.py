"""Check every audit disposition and render its current, separate fix index.

Historical source-audit evidence and fingerprints are not rewritten. Owner
reports record isolated work; validation.json records integration verification.
This checks the bookkeeping, not the truth of source or behavioral evidence.
"""
import argparse
from collections import Counter
import json
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[1]
AUDIT = ROOT / "audit"
REPORTS = AUDIT / "resolution"


def read(path):
    return json.loads(path.read_text(encoding="utf-8-sig"))


def records(value):
    return value if isinstance(value, list) else value.get("items", value.get("issues", []))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--final", action="store_true", help="Require completed integration, validation and source fingerprints.")
    args = parser.parse_args()
    plan = read(AUDIT / "fix-plan.json")
    semantic = {row["id"]: row for row in read(REPORTS / "semantics.json")}
    expected = [identifier for ids in plan["assignments"].values() for identifier in ids]
    errors = []
    if len(expected) != 78 or len(set(expected)) != 78:
        errors.append("The plan must assign all 78 distinct findings exactly once.")
    if set(expected) != set(semantic):
        errors.append("The semantic review does not cover the same 78 findings.")
    found = {}
    for owner, identifiers in plan["assignments"].items():
        path = REPORTS / (owner + ".json")
        if not path.exists():
            errors.append(f"Missing {owner} report.")
            continue
        rows = records(read(path))
        if {row["id"] for row in rows} != set(identifiers):
            errors.append(f"{owner} report differs from its assigned IDs.")
        for row in rows:
            identifier, status = row["id"], row.get("status")
            if identifier in found:
                errors.append(f"Duplicate disposition: {identifier}.")
            if status not in {"fixed", "partial", "deferred", "withdrawn"}:
                errors.append(f"Invalid disposition for {identifier}: {status}.")
            source = semantic.get(identifier, {})
            mixed = any(part.get("recommendation") == "defer" for part in source.get("components", []))
            wanted = "deferred" if source.get("recommendation") == "defer" else "partial" if mixed else "fixed"
            if status != wanted:
                errors.append(f"{identifier}: {status} differs from semantic decision {wanted}.")
            if not row.get("tests"):
                errors.append(f"{identifier} lacks behavioral checks or preserved controls.")
            if status == "partial" and (not row.get("fixed_components") or not row.get("deferred_components")):
                errors.append(f"{identifier} must separate fixed and deferred components.")
            found[identifier] = (owner, row)
    if set(expected) != set(found):
        errors.append("Missing or extra finding dispositions.")
    validation_path = REPORTS / "validation.json"
    validation = read(validation_path) if validation_path.exists() else {}
    if args.final:
        if plan.get("stage") != "complete" or validation.get("status") != "passed":
            errors.append("Integration and validation are not complete.")
        if not validation.get("checks") or not validation.get("source_files"):
            errors.append("Missing integration checks or final source fingerprints.")
        if any(check.get("status") != "passed" for check in validation.get("checks", [])):
            errors.append("An integration check is not marked passed.")
        import hashlib
        for path, digest in validation.get("source_files", {}).items():
            file = ROOT / path
            if not file.is_file() or hashlib.sha256(file.read_bytes()).hexdigest() != digest:
                errors.append(f"Final file fingerprint differs: {path}.")
    counts = dict(Counter(row["status"] for _, row in found.values()))
    report = {"expected": len(expected), "recorded": len(found), "statuses": counts,
              "integration": validation.get("status", "pending"), "errors": errors}
    (REPORTS / "coverage-validation.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    titles = {}
    for line in (AUDIT / "FINDINGS.md").read_text(encoding="utf-8-sig").splitlines():
        match = re.match(r"\| \[([^\]]+)\]\(([^)]+)\) \| (.*) \|$", line)
        if match:
            titles[match[1]] = (match[2], match[3])
    state = "Completed and verified in the main workspace." if validation.get("status") == "passed" else "Integration and final verification are in progress. Owner reports describe their isolated checks."
    lines = ["# Duel audit resolutions", "", state, "",
             f"**{len(found)}/78 findings recorded:** {counts.get('fixed', 0)} fixed, {counts.get('partial', 0)} partly fixed, {counts.get('deferred', 0)} deferred.", "",
             "[Decisions left to the user](DECISIONS.md) explain the conflicts with original bugs or descriptions. "
             "[Semantic review](semantics.json) covers all 78 findings. [Integration validation](validation.json) records the final checks and fingerprints when complete.", "",
             "The source audit reports and captured baseline outcomes remain historical evidence. "
             "Their old `current` behavior, line numbers and `open` descriptions do not describe the fixed implementation. "
             "Partial means the accepted components are fixed and the explicitly disputed components are unchanged.", "",
             "| Finding | Disposition | Behavior | Implementation record |", "| --- | --- | --- | --- |"]
    if validation.get("status") == "passed":
        totals = validation["totals"]
        lines[6:6] = [
            f"Final checks passed: **{totals['focused_assertions']:,} focused assertions**, "
            f"**{totals['native_coverage_comparisons']:,} native comparison lines** with zero reported differences, "
            f"**{totals['save_copy_continuations']:,} save/copy continuations**, and "
            f"**{totals['puzzle_references_solved']} solved puzzle references**. "
            "All five native libraries were rebuilt; runtime verification was on Windows. "
            "The validation record distinguishes chance/unexercised cases and the existing heuristic omission.", "",
            "An initial puzzle test unintentionally changed local completion/mastery marks. "
            "The harness now disables persistence; later runs leave the files unchanged. "
            "No verified pre-run backup was available, so prior values were not guessed or erased. "
            "[Incident and preserved-file details](evidence/puzzle-progress-side-effect.json).", ""]
    for identifier in expected:
        if identifier not in found:
            continue
        owner, row = found[identifier]
        link, title = titles.get(identifier, ("FINDINGS.md", identifier))
        lines.append(f"| [{identifier}](../{link}) | {row['status']} | {title} | [{owner}]({owner}.json) |")
    (REPORTS / "SUMMARY.md").write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(json.dumps(report, indent=2))
    return bool(errors)


if __name__ == "__main__":
    raise SystemExit(main())
