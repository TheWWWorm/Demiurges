# Expedition writing and its wiki sources

This document maps the current Expedition writing to the repository's English and Russian wiki. It covers the 19 encounter scenes, 38 event endings, 12 passive relics, four original keystones, 12 study paths, 13 scouting descriptions, and the ten guardian powers added in rules version 13. The Shrine of Knowledge scene and early Spirit offers were added in rules version 14. Version 15 adds the Artifact Constructor encounter and a six-recipe selection of charged artifacts, with linked assembly and recharging services.

The encounters, items, study labels, and journey are **new Expedition fiction set in the Etherlords world**. The wiki supplies the peoples, places, customs, objects, and printed magic. It does not describe these particular meetings, NPCs, transactions, or passive items. An original object used as an inspiration is not a claim that its campaign effect has changed.

The mode's gold economy, active-book range, reserve, recipes, persistent relics, and guardian-reward system are Expedition rules. They are not presented here as the original adventure rules. For the actual mode rules, see [the expansion guide](expedition_expansion.md).

## Source policy

- Use `wiki/en` and `wiki/ru` for setting and story. Read both editions instead of translating proper names by guesswork.
- Use the exported pages in `public/wiki/data/en/pages` and `public/wiki/data/ru/pages` for displayed spell, creature, skill, rarity, and ability terms. These exports are built from the repository's wiki/catalog material.
- Prefer the Etherlords II column when a card or skill changed between games. Keep Etherlords I-only references identified as older-world inspirations.
- Do not invent dialogue for a named campaign hero or transfer their canonical deeds to a random Expedition starter. The new NPCs below remain unnamed.
- Keep exact costs, caps, targets, and consequences in the choice or ability rules. Scenes and endings establish the situation; receipts report the resource changes.

No wiki article or exported catalog is changed by this writing pass.

## World and terminology

| Term or boundary | Source and decision |
| --- | --- |
| Four ethers and peoples | Red/Chaots, blue/Kinets, green/Vitals, black/Synthets. The descriptions use the race names as well as colors. World: [EN](../wiki/en/story-world.md) / [RU](../wiki/ru/story-world.md); peoples: [EN](../wiki/en/story-peoples.md) / [RU](../wiki/ru/story-peoples.md). |
| White Lord / Белый Лорд | Use the established Russian name, not Белый Владыка. [EN](../wiki/en/white-lord.md) / [RU](../wiki/ru/white-lord.md). |
| Heroes and combat | Heroes fight through spells and summoned creatures. The bridge and arena scenes do not turn a hero duel into a weapon fight. [EN](../wiki/en/story-world.md) / [RU](../wiki/ru/story-world.md). |
| Halo / Нимб; Spirit / Призрак | Use the exported race and card names. Дух Войны remains the name of SPWR, not the creature race. RVHL: [EN](../public/wiki/data/en/pages/card-rvhl.json) / [RU](../public/wiki/data/ru/pages/card-rvhl.json); WRSP: [EN](../public/wiki/data/en/pages/card-wrsp.json) / [RU](../public/wiki/data/ru/pages/card-wrsp.json); SPWR: [EN](../public/wiki/data/en/pages/card-spwr.json) / [RU](../public/wiki/data/ru/pages/card-spwr.json). |
| Treant / Древень; Abomination / Исчадие; Mechos / Мехос | These catalog terms remain valid even where narrative articles also use a paraphrase such as трент. TNSA: [EN](../public/wiki/data/en/pages/card-tnsa.json) / [RU](../public/wiki/data/ru/pages/card-tnsa.json); BRAB: [EN](../public/wiki/data/en/pages/card-brab.json) / [RU](../public/wiki/data/ru/pages/card-brab.json); BRMC: [EN](../public/wiki/data/en/pages/card-brmc.json) / [RU](../public/wiki/data/ru/pages/card-brmc.json). |
| Restless / Неутомимый; Haste / Готовность | Restless avoids resting after an attack. Haste allows a newly summoned creature to act. The Aviaks and Halos text refers to Restless. [EN](../wiki/en/abilities.md) / [RU](../wiki/ru/abilities.md); SPWR: [EN](../public/wiki/data/en/pages/card-spwr.json) / [RU](../public/wiki/data/ru/pages/card-spwr.json); HOPR: [EN](../public/wiki/data/en/pages/card-hopr.json) / [RU](../public/wiki/data/ru/pages/card-hopr.json). |
| Trample / Кровожадный; Lifetap / Вампир | These are distinct abilities. Vampire Bat itself uses an activated drain, scaled by friendly bats; its path does not describe that action as Lifetap. [EN](../wiki/en/abilities.md) / [RU](../wiki/ru/abilities.md); VBAT: [EN](../public/wiki/data/en/pages/card-vbat.json) / [RU](../public/wiki/data/ru/pages/card-vbat.json). |
| Resources / Ресурсы; Suppression / Сглаз; Concentration / Медитация | Do not derive player-facing names from internal codes such as PRVD. PRVD: [EN](../public/wiki/data/en/pages/skill-prvd.json) / [RU](../public/wiki/data/ru/pages/skill-prvd.json); SUPR: [EN](../public/wiki/data/en/pages/skill-supr.json) / [RU](../public/wiki/data/ru/pages/skill-supr.json); CONC: [EN](../public/wiki/data/en/pages/skill-conc.json) / [RU](../public/wiki/data/ru/pages/skill-conc.json). |
| Crystal Ball / Огненный Кулак | CRBL has these different printed English and Russian names. It grants First Strike; it is not the map-observation Ocularis Orb. CRBL: [EN](../public/wiki/data/en/pages/card-crbl.json) / [RU](../public/wiki/data/ru/pages/card-crbl.json). |
| Pale and bright aspects | English uses aspects; Russian uses Бесцветный План and Эфирный План. The lore location Outer Plane / Иной мир is a separate concept. [EN](../wiki/en/pale.md) / [RU](../wiki/ru/pale.md); OEXC: [EN](../public/wiki/data/en/pages/card-oexc.json) / [RU](../public/wiki/data/ru/pages/card-oexc.json). |
| Runes, charges, artifacts, and relics | Original Etherlords runes and Etherlords II per-duel charges are distinguished. Charged battle artifacts remain artifacts; the new passive Expedition items are relics. [EN](../wiki/en/runes-artifacts.md) / [RU](../wiki/ru/runes-artifacts.md). |
| Original resources and Expedition gold | The original Etherlords II adventure uses Plants, Stones, and Frozen Flames. Gold is the mode's spending convention, not a newly asserted original resource. [EN](../wiki/en/map-objects.md) / [RU](../wiki/ru/map-objects.md). |

