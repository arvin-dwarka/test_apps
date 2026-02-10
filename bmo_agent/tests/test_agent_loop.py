"""Tests for the agentic tool-use loop.

These tests mock the Ollama API to test the loop logic
without requiring a running Ollama instance.
"""

from unittest.mock import patch, MagicMock

from bmo.ai.agent import agent_loop


def _mock_chat_no_tools(messages, model=None, tools=None):
    """Simulate an LLM response with no tool calls."""
    return {
        "message": {
            "role": "assistant",
            "content": "BMO says hello! BMO is happy to help!",
        }
    }


def _mock_chat_with_tool_then_response(messages, model=None, tools=None):
    """Simulate: first call → tool call, second call → text response."""
    # Count how many assistant messages are already in the conversation
    assistant_msgs = [m for m in messages if m.get("role") == "assistant"]
    tool_msgs = [m for m in messages if m.get("role") == "tool"]

    if not tool_msgs:
        # First call: request a tool
        return {
            "message": {
                "role": "assistant",
                "content": "",
                "tool_calls": [
                    {
                        "function": {
                            "name": "get_current_datetime",
                            "arguments": {},
                        }
                    }
                ],
            }
        }
    else:
        # Second call: return final response
        return {
            "message": {
                "role": "assistant",
                "content": "BMO says it is Monday, January 1, 2025!",
            }
        }


@patch("bmo.ai.agent.chat")
def test_simple_chat_no_tools(mock_chat):
    """Agent loop with no tools just chats."""
    mock_chat.side_effect = _mock_chat_no_tools

    result = agent_loop("Hello BMO!")
    assert "BMO" in result
    assert mock_chat.call_count == 1


@patch("bmo.ai.agent.chat")
def test_agent_calls_tool_and_responds(mock_chat):
    """Agent loop calls a tool, then generates a response."""
    mock_chat.side_effect = _mock_chat_with_tool_then_response
    tool_executor = MagicMock(return_value="Monday, January 1, 2025 at 10:00 AM")

    tools = [{"type": "function", "function": {"name": "get_current_datetime"}}]
    result = agent_loop("What time is it?", tools=tools, execute_tool_fn=tool_executor)

    assert "Monday" in result or "BMO" in result
    assert mock_chat.call_count == 2
    tool_executor.assert_called_once_with("get_current_datetime", {})


@patch("bmo.ai.agent.chat")
def test_on_tool_call_callback(mock_chat):
    """The on_tool_call callback is invoked when a tool is used."""
    mock_chat.side_effect = _mock_chat_with_tool_then_response
    tool_executor = MagicMock(return_value="result")
    callback = MagicMock()

    tools = [{"type": "function", "function": {"name": "get_current_datetime"}}]
    agent_loop(
        "What time is it?",
        tools=tools,
        execute_tool_fn=tool_executor,
        on_tool_call=callback,
    )

    callback.assert_called_once_with("get_current_datetime", {})


@patch("bmo.ai.agent.chat")
def test_conversation_history_preserved(mock_chat):
    """Conversation history is included in messages sent to the LLM."""
    mock_chat.side_effect = _mock_chat_no_tools

    history = [
        {"role": "user", "content": "Hi BMO"},
        {"role": "assistant", "content": "Hello friend!"},
    ]
    agent_loop("Tell me a joke", conversation_history=history)

    # The messages list includes system + history + new user msg + assistant response.
    # After chat() returns, agent_loop appends the response, so the list has 5 items.
    # (The list is passed by reference, so call_args reflects the final state.)
    call_args = mock_chat.call_args
    messages = call_args[0][0]
    # Verify history messages are present (roles in order)
    roles = [m["role"] for m in messages]
    assert roles == ["system", "user", "assistant", "user", "assistant"]


@patch("bmo.ai.agent.chat")
def test_max_iterations_safety(mock_chat):
    """Agent loop stops after MAX_TOOL_ITERATIONS to prevent infinite loops."""
    # Always return a tool call (infinite loop scenario)
    mock_chat.return_value = {
        "message": {
            "role": "assistant",
            "content": "",
            "tool_calls": [
                {"function": {"name": "test_tool", "arguments": {}}}
            ],
        }
    }
    tool_executor = MagicMock(return_value="still going...")

    tools = [{"type": "function", "function": {"name": "test_tool"}}]
    result = agent_loop("loop forever", tools=tools, execute_tool_fn=tool_executor)

    # Should stop after MAX_TOOL_ITERATIONS (default 5)
    assert mock_chat.call_count <= 6  # 5 iterations + some slack
