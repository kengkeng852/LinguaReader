const home=document.querySelector('#home')
const isHome=()=>document.body.classList.contains('home')
const fraction=(book)=>Math.min(100,Math.max(1,Math.round(((state.pos[book.id]?.chapter||0)+1)/book.chapters.length*100)))
function library(){
 if(!books.length)return
 if(!isHome()&&b){clearTimeout(timer);state.pos[b.id]={chapter:index,y:scrollY};save()}
 document.body.classList.add('home')
 document.body.classList.remove('quiet','panelOpen')
 dialog.close()
 history.replaceState(null,'',location.pathname)
 buildHome()
 scrollTo(0,0)
}
function buildHome(){
 const i=books.findIndex(v=>v.id===state.id),book=books[i],n=state.pos[book.id]?.chapter||0
 const page=book.chapters[n]
 
 home.innerHTML=`
 <div class="homeTop"><h1>Library</h1><button class="primary" onclick="imports()">${icon('plus')} Import book</button></div>
 <section class="night ${book.id==='sample'?'sea':''}">
 <img src="night.svg" alt="">
 <div class="feature"><span>${icon('book-open')} ${n||state.pos[book.id]?.y?'Continue reading':'Ready to read'}</span>
 <h2>${esc(book.title)}</h2>
 <div class="subtitle">Chapter ${page.number||n+1}　·　${esc(page.title)}</div>
 <div class="resume"><button onclick="selectBook(${i})">${n||state.pos[book.id]?.y?'Continue':'Read book'} ${icon('arrow-right')}</button>
 <span>Page ${n+1} of ${book.chapters.length}</span></div></div></section>
 <div class="stackHead"><h2>My books</h2><label>${icon('search')}<input id="findBook" type="search" aria-label="Find a book" placeholder="Search"></label></div>
 <div id="titles"></div>
 <div class="footnote">${icon('hard-drive')} Stored in this browser on this device</div>`
 $('#findBook').oninput=bookRows
 bookRows()
}
function bookRows(){
 const q=$('#findBook').value.trim().toLowerCase()
 $('#titles').innerHTML=books.map((v,i)=>{
 if(!v.title.toLowerCase().includes(q))return ''
 const pos=state.pos[v.id]?.chapter||0
 const page=v.chapters[pos]
 return `<div class="bookrow"><button onclick="selectBook(${i})" class="openBook">
 <span class="jacket ${v.id==='sample'?'sea':''}">${v.id==='sample'?$('#scene').innerHTML:'<img src="night.svg" alt="">'}</span>
 <span class="description"><b>${esc(v.title)}</b><small>${v.format==='leaf-study'?'English · Thai study guide':'English · Thai parallel text'}</small></span>
 <span class="meter"><span>Page ${pos+1} / ${v.chapters.length}</span><progress max="100" value="${fraction(v)}"></progress></span>
 ${icon('chevron-right')}</button>${!['sample','hp1'].includes(v.id)?'<button aria-label="Remove book" onclick="removeBook('+i+')">'+icon('trash-2')+'</button>':''}</div>`
 }).join('')||'<p>No matching books</p>'
 icons()
}
function removeBook(i){
 const book=books[i]
 if(!book||['hp1','sample'].includes(book.id))return
 popup('Remove book?', '<p>'+esc(book.title)+'</p>Saved words will stay in your bank.<div class="row"><button onclick="dialog.close()">Cancel</button><button class="primary" id="confirm">Remove book</button></div>')
 $('#confirm').onclick=()=>{
 const tx=db.transaction('books','readwrite')
 tx.objectStore('books').delete(book.id)
 tx.oncomplete=()=>{
 books.splice(i,1);delete state.pos[book.id];state.marks=state.marks.filter(k=>!k.startsWith(book.id+'-'))
 if(state.id===book.id)state.id=books[0].id
 render();document.body.classList.remove('panelOpen');buildHome()
 }
 }
}
function homeReview(){
 filter='Learning'
 vocab()
 if(queue.length)review(0)
}
function speak(term){
 if(!window.speechSynthesis)return
 speechSynthesis.cancel()
 const msg=new SpeechSynthesisUtterance(term)
 msg.lang='en-US';msg.rate=.85;speechSynthesis.speak(msg)
}
function reading(){
 document.body.classList.remove('home','quiet')
 history.replaceState(null,'',location.pathname+'#read')
}
document.querySelector('article').addEventListener('click',e=>{
 if(e.target.closest('button')||!getSelection().isCollapsed)return
 document.body.classList.toggle('quiet')
})
matchMedia('(max-width:850px)').addEventListener('change',e=>{
 if(e.matches&&opened){opened=false;if(!isHome()&&study)drawPanel()}
})
