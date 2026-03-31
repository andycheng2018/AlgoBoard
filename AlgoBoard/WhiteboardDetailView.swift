import SwiftUI

private struct PaletteOption: Identifiable {
    let id = UUID()
    let name: String
    let hex: String
}

private struct BoardClipboardPayload {
    var strokes: [Stroke] = []
    var textItems: [BoardTextItem] = []

    var isEmpty: Bool {
        strokes.isEmpty && textItems.isEmpty
    }
}

private struct BoardSnapshot {
    var title: String
    var backgroundColorHex: String
    var strokes: [Stroke]
    var textItems: [BoardTextItem]
}

private enum CSPreset: String, CaseIterable, Identifiable {
    case array
    case linkedList
    case doublyLinkedList
    case binaryTree
    case hashTable
    case stack
    case queue
    case graph

    var id: String { rawValue }

    var title: String {
        switch self {
        case .array: return "Array"
        case .linkedList: return "Linked List"
        case .doublyLinkedList: return "Doubly List"
        case .binaryTree: return "Binary Tree"
        case .hashTable: return "Hash Table"
        case .stack: return "Stack"
        case .queue: return "Queue"
        case .graph: return "Graph"
        }
    }

    var systemImage: String {
        switch self {
        case .array: return "square.split.3x1"
        case .linkedList: return "point.3.connected.trianglepath.dotted"
        case .doublyLinkedList: return "arrow.left.arrow.right"
        case .binaryTree: return "tree"
        case .hashTable: return "tablecells"
        case .stack: return "square.stack.3d.up"
        case .queue: return "rectangle.3.group"
        case .graph: return "point.3.filled.connected.trianglepath.dotted"
        }
    }

    var subtitle: String {
        switch self {
        case .array: return "indexed cells"
        case .linkedList: return "singly linked"
        case .doublyLinkedList: return "prev / next"
        case .binaryTree: return "7-node tree"
        case .hashTable: return "bucket chains"
        case .stack: return "push / pop"
        case .queue: return "front / rear"
        case .graph: return "adjacent nodes"
        }
    }
}

struct WhiteboardDetailView: View {
    @EnvironmentObject private var store: AppStore

    let boardID: UUID

    @State private var title = ""
    @State private var strokes: [Stroke] = []
    @State private var textItems: [BoardTextItem] = []
    @State private var backgroundColorHex = "#171923"
    @State private var lastSaved = Date.now

    @State private var selectedTool: DrawingTool = .freehand
    @State private var selectedColorHex = "#F8FAFC"
    @State private var lineWidth: Double = 4
    @State private var strokeOpacity: Double = 1.0
    @State private var fillShapes = false
    @State private var selectedTextID: UUID?
    @State private var selectedStrokeID: UUID?
    @State private var selectedTextIDs: Set<UUID> = []
    @State private var selectedStrokeIDs: Set<UUID> = []
    @State private var textFontSize: Double = 20
    @State private var clipboard = BoardClipboardPayload()
    @State private var undoStack: [BoardSnapshot] = []
    @State private var isApplyingUndo = false
    @State private var canvasViewportOffset: CGSize = .zero
    @State private var canvasZoomScale: CGFloat = 1.0

    private let palette: [PaletteOption] = [
        PaletteOption(name: "White", hex: "#F8FAFC"),
        PaletteOption(name: "Sky", hex: "#7DD3FC"),
        PaletteOption(name: "Blue", hex: "#60A5FA"),
        PaletteOption(name: "Purple", hex: "#A78BFA"),
        PaletteOption(name: "Pink", hex: "#F472B6"),
        PaletteOption(name: "Red", hex: "#F87171"),
        PaletteOption(name: "Orange", hex: "#FB923C"),
        PaletteOption(name: "Yellow", hex: "#FACC15"),
        PaletteOption(name: "Green", hex: "#4ADE80"),
        PaletteOption(name: "Teal", hex: "#2DD4BF"),
        PaletteOption(name: "Slate", hex: "#94A3B8"),
        PaletteOption(name: "Black", hex: "#020617")
    ]

    private let backgroundPalette: [PaletteOption] = [
        PaletteOption(name: "Ink", hex: "#171923"),
        PaletteOption(name: "Slate", hex: "#1E293B"),
        PaletteOption(name: "Navy", hex: "#172554"),
        PaletteOption(name: "Indigo", hex: "#312E81"),
        PaletteOption(name: "Plum", hex: "#3B1D4D"),
        PaletteOption(name: "Forest", hex: "#0F3D2E"),
        PaletteOption(name: "Stone", hex: "#3F3F46"),
        PaletteOption(name: "Sand", hex: "#F8F5EC")
    ]

    private var currentBoard: Whiteboard? {
        store.whiteboards.first(where: { $0.id == boardID })
    }

    private var currentSelectedTextIDs: Set<UUID> {
        if !selectedTextIDs.isEmpty { return selectedTextIDs }
        if let selectedTextID { return [selectedTextID] }
        return []
    }

    private var currentSelectedStrokeIDs: Set<UUID> {
        if !selectedStrokeIDs.isEmpty { return selectedStrokeIDs }
        if let selectedStrokeID { return [selectedStrokeID] }
        return []
    }

    private var hasSelection: Bool {
        !currentSelectedStrokeIDs.isEmpty || !currentSelectedTextIDs.isEmpty
    }

    private var selectionCount: Int {
        currentSelectedStrokeIDs.count + currentSelectedTextIDs.count
    }

