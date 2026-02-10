"""Tool: Get current date and time."""

from datetime import datetime

TOOL_SPEC = {
    "type": "function",
    "function": {
        "name": "get_current_datetime",
        "description": "Get the current date, time, and day of the week.",
        "parameters": {
            "type": "object",
            "properties": {},
            "required": [],
        },
    },
}


def execute() -> str:
    """Return the current date and time."""
    now = datetime.now()
    return now.strftime("%A, %B %d, %Y at %I:%M %p")
