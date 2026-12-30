import CoreGraphics

/// Hur en skärm delas. Alla mått räknas med origo uppe till vänster, som i hjälpmedelsgränssnittet.
public enum Layout: String, CaseIterable, Codable, Sendable {
    case bredMitt, treLika, storVanster, storHoger, rader, tvaDelar

    public var namn: String {
        switch self {
        case .bredMitt: "Bred mitt"
        case .treLika: "Tre lika"
        case .storVanster: "Stor vänster"
        case .storHoger: "Stor höger"
        case .rader: "Tre rader"
        case .tvaDelar: "Två delar"
        }
    }

    /// Den stora delens andel av bredden från början. Nil när delarna alltid är lika.
    public var standardandel: CGFloat? {
        switch self {
        case .bredMitt, .storVanster, .storHoger: 0.5
        case .tvaDelar: 2.0 / 3
        case .treLika, .rader: nil
        }
    }

    /// Den stora delens plats i ordningen.
    public var huvuddel: Int? {
        switch self {
        case .bredMitt: 1
        case .storVanster, .tvaDelar: 0
        case .storHoger: 2
        case .treLika, .rader: nil
        }
    }

    /// Delarna spalt för spalt från vänster, och uppifrån och ned i varje spalt.
    var spalter: [[Int]] {
        switch self {
        case .bredMitt, .treLika: [[0], [1], [2]]
        case .storVanster: [[0], [1, 2]]
        case .storHoger: [[0, 1], [2]]
        case .rader: [[0, 1, 2]]
        case .tvaDelar: [[0], [1]]
        }
    }

    public var antal: Int { self == .tvaDelar ? 2 : 3 }

    public static let andelsspann: ClosedRange<CGFloat> = 0.3...0.8

    /// Delarna som andelar av skärmen, i den ordning tangenterna 1, 2 och 3 har.
    public func delar(andel: CGFloat? = nil) -> [CGRect] {
        let onskad = andel ?? standardandel ?? 1.0 / 3
        let a = min(max(onskad, Self.andelsspann.lowerBound), Self.andelsspann.upperBound)
        let b = 1 - a
        let t: CGFloat = 1.0 / 3
        switch self {
        case .bredMitt:
            return [CGRect(x: 0, y: 0, width: b / 2, height: 1), CGRect(x: b / 2, y: 0, width: a, height: 1),
                    CGRect(x: b / 2 + a, y: 0, width: b / 2, height: 1)]
        case .treLika:
            return (0..<3).map { CGRect(x: CGFloat($0) * t, y: 0, width: t, height: 1) }
        case .storVanster:
            return [CGRect(x: 0, y: 0, width: a, height: 1), CGRect(x: a, y: 0, width: b, height: 0.5),
                    CGRect(x: a, y: 0.5, width: b, height: 0.5)]
        case .storHoger:
            return [CGRect(x: 0, y: 0, width: b, height: 0.5), CGRect(x: 0, y: 0.5, width: b, height: 0.5),
                    CGRect(x: b, y: 0, width: a, height: 1)]
        case .rader:
            return (0..<3).map { CGRect(x: 0, y: CGFloat($0) * t, width: 1, height: t) }
        case .tvaDelar:
            return [CGRect(x: 0, y: 0, width: a, height: 1), CGRect(x: a, y: 0, width: b, height: 1)]
        }
    }

    public var nasta: Layout {
        let alla = Self.allCases
        return alla[(alla.firstIndex(of: self)! + 1) % alla.count]
    }

    /// Breda skärmar börjar med bred mitt. På en laptop blir tre spalter för smala.
    public static func forval(for storlek: CGSize) -> Layout {
        storlek.width >= storlek.height * 2 ? .bredMitt : .tvaDelar
    }
}

/// Var ett fönster hör hemma på en skärm.
public enum Plats: Equatable, Sendable {
    case del(Int)
    /// Del 1 och 2 ihop, eller två tredjedelar från vänster när layouten inte har tre spalter eller rader.
    case forstaTva
    /// Del 2 och 3 ihop, eller två tredjedelar från höger.
    case sistaTva
}

