import SwiftUI
import Kingfisher

struct ThumbnailImageView: View {
    let url: URL?
    let aspectRatio: CGFloat

    init(url: URL?, aspectRatio: CGFloat = 16/9) {
        self.url = url
        self.aspectRatio = aspectRatio
    }

    var body: some View {
        Color.clear
            .aspectRatio(aspectRatio, contentMode: .fit)
            .overlay(
                Group {
                    if let url = url {
                        KFImage(url)
                            .resizable()
                            .placeholder {
                                thumbnailPlaceholder
                            }
                            .fade(duration: 0.2)
                            .scaledToFill()
                    } else {
                        thumbnailPlaceholder
                    }
                }
            )
            .clipped()
    }

    private var thumbnailPlaceholder: some View {
        Rectangle()
            .fill(Color.ymSurface)
            .overlay(
                Image(systemName: "play.rectangle.fill")
                    .font(.title2)
                    .foregroundColor(.ymTextTertiary)
            )
    }
}

#Preview {
    VStack {
        ThumbnailImageView(url: nil)
            .frame(width: 200)
            .cornerRadius(10)

        ThumbnailImageView(url: nil, aspectRatio: 1)
            .frame(width: 100, height: 100)
            .cornerRadius(10)
    }
    .padding()
    .background(Color.ymBackground)
}
