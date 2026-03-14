//
//  ChatWindowView.swift
//  OpticaAdmin
//
//  Created by Quiber on 22/12/25.
//

import SwiftUI

struct ChatWindowView: View {
    let sessionId: UUID
    @ObservedObject var viewModel: AdminViewModel
    @State private var messageText = ""
    
    // Buscamos la sesión actual en el ViewModel usando el ID recibido
    var currentSession: ChatSession? {
        viewModel.chatSessions.first(where: { $0.id == sessionId })
    }
    
    var body: some View {
        ZStack {
            if let session = currentSession {
                VStack(spacing: 0) {
                    // 1. HEADER FLOTANTE (Diseño translúcido)
                    HStack(spacing: 12) {
                        ZStack {
                            Circle()
                                .fill(session.iconColor.gradient)
                                .frame(width: 36, height: 36)
                            Image(systemName: session.userIcon)
                                .foregroundColor(.white)
                                .font(.caption)
                        }
                        VStack(alignment: .leading) {
                            Text(session.clientName)
                                .font(.headline)
                            Text("Ventana Independiente")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                        Spacer()
                    }
                    .padding(12)
                    .background(.ultraThinMaterial)
                    .overlay(Divider(), alignment: .bottom)
                    
                    // 2. LISTA DE MENSAJES
                    ScrollViewReader { proxy in
                        ScrollView {
                            LazyVStack(spacing: 12) {
                                ForEach(session.messages, id: \.self) { msg in
                                    IndependentMessageBubble(msg: msg)
                                }
                            }
                            .padding()
                        }
                        .onChange(of: session.messages.count) { _ in
                            if let last = session.messages.last {
                                withAnimation { proxy.scrollTo(last, anchor: .bottom) }
                            }
                        }
                    }
                    .background(Color(nsColor: .controlBackgroundColor)) // Fondo sólido para el chat
                    
                    // 3. ÁREA DE TEXTO (INPUT)
                    HStack {
                        TextField("Enviar mensaje...", text: $messageText)
                            .textFieldStyle(.plain)
                            .padding(10)
                            .background(Color(nsColor: .textBackgroundColor))
                            .cornerRadius(12)
                            .onSubmit(sendMessage)
                        
                        Button(action: sendMessage) {
                            Image(systemName: "arrow.up.circle.fill")
                                .font(.title2)
                                .foregroundColor(messageText.isEmpty ? .gray : .blue)
                        }
                        .buttonStyle(.plain)
                        .disabled(messageText.isEmpty)
                    }
                    .padding(12)
                    .background(.ultraThinMaterial)
                    .overlay(Divider(), alignment: .top)
                }
            } else {
                // Estado: Chat no encontrado o cerrado
                VStack(spacing: 15) {
                    Image(systemName: "nosign")
                        .font(.system(size: 50))
                        .foregroundColor(.gray.opacity(0.5))
                    Text("Esta sesión de chat no está disponible.")
                        .foregroundColor(.secondary)
                }
            }
        }
        .frame(minWidth: 350, minHeight: 400)
    }
    
    func sendMessage() {
        guard !messageText.isEmpty else { return }
        viewModel.sendVendorMessage(text: messageText, sessionId: sessionId)
        messageText = ""
    }
}

// MARK: - COMPONENTES AUXILIARES

// Aquí está la estructura que faltaba y causaba el error
struct IndependentMessageBubble: View {
    let msg: VendorMessage
    
    var body: some View {
        HStack(alignment: .bottom) {
            // Si es el usuario (Admin), empuja el mensaje a la derecha
            if msg.isCurrentUser { Spacer() }
            
            VStack(alignment: msg.isCurrentUser ? .trailing : .leading, spacing: 2) {
                Text(msg.text)
                    .padding(10)
                    .foregroundColor(msg.isCurrentUser ? .white : .primary)
                    .background(msg.isCurrentUser ? Color.blue : Color(nsColor: .controlBackgroundColor))
                    .cornerRadius(12)
                    .shadow(radius: 1)
                
                Text(msg.date.formatted(.dateTime.hour().minute()))
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 4)
            }
            
            // Si es el cliente, empuja el mensaje a la izquierda
            if !msg.isCurrentUser { Spacer() }
        }
    }
}
