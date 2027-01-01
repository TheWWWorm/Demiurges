---
title: Duel
category: modes
order: 30
summary: Presets, the hero editor, multiplayer and replays
---
A duel is a single battle between two heroes, outside the campaigns. Open it from **New Game › Duel** (Etherlords) or **Single › Duel** (Etherlords II).

## Choosing heroes

Each side picks a **preset**: a ready-made hero with race, level, skills, specialisation, spells, runes (Etherlords) and artifacts. The games' own presets are joined by those you make yourself. **Random** picks a preset of the current resource level.

## The hero editor

The editor changes a preset. Everything costs resources, and the total must fit the chosen **resource level**:

- Etherlords: resource levels 1–5, hero levels 1–15. Each further copy of the same spell costs more.
- Etherlords II: resource levels 1–3, hero levels 1–13. The bag holds 16 spells with at most 4 copies of one.
- Up to five skills and five artifacts.

In Etherlords II, **Randomize** beside the preset name builds a random hero the way the community's random deck generator does. It picks a random race, skills and an artifact, and keeps the hero level you set. It fills the deck mostly with cantrips and common spells and the reserve with rare, unique and colourless spells, mixing every colour. The preset uses resource level 6, which allows any colour without a budget. Press it again for another deck, then save it like any other preset.

## The match

Set the number of rounds (1–99, all of them are played) and the arena, or **Random** for a new arena every round. A coin decides who attacks first in each round.

In Etherlords II, the remake records a duel win in the local **Hall of Fame** under **Duels**. The winner earns 100 points per round won. Open the Hall of Fame from **Single › Mission** and use its switch button to reach the duel table.

## Emotes

In a duel against another player over the network, or against the **Smarter** computer, heroes and creatures can speak in a bubble at their portrait. To speak yourself, press and hold on your own portrait or press **T**, then choose **Greetings**, **Well played**, **Thanks**, **Wow!**, **Oops** or **Threaten** (keys **1** to **6**).

Press and hold on your opponent's portrait and choose **Mute** to stop seeing what they say, for all rounds of a network match. **Unmute** is in the same place. A short click on either portrait does what it always did.

The computer now and then greets you, praises a strong turn and admits a bad one of its own. When it is far ahead and has just turned the duel, it may be drily polite. It judges the battle as the **Smarter** computer reads it, by how much a turn changed the chance to win. The Easy and Original levels don't speak.

The creatures you fight on the map speak at the **Smarter** level too, and you can speak to them. Each kind has four lines of its own. After those it borrows the words of its faction's heroes.

In network play both players need 0.55.0 or later; on a shared strategic map its host does too. The option **Emotes** (Options, Interface) turns all of this off.

## HotSeat

Two players can play on one computer (**HotSeat**). A message between turns tells the next player to take the seat.

## Network duel

Open **New Game › Multiplayer › Duel** in Etherlords or **Multiplayer** in Etherlords II. Both players need the same Demiurges version and game edition. Under **Hero preset**, each player can pick a hero supplied with the game or a custom hero saved in the Duel editor. The game shares the preset automatically when you connect.

The host sets the arena, **Resource cap**, and **Rounds**, chooses a hero, then presses **Host**. Both heroes must be at or below the cap. In **LAN**, the waiting duels show their cap next to the arena. Select a duel and press **Join**, or enter the host's address and UDP port (27184 by default) in **LAN** or **TCP/IP**. After connecting, the guest sees the host's settings, picks an eligible hero, and presses **Ready**. For play over the internet, the UDP port must be reachable from the other player's network, or choose **Online room** under **Connection** in **TCP/IP**: the host gets a six-letter room code (copied to the clipboard) and the guest enters it instead of an address. No ports need to be opened, and the browser version plays online this way. If the guest's connection drops during a duel, the host waits two minutes; the guest can join again the same way and the duel continues where it stopped.

Network matches play all scheduled rounds (1–99). After each round, both players confirm the score screen to start the next battle with their chosen heroes. In Etherlords, the higher-level hero opens the first round. A coin toss decides who opens when their levels are equal and in all Etherlords II matches. The first attack alternates each round in both games. Use the desktop or Android game for network play.

Once connected, use the chat field in the lobby to talk to your opponent. In battle, press **Enter** or select **Chat** to open the conversation. Press **Enter** to send and **Esc** to close the panel. Messages stay with the current match across rounds.

