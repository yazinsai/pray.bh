// Builds Resources/AppIcon.icns from the iOS icon art, on Apple's macOS grid:
// an 824px continuous-corner tile centred in 1024, with a soft drop shadow.
// Usage: swift scripts/make_icon.swift <source-1024.png> <out.iconset>
import AppKit

let args = CommandLine.arguments
let source = NSImage(contentsOfFile: args[1])!
let out = URL(fileURLWithPath: args[2])
try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)

func render(_ px: Int) -> NSBitmapImageRep {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                               bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    NSGraphicsContext.current?.imageInterpolation = .high
    let s = CGFloat(px) / 1024
    let tile = NSRect(x: 100 * s, y: 100 * s + 10 * s, width: 824 * s, height: 824 * s)
    let radius = 185.4 * s
    let shape = NSBezierPath(roundedRect: tile, xRadius: radius, yRadius: radius)

    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.32)
    shadow.shadowBlurRadius = 22 * s
    shadow.shadowOffset = NSSize(width: 0, height: -10 * s)
    NSGraphicsContext.saveGraphicsState()
    shadow.set()
    NSColor(srgbRed: 0.03, green: 0.15, blue: 0.21, alpha: 1).setFill()
    shape.fill()
    NSGraphicsContext.restoreGraphicsState()

    NSGraphicsContext.saveGraphicsState()
    shape.addClip()
    // The iOS art has its own rounded corners; overscan to crop them away.
    let over = tile.insetBy(dx: -tile.width * 0.075, dy: -tile.height * 0.075)
    source.draw(in: over, from: NSRect(origin: .zero, size: source.size), operation: .sourceOver, fraction: 1)
    // A hairline lit edge, as on Apple's own icons.
    NSColor.white.withAlphaComponent(0.16).setStroke()
    let edge = NSBezierPath(roundedRect: tile.insetBy(dx: 0.75 * s, dy: 0.75 * s), xRadius: radius, yRadius: radius)
    edge.lineWidth = 1.5 * s
    edge.stroke()
    NSGraphicsContext.restoreGraphicsState()
    NSGraphicsContext.restoreGraphicsState()
    return rep
}

for (name, px) in [("16x16", 16), ("16x16@2x", 32), ("32x32", 32), ("32x32@2x", 64), ("128x128", 128),
                   ("128x128@2x", 256), ("256x256", 256), ("256x256@2x", 512), ("512x512", 512), ("512x512@2x", 1024)] {
    let data = render(px).representation(using: .png, properties: [:])!
    try! data.write(to: out.appendingPathComponent("icon_\(name).png"))
}
