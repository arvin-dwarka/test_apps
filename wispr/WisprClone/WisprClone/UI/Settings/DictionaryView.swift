import SwiftUI
import SwiftData

struct DictionaryView: View {
    @Query(sort: \DictionaryEntry.original)
    private var entries: [DictionaryEntry]

    @Environment(\.modelContext) private var modelContext

    @State private var newOriginal = ""
    @State private var newReplacement = ""

    var body: some View {
        VStack(spacing: 0) {
            // Add new entry form
            HStack {
                TextField("Misrecognized word", text: $newOriginal)
                    .textFieldStyle(.roundedBorder)

                Image(systemName: "arrow.right")
                    .foregroundStyle(.secondary)

                TextField("Correct form", text: $newReplacement)
                    .textFieldStyle(.roundedBorder)

                Button("Add") {
                    addEntry()
                }
                .disabled(newOriginal.isEmpty || newReplacement.isEmpty)
            }
            .padding()

            Divider()

            if entries.isEmpty {
                ContentUnavailableView(
                    "No Dictionary Entries",
                    systemImage: "character.book.closed",
                    description: Text("Add words that speech recognition frequently gets wrong.\nExample: \"whisper kit\" → \"WhisperKit\"")
                )
            } else {
                List {
                    ForEach(entries) { entry in
                        DictionaryRowView(entry: entry)
                    }
                    .onDelete(perform: deleteEntries)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func addEntry() {
        let entry = DictionaryEntry(
            original: newOriginal.trimmingCharacters(in: .whitespaces),
            replacement: newReplacement.trimmingCharacters(in: .whitespaces)
        )
        modelContext.insert(entry)
        try? modelContext.save()
        newOriginal = ""
        newReplacement = ""
    }

    private func deleteEntries(at offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(entries[index])
        }
        try? modelContext.save()
    }
}

struct DictionaryRowView: View {
    @Bindable var entry: DictionaryEntry

    var body: some View {
        HStack {
            Toggle("", isOn: $entry.isEnabled)
                .labelsHidden()
                .toggleStyle(.checkbox)

            Text(entry.original)
                .foregroundStyle(entry.isEnabled ? .primary : .secondary)

            Image(systemName: "arrow.right")
                .foregroundStyle(.secondary)
                .font(.caption)

            Text(entry.replacement)
                .bold()
                .foregroundStyle(entry.isEnabled ? .primary : .secondary)

            Spacer()
        }
    }
}
