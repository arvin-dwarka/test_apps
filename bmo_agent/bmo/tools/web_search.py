"""Tool: Web search via DuckDuckGo (no API key needed)."""

TOOL_SPEC = {
    "type": "function",
    "function": {
        "name": "web_search",
        "description": "Search the web using DuckDuckGo. Use this for current events, facts, or anything that needs up-to-date information.",
        "parameters": {
            "type": "object",
            "properties": {
                "query": {
                    "type": "string",
                    "description": "The search query.",
                },
                "max_results": {
                    "type": "integer",
                    "description": "Maximum number of results to return (default 3).",
                },
            },
            "required": ["query"],
        },
    },
}


def execute(query: str, max_results: int = 3) -> str:
    """Search DuckDuckGo and return formatted results."""
    from duckduckgo_search import DDGS

    try:
        with DDGS() as ddgs:
            results = list(ddgs.text(query, max_results=max_results))

        if not results:
            return "No results found."

        formatted = []
        for r in results:
            formatted.append(f"- {r['title']}: {r['body']}\n  URL: {r['href']}")
        return "\n\n".join(formatted)

    except Exception as e:
        return f"Search error: {e}"
