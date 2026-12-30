import AppKit
import Carbon.HIToolbox

/// Det Fönsterplats kan göra med fönstren.
enum Atgard: CaseIterable {
    case del1, del2, del3, forstaTva, sistaTva, ordna, layout, vanster, hoger, bredare, smalare

    /// Tangenten trycks ihop med ⌃⌥.
    var tangent: Int {
        switch self {
        case .del1: kVK_ANSI_1
        case .del2: kVK_ANSI_2
        case .del3: kVK_ANSI_3
        case .forstaTva: kVK_ANSI_4
        case .sistaTva: kVK_ANSI_5
        case .ordna: kVK_ANSI_A
        case .layout: kVK_ANSI_L
        case .vanster: kVK_LeftArrow
        case .hoger: kVK_RightArrow
        case .bredare: kVK_UpArrow
        case .smalare: kVK_DownArrow
        }
    }

    var menytecken: String {
        func pil(_ kod: Int) -> String { String(UnicodeScalar(UInt32(kod))!) }
        return switch self {
        case .del1: "1"
        case .del2: "2"
        case .del3: "3"
        case .forstaTva: "4"
        case .sistaTva: "5"
        case .ordna: "a"
        case .layout: "l"
        case .vanster: pil(NSLeftArrowFunctionKey)
        case .hoger: pil(NSRightArrowFunctionKey)
        case .bredare: pil(NSUpArrowFunctionKey)
        case .smalare: pil(NSDownArrowFunctionKey)
        }
    }

    var titel: String {
        switch self {
        case .del1: "Lägg fönstret i del 1"
        case .del2: "Lägg fönstret i del 2"
        case .del3: "Lägg fönstret i del 3"
        case .forstaTva: "Över del 1 och 2"
        case .sistaTva: "Över del 2 och 3"
        case .ordna: "Ordna alla skärmar"
        case .layout: "Byt layout"
        case .vanster: "Till skärmen till vänster"
        case .hoger: "Till skärmen till höger"
        case .bredare: "Större huvuddel"
        case .smalare: "Mindre huvuddel"
        }
    }
}

/// Globala kortkommandon via Carbon.
final class Kortkommandon {
    private var refs: [EventHotKeyRef] = []
    private var hanterare: EventHandlerRef?
    private let utfor: (Atgard) -> Void

    init(utfor: @escaping (Atgard) -> Void) { self.utfor = utfor }

    /// Ger tillbaka de åtgärder vars tangent var upptagen.
    func registrera() -> [Atgard] {
        var typ = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let jag = Unmanaged.passUnretained(self).toOpaque()
        InstallEventHandler(GetApplicationEventTarget(), { _, handelse, data in
            guard let data, let handelse else { return noErr }
            var id = EventHotKeyID()
            GetEventParameter(handelse, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                              nil, MemoryLayout<EventHotKeyID>.size, nil, &id)
            let k = Unmanaged<Kortkommandon>.fromOpaque(data).takeUnretainedValue()
            let nr = Int(id.id) - 1
            guard Atgard.allCases.indices.contains(nr) else { return noErr }
            DispatchQueue.main.async { k.utfor(Atgard.allCases[nr]) }
            return noErr
        }, 1, &typ, jag, &hanterare)
        return Atgard.allCases.enumerated().compactMap { nr, a in
            var ref: EventHotKeyRef?
            let id = EventHotKeyID(signature: OSType(0x4650_4C54), id: UInt32(nr + 1)) // 'FPLT'
            let svar = RegisterEventHotKey(UInt32(a.tangent), UInt32(controlKey | optionKey), id,
                                           GetApplicationEventTarget(), 0, &ref)
            guard svar == noErr, let ref else { return a }
            refs.append(ref)
            return nil
        }
    }
}
