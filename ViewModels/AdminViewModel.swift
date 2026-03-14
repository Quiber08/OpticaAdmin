//
//  AdminViewModel.swift
//  OpticaAdmin
//
//  Created by Quiber on 22/12/25.
//

import SwiftUI
import Supabase

@MainActor
class AdminViewModel: ObservableObject {
    static let shared = AdminViewModel()
    
    @Published var allLicenses: [LicenseModel] = []
    @Published var generatedBatch: [String] = []
    @Published var chatSessions: [ChatSession] = []
    @Published var selectedSessionId: UUID?
    
    private var realtimeChannel: Any?
    private var inventoryChannel: Any?
    private let masterPassword = "admin"
    
    var totalChatNotifications: Int { chatSessions.reduce(0) { $0 + $1.unreadCount } }
    
    init() {
        Task {
            await loadData()
            setupRealtimeChat()
            setupRealtimeInventory()
        }
    }
    
    // CARGA DE DATOS CORREGIDA (Carga licencias Y los mensajes al mismo tiempo)
    func loadData() async {
        do {
            // Hacemos ambas peticiones en paralelo para que sea súper rápido
            async let fetchLics = SupabaseManager.shared.fetchLicenses()
            async let fetchMsgs = SupabaseManager.shared.fetchAllMessages()
            
            let (licenses, allMessages) = try await (fetchLics, fetchMsgs)
            
            withAnimation {
                self.allLicenses = licenses
                self.syncChatSessions(with: licenses, messages: allMessages)
            }
        } catch {
            print("❌ Error cargando datos iniciales: \(error)")
        }
    }
    
    func setupRealtimeInventory() {
        if inventoryChannel != nil { return }
        inventoryChannel = SupabaseManager.shared.subscribeToLicenseChanges { [weak self] in
            Task { await self?.loadData() }
        }
    }
    
    func updateMaxDevices(for license: LicenseModel, newMax: Int) {
        Task {
            do {
                try await SupabaseManager.shared.updateMaxDevices(licenseKey: license.key, newMax: newMax)
                await loadData()
            } catch { print("❌ Error: \(error)") }
        }
    }
    
    func deleteLicense(_ license: LicenseModel) {
        Task {
            do {
                try await SupabaseManager.shared.deleteLicense(licenseKey: license.key)
                await MainActor.run {
                    withAnimation {
                        if let index = allLicenses.firstIndex(where: { $0.key == license.key }) {
                            allLicenses.remove(at: index)
                        }
                    }
                }
            } catch { print("❌ Error: \(error)") }
        }
    }
    
    func deleteActivation(_ activation: ActivationModel) {
        Task {
            do {
                try await SupabaseManager.shared.deleteActivation(activationId: activation.id)
                await loadData()
            } catch { print("❌ Error: \(error)") }
        }
    }
    
    // 🔴 SINCRONIZAR CHATS CORREGIDA (Solo crea chats para los que hayan escrito)
    func syncChatSessions(with licenses: [LicenseModel], messages: [MessageDTO]) {
        var newSessions: [ChatSession] = []
        
        // 1. Agrupamos los mensajes por la clave de la licencia
        let groupedMessages = Dictionary(grouping: messages, by: { $0.license_key })
        
        // 2. Iteramos SOLO sobre las licencias que tienen mensajes
        for (licenseKey, msgs) in groupedMessages {
            let license = licenses.first(where: { $0.key == licenseKey })
            let clientName = license?.displayName ?? "Desconocido"
            let typeName = license?.type ?? "Desconocido"
            
            let vendorMessages = msgs.map { VendorMessage(text: $0.content, isCurrentUser: $0.is_admin, date: $0.created_at) }
            
            // Mantenemos las notificaciones si ya existía la sesión
            let existingUnread = self.chatSessions.first(where: { $0.clientId == licenseKey })?.unreadCount ?? 0
            
            let newSession = ChatSession(
                clientId: licenseKey,
                clientName: clientName,
                businessName: "Plan: \(typeName)",
                userIcon: "person.crop.circle.fill",
                iconColor: .blue,
                messages: vendorMessages,
                unreadCount: existingUnread
            )
            newSessions.append(newSession)
        }
        
        // 3. Ordenamos para que el último que escribió salga arriba
        newSessions.sort { a, b in
            let dateA = a.messages.last?.date ?? Date.distantPast
            let dateB = b.messages.last?.date ?? Date.distantPast
            return dateA > dateB
        }
        
        self.chatSessions = newSessions
    }
    
    // CHAT REALTIME CORREGIDO
    func setupRealtimeChat() {
        if realtimeChannel != nil { return }
        realtimeChannel = SupabaseManager.shared.subscribeToGlobalMessages { [weak self] dto in
            DispatchQueue.main.async { self?.handleIncomingMessage(dto) }
        }
    }
    
