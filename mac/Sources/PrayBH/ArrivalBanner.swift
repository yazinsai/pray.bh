import SwiftUI
import PrayerCore

/// The card that drops from the menu bar when a prayer begins.
struct ArrivalBannerView: View {
    let prayer: PrayerTime
    let use24Hour: Bool
    var appeared: Bool
    let onDismiss: () -> Void

    static let size = CGSize(width: 340, height: 104)

    @State private var hovering = false
    @State private var sheen: CGFloat = -0.4

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
        HStack(spacing: 14) {
            Medallion()
            VStack(alignment: .leading, spacing: 1) {
                Text("حيّ على الصلاة")
                    .font(.custom("DiwanThuluth", size: 31))
                    .foregroundStyle(LinearGradient(colors: [Theme.goldBright, Theme.gold, Theme.goldDeep],
                                                    startPoint: .top, endPoint: .bottom))
                    .overlay { sheenOverlay.mask(Text("حيّ على الصلاة").font(.custom("DiwanThuluth", size: 31))) }
                    .padding(.top, -10)
                    .padding(.bottom, -5)
                Text("Time for \(prayer.name)")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                Text("Adhan at \(Format.timeString(prayer.date, use24Hour: use24Hour))  ·  \(prayer.arabicName)")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.white.opacity(0.58))
            }
            Spacer(minLength: 0)
        }
        .padding(.leading, 18)
        .padding(.trailing, 14)
        .frame(width: Self.size.width, height: Self.size.height)
        .background {
            ZStack {
                LinearGradient(colors: [Color(hex: 0x123A50), Theme.navy, Theme.navyDeep],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                GirihPattern()
                    .mask(LinearGradient(colors: [.clear, .white], startPoint: .leading, endPoint: .trailing))
                RadialGradient(colors: [Theme.gold.opacity(0.22), .clear], center: .init(x: 0.12, y: 0.5),
                               startRadius: 0, endRadius: 120)
            }
        }
        .clipShape(shape)
        .overlay(shape.strokeBorder(LinearGradient(colors: [Theme.goldBright.opacity(0.75), Theme.gold.opacity(0.18), Theme.gold.opacity(0.4)],
                                                   startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1))
        .overlay(alignment: .topTrailing) {
            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .font(.system(size: 8.5, weight: .bold))
                    .foregroundStyle(.white.opacity(0.7))
                    .frame(width: 18, height: 18)
                    .background(Circle().fill(.white.opacity(0.12)))
            }
            .buttonStyle(.plain)
            .padding(9)
            .opacity(hovering ? 1 : 0)
        }
        .contentShape(shape)
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.15), value: hovering)
        .onAppear {
            withAnimation(.easeInOut(duration: 1.6).delay(0.5)) { sheen = 1.4 }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Time for \(prayer.name). Come to prayer.")
    }

    private var sheenOverlay: some View {
        GeometryReader { geo in
            LinearGradient(colors: [.clear, .white.opacity(0.85), .clear], startPoint: .leading, endPoint: .trailing)
                .frame(width: geo.size.width * 0.35)
                .rotationEffect(.degrees(18))
                .offset(x: geo.size.width * sheen)
        }
    }
}

/// A gold ring holding a crescent and star.
struct Medallion: View {
    var size: CGFloat = 50

    var body: some View {
        ZStack {
            Circle()
                .fill(RadialGradient(colors: [Color(hex: 0x1B4A63), Theme.navyDeep], center: .init(x: 0.4, y: 0.35),
                                     startRadius: 0, endRadius: size * 0.6))
            Circle()
                .strokeBorder(AngularGradient(colors: [Theme.goldBright, Theme.goldDeep, Theme.gold, Theme.goldBright, Theme.goldDeep, Theme.goldBright],
                                              center: .center), lineWidth: 1.6)
            EightPointStar()
                .stroke(Theme.gold.opacity(0.32), lineWidth: 0.7)
                .padding(size * 0.09)
            Image(systemName: "moon.stars.fill")
                .font(.system(size: size * 0.38, weight: .medium))
                .foregroundStyle(LinearGradient(colors: [Theme.goldBright, Theme.gold], startPoint: .top, endPoint: .bottom))
                .offset(x: 0.5, y: 0.5)
        }
        .frame(width: size, height: size)
        .shadow(color: Theme.gold.opacity(0.35), radius: 10)
    }
}

/// Rub el Hizb: two squares, one turned 45°.
struct EightPointStar: Shape {
    func path(in rect: CGRect) -> Path {
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let r = min(rect.width, rect.height) / 2
        var path = Path()
        for i in 0..<16 {
            let angle = Double(i) * .pi / 8 - .pi / 2
            let radius = i.isMultiple(of: 2) ? r : r * 0.76
            let p = CGPoint(x: c.x + cos(angle) * radius, y: c.y + sin(angle) * radius)
            if i == 0 { path.move(to: p) } else { path.addLine(to: p) }
        }
        path.closeSubpath()
        return path
    }
}

/// A faint tiling of eight-point stars, as on carved screens and tilework.
struct GirihPattern: View {
    var spacing: CGFloat = 26
    var color: Color = Theme.gold.opacity(0.09)

    var body: some View {
        Canvas { gc, size in
            let star = EightPointStar()
            var row = 0
            var y: CGFloat = -spacing / 2
            while y < size.height + spacing {
                var x: CGFloat = row.isMultiple(of: 2) ? 0 : spacing / 2
                while x < size.width + spacing {
                    let rect = CGRect(x: x - spacing * 0.36, y: y - spacing * 0.36, width: spacing * 0.72, height: spacing * 0.72)
                    gc.stroke(star.path(in: rect), with: .color(color), lineWidth: 0.8)
                    x += spacing
                }
                y += spacing / 2
                row += 1
            }
        }
        .allowsHitTesting(false)
    }
}
