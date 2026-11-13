import AppKit
import SwiftUI
import PrayerCore

/// Orchestrates the moment a prayer begins: confetti, banner, chime.
@MainActor
final class CelebrationController {
    private let prefs: Preferences
    private var confettiWindow: NSWindow?
    private var bannerWindow: NSPanel?
    private var bannerDismiss: DispatchWorkItem?
    var onBannerClick: (() -> Void)?

    init(prefs: Preferences) { self.prefs = prefs }

    var bannerView: NSView? { bannerWindow?.contentView }
    var confettiView: NSView? { confettiWindow?.contentView }

    func celebrate(_ prayer: PrayerTime, from anchor: NSRect?, force: Bool = false) {
        if prefs.chime || force { Chime.play() }
        guard prefs.celebrate || force, let anchor else { return }
        let screen = NSScreen.screens.first { $0.frame.intersects(anchor) } ?? NSScreen.main
        guard let screen else { return }
        if !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            confetti(on: screen, from: anchor)
        }
        banner(for: prayer, on: screen, below: anchor)
    }

    private func confetti(on screen: NSScreen, from anchor: NSRect) {
        confettiWindow?.orderOut(nil)
        let frame = screen.frame
        let window = NSWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.ignoresMouseEvents = true
        window.level = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 1)
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        window.isReleasedWhenClosed = false
        let origin = CGPoint(x: anchor.midX - frame.minX, y: frame.maxY - anchor.midY)
        let view = ConfettiView(frame: NSRect(origin: .zero, size: frame.size), origin: origin)
        view.onFinish = { [weak self, weak window] in
            window?.orderOut(nil)
            if self?.confettiWindow === window { self?.confettiWindow = nil }
        }
        window.contentView = view
        window.orderFrontRegardless()
        view.start()
        confettiWindow = window
    }

    private func banner(for prayer: PrayerTime, on screen: NSScreen, below anchor: NSRect) {
        dismissBanner(animated: false)
        let size = ArrivalBannerView.size
        let pad: CGFloat = 30 // room for the shadow
        let frame = NSRect(x: 0, y: 0, width: size.width + pad * 2, height: size.height + pad * 2)
        let panel = NSPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 2)
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.isReleasedWhenClosed = false

        let host = NSHostingView(rootView: BannerHost(prayer: prayer, use24Hour: prefs.use24Hour, pad: pad,
                                                      onDismiss: { [weak self] in self?.dismissBanner(animated: true) },
                                                      onOpen: { [weak self] in
                                                          self?.dismissBanner(animated: true)
                                                          self?.onBannerClick?()
                                                      }))
        host.frame = frame
        panel.contentView = host

        let visible = screen.visibleFrame
        var x = anchor.midX - frame.width / 2
        x = min(max(x, visible.minX - pad + 10), visible.maxX - frame.width + pad - 10)
        panel.setFrameOrigin(NSPoint(x: x, y: anchor.minY - frame.height + pad - 10))
        panel.orderFrontRegardless()
        bannerWindow = panel

        let work = DispatchWorkItem { [weak self] in self?.dismissBanner(animated: true) }
        bannerDismiss = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 11, execute: work)
    }

    func dismissBanner(animated: Bool) {
        bannerDismiss?.cancel()
        guard let window = bannerWindow else { return }
        bannerWindow = nil
        guard animated else { window.orderOut(nil); return }
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.35
            window.animator().alphaValue = 0
        }, completionHandler: { window.orderOut(nil) })
    }
}

private struct BannerHost: View {
    let prayer: PrayerTime
    let use24Hour: Bool
    let pad: CGFloat
    let onDismiss: () -> Void
    let onOpen: () -> Void

    @State private var shown = false

    var body: some View {
        ArrivalBannerView(prayer: prayer, use24Hour: use24Hour, appeared: shown, onDismiss: onDismiss)
            .shadow(color: .black.opacity(0.35), radius: 18, y: 8)
            .onTapGesture(perform: onOpen)
            .scaleEffect(shown ? 1 : 0.9, anchor: .top)
            .offset(y: shown ? 0 : -18)
            .opacity(shown ? 1 : 0)
            .padding(pad)
            .onAppear {
                withAnimation(.spring(response: 0.55, dampingFraction: 0.7).delay(0.18)) { shown = true }
            }
    }
}
