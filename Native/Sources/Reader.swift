import SwiftUI

enum PageSwipe {
    // Require horizontal intent even for a fast flick. Only the final direction
    // counts, so dragging back to the starting point cancels the turn.
    static func direction(distance: CGPoint, velocity: CGPoint) -> Int? {
        let travel = abs(distance.x)
        guard travel > 1.12 * abs(distance.y) else { return nil }
        let flick = abs(velocity.x) >= 240 &&
            abs(velocity.x) > abs(velocity.y) && velocity.x * distance.x > 0
        guard travel >= 24 || (travel >= 14 && flick) else { return nil }
        return distance.x < 0 ? 1 : -1
    }
}

enum Tool: Identifiable {
    case lookup(Card)
    case guide, contents, type, word(Card), grammar(Lesson), add(String)
    var id:String {
        switch self {
        case .word(let w):return "word"+w.id
        case .grammar(let g):return "grammar"+g.title
        case .lookup:return "lookup"
        case .add:return "add"
        case .type:return "type"
        case .contents:return "contents"
        case .guide:return "guide"
        }
    }
}
// Keep the controls in session state while resetting scroll and sheet state per page.
struct ReadingSession: View {
    @EnvironmentObject private var shelf: Shelf
    let page: Page
    let book: Volume
    @State private var minimal = false

    var body: some View {
        Reader(page: page, book: book, minimal: $minimal)
            #if os(macOS)
            .id(shelf.place.page)
            #endif
            #if os(iOS)
            .statusBarHidden(minimal)
            .persistentSystemOverlays(minimal ? .hidden : .automatic)
            #endif
    }
}

