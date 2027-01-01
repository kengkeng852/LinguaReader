import SwiftUI

@main struct Companions {
    @MainActor static func main() async throws {
        let fm = FileManager.default
        let folder = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? fm.removeItem(at:folder) }
        let shelf = Shelf(storage:folder)
        let text = "The wizard was about to leave."
        let example = Page(title:"Test",paragraphs:[Paragraph(en:text)])
        let plainBook = Book(title:"Test",chapters:[example,example,example])
        shelf.books.append(Volume(id:"test",book:plainBook))
        shelf.open("test")
        precondition(!shelf.visibleCards.isEmpty && shelf.page?.grammar?.isEmpty == false)
        let lesson = Lesson(i:0,title:"Test",hint:"Test",note:"Test",en:text,term:"about to")
        let sparse = StudyFile(version:1,notes:[
            .init(paragraph:1,words:[["wizard","พ่อมด"]]),
            .init(paragraph:2,grammar:[lesson])
        ])
        shelf.books[0].book = try sparse.applying(to:plainBook)
        shelf.open("test")
        precondition(shelf.visibleCards.count == 1 && shelf.page?.grammar?.isEmpty == true)
        shelf.turn(1)
        precondition(shelf.visibleCards.isEmpty && shelf.page?.grammar?.first?.title == "Test")
        shelf.turn(1)
        precondition(shelf.visibleCards.isEmpty && shelf.page?.grammar?.isEmpty == true)
        shelf.books.removeAll()
        print("Built-in, vocabulary-only, grammar-only and empty companion pages passed")
        let input = URL(fileURLWithPath:CommandLine.arguments[1])
        let epub = folder.appendingPathComponent("Book.epub")
        let companion = folder.appendingPathComponent("Book.study.json")
        let original = try Data(contentsOf:input)
        try original.write(to:epub)
        try fm.copyItem(at:URL(fileURLWithPath:CommandLine.arguments[2]),to:companion)
        let count = shelf.books.count
        shelf.load([companion,epub])
        while shelf.busy { try await Task.sleep(nanoseconds:10_000_000) }
        precondition(shelf.error == nil, shelf.error ?? "")
        precondition(shelf.books.count == count+1 && shelf.current?.book.hasStudy == true)
        let id = shelf.journal.recent
        let book = shelf.current!.book
        let grammar = book.chapters.flatMap { $0.grammar ?? [] }
        let words = book.chapters.flatMap(\.paragraphs).flatMap { $0.words ?? [] }
        print(grammar.count,"grammar",words.count,"words")
        precondition(!words.isEmpty && !grammar.isEmpty)
        shelf.open(id,at:2)
        shelf.mark()
        let card = Card(term:"test",meaning:"ทดสอบ",paragraph:"test",source:id,page:2)
        shelf.toggle(card)
        var study = try StudyFile.read(companion)
        study.notes = [.init(paragraph:1,words:[[book.chapters[0].paragraphs[0].en,"ทดสอบ"]])]
        study.textSHA256 = nil
        try JSONEncoder().encode(study).write(to:companion)
        let updated = Shelf(storage:folder)
        updated.load(companion)
        while updated.busy { try await Task.sleep(nanoseconds:10_000_000) }
        precondition(updated.error == nil && updated.journal.recent == id)
        let restored = Shelf(storage:folder)
        precondition(restored.place.page == 2 && restored.place.marks == [2] && restored.saved(card))
        precondition(restored.current!.book.chapters[0].paragraphs[0].words?[0][1] == "ทดสอบ")
        precondition(restored.current!.book.chapters.flatMap { $0.grammar ?? [] }.isEmpty)
        let stored = folder.appendingPathComponent(id+".leaf")
        let before = try Data(contentsOf:stored)
        for problem in ["hash","paragraph","words"] {
            var bad = study
            if problem == "hash" { bad.textSHA256 = "wrong" }
            if problem == "paragraph" { bad.notes[0].paragraph = Int.max }
            if problem == "words" { bad.notes[0].words = [["missingMeaning"]] }
            try JSONEncoder().encode(bad).write(to:companion)
            var batch = BookImport(restored.books)
            do { try batch.run([companion],folder:folder); fatalError("Accepted "+problem) }
            catch is ReadingError {}
            let after = try Data(contentsOf:stored)
            precondition(before == after)
        }
        var plain = BookImport([])
        try plain.run([epub],folder:folder)
        precondition(plain.volumes[0].book.hasStudy == nil)
        let freshID = plain.volumes[0].id
        try JSONEncoder().encode(study).write(to:companion)
        try plain.run([companion],folder:folder)
        try plain.run([epub],folder:folder)
        precondition(plain.volumes.count == 1 && plain.volumes[0].id == freshID && plain.volumes[0].book.hasStudy == true)
        if CommandLine.arguments.count > 3 {
            let batchFolder = URL(fileURLWithPath:CommandLine.arguments[3])
            let urls = try fm.contentsOfDirectory(at:batchFolder,includingPropertiesForKeys:nil)
            var many = BookImport([])
            try many.run(urls.shuffled(),folder:folder)
            precondition(many.volumes.count == 50)
            for v in many.volumes {
                precondition(v.book.hasStudy == true && v.book.chapters[0].paragraphs[0].words?.first?.last == v.book.sourceName)
            }
            print("50 shuffled book/companion pairs passed")
        }
        let data = try Data(contentsOf:epub)
        precondition(data == original)
        print("Pairing, later attachment, replacement, progress, bookmarks, saved words, rejection and EPUB preservation passed")
    }
}
