import SwiftUI
import KeyboardShortcuts

extension KeyboardShortcuts.Name {
    static let toggleRecording = Self("toggleRecording", default: .init(.space, modifiers: [.command, .shift]))
}

struct HotkeySettingsView: View {
    private let settings = AppSettings.shared

    var body: some View {
        Form {
            Section("Hold-to-Talk") {
                Toggle("Use hold-to-talk (fn key)", isOn: Binding(
                    get: { settings.useHoldToTalk },
                    set: { settings.useHoldToTalk = $0 }
                ))
                Text("Hold the fn key to record, release to transcribe and inject text.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Toggle Shortcut") {
                KeyboardShortcuts.Recorder("Toggle Recording:", name: .toggleRecording)
                Text("Alternative: press once to start recording, press again to stop.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Info") {
                Text("The fn key requires Input Monitoring permission. macOS will prompt you automatically when you first use it.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .padding()
    }
}
