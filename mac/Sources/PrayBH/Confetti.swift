import AppKit
import QuartzCore

/// Full-screen confetti that bursts from the menu bar item: gilded paper,
/// eight-point stars and little crescents, tumbling in 3D and fluttering down.
final class ConfettiView: NSView {
    var onFinish: (() -> Void)?

    private let origin: CGPoint            // top-left based
    private let stage = CALayer()
    private var particles: [Particle] = []
    private var pending: [(at: Double, spawn: () -> Void)] = []
    private var link: CADisplayLink?
    private var lastTime: CFTimeInterval = 0
    /// Simulation clock, advanced by frame deltas so it can also be stepped offscreen.
    private var simTime: Double = 0
    private var rng = SystemRandomNumberGenerator()
    private var scale: CGFloat { window?.backingScaleFactor ?? 2 }

    /// `origin` is in view coordinates measured from the top-left.
    init(frame: NSRect, origin: CGPoint) {
        self.origin = origin
        super.init(frame: frame)
        wantsLayer = true
        layer?.masksToBounds = false
        stage.frame = bounds
        stage.isGeometryFlipped = true
        var perspective = CATransform3DIdentity
        perspective.m34 = -1 / 600
        stage.sublayerTransform = perspective
        layer?.addSublayer(stage)
    }

    required init?(coder: NSCoder) { fatalError() }

    // MARK: Running

