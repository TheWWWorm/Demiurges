---
title: Unused astronomical events
category: story
order: 93
summary: Twenty surviving combat-event definitions, the disabled random selector, and the difference from weekly resets
---
Etherlords retains an unfinished system of **astronomical events**: temporary conditions intended to change battles throughout the world. The game data contains **20 event definitions**, and some effects still have code. However, the examined release executable always selects **no automatic event**. They belong to the first game's [cut content](cut-content-el1).

## What the manual describes

The original manual describes astronomical events that affect both combatants for several days, announced beforehand on the adventure map. Its examples are higher creature-summoning costs and extra spell draws. See “Beginning of combat,” page 16 of the [English manual](https://manualmachine.com/gamespc/etherlords/1118253-user-manual/). It specifies no fixed seven-day schedule.

## The 20 definitions

The registry **CombatEvents.reg** contains the following codes. Each points to a description whose text key is `Ce` followed by the code, such as `CeCRRG`. The table summarizes those descriptions, including effects that have no corresponding implementation. A turn here is a combat turn.

| Code | Effect described in the data |
|---|---|
| `CSI1` | Summoning creatures costs 1 more ether. |
| `CSI2` | Summoning creatures costs 2 more ether. |
| `CSR1` | Summoning creatures costs 1 less ether, with a minimum cost of 1. |
| `CSR2` | Summoning creatures costs 2 less ether, with a minimum cost of 1. |
| `SSI1` | Sorceries cost 1 more ether. |
| `SSI2` | Sorceries cost 2 more ether. |
| `SSR1` | Sorceries cost 1 less ether, with a minimum cost of 1. |
| `SSR2` | Sorceries cost 2 less ether, with a minimum cost of 1. |
| `ESI1` | Enchantments cost 1 more ether. |
| `ESI2` | Enchantments cost 2 more ether. |
| `ESR1` | Enchantments cost 1 less ether, with a minimum cost of 1. |
| `ESR2` | Enchantments cost 2 less ether, with a minimum cost of 1. |
| `ARUE` | Artifacts become available 1 turn earlier. |
| `ARUL` | Artifacts become available 1 turn later. |
| `GAPI` | The interval between uses of each artifact increases by 1 turn. |
| `GAPR` | The interval between uses of each artifact decreases by 1 turn. |
| `ADMN` | A hero may gain an additional ether channel at the start of their turn. |
| `CRDS` | A creature in play may be randomly destroyed each turn. |
| `CRRG` | A randomly selected creature in a graveyard may return to play each turn. |
| `ENDS` | A randomly selected enchantment may be dispelled each turn. |

The manual's example of additional spell draws has no separate entry among these 20 definitions. It should not be confused with `ADMN`, whose text promises an ether channel.

## Why the events do not occur

The original battle-opening routine at **0x0064A090** has a path for a preset event. When none was supplied, it advances the battle's random generator and calls the automatic selector at **0x00657650**. That selector contains only `xor eax,eax` followed by `ret 4` (bytes `33 C0 C2 04 00`): it returns zero unconditionally. The caller stores zero as the event, so the event announcement is skipped.

This is stronger evidence than an event simply being rare: the automatic selection path cannot choose one. No shipped Etherlords map or script has been identified that supplies a preset combat event either. The surviving descriptions therefore do not establish an active system of world events.

## Code that remains

Some event handling survived behind the disabled selector:

- **Spell costs:** the routine at `0x0066A430` checks the twelve creature, sorcery and enchantment cost codes. These are dormant branches; their presence does not make the selector return an event.
- **Artifact availability:** the opening routine handles `ARUE` and `ARUL`, shifting both sides' first usable artifact rounds and clamping them at zero. **The code reverses the descriptions:** `ARUE` adds one, making artifacts available later; `ARUL` subtracts one, making them available earlier.
- **Random creature casualty:** the `CRDS` branch at `0x006461D3` tests the army of the side whose turn is starting. On later turns, a nonempty army gets roughly a one-in-ten roll; a successful roll chooses one of that side's creatures and deals its remaining toughness as ordinary damage. Protection or regeneration can prevent its death. This is narrower than the description's suggestion of any creature in play.

The five other codes, **ADMN, CRRG, ENDS, GAPI and GAPR**, have descriptions, but no matching event-code references were found in the examined executable. In particular, the text promising random resurrection is not evidence that such resurrection happens during normal play.

These findings come from the original registry, its description texts and static inspection of the PC executable. Addresses refer to the examined build and can differ between versions. They establish disabled or unfinished content, but do not explain why it was abandoned or provide a complete event schedule.

## The working seven-day cycle

Etherlords does have working weeks, counted from the beginning of a mission. Weekly resets renew visits to springs and gnomes, expire temporary spring bonuses and repopulate empty creature lairs. See [Map objects](map-objects) for the individual rules.

Those resets use the elapsed-day counter modulo seven. They continue to work even though the astronomical-event selector returns nothing. A weekly visit becoming available again does not signal a new random combat event.

## In Demiurges

Demiurges keeps automatic astronomical events disabled in normal play. It preserves the original random-generator step at battle opening, so later random results remain in sequence. Its prepared-battle support implements `ARUE`, `ARUL` and `CRDS`, including the original artifact-sign mismatch, but normal campaigns and duels do not select them automatically. The remaining descriptions are not presented as restored gameplay.

The working weekly resets are retained. The [global spells](castle-spells) that players research and cast are a separate system; restoring those spells does not activate astronomical events.
