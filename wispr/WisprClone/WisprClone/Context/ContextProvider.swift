import Foundation

/// Builds context-aware LLM prompts from captured app context.
/// Determines formatting style based on the active app (email → formal, Slack → casual, etc.)
enum ContextProvider {
    /// Build a context string to inject into the LLM system prompt.
    /// Returns nil if no useful context is available.
    static func buildContextPrompt(from context: AppContext?) -> String? {
        guard let context else { return nil }

        return EnhancementPrompts.contextHint(
            appName: context.appName,
            bundleID: context.bundleIdentifier,
            elementRole: context.elementRole
        )
    }
}
