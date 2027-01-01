const $=s=>document.querySelector(s), dialog=$('dialog'), panel=$('#panel')
const esc=s=>s.replaceAll('&','&amp;').replaceAll('<','&lt;').replaceAll('>','&gt;')
const icon=s=>'<i data-lucide="'+s+'"></i>', icons=()=>lucide.createIcons()
const state=JSON.parse(localStorage.leaf||'{"id":"sample","mode":1,"size":21,"pos":{},"marks":[],"saved":[]}')
let tab="words",tips=[]
let study=false,opened=localStorage.leafPanel!=='off' && innerWidth>850
let books=[],db,b,c,index,key,words=[],timer
function save(){localStorage.leaf=JSON.stringify(state)}
function popup(title,body){
 panel.innerHTML='<h2>'+esc(title)+'</h2>'+body
 icons();dialog.showModal();dialog.scrollTop=0
}
function line(label,fn){return '<button class="line" onclick="'+fn+'">'+label+'</button>'}
function display(){
 document.body.classList.toggle('dark',!!state.dark)
 document.body.style.setProperty('--size',state.size+'px')
}
function render(){
 clearTimeout(timer);dialog.close();display()
 b=books.find(x=>x.id===state.id)||books[0];state.id=b.id
 index=state.pos[b.id]?.chapter||0;c=b.chapters[index];key=b.id+'-'+index
 words=[]
 study=b.format==='leaf-study'
 if(study){
  c=structuredClone(c);enrich(c);tips=lessons(c)
  for(const p of c.paragraphs)p.words=p.words.filter(([t])=>!state.known?.includes(t.toLowerCase()))
  if(!tips.length)tab='words'
 }
 document.body.classList.toggle('study',study)
 document.body.classList.remove('panelOpen')
 $('#book').innerHTML=icon('book-open')+'<span>'+esc(b.title)+'</span>'+icon('chevron-down')
 $('#modes').innerHTML=study?'':['English','Bilingual','ไทย'].map((m,i)=>'<button aria-pressed="'+(i===state.mode)+'" onclick="state.mode='+i+';render()">'+m+'</button>').join('')
 $('#mark').innerHTML=icon('bookmark')
 $('#mark').setAttribute('aria-pressed',state.marks.includes(key))
 $('#mark').setAttribute('aria-label',study?'Bookmark page':'Bookmark chapter')
 $('#heading').innerHTML=study?'<span>Chapter '+c.number+' · Page '+c.page+' of '+c.total+'</span><h1>'+esc(c.title)+'</h1>':'<span>Chapter '+(index+1)+' of '+b.chapters.length+'</span><h1>'+esc(c.title)+'</h1>'
 const article=$('article')
 article.className=study?'single':state.mode===1?'both':'single'
 function pair(en,th,labels=false){
 if(study)return labels?'':'<div class="pair">'+en+'</div>'
 return '<div class="pair '+(labels?'labels':'')+'">'+(state.mode!==2?en:'')+(state.mode!==0?th:'')+'</div>'
 }
 article.innerHTML=pair('<span>English</span>','<span>ภาษาไทย</span>',true)+c.paragraphs.map((p,pi)=>{
 let ranges=[]
 for(const [term,meaning] of [...(p.words||[])].sort((a,b)=>p.en.toLowerCase().indexOf(a[0].toLowerCase())-p.en.toLowerCase().indexOf(b[0].toLowerCase()))){
 const start=study?p.en.indexOf(term):p.en.toLowerCase().indexOf(term.toLowerCase()),end=start+term.length
 if(start<0||ranges.some(r=>r.start<end&&r.end>start)) continue
 const id=words.push({source:b.title,bookId:b.id,page:index+1,term,meaning,en:p.en,th:p.th||''})-1
 ranges.push({start,end,id})
 }
 let cursor=0,html=''
 for(const r of ranges.sort((a,b)=>a.start-b.start)){
 html+=esc(p.en.slice(cursor,r.start))+'<button class="word" onclick="showWord('+r.id+')">'+esc(p.en.slice(r.start,r.end))+'</button>'
 cursor=r.end
 }
 return (study&&p.note===true?'<small>Edition note</small>':'')+pair('<p>'+html+esc(p.en.slice(cursor))+'</p>','<p lang="th">'+esc(p.th||'')+'</p>')
 }).join('')
 $('footer').innerHTML='<button onclick="go(index-1)" '+(!index?'disabled':'')+'>'+icon('arrow-left')+' Previous</button><button onclick="chapters()">'+(index+1)+' / '+b.chapters.length+'</button>'+(index+1<b.chapters.length?'<button onclick="go(index+1)">Next '+icon('arrow-right')+'</button>':'<button onclick="library()">Library '+icon('library')+'</button>')
 if(study)drawPanel()
 if(study)document.querySelectorAll('article p').forEach((el,i)=>{
  const n=tips.findIndex(t=>t.i===i)
  if(n>=0)el.insertAdjacentHTML('afterend','<button title="Explain grammar" class="hint" onclick="grammar('+n+')">'+icon('message-circle-question')+esc(tips[n].title)+'</button>')
 })
 icons();save()
}
function go(i){reading();state.pos[state.id]={chapter:i,y:0};render();scrollTo(0,0)}
function selectBook(i){if(innerWidth<=850)opened=false;reading();state.id=books[i].id;render();scrollTo(0,state.pos[state.id]?.y||0)}
function bookmark(){state.marks=state.marks.includes(key)?state.marks.filter(k=>k!==key):[...state.marks,key];render()}
function chapters(){if(study)return contents();popup(b.title,b.chapters.map((x,i)=>line((state.marks.includes(b.id+'-'+i)?icon('bookmark'):'')+(i+1)+'. '+esc(x.title)+(i===index?icon('check'):''),'go('+i+')')).join(''))}
function settings(){popup('Reading settings','<div class="row"><button onclick="size(-1)">A−</button><span id="size">'+state.size+' px</span><button onclick="size(1)">A+</button></div>'+line(icon('moon')+'Switch light / dark','state.dark=!state.dark;display();save()'))}
function size(n){state.size=Math.max(16,Math.min(32,state.size+n));$('#size').textContent=state.size+' px';display();save()}
function detail(w){
 let i=state.saved.findIndex(x=>x.term===w.term&&x.en===w.en)
 popup(w.term,'<p lang="th">'+esc(w.meaning)+'</p><p>'+esc(w.en)+'</p><p lang="th">'+esc(w.th)+'</p><button class="primary" id="toggle">'+(i<0?'Save word':'Remove saved word')+'</button>')
 if(window.speechSynthesis){
 panel.insertAdjacentHTML('beforeend','<button id="listen">Listen</button>')
 $('#listen').onclick=()=>speak(w.term)
 }
 $('#toggle').onclick=()=>{if(i<0)state.saved.push(w);else state.saved.splice(i,1);save();dialog.close();if(study&&!isHome())drawPanel()}
}
function imports(){
 popup('Import a book','<p>Open an English EPUB or a LinguaReader JSON file. EPUBs are read as text on this device. Illustrations, fixed layouts and DRM are unsupported.</p><a href="sample.json" download>Download sample JSON</a><br><input type="file" accept=".epub,.json" aria-label="Book file"><div role="alert"></div>')
 $('input[type=file]').onchange=async e=>{
 const file=e.target.files[0];if(!file)return
 try{
 $('[role=alert]').textContent='Reading book…'
 const data=/\.epub$/i.test(file.name)?await readEpub(file):JSON.parse(await file.text()),str=x=>typeof x==='string'&&x.trim(),list=x=>Array.isArray(x)&&x.length
 if(!str(data.title)||!list(data.chapters)||!data.chapters.every(ch=>str(ch.title)&&(data.format!=='leaf-study'||[ch.number,ch.page,ch.total].every(n=>Number.isInteger(n)&&n>0))&&list(ch.paragraphs)&&ch.paragraphs.every(p=>str(p.en)&&(str(p.th)||data.format==='leaf-study'&&p.th===undefined)&&(p.words===undefined||Array.isArray(p.words)&&p.words.every(w=>Array.isArray(w)&&w.length===2&&w.every(str)&&(data.format==='leaf-study'?p.en.includes(w[0]):p.en.toLowerCase().includes(w[0].toLowerCase())))))))throw Error()
 data.id=crypto.randomUUID()
 const tx=db.transaction('books','readwrite')
 tx.oncomplete=()=>{books.push(data);selectBook(books.length-1)}
 tx.onabort=()=>$('[role=alert]').textContent='Storage failed. Check available space.'
 tx.objectStore('books').add(data)
 }catch(err){$('[role=alert]').textContent=/\.epub$/i.test(file.name)?err.message:'Check the sample format. Use a study file or paired English and Thai paragraphs. Vocabulary must match the English.'}
 }
}
dialog.onclick=e=>{if(e.target===dialog)dialog.close()}
const req=indexedDB.open('lingualeaf',1)
req.onupgradeneeded=()=>req.result.createObjectStore('books',{keyPath:'id'})
req.onsuccess=async()=>{
 db=req.result
 const sample=await (await fetch('sample.json')).json()
 const studyFile=await fetch('study.json').then(r=>r.json()).catch(()=>null)
 const all=db.transaction('books').objectStore('books').getAll()
 all.onsuccess=()=>{books=[{...sample,id:'sample'},...all.result]
 if(studyFile){
  books.unshift({...studyFile,id:'hp1'})
  if(!state.studyStarted){state.id='hp1';state.studyStarted=true}
 }
 render()
 if(location.hash==='#read')reading()
 else {document.body.classList.remove('panelOpen');buildHome()}
 document.fonts.ready.then(()=>{if(!isHome())scrollTo(0,state.pos[b.id]?.y||0)
 addEventListener('scroll',()=>{if(isHome())return;clearTimeout(timer);timer=setTimeout(()=>{if(isHome())return;state.pos[b.id]={chapter:index,y:scrollY};save()},140)})})}
}

