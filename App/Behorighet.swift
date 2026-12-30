import AppKit
import ApplicationServices

/// Behörigheten att styra andra appar. Från macOS 27.3 går den att ge för en app i taget, och Fönsterplats
/// ber aldrig om mer än de appar vars fönster ska flyttas. Äldre macOS har bara en behörighet för allt.
enum Behorighet {
    static func far(styra app: NSRunningApplication?) -> Bool {
        guard let id = app?.bundleIdentifier else { return false }
        return kontrollera([id], fraga: false)
    }

    /// macOS egen fråga om de appar som inte är tillåtna än. Svaret kommer senare.
    static func be(om appar: [NSRunningApplication]) {
        let id = appar.compactMap(\.bundleIdentifier)
        if !id.isEmpty { _ = kontrollera(id, fraga: true) }
    }

    private static func kontrollera(_ id: [String], fraga: Bool) -> Bool {
        var val: [String: Any] = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: fraga]
        if #available(macOS 27.3, *) {
            val[kAXTrustedCheckOptionTargetBundleIdentifier as String] = id
        }
        return AXIsProcessTrustedWithOptions(val as CFDictionary)
    }
}
