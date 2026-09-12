import Foundation
import Combine

/// Live Bahrain prayer countdown for the macOS menu bar.
@MainActor
final class MenuBarCountdownModel: ObservableObject {
    static let imminentThresholdSeconds = 10 * 60

    @Published private(set) var response: PrayerTimesResponse = PrayerTimesLocal.today()
    @Published private(set) var now = Date()
    @Published private(set) var countdownText = "—"
    @Published private(set) var isUrgent = false
    @Published private(set) var highlightedPrayerKey: String = PrayerTimesLocal.today().nextPrayer.key

    let prayerReached = PassthroughSubject<Void, Never>()
    private var lastTick: Date?
    private var celebratedPrayerIDs = Set<String>()
    private var timer: Timer?

    func start() {
        refresh()
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.tick()
            }
        }
        if let timer {
            RunLoop.main.add(timer, forMode: .common)
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    func refresh() {
        tick()
    }

    func tick(at date: Date = Date()) {
        now = date
        response = PrayerTimesLocal.today(now: now)
        updateCountdown()
        defer { lastTick = date }
        // Ignore startup and long gaps (sleep/wake), rather than replaying old azans.
        guard let previous = lastTick, date > previous,
              date.timeIntervalSince(previous) <= 30 else { return }
        let seconds = bahrainSecondsNow(from: date)
        for prayer in response.prayers where prayer.key != "shurooq" {
            let elapsed = seconds - timeToSeconds(prayer.time)
            guard elapsed >= 0, elapsed < 30 else { continue }
            let prayerDate = date.addingTimeInterval(-Double(elapsed))
            let id = response.date + ":" + prayer.key
            if previous < prayerDate, celebratedPrayerIDs.insert(id).inserted {
                prayerReached.send()
            }
        }
    }

    private func updateCountdown() {
        let currentSeconds = bahrainSecondsNow(from: now)
        highlightedPrayerKey = response.nextPrayer.key

        let nextSeconds = timeToSeconds(response.nextPrayer.time)
        var remaining = nextSeconds - currentSeconds
        if remaining < 0 {
            remaining += 24 * 3600
        }

        isUrgent = remaining < Self.imminentThresholdSeconds
        countdownText = formatRemaining(remaining)
    }

    private func bahrainSecondsNow(from date: Date) -> Int {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: bahrainTimeZoneIdentifier)
            ?? TimeZone(secondsFromGMT: 3 * 3600)!
        let comps = calendar.dateComponents([.hour, .minute, .second], from: date)
        return (comps.hour ?? 0) * 3600 + (comps.minute ?? 0) * 60 + (comps.second ?? 0)
    }

    private func timeToSeconds(_ time: String) -> Int {
        let parts = time.split(separator: ":").compactMap { Int($0) }
        guard parts.count == 2 else { return 0 }
        return parts[0] * 3600 + parts[1] * 60
    }

    private func formatRemaining(_ totalSeconds: Int) -> String {
        let minutes = (totalSeconds + 59) / 60
        return String(format: "%02d:%02d", minutes / 60, minutes % 60)
    }
}

func macFormatDisplayTime(_ time: String) -> String {
    let parts = time.split(separator: ":").compactMap { Int($0) }
    guard parts.count == 2 else { return time }
    let hour = parts[0]
    let minute = parts[1]
    let period = hour >= 12 ? "PM" : "AM"
    let displayHour = hour % 12 == 0 ? 12 : hour % 12
    return "\(displayHour):\(String(format: "%02d", minute)) \(period)"
}

func macHijriParts(from date: Date) -> (day: String, month: String, year: String) {
    let calendar = Calendar(identifier: .islamicUmmAlQura)
    let comps = calendar.dateComponents([.day, .month, .year], from: date)
    let day = String(comps.day ?? 1)

    let monthFormatter = DateFormatter()
    monthFormatter.calendar = calendar
    monthFormatter.locale = Locale(identifier: "en")
    monthFormatter.dateFormat = "MMMM"

    let yearFormatter = DateFormatter()
    yearFormatter.calendar = calendar
    yearFormatter.locale = Locale(identifier: "en")
    yearFormatter.dateFormat = "yyyy"

    return (
        day: day,
        month: monthFormatter.string(from: date),
        year: yearFormatter.string(from: date) + "h"
    )
}
