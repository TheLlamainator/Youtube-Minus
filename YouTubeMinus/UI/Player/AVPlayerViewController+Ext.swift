import AVKit

extension AVPlayerViewController {
    /// Configure the player view controller for YouTube Minus style playback
    func configureForYTMinus() {
        allowsPictureInPicturePlayback = true
        showsPlaybackControls = true
        videoGravity = .resizeAspect
        view.backgroundColor = .black

        if #available(iOS 16.0, *) {
            allowsVideoFrameAnalysis = false
        }
    }
}
