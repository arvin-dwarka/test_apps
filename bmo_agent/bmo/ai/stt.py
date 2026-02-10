"""Speech-to-text via mlx-whisper (Phase 3).

Uses Apple Silicon optimized Whisper for fast transcription.
Records audio via sounddevice with push-to-talk or silence detection.
"""

import tempfile
import threading

import numpy as np

from bmo.config import STT_MODEL, STT_SAMPLE_RATE, SILENCE_THRESHOLD, SILENCE_DURATION, MAX_RECORD_SECONDS

# Lazy-loaded to avoid import cost when STT isn't used
_whisper = None


def _get_whisper():
    """Lazy-load mlx_whisper to avoid startup cost."""
    global _whisper
    if _whisper is None:
        import mlx_whisper
        _whisper = mlx_whisper
    return _whisper


def transcribe(audio_array: np.ndarray, sample_rate: int = STT_SAMPLE_RATE) -> str:
    """Transcribe audio array to text using mlx-whisper.

    Args:
        audio_array: numpy array of audio samples (float32, mono).
        sample_rate: Sample rate of the audio.

    Returns:
        Transcribed text string.
    """
    whisper = _get_whisper()

    # Whisper expects float32 mono audio
    if audio_array.dtype != np.float32:
        audio_array = audio_array.astype(np.float32)

    # Flatten to mono if stereo
    if audio_array.ndim > 1:
        audio_array = audio_array.mean(axis=1)

    result = whisper.transcribe(
        audio_array,
        path_or_hf_repo=STT_MODEL,
        language="en",
    )
    return result.get("text", "").strip()


def record_audio(stop_on_silence: bool = True) -> np.ndarray | None:
    """Record audio from the microphone.

    Args:
        stop_on_silence: If True, automatically stop after silence is detected.
            If False, record until Enter is pressed.

    Returns:
        numpy array of recorded audio, or None if nothing was recorded.
    """
    import sounddevice as sd

    print("   🎙️  Recording... (press Enter to stop)")
    chunks: list[np.ndarray] = []
    recording = True
    silence_samples = 0
    samples_for_silence = int(SILENCE_DURATION * STT_SAMPLE_RATE)

    def stop_callback():
        nonlocal recording
        input()  # Wait for Enter
        recording = False

    # Start a thread to listen for Enter key
    stop_thread = threading.Thread(target=stop_callback, daemon=True)
    stop_thread.start()

    with sd.InputStream(
        samplerate=STT_SAMPLE_RATE,
        channels=1,
        dtype="float32",
        blocksize=1024,
    ) as stream:
        total_samples = 0
        max_samples = MAX_RECORD_SECONDS * STT_SAMPLE_RATE

        while recording and total_samples < max_samples:
            chunk, _ = stream.read(1024)
            chunks.append(chunk.copy())
            total_samples += len(chunk)

            # Silence detection
            if stop_on_silence:
                rms = np.sqrt(np.mean(chunk**2))
                if rms < SILENCE_THRESHOLD:
                    silence_samples += len(chunk)
                    if silence_samples >= samples_for_silence and total_samples > STT_SAMPLE_RATE:
                        # Only stop on silence if we've recorded at least 1 second
                        print("   (silence detected)")
                        break
                else:
                    silence_samples = 0

    print("   ⏹️  Recording stopped.")

    if not chunks:
        return None

    audio = np.concatenate(chunks, axis=0).flatten()

    # Check if the recording has actual audio content
    if np.sqrt(np.mean(audio**2)) < SILENCE_THRESHOLD / 2:
        return None

    return audio


def record_and_transcribe() -> str:
    """Record audio and transcribe it. Convenience wrapper.

    Returns:
        Transcribed text, or empty string if nothing was recorded.
    """
    audio = record_audio()
    if audio is None:
        return ""
    return transcribe(audio)
