import Foundation
import SwiftData

/// The pipeline states for the voice dictation flow
enum PipelineState: Equatable {
    case idle
    case recording
    case transcribing
    case enhancing
    case injecting
    case error(String)

    var displayText: String {
        switch self {
        case .idle: "Ready"
        case .recording: "Recording..."
        case .transcribing: "Transcribing..."
        case .enhancing: "Enhancing..."
        case .injecting: "Injecting..."
        case .error(let msg): "Error: \(msg)"
        }
    }

    var isProcessing: Bool {
        switch self {
        case .transcribing, .enhancing, .injecting: true
        default: false
        }
    }
}

/// Central state machine coordinating the entire dictation pipeline.
/// Equivalent to VoiceInk's WhisperState — the single source of truth.
@Observable
@MainActor
final class AppState {
    // MARK: - Pipeline State
    var pipelineState: PipelineState = .idle
    var audioLevel: Float = 0
    var audioLevels: [Float] = Array(repeating: 0, count: Constants.waveformBarCount)

    // MARK: - Services
    let audioRecorder = AudioRecorder()
    let transcriptionService = TranscriptionService()
    let ollamaService = OllamaService()

    // MARK: - Settings
    let settings = AppSettings.shared

    // MARK: - Context captured before recording
    private var capturedContext: AppContext?
    private var levelWriteIndex = 0
    private var ollamaReachable: Bool?

    // MARK: - SwiftData
    var modelContext: ModelContext?

    // MARK: - Lifecycle

    func setup() async {
        await transcriptionService.loadModel(name: settings.whisperModel)
    }

    // MARK: - Recording Flow

    func startRecording() {
        guard pipelineState == .idle else { return }

        // Capture context BEFORE overlay appears (which might change focus)
        if settings.contextAwarenessEnabled {
            capturedContext = AccessibilityService.captureContext()
        } else {
            capturedContext = nil
        }

        // Reset waveform buffer
        levelWriteIndex = 0
        audioLevels = Array(repeating: 0, count: Constants.waveformBarCount)

        pipelineState = .recording

        // Push audio levels directly into the waveform buffer on MainActor
        audioRecorder.onLevelUpdate = { [weak self] level in
            Task { @MainActor in
                guard let self else { return }
                self.audioLevel = level
                self.audioLevels[self.levelWriteIndex] = level
                self.levelWriteIndex = (self.levelWriteIndex + 1) % Constants.waveformBarCount
            }
        }

        // Pre-check Ollama while recording (runs in parallel with speech)
        if settings.enhancementEnabled {
            Task {
                ollamaReachable = await ollamaService.isHealthy(settings: settings)
            }
        }

        do {
            try audioRecorder.startRecording()
        } catch {
            pipelineState = .error("Failed to start recording: \(error.localizedDescription)")
        }
    }

    func stopRecordingAndProcess() {
        guard pipelineState == .recording else { return }

        let samples = audioRecorder.stopRecording()

        guard !samples.isEmpty else {
            pipelineState = .idle
            return
        }

        Task {
            await processRecording(samples: samples)
        }
    }

    // MARK: - Processing Pipeline

    private func processRecording(samples: [Float]) async {
        // Step 1: Transcribe
        pipelineState = .transcribing
        let rawText: String
        do {
            rawText = try await transcriptionService.transcribe(samples: samples)
        } catch {
            pipelineState = .error("Transcription failed: \(error.localizedDescription)")
            resetAfterDelay()
            return
        }

        guard !rawText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            pipelineState = .idle
            return
        }

        // Step 2: Apply dictionary replacements
        let processedText = applyDictionary(to: rawText)

        // Step 3: Detect command mode
        let isCommandMode = detectCommandMode(text: processedText)

        // Step 4: Enhance with Ollama (if enabled and reachable)
        var finalText = processedText
        if settings.enhancementEnabled && ollamaReachable != false {
            pipelineState = .enhancing
            do {
                if isCommandMode, let context = capturedContext, let selectedText = context.selectedText, !selectedText.isEmpty {
                    // Command mode: apply spoken command to selected text
                    finalText = try await ollamaService.enhanceCommand(
                        command: processedText,
                        selectedText: selectedText,
                        settings: settings
                    )
                } else {
                    // Normal mode: clean up transcription
                    let contextPrompt = ContextProvider.buildContextPrompt(from: capturedContext)
                    finalText = try await ollamaService.enhanceTranscription(
                        text: processedText,
                        contextPrompt: contextPrompt,
                        dictionaryTerms: loadDictionaryTerms(),
                        settings: settings
                    )
                }
            } catch {
                // Graceful degradation: use raw text if Ollama fails
                print("Ollama enhancement failed, using raw transcription: \(error)")
                finalText = processedText
            }
        }

        // Step 5: Inject text
        pipelineState = .injecting
        await TextInjector.inject(text: finalText)

        // Step 6: Save to history
        saveToHistory(
            rawText: rawText,
            enhancedText: finalText,
            appName: capturedContext?.appName,
            isCommandMode: isCommandMode,
            duration: audioRecorder.lastRecordingDuration
        )

        // Done
        pipelineState = .idle
        capturedContext = nil
    }

    // MARK: - Dictionary

    private func applyDictionary(to text: String) -> String {
        guard let context = modelContext else { return text }
        let descriptor = FetchDescriptor<DictionaryEntry>(
            predicate: #Predicate { $0.isEnabled }
        )
        guard let entries = try? context.fetch(descriptor) else { return text }

        var result = text
        for entry in entries {
            result = result.replacingOccurrences(
                of: entry.original,
                with: entry.replacement,
                options: [.caseInsensitive]
            )
        }
        return result
    }

    private func loadDictionaryTerms() -> [(String, String)] {
        guard let context = modelContext else { return [] }
        let descriptor = FetchDescriptor<DictionaryEntry>(
            predicate: #Predicate { $0.isEnabled }
        )
        guard let entries = try? context.fetch(descriptor) else { return [] }
        return entries.map { ($0.original, $0.replacement) }
    }

    // MARK: - Command Mode Detection

    private func detectCommandMode(text: String) -> Bool {
        guard let context = capturedContext,
              let selectedText = context.selectedText,
              !selectedText.isEmpty else {
            return false
        }

        let lowered = text.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        return Constants.commandVerbs.contains { lowered.hasPrefix($0) }
    }

    // MARK: - History

    private func saveToHistory(rawText: String, enhancedText: String, appName: String?, isCommandMode: Bool, duration: TimeInterval) {
        guard let context = modelContext else { return }
        let record = TranscriptionRecord(
            rawText: rawText,
            enhancedText: enhancedText,
            appName: appName,
            duration: duration,
            isCommandMode: isCommandMode
        )
        context.insert(record)
        try? context.save()
    }

    // MARK: - Helpers

    private func resetAfterDelay() {
        Task {
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            pipelineState = .idle
        }
    }
}
