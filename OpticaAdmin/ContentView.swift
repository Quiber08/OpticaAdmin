//
//  ContentView.swift
//  OpticaAdmin
//
//  Created by Quiber on 22/12/25.
//

import SwiftUI

struct ContentView: View {
    @ObservedObject var viewModel: AdminViewModel
    
    @State private var isAuthenticated = false
    @State private var password = ""
    @State private var showLoginError = false
    
    var body: some View {
        ZStack {
            // Fondo Global
            LinearGradient(colors: [Color(nsColor: .windowBackgroundColor), Color.black.opacity(0.8)], startPoint: .topLeading, endPoint: .bottomTrailing)
                .ignoresSafeArea()
            
            if !isAuthenticated {
                LoginScreen(password: $password, showError: $showLoginError, onLogin: login)
                    .transition(.opacity.combined(with: .scale(scale: 0.95)))
            } else {
                VendorDashboard(viewModel: viewModel, onLogout: {
                    withAnimation(.spring(duration: 0.5)) { isAuthenticated = false; password = "" }
                })
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .frame(minWidth: 1000, minHeight: 700)
    }
    
    func login() {
        if viewModel.verifyAdminPassword(password) {
            withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) { isAuthenticated = true }
        } else {
            NSSound.beep()
            withAnimation(.default.repeatCount(3).speed(4)) { showLoginError = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { showLoginError = false }
        }
    }
}

// MARK: - 1. PANTALLA DE LOGIN
struct LoginScreen: View {
    @Binding var password: String; @Binding var showError: Bool; var onLogin: () -> Void
    var body: some View {
        VStack(spacing: 30) {
            Image(systemName: "lock.shield.fill")
                .font(.system(size: 70))
                .symbolRenderingMode(.palette)
                .foregroundStyle(LinearGradient(colors: [.cyan, .blue], startPoint: .top, endPoint: .bottom), .white.opacity(0.3))
                .shadow(color: .blue.opacity(0.5), radius: 15, x: 0, y: 10)
            
            VStack(spacing: 5) {
                Text("OpticaAdmin Pro").font(.system(size: 36, weight: .bold, design: .rounded))
                Text("Centro de Control").font(.title3).foregroundColor(.secondary)
            }
            
            SecureField("Contraseña Maestra", text: $password)
                .textFieldStyle(.plain)
                .padding(12)
                .background(Material.ultraThinMaterial)
                .cornerRadius(10)
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(showError ? Color.red : Color.white.opacity(0.1), lineWidth: 1))
                .frame(width: 320)
                .onSubmit(onLogin)
            
            Button(action: onLogin) {
                Text("Acceder al Panel")
                    .fontWeight(.bold)
                    .frame(width: 320, height: 44)
                    .background(LinearGradient(colors: [.blue, .indigo], startPoint: .leading, endPoint: .trailing))
                    .foregroundColor(.white)
                    .cornerRadius(10)
                    .shadow(radius: 5)
            }
            .buttonStyle(.plain)
        }
    }
}

// MARK: - 2. DASHBOARD (MENÚ PRINCIPAL ACTUALIZADO)
struct VendorDashboard: View {
    @ObservedObject var viewModel: AdminViewModel
    var onLogout: () -> Void
    @State private var selection: Tab = .licenses
    
    enum Tab { case licenses, inventory, chat, updates }
    
