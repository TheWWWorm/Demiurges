// Card IDs are stable. Layout changes never rewrite combat data or the reference tree.
const layoutKey='demiurges.el1.research.player.v1'
const previousLayoutKey='demiurges.el1.research.layout.v1'
const initial=Object.create(null)
for(const c of list){
 initial[c.id]={b:c.b,t:c.t,col:c.col,parents:[...c.parents]}
}
const parents=c=>c.parents.map(id=>cards[id])
function reachable(c,backwards){
 const stack=[c],seen=new Set()
 while(stack.length){
  const n=stack.pop()
  if(seen.has(n))continue
  seen.add(n)
  stack.push(...(backwards?parents(n):children(n)))
 }
 return [...seen]
}
const isChanged=c=>c.b!==initial[c.id].b||c.t!==initial[c.id].t||c.col!==initial[c.id].col||c.parents.length!==initial[c.id].parents.length||c.parents.some(p=>!initial[c.id].parents.includes(p))
const hasEdits=()=>list.some(isChanged)
const allLinks=()=>list.reduce((n,c)=>n+c.parents.length,0)
const layoutState=()=>JSON.stringify(list.map(c=>[c.b,c.t,c.col,c.parents]))
const baseState=layoutState()
const pastEdits=[],futureEdits=[]
let editing=false,editMode='move',pointer=null,source='',draftSaved=true,flashTimer=0
let selectedCard='TIWK'
const byPlace=(a,b)=>a.b-b.b||a.t-b.t||a.col-b.col
const formName='demiurges.research-trees'
function toDocument(){
 const data={format:formName,version:1,game:'EL1',prerequisiteRule:'any',factions:{}}
 for(const [f,v] of Object.entries(factions)){
  const group=subset(f).sort(byPlace)
  const rows=group.map(c=>({id:c.id,name:c.name[0],banner:c.b+1,tier:c.t,column:c.col+1}))
  const links=group.flatMap(c=>c.parents.map(id=>({from:id,to:c.id})))
  data.factions[f]={name:v[0],banners:banners[f].map(a=>a[0]),cards:rows,arrows:links}
 }
 return data
}
function parseDocument(doc){
 function guard(x,msg){if(!x)throw new Error(msg)}
 guard(doc?.format===formName&&doc.version===1&&doc.game==='EL1'&&doc.factions&&doc.prerequisiteRule==='any',L('Use a version 1 research tree file with the “any” rule.','Нужен файл деревьев версии 1 с правилом «any».'))
 const plan=new Map(),positions=new Set()
 const validNumber=(n,limit)=>Number.isInteger(n)&&n>=1&&n<=limit
 for(const f of Object.keys(factions)){
  const group=doc.factions[f]
  guard(Array.isArray(group?.cards)&&Array.isArray(group.arrows)&&group.cards.length===subset(f).length,L('Missing cards or arrows for ','Отсутствуют карты или стрелки фракции ')+factions[f][lang])
  for(const entry of group.cards){
   const {id,banner,tier,column}=entry||{}
   guard(typeof id==='string'&&Object.hasOwn(cards,id)&&cards[id].f===f&&!plan.has(id),L('Unknown, repeated or misplaced card.','Неизвестная, повторяющаяся или чужая карта.'))
   guard(validNumber(tier,5)&&validNumber(banner,3)&&validNumber(column,96),id+L(' has an invalid position.',' имеет недопустимую позицию.'))
   const slot=[f,banner,tier,column].join('/')
   guard(!positions.has(slot),L('Two cards occupy slot ','Две карты занимают позицию ')+slot)
   positions.add(slot)
   plan.set(id,[banner-1,tier,column-1,[]])
  }
  for(const pair of group.arrows){
   const {from,to}=pair||{}
   guard(plan.has(from)&&plan.has(to)&&cards[from].f===f&&cards[to].f===f&&from!==to,L('Arrows must join two different cards in one faction.','Стрелки должны соединять две разные карты одной фракции.'))
   const req=plan.get(to)[3]
   guard(!req.includes(from),L('Duplicate arrow.','Повторяющаяся стрелка.'))
   req.push(from)
  }
 }
 guard(Object.keys(doc.factions).length===4&&plan.size===list.length,L('The file must contain all four factions.','Файл должен содержать все четыре фракции.'))
 // Check the whole draft before applying any of it.
 const processed=new Set(),pending=new Set()
 function visit(id){
  if(processed.has(id))return
  guard(!pending.has(id),L('Circular requirement at ','Циклическая связь у карты ')+cards[id].name[lang])
  pending.add(id)
  plan.get(id)[3].forEach(visit)
  pending.delete(id)
  processed.add(id)
 }
 for(const id of plan.keys())visit(id)
 return JSON.stringify(list.map(c=>plan.get(c.id)))
}
function restoreState(data){
 const rows=JSON.parse(data)
 list.forEach((c,i)=>{
  ;[c.b,c.t,c.col,c.parents]=rows[i]
 })
}
function rememberLayout(){
 try{
  if(hasEdits())localStorage.setItem(layoutKey,JSON.stringify(toDocument()))
  else localStorage.removeItem(layoutKey)
  draftSaved=true
 }catch{draftSaved=false}
}
function loadLayout(){
 try{
  const cache=localStorage.getItem(layoutKey)
  if(cache)restoreState(parseDocument(JSON.parse(cache)))
 }catch{draftSaved=false}
}
function commitState(previous,id,msg){
 if(layoutState()===previous)return
 pastEdits.push({state:previous,id})
 if(pastEdits.length>120)pastEdits.shift()
 futureEdits.length=0
 finishEdit(id,msg)
}
function finishEdit(id,msg){
 source=''
 selectedCard=pinned=active=id
 faction=cards[id].f
 rememberLayout()
 render()
 notifyEdit(msg)
 showInBoard(id)
}
function historyStep(redo){
 const [take,give]=redo?[futureEdits,pastEdits]:[pastEdits,futureEdits]
 if(!take.length)return
 const step=take.pop()
 give.push({state:layoutState(),id:step.id})
 restoreState(step.state)
 finishEdit(step.id,redo?L('Redone','Повторено'):L('Undone','Отменено'))
}
function moveCard(id,b,t,col){
 const c=cards[id]
 if(!c||b<0||b>2||t<1||t>5||col<0||col>=96)return
 const other=subset(c.f,b).find(x=>x.t===t&&x.col===col)
 if(other===c)return
 const previous=layoutState()
 if(other)Object.assign(other,{b:c.b,t:c.t,col:c.col})
 Object.assign(c,{b,t,col})
 commitState(previous,id,other?L('Swapped ','Обменены ')+label(c)+' ↔ '+label(other):label(c)+' → '+branch(c)+' · '+tier(c.t))
}
function toggleEdge(from,to,onlyRemove=false){
 const a=cards[from],b=cards[to]
 if(!a||!b||a===b||a.f!==b.f)return
 const previous=layoutState(),remove=b.parents.includes(from)
 if(!remove&&onlyRemove)return
 if(remove)b.parents=b.parents.filter(id=>id!==from)
 else{
  if(reachable(b,false).includes(a)){
   source=''
   focusEdit(to)
   notifyEdit(L('This arrow would create a loop. The layout is unchanged.','Эта стрелка создаст цикл. Раскладка не изменена.'),true)
   return
  }
  b.parents.push(from)
 }
 commitState(previous,to,remove?L('Removed arrow','Стрелка удалена'):label(a)+' → '+label(b)+(b.parents.length>1?L(' · Any one unlocks it',' · Нужна любая из карт'):''))
}
function firstInBanner(f,b){
 const ref=marked[f][b]
 if(cards[ref]?.b===b)return ref
 return subset(f,b).sort(byPlace)[0]?.id||ref
}

