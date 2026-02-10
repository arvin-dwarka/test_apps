import Foundation
import SwiftUI

/// Centralized app settings backed by UserDefaults via @AppStorage
enum AppSettingsKeys {
    static let whisperModel = "whisperModel"
    static let ollamaURL = "ollamaURL"
    static let ollamaModel = "ollamaModel"
    static let enhancementEnabled = "enhancementEnabled"
    static let contextAwarenessEnabled = "contextAwarenessEnabled"
    static let launchAtLogin = "launchAtLogin"
    static let showOverlay = "showOverlay"
    static let useHoldToTalk = "useHoldToTalk"
}

@Observable
final class AppSettings {
    static let shared = AppSettings()

    var whisperModel: String {
        get { UserDefaults.standard.string(forKey: AppSettingsKeys.whisperModel) ?? Constants.defaultWhisperModel }
        set { UserDefaults.standard.set(newValue, forKey: AppSettingsKeys.whisperModel) }
    }

    var ollamaURL: String {
        get { UserDefaults.standard.string(forKey: AppSettingsKeys.ollamaURL) ?? Constants.defaultOllamaURL }
        set { UserDefaults.standard.set(newValue, forKey: AppSettingsKeys.ollamaURL) }
    }

    var ollamaModel: String {
        get { UserDefaults.standard.string(forKey: AppSettingsKeys.ollamaModel) ?? Constants.defaultOllamaModel }
        set { UserDefaults.standard.set(newValue, forKey: AppSettingsKeys.ollamaModel) }
    }

    var enhancementEnabled: Bool {
        get {
            if UserDefaults.standard.object(forKey: AppSettingsKeys.enhancementEnabled) == nil { return true }
            return UserDefaults.standard.bool(forKey: AppSettingsKeys.enhancementEnabled)
        }
        set { UserDefaults.standard.set(newValue, forKey: AppSettingsKeys.enhancementEnabled) }
    }

    var contextAwarenessEnabled: Bool {
        get {
            if UserDefaults.standard.object(forKey: AppSettingsKeys.contextAwarenessEnabled) == nil { return true }
            return UserDefaults.standard.bool(forKey: AppSettingsKeys.contextAwarenessEnabled)
        }
        set { UserDefaults.standard.set(newValue, forKey: AppSettingsKeys.contextAwarenessEnabled) }
    }

    var showOverlay: Bool {
        get {
            if UserDefaults.standard.object(forKey: AppSettingsKeys.showOverlay) == nil { return true }
            return UserDefaults.standard.bool(forKey: AppSettingsKeys.showOverlay)
        }
        set { UserDefaults.standard.set(newValue, forKey: AppSettingsKeys.showOverlay) }
    }

    var useHoldToTalk: Bool {
        get {
            if UserDefaults.standard.object(forKey: AppSettingsKeys.useHoldToTalk) == nil { return true }
            return UserDefaults.standard.bool(forKey: AppSettingsKeys.useHoldToTalk)
        }
        set { UserDefaults.standard.set(newValue, forKey: AppSettingsKeys.useHoldToTalk) }
    }

    private init() {}
}
