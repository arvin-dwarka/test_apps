"""BMO App — orchestrator that wires together the state machine, AI, and I/O."""

import sys

from bmo.state_machine import StateMachine, BMOState
from bmo.ai.agent import agent_loop
from bmo.ai.llm import check_ollama, check_model
from bmo.tools import get_all_tool_specs, execute_tool
from bmo.config import TEXT_MODEL


class BMOApp:
    """Main application class — runs the terminal-based BMO agent."""

    def __init__(self, enable_tts: bool = True, enable_stt: bool = False) -> None:
        self.sm = StateMachine()
        self.sm.on_transition(self._on_state_change)
        self.enable_tts = enable_tts
        self.enable_stt = enable_stt
        self.conversation_history: list[dict] = []
        self.tools = get_all_tool_specs()

    def _on_state_change(self, old: BMOState, new: BMOState) -> None:
        """Log state transitions."""
        state_messages = {
            BMOState.LISTENING: "🎤 BMO is listening...",
            BMOState.THINKING: "🤔 BMO is thinking...",
            BMOState.TOOL_USING: "🔧 BMO is using a tool...",
            BMOState.SPEAKING: "🔊 BMO is speaking...",
            BMOState.ERROR: "❌ Oops! BMO got confused.",
        }
        if new in state_messages:
            print(f"\n{state_messages[new]}")

    def startup(self) -> bool:
        """Check that Ollama is running and models are available."""
        print("🎮 BMO is waking up...")

        if not check_ollama():
            print("\n❌ Ollama is not running!")
            print("   Start it with: ollama serve")
            return False

        if not check_model(TEXT_MODEL):
            print(f"\n❌ Model '{TEXT_MODEL}' not found!")
            print(f"   Pull it with: ollama pull {TEXT_MODEL}")
            return False

        self.sm.transition(BMOState.IDLE)
        print("✅ BMO is ready! Type your message (or 'quit' to exit).\n")
        if self.enable_stt:
            print("   Press Enter to start recording, Enter again to stop.")
            print("   Or just type your message.\n")
        return True

    def _handle_tool_call(self, name: str, args: dict) -> None:
        """Called when the agent decides to use a tool."""
        self.sm.transition(BMOState.TOOL_USING)
        print(f"   → Using tool: {name}({args})")

    def _process_input(self, user_text: str) -> str:
        """Run the agent loop and return BMO's response."""
        self.sm.transition(BMOState.THINKING)

        # Keep conversation context
        self.conversation_history.append({"role": "user", "content": user_text})

        def on_tool(name, args):
            self._handle_tool_call(name, args)
            # After tool use, transition back to thinking
            self.sm.force_state(BMOState.THINKING)

        response = agent_loop(
            user_message=user_text,
            tools=self.tools,
            execute_tool_fn=execute_tool,
            conversation_history=self.conversation_history[:-1],  # exclude current msg (added by agent_loop)
            on_tool_call=on_tool,
        )

        self.conversation_history.append({"role": "assistant", "content": response})

        # Keep conversation history manageable (last 20 exchanges)
        if len(self.conversation_history) > 40:
            self.conversation_history = self.conversation_history[-40:]

        return response

    def run(self) -> None:
        """Main loop: read input, process, speak output, repeat."""
        if not self.startup():
            sys.exit(1)

        while True:
            try:
                if self.enable_stt:
                    user_input = input("\n[Enter to speak, or type message] > ").strip()
                    if user_input.lower() in ("quit", "exit", "bye"):
                        break

                    if user_input == "":
                        # Push-to-talk: record audio
                        self.sm.transition(BMOState.LISTENING)
                        from bmo.ai.stt import record_and_transcribe
                        user_input = record_and_transcribe()
                        if not user_input:
                            print("   (BMO didn't hear anything)")
                            self.sm.force_state(BMOState.IDLE)
                            continue
                        print(f"   You said: {user_input}")
                else:
                    user_input = input("\nYou > ").strip()
                    if user_input.lower() in ("quit", "exit", "bye"):
                        break
                    if not user_input:
                        continue

                # Ensure we're in a valid state for processing
                if self.sm.state not in (BMOState.IDLE, BMOState.LISTENING):
                    self.sm.force_state(BMOState.IDLE)

                response = self._process_input(user_input)

                # Speak the response
                self.sm.transition(BMOState.SPEAKING)
                print(f"\n🎮 BMO: {response}")

                if self.enable_tts:
                    from bmo.ai.tts import speak
                    speak(response)

                self.sm.transition(BMOState.IDLE)

            except (KeyboardInterrupt, EOFError):
                break
            except Exception as e:
                print(f"\n❌ Error: {e}")
                self.sm.force_state(BMOState.ERROR)
                self.sm.transition(BMOState.IDLE)

        print("\n👋 BMO says goodbye! See you next time!")
