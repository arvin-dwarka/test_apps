package com.example.flappybird.entities

import android.graphics.Canvas
import android.graphics.RectF
import com.example.flappybird.Constants
import com.example.flappybird.SpriteManager

/**
 * EDUCATIONAL CONCEPT: Game Physics Simulation
 *
 * In real life, physics is continuous - objects move smoothly through space.
 * In games, we simulate physics in discrete "steps" (each frame).
 *
 * The key insight: We approximate continuous motion using small time steps.
 *
 *
 * VELOCITY AND ACCELERATION:
 *
 * Position = where the object IS (x, y coordinates)
 * Velocity = how fast position is CHANGING (pixels per second)
 * Acceleration = how fast velocity is CHANGING (pixels per second, per second)
 *
 * Gravity is an acceleration - it constantly increases downward velocity.
 *
 *
 * THE PHYSICS UPDATE PATTERN:
 *
 * Each frame, we do two things:
 *   1. velocity += acceleration * deltaTime   (gravity changes velocity)
 *   2. position += velocity * deltaTime       (velocity changes position)
 *
 * This is called "Euler integration" - the simplest physics simulation.
 *
 *
 * DELTA TIME:
 *
 * deltaTime = time since last frame (in seconds)
 * At 60 FPS, deltaTime ≈ 0.0167 seconds (1/60)
 *
 * Why use deltaTime? It makes physics FRAME-RATE INDEPENDENT.
 * Whether running at 30 FPS or 120 FPS, objects move the same distance per second.
 */
class Bird(private val screenWidth: Int, private val screenHeight: Int) {

    // Position (where the bird is on screen)
    var x: Float = screenWidth * Constants.BIRD_X_POSITION_RATIO
    var y: Float = screenHeight / 2f  // Start in middle of screen

    // Velocity (how fast the bird is moving, in pixels per second)
    // Positive Y = downward (screen coordinates have Y increasing downward)
    var velocityY: Float = 0f

    /**
     * EDUCATIONAL CONCEPT: Visual Feedback Through Rotation
     *
     * The bird rotates based on its velocity:
     *   - Flying up (negative velocity) → tilts upward (negative angle)
     *   - Falling down (positive velocity) → tilts downward (positive angle)
     */
    var rotation: Float = 0f
        private set

    // Bird dimensions - now based on sprite size
    val width: Float get() = if (SpriteManager.isLoaded) SpriteManager.birdWidth.toFloat() else Constants.BIRD_WIDTH
    val height: Float get() = if (SpriteManager.isLoaded) SpriteManager.birdHeight.toFloat() else Constants.BIRD_HEIGHT

    // For collision detection - a rectangle representing the bird's bounds
    val bounds: RectF = RectF()

    /**
     * EDUCATIONAL CONCEPT: Sprite Animation
     *
     * Animation in games is achieved by cycling through multiple images (frames)
     * over time. The bird has 3 wing positions that we cycle through:
     *   Frame 0: Wing down
     *   Frame 1: Wing middle
     *   Frame 2: Wing up
     *
     * By switching frames every ~100ms, we create the illusion of flapping.
     * This is the same technique used in all 2D animated games and cartoons!
     */
    private var animationFrame = 0
    private var animationTimer = 0f
    private val animationSpeed = 0.1f  // Seconds per frame (10 FPS animation)

    // Animation sequence: down -> mid -> up -> mid -> repeat
    private val frameSequence = intArrayOf(0, 1, 2, 1)
    private var sequenceIndex = 0

    /**
     * UPDATE: Apply physics each frame
     */
    fun update(deltaTime: Float) {
        // Step 1: Apply gravity (acceleration changes velocity)
        velocityY += Constants.GRAVITY * deltaTime

        // Step 2: Apply velocity (velocity changes position)
        y += velocityY * deltaTime

        // Step 3: Update rotation based on velocity
        updateRotation()

        // Step 4: Update animation
        updateAnimation(deltaTime)

        // Update collision bounds
        updateBounds()
    }

    /**
     * Update wing flapping animation
     */
    private fun updateAnimation(deltaTime: Float) {
        animationTimer += deltaTime
        if (animationTimer >= animationSpeed) {
            animationTimer = 0f
            sequenceIndex = (sequenceIndex + 1) % frameSequence.size
            animationFrame = frameSequence[sequenceIndex]
        }
    }

    /**
     * Calculate rotation angle based on velocity
     */
    private fun updateRotation() {
        rotation = when {
            velocityY < 0 -> {
                // Flying up - tilt upward (max -30 degrees)
                (velocityY / Constants.JUMP_VELOCITY * 30f).coerceIn(-30f, 0f)
            }
            else -> {
                // Falling - tilt downward (max +90 degrees)
                (velocityY / 800f * 90f).coerceIn(0f, 90f)
            }
        }
    }

    /**
     * FLAP: Called when player taps the screen
     */
    fun flap() {
        velocityY = Constants.JUMP_VELOCITY  // Negative = upward
        // Reset animation to wing-down for visual feedback
        sequenceIndex = 0
        animationFrame = 0
    }

    /**
     * Reset bird to starting position (for new game)
     */
    fun reset() {
        x = screenWidth * Constants.BIRD_X_POSITION_RATIO
        y = screenHeight / 2f
        velocityY = 0f
        rotation = 0f
        animationFrame = 0
        sequenceIndex = 0
        animationTimer = 0f
        updateBounds()
    }

    /**
     * Update the collision bounds rectangle
     */
    private fun updateBounds() {
        bounds.set(
            x - width / 2,
            y - height / 2,
            x + width / 2,
            y + height / 2
        )
    }

    /**
     * RENDER: Draw the bird sprite
     *
     * EDUCATIONAL CONCEPT: Canvas Transformations for Sprites
     *
     * To rotate a sprite around its center:
     *   1. Save canvas state
     *   2. Translate to sprite center
     *   3. Rotate by desired angle
     *   4. Draw sprite offset by half its size (so center is at origin)
     *   5. Restore canvas state
     */
    fun draw(canvas: Canvas) {
        if (!SpriteManager.isLoaded) return

        val sprite = SpriteManager.birdFrames[animationFrame]

        // Save canvas state before transformation
        canvas.save()

        // Move to bird position and rotate
        canvas.translate(x, y)
        canvas.rotate(rotation)

        // Draw sprite centered at origin (which is now at bird's position)
        canvas.drawBitmap(
            sprite,
            -sprite.width / 2f,
            -sprite.height / 2f,
            null
        )

        // Restore canvas to original state
        canvas.restore()
    }
}
