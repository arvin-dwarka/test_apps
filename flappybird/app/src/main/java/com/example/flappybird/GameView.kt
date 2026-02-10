package com.example.flappybird

import android.content.Context
import android.content.SharedPreferences
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Rect
import android.graphics.RectF
import android.graphics.Typeface
import android.view.MotionEvent
import android.view.SurfaceHolder
import android.view.SurfaceView
import androidx.core.content.edit
import androidx.core.graphics.toColorInt
import com.example.flappybird.entities.Bird
import com.example.flappybird.entities.PipePair
import kotlin.math.sin

/**
 * EDUCATIONAL CONCEPT: The Game Loop
 *
 * Every game, from Pong to AAA titles, has a "game loop" at its core.
 * The game loop does three things, over and over, as fast as possible:
 *
 *   1. PROCESS INPUT - Check what the player is doing (taps, swipes)
 *   2. UPDATE STATE  - Move objects, apply physics, check collisions
 *   3. RENDER        - Draw everything to the screen
 *
 * This happens many times per second (ideally 60 times = 60 FPS).
 *
 *
 * WHY SURFACEVIEW?
 *
 * Android's regular Views are designed for UI - they update when needed.
 * Games need to update constantly (60 times/second), so we use SurfaceView:
 *
 *   - SurfaceView provides a dedicated drawing surface
 *   - We can draw on it from a background thread (important for performance!)
 *   - The surface is hardware-accelerated when possible
 *
 *
 * THREADING CONCEPT:
 *
 * Android has a "main thread" (UI thread) that handles user interaction.
 * If we run our game loop on the main thread, the app becomes unresponsive.
 *
 * Solution: Run the game loop on a separate background thread.
 * SurfaceView is one of the few Views that allows drawing from other threads.
 */
class GameView(context: Context) : SurfaceView(context), SurfaceHolder.Callback, Runnable {

    // The game thread - runs our game loop separately from the UI thread
    private var gameThread: Thread? = null

    // Flag to control the game loop - when false, the loop exits
    private var isRunning = false

    // Paint objects for drawing (reused to avoid garbage collection)
    private val backgroundPaint = Paint().apply { color = "#4EC0CA".toColorInt() } // Flappy Bird sky
    private val groundPaint = Paint().apply { color = "#DED895".toColorInt() } // Sandy ground
    private val gameOverPaint = Paint().apply {
        color = Color.RED
        textSize = 80f
        isAntiAlias = true
        typeface = Typeface.DEFAULT_BOLD
        textAlign = Paint.Align.CENTER
    }
    private val instructionPaint = Paint().apply {
        color = Color.WHITE
        textSize = 48f
        isAntiAlias = true
        textAlign = Paint.Align.CENTER
    }
    private val scorePaint = Paint().apply {
        color = Color.WHITE
        textSize = 120f
        isAntiAlias = true
        typeface = Typeface.DEFAULT_BOLD
        textAlign = Paint.Align.CENTER
        // Add shadow for visibility against any background
        setShadowLayer(4f, 2f, 2f, Color.BLACK)
    }
    private val scoreSmallPaint = Paint().apply {
        color = Color.WHITE
        textSize = 60f
        isAntiAlias = true
        typeface = Typeface.DEFAULT_BOLD
        textAlign = Paint.Align.CENTER
    }

    /**
     * EDUCATIONAL CONCEPT: Data Persistence with SharedPreferences
     *
     * Games need to save data that survives app restarts:
     *   - High scores
     *   - Settings
     *   - Unlocked levels
     *
     * SharedPreferences is Android's simplest persistence mechanism:
     *   - Key-value store (like a dictionary/map)
     *   - Stored as XML file on device
     *   - Survives app restarts and phone reboots
     *   - Perfect for small amounts of data
     *
     * For larger data (save games, user profiles), you'd use:
     *   - SQLite database
     *   - Room (modern Android database library)
     *   - File storage
     */
    private val prefs: SharedPreferences = context.getSharedPreferences(
        "flappy_bird_prefs",
        Context.MODE_PRIVATE
    )

    // Current game state
    private var gameState = GameState.READY

    // Death animation - screen flash
    private var deathFlashAlpha = 0f  // 0 = no flash, 255 = full white

    // Bird bobbing animation (for READY state)
    private var bobTime = 0f
    private val bobAmplitude = 15f  // Pixels to bob up/down
    private val bobSpeed = 3f       // Cycles per second

