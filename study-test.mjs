import {chromium} from 'playwright-core'
import assert from 'node:assert/strict'
const browser=await chromium.launch({channel:'chrome'})
try{
const p=await browser.newPage({hasTouch:true})
p.on('pageerror',console.log)
p.setDefaultTimeout(4000)
await p.goto('http://127.0.0.1:48731/#read')
await p.waitForSelector('.term')
await p.evaluate(()=>document.fonts.ready)
await p.screenshot({path:'/tmp/ll.png'})
await p.click('.term button:last-child')
await p.click('button[aria-label="Close guide"]')
await p.click('.word')
assert(await p.isVisible('.selected'))
await p.keyboard.press('ArrowRight')
await p.reload()
await p.waitForSelector('.term')
assert.match(await p.innerText('#heading'),/Page 2 /)
await p.setViewportSize({width:375,height:750})
const swipe=async(a,b)=>p.evaluate(([a,b])=>{
for(const [event,x] of [['touchstart',a],['touchend',b]]){
let t=new Touch({identifier:1,target:document,clientX:x,clientY:300})
document.dispatchEvent(new TouchEvent(event,{touches:[t],changedTouches:[t]}))}
},[a,b])
await swipe(100,300)
assert(!await p.isVisible('#guide'))
await swipe(320,90)
assert(await p.isVisible('#guide'))
await swipe(100,300)
await p.click('.back');await p.click('.homeTop button')
await p.setInputFiles('input[type=file]','web/study.json')
await p.waitForSelector('dialog',{state:'hidden'})
console.log(await p.evaluate(()=>{
let total=0
for(let i=0;i<b.chapters.length;i++){
 go(i)
 if(words.length<c.paragraphs.flatMap(p=>p.words).length||!tips.length||document.querySelectorAll('.word').length!==words.length||document.documentElement.scrollWidth>375)throw Error(JSON.stringify([i,words.length,c.paragraphs.flatMap(p=>p.words).length,tips.length,document.documentElement.scrollWidth,document.querySelectorAll('.word').length]))
 total+=words.length
}
return total
}))
}finally{await browser.close()}
