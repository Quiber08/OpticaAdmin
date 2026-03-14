//
//  Models.swift
//  OpticaAdmin
//
//  Created by Quiber on 22/12/25.
//

import Foundation
import SwiftUI

// MARK: - 1. MODELOS DE CHAT
struct VendorMessage: Identifiable, Hashable, Codable {
    var id: UUID = UUID()
    let text: String
    let isCurrentUser: Bool // true = Admin, false = Cliente
    let date: Date
    
    enum CodingKeys: String, CodingKey {
        case id, text = "content", isCurrentUser = "is_admin", date = "created_at"
    }
    
    init(text: String, isCurrentUser: Bool, date: Date = Date()) {
        self.text = text; self.isCurrentUser = isCurrentUser; self.date = date
    }
}

struct ChatSession: Identifiable, Hashable {
    let id = UUID()
    let clientId: String
    var clientName: String // Variable para poder actualizarla
    let businessName: String
    let userIcon: String
    let iconColor: Color
    var messages: [VendorMessage]
    var unreadCount: Int
}

// MARK: - 2. MODELO DE LICENCIAS Y ACTIVACIONES
public struct ActivationModel: Identifiable, Hashable, Codable {
    public let id: UUID
    public let branch_name: String?
    public let device_name: String?
    public let activated_at: Date?
}

public struct LicenseModel: Identifiable, Hashable, Codable {
    public let id: UUID
    public let license_key: String
    public let type: String
    public let status: String
    public let client_name: String?
    public let created_at: Date
    public let duration_days: Int?
    
    public let max_devices: Int?
    
    public let license_activations: [ActivationModel]?
    
    enum CodingKeys: String, CodingKey {
        case id, license_key, type, status, client_name, created_at, duration_days, max_devices, license_activations
    }
    
    var key: String { license_key }
    
    var displayName: String {
        if let name = client_name, !name.isEmpty {
            return name
        }
        return "Desconocido"
    }
}

// MARK: - 3. DTO PARA MENSAJES (Global)
public struct MessageDTO: Codable {
    let id: UUID
    let license_key: String
    let content: String
    let is_admin: Bool
    let is_read: Bool? // 🔴 Añadido para coincidir con tu SQL
    let created_at: Date
}
