class_name ELExpeditionContent
extends RefCounted
## Expedition-only passives and events. They use existing duel rules rather
## than changing the printed effects of cards shared with other game modes.

const STARTING_RELICS := ["amber_seed", "silver_scale", "glass_compass"]
const RELIC_SHOP_PRICES := {"amber_seed": 65, "silver_scale": 45, "glass_compass": 65,
	"hunters_badge": 60, "merchant_seal": 35, "travel_rations": 65, "pilgrims_flask": 45,
	"aether_prism": 85, "duelists_crest": 80, "ember_purse": 45, "purifier_stone": 70, "twin_seal": 55,
	"harmony_fork": 80, "burning_lens": 85, "clan_banner": 75, "handlers_whistle": 70, "ogre_belt": 75, "book_clasp": 60,
	"burin": 65, "spiked_gauntlet": 70, "beast_collar": 60}
const RELICS := {
	"amber_seed": ["Amber Seed", "Янтарное семя",
		"Recover 2 life after every victory.", "Восстанавливает 2 ед. здоровья после каждой победы."],
	"silver_scale": ["Silver Scales", "Серебряная чешуя",
		"Earn 6 extra gold after every victory.", "Приносит ещё 6 золотых после каждой победы."],
	"glass_compass": ["Glass Compass", "Стеклянный компас",
		"Spell rewards offer one extra spell to choose from. You still take one reward.", "В награде за бой на одно заклинание больше. Взять можно только одну награду."],
	"hunters_badge": ["Hunter's Badge", "Знак охотника",
		"Earn 20 extra gold after elite and guardian victories, including event duels.", "Приносит ещё 20 золотых за победы над элитой и стражами, включая бои в событиях."],
	"merchant_seal": ["Merchant's Seal", "Печать торговца",
		"Pay 20% less at merchants. Event prices stay the same.", "Цены у торговцев ниже на 20%. Цены в событиях не меняются."],
	"travel_rations": ["Wayfarer's Rations", "Припасы странника",
		"Recover 2 life on entering an event, merchant, camp, or treasure room.", "Восстанавливает 2 ед. здоровья при входе в событие, лавку, лагерь или сокровищницу."],
	"pilgrims_flask": ["Pilgrim's Flask", "Фляга паломника",
		"Resting at camp restores 45% of maximum life instead of 30%.", "Отдых в лагере восстанавливает 45% максимального здоровья вместо 30%."],
	"aether_prism": ["Ether Prism", "Эфирная призма",
		"Fight one hero level higher in every duel, up to level 20.", "Уровень героя в каждом бою выше на один, но не выше 20-го."],
	"duelists_crest": ["Duelist's Crest", "Герб дуэлянта",
		"With 12 or fewer cards in your active deck, fight two hero levels higher, up to level 20.", "Если в боевой колоде не больше 12 карт, уровень героя в бою выше на два, но не выше 20-го."],
	"ember_purse": ["Ember Purse", "Кошель с угольком",
		"Win a duel by the end of round 6 to earn 12 extra gold.", "Победа не позднее 6-го раунда приносит ещё 12 золотых."],
	"purifier_stone": ["Purifier's Stone", "Камень очищения",
		"The one spell removal offered at each merchant is free.", "Одно удаление заклинания у каждого торговца бесплатно."],
	"twin_seal": ["Master's Seal", "Печать мастера",
		"You can train combat skills three times per run instead of twice.", "Можно улучшать боевые навыки трижды за поход вместо двух раз."],
	# Rules 17: relics to build a book around (ELExpeditionBuilds).
	"harmony_fork": ["Fork of Harmony", "Камертон Гармонии",
		"Spell potency +2: spells you cast from your hand deal and heal 2 more, and enchantments on creatures give or take 2 more.", "Сила заклинаний +2: заклинания из руки наносят и лечат на 2 больше, а чары на созданиях дают или отнимают на 2 больше."],
	"burning_lens": ["Burning Lens", "Зажигательная линза",
		"Spell potency +3. Your creatures arrive with 1 less power.", "Сила заклинаний +3. Атака ваших созданий меньше на 1."],
	"inkwell": ["Calligrapher's Inkwell", "Чернильница каллиграфа",
		"Spell potency +1 for every 3 different sorceries and enchantments in your active deck.", "Сила заклинаний +1 за каждые 3 разных колдовства и чар в боевой колоде."],
	"clan_banner": ["Clan Banner", "Знамя клана",
		"Creatures of the race most common in your active deck arrive with +1/+1.", "Создания расы, которой больше всего в боевой колоде, получают +1/+1."],
	"elder_mask": ["Elder's Mask", "Маска старейшины",
		"Creatures of the race most common in your active deck arrive with +2/+1 and First Strike.", "Создания расы, которой больше всего в боевой колоде, получают +2/+1 и Первый удар."],
	"handlers_whistle": ["Handler's Whistle", "Свисток погонщика",
		"Your creatures that cost 2 or less arrive with +1/+1.", "Ваши создания ценой не больше 2 получают +1/+1."],
	"war_drum": ["War Drum", "Боевой барабан",
		"Your creatures that cost 2 or less have Haste: they can attack at once.", "Ваши создания ценой не больше 2 получают Готовность: они могут атаковать сразу."],
	"ogre_belt": ["Ogre's Belt", "Пояс людоеда",
		"Your creatures that cost 6 mana or more arrive with +2/+2 and Trample.", "Ваши создания за 6 маны и больше получают +2/+2 и становятся кровожадными."],
	"book_clasp": ["Heavy Clasp", "Тяжёлая застёжка",
		"With 12 or fewer cards in your active deck, every card has 3 more charges, you draw one more card every second turn, your creatures arrive with +1/+1 and spell potency is +1. Instead of a spell reward you can cut out up to two copies of one spell.", "Если в боевой колоде не больше 12 карт, у каждой карты на 3 заряда больше, каждый второй ход вы берёте ещё одну карту, ваши создания получают +1/+1, а сила заклинаний выше на 1. Вместо заклинания в награду можно вырезать из колоды до двух копий одного заклинания."],
	"restless_hourglass": ["Restless Hourglass", "Неугомонные часы",
		"Your active deck may shrink to 5 cards. With 8 or fewer, every card has 9 more charges, you draw one more card every second turn, your creatures arrive with +2/+2 and spell potency is +2. Instead of a spell reward you can cut out up to two copies of one spell.", "Боевую колоду можно сократить до 5 карт. Если их не больше 8, у каждой карты на 9 зарядов больше, каждый второй ход вы берёте ещё одну карту, ваши создания получают +2/+2, а сила заклинаний выше на 2. Вместо заклинания в награду можно вырезать из колоды до двух копий одного заклинания."],
	"echoing_bell": ["Echoing Bell", "Гулкий колокол",
		"Your Cast inscriptions take effect twice.", "Ваши надписи, действующие при призыве и применении, срабатывают дважды."],
	"tomb_lantern": ["Tomb Lantern", "Гробничный фонарь",
		"Your Death inscriptions take effect twice.", "Ваши надписи, действующие при гибели, срабатывают дважды."],
	"burin": ["Engraver's Burin", "Резец гравёра",
		"Every spell offered as a reward is inscribed. Inscriptions at merchants cost half.", "На каждом заклинании, предложенном в награду, есть надпись. Надписи у торговцев вдвое дешевле."],
	"motley_cover": ["Motley Binding", "Пёстрый переплёт",
		"While no two cards of your active deck are the same: spell potency +1, your creatures arrive with +1/+1, and you fight one hero level higher.", "Пока в боевой колоде нет одинаковых карт: сила заклинаний +1, ваши создания получают +1/+1, а уровень героя в бою выше на один."],
	"ether_pump": ["Ether Pump", "Эфирный насос",
		"Begin every duel with one more ether channel.", "В начале каждого боя у вас на один эфирный канал больше."],
	"spiked_gauntlet": ["Spiked Gauntlet", "Шипастая рукавица",
		"Your creatures arrive with 2 more power and 1 less health (at least 1).", "Атака ваших созданий больше на 2, а здоровье меньше на 1 (не ниже 1)."],
	"beast_collar": ["Champion's Collar", "Ошейник чемпиона",
		"Whenever your champion grows, it grows twice as much.", "Чемпион становится сильнее вдвое быстрее."],
}

