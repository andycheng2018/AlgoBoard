import Foundation
import UserNotifications

@MainActor
final class AppStore: ObservableObject {
    @Published var whiteboards: [Whiteboard] = []
    @Published var tasks: [TodoItem] = []
    @Published var timerSession: TimerSession?
    @Published var quickNote = ""
    @Published var notificationStatus: UNAuthorizationStatus = .notDetermined

    private let notificationID = "algoboard.timer.finished"
    private let saveURL: URL

    init() {
        let fileManager = FileManager.default
        let appSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            .appendingPathComponent("AlgoBoard", isDirectory: true)
        try? fileManager.createDirectory(at: appSupport, withIntermediateDirectories: true, attributes: nil)

        let legacyFolder = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            .appendingPathComponent("StudyBoard", isDirectory: true)
        let legacyURL = legacyFolder.appendingPathComponent("studyboard_state.json")

        self.saveURL = appSupport.appendingPathComponent("algoboard_state.json")

        if !fileManager.fileExists(atPath: self.saveURL.path), fileManager.fileExists(atPath: legacyURL.path) {
            try? fileManager.copyItem(at: legacyURL, to: self.saveURL)
        }

        load()
        refreshTimerState()
    }

    func bootstrap() async {
        await refreshNotificationStatus()
    }

    func createWhiteboard(title: String? = nil) -> Whiteboard {
        let count = whiteboards.count + 1
        let board = Whiteboard(title: title ?? "Canvas \(count)")
        whiteboards.insert(board, at: 0)
        persist()
        return board
    }

    func updateWhiteboard(_ whiteboard: Whiteboard) {
        guard let index = whiteboards.firstIndex(where: { $0.id == whiteboard.id }) else { return }
        whiteboards[index] = whiteboard
        whiteboards.sort { $0.updatedAt > $1.updatedAt }
        persist()
    }

    func deleteWhiteboard(id: UUID) {
        whiteboards.removeAll { $0.id == id }
        persist()
    }

    func addTask(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        tasks.insert(TodoItem(text: trimmed), at: 0)
        persist()
    }

    func updateTaskText(_ id: UUID, text: String) {
        guard let index = tasks.firstIndex(where: { $0.id == id }) else { return }
        tasks[index].text = text
        persist()
    }

    func toggleTask(_ id: UUID) {
        guard let index = tasks.firstIndex(where: { $0.id == id }) else { return }
        tasks[index].isCompleted.toggle()
        persist()
    }

    func deleteTask(_ id: UUID) {
        tasks.removeAll { $0.id == id }
        persist()
    }

    func updateQuickNote(_ text: String) {
        quickNote = text
        persist()
    }

    func startTimer(hours: Int, minutes: Int, label: String) {
        let duration = TimeInterval((hours * 3600) + (minutes * 60))
        startTimer(duration: duration, label: label)
    }

    func startTimer(duration: TimeInterval, label: String) {
        guard duration > 0 else { return }
        let cleanedLabel = label.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalLabel = cleanedLabel.isEmpty ? "Homework Focus" : cleanedLabel
        let now = Date()

        timerSession = TimerSession(
            label: finalLabel,
            duration: duration,
            startDate: now,
            endDate: now.addingTimeInterval(duration)
        )

        persist()

        Task {
            await requestNotificationPermissionIfNeeded()
            scheduleTimerNotification()
        }
    }

    func cancelTimer() {
        timerSession = nil
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [notificationID])
        persist()
    }

    func refreshTimerState() {
        guard let timerSession else { return }
        if timerSession.endDate <= Date() {
            self.timerSession = nil
            UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [notificationID])
            persist()
        }
    }

    func persist() {
        let snapshot = PersistedState(
            whiteboards: whiteboards.sorted(by: { $0.updatedAt > $1.updatedAt }),
            tasks: tasks,
            timerSession: timerSession,
            quickNote: quickNote
        )

        do {
            let data = try JSONEncoder.pretty.encode(snapshot)
            try data.write(to: saveURL, options: [.atomic])
        } catch {
            print("Failed to save AlgoBoard state: \(error)")
        }
    }

    func load() {
        guard FileManager.default.fileExists(atPath: saveURL.path) else {
            whiteboards = []
            tasks = []
            timerSession = nil
            quickNote = ""
            return
        }

        do {
            let data = try Data(contentsOf: saveURL)
            let decoded = try JSONDecoder.pretty.decode(PersistedState.self, from: data)
            whiteboards = decoded.whiteboards.sorted(by: { $0.updatedAt > $1.updatedAt })
            tasks = decoded.tasks
            timerSession = decoded.timerSession
            quickNote = decoded.quickNote
        } catch {
            print("Failed to load AlgoBoard state: \(error)")
            whiteboards = []
            tasks = []
            timerSession = nil
            quickNote = ""
        }
    }

    func refreshNotificationStatus() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        notificationStatus = settings.authorizationStatus
    }

    func requestNotificationPermissionIfNeeded() async {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        notificationStatus = settings.authorizationStatus

        guard settings.authorizationStatus == .notDetermined else { return }

        do {
            let granted = try await center.requestAuthorization(options: [.alert, .sound, .badge])
            notificationStatus = granted ? .authorized : .denied
        } catch {
            print("Notification request failed: \(error)")
        }
    }

    private func scheduleTimerNotification() {
        guard let timerSession else { return }

        let content = UNMutableNotificationContent()
        content.title = "Focus timer finished"
        content.body = "\(timerSession.label) is done."
        content.sound = .default

        let interval = max(1, timerSession.endDate.timeIntervalSinceNow)
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
        let request = UNNotificationRequest(identifier: notificationID, content: content, trigger: trigger)

        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [notificationID])
        center.add(request)
    }
}

private extension JSONEncoder {
    static var pretty: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }
}

private extension JSONDecoder {
    static var pretty: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
