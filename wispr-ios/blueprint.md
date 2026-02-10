# WisprClone iOS — Architecture Blueprint

This document explains what we built, how it works, why every decision was made, and the first principles behind them. It's written so you can reconstruct the entire project from scratch if the code disappeared.

---

## Table of Contents

1. [The Problem](#the-problem)
2. [Constraints That Shaped Everything](#constraints-that-shaped-everything)
3. [System Architecture](#system-architecture)
4. [The Pipeline — How a Dictation Flows](#the-pipeline)
5. [File-by-File Breakdown](#file-by-file-breakdown)
6. [Porting Decisions — What Changed from macOS and Why](#porting-decisions)
7. [The Three Type Patterns](#the-three-type-patterns)
8. [Audio Capture — From Microphone to Float Array](#audio-capture)
9. [Transcription — WhisperKit On-Device ML](#transcription)
10. [Enhancement — Apple Foundation Models](#enhancement)
11. [Data Persistence — SwiftData](#data-persistence)
12. [UI Architecture — SwiftUI + Observable](#ui-architecture)
13. [Graceful Degradation](#graceful-degradation)
14. [Latency Budget](#latency-budget)
15. [Dependency Choices](#dependency-choices)

---

## The Problem

You speak into your phone. Words appear as text. You copy and paste them wherever you want.

That's it. Everything else — model loading, audio format conversion, LLM cleanup, persistence — is implementation detail in service of that one interaction.

**First principle: every technical decision traces back to "how fast and accurately does speech become usable text?"**

---

## Constraints That Shaped Everything

iOS isn't macOS. The platform differences aren't cosmetic — they eliminate entire categories of functionality and force different architectural choices.

### What iOS takes away

| macOS capability | iOS reality | Consequence |
|---|---|---|
| `CGEvent` key simulation | Not available | Can't type into other apps. User must copy/paste manually. |
| `AXUIElement` accessibility API | Not available | Can't detect which app is focused or read selected text. No context awareness. |
| `NSEvent.addGlobalMonitorForEvents` | Not available | Can't use global hotkeys. Must use in-app UI buttons. |
| Ollama running locally | Not available (desktop-only) | Need a different LLM. Apple Foundation Models runs on-device on iOS. |
| MenuBarExtra (menu bar app) | Not available | Must be a normal app with standard iOS navigation. |
| Unlimited memory | ~6GB total on iPhone 15 | Must use smaller Whisper models. `tiny.en` instead of `base` as default. |

**First principle: design for the platform you're on, not the one you came from.** We didn't try to emulate macOS patterns on iOS. We identified what each removed capability was *for* and either found an iOS-native alternative or dropped the feature entirely.

### What iOS adds

- `AVAudioSession` — mandatory audio session management (macOS doesn't need it)
- `UIPasteboard` — simpler clipboard API (one line vs. the macOS "paste dance")
- `UINotificationFeedbackGenerator` — haptic feedback (no equivalent on macOS)
- `.searchable()` modifier — native iOS search bar pattern
- Apple Foundation Models — on-device LLM via `FoundationModels` framework

---

## System Architecture

```
┌─────────────────────────────────────────────────────────┐
│                    WisprCloneApp (@main)                 │
│  Creates AppState, requests permissions, loads model    │
│  Provides SwiftData ModelContainer to environment       │
├─────────────────────────────────────────────────────────┤
│                    ContentView (TabView)                 │
│  Passes modelContext to AppState on appear              │
│  4 tabs: Record │ History │ Dictionary │ Settings       │
├──────────┬──────────┬──────────────┬────────────────────┤
│ Recording│ History  │ Dictionary   │ Settings           │
│  View    │  View    │  View        │  View              │
├──────────┴──────────┴──────────────┴────────────────────┤
│                                                         │
│                  AppState (@Observable, @MainActor)      │
│            Central hub — owns all services               │
│            Coordinates the entire pipeline                │
│                                                         │
│  ┌─────────────┐ ┌──────────────────┐ ┌──────────────┐ │
│  │AudioRecorder│ │TranscriptionSvc  │ │EnhancementSvc│ │
│  │(@Observable)│ │(actor)           │ │(actor)       │ │
│  │AVAudioEngine│ │WhisperKit        │ │Foundation    │ │
│  │+ session    │ │CoreML on-device  │ │Models        │ │
│  └─────────────┘ └──────────────────┘ └──────────────┘ │
│                                                         │
│  ┌─────────────┐ ┌──────────────────┐                   │
│  │ AppSettings │ │ SwiftData        │                   │
│  │(UserDefaults)│ │ (TranscriptionRecord,               │
│  │             │ │  DictionaryEntry) │                   │
│  └─────────────┘ └──────────────────┘                   │
└─────────────────────────────────────────────────────────┘
```

**First principle: single source of truth.** `AppState` is the one object that knows what's happening. Views read from it. Services report to it. No service talks to another service directly. This makes the data flow predictable — you can always answer "what state is the app in?" by looking at one place.

---

## The Pipeline

This is the core of the app — a linear state machine that processes a dictation from start to finish.

```
idle → recording → transcribing → enhancing → idle
                                      ↓
                              (show raw text immediately,
                               update with enhanced text when ready)
```

### Step by step

```
1. User taps mic button
   └── AppState.startRecording()
       ├── Guard: only proceed if state == .idle
       ├── Reset waveform buffer to zeros
       ├── Set state to .recording
       ├── Wire up onLevelUpdate callback (audio → waveform)
       └── AudioRecorder.startRecording()
           ├── Configure AVAudioSession (.record, .measurement, 16kHz)
           ├── Create AVAudioConverter (mic format → 16kHz mono Float32)
           ├── Install tap on audioEngine.inputNode
           └── audioEngine.start()

2. While recording...
   └── Audio tap fires ~every 100ms with a buffer
       ├── Calculate RMS level → push to waveform array on MainActor
       └── Convert buffer to 16kHz mono → append to audioSamples array

3. User taps stop button
   └── AppState.stopRecordingAndProcess()
       ├── Guard: only proceed if state == .recording
       ├── AudioRecorder.stopRecording() → returns [Float] samples
       ├── Deactivate AVAudioSession
       └── Launch async processRecording(samples:)

4. processRecording pipeline:
   a. State → .transcribing
      TranscriptionService.transcribe(samples:) → raw text
      (WhisperKit CoreML inference, ~0.5-1s for tiny.en)

   b. applyDictionary(to: rawText) → processed text
      (case-insensitive string replacement from SwiftData entries)

   c. Show processed text immediately in UI
      (lastRawText = rawText, lastResult = processedText)

   d. State → .enhancing (if enabled && available)
      EnhancementService.enhance(text:dictionaryTerms:) → enhanced text
      (Apple Foundation Models on-device LLM, ~1s)

   e. Update lastResult with enhanced text

   f. Save TranscriptionRecord to SwiftData

   g. State → .idle

5. User sees result card, taps "Copy"
   └── UIPasteboard.general.string = text
       + haptic feedback
       + "Copied to clipboard" toast
```

### Why this order matters

**Dictionary before LLM:** Dictionary replacements run *before* the LLM sees the text. This is deliberate. If WhisperKit transcribes "whisper kit" but the dictionary maps it to "WhisperKit", the LLM sees the corrected form and won't try to "fix" it back. The dictionary terms are also passed to the LLM system prompt so it knows these forms are intentional.

**Show raw text first, enhance async:** The user sees text within ~1 second of stopping. Enhancement is a bonus that improves the text ~1 second later. If we waited for both, the perceived latency would double. This is the **optimistic UI** pattern — show the best result you have now, upgrade it in place when something better arrives.

**First principle: perceived latency matters more than actual latency.** A 0.8s result that improves after 1.8s total feels faster than a 1.8s result that arrives all at once, even though the total time is identical.

---

## File-by-File Breakdown

### `Package.swift`

```
Platform: iOS 17+
Dependencies: WhisperKit only
Target: executable (not library)
Excludes: Info.plist (can't be a SPM resource)
Swift settings: -parse-as-library (required for @main in SPM executable targets)
```

**Why iOS 17 (not 18.1 or 26)?** The app should launch on any modern iPhone. Foundation Models features are gated behind `#if canImport` and `@available` at runtime. SwiftData requires iOS 17, which is our true minimum.

**Why `-parse-as-library`?** SPM executable targets expect a `main.swift` file by default. The `-parse-as-library` flag tells the compiler to look for `@main` on a struct instead. Without this, the build fails with "expressions are not allowed at the top level."

### `Info.plist`

Contains `NSMicrophoneUsageDescription`. iOS requires a human-readable reason for microphone access. Without this key, the app crashes on first launch when requesting permission. Must be *excluded* from SPM resources (it's a build system file, not a runtime resource).

### `App/WisprCloneApp.swift`

The `@main` entry point. Three responsibilities:

1. **Create `AppState`** — using `@State` so SwiftUI owns its lifecycle
2. **Startup sequence** (in `.task`) — request mic permission, then load WhisperKit model
3. **Provide SwiftData** — `.modelContainer(for:)` creates the database and injects `ModelContext` into the SwiftUI environment

`ContentView` is a separate struct because it needs `@Environment(\.modelContext)`, which is only available *inside* the view hierarchy (after `.modelContainer` is applied). It bridges the environment to AppState via `onAppear`.

**First principle: dependency injection over global access.** SwiftData's `ModelContext` flows through the environment rather than being a global singleton. This makes the data layer testable and its lifecycle explicit.

### `App/AppState.swift`

The central hub. Two key annotations:

- **`@Observable`** — makes every property change automatically trigger SwiftUI view updates. No need for `@Published` or manual `objectWillChange`. This is Swift 5.9's Observation framework. It works by compile-time macro that synthesizes access tracking.

- **`@MainActor`** — guarantees all property access and method calls happen on the main thread. Audio callbacks use `Task { @MainActor in ... }` to hop back. This eliminates an entire class of concurrency bugs (UI updated from background thread).

**`PipelineState` is an enum with an associated value for errors.** This means the state space is finite and exhaustive — every `switch` must handle every case. The compiler enforces this. You can't forget to handle `.enhancing` in a new view.

**`isProcessing` computed property** exists because two states (transcribing, enhancing) share behavior (disable the record button). Rather than checking both everywhere, we encode the semantic meaning once.

### `Audio/AudioRecorder.swift`

The only file with significant iOS-specific changes from macOS.

**AVAudioSession (iOS-only concept):** On macOS, you just start `AVAudioEngine` and it works. On iOS, the OS manages audio routing between apps. You must:

1. Set a **category** (`.record` — we're recording, not playing)
2. Set a **mode** (`.measurement` — raw mic input, no processing like noise cancellation)
3. Set **preferred sample rate** (16kHz — what WhisperKit wants)
4. **Activate** the session

If you skip this, `audioEngine.start()` throws. When recording stops, we **deactivate** with `.notifyOthersOnDeactivation` so other apps (music, podcasts) can resume.

**Why `.measurement` mode?** Other modes like `.default` or `.voiceChat` apply noise suppression and echo cancellation. These are designed for phone calls, not speech recognition. They can strip out audio features that WhisperKit needs to distinguish words. `.measurement` gives us the rawest signal.

**The conversion pipeline:**

```
Microphone → 48kHz stereo (typical iPhone mic)
          → AVAudioConverter
          → 16kHz mono Float32 (WhisperKit's required format)
```

WhisperKit models are trained on 16kHz mono audio. Feeding them 48kHz would either fail or produce garbage. The converter uses `AVAudioConverter` which delegates to Apple's hardware-accelerated audio processing.

**RMS level metering:** Root Mean Square is the standard way to measure audio loudness.

```
RMS = sqrt( mean( samples² ) )
```

We use `vDSP_measqv` from the Accelerate framework — this is a SIMD-optimized function that computes mean-of-squares across thousands of samples in microseconds. The `* 5.0` scaling and `min(..., 1.0)` clamp normalize speech (typically 0.01–0.3 RMS) to the 0–1 range the waveform view expects.

**First principle: use hardware-accelerated primitives for hot paths.** The audio tap fires ~10 times per second with buffers of ~4096 samples each. Naive `for` loop math would work but waste CPU. `vDSP` uses NEON SIMD instructions on ARM, processing 4 floats per instruction.

### `Audio/AudioLevelMonitor.swift`

A circular buffer. Used identically on macOS. Not currently wired into AppState directly (AppState manages its own level array), but kept as a reusable component.

**Circular buffer pattern:** Fixed-size array where `push()` overwrites the oldest value. `orderedLevels` returns values oldest-to-newest for left-to-right display. This is O(1) for writes and O(n) for reads — perfect for a waveform that writes once per audio callback but reads once per frame.

### `Transcription/TranscriptionService.swift`

An `actor` wrapping WhisperKit. Identical to macOS — WhisperKit's API is platform-agnostic.

**Why `actor`?** WhisperKit does heavy CoreML inference. An actor guarantees:
1. Only one transcription runs at a time (serial access)
2. Calls are automatically async (won't block the main thread)
3. Internal state (`whisperKit`, `isModelLoaded`) is protected from data races

**DecodingOptions choices:**
- `verbose: false` — don't log intermediate tokens
- `task: .transcribe` — not `.translate` (we want same-language output)
- `language: "en"` — skip language detection overhead
- `temperature: 0.0` — greedy decoding (fastest, most deterministic)
- `temperatureFallbackCount: 3` — if greedy fails, try with temperature 0.2, 0.4, 0.6
- `withoutTimestamps: true` — we don't need word timing, saves ~10% inference time
- `suppressBlank: true` — don't output empty segments

**`prewarm: true`** in WhisperKit init runs a dummy inference to force CoreML to compile the model graph. First real inference is then fast. Without prewarming, the first transcription takes 3-5x longer.

### `Enhancement/EnhancementService.swift`

Replaces macOS's `OllamaService`. The most interesting porting challenge.

**The double-gating pattern:**

```swift
#if canImport(FoundationModels)   // compile-time: is the SDK new enough?
if #available(iOS 26.0, *) {       // runtime: is the OS new enough?
    // use Foundation Models
}
#endif
```

Why both? `#if canImport` prevents compilation errors on Xcode versions that don't have the FoundationModels framework (pre-Xcode 26). `@available` prevents runtime crashes on iPhones running iOS 17–25 where the framework exists in the SDK but isn't available at runtime.

**First principle: compile-time and runtime are different problems.** A compile-time check (`#if`) determines what code *exists in the binary*. A runtime check (`if #available`) determines what code *executes*. You need both when a framework is only available on newer OS versions but your app targets older ones.

**`SystemLanguageModel.default.availability`** is checked before every call, not just at startup. The user could disable Apple Intelligence in Settings mid-session.

**`String(describing: response)`** — the `respond(to:)` API returns a `LanguageModelSession.Response`, not a plain string. We convert it. This is a known API pattern in Foundation Models.

### `Enhancement/EnhancementPrompts.swift`

System prompts for the LLM. Simplified from macOS:

**Removed:** `contextHint()` — no accessibility API on iOS means no app detection. The `contextPrompt` parameter was removed from `cleanupSystemPrompt()`.

**Kept:** Dictionary term injection into the system prompt. This is redundant with the pre-LLM dictionary replacement, but intentionally so. The replacement fixes the text *before* the LLM sees it. The prompt tells the LLM *why* those forms are correct, preventing it from "correcting" them back.

**Prompt design principles:**
- "Output ONLY the cleaned text" — prevents the LLM from wrapping output in quotes or adding "Here's the corrected version:"
- "If the input is already clean, return it unchanged" — prevents over-editing
- "Preserve the EXACT meaning" — prevents the LLM from paraphrasing

These constraints matter because the LLM's job is *narrow*: fix filler words and punctuation, nothing else. Without explicit constraints, LLMs tend to be "helpful" in ways that change meaning.

### `Models/TranscriptionRecord.swift`

SwiftData model. Removed `appName` from macOS version (no context awareness on iOS).

**`@Model` macro** generates all the boilerplate for Core Data-backed persistence: entity description, managed object subclass, property storage. SwiftData is Core Data with a Swift-native API.

**Why store both `rawText` and `enhancedText`?** Debugging and user trust. If enhancement ever produces wrong output, the user can see what was actually transcribed. The history view shows "Raw: ..." below the enhanced text when they differ.

### `Models/DictionaryEntry.swift`

Identical to macOS. Three fields: `original` (what WhisperKit produces), `replacement` (what you want), `isEnabled` (toggle without deleting).

### `Models/AppSettings.swift`

UserDefaults-backed settings. Trimmed from 7 settings (macOS) to 2 (iOS):

**Kept:** `whisperModel`, `enhancementEnabled`
**Removed:** `ollamaURL`, `ollamaModel` (no Ollama), `contextAwarenessEnabled` (no accessibility), `showOverlay` (no overlay), `useHoldToTalk` (no global hotkey)

**The nil-check pattern for booleans:**
```swift
if UserDefaults.standard.object(forKey: key) == nil { return true }
return UserDefaults.standard.bool(forKey: key)
```

`UserDefaults.bool(forKey:)` returns `false` for missing keys. But we want `enhancementEnabled` to default to `true`. The nil check distinguishes "user explicitly set false" from "never been set."

**Singleton pattern (`static let shared`)** with `private init()` — settings are inherently global (one set of preferences per app). A singleton makes this explicit rather than hiding it behind dependency injection that would always resolve to the same instance anyway.

### `Utilities/Constants.swift`

Static configuration values. Changes from macOS:

- `defaultWhisperModel = "tiny.en"` (was `"base"`) — iPhone has ~6GB RAM shared with the OS. `tiny.en` uses ~150MB, `base` uses ~300MB. On a phone that's already running WhisperKit + the app + Foundation Models, the smaller model avoids memory pressure.
- Removed all Ollama constants (URLs, paths)
- Removed clipboard delay constants (no paste dance on iOS)
- Removed overlay dimensions
- `waveformBarCount = 30` (was 20) — iPhones are wider in portrait than the macOS overlay, so more bars look better

**Why `enum` not `struct`?** An `enum` with no cases can't be instantiated. `Constants()` won't compile. This prevents someone from accidentally creating a meaningless instance. It's a compile-time guarantee that this type is purely a namespace.

### `Utilities/Permissions.swift`

iOS microphone permission wrapper. Two methods:

- `microphoneGranted` — synchronous check of current status
- `requestMicrophone()` — async wrapper around the callback-based `AVAudioApplication.requestRecordPermission`

**`withCheckedContinuation`** bridges callback-based APIs to async/await. The "checked" variant crashes in debug builds if the continuation is resumed twice (a common callback mistake). This is safer than `withUnsafeContinuation`.

### `UI/WaveformView.swift`

Pure SwiftUI — no platform-specific code. Renders audio levels as vertical bars.

**`interpolatingSpring(stiffness: 300, damping: 15)`** — a physically-modeled spring animation. Stiffness controls how fast the bar snaps to its target height. Damping controls oscillation. These values were tuned to feel responsive without bouncing.

**`max(minBarHeight, level * maxBarHeight)`** — bars never fully disappear (minimum 4pt). This gives visual continuity even during silence.

### `UI/RecordingView.swift`

The main screen. Design decisions:

**Button state machine:**
- `.idle` → blue mic icon, tappable
- `.recording` → red stop icon, tappable
- `.isProcessing` → dimmed, disabled

**Optimistic result display:** `lastResult` is set to the dictionary-processed text *before* enhancement starts. When enhancement completes, `lastResult` is updated in place. The view automatically re-renders because `AppState` is `@Observable`.

**Copy flow:** `UIPasteboard.general.string = text` is one line. On macOS, this was a 5-step "paste dance" (save clipboard → write → Cmd+V → restore). iOS is simpler because we don't inject text — we just copy it.

**Haptic feedback:** `UINotificationFeedbackGenerator.notificationOccurred(.success)` gives a subtle physical confirmation. This is important because clipboard operations are invisible — without haptics, the user doesn't know if copy worked.

**Toast pattern:** Show "Copied to clipboard" for 1.5 seconds, then auto-dismiss. Implemented with `Task.sleep` + state toggle. The toast uses `.ultraThinMaterial` for a frosted-glass effect that works on any background.

### `UI/HistoryView.swift`, `UI/DictionaryView.swift`, `UI/SettingsView.swift`

Adapted from macOS with iOS navigation patterns:

- `NavigationStack` instead of macOS's frame-based layout
- `.searchable()` modifier for iOS-native search bar in HistoryView
- `Toggle` uses iOS default style (switch) instead of macOS `.checkbox`
- `DictionaryView` uses `plus.circle.fill` icon button instead of text "Add" button (more iOS-idiomatic)
- `SettingsView` uses `Form` with sections (iOS settings pattern)

---

## Porting Decisions

### What we copied verbatim

| File | Why it works unchanged |
|---|---|
| `AudioLevelMonitor.swift` | Pure Swift math — no platform APIs |
| `TranscriptionService.swift` | WhisperKit is cross-platform. CoreML works on both. |
| `DictionaryEntry.swift` | SwiftData model — identical API on iOS and macOS |
| `WaveformView.swift` | Pure SwiftUI — renders identically |

### What we adapted

| File | What changed | Why |
|---|---|---|
| `AudioRecorder.swift` | Added AVAudioSession setup + teardown | iOS requires explicit audio session management |
| `AppState.swift` | Removed context capture, Ollama, text injection, added `lastResult`/`lastRawText` | Platform capabilities differ; need to surface result text to UI |
| `AppSettings.swift` | Dropped 5 of 7 settings | Removed features don't need settings |
| `Constants.swift` | Changed default model, removed macOS-specific values | Memory constraints, removed features |
| `EnhancementPrompts.swift` | Removed `contextHint()` and `contextPrompt` parameter | No accessibility API on iOS |
| `TranscriptionRecord.swift` | Removed `appName` field | No context awareness |
| `HistoryView.swift` | `NavigationStack`, `.searchable()`, removed appName display | iOS navigation patterns |
| `DictionaryView.swift` | `NavigationStack`, icon button, no `.checkbox` toggle | iOS UI conventions |

### What we wrote from scratch

| File | Why |
|---|---|
| `WisprCloneApp.swift` | Completely different app lifecycle (no MenuBarExtra, no AppDelegate) |
| `EnhancementService.swift` | Different LLM entirely (Foundation Models vs Ollama HTTP) |
| `RecordingView.swift` | New primary interaction (tap button vs fn key, result card vs text injection) |
| `SettingsView.swift` | Different settings, different layout |
| `Permissions.swift` | Different permission model (mic only, no accessibility) |

### What we deleted entirely

| macOS file | Why it doesn't exist on iOS |
|---|---|
| `AppDelegate.swift` | No `NSApplicationDelegate` needed |
| `OllamaService.swift` | Replaced by `EnhancementService` |
| `TextInjector.swift` | Can't inject text on iOS |
| `ClipboardManager.swift` | One-line `UIPasteboard` call, no save/restore needed |
| `AccessibilityService.swift` | No `AXUIElement` on iOS |
| `ContextProvider.swift` | No context to provide |
| `HotkeyManager.swift` | No global hotkeys on iOS |
| `OverlayView.swift` / `OverlayPanel.swift` | No floating overlay window |
| `MenuBarView.swift` | No menu bar |
| `GeneralSettingsView.swift` | Settings consolidated into one view |
| `HotkeySettingsView.swift` | No hotkeys |
| `OllamaSettingsView.swift` | No Ollama |
| `ModelSettingsView.swift` | Merged into SettingsView |

**First principle: port the architecture, not the code.** The macOS and iOS apps share the same *mental model* (state machine, service actors, observable hub) but different implementations. Trying to share code via `#if os(iOS)` conditionals would make both platforms worse.

---

## The Three Type Patterns

The codebase uses three distinct Swift type patterns, each chosen for a specific reason:

### 1. `@Observable` classes — UI-bound mutable state

**Used by:** `AppState`, `AudioRecorder`, `AudioLevelMonitor`, `AppSettings`

```swift
@Observable
final class AppState { ... }
```

**Why class, not struct?** These types have identity — there's one `AppState` and views share a reference to it. Structs are value types (copies). If `AppState` were a struct, every view would get its own copy and changes wouldn't propagate.

**Why `@Observable`, not `ObservableObject`?** `@Observable` (Swift 5.9 Observation framework) tracks property access at the call site. SwiftUI only re-renders views that actually *read* a changed property. `ObservableObject` + `@Published` re-renders any view that holds a reference, even if it doesn't use the changed property. `@Observable` is more precise, which means better performance.

**Why `final`?** These classes aren't designed for subclassing. `final` lets the compiler devirtualize method calls (direct call instead of vtable lookup). It's a micro-optimization but also communicates intent.

### 2. `actor` types — async I/O with serial access

**Used by:** `TranscriptionService`, `EnhancementService`

```swift
actor TranscriptionService { ... }
```

**Why actor?** These types do expensive async work (CoreML inference, LLM generation). An actor provides:
- **Serial execution:** Only one call runs at a time. You can't accidentally run two transcriptions simultaneously.
- **Data race safety:** Internal state is isolated. The compiler enforces `await` at every call site.
- **No manual locking:** Unlike `DispatchQueue` or `NSLock`, actors use structured concurrency. The compiler checks correctness.

**First principle: make invalid states unrepresentable.** An actor makes "two simultaneous transcriptions" impossible to express in code, rather than relying on runtime checks.

### 3. `enum` with static methods — stateless namespaces

**Used by:** `Constants`, `EnhancementPrompts`, `Permissions`, `AppSettingsKeys`

```swift
enum Constants {
    static let appName = "WisprClone"
    ...
}
```

**Why enum with no cases?** It can't be instantiated. `let c = Constants()` won't compile. This is a zero-cost namespace — the compiler inlines all access, and there's no runtime object.

**Why not a plain struct?** A struct could accidentally be instantiated. A caseless enum makes the "namespace only" intent explicit and compiler-enforced.

---

## Audio Capture

### The signal chain

```
iPhone Microphone
    │ (hardware: analog → digital, typically 48kHz stereo)
    ▼
AVAudioEngine.inputNode
    │ (software: delivers PCM buffers in mic's native format)
    ▼
installTap(bufferSize: 4096)
    │ (callback fires ~10x/sec with ~4096-sample buffers)
    ├──────────────────────────┐
    ▼                          ▼
calculateRMS()            AVAudioConverter
    │                          │
    ▼                          ▼
onLevelUpdate callback    16kHz mono Float32 buffer
    │                          │
    ▼                          ▼
Waveform UI               audioSamples array
                               │
                               ▼
                          (on stop) return to AppState
                               │
                               ▼
                          WhisperKit.transcribe()
```

### Why 16kHz?

Whisper was trained on 16kHz audio. The Nyquist theorem says 16kHz sampling can represent frequencies up to 8kHz. Human speech fundamentals range from 85Hz–255Hz, with consonant harmonics up to ~4kHz. 16kHz captures everything speech recognition needs while being 3x smaller than 48kHz.

### Why mono?

Whisper expects mono input. Stereo doesn't help speech recognition — both channels hear the same voice from the same microphone. Converting to mono halves the data size.

### Why Float32?

CoreML operates on floats. WhisperKit's `transcribe(audioArray:)` expects `[Float]`. Integer PCM formats (Int16, Int32) would require conversion at transcription time. By converting upfront during recording, we avoid a second conversion pass.

### Buffer size choice (4096)

4096 samples at 48kHz = ~85ms of audio per callback. This is a balance:
- **Smaller buffers** (512, 1024) → more frequent callbacks → higher CPU overhead, smoother waveform
- **Larger buffers** (8192, 16384) → fewer callbacks → lower overhead, choppier waveform
- **4096** → ~10 callbacks/second → smooth enough for 60fps waveform with minimal overhead

---

## Transcription

### WhisperKit internals (simplified)

```
[Float] audio samples (16kHz mono)
    │
    ▼
Log-mel spectrogram (80 mel bins × time frames)
    │ (Short-Time Fourier Transform → mel filterbank → log scale)
    ▼
Encoder (CoreML model, ~5 transformer layers for tiny)
    │ (converts spectrogram to latent representations)
    ▼
Decoder (CoreML model, autoregressive token generation)
    │ (predicts tokens one at a time, using encoder output + previous tokens)
    ▼
Token IDs → Tokenizer → Text string
```

### Model size tradeoffs

| Model | Parameters | Size on disk | RAM usage | Latency (iPhone 15 Pro) | Accuracy |
|---|---|---|---|---|---|
| `tiny.en` | 39M | ~75MB | ~150MB | ~0.3–0.5s | Good for clear English |
| `base` | 74M | ~140MB | ~300MB | ~0.5–1.0s | Better with accents/noise |
| `small` | 244M | ~460MB | ~700MB | ~1.5–3.0s | Best accuracy, but slow |

We default to `tiny.en` because the latency budget demands <1s for transcription. The `.en` suffix means English-only, which removes the language detection head and speeds up inference.

### Temperature and fallback

`temperature: 0.0` means greedy decoding — always pick the highest-probability token. This is deterministic and fast. But sometimes greedy decoding fails (loops, repetition). `temperatureFallbackCount: 3` means: if confidence is low, retry with temperature 0.2, 0.4, 0.6 (adding randomness to escape local optima).

---

## Enhancement

### Why Apple Foundation Models instead of a local server?

| Approach | Pros | Cons |
|---|---|---|
| Ollama (macOS approach) | Full model control, any model | Requires running server, desktop only |
| OpenAI/Anthropic API | Most capable models | Requires internet, latency, cost, privacy |
| Apple Foundation Models | On-device, free, no internet, private | Only on A17 Pro+, limited model capability |
| No enhancement | Simplest, fastest | Filler words, bad punctuation |

Apple Foundation Models wins for iOS because:
1. **Privacy** — audio never leaves the device
2. **Latency** — no network round-trip
3. **Cost** — free, no API key
4. **Offline** — works in airplane mode

The tradeoff is limited availability (A17 Pro+, iOS 26+) and less capable models. We handle this with graceful degradation.

### The availability dance

```swift
#if canImport(FoundationModels)    // Compile-time: SDK check
import FoundationModels
#endif

func enhance(...) async throws -> String {
    #if canImport(FoundationModels)  // Compile-time: code exists?
    if #available(iOS 26.0, *) {     // Runtime: OS supports it?
        guard SystemLanguageModel.default.availability == .available else {
            return text              // Runtime: user has it enabled?
        }
        // ... use the API ...
    }
    #endif
    return text                      // Fallback: return unmodified
}
```

Three layers of checking because three things can independently be missing:
1. The Xcode SDK might predate Foundation Models → `#if canImport`
2. The iPhone might run iOS 17–25 → `if #available`
3. The user might have Apple Intelligence disabled → `.availability` check

**First principle: handle absence at every level where it can occur.** Each check catches a different failure mode. Missing any one of them causes either a compile error, a runtime crash, or a silent malfunction.

---

## Data Persistence

### SwiftData architecture

```
ModelContainer (created once in WisprCloneApp)
    │
    ▼
ModelContext (injected into SwiftUI environment)
    │
    ├── TranscriptionRecord (history entries)
    │   └── @Query in HistoryView (auto-updating)
    │
    └── DictionaryEntry (personal dictionary)
        └── @Query in DictionaryView (auto-updating)
```

**`@Query` macro** generates a `FetchDescriptor` that re-executes whenever the underlying data changes. This means `HistoryView` automatically shows new entries after a transcription completes — no manual refresh needed.

**`ModelContext` is passed to `AppState` via `onAppear`** because `AppState` needs to query dictionary entries and insert history records during the pipeline. It can't use `@Query` (that's a SwiftUI property wrapper) or `@Environment` (it's not a view).

**First principle: let the framework manage reactivity.** `@Query` is a declarative subscription. We say "give me all records sorted by timestamp" and SwiftData handles the rest — including re-fetching when the underlying store changes. Manual notification/refresh mechanisms are a common source of bugs.

---

## UI Architecture

### Why TabView with 4 tabs?

The macOS app uses a MenuBarExtra (menu bar icon) with a settings window. iOS has no menu bar. The standard iOS pattern for apps with 3-5 top-level sections is a TabView.

- **Record** — the primary action (first tab, default)
- **History** — review past transcriptions
- **Dictionary** — manage corrections
- **Settings** — configure model and enhancement

### View → AppState binding

```swift
struct RecordingView: View {
    @Bindable var appState: AppState
    ...
}
```

`@Bindable` creates two-way bindings to `@Observable` properties. When `appState.pipelineState` changes, the view re-renders. When the view calls `appState.startRecording()`, the state machine advances.

**No ViewModel layer.** In many architectures, a ViewModel mediates between the View and the Model. Here, `AppState` *is* the ViewModel — it's an `@Observable` class that views bind to directly. Adding a separate ViewModel would be an unnecessary abstraction that duplicates state and adds indirection.

**First principle: only add abstraction layers that earn their complexity.** An extra layer is justified when it decouples things that change independently. Here, the pipeline logic and the UI that displays it change together — separating them would create sync bugs for no benefit.

---

## Graceful Degradation

The app is designed to work on a spectrum of devices:

| Device | Whisper | Enhancement | Experience |
|---|---|---|---|
| iPhone 15 Pro, iOS 26+ | Yes | Yes (Foundation Models) | Full: raw text + enhanced text |
| iPhone 15 Pro, iOS 17–25 | Yes | No (OS too old) | Good: raw text only |
| iPhone 12, iOS 17+ | Yes | No (no A17 Pro) | Good: raw text only |
| Any iPhone, no mic permission | No | N/A | Error message |

Every service checks availability before use and falls back silently:

```swift
// EnhancementService: returns unmodified text if unavailable
guard SystemLanguageModel.default.availability == .available else {
    return text
}

// AppState: skips enhancement if not available
if settings.enhancementEnabled && enhancementAvailable {
    // enhance
}
// falls through to use processedText as-is

// TranscriptionService: throws, AppState catches and shows error
do {
    rawText = try await transcriptionService.transcribe(samples: samples)
} catch {
    pipelineState = .error("Transcription failed: ...")
}
```

**First principle: partial functionality beats total failure.** A user on an older iPhone still gets transcription. They just don't get LLM cleanup. The core value proposition (speech → text) works everywhere.

---

## Latency Budget

| Stage | Target | Mechanism |
|---|---|---|
| Tap stop → raw text visible | <1s | WhisperKit `tiny.en` on Apple Neural Engine |
| Raw text → enhanced text | ~1s | Apple Foundation Models on-device |
| Total perceived latency | <1s | Show raw text immediately, enhance async |
| Copy to clipboard | ~0ms | `UIPasteboard.general.string = text` |

The key insight: **perceived latency is the time until the user sees *something useful***. By showing raw text immediately and enhancing in the background, we cut perceived latency in half.

Compare with the macOS app, which must wait for Ollama before injecting text (the user sees nothing until the full pipeline completes). iOS's "show then improve" pattern is actually a better UX despite having fewer capabilities.

---

## Dependency Choices

### WhisperKit (only external dependency)

**What it does:** On-device speech-to-text using Apple's CoreML runtime.

**Why not Apple's built-in Speech framework?** `SFSpeechRecognizer` requires an internet connection for best results and has usage quotas. WhisperKit runs fully offline with no quotas.

**Why not a cloud API (OpenAI Whisper, Deepgram)?** Latency (network round-trip), cost (per-minute pricing), privacy (audio leaves device), and offline support.

**Version pinning:** `from: "0.9.0"` resolves to 0.15.0. We use a minimum version rather than exact pin to get bug fixes automatically.

### No KeyboardShortcuts, no LaunchAtLogin

These are macOS-only packages for global hotkeys and login items. iOS has no equivalent concepts.

### Apple Foundation Models (system framework)

Not a SPM dependency — it ships with iOS 26. `import FoundationModels` is like `import UIKit`. No version to manage, no download, no compatibility matrix. This is the ideal kind of dependency: zero operational overhead.

**First principle: the best dependency is the one you don't have.** Every external dependency is a liability — it can break, be abandoned, conflict with other packages, or introduce security vulnerabilities. System frameworks are maintained by the platform vendor and tested against every OS release. We have one external dependency (WhisperKit) because there's no system equivalent. Everything else uses system frameworks.