## Encounters and their endings

All rows below describe adaptations. A place or custom in the source is canonical; the unnamed visitor and exact service in the Expedition scene are new. Keys such as `M31_S01` are entries in the games' own text tables; dialogue keys drop the `MV_` prefix. Events 1–3, 7, 11–16 were renamed when invented settings were replaced; resumed runs show the same new titles. The saved outcome keys use existing event/action identifiers and do not grant any effect beyond the run's resolved choice.

The Warden and Veteran can come from different combat templates. Their scenes therefore identify the venue, not the opponent's race. No special access to the actual Spring of Life is claimed: that sanctuary is in the Forbidden Grove and admits initiates only.

| Scene | Established motif and adaptation | Endings covered | Exact sources |
| --- | --- | --- | --- |
| 0 · Wayside Spring / Придорожный источник | A hermit who works with plants and stones: Rulana the Hermit (`M11_S02_P05`, `M11_S06`). Mandrake Root is an Etherlords resource (`T_RESOURCE_NAME_1`) and is a root. The rite follows the hermit of the forest hut (`BldngE2Green2`). The meeting and services are new. The Book of Life has one mention (`MT_G0_DESC`). | `0:recover`, `0:trade`, `0:borrow` | [EN](../wiki/en/vitals.md) / [RU](../wiki/ru/vitals.md); [EN](../wiki/en/map-objects.md) / [RU](../wiki/ru/map-objects.md) |
| 1 · The Magic Mirror / Магическое зеркало | A magic mirror by the Western Castle shows distant places (`M23_S02_P02`); Blackthorn Fortress has a magic bowl that does the same (`M11_S02_P02`). Showing a spellbook is new. | `1:craft`, `1:purge`, `1:echo` | [EN](../wiki/en/kinets.md) / [RU](../wiki/ru/kinets.md); [EN](../wiki/en/story-el2.md) / [RU](../wiki/ru/story-el2.md) |
| 2 · Shrine of Nature / Святыня Природы | The Etherlords II map object where heroes pray for Nature's blessing (`BldngE2Green8`). "I swear by the Forest" is a Vital oath (`M52_S02`). The blood price and herbs are Expedition services. Neither game has a totem. | `2:oath`, `2:mend` | [EN](../wiki/en/map-objects.md) / [RU](../wiki/ru/map-objects.md); [EN](../wiki/en/vitals.md) / [RU](../wiki/ru/vitals.md) |
| 3 · Abandoned Laboratory / Покинутая лаборатория | Synthet laboratories lost to the Pale Rust (`M43_S01_P06`–`P09`) and the Artifact Recharger / Реконструктор Артефактов. The life cost is an Expedition rule; the original object does not hurt its visitor. | `3:keep`, `3:mend`, `3:recharge_artifact` | [EN](../wiki/en/synthets.md) / [RU](../wiki/ru/synthets.md); [EN](../wiki/en/map-objects.md) / [RU](../wiki/ru/map-objects.md) |
| 4 · The Bridge Warden / Страж моста | Bridges over a lake raised by enemy magic (`M21_S02_P02`) and a Kinet who guards one (`M21_S12`). The optional duel is new. | No additional ending: the duel uses its battle result. | [EN](../wiki/en/kinets.md) / [RU](../wiki/ru/kinets.md); [EN](../wiki/en/story-el2.md) / [RU](../wiki/ru/story-el2.md) |
| 5 · Caravan in the Mist / Караван в тумане | A Vital spell merchant says enemies keep cutting the Eastern Tract, the main trade road (`M13_S18`). The wagon is the first game's Trader's Wagon (`BldngTraderWagon`). Getting lost is new. | `5:caravan_guide` | [EN](../wiki/en/map-objects.md) / [RU](../wiki/ru/map-objects.md); [EN](../wiki/en/vitals.md) / [RU](../wiki/ru/vitals.md) |
| 6 · The Lost Courier / Заблудившийся курьер | Kinet envoys carry invitations to the Council of Sixteen (`M31_S01`). The broken cart and the contract are new; this is not Mirabell. | `6:courier_contract`, `6:courier_wages` | [EN](../wiki/en/kinets.md) / [RU](../wiki/ru/kinets.md); [EN](../wiki/en/story-characters.md) / [RU](../wiki/ru/story-characters.md) |
| 7 · The Chaot Forge / Хаотская кузница | Hregar the smith, to whom a Chaot takes Synthet remains to polish his buckles (`M22_S04_P01`), and the hammer tempered in the flame of Chaos (`M21_S09_P03`). The smith here is unnamed; changing a spell is an Expedition service. | `7:craft`, `7:forge_train` | [EN](../wiki/en/chaots.md) / [RU](../wiki/ru/chaots.md) |
| 8 · The Wounded Cartographer / Раненый картограф | Kinet maps: the Great Map (`M31_S06`), atlases (`M31_S03`), sailing charts (`M31_S13`), and the Northern Peninsula. The mapmaker and the rescue are new. | `8:cartographer_help`, `8:cartographer_heal` | [EN](../wiki/en/kinets.md) / [RU](../wiki/ru/kinets.md); [EN](../wiki/en/places.md) / [RU](../wiki/ru/places.md) |
| 9 · The Veteran's Trial / Испытание ветерана | Chaot monster duels at the Main Arena (campaign mission 2-3) and an arena for duels (`M21_S01_P03`). The veteran's race is not stated because the opponent can vary. | No additional ending: the duel uses its battle result. | [EN](../wiki/en/chaots.md) / [RU](../wiki/ru/chaots.md) |
| 10 · The Sealed Vault / Запечатанное хранилище | Rune Stone / Рунная преграда and the key from a Warding Stone / Ключ-камень. The trader and breaking the barrier by force are new. | `10:vault_buy`, `10:vault_blood` | [EN](../wiki/en/map-objects.md) / [RU](../wiki/ru/map-objects.md) |
| 11 · The Chaot Feast / Пир Хаотов | Hellvard feasts with his warband (`M21_S02_P02`), songs of last battles (`M21_S02`), beer (`M21_S11`, `M32_S01`), feasts and shares of plunder (`M23_S25_P07`). | `11:feast_meal`, `11:feast_heal`, `11:feast_prepare` | [EN](../wiki/en/chaots.md) / [RU](../wiki/ru/chaots.md) |
| 12 · Gnome-Artificer / Гном-антиквар | The first game's map object of that name (`BldngGnomeTinkerer`). Relics and their exchange are Expedition mechanics. | `12:broker_exchange` | [EN](../wiki/en/map-objects.md) / [RU](../wiki/ru/map-objects.md) |
| 13 · Border Outpost / Застава | Vital outposts and their captains (White Stone, `M11_S02_P03`; the northern outposts, `M13_S38`). The deposit and contract are new. Neither game has a bounty board. | `13:bounty` | [EN](../wiki/en/vitals.md) / [RU](../wiki/ru/vitals.md); [EN](../wiki/en/story-el2.md) / [RU](../wiki/ru/story-el2.md) |
| 14 · The Kinet Archive / Архив Кинетов | The Vault of True Knowledge / Хранилище Истинного Знания (first game, `MT_G4_DESC`). An archivist collecting records for it is new. | `14:refocus`, `14:archive_notes` | [EN](../wiki/en/kinets.md) / [RU](../wiki/ru/kinets.md); [EN](../wiki/en/places.md) / [RU](../wiki/ru/places.md) |
| 15 · Reality Convertor / Преобразователь | Reality Convertor / Преобразователь Реальности (`BldngE2Black1`) and an engineer who collects alloy samples (`M43_S14_P01`). Converting pages is an Expedition service. | `15:craft`, `15:anvil_salvage` | [EN](../wiki/en/map-objects.md) / [RU](../wiki/ru/map-objects.md); [EN](../wiki/en/synthets.md) / [RU](../wiki/ru/synthets.md) |
| 16 · The Market Place / Торговый Район | A Kinet merchant sells his stock cheaply before the Plague reaches the district (`M33_S18`–`S19`). The free page is an Expedition rule. Neither game has a library. | `16:add`, `16:replace`, `16:reserve_add`, `16:reserve_replace`, `16:library_notes` | [EN](../wiki/en/kinets.md) / [RU](../wiki/ru/kinets.md); [EN](../wiki/en/pale.md) / [RU](../wiki/ru/pale.md) |
| 17 · Shrine of Knowledge / Святыня Знания | The Etherlords II map object, which grants a specialization. The scholar, the rehearsal and the paid copying are new. | `17:opening_spell`, `17:scholar_notes` | [EN](../wiki/en/map-objects.md) / [RU](../wiki/ru/map-objects.md); [EN](../wiki/en/kinets.md) / [RU](../wiki/ru/kinets.md) |
| 18 · The Artifact Constructor / Мастерская артефактов | A Synthet learns to make artifacts from a blank (`ArtBlank`) and a recipe (`M43_S02_P03`–`P05`, `M43_S12`). The choice of projects and the paid sorting are Expedition rules. | `18:project`, `18:constructor_salvage` | [EN](../wiki/en/synthets.md) / [RU](../wiki/ru/synthets.md); [EN](../wiki/en/runes-artifacts.md) / [RU](../wiki/ru/runes-artifacts.md) |

