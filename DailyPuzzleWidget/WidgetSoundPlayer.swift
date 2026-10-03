import AudioToolbox
import Foundation
import os

private let soundLog = Logger(subsystem: "com.sebastianstrus.chesspuzzles.widget", category: "WidgetSoundPlayer")

// MARK: - Widget Sound Player
//
// Plays chess move sounds from inside the widget extension process using
// System Sound Services (`AudioServicesPlaySystemSound`) rather than
// AVAudioPlayer. A widget extension's process is never considered
// "foreground", and AVAudioSession refuses to activate from the background
// (`AVAudioSessionErrorCode.cannotStartPlaying`, confirmed on-device
// regardless of category) — this undocumented-but-common restriction is
// apparently enforced more consistently than it used to be. System Sound
// Services plays short UI sound effects without touching the audio session
// at all, so it works from this sandboxed context. Its tradeoff: no
// programmatic volume control, so each bundled `.wav` has its relative
// loudness (matching the old AVAudioPlayer.volume values) baked into the
// waveform itself, and files must be `.caf`/`.aif`/`.wav` (not `.mp3`).
//
// Playback is fire-and-forget by design: the system audio daemon keeps the
// sound playing on its own even after this extension's process returns from
// `perform()` and gets suspended, so callers must NOT await this — the
// widget's move animation only starts once `perform()` returns and WidgetKit
// reloads the timeline, so awaiting sound completion first would play every
// sound before any move is visible on the board.

enum WidgetSoundPlayer {

    private static var loadedSounds: [String: SystemSoundID] = [:]
    private static let queue = DispatchQueue(label: "widget.sound.player")

    /// Plays the sound bundled with the widget under the given base name.
    /// Silently no-ops if the sound isn't available — missing audio should
    /// never break the interactive move flow. `delay` defers the start so a
    /// follow-up opponent-move sound doesn't stomp on the user's move sound,
    /// and so the sound lines up with the move's on-screen animation instead
    /// of firing the instant the intent runs.
    static func play(_ name: String, delay: TimeInterval = 0) {
        queue.asyncAfter(deadline: .now() + delay) {
            guard let soundID = soundID(for: name) else {
                soundLog.error("play(\(name, privacy: .public)): resource not found in bundle")
                return
            }
            AudioServicesPlaySystemSound(soundID)
        }
    }

    // MARK: Convenience wrappers matching the main-app SoundManager

    static func playMove(isCapture: Bool = false, isCastle: Bool = false, delay: TimeInterval = 0) {
        if isCastle {
            play("castle", delay: delay)
        } else if isCapture {
            play("capture", delay: delay)
        } else {
            play("move", delay: delay)
        }
    }

    static func playSuccess(delay: TimeInterval = 0) {
        play("success", delay: delay)
    }

    static func playFailure() {
        play("failure")
    }

    private static func soundID(for name: String) -> SystemSoundID? {
        if let cached = loadedSounds[name] {
            return cached
        }
        guard let url = Bundle.main.url(forResource: name, withExtension: "wav", subdirectory: "Sounds")
                ?? Bundle.main.url(forResource: name, withExtension: "wav") else {
            return nil
        }
        var soundID: SystemSoundID = 0
        guard AudioServicesCreateSystemSoundID(url as CFURL, &soundID) == noErr else {
            soundLog.error("soundID(\(name, privacy: .public)): failed to create system sound")
            return nil
        }
        loadedSounds[name] = soundID
        return soundID
    }
}