    func start() {
        prime(bloom: true)
        let link = displayLink(target: self, selector: #selector(step(_:)))
        link.add(to: .main, forMode: .common)
        self.link = link
        lastTime = CACurrentMediaTime()
    }

    /// Runs the simulation without a display, for snapshots.
    func simulate(until t: Double) {
        prime(bloom: false)
        while simTime < t { advance(1 / 60) }
    }

    private func prime(bloom shouldBloom: Bool) {
        let h = bounds.height
        let reach = max(0.8, min(1.35, h / 1000))
        if shouldBloom { bloom() }
        pending = [
            (0.00, { [weak self] in self?.burst(count: 140, speed: 380...1350, spread: 0.92, reach: reach) }),
            (0.16, { [weak self] in self?.burst(count: 80, speed: 520...1500, spread: 0.55, reach: reach) }),
        ]
        // Then a slower fall of stars and crescents across the whole screen.
        for i in 0..<80 {
            pending.append((0.35 + Double(i) * 0.024, { [weak self] in self?.rain() }))
        }
    }

    func stop() {
        link?.invalidate()
        link = nil
    }

    @objc private func step(_ link: CADisplayLink) {
        let now = CACurrentMediaTime()
        let dt = min(1 / 30, now - lastTime)
        lastTime = now
        advance(dt)
        if pending.isEmpty && particles.isEmpty && simTime > 1.5 {
            stop()
            onFinish?()
        }
    }

    private func advance(_ dt: Double) {
        simTime += dt
        while let first = pending.first, first.at <= simTime {
            pending.removeFirst()
            first.spawn()
        }

        let gravity: CGFloat = 560 * max(0.85, min(1.3, bounds.height / 1000))
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        particles.removeAll { p in
            let age = simTime - p.born
            if age > p.life || p.position.y > bounds.height + 60 {
                p.layer.removeFromSuperlayer()
                return true
            }
            p.update(dt: CGFloat(dt), age: CGFloat(age), gravity: gravity)
            return false
        }
        CATransaction.commit()
    }

    // MARK: Spawning

    private func burst(count: Int, speed: ClosedRange<CGFloat>, spread: CGFloat, reach: CGFloat) {
        for _ in 0..<count {
            // Mostly downward, fanning wide; a few kick sideways along the menu bar.
            let u = CGFloat.random(in: -1...1, using: &rng)
            let angle = .pi / 2 + u * (.pi / 2) * spread * (0.6 + 0.4 * abs(u))
            let v = CGFloat.random(in: speed, using: &rng) * reach
            let kind = Kind.random(burst: true, using: &rng)
            spawn(kind, at: CGPoint(x: origin.x + .random(in: -6...6), y: origin.y + .random(in: -2...4)),
                  velocity: CGVector(dx: cos(angle) * v, dy: sin(angle) * v))
        }
    }

    private func rain() {
        let kind = Kind.random(burst: false, using: &rng)
        let x = CGFloat.random(in: 0...bounds.width, using: &rng)
        // Denser near the item, so the shower reads as coming from it.
        let biased = origin.x + (x - origin.x) * CGFloat.random(in: 0.35...1, using: &rng)
        spawn(kind, at: CGPoint(x: biased, y: -24), velocity: CGVector(dx: .random(in: -40...40), dy: .random(in: 40...170)))
    }

    private func spawn(_ kind: Kind, at point: CGPoint, velocity: CGVector) {
        let color = kind.palette.randomElement(using: &rng)!
        let size = kind.size(using: &rng)
        let layer = CALayer()
        layer.contents = Art.image(kind, color: color, size: size, scale: scale)
        layer.contentsScale = scale
        layer.bounds = CGRect(origin: .zero, size: Art.canvas(kind, size: size))
        layer.position = point
        layer.isDoubleSided = true
        layer.opacity = 0
        stage.addSublayer(layer)

        let axis = kind.tumbles
            ? SIMD3<Double>(.random(in: -1...1), .random(in: -1...1), .random(in: -0.6...0.6))
            : SIMD3<Double>(0, 0, 1)
        let n = max(0.001, (axis * axis).sum().squareRoot())
        particles.append(Particle(
            layer: layer, kind: kind, position: point, velocity: velocity,
            axis: axis / n, angle: .random(in: 0...(2 * .pi)),
            spin: kind.tumbles ? .random(in: 5...13) * (Bool.random() ? 1 : -1) : .random(in: -1.5...1.5),
            drag: kind.drag(using: &rng),
            flutter: .random(in: 25...85), flutterRate: .random(in: 2.5...6), phase: .random(in: 0...(2 * .pi)),
            born: simTime, life: .random(in: 5.2...7.4)))
    }

    /// A warm bloom and two rings at the menu bar item.
    private func bloom() {
        let glow = CAGradientLayer()
        glow.type = .radial
        glow.colors = [NSColor(hex: 0xFFF1C9, alpha: 0.95).cgColor, NSColor(hex: 0xF0C060, alpha: 0.45).cgColor, NSColor(hex: 0xF0C060, alpha: 0).cgColor]
        glow.locations = [0, 0.35, 1]
        glow.startPoint = CGPoint(x: 0.5, y: 0.5)
        glow.endPoint = CGPoint(x: 1, y: 1)
        glow.bounds = CGRect(x: 0, y: 0, width: 220, height: 220)
        glow.position = origin
        stage.addSublayer(glow)
        animate(glow, scale: (0.1, 1.25), opacity: (1, 0), duration: 1.1)

        for (i, delay) in [0.0, 0.14].enumerated() {
            let ring = CAShapeLayer()
            ring.path = CGPath(ellipseIn: CGRect(x: -60, y: -60, width: 120, height: 120), transform: nil)
            ring.fillColor = nil
            ring.strokeColor = NSColor(hex: i == 0 ? 0xF7E3B0 : 0xE9C887, alpha: 0.9).cgColor
            ring.lineWidth = i == 0 ? 1.6 : 1
            ring.position = origin
            ring.opacity = 0
            stage.addSublayer(ring)
            animate(ring, scale: (0.08, 1.5 + CGFloat(i) * 0.4), opacity: (1, 0), duration: 1.0, delay: delay)
        }
    }

    private func animate(_ layer: CALayer, scale: (CGFloat, CGFloat), opacity: (Float, Float), duration: Double, delay: Double = 0) {
        let s = CABasicAnimation(keyPath: "transform.scale")
        s.fromValue = scale.0
        s.toValue = scale.1
        s.timingFunction = CAMediaTimingFunction(controlPoints: 0.16, 1, 0.3, 1)
        let o = CABasicAnimation(keyPath: "opacity")
        o.fromValue = opacity.0
        o.toValue = opacity.1
        o.timingFunction = CAMediaTimingFunction(name: .easeIn)
        let group = CAAnimationGroup()
        group.animations = [s, o]
        group.duration = duration
        group.beginTime = CACurrentMediaTime() + delay
        group.fillMode = .both
        group.isRemovedOnCompletion = false
        layer.add(group, forKey: "bloom")
        DispatchQueue.main.asyncAfter(deadline: .now() + delay + duration + 0.1) { layer.removeFromSuperlayer() }
    }
}

// MARK: - Particle

private final class Particle {
    let layer: CALayer
    let kind: Kind
    var position: CGPoint
    var velocity: CGVector
    let axis: SIMD3<Double>
    var angle: CGFloat
    let spin: CGFloat
    let drag: CGFloat
    let flutter: CGFloat
    let flutterRate: CGFloat
    let phase: CGFloat
    let born: Double
    let life: Double

