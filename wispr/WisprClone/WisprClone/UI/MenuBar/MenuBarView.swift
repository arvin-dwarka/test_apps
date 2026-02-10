import SwiftUI

struct MenuBarView: View {
    let appState: AppState

    var body: some View {
        VStack(spacing: 12) {
            // Status indicator
            HStack {
                Circle()
                    .fill(statusColor)
                    .frame(width: 8, height: 8)
                Text(appState.pipelineState.displayText)
                    .font(.headline)
                Spacer()
            }
            .padding(.horizontal)

            Divider()

            // Quick actions
            Button {
                if appState.pipelineState == .idle {
                    appState.startRecording()
                } else if appState.pipelineState == .recording {
                    appState.stopRecordingAndProcess()
                }
            } label: {
                Label(
                    appState.pipelineState == .recording ? "Stop Recording" : "Start Recording",
                    systemImage: appState.pipelineState == .recording ? "stop.circle.fill" : "mic.circle.fill"
                )
            }
            .keyboardShortcut("r", modifiers: .command)
            .disabled(appState.pipelineState.isProcessing)

            Divider()

            SettingsLink {
                Label("Settings...", systemImage: "gear")
            }
            .keyboardShortcut(",", modifiers: .command)

            Divider()

            Button("Quit WisprClone") {
                NSApplication.shared.terminate(nil)
            }
            .keyboardShortcut("q", modifiers: .command)
        }
        .padding(.vertical, 8)
        .frame(width: 250)
    }

    private var statusColor: Color {
        switch appState.pipelineState {
        case .idle: .green
        case .recording: .red
        case .transcribing, .enhancing, .injecting: .orange
        case .error: .red
        }
    }
}