function contents(){
 let html=''
 b.chapters.forEach((x,i)=>{
  if(x.page===1)html+=line(x.number+'. '+esc(x.title),'go('+i+')')
  if(state.marks.includes(b.id+'-'+i)||i===index)
   html+=line(icon(i===index?'book-open':'bookmark')+'Page '+x.page+(i===index?' · Reading now':''),'go('+i+')')
 })
 popup('Chapters',html)
}
function showWord(id){
 document.body.classList.remove('quiet');if(!study)return detail(words[id]);tab='words'
 opened=true;localStorage.leafPanel='on';drawPanel()
 const card=$('#entry'+id)
 card.classList.add('selected')
 $('#guide').scrollTop=card.offsetTop-65
 card.focus({preventScroll:true})
}
function togglePanel(){
 opened=!opened
 localStorage.leafPanel=opened?'on':'off'
 drawPanel()
}
function example(w){
 const at=w.en.indexOf(w.term),l=w.en.slice(0,at).trimEnd().split(/\s+/),r=w.en.slice(at+w.term.length).split(/\s+/)
 return (l.length>6?'…':'')+esc(l.slice(-6).join(' '))+(at&&/\s/.test(w.en[at-1])?' ':'')+'<b>'+esc(w.term)+'</b>'+esc(r.slice(0,8).join(' '))+(r.length>8?'…':'')
}
function drawPanel(){
 document.body.classList.toggle('panelOpen',opened)
 $('#modes').innerHTML='<button aria-expanded="'+opened+'" onclick="togglePanel()">'+icon('panel-right')+'B1 guide'+'</button>'
 const guide=$('#guide')
 guide.innerHTML='<div class="guideHead"><button aria-pressed="'+(tab==='words')+'" onclick="wordTab();drawPanel()">Words '+words.length+'</button><button aria-pressed="'+(tab==='grammar')+'" onclick="grammarTab();drawPanel()">Grammar '+tips.length+'</button><button aria-label="Close guide" onclick="togglePanel()">'+icon('x')+'</button></div>'
 if(tab==='grammar'){
  guide.innerHTML+=tips.map((t,i)=>'<section tabindex="-1" id="tip'+i+'"><h3>'+esc(t.title)+'</h3><p class="quote">'+esc(t.en).replace(esc(t.term),'<b>'+esc(t.term)+'</b>')+'</p><div lang="th"><b>'+esc(t.hint)+'</b><br>'+esc(t.note)+'</div></section>').join('')||'<section>No matching grammar pattern here.</section>'
 }else guide.innerHTML+=words.map((w,i)=>{
 const saved=state.saved.some(x=>x.term===w.term&&x.en===w.en)
 return '<section tabindex="-1" id="entry'+i+'"><div class="term"><button onclick="detail(words['+i+'])">'+esc(w.term)+'</button><button title="Save for review" aria-label="Save '+esc(w.term).replaceAll('"','&quot;')+'" aria-pressed="'+saved+'" onclick="quickSave('+i+',this)">'+icon('bookmark')+'</button></div><div lang="th">'+esc(w.meaning)+'</div><div class="context">'+example(w)+'</div><button class="known" onclick="master(words['+i+'].term,true)">'+icon('check')+'I know this</button></section>'
 }).join('')
 if(tab==='words'&&!words.length)guide.innerHTML+='<section>No new words matched. Select text in the book to add your own.</section>'
 guide.scrollTop=0
 icons()
}
function quickSave(i,button){
 const w=words[i],at=state.saved.findIndex(x=>x.en===w.en&&x.term===w.term)
 if(at<0)state.saved.push(w);else state.saved.splice(at,1)
 button.setAttribute('aria-pressed',at<0)
 save()
}
$('#shade').onclick=togglePanel
let touch
document.addEventListener('touchstart',e=>touch=e.touches[0],{passive:true})
document.addEventListener('touchend',e=>{
 if(isHome()||!study||dialog.open||!touch||!getSelection().isCollapsed)return
 const end=e.changedTouches[0],dx=end.clientX-touch.clientX
 if(Math.abs(dx)>65&&Math.abs(dx)>2*Math.abs(end.clientY-touch.clientY)&&opened===(dx>0))togglePanel()
 touch=null
})
document.addEventListener('keydown',e=>{
 if(isHome()||!study||dialog.open)return
 if(e.key==='Escape'&&opened)togglePanel()
 if(e.key==='ArrowLeft'&&index>0)go(index-1)
 if(e.key==='ArrowRight'&&index<b.chapters.length-1)go(index+1)
})

