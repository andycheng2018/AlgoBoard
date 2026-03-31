import Foundation

struct DrawingPoint: Codable, Hashable {
    var x: Double
    var y: Double
}

enum StrokeKind: String, Codable, CaseIterable, Hashable {
    case freehand
    case line
    case arrow
    case rectangle
    case ellipse
}

enum DrawingTool: String, CaseIterable, Identifiable, Hashable {
    case select
    case hand
    case freehand
    case line
    case arrow
    case rectangle
    case ellipse
    case text
    case eraser

    var id: String { rawValue }

    var title: String {
        switch self {
        case .select: return "Select"
        case .hand: return "Move"
        case .freehand: return "Pen"
        case .line: return "Line"
        case .arrow: return "Arrow"
        case .rectangle: return "Rectangle"
        case .ellipse: return "Ellipse"
        case .text: return "Text"
        case .eraser: return "Eraser"
        }
    }

    var systemImage: String {
        switch self {
        case .select: return "cursorarrow"
        case .hand: return "hand.draw"
        case .freehand: return "pencil.tip"
        case .line: return "line.diagonal"
        case .arrow: return "arrow.up.right"
        case .rectangle: return "rectangle"
        case .ellipse: return "circle"
        case .text: return "character.textbox"
        case .eraser: return "eraser"
        }
    }

    var storedKind: StrokeKind? {
        switch self {
        case .freehand: return .freehand
        case .line: return .line
        case .arrow: return .arrow
        case .rectangle: return .rectangle
        case .ellipse: return .ellipse
        case .select, .hand, .text, .eraser: return nil
        }
    }

    var supportsFill: Bool {
        switch self {
        case .rectangle, .ellipse:
            return true
        default:
            return false
        }
    }

    var shortcutKey: String? {
        switch self {
        case .select: return "0"
        case .hand: return "h"
        case .freehand: return "1"
        case .line: return "2"
        case .arrow: return "3"
        case .rectangle: return "4"
        case .ellipse: return "5"
        case .text: return "6"
        case .eraser: return "7"
        }
    }

    var shortcutLabel: String {
        guard let shortcutKey else { return "" }
        return "⌘\(shortcutKey)"
    }
}

struct Stroke: Identifiable, Codable, Hashable {
    let id: UUID
    var kind: StrokeKind
    var points: [DrawingPoint]
    var lineWidth: Double
    var colorHex: String
    var opacity: Double
    var isFilled: Bool
    var rotationDegrees: Double

    init(
        id: UUID = UUID(),
        kind: StrokeKind = .freehand,
        points: [DrawingPoint],
        lineWidth: Double = 3.5,
        colorHex: String = "#7C3AED",
        opacity: Double = 1.0,
        isFilled: Bool = false,
        rotationDegrees: Double = 0
    ) {
        self.id = id
        self.kind = kind
        self.points = points
        self.lineWidth = lineWidth
        self.colorHex = colorHex
        self.opacity = opacity
        self.isFilled = isFilled
        self.rotationDegrees = rotationDegrees
    }

    enum CodingKeys: String, CodingKey {
        case id
        case kind
        case points
        case lineWidth
        case colorHex
        case opacity
        case isFilled
        case rotationDegrees
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        self.kind = try container.decodeIfPresent(StrokeKind.self, forKey: .kind) ?? .freehand
        self.points = try container.decodeIfPresent([DrawingPoint].self, forKey: .points) ?? []
        self.lineWidth = try container.decodeIfPresent(Double.self, forKey: .lineWidth) ?? 3.5
        self.colorHex = try container.decodeIfPresent(String.self, forKey: .colorHex) ?? "#7C3AED"
        self.opacity = try container.decodeIfPresent(Double.self, forKey: .opacity) ?? 1.0
        self.isFilled = try container.decodeIfPresent(Bool.self, forKey: .isFilled) ?? false
        self.rotationDegrees = try container.decodeIfPresent(Double.self, forKey: .rotationDegrees) ?? 0
    }
}

