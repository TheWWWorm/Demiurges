const tactics=[
 ['HOAM FLOD AVMK','Hostile Ambience makes new enemies enter rested. Flood keeps ground creatures down while your Aviaks can still fly over them.','Вражеские создания выходят на поле уставшими. Наводнение не даёт наземным созданиям подняться, а ваши авиаки продолжают атаковать.'],
 ['CNAR FLOD','Condensed Air holds flyers down. Flood covers the ground. Together they also stop your own creatures from getting up normally.','Одно заклинание удерживает летающих, другое — наземных. Вместе они мешают подниматься и вашим созданиям.'],
 ['MGHT AVAS','With Might, the Assassin hits for five and only Walls can block it. Its one toughness still leaves it vulnerable to a single point of damage.','С усилением убийца наносит 5 урона, а блокировать его могут только стены. Но ему по-прежнему достаточно получить 1 урон, чтобы погибнуть.'],
 ['BLDG ICST','Ice Storm rests enemy creatures other than Walls. The Black Dragon can then destroy a rested target. Regeneration can still save it.','Ледяная буря утомляет врагов, кроме стен. Затем чёрный дракон может уничтожить уставшую цель, если её не спасёт регенерация.'],
 ['SWHL SEHL RVHL SPTR','Thirsty Creatures taxes both armies at the start of their turns. Halos can steal any ether the opposing hero has left in reserve.','Обе армии требуют эфир в начале своего хода. Нимбы могут украсть эфир, оставшийся в запасе у противника.'],
 ['LMMN LMWD LMWA','The Monk returns a fallen Lamia to hand. With the Warlord in play, the Warrior costs five ether to summon again.','Монах возвращает погибшую ламию в руку. При полководце повторный вызов воина стоит всего 5 эфира.'],
 ['GBGN SPWR GBIN GBBR','Gibberlings normally stay rested after an attack. Spirit of War readies one and gives it Restless, letting the Gang threaten repeated unblockable hits and discards.','Обычно гибберлинги остаются уставшими после атаки. Дух войны поднимает создание и делает его неутомимым. Банда может снова атаковать без блокировки и заставлять противника сбрасывать карты.'],
 ['WRSP SHSP CLSP WZSP','The Shaman protects Warrior Spirits with extra toughness and can ready them. The Cleric can bring a fallen Warrior Spirit straight back into play.','Шаман повышает стойкость призраков-воинов и может поднять их. Жрец возвращает павшего воина прямо на поле боя.'],
 ['NWLF STRG BROT','Strength turns a Night Wolf into a five-power attacker that only Walls can block. Burnout can then sacrifice the Wolf to deal five more damage.','Усиленный ночной волк наносит 5 урона, а блокировать его могут только стены. Затем можно пожертвовать волком, чтобы нанести ещё 5 урона.'],
 ['BATT GBAT VBAT','A Bat and a Giant Bat beside a Vampire Bat raise its life drain to three. Leave the smaller Bats in play to keep the drain strong.','Если рядом с вампиром есть ещё две летучие мыши, он отнимает 3 жизни. Берегите младших летучих мышей, чтобы сохранить этот урон.'],
 ['KBEL KBSH KBWR','Two Shamans and an Elder can deal four damage every turn for zero extra ether. A Warrior makes the Kobolds hit harder in combat. It does not increase shot damage.','Два шамана и старейшина могут наносить по 4 урона каждый ход без затрат эфира. Воин повышает силу кобольдов в бою, но урон от выстрелов остаётся прежним.'],
 ['JYHD CRBL IMML','First strike helps the surviving attackers use their extra power before blockers hit back. Check their toughness before casting Rage.','Первый удар позволяет нанести усиленный урон до ответа защитников. Проверьте стойкость своей армии перед применением Ярости.'],
 ['TREM FRST RNST','Tremor answers a small army once. Rain of Stones deals two to every enemy creature on each activation and is ready to use again next turn.','Сотрясение останавливает небольшую армию один раз. Каменный дождь наносит 2 урона каждому вражескому созданию, и его можно применить снова на следующем ходу.'],
 ['COMT FRBL','Comet can spend a large reserve of ether in one shot. Fireball trades that burst for two damage per activation at a cost of one ether.','Комета позволяет потратить запас эфира на один мощный удар. Огненный шар можно использовать снова, расходуя 1 эфир на 2 урона.'],
 ['ERQA WLMG','Earthquake hits ground creatures on both sides. A flying Wall of Magma can remain to cover your hero.','Землетрясение поражает наземные создания с обеих сторон. Летающая стена магмы остаётся защищать героя.'],
 ['TIWK TIQN MOTI','Two Workers give each other a second bonus. Each is a 2/4, each Warrior is a 4/4, and a Queen pushes those Warriors to 4/6. Mother Tick makes the brood Restless.','Два рабочих клеща усиливают друг друга до 2/4, а воинов до 4/4. Королева доводит воинов до 4/6. Матка даёт всему выводку неутомимость.'],
 ['MOBE BEWK BEQN BEWR','Mother Bee produces a flying Warrior for two ether and gives the Bees first strike. The Queen adds power and toughness to the whole swarm.','Матка создаёт летающего воина за 2 эфира и даёт пчёлам первый удар. Королева повышает силу и стойкость всего роя.'],
 ['MAHO MYHO','Both Hornets fly and strike first. Even a larger creature that survives the hit faces destruction at the end of combat.','Оба шершня летают и бьют первыми. Даже если более крупное создание переживёт удар, оно может погибнуть в конце боя.'],
 ['HAST ASLT STWO','Strength of Woods gives every friendly creature two extra power. First strike and trample let even a swarm of small attackers put that power to use.','Сила леса даёт всем вашим созданиям по 2 силы. Первый удар и кровожадность помогают использовать эту прибавку даже мелким существам.'],
 ['CAFG SACR ENWO','A 0/6 Carnivorous Fingus can block early. Sacrificing it to Dissolution later yields five ether after the activation cost. Extra toughness increases that return.','В начале боя создание 0/6 может блокировать атаки. Позже его жертва принесёт 5 эфира с учётом стоимости активации. Дополнительная стойкость увеличит выгоду.'],
 ['TRSN SWSN GLDT','Glitterdust rests blockers without Restless. A Snake that gets through can leave venom on the opposing hero for later turns.','Блёстки утомляют защитников, кроме неутомимых. Пробившаяся змея может отравить противника на последующие ходы.'],
 ['BEHD BHWR BHMO','More friendly Evil Eyes raise the toughness limit of the basic Eye’s destroy ability. The Mother also lets the Eyes fly past Walls.','Чем больше у вас злых глаз, тем более стойкую цель может уничтожить обычный глаз. Матка также позволяет глазам обходить стены.'],
 ['MNHP HOPR MXHP','Hoppers can attack as soon as they arrive. Once three more creatures lie above a Hopper in its owner’s graveyard, it can return at the end of that owner’s turn.','Прыгуны атакуют сразу после появления. Если над прыгуном на кладбище владельца лежат ещё три создания, он может вернуться в конце хода владельца.'],
 ['FMFI MLFI BDEX','Body Exchange can put a fallen Fighter back into play. The Fighter can then bring back cheaper creatures with its own ability.','Обмен телами может вернуть павшего бойца в игру. Затем боец способен оживлять более дешёвых созданий.'],
 ['DISM DELS','Disempower reduces power by six. Delusion swaps that reduced power into toughness, which can kill a creature even if it can regenerate.','Лишение Силы снижает силу на 6. Обмен силы и стойкости может снизить стойкость до нуля и убить даже регенерирующее создание.'],
 ['BRMZ IRMZ STMZ DRGS DPGS','Gas weakens both armies, but Mechozauruses are immune. Their own recurring damage to your hero still matters.','Газ ослабляет обе армии, но механозавры невосприимчивы к нему. При этом они по-прежнему наносят урон вашему герою.'],
 ['WETX STTX WLDT','Toxins keep dealing damage even while attacks are blocked. Protect your hero until the enchantment has had time to work.','Токсины продолжают наносить урон, пока атаки заблокированы. Защищайте своего героя, пока чары действуют.'],
 ['CTMN ENRG ALST CLFR','Energize readies Cutter Man without a sacrifice. Alpha Strike turns the 7/4 into a 14/1 with first strike and trample. It dies at the end of the opponent’s turn.','Поднятие без жертвы позволяет атаковать. Альфа-удар превращает 7/4 в 14/1 с первым ударом и кровожадностью. В конце хода противника создание погибает.'],
 ['AVEL AVMK AVAS','With two Elders in play, the Elders are each 4/4 and the starting 1/2 Scouts become 3/4. Enemy Aviaks benefit too.','При двух старейшинах каждый из них становится 4/4, а начальные разведчики 1/2 становятся 3/4. Вражеские авиаки тоже получают бонус.'],
 ['FRWN MDBL GRUN','Against a five-card hand, return three enemy creatures and cast Mind Blast. Five ether clears the board and deals six damage. Count your own cards first.','Если у противника пять карт, верните ему ещё три создания и примените взрыв разума. За пять единиц эфира поле опустеет, а противник получит шесть урона. Сначала пересчитайте свои карты.'],
 ['WEAK KBSH','Weaken can leave a creature with one toughness. A ready Shaman can finish it without spending ether. The starting book also has four Zaps.','Ослабление может оставить цели одну единицу здоровья. Готовый шаман добьёт её бесплатно. В начальной книге есть ещё и четыре «Электрошока».'],
 ['ORSH ORGD ORWR OREL','Send the Shaman or the Warrior in first so the Guard can join. A Warrior makes the Guard a 3/6 first striker.','Сначала отправьте в бой шамана или воина, тогда страж сможет присоединиться. При воине страж с первым ударом станет 3/6.'],
 ['MNTX SPLK SACR','Ether Harvest refunds both ether spent on a Spitting Fingus. Turn it into a channel with Ether Feeding, or use Dissolution for an immediate return.','Жатва возмещает обе единицы эфира на призыв плюющегося гриба. Его можно обменять на канал или использовать для немедленного получения эфира.'],
 ['GRSN LASN THIF','A Grass Snake grows when it hits a hero. Thief makes that same hit strip three cards, so even one opening can change the fight.','Травяная змея растёт, нанося урон герою. С воровством она заодно вынудит его сбросить три карты.'],
 ['OVRL ALST','Overload turns the one-ether starting Mech Worm into a 6/6 that can attack immediately. Alpha Strike is a separate way to end a fight with a large attacker.','Перегрузка превращает начального червя за единицу эфира в 6/6 с немедленной атакой. Для завершающего удара крупным созданием подойдёт и альфа-удар.'],
 ['DRGS DPGS WLDT','Gas makes ordinary attacks weaker. If a boosted creature still gets through, remove the Wall of Distortion before the attack to buy a turn.','Газ ослабляет обычные атаки. Если усиленное создание всё ещё опасно, уберите стену искажения до атаки и выиграйте ход.']
]

