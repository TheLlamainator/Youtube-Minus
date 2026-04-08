import SwiftUI

struct ProgressRingView: View {
    let progress: Double
    let lineWidth: CGFloat
    let size: CGFloat

    init(progress: Double, lineWidth: CGFloat = 3, size: CGFloat = 24) {
        self.progress = progress
        self.lineWidth = lineWidth
        self.size = size
    }

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.ymBorder, lineWidth: lineWidth)

            Circle()
                .trim(from: 0, to: progress)
                .stroke(Color.ymAccent, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.easeInOut(duration: 0.3), value: progress)
        }
        .frame(width: size, height: size)
    }
}

struct ProgressBarView: View {
    let progress: Double

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Rectangle()
                    .fill(Color.ymBorder)

                Rectangle()
                    .fill(Color.ymAccent)
                    .frame(width: geometry.size.width * min(progress, 1.0))
                    .animation(.easeInOut(duration: 0.3), value: progress)
            }
        }
        .frame(height: 2)
    }
}

#Preview {
    VStack(spacing: 20) {
        ProgressRingView(progress: 0.45)
        ProgressRingView(progress: 0.75, size: 40)
        ProgressBarView(progress: 0.6)
            .frame(width: 200)
    }
    .padding()
    .background(Color.ymBackground)
}
