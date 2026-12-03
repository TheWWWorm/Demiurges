"""CPU-only conservative sky mask candidates from original decoded arena atlases.

No renderer, source-image modification, or production-file writes. Coordinates
are decoded-image/Godot V=0 at row zero. The same mask can be sampled by original
atlas UV on the ring and its scrolling cloud layers.
"""
import hashlib
import json
import argparse
from collections import deque
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

WORKSPACE = next(p for p in Path(__file__).resolve().parents if (p/"game/project.godot").exists())
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("--out", type=Path, default=WORKSPACE/"build/duel-sky-phase-research")
parser.add_argument("--audit", type=Path, default=WORKSPACE/"build/night-lighting-full-arena")
parser.add_argument("--feather-pixels", type=int, default=12, help="Inward-only source-pixel colour transition; small sky holes use shorter ramps")
parser.add_argument("--overlay-feather-pixels", type=int, default=3, help="Shorter inward ramp beside authored or raised silhouettes; zero keeps the general ramp")
args = parser.parse_args()
if not 0 <= args.feather_pixels <= 32 or not 0 <= args.overlay_feather_pixels <= args.feather_pixels:
    parser.error("Feather radius must be0..32; overlay radius must be0..general radius")
ROOT = args.out
AUDIT = args.audit
SOURCES = json.loads((AUDIT / "independent-inventory.json").read_text())["textures"]
CATALOG = json.loads((AUDIT / "manifest.json").read_text())["arenas"]
OUT = ROOT / "masks"
OUT.mkdir(parents=True,exist_ok=True)
try:
    FONT = ImageFont.truetype("C:/Windows/Fonts/arial.ttf", 18)
except OSError:
    try:
        FONT = ImageFont.truetype("DejaVuSans.ttf", 18)
    except OSError:
        FONT = ImageFont.load_default()

# Native image rectangles sampled by section 0..3 around the ring. Rectangle
# endpoints are inclusive. Three panels reverse both axes; section1 is rotated
# and reverses its native vertical axis along the ring (j0 is native y1016).
RECTS = [(8, 4, 678, 335), (686, 346, 1017, 1016),
         (8, 685, 678, 1016), (8, 345, 678, 676)]

# Lower-height guard = conservative bound on terrain not in the overlay.
# It is paired with original sky colour/texture evidence, never used alone.
RECIPES = {
    "Black.001": dict(kind="neutral", lower=.18, tolerance=34, feather=10),
    "Black.002": dict(kind="neutral", lower=.18, tolerance=34, feather=10),
    "Blue.001": dict(kind="blue_pale", lower=.10, tolerance=14, feather=6),
    "Blue.002": dict(kind="blue_wisps", lower=.16, tolerance=42, feather=12),
    "Fort.001": dict(kind="neutral", lower=.20, tolerance=34, feather=10),
    "Green.001": dict(kind="forest_clear", lower=.35, tolerance=45, feather=12),
    "Green.002": dict(kind="forest_blue", lower=.28, tolerance=70, feather=18),
    "Red.001": dict(kind="blue", lower=.10, tolerance=22, feather=8),
    "Red.002": dict(kind="blue", lower=.10, tolerance=22, feather=8),
    "Ship.001": dict(kind="blue_pale", lower=.08, tolerance=34, feather=10),
    "ChaotsCity.001": dict(kind="warm", lower=.15, tolerance=22, feather=8),
    "SynthetsCity.001": dict(kind="blue", lower=.15, tolerance=24, feather=8),
    "VitalsCity.001": dict(kind="forest_mist", lower=.28, tolerance=0, feather=0),
}

