"""Merge complete visual, authored-effect, UV, and runtime binding EL2 evidence.

Run after el2_map_light_source_audit.gd and the reviewers' JSON reports. This
script writes audit artifacts only; it never edits production source tables.
"""
from __future__ import annotations
import copy
import hashlib
import json
import re
from collections import Counter, defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/map-light-source-audit"
NIGHT = ROOT / "build/night-lighting-review"
def read(path): return json.loads(Path(path).read_text(encoding="utf-8"))
def write(path, value): Path(path).write_text(json.dumps(value, indent=2, ensure_ascii=False), encoding="utf-8")
def norm(value): return str(value).replace("\\", "/").lower()
def stem(value): return Path(norm(value)).stem
def artkey(v): return "|".join(norm(v.get(k,"")) for k in ("model","texture","secondary","wave")) + "|" + str(bool(v.get("unit"))).lower()
def strongest(values):
    values = set(values)
    return next((s for s in ("confirmed_missing", "uncertain", "already_handled", "ordinary_nonemitter") if s in values), "ordinary_nonemitter")

raw = OUT / "el2-inventory.raw.json"
if not raw.exists(): raw.write_bytes((OUT / "el2-inventory.json").read_bytes())
j = read(raw)
census = read(NIGHT / "all-source-coverage.json")["editions"]["el2"]
binding = read(OUT / "el2-unit-runtime-bindings.json")
live_models = {norm(r["model"]) for r in binding["records"] if r["hook_bound"] and r["positive_glow"]}
unbound = {r["variant"] for r in binding["unbound_variants"]}
uv_report = read(OUT / "el2-source-uv-evidence.json")
uv = uv_report["sources"]
auxiliary_by_variant = {r["variant"]:r for r in uv_report.get("auxiliary_texture_references",[])}
sources, excluded = [], []
for source in uv:
    s = copy.deepcopy(source)
    if not s["mapped_bright_samples"] or s["texture_id"] == "3d6b73dfc3335bbf" or (s["model"].lower()=="tebumami10" and s["part"]=="podstavka_big"):
        if s["part"]=="podstavka_big":s["reconciliation_reason"]="Base part samples the flame fringe and cyan spill at shared atlas boundaries; direct flame/core geometry is not established. Do not promote painted spill into an emitter."
        excluded.append(s)
        continue
    s["pixel_rectangles_xywh"] = [r["rectangle"] for r in s["rectangles"] if r["mapped_bright_samples"]]
    if s["registry"].endswith("reach-candidates.json"):
        s["classification"] = "confirmed_missing"
        s["whole_source_part"] = s["part"] == "mana2"
        s["evidence"] = "Recharge-orb source pixels are sampled by this additional mesh part; actual UV triangle hit confirmed. Ordinary cylinder pixels stay diffuse."
    s["source_class"] = s["classification"]
    sources.append(s)
write(OUT/"el2-confirmed-verified-sources.json", {"edition":"el2", "schema_version":1, "sources":sources, "source_count":len(sources), "rejected_or_uncertain":excluded,
    "method":"Complete atlas visual review, source-coloured texel selection, and actual UV triangle mapping. Unused rectangles removed. Native particle source coverage remains separate to avoid duplicate lamps."})
source_by_part = defaultdict(list)
uv_by_part = defaultdict(list)
for s in sources: source_by_part[(norm(s["model"]),s["part"],s["texture_id"])].append(s)
for s in uv: uv_by_part[(norm(s["model"]),s["part"],s["texture_id"])].append(s)

reviews = {}
for filename in ["el2-object-snow-review.json", "el2-object-root-review.json", "el2-unit-review.json", "el2-effect-review.json"]:
    report = read(OUT/filename)
    for r in (report if isinstance(report,list) else report["textures"]):
        row = dict(r)
        row["source_evidence"] = row.get("source_evidence", row.get("evidence", ""))
        row["review_file"] = filename
        row["visual_review"] = "complete"
        reviews[row["id"]] = row
# Reconcile atlas observations with exact materials and actually connected FX.
for tid in ["cb0c31a79905fdba","070343d0f99f05c5","3e48bbfe7fe52d8e","e15d338a285ed7e7"]:
    reviews[tid].update(source_class="already_handled", source_evidence="Confirmed mana radiance; native blue/black/red SpecLight already illuminates its surroundings. Surface emission is kept separately from that lamp.")