    // Scoring
    private var score = 0
    private var highScore = 0

    // Game objects
    private var bird: Bird? = null  // Initialized when we know screen dimensions
    private val pipes = mutableListOf<PipePair>()  // Active pipes on screen

    // Lock object for thread synchronization (prevents concurrent modification crashes)
    private val gameLock = Object()

    // Screen dimensions (set in surfaceChanged)
    private var screenWidth = 0
    private var screenHeight = 0

    // Reusable Rect objects to avoid allocation during render (prevents GC stutter)
    private val srcRect = Rect()
    private val dstRect = Rect()

    // Reusable Paint objects for overlays (avoid allocation during render)
    private val flashPaint = Paint()
    private val overlayPaint = Paint().apply { color = Color.argb(128, 0, 0, 0) }

    /**
     * EDUCATIONAL CONCEPT: Scrolling Ground (Parallax Lite)
     *
     * To create the illusion of movement, the ground scrolls left continuously.
     * We track an offset that increases each frame, and wrap it when it
     * exceeds the stripe width (so the pattern repeats seamlessly).
     *
     * Full parallax would have multiple layers moving at different speeds:
     *   - Far background: slow
     *   - Near background: medium
     *   - Ground: fast (matches pipe speed)
     */
    private var groundScrollOffset = 0f
    private val groundStripeWidth = 48f  // Width of each ground stripe

    // Pipe spawning timer
    private var lastPipeSpawnTime = 0L

    // Delta time tracking (for frame-rate independent physics)
    private var lastUpdateTime = System.nanoTime()

    init {
        // Register ourselves to receive surface lifecycle callbacks
        holder.addCallback(this)

        // Make the view focusable so it can receive touch events
        isFocusable = true

        // Load high score from persistent storage
        highScore = loadHighScore()

        // Initialize sound manager
        SoundManager.init(context)
    }

    /**
     * TOUCH INPUT HANDLING
     *
     * EDUCATIONAL CONCEPT: Event-Driven Input
     *
     * Android uses an "event-driven" model for input:
     *   - When user touches screen, Android calls onTouchEvent()
     *   - We respond to the event immediately
     *
     * MotionEvent types:
     *   - ACTION_DOWN: Finger just touched the screen
     *   - ACTION_MOVE: Finger is moving while touching
     *   - ACTION_UP: Finger lifted off screen
     *
     * For Flappy Bird, we only care about ACTION_DOWN (the tap).
     * We ignore ACTION_MOVE and ACTION_UP.
     *
     * Return true = we handled this event, don't pass to parent
     * Return false = we didn't handle it, let parent try
     */
    override fun onTouchEvent(event: MotionEvent): Boolean {
        when (event.action) {
            MotionEvent.ACTION_DOWN -> {
                performClick()
                when (gameState) {
                    GameState.READY -> {
                        // Start playing immediately - first tap counts as first flap!
                        gameState = GameState.PLAYING
                        lastPipeSpawnTime = System.currentTimeMillis()
                        bird?.flap()
                        SoundManager.playFlap()
                    }
                    GameState.PLAYING -> {
                        // Flap while playing
                        bird?.flap()
                        SoundManager.playFlap()
                    }
                    GameState.DYING -> {
                        // Ignore taps while dying - bird is falling
                    }
                    GameState.GAME_OVER -> {
                        // Restart the game
                        resetGame()
                    }
                }
                return true
            }
        }
        return super.onTouchEvent(event)
    }

    /**
     * Called for accessibility services when the view is clicked.
     * Required when overriding onTouchEvent.
     */
    override fun performClick(): Boolean {
        super.performClick()
        return true
    }

    /**
     * SURFACE LIFECYCLE: surfaceCreated
     *
     * Called when the drawing surface is ready. This is when we start our game loop.
     * Think of it like "the canvas is now set up and ready for painting."
     */
    override fun surfaceCreated(holder: SurfaceHolder) {
        isRunning = true
        gameThread = Thread(this)
        gameThread?.start()
    }

