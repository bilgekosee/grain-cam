import Foundation

/// The kind of photo being taken. Each kind has its own framing rules
/// (see `GuidePlan`).
enum SceneKind: String, CaseIterable, Equatable {
    case general, landscape, person, portrait, food, drink, architecture

    var title: String {
        switch self {
        case .general: "Genel"
        case .landscape: "Manzara"
        case .person: "Kişi"
        case .portrait: "Portre"
        case .food: "Yemek"
        case .drink: "İçecek"
        case .architecture: "Bina"
        }
    }

    /// Vision `VNClassifyImageRequest` labels that point to each kind.
    /// Checked against `supportedIdentifiers()`; people are found by face
    /// and body detection instead, not by these labels.
    static let labels: [SceneKind: [String]] = [
        .landscape: ["sky", "blue_sky", "mountain", "ocean", "lake", "beach", "forest", "hill",
                     "sunset_sunrise", "shore", "cliff", "waterfall", "snow", "river", "grass"],
        .food: ["food", "plate", "pizza", "dessert", "cake", "bread", "fruit", "sandwich",
                "ice_cream", "tableware", "bowl"],
        .drink: ["drink", "coffee", "cup", "mug", "drinking_glass", "wine", "juice",
                 "bottle", "wine_bottle"],
        .architecture: ["building", "skyscraper", "cityscape", "street", "bridge", "tower",
                        "structure", "ruins"],
    ]

    /// Reverse lookup: label → kind.
    static let byLabel: [String: SceneKind] = {
        var map: [String: SceneKind] = [:]
        for (kind, labels) in labels { for label in labels { map[label] = kind } }
        return map
    }()
}
