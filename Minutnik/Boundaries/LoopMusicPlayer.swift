import AVFoundation

@MainActor
final class LoopMusicPlayer: MusicPlayer {
    private var player: AVAudioPlayer?
    private var silencing: Task<Void, Never>?

    func play(_ fileName: String) {
        guard let url = Bundle.main.url(forResource: fileName, withExtension: "m4a"),
              let loaded = try? AVAudioPlayer(contentsOf: url) else {
            Log.sound.error("muzyka: brak pliku \(fileName, privacy: .public)")
            return
        }
        silencing?.cancel()
        player?.stop()
        loaded.numberOfLoops = -1
        loaded.volume = 0
        loaded.play()
        player = loaded
        Log.sound.notice("muzyka: start \(fileName, privacy: .public)")
    }

    func fade(to volume: Float, over seconds: TimeInterval) {
        guard let player else { return }
        if volume > 0 {
            silencing?.cancel()
            if !player.isPlaying { player.play() }
        }
        player.setVolume(volume, fadeDuration: seconds)
    }

    func pause() {
        fadeOutThen { current in
            current.pause()
            Log.sound.notice("muzyka: pauza")
        }
    }

    func stop() {
        fadeOutThen { [weak self] current in
            current.stop()
            if self?.player === current { self?.player = nil }
        }
    }

    private func fadeOutThen(_ finish: @escaping @MainActor (AVAudioPlayer) -> Void) {
        guard let current = player else { return }
        silencing?.cancel()
        current.setVolume(0, fadeDuration: MusicTrack.fadeSeconds)
        silencing = Task {
            try? await Task.sleep(for: .seconds(MusicTrack.fadeSeconds))
            guard !Task.isCancelled else { return }
            finish(current)
        }
    }
}
