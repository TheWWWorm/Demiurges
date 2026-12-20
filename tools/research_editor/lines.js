// Route long links along the gutters, outside the names and the card faces.
function wires(host){
 if(!host)return
 const trees=host.classList.contains('tree')?[host]:[...host.querySelectorAll('.tree')]
 for(const tree of trees){
  const svg=tree.querySelector('.wires')
  if(!svg||!svg.clientWidth)continue
  const boxes=[...tree.querySelectorAll('.banner')]
  const isEditor=editing&&tree.id==='tree'
  for(const box of boxes){
   const tile=box.querySelector('.node')
   if(tile){
    const room=tile.getBoundingClientRect().width
    box.style.setProperty('--room',Math.floor(Math.max(19,room-(room>54?14:10)))+'px')
   }
   fitNames(box)
  }
  const rect=svg.getBoundingClientRect(),map=new Map(),paths=[],lanes=new Map()
  for(const el of tree.querySelectorAll('.node')){
   const p=el.querySelector('.iconbox').getBoundingClientRect()
   const row=el.parentElement.getBoundingClientRect()
   const text=el.querySelector('.label').getBoundingClientRect()
   const box=el.getBoundingClientRect()
   const coord={
    el,c:cards[el.dataset.id],x:p.left-rect.left+p.width/2,y:p.top-rect.top+p.height/2,
    top:p.top-rect.top-3,low:(text.height?text.bottom:p.bottom+2)-rect.top+2,
    l:p.left-rect.left-2,r:p.right-rect.left+2,
    row:row.top-rect.top,foot:row.bottom-rect.top,
    before:box.left-rect.left,after:box.right-rect.left
   }
   map.set(el.dataset.id,coord)
  }
  function track(i){
   const k=Math.round(i)
   const n=lanes.get(k)||0
   lanes.set(k,n+1)
   return k+[0,3,-3,1.5,-1.5][n%5]
  }
  for(const [id,b] of map){
   for(const code of b.c.parents){
    const a=map.get(code)
    if(!a)continue
    const right=b.x>a.x,up=b.c.t>a.c.t,flat=b.c.t===a.c.t
    const direct=a.c.b===b.c.b&&![...map.values()].some(d=>{
     if(d.c.b!==a.c.b||d===a||d===b)return false
     return flat?d.c.t===a.c.t&&(d.x-a.x)*(d.x-b.x)<0:d.c.col===a.c.col&&(d.c.t-a.c.t)*(d.c.t-b.c.t)<0
    })
    let pts=[],cap=4
    if(flat&&direct){
     const x1=right?a.r:a.l,x2=right?b.l:b.r,span=Math.abs(x1-x2)
     pts=[[x1,a.y],[x2,b.y]]
     cap=Math.min(4,Math.max(2.4,span*.42))
    }else if(!flat&&direct&&Math.abs(a.x-b.x)<1.5){
     pts=up?[[a.x,a.top],[b.x,b.low]]:[[a.x,a.low],[b.x,b.top]]
     cap=Math.max(2,Math.min(4,Math.abs(pts[1][1]-pts[0][1])*.28))
    }else if(flat){
     const rail=track(a.row+2)
     pts=[[a.x,a.top],[a.x,rail],[b.x,rail],[b.x,b.top]]
     cap=Math.max(2,Math.min(4,Math.abs(b.top-rail)*.5))
    }else{
     const y1=track(up?a.row:a.foot)
     const endY=up?b.low:b.top
     const xOff=right?1:-1
     if(Math.abs(a.c.t-b.c.t)===1){
      const cross=up?Math.max(y1,b.low+4):Math.min(y1,b.top-4)
      pts=[[a.x,up?a.top:a.low],[a.x,cross],[b.x,cross],[b.x,endY]]
     }else{
      const bridge=(right?a.after:a.before)+xOff*1.5
      const y2=track(up?b.foot:b.row)
      pts=[[a.x,up?a.top:a.low],[a.x,y1],[bridge,y1],[bridge,y2],[b.x,y2],[b.x,endY]]
     }
     cap=Math.max(2,Math.min(4,Math.abs(pts.at(-2)[1]-endY)*.45))
    }
    const [ex,ey]=pts.at(-1),[px,py]=pts.at(-2)
    const dir=Math.atan2(ey-py,ex-px),dx=cap*Math.cos(dir),dy=cap*Math.sin(dir)
    const round=n=>Math.round(n*10)/10
    const fmt=p=>p.map(round).join(',')
    const main=pts.map(fmt).join(' ')
    const tip=[[ex-dx-dy*.83,ey-dy+dx*.83],[ex,ey],[ex-dx+dy*.83,ey-dy-dx*.83]].map(fmt).join(' ')
    const lit=a.el.classList.contains('onpath')&&b.el.classList.contains('onpath')
    const data='data-from="'+code+'" data-to="'+id+'"'
    const cls=[lit?'lit':'',flat?'horizontal':'',!flat&&!up?'reverse':'',b.c.parents.length>1?'multi':''].join(' ')
    const hit=isEditor?'<polyline points="'+main+'" class="wire-hit" '+data+'><title>'+label(a.c)+' → '+label(b.c)+'</title></polyline>':''
    paths.push('<g>'+hit+'<path '+data+' class="'+cls+'" d="M'+main+' M'+tip+'"/></g>')
   }
  }
  svg.innerHTML=paths.join('')
 }
}
function drawBranches(c){
 const ps=parents(c),next=children(c)
 const chips=(arr,join='')=>'<div class="chips">'+arr.map(k=>chip(k,c)).join(join)+'</div>'
 const or='<span class="either">'+L('or','или')+'</span>'
 let body=''
 if(ps.length>1)body+=group(L('Requires any one','Нужна любая карта'),chips(ps,or))
 else if(ps.length===1){
  const chain=branchPath(c)
  body+=group(L('Research path','Путь исследования'),chips(chain,ico('next')))
 }else body+=group(L('Research path','Путь исследования'),'<p>'+L('No prerequisite card.','Предыдущая карта не требуется.')+'</p>')
 if(next.length)body+=group(L('Unlocks','Открывает'),chips(next))
 return body
}
