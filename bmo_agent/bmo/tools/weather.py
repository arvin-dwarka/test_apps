"""Tool: Get weather using Open-Meteo API (no API key needed)."""

import requests

from bmo.config import WEATHER_API_BASE, GEOCODING_API_BASE

TOOL_SPEC = {
    "type": "function",
    "function": {
        "name": "get_weather",
        "description": "Get the current weather for a location. Provide a city name.",
        "parameters": {
            "type": "object",
            "properties": {
                "location": {
                    "type": "string",
                    "description": "City name (e.g. 'San Francisco', 'Tokyo', 'London').",
                },
            },
            "required": ["location"],
        },
    },
}


def _geocode(location: str) -> tuple[float, float, str] | None:
    """Look up latitude/longitude for a location name."""
    resp = requests.get(
        f"{GEOCODING_API_BASE}/search",
        params={"name": location, "count": 1, "language": "en"},
        timeout=10,
    )
    resp.raise_for_status()
    data = resp.json()

    results = data.get("results", [])
    if not results:
        return None

    r = results[0]
    name = f"{r.get('name', location)}, {r.get('country', '')}"
    return r["latitude"], r["longitude"], name


def _weather_code_to_text(code: int) -> str:
    """Convert WMO weather code to human-readable text."""
    codes = {
        0: "clear sky", 1: "mainly clear", 2: "partly cloudy", 3: "overcast",
        45: "foggy", 48: "depositing rime fog",
        51: "light drizzle", 53: "moderate drizzle", 55: "dense drizzle",
        61: "slight rain", 63: "moderate rain", 65: "heavy rain",
        71: "slight snow", 73: "moderate snow", 75: "heavy snow",
        80: "slight rain showers", 81: "moderate rain showers", 82: "violent rain showers",
        85: "slight snow showers", 86: "heavy snow showers",
        95: "thunderstorm", 96: "thunderstorm with slight hail", 99: "thunderstorm with heavy hail",
    }
    return codes.get(code, f"unknown ({code})")


def execute(location: str) -> str:
    """Get current weather for a location."""
    try:
        geo = _geocode(location)
        if not geo:
            return f"Could not find location: {location}"

        lat, lon, name = geo

        resp = requests.get(
            f"{WEATHER_API_BASE}/forecast",
            params={
                "latitude": lat,
                "longitude": lon,
                "current": "temperature_2m,relative_humidity_2m,apparent_temperature,weather_code,wind_speed_10m",
                "temperature_unit": "fahrenheit",
                "wind_speed_unit": "mph",
            },
            timeout=10,
        )
        resp.raise_for_status()
        data = resp.json()

        current = data["current"]
        temp = current["temperature_2m"]
        feels = current["apparent_temperature"]
        humidity = current["relative_humidity_2m"]
        wind = current["wind_speed_10m"]
        condition = _weather_code_to_text(current["weather_code"])

        return (
            f"Weather in {name}:\n"
            f"  Condition: {condition}\n"
            f"  Temperature: {temp}°F (feels like {feels}°F)\n"
            f"  Humidity: {humidity}%\n"
            f"  Wind: {wind} mph"
        )

    except requests.RequestException as e:
        return f"Error fetching weather: {e}"
    except (KeyError, IndexError) as e:
        return f"Error parsing weather data: {e}"
