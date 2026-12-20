const hyphens=new Map((
 'Abomi|nation Annihi|lation Attrac|tion Canni|balism Carni|vorous Catas|trophe Cleans|ing Con|densed Crea|tures De|pressing Dis|empower Dis|enchant Dis|integrate Disso|lution Dis|tortion Domi|nance Earth|quake Ele|mental Endur|ance Enforce|ments Enlight|enment En|venoming Fire|storm Gargan|tuan Gibber|ling Glitter|dust Hurri|cane Immo|bilize Incon|sistent Insti|gator Irri|tation Light|ning Martyr|dom Mecho|zaurus Patri|arch Phan|tasmal Poly|morph Rein|forced Reso|nance Sacri|fice Sacri|ficial Scle|rosis Spiri|tual Suffo|cating Super|nova Symbi|osis Unsum|moning '+
 'Анниги|ляция Армиро|ванный Бес|кровие Бешен|ство Благо|словение Брон|зовое Брон|зовый Васили|ска Весе|лящий Воз|душная Возрож|дение Враж|дебное Гиббер|лин Гигант|ская Господ|ство Дезинте|грация Древес|ная Живу|честь Земле|трясение Злобо|глаз Иска|жение Исто|щение Исце|ление Канни|бализм Ката|строфа Клони|рование Клубя|щийся Крем|невая Маги|ческий Мастер|ская Механи|ческий Мисти|ческий Навод|нение Обжи|гающий Обнов|ление Оздо|ровление Окру|жение Опусто|шающий Ослаб|ляющий Отрав|ление Очища|ющая Парали|зация Пепель|ный Переад|ресация Пере|грузка Пере|подчинение Пере|становка Пилиль|щик Плото|ядный Подав|ляющий Под|зарядка Потро|шитель Превра|щение При|зрачный Притя|жение Причуд|ливый Про|клятая Про|клятие Просве|щение Равно|весие Разво|площение Раздра|жение Разоча|рование Разру|шающий Разру|шение Разру|шитель Раскрой|щик Рассе|яние Реаль|ности Ремонт|ная Само|восста|новление Само|пожерт|вование Сверх|новая Старей|шина Стой|кость Удуша|ющий Форси|рование Черве|завр Эле|менталь воитель|ница гиббер|линов жертво|приношения злобо|глазов иска|жения коболь|дов лето|писец некро|мант нереаль|ности повели|тельница подстре|катель'
).split(' ').map(s=>[s.replaceAll('|',''),s.replaceAll('|','\u00ad')]))
const measure=document.createElement('canvas').getContext('2d')
const lineOptions=new Map()
function nameOptions(raw){
 if(lineOptions.has(raw))return lineOptions.get(raw)
 const s=raw.split(/([ -])/).map(word=>hyphens.get(word)||word).join('')
 const offsets=[...s.matchAll(/[ \u00ad-]/g)].map(t=>t.index)
 const possibilities=[]
 function add(start,parts,penalty){
  const remaining=s.slice(start).replaceAll('\u00ad','')
  possibilities.push({rows:[...parts,remaining],penalty})
  if(parts.length===2)return
  for(const p of offsets){
   if(p<=start||p+1===s.length)continue
   const breakWord=s[p]==='\u00ad'
   const first=s.slice(start,p).replaceAll('\u00ad','')+(s[p]===' '?'':'-')
   add(p+1,[...parts,first],penalty+(breakWord?8:0))
  }
 }
 add(0,[],0)
 lineOptions.set(raw,possibilities)
 return possibilities
}
function fitNames(box){
 const first=box.querySelector('.node .label')
 if(!first||!first.clientHeight)return
 const size=first.closest('.node').getBoundingClientRect().width-5
 const style=getComputedStyle(first)
 const font=style.fontWeight+' '+style.fontSize+' '+style.fontFamily
 if(!measure)return
 if(box.dataset.sizing===size+font)return
 box.dataset.sizing=size+font
 measure.font=font
 const widths=new Map()
 const widthOf=s=>{
  if(!widths.has(s))widths.set(s,measure.measureText(s).width)
  return widths.get(s)
 }
 const items=[]
 for(const n of box.querySelectorAll('.node')){
  const name=cards[n.dataset.id].name[lang]
  let best=Infinity,rows=[]
  for(const q of nameOptions(name)){
   const widths=q.rows.map(widthOf)
   const high=Math.max(...widths),low=Math.min(...widths)
   const over=Math.max(0,high/size-1)
   const value=(widths.length-1)*3+over*38+over*over*108+(1-low/high)*1.8+q.penalty
   if(value<best){best=value;rows=q.rows}
  }
  const el=n.querySelector('.label')
  el.classList.add('fit')
  el.textContent=rows.join('\n')
  el.style.transform=''
  items.push(el)
 }
 const ratios=items.map(e=>Math.min(1,(size+.25)/e.getBoundingClientRect().width))
 items.forEach((e,i)=>{if(ratios[i]<1)e.style.transform='scaleX('+ratios[i]+')'})
}

