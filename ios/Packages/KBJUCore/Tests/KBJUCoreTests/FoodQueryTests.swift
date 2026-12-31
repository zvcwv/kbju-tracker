import Foundation
import Testing

@testable import KBJUCore

struct FoodQueryTests {
    /// Подсказки нужны к тому блюду, которое пользователь печатает сейчас.
    @Test(arguments: [
        ("рис", "рис", nil as Decimal?),
        ("2 яйца, рис 200 г", "рис", 200),
        ("рис 200г и кимчи", "кимчи", nil),
        ("рис\nмолоко 250 мл", "молоко", 250),
        ("сыр 30,5 гр", "сыр", Decimal(string: "30.5")),
        ("신라면 120g", "신라면", 120),
        ("2 яйца", "яйца", nil),
        ("рис, ", "", nil),
        ("", "", nil),
    ])
    func lastDishIsSearched(text: String, name: String, amount: Decimal?) {
        let query = FoodQuery(text)

        #expect(query.name == name)
        #expect(query.amount == amount)
    }

    /// Буквы внутри слова это не единица: «7 гранатов» не 7 граммов.
    @Test func unitMustBeWholeWord() {
        #expect(FoodQuery("7 гранатов").amount == nil)
        #expect(FoodQuery("7 гранатов").name == "гранатов")
    }
}
