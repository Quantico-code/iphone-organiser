//
//  ConnectorAccount.swift
//  iPhone Organiser
//
//  What we store about each connection. Access tokens live in the Keychain,
//  never in SwiftData.
//

import Foundation
import SwiftData

@Model
final class ConnectorAccount {

    @Attribute(.unique) var connectorID: String
    var isConnected: Bool
    var accountLabel: String?
    var connectedAt: Date?
    var lastSyncAt: Date?
    /// True while the app shows sample data for this source.
    var usesSampleData: Bool
    var detail: String?

    init(connectorID: String,
         isConnected: Bool = false,
         accountLabel: String? = nil,
         usesSampleData: Bool = true,
         detail: String? = nil) {
        self.connectorID = connectorID
        self.isConnected = isConnected
        self.accountLabel = accountLabel
        self.connectedAt = isConnected ? Date() : nil
        self.lastSyncAt = nil
        self.usesSampleData = usesSampleData
        self.detail = detail
    }

    func connect(label: String?) {
        isConnected = true
        accountLabel = label
        connectedAt = Date()
        usesSampleData = false
    }

    func disconnect() {
        isConnected = false
        accountLabel = nil
        connectedAt = nil
        lastSyncAt = nil
        usesSampleData = true
    }
}
