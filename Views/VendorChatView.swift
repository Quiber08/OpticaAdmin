//
//  VendorChatView.swift
//  OpticaAdmin
//
//  Created by Quiber on 22/12/25.
//

import SwiftUI

struct VendorChatView: View {
    @ObservedObject var viewModel: AdminViewModel
    @Environment(\.openWindow) private var openWindow
    
    @State private var searchText = ""
    @State private var sessionToDelete: ChatSession?
    @State private var showDeleteAlert = false
    
    // Configuración de Grid
    let columns = [
        GridItem(.adaptive(minimum: 400, maximum: 600), spacing: 20)
    ]
    
    var filteredSessions: [ChatSession] {
        if searchText.isEmpty { return viewModel.chatSessions }
        return viewModel.chatSessions.filter {
            $0.clientName.localizedCaseInsensitiveContains(searchText) ||
            $0.businessName.localizedCaseInsensitiveContains(searchText)
        }
    }
    
    var body: some View {
        VStack(spacing: 0) {
            // --- 1. HEADER ESTILO DASHBOARD ---
            VStack(spacing: 24) {
                // Título y Barra de Búsqueda
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Soporte al Cliente")
                            .font(.title)
                            .fontWeight(.semibold)
                        Text("Panel de control de conversaciones")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    
                    Spacer()
                    
                    // Buscador moderno
                    HStack(spacing: 10) {
                        Image(systemName: "magnifyingglass")
                            .foregroundColor(.secondary)
                        TextField("Buscar...", text: $searchText)
                            .textFieldStyle(.plain)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Material.thickMaterial)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.gray.opacity(0.1), lineWidth: 1))
                    .frame(width: 280)
                }
                
                // --- PANEL DE ESTADÍSTICAS ---
                HStack(spacing: 15) {
                    StatCard(
                        title: "Chats Activos",
                        count: viewModel.chatSessions.count,
                        icon: "bubble.left.and.bubble.right.fill",
                        color: .blue
                    )
                    
                    StatCard(
                        title: "Mensajes sin leer",
                        count: viewModel.totalChatNotifications,
                        icon: "bell.badge.fill",
                        color: .red,
                        isAlert: viewModel.totalChatNotifications > 0
                    )
                    
                    Spacer()
                }
            }
            .padding(24)
            .background(Color(nsColor: .windowBackgroundColor))
            .overlay(Divider(), alignment: .bottom)
            
            // --- 2. ÁREA DE CONTENIDO SCROLLABLE ---
            ScrollView {
                if filteredSessions.isEmpty {
                    EmptySleekState(isSearching: !searchText.isEmpty)
                        .padding(.top, 60)
                } else {
                    LazyVGrid(columns: columns, spacing: 16) {
                        ForEach(filteredSessions) { session in
                            SleekChatCard(
                                session: session,
                                onOpen: {
                                    // 1. RESETEAR CONTADOR (CORRECCIÓN)
                                    if let index = viewModel.chatSessions.firstIndex(where: { $0.id == session.id }) {
                                        viewModel.chatSessions[index].unreadCount = 0
                                    }
                                    // 2. ABRIR VENTANA
                                    openWindow(value: session.id)
                                },
                                onDelete: {
                                    sessionToDelete = session
                                    showDeleteAlert = true
                                }
                            )
                        }
                    }
                    .padding(24)
                }
            }
            .background(Color(nsColor: .underPageBackgroundColor))
        }
        // Alerta de borrado
        .alert("¿Eliminar chat?", isPresented: $showDeleteAlert) {
            Button("Cancelar", role: .cancel) { }
            Button("Eliminar", role: .destructive) {
                if let session = sessionToDelete {
                    viewModel.clearChatSession(sessionId: session.id)
                }
            }
        } message: {
            Text("Se eliminará el historial completo con \(sessionToDelete?.clientName ?? "el cliente").")
        }
    }
}

// MARK: - COMPONENTES DE DISEÑO CORREGIDOS

// 1. Tarjeta de Estadística
struct StatCard: View {
    let title: String
    let count: Int
    let icon: String
    let color: Color
    var isAlert: Bool = false
    