struct Reader:View {
    @EnvironmentObject private var shelf:Shelf
    let page:Page
    let book:Volume
    @State private var tool:Tool?
    @Binding var minimal: Bool
    @State private var row:Int?
    @State private var translation=false
    @State private var ready=false
    @ScaledMetric(relativeTo:.body) private var scale=1.0
    var notes:[Lesson]{page.grammar ?? []}
    #if os(iOS)
    @State private var layout: PaperLayout?
    @State private var alternate: PaperLayout?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pageMap: BookPageMap?
    @ScaledMetric(relativeTo:.caption) private var counterHeight: CGFloat = 26
    @State private var headerHeight: CGFloat = 52
    @State private var footerHeight: CGFloat = 58
    var chromeMotion: Animation { reduceMotion ? .linear(duration:0.12) : .smooth(duration:0.25) }
    func menuBar<Content:View>(_ content:Content, distance:CGFloat) -> some View {
        ZStack {
            if !minimal {
                content.transition(reduceMotion ? .opacity : .offset(y:distance).combined(with:.opacity))
            }
        }
        .animation(chromeMotion,value:minimal)
    }
    func layoutKey(_ size: CGSize) -> PaperLayout.Key {
        let pages = book.book.chapters
        var first = pos, last = pos
        if let number = page.number {
            while first > 0 && pages[first-1].number == number { first -= 1 }
            while last+1 < pages.count && pages[last+1].number == number { last += 1 }
        }
        return .init(first:first,last:last,width:min(680,floor(size.width-40)),height:floor(size.height-20),
                     fontSize:min(shelf.journal.typeSize*scale,max(12,size.height/2.5)),
                     sans:shelf.journal.sans,night:shelf.journal.paper==2,translation:translation,
                     hints:shelf.journal.hints,known:shelf.journal.known, revision:shelf.importRevision)
    }
    var currentIndex:Int { layout?.index(for:shelf.place) ?? 0 }
    var atStart:Bool { layout?.key.first == 0 && currentIndex == 0 }
    var atEnd:Bool {
        guard let layout else {return false}
        return layout.key.last == pageCount-1 && currentIndex == layout.screens.count-1
    }
    func turn(_ delta:Int) {
        guard let layout, !layout.screens.isEmpty, (layout.key.first...layout.key.last).contains(pos) else {return}
        let target = currentIndex + delta
        if layout.screens.indices.contains(target) {
            let anchor = layout.anchor(at:target)
            shelf.open(book.id,at:anchor.page,row:anchor.row,offset:anchor.offset)
        } else if delta > 0 && !atEnd {
            shelf.open(book.id,at:layout.key.last+1)
        } else if delta < 0 && !atStart {
            let previous = layout.key.first-1
            shelf.open(book.id,at:previous,row:book.book.chapters[previous].paragraphs.count-1,offset:Int.max)
        }
    }
    var progress:Double {
        guard let layout else {return 0}
        guard !layout.screens.isEmpty else {return 0}
        let fraction = Double(currentIndex+1)/Double(layout.screens.count)
        return (Double(layout.key.first)+Double(layout.key.last-layout.key.first+1)*fraction)/Double(pageCount)
    }
    #else
    var atStart:Bool {pos==0}
    var atEnd:Bool {pos+1==pageCount}
    func turn(_ delta:Int) { shelf.turn(delta) }
    var progress:Double {Double(pos+1)/Double(pageCount)}
    #endif
    var pos:Int{shelf.place.page}
    var pageCount:Int{book.book.chapters.count}
    var ink:Color{shelf.journal.paper==2 ? .white:Color.midnight}
    var accent:Color{shelf.journal.paper==2 ? .lilac:.iris}
    var background:Color{switch shelf.journal.paper { case 1:return .white;case 2:return .midnight;default:return .parchment }}
    var body:some View{
        VStack(spacing:0) {
        #if os(iOS)
        GeometryReader { geo in
            let topInset = minimal ? 0 : headerHeight
            let bottomInset = minimal ? counterHeight : footerHeight
            let available = CGSize(width:geo.size.width,height:geo.size.height-topInset-bottomInset)
            let key = layoutKey(available)
            if let layout, !layout.screens.isEmpty {
                let index = layout.index(for:shelf.place)
                let screen = layout.screens[index]
                PaperSurface(layout:layout,index:index,reduceMotion:reduceMotion, tap:{ hit, x in
                    if let hit, let card = layout.card(at:hit) { tool = .word(card) }
                    else if x < 0.30 { turn(-1) }
                    else if x > 0.70 { turn(1) }
                    else { minimal.toggle() }
                }, hold:{ card in
                    var selection = card
                    selection.source = book.id
                    if let row = card.anchor?.row, let pair = shelf.annotated(book,at:card.page).paragraphs[row].words?.first(where:{
                        $0[0].caseInsensitiveCompare(card.term) == .orderedSame
                    }) { selection.meaning = pair[1] }
                    tool = .lookup(selection)
                }, turn:turn)
                    .frame(width:geo.size.width,height:max(1,available.height))
                    .offset(y:topInset)
                    .animation(reduceMotion ? nil : chromeMotion,value:topInset)
                    .accessibilityElement(children:.ignore)
                    .accessibilityLabel(layout.text.substring(with:screen.range))
                    .accessibilityIdentifier("chapter-page-\(layout.key.first)-\(index)")
                    .accessibilityAction(named:"Next page"){turn(1)}
                    .accessibilityAction(named:"Previous page"){turn(-1)}
                    .accessibilityAction(named:"Toggle controls"){minimal.toggle()}
            }
            if minimal {
                let metrics = PageMetrics(key)
                Group {
                    if let pageMap, pageMap.metrics == metrics, let layout, layout.key == key,
                       let start = pageMap.starts[key.first] {
                        Text("Page \(start + currentIndex) of \(pageMap.total)")
                            .accessibilityIdentifier("book-page-counter")
                    } else {
                        Text("Counting pages…")
                    }
                }
                .font(.caption.monospacedDigit())
                .foregroundStyle(ink.opacity(0.70))
                .lineLimit(1).minimumScaleFactor(0.7)
                .frame(maxWidth:.infinity)
                .frame(height:counterHeight)
                .frame(maxHeight:.infinity,alignment:.bottom)
                .allowsHitTesting(false)
                .task(id:metrics) {
                    guard metrics.width > 0, metrics.height > 0, pageMap?.metrics != metrics else {return}
                    if let result = await BookPageMap.measure(book.book,metrics), !Task.isCancelled {
                        pageMap = result
                    }
                }
            }
            Color.clear.allowsHitTesting(false)
                .onChange(of:key,initial:true) { _, next in
                    guard next.width > 0, next.height > 0, layout?.key != next else {return}
                    let previous = layout
                    if let alternate, alternate.key == next { layout = alternate }
                    else { layout = PaperLayout(key:next,volume:book,shelf:shelf) }
                    self.alternate = previous?.key.first == next.first ? previous : nil
                }
        }
        .overlay(alignment:.top) {
            menuBar(top.onGeometryChange(for:CGFloat.self) { $0.size.height } action: { headerHeight = $0 },distance:-headerHeight)
        }
        .overlay(alignment:.bottom) {
            menuBar(bottom.onGeometryChange(for:CGFloat.self) { $0.size.height } action: { footerHeight = $0 },distance:footerHeight)
        }
        #else
        if !minimal {top}
        ScrollView {
            LazyVStack(alignment:.leading,spacing:20){
                ForEach(page.paragraphs.indices,id:\.self){i in
                    VStack(alignment:.leading,spacing:10){
                        paragraph(i)
                    }.frame(maxWidth:.infinity,alignment:.leading).id(i)
                }
            }.scrollTargetLayout().frame(maxWidth:680).padding(.horizontal,22).padding(.vertical,28)
        }
        .scrollPosition(id:$row,anchor:.top)
        .onAppear{if shelf.place.row>0 {row=shelf.place.row}; DispatchQueue.main.async {ready=true}}
        .onChange(of:row){_,v in if ready,let v, shelf.page?.page==page.page, shelf.page?.title==page.title {shelf.record(v)}}
        .simultaneousGesture(TapGesture().onEnded{ DispatchQueue.main.async { if tool==nil { minimal.toggle() } } })
        .simultaneousGesture(DragGesture(minimumDistance:40).onEnded{g in
            if abs(g.translation.width) >= 40 && abs(g.translation.width) > 1.5 * abs(g.translation.height) {shelf.turn(g.translation.width<0 ? 1:-1)}
        })
        if !minimal {bottom}
        #endif
        }
        .background(background.ignoresSafeArea()).foregroundStyle(ink).tint(accent)
        .sheet(item:$tool,onDismiss:{shelf.persist()}){ action in
            NavigationStack{
                sheet(action).toolbar{
                    ToolbarItem(placement:.confirmationAction){Button("Done"){ tool=nil }}
                }
                #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
                #endif
            }
            .presentationDetents([.medium,.large]).presentationDragIndicator(.visible)
            #if os(macOS)
            .frame(minWidth:355,minHeight:430)
            #endif
        }

    }
    var top:some View{
        HStack(spacing:2){
            Button{shelf.reading=false;shelf.tab=0;shelf.persist()}label:{symbol("chevron.left","Library")}
            Button{tool = .contents} label:{
                HStack{Text(book.title).font(.subheadline.weight(.medium)).lineLimit(1);Image(systemName:"chevron.down").font(.caption2)}
            }.frame(maxWidth:.infinity)
            Button{tool = .type}label:{Text("Aa").font(.system(.title3,design:.serif)).frame(width:44,height:44)}.accessibilityLabel("Appearance")
            Button{shelf.mark()}label:{symbol(shelf.place.marks.contains(pos) ? "bookmark.fill":"bookmark","Bookmark")}
        }.padding(.horizontal,6).padding(.vertical,4).background(background)
    }
    var bottom:some View{
        VStack(spacing:4){
            ProgressView(value:progress).tint(accent).accessibilityLabel("Book progress")
            HStack {
                Button{turn(-1)}label:{symbol("chevron.left","Previous page")}.disabled(atStart).opacity(atStart ? 0.25:1)
                Button{tool = .contents}label:{Text(progress,format:.percent.precision(.fractionLength(0))).font(.subheadline.monospacedDigit()).frame(minHeight:44)}
                Spacer()
                Button{tool = .guide}label:{
                    Label("Study",systemImage:"character.book.closed").font(.headline).padding(.horizontal,18).frame(height:44).background(accent,in:Capsule()).foregroundStyle(background)
                }
                Spacer()
                if !atEnd {
                    Button{turn(1)}label:{symbol("chevron.right","Next page")}
                }else{Button("Finish"){shelf.finish()}.frame(minHeight:44)}
            }.padding(.horizontal,12)
        }.padding(.bottom,4).background(background)
    }
    func symbol(_ name:String,_ label:String)->some View{
        Image(systemName:name).frame(width:44,height:44).contentShape(Rectangle()).accessibilityLabel(label)
    }
    func paragraph(_ i:Int)->some View{
        let p=page.paragraphs[i]
        let cards=shelf.cards(p)
        let fontSize=shelf.journal.typeSize*scale
        var text=AttributedString(p.en)
        if shelf.journal.hints {
            for (n,card) in cards.enumerated() where !shelf.journal.known.contains(card.id){
                guard let r=text.range(of:card.term) else{continue}
                text[r].link=URL(string:"leaf://term/\(n)")
                text[r].underlineStyle = .single
                text[r].foregroundColor=accent
            }
        }
        return VStack(alignment:.leading,spacing:9){
            if p.note==true {Text("Edition note").font(.caption).foregroundStyle(accent)}
            Text(text).font(.system(size:fontSize,design:shelf.journal.sans ? .default:.serif))
                .lineSpacing(fontSize*0.36).fixedSize(horizontal:false,vertical:true)
                .environment(\.openURL,OpenURLAction{url in
                    if let n=Int(url.lastPathComponent),cards.indices.contains(n){tool = .word(cards[n])}
                    return .handled
                })
                .contextMenu{
                    Button("Listen"){shelf.pronounce(p.en)}
                    Button("Add a word"){tool = .add(p.en)}
                }
            if translation,let th=p.th {Text(th).font(.system(size:fontSize*0.92)).lineSpacing(6).foregroundStyle(accent).textSelection(.enabled)}
            if shelf.journal.hints,let g=notes.first(where:{$0.i==i}){
                Button{tool = .grammar(g)}label:{Label(g.title,systemImage:"text.bubble").font(.footnote.weight(.medium)).foregroundStyle(accent).padding(.vertical,7)}.opacity(minimal ? 0:1).allowsHitTesting(!minimal)
            }
        }
    }
    @ViewBuilder func sheet(_ action:Tool)->some View {
        switch action {
        case .contents: Contents(book:book)
        case .type:
            Form{
                Picker("Paper",selection:$shelf.journal.paper){
                    Text("Ivory").tag(0);Text("White").tag(1);Text("Night").tag(2)
                }.pickerStyle(.segmented)
                Stepper("Type size  \(Int(shelf.journal.typeSize))",value:$shelf.journal.typeSize,in:16...32)
                Toggle("Sans serif",isOn:$shelf.journal.sans)
                Toggle("Show study hints",isOn:$shelf.journal.hints)
                if page.paragraphs.contains(where:{$0.th != nil}){Toggle("Show Thai paragraphs",isOn:$translation)}
                Text("Tap the center for controls. Tap the left or right side, or swipe, to turn pages. Tap an underlined word for its meaning. Hold a word to look it up, or keep holding and drag across a phrase. Release to translate, listen or save.").font(.footnote).foregroundStyle(.secondary)
            }.formStyle(.grouped).navigationTitle("Reading preferences")
        case .word(let w): ScrollView { WordCard(card:w).padding(22) }.navigationTitle("In context")
        case .grammar(let g): ScrollView{LessonView(note:g).padding(22)}.navigationTitle("Grammar")
        case .lookup(let card):
            #if os(iOS)
            LookupSheet(selection:card)
            #else
            AddCard(paragraph:card.paragraph)
            #endif
        case .add(let s): AddCard(paragraph:s)
        case .guide:
            #if os(iOS)
            if let layout, !layout.screens.isEmpty {
                ReadingGuide(notes:layout.screens[currentIndex].lessons,candidates:layout.screens[currentIndex].cards)
            }
            #else
            ReadingGuide(notes:notes,candidates:shelf.visibleCards)
            #endif
        }
    }
}

