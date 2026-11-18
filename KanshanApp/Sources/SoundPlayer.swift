import AVFoundation
import UIKit

@MainActor
final class SoundPlayer {
    static let shared = SoundPlayer()
    private var players: [String: AVAudioPlayer] = [:]
    private var lastPlayed: [String: TimeInterval] = [:]
    private var ambient: AVAudioPlayer?
    private var restoreAmbientTask: Task<Void, Never>?
    private var delayedReplyTask: Task<Void, Never>?
    private let ambientVolume: Float = 0.18

    func resetForDemo() {
        restoreAmbientTask?.cancel()
        restoreAmbientTask = nil
        delayedReplyTask?.cancel()
        delayedReplyTask = nil
        players.values.forEach { $0.stop() }
        players.removeAll()
        lastPlayed.removeAll()
        ambient?.stop()
        ambient = nil
    }

    /// Called when the sound preference is switched off. A clip already playing
    /// should become quiet immediately, rather than running to its end.
    func stopEffects() {
        restoreAmbientTask?.cancel()
        restoreAmbientTask = nil
        delayedReplyTask?.cancel()
        delayedReplyTask = nil
        players.values.forEach { $0.stop() }
        players.removeAll()
    }

    func setAmbient(enabled: Bool) {
        guard enabled, UIApplication.shared.applicationState == .active else {
            ambient?.pause()
            stopEffects()
            return
        }
        if let ambient {
            if !ambient.isPlaying { ambient.volume = ambientVolume; ambient.play() }
            return
        }
        guard let url = resourceURL("ambient") else { return }
        do {
            try configureSession()
            let player = try AVAudioPlayer(contentsOf: url)
            player.numberOfLoops = -1
            player.volume = 0
            player.prepareToPlay()
            player.play()
            player.setVolume(ambientVolume, fadeDuration: 0.7)
            ambient = player
        } catch { /* Audio is optional; the room remains fully usable. */ }
    }

    func play(_ name: String, enabled: Bool) {
        guard enabled, UIApplication.shared.applicationState == .active,
              let url = resourceURL(name) else { return }
        let now = Date.timeIntervalSinceReferenceDate
        let replySpacing = max(0.28, min(players["send"]?.duration ?? 0, 1) + 0.03)
        if name == "reply", let sentAt = lastPlayed["send"], now - sentAt < replySpacing {
            delayedReplyTask?.cancel()
            let delay = replySpacing - (now - sentAt)
            delayedReplyTask = Task { [weak self] in
                try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
                guard !Task.isCancelled else { return }
                self?.play(name, enabled: enabled)
            }
            return
        }
        let cooldown: TimeInterval = ["paper": 0.7, "sparkle": 0.8, "letter": 1.0, "departure": 1.0, "stranger": 1.0][name] ?? 0.16
        guard now - (lastPlayed[name] ?? -.infinity) >= cooldown else { return }
        do {
            try configureSession()
            let player = try AVAudioPlayer(contentsOf: url)
            player.volume = ["letter": 0.48, "departure": 0.33, "paper": 0.42,
                             "stranger": 0.38, "sparkle": 0.34, "reply": 0.36,
                             "send": 0.34, "checkin": 0.40, "pet": 0.48, "feed": 0.48][name] ?? 0.42
            players[name]?.stop()
            players = players.filter { $0.value.isPlaying }
            players[name] = player
            lastPlayed[name] = now
            player.prepareToPlay()
            player.play()
            duckAmbient(for: min(player.duration, 4))
        } catch { /* The room remains usable when the audio route is unavailable. */ }
    }

    private func resourceURL(_ name: String) -> URL? {
        // Imported source clips may be compressed; existing generated pet/feed
        // sounds remain WAV. Prefer the imported version when both are present.
        for fileExtension in ["m4a", "mp3", "wav", "caf"] {
            if let url = Bundle.main.url(forResource: name, withExtension: fileExtension, subdirectory: "Sounds") {
                return url
            }
        }
        return nil
    }

    private func configureSession() throws {
        // .ambient respects the iPhone silent switch and other apps' audio.
        try AVAudioSession.sharedInstance().setCategory(.ambient, mode: .default, options: [.mixWithOthers])
    }

    private func duckAmbient(for duration: TimeInterval) {
        guard let ambient, ambient.isPlaying else { return }
        restoreAmbientTask?.cancel()
        ambient.setVolume(ambientVolume * 0.4, fadeDuration: 0.1)
        restoreAmbientTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(max(0.15, duration) * 1_000_000_000))
            guard !Task.isCancelled, let self, self.ambient?.isPlaying == true else { return }
            self.ambient?.setVolume(self.ambientVolume, fadeDuration: 0.35)
        }
    }
}
