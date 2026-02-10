import AVFoundation
import Accelerate

/// Captures microphone audio via AVAudioEngine, converts to 16kHz mono Float32 (WhisperKit's input format).
/// Provides real-time audio level metering for waveform visualization.
/// iOS variant: configures AVAudioSession before recording.
@Observable
final class AudioRecorder {
    // MARK: - Public State
    private(set) var isRecording = false
    private(set) var lastRecordingDuration: TimeInterval = 0

    /// Callback for real-time audio level updates (RMS value 0...1)
    var onLevelUpdate: ((Float) -> Void)?

    // MARK: - Private
    private let audioEngine = AVAudioEngine()
    private var audioSamples: [Float] = []
    private var recordingStartTime: Date?

    /// Converter from mic format → 16kHz mono Float32
    private var audioConverter: AVAudioConverter?

    // MARK: - Recording

    func startRecording() throws {
        guard !isRecording else { return }

        audioSamples.removeAll(keepingCapacity: true)
        recordingStartTime = Date()

        // iOS requires AVAudioSession configuration
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.record, mode: .measurement)
        try session.setPreferredSampleRate(Constants.targetSampleRate)
        try session.setActive(true)

        let inputNode = audioEngine.inputNode
        let inputFormat = inputNode.outputFormat(forBus: 0)

        // Target format: 16kHz, mono, Float32 (what WhisperKit expects)
        guard let targetFormat = AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: Constants.targetSampleRate,
            channels: Constants.targetChannels,
            interleaved: false
        ) else {
            throw AudioRecorderError.formatCreationFailed
        }

        // Create converter for sample rate conversion
        guard let converter = AVAudioConverter(from: inputFormat, to: targetFormat) else {
            throw AudioRecorderError.converterCreationFailed
        }
        self.audioConverter = converter

        // Install tap on input node to receive audio buffers
        inputNode.installTap(onBus: 0, bufferSize: 4096, format: inputFormat) { [weak self] buffer, _ in
            self?.processAudioBuffer(buffer, converter: converter, targetFormat: targetFormat)
        }

        try audioEngine.start()
        isRecording = true
    }

    func stopRecording() -> [Float] {
        guard isRecording else { return [] }

        audioEngine.inputNode.removeTap(onBus: 0)
        audioEngine.stop()

        // Deactivate audio session
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)

        isRecording = false
        lastRecordingDuration = Date().timeIntervalSince(recordingStartTime ?? Date())

        return audioSamples
    }

    // MARK: - Buffer Processing

    private func processAudioBuffer(_ buffer: AVAudioPCMBuffer, converter: AVAudioConverter, targetFormat: AVAudioFormat) {
        // Calculate RMS for audio level metering
        let level = calculateRMS(buffer: buffer)
        onLevelUpdate?(level)

        // Convert to 16kHz mono
        guard let convertedBuffer = convertBuffer(buffer, converter: converter, targetFormat: targetFormat) else {
            return
        }

        // Append samples to accumulator
        guard let channelData = convertedBuffer.floatChannelData else { return }
        let frameCount = Int(convertedBuffer.frameLength)
        let samples = Array(UnsafeBufferPointer(start: channelData[0], count: frameCount))
        audioSamples.append(contentsOf: samples)
    }

    private func convertBuffer(_ buffer: AVAudioPCMBuffer, converter: AVAudioConverter, targetFormat: AVAudioFormat) -> AVAudioPCMBuffer? {
        // Calculate output frame count based on sample rate ratio
        let ratio = targetFormat.sampleRate / buffer.format.sampleRate
        let outputFrameCount = AVAudioFrameCount(Double(buffer.frameLength) * ratio)

        guard let outputBuffer = AVAudioPCMBuffer(pcmFormat: targetFormat, frameCapacity: outputFrameCount) else {
            return nil
        }

        var error: NSError?
        var hasData = true

        converter.convert(to: outputBuffer, error: &error) { _, outStatus in
            if hasData {
                outStatus.pointee = .haveData
                hasData = false
                return buffer
            }
            outStatus.pointee = .noDataNow
            return nil
        }

        if let error {
            print("Audio conversion error: \(error)")
            return nil
        }

        return outputBuffer
    }

    /// Calculate Root Mean Square of audio buffer for level metering.
    /// Uses Accelerate framework (vDSP) for fast vectorized math.
    private func calculateRMS(buffer: AVAudioPCMBuffer) -> Float {
        guard let channelData = buffer.floatChannelData else { return 0 }
        let frameCount = Int(buffer.frameLength)
        guard frameCount > 0 else { return 0 }

        var rms: Float = 0
        vDSP_measqv(channelData[0], 1, &rms, vDSP_Length(frameCount))

        // measqv gives mean square, take sqrt for RMS
        rms = sqrtf(rms)

        // Normalize to 0...1 range (typical speech is 0.01-0.3 RMS)
        return min(rms * 5.0, 1.0)
    }
}

enum AudioRecorderError: Error, LocalizedError {
    case formatCreationFailed
    case converterCreationFailed

    var errorDescription: String? {
        switch self {
        case .formatCreationFailed: "Failed to create target audio format"
        case .converterCreationFailed: "Failed to create audio converter"
        }
    }
}
