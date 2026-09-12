import SwiftUI
import AppKit
import Combine

@main
struct PrayBHMacApp: App {
    @NSApplicationDelegateAdaptor(MenuBarController.self) private var controller

    var body: some Scene {
        Settings { SettingsView() }
    }
}

@MainActor
final class MenuBarController: NSObject, NSApplicationDelegate {
    private let model = MenuBarCountdownModel()
    private var item: NSStatusItem!
    private let popover = NSPopover()
    private var subscriptions = Set<AnyCancellable>()
    private var celebration: NSPanel?
    private var cleanup: Task<Void, Never>?

    func applicationDidFinishLaunching(_ notification: Notification) {
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.target = self
        item.button?.action = #selector(togglePanel)
        popover.behavior = .transient
        popover.contentViewController = NSHostingController(rootView: MenuBarPanelView(model: model))
        model.$countdownText.combineLatest(model.$isUrgent)
            .sink { [weak self] text, urgent in self?.updateLabel(text: text, urgent: urgent) }
            .store(in: &subscriptions)
        model.prayerReached.sink { [weak self] in self?.celebrate() }.store(in: &subscriptions)
        model.start()
        // Explicit local preview for visual QA, never enabled during normal launches.
        if ProcessInfo.processInfo.arguments.contains("--preview-celebration") {
            Task { try? await Task.sleep(for: .seconds(2)); celebrate() }
        }
    }

    @objc private func togglePanel() {
        guard let button = item.button else { return }
        if popover.isShown { popover.performClose(nil) }
        else { popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY) }
    }

    private func updateLabel(text: String, urgent: Bool) {
        let content = HStack(spacing: 4) {
            Image("MenuBarIcon").renderingMode(.template)
            Text(text).font(.system(size: 12, weight: .semibold).monospacedDigit())
        }
        .foregroundStyle(urgent ? Color(red: 0.85, green: 0, blue: 0) : Color.black)
        .fixedSize()
        let renderer = ImageRenderer(content: content)
        renderer.scale = item.button?.window?.backingScaleFactor ?? 2
        let image = renderer.nsImage
        image?.isTemplate = !urgent
        item.button?.image = image
        item.button?.toolTip = "Next prayer in \(text) (hours:minutes)"
        item.button?.setAccessibilityLabel("Next prayer in \(text) (hours:minutes)")
    }

    private func celebrate() {
        guard let button = item.button, let window = button.window,
              let screen = window.screen else { return }
        cleanup?.cancel()
        celebration?.close()
        let buttonFrame = window.convertToScreen(button.convert(button.bounds, to: nil))
        let frame = screen.frame
        // The icon is the leftmost part of the status item; coordinates are screen-local.
        let origin = CGPoint(x: buttonFrame.minX + 12 - frame.minX,
                             y: frame.maxY - buttonFrame.minY)
        let reduced = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let panel = NSPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel],
                            backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.isReleasedWhenClosed = false
        panel.contentView = NSHostingView(rootView: PrayerConfetti(origin: origin, reducedMotion: reduced))
        panel.orderFrontRegardless()
        celebration = panel
        cleanup = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(6)) } catch { return }
            self?.celebration?.close()
            self?.celebration = nil
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        cleanup?.cancel()
        celebration?.close()
        model.stop()
    }
}

private struct PrayerConfetti: View {
    let origin: CGPoint
    let reducedMotion: Bool
    @State private var start = Date()

