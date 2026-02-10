"""Tests for individual tools.

These tests verify tool execution without requiring external services.
"""

from unittest.mock import patch, MagicMock

from bmo.tools import get_all_tool_specs, execute_tool, TOOL_REGISTRY


def test_all_tools_registered():
    """All expected tools are in the registry."""
    expected = {
        "get_current_datetime",
        "web_search",
        "capture_camera",
        "take_screenshot",
        "get_system_info",
        "get_weather",
    }
    assert set(TOOL_REGISTRY.keys()) == expected


def test_tool_specs_are_valid():
    """All tool specs have the required Ollama format."""
    specs = get_all_tool_specs()
    for spec in specs:
        assert spec["type"] == "function"
        assert "function" in spec
        func = spec["function"]
        assert "name" in func
        assert "description" in func
        assert "parameters" in func


def test_datetime_tool():
    """Datetime tool returns a formatted date string."""
    result = execute_tool("get_current_datetime", {})
    # Should contain day of week and time
    assert any(day in result for day in [
        "Monday", "Tuesday", "Wednesday", "Thursday",
        "Friday", "Saturday", "Sunday",
    ])


def test_unknown_tool():
    """Unknown tool returns an error message."""
    result = execute_tool("nonexistent_tool", {})
    assert "Error" in result
    assert "Unknown tool" in result


@patch("duckduckgo_search.DDGS")
def test_web_search_tool(mock_ddgs_class):
    """Web search tool returns formatted results."""
    mock_ddgs = MagicMock()
    mock_ddgs.__enter__ = MagicMock(return_value=mock_ddgs)
    mock_ddgs.__exit__ = MagicMock(return_value=False)
    mock_ddgs.text.return_value = [
        {"title": "Test Result", "body": "Test body", "href": "https://example.com"},
    ]
    mock_ddgs_class.return_value = mock_ddgs

    result = execute_tool("web_search", {"query": "test query"})
    assert "Test Result" in result
    assert "Test body" in result


def test_system_info_tool():
    """System info tool returns system stats (uses real psutil)."""
    result = execute_tool("get_system_info", {})
    assert "CPU" in result
    assert "Memory" in result
    assert "System" in result


@patch("bmo.tools.weather.requests.get")
def test_weather_tool(mock_get):
    """Weather tool returns formatted weather data."""
    # Mock geocoding response
    geo_response = MagicMock()
    geo_response.json.return_value = {
        "results": [{"latitude": 37.7749, "longitude": -122.4194, "name": "San Francisco", "country": "US"}]
    }
    geo_response.raise_for_status = MagicMock()

    # Mock weather response
    weather_response = MagicMock()
    weather_response.json.return_value = {
        "current": {
            "temperature_2m": 65.0,
            "apparent_temperature": 63.0,
            "relative_humidity_2m": 70,
            "weather_code": 2,
            "wind_speed_10m": 12.0,
        }
    }
    weather_response.raise_for_status = MagicMock()

    mock_get.side_effect = [geo_response, weather_response]

    result = execute_tool("get_weather", {"location": "San Francisco"})
    assert "San Francisco" in result
    assert "65" in result
    assert "partly cloudy" in result
