//
//  SupabaseManager.swift
//  OpticaAdmin
//
//  Created by Quiber on 22/12/25.
//

import Foundation
import Supabase

class SupabaseManager {
    static let shared = SupabaseManager()
    
    private let client = SupabaseClient(
        supabaseURL: URL(string: "https://bcfisucsoqyugovcvujf.supabase.co")!,
        supabaseKey: "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImJjZmlzdWNzb3F5dWdvdmN2dWpmIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NjYwOTU1MzksImV4cCI6MjA4MTY3MTUzOX0.A-81B5FV3ZJ_6bX7Bpd7weJQ6yPj3ybdowZGO0E07uQ"
    )
    
    private init() {}
    
    private let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let dateStr = try container.decode(String.self)
            
            if let date = formatter.date(from: dateStr) { return date }
            
            let formatter2 = ISO8601DateFormatter()
            if let date = formatter2.date(from: dateStr) { return date }
            
            let formatter3 = DateFormatter()
            formatter3.dateFormat = "yyyy-MM-dd HH:mm:ss"
            if let date = formatter3.date(from: dateStr) { return date }
            
            print("⚠️ Fecha no reconocida: \(dateStr)")
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Fecha inválida: \(dateStr)")
        }
        return decoder
    }()
    
    // MARK: - 1. LICENCIAS Y ACTIVACIONES
    func fetchLicenses() async throws -> [LicenseModel] {
        return try await client
            .from("licenses")
            .select("*, license_activations(*)")
            .order("created_at", ascending: false)
            .execute()
            .value
    }
    
    func createLicenseBatch(licenses: [String], type: String, notes: String) async throws {
        struct LicenseInsert: Encodable { let license_key: String; let type: String; let status: String; let notes: String?; let duration_days: Int }
        let days = (type == "Anual" ? 365 : (type == "Permanente" ? 36500 : 30))
        let batch = licenses.map { LicenseInsert(license_key: $0, type: type, status: "unused", notes: notes.isEmpty ? nil : notes, duration_days: days) }
        try await client.from("licenses").insert(batch).execute()
    }
    
    func updateMaxDevices(licenseKey: String, newMax: Int) async throws {
        struct UpdateMax: Encodable { let max_devices: Int }
        try await client.from("licenses")
            .update(UpdateMax(max_devices: newMax))
            .eq("license_key", value: licenseKey)
            .execute()
    }
    
    func deleteLicense(licenseKey: String) async throws {
        try await client.from("licenses").delete().eq("license_key", value: licenseKey).execute()
    }
    
    func deleteActivation(activationId: UUID) async throws {
        try await client.from("license_activations").delete().eq("id", value: activationId).execute()
    }
    
    // MARK: - 2. CHAT
    
    // 🔴 NUEVO: Traer todos los mensajes para construir la lista inicial
    func fetchAllMessages() async throws -> [MessageDTO] {
        return try await client.from("messages")
            .select()
            .order("created_at", ascending: true)
            .execute()
            .value
    }
    
    func fetchChatHistory(licenseKey: String) async throws -> [MessageDTO] {
        return try await client.from("messages").select().eq("license_key", value: licenseKey).order("created_at", ascending: true).execute().value
    }
    
    func sendMessage(licenseKey: String, text: String, isAdmin: Bool) async throws {
        struct MessageInsert: Encodable { let license_key: String; let content: String; let is_admin: Bool }
        let msg = MessageInsert(license_key: licenseKey, content: text, is_admin: isAdmin)
        try await client.from("messages").insert(msg).execute()
    }
    
    func deleteChatHistory(licenseKey: String) async throws {
        try await client.from("messages").delete().eq("license_key", value: licenseKey).execute()
    }
    
    func subscribeToGlobalMessages(onReceive: @escaping (MessageDTO) -> Void) -> Any {
        let channel = client.channel("global_admin_chat")
        Task {
            let changes = channel.postgresChange(InsertAction.self, schema: "public", table: "messages")
            await channel.subscribe()
            for await change in changes {
                do {
                    let data = try JSONEncoder().encode(change.record)
                    let msg = try self.decoder.decode(MessageDTO.self, from: data)
                    onReceive(msg)
                } catch {
                    print("❌ ERROR DECODIFICANDO MENSAJE EN TIEMPO REAL: \(error)")
                }
            }
        }
        return channel
    }
    
    // MARK: - 3. UPDATES
    func publishAppUpdate(version: String, notes: String, url: String) async throws {
        struct AppUpdateInsert: Encodable { let version: String; let notes: String; let download_url: String }
        let update = AppUpdateInsert(version: version, notes: notes, download_url: url)
        try await client.from("app_updates").insert(update).execute()
    }
    
    // MARK: - 4. MONITOR INVENTARIO
    func subscribeToLicenseChanges(onChange: @escaping () -> Void) -> Any {
        let channel = client.channel("licenses_monitor")
        Task {
            let changes = channel.postgresChange(AnyAction.self, schema: "public", table: "licenses")
            await channel.subscribe()
            for await _ in changes {
                DispatchQueue.main.async { onChange() }
            }
        }
        return channel
    }
}
