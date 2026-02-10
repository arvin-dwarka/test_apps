import SwiftUI

struct SettingsView: View {
    let appState: AppState

    var body: some View {
        TabView {
            GeneralSettingsView()
                .tabItem {
                    Label("General", systemImage: "gear")
                }

            HotkeySettingsView()
                .tabItem {
                    Label("Hotkey", systemImage: "keyboard")
                }

            ModelSettingsView(appState: appState)
                .tabItem {
                    Label("Model", systemImage: "cpu")
                }

            OllamaSettingsView(appState: appState)
                .tabItem {
                    Label("Ollama", systemImage: "brain")
                }

            DictionaryView()
                .tabItem {
                    Label("Dictionary", systemImage: "character.book.closed")
                }

            HistoryView()
                .tabItem {
                    Label("History", systemImage: "clock")
                }
        }
        .frame(width: 550, height: 400)
    }
}
