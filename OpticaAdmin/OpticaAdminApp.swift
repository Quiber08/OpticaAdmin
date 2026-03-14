//
//  OpticaAdminApp.swift
//  OpticaAdmin
//
//  Created by Quiber on 22/12/25.
//

import SwiftUI

@main
struct OpticaAdminApp: App {
    // Instancia Única Compartida
    @StateObject var sharedViewModel = AdminViewModel.shared
    
    var body: some Scene {
        WindowGroup {
            // AQUI ESTA LA CLAVE: Pasamos el viewModel
            ContentView(viewModel: sharedViewModel)
                .preferredColorScheme(.dark)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1100, height: 750)
        
        // Ventana de Chat Flotante
        WindowGroup("Chat Soporte", for: UUID.self) { $sessionId in
            ChatWindowDestination(sessionId: sessionId, viewModel: sharedViewModel)
        }
        .windowResizability(.contentSize)
        .defaultSize(width: 450, height: 600)
    }
}

// Helper para la ventana de chat
struct ChatWindowDestination: View {
    let sessionId: UUID?
    @ObservedObject var viewModel: AdminViewModel
    
    var body: some View {
        if let id = sessionId {
            ChatWindowView(sessionId: id, viewModel: viewModel)
                .frame(minWidth: 400, minHeight: 500)
        } else {
            ProgressView("Cargando...")
        }
    }
}
