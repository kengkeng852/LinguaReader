import SwiftUI
import AppKit
@main struct Flow {
    @MainActor static func main() throws {
        _ = NSApplication.shared
        precondition(PageSwipe.direction(distance:CGPoint(x:-32,y:6),velocity:.zero) == 1)
        precondition(PageSwipe.direction(distance:CGPoint(x:95,y:-70),velocity:.zero) == -1)
        precondition(PageSwipe.direction(distance:CGPoint(x:-17,y:3),velocity:CGPoint(x:-360,y:20)) == 1)
        precondition(PageSwipe.direction(distance:CGPoint(x:17,y:3),velocity:CGPoint(x:360,y:20)) == -1)
        precondition(PageSwipe.direction(distance:CGPoint(x:17,y:3),velocity:CGPoint(x:-360,y:20)) == nil)
        precondition(PageSwipe.direction(distance:CGPoint(x:8,y:0),velocity:CGPoint(x:420,y:0)) == nil)
        precondition(PageSwipe.direction(distance:CGPoint(x:24,y:88),velocity:CGPoint(x:410,y:500)) == nil)
        precondition(PageSwipe.direction(distance:CGPoint(x:16,y:0),velocity:.zero) == nil)
        let sample = "📚 ‘didn’t’ half-past, back."
        for word in ["didn’t","half-past","back"] {
            let expected = (sample as NSString).range(of:word)
            for i in expected.location..<NSMaxRange(expected) {
                precondition(WordSelection.range(in:sample,at:i) == expected)
            }
        }
        precondition(WordSelection.range(in:sample,at:0) == nil)
        let temp=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer {try? FileManager.default.removeItem(at:temp)}
        let shelf=Shelf(storage:temp)
        guard let book=shelf.current,book.book.chapters.count==243,book.cover != nil else {fatalError(shelf.error ?? "No books")}
        precondition(shelf.books.prefix(3).map { $0.book.chapters.count } == [243,261,336])
        for v in shelf.books.prefix(3) {
            precondition(v.cover != nil && v.book.hasStudy == true)
            let imported=temp.appendingPathComponent(UUID().uuidString+".leaf")
            try JSONEncoder().encode(v.book).write(to:imported)
        }
        let migrated=Shelf(storage:temp)
        precondition(migrated.books.count==4 && migrated.books.prefix(3).map { $0.book.chapters.count } == [243,261,336])
        for url in try FileManager.default.contentsOfDirectory(at:temp,includingPropertiesForKeys:nil) where url.pathExtension=="leaf" {
            try FileManager.default.removeItem(at:url)
        }
        let cardView=ResumeCard(book:book,spot:shelf.place,action:{}).frame(width:352).padding(20).background(Color.white)
        try shot(cardView,"cover")
        try hostShot(Root().environmentObject(shelf).frame(width:393,height:818),"native-library")
        shelf.open(book.id,at:2)
        let first=shelf.visibleCards[0]
        shelf.learn(first,known:true)
        precondition(!shelf.visibleCards.contains{$0.id==first.id})
        let reader=Root().environmentObject(shelf).frame(width:393,height:818)
        try hostShot(reader,"reader")
        shelf.open(book.id,at:2,row:3,offset:75)
        shelf.mark()
        shelf.open(book.id,at:3,row:1,offset:43)
        shelf.persist()
        let restored=Shelf(storage:temp)
        precondition(restored.place.page==3 && restored.place.row==1 && restored.place.marks==[2])
        precondition(restored.place.offset == 43)
        precondition(restored.place.anchors?[2] == TextAnchor(row:3,offset:75))
        precondition(restored.saved(first) && restored.journal.known.contains(first.id))
        restored.learn(first,known:false)
        restored.open(book.id,at:2)
        precondition(restored.visibleCards.contains{$0.id==first.id})
        for i in 0..<243 {
            restored.open(book.id,at:i)
            precondition(restored.page?.grammar?.count == book.book.chapters[i].grammar?.count)
        }
        restored.turn(1);precondition(restored.place.page==242)
        restored.finish();precondition(restored.place.finished)
        restored.open("Sample")
        precondition(restored.page?.paragraphs.first?.th != nil)
        print("Book navigation, annotations, cards, known/relearn, completion, bookmarks and restore passed")
    }
    @MainActor static func hostShot<V:View>(_ view:V,_ name:String) throws {
        let content=NSHostingView(rootView:view.environment(\.colorScheme,.light).background(Color.white))
        let frame=NSRect(x:0,y:0,width:393,height:818)
        let window=NSWindow(contentRect:frame,styleMask:.borderless,backing:.buffered,defer:false)
        window.contentView=content
        window.setFrameOrigin(NSPoint(x:-4000,y:0))
        window.orderFront(nil)
        RunLoop.main.run(until:Date().addingTimeInterval(0.3))
        content.layoutSubtreeIfNeeded()
        if let image=content.bitmapImageRepForCachingDisplay(in:frame) {
            content.cacheDisplay(in:frame,to:image)
            try image.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:"/tmp/leaf-"+name+".png"))
        }
        window.orderOut(nil)
    }
    @MainActor static func shot<V:View>(_ view:V,_ name:String) throws {
        let renderer=ImageRenderer(content:view.environment(\.colorScheme,.light))
        if let image=renderer.cgImage {
            try NSBitmapImageRep(cgImage:image).representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:"/tmp/leaf-"+name+".png"))
        }
    }
}
