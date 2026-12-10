//
//  Theme.swift
//  iPhone Organiser
//
//  Four visual styles, each with a light and a dark palette, and type that
//  scales with Dynamic Type.
//

import SwiftUI
import UIKit

// MARK: - Appearance

enum AppearanceMode: String, CaseIterable, Identifiable {
    case system
    case dark
    case light

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: return "Match iPhone"
        case .dark: return "Dark"
        case .light: return "Light"
        }
    }

    var symbolName: String {
        switch self {
        case .system: return "circle.lefthalf.filled"
        case .dark: return "moon.stars.fill"
        case .light: return "sun.max.fill"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .dark: return .dark
        case .light: return .light
        }
    }
}

// MARK: - Visual style

/// A colour style. Each style works in both dark and light mode.
enum ThemeStyle: String, CaseIterable, Identifiable {
    case midnight
    case ocean
    case forest
    case sand

    var id: String { rawValue }

    var title: String {
        switch self {
        case .midnight: return "Midnight"
        case .ocean: return "Ocean"
        case .forest: return "Forest"
        case .sand: return "Sand"
        }
    }

    var summary: String {
        switch self {
        case .midnight: return "Indigo and violet"
        case .ocean: return "Blue and teal"
        case .forest: return "Green and gold"
        case .sand: return "Warm amber and clay"
        }
    }

    var symbolName: String {
        switch self {
        case .midnight: return "moon.stars.fill"
        case .ocean: return "water.waves"
        case .forest: return "leaf.fill"
        case .sand: return "sun.max.fill"
        }
    }

    /// The colours behind the style, for the picker swatches.
    var swatch: [Color] {
        let colours = self.colours
        return [Color(hex: colours.background.dark),
                Color(hex: colours.surface.dark),
                Color(hex: colours.accent.dark),
                Color(hex: colours.accent2.dark)]
    }

    var colours: StyleColours {
        switch self {
        case .midnight:
            return StyleColours(
                background: Pair(light: 0xF4F5F9, dark: 0x0A0C11),
                surface: Pair(light: 0xFFFFFF, dark: 0x141822),
                raised: Pair(light: 0xF7F8FC, dark: 0x1B2130),
                sunken: Pair(light: 0xEDEFF6, dark: 0x10141C),
                accent: Pair(light: 0x3F5BE0, dark: 0x7A93FF),
                accent2: Pair(light: 0x6B3FCE, dark: 0xB291FF)
            )
        case .ocean:
            return StyleColours(
                background: Pair(light: 0xEFF6FB, dark: 0x06111A),
                surface: Pair(light: 0xFFFFFF, dark: 0x0D1F2C),
                raised: Pair(light: 0xF4FAFE, dark: 0x142C3D),
                sunken: Pair(light: 0xE4F0F9, dark: 0x091821),
                accent: Pair(light: 0x0B6FA4, dark: 0x4FC3F7),
                accent2: Pair(light: 0x0E8C7A, dark: 0x7FD8C8)
            )
        case .forest:
            return StyleColours(
                background: Pair(light: 0xF1F7F2, dark: 0x08120D),
                surface: Pair(light: 0xFFFFFF, dark: 0x12211A),
                raised: Pair(light: 0xF6FBF7, dark: 0x1A2F24),
                sunken: Pair(light: 0xE7F1EA, dark: 0x0B1912),
                accent: Pair(light: 0x1E7A43, dark: 0x6FD08C),
                accent2: Pair(light: 0x8A6D1F, dark: 0xD7C46A)
            )
        case .sand:
            return StyleColours(
                background: Pair(light: 0xFAF5EC, dark: 0x120F0B),
                surface: Pair(light: 0xFFFFFF, dark: 0x1F1A13),
                raised: Pair(light: 0xFDF9F2, dark: 0x2A2318),
                sunken: Pair(light: 0xF2EADC, dark: 0x17120C),
                accent: Pair(light: 0xA8621A, dark: 0xE8A94F),
                accent2: Pair(light: 0xA94430, dark: 0xD97B66)
            )
        }
    }
}

struct Pair {
    let light: UInt32
    let dark: UInt32
}

struct StyleColours {
    let background: Pair
    let surface: Pair
    let raised: Pair
    let sunken: Pair
    let accent: Pair
    let accent2: Pair
}

/// Keeps the user's style and appearance choices.
final class ThemeStore: ObservableObject {

    /// The style the palette reads. One app, one store.
    static var currentStyle: ThemeStyle = .midnight

    @Published var appearance: AppearanceMode {
        didSet {
            UserDefaults.standard.set(appearance.rawValue, forKey: AppConfig.Storage.appearanceKey)
            ThemeStore.apply(style: style)
        }
    }

    @Published var style: ThemeStyle {
        didSet {
            UserDefaults.standard.set(style.rawValue, forKey: AppConfig.Storage.styleKey)
            ThemeStore.apply(style: style)
        }
    }

    init() {
        let rawAppearance = UserDefaults.standard.string(forKey: AppConfig.Storage.appearanceKey) ?? ""
        appearance = AppearanceMode(rawValue: rawAppearance) ?? .dark
        let rawStyle = UserDefaults.standard.string(forKey: AppConfig.Storage.styleKey) ?? ""
        style = ThemeStyle(rawValue: rawStyle) ?? .midnight
        ThemeStore.currentStyle = style
    }

    private static func apply(style: ThemeStyle) {
        currentStyle = style
    }
}

// MARK: - Palette