    /**
     * SURFACE LIFECYCLE: surfaceChanged
     *
     * Called when the surface dimensions change (e.g., screen rotation).
     * We lock to portrait mode, so this mainly fires once at startup.
     *
     * This is where we initialize game objects that depend on screen size!
     */
    override fun surfaceChanged(holder: SurfaceHolder, format: Int, width: Int, height: Int) {
        // Store screen dimensions for pipe spawning
        screenWidth = width
        screenHeight = height

        // Load sprites now that we know screen dimensions
        if (!SpriteManager.isLoaded) {
            SpriteManager.load(resources, height)
        }

        // Initialize bird now that we know screen dimensions
        if (bird == null) {
            bird = Bird(width, height)
            // Pre-spawn first pipe so it's visible in READY state
            spawnFirstPipe()
        }

        // Reset timing
        lastUpdateTime = System.nanoTime()
        lastPipeSpawnTime = System.currentTimeMillis()
    }

    /**
     * SURFACE LIFECYCLE: surfaceDestroyed
     *
     * Called when the surface is being destroyed (app going to background).
     * We MUST stop our game thread here, or we'll have a zombie thread!
     */
    override fun surfaceDestroyed(holder: SurfaceHolder) {
        isRunning = false
        // Wait for the game thread to finish
        try {
            gameThread?.join()
        } catch (e: InterruptedException) {
            e.printStackTrace()
        }
    }

    /**
     * THE GAME LOOP (Runnable.run)
     *
     * This is the heart of the game! It runs continuously on a background thread.
     *
     * FRAME TIMING CONCEPT:
     *
     * We want exactly 60 frames per second. If our update+render takes 10ms,
     * we need to sleep for ~6ms to hit our 16.67ms target frame time.
     *
     * If we didn't sleep, the game would run as fast as possible,
     * which could be 200+ FPS on fast devices. That would:
     *   - Drain battery unnecessarily
     *   - Make the game run at different speeds on different devices!
     */
    override fun run() {
        while (isRunning) {
            val startTime = System.currentTimeMillis()

            // 1. Process Input (will be added in Phase 2)

            // 2. Update game state
            update()

            // 3. Render everything
            render()

            // Frame timing - calculate how long to sleep
            val elapsedTime = System.currentTimeMillis() - startTime
            val sleepTime = Constants.FRAME_TIME_MS - elapsedTime

            if (sleepTime > 0) {
                try {
                    Thread.sleep(sleepTime)
                } catch (e: InterruptedException) {
                    e.printStackTrace()
                }
            }
        }
    }

    /**
     * UPDATE: Update game state
     *
     * This is where all game logic happens:
     *   - Apply physics (gravity, movement)
     *   - Spawn new objects
     *   - Check collisions
     *   - Update scores
     *
     * DELTA TIME CALCULATION:
     *
     * We measure time in nanoseconds for precision, then convert to seconds.
     * 1 second = 1,000,000,000 nanoseconds
     *
     * At 60 FPS: deltaTime ≈ 0.0167 seconds (16.7 milliseconds)
     */
    private fun update() {
        // Calculate delta time (time since last frame, in seconds)
        val currentTime = System.nanoTime()
        val deltaTime = (currentTime - lastUpdateTime) / 1_000_000_000f
        lastUpdateTime = currentTime

        // State-specific updates
        when (gameState) {
            GameState.READY -> {
                // Bob the bird up and down to show it's alive
                updateBirdBob(deltaTime)
                return  // No gameplay logic in READY
            }
            GameState.PLAYING -> {
                // Normal gameplay - continue below
            }
            GameState.DYING -> {
                // Bird is falling after collision - update death animation
                updateDying(deltaTime)
                return  // Don't run normal gameplay logic
            }
            GameState.GAME_OVER -> {
                // Everything frozen
                return
            }
        }

        // Update bird physics
        bird?.update(deltaTime)

        // === PIPE SPAWNING ===
        // Spawn new pipes at regular intervals
        val currentTimeMs = System.currentTimeMillis()
        if (currentTimeMs - lastPipeSpawnTime >= Constants.PIPE_SPAWN_INTERVAL) {
            spawnPipe()
            lastPipeSpawnTime = currentTimeMs
        }

        // === PIPE UPDATING ===
        // Update all pipes (move them left)
        // Use synchronized block to prevent concurrent modification
        synchronized(gameLock) {
            val pipeIterator = pipes.iterator()
            while (pipeIterator.hasNext()) {
                val pipe = pipeIterator.next()
                pipe.update(deltaTime)

                // Remove pipes that have scrolled off screen
                if (pipe.isOffScreen()) {
                    pipeIterator.remove()
                }
            }
        }

        // === GROUND SCROLLING ===
        updateGroundScroll(deltaTime)

        // === SCORING ===
        checkScoring()

        // === COLLISION DETECTION ===
        if (checkCollisions()) {
            // Start dying animation - bird will fall to ground
            gameState = GameState.DYING
            deathFlashAlpha = 200f  // Start screen flash

            // Play hit sound effect
            SoundManager.playHit()

            // Give bird a small upward "bump" before falling - this is the classic death animation!
            bird?.velocityY = -350f  // Small upward bump (less than a flap)

            // Save high score if we beat it
            if (score > highScore) {
                highScore = score
                saveHighScore(highScore)
            }
        }
    }

