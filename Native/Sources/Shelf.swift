import SwiftUI
import AVFoundation

struct Card: Codable, Identifiable {
    var term: String
    var meaning: String
    var paragraph: String
    var source: String
    var page: Int
    var anchor: TextAnchor?
    var id: String { term.lowercased()+"|"+meaning }
}
struct Volume: Identifiable {
    static let bundled = ["Personal","Personal2","Personal3"]
    let id:String
    var book:Book
    var title:String { book.title }
    var cover:Image? {
        guard let data=book.cover else {return nil}
        #if os(macOS)
        return NSImage(data:data).map { Image(nsImage:$0) }
        #else
        return UIImage(data:data).map { Image(uiImage:$0) }
        #endif
    }
}
struct TextAnchor: Codable, Equatable {
    var row: Int
    var offset: Int
}
struct Spot: Codable {
    var offset: Int?
    var anchors: [Int:TextAnchor]?
    var page=0
    var row=0
    var marks=Set<Int>()
    var finished=false
}
struct Journal: Codable {
    var spots=[String:Spot]()
    var cards=[Card]()
    var known=Set<String>()
    var recent="Personal"
    var typeSize=20.0
    var paper=0
    var hints=true
    var sans=false
}

@MainActor final class Shelf: ObservableObject {
    @Published var journal=Journal()
    @Published var books=[Volume]()
    private(set) var importRevision = 0
    @Published var page:Page?
    @Published var error:String?
    @Published var busy=false
    @Published var reading=false
    @Published var tab=0
    private var tutor:Tutor?
    let folder:URL
    private let speech=AVSpeechSynthesizer()
    var current:Volume? { books.first{$0.id==journal.recent} ?? books.first }
    func spot(_ id:String)->Spot {journal.spots[id] ?? Spot()}
    var place:Spot { spot(journal.recent) }
    private var journalURL:URL { folder.appendingPathComponent("journal.json") }

    init(storage:URL?=nil) {
        folder=storage ?? FileManager.default.urls(for:.applicationSupportDirectory,in:.userDomainMask)[0].appendingPathComponent("LinguaLeaf")
        let dir = folder
        if storage != nil {
            restore(Self.readLibrary(dir))
        } else {
            starting = true
            Task {
                let result = await Task.detached(priority:.userInitiated) { Self.readLibrary(dir) }.value
                restore(result)
                starting = false
                load(pendingURLs)
                pendingURLs = []
            }
        }
    }

    @Published private(set) var starting = false
    private var pendingURLs = [URL]()
    private struct Snapshot {
        var books = [Volume]()
        var journal = Journal()
        var tutor: Tutor?
        var error: String?
    }
    private func restore(_ snapshot:Snapshot) {
        books = snapshot.books
        tutor = snapshot.tutor
        journal = snapshot.journal
        error = snapshot.error
        if let book=current { journal.recent=book.id }
    }
    private nonisolated static func readLibrary(_ folder:URL) -> Snapshot {
        let journalURL = folder.appendingPathComponent("journal.json")
        var result = Snapshot()
        do {
            try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
            if FileManager.default.fileExists(atPath:journalURL.path) {
                result.journal=try JSONDecoder().decode(Journal.self,from:Data(contentsOf:journalURL))
            }
            if let url=Bundle.main.url(forResource:"Tutor",withExtension:"json"){result.tutor=try Tutor(url:url)}
            for name in Volume.bundled + ["Sample"] {
                if let url=Bundle.main.url(forResource:name,withExtension:"json") {
                    result.books.append(Volume(id:name,book:try Book.load(url)))
                }
            }
            for url in try FileManager.default.contentsOfDirectory(at:folder,includingPropertiesForKeys:nil) where url.pathExtension=="leaf" {
                if let book=try? Book.load(url){result.books.append(Volume(id:url.deletingPathExtension().lastPathComponent,book:book))}
            }
            for id in Volume.bundled.reversed() {
                guard let seed=result.books.first(where:{$0.id==id}),let hash=seed.book.importedDigest,
                      var saved=result.books.last(where:{$0.book.importedDigest==hash}) else {continue}
                // Only upgrade a saved copy of the exact previous bundled edition.
                // Retain its library ID so bookmarks and saved words still resolve.
                if let previous = seed.book.previousStudyDigest,
                   saved.book.previousStudyDigest != previous,
                   saved.book.hasStudy == true,
                   (try? saved.book.annotatedDigest()) == previous {
                    saved.book.chapters = seed.book.chapters
                    saved.book.previousStudyDigest = previous
                }
                result.books.removeAll { $0.book.importedDigest==hash }
                result.books.insert(saved,at:0)
                if result.journal.recent==id { result.journal.recent=saved.id }
            }
        } catch { result.error=error.localizedDescription }
        return result
    }

