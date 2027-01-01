import XCTest

final class ReaderUITests: XCTestCase {
    @MainActor func testReflow() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        XCUIDevice.shared.orientation = .portrait
        app.launch()
        let resume = app.buttons.matching(NSPredicate(format:"label CONTAINS 'Read book' OR label CONTAINS 'Continue'")).firstMatch
        XCTAssertTrue(resume.waitForExistence(timeout:20))
        resume.tap()
        let study = app.buttons["Study"]
        XCTAssertTrue(study.waitForExistence(timeout:8))
        func page(_ chapter:Int,_ index:Int) -> XCUIElement {
            let e = app.descendants(matching:.any)["chapter-page-\(chapter)-\(index)"]
            XCTAssertTrue(e.waitForExistence(timeout:6))
            return e
        }
        let center = app.coordinate(withNormalizedOffset:CGVector(dx:0.5,dy:0.5))
        let next = app.buttons["Next page"]
        for _ in 0..<10 {
            if app.descendants(matching:.any)["chapter-page-2-0"].exists {break}
            next.tap()
        }
        func drag(_ x:CGFloat,_ y:CGFloat) {
            center.press(forDuration:0.04,thenDragTo:center.withOffset(CGVector(dx:x,dy:y)),withVelocity:420,thenHoldForDuration:0)
        }
        let first = page(2,0).label
        drag(-36,5)
        _ = page(2,1)
        drag(36,-5)
        XCTAssertEqual(page(2,0).label,first)
        drag(-95,70)
        _ = page(2,1)
        drag(95,-70)
        XCTAssertEqual(page(2,0).label,first)
        drag(-18,105)
        XCTAssertEqual(page(2,0).label,first)
        let screenshot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        screenshot.name = "Chapter opening"
        screenshot.lifetime = .keepAlways
        add(screenshot)
        XCTAssertTrue(first.hasPrefix("CHAPTER ONE"))
        XCTAssertTrue(first.contains("thank you very much"))
        XCTAssertFalse(first.contains("could bear it"))
        study.tap()
        XCTAssertTrue(app.staticTexts["thank you very much"].waitForExistence(timeout:5))
        XCTAssertFalse(app.staticTexts["could bear it"].exists)
        app.buttons["Done"].tap()
        next.tap()
        let second = page(2,1).label
        XCTAssertNotEqual(first,second)
        XCTAssertFalse(second.contains("CHAPTER ONE"))
        app.buttons["Library"].tap()
        XCTAssertTrue(resume.waitForExistence(timeout:8))
        resume.tap()
        XCTAssertEqual(page(2,1).label,second)
        app.buttons["Previous page"].tap()
        XCTAssertEqual(page(2,0).label,first)
        page(2,0).coordinate(withNormalizedOffset:CGVector(dx:0.5,dy:0.01)).tap()
        XCTAssertTrue(study.waitForNonExistence(timeout:4))
        let counter = app.staticTexts["book-page-counter"]
        XCTAssertTrue(counter.waitForExistence(timeout:20))
        let initial = counter.label
        let parts = initial.split(separator:" ")
        XCTAssertEqual(parts.count,4)
        let number = try XCTUnwrap(Int(parts[1]))
        let total = try XCTUnwrap(Int(parts[3]))
        XCTAssertGreaterThan(total,number)
        XCTAssertGreaterThanOrEqual(counter.frame.minY,page(2,0).frame.maxY-1)
        let preview = XCTAttachment(screenshot:XCUIScreen.main.screenshot())
        preview.name = "Full screen counter"
        preview.lifetime = .keepAlways
        add(preview)
        // iPhone 14 portrait, first chapter at default type size.
        func point(_ x:CGFloat,_ y:CGFloat) -> XCUICoordinate {
            app.coordinate(withNormalizedOffset:CGVector(dx:x/390,dy:y/844))
        }
        point(217,192).press(forDuration:0.65)
        XCTAssertTrue(app.staticTexts["proud"].waitForExistence(timeout:6))
        XCTAssertTrue(app.buttons["Dictionary"].exists)
        app.buttons["Done"].tap()
        XCTAssertTrue(counter.waitForExistence(timeout:4))
        point(296,222).press(forDuration:0.65,thenDragTo:point(93,253),withVelocity:300,thenHoldForDuration:0.2)
        XCTAssertTrue(app.staticTexts["thank you very much"].waitForExistence(timeout:6))
        XCTAssertTrue(app.staticTexts["From this book’s study notes"].exists)
        let lookup = XCTAttachment(screenshot:XCUIScreen.main.screenshot())
        lookup.name = "Thai word lookup"
        lookup.lifetime = .keepAlways
        add(lookup)
        app.buttons["Save to Word Bank"].tap()
        XCTAssertTrue(counter.waitForExistence(timeout:5))
        XCTAssertEqual(counter.label,initial)
        let right = app.coordinate(withNormalizedOffset:CGVector(dx:0.97,dy:0.5))
        let left = app.coordinate(withNormalizedOffset:CGVector(dx:0.03,dy:0.5))
        right.tap()
        _ = page(2,1)
        XCTAssertEqual(counter.label,"Page \(number+1) of \(total)")
        XCTAssertFalse(study.exists)
        left.tap()
        _ = page(2,0)
        XCTAssertEqual(counter.label,initial)
        XCTAssertFalse(study.exists)
        drag(-36,5)
        _ = page(2,1)
        drag(36,-5)
        _ = page(2,0)
        for n in [1,2,1,0] {
            if n==2 || (n==1 && app.descendants(matching:.any)["chapter-page-2-0"].exists) {app.swipeLeft()}
            else {app.swipeRight()}
            _ = page(2,n)
            XCTAssertFalse(study.exists)
        }
        page(2,0).coordinate(withNormalizedOffset:CGVector(dx:0.5,dy:0.01)).tap()
        XCTAssertTrue(study.waitForExistence(timeout:4))
        XCTAssertEqual(page(2,0).label,first)
        app.buttons["Library"].tap()
        app.tabBars.buttons["Word bank"].tap()
        let saved = app.buttons.matching(NSPredicate(format:"label CONTAINS 'thank you very much'")).firstMatch
        XCTAssertTrue(saved.waitForExistence(timeout:6))
        app.tabBars.buttons["Library"].tap()
        resume.tap()
        _ = page(2,0)
        XCUIDevice.shared.orientation = .landscapeLeft
        defer { XCUIDevice.shared.orientation = .portrait }
        sleep(1)
        let landscape = page(2,0).label
        XCTAssertTrue(landscape.hasPrefix("CHAPTER ONE"))
        XCTAssertNotEqual(landscape,first)
        page(2,0).coordinate(withNormalizedOffset:CGVector(dx:0.5,dy:0.02)).tap()
        XCTAssertTrue(counter.waitForExistence(timeout:20))
        XCTAssertNotEqual(counter.label,initial)
    }
}
