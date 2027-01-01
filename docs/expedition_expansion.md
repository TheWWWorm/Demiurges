# Ether Expedition expansion

This expansion develops the existing Etherlords II Expedition into a longer
roguelike deck-building run. It uses the existing combat engine, card effects,
campaign opponents, and boss scripts.

## Starting and resuming

Choose **Expedition** on the main menu, select a starter, and begin a **new** run.
You start with 40 gold and choose one of three passive relics: recovery after
victories, additional gold, or more spell reward options. All three kinds of
run decisions—survival, spending, and deck construction—are available immediately.
The four playable hero factions retain their existing starter selection. From version 17
the Kinet book begins with three Aviak Marksmen and a Wall of Air in place of its four
Timidities and with Hunger in place of Curse. The Kinet and Vital heroes know basic
Concentration, as the Synthet and Chaot ones always did. The other three books keep the
shipped pages, and older runs keep their books and skills.

Each hero can also open two other books, eight in all (`game/src/expedition/books.gd`). The
first opens when that hero defeats the first act's guardian, the second when they defeat the
second act's, with any of their books, on any level, and also in a run under older rules. A
closed book can be read on the start screen but not taken. The books are common spells only
and are measured against the hero's first book: they widen the choice and add no lasting
power, so the levels mean the same for everyone.

| Hero | Opens first | Opens second |
| --- | --- | --- |
| Kinets | Flock: aviaks, few spells | Slim Volume: ten pages |
| Synthets | Great Machines: strong machines, and ether taken from the enemy | Scrapyard: worms with a Death inscription, and their return |
| Vitals | Grove: treants | Spores: sacrifices, with a Death inscription |
| Chaots | Flame: burning spells behind a wall, one with a Cast inscription | Rat Pack: rats that strengthen each other |

