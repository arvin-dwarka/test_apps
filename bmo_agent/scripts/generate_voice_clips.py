#!/usr/bin/env python3
"""Pre-generate randomized personality voice clips for BMO.

These clips play during state transitions to add personality.
Uses macOS 'say' command to generate AIFF files.

Usage: python scripts/generate_voice_clips.py
"""

import subprocess
import os

# Voice clips organized by event
CLIPS = {
    "greeting": [
        "Hello! BMO is here!",
        "Hi friend! What can BMO do for you?",
        "BMO is ready to play!",
    ],
    "listening": [
        "BMO is listening!",
        "Go ahead!",
        "Tell BMO!",
    ],
    "thinking": [
        "Hmm, let BMO think...",
        "Processing...",
        "BMO is figuring this out!",
        "One moment please!",
    ],
    "tool_use": [
        "Ooh, BMO knows how to do this!",
        "Let BMO check something!",
        "On it!",
    ],
    "done": [
        "There you go!",
        "BMO did it!",
        "Here is what BMO found!",
    ],
    "error": [
        "Oops! BMO got confused.",
        "Oh no, something went wrong!",
        "BMO made a mistake. Sorry!",
    ],
    "farewell": [
        "Goodbye friend!",
        "See you later! BMO will miss you!",
        "Bye bye! BMO had fun!",
    ],
}

VOICE = "Samantha"
RATE = 200
OUTPUT_DIR = os.path.join(os.path.dirname(__file__), "..", "assets", "voices")


def main():
    os.makedirs(OUTPUT_DIR, exist_ok=True)

    total = sum(len(clips) for clips in CLIPS.values())
    generated = 0

    for category, phrases in CLIPS.items():
        category_dir = os.path.join(OUTPUT_DIR, category)
        os.makedirs(category_dir, exist_ok=True)

        for i, phrase in enumerate(phrases, 1):
            output_file = os.path.join(category_dir, f"{category}_{i:02d}.aiff")
            subprocess.run(
                ["say", "-v", VOICE, "-r", str(RATE), "-o", output_file, phrase],
                check=True,
            )
            generated += 1
            print(f"  [{generated}/{total}] {category}/{category}_{i:02d}.aiff — \"{phrase}\"")

    print(f"\n✅ Generated {generated} voice clips in {OUTPUT_DIR}")


if __name__ == "__main__":
    main()