# Reviewed skyline guards, in (within-section u, ring h). These protect the
# pale snow peaks that resemble sky chroma. They are conservative by about
# one to three source pixels and feather only toward the sky side.
SKYLINES = {
    "Fort.001": {
        # Only the pale distant snow ridge needs this extra guard. Near dark
        # cliffs and trees use their exact authored alpha/chroma silhouettes;
        # duplicating those with a coarse polygon would leave a bright rim.
        0: [(0,.20),(.40,.20),(.43,.36),(.49,.425),(.525,.485),(.55,.455),(.57,.415),(.60,.39),(.64,.38),(.67,.36),(.70,.20),(1,.20)],
        1: [(0,.20),(.09,.20),(.12,.57),(.16,.58),(.19,.585),(.22,.62),(.25,.67),(.27,.69),(.30,.645),(.33,.61),(.35,.20),(1,.20)],
    },
    "Blue.002": {
        2: [(0,.18),(.04,.20),(.08,.19),(.12,.17),(.18,.18),(.24,.16),(.29,.19),(.33,.22),(.38,.21),(.405,.235),(.44,.19),(.48,.20),(.52,.17),(.56,.18),(.60,.15),(.65,.18),(.70,.17),(.74,.18),(.78,.17),(.84,.18),(.89,.20),(.94,.18),(1,.18)],
        3: [(0,.19),(.06,.22),(.10,.20),(.15,.19),(.20,.18),(.25,.18),(.30,.20),(.36,.17),(.43,.17),(.49,.16),(.55,.18),(.61,.19),(.68,.19),(.74,.18),(.80,.20),(.84,.22),(.90,.19),(.95,.19),(1,.18)],
    },
}


def load(edition, name):
    key = edition + ":" + name.lower().replace("\\", "/")
    return Image.open(SOURCES[key]["file"]).convert("RGBA"), SOURCES[key]


def unroll(image):
    source = np.asarray(image)
    panels = []
    for i, (x0, y0, x1, y1) in enumerate(RECTS):
        part = source[y0:y1+1, x0:x1+1]
        part = part.transpose(1, 0, *range(2, part.ndim))[:, ::-1] if i == 1 else part[::-1, ::-1]
        panels.append(part)
    return np.concatenate(panels, axis=1)


def reroll(panorama, size=(1024, 1024)):
    result = np.zeros(size[::-1], dtype=np.uint8)
    for i, (x0, y0, x1, y1) in enumerate(RECTS):
        part = panorama[:, i*671:(i+1)*671]
        part = part[:, ::-1].T if i == 1 else part[::-1, ::-1]
        # Original vertices sample exactly on the pixel-coordinate boundary.
        # Repeat each panel edge into two pixels of its packing gutter so
        # bilinear filtering cannot create a thin ungraded panel seam.
        result[y0-2:y1+3, x0-2:x1+3] = np.pad(part, 2, mode="edge")
    return result


def smooth(a, b, x):
    t = np.clip((x-a)/(b-a), 0, 1)
    return t*t*(3-2*t)


def eligibility(rgb, kind):
    r, g, b = [rgb[..., i] for i in range(3)]
    if kind == "neutral":
        return (np.minimum(np.minimum(r, g), b) > 80) & (np.maximum(np.maximum(r, g), b) - np.minimum(np.minimum(r, g), b) < 70)
    if kind == "blue_pale":
        return (b-r > 8) & (g-r > 3) & (b > 132)
    if kind == "blue":
        return (b-r > 8) & (b-g > -5)
    if kind == "blue_wisps":
        return (b-r > -8) & (b-g > -8)
    if kind == "forest_clear":
        return (b > 175) & (g > 175) & (r > 140) & (b-g > -8) & (b-r > -7)
    if kind == "forest_blue":
        return (b-r > 10) & (g-r > 5) & (b-g > 4) & (b > 57)
    if kind == "warm":
        return (r > 130) & (g > 100) & (b > 88)
    if kind == "forest_mist":
        return (b-r > -20) & (g-b < 29) & (g-r < 32)
    raise ValueError(kind)