## Passive relics

The twelve names and effects remain the existing Expedition items. Their new second description line is a short piece of setting fiction, not a claim that the original artifact catalog contains these objects. In particular, a Purify Station fragment does not change the printed Purify spell, and a Shrine of Knowledge mark does not become a new original hero specialization.

| ID / displayed item | Setting detail | Exact sources |
| --- | --- | --- |
| `amber_seed` · Amber Seed | A gift from Vital hermits, after Rulana the Hermit (`M11_S06`). | [EN](../wiki/en/vitals.md) / [RU](../wiki/ru/vitals.md) |
| `silver_scale` · Silver Scales | Scales of a dragon from Kinet lands. | [EN](../wiki/en/kinets.md) / [RU](../wiki/ru/kinets.md) |
| `glass_compass` · Glass Compass | Kinet sailors and their charts (`M31_S13`). | [EN](../wiki/en/kinets.md) / [RU](../wiki/ru/kinets.md) |
| `hunters_badge` · Hunter's Badge | Handlers of fighting monsters at the Main Arena (mission 2-3). | [EN](../wiki/en/chaots.md) / [RU](../wiki/ru/chaots.md) |
| `merchant_seal` · Merchant's Seal | The Market Place / Торговый Район of the City of Eight Gates. | [EN](../wiki/en/places.md) / [RU](../wiki/ru/places.md) |
| `travel_rations` · Wayfarer's Rations | Roots and herbs of Vital foresters. | [EN](../wiki/en/vitals.md) / [RU](../wiki/ru/vitals.md) |
| `pilgrims_flask` · Pilgrim's Flask | Pilgrims to the Chaos Eye (`M21_S14_P04`). | [EN](../wiki/en/chaots.md) / [RU](../wiki/ru/chaots.md) |
| `aether_prism` · Ether Prism | The four suns of the World of Four Luminaries. | [EN](../wiki/en/story-world.md) / [RU](../wiki/ru/story-world.md) |
| `duelists_crest` · Duelist's Crest | The Kinet tournament in the Snowflake Maze / Снежный лабиринт (first game, `MT_B2`). | [EN](../wiki/en/places.md) / [RU](../wiki/ru/places.md) |
| `ember_purse` · Ember Purse | A Chaot's share of plunder (`M23_S25_P07`). | [EN](../wiki/en/chaots.md) / [RU](../wiki/ru/chaots.md) |
| `purifier_stone` · Purifier's Stone | The crystal of a Purify Station / Очистная Станция (`BldngTtE2Black6`). | [EN](../wiki/en/map-objects.md) / [RU](../wiki/ru/map-objects.md) |
| `twin_seal` · Master's Seal | The first game's Training Camp / Академия, which trains heroes. | [EN](../wiki/en/map-objects.md) / [RU](../wiki/ru/map-objects.md) |

