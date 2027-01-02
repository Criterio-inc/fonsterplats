import Foundation

/// Avgör när en app som alltid är igång har vuxit förbi det den borde behöva och får startas om.
public struct Minnesgrans {
    public let byte: UInt64
    /// Så många kontroller i rad ska ligga över gränsen, så att en kort topp får vara.
    public let talamod: Int
    /// Kortaste tiden mellan två omstarter, så att en för låg gräns aldrig ger omstart på omstart.
    public let vila: TimeInterval
    private var over = 0

    public init(byte: UInt64, talamod: Int = 5, vila: TimeInterval = 60 * 60) {
        self.byte = byte
        self.talamod = talamod
        self.vila = vila
    }

    public mutating func skaStartaOm(anvander: UInt64, upptagen: Bool, nu: Date, senast: Date?) -> Bool {
        over = anvander > byte ? over + 1 : 0
        guard over >= talamod, !upptagen else { return false }
        // abs: ställs klockan tillbaka får det inte hindra omstarten tills den hunnit ikapp.
        if let senast, abs(nu.timeIntervalSince(senast)) < vila { return false }
        return true
    }
}
