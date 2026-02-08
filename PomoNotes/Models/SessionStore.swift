import Foundation

class SessionStore: ObservableObject {
    @Published var sessions: [Session] = []

    private let fileURL: URL

    init() {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let pomoNotesDir = appSupport.appendingPathComponent("PomoNotes")

        // Create directory if needed
        try? FileManager.default.createDirectory(at: pomoNotesDir, withIntermediateDirectories: true)

        fileURL = pomoNotesDir.appendingPathComponent("data.json")
        loadSessions()
    }

    func loadSessions() {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            sessions = []
            return
        }

        do {
            let data = try Data(contentsOf: fileURL)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            let sessionData = try decoder.decode(SessionData.self, from: data)
            sessions = sessionData.sessions
        } catch {
            print("Error loading sessions: \(error)")
            sessions = []
        }
    }

    func saveSessions() {
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(SessionData(sessions: sessions))
            try data.write(to: fileURL, options: .atomic)
        } catch {
            print("Error saving sessions: \(error)")
        }
    }

    func addSession(_ session: Session) {
        sessions.append(session)
        saveSessions()
    }

    func getSessionCountForToday() -> Int {
        let today = dateString(from: Date())
        return sessions.filter { $0.date == today }.count
    }

    func getSessionsForCurrentWeek() -> [Session] {
        return getSessionsForWeek(offset: 0)
    }

    func getSessionsForWeek(offset: Int) -> [Session] {
        guard let (monday, sunday) = getWeekRange(offset: offset) else { return [] }

        let mondayString = dateString(from: monday)
        let sundayString = dateString(from: sunday)

        return sessions.filter { session in
            session.date >= mondayString && session.date <= sundayString
        }.sorted { $0.startTime < $1.startTime }
    }

    func getWeekRange(offset: Int = 0) -> (start: Date, end: Date)? {
        var calendar = Calendar(identifier: .gregorian)
        calendar.firstWeekday = 2 // Monday = 2
        let today = Date()

        // Get the start of today
        let startOfToday = calendar.startOfDay(for: today)

        // Find what weekday today is (1 = Sunday, 2 = Monday, ..., 7 = Saturday)
        let weekday = calendar.component(.weekday, from: startOfToday)

        // Calculate days since Monday (Monday = 2, so if today is Monday, diff = 0)
        // If weekday is 1 (Sunday), we want to go back 6 days to Monday
        let daysSinceMonday = (weekday == 1) ? 6 : (weekday - 2)

        guard let currentMonday = calendar.date(byAdding: .day, value: -daysSinceMonday, to: startOfToday) else { return nil }

        // Apply week offset
        guard let monday = calendar.date(byAdding: .weekOfYear, value: offset, to: currentMonday) else { return nil }
        guard let sunday = calendar.date(byAdding: .day, value: 6, to: monday) else { return nil }

        return (monday, sunday)
    }

    private func dateString(from date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }
}