function startingBook(f){
 const name=L('Level-one starting book','Начальная книга героя 1-го уровня')
 return '<div class="opening"><div class="sectionlabel">'+name+'</div><div class="startrow">'+book.base[f].map(a=>'<details class="basic" name="starters"><summary>'+img(a)+'<span><b>'+a.n+' × </b>'+label(a)+'</span></summary><div>'+currencyText(a)+'<p>'+esc(a.desc[lang])+'</p></div></details>').join('')+'</div></div>'
}
function currencyText(c){return '<b class="basicvalue">'+ico('aether')+c.cost+L(' ether',' эфира')+(c.pt?' · '+esc(c.pt):'')+'</b>'}
function timing(c){
 const heroLevels=[1,5,8]
 const heading=L('When the base cost is available','Когда хватит эфира на базовую цену')
 return '<div class="timebox"><div class="sectionlabel">'+heading+'</div><div class="timing">'+heroLevels.map(x=>'<div><span>'+L('Hero level ','Уровень героя ')+x+'</span><b>'+L('Turn ','Ход ')+book.curve[x][c.cost]+'</b></div>').join('')+'</div><p class="footnote">'+L('Natural ether income only. Extra payments and abilities cost more.','Только естественный прирост эфира. Доплаты и способности считаются отдельно.')+'</p></div>'
}
function sketchNote(c){
 const note=!c.sketch?L('This card was absent from the original player sketch.','Карты нет на исходной схеме игрока.'):''
 const about=c.self?'<p class="self">'+L('Printed stats','Базовые параметры')+' <b>'+esc(c.pt)+'</b> · '+L('With its own bonus','Со своим бонусом')+' <b>'+esc(c.self)+'</b></p>':''
 return (note?'<p class="footnote">'+note+'</p>':'')+about
}

