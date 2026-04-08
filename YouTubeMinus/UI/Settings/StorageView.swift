import SwiftUI
import Factory

struct StorageView: View {
    @State private var creatorsWithStats: [CreatorService.CreatorWithStats] = []
    @State private var totalSize: Int64 = 0

    private let creatorService = Container.shared.creatorService()

    var body: some View {
        List {
            Section {
                HStack {
                    Text("Total Library Size")
                        .foregroundColor(.ymTextPrimary)
                    Spacer()
                    Text(ByteCountFormatter.string(fromByteCount: totalSize, countStyle: .file))
                        .foregroundColor(.ymAccent)
                        .fontWeight(.semibold)
                }

                HStack {
                    Text("Available Space")
                        .foregroundColor(.ymTextPrimary)
                    Spacer()
                    Text(ByteCountFormatter.string(fromByteCount: FileSystemHelper.availableDiskSpace(), countStyle: .file))
                        .foregroundColor(.ymTextSecondary)
                }
            } header: {
                Text("OVERVIEW")
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundColor(.ymTextSecondary)
                    .tracking(0.8)
            }
            .listRowBackground(Color.ymSurface)

            Section {
                if creatorsWithStats.isEmpty {
                    Text("No downloaded content")
                        .foregroundColor(.ymTextTertiary)
                        .font(.subheadline)
                } else {
                    ForEach(creatorsWithStats.sorted(by: { $0.storageBytes > $1.storageBytes })) { stat in
                        HStack(spacing: 12) {
                            CreatorAvatarView(creator: stat.creator, size: 40)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(stat.creator.name)
                                    .font(.subheadline)
                                    .fontWeight(.medium)
                                    .foregroundColor(.ymTextPrimary)

                                Text("\(stat.videoCount) videos")
                                    .font(.caption)
                                    .foregroundColor(.ymTextSecondary)
                            }

                            Spacer()

                            Text(stat.formattedStorage)
                                .font(.subheadline)
                                .fontWeight(.medium)
                                .foregroundColor(.ymTextSecondary)
                                .monospacedDigit()
                        }
                        .padding(.vertical, 4)
                    }
                }
            } header: {
                Text("PER CREATOR")
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundColor(.ymTextSecondary)
                    .tracking(0.8)
            }
            .listRowBackground(Color.ymSurface)
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(Color.ymBackground)
        .navigationTitle("Storage")
        .onAppear {
            loadStats()
        }
    }

    private func loadStats() {
        totalSize = FileSystemHelper.totalLibrarySize()
        creatorsWithStats = (try? creatorService.creatorsWithStats()) ?? []
    }
}

#Preview {
    NavigationStack {
        StorageView()
    }
    .preferredColorScheme(.dark)
}
