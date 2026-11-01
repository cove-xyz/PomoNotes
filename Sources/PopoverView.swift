import ServiceManagement
import SwiftUI

/// Everything lives in one popover: start, the running timer with its notes, and today's log.
struct PopoverView: View {
    @ObservedObject var store: Store
    @ObservedObject var clock: Clock
    var openWeek: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let active = store.active {
                RunningView(store: store, active: active, now: clock.now)
            } else {
                IdleView(store: store, openWeek: openWeek)
            }
        }
        .frame(width: 330)
        .background(.regularMaterial)
    }
}

// MARK: Running

private struct RunningView: View {
    @ObservedObject var store: Store
    let active: ActiveSession
    let now: Date
    @State private var notes = ""
    @FocusState private var notesFocused: Bool

    private var target: TimeInterval { TimeInterval(store.focusMinutes * 60) }
    private var elapsed: TimeInterval { active.elapsed(at: now) }
    private var overtime: Bool { elapsed >= target }
    private var sessionNumber: Int { store.sessions(on: active.start).count + 1 }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Session \(sessionNumber)")
                    .font(.headline)
                Text("since \(active.start.formatted(date: .omitted, time: .shortened))")
                    .foregroundStyle(.secondary)
                Spacer()
                SettingsMenu(store: store)
            }

            VStack(spacing: 8) {
                Text(overtime ? "+" + (elapsed - target).clock : (target - elapsed).clock)
                    .font(.system(size: 52, weight: .light, design: .rounded).monospacedDigit())
                    .foregroundStyle(overtime ? Color.red : (active.isPaused ? Color.secondary : Color.primary))
                    .contentTransition(.numericText())
                    .frame(maxWidth: .infinity)
                ProgressView(value: min(elapsed, target), total: target)
                    .progressViewStyle(.linear)
                    .tint(overtime ? .red : .accentColor)
                Text(active.isPaused ? (active.pausedAutomatically ? "Paused while you were away" : "Paused") : "\(elapsed.clock) focused")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            ZStack(alignment: .topLeading) {
                TextEditor(text: $notes)
                    .font(.body)
                    .scrollContentBackground(.hidden)
                    .focused($notesFocused)
                    .padding(6)
                if notes.isEmpty {
                    Text("What are you working on?")
                        .foregroundStyle(.tertiary)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .allowsHitTesting(false)
                }
            }
            .frame(height: 140)
            .background(RoundedRectangle(cornerRadius: 8).fill(Color(nsColor: .textBackgroundColor).opacity(0.6)))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(.separator))

            HStack {
                Button(active.isPaused ? "Resume" : "Pause") { store.togglePause() }
                    .keyboardShortcut("p", modifiers: .command)
                Button(role: .destructive) { confirmDiscard() } label: { Image(systemName: "trash") }
                    .help("Discard this session")
                Spacer()
                Button("Finish") { store.setNotes(notes); store.finish() }
                    .keyboardShortcut(.return, modifiers: .command)
                    .buttonStyle(.borderedProminent)
                    .help("Finish and save (⌘↩)")
            }
            .controlSize(.large)
        }
        .padding(16)
        .onAppear {
            notes = active.notes
            notesFocused = true
        }
        .onChange(of: notes) { _, new in store.setNotes(new) }
    }

    private func confirmDiscard() {
        let alert = NSAlert()
        alert.messageText = "Discard this session?"
        alert.informativeText = "Its time and notes won't be saved."
        alert.addButton(withTitle: "Discard")
        alert.addButton(withTitle: "Keep")
        alert.buttons.first?.hasDestructiveAction = true
        if alert.runModal() == .alertFirstButtonReturn { store.discard() }
    }
}

// MARK: Idle

private struct IdleView: View {
    @ObservedObject var store: Store
    var openWeek: () -> Void
    @State private var logging = false
    @State private var logMinutes = ""
    @State private var logNotes = ""

    private var today: [Session] { store.sessions(on: Date()) }
    private var todayTotal: TimeInterval { today.reduce(0) { $0 + $1.duration } }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text("Today").font(.headline)
                Text(today.isEmpty ? "No sessions yet" : "\(today.count) session\(today.count == 1 ? "" : "s") · \(todayTotal.hoursMinutes)")
                    .foregroundStyle(.secondary)
                Spacer()
                SettingsMenu(store: store)
            }

            Button { store.start() } label: {
                Label("Start Focus", systemImage: "play.fill")
                    .font(.title3.weight(.medium))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .keyboardShortcut(.return, modifiers: .command)

            if !today.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(today.reversed()) { session in
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            Text(session.startTime.formatted(date: .omitted, time: .shortened))
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                                .frame(width: 58, alignment: .leading)
                            Text(session.notes.isEmpty ? "No notes" : session.notes)
                                .lineLimit(2)
                                .foregroundStyle(session.notes.isEmpty ? .tertiary : .primary)
                            Spacer(minLength: 4)
                            Text(session.duration.hoursMinutes)
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .font(.callout)
            }

            if logging {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        TextField("Minutes", text: $logMinutes)
                            .frame(width: 70)
                        TextField("Notes", text: $logNotes)
                    }
                    .textFieldStyle(.roundedBorder)
                    HStack {
                        Spacer()
                        Button("Cancel") { resetLog() }
                        Button("Add Session") {
                            if let m = Int(logMinutes), m > 0 { store.log(minutes: m, notes: logNotes) }
                            resetLog()
                        }
                        .disabled((Int(logMinutes) ?? 0) <= 0)
                        .keyboardShortcut(.defaultAction)
                    }
                }
            }

            Divider()

            HStack {
                Button { openWeek() } label: { Label("This Week", systemImage: "calendar") }
                    .keyboardShortcut("w", modifiers: .command)
                Spacer()
                if !logging {
                    Button { logging = true } label: { Label("Log Past Session", systemImage: "plus") }
                }
            }
            .buttonStyle(.borderless)
        }
        .padding(16)
    }

    private func resetLog() {
        logging = false
        logMinutes = ""
        logNotes = ""
    }
}

// MARK: Settings

struct SettingsMenu: View {
    @ObservedObject var store: Store
    @State private var openAtLogin = SMAppService.mainApp.status == .enabled

    var body: some View {
        Menu {
            Picker("Focus Length", selection: $store.focusMinutes) {
                ForEach([15, 25, 30, 45, 50, 60, 90], id: \.self) { Text("\($0) minutes").tag($0) }
            }
            Toggle("Open at Login", isOn: Binding(
                get: { openAtLogin },
                set: { on in
                    try? on ? SMAppService.mainApp.register() : SMAppService.mainApp.unregister()
                    openAtLogin = SMAppService.mainApp.status == .enabled
                }))
            Divider()
            Text("⌃⌥P opens PomoNotes from anywhere")
            Divider()
            Button("Quit PomoNotes") { NSApp.terminate(nil) }
        } label: {
            Image(systemName: "ellipsis.circle")
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
    }
}
