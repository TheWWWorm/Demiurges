# Etherlords I research tree editor

Open `build/research-trees.html` in a browser. The file works offline. It starts with the game's research trees and reopens your latest edits in this browser. **Reset layout** restores the game's tiers and arrows. You can undo a reset.

## What the starting layout includes

The four trees contain 263 research cards and 193 arrows. The editor keeps the submitted column numbers so the layout can be exported again. In the game, shared unlocks sit above the midpoint of their prerequisites and chains stack vertically inside a tier. Click the starting cards below the editor to see the full starting book.

**Compare tiers → Player sketch** uses the original diagrams for comparison. An asterisk marks the five cards absent from those diagrams. All five are included in the game layout.

## Editing

* Choose **Edit tree**. Hover over a card to read its effect, cost and combat stats below the tree. Click to keep a card selected. Double-click for the full card, its connections and its tier history.
* Drag to a **+** to move a card, or onto another card to swap them. The arrows follow the cards. Clicking a card and then a **+** also works.
* Hold **Ctrl** or **⌘** and drag from the prerequisite to the card it unlocks. In **Arrows** mode you can also click the two cards in order. Links can run within one tier and across tiers or banners of the same faction.
* Repeat a connection to remove it, or select a card and use **×** beside a connection. One card can unlock multiple others. An **OR** badge means any one incoming arrow satisfies the card requirement. A cycle is rejected.
* Use **Esc** to cancel an unfinished arrow, **Ctrl+Z** to undo and **Ctrl+Y** to redo. Use **M** for Move and **L** for Arrows.
* Choose **Export JSON** to download or copy all four trees. **Import** accepts either the file or pasted JSON and can be undone. Browser storage for local files varies, so export a copy before moving the HTML file or changing browsers.
* If your browser has a draft from before the player layout, use **Import → Previous draft → Import JSON** to load it. The editor stores the two drafts separately.

## Sharing a layout

The version 1 document has `format` set to `demiurges.research-trees`, `game` set to `EL1` and `prerequisiteRule` set to `any`. Each faction contains the complete list of cards and directed arrows. Coordinates `banner`, `tier` and `column` start at 1. Tier 1 is the bottom row. The four-letter card IDs are stable across languages. Each arrow runs from `from` to `to`.

The JSON is a design document. The editor never writes game files or saves. A spell needs its tier's progress and any one of its incoming arrows, if present. The editor accepts up to 96 columns per banner. Export flags links that cross banners or lead to lower tiers for review. Same-tier links and jumps over an intervening tier are valid.

## Rebuilding

From the project root, run `python tools/research_editor/build.py` with Python 3, Godot and a configured Etherlords I profile. Set `GODOT` or pass `--godot PATH` if needed. Use `--output PATH` to create a different file.

The builder runs `source.gd` to read the game trees, starting decks, artwork and combat values. It gets both languages from the wiki catalogs and tier comparisons from `cards.tsv`. The output contains everything the browser needs. Rebuilding keeps the browser's saved draft.

For browser checks, make `playwright-core` available to Node and run `node tools/research_editor/check.cjs`. Append the paths to the HTML and a submitted JSON file to check the full layout against that export. Set `BROWSER_CHANNEL` to choose an installed Chromium browser. On Windows the default is Microsoft Edge.

Run `godot --headless --path game --script ../tools/first_research_check.gd` to check progression and `godot --headless --path game --script ../tools/first_research_layout_check.gd` to check card positions and arrows at six resolutions.
