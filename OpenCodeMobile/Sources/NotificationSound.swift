import AVFoundation
import AudioToolbox
import UIKit

@MainActor
final class NotificationSound {
    static let shared = NotificationSound()

    private var player: AVAudioPlayer?

    private init() {}

    /// Kısa bir bildirim sesi çalar; sessiz anahtarından etkilenmemesi için
    /// `.playback` kategorisi kullanılır.
    func play() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)

            if player == nil,
               let url = Bundle.main.url(forResource: "notify", withExtension: "wav") {
                player = try AVAudioPlayer(contentsOf: url)
                player?.prepareToPlay()
            }
            player?.currentTime = 0
            player?.play()
        } catch {
            // Ses çalınamazsa sistem sesiyle dene.
            AudioServicesPlaySystemSound(1007)
        }
    }
}
