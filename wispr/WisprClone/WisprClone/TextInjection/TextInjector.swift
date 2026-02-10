import AppKit
import Carbon.HIToolbox

/// Injects text into the active application using the clipboard + Cmd+V paste dance.
/// This is the universal approach used by Wispr Flow and VoiceInk — macOS has no public
/// "type into another app" API.
///
/// The Dance:
/// 1. Save ALL current clipboard items
/// 2. Write our text to clipboard
/// 3. Wait for clipboard write to settle (50ms)
/// 4. Simulate Cmd+V keystroke via CGEvent
/// 5. Wait for paste to execute (100ms)
/// 6. Restore original clipboard contents
enum TextInjector {
    static func inject(text: String) async {
        // Step 1: Save original clipboard
        let snapshot = ClipboardManager.save()

        // Step 2: Write our text
        ClipboardManager.writeText(text)

        // Step 3: Wait for clipboard write latency
        try? await Task.sleep(nanoseconds: Constants.clipboardWriteDelay)

        // Step 4: Simulate Cmd+V
        simulatePaste()

        // Step 5: Wait for paste execution
        try? await Task.sleep(nanoseconds: Constants.pasteExecutionDelay)

        // Step 6: Restore original clipboard
        ClipboardManager.restore(snapshot)
    }

    /// Simulate Cmd+V keystroke via CGEvent API.
    /// Requires Accessibility permission (CGEvent posting to cghidEventTap).
    private static func simulatePaste() {
        let vKeyCode = CGKeyCode(kVK_ANSI_V)

        // Key down with Command modifier
        guard let keyDown = CGEvent(keyboardEventSource: nil, virtualKey: vKeyCode, keyDown: true) else { return }
        keyDown.flags = .maskCommand
        keyDown.post(tap: .cghidEventTap)

        // Key up
        guard let keyUp = CGEvent(keyboardEventSource: nil, virtualKey: vKeyCode, keyDown: false) else { return }
        keyUp.flags = .maskCommand
        keyUp.post(tap: .cghidEventTap)
    }
}