# These are new Expedition items, not additions to the original artifact
# catalog. The setting references are documented in expedition_lore_sources.md.
const RELIC_LORE := {
	"amber_seed": ["Vital hermits give these to wounded heroes.", "Отшельники Виталов дают такие раненым героям."],
	"silver_scale": ["Scales of a dragon from the lands of the Kinets.", "Чешуя дракона из земель Кинетов."],
	"glass_compass": ["Kinet sailors keep one beside their charts.", "Кинетские мореходы держат такой рядом с лоцией."],
	"hunters_badge": ["Worn by monster handlers in the Chaots' Main Arena.", "Знак погонщика монстров с Главной Арены Хаотов."],
	"merchant_seal": ["A trader's seal from the Market Place, City of Eight Gates.", "Печать Торгового Района Города Восьми Ворот."],
	"travel_rations": ["Roots and herbs that Vital foresters take on a long road.", "Коренья и травы, которые лесники Виталов берут в дорогу."],
	"pilgrims_flask": ["Chaot pilgrims carry such flasks to the Chaos Eye.", "С такими флягами паломники Хаотов идут к Глазу Хаоса."],
	"aether_prism": ["The Kinets watch the four suns through it.", "Кинеты наблюдают через неё за четырьмя светилами."],
	"duelists_crest": ["Worn at the Kinet contest in the Snowflake Maze.", "Знак турнира Кинетов в Снежном лабиринте."],
	"ember_purse": ["A Chaot warrior's share of the plunder, a little singed.", "Доля добычи воина-хаота, слегка подпалённая."],
	"purifier_stone": ["A shard of crystal from a Synthet Purify Station.", "Осколок кристалла с Очистной Станции Синтетов."],
	"twin_seal": ["Heroes receive it when they leave the Training Camp.", "Её получают герои, окончившие Академию."],
	"harmony_fork": ["Kinet priests tune their voices to the Harmony of the Spheres by it.", "По нему жрецы Кинетов настраивают голос на Гармонию Сфер."],
	"burning_lens": ["A Chaot shaman looked for the future in the flame through it.", "Шаман Хаотов искал через неё будущее в пламени."],
	"inkwell": ["Kinets are proud of their fine hand.", "Кинеты гордятся своим почерком."],
	"clan_banner": ["The sign of the Rowan clan of the Vitals.", "Знак клана Рябины у Виталов."],
	"elder_mask": ["Vital elders put it on when they speak for the Forest.", "Старейшины Виталов надевают её, когда говорят от имени Леса."],
	"handlers_whistle": ["Rats and kobolds know this sound in the Main Arena.", "Крысы и кобольды на Главной Арене знают этот звук."],
	"war_drum": ["It called the war-bands to the council at Jingling Rock.", "Он созывал дружины Хаотов на совет у Звенящей скалы."],
	"ogre_belt": ["The Chaots who took it from the ogre still boast of it.", "Хаоты до сих пор хвастают, как сняли его с людоеда."],
	"book_clasp": ["Cast at a Synthet works to hold far heavier things.", "Отлита на заводе Синтетов и рассчитана на груз потяжелее."],
	"restless_hourglass": ["The Synthets wanted to know if time can be made to repeat.", "Синтеты проверяли, можно ли заставить время повторяться."],
	"echoing_bell": ["It hung in the Kinets' Temple of Order until it cracked.", "Висел в Храме Порядка Кинетов, пока не треснул."],
	"tomb_lantern": ["It burned in an old Kinet tomb, where the fallen come back to help.", "Горел в старой гробнице Кинетов, где павшие возвращаются на помощь."],
	"burin": ["A Synthet engineer cut model codes with it.", "Инженер-синтет вырезал им номера моделей."],
	"motley_cover": ["Stitched from card cases of all four races.", "Сшит из футляров для карт всех четырёх рас."],
	"ether_pump": ["Synthets set such pumps at their ether nodes.", "Такие насосы Синтеты ставят на эфирных источниках."],
	"spiked_gauntlet": ["A Chaot strikes first and thinks of armour later.", "Хаот сначала бьёт, а о броне думает потом."],
	"beast_collar": ["Only the winner of a monster duel in the Main Arena wears it.", "Его носит только победитель поединка монстров на Главной Арене."],
}

