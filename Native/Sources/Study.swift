import SwiftUI

struct WordCard:View {
    @EnvironmentObject var shelf:Shelf
    let card:Card
    var known:Bool{shelf.journal.known.contains(card.id)}
    var body:some View{
        VStack(alignment:.leading,spacing:13){
            HStack {
                Text(card.term).font(.system(.title2,design:.serif,weight:.medium))
                Spacer()
                Button{shelf.pronounce(card.term)}label:{Image(systemName:"speaker.wave.2").frame(width:44,height:44)}.accessibilityLabel("Listen")
                Button{shelf.toggle(card)}label:{Image(systemName:shelf.saved(card) ? "bookmark.fill":"bookmark").frame(width:44,height:44)}.accessibilityLabel(shelf.saved(card) ? "Remove word":"Save word")
            }.foregroundStyle(.tint)
            Text(card.meaning).font(.title3).lineSpacing(4)
            Text(card.paragraph).font(.system(.body,design:.serif)).lineSpacing(5).textSelection(.enabled)
            Button{shelf.learn(card,known:!known)}label:{Label(known ? "Study again":"I know this",systemImage:known ? "arrow.uturn.backward":"checkmark.circle").frame(minHeight:44)}.foregroundStyle(.tint)
        }.frame(maxWidth:.infinity,alignment:.leading)
    }
}
struct LessonView:View {
    let note:Lesson
    var body:some View{
        VStack(alignment:.leading,spacing:14){
            Text(note.title).font(.headline).foregroundStyle(.tint)
            let pieces=note.en.components(separatedBy:note.term)
            if pieces.count==2{
                (Text(pieces[0])+Text(note.term).bold().underline()+Text(pieces[1])).font(.system(.title3,design:.serif)).lineSpacing(5)
            }else{Text(note.en).font(.system(.title3,design:.serif))}
            Text(note.hint).font(.headline)
            Text(note.note).lineSpacing(6)
        }.frame(maxWidth:.infinity,alignment:.leading)
    }
}
struct AddCard:View{
    @EnvironmentObject var shelf:Shelf
    @Environment(\.dismiss) var dismiss
    let paragraph:String
    @State private var term=""
    @State private var meaning=""
    var body:some View{
        Form{
            Text(paragraph).font(.system(.body,design:.serif)).textSelection(.enabled)
            TextField("English word or phrase",text:$term)
            TextField("Thai meaning or note",text:$meaning,axis:.vertical)
            Button("Save word"){
                let card=Card(term:term.trimmingCharacters(in:.whitespacesAndNewlines),meaning:meaning,paragraph:paragraph,source:shelf.journal.recent,page:shelf.place.page)
                shelf.learn(card,known:false);dismiss()
            }.disabled([term,meaning].contains{$0.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty})
        }.formStyle(.grouped).navigationTitle("Add to word bank")
    }
}
struct Bank:View {
    @EnvironmentObject var shelf:Shelf
    @State private var query=""
    @State private var known=false
    @State private var selected:Card?
    var matches:[Card]{shelf.journal.cards.filter{ shelf.journal.known.contains($0.id)==known && (query.isEmpty || $0.term.localizedCaseInsensitiveContains(query) || $0.meaning.localizedCaseInsensitiveContains(query))}}
    var body:some View{
        NavigationStack{
            VStack{
                Picker("Status",selection:$known){Text("Learning").tag(false);Text("Known").tag(true)}.pickerStyle(.segmented).padding(.horizontal)
                if matches.isEmpty{
                    ContentUnavailableView(query.isEmpty ? (known ? "No known words yet":"Save your first word"):"No matches",systemImage:"text.book.closed",description:Text(query.isEmpty ? "Tap a highlighted phrase in your book, then use the bookmark to save it.":"Try another word in English or Thai."))
                }else{
                    List(matches){card in
                        Button{selected=card}label:{
                            VStack(alignment:.leading,spacing:6){
                                Text(card.term).font(.system(.title3,design:.serif))
                                Text(card.meaning).foregroundStyle(.secondary).lineLimit(2)
                            }.frame(maxWidth:.infinity,alignment:.leading).padding(.vertical,6)
                        }
                    }.listStyle(.plain)
                }
            }.navigationTitle("Word bank").searchable(text:$query,prompt:"English or Thai")
        }.sheet(item:$selected){card in
            NavigationStack{
                ScrollView{
                    VStack(alignment:.leading,spacing:12){
                        WordCard(card:card)
                        if let book=shelf.books.first(where:{$0.id==card.source}),book.book.chapters.indices.contains(card.page){
                            Button{
                                let i=book.book.chapters[card.page].paragraphs.firstIndex{$0.en==card.paragraph}
                                let match = (card.paragraph as NSString).range(of:card.term)
                                selected=nil
                                shelf.open(book.id,at:card.page,row:card.anchor?.row ?? i,
                                           offset:card.anchor?.offset ?? (match.location == NSNotFound ? 0 : match.location))
                            }label:{Label("\(book.title) · \(card.page+1)",systemImage:"arrow.up.forward").foregroundStyle(.tint)}
                        }
                    }.padding(22)
                }.toolbar{Button("Done"){selected=nil}}
            }.presentationDetents([.medium,.large])
            #if os(macOS)
            .frame(minWidth:350,minHeight:410)
            #endif
        }
    }
}

