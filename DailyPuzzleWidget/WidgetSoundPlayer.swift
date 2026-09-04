import AVFoundation
import Foundation

// MARK: - Widget Sound Player
//
// Plays chess move sounds from inside the widget extension process. The
// audio files are bundled into the widget target (see `DailyPuzzleWidget/Sounds/`)
// so they can be loaded without going through the containing app. Called
// synchronously from the interactive puzzle intents just before they return
// their `IntentResult` — the widget extension stays alive long enough for
// the short MP3 clips (< 1 s) to play through the shared audio session.

enum WidgetSoundPlayer {

    /// Keep a strong reference to any player we start so it isn't
    /// deallocated (and cut off) the instant the intent returns.
    private static var activePlayers: [AVAudioPlayer] = []
    private static let queue = DispatchQueue(label: "widget.sound.player")
    private static var audioSessionConfigured = false

    /// Plays the sound bundled with the widget under the given base name.
    /// Silently no-ops if the sound isn't available or playback fails —
    /// missing audio should never break the interactive move flow.
    /// `delay` defers the start so a follow-up opponent-move sound doesn't
    /// stomp on the user's move sound.
    static func play(_ name: String, volume: Float = 1.0, delay: TimeInterval = 0) {
        guard let url = Bundle.main.url(forResource: name, withExtension: "mp3", subdirectory: "Sounds")
                ?? Bundle.main.url(forResource: name, withExtension: "mp3") else {
            return
        }

        let start: () -> Void = {
            configureAudioSessionIfNeeded()
            do {
                let player = try AVAudioPlayer(contentsOf: url)
                player.volume = volume
                player.prepareToPlay()
                guard player.play() else { return }
                activePlayers.append(player)
                // Drop the reference once playback completes so the player
                // can be released rather than pinned for the extension's
                // lifetime.
                let duration = max(player.duration, 0.1)
                DispatchQueue.global().asyncAfter(deadline: .now() + duration + 0.1) {
                    queue.async {
                        activePlayers.removeAll { $0 === player }
                    }
                }
            } catch {
                // Ignore playback errors — the widget should still work
                // silently if the audio subsystem is unavailable.
            }
        }

        if delay > 0 {
            queue.asyncAfter(deadline: .now() + delay, execute: start)
        } else {
            queue.async(execute: start)
        }
    }

    // MARK: Convenience wrappers matching the main-app SoundManager

    static func playMove(isCapture: Bool = false, isCastle: Bool = false, delay: TimeInterval = 0) {
        if isCastle {
            play("castle", volume: 0.7, delay: delay)
        } else if isCapture {
            play("capture", volume: 0.8, delay: delay)
        } else {
            play("move", volume: 0.6, delay: delay)
        }
    }

    static func playSuccess(delay: TimeInterval = 0) {
        play("success", volume: 0.3, delay: delay)
    }

    static func playFailure() {
        play("failure", volume: 0.1)
    }

    private static func configureAudioSessionIfNeeded() {
        guard !audioSessionConfigured else { return }
        audioSessionConfigured = true
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)
        } catch {
            // Extension may not have audio session permission — playback
            // will still be attempted; failure is silently ignored.
        }
    }
}