    var body: some View {
        NavigationSplitView {
            List(selection: $selection) {
                Section {
                    NavigationLink(value: Tab.licenses) {
                        SidebarRow(icon: "server.rack", title: "Generador Lotes", color1: .orange, color2: .red)
                    }
                    NavigationLink(value: Tab.inventory) {
                        SidebarRow(icon: "list.bullet.rectangle.portrait.fill", title: "Inventario (Estados)", color1: .green, color2: .teal)
                    }
                    NavigationLink(value: Tab.chat) {
                        // 🔔 AQUÍ ESTÁ EL CAMBIO: Pasamos el contador de notificaciones
                        SidebarRow(
                            icon: "bubble.left.and.bubble.right.fill",
                            title: "Chat Soporte",
                            count: viewModel.totalChatNotifications,
                            color1: .cyan,
                            color2: .blue
                        )
                    }
                    NavigationLink(value: Tab.updates) {
                        SidebarRow(icon: "arrow.triangle.2.circlepath.circle.fill", title: "Actualizaciones", color1: .purple, color2: .indigo)
                    }
                } header: {
                    Text("PANEL DE CONTROL").font(.caption).fontWeight(.bold).foregroundColor(.secondary)
                }
            }
            .navigationSplitViewColumnWidth(min: 240, ideal: 280)
            .toolbar { ToolbarItem { Spacer() } }
            
            Spacer()
            Button(action: onLogout) {
                HStack { Image(systemName: "power.circle.fill"); Text("Cerrar Sesión") }
                    .fontWeight(.medium).foregroundColor(.red.opacity(0.8)).padding()
            }.buttonStyle(.plain)
        } detail: {
            ZStack {
                Color(nsColor: .controlBackgroundColor).ignoresSafeArea()
                switch selection {
                case .licenses: LicenseBatchView(viewModel: viewModel)
                case .inventory: LicenseStatusView(viewModel: viewModel)
                case .chat: VendorChatView(viewModel: viewModel)
                case .updates: UpdatesManagerView(viewModel: viewModel)
                }
            }
        }
    }
}

// MARK: - 3. GENERADOR DE LOTES
struct LicenseBatchView: View {
    @ObservedObject var viewModel: AdminViewModel
    @State private var quantity: Int = 10
    @State private var selectedType: String = "Mensual"
    @State private var clientNotes: String = ""
    @State private var isUploading = false
    @State private var uploadSuccess = false
    @State private var lastCopiedKey: String? = nil
    
    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 30) {
                HeaderView(title: "Generador de Lotes", subtitle: "Producción masiva de licencias.")
                Divider()
                Picker("Tipo", selection: $selectedType) {
                    Text("Mensual").tag("Mensual"); Text("Anual").tag("Anual"); Text("Permanente").tag("Permanente")
                }.pickerStyle(.segmented)
                HStack {
                    TextField("Cant.", value: $quantity, format: .number).frame(width: 60).textFieldStyle(.roundedBorder)
                    Stepper("", value: $quantity, in: 1...1000)
                }
                TextField("Notas (Opcional)", text: $clientNotes).textFieldStyle(.roundedBorder)
                Spacer()
                Button(action: {
                    viewModel.generateBatch(amount: quantity, type: selectedType, notes: clientNotes)
                    uploadSuccess = false; lastCopiedKey = nil
                }) {
                    Text("Generar Lote Previo").frame(maxWidth: .infinity).padding().background(Color.blue).foregroundColor(.white).cornerRadius(10)
                }.buttonStyle(.plain)
            }
            .padding(30).frame(width: 350).background(Color(nsColor: .windowBackgroundColor))
            
            Divider()
            
