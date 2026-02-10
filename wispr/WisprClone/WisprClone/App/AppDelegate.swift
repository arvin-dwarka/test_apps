import AppKit
import SwiftUI

/// Bridges SwiftUI lifecycle with AppKit for NSPanel management and global event monitors.
final class AppDelegate: NSObject, NSApplicationDelegate {
    var overlayPanel: OverlayPanel?
    var appState: AppState?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Ensure no dock icon (belt-and-suspenders with LSUIElement)
        NSApp.setActivationPolicy(.accessory)
    }

    func setupOverlay(appState: AppState) {
        self.appState = appState
        overlayPanel = OverlayPanel(appState: appState)
    }

    func showOverlay() {
        guard AppSettings.shared.showOverlay else { return }
        overlayPanel?.showOverlay()
    }

    func hideOverlay() {
        overlayPanel?.hideOverlay()
    }
}