# Guardian rewards have a separate pool so adding them never changes old
# merchants, starting boons, or version-eight/nine seeded relic offers.
const KEYSTONES := {
	"blood_crown": ["Blood Crown", "Кровавая корона",
		"Fight one hero level higher, up to level 20. You can no longer take healing instead of a spell reward. Other healing still works.",
		"Уровень героя в бою выше на один, но не выше 20-го. Больше нельзя выбирать лечение вместо заклинания в награде. Другие способы лечения действуют."],
	"living_heart": ["Living Heart", "Живое сердце",
		"Gain 8 maximum life and recover 8 life now. Pay 20% more at merchants. Apply this and the Merchant's Seal discount before rounding the price up.",
		"Максимум здоровья увеличивается на 8; сразу восстанавливается 8 ед. здоровья. Цены у торговцев выше на 20%. Надбавка и скидка Печати торговца применяются до округления цены вверх."],
	"prismatic_quill": ["Prismatic Quill", "Призматическое перо",
		"Spell rewards offer one extra spell to choose from. Your one reward redraw per act is free. You still take one reward.",
		"В награде за бой на одно заклинание больше. Обновление награды один раз за акт бесплатно. Взять можно только одну награду."],
	"wayfarer_compass": ["Wayfarer's Compass", "Компас странника",
		"Once per act, reach a room on the next floor without a connecting path. Following a marked path keeps this detour available.",
		"Один раз за акт можно перейти в комнату следующего этажа, к которой не ведёт путь. Переходы по отмеченным путям не расходуют эту возможность."],
}

const KEYSTONE_LORE := {
	"blood_crown": ["Its Chaot owner swore by the flame of Chaos never to rest.", "Её владелец-хаот поклялся пламенем Хаоса не знать отдыха."],
	"living_heart": ["The Vitals grew it from the wood of an old treant.", "Виталы вырастили его из древесины старого древня."],
	"prismatic_quill": ["The Kinets write invitations to the Council of Sixteen with it.", "Такими Кинеты пишут приглашения на Совет Шестнадцати."],
	"wayfarer_compass": ["It has a Synthet teleporter modulator inside.", "Внутри — модулятор телепортов Синтетов."],
}

