import AppKit
import Combine
import PrayerCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let prefs = Preferences.shared
    private var clock: PrayerClock!
    private var status: StatusItemController!
    private var panel: PanelController!
    private var celebration: CelebrationController!
    private var cancellables = Set<AnyCancellable>()

    func applicationDidFinishLaunching(_ notification: Notification) {
        clock = PrayerClock(prefs: prefs, offset: Self.debugOffset())
        status = StatusItemController(clock: clock, prefs: prefs)
        celebration = CelebrationController(prefs: prefs)
        panel = PanelController(clock: clock, prefs: prefs) { [weak self] in self?.previewCelebration() }

        status.onClick = { [weak self] in self?.togglePanel() }
        panel.onClose = { [weak self] in self?.status.setHighlighted(false) }
        celebration.onBannerClick = { [weak self] in self?.openPanel() }

        clock.arrivals
            .sink { [weak self] prayer in self?.arrived(prayer) }
            .store(in: &cancellables)
        clock.start()
        prefs.registerLoginItemOnFirstLaunch()

        if CommandLine.arguments.contains("--celebrate") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in self?.previewCelebration() }
        }
        if CommandLine.arguments.contains("--capture") { runCapture() }
        if CommandLine.arguments.contains("--open") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in self?.openPanel() }
        }
    }

    private func togglePanel() {
        if panel.isShown { panel.close() } else { openPanel() }
    }

    private func openPanel() {
        // Opening the panel is the acknowledgement that the user has seen the call.
        clock.acknowledgeArrival()
        celebration.dismissBanner(animated: true)
        status.setHighlighted(true)
        panel.show(below: status.buttonScreenFrame)
    }

    private func arrived(_ prayer: PrayerTime) {
        status.playArrivalShimmer()
        celebration.celebrate(prayer, from: status.buttonScreenFrame)
    }

    private func previewCelebration() {
        panel.close()
        let prayer = Bahrain.current(at: clock.now)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
            guard let self else { return }
            self.celebration.celebrate(prayer, from: self.status.buttonScreenFrame, force: true)
        }
    }

    private func runCapture() {
        let steps: [(Double, () -> Void)] = [
            (1.0, { [self] in LiveCapture.save(status.item.button, as: "1-menubar") }),
            (1.2, { [self] in openPanel() }),
            (2.2, { [self] in LiveCapture.save(panel.contentView, as: "2-panel") }),
            (2.4, { [self] in panel.state.page = .settings }),
            (3.4, { [self] in LiveCapture.save(panel.contentView, as: "3-settings") }),
            (3.6, { [self] in previewCelebration() }),
            (5.0, { [self] in LiveCapture.save(celebration.bannerView, as: "4-banner") }),
            (5.1, { [self] in LiveCapture.save(celebration.confettiView, as: "5-confetti") }),
            (5.2, { [self] in LiveCapture.save(status.item.button, as: "6-menubar-after") }),
        ]
        for (delay, step) in steps {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: step)
        }
    }

    /// `--now 2026-11-13T14:26:45+03:00` runs the clock from that moment, for QA.
    private static func debugOffset() -> TimeInterval {
        let args = CommandLine.arguments
        guard let i = args.firstIndex(of: "--now"), i + 1 < args.count,
              let date = ISO8601DateFormatter().date(from: args[i + 1]) else { return 0 }
        return date.timeIntervalSinceNow.rounded()
    }
}
