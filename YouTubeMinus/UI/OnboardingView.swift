import SwiftUI

struct OnboardingView: View {
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false
    @State private var currentPage = 0
    @State private var showPasteSheet = false

    var body: some View {
        ZStack {
            Color.ymBackground.ignoresSafeArea()

            VStack(spacing: 0) {
                TabView(selection: $currentPage) {
                    page1.tag(0)
                    page2.tag(1)
                    page3.tag(2)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .animation(.easeInOut, value: currentPage)

                // Page indicator + button
                VStack(spacing: 24) {
                    pageIndicator

                    if currentPage == 2 {
                        Button(action: completeOnboarding) {
                            Text("Get Started")
                                .font(.headline)
                                .foregroundColor(.ymBackground)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 16)
                                .background(Color.ymAccent)
                                .cornerRadius(14)
                        }
                        .padding(.horizontal, 32)
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                    } else {
                        Button(action: { withAnimation { currentPage += 1 } }) {
                            Text("Continue")
                                .font(.headline)
                                .foregroundColor(.ymAccent)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 16)
                                .background(Color.ymSurface)
                                .cornerRadius(14)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14)
                                        .stroke(Color.ymBorder, lineWidth: 1)
                                )
                        }
                        .padding(.horizontal, 32)
                    }
                }
                .padding(.bottom, 48)
            }
        }
        .sheet(isPresented: $showPasteSheet) {
            PasteLinkSheet()
        }
    }

    // MARK: - Pages

    private var page1: some View {
        VStack(spacing: 24) {
            Spacer()

            Image(systemName: "play.square.stack.fill")
                .font(.system(size: 72, weight: .light))
                .foregroundStyle(
                    LinearGradient(
                        colors: [.ymAccent, .ymAccent.opacity(0.5)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            VStack(spacing: 12) {
                Text("Your YouTube, offline.")
                    .font(.largeTitle)
                    .fontWeight(.bold)
                    .foregroundColor(.ymTextPrimary)
                    .multilineTextAlignment(.center)

                Text("Download and organize your favorite YouTube videos for offline viewing. No ads, no buffering, always available.")
                    .font(.body)
                    .foregroundColor(.ymTextSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            }

            Spacer()
            Spacer()
        }
    }

    private var page2: some View {
        VStack(spacing: 24) {
            Spacer()

            Image(systemName: "link.badge.plus")
                .font(.system(size: 72, weight: .light))
                .foregroundStyle(
                    LinearGradient(
                        colors: [.ymAccent, .ymAccent.opacity(0.5)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            VStack(spacing: 12) {
                Text("Just paste a link.")
                    .font(.largeTitle)
                    .fontWeight(.bold)
                    .foregroundColor(.ymTextPrimary)
                    .multilineTextAlignment(.center)

                Text("Copy any YouTube video, playlist, or channel link. YouTube \u{2212} handles the rest \u{2014} downloading video, thumbnails, and subtitles automatically.")
                    .font(.body)
                    .foregroundColor(.ymTextSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            }

            // Mock paste UI
            VStack(spacing: 12) {
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.ymSurface)
                    .frame(height: 48)
                    .overlay(
                        HStack {
                            Text("https://youtube.com/watch?v=...")
                                .font(.subheadline)
                                .foregroundColor(.ymTextTertiary)
                            Spacer()
                            Image(systemName: "doc.on.clipboard")
                                .foregroundColor(.ymAccent)
                        }
                        .padding(.horizontal, 14)
                    )
                    .padding(.horizontal, 32)
            }
            .padding(.top, 8)

            Spacer()
            Spacer()
        }
    }

    private var page3: some View {
        VStack(spacing: 24) {
            Spacer()

            Image(systemName: "square.grid.2x2.fill")
                .font(.system(size: 72, weight: .light))
                .foregroundStyle(
                    LinearGradient(
                        colors: [.ymAccent, .ymAccent.opacity(0.5)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            VStack(spacing: 12) {
                Text("Everything organized.")
                    .font(.largeTitle)
                    .fontWeight(.bold)
                    .foregroundColor(.ymTextPrimary)
                    .multilineTextAlignment(.center)

                Text("Videos are automatically organized by creator and playlist. Track your progress, pick up where you left off, and enjoy with subtitles.")
                    .font(.body)
                    .foregroundColor(.ymTextSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            }

            Spacer()
            Spacer()
        }
    }

    // MARK: - Page Indicator

    private var pageIndicator: some View {
        HStack(spacing: 8) {
            ForEach(0..<3, id: \.self) { index in
                Capsule()
                    .fill(index == currentPage ? Color.ymAccent : Color.ymBorder)
                    .frame(width: index == currentPage ? 24 : 8, height: 8)
                    .animation(.easeInOut(duration: 0.2), value: currentPage)
            }
        }
    }

    private func completeOnboarding() {
        hasCompletedOnboarding = true
        // Brief delay then show paste sheet
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            showPasteSheet = true
        }
    }
}

#Preview {
    OnboardingView()
        .preferredColorScheme(.dark)
}
