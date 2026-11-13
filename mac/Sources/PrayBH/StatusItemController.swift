import AppKit
import Combine
import PrayerCore

/// Owns the NSStatusItem and redraws it only when what it shows changes.
@MainActor
final class StatusItemController {
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    var onClick: (() -> Void)?

    private let clock: PrayerClock
    private let prefs: Preferences
    private var lastKey = ""
    private var cancellables = Set<AnyCancellable>()
    private var shimmerTimer: Timer?
    private var shimmerStart: CFTimeInterval = 0

    init(clock: PrayerClock, prefs: Preferences) {
        self.clock = clock
        self.prefs = prefs
        item.behavior = []
        if let button = item.button {
            button.target = self
            button.action = #selector(clicked)
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
            button.imagePosition = .imageOnly
        }
        clock.$state
            .combineLatest(prefs.$showPrayerName)
            .sink { [weak self] state, _ in self?.render(state) }
            .store(in: &cancellables)
    }

    @objc private func clicked() { onClick?() }

    var buttonScreenFrame: NSRect? {
        guard let button = item.button, let window = button.window else { return nil }
        return window.convertToScreen(button.convert(button.bounds, to: nil))
    }

    func setHighlighted(_ on: Bool) { item.button?.highlight(on) }

    /// Plays the gilded sweep across the pill when a prayer arrives.
    func playArrivalShimmer() {
        shimmerTimer?.invalidate()
        shimmerStart = CACurrentMediaTime()
        let timer = Timer(timeInterval: 1 / 40, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.shimmerFrame() }
        }
        RunLoop.main.add(timer, forMode: .common)
        shimmerTimer = timer
    }

    private func shimmerFrame() {
        let t = CACurrentMediaTime() - shimmerStart
        guard case .arrived(let prayer) = clock.state.phase, t < 4.2 else {
            shimmerTimer?.invalidate()
            shimmerTimer = nil
            lastKey = ""
            render(clock.state)
            return
        }
        // Three passes of light, with a glow that breathes and then settles.
        let pass = t.truncatingRemainder(dividingBy: 1.4) / 1.4
        let glow = max(0, sin(min(1, t / 4.2) * .pi)) 
        item.button?.image = StatusGlyph.arrived(name: prayer.name, shimmer: easeInOut(pass), glow: glow)
    }

    private func easeInOut(_ x: Double) -> Double { x < 0.5 ? 2 * x * x : 1 - pow(-2 * x + 2, 2) / 2 }

    private func render(_ state: ClockState) {
        guard shimmerTimer == nil, let button = item.button else { return }
        let name = prefs.showPrayerName ? state.next.name : nil
        let key: String
        let image: () -> NSImage
        let spoken: String

        switch state.phase {
        case .arrived(let prayer):
            key = "arrived-\(prayer.id)"
            image = { StatusGlyph.arrived(name: prayer.name, shimmer: nil) }
            spoken = "It's time for \(prayer.name)"
        case .countdown(let progress):
            let text = Format.countdown(state.remaining)
            // The ring moves in small steps; quantise so we redraw at most once a second anyway.
            key = "countdown-\(name ?? "")-\(text)-\(Int(progress * 200))"
            image = { StatusGlyph.countdown(progress: progress, name: name, time: text) }
            spoken = "\(state.next.name) in \(Format.spoken(state.remaining))"
        case .relaxed:
            let text = Format.relaxed(state.remaining)
            key = "relaxed-\(state.next.prayer)-\(name ?? "")-\(text)"
            image = { StatusGlyph.relaxed(prayer: state.next.prayer, name: name, time: text) }
            spoken = "\(state.next.name) in \(Format.spoken(state.remaining))"
        }

        guard key != lastKey else { return }
        lastKey = key
        button.image = image()
        button.setAccessibilityLabel(spoken)
        button.toolTip = "\(state.next.name) at \(Format.timeString(state.next.date, use24Hour: prefs.use24Hour))"
    }
}
