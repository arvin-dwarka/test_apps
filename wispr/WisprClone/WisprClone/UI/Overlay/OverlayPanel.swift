import AppKit
import SwiftUI

/// A floating, non-activating panel that displays recording state and waveform.
/// Key properties:
/// - `.nonactivatingPanel`: clicking it does NOT steal focus from the user's target app
/// - `.floating` level: stays above normal windows
/// - `canBecomeKey: false`: never captures keyboard input
/// - `hidesOnDeactivate: false`: stays visible when our app isn't frontmost
final class OverlayPanel: NSPanel {
    private let appState: AppState

    init(appState: AppState) {
        self.appState = appState

        super.init(
            contentRect: NSRect(x: 0, y: 0, width: Constants.overlayWidth, height: Constants.overlayHeight),
            styleMask: [.nonactivatingPanel, .borderless],
            backing: .buffered,
            defer: false
        )

        // Panel configuration
        self.level = .floating
        self.isOpaque = false
        self.backgroundColor = .clear
        self.hasShadow = true
        self.hidesOnDeactivate = false
        self.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        self.isMovableByWindowBackground = true
        self.animationBehavior = .utilityWindow

        // Host SwiftUI overlay content
        let overlayView = OverlayView(appState: appState)
        let hostingView = NSHostingView(rootView: overlayView)
        hostingView.frame = self.contentView?.bounds ?? .zero
        hostingView.autoresizingMask = [.width, .height]
        self.contentView?.addSubview(hostingView)
    }

    // Never steal focus
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    // MARK: - Show / Hide

    func showOverlay() {
        positionAtBottom()
        orderFrontRegardless()

        // Fade in
        alphaValue = 0
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.15
            self.animator().alphaValue = 1
        }
    }

    func hideOverlay() {
        // Fade out then close
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.15
            self.animator().alphaValue = 0
        }, completionHandler: {
            self.orderOut(nil)
        })
    }

    /// Center horizontally at the bottom of the main screen, with some padding.
    private func positionAtBottom() {
        guard let screen = NSScreen.main else { return }
        let screenFrame = screen.visibleFrame
        let x = screenFrame.midX - Constants.overlayWidth / 2
        let y = screenFrame.minY + 60 // 60pt above the bottom
        setFrameOrigin(NSPoint(x: x, y: y))
    }
}
