# Changelog

Versions follow [Semantic Versioning 2.0.0](https://semver.org/spec/v2.0.0.html) from 0.3.0 on.

## 0.64.0

### Etherlords I

- The +1 on a researched spell no longer covers its rarity mark.

### Etherlords II

- **Four Thrones**, a second way to play Autochess, on desktop and Android. Four castles stand on one large forest island, one for each race, and you lead one of them. **Two, three or four people** can play one war online, and computers lead the other castles. You start with empty barracks and some gold, and the war begins once every person has pressed Ready. Buy creatures into a reserve, drag them into your three barracks and move them between barracks as you like. Three of a kind make the next form, as in a tournament. A wave leaves each of them every 45 seconds and fights its way down the road. Heroes can be hired, ride out on their mounts, leap down to fight with spells and grow with every battle. Click a building to raise it, or the castle to research better weapons, armour, heroes and more, which takes time. Conquer mines, watchtowers and portals along the roads. Choose two of six gifts at the start, call storms and be the last one standing, in about 25 minutes. Fights in view are loud, and others get quieter with distance. A war against three computers is saved when you leave.
- **Autochess online:** when the host left, a guest's game could go wrong or crash. Fixed.
- Autochess: a creature you cannot afford is no longer see-through in the shop.
- Autochess opens in less than half the time.
- **Autochess: walls.** Stone Walls, Magma Walls, Air Walls, Illusion Walls and Blade Walls join the roster. A wall has a lot of health, never moves and only strikes back at an enemy next to it who has hit it.
- **Autochess: finguses.** The Spitting, Giant and Gargantuan Fingus are one more line. They walk and spit from afar, which gives the Vitals a cheap shooter.
- **Autochess: big creatures** such as the mantis go round others instead of pushing against them, and smaller ones step aside. Fights also take far less computing, so large ones no longer stutter.
- **Ether Expedition: inscriptions.** A spell can now hold one Cast and one Death inscription, where it could hold two of each. A few copies of one creature could defeat the last guardians in four or five rounds. Journeys already under way keep the old rules.
- **Ether Expedition: Diamanda** is a little stronger. Journeys already under way keep the old duel.
- **Ether Expedition: other players' heroes** are called by their player's name on the map and when you point at their portrait in the duel. Before, the name showed only after you had lost to them.
- **Ether Expedition: an enemy who takes pity.** If the same returning enemy beats you three times, they meet you at the start of the next journey instead, with advice, one of their cards and 10 maximum life. You do not face them on that road.
- **Ether Expedition: spell potency** now raises spells with Recycling too: Fireball, Rain of Stones, Burnout, Lesser Healing and Repair Station do more on every use. Journeys already under way keep the old rules.
- **Ether Expedition: small decks.** The Heavy Clasp and the Restless Hourglass no longer let you cast each card more often. Their other bonuses stay.
- **Ether Expedition: daily roads** differ much more. On two days of three everyone plays a deck made for that day, one of 24 new ones, such as Kobold Camp, Hoppers or Pale Visitors. Every day now has three rules instead of two, drawn from 22. New ones make all creatures fly, give you a champion from the start or let opponents always act first.
- **Ether Expedition: what an item works on.** Point at a relic, yours or offered, and the cards in your deck that it affects light up. Terms with a meaning of their own are underlined in item texts. Hold Alt over one to read what it means.
- The Smarter AI summons creatures of the Pale instead of keeping them in hand. Scourge, Reaper and Slayer devour from the plane first and no longer give up an ether channel at once.

### Both games

- The wiki shows the game's ability icons on creature pages, in the list of creatures and in the article on abilities, online and in the game.

## 0.63.0

### Etherlords I

- Host a random map for two to four players in strategic multiplayer. Players confirm the map and castle choices before starting and can resume a saved match. [#512](https://github.com/TheWWWorm/Demiurges/issues/512)
- Taking a seat during a lobby refresh no longer crashes the game. [#513](https://github.com/TheWWWorm/Demiurges/issues/513)
- Map previews show roads and occupied terrain. Roads reach castle gates and harbors, and guards are easier to see near the sites they protect. Changing settings discards old previews sooner.

### Both games

- Fixed a battle stall in the Chapter 3 encounter with three Vital Bee Hives. Queued spells now wait for traps and summons to finish. [#509](https://github.com/TheWWWorm/Demiurges/issues/509), [#510](https://github.com/TheWWWorm/Demiurges/issues/510)
- Online duels recover missed moves after a disconnect and confirm the final result. Returning LAN guests can retrieve the result while the room stays open. [#511](https://github.com/TheWWWorm/Demiurges/issues/511)

### Etherlords II

- The minimap arrow follows the map view, and visible monsters appear on the minimap again. [#514](https://github.com/TheWWWorm/Demiurges/issues/514), [#521](https://github.com/TheWWWorm/Demiurges/issues/521)
- The Cyclops settles back to sleep after throwing a rock. [#515](https://github.com/TheWWWorm/Demiurges/issues/515)
- Damage and healing numbers start at the health marker. Hovering over a phase button leaves it raised until clicked. [#516](https://github.com/TheWWWorm/Demiurges/issues/516), [#517](https://github.com/TheWWWorm/Demiurges/issues/517)
- Glows follow the creature during movement and summoning. [#518](https://github.com/TheWWWorm/Demiurges/issues/518)
- Bridge spans stay above riverbanks, and fallen monsters remain on their encounter tiles. [#519](https://github.com/TheWWWorm/Demiurges/issues/519), [#520](https://github.com/TheWWWorm/Demiurges/issues/520)

## 0.62.0

### Both games

- **Online duels survive a dropped connection.** If a duel by room code or a rated duel loses its connection, both players now stay on the battlefield while the game reconnects for up to about two minutes, then the duel goes on from the same place. The game also notices a dead connection sooner and keeps quiet ones open. Both players need this version.

### Etherlords II

- **Ether Expedition: music and sound.** The road has background music, and its duels open with the same sounds as other duels.
- **Ether Expedition: scores.** Every journey now earns points for rooms, duels, quick wins, elites and guardians, and harder levels are worth more. The results screen shows how they add up.
- **Ether Expedition: Records.** A new page holds today's online scoreboard for the daily road, the best journeys of all players, and a table of your own daily roads with the date, how far you came and your points.
- **Ether Expedition: more rivals.** Heroes of other players, and your own earlier ones, hold the gates more often.
- **Ether Expedition: a harder Diamanda.** The keeper of the Portal hardly attacked, and strong decks beat her almost unhurt. She is now the hardest duel of the Expedition, with a deck of her own: aviaks, creatures of the Pale, a champion that attacks at once and the four great dragons. She grows stronger with every trial. Journeys already under way keep the old duel.
- Starting a new Expedition after one has ended no longer asks whether to replace it.
- The Round Table draft shows the level of every skill, I to III, and so does the deck screen between rounds.

## 0.61.0

### Both games

- The game prepares shaders during startup to reduce pauses when opening a map or seeing a new spell or creature. The first launch after a game or graphics driver update can take longer. The game no longer loads a hidden battlefield behind the menu.
- **Steadier shadows without path tracing.** As the sun moved over the day, the edges of shadows trembled, most of all far from the middle of an adventure map. They now stay in place. On a separate graphics card they are also finer and less grainy.
- A battle no longer pauses when a spell brings a creature that neither spellbook holds, such as the Pale Redeemer, or when a stolen or copied spell is cast for the first time.

### Etherlords II

- In Expeditions you can find another player's fallen hero, fight the enemy who killed them and take one card from their deck. Your own unfinished revenge takes priority. Daily challenges stay separate.
- Expeditions now use “cards” and “deck” and spell out the 6 mana threshold.
- Inspecting a hero skill or spell on the Daily Road screen keeps the daily start button and launches today's challenge.

## 0.60.0

### Both games

- Diamanda appears by default on both desktop main menus. To use the classic menus, turn off **3D main menu** in Settings under Interface. Scroll to zoom, drag to move, right-drag to rotate and middle-click to reset. If she takes a moment to load, she fades into the scene.

## 0.59.0

### Both games

- The winner's life number stays above the hero through the victory celebration, as in the originals ([#508](https://github.com/TheWWWorm/Demiurges/issues/508)).

### Etherlords II

- **Ether Expedition: spell potency now raises Hunger, gases and toxins.** Every kind of Hunger deals that much more damage to each creature it hurts, gases take that much more power, toughness or life, and toxins hurt that much more each turn. This applies to new journeys; those already under way keep their rules.
- **Ether Expedition: a spell's text shows its real strength.** Numbers raised by spell potency stand between asterisks, such as "Deals \*3\* damage", in duels and on the road. Spells already cast show the strength they were cast with. A Hunger, whose text has no number, ends with what is added, such as \*+2\*.
- **Ether Expedition: the computer opponent plans correctly for creatures that act at once.** With the War Drum, it could misjudge whether a creature was ready after the other hero had raised it from a graveyard or taken control of it.

## 0.58.0

### Both games

- **Esc goes back one step, not all the way to the main menu.** On the road of an Ether Expedition it opens the Expedition's start page, where the journey waits to be resumed. It closes the list of battle puzzles, where it did nothing before. In the wiki it returns through the pages you opened before it closes it; F6 still closes it at once.

### Etherlords II

- **Ether Expedition: seven difficulty levels instead of two.** From Traveller to Trial VI, each level keeps the rules of the one before and adds a new one: opponents at full life, dearer merchants with shorter rests, hardier opponents, more experienced ones, stronger guardians and, at the top, the last guardians at their full strength. On Traveller the first two acts are gentler: their opponents have 20% less life. All are open from the start. A win turns that level's medal gold for its hero, and the next one is suggested.
- **The third act fights back.** Its opponents now carry inscriptions of their own, and its elites bring a champion. The scout shows both before you fight.
- **Rivals at the last gate.** White Lord no longer waits at the end of every road. A campaign hero of another race may have reached the Temple of Time before you: Konnar with his orcs, Mirabell with her aviaks, Alpha-100F "Steel" with his machines or Eileen with her treants, each with their own spellbook, inscriptions and champion. You can scout them from the first act and prepare for that fight.
- **A road beyond the last guardian.** Three Portal Shards lie on the way: one at a camp, one in a treasure room and one with an elite who is stronger for it. Each costs you something else. Bring all three past the last guardian and a Portal opens to a short fourth act and its keeper, Diamanda. The victory is yours before you enter, so the step beyond risks nothing you have won.
- **The enemy who beat you comes back.** Lose or concede a duel, and that opponent waits in your next journey, marked in red on the road. Beat them and you find the body of your last hero: take any one page of the lost spellbook, with its inscriptions.
- **Heroes who won before you.** Beat an act's guardian, and your hero may hold that gate on a later journey, exactly as they were at that moment: book, inscriptions, champion, relics, powers and full life. Other players' heroes come too, under their players' names, and yours go out to them. The game first repeats such a hero's whole journey from its choices, so a card or relic that was never on offer cannot come along.
- **A name for the road.** The Expedition asks for a nickname the first time you enter it, the same one the rated games use. Without a connection you can play at once, and the name is registered later.
- **The daily road.** Every day (UTC) all players get the same hero, spellbook, route, level and two special rules, one that changes the game and one that makes it harder. It opens no books and earns no medals.
- **Past journeys.** The start screen keeps your last 50: how far you came, who stopped you, the book and relics you had, and the seed to walk that road again.
- **You start every duel at full life.** Wounds no longer follow you along the road, so there is nothing to gain from holding a won duel open while a Pale Healer closes them, and a healing spell is worth what it is worth in any duel. Camps, merchants, events and relics raise your **maximum** life instead, and bargains that used to cost blood now lower it for the rest of the journey. Opponents of the second and third acts have more life to match.
- **Inscriptions.** Spells can now carry an extra effect. **Cast** happens when you play the card, **Death** when the creature dies: draw a card, gain ether, summon a small creature, strike the enemy hero or every enemy creature, and more. They come with battle rewards, from merchants, at camps and from the new Page Engraver, and differ in every run. The card's own text tells what they do, and so does the creature's tooltip; a creature with a Death effect bears a small gravestone under its numbers. In battle a sign appears at the creature, a bolt flies at the hero it strikes, and a spell it casts plays its own effect.
- **Pages from every race.** Battles, merchants and the new Motley Cart now sometimes offer spells of the other three heroes, and elites and guardians always do. Any number of them fits in your book.
- **Folios and themes.** After the study path you may take a folio: three pages of one kind, such as gases, fire, sacrifice or healing, in place of three starting ones. Rewards and merchants then bring more of what your book is made of. At a camp or a merchant you can choose a page and look for similar ones, for free, so with some luck a whole book of gases is within reach.
- **A champion.** The new Beast Handler, or a camp, can make one creature of your book your champion. It grows after elites and guardians and can learn abilities such as Flying or First Strike. The dearer the creature, the further it can grow.
- **Seventeen new relics to build a book around**, each with its own picture. Some raise the potency of your spells, so they deal, heal and strengthen more. Others favour one race, a crowd of cheap creatures, a few great ones, repeated inscriptions, or a book of only a few pages that keeps coming back. The rarest come from guardians, elites and treasure rooms, and together they can make a book stronger than anything in ordinary play.
- **The Kinets start stronger.** Three Aviak Marksmen and a Wall of Air replace the four copies of Timidity in their starting book, Hunger replaces Curse, and their hero knows basic Concentration.
- **The Vitals start with basic Concentration too**, so every hero now draws an extra card now and then.
- **Two more starting books for every hero.** Defeat the first act's guardian to open one, and the second act's to open the other. Each leads to another way to play, from a flock of aviaks or a book of ten pages to machines, treants, sacrifices and fire. They are not stronger than the first book, and you can read them on the start screen before they open.
- **The opponent you scout is the one you fight.** In the Expedition, heroes from the campaign were shown as an ordinary hero of their race and then looked different in the duel: Konnar, for one, appeared as a common Chaot. Each is now shown as themselves before the fight and on the results screen, White Lord and Diamanda included.
- An expedition already under way keeps its rules and its difficulty.

## 0.57.0

### Both games

- **Creatures talk back.** With the Smarter computer opponent, you can now speak to the creatures you fight on the map, and they answer. Every creature of both games and of the Allods campaign has its own lines: a hello, one for when it is winning, one for when it is hurt and a last word. In English, Russian and French.

### Etherlords II

- **Ether Expedition: every item made for it has its own picture.** The six travel artifacts, the twelve relics and the four guardians' legacies used to borrow the icons of spells and of the game's own artifacts, and the two compasses looked the same. Each now shows the thing it is named after, on a dark teal ground that tells it from the original artifacts. The pictures appear in offers, in the hero's gear, for unfinished projects, in the duel's artifact list and in its battle history. The relic Silver Scale is now called Silver Scales.

## 0.56.0

### Both games

- **No more crawling grain under spells with DLSS Ray Reconstruction.** With path tracing on, the ground lit by a spell or a summoning filled with flickering specks, most of all on snow at night and while the spell faded. It now stays clean, and bright flames keep their brightness as before.
- The smarter computer opponent is smarter.
- **One judge of the battle.** The battle adviser's advice, the chance to win it shows and the opponent's remarks now all come from the smarter computer opponent. The chance to win names the winner more often and means what it says: between players of like skill, about seven in ten battles given 70% are won.
- An online autochess table needs the same version on every machine.

## 0.55.0

### Both games

- **Heroes speak in duels.** The Smarter computer opponent answers from its portrait: now and then a greeting, a word for a turn of yours that swings the duel, an admission when its own goes wrong, and, when it is far ahead and has just turned the duel, some dry politeness. It only reacts to what both players can see and never hints at its hand.
- **Emotes against other players.** In network duels and battles between players on a shared strategic map, hold the mouse button on your own portrait or press T, and choose Greetings, Well played, Thanks, Wow!, Oops or Threaten. Hold it on your opponent's portrait to mute them. Both players need this version.
- The new option **Emotes** (Options, Interface; on at first) turns both off. In English, Russian and French.
- In network duels, the Chat button now stands beside the hero panel, over the hand.
- Network duels and strategic games work with 0.52.0 to 0.54.0; emotes need 0.55.0 on both sides. An online autochess table needs the same version on every machine.
- **The smarter computer opponent is smarter.** It plans its turns better in both games.
- The smarter computer opponent now fully understands creatures held down by more than one enchantment.

### Etherlords II

- **The smarter computer opponent thinks properly about enchanted Pale creatures.** A Red, Green, Blue or Black enchantment does nothing while its creature is in the Colourless Plane. The computer couldn't reckon with that, and fell back on a much shorter and slower search whenever such an enchantment lay on a Pale creature, which in some duels was half of its decisions. It now reads these positions in full, and decides them more than twice as fast. Delusion and Alpha Strike are now read in full too.
- **It foresees what a battleground does in the middle of a turn.** It knows what will answer a spell, a summoned creature or a death on Links of Pain, Altar of Storms, Shaking Grounds, Protector of Life and the other battlegrounds of that kind, and how several effects work together.
- **It foresees more of the campaign's bosses**, the Mini Hopper, Diamanda and the White Lord among them.
- It also no longer misjudges a creature that comes back from the Colourless Plane and is held down at once, spell jammers raised from a graveyard or returned to a hand, spell traps laid by an artifact, the extra price of artifacts that exile or annihilate, Water Link, what a mass dispel costs beside an artifact's lasting effect, or the health a badly weakened creature gives when it is traded away.
- It no longer loses sight of a battleground's effects when it is close to defeat.
- A creature that attacks for free can now do so even when a boss has pushed its hero's ether below zero, as in the original games.

## 0.54.0

### Both games

- **Rendering resolution.** A new slider in Options, Display draws the 3D maps and battles at 30–100% of the screen's resolution and enlarges them, for more frames per second on older computers. The interface stays at full sharpness. It works on Windows, Linux, macOS, Android and in the browser. NVIDIA DLSS and AMD FSR upscaling set their own resolution instead.

### Etherlords II

- **The smarter computer opponent now foresees what a battleground does as a turn begins.** It plans for the Active Volcano's earthquakes and storms, the Data Flow's extra card, the Lightning Generator, the Toxic Wastes, the Disturbance Generator, the Wolves dens, the Monument of Peace, the Ether Stir, the Resonating Caves, the Source of Oblivion and the rest, up to six turns of each hero ahead. The browser version does too. The original computer opponent plays as before.
- Network duels and strategic games work with 0.52.0, 0.52.1 and 0.53.0. An online autochess table needs the same version on every machine.

## 0.53.0

### Etherlords II

- **Ether Expedition has a new interface.** What you can take is on the left, its full rules and the button that takes it are on the right, and your book, relics and reserve always lie at the bottom. A click only picks; nothing is spent before you confirm.
  - Each act has its own road on a campaign map in the style of the first game's films, with the faces of the opponents you can reach. The road stays in view while you look up your journey.
  - Events, camps and merchants show the game's own map objects: the Spring of Strength, the Artifact Recharger, the Trader's Wagon, the Shrine of Knowledge and others. New icons replace the plain drawn signs.
  - Rewards, merchants and events show large cards with the creatures themselves. To replace, remove, copy or swap a spell, pick its page in the book below. You can also drag an offered spell onto a page.
  - Removing, copying or rehearsing a spell shows the whole book by ether cost, large enough to pick from.
  - An elite's challenges are compared by life, level and extra gold.
  - Your spellbook and an opponent's open as a cost curve.
  - Works with a mouse, touch or keyboard, and in windows from 4:3 to ultrawide. Saved expeditions continue as before.
- **Expedition events, relics and study paths now keep to the world of Etherlords.** Places and things that were never in the games are gone or renamed: for example, the Silent Reliquary is an Abandoned Laboratory with an Artifact Recharger, the Bounty Board is a Vital Border Outpost, and study paths are named after their creatures. Costs and rewards are the same.
- **Many more opponents in the Expedition.** New runs draw from about 120 opponents of the campaign instead of 21, and from 12 guardians instead of 5, chosen to match the difficulty of their act. The Pale now appear among them. Nobody stands twice in one run, and the battles of one floor are always against different factions. Expeditions already begun keep their opponents.
- **The smarter computer opponent no longer wastes its own ether and spells on a turn already decided.** When it saw a win, or thought the duel lost, it could keep moves that did nothing for it, such as giving up an ether channel for ether it never spent. The Pale books showed it most. It now leaves such moves out.
- The smarter computer opponent now sees what the **Rat Holes** and the **Tick Swarm** do to creatures. It took every rat still to come for a plain one that must rest first, although they arrive ready, strike first and rob the hand. It also expects the dead rat that comes back each turn.
- The smarter computer opponent no longer casts **Transformation** at good health to be left with a handful, and no longer lays **Ether Might** or its like on your creatures.
- Network duels and strategic games work with 0.52.0 and 0.52.1. An online autochess table needs the same version on every machine.

## 0.52.1

### Both games

- **Rated games against the computer.** The window of rated games has a new button, **Play the computer**. It starts the chosen mode (Duel, Blind, Random Blind or Round Table) by the same rules. It works without a connection, and your rating does not change.
- **You can always back out.** **Stop looking** now also works while the connection is down or being restored. A found duel that still waits for the other player has a **Leave the duel** button, and nothing counts if you use it. Once the duel has begun, leaving is a defeat, so the game asks twice. If the server does not answer, the window says so.
- The battle adviser counts the attack under way and who can stop it. Creatures in the Colourless Plane, at rest or just summoned block nobody, but the estimate read them as if they could: a hero about to die to an attack was still given a fair chance. Its verdicts on your moves count the opponent's coming attack too. The computer opponent plays as before.
- Works with 0.52.0 in network games.

## 0.52.0

### Etherlords I

- **Strategic games for up to eight people.** Until now a network map had room for two. Choose **Multiplayer › Strategy**, host any original map with two or more castles, and give the room code to your friends. In the room everyone picks a castle, talks and agrees before the host starts; the computer leads the castles nobody took. Diplomacy, trade, time limits and saving work between all players. If somebody leaves, the computer takes over that castle and the others play on. A saved match can be continued with fewer people.
- **Rated duels.** The **GameSpy** button of the duel menu now finds opponents of about your level and keeps a rating, with one nickname for both games. The ratings use Etherlords II's formulas, as the first game had none.
- All players of a network game need this version.

### Etherlords II

- **Round Table (Круглый стол), the draft of the original master server, is back.** Four or eight players each open a pack of 77 cards and skills, take one and pass the pack on until all are empty. Then everybody builds a deck of 16 from what they took and plays a knockout; each match goes to two wins. Choose **Mode › Round Table** when hosting in **Internet** and give the code to your friends. Computer players take the empty seats.
- **Rated games.** The **Master server** button of the multiplayer menu works again: pick a nickname, choose Duel, Blind, Random Blind or Round Table, and the server finds an opponent of about your level. Ratings, levels and stakes follow the original's formulas, with a separate rating for duels, blind duels and the Round Table, and a table of the best players. No e-mail or password is needed. Games by room code stay unrated.
- Blind and Random Blind: every race can now build a deck from the cards dealt. Before, one or two races were often short of cards.
- Fixed OK doing nothing between the rounds of a network duel when your hero had no reserve cards.
- Both players of a network duel need this version.

## 0.51.0

### Etherlords II

- **Two online modes of the original master server are back: Blind (Вслепую) and Random Blind (Втемную).** Nobody brings a hero. Each player is dealt 72 cards and has five minutes to build a deck of 16. In Blind both get the same cards; in Random Blind each gets their own. Both heroes are level 10 with the same five skills, and the first to win two rounds wins. Between rounds you can change the deck, the specialization and even the race. Choose **Mode** when hosting a multiplayer duel. They work with a room code, on a LAN and by address.
- Both players of a network duel need this version.

## 0.50.2

### Evil Islands (beta)

- The choice between a card with and without its runes takes about half the room in battle, so the field stays in view. On touch screens it is larger.
- **Edit runes** fills the whole hero screen and is laid out anew: the chosen card with its text without runes and with them, larger runes with the number free, and long texts that scroll.
- The cost on a card is a smaller number and covers less of the picture.
- Zak starts with two runes, one on a Fire Arrow and one on Fireworks, instead of eight. The rest are found, won and bought on the way. Campaigns already begun keep theirs.
- Lambda-100C in the prologue is a woman, as her voice is.

## 0.50.1

- Fixed the Expedition closing the game, for example on "Back to choices" at a camp. Where the text of a dialog only just fitted, its scroll bar came and went without end (#505 and #506 may be the same fault).
- Launcher: the renderer no longer goes back to Compatibility (OpenGL) by itself after the game was closed abruptly in the main menu. Where a start without the launcher does step back after a failed start, the launcher picks Vulkan again once its graphics check passes. A start from the launcher keeps the renderer chosen there; after a failed one the launcher offers Compatibility mode. If Compatibility is saved from an earlier version, the launcher picks Vulkan once where the check passes; Compatibility chosen after that stays.
- The hardware check of a start without the launcher runs once again instead of at every start, so it no longer switches effects back on that you turned off.

## 0.50.0

### Evil Islands (beta, optional, desktop)

- **New campaign for Etherlords II: The Unlocked Door.** Zak returns to Gipath and finds the armies of all four Etherlords there. A prologue, four missions and an epilogue on their own maps, voiced in English and Russian, with the floating island as the map before each mission. Runes are found in chests, won in battles and sold in every shop, and rivals use them too. It needs the files of Evil Islands. Lost in Astral is optional.
- **The Book of the Allods**: a fifth set of cards, heroes and ready-made decks for duels in both games. Seven kinds of runes go on almost any card, creatures and enchantments included. One card takes up to eight and a deck 24; in battle you choose between the plain card and the one with all its runes. Decks are edited in the ordinary deck editor.
- **Evil Islands (beta)** at the top left of the main menu switches it on or off and sets up its files: an installed folder, the GOG installer or the Lost in Astral disc. The files of an installed Cursed Lands are found by themselves.
- Seven battlefields made from places of Evil Islands, its music on the campaign's maps and in duels with the Allods, summoned creatures that arrive in a stroke of lightning, and win and lose screens made from its figures.

### Both games

- Fixed the browser version, which could not start a game since 0.42.0.
- French game versions are supported: their texts and fonts load, and the remake's own menus, messages and puzzles are in French (#483).
- Fixed battles that never went on after some casts, such as a Pale Enchanter's Mystic (#484 may be the same fault).
- Buttons added by the remake play the menus' button sounds.
- Sharper art: the menu buttons have smooth outlines, and their frames and those of the deck editor join without dark cuts.
- Stasis breaks with its dispel effect when the ether for it runs out (#486). Hand cards stay readable while you choose the X of a creature's ability (#487). Jumpers returning from the graveyard, and creatures killed by Rage as they arrive, play their animations (#488, #493).
- Descriptions of a number of spells now say whose turn they wait for and what they do in the Colourless Plane (#491, #498, #500).
- Network duels: when the opponent leaves, the other player is told at once instead of after two minutes.
- The first summon of a battle no longer costs a slow frame once its effects have been prepared.
- README: how to make an `.elpack` data pack (#492).

### Etherlords I

- Global spells that act at the start of a battle show their casting effects (#489). Breaking a paralysis and Irritation play their animation and sound again (#494, #499).
- Direction keys also use what stands in the way: resources, mines, buildings and guards (#502).
- A battle you start against another player's hero can be called off before it begins (#503).
- Fixed an error when restarting some battles (#495) and Synthet names that did not fit the hero screen (#496).
- The wiki shows icons for the global spells (#490).

### Etherlords II

- Cleansing and Greater Disenchant no longer charge ether for enchantments on creatures in the Colourless Plane, which they cannot remove (#497). Both players of a network duel need this version.
- Hot-seat duels over several rounds open the deck screen for each player between the rounds (#501).
- Fixed the artifact in puzzle 32, The Unpaid Toll, which could not dispel (#504).

## 0.49.2

- Fixed the game closing right after it started when no Etherlords game had been set up and no Steam copy was found. The screen for choosing the game folder or the GOG installer opens again.

## 0.49.1

- With Research enabled in Etherlords I, all four factions can edit their deck and start the White Lord battle again.
- Roads on authored Etherlords I maps now follow the original artwork and orientation, including at bends and junctions (#481). Random maps are unchanged.
- Fixed clipped numbers and icons above heroes and creatures when using higher-resolution combat symbol sheets in either game.
- Pteros, Reinforced Pteros, Flicker and similar effects now dim enchantments they cannot dispel. Piercing Gaze respects dispel protection, and the AI follows the same targeting rules.

## 0.49.0

- **Etherlords I random maps now use version 18.** Resource piles hold one resource each. Every homeland gets a second neutral ether source, and players get matching frontier mine selections. Rare and Unique portals and shops give heroes new destinations. New setup codes start with `EL1R18:`. Older codes and saves retain their original maps.
- With guards and woods enabled, creatures defend crossings and valuable sites. Every player can collect three starting piles and the first recruitment scroll without fighting. The generator checks the routes again after clearing blocked paths and balances how many starting sites each player can reach freely.
- Guards keep at least two cells clear of other creatures. Buildings and scrolls use their full footprints when looking for room. Larger trees and rocks replace clusters of small props where they block the same cells.
- Castles sit closer to the edge of the map and recruit toward the interior. Woodland gates lead to the starting economy, while more shops and scrolls lie along unpaved paths. Snow opens into patches of ice and dark earth. On land maps, some pools among volcanic rocks fill with lava.
- The default camera has a clearer view of resources, guards and shop entrances. Cliffs and trees give way to lower scenery where they hide a figure. Broken ice lines snowy coasts and floats near the shore without blocking ships.
- Heroes can gather supplies along the paths outside their castles. Guards watch the approaches to Rare and Unique shops and artifacts. The generator checks that a hero standing on a cleared guard post cannot block the starting economy.
- Fixed some harbors showing a built-in pier when Etherlords II shore objects were enabled. The dock now fits narrow channels and map edges, including when you load an existing random map from version 16 onward.
- Dark paths wind between snow-covered pines and cliffs near Kinet castles. Roads lead to more forts, and heroes have more even walks to matching frontier mines.
- Etherlords I, Research rules: the research trees now follow the layouts submitted by the community, with their layers and unlocks. Some spells can be opened by either of two earlier spells, unlocks shared by several spells sit centred beneath them, and chains within one layer stack in a column. Points already spent carry over from saves made before the change.
- Etherlords I: the numeric keypad steps the selected hero one cell in each of eight directions, following the camera's turn. The keys can be changed in Options (#482).
- Etherlords I: with the hero screen open, the portraits beside it still switch between heroes (#474). Pressing Enter to close an astronomical event's message no longer also ends the day (#478).
- Etherlords I: the building and global spell icons no longer show a hero's movement points (#480).
- Etherlords I: the chosen target of a global spell is marked with a light overlay as in the original, and its icon presses in while held (#476). After you look at a target's details, the target list returns to where you were (#477).
- Etherlords I: the portrait wheel at the bottom right clicks and presses in like the original, and the camera glides quickly to the chosen object instead of jumping (#475).
- Etherlords I: picking up an artifact or resource no longer leaves its sparkle on the map (#472), and authored roads show again on maps that lost them (#481).
- Burnout highlights only the creatures it can sacrifice (#471). Skipping a melee animation no longer leaves the life-drain effect flying after the blow (#479).
- Etherlords II: the Vital City battlefield no longer shows a white gap at the foot of its forest backdrop (#473).
- Launcher: on first launch, the renderer is chosen from the graphics check, preferring Vulkan where the check passes, and Play waits until the check is done.
- Compatibility renderer: with shadows on, battlefields no longer show hard bright patches where lamps, glowing weapons or spells light the ground. Sunlit and moonlit ground beside a light was drawn too bright, so building shadows showed as sharp-edged steps, most of all on Kinet City's snow at night.

## 0.48.0

- Etherlords I, Research rules: research is built anew. Each people has three banners of five layers, and every spell its shops sell has a place of its own, set by what it does and how rare it is. Points spent in a banner open its layers, and points spent in the other two count half, so a spell from another banner stays in reach.
- Research rules: you can research a second and a third copy of any spell for all your heroes, each at double the price of the last. Each researched copy in a book has its own free cast per battle.
- Research rules: each lord finds one spell for free at the start and one more when layers II, III and IV first open, from any of their banners.
- Research rules: a new Research screen shows the banners side by side. Choosing a spell shows what it does and what it needs; the button beside it, or a double click, researches it.
- Research rules: computer lords plan for the new banners, favour one that differs from game to game, and buy further copies of good spells. Games saved under the earlier rules keep their points and their researched spells.
- Etherlords I, Research rules: the Looting skill also multiplies the research points its hero wins in battle, by 1.5, 2.25 or 3 as it does creature loot. Computer heroes gain from it too.
- The sign of an astronomical event in the adventure map's resource bar is a painted celestial emblem in the style of the resource pictures, in place of a flat star. It no longer sits partly below the bar in narrow windows.
- Etherlords I, Research rules: on 4:3 screens and touch devices, the Research button above the map shows the research flask instead of a small building picture, and glows when a spell can be researched, as the resource bar's research cell does on wide screens.
- **Adopt a Creature:** any number of viewers can join; five at a time get a creature and show their names, and the rest take their turn as creatures come free or at the next battle.
- **Adopt a Creature:** with Twitch connected, a creature shows its viewer's name only while that viewer is in your chat. About once a minute the game reads the list of accounts connected to the chat; a viewer missing from it who has not chatted for five minutes loses the name, and their creature passes to a viewer who is watching. Options marks them away. Connecting Twitch now also asks to read that list, so reconnect after updating.
- **Adopt a Creature:** each viewer gets one creature per battle. If it dies, they wait for the next battle. The game counts the creatures each viewer loses during the session: `!deaths` in chat shows the number on the game screen, and Options lists it.

## 0.47.0

- **Adopt a Creature:** add up to five viewer names locally or connect Twitch from Options. Viewers can use `!join` and `!leave` to follow friendly creatures in duels and Autochess. Names rotate when creatures leave, and Twitch credentials stay in memory for the session.
- Kinet City has detailed storefronts, more homes beyond the walls, medieval stone benches and improved materials. Small props no longer disappear unnecessarily at some camera angles.
- The wiki identifies the unused tiger model and shows the eagle with its original texture. It describes the possible connections to the missing research-tree spells without treating them as confirmed cards.

## 0.46.1

- Kinet City has a round cobbled plaza, new stonework, two Kinet hero statues and falling snow. The roads now continue beyond the gates.
- Improved shaded buildings and night lighting. Look beyond the city walls for two Easter eggs.
- The four scripted city battles in Etherlords II mission 3-3 now use Kinet City.
- Fixed waves clipping through ship decks with Enhanced Water enabled.

## 0.46.0

- Adventure maps have lower waterlines and sloping banks. Enhanced Water adds depth shading, moving waves and shoreline foam. Ship arenas have rolling seas, and streams in the blue arenas catch the light.
- Duel in a new Kinet city square with a columned hall, Aviak statues and blue-roofed houses. The four scripted city battles in Etherlords II mission 3-3 now use this arena.
- At night, windows glow on the adventure map and in arenas. Look for fireflies, glowing runes and occasional spirits around graves and walls.
- In Etherlords I, trading spells between heroes no longer resets the price of extra copies. The shop counts transferable copies held by your other heroes, excluding their locked research grants.
- AI heroes evaluate their whole spellbook when choosing researched cards. Duel AI can use attack costs to spend mana when its creatures have zero attack.

## 0.45.0

- Research gives every eligible hero one copy of each unlocked spell. Shops sell individual copies. Each distinct researched spell gets one free cast per battle. When you draw that spell, its free copy comes before paid copies. Victory rewards now scale with enemy level, from 10 to 30 points for monsters and 18 to 50 for heroes.
- In Etherlords I, Ctrl+click a friendly hero or roster portrait within three tiles to exchange items and spells. Drag a spell onto another spell to swap, onto a cantrip to give it, or onto the other portrait to send it to reserve. Runes travel with the spell. Each hero keeps one copy of each researched spell.
- Fort and city windows light up nearby walls at night in outdoor duels.
- The White Lord’s health numbers stay hidden during his descent (#466). Water Link returns a creature to its old slot when it stays on the same side (#467).
- Castle spell lists support the mouse wheel. The castle opens on Summon Recruit when available. Selecting a card highlights it, presses it down and plays the card sound (#468, #469).
- Enfeeblement stacks in both games. Etherlords I shows each stack separately in the creature strip, and the tooltip uses translated ability names.

## 0.44.0

### Features

- The Research screen is easier to read: both panels sit in the game's frame under titled bars, the nodes fill the tree panel for every people, researched nodes and the links walked from them are green, nodes the lord can research and pay for now glow, and the side panel shows the node's spells, what it needs, its cost and the spells it unlocks.
- After a won battle the result box lists the research points the win paid, under the loot (Research rules).
- The map's research cell glows while a node can be researched and paid for.
- Research has its own picture in the map's resource bar.

### Fixes

- Computer lords research toward the spells they will use instead of always taking the cheapest node, so their heroes replace their starting spells (a Synthet's 1/1 Mech Worms, for one) with researched creatures as the game goes on.
- The Research screen's links no longer run behind other nodes, where one could look as if it led out of the selected node; only the selected node's own prerequisites are picked out.

## 0.43.0

### Features

- Etherlords I campaign missions can use the Research rules too: choose them on the mission screen or in Options (not in the tutorial). Each mission's research starts from nothing.

### Fixes

- Battles open at once, with no loading screen. A path-traced battle no longer keeps a loading screen up for several seconds while the duel and the computer's turns run behind it, and the first battle of a session no longer freezes while its shaders compile: that work now happens once, under the chapter's loading screen and behind the main menu.
- The Research screen shows its node names in the game's language (Russian names for Russian games) and with the original's spelling mistakes fixed.
- Every research node teaches spells its own people's heroes can take: nodes that held another people's spells (Vital spells among the Synthets', Synthet spells among the Vitals') or spells missing from the game now hold unused spells of their own people, Mountains wings is shown as Mountain Walls, Life Synthesis returns, and no node is empty.

### Graphics

- Path tracing uses the shared path tracer's latest version: textures and materials of figures that return to view are reused instead of read again, shadows refresh as figures arrive, leave or change rows, a large camera cut keeps the textures it will need again, and overlapping lights no longer leave stale flashes.

## 0.42.1

### Fixes

- With path tracing and NVIDIA DLSS Ray Reconstruction, bright spells and other glowing transparent effects no longer darken where they cross the ground, as a fire spell's flame did at night.

## 0.42.0

### Features

- The Smart duel AI plans attacks and blocks across turns: it keeps creatures it will need to defend next turn, guards against lethal attacks from the turn after, and plays spells and blocks in a better order.

### Graphics

- Path tracing uses the shared path tracer's latest version and does less work each frame on the adventure map: unchanged figures, trees and lamps are reused instead of read again, maps with more lamps than the light budget keep those nearest the camera, and camera cuts and scripted scenes no longer leave stale lights or objects behind.
- Duel figures cast softer shadows with soft shadows on, widening with distance from the figure, and a low sun no longer throws a thin limb's shadow across most of the board at full strength.

## 0.41.1

### Fixes

- DLSS Ray Reconstruction works with path tracing again: with NVIDIA DLSS upscaling, the traced light goes to it unsmoothed, with its guides, as before 0.41.0. The launcher offers it again where the GPU has it.
- Windows: with NVIDIA DLSS chosen, a first start with empty caches no longer turns DLSS off for that run and then crashes.

## 0.41.0

### Engine

- Demiurges now runs on Godot 4.8 on every platform; the Windows build carries the same NVIDIA DLSS and AMD FSR support as before.
- Path tracing uses the shared path tracer, which traces with ray queries on Godot 4.8: the same picture in less time. It traces less of the map around the view and further only towards the sun. While it traces, DLSS Ray Reconstruction stays off.
- With path tracing, lamp shadows of moving figures keep up with them instead of following about half a second behind.
- Windows: a first start with empty shader caches, including the launcher's graphics check, no longer stays running after it quits (0.40.3 did the same).

### Features

- The battle history names each enchantment a dispel removed, under the character it was removed from ([#456](https://github.com/TheWWWorm/Demiurges/issues/456)).

### Fixes

Etherlords II:

- A hero or ship that went through a dock while still coming out of the fog no longer stays invisible afterwards, as Dominicius did in the Trade Quarter ([#454](https://github.com/TheWWWorm/Demiurges/issues/454)).
- The ring and the cursor now take the object drawn under the pointer, as its tooltip does, and a click acts on that object ([#455](https://github.com/TheWWWorm/Demiurges/issues/455)).
- The ground under a cliff or other large object shows dimly as soon as any of it is in sight, as in both originals, so the interlude's portal no longer stands in a small lit patch; with path tracing the ether nodes glow on the ground and figures ([#457](https://github.com/TheWWWorm/Demiurges/issues/457)).
- A runic barrier's message names its key instead of the text's internal id ([#458](https://github.com/TheWWWorm/Demiurges/issues/458)).
- A line of dialogue that follows a map message, such as a barrier's, waits until the message is answered ([#459](https://github.com/TheWWWorm/Demiurges/issues/459)).
- Heroes see their surroundings again when a scripted scene ends its view of another place, instead of standing in unexplored dark ([#460](https://github.com/TheWWWorm/Demiurges/issues/460)).
- Minimap: heroes, castles and sites use the original's black-outlined markers in its colours, red for the player, and the original's purple arrow shows where the camera is and which way it looks ([#461](https://github.com/TheWWWorm/Demiurges/issues/461)).
- A lost battle's defeat picture fades in over the battle itself instead of after a fade to black ([#462](https://github.com/TheWWWorm/Demiurges/issues/462)).
- The specialisation list in the inventory shows each entry's tooltip ([#463](https://github.com/TheWWWorm/Demiurges/issues/463)).
- The icon of an effect that ends, such as on leaving an altar's reach, flips out instead of vanishing ([#464](https://github.com/TheWWWorm/Demiurges/issues/464)).

## 0.40.3

### Fixes

- Etherlords I: the end of a mission now dissolves from the map into the victory or defeat picture over half a second, as in the original, instead of cutting to it ([#450](https://github.com/TheWWWorm/Demiurges/issues/450)).
- Etherlords I map: ether sources, volcanoes and buildings such as springs and shrines keep their particle effects in explored fog, where they stay drawn, instead of losing them as soon as they leave sight. At night such a source looked lit but bare ([#451](https://github.com/TheWWWorm/Demiurges/issues/451)).
- Etherlords I: the component portal's buy and return buttons are enabled only when they can act, and drawn dimmed when they cannot, as in the original; "buy all runes for all spells" always stays enabled ([#452](https://github.com/TheWWWorm/Demiurges/issues/452)).
- Thirsty Creatures plays its own effect and sound in both games, as in the originals: at each turn start the paying hero shows the ether-loss effect, instead of the snake-venom damage in the first game and nothing in the second ([#453](https://github.com/TheWWWorm/Demiurges/issues/453)).

### Battle rules: Etherlords II's fixes in Etherlords I

Etherlords I battles now take Etherlords II's fix wherever the original first game behaved like a bug, and the computer opponent plays by the same rules. Differences in the cards themselves and in the general battle rules stay as in each original, and the "Etherlords II card balance" option still switches Etherlords I to Etherlords II's.

- Enfeeblement, Immobilize, Paralyzation and Glade cast on your own declared attacker withdraw it from the attack instead of letting it strike first ([#448](https://github.com/TheWWWorm/Demiurges/issues/448)).
- Creatures that cannot be affected, such as the Mechozaurs, are left alone by Hostile Ambience ([#449](https://github.com/TheWWWorm/Demiurges/issues/449)), Glade, Ice Storm, Energize All and the Evil Eye mastery.
- Greater Healing never lowers health that is above the starting health ([#426](https://github.com/TheWWWorm/Demiurges/issues/426)).
- Tap Life and the Vampire Bat heal by the damage actually dealt.
- Water Link heals by the linked creature's own power and toughness and brings back that creature, not the oldest card in the graveyard.
- Removing Quick Fix kills the creature it raised, even one that cannot be affected.
- The Mantis Patriarch cannot target a creature behind a magic screen.
- Hoppers wait in the graveyard while their army is full, and Fighters' necromancy is refused then, instead of losing the card.
- A creature with Haste that changes sides can act at once.
- A Wall of Illusion left at lethal health by its own ability dies at once.
- Ravaging Hunger chooses its victims before any die, so a creature Water Link brings back is not struck twice.

## 0.40.2

### Battle lighting

- A spell's light no longer throws the caster's own shadow across the whole arena: the casting glow around a hero (or the glow of a spell on a creature) leaves that figure unshadowed, as with path tracing, so the long hard wedges from a hero's wings and body are gone. The other figures still cast their shadows from it, and the lighting is unchanged.

### Etherlords II scripts

- A script's on-screen messages (ExMessageToScreen) now show, as in the original: in battle they appear at the top left below the notice icons, and on the map in the message list, white unless the script gives a colour. Mods use them to tell the player about an enemy's special rules.

## 0.40.1

### Battle lighting

- Glowing weapons keep their light but cast short, soft shadows, as with path tracing: the long hard wedges thrown across the ground by a hero's legs, body or wings are gone, and the shadows no longer jump as the glow flickers. Armour glints stay as they were, without white blots on the blade.

### Etherlords II map

- The map is brighter at night: the moon gives more light.
- Forts stay on the map in remembered fog, dimmed like other buildings, instead of vanishing. As in the first game, a fort out of sight tells nothing of who holds it: its flag is lowered, even over your own fort, and its tooltip names no defender ([#441](https://github.com/TheWWWorm/Demiurges/issues/441)).
- Weapon glow stays lit while a hero gestures or walks on the map ([#438](https://github.com/TheWWWorm/Demiurges/issues/438)).
- Rain rings on water are sparse instead of a regular grid ([#444](https://github.com/TheWWWorm/Demiurges/issues/444)).
- Teleporters in colourless (Pale Rust) zones keep their glowing disc instead of turning black ([#445](https://github.com/TheWWWorm/Demiurges/issues/445)).
- Tooltips appear over a figure's drawn body, not a large box of ground around it, so a figure in front no longer shows its neighbour ([#446](https://github.com/TheWWWorm/Demiurges/issues/446)).
- The event log shows each entry's icon ([#437](https://github.com/TheWWWorm/Demiurges/issues/437)).
- The "nothing useful found" message after searching a corpse stays inside its frame ([#447](https://github.com/TheWWWorm/Demiurges/issues/447)).
- The save/load list sorts by race, name, date or time when you click a column header, as in the original's update 1.03 ([#440](https://github.com/TheWWWorm/Demiurges/issues/440)).
- Using the Artifact Reconstructor plays the recharge stars ([#435](https://github.com/TheWWWorm/Demiurges/issues/435)).
- After a dialogue, the view no longer keeps turning with the pointer ([#434](https://github.com/TheWWWorm/Demiurges/issues/434)).
- Kinet campaign mission 2: killing either Chaot on the boat no longer stalls the mission.
- With path tracing, entering a battle from the map keeps the loading screen up until the picture is ready.

### Battles

- F9 asks before loading the quick save, so a stray key no longer throws a battle away ([#442](https://github.com/TheWWWorm/Demiurges/issues/442)).
- A fallen hero's death glow no longer replays over the body ([#439](https://github.com/TheWWWorm/Demiurges/issues/439)).
- The cursor of a creature's own ability lights only targets the ability accepts, e.g. the Aviak Marksman's shot only an attacking enemy ([#443](https://github.com/TheWWWorm/Demiurges/issues/443)).

## 0.40.0

### Battle lighting

- Outdoor battle nights are lit by the moon instead of two hovering fires. The moon stands high on the viewer's side of the field, so the hero facing the camera is lit from the front and walls and ship hulls no longer shadow the whole field ([#431](https://github.com/TheWWWorm/Demiurges/issues/431)).
- Dusk and dawn in battles are never darker than midnight: the light blends from sun to moon across both twilights, with no dark gap.
- The moon's colour comes back after a scene-light spell ends at night.
- Glowing weapons cast real shadows in battles, so the hero's body, wings and shield and the figures beside it keep their light off the ground behind them, instead of a bright pool round each hero. Their light has the same strength day and night. This is in the Forward+ and path tracing renderers; the Compatibility renderer has no lamp shadows.

### Interface

- Etherlords I map: every tooltip of the adventure map and its windows shows the same way, at once while the right button is held and not when the pointer rests. Moved with the button held, it follows onto the next button, cell or map object. All of them use the original's tooltip frame and its bold italic face, kept clear of the cursor ([#432](https://github.com/TheWWWorm/Demiurges/issues/432)).
- Etherlords I: the right button no longer buys a spell or rune, gives a purchase back or moves a spell between book and reserve in the laboratory, the component portal and the spellbook screen. Dragging, click-to-carry, a double click and the return buttons (and the U key) still do ([#432](https://github.com/TheWWWorm/Demiurges/issues/432)).
- Etherlords I: a spell with no runes left shows its "0" in red on the hero screen, the spellbook screen (book and reserve), the laboratory and the component portal, and in the Duel mode hero editor ([#433](https://github.com/TheWWWorm/Demiurges/issues/433)). In battle, in both games, a card in hand with no runes or charges left, which cannot be cast, also shows a red 0, and so does a spellbook slot with nothing left in the readout panel.

### Fixes

- Save pictures show the map again when the game draws on its own render thread, instead of a mess of pixels, black or an old view. This covers both games' saves, quick saves, autosaves and the mission-start picture ([#430](https://github.com/TheWWWorm/Demiurges/issues/430)).
- Carnivorous: the automatic camera keeps the struck opposing hero in view while its spikes play, in both games ([#424](https://github.com/TheWWWorm/Demiurges/issues/424)).
- Tooltips never cover the cursor, at any window size or interface scale. In Etherlords II the frame first moves just right of the pointer ([#428](https://github.com/TheWWWorm/Demiurges/issues/428)).

## 0.39.0

### Research rules

- Etherlords I: optional Research rules for single missions and random maps (off by default; a switch in Options, Gameplay, and a tickbox on the single mission and random map screens; never in the campaign or the tutorial). Each lord earns research points from the castle, spell shops and won battles and spends them on a spell tree in the new Research screen, opened from an extra cell in the resource bar. Every spell the lord knows is in each hero's reserve without end and without runes, and a researched spell has one free cast in every battle. Computer lords research too.

### Adventure map

- Etherlords I: shops, portals, mines and forts show yellow dashes for their upgrade level, like card rarity, in the building list, the map tooltip picture and the Remote Use list ([#416](https://github.com/TheWWWorm/Demiurges/issues/416)).
- Etherlords I: after you beat a hero, the victory box lists the artifacts taken from them, with their pictures ([#414](https://github.com/TheWWWorm/Demiurges/issues/414)).
- Etherlords I: picking a hero or shop in Remote Use moves the camera to it, as in the original ([#415](https://github.com/TheWWWorm/Demiurges/issues/415)).
- Etherlords I: holding the cursor over a global spell on a hero shows its picture, name and description, and the right button holds it ([#417](https://github.com/TheWWWorm/Demiurges/issues/417)).
- Etherlords I: right-clicking a spellbook card on the hero screen shows the full spell text, with the line about the cantrip under it ([#418](https://github.com/TheWWWorm/Demiurges/issues/418)).
- Etherlords I: right-clicking a skill in the laboratory, the component portal and the spellbook screen shows its icon, name, rank and description ([#421](https://github.com/TheWWWorm/Demiurges/issues/421)).

### Computer player

- Etherlords I: the Smarter computer player's heroes besiege castles from level 4. Below level 6 a siege counts half, so nearby sites, Teachers or enemy heroes still come first.

### Fixes

- Windows: the game no longer hangs in battle with an endless flood of errors. An engine fault let a freed material stay stuck in the render queue when the battle drew on its own thread; the Windows engine carries a fix ([#429](https://github.com/TheWWWorm/Demiurges/issues/429)).
- Etherlords I fort battles: the fort's hero stands in the gates and the attacker in front ([#413](https://github.com/TheWWWorm/Demiurges/issues/413)).
- Etherlords I hero screen: the bottom of the frame is closed, and the skill upgrade cells have the patterned background ([#419](https://github.com/TheWWWorm/Demiurges/issues/419), [#420](https://github.com/TheWWWorm/Demiurges/issues/420)).
- Etherlords I: Distortion Wall's Paralysis shows its own icon and text in the hero's enchantments. Etherlords II: a Paralysis copied by the Colourless Trickster or Weaver can be cast, and so can a copied Tree Snake venom ([#422](https://github.com/TheWWWorm/Demiurges/issues/422)).
- Etherlords I: Spiritual Web's heal plays on the hero ([#423](https://github.com/TheWWWorm/Demiurges/issues/423)).
- Power of Sacrifice: in Etherlords I the heal plays on the hero and the spikes on the enemy hero ([#424](https://github.com/TheWWWorm/Demiurges/issues/424)).
- Polymorph's heal plays on the hero, not the creature ([#425](https://github.com/TheWWWorm/Demiurges/issues/425)).
- A creature's effects can be read while its death animation plays ([#427](https://github.com/TheWWWorm/Demiurges/issues/427)).
- Card tooltips appear after a second of stillness, as in the originals; in Etherlords I they open below the pointer ([#428](https://github.com/TheWWWorm/Demiurges/issues/428)).

## 0.38.1

### Fixes

Etherlords I, last step: the lab and the White Lord battles play as in the original.

- The lab opens without a capture message first ([#406](https://github.com/TheWWWorm/Demiurges/issues/406)).
- Neither White Lord battle shows the sphere or the "Accept battle?" panel. The battle starts with the usual camera move and fade ([#407](https://github.com/TheWWWorm/Demiurges/issues/407)).
- White Lord II descends from his column as the battle opens ([#408](https://github.com/TheWWWorm/Demiurges/issues/408)).
- White Lord II's armour falls away piece by piece as his health drops ([#409](https://github.com/TheWWWorm/Demiurges/issues/409)).
- Restarting during the second battle goes back to the first one ([#410](https://github.com/TheWWWorm/Demiurges/issues/410)).
- The lab's free exchange no longer shows 1,000,000 runes on cards ([#411](https://github.com/TheWWWorm/Demiurges/issues/411)).
- The lab's cross is greyed out, and Escape doesn't close it ([#412](https://github.com/TheWWWorm/Demiurges/issues/412)).
- Losing either battle, or beating White Lord II, ends the chapter as soon as the battle ends.
- Between the two battles there's no experience box, level-up effect or skill pick.

## 0.38.0

### Adventure map

- Hold Alt on the adventure map and every object you can use glows gold.
- Etherlords I astronomical events are on by default. The wiki notes they were cut from the original and that Demiurges restores them.
- Etherlords I: holding the right button on a castle in the GlobalSpells castle column shows the original's castle info (name, picture, owner, energy and ether income) ([#404](https://github.com/TheWWWorm/Demiurges/issues/404)).

### Performance

- Windows: Forward+ draws on its own thread in the DLSS/FSR engine, about 70% faster on dense path-traced maps. Windows launcher 1.0.8 starts the game that way.
- Path tracing reads animated map figures every other frame and map glows' patterns at most 15 times a second (on a dense map, models 4.5 to 3.3 ms and lights 2.3 to 0.4 ms a frame).
- Long battles: a full graveyard no longer slows every refresh of the battle screen. With 1500 dead a refresh went from 74 ms to 4 ms; a streamed White Lord bee-loop battle had dropped to about ten frames a second.

### Computer player

- The Smarter computer player keeps attacking a hero of enormous health (80,000 or even two billion) instead of just ending its turn. The Original computer player keeps the originals' behaviour.
- The Smarter computer player no longer ends its defence early after its safety check swaps the first block for a safer one: it thinks the rest of the defence over again and covers the next attacker too.

### Fixes

- Trees no longer show ripples marching through the forest when the map camera is turned, and a swaying tree's path-traced light no longer flickers.
- Etherlords I: Blinding Illusion enfeebles its creature, its owner can break it, and its hold keeps its turn-start rune ([#401](https://github.com/TheWWWorm/Demiurges/issues/401)).
- Spells and abilities that may take a creature from either graveyard ask for the hero first, as in both originals ([#402](https://github.com/TheWWWorm/Demiurges/issues/402)).
- A Water Link return starts its summon effect as the old figure's death clip starts, and a killing spell plays at the creature it struck ([#403](https://github.com/TheWWWorm/Demiurges/issues/403)).
- Etherlords I: global spell scrolls in the hero's items show the picture tooltip with the original's spacing ([#405](https://github.com/TheWWWorm/Demiurges/issues/405)).

### Tools

- Export tools for the standalone Etherlords II Discord duel app: duel data, hero portraits, combat icons, battle arenas, animated creature and hero sprite sheets, spell icons, the combat panel's and deck editor's art, and reference duel recordings.

## 0.37.0

### Day and night

- Offer 3, 7, 10 or 15 minute day/night cycles; 10 minutes is the new default.
- Light the day/night cycle in the scene itself instead of tinting the whole screen: night lowers the sun and ambient light, the moon follows its own lower path with its own shadows, and with path tracing the sky and bounced light follow the clock. Battles have their own night calibration that keeps heroes readable.
- On the adventure map, flames, lamps, energy and crystals in the original art light their surroundings at night, and full-bright scenery follows the daylight. These lights fade in and out instead of popping as the camera pans.
- Duel backdrops tint only the sky at night; painted trees, terrain and buildings keep their colours.
- Outdoor duels fade their arena edges at night and can show hovering fire at the sides, each flame lighting the scene.
- Etherlords I map heroes keep their idle particle effects, as in Etherlords II.

### Path tracing performance and look

- Much faster path tracing on dense adventure maps: traced tree sway is refreshed a few trees per frame (every tree within about two seconds) instead of all trees at once, small scenes such as duel arenas still sway every frame, a map effect's merged lights are reused while its glow is unchanged, and morphing models blend their frames in native code on Windows and Linux. On an RTX 3090 the densest night map went from about 24 FPS to about 55 FPS.
- Steadier world-map shadows and less per-frame work while panning.
- Set up the path tracer's GPU side before a battle starts and keep the loading screen over a traced battle's first frames; stalls no longer move the sun, and lighting stays smooth until DLSS Ray Reconstruction runs.
- A hidden or minimized game window stops path-tracing work.

### Interface

- Name the week in astronomical event dates, as the map's date display does, repeat the week's event in the map date tooltip, and mark it with a star on the map bar.
- Show long global spell history card texts whole: the card widens first, then wraps without a line limit.
- Windows launcher 1.0.7 waits in the notification area while the game runs and comes back when the game closes.

### Fixes

- Stung bees die once they are home, as in both originals ([#396](https://github.com/TheWWWorm/Demiurges/issues/396)).
- Show the current cost on battlefield and graveyard cards ([#397](https://github.com/TheWWWorm/Demiurges/issues/397)).
- Etherlords I: hero marks join the history strip blow by blow ([#398](https://github.com/TheWWWorm/Demiurges/issues/398)).
- Castle battle spells act in battles against neutrals too ([#399](https://github.com/TheWWWorm/Demiurges/issues/399)).
- Show the lair creature's portrait in its encounter message ([#400](https://github.com/TheWWWorm/Demiurges/issues/400)).

## 0.36.1

- Start NVIDIA DLSS sooner: Streamline's startup (seconds of NVIDIA NGX setup before the window appears) now runs beside the rest of engine setup, and a launcher start loads only the DLSS features the settings use, so plain DLSS skips Ray Reconstruction and Frame Generation setup. Turning one of them on in the game offers a restart. Needs the rebuilt Windows engine template (patches 0012 and 0013).
- Windows launcher 1.0.6 passes the DLSS feature choice when starting the game, and its graphics check still loads every feature.
- The Windows launcher downloads include `Demiurges Launcher.exe.config`, so Windows offers the .NET Framework 4.8 download where it is missing instead of the launcher failing.

## 0.36.0

- Windows launcher 1.0.5: fix the graphics check on hybrid laptops where the game numbers GPUs differently from the launcher (for example AMD Radeon 780M + NVIDIA RTX 4090 Laptop): the launcher now verifies which adapter each probe actually used and remembers the game's index, instead of failing with "used a different adapter".
- Add a Graphics card choice to the launcher on systems with several GPUs: Automatic (discrete preferred) or any listed adapter, with a separately saved capability check per adapter.
- Run launcher graphics probes on an invisible desktop so no test windows pop up during automatic checks.
- Use one Windows launcher ZIP for fresh installations and automatic updates, with a recommended download link at the top of each release. The full Windows package remains available for offline installation.
- Add a standalone Windows launcher download with an Install Demiurges button, verified first-time game downloads, progress, retry, and automatic graphics setup after installation.
- Include signed game/launcher update packages in the release publishing command, verify all uploaded checksums before publication, and keep the latest-release feed usable for future updates.
- Add a Windows launcher with shared startup graphics settings, a Vulkan rendering and capability test, Compatibility recovery launch, signed game/launcher updates and previous-game rollback. Add reproducible Windows export, packaging and launcher checks.
- Use a responsive Electron launcher interface with the supplied Etherlords artwork, a silver Demiurges title, dark controls and an EN/RU switch that defaults to the system language and remembers changes.
- Check updates on startup and hourly, with a pulsing Updates indicator and a download/version button beside Play that shows installation progress and locks the controls. Gate graphics options by actual GPU/SDK support, prefer the discrete GPU on hybrid laptops, and start directly without repeating graphics tests.
- Read and save launcher graphics preferences without starting hidden game helpers. Run a small graphics probe automatically on new systems, show its status below Play, and reuse cached results across launches and unrelated game updates. Keep the launcher visible until the game window opens.
- Add a weekly-events checkbox to Etherlords I mission setup, including random missions, initialized from the global preference while keeping the mission's choice separate.
- Align mission AI selectors and event/neutral-battle checkboxes with matching original-game fonts and control sizes.
- Move the outdoor sun and moon through rising and setting arcs so character shadows change direction and length gradually. Synchronize terrain/water light and fade direct light at the horizon; preserve authored indoor lighting and restore it when the cycle is disabled.

## 0.35.0

- Restore Etherlords II spell-theft visuals and sound for Robber creatures and Lamia/Orc specializations ([#394](https://github.com/TheWWWorm/Demiurges/issues/394)).
- Silence queued combat phase banners and stop their active sound when returning to the main menu ([#395](https://github.com/TheWWWorm/Demiurges/issues/395)).
- Enable the day/night colour cycle by default on outdoor adventure maps and duel arenas in both games, with fixed day, sunset, night and dawn previews. Dungeons, enclosed halls and the Ether plane retain their authored lighting. The shared three-minute clock follows map encounters, continues while playing underground and pauses in menus.
- Repair Diamanda's reactive wards in Etherlords II: recognize creature spells, clear reaction flags correctly and honor the original probability ramp. Old saved battles retain pending reactions without restoring the erroneous zero flags.
- Correct the White Lord's Pale-fighter detection and extra-card loop: ordinary creatures no longer trigger his Pale counter, and a zero draw amount gives no bonus card. Keep both bosses' original decks, protection spells and difficulty modifiers.
- Expand the English and Russian wiki's recoverable-content findings: unused Etherlords I rods, Etherlords II resource loot and disabled skills, and the repaired boss-script behavior.

## 0.34.0

- Add an opt-in Etherlords I astronomical-events setting for solo adventures, restoring all 20 original descriptions. Weekly selection follows Heroes III's 25% ordinary-week / 50% later-month-start frequency, with a quiet opening week. Native map dialogues explain the event, and saves retain its choice and acknowledgement.
- Correct restored artifact timing to match the descriptions; implement spell-cost, artifact-cadence, channel, resurrection and dispel effects, with the separate combat trigger probabilities documented in English and Russian. Existing battles and default-off games retain their rules.
- Set random combat effects to a 15% trigger chance at the start of each eligible hero turn; weekly selection remains 25% / 50%.
- Show weekly astronomical conditions in the persistent map global history and actual triggered outcomes in the duel sidebar, including channel gains, creature deaths or survival, resurrection and successful or resisted dispels.

## 0.33.0

### Global spell history in Etherlords I

- Add a persistent sidebar using the duel history's card presentation. It appears after the first eligible spell, records the player's casts and effects that affect that player, and keeps unrelated enemy activity private.
- Show damage and repairs, Erosion's extra damage, shield absorption, successful and resisted dispels, and interrupted spell production. A failed Spell Blast does not reveal the opponent's unfinished spell.
- Record later results as well as casts: Countdown ticks, ethereal attacks and repelled attacks, Ether Calm, regeneration changes, ritual income, resource theft, Ether Leak surcharges, and hero summoning, recall, resurrection, rune loss and death.
- Keep observations through battles, turn changes and save/load. Consecutive empty turns share a range marker. Older saves start with an empty history, and damage or repairs awaiting night settlement are labelled accordingly.

### Menu, trees and battle presentation

- Add a gently rocking Gibberling icon near the main menu's top-right corner. It enlarges on hover, opens Gibberling Run when clicked, and keeps clear of the decorative border.
- Restore the native appearance of the bottom remake buttons when returning to the main menu after another screen releases its interface art.
- Add tree sway and leaf flutter adapted from the Evil Islands remake, including adventure-map batches, battle scenery and Gibberling Run. Fog and path-traced geometry follow the moving foliage.
- Fix Water Link resurrection presentation so the returning creature waits for the previous model's death animation before appearing ([#393](https://github.com/TheWWWorm/Demiurges/issues/393)).

### Wiki

- Document the unused Etherlords I research tree in English and Russian: 74 nodes, their costs and prerequisites, and 192 original spell icons linking to the encyclopedia. The website adds faction tabs and prerequisite highlighting; missing spells and inferred connections are marked explicitly, and the in-game reader includes linked tables.
- Add an English and Russian article on the 20 unused astronomical-event definitions, the executable's disabled automatic selector, surviving effect code, and the separate working seven-day cycle.

## 0.32.0

A comprehensive duel-rules correction across both Etherlords editions, with matching native AI simulation, saved-battle support and puzzle updates. Edition-specific differences are noted below; otherwise changes apply wherever the effect exists. Rules deliberately retained after review are listed separately from new fixes.

### Spells: casting, costs and targets

- **Force of Sacrifice, Cannibalism, Clone, and Blast:** keep the selected creature available to the resolving spell when paying ether kills it through effects such as Ether Thorns and Redirect. Resolution uses its updated state, including enchantments already removed by death; Blast safely handles an already dying target.
- **Casting during forced discards:** consume the accepted hand card before payment reactions can discard other cards and move their hand positions. A spell can no longer consume the wrong card after a Walking Horror/Bat reaction, and card-preservation masteries still apply to the accepted card.
- **Flame lick (`FLIC`), Gift, and Cleave (`OCLV`):** safely finish a cast whose target disappears during payment. Flame lick skips the missing enchantment and its unpaid removal surcharge without selecting another identical copy; Gift skips transfer; Cleave skips the return instead of putting the same creature card in both hand and graveyard. The accepted card, base cost and ward taxes remain spent, and normal post-cast reactions still run. These are approved recovery rules for crashes or duplication in the originals. Flame lick applies to both editions; Gift and Cleave to Etherlords II.
- **Lesser Unsummoning:** its maximum cost of three is checked against the creature card's printed cost. Discounts no longer make an expensive creature eligible, and casting taxes do not make an otherwise eligible creature too expensive.
- **Curse:** discard up to three randomly selected creature cards, resolving each discard reaction before choosing the next card, instead of always taking the first three eligible cards.
- **Hunger specialization:** a successful prevention of regeneration remains active after Hunger's immediate hit, until the appropriate opposing turn ends. Later lethal effects cannot regenerate the affected creature during that interval; control changes and saved battles preserve the expiry rule.
- **Wall of Inferno Flames:** apply its chosen temporary health increase before paying the extra ether, so payment-triggered damage sees the increased health.
- **Healing — Etherlords I:** resolve the healing before the chosen extra-ether payment and its reactions, preventing a hero from dying before receiving healing that should already have happened.
- **Ether Feeding:** resolve the sacrifice and channel gain before the ability payment. Healing caused by the sacrifice is therefore available before Ether Thorns reacts to that payment.
- **Disintegrate:** exile the creature before paying the surcharge based on its printed cost. The full cost is still checked before casting and the base cost is still paid first; the surcharge can no longer react against a creature that should already be gone.
- **Annihilation — Etherlords II:** record both armies' creature power before its additional payments and destruction begin. Payment reactions no longer alter the power used by the spell partway through resolution, while reactions to ether spent still see the full payment.
- **Burning Graves — Etherlords II:** finish the damage and clearing of one graveyard before processing the other. A creature that dies later and enters an already processed graveyard is no longer incorrectly erased.
- **Twister — Etherlords II:** when Lifeguard saves the target, use its surviving, still-enchanted power for Twister's effect instead of stripping its modifiers as though it had died.
- **Carnivorous Fingus:** self-targeted spores deal their normal damage, including any Pain Link reaction, before sacrificing the source.
- **Tap Life — Etherlords II:** heal only the health actually removed after Energy Barrier, other protection, and the target's remaining health are accounted for. A reduced or overkill hit no longer heals for the full requested amount.
- **Broken Reality:** no longer invokes the specialization that specifically protects against Ether Burn.
- **Mindwipe — Etherlords II:** resolve each discard reaction and its specialization trial in sequence. Its resulting damage remains one combined hit, preserving Redirect and other damage reactions.
- **Etherlords II balance in Etherlords I:** import the second game's defence-phase permissions as well as its card values. Martyrdom can now be cast during defence with that option enabled; classic Etherlords I keeps its own restriction.
- **Scripted casts — Etherlords II:** casts presented with effects receive the printed-cost ether grant through normal resource rules, so Stasis and ward taxes still matter. Plain scripted casts run post-cast specializations even when payment or presentation is disabled, and bypass hand-only targeting restrictions while retaining the spell's own target and ownership rules. Ordinary hand casts keep their restrictions.

### Enchantments, deaths and control

- **Sacrificial Cleansing — Etherlords I:** its dispel now honors Sentinel and Eternal Enchantment after the sacrifice. A successful return to hand happens before the enchantment is detached.
- **Quick Fix — Etherlords II:** removing the enchantment sends its creature directly to the graveyard, as in the final 1.03 rules. Lifeguard and damage-based escape no longer save it from that removal. Etherlords I keeps its separate guarded-damage behavior.
- **Water Link and Enhanced Water Link — Etherlords II:** healing uses the dying creature's base toughness and, when applicable, base power. Personal buffs and auras no longer inflate that healing. Etherlords I's deliberately retained visible-stat rule is listed below.
- **Walking Horror:** its departure wave now runs after leave-play reactions, including Water Link resurrection, so a newly returned Horror can take damage from the old copy's wave. The wave also runs when Unsummon or Greater Unsummoning returns the Horror, and can kill other creatures before they would be returned to hand.
- **Tick Queen and Bee Queen with Water Link:** allow their leave-play reactions and revival to restore the aura before the deferred lethal check on affected followers. Creatures that should survive the restored aura no longer die prematurely; effects that require immediate lethal checks retain them.
- **Creature death reactions — Etherlords II:** process creature and enchantment listeners in their registration order. Bat discards, Barbed Souls damage, and other death reactions can no longer be reordered simply because one came from a creature and another from an enchantment.
- **Cleansing and Greater Disenchant:** remove a snapshot of enchantments in creation order, then settle ordinary lethal stat loss after the batch. Explicit removal effects such as Quick Fix and Alpha Strike still resolve immediately.
- **Eternal Enchantment — Etherlords I:** eligible enchantments can return to their caster's hand when their creature dies. Both death and explicit dispel perform the return before detaching the enchantment; natural expiry and unsummoning do not gain a return trigger.
- **Mother Bee:** retain her active frenzy as an effect that can also grant Berserk to friendly Bees arriving later. It is no longer limited to the creatures present at the instant she died. The approved ownership and expiry rules remain as listed below.
- **Mechozaurus parasites:** place their turn-end health drains in the same creation-order sequence as enchantment ticks and expiries. Envenoming, Lifeguard and other effects now interact according to when they were created.
- **Change of Command and other control transfers:** append the transferred creature to its new army's order. Mass effects and combat now traverse that order consistently, including after saving and loading.
- **Cutter Man, Sawer Man and Razor Man — Etherlords II:** returning to their original controller no longer grants a special exemption from summoning sickness. Only the normal Haste/no-sickness rules exempt them.

### Combat, damage and regeneration

- **Hero death and Revival:** remember a fatal outcome separately from displayed health. Later healing cannot undo a failed death or reopen a finished duel; further damage to a fallen hero cannot trigger protection, reflection or another Revival attempt. Legitimate Revival before the fatal outcome is recorded still works, and saved/copy states preserve fatal draws.
- **Ethereal Resonance, Feedback, Reflection and Redirect:** apply hero barriers and Lifeguard first, then resolve redirection before rolling local defensive specializations. Resonance now mirrors only health actually lost after protection, capped by remaining health; a fully prevented hit or one sent away by Feedback, Reflection or Redirect produces no local echo. Etherlords I resolves each Resonance copy; Etherlords II doubles the actual loss once even with multiple copies. Secondary hits cannot start recursive reflection chains. The actual-damage rule, including Feedback combinations, is an approved rule choice.
- **Backlash and ether disturbance:** their direct hero damage bypasses ordinary protection, redirection and reflection reactions. Backlash against creatures still uses normal creature protection, but does not relay another hit through Pain Link.
- **Bat, Fighter and Treant life-drain specializations:** heal for health actually removed, without gaining extra healing from overkill. A successful Revival does not change the damage amount used for the drain.
- **Lifeguard — Etherlords II:** an absorbed creature strike no longer sets hit markers or applies burn, venom, disenchantment or combat-end destruction effects. Stone Skin still reduces the blow before Lifeguard is considered.
- **Velos Fatalism — Etherlords II:** the end-turn lethal effect on an unhurt Velos bypasses Energy Barrier and Plane immunity. It still honors immunity to effects, Lifeguard, regeneration and Pain Link where those rules apply.
- **Fatal Disease and regeneration specializations:** check whether regeneration is permitted before trying Rat or Fingus mastery. Forbidden recovery no longer consumes a random trial and changes later specialization results.
- **Hero Regeneration — Etherlords II:** perform automatic returns from the Colourless Plane, including Aspect Ward payments, before the hero's regeneration. Etherlords I keeps its existing turn-start order.
- **Kobold Elder and Shaman Spirit — Etherlords II:** their readying abilities leave creatures in the Colourless Plane resting. Shaman Spirit's Rouse still wakes eligible Warrior Spirits in the Ether.
- **Combat-end destruction:** resolve marked creatures in army order, first one army and then the other, instead of the order in which blows happened to mark them. Creatures already saved by combat regeneration remain exempt.
- **Attack recall:** a refused recall caused by guard dependencies leaves the attack order untouched. It no longer removes the attacker and reinserts it at a different position.

### Pale creatures and artifacts

- **Scroll of Blessing:** its Bless effect is a normal creature enchantment with its real caster and a removal price of zero. It can be dispelled, and its coloured bonuses become dormant in the Colourless Plane. Older saves migrate the temporary representation while retaining its identity and known caster.
- **Scroll of Blessing and Prolonged Blessing:** at the existing expiry opportunity, use the enchantment caster's specialization to preserve the same Bless instance, including while dormant in the Plane. The other hero's specialization cannot preserve it. This is the approved caster-based rule.
- **Returned artifact spells — Etherlords I:** artifact enchantments returned by Eternal Enchantment can now be cast from hand: Ether Defense, Dominance, Unity, Reflection, Insanity, Paralyzation, Command, Defense and Bless. Konung returned by Greater Unsummoning can also be summoned again. These returned copies do not spend another artifact charge; artifact activation costs and normal spellbook/shop exclusions remain unchanged.
- **Cruel Manifestation — Etherlords II:** Pale Channeler, Pale Invoker and Pale Healer must be in the Colourless Plane before using it. A creature already in the Ether can no longer sacrifice another creature without making the required transition.
- **Aspect Ward — Etherlords II:** each ether toll uses ordinary payment handling, including Ether Thorns and its specializations, before the ward's health damage.
- **Beacon — Etherlords II:** manifest matching-race creatures in the Colourless Plane across both armies, as the approved unrestricted race rule requires. Each creature passes its own manifestation checks and its controller pays its own Aspect Wards; unaffordable or blocked creatures remain in the Plane. Already manifested creatures are skipped, and nested Beacons cannot charge the same successful transition twice.
- **Pale Warp — Etherlords II:** choose the creature with the lowest full current toughness, not the lowest health remaining after wounds. Existing tie-breaking order is preserved.

### Computer opponents and native battle simulation

- **Independent enchantment copies:** the native AI model now retains each creature enchantment's grants separately. Removing one copy preserves surviving flight, shields, regeneration and other flags; removing the last copy clears them. Stacked Self Repair grants regeneration independently, and overlapping hero auras such as Haste and Fury no longer erase each other's grants.
- **Exact dispel targets:** the AI and complete search distinguish individual copies, including unequal Poison Breath (`PSBR`) and Shield of Force (`SHFR`) bonuses. Dispels, multi-target actions and Pale abilities retain the selected instance through command encoding and decoding instead of silently choosing a different copy.
- **Multiple forests:** retain each Dense, Dark and Ancient Forest's caster, threshold and cost. Removing one forest leaves the strongest remaining restriction, and Cleansing accounts for every copy.
- **Enchantment ownership:** retain the actual caster and originating card for hero effects. Sentinel, Eternal Enchantment, caster-restricted removal and Pale abilities now use that identity rather than guessing ownership from the effect type.
- **Turn-end simulation:** hero and creature enchantments, temporary effects and parasite drains share their actual registration order. Effects created during the dispatch receive their required callback once; copied search positions and state hashes retain the new ordering and per-instance data.
- **Reactive payments:** simulate base cost and extra-ether payments separately and retain spell-specific delayed payments. Winds of Flame with Ether Thorns and Redirect now produces the same intermediate deaths and later payment damage as the live battle.
- **Data Attraction — Etherlords I:** determine post-cast draws from the copies still present after the spell, excluding a newly cast Data Attraction itself. Etherlords II keeps its separate pre-cast snapshot rule.
- **Delusion:** preserve the correct stat floors when power and toughness are swapped. Penalties from Weaken or Disempower can now reduce the swapped toughness to zero and kill the creature, matching live resolution.
- **Annihilation and Fury of Nature — Etherlords II:** simulated destruction now allows Lifeguard to save the target instead of bypassing it.
- **Weird Exchange:** the complete action list now includes the legal choice of the same creature as both sacrifice and target, including its healing.
- **Colossus — Etherlords II adventure/custom hands:** include the legal hand cast and its splash damage in native action generation and resolution.
- **Spellbook capacity:** count the uncharged cards currently held and consume book uses only for book-backed casts. Discarding an uncharged card no longer leaves a phantom reservation or blocks a later draw.
- **Simulation limits:** effect or token capacity overflow now marks a position incomplete instead of silently dropping an effect and presenting an incorrect exact result. Unsupported transitions retain the full live-search fallback.
- **Approved-rule parity:** the native resolver also follows the new target-loss recoveries, caster-owned Bless preservation, both-army Beacon, and actual-damage Resonance. Its direct command validation now rejects the same free recall of a resting Enfeebled attacker that live play already rejected. Barrier/Lifeguard ordering and further hits on fallen heroes match the live resolver. Rebuilt native libraries are included for Windows, Linux, macOS and Android.

### Saved battles and puzzles

- **Battle saves and search copies:** preserve explicit army order, creature/enchantment listener order, fallen-hero state, Hunger's temporary regeneration ban, and Mother Bee's frenzy recipients and expiry. Restore older Scroll of Blessing effects as normal enchantments without losing their known caster.
- **Four existing puzzles repaired:** update the Lesser Unsummoning puzzle to use printed costs and the Pale Warp puzzle to use full toughness; correct saved Aviak Scout and Gargantuan Fingus stats that omitted active auras in two other puzzles. Their intended objectives remain intact, with corrected English and Russian instructions and hints where needed.
- **Puzzle verification:** keep distinct artifact commands distinct and run reference checks without recording puzzle completion or changing mastery progress. All 173 reference solutions and 350 refutation prefixes pass with the corrected rules.

### Approved rules kept unchanged

- **Rules review:** the following existing behaviors were explicitly adopted after comparing descriptions with conflicting original behavior. They are retained rules, not newly fixed gameplay defects.
- **Quick Fix:** unsummoning returns the creature card only. Quick Fix returns under its destruction trigger, not merely because the creature left play.
- **Spell Translocation:** may trigger after a successful legal spell cast during defence as well as attack.
- **Orc Shaman under Stasis — Etherlords II:** its disenchanting ability still pays the stated ether-channel cost.
- **Fatal Disease — Etherlords I:** follows the current enemy-controller relationship after control changes, instead of remembering an obsolete army membership.
- **Lifeguard in the Colourless Plane — Etherlords II:** a coloured-magic hit ignored by Plane immunity does not consume the dormant Lifeguard.
- **Reanimate — Etherlords I:** returns the newest creature in the graveyard.
- **Enfeeblement — Etherlords I:** a resting attacker cannot obtain a free recall-and-wake. Paying three ether to wake it permits the normal recall; native validation now enforces this existing rule too.
- **Dense, Dark and Ancient Forest:** their power restriction remains continuous. An already declared attacker is withdrawn if its power later falls to or below the active threshold.
- **Pale Redeemer — Etherlords II:** size includes the actual ether paid for the triggering sorcery, including ordinary ward taxes. For example, Zap costing three under Lesser Sorcery Warding produces a 3/3.
- **Purify and Lesser Disenchant — Etherlords II:** lethal buff removal follows normal Pale dissipation instead of adding a special direct-kill exception.
- **Water Link — Etherlords I:** healing keeps the visible power/toughness values immediately before death, independent of enchantment creation order. The new base-stat correction applies to Etherlords II only.
- **Mother Bee:** use her current controller when she dies; already granted Berserk stays with its recipients through later control changes. A frenzy created during turn-end processing survives that same dispatch rather than expiring immediately. These ownership and expiry rules accompany the new support for later Bee arrivals.

### Gibberling Run

- **Original-game audio:** play combat music appropriate to the land with crossfades, plus original footsteps, movement, ether/mana and creature effects at the saved music and sound volumes. Menu music resumes when the run closes.
- **Road scenery:** account for rotated scenery footprints and fall bounds when placing and removing roadside objects.
- **Caught animation and game-over camera:** add recoil and a fall when the Gibberling is caught, and keep the game-over camera within safe bounds.

## 0.31.0

### Added

- **Gibberling run:** a new readout on the battle panel, a small endless lane runner made of the game's own art. A Gibberling runs down a three-lane road with an Orc Guard at its heels; it plays itself until an arrow key takes control, starts over in self-play after ten idle seconds, and shows a red GAME OVER when a run ends.
- **Wiki:** new pages on the first game's castle spells (getting, making and casting them, every spell's costs and effect) and forts (garrisons, the battle bonus of each level, upgrades).

### Changed

- **Water Link:** the enchantment now lies on the creature it links, as its card says, and still pays its caster. A disenchanting blow to the caster's hero no longer breaks it, one to the creature does, and a dispel or Selective Purification acts on the creature, not the hero (#383). Saved battles move their links onto the creatures.
- **Forts and castles in fog (Etherlords I):** a fort or castle you remember but do not see stays drawn, dimmed like other buildings, but shows no blazon, owner or garrison, and keeps the look you last saw it in: an upgrade or a siege out of sight shows only when you see it again (#390).
- **Computer players (Etherlords I):** computer heroes now go out of their way for battle artifacts lying on the map.

### Fixed

- **Mirror and other protections:** a creature's blow on a hero that Feedback, Reflection, Redirection, Lifeguard or a skin specialisation stops no longer robs cards, poisons, strips enchantments, grows the Grass Snake or kills the stinging bee, as in both originals (#392).
- **Global spells (Etherlords I):** the Global Spells screen shows the daily upkeep a spell is charged; it used to add a tenth of the extra ether, as the original did, though only the upkeep is paid.

## 0.30.8

### Added

- **Quick battle start (Etherlords I):** a new option, "No battle start zoom and dimming", opens a battle as soon as Begin is pressed, without the camera closing in, the map darkening before the battle or brightening after it. Off at first.

### Fixed

- **Battle dome (Etherlords I):** the borrowed Etherlords II dome no longer stays on the map after a battle (#386).
- **Regeneration:** a creature that regenerates from a lethal blow runs back to its line instead of walking, as in both originals (#385).
- **Water Link:** the enchantment shows on the creature it links, as in both originals, and can be picked there for a dispel; it still belongs to its caster, so a disenchanting blow to that hero or a mass dispel removes it (#383).
- **Pale enchanters (Etherlords II):** the Spelleater, Spellweaver and Spellshifter draw their green trail first; the enchantment leaves, the card is copied and the ether comes only when the trail reaches them, as in the original. Mystic manifestation waits for its trail the same way (#384).
- **Laboratories (Etherlords I):** spells of later shop levels are shaded once for each missing level, so the next level's spells stay visible and the last level's are darker, as in the original (#387).
- **Spell rarity marks (Etherlords I):** spell icons show the original's dashes for common, rare and unique spells in shops, the hero's book and its reserve (#388).
- **Empty slots (Etherlords I):** empty spell, item and global spell places show the original's knotted pattern (#389).
- **Campaign books (Etherlords I):** every hero has its colour's basic spells under its book, also heroes the campaign gives a book of their own, so a stored spell leaves a basic spell in its slot and a spent one draws it in battle.

## 0.30.7

### Fixed

- **Corpses (Etherlords II):** a fallen figure lies where the original sets it down, centred on its tile by the body's outline in the death pose, so the bodies at the White Lord's sacrifice and every other corpse on the maps no longer sit beside their spot (#370).

## 0.30.6

### Changed

- **Autochess drag and drop:** every creature and item action also works by dragging: buy an offer onto a reserve slot, a creature or the ground; move a creature between the board and the reserves, or swap two; sell by dropping onto the sell button or the shop (the price shows by the cursor); give an artifact or spell to a creature, or drop it back on the artifacts list to take it off. Valid drops get a gold frame, refused ones a red frame and the same message as a click; right click or Esc cancels. Clicks swap creatures the same way.
- **Look into shops from Remote Use (Etherlords I):** while Remote Use asks for its targets, a right click on a laboratory or component portal opens its screen for the picked hero, to see its spells or runes and their prices. Nothing can be bought there; closing it goes back to the targets (#373).

### Fixed

- **What a battle shows, and when:** everything an action does to a figure or a side (damage, healing, ether, enchantments, reactions such as Energy Barrier and Stone Skin, numbers and counters) now waits for the moment that delivers it, as in both originals: the hero's gesture releasing the spell, the creature's action clip reaching its key frame, or the spell's effect reaching its target. Tap Life and vampirism heal with their counter, not before (#364); the Orc Shaman's red Disenchant plays after his dance (#365); Stone Skin and Energy Barrier show with the blow or spell they stop (#367).
- **Annihilation:** a hero facing no power takes no damage and no longer flinches (#368).
- **Army enchantments:** mass enchantments and Doom Disease show their cues on the creatures they affect, also on a creature summoned later, in both games (#366).
- **Enchantment strip:** enchantments the originals keep hidden, such as Fury, Pouch of Dust and Pale Ripple, get no icon, and the counter leaves them out (#357).
- **Deck editing (Etherlords II):** a card can go onto any blank slot of the active deck (#356).
- **Battle controls:** the battle camera preset is kept between battles (#358), Enter no longer casts a card (#362), and hotkeyed battle buttons play their click (#363).
- **Sounds:** Diamanda's campaign plays its victory fanfare (#359), and a level-up plays its sound for every skill choice (#360). Placed battle sounds fade with the distance from where the camera looks, as in the original, so the draw sound of Data Packet, Data Impulse and Data Attraction and the storm of Nature's Fury are heard; the Giant Bat's draw has its sound and sparkles (#371, #372).
- **Bridges:** a repaired bridge segment is drawn whole (#361).
- **Death sparks:** particles that outlast a death clip, such as the White Lord's green sparks, play out and fade instead of freezing (#369).
- **White Lord interlude (Etherlords II):** the fog's edges are cut diagonally across the cells like the original's instead of following the square cells, on every map, and the ether sources light the ground and the figures near them, which gives the sacrifice scene its violet and blue glow (#370).
- **Tomb keeper (Etherlords I):** the Keeper of the tomb shows her own portrait, and the pre-battle panel lists only Level and Health for the opponent, as in the original (#374).
- **Moved buildings (Etherlords II):** a building a script moves or turns is drawn where it stands, so the White Lord's portal no longer vanishes when it closes, in the White, Synthet and Kinet chapters (#375).
- **Selecting in battle:** a click on the enemy hero, or on an attacker in the defence phase, selects it unless the click is a real attack or block order. The selected figure keeps its own ground ring, and the figure under the pointer gets a dimmer one, as in both originals (#377).
- **Entering a battle (Etherlords I):** after Begin, the map darkens and the camera closes in on the two sides before the battle opens, as in the original (#378).
- **Mobility (Etherlords I):** the hero screen, tooltips and the pre-battle panel show the sight that Mobility and other bonuses give (#379).
- **Computer pace:** the computer opponent and auto combat act as soon as the previous action has been shown, without a fixed pause between commands or before ending a phase it has nothing to do in (#380).
- **Rewards in dialogues (Etherlords II):** a story reward of cards plays in the original's order: the line closes, the sparks play, then the cards window opens, and the dialogue goes on once it is closed (#381).
- **Removed figures (Etherlords II):** units a chapter's script takes off the map disappear instead of staying or leaving bodies, and a scripted kill leaves the original's corpse (#382).
- **Battle scripts (Etherlords II):** a monster next to a battleground no longer runs its script twice (Sea Halo's Ether Stir), and script spells such as Pain Link and Insanity reach creatures in the Colourless Plane, as in the original.
- **Computer opponent:** it no longer offers Transfer Aspects exchanges it can't pay for under Aspect Ward.

## 0.30.5

### Fixed

- **Skills to learn (Etherlords I):** a hero who has new skills to learn shows the original's blinking skills mark on its portrait in the map column until they are learned. While free movement's steps readout takes the portrait's lower right corner, the mark moves to the upper right (#355).
- **Regeneration effects:** a creature that regenerates from spell damage shows the Regeneration effect, and one healed after a combat blow shows the blow's regeneration effect, as in both originals (#354).
- **Enchantment strip:** enchantments on a creature keep their places when it changes hands. Change of Command and Ring of Subjugation, whoever cast them, stay in the order they were cast, a new one joins after the older ones, and taking a creature back and forth no longer shuffles its icons, in both games (#353).
- **Two-target spells:** the second target of a spell such as Weird Exchange is chosen like the first, with the valid targets lit and the original prompt (#352).
- **Specialisation tooltip (Etherlords I):** holding the right button on the specialisation plate of the hero, exchange, laboratory and spellbook screens shows its name and description, like the skill tooltip (#351).
- **Stone Skin:** its effect shows at the impact of the blow it softens, not while the figures are still closing in (#350).
- **Cannibalism:** it can be cast in the defence phase, in both games (#349).
- **Evasive icon (Etherlords I):** the Aviak Assassin, the Night Wolf and the Ghost Wolf show the Evasive icon (#348).
- **Aggressive blockers:** a creature that must attack, such as the orc warrior, walks out to attack on the next turn after blocking instead of staying home, in both games (#347).
- **Flood and Thick Air:** with both in play, neither walking nor flying creatures recover, as in both originals; the duel AI knows the rule too (#346).
- **After a battle (Etherlords II):** the hero's reward effect plays once the map is uncovered, then the skill choice of a level-up, the cards received, the experience and a new specialisation, and only then the dialogue the battle's script starts. Battles in both games now fade to black and back (#345).
- **Masteries:** the kobold, aviak, hornet and wall masteries show at the blow they change instead of before the fight's blows (#344).
- **Storm mastery:** the +3/+3 blessing on the hero's creatures is a Lightning Storm enchantment, as in both originals: it shows Lightning Storm's icon and name, can be copied as that card, and costs what Lightning Storm costs to remove (#343).
- **Scroll sliders:** every list and text with the original up/down arrows now has the original slider between them, in both games: mission descriptions, every tab of the Etherlords I deck editor, the Etherlords II chapter briefing and save information, the tutorial windows and the console (#331).

## 0.30.4

### Changed

- **Original edge camera (Etherlords II):** a new option under Options → Gameplay → Map makes the left and right screen edges turn the camera, as in the original, while the top and bottom edges do nothing, so the camera keeps following a walking hero. It is off by default; the edges pan the camera as before (#342).
- **Console:** `add spell`, `add creature` and `add enemy` take a card's English or Russian name (or part of it) as well as its code, several cards at once with counts (`add spell fireball x2, zap, орк-шаман`), and Tab completes card names (#334).
- **Wiki:** it reopens on the page you last read, with its history, until the game is closed (#335).

### Fixed

- **Neutral loot (Etherlords I):** beating a neutral rolls its resources afresh each time, also after loading a save or retrying the battle, instead of repeating the same payout (#328).
- **Camera after tunnel battles (Etherlords II):** the view returns to the hero after a battle at a tunnel is won or cancelled (#338).
- **Battle offer (Etherlords II):** the side panels stay on screen behind the "accept battle" panel, and map tooltips work on hover and right press (#341).
- **Docks (Etherlords II):** the ship or hero coming out of a dock fades in as the other fades out, and a sailing ship no longer plays the hero's footsteps (#340).
- **Ranged attacks (Etherlords II):** the Kobold Shaman's bolt and its damage come when the staff swing strikes, not at once; the Cyclope, the Giant and Gargantuan Fingus, the Black and Green Dragons and the Huntress wait for their swing the same way (#339).
- **Army enchantments (Etherlords II):** Endurance of the Woods, Jyhad, Haste, Immolation, Assault, Dominancy, Vitality, Blockade and Crystal Ball show their effects on each of the caster's creatures, with the cast effect on the hero (#332).
- **Twisted Enhancement:** a dispel removes only its bonus; the points it lost each turn stay lost, as in the original (#336).
- **Effect icons:** the snakes' marks and the Reaper and Destroyer growth no longer show icons, which were miscounted as enchantments; their effects stay (#337).
- **Scroll sliders:** the duel's deck list and the replay list have the original slider too, and a click on a slider's track moves it up to five rows towards the click, as in the original, in these lists and in the save, mission and journal lists (#331).
- **Fort guard ring (Etherlords I):** the extended capture area around a fort is drawn as one closed ring, as in the original, instead of scattered pieces inside it (#333).
- **Hall of Fame after a won mission:** it fills a widescreen window with the main menu's widened frame instead of a 4:3 picture.

## 0.30.3

### Fixed

- **Spell light with path tracing:** a spell now shines from where it glows and fades with distance as a real light does. Figures beside a spell throw a second shadow away from it, and close by it outshines the sun's shadows. A summoning flash lights the hero who cast it and the figures near it, as strongly as in 0.30.1, instead of leaving them dark.
- **Colours under spell light with path tracing:** sand, grass, stone and the figures keep their colours under a spell's light instead of fading into a pale haze, and snow and ice take a tint instead of burning white.
- **Spell light without path tracing:** spell lamps no longer burn the snow and ice arenas white; bright ground takes a tint, and the figures keep the spell's full light. The lamps hang above the figures and move smoothly as a spell's sparks regroup, so their light and the shadows they cast no longer jump.
- **Hidden scenery:** with the camera zoomed out past the Dungeon hall's ring, only the stretch of its outer wall on the camera's side hides, and the far wall with its niches of graves stays in the picture. Wide scenery such as a city quarter or a ship's rigging hides only where it actually stands in front of the fight, so the far side's buildings no longer vanish.
- **Options:** switching tabs right after the first start of a new version no longer freezes the game for a moment while it counts the prepared sharper art.

## 0.30.2

### Fixed

- **Snowy arenas with path tracing:** spell light no longer turns snow and ice into a flat white haze that swallows the figures standing on it. Lit ground rolls off below the bloom threshold, so the Kinets' snow arenas look like the others, and the glowing effects themselves still bloom; metal keeps its traced highlights.
- **Ghostly creatures' arms:** the Kinet air walls no longer lose patches of their forearms and hands when seen from behind or from the side, and the Kinet spirits (warrior, cleric, shaman, wizard) no longer show holes at the elbows of their sleeves.
- **Computer players (Etherlords II):** the duel AI no longer casts Earthquake when it would only wound its own creatures, as it did against an army that flies.

### Changed

- **Options:** the remake's settings are regrouped. A new Sound and movies page holds the ambience volume and the movies, a new Gameplay page holds the computer players' levels, the Etherlords I rules options (free movement, Etherlords II card balance, battle dome and shore objects) and Discord, and the Interface page keeps the overlays and the battle screen. Saved settings carry over unchanged.

## 0.30.1

### Fixed

- **Random outcomes (Etherlords II):** every new game and every load rolls its own loot, level-up skills and specialisations, instead of the same results on every start and every PC. The specialisation after a battle comes at the original's 50%, not on every first battle (#328).
- **Leaving a battle (Etherlords II):** a won battle fades to black as soon as the victory clip ends, and the map fades in over a second, as in the original, instead of freezing on the last battle frame and then cutting to the map (#329).
- **Vital campaign, first mission:** its opening words follow the fade at once; the mission's script runs under the fade, as in the original, while its dialogue and your input still wait for it (#327).
- **Casting gestures:** a hero casts every sorcery with the sorcery gesture and every enchantment with the enchantment gesture, by the spell's own class, so Rage, Fog, Blessing, Mirror, Ether Resonance, Alpha Strike, Ether Vortex, Ash Storm, Assault, Planar Seal and others no longer look like enchantments; artifacts follow the same rule (#325, #326).
- **Quick Repair on the Mechanozaurus:** the repaired creature comes back at full strength, as nothing can lower its stats. In Etherlords II (and Etherlords I on its card balance) removing the Repair, by a disenchanting strike or a mass dispel, now destroys it, as in update 1.03 (#330).
- **Puzzles:** where the enemy has turns to play, it attacks instead of passing when the solution answers its attack anyway.

## 0.30.0

### New

- **Draft Arena picks.** After choosing a hero you pick one of three specialisations of its race, one of three duel artifacts and one of three hero skills (Artistry, Control, Meditation, Vitality, Luck, Regeneration, Evil Eye), each skill offered at a random rank from 1 to 3; all three apply in the Arena's battles. Opponents get a seeded specialisation, artifact and skill of their own. Runs saved earlier resume as they were.
- **Arena heroes** are drawn from each race's different figures, an opponent never wears yours, and the three offered figures stand at one scale. Opening the Arena with a saved run goes straight into it, and the result screen's single button starts the next battle.
- **Smarter AI** searches its combat moves further and weighs a turn's options in parallel.

### Changed

- **Evil Dale (restored mission, Etherlords I):** the rival heroes Zarus, Valaddin and Tango guard the ground around them, and every rival attacks the Chosen One within its sight, as in the original. The dale's creatures keep pace with the rivals near them (on average level 7 instead of 5); games begun earlier keep their creatures. "AI fights neutral monsters" no longer weakens the guards of a map without another player (Evil Dale, Savage Desert). Glazzz speaks as a man in the mission's lines.
- **A won battle closes when the victory clip ends**, as in the original; the fanfare plays on.

### Fixed

- **Pale samurai (Etherlords II):**
  - A Pale creature in the Ether carrying Redirection dies, instead of dissipating, when its hero takes a lethal blow for it (#313).
  - The Avenger, Punisher and Redeemer return as their enchantment on the hero when revived (Water Bond, Pale Revival, Synthet repairs, necromancy, rebirth, artifacts) and as their enchantment card when returned to the hand (#314).
  - "Breaks enchantments" strikes no longer remove them (#316).
  - The Redeemer's stats count all the ether paid for the spell, including what spells such as Cleanse, Annihilation and Greater Unsummon take when cast (#317).
- **Hero abilities and artifacts** are lit only when they have a legal target: Self-Sacrifice, Repair Workshop, Recharge, Second Birth, Dissipation, Rebirth, Ether Feeding and Burning; the Rings of Subjugation, Paralysis and Destruction, the Amulets of Ether Protection and Cleansing, the Rod of Resurrection and the Scroll of Blessing (#320, #321).
- **Plague Rat:** Insatiable Scavenger asks for the hero first and then the number of creatures, and can be used with empty graveyards (#311).
- **Pale Reaper, Destroyer and Slayer** show the hero's heal or channel only when their prey dies (#315).
- **Pale Hammer** on a creature in the Ether plays the recall, with its sound, instead of the Pale death (#323).
- **Pale Ripple** plays once over the field, shows the stat gains only on the caster's creatures in the Ether, and the spell-jammers it springs arrive one after another with their summon effect once the spell has been shown (#324).
- **Artifacts:** the hero plays the casting gesture of the artifact spell's kind, with its voice (#322).
- **Walls of Lava, Hellfire and Wind** play their action and its sound with their abilities (#318). With "Hide casting animations" on, creatures' ability gestures are hidden too, as in the original.
- **Mass blessings and curses** (gases, Blood Bonds, the Orc Chieftain's call) play their sound once instead of once per creature (#312).
- **Regeneration** after a spell's hit (Rat Immortality against a Lightning Bolt) shows when the hit lands, not before.
- **Phase banner sound** plays on its own voice, so a click no longer cuts it, and the opponent's turn banner comes back after your defence as in the original. The end-of-phase button clicks.
- **The corner game menu** hides while a spell is shown, so its tooltip no longer covers global spells.
- **Lighting:**
  - Spell fire lights farther and more gently.
  - A hero's own casting effect gives light.
  - Path tracing no longer overlights small buffs such as Battle Spirit.
  - Weapon glows (the Chaot heroes' blue maces and blades, Konnar's sword on the map) light their bearer and the ground, steadily.
  - On the maps, figure glows no longer flare and flicker under path tracing.
  - Tall scenery on the camera's side no longer throws a path-traced sun shadow over the near hero.
- **The White Lord's hall:** the hanging banners and chains that stood between the battle camera and the field are hidden while they are in the way.

## 0.29.0

### New

- **First-person view on the adventure maps (Etherlords I and II).** Press F on a map to walk it at your selected hero's eye height, starting just behind the hero (WASD to walk, Shift to run, mouse to look, Space and Ctrl to rise and sink, F or Esc to return). The map's panels hide while you walk, sounds are heard from where you stand, and any window, message or battle brings the map view back. The key can be changed in the controls under the map's keys.
- **Battle history** marks each round with an hourglass the same height as a creature attack. Hover over it to see the round number.
- **Etherlords I banners.** New games pick a player banner at random, and the banner picker offers more emblems (#276).

### Fixed

- **First-person view in battles** shows the scenery the battle camera hides when it stands in the way (the Dungeon's outer wall and pillars, gates at the ring's edge, tall banks and trees); it is hidden again on return.
- **Restored missions (Etherlords I):** a hero's words at a place or on meeting a figure are no longer missed when the hero only passes through on the way: every tile of the move counts, not just the tile where it stops.
- **Path tracing: spell fire lights the battle as it moves.** A Fire Wave (and any spell's large fire) now gives light by how much fire it holds instead of a torch's worth, and falls off with distance as real fire does: close to the wall it outshines the sun, filling in the sun's shadows, and a hero it sweeps past throws their shadow away from it. The traced light and those shadows follow the fire instead of trailing a glow behind it, and low fires no longer burn white spots into the ground.
- **Empty tooltips** no longer open anywhere: a tooltip whose text is empty or only spaces (including no-break and other Unicode spaces) shows nothing, in menus, battles and on both games' maps.
- **Spell and battle effects** supply missing light from their visible glow, fire and lightning.
- **Skipping melee** returns blockers to their home positions (#295).
- **Menu buttons** have centered captions, and the AI difficulty controls fit inside their mission setup frame.
- **Crossed swords on the Etherlords I map** clear when the night ends, when a hero retreats, or when the hero can resume free movement. Older saves drop warnings that outlasted the stop.

## 0.28.1

### Changed

- **Battle zoom** goes in toward the middle of the battlefield, wherever the pointer is, instead of toward the figure or ground under it.

### Fixed

- **Main menu buttons:** the chosen game's button no longer shows gaps across its middle when the pointer is over it.
- **First-person view** starts at the hero's own eye height and looks level: the Kinet heroes' wings no longer lift the eye far above their heads, and a hero raising its staff no longer lifts it either.
- **Transfer Aspects (Etherlords II):**
  - With Aspect Ward and too little ether to move your own creature, the exchange is refused whole, as in the original, instead of moving only the other creature; the ability is greyed out when no exchange can be paid for. Missing health does not stop it (#307).
  - The cursor marks only creatures in the Colourless Plane as the first choice and only creatures in the Ether as the second (#309).
  - Its sound, stream and plane changes follow the original's timing: the exchange starts when the hero's gesture releases it, after the spoken line, the first creature manifests then, and the second enters the Colourless Plane with its sound when the stream reaches it (#310). Other hero abilities, such as a hero's Fireball, likewise start their effects at the gesture's release, and what they do waits for the effect to land.
- **Orc Shaman (Etherlords II)** removes an enchantment once a turn, as in update 1.03, even when readied again by Energize; the computer opponent plans with the same limit (#308).
- **Pale Revival (Etherlords II)** returns a creature from the graveyard only when its target dies, as in update 1.03: a target saved by a Lifeguard or its own regeneration brings nothing back (#306).
- **Etherlords I on the Etherlords II card balance:** creature and enchantment abilities describe what they now do (the Orc Shaman's rite instead of the old "rest: gain 1 ether", and about seventy others), and the shaman's rite shows the disenchantment rather than the ether gain.
- **Attack with all** stays shut in Etherlords I too when the only creatures that could attack have no power, as it already passed over them.
- **Specialisations** that come into play no longer also show as a line of text over the battle while the play history column lists them.
- **A creature walks home as soon as its last swing ends**, instead of standing frozen in its last frame until its victim's hit reaction finished, which looked like a stutter before the walk back.

## 0.28.0

### New

- **Shorter computer pauses.** The smarter AI carries its plan through to the end of the phase and through every attacker it sends, instead of stopping to think again before ending the phase or between attackers (pauses after a planned move fell from about a second on average to a fraction of one; self-play showed it as strong as before).
- **One battle rulebook (Etherlords I).** With the Etherlords II card balance option on, the first game now plays the whole duel by Etherlords II's battle rules, not only its cards: the hero moving second gets its extra ether on the first turn, ether disturbance grows as in Etherlords II, necromancy and siphon refuse with a full army or an empty opponent, lifeguards, disenchanting strikes and a hit's discards come in Etherlords II's order, regenerated creatures leave their fight, and creatures nothing can affect are spared. Heroes, specialisations, the spellbook with its runes, artifacts and combat events stay the first game's own; puzzles keep the original balance and rules, and the computer opponent's lookahead follows the same choice.
- **Menu buttons in the menu's own art.** The row under the main menu (the two games, Wiki, Puzzles, Expedition, Arena, Autochess) and the computer-level pickers and other buttons under the menus use the main menu buttons' plates, smaller, with their lettering.
- **First-person view: a controls line** at the foot of the screen names the keys (WASD, Shift to run, Space and Ctrl to rise and sink, F or Esc to leave), and the eye starts a little lower, nearer the hero's eyes.

### Fixed

- **Play history:**
  - What a hero's or creature's ability does to its own user (a hero healing itself) shows on the user after the arrow, with the health gained, instead of on the ability's picture.
  - "My hero" and "Opposing hero" follow the player's side, so in battles where the player sits second the target of a spell such as Broken Reality is no longer named as the caster.
  - A card with no targets has equal room on both sides of its text.
- **Battle zoom** stops a little closer than the original's nearest view, instead of going in among the figures.
- **Creature abilities light up only when they can be used, in both games** (the first game lit them regardless): the Aviak Marksman's shot needs an attacking enemy, a recall a card in a graveyard, a dispel an enchantment it may remove.
- **Skipping a fight with Space** no longer sends life-draining attackers such as the Mantises back out to the front line and home again while their heal is still on its way.
- **Kinet heroes' breastplates shine as metal** in every skin of the winged heroes and both lamia heroes, bronze, gold and blued steel included, while bare skin, leather straps and cloth stay matte.
- **Switching between Etherlords I and II in the main menu** no longer freezes the screen for up to a third of a second, and the main menu no longer keeps a hidden battle behind it: starting the game, switching games and leaving a campaign map skip building one, the menu uses about a third less memory, and the other game's menu is made ready in the background.
- **Vampire Treants** (and the Fighter and Bat healing masteries) show the life-drain effect when they heal their hero, as creatures with Vampirism do.

## 0.27.0

### New

- **First-person view.** Press F in a battle to walk the field at your hero's eye height (WASD to walk, mouse to look, Esc or F to return); the key can be changed in the controls.
- **Closer zoom.** The mouse wheel zooms in much further in battles, towards the figure under the pointer; numbers over figures stop growing past a readable size.
- **Metal shines on many more figures.** The Synthet machines, the Chaot ogre and warrior heroes, the Etherlords II Red and Green main heroes, the Synthet lord's arm and staff, the Ogre King's chainmail, the grey ogre's mace, the Huntress's knives, the kobolds, the Aviak Warlock and others now have metal highlights, while flesh, grey skin, coats and robes stay matte.
- **Autochess: undo in the Esc menu.** "Undo the last action (Ctrl+Z)" is in the Esc menu, as in the original.
- **Crash reports carry the battle in progress**, so an odd computer move can be replayed.

### Fixed

- **Autochess: selling moved to Delete.** S no longer sells the selected unit (it only pans), so units are not sold by accident.
- **Autochess:** the level-up button is full size and easy to press again, without the extra line above it, and the deploy line no longer jumps forward after a battle on the far side.
- **Battle stutters** when blockers step out and when the camera closes in after an attack.
- **The target popup** shows five targets per row and every target.
- **Specialisation** shows in the hero tooltip and side column.
- **Wing Flap** kills land when the blow lands.
- **Battle panel (Etherlords II):** scroll arrows that cannot scroll look inactive, the knot joining the ability strip to the caption is back in the wide layout, and the strip's top edge is solid ([#303](https://github.com/TheWWWorm/Demiurges/issues/303)).
- **Deck editor (Etherlords II):** the list arrows light only when their list can scroll that way ([#304](https://github.com/TheWWWorm/Demiurges/issues/304)).
- **Scroll sliders:** the journal now has its sliders, and the save and mission lists use the original slider, as the encyclopedia does ([#302](https://github.com/TheWWWorm/Demiurges/issues/302)).
- **Final island (Etherlords II)** ([#305](https://github.com/TheWWWorm/Demiurges/issues/305)):
  - The fight against the White Lord is offered before it starts.
  - The island stays in view after entering the portal.
  - The teleport effect is centred on the portal.
  - The portal's closing effect plays once instead of after every move.
  - The cursor no longer offers to use the portals.

## 0.26.0

### New

- **The smarter AI plans the whole turn.** It now follows its plan through card casts too, instead of thinking again after every card, so its pauses between moves are about a third as long. Self-play over about 580 duels showed it just as strong as before.
- **The play history slides in.** As a battle's first play arrives, the history column slides in from the screen's left edge.

### Fixed

- **Falling leaves no longer light the arena.** In the Green arenas (and Vitals City in Etherlords II) the falling leaves were taken for flames and gave off a flickering light, with and without path tracing, so the whole arena blinked.
- **Play history cards on high-resolution screens.** The chevron arrow is drawn whole, long spell and creature names fit instead of being cut off, the card's background no longer shows seams, and the card has a little more room on the right.
- **A play with a single target shows it full size.** The touched character's picture is as large as the played card; plays that touched several keep the smaller pictures.
- **Less stall at the battle's first play.** The history column readies its drawing as the battle opens instead of at the first cast.

## 0.25.0

### New

- **Play history cards.** Hovering a tile opens its card in the battle tooltips' own frame and lettering. Hero photos and other wide pictures keep their shape, every picture has the same blue or red gradient frame as the tiles, and the original's bronze chevrons point from the play to the characters it touched, with more room between them. Scrolling stops at the battle's first play instead of running on into an empty column.
- **Discord status for every screen.** The status names the game and mode and adds details: the mission and day, the battle's opponent, turn and both heroes' life, victory or defeat, puzzles, the Arena, the Expedition, autochess, lobbies, the wiki and loading. Only names from the games themselves are shown, never names players typed.
- **Spells on your castle (Etherlords I).** A message box says when a rival casts Decay, Erosion, Shock Resonance or another spell on your castle, with the spell's description, and a castle's tooltip lists the spells acting on it and says when Decay keeps it from regenerating ([#284](https://github.com/TheWWWorm/Demiurges/issues/284)).

### Battles

- **Disintegration** shows its fire stream from the caster to the creature, which vanishes after it, as in the originals.
- **Attackers walk home** straight from the end of their blow, without a moment in their idle pose.
- **Wrath of Stones and Wrath of Winds** mark the attacker to die instead of dealing a million damage, so Pain Link passes on only its remaining health ([#288](https://github.com/TheWWWorm/Demiurges/issues/288)).
- **Attack all (Etherlords I)** leaves creatures with no power at home, as in Etherlords II ([#292](https://github.com/TheWWWorm/Demiurges/issues/292)).
- **Regenerating attackers (Etherlords I)** that recover in the defence phase walk back to the rear line, where the rules keep them ([#291](https://github.com/TheWWWorm/Demiurges/issues/291)).
- **Thief** shows its robber mark over the enchanted creature ([#294](https://github.com/TheWWWorm/Demiurges/issues/294)).
- **The enchantment strip** puts your own abilities you can still use first, then the rival's enchantments, then the rest, with the ones used this round at the end; the rival's side keeps the order they were cast in, so it no longer shows which of your abilities you have used ([#297](https://github.com/TheWWWorm/Demiurges/issues/297)).
- **Lava Wall, Hellfire Wall and Wall of Wind:** the Smarter computer opponent pays all its spare ether into the wall at once, as the original computer does, instead of one point at a time ([#296](https://github.com/TheWWWorm/Demiurges/issues/296)).
- **Pteros and Flicker** pay for a removed enchantment after removing it, as in the originals: taking away the last Prickly Ether no longer pricks ([#300](https://github.com/TheWWWorm/Demiurges/issues/300)).
- **Change of Command and Ring of Subjugation:** only the latest one cast counts. Dispelling it hands the creature to the caster of the newest one left, or home, without putting it to rest; dispelling an older one changes nothing. In the Colourless Plane (Etherlords II) control sleeps and the creature returns to its owner until it manifests again. Your own control enchantments and the rival's have blue and red frames in the strip, and their tooltips say who cast them ([#301](https://github.com/TheWWWorm/Demiurges/issues/301)).

### Etherlords II

- **Colourless Revival** lets creatures with their own regeneration, such as Ancients, regenerate in the Colourless Plane; regeneration given by enchantments still sleeps there ([#298](https://github.com/TheWWWorm/Demiurges/issues/298)).
- **Colourless Strike** shows its dispel only when it removes an enchantment, and its blast only on Pale creatures, as the original does ([#299](https://github.com/TheWWWorm/Demiurges/issues/299)).
- **Deck editing:** dragging a spell from the available list no longer shows two copies of it ([#287](https://github.com/TheWWWorm/Demiurges/issues/287)).
- **Puzzles:** "A Shared Escape" is removed; it relied on control lasting in the Colourless Plane.

### Etherlords I

- **Spent spells stay in the spellbook** with no runes left, and a cantrip of their colour takes their place in battle, as in the original; they no longer vanish and need buying again ([#289](https://github.com/TheWWWorm/Demiurges/issues/289)).
- **Clicking on the map** picks a hero or monster only on its own cell or its figure, so the cells around a neutral monster can be clicked; taps keep the wider reach ([#290](https://github.com/TheWWWorm/Demiurges/issues/290)).
- **Laboratory prices** count the copies in the reserve as well as in the book ([#293](https://github.com/TheWWWorm/Demiurges/issues/293)).

## 0.24.0

### New

- **Play history in battles.** A column on the left of the battle screen lists the spells, abilities, artifacts and attacks of both sides, newest on top, in a frame like the bottom panel's; it takes the place of the cast icons that used to show at the top left. Your plays have blue frames and your rival's red, attacks show as shorter tiles with a sword, and a new play slides in at the top, pushing the older ones down. Hover or tap a tile to see the card, its targets and what happened to them: damage and healing, deaths, summons and enchantments. The mouse wheel or a finger drag scrolls back through older plays. It can be turned off with "Play history" in the battle interface settings (on by default).
- **Wheel scrolling in the side lists (Etherlords I).** The mouse wheel scrolls the map's side column (heroes, mines, shops and other buildings, global spells) one entry at a time, over the slots and their arrows.
- **Hero info from the side list (Etherlords I).** Holding the right mouse button on a hero's portrait in the side column shows the same tooltip as on the map, beside the column.
- **Sorceries and enchantments in the wiki.** The spells section is split into a Sorceries list and an Enchantments list in both languages; old links to the full spell list lead to the spells guide.

### Battles

- **Graveyards** show each card's cost and description in their tooltips, as the original does.
- **Switching graveyards.** Looking at the other side's graveyard while one is open switches the view straight to it, without cancelling first.
- **Blinding Illusion** specialisation shows its own icon, name and description. It still cannot be removed, as in the original.
- **Snowstorm (Etherlords II)** no longer puts creatures in the colourless plane to sleep; Glade spares them too, and Rally passes them over.

### Etherlords II adventure

- **The White Lord** is fought on the ether battlefield again instead of on a ship.

### Etherlords I

- **Forts** work again: a fort intercepts heroes inside its area, and the area is shown on the map.
- **Attacking a castle** shows the crossed swords on the hero's portrait.
- **Shops** colour only the resources a spell or rune costs; the ones it doesn't use stay white.

## 0.23.0

### New

- **Restored missions, second revision.** The three rebuilt cut missions get hand-made finishing touches over their generated maps. Savage Desert's Chaot castle stands in an open forecourt with a road to the old trail, and the Synthets' fallen castle is laid out piece by piece. In Evil Dale the creatures vary in the order you meet them, with no kind repeating before four others; the Vitals' woods match their climate, and markers show each element's border and each rival's race. In the Snowflake Maze ice spires crown the six points and flank each lord's door, each castle has a road, and overlapping ice sheets no longer flicker. Saves from the first revision keep their layout.
- **Mission list scrollbar.** The single mission and saved game lists show a draggable scroll thumb between their arrows.
- **Artifact recipes explained (Etherlords II).** All nine recipe texts, in English and Russian, now list exactly what the battle checks, name the spells and the created artifacts as the game shows them, and say that every recipe needs an Artefact Blank and a win by killing the enemy hero. The English Wand of Hunger recipe, which shipped as a copy of the Wand of Curses one, has its own text.

### Etherlords II artifact recipes

- **Ring of Gases** is created again: the death by Suffocating Gas is now noticed at the end of the turn, while the gas is still acting.
- **Rod of Venom** is created even when another end-of-turn enchantment acts after the poison in the same turn end.
- All nine recipes are covered by automatic checks that play them through the original recipe script.

### Battles

- **Victory dance after a skip.** Holding Space to skip a battle won by an end-of-turn effect (such as a gas) no longer cuts the hero's victory animation; a fresh press of Space still does.
- **Scroll wheel over the hand or the icon strip** no longer zooms or moves the battle camera, even when there is nothing to scroll.

### Etherlords II adventure

- **Figures coming into sight** fade in within 0.35 seconds instead of popping in slowly.
- **Long hero names** such as Alpha-100F "Steel" shrink to fit the side panel and the inventory screen instead of being cut off.

### Etherlords I

- **Random map version 17** spreads guard creatures over their kinds, least met first. New setup codes start with `EL1R17:`; earlier codes and saves keep their maps.
- A hero's spoken line ignores clicks and keys for a moment after it appears, so input pressed while a large map was still being built no longer closes the opening line unseen.

### Puzzles

- **Master random puzzles** generate about three times faster again; the 0.22.0 checks had made generation look stuck. The progress text shows how many attempts have been made. Puzzle codes are unchanged.

## 0.22.0

### New

- **Restored cut missions (Etherlords I).** Three missions cut from the first game are rebuilt as single missions, listed at the end of **Single Mission**. Each is laid out from a fixed recipe, so it is the same map every time, and keeps every rule of it the game files still hold. The original has no lines for them beyond their briefings, so the heroes speak in new message boxes with their portraits, in the style of Etherlords II's dialogues, in English and Russian.
  - **Savage Desert.** The Chaots start alone in a desert the Synthets have just lost, with the Synthets' abandoned homeland of mines and shops to take. As in the original rule, the mission is won only when your hero defeats the renegade Cyclops in the north-eastern mountains, past an Orc Warrior, an ogre chief and a Rock Wall. The Russian edition, which has no texts for this mission, shows a new translation.
  - **Evil Dale.** A single Vital, the Chosen One, walks a long valley through the grounds of all four elements on a 160-tile map, with no castle, no summoning and no other hero. Five rival heroes wait along the way; Glazzz patrols his loop and Glazzz and Warp hunt the Chosen One, as the original rules have them do. Creatures grow from level 1 to 9 on the way, and the mission is won at the way out of the dale and lost if the Chosen One falls.
  - **Snowflake Maze.** Three Kinet lords meet in a tournament around a six-armed ice maze, the two rivals led by the unplaced heroes Santa Claus and Father Frost with their New Year 2002 decks. A Teacher waits at the heart of the maze, behind three guarded doors. Destroy the rival castles and keep your own.
  - Save lists and the Hall of Fame show the mission's name, and the wiki's cut-mission pages describe what was rebuilt and what is new.
- **Etherlords II shore objects on Etherlords I random maps.** Random map version 16 decorates the shores with Etherlords II's own quays beside the harbors, a moored ship at each homeland harbor, wrecks in sheltered coves and floating flotsam. Wrecks appear on every map with water; quays and moored ships only on naval maps. They are decoration only: they block nothing and change no route, and the map, its saves and its setup code are the same with or without Etherlords II. Turn them off with **Etherlords II shore objects in the first game** under Options → Interface → Gameplay (on by default, needs Etherlords II installed, applies from the next map loaded); without them every harbor keeps its built-in pier.
- **Start-up screen.** The game now opens on its splash screen with a loading bar while it loads, instead of a frozen window that Windows could offer to close as not responding. A saved choice of the other renderer restarts the game right away, before loading. The sharper-art check at start-up and its prompt no longer hold up the first frames, and loading screens open faster.

### Battles

- **Space in an Etherlords II fight** skips only the current attacker's exchange, as in the original: its blows land at once with their sounds, it walks home and the next attacker sets off. Space during the final walk home still sends everyone home. The victory fanfare can no longer be cut: Space ends only the hero's victory animation, and the battle closes when the fanfare finishes instead of leaving it playing on the map. [#272](https://github.com/TheWWWorm/Demiurges/issues/272)
- **Defeat theme.** The Etherlords II lost-battle screen (the synthet burning in the cave) plays the original's defeat theme. [#273](https://github.com/TheWWWorm/Demiurges/issues/273)
- **Fallen heroes stay down.** An Etherlords I hero killed while earlier hits were still being shown no longer gets back up into its idle pose. [#266](https://github.com/TheWWWorm/Demiurges/issues/266)
- **Subjugation on a Pale creature.** A charmed Pale creature that dissipates into the Colourless Plane goes back to its original owner, whatever killed it. The computer opponent plans with the same rule. [#267](https://github.com/TheWWWorm/Demiurges/issues/267)
- **Ash Storm** can be dispelled in Etherlords II (Purify, Flicker and the cleansing spells remove it), as in the original. In Etherlords I it stays undispellable, as in that game, unless the Etherlords II card balance option is on. [#268](https://github.com/TheWWWorm/Demiurges/issues/268)
- **Lake Snake and Lifeguard.** When Lifeguard cancels a Lake Snake's blow, the creature keeps its stats and gets no venom, as in the original. The Etherlords II puzzle *One Last Reprieve*, which relied on the old behaviour, has been withdrawn. [#269](https://github.com/TheWWWorm/Demiurges/issues/269)
- **Grass Snake's growth** shows the original's blood-drinking enchantment icon and text instead of the snake's own portrait and creature text; Lake Snake and Etherlords I snake venom use their enchantment icons and texts too. [#271](https://github.com/TheWWWorm/Demiurges/issues/271)
- **Etherlords II hero tooltip** no longer lists the hero's enchantments, as in the original; they are still shown on the strip. [#274](https://github.com/TheWWWorm/Demiurges/issues/274)

### Etherlords II adventure

- **Models coming into sight** fade in from transparent at the original's speed instead of slowly brightening from black, and objects you have seen stay dimmed in the fog rather than going fully dark. [#270](https://github.com/TheWWWorm/Demiurges/issues/270)

### Etherlords I random maps

- **Version 14: scenery on its own ground.** Every prop now stands on the ground of its own climate: no more snow pines among the cacti or snowy rocks on red ground, and pine stands on snow lie on deep snow and ice instead of bare earth.
- **Version 15: stock like the stock missions.** Shops no longer sell the five cards the stock missions never sell, prizes skip the four artifacts no stock map places (Rods of Defence, Fire, Insanity and Reflection), and guards skip the unused copies of creatures. Shops on maps from earlier versions hide those five cards when opened, without changing the map.
- New setup codes start with `EL1R16:`. Codes and saves from earlier versions keep their original maps.
- Starting a map from its preview, restarting it or loading its saves no longer generates the same large map again within one session.

### Etherlords I adventure

- **Faster computer turns.** The computer players' turns on the map are about two to three times faster (a day of enemy turns took 3–4 seconds instead of 6–11 in our tests), with the same moves.
- **Battle swords.** A hero of yours stopped by a hostile guard zone shows the original's blinking crossed swords above it until the day ends.
- A player whose castle is destroyed loses the blazons on all of its buildings, as in the original.
- **Try again** in a map battle decides again who moves first, as a new battle would: the home terrain when it favours one side, otherwise a fresh coin flip. The same goes for practice and Duel mode rounds, and for Try again in older Expedition runs.

### Puzzles and battles

- **Random puzzles version 6.** A Master challenge is now rejected when the obvious first turn, as the original opponent's Easy setting would play it, still wins. About three Master codes in five used to allow that. The One Still Loyal and A Second Wind no longer appear at Master, since the obvious play won all of them; they remain at lower tiers. Codes now start with `ELP6`; `ELP5` codes need the 0.21.0 build.
- **Puzzle opponent.** When the opponent in a puzzle can kill your hero within its own turn, it now does, instead of playing the first line it found, often an attack too small to finish a hero left at a few points.
- **Spell effects follow their creature.** Enchantments, buffs, curses, ability cues and hits on a creature's body now move with the figure, instead of staying at the spot where it stood when the spell was cast. Deaths, summons, plane crossings, Exile and effects that fill an area stay where they started.

### Interface and graphics

- **Path tracing on adventure maps** traces only the ground the camera sees and a margin around it, and skips re-reading figures that have not changed, so large or fully revealed maps run much faster with it.
- The About page in Options credits the project with a clickable link to its GitHub page, and the web wiki's header links to the project page.
- README screenshots of an Etherlords II adventure map, a battle and Autochess.

## 0.21.0

### New

- **Ether Expedition expansion (Etherlords II).** The Expedition is now a longer roguelike deck-building run. New runs use rules version 15: three acts of eight rooms on shuffled, seed-dependent routes, a starting relic choice, and **Standard** or **Veteran** difficulty. Runs from earlier versions resume under their own rules, and Retry keeps the finished run's rules, seed and difficulty.
  - **Study paths.** Each faction has three themed paths (for example Ash Raiders, Living Swarm, Sky Patrol, Scrap Custodians), or take *The Open Road* for 10 extra starting gold. A path steers one reward slot and one merchant slot toward its theme; the Crossroads Archive lets you change it later.
  - **Two-page reserve.** Keep situational spells outside the active book and swap them in for free at camp and in the Last Haven.
  - **Opening rehearsal.** Prepare one spell so it is always among your five opening cards, at camp, at the Shrine of Knowledge or in the Last Haven. It can be set aside and prepared again for free.
  - **Artifact projects.** The Artifact Constructor offers unfinished artifacts built from original Etherlords II spells. Assemble one at a camp or in the Last Haven and recharge it at camps and merchants. Elites can also reward a finished artifact.
  - **Guardian rewards.** The first two guardians offer two faction combat powers (ten in all, such as Burnout, Ether Feeding, Hostile Ambience, Second Birth and Energy Barrier) and one keystone (Blood Crown, Living Heart, Prismatic Quill, Wayfarer's Compass). Powers can be prepared or set aside before a duel.
  - **Elite profiles.** Before an elite fight, choose Standard, Overcharged (+1 level, less life) or, from Act II, Fortified (−1 level, more life). The last two pay 10 extra gold.
  - **Twelve passive relics**, merchants with spells, relics, healing, removal, provisions and recharges, and **nineteen encounter types**, including the Lost Courier, Bounty Board, Runesmith's Forge, Resonant Anvil, Abandoned Library, Sealed Vault and Relic Broker. Each act shuffles its events so none repeats.
  - **The Last Haven.** Every route ends at a final shop before White Lord, where you can see the guardian before you fight. If your book has no answer to enchantments, the Haven stocks your faction's.
  - **Thirteen opponent plans**, such as bee swarms, venom, night hunters, spirit recursion and toxins, change a few cards in ordinary opponents' books. Scouting names the plan and suggests a counter. Guardians and scripted fights keep their original decks.
  - **Fair checkpoints.** From rules version 10 an active duel can only be resumed or surrendered; restarting it to reroll draws is disabled. Saved duels keep their exact random state, and a failed save pauses the run with **Retry Save** instead of losing progress.
  - Receipts after each decision show the exact gold, life, page and relic changes, and the route, camp and Spellbook panels have been reorganised so reachable rooms and free actions come first.
- **Random puzzle challenges.** **Puzzles → Random challenge** generates and proves a fresh tactical puzzle in either game at Medium, Hard, Expert or Master difficulty. Each tier needs at least one to four of your spells or abilities to force the win, and Master always needs a second own turn. Share or replay a puzzle with its code (for example `ELP5:el1:5:12345`). Hints come in three steps, and **Tactical hint** checks your current position and suggests one proven next move. Generated attempts don't change your Collection progress. The built-in solver now also proves puzzles that discard a whole hand (Malison, Amnesia).
- **Etherlords II card balance in the first game.** A new option under Options → Interface → Gameplay (off by default, needs Etherlords II installed) plays every Etherlords I card that Etherlords II also has with Etherlords II's 1.03 values, descriptions and card rules: 284 cards, including about 45 rule differences such as Healing, Firestorm, Ban and Ethereal Chain. The computer opponent plans with the same rules. Battles keep the balance they started with, puzzles always use the original balance, and online games only connect players with the same setting.
- **Cut content in the wiki.** New pages describe what was cut from Etherlords and Etherlords II: unused creatures, buildings, heroes and objects with rendered pictures, the unfinished *Intrusion* campaign, and nine cut missions (Balance of Terror, Dragon Lake, Evil Dale, First Strike, Ice Trap, Savage Desert, Snowflake Maze, Synthets' Menace and Three Lakes Valley).
- **Artifact and Rebirth counters.** In Etherlords II duels, the hero tooltip shows how many artifact uses are left beside Artificer or Expert Artificer, and whether Rebirth has been used.

### Etherlords I random maps

- **Version 13 maps reworked to look like the stock missions.** Cliffs, forests and rock cover about half the land in rounded blocks with a maze of two-to-four-tile lanes, long walls and dead ends. Roads follow the lanes as one-tile paths blended into the ground and break into 10–30 separate pieces linking nearby sites. Woods close in around castles except at the gate, and sites face their lane. A 0.20.0 setup code for a version 13 map now gives the reworked map.
- Every map of every preset and size now generates; small islands that used to fail with "try a larger map" now fit their gem mine. Shops of the same kind stock different goods and skip basic cantrips, heroes from generic templates get a name and a specialty, the minimap shows water in blue, and battles at sea use the Etherlords II ship arena when Etherlords II is installed.

### Battles

- **Etherlords II battle flow.** Creatures finish lying down before the next phase, and a creature woken mid-animation gets up with its own clip. Space during a fight settles all remaining attacks at once with their hit and death sounds, as in the original. It never cuts spell, attack or death sounds or a falling hero's death, and it ends the winner's victory clip while the fanfare plays on. Hide movement drops the lie-down and get-up clips, and hiding casting animations also hides the caster's voice. [#237](https://github.com/TheWWWorm/Demiurges/issues/237) · [#244](https://github.com/TheWWWorm/Demiurges/issues/244)
- **Etherlords I battle display.** A creature's tooltip shows its printed card, without live stats or enchantments, as in the original. With battle cast icons on, ether disturbance and specialization triggers also appear in the top-left icons, and those icons clear when the other side starts acting. The numbers over battle figures no longer sit on a dark square in either game. [#254](https://github.com/TheWWWorm/Demiurges/issues/254) · [#256](https://github.com/TheWWWorm/Demiurges/issues/256) · [#257](https://github.com/TheWWWorm/Demiurges/issues/257) · [#258](https://github.com/TheWWWorm/Demiurges/issues/258)
- **Enfeeblement in Etherlords I** shows the curse landing when cast, as in the original, instead of the effect of its removal. [#265](https://github.com/TheWWWorm/Demiurges/issues/265)
- **Fungi.** Fungus Immortality is announced only when it actually saves a fingus (all three of its rolls succeed). A fingus that spits dies as the spit leaves it, and its target is hit when the spit lands, as in the originals. [#260](https://github.com/TheWWWorm/Demiurges/issues/260) · [#261](https://github.com/TheWWWorm/Demiurges/issues/261)
- **Try again** in campaign, mission and map battles of both games deals new opening hands and draws. [#263](https://github.com/TheWWWorm/Demiurges/issues/263)
- **Smarter computer players.** They no longer put a buff meant for their own creatures on yours, or a curse on their own. They also stop sending a lone creature into ready blockers when the duel is already won without it, or lost whatever they do. In self-play these pointless attacks fell from 18 to 8 in Etherlords II and from 5 to 4 in Etherlords I, with no wins missed.

### Interface, maps and graphics

- **Etherlords I saves and castles.** Save and load lists mark the races playing on each saved map, as the original does. Each new start of a mission or campaign chapter recruits different castle heroes; a loaded save keeps its own. [#255](https://github.com/TheWWWorm/Demiurges/issues/255) · [#259](https://github.com/TheWWWorm/Demiurges/issues/259)
- **Enter** (and keypad Enter) presses the visible check (OK) button in both games, as a click would, unless Enter already does something there. This includes the hero name field on the Etherlords I campaign selection. [#264](https://github.com/TheWWWorm/Demiurges/issues/264)
- **Wiki models.** Creature and hero models are framed by their own meshes, so their sizes are consistent (no more tiny Orc Shaman or giant Gibberling) and they stay inside the frame at any zoom or angle. [#262](https://github.com/TheWWWorm/Demiurges/issues/262)
- The ether plane gate under the columns nearest the camera hides with them instead of blocking the view.
- The orc shaman is no longer overly bright, and his hood still shows no dark patch. Helmets, shoulder plates and other one-sided armour shine as metal again instead of looking matte. [#223](https://github.com/TheWWWorm/Demiurges/issues/223)
- The world AI help and the Arena pause notice are translated into Russian.

## 0.20.0

- **Etherlords I random maps.** Generator version 13 follows a survey of the 37 original missions: level ground, forests and rock masses covering about a third of the land with narrow walkable veins, roads that reuse earlier ones instead of looping, and creature strength rising with walking distance from the nearest castle. Roaming neutral creatures defend sites and passages, prizes on frontiers are guarded, climate borders follow natural lines, and sites sealed behind diagonal gaps in dense woods are opened. Naval seeds that took minutes now generate in seconds. Existing generated saves and setup codes keep their original rules.
- **Crucible puzzles.** Ten new Expert puzzles, five for each game, built on resource arithmetic, sacrifices, graveyard choices and precise defence within one to three own turns. Search **Crucible** or **Горнило** under Puzzles → Expert.
- **Large adventure maps run faster.** Off-screen figures skip their per-frame poses and the HUD keeps cached object lists; an eight-player map with everything revealed runs several times faster.
- **Battles on phones.** A battle panel just over 800 wide is drawn at exactly 800, or the phase caption moves into the free strip, so no empty stub is left. Hints expire after five seconds, a tap on open ground clears the inspected creature, and the touch bar has a Menu button for Surrender, Save and Load. Fixed an Android crash when a looping battle sound reached its end.
- **Figures.** Inner linings and back-to-back sheets no longer show dark patches, and the orc shaman's hood and staff skull look closer to the original. [#223](https://github.com/TheWWWorm/Demiurges/issues/223)
- **Etherlords II battle display.** Grass Snake's +1/+1 growth shows its sword, shield and rune effects again (and Lake Snake's -1/-1 mark its matching ones). The top-left notice icons list the opponent's used artifacts as their spell's icon with the card tooltip; as in the original, only the opponent's casts, abilities and artifacts appear there, while ether disturbance and specializations show for both sides. The stat and health numbers over figures lost the dark plate added in 0.19.0, and Pale spell-jammers such as the Pale Avenger no longer show the unused "Spell silencing" icon. [#241](https://github.com/TheWWWorm/Demiurges/issues/241) · [#243](https://github.com/TheWWWorm/Demiurges/issues/243) · [#251](https://github.com/TheWWWorm/Demiurges/issues/251) · [#252](https://github.com/TheWWWorm/Demiurges/issues/252)
- **Etherlords II duel deck editor.** Cards move by click to pick up and click to place, as in the original: a reserve card clicked onto a full deck swaps with that card, a card clicked onto the available spells leaves the deck or reserve, and right click puts the carried card back. Dragging still works. [#242](https://github.com/TheWWWorm/Demiurges/issues/242)
- **Etherlords II adventure.** After a battle followed by a dialogue, the gained level is chosen first. Saving no longer flashes the main menu. Guarded tunnels open the battle offer directly with the hero inside the tunnel, so the ether dome sits on the tunnel mouth. The trapped hero's line in the first Synthet chapter is voiced again, scripted camera moves wait for scripted battles (Diamanda and the wall), and the specialization hint appears only with the first specialization learned in a playthrough. [#238](https://github.com/TheWWWorm/Demiurges/issues/238) · [#239](https://github.com/TheWWWorm/Demiurges/issues/239) · [#247](https://github.com/TheWWWorm/Demiurges/issues/247) · [#248](https://github.com/TheWWWorm/Demiurges/issues/248) · [#249](https://github.com/TheWWWorm/Demiurges/issues/249) · [#253](https://github.com/TheWWWorm/Demiurges/issues/253)
- **Etherlords II tooltips and sounds.** Global effect icons and the whole hero panel, including experience, show styled tooltips on hover or right click. Map objects outside an open dialogue, message box or loot box keep their tooltips, and spells and artifacts in reward boxes show theirs. Choosing a skill on level-up plays the original click. [#240](https://github.com/TheWWWorm/Demiurges/issues/240) · [#245](https://github.com/TheWWWorm/Demiurges/issues/245) · [#246](https://github.com/TheWWWorm/Demiurges/issues/246) · [#250](https://github.com/TheWWWorm/Demiurges/issues/250)

## 0.19.0

- **Etherlords I random missions.** Generate seeded worlds with eight layouts and eleven presets. Naval worlds add harbors, sailing for human and computer heroes, naval encounters, and saves at sea. Explore raised ridges, branching trails, outlying islands, shops, springs, mentors, and lairs. Every reachable land tile on a fresh map is within a day of a pickup, site, or fight for the slowest starting hero. Existing generated saves and setup codes retain their original generation rules.
- **Etherlords II Draft Arena.** Pick a hero from full-body 3D previews, draft a 16-card spellbook, and face new bot decks on the way to twelve wins or three losses. Choose single-faction or mixed cards and a shared level of 1–13. Drafts and runs resume from their own save slot.
- **Graphics Presentation V4.** Updated terrain, water, fog, shadows, and effects. Reduced redundant pose, mesh, and HUD work. Desktop builds prepare animated Etherlords II dialogue meshes during the camera approach.
- **Etherlords I map AI.** Neutral monster duels are opt-in. With the option enabled, heroes prioritize discovered objectives and weigh experience and exploration when choosing fights. Ordinary field monsters have less health, and the easiest difficulty opens routes around early resource guards.
- **Duel AI.** When losing defence lines tie, the AI favors the line that preserves more hero health through the current combat. The Aftershock solution remains valid.
- **Etherlords I reports.** New missions center on the local castle, and hero route markers disappear as the hero walks. [#220](https://github.com/TheWWWorm/Demiurges/issues/220) · [#221](https://github.com/TheWWWorm/Demiurges/issues/221)
- **Etherlords II adventure reports.** Fixed dialogue rewards and facing, alert text, experience and level-up presentation, reserve sorting, the Russian Alpha-100F name, resource pickups, ether node effects, and smoke shadows. [#215](https://github.com/TheWWWorm/Demiurges/issues/215) · [#216](https://github.com/TheWWWorm/Demiurges/issues/216) · [#218](https://github.com/TheWWWorm/Demiurges/issues/218) · [#222](https://github.com/TheWWWorm/Demiurges/issues/222) · [#224](https://github.com/TheWWWorm/Demiurges/issues/224) · [#226](https://github.com/TheWWWorm/Demiurges/issues/226) · [#229](https://github.com/TheWWWorm/Demiurges/issues/229) · [#231](https://github.com/TheWWWorm/Demiurges/issues/231) · [#233](https://github.com/TheWWWorm/Demiurges/issues/233) · [#234](https://github.com/TheWWWorm/Demiurges/issues/234)
- **Etherlords II combat reports.** Fixed creature tooltips and enchantment lists, reflected Ether Trade playback, venom and dispel cues, scripted arena framing, played-card icons, pre-battle typography, and creature stats in the Pale Plane. [#202](https://github.com/TheWWWorm/Demiurges/issues/202) · [#217](https://github.com/TheWWWorm/Demiurges/issues/217) · [#219](https://github.com/TheWWWorm/Demiurges/issues/219) · [#225](https://github.com/TheWWWorm/Demiurges/issues/225) · [#227](https://github.com/TheWWWorm/Demiurges/issues/227) · [#228](https://github.com/TheWWWorm/Demiurges/issues/228) · [#230](https://github.com/TheWWWorm/Demiurges/issues/230) · [#232](https://github.com/TheWWWorm/Demiurges/issues/232)

## 0.18.5

- **Try again** after surrendering a local duel rerolls the opening hand and random outcomes.
- Drag cards between the spellbook, reserve, and shop lists, including out of the reserve in the duel editor. ([#203](https://github.com/TheWWWorm/Demiurges/issues/203))
- Creature abilities are enabled when they have a legal target, sufficient ether, and room to summon or revive a creature as required. ([#204](https://github.com/TheWWWorm/Demiurges/issues/204))
- Combat draws, creature marks, and poses advance with the battle playback. Ending a phase during a cast preserves the order of the fight, the summon, and the next turn. ([#205](https://github.com/TheWWWorm/Demiurges/issues/205))
- Etherlords II starts timed mission commands after the opening fade. Post-battle level and loot animations play before the reports, with 300 ms between dialogs. Enter and Space confirm both reward reports and warding-stone notices. ([#206](https://github.com/TheWWWorm/Demiurges/issues/206), [#207](https://github.com/TheWWWorm/Demiurges/issues/207), [#214](https://github.com/TheWWWorm/Demiurges/issues/214))
- Etherlords II save and load lists show race badges, including on older saves. Global buff icons play their original flip animation, and gates stay visible in their open pose. ([#208](https://github.com/TheWWWorm/Demiurges/issues/208), [#209](https://github.com/TheWWWorm/Demiurges/issues/209), [#210](https://github.com/TheWWWorm/Demiurges/issues/210))
- Etherlords II Pale summons appear in their sleeping pose. Ether disturbance, creature abilities, and specializations show their original battle notice icons. The Musician turns to face the hero and animates during dialogue. ([#211](https://github.com/TheWWWorm/Demiurges/issues/211), [#212](https://github.com/TheWWWorm/Demiurges/issues/212), [#213](https://github.com/TheWWWorm/Demiurges/issues/213))

## 0.18.4

- New Etherlords campaigns and single scenarios start with **AI fights neutral monsters** checked beside the difficulty controls. Computer heroes forecast and play the fight in Living world. Clear the box for the original automatic wins. Existing saves keep their choice.
- Computer heroes replan blocked orders, look for safer approaches and better spells, and can receive orders on the turn they are recruited.
- Smart duel AI can pass instead of wasting a cast. Autochess previews shop odds, has fairer neutral rounds, and makes tribal bonuses useful in mixed armies.
- Global buff icons use framed tooltips on hover and right-click. Automatic close-ups clear foreground scenery, including in Vitals City. ([#200](https://github.com/TheWWWorm/Demiurges/issues/200), [#201](https://github.com/TheWWWorm/Demiurges/issues/201))
- Cast logs distinguish both sides and respect the selected log mode. Etherlords hides enemy routes and banners in fog, adds card descriptions to shop upgrades, and refreshes solo skill offers. (Issues #192–#198)
- Fixed metallic blotches on the Vital sorceress, kept hero portraits aboard ships, and added Back to the campaign mission screen. Fresh settings use borderless fullscreen.
- Null Cycle maps skip pose updates for fog-hidden figures, load authored artifact spells, and can jump the camera while paused.

## 0.18.3

- Fixed a crash when confirming a campaign autosave load with the keyboard from inside a mission.
- A creature selected before Defence can block before, during and after the phase banner without being selected again. The targeting cursor follows the same readiness checks as clicks.
- Startup and menu preview battles create no music, ambience or round-opening sound players. Real battles keep their normal audio.
- First-game shops show affordable prices in green and resource names on hover. Empty background tooltips are suppressed. ([#182](https://github.com/TheWWWorm/Demiurges/issues/182), [#185](https://github.com/TheWWWorm/Demiurges/issues/185), [#186](https://github.com/TheWWWorm/Demiurges/issues/186))
- Component portals can buy or return one pending rune for every spellbook copy at once, respecting cantrips and rune capacity. ([#184](https://github.com/TheWWWorm/Demiurges/issues/184))
- Etherlords II uses the original lord death effects for the player's main hero. Computer heroes and neutral creatures keep their death animations without the ether burst. ([#183](https://github.com/TheWWWorm/Demiurges/issues/183))
- Campaign transitions present the newly unlocked campaign's card. White starts with its interlude before showing the first mission's map. ([#187](https://github.com/TheWWWorm/Demiurges/issues/187), [#189](https://github.com/TheWWWorm/Demiurges/issues/189))
- Kinet missions on shared maps finish their opening setup before revealing the hero and camera. ([#188](https://github.com/TheWWWorm/Demiurges/issues/188))
- The interlude keeps the White Lord's small scripted sight radius, shows the four sacrificed heroes' bodies, advances without a victory screen, and clears terrain and scenery together at scripted fog cuts. ([#191](https://github.com/TheWWWorm/Demiurges/issues/191))
- Scrolling the hand leaves the battle camera still, including at either end of the card list. ([#190](https://github.com/TheWWWorm/Demiurges/issues/190))

## 0.18.2

- Starting sharper-art preparation from the startup prompt enables icons, interface art and 3D textures and prepares them together for both installed games.
- Players who prepared icons and interface art with the old startup prompt are offered the missing 3D textures. Existing prepared art is reused.
- Black Forest, Black Tombs and Lost City have low ground fog that responds to moving creatures.
- Etherlords II's adventure pause menu has a Remake menu button for opening Campaigns and Options. F11 opens the Remake menu from the map and in local battles.
- Unwritten Rules and Battlecraft add 60 puzzles, 30 per game, for 165 in all. The Briefing shows live spellbook and artifact reserves for studies that depend on them.
- Etherlords II pans the adventure camera at the screen edges. Hold Ctrl at an edge to turn or tilt it.
- Etherlords II accepts ground orders into unexplored fog and approaches enemies blocking the only route. Fog refreshes respect a moving figure's rendered position. ([#173](https://github.com/TheWWWorm/Demiurges/issues/173), [#178](https://github.com/TheWWWorm/Demiurges/issues/178))
- Etherlords II displays recurring hero enchantment icons, skips front-line movement with Space, and skips phase waits with banners disabled. The winner's caption wraps inside the phase oval. ([#174](https://github.com/TheWWWorm/Demiurges/issues/174), [#179](https://github.com/TheWWWorm/Demiurges/issues/179), [#181](https://github.com/TheWWWorm/Demiurges/issues/181))
- Etherlords II missions fade in from black. Dialogue waits for the camera to reach the speaker. Escape keeps the level-up choice open, and its labels use the original font sizes. ([#175](https://github.com/TheWWWorm/Demiurges/issues/175), [#176](https://github.com/TheWWWorm/Demiurges/issues/176), [#180](https://github.com/TheWWWorm/Demiurges/issues/180))
- The Etherlords II widescreen frame uses the intact gargoyles from the original menu. ([#177](https://github.com/TheWWWorm/Demiurges/issues/177))
- Windows borderless fullscreen restores the game window to its monitor after an unexpected move or resize.
- Sharper interface blends the Duel panel tile joins and uses the original fill behind the first game's reward popup.

## 0.18.1

- Duel spells and abilities can be aimed while the previous cast is still showing. The battle plays the queued casts before showing the next phase.
- The surrender dialog offers **Try again** in local battles that can be restarted from their opening state. Its bronze restart arrow uses the same metal button artwork as OK and Cancel.
- Fixed sharper-art seams on the Etherlords II campaign panels and battle menu. The main menu and result screens fit the full artwork at 16:10 without stretching.
- Etherlords II fades newly revealed figures in, updates fog corners only where visibility changed, and animates collected resource piles out of the map.
- Etherlords II reduces fog, HUD and scenery work while walking. Picking up a resource pile updates only its map tiles. Path tracing skips buffer readbacks for unchanged map batches.
- Adventure characters keep their facing when their model changes and respond to scripted rotations in both games.
- Save thumbnails render offscreen, so Quick Save and end-turn autosaves keep the adventure HUD visible.
- The Etherlords spellbook's return arrow can put an advanced spell back over the restored cantrip. Dragging equipped spells onto another slot reorders the book in spell menus and deck editors, with runes and underlying cantrips kept with the spell.
- The battle log (L) records damage, deaths, healing, hand changes, enchantments and other outcomes, with the triggering spell when known. It names the spell a dying Bat made you discard.
- Renderer restarts pass the selected graphics SDK owner explicitly. Exported reports include SDK activation and presentation status.
- Sharper-art preparation retries failed sheets, checks saved files before reporting completion, and offers Retry for missing sheets.
- Path Tracing refreshes its texture cache when sharper 3D textures are applied. The in-game wiki renders its live previews at up to twice their display resolution, and the website uses higher-resolution creature, hero and map-object images.
- Etherlords II no longer pauses play with a popup when a resource site runs out ([#161](https://github.com/TheWWWorm/Demiurges/issues/161)).

## 0.18.0

- **Sharper textures** (Options › Display) prepares 2× textures for opaque creature and hero skins and battle scenery at any screen size. Preparation uses Vulkan on supported Windows PCs and automatically falls back to the CPU.
- Path Tracing keeps thin metal wings, including Gamma-200F Tricker's, from flashing black as they move. Held menu buttons keep a smooth face with sharper interface art enabled.
- The Etherlords II main-menu frame keeps its gargoyles correctly proportioned at aspect ratios between 4:3 and 16:9 ([#154](https://github.com/TheWWWorm/Demiurges/issues/154)).
- Smarter duel AI avoids harmful spells on its own side unless the play gives a clear advantage.
- The native duel search uses a larger stack on Android, Linux, and macOS. This fixes an Android crash when the opponent starts thinking ([#156](https://github.com/TheWWWorm/Demiurges/issues/156)).
- Creatures killed while moving into position now play their death animation and leave the field ([#162](https://github.com/TheWWWorm/Demiurges/issues/162)). Orc Guards join the attack when an Orc Warrior makes them Aggressive ([#166](https://github.com/TheWWWorm/Demiurges/issues/166)).
- The battle panel fills narrow gaps between the spell rail and the phase caption ([#164](https://github.com/TheWWWorm/Demiurges/issues/164)). Tooltip frames fit their text more closely ([#135](https://github.com/TheWWWorm/Demiurges/issues/135)).
- Etherlords I restores the basic spells beneath advanced spells in older saves. Thaerid, the hero freed in the first Chaot mission, also starts with basic spells beneath his Orc spellbook ([#167](https://github.com/TheWWWorm/Demiurges/issues/167)).
- Etherlords I keeps the camera on the chosen destination when plotting a route ([#170](https://github.com/TheWWWorm/Demiurges/issues/170)). During free movement, right-clicking stops the hero on the next tile ([#171](https://github.com/TheWWWorm/Demiurges/issues/171)).
- Etherlords I lets you inspect a hero from the global spell prompt. Closing the prompt keeps the prepared spell ([#169](https://github.com/TheWWWorm/Demiurges/issues/169)).
- Etherlords I map tooltips fit their text ([#168](https://github.com/TheWWWorm/Demiurges/issues/168)). Right-clicking an artifact in the hero screen shows its tooltip ([#172](https://github.com/TheWWWorm/Demiurges/issues/172)). Pre-battle text uses the second game's colors and sizes ([#134](https://github.com/TheWWWorm/Demiurges/issues/134)).
- Etherlords II inventory shows each artifact's remaining charges ([#160](https://github.com/TheWWWorm/Demiurges/issues/160)). The inventory and level-up screens show skill rank badges and tooltips, and level-up offers show each rank once ([#158](https://github.com/TheWWWorm/Demiurges/issues/158)).
- Etherlords II adventure-map clicks act on the figure shown by the cursor, and unusable buildings show the cancel cursor ([#155](https://github.com/TheWWWorm/Demiurges/issues/155)). Attacked heroes and creatures turn to face their attacker ([#165](https://github.com/TheWWWorm/Demiurges/issues/165)). NPCs animate during their map battles ([#163](https://github.com/TheWWWorm/Demiurges/issues/163)).
- The Etherlords II campaign map shows town and landmark tooltips and supports right-clicking the buttons for help ([#153](https://github.com/TheWWWorm/Demiurges/issues/153)). The teleport altar plays its column of light again ([#157](https://github.com/TheWWWorm/Demiurges/issues/157)). A specialization notification waits for its animation to finish ([#159](https://github.com/TheWWWorm/Demiurges/issues/159)).

## 0.17.1

- Options: the sharper-art preparation status wraps below its buttons so Display controls stay visible. Long setting and hotkey labels also wrap, keeping controls visible in both games.
- Windows: the Ray Reconstruction shader compiles with either Windows or Unix source line endings.

## 0.17.0

- **Smarter duel AI:** the native search models more of both games' combat rules, including all 57 specialisation codes and more effects that return cards to hand. It reads both hands and forecasts draws. It treats forced wins as uncertain when scripted battle actions could change the outcome. Smarter also powers auto battle at that level, including with book spells disabled, and uses a 5-second desktop search budget (2.5 seconds on handhelds).
- Etherlords: Ethereal Attack now adds 1, 3 or 5 to the castle damage its hero deals, and a castle defender with Counterstrike that wins an ethereal battle deals 2, 4 or 6 damage to the attacker's castle, as their texts promise (the original applied neither). The computer players now learn them too ([#152](https://github.com/TheWWWorm/Demiurges/issues/152)).
- Etherlords II: artifact recipe 1 keeps its "one and only one Pteros" rule: summoning a second Pteros or Reinforced Pteros in the battle gives neither the Wand of Purify nor the Rod of Pteroses. Its text promised this, but the original never checked it.
- Etherlords: the 23 global spells that did nothing in the original now do what their texts say. The castle shields absorb damage, the restoration spells speed up castle regeneration and Decay stops it, Erosion and Shock Resonance add damage, and Ether Calm calls off ethereal attacks. The hero enchantments reward an attacker or defender that wins an ethereal battle. Disenchant, Disjunction and Spell Blast dispel rival spells (a spell's protection now resists them), Visions shows what rivals are creating, Ether Leak raises the target's spell costs, and Terminal Discharge trades half your castle's energy for damage. Computer players use the shields, the restoration spells, Decay, Erosion, Terminal Discharge, Disenchant and Disjunction.
- Etherlords: Boon of Nature repairs your allies' castles too, as its text says.
- Etherlords II: the English Wand of Hunger recipe has its own text instead of repeating the Wand of Curses one, and the recipe texts call the Wand of Hunger and the Rod of Venom by their real names.
- Duel AI and World AI now belong to each campaign and single scenario: they are saved with the game and carried to the next chapter. On the lowest difficulty a new game starts with the original duel opponent and the original map players (other difficulties start with the Options choices); changing the difficulty when starting a game resets both dropdowns, and they can still be changed before you begin. Existing saves on the lowest difficulty switch to the original computer players. Changing them in Options during a game changes that game's choice at once; standalone duels, puzzles and network games keep the Options choices.
- The AI dropdowns under the campaign and scenario screens keep their arrow off the border.
- Smoke, gas, mist and water spray cast soft, partial shadows on the map and in battles when Shadows is on (a remake addition; the originals drew effects without shadows). Fire, magic glows and weather still cast none.
- Etherlords II maps: volcanoes smoke, springs pour water, dungeon caves glow, ash volcanoes trail drifting ash and the ship carries its effect, as in the original; map object effects out of view are no longer drawn, which keeps big maps fast.
- Etherlords battles: the ATTACK, DEFENCE and ENEMY TURN banners no longer show a dark vertical line where their two halves meet.
- Sharper icons and interface (Options › Display): both games' icons, panels, frames and buttons can be enlarged once on your device by a small AI model (Real-ESRGAN realesr-general-x4v3) in a "Preparing sharper art" step. It asks first with the time and disk needed, shows a progress bar, can be cancelled and resumed, and never runs during play. The art keeps its size and layout, only with more pixels, on screens larger than 1440 × 900 (about 620 MB for both games at 3×). Not in the browser.
- Battles with many enchantments: tooltips group copies of one enchantment into a single line with their count ("Dispersion ×12: …") instead of filling the screen, the battle panel no longer slows down with each extra enchantment on a selected hero, and many copies of one enchantment reacting together no longer start a dozen identical effects at once.
- Battle: dragging with the right mouse button always turns the camera again, also with the automatic camera on. **Automatic camera keeps the view** (Options, off by default) brings back the 0.16.0 behaviour, where with the automatic camera on only it and its F1–F4 views move the camera ([#117](https://github.com/TheWWWorm/Demiurges/issues/117)).
- Etherlords II: the campaign lords grow into their grander looks at levels 4, 8 and 12 as in the original (Diamanda has a fourth), on the map, in battle and in their portraits.
- Etherlords II: a hero that has learned a specialization can also go without one, as in the original: the specialization list on the inventory screen and in the skills window (K) starts with "No specialization".
- **Puzzles: Curiosities.** 48 new studies (23 for Etherlords, 25 for Etherlords II) in three sets, Curiosities, Paradoxes and Crossroads, with English and Russian text and three hints each, for 105 in all. Search **Curiosities** (**Курьёзы**), **Paradoxes** (**Парадоксы**) or **Crossroads** (**Развилки**) in the puzzle list. Existing puzzles and their records are unchanged.
- Online, strategic game (Etherlords I) by room code: the relay no longer drops the strategic game's messages, so these games get past the handshake.
- Etherlords II network duels: the turn clock of the guest's phase stops while the guest is away and resumes with the time that was left when they rejoin, so the phase no longer ends as soon as they are back.
- Online autochess: a player who concedes during a battle stays out of the tournament instead of coming back with the health they had before it; a player who concedes between battles takes the lowest open place at once. Joining gives up after the connection time if the host never answers, and a player returning during a battle is told to wait for it to end.
- Autochess: a save made during a battle can no longer leave the shared pool with more copies handed out than exist; creatures of a company that falls in a battle return to the pool when the round is settled. In battle, a creature is killed only once when one hit sets off more damage (Rod of Reflection with a Walking Horror), so Hoppers rise after the right number of deaths; a creature revived by its item after a lethal poison tick no longer dies again of the same poison; a blow already under way no longer lands on a creature that has just changed sides under the Ring of Command.
- Importing the GOG installer, a data pack or a custom map archive can no longer write files outside the game's or map's folder; an installer naming such a file is refused. An imported copy of the game whose archives are empty or damaged no longer replaces the working copy. A custom map archive that fails to import partway (for example on a full disk) leaves the previous copy of the map whole, and a re-import replaces the map's folder whole.
- Damaged texture headers are refused instead of being decoded with undefined results.
- When path tracing cannot set itself up on the GPU, the scene keeps its normal shadows and anti-aliasing, and tracing turns itself off with a message.
- Saves made while a script message box was open, or after a mission script cleared its command queue during a scripted move, load again (they were refused with "The active command is missing"), and loading such a save no longer skips the script's next command.
- Etherlords: a hero dismissed or killed inside a training camp no longer makes the saved game unloadable ("Invalid saved lair creature"), and a resurrected hero is set back on the map. Turning the map camera for a long time no longer makes the save unloadable; older saves with a large camera angle load again.
- Etherlords II: mission scripts run at the same 15 steps per second at any frame rate, and a guard stops the hero on the first tile of its area however long a frame takes, as in the original. A scripted walk to an object that a script moved meanwhile no longer starts a battle or use from far away; as in the original, nothing is used.
- Etherlords: a reserve spell can be dropped onto an occupied spellbook slot, so a full book of cantrips can take a spell again; the cantrip waits under it, and a spell it replaces goes to the reserve with its runes.
- Mission scripts no longer keep every temporary table in memory, and script built-ins with huge lengths stop on the script time limit instead of stalling the game.
- **Smarter computer players, Etherlords map:** a hero standing by its castle no longer counts as guarding it; computer players send a hero to meet a raider in time and reconsider when the same raider becomes more dangerous. Heroes no longer take battles they are all but sure to lose, including fights forced by a fortified enemy on the way, and rate fights against fortified heroes with the guard striking first. A siege partner far away no longer makes a hopeless siege look worthwhile, no two heroes hold the same objective, and a hero whose choices were taken by others looks further instead of idling. An emergency repair finished during the day is cast at once, ether that would save the castle from tonight's assault is not spent on attacks, and a global spell nearly finished is no longer cancelled because of upkeep that will be dropped anyway. No Concentration, Regeneration, Luck or Suppression spells for a hero whose skill already gives the same, no summons when the castle front is blocked, and fewer trips to portals and shops that cannot be paid for. Extra heroes are hired only when no summoning spell is within reach.
- Living world: each computer player's temperament stays the same for the whole game, also after loading. Saved games keep the computer's field commander, so its shopping budget no longer changes after loading.
- With the battle-estimate option on, both sides win as often as the estimate says (the first side was slightly favoured). With free movement, a computer hero that picks up an artifact goes on with its remaining movement the same day.

## 0.16.0

- Battle: the Wall of Unreality's suggestion can be bought more than once a round, as long as there is ether ([#130](https://github.com/TheWWWorm/Demiurges/issues/130)).
- **Smarter computer players, Etherlords map:** computer players no longer forget an enemy castle or mine when the hero sent there dies, use a Teacher or Master with every hero, give up tasks they cannot finish, walk the routes they planned, ignore enemies they cannot see and never aim a meteor at their own castle. Heroes are matched to tasks together, look a few steps ahead (clearing a guard first when it opens sites behind it), and come home only when a castle would fall.
- **Living world** (Options, off by default; Etherlords single player with smarter computer players): idle computer heroes patrol their lands, raid weakly held sites, escort weaker heroes to sieges and go back for runes, and each computer player has its own temperament. Story heroes and neutral creatures act as before.
- Options: the computer players' strength is chosen in two lists instead of one switch, **Duel AI** (Easy, Original, Smarter; Easy is the original opponent settling on its first idea) and **World AI** (Original, Smarter, Living world), also where a campaign's difficulty is chosen. Settings made with the former switch carry over.
- Etherlords: a fort's garrison guards three tiles around the fort, as the game describes, instead of two ([#97](https://github.com/TheWWWorm/Demiurges/issues/97)).
- Etherlords II hot seat and matches against the computer: between rounds each player can swap a reserve spell into the deck, and the next round deals the new deck ([#77](https://github.com/TheWWWorm/Demiurges/issues/77)).
- Custom maps: declining a battle steps the hero back out of the guard zone, so the next step no longer starts the same battle again ([#61](https://github.com/TheWWWorm/Demiurges/issues/61)).
- Old `.prs` decks load in any encoding and layout, also from the game's Duel folder ([#116](https://github.com/TheWWWorm/Demiurges/issues/116)).
- Battle: with the automatic camera on, the right mouse button no longer turns the camera ([#117](https://github.com/TheWWWorm/Demiurges/issues/117)); a monster fighting as the opposing hero wears all its textures, such as the Aviak Assassin ([#118](https://github.com/TheWWWorm/Demiurges/issues/118)); the Spellshifter's, Spellweaver's and Spell Eater's abilities are offered only when there is an enchantment to take ([#120](https://github.com/TheWWWorm/Demiurges/issues/120)); a creature's tooltip shows its cost in Etherlords too ([#121](https://github.com/TheWWWorm/Demiurges/issues/121)); artifact charges are shown ([#122](https://github.com/TheWWWorm/Demiurges/issues/122)); spells and abilities that take a creature from a graveyard open it at once ([#123](https://github.com/TheWWWorm/Demiurges/issues/123)); with spells as icons, your own casts and abilities get icons too ([#124](https://github.com/TheWWWorm/Demiurges/issues/124)); **Attack all** stays off when only creatures without power could attack ([#128](https://github.com/TheWWWorm/Demiurges/issues/128)).
- Etherlords: spell tooltips in the laboratory and spellbook show the cost ([#125](https://github.com/TheWWWorm/Demiurges/issues/125)); cantrips cannot be moved to the reserve ([#126](https://github.com/TheWWWorm/Demiurges/issues/126)); skill offers on the hero screen have tooltips ([#132](https://github.com/TheWWWorm/Demiurges/issues/132)).
- The load list opens on the save you last made or loaded ([#127](https://github.com/TheWWWorm/Demiurges/issues/127)); Enter presses the check button of the duel setup and the chapter map ([#133](https://github.com/TheWWWorm/Demiurges/issues/133)).
- Wiki: the map objects pages show every building, mine, shop and find, as a picture on the website and as a model to turn in the game ([#119](https://github.com/TheWWWorm/Demiurges/issues/119)).
- Saves and settings are written safely, so a crash or power cut while saving no longer leaves a broken file; each game keeps its own quicksave. In the browser, several tabs no longer overwrite each other's imported files.
- Online play is sturdier against dropped and repeated messages, and the relay limits how fast one client may send. Online duels and autochess need this version on both sides.
- Etherlords: the pre-battle panel shows the portraits inside its frames; with free movement it asks "Accept battle?" with the check mark at the lower left and the cross at the lower right, as in the second game.
- Etherlords: the Ethereal Attack and Ethereal Defense skill texts say they have no effect; as in the original, they add or take off no castle damage ([#152](https://github.com/TheWWWorm/Demiurges/issues/152)).
- Etherlords II encyclopedia and card tooltips: pale manifestations of variable strength show X/X instead of -2/-2 ([#143](https://github.com/TheWWWorm/Demiurges/issues/143)).
- Etherlords II duel tutorial: the text stands in a tall column along the right edge as in the original, and the spell to cast blinks in the hand ([#144](https://github.com/TheWWWorm/Demiurges/issues/144)).
- Hot-seat duels: the hero panels follow the player at the screen, whose portrait and values are on the left ([#148](https://github.com/TheWWWorm/Demiurges/issues/148)).
- Etherlords II duel deck: each reserve spell takes its own cell again ([#150](https://github.com/TheWWWorm/Demiurges/issues/150)), and a reserve spell dropped on an occupied deck slot swaps with it ([#151](https://github.com/TheWWWorm/Demiurges/issues/151)).
- Battle, a player's suggestion: on the upper strip of a hero or creature, enchantments still to act on (an ability not used this round, an enemy's enchantment to dispel) come first and those whose ability was already used this round move to the right end, so many every-round enchantments no longer mean a long scroll.
- **Faster campaign loading:** maps open several times faster (Etherlords II chapters about 4–10×, the biggest from about 40 s to about 4 s; large Etherlords missions about 2–3×): the terrain atlas, the water and the map figures are prepared on worker threads, with identical results.
- Etherlords II: declining a battle always steps the hero out of the guard's area, also when the guard walked up to it or the hero came by portal or a scripted jump, so the battle can always be left.
- Etherlords II: creatures a hero's battle script calls in (such as the Musician's four dragons) rise in their summon effect one after another instead of standing there from the start.
- Etherlords II map: magic bridges show their pier and abutment effects ([#145](https://github.com/TheWWWorm/Demiurges/issues/145)); an occupied fort is ringed by the orange fire of its guard zone ([#146](https://github.com/TheWWWorm/Demiurges/issues/146)); collected resources and quick saves are announced on the message line at the top left ([#147](https://github.com/TheWWWorm/Demiurges/issues/147)); scripted camera moves fly smoothly to their point as in the original instead of jumping ([#149](https://github.com/TheWWWorm/Demiurges/issues/149)).
- Etherlords II map: an owned fort flies its flag, raised with the fort figure's own animation when the fort is taken and lowered when it loses its owner; a fort nobody holds shows a bare pole.
- Etherlords II: a hero's affects (altars, shrines, beacons, battlegrounds) show as icons at the top right on the map and in battle, with their tooltip and the days left; every altar and sacred place shows its own glow from the start, also under light fog.
- Etherlords II: heroes drawn with a creature figure (Konung of Fire, the elemental and spirit heroes, Walking Horror and others) are no longer white in battle and on the map; their skins are found among the creatures too.
- Etherlords II map: posts, the Bridge Restorer, the Bridge Destroyer and the Teleport Kit stand on their own pedestal textures again instead of black bases or stretched stripes, and mana nodes show their flame textures. Map objects made of the magic material are fully lit as in the originals, and rock slabs and shop signs no longer shine like metal.
- Battle: health, ether, creature stats, wounds and the pale look change when the blow, spell or effect that causes them is shown, not before its animation: a growing snake keeps its old numbers until its blow lands, a pale creature fades only after the blow that sends it to the plane, and drained life reaches the hero with the drain effect. Space still jumps to the end at once.
- Battle: on a wide screen the right arrow of the upper strip (enchantments, graveyard) works again; its button had stayed far to the right of the arrow drawn at the end of the icons, so a long list could not be scrolled. The strip also scrolls with the mouse wheel over its icons or arrows, without zooming the camera.
- Battle log (L): it keeps the whole battle instead of the last six lines, scrolls with the wheel or its bar, follows the newest line, and sits on a light shade so it can be read over the arena.
- Etherlords II map: a hero can be sent to any place explored before, also under the light fog of ground out of sight now; only unexplored darkness refuses the order.
- Etherlords II: the campaign difficulty changes the battle level as in the original (Easy: your hero +2 and the opponent −1, Hard: the opponent +2, a strong fort +1), which also sets the ether income and what battle scripts read; the tooltip keeps the hero's own level. Etherlords: the difficulty's level change goes to the local player's side whichever side it sits on. The remake's chapter chooser opens on Normal.
- Etherlords map, smarter computer players: they no longer fetch scrolls of spells they never cast, their leader leaves far pickups to the other heroes, and they go looking for an enemy castle they have not found yet, a human's first; sieges come about as early as before 0.16.0 again.
- Path tracing: a figure moving fast (map movement at 4×) keeps its shadow; it was averaged away into the sunlit ground.
- Etherlords map: heroes and creatures take a click or tooltip anywhere on their figure, also when they stand in front of a castle or building, and from any camera angle; before, only their middle answered.
- Path tracing: large maps no longer make the tracer reload its scene over and over, and maps with many textures no longer turn surfaces white.
- Battle and map, reports on 0.15.0: the opposing hero's skills stay out of its tooltip ([#136](https://github.com/TheWWWorm/Demiurges/issues/136)); the pre-battle panel shows the original panel with the original orders and the check mark and cross with free movement, and Etherlords II no longer shows the first game's strip ([#137](https://github.com/TheWWWorm/Demiurges/issues/137)); a hero turns to face the creature it fights ([#138](https://github.com/TheWWWorm/Demiurges/issues/138)); after a lost battle the defeat picture comes up over black and the map fades in only after it ([#139](https://github.com/TheWWWorm/Demiurges/issues/139)); in Etherlords II a fallen hero goes up in its colour's death effect ([#140](https://github.com/TheWWWorm/Demiurges/issues/140)); skipping with Space drops the skipped events' sounds instead of playing them late ([#141](https://github.com/TheWWWorm/Demiurges/issues/141)); a right click on the arena clears the selected creature or hero ([#142](https://github.com/TheWWWorm/Demiurges/issues/142)); under path tracing heroes and creatures on the winter arenas are no longer overlit ([#131](https://github.com/TheWWWorm/Demiurges/issues/131)).

## 0.15.0

- **Puzzles redesigned:** 57 authored studies (29 for Etherlords, 28 for Etherlords II) replace the mined puzzles. Each has a title, a briefing, a named hero on each side at a real level from 1 to 20, and three optional hints, all in English and Russian. Goals go beyond winning: clear the enemy army, survive a number of enemy turns, or take over named enemy creatures, sometimes with a health, ether or army requirement or an ally to keep alive. Most studies have a fixed hand and fixed channels, stated in the briefing. The list can be searched and filtered by goal, difficulty and progress, **Continue** opens the next matching unsolved study, and a study solved without hints is marked. Records for the old puzzles stay in the save but no longer show.
- Battle camera readout: creatures are shown whole instead of by a raised sword or a snout filling the picture, the camera looks down on them from a little higher and closer with a wider view, and it no longer sinks into sloping ground or looks through a rise.
- Path tracing: a hero's or creature's own glow lights the scene at the same strength as without path tracing, so a Kinet hero or a crowd of pale creatures no longer turns the snow of the Kinet arenas white, and a Kinet hero's wing light no longer flickers.

## 0.14.1

- Etherlords: a campaign or mission saved after a beaten lair had taken in a new creature loads again; such saves were refused with "Invalid saved lair creature". Saves already made load too.

## 0.14.0

- **Puzzles:** harder easy puzzles. None can now be won by casting the obvious spell and attacking with everything, by the plain computer player or by doing nothing; the packs were rebuilt from many more battles (24 for Etherlords, 20 for Etherlords II). A switch at the top of the list shows either game's puzzles.
- **Battle panel on wide screens:** the free stretch beside the hand holds a readout, switched with the panel's arrows and remembered between battles: the cards left in the spellbook, a battle adviser (chance to win and a verdict on the last move), both heroes' graveyards and enchantments, and a live camera that goes from figure to figure. Very wide screens show two or three side by side.
- Battles draw different cards each time one starts or is loaded: quick and hot-seat battles no longer repeat the same draws, and reloading a save no longer brings the same cards back. Online play, replays, the tutorial and puzzles keep theirs.
- Glow and light: a hero's glowing weapon lights from the weapon itself, Chaot axes included, and a Kinet hero's wings keep a soft, steady glow; the light no longer bleaches the snow of the Kinet arenas, throws wing shadows across the hero or jumps about as the hero moves. The arena's torches no longer trade a shadow between them.
- Etherlords: with **Opponent's spells as icons** on, your own spells are no longer listed as text under the icons. With the battle dome, the pre-battle panel moves to the foot of the map so the dome shows.
- Dungeon of Death: the camera zooms out freely again; the arches and the wall between the camera and the fight are hidden instead ([#71](https://github.com/TheWWWorm/Demiurges/issues/71)).
- Every tooltip has a greatest width and wraps longer text.

## 0.13.0

- **Puzzles:** a new main-menu entry with battles that can be won in two to four turns whatever the defender does (24 for Etherlords, 21 for Etherlords II, in three levels). A hint names the first command, and solved puzzles are ticked.
- Smarter computer players: in battle, all the rules are now carried by the compiled engine, which reads several turns ahead for both heroes, finds forced wins first and guards against the other hero's. On the Etherlords map, computer heroes buy spells by how much they win duels, refill runes, fight through guards to reach a shop, hire heroes and retake mines and ether nodes.
- New art: the Huntress artwork, splash screens and icons are new, and the Etherlords result screens fill wide screens.
- New **Graphics** options: **Bloom** (fire, lightning and auras shine brighter than white), **Soft particles** (smoke and flame fade where they meet the ground) and **Spell light** (glowing effects light the figures and scenery near them). The first start turns on what the device can hold at 60 frames a second. The Ether arena's whole-screen flash is gone ([#59](https://github.com/TheWWWorm/Demiurges/issues/59)).
- Etherlords: the opponent's spells can be shown as icons with tooltips, as in Etherlords II (new option **Opponent's spells as icons**, on at first). With Etherlords II installed, the first game's battles raise its ether dome (option **Battle dome in the first game**).
- Battle camera: **F1–F4** pick the camera views with the automatic camera off too, and the arrow keys turn the camera with it on ([#64](https://github.com/TheWWWorm/Demiurges/issues/64)). Zoomed out in the Dungeon of Death, the camera stays inside the hall ([#71](https://github.com/TheWWWorm/Demiurges/issues/71)).
- Battles: a right click cancels a chosen ability ([#81](https://github.com/TheWWWorm/Demiurges/issues/81)); one click on the hand's arrows scrolls one spell ([#82](https://github.com/TheWWWorm/Demiurges/issues/82)); a double click withdraws a blocker ([#84](https://github.com/TheWWWorm/Demiurges/issues/84)); free abilities show no cost ([#90](https://github.com/TheWWWorm/Demiurges/issues/90)); creatures on the field show their cost ([#100](https://github.com/TheWWWorm/Demiurges/issues/100)); **Attack with all** leaves out creatures with no power ([#101](https://github.com/TheWWWorm/Demiurges/issues/101)); enchantments sit after a creature's own ability ([#103](https://github.com/TheWWWorm/Demiurges/issues/103)); the X choice names what it counts and **+**/**−** repeat when held ([#104](https://github.com/TheWWWorm/Demiurges/issues/104)); Fresh Wind and spells like it ask for their target first ([#108](https://github.com/TheWWWorm/Demiurges/issues/108)); Disintegration marks only targets you can pay for ([#109](https://github.com/TheWWWorm/Demiurges/issues/109)); the hero tooltip shows the hero's own level ([#110](https://github.com/TheWWWorm/Demiurges/issues/110)). A creature with an ability of its own can break enfeeblement and paralysis again ([#92](https://github.com/TheWWWorm/Demiurges/issues/92)). Etherlords II: Pale Revival can be cast ([#95](https://github.com/TheWWWorm/Demiurges/issues/95)), Manifest needs an enchantment to remove ([#96](https://github.com/TheWWWorm/Demiurges/issues/96)), and a colourless creature takes light and shadow once materialised, glowing only in its pale aspect ([#98](https://github.com/TheWWWorm/Demiurges/issues/98)). The Etherlords battle Options have **Load** and **Main menu** again ([#65](https://github.com/TheWWWorm/Demiurges/issues/65)).
- Battle effects and sounds: the hero's gesture for enchantments on itself ([#85](https://github.com/TheWWWorm/Demiurges/issues/85)), the ether harvest ([#86](https://github.com/TheWWWorm/Demiurges/issues/86)), Comet's impact ([#87](https://github.com/TheWWWorm/Demiurges/issues/87)), life drain ([#88](https://github.com/TheWWWorm/Demiurges/issues/88)), Colourless Deformation, whose victim stays colourless ([#89](https://github.com/TheWWWorm/Demiurges/issues/89)), the Orc Shaman's rite ([#91](https://github.com/TheWWWorm/Demiurges/issues/91)), Ether Breeze and Ether Storm ([#102](https://github.com/TheWWWorm/Demiurges/issues/102)), and the hero versions of Stoneskin, Energy Barrier and Lifeguard ([#112](https://github.com/TheWWWorm/Demiurges/issues/112)). Disenchantment shows its effect only where an enchantment was lost ([#93](https://github.com/TheWWWorm/Demiurges/issues/93)). Stray digits no longer show in battle ([#107](https://github.com/TheWWWorm/Demiurges/issues/107)).
- Etherlords map: declining a fight with neutral creatures steps your hero back out of their zone ([#62](https://github.com/TheWWWorm/Demiurges/issues/62)). A second **F8** confirms the quick load ([#67](https://github.com/TheWWWorm/Demiurges/issues/67)). Objects next to the hero can be clicked ([#79](https://github.com/TheWWWorm/Demiurges/issues/79)), right-clicking a skill shows its tooltip ([#80](https://github.com/TheWWWorm/Demiurges/issues/80)), the Aviak Assassin has its own textures ([#83](https://github.com/TheWWWorm/Demiurges/issues/83)), and attacking a castle plays the hero's attack ([#111](https://github.com/TheWWWorm/Demiurges/issues/111)). Etherlords II: tunnel battles take place in the Dungeon arena ([#70](https://github.com/TheWWWorm/Demiurges/issues/70)) and show the guard's portrait before the battle ([#72](https://github.com/TheWWWorm/Demiurges/issues/72)), the Shrine of Knowledge plays its effect ([#75](https://github.com/TheWWWorm/Demiurges/issues/75)), fights between computer figures play out with the dome and kill the loser, and the level-up window shows the original's star badges, with known skills in gold ([#74](https://github.com/TheWWWorm/Demiurges/issues/74)).
- Shops and decks: the rune portal works like the spell shop: click or drag a rune onto a spell, double-click to buy, right-click to give one back, **B** and **U** as hotkeys ([#78](https://github.com/TheWWWorm/Demiurges/issues/78)). Long shop tooltips wrap ([#68](https://github.com/TheWWWorm/Demiurges/issues/68)). A spell bought over a cantrip keeps it underneath until its runes run out, and a replaced spell goes to the reserve ([#69](https://github.com/TheWWWorm/Demiurges/issues/69), [#115](https://github.com/TheWWWorm/Demiurges/issues/115)). Artefact charges show in the deck editor ([#99](https://github.com/TheWWWorm/Demiurges/issues/99)). Older `.prs` deck files load ([#60](https://github.com/TheWWWorm/Demiurges/issues/60)). In hot seat each player keeps their own camera ([#76](https://github.com/TheWWWorm/Demiurges/issues/76)).
- Saves: names may use symbols the originals refused, such as `: ? " < > |` ([#114](https://github.com/TheWWWorm/Demiurges/issues/114)). A save that cannot be loaded returns to the main menu with the reason ([#73](https://github.com/TheWWWorm/Demiurges/issues/73)).
- Autochess: Pteros, Mechos, Beholders and Cutters are stronger and Lamias and the Colorless weaker, so every line wins a fair share of fights against the others at its price.
- Wiki: a new **Map objects** page ([#94](https://github.com/TheWWWorm/Demiurges/issues/94)), and the controls and options pages are up to date.

## 0.12.0

- Etherlords II patch 1.03: the remake now plays by the 1.03 rules. The second player starts with 1 extra ether (not in the combat tutorial), Ether Breeze and Ether Storm pay out at the start of each of the caster's turns, Orc Shamans in pale aspect count, Ether Vortex is a real enchantment, discard reactions happen at once, and Weaver and Crocodile cost 1+X and 2+X ([#52](https://github.com/TheWWWorm/Demiurges/issues/52), [#54](https://github.com/TheWWWorm/Demiurges/issues/54)). Etherlords II decks from older patches and `.prs` deck files can be loaded ([#53](https://github.com/TheWWWorm/Demiurges/issues/53)).
- Drag and drop: cards, spells, artifacts and hero skills can be dragged wherever they are shown (the battle hand, deck and spell book editors, shops, inventories, the Expedition and Autochess). Spells that need no target are cast when the mouse is released.
- The wiki opens with **F6** (it was F1), so **F1–F4** always switch the battle camera views ([#51](https://github.com/TheWWWorm/Demiurges/issues/51)).
- Etherlords: a fight with neutral creatures can be called off with the new **✗** on the pre-battle panel, or **Esc**; your hero stays where it stands ([#49](https://github.com/TheWWWorm/Demiurges/issues/49)). The pre-battle panel uses a larger font ([#45](https://github.com/TheWWWorm/Demiurges/issues/45)). A castle no longer looks ruined at full health after loading a save ([#48](https://github.com/TheWWWorm/Demiurges/issues/48)). Saves show a small picture of the map on the load screen ([#43](https://github.com/TheWWWorm/Demiurges/issues/43)). **Enter** presses **✓** in menus, save and load screens, the hero, castle and diplomacy screens and tutorial hints ([#47](https://github.com/TheWWWorm/Demiurges/issues/47)). The tutorial explains free movement on the map while it is on ([#42](https://github.com/TheWWWorm/Demiurges/issues/42)). The campaign name field and the guard box no longer sit too low ([#39](https://github.com/TheWWWorm/Demiurges/issues/39)), the set creation screen fills wide screens and lists its cards properly, and the victory picture is the original's battle art, widescreen.
- Battles: the hand keeps the original six card slots on every screen; on wide screens the rest is left as a gap with rounded ends ([#56](https://github.com/TheWWWorm/Demiurges/issues/56)). Creature state icons can be right-clicked for their description, as in the originals ([#55](https://github.com/TheWWWorm/Demiurges/issues/55)). Spell buttons are no longer greyed out after an ether-giving spell cast with your last ether or while a tutorial hint is open ([#46](https://github.com/TheWWWorm/Demiurges/issues/46)). Hero health is always white, as in the originals. Costs show as "1 + 2" ([#57](https://github.com/TheWWWorm/Demiurges/issues/57)), monster heroes show their portrait in the tooltip ([#41](https://github.com/TheWWWorm/Demiurges/issues/41)), the Etherlords II deck editor keeps the original card order ([#58](https://github.com/TheWWWorm/Demiurges/issues/58)), and a deck may hold fewer than 15 cards ([#44](https://github.com/TheWWWorm/Demiurges/issues/44)). Creatures play their cast animation, the first spells of a battle no longer freeze the game, a bee no longer dies before the lightning that kills it lands, and the Arena of Time no longer flashes its glow.
- Etherlords II maps play their hero, building and ambient sounds again. The fog lifts gradually, custom maps such as T100 no longer have a coloured haze, and the loading screen shows the main menu art and keeps the menu music. The version number sits in a corner of the main menu. A castle's energy bar shows its real maximum.
- Autochess: creatures show their abilities as the duels' icons while you prepare, and the creature card shows each alliance's icon and always fits on screen. Artifact icons are sharp. Losing a neutral round costs health. **Poisonous** creatures poison with every blow (a third of its damage again over 3 seconds). The damage panel keeps the last battle's numbers through the next preparation. Creatures walk round bodies in their way, and melee creatures spread out instead of queueing behind each other. Online, **×2** speeds the battles up for the whole table, and guests can shop during battles.
- Smarter computer players (both games): the opponent no longer wastes spells and abilities that change nothing, always attacks when that wins, blocks attacks that would kill its hero, keeps to a plan through the turn and judges blocks by three or more creatures correctly. Desktop and Android builds think ahead with a faster compiled search.
- Wiki: English pages no longer mix in Russian card names and texts from the installed game ([#40](https://github.com/TheWWWorm/Demiurges/issues/40)); Nature's Fury has its full description ([#50](https://github.com/TheWWWorm/Demiurges/issues/50)).

## 0.11.1

- Campaign choice: the cards fade as in the originals (the chosen card brightens, the others dim, the card under the pointer lights up) with the card-switch sound, in both games. **Left**, **Right** and **Enter** choose and start a campaign. Etherlords II reads the campaign description (Info) and the chapter briefing aloud, as the original does. The campaign screens of both games (the Etherlords II campaign map and legend, the Etherlords mission, branch and blazon screens) fill wide screens like the main menu.
- Etherlords II: the ether dome and its sound rise between your hero and the enemy while the **Accept battle?** panel is shown. Both games play the battle-start sound at the start of each new battle.
- Battles: Etherlords II changes the cursor while you aim a spell or ability (the spell cursor over valid targets), as Etherlords already did. Picking a card in your hand or an artifact plays the original card sound, and a greyed card the error sound. A creature killed by a blow plays only its death sound, not its hurt sound as well.
- New **Battle interface size** option on the Interface page (**Automatic**, 1×, 1.5×, 2×, 3×): a sharper battle panel that fills the width of the screen and shows more spell slots at smaller sizes.
- Options: a setting's help appears only on its **?**, in a compact box under its row. The original General and Combat pages no longer repeat their own tabs beside the page buttons. All the remake's options are translated into Russian (such as **Free movement** and **Smarter computer players**). The frame rate counter, **Upscaling**, **Upscale quality**, **Frame generation**, **Anti-aliasing** and **Sharpening** are on the **Display** page, which now opens on phones and in the browser too. Switching pages no longer stutters, and pages stay inside the Options frame.
- Battles: a creature used right after it is summoned (such as Spitting Fingus) now shows its summon, its ability and its death one after another, instead of dying at once without its spit.
- Figures: no dark patch on faces (such as the winged heroine). The Synthet heroes' plates, claws, blades and blade wings shine as metal.
- Etherlords: double-clicking your castle opens the castle (global spells) screen ([#34](https://github.com/TheWWWorm/Demiurges/issues/34)). The minimap no longer shows enemy castles and buildings under unexplored fog ([#35](https://github.com/TheWWWorm/Demiurges/issues/35)). Global spells have the original detailed tooltip ([#36](https://github.com/TheWWWorm/Demiurges/issues/36)).

## 0.11.0

- One Options screen: the original Options frame of both games now holds the remake's pages (**Display**, **Graphics**, **Interface**, **Hotkeys** and, where DLSS and FSR are built in, **About**) beside the original General and Combat pages. Path tracing has its own **Path tracing** page under Graphics (renderer, path-traced lighting, sky light, light bounces, DLSS Ray Reconstruction), with **Show light only** under **Debug**. The separate **Remake settings** buttons are gone.
- **Upscaling** (Off, NVIDIA DLSS, or AMD FSR, which runs as FSR 4 or FSR 3.1 depending on the graphics card) and **Upscale quality** are two lists, and **Frame generation** is one switch. A **?** after each setting explains it in place of the long texts. The remake's settings show their effect at once: **✓** keeps the changes, **✗** or **Esc** puts everything back. A message offers a restart when frame generation or a switch between NVIDIA and AMD needs one. Saved settings carry over.
- The remake menu (top right) closes with **Esc** and has a close button. The window's close button works while a dialog is open.
- Path tracing: with DLSS Ray Reconstruction the traced shadows are back (they were lost). Armour plates, helmets and greaves are metal, while plumes, hair, cloth and skin on them are not, also without path tracing. Feathered wings no longer flicker, and ice and snow keep their cool colour. The metal is worked out in the background when a game starts and kept for later starts, so battles do not stutter.
- The game no longer crashes when quitting after a battle (all builds).
- Android: choosing Forward+ (Vulkan) on a phone or tablet uses Godot's Mobile renderer. If the game closes while starting on Vulkan, the next start goes back to the Compatibility renderer and says so ([#32](https://github.com/TheWWWorm/Demiurges/issues/32)).
- Etherlords: switching the tutorial back on no longer shows all its hints at once, and a hint stays on top of windows opened after it. When your hero gains a level, the hero screen opens with the skill upgrades ([#33](https://github.com/TheWWWorm/Demiurges/issues/33)).

## 0.10.0

- Windows: the game can use **NVIDIA DLSS** and **AMD FSR** with the Forward+ (Vulkan) renderer. The Graphics page of the remake settings has new rows next to Anti-aliasing: **Upscaling** (AMD FSR Upscaling or NVIDIA DLSS), **AMD FSR version** (FSR 4 or FSR 3.1), **Upscale quality** (Native AA, which is DLAA with DLSS, Quality, Balanced, Performance) and **Frame generation** (AMD FSR Frame Generation or NVIDIA DLSS Frame Generation). With path tracing on and DLSS upscaling, **DLSS Ray Reconstruction** removes the traced light's noise in place of the path tracer's own smoothing.
- DLSS needs a GeForce RTX GPU; DLSS Frame Generation needs a GeForce RTX 40 series or newer GPU and turns on NVIDIA Reflex. FSR 3.1 runs on most current GPUs; FSR 4 needs a Radeon GPU that AMD supports for it (FSR 4 frame generation: Radeon RX 9000 series or newer, Windows 11). Choices this computer cannot use are greyed out with the reason, and FSR 4 never quietly turns into FSR 3.1.
- Frame generation runs on maps and in battles and pauses in menus, loading screens, movies and while the window is in the background. While AMD frame generation runs, the frame rate is held just under half the display's refresh rate (or your lower cap). The frame rate counter shows the frames shown and, in brackets, the frames rendered.
- AMD and NVIDIA cannot be mixed: switching between them asks for a restart. The Windows build's start-up screen shows the GeForce RTX and AMD FSR logos, and an **About** tab in the settings lists their credits; the licences are in the `licenses` folder. The Compatibility renderer and the Linux, macOS, Android and browser builds are unchanged.
- Online play through room codes: a host gets a six-letter code to share, so no ports need to be opened. Duels in both games, the Etherlords strategic game and online Autochess can use it, in the browser too; each lobby offers **Online room** or **Direct address**. A duel guest whose connection drops can join again within two minutes, and an Autochess player takes their hero back from the computer. The Autochess Join box accepts `[IPv6]:port` addresses.
- Path tracing: cards and trees cast shadows with their real outline (they were square), unlit map scenery takes the sun's shadow, metal armour and weapons shine, and figures with their backs to the sun no longer go nearly black. New **Sky light** (0–200%) and **Light bounces** (1–4) options.
- Card texts that describe something other than what the games do now show corrected wording in English and Russian (unsummoned creatures return to their owner, effects that last through the opponent's turn, Velos and Hopper timing, Pale creature rewards and more); your game files stay untouched. The wiki's differences page lists them.
- The remake's own menus (settings, network lobbies, game files, Expedition) are drawn with the games' own interface art, and Expedition rewards, camps and encounters open on the spell shop board.
- The wiki has a new **Story and world** section in English and Russian: the world of ether, the races, the Pale, places, characters and the plots of both games, with the battle models of Diamanda and the White Lord.
- Etherlords: battles against the computer no longer stall on its turn. A move order brings the view back to the hero after the map was panned. The duel setup, winner caption and cast messages match the original's frames and hero captions.
- The adventure camera no longer goes into tunnel ceilings.

## 0.9.0

- Etherlords II: custom maps that come with only their map file (`.sbm`), as most published maps do, now play. Copy the map's folder into the maps folder (or import its archive) and it is listed and starts like any other; no scenario file (`.smp`) is needed. The remake reads the map file itself, exactly as the game does.
- Etherlords II: when an enemy attacks your hero, your hero now stays on the left of the battle screen with your portrait, health and ether, next to your spell and artifact buttons. Map scripts still see the attacker first.
- Etherlords: bushes cast a darker contact shadow, as in Etherlords II. In both games, low creatures and bushes keep their shadow at their feet instead of a lifted, faded one.

## 0.8.0

- Etherlords: a new **Free movement** option (on by default, Gameplay settings) moves heroes at once, as many times a day as their movement points allow, in the manner of Heroes of Might and Magic. Choosing the same destination again starts the move. Computer players move their heroes the same way when the day ends, and the night then strikes castles and sends ethereal attacks. Network, hot-seat and tutorial games keep simultaneous orders. Hero portraits show the steps left for the day (such as 9/14). Pressing End Day while a hero is still walking ends the day once the move is over.
- Etherlords: with **Smarter computer players** (on by default) computer heroes learn skills, buy spells at laboratories, refill their runes at component portals, upgrade their books with better spells and cast global spells: castle repairs, attacks on the weakest castle, summons, rituals and hero blessings. In battle they search more moves ahead.
- Etherlords: spell shops work like the Etherlords II shop. Click a shop spell to pick it up and click a book slot to put it there; a right click buys a spell into the selected slot or gives a bought slot back, and the selection moves on to the next slot after each purchase.
- Etherlords: the spellbook and reserve (I) open on the original laboratory panel: the book on the left, the reserve on the right with copies and runes on each spell. A double or right click moves a spell between the two.
- Etherlords: a building's upgrade button stays visible while the upgrade is out of reach, greyed out, with the reason as its tooltip.
- Etherlords: building effects such as smoke, sparkles and mana-node lightning no longer show through the fog of war. The `open_fog` console command also reveals the minimap, holding the left button on the minimap drags the view, and the dial buttons react only where their art is drawn, so clicks near a button's edge no longer reach its neighbour.
- Etherlords: the global spells screen names each rune under the mouse. A right button released over a window no longer leaves the map's info panel open or the camera turning.
- Etherlords: Esc works on the map and in battle, the End Day hotkey works, the hero screen shows the skill icons with their captions aligned, and the hero stats sit in the middle of their boxes. The `teleport` console command moves the selected hero to a cell or next to an object.
- Autochess: carried items flash when they act (lifesteal, poison, thorns, storm, reflection, wards and more), and a larger copy of the item rises above the creature.
- Autochess: creature health is doubled, so battles last long enough to follow.
- Autochess: a hero out of health falls when the last bolts land and stays down.
- Autochess: keyword abilities on creature cards explain themselves in brackets, and the whole card always fits on screen without scrolling.
- Autochess: the computer heroes' names appear in Russian when the game's texts are Russian; Synthets show their nicknames in the standings.
- Autochess: artifacts and spells sit under the player list, the creature tooltip no longer stays on screen after the cursor leaves, and the sound volume settings apply to Autochess.

## 0.7.1

- Autochess: a creature placed on the board, bought or brought from the reserve, is summoned as in the duel: its colour's summon effect rises and the creature appears at the effect's cue. The reserve just shows a bought creature (no flash, no summon sound). Creatures summoned in battle appear the same way.
- Autochess: when a fight ends, the winning side's surviving creatures turn to the losing hero and send fire bolts at it, each showing its share of the damage.
- Autochess: heroes on the sideline stand clear of the battlefield's rocks and walls.
- Autochess: Remake settings are in the Esc menu.
- Autochess: the faction alliances show the Encyclopaedia's race emblems.
- Path tracing: glowing effects (hero auras, glowing weapons) light their surroundings without bleaching them, and bloom is softer.
- The widescreen menu frame lines up with the 4:3 art (it was drawn a few pixels off and slightly shrunk) and frames every menu screen drawn on it, with panels such as the duel replay list kept over the frame.
- Custom maps: the description has its own dark backing and margin, and clicking the map's picture shows it full size.
- Duel deck editor: the deck name and Randomize stay inside the name frame.

## 0.7.0

- Etherlords II has an Autochess mode on the main menu: nine heroes share one pool of 33 creature lines (Spawns, Wheelers, Huntresses and Ticks among them), evolve three copies into stronger forms and fight real-time battles on the original battlefields. The last hero standing wins.
- Creature health, attack and defense follow the original Power and Toughness. First strike, regeneration, poison and other abilities are adapted to real-time battles. Six alliances reward deploying different lines of the same faction or trait.
- Neutral rounds award a choice of Etherlords II enchantments and artifacts in five tiers, each given to a single creature.
- Play against eight computer heroes with a saved single-player tournament, or online by address with computer heroes filling empty seats.
- The shop, reserves, evolution notices and damage list show the creatures' own animated models; offers that complete an evolution glow, and every creature carries its stars, health number and bar. The heroes watch from the sideline, a line of battlefield fire marks the deployment edge, and the standings show each hero's portrait.
- Shop actions, evolutions, level-ups and battle results play the original interface sounds. The original hand cursor appears over creatures that can be moved. A loading screen prepares every creature, hero and battlefield before the Autochess lobby opens, so choosing a hero, buying, hovering or starting a battle does not pause the game.
- Textures, models and animations decode in parallel, and compiled decoders read them on every platform: textures decode about 14 times faster and packed animations about 45 times faster, and opening Autochess takes about 5 seconds instead of 40.
- Newly bought creatures arrive with their summon animation, glow and sound. Creatures that cast in battle show their original spell effects, and every creature stands still once a battle ends. Offers, reserve slots and stars use one rarity colour per price tier, and the hero portraits are framed on the face with softer light. Refresh moved to R, so D pans the camera.
- In duels, several Haste creatures summoned together all step forward to attack, and a creature that uses an ability on arrival finishes its summon first. Casts, artifacts and abilities wait for the effects before them.
- On first start the game checks whether Vulkan runs and switches to Forward+ if it does, then measures the GPU and turns on shadows, terrain detail and enhanced water when it can keep 60 frames per second. Pressing F7 without Vulkan explains how to enable path tracing.
- The Etherlords II duel editor has a **Randomize** button. Like the community's random deck generator, it builds a random race, skills, artifact, deck and reserve that mix every colour, at the chosen hero level and resource level 6.
- Etherlords II plays custom maps made with the map editor. Maps in the game's `Maps\Custom` folder or added with **Import map…** (a `.zip`) are listed under Single → Mission, with their picture and music. Their plain-text Lua scripts and creature battle scripts are compiled with the original Lua 4.0 compiler when the map starts. Map creatures can carry artifacts and keys, artifacts a script creates can be handed out again later, and the original's remaining map commands (hero animations, point lights, camera and command-queue queries) work. Saves refuse to load when their custom map is missing or has changed. Script tables built from long lists now get every entry, in shipped scripts too.
- On wide screens the main menus of both games fill the whole window: each game's menu frame and background continue into the side bars (narrowed to fit between 4:3 and 16:9). A 4:3 window keeps the original screen.
- Sharpening is now Off by default, so the 3D ground stays as soft as in the original games; settings still on the former default switch to Off once. Light and Strong remain in the graphics settings.
- A new Display page in the remake settings selects window, borderless or exclusive full screen, the window resolution, and the frame rate: V-Sync at the display's refresh rate, a cap up to 360 frames per second, or unlimited.

## 0.6.4

- Spell clicks stay responsive as the hand shifts after a cast. Delayed phase playback preserves a spell selected in the current phase.
- Battle tooltips stay compact at high resolutions and group localized skill names and ranks. The two spell rows use matching slot spacing and the original arrow artwork.
- The Save and Load dialogs align save names, dates, and times with the original grid across different installations.
- Summon audio follows the summon effect. Buffs and their stat changes appear when the creature enters, and fast-moving creatures leave a short trail. Orc Robbers removes the visible card at the hit.
- Spell effects use their original recipients for Inconsistent Reality, Ether Breeze, Ether Storm, Steal Reality, Reanimate, Catastrophe, and Fury. A missing target no longer redirects the visual effect to the caster.

## 0.6.3

- Hero specializations show their effects and descriptions in battle. The HUD disables spells without legal targets, shows status markers on affected creatures, and offers Attack All when creatures can attack. Controlled creatures move to the other side, and movement animations keep pace with faster battles.
- Etherlords II campaign play restores autosaves, native loading screens, teleport effects, and altar glows. Enemy-initiated encounters keep the player on the defending side. The first Vitals map's exit portal is visible, and the load dialog places saves in the list.
- Etherlords II's Hall of Fame records new scores for campaign completions and duel match wins and imports eligible original scores.
- Remake settings support remapping hotkeys for map, battle, and shop actions. Holding Space continues its action in supported battle and dialogue screens.
- Deck, inventory, and shop tooltips follow the original layout and show spell costs. Online play uses the original-style menus, and Etherlords II supports original custom duel presets.
- The wiki shows codes wherever available and lists creature races separately from factions.
- Adventure rendering restores the original brightness balance, waterlines around rocks and beacons, and stronger foliage shadows for bushes and forest clusters.
- On Android, the Etherlords tutorial opens when re-enabled, and the touch UI offers battle history and trophy inspection.

## 0.6.2

- Path tracing follows the hero's animated pose and visible cutout edges, removing the extra outlines around the rider and mount.
- The Ship arena supports enhanced water and preserves the planks beneath its rails. Path-traced rigging and railings flicker less.
- Ether arena vents loop without a bright flash. Bloom stays visible around bright effects with a tighter spread.
- Etherlords II battle tooltips show hero and creature details on hover or right-click.
- The battle Esc buttons have room for their labels, and the remake menu scrolls above the battle HUD.

## 0.6.1

- Path-traced lighting respects transparent cutouts when tracing shadows from foliage and figures.
- Enhanced water draws a new surface with scenery reflections, irregular ripples, and shoreline foam. The original terrain masks shape the shore.
- Remake settings are accessible from the in-game Options screen and the Etherlords II Esc menus on maps and in battle.
- Expedition encounters, camp choices, and rewards open in a dialogue. Resolve the choice to continue along the route.

## 0.6.0

- Ether Expedition is a three-act deck-building campaign for Etherlords II. Choose branching routes, draft spells, visit camps and illustrated encounters, and fight original guardians. Runs save between rooms and after settled combat actions.
- Native builds support LAN and direct-IP duels in both games, including clocks, chat, and Etherlords II reserve swaps and replay recording. The Etherlords I strategic preview adds shared nights, more original map interactions, saves, and AI takeover after a disconnect. Both players need the same build.
- The game console opens with the grave key or F10. It supports original local commands, searchable help, completion, and command history.
- Enhanced Water is optional. It adds moving shoreline detail and rain reflections. Path tracing uses more of the original arena and spell material and light data.
- Battles restore missing arena and spell effects, including Enforcements in Etherlords II. Crowded fights can display more simultaneous spell effects and lights. Space skips the current presentation and keeps the turn state. A fresh campaign battle can deal a different opening hand, while loading an active battle preserves its exact state.
- Etherlords II campaign fixes cover speaker portraits, scripted cameras and waits, boarding and landing, teleport and tunnel travel, guarded tunnel rewards, and the White Lord portal finale. The new build can recover saves stranded by the old finale order.
- The in-game wiki previews creature attacks, hit reactions, deaths, and other original animations with their available sounds.
- The Load screen recovers valid saves whose list metadata is missing or damaged. Older saves without a stored name appear under the map name and a short identifier. More console, combat, and campaign messages are shown in Russian when the interface uses Russian.

## 0.5.0

- Frame rate counter (Remake settings › Interface): frames per second in the top right corner. Off at first.
- Battles: a spell's sounds start when the caster releases it, together with its effects, instead of at the start of the gesture.
- Etherlords II map leaders and mounts that were drawn plain white now show their skins: the remake finds their textures where the originals keep them. This also fixes two of the first game's lords.
- Mines battlefield: the stream and waterfall are drawn see-through, as in the original, instead of cut out; with path tracing they no longer turn black.
- Path tracing: rune circles of buffs and debuffs no longer leave dark squares on the ground.
- Path tracing: trees, buildings and statues in parts of a map uncovered from the fog cast shadows straight away.
- Path tracing stays on after surrendering a battle or closing the original Options screen.
- The «Remake settings…» button on the Options screen is easier to see.

## 0.4.0

- Path-traced lighting (optional, Remake settings › Graphics): real shadows, sky light, light bounced between surfaces, and light from fire and spells that recolours the scene, on adventure maps and in battles. It needs the Forward+ (Vulkan) renderer and a graphics card with ray tracing, and costs about 2–3 ms a frame on a fast card. F7 switches it during play; Shift+F7 shows the light alone.
- Remake settings has a new layout with Graphics, Audio and Interface tabs. It can switch the renderer between Compatibility and Forward+ (Vulkan) and restart the game with it, and it says whether path tracing works on this computer.
- The remake's own screens are shown in the language of your game: Russian for a Russian copy, English otherwise. This covers Remake settings, the duel and campaign setup, the battle menu, the game files screen, the log export, the remake's map buttons and readouts, and its hints and messages.
- Discord activity (Remake settings › Interface): the Discord desktop app shows which game you play and whether you are in the menus, on a map or in a battle. Nothing else is shared, and switching it off clears it. Windows, Linux and macOS.
- Adventure maps: trees, rocks and buildings cast clearer shadows in both games without path tracing, as in the originals.
- Battles: spells take effect when the caster releases them, not at the start of the gesture. «Электрошок» strikes after the cast, and «Огненная волна» damages creatures when the wave reaches them.
- Battles: the camera follows a travelling spell such as «Огненная волна» over its targets instead of staying on the caster.

## 0.3.1

- Battles: a blocking creature steps out to its front line as soon as it is told to block and turns to face its attacker, as in the originals. When combat starts it runs from there, instead of from home straight through its own hero.
- Battles (Etherlords II): the opponent's spell icons at the top left show only the game's tooltip, not a second plain one.
- Battles: a summoned creature's own effects, such as the fire of «Стена магмы», appear with the creature instead of at its spot before it is summoned.

## 0.3.0

- New Demiurges logo for the app icon, the Windows program file and the start-up screen.
- Battles: when a hero's health drops to zero the battle ends there, as in the originals. Attackers still on the field run home (walk if wounded) and lie down instead of running on the spot, and the hero shows its hurt animation for every blow before the deciding one.
- Battles: a creature keeps its numbers until its death blow is shown, then loses them; a defeated hero's numbers disappear with its death.
- Battles: the summoning camera stays on the caster during the gesture and cuts to the creature as it appears, instead of showing empty ground for seconds. The next spell waits until the creature is there, and its camera shots follow the creature's close-up instead of cutting it short.
- Battles: cards entering and leaving the hand now visibly slide and drop into place (the hand was rebuilt several times per change, which cut the animation off).
- Battles (Etherlords II): the opponent's spell icons at the top left have their frame, clear at the opponent's next turn instead of piling up, and show the spell's tooltip on hover.
- Battles: the ring under creatures and heroes follows the mouse; outside your turn you can click any character to see its enchantments (such as «Дым») on the upper strip.
- Battles: hero portraits fill their window (no thin line of battlefield along their edges), and the enchantment strip reaches its right arrow on wide screens.
- Options and other screens opened over a battle dim the whole window, not only a 4:3 area.

## 0.2.15

- Battles: air walls and spirits show their see-through lower halves (a wall's wispy dress, a spirit's trailing body) instead of being cut off at the waist.
- Wiki: one encyclopedia for both games. Cards both games share have one page with the editions side by side and Etherlords II's changed values highlighted; cards found in only one game are marked I or II.

## 0.2.14

- Wiki encyclopedia: a page for every creature, sorcery, enchantment, artifact, skill and specialization of both games, in English and Russian. In the game, creatures are 3D models you can turn; on the website they are shown as pictures.
- The Windows program file, taskbar and window use the new Demiurges icon, and the start-up screen shows the name under the logo.

## 0.2.13

- New wiki in English and Russian: on the web at [demiurges.wwworm.com/wiki](https://demiurges.wwworm.com/wiki/) and inside the game (main menu **Wiki**, or F1).
- New Demiurges logo for the app icon and the start-up screen.
- Battles: quick casts are shown one after another, as in the originals, instead of starting over each other with overlapping sounds. The computer opponent also waits for each cast to be shown.
- Battles: a hero's health drops with each blow as it lands, instead of jumping to the result when the fight starts. Creature health in the figure numbers follows the blows too.
- Battles: attackers stay on their feet after striking and lie down to rest only once they have walked home, with their own rest animation.
- Battles: the defending hero can cast only the spells the originals allow in the defence phase (Polymorph, Fog and Energize All, plus «Самопожертвование» and «Телохранитель» in Etherlords II). The computer opponent no longer casts other spells while defending.
- Battles: cards entering and leaving the hand slide into place; a cast card shrinks away where it stood.
- Battles end the original way, without a Continue button: a campaign battle, a single Etherlords I duel and the Etherlords II combat tutorial close by themselves after the winner's animation.
- Closed arenas such as Etherlords I's «Круг времени» are no longer black from the standing camera: scenery is drawn one-sided, as in the originals.
- A fallen hero's glowing staff (and similar death effects) no longer replays its fall over and over.
- Duel screen: pick a spell in the list, then click a place in the spellbook to put it there (an empty place adds it, a filled slot is replaced).

## 0.2.12

- Steam copies are found automatically on Windows, Linux and macOS: on a first start the game uses any it finds, and the game files screen offers **Use the Steam copy** for a game not set up yet.
- Etherlords II from Steam in Russian (and the matching 1.03 repack): menus, cards and the encyclopedia show their text again instead of internal names such as `CtrlMM_SingleBtn` ([#6](https://github.com/TheWWWorm/Demiurges/issues/6)). That release stores its text table scrambled, which is now read.
- Etherlords II from Steam: starting a campaign no longer returns to the main menu ([#7](https://github.com/TheWWWorm/Demiurges/issues/7)). Its map scripts use a random-seed function the remake did not provide.
- Etherlords II map: heroes and monsters occupy their cells, as in the original, so heroes walk around each other instead of through.
- Battle sounds, including death and victory sounds, no longer play over the main menu or other menus.
- Duel screen: hovering a spell in the spell lists shows its type, strength and health, cost and description.

## 0.2.11

- Etherlords II from Steam: creatures and heroes no longer stand in a T-pose. The Steam release stores its animations in a compact form, which is now read alongside the GOG one.
- Battles: the end-of-phase (hourglass) button is available again as soon as a cast, summon or attack finishes, without first clicking the hero.
- Battle scenery is no longer over-bright with shadows on. Snowy arenas show their snow texture instead of plain white, and lit surfaces stay within their original colours.
- Etherlords II Vital city arena: the flat white patches at the edge of the battlefield are gone; the distant valley behind the arena stays behind the scenery.
- Etherlords I map: planned routes are marked with the original step and destination markers in the player's colour instead of thin lines.

## 0.2.10

- Corrected combat spell targets, creature abilities, enchantment removal, damage and turn effects in both games, preserving their edition-specific rules.
- Charmed and gifted creatures retain the appropriate army enchantments; returning creatures and cards go back to the correct owner. These states survive saving and loading.
- Resting a declared attacker with Mantis keeps its attack order in both games. In Etherlords I, Wall of Illusion can survive its ability's health reduction until a later spell or completed turn checks it, allowing a subsequent spell to save it.
- Corrected interactions involving unaffected creatures, the Colourless Plane, snake venom, redirected damage, trample, and specialisations. Fixed spell costs and the order of returned and discarded hand cards.
- Rod of Colossus deals its splash damage in Etherlords I too. Blessing from a wand or scroll lasts through the appropriate turn.
- Fixed a missing-camera error when opening certain Etherlords II adventure dialogs.

## 0.2.9

- Choosing a game: the main menu now shows **Etherlords I** and **Etherlords II** under its buttons, so you can switch with one click. The game you played last opens at the next start. A game you have not added yet offers to add it.
- The game files screen is the same on every platform: choose the game first, then its installed folder (on a computer), the GOG installer or a data pack. It can also play, remove an imported game, or stop using a linked game folder (the folder is kept). Open it from **Options › Remake settings › Game files…**.
- Touch screens ([#5](https://github.com/TheWWWorm/Demiurges/issues/5)): the drop-down lists in Remake settings (Movies, Anti-aliasing, Sharpening) no longer freeze the game. A tapped choice is taken and the list closes; tapping outside closes it. Sliders in dialogs can now be dragged with a finger.

## 0.2.8

- Battle terrain and small scenery remain visible when the camera moves, fixing trees appearing to float above missing hills.
- Optional Soft shadows smooths sun-shadow edges in battles and on Etherlords II maps. It starts off and can be changed during play.
- Terrain detail now also adds subtle ground texture in battles, using each arena's original detail artwork where available. It remains off by default.

## 0.2.7

- Defeated units now disappear from the Etherlords I adventure map, including in existing saves. Rewards and movement remain available as before.
- Etherlords II keeps its separate corpses and now uses their proper artwork and still death poses, including mounted heroes, boats and bodies placed in maps.
- Remake settings now includes optional Terrain detail: subtle texture contrast and surface relief on the adventure map, inspired by Cursed Lands. It starts off and can be switched on or off during play.

## 0.2.6

- Battles:
  - In both games, a battle ends by itself: the defeated hero falls, then the winner plays its victory animation to its colour's fanfare, as in the originals. The winner's camera shot follows only your own win; when the computer wins, the view stays as it is. Heroes without a victory animation of their own (the Etherlords II campaign heroes) use their casting gesture, as in the original. A campaign battle then returns to the map, and a duel shows its result after the animation.
  - In both games, Dense, Dark and Ancient Forest show their effect only on the opposing creatures they keep from attacking, with the enchantment glow on the caster; the effect was shown on the enemy hero.
  - In both games, the automatic camera's close-up on a fight starts when the blow is struck and frames the attacker and its target, including an attack on the hero, then returns to the attacker and cuts back to the normal view, as in the original. The shot of your own attack now starts when the fight begins, after your opponent's answer, as in the original; if your attackers did not survive the answer, there is no shot. The camera no longer lurches sideways during these shots.
- Maps:
  - In both games, clicking again while a hero is walking no longer makes it jump back and forth: it finishes the step it is taking and goes on from there.
  - In both games, once you move the view yourself (keys, screen edge, dragging or the minimap), the camera no longer snaps back to a walking hero. Centring on the hero makes it follow again.
- Logs and crash reports ([#2](https://github.com/TheWWWorm/Demiurges/issues/2)):
  - The game now keeps a log on every platform except the browser, including Android, where there was none. It notes each step of a session (battles starting and ending, maps, saves and loads), so the last lines show where a crash happened.
  - If the game closed unexpectedly, the next start offers a report: Save report writes it to your Download folder on Android, or Downloads on a computer, and shows where; Copy to clipboard copies it. The system closing the game in the background, or swiping it away from recent apps, does not count as a crash.
  - Remake settings › Export log… saves or copies the same report at any time, to attach to a bug report.
- Graphics:
  - A new Sharpening option (Off, Light, Strong; Light by default) makes figures and ground look less blurry. Textures are also filtered more sharply at steep angles.

## 0.2.5

- Installing:
  - Installing from the GOG installer is much faster on Windows, Linux, macOS and Android: the game files are now unpacked by a compiled decoder instead of a script, about 50–100 times faster. On a desktop computer the whole of Etherlords takes about 10 seconds and Etherlords II about 20 seconds, instead of half an hour or more ([#1](https://github.com/TheWWWorm/Demiurges/issues/1)). The browser version is unchanged.
- Battles:
  - In both games, tooltips look like the originals' (the original frame and lettering, hero cards with portraits). Etherlords II shows them when the pointer rests on a control; Etherlords I while the right mouse button is held, as in the original.
  - In both games, pressing a battle button no longer covers it with a yellow overlay, and the attack-all button stays closed when none of your creatures can attack.
  - In both games, a hero hit by a creature flashes red for a moment, as in the originals.
  - In both games, the automatic camera closes up on a fight only after your own attack declaration's shot, as in the original; the opponent's blows are shown from the normal view.
  - In both games, spell and gesture particles are drawn at the original size; a hero's casting gesture in Etherlords II was covered by an oversized yellow glow.
  - In Etherlords II, a summoned creature appears when the summoning effect reaches it, after the caster's shot; in Etherlords I, when the caster's gesture reaches its casting point, then with its colour effect, as in the original.
  - In both games, a figure's face and body shapes no longer carry over from its previous animation into the next one.
- Etherlords II map:
  - A hero ordered to move no longer draws a route line under itself, as in the original.
  - Mounted heroes' mounts walk with them instead of gliding.
  - Each step of a moving hero no longer stalls the game for a moment on large maps.

## 0.2.4

- Battles:
  - In both games, a battle saved after a Wall of Wind used its power can be loaded again (it was refused as invalid).
  - In both games, when a Mechozaurus's drain and an end-of-turn effect such as a toxin finish both heroes in the same turn end, the battle is a draw, as in the original; the winner used to be decided before the remaining end-of-turn effects.
  - In Etherlords II, Gift on a creature that its new side's Immolation destroys no longer stops the spell partway.
  - In Etherlords II, the dark stream of the Cutters', Sawers' and Razor Men's sacrifice now flows from the sacrificed creature to the user, as in the original (it ran the other way).
  - In both games, the Vampire Bats' drain flows from the opposing hero to their own hero and appears only when the bats' damage lands; in Etherlords II the River, Sea and Swamp Halos draw their ether stream between the heroes the same way and only when ether moves.
  - In Etherlords II, the Enchanters' pale stream flows from the creature or hero whose enchantment they take to the Enchanter, and Outer Exchange's stream runs from the creature leaving the Colourless Plane to the one entering it.
  - In Etherlords I, the Huntress's hunt shoots the original Hunter's Arrow at its target, as in Etherlords II.
  - In both games, creatures that strengthen their kin (worker and queen bees and ticks, Mother Bee and Mother Tick, Kobold Warriors, Orc Warriors and Elders, Aviak Elders, Silicon Walls, the Spirits and the Gargantium Fingus) show the original effect on each creature they cover when they arrive or when a new one joins, and Mother Bee's death shows the bees' frenzy.
  - In both games, Tremor and Earthquake shake the current view as in the original, even with the automatic camera off, and the automatic camera shows them like other spells instead of jumping to a fixed viewpoint.
  - In both games, the automatic camera chooses spell shots as the original does: it sometimes shows the whole battlefield instead of close-ups (and always does when a spell touches both sides or a creature at the far end of the line), closes up on a hero the spell targets, uses the original group shots for spells on several creatures, times the caster's shot to the hero's casting gesture, skips the close-up of a creature kind already summoned in the battle, and stays on the target for the whole of Powertap, Tap Life, Zap, Fire Wave and Comet.
  - In both games, artifacts, creature abilities and enchantments such as Riot, Quick Fix, Barbed Souls, Redirect, Feedback and Mana Thorns get automatic camera shots as in the original, and spells such as Feedback, Gift and Justice use the camera of their own kind.
  - In both games, a spell's close-up of the caster's own creatures now shows them from the front instead of looking at the enemy side.
  - In both games, spell, creature and blood particles are drawn at the original size; they were drawn at less than half size in battles and slightly small on the map.
  - In Etherlords II, sounds placed in the scene pan and fade with distance as the original's sound mixer does: a sound off to one side stays a little louder on its own side, and distant sounds fade out sooner. The music and sound volume sliders follow the original's curve, so lower settings are quieter than before.
  - In both games, a chosen card or artifact no longer gets a gold outline, matching the original; the target prompt shows the choice, and the outline remains with the helper overlay.
  - In Etherlords I, the Rods of Dominance and Defence show their strengthening effects on each of your creatures, and the Rod of Insanity's damage shows its effect on the hero it hurts, as in the original.
  - In both games, the damage from Madness, Mana Burn, Envenoming and the Tree and Swamp Snakes' venom at the end of a turn now shows its original effect on the hurt hero, and a Mechozaurus's drain shows its dark stream from the creature to its hero.
  - In Etherlords II, Weak Toxin's second card shows its damage effect, Outer Cripple shows the card draw it causes, and a creature dying from Alpha Strike shows the original death effect, as in Etherlords I.
  - In Etherlords I, Quick Fix returning to your hand shows its card effect on your hero, as in Etherlords II.
  - In Etherlords I, Strength of the Woods shows its strengthening effects on each of your creatures, Smoke and Condensed Air show their effect on each creature they hold down, and Polymorph shows its life effect on the changed creature, as in the original.
  - In both games, a creature losing Bless or Combine's bonus at the end of a turn shows the original weakening effects.
  - In both games, the Walking Horror's arrival shows the original damage effect on each creature it hurts.
  - In Etherlords I, casting Rain of Stone shows the original enchantment effect on your hero, as in Etherlords II.
  - In Etherlords II, the Shifters' Cruel ability shows its pale stream to the creature it destroys, the Enchanters' Mystic ability shows its stream from the dispelled enchantment, and Final Courtesy shows the card draw.
  - In Etherlords II, Devourer I and II now show their attack, defence and rune markers when they grow after devouring a creature.
  - Complicity now shows the original life gain at its hero each time a creature regenerates.
  - In both games, creatures now make their idle sounds: the bees, bats, spirits, elementals and others buzz or hum with each idle loop, and every creature's occasional idle flourish plays its own sound. A flourish now begins when the idle loop ends instead of cutting into it.
  - In both games, creatures now make footstep sounds as they run and walk across the battlefield, matched to the arena's ground (grass, snow or sand), and gliding creatures such as the Fingus make their sliding sound while they move.
  - In both games, the Spitting and Carnivorous Fingus play their spore action before they wither, and the Reinforced Pteros plays its action when it strips an enchantment. In Etherlords II, every Pale creature also plays its action when it uses Dissipation, Sinister, Cruel, Fiendish, Mystic, Cryptic Manifestation or Final Courtesy.
  - In Etherlords II, Pale Warp now shows its warp from your hero to the Pale creature it destroys at the start of your turn; the creature falls when the warp reaches it.
  - In Etherlords II, Madness and the Rod of Insanity no longer hurt the hero while the affected creature is in the Colourless Plane, as in the original (Irritation already worked this way).
  - The rune markers on creatures at the start of a turn now appear for exactly the enchantments that showed them in the originals: for example Thief, Sight, Irritation and Madness now show one, while Bless no longer does.
  - A creature that enters the battle while Drowsy, Depressing or Frenzy Gas is in play now shows that gas weakening it, once for each copy, as in the originals.
  - In both games, a window 1024 pixels wide or more now uses the original's wide combat panel: one row, with the phase caption in its oval beside the three buttons and the X-cost controls inside it, instead of the 800×600 panel stretched. An empty upper strip (enchantments or graveyard) no longer draws empty frames and arrows over the battlefield.
  - In Etherlords II, the start of each turn shows the original markers, as in Etherlords I: the ether disturbance's lightning on the hero, runes on the hero for its lasting positive and negative enchantments, the Stasis marker, and runes on strengthened or weakened creatures.
  - In Etherlords I, the rune markers at the start of a turn now appear for every lasting enchantment that shows them in the original, not just a few.
  - In both games, paying ether to send a creature into attack (under Hesitation) shows the ether-loss effect on that creature, as in the original; Etherlords I showed it on the hero and Etherlords II not at all.
  - In both games, the arena's sun now shines down onto the battlefield as in the original, so creatures and heroes cast their shadows on the ground in the original direction and the ground is lit; in most arenas the light came from below, leaving the ground dark and the shadows hidden.
  - In Etherlords II, the battle camera uses the original's narrower view angle, so the standing view frames the arena as the original does, and heroes whose figures are not the dedicated hero models are drawn at the original's larger size (in both games).
  - In both games, at 1024×768 and 800×600 the combat panel is drawn at the original's pixel size: five cards and a framed slot before the arrow, the phase oval in its place, and the heroes' life, ether and channels in the original's large gold digits.
  - The game-menu button in the battle's top-right corner shows only while the pointer is over it, as the original has no visible button there.
  - In Etherlords I, the tutorial hints use the original's layout and smaller type, so their text fits the panel without scrolling.
  - In both games, the attack, defence and order numbers over creatures grow and shrink with the creature's distance from the camera, as in the original, and sit at the original height beside their icons.
- Adventure map:
  - In Etherlords II, the map is seen through the original's perspective camera at its usual distance instead of a flat overhead view; zooming, rotating and the campaigns' camera moves work as before.
  - In Etherlords II, the ground no longer shows thin stripes and stray triangles of neighbouring ground tiles.
  - In Etherlords II, speakers' names in conversations end with a colon, as in the original.
  - In Etherlords II, the extra Next day and Skills buttons in the top corner are a remake helper and now appear only with the helper overlay; the original day counter and skills button in the corner panel are unchanged, and K still opens the skills.
  - In Etherlords II, objects, figures and the scenery cast the original's shadows on the ground, falling the way the original's do.
  - In Etherlords I, a mission opens with the original's view of the map: closer, and turned so the castle is at the top with its gate facing down.
  - In Etherlords I, the minimap shows the original markers (castles in their owner's colour, sites, visible heroes and monsters) and the original view circle with its arrow; empty hero slots have the original frame, the chosen hero a gold frame, and the date and resource figures are in the original gold type.
  - In Etherlords I, all of a day's ether income is free on the first day of a mission (it showed one less), as in the original.
  - In Etherlords I, holding the right mouse button on an object shows its information only while the button is held, in the original's larger type.
  - In Etherlords II, conversation text uses the original's bold type and size, so it wraps and fills the box as in the original.
  - In Etherlords II, starting a campaign chapter shows a loading screen instead of the previous battle.
  - In both games, figures that wear two textures (heroes on mounts, lords, mantises, aviaks and gibberlings) now have each part painted with its own texture, on the map and in battles; their bodies and mounts or gear had the textures swapped.
  - In Etherlords II, the camera closes in on whoever is speaking in a map conversation and eases back to the usual view when the conversation ends, as at the start of the original's campaign chapters.
  - In Etherlords I, the resource figures on the map bar use the original's small gold digits.
  - In Etherlords I, your own banner shows on your castle and heroes as soon as a mission starts; it showed the map's default banner until something changed.
  - In both games, ground tiles join without the thin cross-shaped seams along their edges, so paths and transitions look as in the original.
  - In Etherlords I, hiring a hero partway through the day no longer changes that day's free ether; it is set at the end of each night, as in the original.
  - In Etherlords I, the map is seen through the original's perspective camera: the view angle, the 45° tilt and the distance now match the original, so a mission opens framed as it does there, and zooming stays within the original's range.
  - In Etherlords I, the banners over castles, sites and heroes have the original size and height.
  - In Etherlords II, objects and figures on the map are no longer brighter when shadows are on.
  - In Etherlords II, when a campaign script turns the camera towards a character or place, it turns as seen from your hero, as in the original, and the view follows your hero while the script walks them somewhere.
  - In Etherlords II, the camera turns that campaign scripts make ease into place as in the original instead of jumping; turning the view yourself takes over at once.
  - In Etherlords II, scripts that format text for messages no longer fail and leave the text incomplete.
- Menus and screens:
  - In Etherlords II, the single-player menu no longer shows pieces of the mission selection page over its buttons.
  - The main and sub-menu buttons have the original widths, and their captions use the original gold colour.
  - Options opened from the main menu keeps the main-menu picture behind it.
  - The duel setup lists decks with the original race pictures, row height and grid, shows "-" for a random choice, and dims New, Edit and Delete when they are unavailable.
  - In Etherlords II, the campaign page no longer has an extra Hall of Fame button, the campaign choice opens with no campaign chosen and the original captions, and the campaign map sits where the original draws it.
  - In Etherlords I, the campaign legend keeps the original title and type, and a mission's objectives use the original headings and colours.
  - The credits' copyright lines sit where the originals place them.
  - In Etherlords I, a campaign mission's information page shows the mission's players, with your own slot marked, as the original does.
  - In Etherlords II, the campaign map shows the route already travelled as grey dots, the current chapter's route drawn dot by dot in red, and the hero at its end, as in the original; the map no longer scrolls.
  - In Etherlords II, the menu pages show the game version in their corner, as the original does.
  - In Etherlords II, Network game opens the original five-button page directly.
  - The duel deck list starts in the original order, fits the original's 14 rows on the panel's grid, and an empty side shows the original "?" portrait.
  - In Etherlords II, the credits are laid out as in the original, with gaps between entries and text fading at the top edge, and they fade back to the menu at the end. Their text is drawn crisp with a solid shadow, as in the original.
  - In Etherlords II, the Encyclopaedia sits where the original places it, over the main-menu picture with the version line, and its lists use the original gold type and layout: centred creature names, the enchantment and sorcery descriptions under their names, the scroll-bar marker and the original tooltip frames.
  - The duel deck list uses the original colours: available decks in white, decks above the resource level in grey and the random choice in gold.
  - In Etherlords II, Options opened from the main menu shows the version line, as the original does.
  - Tooltips appear beside the pointer at the original's offset instead of under it.
- Settings:
  - A new Anti-aliasing choice in the remake settings smooths the edges of the 3D map and battle scenes. Automatic uses 2× smoothing unless the graphics are rendered in software; it can be set to Off, 2× or 4×.

## 0.2.3

- Battles:
  - In Etherlords I, most creature abilities now show their original spell effects and sounds: the Beholders' gaze, the Fingus spits, the Lamias' draws, the Mantises, the walls, the Halos, the Razor Men's sacrifice, Rain of Stone, Burnout, the Repair Station and many more. River and Swamp Halo draw their ether stream from the opposing hero to their own, as Sea Halo does.

## 0.2.2

- Interface:
  - The credits of both games use the originals' Arial lettering and sizes instead of a serif face.
  - In Etherlords II the specialisation lists' scroll thumb sits under the arrows and travels between them as in the original.
  - The ring under a selected or hovered hero on the map has the original's size in both games (it was drawn too small); in Etherlords I this also applies to roaming creatures.

## 0.2.1

- Battles:
  - In the first game, Overload, Enfeeblement and Second Birth now show their original cast effects and sounds.
  - In both games, Overload's weakening at the end of each of its holder's turns is shown on the creature.
  - Spell and hit sounds and map sounds are placed left or right by where they happen on screen, as in the originals, and follow the Reverse stereo option. In the first game, building sounds also fade with distance as in the original.
- Replays:
  - Etherlords II replays recorded by the original game play every kind of recorded action, including hero abilities, every spell target, surrender, and spells cast by battle scripts.
- Interface:
  - Interface text uses the originals' Arial lettering instead of a serif face: the Etherlords II map panel and its screens, and the shared menus, duel, options, mission, replay and encyclopaedia screens in both games. Text is sized as in the originals. The main menu buttons keep their original serif.
- Fixes:
  - Loading saves or starting chapters many times in one session no longer uses more and more memory.

## 0.2.0

- Platforms:
  - Every version, including Windows, Linux and macOS, can import the GOG installer (`setup_etherlords*.exe`) or a data pack directly; the installer is unpacked without being run.
- Battles:
  - Combat resolution plays as in the originals: attackers run to the fight one after another, blows and hits are timed like the games', and the first blow and the winner get their close-ups.
  - Many more spells, creature abilities and artifacts now show their original effects and play their original sounds, with sound fading by distance.
  - The hand rail works like the originals: one icon per card with the remaining charges (runes in the first game) in the original digits, drawn cards enter at the left and returned cards at the right, new cards drop in and the rail scrolls to show them.
  - A held right button previews a character's spells and abilities on the strip; the hand and artifact lists use the original look.
  - Computer opponents plan their turns closer to the originals, including how the second game's computer counts on specialisation.
  - The first game deals opening hands the way the original does.
- Campaigns and maps:
  - Ground shadows under buildings and terrain objects, unexplored mist closer to the originals, and opened runestone barriers sink into the ground instead of vanishing.
  - The second game's message panel, loot reports, carried-card cursor and inventory and shop tooltips follow the originals.
  - The first game's trade dialog.
  - Fixes for quest states and saves found while checking every authored quest of the second game.
- Fixes:
  - Kobold models display correctly.
  - Several options that had no effect now work as in the originals.

## 0.1.0

First public preview.

- Engine:
  - One engine plays both Etherlords and Etherlords II from your own game files. Each game keeps its own rules, files and saves; either one is enough, and both can be installed together.
  - Reads the original models, textures, animations, terrain, music, sounds, videos, texts, maps, campaign files and scripts. Nothing from the games is included.
- Campaigns:
  - Both campaigns of each game are playable, with the original maps, dialogue, scripted events, shops, buildings, resource sites, heroes, experience, level-ups and spellbooks.
  - The first game's single missions and the second game's tutorial are available.
  - Campaign and mission saves, quick save and quick load.
- Battles:
  - Original creatures, spells, abilities, enchantments, artifacts and battlefields of both games, with automatic combat and computer opponents.
  - The original Duel screen with presets and the hero editor, practice battles, local hot seat, and Etherlords II duel replays.
  - Automatic battle camera: spells, the first blow of a fight and the winner get close-ups along the games' own camera tracks. The Camera dynamics option sets how often they happen, and the numbers over creatures can be hidden during close-ups.
- Interface:
  - The original main menu, campaign, mission, save and load screens, Options, map interface and battle screen, using the games' own art and texts.
  - Reversed stereo option for speakers or headphones with swapped channels.
- Platforms:
  - Windows (x86-64), Linux (x86-64) and macOS (Apple silicon and Intel) packages.
  - Browser version: import the GOG installer, the installed game folder or a data pack once; the files stay in the browser's storage on your device.
  - Android preview: import the GOG installer or a data pack into the app.
  - `tools/prepare_game_data.py` makes a data pack from an installed game.
- Known gaps: some spell effects, several options, a few English messages, approximate computer opponents, no network multiplayer, no videos in the browser and basic touch support. See the README for details.
