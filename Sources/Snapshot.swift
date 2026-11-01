import AppKit
import SwiftUI

/// `PomoNotes --snapshot <dir>` renders the main views to PNGs using a copy of the data, then exits.
/// Used to check the UI without touching the real store.
@MainActor
enum Snapshot {
    static func runIfRequested() -> Bool {
        let args = CommandLine.arguments
        guard let i = args.firstIndex(of: "--snapshot"), i + 1 < args.count else { return false }
        let out = URL(fileURLWithPath: args[i + 1], isDirectory: true)
        let dataDir = out.appendingPathComponent("data", isDirectory: true)
        try? FileManager.default.createDirectory(at: dataDir, withIntermediateDirectories: true)
        let store = Store(directory: dataDir)
        let clock = Clock()

        render(PopoverView(store: store, clock: clock, openWeek: {}), size: nil, to: out.appendingPathComponent("idle.png"))
        store.start(at: Date().addingTimeInterval(-17 * 60 - 42))
        store.setNotes("- reconciled Meow vs NetSuite cash\n- chasing the B2C2 settlement gap")
        clock.now = Date()
        render(PopoverView(store: store, clock: clock, openWeek: {}), size: nil, to: out.appendingPathComponent("running.png"))
        store.discard()
        render(WeekView(store: store), size: NSSize(width: 520, height: 640), to: out.appendingPathComponent("week-empty.png"))
        // The busiest week on record.
        let weeks = Dictionary(grouping: store.sessions) { Store.calendar.dateInterval(of: .weekOfYear, for: $0.startTime)!.start }
        if let busiest = weeks.max(by: { $0.value.count < $1.value.count })?.key {
            let offset = Store.calendar.dateComponents([.weekOfYear], from: store.weekStart(offset: 0), to: busiest).weekOfYear ?? 0
            render(WeekView(store: store, offset: offset), size: NSSize(width: 520, height: 900), to: out.appendingPathComponent("week.png"))
        }
        let ring = NSImage(size: NSSize(width: 64, height: 16))
        ring.lockFocus()
        for (n, (p, s)) in [(0.0, Ring.State.idle), (0.4, .running), (0.7, .paused), (1.0, .done)].enumerated() {
            Ring.image(progress: p, state: s).draw(in: NSRect(x: n * 16, y: 0, width: 16, height: 16))
        }
        ring.unlockFocus()
        if let tiff = ring.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff) {
            try? rep.representation(using: .png, properties: [:])?.write(to: out.appendingPathComponent("rings.png"))
        }
        return true
    }

    private static func render<V: View>(_ view: V, size: NSSize?, to url: URL) {
        let host = NSHostingView(rootView: view.background(Color(nsColor: .windowBackgroundColor)))
        let fitting = size ?? host.fittingSize
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: fitting), styleMask: [.borderless], backing: .buffered, defer: false)
        window.contentView = host
        host.frame = NSRect(origin: .zero, size: fitting)
        host.layoutSubtreeIfNeeded()
        window.orderFrontRegardless()
        window.makeFirstResponder(nil)
        RunLoop.main.run(until: Date().addingTimeInterval(0.8))
        guard let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { return }
        host.cacheDisplay(in: host.bounds, to: rep)
        try? rep.representation(using: .png, properties: [:])?.write(to: url)
    }
}
