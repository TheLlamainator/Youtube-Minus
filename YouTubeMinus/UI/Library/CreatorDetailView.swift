import SwiftUI
import Factory

struct CreatorDetailView: View {
    let creator: CreatorRecord
    @StateObject private var library = Container.shared.libraryManager()
    @State private var selectedVideo: VideoRecord?
    @State private var filterOption: CreatorFilter = .all

    private let gridColumns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    enum CreatorFilter: String, CaseIterable {
        case all = "All"
        case unwatched = "Unwatched"
        case oldest = "Oldest First"
    }

    var videos: [VideoRecord] {
        var vids = library.videosForCreator(creator.id)
        switch filterOption {
        case .all:
            break
        case .unwatched:
            vids = vids.filter { !$0.isWatched }
        case .oldest:
            vids = vids.reversed()
        }
        return vids
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                headerSection
                filterBar
                videoGrid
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

    // MARK: - Header

    private var headerSection: some View {
        VStack(spacing: 0) {
            // Banner
            ZStack(alignment: .bottom) {
                LinearGradient(
                    colors: [Color.ymAccent.opacity(0.4), Color.ymAccent.opacity(0.1), Color.ymBackground],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 140)

                CreatorAvatarView(creator: creator, size: 80)
                    .overlay(
                        Circle()
                            .stroke(Color.ymBackground, lineWidth: 4)
                    )
                    .offset(y: 40)
            }

            VStack(spacing: 6) {
                Text(creator.name)
                    .font(.title2)
                    .fontWeight(.bold)
                    .foregroundColor(.ymTextPrimary)

                let vids = library.videosForCreator(creator.id)
                let totalSize = library.totalSize(videos: vids)
                Text("\(vids.count) videos \u{00B7} \(totalSize)")
                    .font(.subheadline)
                    .foregroundColor(.ymTextSecondary)
            }
            .padding(.top, 48)
            .padding(.bottom, 16)
        }
    }

    // MARK: - Filter Bar

    private var filterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(CreatorFilter.allCases, id: \.rawValue) { filter in
                    FilterChip(
                        title: filter.rawValue,
                        isSelected: filterOption == filter,
                        action: { filterOption = filter }
                    )
                }
            }
            .padding(.horizontal, 16)
        }
        .padding(.bottom, 16)
    }

    // MARK: - Video Grid

    private var videoGrid: some View {
        LazyVGrid(columns: gridColumns, spacing: 16) {
            ForEach(videos) { video in
                VideoCardView(
                    video: video,
                    onTap: { selectedVideo = video },
                    onMarkWatched: {
                        library.markAsWatched(videoId: video.id, watched: !video.isWatched)
                    },
                    onDelete: { library.deleteVideo(video) }
                )
            }
        }
        .padding(.horizontal, 16)
    }
}

#Preview {
    NavigationStack {
        CreatorDetailView(creator: .preview)
    }
    .preferredColorScheme(.dark)
}
