import Foundation

/// User preferences, kept in `UserDefaults` so they survive relaunches.
@MainActor
final class AppSettings: ObservableObject {
    enum GrainLevel: Int, CaseIterable, Identifiable {
        case off, light, normal, strong

        var id: Int { rawValue }

        var title: String {
            switch self {
            case .off: "Kapalı"
            case .light: "Hafif"
            case .normal: "Normal"
            case .strong: "Güçlü"
            }
        }

        /// Multiplies each look's own grain amount.
        var scale: Float {
            switch self {
            case .off: 0
            case .light: 0.5
            case .normal: 1
            case .strong: 1.6
            }
        }
    }

    private let defaults: UserDefaults

    @Published var grain: GrainLevel { didSet { defaults.set(grain.rawValue, forKey: Key.grain) } }
    @Published var remembersChoices: Bool { didSet { defaults.set(remembersChoices, forKey: Key.remember) } }
    @Published var showsTips: Bool { didSet { defaults.set(showsTips, forKey: Key.tips) } }
    @Published var savesOriginal: Bool { didSet { defaults.set(savesOriginal, forKey: Key.original) } }

    /// The last look and guide, restored at launch when `remembersChoices` is on.
    var lastPresetID: String? {
        get { defaults.string(forKey: Key.preset) }
        set { defaults.set(newValue, forKey: Key.preset) }
    }
    var lastGuideIndex: Int {
        get { defaults.integer(forKey: Key.guide) }
        set { defaults.set(newValue, forKey: Key.guide) }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        defaults.register(defaults: [Key.grain: GrainLevel.normal.rawValue, Key.remember: true, Key.tips: true])
        grain = GrainLevel(rawValue: defaults.integer(forKey: Key.grain)) ?? .normal
        remembersChoices = defaults.bool(forKey: Key.remember)
        showsTips = defaults.bool(forKey: Key.tips)
        savesOriginal = defaults.bool(forKey: Key.original)
    }

    private enum Key {
        static let grain = "grainLevel"
        static let remember = "remembersChoices"
        static let tips = "showsTips"
        static let original = "savesOriginal"
        static let preset = "lastPresetID"
        static let guide = "lastGuideIndex"
    }
}