const toolIcons={
 edit:'M4 20h4l12-12a2.8 2.8 0 0 0-4-4L4 16ZM14 6l4 4M3 21h18',
 done:'M4 12l5 5L20 6',
 move:'M12 3v18M3 12h18M8 7l4-4 4 4M8 17l4 4 4-4M7 8l-4 4 4 4M17 8l4 4-4 4',
 arrow:'M6 17 20 3M10 3h10v10M7 18a2.5 2.5 0 1 1-5 0 2.5 2.5 0 1 1 5 0Z',
 undo:'M9 5 3 11l6 6M4 11h10a6 6 0 0 1 6 6v2',
 redo:'M15 5l6 6-6 6M20 11H10a6 6 0 0 0-6 6v2',
 save:'M12 3v12M6 9l6 6 6-6M3 16v5h18v-5',
 load:'M12 16V3M6 9l6-6 6 6M3 16v5h18v-5',
 reset:'M4 10a8.3 8.3 0 1 1 2 8M4 4v6h6',
 clip:'M9 8h11v13H9zM15 8V3H4v13h5',
 plus:'M12 5v14M5 12h14',remove:'M6 6l12 12M6 18 18 6',
 info:'M21 12a9 9 0 1 1-18 0 9 9 0 1 1 18 0ZM12 11v5M12 7v.5',
 eye:'M2 12c6-11 14-11 20 0-6 11-14 11-20 0ZM15 12a3 3 0 1 1-6 0 3 3 0 1 1 6 0Z'
}
const toolIcon=key=>'<svg class="ico tool-icon" viewBox="0 0 24 24" aria-hidden="true"><path d="'+toolIcons[key]+'"/></svg>'
function toolButton(name,icon,word,title,cls='',attrs=''){
 return '<button type="button" class="tool '+cls+'" data-action="'+name+'" title="'+esc(title||word)+'" aria-label="'+esc(title||word)+'" '+attrs+'>'+toolIcon(icon)+(word?'<span>'+word+'</span>':'')+'</button>'
}
function bannerColumns(group,edit){
 const size=Math.max(6,...group.map(c=>c.col+1))
 return edit?Math.min(96,size+1):size
}
function rowContents(group,b,t,count,edit,print){
 const row=group.filter(c=>c.t===t).sort(byPlace)
 if(!edit)return row.map(c=>tile(c,print)).join('')
 const cells=[]
 for(let i=0;i<count;i++){
  const c=row.find(n=>n.col===i)
  const attrs='data-b="'+b+'" data-t="'+t+'" data-col="'+i+'"'
  if(c){
   let html=tile(c,false).replace('aria-haspopup="dialog"',attrs+' aria-pressed="'+(c.id===selectedCard)+'" aria-describedby="card-effect"')
   if(c.parents.length>1)html=html.replace('</span><span class="label">','<span class="merge">'+L('OR','ИЛИ')+'</span></span><span class="label">')
   cells.push(html)
  }else{
   const hint=esc(banners[faction][b][lang])+' · '+tier(t)+' · '+L('Slot ','Место ')+(i+1)
   cells.push('<button type="button" class="slot" '+attrs+' style="grid-column:'+(i+1)+'" aria-label="'+hint+'" title="'+hint+'">'+toolIcon('plus')+'</button>')
  }
 }
 return cells.join('')
}
function renderWorkshop(){
 $('#peek').classList.remove('previewing','temporary')
 const editTitle=editing?L('Preview','Обзор'):L('Edit tree','Править')
 $('#editToggle').innerHTML=toolIcon(editing?'eye':'edit')+'<span>'+editTitle+'</span>'
 $('#editToggle').setAttribute('aria-pressed',String(editing))
 $('#editToggle').setAttribute('aria-label',editTitle)
 $('#editToggle').title=editTitle
 document.body.classList.toggle('editing',editing)
 document.body.classList.toggle('modified',hasEdits())
 const bar=$('#editorBar')
 bar.hidden=!editing
 const mount=$('#tree')
 const visible=Array.from(mount.querySelectorAll('.banner'))
 const cols=visible.map(el=>parseInt(el.style.getPropertyValue('--cols')))
 const wide=cols.some(n=>n>6)
 $('#board').classList.toggle('scrollboard',wide||editing)
 if(wide||editing){
  // Leave room for the drop column in each banner on a 1280px display.
  const px=editing?44:46
  mount.style.gridTemplateColumns='var(--rail) '+cols.map(n=>'minmax('+(px*n)+'px, '+n+'fr)').join(' ')
  mount.style.minWidth='calc(var(--rail) + '+(cols.reduce((a,b)=>a+b*px,0)+3)+'px)'
 }else{
  mount.style.gridTemplateColumns=''
  mount.style.minWidth=''
 }
 if(!editing){bar.innerHTML='';return}
 const editTools=[
  toolButton('move','move',L('Move','Карты'),L('Move cards (M)','Перемещение карт (M)'),'mode','aria-pressed="'+(editMode==='move')+'"'),
  toolButton('arrow','arrow',L('Arrows','Стрелки'),L('Draw arrows (L or Ctrl + drag)','Провести стрелки (L или Ctrl + перетаскивание)'),'mode','aria-pressed="'+(editMode==='arrow')+'"')
 ].join('')
 bar.innerHTML='<div class="bar-top"><div class="mode-pair">'+editTools+'</div><div class="history">'+
 toolButton('undo','undo','',L('Undo (Ctrl + Z)','Отменить (Ctrl + Z)'),'icon-only',pastEdits.length?'':'disabled')+
 toolButton('redo','redo','',L('Redo (Ctrl + Y)','Повторить (Ctrl + Y)'),'icon-only',futureEdits.length?'':'disabled')+
 toolButton('reset','reset','',L('Reset all four trees','Сбросить все деревья'),'icon-only',hasEdits()?'':'disabled')+
 '</div><div class="tipline"><span id="editHint"></span><span id="flash" role="status" aria-live="polite"></span></div><div class="io">'+
 toolButton('help','info','',L('Editing help','Как редактировать'),'icon-only')+
 toolButton('import','load',L('Import','Загрузить'),L('Import JSON','Загрузить JSON'))+
 toolButton('export','save',L('Export JSON','Экспорт JSON'),L('Download or copy JSON','Скачать или скопировать JSON'),'important')+
 '</div></div><div class="nav-groups">'+banners[faction].map((e,i)=>'<button data-scroll="'+i+'">'+esc(e[lang])+'</button>').join('')+'</div>'
 updateTools()
}
function updateTools(){
 if(!editing)return
 $('#tree').dataset.tool=editMode
 for(const btn of $$('#editorBar button.mode'))btn.setAttribute('aria-pressed',String(btn.dataset.action===editMode))
 for(const el of $$('#tree .node')){
  el.classList.toggle('armed',el.dataset.id===source)
  el.setAttribute('aria-pressed',String(el.dataset.id===selectedCard))
 }
 const hint=$('#editHint')
 if(!hint)return
 $('#flash').classList.remove('show')
 const ctrl='<kbd>Ctrl</kbd>'
 hint.innerHTML=source?label(cards[source])+' → <b>'+L('Choose a target','Выберите цель')+'</b> · Esc':editMode==='move'?
 L('Drag to <b>+</b> to move, onto a card to swap. ','На <b>+</b> переместить, на карту обменять. ')+ctrl+L(' + drag draws an arrow.',' + перетаскивание рисует стрелку.'):
 L('Drag between cards or pick two. Draw again to remove. <b>Any one</b> incoming arrow unlocks.','Соедините две карты. Повтор удаляет связь. Достаточно <b>одной</b> входящей стрелки.')
}
function showInBoard(id){
 if(!editing)return
 const board=$('#board'),el=$('#tree [data-id="'+id+'"]')
 if(!el)return
 const r=el.getBoundingClientRect(),b=board.getBoundingClientRect(),axis=$('#tree .axis').getBoundingClientRect()
 if(r.left<Math.max(b.left,axis.right)+1)board.scrollLeft-=Math.max(b.left,axis.right)-r.left+10
 if(r.right>b.right-2)board.scrollLeft+=r.right-b.right+12
}
function focusEdit(id){
 if(!id||!cards[id]||cards[id].f!==faction)return
 selectedCard=pinned=active=id
 refreshPath(cards[id])
 updateTools()
}
function notifyEdit(msg,warn=false){
 const flash=$('#flash')
 if(!flash)return
 clearTimeout(flashTimer)
 flash.className=warn?'problem':''
 flash.innerHTML=msg
 flash.classList.add('show')
 flashTimer=setTimeout(()=>{flash.classList.remove('show');flash.replaceChildren()},warn?4400:2100)
}
function drawEditorCard(c){
 $('#peek').classList.toggle('temporary',c.id!==selectedCard)
 $('#peek').classList.toggle('long-effect',c.desc[lang].length>165)
 const ps=parents(c),next=children(c)
 const linkSet=(group,inbound)=>{
  const heading=inbound?(group.length>1?L('Requires any one','Нужна любая карта'):L('Requires','Требует')):L('Unlocks','Открывает')
  const rows=group.map(n=>{
   const a=inbound?n:c,b=inbound?c:n
   const txt=L('Remove ','Удалить ')+label(a)+' → '+label(b)
   return '<span class="edge-item"><button data-jump="'+n.id+'">'+img(n)+label(n)+'</button><button data-unlink="'+a.id+' '+b.id+'" title="'+txt+'" aria-label="'+txt+'">'+toolIcon('remove')+'</button></span>'
  }).join(inbound&&group.length>1?'<span class="either">'+L('or','или')+'</span>':'')
  return '<section class="edge-list"><div class="sectionlabel">'+heading+'</div><div class="edge-chips">'+(rows||'<span class="empty-note">'+L('None','Нет')+'</span>')+'</div></section>'
 }
 const flag=ps.some(x=>x.t>c.t)?'<span class="warning">'+L('Arrow from a higher tier','Стрелка с более высокого уровня')+'</span>':''
 const n=list.filter(isChanged).length
 const state=draftSaved?(n?L('Draft saved locally','Сохранено в браузере'):L('Game layout','Как в игре')):L('Export to save changes','Сохраните через экспорт')
 const effect='<section class="edit-effect"><div class="sectionlabel">'+L('Card effect','Действие карты')+'</div><p id="card-effect">'+esc(c.desc[lang])+'</p></section>'
 $('#peek').innerHTML='<div class="editing-panel"><button class="edit-card" data-open="'+c.id+'">'+iconbox(c)+identity(c)+toolIcon('info')+'</button>'+effect+linkSet(ps,true)+linkSet(next,false)+
 '<div class="draft-info">'+flag+'<span>'+state+'</span><small>'+n+L(' edited cards · ',' изменений · ')+allLinks()+L(' arrows',' стрелок')+'</small></div></div>'
}
function helpSheet(){
 const text=lang?[
 ['Перемещение','Перетащите карту на свободное место или выберите её, затем нажмите +. Если перетащить на другую карту, они поменяются местами. Справа всегда есть место ещё для одной карты. Связи сохраняются.'],
 ['Стрелки','Удерживайте Ctrl или ⌘ и тяните от нужной карты к открываемой. В режиме «Стрелки» можно и просто нажать две карты. Повторите связь для удаления или нажмите × рядом с названием под деревом.'],
 ['Развилки','Одна карта может открывать несколько других. Для карт с несколькими входящими стрелками достаточно любой одной. Связи допустимы внутри уровня и между знамёнами одной фракции. Циклы запрещены.'],
 ['Клавиши и сохранение','M — карты, L — стрелки, Esc — отменить выбор. Ctrl+Z и Ctrl+Y отменяют и повторяют правки. Двойной щелчок открывает описание. Экспорт сохраняет все четыре дерева в одном файле, который можно загрузить обратно. Игра остаётся без изменений.']
 ]:[
 ['Move cards','Drag a card to an empty slot, or select the card and click +. Drop onto another card to swap them. The right edge has room for another card. Arrows stay attached.'],
 ['Connect cards','Hold Ctrl or ⌘ and drag from the prerequisite to the card it unlocks. In Arrows mode you can also click the two cards in order. Repeat the connection to remove it or use × below the tree.'],
 ['Branches and alternatives','One card can unlock multiple cards. Any one incoming arrow satisfies the card requirement. Links can cross banners of the same faction or stay within a tier. Loops are blocked.'],
 ['Keys and saving','M selects Move, L selects Arrows, and Esc cancels a selection. Use Ctrl+Z and Ctrl+Y for undo and redo. Double-click a card for its details. Export keeps all four factions in a single JSON file for sharing and reimport. Edits stay separate from the game.']
 ]
 openSheet('guide','<div class="io-page"><div class="kicker">'+L('Layout editor','Редактор')+'</div><h2>'+L('Editing the tree','Редактирование')+'</h2>'+text.map(q=>'<h3>'+q[0]+'</h3><p>'+q[1]+'</p>').join('')+'</div>',L('Editing help','Как редактировать'))
}