    /**
     * SCORING LOGIC
     *
     * EDUCATIONAL CONCEPT: Score Detection
     *
     * How do we know when the bird "passed" a pipe?
     *
     * We check if the bird's X position is past the pipe's right edge,
     * AND we haven't already scored this pipe (using the `scored` flag).
     *
     * Why check the right edge of the pipe?
     *   - Bird is at ~20% of screen width
     *   - Pipe right edge = pipe.x + pipe.width
     *   - When bird.x > pipe.x + pipe.width, bird has fully passed
     *
     * The `scored` flag prevents double-counting:
     *   - Set to false when pipe spawns
     *   - Set to true when we award the point
     *   - Checked before awarding to prevent giving multiple points
     */
    private fun checkScoring() {
        val currentBird = bird ?: return

        synchronized(gameLock) {
            for (pipe in pipes) {
                // Check if bird has passed this pipe and we haven't scored it yet
                if (!pipe.scored && currentBird.x > pipe.x + pipe.width) {
                    pipe.scored = true
                    score++
                    SoundManager.playPoint()
                }
            }
        }
    }

    /**
     * Update ground scroll offset for animation
     */
    private fun updateGroundScroll(deltaTime: Float) {
        // Scroll at same speed as pipes for consistent movement
        groundScrollOffset += Constants.PIPE_SPEED * deltaTime

        // Wrap around when we've scrolled one full stripe width
        if (groundScrollOffset >= groundStripeWidth) {
            groundScrollOffset -= groundStripeWidth
        }
    }

    /**
     * DYING STATE UPDATE
     *
     * EDUCATIONAL CONCEPT: Death Animation
     *
     * In the original Flappy Bird, when the bird hits a pipe:
     *   1. Bird gets a small upward "bump" (set when entering DYING state)
     *   2. Bird arcs up briefly, then nose-dives to the ground
     *   3. Rotation follows velocity - points down as it falls
     *   4. Pipes and ground freeze in place
     *   5. When bird hits the ground, game over screen appears
     *
     * This creates a satisfying arc + thud rather than an abrupt freeze.
     */
    private fun updateDying(deltaTime: Float) {
        val currentBird = bird ?: return

        // Use bird's normal physics update - this handles gravity AND rotation
        // The bird will naturally nose-dive as velocity becomes more positive
        currentBird.update(deltaTime)

        // Fade out the screen flash
        if (deathFlashAlpha > 0) {
            deathFlashAlpha -= 600f * deltaTime  // Fade over ~0.3 seconds
            if (deathFlashAlpha < 0) deathFlashAlpha = 0f
        }

        // Check if bird has hit the ground
        val groundY = screenHeight * (1 - Constants.GROUND_HEIGHT_RATIO)
        if (currentBird.y + currentBird.height / 2 >= groundY) {
            // Bird hit the ground - transition to GAME_OVER
            currentBird.y = groundY - currentBird.height / 2  // Stop at ground level
            gameState = GameState.GAME_OVER
            SoundManager.playDie()
        }
    }

    /**
     * BIRD BOBBING ANIMATION
     *
     * EDUCATIONAL CONCEPT: Sinusoidal Animation
     *
     * Sine waves create smooth, natural-looking oscillation:
     *   - sin(0) = 0 (middle)
     *   - sin(π/2) = 1 (top)
     *   - sin(π) = 0 (middle)
     *   - sin(3π/2) = -1 (bottom)
     *
     * By incrementing time and using sin(), we get smooth bobbing.
     * Amplitude controls how far it bobs, speed controls how fast.
     */
    private fun updateBirdBob(deltaTime: Float) {
        bobTime += deltaTime * bobSpeed
        val bobOffset = sin(bobTime.toDouble()).toFloat() * bobAmplitude

        // Temporarily offset bird position for rendering
        bird?.let {
            val baseY = screenHeight / 2f
            it.y = baseY + bobOffset
        }
    }

