import SwiftUI
import Factory

struct CreatorsView: View {
    @StateObject private var library = Container.shared.libraryManager()

    var body: some View {
        ScrollView {
            LazyVGrid(columns: [
                GridItem(.flexible()),
                GridItem(.flexible()),
                GridItem(.flexible())
            ], spacing: 20) {
                ForEach(library.creators) { creator in
                    NavigationLink(destination: CreatorDetailView(creator: creator)) {
                        VStack(spacing: 8) {
                            CreatorAvatarView(creator: creator, size: 80)

                            Text(creator.name)
                                .font(.caption)
                                .fontWeight(.medium)
                                .foregroundColor(.ymTextPrimary)
                                .lineLimit(2)
                                .multilineTextAlignment(.center)

                            Text("\(library.videoCount(for: creator.id)) videos")
                                .font(.system(size: 10))
                                .foregroundColor(.ymTextTertiary)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(16)
        }
        .background(Color.ymBackground)
        .navigationTitle("Creators")
        .onAppear {
            library.refresh()
        }
    }
}

#Preview {
    NavigationStack {
        CreatorsView()
    }
    .preferredColorScheme(.dark)
}
