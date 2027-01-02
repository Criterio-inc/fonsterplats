import AppKit
import Karna

/// Håller Fönsterplats liten. macOS har ingen gräns att ställa in för hur mycket minne en app får ta, så appen ser
/// efter själv en gång i minuten. Ligger den över gränsen i fem minuter avslutar den sig på vanligt sätt och
/// startar igen, men aldrig medan den används.
///
/// `defaults write <appens id> minnesgransMB 500` ändrar gränsen.
@MainActor
enum Minnesvakt {
    private static let forvaltMB = 200
    private static let omstartNyckel = "minnesomstart"
    private static var grans = Minnesgrans(byte: 0)
    private static var klocka: Timer?
    private static var upptagen: () -> Bool = { false }

    static func starta(upptagen: @escaping () -> Bool = { false }) {
        let val = UserDefaults.standard.integer(forKey: "minnesgransMB")
        grans = Minnesgrans(byte: UInt64(val > 0 ? val : forvaltMB) * 1_048_576)
        self.upptagen = upptagen
        let sekunder = UserDefaults.standard.double(forKey: "minneskontrollSekunder") // För att kunna prova vakten.
        let k = Timer.scheduledTimer(withTimeInterval: sekunder > 0 ? sekunder : 60, repeats: true) { _ in
            MainActor.assumeIsolated { kontrollera() }
        }
        k.tolerance = k.timeInterval / 6
        klocka = k
    }

    private static func kontrollera() {
        guard let anvander = anvantMinne() else { return }
        let anvands = NSApp.keyWindow != nil || NSApp.modalWindow != nil || upptagen()
        let senast = UserDefaults.standard.object(forKey: omstartNyckel) as? Date
        guard grans.skaStartaOm(anvander: anvander, upptagen: anvands, nu: Date(), senast: senast) else { return }
        NSLog("Fönsterplats: %d MB är över gränsen på %d MB, startar om", Int(anvander / 1_048_576), Int(grans.byte / 1_048_576))
        UserDefaults.standard.set(Date(), forKey: omstartNyckel)
        startaOm()
    }

    /// Det appen använder, räknat som i Aktivitetskontroll.
    private static func anvantMinne() -> UInt64? {
        var matt = rusage_info_v2()
        let svar = withUnsafeMutablePointer(to: &matt) {
            $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { proc_pid_rusage(getpid(), RUSAGE_INFO_V2, $0) }
        }
        return svar == 0 ? matt.ri_phys_footprint : nil
    }

    /// En liten hjälpare väntar tills den här processen är borta, högst tio sekunder, och öppnar sedan appen igen.
    private static func startaOm() {
        let app = Bundle.main.bundlePath
        guard app.hasSuffix(".app") else { return }
        let hjalpare = Process()
        hjalpare.executableURL = URL(fileURLWithPath: "/bin/sh")
        hjalpare.arguments = ["-c", """
            n=0
            while /bin/kill -0 "$1" 2>/dev/null; do
              n=$((n + 1)); [ $n -gt 50 ] && exit 1
              /bin/sleep 0.2
            done
            exec /usr/bin/open -g "$2"
            """, "startaom", String(getpid()), app]
        do { try hjalpare.run() } catch {
            NSLog("Fönsterplats: omstarten gick inte: %@", error.localizedDescription)
            return
        }
        NSApp.terminate(nil)
    }
}