/// En skärms val: vilken layout och hur stor den stora delen är.
public struct Skarmval: Codable, Equatable, Sendable {
    public var layout: Layout
    public var andelar: [String: CGFloat]

    public init(layout: Layout, andelar: [String: CGFloat] = [:]) {
        self.layout = layout
        self.andelar = andelar
    }

    public var delar: [CGRect] { layout.delar(andel: andelar[layout.rawValue]) }

    /// Gör den stora delen större eller mindre. Falskt om det inte går.
    public mutating func andra(steg: CGFloat) -> Bool {
        guard let standard = layout.standardandel else { return false }
        let nu = andelar[layout.rawValue] ?? standard
        let ny = min(max(nu + steg, Layout.andelsspann.lowerBound), Layout.andelsspann.upperBound)
        guard abs(ny - nu) > 0.001 else { return false }
        andelar[layout.rawValue] = ny
        return true
    }

    /// Platsens ruta på skärmen. `yta` är skärmen utan menyrad och docka.
    /// `minsta` är storleken på fönster som inte går att krympa till sin del. De får vad de behöver,
    /// och delarna bredvid blir så mycket mindre.
    public func ruta(for plats: Plats, i yta: CGRect, mellanrum: CGFloat, minsta: [Int: CGSize] = [:]) -> CGRect {
        let delar = anpassadeDelar(minsta, yta: yta, mellanrum: mellanrum)
        let andel: CGRect
        switch plats {
        case .del(let i):
            andel = delar[min(max(i, 0), delar.count - 1)]
        case .forstaTva, .sistaTva:
            let forst = plats == .forstaTva
            switch layout {
            case .bredMitt, .treLika, .rader:
                andel = forst ? delar[0].union(delar[1]) : delar[1].union(delar[2])
            case .storVanster, .storHoger, .tvaDelar:
                andel = CGRect(x: forst ? 0 : 1.0 / 3, y: 0, width: 2.0 / 3, height: 1)
            }
        }
        // Halva mellanrummet på varje sida om en kant ger samma avstånd överallt.
        let inre = yta.insetBy(dx: mellanrum / 2, dy: mellanrum / 2)
        let x0 = (inre.minX + andel.minX * inre.width + mellanrum / 2).rounded()
        let x1 = (inre.minX + andel.maxX * inre.width - mellanrum / 2).rounded()
        let y0 = (inre.minY + andel.minY * inre.height + mellanrum / 2).rounded()
        let y1 = (inre.minY + andel.maxY * inre.height - mellanrum / 2).rounded()
        return CGRect(x: x0, y: y0, width: x1 - x0, height: y1 - y0)
    }

    private func anpassadeDelar(_ minsta: [Int: CGSize], yta: CGRect, mellanrum: CGFloat) -> [CGRect] {
        var svar = delar
        guard !minsta.isEmpty else { return svar }
        // En punkt extra, så att avrundningen inte gör delen för liten.
        func bredd(_ i: Int) -> CGFloat { minsta[i].map { $0.width > 0 ? ($0.width + mellanrum + 1) / (yta.width - mellanrum) : 0 } ?? 0 }
        func hojd(_ i: Int) -> CGFloat { minsta[i].map { $0.height > 0 ? ($0.height + mellanrum + 1) / (yta.height - mellanrum) : 0 } ?? 0 }
        let spalter = layout.spalter
        let bredder = Self.jamka(spalter.map { delar[$0[0]].width }, minsta: spalter.map { $0.map(bredd).max() ?? 0 })
        var x: CGFloat = 0
        for (spalt, b) in zip(spalter, bredder) {
            var y: CGFloat = 0
            for (i, h) in zip(spalt, Self.jamka(spalt.map { delar[$0].height }, minsta: spalt.map(hojd))) {
                svar[i] = CGRect(x: x, y: y, width: b, height: h)
                y += h
            }
            x += b
        }
        return svar
    }

