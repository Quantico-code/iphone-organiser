//
//  Components.swift
//  iPhone Organiser
//
//  Small, reusable pieces of the design system.
//

import SwiftUI

// MARK: - Cards

struct CardBackground: ViewModifier {
    var fill: Color = Palette.surface
    var radius: CGFloat = Metrics.cardRadius
    var padding: CGFloat = Metrics.cardPadding

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(fill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(Palette.stroke, lineWidth: 1)
            )
    }
}

extension View {
    func cardStyle(fill: Color = Palette.surface,
                   radius: CGFloat = Metrics.cardRadius,
                   padding: CGFloat = Metrics.cardPadding) -> some View {
        modifier(CardBackground(fill: fill, radius: radius, padding: padding))
    }
}

// MARK: - Section header

struct SectionHeader: View {
    let title: String
    var subtitle: String?
    var accessory: AnyView?

    init(_ title: String, subtitle: String? = nil) {
        self.title = title
        self.subtitle = subtitle
        self.accessory = nil
    }

    init<A: View>(_ title: String, subtitle: String? = nil, @ViewBuilder accessory: () -> A) {
        self.title = title
        self.subtitle = subtitle
        self.accessory = AnyView(accessory())
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(Typeface.headline)
                    .foregroundStyle(Palette.textPrimary)
                if let subtitle = subtitle {
                    Text(subtitle)
                        .font(Typeface.caption)
                        .foregroundStyle(Palette.textSecondary)
                }
            }
            .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            if let accessory = accessory {
                accessory
            }
        }
    }
}

// MARK: - Chips

struct Chip: View {
    let text: String
    var symbolName: String?
    var tint: Color = Palette.textSecondary
    var filled: Bool = false

    var body: some View {
        HStack(spacing: 5) {
            if let symbolName = symbolName {
                Image(systemName: symbolName)
                    .font(.system(size: 10, weight: .bold))
                    .accessibilityHidden(true)
            }
            Text(text)
                .font(Typeface.caption)
                .lineLimit(1)
        }
        .foregroundStyle(tint)
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(
            Capsule(style: .continuous)
                .fill(filled ? tint.opacity(0.16) : Palette.surfaceSunken)
        )
        .overlay(
            Capsule(style: .continuous)
                .strokeBorder(filled ? tint.opacity(0.28) : Palette.stroke, lineWidth: 1)
        )
    }
}

struct CountPill: View {
    let count: Int
    var tint: Color = Palette.accent

    var body: some View {
        Text("\(count)")
            .font(Typeface.captionBold)
            .monospacedDigit()
            .foregroundStyle(tint)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Capsule().fill(tint.opacity(0.14)))
            .accessibilityLabel("\(count) items")
    }
}

// MARK: - Source badge

struct SourceBadge: View {
    let source: InboxSource
    var size: CGFloat = 40

    var body: some View {
        BrandMark(brand: source.brand, size: size)
    }
}

// MARK: - Brand marks

/// Shows the logo of the app or service behind a row, so a long list is easy
/// to scan. GitHub, Notion and RSS use their real logos; the rest are drawn
/// from simple shapes in the same colours as the real product.
struct BrandMark: View {
    let brand: BrandLogo
    var size: CGFloat = 40

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                .fill(tile)
            RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                .strokeBorder(Palette.stroke.opacity(0.9), lineWidth: 0.75)
            mark
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    private var tile: Color {
        switch brand {
        case .github, .notion, .rss, .reminders:
            return Palette.surfaceRaised
        case .microsoft:
            return Palette.surfaceRaised
        case .teams:
            return Color(hex: 0x5059C9)
        case .outlook:
            return Color(hex: 0x0F6CBD)
        case .calendar:
            return Color(hex: 0xFF6A4D)
        case .school:
            return Palette.rose.opacity(0.18)
        case .freebuff:
            return Palette.accent.opacity(0.18)
        case .manual:
            return Palette.surfaceSunken
        }
    }

