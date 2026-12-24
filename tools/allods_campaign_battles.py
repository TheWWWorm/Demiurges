#!/usr/bin/env python3
"""How hard the battles of the Allods campaign are.

Plays chapters with tools/allods_campaign_play.gd (--battles=measure): the hero
walks the steps of tools/allods_campaign_decks.json, so every battle is met with
the level, deck, skills and runes he has there. In them he spends what he finds
and improves his deck in every chapter, as a player would. The layouts' own
"playthrough" keeps the deck of chapter 2: with it chapter 4 is far too hard. Each battle is played many times by the game's
stronger opponent on both sides, split over processes, and then won.

  python tools/allods_campaign_battles.py --godot GODOT --appdata DIR
      [--chapters 1-4] [--difficulty 0,1,2] [--games 24] [--jobs 28]
      [--engine-ms N] [--from-save] [--csv FILE]

--appdata: a folder like %APPDATA% with Godot/app_userdata/Etherlords Duel/
profiles.json; every process gets a copy, so no real save is touched.
--from-save starts with the hero of the campaign autosave in that folder.
"""
import argparse
import collections
import csv
import os
from pathlib import Path
import re
import shutil
import statistics
import subprocess
import sys
import tempfile
import time

ROOT = Path(__file__).resolve().parents[1]
USER = Path('Godot/app_userdata/Etherlords Duel')
LINE = re.compile(r'^BATTLE (\S+)/(\d+) (\S+) difficulty=(\d) game=(\d+) first=(\w+) winner=(\w+) turns=(\d+) life=(-?\d+)/(\d+) foe=(-?\d+)/(\d+) ended=(\w+)')


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument('--godot', required=True)
    parser.add_argument('--appdata', type=Path, required=True)
    parser.add_argument('--chapters', default='1-4')
    parser.add_argument('--difficulty', default='0,1,2')
    parser.add_argument('--games', type=int, default=24)
    parser.add_argument('--jobs', type=int, default=max(1, (os.cpu_count() or 4) - 4))
    parser.add_argument('--engine-ms', type=int, default=0)
    parser.add_argument('--limit', type=int, default=3000, help='seconds for one process')
    parser.add_argument('--from-save', action='store_true')
    parser.add_argument('--csv', type=Path)
    parser.add_argument('--steps', type=Path, default=ROOT / 'tools/allods_campaign_decks.json')
    parser.add_argument('--extra', action='append', default=[], help='passed on to the player script')
    args = parser.parse_args()
    sys.stdout.reconfigure(encoding='utf-8')
    first, _, last = args.chapters.partition('-')
    difficulties = args.difficulty.split(',')
    shards = max(1, min(args.games, args.jobs // len(difficulties)))
    waiting = [(d, shard) for d in difficulties for shard in range(shards)]
    running = []
    rows = []
    problems = collections.Counter()
    with tempfile.TemporaryDirectory(prefix='allods-battles-') as scratch:
        while waiting or running:
            while waiting and len(running) < args.jobs:
                difficulty, shard = waiting.pop(0)
                home = Path(scratch) / f'{difficulty}-{shard}'
                (home / USER).mkdir(parents=True)
                for name in ('profiles.json', 'settings.json', 'allods.json', 'allods-campaign-autosave.json'):
                    if (args.appdata / USER / name).is_file():
                        shutil.copyfile(args.appdata / USER / name, home / USER / name)
                command = [args.godot, '--headless', '--path', ROOT / 'game', '--script', ROOT / 'tools/allods_campaign_play.gd', '--',
                           '--capture=x.png', '--capture-after=9999999', '--no-movies', f'--chapter={first}', f'--to={last or first}', '--battles=measure',
                           f'--difficulty={difficulty}', f'--games={args.games}', f'--shard={shard}/{shards}', f'--limit={args.limit}', '--speed=10',
                           f'--steps={args.steps.resolve()}', *args.extra]
                if args.from_save:
                    command.append('--from-save')
                if args.engine_ms:
                    command.append(f'--engine-ms={args.engine_ms}')
                log = open(home / 'log.txt', 'w+', encoding='utf-8', errors='replace')
                process = subprocess.Popen([str(part) for part in command], stdout=log, stderr=subprocess.STDOUT, env={**os.environ, 'APPDATA': str(home)})
                running.append((process, log, time.time()))
            time.sleep(0.5)
            for entry in list(running):
                process, log, began = entry
                if process.poll() is None:
                    if time.time() - began < args.limit * 3:
                        continue
                    process.kill()
                    process.wait()
                    problems['a process was stopped at the time limit'] += 1
                running.remove(entry)
                log.seek(0)
                ended = False
                for line in log:
                    found = LINE.match(line)
                    if found:
                        rows.append(found.groups())
                    elif line.startswith('PROBLEM '):
                        problems[line[8:].strip()] += 1
                    ended = ended or line.startswith('PLAYED ')
                if not ended:
                    problems['a process ended early'] += 1
                log.close()
    fights = collections.defaultdict(list)
    for row in rows:
        fights[(row[0], int(row[1]), row[2], int(row[3]))].append(row)
    print(f'{"battle":44} {"level":7} {"won":>5} {"games":>5} {"turns":>5} {"life left":>9} {"foe left when lost":>18}')
    names = ('Easy', 'Normal', 'Hard')
    for (chapter, number, foe, difficulty), games in sorted(fights.items(), key=lambda item: (item[0][0], item[0][3], item[0][1])):
        won = [game for game in games if game[6] == 'player']
        lost = [game for game in games if game[6] != 'player']
        life = statistics.mean(max(0, int(game[8])) / max(1, int(game[9])) for game in won) if won else 0
        foe_left = statistics.mean(max(0, int(game[10])) / max(1, int(game[11])) for game in lost) if lost else 0
        turns = statistics.median(int(game[7]) for game in games)
        print(f'{f"{chapter}/{number:02d} {foe}"[:44]:44} {names[difficulty]:7} {len(won) / len(games):5.0%} {len(games):5} {turns:5.0f} {life:9.0%} {foe_left:18.0%}')
    for text, count in problems.most_common():
        print(f'PROBLEM x{count}: {text}')
    if args.csv:
        with args.csv.open('w', newline='', encoding='utf-8') as stream:
            writer = csv.writer(stream)
            writer.writerow('chapter number foe difficulty game first winner turns life life_full foe_life foe_full ended'.split())
            writer.writerows(rows)


if __name__ == '__main__':
    main()