struct Practice:View{
    @EnvironmentObject var shelf:Shelf
    @State private var deck=[Card]()
    @State private var i=0
    @State private var revealed=false
    var pending:[Card]{shelf.journal.cards.filter{!shelf.journal.known.contains($0.id)}}
    var body:some View {
        NavigationStack{
            ScrollView{
                VStack(alignment:.leading,spacing:22){
                    if deck.indices.contains(i){
                        let card=deck[i]
                        Text("Card \(i+1) of \(deck.count)").font(.subheadline).foregroundStyle(.secondary)
                        ProgressView(value:Double(i+1),total:Double(deck.count))
                        Text(card.term).font(.system(.largeTitle,design:.serif))
                        Button{shelf.pronounce(card.term)}label:{Label("Listen",systemImage:"speaker.wave.2")}.foregroundStyle(.tint)
                        Text(card.paragraph).font(.system(.title3,design:.serif)).lineSpacing(5)
                        if revealed {
                            Divider()
                            Text(card.meaning).font(.title3)
                            HStack {
                                Button("Keep learning"){next()}
                                Spacer()
                                Button("I know this"){shelf.learn(card,known:true);next()}.buttonStyle(.borderedProminent)
                            }
                        } else {
                            Button("Reveal meaning"){revealed=true}.buttonStyle(.borderedProminent)
                        }
                    }else{
                        NightSky(coast:true).frame(height:175).clipShape(RoundedRectangle(cornerRadius:20))
                        Text(deck.isEmpty ? "Recall in context":"Session complete").font(.system(.title,design:.serif))
                        Text("\(pending.count) learning  ·  \(shelf.journal.known.count) known").foregroundStyle(.secondary)
                        if pending.isEmpty {
                            Text("Save a word while reading to practice it here.")
                            Button("Open library"){shelf.tab=0}.buttonStyle(.borderedProminent)
                        }else{
                            Button("Review \(min(10,pending.count)) cards"){i=0;deck=Array(pending.shuffled().prefix(10))}.buttonStyle(.borderedProminent)
                        }
                    }
                }.frame(maxWidth:660,alignment:.leading).padding(24)
            }.navigationTitle("Review")
        }.onDisappear{deck=[];i=0;revealed=false}
    }
    func next(){revealed=false;i+=1}
}

enum WordSelection {
    // Use the same UTF-16 coordinates as TextKit, including curly apostrophes.
    private static let tokens = try! NSRegularExpression(pattern:#"[\p{L}\p{N}][\p{L}\p{M}\p{N}]*(?:[’'‐‑-][\p{L}\p{N}][\p{L}\p{M}\p{N}]*)*"#)
    static func range(in text:String,at offset:Int) -> NSRange? {
        guard (0..<text.utf16.count).contains(offset) else {return nil}
        let matches = tokens.matches(in:text,range:NSRange(location:0,length:text.utf16.count))
        return matches.first { NSLocationInRange(offset,$0.range) }?.range ??
            matches.first { NSMaxRange($0.range) == offset || $0.range.location == offset+1 }?.range
    }
}

#if os(iOS)
import Translation

private struct SystemDictionary: UIViewControllerRepresentable {
    let term:String
    func makeUIViewController(context:Context) -> UIReferenceLibraryViewController {
        UIReferenceLibraryViewController(term:term)
    }
    func updateUIViewController(_ controller:UIReferenceLibraryViewController,context:Context) {}
}

struct LookupSheet: View {
    @EnvironmentObject private var shelf:Shelf
    @Environment(\.dismiss) private var dismiss
    let selection:Card
    @State private var meaning:String
    @State private var status:String
    @State private var translating = false
    @State private var dictionary = false
    @State private var translateSheet = false

