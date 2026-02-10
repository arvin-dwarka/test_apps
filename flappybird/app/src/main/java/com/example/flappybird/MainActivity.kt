package com.example.flappybird

import android.os.Bundle
import android.view.WindowManager
import androidx.appcompat.app.AppCompatActivity

/**
 * EDUCATIONAL CONCEPT: Activity Lifecycle
 *
 * An Activity is a single screen in an Android app.
 * Activities have a "lifecycle" - they're created, started, resumed,
 * paused, stopped, and destroyed as the user navigates.
 *
 * For a game, the key lifecycle methods are:
 *
 *   onCreate()  - Set up the game view (happens once)
 *   onPause()   - Pause the game when user leaves (background, phone call, etc.)
 *   onResume()  - Resume the game when user returns
 *
 * This ensures our game loop stops when the app isn't visible,
 * saving battery and avoiding crashes.
 */
class MainActivity : AppCompatActivity() {

    // Reference to our game view (created in onCreate)
    private lateinit var gameView: GameView

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        // Keep screen on while playing (no dimming/sleep)
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)

        // Create and set our custom game view as the content
        // This replaces the usual XML layout with our SurfaceView
        gameView = GameView(this)
        setContentView(gameView)
    }

    /**
     * Called when Activity is no longer visible (e.g., user pressed home button)
     * We must pause the game loop here!
     */
    override fun onPause() {
        super.onPause()
        gameView.pause()
    }

    /**
     * Called when Activity becomes visible again
     * Resume the game loop
     */
    override fun onResume() {
        super.onResume()
        // GameView handles its own resume via SurfaceHolder.Callback
        // The surface will be recreated, triggering surfaceCreated()
    }

    /**
     * Called when Activity is being destroyed (app closing)
     * Release audio resources to prevent memory leaks
     */
    override fun onDestroy() {
        super.onDestroy()
        SoundManager.release()
    }
}
