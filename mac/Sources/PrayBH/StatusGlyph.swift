import AppKit
import PrayerCore

/// Draws the menu bar item. Relaxed and countdown states are template images
/// so macOS tints them like its own clock; the arrival pill is the one moment
/// that is allowed to be colourful.
enum StatusGlyph {
    static let height: CGFloat = 22

    private static let nameFont = NSFont.systemFont(ofSize: 13, weight: .regular)
    private static let timeFont = NSFont.monospacedDigitSystemFont(ofSize: 13, weight: .medium)
    private static let pillFont = NSFont.systemFont(ofSize: 12, weight: .semibold)

    /// Relaxed: prayer symbol, optional name, "1h 05m".
    static func relaxed(prayer: Prayer, name: String?, time: String) -> NSImage {
        let symbol = symbolImage(PrayerSymbol.name(for: prayer), pointSize: 13.5)
        return compose(leading: symbol.map { .image($0) }, name: name, time: time)
    }

    /// Countdown: a ring that drains as the prayer approaches, plus "9:42".
    static func countdown(progress: Double, name: String?, time: String) -> NSImage {
        compose(leading: .ring(progress), name: name, time: time)
    }

    private enum Leading {
        case image(NSImage)
        case ring(Double)

        var width: CGFloat {
            switch self {
            case .image(let image): return ceil(image.size.width)
            case .ring: return 15
            }
        }
    }

    private static func compose(leading: Leading?, name: String?, time: String) -> NSImage {
        let nameText = name.map { NSAttributedString(string: $0, attributes: [.font: nameFont, .foregroundColor: NSColor.black.withAlphaComponent(0.72)]) }
        let timeText = NSAttributedString(string: time, attributes: [.font: timeFont, .foregroundColor: NSColor.black, .kern: 0.1])

        let leadWidth = leading?.width ?? 0
        let gap: CGFloat = leading == nil ? 0 : 5
        let nameWidth = nameText.map { ceil($0.size().width) + 4.5 } ?? 0
        let timeWidth = ceil(timeText.size().width)
        let width = leadWidth + gap + nameWidth + timeWidth + 1

        let image = NSImage(size: NSSize(width: width, height: height), flipped: false) { _ in
            var x: CGFloat = 0
            let mid = height / 2
            switch leading {
            case .image(let symbol)?:
                symbol.draw(in: NSRect(x: 0, y: (mid - symbol.size.height / 2).rounded(), width: symbol.size.width, height: symbol.size.height))
            case .ring(let progress)?:
                drawRing(center: CGPoint(x: 7.5, y: mid), progress: progress)
            case nil: break
            }
            x += leadWidth + gap
            // Centre on cap height so digits sit optically in the middle.
            let baseline = (mid - timeFont.capHeight / 2).rounded(.toNearestOrAwayFromZero)
            if let nameText {
                nameText.draw(at: CGPoint(x: x, y: baseline + nameFont.descender))
                x += nameWidth
            }
            timeText.draw(at: CGPoint(x: x, y: baseline + timeFont.descender))
            return true
        }
        image.isTemplate = true
        return image
    }

    private static func drawRing(center: CGPoint, progress: Double) {
        let radius: CGFloat = 6.4
        let track = NSBezierPath()
        track.appendArc(withCenter: center, radius: radius, startAngle: 0, endAngle: 360)
        track.lineWidth = 1.5
        NSColor.black.withAlphaComponent(0.26).setStroke()
        track.stroke()

        guard progress > 0.001 else { return }
        // Remaining time, drawn clockwise from twelve o'clock and draining toward it.
        let arc = NSBezierPath()
        arc.appendArc(withCenter: center, radius: radius, startAngle: 90, endAngle: 90 - 360 * progress, clockwise: true)
        arc.lineWidth = 1.9
        arc.lineCapStyle = .round
        NSColor.black.setStroke()
        arc.stroke()

        // A small bead rides the leading edge, the way a clock hand would.
        let angle = (90 - 360 * progress) * .pi / 180
        let bead = CGPoint(x: center.x + cos(angle) * radius, y: center.y + sin(angle) * radius)
        NSColor.black.setFill()
        NSBezierPath(ovalIn: NSRect(x: bead.x - 1.75, y: bead.y - 1.75, width: 3.5, height: 3.5)).fill()
    }

