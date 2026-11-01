import AppKit
import Carbon.HIToolbox
import Combine
import ServiceManagement
import SwiftUI

/// Ticks once a second so views can render the time. The time itself always comes from timestamps.
@MainActor
final class Clock: ObservableObject {
    @Published var now = Date()
}

@main
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate {
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        app.run()
    }

    private let store = Store()
    private let clock = Clock()
    private var item: NSStatusItem!
    private let popover = NSPopover()
    private var weekWindow: NSWindow?
    private var ticker: Timer?
    private var bag = Set<AnyCancellable>()
    private var hotKey: EventHotKeyRef?

    func applicationDidFinishLaunching(_ note: Notification) {
        if Snapshot.runIfRequested() { exit(0) }
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.target = self
        item.button?.action = #selector(togglePopover)
        item.button?.imagePosition = .imageLeading

        popover.behavior = .transient
        popover.animates = true
        popover.delegate = self
        let host = NSHostingController(rootView: PopoverView(store: store, clock: clock, openWeek: { [weak self] in self?.showWeek() }))
        // Let the popover follow SwiftUI's size, so it stays anchored under the menu bar as content changes.
        host.sizingOptions = [.preferredContentSize]
        popover.contentViewController = host

        store.$active.sink { [weak self] _ in DispatchQueue.main.async { self?.render() } }.store(in: &bag)
        store.$focusMinutes.sink { [weak self] _ in DispatchQueue.main.async { self?.render() } }.store(in: &bag)

        // A plain Timer in .common mode keeps ticking while menus are open.
        let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        RunLoop.main.add(timer, forMode: .common)
        ticker = timer

        observeAway()
        registerHotKey()
        render()

        if !UserDefaults.standard.bool(forKey: "didFirstLaunch") {
            UserDefaults.standard.set(true, forKey: "didFirstLaunch")
            try? SMAppService.mainApp.register()
        }
        // A session restored after a quit or restart comes back paused — show it.
        if store.active?.pausedAutomatically == true { showPopover() }
        if UserDefaults.standard.bool(forKey: "debugFrames") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in self?.showPopover() }
        }
    }

    private var tickCount = 0
    private func tick() {
        guard let active = store.active else { return }
        if !active.isPaused || popover.isShown { clock.now = Date() }
        render()
        tickCount += 1
        if tickCount % 15 == 0 { store.heartbeat() }
    }

    // MARK: Menu bar

    private func render() {
        guard let button = item.button else { return }
        let target = TimeInterval(store.focusMinutes * 60)
        guard let active = store.active else {
            button.image = Ring.image(progress: 0, state: .idle)
            button.attributedTitle = NSAttributedString()
            button.toolTip = "PomoNotes — ⌃⌥P"
            return
        }
        let elapsed = active.elapsed()
        let overtime = elapsed >= target
        button.image = Ring.image(progress: elapsed / target, state: active.isPaused ? .paused : overtime ? .done : .running)
        let text = overtime ? "+" + (elapsed - target).clock : (target - elapsed).clock
        var attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .regular),
            .baselineOffset: 0.5,
        ]
        if overtime { attrs[.foregroundColor] = NSColor.systemRed }
        else if active.isPaused { attrs[.foregroundColor] = NSColor.secondaryLabelColor }
        button.attributedTitle = NSAttributedString(string: " " + text, attributes: attrs)
        button.toolTip = active.isPaused ? "Paused — \(elapsed.clock) so far" : "\(elapsed.clock) focused"
    }

    // MARK: Popover

    @objc private func togglePopover() {
        popover.isShown ? popover.performClose(nil) : showPopover()
    }

    private func showPopover() {
        guard let button = item.button else { return }
        clock.now = Date()
        if let view = popover.contentViewController?.view {
            view.layoutSubtreeIfNeeded()
            popover.contentSize = view.fittingSize // open at the real size, not NSPopover's default
        }
        NSApp.activate()
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
        if UserDefaults.standard.bool(forKey: "debugFrames") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
                NSLog("PomoNotes frames: button=\(String(describing: button.window?.frame)) popover=\(String(describing: self?.popover.contentViewController?.view.window?.frame)) content=\(String(describing: self?.popover.contentSize)) screen=\(String(describing: button.window?.screen?.frame))")
            }
        }
    }

    /// Drag the popover away from the menu bar to keep it open as a floating notes window.
    func popoverShouldDetach(_ popover: NSPopover) -> Bool { true }

    private func showWeek() {
        popover.performClose(nil)
        if weekWindow == nil {
            let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 520, height: 640),
                                  styleMask: [.titled, .closable, .resizable, .miniaturizable, .fullSizeContentView],
                                  backing: .buffered, defer: false)
            window.title = "PomoNotes"
            window.titlebarAppearsTransparent = true
            window.isReleasedWhenClosed = false
            window.contentView = NSHostingView(rootView: WeekView(store: store))
            window.setFrameAutosaveName("WeekWindow")
            if !window.setFrameUsingName("WeekWindow") { window.center() }
            weekWindow = window
        }
        NSApp.activate()
        weekWindow?.makeKeyAndOrderFront(nil)
        weekWindow?.makeFirstResponder(nil) // don't drop the cursor into (and select) the first note
    }

    // MARK: Away detection

    /// Sleep or a locked screen pauses the session; coming back shows it so you can resume.
    private func observeAway() {
        let ws = NSWorkspace.shared.notificationCenter
        ws.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.store.pause(automatically: true) }
        }
        ws.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.cameBack() }
        }
        let dnc = DistributedNotificationCenter.default()
        dnc.addObserver(forName: .init("com.apple.screenIsLocked"), object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.store.pause(automatically: true) }
        }
        dnc.addObserver(forName: .init("com.apple.screenIsUnlocked"), object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.cameBack() }
        }
    }

    private func cameBack() {
        guard store.active?.pausedAutomatically == true else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in self?.showPopover() }
    }

    // MARK: Global hotkey ⌃⌥P

    private func registerHotKey() {
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let selfPtr = Unmanaged.passUnretained(self).toOpaque()
        InstallEventHandler(GetApplicationEventTarget(), { _, _, userData in
            guard let userData else { return noErr }
            let delegate = Unmanaged<AppDelegate>.fromOpaque(userData).takeUnretainedValue()
            DispatchQueue.main.async { MainActor.assumeIsolated { delegate.togglePopover() } }
            return noErr
        }, 1, &spec, selfPtr, nil)
        let id = EventHotKeyID(signature: OSType(0x504F4D4F), id: 1) // 'POMO'
        RegisterEventHotKey(UInt32(kVK_ANSI_P), UInt32(controlKey | optionKey), id, GetApplicationEventTarget(), 0, &hotKey)
    }
}