# Indices extend, and never reorder, the five original events.
const EVENTS := [
	["Caravan in the Mist", "Караван в тумане",
		"A caravan has lost its way. Browse its wares, or guide it to safety for a small payment.",
		"Караван сбился с пути. Посмотрите товары или проводите его за небольшую плату."],
	["The Lost Courier", "Заблудившийся курьер",
		"A courier needs 20 gold to reopen a supply route. Win two more duels to receive 55 gold. The contract survives the next act.",
		"Курьер просит 20 золотых на восстановление пути. После ещё двух побед вы получите 55 золотых. Договор действует и в следующем акте."],
	["The Chaot Forge", "Хаотская кузница",
		"The smith can turn a common spell into a rarer one of the same type, or teach a combat skill. You may choose one service.",
		"Кузнец может обменять обычное заклинание на более редкое того же типа или научить боевому навыку. Выберите одну услугу."],
	["The Wounded Cartographer", "Раненый картограф",
		"A mapmaker offers coin for help crossing a dangerous pass. Or pay for the healing supplies in their pack.",
		"Картограф заплатит за помощь на опасном перевале. Можно и самому купить целебные припасы из его сумки."],
	["The Veteran's Trial", "Испытание ветерана",
		"Face an elite duelist for a relic and spell reward. Win by round 6 for 30 extra gold. Defeat ends the expedition; walking away is safe.",
		"Победите элитного дуэлянта ради реликвии и заклинания. Победа не позднее 6-го раунда даст ещё 30 золотых. Поражение завершит поход; уйти можно без риска."],
	["The Sealed Vault", "Запечатанное хранилище",
		"One relic waits behind the seal. Buy its release, or break the ward with your own life. Both choices claim the same relic.",
		"За печатью скрывается реликвия. Заплатите за её освобождение или сломайте защиту ценой здоровья. Обе сделки дают одну и ту же реликвию."],
	["The Chaot Feast", "Пир Хаотов",
		"Share a modest meal, buy a restorative feast, or provision your next duel. Provisions raise your hero's level by one for that duel only.",
		"Разделите скромную трапезу, купите сытный обед или припасы для следующего боя. Припасы повысят уровень героя на один только в этом бою."],
	["Gnome-Artificer", "Гном-антиквар",
		"Trade one of your relics and 12 gold for a different passive. Inspect the offers before choosing which relic to surrender.",
		"Обменяйте одну свою реликвию и 12 золотых на другую. Изучите предложения, прежде чем решать, с чем расстаться."],
	["Border Outpost", "Застава",
		"Pay a 10-gold bond for an optional contract. Meet its objective within your next two victories to collect the payment. An expired contract pays nothing.",
		"Внесите залог в 10 золотых за добровольный заказ. Выполните условие за две следующие победы, чтобы получить плату. Просроченный заказ не оплачивается."],
	["The Kinet Archive", "Архив Кинетов",
		"Study a different school to steer future spell rewards and merchant stock, or sell copies of your travel notes. Choose one service.",
		"Изучите другую школу, чтобы изменить будущие награды и товары торговцев, или продайте путевые заметки. Выберите одну услугу."],
	["Reality Convertor", "Преобразователь",
		"Bind two identical common or cantrip cards from your active deck into one rarer spell of the same type for 12 gold. Inspect the result first. Your deck loses a card and its charges; you can collect metal for 10 gold instead.",
		"За 12 золотых соедините две одинаковые обычные или простейшие карты боевой колоды в одно более редкое заклинание того же типа. Сначала изучите результат. Колода потеряет карту и её заряды; вместо этого можно собрать металл на 10 золотых."],
	["The Market Place", "Торговый Район",
		"Pack one affordable common spell into your two-card reserve, or help the merchant pack for 12 gold. Reserved cards cannot be used in battle until exchanged into the active deck at camp or the Last Haven.",
		"Возьмите одно недорогое обычное заклинание в запас на две карты или помогите торговцу собраться за 12 золотых. Запасные карты нельзя использовать в бою, пока вы не обменяете их со картами боевой колоды на привале или Последнем привале."],
]

