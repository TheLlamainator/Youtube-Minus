import SwiftUI

struct SubtitleOverlayView: View {
    let cues: [SubtitleCue]
    @ObservedObject var playerManager: PlayerManager
    @ObservedObject var settings: SubtitleSettings

    var currentCue: SubtitleCue? {
        let t = playerManager.currentTimeSeconds
        return cues.first { $0.startSeconds <= t && t <= $0.endSeconds }
    }

    var body: some View {
        VStack {
            Spacer()
            if settings.isEnabled, let cue = currentCue {
                subtitleText(cue)
                    .id(cue.id)
                    .transition(settings.animation.transition)
                    .animation(
                        settings.animation == .none
                            ? nil
                            : .easeInOut(duration: settings.animation.animationDuration),
                        value: cue.id
                    )
            }
        }
        .allowsHitTesting(false)
    }

    @ViewBuilder
    private func subtitleText(_ cue: SubtitleCue) -> some View {
        let fontSize = settings.size.fontSize
        let hasOutline = settings.outlineStyle != .none

        Text(cue.text)
            .font(.system(size: fontSize, weight: .medium))
            .foregroundColor(.white)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Color.black.opacity(settings.backgroundColor))
            .cornerRadius(6)
            .if(hasOutline) { view in
                view
                    .shadow(color: .black, radius: settings.outlineStyle.strokeWidth, x: 0, y: 0)
                    .shadow(color: .black, radius: settings.outlineStyle.strokeWidth, x: 1, y: 1)
            }
            .padding(.bottom, 60)
            .padding(.horizontal, 20)
    }
}

// MARK: - Conditional Modifier

private extension View {
    @ViewBuilder
    func `if`<Content: View>(_ condition: Bool, transform: (Self) -> Content) -> some View {
        if condition {
            transform(self)
        } else {
            self
        }
    }
}

#Preview {
    ZStack {
        Color.black.ignoresSafeArea()

        SubtitleOverlayView(
            cues: [
                SubtitleCue(startSeconds: 0, endSeconds: 5, text: "Hello, this is a subtitle"),
                SubtitleCue(startSeconds: 5, endSeconds: 10, text: "This is another line of subtitle text"),
            ],
            playerManager: PlayerManager(
                video: .preview,
                db: try! DatabaseManager()
            ),
            settings: SubtitleSettings.shared
        )
    }
}
