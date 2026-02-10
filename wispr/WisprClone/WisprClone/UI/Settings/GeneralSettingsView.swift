import SwiftUI
import LaunchAtLogin

struct GeneralSettingsView: View {
    private let settings = AppSettings.shared

    var body: some View {
        Form {
            Section("Startup") {
                LaunchAtLogin.Toggle("Launch at Login")
            }

            Section("Behavior") {
                Toggle("Show overlay when recording", isOn: Binding(
                    get: { settings.showOverlay },
                    set: { settings.showOverlay = $0 }
                ))

                Toggle("Enable AI text enhancement (Ollama)", isOn: Binding(
                    get: { settings.enhancementEnabled },
                    set: { settings.enhancementEnabled = $0 }
                ))

                Toggle("Context-aware formatting", isOn: Binding(
                    get: { settings.contextAwarenessEnabled },
                    set: { settings.contextAwarenessEnabled = $0 }
                ))
                .disabled(!settings.enhancementEnabled)
            }

            Section("Permissions") {
                HStack {
                    Text("Microphone")
                    Spacer()
                    PermissionStatusBadge(granted: Permissions.microphoneGranted)
                    Button("Request") {
                        Task { await Permissions.requestMicrophone() }
                    }
                }
                HStack {
                    Text("Accessibility")
                    Spacer()
                    PermissionStatusBadge(granted: Permissions.accessibilityGranted)
                    Button("Open Settings") {
                        Permissions.requestAccessibility()
                    }
                }
            }
        }
        .formStyle(.grouped)
        .padding()
    }
}

struct PermissionStatusBadge: View {
    let granted: Bool

    var body: some View {
        Text(granted ? "Granted" : "Not Granted")
            .font(.caption)
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .background(granted ? Color.green.opacity(0.2) : Color.red.opacity(0.2))
            .foregroundStyle(granted ? .green : .red)
            .clipShape(Capsule())
    }
}
