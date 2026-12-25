"""Build the offline Allods playtest report from completed allods_balance runs.

Pass --series "Label" folder once per experiment. Different rules, budgets,
opponent pools and editions remain separate. Only the standard library is needed.
"""
from __future__ import annotations

import argparse
import collections
import csv
import hashlib
import json
import os
from pathlib import Path
import statistics
import urllib.parse

ROOT = Path(__file__).resolve().parents[1]
FAC = dict(B="Synthets", U="Kinets", G="Vitals", R="Chaots")
TITLES = {
    "mirror": "Allods against Allods",
    "suggested": "Suggested rivals",
    "starter": "Zak against the four starters",
    "basic": "Original starters",
    "peers": "Original advanced presets",
    "shipped": "Allods against original presets",
    "even": "Equal skills",
    "cross": "Allods with equal skills",
    "control": "Original starters with equal skills",
    "plain": "Equal skills without formulas",
    "trace": "Selected pair",
}


def source_data():
    source = (ROOT / "game/src/allods/data.gd").read_text(encoding="utf-8")
    def mapping(key):
        text = source.split(f"const {key} := {{", 1)[1].split("\n}", 1)[0].strip()
        return json.loads("{" + text.rstrip(",") + "}")

    return mapping("BOOKS"), mapping("CARDS")


def rune_versions(folders):
    """What the runes make of the cards, as the runs wrote it down."""
    known = {}
    for folder in folders:
        for file in sorted(Path(folder).glob("versions-*.json")):
            known.update(json.loads(file.read_text(encoding="utf-8")))
    return known


def key(r):
    return r["edition"], r["mode"], r["left"], r["right"], r["seed"], r["first"]


def matches_source(folder, source, digest):
    current = (ROOT/source).read_bytes().replace(b"\r\n", b"\n")
    if hashlib.sha256(current).hexdigest() == digest:
        return True
    # Pair selection happens in the runner. Changing a recommendation on
    # the setup screen doesn't change any book or any recorded matchup.
    snapshot = folder/"catalog.gd.txt"
    if source != "game/src/allods/data.gd" or not snapshot.is_file():
        return False
    old = snapshot.read_bytes().replace(b"\r\n", b"\n")
    def rules(data):
        return [ln for ln in data.splitlines() if not ln.startswith(b"const RIVALS := ")]
    return hashlib.sha256(old).hexdigest() == digest and rules(old) == rules(current)


def read_run(folder):
    """Refuse partial shards, missing return games and repeated positions."""
    seen, groups = set(), collections.defaultdict(list)
    configs = sorted(folder.glob("el[12]-*.json"))
    if not configs:
        raise ValueError(f"No duel configurations in {folder}")
    manifest = folder / "run.json"
    info = json.loads(manifest.read_text(encoding="utf-8"))
    # Do not silently pair old telemetry with today's card rules.
    for source in ("game/src/allods/data.gd", "game/src/allods/profile.gd", "game/src/allods/duel.gd",
                   "game/src/duel/state.gd", "game/src/duel/combat_search.gd", "tools/allods_balance.gd"):
        if not matches_source(folder, source, info["files"][source]):
            raise ValueError(f"{folder} was recorded with a different {source}")
    for file in configs:
        config = json.loads(file.read_text(encoding="utf-8"))
        todo = {(config["edition"], mode, a, b, seed, first)
                for a, b, seed, mode, _ in config["jobs"] for first in (0, 1)}
        logfile = file.with_suffix(".log")
        log = logfile.read_text(encoding="utf-8", errors="replace")
        if "finished" not in log or "SCRIPT ERROR" in log or "ERROR:" in log:
            raise ValueError(f"Unfinished or failed worker in {logfile}")
        with file.with_suffix(".jsonl").open(encoding="utf-8") as fh:
            for line in fh:
                row = json.loads(line)
                if "error" in row or row.get("cap") or row["winner"] not in (-1, 0, 1):
                    raise ValueError(f"Invalid or unfinished duel in {file}")
                k = key(row)
                if k not in todo or k in seen:
                    raise ValueError(f"Duplicate or unexpected result {k} in {file}")
                todo.remove(k)
                seen.add(k)
                row.setdefault("budget",config["budget"])
                row.setdefault("smart",config.get("smart",False))
                if row["budget"] != config["budget"] or row["smart"] != config.get("smart",False):
                    raise ValueError(f"Wrong controller settings in {file}")
                if config.get("verify") and row["verified"] != sum(row["starts"]) - 1:
                    raise ValueError(f"Missing save round-trip for {k}")
                mode = "starter" if row["left"] == "D00" and row["mode"] == "shipped" else row["mode"]
                tag = (mode, config["with_lia"], json.dumps(config.get("tuning", {}), sort_keys=True), row["smart"], row["budget"])
                groups[tag].append(row)
        if todo:
            raise ValueError(f"{len(todo)} missing duels in {file}")
    if info["expected"] != len(seen):
        raise ValueError(f"Missing shards in {folder}")
    return groups, info


