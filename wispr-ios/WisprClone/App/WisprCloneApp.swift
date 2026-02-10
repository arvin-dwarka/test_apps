import SwiftUI
import SwiftData

@main
struct WisprCloneApp: App {
    @State private var appState = AppState()

    var body: some Scene {
        WindowGroup {
            ContentView(appState: appState)
                .task {
                    // Request microphone permission on first launch
                    let granted = await Permissions.requestMicrophone()
                    if !granted {
                        appState.pipelineState = .error("Microphone access denied")
                    }
                    // Load WhisperKit model and check enhancement availability
                    await appState.setup()
                }
        }
        .modelContainer(for: [TranscriptionRecord.self, DictionaryEntry.self])
    }
}

struct ContentView: View {
    @Bindable var appState: AppState
    @Environment(\.modelContext) private var modelContext

    var body: some View {
        TabView {
            RecordingView(appState: appState)
                .tabItem {
                    Label("Record", systemImage: "mic.fill")
                }

            HistoryView()
                .tabItem {
                    Label("History", systemImage: "clock")
                }

            DictionaryView()
                .tabItem {
                    Label("Dictionary", systemImage: "character.book.closed")
                }

            SettingsView(appState: appState)
                .tabItem {
                    Label("Settings", systemImage: "gear")
                }
        }
        .onAppear {
            appState.modelContext = modelContext
        }
    }
}
