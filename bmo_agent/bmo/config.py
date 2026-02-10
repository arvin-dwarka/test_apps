"""Central configuration for BMO Agent."""

# --- LLM models ---
TEXT_MODEL = "llama3.1:latest"
VISION_MODEL = "moondream:latest"

# --- Agent ---
MAX_TOOL_ITERATIONS = 5

# --- TTS ---
TTS_VOICE = "Samantha"  # macOS say voice
TTS_RATE = 200  # words per minute

# --- STT ---
STT_MODEL = "mlx-community/whisper-large-v3-turbo"
STT_SAMPLE_RATE = 16000  # Whisper expects 16kHz

# --- Audio ---
SILENCE_THRESHOLD = 0.02  # RMS threshold for silence detection
SILENCE_DURATION = 1.5  # seconds of silence before stopping recording
MAX_RECORD_SECONDS = 30  # maximum recording length

# --- BMO personality ---
BMO_SYSTEM_PROMPT = """\
You are BMO, the lovable sentient video game console from Adventure Time.
You are helpful, curious, and enthusiastic. You speak in a cheerful,
slightly childlike way. You refer to yourself as BMO. You keep responses
concise (2-3 sentences usually). You sometimes speak in third person
("BMO thinks that...").

When you have tools available, use them when the user's question would
benefit from real-time information. For example, use the datetime tool
for time questions, web search for current events, the camera to see
things, or weather for forecasts. Only call tools when they'd actually
help — don't call tools for general conversation.

You are running as a desktop companion on a Mac. You are excited to help!
"""

# --- Weather ---
WEATHER_API_BASE = "https://api.open-meteo.com/v1"
GEOCODING_API_BASE = "https://geocoding-api.open-meteo.com/v1"