    var body: some View {
        ZStack {
            StudyBackground()

            HStack(alignment: .top, spacing: 20) {
                VStack(spacing: 16) {
                    headerCard

                    DrawingCanvasView(
                        strokes: $strokes,
                        textItems: $textItems,
                        selectedTool: $selectedTool,
                        selectedColorHex: $selectedColorHex,
                        lineWidth: $lineWidth,
                        strokeOpacity: $strokeOpacity,
                        fillShapes: $fillShapes,
                        selectedTextID: $selectedTextID,
                        selectedStrokeID: $selectedStrokeID,
                        selectedTextIDs: $selectedTextIDs,
                        selectedStrokeIDs: $selectedStrokeIDs,
                        textFontSize: $textFontSize,
                        boardBackgroundHex: $backgroundColorHex,
                        viewportOffset: $canvasViewportOffset,
                        zoomScale: $canvasZoomScale,
                        onChanged: { newStrokes in
                            strokes = newStrokes
                            saveBoard()
                        },
                        onTextItemsChanged: { newTextItems in
                            textItems = newTextItems
                            saveBoard()
                        }
                    )
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }

                ScrollView {
                    VStack(spacing: 14) {
                        toolCard
                        presetsCard
                        colorCard
                        backgroundCard
                        drawingOptionsCard
                        actionsCard
                    }
                    .padding(.bottom, 8)
                }
                .frame(width: 300)
            }
            .padding(20)
        }
        .toolbar {
            ToolbarItemGroup {
                Button {
                    undoLastChange()
                } label: {
                    Label("Undo", systemImage: "arrow.uturn.backward")
                }
                .keyboardShortcut("z", modifiers: .command)

                Button {
                    scaleSelection(by: 0.9)
                } label: {
                    Label("Scale Down", systemImage: "minus.magnifyingglass")
                }
                .keyboardShortcut("-", modifiers: .command)
                .disabled(!hasSelection)

                Button {
                    scaleSelection(by: 1.1)
                } label: {
                    Label("Scale Up", systemImage: "plus.magnifyingglass")
                }
                .keyboardShortcut("=", modifiers: .command)
                .disabled(!hasSelection)

                Button {
                    rotateSelection(by: -15)
                } label: {
                    Label("Rotate Left", systemImage: "rotate.left")
                }
                .keyboardShortcut("[", modifiers: .command)
                .disabled(!hasSelection)

                Button {
                    rotateSelection(by: 15)
                } label: {
                    Label("Rotate Right", systemImage: "rotate.right")
                }
                .keyboardShortcut("]", modifiers: .command)
                .disabled(!hasSelection)

                Button {
                    copySelection()
                } label: {
                    Label("Copy", systemImage: "doc.on.doc")
                }
                .keyboardShortcut("c", modifiers: .command)
                .disabled(!hasSelection)

                Button {
                    pasteClipboard()
                } label: {
                    Label("Paste", systemImage: "doc.on.clipboard")
                }
                .keyboardShortcut("v", modifiers: .command)
                .disabled(clipboard.isEmpty)

                Button {
                    duplicateSelection()
                } label: {
                    Label("Duplicate", systemImage: "plus.square.on.square")
                }
                .keyboardShortcut("d", modifiers: .command)
                .disabled(!hasSelection)

                Button {
                    deleteSelection()
                } label: {
                    Label("Delete Selected", systemImage: "delete.left")
                }
                .keyboardShortcut(.delete, modifiers: [])
                .disabled(!hasSelection)

                Button(role: .destructive) {
                    clearBoard()
                } label: {
                    Label("Clear", systemImage: "trash")
                }
                .keyboardShortcut(.delete, modifiers: [.command, .shift])
            }
        }
        .onAppear {
            hydrateBoard()
        }
        .onReceive(NotificationCenter.default.publisher(for: .algoBoardUndo)) { _ in
            undoLastChange()
        }
        .onChange(of: boardID) { _, _ in
            hydrateBoard()
        }
        .onChange(of: title) { _, _ in
            guard currentBoard != nil else { return }
            saveBoard()
        }
        .onChange(of: backgroundColorHex) { _, _ in
            guard currentBoard != nil else { return }
            saveBoard()
        }
        .onChange(of: selectedTextID) { _, newValue in
            if let newValue, let item = textItems.first(where: { $0.id == newValue }) {
                selectedTextIDs.insert(newValue)
                selectedColorHex = item.colorHex
                strokeOpacity = item.opacity
                textFontSize = item.fontSize
            }
        }
        .onChange(of: selectedStrokeID) { _, newValue in
            if let newValue, let stroke = strokes.first(where: { $0.id == newValue }) {
                selectedStrokeIDs.insert(newValue)
                selectedColorHex = stroke.colorHex
                strokeOpacity = stroke.opacity
                lineWidth = stroke.lineWidth
                fillShapes = stroke.isFilled
            }
        }
        .onChange(of: selectedTextIDs) { _, newValue in
            if newValue.isEmpty, let selectedTextID {
                self.selectedTextID = selectedTextID
            }
            if let selectedTextID, !newValue.contains(selectedTextID) {
                self.selectedTextID = newValue.first
            }
        }
        .onChange(of: selectedStrokeIDs) { _, newValue in
            if newValue.isEmpty, let selectedStrokeID {
                self.selectedStrokeID = selectedStrokeID
            }
            if let selectedStrokeID, !newValue.contains(selectedStrokeID) {
                self.selectedStrokeID = newValue.first
            }
        }
    }

    private var headerCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            TextField("Canvas title", text: $title)
                .font(.system(size: 28, weight: .bold, design: .rounded))
                .textFieldStyle(.roundedBorder)

