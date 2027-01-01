import AVFoundation
import Foundation

/// Efeitos sonoros curtos. Respeitam o botão de silenciar.
enum SFX: String {
    case cast, splash, reel, catchFish = "catch", newfish, mission, tap, select, melody

    private static var players: [String: AVAudioPlayer] = [:]

    static func play(_ s: SFX, volume: Float = 0.8, after delay: Double = 0) {
        guard !UserDefaults.standard.bool(forKey: "muted") else { return }
        if delay > 0 {
            let when = DispatchTime.now() + delay
            DispatchQueue.main.asyncAfter(deadline: when) { play(s, volume: volume) }
            return
        }
        let key = s.rawValue
        if players[key] == nil, let url = Bundle.main.url(forResource: "sfx_\(key)", withExtension: "mp3") {
            players[key] = try? AVAudioPlayer(contentsOf: url)
            players[key]?.prepareToPlay()
        }
        guard let p = players[key] else { return }
        p.volume = volume
        p.currentTime = 0
        p.play()
    }

    static func preload() {
        let list: [SFX] = [.cast, .splash, .reel, .catchFish, .newfish, .mission, .tap, .select, .melody]
        for s in list {
            if let url = Bundle.main.url(forResource: "sfx_\(s.rawValue)", withExtension: "mp3") {
                players[s.rawValue] = try? AVAudioPlayer(contentsOf: url)
                players[s.rawValue]?.prepareToPlay()
            }
        }
    }
}
