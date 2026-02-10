"""Thin wrapper around Ollama for LLM chat and vision."""

import ollama

from bmo.config import TEXT_MODEL, VISION_MODEL


def chat(messages: list[dict], model: str = TEXT_MODEL, tools: list | None = None) -> dict:
    """Send a chat request to Ollama. Returns the full response dict."""
    kwargs = {"model": model, "messages": messages}
    if tools:
        kwargs["tools"] = tools
    return ollama.chat(**kwargs)


def describe_image(image_bytes: bytes, prompt: str = "Describe what you see in this image.") -> str:
    """Send an image to the vision model and get a text description."""
    response = ollama.chat(
        model=VISION_MODEL,
        messages=[
            {
                "role": "user",
                "content": prompt,
                "images": [image_bytes],
            }
        ],
    )
    return response["message"]["content"]


def check_ollama() -> bool:
    """Check if Ollama is running and accessible."""
    try:
        ollama.list()
        return True
    except Exception:
        return False


def check_model(model: str) -> bool:
    """Check if a specific model is available in Ollama."""
    try:
        models = ollama.list()
        available = [m.model for m in models.models]
        # Check both exact match and prefix match (e.g. "llama3.1:8b" matches "llama3.1:8b-...")
        return any(model in name or name.startswith(model.split(":")[0]) for name in available)
    except Exception:
        return False