    /**
     * PIPE SPAWNING
     *
     * EDUCATIONAL CONCEPT: Object Lifecycle Management
     *
     * Games constantly create and destroy objects:
     *   - Bullets fired and hitting walls
     *   - Enemies spawning and dying
     *   - Pipes appearing and scrolling off
     *
     * Key principle: Remove objects when no longer needed!
     * If we never removed pipes, memory would grow forever.
     *
     * Kotlin's mutableListOf + iterator.remove() handles this cleanly.
     */
    private fun spawnPipe() {
        if (screenWidth > 0 && screenHeight > 0) {
            val newPipe = PipePair.createRandom(screenWidth, screenHeight)
            synchronized(gameLock) {
                pipes.add(newPipe)
            }
        }
    }

    /**
     * PRE-SPAWN FIRST PIPE
     *
     * EDUCATIONAL CONCEPT: Eliminating Dead Time
     *
     * In the original Flappy Bird, pipes are already visible when the game starts.
     * This eliminates the "empty" feeling of waiting for the first pipe.
     *
     * We spawn the first pipe at ~70% of screen width so it's visible but
     * gives the player a moment to react after their first tap.
     *
     * Note: This is called from within resetGame() which already holds gameLock,
     * but we use a separate synchronized block for direct calls from surfaceChanged().
     */
    private fun spawnFirstPipe() {
        if (screenWidth > 0 && screenHeight > 0) {
            val newPipe = PipePair.createRandom(screenWidth, screenHeight)
            // Position at 70% of screen width (visible but not immediate threat)
            newPipe.x = screenWidth * 0.7f
            synchronized(gameLock) {
                pipes.add(newPipe)
            }
        }
    }

    /**
     * COLLISION DETECTION
     *
     * EDUCATIONAL CONCEPT: AABB (Axis-Aligned Bounding Box) Collision
     *
     * AABB is the simplest and most common collision detection algorithm.
     * It works by checking if two rectangles overlap.
     *
     * Why "Axis-Aligned"?
     *   - The rectangles don't rotate
     *   - Their edges are always parallel to the X and Y axes
     *   - This makes the math much simpler!
     *
     * Two rectangles overlap if ALL of these are true:
     *   - A's left edge is left of B's right edge
     *   - A's right edge is right of B's left edge
     *   - A's top edge is above B's bottom edge
     *   - A's bottom edge is below B's top edge
     *
     * If ANY of these is false, the rectangles don't overlap.
     *
     * In code, we use RectF.intersects() which does this check for us.
     *
     * LENIENCY:
     * The original Flappy Bird has a small "forgiveness zone" - the collision
     * box is slightly smaller than the visual sprite. This makes the game
     * feel more fair (near-misses don't count as hits).
     */
    private fun checkCollisions(): Boolean {
        val currentBird = bird ?: return false

        // Get bird bounds (with small leniency for fairness)
        val birdBounds = RectF(currentBird.bounds)
        val leniency = 4f  // Pixels of forgiveness
        birdBounds.inset(leniency, leniency)

        // Check collision with ground
        val groundY = screenHeight * (1 - Constants.GROUND_HEIGHT_RATIO)
        if (birdBounds.bottom >= groundY) {
            return true
        }

        // Check collision with ceiling
        if (birdBounds.top <= 0) {
            return true
        }

        // Check collision with each pipe (synchronized to prevent concurrent modification)
        synchronized(gameLock) {
            for (pipe in pipes) {
                // Check top pipe
                if (RectF.intersects(birdBounds, pipe.topPipeBounds)) {
                    return true
                }
                // Check bottom pipe
                if (RectF.intersects(birdBounds, pipe.bottomPipeBounds)) {
                    return true
                }
            }
        }

        return false
    }

    /**
     * RESET GAME: Start a new game
     *
     * Resets all game state to initial values:
     *   - Bird back to starting position
     *   - All pipes removed
     *   - Score reset (Phase 5)
     *   - State back to READY
     *
     * EDUCATIONAL CONCEPT: Thread Synchronization
     *
     * This method is called from the UI thread (onTouchEvent), but the game
     * loop runs on a separate thread. Without synchronization, modifying
     * shared data (like the pipes list) can cause ConcurrentModificationException.
     *
     * We use synchronized(gameLock) to ensure only one thread accesses
     * the shared state at a time.
     */
    private fun resetGame() {
        synchronized(gameLock) {
            gameState = GameState.READY
            bird?.reset()
            pipes.clear()
            score = 0  // Reset score for new game
            bobTime = 0f  // Reset bobbing animation
            deathFlashAlpha = 0f  // Clear any death flash
            lastPipeSpawnTime = System.currentTimeMillis()

            // Pre-spawn first pipe so it's visible during READY state
            spawnFirstPipe()
        }
    }

