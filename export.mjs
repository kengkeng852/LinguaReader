import fs from 'node:fs'
import vm from 'node:vm'
const {enrich,lessons}=vm.runInNewContext(fs.readFileSync('web/tutor.js','utf8')+';({enrich,lessons})')
const book=JSON.parse(fs.readFileSync('web/study.json'))
for(const pg of book.chapters){
 enrich(pg)
 pg.grammar=lessons(pg)
}
console.log('Hints',book.chapters.flatMap(x=>x.paragraphs).flatMap(p=>p.words).length,'Grammar',book.chapters.flatMap(x=>x.grammar).length)
fs.writeFileSync('LinguaLeaf-B1.json',JSON.stringify(book))
