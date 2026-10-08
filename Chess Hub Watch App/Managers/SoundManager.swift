import Foundation
import AVFoundation
import WatchKit

final class SoundManager {

    static let shared = SoundManager()

    private var audioPlayers: [String: AVAudioPlayer] = [:]

    var soundEnabled: Bool = true
    var hapticEnabled: Bool = true
    var failureSoundEnabled: Bool = true
    var successSoundEnabled: Bool = true

    private init() {
        preloadSound("move")
        preloadSound("capture")
        preloadSound("castle")
        preloadSound("success")
        preloadSound("failure")
    }

    private func preloadSound(_ name: String) {
        var url: URL? = Bundle.main.url(forResource: name, withExtension: "mp3", subdirectory: "Sounds")
        if url == nil { url = Bundle.main.url(forResource: name, withExtension: "mp3") }
        guard let soundURL = url else { return }
        do {
            let player = try AVAudioPlayer(contentsOf: soundURL)
            audioPlayers[name] = player
            // prepareToPlay() activates the audio session synchronously, so keep it off the main thread.
            DispatchQueue.global(qos: .userInitiated).async {
                player.prepareToPlay()
            }
        } catch {}
    }

    func playSound(_ name: String, volume: Float = 1.0) {
        guard soundEnabled else { return }
        if let player = audioPlayers[name] {
            player.volume = volume
            player.currentTime = 0
            // play() can activate the audio session synchronously, so keep it off the main thread.
            DispatchQueue.global(qos: .userInitiated).async {
                player.play()
            }
        }
    }

    func hapticLight()  { play(.click) }
    func hapticMedium() { play(.click) }
    func hapticHeavy()  { play(.start) }
    func hapticSuccess(){ play(.success) }
    func hapticError()  { play(.failure) }

    private func play(_ type: WKHapticType) {
        guard hapticEnabled else { return }
        WKInterfaceDevice.current().play(type)
    }

    func playMove(isCapture: Bool = false, isCastle: Bool = false) {
        if isCastle {
            playSound("castle", volume: 0.7)
            hapticMedium()
        } else if isCapture {
            playSound("capture", volume: 0.8)
            hapticMedium()
        } else {
            playSound("move", volume: 0.6)
            hapticLight()
        }
    }

    func playSuccess() {
        if successSoundEnabled { playSound("success", volume: 0.3) }
        hapticSuccess()
    }

    func playFailure() {
        if failureSoundEnabled { playSound("failure", volume: 0.1) }
        hapticError()
    }

    func playSelection() { hapticLight() }
}