            VStack(alignment: .leading) {
                HStack { Text("Vista Previa").font(.headline); Spacer(); if !viewModel.generatedBatch.isEmpty { Text("\(viewModel.generatedBatch.count) Claves").foregroundColor(.secondary) } }.padding()
                List(viewModel.generatedBatch, id: \.self) { key in
                    HStack {
                        Image(systemName: "key.fill").foregroundColor(.gray)
                        Text(key).font(.system(.body, design: .monospaced)).textSelection(.enabled)
                        Spacer()
                        Button(action: {
                            NSPasteboard.general.clearContents(); NSPasteboard.general.setString(key, forType: .string)
                            withAnimation { lastCopiedKey = key }
                            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { if lastCopiedKey == key { withAnimation { lastCopiedKey = nil } } }
                        }) {
                            Image(systemName: lastCopiedKey == key ? "checkmark.circle.fill" : "doc.on.doc.fill")
                                .foregroundColor(lastCopiedKey == key ? .green : .blue.opacity(0.6)).font(.title3)
                        }.buttonStyle(.plain).help("Copiar licencia")
                        Divider().frame(height: 20)
                        Text("Pendiente").font(.caption).padding(4).background(Color.orange.opacity(0.2)).cornerRadius(4)
                    }.padding(.vertical, 4)
                }.listStyle(.inset).background(Color(nsColor: .controlBackgroundColor))
                
                Divider()
                HStack {
                    Spacer()
                    if uploadSuccess { Label("¡Guardado!", systemImage: "checkmark.circle.fill").foregroundColor(.green).font(.title3).padding() }
                    else {
                        Button(action: uploadBatch) {
                            HStack { if isUploading { ProgressView().controlSize(.small) }; Text("Exportar a Supabase"); Image(systemName: "icloud.and.arrow.up") }
                                .font(.headline).padding().background(viewModel.generatedBatch.isEmpty ? Color.gray : Color.green).foregroundColor(.white).cornerRadius(10)
                        }.buttonStyle(.plain).disabled(viewModel.generatedBatch.isEmpty || isUploading).padding()
                    }
                }.background(Color(nsColor: .windowBackgroundColor))
            }
        }
    }
    
    func uploadBatch() {
        isUploading = true
        Task {
            let success = await viewModel.uploadCurrentBatchToSupabase(type: selectedType, notes: clientNotes)
            withAnimation { isUploading = false; uploadSuccess = success }
        }
    }
}

// MARK: - 4. GESTOR DE ACTUALIZACIONES
struct UpdatesManagerView: View {
    @ObservedObject var viewModel: AdminViewModel
    
    @State private var versionStr = ""
    @State private var notesStr = "• Mejoras de rendimiento.\n• Corrección de errores críticos."
    @State private var urlStr = "https://"
    
