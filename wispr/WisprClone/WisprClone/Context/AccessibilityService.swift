import AppKit
import ApplicationServices

/// Captured context about the user's active app and focused element.
struct AppContext {
    let appName: String?
    let bundleIdentifier: String?
    let selectedText: String?
    let elementRole: String?
    let elementValue: String?
}

/// Uses the macOS Accessibility API (AXUIElement) to read information about
/// the currently focused app and text field.
/// Requires Accessibility permission — user must grant in System Settings.
enum AccessibilityService {
    /// Capture the current context: active app, focused element, selected text.
    /// Call this BEFORE showing the overlay (which might change focus).
    static func captureContext() -> AppContext {
        // Get frontmost app info
        let frontApp = NSWorkspace.shared.frontmostApplication
        let appName = frontApp?.localizedName
        let bundleID = frontApp?.bundleIdentifier

        // Get focused UI element via Accessibility API
        let systemWide = AXUIElementCreateSystemWide()
        var focusedElement: AnyObject?
        let focusedResult = AXUIElementCopyAttributeValue(systemWide, kAXFocusedUIElementAttribute as CFString, &focusedElement)

        guard focusedResult == .success, let element = focusedElement else {
            return AppContext(
                appName: appName,
                bundleIdentifier: bundleID,
                selectedText: nil,
                elementRole: nil,
                elementValue: nil
            )
        }

        // Read attributes from the focused element
        let selectedText = getStringAttribute(element as! AXUIElement, attribute: kAXSelectedTextAttribute)
        let elementRole = getStringAttribute(element as! AXUIElement, attribute: kAXRoleAttribute)
        let elementValue = getStringAttribute(element as! AXUIElement, attribute: kAXValueAttribute)

        return AppContext(
            appName: appName,
            bundleIdentifier: bundleID,
            selectedText: selectedText,
            elementRole: elementRole,
            elementValue: elementValue
        )
    }

    /// Read a string attribute from an AXUIElement
    private static func getStringAttribute(_ element: AXUIElement, attribute: String) -> String? {
        var value: AnyObject?
        let result = AXUIElementCopyAttributeValue(element, attribute as CFString, &value)
        guard result == .success else { return nil }
        return value as? String
    }
}