struct ReadingGuide: View {
    @EnvironmentObject private var shelf: Shelf
    @State private var showingGrammar = false
    let notes: [Lesson]
    let candidates: [Card]
    var body: some View {
        let cards = candidates.filter { !shelf.journal.known.contains($0.id) }
        VStack {
            Picker("Study", selection: $showingGrammar) {
                Text("Words · \(cards.count)").tag(false)
                Text("Grammar · \(notes.count)").tag(true)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal)
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if showingGrammar {
                        if notes.isEmpty { Text("No matching grammar notes on this page.") }
                        ForEach(notes.indices, id: \.self) { i in
                            LessonView(note: notes[i])
                            Divider()
                        }
                    } else {
                        if cards.isEmpty { Text("No more hints here. Hold any paragraph to add a word.") }
                        ForEach(Array(cards.enumerated()), id: \.offset) { _, card in
                            WordCard(card: card)
                            Divider()
                        }
                    }
                }
                .padding(22)
            }
            .id(showingGrammar)
        }
        .navigationTitle("B1 study guide")
    }
}

struct Contents:View {
    @EnvironmentObject var shelf:Shelf
    let book:Volume
    @State private var query=""
    @State private var marked=false
    @Environment(\.dismiss) var dismiss
    var body:some View{
        List{
            Toggle("Bookmarks only",isOn:$marked)
            ForEach(book.book.chapters.indices,id:\.self){i in
                let p=book.book.chapters[i]
                let saved=shelf.place.marks.contains(i)
                if marked ? saved : (query.isEmpty ? p.page==nil || p.page==1 || i==shelf.place.page : p.title.localizedCaseInsensitiveContains(query) || String(i+1)==query || p.paragraphs.contains{$0.en.localizedCaseInsensitiveContains(query)}) {
                    Button{
                        let a = marked ? shelf.place.anchors?[i] : nil
                        dismiss();shelf.open(book.id,at:i,row:a?.row,offset:a?.offset)
                    }label:{
                        HStack{
                            Text(p.title).multilineTextAlignment(.leading);Spacer()
                            if saved{Image(systemName:"bookmark.fill")}
                            if i==shelf.place.page{Image(systemName:"checkmark")}
                            Text("\(i+1)").foregroundStyle(.secondary)
                        }.frame(minHeight:38)
                    }
                }
            }
        }.searchable(text:$query,prompt:"Chapter, page or phrase").navigationTitle("Contents")
    }
}

