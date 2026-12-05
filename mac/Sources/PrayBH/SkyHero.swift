import SwiftUI
import PrayerCore

/// The top of the panel: tonight's (or today's) sky, the countdown, and the sun's path.
struct SkyHero: View {
    let state: ClockState
    let use24Hour: Bool
    var animateStars = true

    static let height: CGFloat = 222

    private var today: PrayerDay { Bahrain.day(containing: state.now) }
    private var sky: Sky { Sky.at(state.now, day: today) }

    var body: some View {
        ZStack(alignment: .topLeading) {
            backdrop
            VStack(alignment: .leading, spacing: 0) {
                dateLine
                    .padding(.bottom, 16)
                headline
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)
            .foregroundStyle(.white)

            DayArc(state: state, day: today, use24Hour: use24Hour)
                .frame(height: 74 + DayArc.headroom)
                .frame(maxHeight: .infinity, alignment: .bottom)
        }
        .frame(height: Self.height)
        .clipped()
    }

    // MARK: Backdrop

    private var backdrop: some View {
        ZStack {
            LinearGradient(stops: [
                .init(color: sky.top.color, location: 0),
                .init(color: sky.middle.color, location: 0.58),
                .init(color: sky.bottom.color, location: 1),
            ], startPoint: .top, endPoint: .bottom)

            if sky.stars > 0.02 {
                StarField(visibility: sky.stars, animate: animateStars)
                    .mask(LinearGradient(colors: [.white, .white.opacity(0.15)], startPoint: .top, endPoint: .bottom))
            }

            // A faint vignette keeps white type legible on the brightest noon sky.
            LinearGradient(colors: [.black.opacity(0.16), .clear, .black.opacity(0.10)],
                           startPoint: .top, endPoint: .bottom)

            if case .arrived = state.phase {
                RadialGradient(colors: [Theme.gold.opacity(0.42), .clear], center: .init(x: 0.2, y: 0.42),
                               startRadius: 0, endRadius: 210)
                    .blendMode(.plusLighter)
            }
        }
    }

    // MARK: Text

    private var dateLine: some View {
        let hijri = HijriDate(state.now)
        return HStack(alignment: .firstTextBaseline) {
            HStack(spacing: 5) {
                Image(systemName: "moon.fill")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(Theme.goldBright)
                    .rotationEffect(.degrees(-28))
                Text("\(hijri.day) \(hijri.monthName) \(String(hijri.year))")
                    .font(.system(size: 12, weight: .semibold))
            }
            .opacity(0.94)
            Spacer()
            Text(Format.longDay(state.now))
                .font(.system(size: 12, weight: .medium))
                .opacity(0.68)
        }
        .shadow(color: .black.opacity(0.18), radius: 4, y: 1)
    }

    @ViewBuilder
    private var headline: some View {
        switch state.phase {
        case .arrived(let prayer):
            arrived(prayer)
        case .countdown:
            upcoming(big: AnyView(countdownDigits))
        case .relaxed:
            upcoming(big: AnyView(relaxedDigits))
        }
    }

    private func upcoming(big: AnyView) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            prayerLabel(state.next)
            big
                .shadow(color: .black.opacity(0.22), radius: 10, y: 2)
            HStack(spacing: 0) {
                Text(state.next.prayer.isPrayer ? "Adhan at " : "Sun rises at ")
                Text(Format.timeString(state.next.date, use24Hour: use24Hour)).fontWeight(.semibold)
                if Bahrain.day(containing: state.next.date).day != today.day {
                    Text(" tomorrow")
                }
            }
            .font(.system(size: 12.5))
            .opacity(0.78)
        }
    }

    private func prayerLabel(_ prayer: PrayerTime) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 7) {
            Text(prayer.name.uppercased())
                .font(.system(size: 11.5, weight: .bold))
                .tracking(1.6)
            Text(prayer.arabicName)
                .font(.system(size: 14, weight: .medium))
                .opacity(0.8)
        }
        .foregroundStyle(Theme.goldBright)
        .shadow(color: .black.opacity(0.25), radius: 5, y: 1)
    }

    /// "1h 24m" with the units set small, like a watch face.
    private var relaxedDigits: some View {
        let minutes = Int((max(0, state.remaining) / 60).rounded(.up))
        let h = minutes / 60, m = minutes % 60
        return HStack(alignment: .firstTextBaseline, spacing: 1) {
            if h > 0 {
                number("\(h)")
                unit("h")
                    .padding(.trailing, 7)
                number(String(format: "%02d", m))
            } else {
                number("\(max(1, m))")
            }
            unit("m")
        }
        .contentTransition(.numericText(countsDown: true))
    }

    private var countdownDigits: some View {
        Text(Format.countdown(state.remaining))
            .font(.system(size: 50, weight: .light, design: .rounded))
            .monospacedDigit()
            .tracking(-0.5)
            .contentTransition(.numericText(countsDown: true))
    }

    private func number(_ s: String) -> some View {
        Text(s)
            .font(.system(size: 50, weight: .light, design: .rounded))
            .monospacedDigit()
            .tracking(-1)
    }

    private func unit(_ s: String) -> some View {
        Text(s)
            .font(.system(size: 19, weight: .regular, design: .rounded))
            .opacity(0.66)
    }

    private func arrived(_ prayer: PrayerTime) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            prayerLabel(prayer)
            Text("It’s time to pray")
                .font(.system(size: 31, weight: .regular, design: .serif))
                .italic()
                .padding(.top, 3)
                .shadow(color: .black.opacity(0.25), radius: 10, y: 2)
            HStack(spacing: 0) {
                Text("Adhan at \(Format.timeString(prayer.date, use24Hour: use24Hour))")
                Text("  ·  ")
                    .opacity(0.5)
                Text("حيّ على الصلاة")
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundStyle(Theme.goldBright)
            }
            .font(.system(size: 12.5))
            .opacity(0.86)
            .padding(.top, 3)
        }
    }
}

