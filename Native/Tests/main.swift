import Foundation
let tutor=try Tutor(url:URL(fileURLWithPath:"Resources/Tutor.json"))
let book=try Book.load(URL(fileURLWithPath:"Resources/Personal.json"))
let raw=try Book.load(URL(fileURLWithPath:CommandLine.arguments[1]))
let texts=raw.chapters.flatMap{$0.paragraphs.map(\.en)}
var at=0
for page in book.chapters {
 for p in page.paragraphs {
   guard let match=texts[at...].firstIndex(of:p.en) else {preconditionFailure("Paragraph missing after \(at)")}
   at=match+1
 }
}
let pages=raw.chapters.map(tutor.annotate)
print("EPUB sections",pages.count,"matched paragraphs",book.chapters.flatMap(\.paragraphs).count,"grammar",pages.flatMap{$0.grammar ?? []}.count,"words",pages.flatMap(\.paragraphs).flatMap{$0.words ?? []}.count)
precondition(book.chapters.count==243 && raw.cover != nil && book.importedDigest==raw.textDigest)
precondition(book.chapters.flatMap{$0.grammar ?? []}.count==123)
