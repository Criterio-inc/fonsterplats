import AppKit
import Karna

/// En inkopplad skärm med sin arbetsyta, origo uppe till vänster.
struct Skarm {
    let id: String
    let namn: String
    let hela: CGRect
    let yta: CGRect
    let nsSkarm: NSScreen

    static func alla() -> [Skarm] {
        guard let huvud = NSScreen.screens.first else { return [] }
        return NSScreen.screens.map { s in
            Skarm(id: uuid(s), namn: s.localizedName,
                  hela: Geometri.vand(s.frame, huvudhojd: huvud.frame.height),
                  yta: Geometri.vand(s.visibleFrame, huvudhojd: huvud.frame.height), nsSkarm: s)
        }
    }

    /// Samma skärm har samma uuid nästa gång den kopplas in, till skillnad från skärmnumret.
    private static func uuid(_ s: NSScreen) -> String {
        let nr = s.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID ?? 0
        guard let u = CGDisplayCreateUUIDFromDisplayID(nr)?.takeRetainedValue(),
              let text = CFUUIDCreateString(nil, u) else { return s.localizedName }
        return text as String
    }
}

/// Det som sparas mellan starterna.
enum Installningar {
    private static let skarmnyckel = "skarmval", mellanrumsnyckel = "mellanrum"

    static func val(for s: Skarm) -> Skarmval {
        sparade[s.id] ?? Skarmval(layout: .forval(for: s.hela.size))
    }

    static func spara(_ val: Skarmval, for s: Skarm) {
        var alla = sparade
        alla[s.id] = val
        UserDefaults.standard.set(try? JSONEncoder().encode(alla), forKey: skarmnyckel)
    }

    private static var sparade: [String: Skarmval] {
        guard let d = UserDefaults.standard.data(forKey: skarmnyckel) else { return [:] }
        return (try? JSONDecoder().decode([String: Skarmval].self, from: d)) ?? [:]
    }

    static var mellanrum: CGFloat {
        get { UserDefaults.standard.object(forKey: mellanrumsnyckel) as? Double ?? 8 }
        set { UserDefaults.standard.set(Double(newValue), forKey: mellanrumsnyckel) }
    }
}