In Etherlords, new messages appear at the top of the battlefield. Press **~** to read the match transcript in the console. In the general Options tab, clear **Show chat** to hide the brief battlefield messages. The transcript stays available in the console.

In Etherlords II, use **New hero** or **Edit hero** from the network lobby to open the Duel editor. Hosts can edit before hosting, and guests can edit while choosing a hero. The editor follows the current resource cap. Saving selects the new preset in the lobby.

In Etherlords II, the host can set **Turn limit (s)** to 10–3600 seconds, or leave it at 0 for unlimited play. Attack and defence each get a fresh clock. At zero, the active player ends the phase with their current attack or defence choices.

If the connection drops during a duel by room code, the game reconnects by itself for up to about two minutes and the duel goes on where it stopped. Both players can leave the game open and wait.

Between Etherlords II rounds, select **Change deck** on the score screen if your hero has reserve spells. Select one spell in each column and swap them. The deck stays at 16 spells, with up to four copies of each spell. The host can set a separate **Deck change (s)** limit of 10–3600 seconds, or 0 for unlimited. When time runs out, your staged deck is confirmed for the next round.

### Rated games

**Multiplayer › Master server** in Etherlords II and **Multiplayer › Duel › GameSpy** in Etherlords find opponents for you and keep your rating. The ratings follow the rules of the server Etherlords II had; the first game never had ratings of its own. Choose a nickname once, for both games; no e-mail or password is needed. Then press **Find an opponent**. When one is found, both players have 20 seconds to accept.

- **Duel** is played with a hero of your own, up to resource level 3 in Etherlords II and 5 in Etherlords, first to two wins, with 120 seconds for each phase. Etherlords II also has **Blind**, **Random Blind** and **Round Table** with the rules below.
- Etherlords II has three ratings: for duels, for Blind and Random Blind together, and for the Round Table. Etherlords duels have a separate one. Each starts at 100. Your level comes from your rating, and the winner takes the loser's stake: 25 points at the start. A rating never falls below 100.
- The search begins with players of your level and widens the longer you wait. A Round Table starts with eight players, or with four after half a minute.
- **Play the computer** starts the chosen mode against the computer, by the same rules and with a hero as rich as yours in **Duel**. It needs no connection and does not change your rating. For the Round Table it opens a table of your own, where computer players take the empty seats.
- **Stop looking** ends the search at any time, also while the connection is down. While a found duel still waits for the other player, **Leave the duel** ends it and nothing counts.
- Leaving a rated game that has begun counts as a loss. If your connection drops, the game tries to bring you back. If the two players' results contradict each other, the game does not count.
- Only the first five rated games a day between the same two players count.
- **Copy key** lets you use the same account on another device. Whoever has the key has the account. **Delete account** removes the nickname and its ratings for good.

The server keeps the nickname, the ratings and the results, and for the Ether Expedition the choices of your last journey to beat each act's guardian and of your best results on the scoreboards. **Delete account** removes those too. Games by room code, on a LAN or by address are never rated, and neither are strategic games.

### Round Table

Etherlords II's draft tournament for four or eight players. Choose **Mode › Round Table** in **Internet** and press **Host**; the others enter the table's code (it begins with T-) to join. Computer players take the seats still empty when you start.

1. **Draft.** Everybody opens a pack of 72 cards and five skills, takes one, and passes the pack on. Click a card to mark it, and press OK or click it again to take it. The time for a choice shrinks from 20 seconds to 8. If it runs out, the marked card is taken.
2. **Deck.** You have five minutes to build a deck of 16 from the cards you took, with any race they allow, and two minutes before each later match. Your hero is level 10 with the best five skills you took.
3. **Knockout.** Each match goes to two wins, with 40 seconds a turn. A drawn match puts both players out.

If you lose the connection, the game takes you back to your seat; meanwhile the table chooses for you. The table closes if the player who opened it leaves.

### Blind and Random Blind

Etherlords II's master server had two modes in which nobody brings a hero. Choose one under **Mode** when hosting. The guest joins as usual and needs no hero preset.

- **Blind** (Вслепую): both players get the same 72 cards.
- **Random Blind** (Втемную): each player gets 72 cards of their own.

The cards are 10 cantrips, 21 common, 21 rare and 20 unique spells drawn at random, so some repeat. Both heroes are level 10 and have the same five random skills. Resources is always one of them. There are no artifacts.

