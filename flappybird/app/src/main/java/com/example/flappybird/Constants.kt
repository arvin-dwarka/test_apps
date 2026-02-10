package com.example.flappybird

/**
 * EDUCATIONAL CONCEPT: Game Constants
 *
 * Centralizing game constants makes it easy to tweak gameplay feel.
 * In game development, you'll spend a lot of time adjusting these
 * values to get the game to "feel" right - this is called "tuning".
 *
 * Having them in one place means you can quickly iterate on the
 * game feel without hunting through code.
 */
object Constants {

    // Target frame rate - 60 FPS is standard for smooth gameplay
    const val TARGET_FPS = 60

    // Time per frame in milliseconds (1000ms / 60fps ≈ 16.67ms)
    const val FRAME_TIME_MS = 1000L / TARGET_FPS

    // Physics constants - tuned for snappy, original Flappy Bird feel
    const val GRAVITY = 2800f           // Pixels per second squared (increased for faster fall)
    const val JUMP_VELOCITY = -700f     // Negative = upward (stronger flap to match gravity)

    // Bird dimensions
    const val BIRD_WIDTH = 68f
    const val BIRD_HEIGHT = 48f

    // Pipe constants - tuned for faster, tighter gameplay
    const val PIPE_WIDTH = 104f
    const val PIPE_GAP = 280f           // Vertical gap between pipes (slightly tighter)
    const val PIPE_SPEED = 400f         // Pixels per second (faster scroll)
    const val PIPE_SPAWN_INTERVAL = 1500L // Milliseconds between pipe spawns (tighter pacing)

    // Screen positioning
    const val BIRD_X_POSITION_RATIO = 0.2f  // Bird stays at 20% from left
    const val GROUND_HEIGHT_RATIO = 0.1f     // Ground is 10% of screen height
}
