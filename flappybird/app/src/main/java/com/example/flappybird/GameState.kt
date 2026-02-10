package com.example.flappybird

/**
 * EDUCATIONAL CONCEPT: Finite State Machine (FSM)
 *
 * A state machine is one of the most useful patterns in game development.
 * The game can only be in ONE state at a time, and each state has:
 *   - Its own behavior (what happens during update)
 *   - Its own rendering (what gets drawn)
 *   - Defined transitions (what can change the state)
 *
 * Benefits:
 *   - Prevents impossible situations (can't be playing AND game over)
 *   - Makes code organized and predictable
 *   - Easy to add new states later
 *
 * State transitions for Flappy Bird (matches original game):
 *
 *   [READY] --tap--> [PLAYING] --collision--> [DYING] --hit ground--> [GAME_OVER] --tap--> [READY]
 *
 */
enum class GameState {
    /**
     * READY: Waiting for first tap to start
     * - Bird hovers/bobs in place (no gravity yet)
     * - "Get Ready" + "Tap!" message shown
     * - First pipe visible in distance
     * - First tap starts game AND counts as first flap
     */
    READY,

    /**
     * PLAYING: Active gameplay
     * - Physics active (gravity, flapping)
     * - Pipes spawning and moving
     * - Collision detection active
     */
    PLAYING,

    /**
     * DYING: Bird hit something, falling to ground
     * - Bird continues falling (gravity still applies)
     * - No flapping allowed (input ignored)
     * - Pipes and ground stop moving
     * - Transitions to GAME_OVER when bird hits ground
     */
    DYING,

    /**
     * GAME_OVER: Bird has hit the ground after collision
     * - Everything frozen
     * - Score displayed
     * - Tap to restart
     */
    GAME_OVER
}