You have five minutes to choose a race, a specialization and 16 cards. The game starts you with a suggested deck. Click a card in the reserve and then one in the deck to change them over, or drag it. The number under each race shows how many of your cards it can use. A deck holds cards of its race and white ones, with up to four copies of each. When time runs out, the deck on the screen is played.

The first to win two rounds wins the match, and a drawn round counts as one of the three. Turns last two minutes. Between rounds you have two minutes to change anything, the race included.

## Strategic multiplayer

In Etherlords, two to eight people can play on one map; the map decides how many castles there are. Open **New Game › Multiplayer › Strategy**, then choose **Local Network** or **Internet**. The host chooses an original map and opens a room. On a LAN, select a waiting match under **LAN games** to fill in the host’s address and port. You can also enter the address and UDP port (27186 by default) directly. In **Internet**, **Online room** under **Connection** works the same way as for duels: the host gets a room code and the others enter it. Everybody needs the same Demiurges build and original map.

In the room everyone takes a castle, can write to the others, and ticks **I agree**. The host can remove a player and starts the match once all have agreed. The computer leads the castles nobody took. Nobody can join a match that has started.

You can give movement orders, take resource sites, pick up artifacts and scrolls, assault castles and fight battles. During planning, every commander can edit spellbooks, learn offered skills, and rearrange or exchange equipment between their own adjacent heroes. The hero screen can dismiss a hero with confirmation. A commander who still has a castle can continue after dismissing their last hero. All commanders commit their orders with **End Turn**, then the host resolves one shared night. A line on the map says whom the night still waits for.

Battles are fought one after another. Those who are not in a battle stay on the adventure map and see when it starts and ends. The night resumes after the battle settles. A commander whose castle has fallen can watch the others or leave. The last ones standing win, allies together.

An adjacent hero can open a laboratory or component portal their commander owns. Orders to visit other shops resolve at night. The night waits for the visiting commander to finish each shop dialog. Owned shops can be upgraded through the buildings list.

Orders to enter forts also resolve at night. During planning you can upgrade a fort you own from the buildings list or release its garrison. The hero returns immediately to the tile used to enter.

If a guest leaves during a night shop visit, the match goes on. Captures and completed purchases stand, and that guest's unconfirmed purchases are cleared.

Some maps start players with castles and no heroes. Open **Global Spells** and produce **Summon Recruit**. Once you have invested enough ether, confirm **Cast** to recruit a hero at your castle. Other available global spells use the same prompt, with a choice of target when needed. Cancel production to recover its material cost, or dispel one of your active spells from **Global Spells** or the affected hero's screen.

**Remote Use** lets a hero trade at an explored laboratory or component portal from anywhere on the map. The hero stays put and the shop keeps its owner. The others can keep planning while you trade.

Open **Diplomacy** to propose peace terms to any commander, counter an offer, or trade resources. Use the inbox and outbox to read, decline, or withdraw offers. Resource trades settle immediately when both commanders can pay. Accepted peace terms and broken alliances take effect at the next dawn.

When hosting, set **Adventure time limit** in seconds or leave it at zero for unlimited planning. The clock starts when everybody has loaded the new day. At zero it ends any uncommitted turns, dismisses open planning windows, and refunds the materials for a ready global spell while keeping the ether spent.

**Combat time limit** sets a separate countdown for each attack and defence phase. At zero, the active player ends the phase with their current choices. Leave it at zero for untimed combat. Saved matches keep both limits and start a fresh adventure clock.

The host can use **Save** or **F5** while everybody is still planning. To resume, choose **Load** in the Strategy lobby, pick the save, and host it. The others join again as for a new match and take a castle in the room; the computer leads the castles of those who don't come back. The saved day and queued orders carry over. Everybody must confirm **End Turn** again.

During a live match, **Load** and quick load are unavailable on the map. If a guest quits or loses the connection, the computer takes over that castle and the others play on; there is no way back into the running match. A guest who leaves in the middle of a battle against another commander loses it. The match ends if the host leaves. Once all guests are gone, the host can keep playing alone and resume that match from **Load** without waiting for anybody.

## Ether Expedition

