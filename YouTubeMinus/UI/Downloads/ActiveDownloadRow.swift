import SwiftUI

struct ActiveDownloadRow: View {
    let download: DownloadRecord
    @EnvironmentObject var downloadQueue: DownloadQueue

    var body: some View {
        HStack(spacing: 12) {
            // Animated download icon
            ZStack {
                ProgressRingView(progress: download.progress, lineWidth: 2.5, size: 36)

                Image(systemName: "arrow.down")
                    .font(.caption)
                    .fontWeight(.bold)
                    .foregroundColor(.ymAccent)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(download.displayTitle)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(.ymTextPrimary)
                    .lineLimit(2)

                // Progress bar
                GeometryReader { geometry in
                    ZStack(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 2)
                            .fill(Color.ymBorder)
                            .frame(height: 4)

                        RoundedRectangle(cornerRadius: 2)
                            .fill(Color.ymAccent)
                            .frame(width: geometry.size.width * min(download.progress, 1.0), height: 4)
                            .animation(.easeInOut(duration: 0.3), value: download.progress)
                    }
                }
                .frame(height: 4)

                // Status text
                HStack {
                    Text(String(format: "%.0f%%", download.progress * 100))
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundColor(.ymAccent)
                        .monospacedDigit()

                    Spacer()

                    Text(download.quality)
                        .font(.caption2)
                        .foregroundColor(.ymTextTertiary)
                }
            }

            // Cancel button
            Button(action: {
                downloadQueue.cancel(downloadId: download.id)
            }) {
                Image(systemName: "xmark.circle.fill")
                    .font(.title3)
                    .foregroundColor(.ymTextTertiary)
            }
            .buttonStyle(.plain)
        }
        .padding(.vertical, 6)
    }
}

#Preview {
    VStack {
        ActiveDownloadRow(download: .preview)
            .padding()
    }
    .background(Color.ymBackground)
    .preferredColorScheme(.dark)
}
