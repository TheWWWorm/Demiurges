# Expedition maps, grounds and icons

Drawn on 25 to 27 December 2026 with an image generator.
The prompts are in `prompts/`.

| Folder | In the game (`game/assets/expedition/`) | Pictures attached as style references |
| --- | --- | --- |
| `maps/` | `map-1` to `map-3`, one per act | stills of the campaign map from the first game's mission films |
| `grounds/` | `ground-*`, the empty ground under a scene | the same stills and an earlier draft |
| `items/` | `item-*`, made by `pack_items.py`: travel artifacts, relics and legacies | a sheet of six of the second game's artifact icons |
| `icons/` | `icon-*`, cut out by `cut_icons.py` | pictures of the second game's spells and map objects |

Each item's prompt is `prompts/item-style.txt` followed by "The object: " and
`prompts/item-<id>.txt`. The items share the original artifact icons' rendering
but never their look: a dark teal ground with gold glints instead of sand and
pink, no ring, rod, amulet or scroll, and not the subject of the artifact's spell
card. They ship at 64 x 64, about as soft as the originals beside them.
`items/` holds the drawings reduced to 512 x 512. `mndp` was drawn before the
"Surface" line was added to the style. The relics of rules 17 were drawn beside a
sheet of six of the earlier items.

The attached stills are not kept here. `icons-crown.png` replaces the crown of
the first sheet. The third map and three of the grounds were toned down after
drawing. `ground-*` and `icon-*` need mipmaps in their import settings.

There are no drawn buildings or objects in the scenes: `landmark.gd` shows the
games' own models from the player's installation.
