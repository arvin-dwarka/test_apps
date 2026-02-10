import Foundation

/// System prompts for Ollama LLM text processing.
/// Covers: text cleanup, command mode, and context-aware formatting.
enum EnhancementPrompts {
    // MARK: - Text Cleanup (Normal Mode)

    static func cleanupSystemPrompt(contextPrompt: String?, dictionaryTerms: [(String, String)]) -> String {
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

        if let contextPrompt, !contextPrompt.isEmpty {
            prompt += "\n\n\(contextPrompt)"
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

    // MARK: - Context Formatting Hints

    static func contextHint(appName: String?, bundleID: String?, elementRole: String?) -> String? {
        guard let bundleID else { return nil }

        var hint = "Context: the user is dictating into "

        // Detect app category from bundle ID
        if bundleID.contains("mail") || bundleID.contains("Mail") {
            hint += "an email client. Use professional, formal formatting. Start with appropriate greeting if it seems like a new email."
        } else if bundleID.contains("slack") || bundleID.contains("discord") || bundleID.contains("telegram") || bundleID.contains("messages") {
            hint += "a messaging app. Keep it casual and conversational. No need for formal greetings."
        } else if bundleID.contains("xcode") || bundleID.contains("vscode") || bundleID.contains("terminal") || bundleID.contains("iterm") {
            hint += "a code editor/terminal. Preserve technical terms exactly. Do not 'correct' variable names or code terms."
        } else if bundleID.contains("notion") || bundleID.contains("docs") || bundleID.contains("pages") {
            hint += "a document editor. Use proper paragraph formatting."
        } else if let appName {
            hint += "\(appName). Format appropriately for this context."
        } else {
            return nil
        }

        if let elementRole {
            if elementRole == "AXTextField" {
                hint += " The focused field is a single-line text field — keep the output brief and on one line."
            } else if elementRole == "AXTextArea" {
                hint += " The focused field is a multi-line text area."
            }
        }

        return hint
    }
}
