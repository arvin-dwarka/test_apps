import Foundation
import SwiftUI

/// Centralized app settings backed by UserDefaults.
/// Trimmed for iOS — no overlay, hotkey, Ollama, or context awareness settings.
enum AppSettingsKeys {
    static let whisperModel = "whisperModel"
    static let enhancementEnabled = "enhancementEnabled"
}

@Observable
final class AppSettings {
    static let shared = AppSettings()

    var whisperModel: String {
        get { UserDefaults.standard.string(forKey: AppSettingsKeys.whisperModel) ?? Constants.defaultWhisperModel }
        set { UserDefaults.standard.set(newValue, forKey: AppSettingsKeys.whisperModel) }
    }

    var enhancementEnabled: Bool {
        get {
            if UserDefaults.standard.object(forKey: AppSettingsKeys.enhancementEnabled) == nil { return true }
            return UserDefaults.standard.bool(forKey: AppSettingsKeys.enhancementEnabled)
        }
        set { UserDefaults.standard.set(newValue, forKey: AppSettingsKeys.enhancementEnabled) }
    }

    private init() {}
}