const book=JSON.parse(document.getElementById('research-data').textContent)
const {cards,banners,price,gates,oldPrices}=book
const factions={Blue:['Kinets','Кинеты'],Red:['Chaots','Хаоты'],Green:['Vitals','Виталы'],Black:['Synthets','Синтеты']}
const marked={Blue:['SWHL','AVEL','GBGN'],Red:['BROT','KBSH','WLBR'],Green:['GLDT','TIWK','GRSN'],Black:['WETX','CTMN','OVRL']}
const roman=['','I','II','III','IV','V']
const list=Object.values(cards)
const $=s=>document.querySelector(s), $$=s=>Array.from(document.querySelectorAll(s))
const ico=(k,cls='ico')=>'<svg aria-hidden="true" class="'+cls+'"><use href="#i-'+k+'"/></svg>'
const esc=v=>String(v).replace(/[&<>"']/g,k=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[k]))
const unique=(arr)=>Array.from(new Set(arr))
const small=matchMedia('(max-width:1159px)'), narrow=matchMedia('(max-width:940px)')
const sheet=$('#sheet'), surface=$('#sheetInner')
let lang=0, faction='Green', banner=-1, focus=false, compare='off', active='TIWK', pinned='TIWK'
let dialogMode='', resultIndex=0, displaying=[], lastKey='', oldFocus=null, undo=null
const L=(en,ru)=>lang?ru:en
const label=c=>esc(c.name[lang])
const branch=c=>esc(banners[c.f][c.b][lang])
const currency=n=>'<i class="vial" aria-hidden="true"></i> '+n
const tier=n=>L('Tier ','Уровень ')+roman[n]
const subset=(f,b=-1)=>list.filter(c=>c.f===f&&(b<0||c.b===b))
const chosen=()=>cards[active]||cards[marked[faction][0]]
function branchPath(c){
 let path=[]
 let node=c
 while(node){
  path.unshift(node)
  node=node.parents.length===1?cards[node.parents[0]]:null
 }
 return path
}
function children(c){return list.filter(a=>a.parents.includes(c.id))}
function connected(c){return [...new Set([...reachable(c,true),...reachable(c,false)])]}
function refreshPath(c,flag=true){
 const set=new Set(connected(c).map(n=>n.id))
 for(const el of $$('#tree .node')){
  el.classList.toggle('onpath',set.has(el.dataset.id))
  el.classList.toggle('active',c.id===el.dataset.id)
 }
 for(const p of $$('#tree .wires path'))p.classList.toggle('lit',set.has(p.dataset.to)&&set.has(p.dataset.from))
 if(flag)drawDetails(c)
}
function showCard(code,remember=false){
 if(!cards[code])return
 if(remember)pinned=code
 active=code
 refreshPath(cards[code])
}
function nameVisible(c){
 const soft=lang?{
 'Разрушение':'Разру­шение','Механозавр':'Механо­завр','Гигантская':'Гигант­ская','Стремительность':'Стреми­тельность','Восстановление':'Восста­новление'
 }:{
 'Abomination':'Abomi­nation','Mechozaurus':'Mecho­zaurus','Enlightenment':'Enlight­enment','Sacrificial':'Sacri­ficial','Cannibalism':'Canni­balism','Carnivorous':'Carni­vorous','Suffocating':'Suffo­cating','Inconsistent':'Incon­sistent','Catastrophe':'Catas­trophe','Enforcements':'Enforce­ments','Unsummoning':'Unsummon­ing','Disintegrate':'Disinte­grate','Annihilation':'Annihi­lation','Glitterdust':'Glitter­dust'
 }
 return label(c).split(' ').map(w=>soft[w]||w).join(' ')
}
function img(c){return '<img width="50" height="50" class="art" alt="" draggable="false" src="'+c.art+'">'}
function iconbox(c,marker=''){return '<span class="iconbox">'+img(c)+marker+'</span>'}
function tile(c,print){
 const past=compare==='old'?c.old:compare==='draft'?c.draft:c.sketch
 const changed=compare!=='off'&&!print
 const diff=changed?c.t-past:0
 const marker=changed&&diff!==0?'<span class="move '+(!past?'unknown':diff<0?'lower':'later')+'" aria-hidden="true">'+(!past?'?':(diff>0?'↑':'↓')+Math.abs(diff))+'</span>':!c.sketch?'<span class="unpictured" aria-hidden="true">∗</span>':''
 const tag=print?'div':'button'
 const alt=label(c)+', '+tier(c.t)+', '+price[c.t-1]+L(' research points',' очков исследований')+(c.parents.length?L(', requires ',', нужно ')+parents(c).map(label).join(L(' or ',' или ')):'')+(changed&&past?L(', compared to ',', для сравнения ')+roman[past]:'')
 return '<'+tag+' style="grid-column:'+(c.col+1)+'" class="node '+(changed&&!diff?'same':'')+'" data-id="'+c.id+'" aria-label="'+alt+'" '+(print?'':'aria-haspopup="dialog"')+'>'+iconbox(c,marker)+'<span class="label">'+nameVisible(c)+'</span></'+tag+'>'
}
function matrix(f,only=-1,print=false){
 let html='<div class="axis"><div class="axis-h">'+L('Tier<br>& cost','Уровень<br>и цена')+'</div>'
 for(let t=5;t>=1;t--){
  const gate=gates[t-1]
  html+='<div class="axisrow" aria-label="'+tier(t)+'"><b>'+roman[t]+'</b><span class="price">'+currency(price[t-1])+'</span><span class="gate">'+(t===1?L('Start','Старт'):ico('lock')+gate)+'</span></div>'
 }
 html+='</div>'
 for(const [b,titles] of banners[f].entries()){
  if(only>=0&&b!==only)continue
  const group=subset(f,b)
  const title=esc(titles[lang])
  const edit=editing&&!print
  const tag=print||only>=0||edit?'div':'button'
  const columns=bannerColumns(group,edit)
  html+='<section class="banner" data-group="'+b+'" style="--cols:'+columns+'" aria-label="'+title+'">'
  html+='<'+tag+' class="banner-h" data-banner="'+b+'"'+(tag==='button'?' title="'+L('Focus on ','Открыть знамя «')+title+(lang?'»':'')+'"':'')+'><i class="orn"></i>'+title+'<i class="orn"></i>'+(tag==='button'?ico('open'):'')+'</'+tag+'>'
  for(let t=5;t>=1;t--){
   html+='<div class="row" data-tier="'+t+'">'+rowContents(group,b,t,columns,edit,print)+'</div>'
  }
  html+='</section>'
 }
 return html+'<svg aria-hidden="true" class="wires"></svg>'
}
function header(){
 document.documentElement.lang=lang?'ru':'en'
 document.body.dataset.faction=faction
 document.title=L('Research trees · Etherlords I','Деревья исследований · Демиурги')
 $('#series').textContent=L('Etherlords I','Демиурги')
 $('#pageTitle').textContent=L('Research trees','Исследования')
 $('#factions').setAttribute('aria-label',L('Factions','Фракции'))
 $('#factions').innerHTML=Object.entries(factions).map(([f,v])=>'<button data-faction="'+f+'" aria-pressed="'+(f===faction)+'" class="faction">'+ico(f,'crest')+v[lang]+'</button>').join('')
 $('#language').textContent=L('RU','EN')
 $('#findText').textContent=L('Find a card','Найти карту')
 for(const [k,msg] of Object.entries({language:L('На русском','In English'),rules:L('Research rules','Правила исследований'),find:L('Find a card ( / )','Найти карту ( / )'),print:L('Print all four trees','Распечатать все четыре дерева')})){
  $('#'+k).title=msg
  $('#'+k).setAttribute('aria-label',msg)
 }
 $('#insights span').textContent=L('Battle notes','Тактика')
 const strip=$('#starterStrip')
 const starterCards=book.strip[faction].map(id=>book.base[faction].find(c=>c.id===id))
 strip.innerHTML='<span>'+L('Starters','Базовые')+'</span>'+starterCards.map(c=>'<span title="'+label(c)+'">'+img(c)+'</span>').join('')
 strip.setAttribute('aria-label',L('Starting cards from the sketch. Open the full starting book.','Начальные карты со схемы. Открыть полную книгу.'))
 $('#print span').textContent=L('Print all','Печать')
 $('#compare').innerHTML=['off','sketch','draft','old'].map((v,i)=>'<option value="'+v+'">'+L(['Compare tiers','Player sketch','First draft','Release tree'][i],['Сравнить','Схема игрока','Первый вариант','Было в игре'][i])+'</option>').join('')
 $('#compare').value=compare
 $('#compare').setAttribute('aria-label',L('Compare tiers','Сравнение уровней'))
 $('#compareWrap').classList.toggle('enabled',compare!=='off')
 $('#legend').innerHTML=compare==='off'?'<span>'+ico('arrow')+L('Unlocks next card','Открывает карту')+'</span><span>'+currency('')+L('First copy','Первая копия')+'</span><span>'+ico('lock')+L('Banner progress','Прогресс знамени')+'</span>':'<span><i>↑</i>'+L('Moved later','Позже')+'</span><span><i class="early">↓</i>'+L('Moved earlier','Раньше')+'</span><span>'+L('Number of tiers moved','На сколько уровней')+'</span>'+(compare==='sketch'&&subset(faction).some(c=>!c.sketch)?'<span>? '+L('No match','Не найдено')+'</span>':'')
}
function render(){
 const single=!editing&&(small.matches||focus)
 const c=chosen()
 banner=single?c.b:-1
 $('#viewer').classList.toggle('solo',single)
 $('#modebar').innerHTML=single?(!small.matches?'<button data-banner="-1">'+ico('grid')+L('All banners','Все знамёна')+'</button>':'')+banners[faction].map((e,i)=>'<button data-banner="'+i+'" aria-pressed="'+(i===banner)+'">'+esc(e[lang])+'</button>').join(''):''
 if(editing)$('#modebar').innerHTML=''
 $('#tree').innerHTML=matrix(faction,banner)
 renderWorkshop()
 $('#tree').classList.toggle('changed',compare!=='off')
 $('#tree').setAttribute('aria-label',factions[faction][lang]+L(' research tree',', дерево исследований'))
 $('#peek').setAttribute('aria-label',L('Card information','Сведения о карте'))
 header()
 if(compare==='off'&&subset(faction).some(card=>!card.sketch)){
  $('#legend').insertAdjacentHTML('beforeend','<span class="outside-label"><b>∗</b> '+L('Outside sketch','Вне схемы')+'</span>')
 }
 refreshPath(c)
 wires($('#tree'))
}
function switchFocus(code,newFocus=false){
 const c=cards[code]
 if(!c)return
 faction=c.f
 focus=newFocus
 pinned=active=selectedCard=code
 source=''
 render()
 if(editing)showInBoard(code)
}
function changeBanner(idx){
 if(idx===-1){focus=false;render();return}
 const a=chosen()
 switchFocus(a.b===idx?a.id:firstInBanner(faction,idx),!small.matches||focus)
}
function stats(c){
 return '<div class="stats"><span>'+ico('aether')+c.cost+L(' ether',' эф.')+'</span><span>'+esc(c.race[lang]||c.kind[lang])+'</span>'+(c.pt?'<span>'+esc(c.pt)+(c.self?' → '+esc(c.self):'')+'</span>':'')+'</div>'
}
function movement(c,full=false){
 function unit(key,val,now){return '<div'+(now?' class="now"':'')+'><span>'+key+'</span><b>'+val+'</b></div>'}
 const draft=unit(L('First draft','Вариант 1'),roman[c.draft]+(full?' <small>· '+[25,35,45,55,75][c.draft-1]+'</small>':''))
 const original=unit(L('Release','В игре'),roman[c.old]+(full?' <small>· '+oldPrices[c.old-1]+'</small>':''))
 return '<div class="compare'+(full?' four':'')+'">'+(full||compare!=='draft'?original:'')+unit(L('Sketch','На схеме'),roman[c.sketch]||'—')+(full||compare==='draft'?draft:'')+unit(L('Current','Сейчас'),roman[c.t]+(full?' <small>· '+price[c.t-1]+'</small>':''),true)+'</div>'
}
function identity(c,full=false){
 return '<div class="identity"><div class="eyebrow">'+branch(c)+' · '+tier(c.t)+(c.sketch?'':' · '+L('Outside sketch','Вне схемы'))+'</div><h2>'+label(c)+'</h2>'+stats(c)+(full?'<div class="footnote">'+esc(c.rarity[lang])+' · '+(c.race[lang]?esc(c.kind[lang])+' · ':'')+c.id+'</div>':'')+'</div>'
}
function brief(c){
 const p=branchPath(c)
 return '<div class="brief">'+iconbox(c)+identity(c)+'<div class="blurb">'+'<p>'+esc(c.desc[lang])+'</p>'+'<div class="crumbs">'+(c.parents.length>1?L('Any one of ','Любая из карт ')+parents(c).map(label).join(' · '):p.length>1?p.map(k=>k===c?'<strong>'+label(c)+'</strong>':'<span>'+label(k)+'</span>').join(ico('next')):L('No prerequisite card','Без карт-предшественниц'))+'</div></div>'+movement(c)+'<button class="details" data-inspect="'+c.id+'" aria-label="'+L('Card details','Подробнее')+'">'+ico('next')+'</button></div>'
}
function chip(a,c){
 const tag=a.id===c.id?'span':'button'
 return '<'+tag+' class="chip '+(a.id===c.id?'chosen':'')+'"'+(a.id===c.id?'':' data-go="'+a.id+'"')+'>'+img(a)+label(a)+'</'+tag+'>'
}
function group(k,html,style=''){return '<div class="group"><div class="sectionlabel '+style+'">'+k+'</div>'+html+'</div>'}
function details(c){
 const a=price[c.t-1],gate=gates[c.t-1]
 let s='<div class="profile"><div class="sheetTop">'+iconbox(c)+identity(c,true)+'</div><p class="desc">'+esc(c.desc[lang])+'</p>'
 s+=sketchNote(c)
 const fee=(kind,v)=>'<div><span>'+kind+'</span><strong>'+v+'</strong></div>'
 s+='<div class="fees">'+fee(L('First copy','Первая копия'),currency(a))+fee(L('Second / third','Вторая / третья'),(2*a)+' <em>/</em> '+(4*a))+fee(L('Banner progress','Прогресс'),gate?ico('lock')+' '+gate:L('Start','Старт'))+'</div>'
 s+=drawBranches(c)
 const notes=tactics.filter(n=>n[0].split(' ').includes(c.id))
 for(const note of notes){
  const linked=note[0].split(' ').filter(k=>k!==c.id)
  s+=group(ico('star')+noteTitle(note),'<p>'+esc(note[1+lang])+'</p><div class="chips">'+linked.map(k=>chip(cards[k],c)).join('')+'</div>','tip')
 }
 s+=timing(c)
 s+='<div class="group">'+movement(c,true)+'<p class="footnote">'+L('Tier and first-copy cost.','Уровень и цена первой копии.')+(c.sketch?'':' '+L('No matching card in the sketch.','На схеме карта не найдена.'))+'</p></div>'
 return s+'</div>'
}
function drawDetails(c){
 if(editing)return drawEditorCard(c)
 $('#peek').scrollTop=0
 $('#peek').innerHTML=banner!==-1&&!narrow.matches?details(c):brief(c)
}

const closeKey=()=>'<button class="close" data-close aria-label="'+L('Close','Закрыть')+'">'+ico('x')+'</button>'
function openSheet(type,body,title){
 if(!sheet.open)oldFocus=document.activeElement
 dialogMode=type
 sheet.className=type==='search'?'search':''
 sheet.setAttribute('aria-label',title)
 surface.innerHTML=closeKey()+body
 if(!sheet.open)sheet.showModal()
 sheet.scrollTop=0
 const target=surface.querySelector('input')||surface.querySelector('.close')
 target.focus({preventScroll:true})
}
function inspect(code,back=false){
 const c=cards[code]
 if(!c)return
 if(editing)selectedCard=code
 if(c.f!==faction||(banner!==-1&&c.b!==banner))switchFocus(c.id,focus)
 else showCard(c.id,true)
 const prev=undo&&undo.at(-1)
 const link=prev?'<button data-return class="back">'+ico('next')+esc(prev.type==='card'?cards[prev.code].name[lang]:prev.type==='tactics'?L('Battle notes','Тактика'):L('Search results','Результаты поиска'))+'</button>':''
 openSheet('card',link+details(c),c.name[lang])
}
function rules(){
 let v='<div class="guide"><h2>'+L('Reading the trees','Как читать дерево')+'</h2>'
 v+='<table><thead><tr>'+L(['Tier','Opens at','1st copy','2nd','3rd'],['Уровень','Прогресс','1-я копия','2-я','3-я']).map(t=>'<th scope="col">'+t+'</th>').join('')+'</tr></thead><tbody>'
 for(let t=0;t<price.length;t++){
  const cost=price[t]
  v+='<tr><td>'+roman[t+1]+'</td><td>'+(gates[t]||L('Start','Старт'))+'</td><td>'+cost+'</td><td>'+cost*2+'</td><td>'+cost*4+'</td></tr>'
 }
 v+='</tbody></table><p>'+L('Start at <strong>tier I</strong> and work upwards. Follow an arrow to unlock a card, including a card in the same tier. Any one incoming arrow is enough. A card without an incoming arrow only needs its tier to be open.','Начинайте с <strong>уровня I</strong> и двигайтесь вверх. Стрелка открывает следующую карту, даже на том же уровне. Достаточно любой из входящих стрелок. Для карт без входящей стрелки достаточно открыть уровень.')+'</p>'
 v+='<p>'+L('<strong>Banner progress</strong> counts all points spent in that banner and half the points spent in the other two. For example, 30 here and 60 elsewhere opens tier II here.','В <strong>прогресс знамени</strong> идут все очки, вложенные в него, и половина очков, потраченных на два других. Если потратить 30 очков здесь и 60 в других знамёнах, здесь откроется уровень II.')+'</p>'
 v+='<p>'+L('Each eligible hero gets a copy of the spell. Each researched copy gives one cast per battle without spending a rune. The cost in <strong>ether</strong> is paid in battle.','Каждый подходящий герой получает копию заклинания. С каждой изученной копией можно один раз за бой применить заклинание без руны. <strong>Эфир</strong> тратится в бою.')+'</p>'
 v+='<p>'+L('You get <strong>one free spell</strong> at the start and one more in each of tiers II, III and IV across all banners. If every spell in a new tier still needs a prerequisite, you get the free spell as soon as one becomes available.','В начале вы получаете <strong>одно бесплатное заклинание</strong> и ещё по одному на уровнях II, III и IV за все знамёна. Если все заклинания нового уровня пока закрыты, вы получите бесплатное заклинание, как только хотя бы одно из них станет доступно.')+'</p>'
 v+='<p>'+L('In <strong>Compare tiers</strong>, arrows on the portraits count how many tiers a card moved. A question mark means the card could not be matched to the player sketch.','В режиме <strong>«Сравнить»</strong> стрелки на картах показывают, на сколько уровней переместилась карта. Знак вопроса означает, что соответствие на схеме игрока не найдено.')+'</p></div>'
 openSheet('rules',v,L('Research rules','Правила исследований'))
}
const norm=v=>v.toLowerCase().replace(/ё/g,'е').normalize('NFD').replace(/\p{M}/gu,'').replace(/[^a-z0-9а-я]/gi,'')
const searchIndex=()=>list.map(c=>({c,keys:[...c.name,c.id,...banners[c.f][c.b],...factions[c.f]].map(norm)}))
function results(query,idx=0){
 lastKey=query
 const tok=norm(query)
 const rank=({c,keys})=>{
  if(!tok)return c.f===faction?0:1
  const i=keys.findIndex(s=>s===tok)
  if(i>=0&&i<3)return 0
  if(keys[0].startsWith(tok)||keys[1].startsWith(tok))return 1
  if(keys[0].includes(tok)||keys[1].includes(tok))return 2
  if(keys.slice(2).some(s=>s.includes(tok)))return 3
  return 4
 }
 displaying=searchIndex().map(k=>[k.c,rank(k)]).filter(a=>a[1]<4).sort((a,b)=>a[1]-b[1]||a[0].name[lang].localeCompare(b[0].name[lang],lang?'ru':'en')).map(k=>k[0])
 resultIndex=idx<displaying.length?idx:0
 const wrap=$('#results')
 wrap.innerHTML=displaying.length?displaying.map((c,i)=>'<button type="button" class="result" data-id="'+c.id+'" id="result-'+i+'" role="option" tabindex="-1" data-faction="'+c.f+'">'+img(c)+'<span><b>'+label(c)+'</b><small>'+factions[c.f][lang]+' · '+branch(c)+'</small></span><span class="right">'+tier(c.t)+'</span>'+ico(c.f,'crest')+'</button>').join(''):'<div class="noresults">'+L('No cards found. Try a different name.','Ничего не найдено. Попробуйте другое название.')+'</div>'
 $('#total').textContent=displaying.length+' / '+list.length
 wrap.scrollTop=0
 choose(resultIndex)
}
function choose(i){
 if(!displaying.length){$('#query').removeAttribute('aria-activedescendant');return}
 resultIndex=(i+displaying.length)%displaying.length
 const old=$('#results .picked')
 if(old){old.classList.remove('picked');old.setAttribute('aria-selected','false')}
 const newRow=$('#result-'+resultIndex)
 newRow.classList.add('picked')
 newRow.setAttribute('aria-selected','true')
 $('#query').setAttribute('aria-activedescendant',newRow.id)
 newRow.scrollIntoView({block:'nearest'})
}
function search(term='',idx=0){
 const inputName=L('Card, faction or banner','Карта, фракция или знамя')
 const content='<div class="searchbar">'+ico('lens')+'<input autocomplete="off" type="text" spellcheck="false" id="query" placeholder="'+inputName+'" aria-label="'+inputName+'" role="combobox" aria-controls="results" aria-autocomplete="list" aria-expanded="true"></div><div id="results" role="listbox" aria-label="'+L('Cards','Карты')+'"></div><div class="searchfoot"><span id="total" aria-live="polite"></span> · '+L('Search in English or Russian. Use ↑ ↓ and Enter.','Запросы на русском и английском. Выбор ↑ ↓ и Enter.')+'</div>'
 openSheet('search',content,L('Find a card','Найти карту'))
 $('#query').value=term
 $('#query').addEventListener('input',e=>results(e.target.value))
 results(term,idx)
}
function found(id){
 undo=[{type:'search',term:lastKey,idx:displaying.findIndex(c=>c.id===id)}]
 inspect(id)
}
function dismissCard(){
 const current=chosen()
 const target=dialogMode==='card'?$('#tree .node[data-id="'+current.id+'"]'):null
 const dest=target||(oldFocus&&oldFocus.isConnected&&oldFocus)||$('#find')
 dialogMode=''
 undo=null
 surface.replaceChildren()
 if(dest){dest.focus({preventScroll:true});if(target)target.scrollIntoView({block:'nearest',inline:'nearest'})}
}
sheet.addEventListener('close',dismissCard)
sheet.addEventListener('click',e=>{
 if(e.target!==sheet)return
 const b=sheet.getBoundingClientRect()
 if(e.clientX<b.left||e.clientX>b.right||e.clientY<b.top||e.clientY>b.bottom)sheet.close()
})
surface.addEventListener('click',e=>{
 const button=e.target.closest('button')
 if(!button)return
 if(button.hasAttribute('data-close'))return sheet.close()
 if(button.hasAttribute('data-return')){
  const prev=undo.pop()
  if(prev.type==='card')inspect(prev.code)
  else if(prev.type==='tactics')showNotes(prev.pos,prev.code)
  else search(prev.term,prev.idx)
 }else if(button.dataset.go){
  if(!undo)undo=[]
  undo.push(dialogMode==='tactics'?{type:'tactics',pos:sheet.scrollTop,code:button.dataset.go}:{type:'card',code:active})
  inspect(button.dataset.go)
 }else if(button.dataset.id)found(button.dataset.id)
})
document.addEventListener('keydown',e=>{
 if(e.altKey||e.ctrlKey||e.metaKey||e.isComposing)return
 if(!sheet.open){
  if(e.key==='/'){e.preventDefault();search()}
  if(e.key==='Escape'&&focus&&!small.matches)changeBanner(-1)
  return
 }
 if(dialogMode!=='search'||e.target.id!=='query')return
 if(e.key==='ArrowDown'||e.key==='ArrowUp'){
  e.preventDefault();choose(resultIndex+(e.key==='ArrowDown'?1:-1))
 }
 if(e.key==='Enter'&&displaying.length){e.preventDefault();found(displaying[resultIndex].id)}
})
$('#factions').addEventListener('click',e=>{
 const el=e.target.closest('button')
 if(!el||el.dataset.faction===faction)return
 const f=el.dataset.faction
 switchFocus(f==='Red'?'KBSH':marked[f][0],focus)
 $('#factions button[aria-pressed=true]').focus({preventScroll:true})
})
$('#modebar').addEventListener('click',e=>{
 const b=e.target.closest('button')
 if(!b)return
 const prev=banner
 changeBanner(Number(b.dataset.banner))
 const next=$('#modebar button[aria-pressed=true]')||$('#tree button[data-banner="'+prev+'"]')
 if(next)next.focus({preventScroll:true})
})
$('#tree').addEventListener('click',e=>{
 if(editing)return
 const b=e.target.closest('button')
 if(!b)return
 if(b.dataset.id)inspect(b.dataset.id)
 else if(b.hasAttribute('data-banner')){
  changeBanner(Number(b.dataset.banner))
  $('#modebar button[aria-pressed=true]')?.focus({preventScroll:true})
 }
})
function hoverCard(e){
 if(editing||sheet.open||e.pointerType==='touch')return
 const b=e.target.closest('.node')
 if(b&&b.dataset.id!==active)showCard(b.dataset.id)
}
$('#tree').addEventListener('pointerover',hoverCard)
$('#tree').addEventListener('focusin',hoverCard)
$('#peek').addEventListener('click',e=>{
 if(editing)return
 const b=e.target.closest('button')
 if(b)inspect(b.dataset.inspect||b.dataset.go)
})
$('#insights').addEventListener('click',()=>showNotes())
$('#starterStrip').addEventListener('click',()=>showNotes())
$('#rules').addEventListener('click',rules)
$('#find').addEventListener('click',()=>search())
$('#language').addEventListener('click',()=>{lang=1-lang;render()})
$('#compare').addEventListener('change',e=>{compare=e.target.value;render()})
$('#print').addEventListener('click',()=>window.print())
function paper(){
 $('#paper').innerHTML=Object.entries(factions).map(([f,v])=>'<section data-faction="'+f+'" class="folio"><div class="printhead"><h2>'+v[lang]+'</h2><span>'+L('Etherlords I  ·  Research trees','Демиурги  ·  Деревья исследований')+'</span></div><div class="tree">'+matrix(f,-1,true)+'</div><div class="printfoot"><span>'+L('Read upwards. Any one incoming arrow unlocks a card.','Читайте снизу вверх. Достаточно одной входящей стрелки.')+'</span><span>'+currency('')+L('First copy','Первая копия')+' &nbsp; · &nbsp; '+ico('lock')+L(' Banner progress',' Прогресс знамени')+'</span></div></section>').join('')
 wires($('#paper'))
}
window.addEventListener('beforeprint',paper)
matchMedia('print').addEventListener('change',e=>{if(e.matches)wires($('#paper'))})
window.addEventListener('afterprint',()=>{$('#paper').replaceChildren();render()})
small.addEventListener('change',render)
narrow.addEventListener('change',render)
let frame
const observer=new ResizeObserver(()=>{cancelAnimationFrame(frame);frame=requestAnimationFrame(()=>wires($('#tree')))})
observer.observe($('#tree'))
window.addEventListener('resize',()=>{if(!matchMedia('print').matches)wires($('#tree'))})
document.fonts.ready.then(()=>wires($('#tree')))
