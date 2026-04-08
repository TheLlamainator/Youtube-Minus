import AVFoundation
import Foundation

/// Plays a near-silent audio loop to keep the app alive while the screen is locked.
/// iOS only allows background execution when audio is actively playing (requires
/// the `audio` UIBackgroundModes entry, which is already in Info.plist).
final class BackgroundAudio {
    static let shared = BackgroundAudio()

    private var engine: AVAudioEngine?
    private var playerNode: AVAudioPlayerNode?
    private var activeCount = 0
    private let lock = NSLock()

    private init() {}

    /// Call when a download starts. Starts audio on the first download.
    func acquire() {
        lock.lock()
        activeCount += 1
        let shouldStart = activeCount == 1
        lock.unlock()
        if shouldStart { start() }
    }

    /// Call when a download finishes. Stops audio when the last download ends.
    func release() {
        lock.lock()
        activeCount = max(0, activeCount - 1)
        let shouldStop = activeCount == 0
        lock.unlock()
        if shouldStop { stop() }
    }

    private func start() {
        do {
            try AVAudioSession.sharedInstance().setCategory(
                .playback,
                mode: .default,
                options: [.mixWithOthers]
            )
            try AVAudioSession.sharedInstance().setActive(true)

            let engine = AVAudioEngine()
            let player = AVAudioPlayerNode()
            engine.attach(player)

            // 1-second silent stereo buffer at 44.1 kHz
            let format = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 2)!
            let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 44100)!
            buffer.frameLength = 44100  // all zero samples = silence

            engine.connect(player, to: engine.mainMixerNode, format: format)
            engine.mainMixerNode.outputVolume = 0.01

            try engine.start()
            player.scheduleBuffer(buffer, at: nil, options: .loops)
            player.play()

            self.engine = engine
            self.playerNode = player
            NSLog("[BackgroundAudio] Started silent audio loop")
        } catch {
            NSLog("[BackgroundAudio] Failed to start: %@", error.localizedDescription)
        }
    }

    private func stop() {
        playerNode?.stop()
        engine?.stop()
        engine = nil
        playerNode = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        NSLog("[BackgroundAudio] Stopped silent audio loop")
    }
}
