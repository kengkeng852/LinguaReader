import fs from 'node:fs'
import vm from 'node:vm'
const {dictionary,rules}=vm.runInNewContext(fs.readFileSync('../web/tutor.js','utf8')+';({dictionary,rules})')
const data={dictionary,rules:rules.map(([re,...rest])=>[re.source,...rest])}
fs.writeFileSync('Resources/Tutor.json',JSON.stringify(data))
fs.copyFileSync('../web/sample.json','Resources/Sample.json')
// Personal.json is prepared separately from the compact EPUB and its companion.
fs.copyFileSync('Vendor/LICENSE','Resources/ZIPFoundation.txt')
