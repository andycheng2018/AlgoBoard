import SwiftUI

struct WhiteboardListView: View {
    @EnvironmentObject private var store: AppStore
    @State private var selectedBoardID: UUID?

    var body: some View {
        NavigationSplitView {
            ZStack {
                StudyBackground()

                VStack(alignment: .leading, spacing: 18) {
                    headerCard

                    if store.whiteboards.isEmpty {
                        emptyState
                    } else {
                        List(selection: $selectedBoardID) {
                            ForEach(store.whiteboards) { board in
                                WhiteboardRow(board: board)
                                    .tag(board.id)
                                    .listRowBackground(Color.white.opacity(0.03))
                                    .contextMenu {
                                        Button(role: .destructive) {
                                            if selectedBoardID == board.id {
                                                selectedBoardID = nil
                                            }
                                            store.deleteWhiteboard(id: board.id)
                                        } label: {
                                            Label("Delete", systemImage: "trash")
                                        }
                                    }
                            }
                        }
                        .scrollContentBackground(.hidden)
                        .listStyle(.sidebar)
                        .glassCard()
                    }
                }
                .padding(20)
            }
            .navigationSplitViewColumnWidth(min: 300, ideal: 340)
        } detail: {
            if let selectedBoardID {
                WhiteboardDetailView(boardID: selectedBoardID)
            } else if let first = store.whiteboards.first {
                WhiteboardDetailView(boardID: first.id)
                    .onAppear {
                        if selectedBoardID == nil {
                            selectedBoardID = first.id
                        }
                    }
            } else {
                emptyDetail
            }
        }
        .toolbar {
            ToolbarItem {
                Button {
                    createBoard()
                } label: {
                    Label("New Canvas", systemImage: "plus")
                }
                .keyboardShortcut("n", modifiers: .command)
            }
        }
    }

    private var headerCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("AlgoBoard")
                .font(.system(size: 30, weight: .bold, design: .rounded))

            Text("A local-only CS whiteboard, focus timer, and notes workspace for problem solving, diagrams, and interview prep.")
                .foregroundStyle(.secondary)

            HStack(spacing: 12) {
                statPill(title: "Boards", value: "\(store.whiteboards.count)")
                statPill(title: "Saved", value: "Local")
            }

            Button {
                createBoard()
            } label: {
                Label("Create canvas", systemImage: "plus.circle.fill")
                    .font(.headline)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 12)
                    .background(
                        Capsule()
                            .fill(Color.studyAccent)
                    )
                    .foregroundStyle(.white)
            }
            .buttonStyle(.plain)
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(22)
        .glassCard()
    }

    private func createBoard() {
        let board = store.createWhiteboard()
        selectedBoardID = board.id
    }

    private func statPill(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.headline)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(
            Capsule()
                .fill(Color.white.opacity(0.06))
        )
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "square.and.pencil")
                .font(.system(size: 44))
                .foregroundStyle(Color.studyAccent)

            Text("No whiteboards yet")
                .font(.title3.weight(.semibold))

            Text("Create your first canvas for algorithms, system design sketches, typed labels, or quick interview notes.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(28)
        .glassCard()
    }

    private var emptyDetail: some View {
        ZStack {
            StudyBackground()

            VStack(spacing: 16) {
                Image(systemName: "scribble.variable")
                    .font(.system(size: 54))
                    .foregroundStyle(Color.studyAccent)

                Text("Select a board")
                    .font(.title2.weight(.semibold))

                Text("Or create a new canvas from the sidebar.")
                    .foregroundStyle(.secondary)
            }
            .padding(32)
            .glassCard()
            .padding(36)
        }
    }
}

private struct WhiteboardRow: View {
    let board: Whiteboard

    var body: some View {
        HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 16)
                .fill(
                    LinearGradient(
                        colors: [Color.studyAccent.opacity(0.95), Color.studyPink.opacity(0.85)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: 54, height: 54)
                .overlay {
                    Image(systemName: iconName)
                        .foregroundStyle(.white)
                        .font(.title3.weight(.semibold))
                }

            VStack(alignment: .leading, spacing: 5) {
                Text(board.title)
                    .font(.headline)
                    .lineLimit(1)

                Text("Updated \(board.updatedAt.relativeDescription)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Text("\(board.strokes.count + board.textItems.count)")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(
                    Capsule()
                        .fill(Color.white.opacity(0.05))
                )
        }
        .padding(.vertical, 6)
    }

    private var iconName: String {
        if !board.textItems.isEmpty {
            return "text.cursor"
        }
        guard let lastKind = board.strokes.last?.kind else { return "pencil.line" }
        switch lastKind {
        case .freehand: return "pencil.line"
        case .line: return "line.diagonal"
        case .arrow: return "arrow.up.right"
        case .rectangle: return "rectangle"
        case .ellipse: return "circle"
        }
    }
}
