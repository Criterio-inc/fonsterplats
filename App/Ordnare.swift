import AppKit
import Karna

/// Utför åtgärderna och minns var fönstren lades, så att de följer med när layouten ändras.
final class Ordnare {
    private struct Placering {
        let fonster: Fonster
        let skarm: String
        let plats: Plats
        /// Rutan fönstret skulle få. Nil innan det har flyttats.
        var mal: CGRect?
        /// Rutan fönstret fick. Har den ändrats har någon flyttat fönstret för hand, och då släpps det.
        var ruta: CGRect
        /// Det minsta fönstret går att göra, känt först när det har vägrat krympa. Noll annars.
        var minsta = CGSize.zero
    }

    /// I den ordning fönstren lades på plats.
    private var placeringar: [Placering] = []
    private let skylt = Skylt()
    private let val: (Skarm) -> Skarmval
    /// Körs efter varje flytt. Bara för provet, vars egna fönster behöver händelseslingan emellan.
    var efterFlytt: () -> Void = {}

    init(val: @escaping (Skarm) -> Skarmval = Installningar.val) { self.val = val }

    func utfor(_ a: Atgard) {
        switch a {
        case .del1: placera(.del(0))
        case .del2: placera(.del(1))
        case .del3: placera(.del(2))
        case .forstaTva: placera(.forstaTva)
        case .sistaTva: placera(.sistaTva)
        case .ordna: ordnaAlla()
        case .layout: if let s = aktivSkarm() { valj(val(s).layout.nasta, pa: s) }
        case .vanster: bytSkarm(-1)
        case .hoger: bytSkarm(1)
        case .bredare: andraBredd(0.05)
        case .smalare: andraBredd(-0.05)
        }
    }

    // MARK: Åtgärderna

    private func placera(_ plats: Plats) {
        guard let (f, s) = aktivt() else { return NSSound.beep() }
        let val = self.val(s)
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
            let val = self.val(skarmar[i])
            lagg(val.fordela(fonster.map(\.1)).enumerated().map { (fonster[$0.offset].0, .del($0.element)) }, pa: skarmar[i])
        }
    }

    func valj(_ layout: Layout, pa s: Skarm) {
        var val = self.val(s)
        val.layout = layout
        spara(val, pa: s)
    }

    func aterstallBredder(pa s: Skarm) {
        var val = self.val(s)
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
            ?? .del(val(fran).narmasteDel(till: r, i: fran.yta))
        if !lagg(f, plats, pa: mal) { NSSound.beep() }
    }

    private func andraBredd(_ steg: CGFloat) {
        guard let s = aktivSkarm() else { return }
        var val = self.val(s)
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
        lagg([(f, plats)], pa: s)
        return placeringar.contains { $0.fonster == f }
    }

    private func lagg(_ nya: [(Fonster, Plats)], pa s: Skarm) {
        for (f, plats) in nya {
            placeringar.removeAll { $0.fonster == f }
            guard let r = f.ruta else { continue }
            placeringar.append(Placering(fonster: f, skarm: s.id, plats: plats, ruta: r))
        }
        laggOm(pa: s)
    }

    /// Lägger skärmens fönster efter dagens indelning. Fönster som ligger rätt rörs inte.
    /// Vägrar ett fönster krympa räknas delarna om, så att fönstren bredvid ger plats.
    private func laggOm(pa s: Skarm) {
        placeringar.removeAll { p in
            guard p.fonster.garAttFlytta, let r = p.fonster.ruta else { return true }
            return !Geometri.lika(r, p.ruta)
        }
        let val = self.val(s)
        for _ in 0..<4 {
            // Ligger flera fönster i samma del är det bara det senaste som syns och räknas.
            var minsta: [Int: CGSize] = [:]
            for p in placeringar where p.skarm == s.id {
                if case .del(let i) = p.plats { minsta[min(i, val.layout.antal - 1)] = p.minsta }
            }
            var larde = false
            for i in placeringar.indices where placeringar[i].skarm == s.id {
                let mal = val.ruta(for: placeringar[i].plats, i: s.yta, mellanrum: Installningar.mellanrum, minsta: minsta)
                if let forra = placeringar[i].mal, Geometri.lika(forra, mal, tolerans: 0.5) { continue }
                let fick = placeringar[i].fonster.flytta(till: mal, yta: s.yta)
                efterFlytt()
                placeringar[i].mal = mal
                guard let fick else { continue }
                placeringar[i].ruta = fick
                let gammal = placeringar[i].minsta
                if fick.width > mal.width + 4 { placeringar[i].minsta.width = max(gammal.width, fick.width) }
                if fick.height > mal.height + 4 { placeringar[i].minsta.height = max(gammal.height, fick.height) }
                larde = larde || placeringar[i].minsta != gammal
            }
            if !larde { break }
        }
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