## The four earlier keystones

| ID / displayed item | Setting detail and boundary | Exact sources |
| --- | --- | --- |
| `blood_crown` · Blood Crown | A Chaot vows to take no rest while enemies walk the land of Chaos (`M23_S25_P06`). Neither game has a crown; the item is a mode item. | [EN](../wiki/en/chaots.md) / [RU](../wiki/ru/chaots.md) |
| `living_heart` · Living Heart | Vitals grow their helpers (`M13_S13_P03`); treants are their creatures. | [EN](../wiki/en/vitals.md) / [RU](../wiki/ru/vitals.md) |
| `prismatic_quill` · Prismatic Quill | Handwritten invitations to the Council of Sixteen (`M31_S01`). | [EN](../wiki/en/kinets.md) / [RU](../wiki/ru/kinets.md) |
| `wayfarer_compass` · Wayfarer's Compass | The Synthet teleporter modulator (`BldngE2TeleportKit`, `M42_S01_P09`). | [EN](../wiki/en/map-objects.md) / [RU](../wiki/ru/map-objects.md) |

## Study paths and scouting

The path and tactic names are Expedition labels, not newly asserted canonical clans or formal schools. Existing IDs, faction assignments, printed cards, and encounter packages are unchanged. The descriptions name the actual peoples and printed card interactions. Study paths are named after the creatures they collect; the scouting titles in `encounters.gd` keep their own names. Version 14 changes early offer eligibility for two existing Spirits, as described below.

These rows cover twelve paths and thirteen tactical hints; Fungal Offering is a scouting package rather than a separate study path.

