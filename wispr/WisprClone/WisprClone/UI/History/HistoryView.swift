import SwiftUI
import SwiftData

struct HistoryView: View {
    @Query(sort: \TranscriptionRecord.timestamp, order: .reverse)
    private var records: [TranscriptionRecord]

    @Environment(\.modelContext) private var modelContext
    @State private var searchText = ""

    private var filteredRecords: [TranscriptionRecord] {
        if searchText.isEmpty { return records }
        return records.filter {
            $0.enhancedText.localizedCaseInsensitiveContains(searchText) ||
            $0.rawText.localizedCaseInsensitiveContains(searchText) ||
            ($0.appName?.localizedCaseInsensitiveContains(searchText) ?? false)
        }
    }

    var body: some View {
        VStack {
            // Search bar
            TextField("Search transcriptions...", text: $searchText)
                .textFieldStyle(.roundedBorder)
                .padding(.horizontal)
                .padding(.top, 8)

            if filteredRecords.isEmpty {
                ContentUnavailableView(
                    searchText.isEmpty ? "No History" : "No Results",
                    systemImage: searchText.isEmpty ? "clock" : "magnifyingglass",
                    description: Text(searchText.isEmpty ? "Your transcriptions will appear here." : "Try a different search.")
                )
            } else {
                List {
                    ForEach(filteredRecords) { record in
                        HistoryRowView(record: record)
                    }
                    .onDelete(perform: deleteRecords)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func deleteRecords(at offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(filteredRecords[index])
        }
        try? modelContext.save()
    }
}

struct HistoryRowView: View {
    let record: TranscriptionRecord

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                if record.isCommandMode {
                    Text("CMD")
                        .font(.caption2.bold())
                        .padding(.horizontal, 4)
                        .padding(.vertical, 1)
                        .background(.blue.opacity(0.2))
                        .foregroundStyle(.blue)
                        .clipShape(RoundedRectangle(cornerRadius: 3))
                }

                if let appName = record.appName {
                    Text(appName)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Text(record.timestamp, style: .relative)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }

            Text(record.enhancedText)
                .font(.body)
                .lineLimit(3)

            if record.rawText != record.enhancedText {
                Text("Raw: \(record.rawText)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            HStack {
                Text(String(format: "%.1fs", record.duration))
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.vertical, 4)
    }
}