    private let gold = Color(red: 1, green: 0.76, blue: 0.24)
    private let cream = Color(red: 1, green: 0.96, blue: 0.79)
    private let bronze = Color(red: 0.76, green: 0.39, blue: 0.08)

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60)) { timeline in
            Canvas { context, size in
                let t = max(0, timeline.date.timeIntervalSince(start))
                let fade = min(1, max(0, (6 - t) / 1.1))
                drawHalo(context, time: t, fade: fade)
                if !reducedMotion {
                    drawRibbons(context, size: size, time: t, fade: fade)
                    drawParticles(context, size: size, time: t, fade: fade)
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // Deterministic variety keeps particles stable between animation frames.
    private func noise(_ index: Int, _ salt: Int) -> Double {
        let value = sin(Double(index * 127 + salt * 311)) * 43758.5453
        return value - floor(value)
    }

    private func drawHalo(_ context: GraphicsContext, time t: Double, fade: Double) {
        let strength = reducedMotion ? min(1, t * 2) * fade : max(0, 1 - t / 1.6)
        let radius = reducedMotion ? 25.0 : 28 + min(t, 1.6) * 45
        let center = CGPoint(x: origin.x, y: origin.y - 8)
        let bounds = CGRect(x: center.x - radius, y: center.y - radius,
                            width: radius * 2, height: radius * 2)
        context.fill(Path(ellipseIn: bounds), with: .radialGradient(
            Gradient(colors: [cream.opacity(strength * 0.8), gold.opacity(strength * 0.28), .clear]),
            center: center, startRadius: 0, endRadius: radius))
        guard !reducedMotion else { return }
        for ring in 0..<2 {
            let age = t - Double(ring) * 0.18
            guard age > 0, age < 1.2 else { continue }
            let r = 8 + age * 48
            context.stroke(Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r,
                                                  width: r * 2, height: r * 2)),
                           with: .color(gold.opacity((1 - age / 1.2) * 0.5)), lineWidth: 1)
        }
    }

    private func position(index: Int, age: Double, size: CGSize) -> CGPoint {
        let duration = 3.4 + noise(index, 1) * 1.2
        let progress = max(0, age / duration)
        let spread = (noise(index, 2) - 0.5) * min(size.width * 0.8, 920)
        let drift = sin(age * 2.3 + noise(index, 3) * 6.28) * 25 * min(age, 1)
        return CGPoint(x: origin.x + spread * (1 - exp(-age * 0.8)) + drift,
                       y: origin.y + (size.height - origin.y + 65) * pow(progress, 1.45))
    }

    private func star(radius: Double) -> Path {
        Path { path in
            for point in 0..<8 {
                let angle = Double(point) * .pi / 4
                let r = point.isMultiple(of: 2) ? radius : radius * 0.23
                let p = CGPoint(x: cos(angle) * r, y: sin(angle) * r)
                if point == 0 { path.move(to: p) } else { path.addLine(to: p) }
            }
            path.closeSubpath()
        }
    }

    private func drawParticles(_ context: GraphicsContext, size: CGSize, time t: Double, fade: Double) {
        for index in 0..<300 {
            // Three overlapping waves: a burst, a fuller shower, then lingering glitter.
            let delay = noise(index, 4) * 0.65 + Double(index % 3) * 0.4
            let age = t - delay
            guard age >= 0 else { continue }
            let point = position(index: index, age: age, size: size)
            guard point.y < size.height + 25 else { continue }
            var particle = context
            particle.opacity = fade * min(1, age * 10)
            particle.translateBy(x: point.x, y: point.y)
            let spin = age * (1.5 + noise(index, 5) * 5) + noise(index, 6) * 6.28
            particle.rotate(by: .radians(spin))
            let radius = 3 + noise(index, 7) * 4
            if index % 5 == 0 {
                // Four-point glints with a soft surrounding light.
                let twinkle = 0.35 + 0.65 * pow(abs(sin(age * 3 + Double(index))), 4)
                particle.opacity *= twinkle
                particle.fill(Path(ellipseIn: CGRect(x: -12, y: -12, width: 24, height: 24)),
                              with: .radialGradient(Gradient(colors: [gold.opacity(0.45), .clear]),
                                                    center: .zero, startRadius: 0, endRadius: 12))
                particle.fill(star(radius: radius + 2), with: .color(cream))
            } else if index % 3 == 0 {
                particle.fill(Path(ellipseIn: CGRect(x: -1.2, y: -1.2, width: 2.4, height: 2.4)),
                              with: .color(cream.opacity(0.8)))
            } else {
                // Foil flips edge-on as it tumbles; a metallic gradient catches the light.
                particle.scaleBy(x: 0.15 + abs(cos(spin * 1.3)) * 0.85, y: 1)
                let rect = CGRect(x: -radius / 2, y: -radius, width: radius, height: radius * 2)
                let shape = Path(roundedRect: rect, cornerRadius: 0.8)
                particle.fill(shape, with: .linearGradient(
                    Gradient(colors: index.isMultiple(of: 2) ? [bronze, gold, cream, gold] : [gold, cream, .white, gold]),
                    startPoint: CGPoint(x: -radius, y: -radius), endPoint: CGPoint(x: radius, y: radius)))
                particle.stroke(shape, with: .color(cream.opacity(0.55)), lineWidth: 0.4)
            }
        }
    }

    private func drawRibbons(_ context: GraphicsContext, size: CGSize, time t: Double, fade: Double) {
        for index in 0..<16 {
            let age = t - noise(index, 8) * 1.1
            guard age > 0 else { continue }
            let head = position(index: index * 17, age: age, size: size)
            let length = min(age * 100, 55 + noise(index, 9) * 65)
            guard head.y - length < size.height else { continue }
            var ribbon = Path()
            for step in 0...28 {
                let u = Double(step) / 28
                let y = head.y - length * u
                let x = head.x + sin(u * .pi * 3 + age * 3 + Double(index)) * (5 + 6 * u)
                let point = CGPoint(x: x, y: max(origin.y, y))
                if step == 0 { ribbon.move(to: point) } else { ribbon.addLine(to: point) }
            }
            var layer = context
            layer.opacity = fade * min(1, age * 3) * 0.85
            layer.stroke(ribbon, with: .linearGradient(Gradient(colors: [cream, gold, bronze, gold]),
                         startPoint: head, endPoint: CGPoint(x: head.x, y: head.y - length)),
                         style: StrokeStyle(lineWidth: 2.4, lineCap: .round))
        }
    }
}
