import AVFoundation
import Foundation

enum FocusSound: String, CaseIterable, Identifiable {
    case off, rain, waves, deep

    var id: String { rawValue }

    var title: String {
        switch self {
        case .off: loc("No sound")
        case .rain: loc("Rain")
        case .waves: loc("Waves")
        case .deep: loc("Deep noise")
        }
    }

    var symbol: String {
        switch self {
        case .off: "speaker.slash"
        case .rain: "cloud.rain"
        case .waves: "water.waves"
        case .deep: "waveform"
        }
    }

    /// Generated on the build machine by Scripts/make_sounds.py (procedural noise, our own work).
    var resource: String? { self == .off ? nil : "focus-\(rawValue)" }
}

/// Plays a looping focus sound during focus blocks only.
@MainActor final class AudioService {
    static let shared = AudioService()
    private var player: AVAudioPlayer?
    private var loaded: FocusSound = .off

    private init() {}

    func update(sound: FocusSound, playing: Bool, volume: Float) {
        guard playing, let resource = sound.resource else {
            player?.pause()
            return
        }
        if loaded != sound || player == nil {
            guard let url = Bundle.main.url(forResource: resource, withExtension: "caf") else { return }
            player = try? AVAudioPlayer(contentsOf: url)
            player?.numberOfLoops = -1
            player?.prepareToPlay()
            loaded = sound
        }
        player?.volume = max(0, min(1, volume))
        if player?.isPlaying == false {
            try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try? AVAudioSession.sharedInstance().setActive(true)
            player?.play()
        }
    }

    func stop() {
        player?.stop()
        player = nil
        loaded = .off
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}
