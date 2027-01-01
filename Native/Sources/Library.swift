import SwiftUI
import UniformTypeIdentifiers

#if !LEAF_TEST
@main struct LinguaReaderApp:App {
    @StateObject private var shelf=Shelf()
    @Environment(\.scenePhase) private var phase
    var body:some Scene {
        WindowGroup {
            Root().environmentObject(shelf)
                .onChange(of:phase){_,v in if v != .active {shelf.persist()}}
                #if os(macOS)
                .frame(minWidth:380,minHeight:600)
                #endif
        }
    }
}

#endif
struct Root:View {
    @EnvironmentObject var shelf:Shelf
    @Environment(\.colorScheme) var scheme
    @State private var importing=false
    var body:some View {
        Group {
            if shelf.starting { ProgressView("Opening library…") }
            else if shelf.reading, let page=shelf.page,let v=shelf.current {
                ReadingSession(page:page,book:v)
                    .id(v.id)
            }else{
                TabView(selection:$shelf.tab){
                    Library(importing:$importing)
                        .tabItem { Label("Library",systemImage:"books.vertical") }.tag(0)
                    Bank().tabItem {Label("Word bank",systemImage:"text.book.closed")}.tag(1)
                    Practice().tabItem {Label("Review",systemImage:"rectangle.stack")}.tag(2)
                }
            }
        }
        .tint(scheme == .dark ? Color.lilac:Color.iris)
        .buttonStyle(.plain)
        .disabled(shelf.busy)
        .overlay {
            if shelf.busy {ProgressView("Importing…").padding(28).background(.regularMaterial,in:RoundedRectangle(cornerRadius:18))}
        }
        .fileImporter(isPresented:$importing,allowedContentTypes:[.json,UTType(filenameExtension:"epub") ?? .data],allowsMultipleSelection:true){result in
            do {shelf.load(try result.get())}catch{ shelf.error=error.localizedDescription }
        }
        .onOpenURL { if $0.isFileURL {shelf.load($0)} }
        .alert("LinguaReader",isPresented:Binding(get:{shelf.error != nil},set:{if !$0{shelf.error=nil}})){
            Button("OK"){shelf.error=nil}
        } message:{Text(shelf.error ?? "")}
    }
}

struct Library:View {
    @EnvironmentObject var shelf:Shelf
    @Binding var importing:Bool
    @State private var deleting:Volume?
    @State private var query=""
    var body:some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment:.leading,spacing:22){
                    if let volume=shelf.current,query.isEmpty {
                        ResumeCard(book:volume,spot:shelf.spot(volume.id)){shelf.open(volume.id)}
                    }
                    HStack{
                        Text("My books").font(.title2.bold())
                        Spacer()
                        Text("\(shelf.books.count)").foregroundStyle(.secondary)
                    }
                    ForEach(shelf.books.filter{query.isEmpty || $0.title.localizedCaseInsensitiveContains(query)}){v in
                        let spot=shelf.spot(v.id)
                        HStack(spacing:14){
                            Button{ shelf.open(v.id) } label:{
                                HStack(spacing:14){
                                    Group {
                                        if let cover=v.cover { cover.resizable().scaledToFit() }
                                        else { NightSky(coast:v.id=="Sample") }
                                    }.frame(width:60,height:82).clipShape(RoundedRectangle(cornerRadius:5))
                                    VStack(alignment:.leading,spacing:6){
                                        Text(v.title).font(.system(.headline,design:.serif)).multilineTextAlignment(.leading).lineLimit(3)
                                        Text(spot.finished ? "Finished" : "Location \(spot.page+1) of \(v.book.chapters.count)").font(.caption).foregroundStyle(.secondary)
                                        if v.book.hasStudy == true {
                                            Label("Study notes attached",systemImage:"checkmark.circle.fill").font(.caption).foregroundStyle(Color.iris)
                                        }
                                        ProgressView(value:Double(spot.page+1),total:Double(v.book.chapters.count)).accessibilityLabel("Reading position")
                                    }
                                    Spacer()
                                }.contentShape(Rectangle())
                            }
                            if UUID(uuidString:v.id) != nil {
                                Menu {Button("Remove book",role:.destructive){deleting=v}} label:{Image(systemName:"ellipsis").frame(width:40,height:44)}
                            }else{Image(systemName:"chevron.right").foregroundStyle(.secondary)}
                        }
                    }
                    if !shelf.books.contains(where:{query.isEmpty || $0.title.localizedCaseInsensitiveContains(query)}) {Text("No matching books.").foregroundStyle(.secondary)}
                    Button{importing=true} label:{ Label("Import books or study notes",systemImage:"plus").frame(maxWidth:.infinity,minHeight:48).background(.quaternary,in:RoundedRectangle(cornerRadius:14)) }
                    .disabled(shelf.busy)
                    Text("Select Book.epub and Book.study.json together, or add notes later. Books stay on this device.").font(.footnote).foregroundStyle(.secondary)
                }.frame(maxWidth:640).padding(20)
            }.navigationTitle("Library")
            .searchable(text:$query,prompt:"Find a book")
            .toolbar{Button{importing=true}label:{Label("Import",systemImage:"plus.circle.fill").font(.title2)}.disabled(shelf.busy)}
            .confirmationDialog("Remove this book and its progress? Saved words will stay.",isPresented:Binding(get:{deleting != nil},set:{if !$0{deleting=nil}}),titleVisibility:.visible,presenting:deleting){v in
                Button("Remove book",role:.destructive){shelf.remove(v.id)}
            }
        }
    }
}

struct ResumeCard:View {
    let book:Volume
    let spot:Spot
    let action:()->Void
    var body:some View{
        Button(action:action){
            VStack(alignment:.leading,spacing:0){
                if let cover=book.cover {
                    ZStack {
                        Color.midnight
                        Color.clear.overlay(cover.resizable().scaledToFill().blur(radius:26).opacity(0.42))
                        cover.resizable().scaledToFit().padding(.vertical,12).shadow(radius:6)
                    }.frame(height:184).clipped()
                } else {
                    NightSky(coast:book.id=="Sample").frame(height:135)
                }
                VStack(alignment:.leading,spacing:12){
                    Text(book.title).font(.system(.title2,design:.serif,weight:.semibold)).multilineTextAlignment(.leading).fixedSize(horizontal:false,vertical:true)
                    Text(book.book.chapters[spot.page].title).font(.subheadline).foregroundStyle(Color.lilac)
                    HStack {
                        Label(spot.finished ? "Revisit" : spot.page+spot.row==0 && (spot.offset ?? 0)==0 ? "Read book":"Continue",systemImage:"book.fill").font(.headline).foregroundStyle(Color.midnight).padding(.horizontal,18).padding(.vertical,12).background(Color.amber,in:Capsule())
                        Spacer()
                        Text("\(spot.page+1) / \(book.book.chapters.count)").monospacedDigit().font(.caption)
                    }
                }.padding(20)
            }.foregroundStyle(.white).background(Color.midnight).clipShape(RoundedRectangle(cornerRadius:22))
        }.buttonStyle(.plain)
    }
}
