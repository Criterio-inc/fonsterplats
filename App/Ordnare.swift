import AppKit
import Karna

/// Utför åtgärderna och minns var fönstren lades, så att de följer med när layouten ändras.
final class Ordnare {
    private struct Placering {
        let fonster: Fonster
        var skarm: String
        var plats: Plats
        /// Rutan fönstret fick. Har den ändrats har någon flyttat fönstret för hand, och då släpps det.
        var ruta: CGRect
    }

    private var placeringar: [Placering] = []
    private let skylt = Skylt()

    func utfor(_ a: Atgard) {
        switch a {
        case .del1: placera(.del(0))
        case .del2: placera(.del(1))
        case .del3: placera(.del(2))
        case .forstaTva: placera(.forstaTva)
        case .sistaTva: placera(.sistaTva)
        case .ordna: ordnaAlla()
        case .layout: if let s = aktivSkarm() { valj(Installningar.val(for: s).layout.nasta, pa: s) }
        case .vanster: bytSkarm(-1)
        case .hoger: bytSkarm(1)
        case .bredare: andraBredd(0.05)
        case .smalare: andraBredd(-0.05)
        }
    }

    // MARK: Åtgärderna

    private func placera(_ plats: Plats) {
        guard let (f, s) = aktivt() else { return NSSound.beep() }
        let val = Installningar.val(for: s)
        // Layouten har bara två delar: visa vilka som finns i stället för att gissa.
        if case .del(let i) = plats, i >= val.layout.antal {
            NSSound.beep()
            return skylt.visa(val, pa: s)
        }
        if !lagg(f, plats, pa: s) { NSSound.beep() }
    }

    func ordnaAlla() {
        let skarmar = Skarm.alla()
        var perSkarm: [Int: [(Fonster, CGRect)]] = [:]
        for f in Fonster.synliga() {
            guard let r = f.ruta, let i = Geometri.skarm(for: r, bland: skarmar.map(\.hela)) else { continue }
            perSkarm[i, default: []].append((f, r))
        }
        if perSkarm.isEmpty { NSSound.beep() }
        for (i, fonster) in perSkarm {
            let val = Installningar.val(for: skarmar[i])
            for (nr, del) in val.fordela(fonster.map(\.1)).enumerated() {
                _ = lagg(fonster[nr].0, .del(del), pa: skarmar[i])
            }
        }
    }

    func valj(_ layout: Layout, pa s: Skarm) {
        var val = Installningar.val(for: s)
        val.layout = layout
        spara(val, pa: s)
    }

    func aterstallBredder(pa s: Skarm) {
        var val = Installningar.val(for: s)
        val.andelar = [:]
        spara(val, pa: s)
    }

    func mellanrumAndrat() {
        for s in Skarm.alla() { laggOm(pa: s) }
    }

    private func bytSkarm(_ steg: Int) {
        let skarmar = Skarm.alla()
        guard skarmar.count > 1, let (f, fran) = aktivt(), let r = f.ruta,
              let i = skarmar.firstIndex(where: { $0.id == fran.id }) else { return NSSound.beep() }
        let mal = skarmar[Geometri.granne(till: i, steg: steg, bland: skarmar.map(\.hela))]
        let plats = placering(for: f, ruta: r)?.plats
            ?? .del(Installningar.val(for: fran).narmasteDel(till: r, i: fran.yta))
        if !lagg(f, plats, pa: mal) { NSSound.beep() }
    }

    private func andraBredd(_ steg: CGFloat) {
        guard let s = aktivSkarm() else { return }
        var val = Installningar.val(for: s)
        guard val.andra(steg: steg) else {
            NSSound.beep()
            return skylt.visa(val, pa: s)
        }
        spara(val, pa: s)
    }

    // MARK: Gemensamt

    private func spara(_ val: Skarmval, pa s: Skarm) {
        Installningar.spara(val, for: s)
        laggOm(pa: s)
        skylt.visa(val, pa: s)
    }

    @discardableResult
    func lagg(_ f: Fonster, _ plats: Plats, pa s: Skarm) -> Bool {
        let mal = Installningar.val(for: s).ruta(for: plats, i: s.yta, mellanrum: Installningar.mellanrum)
        placeringar.removeAll { $0.fonster == f }
        guard let fick = f.flytta(till: mal, yta: s.yta) else { return false }
        placeringar.append(Placering(fonster: f, skarm: s.id, plats: plats, ruta: fick))
        return true
    }

    /// Fönstren som ligger där Fönsterplats lade dem följer med till den nya indelningen.
    private func laggOm(pa s: Skarm) {
        placeringar.removeAll { p in
            guard let r = p.fonster.ruta else { return true }
            return !Geometri.lika(r, p.ruta)
        }
        for p in placeringar where p.skarm == s.id && p.fonster.garAttFlytta { lagg(p.fonster, p.plats, pa: s) }
    }

    private func placering(for f: Fonster, ruta: CGRect) -> Placering? {
        placeringar.first { $0.fonster == f && Geometri.lika($0.ruta, ruta) }
    }

    private func aktivt() -> (Fonster, Skarm)? {
        guard let f = Fonster.aktivt(), let r = f.ruta else { return nil }
        let skarmar = Skarm.alla()
        guard let i = Geometri.skarm(for: r, bland: skarmar.map(\.hela)) else { return nil }
        return (f, skarmar[i])
    }

    /// Skärmen med det aktiva fönstret, annars den som musen är på.
    private func aktivSkarm() -> Skarm? {
        if let (_, s) = aktivt() { return s }
        let mus = NSEvent.mouseLocation
        let alla = Skarm.alla()
        return alla.first { $0.nsSkarm.frame.contains(mus) } ?? alla.first
    }
}