Choose **Expedition** on the main menu with Etherlords II installed. Compare the starting spellbooks and hero stats before choosing a preset, then take it through three branching acts. The connections between rooms vary by run. Pick a room on the map to see its opponent, life and level on the right, and choose **Inspect their book** to read their spells before you fight. You start every duel at full life. At a battle reward, pick a spell and then its place in the book at the bottom of the screen, or choose **Grow stronger instead** for 2 maximum life. You can also drag the spell there. Elite battles and the first two guardians offer extra choices, with priority given to rare and unique spells. Camps let you gain maximum life or remove a spell. From Act II, you can use a camp to replace one spell with a faction spell that removes enchantments. At the Wayside Spring, you can borrow a one-charge artifact for your next duel. It expires after that duel even if unused. The first two guardians can vary between runs. Pick the guardian at the end of the road to read a preparation tip, and choose **Inspect their book** for the life, level and starting spellbook. You can scout the last guardian from the first act and draft spells for that fight. Defeating the last guardian wins the run.

Expedition opponents with a placement on an original campaign map use an arena from that terrain. The room seed keeps the arena choice consistent across reloads. The last guardian is [White Lord](white-lord) in his citadel or a campaign hero of another race who got there first: Konnar, Mirabell, Alpha-100F "Steel" or Eileen. You never meet the hero of your own race there, unless they beat you in your last journey.

New runs give priority to opponents you have yet to face in the act. Reachable room previews match the battles you enter, and older runs keep their original matchups.

You can scout the next rooms while choosing a reward, resolving an event, or resting at camp. Select **Inspect spellbook** to see an opponent’s starting cards, skills, and specialization before making your current choice.

Battle rewards in new runs offer a creature, a sorcery or enchantment, and a third spell when eligible cards are available. The first two slots favor your faction. In the first two rooms, the creature slot prioritizes spells that cost at most three ether. Elite and guardian rewards still offer extra choices.

The top bar shows the run seed. To replay a route, enter that number in **Seed** on the Expedition start screen and choose the same starting spellbook. Leave the field empty for a random route.

Open **Journey log** on the route or results screen to see which rooms you visited in each act. The log survives a checkpoint reload. Earlier acts in older checkpoints may lack room details.

The results screen lets you inspect your last opponent and review the round and remaining enemy life when recorded. **Retry this seed** starts a fresh run with the same starter, seed, and route rules. Your new choices still shape the run.

Seven difficulty levels stand on the start screen, from **Traveller** to **Trial VI**. Each trial keeps the rules of those before it and adds a rule: opponents at full life, dearer merchants with shorter rests, hardier opponents, more experienced ones, stronger guardians and, last, the final guardians at full strength. On Traveller, opponents of the first two acts have 20% less life. All levels are open from the start. A win turns the level's medal gold for that hero.

Wounds do not follow you from one duel to the next. What the road changes is your maximum life: resting at camp adds 4, and merchants, events, rewards and some relics add less. Bargains paid in blood lower it for the rest of the journey, but never below 10.

In the third act opponents bring inscriptions of their own, and elites a champion. The scout lists them.

The opponent who defeats you, or to whom you concede, waits in your **next journey**, marked in red on the road as a **returning enemy**. After beating them you find the body of your last hero and may take any one page of that spellbook, with its inscriptions. Whoever stops you next takes their place.

If the same returning enemy beats you **three times**, they wait at the start of the next journey instead, with advice, one of their cards (you choose from up to three) and 10 maximum life. On that road you do not have to face them. Should they ever defeat you again, they return as an enemy like any other.

Whoever beats an act's guardian may hold that gate on a later road, with the book, inscriptions, champion, relics, powers and life they had at that moment. This can be your own hero or **another player's**; both bear their player's name. The scout shows everything they bring. When you first enter the Expedition, the game asks for a nickname, the same one the rated games use. Without a connection you can play at once: the name is registered later, and only heroes already received can come. **Rivals** on the start screen explains this and shows your name.

Three **Portal Shards** can be found on the way: one at a camp instead of resting, one in a treasure room instead of a relic, one with an elite who fights stronger for it. With all three, a **Portal** opens behind the last guardian. The journey counts as won even if you stop there. Beyond wait a camp and a merchant, an elite of the [Pale](pale), and [Diamanda](diamanda), who keeps the Portal. She is the hardest duel of the Expedition: she fights with creatures of the Pale and the four great dragons, rises once after death and grows stronger with every trial.