    /// Ger varje del minst det den behöver och tar det från de andra i proportion till deras storlek.
    /// Får allt inte plats behålls de önskade måtten.
    static func jamka(_ onskade: [CGFloat], minsta: [CGFloat]) -> [CGFloat] {
        guard minsta.reduce(0, +) <= 1 else { return onskade }
        var svar = onskade
        var lasta = Set<Int>()
        while true {
            let tranga = svar.indices.filter { !lasta.contains($0) && svar[$0] < minsta[$0] - 1e-9 }
            if tranga.isEmpty { return svar }
            for i in tranga { svar[i] = minsta[i]; lasta.insert(i) }
            let fria = svar.indices.filter { !lasta.contains($0) }
            let kvar = 1 - lasta.reduce(0) { $0 + svar[$1] }
            let summa = fria.reduce(0) { $0 + onskade[$1] }
            for i in fria { svar[i] = onskade[i] / summa * kvar }
        }
    }

    /// Delen vars mitt ligger närmast fönstrets, för fönster som inte har placerats än.
    public func narmasteDel(till ruta: CGRect, i yta: CGRect) -> Int {
        let p = CGPoint(x: (ruta.midX - yta.minX) / yta.width, y: (ruta.midY - yta.minY) / yta.height)
        return delar.indices.min { avstand(delar[$0], p) < avstand(delar[$1], p) } ?? 0
    }

    private func avstand(_ r: CGRect, _ p: CGPoint) -> CGFloat { hypot(r.midX - p.x, r.midY - p.y) }

    /// Fördelar fönster (främst först) på delarna. Det främsta får den stora delen om layouten har en.
    /// De andra behåller sin ordning från vänster till höger, så att så lite som möjligt byter plats.
    public func fordela(_ rutor: [CGRect]) -> [Int] {
        let antal = min(rutor.count, layout.antal)
        var svar = Array(repeating: 0, count: antal)
        var fonster = Array(0..<antal)
        var lediga = Array(delar.indices)
        if let huvud = layout.huvuddel, antal > 0 {
            svar[0] = huvud
            fonster.removeFirst()
            lediga.removeAll { $0 == huvud }
        }
        let radvis = layout == .rader || layout == .storVanster || layout == .storHoger
        fonster.sort {
            let (a, b) = (rutor[$0], rutor[$1])
            return radvis ? (a.midY, a.midX) < (b.midY, b.midX) : (a.midX, a.midY) < (b.midX, b.midY)
        }
        for (f, d) in zip(fonster, lediga) { svar[f] = d }
        return svar
    }
}

public enum Geometri {
    /// AppKit har origo nere till vänster på huvudskärmen, hjälpmedelsgränssnittet uppe till vänster.
    public static func vand(_ r: CGRect, huvudhojd: CGFloat) -> CGRect {
        CGRect(x: r.minX, y: huvudhojd - r.maxY, width: r.width, height: r.height)
    }

    /// Skärmen som fönstret ligger mest på.
    public static func skarm(for ruta: CGRect, bland skarmar: [CGRect]) -> Int? {
        let ytor = skarmar.map { s -> CGFloat in
            let i = s.intersection(ruta)
            return i.isNull ? 0 : i.width * i.height
        }
        guard let storst = ytor.max(), storst > 0 else { return nil }
        return ytor.firstIndex(of: storst)
    }

    /// Nästa skärm åt höger (1) eller vänster (-1). Efter den sista börjar det om.
    public static func granne(till i: Int, steg: Int, bland skarmar: [CGRect]) -> Int {
        let ordning = skarmar.indices.sorted {
            (skarmar[$0].midX, skarmar[$0].midY) < (skarmar[$1].midX, skarmar[$1].midY)
        }
        let plats = ordning.firstIndex(of: i)!
        return ordning[(plats + steg + ordning.count) % ordning.count]
    }

    /// Ett fönster som vägrar bli så litet som delen får inte sticka ut utanför skärmen.
    public static func hallInne(_ verklig: CGRect, i yta: CGRect) -> CGPoint {
        CGPoint(x: max(yta.minX, min(verklig.minX, yta.maxX - verklig.width)),
                y: max(yta.minY, min(verklig.minY, yta.maxY - verklig.height)))
    }

    public static func lika(_ a: CGRect, _ b: CGRect, tolerans: CGFloat = 3) -> Bool {
        abs(a.minX - b.minX) <= tolerans && abs(a.minY - b.minY) <= tolerans
            && abs(a.width - b.width) <= tolerans && abs(a.height - b.height) <= tolerans
    }
}