New runs use **rules version 18**. Versions 1–7 retain their existing six-room acts.
Version 8 retains the first expansion's eight-room routes and original prices,
relic effects, and event selection. Resuming an older run does not silently
upgrade its rules. Version 9 retains its previous study-free rewards, guardian
relics, challenge-free elites, economy, and retry behavior. Version 10 keeps its
previous event pool, single spell exchanges, merchant offers, and battle-resume
randomness. Version 11 keeps its paid Haven exchange, camp-consuming reserve swap,
reserve-only Market Place and original cartographer bargain. Version 12 keeps its
four-item guardian reward pool and has no guardian combat powers. Version 13
retains its guardian combat powers and previous offers, without opening-spell
rehearsal. Version 14 retains its opening preparation, Spirit offers and
eighteen-event pool, without the new artifact projects and recharging services.
The version-15 gameplay changes leave versions 1–14 unchanged. Version 15
retains its short opponent lists; version 16 changes only who stands in a duel
room (see [Opponents](#opponents)). Version 16 keeps Standard and Veteran and has no
inscriptions, champion or build relics (see [Building a book](#building-a-book-in-version-17)). Retry keeps the
finished run's rules version, seed, and difficulty.
From version 10 onward, an active duel is a
commitment: resume its saved state or surrender the run. Restarting an individual
duel to erase damage and reroll draws is disabled. A finished run can still be retried.

Version 11 and later preserve the exact random state of a saved duel. The
same saved position and subsequent commands produce the same future draws and
random effects. A failed checkpoint write pauses the run and keeps its current
state in memory. **Retry Save** saves and resumes that same duel. Normal menu,
quit, and renderer-restart actions wait for a successful save.

## Study paths

After the starting relic, choose one of your faction's three study paths, or
take **The Open Road** for 10 extra starting gold and unrestricted offers.

| Faction | Paths |
| --- | --- |
| Red | Rats and Kobolds; Orcs and Walls; Bats and Wolves |
| Green | Bees and Ticks; Treants; Snakes |
| Blue | Aviaks and Halos; Gibberlings; Spirits |
| Black | Mechos and Repair; Hoppers and Velos; Worms and Toxins |

A path biases the third ordinary spell-reward slot toward its theme, and the
fourth merchant slot. It does not give another card or change printed effects.
The other slots keep their normal creature, non-creature, and rarity preferences.
Focus candidates must be legal, implemented, within the four-copy limit, and
cost at most **3 / 5 / 8 ether in Acts I / II / III**, with one version-14
exception: **Spirits** can offer the four-ether **Warrior Spirit (WRSP)**
and **Shaman Spirit (SHSP)** in Act I. An eligible one of these is preferred in
the focus slot until you own a Spirit in either the active book or reserve.
Their printed prices and effects stay the same. Once you own a Spirit, the
school resumes its broader themed selection. When no suitable candidate remains,
the slot uses the normal pool. The Haven's missing anti-enchantment counter
takes precedence over its focus slot. The printed Spirit cards and their
Regeneration interactions are documented in the [lore sources](expedition_lore_sources.md#early-spirits-offers-in-version-14).

Paths use existing tribal and mechanical relationships: for example, bees and
ticks with swarm support, machines with repair, or direct damage behind walls.
The Deck panel lists their supported spells. At the new **Kinet Archive**,
pay 18 gold to change paths or return to the Open Road, or take 12 gold for travel
notes and keep your current focus. Returning to the Open Road later does not
repeat its starting-gold bonus. Near the end of Act III, the Archive checks the
remaining route, including available Compass detours and the final Haven's
actual stock. A switch with no remaining offer to change is disabled; selling
your notes still gives 12 gold.

## Reserve and preparation

Your **two-page reserve** holds situational spells outside the active book.
When choosing a normal battle reward or buying from an ordinary merchant, you
can pack the incoming page in an empty reserve slot or replace a reserved page.
This consumes the same reward or purchase; it does not grant another card or
the recovery alternative. Replacing a reserved page discards that page.

At camp, choose a reserved spell and then the active page to exchange with it.
Both pages remain yours, and the active book keeps the same size. **Swapping is
free and does not use the camp action.** You may rearrange both reserve pages,
then choose one main action: healing, training, removal, study, foraging, or
opening-spell rehearsal, artifact assembly, or artifact recharging.
That main action closes the camp. Back cancels a pending swap without changes.
You cannot edit the reserve during a duel or return to a completed camp.

The Last Haven also allows free reserve swaps before the final duel, with no
one-swap limit. Purchases there still go directly into the active book. A swap
changes where already-owned pages sit; it does not grant or duplicate a spell.
Version 11 saves retain their original camp cost and paid 18-gold Haven exchange.

Active and reserved pages count together toward the four-copy ownership limit.
Only active pages enter battle or provide spell charges. Duelist's Crest still
uses the active book's size; a one-for-one reserve exchange cannot activate it
by shrinking the book. The UI shows active charges using the same Providence
rank calculation as combat, plus creature counts and printed-cost distribution.
These are factual comparisons, not card ratings or guaranteed strategy advice.

### Preparing an opening spell

From version 14 onward, you can rehearse one spell from your active book so that, while
prepared, it is among your **normal five opening cards in every duel**. It
occupies one of those five slots and keeps its usual casting cost, charges and
discard rules. Rehearsal
does not require another copy of the spell. Its other copies follow the normal
draw rules.

| Where | What you give up | When the choice takes effect |
| --- | --- | --- |
| Camp | The camp's one main action, instead of resting, training or another service | Confirming the spell completes the camp. Free reserve swaps and power preparation are available first. |
| Shrine of Knowledge | The alternative copying job, which pays 12 gold | Confirming the free lesson completes the encounter. |
| Last Haven | 24 gold before the usual merchant price modifiers | Gold is paid on confirmation; the Haven remains open for other preparations. |

Choose the rehearsal service, inspect a spell, then confirm. **Back cancels
without payment or using the camp action.** Choosing a different spell replaces
the previous preparation and enables the new spell. The learned spell stays
disabled in the rehearsal list; use the free preparation control to enable it again.
Merchant's Seal and Living Heart affect the Haven fee through
the same combined multiplier and final rounding used by its other services.

At camp or the Haven, **Set aside opening preparation** is free. It restores
ordinary random openings and keeps the lesson. **Prepare again** enables the
same spell for free; neither action uses the camp's main service or merchant
stock. These controls are available before committing to the next room or duel.
Learning a different opening spell still requires a new lesson at its normal
cost. The selection and its set-aside state both survive saving.

Preparation follows the spell, not a particular duplicate. Removing one copy
does not matter while another remains in the active book. Moving its last active
copy into reserve keeps the selection but makes it inactive; a later free swap
back into the book restores the guarantee if you have not set the preparation
aside. Removing or replacing the final owned copy clears
the preparation. A crafted replacement does not inherit it. Comparisons warn
about these consequences before confirmation, and readiness and the Spellbook
panel distinguish prepared, set-aside and reserved spells.

The lesson is a new Expedition service from a Kinet scholar beside the established
[Shrine of Knowledge](../wiki/en/map-objects.md). The [source guide](expedition_lore_sources.md)
distinguishes the encounter from the original map object's specialization reward.

## Artifact projects and charges

Version 15 adds the **Artifact Constructor**, a Synthet workshop with up to
three unfinished projects. Take one to assemble later, or earn **12 gold**
sorting salvage. Projects use six original Etherlords II spells. They do not
add pages to the active book or reserve.

You can carry **one unfinished project and one completed travel artifact**.
Taking another project discards the old project but keeps the completed tool
usable. Assembly consumes the project and replaces the carried artifact;
its old charges are lost rather than transferred. Elite rewards also offer
one finished artifact with two charges as an alternative to the relic or
supplies. That choice preserves a different unfinished project and is followed
by the normal spell reward.

An unfinished project does nothing in combat. Finish it at any reachable camp,
or bring it to the guaranteed Last Haven before the final guardian. No second
random event is needed. The offer shows the completion destination and price,
and warns when no later camp can be reached.

| Service | Cost | Result |
| --- | --- | --- |
| Assemble at camp | The camp's main action | Complete the carried project with 2/2 charges and leave camp. |
| Recharge at camp | The camp's main action | Restore one charge and leave camp. |
| Assemble at the Last Haven | 28 gold before merchant modifiers | Complete the project with 2/2 charges; preparations remain open. |
| Recharge at a merchant or the Haven | 20 gold before merchant modifiers, once per visit | Restore one charge; stock and other services remain available. |
| Recharge at the Abandoned Laboratory | Three life per charge | Restore one or two missing charges, then complete the encounter. Enough life to survive is required. |

Assembly and recharge comparisons show the exact payment, resulting charges,
and anything being discarded. **Back spends nothing.** Merchant's Seal and
Living Heart modify the gold prices through the normal combined multiplier
and single rounding. A recharge cannot exceed the two-charge capacity.

These are **finite journey charges**: using one in combat leaves it spent
after the duel and after saving. They differ from the older Laboratory keepsake,
which still supplies one charge per duel. A depleted travel artifact stays
visible at 0/2 and can be recharged later. The finished artifact uses one of
the hero's five artifact slots; existing, borrowed and keepsake artifacts
still occupy their own slots.

All artifacts share the hero's **per-duel activation limit**: one without
Artificer, or two, four or eight with its three ranks. Two stored charges
therefore do not necessarily mean two uses in one fight. New recipes can be
activated in the attack phase from the round below, and become ready again
the round after use. Activating them costs no ether or hand card.

| Artifact's spell | Effect | First usable round |
| --- | --- | --- |
| Ether Drop / Капля Эфира | Gain two ether; Stasis can prevent the gain. | 1 |
| Unsummon / Развоплощение | Return a target creature to its owner's hand, including your own creature. | 1 |
| Repair / Ремонт | Return a creature from your graveyard to hand and damage the enemy hero by its printed power. Book charges are not restored. | 1 |
| Purify / Очистка | Remove one dispellable enchantment from a creature or hero. | 2 |
| Enlightenment / Просвещение | Discard your hand and draw the same number from remaining book charges. An empty or exhausted book cannot supply extra cards. | 2 |
| Assault / Штурм | Until the end of the enemy hero's turn, friendly creatures gain +2 power, +2 toughness, Trample and Berserk. | 3 |

The underlying spells keep their normal targets, immunity and prevention
rules. **Artifact spells still trigger spell traps and Data Attraction**,
including that power's life loss. **Spell Translocation** does not grant its
extra draw from an artifact cast. Purify still supports **Selective
Purification**, and **Expert Artificer** can preserve a charge. That activation
still counts against the shared per-duel limit. The Artificer skill's larger
allowance and the specialization's charge conservation are separate benefits.
The run records the charges actually left by combat.

Near the end of the run, recharge offers also check the remaining route and
the hero's shared allowance. A paid extra charge that cannot be used on any
remaining path is disabled. For example, a hero with one stored charge and
one artifact use per duel cannot buy a second charge at the final Haven.
Taking a full finished artifact is still possible there, with a warning
that only one of its two charges can be used in the remaining duel.

The Deck panel separates completed artifacts from unfinished projects and
links each tool to its original spell. Readiness shows the current charges
and shared allowance. The workshop story adapts the original blank-artifact,
Artifact Recipe and Artifact Recharger systems; the journey costs are new
mode rules. See [the bilingual source map](expedition_lore_sources.md#version-15-artifact-projects).

## Visible spellbinding recipes

The Magic Mirror and Chaot Forge now let you choose the outgoing common/cantrip
page, then inspect up to two distinct rare/unique alternatives of the same spell
class. One matching your study path is preferred when available, with a broader
alternative when possible. Candidates cost at most **3 / 5 / 8 printed ether**
by act and obey the combined ownership cap.

| Service | Pages consumed | Result | Payment |
| --- | ---: | --- | --- |
| The Magic Mirror | 1 active page | 1 rarer page of the same class | 3 life |
| The Chaot Forge | 1 active page | 1 rarer page of the same class | 32 gold |
| Reality Convertor | 2 identical active pages | 1 rarer page of the same class | 12 gold |

Recipes are fixed by room and source page. Backing out, changing the source
selection, and reloading cannot reroll a source's offers. Payment and page changes
happen together on confirmation, and the completed service consumes the event.
The Mirror's copying/removal options and the Forge's training alternative remain.

The Convertor reduces the active book by one page, losing that page's initial duel
charges. It cannot reduce a book below eight pages or consume reserved pages.
It offers 10 gold in salvaged metal instead when you prefer to keep your pages.
Higher rarity alone does not guarantee a better spell for the current book.

## Routes and rewards

New runs have **three acts of eight rooms** each. The columns are shuffled and
connections vary by seed. The room mixture gives several opportunities to choose
between a stronger deck, recovery, an event, and an elite reward. Every route
contains at least the opening duel, a mid-act combat, and the guardian.

| Floor | Possible room kinds before column shuffling |
| --- | --- |
| 1 | Battle, battle, battle |
| 2 | Encounter, battle, encounter |
| 3 | Battle, elite, encounter |
| 4 | Merchant, rest, encounter |
| 5 | Battle, battle, elite |
| 6 | Encounter, merchant, rest |
| 7 | Elite, rest, treasure |
| 8 | Guardian |

Gold is settled once after a victory. Relic bonuses and courier payments are
shown in the reward receipt. Base payouts are:

| Victory | Act I | Act II | Act III |
| --- | --- | --- | --- |
| Ordinary battle | 15–20 | 17–22 | 19–24 |
| Elite or optional event elite | 31–36 | 34–39 | 37–42 |
| Guardian | 50–55 | 55–60 | 60–65 |

Elite victories give a choice of one passive relic or, from version 15, one
finished travel artifact, then the existing spell reward. From version 10 onward, guardians give the distinct keystone choice below instead
of an ordinary passive. Declining a relic gives **field supplies: 20
gold and 20% maximum-life recovery**. A treasure room gives a relic choice or
25 gold with the same recovery. Defeating the final guardian still ends the
run immediately. Gold is capped at 9,999.

Card rewards retain the existing creature/non-creature mixture, early cheap
creature preference, and rare/unique bonus choices for elites and guardians.
You still take one spell for the active book or reserve, or recover life.
More options do not mean more free cards.

Once per act, **redraw a spell reward for 12 gold**. The changed selection is
deterministic and survives saving, selecting a card, and backing out. It avoids
the previous offers when the available pool permits. If no genuinely different
set is available, the action is disabled; gold is never spent just to reorder
the same choices.

## Guardian powers and keystones

The first two guardians each grant one major reward. New runs offer **two
eligible combat powers and one unowned keystone**, then the ordinary guardian
spell reward. If a sparse mounted catalog has fewer eligible powers, remaining
keystones fill the empty choices. There are still only **two major rewards in
the entire run**: taking a power means passing up the other powers and keystone.
You may instead take 20 gold and 20% maximum-life recovery. The selection and
settled choice survive saves, and a guardian reward cannot be collected twice.
Versions 10–12 retain their three choices from the original four-keystone pool.

### Ten combat powers

Powers use existing Etherlords II spell and skill rules. Nine begin each duel
with an ordinary enchantment already attached to the hero; the initial attachment
costs no spellbook charge or ether and is not a spell cast. The power's activated
abilities still pay their normal costs. Opponents can dispel the enchantment;
it returns at the start of the next duel, not when a checkpoint is resumed.
Concentration instead prepares the existing hero skill before the opening draw.

| Faction | Power | What it changes |
| --- | --- | --- |
| Chaots / Red | Burnout | Once per own turn, pay 1 ether and sacrifice a creature to deal its power as damage to another creature or hero. |
| Chaots / Red | Crystal Ball | Your creatures have First Strike while the enchantment remains. |
| Vitals / Green | Ether Feeding | Once per own turn, pay 2 ether and sacrifice a creature to gain 2 ether channels. |
| Vitals / Green | Martyrdom | Pay 1 ether and sacrifice a creature to temporarily add its power and toughness to another creature and grant Trample; usable while blocking. |
| Kinets / Blue | Hostile Ambience | New enemy creatures arrive rested. Creatures arriving in Pale aspect and those unaffected by magic keep the original exceptions. |
| Kinets / Blue | Concentration | Gain at least the advanced rank: one extra spell every third own turn. An existing expert rank is preserved; offers omit a rank the starter already has. |
| Synthets / Black | Second Birth | Once per own turn, pay a creature's printed ether cost to return it from your graveyard directly to play. Spent book charges stay spent. |
| Synthets / Black | Data Attraction | Your enchantment and sorcery casts draw one spell and inflict 2 unavoidable damage on you. Creature spells do not trigger it. |
| Any faction | Energy Barrier | Reduce each magical attack against your hero by 3. It does not prevent melee damage or Data Attraction's damage. |
| Any faction | Transfer Aspects | Pay 1 ether to bring a creature from Pale aspect into the Ether while another bright creature moves into the Colourless Plane. Offered only when owned pages contain a suitable Pale/bright pair. |

New rewards are filtered to the hero's faction plus the two neutral powers.
Transfer Aspects considers the reserve when offering a build opportunity, but
only the active book enters a duel. You must still summon legal targets.
Magic immunity, target restrictions, activation timing and finite charges follow
the original engine; the power does not grant an unlimited supply of spells.

Learned powers start prepared. At camp or the Last Haven, **Prepare** or **Set
aside** is free and repeatable before the main camp action. This is especially
useful when Data Attraction would be too costly at low life. Preparation changes
neither ownership nor the two-reward limit. It cannot be changed during combat,
from the route, or in the middle of placing a spell page. The battle readiness
panel and spellbook show the exact effects and preparation state.

### The four keystones

| Keystone | Lasting effect |
| --- | --- |
| Blood Crown | Fight one hero level higher, capped at 20. The recovery alternative to spell rewards is unavailable; other healing remains available. |
| Living Heart | Gain 8 maximum life and immediately recover 8 life. Merchant prices rise by 20%. Its multiplier combines with Merchant's Seal before one final rounding. |
| Prismatic Quill | One more spell option in battle rewards; still choose one card. The once-per-act redraw costs no gold, without resetting a redraw already spent. |
| Wayfarer's Compass | Once per act, step into a disconnected room on the next floor. Normal connected steps do not spend it. It cannot skip a floor, guardian, or the final Haven. |

Compass detours are marked separately on the route. Only the actual disconnected
step consumes the act's use, including after a save/reload. Since a keystone is
first earned at the end of Act I, detours begin in Act II.

## Elite profiles

Entering an unscripted elite room opens a comparison before combat. The original
opponent is always available. Optional profiles preserve its cards, skills, and
tactical plan while exchanging life against level:

| Profile | Change to the actual opponent | Extra victory gold |
| --- | --- | ---: |
| Standard | No additional change | 0 |
| Overcharged | +1 level; 15% less life, rounded up | 10 |
| Fortified, from Act II | -1 level; 25% more life, rounded up | 10 |

Veteran difficulty is applied first, so the preview matches the actual battle.
Overcharged is unavailable at level 20; Fortified is unavailable at level 1.
Guardians, scripted opponents, and optional event duels keep their existing
entry rules. The extra gold settles once and is not multiplied by Veteran.
These profiles favor different books; they are not guaranteed to be equally
difficult or harder in every matchup. Fortified unlocks in Act II because the
early combat probes found its lower income could outweigh its extra life.

## Merchants

Each visit offers up to four distinct spells, up to one unowned relic, one healing
service, and one spell removal. You can buy several offers and leave when ready.
The list remains fixed throughout the visit and after reloading. From version 9
onward, merchants also sell provisions for the next duel.

Version-11 merchant stock excludes economic relics that cannot earn more than
their purchase price even under an optimistic remaining-route bound. This
counts the best room on each future floor, optional event duels, discounts,
Living Heart's surcharge, and the final Haven; final-boss gold has no later
spending opportunity. It is an upper bound, not an expected return or a promise
that a purchase will pay for itself. Master's Seal additionally needs enough
remaining training opportunities and legal skill ranks to use a third session.

- Spell prices start at 20 / 30 / 48 / 62 gold for cantrip / common / rare / unique,
  plus 3 gold for each act after the first.
- Relic prices now depend on the passive, with no act markup. See the table below.
- Healing costs 24 gold and restores 35% of maximum life, rounded up and capped
  at missing life. It is unavailable at full life.
- Removal starts at 40 gold and rises by 15 after each merchant removal. There
  is only one removal per visit, and the spellbook cannot fall below eight cards.
  Purifier's Stone subtracts 25 from the base price before the Merchant's Seal
  discount: a first removal costs 15 with Stone, or 12 with both relics.
  These examples exclude Living Heart's surcharge; with all three effects the
  first removal costs 15, using `ceil((40 - 25) × 0.8 × 1.2)`.
- Provisions cost 16 gold and give one extra hero level for the next duel only.
  They do not stack with existing provisions, and hero level remains capped at 20.
- From version 15, one recharge per visit restores a carried artifact charge
  for 20 gold before merchant modifiers, if the extra charge can still be used.

Selecting a spell opens the add/replace choice. **Gold is charged only when the
placement is confirmed. Back cancels without paying or consuming the stock.**
To put a purchase into a full 24-card active book, replace an active page.
Ordinary merchants also allow reserve placement; Haven purchases use the active
book. The combined four-copy limit still applies.
Unaffordable and already bought offers remain visible with their reason.

## The Last Haven and difficulty

From version 9 onward, entering White Lord's final room first opens **The Last Haven**.
Every route reaches this preparation stop. You can spend your remaining gold on
spells, healing, one removal, provisions, and a useful passive if an eligible
unowned passive remains, before pressing **Face White Lord**. You can inspect
the actual guardian before committing. Version 14 adds opening-spell rehearsal
for 24 gold before merchant modifiers; selecting and inspecting a spell costs
nothing until you confirm it.
Version 15 also lets you assemble a carried artifact project for 28 gold
before modifiers, with the same payment-on-confirmation rule.

If your book lacks its faction's supported anti-enchantment spell, the Haven
includes that spell in stock. This gives a final paid opportunity to answer the
guardian's wards. The offer obeys normal faction/card rules, and buying it still
requires an available slot or a replacement.

Late elite/treasure relic choices and Haven stock filter out passives that cannot
meaningfully affect the remaining preparation or duel. The supplies alternative
remains useful even when every suitable passive is already owned. Unfinished
courier contracts and bounties expire on entry: their payments must be earned
before the last spending opportunity.

Version 17 replaces the two difficulties with seven levels, described in
[Trials](#trials-in-version-17). Versions 9–16 have **Standard** and **Veteran**. Standard keeps
the existing combat strength curve. Veteran gives all opponents 15% more life
(rounded up), plus one level for ordinary/elite encounters that do not use special
battle scripts. Guardians retain their levels and scripts. Veteran gives 15%
more **base** victory gold; it does not multiply relic or contract bonuses.
Difficulty persists through checkpoints and retry. Guardian scouting uses the
actual run's difficulty, seed, and rules.

### Trials in version 17

One jump from Standard to Veteran left nothing in between. Seven levels now stand
side by side on the start screen. Each trial keeps the rules of those before it and
adds to them:

| Level | What it adds |
| --- | --- |
| Traveller | Opponents of Acts I and II have 20% less life. |
| Trial I | Opponents have their full life in every act. |
| Trial II | Merchants charge 20% more, and resting at camp gives 1 less maximum life. |
| Trial III | Ordinary and elite opponents have 15% more life, 20% in Act II and 25% in Act III. |
| Trial IV | Ordinary and elite opponents without special scripts are one level higher. |
| Trial V | Guardians have 25% more life. |
| Trial VI | The last guardians fight at full strength: White Lord uses the hardest setting of his own battle script, the others are two levels higher. |

Every level can be chosen from the start. A win is remembered for its book and hero, its medal
turns gold for the hero, and the start screen then suggests the next level. The record lives in
`user://expedition-records.json`, apart from the run; it also keeps
the furthest act of each hero, which opens the other books. Losing it costs the medals and closes the books again.
A trial never changes the route of a seed. Trials give no reward but the record:
nothing carries power from one run to the next, except the one page a
[returning enemy](#the-returning-enemy) may give back.

### Armed opponents

Book after book grew through the road while the opponents of Act III stayed as printed, and a
hero who entered it rarely lost before the last duel. In Act III ordinary opponents now carry one
inscription, elites two and a champion with +2/+2. In the fourth act it is two, and three with +3/+3; the
keeper has her own. Marks and champion come from the room's seed and are fixed
before the hero sees them. The scout lists them, the duel marks them as it marks the hero's own.

### Life

Life used to carry between duels, so a healing spell healed the whole road: a won duel could be held
open until a Pale Healer had made every wound good. Healers beat everything else, and waiting paid.

Now every duel starts at full life, and nothing that happens in one changes the next. The road gives and
takes **maximum** life instead, so a healing page is worth what it is worth in any duel.

The older tables in this document state what earlier rules restore or charge; for rules 17 read them so:

| What | Rules 16 | Rules 17 |
| --- | --- | --- |
| Rest at camp | 30% of maximum life | +4; +6 with the Pilgrim's Flask; 1 less from Trial II; half on a day of Cold Camps |
| Merchant's brew, 24 gold | 35% | +3 |
| Life in place of a spell reward | 20% | +2 |
| Spring; cartographer's medicine; modest and hearty meal | 20%; 40%; 15% and 60% | +2; +4; +1 and +5 |
| Shrine oath | 5 life for 4 maximum life | 20 gold for +4 |
| Amber Seed, Wayfarer's Rations | 2 life each time | +1 each time |
| A price in blood of N life | N life | half of N, rounded up, off the maximum |

The road can add at most 60 and never leaves less than 10. To match heroes who arrive whole, opponents
have 10% more life in Act II and 25% more in Act III, the last guardian excepted (`FRESH_LIFE`).
The price of this rule: a narrow win is worth as much as a clean one. Carrying only part of the
wounds was considered and left out, because undoing them inside the duel would be worth waiting for again.

### The last gate

The seed picks who holds it: White Lord (level 7, 45 life), or one of the four heroes of the original
campaign, who reached the Temple of Time first. Nobody meets the hero of their own race, unless that
hero ended their last journey.

| Rival | Book | Level, life | Champion |
| --- | --- | --- | --- |
| Konnar | Orcs and fire | 15, 60 | Orc Guard +3/+3, Trample, Haste |
| Mirabell | Aviaks | 13, 60 | Aviak Scout +3/+3, First Strike |
| Alpha-100F "Steel" | Worms and hoppers | 11, 55 | Hopper +3/+3, First Strike |
| Eileen | Treants | 12, 55 | Treant +3/+4, Trample |

Their books follow the original game's own duel decks; the inscriptions, champions, levels and life are
Expedition choices, set by replaying the same finished books against each. White Lord keeps his campaign
book and script. A rival can be scouted from Act I, the Last Haven names them, and they are kept out of
the earlier rooms of rules 17.

### The shards and the Portal

| Shard | Where | What it costs |
| --- | --- | --- |
| Camp | Any camp of Acts I–III | The camp's one action |
| Vault | Any treasure room of Acts I–III | The relic or supplies |
| Elite | Any elite of Acts I–III | The Shard Bearer has one level and 25% life more, and gives no extra gold |

With all three, a Portal opens once the last guardian has fallen. The journey counts as won at that
moment, with its medal; the hero may stop there. Beyond lie a camp or a merchant, an elite of the Pale
(level 7, 34 life before their champion and inscriptions) and Diamanda, the keeper. There are
no more shards there and no Haven.

**The Lady of Dragons.** Until rules 19 Diamanda (7, 40) kept her campaign book and script. The book has no
creature that attacks and the script gives whatever she summons to her enemy, so a finished book beat her nearly
unhurt. She is the hidden last duel, so a finished book should now lose to her far more often than it wins. She
brings four Aviaks, four Pale Reapers and two Pale Knights, the great dragons of all four colours, four Unsummons and
a Dissolution, at level 12 with 75 life, and still rises once after death. Her champion is the Pale Reaper (+2/+2,
Trample, Haste). Aviaks and two of the dragons deal 2 damage to every enemy creature as they come, each Unsummon
deals 1, and each Reaper draws a card. Every trial gives her a level (20 at most) and 8 life, every second her
champion +1/+1, besides what trials V and VI do to guardians. The computer played both sides:

| Book | Beat the old keeper | Beat the Lady |
| --- | ---: | ---: |
| A player's finished book, Traveller | 23 of 29 | 7 of 56 |
| A player's finished book, Trial VI | 29 of 30 | 9 of 55 |
| Players' books from acts I and II | | 0 of 14 |
| Bench books of Synthets, Traveller | | 32 of 94 |

Only two finished books of players were at hand, and a person plays better than the computer. A little stronger (level
13, 85 life, champion +3/+3) she lost 5 of 100 to the two finished books and 12 of 94 to the same Synthets, which was
judged too much. Before Unsummon and the Aviaks hurt every creature, books of many small creatures ran her down by the
eighth round in half their duels; they are still the best answer to her. Journeys begun under rules 18 keep the old duel.

Rules 20 make her a little stronger: level 13 and 80 life, everything else as above. The computer again played both
sides of the same duels:

| Books | Beat her under rules 19 | Under rules 20 |
| --- | ---: | ---: |
| Two finished books of players | 16 of 166 | 12 of 150 |
| Finished books of the bench | 15 of 80 | 8 of 66 |

A stronger champion as well (+3/+3) let 1 of 56 past, which is too few. Journeys begun under rules 19 keep her as she was.

### The returning enemy

Whoever defeats the hero, or is conceded to, waits in the next journey: in the same act, in the
room of the same kind nearest to where the last hero fell, as strong as the level of the new journey
makes them. The road marks the room in red, and it can be seen from afar. After the
victory the body of the last hero is found there, and any one page of that book can be taken with the
inscriptions this hero's book has room for. The usual reward follows. An enemy who was not met, or not
beaten, keeps waiting; the next one to end a journey takes their place. A keeper or elite from beyond the Portal comes to
Act III as an elite, weakened. Daily roads neither leave nor meet one.

**The third defeat.** The record counts how often the same enemy has won on their return (`losses`, not
the first defeat). After three (`ADVICE_AFTER`) a journey of version 20 has nobody waiting on the road. Once the hero has packed,
the enemy comes to meet them instead: advice about the deck that lost last (too many cards, too few creatures, too
expensive, or no plan), one of three of their own cards, and 10 maximum life. The record is then closed. If they end a
later journey, they are a new returning enemy. The count travels with the enemy, so a shared
journey is walked again with the same gift.

### Heroes who won before

Whoever beats an act's guardian leaves their hero behind as they were at that moment
([past_self.gd](../game/src/expedition/past_self.gd)): book and charges, inscriptions, champion, relics,
prepared powers, rehearsed spell, artifacts, level and full life. On a later road that hero may hold
the same act's gate. On average every second gate is held: three in ten by another player's hero and two in
ten by the player's own, and where one kind is missing the other takes its share. Only the latest of each act is kept, and they come once: beaten, the new victor takes
their place; victorious, they are the returning enemy. They are shown under their player's name, with no
word about whose hero it is. The level's rules for guardians do not change them. Daily roads have none.

**Other players.** [rivals.gd](../game/src/expedition/rivals.gd) sends and fetches heroes through
`/heroes` ([hosting](hosting.md)). The first visit asks for a nickname, the one of the rated games. If the
server cannot be reached, the name is kept and registered later; if it is taken by then, it is asked for again.

**No invented heroes.** What travels is not a book but the account of the journey: seed, level, starting
book and every choice. The receiving game walks it again by the rules
([witness.gd](../game/src/expedition/witness.gd)) and builds the hero from the result, so nobody can bring
a card, relic or bonus that was not on offer. Of 542 honest heroes in 420 bench journeys all were rebuilt
exactly. Two things are taken on trust: that each duel was won, and in how many rounds. Someone who alters
the game could claim wins and so choose freely among real offers. A replay takes 0.4 to 1.4 seconds,
spread over frames. A journey of more than 400 steps is not shared.

### The daily road and past journeys

[daily.gd](../game/src/expedition/daily.gd) turns the date (UTC) into a seed, one of the twelve
books, one of the first four levels and the rules of the day. Under versions 17 to 19 these were one gift and one burden:

| Gift | Rule | Burden | Rule |
| --- | --- | --- | --- |
| Day of Might | All creatures arrive with +1/+1 | Cold Camps | Camps heal half as much |
| Day of Haste | All creatures can act at once | Lean Markets | Merchants charge 50% more |
| Day of Storms | Spell potency +2 for both heroes | Hardy Opponents | Opponents have 20% more life |
| Day of Ink | Every spell found after a battle is inscribed | Schooled Opponents | Opponents have one more inscription |
| Day of Strangers | Every battle offers a spell of another race | | |
| Day of Heirlooms | The first gift is a rare relic | | |

Since version 20 a day has three rules, and 24 decks of [day_decks.gd](../game/src/expedition/day_decks.gd) join the twelve
books in the draw, so two days of three deal a deck nobody can otherwise start with. Each has 16 cards on one of the four heroes,
some with pages of other races or an inscription.

| For both heroes | In your favour | Against you |
| --- | --- | --- |
| Might, Haste, Storms as above | Ink, Strangers, Heirlooms as above | Cold Camps, Lean Markets, Hardy and Schooled Opponents as above |
| Day of Wings: all creatures fly | Full Purse: 100 more gold | Ambushes: opponents act first |
| Day of Blood: all creatures are Vampires | Born Leader: the deck's most frequent creature is a champion with +2/+2 | Champions Abroad: elites and guardians bring a stronger champion |
| Day of Blades: +2 power, −1 health | Seasoned Hero: two levels higher in duels | Poor Spoils: half the gold from victories |
| Day of Springs: one more ether channel | | Strong Gates: guardians have 30% more life |
| | | Skilled Opponents: one level higher |

The bench played 12 Traveller journeys with each day deck, without rules of the day. The decks won 17% of them together, from
none to 33%, and every deck reached the second act on average. Twelve journeys cannot rank the decks; the four weakest then got an
inscription. Of 260 whole daily roads from 2 January 2027 on, with their own levels and rules, the computer won 37; no rule
of the day decided them alone (4% to 34% won with each). The server works out only the seed and the level of a day, which are as before.

All twelve books can come up, opened or not. The road gives no medals, opens nothing and can be
repeated. The best try of a day goes to that day's scoreboard, and the game keeps a table of the days played.

### Points

[score.gd](../game/src/expedition/score.gd) counts them from the account of the journey alone, and `heroes.js` counts
the same on the server:

| For | Points |
| --- | --- |
| A room passed | 10 |
| A duel won | 40, and 2 for each round under 15 |
| An elite beaten | 30 more |
| The guardian of an act | 150 × the act |
| The whole road | 500 |
| Each trial | 20% of all this |

There are two kinds of scoreboard: one for each day and one for all other journeys. A player stands on each with their
best result only.

`user://expedition-legacy.json` keeps the last 50 finished journeys, the returning enemy and the heroes who may hold a gate, apart
from the run. Losing it costs only those. A damaged entry is left out.

## Passive relics

These are expedition passives, separate from the original charged artifacts.
They are unique within a run and do not take an artifact slot. Their full effects
are shown in the Deck panel and when offered.

| Relic | Merchant price before discounts | Effect |
| --- | ---: | --- |
| Amber Seed | 65 | Recover 2 life after each victory. |
| Silver Scales | 45 | Earn 6 extra gold after each victory. |
| Glass Compass | 65 | One additional spell option in battle rewards; still choose one. |
| Hunter's Badge | 60 | Earn 20 extra gold after elite and guardian victories, including event duels. |
| Merchant's Seal | 35 | Merchant prices are reduced by 20%, rounded up. Event bargains are unchanged. |
| Wayfarer's Rations | 65 | Recover 2 life when entering an event, merchant, rest site, or treasure room, including the Last Haven. |
| Pilgrim's Flask | 45 | Camp rest heals 45% of maximum life instead of 30%. |
| Ether Prism | 85 | Fight one hero level higher, capped at level 20. |
| Duelist's Crest | 80 | With at most 12 spells, fight two hero levels higher, capped at level 20. |
| Ember Purse | 45 | Earn 12 extra gold for winning by the end of round 8. Version 8 keeps its round-6 cutoff. |
| Purifier's Stone | 70 | Merchant removal costs 25 less gold before other discounts. Version 8 keeps free removal. |
| Master's Seal | 55 | Allow three skill-training sessions per run instead of two. |

For example, a small-book run can combine removal, the Duelist's Crest, and
extra reward choices to search for a compact plan. A run hunting elites can
prioritize the Hunter's Badge and spending power. Recovery relics support routes
that accept more fights or life-cost bargains. These are incentives to choose
different paths, not hard class restrictions.

Seventeen more relics belong to version 17; see
[Building a book](#building-a-book-in-version-17).

Camp visits additionally offer **Gather supplies to sell** for 18 gold, using
the visit instead of resting, removing a spell, studying, or training.

## Building a book in version 17

Version 17 adds ways to make one run's book unlike another's. They work together,
and there is no upper limit on a book that found the right pieces: such a run is meant
to become stronger than anything in ordinary play.

Inscriptions, champions and relics reach the duel as the hero's *boons*
([battle_boons.gd](../game/src/duel/battle_boons.gd)). The original rules carry out
every effect, and the computer opponent foresees them like anything printed on a card.
A duel outside version 17 has no boons and plays exactly as before.

### Pages from every race, and themes

A book may hold spells of all four races, with no limit but the usual four copies. How many
turn up is left to the road. What pages have in common is a *theme*
([themes.gd](../game/src/expedition/themes.gd)): the twelve study paths and fourteen families
of printed spells across the races, such as gases and toxins, fire and lightning, sacrifice
or healing. A theme chooses what is offered and changes no card.

- **Folios.** After the study path the hero may take one of three folios, or keep the book
  for 10 gold. A folio is three pages of one theme and at least one of the three holds
  another race's magic. Its pages replace three of the same kind and about the same cost,
  starting pages first. In Act I no page costs more than 4 or is unique.
- **The theme of a book** is the one most of its added pages share, from two pages on, or
  the one the hero looks for. It stands among the relics and gear.
- **Looking for similar pages** is free at every camp and merchant: pick a page, and its
  theme is looked for until another is chosen. Taking a folio does the same.
- **Battle rewards.** One page follows the book's theme six times in ten, always while the
  hero looks for it. In an ordinary battle one page is another race's a third of the time;
  elites and guardians always bring one.
- **Merchants** have five spells. The fourth follows the theme, the fifth is another race's
  and costs a quarter more.

### Inscriptions

An inscription belongs to a spell and works on every copy of it. **Cast** happens when
the spell or creature is played from the hand, **Death** when the creature dies.

| Effect | Cast | Death | Lowest cost |
| --- | :-: | :-: | ---: |
| 2 damage to the enemy hero | yes | yes | 1 |
| 4 damage to the enemy hero | yes | yes | 3 |
| 1 damage to every enemy creature | yes | yes | 1 |
| 2 damage to every enemy creature | yes | yes | 3 |
| 3 damage to every creature in play | | yes | 5 |
| Draw a card | yes | yes | 1 |
| Gain 2 ether | yes | yes | 3 |
| Summon a small creature of the hero's race | yes | yes | 2 |
| Gain an ether channel | yes | | 3 |
| Enemy creatures rest | yes | | 5 |
| Return the last creature from your graveyard, 1 damage to the enemy hero | | yes | 3 |

The lowest cost keeps cheap pages from feeding themselves. A spell takes two
inscriptions of each kind (one of each since version 20, see below) and a run holds ten. Inscriptions of spells that left the book
make room when it is needed. Sources: two thirds of ordinary spell rewards and
every elite and guardian reward have one inscribed spell; merchants sell a marked
page for 15 gold more, or inscribe a page for 36; the Page Engraver
does it for free, and a camp visit can be spent on one of two inscriptions.

In a duel the inscription is part of the card's text, in the hand, the spellbook, the
graveyard and the creature's tooltip. A creature with a Death effect bears a gravestone in the
row of ability icons under its numbers, until it falls. When an inscription works, a sign
shows at the creature (or the caster), damage to a hero flies there as a bolt, and a spell it
casts plays that spell's own effect. The results wait for what is seen.

**Version 20** bounds what one creature can carry. A player's book of eight pages with four Aviak
Assassins (3 ether, two damaging Cast inscriptions, Echoing Bell, Restless Hourglass, champion +6/+6)
hurt the enemy hero by 12 with each copy played. The computer played it on both sides against the
last guardians, 16 to 24 duels a row:

| Book | Won | Rounds |
| --- | ---: | ---: |
| As the player had it | 100% | 4.6 |
| The same, champion not grown | 100% | 5.3 |
| The same without the Bell | 100% | 5.3 |
| The same without inscriptions | 75% | 18.8 |
| Version 20, Cast: 4 damage, Death: 2 ether | 80% | 6.4 |
| The same without the Bell | 80% | 9.3 |
| Version 20, Cast: small creature, Death: 4 damage | 85% | 8.7 |
| Version 20, Cast: 2 damage to every enemy creature, Death: 4 damage | 80% | 9.9 |
| Version 20, Cast: 2 ether, Death: 4 damage | 70% | 11.8 |

So the damage was in the inscriptions stacked on one cheap creature, and the champion is as it was. A
spell takes one Cast and one Death inscription. The Echoing Bell and the Tomb Lantern repeat every
inscription, without exceptions: they make the duel shorter, not surer. On the same 60 roads, Traveller, whole journeys under versions 19 and 20 were
won about equally: 28% and 27% with the inscription plan, 38% and 42% with the champion (measured with a
weaker Bell and Lantern).

The Heavy Clasp and the Restless Hourglass used to give each card 3 and 9 more charges, which made a tiny book of the
best pages the answer to everything. Since version 20 they give none; the extra draw every second turn, the stronger creatures and
spell potency stay. In 60 journeys each the small-book plan won 22% under version 19 and 30% under version 20, which is the same within the error.

A road of version 20 offers other inscriptions, so its heroes are kept apart on the server
(`ELExpeditionRivals.HERO_RULES`). A game asks for heroes of version 20 first and then, for gates still
empty, for the older ones, whose journeys it walks again under version 19.

### The champion

One creature of the book can become the champion. All its copies arrive with +1/+1, and
it gains +1/+1 for each elite, +2/+2 for each guardian, and more at camps and with the Beast
Handler, who can also teach it First Strike, Flying, Trample, Lifetap or Haste. It can gain
twice its ether cost and no more, so a small creature stays small and a great one carries the
run. The champion is one plan among several.

### Relics to build around

Rare relics come from guardians, sometimes from an elite or a treasure room, never from a
merchant or as a starting gift.

| Relic | Price | Effect |
| --- | ---: | --- |
| Fork of Harmony | 80 | Spell potency +2. |
| Burning Lens | 85 | Spell potency +3; your creatures have 1 less power. |
| Calligrapher's Inkwell | rare | Spell potency +1 for every 3 different sorceries and enchantments in the active book. |
| Clan Banner | 75 | Creatures of the book's most common race get +1/+1. |
| Elder's Mask | rare | The same creatures get +2/+1 and First Strike. |
| Handler's Whistle | 70 | Creatures that cost 2 or less get +1/+1. |
| War Drum | rare | Creatures that cost 2 or less have Haste. |
| Ogre's Belt | 75 | Creatures that cost 6 or more get +2/+2 and Trample. |
| Heavy Clasp | 60 | With 12 pages or fewer, 3 more charges on every page (none since version 20), one more card every second turn, creatures +1/+1 and spell potency +1. A spell reward can be traded for cutting out up to two copies of a spell. |
| Restless Hourglass | rare | The book may shrink to 5 pages. With 8 or fewer, 9 more charges on every page (none since version 20), one more card every second turn, creatures +2/+2 and spell potency +2. The same cutting. |
| Echoing Bell | rare | Cast inscriptions work twice. |
| Tomb Lantern | rare | Death inscriptions work twice. |
| Engraver's Burin | 65 | Every spell offered as a reward is inscribed; merchants inscribe for half the price. |
| Motley Binding | rare | While no two pages are the same: potency +1, creatures +1/+1, one hero level more. |
| Ether Pump | rare | One more ether channel at the start of every duel. |
| Spiked Gauntlet | 70 | Creatures have 2 more power and 1 less health, at least 1. |
| Champion's Collar | 60 | The champion grows twice as much. |

**Spell potency** raises what spells cast from the hand do: damage and healing by its
amount, and the power and toughness an enchantment gives or takes. It does not change
artifacts, creature abilities or inscriptions.

**Version 20** lets potency reach the five enchantments with Recycling, which are cast once and used once a turn. Each use
does as much more as potency was when the enchantment was cast: Fireball, Rain of Stones and Burnout deal more
damage, Lesser Healing gives more life, and Repair Station hurts the other hero more. A Burnout that a hero
brings along as a power was never cast, so it stays as printed.

**Version 18** lets potency reach the spells whose strength is not a printed number. Each point:

| Spell | Adds |
| --- | --- |
| Hunger, Ravaging Hunger, Curse of Hunger | 1 damage to each creature they hurt, on top of its own power. A creature without power is still spared. |
| Drowsy Gas, Depressing Gas | takes 1 more power from every creature |
| Frenzy Gas | takes 1 more toughness from every creature |
| Suffocating Gas, Weak Toxin, Strong Toxin, Envenoming | 1 more damage a turn |

A spell's text gives its strength with potency: a raised number stands between asterisks
("Deals \*3\* damage"), and a Hunger ends with what is added (\*+2\*). So do the pages on the
road and the spells already in play (`ELBattleBoons.told`, `grown`).

Each copy keeps the strength it was cast with. Other enchantments on a hero, such as Anger,
and spells paid with any amount of ether are still not raised. Nothing on the road differs from version
17: a journey told under either leads to the same hero, so both share the heroes of other
players (`ELExpeditionRivals.HERO_RULES`).

The same roads under both rules, won by the computer's simple traveller
(`expedition_run_bench.gd --plans=venom,spells`; `venom` looks for Hunger, gases, toxins
and potency). Differences of this size are within what luck explains:

| Plan | Level | Version 17 | Version 18 |
| --- | --- | ---: | ---: |
| Hunger, gases and toxins | Traveller | 43 of 156 | 50 of 156 |
| Hunger, gases and toxins | Trial VI | 6 of 104 | 9 of 104 |
| Spells | Traveller | 39 of 104 | 36 of 104 |
| Spells | Trial VI | 10 of 104 | 11 of 104 |

## Twenty-two encounter types

The original Wayside Spring, Magic Mirror, Shrine of Nature, Abandoned
Laboratory, and Bridge Warden remain. The laboratory and warden still unlock from
Act II. New events are:

| Encounter | Decision |
| --- | --- |
| Caravan in the Mist | Browse the merchant or take 12 gold for guiding the caravan. In version 14, you may return to the guiding choice until you buy something or use a merchant service. Cancelling a pending purchase keeps that option available. |
| The Lost Courier | Invest 20 gold for 55 after two future victories, or take 10 gold immediately. One contract may be active; it survives act transitions but must finish before the Last Haven. Late contracts are disabled when no route has two remaining scheduled nonfinal wins. |
| The Chaot Forge | Pay 32 gold to exchange a chosen common/cantrip page for one of its affordable rarer recipes, or pay 38 for an available skill-training session. Choose one service. |
| The Wounded Cartographer | Carry him across for 24 / 28 / 32 gold at a cost of 4 / 5 / 6 life in Acts I / II / III, or pay 22 gold to recover 40% of maximum life. Versions 8–11 keep 4 life for 38 gold. |
| The Veteran's Trial | Accept an optional elite duel for its relic/artifact choice and spell reward, with 30 extra gold for victory by round 6. A loss ends the run. |
| The Sealed Vault | Claim the shown relic for 50 gold or 12 life. Both payment methods buy the same relic. Version 8 keeps 55 gold / 8 life. |
| Feast of Wanderers | Recover 15% life for free, pay 25 gold for 60% recovery, or pay 16 for one extra hero level in the next duel only. Provisions do not stack. |
| Gnome-Artificer | Inspect up to two unowned relics; exchange one of your own and 12 gold for the chosen passive. Select the incoming relic, then the outgoing one. Back cancels without paying. A Master's Seal supporting a third training session cannot be traded away. |
| Border Outpost | Pay a 10-gold bond. Within the next two victories, defeat an elite for 40 gold, or win by round 8 for 30 gold. Only one bounty can be active. Failed/expired bounties pay nothing; guardians do not fulfill the elite bounty. |
| The Kinet Archive | Pay 18 gold to change your study path, including a return to unrestricted offers, or take 12 gold for your notes and keep your current focus. Version 14 disables a late switch that cannot change any remaining offer. |
| Reality Convertor | Pay 12 gold to bind two identical active common/cantrip pages into one affordable rarer page of the same class, or salvage metal for 10 gold. |
| The Market Place | Choose one of up to three affordable common/cantrip pages: add it to the active book, replace a page, or keep it in reserve. Alternatively, take 12 gold for the catalogue. Version 11 remains reserve-only. |
| Shrine of Knowledge | Rehearse an active spell for the normal opening hand at no gold cost, or earn 12 gold copying the scholar's notes. Choose one. Added in version 14. |
| Artifact Constructor | Take one unfinished project from up to three fixed offers, or gain 12 gold sorting salvage. Assembly at a later camp or the final Haven replaces the carried travel artifact only when completed. Added in version 15. |
| The Page Engraver | Inscribe one page with one of three effects, cut one page out, or carry her plates for 14 gold. Added in version 17. |
| The Beast Handler | Name a champion, or drill yours for +2/+2, teach it one of two abilities, or hand its growth to another creature; or feed the monsters for 14 gold. Added in version 17. |
| The Motley Cart | Buy one of three folios for 24 gold, or sort loose pages for 14. Added in version 17. |

Act I always holds the Engraver and the Handler when it has two event rooms. Each later act
holds one of them, and the cart when it has a second event room.

Every event permits leaving. Life-cost choices require enough life to survive.
Offers and requirements are visible before confirming. An act assigns a shuffled
bag of distinct events to its event rooms, preventing repetition within that act.
Provisions, courier progress, and bounties appear in the route journal and Deck
panel. Bounties with no suitable remaining scheduled opponent are disabled.
From version 10 onward, offers check the actual two-victory deadline across act boundaries: an
intervening guardian consumes a victory without satisfying an elite bounty.
It also accounts for an available Compass detour. An offer promises a possible
route, not payment if you subsequently choose fewer or different combats.
The last Haven expires unfinished contracts, preventing promises of useful
post-run payments. The Veteran's Trial keeps its more demanding **round-6** bonus.
The paid Feast is disabled when its free modest meal would restore exactly the
same missing life. Provisions are disabled when the current effective hero level
is already 20. These guards do not change healing amounts or combat levels.

After a completed decision, a receipt shows actual gold, life, active-page,
reserve-page, relic, training, and preparation changes. It survives saving and
remains visible until the next room; merchant purchases update it while shopping.
Version 12 gives completed encounters a short closing line above those changes.
The scene establishes who is there and what happened; choice descriptions carry
costs and effects. English and Russian use the same rules and outcomes.

## Reading and choosing

Every screen of a run follows the same three rules:

- **The left shows what is offered.** The map, a reward, a merchant or an event.
  A click only picks something.
- **The right explains it and acts.** The full rules, what would change, the
  price, and one button that names the action. Nothing is spent before it.
- **The bottom is yours.** Relics and gear, all 24 places of the book sorted by
  ether, and the reserve. Any of them can be read at any time.

Travel artifacts, relics and legacies each have a picture of their own on a dark
teal ground (`ELExpeditionLook.ITEMS`). The game's own artifacts, kept or
borrowed, keep their original icons.

Services that work on a page (removing, copying, rewriting, swapping, replacing,
rehearsing) are done by picking that page in the book at the bottom. Between the
card that comes and the card that goes stands a list of what the book gains and
loses. A spell offer can also be dragged onto a page or an empty place; the
button still has to confirm it.

An elite's challenge gate shows the opponent once and compares the challenges by
life, level and extra gold. Camps list free preparations first, then the
services that end the visit. Bought and unaffordable stock stays in its place
and says why it is closed. **Open the book** shows the spells as a cost curve,
the relics and powers, and the state of the next duel. An opponent's book uses
the same curve. **Journey** shows the road so far and explains the map's signs.

Escape always goes one step back: out of a view, out of a service, or off a
picked offer. It never leaves the run while a choice waits. On the road it opens the
start page, where the saved run can be resumed, and from there the main menu. In windows narrower
than 3:2 the explanation moves under the offers. Older saves use the same
screens with their own rules.

The elite bounty explicitly distinguishes its objective from its deadline:
a guardian win uses one of the two chances but does not complete an elite bounty.
Late offers warn when only one further victory can pay before the Last Haven.

## Opponents

Rules version 16 draws opponents from 120 books of the Etherlords II campaign,
led by 104 different figures, plus twelve guardians. Versions 1–15 had 21 and five.

| | Act I | Act II | Act III |
| --- | --- | --- | --- |
| Ordinary duels | 27 (was 5) | 25 (was 4) | 25 (was 4) |
| Elites | 14 (was 2) | 15 (was 3) | 16 (was 3) |
| Guardians | 6 (was 2) | 5 (was 2) | the White Lord |

All five factions take part. The Pale lead about one duel in ten in Act I, one in
five in Act II and one in four in Act III.

The whole run is cast from its seed at once. No figure stands in two rooms of a
run, the duels of one floor belong to different factions, and neither the path
taken nor the rooms inspected change who waits elsewhere. Level and life follow
the curve of version 15. The first duel comes from a list of gentle books.

**How the lists were made.** `tools/expedition_opponent_survey.gd` let every
campaign opponent with a portrait, a usable book and no battle script fight eight
fixed books, moving first and second, at the level and life of each act: 16
computer-played duels for each opponent, act and kind. Elites that passed fought
48 more with the faction plans below worked into their books, since nearly every
elite has one; those decided. A newcomer had to land where the act's older
opponents already were:

- the reference player's margin (life left in won duels as a share of full life,
  0 for a defeat, averaged) within the lowest and highest of the old list;
- its wins within one duel in sixteen of the old lowest and highest, and not
  unbeatable;
- no spell that costs nothing only because the campaign never sells it. This
  leaves out Konung, a 9/9 for 0 ether;
- no guardian's figure.

| List | Old margins | Old mean | New mean |
| --- | --- | --- | --- |
| Act I ordinary | 0.65–1.00 | 0.84 | 0.85 |
| Act I elite | 0.35–0.79 | 0.57 | 0.57 |
| Act II ordinary | 0.32–0.85 | 0.55 | 0.54 |
| Act II elite | 0.12–0.40 | 0.24 | 0.24 |
| Act III ordinary | 0.19–0.39 | 0.25 | 0.26 |
| Act III elite | 0.00–0.23 | 0.10 | 0.11 |

The same reference player then fought rooms of real runs, 120 seeds and four
duels a room, for each act and kind (margin, share of duels won):

| Room | Version 15 | Version 16 |
| --- | --- | --- |
| Act I ordinary | 0.82, 97% | 0.86, 95% |
| Act I elite | 0.54, 74% | 0.54, 70% |
| Act II ordinary | 0.60, 76% | 0.65, 79% |
| Act II elite | 0.22, 25% | 0.27, 36% |
| Act III ordinary | 0.31, 48% | 0.37, 51% |
| Act III elite | 0.08, 11% | 0.11, 16% |

The error of a margin is about 0.02–0.03. Version 16 is equal or slightly
gentler, most in the elites of Act II.

The new guardians have no battle scripts. Their level and life were set by 96
duels each, against 96 for the older guardians of the act:

| Guardian | Level, life | Wins of 96 | Margin |
| --- | --- | --- | --- |
| Worm Queen (old) | 3, 19 | 84 | 0.36 |
| Mother Bee (old) | 4, 21 | 15 | 0.10 |
| Ogre King | 2, 18 | 25 | 0.21 |
| Black Dragon | 6, 28 | 33 | 0.32 |
| Walking Horror | 3, 22 | 36 | 0.30 |
| Gargantuan Fingus | 3, 26 | 43 | 0.35 |
| Mother Tick (old) | 7, 30 | 6 | 0.02 |
| Red Dragon (old) | 5, 32 | 15 | 0.12 |
| Blue Dragon | 6, 36 | 10 | 0.09 |
| Evil Eye Mother | 5, 34 | 13 | 0.10 |
| Cyclop | 5, 28 | 15 | 0.11 |

These numbers compare opponents with each other. They are not win rates of
players: both sides are the computer with a small search budget, the books are
fixed, and the relics and powers of a run are absent.

## Tactical encounter variety

New runs can encounter thirteen faction plans: bee swarms, treant growth, venom,
fungus sacrifice, raiders, direct damage, night hunters, aerial patrols, tempo,
spirit recursion, repairs, machine augmentation, and toxins. The Pale have none.
Scouting names the plan by its creatures and gives a counterplay hint alongside the actual opponent spellbook.

Each plan changes only a small part of the original book: up to 3–5 cards,
depending on act and encounter type. It retains at least half the original book
and at least one copy of each original unique creature. New cards must be legal,
implemented, non-artifact, same-faction, under the cost limit, and within four
copies. If the transformation cannot be made safely, the original book is used.

The opening normal duel and some later ordinary encounters keep their original
books. Poison and spirit plans unlock in Act II. Scripted encounters and all
guardians preserve their original scripts and decks. Eight-floor acts stretch
the existing difficulty curve; they do not accidentally count as later acts.

## Verification and remaining playtesting

The new checks run in the actual Godot game code with explicitly synthetic
tables and small campaign maps. They do not read or overwrite the player's
Expedition checkpoint.

```sh
godot --headless --editor --path game --import
godot --headless --path game --script ../tools/expedition_expansion_check.gd
godot --headless --path game --script ../tools/expedition_v10_check.gd
godot --headless --path game --script ../tools/expedition_v11_check.gd
godot --headless --path game --script ../tools/expedition_v12_check.gd
godot --headless --path game --script ../tools/expedition_v16_check.gd -- --el2=<Etherlords II folder>
godot --headless --path game --script ../tools/expedition_v17_check.gd -- --el2=<Etherlords II folder> --baseline=<run.gd of 0.57.0>
godot --headless --path game --script ../tools/expedition_v18_check.gd -- --el2=<Etherlords II folder>
godot --headless --path game --script ../tools/expedition_save_failure_check.gd
godot --headless --path game --script ../tools/menu_escape_check.gd -- --no-movies --edition=el2 --part=modes
godot --headless --path game --script ../tools/expedition_v11_economy_check.gd -- --seeds=64
godot --headless --path game --script ../tools/expedition_tactics_check.gd
godot --headless --path game --script ../tools/expedition_ui_check.gd
godot --headless --path game --script ../tools/expedition_power_ui_check.gd
godot --headless --path game --script ../tools/expedition_opening_ui_check.gd
godot --headless --path game --script ../tools/expedition_artifact_ui_check.gd
godot --headless --path game --script ../tools/expedition_item_icons_check.gd
godot --headless --path game --script ../tools/expedition_journey_stress.gd
godot --headless --path game --script ../tools/expedition_economy_balance.gd -- --rules=12
```

Use the repository's supported **Godot 4.7**. The lifecycle checks cover seeded
routes, full journeys and retry, all new event and relic effects, shop boundaries,
real duel startup and checkpoint restore, malformed saves, and old route hashes.
The UI suites check real controls in English and Russian at 1280×720, 1024×768,
2560×1080 and 3840×2160. Headless
UI checks verify sizing, visibility, and interactions, not a rendered screenshot
of the original game's art.

The journey stress check uses forced victories with simulated damage and round
counts, random enabled decisions, and a JSON round trip after every transition.
It tests completion and checkpoint consistency, not whether an AI can win.

The original installed assets are required for end-to-end playtesting. The
automated suite proves state and transaction behavior; it does not establish
win rates or subjective difficulty. The next balance pass should compare a
recovery route, an elite-focused route, and a small-book route with all four
factions, particularly against the original scripted guardians.


## Balance evidence for version 9

The structural economy audit enumerates seeded routes and uses the actual run's
payout, shop, and event rules. Its route averages are uniform over enumerated
paths, not predictions of player choices or win rates. It exposed late payouts
without a useful merchant, dead final-elite relic offers, and the original
Purifier Stone's rapidly growing savings. The Haven, late-offer filtering,
differentiated relic prices, fixed removal discount, and contract deadline guards
address those concrete cases.

The combat benchmark plays real native-AI duels with printed spell/creature data
from the checked-in wiki and starter books recovered from checked-in duel
snapshots. It never forces the winner. Original campaign mobs and full original
mana-income tables were unavailable. Therefore its enemy books and interpolated
income remain explicit proxies. The fixture records provenance, and the benchmark
uses paired seeds/opening sides, bounded search, and separate failure tracking.
It is a controlled comparison, not an installed-game campaign win-rate estimate.

These comparisons supported retaining the existing level relics: their effect
varied by faction, deck, draw, and search budget. They supported an eight-round
Ember Purse/swift-bounty threshold: six rounds rarely triggered, while eight
favored pressure and compact books over slower engines. Ten rounds was too
broad for that intended niche. Ordinary reward healing was not reduced without
reliable original-content damage distributions.

Reproduce the combat fixture and a bounded pilot from the repository root:

```sh
python3 tools/expedition_balance_fixture.py --workspace /tmp/expedition-balance
godot --headless --path game --script ../tools/expedition_combat_balance.gd -- \
  --fixture=/tmp/expedition-balance/fixture.json \
  --output=/tmp/expedition-balance/pilot.jsonl \
  --styles=starter --variants=base --limit=8 --think-ms=0
```

The delivered handoff supplies the exact benchmark commands, assumptions, and
recorded reports for this pass.

## Balance evidence for version 10

The new offer audit compares the actual reward and merchant functions over
12 study paths, three acts, and 64 seeds. All 2,304 focused reward selections
and ordinary merchant selections contained an affordable eligible path card.
The corresponding unfocused baselines did so in 45.4% and 38.5% of cases.
The other two normal reward slots and three merchant slots stayed exactly
unchanged. Separate capped-copy and missing-pool cases retained legality and
fell back to the ordinary selection. These are offer-distribution checks, not
combat or player win-rate estimates.

Another 216 actual native-AI duels compared elite profiles on Standard and
Veteran and tested Living Heart's extra life. Previously recorded matching
+1-level cases supply an explicitly reused Blood Crown comparator. Early
Fortified foes were easier for the tested starter books, which prompted the
Act II eligibility gate. Midact effects differed across pressure, engine, and
compact books. The fixture's original-data limitations remain the same as in
the previous pass.

Living Heart preserves more life in these controlled duels. Its future merchant
surcharge, and Blood Crown's lost spell-reward recovery, require whole-run
decisions that single-duel comparisons do not price. A separate economy audit
checks exact combined prices and records recovery opportunity ceilings; those
ceilings are not predicted damage or realized healing loss.

After generating the fixture shown above, run the catalog and offer audits:

```sh
godot --headless --path game --script ../tools/expedition_paths_check.gd -- \
  --fixture=/tmp/expedition-balance/fixture.json
godot --headless --path game --script ../tools/expedition_draft_audit.gd -- \
  --fixture=/tmp/expedition-balance/fixture.json --seeds=64 \
  --output=/tmp/expedition-balance/draft-audit.jsonl
```

## Balance evidence for version 11

The printed-card audit covers 3,072 faction/path/act/seed scenarios. Its 29,184
source recipes all offered two distinct, legal, affordable alternatives, and
20,160 eligible focused recipes all included a matching study card. Market Place
offers preserve their first two ordinary slots while guiding the third where
possible. Separate sparse-catalog, copy-cap, aliasing, and consumption cases are
included in 182,834 assertions, with zero failures.

The previous Mirror's randomly chosen replacement exceeded the new act cost
ceiling in 63/256 Act I cases, 23/256 Act II cases, and 6/256 Act III cases.
Those fixed starter/seed comparisons explain the affordability change; they
are not campaign encounter probabilities.

A bounded new experiment played 40 actual native-AI duels: the same four
recorded starter matchups and both starting sides across the original book,
two Forge alternatives, and the corresponding two Convertor alternatives. All
completed without runner failures. Each changed group won five of eight cases,
versus four of eight for the baseline, but switching Convertor alternatives reversed
four paired outcomes. The Convertor books began with 30 spell charges rather than
32. Removing that extra source page sometimes lost a win and sometimes improved
a matchup, reflecting both finite charges and changed draws/AI decisions.
The Forge and Convertor gold payments are not priced by a single duel, and these
were not Mirror treatments: no three-life payment was applied.

The independent economy audit checked 33,792 node/act/opportunity/inclusion
states, including ordinary paths, Compass detours, and generated optional event
duels. The optimistic bounds never underestimated a legal route. Across 128
late merchants per version, v10 offered 26 economic relics unable to repay
their price and 12 Master's Seals unable to enable a third training session.
Version 11 offered none of either, while retaining a relic at every sampled
merchant. A direct comparison with the frozen version-10 implementation kept
all 4,224 sampled room offers and every sampled route/event assignment unchanged.
This measures eligibility and upper bounds, not player behavior or expected value.

Reproduce the new printed-card and bounded combat checks after preparing the
fixture above:

```sh
godot --headless --path game --script ../tools/expedition_crafting_check.gd -- \
  --fixture=/tmp/expedition-balance/fixture.json --seeds=64 \
  --output=/tmp/expedition-balance/crafting.jsonl
godot --headless --path game --script ../tools/expedition_crafting_combat.gd -- \
  --fixture=/tmp/expedition-balance/fixture.json \
  --output=/tmp/expedition-balance/crafting-combat.jsonl \
  --nodes=25000 --think-ms=0 --limit=40 --total-ms=240000 --game-ms=30000
```

## Balance rationale for version 12

The reserve previously charged twice for a situational spell: acquiring the page
used a reward or gold, then preparing it used an entire camp action. At the base
24 / 28 / 32 life caps, that could mean giving up 8 / 9 / 10 life of camp healing,
18 gold from foraging, or an available training session. Free rearrangement keeps
the acquisition cost and two-page limit while making preparation practical.
It preserves total ownership, active size and charges, including Crest eligibility.
The camp still permits only one main service, and combat still locks the book.

The Market Place now permits active placement because finding a readable page should
not require another stop. Its reward still competes with 12 gold, grants only one
page and uses the existing affordable common/cantrip pool. The four-copy limit
includes reserve pages, and a full book must replace rather than add a page.

The Cartographer's previous 38 gold for 4 life paid 9.5 gold per life in every act.
The new 24 / 28 / 32 gold for 4 / 5 / 6 life pays 6.0 / 5.6 / 5.33 gold per life.
The life cost remains about 17–19% of base maximum life, and the reward still
exceeds safe 18-gold foraging by 6 / 10 / 14 gold. These are resource comparisons,
not estimates of how often a player should take the bargain. Medicine stays
22 gold for 40% recovery. Combat levels, printed spells, Forge and Convertor prices,
reward healing and guardian scripts did not change in this pass.

The v12 lifecycle suite exercises these transactions and save boundaries with
synthetic content. Its frozen-v11 comparison covers 1,056 controlled room states
and 23 reachable selection/completion stages, using the old core with current
shared content and localization. The headless UI suite checks both languages;
full journeys use forced victories and JSON restoration after each transition.
This pass adds no native-AI duels or original-asset campaign win-rate evidence.
Earlier combat reports are retained as historical evidence, not counted again.


## Wiki writing and combat powers in version 13

The current scenes and endings, study descriptions, relic setting details and
scouting text now draw on the repository’s English and Russian wiki. The
[source map](expedition_lore_sources.md) identifies the exact articles and
printed-card pages, and separates canonical setting facts from new Expedition
meetings, items and reward rules. Costs stay in the choices; scenes explain why
the decision arises. The damaged Recharger and the courier contract explicitly
connect their life/gold costs to the situation.

The ten guardian powers above add sacrifice, permanent channel growth, temporary
stat transfer, revival, cast-triggered draws, arrival control and aspect exchanges.
They occupy the existing two major-reward slots. The normal spell engine handles
their activated costs, legal targets, dispels, damage and charge limits. No printed
card or native-AI combat rule was altered for this pass.

New tests cover acquisition through both guardians, free preparation, pending-page
isolation, saved ownership, malformed markers, dispels, exact resumed random state,
all ten effects and native state representation. The focused power UI checks both
languages at 1280×720, including the active-book warning for Transfer Aspects.

To reproduce the added checks with the supported Godot 4.7 runtime:

```sh
python3 tools/expedition_balance_fixture.py --workspace /tmp/expedition-balance
godot --headless --path game --script ../tools/expedition_attunements_check.gd -- --fixture=/tmp/expedition-balance/fixture.json --output=/tmp/attunements.json
godot --headless --path game --script ../tools/expedition_v13_check.gd -- --fixture=/tmp/expedition-balance/fixture.json --baseline=/path/to/v12/run.gd --seeds=16 --output=/tmp/v13-integration.json
godot --headless --path game --script ../tools/expedition_power_ui_check.gd
godot --headless --path game --script ../tools/expedition_v13_combat_balance.gd -- --fixture=/tmp/expedition-balance/fixture.json --styles=pressure,engine,thin,pale --enemy-style=pressure --player-level=4 --enemy-level=6 --player-life=28 --enemy-life=30 --nodes=12000 --think-ms=0 --limit=136 --total-ms=900000 --output=/tmp/power-balance.jsonl
```

The released pass completed 1,872 v13 integration assertions, 716 focused power
assertions, 126 focused UI assertions and 744 existing UI assertions, with zero
failures. Its v12 frozen comparison covers 1,056 room states and 23 lifecycle
stages. The older rule suites also pass.

There are 176 new complete AI-versus-AI duels: 136 paired power comparisons and
40 additional Green/Black engine-matchup probes. No winners were assigned and
all actions were accepted. These use the existing documented wiki-card and
interpolated-income harness, not original campaign scripts. Two-power builds
have real synergies, but their results depend on the matchup; the second probes
did not reproduce automatic wins. Full installed-game guardian playtests and
human feedback remain the next evidence needed for stronger balance claims.

## Version 14 verification

The completed checks cover the opening-hand rule, run persistence, offer changes
and UI, including the final free set-aside and reactivation controls:

| Check group | Assertions | Failures |
| --- | ---: | ---: |
| Run integration and compatibility | 1,635 | 0 |
| Opening-hand engine | 4,352 | 0 |
| Version-14 offers and guards | 2,118 | 0 |
| UI: 190 opening-spell checks, 126 power checks and 744 existing checks | 1,060 | 0 |

The integration suite includes 1,056 frozen-v13 room comparisons, 23 lifecycle
stages, four prepared-duel setups and five kinds of caravan purchase. It checks
suppressed preparation at camp and Haven, save identity and exact continuation.
Earlier versions 1–12 were also tested before the final version-14-only toggle
addition; those reports retain that source provenance. Controlled victories in
the integration tests reach lifecycle checkpoints and are not AI win-rate evidence.

The UI checks exercise English and Russian at 1280×720, including camp
cancellation, paid Haven confirmation, the free scholar lesson, reserve
inactivity and restoration, last-copy removal, free suppression and reactivation,
checkpoint reload, and route-inspection focus.
All three UI suites exited successfully with no runtime errors or warnings.
They use headless layout checks and synthetic tables; original-art rendering
and human playtesting are not covered by these totals. These assertion counts
do not establish a win rate or a final balance conclusion.

The new combat experiment completed **96 actual AI-versus-AI duels** across
32 matched contexts: four factions, two authored book styles, two enemy/seed
contexts and both starting sides, each with no preparation, a prepared cheap
creature and a prepared key spell. All games finished without refused commands,
empty decisions or assigned winners. Its **1,688 paired invariant comparisons**
also passed.

| Preparation | Wins / games | Openings changed from the matched baseline |
| --- | ---: | ---: |
| None | 17 / 32 | 0 |
| Cheap creature | 17 / 32 | 6 |
| Selected key spell | 15 / 32 | 20 |

These fixed matchups show why preparation can be set aside: selecting a known
page can displace another useful natural draw. Some losses became wins and some
wins became losses. The benchmark uses the real engine and native AI with
wiki-exported card data, authored opponents and the disclosed interpolated income
proxy. It does not simulate the camp's lost healing or supplies, the full run,
original guardian scripts or human choices. The 176 v13 power duels described
above remain historical evidence and are not part of these 96 new games.

The focused version-14 checks can be reproduced with Godot 4.7:

```sh
python3 tools/expedition_balance_fixture.py --workspace /tmp/expedition-balance
godot --headless --path game --script ../tools/expedition_opening_check.gd -- --fixture=/tmp/expedition-balance/fixture.json --baseline=/path/to/v13/state.gd --output=/tmp/opening-engine.json
godot --headless --path game --script ../tools/expedition_v14_offers_check.gd -- --fixture=/tmp/expedition-balance/fixture.json --baseline=/path/to/v13/run.gd --output=/tmp/v14-offers.json
godot --headless --path game --script ../tools/expedition_v14_check.gd -- --baseline=/path/to/v13/run.gd --output=/tmp/v14-integration.json
godot --headless --path game --script ../tools/expedition_opening_ui_check.gd
godot --headless --path game --script ../tools/expedition_power_ui_check.gd
godot --headless --path game --script ../tools/expedition_ui_check.gd
godot --headless --path game --script ../tools/expedition_power_ui_check.gd
godot --headless --path game --script ../tools/expedition_opening_ui_check.gd
godot --headless --path game --script ../tools/expedition_artifact_ui_check.gd
godot --headless --path game --script ../tools/expedition_v14_combat_balance.gd -- --fixture=/tmp/expedition-balance/fixture.json --nodes=12000 --think-ms=0 --limit=96 --output=/tmp/v14-combat.jsonl
```

### Version 15 interface verification

The artifact presentation checks and three existing interface suites passed
on Godot 4.7, in English and Russian at 1280×720:

| Suite | Checks | Failures |
| --- | ---: | ---: |
| Artifact projects, replacement, assembly and recharging | 402 | 0 |
| Opening-spell preparation regression | 190 | 0 |
| Guardian powers and skill inspection regression | 126 | 0 |
| Earlier Expedition interface regression | 744 | 0 |
| **Total** | **1,462** | **0** |

The new suite checks exact confirmation payments, cancellation without
changes, old-project versus old-artifact loss, depleted items, shared
Artificer limits, merchant reuse guards, the final Haven, life-cost recharging,
elite reward exclusivity, JSON reloads, unfinished-project text after both
victory and defeat, and the version-14 interface boundary.
It also checks that artifact details explain spell triggers without displaying
the source spell's ether price as an activation cost. All four commands exited
successfully; the complete logs contained no parse errors, runtime errors or
warnings.

These are headless layout and flow checks using synthetic profiles. They do
not verify original-art rendering, human play, or combat balance. Earlier
versioned combat and integration results above remain historical evidence;
they are not additional version-15 artifact duels.

```sh
godot --headless --path game --script ../tools/expedition_artifact_ui_check.gd -- --report=/tmp/v15-artifact-ui.json
godot --headless --path game --script ../tools/expedition_opening_ui_check.gd
godot --headless --path game --script ../tools/expedition_power_ui_check.gd
godot --headless --path game --script ../tools/expedition_ui_check.gd
godot --headless --path game --script ../tools/expedition_power_ui_check.gd
godot --headless --path game --script ../tools/expedition_opening_ui_check.gd
godot --headless --path game --script ../tools/expedition_artifact_ui_check.gd
```

## Balance evidence for version 17

[expedition_run_bench.gd](../tools/expedition_run_bench.gd) plays whole journeys on the
installed cards: the smarter opponent plays the hero's duels at 2,000 positions a move, and
a simple plan picks routes and rewards. Final rules with folios and pages of every race, 150
journeys a level, 30 for each of five plans:

| Level | Won | Reached Act II | Reached Act III |
| --- | ---: | ---: | ---: |
| Traveller | 19% | 57% | 31% |
| Trial I | 19% | 51% | 30% |
| Trial II | 17% | 60% | 28% |
| Trial III | 16% | 50% | 28% |
| Trial IV | 11% | 46% | 23% |
| Trial V | 9% | 45% | 17% |
| Trial VI | 4% | 37% | 17% |

Before folios and pages of other races, on 300 journeys a level: 20, 21, 19, 16, 13, 6 and 6%.
The wider offers did not make the levels easier for this player.

One standard error is about 3 points, so neighbouring levels are not told apart by this;
the slope is. Trials I and II are about gold and rest, which the plan handles poorly.
Under version 16 the same player won no journey on Standard and none on Veteran.

Over all levels the plans won 20% (many small creatures), 15% (spells), 11% (champion),
11% (small book) and 10% (inscriptions), 210 journeys each. Before folios it was 19, 16, 17, 12
and 9%.

A book that reached Act II has about 15 pages, 9 or 10 of them added on the road and 2 or 3 of
other races. On Traveller, 40 journeys a plan: a plan that takes every race's pages ended with
8 foreign pages of 16 and won 5%. A plan that looks only for gases won 10%; of its 12 books
that reached Act III, two were all gas or nearly so (16 and 15 pages) and three more were half
gas. The same for fire and for sacrifice won 20% each.

Before folios, alone on Traveller, with only the champion plan allowed a
champion, 120 journeys each and before the starting books were revised: 23%, 14%, 12%, 9% and 8%.

The starting books were compared on the same 60 roads, because luck of the road weighs more
than the plan. Traveller; champion, horde and spells plans, 180 journeys a book:

| Book | Reached Act II | Won |
| --- | ---: | ---: |
| Synthet | 77% | 51% |
| Chaot | 67% | 35% |
| Vital, version 17 | 59% | 34% |
| Vital, as shipped | 46% | 21% |
| Kinet, version 17 | 49% | 23% |

On 120 roads the shipped Kinet book reached Act II in 23% and won 11%, the revised one 44% and
21%. An earlier 2% for the Vitals was the bench's own mistake: it named Spitting Fingus, which
cannot attack, as champion. It no longer picks such a creature.

The books a hero can open, on 40 other roads with all five plans, 200 journeys a book on
Traveller; one standard error is about 4 points:

| Hero | First book | Opens first | Opens second |
| --- | ---: | ---: | ---: |
| Kinets | 24% | Flock 20% | Slim Volume 32% |
| Synthets | 44% | Great Machines 33% | Scrapyard 51% |
| Vitals | 28% | Grove 24% | Spores 36% |
| Chaots | 28% | Flame 34% | Rat Pack 29% |

Slim Volume won half its journeys with the small-book plan. The first Flame, without its
inscription and with fewer creatures, won 8%.

Where journeys end, on 144 new ones a level (champion, horde, spells and inscription plans):

| Level | Lost in Act I | in Act II | in Act III before White Lord | to White Lord | Won |
| --- | ---: | ---: | ---: | ---: | ---: |
| Traveller | 59 | 31 | 0 | 21 | 33 |
| Trial VI | 86 | 29 | 4 | 16 | 9 |

A book that enters Act III wins nearly every duel there up to the last one. Losers to White
Lord had as many relics and added pages as winners.

That table led to the gentler Act I on Traveller, armed opponents in Act III and wounds that carry on.
With them, four last guardians and the revised ladder, 144 journeys a level on the same 36 roads
(champion, horde, spells and inscription plans):

| Level | Lost in Act I | in Act II | in Act III before the last duel | in the last duel | Won |
| --- | ---: | ---: | ---: | ---: | ---: |
| Traveller | 42 | 33 | 10 | 20 | 39 (27%) |
| Trial I | 54 | 33 | 4 | 15 | 38 (26%) |
| Trial II | 53 | 33 | 7 | 13 | 38 (26%) |
| Trial III | 63 | 28 | 9 | 13 | 31 (22%) |
| Trial IV | 67 | 49 | 2 | 7 | 19 (13%) |
| Trial V | 78 | 34 | 6 | 6 | 20 (14%) |
| Trial VI | 69 | 37 | 11 | 12 | 15 (10%) |

The plans won 22% (champion), 21% (inscriptions), 19% (many small creatures) and 18% (spells); the
small-book plan was not played. These levels are not comparable with the older tables one to one: the
roads, the guardians and the rules differ. The road weighs most: over two such runs the easiest of the
36 was won 36 times of 56, the hardest never.

The guardians of that time, since replaced, on 52 books saved before the last duel: White Lord fell to 75% of them, Tyne to
about 65%, Barnard to 67%, the Pteros to 77%. Beyond the Portal the same 52 books beat Diamanda 10 times.
In 144 Traveller journeys that went after the shards 21 were won, against 39 without: the shards cost
something, and none of that bench's 18 heroes who entered the Portal, with an earlier and stronger keeper,
got past her. In 144 journeys with a returning enemy 50 beat it, and 45 won.

Then wounds were replaced by [full life in every duel](#life) and the guardians by [rivals](#the-last-gate).
Again 144 journeys a level on the same 36 roads and plans; one standard error is 3 to 4 points:

| Level | Lost in Act I | in Act II | in Act III before the last duel | in the last duel | Won |
| --- | ---: | ---: | ---: | ---: | ---: |
| Traveller | 35 | 28 | 6 | 17 | 58 (40%) |
| Trial I | 37 | 40 | 11 | 19 | 37 (26%) |
| Trial II | 52 | 29 | 5 | 12 | 46 (32%) |
| Trial III | 45 | 37 | 8 | 15 | 39 (27%) |
| Trial IV | 70 | 21 | 10 | 18 | 25 (17%) |
| Trial V | 67 | 32 | 9 | 13 | 23 (16%) |
| Trial VI | 68 | 33 | 5 | 20 | 18 (12%) |

Trials I to III cannot be told apart by it, nor IV and V. Healing no longer leads: on Traveller a plan
that collects healing pages won 10 of 36, fire 10 and gas 15, on the same roads. On 69 other books saved
before the last duel White Lord fell to 75%, Konnar and Alpha-100F to 70%, Eileen to 65% and Mirabell to 62%.
Of the same 69, 9 got past Diamanda.

**Heroes at the gates.** The computer replayed its kept books at the gates against the usual guardian and
against another kept hero of the same act, all levels together; one standard error is 3 to 4 points:

| Act | Beat the usual guardian | Beat a hero |
| --- | ---: | ---: |
| I | 81% of 303 | 38% of 303 |
| II | 85% of 206 | 45% of 206 |
| III | 71% of 144 | 38% of 144 |

Whole journeys on the same roads, without such heroes and with one always there to come:

| Level | Won without | Won with | Lost to a hero |
| --- | ---: | ---: | ---: |
| Traveller | 36% of 140 | 17% | 44 |
| Trial III | 22% of 144 | 15% | 38 |
| Trial VI | 17% of 144 | 6% | 41 |

A player's first journeys have fewer of them: their own come only after a victory.

These rates compare levels and plans. They are not what a person will win.
