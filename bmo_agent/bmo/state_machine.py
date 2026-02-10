"""BMO state machine — tracks what BMO is doing and enforces valid transitions."""

from enum import Enum, auto
from typing import Callable


class BMOState(Enum):
    STARTUP = auto()
    IDLE = auto()
    WAKE_DETECTED = auto()
    LISTENING = auto()
    THINKING = auto()
    TOOL_USING = auto()
    SPEAKING = auto()
    ERROR = auto()


# Valid transitions: state → set of states it can move to
_TRANSITIONS: dict[BMOState, set[BMOState]] = {
    BMOState.STARTUP: {BMOState.IDLE, BMOState.ERROR},
    BMOState.IDLE: {BMOState.LISTENING, BMOState.THINKING, BMOState.WAKE_DETECTED, BMOState.ERROR},
    BMOState.WAKE_DETECTED: {BMOState.LISTENING, BMOState.ERROR},
    BMOState.LISTENING: {BMOState.THINKING, BMOState.IDLE, BMOState.ERROR},
    BMOState.THINKING: {BMOState.SPEAKING, BMOState.TOOL_USING, BMOState.ERROR},
    BMOState.TOOL_USING: {BMOState.THINKING, BMOState.ERROR},
    BMOState.SPEAKING: {BMOState.IDLE, BMOState.ERROR},
    BMOState.ERROR: {BMOState.IDLE},
}


class StateMachine:
    """Manages BMO's current state and notifies listeners on transitions."""

    def __init__(self) -> None:
        self._state = BMOState.STARTUP
        self._listeners: list[Callable[[BMOState, BMOState], None]] = []

    @property
    def state(self) -> BMOState:
        return self._state

    def on_transition(self, callback: Callable[[BMOState, BMOState], None]) -> None:
        """Register a callback for state transitions. Called with (old_state, new_state)."""
        self._listeners.append(callback)

    def transition(self, new_state: BMOState) -> None:
        """Transition to a new state. Raises ValueError if the transition is invalid."""
        if new_state not in _TRANSITIONS.get(self._state, set()):
            raise ValueError(
                f"Invalid transition: {self._state.name} → {new_state.name}"
            )
        old_state = self._state
        self._state = new_state
        for listener in self._listeners:
            listener(old_state, new_state)

    def force_state(self, new_state: BMOState) -> None:
        """Force a state change without validation (for error recovery)."""
        old_state = self._state
        self._state = new_state
        for listener in self._listeners:
            listener(old_state, new_state)
