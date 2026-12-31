import Foundation
import Testing

@testable import KBJUCore

struct MealTimeTests {
    @Test(arguments: [
        ("03:59", Meal.snack), ("04:00", .breakfast), ("10:59", .breakfast), ("11:00", .lunch),
        ("15:59", .lunch), ("16:00", .snack), ("17:00", .dinner), ("22:59", .dinner),
        ("23:00", .snack),
    ])
    func mealFollowsLocalHour(time: String, expected: Meal) throws {
        let seoul = try #require(TimeZone(identifier: "Asia/Seoul"))

        #expect(
            Meal.suggested(at: date("2026-12-31T\(time):00+09:00"), timeZone: seoul) == expected)
    }

    @Test func sameMomentIsAnotherMealInAnotherZone() throws {
        let moment = date("2026-12-31T08:00:00+09:00")

        #expect(Meal.suggested(at: moment, timeZone: .gmt) == .snack)
    }
}
