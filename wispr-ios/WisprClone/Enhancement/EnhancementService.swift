import Foundation
#if canImport(FoundationModels)
import FoundationModels
#endif

/// On-device text enhancement using Apple Foundation Models (Apple Intelligence).
/// Requires iOS 26+ at runtime. Gracefully degrades to raw text on older versions.
actor EnhancementService {
    private(set) var isAvailable = false

    func checkAvailability() {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            isAvailable = SystemLanguageModel.default.availability == .available
        }
        #endif
    }

    /// Enhance transcription by cleaning up filler words, grammar, and punctuation.
    func enhance(text: String, dictionaryTerms: [(String, String)]) async throws -> String {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            guard SystemLanguageModel.default.availability == .available else {
                return text
            }
            let session = LanguageModelSession(
                instructions: EnhancementPrompts.cleanupSystemPrompt(dictionaryTerms: dictionaryTerms)
            )
            let response = try await session.respond(to: text)
            return String(describing: response)
        }
        #endif
        return text
    }

    /// Apply a spoken command to text (command mode).
    func enhanceCommand(command: String, selectedText: String) async throws -> String {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            guard SystemLanguageModel.default.availability == .available else {
                return selectedText
            }
            let session = LanguageModelSession(
                instructions: EnhancementPrompts.commandSystemPrompt()
            )
            let userPrompt = EnhancementPrompts.commandUserPrompt(command: command, selectedText: selectedText)
            let response = try await session.respond(to: userPrompt)
            return String(describing: response)
        }
        #endif
        return selectedText
    }
}
