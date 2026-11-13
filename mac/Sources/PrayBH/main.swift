import AppKit

let args = CommandLine.arguments
if let i = args.firstIndex(of: "--snapshots"), i + 1 < args.count {
    let only = args.firstIndex(of: "--only").flatMap { $0 + 1 < args.count ? args[$0 + 1] : nil }
    MainActor.assumeIsolated { Snapshots.run(into: args[i + 1], only: only) }
    exit(0)
}

let app = NSApplication.shared
let delegate = MainActor.assumeIsolated { AppDelegate() }
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
