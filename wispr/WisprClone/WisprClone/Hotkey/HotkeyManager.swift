import AppKit
import Carbon.HIToolbox

/// Manages the global hotkey for hold-to-talk (fn key) and configurable shortcuts.
/// Uses NSEvent global monitor for modifier-only keys (fn), since KeyboardShortcuts
/// doesn't support modifier-only triggers or hold-to-release patterns.
@MainActor
final class HotkeyManager {
    private let appState: AppState
    private weak var appDelegate: AppDelegate?
    private var globalMonitor: Any?
    private var localMonitor: Any?
    private var isFnHeld = false

    init(appState: AppState, appDelegate: AppDelegate) {
        self.appState = appState
        self.appDelegate = appDelegate
    }

    deinit {
        if let globalMonitor {
            NSEvent.removeMonitor(globalMonitor)
        }
        if let localMonitor {
            NSEvent.removeMonitor(localMonitor)
        }
    }

    // MARK: - Monitoring

    func startMonitoring() {
        // Global monitor: catches events when ANY app is frontmost
        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: .flagsChanged) { [weak self] event in
            Task { @MainActor in
                self?.handleFlagsChanged(event)
            }
        }

        // Local monitor: catches events when OUR app is frontmost
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: .flagsChanged) { [weak self] event in
            Task { @MainActor in
                self?.handleFlagsChanged(event)
            }
            return event
        }
    }

    func stopMonitoring() {
        if let globalMonitor {
            NSEvent.removeMonitor(globalMonitor)
            self.globalMonitor = nil
        }
        if let localMonitor {
            NSEvent.removeMonitor(localMonitor)
            self.localMonitor = nil
        }
    }

    // MARK: - Event Handling

    private func handleFlagsChanged(_ event: NSEvent) {
        guard appState.settings.useHoldToTalk else { return }

        let fnPressed = event.modifierFlags.contains(.function)

        if fnPressed && !isFnHeld {
            // fn key pressed down → start recording
            isFnHeld = true
            appDelegate?.showOverlay()
            appState.startRecording()
        } else if !fnPressed && isFnHeld {
            // fn key released → stop recording and process
            isFnHeld = false
            appState.stopRecordingAndProcess()

            // Hide overlay after a short delay to show processing state
            Task {
                // Wait for processing to complete
                while appState.pipelineState != .idle {
                    try? await Task.sleep(nanoseconds: 100_000_000) // 100ms
                }
                appDelegate?.hideOverlay()
            }
        }
    }
}