| Path / tactic | Rule or motif used in the text | Exact exported card sources |
| --- | --- | --- |
| `red_raiders` / `raiders` | Chaot rats and kobolds; power enhancement and Crystal Ball's First Strike. | STRT: [EN](../public/wiki/data/en/pages/card-strt.json) / [RU](../public/wiki/data/ru/pages/card-strt.json); KBWR: [EN](../public/wiki/data/en/pages/card-kbwr.json) / [RU](../public/wiki/data/ru/pages/card-kbwr.json); STRG: [EN](../public/wiki/data/en/pages/card-strg.json) / [RU](../public/wiki/data/ru/pages/card-strg.json); CRBL: [EN](../public/wiki/data/en/pages/card-crbl.json) / [RU](../public/wiki/data/ru/pages/card-crbl.json) |
| `red_cinders` / `cinder` | Chaot walls/orcs, direct damage, and Ether Breeze. Fireball and Rain of Stones are reusable enchantments in the second game, not generic once-only fire spells. | WLBR: [EN](../public/wiki/data/en/pages/card-wlbr.json) / [RU](../public/wiki/data/ru/pages/card-wlbr.json); ORSH: [EN](../public/wiki/data/en/pages/card-orsh.json) / [RU](../public/wiki/data/ru/pages/card-orsh.json); FRBL: [EN](../public/wiki/data/en/pages/card-frbl.json) / [RU](../public/wiki/data/ru/pages/card-frbl.json); RNST: [EN](../public/wiki/data/en/pages/card-rnst.json) / [RU](../public/wiki/data/ru/pages/card-rnst.json); MNBR: [EN](../public/wiki/data/en/pages/card-mnbr.json) / [RU](../public/wiki/data/ru/pages/card-mnbr.json) |
| `red_night` / `night` | Bats fly; Vampire Bat's activated drain scales with friendly bats. Wolves and weakening magic support the attacks. | BATT: [EN](../public/wiki/data/en/pages/card-batt.json) / [RU](../public/wiki/data/ru/pages/card-batt.json); VBAT: [EN](../public/wiki/data/en/pages/card-vbat.json) / [RU](../public/wiki/data/ru/pages/card-vbat.json); NWLF: [EN](../public/wiki/data/en/pages/card-nwlf.json) / [RU](../public/wiki/data/ru/pages/card-nwlf.json); WEAK: [EN](../public/wiki/data/en/pages/card-weak.json) / [RU](../public/wiki/data/ru/pages/card-weak.json) |
| `green_swarm` / `brood` | Bee Queen strengthens bees. Mother Tick creates Tick Warriors and grants ticks Restless. The bee-only scouting package focuses on bee support. | BEQN: [EN](../public/wiki/data/en/pages/card-beqn.json) / [RU](../public/wiki/data/ru/pages/card-beqn.json); MOTI: [EN](../public/wiki/data/en/pages/card-moti.json) / [RU](../public/wiki/data/ru/pages/card-moti.json); BEWK: [EN](../public/wiki/data/en/pages/card-bewk.json) / [RU](../public/wiki/data/ru/pages/card-bewk.json) |
| `green_grove` / `grove` | Treants pay for Regeneration; finguses do not attack and use spores. The scouting hint asks the player to count enemy ether before a trade. | TNSA: [EN](../public/wiki/data/en/pages/card-tnsa.json) / [RU](../public/wiki/data/ru/pages/card-tnsa.json); TANT: [EN](../public/wiki/data/en/pages/card-tant.json) / [RU](../public/wiki/data/ru/pages/card-tant.json); SPFG: [EN](../public/wiki/data/en/pages/card-spfg.json) / [RU](../public/wiki/data/ru/pages/card-spfg.json); GRFG: [EN](../public/wiki/data/en/pages/card-grfg.json) / [RU](../public/wiki/data/ru/pages/card-grfg.json) |
| `green_venom` / `venom` | Tree and Swamp Snakes leave a hero enchantment after a hit; Envenoming adds continuing damage. | TRSN: [EN](../public/wiki/data/en/pages/card-trsn.json) / [RU](../public/wiki/data/ru/pages/card-trsn.json); SWSN: [EN](../public/wiki/data/en/pages/card-swsn.json) / [RU](../public/wiki/data/ru/pages/card-swsn.json); ENVM: [EN](../public/wiki/data/en/pages/card-envm.json) / [RU](../public/wiki/data/ru/pages/card-envm.json) |
| — / `offering` | Force of Sacrifice grants healing, damage, and a draw from a sacrificed creature. Finguses also have sacrifice effects. | CANV: [EN](../public/wiki/data/en/pages/card-canv.json) / [RU](../public/wiki/data/ru/pages/card-canv.json); SPFG: [EN](../public/wiki/data/en/pages/card-spfg.json) / [RU](../public/wiki/data/ru/pages/card-spfg.json); SYMB: [EN](../public/wiki/data/en/pages/card-symb.json) / [RU](../public/wiki/data/ru/pages/card-symb.json) |
| `blue_sky` / `sky` | Aviaks and halos fly. Spirit of War gets a creature up and grants Restless, not Haste. | AVSC: [EN](../public/wiki/data/en/pages/card-avsc.json) / [RU](../public/wiki/data/ru/pages/card-avsc.json); RVHL: [EN](../public/wiki/data/en/pages/card-rvhl.json) / [RU](../public/wiki/data/ru/pages/card-rvhl.json); SPWR: [EN](../public/wiki/data/en/pages/card-spwr.json) / [RU](../public/wiki/data/ru/pages/card-spwr.json) |
| `blue_tide` / `tide` | Gibberlings attack through gaps created by return-to-hand effects; Fog prevents combat damage. | GBBR: [EN](../public/wiki/data/en/pages/card-gbbr.json) / [RU](../public/wiki/data/ru/pages/card-gbbr.json); LSUS: [EN](../public/wiki/data/en/pages/card-lsus.json) / [RU](../public/wiki/data/ru/pages/card-lsus.json); UNSM: [EN](../public/wiki/data/en/pages/card-unsm.json) / [RU](../public/wiki/data/ru/pages/card-unsm.json); FOGG: [EN](../public/wiki/data/en/pages/card-fogg.json) / [RU](../public/wiki/data/ru/pages/card-fogg.json) |
| `blue_spirits` / `spirits` | Life Channel heals on any creature's Regeneration. Water Link returns its enchanted creature; a different removal destination can bypass that trigger. | WRSP: [EN](../public/wiki/data/en/pages/card-wrsp.json) / [RU](../public/wiki/data/ru/pages/card-wrsp.json); COPL: [EN](../public/wiki/data/en/pages/card-copl.json) / [RU](../public/wiki/data/ru/pages/card-copl.json); WTLK: [EN](../public/wiki/data/en/pages/card-wtlk.json) / [RU](../public/wiki/data/ru/pages/card-wtlk.json) |
| `black_forge` / `repair` | Abominations regenerate; Repair and Reanimate recover creatures to hand, with damage to the enemy hero. | BRAB: [EN](../public/wiki/data/en/pages/card-brab.json) / [RU](../public/wiki/data/ru/pages/card-brab.json); BRMC: [EN](../public/wiki/data/en/pages/card-brmc.json) / [RU](../public/wiki/data/ru/pages/card-brmc.json); REPR: [EN](../public/wiki/data/en/pages/card-repr.json) / [RU](../public/wiki/data/ru/pages/card-repr.json); JRRG: [EN](../public/wiki/data/en/pages/card-jrrg.json) / [RU](../public/wiki/data/ru/pages/card-jrrg.json) |
| `black_augment` / `augment` | Hoppers have Haste. Cloak of Fear makes a creature unblockable; enhancements create concentrated threats. | MNHP: [EN](../public/wiki/data/en/pages/card-mnhp.json) / [RU](../public/wiki/data/ru/pages/card-mnhp.json); HOPR: [EN](../public/wiki/data/en/pages/card-hopr.json) / [RU](../public/wiki/data/ru/pages/card-hopr.json); MXHP: [EN](../public/wiki/data/en/pages/card-mxhp.json) / [RU](../public/wiki/data/ru/pages/card-mxhp.json); CLFR: [EN](../public/wiki/data/en/pages/card-clfr.json) / [RU](../public/wiki/data/ru/pages/card-clfr.json); TWEN: [EN](../public/wiki/data/en/pages/card-twen.json) / [RU](../public/wiki/data/ru/pages/card-twen.json) |
| `black_toxin` / `toxin` | Mech Worms are aggressive rather than patient defenders. Toxins hurt the hero over time; cutters remove enchantments from creatures they hit. | MCWO: [EN](../public/wiki/data/en/pages/card-mcwo.json) / [RU](../public/wiki/data/ru/pages/card-mcwo.json); WETX: [EN](../public/wiki/data/en/pages/card-wetx.json) / [RU](../public/wiki/data/ru/pages/card-wetx.json); STTX: [EN](../public/wiki/data/en/pages/card-sttx.json) / [RU](../public/wiki/data/ru/pages/card-sttx.json); CTMN: [EN](../public/wiki/data/en/pages/card-ctmn.json) / [RU](../public/wiki/data/ru/pages/card-ctmn.json) |

### Early Spirits offers in version 14