# Version twelve separates the scene from the rules shown on each choice.
# EVENTS above serves resumed runs with the older event text; titles match.
const SCENES := [
	["Wayside Spring", "Придорожный источник",
		"A Vital hermit sorts mandrake roots by the spring. She will teach you a spell if you give blood for the rite, or lend you an artifact.",
		"Отшельница перебирает у источника корни мандрагоры. Она научит заклинанию, если вы дадите крови для ритуала, или одолжит артефакт."],
	["The Magic Mirror", "Магическое зеркало",
		"This magic mirror shows your deck with other spells in it. A Kinet scribe can copy them for you.",
		"В этом магическом зеркале видна ваша колода, но заклинания в ней другие. Писец-кинет может их переписать."],
	["Shrine of Nature", "Святыня Природы",
		"Vitals pray to Nature at this old shrine. An oath sworn in blood will make you stronger. Herbs grow among the roots.",
		"У этой старой святыни Виталы молятся Природе. Клятва на крови прибавит вам сил. Между корнями растут целебные травы."],
	["Abandoned Laboratory", "Покинутая лаборатория",
		"The Synthets left this laboratory to the Pale Rust. The Artifact Recharger still works, but it takes life from anyone who touches it. There is medicine on the bench.",
		"Синтеты бросили лабораторию, когда пришла Бледная Ржа. Реконструктор Артефактов ещё работает, но тянет жизнь из каждого, кто к нему прикоснётся. На столе осталось лекарство."],
	["The Bridge Warden", "Страж моста",
		"Kinet magic raised this bridge of ice. A duelist waits here with cards in hand. You may cross without a fight.",
		"Этот ледяной мост подняла магия Кинетов. На нём ждёт дуэлянт с картами в руках. Пройти можно и без боя."],
	["Caravan in the Mist", "Караван в тумане",
		"Enemies have cut the trade road, so a Vital trader took another way and got lost in the mist. He sells spells and will pay a guide.",
		"Враги перерезали Восточный тракт. Торговец-витал поехал в объезд и заблудился в тумане. Проводнику он заплатит."],
	["The Lost Courier", "Заблудившийся курьер",
		"A Kinet messenger is carrying invitations to the Council of Sixteen. The cart has lost a wheel, and enemies hold the road ahead. Pay for the repair and win two duels, and you will get a share of the fee.",
		"Посланник Кинетов везёт приглашения на Совет Шестнадцати. У повозки отвалилось колесо, а дорогу впереди держат враги. Оплатите починку и победите в двух боях — он отдаст вам часть платы."],
	["The Chaot Forge", "Хаотская кузница",
		"A Chaot smith melts Synthet iron into buckles. He can also swap a spell in your deck for a rarer one, or train you for battle.",
		"Кузнец-хаот плавит железо Синтетов на пряжки. Он обменяет заклинание из вашей колоды на более редкое или обучит вас бою."],
	["The Wounded Cartographer", "Раненый картограф",
		"A Kinet mapmaker was going to the Northern Peninsula and hurt a wing. The pass ahead is too steep to cross alone.",
		"Картограф-кинет шёл к Северному Полуострову и повредил крыло. Одному ему через перевал не перебраться."],
	["The Veteran's Trial", "Испытание ветерана",
		"In this arena Chaots once set monsters against each other. Now a veteran with cards in hand calls you into the ring.",
		"На этой арене Хаоты устраивали поединки монстров. Теперь здесь ждёт ветеран с картами в руках и вызывает вас на бой."],
	["The Sealed Vault", "Запечатанное хранилище",
		"A Rune Stone bars the storeroom. A trader sells the key to it. You can also break the barrier by force, but it will hurt you.",
		"Вход в хранилище закрывает рунная преграда. Торговец продаёт ключ от неё. Преграду можно и сломать, но это отнимет здоровье."],
	["The Chaot Feast", "Пир Хаотов",
		"A Chaot warband feasts after a raid and sings of heroes' last battles. There is room for you by the fire.",
		"Дружина Хаотов пирует после набега и поёт о последних битвах. У костра есть место и для вас."],
	["Gnome-Artificer", "Гном-антиквар",
		"This gnome repairs old artifacts and trades in relics. He will give you one of his for one of yours and a little gold.",
		"Гном чинит старые артефакты и торгует реликвиями. Он отдаст одну из своих за вашу и небольшую доплату."],
	["Border Outpost", "Застава",
		"The captain of a Vital outpost pays heroes to clear the road. He takes a deposit first, because many promise and never return.",
		"Командир заставы Виталов платит героям за расчистку дорог. Сначала он берёт залог: многие обещают и не возвращаются."],
	["The Kinet Archive", "Архив Кинетов",
		"A Kinet archivist collects records for the Vault of True Knowledge. He can teach another school of magic, or buy your travel notes.",
		"Архивариус-кинет собирает записи для Хранилища Истинного Знания. Он научит вас другой школе магии или купит путевые заметки."],
	["Reality Convertor", "Преобразователь",
		"A Synthet engineer gathers alloy samples by a Reality Convertor. Put two identical cards into the machine to get one rarer card.",
		"Инженер-синтет собирает образцы сплавов у Преобразователя Реальности. Машина сделает из двух одинаковых карт одну более редкую."],
	["The Market Place", "Торговый Район",
		"A Kinet merchant is closing his shop before the Pale Plague arrives. Take one of the spells he cannot carry, or help him pack for pay.",
		"Торговец-кинет закрывает лавку: приближается Бледная Чума. Возьмите одно из заклинаний, которые ему не увезти, или помогите собраться за плату."],
	["Shrine of Knowledge", "Святыня Знания",
		"A Kinet scholar is copying the signs from a Shrine of Knowledge. He can teach you to open a duel with a chosen spell, or pay for help.",
		"Учёный-кинет списывает знаки со Святыни Знания. Он научит вас начинать бой с нужного заклинания или заплатит за помощь."],
	["The Artifact Constructor", "Мастерская артефактов",
		"A Synthet scientist has learned to make artifacts. Take a blank with its recipe and finish it on the road, or sort scrap for pay.",
		"Учёный-синтет научился создавать артефакты. Возьмите заготовку с рецептом и соберите её в пути или разберите лом за плату."],
	["The Card Engraver", "Гравёр карт",
		"A Synthet engineer cuts signs into metal cards: whoever casts such a spell gets a little more than was written. She will engrave one of yours, or cut a card out clean.",
		"Инженер-синтет режет знаки по металлическим картам: такое заклинание делает чуть больше, чем в нём написано. Она нанесёт надпись на одну из ваших карт или аккуратно вырежет лишнюю."],
	["The Beast Handler", "Погонщик монстров",
		"A Chaot from the Main Arena trains monsters for duels. Choose one kind of creature from your deck, and he will make a champion of it.",
		"Хаот с Главной Арены готовит монстров к поединкам. Выберите одно создание из своей колоды, и он вырастит из него чемпиона."],
	["The Motley Cart", "Пёстрая повозка",
		"An old trader buys worn decks in all four lands and sews their cards into folios. Buy one, whoever's magic it holds, or help him sort the rest.",
		"Старый торговец скупает потрёпанные колоды во всех четырёх землях и сшивает карты в подборки. Купите одну, чья бы магия в ней ни была, или помогите разобрать остальное."],
]

