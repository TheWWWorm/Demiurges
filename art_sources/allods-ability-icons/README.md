# Allods ability symbols

`sheet-1.png` and `sheet-2.png` were drawn on 23 December 2026 with the image
generation built into Codex CLI (0.167.0-alpha.3.2, model gpt-6.3-astra) from
text alone. No picture from any game was given to it. The only pictures it saw
were its own earlier drafts of these sheets.

| File | Made from | Attached picture |
| --- | --- | --- |
| first draft, not kept | `prompt-draft-1.txt` | none |
| second draft, not kept | `prompt-draft-2.txt` | first draft |
| `sheet-1.png` | `prompt-sheet-1.txt` | second draft |
| `sheet-2.png` | `prompt-sheet-2.txt` | second draft |

The first draft was too dark, with rims that vanished at 14 px. The second was
too flat and white. The prompts say what changed.

`cut.py` turns the sheets into `game/assets/allods/ability-symbols.png`: 28
symbols in cells of 128 px, eight to a row, with real transparency and the same
margin as the originals' 16 px symbols. The last two tiles of the second sheet,
a horn and a wilted flower, are spare.

What each symbol means is in `game/src/allods/symbols.gd`.
`tools/allods_symbols_check.gd` checks the sheet, the words and the rows.