    func handleIncomingMessage(_ dto: MessageDTO) {
        if dto.content == "CMD_CLEAR_CHAT" { return }
        
        let msg = VendorMessage(text: dto.content, isCurrentUser: dto.is_admin, date: dto.created_at)
        
        // ¿Ya existe la caja de chat en nuestra lista?
        if let index = chatSessions.firstIndex(where: { $0.clientId == dto.license_key }) {
            // Evitar duplicados rápidos
            let exists = chatSessions[index].messages.contains { $0.text == msg.text && abs($0.date.timeIntervalSince(msg.date)) < 2 }
            if exists { return }
            
            withAnimation {
                chatSessions[index].messages.append(msg)
                
                if !dto.is_admin && selectedSessionId != chatSessions[index].id {
                    chatSessions[index].unreadCount += 1
                    NSSound(named: "Glass")?.play()
                }
                
                // Mover este chat a la parte superior de la lista
                let session = chatSessions.remove(at: index)
                chatSessions.insert(session, at: 0)
            }
        } else {
            // 🔴 NUEVO: Es la primera vez que escriben. Creamos la caja de chat EN VIVO.
            let license = allLicenses.first(where: { $0.key == dto.license_key })
            let clientName = license?.displayName ?? "Desconocido"
            let typeName = license?.type ?? "Desconocido"
            
            let newSession = ChatSession(
                clientId: dto.license_key,
                clientName: clientName,
                businessName: "Plan: \(typeName)",
                userIcon: "person.crop.circle.fill",
                iconColor: .blue,
                messages: [msg],
                unreadCount: dto.is_admin ? 0 : 1
            )
            
            withAnimation {
                chatSessions.insert(newSession, at: 0) // Lo ponemos de primero
                if !dto.is_admin {
                    NSSound(named: "Glass")?.play()
                }
            }
        }
    }
    
    func selectSession(_ session: ChatSession) {
        selectedSessionId = session.id
        if let index = chatSessions.firstIndex(where: { $0.id == session.id }) {
            chatSessions[index].unreadCount = 0
        }
    }
    
    func sendVendorMessage(text: String, sessionId: UUID) {
        guard let index = chatSessions.firstIndex(where: { $0.id == sessionId }) else { return }
        let session = chatSessions[index]
        let msg = VendorMessage(text: text, isCurrentUser: true, date: Date())
        
        withAnimation { chatSessions[index].messages.append(msg) }
        
        Task {
            do {
                try await SupabaseManager.shared.sendMessage(licenseKey: session.clientId, text: text, isAdmin: true)
            } catch {
                print("❌ ERROR enviando mensaje: \(error)")
            }
        }
    }
    
    func clearChatSession(sessionId: UUID) {
        guard let session = chatSessions.first(where: { $0.id == sessionId }) else { return }
        if let index = chatSessions.firstIndex(where: { $0.id == sessionId }) {
            withAnimation { chatSessions[index].messages.removeAll() }
        }
        // Al limpiar, quitamos el chat de la lista porque ya no tiene mensajes
        if let index = chatSessions.firstIndex(where: { $0.id == sessionId }) {
            withAnimation { chatSessions.remove(at: index) }
        }
        
        Task {
            try? await SupabaseManager.shared.sendMessage(licenseKey: session.clientId, text: "CMD_CLEAR_CHAT", isAdmin: true)
            try? await Task.sleep(nanoseconds: 500_000_000)
            try? await SupabaseManager.shared.deleteChatHistory(licenseKey: session.clientId)
        }
    }
    
    func verifyAdminPassword(_ pass: String) -> Bool { return pass == masterPassword || pass == "SuperAdmin2025" }
    
    func generateBatch(amount: Int, type: String, notes: String) {
        var newBatch: [String] = []
        let prefix = type.prefix(3).uppercased()
        for _ in 0..<amount { newBatch.append("OPT-\(prefix)-\(UUID().uuidString.prefix(8).uppercased())") }
        self.generatedBatch = newBatch
    }
    
    func uploadCurrentBatchToSupabase(type: String, notes: String) async -> Bool {
        guard !generatedBatch.isEmpty else { return false }
        do {
            try await SupabaseManager.shared.createLicenseBatch(licenses: generatedBatch, type: type, notes: notes)
            generatedBatch = []
            return true
        } catch { return false }
    }
    
    func publishGlobalUpdate(version: String, notes: String, url: String) async -> Bool {
        do {
            try await SupabaseManager.shared.publishAppUpdate(version: version, notes: notes, url: url)
            return true
        } catch { return false }
    }
}