    /**
     * RENDER: Draw everything to the screen
     *
     * IMPORTANT PATTERN: Lock -> Draw -> Unlock
     *
     * We must "lock" the canvas before drawing, then "unlock" when done.
     * This prevents screen tearing (seeing half-drawn frames).
     *
     * Always use try/finally to ensure unlockCanvasAndPost is called,
     * even if drawing throws an exception!
     */
    private fun render() {
        // Try to get the canvas - might fail if surface isn't ready
        val canvas: Canvas = holder.lockCanvas() ?: return

        try {
            // Draw background (sprite or fallback to solid color)
            drawBackground(canvas)

            // Draw all pipes (before ground so ground covers pipe bottoms)
            // Use synchronized block to prevent concurrent modification during reset
            synchronized(gameLock) {
                for (pipe in pipes) {
                    pipe.draw(canvas)
                }
            }

            // Draw ground with scrolling effect
            drawGround(canvas)

            // Draw bird
            bird?.draw(canvas)

            // Draw state-specific UI
            val centerX = width / 2f
            val centerY = height / 2f

            when (gameState) {
                GameState.READY -> {
                    // Draw high score at top
                    if (highScore > 0) {
                        canvas.drawText("Best: $highScore", centerX, 80f, instructionPaint)
                    }
                    // Match original game: "Get Ready" + "Tap!"
                    canvas.drawText("GET READY", centerX, centerY - 50, instructionPaint)
                    canvas.drawText("Tap!", centerX, centerY + 20, instructionPaint)
                }
                GameState.PLAYING -> {
                    // Draw current score prominently at top center
                    drawSpriteScore(canvas, score, centerX, 100f)
                }
                GameState.DYING -> {
                    // Still show score while dying
                    drawSpriteScore(canvas, score, centerX, 100f)

                    // Draw screen flash (white overlay that fades out)
                    if (deathFlashAlpha > 0) {
                        flashPaint.color = Color.argb(deathFlashAlpha.toInt().coerceIn(0, 255), 255, 255, 255)
                        canvas.drawRect(0f, 0f, width.toFloat(), height.toFloat(), flashPaint)
                    }
                }
                GameState.GAME_OVER -> {
                    // Draw semi-transparent overlay
                    canvas.drawRect(0f, 0f, width.toFloat(), height.toFloat(), overlayPaint)

                    canvas.drawText("GAME OVER", centerX, centerY - 100, gameOverPaint)

                    // Show final score
                    canvas.drawText("Score: $score", centerX, centerY, scoreSmallPaint)

                    // Show high score (and indicate if new record)
                    if (score >= highScore && score > 0) {
                        canvas.drawText("NEW BEST!", centerX, centerY + 60, instructionPaint)
                    } else {
                        canvas.drawText("Best: $highScore", centerX, centerY + 60, instructionPaint)
                    }

                    canvas.drawText("Tap to restart", centerX, centerY + 140, instructionPaint)
                }
            }

        } finally {
            // ALWAYS unlock the canvas, even if drawing fails
            holder.unlockCanvasAndPost(canvas)
        }
    }

    /**
     * Draw the background (city skyline)
     *
     * EDUCATIONAL CONCEPT: Parallax Background
     *
     * The background scrolls slower than the foreground (ground/pipes),
     * creating a sense of depth. This is called "parallax scrolling."
     *
     * For simplicity, we tile the background to fill the screen width.
     */
    private fun drawBackground(canvas: Canvas) {
        if (!SpriteManager.isLoaded) {
            // Fallback to solid color
            canvas.drawRect(0f, 0f, width.toFloat(), height.toFloat(), backgroundPaint)
            return
        }

        val bg = SpriteManager.background
        val groundTop = height * (1 - Constants.GROUND_HEIGHT_RATIO)

        // Scale background to fill height (minus ground)
        val scale = groundTop / bg.height
        val scaledWidth = (bg.width * scale).toInt()

        // Source rect (full sprite) - set once
        srcRect.set(0, 0, bg.width, bg.height)

        // Tile background horizontally (reuse dstRect to avoid allocation)
        var x = 0
        while (x < width) {
            dstRect.set(x, 0, x + scaledWidth, groundTop.toInt())
            canvas.drawBitmap(bg, srcRect, dstRect, null)
            x += scaledWidth
        }
    }

