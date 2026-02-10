package com.example.flappybird

import android.content.Context
import android.media.AudioAttributes
import android.media.SoundPool

/**
 * EDUCATIONAL CONCEPT: Audio in Games
 *
 * Games typically use two types of audio:
 *   1. Sound Effects (SFX) - Short sounds triggered by events (jumps, hits, points)
 *   2. Music - Longer background tracks that loop
 *
 * For sound effects, Android's SoundPool is ideal:
 *   - Loads sounds into memory for instant playback
 *   - Can play multiple sounds simultaneously
 *   - Low latency (important for responsive game feel)
 *   - Supports playback rate and volume control
 *
 * For music, you'd typically use MediaPlayer instead (not implemented here).
 *
 *
 * WHY SOUNDPOOL OVER MEDIAPLAYER?
 *
 * MediaPlayer is designed for streaming longer audio (music, podcasts).
 * SoundPool is optimized for:
 *   - Short audio clips (< 1MB recommended)
 *   - Frequent playback (same sound many times)
 *   - Low latency (instant response to game events)
 *   - Concurrent playback (multiple sounds at once)
 *
 *
 * AUDIO ATTRIBUTES:
 *
 * AudioAttributes tells Android how to handle your audio:
 *   - USAGE_GAME: Optimized for game audio (low latency)
 *   - CONTENT_TYPE_SONIFICATION: Short sound effects
 *
 * This helps Android make smart decisions about audio routing and priority.
 */
object SoundManager {

    private var soundPool: SoundPool? = null

    // Sound IDs returned by SoundPool.load() - used for playback
    private var flapSoundId: Int = 0
    private var pointSoundId: Int = 0
    private var hitSoundId: Int = 0
    private var dieSoundId: Int = 0

    // Track if sounds are loaded (SoundPool loads asynchronously)
    private var soundsLoaded = false

    // Volume settings (0.0 to 1.0)
    private const val SFX_VOLUME = 0.7f

    /**
     * Initialize the SoundPool and load sound effects.
     *
     * EDUCATIONAL CONCEPT: Lazy Initialization
     *
     * We don't create SoundPool until it's needed. This is called
     * "lazy initialization" and saves resources if audio is never used.
     *
     * @param context Android context needed to access resources
     */
    fun init(context: Context) {
        if (soundPool != null) return  // Already initialized

        // Configure audio attributes for game sounds
        val audioAttributes = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_GAME)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()

        // Create SoundPool with max 4 simultaneous streams
        // (enough for flap + point + hit playing at once)
        soundPool = SoundPool.Builder()
            .setMaxStreams(4)
            .setAudioAttributes(audioAttributes)
            .build()

        // Set up load complete listener
        soundPool?.setOnLoadCompleteListener { _, _, status ->
            if (status == 0) {
                soundsLoaded = true
            }
        }

        // Load sound effects from resources
        // These will be loaded asynchronously
        loadSounds(context)
    }

    /**
     * Load all game sounds from res/raw folder.
     *
     * EDUCATIONAL CONCEPT: Resource Loading
     *
     * Sound files should be placed in res/raw/ folder as:
     *   - flap.ogg (or .wav, .mp3)
     *   - point.ogg
     *   - hit.ogg
     *   - die.ogg (optional)
     *
     * We use runtime resource lookup by name so the app compiles
     * even if sound files are missing (will just be silent).
     */
    private fun loadSounds(context: Context) {
        val sp = soundPool ?: return

        // Load each sound using runtime lookup (gracefully handles missing files)
        flapSoundId = loadSound(context, sp, "flap")
        pointSoundId = loadSound(context, sp, "point")
        hitSoundId = loadSound(context, sp, "hit")
        dieSoundId = loadSound(context, sp, "die")
    }

    /**
     * Helper to load a single sound by name.
     * Returns 0 if the resource doesn't exist.
     */
    private fun loadSound(context: Context, sp: SoundPool, name: String): Int {
        val resId = context.resources.getIdentifier(name, "raw", context.packageName)
        return if (resId != 0) {
            sp.load(context, resId, 1)
        } else {
            0  // Resource not found
        }
    }

    /**
     * Play the flap/wing sound when bird taps.
     *
     * Called every time the player taps during gameplay.
     */
    fun playFlap() {
        if (flapSoundId != 0) {
            soundPool?.play(flapSoundId, SFX_VOLUME, SFX_VOLUME, 1, 0, 1.0f)
        }
    }

    /**
     * Play the point/score sound when passing a pipe.
     *
     * Called when the score increments.
     */
    fun playPoint() {
        if (pointSoundId != 0) {
            soundPool?.play(pointSoundId, SFX_VOLUME, SFX_VOLUME, 1, 0, 1.0f)
        }
    }

    /**
     * Play the hit sound when colliding with a pipe or boundary.
     *
     * Called immediately when collision is detected.
     */
    fun playHit() {
        if (hitSoundId != 0) {
            soundPool?.play(hitSoundId, SFX_VOLUME, SFX_VOLUME, 1, 0, 1.0f)
        }
    }

    /**
     * Play the die/fall sound after hitting something.
     *
     * Called slightly after hit sound for the falling sequence.
     */
    fun playDie() {
        if (dieSoundId != 0) {
            soundPool?.play(dieSoundId, SFX_VOLUME, SFX_VOLUME, 1, 0, 1.0f)
        }
    }

    /**
     * Release all SoundPool resources.
     *
     * EDUCATIONAL CONCEPT: Resource Cleanup
     *
     * SoundPool holds native resources (audio buffers in memory).
     * If we don't release them, we leak memory!
     *
     * Call this when the game is completely finished (app closing).
     * For pause/resume, keep the SoundPool alive.
     */
    fun release() {
        soundPool?.release()
        soundPool = null
        soundsLoaded = false
        flapSoundId = 0
        pointSoundId = 0
        hitSoundId = 0
        dieSoundId = 0
    }
}
