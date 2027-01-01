import Foundation
@main struct MakeStudy {
    static func main() throws {
        let args = CommandLine.arguments
        let epub = try Book.load(URL(fileURLWithPath:args[1]))
        let prepared = try Book.load(URL(fileURLWithPath:args[2]))
        let texts = epub.chapters.flatMap { $0.paragraphs.map(\.en) }
        var cursor = 0
        var notes = [StudyFile.Entry]()
        for page in prepared.chapters {
            for (row,p) in page.paragraphs.enumerated() {
                guard let index = texts[cursor...].firstIndex(of:p.en) else {
                    throw ReadingError("Prepared text differs after paragraph \(cursor).")
                }
                cursor = index + 1
                let grammar = (page.grammar ?? []).filter { $0.i == row }
                if !grammar.isEmpty || !(p.words ?? []).isEmpty {
                    notes.append(.init(paragraph:cursor,words:p.words,grammar:grammar.isEmpty ? nil : grammar))
                }
            }
        }
        let study = StudyFile(version:1,textSHA256:epub.textDigest,notes:notes)
        _ = try study.applying(to:epub)
        try JSONEncoder().encode(study).write(to:URL(fileURLWithPath:args[3]),options:.atomic)
        print(notes.count,"annotated paragraphs",texts.count,"total")
    }
}
