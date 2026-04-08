import Foundation
import AVFoundation
import Combine

@MainActor
class PlayerManager: ObservableObject {
    @Published var isPlaying: Bool = false
    @Published var currentTimeSeconds: Double = 0
    @Published var durationSeconds: Double = 0
    @Published var subtitlesEnabled: Bool = true
    @Published var subtitleCues: [SubtitleCue]?
    @Published var isLoading: Bool = true

    let player: AVPlayer
    let video: VideoRecord

    private var timeObserver: Any?
    private var progressSaveTimer: Timer?
    private var cancellables = Set<AnyCancellable>()
    private let db: DatabaseManager

    init(video: VideoRecord, db: DatabaseManager) {
        self.video = video
        self.db = db

        guard let fileURL = video.localFileURL else {
            self.player = AVPlayer()
            return
        }

        let playerItem = AVPlayerItem(url: fileURL)
        self.player = AVPlayer(playerItem: playerItem)

        setupObservers()
        loadSubtitles()
        restoreProgress()

        // Enable audio session for playback
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {
            print("Audio session setup failed: \(error)")
        }
    }

    deinit {
        if let observer = timeObserver {
            player.removeTimeObserver(observer)
        }
        progressSaveTimer?.invalidate()
    }

    // MARK: - Controls

    func play() {
        player.play()
        isPlaying = true
    }

    func pause() {
        player.pause()
        isPlaying = false
    }

    func togglePlayPause() {
        if isPlaying {
            pause()
        } else {
            play()
        }
    }

    func seek(to seconds: Double) {
        let time = CMTime(seconds: seconds, preferredTimescale: 600)
        player.seek(to: time, toleranceBefore: .zero, toleranceAfter: .zero)
    }

    func skip(seconds: Double) {
        let newTime = currentTimeSeconds + seconds
        seek(to: max(0, min(newTime, durationSeconds)))
    }

    func saveProgress() {
        guard currentTimeSeconds > 0 else { return }
        try? db.updateWatchProgress(videoId: video.id, seconds: currentTimeSeconds)

        // Mark as watched if >= 90% complete
        if durationSeconds > 0 && currentTimeSeconds / durationSeconds >= 0.9 {
            try? db.markAsWatched(videoId: video.id, watched: true)
        }
    }

    // MARK: - Private

    private func setupObservers() {
        // Periodic time observer — every 0.5 seconds
        let interval = CMTime(seconds: 0.5, preferredTimescale: 600)
        timeObserver = player.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] time in
            guard let self = self else { return }
            Task { @MainActor in
                self.currentTimeSeconds = time.seconds
            }
        }

        // Observe when player item is ready
        player.currentItem?.publisher(for: \.status)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] status in
                guard let self = self else { return }
                if status == .readyToPlay {
                    self.isLoading = false
                    if let duration = self.player.currentItem?.duration {
                        self.durationSeconds = duration.seconds.isFinite ? duration.seconds : 0
                    }
                    self.play()
                }
            }
            .store(in: &cancellables)

        // Observe playback rate
        player.publisher(for: \.rate)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] rate in
                self?.isPlaying = rate > 0
            }
            .store(in: &cancellables)

        // Save progress periodically (every 30 seconds)
        progressSaveTimer = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.saveProgress()
            }
        }
    }

    private func restoreProgress() {
        let progress = video.watchProgressSeconds
        if progress > 5 && progress < (Double(video.durationSeconds ?? 0) * 0.95) {
            seek(to: progress)
        }
    }

    private func loadSubtitles() {
        guard let subtitleURL = video.subtitleURL else {
            subtitleCues = nil
            return
        }

        do {
            let cues = SubtitleManager.parseVTTContent(try String(contentsOf: subtitleURL, encoding: .utf8))
            subtitleCues = cues
        } catch {
            print("Failed to load subtitles: \(error)")
            subtitleCues = nil
        }
    }
}
