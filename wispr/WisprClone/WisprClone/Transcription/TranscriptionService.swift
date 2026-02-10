import Foundation
import WhisperKit

/// Wraps WhisperKit for on-device speech-to-text using CoreML.
/// Downloads and caches Whisper model weights from HuggingFace on first use.
actor TranscriptionService {
    // MARK: - State
    private var whisperKit: WhisperKit?
    private(set) var isModelLoaded = false
    private(set) var currentModelName: String?
    private(set) var availableModels: [String] = []

    // MARK: - Model Management

    /// Load a WhisperKit model by name (e.g., "base", "small", "distil-large-v3").
    /// Downloads weights on first use, then caches locally.
    func loadModel(name: String) async {
        do {
            availableModels = try await WhisperKit.fetchAvailableModels()

            whisperKit = try await WhisperKit(
                model: name,
                verbose: false,
                prewarm: true
            )

            isModelLoaded = true
            currentModelName = name
            print("WhisperKit model '\(name)' loaded successfully")
        } catch {
            print("Failed to load WhisperKit model '\(name)': \(error)")
            isModelLoaded = false
        }
    }

    func fetchAvailableModels() async -> [String] {
        do {
            availableModels = try await WhisperKit.fetchAvailableModels()
            return availableModels
        } catch {
            print("Failed to fetch models: \(error)")
            return []
        }
    }

    // MARK: - Transcription

    /// Transcribe raw Float32 audio samples (16kHz mono) to text.
    func transcribe(samples: [Float]) async throws -> String {
        guard let whisperKit, isModelLoaded else {
            throw TranscriptionError.modelNotLoaded
        }

        guard !samples.isEmpty else {
            throw TranscriptionError.emptyAudio
        }

        // Configure decoding options (parameter order matches WhisperKit's init)
        let options = DecodingOptions(
            verbose: false,
            task: .transcribe,
            language: Constants.whisperLanguage,
            temperature: 0.0,
            temperatureFallbackCount: 3,
            withoutTimestamps: true,
            suppressBlank: true
        )

        // Transcribe audio samples
        let results = try await whisperKit.transcribe(
            audioArray: samples,
            decodeOptions: options
        )

        // Combine all result texts
        let text = results
            .map(\.text)
            .joined(separator: " ")
            .trimmingCharacters(in: CharacterSet.whitespacesAndNewlines)

        return text
    }
}

enum TranscriptionError: Error, LocalizedError {
    case modelNotLoaded
    case emptyAudio

    var errorDescription: String? {
        switch self {
        case .modelNotLoaded: "Whisper model is not loaded"
        case .emptyAudio: "No audio samples to transcribe"
        }
    }
}