/// Deterministic stars that breathe gently. Same sky every night.
struct StarField: View {
    let visibility: Double
    var animate = true

    private struct Star { let x, y, size, phase, speed: Double }

    private static let stars: [Star] = {
        var seed: UInt64 = 0x9E3779B97F4A7C15
        func rand() -> Double {
            seed ^= seed << 13; seed ^= seed >> 7; seed ^= seed << 17
            return Double(seed % 10_000) / 10_000
        }
        return (0..<70).map { _ in
            let size = rand()
            return Star(x: rand(), y: pow(rand(), 1.3) * 0.82, size: 0.5 + size * size * 1.5,
                        phase: rand() * .pi * 2, speed: 0.4 + rand() * 1.1)
        }
    }()

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 24, paused: !animate)) { context in
            let t = animate ? context.date.timeIntervalSinceReferenceDate : 0
            Canvas { gc, size in
                for star in Self.stars {
                    let twinkle = 0.55 + 0.45 * sin(t * star.speed + star.phase)
                    let alpha = visibility * twinkle * (0.35 + star.size / 2.4)
                    let r = star.size
                    let p = CGPoint(x: star.x * size.width, y: star.y * size.height)
                    if star.size > 1.45 {
                        gc.fill(Path(ellipseIn: CGRect(x: p.x - r * 3, y: p.y - r * 3, width: r * 6, height: r * 6)),
                                with: .radialGradient(Gradient(colors: [.white.opacity(alpha * 0.35), .clear]),
                                                      center: p, startRadius: 0, endRadius: r * 3))
                    }
                    gc.fill(Path(ellipseIn: CGRect(x: p.x - r / 2, y: p.y - r / 2, width: r, height: r)),
                            with: .color(.white.opacity(alpha)))
                }
            }
        }
        .allowsHitTesting(false)
    }
}

/// The sun's day drawn as an arc, with every prayer pinned to it.
struct DayArc: View {
    let state: ClockState
    let day: PrayerDay
    let use24Hour: Bool

    /// Empty space above the arc so the noon sun's halo and caption aren't cut off.
    static let headroom: CGFloat = 26

    var body: some View {
        Canvas { gc, size in
            let arc = size.height - Self.headroom
            let path = SunPath(day: day, rect: CGRect(x: 0, y: 0, width: size.width, height: size.height),
                               horizon: Self.headroom + arc * 0.64, rise: arc * 0.5, dip: arc * 0.22)
            let nowM = min(1440, max(0, Sky.minutes(state.now, from: day.start)))

            // Ground below the horizon: a soft fall into shade, no hard band.
            gc.fill(Path(CGRect(x: 0, y: path.horizon, width: size.width, height: size.height - path.horizon)),
                    with: .linearGradient(Gradient(stops: [.init(color: .black.opacity(0.02), location: 0),
                                                           .init(color: .black.opacity(0.2), location: 1)]),
                                          startPoint: CGPoint(x: 0, y: path.horizon), endPoint: CGPoint(x: 0, y: size.height)))
            gc.fill(Path(CGRect(x: 0, y: path.horizon - 0.25, width: size.width, height: 0.5)),
                    with: .linearGradient(Gradient(colors: [.white.opacity(0), .white.opacity(0.5), .white.opacity(0)]),
                                          startPoint: .zero, endPoint: CGPoint(x: size.width, y: 0)))

            // Whole day, faint and dotted; the part already lived, solid.
            gc.stroke(path.path(), with: .color(.white.opacity(0.24)),
                      style: StrokeStyle(lineWidth: 1, lineCap: .round, dash: [1.5, 3.5]))
            gc.stroke(path.path(to: nowM), with: .color(.white.opacity(0.6)),
                      style: StrokeStyle(lineWidth: 1.4, lineCap: .round))

            // Prayer markers.
            for time in day.times {
                let m = Sky.minutes(time.date, from: day.start)
                let p = path.point(m)
                let isNext = time.id == state.next.id
                let isPast = time.date <= state.now
                let r: CGFloat = isNext ? 3.6 : 2.4
                let dot = Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2))
                if isNext {
                    gc.fill(Path(ellipseIn: CGRect(x: p.x - 9, y: p.y - 9, width: 18, height: 18)),
                            with: .radialGradient(Gradient(colors: [Theme.gold.opacity(0.55), .clear]),
                                                  center: p, startRadius: 0, endRadius: 9))
                    gc.fill(dot, with: .color(Theme.goldBright))
                } else if isPast {
                    gc.fill(dot, with: .color(.white.opacity(time.prayer.isPrayer ? 0.85 : 0.5)))
                } else {
                    gc.fill(dot, with: .color(.black.opacity(0.18)))
                    gc.stroke(dot, with: .color(.white.opacity(time.prayer.isPrayer ? 0.7 : 0.4)), lineWidth: 1)
                }
            }

