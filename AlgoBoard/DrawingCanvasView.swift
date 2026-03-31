import SwiftUI
import AppKit

struct DrawingCanvasView: View {
    @Binding var strokes: [Stroke]
    @Binding var textItems: [BoardTextItem]
    @Binding var selectedTool: DrawingTool
    @Binding var selectedColorHex: String
    @Binding var lineWidth: Double
    @Binding var strokeOpacity: Double
    @Binding var fillShapes: Bool
    @Binding var selectedTextID: UUID?
    @Binding var selectedStrokeID: UUID?
    @Binding var selectedTextIDs: Set<UUID>
    @Binding var selectedStrokeIDs: Set<UUID>
    @Binding var textFontSize: Double
    @Binding var boardBackgroundHex: String
    @Binding var viewportOffset: CGSize
    @Binding var zoomScale: CGFloat

    let onChanged: ([Stroke]) -> Void
    let onTextItemsChanged: ([BoardTextItem]) -> Void

    @State private var activeStroke: Stroke?
    @State private var dragStart: CGPoint?
    @State private var freehandPoints: [DrawingPoint] = []
    @State private var didEraseDuringGesture = false
    @State private var editingTextID: UUID?

    @State private var strokeMoveSnapshot: Stroke?
    @State private var strokeScaleSnapshot: Stroke?
    @State private var strokeRotateSnapshot: Stroke?
    @State private var textMoveSnapshot: BoardTextItem?
    @State private var textScaleSnapshot: BoardTextItem?
    @State private var textRotateSnapshot: BoardTextItem?

    @State private var selectionMoveStrokeSnapshots: [UUID: [DrawingPoint]] = [:]
    @State private var selectionMoveTextSnapshots: [UUID: CGPoint] = [:]
    @State private var selectionMoveBoundsSnapshot: CGRect = .zero

    @State private var previewMoveTranslation: CGSize = .zero
    @State private var movingStrokeID: UUID?
    @State private var movingTextID: UUID?
    @State private var isMovingSelectionGroup = false

    private var primarySelectedTextID: UUID? {
        if let selectedTextID { return selectedTextID }
        return selectedTextIDs.first
    }

    private var primarySelectedStrokeID: UUID? {
        if let selectedStrokeID { return selectedStrokeID }
        return selectedStrokeIDs.first
    }

    private var activeSelectedTextIDs: Set<UUID> {
        if !selectedTextIDs.isEmpty { return selectedTextIDs }
        if let primarySelectedTextID { return [primarySelectedTextID] }
        return []
    }

    private var activeSelectedStrokeIDs: Set<UUID> {
        if !selectedStrokeIDs.isEmpty { return selectedStrokeIDs }
        if let primarySelectedStrokeID { return [primarySelectedStrokeID] }
        return []
    }

    private var totalSelectionCount: Int {
        activeSelectedTextIDs.count + activeSelectedStrokeIDs.count
    }

    private var showsGroupSelectionOverlay: Bool {
        totalSelectionCount > 1
    }

    var body: some View {
        GeometryReader { proxy in
            let canvasSize = proxy.size
            let canvasShape = RoundedRectangle(cornerRadius: 30, style: .continuous)

            ZStack(alignment: .topLeading) {
                canvasShape
                    .fill(Color.fromHex(boardBackgroundHex))
                    .overlay {
                        WhiteboardGridBackground(lineColor: gridLineColor)
                            .clipShape(canvasShape)
                    }
                    .overlay(
                        canvasShape
                            .stroke(Color.white.opacity(0.08), lineWidth: 1)
                    )

                ZStack(alignment: .topLeading) {
                    Canvas { context, _ in
                        for stroke in strokes {
                            render(displayStroke(for: stroke), in: &context)
                        }

                        if let activeStroke {
                            render(activeStroke, in: &context)
                        }
                    }

                    ForEach($textItems) { $item in
                        let itemID = item.id
                        BoardInlineTextView(
                            item: $item,
                            isSelected: activeSelectedTextIDs.contains(itemID) || primarySelectedTextID == itemID,
                            isEditing: editingTextID == itemID,
                            onSelect: { additive in
                                selectText(itemID, additive: additive)
                            },
                            onRequestEdit: {
                                selectText(itemID, additive: false)
                                editingTextID = itemID
                            },
                            onDelete: {
                                deleteTextItem(itemID)
                            },
                            onEditingEnded: {
                                if editingTextID == itemID {
                                    editingTextID = nil
                                }
                                onTextItemsChanged(textItems)
                            },
                            showSelectionChrome: !showsGroupSelectionOverlay
                        )
                        .position(x: displayTextPosition(for: item).x, y: displayTextPosition(for: item).y)
                        .rotationEffect(.degrees(item.rotationDegrees), anchor: .center)
                        .zIndex(primarySelectedTextID == itemID ? 5 : 2)
                    }

                    if showsGroupSelectionOverlay {
                        let bounds = combinedSelectionBounds(includePreviewTranslation: true)
                        SelectionOutlineOverlay(
                            size: CGSize(width: max(bounds.width, 56), height: max(bounds.height, 36)),
                            rotationDegrees: 0,
                            enableMoveGesture: true,
                            onMoveBegan: { beginMovingSelectionGroup() },
                            onMoveChanged: { moveSelectionGroup(translation: $0) },
                            onMoveEnded: { endSelectionGroupMove() },
                            onScaleBegan: { beginScalingSelectionGroup() },
                            onScaleChanged: { scaleSelectionGroup(factor: $0) },
                            onScaleEnded: { endSelectionGroupScale() },
                            onRotateBegan: { beginRotatingSelectionGroup() },
                            onRotateChanged: { rotateSelectionGroup(deltaDegrees: $0) },
                            onRotateEnded: { endSelectionGroupRotate() },
                            onCopy: { duplicateAllSelected() },
                            onDelete: { deleteAllSelected() },
                            onDoubleClick: nil
                        )
                        .position(x: bounds.midX, y: bounds.midY)
                        .zIndex(8)
                    } else if let selectedStroke = primarySelectedStroke {
                        SelectionOutlineOverlay(
                            size: selectionSize(for: displayStroke(for: selectedStroke)),
                            rotationDegrees: overlayRotation(for: displayStroke(for: selectedStroke)),
                            enableMoveGesture: true,
                            onMoveBegan: { beginMovingSelectedStroke() },
                            onMoveChanged: { moveSelectedStroke(translation: $0) },
                            onMoveEnded: { endStrokeMove() },
                            onScaleBegan: { beginScalingSelectedStroke() },
                            onScaleChanged: { scaleSelectedStroke(factor: $0) },
                            onScaleEnded: { endStrokeScale() },
                            onRotateBegan: { beginRotatingSelectedStroke() },
                            onRotateChanged: { rotateSelectedStroke(deltaDegrees: $0) },
                            onRotateEnded: { endStrokeRotate() },
                            onCopy: { duplicateSelectedStroke() },
                            onDelete: { deleteSelectedStroke() },
                            onDoubleClick: nil
                        )
                        .position(x: selectionFrame(for: displayStroke(for: selectedStroke)).midX, y: selectionFrame(for: displayStroke(for: selectedStroke)).midY)
                        .zIndex(8)
                    } else if let selectedText = primarySelectedText {
                        SelectionOutlineOverlay(
                            size: CGSize(width: max(selectedText.width + 6, 56), height: max(selectedText.height + 6, 32)),
                            rotationDegrees: selectedText.rotationDegrees,
                            enableMoveGesture: true,
                            onMoveBegan: { beginMovingSelectedText() },
                            onMoveChanged: { moveSelectedText(translation: $0) },
                            onMoveEnded: { endTextMove() },
                            onScaleBegan: { beginScalingSelectedText() },
                            onScaleChanged: { scaleSelectedText(factor: $0) },
                            onScaleEnded: { endTextScale() },
                            onRotateBegan: { beginRotatingSelectedText() },
                            onRotateChanged: { rotateSelectedText(deltaDegrees: $0) },
                            onRotateEnded: { endTextRotate() },
                            onCopy: { duplicateSelectedText() },
                            onDelete: { deleteSelectedText() },
                            onDoubleClick: {
                                editingTextID = selectedText.id
                            }
                        )
                        .position(x: displayTextPosition(for: selectedText).x, y: displayTextPosition(for: selectedText).y)
                        .zIndex(7)
                    }
                }
                .clipped()

                VStack {
                    HStack(alignment: .top) {
                        Label("\(strokes.count + textItems.count) elements", systemImage: "scribble.variable")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(
                                Capsule()
                                    .fill(Color.black.opacity(0.24))
                            )
                        Spacer()
                    }
                    Spacer()
                }
                .padding(16)
            }
            .clipShape(canvasShape)
            .contentShape(canvasShape)
            .gesture(canvasGesture)
        }
        .transaction { transaction in
            transaction.disablesAnimations = true
        }
        .onChange(of: selectedColorHex) { _, newValue in
            applyStyleToSelectedText(colorHex: newValue, opacity: nil, fontSize: nil)
            applyStyleToSelectedStroke(colorHex: newValue, opacity: nil, lineWidth: nil, isFilled: nil)
        }
        .onChange(of: strokeOpacity) { _, newValue in
            applyStyleToSelectedText(colorHex: nil, opacity: newValue, fontSize: nil)
            applyStyleToSelectedStroke(colorHex: nil, opacity: newValue, lineWidth: nil, isFilled: nil)
        }
        .onChange(of: textFontSize) { _, newValue in
            applyStyleToSelectedText(colorHex: nil, opacity: nil, fontSize: newValue)
        }
        .onChange(of: lineWidth) { _, newValue in
            applyStyleToSelectedStroke(colorHex: nil, opacity: nil, lineWidth: newValue, isFilled: nil)
        }
        .onChange(of: fillShapes) { _, newValue in
            applyStyleToSelectedStroke(colorHex: nil, opacity: nil, lineWidth: nil, isFilled: newValue)
        }
        .onChange(of: selectedTextIDs) { _, newValue in
            if let editingTextID, !newValue.contains(editingTextID) {
                self.editingTextID = nil
            }
        }
    }