def ratio(a, b):
    return round(100 * a / b, 1) if b else None


def summary(seats):
    starts = sum(r["starts"][i] for r, i in seats)
    def rate(test):
        return ratio(sum(test(r, i) for r, i in seats), len(seats))
    def won(start):
        g = [(r, i) for r, i in seats if (r["first"] == i) == start]
        return ratio(sum(r["winner"] == i for r, i in g), len(g))
    return dict(n=len(seats), wins=sum(r["winner"] == i for r, i in seats),
                draws=sum(r["winner"] < 0 for r, _ in seats), wr=rate(lambda r, i: r["winner"] == i),
                first=won(True), second=won(False), turns=statistics.median(r["turns"] for r, _ in seats),
                idle=ratio(sum(r["idle"][i] for r, i in seats), starts),
                choices=ratio(sum(r["options"][i] for r, i in seats), starts),
                blanks=rate(lambda r, i: r["longest"][i] >= 2),
                reversal=rate(lambda r, i: r["changes"] > 0),
                late=rate(lambda r, i: r["late"][i] > 0),
                recovery=rate(lambda r, i: r["winner"] == i and r["deficit"][i] >= 5),
                reaction=rate(lambda r, i: r["defence"][i] > 0),
                starts=starts)


def deck_list(code, listing, runes, edition, mode, edits):
    """Match the simulator's edition cut, individual swaps and rune removals."""
    slots = listing["slots"].split()
    if edition == "el1":
        slots.remove(listing["cut"])
    notes = []
    for old, new in edits.get("books", {}).get(code, []):
        if old in slots:
            slots[slots.index(old)] = new
            notes.append((old, new))
    recipes = edits.get("formulas", {}).get(code, listing["recipes"])
    recipes = [k for k in recipes if k.split("+")[0] in slots and mode != "plain"]
    return slots, recipes, notes


