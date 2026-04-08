import SwiftUI

struct VideoCardView: View {
    let video: VideoRecord
    var onTap: (() -> Void)?
    var onMarkWatched: (() -> Void)?
    var onDelete: (() -> Void)?

    var body: some View {
        Button(action: { onTap?() }) {
            VStack(alignment: .leading, spacing: 8) {
                thumbnailSection
                infoSection
            }
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button(action: { onTap?() }) {
                Label("Play", systemImage: "play.fill")
            }

            Button(action: { onMarkWatched?() }) {
                Label(
                    video.isWatched ? "Mark as Unwatched" : "Mark as Watched",
                    systemImage: video.isWatched ? "eye.slash" : "eye"
                )
            }

            Divider()

            Button(role: .destructive, action: { onDelete?() }) {
                Label("Delete", systemImage: "trash")
            }
        }
    }

    // MARK: - Thumbnail

    private var thumbnailSection: some View {
        ZStack(alignment: .bottomTrailing) {
            ThumbnailImageView(url: video.thumbnailURL)
                .cornerRadius(10)

            // Duration badge
            if let duration = video.durationSeconds {
                Text(DurationFormatter.format(seconds: duration))
                    .font(.caption2)
                    .fontWeight(.semibold)
                    .monospacedDigit()
                    .foregroundColor(.white)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .background(Color.black.opacity(0.6))
                    .cornerRadius(4)
                    .padding(6)
            }

            // Watched checkmark
            if video.isWatched {
                VStack {
                    HStack {
                        Spacer()
                        Image(systemName: "checkmark.circle.fill")
                            .font(.caption)
                            .foregroundColor(.ymSuccess)
                            .padding(6)
                    }
                    Spacer()
                }
            }

            // Progress bar at bottom
            if video.watchProgress > 0 && !video.isWatched {
                VStack {
                    Spacer()
                    ProgressBarView(progress: video.watchProgress)
                        .cornerRadius(1)
                }
            }
        }
    }

    // MARK: - Info

    private var infoSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(video.title)
                .font(.subheadline)
                .fontWeight(.medium)
                .foregroundColor(.ymTextPrimary)
                .lineLimit(2)

            if let size = video.fileSizeBytes {
                Text(ByteCountFormatter.string(fromByteCount: size, countStyle: .file))
                    .font(.caption)
                    .foregroundColor(.ymTextSecondary)
            }
        }
    }
}

// MARK: - List Row Variant

struct VideoListRowView: View {
    let video: VideoRecord
    let index: Int?
    var onTap: (() -> Void)?

    var body: some View {
        Button(action: { onTap?() }) {
            HStack(spacing: 12) {
                if let index = index {
                    Text("\(index)")
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.ymTextSecondary)
                        .monospacedDigit()
                        .frame(width: 24)
                }

                ThumbnailImageView(url: video.thumbnailURL)
                    .frame(width: 80, height: 45)
                    .cornerRadius(6)

                VStack(alignment: .leading, spacing: 4) {
                    Text(video.title)
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.ymTextPrimary)
                        .lineLimit(2)

                    Text(video.formattedDuration)
                        .font(.caption)
                        .foregroundColor(.ymTextSecondary)
                }

                Spacer()

                if video.isWatched {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.caption)
                        .foregroundColor(.ymSuccess)
                }
            }
            .padding(.vertical, 4)
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    ScrollView {
        LazyVGrid(columns: [
            GridItem(.flexible()),
            GridItem(.flexible())
        ], spacing: 16) {
            ForEach(VideoRecord.previewList) { video in
                VideoCardView(video: video)
            }
        }
        .padding()
    }
    .background(Color.ymBackground)
}