function wordTab(){tab='words'}
function grammarTab(){tab='grammar'}
function grammar(n){document.body.classList.remove('quiet');
 opened=true;grammarTab();drawPanel()
 const el=$('#tip'+n)
 el.classList.add('selected')
 $('#guide').scrollTop=el.offsetTop-64
 el.focus({preventScroll:true})
}
const known=t=>state.known?.includes(t.toLowerCase())
function master(term,yes){
 const k=term.toLowerCase()
 state.known=(state.known||[]).filter(t=>t!==k)
 if(yes){
  state.known.push(k)
  const w=words.find(x=>x.term===term)
  if(w&&!state.saved.some(x=>x.term.toLowerCase()===k))state.saved.push(w)
 }
 const y=scrollY,offset=$('#guide').scrollTop
 render();scrollTo(0,y);$('#guide').scrollTop=offset
}
let filter='Learning',queue=[]
function vocab(){
 popup('Word bank','<input id="query" type="search" placeholder="Search English or Thai" aria-label="Search words"><div class="row" id="filters"></div><div id="results"></div>')
 $('#query').oninput=bankRows
 bankRows()
}
function bankRows(){
 const q=$('#query').value.toLowerCase().trim()
 const items=filter==='Known'?(state.known||[]).map(t=>state.saved.find(w=>w.term.toLowerCase()===t)||{term:t,meaning:glossary.get(t)||''}):state.saved.filter(w=>!known(w.term))
 $('#filters').innerHTML=['Learning','Known'].map(f=>'<button aria-pressed="'+(filter===f)+'" onclick="filter=this.textContent;bankRows()">'+f+'</button>').join('')
 queue=items.filter(w=>(w.term+' '+w.meaning).toLowerCase().includes(q))
 $('#results').innerHTML=(queue.length&&filter==='Learning'?'<button class="primary" onclick="review(0)">Review saved words</button>':'')+
 (queue.map((w,i)=>'<div class="bankrow"><button onclick="bankDetail('+i+')"><b>'+esc(w.term)+'</b><span lang="th">'+esc(w.meaning)+'</span></button><button onclick="changeStatus('+i+')">'+(filter==='Known'?'Relearn':'Got it')+'</button></div>').join('')||
 '<p>'+(q?'No matching words.':filter==='Known'?'Words you know will stop appearing as hints.':'Save a word with the bookmark in the guide, or select a phrase in the book.')+'</p>')
}
function changeStatus(i){
 const w=queue[i]
 if(filter==='Known'&&w.en&&!state.saved.includes(w))state.saved.push(w)
 master(w.term,filter!=='Known');vocab()
}
function bankDetail(i){
 const w=queue[i]
 if(!w.en)return changeStatus(i)
 detail(w)
 if(w.source)panel.insertAdjacentHTML('beforeend','<p><small>'+esc(w.source)+' · '+w.page+'</small></p>')
 const j=books.findIndex(book=>book.id===w.bookId)
 if(j>=0&&books[j].chapters[w.page-1]){
  panel.insertAdjacentHTML('beforeend','<button id="jump">Read in context →</button>')
  $('#jump').onclick=()=>{
   state.id=w.bookId;go(w.page-1)
   const row=Array.from(document.querySelectorAll('article p')).find(p=>p.textContent===w.en)
   if(row){row.scrollIntoView({block:'center'});row.classList.add('selected')}
  }
 }
}
function review(i){
 const w=queue[i]
 if(!w)return vocab()
 popup(w.term,'<small>'+(i+1)+' / '+queue.length+'</small><p>'+example(w)+'</p><details><summary>Reveal meaning</summary><p lang="th">'+esc(w.meaning)+'</p><div class="row"><button onclick="review('+(i+1)+')">Keep learning</button><button class="primary" onclick="master(queue['+i+'].term,true);review('+(i+1)+')">I know this</button></div></details>')
}
const add=document.createElement('button')
add.id='addSelection';add.className='primary';add.textContent='Add to word bank'
document.body.append(add)
let selection
document.addEventListener('selectionchange',()=>{
 const sel=getSelection(),term=sel.toString().trim()
 const el=sel.anchorNode?.parentElement?.closest('article p:not([lang=th])')
 add.style.display='none'
 if(!el||dialog.open||!term||term.length>100||!el.contains(sel.focusNode))return
 selection={term,en:el.textContent,source:b.title,bookId:b.id,page:index+1,th:''}
 add.style.display='flex'
})
add.onmousedown=e=>e.preventDefault()
add.onclick=()=>{
 const w=selection
 add.style.display='none'
 popup(w.term,'<p>'+esc(w.en)+'</p><label>Thai meaning or note<input id="meaning" maxlength="240" placeholder="เพิ่มคำแปลหรือบันทึก"></label><button class="primary" id="addNote">Save word</button>')
 $('#meaning').value=glossary.get(w.term.toLowerCase())||''
 $('#addNote').onclick=()=>{
  w.meaning=$('#meaning').value.trim()||'ยังไม่ได้เพิ่มคำแปล'
  const i=state.saved.findIndex(x=>x.en===w.en&&x.term===w.term)
  if(i<0)state.saved.push(w);else state.saved[i]=w
  master(w.term,false)
 }
}