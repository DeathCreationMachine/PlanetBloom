import SwiftUI

extension PlanetID {
    var name: String {
        switch self {
        case .verdant: loc("Verdant")
        case .ocean: loc("Ocean")
        case .candy: loc("Candy")
        case .dune: loc("Dune")
        case .frost: loc("Frost")
        case .ember: loc("Ember")
        case .nebula: loc("Nebula")
        }
    }

    var tagline: String {
        switch self {
        case .verdant: loc("Soft hills and a little pond.")
        case .ocean: loc("Warm water and tiny islands.")
        case .candy: loc("Marshmallow hills, all pink.")
        case .dune: loc("Golden sand and a palm oasis.")
        case .frost: loc("Fresh snow and blue ice.")
        case .ember: loc("Cosy volcanoes and glowing rivers.")
        case .nebula: loc("Violet swirls and crystal flowers.")
        }
    }

    var imageName: String { "planet_\(rawValue)" }

    /// Atmosphere glow (inner, outer).
    var glow: (Color, Color) {
        switch self {
        case .verdant: (Theme.rgb(0x9BF27A), Theme.rgb(0x3CCB8F))
        case .ocean: (Theme.rgb(0x7FE3FF), Theme.rgb(0x3A8DFF))
        case .candy: (Theme.rgb(0xFFB3D9), Theme.rgb(0xFF6FB5))
        case .dune: (Theme.rgb(0xFFD38A), Theme.rgb(0xFF8A4C))
        case .frost: (Theme.rgb(0xDDF6FF), Theme.rgb(0x8FD3FF))
        case .ember: (Theme.rgb(0xFFB066), Theme.rgb(0xFF5A3C))
        case .nebula: (Theme.rgb(0xE2B8FF), Theme.rgb(0x9B6BFF))
        }
    }

    /// The garden: sky (top, bottom), ground (light, dark) and the soil rim.
    var garden: (skyTop: Color, skyBottom: Color, ground: Color, groundDark: Color) {
        switch self {
        case .verdant: (Theme.rgb(0x8FD8FF), Theme.rgb(0xE6FFF0), Theme.rgb(0x8BD65E), Theme.rgb(0x5DAE3D))
        case .ocean: (Theme.rgb(0x6FD3FF), Theme.rgb(0xDDF8FF), Theme.rgb(0xF2DDA4), Theme.rgb(0xD9B970))
        case .candy: (Theme.rgb(0xFFC4E1), Theme.rgb(0xFFF0F7), Theme.rgb(0xFFB0CF), Theme.rgb(0xF07FAE))
        case .dune: (Theme.rgb(0xFFB37A), Theme.rgb(0xFFE8C2), Theme.rgb(0xF5C16C), Theme.rgb(0xDB9B45))
        case .frost: (Theme.rgb(0xA9DDFF), Theme.rgb(0xF2FBFF), Theme.rgb(0xF4FBFF), Theme.rgb(0xBFDDF2))
        case .ember: (Theme.rgb(0x6B3A7A), Theme.rgb(0xFF9E6B), Theme.rgb(0x7A5A6B), Theme.rgb(0x553D4C))
        case .nebula: (Theme.rgb(0x7B5BFF), Theme.rgb(0xF0D9FF), Theme.rgb(0xC5A6FF), Theme.rgb(0x9A78E6))
        }
    }

    /// Text on the garden sky: dark on the bright skies, light on Ember.
    var gardenText: Color { self == .ember ? .white : Theme.rgb(0x1E1A3A) }
}

extension PlantKind {
    var name: String {
        switch self {
        case .carrot: loc("Carrot")
        case .tomato: loc("Tomato")
        case .eggplant: loc("Eggplant")
        case .pumpkin: loc("Pumpkin")
        case .strawberry: loc("Strawberry")
        case .watermelon: loc("Watermelon")
        case .grapes: loc("Grapes")
        case .apple: loc("Apple tree")
        case .orange: loc("Orange tree")
        case .palm: loc("Date palm")
        case .tulip: loc("Tulips")
        case .sunflower: loc("Sunflower")
        case .roseRed: loc("Red roses")
        case .rosePink: loc("Pink roses")
        }
    }

    var imageName: String {
        switch self {
        case .roseRed: "plant_rose_red"
        case .rosePink: "plant_rose_pink"
        default: "plant_\(rawValue)"
        }
    }
}

extension PlantCategory {
    var name: String {
        switch self {
        case .vegetable: loc("Vegetables")
        case .fruit: loc("Fruits")
        case .tree: loc("Fruit trees")
        case .flower: loc("Flowers and roses")
        }
    }

    var symbol: String {
        switch self {
        case .vegetable: "carrot.fill"
        case .fruit: "basket.fill"
        case .tree: "tree.fill"
        case .flower: "camera.macro"
        }
    }
}

extension GrowthStage {
    var name: String {
        switch self {
        case .seed: loc("Seed")
        case .sprout: loc("Sprout")
        case .young: loc("Growing")
        case .grown: loc("Fully grown")
        }
    }
}

/// The art for a plant at a growth stage, sitting on its soil mound.
struct PlantArt: View {
    let kind: PlantKind
    let stage: GrowthStage

    var body: some View {
        GeometryReader { geo in
            let s = min(geo.size.width, geo.size.height)
            ZStack(alignment: .bottom) {
                switch stage {
                case .seed:
                    SeedMound().frame(width: s * 0.5, height: s * 0.22).padding(.bottom, s * 0.06)
                case .sprout:
                    Image("plant_sprout").resizable().scaledToFit().frame(width: s * 0.85)
                case .young:
                    Image(kind.imageName).resizable().scaledToFit().frame(width: s * 0.72).saturation(0.85)
                case .grown:
                    Image(kind.imageName).resizable().scaledToFit().frame(width: s)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .bottom)
        }
        .accessibilityHidden(true)
    }
}

/// A freshly planted seed: a small soil mound with a seed peeking out.
struct SeedMound: View {
    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            ZStack {
                Ellipse().fill(LinearGradient(colors: [Theme.rgb(0xA0683F), Theme.rgb(0x7A4A2A)], startPoint: .top, endPoint: .bottom))
                Ellipse().fill(Theme.rgb(0xF2D27A)).frame(width: w * 0.16, height: h * 0.34).rotationEffect(.degrees(-20)).offset(y: -h * 0.22)
            }
        }
    }
}
