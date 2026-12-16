import SwiftData
import SwiftUI

@Model
final class Script {
    var title: String
    var text: String
    var updatedAt: Date

    init(title: String, text: String) {
        self.title = title
        self.text = text
        updatedAt = .now
    }
}

struct ScriptListView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Script.updatedAt, order: .reverse) private var scripts: [Script]

    @State private var recording: Script?
    @State private var editing: Script?
    @State private var isCreating = false
    @State private var isShowingSettings = false

    var body: some View {
        NavigationStack {
            List {
                ForEach(scripts) { script in
                    HStack {
                        Button { recording = script } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(script.title).font(.headline)
                                Text(script.text).font(.subheadline).foregroundStyle(.secondary).lineLimit(2)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        Button { editing = script } label: {
                            Image(systemName: "pencil").frame(width: 44, height: 44)
                        }
                        .buttonStyle(.borderless)
                        .accessibilityLabel("Edit \(script.title)")
                    }
                }
                .onDelete { offsets in
                    offsets.map { scripts[$0] }.forEach(context.delete)
                    try? context.save()
                }
            }
            .overlay {
                if scripts.isEmpty {
                    ContentUnavailableView("No scripts", systemImage: "text.alignleft", description: Text("Tap + to write one."))
                }
            }
            .navigationTitle("Scripts")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Settings", systemImage: "gearshape") { isShowingSettings = true }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("New script", systemImage: "plus") { isCreating = true }
                }
            }
            .sheet(isPresented: $isCreating) { ScriptEditor(script: nil) }
            .sheet(item: $editing) { ScriptEditor(script: $0) }
            .sheet(isPresented: $isShowingSettings) { SettingsView() }
            .fullScreenCover(item: $recording) { RecorderView(script: $0) }
        }
    }
}

struct ScriptEditor: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    let script: Script?
    @State private var title: String
    @State private var text: String

    init(script: Script?) {
        self.script = script
        _title = State(initialValue: script?.title ?? "")
        _text = State(initialValue: script?.text ?? "")
    }

    private var hasChanges: Bool { title != script?.title ?? "" || text != script?.text ?? "" }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                TextField("Title", text: $title)
                    .font(.title2.bold())
                    .padding()
                Divider()
                TextEditor(text: $text)
                    .padding(.horizontal, 12)
                    .accessibilityLabel("Script text")
            }
            .navigationTitle(script == nil ? "New script" : "Edit script")
            .navigationBarTitleDisplayMode(.inline)
            .interactiveDismissDisabled(hasChanges)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                        .disabled(!hasChanges || text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }

    private func save() {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let name = trimmed.isEmpty ? "Untitled" : trimmed
        if let script {
            script.title = name
            script.text = text
            script.updatedAt = .now
        } else {
            context.insert(Script(title: name, text: text))
        }
        try? context.save()
        dismiss()
    }
}