    init(layer: CALayer, kind: Kind, position: CGPoint, velocity: CGVector, axis: SIMD3<Double>, angle: CGFloat,
         spin: CGFloat, drag: CGFloat, flutter: CGFloat, flutterRate: CGFloat, phase: CGFloat, born: Double, life: Double) {
        self.layer = layer; self.kind = kind; self.position = position; self.velocity = velocity
        self.axis = axis; self.angle = angle; self.spin = spin; self.drag = drag
        self.flutter = flutter; self.flutterRate = flutterRate; self.phase = phase; self.born = born; self.life = life
    }

    func update(dt: CGFloat, age: CGFloat, gravity: CGFloat) {
        velocity.dy += gravity * kind.weight * dt
        let damping = exp(-drag * dt)
        velocity.dx *= damping
        velocity.dy *= damping
        // Paper sways side to side once the burst has spent itself.
        let settle = min(1, age / 0.7)
        let sway = sin(age * flutterRate + phase) * flutter * settle * kind.sway
        position.x += (velocity.dx + sway) * dt
        position.y += velocity.dy * dt
        angle += spin * dt * (0.35 + 0.65 * settle)

        layer.position = position
        if kind.tumbles {
            layer.transform = CATransform3DMakeRotation(angle, CGFloat(axis.x), CGFloat(axis.y), CGFloat(axis.z))
        } else {
            let twinkle = kind == .sparkle ? 0.75 + 0.35 * sin(age * 9 + phase) : 1
            var t = CATransform3DMakeRotation(angle, 0, 0, 1)
            t = CATransform3DScale(t, twinkle, twinkle, 1)
            layer.transform = t
        }
        let fadeIn = min(1, age / 0.08)
        let fadeOut = min(1, max(0, (CGFloat(life) - age) / 1.0))
        layer.opacity = Float(fadeIn * fadeOut)
    }
}

// MARK: - Shapes and palette

private enum Kind: Equatable {
    case paper, ribbon, dot, star, crescent, sparkle

    static func random(burst: Bool, using rng: inout SystemRandomNumberGenerator) -> Kind {
        let roll = Double.random(in: 0..<1, using: &rng)
        if burst {
            switch roll {
            case ..<0.52: return .paper
            case ..<0.62: return .ribbon
            case ..<0.74: return .dot
            case ..<0.86: return .star
            case ..<0.93: return .crescent
            default: return .sparkle
            }
        }
        switch roll {
        case ..<0.34: return .paper
        case ..<0.58: return .star
        case ..<0.74: return .crescent
        default: return .sparkle
        }
    }

    var tumbles: Bool { self == .paper || self == .ribbon || self == .dot || self == .star || self == .crescent }
    var weight: CGFloat { self == .sparkle ? 0.35 : self == .dot ? 1.15 : 1 }
    var sway: CGFloat { self == .paper || self == .ribbon ? 1 : 0.45 }

    func drag(using rng: inout SystemRandomNumberGenerator) -> CGFloat {
        switch self {
        case .paper, .ribbon: return .random(in: 1.7...2.6, using: &rng)
        case .dot: return .random(in: 1.1...1.6, using: &rng)
        case .star, .crescent: return .random(in: 1.5...2.1, using: &rng)
        case .sparkle: return .random(in: 2.4...3.2, using: &rng)
        }
    }

    func size(using rng: inout SystemRandomNumberGenerator) -> CGSize {
        switch self {
        case .paper:
            let w = CGFloat.random(in: 7.5...11, using: &rng)
            return CGSize(width: w, height: w * .random(in: 1.4...1.9, using: &rng))
        case .ribbon: return CGSize(width: .random(in: 3...4, using: &rng), height: .random(in: 16...24, using: &rng))
        case .dot: let d = CGFloat.random(in: 5...7.5, using: &rng); return CGSize(width: d, height: d)
        case .star: let d = CGFloat.random(in: 11...16, using: &rng); return CGSize(width: d, height: d)
        case .crescent: let d = CGFloat.random(in: 11...15, using: &rng); return CGSize(width: d, height: d)
        case .sparkle: let d = CGFloat.random(in: 9...15, using: &rng); return CGSize(width: d, height: d)
        }
    }

    var palette: [NSColor] {
        switch self {
        case .paper, .ribbon, .dot:
            return [0xF2C55C, 0xF2C55C, 0xFBE3A6, 0xE9A23B, 0xFFFFFF, 0x2FA37E, 0x3FB8A0, 0xEF7D6B, 0xF4A3B5, 0x6FA8E8, 0xB9A5F0]
                .map { NSColor(hex: $0) }
        case .star, .crescent:
            return [0xF7E3B0, 0xE9C887, 0xF2C55C].map { NSColor(hex: $0) }
        case .sparkle:
            return [0xFFF6DD, 0xFFFFFF].map { NSColor(hex: $0) }
        }
    }
}

private enum Art {
    private static var cache: [String: CGImage] = [:]

