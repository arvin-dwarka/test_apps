import SwiftUI
import SwiftData
import KeyboardShortcuts

@main
struct WisprCloneApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @State private var appState = AppState()
    @State private var hotkeyManager: HotkeyManager?
    @State private var hasSetUp = false

    var sharedModelContainer: ModelContainer = {
        let schema = Schema([
            TranscriptionRecord.self,
            DictionaryEntry.self,
        ])
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
        do {
            return try ModelContainer(for: schema, configurations: [config])
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }()

    var body: some Scene {
        // Menu bar icon + dropdown
        MenuBarExtra {
            MenuBarView(appState: appState)
                .modelContainer(sharedModelContainer)
                .onAppear { setupIfNeeded() }
        } label: {
            Image(systemName: "waveform")
        }
        .menuBarExtraStyle(.window)

        // Settings window (opened via Cmd+,)
        Settings {
            SettingsView(appState: appState)
                .modelContainer(sharedModelContainer)
        }
    }

    private func setupIfNeeded() {
        guard !hasSetUp else { return }
        hasSetUp = true

        appState.modelContext = sharedModelContainer.mainContext
        appDelegate.setupOverlay(appState: appState)

        hotkeyManager = HotkeyManager(appState: appState, appDelegate: appDelegate)
        hotkeyManager?.startMonitoring()

        // Register configurable keyboard shortcut for toggle recording
        KeyboardShortcuts.onKeyDown(for: .toggleRecording) { [appState] in
            if appState.pipelineState == .idle {
                appState.startRecording()
            } else if appState.pipelineState == .recording {
                appState.stopRecordingAndProcess()
            }
        }

        Task {
            await appState.setup()
        }
    }
}
