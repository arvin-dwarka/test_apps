import Foundation

enum Constants {
    static let appName = "WisprClone"

    // MARK: - WhisperKit
    static let defaultWhisperModel = "tiny.en"
    static let whisperLanguage = "en"

    // MARK: - Audio
    static let targetSampleRate: Double = 16_000
    static let targetChannels: UInt32 = 1

    // MARK: - Waveform
    static let waveformBarCount = 30
    static let waveformUpdateInterval: TimeInterval = 1.0 / 60.0 // 60fps

    // MARK: - Command Mode
    static let commandVerbs = [
        "make", "translate", "fix", "rewrite", "summarize",
        "explain", "simplify", "expand", "shorten", "format",
        "convert", "change", "edit", "improve", "rephrase",
        "correct", "capitalize", "lowercase", "uppercase"
    ]
}
