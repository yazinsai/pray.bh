import SwiftUI
import PrayerCore

/// The day's timetable, with a small pager to peek at other days.
struct PrayerList: View {
    let state: ClockState
    let use24Hour: Bool
    @Binding var dayOffset: Int

    @Environment(\.colorScheme) private var scheme

    /// By default show the day the next prayer falls on, so after Isha the list
    /// is already tomorrow's.
    private var baseDay: PrayerDay { Bahrain.day(containing: state.next.date) }
    private var shown: PrayerDay { Bahrain.day(containing: baseDay.start.addingTimeInterval(3600), offset: dayOffset) }
    private var todayKey: String { Bahrain.day(containing: state.now).day }

    var body: some View {
        VStack(spacing: 4) {
            header
                .padding(.horizontal, 12)
                .padding(.bottom, 2)
            VStack(spacing: 2) {
                ForEach(shown.times) { time in
                    PrayerRow(time: time, state: state, use24Hour: use24Hour)
                }
            }
            .id(shown.day)
            .transition(.asymmetric(insertion: .opacity.combined(with: .offset(x: 0, y: 4)), removal: .opacity))
        }
        .animation(.snappy(duration: 0.28), value: shown.day)
    }

    private var title: String {
        let today = Bahrain.day(containing: state.now)
        switch shown.day {
        case today.day: return "Today"
        case Bahrain.day(containing: state.now, offset: 1).day: return "Tomorrow"
        case Bahrain.day(containing: state.now, offset: -1).day: return "Yesterday"
        default: return Format.shortDay(shown.start.addingTimeInterval(3600))
        }
    }

    private var header: some View {
        HStack(spacing: 6) {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .contentTransition(.interpolate)
            if shown.times.first?.weekday == 6 {
                Tag(text: "Jumuʿah")
            }
            if HijriDate(shown.start.addingTimeInterval(12 * 3600)).isRamadan {
                Tag(text: "Ramadan")
            }
            Spacer()
            if dayOffset != 0 {
                Button("Back to \(Bahrain.day(containing: state.next.date).day == todayKey ? "today" : "tomorrow")") {
                    dayOffset = 0
                }
                .buttonStyle(QuietButtonStyle())
                .transition(.opacity)
            }
            HStack(spacing: 0) {
                PagerButton(symbol: "chevron.left", help: "Previous day") { dayOffset -= 1 }
                PagerButton(symbol: "chevron.right", help: "Next day") { dayOffset += 1 }
            }
        }
        .frame(height: 26)
        .animation(.snappy(duration: 0.2), value: dayOffset == 0)
    }
}

private struct Tag: View {
    let text: String
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Text(text)
            .font(.system(size: 10, weight: .semibold))
            .foregroundStyle(Theme.accent(scheme))
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Capsule().fill(Theme.accent(scheme).opacity(0.13)))
    }
}

struct PrayerRow: View {
    let time: PrayerTime
    let state: ClockState
    let use24Hour: Bool

    @Environment(\.colorScheme) private var scheme
    @State private var hovering = false

    private var isNext: Bool { time.id == state.next.id }
    private var isCurrent: Bool { time.id == state.current.id && !isNext }
    private var isPast: Bool { time.date <= state.now && !isCurrent }
    private var isSunrise: Bool { !time.prayer.isPrayer }

    var body: some View {
        HStack(spacing: 0) {
            Image(systemName: PrayerSymbol.name(for: time.prayer))
                .font(.system(size: 13, weight: .medium))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(isNext ? AnyShapeStyle(Theme.accent(scheme)) : AnyShapeStyle(.secondary))
                .frame(width: 22)
                .padding(.trailing, 10)

            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline, spacing: 7) {
                    Text(time.name)
                        .font(.system(size: 13.5, weight: isNext ? .semibold : .medium))
                    Text(time.arabicName)
                        .font(.system(size: 12.5))
                        .foregroundStyle(.tertiary)
                }
                if let caption {
                    Text(caption)
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(isNext ? AnyShapeStyle(Theme.accent(scheme)) : AnyShapeStyle(.secondary))
                        .padding(.top, 1)
                }
            }

