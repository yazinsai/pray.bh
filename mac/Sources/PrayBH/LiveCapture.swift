import AppKit

/// `--capture` walks the live UI and saves PNGs of the app's own windows into
/// its temporary directory. Capturing your own windows needs no permissions.
@MainActor
enum LiveCapture {
    static var directory: URL {
        URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("capture", isDirectory: true)
    }

    static func save(_ view: NSView?, as name: String) {
        guard let view else { return }
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let scale = view.window?.backingScaleFactor ?? 2
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(view.bounds.width * scale),
                                   pixelsHigh: Int(view.bounds.height * scale), bitsPerSample: 8, samplesPerPixel: 4,
                                   hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        rep.size = view.bounds.size
        view.cacheDisplay(in: view.bounds, to: rep)
        // Layer-only content (confetti) is not drawn by cacheDisplay; composite it.
        if view is ConfettiView, let layer = view.layer, let ctx = NSGraphicsContext(bitmapImageRep: rep) {
            ctx.cgContext.setFillColor(NSColor(hex: 0x3B4A5E).cgColor)
            ctx.cgContext.fill(CGRect(x: 0, y: 0, width: rep.pixelsWide, height: rep.pixelsHigh))
            ctx.cgContext.scaleBy(x: scale, y: scale)
            layer.render(in: ctx.cgContext)
        }
        try? rep.representation(using: .png, properties: [:])?.write(to: directory.appendingPathComponent("\(name).png"))
        NSLog("pray.bh capture: \(directory.appendingPathComponent("\(name).png").path)")
    }
}
