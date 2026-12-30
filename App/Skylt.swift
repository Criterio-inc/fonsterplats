import AppKit
import Karna

extension NSColor {
    static let tegel = NSColor(srgbRed: 0xA9 / 255, green: 0x52 / 255, blue: 0x3A / 255, alpha: 1)
    static let benvitt = NSColor(srgbRed: 0xF5 / 255, green: 0xF1 / 255, blue: 0xE6 / 255, alpha: 1)
}

/// Visar kort hur skärmen är delad när man byter layout eller bredd.
final class Skylt {
    private var panel: NSPanel?
    private var stangning: DispatchWorkItem?

    func visa(_ val: Skarmval, pa s: Skarm) {
        let p = panel ?? nyPanel()
        panel = p
        let vy = Skyltvy(val: val, proportion: s.yta.width / s.yta.height)
        p.contentView = vy
        let storlek = vy.onskadStorlek
        let f = s.nsSkarm.visibleFrame
        p.setFrame(CGRect(x: (f.midX - storlek.width / 2).rounded(), y: (f.midY - storlek.height / 2).rounded(),
                          width: storlek.width, height: storlek.height), display: true)
        p.alphaValue = 1
        p.orderFrontRegardless()
        stangning?.cancel()
        let jobb = DispatchWorkItem { [weak p] in
            NSAnimationContext.runAnimationGroup({ $0.duration = 0.2; p?.animator().alphaValue = 0 },
                                                 completionHandler: { if p?.alphaValue == 0 { p?.orderOut(nil) } })
        }
        stangning = jobb
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2, execute: jobb)
    }

    private func nyPanel() -> NSPanel {
        let p = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        p.level = .statusBar
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = true
        p.ignoresMouseEvents = true
        p.hidesOnDeactivate = false
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        return p
    }
}

final class Skyltvy: NSView {
    private let val: Skarmval
    private let proportion: CGFloat
    private let kant: CGFloat = 22, textrad: CGFloat = 24

    init(val: Skarmval, proportion: CGFloat) {
        self.val = val
        self.proportion = proportion
        super.init(frame: .zero)
        frame.size = onskadStorlek
    }

    required init?(coder: NSCoder) { fatalError("används inte") }

    override var isFlipped: Bool { true }

    private var bild: CGSize {
        let hojd: CGFloat = 130
        return CGSize(width: (hojd * proportion).rounded(), height: hojd)
    }

    var onskadStorlek: CGSize {
        CGSize(width: bild.width + kant * 2, height: bild.height + kant * 2 + textrad + 8)
    }

    override func draw(_ dirtyRect: NSRect) {
        let mork = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        let botten = mork ? NSColor(srgbRed: 0.15, green: 0.133, blue: 0.125, alpha: 0.97)
            : NSColor(srgbRed: 0.98, green: 0.973, blue: 0.949, alpha: 0.97)
        let text = mork ? NSColor.benvitt : NSColor(srgbRed: 0.17, green: 0.153, blue: 0.141, alpha: 1)
        botten.setFill()
        NSBezierPath(roundedRect: bounds, xRadius: 18, yRadius: 18).fill()

        let delar = val.delar
        for (i, d) in delar.enumerated() {
            let r = CGRect(x: kant + d.minX * bild.width, y: kant + d.minY * bild.height,
                           width: d.width * bild.width, height: d.height * bild.height).insetBy(dx: 3, dy: 3)
            let stor = val.layout.huvuddel == i
            (stor ? NSColor.tegel : NSColor.tegel.withAlphaComponent(mork ? 0.38 : 0.2)).setFill()
            NSBezierPath(roundedRect: r, xRadius: 7, yRadius: 7).fill()
            rita("\(i + 1)", .systemFont(ofSize: 20, weight: .semibold), stor ? .benvitt : text, mitt: CGPoint(x: r.midX, y: r.midY))
        }
        var namn = val.layout.namn
        if let h = val.layout.huvuddel {
            namn += " · " + "\(Int((delar[h].width * 100).rounded())) %"
        }
        rita(namn, .systemFont(ofSize: 14, weight: .medium), text,
             mitt: CGPoint(x: bounds.midX, y: bounds.maxY - kant - textrad / 2 + 4))
    }

    private func rita(_ s: String, _ typsnitt: NSFont, _ farg: NSColor, mitt: CGPoint) {
        let t = NSAttributedString(string: s, attributes: [.font: typsnitt, .foregroundColor: farg])
        let m = t.size()
        t.draw(at: CGPoint(x: mitt.x - m.width / 2, y: mitt.y - m.height / 2))
    }
}

/// Små mallbilder av en indelning, för menyn och menyraden.
enum Layoutbild {
    static func bild(_ val: Skarmval, storlek: CGSize) -> NSImage {
        let delar = val.delar
        let b = NSImage(size: storlek, flipped: true) { yta in
            NSColor.black.setFill()
            for d in delar {
                let r = CGRect(x: d.minX * yta.width, y: d.minY * yta.height,
                               width: d.width * yta.width, height: d.height * yta.height).insetBy(dx: 0.8, dy: 0.8)
                NSBezierPath(roundedRect: r, xRadius: 1.4, yRadius: 1.4).fill()
            }
            return true
        }
        b.isTemplate = true
        return b
    }
}