    private let saves = DispatchQueue(label:"LinguaReader.progress",qos:.utility)
    private var pendingSave: Task<Void,Never>?
    private func scheduleProgressSave() {
        pendingSave?.cancel()
        let snapshot = journal
        let url = journalURL
        pendingSave = Task { [weak self] in
            do { try await Task.sleep(nanoseconds:300_000_000) } catch { return }
            guard !Task.isCancelled else { return }
            self?.saves.async {
                do { try JSONEncoder().encode(snapshot).write(to:url,options:.atomic) }
                catch { Task { @MainActor [weak self] in self?.error = error.localizedDescription } }
            }
        }
    }
    func persist(){
        guard !starting else { return }
        pendingSave?.cancel()
        saves.sync {}
        do { try JSONEncoder().encode(journal).write(to:journalURL,options:.atomic) }
        catch {self.error=error.localizedDescription}
    }
    func load(_ url:URL) { load([url]) }
    func load(_ urls:[URL]) {
        if starting { pendingURLs.append(contentsOf:urls); return }
        guard !busy, !urls.isEmpty else { return }
        busy = true
        let initial = books
        let directory = folder
        Task {
            defer { busy = false }
            do {
                let result = try await Task.detached(priority:.userInitiated) {
                    var batch = BookImport(initial)
                    try batch.run(urls,folder:directory)
                    return batch
                }.value
                importRevision += 1
                books = result.volumes
                if result.changed.count == 1, let id = result.changed.first { open(id) }
                else if reading { open(journal.recent) }
            } catch { self.error = error.localizedDescription }
        }
    }
    func remove(_ id:String){
        guard UUID(uuidString:id) != nil else {return}
        do{
            try FileManager.default.removeItem(at:folder.appendingPathComponent(id+".leaf"))
            books.removeAll{$0.id==id}
            journal.spots[id]=nil
            if journal.recent==id {journal.recent=books.first?.id ?? "Sample";page=nil}
            persist()
        }catch{self.error=error.localizedDescription}
    }
    func open(_ id:String,at n:Int?=nil, row:Int?=nil,offset:Int?=nil){
        guard let v=books.first(where:{$0.id==id}) else{return}
        var s=spot(id)
        s.page=min(max(n ?? s.page,0),v.book.chapters.count-1)
        let raw=v.book.chapters[s.page]
        if n != nil || row != nil { s.offset = offset }
        s.row=min(max(0,row ?? (n==nil ? s.row : 0)),raw.paragraphs.count-1)
        journal.recent=id
        journal.spots[id]=s
        page = annotated(v, at:s.page)
        reading=true
        scheduleProgressSave()
    }
    func annotated(_ volume:Volume, at index:Int) -> Page {
        let raw = volume.book.chapters[index]
        return volume.book.hasStudy == true ? raw : (tutor?.annotate(raw) ?? raw)
    }
    func turn(_ delta:Int){
        let n=place.page+delta
        guard current?.book.chapters.indices.contains(n)==true else{return}
        open(journal.recent,at:n)
    }
    func record(_ row:Int){
        guard reading, row != place.row, page?.paragraphs.indices.contains(row)==true else{return}
        journal.spots[journal.recent,default:Spot()].row=row
        journal.spots[journal.recent,default:Spot()].offset=nil
        scheduleProgressSave()
    }
    func mark(){
        var s=place
        if !s.marks.insert(s.page).inserted {
            s.marks.remove(s.page)
            s.anchors?[s.page] = nil
        } else {
            if s.anchors == nil { s.anchors = [:] }
            s.anchors?[s.page] = TextAnchor(row:s.row, offset:s.offset ?? 0)
        }
        journal.spots[journal.recent]=s;persist()
    }
    func finish(){
        journal.spots[journal.recent,default:Spot()].finished=true
        reading=false;tab=0;persist()
    }
    func saved(_ card:Card)->Bool {journal.cards.contains{$0.id==card.id}}
    func toggle(_ card:Card){
        if saved(card){journal.cards.removeAll{$0.id==card.id};journal.known.remove(card.id)}
        else{journal.cards.insert(card,at:0)}
        persist()
    }
    func learn(_ card:Card,known:Bool){
        if !saved(card){journal.cards.insert(card,at:0)}
        if known{journal.known.insert(card.id)}else{journal.known.remove(card.id)}
        persist()
    }
    func cards(_ paragraph:Paragraph)->[Card]{
        (paragraph.words ?? []).map{Card(term:$0[0],meaning:$0[1],paragraph:paragraph.en,source:journal.recent,page:place.page)}
    }
    var visibleCards:[Card]{
        (page?.paragraphs ?? []).flatMap{cards($0)}.filter{!journal.known.contains($0.id)}
    }
    func pronounce(_ text:String){
        speech.stopSpeaking(at:.immediate)
        let phrase=AVSpeechUtterance(string:text)
        phrase.voice=AVSpeechSynthesisVoice(language:"en-US")
        phrase.rate=0.43
        speech.speak(phrase)
    }
}

