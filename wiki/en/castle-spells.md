---
title: Castle spells
category: rules
order: 62
summary: Etherlords global spells: how they are made and cast, and what each one does
---
In Etherlords a player also casts spells from the castle: the **global spells**. They are not battle cards. They are paid for with ether and resources, take days to make, and act on the [adventure map](adventure-map): they damage and repair castles, enchant heroes, start ethereal battles, build temporary forts, summon heroes and more. Etherlords II has no global spells.

The names are those of the English and Russian editions; the numbers come from the game's own table of global spells. Where the remake does more than the original program did, the section says so.

!objects el1/GlobalSpellCut/FullSpell = Global spell | el1/GlobalSpellCut/PartSpell = Global spell part

## Which spells you have

There is no research in the shipped game: each map gives every player its own list of castle spells, and the list grows only through scrolls found on the map.

- A **Global spell** scroll adds one spell: the first spell on the scroll that is colourless or of the player's colour.
- A **Global spell part** belongs to one of the great spells (Clock of the Apocalypse, Terminal Discharge, Ether Calm, Ether Leak, one for each colour). Three parts held by the same hero complete the spell; parts held by different heroes never do. An incomplete spell shows on the screen with a dim picture and cannot be ordered.
- Scrolls stay with the hero that found them. If the hero dies, the spells its scrolls gave leave the list. See [Map objects](map-objects).

Double-click your castle, or use the global spells button on the game panel, to open the **Global Spells** screen.

## Making a spell

The Global Spells screen has three rows of pictures: the spells you can order, the spells you control, and the spells of every player that act on your castle. Hover a picture to read the spell's text. The right-hand column shows each living player's castle with its energy; marks beside it show an ethereal defender and a coming ethereal attack.

1. Pick a spell in the top row. The screen shows its resource costs (red when you have too few), its ether cost and its daily upkeep. (The original showed the upkeep plus a tenth of the extra ether here, though each day it charged only the upkeep itself; the remake shows what you will pay.)
2. **More/Less ether** adds extra ether above the cost. Extra ether gives the spell **protection**, one point for every 10 extra ether, which makes it harder for rivals to dispel. It does nothing else, except for Ether Leak and Spell Blast (below).
3. **Start casting** pays the resources at once and starts the production. You make one spell at a time: ordering another spell replaces the current one, and the resources of the replaced spell are lost.
4. Every day, the ether you have left after hero upkeep and the upkeep of your active spells goes into the production. Today's free ether goes in as soon as you order, so a cheap spell can be ready on the same day. The screen shows the ether spent and required and the days that remain.
5. **Stop casting** cancels the production: the resources come back, the invested ether does not.

Each Summon spell's ether cost rises with every hero you have summoned: it is the cost in the table times one more than the number of heroes summoned so far.

## Casting a finished spell

When a spell is ready, the screen asks whether to cast it, or asks for its targets: a hero, a castle, or a hero and then a castle or a shop. The lists offer:

- **Hero**: your own living heroes. Recall, Defender of the Realm, Warrior of the Realm, Remote Use and the fortification spells do not offer a hero inside a fort or a training camp, or one already holding a fortification spell; Warrior of the Realm does not offer your Defender of the Realm.
- **Castle**: every living player's castle, your own and your allies' included, so check the target of Meteor or Decay. Warrior of the Realm offers only the castles of players you are not allied with, and the Ancient Tomb while it is open.
- **Shop**: every spell shop and rune portal you or an ally has explored, whoever owns it.

A right click on a hero's portrait opens the hero's screen; a right click on a shop's picture shows what that shop sells to the hero you picked. Closing the question with the cross keeps the spell ready: click its picture in the production slot to be asked again, and you are also asked every day until you cast it or stop it.

A spell is cast at once, during the day. Damage and repairs are counted at once but change the castle's energy at the end of the coming night, together with the attacks of heroes standing next to castles (see [the adventure map](adventure-map)).

## Upkeep and the ether budget

