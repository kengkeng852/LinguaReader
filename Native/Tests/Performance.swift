import SwiftUI
@main struct Performance {
 @MainActor static func main() throws {
    let dir=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
    defer {try? FileManager.default.removeItem(at:dir)}
    let file=URL(fileURLWithPath:"Resources/Personal.json")
    for _ in 0..<50 { try FileManager.default.copyItem(at:file,to:dir.appendingPathComponent(UUID().uuidString+".leaf")) }
    let start=Date()
    let shelf=Shelf(storage:dir)
    print("50 books load ms",Date().timeIntervalSince(start)*1000)
    let book=shelf.books.last!
    shelf.journal.cards=(0..<2000).map {Card(term:"word\($0)",meaning:"ความหมาย",paragraph:String(repeating:"some text ",count:20),source:book.id,page:0)}
    var durations=[Double]()
    for i in 0..<60 {
      let t=Date()
      shelf.open(book.id,at:i)
      durations.append(Date().timeIntervalSince(t)*1000)
    }
    print("page ms median p95",durations.sorted()[30],durations.sorted()[56])
 }
}