struct BookImport {
    var volumes: [Volume]
    var changed = [String]()
    private var fingerprints = [String:String]()
    init(_ volumes:[Volume]) { self.volumes = volumes }

    private mutating func digest(_ index:Int) -> String {
        let volume = volumes[index]
        if let known = volume.book.importedDigest ?? fingerprints[volume.id] { return known }
        let value = volume.book.textDigest
        fingerprints[volume.id] = value
        return value
    }

    private mutating func include(_ url:URL) throws -> String {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        let filename = url.lastPathComponent
        let imports = volumes.indices.filter { UUID(uuidString:volumes[$0].id) != nil || Volume.bundled.contains(volumes[$0].id) }
        if filename.lowercased().hasSuffix(".study.json") {
            let name = String(filename.dropLast(".study.json".count))
            let study = try StudyFile.read(url)
            var candidates = imports.filter { volumes[$0].book.sourceName?.lowercased() == name.lowercased() }
            if let hash = study.textSHA256?.lowercased() {
                // Older imports did not retain filenames. Only match these by exact text.
                if candidates.isEmpty {
                    candidates = imports.filter { volumes[$0].book.sourceName != nil || isLegacyEPUB(volumes[$0].book) }
                }
                candidates = candidates.filter { digest($0) == hash }
                if candidates.isEmpty {
                    throw ReadingError("No matching edition. Import \(name).epub and check its text fingerprint.")
                }
            }
            guard candidates.count == 1, let i = candidates.first else {
                throw ReadingError(candidates.isEmpty ? "Import \(name).epub first or select both files together." : "Several books match. Use a companion with a unique text fingerprint.")
            }
            var book = try study.applying(to:volumes[i].book)
            if book.sourceName == nil { book.sourceName = name }
            volumes[i].book = book
            return volumes[i].id
        }

        var book = try Book.load(url)
        book.sourceName = nil
        book.hasStudy = nil
        book.importedDigest = nil
        if url.pathExtension.lowercased() == "epub" {
            let name = url.deletingPathExtension().lastPathComponent
            book.sourceName = name
            let hash = book.textDigest
            book.importedDigest = hash
            for i in imports where volumes[i].book.sourceName != nil || isLegacyEPUB(volumes[i].book) {
                if digest(i) == hash {
                    if let cover=book.cover { volumes[i].book.cover=cover }
                    volumes[i].book.importedDigest = hash
                    volumes[i].book.sourceName = name
                    return volumes[i].id
                }
            }
        }
        let id = UUID().uuidString
        volumes.append(Volume(id:id,book:book))
        return id
    }

    private func isLegacyEPUB(_ book:Book) -> Bool {
        book.chapters.allSatisfy { page in
            (page.grammar ?? []).isEmpty && page.paragraphs.allSatisfy { $0.th == nil && ($0.words ?? []).isEmpty }
        }
    }

    mutating func run(_ urls:[URL], folder:URL) throws {
        let companions = urls.filter { $0.lastPathComponent.lowercased().hasSuffix(".study.json") }
        let books = urls.filter { !$0.lastPathComponent.lowercased().hasSuffix(".study.json") }
        var attached = Set<String>()
        for url in books + companions {
            do {
                let id = try include(url)
                if url.lastPathComponent.lowercased().hasSuffix(".study.json"), !attached.insert(id).inserted {
                    throw ReadingError("Select only one study file per book.")
                }
                if !changed.contains(id) { changed.append(id) }
            } catch {
                throw ReadingError("\(url.lastPathComponent)\n\(error.localizedDescription)")
            }
        }
        // Validate the entire selection before replacing any stored edition.
        for volume in volumes where changed.contains(volume.id) {
            let path = folder.appendingPathComponent(volume.id+".leaf")
            try JSONEncoder().encode(volume.book).write(to:path,options:.atomic)
        }
    }
}
