"""Build a self-contained, offline editor for the first game's research banners."""

import argparse
import base64
import csv
import html
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile


HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
SCRIPTS = ("tactics.js", "viewer.js", "lines.js", "editor.js")
STYLES = ("viewer.css", "editor.css")
# The army auras in the first game include the creature that grants them.
SELF_BONUS = {
    "TIWK": "1/3", "TIQN": "0/3", "BEWK": "1/1", "BEQN": "1/2",
    "KBWR": "2/1", "AVEL": "3/3", "GRFG": "4/10", "ORWR": "5/3", "SLWL": "0/7",
}


def read(path):
    return path.read_text(encoding="utf-8-sig")


def catalog(language):
    pages = json.loads(read(ROOT / "wiki" / "catalog" / f"{language}.json"))["pages"]
    return {p["card"]: p for p in pages if p.get("card") and "el1" in p["games"]}


def card_text(page):
    """Some wiki entries describe both editions. Use the first game's text."""
    content = page["html"]
    fields = dict(re.findall(r"<tr><td>(.*?)</td><td[^>]*>(.*?)</td>", content.split("</table>")[0]))
    match = re.search(r"(?:Description in Etherlords|Описание в «Демиургах»):<p>(.*?)</p>", content)
    if not match:
        match = re.search(r'class="games">.*?</p><p>(.*?)</p>', content)
    description = " ".join(html.unescape(re.sub(r"<.*?>", "", match[1])).split()) if match else ""
    if description in {"All creatures", "Все создания", "Все существа", "?"}:
        description = ""
    return fields, description


def make_data(game):
    en, ru = catalog("en"), catalog("ru")
    with (HERE / "cards.tsv").open(encoding="utf-8-sig", newline="") as src:
        notes = {row["id"]: row for row in csv.DictReader(src, delimiter="\t")}

    def card(code):
        english, desc = card_text(en[code])
        russian, desc_ru = card_text(ru[code])
        cost = game["cost"][code]
        if cost != int(english["Ether cost"]) or cost != int(russian["Стоимость в эфире"]):
            raise ValueError(f"{code}: the catalog and combat cost differ")
        return {
            "id": code, "art": game["art"][code], "name": [en[code]["title"], ru[code]["title"]],
            "desc": [desc, desc_ru], "cost": cost, "pt": game["stats"].get(code, ""),
            "kind": [english["Type"], russian["Вид"]],
            "race": [english.get("Race", ""), russian.get("Раса", "")],
            "rarity": [english["Rarity"], russian["Редкость"]],
        }

    cards, banners, base = {}, {}, {}
    for faction, groups in game["trees"].items():
        base[faction] = [dict(card(code), n=count) for code, count in game["base"][faction].items()]
        banners[faction] = []
        for index, group in enumerate(groups):
            name = group["name"]
            banners[faction].append([name, game["labels"][name]])
            for tier, row in enumerate(group["layers"], 1):
                for column, code in enumerate(row.split()):
                    if code == "----":
                        continue
                    if code in cards:
                        raise ValueError(f"Duplicate placement for {code}")
                    ref = notes[code]
                    cards[code] = {
                        **card(code), "f": faction, "b": index, "t": tier, "col": column,
                        "parents": [], "old": int(ref["release"]), "draft": int(ref["first_draft"]),
                        "sketch": int(ref["sketch"]) if ref["sketch"] else None,
                        "self": SELF_BONUS.get(code, ""),
                    }
            for line in group["lines"]:
                chain = line.split()
                for previous, current in zip(chain, chain[1:]):
                    if (previous in cards[current]["parents"] or current == previous
                            or any((cards[key]["f"], cards[key]["b"]) != (faction, index)
                                   for key in (current, previous))):
                        raise ValueError(f"Invalid game prerequisite {previous} -> {current}")
                    cards[current]["parents"].append(previous)
    if cards.keys() != notes.keys():
        raise ValueError("The reference card list differs from the research tree")
    if set(game["outside"]) != {code for code, c in cards.items() if not c["sketch"]}:
        raise ValueError("Unmatched research cards differ from the sketch index")
    for faction, strip in game["strip"].items():
        if not set(strip) <= game["base"][faction].keys():
            raise ValueError(f"Invalid starting card for {faction}")
    return {
        "cards": cards, "banners": banners, "base": base, "curve": game["curve"],
        "strip": game["strip"],
        "price": game["price"], "gates": game["gates"], "oldPrices": [20, 30, 45, 60, 120],
    }


def asset(filename):
    path = ROOT / "game" / "assets" / filename
    return f"data:image/{path.suffix[1:]};base64," + base64.b64encode(path.read_bytes()).decode("ascii")


def build(game, output):
    data = make_data(game)
    payload = json.dumps(data, ensure_ascii=False, separators=(",", ":")).replace("<", r"\u003c")
    page = read(HERE / "layout.html")
    parts = {
        "style": "\n".join(read(HERE / path) for path in STYLES),
        "symbols": read(HERE / "symbols.svg"),
        "behavior": "\n".join(read(HERE / path) for path in SCRIPTS),
        "images": payload,
        "arena": asset("arena/draft-arena.webp"),
        "research": asset("ui/research-resource.png"),
    }
    for key, value in parts.items():
        page = page.replace("{{" + key + "}}", value)
    if "{{" in page:
        raise ValueError("Unresolved HTML placeholder")
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_bytes(page.encode("utf-8"))
    print(f"Built {output} with {len(data['cards'])} cards")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", default=os.environ.get("GODOT") or shutil.which("godot")
                        or shutil.which("Godot_v4.7.2-stable_win64_console.exe"))
    parser.add_argument("--output", type=Path, default=ROOT / "build" / "research-trees.html")
    args = parser.parse_args()
    if not args.godot:
        parser.error("Pass --godot with the path to the project's Godot executable")
    with tempfile.TemporaryDirectory() as folder:
        source = Path(folder) / "tree.json"
        subprocess.run([args.godot, "--headless", "--path", str(ROOT / "game"), "--script",
                        str(HERE / "source.gd"), "--", str(source)], check=True)
        build(json.loads(read(source)), args.output)


if __name__ == "__main__":
    main()
