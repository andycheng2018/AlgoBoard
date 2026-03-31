import SwiftUI

struct TasksView: View {
    @EnvironmentObject private var store: AppStore
    @State private var newTask = ""

    private var activeTasks: [TodoItem] {
        store.tasks.filter { !$0.isCompleted }
    }

    private var completedTasks: [TodoItem] {
        store.tasks.filter(\.isCompleted)
    }

    var body: some View {
        ZStack {
            StudyBackground()

            HStack(alignment: .top, spacing: 20) {
                VStack(spacing: 16) {
                    taskComposer
                    checklistPanel
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)

                quickNotesPanel
                    .frame(width: 360)
            }
            .padding(20)
        }
        .navigationTitle("Notes + Tasks")
    }

    private var taskComposer: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Checklist")
                .font(.headline)

            HStack(spacing: 10) {
                TextField("Add a task…", text: $newTask)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit(addTask)

                Button(action: addTask) {
                    Label("Add", systemImage: "plus.circle.fill")
                }
                .buttonStyle(.borderedProminent)
                .tint(Color.studyAccent)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(22)
        .glassCard()
    }

    private var checklistPanel: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Today")
                    .font(.title3.bold())
                Spacer()
                Text("\(activeTasks.count) open")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(
                        Capsule()
                            .fill(Color.white.opacity(0.05))
                    )
            }

            List {
                if activeTasks.isEmpty {
                    Text("Nothing here yet.")
                        .foregroundStyle(.secondary)
                        .listRowBackground(Color.clear)
                } else {
                    Section {
                        ForEach(activeTasks) { item in
                            TaskEditorRow(item: item)
                        }
                    }
                }

                if !completedTasks.isEmpty {
                    Section("Completed") {
                        ForEach(completedTasks) { item in
                            TaskEditorRow(item: item)
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .listStyle(.inset)
        }
        .padding(20)
        .glassCard()
    }

    private var quickNotesPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Quick notes")
                    .font(.headline)
                Spacer()
                Text("Auto-saved")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Text("Use this like a scratch note beside your canvas while working through algorithms, designs, or homework.")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            TextEditor(
                text: Binding(
                    get: { store.quickNote },
                    set: { store.updateQuickNote($0) }
                )
            )
            .font(.system(size: 15, weight: .regular, design: .rounded))
            .scrollContentBackground(.hidden)
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Color.black.opacity(0.20))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(Color.white.opacity(0.06), lineWidth: 1)
            )
        }
        .padding(20)
        .glassCard()
    }

    private func addTask() {
        let trimmed = newTask.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        store.addTask(trimmed)
        newTask = ""
    }
}

private struct TaskEditorRow: View {
    @EnvironmentObject private var store: AppStore
    let item: TodoItem

    var body: some View {
        HStack(spacing: 12) {
            Button {
                store.toggleTask(item.id)
            } label: {
                Image(systemName: item.isCompleted ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(item.isCompleted ? Color.green : Color.studyAccent)
            }
            .buttonStyle(.plain)

            TextField(
                "Task",
                text: Binding(
                    get: { item.text },
                    set: { store.updateTaskText(item.id, text: $0) }
                )
            )
            .textFieldStyle(.plain)
            .font(.body)
            .strikethrough(item.isCompleted)
            .foregroundStyle(item.isCompleted ? .secondary : .primary)

            Spacer()

            Button(role: .destructive) {
                store.deleteTask(item.id)
            } label: {
                Image(systemName: "trash")
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
        }
        .padding(.vertical, 6)
    }
}
