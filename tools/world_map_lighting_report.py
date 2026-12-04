"""Review world_map_lighting_capture.gd output without colour/exposure edits.

  python tools/world_map_lighting_report.py build/world-map-lighting/captures
  python tools/world_map_lighting_report.py FOLDER --only el2:maps/e2mission21 \
      --points pilot-red-hero --strict

Pillow is the only dependency. The default denominator is every point in the
catalog, even when the input contains only a pilot. Sheets contain captured
points (with missing comparison cells); the HTML and JSON also list wholly
uncaptured catalog points. --strict requires complete requested coverage and
valid image hashes, metadata, and consistent production sources. A reviewed,
hash-bound manifest may allow exact capture-harness-only versions.
It also requires verified, settled scenario startup. Earlier pre-first-step
captures remain useful evidence, but do not count as playable-world coverage.
Add --require-clean-pt to require fresh post-draw diagnostics and zero current
texture/geometry fallback on each requested PT image; historical totals do not fail it.
Add --require-current-reflections for corrected captures: every image must prove
the active native water mirror follows the saved main camera. Legacy captures
without mirror telemetry never satisfy that requirement.
It does not claim that anyone has visually approved the images.
"""
from __future__ import annotations

import argparse
from collections import Counter, defaultdict
from datetime import datetime, timezone
import hashlib
import html
import json
import math
import os
from pathlib import Path
import re
from urllib.parse import quote
import xml.etree.ElementTree as ET

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]
PHASES = ("day", "evening", "night")
MODES = ("raster", "pt")
CLOCK = {"day": 0.5, "evening": 0.75, "night": 0.0}
INTERLUDE_STATUS = "authored_interlude_checkpoint"
INTERLUDE_MAP = "el2:maps/e2mission50"
INTERLUDE_SCRIPT = "maps/e2mission50"
INTERLUDE_DIALOGUE = "MV_M50_S02_P04_MW_WHITELORD_51"
PREBATTLE_STATUS = "authored_prebattle_shop_checkpoint"
PREBATTLE_MAPS = {"el1:maps/mission171": ("Evil", 1), "el1:maps/mission172": ("Evil", 2),
                 "el1:maps/mission271": ("Good", 1), "el1:maps/mission272": ("Good", 2)}
CAPTURE_TOOL_URI = "res://../tools/world_map_lighting_capture.gd"
WIDTH, HEIGHT = 400, 250
BG = (20, 23, 29)
MUTED = (190, 199, 212)


def sha256(path):
    with Path(path).open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def read_json(path):
    return json.loads(Path(path).read_text(encoding="utf-8-sig"))


def write_json(path, value):
    def finite(item):
        if isinstance(item, float) and not math.isfinite(item):
            return None
        if isinstance(item, dict):
            return {key: finite(child) for key, child in item.items()}
        if isinstance(item, (list, tuple)):
            return [finite(child) for child in item]
        return item
    Path(path).write_text(json.dumps(finite(value), indent=2, ensure_ascii=False,
                                     allow_nan=False) + "\n", encoding="utf-8")


def font(size):
    for path in ("C:/Windows/Fonts/arial.ttf", "DejaVuSans.ttf"):
        try:
            return ImageFont.truetype(path, size)
        except OSError:
            pass
    return ImageFont.load_default()


def slug(value):
    return re.sub(r"[^a-zA-Z0-9._-]+", "-", str(value)).strip("-")


def href(path, base):
    return quote(Path(os.path.relpath(Path(path).resolve(), Path(base).resolve())).as_posix(), safe="/.")


def existing_path(value, *bases):
    path = Path(str(value))
    candidates = [path] if path.is_absolute() else [base / path for base in bases]
    return next((candidate.resolve() for candidate in candidates if candidate.is_file()), None)


def same(a, b):
    if isinstance(a, dict) and isinstance(b, dict):
        return a.keys() == b.keys() and all(same(a[key], b[key]) for key in a)
    if isinstance(a, list) and isinstance(b, list):
        return len(a) == len(b) and all(same(x, y) for x, y in zip(a, b))
    if isinstance(a, (int, float)) and isinstance(b, (int, float)):
        return math.isfinite(a) and math.isfinite(b) and abs(a - b) <= 1e-4
    return a == b


def camera_signature(state):
    fields = ("actual_target", "camera_position", "fov", "zoom", "yaw", "pitch", "viewport_size")
    if not isinstance(state, dict):
        return None
    return {key: state[key] for key in fields} if all(key in state for key in fields) else None


def normalized_path(value):
    return str(value).replace("\\", "/").lower()


def clamped_opening_qualification(map_key, catalog_map, metadata, captures, source_archive=None):
    """Prove an exact production bounds clamp, never waive other camera drift.

    Some native openings target an off-map castle. The capture harness applies
    production pan bounds when visiting a supplemental opening. Preserve the
    original request and prove the resulting six-view camera against the actual
    installed XML dimensions and the captured production source equations.
    """
    if (map_key != catalog_map.get("key") or metadata.get("edition") != catalog_map.get("edition")
            or normalized_path(metadata.get("id")) != normalized_path(catalog_map.get("id"))
            or map_key != metadata.get("edition", "") + ":" + normalized_path(metadata.get("id"))):
        return None
    opening = metadata.get("points", {}).get("runtime-opening", {})
    planned = opening.get("catalog_point", {})
    requested = planned.get("world_target")
    shots = [shot for shot in captures if shot.get("map_key") == map_key and shot.get("point_id") == "runtime-opening"]
    expected = {(mode, phase) for mode in MODES for phase in PHASES}
    if (planned.get("role") != "runtime_opening" or not isinstance(requested, list) or len(requested) != 3
            or any(not isinstance(value, (int, float)) or not math.isfinite(value) for value in requested)
            or metadata.get("startup", {}).get("status") != "ready" or len(shots) != 6
            or {(shot.get("mode"), shot.get("phase")) for shot in shots} != expected
            or any(shot.get("startup_status") != "ready" for shot in shots)):
        return None
    signatures = [camera_signature(shot.get("point_state")) for shot in shots]
    camera = signatures[0]
    if camera is None or any(not same(camera, other) for other in signatures[1:]) or not same(camera, camera_signature(opening)):
        return None
    if same(requested, camera["actual_target"]):
        return None
    native_path = Path(str(catalog_map.get("source_path", "")))
    try:
        native_bytes = native_path.read_bytes()
        native_hash = hashlib.sha256(native_bytes).hexdigest()
        size = ET.fromstring(native_bytes).find("map/size")
        dimensions = [int(size.attrib[axis]) for axis in ("x", "y")]
    except (OSError, ValueError, KeyError, AttributeError, ET.ParseError):
        return None
    if native_hash != catalog_map.get("source_sha256") or dimensions != catalog_map.get("size_tiles") or any(value < 1 or value > 512 for value in dimensions):
        return None
    bounds = {"min": [0, 0, -dimensions[1] * 2.0], "max": [dimensions[0] * 2.0, 0, 0]}
    if not same(bounds, catalog_map.get("world_extents")):
        return None
    actual = [min(max(requested[0], bounds["min"][0]), bounds["max"][0]), requested[1],
              min(max(requested[2], bounds["min"][2]), bounds["max"][2])]
    defaults = catalog_map.get("camera_defaults", {})
    if not same(actual, camera["actual_target"]):
        return None
    if any(not isinstance(camera[name], (int, float)) or not math.isfinite(camera[name])
           or not same(camera[name], planned.get("camera", {}).get(name)) for name in ("zoom", "yaw", "pitch")) or camera["zoom"] <= 0:
        return None
    if defaults.get("projection") != "perspective" or not same(camera["fov"], defaults.get("vertical_fov_degrees")):
        return None
    reach, yaw, pitch = camera["zoom"], camera["yaw"], camera["pitch"]
    expected_position = [actual[0] + math.sin(yaw) * math.cos(pitch) * reach,
                         actual[1] + math.sin(pitch) * reach,
                         actual[2] + math.cos(yaw) * math.cos(pitch) * reach]
    image_size, viewport = shots[0].get("image_size"), camera["viewport_size"]
    if (not isinstance(image_size, list) or len(image_size) != 2 or not isinstance(viewport, list) or len(viewport) != 2
            or any(not isinstance(value, (int, float)) or not math.isfinite(value) or value <= 0 for value in image_size + viewport)
            or any(not same(image_size, shot.get("image_size")) for shot in shots)
            or not same(image_size[0] / image_size[1], viewport[0] / viewport[1])
            or not same(camera["camera_position"], expected_position)):
        return None
    # Bind the reviewed bounds equation to the exact production sources used
    # by these images. A changed implementation must be reviewed again.
    snippets = {
        "res://src/render/adventure_view.gd": "func _clamp_target() -> void: var low := ELAdventureScene.world_position(-0.5, float(state.map.height) - 0.5) var high := ELAdventureScene.world_position(float(state.map.width) - 0.5, -0.5) target.x = clampf(target.x, low.x, high.x) target.z = clampf(target.z, low.z, high.z)",
        "res://src/render/adventure_scene.gd": "static func world_position(x: float, y: float) -> Vector3: return Vector3((x + 0.5) * ELAdventureTerrain.CELL, 0, -(y + 0.5) * ELAdventureTerrain.CELL)",
        "res://src/render/adventure_terrain.gd": "const CELL := 2.0",
    }
    sources = {}
    source_paths = {}
    for uri, snippet in snippets.items():
        candidates = ([Path(source_archive[uri])] if source_archive and uri in source_archive else []) + [ROOT / "game" / uri.removeprefix("res://")]
        matched = False
        for path in candidates:
            try:
                content = path.read_bytes()
                digest = hashlib.sha256(content).hexdigest()
                if snippet not in " ".join(content.decode("utf-8-sig").split()) or any(shot.get("source_sha256", {}).get(uri) != digest for shot in shots):
                    continue
            except (OSError, UnicodeError):
                continue
            sources[uri] = digest
            source_paths[uri] = str(path.resolve())
            matched = True
            break
        if not matched:
            return None
    return {"kind": "production_clamped_opening", "label": "production-clamped opening",
            "map_key": map_key, "point_id": "runtime-opening", "exact_authored_opening": False,
            "requested_target": requested, "actual_target": actual, "native_bounds": bounds,
            "native_size_tiles": dimensions, "native_map_path": str(native_path), "native_map_sha256": native_hash,
            "clamp_source_sha256": sources, "clamp_source_paths": source_paths, "camera_signature": camera,
            "capture_ids": [shot["id"] for shot in shots],
            "qualification": "The authored target is outside the native map. This supplemental view uses the exact production pan clamp; all six camera/lens signatures agree. It is not the exact authored opening camera. Capture metadata and source PNGs are unchanged."}


