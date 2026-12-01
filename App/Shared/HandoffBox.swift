import Foundation
import Security
import DictationCore

/// The one place the app and the keyboard share (0.4): a keychain item in the app's own keychain group.
/// No App Group needed (those cannot be registered with the upload key). The keyboard needs Allow Full Access.
enum HandoffBox {
    static let group = "D24ENP83QQ.com.schabbauer.AMSDictationCompanion"
    private static let account = "keyboardHandoff"

    private static var base: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: "AMSDictationCompanion",
         kSecAttrAccount as String: account,
         kSecAttrAccessGroup as String: group]
    }

    @discardableResult
    static func put(_ handoff: KeyboardHandoff) -> Bool {
        SecItemDelete(base as CFDictionary)
        var item = base
        item[kSecValueData as String] = handoff.encoded()
        item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        return SecItemAdd(item as CFDictionary, nil) == errSecSuccess
    }

    static func peek() -> KeyboardHandoff? {
        var query = base
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess else { return nil }
        return KeyboardHandoff.decode(result as? Data)
    }

    /// The waiting text, taken out so it is put in only once. An old one is dropped and nil comes back.
    static func take(now: Date = Date()) -> KeyboardHandoff? {
        guard let handoff = peek() else { return nil }
        SecItemDelete(base as CFDictionary)
        return handoff.isFresh(now: now) ? handoff : nil
    }
}
