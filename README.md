# Demiurges

<img src="https://raw.githubusercontent.com/TheWWWorm/Demiurges/main/game/icon.png?v=269c806a4b1a" alt="Demiurges" width="160">

Play **Etherlords** («Демиурги», Nival, 2001) and **Etherlords II** («Демиурги II», 2003) on Windows, Linux, macOS, Android, or in your browser.

**[Play in your browser](https://demiurges.wwworm.com/) · [Download](https://github.com/TheWWWorm/Demiurges/releases/latest) · [Wiki](https://demiurges.wwworm.com/wiki/en/) · [Вики](https://demiurges.wwworm.com/wiki/ru/)**

Demiurges is a fan-made Godot engine for the two games. It loads their campaigns, maps, creatures, spells, art, music, and dialogue from your own game files. The GOG editions are tested. Install either game or both and switch between them from the main menu.

## Screenshots

Captured in the engine at 3840×2160 with path tracing, sharper icons, interface art and 3D textures, from the Russian editions of the games.

![A Kinet hero on a unicorn by a snowy shrine on an Etherlords II adventure map](docs/screenshots/adventure-map-snow.jpg)
![A winged Kinet hero faces Chaot warriors and a fire spell in the Chaot city](docs/screenshots/battle-kinet-vs-chaots.jpg)

**Autochess**

![A round of Autochess: two full armies clash in the desert](docs/screenshots/autochess.jpg)

## What's new in [0.63.0](https://github.com/TheWWWorm/Demiurges/releases/tag/v0.63.0)

- **Etherlords I multiplayer.** Host a random map for two to four players, check castle choices together and resume a saved match. Taking a seat during a lobby refresh no longer crashes the game. Map previews show roads and terrain more clearly.
- **Online duels.** After a disconnect, players can recover missed moves and confirm the result even if the duel has just ended.
- **Battles.** Queued spells now wait for traps and summons to finish. This fixes a stall in the Chapter 3 fight with three Vital Bee Hives. Hovering over a phase button leaves it raised. Damage and healing numbers start at the health marker, glows follow moving creatures, and the Cyclops settles back to sleep after throwing a rock.
- **Etherlords II maps.** Visible monsters appear on the minimap again, and the arrow follows the map view. Bridges stay above riverbanks, and fallen monsters remain on their encounter tiles.

[Full changelog](CHANGELOG.md#0630)

## Play in your browser

**[Play at demiurges.wwworm.com](https://demiurges.wwworm.com/)** - nothing to install. Open the page, press **Play** and choose one of:

- the GOG offline installer (`setup_etherlords*.exe`). It is **not run**: the browser unpacks the game files from it once and checks each one. This takes a few minutes and needs about 1.5 GB (Etherlords) or 3 GB (Etherlords II) of browser storage;
- the folder of your installed game (the one containing `Resources` and `Campaigns`), in desktop browsers;
- a game data pack (`.elpack`), if you made one.

Repeat this for the other game to keep both. Your files are never uploaded: the game reads them on your own device and keeps its copy in your browser's storage, so the next start is quick.

### Make a data pack (`.elpack`)

A data pack is your installed game in one file. It is optional, and the quickest way to bring the game to an Android phone or another browser. Any installed copy works: Steam, GOG or a disc version. The pack keeps that copy's language, so for Russian texts and voices make it from a Russian installation.

1. On your computer, install [Python 3.9 or newer](https://www.python.org/downloads/) and save [`tools/prepare_game_data.py`](tools/prepare_game_data.py) from this repository to a folder of its own (not the game folder).
2. Find the game folder, the one containing `Resources` and `Campaigns`. In Steam: right-click the game, **Manage → Browse local files**.
3. Open a terminal in the script's folder and run the script with the game folder and a name for the pack. Make one pack per game:

   ```powershell
   # Windows
   py -3 prepare_game_data.py "C:\Program Files (x86)\Steam\steamapps\common\Etherlords II" Etherlords2.elpack
   ```

   ```sh
   # Linux, macOS
   python3 prepare_game_data.py "/path/to/Etherlords II" Etherlords2.elpack
   ```

4. Copy the `.elpack` file to the phone (USB cable, memory card or your own cloud storage), start Demiurges and choose the file on the game files screen, or on the page in the browser version.

The installer and the pack hold your own game files, so keep them to yourself.

The browser version needs WebGL 2 and a desktop-class browser or a recent phone with plenty of memory. Unpacking a large game in the browser needs a lot of memory for a short time; if it fails on a phone, use a data pack. Intro and ending videos are not played in the browser yet. Browsers can clear their storage, so keep your installer or pack.

## Download and install

Download the package for your system from the [Releases](https://github.com/TheWWWorm/Demiurges/releases) page.

- **Windows (x86-64):** choose the **Windows launcher** link at the top of the latest release. Extract the entire ZIP into a folder, run `Demiurges Launcher.exe`, and choose **Install Demiurges**. There is one launcher ZIP for both fresh installations and automatic updates. Graphics are checked automatically after installation. The optional full Windows ZIP includes the game for offline installation. The launcher also offers startup graphics settings and a Compatibility recovery launch. Original Etherlords files are still required. Its EN/RU switch defaults to the system language and remembers your choice. It needs .NET Framework 4.8 or newer, included in recent Windows 10 and Windows 11 installations. The program is not signed, so Windows SmartScreen may warn about an unrecognised app; choose **More info → Run anyway**.
- **Linux (x86-64):** extract the archive and run `Demiurges.x86_64`. If your file manager dropped the executable permission, run `chmod +x Demiurges.x86_64` first.
- **macOS (Apple silicon and Intel, one universal app):** extract the ZIP and open `Demiurges.app`. The app is not notarized by Apple, so macOS blocks the first start: close the message, open **System Settings → Privacy & Security**, scroll down and choose **Open Anyway**. If macOS says the app **is damaged and can't be opened**, you have an older download: get the current ZIP, or type `xattr -dr com.apple.quarantine ` in Terminal with a space at the end, drag the app into the window, and press Return. Then open the app as usual. The same steps are in `README - macOS.txt` in the ZIP.
- **Android 7+ (ARM64 / x86-64), preview:** install the APK; allow your browser or file manager to install apps when it asks. On first start, choose a game data pack (`.elpack`, see [Make a data pack](#make-a-data-pack-elpack)) or the GOG installer (`setup_etherlords*.exe`), which is unpacked without being run. Unpacking the installer takes longer on a phone than on a computer; a data pack is quicker still.
- **Browser (WebGL 2):** nothing to download; [play the hosted version](https://demiurges.wwworm.com/), see above.
  To host the browser version yourself, use `…-web.zip`. It needs HTTPS (or `localhost`) and the `Cross-Origin-Opener-Policy: same-origin` and `Cross-Origin-Embedder-Policy: require-corp` headers (included in its `_headers` file); see [hosting the browser version](docs/hosting.md).

## Getting started (desktop)

1. Start the engine.
2. Choose **Etherlords I** or **Etherlords II** at the top of the game files screen, then one of:
   - **Choose the … game folder…**, then the folder of your installed game, the one containing `Resources` and `Campaigns`;
   - **Choose installer or data pack…**, then the GOG offline installer (`setup_etherlords*.exe`) or a data pack (`.elpack`). The installer is **not run**: the engine unpacks the game files from it once (usually well under a minute) and keeps them in its own data folder, so the installer is not needed afterwards.
3. Your choice is remembered. The original start-up videos play, then the main menu opens.

**Optional duel playtest.** In builds with [The Book of the Allods](docs/allods.md), open **Evil Islands (beta)** at the main menu's top left to set up your own files; the decks then appear in Duel. Either Etherlords game works. Lost in Astral adds three more leaders and is optional. With Etherlords II there is also a voiced story campaign, **The Unlocked Door**, in the campaign menu.

The main menu shows **Etherlords I** and **Etherlords II** under its buttons: click one to switch games. The game you played last opens at the next start. A game you have not added yet says **not installed — add…** and opens the game files screen for it. **Options › Remake settings › Game files…** opens the same screen to add a game, switch, or remove one; removing a game keeps its saves and settings, and never deletes an installed game folder.

You can also unpack the installer yourself with the included Python tool (it needs [innoextract](https://constexpr.org/innoextract/)), which registers the result:

```sh
python3 tools/import_game.py el1 /path/to/setup_etherlords.exe --dest /path/to/Etherlords
python3 tools/import_game.py el2 /path/to/Etherlords2
```

## What you can play

- **Both campaigns** of each game, with the original maps, dialogue, scripted events, shops, buildings, heroes, experience and level-ups, resource sites and spellbook management. Chapters follow the original order and branches.
- **Single missions** and seeded random maps in Etherlords I, and the Etherlords II tutorial.
- **Random maps** in Etherlords I. Open **Random map…** in **Single Mission** to play against the computer or in **Strategic multiplayer** to host a match for two to four players. Seeded worlds can include ships, harbors, and naval routes. See the [random map guide](docs/first_random_maps.md).
- **Duels**: the original Duel screen with its presets and hero editor, practice battles against the computer and local hot seat for two players. Etherlords II duels can be replayed.
- **Tactical puzzles** in both games. Search **Crucible** (English) or **Горнило** (Russian) for the new Expert collection: short combinations with an ordinary victory objective and a maximum of three own turns. [Crucible guide](docs/puzzle_crucible.md).
- **Random tactical challenges** in both games. Open **Puzzles → Random challenge** for twenty-three registered tactical families across both editions, verified winning strategies for accepted challenges, variety that compares actual solution patterns, three-stage hints and shareable codes. New challenges use hand-size damage, death accounting, ordered grave recovery, and Etherlords II aspect tolls. The optional **Master** tier adds genuine two-turn plans against hostile replies, including removal and changing creature control. **Tactical hint** can check your current position after an unexpected reply. [Random puzzle guide](docs/random_puzzles.md).
- **Combat** with the original creatures, spells, abilities, enchantments, artifacts and battlefields of both games, including automatic combat.
- **Automatic battle camera**: spells, the first blow of a fight and the winner get close-ups along the games' own camera tracks before the view returns to yours. **Camera dynamics** in Options sets how often they happen, and the numbers over creatures can be hidden during close-ups. Moving the camera yourself ends a close-up at once.
- **Original interface**: the main menu, campaign and mission screens, Options, saving and loading, the map interface and the battle screen use the games' own art and texts.
- **Language**: texts come from your copy of the game.

To import an original custom duel preset, copy its `.prs` file into the remake's `user://duel/el1` or `user://duel/el2` folder for the matching game, alongside the remake's `.json` decks. Open Duel to convert it into an editable preset. The source is kept as a `.prs.imported` backup, and any existing JSON preset with the same name takes precedence. On Windows, `user://` is normally `%APPDATA%\Godot\app_userdata\Etherlords Duel`.

In Etherlords II duels, resource level 4 has a larger budget and level 5 has unlimited resources. Level 6 also lets you mix playable spells and creatures from every faction, including neutral cards, and use as many copies as you like in the 16-card deck.

## Wiki

The [**Demiurges wiki**](https://demiurges.wwworm.com/wiki/) is free to read without game files, an account or the engine. Its encyclopedia has a page for every creature (with a picture), sorcery, enchantment, artifact, skill and specialization of both games. Its guides explain installing, controls, combat rules and phases, spells and creatures, the campaigns, duels, options and the differences from the originals, in English and [Russian](https://demiurges.wwworm.com/wiki/ru/). Good starting points: [installing the game files](https://demiurges.wwworm.com/wiki/en/installing), [controls](https://demiurges.wwworm.com/wiki/en/controls), [how a battle works](https://demiurges.wwworm.com/wiki/en/combat) and [turn and phases](https://demiurges.wwworm.com/wiki/en/combat-phases). The same articles open in the game: **Wiki** on the main menu or **F6** on any screen. See [the wiki guide](docs/wiki.md) to edit or rebuild it.

Creature pages in the in-game wiki can play the installed game's attack, death, and other available animations with their own sounds.

## Ether Expedition

With Etherlords II installed, select **Expedition** on the main menu for a three-act deck-building run. Choose your route through fights, merchants, camps and twenty-two encounters. Each hero opens two more starting books by defeating guardians. A starting relic and a faction study path help shape your book; elite opponents offer stronger rewards, and guardians teach combat powers such as sacrifice for ether, graveyard revival and spell-driven draws. Encounters and descriptions draw on the repository’s Etherlords wiki in English and Russian. The Mirror, Forge and Anvil let you inspect spell exchanges before paying.

New runs use **rules version 18**. Seven difficulty levels, from Traveller to Trial VI, each add a rule. White Lord or a rival hero of another race waits at the end, and three shards found on the way open a fourth act beyond. The opponent who ends a journey returns in the next one, guarding the book you lost. An act's gate may also be held by a hero who beat its guardian before, your own or another player's, with everything they had then; the game asks for a nickname on your first visit. Everyone shares one **daily road** with its own two rules, and **Past journeys** keeps the last 50. You start every duel at full life; the road raises or lowers your maximum life. Inscribe spells with **Cast** and **Death** effects, raise a champion, gather pages of all four races or a book of a single theme, strengthen your sorceries with spell potency, or shrink the book to a few pages that keep coming back.

The **Artifact Constructor** offers unfinished projects: take one to assemble at a later camp, or earn 12 gold sorting salvage. Keep one completed artifact with two charges that persist across duels. An elite reward can supply a finished artifact instead of a relic. Camp assembly or a one-charge refill uses the main action; the final Haven can assemble a project for 28 gold, and merchants recharge one charge for 20, before price modifiers. The damaged Recharger takes maximum life for missing charges. These tools use original spells and the shared artifact-use limit; they do not refill after every battle.

Keep up to two spells in reserve. Rearranging them at camp is free and leaves time for one main action; the final Haven also allows free swaps. Prepare or set aside learned powers at either stop before committing to the next fight. Library pages can go straight into your book. Card previews show what changes, while full costs, copy counts and charges remain in the Spellbook panel.

Spend a camp action rehearsing one spell from your active book, and it can occupy one of the normal five opening-hand slots, with its usual casting cost and charges. The **Shrine of Knowledge** offers the lesson instead of a 12-gold copying job; the final Haven charges 24 gold before merchant modifiers, paid only when you confirm. Set preparation aside or enable it again for free at camp or the Haven. The lesson survives reserve swaps, works while the spell is prepared and in the active book, and clears when its last owned copy is lost. Spirits can find its first Spirits in Act I. Caravan wares can be inspected before accepting the guiding job, and the late Archive avoids charging for a path change with no remaining effect.

**Resume expedition** restores the current room and combat state, including future battle randomness. A failed save pauses play until **Retry Save** succeeds. Active duels cannot be restarted. Runs started under earlier rules keep them; start a new run for the new ones. See the [Expedition guide](docs/expedition_expansion.md) and [lore sources](docs/expedition_lore_sources.md).

## Adopt a Creature

Open **Options → Gameplay → Twitch · Adopt a Creature** to add up to five names by hand or connect a Twitch channel on a configured desktop build. Viewers type `!join` once to follow a friendly creature in duels and Autochess, one per battle. `!deaths` shows how many they have lost, and `!leave` drops out. [Setup and rotation rules](docs/twitch.md).

## Autochess

With Etherlords II installed, select **Autochess** on the main menu. Nine heroes recruit Etherlords II creatures from one shared pool, evolve three copies into stronger forms, combine faction alliances and fight real-time battles on the game's battlefields; the last hero standing wins. Creature stats come from the originals' Power and Toughness, their abilities are adapted to real time, and rewards after neutral rounds are the game's own enchantments and artifacts. Play against eight computer heroes or online with a room code or by address. See [Autochess](https://demiurges.wwworm.com/wiki/en/autochess) in the wiki.

## Multiplayer

Duels in both games, Etherlords I strategic games for up to eight people and online autochess can be played through an online room code (no ports to open, also in the browser) or, in native builds, over LAN and direct IP. A duel or autochess player whose connection drops can join again and take their seat back. See the [multiplayer guide](https://demiurges.wwworm.com/wiki/en/duel) for supported map actions and connection details.

## Current limitations

The engine is still in development. Things you may notice:

- The darkening of a few large spells is an approximation, and the exact moment some ability effects start may differ slightly from the originals.
- A few rare messages are still shown in English, mostly in the Duel editor and in error messages.
- Computer opponents follow the original's approach but are not an exact copy of its decisions. As in the original, they never answer alliance or trade offers.
- Etherlords II map particle effects use approximate sizes and blending.
- The campaigns are tested screen by screen and system by system, not yet by playing every chapter from start to finish. Please report anything that blocks progress.
- Saves and replays of the original games cannot be loaded; the engine keeps its own.
- Touch controls have not yet been tried on real phones and tablets, only in testing. The interface keeps the original layout, so on a small phone screen text and buttons are small.

Please report problems on the [Issues](https://github.com/TheWWWorm/Demiurges/issues) page. The wiki lists [known gaps](https://demiurges.wwworm.com/wiki/en/troubleshooting) and [differences from the originals](https://demiurges.wwworm.com/wiki/en/differences).

## Controls

The wiki has the [full controls](https://demiurges.wwworm.com/wiki/en/controls) and [combat rules](https://demiurges.wwworm.com/wiki/en/combat). **F6** opens the wiki in the game.

The original controls work as in the games. A few useful keys:

| Key | Battle | Map |
|---|---|---|
| Left click | choose a spell, creature or target | move, talk, visit or attack |
| Space | skip the current presentation | continue a conversation |
| Ctrl+E (EL1) / Tab (EL2) | end the current phase | — |
| Esc | cancel targeting, or open the game menu | close a window, or open the game menu |
| F5 / F9 | quick save / quick load | quick save / quick load |
| Right drag, wheel | turn and zoom the camera | turn and zoom the camera |
| R | reset the camera | |
| W A S D, arrows | | move the camera |
| H or Home | | follow the selected hero |
| I / K | | spellbook / skills (first game) |
| N | | end the turn (first game) or the day (second game) |

**Touch screens** (phones, tablets and touch browsers) have their own controls:

| Gesture | Battle | Map |
|---|---|---|
| Tap | as a left click | as a left click |
| Touch and hold | right click; on a button, its tooltip | right click (Etherlords II: the information panel while held) |
| Drag with one finger | turn the camera | move the map |
| Drag or twist with two fingers | turn and tilt the camera | turn and tilt the camera |
| Pinch | zoom | zoom |

A small bar at the top of the screen gives **Back** (Esc) everywhere, **Camera** (reset) in battle and **Save** / **Load** (quick save and load) on the map. On Android the Back button also works as Esc.

Press the **grave/tilde** key under **Esc** (**Ё** on a Russian keyboard), press **F10**, or tap **Console** on a touch device to open the developer console. In a mission or local battle, choose **Enable commands** or enter `EtherRevelation`. **Help** lists the available commands. **Tab** completes a suggestion, **Enter** runs it, and the up and down arrows recall earlier commands. Use **Find** to filter output and **Copy** to copy it. Press **Esc** or the console key to close the panel. Game commands are disabled in network duels.

## Saves and settings

Saves and settings are kept in the engine's user folder:

- **Linux:** `~/.local/share/godot/app_userdata/Etherlords Duel`
- **Windows:** `%APPDATA%\Godot\app_userdata\Etherlords Duel`
- **macOS:** `~/Library/Application Support/Godot/app_userdata/Etherlords Duel`
- **Browser:** in the browser's storage for this site. Clearing the site's data removes them.
- **Android:** in the app's private storage. Uninstalling the app removes them.

The folder keeps its earlier name, `Etherlords Duel`, so existing saves continue to work.

In Etherlords I, **AI fights neutral monsters** is off by default. Enable it on the difficulty screen to have Living world computer heroes forecast and play neutral fights. This also rebalances ordinary field guards. The easiest difficulty is recommended for this option.

In **Remake settings**, **Terrain detail** adds subtle texture contrast and surface relief to adventure-map ground, and fine grain from the original detail textures to battle ground where available. **Enhanced water** adds ripples, a subtle sky tint and foam along adventure-map shores. **Soft shadows** smooths sun-shadow edges in battles and on Etherlords II maps. All three start off and can be changed during play.

**Day/night cycle**, in **Remake settings → Graphics**, is enabled by default on outdoor adventure maps and duel arenas in both games. Use **Time of day preview** to compare day, sunset, night and dawn, or choose the **Live cycle**, whose **Day length** is 3, 7, 10 (default) or 15 minutes. Dungeons, enclosed halls and the Ether plane keep their own lighting. The visual clock carries through map encounters, continues while playing underground and pauses in menus. The cycle adjusts world colours and brightness below the interface; it does not change the game calendar or the authored sun and shadows.

**Path-traced lighting** (Remake settings › Graphics) adds real shadows, sky light, light bounced between surfaces and light from fire and spells, on maps and in battles. It needs the **Forward+ (Vulkan)** renderer, chosen on the same tab (the game restarts with it), and a graphics card with ray tracing. **F7** switches it during play. The remake's own screens are shown in the language of your game: Russian for a Russian copy, English otherwise.

## Building from source

Install [Git LFS](https://git-lfs.com/) and run `git lfs pull` after cloning to fetch the desktop menu scene at `game/menu/diamanda.scn`.

The engine source is in [`game`](game). Open it in [Godot 4.8](https://godotengine.org/) and press Play, or export it with the included presets.

GitHub Actions runs the headless smoke suite and compares the live duel rules with a fresh native combat build in both editions. Run the same suites locally with `python3 tools/check_project.py smoke --godot /path/to/godot` and `python3 tools/check_project.py combat --godot /path/to/godot`. They use repository fixtures and need no original game installation. For the full combat parity cases, add `--installed` to the combat command and register both games in Demiurges, or pass their folders with `--el1` and `--el2`.

- **Windows, Linux, macOS:** `godot-4 --headless --path game --export-release "Windows Desktop" ../build/windows/Demiurges.exe`, with `Linux` and `../build/linux/Demiurges.x86_64`, or `macOS` and `../build/macos/Demiurges.zip`. The output path is relative to `game`; create the folder first.
- **Browser:** `python3 tools/export_mobile.py web --output build/web`, then `python3 tools/serve_web.py build/web` and open `http://localhost:8060/`. The Web template's export alone is not enough: this tool also adds the page's local-file support, icons, offline cache and headers.
- **Android:** `python3 tools/export_mobile.py android --output build/android --sdk /path/to/android-sdk --java /path/to/jdk` (needs the Android SDK, a JDK 17 or newer and Godot's Android export templates).

The GOG installer is unpacked by a small compiled library in [`game/native`](game/native), prebuilt for every exported platform in `game/native/bin`. To rebuild it, run `python3 game/native/build.py --zig /path/to/zig --ndk /path/to/android-ndk` ([Zig](https://ziglang.org/) builds the Windows, Linux and macOS libraries, the Android NDK the Android ones). Without the library the engine still imports installers, only much more slowly.

The Godot export templates for 4.8 must be installed. See [the engine overview](docs/engine_overview.md) for how the code is organised.

For the Windows launcher, install Node.js 26 and run `./tools/build_launcher.ps1 -Test`. Use `tools/export_windows.py` and `tools/package_windows.ps1` to produce a complete distribution and signed update packages. Publish releases with `tools/publish_release.ps1`, which automatically includes and verifies the launcher update feed. See [Windows launcher building, packaging and publication](docs/windows_launcher.md).

### macOS package

The macOS app can be exported on Windows, Linux or macOS. It must carry its own signature, or macOS tells players that the download is damaged:

- Keep **Code Signing** in the macOS export preset on **Built-in (ad-hoc only)** (`codesign/codesign=1`).
- Check the export log for `CodeSign` and `MachO` errors. Godot writes the ZIP even when signing fails.
- Do not unpack or change the exported app. Make the package with `python3 tools/package_macos.py build/macos/Demiurges.zip Demiurges-<version>-macos-universal.zip`. It checks the export, keeps the signature and the executable permission, and adds the first-start readme (`docs/macos_first_start.txt`), licenses and import tools beside the app.
- Build the native libraries with `game/native/build.py`, which leaves room for the signature. Do not run `codesign` on a library built any other way: without that room it damages the Intel code, and the verification below does not notice.
- On a Mac, check the final package, then start the app once from a downloaded copy:

```sh
codesign --verify --deep --strict --all-architectures -v "Demiurges.app"
```

### Local threaded PT on Windows

The optional [`tools/run_threaded_pt.ps1`](tools/run_threaded_pt.ps1) runs the live game with a local Godot 4.8 development engine and separate rendering. That engine is stock 4.8 with the three fixes separate rendering needs. The script checks the exact engine hash and the game's required submission/lifecycle interface. First inspect the launch without starting the game:

```powershell
./tools/run_threaded_pt.ps1 -ValidateOnly
./tools/run_threaded_pt.ps1 -GpuIndex 1
```

The helper defaults to the executable under `build/engine-48-threaded/`; `-EnginePath` accepts another location of that same binary. Omit `-GpuIndex` for Godot's automatic choice; the number is Godot's Vulkan index, which can differ from `nvidia-smi`. Index 1 selected the RTX 3090 on the test machine.

This development editor lacks NVIDIA DLSS and AMD FSR SDK features. Use the [SDK export path](docs/windows_launcher.md) for builds with those features. Those exports already use the separate render thread.

## License

The engine's code is licensed under the Apache License 2.0 (see [LICENSE.md](LICENSE.md)); see [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) for third-party components, including the movie decoder under the LGPL 2.1. Etherlords, Etherlords II and all of their content belong to their respective owners and are not part of this project. This project is not affiliated with Nival or the publishers of the games.
