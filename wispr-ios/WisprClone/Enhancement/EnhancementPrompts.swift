import Foundation

/// System prompts for Apple Foundation Models text processing.
/// Simplified for iOS — no app-context hints.
enum EnhancementPrompts {
    // MARK: - Text Cleanup (Normal Mode)

    static func cleanupSystemPrompt(dictionaryTerms: [(String, String)]) -> String {
        var prompt = """
        You are a text cleanup assistant for voice dictation. Your job is to clean up transcribed speech into well-written text.

        Rules:
        - Remove filler words: um, uh, like, you know, so, basically, actually, I mean, right
        - Fix grammar and punctuation
        - Preserve the EXACT meaning — do not add, remove, or change any substantive content
        - Maintain the speaker's voice and style
        - Output ONLY the cleaned text — no explanations, quotes, or prefixes
        - If the input is already clean, return it unchanged
        """

        if !dictionaryTerms.isEmpty {
            prompt += "\n\nPersonal dictionary (use these correct forms):\n"
            for (original, replacement) in dictionaryTerms {
                prompt += "- \"\(original)\" → \"\(replacement)\"\n"
            }
        }

        return prompt
    }

    // MARK: - Command Mode

    static func commandSystemPrompt() -> String {
        """
        You are a text transformation assistant. The user will give you a command and some text. \
        Apply the command to the text and output ONLY the modified text.

        Rules:
        - Apply the command exactly as instructed
        - Output ONLY the modified text — no explanations, quotes, or prefixes
        - Preserve formatting (paragraphs, lists) unless the command explicitly asks to change it
        - If the command is unclear, make a reasonable interpretation
        """
    }

    static func commandUserPrompt(command: String, selectedText: String) -> String {
        """
        Command: \(command)

        Text to modify:
        \(selectedText)
        """
    }
}