    private func boardLocation(from viewLocation: CGPoint) -> CGPoint {
        viewLocation
    }

    private func translatedPoint(_ point: CGPoint, by translation: CGSize) -> CGPoint {
        CGPoint(x: point.x + translation.width, y: point.y + translation.height)
    }

    private func displayStroke(for stroke: Stroke) -> Stroke {
        guard let translation = previewTranslation(forStrokeID: stroke.id) else { return stroke }
        var copy = stroke
        copy.points = stroke.points.map { DrawingPoint(x: $0.x + translation.width, y: $0.y + translation.height) }
        return copy
    }

    private func displayTextPosition(for item: BoardTextItem) -> CGPoint {
        let base = CGPoint(x: item.x, y: item.y)
        guard let translation = previewTranslation(forTextID: item.id) else { return base }
        return translatedPoint(base, by: translation)
    }

    private func previewTranslation(forStrokeID id: UUID) -> CGSize? {
        if let movingStrokeID, movingStrokeID == id { return previewMoveTranslation }
        if isMovingSelectionGroup && activeSelectedStrokeIDs.contains(id) { return previewMoveTranslation }
        return nil
    }

    private func previewTranslation(forTextID id: UUID) -> CGSize? {
        if let movingTextID, movingTextID == id { return previewMoveTranslation }
        if isMovingSelectionGroup && activeSelectedTextIDs.contains(id) { return previewMoveTranslation }
        return nil
    }

    private func boardTranslation(from viewTranslation: CGSize) -> CGSize {
        viewTranslation
    }

    private var primarySelectedStroke: Stroke? {
        guard let primarySelectedStrokeID else { return nil }
        return strokes.first(where: { $0.id == primarySelectedStrokeID })
    }

    private var primarySelectedText: BoardTextItem? {
        guard let primarySelectedTextID else { return nil }
        return textItems.first(where: { $0.id == primarySelectedTextID })
    }

