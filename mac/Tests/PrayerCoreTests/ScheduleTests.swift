import XCTest
@testable import PrayerCore

final class ScheduleTests: XCTestCase {
    private func bahrain(_ string: String) -> Date {
        let f = ISO8601DateFormatter()
        f.timeZone = Bahrain.timeZone
        return f.date(from: string)!
    }

    private func clock(_ date: Date) -> String {
        let f = DateFormatter()
        f.timeZone = Bahrain.timeZone
        f.dateFormat = "yyyy-MM-dd HH:mm"
        return f.string(from: date)
    }

    func testMatchesAwqafTable() {
        let day = Bahrain.day(containing: bahrain("2024-06-08T12:00:00+03:00"))
        XCTAssertEqual(day.times.map { clock($0.date) }, [
            "2024-06-08 03:14", "2024-06-08 04:44", "2024-06-08 11:38",
            "2024-06-08 15:03", "2024-06-08 18:29", "2024-06-08 19:58",
        ])
    }

    func testIndependentOfMacTimeZone() {
        let original = NSTimeZone.default
        defer { NSTimeZone.default = original }
        NSTimeZone.default = TimeZone(identifier: "America/Los_Angeles")!
        // 01:00 UTC on 8 June is 04:00 in Bahrain: still Fajr's window there.
        let next = Bahrain.next(after: bahrain("2024-06-08T04:00:00+03:00"))
        XCTAssertEqual(next.prayer, .dhuhr)
        XCTAssertEqual(clock(next.date), "2024-06-08 11:38")
    }

    func testSkipsSunriseByDefault() {
        let t = bahrain("2024-06-08T04:00:00+03:00")
        XCTAssertEqual(Bahrain.next(after: t).prayer, .dhuhr)
        XCTAssertEqual(Bahrain.next(after: t, includeSunrise: true).prayer, .shurooq)
    }

    func testRollsToTomorrowsFajrAfterIsha() {
        let next = Bahrain.next(after: bahrain("2024-06-08T22:00:00+03:00"))
        XCTAssertEqual(next.prayer, .fajr)
        XCTAssertEqual(next.day, "2024-06-09")
    }

    func testAtTheExactMinuteThePrayerIsCurrentNotNext() {
        let t = bahrain("2024-06-08T15:03:00+03:00")
        XCTAssertEqual(Bahrain.current(at: t).prayer, .asr)
        XCTAssertEqual(Bahrain.next(after: t).prayer, .maghrib)
    }

    func testCurrentBeforeFajrIsYesterdaysIsha() {
        let current = Bahrain.current(at: bahrain("2024-06-08T01:00:00+03:00"))
        XCTAssertEqual(current.prayer, .isha)
        XCTAssertEqual(current.day, "2024-06-07")
    }

    func testFridayDhuhrIsJumuah() {
        let friday = Bahrain.day(containing: bahrain("2026-11-13T10:00:00+03:00"))
        XCTAssertEqual(friday[.dhuhr].name, "Jumuʿah")
        let saturday = Bahrain.day(containing: bahrain("2026-11-14T10:00:00+03:00"))
        XCTAssertEqual(saturday[.dhuhr].name, "Dhuhr")
    }

    func testEveryDayOfALeapYearHasOrderedTimes() {
        var date = bahrain("2028-01-01T12:00:00+03:00")
        for _ in 0..<366 {
            let times = Bahrain.day(containing: date).times.map(\.date)
            XCTAssertEqual(times, times.sorted())
            date = date.addingTimeInterval(86_400)
        }
    }
}
