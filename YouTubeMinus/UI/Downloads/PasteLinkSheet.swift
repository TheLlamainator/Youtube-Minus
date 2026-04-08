import SwiftUI
import Factory

struct PasteLinkSheet: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var viewModel = PasteLinkViewModel()

    var body: some View {
        NavigationStack {
            ZStack {
                Color.ymSurfaceElevated.ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        urlInputSection
                        urlTypeSection
                        qualitySection
                        subtitleSection
                        warningSection
                        addButton
                    }
                    .padding(20)
                }
            }
            .navigationTitle("Add to Library")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                        .foregroundColor(.ymTextSecondary)
                }
            }
        }
        .onAppear {
            viewModel.checkClipboard()
        }
    }

    // MARK: - URL Input

    private var urlInputSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            TextField("Paste YouTube link...", text: $viewModel.urlText)
                .textFieldStyle(.plain)
                .font(.body)
                .foregroundColor(.ymTextPrimary)
                .padding(14)
                .background(Color.ymSurface)
                .cornerRadius(12)
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(viewModel.isValidURL ? Color.ymAccent.opacity(0.5) : Color.ymBorder, lineWidth: 1)
                )
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .onChange(of: viewModel.urlText) { _ in
                    viewModel.validateURL()
                }
        }
    }

    // MARK: - URL Type Badge

    private var urlTypeSection: some View {
        Group {
            if let urlType = viewModel.detectedType {
                HStack(spacing: 8) {
                    urlTypeBadge(urlType)

                    if viewModel.isFetchingMetadata {
                        ProgressView()
                            .tint(.ymAccent)
                            .scaleEffect(0.8)
                        Text("Fetching info...")
                            .font(.caption)
                            .foregroundColor(.ymTextSecondary)
                    } else if let count = viewModel.videoCount {
                        Text("\(count) videos")
                            .font(.caption)
                            .foregroundColor(.ymTextSecondary)
                    }
                }
            }
        }
    }

    private func urlTypeBadge(_ type: URLType) -> some View {
        Text(type.displayName)
            .font(.caption)
            .fontWeight(.semibold)
            .foregroundColor(.white)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(Color.ymAccent)
            .cornerRadius(8)
    }

    // MARK: - Quality Selector

    private var qualitySection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Quality")
                .font(.subheadline)
                .fontWeight(.semibold)
                .foregroundColor(.ymTextSecondary)

            Picker("Quality", selection: $viewModel.selectedQuality) {
                ForEach(VideoQuality.allCases) { quality in
                    Text(quality.rawValue).tag(quality)
                }
            }
            .pickerStyle(.segmented)
        }
    }

    // MARK: - Subtitle Toggle

    private var subtitleSection: some View {
        Toggle(isOn: $viewModel.downloadSubtitles) {
            HStack {
                Image(systemName: "captions.bubble")
                    .foregroundColor(.ymAccent)
                Text("Download auto-subtitles (English)")
                    .font(.subheadline)
                    .foregroundColor(.ymTextPrimary)
            }
        }
        .tint(.ymAccent)
    }

    // MARK: - Warning

    private var warningSection: some View {
        Group {
            if let count = viewModel.videoCount, count > 50 {
                let estimatedGB = Double(count) * 0.15 // ~150MB per video estimate
                HStack(spacing: 10) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundColor(.ymWarning)

                    Text("This will download \(count) videos and may use ~\(String(format: "%.0f", estimatedGB)) GB of storage")
                        .font(.caption)
                        .foregroundColor(.ymWarning)
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.ymWarning.opacity(0.1))
                .cornerRadius(10)
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(Color.ymWarning.opacity(0.3), lineWidth: 1)
                )
            }
        }
    }

    // MARK: - Add Button

    private var addButton: some View {
        Button(action: {
            viewModel.addToQueue()
            dismiss()
        }) {
            HStack {
                Image(systemName: "arrow.down.circle.fill")
                Text("Add to Queue")
                    .fontWeight(.semibold)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .foregroundColor(viewModel.canAdd ? .ymBackground : .ymTextTertiary)
            .background(viewModel.canAdd ? Color.ymAccent : Color.ymSurface)
            .cornerRadius(12)
        }
        .disabled(!viewModel.canAdd)
    }
}

// MARK: - ViewModel

class PasteLinkViewModel: ObservableObject {
    @Published var urlText = ""
    @Published var isValidURL = false
    @Published var detectedType: URLType?
    @Published var selectedQuality: VideoQuality = .p1080
    @Published var downloadSubtitles = true
    @Published var isFetchingMetadata = false
    @Published var videoCount: Int?
    @Published var metadataList: [YTDLPVideoMetadata] = []

    private let downloadQueue = Container.shared.downloadQueue()

    var canAdd: Bool {
        isValidURL && !isFetchingMetadata
    }

    func checkClipboard() {
        if let clipboardString = UIPasteboard.general.string,
           URL.isYouTubeURL(clipboardString) {
            urlText = clipboardString
            validateURL()
        }
    }

    func validateURL() {
        let trimmed = urlText.trimmed
        guard !trimmed.isEmpty else {
            isValidURL = false
            detectedType = nil
            videoCount = nil
            return
        }

        let type = URL.detectURLType(trimmed)
        detectedType = type
        isValidURL = type != nil

        if let type = type {
            switch type {
            case .playlist, .channel:
                fetchPlaylistMetadata()
            case .ambiguous:
                fetchPlaylistMetadata()
            case .video:
                videoCount = nil
            }
        }
    }

    private func fetchPlaylistMetadata() {
        // Native extractor doesn't support playlist enumeration — skip metadata prefetch
        // Playlists are not supported in single-video native extraction mode
    }

    func addToQueue() {
        let url = urlText.trimmed
        guard !url.isEmpty else { return }

        Task {
            do {
                if !metadataList.isEmpty {
                    try downloadQueue.enqueuePlaylist(
                        metadataList: metadataList,
                        quality: selectedQuality,
                        playlistId: metadataList.first?.playlistId
                    )
                } else {
                    try downloadQueue.enqueueVideo(url: url, quality: selectedQuality)
                }
            } catch {
                print("Failed to enqueue: \(error)")
            }
        }

        // Save subtitle preference
        UserDefaults.standard.set(downloadSubtitles, forKey: "downloadSubtitles_preference")
    }
}

#Preview {
    PasteLinkSheet()
        .preferredColorScheme(.dark)
}
