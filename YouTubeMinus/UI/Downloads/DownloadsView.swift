import SwiftUI
import Factory

struct DownloadsView: View {
    @EnvironmentObject var downloadQueue: DownloadQueue
    @State private var showPasteSheet = false

    var body: some View {
        NavigationStack {
            ZStack {
                Color.ymBackground.ignoresSafeArea()

                if downloadQueue.activeItems.isEmpty &&
                   downloadQueue.queuedItems.isEmpty &&
                   downloadQueue.completedItems.isEmpty &&
                   downloadQueue.failedItems.isEmpty {
                    emptyState
                } else {
                    contentView
                }
            }
            .navigationTitle("Downloads")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(action: { showPasteSheet = true }) {
                        Image(systemName: "plus")
                            .foregroundColor(.ymAccent)
                    }
                }
            }
            .sheet(isPresented: $showPasteSheet) {
                PasteLinkSheet()
            }
        }
    }

    // MARK: - Empty State

    private var emptyState: some View {
        EmptyStateView(
            icon: "arrow.down.circle",
            title: "No Downloads",
            message: "Paste a YouTube link to start downloading videos for offline viewing.",
            actionTitle: "Add Video",
            action: { showPasteSheet = true }
        )
    }

    // MARK: - Content

    private var contentView: some View {
        List {
            if !downloadQueue.activeItems.isEmpty {
                Section {
                    ForEach(downloadQueue.activeItems) { item in
                        ActiveDownloadRow(download: item)
                            .swipeActions(edge: .trailing) {
                                Button(role: .destructive) {
                                    downloadQueue.cancel(downloadId: item.id)
                                } label: {
                                    Label("Cancel", systemImage: "xmark")
                                }
                            }
                    }
                } header: {
                    sectionHeader("DOWNLOADING")
                }
                .listRowBackground(Color.ymSurface)
            }

            if !downloadQueue.queuedItems.isEmpty {
                Section {
                    ForEach(downloadQueue.queuedItems) { item in
                        QueuedDownloadRow(download: item)
                            .swipeActions(edge: .trailing) {
                                Button(role: .destructive) {
                                    downloadQueue.deleteDownload(id: item.id)
                                } label: {
                                    Label("Remove", systemImage: "trash")
                                }
                            }
                    }
                } header: {
                    sectionHeader("QUEUED")
                }
                .listRowBackground(Color.ymSurface)
            }

            if !downloadQueue.failedItems.isEmpty {
                Section {
                    ForEach(downloadQueue.failedItems) { item in
                        FailedDownloadRow(download: item)
                            .swipeActions(edge: .trailing) {
                                Button(role: .destructive) {
                                    downloadQueue.deleteDownload(id: item.id)
                                } label: {
                                    Label("Remove", systemImage: "trash")
                                }
                            }
                    }
                } header: {
                    sectionHeader("FAILED")
                }
                .listRowBackground(Color.ymSurface)
            }

            if !downloadQueue.completedItems.isEmpty {
                Section {
                    ForEach(downloadQueue.completedItems) { item in
                        CompletedDownloadRow(download: item)
                    }
                } header: {
                    HStack {
                        sectionHeader("COMPLETED")
                        Spacer()
                        Button("Clear") {
                            downloadQueue.clearCompleted()
                        }
                        .font(.caption)
                        .foregroundColor(.ymAccent)
                    }
                }
                .listRowBackground(Color.ymSurface)
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.subheadline)
            .fontWeight(.semibold)
            .foregroundColor(.ymTextSecondary)
            .tracking(0.8)
    }
}

// MARK: - Queued Download Row

struct QueuedDownloadRow: View {
    let download: DownloadRecord

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "clock.fill")
                .font(.title3)
                .foregroundColor(.ymTextTertiary)
                .frame(width: 36)

            VStack(alignment: .leading, spacing: 4) {
                Text(download.displayTitle)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(.ymTextPrimary)
                    .lineLimit(2)

                Text("Waiting...")
                    .font(.caption)
                    .foregroundColor(.ymTextSecondary)
            }

            Spacer()
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Failed Download Row

struct FailedDownloadRow: View {
    let download: DownloadRecord
    @State private var showFullError = false

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "exclamationmark.circle.fill")
                .font(.title3)
                .foregroundColor(.ymDestructive)
                .frame(width: 36)

            VStack(alignment: .leading, spacing: 4) {
                Text(download.displayTitle)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(.ymTextPrimary)
                    .lineLimit(2)

                Text(download.errorMessage ?? "Download failed")
                    .font(.caption)
                    .foregroundColor(.ymDestructive)
                    .lineLimit(2)
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundColor(.ymTextSecondary)
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .onTapGesture { showFullError = true }
        .sheet(isPresented: $showFullError) {
            ErrorDetailSheet(title: download.displayTitle, error: download.errorMessage ?? "Download failed")
        }
    }
}

struct ErrorDetailSheet: View {
    let title: String
    let error: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        Image(systemName: "exclamationmark.circle.fill")
                            .foregroundColor(.ymDestructive)
                        Text(title)
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .foregroundColor(.ymTextPrimary)
                    }

                    Divider()

                    Text(error)
                        .font(.system(.caption, design: .monospaced))
                        .foregroundColor(.ymTextPrimary)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding()
            }
            .background(Color.ymBackground)
            .navigationTitle("Error Details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .foregroundColor(.ymAccent)
                }
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        UIPasteboard.general.string = error
                    } label: {
                        Image(systemName: "doc.on.doc")
                            .foregroundColor(.ymAccent)
                    }
                }
            }
        }
    }
}

// MARK: - Completed Download Row

struct CompletedDownloadRow: View {
    let download: DownloadRecord

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "checkmark.circle.fill")
                .font(.title3)
                .foregroundColor(.ymSuccess)
                .frame(width: 36)

            VStack(alignment: .leading, spacing: 4) {
                Text(download.displayTitle)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(.ymTextPrimary)
                    .lineLimit(2)

                Text("Completed")
                    .font(.caption)
                    .foregroundColor(.ymSuccess)
            }

            Spacer()
        }
        .padding(.vertical, 4)
    }
}

#Preview {
    DownloadsView()
        .environmentObject(DownloadQueue(db: try! DatabaseManager()))
        .preferredColorScheme(.dark)
}