    var body: some View {
        HStack(spacing: 15) {
            ZStack {
                Circle()
                    .fill(color.opacity(0.1))
                    .frame(width: 44, height: 44)
                Image(systemName: icon)
                    .font(.system(size: 20))
                    .foregroundColor(color)
            }
            
            VStack(alignment: .leading, spacing: 2) {
                Text("\(count)")
                    .font(.title2)
                    .fontWeight(.bold)
                    .foregroundColor(isAlert ? color : .primary)
                Text(title)
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundColor(.secondary)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Color(nsColor: .controlBackgroundColor))
        .cornerRadius(16)
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(isAlert ? color.opacity(0.3) : Color.gray.opacity(0.1), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.03), radius: 5, x: 0, y: 2)
    }
}

// 2. Nueva Tarjeta de Chat (ICONO ARREGLADO)
struct SleekChatCard: View {
    let session: ChatSession
    let onOpen: () -> Void
    let onDelete: () -> Void
    
    @State private var isHovering = false
    
    var body: some View {
        HStack(spacing: 16) {
            // --- Avatar Arreglado ---
            ZStack { // Al quitar 'alignment', se centra por defecto
                Circle()
                    .fill(session.iconColor.gradient)
                    .frame(width: 52, height: 52)
                    .shadow(color: session.iconColor.opacity(0.2), radius: 3, y: 2)
                
                Image(systemName: session.userIcon)
                    .font(.title3)
                    .foregroundColor(.white)
            }
            .overlay(alignment: .topTrailing) { // El globo va en overlay para no mover el icono
                if session.unreadCount > 0 {
                    Text("\(session.unreadCount)")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.white)
                        .frame(minWidth: 20, minHeight: 20)
                        .background(Color.red.gradient)
                        .clipShape(Circle())
                        .overlay(Circle().stroke(Color(nsColor: .controlBackgroundColor), lineWidth: 2))
                        .offset(x: 5, y: -2) // Ajuste fino de posición
                }
            }
            
            // --- Información Central ---
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(session.clientName)
                        .font(.headline)
                    
                    if session.messages.isEmpty {
                        Text("NUEVO")
                            .font(.system(size: 9, weight: .bold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.blue.opacity(0.1))
                            .foregroundColor(.blue)
                            .cornerRadius(4)
                    }
                }
                
                Text(session.businessName)
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                if let lastMsg = session.messages.last {
                    Text(lastMsg.text)
                        .font(.system(size: 13))
                        .foregroundColor(.secondary.opacity(0.9))
                        .lineLimit(1)
                        .padding(.top, 2)
                }
            }
            
            Spacer()
            
            Divider().frame(height: 40)
            
            // --- Área de Acciones ---
            VStack(alignment: .trailing, spacing: 10) {
                if let date = session.messages.last?.date {
                    Text(date.formatted(.relative(presentation: .named)))
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
                
                HStack(spacing: 8) {
                    Button(action: onDelete) {
                        Image(systemName: "trash")
                            .font(.system(size: 14))
                            .foregroundColor(.secondary.opacity(0.6))
                            .padding(6)
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .help("Eliminar conversación")
                    
                    Button(action: onOpen) {
                        Image(systemName: "arrow.up.forward.app.fill")
                            .font(.system(size: 22))
                            .foregroundStyle(LinearGradient(colors: [.blue, .cyan], startPoint: .topLeading, endPoint: .bottomTrailing))
                            .shadow(color: .blue.opacity(0.2), radius: 3, y: 2)
                    }
                    .buttonStyle(.plain)
                    .help("Abrir en ventana independiente")
                }
            }
        }
        .padding(16)
        .background(Color(nsColor: .controlBackgroundColor))
        .cornerRadius(20)
        .overlay(
            RoundedRectangle(cornerRadius: 20)
                .stroke(isHovering ? Color.blue.opacity(0.3) : Color.gray.opacity(0.08), lineWidth: isHovering ? 1.5 : 1)
        )
        .shadow(color: Color.black.opacity(isHovering ? 0.08 : 0.02), radius: 10, x: 0, y: 4)
        .scaleEffect(isHovering ? 1.005 : 1.0)
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isHovering)
        .onHover { isHovering = $0 }
    }
}

// 3. Estado Vacío
struct EmptySleekState: View {
    let isSearching: Bool
    var body: some View {
        VStack(spacing: 15) {
            Image(systemName: isSearching ? "text.magnifyingglass" : "tray")
                .font(.system(size: 50))
                .foregroundStyle(.tertiary)
            Text(isSearching ? "Sin resultados" : "Bandeja vacía")
                .font(.title3)
                .fontWeight(.medium)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
