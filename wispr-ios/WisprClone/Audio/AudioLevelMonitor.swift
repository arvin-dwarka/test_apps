import Foundation

/// Maintains a circular buffer of recent audio levels for waveform visualization.
/// Updated by AudioRecorder's onLevelUpdate callback.
@Observable
final class AudioLevelMonitor {
    private(set) var levels: [Float]
    private let capacity: Int
    private var writeIndex = 0

    init(capacity: Int = Constants.waveformBarCount) {
        self.capacity = capacity
        self.levels = Array(repeating: 0, count: capacity)
    }

    func push(_ level: Float) {
        levels[writeIndex] = level
        writeIndex = (writeIndex + 1) % capacity
    }

    func reset() {
        levels = Array(repeating: 0, count: capacity)
        writeIndex = 0
    }

    /// Returns levels in order from oldest to newest (for left-to-right display)
    var orderedLevels: [Float] {
        let tail = Array(levels[writeIndex...])
        let head = Array(levels[..<writeIndex])
        return tail + head
    }
}