            Spacer(minLength: 8)

            if isCurrent {
                NowBadge()
                    .padding(.trailing, 10)
            }

            TimeLabel(date: time.date, use24Hour: use24Hour, emphasized: isNext)
        }
        .foregroundStyle(isSunrise && !isNext ? AnyShapeStyle(.secondary) : AnyShapeStyle(.primary))
        .padding(.horizontal, 12)
        .frame(height: 41)
        .background { background }
        .opacity(isPast ? 0.42 : 1)
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.15), value: hovering)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(time.name), \(Format.timeString(time.date, use24Hour: use24Hour))\(isNext ? ", next" : "")\(isCurrent ? ", now" : "")")
    }

    private var caption: String? {
        if isNext { return "in \(Format.relaxed(state.remaining))" }
        if isSunrise && !isPast { return "End of Fajr" }
        if time.prayer == .maghrib && HijriDate(time.date).isRamadan { return "Iftar" }
        return nil
    }

    @ViewBuilder
    private var background: some View {
        let shape = RoundedRectangle(cornerRadius: 11, style: .continuous)
        if isNext {
            shape
                .fill(LinearGradient(colors: [Theme.accent(scheme).opacity(scheme == .dark ? 0.20 : 0.15),
                                              Theme.accent(scheme).opacity(scheme == .dark ? 0.11 : 0.08)],
                                     startPoint: .top, endPoint: .bottom))
                .overlay(shape.strokeBorder(Theme.accent(scheme).opacity(scheme == .dark ? 0.34 : 0.28), lineWidth: 0.75))
        } else if hovering {
            shape.fill(Color.primary.opacity(0.05))
        }
    }
}

/// "4:34" with a smaller "AM", the way a printed timetable would set it.
struct TimeLabel: View {
    let date: Date
    let use24Hour: Bool
    var emphasized = false

    var body: some View {
        let t = Format.time(date, use24Hour: use24Hour)
        HStack(alignment: .firstTextBaseline, spacing: 2.5) {
            Text(t.clock)
                .font(.system(size: 14, weight: emphasized ? .semibold : .regular))
                .monospacedDigit()
            if let meridiem = t.meridiem {
                Text(meridiem)
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 16, alignment: .leading)
            }
        }
    }
}

private struct NowBadge: View {
    @Environment(\.colorScheme) private var scheme
    @State private var pulse = false

    var body: some View {
        HStack(spacing: 4) {
            Circle()
                .fill(Color(hex: 0x34C38F))
                .frame(width: 5.5, height: 5.5)
                .background(
                    Circle()
                        .fill(Color(hex: 0x34C38F).opacity(0.5))
                        .scaleEffect(pulse ? 2.6 : 1)
                        .opacity(pulse ? 0 : 0.9)
                )
            Text("NOW")
                .font(.system(size: 9.5, weight: .bold))
                .tracking(0.8)
                .foregroundStyle(.secondary)
        }
        .onAppear {
            withAnimation(.easeOut(duration: 1.8).repeatForever(autoreverses: false)) { pulse = true }
        }
    }
}

private struct PagerButton: View {
    let symbol: String
    let help: String
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(hovering ? .primary : .secondary)
                .frame(width: 24, height: 22)
                .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Color.primary.opacity(hovering ? 0.08 : 0)))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help(help)
    }
}

struct QuietButtonStyle: ButtonStyle {
    @State private var hovering = false

    func makeBody(configuration: Configuration) -> some View {
        QuietButton(configuration: configuration)
    }

    private struct QuietButton: View {
        let configuration: Configuration
        @State private var hovering = false
        @Environment(\.colorScheme) private var scheme

        var body: some View {
            configuration.label
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(hovering ? AnyShapeStyle(Theme.accent(scheme)) : AnyShapeStyle(.secondary))
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(Capsule().fill(Color.primary.opacity(configuration.isPressed ? 0.12 : hovering ? 0.07 : 0)))
                .onHover { hovering = $0 }
        }
    }
}