    private var canvasGesture: some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .local)
            .onChanged { value in
                switch selectedTool {
                case .select, .hand:
                    return
                default:
                    handleDragChanged(location: boardLocation(from: value.location))
                }
            }
            .onEnded { value in
                switch selectedTool {
                case .select, .hand:
                    handleSelectionEnded(location: boardLocation(from: value.location), translation: value.translation)
                default:
                    handleDragEnded(location: boardLocation(from: value.location))
                }
            }
    }

    private var currentModifierFlags: NSEvent.ModifierFlags {
        NSApp.currentEvent?.modifierFlags ?? []
    }

    private var isAdditiveSelectionPressed: Bool {
        let flags = currentModifierFlags
        return flags.contains(.shift) || flags.contains(.command)
    }

    private var gridLineColor: Color {
        let nsColor = NSColor(hex: boardBackgroundHex) ?? .black
        let brightness = (0.299 * nsColor.redComponent) + (0.587 * nsColor.greenComponent) + (0.114 * nsColor.blueComponent)
        return brightness > 0.45 ? Color.black.opacity(0.08) : Color.white.opacity(0.06)
    }

    private func overlayRotation(for stroke: Stroke) -> Double {
        switch stroke.kind {
        case .rectangle, .ellipse:
            return stroke.rotationDegrees
        default:
            return 0
        }
    }

    private func selectText(_ id: UUID, additive: Bool) {
        if additive {
            if selectedTextIDs.contains(id) {
                selectedTextIDs.remove(id)
                if selectedTextID == id {
                    selectedTextID = selectedTextIDs.first
                }
            } else {
                selectedTextIDs.insert(id)
                selectedTextID = id
            }
        } else {
            selectedTextIDs = [id]
            selectedStrokeIDs = []
            selectedTextID = id
            selectedStrokeID = nil
        }
    }

    private func selectStroke(_ id: UUID, additive: Bool) {
        if additive {
            if selectedStrokeIDs.contains(id) {
                selectedStrokeIDs.remove(id)
                if selectedStrokeID == id {
                    selectedStrokeID = selectedStrokeIDs.first
                }
            } else {
                selectedStrokeIDs.insert(id)
                selectedStrokeID = id
            }
        } else {
            selectedStrokeIDs = [id]
            selectedTextIDs = []
            selectedStrokeID = id
            selectedTextID = nil
        }
    }

    private func clearSelection() {
        selectedTextIDs = []
        selectedStrokeIDs = []
        selectedTextID = nil
        selectedStrokeID = nil
        editingTextID = nil
    }

    private func handleDragChanged(location: CGPoint) {
        switch selectedTool {
        case .select:
            return
        case .eraser:
            erase(at: location)
            return
        case .text:
            if dragStart == nil {
                dragStart = location
            }
            return
        default:
            break
        }

        if dragStart == nil {
            dragStart = location
            freehandPoints = [DrawingPoint(x: location.x, y: location.y)]
            if let kind = selectedTool.storedKind {
                activeStroke = Stroke(
                    kind: kind,
                    points: freehandPoints,
                    lineWidth: lineWidth,
                    colorHex: selectedColorHex,
                    opacity: strokeOpacity,
                    isFilled: fillShapes && selectedTool.supportsFill
                )
            }
            return
        }

        guard let start = dragStart, let kind = selectedTool.storedKind else { return }

        switch kind {
        case .freehand:
            let newPoint = DrawingPoint(x: location.x, y: location.y)
            if let last = freehandPoints.last {
                let deltaX = newPoint.x - last.x
                let deltaY = newPoint.y - last.y
                let distance = (deltaX * deltaX + deltaY * deltaY).squareRoot()
                if distance < 1.5 { return }
            }
            freehandPoints.append(newPoint)
            activeStroke = Stroke(
                kind: .freehand,
                points: freehandPoints,
                lineWidth: lineWidth,
                colorHex: selectedColorHex,
                opacity: strokeOpacity,
                isFilled: false
            )
        case .line, .arrow, .rectangle, .ellipse:
            activeStroke = Stroke(
                kind: kind,
                points: [DrawingPoint(x: start.x, y: start.y), DrawingPoint(x: location.x, y: location.y)],
                lineWidth: lineWidth,
                colorHex: selectedColorHex,
                opacity: strokeOpacity,
                isFilled: fillShapes && selectedTool.supportsFill
            )
        }
    }

    private func handleDragEnded(location: CGPoint) {
        defer {
            dragStart = nil
            freehandPoints = []
            activeStroke = nil
            didEraseDuringGesture = false
        }

        if selectedTool == .eraser {
            if didEraseDuringGesture {
                onChanged(strokes)
                onTextItemsChanged(textItems)
            }
            return
        }

        if selectedTool == .text {
            addTextItem(at: location)
            return
        }

        guard let start = dragStart, let kind = selectedTool.storedKind else { return }
        let finalStroke: Stroke

        switch kind {
        case .freehand:
            let points = freehandPoints.isEmpty ? [DrawingPoint(x: location.x, y: location.y)] : freehandPoints
            finalStroke = Stroke(
                kind: .freehand,
                points: points,
                lineWidth: lineWidth,
                colorHex: selectedColorHex,
                opacity: strokeOpacity,
                isFilled: false
            )
        case .line, .arrow, .rectangle, .ellipse:
            finalStroke = Stroke(
                kind: kind,
                points: [DrawingPoint(x: start.x, y: start.y), DrawingPoint(x: location.x, y: location.y)],
                lineWidth: lineWidth,
                colorHex: selectedColorHex,
                opacity: strokeOpacity,
                isFilled: fillShapes && selectedTool.supportsFill
            )
        }

        guard !shouldDiscard(finalStroke) else { return }
        strokes.append(finalStroke)
        clearSelection()
        onChanged(strokes)
    }

    private func handleSelectionEnded(location: CGPoint, translation: CGSize) {
        guard editingTextID == nil else { return }

        let movedDistance = hypot(translation.width, translation.height)
        guard movedDistance < 4 else { return }

        let additive = isAdditiveSelectionPressed

        if let textID = hitTestText(at: location) {
            selectText(textID, additive: additive)
            return
        }

        if let strokeID = hitTestStroke(at: location) {
            selectStroke(strokeID, additive: additive)
            return
        }

        if !additive {
            clearSelection()
        }
    }

    private func addTextItem(at location: CGPoint) {
        let newItem = BoardTextItem(
            text: "",
            x: location.x,
            y: location.y,
            width: 96,
            height: max(textFontSize + 12, 28),
            colorHex: selectedColorHex,
            opacity: strokeOpacity,
            fontSize: textFontSize
        )
        textItems.append(newItem)
        selectedTextIDs = [newItem.id]
        selectedStrokeIDs = []
        selectedTextID = newItem.id
        selectedStrokeID = nil
        editingTextID = newItem.id
        onTextItemsChanged(textItems)
    }

    private func deleteTextItem(_ id: UUID) {
        textItems.removeAll { $0.id == id }
        selectedTextIDs.remove(id)
        if selectedTextID == id {
            selectedTextID = selectedTextIDs.first
        }
        if editingTextID == id {
            editingTextID = nil
        }
        onTextItemsChanged(textItems)
    }

    private func deleteSelectedStroke() {
        let ids = activeSelectedStrokeIDs
        guard !ids.isEmpty else { return }
        strokes.removeAll { ids.contains($0.id) }
        selectedStrokeIDs = []
        selectedStrokeID = nil
        onChanged(strokes)
    }

    private func deleteSelectedText() {
        let ids = activeSelectedTextIDs
        guard !ids.isEmpty else { return }
        textItems.removeAll { ids.contains($0.id) }
        selectedTextIDs = []
        selectedTextID = nil
        editingTextID = nil
        onTextItemsChanged(textItems)
    }

    private func duplicateSelectedStroke() {
        let ids = activeSelectedStrokeIDs
        let selected = strokes.filter { ids.contains($0.id) }
        guard !selected.isEmpty else { return }
        var newIDs: Set<UUID> = []
        for stroke in selected {
            let duplicated = Stroke(
                kind: stroke.kind,
                points: stroke.points.map { DrawingPoint(x: $0.x + 20, y: $0.y + 20) },
                lineWidth: stroke.lineWidth,
                colorHex: stroke.colorHex,
                opacity: stroke.opacity,
                isFilled: stroke.isFilled,
                rotationDegrees: stroke.rotationDegrees
            )
            strokes.append(duplicated)
            newIDs.insert(duplicated.id)
        }
        selectedStrokeIDs = newIDs
        selectedStrokeID = newIDs.first
        onChanged(strokes)
    }

    private func duplicateSelectedText() {
        let ids = activeSelectedTextIDs
        let selected = textItems.filter { ids.contains($0.id) }
        guard !selected.isEmpty else { return }
        var newIDs: Set<UUID> = []
        for item in selected {
            let duplicated = BoardTextItem(
                text: item.text,
                x: item.x + 20,
                y: item.y + 20,
                width: item.width,
                height: item.height,
                colorHex: item.colorHex,
                opacity: item.opacity,
                fontSize: item.fontSize,
                rotationDegrees: item.rotationDegrees
            )
            textItems.append(duplicated)
            newIDs.insert(duplicated.id)
        }
        selectedTextIDs = newIDs
        selectedTextID = newIDs.first
        editingTextID = nil
        onTextItemsChanged(textItems)
    }

    private func applyStyleToSelectedText(colorHex: String?, opacity: Double?, fontSize: Double?) {
        let ids = activeSelectedTextIDs
        guard !ids.isEmpty else { return }

        for index in textItems.indices where ids.contains(textItems[index].id) {
            if let colorHex {
                textItems[index].colorHex = colorHex
            }
            if let opacity {
                textItems[index].opacity = opacity
            }
            if let fontSize {
                textItems[index].fontSize = fontSize
                textItems[index].height = max(fontSize + 12, 28)
                textItems[index].width = estimatedWidth(for: textItems[index].text, fontSize: fontSize)
            }
            textItems[index].updatedAt = .now
        }
        onTextItemsChanged(textItems)
    }

    private func applyStyleToSelectedStroke(colorHex: String?, opacity: Double?, lineWidth: Double?, isFilled: Bool?) {
        let ids = activeSelectedStrokeIDs
        guard !ids.isEmpty else { return }

        for index in strokes.indices where ids.contains(strokes[index].id) {
            if let colorHex {
                strokes[index].colorHex = colorHex
            }
            if let opacity {
                strokes[index].opacity = opacity
            }
            if let lineWidth {
                strokes[index].lineWidth = lineWidth
            }
            if let isFilled, strokes[index].kind == .rectangle || strokes[index].kind == .ellipse {
                strokes[index].isFilled = isFilled
            }
        }
        onChanged(strokes)
    }

    private func shouldDiscard(_ stroke: Stroke) -> Bool {
        switch stroke.kind {
        case .freehand:
            return stroke.points.count < 1
        case .line, .arrow, .rectangle, .ellipse:
            guard stroke.points.count >= 2 else { return true }
            let start = stroke.points[0]
            let end = stroke.points[1]
            let deltaX = end.x - start.x
            let deltaY = end.y - start.y
            return (deltaX * deltaX + deltaY * deltaY).squareRoot() < 2.0
        }
    }

    private func erase(at location: CGPoint) {
        let beforeStrokeCount = strokes.count
        let beforeTextCount = textItems.count

        let removedTextIDs = Set(textItems.filter { textItemBounds(for: $0).insetBy(dx: -8, dy: -8).contains(location) }.map(\.id))
        let removedStrokeIDs = Set(strokes.filter { selectionFrame(for: $0).insetBy(dx: -14, dy: -14).contains(location) }.map(\.id))

        textItems.removeAll { removedTextIDs.contains($0.id) }
        strokes.removeAll { removedStrokeIDs.contains($0.id) }

        selectedTextIDs.subtract(removedTextIDs)
        selectedStrokeIDs.subtract(removedStrokeIDs)
        if let selectedTextID, removedTextIDs.contains(selectedTextID) {
            self.selectedTextID = selectedTextIDs.first
        }
        if let selectedStrokeID, removedStrokeIDs.contains(selectedStrokeID) {
            self.selectedStrokeID = selectedStrokeIDs.first
        }

        if strokes.count != beforeStrokeCount || textItems.count != beforeTextCount {
            didEraseDuringGesture = true
        }
    }

    private func render(_ stroke: Stroke, in context: inout GraphicsContext) {
        let color = Color.fromHex(stroke.colorHex, opacity: stroke.opacity)
        let style = StrokeStyle(lineWidth: stroke.lineWidth, lineCap: .round, lineJoin: .round)

        switch stroke.kind {
        case .freehand:
            let path = freehandPath(for: stroke)
            context.stroke(path, with: .color(color), style: style)
        case .line:
            let path = linePath(for: stroke)
            context.stroke(path, with: .color(color), style: style)
        case .arrow:
            let shaft = linePath(for: stroke)
            context.stroke(shaft, with: .color(color), style: style)
            let head = arrowHeadPath(for: stroke)
            context.stroke(head, with: .color(color), style: style)
        case .rectangle:
            let path = rectanglePath(for: stroke)
            if stroke.isFilled {
                context.fill(path, with: .color(Color.fromHex(stroke.colorHex, opacity: max(stroke.opacity * 0.36, 0.20))))
            }
            context.stroke(path, with: .color(color), style: style)
        case .ellipse:
            let path = ellipsePath(for: stroke)
            if stroke.isFilled {
                context.fill(path, with: .color(Color.fromHex(stroke.colorHex, opacity: max(stroke.opacity * 0.36, 0.20))))
            }
            context.stroke(path, with: .color(color), style: style)
        }
    }

    private func freehandPath(for stroke: Stroke) -> Path {
        var path = Path()
        let cgPoints = stroke.points.map { CGPoint(x: $0.x, y: $0.y) }

        if let first = cgPoints.first {
            path.move(to: first)
            if cgPoints.count == 1 {
                let dotSize = max(stroke.lineWidth, 4)
                let rect = CGRect(x: first.x - dotSize / 2, y: first.y - dotSize / 2, width: dotSize, height: dotSize)
                path.addEllipse(in: rect)
            } else {
                for point in cgPoints.dropFirst() {
                    path.addLine(to: point)
                }
            }
        }

        return path
    }

    private func linePath(for stroke: Stroke) -> Path {
        var path = Path()
        guard stroke.points.count >= 2 else { return path }
        let start = CGPoint(x: stroke.points[0].x, y: stroke.points[0].y)
        let end = CGPoint(x: stroke.points[1].x, y: stroke.points[1].y)
        path.move(to: start)
        path.addLine(to: end)
        return path
    }

    private func rectanglePath(for stroke: Stroke) -> Path {
        let rect = baseRect(for: stroke)
        guard rect.width > 0.5, rect.height > 0.5 else { return Path() }

        let radius = min(18, rect.width / 2, rect.height / 2)
        let basePath = RoundedRectangle(cornerRadius: radius, style: .continuous).path(in: rect)
        return rotated(path: basePath, around: rect.center, degrees: stroke.rotationDegrees)
    }

    private func ellipsePath(for stroke: Stroke) -> Path {
        let rect = baseRect(for: stroke)
        var path = Path()
        path.addEllipse(in: rect)
        return rotated(path: path, around: rect.center, degrees: stroke.rotationDegrees)
    }

    private func arrowHeadPath(for stroke: Stroke) -> Path {
        var path = Path()
        guard stroke.points.count >= 2 else { return path }

        let start = CGPoint(x: stroke.points[0].x, y: stroke.points[0].y)
        let end = CGPoint(x: stroke.points[1].x, y: stroke.points[1].y)
        let angle = atan2(end.y - start.y, end.x - start.x)
        let headLength = max(14, stroke.lineWidth * 4)
        let arrowAngle = CGFloat.pi / 7

        let pointOne = CGPoint(
            x: end.x - cos(angle - arrowAngle) * headLength,
            y: end.y - sin(angle - arrowAngle) * headLength
        )
        let pointTwo = CGPoint(
            x: end.x - cos(angle + arrowAngle) * headLength,
            y: end.y - sin(angle + arrowAngle) * headLength
        )

        path.move(to: end)
        path.addLine(to: pointOne)
        path.move(to: end)
        path.addLine(to: pointTwo)
        return path
    }

    private func baseRect(for stroke: Stroke) -> CGRect {
        guard stroke.points.count >= 2 else { return .zero }
        let start = CGPoint(x: stroke.points[0].x, y: stroke.points[0].y)
        let end = CGPoint(x: stroke.points[1].x, y: stroke.points[1].y)
        return CGRect(
            x: min(start.x, end.x),
            y: min(start.y, end.y),
            width: abs(end.x - start.x),
            height: abs(end.y - start.y)
        )
    }

    private func selectionFrame(for stroke: Stroke) -> CGRect {
        switch stroke.kind {
        case .freehand:
            let cgPoints = stroke.points.map { CGPoint(x: $0.x, y: $0.y) }
            guard let first = cgPoints.first else { return .zero }
            let rect = cgPoints.dropFirst().reduce(CGRect(origin: first, size: .zero)) { partial, point in
                partial.union(CGRect(origin: point, size: .zero))
            }
            return rect.insetBy(dx: -stroke.lineWidth - 10, dy: -stroke.lineWidth - 10)
        case .line, .arrow:
            return baseRect(for: stroke).insetBy(dx: -stroke.lineWidth - 12, dy: -stroke.lineWidth - 12)
        case .rectangle, .ellipse:
            return rotatedBounds(for: baseRect(for: stroke).insetBy(dx: -stroke.lineWidth - 4, dy: -stroke.lineWidth - 4), degrees: stroke.rotationDegrees)
        }
    }

    private func selectionSize(for stroke: Stroke) -> CGSize {
        switch stroke.kind {
        case .rectangle, .ellipse:
            let base = baseRect(for: stroke).insetBy(dx: -stroke.lineWidth - 4, dy: -stroke.lineWidth - 4)
            return CGSize(width: max(base.width, 36), height: max(base.height, 36))
        default:
            let bounds = selectionFrame(for: stroke)
            return CGSize(width: max(bounds.width, 36), height: max(bounds.height, 36))
        }
    }

    private func textItemBounds(for item: BoardTextItem, includePreviewTranslation: Bool = false) -> CGRect {
        let center = includePreviewTranslation ? displayTextPosition(for: item) : CGPoint(x: item.x, y: item.y)
        let base = CGRect(
            x: center.x - item.width / 2,
            y: center.y - item.height / 2,
            width: item.width,
            height: item.height
        )
        return rotatedBounds(for: base, degrees: item.rotationDegrees)
    }

    private func estimatedWidth(for text: String, fontSize: Double) -> Double {
        let cleaned = text.isEmpty ? "Text" : text
        let estimate = Double(cleaned.count) * (fontSize * 0.56) + 22
        return min(max(estimate, 70), 360)
    }

    private func hitTestStroke(at location: CGPoint) -> UUID? {
        for stroke in strokes.reversed() {
            if selectionFrame(for: stroke).insetBy(dx: -10, dy: -10).contains(location) {
                return stroke.id
            }
        }
        return nil
    }

    private func hitTestText(at location: CGPoint) -> UUID? {
        for item in textItems.reversed() {
            if textItemBounds(for: item).insetBy(dx: -8, dy: -8).contains(location) {
                return item.id
            }
        }
        return nil
    }

    private func rotated(path: Path, around center: CGPoint, degrees: Double) -> Path {
        guard abs(degrees) > 0.001 else { return path }
        let transform = CGAffineTransform.identity
            .translatedBy(x: center.x, y: center.y)
            .rotated(by: CGFloat(degrees * .pi / 180))
            .translatedBy(x: -center.x, y: -center.y)
        return path.applying(transform)
    }

    private func rotatedBounds(for rect: CGRect, degrees: Double) -> CGRect {
        guard abs(degrees) > 0.001 else { return rect }
        let center = rect.center
        let corners = [
            CGPoint(x: rect.minX, y: rect.minY),
            CGPoint(x: rect.maxX, y: rect.minY),
            CGPoint(x: rect.maxX, y: rect.maxY),
            CGPoint(x: rect.minX, y: rect.maxY)
        ].map { rotate(point: $0, around: center, byDegrees: degrees) }

        let xs = corners.map(\.x)
        let ys = corners.map(\.y)
        guard let minX = xs.min(), let maxX = xs.max(), let minY = ys.min(), let maxY = ys.max() else {
            return rect
        }
        return CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
    }

    private func rotate(point: CGPoint, around center: CGPoint, byDegrees degrees: Double) -> CGPoint {
        let radians = degrees * .pi / 180
        let translatedX = point.x - center.x
        let translatedY = point.y - center.y
        let rotatedX = translatedX * cos(radians) - translatedY * sin(radians)
        let rotatedY = translatedX * sin(radians) + translatedY * cos(radians)
        return CGPoint(x: rotatedX + center.x, y: rotatedY + center.y)
    }

    private func scale(point: DrawingPoint, around center: CGPoint, factor: Double) -> DrawingPoint {
        DrawingPoint(
            x: center.x + (point.x - center.x) * factor,
            y: center.y + (point.y - center.y) * factor
        )
    }

    private func strokeCenter(_ stroke: Stroke) -> CGPoint {
        selectionFrame(for: stroke).center
    }

    private func beginMovingSelectedStroke() {
        guard let primarySelectedStroke else { return }
        strokeMoveSnapshot = primarySelectedStroke
        movingStrokeID = primarySelectedStroke.id
        previewMoveTranslation = .zero
    }

    private func moveSelectedStroke(translation: CGSize) {
        guard strokeMoveSnapshot != nil, movingStrokeID != nil else { return }
        previewMoveTranslation = boardTranslation(from: translation)
    }

    private func endStrokeMove() {
        defer {
            strokeMoveSnapshot = nil
            movingStrokeID = nil
            previewMoveTranslation = .zero
        }

        guard let movingStrokeID,
              let snapshot = strokeMoveSnapshot,
              let index = strokes.firstIndex(where: { $0.id == movingStrokeID }) else { return }

        let adjusted = previewMoveTranslation
        strokes[index].points = snapshot.points.map { point in
            DrawingPoint(x: point.x + adjusted.width, y: point.y + adjusted.height)
        }
        onChanged(strokes)
    }

    private func beginScalingSelectedStroke() {
        guard let primarySelectedStroke else { return }
        strokeScaleSnapshot = primarySelectedStroke
    }

    private func scaleSelectedStroke(factor: Double) {
        guard let primarySelectedStroke,
              let index = strokes.firstIndex(where: { $0.id == primarySelectedStroke.id }) else { return }

        let clamped = min(max(factor, 0.2), 4.0)
        let center = strokeCenter(strokes[index])
        strokes[index].points = strokes[index].points.map { point in
            scale(point: point, around: center, factor: clamped)
        }
    }

    private func endStrokeScale() {
        strokeScaleSnapshot = nil
        onChanged(strokes)
    }

    private func beginRotatingSelectedStroke() {
        guard let primarySelectedStroke else { return }
        strokeRotateSnapshot = primarySelectedStroke
    }

    private func rotateSelectedStroke(deltaDegrees: Double) {
        guard let primarySelectedStroke,
              let index = strokes.firstIndex(where: { $0.id == primarySelectedStroke.id }) else { return }

        switch strokes[index].kind {
        case .rectangle, .ellipse:
            strokes[index].rotationDegrees += deltaDegrees
        case .freehand, .line, .arrow:
            let center = strokeCenter(strokes[index])
            strokes[index].points = strokes[index].points.map { point in
                let rotated = rotate(point: CGPoint(x: point.x, y: point.y), around: center, byDegrees: deltaDegrees)
                return DrawingPoint(x: rotated.x, y: rotated.y)
            }
        }
    }

    private func endStrokeRotate() {
        strokeRotateSnapshot = nil
        onChanged(strokes)
    }

    private func clamp(_ value: Double, min minValue: Double, max maxValue: Double) -> Double {
        Swift.max(minValue, Swift.min(maxValue, value))
    }

    private func beginMovingSelectedText() {
        guard let primarySelectedText else { return }
        textMoveSnapshot = primarySelectedText
        movingTextID = primarySelectedText.id
        previewMoveTranslation = .zero
    }

    private func moveSelectedText(translation: CGSize) {
        guard textMoveSnapshot != nil, movingTextID != nil else { return }
        previewMoveTranslation = boardTranslation(from: translation)
    }

    private func endTextMove() {
        defer {
            textMoveSnapshot = nil
            movingTextID = nil
            previewMoveTranslation = .zero
        }

        guard let snapshot = textMoveSnapshot,
              let movingTextID,
              let index = textItems.firstIndex(where: { $0.id == movingTextID }) else { return }

        let adjusted = previewMoveTranslation
        textItems[index].x = snapshot.x + adjusted.width
        textItems[index].y = snapshot.y + adjusted.height
        textItems[index].updatedAt = .now
        onTextItemsChanged(textItems)
    }

    private func beginScalingSelectedText() {
        guard let primarySelectedText else { return }
        textScaleSnapshot = primarySelectedText
    }

    private func scaleSelectedText(factor: Double) {
        guard let primarySelectedText,
              let index = textItems.firstIndex(where: { $0.id == primarySelectedText.id }) else { return }

        let clamped = min(max(factor, 0.35), 4.0)
        textItems[index].fontSize = min(max(textItems[index].fontSize * clamped, 10), 96)
        textItems[index].width = min(max(textItems[index].width * clamped, 48), 640)
        textItems[index].height = min(max(textItems[index].height * clamped, 26), 220)
        textItems[index].updatedAt = .now
    }

    private func endTextScale() {
        textScaleSnapshot = nil
        onTextItemsChanged(textItems)
    }

    private func beginRotatingSelectedText() {
        guard let primarySelectedText else { return }
        textRotateSnapshot = primarySelectedText
    }

    private func rotateSelectedText(deltaDegrees: Double) {
        guard let primarySelectedText,
              let index = textItems.firstIndex(where: { $0.id == primarySelectedText.id }) else { return }

        textItems[index].rotationDegrees += deltaDegrees
        textItems[index].updatedAt = .now
    }

    private func endTextRotate() {
        textRotateSnapshot = nil
        onTextItemsChanged(textItems)
    }

    private func combinedSelectionBounds(includePreviewTranslation: Bool = false) -> CGRect {
        var rects: [CGRect] = []

        for stroke in strokes where activeSelectedStrokeIDs.contains(stroke.id) {
            let renderedStroke = includePreviewTranslation ? displayStroke(for: stroke) : stroke
            rects.append(selectionFrame(for: renderedStroke))
        }

        for item in textItems where activeSelectedTextIDs.contains(item.id) {
            rects.append(textItemBounds(for: item, includePreviewTranslation: includePreviewTranslation))
        }

        guard let first = rects.first else { return .zero }
        let unionRect = rects.dropFirst().reduce(first) { partial, rect in
            partial.union(rect)
        }
        return unionRect.insetBy(dx: -8, dy: -8)
    }

    private func beginMovingSelectionGroup() {
        selectionMoveStrokeSnapshots = [:]
        selectionMoveTextSnapshots = [:]
        previewMoveTranslation = .zero
        isMovingSelectionGroup = true

        for stroke in strokes where activeSelectedStrokeIDs.contains(stroke.id) {
            selectionMoveStrokeSnapshots[stroke.id] = stroke.points
        }

        for item in textItems where activeSelectedTextIDs.contains(item.id) {
            selectionMoveTextSnapshots[item.id] = CGPoint(x: item.x, y: item.y)
        }

        selectionMoveBoundsSnapshot = combinedSelectionBounds()
    }

    private func moveSelectionGroup(translation: CGSize) {
        guard !selectionMoveBoundsSnapshot.isEmpty else { return }
        previewMoveTranslation = boardTranslation(from: translation)
    }

    private func endSelectionGroupMove() {
        defer {
            selectionMoveStrokeSnapshots = [:]
            selectionMoveTextSnapshots = [:]
            selectionMoveBoundsSnapshot = .zero
            previewMoveTranslation = .zero
            isMovingSelectionGroup = false
        }

        let dx = previewMoveTranslation.width
        let dy = previewMoveTranslation.height

        for index in strokes.indices where activeSelectedStrokeIDs.contains(strokes[index].id) {
            guard let snapshot = selectionMoveStrokeSnapshots[strokes[index].id] else { continue }
            strokes[index].points = snapshot.map { point in
                DrawingPoint(x: point.x + dx, y: point.y + dy)
            }
        }

        for index in textItems.indices where activeSelectedTextIDs.contains(textItems[index].id) {
            guard let snapshot = selectionMoveTextSnapshots[textItems[index].id] else { continue }
            textItems[index].x = snapshot.x + dx
            textItems[index].y = snapshot.y + dy
            textItems[index].updatedAt = .now
        }
        onChanged(strokes)
        onTextItemsChanged(textItems)
    }

    private func beginScalingSelectionGroup() {}

    private func scaleSelectionGroup(factor: Double) {
        let ids = activeSelectedStrokeIDs
        let textIDs = activeSelectedTextIDs
        guard !ids.isEmpty || !textIDs.isEmpty else { return }

        let center = combinedSelectionBounds().center
        let clamped = min(max(factor, 0.35), 4.0)

        for index in strokes.indices where ids.contains(strokes[index].id) {
            strokes[index].points = strokes[index].points.map { point in
                scale(point: point, around: center, factor: clamped)
            }
        }

        for index in textItems.indices where textIDs.contains(textItems[index].id) {
            let rotated = CGPoint(
                x: center.x + (textItems[index].x - center.x) * clamped,
                y: center.y + (textItems[index].y - center.y) * clamped
            )
            textItems[index].x = rotated.x
            textItems[index].y = rotated.y
            textItems[index].fontSize = min(max(textItems[index].fontSize * clamped, 10), 96)
            textItems[index].width = min(max(textItems[index].width * clamped, 48), 640)
            textItems[index].height = min(max(textItems[index].height * clamped, 26), 220)
            textItems[index].updatedAt = .now
        }
    }

    private func endSelectionGroupScale() {
        onChanged(strokes)
        onTextItemsChanged(textItems)
    }

    private func beginRotatingSelectionGroup() {}

    private func rotateSelectionGroup(deltaDegrees: Double) {
        let ids = activeSelectedStrokeIDs
        let textIDs = activeSelectedTextIDs
        guard !ids.isEmpty || !textIDs.isEmpty else { return }

        let center = combinedSelectionBounds().center

        for index in strokes.indices where ids.contains(strokes[index].id) {
            switch strokes[index].kind {
            case .rectangle, .ellipse:
                strokes[index].points = strokes[index].points.map { point in
                    let rotatedPoint = rotate(point: CGPoint(x: point.x, y: point.y), around: center, byDegrees: deltaDegrees)
                    return DrawingPoint(x: rotatedPoint.x, y: rotatedPoint.y)
                }
                strokes[index].rotationDegrees += deltaDegrees
            case .freehand, .line, .arrow:
                strokes[index].points = strokes[index].points.map { point in
                    let rotatedPoint = rotate(point: CGPoint(x: point.x, y: point.y), around: center, byDegrees: deltaDegrees)
                    return DrawingPoint(x: rotatedPoint.x, y: rotatedPoint.y)
                }
            }
        }

        for index in textItems.indices where textIDs.contains(textItems[index].id) {
            let rotatedCenter = rotate(point: CGPoint(x: textItems[index].x, y: textItems[index].y), around: center, byDegrees: deltaDegrees)
            textItems[index].x = rotatedCenter.x
            textItems[index].y = rotatedCenter.y
            textItems[index].rotationDegrees += deltaDegrees
            textItems[index].updatedAt = .now
        }
    }

    private func endSelectionGroupRotate() {
        onChanged(strokes)
        onTextItemsChanged(textItems)
    }

    private func duplicateAllSelected() {
        if !activeSelectedStrokeIDs.isEmpty {
            duplicateSelectedStroke()
        }
        if !activeSelectedTextIDs.isEmpty {
            duplicateSelectedText()
        }
    }

    private func deleteAllSelected() {
        if !activeSelectedStrokeIDs.isEmpty {
            deleteSelectedStroke()
        }
        if !activeSelectedTextIDs.isEmpty {
            deleteSelectedText()
        }
    }
}