#if os(iOS)
import UIKit

// Only settings that change line breaks invalidate the whole-book count.
private struct PageMetrics: Equatable {
    let width, height, fontSize: CGFloat
    let sans, translation: Bool
    let revision: Int
    init(_ key: PaperLayout.Key) {
        width = key.width
        height = key.height
        fontSize = key.fontSize
        sans = key.sans
        translation = key.translation
        revision = key.revision
    }
    var attributes: [NSAttributedString.Key:Any] {
        let base = UIFont.systemFont(ofSize:fontSize)
        let font = UIFont(descriptor:base.fontDescriptor.withDesign(sans ? .default : .serif) ?? base.fontDescriptor,size:fontSize)
        let style = NSMutableParagraphStyle()
        style.lineSpacing = fontSize * 0.32
        style.paragraphSpacing = fontSize * 0.8
        return [.font:font,.paragraphStyle:style]
    }
    func next(_ manager:NSLayoutManager, after end:Int) -> (NSTextContainer,NSRange,NSRange)? {
        let container = NSTextContainer(size:CGSize(width:width,height:height))
        container.lineFragmentPadding = 0
        manager.addTextContainer(container)
        manager.ensureLayout(for:container)
        let glyphs = manager.glyphRange(for:container)
        let range = manager.characterRange(forGlyphRange:glyphs,actualGlyphRange:nil)
        guard NSMaxRange(range) > end else {return nil}
        return (container,glyphs,range)
    }
}

