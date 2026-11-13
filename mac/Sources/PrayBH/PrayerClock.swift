import AppKit
import Combine
import PrayerCore

/// Everything the UI needs to know about "now", derived in one place.
struct ClockState: Equatable {
    enum Phase: Equatable {
        /// Plenty of time: show hours and minutes.
        case relaxed
        /// Inside the countdown window. `progress` runs 1 → 0 as the prayer nears.
        case countdown(progress: Double)
        /// A prayer has just begun and the user has not opened the panel yet.
        case arrived(PrayerTime)
    }

    let now: Date
    /// The next entry the menu bar counts toward (a prayer, or sunrise if enabled).
    let next: PrayerTime
    /// The most recent prayer that has begun.
    let current: PrayerTime
    let phase: Phase

    var remaining: TimeInterval { next.date.timeIntervalSince(now) }

    /// How long a just-begun prayer keeps the gold "it's time" pill.
    static let arrivalWindow: TimeInterval = 20 * 60

    static func make(now: Date, countdownMinutes: Int, includeSunrise: Bool, acknowledged: Set<String>) -> ClockState {
        let next = Bahrain.next(after: now, includeSunrise: includeSunrise)
        let current = Bahrain.current(at: now)
        let remaining = next.date.timeIntervalSince(now)
        let window = TimeInterval(countdownMinutes * 60)
        let phase: Phase
        if now.timeIntervalSince(current.date) < arrivalWindow, !acknowledged.contains(current.id) {
            phase = .arrived(current)
        } else if window > 0, remaining <= window {
            phase = .countdown(progress: max(0, min(1, remaining / window)))
        } else {
            phase = .relaxed
        }
        return ClockState(now: now, next: next, current: current, phase: phase)
    }
}

/// Ticks on whole seconds, survives sleep and clock changes, and announces
/// each prayer exactly once as it begins.
@MainActor
final class PrayerClock: ObservableObject {
    @Published private(set) var state: ClockState
    @Published private(set) var acknowledged: Set<String> = []

    /// Fires when a prayer begins while the Mac is awake.
    let arrivals = PassthroughSubject<PrayerTime, Never>()

    private let prefs: Preferences
    /// Shifts the clock for previews and QA (`--now`). Zero in normal use.
    private let offset: TimeInterval
    private let frozen: Date?
    private var timer: Timer?
    private var lastTick: Date
    private var observers: [NSObjectProtocol] = []
    private var cancellables = Set<AnyCancellable>()

    init(prefs: Preferences, offset: TimeInterval = 0, frozen: Date? = nil) {
        self.prefs = prefs
        self.offset = offset
        self.frozen = frozen
        let now = frozen ?? Date().addingTimeInterval(offset)
        lastTick = now
        state = ClockState.make(now: now, countdownMinutes: prefs.countdownMinutes,
                                includeSunrise: prefs.includeSunrise, acknowledged: [])
        prefs.objectWillChange
            .receive(on: RunLoop.main)
            .sink { [weak self] in self?.recompute() }
            .store(in: &cancellables)
    }

    var now: Date { frozen ?? Date().addingTimeInterval(offset) }

    func start() {
        guard frozen == nil else { return }
        schedule()
        let center = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didWakeNotification, NSWorkspace.screensDidWakeNotification] {
            observers.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.resync() }
            })
        }
        for name in [Notification.Name.NSSystemClockDidChange, .NSSystemTimeZoneDidChange, .NSCalendarDayChanged] {
            observers.append(NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.resync() }
            })
        }
    }

    /// The user has seen the "it's time" state; return to counting down.
    func acknowledgeArrival() {
        guard case .arrived(let prayer) = state.phase else { return }
        acknowledged.insert(prayer.id)
        recompute()
    }

    private func schedule() {
        timer?.invalidate()
        // Align ticks to the wall clock's second boundary so the countdown
        // flips in step with the system clock, and the zero lands on time.
        let n = now.timeIntervalSinceReferenceDate
        let fire = Date(timeIntervalSinceReferenceDate: floor(n) + 1 - offset + 0.002)
        let timer = Timer(fire: fire, interval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        timer.tolerance = 0.03
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func resync() {
        // A long gap (sleep, clock change) must not replay a missed adhan.
        lastTick = now
        recompute()
        schedule()
    }

    private func tick() {
        let now = self.now
        defer { lastTick = now }
        if now > lastTick, now.timeIntervalSince(lastTick) < 90 {
            let crossed = Bahrain.next(after: lastTick)
            if crossed.date <= now { arrivals.send(crossed) }
        }
        recompute(at: now)
    }

    private func recompute(at date: Date? = nil) {
        let next = ClockState.make(now: date ?? now, countdownMinutes: prefs.countdownMinutes,
                                   includeSunrise: prefs.includeSunrise, acknowledged: acknowledged)
        if next != state { state = next }
    }
}