private struct BoardInlineTextView: View {
    @Binding var item: BoardTextItem
    let isSelected: Bool
    let isEditing: Bool
    let onSelect: (Bool) -> Void
    let onRequestEdit: () -> Void
    let onDelete: () -> Void
    let onEditingEnded: () -> Void
    let showSelectionChrome: Bool

    @FocusState private var isFocused: Bool

    var body: some View {
        ZStack(alignment: .center) {
            if isEditing {
                TextField("Text", text: textBinding)
                    .textFieldStyle(.plain)
                    .font(.system(size: item.fontSize, weight: .bold, design: .rounded))
                    .foregroundStyle(editingForegroundColor)
                    .shadow(color: Color.black.opacity(0.55), radius: 3, x: 0, y: 1)
                    .multilineTextAlignment(.center)
                    .focused($isFocused)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                    .background(textChipBackground)
                    .onAppear {
                        isFocused = true
                    }
                    .onSubmit {
                        finishEditing()
                    }
                    .onChange(of: isFocused) { _, focused in
                        if !focused {
                            finishEditing()
                        }
                    }
            } else {
                Text(displayText)
                    .font(.system(size: item.fontSize, weight: .bold, design: .rounded))
                    .foregroundStyle(displayForegroundColor)
                    .shadow(color: Color.black.opacity(0.72), radius: 4, x: 0, y: 1)
                    .multilineTextAlignment(.center)
                    .lineLimit(1)
                    .padding(.horizontal, compactNodeLabel ? 10 : 8)
                    .padding(.vertical, compactNodeLabel ? 5 : 4)
                    .background(textChipBackground)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
            }
        }
        .frame(width: max(item.width, 48), height: max(item.height, 28), alignment: .center)
        .background(showSelectionChrome ? AnyView(selectionBackground) : AnyView(Color.clear))
        .overlay(showSelectionChrome ? AnyView(selectionBorder) : AnyView(Color.clear))
        .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .onTapGesture {
            onSelect(isAdditiveSelectionPressed)
        }
        .onTapGesture(count: 2) {
            onRequestEdit()
        }
        .zIndex(isSelected ? 5 : 2)
        .contextMenu {
            Button("Edit") {
                onRequestEdit()
            }
            Button("Delete", role: .destructive) {
                onDelete()
            }
        }
    }

