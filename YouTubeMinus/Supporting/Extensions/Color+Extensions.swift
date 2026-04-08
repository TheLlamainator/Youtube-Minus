import SwiftUI

extension Color {
    static let ymBackground      = Color(hex: "#000000")
    static let ymSurface         = Color(hex: "#0F0F0F")
    static let ymSurfaceElevated = Color(hex: "#1A1A1A")
    static let ymBorder          = Color(white: 1, opacity: 0.08)
    static let ymBorderSubtle    = Color(white: 1, opacity: 0.05)
    static let ymAccent          = Color(hex: "#5B9CF6")
    static let ymTextPrimary     = Color(white: 1, opacity: 0.95)
    static let ymTextSecondary   = Color(white: 1, opacity: 0.45)
    static let ymTextTertiary    = Color(white: 1, opacity: 0.25)
    static let ymSuccess         = Color(hex: "#34C759")
    static let ymWarning         = Color(hex: "#FF9F0A")
    static let ymDestructive     = Color(hex: "#FF453A")

    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3:
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6:
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8:
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 0, 0, 0)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}