    /// The gold "it's time" pill. `shimmer` sweeps a highlight across it (0…1), nil when still.
    static func arrived(name: String, shimmer: Double?, glow: Double = 0) -> NSImage {
        let text = NSAttributedString(string: name, attributes: [
            .font: pillFont,
            .foregroundColor: NSColor(hex: 0x3A2A0C),
            .kern: 0.15,
        ])
        let sparkle = symbolImage("sparkles", pointSize: 10.5, weight: .semibold)
        let textWidth = ceil(text.size().width)
        let pillHeight: CGFloat = 17
        let inset: CGFloat = 2 // room for the outer glow
        let pillWidth = 8 + (sparkle?.size.width ?? 0) + 4 + textWidth + 9
        let size = NSSize(width: pillWidth + inset * 2, height: height)

        let image = NSImage(size: size, flipped: false) { _ in
            let rect = NSRect(x: inset, y: ((height - pillHeight) / 2).rounded(), width: pillWidth, height: pillHeight)
            let pill = NSBezierPath(roundedRect: rect, xRadius: pillHeight / 2, yRadius: pillHeight / 2)

            if glow > 0 {
                NSGraphicsContext.saveGraphicsState()
                let shadow = NSShadow()
                shadow.shadowColor = NSColor(hex: 0xF5C76A, alpha: 0.9 * glow)
                shadow.shadowBlurRadius = 4
                shadow.shadowOffset = .zero
                shadow.set()
                NSColor(hex: 0xE9C887).setFill()
                pill.fill()
                NSGraphicsContext.restoreGraphicsState()
            }

            NSGradient(colors: [NSColor(hex: 0xFBE9BC), NSColor(hex: 0xEDC77E), NSColor(hex: 0xD9A955)],
                       atLocations: [0, 0.55, 1], colorSpace: .sRGB)?.draw(in: pill, angle: -90)

            NSGraphicsContext.saveGraphicsState()
            pill.addClip()
            if let shimmer {
                // A soft diagonal band of light, like a gilded edge catching the sun.
                let bandX = rect.minX - 16 + (rect.width + 32) * shimmer
                let band = NSBezierPath()
                band.move(to: NSPoint(x: bandX - 5, y: rect.minY))
                band.line(to: NSPoint(x: bandX + 9, y: rect.minY))
                band.line(to: NSPoint(x: bandX + 15, y: rect.maxY))
                band.line(to: NSPoint(x: bandX + 1, y: rect.maxY))
                band.close()
                NSColor.white.withAlphaComponent(0.55).setFill()
                band.fill()
            }
            // Lit top edge.
            NSColor.white.withAlphaComponent(0.55).setStroke()
            let lip = NSBezierPath(roundedRect: rect.insetBy(dx: 0.5, dy: 0.5), xRadius: pillHeight / 2, yRadius: pillHeight / 2)
            lip.lineWidth = 0.6
            lip.stroke()
            NSGraphicsContext.restoreGraphicsState()

            NSColor(hex: 0x8A6224, alpha: 0.55).setStroke()
            pill.lineWidth = 0.5
            pill.stroke()

            var x = rect.minX + 8
            if let sparkle {
                let tinted = sparkle.tinted(NSColor(hex: 0x6E4A12))
                tinted.draw(in: NSRect(x: x, y: rect.midY - sparkle.size.height / 2, width: sparkle.size.width, height: sparkle.size.height))
                x += sparkle.size.width + 4
            }
            let baseline = (rect.midY - pillFont.capHeight / 2).rounded(.toNearestOrAwayFromZero)
            text.draw(at: NSPoint(x: x, y: baseline + pillFont.descender))
            return true
        }
        image.isTemplate = false
        return image
    }

    static func symbolImage(_ name: String, pointSize: CGFloat, weight: NSFont.Weight = .medium) -> NSImage? {
        let config = NSImage.SymbolConfiguration(pointSize: pointSize, weight: weight)
        return NSImage(systemSymbolName: name, accessibilityDescription: nil)?.withSymbolConfiguration(config)
    }
}

extension NSImage {
    func tinted(_ color: NSColor) -> NSImage {
        NSImage(size: size, flipped: false) { rect in
            self.draw(in: rect)
            color.set()
            rect.fill(using: .sourceAtop)
            return true
        }
    }
}