const titles=[
 ['Keep ground creatures down','Против наземных существ'],
 ['Stop both armies from readying','Как удержать обе армии в покое'],
 ['Five damage through a gap','Удар на пять единиц'],
 ['Give Black Dragon a target','Цель для чёрного дракона'],
 ['Drain the enemy’s ether','Лишите врага эфира'],
 ['Bring back a Lamia Warrior','Верните ламию-воительницу'],
 ['Attack again with Gibberlings','Повторная атака гибберлинов'],
 ['Keep Warrior Spirits in play','Защита духов-воинов'],
 ['Strike first, then sacrifice','Сначала атака, затем жертва'],
 ['Feed the Vampire Bat','Усильте мышь-вампира'],
 ['Use Kobold Shamans twice','Второй выстрел шаманов'],
 ['Give attackers first strike','Первый удар для атакующих'],
 ['Clear the field each turn','Урон по всей армии каждый ход'],
 ['Choose between burst and repeat damage','Разовый или повторный урон'],
 ['Defend from the air','Оборона с воздуха'],
 ['Build a Tick army','Армия клещей'],
 ['Grow a flying swarm','Летающий рой'],
 ['Hunt larger creatures','Охота на крупных существ'],
 ['Push damage past blockers','Пробейте оборону'],
 ['Turn toughness into ether','Превратите здоровье в эфир'],
 ['Open a path for venom','Проложите путь для яда'],
 ['Raise the Evil Eye’s limit','Усильте злобоглаза'],
 ['Bring Hoppers back','Возвращение прыгунов'],
 ['Recover several creatures','Верните сразу несколько существ'],
 ['Turn lost power into lost toughness','Обмен силы и здоровья'],
 ['Fight inside the gas','Бой в облаке газа'],
 ['Give toxins time to work','Выиграйте время для токсина'],
 ['Set up a 14-power attack','Подготовьте атаку силой 14'],
 ['Amplify the starting Scouts','Усильте начальных разведчиков'],
 ['Count the extra cards','Считайте лишние карты'],
 ['Aim two shots at one target','Два выстрела по одной цели'],
 ['Keep a Guard attacking','Дайте стражу возможность атаковать'],
 ['Keep the cheap summons coming','Восполняйте эфир за призыв'],
 ['Make the first hit count','Используйте первый удар'],
 ['Attack with the starting Worm','Атакуйте начальным червём'],
 ['Pay to steal a turn','Выиграйте время']
]
const noteTitle=n=>esc(titles[tactics.indexOf(n)][lang])
function showNotes(pos=0,selected=''){
 const included=tactics.filter(n=>cards[n[0].split(' ')[0]].f===faction)
 const head=L('Battle notes','Тактика')
 const title=factions[faction][lang]
 let html='<div class="tactics"><div class="battlehead"><div class="eyebrow">'+ico(faction,'crest')+title+'</div><h2>'+head+'</h2></div>'
 html+=startingBook(faction)
 for(const n of included){
  const items=n[0].split(' ').map(k=>cards[k])
  const high=Math.max(...items.map(c=>c.t))
  html+='<article><div class="nhead"><h3>'+noteTitle(n)+'</h3><span>'+tier(high)+'</span></div><div class="chips">'+items.map(c=>chip(c,{})).join('')+'</div><p>'+esc(n[1+lang])+'</p></article>'
 }
 openSheet('tactics',html+'</div>',title+' · '+head)
 sheet.scrollTop=pos
 if(selected)surface.querySelector('[data-go="'+selected+'"]')?.focus({preventScroll:true})
}