    init(selection:Card) {
        self.selection = selection
        _meaning = State(initialValue:selection.meaning)
        _status = State(initialValue:selection.meaning.isEmpty ? "" : "From this book’s study notes")
    }
    var card:Card {
        var value = selection
        value.meaning = meaning.trimmingCharacters(in:.whitespacesAndNewlines)
        return value
    }
    var context:AttributedString {
        var text = AttributedString(selection.paragraph)
        let start = selection.anchor?.offset ?? 0
        let range = NSRange(location:start,length:selection.term.utf16.count)
        if let r = Range(range,in:selection.paragraph),let part = Range(r,in:text) {
            text[part].backgroundColor = .yellow.opacity(0.38)
        }
        return text
    }
    var body:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:16) {
                HStack {
                    Text(selection.term).font(.system(.title2,design:.serif,weight:.semibold)).textSelection(.enabled)
                    Spacer()
                    Button {shelf.pronounce(selection.term)} label: {
                        Image(systemName:"speaker.wave.2").frame(width:44,height:44)
                    }.accessibilityLabel("Listen to selection")
                }
                TextField("Thai meaning or note",text:$meaning,axis:.vertical)
                    .accessibilityIdentifier("lookup-meaning")
                    .font(.title3).lineLimit(1...5).padding(12).background(.quaternary,in:RoundedRectangle(cornerRadius:12))
                if translating {ProgressView("Translating into Thai…")}
                else if !status.isEmpty {Text(status).font(.footnote).foregroundStyle(.secondary)}
                HStack(spacing:22) {
                    Button { dictionary = true } label: {Label("Dictionary",systemImage:"book")}
                    if #available(iOS 17.4,*) {
                        Button { translateSheet = true } label: {Label("Translate",systemImage:"character.bubble")}
                            .translationPresentation(isPresented:$translateSheet,text:selection.term) { result in
                                meaning = result
                                status = "Apple Translate"
                            }
                    }
                }.font(.subheadline.weight(.medium)).foregroundStyle(.tint)
                Button {
                    shelf.learn(card,known:false)
                    dismiss()
                } label: {
                    Label(shelf.saved(card) ? "Saved in Word Bank" : "Save to Word Bank",systemImage:shelf.saved(card) ? "checkmark" : "bookmark")
                        .font(.headline).frame(maxWidth:.infinity,minHeight:48)
                        .foregroundStyle(.white).background(Color.iris,in:Capsule())
                }.disabled(card.meaning.isEmpty || shelf.saved(card)).opacity(card.meaning.isEmpty ? 0.45:1)
                Divider()
                Button {shelf.pronounce(selection.paragraph)} label: {
                    Label("Listen to paragraph",systemImage:"speaker.wave.2").font(.subheadline)
                }
                Text(context).font(.system(.body,design:.serif)).lineSpacing(5).textSelection(.enabled)
            }.padding(.horizontal,20).padding(.bottom,22)
        }
        .navigationTitle("Word lookup")
        .sheet(isPresented:$dictionary) { SystemDictionary(term:selection.term) }
        .background { translation }
    }
    @ViewBuilder private var translation:some View {
        if selection.meaning.isEmpty {
            #if targetEnvironment(simulator)
            Color.clear.onAppear {status = "Apple translation needs a physical device. You can enter a meaning here."}
            #else
            if #available(iOS 18.0,*) {
                Color.clear.translationTask(source:Locale.Language(identifier:"en"),target:Locale.Language(identifier:"th")) { session in
                    guard meaning.isEmpty else {return}
                    translating = true
                    defer {translating = false}
                    do {
                        let result = try await session.translate(selection.term)
                        guard !Task.isCancelled, meaning.isEmpty else {return}
                        meaning = result.targetText
                        status = "Apple Translate · English → Thai"
                    } catch {
                        if !Task.isCancelled {status = "Thai translation unavailable. Try Dictionary or enter a meaning."}
                    }
                }
            } else {
                Color.clear.onAppear {status = "Look up the word and enter its Thai meaning to save it."}
            }
            #endif
        }
    }
}
#endif
