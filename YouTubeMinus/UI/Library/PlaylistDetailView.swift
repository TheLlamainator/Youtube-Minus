import SwiftUI
import Factory

struct PlaylistDetailView: View {
    let playlist: PlaylistRecord
    @StateObject private var library = Container.shared.libraryManager()
    @State private var selectedVideo: VideoRecord?

    var videos: [VideoRecord] {
        library.videosForPlaylist(playlist.id)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                headerCard
                videoList
            }
        }
        .background(Color.ymBackground)
        .navigationBarTitleDisplayMode(.inline)
        .fullScreenCover(item: $selectedVideo) { video in
            PlayerView(video: video)
        }
        .onAppear {
            library.refresh()
        }
    }

    // MARK: - Header Card

    private var headerCard: some View {
        ZStack(alignment: .bottomLeading) {
            ThumbnailImageView(url: playlist.thumbnailURL)
                .frame(height: 200)

            LinearGradient(
                colors: [.clear, .black.opacity(0.85)],
                startPoint: .center,
                endPoint: .bottom
            )

            VStack(alignment: .leading, spacing: 6) {
                Text(playlist.title)
                    .font(.title3)
                    .fontWeight(.bold)
                    .foregroundColor(.white)

                HStack(spacing: 8) {
                    Text("\(videos.count) videos")
                    Text("\u{00B7}")
                    Text(library.totalDuration(videos: videos))
                }
                .font(.caption)
                .foregroundColor(.white.opacity(0.7))

                // Overall progress bar
                let watched = videos.filter(\.isWatched).count
                let progress = videos.isEmpty ? 0 : Double(watched) / Double(videos.count)
                if progress > 0 {
                    ProgressBarView(progress: progress)
                        .frame(height: 3)
                        .cornerRadius(1.5)
                        .padding(.top, 4)
                }
            }
            .padding(16)
        }
        .frame(height: 200)
    }

    // MARK: - Video List

    private var videoList: some View {
        LazyVStack(spacing: 0) {
            ForEach(Array(videos.enumerated()), id: \.element.id) { index, video in
                VideoListRowView(
                    video: video,
                    index: index + 1,
                    onTap: { selectedVideo = video }
                )
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .swipeActions(edge: .trailing) {
                    Button(role: .destructive) {
                        library.deleteVideo(video)
                    } label: {
                        Label("Delete", systemImage: "trash")
                    }

                    Button {
                        library.markAsWatched(videoId: video.id, watched: !video.isWatched)
                    } label: {
                        Label(
                            video.isWatched ? "Unwatched" : "Watched",
                            systemImage: video.isWatched ? "eye.slash" : "eye"
                        )
                    }
                    .tint(.ymAccent)
                }

                if index < videos.count - 1 {
                    Divider()
                        .background(Color.ymBorderSubtle)
                        .padding(.leading, 52)
                }
            }
        }
    }
}

#Preview {
    NavigationStack {
        PlaylistDetailView(playlist: .preview)
    }
    .preferredColorScheme(.dark)
}
