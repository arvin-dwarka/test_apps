import Foundation

enum Constants {
    static let appName = "WisprClone"

    // MARK: - Ollama
    static let defaultOllamaURL = "http://localhost:11434"
    static let defaultOllamaModel = "llama3.2"
    static let ollamaCompletionsPath = "/v1/chat/completions"
    static let ollamaHealthPath = "/"
    static let ollamaModelsPath = "/api/tags"

    // MARK: - WhisperKit
    static let defaultWhisperModel = "base"
    static let whisperLanguage = "en"

    // MARK: - Audio
    static let targetSampleRate: Double = 16_000
    static let targetChannels: UInt32 = 1

    // MARK: - Text Injection
    static let clipboardWriteDelay: UInt64 = 20_000_000    // 20ms in nanoseconds
    static let pasteExecutionDelay: UInt64 = 50_000_000    // 50ms in nanoseconds
    static let clipboardRestoreDelay: UInt64 = 50_000_000  // 50ms in nanoseconds

    // MARK: - Overlay
    static let overlayWidth: CGFloat = 200
    static let overlayHeight: CGFloat = 50
    static let waveformBarCount = 20
    static let waveformUpdateInterval: TimeInterval = 1.0 / 60.0 // 60fps

    // MARK: - Command Mode
    static let commandVerbs = [
        "make", "translate", "fix", "rewrite", "summarize",
        "explain", "simplify", "expand", "shorten", "format",
        "convert", "change", "edit", "improve", "rephrase",
        "correct", "capitalize", "lowercase", "uppercase"
    ]
}