reviews["604ebcae6b3d19ec"].update(source_class="already_handled",source_evidence="Only tebuad132's right-side active/inactive teleport parts use the cyan source islands; its authored additive figure idle already supplies local light. Other posts use non-source islands.")
for number in [125,126,127,128,130,139,157]:
    for r in reviews.values():
        if r.get("review_file")=="el2-object-root-review.json" and r.get("number")==number:
            r.update(source_class="ordinary_nonemitter",source_evidence="Full-resolution reconciliation: ordinary carved/painted crest, reflective water, cloth/gold goods, or stone feature. No distinct flame/light core. Any associated authored energy effect is classified separately.")
for r in reviews.values():
    if r.get("review_file") in ["el2-object-snow-review.json","el2-object-root-review.json"] and stem(r["resolved"]) in ["amulet00","amulet01","amulet02","amulet03","journal","scroll","scroll00","scroll01","scroll02","ring00","ring01","ring02","ring03","rod00","rod01","rod02","rod03"]:
        r.update(source_class="uncertain",source_evidence="Bright artifact decoration reviewed. Matching tear1-4 BuildingsPFX assets exist but EL2 artefacts do not currently bind that folder; original placement/constructor evidence does not establish playback. Do not mark covered or add idle effects solely by filename.",runtime_binding="available_assets_unbound_unconfirmed")
reviews["c389fcc4a9bb8afc"].update(source_class="uncertain",source_evidence="Brown furnace cap is dimmer than the clear orange snow-skin core. Surface emission remains uncertain; actual idle flame cells are independently confirmed sources.")
for s in sources:
    if s["texture_id"] in reviews and not s.get("existing_particle_light"):
        reviews[s["texture_id"]]["source_class"] = "confirmed_missing"
cell_audit = read(OUT/"el2-effect-cell-usage.json")
overrides = cell_audit.get("texture_overrides",[])
production_effects = {e["id"]:e for e in cell_audit["effects"]}
for t in overrides:
    if not any(x["id"]==t["id"] for x in j["textures"]): j["textures"].append(t)
    reviews[t["id"]] = dict(t, source_class="confirmed_missing",visual_review="complete",reviewer="snow_performance",source_evidence="Original ManaGreen atlas visually inspected: dedicated green/white stars. Actual runtime uses red-node PFX with this atlas override; native kind0 has no fixed SpecLight, so the particle source must supply illumination.",review_file="el2-effect-cell-usage.json")
for t in j["textures"]:
    r=reviews.get(t["id"])
    if r:
        t.update({k:r[k] for k in ("source_class","source_evidence","visual_review","review_file") if k in r})
        t["source_class_at_asset_review"] = t["source_class"]
        t["visual_reviewer"] = r.get("reviewer", "root" if r["review_file"]=="el2-object-root-review.json" else "pt_night_research")
    else:
        assert t.get("error"), "Unreviewed texture: "+str(t)
        t.update(source_class="uncertain",visual_review="unavailable_missing_installed_asset",source_evidence=t["error"])

# Parse current exact source registry keys to show integration separately from
# discovery. This does not claim a GPU render test; owner tests provide that.
registry_text=(ROOT/"game/src/render/adventure_light_sources.gd").read_text(encoding="utf-8")
registered=set(re.findall(r'^\s*"(el2/[^"\n]+)"\s*:',registry_text,re.M))
for s in sources:
    key="el2/"+norm(s["model"])+"/"+s["part"]+"/"+stem(s["texture_resolved"])
    s["production_registry_key"]=key
    s["production_registered"]=key in registered