The first two Spirits, WRSP and SHSP, both cost four ether in the printed catalog. Rules 14 permit those two cards in the Spirits path's Act I focus slot and prefer an eligible one until the active book or reserve contains a Spirit. Their printed cost and effects do not change, and the player still takes only one reward. The ordinary reward slots and other schools keep their existing preferences. Versions 1–13 retain the three-ether Act I focus ceiling.

This is an offer rule for assembling an existing Kinet strategy sooner, not a new clan or a rewritten spell. WRSP and SHSP provide Regeneration, which can trigger Life Channel. The Kinet Ancestral Tomb is an existing setting reference for returning warriors, not a claim that this Expedition school recreates that map object's effect. WRSP: [EN](../public/wiki/data/en/pages/card-wrsp.json) / [RU](../public/wiki/data/ru/pages/card-wrsp.json); SHSP: [EN](../public/wiki/data/en/pages/card-shsp.json) / [RU](../public/wiki/data/ru/pages/card-shsp.json); COPL: [EN](../public/wiki/data/en/pages/card-copl.json) / [RU](../public/wiki/data/ru/pages/card-copl.json); Kinets: [EN](../wiki/en/kinets.md) / [RU](../wiki/ru/kinets.md).

## Version 13 guardian powers

The ten powers use the exact English/Russian titles of existing spells or a hero skill. Their new part is **Expedition acquisition and preparation**: an active enchantment power begins a duel already attached, or Concentration supplies at least the advanced skill rank. These rewards are not new canonical spells, renamed specializations, or changes to the shared card rules.

Opening enchantments use the normal duel effects and can be dispelled. Attaching them is not a cast and does not itself spend a book charge or trigger a cast effect. A draw does not create new spell charges. Concentration's advanced rank is the catalog's second rank (internal index 1), with an existing higher rank preserved. These lifecycle details are implemented by the new Expedition module; the sources below establish the original names and effects.

| Power ID | Exact English / Russian title | Original source and basis |
| --- | --- | --- |
| `power_burnout` | Burnout / Сожжение | BROT: [EN](../public/wiki/data/en/pages/card-brot.json) / [RU](../public/wiki/data/ru/pages/card-brot.json) — sacrifice a creature and pay ether for damage based on its power. |
| `power_crystal_ball` | Crystal Ball / Огненный Кулак | CRBL: [EN](../public/wiki/data/en/pages/card-crbl.json) / [RU](../public/wiki/data/ru/pages/card-crbl.json) — grants friendly creatures First Strike. |
| `power_ether_feeding` | Ether Feeding / Эфирная Подпитка | SPLK: [EN](../public/wiki/data/en/pages/card-splk.json) / [RU](../public/wiki/data/ru/pages/card-splk.json) — sacrifice and ether payment produce ether channels. |
| `power_martyrdom` | Martyrdom / Самопожертвование | CMBN: [EN](../public/wiki/data/en/pages/card-cmbn.json) / [RU](../public/wiki/data/ru/pages/card-cmbn.json) — sacrifice transfers power/toughness and grants temporary Trample; it can be used while blocking. |
| `power_hostile_ambience` | Hostile Ambience / Враждебное Окружение | HOAM: [EN](../public/wiki/data/en/pages/card-hoam.json) / [RU](../public/wiki/data/ru/pages/card-hoam.json) — enemy creatures enter rested; existing creatures are not retroactively rested. |
| `power_concentration` | Concentration / Медитация | CONC: [EN](../public/wiki/data/en/pages/skill-conc.json) / [RU](../public/wiki/data/ru/pages/skill-conc.json) — advanced rank draws an extra spell every third own turn; expert draws every second. |
| `power_second_birth` | Second Birth / Второе Рождение | SCBR: [EN](../public/wiki/data/en/pages/card-scbr.json) / [RU](../public/wiki/data/ru/pages/card-scbr.json) — pays a creature's ether cost to return it from the graveyard to play. |
| `power_data_attraction` | Data Attraction / Притяжение Данных | TRLB: [EN](../public/wiki/data/en/pages/card-trlb.json) / [RU](../public/wiki/data/ru/pages/card-trlb.json) — draws spells at the cost of unavoidable life loss when casting enchantments or sorceries. |
| `power_energy_barrier` | Energy Barrier / Энергетический Барьер | ENBR: [EN](../public/wiki/data/en/pages/card-enbr.json) / [RU](../public/wiki/data/ru/pages/card-enbr.json) — reduces magical attack damage; it is not protection from every source of damage. |
| `power_transfer_aspects` | Transfer Aspects / Обмен Планами | OEXC: [EN](../public/wiki/data/en/pages/card-oexc.json) / [RU](../public/wiki/data/ru/pages/card-oexc.json) — manifests one pale creature and dissipates another bright creature; see also [EN](../wiki/en/pale.md) / [RU](../wiki/ru/pale.md). |

The Crystal Ball translation is intentionally not literal: the Russian game calls this same card Огненный Кулак. Likewise, Concentration is Медитация, and the original English Transfer Aspects terminology remains pale/bright aspects rather than renaming the lore's Outer Plane.

## Item pictures

Each travel artifact, relic and legacy has a picture made for this mode. A relic or legacy shows the object its name and setting line describe; an eye on the Pilgrim's Flask stands for the Chaos Eye, and a snowflake on the Duelist's Crest for the Snowflake Maze. The six travel artifacts have only a spell's name to go by, so their objects are invented and claim no source: a drop of ether, an open gauntlet, a hammer, a bell, a lantern and a war drum. None copies an original artifact or the spell card's own picture.

## Version 15 artifact projects

The original Etherlords II system supports blank artifacts, constructed artifacts, and charges that persist after a battle. The Artifact Recipe map object supplies construction instructions; the Artifact Recharger restores charges. The new Constructor encounter adapts those ideas into a journey decision. Its English title does not identify a previously documented campaign building, and its Russian title, **Мастерская артефактов**, describes the new workshop. Original object names remain **Artifact Recipe / Рецепт артефакта** and **Artifact Recharger / Реконструктор Артефактов**. Sources: [map objects, EN](../wiki/en/map-objects.md) / [RU](../wiki/ru/map-objects.md); [runes and artifacts, EN](../wiki/en/runes-artifacts.md) / [RU](../wiki/ru/runes-artifacts.md).