def interlude_errors(map_key, shot, metadata, startup_hash_valid):
    """The sole non-playable exception requires actual held native evidence."""
    errors = []
    startup = metadata.get("startup", {})
    identity = startup.get("checkpoint_identity", {})
    checkpoint = startup.get("checkpoint", {})
    expected = {"edition": "el2", "map_id": INTERLUDE_SCRIPT, "script_name": INTERLUDE_SCRIPT,
                "campaign": "White", "campaign_row": 0, "dialogue_id": INTERLUDE_DIALOGUE,
                "dialogue_unacknowledged": True}
    if map_key != INTERLUDE_MAP or metadata.get("edition") != "el2" or normalized_path(metadata.get("id")) != INTERLUDE_SCRIPT:
        errors.append("Interlude exception used outside the exact EL2 White50 map")
    if normalized_path(metadata.get("script_name")) != INTERLUDE_SCRIPT or metadata.get("load_scenario", {}).get("campaign") != "White":
        errors.append("Interlude scenario/campaign metadata does not match White50")
    if startup.get("status") != INTERLUDE_STATUS or shot.get("startup_status") != INTERLUDE_STATUS:
        errors.append("Interlude status is not recorded on both map and capture")
    if not startup_hash_valid:
        errors.append("Interlude startup JSON/hash is missing or does not bind this capture")
    if any(identity.get(key) != value for key, value in expected.items()) or shot.get("startup_checkpoint") != identity:
        errors.append("Per-capture interlude checkpoint identity does not match the held native checkpoint")
    progress = checkpoint.get("campaign_progress", {})
    if progress.get("current") != "White" or progress.get("row") != 0:
        errors.append("Actual interlude campaign progress is not White row zero")
    dialogue = checkpoint.get("dialogue", {})
    if dialogue.get("text_id") != INTERLUDE_DIALOGUE or dialogue.get("question") is not False:
        errors.append("Actual held dialogue is not the expected non-question S02_P04 line")
    if any(line.get("text_id") == INTERLUDE_DIALOGUE for line in startup.get("acknowledged_intro_lines", [])):
        errors.append("The checkpoint line was acknowledged before capture")
    queue = checkpoint.get("command_queue", [])
    first = queue[0] if queue and isinstance(queue[0], dict) else {}
    arguments = first.get("arguments", [])
    if not queue or first.get("kind") != "Text" or len(arguments) < 2 or arguments[1] != INTERLUDE_DIALOGUE:
        errors.append("Native queue no longer holds the checkpoint Text command")
    if identity.get("pending_command_count") != len(queue) or startup.get("pending_commands") != len(queue):
        errors.append("Native checkpoint queue count is inconsistent")
    if checkpoint.get("exclusive") is not True:
        errors.append("Native interlude is not still in its authored exclusive sequence")
    camera = camera_signature(checkpoint.get("camera", {}))
    if camera is None:
        errors.append("Native checkpoint camera is unreported")
    elif shot.get("point_id") == "runtime-opening" and not same(camera, camera_signature(shot.get("point_state", {}))):
        errors.append("Supplemental interlude view differs from the held native camera")
    return errors


def prebattle_errors(map_key, shot, metadata, startup_hash_valid):
    """Verify the actual untouched final-step shop and both native opponents."""
    errors = []
    if map_key not in PREBATTLE_MAPS:
        return ["Prebattle exception used outside the four exact EL1 finale maps"]
    campaign, subnumber = PREBATTLE_MAPS[map_key]
    map_id = map_key.split(":", 1)[1]
    startup = metadata.get("startup", {})
    identity = startup.get("checkpoint_identity", {})
    checkpoint = startup.get("checkpoint", {})
    scenario = metadata.get("load_scenario", {})
    if metadata.get("edition") != "el1" or normalized_path(metadata.get("id")) != map_id or normalized_path(metadata.get("script_name")) != map_id:
        errors.append("Prebattle map/edition/script identity does not match")
    if scenario.get("campaign") != campaign or str(scenario.get("number")) != "8" or str(scenario.get("subnumber")) != str(subnumber):
        errors.append("Prebattle launch chapter metadata does not match")
    if startup.get("status") != PREBATTLE_STATUS or shot.get("startup_status") != PREBATTLE_STATUS or not startup_hash_valid:
        errors.append("Prebattle status and exact startup hash are not bound to this capture")
    expected = {"edition": "el1", "map_id": map_id, "script_name": map_id, "campaign": campaign,
                "campaign_number": 8, "campaign_subnumber": subnumber, "checkpoint_kind": "unmodified_free_spell_lab"}
    if any(identity.get(key) != value for key, value in expected.items()) or shot.get("startup_checkpoint") != identity:
        errors.append("Per-capture prebattle checkpoint identity does not match")
    progress = checkpoint.get("campaign_progress", {})
    if progress.get("campaign") != campaign or progress.get("number") != 8 or progress.get("subnumber") != subnumber or checkpoint.get("scenario_opening") is not True:
        errors.append("Native final-chapter opening progress is inconsistent")
    shop = checkpoint.get("shop", {})
    hero = checkpoint.get("hero", {})
    hero_uid, shop_uid = identity.get("hero_uid"), identity.get("shop_uid")
    if not isinstance(hero_uid, (int, float)) or not isinstance(shop_uid, (int, float)) or hero_uid < 0 or shop_uid < 0 or hero_uid == shop_uid:
        errors.append("Prebattle hero/shop IDs are invalid")
    if hero.get("uid") != hero_uid or hero.get("type") != "hero" or hero.get("alive") is not True or hero.get("owner") != startup.get("current_player"):
        errors.append("Native prebattle hero evidence does not match")
    if shop.get("hero_uid") != hero_uid or shop.get("shop_uid") != shop_uid or shop.get("type") != "el1_spell_shop" or shop.get("group") != "laboratories":
        errors.append("Native open spell-lab identity does not match")
    if any(shop.get(key) is not True for key in ("alive", "visible", "enabled", "free_exchange", "cards_unchanged", "uses_unchanged")) or shop.get("preview") is not False or shop.get("finished") is not False or checkpoint.get("shop_ui_open") is not True:
        errors.append("Prebattle shop is closed, modified, preview-only or not the actual modal")
    if not isinstance(shop.get("pending"), list) or any(card != "" for card in shop.get("pending", [])):
        errors.append("Prebattle shop has an unverified or nonempty purchase draft")
    notices = startup.get("acknowledged_notices", [])
    if not isinstance(notices, list) or len(notices) > 1:
        errors.append("Prebattle acknowledged an unverified sequence of notices")
    elif any(notice.get("kind") != "building_message" or notice.get("box") != "first"
             or notice.get("key") != "T_MB_TAKE_SHOP" or notice.get("site_notice") is not True
             or notice.get("question", False) is not False or notice.get("picture") != ["object", shop_uid]
             or notice.get("resources") != [] or notice.get("acknowledged_via") != "native_OK" for notice in notices):
        errors.append("Prebattle acknowledgement is not the exact non-question native shop-capture notice")
    opponents = checkpoint.get("opponents", [])
    opponent_ids = identity.get("opponent_uids", [])
    if len(opponents) != 2 or len(opponent_ids) != 2 or len(set(opponent_ids)) != 2:
        errors.append("Two distinct White Lord opponents are not recorded")
    else:
        for index, name in enumerate(("White Lord I", "White Lord II")):
            opponent = opponents[index]
            if opponent.get("uid") != opponent_ids[index] or opponent.get("name") != name or opponent.get("type") != "hero" or opponent.get("alive") is not True or opponent.get("uid") == hero_uid:
                errors.append("Queued White Lord identity/order is inconsistent")
    strategy = checkpoint.get("strategy", {})
    if strategy.get("phase") != "combat" or strategy.get("index") != 0 or strategy.get("actors") != [] or strategy.get("combats") != [[hero_uid, uid] for uid in opponent_ids]:
        errors.append("Native two-battle strategy queue is not held at its beginning")
    if checkpoint.get("command_queue") != [] or checkpoint.get("dialogue") != {} or checkpoint.get("movement_empty") is not True or checkpoint.get("actions_running") is not False or startup.get("pending_commands") != 0:
        errors.append("Unrelated commands, movement, dialogue or actions remain in prebattle startup")
    camera = camera_signature(checkpoint.get("camera"))
    if camera is None:
        errors.append("Native prebattle camera is unreported")
    elif shot.get("point_id") == "runtime-opening" and not same(camera, camera_signature(shot.get("point_state", {}))):
        errors.append("Supplemental prebattle view differs from the held native camera")
    return errors