A castle's energy is the player's life. Ether comes from the castle and from ether nodes and pays, every day and in this order:

1. the upkeep of your heroes;
2. the upkeep of your active spells, in the order they were cast. A spell whose upkeep no longer fits is dropped;
3. the spell under production.

The ether still unused at the end of the day repairs the castle: 1 energy for 6 free ether, 2 for 24, 3 for 54, 4 for 96 (the square root of a sixth of the ether, rounded down). Ether you invest in spells does not repair the castle, so a castle under attack may do better making nothing.

Spells with an upkeep stay active until you dispel them, their upkeep is dropped, their hero dies or their target castle falls. **Dispel** on the Global Spells screen (or on the hero's screen) removes one of your own spells, with no refund. A spell without an upkeep acts once and is gone.

## Damage and repairs

!objects el1/GlobalSpell/METR = Meteor | el1/GlobalSpell/CRMB = Acid Vapors | el1/GlobalSpell/CHLG = Chain Lightning | el1/GlobalSpell/CLPS = Terminal Discharge | el1/GlobalSpell/CNTD = Clock of the Apocalypse | el1/GlobalSpell/REPR = Restoration | el1/GlobalSpell/RGRW = Breath of the Forest | el1/GlobalSpell/BNNT = Boon of Nature

| Spell | Ether | Resources | Effect |
|---|---|---|---|
| Meteor | 100 | 20 Ruby, 5 Frozen Flames | 7 damage to the target castle |
| Acid Vapors | 75 | 10 Emerald, 5 Ruby, 2 Frozen Flames | 4 damage to the target castle |
| Chain Lightning | 125 | 25 Ruby, 7 Frozen Flames | 4 damage to every castle of a player you are not allied with |
| Terminal Discharge | 300 | 100 Diamond, 10 Ruby, 10 Emerald, 10 Sapphire, 15 Frozen Flames | Your castle pays half its energy (rounded down) at once; the target castle takes that much |
| Clock of the Apocalypse | 300, upkeep 30 | 50 Ruby, 20 Frozen Flames | Every day all living castles, yours included, take 1 damage, then 2, then 3 and so on |
| Restoration | 75 | 10 Diamond, 5 Emerald, 2 Frozen Flames | Repairs 4 energy of your castle |
| Breath of the Forest | 100 | 12 Emerald, 3 Frozen Flames | Repairs 8 energy of your castle |
| Boon of Nature | 125 | 15 Emerald, 5 Frozen Flames | Repairs 4 energy of your castle and of every allied castle |

Each damage spell, each step of the Clock and Terminal Discharge's strike count as one attack, so shields, Erosion and Shock Resonance apply to them. A repair may lift a castle above its maximum during the night; at the end of the next day it falls back to the maximum.

In the original, Terminal Discharge did nothing and Boon of Nature repaired only the caster's castle. In the remake Terminal Discharge pays half your castle's energy (its text leaves the amount to the caster, and the screen has no number to choose), and Boon of Nature repairs your allies too, as its text says.

## Castle enchantments

These stay on a castle and cost upkeep every day. The first six are cast on your own castle without a target; the others ask for a castle.

!objects el1/GlobalSpell/ERBR = Chaos Shield | el1/GlobalSpell/SHIC = Shield of Ice | el1/GlobalSpell/ICBR = Ice Barriers | el1/GlobalSpell/AURP = Continuous Restoration | el1/GlobalSpell/WTWL = Fresh Breeze | el1/GlobalSpell/MSRP = Mass Restoration | el1/GlobalSpell/BLED = Decay | el1/GlobalSpell/FRGT = Erosion | el1/GlobalSpell/RSNC = Shock Resonance | el1/GlobalSpell/SPWD = Ether Leak

| Spell | Ether, upkeep | Resources | Effect |
|---|---|---|---|
| Chaos Shield | 75, 5 | 10 Ruby, 10 Emerald, 2 Frozen Flames | Your castle loses 3 less from each attack |
| Shield of Ice | 100, 7 | 10 Sapphire, 3 Frozen Flames | Your castle loses 5 less from each attack |
| Ice Barriers | 125, 10 | 15 Sapphire, 5 Frozen Flames | Your and your allies' castles lose 3 less from each attack |
| Continuous Restoration | 100, 10 | 15 Diamond, 3 Frozen Flames | Your castle's daily repair is doubled |
| Fresh Breeze | 75, 5 | 10 Emerald, 10 Sapphire, 2 Frozen Flames | Your castle's daily repair is one and a half times larger |
| Mass Restoration | 125, 15 | 15 Diamond, 5 Emerald, 5 Frozen Flames | The daily repair of your and your allies' castles is one and a half times larger |
| Decay | 200, 20 | 25 Diamond, 25 Emerald, 7 Frozen Flames | The target castle does not repair itself |
| Erosion | 200, 20 | 5 each of Ruby, Emerald, Sapphire and Diamond, 10 Frozen Flames | The target castle takes half as much again from each attack (rounded down) |
| Shock Resonance | 175, 20 | 10 Ruby, 5 each of Emerald, Sapphire and Diamond, 10 Frozen Flames | Whatever the target castle takes from an attack, every other living castle takes too |
| Ether Leak | 300, 30 | 50 Sapphire, 10 each of Ruby, Emerald and Diamond, 20 Frozen Flames | Every spell the target castle's player orders costs half of the Leak's extra ether more |

- Shields add up, and they act after Erosion: 7 damage on an eroded castle with Shield of Ice becomes 10, then 5.
- Repair boosts multiply the daily repair one after another and round up, so a castle that repairs at all gains at least one more. Decay stops the repair whatever else acts on the castle.
- Shock Resonance strikes every other castle, your own included; the echo is not itself an attack.
- Ether Leak is worth only its extra ether: cast with no extra ether it adds nothing.

In the original all of these were cast and paid for every day, but nothing in the game read them. The remake gives each what its text says.

## Dispels, Visions and Ether Calm

!objects el1/GlobalSpell/DSLC = Disenchant | el1/GlobalSpell/DSGB = Disjunction | el1/GlobalSpell/SPBS = Spell Blast | el1/GlobalSpell/ETWB = Visions | el1/GlobalSpell/ETSL = Ether Calm

| Spell | Ether, upkeep | Resources | Effect |
|---|---|---|---|
| Disenchant | 5 | none | Ends every rival spell acting on your castle whose protection is not higher than the Disenchant's |
| Disjunction | 25 | none | Ends the costliest active spell (by its ether cost in the table) of any player you are not allied with, if its protection is not higher than the Disjunction's |
| Spell Blast | 100 | 20 Sapphire, 10 Frozen Flames | May dispel what the target castle's player is making; it gets its resources back |
| Visions | 100, 10 | 10 each of Ruby, Emerald, Sapphire and Diamond, 1 Frozen Flames | The tooltip of each rival castle on the Global Spells screen names the spell its player is making and the ether invested |
| Ether Calm | 300, 30 | 25 each of Ruby, Emerald, Sapphire and Diamond, 12 Frozen Flames | No ethereal battles while it lasts |

- Protection is one point per 10 extra ether. Disenchant costs 5 and Disjunction 25, so the extra ether you add is their strength. Neither ends a Warrior of the Realm.
- Spell Blast's chance is its ether against the ether already in the target's production: a Blast of 100 ether against 150 invested succeeds two times in five. Extra ether raises the chance. Use Visions to see whether there is anything to blast.
- Ether Calm calls off every Warrior of the Realm, whoever's and whatever its target, so scripted ethereal attacks and the Ancient Tomb wait as well. Heroes next to a castle still attack it.

In the original, Disenchant, Disjunction, Spell Blast and Visions were used up without effect and Ether Calm was paid for but never read. The texts name no numbers, so the remake chose the rules above.

## Rituals

!objects el1/GlobalSpell/BLRT = Blood Ritual | el1/GlobalSpell/SNRT = Snake Ritual | el1/GlobalSpell/STRT = Star Ritual | el1/GlobalSpell/SMRT = Smoke Ritual | el1/GlobalSpell/FIRT = Fire and Ice Ritual

| Spell | Ether, upkeep | Resources | Gives every day |
|---|---|---|---|
| Blood Ritual | 200, 20 | 10 Ruby, 3 Frozen Flames | 5 Bloody Ruby |
| Snake Ritual | 200, 20 | 10 Emerald, 3 Frozen Flames | 5 Poison Emerald |
| Star Ritual | 200, 20 | 10 Sapphire, 3 Frozen Flames | 5 Star Sapphire |
| Smoke Ritual | 200, 20 | 10 Diamond, 3 Frozen Flames | 5 Smoke Diamond |
| Fire and Ice Ritual | 200, 25 | 10 each of Ruby, Emerald, Sapphire and Diamond, 5 Frozen Flames | 1 Frozen Flames |

A ritual pays its first resources when it is cast, then every day while its upkeep is paid.

## Battle spells

These stay on the caster and act at the start of every battle one of the caster's heroes fights, against another player's hero or against neutral heroes and creatures.

!objects el1/GlobalSpell/LGWR = Lightning Wrath | el1/GlobalSpell/RLWP = Channel Warp | el1/GlobalSpell/FRGF = Gifts of the Forest | el1/GlobalSpell/HSTL = Hypnotism

| Spell | Ether, upkeep | Resources | At the start of each battle |
|---|---|---|---|
| Lightning Wrath | 175, 25 | 40 Ruby, 5 Sapphire, 5 Frozen Flames | Lightning deals 3 damage to the enemy hero |
| Channel Warp | 225, 25 | 10 Sapphire, 4 Diamond, 7 Frozen Flames | The enemy hero starts with one ether channel fewer |
| Gifts of the Forest | 250, 25 | 40 Emerald, 15 Diamond, 6 Frozen Flames | A [Tree Snake](card-trsn) joins your hero |
| Hypnotism | 200, 25 | 35 Sapphire, 5 Emerald, 7 Frozen Flames | [Hostile Ambience](card-hoam) is already in play on your hero's side |

## Hero enchantments

Cast on one of your heroes; they last while their upkeep is paid and end when the hero dies.

!objects el1/GlobalSpell/MAST = Luck | el1/GlobalSpell/SPPR = Suppression | el1/GlobalSpell/CNTR = Concentration | el1/GlobalSpell/REGN = Regeneration | el1/GlobalSpell/GRSH = Castle Bane | el1/GlobalSpell/GRIF = Wrath of the Dead | el1/GlobalSpell/BFDK = Biohazard | el1/GlobalSpell/QSTR = Rush Reward | el1/GlobalSpell/VIGR = Blessing of the Forest | el1/GlobalSpell/NTLK = Enchanted Herbs | el1/GlobalSpell/RTRB = Retribution | el1/GlobalSpell/RNBR = Retaliation

| Spell | Ether, upkeep | Resources | Effect |
|---|---|---|---|
| Luck | 40, 4 | 3 Ruby | In battle the hero has the first rank of [Luck](skill-mstr) |
| Suppression | 40, 4 | 3 Diamond | In battle the hero has the first rank of [Suppression](skill-supr) |
| Concentration | 40, 4 | 3 Sapphire | In battle the hero has the third rank of [Concentration](skill-conc) |
| Regeneration | 40, 4 | 3 Emerald | In battle the hero has the third rank of [Regeneration](skill-regn) |
| Castle Bane | 200, 20 | 25 Ruby, 7 Frozen Flames | The hero deals one and a half times its level (rounded down) to castles |
| Wrath of the Dead | 150, 15 | 15 Ruby, 5 Diamond, 3 Frozen Flames | After a won ethereal attack, 1 more castle damage per creature in the loser's graveyard |
| Biohazard | 150, 15 | 10 Diamond, 10 Emerald, 4 Frozen Flames | After a won ethereal attack, 1 more castle damage per creature the loser has in play |
| Rush Reward | 150, 15 | 15 Ruby, 15 Sapphire, 10 Frozen Flames | After a won ethereal attack, 10 more castle damage less the round the battle was won in |
| Blessing of the Forest | 150, 15 | 12 Emerald, 12 Ruby, 5 Frozen Flames | After a won ethereal attack, 1 more castle damage per 10 health the hero has left |
| Enchanted Herbs | 100, 10 | 10 Emerald, 3 Frozen Flames | After a won ethereal attack, the hero takes 10 Mandrake Root and 10 Black Lotus for every point of damage the castle took, as far as the loser has them |
| Retribution | 200, 20 | 20 Diamond, 15 Ruby, 6 Frozen Flames | When the hero defends your castle and wins an ethereal battle, the attacker dies |
| Retaliation | 100, 10 | 25 Sapphire, 5 each of Ruby, Emerald and Diamond, 7 Frozen Flames | When the hero defends your castle and wins an ethereal battle, every spell in the attacker's book that is not a cantrip loses 5 runes |

- Luck, Suppression, Concentration and Regeneration do nothing for a hero who already has that skill, at any rank.
- Castle Bane works for attacks from beside a castle and for won ethereal attacks.
- When two computer players settle a battle without a duel, the rewards count it as won in round 5 with the winner's health whole and nothing in play or in the graveyard.

The rewards of Wrath of the Dead, Biohazard, Rush Reward, Blessing of the Forest, Enchanted Herbs, Retribution and Retaliation were paid for but never read in the original; the remake gives each what its text says.

## Ethereal attack and defence

!objects el1/GlobalSpell/DFRL = Defender of the Realm | el1/GlobalSpell/WRRL = Warrior of the Realm

| Spell | Ether, upkeep | Target | Effect |
|---|---|---|---|
| Defender of the Realm | 5, none | Your hero | The hero meets every ethereal attack on your castle while the spell lasts |
| Warrior of the Realm | 10 | Your hero, then an enemy castle or the open Ancient Tomb | The hero attacks that castle ethereally on the coming night |

A Warrior of the Realm takes no orders until its attack is over; the attack comes after the night's moves, and the spell ends at the end of that night. A new Defender or Warrior replaces your previous one.

- If the target castle has a defender, the two heroes fight an **ethereal battle** on the ethereal arena. Nobody dies in it and nobody gains experience. If the attacker wins, the castle takes the attacker's level (raised by Castle Bane, the [Ethereal Attack](skill-etat) skill and the rewards above) as one attack. If the defender wins, the attack fails, and the defender's [Ethereal Defense](skill-etdf) skill, Retribution and Retaliation strike back.
- If the castle has no defender, it simply takes the attacker's value as damage.
- A human player's castle is defended only by a Defender of the Realm. A computer player's castle without one is defended by its leading hero.

## Moving heroes and remote shops

!objects el1/GlobalSpell/RCLL = Recall | el1/GlobalSpell/RMTU = Remote Use

| Spell | Ether | Resources | Effect |
|---|---|---|---|
| Recall | 30 | none | The hero appears on a free tile beside your castle |
| Remote Use | 30 | 10 Sapphire, 2 Frozen Flames | The hero trades at a spell shop or rune portal from where it stands |

Recall and summons need a free land tile in front of the castle. If none is free, Recall does nothing and the spell is spent.

Remote Use lists every spell shop and rune portal you or an ally has explored, whoever owns it, as in the original. The hero does not move and the shop keeps its owner: Remote Use never captures a shop.

## New heroes

!objects el1/GlobalSpell/SCWR = Summon Chaos Recruit | el1/GlobalSpell/SCCH = Summon Chaos Warrior | el1/GlobalSpell/SCHR = Summon Chaos Veteran | el1/GlobalSpell/SKWR = Summon Kinetics Recruit | el1/GlobalSpell/SKCH = Summon Kinetics Warrior | el1/GlobalSpell/SKHR = Summon Kinetics Veteran | el1/GlobalSpell/SSWR = Summon Synthesis Recruit | el1/GlobalSpell/SSCH = Summon Synthesis Warrior | el1/GlobalSpell/SSHR = Summon Synthesis Veteran | el1/GlobalSpell/SVWR = Summon Vitality Recruit | el1/GlobalSpell/SVCH = Summon Vitality Warrior | el1/GlobalSpell/SVHR = Summon Vitality Veteran | el1/GlobalSpell/RSSR = Resurrection

| Spell | Ether | Resources | Effect |
|---|---|---|---|
| Summon Recruit | 10 | none | A new level 1 hero of your race |
| Summon Warrior | 50 | 50 Mandrake Root, 50 Black Lotus, 10 of your gem | A new level 3 hero |
| Summon Veteran | 100 | 25 of your gem, 5 Frozen Flames | A new level 5 hero |
| Resurrection | 100 | 250 Mandrake Root, 250 Black Lotus, 10 Frozen Flames | Your most recently fallen hero returns beside your castle |

Each race has its own three Summon spells (Summon Chaos Recruit, Summon Kinetics Warrior and so on). "Your gem" is Bloody Ruby for the Chaots, Star Sapphire for the Kinets, Smoke Diamond for the Synthets and Poison Emerald for the Vitals. The ether cost is multiplied by one more than the number of heroes you have summoned so far.

A summoned hero is one of the race's ordinary level 1 heroes chosen at random, with a random name and specialisation of the race, raised to the spell's level. It appears on a free tile in front of the castle; with no free tile there the spell is spent for nothing. Resurrection with no fallen hero, or with no free tile, does nothing either.

## Fortification spells

!objects el1/GlobalSpell/LFTC = Lesser Fortification (Chaos) | el1/GlobalSpell/GFTC = Greater Fortification (Chaos) | el1/GlobalSpell/BSNC = Bastion (Chaos) | el1/GlobalSpell/LFTK = Lesser Fortification (Kinetics) | el1/GlobalSpell/GFTK = Greater Fortification (Kinetics) | el1/GlobalSpell/BSNK = Bastion (Kinetics) | el1/GlobalSpell/LFTS = Lesser Fortification (Synthesis) | el1/GlobalSpell/GFTF = Greater Fortification (Synthesis) | el1/GlobalSpell/BSNS = Bastion (Synthesis) | el1/GlobalSpell/LFTV = Lesser Fortification (Vitality) | el1/GlobalSpell/GFTV = Greater Fortification (Vitality) | el1/GlobalSpell/BSNV = Bastion (Vitality)

| Spell | Ether, upkeep | Resources |
|---|---|---|
| Lesser Fortification (Chaos, Kinetics, Synthesis, Vitality) | 7, 1 | none |
| Greater Fortification | 15, 3 | 3 of the race's gem |
| Bastion | 50, 5 | 1 Frozen Flames |

The texts promise a temporary fort of level 1, 2 or 3. In the remake all of them act alike: the hero holds its tile as if it stood in a fort, guards the area around it like a fort garrison, takes no orders while the spell lasts and fights its battles on the fort arena. It gets none of a real fort's battle bonuses. Dispel the spell to set the hero free. See [Forts](forts).

## Computer players

Computer players cast global spells only with the **Smarter** or **Living world** World AI of the [Options](options). They make repairs, damage spells, rituals, summons, Luck, Suppression, Concentration, Regeneration, Castle Bane, battle spells, shields, repair boosts, Decay, Erosion, Terminal Discharge, Disenchant and Disjunction. They leave forts, ethereal attacks, Remote Use, Recall, Shock Resonance, Ether Calm, Visions, Ether Leak, Spell Blast and the ethereal-battle rewards to human players.

The remake changes of the original rules are also listed in [Differences from the originals](differences).
