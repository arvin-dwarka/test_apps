import SwiftUI

struct SettingsView: View {
    @Bindable var appState: AppState

    @State private var availableModels: [String] = []
    @State private var isLoadingModels = false

    var body: some View {
        NavigationStack {
            Form {
                // MARK: - Whisper Model
                Section("Speech Recognition") {
                    Picker("Model", selection: Binding(
                        get: { appState.settings.whisperModel },
                        set: { newValue in
                            appState.settings.whisperModel = newValue
                            Task { await appState.reloadModel() }
                        }
                    )) {
                        // Show recommended iOS models
                        Text("tiny.en (Fastest)").tag("tiny.en")
                        Text("tiny").tag("tiny")
                        Text("base.en").tag("base.en")
                        Text("base (Balanced)").tag("base")
                        Text("small.en").tag("small.en")
                        Text("small (Best accuracy)").tag("small")
                    }

                    if let modelName = appState.currentModelName {
                        HStack {
                            Text("Loaded")
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text(modelName)
                                .foregroundStyle(.green)
                        }
                    } else {
                        HStack {
                            Text("Status")
                                .foregroundStyle(.secondary)
                            Spacer()
                            ProgressView()
                                .controlSize(.small)
                            Text("Loading...")
                                .foregroundStyle(.orange)
                        }
                    }
                }

                // MARK: - Enhancement
                Section("Text Enhancement") {
                    Toggle("Apple Intelligence Cleanup", isOn: Binding(
                        get: { appState.settings.enhancementEnabled },
                        set: { appState.settings.enhancementEnabled = $0 }
                    ))

                    if appState.settings.enhancementEnabled {
                        HStack {
                            Text("Status")
                                .foregroundStyle(.secondary)
                            Spacer()
                            if appState.enhancementAvailable {
                                Text("Available")
                                    .foregroundStyle(.green)
                            } else {
                                Text("Not available on this device")
                                    .foregroundStyle(.orange)
                                    .font(.caption)
                            }
                        }
                    }
                }

                // MARK: - About
                Section("About") {
                    HStack {
                        Text("App")
                        Spacer()
                        Text(Constants.appName)
                            .foregroundStyle(.secondary)
                    }
                    HStack {
                        Text("Engine")
                        Spacer()
                        Text("WhisperKit (on-device)")
                            .foregroundStyle(.secondary)
                    }
                    HStack {
                        Text("Enhancement")
                        Spacer()
                        Text("Apple Foundation Models")
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("Settings")
        }
    }
}
