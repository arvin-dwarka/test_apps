import SwiftUI

struct OllamaSettingsView: View {
    let appState: AppState
    private let settings = AppSettings.shared
    @State private var isHealthy = false
    @State private var availableModels: [String] = []
    @State private var isChecking = false
    @State private var ollamaURL: String = AppSettings.shared.ollamaURL
    @State private var selectedModel: String = AppSettings.shared.ollamaModel

    var body: some View {
        Form {
            Section("Connection") {
                TextField("Ollama URL", text: $ollamaURL)
                    .onSubmit {
                        settings.ollamaURL = ollamaURL
                    }

                HStack {
                    Circle()
                        .fill(isHealthy ? .green : .red)
                        .frame(width: 8, height: 8)
                    Text(isHealthy ? "Connected" : "Not connected")
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Check") {
                        checkHealth()
                    }
                    .disabled(isChecking)
                }
            }

            Section("Model") {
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
                    settings.ollamaModel = newValue
                }

                Button("Refresh Models") {
                    Task {
                        availableModels = await appState.ollamaService.fetchModels(settings: settings)
                    }
                }
            }

            Section("Setup") {
                Text("Install Ollama: brew install ollama")
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
                Text("Pull a model: ollama pull llama3.2")
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
                Text("Start server: ollama serve")
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .padding()
        .task {
            checkHealth()
        }
    }

    private func checkHealth() {
        isChecking = true
        Task {
            isHealthy = await appState.ollamaService.isHealthy(settings: settings)
            if isHealthy {
                availableModels = await appState.ollamaService.fetchModels(settings: settings)
            }
            isChecking = false
        }
    }
}