// Moving a card keeps its links. Report even a single backwards alternative
// at export time, without blocking experiments or changing the draft.
function reviewArrows(){
 const issues=[]
 for(const to of list){
  for(const from of parents(to)){
   const reasons=[]
   if(from.t>to.t)reasons.push(L('higher to lower tier','с более высокого уровня на низкий'))
   if(from.b!==to.b)reasons.push(L('different banners','разные знамёна'))
   if(reasons.length)issues.push('<li>'+esc(label(from))+' '+roman[from.t]+' → '+esc(label(to))+' '+roman[to.t]+' · '+reasons.join(', ')+'</li>')
  }
 }
 return issues.length?'<details class="review-arrows" open><summary>'+L('Arrows to check','Проверьте стрелки')+' ('+issues.length+')</summary><ul>'+issues.join('')+'</ul></details>':''
}

function ioSheet(mode){
 const exporting=mode==='export'
 const count=list.filter(isChanged).length
 const title=exporting?L('Export all four trees','Экспорт всех деревьев'):L('Import a layout','Загрузить схему')
 const intro=exporting?L('Download one file to share your edits, or copy the JSON. Each arrow points from a prerequisite to the card it unlocks. Any one incoming arrow is enough.','Все изменения в одном файле. Можно также скопировать JSON. Стрелка идёт от требуемой карты к открываемой. Достаточно одной входящей стрелки.'):L('Open a JSON file from this editor or paste it below. Import replaces all four trees. You can undo it.','Откройте JSON из этого редактора или вставьте его ниже. Загрузка заменит все четыре дерева, её можно отменить.')
 const summary='<div class="file-summary">'+Object.entries(factions).map(([f,v])=>'<div data-faction="'+f+'">'+ico(f,'crest')+'<span>'+v[lang]+'</span><b>'+subset(f).length+'</b></div>').join('')+'</div>'
 const stats=L('263 cards','263 карты')+' · '+allLinks()+L(' arrows · ',' стрелок · ')+count+L(' edited cards',' изменений')
 let previous=''
 if(!exporting){
  try{previous=localStorage.getItem(previousLayoutKey)||''}catch{}
 }
 const buttons=exporting?
  toolButton('download','save',L('Download JSON','Скачать JSON'),'','important')+toolButton('copy','clip',L('Copy JSON','Копировать JSON')):
  toolButton('choose','load',L('Choose file','Выбрать файл'))+
  (previous?toolButton('previous','undo',L('Previous draft','Прошлый черновик')):'')+
  toolButton('apply','done',L('Import JSON','Загрузить JSON'),'','important')
 openSheet('io','<div class="io-page"><div class="kicker">'+L('Research trees','Исследования')+'</div><h2>'+title+'</h2><p>'+intro+'</p>'+(exporting?summary+'<p class="file-count">'+stats+'</p>':'')+'<div class="io-buttons">'+buttons+'</div><div class="io-status" id="ioStatus" role="status"></div><textarea id="jsonText" autocomplete="off" spellcheck="false" aria-label="JSON" '+(exporting?'readonly':'placeholder="'+L('Paste JSON here…','Вставьте JSON…')+'"')+'></textarea><p class="file-note">'+L('Layout only. The game files and combat rules stay unchanged.','Только схема. Файлы игры и правила боя не меняются.')+'</p></div>',title)
 if(exporting){
  $('#jsonText').value=JSON.stringify(toDocument(),null,2)
  surface.querySelector('.file-count').insertAdjacentHTML('afterend',reviewArrows())
 }
 if(previous)surface.querySelector('[data-action="previous"]').onclick=()=>{
  $('#jsonText').value=previous
  ioMessage(L('Previous draft ready. Choose Import JSON to open it.','Черновик готов. Нажмите «Загрузить JSON», чтобы открыть его.'))
 }
}
function ioMessage(text,bad=false){
 const el=$('#ioStatus')
 if(!el)return
 el.textContent=text
 el.classList.toggle('bad',bad)
}
function downloadDraft(){
 const blob=new Blob([$('#jsonText').value+'\n'],{type:'application/json;charset=utf-8'})
 const link=document.createElement('a'),url=URL.createObjectURL(blob)
 link.href=url
 link.download='demiurges-research-trees.json'
 document.body.append(link)
 link.click()
 link.remove()
 setTimeout(()=>URL.revokeObjectURL(url),20000)
 ioMessage(L('Download requested.','Файл передан браузеру.'))
}
async function copyDraft(){
 const field=$('#jsonText')
 try{
  await navigator.clipboard.writeText(field.value)
 }catch{
  field.focus()
  field.select()
  let ok=false
  try{ok=document.execCommand('copy')}catch{}
  if(!ok)return ioMessage(L('JSON selected. Press Ctrl+C to copy.','JSON выделен. Нажмите Ctrl+C для копирования.'))
 }
 ioMessage(L('JSON copied.','JSON скопирован.'))
}
$('#importFile').addEventListener('change',async e=>{
 const file=e.target.files[0],field=$('#jsonText')
 e.target.value=''
 if(!file||!field)return
 try{
  if(file.size>3000000)throw new Error(L('This file is too large for a layout.','Этот файл слишком большой.'))
  const s=await file.text()
  if(!field.isConnected)return
  field.value=s
  parseDocument(JSON.parse(s))
  ioMessage(file.name+L(' is ready. Select Import JSON to apply it.',' готов. Нажмите «Загрузить JSON».'))
 }catch(err){ioMessage(err instanceof SyntaxError?L('Invalid JSON file.','Некорректный файл JSON.'):err.message,true)}
})
function applyDraft(){
 const field=$('#jsonText')
 let data
 try{
  if(field.value.length>3000000)throw new Error(L('Layout too large.','Слишком большая схема.'))
  data=parseDocument(JSON.parse(field.value.trim()))
 }catch(err){return ioMessage(err instanceof SyntaxError?L('Invalid JSON. Open an exported file or paste its full contents.','Неверный JSON. Откройте файл или вставьте его целиком.'):err.message,true)}
 const before=layoutState()
 if(before===data)return ioMessage(L('This layout is already open.','Эта схема уже открыта.'))
 restoreState(data)
 sheet.close()
 commitState(before,selectedCard,L('Imported all four trees','Все деревья загружены'))
}
function confirmReset(){
 openSheet('reset','<div class="io-page"><h2>'+L('Reset all four trees?','Сбросить все деревья?')+'</h2><p>'+L('This restores the game’s tiers and arrows. You can undo the reset.','Все карты и стрелки вернутся на свои места по схеме игры. Сброс можно отменить.')+'</p><div class="io-buttons">'+toolButton('close','remove',L('Cancel','Отмена'))+toolButton('clear','reset',L('Reset layout','Сбросить схему'),'','important')+'</div></div>',L('Reset layout','Сбросить схему'))
}
surface.addEventListener('click',e=>{
 const action=e.target.closest('[data-action]')?.dataset.action
 if(action==='download')downloadDraft()
 if(action==='copy')copyDraft()
 if(action==='choose')$('#importFile').click()
 if(action==='apply')applyDraft()
 if(action==='close')sheet.close()
 if(action==='clear'){
  const previous=layoutState()
  restoreState(baseState)
  sheet.close()
  commitState(previous,selectedCard,L('Original trees restored','Исходные деревья восстановлены'))
 }
})

