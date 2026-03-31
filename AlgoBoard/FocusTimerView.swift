import SwiftUI
import AppKit
import UserNotifications

struct FocusTimerView: View {
    @EnvironmentObject private var store: AppStore
    @State private var label = "Homework Focus"
    @State private var selectedHours = 1
    @State private var selectedMinutes = 0

    private let quickPresets: [(String, TimeInterval, String)] = [
        ("25m", 25 * 60, "leaf.fill"),
        ("1h", 60 * 60, "book.fill"),
        ("90m", 90 * 60, "target")
    ]

    private let columns = [
        GridItem(.adaptive(minimum: 260), spacing: 18)
    ]

    var body: some View {
        ZStack {
            StudyBackground()

            ScrollView {
                LazyVGrid(columns: columns, alignment: .leading, spacing: 18) {
                    clockCard
                    activeTimerCard
                    presetsCard
                    customTimerCard
                    permissionCard
                }
                .padding(20)
            }
        }
        .navigationTitle("Focus Timer")
    }

    private var clockCard: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            VStack(alignment: .leading, spacing: 14) {
                Text("Current time")
                    .font(.headline)
                    .foregroundStyle(.secondary)

                Text(context.date.formatted(.dateTime.hour().minute().second()))
                    .font(.system(size: 40, weight: .bold, design: .rounded))
                    .monospacedDigit()

                Text(context.date.formatted(.dateTime.weekday(.wide).month().day()))
                    .foregroundStyle(.secondary)

                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, minHeight: 210, alignment: .leading)
            .padding(24)
            .glassCard()
        }
    }

    private var activeTimerCard: some View {
        Group {
            if let session = store.timerSession {
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    let remaining = max(0, session.endDate.timeIntervalSince(context.date))
                    VStack(alignment: .leading, spacing: 16) {
                        Label("Current focus session", systemImage: "hourglass.bottomhalf.filled")
                            .font(.headline)

                        Text(session.label)
                            .font(.title2.bold())

                        Text(remaining.clockFormat)
                            .font(.system(size: 44, weight: .bold, design: .rounded))
                            .monospacedDigit()

                        HStack {
                            Text("Ends at \(session.endDate.formatted(date: .omitted, time: .shortened))")
                                .foregroundStyle(.secondary)
                            Spacer()
                            Button(role: .destructive) {
                                store.cancelTimer()
                            } label: {
                                Label("Stop", systemImage: "stop.fill")
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(.pink)
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: 210, alignment: .leading)
                    .padding(24)
                    .glassCard()
                }
            } else {
                VStack(alignment: .leading, spacing: 14) {
                    Label("No active timer", systemImage: "timer")
                        .font(.headline)
                    Text("Start a focus block for homework, reading, or problem sets. The timer still saves locally if you close the app.")
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, minHeight: 210, alignment: .leading)
                .padding(24)
                .glassCard()
            }
        }
    }

    private var presetsCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Quick start")
                .font(.headline)

            HStack(spacing: 12) {
                ForEach(quickPresets, id: \.0) { preset in
                    Button {
                        store.startTimer(duration: preset.1, label: label)
                    } label: {
                        VStack(spacing: 10) {
                            Image(systemName: preset.2)
                                .font(.title3)
                            Text(preset.0)
                                .font(.headline)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 18)
                        .background(
                            RoundedRectangle(cornerRadius: 22, style: .continuous)
                                .fill(Color.white.opacity(0.05))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 22, style: .continuous)
                                .stroke(Color.white.opacity(0.06), lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .frame(maxWidth: .infinity, minHeight: 210, alignment: .topLeading)
        .padding(24)
        .glassCard()
    }

    private var customTimerCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Custom timer")
                .font(.headline)

            TextField("Label", text: $label)
                .textFieldStyle(.roundedBorder)

            HStack(spacing: 14) {
                Stepper(value: $selectedHours, in: 0...8) {
                    Label("Hours: \(selectedHours)", systemImage: "clock")
                }

                Stepper(value: $selectedMinutes, in: 0...59, step: 5) {
                    Label("Minutes: \(selectedMinutes)", systemImage: "timer")
                }
            }
            .font(.subheadline.weight(.medium))

            Button {
                store.startTimer(hours: selectedHours, minutes: selectedMinutes, label: label)
            } label: {
                Label("Start timer", systemImage: "play.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(Color.studyAccent)
            .controlSize(.large)
        }
        .frame(maxWidth: .infinity, minHeight: 210, alignment: .topLeading)
        .padding(24)
        .glassCard()
    }

    private var permissionCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Alarm permission")
                .font(.headline)

            Text(permissionDescription)
                .foregroundStyle(.secondary)

            if store.notificationStatus == .notDetermined {
                Button("Allow notifications") {
                    Task {
                        await store.requestNotificationPermissionIfNeeded()
                        await store.refreshNotificationStatus()
                    }
                }
                .buttonStyle(.bordered)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 210, alignment: .topLeading)
        .padding(24)
        .glassCard()
    }

    private var permissionDescription: String {
        switch store.notificationStatus {
        case .authorized, .provisional, .ephemeral:
            return "Notifications are enabled, so finished timers can alert you even if you leave the app."
        case .denied:
            return "Notifications are off. You can still use the timer, but you will not get an alarm banner or sound."
        case .notDetermined:
            return "Enable notifications so your homework timer can ring like an alarm when it finishes."
        @unknown default:
            return "Notification status unavailable."
        }
    }
}


@MainActor
final class FloatingTimerOverlayController {
    static let shared = FloatingTimerOverlayController()

    private var panel: NSPanel?
    private var hostingController: NSHostingController<FloatingTimerOverlayView>?
    private var currentSession: TimerSession?

    func update(session: TimerSession?) {
        currentSession = session

        guard let session, session.endDate > Date() else {
            hide()
            return
        }

        if panel == nil || hostingController == nil {
            createPanel(with: session)
        } else {
            hostingController?.rootView = FloatingTimerOverlayView(session: session)
        }

        positionPanel()
        panel?.orderFrontRegardless()
    }

    private func createPanel(with session: TimerSession) {
        let content = FloatingTimerOverlayView(session: session)
        let hosting = NSHostingController(rootView: content)

        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 280, height: 110),
            styleMask: [.nonactivatingPanel, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        panel.isFloatingPanel = true
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.isMovableByWindowBackground = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.contentViewController = hosting

        self.panel = panel
        self.hostingController = hosting
    }

    private func positionPanel() {
        guard let panel else { return }
        let targetScreen = panel.screen ?? NSScreen.main ?? NSScreen.screens.first
        guard let screen = targetScreen else { return }

        let visibleFrame = screen.visibleFrame
        let size = panel.frame.size
        let origin = CGPoint(
            x: visibleFrame.maxX - size.width - 18,
            y: visibleFrame.maxY - size.height - 18
        )
        panel.setFrameOrigin(origin)
    }

    func hide() {
        panel?.orderOut(nil)
    }
}

private struct FloatingTimerOverlayView: View {
    let session: TimerSession

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let remaining = max(0, session.endDate.timeIntervalSince(context.date))

            HStack(spacing: 14) {
                Image(systemName: "timer")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(Color.studyAccent)
                    .frame(width: 42, height: 42)
                    .background(Circle().fill(Color.studyAccent.opacity(0.15)))

                VStack(alignment: .leading, spacing: 4) {
                    Text(session.label)
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                        .lineLimit(1)
                    Text(remaining.clockFormat)
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                        .monospacedDigit()
                    Text("Ends \(session.endDate.formatted(date: .omitted, time: .shortened))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .frame(width: 280, height: 110, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(.ultraThinMaterial)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(Color.white.opacity(0.12), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.28), radius: 18, x: 0, y: 10)
        }
        .frame(width: 280, height: 110)
    }
}