            HStack(spacing: 12) {
                Label("Local-only workspace", systemImage: "externaldrive.badge.checkmark")
                Text("Last save \(lastSaved.formatted(date: .omitted, time: .shortened))")
                Spacer()
                Text(selectedTool.title)
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(
                        Capsule()
                            .fill(Color.white.opacity(0.08))
                    )
            }
            .font(.footnote.weight(.medium))
            .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(22)
        .glassCard()
    }

    private var toolCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Tools")
                .font(.headline)

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 82), spacing: 10)], spacing: 10) {
                ForEach(DrawingTool.allCases.filter { $0 != .hand }) { tool in
                    Button {
                        selectTool(tool)
                    } label: {
                        VStack(spacing: 8) {
                            Image(systemName: tool.systemImage)
                                .font(.title3)
                            Text(tool.title)
                                .font(.caption.weight(.medium))
                            Text(tool.shortcutLabel)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .fill(selectedTool == tool ? Color.studyAccent.opacity(0.22) : Color.white.opacity(0.04))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .stroke(selectedTool == tool ? Color.studyAccent.opacity(0.8) : Color.white.opacity(0.06), lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                    .keyboardShortcut(KeyEquivalent(Character(tool.shortcutKey ?? "1")), modifiers: .command)
                }
            }

            if selectedTool == .text {
                Text("Click anywhere to drop a compact text label. Double-click text to edit it. Use presets for common CS structures.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else if selectedTool == .select {
                Text("Click to select. Shift-click or Command-click to multi-select, then drag the shared selection box to move everything together.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .inspectorCard()
    }

    private var presetsCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("CS presets")
                    .font(.headline)
                Spacer()
                Text("Insert")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                ForEach(CSPreset.allCases) { preset in
                    Button {
                        insertPreset(preset)
                    } label: {
                        VStack(alignment: .leading, spacing: 8) {
                            Image(systemName: preset.systemImage)
                                .font(.title3)
                            Text(preset.title)
                                .font(.caption.weight(.semibold))
                                .lineLimit(1)
                            Text(preset.subtitle)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, minHeight: 76, alignment: .leading)
                        .padding(12)
                        .background(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .fill(Color.white.opacity(0.04))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .stroke(Color.white.opacity(0.06), lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }

            Text("Drops a starter diagram onto the current canvas using your current ink color. Great for DS&A, interview prep, and lecture notes.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .inspectorCard()
    }

    private var colorCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Ink color")
                .font(.headline)

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 34), spacing: 10)], spacing: 10) {
                ForEach(palette) { option in
                    colorSwatch(option: option, selectedHex: selectedColorHex) {
                        selectedColorHex = option.hex
                    }
                }
            }
        }
        .inspectorCard()
    }

    private var backgroundCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Canvas background")
                    .font(.headline)
                Spacer()
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color.fromHex(backgroundColorHex))
                    .frame(width: 38, height: 24)
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(Color.white.opacity(0.12), lineWidth: 1)
                    )
            }

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 34), spacing: 10)], spacing: 10) {
                ForEach(backgroundPalette) { option in
                    colorSwatch(option: option, selectedHex: backgroundColorHex) {
                        backgroundColorHex = option.hex
                    }
                }
            }

            Text("Saved with this canvas only.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .inspectorCard()
    }

    private var drawingOptionsCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(selectedTool == .text ? "Text options" : "Drawing options")
                .font(.headline)

            if selectedTool != .text {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Stroke width")
                        Spacer()
                        Text(String(format: "%.1f", lineWidth))
                            .foregroundStyle(.secondary)
                    }
                    Slider(value: $lineWidth, in: 1...24)
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Opacity")
                    Spacer()
                    Text("\(Int(strokeOpacity * 100))%")
                        .foregroundStyle(.secondary)
                }
                Slider(value: $strokeOpacity, in: 0.15...1.0)
            }

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Text size")
                    Spacer()
                    Text("\(Int(textFontSize))")
                        .foregroundStyle(.secondary)
                }
                Slider(value: $textFontSize, in: 12...40, step: 1)
            }

            Toggle(isOn: $fillShapes) {
                Label("Fill shapes", systemImage: "paintbrush.pointed.fill")
            }
            .toggleStyle(.switch)
            .disabled(!selectedTool.supportsFill)
            .opacity(selectedTool.supportsFill ? 1 : 0.45)

            HStack(spacing: 10) {
                Circle()
                    .fill(Color.fromHex(selectedColorHex, opacity: strokeOpacity))
                    .frame(width: 18, height: 18)
                Text(previewLabel)
                    .foregroundStyle(.secondary)
                    .font(.caption)
            }
        }
        .inspectorCard()
    }

    private var actionsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Canvas actions")
                .font(.headline)

            Button {
                undoLastChange()
            } label: {
                actionLabel(title: "Undo last item", systemImage: "arrow.uturn.backward", shortcut: "⌘Z")
            }
            .buttonStyle(.bordered)

            Button {
                scaleSelection(by: 0.9)
            } label: {
                actionLabel(title: "Scale selected", systemImage: "minus.magnifyingglass", shortcut: "⌘-")
            }
            .buttonStyle(.bordered)
            .disabled(!hasSelection)

            Button {
                scaleSelection(by: 1.1)
            } label: {
                actionLabel(title: "Grow selected", systemImage: "plus.magnifyingglass", shortcut: "⌘=")
            }
            .buttonStyle(.bordered)
            .disabled(!hasSelection)

            Button {
                rotateSelection(by: -15)
            } label: {
                actionLabel(title: "Rotate left", systemImage: "rotate.left", shortcut: "⌘[")
            }
            .buttonStyle(.bordered)
            .disabled(!hasSelection)

            Button {
                rotateSelection(by: 15)
            } label: {
                actionLabel(title: "Rotate right", systemImage: "rotate.right", shortcut: "⌘]")
            }
            .buttonStyle(.bordered)
            .disabled(!hasSelection)

            Button {
                copySelection()
            } label: {
                actionLabel(title: selectionCount > 1 ? "Copy selected items" : "Copy selected item", systemImage: "doc.on.doc", shortcut: "⌘C")
            }
            .buttonStyle(.bordered)
            .disabled(!hasSelection)

            Button {
                pasteClipboard()
            } label: {
                actionLabel(title: "Paste copied items", systemImage: "doc.on.clipboard", shortcut: "⌘V")
            }
            .buttonStyle(.bordered)
            .disabled(clipboard.isEmpty)

            Button {
                duplicateSelection()
            } label: {
                actionLabel(title: selectionCount > 1 ? "Duplicate selected items" : "Duplicate selected item", systemImage: "plus.square.on.square", shortcut: "⌘D")
            }
            .buttonStyle(.bordered)
            .disabled(!hasSelection)

            Button {
                deleteSelection()
            } label: {
                actionLabel(title: selectionCount > 1 ? "Delete selected items" : "Delete selected item", systemImage: "delete.left", shortcut: "⌫")
            }
            .buttonStyle(.bordered)
            .disabled(!hasSelection)

            Button(role: .destructive) {
                clearBoard()
            } label: {
                actionLabel(title: "Clear board", systemImage: "trash", shortcut: "⌘⇧⌫")
            }
            .buttonStyle(.bordered)

            Text("Shortcuts: ⌘N new board, ⌘0 select, ⌘1–⌘7 tools, ⇧/⌘ click to multi-select, drag the selection box to move as a group, ⌘C copy, ⌘V paste, ⌘D duplicate, ⌘Z undo.")
                .font(.caption)
                .foregroundStyle(.secondary)

            Text("Each canvas stores its own diagrams, text labels, notes, presets, and background color locally on your Mac.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .inspectorCard()
    }

    private var previewLabel: String {
        if selectedTool == .select {
            return hasSelection ? "Selected \(selectionCount > 1 ? "items" : "item") can be copied or transformed" : "Click an item to select it"
        }
        if selectedTool == .text {
            return currentSelectedTextIDs.isEmpty ? "New text uses the current style" : "Selected text uses this style"
        }
        return fillShapes && selectedTool.supportsFill ? "Shape fill enabled" : "Stroke preview"
    }

    private func actionLabel(title: String, systemImage: String, shortcut: String) -> some View {
        HStack {
            Label(title, systemImage: systemImage)
            Spacer()
            Text(shortcut)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    private func colorSwatch(option: PaletteOption, selectedHex: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Circle()
                .fill(Color.fromHex(option.hex))
                .frame(width: 28, height: 28)
                .overlay(
                    Circle()
                        .stroke(selectedHex == option.hex ? Color.white : Color.clear, lineWidth: 2.5)
                )
                .overlay(
                    Circle()
                        .stroke(Color.white.opacity(0.15), lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .help(option.name)
    }

    private func insertPreset(_ preset: CSPreset) {
        pushUndoSnapshot()
        let origin = nextPresetOrigin()
        let payload = makePreset(preset, origin: origin, colorHex: selectedColorHex)

        guard !payload.strokes.isEmpty || !payload.textItems.isEmpty else { return }

        strokes.append(contentsOf: payload.strokes)
        textItems.append(contentsOf: payload.textItems)
        selectedTool = .select
        selectedStrokeIDs = Set(payload.strokes.map(\.id))
        selectedTextIDs = Set(payload.textItems.map(\.id))
        selectedStrokeID = payload.strokes.first?.id
        selectedTextID = payload.textItems.first?.id
        saveBoard()
    }

    private func nextPresetOrigin() -> CGPoint {
        let cluster = max((strokes.count + textItems.count) / 6, 0)
        let visibleAnchorX = max(120, (-canvasViewportOffset.width / max(canvasZoomScale, 0.01)) + 180)
        let visibleAnchorY = max(120, (-canvasViewportOffset.height / max(canvasZoomScale, 0.01)) + 160)
        let x = visibleAnchorX + CGFloat(cluster % 2) * 220
        let y = visibleAnchorY + CGFloat((cluster / 2) % 3) * 150
        return CGPoint(x: x, y: y)
    }

    private func makePreset(_ preset: CSPreset, origin: CGPoint, colorHex: String) -> (strokes: [Stroke], textItems: [BoardTextItem]) {
        switch preset {
        case .array:
            return makeArrayPreset(origin: origin, colorHex: colorHex)
        case .linkedList:
            return makeLinkedListPreset(origin: origin, colorHex: colorHex)
        case .doublyLinkedList:
            return makeDoublyLinkedListPreset(origin: origin, colorHex: colorHex)
        case .binaryTree:
            return makeBinaryTreePreset(origin: origin, colorHex: colorHex)
        case .hashTable:
            return makeHashTablePreset(origin: origin, colorHex: colorHex)
        case .stack:
            return makeStackPreset(origin: origin, colorHex: colorHex)
        case .queue:
            return makeQueuePreset(origin: origin, colorHex: colorHex)
        case .graph:
            return makeGraphPreset(origin: origin, colorHex: colorHex)
        }
    }

    private func makeArrayPreset(origin: CGPoint, colorHex: String) -> (strokes: [Stroke], textItems: [BoardTextItem]) {
        var strokes: [Stroke] = []
        var texts: [BoardTextItem] = []
        let values = ["4", "8", "15", "16", "23"]
        let cellWidth: CGFloat = 70
        let cellHeight: CGFloat = 48
        for (index, value) in values.enumerated() {
            let centerX = origin.x + CGFloat(index) * (cellWidth + 10)
            strokes.append(rectNode(center: CGPoint(x: centerX, y: origin.y), size: CGSize(width: cellWidth, height: cellHeight), colorHex: colorHex))
            texts.append(nodeLabelItem(value, center: CGPoint(x: centerX, y: origin.y), fontSize: 20))
            texts.append(labelItem("[\(index)]", center: CGPoint(x: centerX, y: origin.y + 36), fontSize: 12, colorHex: colorHex))
        }
        texts.append(labelItem("Array", center: CGPoint(x: origin.x + ((CGFloat(values.count - 1) * (cellWidth + 10)) / 2), y: origin.y - 44), fontSize: 16, colorHex: colorHex))
        return (strokes, texts)
    }

    private func makeLinkedListPreset(origin: CGPoint, colorHex: String) -> (strokes: [Stroke], textItems: [BoardTextItem]) {
        var strokes: [Stroke] = []
        var texts: [BoardTextItem] = []
        let values = ["7", "13", "21", "42"]
        let nodeWidth: CGFloat = 96
        let nodeHeight: CGFloat = 54
        let dataWidth: CGFloat = 62
        for (index, value) in values.enumerated() {
            let centerX = origin.x + CGFloat(index) * 128
            let center = CGPoint(x: centerX, y: origin.y)
            strokes.append(rectNode(center: center, size: CGSize(width: nodeWidth, height: nodeHeight), colorHex: colorHex))
            strokes.append(lineStroke(from: CGPoint(x: center.x + dataWidth/2 - nodeWidth/2, y: center.y - nodeHeight/2), to: CGPoint(x: center.x + dataWidth/2 - nodeWidth/2, y: center.y + nodeHeight/2), colorHex: colorHex, lineWidth: 2.6))
            texts.append(nodeLabelItem(value, center: CGPoint(x: center.x - 16, y: center.y), fontSize: 18))
            if index < values.count - 1 {
                strokes.append(arrowStroke(from: CGPoint(x: center.x + nodeWidth/2 + 4, y: center.y), to: CGPoint(x: center.x + 64, y: center.y), colorHex: colorHex, lineWidth: 2.8))
            }
        }
        texts.append(labelItem("head", center: CGPoint(x: origin.x - 44, y: origin.y - 32), fontSize: 14, colorHex: colorHex))
        texts.append(labelItem("nil", center: CGPoint(x: origin.x + CGFloat(values.count - 1) * 128 + 74, y: origin.y), fontSize: 16, colorHex: colorHex))
        return (strokes, texts)
    }

    private func makeDoublyLinkedListPreset(origin: CGPoint, colorHex: String) -> (strokes: [Stroke], textItems: [BoardTextItem]) {
        var strokes: [Stroke] = []
        var texts: [BoardTextItem] = []
        let values = ["A", "B", "C"]
        let nodeWidth: CGFloat = 126
        let nodeHeight: CGFloat = 54
        let sideWidth: CGFloat = 30
        for (index, value) in values.enumerated() {
            let centerX = origin.x + CGFloat(index) * 156
            let center = CGPoint(x: centerX, y: origin.y)
            strokes.append(rectNode(center: center, size: CGSize(width: nodeWidth, height: nodeHeight), colorHex: colorHex))
            strokes.append(lineStroke(from: CGPoint(x: center.x - nodeWidth/2 + sideWidth, y: center.y - nodeHeight/2), to: CGPoint(x: center.x - nodeWidth/2 + sideWidth, y: center.y + nodeHeight/2), colorHex: colorHex, lineWidth: 2.4))
            strokes.append(lineStroke(from: CGPoint(x: center.x + nodeWidth/2 - sideWidth, y: center.y - nodeHeight/2), to: CGPoint(x: center.x + nodeWidth/2 - sideWidth, y: center.y + nodeHeight/2), colorHex: colorHex, lineWidth: 2.4))
            texts.append(nodeLabelItem(value, center: CGPoint(x: center.x, y: center.y), fontSize: 18))
            if index < values.count - 1 {
                let nextX = center.x + 78
                strokes.append(arrowStroke(from: CGPoint(x: center.x + nodeWidth/2 + 3, y: center.y - 8), to: CGPoint(x: nextX, y: center.y - 8), colorHex: colorHex, lineWidth: 2.6))
                strokes.append(arrowStroke(from: CGPoint(x: nextX, y: center.y + 8), to: CGPoint(x: center.x + nodeWidth/2 + 3, y: center.y + 8), colorHex: colorHex, lineWidth: 2.6))
            }
        }
        texts.append(labelItem("prev", center: CGPoint(x: origin.x, y: origin.y - 40), fontSize: 12, colorHex: colorHex))
        texts.append(labelItem("next", center: CGPoint(x: origin.x + 58, y: origin.y - 40), fontSize: 12, colorHex: colorHex))
        return (strokes, texts)
    }

    private func makeBinaryTreePreset(origin: CGPoint, colorHex: String) -> (strokes: [Stroke], textItems: [BoardTextItem]) {
        var strokes: [Stroke] = []
        var texts: [BoardTextItem] = []
        let nodes: [(String, CGPoint)] = [
            ("8", CGPoint(x: origin.x + 130, y: origin.y)),
            ("4", CGPoint(x: origin.x + 70, y: origin.y + 72)),
            ("12", CGPoint(x: origin.x + 190, y: origin.y + 72)),
            ("2", CGPoint(x: origin.x + 28, y: origin.y + 144)),
            ("6", CGPoint(x: origin.x + 112, y: origin.y + 144)),
            ("10", CGPoint(x: origin.x + 164, y: origin.y + 144)),
            ("14", CGPoint(x: origin.x + 248, y: origin.y + 144))
        ]
        let edges = [(0,1),(0,2),(1,3),(1,4),(2,5),(2,6)]
        for edge in edges {
            let endpoints = trimmedLineEndpoints(from: nodes[edge.0].1, to: nodes[edge.1].1, inset: 28)
            strokes.append(lineStroke(from: endpoints.start, to: endpoints.end, colorHex: colorHex, lineWidth: 2.8))
        }
        for (label, center) in nodes {
            strokes.append(circleNode(center: center, diameter: 50, colorHex: colorHex))
            texts.append(nodeLabelItem(label, center: center, fontSize: 18))
        }
        texts.append(labelItem("Binary Tree", center: CGPoint(x: origin.x + 130, y: origin.y - 40), fontSize: 16, colorHex: colorHex))
        return (strokes, texts)
    }

    private func makeHashTablePreset(origin: CGPoint, colorHex: String) -> (strokes: [Stroke], textItems: [BoardTextItem]) {
        var strokes: [Stroke] = []
        var texts: [BoardTextItem] = []
        let bucketCount = 4
        let slotWidth: CGFloat = 48
        let slotHeight: CGFloat = 42
        let chainWidth: CGFloat = 66
        let chainHeight: CGFloat = 38
        let chains: [[String]] = [["14", "22"], [], ["31"], ["7", "19", "27"]]
        for bucket in 0..<bucketCount {
            let slotCenter = CGPoint(x: origin.x, y: origin.y + CGFloat(bucket) * 58)
            strokes.append(rectNode(center: slotCenter, size: CGSize(width: slotWidth, height: slotHeight), colorHex: colorHex))
            texts.append(nodeLabelItem("\(bucket)", center: slotCenter, fontSize: 16))
            var previousAnchor = CGPoint(x: slotCenter.x + slotWidth / 2 + 6, y: slotCenter.y)
            for (chainIndex, value) in chains[bucket].enumerated() {
                let nodeCenter = CGPoint(x: origin.x + 96 + CGFloat(chainIndex) * 92, y: slotCenter.y)
                strokes.append(rectNode(center: nodeCenter, size: CGSize(width: chainWidth, height: chainHeight), colorHex: colorHex))
                texts.append(nodeLabelItem(value, center: nodeCenter, fontSize: 16))
                strokes.append(arrowStroke(from: previousAnchor, to: CGPoint(x: nodeCenter.x - chainWidth/2 - 6, y: nodeCenter.y), colorHex: colorHex, lineWidth: 2.4))
                previousAnchor = CGPoint(x: nodeCenter.x + chainWidth/2 + 6, y: nodeCenter.y)
            }
            if chains[bucket].isEmpty {
                texts.append(labelItem("nil", center: CGPoint(x: origin.x + 92, y: slotCenter.y), fontSize: 14, colorHex: colorHex))
            }
        }
        texts.append(labelItem("Hash Table", center: CGPoint(x: origin.x + 100, y: origin.y - 42), fontSize: 16, colorHex: colorHex))
        return (strokes, texts)
    }

    private func makeStackPreset(origin: CGPoint, colorHex: String) -> (strokes: [Stroke], textItems: [BoardTextItem]) {
        var strokes: [Stroke] = []
        var texts: [BoardTextItem] = []
        let values = ["9", "5", "2", "1"]
        for (index, value) in values.enumerated() {
            let center = CGPoint(x: origin.x, y: origin.y + CGFloat(index) * 52)
            strokes.append(rectNode(center: center, size: CGSize(width: 88, height: 42), colorHex: colorHex))
            texts.append(nodeLabelItem(value, center: center, fontSize: 18))
        }
        texts.append(labelItem("top", center: CGPoint(x: origin.x + 58, y: origin.y), fontSize: 14, colorHex: colorHex))
        texts.append(labelItem("Stack", center: CGPoint(x: origin.x, y: origin.y - 40), fontSize: 16, colorHex: colorHex))
        return (strokes, texts)
    }

    private func makeQueuePreset(origin: CGPoint, colorHex: String) -> (strokes: [Stroke], textItems: [BoardTextItem]) {
        var strokes: [Stroke] = []
        var texts: [BoardTextItem] = []
        let values = ["11", "13", "17", "19"]
        let width: CGFloat = 68
        for (index, value) in values.enumerated() {
            let center = CGPoint(x: origin.x + CGFloat(index) * 78, y: origin.y)
            strokes.append(rectNode(center: center, size: CGSize(width: width, height: 46), colorHex: colorHex))
            texts.append(nodeLabelItem(value, center: center, fontSize: 17))
        }
        texts.append(labelItem("front", center: CGPoint(x: origin.x - 32, y: origin.y - 34), fontSize: 14, colorHex: colorHex))
        texts.append(labelItem("rear", center: CGPoint(x: origin.x + CGFloat(values.count - 1) * 78 + 28, y: origin.y - 34), fontSize: 14, colorHex: colorHex))
        return (strokes, texts)
    }

    private func makeGraphPreset(origin: CGPoint, colorHex: String) -> (strokes: [Stroke], textItems: [BoardTextItem]) {
        var strokes: [Stroke] = []
        var texts: [BoardTextItem] = []
        let nodes: [(String, CGPoint)] = [
            ("A", CGPoint(x: origin.x, y: origin.y + 60)),
            ("B", CGPoint(x: origin.x + 90, y: origin.y)),
            ("C", CGPoint(x: origin.x + 190, y: origin.y + 28)),
            ("D", CGPoint(x: origin.x + 70, y: origin.y + 142)),
            ("E", CGPoint(x: origin.x + 188, y: origin.y + 146))
        ]
        let edges = [(0,1),(0,3),(1,2),(1,3),(1,4),(2,4),(3,4)]
        for edge in edges {
            let endpoints = trimmedLineEndpoints(from: nodes[edge.0].1, to: nodes[edge.1].1, inset: 26)
            strokes.append(lineStroke(from: endpoints.start, to: endpoints.end, colorHex: colorHex, lineWidth: 2.6))
        }
        for (label, center) in nodes {
            strokes.append(circleNode(center: center, diameter: 46, colorHex: colorHex))
            texts.append(nodeLabelItem(label, center: center, fontSize: 17))
        }
        texts.append(labelItem("Graph", center: CGPoint(x: origin.x + 92, y: origin.y - 36), fontSize: 16, colorHex: colorHex))
        return (strokes, texts)
    }

    private func rectNode(center: CGPoint, size: CGSize, colorHex: String) -> Stroke {
        Stroke(
            kind: .rectangle,
            points: [
                DrawingPoint(x: center.x - size.width / 2, y: center.y - size.height / 2),
                DrawingPoint(x: center.x + size.width / 2, y: center.y + size.height / 2)
            ],
            lineWidth: 3,
            colorHex: colorHex,
            opacity: 1,
            isFilled: true
        )
    }

    private func circleNode(center: CGPoint, diameter: CGFloat, colorHex: String) -> Stroke {
        Stroke(
            kind: .ellipse,
            points: [
                DrawingPoint(x: center.x - diameter / 2, y: center.y - diameter / 2),
                DrawingPoint(x: center.x + diameter / 2, y: center.y + diameter / 2)
            ],
            lineWidth: 3,
            colorHex: colorHex,
            opacity: 1,
            isFilled: true
        )
    }

    private func lineStroke(from start: CGPoint, to end: CGPoint, colorHex: String, lineWidth: Double) -> Stroke {
        Stroke(
            kind: .line,
            points: [DrawingPoint(x: start.x, y: start.y), DrawingPoint(x: end.x, y: end.y)],
            lineWidth: lineWidth,
            colorHex: colorHex,
            opacity: 1,
            isFilled: false
        )
    }

    private func arrowStroke(from start: CGPoint, to end: CGPoint, colorHex: String, lineWidth: Double) -> Stroke {
        Stroke(
            kind: .arrow,
            points: [DrawingPoint(x: start.x, y: start.y), DrawingPoint(x: end.x, y: end.y)],
            lineWidth: lineWidth,
            colorHex: colorHex,
            opacity: 1,
            isFilled: false
        )
    }

    private func trimmedLineEndpoints(from start: CGPoint, to end: CGPoint, inset: CGFloat) -> (start: CGPoint, end: CGPoint) {
        let dx = end.x - start.x
        let dy = end.y - start.y
        let distance = max((dx * dx + dy * dy).squareRoot(), 0.001)
        let unitX = dx / distance
        let unitY = dy / distance

        let trimmedStart = CGPoint(x: start.x + unitX * inset, y: start.y + unitY * inset)
        let trimmedEnd = CGPoint(x: end.x - unitX * inset, y: end.y - unitY * inset)
        return (trimmedStart, trimmedEnd)
    }

    private func labelItem(_ text: String, center: CGPoint, fontSize: Double, colorHex: String) -> BoardTextItem {
        makeLabelItem(text, center: center, fontSize: fontSize, colorHex: colorHex)
    }

    private func nodeLabelItem(_ text: String, center: CGPoint, fontSize: Double = 18) -> BoardTextItem {
        makeLabelItem(text, center: center, fontSize: fontSize, colorHex: "#F8FAFC")
    }

    private func makeLabelItem(_ text: String, center: CGPoint, fontSize: Double, colorHex: String) -> BoardTextItem {
        let width = min(max(Double(max(text.count, 1)) * (fontSize * 0.56) + 22, 46), 260)
        let height = max(fontSize + 10, 24)
        return BoardTextItem(
            text: text,
            x: center.x,
            y: center.y,
            width: width,
            height: height,
            colorHex: colorHex,
            opacity: 1.0,
            fontSize: fontSize
        )
    }

    private func selectTool(_ tool: DrawingTool) {
        selectedTool = tool == .hand ? .select : tool
    }

    private func makeSnapshot() -> BoardSnapshot {
        BoardSnapshot(
            title: title,
            backgroundColorHex: backgroundColorHex,
            strokes: strokes,
            textItems: textItems
        )
    }

    private func pushUndoSnapshot() {
        guard !isApplyingUndo else { return }
        let snapshot = makeSnapshot()
        if let last = undoStack.last,
           last.title == snapshot.title,
           last.backgroundColorHex == snapshot.backgroundColorHex,
           last.strokes == snapshot.strokes,
           last.textItems == snapshot.textItems {
            return
        }
        undoStack.append(snapshot)
        if undoStack.count > 100 {
            undoStack.removeFirst(undoStack.count - 100)
        }
    }

    private func restoreSnapshot(_ snapshot: BoardSnapshot) {
        isApplyingUndo = true
        title = snapshot.title
        backgroundColorHex = snapshot.backgroundColorHex
        strokes = snapshot.strokes
        textItems = snapshot.textItems
        clearSelection()
        saveBoard()
        isApplyingUndo = false
    }

    private func clearBoard() {
        pushUndoSnapshot()
        strokes = []
        textItems = []
        clearSelection()
        saveBoard()
    }

    private func clearSelection() {
        selectedTextID = nil
        selectedStrokeID = nil
        selectedTextIDs = []
        selectedStrokeIDs = []
    }

    private func deleteSelection() {
        let strokeIDs = currentSelectedStrokeIDs
        let textIDs = currentSelectedTextIDs

        guard !strokeIDs.isEmpty || !textIDs.isEmpty else { return }

        pushUndoSnapshot()

        if !strokeIDs.isEmpty {
            strokes.removeAll { strokeIDs.contains($0.id) }
        }
        if !textIDs.isEmpty {
            textItems.removeAll { textIDs.contains($0.id) }
        }
        clearSelection()
        saveBoard()
    }

    private func hydrateBoard() {
        guard let board = currentBoard else { return }

        title = board.title
        strokes = board.strokes
        textItems = board.textItems
        backgroundColorHex = board.backgroundColorHex
        clearSelection()
        clipboard = BoardClipboardPayload()
        undoStack = []
        lastSaved = board.updatedAt
    }

    private func saveBoard() {
        guard currentBoard != nil else { return }
        let cleanedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalTitle = cleanedTitle.isEmpty ? "Untitled Canvas" : cleanedTitle
        let board = Whiteboard(
            id: boardID,
            title: finalTitle,
            createdAt: currentBoard?.createdAt ?? .now,
            updatedAt: .now,
            backgroundColorHex: backgroundColorHex,
            strokes: strokes,
            textItems: textItems
        )
        store.updateWhiteboard(board)
        lastSaved = board.updatedAt
    }

    private func undoLastChange() {
        if let snapshot = undoStack.popLast() {
            restoreSnapshot(snapshot)
            return
        }

        if hasSelection {
            deleteSelection()
            return
        }

        if !strokes.isEmpty {
            _ = strokes.popLast()
            saveBoard()
            return
        }

        if !textItems.isEmpty {
            _ = textItems.popLast()
            saveBoard()
        }
    }

    private func copySelection() {
        let selectedStrokes = strokes.filter { currentSelectedStrokeIDs.contains($0.id) }
        let selectedTexts = textItems.filter { currentSelectedTextIDs.contains($0.id) }
        clipboard = BoardClipboardPayload(strokes: selectedStrokes, textItems: selectedTexts)
    }

    private func pasteClipboard() {
        guard !clipboard.isEmpty else { return }
        pushUndoSnapshot()

        var newStrokeIDs: Set<UUID> = []
        var newTextIDs: Set<UUID> = []

        for stroke in clipboard.strokes {
            let duplicated = duplicateStroke(stroke)
            strokes.append(duplicated)
            newStrokeIDs.insert(duplicated.id)
        }

        for item in clipboard.textItems {
            let duplicated = duplicateTextItem(item)
            textItems.append(duplicated)
            newTextIDs.insert(duplicated.id)
        }

        selectedTool = .select
        selectedStrokeIDs = newStrokeIDs
        selectedTextIDs = newTextIDs
        selectedStrokeID = newStrokeIDs.first
        selectedTextID = newTextIDs.first
        saveBoard()
    }

    private func duplicateSelection() {
        copySelection()
        pasteClipboard()
    }

    private func scaleSelection(by factor: Double) {
        guard hasSelection else { return }
        pushUndoSnapshot()
        let strokeIDs = currentSelectedStrokeIDs
        let textIDs = currentSelectedTextIDs
        guard !strokeIDs.isEmpty || !textIDs.isEmpty else { return }

        for index in strokes.indices where strokeIDs.contains(strokes[index].id) {
            let stroke = strokes[index]
            let center = strokeCenter(stroke)
            strokes[index].points = stroke.points.map { point in
                DrawingPoint(
                    x: center.x + (point.x - center.x) * factor,
                    y: center.y + (point.y - center.y) * factor
                )
            }
        }

        for index in textItems.indices where textIDs.contains(textItems[index].id) {
            textItems[index].fontSize = min(max(textItems[index].fontSize * factor, 10), 96)
            textItems[index].width = min(max(textItems[index].width * factor, 48), 640)
            textItems[index].height = min(max(textItems[index].height * factor, 26), 220)
            textItems[index].updatedAt = .now
        }

        saveBoard()
    }

    private func rotateSelection(by degrees: Double) {
        guard hasSelection else { return }
        pushUndoSnapshot()
        let strokeIDs = currentSelectedStrokeIDs
        let textIDs = currentSelectedTextIDs
        guard !strokeIDs.isEmpty || !textIDs.isEmpty else { return }

        for index in strokes.indices where strokeIDs.contains(strokes[index].id) {
            switch strokes[index].kind {
            case .rectangle, .ellipse:
                strokes[index].rotationDegrees += degrees
            case .freehand, .line, .arrow:
                let center = strokeCenter(strokes[index])
                strokes[index].points = strokes[index].points.map { point in
                    let rotated = rotate(point: CGPoint(x: point.x, y: point.y), around: center, by: degrees)
                    return DrawingPoint(x: rotated.x, y: rotated.y)
                }
            }
        }

        for index in textItems.indices where textIDs.contains(textItems[index].id) {
            textItems[index].rotationDegrees += degrees
            textItems[index].updatedAt = .now
        }

        saveBoard()
    }

    private func strokeCenter(_ stroke: Stroke) -> CGPoint {
        let points = stroke.points.map { CGPoint(x: $0.x, y: $0.y) }
        guard let first = points.first else { return .zero }
        let bounds = points.dropFirst().reduce(CGRect(origin: first, size: .zero)) { partial, point in
            partial.union(CGRect(origin: point, size: .zero))
        }
        return CGPoint(x: bounds.midX, y: bounds.midY)
    }

    private func rotate(point: CGPoint, around center: CGPoint, by degrees: Double) -> CGPoint {
        let radians = degrees * .pi / 180
        let translatedX = point.x - center.x
        let translatedY = point.y - center.y
        let rotatedX = translatedX * cos(radians) - translatedY * sin(radians)
        let rotatedY = translatedX * sin(radians) + translatedY * cos(radians)
        return CGPoint(x: rotatedX + center.x, y: rotatedY + center.y)
    }

    private func duplicateStroke(_ stroke: Stroke) -> Stroke {
        let offset = 24.0
        let movedPoints = stroke.points.map { point in
            DrawingPoint(x: point.x + offset, y: point.y + offset)
        }
        return Stroke(
            kind: stroke.kind,
            points: movedPoints,
            lineWidth: stroke.lineWidth,
            colorHex: stroke.colorHex,
            opacity: stroke.opacity,
            isFilled: stroke.isFilled,
            rotationDegrees: stroke.rotationDegrees
        )
    }

    private func duplicateTextItem(_ item: BoardTextItem) -> BoardTextItem {
        let offset = 24.0
        return BoardTextItem(
            text: item.text,
            x: item.x + offset,
            y: item.y + offset,
            width: item.width,
            height: item.height,
            colorHex: item.colorHex,
            opacity: item.opacity,
            fontSize: item.fontSize,
            rotationDegrees: item.rotationDegrees
        )
    }
}
