import Combine
import Foundation

/// A finished session. Field names match v1's data.json, so old history loads as-is.
struct Session: Codable, Identifiable, Equatable {
    var id = UUID()
    var date: String            // "2026-10-31", local day the session started
    var sessionNumber: Int
    var startTime: Date
    var endTime: Date?
    var durationSeconds: Int?
    var notes: String

    var duration: TimeInterval { TimeInterval(durationSeconds ?? 0) }
}

/// The session in progress. Saved on every change, so quitting, crashing or
/// restarting never loses it. Time is computed from timestamps, never by counting ticks.
struct ActiveSession: Codable, Equatable {
    var start: Date
    var runningSince: Date?     // nil while paused
    var banked: TimeInterval    // seconds accumulated before the current running stretch
    var notes: String
    var pausedAutomatically = false
    var lastSeen: Date          // heartbeat; time while the app wasn't running isn't counted

    var isPaused: Bool { runningSince == nil }

    func elapsed(at now: Date = Date()) -> TimeInterval {
        banked + (runningSince.map { max(0, now.timeIntervalSince($0)) } ?? 0)
    }
}

private struct SessionFile: Codable { var sessions: [Session] }

@MainActor
final class Store: ObservableObject {
    @Published private(set) var sessions: [Session] = []
    @Published private(set) var active: ActiveSession?
    @Published var focusMinutes: Int = UserDefaults.standard.object(forKey: "focusMinutes") as? Int ?? 25 {
        didSet { UserDefaults.standard.set(focusMinutes, forKey: "focusMinutes") }
    }

    private let dataURL: URL
    private let activeURL: URL
    private var saveNotesWork: DispatchWorkItem?

    static let dayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    static var calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.firstWeekday = 2 // weeks run Monday–Sunday
        return c
    }()

    init(directory: URL? = nil) {
        let dir = directory ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("PomoNotes", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        dataURL = dir.appendingPathComponent("data.json")
        activeURL = dir.appendingPathComponent("active.json")
        load()
    }

    // MARK: Persistence

    private static let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }()

    private static let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.outputFormatting = [.prettyPrinted, .sortedKeys]
        e.dateEncodingStrategy = .iso8601
        return e
    }()

    private func load() {
        if let data = try? Data(contentsOf: dataURL) {
            do {
                sessions = try Store.decoder.decode(SessionFile.self, from: data).sessions
            } catch {
                // Never overwrite a file we couldn't read — set it aside first.
                let backup = dataURL.deletingPathExtension().appendingPathExtension("unreadable-\(Int(Date().timeIntervalSince1970)).json")
                try? FileManager.default.copyItem(at: dataURL, to: backup)
                NSLog("PomoNotes: couldn't read data.json (\(error)); copied to \(backup.lastPathComponent)")
            }
        }
        if let data = try? Data(contentsOf: activeURL), var restored = try? Store.decoder.decode(ActiveSession.self, from: data) {
            // The app wasn't running between lastSeen and now: bank up to lastSeen and pause.
            if let since = restored.runningSince {
                restored.banked += max(0, restored.lastSeen.timeIntervalSince(since))
                restored.runningSince = nil
                restored.pausedAutomatically = true
            }
            active = restored
        }
    }

    private func saveSessions() {
        do {
            try Store.encoder.encode(SessionFile(sessions: sessions)).write(to: dataURL, options: .atomic)
        } catch {
            NSLog("PomoNotes: save failed: \(error)")
        }
    }

    private func saveActive() {
        if let active {
            try? Store.encoder.encode(active).write(to: activeURL, options: .atomic)
        } else {
            try? FileManager.default.removeItem(at: activeURL)
        }
    }

    /// Called every few seconds while a session runs.
    func heartbeat() {
        guard active != nil else { return }
        active?.lastSeen = Date()
        saveActive()
    }

    // MARK: The running session

    func start(at now: Date = Date()) {
        guard active == nil else { return }
        active = ActiveSession(start: now, runningSince: now, banked: 0, notes: "", lastSeen: now)
        saveActive()
    }

    func pause(automatically: Bool = false) {
        guard var a = active, let since = a.runningSince else { return }
        let now = Date()
        a.banked += now.timeIntervalSince(since)
        a.runningSince = nil
        a.pausedAutomatically = automatically
        a.lastSeen = now
        active = a
        saveActive()
    }

    func resume() {
        guard var a = active, a.isPaused else { return }
        a.runningSince = Date()
        a.pausedAutomatically = false
        a.lastSeen = Date()
        active = a
        saveActive()
    }

    func togglePause() {
        guard let a = active else { return }
        a.isPaused ? resume() : pause()
    }

    func setNotes(_ notes: String) {
        guard active != nil, active?.notes != notes else { return }
        active?.notes = notes
        saveNotesWork?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.saveActive() }
        saveNotesWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4, execute: work)
    }

    func finish() {
        guard let a = active else { return }
        let now = Date()
        let seconds = Int(a.elapsed(at: now).rounded())
        add(start: a.start, end: now, seconds: seconds, notes: a.notes)
        active = nil
        saveActive()
    }

    func discard() {
        active = nil
        saveActive()
    }

    // MARK: History

    /// Records a session that wasn't timed: `minutes` long, ending now.
    func log(minutes: Int, notes: String) {
        let end = Date()
        add(start: end.addingTimeInterval(TimeInterval(-minutes * 60)), end: end, seconds: minutes * 60, notes: notes)
    }

    private func add(start: Date, end: Date, seconds: Int, notes: String) {
        let day = Store.dayFormatter.string(from: start)
        let number = sessions.filter { $0.date == day }.count + 1
        let trimmed = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        sessions.append(Session(date: day, sessionNumber: number, startTime: start, endTime: end, durationSeconds: seconds, notes: trimmed))
        saveSessions()
    }

    func updateNotes(_ id: Session.ID, _ notes: String) {
        guard let i = sessions.firstIndex(where: { $0.id == id }), sessions[i].notes != notes else { return }
        sessions[i].notes = notes
        saveSessions()
    }

    func delete(_ id: Session.ID) {
        sessions.removeAll { $0.id == id }
        saveSessions()
    }

    func sessions(on day: Date) -> [Session] {
        let key = Store.dayFormatter.string(from: day)
        return sessions.filter { $0.date == key }.sorted { $0.startTime < $1.startTime }
    }

    /// Monday of the week `offset` weeks from this one.
    func weekStart(offset: Int) -> Date {
        let cal = Store.calendar
        let monday = cal.dateInterval(of: .weekOfYear, for: Date())!.start
        return cal.date(byAdding: .weekOfYear, value: offset, to: monday)!
    }

    func days(ofWeek offset: Int) -> [Date] {
        let start = weekStart(offset: offset)
        return (0..<7).map { Store.calendar.date(byAdding: .day, value: $0, to: start)! }
    }
}

extension TimeInterval {
    /// 1h 42m · 27m · 0m
    var hoursMinutes: String {
        let minutes = Int(self / 60)
        return minutes >= 60 ? "\(minutes / 60)h \(minutes % 60)m" : "\(minutes)m"
    }

    /// 18:42 · 1:02:05
    var clock: String {
        let s = Int(self)
        return s >= 3600 ? String(format: "%d:%02d:%02d", s / 3600, (s / 60) % 60, s % 60) : String(format: "%d:%02d", s / 60, s % 60)
    }
}