def compatibility_errors(manifest, sources, catalog_hash, folder):
    """Only exact reviewed harness revisions may differ; production may not."""
    errors = []
    if manifest.get("kind") != "reviewed_capture_harness_only" or manifest.get("catalog_sha256") != catalog_hash or manifest.get("capture_tool_uri") != CAPTURE_TOOL_URI:
        errors.append("Compatibility manifest identity/catalog does not match")
    if not manifest.get("reviewed_changes"):
        errors.append("Compatibility manifest does not describe the reviewed changes")
    production = manifest.get("production_source_sha256", {})
    if not production or CAPTURE_TOOL_URI in production:
        errors.append("Compatibility production baseline is empty or includes the harness")
    allowed = set()
    for version in manifest.get("capture_tools", []):
        path = existing_path(version.get("evidence_path", ""), folder)
        if path is None or sha256(path) != version.get("sha256"):
            errors.append("Reviewed harness snapshot is missing or its hash differs")
        else:
            allowed.add(version["sha256"])
    if len(allowed) < 2:
        errors.append("Compatibility manifest needs both exact reviewed harness snapshots")
    for source in sources.values():
        actual_production = {key: value for key, value in source.items() if key != CAPTURE_TOOL_URI}
        if actual_production != production:
            errors.append("Production source changed; a harness-only exception cannot permit it")
        if source.get(CAPTURE_TOOL_URI) not in allowed:
            errors.append("Capture uses a harness version outside the reviewed exact hashes")
    return errors


def clean_pt_errors(shot):
    """Current admission state only; repaired historical misses are harmless."""
    if shot.get("mode") != "pt":
        return []
    errors = []
    if shot.get("pt_limits_sample") != "forced_after_frame_post_draw":
        errors.append("PT diagnostics are not explicitly sampled after this frame's draw")
    limits = shot.get("pt_limits", {})
    textures = limits.get("textures", {})
    for label, source, field in (("active texture keys", textures, "active_without_layer"),
                                  ("active texture bindings", textures, "active_fallback_bindings"),
                                  ("skipped geometry", limits, "skipped"),
                                  ("over-budget geometry", limits, "skipped_over_budget")):
        value = source.get(field)
        if not isinstance(value, (int, float)) or isinstance(value, bool) or not math.isfinite(value):
            errors.append("Current PT " + label + " count is unreported or invalid")
        elif value != 0:
            errors.append("Current PT " + label + " count is " + str(value) + "; zero is required")
    return errors


def reflection_errors(shot):
    """Verify native mirror telemetry; legacy captures have no such proof."""
    data = shot.get("water_reflection")
    if not isinstance(data, dict):
        return ["Current water-reflection telemetry is unreported"]
    errors = []
    if data.get("sample") != "after_frame_post_draw" or data.get("refresh_method") != "ELAdventureTerrain._update_water_reflection":
        errors.append("Water reflection was not recorded after the draw using the native refresh method")
    if data.get("errors") != []:
        errors.append("Capture reported failed native water-reflection assertions")
    for field in ("water_enabled", "water_in_view", "active", "material_active"):
        if not isinstance(data.get(field), bool):
            errors.append("Water reflection activation field is unreported or invalid: " + field)
    active = data.get("active")
    if active != (data.get("water_enabled") is True and data.get("water_in_view") is True) or data.get("material_active") != active:
        errors.append("Native water-reflection activation does not match the focused view")
    if data.get("source_camera_is_current") is not True:
        errors.append("Water-reflection source is not the current main camera")

    def vector(value, length):
        return isinstance(value, list) and len(value) == length and all(isinstance(v, (int, float)) and not isinstance(v, bool) and math.isfinite(v) for v in value)

    source = data.get("source", {})
    pose, lens = source.get("transform", {}), source.get("lens", {})
    if not all(vector(pose.get(field), 3) for field in ("origin", "x", "y", "z")):
        return errors + ["Main camera transform for reflection is unreported or invalid"]
    state = shot.get("point_state", {})
    if not same(pose["origin"], state.get("camera_position")) or not same(lens.get("fov"), state.get("fov")) or not same(lens.get("size"), state.get("zoom")):
        errors.append("Reflection source camera differs from the saved main view")
    if not all(isinstance(lens.get(field), (int, float)) and math.isfinite(lens[field]) for field in ("projection", "keep_aspect", "fov", "size", "near", "far")) or not vector(lens.get("frustum_offset"), 2):
        return errors + ["Reflection source lens is unreported or invalid"]
    dimensions = data.get("source_render_size")
    output_dimensions = shot.get("image_size")
    if (not vector(dimensions, 2) or not vector(output_dimensions, 2)
            or any(v <= 0 or v != int(v) for v in dimensions + output_dimensions)):
        return errors + ["Reflection render/output dimensions are invalid or unreported"]
    # Native rendering may be scaled before the PNG is saved. Retain both
    # sizes and allow at most one render pixel of rounding on each axis;
    # this does not waive an arbitrary aspect-ratio or mirror-size change.
    aspect_error = abs(dimensions[0] * output_dimensions[1] - dimensions[1] * output_dimensions[0])
    if aspect_error > sum(output_dimensions) + 1e-4:
        return errors + ["Reflection render/output aspect differs beyond one-pixel rounding"]
    if active is not True:
        if data.get("continuous_updates") is not False:
            errors.append("Inactive native mirror viewport is still rendering")
        return errors
    for field in ("continuous_updates", "world_matches", "environment_matches"):
        if data.get(field) is not True:
            errors.append("Active native mirror has stale or absent " + field)
    mirror = data.get("mirror", {})
    mirror_pose, mirror_lens = mirror.get("transform", {}), mirror.get("lens", {})
    flip = [1, -1, 1]
    expected_pose = {field: [value * flip[i] * (-1 if field == "x" else 1) for i, value in enumerate(pose[field])]
                     for field in ("origin", "x", "y", "z")}
    if not same(expected_pose, mirror_pose):
        errors.append("Native mirror transform does not follow the saved main camera")
    expected_lens = dict(lens)
    expected_lens["frustum_offset"] = [-lens["frustum_offset"][0], lens["frustum_offset"][1]]
    if not same(expected_lens, mirror_lens):
        errors.append("Native mirror lens differs from the saved main camera")
    scale = min(0.75, 1024.0 / max(dimensions))
    expected_size = [max(2, math.floor(value * scale + 0.5)) for value in dimensions]
    if not same(expected_size, data.get("viewport_size")):
        errors.append("Native mirror viewport dimensions are stale")
    return errors


