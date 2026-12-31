# Hosting the browser version

The browser version is a static site: the files in `public/` (or in the `…-web.zip` release). It needs:

- **HTTPS**, or `localhost` for testing. The page uses a service worker, which browsers only allow in a secure context.
- **Cross-origin isolation.** Every response must carry `Cross-Origin-Opener-Policy: same-origin` and `Cross-Origin-Embedder-Policy: require-corp`. The page reads the player's stored game files through a `SharedArrayBuffer`, which browsers only provide on isolated pages. The included `_headers` file sets these headers on hosts that read it (Cloudflare, Netlify).
- **The WebAssembly type** for `index.wasm` (`application/wasm`).

## Cloudflare Workers

This repository deploys with `wrangler.toml`: Workers static assets serve `public/`, and `worker.js` adds the isolation headers. Cloudflare rejects single files over 25 MiB, so the engine binary is stored as `index.wasm.part0`, `index.wasm.part1`, … and listed in `parts.json`; `worker.js` streams the parts back together as `index.wasm` with its full size.

`worker.js` also runs the online play relay at `/relay`. A host opens a room with a six-letter code and guests join it by that code, so nobody has to open a port and the browser build can play online. Each room is a Durable Object (`RelayRoom`, bound as `RELAY` with a SQLite-backed migration in `wrangler.toml`) that only passes messages between the players in it. A self-hosted copy of the game can point at another relay with the `DEMIURGES_RELAY` environment variable, for example `ws://127.0.0.1:8787/relay` while `npx wrangler dev` runs. `tools/network_check.gd -- --relay=ws://127.0.0.1:8787/relay` tests every online mode through such a relay, and `tools/strategic_check.gd` the strategic games of three to eight people.

The game sends the relay a short `ping` every 20 seconds, which it answers without waking the room, so a quiet duel is not taken for a dead connection. Every player also names a secret for their seat; one who lost the connection comes back with it and takes the place of the old connection. `wrangler.toml` turns on Workers Logs for what the relay writes: when a connection opened, closed or was replaced, its close code and how long it lasted, with a piece of the room's internal id. Room codes, names and addresses are not logged.

`/ladder` is the server of rated games: accounts, finding opponents, results and the table of ratings. Its rules are plain code in `ladder.js` (`node tools/ladder_check.mjs` tests them), run by one Durable Object (`LadderRoom`, bound as `LADDER`) with its own SQLite tables. An account is a nickname and the hash of a key that only the player has. The address a nickname was made from is kept for a day as a salted hash, to limit how many can be made. The games themselves still run through the relay. `DEMIURGES_LADDER` points the game at another server, for example `ws://127.0.0.1:8787/ladder`. `tools/network_check.gd` with `--ladder=` and `tools/online_capture.gd` play rated games on such a local server; start it with `npx wrangler dev --var LADDER_NAMES:1000`, and never point them at the live site.

`/heroes` shares the heroes of the Ether Expedition who beat an act's guardian (`heroes.js`, tested by `node tools/heroes_check.mjs`). It runs in the same Durable Object, because a hero belongs to an account of the rated games and is deleted with it. The game sends JSON by POST: `who` and `name` for the nickname, `send` for a hero, `meet` for a few of other players. A hero is stored as the seed and choices of the journey, under 2 KB, one per account and act. The server checks only that this has the shape of a journey; the receiving game replays it by the rules. `score` sends the choices of a finished journey, from which the server counts the points itself, and `board` returns the best 50 of a day or of all ordinary journeys. An account has one row per board, its best. Daily boards are kept for 40 days. The server cannot check that a duel was really won. The game finds the address from `DEMIURGES_LADDER`, and checks run without a window never use it unless that variable is set. With a local server, `tools/expedition_rivals_check.gd` plays two players who meet each other's hero, and `tools/expedition_records_check.gd` compares the points of the game and the server.

## Testing on your computer

```sh
python3 tools/serve_web.py public
```

Then open `http://localhost:8060/`. The script adds the isolation headers and joins split files using `parts.json`.

## Building it

```sh
python3 tools/export_mobile.py web --output build/web
python3 tools/prepare_web_host.py --source build/web --output public
```

The first command exports the engine with the Web preset and adds the page's local-file support, icons, the service worker and `_headers`. The second splits files over 25 MiB and writes `parts.json` next to `public/`.

The wiki at `/wiki/` is a separate static site in `public/wiki`, built by `python3 tools/build_wiki.py` and kept when `prepare_web_host.py` replaces the export; see [the wiki guide](wiki.md).

Players' game files never reach the server: they are imported and stored in the player's own browser.
