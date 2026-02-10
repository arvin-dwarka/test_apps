import SwiftUI

struct ModelSettingsView: View {
    let appState: AppState
    private let settings = AppSettings.shared
    @State private var availableModels: [String] = []
    @State private var isLoading = false
    @State private var selectedModel: String = AppSettings.shared.whisperModel

    var body: some View {
        Form {
            Section("Whisper Model") {
                Picker("Model", selection: $selectedModel) {
                    if availableModels.isEmpty {
                        Text(selectedModel).tag(selectedModel)
                    } else {
                        ForEach(availableModels, id: \.self) { model in
                            Text(model).tag(model)
                        }
                    }
                }
                .onChange(of: selectedModel) { _, newValue in
                    settings.whisperModel = newValue
                }

                Button("Load Model") {
                    isLoading = true
                    Task {
                        await appState.transcriptionService.loadModel(name: selectedModel)
                        isLoading = false
                    }
                }
                .disabled(isLoading)

                if isLoading {
                    ProgressView("Loading model...")
                }

                Button("Refresh Available Models") {
                    Task {
                        availableModels = await appState.transcriptionService.fetchAvailableModels()
                    }
                }
            }

            Section("Model Info") {
                LabeledContent("Current Model") {
                    Text(settings.whisperModel)
                        .foregroundStyle(.secondary)
                }
                Text("Smaller models (tiny, base) are faster but less accurate. Larger models (small, distil-large-v3) are slower but more accurate.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .padding()
        .task {
            availableModels = await appState.transcriptionService.fetchAvailableModels()
        }
    }
}
