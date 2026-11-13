import SwiftUI
import PrayerCore

/// A three-stop sky gradient plus how visible the stars are.
struct Sky: Equatable {
    var top: RGB
    var middle: RGB
    var bottom: RGB
    var stars: Double

    struct RGB: Equatable {
        var r, g, b: Double
        init(_ hex: UInt32) {
            r = Double((hex >> 16) & 0xFF) / 255
            g = Double((hex >> 8) & 0xFF) / 255
            b = Double(hex & 0xFF) / 255
        }
        init(r: Double, g: Double, b: Double) { self.r = r; self.g = g; self.b = b }
        var color: Color { Color(.sRGB, red: r, green: g, blue: b) }
        func mix(_ other: RGB, _ t: Double) -> RGB {
            RGB(r: r + (other.r - r) * t, g: g + (other.g - g) * t, b: b + (other.b - b) * t)
        }
    }

    func mix(_ other: Sky, _ t: Double) -> Sky {
        Sky(top: top.mix(other.top, t), middle: middle.mix(other.middle, t),
            bottom: bottom.mix(other.bottom, t), stars: stars + (other.stars - stars) * t)
    }

    static let night = Sky(top: .init(0x050A1C), middle: .init(0x0C1736), bottom: .init(0x1A2850), stars: 1)
    static let predawn = Sky(top: .init(0x0B1338), middle: .init(0x232B62), bottom: .init(0x5A4776), stars: 0.75)
    static let dawn = Sky(top: .init(0x1F3170), middle: .init(0x6A5990), bottom: .init(0xE39A7F), stars: 0.12)
    static let morning = Sky(top: .init(0x2A64B8), middle: .init(0x679DDA), bottom: .init(0xEED3AE), stars: 0)
    static let noon = Sky(top: .init(0x1F5CBF), middle: .init(0x4A87D8), bottom: .init(0x95C0EC), stars: 0)
    static let afternoon = Sky(top: .init(0x2A5DAC), middle: .init(0x6893CF), bottom: .init(0xE6C998), stars: 0)
    static let golden = Sky(top: .init(0x2F4387), middle: .init(0xA96F80), bottom: .init(0xF2AE68), stars: 0)
    static let sunset = Sky(top: .init(0x1B1F52), middle: .init(0x753F73), bottom: .init(0xEC8257), stars: 0.1)
    static let dusk = Sky(top: .init(0x0B1033), middle: .init(0x241E4E), bottom: .init(0x4A3466), stars: 0.65)

    /// The sky over Bahrain at `date`, keyed to that day's actual prayer times.
    static func at(_ date: Date, day: PrayerDay) -> Sky {
        let m = minutes(date, from: day.start)
        func at(_ p: Prayer) -> Double { minutes(day[p].date, from: day.start) }
        let stops: [(Double, Sky)] = [
            (0, night),
            (at(.fajr) - 35, night),
            (at(.fajr), predawn),
            (at(.shurooq) - 22, dawn),
            (at(.shurooq) + 40, morning),
            (at(.dhuhr), noon),
            (at(.asr), afternoon),
            (at(.maghrib) - 38, golden),
            (at(.maghrib), sunset),
            (at(.isha), dusk),
            (at(.isha) + 55, night),
            (1440, night),
        ]
        guard let upper = stops.firstIndex(where: { $0.0 > m }), upper > 0 else { return night }
        let (t0, a) = stops[upper - 1]
        let (t1, b) = stops[upper]
        let t = (m - t0) / max(1, t1 - t0)
        return a.mix(b, t * t * (3 - 2 * t))
    }

    static func minutes(_ date: Date, from start: Date) -> Double {
        date.timeIntervalSince(start) / 60
    }
}

/// Maps the day onto a gentle arc: above the horizon between sunrise and
/// sunset, peaking at Dhuhr; a shallow dip below it overnight.
struct SunPath {
    let day: PrayerDay
    let rect: CGRect
    let horizon: CGFloat
    let rise: CGFloat
    let dip: CGFloat

    private var sunrise: Double { Sky.minutes(day[.shurooq].date, from: day.start) }
    private var sunset: Double { Sky.minutes(day[.maghrib].date, from: day.start) }
    private var noon: Double { Sky.minutes(day[.dhuhr].date, from: day.start) }

    /// Elevation in -1…1 for minute-of-day `m`.
    func elevation(_ m: Double) -> Double {
        if m >= sunrise && m <= sunset {
            // Split at Dhuhr so the peak sits exactly on solar noon.
            let u = m <= noon ? (m - sunrise) / (noon - sunrise) * 0.5 : 0.5 + (m - noon) / (sunset - noon) * 0.5
            return sin(.pi * u)
        }
        let night = 1440 - (sunset - sunrise)
        let since = m > sunset ? m - sunset : m + 1440 - sunset
        return -sin(.pi * since / night)
    }

    func point(_ m: Double) -> CGPoint {
        let x = rect.minX + rect.width * CGFloat(m / 1440)
        let e = elevation(m)
        return CGPoint(x: x, y: horizon - CGFloat(e) * (e >= 0 ? rise : dip))
    }

    func path(from a: Double = 0, to b: Double = 1440) -> Path {
        Path { path in
            var m = a
            path.move(to: point(m))
            while m < b {
                m = min(b, m + 4)
                path.addLine(to: point(m))
            }
        }
    }
}