effect_review=read(NIGHT/"verified-effect-sources.json")
extra=read(NIGHT/"additional-effect-sheets.json")
effect_sheets={s["texture_stem"]:dict(s,reviewed=True) for s in effect_review["sheet_manifest"]}
for s in extra["sheets"]: effect_sheets[s["texture"]]=dict(s,reviewed=True)
for s in effect_review.get("supplemental_weather_sheet_review",[]): effect_sheets[s["texture"]]=dict(s,reviewed=True)
assert not (set(census["sheet_exports"])-set(effect_sheets)), "Unreviewed effect sheet export"
effect_records={}
terrain={norm(r["file"]):r for r in effect_review["terrain_decisions"]}
for name,e in census["effect_files"].items():
    row=copy.deepcopy(e); row["id"]=name
    sheet=effect_sheets.get(stem(e.get("texture","")),{})
    used=sorted(int(k) for k,n in e.get("used_cell_sample_counts",{}).items() if n)
    production=production_effects.get(name,{})
    visible_used=[c["cell"] for c in production.get("used_cells",[])]
    mask=int(sheet.get("mask",0))
    emitting=[cell for cell in visible_used if mask<0 or mask & (1<<cell)]
    if name in terrain and not terrain[name]["emitter"]: emitting=[]
    row.update(used_cells=used,visible_used_cells=visible_used,confirmed_emitting_used_cells=emitting,visual_evidence=sheet.get("evidence",sheet.get("source_evidence","")),visual_review="complete" if sheet else "unavailable_missing_asset")
    row["source_class"]="confirmed_missing" if emitting else "ordinary_nonemitter"
    if name in ["mananodered.pfx","mananodeblack.pfx","bluemananode.pfx"]:row["source_class"]="already_handled"
    if name.startswith("creaturespfx/") and norm(name.split('/')[1]) in live_models:row["source_class"]="already_handled" if emitting else "ordinary_nonemitter"
    if name.startswith("buildingspfx/tear"):
        row.update(source_class="uncertain",runtime_binding="available_assets_unbound_unconfirmed")
    row["source_class_at_asset_review"]=row["source_class"]
    row["production_source_mask"]=production.get("production_source_mask")
    row["production_emitting_used_cells"]=production.get("production_emitting_used_cells",[])
    row["source_cells_registered"]=set(emitting).issubset(set(row["production_emitting_used_cells"]))
    if emitting and row["source_cells_registered"] and row["source_class"]!="uncertain": row["source_class"]="already_handled"
    row["registration_scope"]="Actual production source-cell admission tested headlessly. Effect spawning/binding is recorded per map variant; asset presence alone is not binding proof."
    effect_records[name]=row

actual_by_art=defaultdict(list)
for actual in census["variants"].values(): actual_by_art[artkey(actual)].append(actual)
defs={d["id"]:d for d in j["definitions"]}
textures={t["id"]:t for t in j["textures"]}
for v in j["variants"]:
    if v["id"] in auxiliary_by_variant: v["animated_texture_resolution"]=auxiliary_by_variant[v["id"]]
    actual=actual_by_art.get(artkey(v),[])
    v["actual_map_bindings"]=actual
    v["figure_idle_assets"]=list(v["effects"])
    v["effects"]=sorted(set(v["effects"]+[e for did in v["definitions"] if did in defs for e in defs[did]["effects"]]+[norm(a["native_effect"]) for a in actual if a.get("native_effect")]))
    v["unit_idle_runtime"]="live_provider_positive" if v["unit"] and norm(v["model"]) in live_models and v["id"] not in unbound else ("unbound_corpse_static_or_other_alias" if v["id"] in unbound else "no_verified_source_binding")
    for p in v["parts"]:
        key=(norm(v["model"]),p["name"],p.get("texture_id")); tex=textures.get(p.get("texture_id"),{})
        hits=source_by_part.get(key,[]); reach=uv_by_part.get(key,[])
        p["confirmed_source_regions"]=hits
        if hits:
            integrated=all(s["production_registered"] for s in hits)
            p.update(source_class="already_handled" if integrated else "confirmed_missing",source_evidence="Visually confirmed source pixels mapped to actual UV triangles; exact production registry status is recorded per source.",source_class_at_asset_review="confirmed_missing")
        elif reach and all(not r["mapped_bright_samples"] for r in reach):
            p.update(source_class="ordinary_nonemitter",source_evidence="Uses shared atlas, but actual UV triangles do not sample its annotated luminous pixels.")
        elif tex.get("source_class")=="already_handled":
            # Native source on another part/particle is not a license to make
            # the entire texture/mesh glow; this is illumination coverage only.
            p.update(source_class="already_handled",source_evidence=tex["source_evidence"])
        elif tex.get("source_class")=="ordinary_nonemitter":p.update(source_class="ordinary_nonemitter",source_evidence=tex["source_evidence"])
        elif tex.get("source_class")=="confirmed_missing" and any(s["texture_id"]==p.get("texture_id") for s in sources):
            p.update(source_class="ordinary_nonemitter",source_evidence="The atlas's confirmed luminous region belongs to separately identified source parts; this part lies outside that source selection.")
        else:p.update(source_class="uncertain",source_evidence=tex.get("source_evidence","Source intent not established."))
        if v["unit"] and not hits and p["source_class"]=="already_handled" and v["unit_idle_runtime"]!="live_provider_positive":
            p.update(source_class="uncertain",source_evidence="Texture also belongs to a luminous live actor, but this corpse/static/other variant has no verified live source provider. Not assumed covered.")
    effect_status=[]
    for eid in v["effects"]:
        if eid in effect_records:
            state=effect_records[eid]["source_class"]
            if v["unit"] and eid in v["figure_idle_assets"] and state=="already_handled" and v["unit_idle_runtime"]!="live_provider_positive": state="uncertain"
            effect_status.append(state)
    v["source_class"]=strongest([p["source_class"] for p in v["parts"]]+effect_status)
    v["source_class_at_asset_review"]=strongest([p.get("source_class_at_asset_review",textures.get(p.get("texture_id"),{}).get("source_class_at_asset_review",p["source_class"])) for p in v["parts"]]+[effect_records[eid]["source_class_at_asset_review"] for eid in v["effects"] if eid in effect_records])
    v["effect_source_status"]={eid:state for eid,state in zip([eid for eid in v["effects"] if eid in effect_records],effect_status)}
