import Foundation
import Testing

@testable import KBJUCore

struct SecretStoreTests {
    @Test func savesReplacesAndDeletes() throws {
        let store: any SecretStore = InMemorySecretStore()

        #expect(try store.read(.geminiKey) == nil)
        try store.save("first", for: .geminiKey)
        try store.save("second", for: .geminiKey)
        #expect(try store.read(.geminiKey) == "second")
        try store.delete(.geminiKey)
        try store.delete(.geminiKey)
        #expect(try store.read(.geminiKey) == nil)
    }

    @Test(arguments: [
        ("  AIzaTest_-123\n", "AIzaTest_-123"), ("", nil), ("   ", nil), ("два слова", nil),
        ("abc def", nil), ("abc\r\nX-Evil: 1", nil), ("ключ", nil),
    ])
    func keyIsCleaned(input: String, expected: String?) {
        #expect(GeminiKey.cleaned(input) == expected)
    }

    @Test func onlyLastFourCharactersAreShown() {
        #expect(GeminiKey.masked("AIzaSecret9876") == "••••9876")
        // Слишком короткий ключ был бы виден целиком.
        #expect(GeminiKey.masked("9876") == "••••")
    }
}
