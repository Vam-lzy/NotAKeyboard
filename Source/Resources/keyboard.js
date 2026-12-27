'use strict'
const root=document.querySelector('#root'), send=(type,data={})=>window.webkit.messageHandlers.native.postMessage({type,...data})
let cfg={mode:1,fn:true,avoid:true},offset=0,layer='',mods={},lastMod=0,lastKey='',english=false,returnNine=0,choices=[],contacts=new Map()
const lines=[
 ['，','。','？','！','、','；','：','“”','（）','《》','【】','…','—','～','·','￥','‘’','〈〉'],
 [...'.,?!:;\'"@#$%()[]{}<>_-+='],
 [...'±×÷≠≈≤≥∞√℃°‰←↑→↓★☆●○✓✗♡♥']
]
const railPuncts=['，','。','？','！','、','：','；','“”','（）','…','～','—','《》','【】','·']
const pairedSyms=new Set(['（）','“”','‘’','《》','【】','()','[]','{}','<>','""'])
const kaomojiCats=[
 {id:'全部',items:[]},
 {id:'开心',items:['(｡･ω･｡)','(≧▽≦)','(oﾟvﾟ)ノ','ヾ(≧▽≦*)o','(*^▽^*)','(๑•̀ㅂ•́)و✧','ヽ(✿ﾟ▽ﾟ)ノ','(●\'◡\'●)','٩(◕‿◕｡)۶','(✧ω✧)','(￣▽￣)~*','♪(´▽｀)']},
 {id:'卖萌',items:['(｡•ᴗ•｡)','(つ✧ω✧)つ','(づ｡◕‿‿◕｡)づ','(⁄ ⁄•⁄ω⁄•⁄ ⁄)','(´,,•ω•,,)♡','(๑˃̵ᴗ˂̵)و','(=^･ω･^=)','(・ω・)','(｡♥‿♥｡)','(*/ω＼*)']},
 {id:'无奈',items:['╮(╯▽╰)╭','¯\\_(ツ)_/¯','(ー_ー)!!','(-_-;)','(；一_一)','(╯°□°）╯︵ ┻━┻','┬─┬ノ( º _ ºノ)','(´-﹏-`；)','(눈_눈)','orz']},
 {id:'疑惑',items:['(⊙_⊙)?','(°ロ°)!','(・_・;)?','Σ(°△°|||)','(ﾟДﾟ≡ﾟдﾟ)!?','(´･_･`)?','(o_O)','∑(ﾟДﾟ)']},
 {id:'委屈',items:['(╥﹏╥)','(T_T)','(っ °Д °;)っ','(´；ω；`)','(>_<)','(｡•́︿•̀｡)','QAQ','qwq']}
]
kaomojiCats[0].items=kaomojiCats.slice(1).flatMap(c=>c.items)
const emojiList=[...'😂🤣😊😍🥰😘😎🤔🤨😐🙄😏😣😮🤐😴😪😌😛😜🤪😭😤😡🤯😳🥺🥹😱😨😰😓🤗🤭🤫😶🫠🫡👍👎👌✌️🤞🙏👏💪🤝👋❤️🧡💛💚💙💜🖤🤍💔🔥✨⭐🎉💯✅❌⚠️💡📌🎵']
const padLetters=['分词','ABC','DEF','GHI','JKL','MNO','PQRS','TUV','WXYZ']
const t9Long={
 t1:['1','@','.','/','_','-','：'],
 t2:['2','a','b','c','A','B','C'],
 t3:['3','d','e','f','D','E','F'],
 t4:['4','g','h','i','G','H','I'],
 t5:['5','j','k','l','J','K','L'],
 t6:['6','m','n','o','M','N','O'],
 t7:['7','p','q','r','s','P','Q','R','S'],
 t8:['8','t','u','v','T','U','V'],
 t9:['9','w','x','y','z','W','X','Y','Z']
}
const modKeys=['command','control','option','⇧','fn','⇪']
let rime={active:false,prefix:'',pending:'',raw:'',syllables:[],candidates:[],hasMore:false}
let expanded=false,historyPages=[],pageEnd=0,sylStart=0,openMenu='',editSelecting=false,kaoCat='全部'
let recentSyms=[]
function setRecent(list){if(Array.isArray(list))recentSyms=list.slice(0,36)}
function rememberSym(s){
 if(!s)return
 recentSyms=[s,...recentSyms.filter(x=>x!==s)].slice(0,36)
 send('recentSyms',{list:recentSyms})
}
const ICONS={
 smile:'<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round"><circle cx="12" cy="12" r="9"/><path d="M8.5 14.5a4 4 0 007 0"/><circle cx="9" cy="10" r=".9" fill="currentColor"/><circle cx="15" cy="10" r=".9" fill="currentColor"/></svg>',
 edit:'<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round"><path d="M12 20h9M16.5 3.5a2.1 2.1 0 013 3L7 19l-4 1 1-4z"/></svg>',
 copy:'<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round"><rect x="9" y="9" width="11" height="11" rx="2"/><path d="M5 15H4a2 2 0 01-2-2V4a2 2 0 012-2h9a2 2 0 012 2v1"/></svg>',
 paste:'<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round"><path d="M9 5H7a2 2 0 00-2 2v12a2 2 0 002 2h10a2 2 0 002-2V7a2 2 0 00-2-2h-2"/><rect x="9" y="3" width="6" height="4" rx="1"/></svg>',
 cut:'<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round"><circle cx="6" cy="6" r="3"/><circle cx="6" cy="18" r="3"/><path d="M20 4L8.12 15.88M14.47 14.48L20 20M8.12 8.12L12 12"/></svg>',
 undo:'<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round"><path d="M9 14L4 9l5-5"/><path d="M4 9h10.5a5.5 5.5 0 010 11H11"/></svg>',
 redo:'<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round"><path d="M15 14l5-5-5-5"/><path d="M20 9H9.5a5.5 5.5 0 000 11H13"/></svg>',
 selectAll:'<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round"><rect x="4" y="4" width="16" height="16" rx="2" stroke-dasharray="3 2"/><rect x="8" y="8" width="8" height="8" rx="1" fill="currentColor" fill-opacity=".22"/></svg>'
}
function closeKeyPop(){
 root.querySelectorAll('.keyPop,.flickBadge,.delPop').forEach(x=>x.remove())
}
function showToast(msg,ms=1200){
 document.querySelectorAll('.langTip').forEach(x=>x.remove())
 const tip=document.createElement('div');tip.className='langTip';tip.textContent=msg
 document.body.append(tip);setTimeout(()=>tip.remove(),ms)
}
function showFlickBadge(el,digit){
 root.querySelectorAll('.flickBadge').forEach(x=>x.remove())
 const kb=root.firstElementChild;if(!kb||!el)return
 const b=document.createElement('div');b.className='flickBadge';b.textContent=digit
 kb.append(b)
 const kbR=kb.getBoundingClientRect(),elR=el.getBoundingClientRect()
 b.style.left=Math.max(6,Math.min(kbR.width-46,(elR.left+elR.right)/2-kbR.left-20))+'px'
 b.style.top=Math.max(4,elR.top-kbR.top-46)+'px'
}
function openDelPop(el,idx){
 closeKeyPop()
 const kb=root.firstElementChild,item=choices[idx];if(!kb||!el||!item)return
 const pop=document.createElement('div');pop.className='delPop'
 const label=item.t.length>8?item.t.slice(0,8)+'…':item.t
 const b1=document.createElement('span');b1.className='delDo';b1.textContent='删除词频「'+label+'」';action(b1,'delCand:'+idx)
 const b2=document.createElement('span');b2.className='delNo';b2.textContent='取消';action(b2,'closeDelPop')
 pop.append(b1,b2);kb.append(pop)
 const kbR=kb.getBoundingClientRect(),elR=el.getBoundingClientRect()
 const pw=pop.offsetWidth||180,ph=pop.offsetHeight||36
 pop.style.left=Math.max(6,Math.min(Math.max(6,kbR.width-pw-6),(elR.left+elR.right)/2-kbR.left-pw/2))+'px'
 pop.style.top=Math.max(4,elR.bottom-kbR.top+4)+'px'
}
function openKeyPop(el,items){
 closeKeyPop()
 const kb=root.firstElementChild;if(!kb||!el)return null
 const pop=document.createElement('div');pop.className='keyPop'
 let sawUpper=false
 const nodes=items.map((ch,i)=>{
  const s=document.createElement('span');s.className='keyPopItem'+(i===0?' on':'')
  if(i===1)s.classList.add('grp')
  else if(i>1&&!sawUpper&&/^[A-Z]$/.test(ch)){sawUpper=true;s.classList.add('grp')}
  s.textContent=ch;pop.append(s);return s
 })
 kb.append(pop)
 const kbR=kb.getBoundingClientRect(),elR=el.getBoundingClientRect()
 const pw=pop.offsetWidth||items.length*30,ph=pop.offsetHeight||40
 let left=(elR.left+elR.right)/2-kbR.left-pw/2
 left=Math.max(5,Math.min(Math.max(5,kbR.width-pw-5),left))
 const top=Math.max(4,elR.top-kbR.top-ph-6)
 pop.style.left=left+'px';pop.style.top=top+'px'
 return {el:pop,nodes,items,idx:0,moved:false,keyBottom:elR.bottom}
}
function updateKeyPop(pop,x,y,sx){
 if(!pop)return
 if(y>pop.keyBottom+56){
  pop.idx=-1;pop.el.classList.add('cancel')
  pop.nodes.forEach(n=>n.classList.remove('on'))
  return
 }
 pop.el.classList.remove('cancel')
 if(!pop.moved&&Math.abs(x-sx)<=12){
  pop.idx=0
 }else{
  pop.moved=true
  let best=0,bestD=1e9
  pop.nodes.forEach((n,i)=>{
   const r=n.getBoundingClientRect(),cx=(r.left+r.right)/2
   const d=Math.abs(x-cx)
   if(d<bestD){bestD=d;best=i}
  })
  pop.idx=best
 }
 pop.nodes.forEach((n,i)=>n.classList.toggle('on',i===pop.idx))
}
function clear(){
 for(const p of contacts.values()){clearTimeout(p.timer);clearInterval(p.loop)}
 contacts.clear();closeKeyPop();resetPage()
 if(rime.active)send('rime',{op:'clear'})
 rime={active:false,prefix:'',pending:'',raw:'',syllables:[],candidates:[]}
 mods={};layer='';lastKey='';editSelecting=false
}
function action(el,key){el.dataset.k=key}
function paint(){
 document.querySelectorAll('.key').forEach(el=>{let m=mods[el.dataset.k];el.classList.toggle('sticky',!!m);el.classList.toggle('hold',m===2)})
}
function resetPage(){expanded=false;offset=sylStart=0;historyPages=[]}
function rimeState(s){
 if(!s)return
 const keep=!!s.keepPage
 rime={
  active:!!s.active,
  prefix:s.prefix||'',
  pending:s.pending||'',
  raw:s.raw||'',
  syllables:Array.isArray(s.syllables)?s.syllables:[],
  candidates:Array.isArray(s.candidates)?s.candidates:[],
  hasMore:!!s.hasMore
 }
 choices=rime.candidates
 if(!keep){offset=0;sylStart=0;historyPages=[]}
 if(!rime.active)expanded=false
 candidates()
 renderSidebar()
}
function renderSidebar(){
 const rail=root.querySelector('.sideRail')
 const resetBtn=root.querySelector('.resetSlot')
 if(resetBtn){
  if(rime.active){
   resetBtn.textContent='重输';action(resetBtn,'重输');resetBtn.classList.remove('idlePunct');resetBtn.classList.add('util','small')
  }else{
   const idleCh=cfg.mode===5?'！':'、'
   resetBtn.textContent=idleCh;action(resetBtn,'rail:'+idleCh);resetBtn.classList.add('idlePunct');resetBtn.classList.remove('small')
  }
 }
 if(!rail)return
 rail.replaceChildren()
 const rows=cfg.mode===3?4:3
 rail.style.setProperty('--railRows',rows)
 if(!rime.active){
  railPuncts.forEach((ch,i)=>{
   const d=document.createElement('div')
   d.className='key'+(i===rows-1?' railHint':'')
   d.textContent=ch;action(d,'rail:'+ch);rail.append(d)
  })
  rail.scrollTop=0
  return
 }
 const syls=rime.syllables||[]
 const count=Math.max(rows,syls.length)
 for(let i=0;i<count;i++){
  const s=syls[i]||''
  const d=document.createElement('div')
  d.className='key sylKey'+(syls.length>rows&&i===rows-1?' railHint':'')
  d.textContent=s;action(d,s?'syl:'+s:'');rail.append(d)
 }
 rail.scrollTop=0
}
function candidates(){
 const c=root.querySelector('.candidate');if(!c)return
 root.querySelector('.moreWords')?.remove()
 c.replaceChildren();c.classList.toggle('typing',rime.active);c.classList.toggle('toolMode',!rime.active)
 function add(parent,s,k,cls=''){
  const e=document.createElement('span');e.textContent=s;e.className=cls;action(e,k);parent.append(e);return e
 }
 if(!rime.active){
  resetPage();choices=[]
  add(c,'中/英','中/英','toolBtn langChip')
  const tools=[
   {k:'颜文字',icon:ICONS.smile,label:'颜文字'},
   {k:'编辑',icon:ICONS.edit,label:'编辑'},
   {k:'复制',icon:ICONS.copy,label:'复制'},
   {k:'粘贴',icon:ICONS.paste,label:'粘贴'},
   {k:'撤销',icon:ICONS.undo,label:'撤销'},
   {k:'重做',icon:ICONS.redo,label:'重做'}
  ]
  tools.forEach(t=>{
   const b=document.createElement('span');b.className='toolBtn';b.title=t.label
   b.innerHTML=t.icon+'<b>'+t.label+'</b>'
   action(b,t.k);c.append(b)
  })
  return
 }
 choices=rime.candidates||[]
 if(offset>=choices.length)offset=0
 const pyRow=document.createElement('div');pyRow.className='pyRow';c.append(pyRow)
 if(rime.prefix){
  add(pyRow,rime.prefix,'重输','pyPrefix')
 }
 const pyText=add(pyRow,rime.pending||rime.raw,'重输','pyText')
 pyText.title='点按清空拼音'
 const chips=document.createElement('div');chips.className='pyChips';pyRow.append(chips)
 const syls=rime.syllables||[]
 if(syls.length>0){
  const chipMax=innerWidth<520?3:innerWidth<760?4:6
  syls.slice(sylStart,sylStart+chipMax).forEach(p=>add(chips,p,'syl:'+p,''))
  if(syls.length>chipMax)add(chips,'换组','sylMore','pyMoreBtn')
 }
 add(pyRow,'清空','重输','clearBtn')
 add(pyRow,expanded?'收起':'展开','expand','moreBtn')
 const wordRow=document.createElement('div');wordRow.className='wordRow';c.append(wordRow)
 add(wordRow,'‹','prev',offset?'nav':'nav dim')
 const strip=document.createElement('div');strip.className='wordStrip';action(strip,'swipe');wordRow.append(strip)
 const next=add(wordRow,'›','next','nav')
 let target=strip
 if(expanded){
  const popup=document.createElement('section');popup.className='moreWords'
  root.firstElementChild.append(popup)
  popup.style.top=c.offsetTop+c.offsetHeight+'px'
  if(syls.length>0){
   const filters=document.createElement('div');filters.className='filters';popup.append(filters)
   const size=innerWidth<700?4:7
   syls.slice(sylStart,sylStart+size).forEach(p=>add(filters,p,'syl:'+p,''))
   if(syls.length>size)add(filters,'换一组','sylMore')
  }
  target=document.createElement('div');target.className='wordGrid';action(target,'swipe');popup.append(target)
  add(strip,choices.length+' 个候选','expand','count')
 }
 pageEnd=offset
 for(let i=offset;i<choices.length;i++){
  const item=choices[i],w=item.t,p=item.c||''
  const e=add(target,w,'pick'+i,i===offset?'chosen':'')
  if(expanded&&p){const sub=document.createElement('small');sub.textContent=p;e.append(sub)}
  if(i>offset&&(expanded?target.scrollHeight>target.clientHeight+1:target.scrollWidth>target.clientWidth+1)){e.remove();break}
  pageEnd=i+1
 }
 if(pageEnd>=choices.length)next.classList.add('dim')
}
function render(c){
 if(contacts.size){send('padCancel');clear()}
 if(c){if(cfg.mode!==c.mode)clear();cfg=c;if(![2,4].includes(c.mode)||returnNine&&c.mode!==returnNine-1){english=false;returnNine=0}}
 document.body.classList.toggle('dark',!!cfg.dark)
 openMenu=''
 if(cfg.mini){
  root.innerHTML='<div class="miniBall" data-k="ball"><svg width="26" height="26" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><rect x="2" y="5" width="20" height="14" rx="3"/><path d="M6 9h.01M10 9h.01M14 9h.01M18 9h.01M6 13h.01M10 13h.01M14 13h.01M18 13h.01M8 16h8"/></svg></div>'
  send('padLayout',{pad:null,left:null,right:null,soloBtn:null,resize:null})
  return
 }
 root.innerHTML=layouts[cfg.mode-1]
 const kb=root.firstElementChild,bar=kb.querySelector('.bar')
 const tiny=cfg.mode===5,nine=tiny||cfg.mode===3
 const style=cfg.mode>=4?(cfg.padStyle||0):0
 const mkBtn=(cls,html,k,title='')=>{
  const b=document.createElement('button');b.className=cls;b.innerHTML=html;if(title)b.title=title;action(b,k);return b
 }
 const resize=kb.querySelector('.resize');if(resize)action(resize,'resize')
 const pad=kb.querySelector('.pad');if(pad)action(pad,'pad')
 const fnRow=kb.querySelector('.fn')
 if(fnRow){
  fnRow.querySelector('.sleep')?.remove()
  if(nine||!cfg.fn){
   fnRow.remove()
   if(!tiny)kb.style.setProperty('--h','calc((calc(98 * var(--unit,1vh)) - var(--bar) - var(--gap)*5)/'+(nine?6.3:5)+')')
  }
 }
 kb.querySelectorAll('.key').forEach(e=>{
  let k=[...e.childNodes].filter(x=>x.nodeType===3).map(x=>x.textContent).join('').trim()
  if(e.classList.contains('mod')) k=({'⌘':'command','⌥':'option','⌃':'control'})[e.querySelector('strong').textContent]
  if(!k&&e.querySelector('svg'))k='地球'
  if(nine&&padLetters.includes(k))k='t'+(padLetters.indexOf(k)+1)
  if(nine&&k==='重输')e.classList.add('resetSlot')
  action(e,k)
  if(k==='中/英'&&english){e.textContent='EN · 中';e.classList.add('enState')}
 })
 if(nine&&!layer){
  const parent=tiny?kb:kb.querySelector('.body > .wing')
  const count=tiny?3:4
  const rows=parent?[...parent.querySelectorAll(':scope > .row')].slice(0,count):[]
  if(rows.length===count){
   const grid=document.createElement('div');grid.className='nineGrid'
   const rail=document.createElement('div');rail.className='sideRail'
   const main=document.createElement('div');main.className='nineMain'
   parent.insertBefore(grid,rows[0])
   rows.forEach(r=>{r.firstElementChild?.remove();main.append(r)})
   grid.append(rail,main)
  }
 }
 const lockSvg='<svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round"><rect x="5" y="10" width="14" height="11" rx="3"/><path d="M8 10V6a4 4 0 018 0'+(cfg.lock?'v4':'')+'M12 14v3"/></svg>'
 const gearSvg='<svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.85" stroke-linecap="round" stroke-linejoin="round"><circle cx="12" cy="12" r="3.2"/><path d="M19.4 15a1.65 1.65 0 00.33 1.82l.06.06a2 2 0 11-2.83 2.83l-.06-.06a1.65 1.65 0 00-1.82-.33 1.65 1.65 0 00-1 1.51V21a2 2 0 11-4 0v-.09a1.65 1.65 0 00-1-1.51 1.65 1.65 0 00-1.82.33l-.06.06a2 2 0 11-2.83-2.83l.06-.06a1.65 1.65 0 00.33-1.82 1.65 1.65 0 00-1.51-1H3a2 2 0 110-4h.09a1.65 1.65 0 001.51-1 1.65 1.65 0 00-.33-1.82l-.06-.06a2 2 0 112.83-2.83l.06.06a1.65 1.65 0 001.82.33h.01a1.65 1.65 0 001-1.51V3a2 2 0 114 0v.09a1.65 1.65 0 001 1.51 1.65 1.65 0 001.82-.33l.06-.06a2 2 0 112.83 2.83l-.06.06a1.65 1.65 0 00-.33 1.82v.01a1.65 1.65 0 001.51 1H21a2 2 0 110 4h-.09a1.65 1.65 0 00-1.51 1z"/></svg>'
 const sleepSvg='<svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round"><path d="M19 15.5A8.5 8.5 0 119.5 4a7 7 0 009.5 11.5z"/></svg>'
 const ballSvg='<svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><circle cx="12" cy="12" r="8"/><circle cx="12" cy="12" r="3" fill="currentColor"/></svg>'
 const closeSvg='<svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M6 9l6 6 6-6"/></svg>'
 const editSvg='<svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round"><path d="M12 20h9M16.5 3.5a2.1 2.1 0 013 3L7 19l-4 1 1-4z"/></svg>'
 const lockBtn=mkBtn('barIcon'+(cfg.lock?' locked':''),lockSvg,'lock',cfg.lock?'已锁定':'锁定键盘')
 const settingsBtn=mkBtn('barIcon',gearSvg,'settings','输入法设置')
 const sleepBtn=mkBtn('barIcon sleep',sleepSvg,'sleep','长按 1 秒休眠')
 const ballBtn=mkBtn('barIcon',ballSvg,'ball','缩成悬浮球')
 const closeBtn=mkBtn('barIcon',closeSvg,'hide','收起键盘')
 const spacer=document.createElement('i');spacer.className='dragSpace'
 const grip=document.createElement('div');grip.className='grip'
 action(bar,'drag')
 if(style===2){
  kb.classList.add('solo')
  bar.replaceChildren(
   mkBtn('barPill primary','仅触摸板 ▾','menu:pad','切换触摸板显示方式'),
   spacer,grip,lockBtn,settingsBtn,sleepBtn,ballBtn,closeBtn
  )
 }else{
  const modeNames=['','标准 26键','分离 26键','分离 9键','悬浮 26键','悬浮 9键']
  const padNames=['触摸板','键盘+板','仅触摸板']
  const leftNodes=[
   mkBtn('barPill primary',(modeNames[cfg.mode]||'模式')+' ▾','menu:mode','选择键盘布局与模式')
  ]
  if(cfg.mode>=4){
   leftNodes.push(mkBtn('barPill'+(style?' activePill':''),padNames[style]+' ▾','menu:pad','选择触摸板显示方式'))
  }
  if(!nine){
   const isSym=['最近','颜文字','表情','中文符号','英文符号','更多'].includes(layer)
   leftNodes.push(mkBtn('barIcon'+(isSym?' activePill':''),ICONS.smile,isSym?'返回':'颜文字','颜文字与表情'))
   leftNodes.push(mkBtn('barIcon'+(layer==='编辑'?' activePill':''),editSvg,layer==='编辑'?'返回':'编辑','光标与编辑面板'))
  }
  bar.replaceChildren(...leftNodes,spacer,grip,lockBtn,settingsBtn,sleepBtn,ballBtn,closeBtn)
 }
 if(layer){
  while(bar.nextElementSibling)bar.nextElementSibling.remove()
  const panel=document.createElement('div');panel.className='panel';kb.append(panel)
  function row(ks){let r=document.createElement('div');r.className='row';panel.append(r);ks.forEach(k=>{let a=document.createElement('div');a.className='key'+(k.length>1?' util':'');a.textContent=k;action(a,k);r.append(a)})}
  if(layer==='编辑'){
   const deck=document.createElement('div');deck.className='editDeck';panel.append(deck)
   const nav=document.createElement('div');nav.className='editNav';deck.append(nav)
   const ops=document.createElement('div');ops.className='editOps';deck.append(ops)
   const mkKey=(parent,html,k,cls='')=>{
    const d=document.createElement('div');d.className='key '+cls;d.innerHTML=html;action(d,k);parent.append(d);return d
   }
   mkKey(nav,'<span>⇤</span><small>行首</small>','行首','util')
   mkKey(nav,'↑','↑','navArrow')
   mkKey(nav,'<span>⇥</span><small>行尾</small>','行尾','util')
   mkKey(nav,'←','←','navArrow')
   mkKey(nav,'<span>'+(editSelecting?'选字中':'选择')+'</span><small>'+(editSelecting?'点方向选字':'移动光标')+'</small>','toggleSelect','selToggle'+(editSelecting?' on':''))
   mkKey(nav,'→','→','navArrow')
   mkKey(nav,'<span>⌫</span><small>退格</small>','⌫','util')
   mkKey(nav,'↓','↓','navArrow')
   mkKey(nav,'<span>⌦</span><small>前删</small>','⌦','util')
   const opList=[
    ['全选',ICONS.selectAll,'全选'],
    ['复制',ICONS.copy,'复制'],
    ['粘贴',ICONS.paste,'粘贴'],
    ['剪切',ICONS.cut,'剪切'],
    ['撤销',ICONS.undo,'撤销'],
    ['重做',ICONS.redo,'重做']
   ]
   opList.forEach(([label,svg,k])=>mkKey(ops,svg+'<small>'+label+'</small>',k,''))
   const foot=document.createElement('div');foot.className='editFoot';panel.append(foot)
   mkKey(foot,'返回键盘','返回','util')
   mkKey(foot,'颜文字 / 表情','颜文字','util')
  }else if(layer==='123'){
   ['123+⌫','456-×','789÷=','*0#.↵'].forEach(s=>row([...s]))
   row(['返回','颜文字','表情','中文符号','英文符号','⌫'])
  }else if(layer.startsWith('t')){
   row([...padLetters[+layer[1]-1]])
   row(['返回','颜文字','表情','中文符号','123','⌫'])
  }else{
   if(layer==='颜文字'){
    const cats=document.createElement('div');cats.className='symCats';panel.append(cats)
    kaomojiCats.forEach(cat=>{
     const b=document.createElement('div');b.className='symCat'+(kaoCat===cat.id?' on':'')
     b.textContent=cat.id;action(b,'kaoCat:'+cat.id);cats.append(b)
    })
   }
   const grid=document.createElement('div')
   grid.className='symGrid'+(layer==='颜文字'?' kaoGrid':layer==='表情'?' emojiGrid':'')
   panel.append(grid)
   let list=[]
   if(layer==='最近')list=recentSyms
   else if(layer==='颜文字')list=(kaomojiCats.find(c=>c.id===kaoCat)||kaomojiCats[0]).items
   else if(layer==='表情')list=emojiList
   else list=lines[['中文符号','英文符号','更多'].indexOf(layer)]||[]
   if(!list.length){
    const empty=document.createElement('div');empty.className='symEmpty';empty.textContent='点击颜文字、表情或符号后会自动出现在这里';grid.append(empty)
   }else{
    list.forEach(s=>{
     const item=document.createElement('div');item.className='symItem';item.textContent=s;action(item,'sym:'+s);grid.append(item)
    })
   }
   const tabs=document.createElement('div');tabs.className='symTabs';panel.append(tabs)
   const tabDefs=[['返回','返回'],['最近','最近'],['颜文字','颜文字'],['表情','表情'],['中符','中文符号'],['英符','英文符号'],['更多','更多'],['⌫','⌫']]
   tabDefs.forEach(([lbl,k])=>{
    const d=document.createElement('div');d.className='key util'+(layer===k?' tabOn':'');d.textContent=lbl;action(d,k);tabs.append(d)
   })
  }
  if(resize)kb.append(resize)
 }else candidates()
 if(cfg.mode<=3){
  if(cfg.mode===1)kb.classList.add('edge')
  const handle=document.createElement('div');handle.className='heightGrip'+(cfg.top?' lower':'');action(handle,'height');handle.title='拖动调整高度';kb.append(handle)
 }
 if(cfg.mode>=4){
  if(style===1)kb.classList.add('combo')
  if(style){
   const a=document.createElement('div');a.className='pad floatpad';action(a,'pad');
   const lbl=document.createElement('div');lbl.className='padHint';lbl.textContent='触摸板';a.append(lbl);
   kb.append(a)
   if(style===1){
    const b=mkBtn('padBtn soloBtn','仅触摸板','pad2');b.style.cssText='position:absolute;right:3%;top:69%;font-size:min(2.6vw,15px);z-index:3';kb.append(b)
   }
  }
  if(!kb.querySelector('.resize')){
   const rz=document.createElement('div');rz.className='resize'
   rz.innerHTML='<svg viewBox="0 0 18 18" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round"><path d="M6 16L16 6M11 16L16 11"/></svg>'
   action(rz,'resize');kb.append(rz)
  }
 }
 const activePad=kb.querySelector('.pad')
 if(activePad&&!activePad.querySelector('.padClicks')){
  const clicks=document.createElement('div');clicks.className='padClicks'
  const lb=document.createElement('div');lb.className='padClick';lb.textContent='左键';action(lb,'padLeft')
  const rb=document.createElement('div');rb.className='padClick';rb.textContent='右键';action(rb,'padRight')
  clicks.append(lb,rb);activePad.append(clicks)
 }
 paint()
 renderSidebar()
 reportPadLayout()
}
function rectObj(el){
 if(!el)return null
 const r=el.getBoundingClientRect()
 return r.width>0&&r.height>0?{x:r.left,y:r.top,w:r.width,h:r.height}:null
}
function reportPadLayout(){
 requestAnimationFrame(()=>{
  if(openMenu){
   send('padLayout',{pad:null,left:null,right:null,soloBtn:null,resize:null})
   return
  }
  send('padLayout',{
   pad:rectObj(document.querySelector('.pad')),
   left:rectObj(document.querySelector('[data-k="padLeft"]')),
   right:rectObj(document.querySelector('[data-k="padRight"]')),
   soloBtn:rectObj(document.querySelector('.soloBtn')),
   resize:rectObj(document.querySelector('.resize'))
  })
 })
}
function closeBarMenu(){
 openMenu=''
 root.querySelector('.barMenuBackdrop')?.remove()
 root.querySelector('.barMenu')?.remove()
 reportPadLayout()
}
function showBarMenu(kind){
 const kb=root.firstElementChild;if(!kb)return
 if(openMenu===kind){closeBarMenu();return}
 closeBarMenu()
 openMenu=kind
 const bg=document.createElement('div');bg.className='barMenuBackdrop';action(bg,'closeMenu')
 const menu=document.createElement('div');menu.className='barMenu'
 const style=cfg.mode>=4?(cfg.padStyle||0):0
 const items=kind==='mode'
  ?[
    {label:'标准 26 键',sub:'',k:'setMode:1',on:cfg.mode===1},
    {label:'分离 26 键',sub:'含触摸板',k:'setMode:2',on:cfg.mode===2},
    {label:'分离 9 键',sub:'含触摸板',k:'setMode:3',on:cfg.mode===3},
    {label:'悬浮 26 键',sub:'',k:'setMode:4',on:cfg.mode===4},
    {label:'悬浮 9 键',sub:'',k:'setMode:5',on:cfg.mode===5}
   ]
  :[
    {label:'仅键盘',sub:'',k:'setPad:0',on:style===0},
    {label:'键盘 + 触摸板',sub:'',k:'setPad:1',on:style===1},
    {label:'仅触摸板',sub:'',k:'setPad:2',on:style===2}
   ]
 items.forEach(it=>{
  const row=document.createElement('div');row.className='barMenuItem'+(it.on?' active':'')
  row.innerHTML='<span class="chk">'+(it.on?'✓':'')+'</span><span>'+it.label+'</span>'+(it.sub?'<small>'+it.sub+'</small>':'')
  action(row,it.k);menu.append(row)
 })
 kb.append(bg,menu)
 const bar=kb.querySelector('.bar'),anchor=kb.querySelector('[data-k="menu:'+kind+'"]')
 const kbRect=kb.getBoundingClientRect()
 const topPx=bar?(bar.getBoundingClientRect().bottom-kbRect.top+2):36
 let leftPx=anchor?(anchor.getBoundingClientRect().left-kbRect.left):8
 const maxLeft=Math.max(6,kbRect.width-menu.offsetWidth-8)
 leftPx=Math.max(6,Math.min(maxLeft,leftPx))
 menu.style.top=topPx+'px'
 menu.style.left=leftPx+'px'
 reportPadLayout()
}
function setPadBtn(k,on){
 const el=document.querySelector('[data-k="'+k+'"]')
 if(el)el.classList.toggle('pressed',!!on)
}
function setBallActive(on){
 const el=document.querySelector('.miniBall')
 if(el)el.classList.toggle('active',!!on)
}
function emit(k,text=false,extra=[]){
 send(text?'text':'key',{k,mods:[...Object.keys(mods),...extra]})
 for(const m in mods)if(mods[m]===1)delete mods[m]
 paint()
}
function emitSmart(s){
 emit(s,true)
 if(pairedSyms.has(s))emit('←',false)
}
function pick(idx){
 if(!choices[idx])return
 send('rime',{op:'pick',idx})
}
function languageResult(zh,ok){
 const tip=document.createElement('div');tip.className='langTip'
 tip.textContent=ok?(zh?'中文输入源':'英文输入源'):(zh?'请在系统键盘设置添加简体拼音':'请在系统键盘设置添加 ABC')
 document.body.append(tip);setTimeout(()=>tip.remove(),ok?1200:3000)
}
function cancelTouches(){
 for(const p of contacts.values()){clearTimeout(p.timer);clearInterval(p.loop);p.e.classList.remove('pressed')}
 contacts.clear();closeKeyPop();send('padCancel')
}
function tap(k){
 if(!k||k==='swipe')return
 if(cfg.sound)send('sound')
 if(modKeys.includes(k)){
  let now=Date.now();if(mods[k]===2)delete mods[k];else if(k==='⇪'||(lastKey===k&&now-lastMod<410&&mods[k]))mods[k]=2;else if(mods[k])delete mods[k];else mods[k]=1
  lastKey=k;lastMod=now;paint();return
 }
 lastKey=''
 let mode=cfg.mode,nine=[3,5].includes(mode)
 const modes={'26 键':mode===3?2:mode===5?4:mode,'9 键':mode>=4?5:3,'标准':1,'分离':nine?3:2,'悬浮':nine?5:4}
 if(k==='closeMenu'){closeBarMenu();return}
 if(k==='closeDelPop'){closeKeyPop();return}
 if(k.startsWith('delCand:')){
  const idx=+k.slice(8);closeKeyPop()
  send('rime',{op:'delete',idx});showToast('已移除该词频');return
 }
 if(k==='menu:mode'||k==='menu:pad'){showBarMenu(k.slice(5));return}
 if(k.startsWith('setMode:')){closeBarMenu();return send('mode',{mode:+k.slice(8)})}
 if(k.startsWith('setPad:')){closeBarMenu();return send('padStyle',{style:+k.slice(7)})}
 if(openMenu)closeBarMenu()
 closeKeyPop()
 if(k==='toggleNine')return send('mode',{mode:nine?(mode===3?2:4):(mode>=4?5:3)})
 if(k==='cycleLayout')return send('mode',{mode:mode===1?(nine?3:2):mode<=3?(nine?5:4):1})
 if(/^pad[012]$/.test(k))return send('padStyle',{style:+k.at(-1)})
 if(k in modes)return send('mode',{mode:modes[k]})
 if(['hide','lock','avoid','ball','settings'].includes(k))return send(k)
 if(k==='地球'||k==='中/英'){
  if(nine||returnNine){
   returnNine=nine?mode:0;
   english=nine;clear()
   const tip=document.createElement('div');tip.className='langTip';tip.textContent=nine?'英文 · 26 键':'中文 · 九键拼音';document.body.append(tip);setTimeout(()=>tip.remove(),1200)
   return send('mode',{mode:nine?(mode===3?2:4):(mode===2?3:5)})
  }
  english=false
  return send('language')
 }
 if(['编辑','符号','123','最近','颜文字','表情','中文符号','英文符号','更多','返回'].includes(k)){
  if(k==='返回'||k!=='编辑')editSelecting=false
  layer=k==='符号'?'中文符号':k==='返回'?'':k
  render();return
 }
 if(k==='toggleSelect'){editSelecting=!editSelecting;render();return}
 if(k.startsWith('kaoCat:')){kaoCat=k.slice(7);render();return}
 if(k.startsWith('sym:')){const s=k.slice(4);rememberSym(s);emitSmart(s);return}
 if(k.startsWith('rail:')){
  const s=k.slice(5);emitSmart(s)
  const rail=root.querySelector('.sideRail');if(rail)rail.scrollTop=0
  return
 }
 if(k==='行首'||k==='行尾'){
  const extra=editSelecting?['command','⇧']:['command']
  return emit(k==='行首'?'←':'→',false,extra)
 }
 if(layer==='编辑'&&editSelecting&&['←','→','↑','↓'].includes(k))return emit(k,false,['⇧'])
 if(layer.startsWith('t')&&/^[A-Z]$/.test(k)){layer='';emit(k);render();return}
 if(/^t[1-9]$/.test(k)){
  if(k==='t1'){
   if(rime.active)send('rime',{op:'digit',v:'1'})
   else emit("'",true)
   return
  }
  send('rime',{op:'digit',v:k[1]});return
 }
 if(k.startsWith('syl:')){send('rime',{op:'syl',v:k.slice(4)});return}
 if(k==='sylMore'){
  const step=3
  sylStart+=step;if(sylStart>=(rime.syllables||[]).length)sylStart=0
  candidates();return
 }
 if(k==='重输'){send('rime',{op:'clear'});return}
 if(k==='expand'){
  expanded=!expanded;offset=0;historyPages=[]
  if(expanded&&rime.hasMore)send('rime',{op:'more'})
  candidates();return
 }
 if(k==='next'){
  if(pageEnd<choices.length){
   historyPages.push(offset);offset=pageEnd
   if(rime.hasMore&&choices.length-offset<14)send('rime',{op:'more'})
   candidates()
  }
  return
 }
 if(k==='prev'){offset=historyPages.pop()||0;candidates();return}
 if(k.startsWith('pick'))return pick(+k.slice(4))
 if(rime.active&&k==='⌫'){send('rime',{op:'backspace'});return}
 if(rime.active&&k==='空格'){send('rime',{op:'space'});return}
 if(rime.active&&k==='↵'){send('rime',{op:'return'});return}
 const edit={复制:'C',粘贴:'V',剪切:'X',撤销:'Z',重做:'Z',全选:'A'}
 if(k in edit){
  if(['复制','粘贴','剪切'].includes(k))editSelecting=false
  return emit(edit[k],false,k==='重做'?['command','⇧']:['command'])
 }
 if(layer&&layer!=='编辑'&&k!=='⌫'&&k!=='⌦'&&k!=='↵')return emit(k,true)
 if(english&&/^[A-Z]$/.test(k)&&!mods.command&&!mods.option&&!mods.control)
  return emit(!!mods['⇧']!==!!mods['⇪']?k:k.toLowerCase(),true)
 emit(k,'，。？！*#'.includes(k))
}
function touch(id,phase,x,y,time){
 let p=contacts.get(id),e=null,k=null
 if(phase==='down'){
  e=document.elementFromPoint(x,y)?.closest('[data-k]');k=e?.dataset.k
  if(contacts.has(id))cancelTouches()
  if(!k)return
  if(k==='drag'&&openMenu)closeBarMenu()
  const scrollBox=e.closest('.symGrid,.sideRail')
  p={k,e,x,y,sx:x,sy:y,swipe:!!e.closest('.wordStrip,.wordGrid'),scrollBox,scrolled:false,spaceMoved:false,spaceAnchor:x,flickDigit:'',swipedClear:false,didLongCand:false,h:innerHeight,start:time,travel:0};contacts.set(id,p);if(k!=='swipe'&&k!=='pad'&&k!=='height'&&k!=='closeMenu')e.classList.add('pressed')
  if(k==='sleep')p.timer=setTimeout(()=>{if(p.travel<10&&contacts.get(id)===p)send('sleep')},1000)
  if(k.startsWith('pick')){
   p.timer=setTimeout(()=>{
    if(contacts.get(id)===p&&p.travel<12){
     p.didLongCand=true;p.e.classList.remove('pressed')
     openDelPop(p.e,+k.slice(4))
    }
   },460)
  }
  if(k in t9Long){
   p.timer=setTimeout(()=>{
    if(contacts.get(id)===p&&p.travel<18&&!p.flickDigit){
     p.pop=openKeyPop(p.e,t9Long[k])
    }
   },290)
  }
  if(['⌫','⌦','←','→','↑','↓'].includes(k)){tap(k);p.repeat=true;p.timer=setTimeout(()=>p.loop=setInterval(()=>tap(k),75),410)}
  if(modKeys.includes(k)){tap(k);p.repeat=true}
  if(k==='pad')send('pad',{phase,id,x,y})
  if(k==='padLeft')send('padBtn',{btn:'left',phase:'down'})
  return
 }
 if(!p)return
 let dx=x-p.x,dy=y-p.y;p.travel+=Math.hypot(dx,dy)
 if(p.k==='pad')send('pad',{phase,id,x,y})
 if(phase==='move'){
  if(p.pop){updateKeyPop(p.pop,x,y,p.sx);p.x=x;p.y=y;return}
  if(p.k in t9Long&&!p.pop){
   const up=p.sy-y
   if(up>22&&up>Math.abs(x-p.sx)*1.15){
    if(!p.flickDigit){clearTimeout(p.timer);p.flickDigit=p.k[1];showFlickBadge(p.e,p.flickDigit)}
   }else if(p.flickDigit&&up<10){
    p.flickDigit='';root.querySelectorAll('.flickBadge').forEach(b=>b.remove())
   }
  }
  if(p.k==='⌫'&&rime.active&&!p.swipedClear&&(p.sx-x)>32&&(p.sx-x)>Math.abs(y-p.sy)*1.3){
   clearTimeout(p.timer);clearInterval(p.loop);p.swipedClear=true;p.repeat=true
   send('rime',{op:'clear'});showToast('已清空拼音',900)
  }
  if(p.k==='空格'&&!rime.active){
   if(!p.spaceMoved&&Math.abs(x-p.sx)>16&&Math.abs(x-p.sx)>Math.abs(y-p.sy)){
    p.spaceMoved=true;p.spaceAnchor=x;p.e.classList.add('cursorMode');p.e.textContent='◀ 光标 ▶'
   }
   if(p.spaceMoved){
    while(x-p.spaceAnchor>=14){emit('→',false);p.spaceAnchor+=14}
    while(p.spaceAnchor-x>=14){emit('←',false);p.spaceAnchor-=14}
    p.x=x;p.y=y;return
   }
  }
  if(p.k==='height'){
   send('height',{height:cfg.top?y+(p.h-p.y):innerHeight-y+p.y});return
  }
  if(['drag','resize'].includes(p.k)&&cfg.mode>=4){send(p.k,{dx,dy});if(p.k==='drag')return}
  if(p.scrollBox&&Math.abs(y-p.sy)>8){
   if(!p.scrolled){p.scrolled=true;p.e.classList.remove('pressed')}
   p.scrollBox.scrollTop-=dy
  }
  p.x=x;p.y=y
  if(p.k==='sleep'&&p.travel>10){clearTimeout(p.timer);p.e.classList.remove('pressed')}
  return
 }
 contacts.delete(id);clearTimeout(p.timer);clearInterval(p.loop);p.e.classList.remove('pressed')
 if(p.spaceMoved){p.e.textContent='空格';p.e.classList.remove('cursorMode');return}
 if(p.didLongCand)return
 if(p.flickDigit){
  const ch=p.flickDigit;root.querySelectorAll('.flickBadge').forEach(b=>b.remove())
  if(phase==='up'){
   if(cfg.sound)send('sound')
   if(rime.active)send('rime',{op:'return'})
   emit(ch,true)
  }
  return
 }
 if(p.pop){
  const chosen=phase==='up'&&p.pop.idx>=0?p.pop.items[p.pop.idx]:null
  closeKeyPop()
  if(chosen){
   if(cfg.sound)send('sound')
   if(rime.active)send('rime',{op:'return'})
   emit(chosen,true)
  }
  return
 }
 if(p.scrolled||p.swipedClear)return
 if(p.k==='padLeft'){send('padBtn',{btn:'left',phase:'up'});return}
 if(p.k==='padRight'){if(phase==='up'&&p.travel<28)send('padBtn',{btn:'right',phase:'click'});return}
 if(phase==='up'&&p.swipe&&Math.abs(x-p.sx)>32&&Math.abs(x-p.sx)>1.5*Math.abs(y-p.sy)){tap(x<p.sx?'next':'prev');return}
 if(phase==='up'){
  e=document.elementFromPoint(x,y)?.closest('[data-k]');k=e?.dataset.k
  if(!p.repeat&&!['drag','resize','height','pad','padLeft','padRight','sleep'].includes(p.k)){
   const strict=['hide','lock','settings','ball','clear','menu:mode','menu:pad','closeMenu','closeDelPop'].includes(p.k)||p.k.startsWith('setMode:')||p.k.startsWith('setPad:')||p.k.startsWith('delCand:')
   if(k===p.k||(!strict&&p.travel<24&&(time-p.start)<340))tap(p.k)
  }
 }
}
window.addEventListener('resize',()=>{if(rime.active&&!layer){offset=0;historyPages=[];candidates();renderSidebar()}reportPadLayout()})
window.addEventListener('blur',cancelTouches)
render();send('ready')