class Report:
    def __init__(self, args):
        self.args = args
        self.report_generator_hash = sha256(Path(__file__))
        self.folder = Path(args.folder).resolve()
        self.input = self.folder / "captures.json"
        self.input_bytes = self.input.read_bytes()
        self.input_hash = hashlib.sha256(self.input_bytes).hexdigest()
        self.data = json.loads(self.input_bytes.decode("utf-8-sig"))
        status_path = self.folder / "run-status.json"
        self.run_status = read_json(status_path) if status_path.is_file() else {"status": self.data.get("run_status", "unreported")}
        self.run_status_path = status_path if status_path.is_file() else None
        self.plan_path = self.folder / "verification-plan.json"
        self.plan = read_json(self.plan_path) if self.plan_path.is_file() else {}
        self.review_policy = self.plan.get("visual_acceptance_policy", {})
        self.performance_assessment = self.plan.get("performance_assessment", {})
        if not isinstance(self.data.get("captures"), list):
            raise ValueError("captures.json does not contain a captures array")
        self.catalog_path = existing_path(args.catalog or self.data.get("catalog_path", ""),
                                          self.folder, ROOT)
        if self.catalog_path is None:
            raise ValueError("Cannot find the catalog; pass --catalog PATH")
        self.catalog = read_json(self.catalog_path)
        self.out = Path(args.out).resolve() if args.out else self.folder / "report"
        self.out.mkdir(parents=True, exist_ok=True)
        for directory in ("thumbs", "phase-sheets", "night-sheets"):
            (self.out / directory).mkdir(exist_ok=True)
        self.modes = tuple(args.modes.split(","))
        self.phases = tuple(args.phases.split(","))
        self.require_clean_pt = bool(getattr(args, "require_clean_pt", False))
        self.require_current_reflections = bool(getattr(args, "require_current_reflections", False))
        self.only = set(args.only.split(",")) if args.only else None
        self.point_filter = set(args.points.split(",")) if args.points else None
        self.maps = {row["key"]: row for row in self.catalog["maps"]}
        self.catalog_points = {(key, point["id"]): point for key, row in self.maps.items()
                               for point in row["points"]}
        self.expected_points = dict(self.catalog_points)
        self.include_opening = args.include_opening or "runtime-opening" in (self.point_filter or set()) or any(
            shot.get("point_id") == "runtime-opening" for shot in self.data["captures"])
        if self.include_opening:
            for key in self.maps:
                state = self.data.get("maps", {}).get(key, {}).get("points", {}).get("runtime-opening", {})
                point = dict(state.get("catalog_point", {}))
                point.update({"id": "runtime-opening", "supplemental": True})
                point.setdefault("role", "runtime_opening")
                point.setdefault("world_target", state.get("actual_target"))
                point.setdefault("camera", {})
                point.setdefault("reasons", ["Actual script-selected initial camera; target becomes known when captured."])
                self.expected_points[(key, "runtime-opening")] = point
        self.camera_qualifications = {}
        archive_path = self.folder / "source-snapshot.json"
        archive = read_json(archive_path) if archive_path.is_file() else {}
        source_archive = {row["uri"]: self.folder / row["relative_path"] for row in archive.get("files", [])}
        for map_key, catalog_map in self.maps.items():
            qualification = clamped_opening_qualification(
                map_key, catalog_map, self.data.get("maps", {}).get(map_key, {}), self.data["captures"], source_archive)
            if qualification:
                self.camera_qualifications[(map_key, "runtime-opening")] = qualification
        self.scoped_points = {key: point for key, point in self.expected_points.items()
                              if (self.only is None or key[0] in self.only)
                              and (self.point_filter is None or key[1] in self.point_filter)}
        if not self.scoped_points:
            raise ValueError("No catalog points match the requested scope")
        unknown_maps = (self.only or set()) - self.maps.keys()
        known_ids = {key[1] for key in self.expected_points}
        unknown_points = (self.point_filter or set()) - known_ids
        if unknown_maps or unknown_points:
            raise ValueError(f"Unknown scope identifiers: maps={sorted(unknown_maps)}, points={sorted(unknown_points)}")
        self.errors = []
        self.warnings = []
        for key, qualification in self.camera_qualifications.items():
            if key in self.scoped_points:
                self.warnings.append({"check": "supplemental_camera_qualification", **qualification})
        self.images = []
        self.shots = {}
        self.sources = {}
        self.sheets = []
        compatibility_path = self.folder / "source-compatibility.json"
        self.compatibility_path = compatibility_path if compatibility_path.is_file() else None
        self.compatibility = read_json(compatibility_path) if self.compatibility_path else None
        self.compatibility_valid = False
        # Every source PNG is rehashed on every report. If its bytes match a
        # previously decoded image and the thumbnail is also intact, avoid
        # decoding/resizing that same large PNG again during a live sweep.
        previous = self.out / "summary.json"
        try:
            prior = read_json(previous) if previous.is_file() else {}
        except (ValueError, OSError):
            prior = {}
        self.image_cache = {row.get("path"): row for row in prior.get("images", [])
                            if row.get("image_valid") and row.get("actual_sha256")}

    def audit(self):
        catalog_hash = sha256(self.catalog_path)
        if self.data.get("catalog_sha256") != catalog_hash:
            self.errors.append({"check": "catalog_hash", "expected": self.data.get("catalog_sha256"), "actual": catalog_hash})
        for index, shot in enumerate(self.data["captures"]):
            key = tuple(str(shot.get(field, "")) for field in ("map_key", "point_id", "mode", "phase"))
            row = {"id": shot.get("id", f"record-{index}"), "map_key": key[0], "point_id": key[1],
                   "mode": key[2], "phase": key[3], "recorded_path": shot.get("path"),
                   "recorded_sha256": shot.get("sha256"), "errors": [], "source_sha256": shot.get("source_sha256", {})}
            self.images.append(row)
            if key in self.shots:
                row["errors"].append("Duplicate map/point/mode/phase record; last record shown")
            self.shots[key] = row
            if key[:2] not in self.expected_points:
                row["errors"].append("Point is not in the supplied catalog")
            if key[2] not in MODES or key[3] not in PHASES:
                row["errors"].append("Unknown mode or phase")
            row["pt_active"] = shot.get("pt_active")
            row["pt_limits"] = shot.get("pt_limits", {})
            row["pt_limits_sample"] = shot.get("pt_limits_sample", "periodic_cached_last_publication")
            row["pt_clean_errors"] = clean_pt_errors(shot)
            row["pt_clean"] = not row["pt_clean_errors"] if key[2] == "pt" else None
            row["water_reflection"] = shot.get("water_reflection")
            row["reflection_errors"] = reflection_errors(shot)
            row["current_reflection_verified"] = not row["reflection_errors"]
            if self.require_current_reflections and key[:2] in self.scoped_points and key[2] in self.modes and key[3] in self.phases:
                row["errors"].extend(row["reflection_errors"])
            if self.require_clean_pt and key[:2] in self.scoped_points and key[2] in self.modes and key[3] in self.phases:
                row["errors"].extend(row["pt_clean_errors"])
            if row["pt_active"] != (key[2] == "pt"):
                row["errors"].append("Renderer activation metadata does not match mode")
            if row["pt_active"]:
                limits = row["pt_limits"]
                textures = limits.get("textures", {})
                live_missing = textures.get("active_without_layer", 0)
                live_bindings = textures.get("active_fallback_bindings", 0)
                if live_missing or live_bindings:
                    self.warnings.append({"id": row["id"], "check": "pt_live_texture_fallback",
                                          "active_without_layer": live_missing,
                                          "active_fallback_bindings": live_bindings,
                                          "sample": row["pt_limits_sample"],
                                          "note": "Reported active fallback in the last published budget sample. Cached samples may lag the PNG; this alone does not prove a visible defect. Historical eviction/retry counts are separate."})
                if limits.get("skipped", 0):
                    self.warnings.append({"id": row["id"], "check": "pt_geometry_fallback",
                                          "skipped": limits["skipped"], "skipped_over_budget": limits.get("skipped_over_budget", 0),
                                          "sample": row["pt_limits_sample"],
                                          "note": "Last published geometry fallback sample; periodic diagnostics may lag the PNG."})
                for name in ("vertices", "corners", "normals", "objects", "layers"):
                    budget = limits.get(name, {})
                    if budget and not (0 <= budget.get("used", -1) <= budget.get("capacity", -1)):
                        row["errors"].append("PT " + name + " used count exceeds its reported capacity")
            phase = shot.get("clock_phase")
            if key[3] in CLOCK and (not isinstance(phase, (int, float)) or not same(phase, CLOCK[key[3]])):
                row["errors"].append("Clock phase does not match phase label")
            for name in ("ambient_energy", "directional_energy", "gain"):
                row[name] = shot.get(name)
                if not isinstance(row[name], (int, float)) or not math.isfinite(row[name]) or row[name] < 0:
                    row["errors"].append("Invalid or unreported " + name)
            row["lights_count"] = len(shot.get("lights", []))
            metadata = self.data.get("maps", {}).get(key[0], {})
            startup = metadata.get("startup", {})
            if shot.get("startup_status"):
                row["startup_status"] = str(shot["startup_status"])
                row["startup_evidence"] = "per_capture"
            elif startup.get("status") and row["source_sha256"] and row["source_sha256"] == self.data.get("source_sha256"):
                row["startup_status"] = str(startup["status"])
                row["startup_evidence"] = "map_entry_with_matching_capture_source_version"
            else:
                row["startup_status"] = "unreported"
                row["startup_evidence"] = "unverified_gameplay_initialization"
            if row["startup_evidence"] == "per_capture" and row["startup_status"] != startup.get("status"):
                row["errors"].append("Captured startup status differs from the native startup record")
            startup_json = metadata.get("startup_json")
            row["startup_hash_valid"] = None
            if isinstance(startup_json, str):
                try:
                    startup_digest = hashlib.sha256(startup_json.encode()).hexdigest()
                    row["startup_hash_valid"] = same(json.loads(startup_json), startup) and startup_digest == metadata.get("startup_sha256") == shot.get("startup_sha256")
                except (ValueError, TypeError):
                    row["startup_hash_valid"] = False
                if not row["startup_hash_valid"]:
                    row["errors"].append("Captured startup hash does not match its exact native startup JSON")
            row["interlude_checkpoint_verified"] = False
            if row["startup_status"] == INTERLUDE_STATUS:
                problems = interlude_errors(key[0], shot, metadata, row["startup_hash_valid"])
                row["errors"].extend(problems)
                row["interlude_checkpoint_verified"] = not problems
            row["prebattle_checkpoint_verified"] = False
            if row["startup_status"] == PREBATTLE_STATUS:
                problems = prebattle_errors(key[0], shot, metadata, row["startup_hash_valid"])
                row["errors"].extend(problems)
                row["prebattle_checkpoint_verified"] = not problems
            nonplayable = key[0] == INTERLUDE_MAP or key[0] in PREBATTLE_MAPS
            row["playable_world_verified"] = (row["startup_status"] == "ready" and not nonplayable
                                               and row["startup_evidence"] == "per_capture"
                                               and row["startup_hash_valid"] is True and startup.get("status") == "ready")
            if nonplayable and row["startup_status"] == "ready":
                row["errors"].append("This authored checkpoint cannot count as a playable opening")
            row["initial_world_verified"] = row["playable_world_verified"] or row["interlude_checkpoint_verified"] or row["prebattle_checkpoint_verified"]
            row["catalog_sha256"] = shot.get("catalog_sha256", self.data.get("catalog_sha256"))
            if row["catalog_sha256"] != catalog_hash:
                row["errors"].append("Capture catalog hash differs from supplied catalog")
            if row["source_sha256"]:
                fingerprint = hashlib.sha256(json.dumps(row["source_sha256"], sort_keys=True).encode()).hexdigest()
                row["source_version"] = fingerprint
                self.sources[fingerprint] = row["source_sha256"]
            else:
                row["source_version"] = None
                self.warnings.append({"id": row["id"], "check": "source_provenance_unreported"})
            state = shot.get("point_state", {})
            row["camera_signature"] = camera_signature(state)
            row["camera_evidence"] = "per_capture" if row["camera_signature"] else "unreported_per_capture"
            qualification = self.camera_qualifications.get(key[:2])
            row["supplemental_camera_qualification"] = qualification["kind"] if qualification else None
            row["exact_authored_opening"] = False if qualification else None
            if not row["camera_signature"]:
                shared = self.data.get("maps", {}).get(key[0], {}).get("points", {}).get(key[1], {})
                row["shared_point_camera"] = camera_signature(shared)
            if row["camera_signature"] and key[:2] in self.expected_points:
                planned = self.expected_points[key[:2]]
                if planned.get("world_target") is not None and not same(state["actual_target"], planned["world_target"]) and qualification is None:
                    row["errors"].append("Captured target differs from catalog target")
                for name in ("zoom", "yaw", "pitch"):
                    if name in planned["camera"] and not same(state[name], planned["camera"][name]):
                        row["errors"].append("Captured camera differs from catalog " + name)
                if "vertical_fov_degrees" in planned["camera"] and not same(state["fov"], planned["camera"]["vertical_fov_degrees"]):
                    row["errors"].append("Captured field of view differs from catalog")
            path = existing_path(shot.get("path", ""), self.folder, ROOT)
            if path is None:
                # Permit a relocated capture folder while retaining the original path.
                candidate = self.folder / Path(str(shot.get("path", ""))).name
                if candidate.is_file():
                    path = candidate.resolve()
                    row["relocated_path"] = True
            row["path"] = str(path) if path else None
            row["file_present"] = path is not None
            row["image_valid"] = False
            if path is None:
                row["errors"].append("PNG file is missing")
            else:
                row["actual_sha256"] = sha256(path)
                row["hash_matches"] = row["actual_sha256"] == row["recorded_sha256"]
                if not row["hash_matches"]:
                    row["errors"].append("PNG hash differs from capture metadata")
                try:
                    thumb = self.out / "thumbs" / (slug("-".join(key)) + ".png")
                    cached = self.image_cache.get(str(path), {})
                    cache_valid = cached.get("actual_sha256") == row["actual_sha256"] and cached.get("thumbnail") == str(thumb) and thumb.is_file() and sha256(thumb) == cached.get("thumbnail_sha256")
                    if cache_valid:
                        row["image_size"] = cached["image_size"]
                        row["decoded_byte_identity_reused"] = True
                    else:
                        with Image.open(path) as source:
                            source.load()
                            row["image_size"] = list(source.size)
                            picture = source.convert("RGB")
                        picture.thumbnail((WIDTH, HEIGHT), Image.Resampling.LANCZOS)
                        canvas = Image.new("RGB", (WIDTH, HEIGHT), BG)
                        canvas.paste(picture, ((WIDTH - picture.width) // 2, (HEIGHT - picture.height) // 2))
                        canvas.save(thumb)
                    if row["image_size"] != shot.get("image_size"):
                        row["errors"].append("PNG dimensions differ from capture metadata")
                    row["thumbnail"] = str(thumb)
                    row["thumbnail_sha256"] = sha256(thumb)
                    row["image_valid"] = True
                except (OSError, ValueError) as error:
                    row["errors"].append("Cannot decode PNG: " + str(error))
            self.errors.extend({"check": "capture", "id": row["id"], "detail": error} for error in row["errors"])
        for failure in self.data.get("failures", []):
            self.errors.append({"check": "capture_runner_failure", "detail": failure})
        if self.compatibility is not None:
            problems = compatibility_errors(self.compatibility, self.sources, catalog_hash, self.folder)
            self.compatibility_valid = not problems
            self.errors.extend({"check": "source_compatibility", "detail": problem} for problem in problems)
        if len(self.sources) > 1 and not self.compatibility_valid:
            self.errors.append({"check": "capture_source_changed_during_run", "versions": sorted(self.sources)})
        self.pairs = []
        for key, point in self.scoped_points.items():
            records = [self.shots.get((*key, mode, phase)) for mode in self.modes for phase in self.phases]
            present = [row for row in records if row and row["image_valid"]]
            versions = {row["source_version"] for row in present if row["source_version"]}
            signatures = [row["camera_signature"] for row in present if row["camera_signature"]]
            same_camera = all(same(signatures[0], item) for item in signatures[1:]) if len(signatures) == len(present) and present else None
            pair = {"map_key": key[0], "point_id": key[1], "planned": point,
                    "supplemental": bool(point.get("supplemental")),
                    "supplemental_camera_qualification": self.camera_qualifications.get(key),
                    "expected_images": len(records), "present_images": len(present),
                    "valid_images": sum(not row["errors"] for row in present),
                    "missing": [{"mode": mode, "phase": phase} for mode in self.modes for phase in self.phases
                                if not (row := self.shots.get((*key, mode, phase))) or not row["image_valid"]],
                    "source_versions": sorted(versions), "same_camera_per_capture": same_camera,
                    "source_provenance_reported_for_every_image": bool(present) and all(row["source_version"] for row in present),
                    "startup_statuses": sorted({row["startup_status"] for row in present}),
                    "playable_world_for_every_image": bool(present) and all(row["playable_world_verified"] for row in present),
                    "interlude_checkpoint_for_every_image": bool(present) and all(row["interlude_checkpoint_verified"] for row in present),
                    "prebattle_checkpoint_for_every_image": bool(present) and all(row["prebattle_checkpoint_verified"] for row in present),
                    "initial_world_for_every_image": bool(present) and all(row["initial_world_verified"] for row in present),
                    "current_reflection_for_every_image": bool(present) and all(row["current_reflection_verified"] for row in present),
                    "complete": len(present) == len(records) and all(not row["errors"] for row in present)}
            if len(versions) > 1:
                self.errors.append({"check": "paired_source_changed", "map_key": key[0], "point_id": key[1]})
                pair["complete"] = False
            if same_camera is False:
                self.errors.append({"check": "paired_camera_changed", "map_key": key[0], "point_id": key[1]})
                pair["complete"] = False
            self.pairs.append(pair)

    def cell(self, canvas, x, y, key):
        row = self.shots.get(key)
        if row and row.get("thumbnail"):
            with Image.open(row["thumbnail"]) as thumbnail:
                canvas.paste(thumbnail, (x, y))
            if row["errors"]:
                draw = ImageDraw.Draw(canvas)
                draw.rectangle((x, y, x + WIDTH - 1, y + HEIGHT - 1), outline=(255, 90, 90), width=3)
        else:
            draw = ImageDraw.Draw(canvas)
            draw.rectangle((x, y, x + WIDTH - 1, y + HEIGHT - 1), fill=(37, 41, 49))
            draw.text((x + 15, y + 100), "MISSING " + key[2] + " / " + key[3], fill=(255, 170, 140), font=font(18))

    def make_sheets(self):
        groups = defaultdict(list)
        for pair in self.pairs:
            if pair["present_images"]:
                groups[pair["map_key"]].append(pair)
        for map_key, points in groups.items():
            title = self.maps[map_key].get("title", "")
            for kind, columns, rows, page_size in (("phase", self.phases, self.modes, 2),
                                                  ("night", self.modes, ("night",), 6)):
                if kind == "night" and "night" not in self.phases:
                    continue
                for page, first in enumerate(range(0, len(points), page_size), 1):
                    batch = points[first:first + page_size]
                    block = 44 + len(rows) * (HEIGHT + 25)
                    canvas = Image.new("RGB", (WIDTH * len(columns), 58 + len(batch) * block), BG)
                    draw = ImageDraw.Draw(canvas)
                    draw.text((9, 7), map_key + " — " + title, fill="white", font=font(19))
                    draw.text((9, 31), "Original captures at 400 px; no exposure or colour edits. Missing cells are explicit.", fill=MUTED, font=font(14))
                    source_ids = []
                    for at, pair in enumerate(batch):
                        y = 58 + at * block
                        point = pair["planned"]
                        label = pair["point_id"] + "  target " + str(point["world_target"])
                        qualification = pair["supplemental_camera_qualification"]
                        if qualification:
                            label = pair["point_id"] + "  production-clamped target " + str(qualification["actual_target"])
                        if point.get("mandatory_pilot"):
                            label += "  PILOT"
                        if pair["interlude_checkpoint_for_every_image"] or point.get("role") == INTERLUDE_STATUS:
                            label += "  INTERLUDE CHECKPOINT"
                        elif pair["prebattle_checkpoint_for_every_image"] or point.get("role") == PREBATTLE_STATUS:
                            label += "  PREBATTLE CHECKPOINT"
                        draw.text((9, y + 4), label, fill="white", font=font(17))
                        subtitle = "Requested " + str(qualification["requested_target"]) + "; not the exact authored opening camera." if qualification else point.get("role", "") + " | " + ", ".join(point.get("region_ids", []))
                        if pair["interlude_checkpoint_for_every_image"]:
                            subtitle = "Authored interlude checkpoint, not a playable world; catalog focus " + point.get("role", "")
                        elif pair["prebattle_checkpoint_for_every_image"]:
                            subtitle = "Authored prebattle spell-lab checkpoint, not a playable world; catalog focus " + point.get("role", "")
                        draw.text((9, y + 24), subtitle, fill=MUTED, font=font(13))
                        for row_index, row_name in enumerate(rows):
                            for col, col_name in enumerate(columns):
                                mode, phase = (row_name, col_name) if kind == "phase" else (col_name, row_name)
                                key = (map_key, pair["point_id"], mode, phase)
                                cy = y + 44 + row_index * (HEIGHT + 25)
                                draw.text((col * WIDTH + 8, cy + 3), mode.upper() + " / " + phase, fill=MUTED, font=font(15))
                                self.cell(canvas, col * WIDTH, cy + 25, key)
                                shot = self.shots.get(key)
                                if shot:
                                    source_ids.append(shot["id"])
                    path = self.out / (kind + "-sheets") / f"{slug(map_key)}-{page:02}.png"
                    canvas.save(path)
                    self.sheets.append({"kind": kind, "map_key": map_key, "page": page, "path": str(path),
                                        "sha256": sha256(path), "image_size": list(canvas.size), "capture_ids": source_ids})

    def summary(self):
        present = [row for row in self.images if row["image_valid"]]
        captured_points = {tuple(row[key] for key in ("map_key", "point_id")) for row in present}
        covered = captured_points & self.catalog_points.keys()
        all_covered = captured_points & self.expected_points.keys()
        supplemental = {key for key in all_covered if key not in self.catalog_points}
        by_map = []
        for key, metadata in self.maps.items():
            rows = [pair for pair in self.pairs if pair["map_key"] == key]
            by_map.append({"key": key, "title": metadata.get("title", ""), "catalog_points": len(metadata["points"]),
                           "points_with_any_png": sum((key, p["id"]) in covered for p in metadata["points"]),
                           "runtime_opening_captured": (key, "runtime-opening") in supplemental,
                           "scoped_points": len(rows), "scoped_complete_points": sum(p["complete"] for p in rows),
                           "scoped_expected_playable_points": len(rows) if key != INTERLUDE_MAP and key not in PREBATTLE_MAPS else 0,
                           "scoped_expected_interlude_points": len(rows) if key == INTERLUDE_MAP else 0,
                           "scoped_expected_prebattle_points": len(rows) if key in PREBATTLE_MAPS else 0,
                           "scoped_playable_points": sum(p["complete"] and p["playable_world_for_every_image"] for p in rows),
                           "scoped_interlude_checkpoint_points": sum(p["complete"] and p["interlude_checkpoint_for_every_image"] for p in rows),
                           "scoped_prebattle_checkpoint_points": sum(p["complete"] and p["prebattle_checkpoint_for_every_image"] for p in rows),
                           "scenario_warning": metadata.get("scenario_warning", ""),
                           "load_scenario": metadata.get("load_scenario", {}), "runtime": self.data.get("maps", {}).get(key, {})})
        current_sources = {}
        for sources in self.sources.values():
            for uri, recorded in sources.items():
                if uri.startswith("res://"):
                    path = (ROOT / "game" / uri.removeprefix("res://")).resolve()
                    current_sources[uri] = sha256(path) if path.is_file() else None
        runtime_forms = {}
        ship_forms = []
        for map_key, metadata in self.data.get("maps", {}).items():
            for point_id, point in metadata.get("points", {}).items():
                for obj in point.get("objects", []):
                    form = (metadata.get("edition", map_key.split(":")[0]), str(obj.get("model", "")), str(obj.get("texture", "")), bool(obj.get("unit")))
                    identity = json.dumps(form, ensure_ascii=False)
                    entry = runtime_forms.setdefault(identity, {"edition": form[0], "model": form[1], "texture": form[2], "unit": form[3], "observations": 0, "maps": set()})
                    entry["observations"] += 1
                    entry["maps"].add(map_key)
                    if form[1].lower() in ("he551", "tebuad552"):
                        ship_forms.append({"map_key": map_key, "point_id": point_id, "uid": obj.get("uid"), "name": obj.get("name"), "model": form[1], "texture": form[2], "world": obj.get("world")})
        for entry in runtime_forms.values():
            entry["maps"] = sorted(entry["maps"])
        input_unchanged = sha256(self.input) == self.input_hash
        all_verified = all(p["complete"] and p["same_camera_per_capture"] is True
                           and p["source_provenance_reported_for_every_image"] and p["initial_world_for_every_image"] for p in self.pairs)
        run_is_final = self.run_status.get("status") in ("unreported", "complete", "verified_complete")
        trace_path = ROOT / "build/world-map-lighting/startup-trace.json"
        trace = {"finding": "The first normal director tick applies Blue chapter 31's hero/scene setup. Before the tick, the shared map still contains he725 BlackMainHero-1 at tile(26,82); the tick selects he728 BlueMainHero-1, then the authored walk and two non-question lines lead to Mirabel at(105,15). The chapter UI also supplies the campaign parent, enabling PrevCampaign/progress.",
                 "capture_requirement": "Wait for the native startup queue, actions, movement and camera to settle; acknowledge logged non-question introduction lines only. Questions, encounters, outcomes and timeouts remain explicit incomplete gameplay states.",
                 "interlude_checkpoint": "EL2 White row0, maps/e2mission50, ends by advancing chapters and never yields ordinary player control. It is captured at the actual unacknowledged MV_M50_S02_P04_MW_WHITELORD_51 line, with the original Text command still queued and the native checkpoint camera recorded.",
                 "prebattle_checkpoints": "EL1 mission171/172/271/272 open a free spell lab followed directly by two White Lord battles. They are captured with the actual shop still open, no draft purchases, and both ordered native opponents still queued. No shop is closed and no combat choice is invented.",
                 "checkpoint_requirement": "Both checkpoint types require exact per-capture identity, native state and startup JSON hash; these images never count as playable coverage."}
        if trace_path.is_file():
            trace.update({"path": str(trace_path), "sha256": sha256(trace_path)})
        return {"schema_version": 1, "generated_utc": datetime.now(timezone.utc).isoformat(),
                "status": "pass" if not self.errors and all_verified and input_unchanged and run_is_final else "incomplete_or_failed",
                "run_status": self.run_status,
                "run_status_evidence": {"path": str(self.run_status_path), "sha256": sha256(self.run_status_path)} if self.run_status_path else None,
                "visual_review_policy": {"policy": self.review_policy,
                                         "evidence": {"path": str(self.plan_path), "sha256": sha256(self.plan_path)}} if self.review_policy else None,
                "performance_assessment": self.performance_assessment or None,
                "representative_gallery": self.plan.get("representative_gallery"),
                "related_checks": self.plan.get("related_checks", []),
                "report_generator": {"path": str(Path(__file__).resolve()), "sha256": self.report_generator_hash},
                "source_compatibility": {"path": str(self.compatibility_path), "sha256": sha256(self.compatibility_path),
                                         "validated": self.compatibility_valid, "manifest": self.compatibility} if self.compatibility_path else None,
                "input": {"path": str(self.input), "sha256": self.input_hash, "unchanged_since_read": input_unchanged,
                          "updated_utc": self.data.get("updated_utc")},
                "catalog": {"path": str(self.catalog_path), "sha256": sha256(self.catalog_path), "totals": self.catalog.get("totals", {})},
                "appearance_coverage": {"authored_catalog_variants": self.catalog.get("totals", {}).get("appearance_variants"),
                                        "authored_note": "Raw installed-map object variants before native scripts and gameplay. This count does not include every later ship, wreck, shape-change or summoned appearance.",
                                        "runtime_observed_model_texture_forms": len(runtime_forms), "runtime_forms": list(runtime_forms.values()),
                                        "runtime_note": "Actual post-startup projected placement anchors recorded at capture focuses. Model + primary texture only: secondary textures, wave identities, visibility through occluders and every mesh part are not reported by this telemetry. This is supplementary evidence, not an exhaustive runtime-variant denominator.",
                                        "observed_ship_or_wreck_forms": ship_forms},
                "coverage": {"installed_native_maps": len(self.maps), "catalog_points": len(self.catalog_points),
                             "maps_with_any_png": len({key[0] for key in all_covered}), "points_with_any_png": len(covered),
                             "potential_runtime_openings": len(self.maps), "runtime_openings_required": self.include_opening,
                             "runtime_openings_with_any_png": len(supplemental),
                             "runtime_openings_complete": sum(p["complete"] for p in self.pairs if p["supplemental"]),
                             "runtime_openings_production_clamped": sum(p["complete"] and p["supplemental_camera_qualification"] is not None for p in self.pairs if p["supplemental"]),
                             "runtime_openings_playable": sum(p["complete"] and p["playable_world_for_every_image"] for p in self.pairs if p["supplemental"]),
                             "runtime_openings_interlude_checkpoints": sum(p["complete"] and p["interlude_checkpoint_for_every_image"] for p in self.pairs if p["supplemental"]),
                             "runtime_openings_prebattle_checkpoints": sum(p["complete"] and p["prebattle_checkpoint_for_every_image"] for p in self.pairs if p["supplemental"]),
                             "manifest_records": len(self.images), "decoded_pngs": len(present),
                             "scoped_maps": len({key[0] for key in self.scoped_points}), "scoped_points": len(self.scoped_points),
                             "scoped_expected_playable_points": sum(key[0] != INTERLUDE_MAP and key[0] not in PREBATTLE_MAPS for key in self.scoped_points),
                             "scoped_expected_interlude_points": sum(key[0] == INTERLUDE_MAP for key in self.scoped_points),
                             "scoped_expected_prebattle_points": sum(key[0] in PREBATTLE_MAPS for key in self.scoped_points),
                             "scoped_expected_images": len(self.scoped_points) * len(self.modes) * len(self.phases),
                             "scoped_present_images": sum(p["present_images"] for p in self.pairs),
                             "scoped_complete_points": sum(p["complete"] for p in self.pairs),
                             "scoped_camera_verified_points": sum(p["same_camera_per_capture"] is True for p in self.pairs),
                             "scoped_playable_world_points": sum(p["complete"] and p["playable_world_for_every_image"] for p in self.pairs),
                             "scoped_interlude_checkpoint_points": sum(p["complete"] and p["interlude_checkpoint_for_every_image"] for p in self.pairs),
                             "scoped_prebattle_checkpoint_points": sum(p["complete"] and p["prebattle_checkpoint_for_every_image"] for p in self.pairs),
                             "scoped_verified_initial_world_points": sum(p["complete"] and p["initial_world_for_every_image"] for p in self.pairs),
                             "scoped_missing_images": sum(len(p["missing"]) for p in self.pairs)},
                "scope": {"maps": sorted(self.only) if self.only else "all_catalog_maps", "points": sorted(self.point_filter) if self.point_filter else "all_catalog_points", "include_runtime_opening": self.include_opening, "modes": self.modes, "phases": self.phases, "require_clean_pt": self.require_clean_pt, "require_current_reflections": self.require_current_reflections},
                "method": self.data.get("method", ""), "settings": self.data.get("settings", {}),
                "startup_trace_evidence": trace,
                "supplemental_camera_qualifications": [qualification for key, qualification in self.camera_qualifications.items() if key in self.scoped_points],
                "limitations": ["Image hashes and metadata are checked; visual approval is separate and is not inferred.",
                                "The catalog samples representative focuses; it does not prove every object is visible.",
                                "Projected object anchors do not prove depth visibility or that every model part is inside the frame.",
                                "Initial native scenario state only; reused physical-map script alternatives and later progression are not covered unless separately captured.",
                                "Ordinary fog is revealed by this runner. Remembered-fog and hidden-object behavior need separate captures.",
                                "Shared point camera metadata cannot verify individual frames; absent per-capture telemetry is marked unreported.",
                                "Explicitly qualified supplemental views use the exact production map-bounds clamp, proven against installed XML dimensions and captured source hashes. Requested and actual targets are retained; they do not claim exact authored-opening camera coverage.",
                                "Shader TIME can animate between captures; no automatic pixel-difference quality verdict is made.",
                                "Legacy captures without water-mirror telemetry do not prove the reflected camera followed the focused main view. Corrected final acceptance requires --require-current-reflections.",
                                "Current source hashes are provenance information, not a requirement that historical captures match today's files."],
                "source_versions": self.sources, "current_source_sha256": current_sources,
                "checks": {"errors": self.errors, "warnings": self.warnings,
                           "current_reflections_required": self.require_current_reflections,
                           "current_reflection_verified_images": sum(row["current_reflection_verified"] for row in self.images),
                           "reflection_telemetry_unreported_images": [row["id"] for row in self.images if row["water_reflection"] is None],
                           "reflection_invalid_images": [{"id": row["id"], "reasons": row["reflection_errors"]} for row in self.images if row["water_reflection"] is not None and row["reflection_errors"]],
                           "clean_pt_required": self.require_clean_pt,
                           "pt_diagnostic_sample_counts": dict(Counter(row["pt_limits_sample"] for row in self.images if row["mode"] == "pt")),
                           "pt_unclean_images": [{"id": row["id"], "reasons": row["pt_clean_errors"]} for row in self.images if row["mode"] == "pt" and row["pt_clean_errors"]],
                           "pt_reported_fallback_images": [row["id"] for row in self.images if row["pt_active"] and
                                                       (row["pt_limits"].get("textures", {}).get("active_without_layer", 0) or
                                                        row["pt_limits"].get("textures", {}).get("active_fallback_bindings", 0))],
                           "pt_geometry_fallback_images": [row["id"] for row in self.images if row["pt_active"] and row["pt_limits"].get("skipped", 0)],
                           "startup_status_counts": dict(Counter(row["startup_status"] for row in self.images)),
                           "unverified_gameplay_images": [row["id"] for row in self.images if not row["initial_world_verified"]],
                           "verified_interlude_images": [row["id"] for row in self.images if row["interlude_checkpoint_verified"]],
                           "verified_prebattle_images": [row["id"] for row in self.images if row["prebattle_checkpoint_verified"]],
                           "unverified_initial_world_images": [row["id"] for row in self.images if not row["initial_world_verified"]],
                           "per_capture_camera_reported": sum(bool(row["camera_signature"]) for row in self.images),
                           "per_capture_camera_unreported": sum(not row["camera_signature"] for row in self.images)},
                "maps": by_map, "points": self.pairs, "images": self.images, "sheets": self.sheets}

    def make_html(self, summary):
        esc = html.escape
        coverage = summary["coverage"]
        body = ["<!doctype html><html lang='en'><meta charset='utf-8'><meta name='viewport' content='width=device-width,initial-scale=1'>",
                "<title>World map lighting review</title><style>body{margin:0;background:#14171d;color:#eef2fa;font:15px system-ui}header{padding:22px;position:sticky;top:0;background:#14171df5;z-index:2;border-bottom:1px solid #3b4352}h1{font-size:23px;margin:0 0 8px}p{line-height:1.5}a{color:#a7cdff}input,select{background:#252b36;color:white;border:1px solid #596375;padding:8px;margin:3px}main{padding:18px}section{margin-bottom:28px;padding-top:10px;border-top:1px solid #434c5d}.point{margin:20px 0}.grid{display:grid;grid-template-columns:repeat(3,400px);gap:8px;max-width:100%;overflow:auto}.cell{width:400px;background:#232934}.cell img{display:block;width:400px;height:250px;object-fit:contain}.caption{padding:5px 8px;font-size:13px}.missing{height:250px;display:grid;place-items:center;color:#ffb397}.muted{color:#b5c0d0}.bad{color:#ffb397}.pill{padding:3px 6px;border:1px solid #596375;border-radius:4px}summary{cursor:pointer}details{margin:10px 0}pre{white-space:pre-wrap;word-break:break-word}small{color:#b5c0d0}.hidden{display:none!important}</style>",
                "<header><h1>World map lighting review</h1>",
                f"<div>{coverage['maps_with_any_png']} / {coverage['installed_native_maps']} maps and {coverage['points_with_any_png']} / {coverage['catalog_points']} catalog points have PNGs. Requested scope: {coverage['scoped_complete_points']} / {coverage['scoped_points']} complete points; {coverage['scoped_missing_images']} missing images.</div>",
                f"<div class='muted'>Supplemental opening/checkpoint views: {coverage['runtime_openings_with_any_png']} / {coverage['potential_runtime_openings']} possible maps; kept separate from the catalog denominator.</div>",
                f"<div class='muted'>Current native water-mirror proof: {summary['checks']['current_reflection_verified_images']} / {coverage['decoded_pngs']} images. Legacy captures without telemetry do not establish reflection-camera fidelity.</div>",
                f"<div class='muted'>{len(self.errors)} integrity errors; {len(self.sources)} recorded source version(s). {len(summary['checks']['pt_reported_fallback_images'])} PT records report texture fallback; {len(summary['checks']['pt_geometry_fallback_images'])} report geometry fallback. Periodic budget samples may lag their PNG. No automatic visual pass.</div>",
                "<div class='muted'>Fresh, zero-fallback PT diagnostics are required for every requested PT image.</div>" if self.require_clean_pt else "",
                f"<div class='muted'>Verified playable startup: {coverage['scoped_playable_world_points']} / {coverage['scoped_expected_playable_points']} points. Authored interlude: {coverage['scoped_interlude_checkpoint_points']} / {coverage['scoped_expected_interlude_points']}. Authored prebattle lab: {coverage['scoped_prebattle_checkpoint_points']} / {coverage['scoped_expected_prebattle_points']}. Earlier pre-first-step images remain unverified.</div>",
                "<input id='search' placeholder='Filter by map, title or point' size='40'><select id='mode'><option value=''>Both renderers</option><option>raster</option><option>pt</option></select><select id='phase'><option value=''>All phases</option>" + "".join(f"<option>{phase}</option>" for phase in self.phases) + "</select>",
                "<a href='summary.json'>Coverage and image hashes</a> · <a href='checks.json'>Integrity checks</a></header><main>",
                ("<p class='muted'>Exact capture-harness revisions were reviewed; all production source hashes remain identical. <a href='" + href(self.compatibility_path, self.out) + "'>Compatibility audit</a>.</p>") if self.compatibility_valid else "",
                "<p class='bad'>Run status: " + esc(str(self.run_status.get("status", "unreported"))) + ". " + esc(str(self.run_status.get("reason", ""))) + "</p>" if self.run_status.get("status") not in ("unreported", "complete", "verified_complete") else "",
                "<p class='muted'>Unmodified source pixels, resized only. Click an image for the full capture. Fog is revealed; campaign scripts run to their initial pause. Missing images and absent telemetry remain explicit. Later scenario states and remembered fog need separate coverage.</p>"]
        if self.plan.get("scope_summary"):
            body.append("<p>" + esc(self.plan["scope_summary"]) + "</p>")
        if self.review_policy:
            policy_status = self.review_policy.get("current_status", "unreported")
            if str(policy_status).startswith("accepted") and summary["status"] != "pass":
                policy_status = "visual_review_recorded_but_technical_verification_incomplete"
            body.append("<section><h2>Visual assessment: " + esc(str(policy_status).replace("_", " ")) + "</h2>")
            body.append("<p>Visual limits are separate from the strict technical result. They do not waive missing images, invalid camera/startup evidence, PT capacity failures, or stale reflections.</p>")
            body.append("<ul>" + "".join("<li>" + esc(str(note)) + "</li>" for note in self.review_policy.get("documented_limits", [])) + "</ul></section>")
        if self.performance_assessment:
            performance = self.performance_assessment
            body.append("<section id='pt-performance'><h2>Measured PT performance</h2><table style='border-collapse:collapse;text-align:left'><thead><tr><th style='padding:8px'>Scenario</th><th style='padding:8px'>Mean FPS (round range)</th><th style='padding:8px'>Mean frame time</th><th style='padding:8px'>Evidence</th></tr></thead><tbody>")
            for row in performance.get("rows", []):
                fps = "–".join(f"{value:.1f}" for value in row["fps_range"])
                frame = "–".join(f"{value:.1f}" for value in row["frame_ms_range"])
                raw_link = href(Path(row["raw_evidence"]["path"]), self.out)
                body.append("<tr style='border-top:1px solid #434c5d'><td style='padding:8px'>" + esc(row["label"]) + "</td><td style='padding:8px'>" + fps + "</td><td style='padding:8px'>" + frame + " ms</td><td style='padding:8px'><a href='" + raw_link + "'>Raw windows</a></td></tr>")
            body.append("</tbody></table><ul>" + "".join("<li>" + esc(str(note)) + "</li>" for note in performance.get("notes", [])) + "</ul>")
            evidence_link = href(Path(performance["evidence"]["path"]), self.out)
            memory_link = href(Path(performance["earlier_memory_plot"]["path"]), self.out)
            memory_raw = href(Path(performance["earlier_memory_plot"]["raw_evidence"]["path"]), self.out)
            body.append("<p><a href='" + evidence_link + "'>Performance summary and source hashes</a> · <a href='" + memory_link + "'>Earlier snow memory plot (previous source)</a> · <a href='" + memory_raw + "'>Earlier soak evidence</a></p></section>")
        if self.plan.get("related_checks"):
            body.append("<section id='related-checks'><h2>Related lighting checks</h2><ul>" + "".join("<li><a href='" + href(Path(item["path"]), self.out) + "'>" + esc(item["title"]) + "</a> — " + esc(item["scope"]) + "</li>" for item in self.plan["related_checks"]) + "</ul></section>")
        cases = self.plan.get("representative_gallery", {}).get("cases", [])
        if cases:
            body.append("<section id='representative-scenes'><h2>Representative scenes</h2><p>Choose a scene and renderer. These sampled comparisons use unchanged capture pixels; click any image for full resolution. The exhaustive searchable gallery follows below.</p>")
            body.append("<select id='representative-case'>" + "".join("<option value='" + esc(case["id"], quote=True) + "'>" + esc(case["title"]) + "</option>" for case in cases) + "</select><select id='representative-mode'><option value='pt'>PT</option><option value='raster'>Raster</option></select>")
            for case in cases:
                body.append("<div class='representative-case' data-case='" + esc(case["id"], quote=True) + "'><p>" + esc(case["note"]) + "</p>")
                for mode in ("pt", "raster"):
                    body.append("<div class='representative-mode grid' data-mode='" + mode + "'>")
                    for phase in PHASES:
                        shot = self.shots.get((case["map_key"], case["point_id"], mode, phase))
                        body.append("<div style='width:400px;background:#232934'><div class='caption'>" + mode.upper() + " / " + phase + "</div>")
                        if shot and shot.get("thumbnail"):
                            body.append("<a href='" + href(shot["path"], self.out) + "'><img style='display:block;width:400px;height:250px;object-fit:contain' loading='lazy' src='" + href(shot["thumbnail"], self.out) + "' alt='" + esc(shot["id"], quote=True) + "'></a>")
                        else:
                            body.append("<div class='missing'>CAPTURE PENDING IN THIS REPORT</div>")
                        body.append("</div>")
                    body.append("</div>")
                body.append("</div>")
            body.append("</section>")
        pairs_by_map = defaultdict(list)
        for pair in self.pairs:
            pairs_by_map[pair["map_key"]].append(pair)
        for key, pairs in pairs_by_map.items():
            metadata = self.maps[key]
            title = str(metadata.get("title", ""))
            captured = [pair for pair in pairs if pair["present_images"]]
            pending = [pair for pair in pairs if not pair["present_images"]]
            text = " ".join([key, title] + [pair["point_id"] for pair in pairs]).lower()
            body.append(f"<section class='map' data-search='{esc(text, quote=True)}'><h2>{esc(key)} — {esc(title)}</h2>")
            links = [f"<a href='{href(sheet['path'], self.out)}'>{sheet['kind']} sheet {sheet['page']}</a>" for sheet in self.sheets if sheet["map_key"] == key]
            body.append("<div>" + " · ".join(links) + "</div>")
            if metadata.get("scenario_warning"):
                body.append("<p class='bad'>" + esc(metadata["scenario_warning"]) + "</p>")
            runtime = self.data.get("maps", {}).get(key, {})
            startup = runtime.get("startup", {})
            startup_status = str(startup.get("status", "unreported — gameplay initialization is unverified"))
            verified_interlude = any(pair["interlude_checkpoint_for_every_image"] for pair in pairs)
            verified_prebattle = any(pair["prebattle_checkpoint_for_every_image"] for pair in pairs)
            label = "authored interlude checkpoint — not playable" if verified_interlude else ("authored prebattle spell-lab checkpoint — not playable" if verified_prebattle else startup_status)
            body.append("<p class='" + ("muted" if startup_status == "ready" or verified_interlude or verified_prebattle else "bad") + "'>Native startup: " + esc(label) + ". Per-image status is checked independently.</p>")
            for pair in captured:
                point = pair["planned"]
                point_label = pair["point_id"] + (" — authored interlude checkpoint" if point.get("role") == INTERLUDE_STATUS else (" — authored prebattle checkpoint" if point.get("role") == PREBATTLE_STATUS else ""))
                qualification = pair["supplemental_camera_qualification"]
                if qualification:
                    point_label += " — production-clamped opening"
                body.append(f"<article class='point'><h3>{esc(point_label)} <small>{esc(str(point['world_target']))}</small></h3>")
                reasons = ("Requested target " + str(qualification["requested_target"]) + "; actual target " + str(qualification["actual_target"]) + ". " + qualification["qualification"]) if qualification else " · ".join(point.get("reasons", []))
                body.append("<p class='muted'>" + esc(reasons) + "</p><div class='grid'>")
                for mode in self.modes:
                    for phase in self.phases:
                        shot = self.shots.get((key, pair["point_id"], mode, phase))
                        body.append(f"<div class='cell' data-mode='{mode}' data-phase='{phase}'><div class='caption'>{mode.upper()} / {phase}</div>")
                        if shot and shot.get("thumbnail"):
                            body.append(f"<a href='{href(shot['path'], self.out)}'><img loading='lazy' src='{href(shot['thumbnail'], self.out)}' alt='{esc(shot['id'])}'></a>")
                            body.append(f"<div class='caption muted'>ambient {shot['ambient_energy']} · gain {shot['gain']} · lamps {shot['lights_count']}</div>")
                            if shot["interlude_checkpoint_verified"]:
                                body.append("<div class='caption muted'>Verified authored interlude; not a playable state.</div>")
                            elif shot["prebattle_checkpoint_verified"]:
                                body.append("<div class='caption muted'>Verified authored prebattle lab; not a playable state.</div>")
                            elif shot["startup_status"] != "ready":
                                body.append("<div class='caption bad'>Gameplay startup: " + esc(shot["startup_status"]) + "</div>")
                            if shot["errors"]:
                                body.append("<div class='caption bad'>" + esc("; ".join(shot["errors"])) + "</div>")
                        else:
                            body.append("<div class='missing'>MISSING CAPTURE</div>")
                        body.append("</div>")
                body.append("</div><details><summary>Capture provenance and planned coverage</summary><pre>" + esc(json.dumps({key: value for key, value in pair.items() if key != "planned"}, indent=2, ensure_ascii=False)) + "</pre></details></article>")
            if pending:
                body.append(f"<details {'open' if not captured else ''}><summary>{len(pending)} catalog point(s) have no requested PNGs</summary><ul>")
                body.extend("<li>" + esc(pair["point_id"] + " — " + str(pair["planned"]["world_target"]) + " — " + "; ".join(pair["planned"].get("reasons", []))) + "</li>" for pair in pending)
                body.append("</ul></details>")
            body.append("</section>")
        body.append("</main><script>const apply=()=>{const q=document.querySelector('#search').value.toLowerCase(),m=document.querySelector('#mode').value,p=document.querySelector('#phase').value;document.querySelectorAll('.map').forEach(e=>e.classList.toggle('hidden',!e.dataset.search.includes(q)));document.querySelectorAll('.cell').forEach(e=>e.classList.toggle('hidden',(m&&e.dataset.mode!==m)||(p&&e.dataset.phase!==p)));};document.querySelectorAll('input,select').forEach(e=>e.addEventListener('input',apply));const representative=()=>{const c=document.querySelector('#representative-case'),m=document.querySelector('#representative-mode');if(!c||!m)return;document.querySelectorAll('.representative-case').forEach(e=>e.classList.toggle('hidden',e.dataset.case!==c.value));document.querySelectorAll('.representative-mode').forEach(e=>e.classList.toggle('hidden',e.dataset.mode!==m.value));};document.querySelectorAll('#representative-case,#representative-mode').forEach(e=>e.addEventListener('input',representative));representative();</script></html>")
        (self.out / "index.html").write_text("\n".join(body), encoding="utf-8")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder")
    parser.add_argument("--catalog")
    parser.add_argument("--out")
    parser.add_argument("--only", default="", help="Comma-separated catalog map keys")
    parser.add_argument("--points", default="", help="Comma-separated catalog point IDs")
    parser.add_argument("--modes", default=",".join(MODES))
    parser.add_argument("--phases", default=",".join(PHASES))
    parser.add_argument("--include-opening", action="store_true", help="Require each selected map's supplemental runtime-opening point")
    parser.add_argument("--strict", action="store_true")
    parser.add_argument("--require-clean-pt", action="store_true", help="Require fresh post-draw PT diagnostics and zero current texture/geometry fallback")
    parser.add_argument("--require-current-reflections", action="store_true", help="Require per-image native mirror transform, lens, activation and viewport proof")
    args = parser.parse_args()
    for value, known, label in ((args.modes, MODES, "modes"), (args.phases, PHASES, "phases")):
        parts = value.split(",")
        if any(part not in known for part in parts) or len(set(parts)) != len(parts):
            parser.error("Invalid " + label)
    if args.require_clean_pt and "pt" not in args.modes.split(","):
        parser.error("--require-clean-pt needs the pt mode in the requested scope")
    report = Report(args)
    report.audit()
    report.make_sheets()
    summary = report.summary()
    write_json(report.out / "summary.json", summary)
    write_json(report.out / "checks.json", summary["checks"])
    report.make_html(summary)
    print(json.dumps({"status": summary["status"], "coverage": summary["coverage"],
                      "errors": len(report.errors), "sheets": len(report.sheets), "gallery": str(report.out / "index.html")}, indent=2))
    return 1 if args.strict and summary["status"] != "pass" else 0


if __name__ == "__main__":
    raise SystemExit(main())
