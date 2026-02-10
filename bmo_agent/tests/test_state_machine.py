"""Tests for the BMO state machine."""

import pytest

from bmo.state_machine import StateMachine, BMOState


def test_initial_state_is_startup():
    sm = StateMachine()
    assert sm.state == BMOState.STARTUP


def test_startup_to_idle():
    sm = StateMachine()
    sm.transition(BMOState.IDLE)
    assert sm.state == BMOState.IDLE


def test_startup_to_error():
    sm = StateMachine()
    sm.transition(BMOState.ERROR)
    assert sm.state == BMOState.ERROR


def test_idle_to_listening():
    sm = StateMachine()
    sm.transition(BMOState.IDLE)
    sm.transition(BMOState.LISTENING)
    assert sm.state == BMOState.LISTENING


def test_full_conversation_cycle():
    """IDLE → LISTENING → THINKING → SPEAKING → IDLE."""
    sm = StateMachine()
    sm.transition(BMOState.IDLE)
    sm.transition(BMOState.LISTENING)
    sm.transition(BMOState.THINKING)
    sm.transition(BMOState.SPEAKING)
    sm.transition(BMOState.IDLE)
    assert sm.state == BMOState.IDLE


def test_tool_use_cycle():
    """THINKING → TOOL_USING → THINKING → SPEAKING."""
    sm = StateMachine()
    sm.transition(BMOState.IDLE)
    sm.transition(BMOState.LISTENING)
    sm.transition(BMOState.THINKING)
    sm.transition(BMOState.TOOL_USING)
    sm.transition(BMOState.THINKING)
    sm.transition(BMOState.SPEAKING)
    assert sm.state == BMOState.SPEAKING


def test_invalid_transition_raises():
    sm = StateMachine()
    sm.transition(BMOState.IDLE)
    with pytest.raises(ValueError, match="Invalid transition"):
        sm.transition(BMOState.SPEAKING)  # Can't go directly from IDLE to SPEAKING


def test_listener_called_on_transition():
    sm = StateMachine()
    transitions = []
    sm.on_transition(lambda old, new: transitions.append((old, new)))

    sm.transition(BMOState.IDLE)
    sm.transition(BMOState.LISTENING)

    assert transitions == [
        (BMOState.STARTUP, BMOState.IDLE),
        (BMOState.IDLE, BMOState.LISTENING),
    ]


def test_force_state_bypasses_validation():
    sm = StateMachine()
    sm.force_state(BMOState.SPEAKING)  # Invalid from STARTUP, but force allows it
    assert sm.state == BMOState.SPEAKING


def test_error_recovery():
    """Any state can go to ERROR, and ERROR goes to IDLE."""
    sm = StateMachine()
    sm.transition(BMOState.IDLE)
    sm.transition(BMOState.LISTENING)
    sm.transition(BMOState.ERROR)
    sm.transition(BMOState.IDLE)
    assert sm.state == BMOState.IDLE
