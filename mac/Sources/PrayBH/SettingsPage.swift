import SwiftUI

struct SettingsPage: View {
    @ObservedObject var prefs: Preferences
    let onPreview: () -> Void
    let onBack: () -> Void

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 4) {
                Button(action: onBack) {
                    HStack(spacing: 3) {
                        Image(systemName: "chevron.left").font(.system(size: 10.5, weight: .semibold))
                        Text("Prayers")
                    }
                }
                .buttonStyle(QuietButtonStyle())
                .keyboardShortcut(.cancelAction)
                .frame(width: 96, alignment: .leading)
                Spacer()
                Text("Settings").font(.system(size: 13, weight: .semibold))
                Spacer()
                Button(action: onPreview) {
                    HStack(spacing: 4) {
                        Image(systemName: "sparkles").font(.system(size: 10, weight: .semibold))
                        Text("Preview")
                    }
                }
                .buttonStyle(GoldButtonStyle())
                .help("Play the adhan moment now")
                .frame(width: 96, alignment: .trailing)
            }
            .frame(height: 26)
            .padding(.horizontal, 4)
            .padding(.bottom, 2)

            section("Menu bar") {
                row("Show prayer name") { Toggle("", isOn: $prefs.showPrayerName) }
                row("Live countdown", detail: "Seconds tick down before the adhan") {
                    Picker("", selection: $prefs.countdownMinutes) {
                        Text("Off").tag(0)
                        ForEach(Preferences.countdownChoices.dropFirst(), id: \.self) { Text("Last \($0) min").tag($0) }
                    }
                    .pickerStyle(.menu)
                    .controlSize(.small)
                    .fixedSize()
                }
                row("Count down to sunrise", detail: "Treat the end of Fajr as a stop") { Toggle("", isOn: $prefs.includeSunrise) }
                row("24-hour time") { Toggle("", isOn: $prefs.use24Hour) }
            }

            section("At the adhan") {
                row("Celebrate", detail: "Confetti and a banner from the menu bar") { Toggle("", isOn: $prefs.celebrate) }
                row("Chime") { Toggle("", isOn: $prefs.chime) }
            }

            section("General") {
                row("Open at login") {
                    Toggle("", isOn: Binding(get: { prefs.launchAtLogin }, set: { prefs.setLaunchAtLogin($0) }))
                }
            }
        }
        .toggleStyle(.switch)
        .controlSize(.mini)
        .labelsHidden()
    }

    private func section<Content: View>(_ title: String?, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if let title {
                Text(title.uppercased())
                    .font(.system(size: 10, weight: .semibold))
                    .tracking(0.8)
                    .foregroundStyle(.tertiary)
                    .padding(.horizontal, 12)
                    .padding(.bottom, 1)
                    .padding(.top, 7)
            }
            VStack(spacing: 0) { content() }
                .padding(.horizontal, 2)
        }
    }

    private func row<Control: View>(_ title: String, detail: String? = nil, @ViewBuilder control: () -> Control) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.system(size: 13))
                if let detail {
                    Text(detail).font(.system(size: 10.5)).foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 8)
            control()
        }
        .padding(.horizontal, 10)
        .frame(height: detail == nil ? 29 : 35)
    }
}

struct GoldButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(Color(hex: 0x3A2A0C))
            .padding(.horizontal, 9)
            .padding(.vertical, 3.5)
            .background(
                Capsule().fill(LinearGradient(colors: [Color(hex: 0xFBE9BC), Color(hex: 0xEDC77E), Color(hex: 0xD9A955)],
                                              startPoint: .top, endPoint: .bottom))
            )
            .overlay(Capsule().strokeBorder(Color.white.opacity(0.5), lineWidth: 0.6))
            .shadow(color: Color(hex: 0xC2914A).opacity(0.35), radius: configuration.isPressed ? 2 : 6, y: configuration.isPressed ? 1 : 2)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.snappy(duration: 0.15), value: configuration.isPressed)
    }
}