    static func canvas(_ kind: Kind, size: CGSize) -> CGSize {
        kind == .sparkle ? CGSize(width: size.width * 2.2, height: size.height * 2.2) : size
    }

    static func image(_ kind: Kind, color: NSColor, size: CGSize, scale: CGFloat) -> CGImage? {
        // Quantise sizes so the cache stays small.
        let q = CGSize(width: (size.width * 2).rounded() / 2, height: (size.height * 2).rounded() / 2)
        let key = "\(kind)-\(color.hashValue)-\(q.width)x\(q.height)-\(scale)"
        if let hit = cache[key] { return hit }
        let canvas = canvas(kind, size: q)
        let image = NSImage(size: canvas, flipped: false) { rect in
            draw(kind, color: color, in: rect, size: q)
            return true
        }
        var proposed = CGRect(origin: .zero, size: CGSize(width: canvas.width * scale, height: canvas.height * scale))
        let rep = image.cgImage(forProposedRect: &proposed, context: nil, hints: [.ctm: AffineTransform(scale: scale)])
        cache[key] = rep
        return rep
    }

    private static func draw(_ kind: Kind, color: NSColor, in rect: CGRect, size: CGSize) {
        let lighter = color.blended(withFraction: 0.45, of: .white) ?? color
        let darker = color.blended(withFraction: 0.18, of: .black) ?? color
        switch kind {
        case .paper, .ribbon:
            let path = NSBezierPath(roundedRect: rect, xRadius: kind == .ribbon ? 1.5 : 1, yRadius: kind == .ribbon ? 1.5 : 1)
            NSGradient(colors: [lighter, color, darker])?.draw(in: path, angle: -60)
        case .dot:
            NSGradient(colors: [lighter, color])?.draw(in: NSBezierPath(ovalIn: rect), relativeCenterPosition: NSPoint(x: -0.3, y: 0.3))
        case .star:
            let path = starPath(in: rect, points: 8, inner: 0.62)
            NSGradient(colors: [NSColor(hex: 0xFFF6DD), color, NSColor(hex: 0xC2914A)])?.draw(in: path, angle: -70)
            NSColor.white.withAlphaComponent(0.5).setStroke()
            path.lineWidth = 0.5
            path.stroke()
        case .crescent:
            let outer = NSBezierPath(ovalIn: rect.insetBy(dx: 0.5, dy: 0.5))
            let inner = NSBezierPath(ovalIn: rect.offsetBy(dx: rect.width * 0.3, dy: rect.height * 0.16).insetBy(dx: rect.width * 0.06, dy: rect.height * 0.06))
            NSGraphicsContext.saveGraphicsState()
            let clip = NSBezierPath(rect: rect)
            clip.append(inner.reversed)
            clip.addClip()
            NSGradient(colors: [NSColor(hex: 0xFFF6DD), color, NSColor(hex: 0xC2914A)])?.draw(in: outer, angle: -60)
            NSGraphicsContext.restoreGraphicsState()
        case .sparkle:
            let c = NSPoint(x: rect.midX, y: rect.midY)
            NSGradient(colorsAndLocations: (NSColor(hex: 0xFFE9B0, alpha: 0.5), 0), (NSColor(hex: 0xF2C55C, alpha: 0.16), 0.35),
                       (NSColor(hex: 0xF2C55C, alpha: 0), 1))?
                .draw(in: NSBezierPath(ovalIn: rect), relativeCenterPosition: .zero)
            let core = NSRect(x: c.x - size.width / 2, y: c.y - size.height / 2, width: size.width, height: size.height)
            color.setFill()
            starPath(in: core, points: 4, inner: 0.18).fill()
        }
    }

    private static func starPath(in rect: CGRect, points: Int, inner: CGFloat) -> NSBezierPath {
        let path = NSBezierPath()
        let c = NSPoint(x: rect.midX, y: rect.midY)
        let r = min(rect.width, rect.height) / 2
        for i in 0..<(points * 2) {
            let a = CGFloat(i) * .pi / CGFloat(points) + .pi / 2
            let rr = i.isMultiple(of: 2) ? r : r * inner
            let p = NSPoint(x: c.x + cos(a) * rr, y: c.y + sin(a) * rr)
            if i == 0 { path.move(to: p) } else { path.line(to: p) }
        }
        path.close()
        return path
    }
}