private struct BookPageMap {
    let metrics: PageMetrics
    let starts: [Int:Int]
    let total: Int

    // Keep background TextKit objects separate from the displayed chapter.
    // Discard each chapter after counting so only the first page numbers remain.
    static func measure(_ book:Book,_ metrics:PageMetrics) async -> BookPageMap? {
        var first = 0, total = 0
        var starts = [Int:Int]()
        let pages = book.chapters
        let attrs = metrics.attributes
        while first < pages.count {
            if Task.isCancelled {return nil}
            var end = first + 1
            if let number = pages[first].number {
                while end < pages.count && pages[end].number == number {end += 1}
            }
            starts[first] = total + 1
            let count = autoreleasepool { () -> Int? in
                let text = pages[first..<end].flatMap(\.paragraphs).map { p in
                    if metrics.translation, let th = p.th {return p.en + "\n" + th}
                    return p.en
                }.joined(separator:"\n")
                let storage = NSTextStorage(string:text,attributes:attrs)
                let manager = NSLayoutManager()
                storage.addLayoutManager(manager)
                var cursor = 0, count = 0
                while cursor < storage.length {
                    guard !Task.isCancelled, let (_,_,range) = metrics.next(manager,after:cursor) else {return nil}
                    cursor = NSMaxRange(range)
                    count += 1
                }
                return count
            }
            guard let count else {return nil}
            total += count
            first = end
        }
        return BookPageMap(metrics:metrics,starts:starts,total:total)
    }
}