def aggregate(rows, books, cards, runes, mode, edits):
    # A duel contributes just once to game-wide figures. Each represented
    # list gets its own perspective, including right-hand wins.
    left_only = all(r["left"] in books and r["right"] not in books for r in rows)
    sides = collections.defaultdict(list)
    for r in rows:
        sides[r["left"]].append((r, 0))
        if not left_only:
            sides[r["right"]].append((r, 1))
    totals = summary([seat for group in sides.values() for seat in group])
    totals.update(games=len(rows), verified=sum(r["verified"] for r in rows),
                  cycles=sum(r["cycles"] for r in rows),
                  firstwins=ratio(sum(r["winner"] == r["first"] for r in rows), len(rows)),
                  single=left_only, actions=sum(r["steps"] for r in rows))
    result = {}
    for code, seats in sorted(sides.items()):
        opponents = collections.defaultdict(list)
        counts, moments, plays, cast, held, legal = (collections.Counter() for _ in range(6))
        for r, i in seats:
            other = r["left"] if i else r["right"]
            opponents[other].append((r, i))
            plays.update(r["plays"][i])
            cast.update(set(r["plays"][i]))
            held.update(set(r.get("held", [[], []])[i]))
            legal.update(set(r.get("playable", [[], []])[i]))
            moments.update(r["moments"][i].keys())
            counts.update(r["moments"][i])
        stats = summary(seats)
        stats["vs"] = {k:summary(g) for k,g in sorted(opponents.items())}
        stats["moments"] = {k:[moments[k], counts[k]] for k in sorted(moments)}
        if code in books:
            listing = books[code]
            slots, recipes, notes = deck_list(code, listing, runes, rows[0]["edition"], mode, edits)
            stats["swaps"] = notes
            stats["recipes"] = recipes if set(recipes) != set(listing["recipes"]) else []
            spells = set(slots) | set(recipes) | (set(plays) & (cards.keys() | runes.keys()))
            stats["casts"] = {
                k: [slots.count(k), held[k], legal[k] if "playable" in rows[0] else None, cast[k], plays[k]]
                for k in sorted(spells, key=lambda a: (a in runes, (cards.get(a) or runes[a])["cost"], a))
            }
        result[code] = stats
    return dict(total=totals, decks=result)

def details(mode):
    if mode == "starter":
        return "Zak uses the starter book. Each of the four original starter presets keeps its level and hero training."
    if mode == "basic":
        return "The four shipped starters face each other with their own hero training and deck charges."
    if mode == "peers":
        return "Original presets from different factions play others with the same preset number. Their hero levels and skills may differ."
    if mode == "shipped":
        return "Each Allods hero plays the shipped presets at the opponent’s level. Original decks keep their hero skills, artifacts and charged spells."
    if mode == "suggested":
        return "Each distinct suggested pairing plays both starting orders. Both heroes keep their level-based training."
    if mode == "mirror":
        return "Pairs of different Allods books play both starting orders at the same level with their regular hero skills."
    if mode in ("control", "even", "cross", "plain"):
        return "Both players use common training, without hero specialties or artifacts."
    return "These matches use a selected pair."


def lines_of_data(series):
    for group in series:
        for edition, section in group["stats"].items():
            for hero, row in section["decks"].items():
                yield dict(series=group["name"], mode=group["mode"], edition=edition, book=hero), row