The **daily road** on the start screen is the same for every player until midnight UTC: hero, deck, route, level and three rules of the day: one for both heroes, one in your favour and one against you. On two days of three the deck is made for that day and cannot be had otherwise. You can take it as often as you like. It opens no books, earns no medals and has neither a returning enemy nor other players' heroes. Your best result of the day goes to the day's scoreboard.

Every journey earns **points**: 10 for a room passed, 40 for a duel won and up to 28 more for a quick one, 30 for an elite, 150, 300 and 450 for the guardians and 500 for the whole road. Each trial adds 20%. The results screen shows how they add up. **Records** on the start screen has today's scoreboard, the best journeys of all players, and **My daily roads**: the date, how far you came, your points and who stopped you. Scoreboards need a connection and a nickname; a result earned offline is sent later.

**Past journeys** lists your last 50, with the book, the relics and the seed of each.

A spell can carry an **inscription**. **Cast** works when you play it from your hand, **Death** when the creature dies: draw a card, gain ether, summon a small creature, damage the enemy hero or every enemy creature, and more. Inscriptions come with battle rewards, from merchants, at camps and from the **Page Engraver**. An inscription works on every copy of its spell, and a spell can hold one of each kind. Point at a card in a duel to read what it carries.

Point at a **relic**, yours or one on offer, to light up the cards of your deck that it works on. Underlined words in the texts of items have a meaning of their own: hold **Alt** over one to read it, or keep a finger on it on a touch screen.

A creature with a Death effect bears a small gravestone under its numbers. Point at the creature to read what will happen.

Your book can hold spells of **all four races**. Elites and guardians always offer one from another race, battles, merchants and the **Motley Cart** sometimes. After the study path you may take a **folio**: three pages of one kind, such as gases, fire, sacrifice or healing, in place of three others. Rewards and merchants then bring more pages of the kind your book holds. At a camp or a merchant, **Look for similar pages** lets you choose that kind yourself, for free.

The **Beast Handler**, or a camp, can make one creature of your book your **champion**. It arrives stronger each time and grows after elites and guardians. A creature that costs more can grow further.

Some relics are made to build a book around. They raise the **potency** of your spells (damage, healing, enchantments on creatures, every kind of Hunger, gases and toxins, and each use of a spell with Recycling; a raised number stands between asterisks in the text of the spell), strengthen one race, cheap creatures or great ones, repeat your inscriptions, or reward a book of only a few pages. The rarest come from guardians, and now and then from elites and treasure rooms.

Starting in Act II, you can spend a camp visit learning or improving a combat skill. Training lasts for the rest of the run. You can train twice per expedition and review the skills you earned with **Open the book**. Each training choice shows the effect of its next rank.

Guardian scouting shows the skills and specialization used in the fight. Select the specialization to read how it works in the in-game wiki.

At the Spellwright’s Mirror, you can give up 2 maximum life to exchange an offered common spell or cantrip for a rarer spell of the same type. Compare both spells and their ether costs before you confirm. The exchange replaces one copy and keeps your spellbook the same size.

From Act II of a new run, the Abandoned Laboratory can offer a keepsake for 3 maximum life. You can carry one keepsake at a time. It starts each duel with one charge, and it lies with your gear at the bottom of the screen.

From Act II, a new run can also encounter the **Bridge Warden**. Inspect the opponent's starting spellbook before accepting the duel. A win earns an elite reward, a loss ends the expedition, and walking away lets you continue the route.

Choose **Open the book** to see your spells by ether cost, the number of copies, and the average base cost. When replacing a spell, pick the outgoing page in the book at the bottom to compare it with the reward before confirming.

Press **Esc** to step back from the deck or spell comparison. From the list of spells to replace, **Esc** returns to the reward offers.

The game saves when you enter a room, make a choice, or finish a combat action. If saving a battle result fails, choose **Retry save** to keep the result before continuing. **Resume expedition** restores the current room, including the battlefield, hands, and phase of an unfinished duel. Older room-only saves resume from the duel's opening.

If you have an unfinished run, **Begin expedition** asks before replacing it. Choose **Keep saved expedition** to return to the starter and seed you entered.

## Replays

Etherlords II duels can be saved and watched again (**Replay** on the Duel screen). After a completed local or network match, choose **Save duel replay** on the final score screen. The game writes one replay per round and includes each round's starting decks and both players' combat actions. Network replays open from the recording player's side. The engine reads the original replays and writes its own.

See [How a battle works](combat).