for d in j["definitions"]:
    linked=[v for v in j["variants"] if v["id"] in d["variants"]]
    d["source_class"]=strongest([v["source_class"] for v in linked])
    d["source_class_at_asset_review"]=strongest([v["source_class_at_asset_review"] for v in linked])
    d["map_appearance_usage_count"]=sum(v["map_usage_count"] for v in linked)
    d["map_usage_note"]="Direct map_usage_count follows the resolved row identity; identical table aliases can share that row. map_appearance_usage_count counts placements of linked render variants without claiming which identical alias was authored."
for t in j["textures"]:
    statuses=[p["source_class"] for v in j["variants"] for p in v["parts"] if p.get("texture_id")==t["id"]]
    if "effect" in t["kinds"]:
        statuses += [e["source_class"] for e in effect_records.values() if stem(e.get("texture",""))==stem(t["resolved"])]
    if t.get("runtime_override"): statuses.append("already_handled" if any(e.get("production_source_mask",0) for e in production_effects.values() if stem(e.get("texture",""))=="manared") else "confirmed_missing")
    if statuses: t["source_class"]=strongest(statuses)

j.update(classification_status="complete_visual_review_with_explicit_uncertainties",texture_reviews=list(reviews.values()),effects=list(effect_records.values()),effect_sheet_reviews=effect_sheets,
    actual_map_census={"source":"build/night-lighting-review/all-source-coverage.json", "maps":census["maps"],"placements":census["placements"],"appearance_and_effect_variants":len(census["variants"]),"unresolved":census["unresolved"],"scripts":census["scripts"],"actor_idle_archive":census["actor_idle_archive"],"building_idle_archive":census["building_idle_archive"]},
    runtime_unit_bindings=binding,confirmed_sources=sources,
    confirmed_missing=[s for s in sources if not s["production_registered"]],
    uncertain=[{"id":t["id"],"resolved":t["resolved"],"evidence":t.get("source_evidence","")} for t in j["textures"] if t["source_class"]=="uncertain"],
    scope_notes=["All installed object and actor definition rows decoded; runtime boat/corpse variants included. Battle-only forms outside map scope.","All scenery and actor atlas identities visually reviewed; two missing shipped scroll textures explicitly unavailable.","All 37 effect-sheet exports referenced by static objects, actors, weather, or compiled map scripts reviewed by the team; runtime ManaGreen override additionally exported/reviewed.","Script references are inventoried without executing scripts. Resource presence is not proof of runtime binding.","Uncertain reflective jewelry, glass, botanical details and unbound corpse/static variants are not enabled as light sources by this audit.","Exact source registry inclusion is a code integration check; GPU visual validation is owned by the lighting agent."])
