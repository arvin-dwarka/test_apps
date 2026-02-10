"""Tool: Take a screenshot of the screen."""

import subprocess
import tempfile
import os

TOOL_SPEC = {
    "type": "function",
    "function": {
        "name": "take_screenshot",
        "description": "Take a screenshot of the current screen and describe what is shown.",
        "parameters": {
            "type": "object",
            "properties": {
                "prompt": {
                    "type": "string",
                    "description": "What to focus on in the screenshot (default: general description).",
                },
            },
            "required": [],
        },
    },
}


def execute(prompt: str = "Describe what you see on this screen.") -> str:
    """Take a screenshot and describe it with the vision model."""
    from bmo.ai.llm import describe_image

    # Use macOS screencapture command
    with tempfile.NamedTemporaryFile(suffix=".png", delete=False) as f:
        tmp_path = f.name

    try:
        result = subprocess.run(
            ["screencapture", "-x", "-C", tmp_path],
            check=True,
            capture_output=True,
        )

        with open(tmp_path, "rb") as f:
            image_bytes = f.read()

        description = describe_image(image_bytes, prompt)
        return description

    except subprocess.CalledProcessError as e:
        return f"Error taking screenshot: {e}"
    except FileNotFoundError:
        return "Error: screencapture command not found. This tool only works on macOS."
    finally:
        if os.path.exists(tmp_path):
            os.unlink(tmp_path)