The six recipes retain their original spell names and Etherlords II effects. They use the existing custom-artifact activation path, rather than adding a spell page to the book. Activation spends no ether or hand card, uses the original spell's target rules, and counts toward the hero's shared artifact allowance. That allowance is one activation per duel without Artificer, or two, four, or eight with its three ranks. The new recipes each hold two journey charges, have a one-round interval after use, and become available in the attack phase from the round shown below. Their capacity and timing are Expedition recipe choices; they do not alter the printed spells. The original artifact rules and Artificer behavior remain in the duel engine.

Custom-artifact spells still trigger spell traps and Data Attraction. **Spell Translocation / Транслокация заклинаний** does not grant its extra draw from an artifact cast. Purify still supports **Selective Purification / Тщательная очистка**. **Expert Artificer / Эксперт в артефактах** can preserve the charge, but that activation still counts against the shared per-duel limit. The skill's larger allowance and the specialization's chance to preserve a charge are separate effects. The comparison and Deck UI explain these interactions before commitment. Exact specializations: CEXC [EN](../public/wiki/data/en/pages/spec-cexc.json) / [RU](../public/wiki/data/ru/pages/spec-cexc.json); BPRC [EN](../public/wiki/data/en/pages/spec-bprc.json) / [RU](../public/wiki/data/ru/pages/spec-bprc.json); ARTF [EN](../public/wiki/data/en/pages/spec-artf.json) / [RU](../public/wiki/data/ru/pages/spec-artf.json).

| Recipe | Original English / Russian title | Original effect used | First usable round | Exact sources |
| --- | --- | --- | --- | --- |
| `mndp` | Ether Drop / Капля Эфира | Gain two ether, subject to the original prevention rules. | 1 | MNDP: [EN](../public/wiki/data/en/pages/card-mndp.json) / [RU](../public/wiki/data/ru/pages/card-mndp.json) |
| `unsm` | Unsummon / Развоплощение | Return a target creature to its owner's hand. | 1 | UNSM: [EN](../public/wiki/data/en/pages/card-unsm.json) / [RU](../public/wiki/data/ru/pages/card-unsm.json) |
| `repr` | Repair / Ремонт | Return a creature from the user's graveyard to hand and damage the enemy hero according to that creature's power. | 1 | REPR: [EN](../public/wiki/data/en/pages/card-repr.json) / [RU](../public/wiki/data/ru/pages/card-repr.json) |
| `prfy` | Purify / Очистка | Remove a dispellable enchantment from a creature or hero. | 2 | PRFY: [EN](../public/wiki/data/en/pages/card-prfy.json) / [RU](../public/wiki/data/ru/pages/card-prfy.json) |
| `enlh` | Enlightenment / Просвещение | Discard the hand and draw the same number from the available book charges. This is the second game's sorcery, not the first game's enchantment. | 2 | ENLH: [EN](../public/wiki/data/en/pages/card-enlh.json) / [RU](../public/wiki/data/ru/pages/card-enlh.json) |
| `aslt` | Assault / Штурм | Friendly creatures receive the spell's temporary power, toughness, Trample, and Berserk effects. | 3 | ASLT: [EN](../public/wiki/data/en/pages/card-aslt.json) / [RU](../public/wiki/data/ru/pages/card-aslt.json); [abilities, EN](../wiki/en/abilities.md) / [RU](../wiki/ru/abilities.md) |

Taking a project packs unfinished parts; its ending therefore makes no claim that the hero has already assembled or charged a usable artifact. A previously completed artifact remains usable while the new project is carried. Completion replaces that artifact and discards its remaining charges. Taking a finished artifact as an elite reward also replaces the carried artifact, but leaves a different unfinished project intact. These single-slot ownership rules belong to Expedition.

Camp assembly and recharging consume the camp's main action. Haven assembly costs 28 gold before merchant modifiers; a merchant recharge costs 20 before modifiers and restores one charge once per visit. The Abandoned Laboratory can instead restore missing charges for three life each. Those costs, the salvage payment, and their scene endings are mode rules. In particular, the original campaign Recharger's recharge-all interaction is unchanged. The source spell remains inspectable under its original name, while the travel UI shows the artifact's charges and timing instead of misleadingly presenting a spell's printed ether price as the activation cost.

Implementation anchors: [recipe catalog](../game/src/expedition/artifacts.gd), [run ownership and services](../game/src/expedition/run.gd), [scenes and endings](../game/src/expedition/content.gd), [artifact comparison and readiness UI](../game/src/expedition/screen.gd), [original custom-artifact support](../game/src/content/second_artifacts.gd), and [duel activation rules](../game/src/duel/state.gd).

## Version 17 inscriptions, champion and relics

Two new scenes use established trades. **The Page Engraver / Гравёр страниц** is a Synthet engineer; the Synthets write on metal and stamp model codes on what they build. **The Beast Handler / Погонщик монстров** is a Chaot of the Main Arena, where fighting monsters are trained (mission 2-3). Neither person appears in the original campaign, and inscribing a page is an Expedition rule.

**The Motley Cart / Пёстрая повозка** is a trader who buys torn spellbooks in all four lands and sews their pages into folios. The trader is new and unnamed; pages of another race's magic in one book are an Expedition rule. The folio and theme names describe printed spells and are not terms of the original games.

*Cast* and *Death* are the idea of effects on arrival and on death. No creature of another game was added, and the originals' own cards keep their printed text. Every inscription that casts something uses an original Etherlords II spell or creature.

**The last gate.** White Lord fights with his campaign spellbook and battle script. Konnar, Mirabell, Alpha-100F "Steel" and Eileen are the heroes of the four original campaigns; their books here follow the original duel decks of their races. That one of them reaches the Temple of Time before the player is an Expedition rule, and no words are put in their mouths.

