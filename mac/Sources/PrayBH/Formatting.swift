import Foundation
import PrayerCore

enum Format {
    private static func formatter(_ format: String) -> DateFormatter {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = Bahrain.timeZone
        f.dateFormat = format
        return f
    }

    private static let clock12 = formatter("h:mm")
    private static let clock24 = formatter("HH:mm")
    private static let meridiem = formatter("a")
    private static let weekdayDay = formatter("EEEE, d MMMM")
    private static let shortDay = formatter("EEE d MMM")

    /// Clock time in Bahrain, split so the meridiem can be set smaller.
    static func time(_ date: Date, use24Hour: Bool) -> (clock: String, meridiem: String?) {
        use24Hour ? (clock24.string(from: date), nil) : (clock12.string(from: date), meridiem.string(from: date))
    }

    static func timeString(_ date: Date, use24Hour: Bool) -> String {
        let t = time(date, use24Hour: use24Hour)
        return t.meridiem.map { "\(t.clock) \($0)" } ?? t.clock
    }

    static func longDay(_ date: Date) -> String { weekdayDay.string(from: date) }
    static func shortDay(_ date: Date) -> String { shortDay.string(from: date) }

    /// Relaxed remaining time: "1h 05m", "42m". Rounds up so it never reads 0m early.
    static func relaxed(_ seconds: TimeInterval) -> String {
        let minutes = Int((max(0, seconds) / 60).rounded(.up))
        if minutes >= 60 { return String(format: "%dh %02dm", minutes / 60, minutes % 60) }
        return "\(max(1, minutes))m"
    }

    /// Live countdown: "9:42". Rounds up so the zero lands on the adhan itself.
    static func countdown(_ seconds: TimeInterval) -> String {
        let total = Int(max(0, seconds).rounded(.up))
        if total >= 3600 { return String(format: "%d:%02d:%02d", total / 3600, total / 60 % 60, total % 60) }
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    /// Spoken form for VoiceOver.
    static func spoken(_ seconds: TimeInterval) -> String {
        let minutes = Int((max(0, seconds) / 60).rounded(.up))
        let h = minutes / 60, m = minutes % 60
        var parts: [String] = []
        if h > 0 { parts.append("\(h) hour\(h == 1 ? "" : "s")") }
        if m > 0 || h == 0 { parts.append("\(m) minute\(m == 1 ? "" : "s")") }
        return parts.joined(separator: " ")
    }
}
