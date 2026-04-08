import SwiftUI
import Combine

enum SubtitleSize: String, CaseIterable, Identifiable {
    case small = "Small"
    case medium = "Medium"
    case large = "Large"
    case extraLarge = "Extra Large"

    var id: String { rawValue }

    var fontSize: CGFloat {
        switch self {
        case .small: return 13
        case .medium: return 16
        case .large: return 20
        case .extraLarge: return 26
        }
    }
}

enum SubtitleOutlineStyle: String, CaseIterable, Identifiable {
    case none = "No Outline"
    case thin = "Thin"
    case thick = "Thick"

    var id: String { rawValue }

    var strokeWidth: CGFloat {
        switch self {
        case .none: return 0
        case .thin: return 1
        case .thick: return 2.5
        }
    }
}

enum SubtitleAnimation: String, CaseIterable, Identifiable {
    case none = "None"
    case fade = "Fade"
    case crossfade = "Crossfade"

    var id: String { rawValue }

    var transition: AnyTransition {
        switch self {
        case .none: return .identity
        case .fade: return .opacity
        case .crossfade: return .opacity
        }
    }

    var animationDuration: Double {
        switch self {
        case .none: return 0
        case .fade: return 0.2
        case .crossfade: return 0.35
        }
    }
}

class SubtitleSettings: ObservableObject {
    @Published var isEnabled: Bool {
        didSet { UserDefaults.standard.set(isEnabled, forKey: "subtitle_enabled") }
    }
    @Published var size: SubtitleSize {
        didSet { UserDefaults.standard.set(size.rawValue, forKey: "subtitle_size") }
    }
    @Published var outlineStyle: SubtitleOutlineStyle {
        didSet { UserDefaults.standard.set(outlineStyle.rawValue, forKey: "subtitle_outline") }
    }
    @Published var animation: SubtitleAnimation {
        didSet { UserDefaults.standard.set(animation.rawValue, forKey: "subtitle_animation") }
    }
    @Published var backgroundColor: Double {
        didSet { UserDefaults.standard.set(backgroundColor, forKey: "subtitle_bg_opacity") }
    }

    static let shared = SubtitleSettings()

    private init() {
        let defaults = UserDefaults.standard
        self.isEnabled = defaults.object(forKey: "subtitle_enabled") as? Bool ?? true
        self.size = SubtitleSize(rawValue: defaults.string(forKey: "subtitle_size") ?? "") ?? .medium
        self.outlineStyle = SubtitleOutlineStyle(rawValue: defaults.string(forKey: "subtitle_outline") ?? "") ?? .none
        self.animation = SubtitleAnimation(rawValue: defaults.string(forKey: "subtitle_animation") ?? "") ?? .fade
        self.backgroundColor = defaults.object(forKey: "subtitle_bg_opacity") as? Double ?? 0.65
    }
}
