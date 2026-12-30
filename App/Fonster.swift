import AppKit
import ApplicationServices
import Karna

/// Ett fönster i någon app, via hjälpmedelsgränssnittet. Rutor har origo uppe till vänster på huvudskärmen.
struct Fonster: Equatable {
    let element: AXUIElement
    let pid: pid_t

    static func == (a: Fonster, b: Fonster) -> Bool { CFEqual(a.element, b.element) }

    /// Fönstret som tar emot tangenterna i den främsta appen.
    static func aktivt() -> Fonster? {
        guard let app = NSWorkspace.shared.frontmostApplication else { return nil }
        let pid = app.processIdentifier
        let appElement = element(for: pid)
        for namn in [kAXFocusedWindowAttribute, kAXMainWindowAttribute] {
            if let v = varde(appElement, namn), CFGetTypeID(v) == AXUIElementGetTypeID() {
                let f = Fonster(element: v as! AXUIElement, pid: pid)
                if f.garAttFlytta { return f }
            }
        }
        return nil
    }

    static func alla(i pid: pid_t) -> [Fonster] {
        let lista = varde(element(for: pid), kAXWindowsAttribute) as? [AXUIElement] ?? []
        return lista.map { Fonster(element: $0, pid: pid) }
    }

    /// Synliga vanliga fönster på det aktiva skrivbordet, det främsta först.
    static func synliga(max: Int = 40) -> [Fonster] {
        let val: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        guard let lista = CGWindowListCopyWindowInfo(val, kCGNullWindowID) as? [[String: Any]] else { return [] }
        let jag = ProcessInfo.processInfo.processIdentifier
        var kvar: [pid_t: [(Fonster, CGRect)]] = [:]
        var svar: [Fonster] = []
        for info in lista {
            guard svar.count < max,
                  info[kCGWindowLayer as String] as? Int == 0,
                  (info[kCGWindowAlpha as String] as? Double ?? 1) > 0.01,
                  let pid = info[kCGWindowOwnerPID as String] as? pid_t, pid != jag,
                  let b = info[kCGWindowBounds as String] as? NSDictionary,
                  let ruta = CGRect(dictionaryRepresentation: b), ruta.width > 100, ruta.height > 80
            else { continue }
            if kvar[pid] == nil {
                kvar[pid] = alla(i: pid).compactMap { f in
                    guard f.garAttFlytta, let r = f.ruta else { return nil }
                    return (f, r)
                }
            }
            // Fönsterlistan och hjälpmedelsgränssnittet delar inget id, så fönstren paras ihop på läget.
            if let i = kvar[pid]!.firstIndex(where: { Geometri.lika($0.1, ruta) }) {
                svar.append(kvar[pid]!.remove(at: i).0)
            }
        }
        return svar
    }

    /// Apparna som har vanliga fönster framme. Kräver ingen behörighet.
    static func apparPaSkarmen() -> [NSRunningApplication] {
        let val: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        let lista = CGWindowListCopyWindowInfo(val, kCGNullWindowID) as? [[String: Any]] ?? []
        let pid = Set(lista.filter { $0[kCGWindowLayer as String] as? Int == 0 }
            .compactMap { $0[kCGWindowOwnerPID as String] as? pid_t })
        return NSWorkspace.shared.runningApplications.filter {
            pid.contains($0.processIdentifier) && $0.activationPolicy == .regular
        }
    }

    var ruta: CGRect? {
        guard let p = Self.varde(element, kAXPositionAttribute), CFGetTypeID(p) == AXValueGetTypeID(),
              let s = Self.varde(element, kAXSizeAttribute), CFGetTypeID(s) == AXValueGetTypeID() else { return nil }
        var punkt = CGPoint.zero, storlek = CGSize.zero
        guard AXValueGetValue(p as! AXValue, .cgPoint, &punkt),
              AXValueGetValue(s as! AXValue, .cgSize, &storlek) else { return nil }
        return CGRect(origin: punkt, size: storlek)
    }

    /// Dialogrutor, paletter, minimerade fönster och helskärm lämnas i fred.
    var garAttFlytta: Bool {
        guard Self.varde(element, kAXSubroleAttribute) as? String == kAXStandardWindowSubrole,
              Self.varde(element, kAXMinimizedAttribute) as? Bool != true,
              Self.varde(element, "AXFullScreen") as? Bool != true else { return false }
        var gar = DarwinBoolean(false)
        return AXUIElementIsAttributeSettable(element, kAXPositionAttribute as CFString, &gar) == .success && gar.boolValue
    }

    /// Flyttar fönstret och ger tillbaka rutan det faktiskt fick.
    @discardableResult
    func flytta(till mal: CGRect, yta: CGRect) -> CGRect? {
        // Chrome med flera glider långsamt på plats när en skärmläsare tros vara igång. Slå av det så länge.
        let app = Self.element(for: pid)
        let utokat = "AXEnhancedUserInterface"
        let varPa = Self.varde(app, utokat) as? Bool == true
        if varPa { AXUIElementSetAttributeValue(app, utokat as CFString, kCFBooleanFalse) }
        defer { if varPa { AXUIElementSetAttributeValue(app, utokat as CFString, kCFBooleanTrue) } }

        // Storleken två gånger: macOS begränsar den efter skärmen fönstret står på just då.
        satt(storlek: mal.size)
        satt(lage: mal.origin)
        satt(storlek: mal.size)
        guard let fick = ruta else { return nil }
        let punkt = Geometri.hallInne(fick, i: yta)
        if abs(punkt.x - fick.minX) > 1 || abs(punkt.y - fick.minY) > 1 {
            satt(lage: punkt)
            return ruta
        }
        return fick
    }

    private func satt(storlek: CGSize) {
        var s = storlek
        if let v = AXValueCreate(.cgSize, &s) { AXUIElementSetAttributeValue(element, kAXSizeAttribute as CFString, v) }
    }

    private func satt(lage: CGPoint) {
        var p = lage
        if let v = AXValueCreate(.cgPoint, &p) { AXUIElementSetAttributeValue(element, kAXPositionAttribute as CFString, v) }
    }

    private static func element(for pid: pid_t) -> AXUIElement {
        let e = AXUIElementCreateApplication(pid)
        // En app som har hängt sig får inte låsa Fönsterplats.
        AXUIElementSetMessagingTimeout(e, 0.5)
        return e
    }

    private static func varde(_ e: AXUIElement, _ namn: String) -> CFTypeRef? {
        var v: CFTypeRef?
        return AXUIElementCopyAttributeValue(e, namn as CFString, &v) == .success ? v : nil
    }
}
