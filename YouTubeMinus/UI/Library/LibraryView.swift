import SwiftUI
import Factory

struct LibraryView: View {
    @StateObject private var library = Container.shared.libraryManager()
    @State private var showPasteSheet = false
    @State private var searchText = ""
    @State private var selectedVideo: VideoRecord?

    private let gridColumns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    var body: some View {
        NavigationStack {
            ZStack {
                Color.ymBackground.ignoresSafeArea()

                if library.allVideos.isEmpty && library.creators.isEmpty {
                    emptyState
                } else {
                    contentView
                }
            }
            .navigationTitle("YouTube Minus")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(action: { showPasteSheet = true }) {
                        Image(systemName: "plus")
                            .foregroundColor(.ymAccent)
                    }
                }
            }
            .searchable(text: $searchText, prompt: "Search videos and creators")
            .onChange(of: searchText) { newValue in
                library.search(query: newValue)
            }
            .sheet(isPresented: $showPasteSheet) {
                PasteLinkSheet()
            }
            .fullScreenCover(item: $selectedVideo) { video in
                PlayerView(video: video)
            }
            .onAppear {
                library.refresh()
            }
        }
    }

    // MARK: - Empty State

    private var emptyState: some View {
        EmptyStateView(
            icon: "square.grid.2x2",
            title: "No Videos Yet",
            message: "Paste a YouTube link to start building your offline library.",
            actionTitle: "Add Video",
            action: { showPasteSheet = true }
        )
    }

    // MARK: - Content

    private var contentView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                if !searchText.isEmpty {
                    searchResultsSection
                } else {
                    filterChips

                    if library.selectedFilter == .all || library.selectedFilter == .creators {
                        creatorsSection
                    }

                    if library.selectedFilter == .all || library.selectedFilter == .playlists {
                        playlistsSection
                    }

                    if library.selectedFilter != .creators && library.selectedFilter != .playlists {
                        videosSection
                    }
                }
            }
            .padding(.bottom, 20)
        }
    }

    // MARK: - Filter Chips

    private var filterChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(LibraryFilter.allCases) { filter in
                    FilterChip(
                        title: filter.rawValue,
                        isSelected: library.selectedFilter == filter,
                        action: { library.selectedFilter = filter }
                    )
                }
            }
            .padding(.horizontal, 16)
        }
    }

    // MARK: - Creators Section

    private var creatorsSection: some View {
        Group {
            if !library.creators.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    sectionHeader("CREATORS")

                    ScrollView(.horizontal, showsIndicators: false) {
                        LazyHStack(spacing: 16) {
                            ForEach(library.creators) { creator in
                                NavigationLink(destination: CreatorDetailView(creator: creator)) {
                                    CreatorCell(
                                        creator: creator,
                                        videoCount: library.videoCount(for: creator.id)
                                    )
                                }
                                .buttonStyle(.plain)
                            }

                            // Add button
                            Button(action: { showPasteSheet = true }) {
                                VStack(spacing: 6) {
                                    Circle()
                                        .strokeBorder(Color.ymBorder, lineWidth: 1.5)
                                        .frame(width: 60, height: 60)
                                        .overlay(
                                            Image(systemName: "plus")
                                                .font(.title3)
                                                .foregroundColor(.ymAccent)
                                        )

                                    Text("Add")
                                        .font(.caption)
                                        .foregroundColor(.ymTextSecondary)
                                }
                                .frame(width: 80)
                            }
                        }
                        .padding(.horizontal, 16)
                    }
                }
            }
        }
    }

    // MARK: - Playlists Section

    private var playlistsSection: some View {
        Group {
            if !library.playlists.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        sectionHeader("PLAYLISTS")
                        Spacer()
                        NavigationLink(destination: PlaylistsView()) {
                            Text("See all")
                                .font(.caption)
                                .foregroundColor(.ymAccent)
                        }
                        .padding(.trailing, 16)
                    }

                    ScrollView(.horizontal, showsIndicators: false) {
                        LazyHStack(spacing: 12) {
                            ForEach(library.playlists) { playlist in
                                NavigationLink(destination: PlaylistDetailView(playlist: playlist)) {
                                    PlaylistCardView(playlist: playlist)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 16)
                    }
                }
            }
        }
    }

    // MARK: - Videos Section

    private var videosSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            let sectionTitle = library.selectedFilter == .unwatched ? "UNWATCHED" : "RECENTLY ADDED"
            sectionHeader(sectionTitle)

            LazyVGrid(columns: gridColumns, spacing: 16) {
                ForEach(library.filteredVideos) { video in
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

    // MARK: - Search Results

    private var searchResultsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeader("SEARCH RESULTS")

            if library.searchResults.isEmpty {
                Text("No results for \"\(searchText)\"")
                    .font(.subheadline)
                    .foregroundColor(.ymTextSecondary)
                    .padding(.horizontal, 16)
                    .padding(.top, 20)
            } else {
                LazyVGrid(columns: gridColumns, spacing: 16) {
                    ForEach(library.searchResults) { video in
                        VideoCardView(
                            video: video,
                            onTap: { selectedVideo = video }
                        )
                    }
                }
                .padding(.horizontal, 16)
            }
        }
    }

    // MARK: - Helpers

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.subheadline)
            .fontWeight(.semibold)
            .foregroundColor(.ymTextSecondary)
            .tracking(0.8)
            .padding(.horizontal, 16)
    }
}

// MARK: - Filter Chip

struct FilterChip: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline)
                .fontWeight(isSelected ? .semibold : .regular)
                .foregroundColor(isSelected ? .ymBackground : .ymTextSecondary)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(isSelected ? Color.ymAccent : Color.ymSurface)
                .cornerRadius(20)
                .overlay(
                    RoundedRectangle(cornerRadius: 20)
                        .stroke(isSelected ? Color.clear : Color.ymBorder, lineWidth: 1)
                )
        }
    }
}

// MARK: - Creator Cell

struct CreatorCell: View {
    let creator: CreatorRecord
    let videoCount: Int

    var body: some View {
        VStack(spacing: 6) {
            CreatorAvatarView(creator: creator, size: 60)

            Text(creator.name)
                .font(.caption)
                .fontWeight(.medium)
                .foregroundColor(.ymTextPrimary)
                .lineLimit(2)
                .multilineTextAlignment(.center)

            Text("\(videoCount) videos")
                .font(.system(size: 9))
                .foregroundColor(.ymTextTertiary)
        }
        .frame(width: 80)
    }
}

// MARK: - Playlist Card

struct PlaylistCardView: View {
    let playlist: PlaylistRecord

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            ThumbnailImageView(url: playlist.thumbnailURL)
                .frame(width: UIScreen.main.bounds.width - 64, height: 120)

            LinearGradient(
                colors: [.clear, .black.opacity(0.8)],
                startPoint: .top,
                endPoint: .bottom
            )

            VStack(alignment: .leading, spacing: 4) {
                Spacer()
                Text(playlist.title)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundColor(.white)
                    .lineLimit(1)

                Text("\(playlist.videoCount) videos")
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.7))
            }
            .padding(12)
        }
        .frame(width: UIScreen.main.bounds.width - 64, height: 120)
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.ymBorderSubtle, lineWidth: 1)
        )
    }
}

#Preview {
    LibraryView()
        .preferredColorScheme(.dark)
}