    private var isAdditiveSelectionPressed: Bool {
        let flags = NSApp.currentEvent?.modifierFlags ?? []
        return flags.contains(.shift) || flags.contains(.command)
    }

    private var displayText: String {
        item.text.isEmpty ? "Text" : item.text
    }

    private var compactNodeLabel: Bool {
        let trimmed = displayText.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.count <= 3 && item.width <= 90 && item.height <= 42
    }

    private var displayForegroundColor: Color {
        if compactNodeLabel {
            return Color.white.opacity(item.opacity)
        }
        return Color.fromHex(item.colorHex, opacity: item.opacity)
    }

    private var editingForegroundColor: Color {
        if compactNodeLabel {
            return Color.white
        }
        return Color.fromHex(item.colorHex, opacity: item.opacity)
    }

    @ViewBuilder
    private var textChipBackground: some View {
        if compactNodeLabel {
            Capsule(style: .continuous)
                .fill(Color.black.opacity(0.48))
                .overlay(
                    Capsule(style: .continuous)
                        .stroke(Color.white.opacity(0.08), lineWidth: 0.8)
                )
        } else {
            Color.clear
        }
    }

    private var selectionBackground: some View {
        RoundedRectangle(cornerRadius: 10, style: .continuous)
            .fill(isSelected ? Color.white.opacity(0.06) : Color.clear)
    }