# One drawing for each scene above: res://assets/expedition/<name>.webp.
const PICTURES := ["spring", "mirror", "totem", "reliquary", "bridge", "caravan", "courier", "forge", "cartographer",
	"arena", "vault", "feast", "broker", "bounty", "archive", "anvil", "library", "shrine", "constructor", "engraver", "handler", "cart"]

# Keys use the event index and the completed action's prefix. These are
# optional scene endings; the run receipt supplies the actual resource changes.
const OUTCOME_LINES := {
	"0:recover": ["You drink. The hermit goes back to her roots.", "Вы пьёте, а отшельница снова берётся за корни."],
	"0:trade": ["The rite takes a little blood. The new spell is in your deck.", "Ритуал забирает немного крови. Новое заклинание уже в вашей колоде."],
	"0:borrow": ["The hermit lends you the artifact for one duel.", "Отшельница даёт вам артефакт на один бой."],
	"1:craft": ["The Kinet copies the spell from the mirror into your deck.", "Кинет переписывает заклинание из зеркала в вашу колоду."],
	"1:purge": ["The spell fades from the mirror, then from your deck.", "Заклинание исчезает из зеркала, а потом и из вашей колоды."],
	"1:echo": ["The mirror shows two such cards. Now your deck has two as well.", "В зеркале таких карт две. Теперь их две и в колоде."],
	"2:oath": ["You swear by the Forest. The cut hurts, but you feel stronger.", "Вы клянётесь Лесом. Рана болит, но сил прибавилось."],
	"2:offering": ["You leave your gift among the roots and swear by the Forest. You feel stronger.", "Вы оставляете дар между корнями и клянётесь Лесом. Сил прибавилось."],
	"2:mend": ["The herbs are bitter, but they ease the pain.", "Травы горькие, но боль утихает."],
	"3:keep": ["You pull the artifact free. The Recharger keeps humming.", "Вы вытаскиваете артефакт. Реконструктор продолжает гудеть."],
	"3:mend": ["You drink the medicine and leave the machine alone.", "Вы пьёте лекарство и не трогаете машину."],
	"3:recharge_artifact": ["The Recharger takes some of your life. The artifact is charged.", "Реконструктор забирает часть вашей жизни. Артефакт заряжен."],
	"5:caravan_guide": ["You find a road sign. The trader pays you and turns the wagon.", "Вы находите придорожный знак. Торговец платит и поворачивает повозку."],
	"6:courier_contract": ["The messenger thanks you with a bow and sends for a new wheel.", "Посланник благодарит вас поклоном и посылает за новым колесом."],
	"6:courier_wages": ["You deliver one letter. The messenger pays you and goes back to the wheel.", "Вы относите одно письмо. Посланник платит и снова берётся за колесо."],
	"7:craft": ["The smith burns the old card and gives back your deck, still warm.", "Кузнец сжигает старую карту и возвращает колоду, ещё тёплую."],
	"7:forge_train": ["The smith drills you until he is satisfied.", "Кузнец гоняет вас, пока не остаётся доволен."],
	"8:cartographer_help": ["Beyond the pass the Kinet pays you and marks the way on the map.", "За перевалом кинет платит вам и отмечает дорогу на карте."],
	"8:cartographer_heal": ["The mapmaker sells you the medicine and keeps the bandages.", "Картограф продаёт вам лекарство, а бинты оставляет себе."],
	"10:vault_buy": ["The key fits. The barrier opens.", "Ключ подходит. Преграда открыта."],
	"10:vault_blood": ["Your spell breaks the barrier, and the blast hits you.", "Ваше заклинание ломает преграду, и вас задевает взрывом."],
	"11:feast_meal": ["The Chaots make room by the fire. You eat what everyone eats.", "Хаоты сдвигаются у костра. Вы едите то же, что и все."],
	"11:feast_heal": ["The Chaots give you the best cut of meat.", "Хаоты отдают вам лучший кусок мяса."],
	"11:feast_prepare": ["The Chaots pack you meat and beer for the road.", "Хаоты собирают вам в дорогу мяса и пива."],
	"12:broker_exchange": ["The gnome puts your relic on a shelf and hands you his.", "Гном ставит вашу реликвию на полку и отдаёт вам свою."],
	"13:bounty": ["The captain takes the deposit and tells you where the enemy was seen.", "Командир берёт залог и говорит, где видели врага."],
	"14:refocus": ["You read the Kinet's decks all evening and leave with a new plan.", "Весь вечер вы читаете колоды кинета и уходите с новым планом."],
	"14:archive_notes": ["The Kinet copies your notes in a neat hand and pays you.", "Кинет красиво переписывает ваши заметки и платит вам."],
	"15:craft": ["The Convertor falls quiet. One card lies where there were two.", "Преобразователь затихает. Вместо двух карт лежит одна."],
	"15:anvil_salvage": ["The engineer labels your samples and pays you.", "Инженер подписывает ваши образцы и платит вам."],
	"16:add": ["You add the card to your deck. The merchant locks the shop.", "Вы вкладываете карту в колоду. Торговец запирает лавку."],
	"16:replace": ["You leave the old spell on the shelf and take the new one.", "Старое заклинание вы оставляете на полке и берёте новое."],
	"16:reserve_add": ["You put the card away for later. The merchant locks the shop.", "Вы убираете карту в запас. Торговец запирает лавку."],
	"16:reserve_replace": ["You leave your old spare card and take this one.", "Прежнюю запасную карту вы оставляете и берёте эту."],
	"16:library_notes": ["You tie up the last bale. The merchant pays you and leaves.", "Вы увязываете последний тюк. Торговец платит и уезжает."],
	"17:opening_spell": ["The scholar makes you repeat the spell until you stop stumbling.", "Учёный заставляет вас повторять заклинание, пока вы не перестаёте сбиваться."],
	"17:scholar_notes": ["The scholar checks your copy, corrects one sign and pays you.", "Учёный проверяет вашу копию, исправляет один знак и платит вам."],
	"18:project": ["The scientist gives you the blank and its recipe.", "Учёный отдаёт вам заготовку и рецепт к ней."],
	"18:constructor_salvage": ["You sort the scrap. The scientist pays you and goes back to work.", "Вы разбираете лом. Учёный платит вам и возвращается к работе."],
	"19:engrave": ["The engineer blows the shavings off the card and gives back your deck.", "Инженер сдувает стружку со карты и возвращает вам колоду."],
	"19:cut_page": ["One cut, and the card is gone. Your deck is lighter.", "Один надрез — и карты нет. Колода стала тоньше."],
	"19:engraver_errand": ["You carry the plates. The engineer pays by weight.", "Вы носите пластины. Инженер платит по весу."],
	"21:folio": ["The trader unties the bundle and adds the cards to your deck.", "Торговец развязывает пачку и добавляет карты в вашу колоду."],
	"21:cart_errand": ["By evening the cards lie in four piles, and one pile nobody can name.", "К вечеру карты лежат в четырёх стопках, и ещё одну никто не берётся назвать."],
	"20:champion": ["The handler walks around the creature twice and nods.", "Погонщик дважды обходит создание и кивает."],
	"20:drill": ["The creature learns fast. The handler looks almost pleased.", "Создание учится быстро. Погонщик почти доволен."],
	"20:trait": ["It takes until dark, but the creature has learned the trick.", "До темноты уходит весь день, но создание освоило приём."],
	"20:handler_errand": ["You feed the monsters and keep your fingers. The handler pays.", "Вы кормите монстров и остаётесь с пальцами. Погонщик платит."],
}

