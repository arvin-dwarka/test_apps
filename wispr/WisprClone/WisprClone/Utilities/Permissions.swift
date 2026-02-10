import AVFoundation
import AppKit
import ApplicationServices

enum Permissions {
    // MARK: - Microphone

    static var microphoneGranted: Bool {
        AVCaptureDevice.authorizationStatus(for: .audio) == .authorized
    }

    static func requestMicrophone() async {
        await AVCaptureDevice.requestAccess(for: .audio)
    }

    // MARK: - Accessibility

    static var accessibilityGranted: Bool {
        AXIsProcessTrusted()
    }

    /// Opens System Preferences with a prompt to grant accessibility access.
    /// There's no runtime request API — user must manually toggle in Settings.
    static func requestAccessibility() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue(): true] as CFDictionary
        AXIsProcessTrustedWithOptions(options)
    }

    /// Check all required permissions and return missing ones.
    static func checkAll() -> [String] {
        var missing: [String] = []
        if !microphoneGranted { missing.append("Microphone") }
        if !accessibilityGranted { missing.append("Accessibility") }
        return missing
    }
}
