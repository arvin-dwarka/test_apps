package com.example.flappybird.entities

import android.graphics.Canvas
import android.graphics.Rect
import android.graphics.RectF
import com.example.flappybird.Constants
import com.example.flappybird.SpriteManager

/**
 * EDUCATIONAL CONCEPT: Procedural Generation
 *
 * "Procedural generation" means creating game content algorithmically
 * rather than designing it by hand. In Flappy Bird:
 *
 *   - We don't pre-design 100 pipe layouts
 *   - Instead, we generate pipes on-the-fly with randomization
 *   - Each playthrough is unique!
 *
 *
 * THE PIPE PAIR CONCEPT:
 *
 * Each "obstacle" is actually TWO pipes with a gap between them:
 *
 *     ╔═══╗
 *     ║   ║  ← Top pipe (flipped, extends from top of screen)
 *     ║   ║
 *     ╚═══╝
 *            ← GAP (bird flies through here)
 *     ╔═══╗
 *     ║   ║  ← Bottom pipe (extends to ground)
 *     ║   ║
 *     ╚═══╝
 *
 *
 * SPRITE-BASED RENDERING:
 *
 * The pipe sprite is a single image that includes both the body and cap.
 * For the top pipe, we flip it vertically so the cap faces downward.
 * We stretch/tile the pipe to fit the required height.
 */
class PipePair(
    private val screenWidth: Int,
    private val screenHeight: Int,
    gapCenterY: Float  // Where the center of the gap is (randomized at creation)
) {
    // Horizontal position (left edge of pipe)
    var x: Float = screenWidth.toFloat()  // Start just off right edge

    // The Y position of the gap center
    private val gapCenterY: Float = gapCenterY

    // Pipe dimensions - use sprite width if loaded
    val width: Float get() = if (SpriteManager.isLoaded) SpriteManager.pipeWidth.toFloat() else Constants.PIPE_WIDTH
    private val gapSize: Float = Constants.PIPE_GAP

    // Collision bounds for top and bottom pipes
    val topPipeBounds = RectF()
    val bottomPipeBounds = RectF()

    // For scoring - have we already counted this pipe?
    var scored: Boolean = false

    // Calculate pipe positions
    private val gapTop: Float get() = gapCenterY - gapSize / 2
    private val gapBottom: Float get() = gapCenterY + gapSize / 2

    // Ground position
    private val groundY: Float = screenHeight * (1 - Constants.GROUND_HEIGHT_RATIO)

    // Reusable Rect objects for drawing (avoid allocation during render)
    private val srcRect = Rect()
    private val dstRect = Rect()

    /**
     * UPDATE: Move the pipe leftward
     */
    fun update(deltaTime: Float) {
        // Move left at constant speed
        x -= Constants.PIPE_SPEED * deltaTime

        // Update collision bounds
        updateBounds()
    }

    /**
     * Check if pipe has scrolled completely off the left side
     */
    fun isOffScreen(): Boolean {
        return x + width < 0
    }

    /**
     * Update collision rectangles for both pipes
     */
    private fun updateBounds() {
        // Top pipe: from top of screen to gap
        topPipeBounds.set(
            x,
            0f,
            x + width,
            gapTop
        )

        // Bottom pipe: from gap to ground
        bottomPipeBounds.set(
            x,
            gapBottom,
            x + width,
            groundY
        )
    }

    /**
     * RENDER: Draw both pipes using sprites
     *
     * EDUCATIONAL CONCEPT: Sprite Stretching
     *
     * The original pipe sprite is a fixed height (320px), but we need pipes
     * of varying heights. We use Canvas.drawBitmap with source and destination
     * rectangles to stretch the sprite:
     *
     *   - srcRect: Which part of the source bitmap to use
     *   - dstRect: Where to draw it on screen (can be different size)
     *
     * For the top pipe, we use the pre-flipped sprite (pipeBodyFlipped).
     */
    fun draw(canvas: Canvas) {
        if (!SpriteManager.isLoaded) return

        val pipeSprite = SpriteManager.pipeBody
        val pipeFlipped = SpriteManager.pipeBodyFlipped

        // Use full sprite as source
        srcRect.set(0, 0, pipeSprite.width, pipeSprite.height)

        // === BOTTOM PIPE ===
        // Draw from gap bottom to ground
        val bottomPipeHeight = (groundY - gapBottom).toInt()
        if (bottomPipeHeight > 0) {
            dstRect.set(
                x.toInt(),
                gapBottom.toInt(),
                (x + width).toInt(),
                groundY.toInt()
            )
            canvas.drawBitmap(pipeSprite, srcRect, dstRect, null)
        }

        // === TOP PIPE ===
        // Draw from top of screen to gap (using flipped sprite)
        val topPipeHeight = gapTop.toInt()
        if (topPipeHeight > 0) {
            dstRect.set(
                x.toInt(),
                0,
                (x + width).toInt(),
                topPipeHeight
            )
            canvas.drawBitmap(pipeFlipped, srcRect, dstRect, null)
        }
    }

    companion object {
        /**
         * FACTORY METHOD: Create a pipe with randomized gap position
         *
         * EDUCATIONAL CONCEPT: Constrained Randomness
         *
         * Pure randomness often feels unfair or broken in games.
         * Instead, we use CONSTRAINED randomness:
         *
         *   - Gap can't be too high (impossible to reach)
         *   - Gap can't be too low (impossible to avoid ground)
         *   - Gap stays within 25-75% of playable screen height
         *
         * This ensures every pipe IS beatable, while still feeling random.
         */
        fun createRandom(screenWidth: Int, screenHeight: Int): PipePair {
            val groundY = screenHeight * (1 - Constants.GROUND_HEIGHT_RATIO)
            val playableHeight = groundY

            // Gap center must be within safe range
            val minGapY = playableHeight * 0.25f + Constants.PIPE_GAP / 2
            val maxGapY = playableHeight * 0.75f - Constants.PIPE_GAP / 2

            // Random position within safe range
            val gapCenterY = minGapY + Math.random().toFloat() * (maxGapY - minGapY)

            return PipePair(screenWidth, screenHeight, gapCenterY)
        }
    }
}
