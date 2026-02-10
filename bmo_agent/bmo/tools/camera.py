"""Tool: Capture image from camera and describe it using vision model."""

TOOL_SPEC = {
    "type": "function",
    "function": {
        "name": "capture_camera",
        "description": "Take a photo using the computer's camera and describe what is seen. Use this when the user asks you to look at something or wants you to see something.",
        "parameters": {
            "type": "object",
            "properties": {
                "prompt": {
                    "type": "string",
                    "description": "What to focus on when describing the image (default: general description).",
                },
            },
            "required": [],
        },
    },
}


def execute(prompt: str = "Describe what you see in this image.") -> str:
    """Capture a photo from the camera and describe it with the vision model."""
    try:
        import cv2
    except ImportError:
        return "Error: opencv-python is not installed. Run: pip install opencv-python"

    from bmo.ai.llm import describe_image

    # Open the default camera
    cap = cv2.VideoCapture(0)
    if not cap.isOpened():
        return "Error: Could not open camera. Check permissions in System Settings > Privacy > Camera."

    try:
        # Read a few frames to let the camera warm up (auto-exposure)
        for _ in range(5):
            cap.read()

        ret, frame = cap.read()
        if not ret:
            return "Error: Could not capture image from camera."

        # Encode frame as JPEG bytes
        _, buffer = cv2.imencode(".jpg", frame)
        image_bytes = buffer.tobytes()

        # Send to vision model
        description = describe_image(image_bytes, prompt)
        return description

    finally:
        cap.release()