    @State private var isPublishing = false
    @State private var publishSuccess = false
    @State private var hoverButton = false
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 35) {
                
                // 1. ENCABEZADO
                HStack(spacing: 15) {
                    ZStack {
                        Circle()
                            .fill(LinearGradient(colors: [.purple, .blue], startPoint: .topLeading, endPoint: .bottomTrailing))
                            .frame(width: 50, height: 50)
                        Image(systemName: "arrow.triangle.2.circlepath")
                            .font(.title2)
                            .foregroundColor(.white)
                    }
                    
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Sistema de Actualizaciones")
                            .font(.system(size: 28, weight: .bold, design: .rounded))
                        Text("Despliegue nuevas versiones a todos sus clientes en tiempo real.")
                            .font(.body)
                            .foregroundColor(.secondary)
                    }
                }
                .padding(.top, 20)
                
                Divider()
                
                // 2. FORMULARIO PRINCIPAL
                VStack(spacing: 25) {
                    HStack(alignment: .top, spacing: 20) {
                        VStack(alignment: .leading, spacing: 8) {
                            Label("Versión", systemImage: "tag.fill").font(.headline).foregroundColor(.secondary)
                            TextField("Ej: 2.5.0", text: $versionStr)
                                .textFieldStyle(.plain).padding(12)
                                .background(Color(nsColor: .controlBackgroundColor))
                                .cornerRadius(10)
                                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.gray.opacity(0.2), lineWidth: 1))
                        }.frame(width: 150)
                        
                        VStack(alignment: .leading, spacing: 8) {
                            Label("Enlace de Descarga (ZIP/DMG)", systemImage: "link").font(.headline).foregroundColor(.secondary)
                            TextField("https://servidor.com/app_v2.5.zip", text: $urlStr)
                                .textFieldStyle(.plain).padding(12)
                                .background(Color(nsColor: .controlBackgroundColor))
                                .cornerRadius(10)
                                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.gray.opacity(0.2), lineWidth: 1))
                        }
                    }
                    
                    VStack(alignment: .leading, spacing: 8) {
                        Label("Notas de la Versión (Changelog)", systemImage: "doc.text.fill").font(.headline).foregroundColor(.secondary)
                        TextEditor(text: $notesStr)
                            .font(.system(.body, design: .monospaced)).lineSpacing(4).padding(10)
                            .background(Color(nsColor: .controlBackgroundColor)).cornerRadius(10)
                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.gray.opacity(0.2), lineWidth: 1))
                            .frame(height: 150)
                    }
                    
                    Divider().padding(.vertical, 10)
                    
                    // 3. ZONA DE ACCIÓN
                    if publishSuccess {
                        HStack {
                            Image(systemName: "checkmark.circle.fill").font(.largeTitle).foregroundColor(.green)
                            VStack(alignment: .leading) {
                                Text("¡Actualización Publicada!").font(.title3.bold()).foregroundColor(.primary)
                                Text("La versión \(versionStr) ya está disponible para descarga.").font(.subheadline).foregroundColor(.secondary)
                            }
                            Spacer()
                            Button("Subir Otra") {
                                withAnimation { publishSuccess = false; versionStr = "" }
                            }.buttonStyle(.bordered)
                        }
                        .padding().background(Color.green.opacity(0.1)).cornerRadius(12).transition(.scale.combined(with: .opacity))
                    } else {
                        HStack {
                            Spacer()
                            Button(action: publishUpdate) {
                                HStack(spacing: 12) {
                                    if isPublishing {
                                        ProgressView().controlSize(.small).tint(.white).frame(width: 16, height: 16)
                                        Text("Publicando...")
                                    } else {
                                        Image(systemName: "paperplane.fill")
                                        Text("Lanzar Actualización")
                                    }
                                }
                                .font(.headline).foregroundColor(.white).padding(.vertical, 14).padding(.horizontal, 30)
                                .background(LinearGradient(colors: formIsValid ? [.blue, .purple] : [.gray], startPoint: .leading, endPoint: .trailing))
                                .cornerRadius(12).shadow(color: formIsValid ? .blue.opacity(0.4) : .clear, radius: 10, y: 5)
                                .scaleEffect(hoverButton ? 1.02 : 1.0)
                            }
                            .buttonStyle(.plain).disabled(!formIsValid || isPublishing).onHover { hoverButton = $0 }
                        }
                    }
                }
                .padding(30).background(Color(nsColor: .windowBackgroundColor)).cornerRadius(16).shadow(color: .black.opacity(0.1), radius: 15, x: 0, y: 5)
            }
            .padding(40)
        }
    }
    
    var formIsValid: Bool { !versionStr.isEmpty && urlStr.count > 10 && !notesStr.isEmpty }
    
    func publishUpdate() {
        isPublishing = true
        Task {
            let success = await viewModel.publishGlobalUpdate(version: versionStr, notes: notesStr, url: urlStr)
            withAnimation(.spring()) { isPublishing = false; publishSuccess = success }
        }
    }
}

// MARK: - HELPERS VISUALES
struct HeaderView: View {
    let title: String, subtitle: String
    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title).font(.system(size: 32, weight: .heavy, design: .rounded))
            Text(subtitle).font(.title3).foregroundColor(.secondary)
        }
    }
}

// 🔔 COMPONENTE DE FILA ACTUALIZADO CON BADGE
struct SidebarRow: View {
    let icon: String
    let title: String
    var count: Int = 0 // Parametro opcional para notificaciones
    let color1: Color
    let color2: Color
    
    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 8)
                    .fill(LinearGradient(colors: [color1, color2], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 32, height: 32)
                
                Image(systemName: icon)
                    .symbolRenderingMode(.hierarchical)
                    .foregroundColor(.white)
                    .font(.system(size: 16, weight: .medium))
            }
            Text(title).font(.headline).fontWeight(.medium)
            
            Spacer()
            
            // LÓGICA DEL GLOBO ROJO
            if count > 0 {
                Text("\(count)")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(Color.red))
                    .shadow(color: .red.opacity(0.4), radius: 2)
            }
        }
        .padding(.vertical, 6)
    }
}

#Preview {
    ContentView(viewModel: AdminViewModel.shared)
}
