import Foundation

/// The five daily prayers plus sunrise (shurooq), which marks the end of
/// Fajr's window but is not itself a prayer.
public enum Prayer: String, CaseIterable, Codable, Sendable {
    case fajr, shurooq, dhuhr, asr, maghrib, isha

    public var isPrayer: Bool { self != .shurooq }

    /// English name. Dhuhr on Friday is Jumuʿah.
    public func name(on weekday: Int? = nil) -> String {
        switch self {
        case .fajr: return "Fajr"
        case .shurooq: return "Sunrise"
        case .dhuhr: return weekday == 6 ? "Jumuʿah" : "Dhuhr"
        case .asr: return "Asr"
        case .maghrib: return "Maghrib"
        case .isha: return "Isha"
        }
    }

    public func arabicName(on weekday: Int? = nil) -> String {
        switch self {
        case .fajr: return "الفجر"
        case .shurooq: return "الشروق"
        case .dhuhr: return weekday == 6 ? "الجمعة" : "الظهر"
        case .asr: return "العصر"
        case .maghrib: return "المغرب"
        case .isha: return "العشاء"
        }
    }
}

/// One timetable entry pinned to an absolute instant.
public struct PrayerTime: Hashable, Identifiable, Sendable {
    public let prayer: Prayer
    public let date: Date
    /// Bahrain calendar day, `yyyy-MM-dd`.
    public let day: String
    /// 1 = Sunday … 6 = Friday, in Bahrain.
    public let weekday: Int

    public var id: String { "\(day):\(prayer.rawValue)" }
    public var name: String { prayer.name(on: weekday) }
    public var arabicName: String { prayer.arabicName(on: weekday) }
}

/// The six timetable entries for one Bahrain calendar day.
public struct PrayerDay: Hashable, Sendable {
    public let day: String
    public let start: Date
    public let times: [PrayerTime]

    public subscript(prayer: Prayer) -> PrayerTime {
        times.first { $0.prayer == prayer }!
    }
}

/// Bahrain is small enough that AWQAF publishes one national timetable, so
/// nothing here needs the user's location — only the clock.
public enum Bahrain {
    public static let timeZone = TimeZone(identifier: "Asia/Bahrain") ?? TimeZone(secondsFromGMT: 3 * 3600)!

    public static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        calendar.locale = Locale(identifier: "en_US_POSIX")
        return calendar
    }

    private static let manama = PrayerLocation(latitude: 26.2235, longitude: 50.5876)

    /// The timetable for the Bahrain calendar day containing `date`, shifted by `offset` days.
    public static func day(containing date: Date, offset: Int = 0) -> PrayerDay {
        let calendar = calendar
        let start = calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: date))!
        let comps = calendar.dateComponents([.year, .month, .day, .weekday], from: start)
        let key = String(format: "%04d-%02d-%02d", comps.year!, comps.month!, comps.day!)
        let raw = PrayerTimesCalculator.getPrayerTimes(location: manama, dateString: key)
        let times = Prayer.allCases.map { prayer -> PrayerTime in
            let parts = raw[prayer.rawValue].split(separator: ":").compactMap { Int($0) }
            let minutes = parts.count == 2 ? parts[0] * 60 + parts[1] : 0
            // Bahrain has no DST, so adding minutes to midnight is exact.
            return PrayerTime(prayer: prayer, date: start.addingTimeInterval(TimeInterval(minutes * 60)),
                              day: key, weekday: comps.weekday!)
        }
        return PrayerDay(day: key, start: start, times: times)
    }

    /// The first entry strictly after `date`, rolling into tomorrow after Isha.
    public static func next(after date: Date, includeSunrise: Bool = false) -> PrayerTime {
        for offset in 0...2 {
            if let hit = day(containing: date, offset: offset).times.first(where: {
                $0.date > date && (includeSunrise || $0.prayer.isPrayer)
            }) { return hit }
        }
        fatalError("Timetable has no future prayers")
    }

    /// The most recent prayer that has begun at or before `date`.
    public static func current(at date: Date) -> PrayerTime {
        for offset in [0, -1, -2] {
            if let hit = day(containing: date, offset: offset).times.last(where: {
                $0.date <= date && $0.prayer.isPrayer
            }) { return hit }
        }
        fatalError("Timetable has no past prayers")
    }
}

public struct HijriDate: Hashable, Sendable {
    public let day: Int
    public let month: Int
    public let year: Int

    public static let monthNames = [
        "Muharram", "Safar", "Rabiʿ al-Awwal", "Rabiʿ al-Thani", "Jumada al-Ula", "Jumada al-Akhirah",
        "Rajab", "Shaʿban", "Ramadan", "Shawwal", "Dhu al-Qaʿdah", "Dhu al-Hijjah",
    ]

    public var monthName: String { Self.monthNames[(month - 1).clamped(0, 11)] }
    public var isRamadan: Bool { month == 9 }

    public init(_ date: Date) {
        var calendar = Calendar(identifier: .islamicUmmAlQura)
        calendar.timeZone = Bahrain.timeZone
        let comps = calendar.dateComponents([.day, .month, .year], from: date)
        day = comps.day ?? 1
        month = comps.month ?? 1
        year = comps.year ?? 1447
    }
}

extension Int {
    func clamped(_ low: Int, _ high: Int) -> Int { Swift.min(Swift.max(self, low), high) }
}
