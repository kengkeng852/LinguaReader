import {chromium,webkit} from 'playwright-core'
import assert from 'node:assert/strict'
for (let engine of [chromium,webkit]){
const browser=await engine.launch(engine===chromium?{channel:'chrome'}:{})
try{
const p=await browser.newPage({viewport:{width:1366,height:950}})
p.setDefaultTimeout(5000)
const errors=[]
p.on('pageerror',e=>errors.push(e.message))
await p.goto('http://127.0.0.1:48731/')
await p.waitForSelector('.resume button')
await p.evaluate(()=>document.fonts.ready)
await p.screenshot({path:'/tmp/'+engine.name()+'-shelf.png'})
for(const width of [320,375,393,430,768,1024]){
 await p.setViewportSize({width,height:844})
 assert(await p.evaluate(()=>document.documentElement.scrollWidth<=innerWidth),'overflow '+width)
}
await p.setViewportSize({width:393,height:844})
await p.screenshot({path:'/tmp/'+engine.name()+'-phone.png'})
await p.click('.resume button')
await p.click('.word')
await p.click('.selected .term button:last-child')
await p.click('[aria-label="Close guide"]')
await p.click('.hint')
await p.waitForSelector('.quote')
await p.click('[aria-label="Close guide"]')
await p.click('footer button:last-child')
await p.waitForSelector('#heading:has-text("Page 2")')
await p.click('.back')
await p.click('text=Word bank')
await p.waitForSelector('.bankrow')
await p.click('button[aria-label=Close]')
await p.reload()
await p.waitForSelector('.resume:has-text("Page 2")')
assert.deepEqual(errors,[])
console.log(engine.name(),'library, phone reader, grammar, cards and position passed')
}finally{await browser.close()}
}
