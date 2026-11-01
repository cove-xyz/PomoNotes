import SwiftUI

/// The weekly review: a bar per day, every session with editable notes, and a copy button.
struct WeekView: View {
    @ObservedObject var store: Store
    @State private var offset: Int
    @State private var copied = false

    init(store: Store, offset: Int = 0) {
        self.store = store
        _offset = State(initialValue: offset)
    }

    private var days: [Date] { store.days(ofWeek: offset) }
    private var byDay: [(day: Date, sessions: [Session])] { days.map { ($0, store.sessions(on: $0)) } }
    private var all: [Session] { byDay.flatMap(\.sessions) }
    private var total: TimeInterval { all.reduce(0) { $0 + $1.duration } }

    private var rangeTitle: String {
        let f = Date.FormatStyle().month(.abbreviated).day()
        return "\(days.first!.formatted(f)) – \(days.last!.formatted(f))"
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            if all.isEmpty {
                ContentUnavailableView("No sessions this week", systemImage: "calendar",
                                       description: Text(offset == 0 ? "Start one from the menu bar." : "Try another week."))
                    .frame(maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 22) {
                        ForEach(byDay.filter { !$0.sessions.isEmpty }, id: \.day) { entry in
                            DaySection(store: store, day: entry.day, sessions: entry.sessions)
                        }
                    }
                    .padding(20)
                }
            }
            Divider()
            footer
        }
        .frame(minWidth: 460, minHeight: 480)
    }

    private var header: some View {
        VStack(spacing: 14) {
            HStack {
                Button { offset -= 1 } label: { Image(systemName: "chevron.left") }
                    .keyboardShortcut("[", modifiers: .command)
                Spacer()
                VStack(spacing: 2) {
                    Text(offset == 0 ? "This Week" : offset == -1 ? "Last Week" : rangeTitle)
                        .font(.title3.weight(.semibold))
                    Text((offset >= -1 ? "\(rangeTitle) · " : "") + "\(all.count) session\(all.count == 1 ? "" : "s") · \(total.hoursMinutes)")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button { offset += 1 } label: { Image(systemName: "chevron.right") }
                    .keyboardShortcut("]", modifiers: .command)
                    .disabled(offset >= 0)
            }
            .buttonStyle(.borderless)
            WeekBars(byDay: byDay)
        }
        .padding(20)
    }

    private var footer: some View {
        HStack {
            Text("Click a note to edit it")
                .font(.caption)
                .foregroundStyle(.tertiary)
            Spacer()
            Button(copied ? "Copied" : "Copy Week") { copy() }
                .keyboardShortcut("c", modifiers: [.command, .shift])
                .disabled(all.isEmpty)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
    }

    /// Plain text that pastes cleanly into Slack, email or a doc.
    private func copy() {
        let dayStyle = Date.FormatStyle().weekday(.wide).month(.abbreviated).day()
        var lines = ["Week of \(rangeTitle) · \(all.count) sessions · \(total.hoursMinutes)", ""]
        for (day, sessions) in byDay where !sessions.isEmpty {
            let dayTotal = sessions.reduce(0) { $0 + $1.duration }
            lines.append("\(day.formatted(dayStyle)) · \(sessions.count) sessions · \(dayTotal.hoursMinutes)")
            for s in sessions {
                let notes = s.notes.isEmpty ? "No notes" : s.notes.replacingOccurrences(of: "\n", with: "\n    ")
                lines.append("- \(s.duration.hoursMinutes): \(notes)")
            }
            lines.append("")
        }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(lines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines), forType: .string)
        copied = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { copied = false }
    }
}

private struct WeekBars: View {
    let byDay: [(day: Date, sessions: [Session])]

    var body: some View {
        let totals = byDay.map { $0.sessions.reduce(0) { $0 + $1.duration } }
        let peak = max(totals.max() ?? 0, 3600)
        HStack(alignment: .bottom, spacing: 10) {
            ForEach(Array(byDay.enumerated()), id: \.offset) { i, entry in
                let isToday = Calendar.current.isDateInToday(entry.day)
                VStack(spacing: 5) {
                    Text(totals[i] > 0 ? totals[i].hoursMinutes : " ")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                    RoundedRectangle(cornerRadius: 3)
                        .fill(totals[i] > 0 ? Color.accentColor : Color.secondary.opacity(0.15))
                        .frame(height: max(3, 54 * totals[i] / peak))
                    Text(entry.day.formatted(.dateTime.weekday(.narrow)))
                        .font(.caption.weight(isToday ? .bold : .regular))
                        .foregroundStyle(isToday ? .primary : .secondary)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .frame(height: 86)
    }
}

private struct DaySection: View {
    @ObservedObject var store: Store
    let day: Date
    let sessions: [Session]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(day.formatted(.dateTime.weekday(.wide).month(.abbreviated).day()))
                    .font(.headline)
                Spacer()
                Text("\(sessions.count) · \(sessions.reduce(0) { $0 + $1.duration }.hoursMinutes)")
                    .font(.callout.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            ForEach(sessions) { session in
                SessionRow(store: store, session: session)
            }
        }
    }
}

private struct SessionRow: View {
    @ObservedObject var store: Store
    let session: Session
    @State private var notes = ""
    @State private var hovering = false

    private var timeRange: String {
        let start = session.startTime.formatted(date: .omitted, time: .shortened)
        guard let end = session.endTime else { return start }
        return "\(start) – \(end.formatted(date: .omitted, time: .shortened))"
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(session.duration.hoursMinutes)
                    .font(.callout.weight(.medium).monospacedDigit())
                Text(timeRange)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .frame(width: 92, alignment: .leading)

            TextField("No notes", text: $notes, axis: .vertical)
                .textFieldStyle(.plain)
                .onSubmit { store.updateNotes(session.id, notes) }
                .onChange(of: notes) { _, new in store.updateNotes(session.id, new) }

            Button { confirmDelete() } label: { Image(systemName: "trash") }
                .buttonStyle(.borderless)
                .opacity(hovering ? 1 : 0)
                .help("Delete session")
        }
        .padding(.vertical, 6)
        .padding(.horizontal, 10)
        .background(RoundedRectangle(cornerRadius: 8).fill(hovering ? Color.secondary.opacity(0.08) : .clear))
        .onHover { hovering = $0 }
        .onAppear { notes = session.notes }
        .contextMenu {
            Button("Delete Session", role: .destructive) { confirmDelete() }
        }
    }

    private func confirmDelete() {
        let alert = NSAlert()
        alert.messageText = "Delete this \(session.duration.hoursMinutes) session?"
        alert.informativeText = session.notes.isEmpty ? "It has no notes." : session.notes
        alert.addButton(withTitle: "Delete")
        alert.addButton(withTitle: "Cancel")
        alert.buttons.first?.hasDestructiveAction = true
        if alert.runModal() == .alertFirstButtonReturn { store.delete(session.id) }
    }
}
