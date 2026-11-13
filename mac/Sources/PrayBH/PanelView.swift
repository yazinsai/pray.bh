import SwiftUI
import AppKit
import PrayerCore

/// Shared between the panel controller and its SwiftUI content.
@MainActor
final class PanelState: ObservableObject {
    enum Page { case prayers, settings }
    @Published var page: Page = .prayers
    @Published var dayOffset = 0
    /// Bumps on every open so the entrance animation replays.
    @Published var presentation = 0
}

struct PanelView: View {
    @ObservedObject var clock: PrayerClock
    @ObservedObject var prefs: Preferences
    @ObservedObject var panel: PanelState
    var snapshot = false
    let onPreview: () -> Void
    let onQuit: () -> Void

    static let width: CGFloat = 348
    static let bodyHeight: CGFloat = 344

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(spacing: 0) {
            SkyHero(state: clock.state, use24Hour: prefs.use24Hour, animateStars: !snapshot)
                .overlay(alignment: .bottom) {
                    Rectangle().fill(Color.white.opacity(0.12)).frame(height: 0.5)
                }

            ZStack(alignment: .top) {
                switch panel.page {
                case .prayers:
                    VStack(spacing: 0) {
                        PrayerList(state: clock.state, use24Hour: prefs.use24Hour, dayOffset: $panel.dayOffset)
                            .padding(.horizontal, 8)
                            .padding(.top, 10)
                        Spacer(minLength: 0)
                        footer
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .transition(.asymmetric(insertion: .move(edge: .leading).combined(with: .opacity),
                                            removal: .move(edge: .leading).combined(with: .opacity)))
                case .settings:
                    SettingsPage(prefs: prefs, onPreview: onPreview) { panel.page = .prayers }
                        .padding(.horizontal, 8)
                        .padding(.top, 10)
                        .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                                removal: .move(edge: .trailing).combined(with: .opacity)))
                }
            }
            .frame(height: Self.bodyHeight, alignment: .top)
            .clipped()
            .animation(.spring(response: 0.36, dampingFraction: 0.88), value: panel.page)
        }
        .frame(width: Self.width)
        .background { background }
    }

    @ViewBuilder
    private var background: some View {
        if snapshot {
            Color(nsColor: scheme == .dark ? NSColor(hex: 0x23252B) : NSColor(hex: 0xF3F2F0))
        } else {
            VisualEffect(material: .popover)
        }
    }

    private var footer: some View {
        VStack(spacing: 0) {
            Rectangle().fill(Color.primary.opacity(0.08)).frame(height: 0.5)
            HStack(spacing: 2) {
                FooterButton(symbol: "gearshape", help: "Settings (⌘,)") { panel.page = .settings }
                    .keyboardShortcut(",", modifiers: .command)
                Spacer()
                Text("Kingdom of Bahrain  ·  Awqaf timetable")
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(.tertiary)
                Spacer()
                FooterButton(symbol: "power", help: "Quit pray.bh (⌘Q)", action: onQuit)
                    .keyboardShortcut("q", modifiers: .command)
            }
            .padding(.horizontal, 14)
            .frame(height: 44)
        }
    }
}

private struct FooterButton: View {
    let symbol: String
    let help: String
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(hovering ? .primary : .secondary)
                .frame(width: 28, height: 26)
                .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Color.primary.opacity(hovering ? 0.08 : 0)))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help(help)
    }
}

struct VisualEffect: NSViewRepresentable {
    let material: NSVisualEffectView.Material

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }

    func updateNSView(_ view: NSVisualEffectView, context: Context) {}
}
