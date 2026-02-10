import Foundation
import SwiftData

/// SwiftData model for storing transcription history.
/// Each record represents one dictation session.
@Model
final class TranscriptionRecord {
    var timestamp: Date
    var rawText: String
    var enhancedText: String
    var appName: String?
    var duration: TimeInterval
    var isCommandMode: Bool

    init(
        rawText: String,
        enhancedText: String,
        appName: String? = nil,
        duration: TimeInterval = 0,
        isCommandMode: Bool = false
    ) {
        self.timestamp = Date()
        self.rawText = rawText
        self.enhancedText = enhancedText
        self.appName = appName
        self.duration = duration
        self.isCommandMode = isCommandMode
    }
}
