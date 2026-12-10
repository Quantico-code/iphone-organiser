//
//  TabBar.swift
//  iPhone Organiser
//

import SwiftUI

/// A simple, fixed-height bar. No geometry tricks, so it cannot stretch.
struct CustomTabBar: View {

    @Binding var selection: AppTab
    var unreadCount: Int
    /// True on iPhone: the bar spans the width. On iPad it becomes a centred pill.
    var usesFullWidth: Bool

    var body: some View {
        HStack(spacing: 4) {
            ForEach(AppTab.allCases) { tab in
                tabButton(tab)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 8)
        .frame(height: 64)
        .background(
            RoundedRectangle(cornerRadius: 32, style: .continuous)
                .fill(Palette.surface)
                .shadow(color: Color.black.opacity(0.22), radius: 16, x: 0, y: 8)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 32, style: .continuous)
                .strokeBorder(Palette.stroke, lineWidth: 1)
        )
        .frame(maxWidth: usesFullWidth ? .infinity : 560)
        .padding(.horizontal, usesFullWidth ? 16 : 24)
        .padding(.bottom, usesFullWidth ? 4 : 10)
    }

    private func tabButton(_ tab: AppTab) -> some View {
        let isSelected = selection == tab
        return Button {
            withAnimation(.easeOut(duration: 0.18)) {
                selection = tab
            }
        } label: {
            HStack(spacing: 6) {
                ZStack(alignment: .topTrailing) {
                    Image(systemName: isSelected ? tab.selectedSymbolName : tab.symbolName)
                        .font(.system(size: 17, weight: .semibold))
                        .frame(width: 22, height: 20)

                    if tab == .inbox && unreadCount > 0 {
                        Circle()
                            .fill(Palette.rose)
                            .frame(width: 6, height: 6)
                            .offset(x: 3, y: -2)
                    }
                }

                if isSelected {
                    Text(tab.title)
                        .font(Typeface.footnote)
                        .lineLimit(1)
                        .fixedSize()
                }
            }
            .foregroundStyle(isSelected ? Palette.accent : Palette.textSecondary)
            .padding(.horizontal, isSelected ? 12 : 8)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(isSelected ? Palette.accent.opacity(0.16) : Color.clear)
            )
            .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(PressableStyle(scale: 0.94))
        .accessibilityLabel(accessibilityLabel(for: tab))
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityHint(isSelected ? "Current tab" : "Switches to \(tab.title)")
    }

    private func accessibilityLabel(for tab: AppTab) -> String {
        if tab == .inbox && unreadCount > 0 {
            return "\(tab.title), \(unreadCount) unread"
        }
        return tab.title
    }
}
