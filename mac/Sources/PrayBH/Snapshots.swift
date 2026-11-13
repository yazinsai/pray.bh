import SwiftUI
import AppKit
import PrayerCore

/// `PrayBH --snapshots <dir>` renders the UI at fixed moments for visual QA.
@MainActor
enum Snapshots {
    static let moments: [(String, String)] = [
        ("01-night", "2026-11-13T02:10:00+03:00"),
        ("02-predawn", "2026-11-13T04:27:40+03:00"),
        ("03-dawn", "2026-11-13T05:40:00+03:00"),
        ("04-morning", "2026-11-13T09:05:00+03:00"),
        ("05-jumuah", "2026-11-13T11:16:12+03:00"),
        ("06-asr-arrived", "2026-11-13T14:31:00+03:00"),
        ("07-golden", "2026-11-13T16:20:00+03:00"),
        ("08-maghrib-arrived", "2026-11-13T16:52:00+03:00"),
        ("09-dusk", "2026-11-13T18:30:00+03:00"),
        ("10-late", "2026-11-13T22:45:00+03:00"),
    ]

    static func run(into dir: String, only: String?) {
        let url = URL(fileURLWithPath: dir)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        let iso = ISO8601DateFormatter()
        let prefs = Preferences.shared

        for (name, stamp) in moments where only == nil || name.contains(only!) {
            let date = iso.date(from: stamp)!
            let clock = PrayerClock(prefs: prefs, frozen: date)
            for scheme in [ColorScheme.dark, .light] {
                let page = PanelState()
                let view = PanelView(clock: clock, prefs: prefs, panel: page, snapshot: true, onPreview: {}, onQuit: {})
                    .environment(\.colorScheme, scheme)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .padding(24)
                write(view, to: url.appendingPathComponent("panel-\(name)-\(scheme == .dark ? "dark" : "light").png"))
            }
        }

        if only == nil || only == "settings" {
            let clock = PrayerClock(prefs: prefs, frozen: iso.date(from: "2026-11-13T09:05:00+03:00")!)
            let page = PanelState()
            page.page = .settings
            let view = PanelView(clock: clock, prefs: prefs, panel: page, snapshot: true, onPreview: {}, onQuit: {})
                .environment(\.colorScheme, .dark)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .padding(24)
            write(view, to: url.appendingPathComponent("panel-settings-dark.png"))
        }

        if only == nil || only == "menubar" { menuBar(into: url) }
        if only == nil || only == "banner" { banner(into: url) }
        if only == nil || only == "confetti" { confetti(into: url) }
    }

    private static func menuBar(into url: URL) {
        let glyphs: [NSImage] = [
            StatusGlyph.relaxed(prayer: .asr, name: "Asr", time: "1h 05m"),
            StatusGlyph.relaxed(prayer: .maghrib, name: nil, time: "42m"),
            StatusGlyph.relaxed(prayer: .isha, name: "Isha", time: "6m"),
            StatusGlyph.countdown(progress: 0.72, name: "Maghrib", time: "7:12"),
            StatusGlyph.countdown(progress: 0.08, name: nil, time: "0:48"),
            StatusGlyph.arrived(name: "Maghrib", shimmer: nil, glow: 0),
            StatusGlyph.arrived(name: "Jumuʿah", shimmer: 0.45, glow: 1),
        ]
        let scale: CGFloat = 3
        let rowHeight: CGFloat = 26
        let width: CGFloat = 220
        for dark in [false, true] {
            let size = NSSize(width: width * 2, height: rowHeight * CGFloat(glyphs.count))
            let image = NSImage(size: size, flipped: true) { rect in
                (dark ? NSColor(hex: 0x1E1E22) : NSColor(hex: 0xECECEE)).setFill()
                rect.fill()
                for (i, glyph) in glyphs.enumerated() {
                    let y = CGFloat(i) * rowHeight + (rowHeight - glyph.size.height) / 2
                    let drawn = glyph.isTemplate ? glyph.tinted(dark ? .white : .black) : glyph
                    drawn.draw(in: NSRect(x: 16, y: y, width: glyph.size.width, height: glyph.size.height),
                               from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
                    // Next to it, Apple's own clock text for scale.
                    let clock = NSAttributedString(string: "Fri 13 Nov  2:20 PM", attributes: [
                        .font: NSFont.systemFont(ofSize: 13), .foregroundColor: dark ? NSColor.white : NSColor.black])
                    clock.draw(at: NSPoint(x: width + 16, y: CGFloat(i) * rowHeight + 5))
                }
                return true
            }
            writePNG(image, scale: scale, to: url.appendingPathComponent("menubar-\(dark ? "dark" : "light").png"))
        }
    }

    private static func banner(into url: URL) {
        let iso = ISO8601DateFormatter()
        let day = Bahrain.day(containing: iso.date(from: "2026-11-13T16:50:00+03:00")!)
        let view = ArrivalBannerView(prayer: day[.maghrib], use24Hour: false, appeared: true, onDismiss: {})
            .padding(30)
            .background(Color(hex: 0x6B7A8F))
        write(view, to: url.appendingPathComponent("banner.png"))
    }

    private static func confetti(into url: URL) {
        let size = NSSize(width: 1512, height: 945)
        for t in [0.35, 0.9, 1.8, 3.2] {
            let view = ConfettiView(frame: NSRect(origin: .zero, size: size), origin: CGPoint(x: 1180, y: 12))
            let window = NSWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: .borderless, backing: .buffered, defer: false)
            window.contentView = view
            view.simulate(until: t)
            let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width), pixelsHigh: Int(size.height),
                                       bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                       colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
            let ctx = NSGraphicsContext(bitmapImageRep: rep)!
            let cg = ctx.cgContext
            cg.setFillColor(NSColor(hex: 0x3B4A5E).cgColor)
            cg.fill(CGRect(origin: .zero, size: size))
            cg.setFillColor(NSColor(hex: 0x23262C).cgColor)
            cg.fill(CGRect(x: 0, y: size.height - 24, width: size.width, height: 24))
            view.layer?.render(in: cg)
            try? rep.representation(using: .png, properties: [:])?.write(to: url.appendingPathComponent("confetti-\(t).png"))
            print("wrote confetti \(t)")
        }
    }

    private static func write<V: View>(_ view: V, to url: URL) {
        let renderer = ImageRenderer(content: view)
        renderer.scale = 2
        guard let cg = renderer.cgImage else { print("render failed \(url.lastPathComponent)"); return }
        let rep = NSBitmapImageRep(cgImage: cg)
        try? rep.representation(using: .png, properties: [:])?.write(to: url)
        print("wrote \(url.path)")
    }

    private static func writePNG(_ image: NSImage, scale: CGFloat, to url: URL) {
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(image.size.width * scale),
                                   pixelsHigh: Int(image.size.height * scale), bitsPerSample: 8, samplesPerPixel: 4,
                                   hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        rep.size = image.size
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        image.draw(in: NSRect(origin: .zero, size: image.size))
        NSGraphicsContext.restoreGraphicsState()
        try? rep.representation(using: .png, properties: [:])?.write(to: url)
        print("wrote \(url.path)")
    }
}
