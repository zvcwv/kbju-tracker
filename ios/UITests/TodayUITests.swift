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

    func testBrokenDatabaseIsExplained() {
        let screen = Screen(self, demo: "broken")
        screen.see("Дневник не открылся")
        screen.see("Попробовать ещё раз")
    }
}
