# test_apps

A collection of prototype apps I'm building to learn new technologies, frameworks, and platforms. Mostly vibe coded.

## Projects

### bmo_agent
A desktop AI companion inspired by BMO from Adventure Time. Uses Ollama for local LLM, MLX Whisper for speech-to-text, and macOS `say` for text-to-speech. Includes tools for camera capture, web search, weather, and system info.

**Stack:** Python, Ollama, MLX Whisper, OpenCV

### flappybird
A Flappy Bird clone for Android with sprite rendering, pipe generation, collision detection, and sound.

**Stack:** Kotlin, Android SDK, Gradle

### wispr
A macOS voice-to-text app inspired by [Wispr](https://wispr.com). Runs entirely on-device using WhisperKit for transcription and Ollama for text enhancement. Features a menu bar overlay, global hotkeys, context-aware dictation, and a personal dictionary.

**Stack:** Swift, SwiftUI, WhisperKit, Ollama, CoreML

### wispr-ios
iOS port of the Wispr clone. Swaps Ollama for Apple Foundation Models and adapts the UI for mobile. Supports on-device transcription, text enhancement, history, and a personal dictionary.

**Stack:** Swift, SwiftUI, WhisperKit, Apple Foundation Models, SwiftData