    private var selectionBorder: some View {
        RoundedRectangle(cornerRadius: 10, style: .continuous)
            .stroke(isSelected ? Color.studyAccent.opacity(0.95) : Color.clear, lineWidth: 1.2)
    }

    private var textBinding: Binding<String> {
        Binding(
            get: { item.text },
            set: { newValue in
                item.text = newValue
                item.width = estimatedWidth(for: newValue, fontSize: item.fontSize)
                item.height = max(item.fontSize + 12, 28)
                item.updatedAt = .now
            }
        )
    }

    private func estimatedWidth(for text: String, fontSize: Double) -> Double {
        let cleaned = text.isEmpty ? "Text" : text
        let estimate = Double(cleaned.count) * (fontSize * 0.56) + 22
        return min(max(estimate, 70), 360)
    }

    private func finishEditing() {
        item.updatedAt = .now
        onEditingEnded()
    }
}

private struct SelectionOutlineOverlay: View {
    let size: CGSize
    let rotationDegrees: Double
    let enableMoveGesture: Bool
    let onMoveBegan: () -> Void
    let onMoveChanged: (CGSize) -> Void
    let onMoveEnded: () -> Void
    let onScaleBegan: () -> Void
    let onScaleChanged: (Double) -> Void
    let onScaleEnded: () -> Void
    let onRotateBegan: () -> Void
    let onRotateChanged: (Double) -> Void
    let onRotateEnded: () -> Void
    let onCopy: () -> Void
    let onDelete: () -> Void
    let onDoubleClick: (() -> Void)?