// TextKit measures and paints the same glyphs. All ranges use UTF-16, including
// the persisted offset within a source paragraph. No screen numbers go on disk.
@MainActor final class PaperLayout {
    struct Key: Equatable {
        let first, last: Int
        let width, height, fontSize: CGFloat
        let sans, night, translation, hints: Bool
        let known: Set<String>
        let revision: Int
    }
    struct Row {
        let page, row: Int
        let range: NSRange
        let english: String
    }
    struct Screen {
        let container: NSTextContainer
        let glyphs, range: NSRange
        let cards: [Card]
        let lessons: [Lesson]
    }
    let key: Key
    let storage = NSTextStorage()
    let manager = NSLayoutManager()
    var text: NSString { storage.string as NSString }
    private(set) var rows = [Row]()
    private(set) var screens = [Screen]()
    private var words = [(NSRange,Card)]()
    private var grammar = [(NSRange,Lesson)]()

    init(key:Key,volume:Volume,shelf:Shelf) {
        self.key = key
        let metrics = PageMetrics(key)
        let ink = UIColor(key.night ? Color.white : Color.midnight)
        let accent = UIColor(key.night ? Color.lilac : Color.iris)
        var attrs = metrics.attributes
        attrs[.foregroundColor] = ink
        storage.beginEditing()
        for pageIndex in key.first...key.last {
            let page = shelf.annotated(volume,at:pageIndex)
            for (i,p) in page.paragraphs.enumerated() {
                if storage.length > 0 { storage.append(NSAttributedString(string:"\n",attributes:attrs)) }
                let start = storage.length
                storage.append(NSAttributedString(string:p.en,attributes:attrs))
                if key.translation, let th = p.th {
                    storage.append(NSAttributedString(string:"\n"+th,attributes:attrs))
                    storage.addAttribute(.foregroundColor,value:accent,range:NSRange(location:storage.length-th.utf16.count,length:th.utf16.count))
                }
                rows.append(Row(page:pageIndex,row:i,range:NSRange(location:start,length:storage.length-start),english:p.en))
                func locate(_ phrase:String) -> NSRange? {
                    guard !phrase.isEmpty, let match = p.en.range(of:phrase) else {return nil}
                    var r = NSRange(match,in:p.en)
                    r.location += start
                    return r
                }
                for pair in p.words ?? [] {
                    guard let r = locate(pair[0]) else {continue}
                    let card = Card(term:pair[0],meaning:pair[1],paragraph:p.en,source:volume.id,page:pageIndex)
                    guard !key.known.contains(card.id) else {continue}
                    words.append((r,card))
                    if key.hints {
                        storage.addAttributes([.foregroundColor:accent,.underlineStyle:NSUnderlineStyle.single.rawValue],range:r)
                    }
                }
                for lesson in page.grammar ?? [] where lesson.i == i {
                    if let r = locate(lesson.en) ?? locate(lesson.term) { grammar.append((r,lesson)) }
                }
            }
        }
        storage.endEditing()
        storage.addLayoutManager(manager)
        var end = 0
        while end < storage.length {
            guard let (container,glyphs,range) = metrics.next(manager,after:end) else {break}
            end = NSMaxRange(range)
            let cards = words.compactMap { NSIntersectionRange($0.0,range).length > 0 ? $0.1 : nil }
            let lessons = grammar.compactMap { NSIntersectionRange($0.0,range).length > 0 ? $0.1 : nil }
            screens.append(Screen(container:container,glyphs:glyphs,range:range,cards:cards,lessons:lessons))
        }
        #if DEBUG
        assert(end == storage.length)
        for j in screens.indices {
            let expected = j == 0 ? 0 : NSMaxRange(screens[j-1].range)
            assert(screens[j].range.location == expected)
            let a = anchor(at:j)
            var spot = Spot()
            spot.page = a.page
            spot.row = a.row
            spot.offset = a.offset
            assert(index(for:spot) == j)
        }
        #endif
    }
    func index(for spot:Spot) -> Int {
        guard let row = rows.first(where:{$0.page == spot.page && $0.row == spot.row}) else {return 0}
        let location = row.range.location + max(0,min(spot.offset ?? 0,row.range.length-1))
        return screens.firstIndex { NSLocationInRange(location,$0.range) } ?? 0
    }
    func anchor(at index:Int) -> (page:Int,row:Int,offset:Int) {
        let location = screens[index].range.location
        let row = rows.first { NSMaxRange($0.range) > location } ?? rows[rows.count-1]
        return (row.page,row.row,max(0,location-row.range.location))
    }
    func card(at index:Int) -> Card? {
        key.hints ? words.first(where:{NSLocationInRange(index,$0.0)})?.1 : nil
    }
}

