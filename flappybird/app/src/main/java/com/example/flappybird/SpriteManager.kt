package com.example.flappybird

import android.content.res.Resources
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Matrix

/**
 * EDUCATIONAL CONCEPT: Asset Management
 *
 * In game development, loading assets (images, sounds) is expensive.
 * We want to:
 *   1. Load assets ONCE at startup
 *   2. Keep them in memory for instant access
 *   3. Scale them appropriately for the screen size
 *
 * This singleton pattern ensures all game components share the same
 * loaded bitmaps, avoiding duplicate loading and memory waste.
 *
 * BITMAP SCALING:
 * The original Flappy Bird sprites are small pixel art (e.g., bird is 34x24).
 * We scale them up to match our game's dimensions while preserving the
 * pixel art aesthetic (no smoothing/filtering).
 */
object SpriteManager {

    // Bird animation frames (3 wing positions)
    lateinit var birdFrames: Array<Bitmap>
    var birdWidth: Int = 0
    var birdHeight: Int = 0

    // Pipe sprites
    lateinit var pipeBody: Bitmap
    lateinit var pipeBodyFlipped: Bitmap  // For top pipe (upside down)
    var pipeWidth: Int = 0

    // Environment
    lateinit var background: Bitmap
    lateinit var ground: Bitmap
    var groundHeight: Int = 0

    // Score digits (0-9)
    lateinit var digits: Array<Bitmap>
    var digitWidth: Int = 0
    var digitHeight: Int = 0

    // UI elements
    lateinit var messageSprite: Bitmap
    lateinit var gameOverSprite: Bitmap

    // Track if sprites are loaded
    var isLoaded = false
        private set

    /**
     * Load all sprites from resources and scale them for the game.
     *
     * EDUCATIONAL CONCEPT: Density-Independent Scaling
     *
     * Android devices have varying screen densities (DPI):
     *   - mdpi (160 dpi): density = 1.0
     *   - hdpi (240 dpi): density = 1.5
     *   - xhdpi (320 dpi): density = 2.0
     *   - xxhdpi (480 dpi): density = 3.0
     *   - xxxhdpi (640 dpi): density = 4.0 (Pixel 8 Pro)
     *
     * If we scale based on raw pixels, high-DPI phones get huge sprites!
     * Instead, we convert to density-independent pixels (dp) first.
     *
     * @param resources Android Resources for loading drawables
     * @param screenHeight Screen height in pixels
     */
    fun load(resources: Resources, screenHeight: Int) {
        if (isLoaded) return

        // Get screen density to calculate dp-based scaling
        val density = resources.displayMetrics.density
        val screenHeightDp = screenHeight / density

        // Target: Original game was designed for ~512dp height
        // We want sprites to be sized relative to this virtual resolution
        // Scale factor converts from original sprite size to screen size
        val scaleFactor = screenHeightDp / 512f * 1.5f  // 1.5x for good visibility

        // Load bird frames with scaling
        val birdDownRaw = BitmapFactory.decodeResource(resources, R.drawable.bird_downflap)
        val birdMidRaw = BitmapFactory.decodeResource(resources, R.drawable.bird_midflap)
        val birdUpRaw = BitmapFactory.decodeResource(resources, R.drawable.bird_upflap)

        birdFrames = arrayOf(
            scaleBitmap(birdDownRaw, scaleFactor),
            scaleBitmap(birdMidRaw, scaleFactor),
            scaleBitmap(birdUpRaw, scaleFactor)
        )
        birdWidth = birdFrames[0].width
        birdHeight = birdFrames[0].height

        // Load pipe sprite
        val pipeRaw = BitmapFactory.decodeResource(resources, R.drawable.pipe_green)
        pipeBody = scaleBitmap(pipeRaw, scaleFactor)
        pipeBodyFlipped = flipVertically(pipeBody)
        pipeWidth = pipeBody.width

        // Load background (scale to fill screen width)
        val bgRaw = BitmapFactory.decodeResource(resources, R.drawable.background_day)
        background = bgRaw  // Will be drawn scaled in GameView

        // Load ground
        val groundRaw = BitmapFactory.decodeResource(resources, R.drawable.ground)
        ground = scaleBitmap(groundRaw, scaleFactor)
        groundHeight = ground.height

        // Load digit sprites
        val digitIds = arrayOf(
            R.drawable.digit_0, R.drawable.digit_1, R.drawable.digit_2,
            R.drawable.digit_3, R.drawable.digit_4, R.drawable.digit_5,
            R.drawable.digit_6, R.drawable.digit_7, R.drawable.digit_8,
            R.drawable.digit_9
        )
        digits = digitIds.map { id ->
            val raw = BitmapFactory.decodeResource(resources, id)
            scaleBitmap(raw, scaleFactor * 0.8f)  // Slightly smaller for score
        }.toTypedArray()
        digitWidth = digits[0].width
        digitHeight = digits[0].height

        // Load UI sprites
        val msgRaw = BitmapFactory.decodeResource(resources, R.drawable.message)
        messageSprite = scaleBitmap(msgRaw, scaleFactor)

        val goRaw = BitmapFactory.decodeResource(resources, R.drawable.gameover)
        gameOverSprite = scaleBitmap(goRaw, scaleFactor)

        isLoaded = true
    }

    /**
     * Scale a bitmap by a factor while preserving pixel art (no filtering)
     */
    private fun scaleBitmap(source: Bitmap, scale: Float): Bitmap {
        val newWidth = (source.width * scale).toInt()
        val newHeight = (source.height * scale).toInt()

        return Bitmap.createScaledBitmap(source, newWidth, newHeight, false)
    }

    /**
     * Flip a bitmap vertically (for top pipe)
     */
    private fun flipVertically(source: Bitmap): Bitmap {
        val matrix = Matrix().apply {
            preScale(1f, -1f)
        }
        return Bitmap.createBitmap(source, 0, 0, source.width, source.height, matrix, false)
    }

    /**
     * Clean up bitmaps when no longer needed
     */
    fun cleanup() {
        if (!isLoaded) return

        birdFrames.forEach { it.recycle() }
        pipeBody.recycle()
        pipeBodyFlipped.recycle()
        background.recycle()
        ground.recycle()
        digits.forEach { it.recycle() }
        messageSprite.recycle()
        gameOverSprite.recycle()

        isLoaded = false
    }
}
