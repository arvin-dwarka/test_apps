import Foundation
import SwiftData
import UIKit

/// The pipeline states for the voice dictation flow.
/// iOS variant: no "injecting" state (user copies manually).
enum PipelineState: Equatable {
    case idle
    case recording
    case transcribing
    case enhancing
    case error(String)

    var displayText: String {
        switch self {
        case .idle: "Ready"
        case .recording: "Recording..."
        case .transcribing: "Transcribing..."
        case .enhancing: "Enhancing..."
        case .error(let msg): "Error: \(msg)"
        }
    }

    var isProcessing: Bool {
        switch self {
        case .transcribing, .enhancing: true
        default: false
        }
    }
}

/// Central state machine coordinating the entire dictation pipeline.
/// iOS variant: no context awareness, no text injection, uses Apple Foundation Models.
@Observable
@MainActor
final class AppState {
    // MARK: - Pipeline State
    var pipelineState: PipelineState = .idle
    var audioLevel: Float = 0
    var audioLevels: [Float] = Array(repeating: 0, count: Constants.waveformBarCount)

    // MARK: - Results
    var lastResult: String?
    var lastRawText: String?

    // MARK: - Services
    let audioRecorder = AudioRecorder()
    let transcriptionService = TranscriptionService()
    let enhancementService = EnhancementService()

    // MARK: - Settings
    let settings = AppSettings.shared

    // MARK: - State
    private var levelWriteIndex = 0
    var currentModelName: String?
    var enhancementAvailable = false

    // MARK: - SwiftData
    var modelContext: ModelContext?

    // MARK: - Lifecycle

    func setup() async {
        await transcriptionService.loadModel(name: settings.whisperModel)
        currentModelName = await transcriptionService.currentModelName
        await enhancementService.checkAvailability()
        enhancementAvailable = await enhancementService.isAvailable
    }

    func reloadModel() async {
        currentModelName = nil
        await transcriptionService.loadModel(name: settings.whisperModel)
        currentModelName = await transcriptionService.currentModelName
    }

    // MARK: - Recording Flow

    func startRecording() {
        guard pipelineState == .idle else { return }

        // Reset waveform buffer
        levelWriteIndex = 0
        audioLevels = Array(repeating: 0, count: Constants.waveformBarCount)

        pipelineState = .recording

        // Push audio levels into the waveform buffer on MainActor
        audioRecorder.onLevelUpdate = { [weak self] level in
            Task { @MainActor in
                guard let self else { return }
                self.audioLevel = level
                self.audioLevels[self.levelWriteIndex] = level
                self.levelWriteIndex = (self.levelWriteIndex + 1) % Constants.waveformBarCount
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

        // Show raw text immediately
        lastRawText = rawText
        lastResult = processedText

        // Step 3: Enhance with Apple Foundation Models (if enabled and available)
        var finalText = processedText
        if settings.enhancementEnabled && enhancementAvailable {
            pipelineState = .enhancing
            do {
                finalText = try await enhancementService.enhance(
                    text: processedText,
                    dictionaryTerms: loadDictionaryTerms()
                )
            } catch {
                // Graceful degradation: use raw text if enhancement fails
                print("Enhancement failed, using raw transcription: \(error)")
                finalText = processedText
            }
        }

        // Update result
        lastResult = finalText

        // Step 4: Save to history
        saveToHistory(
            rawText: rawText,
            enhancedText: finalText,
            duration: audioRecorder.lastRecordingDuration
        )

        // Done
        pipelineState = .idle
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

    // MARK: - History

    private func saveToHistory(rawText: String, enhancedText: String, duration: TimeInterval) {
        guard let context = modelContext else { return }
        let record = TranscriptionRecord(
            rawText: rawText,
            enhancedText: enhancedText,
            duration: duration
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