    @State private var moveStarted = false

    var body: some View {
        ZStack {
            overlayFrame

            controlBar
                .offset(y: -max(size.height, 36) / 2 - 18)
        }
        .rotationEffect(.degrees(rotationDegrees))
    }

    private var overlayFrame: some View {
        let frameView = RoundedRectangle(cornerRadius: 14, style: .continuous)
            .strokeBorder(
                Color.studyAccent.opacity(0.95),
                style: StrokeStyle(lineWidth: 1.5, dash: [8, 6])
            )
            .frame(width: max(size.width, 36), height: max(size.height, 36))
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.white.opacity(0.001))
            )
            .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .simultaneousGesture(
                TapGesture(count: 2)
                    .onEnded {
                        onDoubleClick?()
                    }
            )

        if enableMoveGesture {
            return AnyView(frameView.gesture(moveGesture))
        } else {
            return AnyView(frameView)
        }
    }

    private var moveGesture: some Gesture {
        DragGesture(minimumDistance: 1)
            .onChanged { value in
                if !moveStarted {
                    moveStarted = true
                    onMoveBegan()
                }
                onMoveChanged(value.translation)
            }
            .onEnded { _ in
                moveStarted = false
                onMoveEnded()
            }
    }

    private var controlBar: some View {
        HStack(spacing: 6) {
            controlButton(systemImage: "minus.magnifyingglass") {
                onScaleBegan()
                onScaleChanged(0.9)
                onScaleEnded()
            }
            controlButton(systemImage: "plus.magnifyingglass") {
                onScaleBegan()
                onScaleChanged(1.1)
                onScaleEnded()
            }
            controlButton(systemImage: "rotate.left") {
                onRotateBegan()
                onRotateChanged(-15)
                onRotateEnded()
            }
            controlButton(systemImage: "rotate.right") {
                onRotateBegan()
                onRotateChanged(15)
                onRotateEnded()
            }
            controlButton(systemImage: "plus.square.on.square", action: onCopy)
            controlButton(systemImage: "trash", action: onDelete)
        }
        .padding(6)
        .background(
            Capsule(style: .continuous)
                .fill(Color.black.opacity(0.72))
        )
        .overlay(
            Capsule(style: .continuous)
                .stroke(Color.white.opacity(0.08), lineWidth: 1)
        )
    }

    private func controlButton(systemImage: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white)
                .frame(width: 26, height: 26)
                .background(Circle().fill(Color.white.opacity(0.06)))
        }
        .buttonStyle(.plain)
    }
}

