import AppKit
import Karna

/// Prov utan att röra någon annans fönster.
///   Fönsterplats --prov-bild <mapp>   ritar skyltarna för alla layouter, ljust och mörkt
///   Fönsterplats --prov-fonster       öppnar ett eget fönster och lägger det i alla delar på alla skärmar
enum Prov {
    static func kor(_ arg: [String]) -> Bool {
        if let i = arg.firstIndex(of: "--prov-bild"), i + 1 < arg.count {
            let mapp = URL(fileURLWithPath: arg[i + 1])
            bilder(till: mapp)
            ruta(till: mapp)
            exit(0)
        }
        if arg.contains("--prov-fonster") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { fonster() }
            return true
        }
        return false
    }

    /// Ett fönster som inte går att göra smalt bredvid ett vanligt, som Finder bredvid mejlen på en laptop.
    private static func tvaFonster(_ a: NSWindow, _ fa: Fonster) -> Int {
        a.contentMinSize = CGSize(width: 100, height: 100)
        let b = NSWindow(contentRect: CGRect(x: 300, y: 300, width: 700, height: 300),
                         styleMask: [.titled, .closable, .resizable, .miniaturizable], backing: .buffered, defer: false)
        b.isReleasedWhenClosed = false
        b.orderFrontRegardless()
        func vanta() { RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.05)) }
        vanta()
        let jag = ProcessInfo.processInfo.processIdentifier
        guard let fb = Fonster.alla(i: jag).first(where: { $0.garAttFlytta && $0 != fa }) else { return 1 }
        var fel = 0
        for s in Skarm.alla() {
            for l in [Layout.tvaDelar, .bredMitt, .storVanster] {
                let del = (s.yta.width - 24) * (l == .tvaDelar ? 1.0 / 3 : l == .bredMitt ? 0.25 : 0.5)
                b.contentMinSize = CGSize(width: (del + 75).rounded(), height: 100)
                for ordning in [[(fa, 0), (fb, 1)], [(fb, 1), (fa, 0)]] {
                    let o = Ordnare { _ in Skarmval(layout: l) }
                    o.efterFlytt = vanta
                    // I bred mitt är delen till höger den smala.
                    for (f, d) in ordning { o.lagg(f, .del(d == 1 && l == .bredMitt ? 2 : l == .bredMitt ? 1 : d), pa: s) }
                    guard let ra = fa.ruta, let rb = fb.ruta else { return fel + 1 }
                    let ok = !ra.intersects(rb) && rb.width >= b.contentMinSize.width - 1
                        && abs(rb.minX - ra.maxX - Installningar.mellanrum) <= 2 && s.yta.contains(rb) && s.yta.contains(ra)
                    print("\(ok ? "ok " : "FEL") \(s.namn) \(l.namn): \(Int(ra.width)) + \(Int(rb.width)) punkter")
                    if !ok { fel += 1; print("   \(ra) \(rb)") }
                }
            }
        }
        return fel
    }

    private static func bilder(till mapp: URL) {
        for (lage, utseende) in [("ljust", NSAppearance.Name.aqua), ("morkt", .darkAqua)] {
            for l in Layout.allCases {
                let vy = Skyltvy(val: Skarmval(layout: l), proportion: l == .tvaDelar ? 1512.0 / 950 : 3440.0 / 1353)
                vy.appearance = NSAppearance(named: utseende)
                guard let rep = vy.bitmapImageRepForCachingDisplay(in: vy.bounds) else { exit(1) }
                vy.cacheDisplay(in: vy.bounds, to: rep)
                try? rep.representation(using: .png, properties: [:])?
                    .write(to: mapp.appendingPathComponent("skylt-\(l.rawValue)-\(lage).png"))
            }
        }
    }

    private static func ruta(till mapp: URL) {
        let r = Behorighet.ruta(for: ["Google Chrome"])
        r.layout()
        guard let vy = r.window.contentView, let rep = vy.bitmapImageRepForCachingDisplay(in: vy.bounds) else { exit(1) }
        vy.cacheDisplay(in: vy.bounds, to: rep)
        try? rep.representation(using: .png, properties: [:])?.write(to: mapp.appendingPathComponent("behorighet.png"))
    }

    private static func fonster() {
        let f = NSWindow(contentRect: CGRect(x: 200, y: 200, width: 500, height: 300),
                         styleMask: [.titled, .closable, .resizable, .miniaturizable], backing: .buffered, defer: false)
        f.title = "Fönsterplats prov"
        f.isReleasedWhenClosed = false
        f.orderFrontRegardless()
        print("Hjälpmedel: \(AXIsProcessTrusted())")
        guard let eget = Fonster.alla(i: ProcessInfo.processInfo.processIdentifier).first(where: \.garAttFlytta) else {
            print("FEL: kom inte åt det egna fönstret")
            exit(2)
        }
        var fel = 0, antal = 0
        for minsta in [CGSize(width: 100, height: 100), CGSize(width: 900, height: 100)] {
            f.contentMinSize = minsta
            for s in Skarm.alla() {
                for l in Layout.allCases {
                    let val = Skarmval(layout: l)
                    for p in (0..<l.antal).map({ Plats.del($0) }) + [.forstaTva, .sistaTva] {
                        let mal = val.ruta(for: p, i: s.yta, mellanrum: 8)
                        let fick = eget.flytta(till: mal, yta: s.yta) ?? .null
                        antal += 1
                        // Som i verkligheten: händelseslingan hinner gå mellan två tryckningar.
                        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.05))
                        let ok = minsta.width > mal.width ? s.yta.insetBy(dx: -1, dy: -1).contains(fick) : Geometri.lika(mal, fick, tolerans: 1)
                        if !ok { fel += 1; print("FEL \(s.namn) \(l.namn) \(p): ville \(mal), fick \(fick)") }
                    }
                }
            }
        }
        fel += tvaFonster(f, eget)
        print("\(antal) flyttar, \(fel) fel")
        exit(fel == 0 ? 0 : 1)
    }
}
