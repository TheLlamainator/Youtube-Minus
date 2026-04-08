import SwiftUI
import Kingfisher

struct CreatorAvatarView: View {
    let creator: CreatorRecord
    let size: CGFloat

    init(creator: CreatorRecord, size: CGFloat = 60) {
        self.creator = creator
        self.size = size
    }

    var body: some View {
        Group {
            if let avatarURL = creator.avatarLocalURL {
                KFImage(avatarURL)
                    .resizable()
                    .placeholder {
                        initialsView
                    }
                    .aspectRatio(contentMode: .fill)
            } else {
                initialsView
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
    }

    private var initialsView: some View {
        Circle()
            .fill(
                LinearGradient(
                    colors: [Color.ymAccent.opacity(0.8), Color.ymAccent.opacity(0.4)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .overlay(
                Text(creator.initials)
                    .font(.system(size: size * 0.35, weight: .semibold, design: .rounded))
                    .foregroundColor(.white)
            )
    }
}

#Preview {
    HStack(spacing: 16) {
        CreatorAvatarView(creator: .preview, size: 40)
        CreatorAvatarView(creator: .preview, size: 60)
        CreatorAvatarView(creator: .preview, size: 80)
    }
    .padding()
    .background(Color.ymBackground)
}
