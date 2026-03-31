import SwiftUI
import AppKit

struct StudyBackground: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.05, green: 0.06, blue: 0.10),
                    Color(red: 0.08, green: 0.09, blue: 0.14),
                    Color(red: 0.04, green: 0.05, blue: 0.08)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            Circle()
                .fill(Color.studyAccent.opacity(0.22))
                .frame(width: 420, height: 420)
                .blur(radius: 100)
                .offset(x: 280, y: -240)

            Circle()
                .fill(Color.studyPink.opacity(0.16))
                .frame(width: 380, height: 380)
                .blur(radius: 110)
                .offset(x: -300, y: 240)
        }
        .ignoresSafeArea()
    }
}

extension View {
    func glassCard(cornerRadius: CGFloat = 28) -> some View {
        self
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(Color.white.opacity(0.05))
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(Color.white.opacity(0.08), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.28), radius: 24, x: 0, y: 14)
    }

    func inspectorCard() -> some View {
        self
            .padding(18)
            .glassCard(cornerRadius: 24)
    }
}

extension Date {
    var relativeDescription: String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .full
        return formatter.localizedString(for: self, relativeTo: .now)
    }
}

extension TimeInterval {
    var clockFormat: String {
        let totalSeconds = max(Int(self.rounded()), 0)
        let hours = totalSeconds / 3600
        let minutes = (totalSeconds % 3600) / 60
        let seconds = totalSeconds % 60

        if hours > 0 {
            return String(format: "%02d:%02d:%02d", hours, minutes, seconds)
        }
        return String(format: "%02d:%02d", minutes, seconds)
    }
}

extension Color {
    static let studyAccent = Color(red: 0.49, green: 0.63, blue: 1.0)
    static let studyPink = Color(red: 0.95, green: 0.48, blue: 0.78)
    static let studyCanvas = Color(red: 0.10, green: 0.11, blue: 0.15)
    static let studyCanvasGrid = Color.white.opacity(0.06)

    static func fromHex(_ hex: String, opacity: Double = 1.0) -> Color {
        guard let nsColor = NSColor(hex: hex) else {
            return .white.opacity(opacity)
        }
        return Color(nsColor: nsColor).opacity(opacity)
    }
}

extension NSColor {
    convenience init?(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        guard cleaned.count == 6, let value = Int(cleaned, radix: 16) else { return nil }

        let red = CGFloat((value >> 16) & 0xFF) / 255.0
        let green = CGFloat((value >> 8) & 0xFF) / 255.0
        let blue = CGFloat(value & 0xFF) / 255.0

        self.init(red: red, green: green, blue: blue, alpha: 1.0)
    }
}


extension Notification.Name {
    static let algoBoardUndo = Notification.Name("AlgoBoardUndo")
}