struct BoardTextItem: Identifiable, Codable, Hashable {
    let id: UUID
    var text: String
    var x: Double
    var y: Double
    var width: Double
    var height: Double
    var colorHex: String
    var opacity: Double
    var fontSize: Double
    var rotationDegrees: Double
    var createdAt: Date
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        text: String = "",
        x: Double,
        y: Double,
        width: Double = 120,
        height: Double = 34,
        colorHex: String = "#F8FAFC",
        opacity: Double = 1.0,
        fontSize: Double = 20,
        rotationDegrees: Double = 0,
        createdAt: Date = .now,
        updatedAt: Date = .now
    ) {
        self.id = id
        self.text = text
        self.x = x
        self.y = y
        self.width = width
        self.height = height
        self.colorHex = colorHex
        self.opacity = opacity
        self.fontSize = fontSize
        self.rotationDegrees = rotationDegrees
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    enum CodingKeys: String, CodingKey {
        case id
        case text
        case x
        case y
        case width
        case height
        case colorHex
        case opacity
        case fontSize
        case rotationDegrees
        case createdAt
        case updatedAt
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        self.text = try container.decodeIfPresent(String.self, forKey: .text) ?? ""
        self.x = try container.decodeIfPresent(Double.self, forKey: .x) ?? 200
        self.y = try container.decodeIfPresent(Double.self, forKey: .y) ?? 200
        self.width = try container.decodeIfPresent(Double.self, forKey: .width) ?? 120
        self.height = try container.decodeIfPresent(Double.self, forKey: .height) ?? 34
        self.colorHex = try container.decodeIfPresent(String.self, forKey: .colorHex) ?? "#F8FAFC"
        self.opacity = try container.decodeIfPresent(Double.self, forKey: .opacity) ?? 1.0
        self.fontSize = try container.decodeIfPresent(Double.self, forKey: .fontSize) ?? 20
        self.rotationDegrees = try container.decodeIfPresent(Double.self, forKey: .rotationDegrees) ?? 0
        self.createdAt = try container.decodeIfPresent(Date.self, forKey: .createdAt) ?? .now
        self.updatedAt = try container.decodeIfPresent(Date.self, forKey: .updatedAt) ?? .now
    }
}

struct Whiteboard: Identifiable, Codable, Hashable {
    let id: UUID
    var title: String
    var createdAt: Date
    var updatedAt: Date
    var backgroundColorHex: String
    var strokes: [Stroke]
    var textItems: [BoardTextItem]

    init(
        id: UUID = UUID(),
        title: String,
        createdAt: Date = .now,
        updatedAt: Date = .now,
        backgroundColorHex: String = "#171923",
        strokes: [Stroke] = [],
        textItems: [BoardTextItem] = []
    ) {
        self.id = id
        self.title = title
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.backgroundColorHex = backgroundColorHex
        self.strokes = strokes
        self.textItems = textItems
    }

    enum CodingKeys: String, CodingKey {
        case id
        case title
        case createdAt
        case updatedAt
        case backgroundColorHex
        case strokes
        case textItems
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        self.title = try container.decodeIfPresent(String.self, forKey: .title) ?? "Whiteboard"
        self.createdAt = try container.decodeIfPresent(Date.self, forKey: .createdAt) ?? .now
        self.updatedAt = try container.decodeIfPresent(Date.self, forKey: .updatedAt) ?? .now
        self.backgroundColorHex = try container.decodeIfPresent(String.self, forKey: .backgroundColorHex) ?? "#171923"
        self.strokes = try container.decodeIfPresent([Stroke].self, forKey: .strokes) ?? []
        self.textItems = try container.decodeIfPresent([BoardTextItem].self, forKey: .textItems) ?? []
    }
}

struct TodoItem: Identifiable, Codable, Hashable {
    let id: UUID
    var text: String
    var isCompleted: Bool
    var createdAt: Date

    init(id: UUID = UUID(), text: String, isCompleted: Bool = false, createdAt: Date = .now) {
        self.id = id
        self.text = text
        self.isCompleted = isCompleted
        self.createdAt = createdAt
    }
}

struct TimerSession: Codable, Hashable {
    var label: String
    var duration: TimeInterval
    var startDate: Date
    var endDate: Date
}

struct PersistedState: Codable {
    var whiteboards: [Whiteboard]
    var tasks: [TodoItem]
    var timerSession: TimerSession?
    var quickNote: String

    init(
        whiteboards: [Whiteboard] = [],
        tasks: [TodoItem] = [],
        timerSession: TimerSession? = nil,
        quickNote: String = ""
    ) {
        self.whiteboards = whiteboards
        self.tasks = tasks
        self.timerSession = timerSession
        self.quickNote = quickNote
    }

    enum CodingKeys: String, CodingKey {
        case whiteboards
        case tasks
        case timerSession
        case quickNote
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.whiteboards = try container.decodeIfPresent([Whiteboard].self, forKey: .whiteboards) ?? []
        self.tasks = try container.decodeIfPresent([TodoItem].self, forKey: .tasks) ?? []
        self.timerSession = try container.decodeIfPresent(TimerSession.self, forKey: .timerSession)
        self.quickNote = try container.decodeIfPresent(String.self, forKey: .quickNote) ?? ""
    }
}
