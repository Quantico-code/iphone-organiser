//
//  Haptics.swift
//  iPhone Organiser
//

import UIKit

enum Haptics {

    enum Kind {
        case tap
        case soft
        case success
        case warning
        case selection
    }

    static func play(_ kind: Kind) {
        switch kind {
        case .tap:
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        case .soft:
            UIImpactFeedbackGenerator(style: .soft).impactOccurred()
        case .success:
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        case .warning:
            UINotificationFeedbackGenerator().notificationOccurred(.warning)
        case .selection:
            UISelectionFeedbackGenerator().selectionChanged()
        }
    }
}
