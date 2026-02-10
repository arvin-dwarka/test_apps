import SwiftUI

/// Main screen: large record button, waveform visualization, result text with copy button.
struct RecordingView: View {
    @Bindable var appState: AppState

    @State private var showCopiedToast = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                Spacer()

                // Status label
                Text(statusText)
                    .font(.headline)
                    .foregroundStyle(statusColor)
                    .animation(.easeInOut, value: appState.pipelineState)

                // Waveform (visible during recording)
                if appState.pipelineState == .recording {
                    WaveformView(
                        levels: appState.audioLevels,
                        barCount: Constants.waveformBarCount,
                        maxBarHeight: 50,
                        barColor: .blue.opacity(0.8)
                    )
                    .frame(height: 60)
                    .padding(.horizontal, 40)
                    .transition(.opacity)
                }

                // Record button
                Button(action: toggleRecording) {
                    ZStack {
                        Circle()
                            .fill(appState.pipelineState == .recording ? .red : .blue)
                            .frame(width: 80, height: 80)
                            .shadow(color: (appState.pipelineState == .recording ? Color.red : Color.blue).opacity(0.4), radius: 12)

                        Image(systemName: appState.pipelineState == .recording ? "stop.fill" : "mic.fill")
                            .font(.system(size: 30))
                            .foregroundStyle(.white)
                    }
                }
                .disabled(appState.pipelineState.isProcessing)
                .opacity(appState.pipelineState.isProcessing ? 0.5 : 1.0)

                // Processing indicator
                if appState.pipelineState.isProcessing {
                    ProgressView()
                        .padding(.top, 8)
                }

                Spacer()

                // Result area
                if let resultText = appState.lastResult, !resultText.isEmpty {
                    resultCard(text: resultText)
                }
            }
            .padding()
            .navigationTitle("WisprClone")
            .navigationBarTitleDisplayMode(.inline)
            .overlay(alignment: .top) {
                if showCopiedToast {
                    copiedToast
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
            }
            .animation(.easeInOut(duration: 0.3), value: appState.pipelineState)
            .animation(.easeInOut(duration: 0.2), value: showCopiedToast)
        }
    }

    // MARK: - Subviews

    @ViewBuilder
    private func resultCard(text: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(appState.pipelineState == .enhancing ? "Enhancing..." : "Result")
                    .font(.subheadline.bold())
                    .foregroundStyle(.secondary)

                Spacer()

                Button {
                    copyToClipboard(text)
                } label: {
                    Label("Copy", systemImage: "doc.on.doc")
                        .font(.subheadline)
                }
                .buttonStyle(.bordered)
                .tint(.blue)
            }

            Text(text)
                .font(.body)
                .textSelection(.enabled)

            if let rawText = appState.lastRawText,
               rawText != text {
                Text("Raw: \(rawText)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
        }
        .padding()
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .padding(.horizontal)
        .padding(.bottom, 8)
    }

    private var copiedToast: some View {
        Text("Copied to clipboard")
            .font(.subheadline.bold())
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(.ultraThinMaterial)
            .clipShape(Capsule())
            .padding(.top, 8)
    }

    // MARK: - Helpers

    private var statusText: String {
        switch appState.pipelineState {
        case .idle:
            appState.lastResult != nil ? "Tap mic to record again" : "Tap mic to record"
        case .recording:
            "Recording..."
        case .transcribing:
            "Transcribing..."
        case .enhancing:
            "Enhancing..."
        case .error(let msg):
            "Error: \(msg)"
        }
    }

    private var statusColor: Color {
        switch appState.pipelineState {
        case .recording: .red
        case .error: .red
        default: .primary
        }
    }

    private func toggleRecording() {
        if appState.pipelineState == .recording {
            appState.stopRecordingAndProcess()
        } else if appState.pipelineState == .idle {
            appState.startRecording()
        }
    }

    private func copyToClipboard(_ text: String) {
        UIPasteboard.general.string = text
        showCopiedToast = true
        // Haptic feedback
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.success)
        // Auto-dismiss toast
        Task {
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            showCopiedToast = false
        }
    }
}
