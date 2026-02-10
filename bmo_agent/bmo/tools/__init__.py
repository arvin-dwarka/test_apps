"""Tool registry — discovers and exposes all available tools for the agent loop."""

from bmo.tools.datetime_tool import TOOL_SPEC as datetime_spec, execute as datetime_execute
from bmo.tools.web_search import TOOL_SPEC as web_search_spec, execute as web_search_execute
from bmo.tools.camera import TOOL_SPEC as camera_spec, execute as camera_execute
from bmo.tools.screenshot import TOOL_SPEC as screenshot_spec, execute as screenshot_execute
from bmo.tools.system_info import TOOL_SPEC as system_info_spec, execute as system_info_execute
from bmo.tools.weather import TOOL_SPEC as weather_spec, execute as weather_execute

# Registry: maps tool name → (ollama tool spec, execute function)
TOOL_REGISTRY: dict = {
    "get_current_datetime": (datetime_spec, datetime_execute),
    "web_search": (web_search_spec, web_search_execute),
    "capture_camera": (camera_spec, camera_execute),
    "take_screenshot": (screenshot_spec, screenshot_execute),
    "get_system_info": (system_info_spec, system_info_execute),
    "get_weather": (weather_spec, weather_execute),
}


def get_all_tool_specs() -> list[dict]:
    """Return Ollama-formatted tool specs for all registered tools."""
    return [spec for spec, _ in TOOL_REGISTRY.values()]


def execute_tool(name: str, arguments: dict) -> str:
    """Execute a tool by name with the given arguments. Returns result as string."""
    if name not in TOOL_REGISTRY:
        return f"Error: Unknown tool '{name}'"
    _, execute_fn = TOOL_REGISTRY[name]
    try:
        return execute_fn(**arguments)
    except Exception as e:
        return f"Error executing {name}: {e}"
