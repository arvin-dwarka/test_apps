"""Tool: Get system information (CPU, memory, battery)."""

TOOL_SPEC = {
    "type": "function",
    "function": {
        "name": "get_system_info",
        "description": "Get system information including CPU usage, memory usage, disk usage, and battery status.",
        "parameters": {
            "type": "object",
            "properties": {},
            "required": [],
        },
    },
}


def execute() -> str:
    """Return current system information."""
    try:
        import psutil
    except ImportError:
        return "Error: psutil is not installed. Run: pip install psutil"

    import platform

    info = []

    # System
    info.append(f"System: {platform.system()} {platform.machine()}")
    info.append(f"macOS: {platform.mac_ver()[0]}")

    # CPU
    info.append(f"CPU Usage: {psutil.cpu_percent(interval=0.5)}%")
    info.append(f"CPU Cores: {psutil.cpu_count()} ({psutil.cpu_count(logical=False)} physical)")

    # Memory
    mem = psutil.virtual_memory()
    info.append(f"Memory: {mem.used / (1024**3):.1f} GB / {mem.total / (1024**3):.1f} GB ({mem.percent}%)")

    # Disk
    disk = psutil.disk_usage("/")
    info.append(f"Disk: {disk.used / (1024**3):.0f} GB / {disk.total / (1024**3):.0f} GB ({disk.percent}%)")

    # Battery
    battery = psutil.sensors_battery()
    if battery:
        status = "charging" if battery.power_plugged else "on battery"
        info.append(f"Battery: {battery.percent}% ({status})")

    return "\n".join(info)
