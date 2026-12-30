import AppKit
import Karna
import ServiceManagement

final class AppDelegat: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusrad: NSStatusItem!
    private let ordnare = Ordnare()
    private var kortkommandon: Kortkommandon!
    private var upptagna: [Atgard] = []
    private var behorighetsklocka: Timer?
    private let harSattInloggningNyckel = "harSattInloggning"

    func applicationDidFinishLaunching(_ notification: Notification) {
        if Prov.kor(CommandLine.arguments) { return }
        guard !annatExemplarFinns() else { exit(0) }

        statusrad = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        let ikon = Layoutbild.bild(Skarmval(layout: .bredMitt), storlek: NSSize(width: 18, height: 14))
        ikon.accessibilityDescription = "Fönsterplats"
        statusrad.button?.image = ikon
        let meny = NSMenu()
        meny.autoenablesItems = false
        meny.delegate = self
        statusrad.menu = meny

        kortkommandon = Kortkommandon { [weak self] in self?.utfor($0) }
        upptagna = kortkommandon.registrera()
        print("Fönsterplats: \(Atgard.allCases.count - upptagna.count) av \(Atgard.allCases.count) kortkommandon registrerade")
        startaVidInloggningForstaGangen()

        if !AXIsProcessTrusted() { beOmBehorighet() }
        print("Fönsterplats: hjälpmedel är \(AXIsProcessTrusted() ? "på" : "av")")
    }

    private func annatExemplarFinns() -> Bool {
        guard let id = Bundle.main.bundleIdentifier else { return false }
        return NSRunningApplication.runningApplications(withBundleIdentifier: id)
            .contains { $0.processIdentifier != ProcessInfo.processInfo.processIdentifier }
    }

    private func utfor(_ a: Atgard) {
        guard AXIsProcessTrusted() else { return beOmBehorighet() }
        ordnare.utfor(a)
    }

    // MARK: Behörigheten

    /// macOS egen ruta, med en knapp till rätt ställe i Systeminställningar.
    private func beOmBehorighet() {
        let nyckel = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        _ = AXIsProcessTrustedWithOptions([nyckel: true] as CFDictionary)
        guard behorighetsklocka == nil else { return }
        behorighetsklocka = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] t in
            guard AXIsProcessTrusted() else { return }
            print("Fönsterplats: hjälpmedel slogs på")
            t.invalidate()
            self?.behorighetsklocka = nil
        }
    }

    @objc private func oppnaBehorighet() {
        beOmBehorighet()
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
    }

    // MARK: Menyn

    func menuNeedsUpdate(_ meny: NSMenu) {
        meny.removeAllItems()
        let far = AXIsProcessTrusted()
        if !far {
            lagg(i: meny, "Slå på Fönsterplats under Hjälpmedel …", #selector(oppnaBehorighet))
            meny.addItem(.separator())
        }
        for (nr, a) in Atgard.allCases.enumerated() {
            if [Atgard.forstaTva, .ordna, .vanster, .bredare].contains(a) { meny.addItem(.separator()) }
            let upptagen = upptagna.contains(a)
            let rad = lagg(i: meny, a.titel + (upptagen ? " (tangenten är upptagen)" : ""), #selector(utforFranMeny(_:)))
            rad.tag = nr
            rad.isEnabled = far && !([.vanster, .hoger].contains(a) && NSScreen.screens.count < 2)
            if !upptagen {
                rad.keyEquivalent = a.menytecken
                rad.keyEquivalentModifierMask = [.control, .option]
            }
        }
        meny.addItem(.separator())
        for s in Skarm.alla() {
            let val = Installningar.val(for: s)
            let rad = NSMenuItem(title: "\(s.namn): \(val.layout.namn)", action: nil, keyEquivalent: "")
            let under = NSMenu()
            for l in Layout.allCases {
                let v = NSMenuItem(title: l.namn, action: #selector(valjLayout(_:)), keyEquivalent: "")
                v.target = self
                v.representedObject = [s.id, l.rawValue]
                v.state = l == val.layout ? .on : .off
                v.image = Layoutbild.bild(Skarmval(layout: l, andelar: val.andelar), storlek: NSSize(width: 26, height: 15))
                under.addItem(v)
            }
            under.addItem(.separator())
            let a = NSMenuItem(title: "Återställ bredderna", action: #selector(aterstall(_:)), keyEquivalent: "")
            a.target = self
            a.representedObject = [s.id]
            under.addItem(a)
            rad.submenu = under
            meny.addItem(rad)
        }
        meny.addItem(.separator())
        lagg(i: meny, "Mellanrum mellan fönstren", #selector(vaxlaMellanrum)).state = Installningar.mellanrum > 0 ? .on : .off
        lagg(i: meny, "Starta vid inloggning", #selector(vaxlaInloggning)).state =
            SMAppService.mainApp.status == .enabled ? .on : .off
        meny.addItem(.separator())
        lagg(i: meny, "Om Fönsterplats", #selector(visaOm))
        meny.addItem(NSMenuItem(title: "Avsluta Fönsterplats", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
    }

    @discardableResult
    private func lagg(i meny: NSMenu, _ titel: String, _ atgard: Selector) -> NSMenuItem {
        let rad = NSMenuItem(title: titel, action: atgard, keyEquivalent: "")
        rad.target = self
        meny.addItem(rad)
        return rad
    }

    @objc private func utforFranMeny(_ rad: NSMenuItem) {
        let a = Atgard.allCases[rad.tag]
        DispatchQueue.main.async { [weak self] in self?.utfor(a) }
    }

    private func skarm(_ rad: NSMenuItem) -> (Skarm, [String])? {
        guard let v = rad.representedObject as? [String], let s = Skarm.alla().first(where: { $0.id == v[0] }) else { return nil }
        return (s, v)
    }

    @objc private func valjLayout(_ rad: NSMenuItem) {
        guard let (s, v) = skarm(rad), let l = Layout(rawValue: v[1]) else { return }
        ordnare.valj(l, pa: s)
    }

    @objc private func aterstall(_ rad: NSMenuItem) {
        if let (s, _) = skarm(rad) { ordnare.aterstallBredder(pa: s) }
    }

    @objc private func vaxlaMellanrum() {
        Installningar.mellanrum = Installningar.mellanrum > 0 ? 0 : 8
        ordnare.mellanrumAndrat()
    }

    @objc private func visaOm() {
        NSApp.activate()
        NSApp.orderFrontStandardAboutPanel(nil)
    }

    // MARK: Inloggning

    private func startaVidInloggningForstaGangen() {
        guard !UserDefaults.standard.bool(forKey: harSattInloggningNyckel),
              Bundle.main.bundleURL.path.hasPrefix("/Applications/") else { return }
        UserDefaults.standard.set(true, forKey: harSattInloggningNyckel)
        try? SMAppService.mainApp.register()
    }

    @objc private func vaxlaInloggning() {
        do {
            if SMAppService.mainApp.status == .enabled { try SMAppService.mainApp.unregister() }
            else { try SMAppService.mainApp.register() }
        } catch {
            NSApp.activate()
            NSAlert(error: error).runModal()
        }
    }
}
