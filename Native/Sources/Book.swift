import Foundation
import CryptoKit
import ImageIO
#if EXTERNAL_ZIP
import ZIPFoundation
#endif

struct ReadingError: LocalizedError {
    var errorDescription: String?
    init(_ text: String) { errorDescription = text }
}

struct Book: Codable {
    var title: String
    var chapters: [Page]
    var sourceName: String?
    var hasStudy: Bool?
    var importedDigest: String?
    var cover: Data?
    var previousStudyDigest: String?

    // Compare the full annotated pages, including grammar and any custom translations.
    func annotatedDigest() throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        let data = try encoder.encode(chapters)
        return SHA256.hash(data:data).map {String(format:"%02x",$0)}.joined()
    }
    func validated() throws -> Self {
        guard !title.isEmpty, !chapters.isEmpty, chapters.allSatisfy({ page in
            !page.paragraphs.isEmpty && page.paragraphs.allSatisfy { p in
                !p.en.isEmpty && (p.words ?? []).allSatisfy { $0.count == 2 && !$0[0].isEmpty && p.en.contains($0[0]) }
            }
        }) else { throw ReadingError("This file needs a title, readable paragraphs and matching English / Thai word pairs.") }
        return self
    }
    static func load(_ url: URL) throws -> Book {
        if url.pathExtension.lowercased() == "epub" { return try EPUB.open(url).validated() }
        let data = try Data(contentsOf: url, options: .mappedIfSafe)
        guard data.count <= 48_000_000 else { throw ReadingError("Choose a smaller study file.") }
        return try JSONDecoder().decode(Book.self, from: data).validated()
    }
}
struct Page: Codable {
    var title: String
    var number: Int?
    var page: Int?
    var total: Int?
    var paragraphs: [Paragraph]
    var grammar: [Lesson]?
}
struct Paragraph: Codable {
    var en: String
    var th: String?
    var words: [[String]]?
    var note: Bool?
}
struct Lesson: Codable {
    var i: Int
    var title: String
    var hint: String
    var note: String
    var en: String
    var term: String
}

struct Tutor {
    struct DataSet: Decodable { var dictionary: [[String]]; var rules: [[String]] }
    let patterns: [(NSRegularExpression, [String])]
    let glossary: [(NSRegularExpression, String)]
    init(url: URL) throws {
        let data = try JSONDecoder().decode(DataSet.self, from: Data(contentsOf: url))
        patterns = try data.rules.map { (try NSRegularExpression(pattern:$0[0], options:.caseInsensitive),$0) }
        glossary = try data.dictionary.map {
            let pattern = "\\b" + NSRegularExpression.escapedPattern(for:$0[0]) + "\\b"
            return (try NSRegularExpression(pattern:pattern, options:.caseInsensitive),$0[1])
        }
    }
    func annotate(_ original: Page) -> Page {
        var page = original
        let paragraphs = original.paragraphs
        let text = paragraphs.map(\.en).joined(separator:"\n")
        let all = NSRange(text.startIndex...,in:text)
        if paragraphs.allSatisfy({ ($0.words ?? []).isEmpty }) {
            var count = 0
            for (re,meaning) in glossary {
                guard count < 10 else { break }
                guard let match=re.firstMatch(in:text,range:all),
                      let range=Range(match.range,in:text) else { continue }
                let i = text[..<range.lowerBound].filter { $0 == "\n" }.count
                guard paragraphs.indices.contains(i) else { continue }
                let term = String(text[range])
                var words=page.paragraphs[i].words ?? []
                guard words.count < 4, !words.contains(where: { $0[0].contains(term) || term.contains($0[0]) }) else { continue }
                words.append([term,meaning])
                page.paragraphs[i].words=words
                count += 1
            }
        }
        if (original.grammar ?? []).isEmpty {
            var notes=[Lesson]()
            for (re,rule) in patterns {
                guard notes.count < 3 else { break }
                for (i,p) in paragraphs.enumerated() where p.note != true {
                    guard let m=re.firstMatch(in:p.en,range:NSRange(p.en.startIndex...,in:p.en)),
                          let range=Range(m.range,in:p.en) else { continue }
                    let sentence=p.en.rangeOfSentence(containing:range)
                    notes.append(Lesson(i:i,title:rule[1],hint:rule[2],note:rule[3],en:sentence,term:String(p.en[range])))
                    break
                }
            }
            page.grammar=notes
        }
        return page
    }
}

extension String {
    func rangeOfSentence(containing r: Range<String.Index>) -> String {
        var sentence=self
        enumerateSubstrings(in:startIndex..., options:.bySentences) { part,span,_,stop in
            if span.contains(r.lowerBound) { sentence=part ?? self; stop=true }
        }
        return sentence
    }
}