def write_csv(folder, series):
    def save(name, lines):
        if not lines:
            return
        with (folder / name).open("w", encoding="utf-8-sig", newline="") as out:
            writer = csv.DictWriter(out, fieldnames=list(lines[0]))
            writer.writeheader()
            writer.writerows(lines)
    results, matchups, spells, events = [], [], [], []
    for keys, row in lines_of_data(series):
        results.append({**keys, **{k:v for k,v in row.items() if not isinstance(v, (dict, list))}})
        for other, values in row["vs"].items():
            matchups.append(dict(**keys, opponent=other, **values))
        for card, (n, got, available, used, times) in row.get("casts", {}).items():
            spells.append(dict(**keys, card=card, copies=n, seen=got, legal=available, used=used, casts=times))
        for event, (n, count) in row["moments"].items():
            events.append(dict(**keys, event=event, games=n, events=count))
    save("books.csv", results)
    save("matchups.csv", matchups)
    save("spells.csv", spells)
    save("events.csv", events)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--series", nargs=2, action="append", required=True, metavar=("LABEL","FOLDER"))
    parser.add_argument("--modes", nargs="+", choices=list(TITLES))
    parser.add_argument("--art", type=Path, help="Local Allods-Miniatures directory for optional portrait links")
    parser.add_argument("--positions", type=Path, help="Local allods_positions launchers for saved turn screens")
    parser.add_argument("--screens", type=Path, help="Local --images folder from the graphical test")
    parser.add_argument("--title", default="Duel journal", help="Short heading for this set of runs")
    parser.add_argument("--related", nargs=2, action="append", default=[], metavar=("TITLE", "FILE"),
                        help="Link to another local journal, for instance the previous test build")
    parser.add_argument("--out", type=Path, required=True, help="Destination directory")
    args = parser.parse_args()
    books, cards = source_data()
    runes = rune_versions(path for _, path in args.series)
    args.out.mkdir(exist_ok=True, parents=True)
    series = []
    for label, path in args.series:
        groups, manifest = read_run(Path(path))
        for (mode, lia, tuned, smart, budget), group in sorted(groups.items()):
            if args.modes and mode not in args.modes:
                continue
            edits = json.loads(tuned)
            if set(edits) - {"books", "formulas"}:
                raise ValueError(f"{path} contains experimental rules or hero training.")
            desc = details(mode)
            if edits:
                desc = ("Custom books. Check each list for replacements. " + desc
                        if mode != "starter" else "Custom Zak starter against the selected original starter. Both keep their original training.")
            focus = [code for code in (manifest.get("books") or []) if code in books]
            if focus and mode in ("mirror", "cross"):
                names = ", ".join(books[code]["hero"].split()[0] for code in focus)
                desc += (f" This test focuses on {names}. Other books only faced the selected opponents."
                         " Their win rates cover different matchups.")
            subsets = {}
            for ed in sorted({r["edition"] for r in group}):
                subsets[ed] = aggregate([r for r in group if r["edition"] == ed], books, cards, runes, mode, edits)
            series.append(dict(name=label, mode=mode, title=TITLES[mode], lia=lia, smart=smart,
                               desc=desc, budget=budget, stats=subsets, seed=manifest.get("seed"), focus=focus))
            print(label, mode, len(group), "games", sum(r["verified"] for r in group), "save checks")
    if not series:
        parser.error("No series matched the selected modes")
    write_csv(args.out, series)
    def relative(path):
        try:
            return urllib.parse.quote(Path(os.path.relpath(path, args.out)).as_posix())
        except ValueError:  # A local directory on a different Windows drive.
            return path.resolve().as_uri()

    screens = []
    captions = {
        "draw": "Clairvoyance · Take one spell",
        "strengthen": "Orc Shaman · Choose one ally",
        "twins": "Orc Shaman · The first ally wears Teleportation",
        "orders": "Orc Shaman · Attacking, ready and newly summoned allies",
        "acid": "Acid Blast · Check who wears the enchantment before removing it",
        "rally": "Orc Shaman · Preview the resulting power and health",
        "formula": "Casting · Use the spell or the prepared rune",
        "graves": "Question the Dead · Pick a creature from the graveyard",
        "menu": "Main menu · Evil Islands on the lower right",
        "books": "Zak · Starter book and rival",
        "rune": "Book editor · Prepare a rune",
        "handover": "Local two-player · Hand over with cards concealed",
        "editor": "Spellbook · Change a slot or prepare a rune",
        "tree": "Research · Choose a branch",
        "learned": "Research · Tier II opens after two purchases",
        "researched": "Zak · One researched Key in the starter",
        "size": "Army lineup · Leader and troop scale",
        "scale-small": "Eila and Kharad · 1210 × 720, with the Hyena selected",
        "charge": "Hyena · Attack order and selection ring",
        "wisp": "Gipath Wisp · Five crystals and their selectable center",
        "roster": "Field test · Cyclops and Dragon in the red arena",
        "crowd": "Formation test · Two leaders and twenty creatures at home",
        "flanks": "Formation test · Dragons, Harpies and a Wisp at the front",
        "vital-line": "Turn 53 · The Hermit facing the original Vital Mantis book",
        "rescue": "Kir · Recover one of five creatures with the Rod",
        "amulet": "Kir · Strengthening a Shadow after two Amulets",
        "harpy": "Kir · The Harpy goes in for the final three damage",
        "volley": "Fayrakh · A Banshee and two Toads after a double shot",
        "return": "Fayrakh · Rebuilding after Celestial Lightning",
        "haste": "Fayrakh · A fresh Banshee clears the way for 14",
        "lineup": "Scale check · Island and Etherlords shamans beside a Cyclops",
        "compare": "Zak · Against an Etherlords hero and creatures",
        "rival": "Duel · Opening rule and opponent",
        "hyena": "Eila · The 8/7 Hyena and the Sentry threaten lethal",
        "guarding": "Zak · Blocking on the last line",
        "field": "Duel · Use the host game’s combat controls",
        "plan": "The road home · Hero and plan",
        "combat": "Airy · Taking the fight to the skies",
        "guard": "Watchdog · Before Ingos Lightning",
        "sweep": "The Hermit · After Ingos Lightning",
        "overflow": "Hand · The amber frame marks spells at risk",
        "burial": "Firez · Two identical rats share one choice",
        "sentry": "Kel · Dead Man protects the Sentry",
        "army": "Kharad · Heavy hitters",
        "raid": "Naya · At the edge of the pack",
        "shaman": "Eila · Five allies or the new Shaman",
        "rush": "Eila · Send Utundry in as a 7/6",
        "counter": "Eila · Two health after the Cyclops fell",
        "shocks": "Kholai · Facing two Lightning Golems at seven health",
        "slip": "Kholai · Three blocks and one health left",
        "vitals": "Original factions · The Vital Mantis book against Eila",
        "bargain": "Vitals · A 6/6 in the first turn for nine health",
        "lifetap": "Vitals · At 21 against 24, five attackers are ready",
        "answer": "Fayrakh · A strengthened Fire Arrow has cleared the last guard",
        "vision": "GoGo · Spotting a Fireball with Field of Vision",
        "claw": "Airy · A Dragon for six ether after the Claw",
        "flight": "Airy · Exactly twelve damage in the air against Naya",
        "frost": "Rinas · Paralyse a Banshee or take the second target too",
        "bolt": "Rinas · At ten health, eight ether for a Banshee shot and lightning",
        "storm": "Rinas · The Unicorn survives Celestial Lightning",
        "choice": "Rinas · At six health, take the Troll or the Sentry?",
        "trade": "Rinas · The Troll can survive the Sentry and kill it in return",
        "resolve": "Babur · Deciding whether to take 13 damage after Celestial Lightning",
        "golems": "Babur · A 17-power counterattack with two armed Golems",
        "crack": "Babur · One Golem pinned, the other sent against the Cyclops",
        "finish": "Babur · The last attack after breaking through double lightning",
        "last-stand": "Babur · At one health, the Troll is ready again",
        "boar": "Kholai · Facing Airy in the late game",
        "result": "Kel vs Firez · Reward and rematch",
        "russian": "Clairvoyance · Russian interface",
        "missing": "Setup · Choose an installation",
        "progress": "Loading · The game renders the portraits",
    }
    if args.screens:
        for suffix, caption in captions.items():
            for edition in ("el2", "el1"):
                image = args.screens / f"{edition}-{suffix}.png"
                if image.is_file():
                    shot = dict(url=relative(image), label=edition.upper()+" · "+caption,
                                scene=("scale" if suffix == "size" else suffix)+"-"+edition)
                    previous = args.screens / f"{edition}-{suffix}-before.png"
                    if suffix in ("size", "charge") and previous.is_file():
                        shot["before"] = relative(previous)
                    screens.append(shot)
    # Only advertise samples with a matching saved turn and a local launcher.
    if args.positions and args.screens:
        samples = {
            "el1-stand": ("Babur", 13, "28 / 27", "Celestial Lightning just struck. How much damage can you afford to take to keep the Golems?",
                "Take all 13. Babur falls to 15 but keeps both Golems and the Troll for a 17-point counterattack."),
            "el1-orders": ("Babur", 14, "15 / 27", "Can you deal 17 damage with eight ether and leave a guard?",
                "Give Lethal Lightning to the 4/8 and Joon Gauntlets to the 4/6. Send both with the Troll for 17. Restless leaves the Golems ready to block."),
            "el1-cyclops": ("Babur", 24, "7 / 4", "A Cyclops guards the last four health. Which Golem gets the new equipment?",
                "The 7/10 is pinned by Big Shell. Give Lethal Lightning and Blue Troll Hide to the 5/8. It survives two casts of Ingos Lightning and takes down the Cyclops."),
            "el1-hold": ("Eila", 15, "5 / 28", "A Troll and a 12/9 Cyclops attack. Can your blockers kill the Cyclops and keep Eila alive?",
                "Send the Acid Toad against the Troll. Stack both Shamans, the Sentry and the Pack Leader on the Cyclops. Lethal Lightning leaves Eila at two."),
            "el1-harpy": ("Zak", 16, "16 / 32", "How can you kill the 3/4 Evileye and a second creature, then spend two ether on a portal?",
                "Pay three for Fire Arrow with Extra Targets. Aim at the Evileye. The Harpy’s two damage finishes it. Put Teleportation on Tka Rik."),
            "el2-pack": ("Eila", 6, "34 / 34", "Your Hyena grows with every other death. Which guard will you remove first?",
                "Hit the ready Brigand Chieftess with Gipath Fireball. Her death grows the Hyena to 5/4. Attack with the Hyena and the Archer for seven."),
            "el2-shaman": ("Eila", 12, "13 / 4", "Play the Orc Shaman. Can you force four damage through a lone Cyclops?",
                "Strengthen the Hyena to 8/7. Send it and the 4/5 Sentry. Even if the Cyclops blocks the Hyena, the Sentry deals the last four."),
            "el2-storm": ("Rinas", 13, "10 / 24", "You have eight ether. Which enemy needs a Banshee shot before the lightning?",
                "Shoot the 6/5 Hyena with the Banshee, then cast Celestial Lightning. Only the enemy Unicorn survives. Send yours for five."),
            "el2-draw": ("Rinas", 15, "6 / 19", "Cast Clairvoyance. Which creature lets you survive the next attack with six health?",
                "Take Blue Troll. Summon it and the Royal Deer, then attack with the Unicorn. The Troll, Deer and Banshee can cover the next three attackers."),
            "el2-guard": ("Rinas", 16, "6 / 14", "Three creatures attack. Can you block all three and keep the Troll?",
                "Send the Troll against the Sentry, the Deer against the Unicorn and the Banshee against the Archer. The wounded Troll survives by one."),
            "el2-bow": ("Fayrakh", 7, "31 / 34", "One ether left. Is shooting a Royal Deer worth giving Rinas two more ether?",
                "Give the Acid Toad a Crystal Crossbow and fire at the Deer. The shot saves one health but gives Rinas two extra ether next turn."),
            "el2-channel": ("Vitals", 1, "43 / 52", "Can you bring out a 6/6 Mantis with only two ether?",
                "Pay nine health with Channel and summon the 6/6 Mantis. You start the next turn with 34 health and an attacker already in play."),
            "el2-mantis": ("Vitals", 15, "15 / 40", "Can you erase a 25-health deficit before the Hyena attacks again?",
                "Summon a fifth Mantis and send the four ready ones. The Shaman stops one. The other three drain 16 health and put you ahead 31 to 24."),
            "el2-flower": ("Babur", 23, "4 / 4", "Two allies carry Big Shell. Which one would you free with White Flower?",
                "Free the 7/8 Golem. It keeps both friendly enchantments and Babur heals to six. Send it with the Troll, the Bridge Keeper and one Archer."),
            "el2-siege": ("Babur", 28, "6 / 4", "Your army took four damage. How can you block the Cyclops and still deal four next turn?",
                "Block the Cyclops with the wounded Troll. Put an Armadillo Mother on each other attacker. Five damage gets through. Babur lives at one and the Troll regenerates."),
            "el2-bones": ("Hermit", 9, "31 / 34", "The Armadillo Mother died. Can you use her Shell Bones to make a 1/5 blocker and keep Ingos Lightning?",
                "Summon the Watchdog. Give it Shell Bones and Brissen’s Helm. It can block an Elusive attacker. Your last five cards all fit, including Ingos Lightning."),
            "el2-amulets": ("Kir · LiA", 10, "31 / 25", "The Shadow already carries an Amulet. How hard can you hit this turn?",
                "Add a second Ominous Amulet and strengthen the Shadow with the Shaman. Send the 10/6 Shadow and 1/1 Wisp for 11. Losing the Shadow will cost four health."),
            "el2-rod": ("Kir · LiA", 14, "15 / 3", "Acid Fog just cleared your army. With the enemy at three health, what will you bring back with the Rod?",
                "Use the Claw’s discount on Blue Troll, then recover Magician’s Shadow with the Rod. Kir heals to 18. The Shadow can supply a fresh Claw for Tka Rik."),
        }
        for key, (hero, turn, health, prompt, play) in samples.items():
            edition, tag = key.split("-", 1)
            image = args.screens / f"{edition}-turn-{tag}.png"
            save = args.positions / (key+".json")
            launcher = args.positions / (key+".cmd")
            if not all(path.is_file() for path in (save, launcher, image)):
                continue
            state = json.loads(save.read_text(encoding="utf-8-sig"))["state"]
            values = " / ".join(str(int(h["health"])) for h in state["heroes"])
            if int(state["turn_serial"]) != turn or health != values:
                parser.error(f"{save} does not match the recorded decision")
            screens.append(dict(url=relative(image), scene=f"turn-{tag}-{edition}",
                                label=f"{edition.upper()} · {hero} · Turn {turn} · {health} health",
                                prompt=prompt, play=play, launcher=launcher.name, folder=relative(args.positions)+"/"))
            previous = args.screens / f"{edition}-turn-{tag}-before.png"
            if previous.is_file():
                screens[-1]["before"] = relative(previous)
            example = {"el1-harpy": "el1-portal.png", "el2-bones": "el2-watchdog.png",
                       "el2-flower": "el2-freed.png", "el2-siege": "el2-defence.png"}.get(key, f"{edition}-turn-{tag}-play.png")
            if (args.screens / example).is_file():
                screens[-1]["example"] = relative(args.screens / example)
    if args.screens:
        # Optional recordings captured in the game. A media fragment takes
        # a saved turn straight to its decision, past the preceding example.
        clips = {
            "forest.mp4": ("scale", "scale-small", "charge"),
            "forest.mp4#t=4.367": ("turn-pack",),
            "choices.mp4": ("shaman", "hyena", "turn-shaman"),
            "choices.mp4#t=11.067": ("choice", "turn-draw"),
        }
        shots = {screen["scene"]: screen for screen in screens}
        for clip, views in clips.items():
            name, marker, start = clip.partition("#")
            path = args.screens / name
            if path.is_file():
                for view in views:
                    if view+"-el2" in shots:
                        shots[view+"-el2"]["clip"] = relative(path) + marker + start
    for k, card in cards.items():
        if args.art:
            path = args.art / ("LiA" if k.startswith("IL") else "EI") / "portraits" / (k[1:]+".webp")
            if path.exists():
                card["image"] = relative(path)
    related = [[name, relative(target)] for name, target in args.related]
    model = json.dumps(dict(title=args.title, related=related, series=series, books=books, factions=FAC, cards=cards, runes=runes, screens=screens),
                       separators=(",", ":"), ensure_ascii=False).replace("<", "\\u003C")
    template = Path(__file__).with_suffix(".html").read_text(encoding="utf-8")
    (args.out/"index.html").write_text(template.replace("/*ALL0DS*/null",model), encoding="utf-8")
    print(args.out/"index.html")


if __name__ == "__main__":
    main()
