import SwiftUI

/// The SwiftUI content hosted inside the OverlayPanel.
/// Shows a capsule with state indicator and waveform visualization.
struct OverlayView: View {
    let appState: AppState

    var body: some View {
        HStack(spacing: 8) {
            // State indicator dot
            Circle()
                .fill(indicatorColor)
                .frame(width: 8, height: 8)

            if appState.pipelineState == .recording {
                // Waveform during recording — reads directly from AppState buffer
                WaveformView(
                    levels: appState.audioLevels,
                    barCount: Constants.waveformBarCount
                )
            } else if appState.pipelineState != .idle {
                // Status text during processing
                Text(appState.pipelineState.displayText)
                    .font(.caption)
                    .foregroundStyle(.white)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(
            Capsule()
                .fill(.black.opacity(0.85))
                .shadow(color: .black.opacity(0.3), radius: 10, y: 5)
        )
    }

    private var indicatorColor: Color {
        switch appState.pipelineState {
        case .recording: .red
        case .transcribing, .enhancing: .orange
        case .injecting: .green
        default: .gray
        }
    }
}
