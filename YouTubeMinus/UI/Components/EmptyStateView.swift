import SwiftUI

struct EmptyStateView: View {
    let icon: String
    let title: LocalizedStringKey
    let message: LocalizedStringKey
    var actionTitle: LocalizedStringKey?
    var action: (() -> Void)?

    var body: some View {
        VStack(spacing: 16) {
            Spacer()

            Image(systemName: icon)
                .font(.system(size: 48, weight: .light))
                .foregroundColor(.ymTextTertiary)

            Text(title)
                .font(.title3)
                .fontWeight(.semibold)
                .foregroundColor(.ymTextPrimary)

            Text(message)
                .font(.subheadline)
                .foregroundColor(.ymTextSecondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)

            if let actionTitle = actionTitle, let action = action {
                Button(action: action) {
                    Text(actionTitle)
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .foregroundColor(.ymBackground)
                        .padding(.horizontal, 24)
                        .padding(.vertical, 12)
                        .background(Color.ymAccent)
                        .cornerRadius(10)
                }
                .padding(.top, 8)
            }

            Spacer()
        }
        .frame(maxWidth: .infinity)
    }
}

struct ToastView: View {
    let message: String
    let isError: Bool

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                .foregroundColor(isError ? .ymWarning : .ymSuccess)

            Text(message)
                .font(.subheadline)
                .fontWeight(.medium)
                .foregroundColor(.ymTextPrimary)
                .lineLimit(2)

            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Color.ymSurfaceElevated)
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(isError ? Color.ymWarning.opacity(0.3) : Color.ymSuccess.opacity(0.3), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.3), radius: 10, y: 5)
        .padding(.horizontal, 16)
    }
}

struct ToastModifier: ViewModifier {
    @Binding var isPresented: Bool
    let message: String
    let isError: Bool

    func body(content: Content) -> some View {
        ZStack(alignment: .top) {
            content

            if isPresented {
                ToastView(message: message, isError: isError)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .zIndex(100)
                    .padding(.top, 8)
                    .onAppear {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                            withAnimation {
                                isPresented = false
                            }
                        }
                    }
            }
        }
        .animation(.spring(response: 0.4), value: isPresented)
    }
}

extension View {
    func toast(isPresented: Binding<Bool>, message: String, isError: Bool = false) -> some View {
        modifier(ToastModifier(isPresented: isPresented, message: message, isError: isError))
    }
}

#Preview {
    ZStack {
        Color.ymBackground.ignoresSafeArea()

        VStack(spacing: 24) {
            EmptyStateView(
                icon: "square.grid.2x2",
                title: "No Videos Yet",
                message: "Paste a YouTube link to start building your offline library.",
                actionTitle: "Add Video",
                action: {}
            )

            ToastView(message: "Download completed successfully", isError: false)
            ToastView(message: "Network connection lost", isError: true)
        }
    }
}