    @ViewBuilder
    private var mark: some View {
        switch brand {
        case .github:
            logo("LogoGitHub", tint: Palette.textPrimary)
        case .notion:
            logo("LogoNotion", tint: Palette.textPrimary)
        case .rss:
            logo("LogoRSS", tint: Color(hex: 0xF26522))
        case .microsoft:
            microsoftSquares
        case .teams:
            Text("T")
                .font(.system(size: size * 0.5, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
        case .outlook:
            Image(systemName: "envelope.fill")
                .font(.system(size: size * 0.4, weight: .semibold))
                .foregroundStyle(.white)
        case .calendar:
            Image(systemName: "calendar")
                .font(.system(size: size * 0.42, weight: .semibold))
                .foregroundStyle(.white)
        case .reminders:
            remindersDots
        case .school:
            Image(systemName: "graduationcap.fill")
                .font(.system(size: size * 0.4, weight: .semibold))
                .foregroundStyle(Palette.rose)
        case .freebuff:
            Image(systemName: "bolt.horizontal.fill")
                .font(.system(size: size * 0.4, weight: .bold))
                .foregroundStyle(Palette.accent)
        case .manual:
            Image(systemName: "square.and.pencil")
                .font(.system(size: size * 0.36, weight: .semibold))
                .foregroundStyle(Palette.textSecondary)
        }
    }

    private func logo(_ name: String, tint: Color) -> some View {
        Image(name)
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            .padding(size * 0.24)
            .foregroundStyle(tint)
    }

    private var microsoftSquares: some View {
        let unit = size * 0.3
        let gap = size * 0.06
        return VStack(spacing: gap) {
            HStack(spacing: gap) {
                Rectangle().fill(Color(hex: 0xF25022)).frame(width: unit, height: unit)
                Rectangle().fill(Color(hex: 0x7FBA00)).frame(width: unit, height: unit)
            }
            HStack(spacing: gap) {
                Rectangle().fill(Color(hex: 0x00A4EF)).frame(width: unit, height: unit)
                Rectangle().fill(Color(hex: 0xFFB900)).frame(width: unit, height: unit)
            }
        }
    }

    private var remindersDots: some View {
        let dot = max(2, size * 0.09)
        let colours: [Color] = [Color(hex: 0x2F7CF6), Color(hex: 0x34C759), Color(hex: 0xFF9500)]
        return VStack(alignment: .leading, spacing: size * 0.11) {
            ForEach(0..<3, id: \.self) { index in
                HStack(spacing: size * 0.08) {
                    Circle().fill(colours[index]).frame(width: dot, height: dot)
                    Capsule().fill(Palette.textSecondary.opacity(0.35))
                        .frame(width: size * 0.26, height: max(1.5, size * 0.055))
                }
            }
        }
    }
}

// MARK: - Buttons

struct PressableStyle: ButtonStyle {
    var scale: CGFloat = 0.96

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1)
            .opacity(configuration.isPressed ? 0.9 : 1)
            .animation(.spring(response: 0.28, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.colorScheme) private var colorScheme
    var fullWidth: Bool = true

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Typeface.headline)
            .foregroundStyle(.white)
            .frame(maxWidth: fullWidth ? .infinity : nil)
            .padding(.vertical, 15)
            .padding(.horizontal, 20)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Palette.accentGradient(colorScheme))
            )
            .opacity(configuration.isPressed ? 0.85 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.75), value: configuration.isPressed)
    }
}

struct QuietButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Typeface.subheadline)
            .foregroundStyle(Palette.textSecondary)
            .padding(.vertical, 9)
            .padding(.horizontal, 14)
            .background(
                Capsule().fill(Palette.surfaceSunken)
            )
            .overlay(Capsule().strokeBorder(Palette.stroke, lineWidth: 1))
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

// MARK: - Floating quick add

struct FloatingAddButton: View {
    var action: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Button(action: {
            Haptics.play(.tap)
            action()
        }) {
            Image(systemName: "plus")
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 56, height: 56)
                .background(
                    Circle().fill(Palette.accentGradient(colorScheme))
                )
                .overlay(
                    Circle().strokeBorder(Color.white.opacity(0.18), lineWidth: 1)
                )
                .shadow(color: Palette.accent.opacity(0.35), radius: 16, x: 0, y: 8)
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel("Quick add a task")
        .accessibilityHint("Opens the quick add sheet")
    }
}

// MARK: - Empty state

struct EmptyStateView: View {
    let symbolName: String
    let title: String
    let message: String
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: symbolName)
                .font(.system(size: 34, weight: .light))
                .foregroundStyle(Palette.textTertiary)
                .accessibilityHidden(true)
            Text(title)
                .font(Typeface.headline)
                .foregroundStyle(Palette.textPrimary)
                .multilineTextAlignment(.center)
            Text(message)
                .font(Typeface.callout)
                .foregroundStyle(Palette.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if let actionTitle = actionTitle, let action = action {
                Button(actionTitle, action: action)
                    .buttonStyle(QuietButtonStyle())
                    .padding(.top, 4)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 34)
        .padding(.horizontal, 24)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Settings rows

struct SettingsRow<Trailing: View>: View {
    let symbolName: String
    let title: String
    var subtitle: String?
    var tint: Color = Palette.accent
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(spacing: 13) {
            ZStack {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(tint.opacity(0.16))
                Image(systemName: symbolName)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(tint)
            }
            .frame(width: 30, height: 30)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(Typeface.bodyMedium)
                    .foregroundStyle(Palette.textPrimary)
                if let subtitle = subtitle {
                    Text(subtitle)
                        .font(Typeface.caption)
                        .foregroundStyle(Palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 8)
            trailing()
        }
        .padding(.vertical, 10)
        .contentShape(Rectangle())
    }
}

// MARK: - Status dot

struct StatusDot: View {
    let isOn: Bool
    var onColor: Color = Palette.mint
    var offColor: Color = Palette.textTertiary

    var body: some View {
        Circle()
            .fill(isOn ? onColor : offColor.opacity(0.5))
            .frame(width: 8, height: 8)
            .overlay(
                Circle().strokeBorder((isOn ? onColor : offColor).opacity(0.25), lineWidth: 3)
            )
            .accessibilityHidden(true)
    }
}

// MARK: - Tag flow

/// Lays out chips in rows, wrapping when the width runs out.
struct TagFlow: Layout {
    var spacing: CGFloat = 6
    var rowSpacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var rows: [CGFloat] = [0]
        var rowWidth: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if rowWidth + size.width > maxWidth && rowWidth > 0 {
                rows.append(size.width)
                rowWidth = size.width + spacing
            } else {
                rowWidth += size.width + spacing
                rows[rows.count - 1] = rowWidth
            }
        }
        let tallest = subviews.map { $0.sizeThatFits(.unspecified).height }.max() ?? 0
        let height = CGFloat(rows.count) * tallest
            + CGFloat(max(rows.count - 1, 0)) * rowSpacing
        let maxRow = rows.max() ?? 0
        return CGSize(width: min(maxRow, maxWidth), height: max(height, 0))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > bounds.maxX && x > bounds.minX {
                x = bounds.minX
                y += rowHeight + rowSpacing
                rowHeight = 0
            }
            subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}
