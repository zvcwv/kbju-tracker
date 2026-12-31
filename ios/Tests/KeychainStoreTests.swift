import Foundation
import KBJUCore
import Security
import Testing

struct KeychainStoreTests {
    @Test func savesReplacesAndDeletes() throws {
        let store = KeychainStore(service: "kbju-tests-\(UUID().uuidString)")
        defer { try? store.delete(.geminiKey) }

        #expect(try store.read(.geminiKey) == nil)
        try store.save("test-value-1", for: .geminiKey)
        try store.save("test-value-2", for: .geminiKey)
        #expect(try store.read(.geminiKey) == "test-value-2")
        try store.delete(.geminiKey)
        try store.delete(.geminiKey)
        #expect(try store.read(.geminiKey) == nil)
    }

    /// Ключ не должен попасть в копию телефона и на другое устройство.
    @Test func secretStaysOnThisDevice() throws {
        let service = "kbju-tests-\(UUID().uuidString)"
        let store = KeychainStore(service: service)
        defer { try? store.delete(.geminiKey) }
        try store.save("test-value", for: .geminiKey)

        var result: CFTypeRef?
        let query: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword, kSecAttrService: service,
            kSecReturnAttributes: true,
        ]
        #expect(SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess)
        let attributes = try #require(result as? [CFString: Any])
        #expect(
            attributes[kSecAttrAccessible] as? String
                == kSecAttrAccessibleWhenUnlockedThisDeviceOnly as String)
    }
}
