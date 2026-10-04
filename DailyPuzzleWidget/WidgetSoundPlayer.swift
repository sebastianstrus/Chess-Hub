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
// programmatic volume control, and files must be `.caf`/`.aif`/`.wav` (not
// `.mp3`).
//
// There is no `delay` parameter here on purpose: `DispatchQueue.asyncAfter`
// timers scheduled from inside an App Intent do NOT reliably fire once
// `perform()` returns — the extension process freezes almost immediately and
// only resumes (running any overdue timers instantly) the next time the
// system wakes it for an unrelated reason, such as the next tap — confirmed
// by on-device testing, where a deferred move sound ended up firing on a
// completely unrelated later tap instead of near its own move. Callers that
// need to pace a sound (e.g. trailing it after another sound) must `await
// Task.sleep(...)` themselves from inside a still-running `perform()` (which
// the OS guarantees stays alive) and then call these functions immediately
// — never schedule a deferred call that outlives `perform()`.

enum WidgetSoundPlayer {

    private static var loadedSounds: [String: SystemSoundID] = [:]

    /// Plays the sound bundled with the widget under the given base name.
    /// Silently no-ops if the sound isn't available — missing audio should
    /// never break the interactive move flow.
    static func play(_ name: String) {
        guard let soundID = soundID(for: name) else {
            soundLog.error("play(\(name, privacy: .public)): resource not found in bundle")
            return
        }
        AudioServicesPlaySystemSound(soundID)
    }

    // MARK: Convenience wrappers matching the main-app SoundManager

    /// `delayed` plays a variant with ~0.25s of silence baked into the start
    /// of the file (`delayed_move`/`delayed_capture`/`delayed_castle`) —
    /// used for the opponent's move so it doesn't overlap the user's own
    /// move sound. `AudioServicesPlaySystemSound` can't reliably play two
    /// sounds back to back with no gap (firing the second immediately after
    /// the first cuts the first one off instead of layering them), but a
    /// `Task.sleep` before triggering it would add that same latency to
    /// `perform()`'s return. Baking the gap into the audio file itself gets
    /// the separation without delaying anything in code.
    static func playMove(isCapture: Bool = false, isCastle: Bool = false, delayed: Bool = false) {
        let prefix = delayed ? "delayed_" : ""
        if isCastle {
            play("\(prefix)castle")
        } else if isCapture {
            play("\(prefix)capture")
        } else {
            play("\(prefix)move")
        }
    }

    static func playSuccess() {
        play("success")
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
