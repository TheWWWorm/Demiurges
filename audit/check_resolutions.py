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
    parser.add_argument("--check-only", action="store_true", help="Check bookkeeping without writing coverage-validation.json or SUMMARY.md.")
    args = parser.parse_args()
    plan = read(AUDIT / "fix-plan.json")
    semantic = {row["id"]: row for row in read(REPORTS / "semantics.json")}
    expected = [identifier for ids in plan["assignments"].values() for identifier in ids]
    errors = []
    approval_path = AUDIT / plan["approval"] if plan.get("approval") else None
    approval = read(approval_path) if approval_path and approval_path.exists() else {}
    approval_id = plan.get("approval_id")
    decisions = {row["id"]: row for row in approval.get("decisions", [])}
    if approval_id:
        if approval.get("approval_id") != approval_id or approval.get("status") != "approved":
            errors.append("The plan lacks its matching, approved decision record.")
        if len(decisions) != 18 or len(approval.get("decisions", [])) != 18:
            errors.append("The approval must record all 18 distinct rule decisions.")
        for identifier, decision in decisions.items():
            if not decision.get("selected_rule") or decision.get("action") not in {"change", "retain", "retain_components"}:
                errors.append(f"{identifier} lacks an explicit approved rule/action.")
            if decision.get("disposition") not in {"fixed", "retained"}:
                errors.append(f"{identifier} has an invalid approved disposition.")
            wanted = "retained" if decision.get("action") == "retain" else "fixed"
            if decision.get("disposition") != wanted:
                errors.append(f"{identifier} disposition does not match the approved action.")
    if len(expected) != 78 or len(set(expected)) != 78:
        errors.append("The plan must assign all 78 distinct findings exactly once.")
    if set(expected) != set(semantic):
        errors.append("The semantic review does not cover the same 78 findings.")
    found = {}
    followups = {}
    for owner, identifiers in plan["assignments"].items():
        path = REPORTS / (owner + ".json")
        if not path.exists():
            errors.append(f"Missing {owner} report.")
            continue
        owner_report = read(path)
        rows = records(owner_report)
        if isinstance(owner_report, dict):
            for row in owner_report.get("followups", []):
                identifier = row["id"]
                if identifier in followups or identifier in expected:
                    errors.append(f"Duplicate or original-ID follow-up: {identifier}.")
                followups[identifier] = (owner, row)
        if {row["id"] for row in rows} != set(identifiers):
            errors.append(f"{owner} report differs from its assigned IDs.")
        for row in rows:
            identifier, status = row["id"], row.get("status")
            if identifier in found:
                errors.append(f"Duplicate disposition: {identifier}.")
            if status not in {"fixed", "retained", "partial", "deferred", "withdrawn"}:
                errors.append(f"Invalid disposition for {identifier}: {status}.")
            source = semantic.get(identifier, {})
            mixed = any(part.get("recommendation") == "defer" for part in source.get("components", []))
            wanted = "deferred" if source.get("recommendation") == "defer" else "partial" if mixed else "fixed"
            resolution = source.get("resolution", {})
            decision = decisions.get(identifier)
            if decision:
                if decision.get("scope") != "original_finding":
                    errors.append(f"{identifier} is incorrectly scoped as an additional follow-up.")
                if resolution.get("approval_id") != approval_id or resolution.get("decision_id") != identifier:
                    errors.append(f"{identifier} lacks matching semantic approval metadata.")
                wanted = decision["disposition"]
                if resolution.get("disposition") != wanted:
                    errors.append(f"{identifier} semantic resolution differs from its approved rule.")
                current = row.get("resolution_approval", {})
                if current.get("approval_id") != approval_id:
                    errors.append(f"{identifier} owner record lacks matching resolution approval.")
                if decision.get("evidence_status") != "recorded":
                    errors.append(f"{identifier} awaits fresh owner evidence.")
                for evidence in decision.get("evidence_required", []):
                    if not (ROOT / evidence).is_file():
                        errors.append(f"{identifier} is missing approval evidence: {evidence}.")
            elif status == "retained":
                errors.append(f"{identifier}: retained requires explicit user approval.")
            if status != wanted:
                errors.append(f"{identifier}: {status} differs from semantic decision {wanted}.")
            if not row.get("tests"):
                errors.append(f"{identifier} lacks behavioral checks or preserved controls.")
            if status == "partial" and (not row.get("fixed_components") or not row.get("deferred_components")):
                errors.append(f"{identifier} must separate fixed and deferred components.")
            found[identifier] = (owner, row)
    if set(expected) != set(found):
        errors.append("Missing or extra finding dispositions.")
    expected_followups = {identifier for identifier, decision in decisions.items() if decision.get("scope") == "additional_followup"}
    if approval_id and set(followups) != expected_followups:
        errors.append("Additional follow-up records differ from the approved follow-ups.")
    for identifier, (owner, row) in followups.items():
        if identifier not in decisions:
            continue
        decision = decisions[identifier]
        if row.get("status") != decision.get("disposition") or row.get("resolution_approval", {}).get("approval_id") != approval_id:
            errors.append(f"{identifier} follow-up does not implement its approved disposition.")
        if not row.get("tests"):
            errors.append(f"{identifier} follow-up lacks behavioral checks.")
        if decision.get("evidence_status") != "recorded":
            errors.append(f"{identifier} follow-up awaits its complete owner evidence set.")
        for evidence in decision.get("evidence_required", []):
            if not (ROOT / evidence).is_file():
                errors.append(f"{identifier} is missing approval evidence: {evidence}.")
    validation_path = REPORTS / "validation.json"
    validation = read(validation_path) if validation_path.exists() else {}
    current_validation = not approval_id or validation.get("approval_id") == approval_id
    integrated = plan.get("stage") == "complete" and validation.get("status") == "passed" and current_validation
    if args.final:
        if not integrated:
            errors.append("Integration and validation are not complete.")
        if not current_validation:
            errors.append("Validation belongs to the pre-approval rules; fresh validation must name the current approval_id.")
        if approval_id:
            totals = validation.get("audit_findings", {})
            for key, value in approval.get("expected_counts", {}).items():
                key = "total" if key == "original_findings" else key
                if totals.get(key, 0) != value:
                    errors.append(f"Fresh validation audit count {key} does not match the approved disposition totals.")
        if not validation.get("checks") or not validation.get("source_files"):
            errors.append("Missing integration checks or final source fingerprints.")
        if any(check.get("status") != "passed" for check in validation.get("checks", [])):
            errors.append("An integration check is not marked passed.")
        import hashlib
        for path, digest in validation.get("source_files", {}).items():
            file = ROOT / path
            data = file.read_bytes() if file.is_file() else None
            exact = data is not None and hashlib.sha256(data).hexdigest() == digest
            # Preserve the captured Windows hashes while also accepting the
            # explicitly recorded LF form of text files in a Git checkout.
            normalized_digest = validation.get("source_files_lf", {}).get(path)
            normalized = (data is not None and normalized_digest is not None
                          and hashlib.sha256(data.replace(b"\r\n", b"\n")).hexdigest() == normalized_digest)
            if not exact and not normalized:
                errors.append(f"Final file fingerprint differs: {path}.")
    counts = dict(Counter(row["status"] for _, row in found.values()))
    followup_counts = dict(Counter(row["status"] for _, row in followups.values()))
    if approval_id:
        targets = approval.get("expected_counts", {})
        for status in ("fixed", "retained", "partial", "deferred"):
            if counts.get(status, 0) != targets.get(status, 0):
                errors.append(f"Original-finding count {status}={counts.get(status, 0)} differs from approved target {targets.get(status, 0)}.")
        if followup_counts.get("fixed", 0) != targets.get("additional_fixed_followups", 0):
            errors.append("The approved additional fixed-follow-up count has not been reached.")
    integrated = integrated and not errors
    report = {"expected": len(expected), "recorded": len(found), "statuses": counts,
              "additional_followups": followup_counts, "approval_id": approval_id,
              "integration": "passed" if integrated else "pending_for_approved_rules" if approval_id else "pending", "errors": errors}
    if args.check_only:
        print(json.dumps(report, indent=2))
        return bool(errors)
    (REPORTS / "coverage-validation.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    titles = {}
    for line in (AUDIT / "FINDINGS.md").read_text(encoding="utf-8-sig").splitlines():
        match = re.match(r"\| \[([^\]]+)\]\(([^)]+)\) \| (.*) \|$", line)
        if match:
            titles[match[1]] = (match[2], match[3])
    state = "Completed and verified in the main workspace." if integrated else "The rules are approved. Integration and fresh final verification are in progress; owner evidence is not combined validation." if approval_id else "Integration and final verification are in progress. Owner reports describe their isolated checks."
    lines = ["# Duel audit resolutions", "", state, "",
             f"**{len(found)}/78 original findings recorded:** {counts.get('fixed', 0)} fixed, {counts.get('retained', 0)} approved retained, {counts.get('partial', 0)} partly fixed, {counts.get('deferred', 0)} deferred. "
             f"**Additional follow-ups:** {followup_counts.get('fixed', 0)} fixed, {followup_counts.get('deferred', 0)} deferred.", "",
             "[Approved rule decisions](DECISIONS.md) and the [approval ledger](approval.json) record the selected behavior. "
             "[Semantic review](semantics.json) covers all 78 findings. [Integration validation](validation.json) records the final checks and fingerprints when complete.", "",
             "The source audit reports and captured baseline outcomes remain historical evidence. "
             "Their old `current` behavior, line numbers and `open` descriptions do not describe the fixed implementation. "
             "Approved retained means the user explicitly adopted the existing behavior; it is resolved, not an outstanding defect. "
             "The original semantic judgments remain in semantics.json alongside the later resolution metadata.", "",
             "| Finding | Disposition | Original audit finding | Implementation record |", "| --- | --- | --- | --- |"]
    if integrated:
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
    if approval_id:
        lines += ["", "## Current approved decisions", "",
                  "| Decision | Disposition | Selected rule |", "| --- | --- | --- |"]
        for identifier, decision in decisions.items():
            entry = found.get(identifier, followups.get(identifier))
            status = entry[1].get("status", "pending") if entry else "pending"
            lines.append(f"| {identifier} | {status} | {decision['selected_rule']} |")
        lines += ["", "[Pre-approval validation](history/2026-12-02-before-user-approval/validation.json) and "
                  "[prior audit state](history/2026-12-02-before-user-approval/archive-manifest.json) remain archived. "
                  "Their test totals do not validate the later approved changes."]
    (REPORTS / "SUMMARY.md").write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(json.dumps(report, indent=2))
    return bool(errors)


if __name__ == "__main__":
    raise SystemExit(main())