    /**
     * Draw the ground with scrolling sprite
     *
     * EDUCATIONAL CONCEPT: Tiled Scrolling Background
     *
     * To create infinite scrolling, we:
     *   1. Draw enough tiles to cover the screen plus one extra
     *   2. Offset all tiles by the scroll amount
     *   3. When offset exceeds tile width, wrap back to 0
     *
     * This creates seamless infinite scrolling with finite tiles!
     */
    private fun drawGround(canvas: Canvas) {
        val groundTop = height * (1 - Constants.GROUND_HEIGHT_RATIO)

        if (!SpriteManager.isLoaded) {
            // Fallback to solid color
            canvas.drawRect(0f, groundTop, width.toFloat(), height.toFloat(), groundPaint)
            return
        }

        val ground = SpriteManager.ground
        val groundHeight = (height - groundTop).toInt()

        // Scale ground sprite to fit ground area height
        val scale = groundHeight.toFloat() / ground.height
        val scaledWidth = (ground.width * scale).toInt()

        // Source rect (full sprite) - set once
        srcRect.set(0, 0, ground.width, ground.height)

        // Tile ground horizontally with scroll offset (reuse dstRect to avoid allocation)
        val offset = (groundScrollOffset * scale).toInt() % scaledWidth
        var x = -offset

        while (x < width) {
            dstRect.set(x, groundTop.toInt(), x + scaledWidth, height)
            canvas.drawBitmap(ground, srcRect, dstRect, null)
            x += scaledWidth
        }
    }

    /**
     * Draw score using digit sprites
     *
     * EDUCATIONAL CONCEPT: Sprite-Based Text Rendering
     *
     * Instead of using font rendering, classic games often use
     * pre-drawn digit sprites for scores. This ensures consistent
     * look across all devices and matches the pixel art style.
     */
    private fun drawSpriteScore(canvas: Canvas, score: Int, centerX: Float, y: Float) {
        if (!SpriteManager.isLoaded) {
            // Fallback to text
            canvas.drawText("$score", centerX, y + 50, scorePaint)
            return
        }

        val scoreStr = score.toString()
        val digitWidth = SpriteManager.digitWidth
        val totalWidth = scoreStr.length * digitWidth
        var x = centerX - totalWidth / 2

        for (char in scoreStr) {
            val digitIndex = char - '0'
            if (digitIndex in 0..9) {
                canvas.drawBitmap(SpriteManager.digits[digitIndex], x, y, null)
            }
            x += digitWidth
        }
    }

    /**
     * Pause the game (call from Activity's onPause)
     */
    fun pause() {
        isRunning = false
        try {
            gameThread?.join()
        } catch (e: InterruptedException) {
            e.printStackTrace()
        }
    }

    // ==================== HIGH SCORE PERSISTENCE ====================

    /**
     * Load high score from SharedPreferences
     *
     * EDUCATIONAL CONCEPT: Reading Persisted Data
     *
     * SharedPreferences.getInt(key, defaultValue):
     *   - Returns the stored value if it exists
     *   - Returns defaultValue if the key doesn't exist (first run)
     *
     * We use 0 as default - on first run, high score is 0.
     */
    private fun loadHighScore(): Int {
        return prefs.getInt(HIGH_SCORE_KEY, 0)
    }

    /**
     * Save high score to SharedPreferences
     *
     * EDUCATIONAL CONCEPT: Writing Persisted Data
     *
     * To save data, we need an Editor:
     *   1. Get editor from SharedPreferences
     *   2. Put key-value pairs
     *   3. Apply (async) or commit (sync) the changes
     *
     * apply() is preferred - it's asynchronous and won't block the UI.
     * commit() returns a boolean but blocks until write completes.
     */
    private fun saveHighScore(score: Int) {
        prefs.edit {
            putInt(HIGH_SCORE_KEY, score)
        }
    }

    companion object {
        // Key for storing high score in SharedPreferences
        private const val HIGH_SCORE_KEY = "high_score"
    }
}
