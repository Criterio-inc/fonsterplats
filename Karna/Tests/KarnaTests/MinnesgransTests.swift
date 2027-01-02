import XCTest
@testable import Karna

final class MinnesgransTests: XCTestCase {
    private let mb: UInt64 = 1_048_576

    /// Minuterna då appen ska startas om, med en kontroll i minuten.
    private func omstarter(_ minuter: Int, upptagen: (Int) -> Bool = { _ in false }, _ anvander: (Int) -> UInt64) -> [Int] {
        var grans = Minnesgrans(byte: 300 * mb)
        var senast: Date?
        return (0..<minuter).filter {
            let nu = Date(timeIntervalSinceReferenceDate: 800_000_000 + Double($0) * 60)
            guard grans.skaStartaOm(anvander: anvander($0), upptagen: upptagen($0), nu: nu, senast: senast) else { return false }
            senast = nu
            return true
        }
    }

    func testPaGransenFarAppenVara() { XCTAssertEqual(omstarter(600) { _ in 300 * mb }, []) }
    func testEnToppPaFyraMinuterFarVara() { XCTAssertEqual(omstarter(600) { $0 % 5 == 0 ? 100 * mb : 900 * mb }, []) }
    func testStartarOmEfterFemMinuterOverGransen() { XCTAssertEqual(omstarter(12) { $0 < 3 ? 100 * mb : 301 * mb }, [7]) }
    func testHogstEnGangITimmen() { XCTAssertEqual(omstarter(180) { _ in 900 * mb }, [4, 64, 124]) }
    func testVantarMedanAppenAnvands() { XCTAssertEqual(omstarter(30, upptagen: { $0 < 20 }) { _ in 900 * mb }, [20]) }
}
