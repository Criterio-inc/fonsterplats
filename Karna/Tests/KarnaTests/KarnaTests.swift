import XCTest
@testable import Karna

final class KarnaTests: XCTestCase {
    // En bred skärm med en laptop till vänster, vända till origo uppe till vänster.
    let bred = CGRect(x: 0, y: 30, width: 3440, height: 1353)
    let laptop = CGRect(x: -1512, y: 32, width: 1512, height: 950)

    func testDelarnaTackerHelaSkarmenUtanOverlapp() {
        for l in Layout.allCases {
            for a in [nil, 0.3, 0.45, 0.8, 5] as [CGFloat?] {
                let d = l.delar(andel: a)
                XCTAssertEqual(d.count, l.antal)
                XCTAssertEqual(d.reduce(0) { $0 + $1.width * $1.height }, 1, accuracy: 1e-9, l.namn)
                for i in d.indices { for j in d.indices where j > i {
                    let o = d[i].insetBy(dx: 1e-6, dy: 1e-6).intersection(d[j].insetBy(dx: 1e-6, dy: 1e-6))
                    XCTAssertTrue(o.isNull, l.namn)
                } }
            }
        }
    }

    func testForval() {
        XCTAssertEqual(Layout.forval(for: CGSize(width: 3440, height: 1440)), .bredMitt)
        XCTAssertEqual(Layout.forval(for: CGSize(width: 1512, height: 982)), .tvaDelar)
        XCTAssertEqual(Layout.forval(for: CGSize(width: 2560, height: 1440)), .tvaDelar)
    }

    func testVaxlingGarRunt() {
        var l = Layout.bredMitt
        for _ in Layout.allCases { l = l.nasta }
        XCTAssertEqual(l, .bredMitt)
    }

    func testMellanrumArLikaOverallt() {
        let v = Skarmval(layout: .bredMitt)
        let r = (0..<3).map { v.ruta(for: .del($0), i: bred, mellanrum: 8) }
        XCTAssertEqual(r[0].minX, bred.minX + 8)
        XCTAssertEqual(r[0].minY, bred.minY + 8)
        XCTAssertEqual(r[2].maxX, bred.maxX - 8)
        XCTAssertEqual(r[0].maxY, bred.maxY - 8)
        XCTAssertEqual(r[1].minX - r[0].maxX, 8, accuracy: 1)
        XCTAssertEqual(r[2].minX - r[1].maxX, 8, accuracy: 1)
    }

    func testUtanMellanrumGarKantIKant() {
        let v = Skarmval(layout: .treLika)
        let r = (0..<3).map { v.ruta(for: .del($0), i: laptop, mellanrum: 0) }
        XCTAssertEqual(r[0].minX, -1512)
        XCTAssertEqual(r[0].maxX, r[1].minX)
        XCTAssertEqual(r[1].maxX, r[2].minX)
        XCTAssertEqual(r[2].maxX, 0)
    }

    func testTvaIhopPassarMedDenTredje() {
        for l in [Layout.bredMitt, .treLika] {
            let v = Skarmval(layout: l)
            let par = v.ruta(for: .forstaTva, i: bred, mellanrum: 8)
            let tredje = v.ruta(for: .del(2), i: bred, mellanrum: 8)
            XCTAssertEqual(tredje.minX - par.maxX, 8, accuracy: 1)
        }
        let v = Skarmval(layout: .tvaDelar)
        XCTAssertEqual(v.ruta(for: .sistaTva, i: laptop, mellanrum: 0).width, 1008)
    }

    func testDelSomInteFinnsBlirDenSista() {
        let v = Skarmval(layout: .tvaDelar)
        XCTAssertEqual(v.ruta(for: .del(2), i: laptop, mellanrum: 0), v.ruta(for: .del(1), i: laptop, mellanrum: 0))
    }

    func testAndraBredd() {
        var v = Skarmval(layout: .bredMitt)
        XCTAssertTrue(v.andra(steg: 0.05))
        XCTAssertEqual(v.delar[1].width, 0.55, accuracy: 1e-9)
        for _ in 0..<20 { _ = v.andra(steg: 0.05) }
        XCTAssertEqual(v.delar[1].width, 0.8, accuracy: 1e-9)
        XCTAssertFalse(v.andra(steg: 0.05))
        v.layout = .storVanster
        XCTAssertEqual(v.delar[0].width, 0.5, "varje layout minns sin egen bredd")
        v.layout = .treLika
        XCTAssertFalse(v.andra(steg: 0.05))
    }

    func testFordelningFramstaFarStoraDelen() {
        let v = Skarmval(layout: .bredMitt)
        let vanster = CGRect(x: 0, y: 0, width: 100, height: 100)
        let mitt = vanster.offsetBy(dx: 1000, dy: 0), hoger = vanster.offsetBy(dx: 2000, dy: 0)
        XCTAssertEqual(v.fordela([vanster, hoger, mitt]), [1, 2, 0])
        XCTAssertEqual(v.fordela([hoger]), [1])
        XCTAssertEqual(v.fordela([]), [])
        XCTAssertEqual(Skarmval(layout: .treLika).fordela([hoger, vanster, mitt]), [2, 0, 1])
        XCTAssertEqual(Skarmval(layout: .tvaDelar).fordela([hoger, vanster, mitt]), [0, 1])
    }

    func testSkarmOchGranne() {
        let s = [bred, laptop]
        XCTAssertEqual(Geometri.skarm(for: CGRect(x: -300, y: 100, width: 400, height: 300), bland: s), 1)
        XCTAssertNil(Geometri.skarm(for: CGRect(x: 9000, y: 0, width: 10, height: 10), bland: s))
        XCTAssertEqual(Geometri.granne(till: 0, steg: -1, bland: s), 1)
        XCTAssertEqual(Geometri.granne(till: 0, steg: 1, bland: s), 1)
        XCTAssertEqual(Geometri.granne(till: 0, steg: 1, bland: [bred]), 0)
    }

    func testVandning() {
        XCTAssertEqual(Geometri.vand(CGRect(x: -1512, y: 458, width: 1512, height: 950), huvudhojd: 1440),
                       CGRect(x: -1512, y: 32, width: 1512, height: 950))
    }

    func testForBrettFonsterHallsPaSkarmen() {
        let p = Geometri.hallInne(CGRect(x: -504, y: 40, width: 700, height: 900), i: laptop)
        XCTAssertEqual(p, CGPoint(x: -700, y: 40))
    }
}