/// The menu bar glyph: a ring that fills over the focus length.
enum Ring {
    enum State { case idle, running, paused, done }

    static func image(progress: Double, state: State) -> NSImage {
        let size = NSSize(width: 16, height: 16)
        let image = NSImage(size: size, flipped: false) { rect in
            let inset = rect.insetBy(dx: 1.75, dy: 1.75)
            let center = NSPoint(x: rect.midX, y: rect.midY)
            let radius = inset.width / 2
            let track = NSBezierPath(ovalIn: inset)
            track.lineWidth = 1.5
            NSColor.black.withAlphaComponent(state == .idle ? 1 : 0.3).setStroke()
            track.stroke()

            switch state {
            case .idle:
                NSBezierPath(ovalIn: NSRect(x: center.x - 1.75, y: center.y - 1.75, width: 3.5, height: 3.5)).fill()
            case .running, .done:
                let arc = NSBezierPath()
                let end = 90 - 360 * min(max(progress, 0.02), 1)
                arc.appendArc(withCenter: center, radius: radius, startAngle: 90, endAngle: end, clockwise: true)
                arc.lineWidth = 2
                arc.lineCapStyle = .round
                NSColor.black.setStroke()
                arc.stroke()
                if state == .done {
                    NSBezierPath(ovalIn: NSRect(x: center.x - 2.5, y: center.y - 2.5, width: 5, height: 5)).fill()
                }
            case .paused:
                NSColor.black.setFill()
                NSBezierPath(roundedRect: NSRect(x: center.x - 2.5, y: center.y - 2.75, width: 1.75, height: 5.5), xRadius: 0.6, yRadius: 0.6).fill()
                NSBezierPath(roundedRect: NSRect(x: center.x + 0.75, y: center.y - 2.75, width: 1.75, height: 5.5), xRadius: 0.6, yRadius: 0.6).fill()
            }
            return true
        }
        image.isTemplate = true
        return image
    }
}
