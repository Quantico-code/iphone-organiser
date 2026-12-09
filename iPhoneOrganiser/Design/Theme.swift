//
//  Theme.swift
//  iPhone Organiser
//
//  Dark-first palette with a light option, and type that scales with Dynamic Type.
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

/// Keeps the user's appearance choice. Dark is the default.
final class ThemeStore: ObservableObject {

    @Published var appearance: AppearanceMode {
        didSet { UserDefaults.standard.set(appearance.rawValue, forKey: AppConfig.Storage.appearanceKey) }
    }

    init() {
        let raw = UserDefaults.standard.string(forKey: AppConfig.Storage.appearanceKey) ?? ""
        appearance = AppearanceMode(rawValue: raw) ?? .dark
    }
}

// MARK: - Palette

/// Colours are dynamic: they follow the appearance setting automatically.
enum Palette {

    private static func dynamic(light: UInt32, dark: UInt32) -> Color {
        Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light)
        })
    }

    static let background = dynamic(light: 0xF4F5F9, dark: 0x0A0C11)
    static let backgroundDeep = dynamic(light: 0xE9EBF2, dark: 0x06070A)
    static let surface = dynamic(light: 0xFFFFFF, dark: 0x141822)
    static let surfaceRaised = dynamic(light: 0xF7F8FC, dark: 0x1B2130)
    static let surfaceSunken = dynamic(light: 0xEDEFF6, dark: 0x10141C)

    static let stroke = dynamic(light: 0xD8DCE8, dark: 0x252C3B)
    static let strokeStrong = dynamic(light: 0xC2C8D8, dark: 0x333C4F)

    static let textPrimary = dynamic(light: 0x0D1017, dark: 0xF3F5FA)
    static let textSecondary = dynamic(light: 0x5A6373, dark: 0x9AA4B6)
    static let textTertiary = dynamic(light: 0x8B93A3, dark: 0x6C7688)

    static let accent = dynamic(light: 0x3F5BE0, dark: 0x7A93FF)
    static let accentSoft = dynamic(light: 0xE5E9FF, dark: 0x1D2545)
    static let mint = dynamic(light: 0x0F9E86, dark: 0x4BE3C4)
    static let amber = dynamic(light: 0xC77A12, dark: 0xFFB65C)
    static let rose = dynamic(light: 0xD03A4E, dark: 0xFF7B8A)
    static let violet = dynamic(light: 0x6B3FCE, dark: 0xB291FF)

    /// Strong background for the primary button.
    static let accentSolid = Color(uiColor: UIColor(hex: 0x5B75FF))

    static func accentGradient(_ scheme: ColorScheme) -> LinearGradient {
        let top = scheme == .dark ? Color(hex: 0x7E95FF) : Color(hex: 0x4B65E8)
        let bottom = scheme == .dark ? Color(hex: 0x5A55D6) : Color(hex: 0x3448C4)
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
}
