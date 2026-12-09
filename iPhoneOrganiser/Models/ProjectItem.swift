//
//  ProjectItem.swift
//  iPhone Organiser
//

import Foundation
import SwiftUI
import SwiftData

@Model
final class ProjectItem {

    @Attribute(.unique) var id: UUID
    var name: String
    var colourHex: String
    var symbolName: String
    var sortIndex: Int

    @Relationship(deleteRule: .nullify, inverse: \TaskItem.project)
    var tasks: [TaskItem]?

    init(name: String,
         colourHex: String = "5B75FF",
         symbolName: String = "folder.fill",
         sortIndex: Int = 0) {
        self.id = UUID()
        self.name = name
        self.colourHex = colourHex
        self.symbolName = symbolName
        self.sortIndex = sortIndex
        self.tasks = []
    }

    var colour: Color {
        Color(hexString: colourHex)
    }

    var openTaskCount: Int {
        (tasks ?? []).filter { !$0.isCompleted }.count
    }
}