struct PaperSurface: UIViewRepresentable {
    let layout: PaperLayout
    let index: Int
    let reduceMotion: Bool
    let tap: (Int?,CGFloat) -> Void
    let hold: (Card) -> Void
    let turn: (Int) -> Void
    func makeUIView(context:Context) -> Canvas { Canvas() }
    func updateUIView(_ view:Canvas, context:Context) {
        let old = view.surface
        view.surface = self
        guard let old else { view.setNeedsDisplay(); return }
        guard old.layout !== layout || old.index != index else {return}
        view.clearSelection()
        let chapterChanged = old.layout.key.first != layout.key.first
        let menuChanged = old.layout.key.height != layout.key.height
        let pageChanged = chapterChanged || (old.layout === layout && old.index != index)
        if view.window != nil && (pageChanged || menuChanged) {
            let animation = CATransition()
            if pageChanged && !reduceMotion {
                let forward = chapterChanged ? layout.key.first > old.layout.key.first : index > old.index
                animation.type = .push
                animation.subtype = forward ? .fromRight : .fromLeft
                animation.duration = 0.23
                animation.timingFunction = CAMediaTimingFunction(controlPoints:0.22,0.72,0.22,1)
            } else {
                animation.type = .fade
                animation.duration = reduceMotion ? 0.10 : 0.16
            }
            view.layer.add(animation,forKey:"readerTransition")
        }
        view.setNeedsDisplay()
    }

