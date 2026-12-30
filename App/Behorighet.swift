import AppKit
import ApplicationServices

/// Behörigheten att styra andra appar. Från macOS 27.3 ges den för alla appar eller för utvalda, och
/// Fönsterplats fungerar med båda. Äldre macOS har bara en behörighet för allt.
enum Behorighet {
    static func far(styra app: NSRunningApplication?) -> Bool {
        guard let id = app?.bundleIdentifier else { return false }
        return kontrollera([id], fraga: false)
    }

    /// Ber om lov för apparna. Sedan macOS 27.3 visas ofta ingen fråga från systemet, så vägen till
    /// inställningen visas i en egen ruta. Äldre macOS har en egen fråga som räcker.
    static func be(om appar: [NSRunningApplication]) {
        let id = appar.compactMap(\.bundleIdentifier)
        guard !id.isEmpty else { return }
        NSLog("Fönsterplats: får inte styra %@", id.joined(separator: ", "))
        _ = kontrollera(id, fraga: true)
        guard #available(macOS 27.3, *) else { return }
        let r = ruta(for: appar.compactMap(\.localizedName))
        NSApp.activate()
        if r.runModal() == .alertFirstButtonReturn {
            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
        } else {
            appar.first?.activate()
        }
    }

    static func ruta(for namn: [String]) -> NSAlert {
        let lista = ListFormatter()
        lista.locale = Locale(identifier: "sv_SE")
        let vilka = lista.string(from: namn) ?? namn.joined(separator: ", ")
        let r = NSAlert()
        r.messageText = "Fönsterplats får inte flytta fönster i \(vilka) än"
        r.informativeText = """
            Så här tillåter du det en gång för alla appar:

            1. Klicka på + under listan och välj Fönsterplats. Finns appen redan där tar du först bort den med −.
            2. Välj Förbigå systemskydd.
            3. Klicka på OK på alla rader och sedan på knappen längst ned.

            macOS har ingen mindre behörighet för att flytta fönster i alla appar, så rutan räknar upp mycket annat. \
            Fönsterplats läser bara var fönstren ligger och flyttar dem.

            Vill du bara tillåta några appar väljer du Välj appar i steg 2.
            """
        r.addButton(withTitle: "Öppna inställningen")
        r.addButton(withTitle: "Inte nu")
        return r
    }

    private static func kontrollera(_ id: [String], fraga: Bool) -> Bool {
        var val: [String: Any] = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: fraga]
        if #available(macOS 27.3, *) {
            val[kAXTrustedCheckOptionTargetBundleIdentifier as String] = id
        }
        return AXIsProcessTrustedWithOptions(val as CFDictionary)
    }
}