static func text(profile: ELProfile, en: String, ru: String) -> String:
	return ru if ELRemakeText.language(profile) == "ru" else en

## Rules 17: every duel starts at full life, so these give its maximum.
const ROAD_LIFE := {
	"amber_seed": ["Gain 1 maximum life after every victory.", "После каждой победы максимум здоровья растёт на 1."],
	"travel_rations": ["Gain 1 maximum life on entering an event, merchant, camp, or treasure room.", "Максимум здоровья растёт на 1 при входе в событие, лавку, лагерь или сокровищницу."],
	"pilgrims_flask": ["Resting at camp gives 2 more maximum life.", "Отдых в лагере увеличивает максимум здоровья ещё на 2."],
	"blood_crown": ["Fight one hero level higher, up to level 20. You can no longer take maximum life instead of a spell reward.", "Уровень героя в бою выше на один, но не выше 20-го. Больше нельзя брать здоровье вместо заклинания в награде."],
	"living_heart": ["Gain 8 maximum life. Pay 20% more at merchants. Apply this and the Merchant's Seal discount before rounding the price up.", "Максимум здоровья увеличивается на 8. Цены у торговцев выше на 20%. Надбавка и скидка Печати торговца применяются до округления цены вверх."],
}

## Rules 18: spell potency reaches Hunger, the gases and the toxins too.
## Rules 20 (ELExpeditionBuilds.extra_charges).
const FAIR_BOOKS := {
	"book_clasp": ["With 12 or fewer cards in your active deck, you draw one more card every second turn, your creatures arrive with +1/+1 and spell potency is +1. Instead of a spell reward you can cut out up to two copies of one spell.", "Если в боевой колоде не больше 12 карт, каждый второй ход вы берёте ещё одну карту, ваши создания получают +1/+1, а сила заклинаний выше на 1. Вместо заклинания в награду можно вырезать из колоды до двух копий одного заклинания."],
	"restless_hourglass": ["Your active deck may shrink to 5 cards. With 8 or fewer, you draw one more card every second turn, your creatures arrive with +2/+2 and spell potency is +2. Instead of a spell reward you can cut out up to two copies of one spell.", "Боевую колоду можно сократить до 5 карт. Если их не больше 8, каждый второй ход вы берёте ещё одну карту, ваши создания получают +2/+2, а сила заклинаний выше на 2. Вместо заклинания в награду можно вырезать из колоды до двух копий одного заклинания."],
}
const VENOM_FORK := ["Spell potency +2: spells you cast from your hand deal and heal 2 more, enchantments on creatures give or take 2 more, and every kind of Hunger, gas and toxin takes 2 more.", "Сила заклинаний +2: заклинания из руки наносят и лечат на 2 больше, чары на созданиях дают или отнимают на 2 больше, а все виды Голода, газы и токсины отнимают на 2 больше."]

