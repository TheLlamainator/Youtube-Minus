import SwiftUI
import AVKit
import Factory

struct PlayerView: View {
    let video: VideoRecord
    @StateObject private var playerManager: PlayerManager
    @StateObject private var subtitleSettings = SubtitleSettings.shared
    @StateObject private var pipState = PiPStateManager.shared
    @Environment(\.dismiss) private var dismiss
    @State private var showSubtitleSettings = false
    @State private var pipController: AVPictureInPictureController?

    init(video: VideoRecord) {
        self.video = video
        _playerManager = StateObject(wrappedValue: PlayerManager(
            video: video,
            db: Container.shared.databaseManager()
        ))
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if playerManager.isLoading {
                ProgressView()
                    .tint(.white)
                    .scaleEffect(1.2)
            }

            PiPPlayerRepresentable(
                player: playerManager.player,
                onPiPControllerReady: { controller in
                    pipController = controller
                }
            )
            .ignoresSafeArea()

            // Subtitle overlay
            if let cues = playerManager.subtitleCues, !cues.isEmpty {
                SubtitleOverlayView(cues: cues, playerManager: playerManager, settings: subtitleSettings)
                    .ignoresSafeArea()
            }

            // Control buttons overlay (top-right)
            VStack {
                HStack {
                    Spacer()
                    HStack(spacing: 8) {
                        // PiP button
                        if AVPictureInPictureController.isPictureInPictureSupported() {
                            Button(action: {
                                startPiP()
                            }) {
                                Image(systemName: "pip.enter")
                                    .font(.title3)
                                    .foregroundColor(.white.opacity(0.8))
                                    .padding(10)
                                    .background(Color.black.opacity(0.4))
                                    .clipShape(Circle())
                            }
                        }

                        // Subtitle toggle
                        if playerManager.subtitleCues != nil {
                            Button(action: {
                                subtitleSettings.isEnabled.toggle()
                            }) {
                                Image(systemName: subtitleSettings.isEnabled ? "captions.bubble.fill" : "captions.bubble")
                                    .font(.title3)
                                    .foregroundColor(.white.opacity(0.8))
                                    .padding(10)
                                    .background(Color.black.opacity(0.4))
                                    .clipShape(Circle())
                            }

                            // Subtitle settings
                            Button(action: {
                                showSubtitleSettings = true
                            }) {
                                Image(systemName: "textformat.size")
                                    .font(.title3)
                                    .foregroundColor(.white.opacity(0.8))
                                    .padding(10)
                                    .background(Color.black.opacity(0.4))
                                    .clipShape(Circle())
                            }
                        }
                    }
                    .padding(.trailing, 16)
                    .padding(.top, 56)
                }
                Spacer()
            }
        }
        .statusBarHidden()
        .onDisappear {
            if !pipState.isInPiP {
                playerManager.saveProgress()
                playerManager.pause()
            }
        }
        .sheet(isPresented: $showSubtitleSettings) {
            SubtitleSettingsSheet(settings: subtitleSettings)
                .presentationDetents([.medium, .large])
        }
    }

    private func startPiP() {
        guard let controller = pipController else {
            NSLog("[PiP] No PiP controller available")
            return
        }
        if controller.isPictureInPicturePossible {
            controller.startPictureInPicture()
        } else {
            NSLog("[PiP] PiP not possible right now")
        }
    }
}

// MARK: - PiP State Manager

class PiPStateManager: ObservableObject {
    static let shared = PiPStateManager()
    @Published var isInPiP = false
    private init() {}
}

// MARK: - PiP-enabled AVPlayer UIKit Bridge

struct PiPPlayerRepresentable: UIViewControllerRepresentable {
    let player: AVPlayer
    var onPiPControllerReady: ((AVPictureInPictureController) -> Void)?

    func makeCoordinator() -> Coordinator {
        Coordinator(onPiPControllerReady: onPiPControllerReady)
    }

    func makeUIViewController(context: Context) -> AVPlayerViewController {
        let controller = AVPlayerViewController()
        controller.player = player
        controller.allowsPictureInPicturePlayback = true
        controller.canStartPictureInPictureAutomaticallyFromInline = true
        controller.showsPlaybackControls = true
        controller.videoGravity = .resizeAspect
        controller.view.backgroundColor = .black
        controller.delegate = context.coordinator
        context.coordinator.playerViewController = controller

        // Create a standalone PiP controller for manual triggering
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            if let playerLayer = controller.view.layer.sublayers?.compactMap({ $0 as? AVPlayerLayer }).first {
                if AVPictureInPictureController.isPictureInPictureSupported() {
                    let pip = AVPictureInPictureController(playerLayer: playerLayer)
                    pip?.delegate = context.coordinator
                    context.coordinator.pipController = pip
                    onPiPControllerReady?(pip!)
                }
            }
        }

        return controller
    }

    func updateUIViewController(_ uiViewController: AVPlayerViewController, context: Context) {
        uiViewController.player = player
    }

    class Coordinator: NSObject, AVPlayerViewControllerDelegate, AVPictureInPictureControllerDelegate {
        var onPiPControllerReady: ((AVPictureInPictureController) -> Void)?
        weak var playerViewController: AVPlayerViewController?
        var pipController: AVPictureInPictureController?

        init(onPiPControllerReady: ((AVPictureInPictureController) -> Void)?) {
            self.onPiPControllerReady = onPiPControllerReady
        }

        // MARK: - AVPlayerViewControllerDelegate

        func playerViewControllerShouldAutomaticallyDismissAtPictureInPictureStart(
            _ playerViewController: AVPlayerViewController
        ) -> Bool {
            return false
        }

        func playerViewControllerWillStartPictureInPicture(
            _ playerViewController: AVPlayerViewController
        ) {
            PiPStateManager.shared.isInPiP = true
        }

        func playerViewControllerDidStopPictureInPicture(
            _ playerViewController: AVPlayerViewController
        ) {
            PiPStateManager.shared.isInPiP = false
        }

        func playerViewController(
            _ playerViewController: AVPlayerViewController,
            restoreUserInterfaceForPictureInPictureStopWithCompletionHandler completionHandler: @escaping (Bool) -> Void
        ) {
            completionHandler(true)
        }

        // MARK: - AVPictureInPictureControllerDelegate

        func pictureInPictureControllerWillStartPictureInPicture(
            _ pictureInPictureController: AVPictureInPictureController
        ) {
            PiPStateManager.shared.isInPiP = true
        }

        func pictureInPictureControllerDidStopPictureInPicture(
            _ pictureInPictureController: AVPictureInPictureController
        ) {
            PiPStateManager.shared.isInPiP = false
        }

        func pictureInPictureController(
            _ pictureInPictureController: AVPictureInPictureController,
            restoreUserInterfaceForPictureInPictureStopWithCompletionHandler completionHandler: @escaping (Bool) -> Void
        ) {
            completionHandler(true)
        }

        func pictureInPictureController(
            _ pictureInPictureController: AVPictureInPictureController,
            failedToStartPictureInPictureWithError error: Error
        ) {
            PiPStateManager.shared.isInPiP = false
            NSLog("[PiP] Failed: %@", error.localizedDescription)
        }
    }
}

#Preview {
    PlayerView(video: .preview)
        .preferredColorScheme(.dark)
}
