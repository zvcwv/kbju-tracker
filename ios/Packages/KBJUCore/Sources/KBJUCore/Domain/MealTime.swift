import Foundation

extension Meal {
    /// Приём пищи по часам телефона. Это подсказка: на экране его можно поменять.
    public static func suggested(at date: Date, timeZone: TimeZone) -> Meal {
        switch Calendar.gregorian(timeZone).component(.hour, from: date) {
        case 4..<11: .breakfast
        case 11..<16: .lunch
        case 17..<23: .dinner
        default: .snack
        }
    }
}
