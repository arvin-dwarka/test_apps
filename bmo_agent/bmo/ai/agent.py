"""The agentic tool-use loop — the core of BMO's intelligence.

This is intentionally kept simple (~50 lines of core logic) to make the
agent pattern easy to understand. No frameworks, no abstractions.

The loop:
    1. Send user message + available tools to the LLM
    2. If the LLM wants to call a tool → execute it → feed result back → repeat
    3. If the LLM doesn't call any tools → return the text response
"""

from bmo.ai.llm import chat
from bmo.config import BMO_SYSTEM_PROMPT, MAX_TOOL_ITERATIONS, TEXT_MODEL


def agent_loop(
    user_message: str,
    tools: list[dict] | None = None,
    execute_tool_fn=None,
    conversation_history: list[dict] | None = None,
    on_tool_call=None,
) -> str:
    """Run the agentic loop: chat with optional tool use.

    Args:
        user_message: The user's text input.
        tools: Ollama-formatted tool specs. If None/empty, plain chat.
        execute_tool_fn: Callable(name, args) → str. Required if tools provided.
        conversation_history: Ongoing conversation messages (excludes system prompt).
            If provided, user_message is appended to it. If None, starts fresh.
        on_tool_call: Optional callback(tool_name, tool_args) for UI updates.

    Returns:
        BMO's text response.
    """
    # Build message list
    messages = [{"role": "system", "content": BMO_SYSTEM_PROMPT}]

    if conversation_history is not None:
        messages.extend(conversation_history)

    messages.append({"role": "user", "content": user_message})

    for _ in range(MAX_TOOL_ITERATIONS):
        response = chat(messages, model=TEXT_MODEL, tools=tools if tools else None)
        msg = response["message"]
        messages.append(msg)

        # If the model didn't call any tools, we're done
        if not msg.get("tool_calls"):
            return msg["content"]

        # Execute each tool call and feed results back
        for tool_call in msg["tool_calls"]:
            func_name = tool_call["function"]["name"]
            func_args = tool_call["function"]["arguments"]

            if on_tool_call:
                on_tool_call(func_name, func_args)

            if execute_tool_fn:
                result = execute_tool_fn(func_name, func_args)
            else:
                result = f"Error: No tool executor available for '{func_name}'"

            messages.append({"role": "tool", "content": str(result)})

    # If we exhausted iterations, return whatever the last message was
    return messages[-1].get("content", "BMO got stuck thinking in circles!")
