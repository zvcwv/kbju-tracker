/// Модели с бесплатным тарифом. Имена живут только тут.
public enum GeminiModel: String, Sendable, CaseIterable {
    case flash36 = "gemini-3.6-flash"
    case flash38 = "gemini-3.8-flash"
    case flashLite35 = "gemini-3.5-flash-lite"

    public static let standard = GeminiModel.flash36

    public var title: String {
        switch self {
        case .flash36: "Gemini 3.6 Flash"
        case .flash38: "Gemini 3.8 Flash"
        case .flashLite35: "Gemini 3.5 Flash-Lite"
        }
    }
}