## Rules 20: and what is used again each turn.
const REUSED_FORK := ["Spell potency +2: spells you cast from your hand deal and heal 2 more, those with Recycling on every use, enchantments on creatures give or take 2 more, and every kind of Hunger, gas and toxin takes 2 more.", "Сила заклинаний +2: заклинания из руки наносят и лечат на 2 больше, многократные — при каждом использовании, чары на созданиях дают или отнимают на 2 больше, а все виды Голода, газы и токсины отнимают на 2 больше."]

static func relic(profile: ELProfile, id: String, balanced := false, full_life := false, venom := false, fair := false) -> Dictionary:
	if not RELICS.has(id): return {}
	var row: Array = RELICS[id]
	var description := text(profile, row[2], row[3])
	if balanced and id == "purifier_stone":
		description = text(profile, "Remove a spell at a merchant for 25 less gold, before price modifiers. One removal per visit.", "Удаление заклинания у торговца стоит на 25 золотых меньше до применения скидок и надбавок. Одно удаление за визит.")
	elif balanced and id == "ember_purse":
		description = text(profile, "Win a duel by the end of round 8 to earn 12 extra gold.", "Победа не позднее 8-го раунда приносит ещё 12 золотых.")
	if full_life and ROAD_LIFE.has(id): description = text(profile, ROAD_LIFE[id][0], ROAD_LIFE[id][1])
	if venom and id == "harmony_fork": description = text(profile, VENOM_FORK[0], VENOM_FORK[1])
	if fair and id == "harmony_fork": description = text(profile, REUSED_FORK[0], REUSED_FORK[1])
	if fair and FAIR_BOOKS.has(id): description = text(profile, FAIR_BOOKS[id][0], FAIR_BOOKS[id][1])
	var lore: Array = RELIC_LORE[id]
	description += "\n" + text(profile, lore[0], lore[1])
	return {"id": id, "title": text(profile, row[0], row[1]), "description": description}

static func event(profile: ELProfile, index: int, rebalanced := false) -> Dictionary:
	if rebalanced:
		if index < 0 or index >= SCENES.size(): return {}
		var scene: Array = SCENES[index]
		return {"title": text(profile, scene[0], scene[1]), "description": text(profile, scene[2], scene[3])}
	if index < 5 or index >= 5 + EVENTS.size(): return {}
	var row: Array = EVENTS[index - 5]
	return {"title": text(profile, row[0], row[1]), "description": text(profile, row[2], row[3])}

static func outcome(profile: ELProfile, key: String) -> String:
	if not OUTCOME_LINES.has(key): return ""
	var row: Array = OUTCOME_LINES[key]
	return text(profile, row[0], row[1])

static func keystone(profile: ELProfile, id: String, full_life := false) -> Dictionary:
	if not KEYSTONES.has(id): return {}
	var row: Array = KEYSTONES[id]
	var lore: Array = KEYSTONE_LORE[id]
	return {"id": id, "title": text(profile, row[0], row[1]),
		"description": (text(profile, ROAD_LIFE[id][0], ROAD_LIFE[id][1]) if full_life and ROAD_LIFE.has(id) else text(profile, row[2], row[3])) + "\n" + text(profile, lore[0], lore[1])}