// Only parse local archive entries. Do not expand arbitrary paths or execute EPUB content.
private final class Markup: NSObject, XMLParserDelegate {
    var manifest=[String:String](), spine=[String](), rows=[String](), package="", title="", heading=""
    var imagePath:String?, coverID:String?, images=[String:String]()
    var skip=0, buffer="", capture=""
    static let blocks:Set<String>=["p","h1","h2","h3","h4","h5","h6","li","blockquote","figure","section","div","tr","td","pre","aside","body"]
    static let ignored:Set<String>=["style","nav","head","script","iframe","svg","audio","video"]
    init(_ data:Data) throws {
        super.init()
        guard let string=String(data:data,encoding:.utf8), !string.contains("<!ENTITY") else { throw ReadingError("Unsupported EPUB encoding or entities.") }
        let parser=XMLParser(data:Data(string.replacingOccurrences(of:"&nbsp;",with:" ").utf8))
        parser.shouldProcessNamespaces=true
        parser.shouldResolveExternalEntities=false
        parser.delegate=self
        guard parser.parse() else { throw ReadingError("Unable to read this EPUB. Choose a DRM-free book with valid XHTML.") }
    }
    func flush() {
        let s=buffer.replacingOccurrences(of:"\u{200B}",with:"").split(whereSeparator:{$0.isWhitespace}).joined(separator:" ")
        if !s.isEmpty { rows.append(s) }
        buffer=""
    }
    func parser(_ parser:XMLParser,didStartElement name:String,namespaceURI:String?,qualifiedName:String?,attributes a:[String:String]) {
        if name=="item", let id=a["id"], let href=a["href"], a["media-type"]?.hasPrefix("image/")==true {
            images[id]=href
            if a["properties"]?.contains("cover-image")==true {coverID=id}
        }
        if name=="meta",a["name"]=="cover" {coverID=a["content"]}
        if imagePath==nil, name=="img" || name=="image" {imagePath=a["src"] ?? a["xlink:href"] ?? a["href"]}
        if skip>0 || Self.ignored.contains(name) || a["hidden"] != nil { skip+=1; return }
        if name=="rootfile" && package.isEmpty { package=a["full-path"] ?? "" }
        if name=="item",let id=a["id"],let href=a["href"],a["media-type"]?.contains("html")==true,
           !(a["properties"] ?? "").split(separator:" ").contains("nav") { manifest[id]=href }
        if name=="itemref",a["linear"] != "no",let id=a["idref"] { spine.append(id) }
        if Self.blocks.contains(name) { flush() }
        if name=="br" { buffer+=" " }
        if name=="title" && title.isEmpty { capture="title" }
        if (["h1","h2"].contains(name) || a["role"]=="heading") && heading.isEmpty { capture=name }
    }
    func parser(_ parser:XMLParser,foundCharacters s:String) {
        guard skip==0 else {return}
        buffer+=s
        if capture=="title" { title+=s } else if !capture.isEmpty { heading+=s }
    }
    func parser(_ parser:XMLParser,foundCDATA data:Data) { self.parser(parser,foundCharacters:String(decoding:data,as:UTF8.self)) }
    func parser(_ parser:XMLParser,didEndElement name:String,namespaceURI:String?,qualifiedName:String?) {
        if skip>0 { skip-=1; return }
        if capture==name { capture="" }
        if Self.blocks.contains(name) { flush() }
    }
}
enum EPUB {
    static func open(_ url:URL) throws -> Book {
        let archive=try Archive(url:url,accessMode:.read)
        var budget=48_000_000
        func read(_ path:String) throws -> Markup {
            guard let entry=archive[path], entry.type == .file, entry.uncompressedSize <= budget else {
                throw ReadingError("Missing or oversized EPUB component.")
            }
            var bytes=Data()
            let crc=try archive.extract(entry) { chunk in
                budget-=chunk.count
                guard budget>=0 else { throw ReadingError("This EPUB exceeds the text size limit.") }
                bytes.append(chunk)
            }
            guard crc==entry.checksum else { throw ReadingError("Damaged EPUB data.") }
            return try Markup(bytes)
        }
        let path=try read("META-INF/container.xml").package
        let package=try read(path)
        func thumbnail(_ ref:String?, relativeTo base:String) -> Data? {
            guard let ref, !ref.contains(":"), let decoded=ref.components(separatedBy:"#")[0].removingPercentEncoding else {return nil}
            let file=URL(fileURLWithPath:"/"+base).deletingLastPathComponent().appendingPathComponent(decoded).standardized.path
            guard let entry=archive[String(file.dropFirst())],entry.type == .file,entry.uncompressedSize <= 12_000_000 else {return nil}
            var data=Data()
            let crc=try? archive.extract(entry) { chunk in
                guard data.count+chunk.count <= 12_000_000 else {throw ReadingError("Cover too large")}
                data.append(chunk)
            }
            let opts=[kCGImageSourceCreateThumbnailFromImageAlways:true,kCGImageSourceCreateThumbnailWithTransform:true,kCGImageSourceThumbnailMaxPixelSize:480] as CFDictionary
            let output=NSMutableData()
            guard crc==entry.checksum,let src=CGImageSourceCreateWithData(data as CFData,nil),
                  let img=CGImageSourceCreateThumbnailAtIndex(src,0,opts),
                  let dst=CGImageDestinationCreateWithData(output,"public.jpeg" as CFString,1,nil) else {return nil}
            CGImageDestinationAddImage(dst,img,nil)
            return CGImageDestinationFinalize(dst) ? output as Data : nil
        }
        var cover:Data?
        var pages=[Page](),number=0
        for id in package.spine {
            guard let href=package.manifest[id], !href.contains(".wdgt/") else { continue }
            let file=href.components(separatedBy:"#")[0].removingPercentEncoding ?? href
            let name=URL(fileURLWithPath:"/"+path).deletingLastPathComponent().appendingPathComponent(file).standardized.path
            let doc=try read(String(name.dropFirst()))
            if pages.isEmpty && cover==nil {cover=thumbnail(doc.imagePath,relativeTo:String(name.dropFirst()))}
            guard !doc.rows.isEmpty else {continue}
            number+=1
            let title=doc.heading.isEmpty ? "Section \(number)" : doc.heading
            var parts=[[Paragraph]](),size=0
            for row in doc.rows {
                if parts.isEmpty || size>=340 { parts.append([]);size=0 }
                size+=row.split(separator:" ").count
                parts[parts.count-1].append(Paragraph(en:row))
            }
            for (n,part) in parts.enumerated() {
                pages.append(Page(title:title,number:number,page:n+1,total:parts.count,paragraphs:part))
            }
        }
        if pages.isEmpty {throw ReadingError("No readable EPUB text. Image-only books and DRM are unsupported.")}
        return Book(title:package.title.isEmpty ? url.deletingPathExtension().lastPathComponent : package.title, chapters:pages, cover:cover ?? thumbnail(package.images[package.coverID ?? ""],relativeTo:path))
    }
}

