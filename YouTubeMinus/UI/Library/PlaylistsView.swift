import SwiftUI
import Factory

struct PlaylistsView: View {
    @StateObject private var library = Container.shared.libraryManager()

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 12) {
                ForEach(library.playlists) { playlist in
                    NavigationLink(destination: PlaylistDetailView(playlist: playlist)) {
                        PlaylistListRow(playlist: playlist)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(16)
        }
        .background(Color.ymBackground)
        .navigationTitle("Playlists")
        .onAppear {
            library.refresh()
        }
    }
}

struct PlaylistListRow: View {
    let playlist: PlaylistRecord

    var body: some View {
        HStack(spacing: 12) {
            ThumbnailImageView(url: playlist.thumbnailURL)
                .frame(width: 120, height: 68)
                .cornerRadius(8)

            VStack(alignment: .leading, spacing: 4) {
                Text(playlist.title)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(.ymTextPrimary)
                    .lineLimit(2)

                Text("\(playlist.videoCount) videos")
                    .font(.caption)
                    .foregroundColor(.ymTextSecondary)
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundColor(.ymTextTertiary)
        }
        .padding(12)
        .background(Color.ymSurface)
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.ymBorderSubtle, lineWidth: 1)
        )
    }
}

#Preview {
    NavigationStack {
        PlaylistsView()
    }
    .preferredColorScheme(.dark)
}
