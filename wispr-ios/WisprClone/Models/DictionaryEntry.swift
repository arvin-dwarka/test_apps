import Foundation
import SwiftData

/// SwiftData model for personal dictionary entries.
/// Maps commonly misrecognized words/phrases to their correct forms.
/// Example: "whisper kit" → "WhisperKit"
@Model
final class DictionaryEntry {
    var original: String
    var replacement: String
    var isEnabled: Bool

    init(original: String, replacement: String, isEnabled: Bool = true) {
        self.original = original
        self.replacement = replacement
        self.isEnabled = isEnabled
    }
}
