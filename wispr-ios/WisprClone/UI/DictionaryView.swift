import SwiftUI
import SwiftData

struct DictionaryView: View {
    @Query(sort: \DictionaryEntry.original)
    private var entries: [DictionaryEntry]

    @Environment(\.modelContext) private var modelContext

    @State private var newOriginal = ""
    @State private var newReplacement = ""

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Add new entry form
                HStack {
                    TextField("Misrecognized", text: $newOriginal)
                        .textFieldStyle(.roundedBorder)
                        .autocorrectionDisabled()

                    Image(systemName: "arrow.right")
                        .foregroundStyle(.secondary)

                    TextField("Correct form", text: $newReplacement)
                        .textFieldStyle(.roundedBorder)
                        .autocorrectionDisabled()

                    Button {
                        addEntry()
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.title2)
                    }
                    .disabled(newOriginal.isEmpty || newReplacement.isEmpty)
                }
                .padding()

                Divider()

                if entries.isEmpty {
                    ContentUnavailableView(
                        "No Dictionary Entries",
                        systemImage: "character.book.closed",
                        description: Text("Add words that speech recognition frequently gets wrong.")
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
            .navigationTitle("Dictionary")
        }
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