    final class Canvas: UIView {
        var surface: PaperSurface?
        private var firstWord: NSRange?
        private var activeRow: PaperLayout.Row?
        private var selection: NSRange? { didSet { setNeedsDisplay() } }
        func clearSelection() {
            firstWord = nil
            activeRow = nil
            selection = nil
        }
        init() {
            super.init(frame:.zero)
            isOpaque = false
            clipsToBounds = true
            contentMode = .redraw
            let tap = UITapGestureRecognizer(target:self,action:#selector(tapped))
            let hold = UILongPressGestureRecognizer(target:self,action:#selector(held))
            let pan = UIPanGestureRecognizer(target:self,action:#selector(panned))
            hold.minimumPressDuration = 0.4
            pan.maximumNumberOfTouches = 1
            tap.require(toFail:pan)
            tap.require(toFail:hold)
            addGestureRecognizer(tap)
            addGestureRecognizer(hold)
            addGestureRecognizer(pan)
        }
        required init?(coder:NSCoder) { nil }
        var origin: CGPoint {
            guard let key = surface?.layout.key else {return .zero}
            return CGPoint(x:floor((bounds.width-key.width)/2),y:10)
        }
        override func draw(_ rect:CGRect) {
            guard let s = surface else {return}
            if let selection {
                let manager = s.layout.manager
                let glyphs = manager.glyphRange(forCharacterRange:selection,actualCharacterRange:nil)
                let screen = s.layout.screens[s.index]
                let offset = origin
                manager.enumerateEnclosingRects(forGlyphRange:NSIntersectionRange(glyphs,screen.glyphs),
                    withinSelectedGlyphRange:NSRange(location:NSNotFound,length:0),in:screen.container) { rect,_ in
                    UIColor.systemYellow.withAlphaComponent(0.42).setFill()
                    UIBezierPath(roundedRect:rect.offsetBy(dx:offset.x,dy:offset.y),cornerRadius:4).fill()
                }
            }
            s.layout.manager.drawGlyphs(forGlyphRange:s.layout.screens[s.index].glyphs,at:origin)
        }
        func hit(_ gesture:UIGestureRecognizer) -> Int? {
            guard let s = surface else {return nil}
            let screen = s.layout.screens[s.index]
            let manager = s.layout.manager
            let point = gesture.location(in:self).applying(CGAffineTransform(translationX:-origin.x,y:-origin.y))
            let glyph = manager.glyphIndex(for:point,in:screen.container)
            guard NSLocationInRange(glyph,screen.glyphs),
                  manager.boundingRect(forGlyphRange:NSRange(location:glyph,length:1),in:screen.container)
                    .insetBy(dx:-3,dy:-2).contains(point) else {return nil}
            return manager.characterIndexForGlyph(at:glyph)
        }
        @objc func tapped(_ g:UITapGestureRecognizer) { surface?.tap(hit(g),g.location(in:self).x/max(1,bounds.width)) }
        @objc func held(_ g:UILongPressGestureRecognizer) {
            guard let s = surface else {return}
            switch g.state {
            case .began:
                guard let i = hit(g),
                      let row = s.layout.rows.first(where:{NSLocationInRange(i,$0.range)}),
                      let word = WordSelection.range(in:row.english,at:i-row.range.location) else {return}
                activeRow = row
                firstWord = word
                selection = NSRange(location:row.range.location+word.location,length:word.length)
                UISelectionFeedbackGenerator().selectionChanged()
            case .changed:
                guard let row = activeRow, let start = firstWord, let i = hit(g) else {return}
                let local = min(max(i-row.range.location,0),row.english.utf16.count-1)
                guard let word = WordSelection.range(in:row.english,at:local) else {return}
                let span = NSUnionRange(start,word)
                let range = NSRange(location:row.range.location+span.location,length:span.length)
                if range != selection { selection = range }
            case .ended:
                defer { clearSelection() }
                guard let row = activeRow, let selection else {return}
                let term = s.layout.text.substring(with:selection)
                s.hold(Card(term:term,meaning:"",paragraph:row.english,source:"",page:row.page,
                            anchor:TextAnchor(row:row.row,offset:selection.location-row.range.location)))
            case .cancelled, .failed: clearSelection()
            default: break
            }
        }
        @objc func panned(_ g:UIPanGestureRecognizer) {
            guard g.state == .ended,
                  let delta = PageSwipe.direction(distance:g.translation(in:window), velocity:g.velocity(in:window))
            else { return }
            surface?.turn(delta)
        }
    }
}
#endif