/// Colours are dynamic: they follow the style and the appearance setting.
enum Palette {

    private static var colours: StyleColours { ThemeStore.currentStyle.colours }

    private static func dynamic(_ pair: Pair) -> Color {
        Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? UIColor(hex: pair.dark) : UIColor(hex: pair.light)
        })
    }

    static var background: Color { dynamic(colours.background) }
    static var backgroundDeep: Color { dynamic(Pair(light: 0xE9EBF2, dark: 0x06070A)) }
    static var surface: Color { dynamic(colours.surface) }
    static var surfaceRaised: Color { dynamic(colours.raised) }
    static var surfaceSunken: Color { dynamic(colours.sunken) }

    static var stroke: Color {
        Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(hex: colours.raised.dark).blended(with: .white, amount: 0.14)
                : UIColor(hex: 0xD8DCE8)
        })
    }

    static var strokeStrong: Color {
        Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(hex: colours.raised.dark).blended(with: .white, amount: 0.24)
                : UIColor(hex: 0xC2C8D8)
        })
    }

    static let textPrimary = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark ? UIColor(hex: 0xF3F5FA) : UIColor(hex: 0x0D1017)
    })
    static let textSecondary = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark ? UIColor(hex: 0x9AA4B6) : UIColor(hex: 0x5A6373)
    })
    static let textTertiary = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark ? UIColor(hex: 0x6C7688) : UIColor(hex: 0x8B93A3)
    })

    static var accent: Color { dynamic(colours.accent) }
    static var accentSoft: Color { accent.opacity(0.16) }
    static var violet: Color { dynamic(colours.accent2) }

    static let mint = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark ? UIColor(hex: 0x4BE3C4) : UIColor(hex: 0x0F9E86)
    })
    static let amber = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark ? UIColor(hex: 0xFFB65C) : UIColor(hex: 0xC77A12)
    })
    static let rose = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark ? UIColor(hex: 0xFF7B8A) : UIColor(hex: 0xD03A4E)
    })
    static let calendarTint = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark ? UIColor(hex: 0xFF9A73) : UIColor(hex: 0xC2410C)
    })

    /// Strong background for the primary button.
    static var accentSolid: Color { accent }

    static func accentGradient(_ scheme: ColorScheme) -> LinearGradient {
        let top = accent
        let bottom = violet
        return LinearGradient(colors: [top, bottom], startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

// MARK: - Typography (all styles scale with Dynamic Type)

enum Typeface {
    static let display = Font.system(.largeTitle, design: .rounded, weight: .bold)
    static let title = Font.system(.title2, design: .rounded, weight: .bold)
    static let titleSmall = Font.system(.title3, design: .rounded, weight: .semibold)
    static let headline = Font.system(.headline, design: .rounded, weight: .semibold)
    static let subheadline = Font.system(.subheadline, design: .rounded, weight: .medium)
    static let body = Font.system(.body, design: .default, weight: .regular)
    static let bodyMedium = Font.system(.body, design: .default, weight: .medium)
    static let callout = Font.system(.callout, design: .default, weight: .regular)
    static let footnote = Font.system(.footnote, design: .rounded, weight: .medium)
    static let caption = Font.system(.caption, design: .rounded, weight: .medium)
    static let captionBold = Font.system(.caption, design: .rounded, weight: .bold)
    static let number = Font.system(.largeTitle, design: .rounded, weight: .semibold).monospacedDigit()
}

// MARK: - Metrics

enum Metrics {
    static let cardRadius: CGFloat = 22
    static let smallRadius: CGFloat = 14
    static let chipRadius: CGFloat = 10
    static let screenPadding: CGFloat = 20
    static let cardPadding: CGFloat = 18
    static let sectionGap: CGFloat = 26
    static let tabBarHeight: CGFloat = 64
}

// MARK: - Colour helpers

extension Color {
    init(hex: UInt32) {
        let r = Double((hex >> 16) & 0xFF) / 255
        let g = Double((hex >> 8) & 0xFF) / 255
        let b = Double(hex & 0xFF) / 255
        self.init(.sRGB, red: r, green: g, blue: b, opacity: 1)
    }

    init(hexString: String) {
        var cleaned = hexString.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.hasPrefix("#") { cleaned.removeFirst() }
        if let value = UInt32(cleaned, radix: 16) {
            self.init(hex: value)
        } else {
            self.init(hex: 0x5B75FF)
        }
    }
}

extension UIColor {
    convenience init(hex: UInt32) {
        let r = CGFloat((hex >> 16) & 0xFF) / 255
        let g = CGFloat((hex >> 8) & 0xFF) / 255
        let b = CGFloat(hex & 0xFF) / 255
        self.init(red: r, green: g, blue: b, alpha: 1)
    }

    /// A simple blend, used to build strokes that fit any style.
    func blended(with target: UIColor, amount: CGFloat) -> UIColor {
        var r1: CGFloat = 0, g1: CGFloat = 0, b1: CGFloat = 0, a1: CGFloat = 0
        var r2: CGFloat = 0, g2: CGFloat = 0, b2: CGFloat = 0, a2: CGFloat = 0
        getRed(&r1, green: &g1, blue: &b1, alpha: &a1)
        target.getRed(&r2, green: &g2, blue: &b2, alpha: &a2)
        let t = max(0, min(1, amount))
        return UIColor(red: r1 + (r2 - r1) * t,
                       green: g1 + (g2 - g1) * t,
                       blue: b1 + (b2 - b1) * t,
                       alpha: 1)
    }
}
