//
//  FocusCard.swift
//  iPhone Organiser
//
//  Freebuff's attention card: the next thing, and why.
//

import SwiftUI

struct FocusCard: View {

    let plan: FocusPlan
    var isRefining: Bool
    var onStart: () -> Void

    @State private var expanded = false
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack(spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "bolt.horizontal.fill")
                        .font(.system(size: 11, weight: .bold))
                    Text("FREEBUFF · FOCUS")
                        .font(Typeface.captionBold)
                        .tracking(1.1)
                }
                .foregroundStyle(Palette.accent)

                Spacer(minLength: 6)

                if isRefining {
                    ProgressView()
                        .controlSize(.mini)
                        .tint(Palette.textSecondary)
                        .accessibilityLabel("Improving the suggestion")
                } else {
                    Text(plan.confidence.label)
                        .font(Typeface.caption)
                        .foregroundStyle(Palette.textSecondary)
                }
            }

            Text(plan.primary.headline)
                .font(Typeface.title)
                .foregroundStyle(Palette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)

            Text(plan.primary.reason)
                .font(Typeface.callout)
                .foregroundStyle(Palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            if !plan.primary.detailLines.isEmpty {
                TagFlow(spacing: 6, rowSpacing: 6) {
                    ForEach(plan.primary.detailLines, id: \.self) { line in
                        Chip(text: line, tint: Palette.textSecondary)
                    }
                }
            }

            if expanded && !plan.next.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Divider().background(Palette.stroke)
                    Text("Then")
                        .font(Typeface.captionBold)
                        .foregroundStyle(Palette.textTertiary)
                    ForEach(plan.next) { item in
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: "arrow.turn.down.right")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(Palette.textTertiary)
                                .padding(.top, 3)
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.headline)
                                    .font(Typeface.subheadline)
                                    .foregroundStyle(Palette.textPrimary)
                                Text(item.reason)
                                    .font(Typeface.caption)
                                    .foregroundStyle(Palette.textSecondary)
                            }
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }

            HStack(spacing: 10) {
                if plan.primary.kind == .task {
                    Button(action: {
                        Haptics.play(.tap)
                        onStart()
                    }) {
                        Text("Start now")
                            .font(Typeface.headline)
                            .foregroundStyle(.white)
                            .padding(.horizontal, 18)
                            .padding(.vertical, 10)
                            .background(Capsule().fill(Palette.accentGradient(colorScheme)))
                    }
                    .buttonStyle(PressableStyle())
                    .accessibilityHint("Opens this task")
                }

                Button {
                    Haptics.play(.soft)
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.85)) {
                        expanded.toggle()
                    }
                } label: {
                    Text(expanded ? "Hide plan" : "Why this?")
                        .font(Typeface.subheadline)
                        .foregroundStyle(Palette.textSecondary)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(Capsule().fill(Palette.surfaceSunken))
                        .overlay(Capsule().strokeBorder(Palette.stroke, lineWidth: 1))
                }
                .buttonStyle(PressableStyle())
                .accessibilityLabel(expanded ? "Hide the rest of the plan" : "Show why and what comes next")
            }
            .padding(.top, 2)
        }
        .padding(20)
        .background(background)
        .overlay(
            RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous)
                .strokeBorder(Palette.accent.opacity(0.22), lineWidth: 1)
        )
        .accessibilityElement(children: .contain)
    }

    private var background: some View {
        ZStack {
            RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous)
                .fill(Palette.surface)
            RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous)
                .fill(
                    LinearGradient(colors: [
                        Palette.accent.opacity(colorScheme == .dark ? 0.26 : 0.12),
                        Palette.violet.opacity(colorScheme == .dark ? 0.12 : 0.06)
                    ], startPoint: .topLeading, endPoint: .bottomTrailing)
                )
        }
    }
}
