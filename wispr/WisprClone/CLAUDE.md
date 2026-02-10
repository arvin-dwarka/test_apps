# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Build & Run

```bash
swift build              # Build the project
swift run WisprClone     # Run the app (menu bar icon appears, no dock icon)
```

SPM-based project (Package.swift), not .xcodeproj. macOS 14+, Swift 5.9+.

## Architecture

**AppState** (`App/AppState.swift`) is the central hub — a `@Observable @MainActor` class coordinating the entire pipeline:

```
idle → recording → transcribing → enhancing → injecting → idle
```

On fn press: capture accessibility context → start mic → on fn release: stop mic → WhisperKit transcribe → apply dictionary → detect command mode → Ollama enhance → clipboard paste dance → save to SwiftData history.

### Service patterns

Three distinct patterns are used deliberately:

- **`@Observable` classes** for UI-bound state: `AppState`, `AudioRecorder`, `AudioLevelMonitor`, `AppSettings`
- **`actor` types** for async I/O: `TranscriptionService` (WhisperKit/CoreML), `OllamaService` (HTTP)
- **`enum` with static methods** for stateless utilities: `TextInjector`, `ClipboardManager`, `AccessibilityService`, `ContextProvider`, `Permissions`, `EnhancementPrompts`, `Constants`

Enums can't be instantiated — don't try to store them as properties. Call static methods directly.

### Critical timing: context capture

`AccessibilityService.captureContext()` runs in `startRecording()` **before** the overlay appears. Showing the overlay changes macOS focus, so context must be captured first. The result is stored in `capturedContext` and used later in the pipeline.

### Text injection (the paste dance)

macOS has no "type into another app" API. `TextInjector` does: save full clipboard → write text → wait 50ms → CGEvent Cmd+V → wait 100ms → restore clipboard. All delays are in `Constants`.

### Ollama graceful degradation

If Ollama isn't running, enhancement errors are caught and the raw transcription is used instead. The pipeline never fails due to Ollama being unavailable.

### Command mode

Activated when: (1) there's selected text in the focused app AND (2) the transcription starts with a verb from `Constants.commandVerbs`. Uses a different LLM prompt that applies the spoken command to the selected text.

### Dictionary replacements

Applied **before** Ollama enhancement. Case-insensitive string replacement from SwiftData `DictionaryEntry` records. Also injected into the LLM system prompt so Ollama knows correct forms.

## Key gotchas

- **WhisperKit's `TranscriptionResult`** is a top-level class in the module, not nested under `WhisperKit.WhisperKit`
- **`DecodingOptions` parameter order** matters — check `.build/checkouts/WhisperKit/Sources/WhisperKit/Core/Configurations.swift` for the init signature (withoutTimestamps comes before suppressBlank)
- **`Info.plist` can't be a SPM resource** — must use `exclude` in Package.swift
- **`deinit` can't call `@MainActor`-isolated methods** — inline cleanup code instead
- **App Sandbox must be OFF** for CGEvent posting and AXUIElement access
- **Fn key detection** uses `NSEvent.addGlobalMonitorForEvents(.flagsChanged)` because KeyboardShortcuts can't handle modifier-only keys
- **Settings window** must use `SettingsLink` (not `NSApp.sendAction` with private selectors) to open from MenuBarExtra

## Dependencies

| Package | Purpose |
|---------|---------|
| WhisperKit (0.9.0+) | On-device speech-to-text via CoreML |
| KeyboardShortcuts (2.0.0+) | User-configurable global hotkeys (Cmd+Shift+Space) |
| LaunchAtLogin-Modern (1.1.0+) | Launch at login toggle |

External requirement: Ollama running locally (`ollama serve`) with a model pulled (`ollama pull llama3.2`) for text enhancement.
