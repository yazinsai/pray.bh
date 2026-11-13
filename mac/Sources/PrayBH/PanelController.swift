import AppKit
import SwiftUI

/// A borderless panel that hangs from the menu bar item, closes on outside
/// click or Esc, and never steals focus from the app you are in.
@MainActor
final class PanelController {
    private let panel: FloatingPanel
    private let host: NSHostingView<AnyView>
    let state = PanelState()
    private var monitors: [Any] = []
    var onClose: (() -> Void)?

    var isShown: Bool { panel.isVisible }
    var contentView: NSView? { panel.contentView }

    init(clock: PrayerClock, prefs: Preferences, onPreview: @escaping () -> Void) {
        let size = NSSize(width: PanelView.width, height: SkyHero.height + PanelView.bodyHeight)
        panel = FloatingPanel(contentRect: NSRect(origin: .zero, size: size))
        let root = PanelRoot(clock: clock, prefs: prefs, panel: state, onPreview: onPreview)
        host = NSHostingView(rootView: AnyView(root))
        host.frame = NSRect(origin: .zero, size: size)
        host.wantsLayer = true
        host.layer?.cornerRadius = PanelRoot.cornerRadius
        host.layer?.cornerCurve = .continuous
        host.layer?.masksToBounds = true
        panel.contentView = host
        panel.onEscape = { [weak self] in self?.close() }
    }

    func toggle(below anchor: NSRect?) {
        isShown ? close() : show(below: anchor)
    }

    func show(below anchor: NSRect?) {
        guard let anchor else { return }
        state.page = .prayers
        state.dayOffset = 0
        state.presentation += 1

        let size = panel.frame.size
        let screen = NSScreen.screens.first { $0.frame.intersects(anchor) } ?? NSScreen.main
        let visible = screen?.visibleFrame ?? .zero
        var x = anchor.midX - size.width / 2
        x = min(max(x, visible.minX + 8), visible.maxX - size.width - 8)
        let y = anchor.minY - size.height - 6
        panel.setFrameOrigin(NSPoint(x: x.rounded(), y: y.rounded()))

        panel.alphaValue = 0
        panel.orderFrontRegardless()
        panel.makeKey()
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.16
            ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().alphaValue = 1
        }

        monitors.append(NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]) { [weak self] _ in
            MainActor.assumeIsolated { self?.close() }
        } as Any)
        NotificationCenter.default.addObserver(self, selector: #selector(resigned), name: NSApplication.didResignActiveNotification, object: nil)
    }

    @objc private func resigned() { close() }

    func close() {
        guard panel.isVisible else { return }
        monitors.forEach { NSEvent.removeMonitor($0) }
        monitors.removeAll()
        NotificationCenter.default.removeObserver(self, name: NSApplication.didResignActiveNotification, object: nil)
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.12
            panel.animator().alphaValue = 0
        }, completionHandler: { [weak self] in
            MainActor.assumeIsolated {
                self?.panel.orderOut(nil)
                self?.panel.alphaValue = 1
            }
        })
        onClose?()
    }
}

/// Wraps the panel content with the entrance motion and a crisp edge.
private struct PanelRoot: View {
    static let cornerRadius: CGFloat = 16

    @ObservedObject var clock: PrayerClock
    @ObservedObject var prefs: Preferences
    @ObservedObject var panel: PanelState
    let onPreview: () -> Void

    @State private var settled = false

    var body: some View {
        PanelView(clock: clock, prefs: prefs, panel: panel, onPreview: onPreview, onQuit: { NSApp.terminate(nil) })
            .overlay {
                RoundedRectangle(cornerRadius: Self.cornerRadius, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.14), lineWidth: 0.5)
            }
            .scaleEffect(settled ? 1 : 0.975, anchor: .top)
            .offset(y: settled ? 0 : -6)
            .onChange(of: panel.presentation) {
                settled = false
                withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) { settled = true }
            }
            .onAppear {
                withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) { settled = true }
            }
    }
}

final class FloatingPanel: NSPanel {
    var onEscape: (() -> Void)?

    init(contentRect: NSRect) {
        super.init(contentRect: contentRect, styleMask: [.borderless, .nonactivatingPanel, .fullSizeContentView],
                   backing: .buffered, defer: true)
        isFloatingPanel = true
        level = .popUpMenu
        backgroundColor = .clear
        isOpaque = false
        hasShadow = true
        hidesOnDeactivate = false
        isMovable = false
        isReleasedWhenClosed = false
        animationBehavior = .none
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    override func cancelOperation(_ sender: Any?) { onEscape?() }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { onEscape?() } else { super.keyDown(with: event) }
    }
}
