//
//  AppRouter.swift
//  iPhone Organiser
//
//  Navigation state and the small bits of app-wide state the views share.
//

import SwiftUI

struct ToastMessage: Identifiable, Equatable {
    let id = UUID()
    let text: String
    let symbolName: String
}

@MainActor
final class AppRouter: ObservableObject {

    @Published var tab: AppTab = .today
    @Published var showingQuickAdd = false
    @Published var showingAsk = false
    @Published var prefill: QuickAddRequest?
    @Published var editingTask: TaskItem?
    @Published var highlightedTaskID: UUID?
    @Published var toast: ToastMessage?
    @Published var lastIntakeSource: String?

    private var toastTask: Task<Void, Never>?

    func select(_ tab: AppTab) {
        guard self.tab != tab else { return }
        Haptics.play(.selection)
        withAnimation(.spring(response: 0.35, dampingFraction: 0.82)) {
            self.tab = tab
        }
    }

    func openQuickAdd(prefill: QuickAddRequest? = nil) {
        self.prefill = prefill
        showingQuickAdd = true
    }

    func showToast(_ text: String, symbolName: String = "checkmark.circle.fill") {
        toastTask?.cancel()
        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
            toast = ToastMessage(text: text, symbolName: symbolName)
        }
        toastTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 2_600_000_000)
            guard !Task.isCancelled else { return }
            await MainActor.run {
                withAnimation(.easeInOut(duration: 0.25)) {
                    self?.toast = nil
                }
            }
        }
    }
}
