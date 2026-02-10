"""Text-to-speech via macOS 'say' command (Phase 2).

Zero dependencies — uses the built-in macOS speech synthesizer.
Can be upgraded to Kokoro TTS in Phase 6 for a better voice.
"""

import subprocess
import re

from bmo.config import TTS_VOICE, TTS_RATE


def speak(text: str, voice: str = TTS_VOICE, rate: int = TTS_RATE) -> None:
    """Speak text aloud using macOS say command.

    Args:
        text: The text to speak.
        voice: macOS voice name (e.g. "Samantha", "Alex", "Zarvox").
        rate: Words per minute.
    """
    # Clean text for speech: remove emojis and markdown-style formatting
    clean = _clean_for_speech(text)
    if not clean.strip():
        return

    subprocess.run(
        ["say", "-v", voice, "-r", str(rate), clean],
        check=False,
    )


def speak_async(text: str, voice: str = TTS_VOICE, rate: int = TTS_RATE) -> subprocess.Popen:
    """Start speaking in the background. Returns the Popen object for control."""
    clean = _clean_for_speech(text)
    if not clean.strip():
        return None

    return subprocess.Popen(
        ["say", "-v", voice, "-r", str(rate), clean],
    )


def stop_speaking() -> None:
    """Kill any running say processes."""
    subprocess.run(["killall", "say"], check=False, capture_output=True)


def list_voices() -> list[str]:
    """List available macOS voices."""
    result = subprocess.run(
        ["say", "-v", "?"], capture_output=True, text=True, check=False
    )
    voices = []
    for line in result.stdout.strip().split("\n"):
        if line:
            # Format: "Name    lang  # description"
            name = line.split()[0]
            voices.append(name)
    return voices


def _clean_for_speech(text: str) -> str:
    """Remove emojis, markdown formatting, and other non-speech content."""
    # Remove emoji characters
    text = re.sub(
        r"[\U0001f600-\U0001f64f\U0001f300-\U0001f5ff\U0001f680-\U0001f6ff"
        r"\U0001f1e0-\U0001f1ff\U00002702-\U000027b0\U0000fe0f\U0000200d"
        r"\U00002600-\U000026ff\U00002700-\U000027bf]+",
        "",
        text,
    )
    # Remove markdown bold/italic
    text = re.sub(r"\*{1,3}(.*?)\*{1,3}", r"\1", text)
    # Remove markdown links [text](url) → text
    text = re.sub(r"\[(.*?)\]\(.*?\)", r"\1", text)
    # Remove code blocks
    text = re.sub(r"`{1,3}.*?`{1,3}", "", text, flags=re.DOTALL)
    return text.strip()