let ignoreUntil=0,autoScroll=0,hotCell=null
const boardEl=$('#tree'),boardWrap=$('#board'),dragLayer=$('#dragLayer')
// Only the information panel follows the pointer. The selected card and
// the start of an unfinished arrow must survive a trip across the board.
function previewEditorCard(id){
 if(!editing||sheet.open)return
 $('#peek').classList.toggle('previewing',!!id)
 const c=cards[id]||cards[selectedCard]
 if(c.f!==faction||$('#peek .edit-card')?.dataset.open===c.id)return
 drawEditorCard(c)
}
function previewTarget(e){
 if(!editing||pointer?.dragging)return
 // Touch taps also fire focusin. A floating preview would cover the
 // next tap on a short screen. Keep the tapped card in the normal panel.
 if(e.pointerType==='touch')return previewEditorCard()
 if(e.type==='focusin'&&!e.target.matches(':focus-visible'))return
 previewEditorCard(e.target.closest('.node')?.dataset.id)
}
boardEl.addEventListener('pointerover',previewTarget)
boardEl.addEventListener('focusin',previewTarget)
boardEl.addEventListener('pointerleave',()=>{if(!pointer?.dragging)previewEditorCard()})
boardEl.addEventListener('focusout',e=>{if(!boardEl.contains(e.relatedTarget))previewEditorCard()})
window.addEventListener('resize',()=>{if(editing&&!pointer)requestAnimationFrame(()=>showInBoard(selectedCard))})
function toggleEdit(){
 cancelDrag()
 const wanted=!editing
 if(wanted){
  selectedCard=active=pinned=cards[pinned]?.f===faction?pinned:active
  editMode='move'
 }else active=pinned=selectedCard
 editing=wanted
 source=''
 focus=false
 render()
 showInBoard(selectedCard)
}
$('#editToggle').addEventListener('click',toggleEdit)
function setTool(next){
 if(!editing)return
 cancelDrag()
 source=''
 editMode=next
 updateTools()
}
$('#editorBar').addEventListener('click',e=>{
 const button=e.target.closest('button')
 if(!button||!editing)return
 if(button.hasAttribute('data-scroll')){
  const group=boardEl.querySelector('[data-group="'+button.dataset.scroll+'"]')
  const rail=boardEl.querySelector('.axis').offsetWidth
  if(group)boardWrap.scrollTo({left:group.offsetLeft-rail,behavior:'smooth'})
  return
 }
 const a=button.dataset.action
 if(a==='move'||a==='arrow')setTool(a)
 if(a==='undo'||a==='redo')historyStep(a==='redo')
 if(a==='reset')confirmReset()
 if(a==='export'||a==='import')ioSheet(a)
 if(a==='help')helpSheet()
})
$('#peek').addEventListener('click',e=>{
 if(!editing)return
 const b=e.target.closest('button')
 if(!b)return
 if(b.dataset.open)inspect(b.dataset.open)
 if(b.dataset.jump){
  source=''
  focusEdit(b.dataset.jump)
  showInBoard(b.dataset.jump)
 }
 if(b.dataset.unlink){
  const [from,to]=b.dataset.unlink.split(' ')
  toggleEdge(from,to,true)
 }
})
function selectEndpoint(id){
 if(!source){
  source=id
  focusEdit(id)
 }else if(source===id){
  source=''
  updateTools()
 }else{
  const prev=source
  source=''
  toggleEdge(prev,id)
 }
}
function slotAt(x,y){
 const el=document.elementFromPoint(x,y)
 return el?.closest('#tree .node, #tree .slot')
}
function dropInto(id,slot){moveCard(id,+slot.dataset.b,+slot.dataset.t,+slot.dataset.col)}
boardEl.addEventListener('click',e=>{
 if(!editing||e.detail>0&&performance.now()<ignoreUntil)return
 const hit=e.target.closest('.wire-hit')
 if(hit&&editMode==='arrow')return toggleEdge(hit.dataset.from,hit.dataset.to,true)
 const cell=e.target.closest('[data-col]')
 if(!cell)return
 const id=cell.dataset.id
 if(id){
  if(e.ctrlKey||e.metaKey||editMode==='arrow'||source)selectEndpoint(id)
  else focusEdit(id)
 }else if(editMode==='move'&&!source&&selectedCard)dropInto(selectedCard,cell)
})
boardEl.addEventListener('dblclick',e=>{
 if(editing&&!pointer&&editMode==='move'&&!e.ctrlKey&&!e.metaKey){
  const id=e.target.closest('.node')?.dataset.id
  if(id)inspect(id)
 }
})
boardEl.addEventListener('dragstart',e=>{if(editing)e.preventDefault()})
boardEl.addEventListener('pointerdown',e=>{
 if(!editing||pointer||e.button!==0||!e.isPrimary||sheet.open)return
 const card=e.target.closest('.node')
 if(!card)return
 const id=card.dataset.id
 const rect=card.querySelector('.iconbox').getBoundingClientRect()
 pointer={id,num:e.pointerId,x:e.clientX,y:e.clientY,lastX:e.clientX,lastY:e.clientY,
  linking:editMode==='arrow'||e.ctrlKey||e.metaKey,dragging:false,card,size:rect.width,startX:rect.left+rect.width/2,startY:rect.top+rect.height/2}
 // Capture only after a drag threshold so an ordinary tap still lands on the button.
})
function dragStart(){
 if(!pointer)return
 const p=pointer
 p.dragging=true
 source=''
 focusEdit(p.id)
 p.card.classList.add('origin')
 document.body.classList.add('dragging')
 try{boardEl.setPointerCapture(p.num)}catch{}
 dragLayer.innerHTML='<div class="token">'+img(cards[p.id])+'<span>'+label(cards[p.id])+'</span></div><svg><path class="halo"/><path class="lead"/></svg>'
 dragLayer.style.setProperty('--token',p.size+'px')
}
function updateDrag(){
 const p=pointer
 if(!p||!p.dragging)return
 const {lastX:x,lastY:y}=p
 const cell=slotAt(x,y)
 if(cell!==hotCell){
  hotCell?.classList.remove('will-drop','will-link')
  hotCell=cell
  previewEditorCard(cell?.dataset.id)
 }
 const ok=cell&&cell!==p.card&&(!p.linking||cell.dataset.id)
 if(ok){
  cell.classList.toggle('will-drop',!p.linking)
  cell.classList.toggle('will-link',p.linking)
 }
 dragLayer.classList.toggle('linking',p.linking)
 if(p.linking){
  const rect=p.card.querySelector('.iconbox').getBoundingClientRect()
  const originX=rect.left+rect.width/2,originY=rect.top+rect.height/2
  const rad=Math.atan2(y-originY,x-originX)
  const dx=Math.cos(rad),dy=Math.sin(rad)
  const d='M'+originX+' '+originY+' L'+x+' '+y+' m'+(-12*dx+6*dy)+' '+(-12*dy-6*dx)+' L'+x+' '+y+' l'+(-12*dx-6*dy)+' '+(-12*dy+6*dx)
  for(const path of dragLayer.querySelectorAll('path'))path.setAttribute('d',d)
 }else{
  const box=dragLayer.querySelector('.token')
  box.style.transform='translate3d('+x+'px,'+y+'px,0) translate(-50%,-40%)'
 }
}
function panBoard(){
 autoScroll=0
 const p=pointer
 if(!p||!p.dragging)return
 const box=boardWrap.getBoundingClientRect(),rail=boardEl.querySelector('.axis').getBoundingClientRect()
 const beforeX=boardWrap.scrollLeft,beforeY=window.scrollY
 const delta=(pos,lo,hi)=>pos<lo?-Math.min(16,(lo-pos)*.48):pos>hi?Math.min(16,(pos-hi)*.48):0
 boardWrap.scrollLeft+=delta(p.lastX,Math.max(rail.right,box.left)+17,box.right-22)
 window.scrollBy(0,delta(p.lastY,32,innerHeight-32))
 if(beforeX!==boardWrap.scrollLeft||beforeY!==window.scrollY){
  updateDrag()
  autoScroll=requestAnimationFrame(panBoard)
 }
}
window.addEventListener('pointermove',e=>{
 const p=pointer
 if(!p||e.pointerId!==p.num)return
 if(!p.dragging&&Math.hypot(e.clientX-p.x,e.clientY-p.y)<5)return
 if(e.cancelable)e.preventDefault()
 if(!p.dragging)dragStart()
 p.lastX=e.clientX
 p.lastY=e.clientY
 if(e.ctrlKey||e.metaKey)p.linking=true
 updateDrag()
 if(!autoScroll)autoScroll=requestAnimationFrame(panBoard)
},{passive:false})
function cancelDrag(){
 const p=pointer
 pointer=null
 cancelAnimationFrame(autoScroll)
 autoScroll=0
 if(p){
  if(p.dragging)ignoreUntil=performance.now()+240
  if(boardEl.hasPointerCapture(p.num))boardEl.releasePointerCapture(p.num)
  p.card.classList.remove('origin')
 }
 hotCell?.classList.remove('will-drop','will-link')
 hotCell=null
 if(p?.dragging)previewEditorCard()
 document.body.classList.remove('dragging')
 dragLayer.replaceChildren()
 dragLayer.className=''
}
window.addEventListener('pointerup',e=>{
 const p=pointer
 if(!p||e.pointerId!==p.num)return
 const dest=slotAt(e.clientX,e.clientY)
 cancelDrag()
 if(!p.dragging||!dest||dest===p.card)return
 if(p.linking||e.ctrlKey||e.metaKey){
  if(dest.dataset.id)toggleEdge(p.id,dest.dataset.id)
 }else dropInto(p.id,dest)
})
window.addEventListener('pointercancel',cancelDrag)
window.addEventListener('blur',cancelDrag)
document.addEventListener('keydown',e=>{
 if(!editing||sheet.open||e.altKey||e.isComposing)return
 const key=e.key.toLowerCase(),ctrl=e.ctrlKey||e.metaKey
 if(key==='control'||key==='meta')boardEl.classList.add('ctrl')
 if(e.key==='Escape'){
  if(pointer)cancelDrag()
  source=''
  updateTools()
  return
 }
 if(pointer)return
 if(ctrl&&(key==='z'||key==='y')){
  e.preventDefault()
  historyStep(key==='y'||e.shiftKey)
 }else if(ctrl&&key==='s'){e.preventDefault();downloadCurrent()}
 else if(!ctrl&&(key==='m'||key==='l')){
  e.preventDefault()
  setTool(key==='m'?'move':'arrow')
 }
})
window.addEventListener('keyup',e=>{if(e.key==='Control'||e.key==='Meta')boardEl.classList.remove('ctrl')})
window.addEventListener('blur',()=>boardEl.classList.remove('ctrl'))
function downloadCurrent(){ioSheet('export');downloadDraft()}
loadLayout()
render()
