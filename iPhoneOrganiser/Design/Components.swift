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
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.32, style: .continuous)
                .fill(source.tint.opacity(0.16))
            Image(systemName: source.symbolName)
                .font(.system(size: size * 0.42, weight: .semibold))
                .foregroundStyle(source.tint)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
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