summary={"edition":"el2","definition_rows":len(j["definitions"]),"scenery_definition_rows":sum(d["type"]=="object" for d in j["definitions"]),"actor_definition_rows":sum(d["type"]=="unit" for d in j["definitions"]),
    "source_tables":j["coverage"]["tables"],"installed_map_files":len(census["maps"]),"authored_placed_objects":census["placements"],"map_appearance_effect_variants":len(census["variants"]),
    "decoded_render_variants":len(j["variants"]),"failed_variants":j["coverage"]["failed_variants"],"material_parts":sum(len(v["parts"]) for v in j["variants"]),"unresolved_map_rows":len(j["unresolved"]),
    "reviewed_original_scenery_atlases":sum("object" in t["kinds"] and t.get("visual_review")=="complete" for t in j["textures"]),"reviewed_actor_atlases":sum("unit" in t["kinds"] and t.get("visual_review")=="complete" for t in j["textures"]),
    "reviewed_object_idle_effect_atlases":sum("effect" in t["kinds"] and t.get("visual_review")=="complete" for t in j["textures"]),"all_referenced_effect_sheet_exports_reviewed":len(census["sheet_exports"]),"additional_runtime_override_sheets":len(overrides),
    "missing_installed_texture_identities":sum(bool(t.get("error")) for t in j["textures"]),"compiled_map_scripts_inventoried":len(census["scripts"]),"script_effect_reference_occurrences":sum(len(s["effect_references"]) for s in census["scripts"].values()),
    "unavailable_optional_animated_sheets_with_fallback":sorted({r["wave"] for r in auxiliary_by_variant.values() if not r["resolved"]}),
    "referenced_effect_files":len(effect_records),"verified_source_records":len(sources),"verified_source_texture_identities":len({s["texture_id"] for s in sources}),"verified_source_records_registered":sum(s["production_registered"] for s in sources),
    "actor_live_provider_templates_tested":binding["distinct_models"],"actor_binding_checks":binding["checks"],"actor_binding_failures":binding["failures"],"actor_variants_without_native_idle_assets":len(binding["unbound_variants"]),"actor_variants_with_native_idle_assets":sum(v["unit"] for v in j["variants"])-len(binding["unbound_variants"]),
    "texture_review_dispositions_at_asset_review":dict(Counter(t.get("source_class_at_asset_review",t["source_class"]) for t in j["textures"])),"texture_dispositions_current":dict(Counter(t["source_class"] for t in j["textures"])),"part_dispositions_current":dict(Counter(p["source_class"] for v in j["variants"] for p in v["parts"])),"definition_dispositions_current":dict(Counter(d["source_class"] for d in j["definitions"])),"definition_dispositions_at_asset_review":dict(Counter(d["source_class_at_asset_review"] for d in j["definitions"])),"effect_dispositions_current":dict(Counter(e["source_class"] for e in effect_records.values())),"effect_files_with_unregistered_confirmed_source_cells":sum(not e["source_cells_registered"] for e in effect_records.values()),
    "unreviewed_present_texture_identities":sum(t.get("visual_review")!="complete" and not t.get("error") for t in j["textures"]),"scope_notes":j["scope_notes"]}
j["coverage"].update(summary)
actual_keys={artkey(v) for v in census["variants"].values()}
decoded_keys={artkey(v) for v in j["variants"]}
assert not actual_keys-decoded_keys, "Actual map appearance missing from decoded inventory"
assert sum(v["map_usage_count"] for v in j["variants"])==census["placements"]
assert sum(summary["definition_dispositions_current"].values())==len(j["definitions"])
assert sum(summary["part_dispositions_current"].values())==summary["material_parts"]
assert summary["unreviewed_present_texture_identities"]==0
summary["map_appearances_without_decoded_variant"]=0
summary["registry_rows_without_render_model"]=sum(d.get("coverage_status")=="no_map_model" for d in j["definitions"])
write(OUT/"el2-inventory.json",j)
write(OUT/"el2-summary.json",summary)
write(OUT/"el2-confirmed-verified-sources.json",{"edition":"el2","schema_version":1,"sources":sources,"source_count":len(sources),"rejected_or_uncertain":excluded,"method":"Complete atlas review plus actual UV-triangle mapping. Only visually confirmed source cores/flames/windows admitted; painted spill and ambiguous reflections remain excluded. Existing particle light coverage is separately annotated."})
write(OUT/"el2-validation.json",{"status":"passed","checks":["Every actual map appearance resolves to a decoded variant","All authored placement counts reconcile","Every definition and material part has an explicit disposition","Every present scenery/actor/object-effect texture is visually reviewed","All referenced effect-sheet exports have a visual review"],"registered_mesh_sources":summary["verified_source_records_registered"],"total_verified_mesh_sources":len(sources),"unregistered_effect_source_cells":summary["effect_files_with_unregistered_confirmed_source_cells"]})
print(json.dumps(summary,indent=2))