**The Portal and its keeper.** White Lord opened the Portal to the Outer Plane and let in the Pale, and Diamanda's sacrifice is to keep it open ([EN](../wiki/en/diamanda.md) / [RU](../wiki/ru/diamanda.md), [EN](../wiki/en/white-lord.md) / [RU](../wiki/ru/white-lord.md)). The three shards and the short road behind the Portal are new.

**The returning enemy and the fallen hero** are mode fiction. The fallen hero is named only by their people and book.

The seventeen relics are new Expedition items. Their setting lines point at these pages:

| ID / displayed item | Setting detail | Exact sources |
| --- | --- | --- |
| `harmony_fork` · Fork of Harmony | Kinet priests and the Harmony of the Spheres. | [EN](../wiki/en/kinets.md) / [RU](../wiki/ru/kinets.md) |
| `burning_lens` · Burning Lens | Chaot shamans who read the flame. | [EN](../wiki/en/chaots.md) / [RU](../wiki/ru/chaots.md) |
| `inkwell` · Calligrapher's Inkwell | Kinet writing. | [EN](../wiki/en/kinets.md) / [RU](../wiki/ru/kinets.md) |
| `clan_banner` · Clan Banner | The Rowan clan / клан Рябины. | [EN](../wiki/en/vitals.md) / [RU](../wiki/ru/vitals.md) |
| `elder_mask` · Elder's Mask | Vital elders and the Forest. | [EN](../wiki/en/vitals.md) / [RU](../wiki/ru/vitals.md) |
| `handlers_whistle` · Handler's Whistle | Rats and kobolds of the Main Arena. | [EN](../wiki/en/chaots.md) / [RU](../wiki/ru/chaots.md) |
| `war_drum` · War Drum | The council at Jingling Rock / Звенящая скала. | [EN](../wiki/en/chaots.md) / [RU](../wiki/ru/chaots.md) |
| `ogre_belt` · Ogre's Belt | Ogres in Chaot lands. | [EN](../wiki/en/chaots.md) / [RU](../wiki/ru/chaots.md) |
| `book_clasp` · Heavy Clasp | Synthet foundries. | [EN](../wiki/en/synthets.md) / [RU](../wiki/ru/synthets.md) |
| `restless_hourglass` · Restless Hourglass | Synthet experiments with time. | [EN](../wiki/en/synthets.md) / [RU](../wiki/ru/synthets.md) |
| `echoing_bell` · Echoing Bell | The Temple of Order. | [EN](../wiki/en/kinets.md) / [RU](../wiki/ru/kinets.md) |
| `tomb_lantern` · Tomb Lantern | Kinet tombs whose fallen come to help. | [EN](../wiki/en/kinets.md) / [RU](../wiki/ru/kinets.md) |
| `burin` · Engraver's Burin | Model codes of Synthet machines. | [EN](../wiki/en/synthets.md) / [RU](../wiki/ru/synthets.md) |
| `motley_cover` · Motley Binding | The four races. | [EN](../wiki/en/story-peoples.md) / [RU](../wiki/ru/story-peoples.md) |
| `ether_pump` · Ether Pump | Synthet machinery at ether nodes. | [EN](../wiki/en/synthets.md) / [RU](../wiki/ru/synthets.md) |
| `spiked_gauntlet` · Spiked Gauntlet | Chaot temper. | [EN](../wiki/en/chaots.md) / [RU](../wiki/ru/chaots.md) |
| `beast_collar` · Champion's Collar | Monster duels of the Main Arena. | [EN](../wiki/en/chaots.md) / [RU](../wiki/ru/chaots.md) |

## Run and UI framing

| Text group | Grounding and limit | Exact sources |
| --- | --- | --- |
| Starting journey through four ether lands | The four colored ethers and peoples are established. The seeded route across them is an Expedition itinerary, not a recovered campaign chapter. | [EN](../wiki/en/story-world.md) / [RU](../wiki/ru/story-world.md); [EN](../wiki/en/story-peoples.md) / [RU](../wiki/ru/story-peoples.md) |
| Merchant: Kinet manuscripts, Synthet salvage, Forest herbs | These match Kinet writing/knowledge, Synthet machinery, and Vital forest life. The mixed stall and gold prices are new mode fiction. | [EN](../wiki/en/kinets.md) / [RU](../wiki/ru/kinets.md); [EN](../wiki/en/synthets.md) / [RU](../wiki/ru/synthets.md); [EN](../wiki/en/vitals.md) / [RU](../wiki/ru/vitals.md) |
| The Last Haven before the Temple of Time and White Lord | The White Lord's seat is the Temple of Time. The last merchant and preparations are new. This is not a claim that the random starter replaces Diamanda in the canonical ending. | [EN](../wiki/en/places.md) / [RU](../wiki/ru/places.md); [EN](../wiki/en/white-lord.md) / [RU](../wiki/ru/white-lord.md); [EN](../wiki/en/diamanda.md) / [RU](../wiki/ru/diamanda.md) |
| Skill, specialization, and power inspection | Original skills and chance-based specializations remain distinct from selected Expedition powers. Mounted or catalog names take precedence over invented translations. | [EN](../wiki/en/heroes.md) / [RU](../wiki/ru/heroes.md); [EN](../wiki/en/abilities.md) / [RU](../wiki/ru/abilities.md) |

## Maintenance checks

When changing this writing again:

- Check both language pages for every named spell, skill, creature, or place. English and Russian titles are not always literal equivalents.
- Retain original card IDs and rules when changing a description. Describe an existing mechanic before attaching a new story explanation to it.
- Keep the invented NPCs and objects distinct from campaign heroes, unique sanctuaries, and original artifact entries.
- If a new event changes costs or destinations, update its choice text, scene ending, and this mapping together. Do not let a scene promise a required fight, a free service, or a physical destination that the choice does not provide.
- Preserve the distinction between an Expedition power being prepared for future duels and an already-started duel's saved state. A prose change must not imply reapplying a dispelled effect or refilling charges on reload.
