import AppKit

/// Helpers for saving and restoring the full clipboard state.
/// The clipboard (NSPasteboard) can contain multiple items with multiple types
/// (text, images, RTF, etc.). We must preserve ALL of it during the paste dance.
enum ClipboardManager {
    /// Snapshot of the entire clipboard state
    struct ClipboardSnapshot {
        let items: [[NSPasteboard.PasteboardType: Data]]
    }

    /// Save all current clipboard items (not just text — images, RTF, files, etc.)
    static func save() -> ClipboardSnapshot {
        let pasteboard = NSPasteboard.general
        var items: [[NSPasteboard.PasteboardType: Data]] = []

        for item in pasteboard.pasteboardItems ?? [] {
            var typeData: [NSPasteboard.PasteboardType: Data] = [:]
            for type in item.types {
                if let data = item.data(forType: type) {
                    typeData[type] = data
                }
            }
            if !typeData.isEmpty {
                items.append(typeData)
            }
        }

        return ClipboardSnapshot(items: items)
    }

    /// Restore clipboard from a snapshot
    static func restore(_ snapshot: ClipboardSnapshot) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()

        for itemData in snapshot.items {
            let item = NSPasteboardItem()
            for (type, data) in itemData {
                item.setData(data, forType: type)
            }
            pasteboard.writeObjects([item])
        }
    }

    /// Write plain text to clipboard
    static func writeText(_ text: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
    }
}