def modal_reference(rgb, eligible):
    result = np.zeros((rgb.shape[0], 3), dtype=np.float64)
    found = []
    for row in range(rgb.shape[0]):
        samples = rgb[row][eligible[row]]
        if len(samples) < 4:
            continue
        quant = (samples // 8).astype(np.int32)
        keys = quant[:, 0]*1024 + quant[:, 1]*32 + quant[:, 2]
        values, count = np.unique(keys, return_counts=True)
        key = values[np.argmax(count)]
        selected = samples[keys == key]
        result[row] = selected.mean(axis=0)
        found.append(row)
    if not found:
        raise ValueError("No sky reference samples")
    for channel in range(3):
        result[:, channel] = np.interp(np.arange(len(result)), found, result[found, channel])
    return result


def open_sky_components(mask):
    """Discard isolated blue/white mountain details below the open skyline.

    Only used for cliff panoramas whose visible sky is connected to the top.
    Forest/branch holes and mist are deliberately not subject to this rule.
    """
    source = np.asarray(mask) >= 128
    rows, columns = source.shape
    reached = np.zeros(source.shape, dtype=bool)
    queue = deque()
    for x in np.flatnonzero(source[0]):
        reached[0,x] = True
        queue.append((0,int(x)))
    while queue:
        y,x = queue.popleft()
        for ny,nx in ((y-1,x),(y+1,x),(y,x-1),(y,x+1)):
            if 0 <= ny < rows and 0 <= nx < columns and source[ny,nx] and not reached[ny,nx]:
                reached[ny,nx] = True
                queue.append((ny,nx))
    # Keep the original fractional edge of every retained component.
    edge = Image.fromarray(reached.astype(np.uint8)*255).filter(ImageFilter.MaxFilter(5))
    return Image.fromarray(np.minimum(np.asarray(mask),np.asarray(edge)))


def inward_feather(mask, radius, overlay_alpha=None, overlay_radius=0):
    """Feather only existing permission; protected texels stay exactly zero.

    The distance is capped Chebyshev distance in source pixels. A local maximum
    shortens the ramp in small disconnected canopy holes; a fixed erosion would
    erase them. Large clear regions get the requested full12-pixel transition.
    """
    if radius <= 0:
        return mask, {"radius":0}
    original = np.asarray(mask).astype(np.uint8)
    live = Image.fromarray((original > 0).astype(np.uint8)*255)
    distance = np.zeros(original.shape, dtype=np.uint8)
    for _ in range(radius):
        distance += (np.asarray(live) > 0).astype(np.uint8)
        live = live.filter(ImageFilter.MinFilter(3))
    local_peak = np.asarray(Image.fromarray(distance).filter(ImageFilter.MaxFilter(radius*2+1)))
    denominator = np.maximum(local_peak,1).astype(float)
    factor = smooth(0,denominator,distance.astype(float))
    softened = np.minimum(original,np.round(original.astype(float)*factor).astype(np.uint8))
    overlay_changed = 0
    semantic_changed = 0
    if 0 < overlay_radius < radius:
        # Native foreground alpha already gives the exact building/tree edge.
        # A long sky-only ramp there creates a visible collar of daytime blue.
        # Keep the long ramp for inferred distant terrain, and use3px beside
        # authored silhouettes. Permission remains inward-only, including all
        # texels which the long ramp rounded to zero.
        short_distance = np.minimum(distance,overlay_radius)
        short_peak = np.asarray(Image.fromarray(short_distance).filter(ImageFilter.MaxFilter(overlay_radius*2+1)))
        short_factor = smooth(0,np.maximum(short_peak,1).astype(float),short_distance.astype(float))
        short_mask = np.minimum(original,np.round(original.astype(float)*short_factor).astype(np.uint8))
        near_opaque = np.zeros(original.shape,dtype=bool)
        if overlay_alpha is not None:
            opaque = Image.fromarray((overlay_alpha>=.10).astype(np.uint8)*255)
            near_opaque = np.asarray(opaque.filter(ImageFilter.MaxFilter(radius*2+1))) > 0
        # Raised mountain/canopy silhouettes need thin AA as well. Keep the
        # wide haze ramp only in the lowest horizontal horizon zone; this
        # chooses transition width, never which texels count as sky.
        height = np.linspace(1,0,original.shape[0])[:,None]
        detail_weight = np.maximum(near_opaque.astype(float),smooth(.16,.24,height))
        raised = softened + np.round((np.maximum(softened,short_mask).astype(float)-softened)*detail_weight).astype(np.uint8)
        improved = np.where(softened>0,raised,softened)
        overlay_changed = int(np.count_nonzero((improved>softened)&near_opaque))
        semantic_changed = int(np.count_nonzero((improved>softened)&~near_opaque))
        softened = improved
    assert np.all(softened[original==0]==0) and np.all(softened<=original)
    return Image.fromarray(softened), {"radius":radius,"metric":"capped Chebyshev distance, local-radius adaptation",
        "weighted_coverage_retained":float(softened.sum()/max(original.sum(),1)),
        "nonzero_pixels_retained":float(np.count_nonzero(softened)/max(np.count_nonzero(original),1)),
        "small_region_pixels_with_shorter_ramp":int(np.count_nonzero((distance>0)&(local_peak<radius))),
        "authored_overlay_radius":overlay_radius,"authored_overlay_edge_texels_adjusted":overlay_changed,
        "raised_silhouette_edge_texels_adjusted":semantic_changed,"wide_haze_ramp_height":[.16,.24],
        "permission_expansion_pixels":0}


records = []
review = []
scene_to_mask = {}
for scene in [a for a in CATALOG if a["edition"] == "el2"]:
    base, source = load("el2", scene["background"])
    # Ether has a 32x32 base. All controls get exact zero masks at native size.
    if not scene["outdoor"]:
        native = Image.new("L", base.size, 0)
        details = {"kind": "control_zero", "protected": "enclosed hall or Ether plane"}
        rgb = None
    else:
        recipe = RECIPES[scene["scene"]]
        rgb = unroll(base)[..., :3].astype(float)
        height = np.linspace(1, 0, rgb.shape[0])[:, None]
        allowed = eligibility(rgb, recipe["kind"])
        if recipe["kind"] == "forest_mist":
            # Baked pale mist may contain faint distant trunks; it is allowed
            # atmospheric colour, while saturated foliage and low masonry stay
            # protected. No pixel is selected only because it is high in frame.
            luma = rgb @ np.array([.2126, .7152, .0722])
            chroma = rgb.max(axis=2) - rgb.min(axis=2)
            confidence = smooth(145, 180, luma) * (1-smooth(24, 42, chroma))
            reference = None
        else:
            reference = modal_reference(rgb, allowed & (height > recipe["lower"]))
            distance = np.sqrt(np.mean((rgb-reference[:, None, :])**2, axis=2))
            confidence = 1-smooth(recipe["tolerance"]-recipe["feather"], recipe["tolerance"], distance)
        confidence *= allowed
        confidence *= smooth(recipe["lower"], recipe["lower"]+.025, height)
        for section, points in SKYLINES.get(scene["scene"], {}).items():
            at = slice(section*671, (section+1)*671)
            boundary = np.interp(np.linspace(0,1,671), [p[0] for p in points], [p[1] for p in points])[None,:]
            guard = smooth(boundary, boundary+.012, height)
            if scene["scene"] == "Blue.002":
                # The open mountain panoramas have baked white wisps that are
                # atmospheric clouds, not snow. Exact reviewed ridge guards
                # replace the colour test here, so those wisps are included.
                confidence[:,at] = guard
            else:
                confidence[:,at] *= guard
        cloud_correction_pixels = 0
        if scene["scene"] == "Green.002":
            # Reviewed bright cloud plume rejected by the blue-chroma test.
            # Upright panorama coordinates enclose only sky above the native
            # dark ridge, with4px inward clearance; both editions' foreground
            # overlays are transparent here. The cloud extends across the
            # rotated panel seam, so the region is expressed in ring order.
            xs = np.arange(560,761)
            ridge = np.interp(xs,[560,580,600,620,650,680,700,720,760],
                                 [190,203,216,222,225,226,231,238,237])
            boundary = (1-(ridge-4)/331.0)[None,:]
            cloud = smooth(boundary,boundary+.012,height)
            corrected = np.maximum(confidence[:,560:761],cloud)
            cloud_correction_pixels = int(np.count_nonzero(corrected>confidence[:,560:761]))
            confidence[:,560:761] = corrected
        if scene["scene"] == "Blue.002":
            # The first two panels also contain bright static cloud wisps.
            # Actual saturated golden-hour captures exposed their old gray
            # gaps. This reviewed band lies above the distant snow ridge.
            # Dark-neighbour rejection protects the thin dead-tree branches.
            luminance = rgb @ np.array([.2126,.7152,.0722])
            neighbours = np.asarray(Image.fromarray(np.clip(luminance,0,255).astype(np.uint8)).filter(ImageFilter.MinFilter(5)))
            cloud_low = np.full((1,rgb.shape[1]),.255)
            # Section1's open haze contains a brighter horizontal cloud at
            # h=.20-.23, above the far snow ridge (below h=.18). The native
            # opaque overlay still protects its near cliff. Section0 retains
            # the higher bound to avoid the snow and bare branches there.
            cloud_low[:,671:1342] = .19
            cloud = (height>cloud_low)&(height<.35)&(luminance>170)&(neighbours>=150)
            cloud[:,1342:] = False
            corrected = np.maximum(confidence,cloud.astype(float))
            cloud_correction_pixels = int(np.count_nonzero(corrected>confidence))
            confidence = corrected
        overlay_protected = 0
        alpha = None
        if scene["overlay"]:
            alphas = []
            for member in CATALOG:
                if member["background"] == scene["background"] and member["overlay"]:
                    overlay, _ = load(member["edition"], member["overlay"])
                    alphas.append(unroll(overlay)[..., 3].astype(float)/255)
            # Shared base artwork may have an edition-specific overlay. The
            # union protects every opaque silhouette in both editions.
            alpha = np.max(alphas, axis=0)
            confidence *= 1-smooth(0, .10, alpha)
            overlay_protected = int(np.count_nonzero(alpha >= .10))
        # Half-pixel antialiasing and conservative one-pixel erosion prevent
        # recolouring painted silhouettes along bilinear/mip boundaries.
        mask = Image.fromarray(np.round(confidence*255).astype(np.uint8))
        unfiltered_sky = mask.copy()
        mask = mask.filter(ImageFilter.MinFilter(3)).filter(ImageFilter.GaussianBlur(.45))
        if alpha is not None:
            mask = Image.fromarray(np.round(np.asarray(mask)*(1-smooth(0,.10,alpha))).astype(np.uint8))
        if scene["scene"] in ["Blue.001", "Fort.001"]:
            mask = open_sky_components(mask)
        mask, feather = inward_feather(mask,args.feather_pixels,alpha,args.overlay_feather_pixels)
        exact_edge = None
        if scene["scene"] == "Red.002" and alpha is not None:
            # The ruined-wall atlas has exact opaque foreground alpha. Its
            # known blue sky directly beside that silhouette needs only the
            # texture sampler's1px AA: semantic erosion plus a3px ramp leaves
            # a cyan outline. Restore only original positive sky confidence
            # in this3px edge band; opaque wall pixels remain exactly zero.
            original = np.asarray(unfiltered_sky)
            opaque = Image.fromarray((alpha>=.10).astype(np.uint8)*255)
            near_opaque = np.asarray(opaque.filter(ImageFilter.MaxFilter(7))) > 0
            edge_sky = near_opaque & (alpha<.10) & (original>0)
            aa = np.minimum(original,np.asarray(unfiltered_sky.filter(ImageFilter.GaussianBlur(.35))))
            previous = np.asarray(mask)
            restored = np.where(edge_sky,np.maximum(previous,aa),previous)
            assert np.all(restored[alpha>=.10]==0)
            exact_edge = {"kind":"known-sky antialias band beside authored opaque ruined-wall silhouette",
                "band_source_pixels":3,"aa_blur_source_pixels":.35,"semantic_erosion":0,
                "restored_texels":int(np.count_nonzero(restored>previous)),
                "newly_permitted_texels":int(np.count_nonzero((previous==0)&(restored>0))),
                "opaque_wall_max_mask":0}
            mask = Image.fromarray(restored)
        native = Image.fromarray(reroll(np.asarray(mask)))
        # Fill sampling margins by copying each panel's own closest edge, not
        # globally blurring across unrelated packed atlas panels.
        details = dict(recipe)
        details["skyline_guards"] = SKYLINES.get(scene["scene"], {})
        details["top_connected_sky_only"] = scene["scene"] in ["Blue.001", "Fort.001"]
        details["inward_feather"] = feather
        if exact_edge is not None: details["known_sky_antialias_band"] = exact_edge
        details["reviewed_cloud_correction_pixels"] = cloud_correction_pixels
        details["overlay_protected_pixels"] = overlay_protected
        details["row_reference"] = None if reference is None else np.round(reference, 2).tolist()
        details["selected_panorama_fraction_gt_half"] = float(np.mean(np.asarray(mask) >= 128))
        # Original / coloured permitted pixels / white mask: full panorama.
        permit = np.asarray(mask, dtype=float)[..., None]/255
        diagnostic = rgb*(1-permit*.68) + np.array([255, 40, 190])*permit*.68
        review.append((scene, Image.fromarray(rgb.astype(np.uint8)), Image.fromarray(diagnostic.astype(np.uint8)), mask))
        Image.fromarray(diagnostic.astype(np.uint8)).save(OUT/(scene["id"]+"-mask-panorama.png"))
        mask.save(OUT/(scene["id"]+"-selection-panorama.png"))
    filename = scene["background"].lower()+"-sky-mask.png"
    native.save(OUT/filename)
    rgba_hash = hashlib.sha256(base.tobytes()).hexdigest()
    stats = {"texture": scene["background"], "file": "masks/"+filename, "size": list(base.size),
             "source_sha256_rgba": rgba_hash, "mask_sha256": hashlib.sha256(native.tobytes()).hexdigest(),
             "fraction_gt_half": float(np.mean(np.asarray(native) >= 128)), "recipe": details,
             "review_status": "visually_reviewed_prototype_mask"}
    records.append(stats)
    for member in CATALOG:
        if member["background"] == scene["background"]:
            original, _ = load(member["edition"], member["background"])
            assert original.size == base.size and hashlib.sha256(original.tobytes()).hexdigest() == rgba_hash
            scene_to_mask[member["edition"]+":"+member["scene"]] = "masks/"+filename

for page in range((len(review)+3)//4):
    sheet = Image.new("RGB", (1362, 4*385), (26,28,34))
    draw = ImageDraw.Draw(sheet)
    for row, (scene, original, diagnostic, mask) in enumerate(review[page*4:page*4+4]):
        y = row*385
        draw.text((10,y+5), scene["scene"]+" / "+scene["background"]+"  original | pink=sky permission | mask", font=FONT, fill="white")
        # Compact review strips; full native-resolution panoramas are above.
        for i, picture in enumerate([original, diagnostic, mask.convert("RGB")]):
            sheet.paste(picture.resize((1342, 111)), (10,y+30+i*116))
    sheet.save(ROOT/f"sky-mask-review-{page+1:02}.png")

assert len(scene_to_mask) == 28 and len(records) == 16
manifest = {"version":1,"status":"ready_for_root_review", "uv_convention":"PNG row0 = Godot V0; sample original Background atlas UV, not scrolling cloud UV.",
    "mask_meaning":"R=1 permits temporal sky hue. R=0 protects painted trees/terrain/architecture. Coverage may be fractional at edges and mist. Does not encode exposure.",
    "runtime":"Prepare/load once and cache per background identity; no per-frame CPU image operations.",
    "scenes": scene_to_mask, "masks": records,
    "coverage":{"arenas":28,"outdoor_arenas":22,"control_arenas":6,"outdoor_base_masks":13,"zero_control_masks":3},
    "generator":str(Path(__file__).resolve()),"production_changes":False,
    "review_notes":["All13 outdoor families visually reviewed as original/pink permission/mask panoramas; all3 controls zero.",
        "Shared base hashes match both editions. Green.002 overlay union protects its different EL1/EL2 foreground coverage.",
        "Green.001 selects pale clear sky while excluding canopy, valley, water and birch trunks.",
        "Green.002 includes its reviewed bright static cloud plume above an explicit native ridge guard; the two-edition opaque overlay union stays protected.",
        "VitalsCity selects pale atmospheric sky/mist; saturated leaves, stone walls, wood trunks and the water/bridge remain unselected.",
        "Blue.002 includes its static bright cloud wisps above explicit snow-ridge guards. Blue.001 and Fort discard isolated mountain-color islands.",
        "Source-native edges use1-pixel erosion/.45-pixel blur then an inward-only distance feather:12px for low horizon haze,3px beside authored or raised silhouettes (height transition .16-.24), and locally shorter ramps for small canopy holes; 2-pixel repeated panel gutters remain.",
        "Actual high-saturation captures informed Blue.002 first-panel cloud correction and12-pixel inward feather. Rotated section1 follows native j0=y1016 to j3=y346 so inward feather cannot create a false panel seam. Inspect the final in-engine pilot before full art signoff."]}
(ROOT/"mask_manifest.json").write_text(json.dumps(manifest,indent=2))
print(json.dumps({"masks":len(records),"arenas":len(scene_to_mask),"coverage":[[r['texture'],round(r['fraction_gt_half'],4)] for r in records]},indent=2))