extension Book {
    // Independent of pagination, filename and ZIP metadata.
    var textDigest: String {
        let text = chapters.flatMap { $0.paragraphs.map(\.en) }.joined(separator: "\n")
        return SHA256.hash(data: Data(text.utf8)).map { String(format:"%02x",$0) }.joined()
    }
}

struct StudyFile: Codable {
    struct Entry: Codable {
        var paragraph: Int
        var words: [[String]]?
        var grammar: [Lesson]?
    }
    var version: Int
    var textSHA256: String?
    var notes: [Entry]

    static func read(_ url: URL) throws -> StudyFile {
        let data = try Data(contentsOf:url,options:.mappedIfSafe)
        guard data.count <= 48_000_000,
              let study = try? JSONDecoder().decode(Self.self, from:data),
              study.version == 1, !study.notes.isEmpty else {
            throw ReadingError("Expected a version 1 study companion with paragraph notes.")
        }
        return study
    }

    func applying(to original: Book) throws -> Book {
        if let hash = textSHA256, hash.lowercased() != original.textDigest {
            throw ReadingError("The text fingerprint differs. Choose the companion for this edition.")
        }
        var book = original
        var pending = [Int:Entry]()
        for entry in notes {
            guard pending.updateValue(entry,forKey:entry.paragraph) == nil else {
                throw ReadingError("Combine notes for paragraph \(entry.paragraph) into one entry.")
            }
        }
        var number = 0
        for i in book.chapters.indices {
            var page = book.chapters[i]
            page.grammar = []
            for j in page.paragraphs.indices {
                number += 1
                page.paragraphs[j].words = nil
                guard let entry = pending.removeValue(forKey:number) else { continue }
                let text = page.paragraphs[j].en
                let words = entry.words ?? []
                let grammar = entry.grammar ?? []
                guard (!words.isEmpty || !grammar.isEmpty),
                      words.allSatisfy({ $0.count == 2 && !$0[0].isEmpty && !$0[1].isEmpty && text.contains($0[0]) }),
                      grammar.allSatisfy({ !$0.title.isEmpty && !$0.note.isEmpty && !$0.term.isEmpty && $0.en.contains($0.term) && text.contains($0.en) }) else {
                    throw ReadingError("Check the study notes against paragraph \(number). The original notes were kept.")
                }
                page.paragraphs[j].words = words
                for var lesson in grammar {
                    lesson.i = j
                    page.grammar?.append(lesson)
                }
            }
            book.chapters[i] = page
        }
        guard pending.isEmpty else { throw ReadingError("A study paragraph is outside this book. Check the edition.") }
        book.hasStudy = true
        return book
    }
}
