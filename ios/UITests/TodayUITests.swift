import XCTest

@MainActor
final class TodayUITests: XCTestCase {
    override func setUp() async throws {
        continueAfterFailure = false
    }

    func testRingTapChangesCenter() {
        let screen = Screen(self, demo: "full")
        let rings = screen.app.buttons["rings"]
        XCTAssertTrue(rings.waitForExistence(timeout: 10))
        XCTAssertEqual(rings.value as? String, "цель есть +72 ккал")
        screen.photo("full")
        rings.tap()
        XCTAssertEqual(rings.value as? String, "съедено 2672 из 2600 ккал")
    }

    func testTwoHundredEntriesScrollToTheLast() {
        let screen = Screen(self, demo: "many")
        let last = screen.row("Блюдо 200")
        XCTAssertTrue(screen.app.buttons["rings"].waitForExistence(timeout: 10))
        for _ in 0..<40 where !last.exists { screen.app.swipeUp(velocity: .fast) }
        XCTAssertTrue(last.exists)
        screen.photo("many")
    }

    func testBrokenDatabaseIsExplained() {
        let screen = Screen(self, demo: "broken")
        screen.see("Дневник не открылся")
        screen.see("Попробовать ещё раз")
    }
}
