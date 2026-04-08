import SwiftUI
import Factory

struct SettingsView: View {
    @AppStorage("defaultQuality") private var defaultQuality = "1080p"
    @AppStorage("downloadSubtitles_preference") private var downloadSubtitles = true
    @AppStorage("subtitleLanguage") private var subtitleLanguage = "en"
    @AppStorage("maxConcurrentDownloads") private var maxConcurrent = 2
    @AppStorage("wifiOnlyDownloads") private var wifiOnly = true

    @State private var showDeleteConfirmation = false

    var body: some View {
        NavigationStack {
            List {
                downloadsSection
                storageSection
                aboutSection
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(Color.ymBackground)
            .navigationTitle("Settings")
            .alert("Delete All Downloads", isPresented: $showDeleteConfirmation) {
                Button("Delete", role: .destructive) {
                    deleteAllDownloads()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This will permanently delete all downloaded videos and free up storage. This action cannot be undone.")
            }
        }
    }

    // MARK: - Downloads Section

    private var downloadsSection: some View {
        Section {
            // Default quality
            Picker("Default Quality", selection: $defaultQuality) {
                ForEach(VideoQuality.allCases) { quality in
                    Text(quality.rawValue).tag(quality.rawValue)
                }
            }
            .foregroundColor(.ymTextPrimary)

            // Auto-download subtitles
            Toggle("Auto-download Subtitles", isOn: $downloadSubtitles)
                .tint(.ymAccent)
                .foregroundColor(.ymTextPrimary)

            // Subtitle language
            HStack {
                Text("Subtitle Language")
                    .foregroundColor(.ymTextPrimary)
                Spacer()
                TextField("en", text: $subtitleLanguage)
                    .multilineTextAlignment(.trailing)
                    .foregroundColor(.ymTextSecondary)
                    .frame(width: 60)
            }

            // Max concurrent downloads
            Stepper(value: $maxConcurrent, in: 1...5) {
                HStack {
                    Text("Max Concurrent")
                        .foregroundColor(.ymTextPrimary)
                    Spacer()
                    Text("\(maxConcurrent)")
                        .foregroundColor(.ymTextSecondary)
                        .monospacedDigit()
                }
            }

            // Wi-Fi only
            Toggle("Download on Wi-Fi Only", isOn: $wifiOnly)
                .tint(.ymAccent)
                .foregroundColor(.ymTextPrimary)
        } header: {
            Text("DOWNLOADS")
                .font(.subheadline)
                .fontWeight(.semibold)
                .foregroundColor(.ymTextSecondary)
                .tracking(0.8)
        }
        .listRowBackground(Color.ymSurface)
    }

    // MARK: - Storage Section

    private var storageSection: some View {
        Section {
            NavigationLink(destination: StorageView()) {
                HStack {
                    Text("Storage Usage")
                        .foregroundColor(.ymTextPrimary)
                    Spacer()
                    Text(formattedLibrarySize)
                        .foregroundColor(.ymTextSecondary)
                }
            }

            Button(action: { showDeleteConfirmation = true }) {
                HStack {
                    Image(systemName: "trash.fill")
                    Text("Delete All Downloads")
                }
                .foregroundColor(.ymDestructive)
            }
        } header: {
            Text("STORAGE")
                .font(.subheadline)
                .fontWeight(.semibold)
                .foregroundColor(.ymTextSecondary)
                .tracking(0.8)
        }
        .listRowBackground(Color.ymSurface)
    }

    // MARK: - About Section

    private var aboutSection: some View {
        Section {
            HStack {
                Text("App Version")
                    .foregroundColor(.ymTextPrimary)
                Spacer()
                Text(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0")
                    .foregroundColor(.ymTextSecondary)
            }

            HStack {
                Text("Extractor")
                    .foregroundColor(.ymTextPrimary)
                Spacer()
                Text("Native (InnerTube)")
                    .foregroundColor(.ymTextSecondary)
            }
        } header: {
            Text("ABOUT")
                .font(.subheadline)
                .fontWeight(.semibold)
                .foregroundColor(.ymTextSecondary)
                .tracking(0.8)
        }
        .listRowBackground(Color.ymSurface)
    }

    // MARK: - Helpers

    private var formattedLibrarySize: String {
        let bytes = FileSystemHelper.totalLibrarySize()
        return ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }

    private func deleteAllDownloads() {
        try? FileSystemHelper.deleteAllLibraryFiles()
        let db = Container.shared.databaseManager()
        try? db.write { database in
            try database.execute(sql: "DELETE FROM videos")
            try database.execute(sql: "DELETE FROM playlists")
            try database.execute(sql: "DELETE FROM creators")
        }
    }
}

#Preview {
    SettingsView()
        .preferredColorScheme(.dark)
}