private struct PassiveSelectionOutlineOverlay: View {
    let size: CGSize
    let rotationDegrees: Double

    var body: some View {
        RoundedRectangle(cornerRadius: 14, style: .continuous)
            .strokeBorder(
                Color.studyAccent.opacity(0.55),
                style: StrokeStyle(lineWidth: 1.0, dash: [6, 5])
            )
            .frame(width: max(size.width, 36), height: max(size.height, 36))
            .rotationEffect(.degrees(rotationDegrees))
            .allowsHitTesting(false)
    }
}

private struct WhiteboardGridBackground: View {
    let lineColor: Color

    var body: some View {
        Canvas { context, size in
            let spacing: CGFloat = 28
            var path = Path()

            stride(from: 0, through: size.width, by: spacing).forEach { x in
                path.move(to: CGPoint(x: x, y: 0))
                path.addLine(to: CGPoint(x: x, y: size.height))
            }

            stride(from: 0, through: size.height, by: spacing).forEach { y in
                path.move(to: CGPoint(x: 0, y: y))
                path.addLine(to: CGPoint(x: size.width, y: y))
            }

            context.stroke(path, with: .color(lineColor), style: StrokeStyle(lineWidth: 0.8))
        }
    }
}

private extension CGRect {
    var center: CGPoint {
        CGPoint(x: midX, y: midY)
    }
}
