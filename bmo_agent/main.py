#!/usr/bin/env python3
"""BMO Agent — Mac Desktop AI Companion.

Usage:
    python main.py              # Text-only mode (Phase 1)
    python main.py --tts        # With text-to-speech (Phase 2)
    python main.py --voice      # With TTS + push-to-talk STT (Phase 3)
"""

import argparse
import sys


def main():
    parser = argparse.ArgumentParser(description="BMO Agent — your desktop AI companion")
    parser.add_argument(
        "--no-tts",
        action="store_true",
        help="Disable text-to-speech output",
    )
    parser.add_argument(
        "--voice",
        action="store_true",
        help="Enable voice input (push-to-talk via mlx-whisper)",
    )
    args = parser.parse_args()

    # Check Python version
    if sys.version_info < (3, 10):
        print("BMO requires Python 3.10 or later.")
        sys.exit(1)

    from bmo.app import BMOApp

    app = BMOApp(
        enable_tts=not args.no_tts,
        enable_stt=args.voice,
    )
    app.run()


if __name__ == "__main__":
    main()