            let sunPoint = path.point(nowM)

            // Next prayer caption, kept inside the edges and out of the sun's way.
            if Bahrain.day(containing: state.next.date).day == day.day {
                let m = Sky.minutes(state.next.date, from: day.start)
                let p = path.point(m)
                let label = gc.resolve(Text(state.next.name)
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundColor(Theme.goldBright))
                let s = label.measure(in: size)
                let crowded = abs(sunPoint.x - p.x) < s.width / 2 + 22
                var above = p.y - 16 > 2
                if crowded { above = sunPoint.y > p.y }
                let x = min(max(p.x, s.width / 2 + 8), size.width - s.width / 2 - 8)
                gc.draw(label, at: CGPoint(x: x, y: above ? p.y - 13 : p.y + 13), anchor: .center)
            }

            // The sun, sinking through the horizon at either end of the day;
            // after twilight, the moon.
            let sunrise = Sky.minutes(day[.shurooq].date, from: day.start)
            let sunset = Sky.minutes(day[.maghrib].date, from: day.start)
            if nowM > sunrise - 18 && nowM < sunset + 18 {
                let elevation = max(0, path.elevation(nowM))
                let warmth = 1 - min(1, elevation * 1.6)
                let halo = Color(.sRGB, red: 1, green: 0.86 - 0.2 * warmth, blue: 0.55 - 0.3 * warmth)
                // Off the arc near the horizon, the sun slides straight down behind it.
                let edge = nowM < sunrise ? sunrise : nowM > sunset ? sunset : nowM
                let sinkMinutes = abs(nowM - edge)
                let center = CGPoint(x: sunPoint.x, y: path.horizon - (nowM == edge ? path.horizon - sunPoint.y : -sinkMinutes / 18 * 12))
                gc.fill(Path(ellipseIn: CGRect(x: center.x - 28, y: center.y - 28, width: 56, height: 56)),
                        with: .radialGradient(Gradient(colors: [halo.opacity(0.6 - sinkMinutes / 60), halo.opacity(0.12), .clear]),
                                              center: center, startRadius: 0, endRadius: 28))
                var disc = gc
                disc.clip(to: Path(CGRect(x: 0, y: 0, width: size.width, height: path.horizon)))
                disc.fill(Path(ellipseIn: CGRect(x: center.x - 6, y: center.y - 6, width: 12, height: 12)),
                          with: .radialGradient(Gradient(colors: [.white, Color(.sRGB, red: 1, green: 0.9 - 0.15 * warmth, blue: 0.62 - 0.3 * warmth)]),
                                                center: center, startRadius: 0, endRadius: 6))
            } else {
                gc.fill(Path(ellipseIn: CGRect(x: sunPoint.x - 16, y: sunPoint.y - 16, width: 32, height: 32)),
                        with: .radialGradient(Gradient(colors: [Color(hex: 0xDDE6FF, opacity: 0.35), .clear]),
                                              center: sunPoint, startRadius: 0, endRadius: 16))
                var moon = Path(ellipseIn: CGRect(x: sunPoint.x - 5.5, y: sunPoint.y - 5.5, width: 11, height: 11))
                moon = moon.subtracting(Path(ellipseIn: CGRect(x: sunPoint.x - 2.5, y: sunPoint.y - 7.5, width: 11, height: 11)))
                gc.fill(moon, with: .color(Color(hex: 0xF4EFD9)))
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
