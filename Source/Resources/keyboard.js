'use strict'
const root=document.querySelector('#root'), send=(type,data={})=>window.webkit.messageHandlers.native.postMessage({type,...data})
let cfg={mode:1,fn:true,avoid:true},digits='',offset=0,layer='',mods={},lastMod=0,lastKey='',english=false,returnNine=0,choices=[],contacts=new Map()
const lines=['，。？！、；：“”‘’…（）《》【】—～·￥〈〉','.,?!:;\'"@#$%()[]{}<>_-+=','±×÷≠≈≤≥∞√℃°‰←↑→↓★☆●○✓✗♡♥']
const padLetters=['分词','ABC','DEF','GHI','JKL','MNO','PQRS','TUV','WXYZ']
const modKeys=['command','control','option','⇧','fn','⇪']
function clear(){for(const p of contacts.values()){clearTimeout(p.timer);clearInterval(p.loop)}contacts.clear();resetPage();digits='';offset=0;mods={};layer='';lastKey=''}
function action(el,key){el.dataset.k=key}
function paint(){
 document.querySelectorAll('.key').forEach(el=>{let m=mods[el.dataset.k];el.classList.toggle('sticky',!!m);el.classList.toggle('hold',m===2)})
}
let expanded=false,filterPy='',historyPages=[],pageEnd=0,pyList=[],pyStart=0
function resetPage(){filterPy='';expanded=false;offset=pyStart=0;historyPages=[]}
function suggest(code){
 if(!code)return []
 const result=[],seen=new Set()
 function push(entries,n=code.length){
  for(const [w,p] of entries||[])if(!seen.has(w)){seen.add(w);result.push([w,p,n])}
 }
 const exact=lex[code]||[],partial=predict[code]||[],abbr=initials[code]||[]
 // Compose a few complete readings from the strongest matching word boundaries.
 const paths=[[['','',0]]]
 for(let i=1;i<=code.length;i++){
  const pool=[]
  for(let j=0;j<i;j++){
   const group=lex[code.slice(j,i)]
   if(!group||!paths[j].length)continue
   for(const [a,b,score] of paths[j])for(const [w,p,f] of group.slice(0,4)){
    if(f<5&&j>0)continue
    pool.push([a+w,b?b+' '+p:p,score+f-20])
   }
  }
  paths[i]=pool.sort((a,b)=>b[2]-a[2]).slice(0,7)
 }
 if(code.length===1)push(partial.slice(0,5))
 push(exact.slice(0,code.length===1?3:10))
 if(!exact.length)push(partial.slice(0,3))
 if(code.length>=4)push(paths[code.length].slice(0,3))
 push(partial.slice(0,7));push(abbr.slice(0,3))
 push(exact);push(abbr);push(partial);push(paths[code.length])
 const prefixes=[]
 for(let j=code.length-1;j>0;j--){
  const group=lex[code.slice(0,j)]
  if(group){push(group.slice(0,4),j);prefixes.push([group,j])}
 }
 for(const [group,n] of prefixes)push(group,n)
 if(result.length<8){for(let n=Math.min(7,code.length-1);n>0;n--){const head=code.slice(0,n);push(predict[head],n);push(initials[head],n);if(result.length>=8)break}}
 return result
}
function candidates(){
 const c=root.querySelector('.candidate');if(!c)return
 root.querySelector('.moreWords')?.remove()
 c.replaceChildren();c.classList.toggle('typing',!!digits)
 function add(parent,s,k,cls=''){
  const e=document.createElement('span');e.textContent=s;e.className=cls;action(e,k);parent.append(e);return e
 }
 if(!digits){resetPage();choices=[];add(c,'拼音','中/英');for(const k of ['复制','粘贴','剪切','撤销','重做','全选'])add(c,k,k);return}
 const all=suggest(digits)
 const syllable=a=>a[1].split(' ')[0]
 pyList=[...new Set(all.map(syllable))]
 choices=filterPy?all.filter(a=>syllable(a)===filterPy):all
 if(offset>=choices.length)offset=0
 const first=choices[offset]
 const reading=add(c,(first?.[1]||'').replaceAll(' ','’'),'expand','reading')
 reading.append(document.createElement('br'),document.createTextNode(digits))
 add(c,'‹','prev',offset?'nav':'nav dim')
 const strip=document.createElement('div');strip.className='wordStrip';action(strip,'swipe');c.append(strip)
 const next=add(c,'›','next','nav')
 add(c,expanded?'收起':'展开','expand','moreBtn')
 let target=strip
 if(expanded){
  const popup=document.createElement('section');popup.className='moreWords'
  root.firstElementChild.append(popup)
  popup.style.top=c.offsetTop+c.offsetHeight+'px'
  const filters=document.createElement('div');filters.className='filters';popup.append(filters)
  add(filters,'全部','allPy',filterPy?'':'chosen')
  const size=innerWidth<700?3:6
  pyList.slice(pyStart,pyStart+size).forEach((p,i)=>add(filters,p,'py'+(i+pyStart),filterPy===p?'chosen':''))
  if(pyList.length>size)add(filters,'换一组','pyMore')
  target=document.createElement('div');target.className='wordGrid';action(target,'swipe');popup.append(target)
  add(strip,choices.length+' 个候选','expand','count')
 }
 pageEnd=offset
 for(let i=offset;i<choices.length;i++){
  const [w,p,n]=choices[i]
  const e=add(target,w,'pick'+i,i===offset?'chosen':'')
  if(expanded){const sub=document.createElement('small');sub.textContent=p+(n<digits.length?' …':'');e.append(sub)}
  if(i>offset&&(expanded?target.scrollHeight>target.clientHeight+1:target.scrollWidth>target.clientWidth+1)){e.remove();break}
  pageEnd=i+1
 }
 if(pageEnd>=choices.length)next.classList.add('dim')
}
function render(c){
 if(contacts.size){send('padCancel');clear()}
 if(c){if(cfg.mode!==c.mode)clear();cfg=c;if(![2,4].includes(c.mode)||returnNine&&c.mode!==returnNine-1){english=false;returnNine=0}}
 root.innerHTML=layouts[cfg.mode-1]
 const kb=root.firstElementChild,bar=kb.querySelector('.bar'),pin=bar.querySelector('.pin')
 const tiny=cfg.mode===5,nine=tiny||cfg.mode===3
 pin.classList.toggle('locked',cfg.lock);pin.querySelector('span').textContent=cfg.lock?'已锁定':'锁定'
 pin.querySelector('path').setAttribute('d','M8 10V6a4 4 0 018 0'+(cfg.lock?'v4':'')+'M12 14v3')
 action(pin,'lock');action(bar,'drag');action(bar.lastElementChild,'hide')
 bar.querySelectorAll('.seg span').forEach(e=>action(e,e.textContent.trim()))
 const auto=bar.querySelector('.center');if(auto){auto.style.color=cfg.avoid?'':'#76859a';action(auto,'avoid')}
 if(!tiny){
  const ed=document.createElement('button');ed.className='edit';ed.textContent=layer==='编辑'?'返回':'编辑';action(ed,ed.textContent);bar.insertBefore(ed,bar.querySelector('i'))
 }
 const resize=kb.querySelector('.resize');if(resize)action(resize,'resize')
 const pad=kb.querySelector('.pad');if(pad)action(pad,'pad')
 const sleep=kb.querySelector('.sleep');action(sleep,'sleep')
 if(!cfg.fn&&!tiny){bar.insertBefore(sleep,bar.lastElementChild);sleep.style.height='70%';kb.querySelector('.fn').remove();kb.style.setProperty('--h','calc((calc(98 * var(--unit,1vh)) - var(--bar) - var(--gap)*5)/'+(nine?6:5)+')')}
 kb.querySelectorAll('.key').forEach(e=>{
  let k=[...e.childNodes].filter(x=>x.nodeType===3).map(x=>x.textContent).join('').trim()
  if(e.classList.contains('mod')) k=({'⌘':'command','⌥':'option','⌃':'control'})[e.querySelector('strong').textContent]
  if(!k&&e.querySelector('svg'))k='地球'
  if(nine&&padLetters.includes(k))k='t'+(padLetters.indexOf(k)+1)
  action(e,k)
  if(k==='中/英'&&english){e.textContent='EN · 中';e.classList.add('enState')}
 })
 if(layer){
  while(bar.nextElementSibling)bar.nextElementSibling.remove()
  const panel=document.createElement('div');panel.className='panel';kb.append(panel)
  function row(ks){let r=document.createElement('div');r.className='row';panel.append(r);ks.forEach(k=>{let a=document.createElement('div');a.className='key'+(k.length>1?' util':'');a.textContent=k;action(a,k);r.append(a)})}
  if(layer==='编辑'){row(['全选','复制','粘贴']);row(['剪切','撤销','重做']);row(['←','↑','↓','→'])}
  else if(layer==='123'){['123+⌫','456-×','789÷=','*0#.↵'].forEach(s=>row([...s]))}
  else if(layer.startsWith('t'))row([...padLetters[+layer[1]-1]])
  else {let chars=[...lines[['中文符号','英文符号','更多'].indexOf(layer)]]
   while(chars.length)row(chars.splice(0,6))}
  row(['返回','中文符号','英文符号','更多','123','⌫'])
  if(resize)kb.append(resize)
 }else candidates()
 if(cfg.mode===1){
  kb.classList.add('edge')
  const handle=document.createElement('div');handle.className='heightGrip'+(cfg.top?' lower':'');action(handle,'height');handle.title='拖动调整高度';kb.append(handle)
 }
 if(cfg.mode>=4){
  const style=cfg.padStyle||0
  function button(title,to){
   const a=document.createElement('button');a.className='padBtn';a.textContent=title;action(a,'pad'+to);return a
  }
  if(style===2){
   kb.classList.add('solo')
   const close=bar.lastElementChild
   bar.replaceChildren(button('显示键盘',1),button('仅键盘',0),pin,document.createElement('i'),close)
  }else{
   const b=button(style?'收起触摸板':'触摸板',style?0:1)
   bar.insertBefore(b,bar.lastElementChild)
   if(style)kb.classList.add('combo')
  }
  if(style){
   const a=document.createElement('div');a.className='pad floatpad';action(a,'pad');a.textContent='触摸板';kb.append(a)
   if(style===1){
    const b=button('仅触摸板',2);b.style.cssText='position:absolute;right:3%;top:69%;font-size:min(2.6vw,15px)';kb.append(b)
   }
  }
 }
 paint()
}
function emit(k,text=false,extra=[]){
 send(text?'text':'key',{k,mods:[...Object.keys(mods),...extra]})
 for(const m in mods)if(mods[m]===1)delete mods[m]
 paint()
}
function pick(idx){
 if(!choices[idx])return
 let [w,p,n]=choices[idx];emit(w,true);digits=digits.slice(n);resetPage();candidates()
}
function languageResult(zh,ok){
 const tip=document.createElement('div');tip.className='langTip'
 tip.textContent=ok?(zh?'中文输入源':'英文输入源'):(zh?'请在系统键盘设置添加简体拼音':'请在系统键盘设置添加 ABC')
 document.body.append(tip);setTimeout(()=>tip.remove(),ok?1200:3000)
}
function cancelTouches(){
 for(const p of contacts.values()){clearTimeout(p.timer);clearInterval(p.loop);p.e.classList.remove('pressed')}
 contacts.clear();send('padCancel')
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
 if(/^pad[012]$/.test(k))return send('padStyle',{style:+k.at(-1)})
 if(k in modes)return send('mode',{mode:modes[k]})
 if(['hide','lock','avoid'].includes(k))return send(k)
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
 if(['编辑','符号','123','中文符号','英文符号','更多','返回'].includes(k)){layer=k==='符号'?'中文符号':k==='返回'?'':k;render();return}
 if(layer.startsWith('t')&&/^[A-Z]$/.test(k)){layer='';emit(k);render();return}
 if(/^t[1-9]$/.test(k)){
  if(k==='t1'){if(digits)pick(offset);else emit("'",true);return}

  if(digits.length<26)digits+=k[1];resetPage();candidates();return
 }
 if(k==='重输'){digits='';offset=0;candidates();return}
 if(k==='expand'){expanded=!expanded;offset=0;historyPages=[];candidates();return}
 if(k==='pyMore'){pyStart+=(innerWidth<700?3:6);if(pyStart>=pyList.length)pyStart=0;candidates();return}
 if(k==='allPy'||/^py[0-9]+$/.test(k)){filterPy=k==='allPy'?'':pyList[+k.slice(2)];offset=0;historyPages=[];candidates();return}
 if(k==='next'){if(pageEnd<choices.length){historyPages.push(offset);offset=pageEnd;candidates()}return}
 if(k==='prev'){offset=historyPages.pop()||0;candidates();return}
 if(k.startsWith('pick'))return pick(+k.slice(4))
 if(digits&&k==='⌫'){digits=digits.slice(0,-1);resetPage();candidates();return}
 if(digits&&['空格','↵'].includes(k)){pick(offset);return}
 const edit={复制:'C',粘贴:'V',剪切:'X',撤销:'Z',重做:'Z',全选:'A'}
 if(k in edit)return emit(edit[k],false,k==='重做'?['command','⇧']:['command'])
 if(layer&&layer!=='编辑'&&k!=='⌫'&&k!=='↵')return emit(k,true)
 if(english&&/^[A-Z]$/.test(k)&&!mods.command&&!mods.option&&!mods.control)
  return emit(!!mods['⇧']!==!!mods['⇪']?k:k.toLowerCase(),true)
 emit(k,'，。？！*#'.includes(k))
}
function touch(id,phase,x,y,time){
 let e=document.elementFromPoint(x,y)?.closest('[data-k]'),k=e?.dataset.k,p=contacts.get(id)
 if(phase==='down'){
  if(contacts.has(id))cancelTouches()
  if(!k)return
  p={k,e,x,y,sx:x,sy:y,swipe:!!e.closest('.wordStrip,.wordGrid'),h:innerHeight,start:time,travel:0};contacts.set(id,p);if(k!=='swipe'&&k!=='pad'&&k!=='height')e.classList.add('pressed')
  if(k==='sleep')p.timer=setTimeout(()=>{if(p.travel<10&&contacts.get(id)===p)send('sleep')},1000)
  if(['⌫','←','→','↑','↓'].includes(k)){tap(k);p.repeat=true;p.timer=setTimeout(()=>p.loop=setInterval(()=>tap(k),75),410)}
  if(modKeys.includes(k)){tap(k);p.repeat=true}
  if(k==='pad')send('pad',{phase,id,x,y})
  return
 }
 if(!p)return
 let dx=x-p.x,dy=y-p.y;p.travel+=Math.hypot(dx,dy)
 if(p.k==='pad')send('pad',{phase,id,x,y})
 if(phase==='move'){
  if(p.k==='height'){
   send('height',{height:cfg.top?y+(p.h-p.y):innerHeight-y+p.y});return
  }
  if(['drag','resize'].includes(p.k)&&cfg.mode>=4){send(p.k,{dx,dy});if(p.k==='drag')return}
  p.x=x;p.y=y
  if((k!==p.k||p.travel>10)&&p.k==='sleep'){clearTimeout(p.timer);p.e.classList.remove('pressed')}
  return
 }
 contacts.delete(id);clearTimeout(p.timer);clearInterval(p.loop);p.e.classList.remove('pressed')
 if(phase==='up'&&p.swipe&&Math.abs(x-p.sx)>32&&Math.abs(x-p.sx)>1.5*Math.abs(y-p.sy)){tap(x<p.sx?'next':'prev');return}
 if(phase==='up'&&!p.repeat&&k===p.k&&!['drag','resize','height','pad','sleep'].includes(k))tap(k)
}
window.addEventListener('resize',()=>{if(digits&&!layer){offset=0;historyPages=[];candidates()}})
window.addEventListener('blur',cancelTouches)
render();send('ready')
