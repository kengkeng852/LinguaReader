// Read only the text spine. Never mount markup, scripts or URLs from a book.
async function readEpub(file){
 if(file.size>220*1024*1024)throw Error('This reader accepts EPUB files up to 220 MB.')
 let size=0
 const files=fflate.unzipSync(new Uint8Array(await file.arrayBuffer()),{filter:f=>{
  if(!/\.(?:x?html?|opf|xml)$/i.test(f.name))return false
  size+=f.originalSize
  if(size>48000000)throw Error('The text in this EPUB exceeds 48 MB.')
  return true
 }})
 const read=path=>{
  if(!Object.hasOwn(files,path))throw Error('Missing book component. Check that this is a complete EPUB.')
  const xml=new TextDecoder().decode(files[path]).replace(/&nbsp;/g,'&#160;')
  if(/<!ENTITY/i.test(xml))throw Error('Custom XML entities are unsupported.')
  const doc=new DOMParser().parseFromString(xml,'application/xml')
  if(doc.querySelector('parsererror'))throw Error('Unreadable EPUB markup. Use an unencrypted EPUB with valid XHTML.')
  return doc
 }
 const opf=read('META-INF/container.xml').querySelector('rootfile')?.getAttribute('full-path')
 const pkg=read(opf)
 const title=pkg.getElementsByTagNameNS('*','title')[0]?.textContent.trim()||file.name
 const manifest=new Map([...pkg.querySelectorAll('manifest item')].map(x=>[x.id,x]))
 const chapters=[]
 let number=0
 for(const ref of pkg.querySelectorAll('spine itemref')){
  if(ref.getAttribute('linear')==='no')continue
  const item=manifest.get(ref.getAttribute('idref'))
  if(!item)throw Error('The EPUB reading order is incomplete.')
  if(!/html/.test(item.getAttribute('media-type'))||item.getAttribute('properties')?.includes('nav'))continue
  const path=decodeURIComponent(new URL(item.getAttribute('href'),'https://local/'+opf).pathname.slice(1))
  if(path.includes('.wdgt/'))continue
  const body=read(path).querySelector('body')
  if(!body)continue
  body.querySelectorAll('script,style,nav,svg,object,iframe,[hidden]').forEach(x=>x.remove())
  body.querySelectorAll('br').forEach(x=>x.replaceWith(' '))
  const clean=s=>s.replace(/\u200b/g,'').replace(/\s+/g,' ').trim()
  const heading=clean(body.querySelector('h1,h2,[role=heading]')?.textContent||'')
  const rows=[]
  let buf=''
  function flush(){const s=clean(buf);if(s)rows.push(s);buf=''}
  function walk(el){
   if(el.nodeType===3){buf+=el.nodeValue;return}
   const block=/^(p|h[1-6]|div|section|aside|li|blockquote|tr|td|article|pre|figcaption)$/i.test(el.localName)
   if(block)flush()
   for(const child of el.childNodes)walk(child)
   if(block)flush()
  }
  walk(body);flush()
  if(!rows.length)continue
  number++
  if(rows[0]===heading&&rows.length>1)rows.shift()
  const chunks=[]
  let len=0
  for(const en of rows){
   if(!chunks.length||len>=370){chunks.push([]);len=0}
   chunks.at(-1).push({en,words:[]})
   len+=en.split(' ').length
  }
  chunks.forEach((paragraphs,i)=>chapters.push({title:heading||'Section '+number,number,page:i+1,total:chunks.length,paragraphs}))
 }
 if(!chapters.length)throw Error('No readable English text found. Image-only books and DRM are unsupported.')
 return {title,format:'leaf-study',chapters}
}
