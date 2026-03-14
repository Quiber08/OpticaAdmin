//
//  LicenseStatusView.swift
//  OpticaAdmin
//
//  Created by Quiber on 22/12/25.
//

import SwiftUI

struct LicenseStatusView: View {
    @ObservedObject var viewModel: AdminViewModel
    @State private var filter: FilterType = .all
    @State private var searchText = ""
    @State private var isRefreshing = false
    
    // VARIABLES PARA BORRAR LICENCIA
    @State private var licenseToDelete: LicenseModel?
    @State private var showDeleteConfirmation = false
    
    // VARIABLES PARA BORRAR DISPOSITIVO (ACTIVACIÓN)
    @State private var activationToDelete: ActivationModel?
    @State private var showActivationDeleteConfirmation = false
    
    enum FilterType: String, CaseIterable {
        case all = "Todas"
        case available = "Libres"
        case occupied = "Ocupadas"
    }
    
    var filteredLicenses: [LicenseModel] {
        var list = viewModel.allLicenses
        
        if filter == .available {
            list = list.filter { $0.status == "unused" || $0.status == "Disponible" }
        } else if filter == .occupied {
            list = list.filter { $0.status == "active" || $0.status == "occupied" }
        }
        
        if !searchText.isEmpty {
            list = list.filter {
                $0.key.localizedCaseInsensitiveContains(searchText) ||
                $0.displayName.localizedCaseInsensitiveContains(searchText)
            }
        }
        
        return list
    }
    
    var body: some View {
        VStack(spacing: 20) {
            
            // --- HEADER ---
            HStack(spacing: 20) {
                VStack(alignment: .leading) {
                    Text("Inventario de Licencias").font(.largeTitle).bold()
                    Text("Gestione el estado y los dispositivos de sus claves.").foregroundColor(.secondary)
                }
                Spacer()
                
                StatsCard(title: "Total", count: viewModel.allLicenses.count, color: .blue)
                StatsCard(title: "Libres", count: viewModel.allLicenses.filter { $0.status == "unused" }.count, color: .green)
                StatsCard(title: "En Uso", count: viewModel.allLicenses.filter { $0.status == "active" }.count, color: .orange)
            }
            .padding(.horizontal, 40)
            .padding(.top, 30)
            
            Divider()
            
            // --- BARRA DE HERRAMIENTAS ---
            HStack(spacing: 15) {
                // Filtros
                Picker("Mostrar:", selection: $filter) {
                    ForEach(FilterType.allCases, id: \.self) { type in
                        Text(type.rawValue).tag(type)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 300)
                
                Spacer()
                
                // Botón Actualizar
                Button(action: {
                    isRefreshing = true
                    Task {
                        await viewModel.loadData()
                        try? await Task.sleep(nanoseconds: 500_000_000)
                        isRefreshing = false
                    }
                }) {
                    HStack {
                        Image(systemName: "arrow.clockwise")
                            .rotationEffect(.degrees(isRefreshing ? 360 : 0))
                            .animation(isRefreshing ? .linear(duration: 1).repeatForever(autoreverses: false) : .default, value: isRefreshing)
                        Text("Actualizar")
                    }
                    .padding(8)
                    .background(Color.blue.opacity(0.1))
                    .foregroundColor(.blue)
                    .cornerRadius(8)
                }
                .buttonStyle(.plain)
                .disabled(isRefreshing)
                
                // Buscador
                HStack {
                    Image(systemName: "magnifyingglass").foregroundColor(.gray)
                    TextField("Buscar...", text: $searchText)
                        .textFieldStyle(.plain)
                }
                .padding(8)
                .background(Color(nsColor: .controlBackgroundColor))
                .cornerRadius(8)
                .frame(width: 200)
            }
            .padding(.horizontal, 40)
            
            // --- LISTA ---
            List(filteredLicenses) { license in
                // 🔴 NUEVO: Usamos la vista separada para que cada fila mantenga su estado
                LicenseRowView(
                    license: license,
                    viewModel: viewModel,
                    activationToDelete: $activationToDelete,
                    showActivationDeleteConfirmation: $showActivationDeleteConfirmation,
                    licenseToDelete: $licenseToDelete,
                    showDeleteConfirmation: $showDeleteConfirmation
                )
                .padding(.vertical, 4)
            }
            .listStyle(.inset)
            .background(Color(nsColor: .windowBackgroundColor))
            .cornerRadius(10)
            .padding(.horizontal, 40)
            .padding(.bottom, 30)
        }
        .background(Color(nsColor: .windowBackgroundColor))
        
        // ALERTA DE CONFIRMACIÓN PARA BORRAR LICENCIA
        .alert("¿Eliminar Licencia?", isPresented: $showDeleteConfirmation) {
            Button("Cancelar", role: .cancel) { }
            Button("Eliminar", role: .destructive) {
                if let lic = licenseToDelete {
                    viewModel.deleteLicense(lic)
                }
            }
        } message: {
            Text("Esta acción borrará la licencia \(licenseToDelete?.key ?? "") permanentemente.")
        }
        
        // ALERTA DE CONFIRMACIÓN PARA BORRAR DISPOSITIVO
        .alert("¿Desvincular Dispositivo?", isPresented: $showActivationDeleteConfirmation) {
            Button("Cancelar", role: .cancel) { }
            Button("Desvincular", role: .destructive) {
                if let act = activationToDelete {
                    viewModel.deleteActivation(act)
                }
            }
        } message: {
            Text("El dispositivo '\(activationToDelete?.device_name ?? "Desconocido")' (\(activationToDelete?.branch_name ?? "Matriz")) ya no podrá acceder con esta licencia. ¿Deseas continuar?")
        }
    }
}

// 🔴 NUEVO: SUB-VISTA PARA CADA FILA (Maneja su propio estado del Stepper y el DisclosureGroup)
struct LicenseRowView: View {
    let license: LicenseModel
    @ObservedObject var viewModel: AdminViewModel
    
    // Bindings para conectar con las alertas de la vista principal
    @Binding var activationToDelete: ActivationModel?
    @Binding var showActivationDeleteConfirmation: Bool
    @Binding var licenseToDelete: LicenseModel?
    @Binding var showDeleteConfirmation: Bool
    
    @State private var maxDevices: Int = 1
    @State private var isExpanded: Bool = false
    
    var body: some View {
        DisclosureGroup(isExpanded: $isExpanded) {
            
            VStack(alignment: .leading, spacing: 0) {
                // --- CONTROL DE LÍMITE DE DISPOSITIVOS ---
                HStack {
                    Image(systemName: "pc")
                        .foregroundColor(.purple)
                        .frame(width: 24)
                    
                    Text("Límite de dispositivos permitidos:")
                        .fontWeight(.medium)
                        .foregroundColor(.primary)
                    
                    Spacer()
                    
                    HStack(spacing: 15) {
                        Text("\(maxDevices)")
                            .font(.headline)
                            .foregroundColor(.purple)
                        
                        Stepper("", value: $maxDevices, in: 1...999)
                            .labelsHidden()
                        
                        if maxDevices != (license.max_devices ?? 1) {
                            Button("Guardar") {
                                viewModel.updateMaxDevices(for: license, newMax: maxDevices)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(.purple)
                            .controlSize(.small)
                            .transition(.opacity)
                        }
                    }
                }
                .padding(.vertical, 12)
                .padding(.leading, 30)
                .padding(.trailing, 10)
                
                Divider().padding(.leading, 30)
                
                // --- LISTA DE DISPOSITIVOS / SUCURSALES ---
                if let activations = license.license_activations, !activations.isEmpty {
                    ForEach(activations) { act in
                        HStack(alignment: .center) {
                            Image(systemName: "desktopcomputer")
                                .foregroundColor(.cyan)
                                .font(.system(size: 16))
                                .frame(width: 24)
                            
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Sucursal: \(act.branch_name ?? "Matriz")")
                                    .fontWeight(.medium)
                                    .foregroundColor(.primary)
                                
                                Text("Equipo: \(act.device_name ?? "Desconocido")")
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                            }
                            
                            Spacer()
                            
                            if let date = act.activated_at {
                                Text(date.formatted(date: .numeric, time: .shortened))
                                    .foregroundColor(.secondary)
                            }
                            
                            // BOTÓN BORRAR DISPOSITIVO
                            Button(action: {
                                activationToDelete = act
                                showActivationDeleteConfirmation = true
                            }) {
                                Image(systemName: "xmark.bin.fill")
                                    .foregroundColor(.red.opacity(0.7))
                            }
                            .buttonStyle(.plain)
                            .padding(.leading, 15)
                            .help("Desvincular este dispositivo")
                        }
                        .font(.caption)
                        .padding(.vertical, 8)
                        .padding(.leading, 30)
                        .padding(.trailing, 10)
                    }
                } else {
                    Text("No hay dispositivos activados en esta licencia")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .padding(.leading, 35)
                        .padding(.vertical, 12)
                }
            }
            
        } label: {
            // --- CONTENIDO PRINCIPAL DE LA LICENCIA ---
            HStack {
                let isActive = (license.status == "active" || license.status == "occupied")
                
                Image(systemName: isActive ? "person.crop.circle.badge.checkmark" : "checkmark.circle.fill")
                    .font(.title2)
                    .foregroundColor(isActive ? .orange : .green)
                    .frame(width: 30)
                
                VStack(alignment: .leading) {
                    Text(license.key)
                        .font(.system(.body, design: .monospaced))
                        .fontWeight(.medium)
                        .textSelection(.enabled)
                    Text(license.created_at.formatted(date: .abbreviated, time: .omitted))
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                if isActive {
                    VStack(alignment: .trailing) {
                        Text(license.displayName)
                            .fontWeight(.bold)
                        Text("Activo (\(license.license_activations?.count ?? 0) de \(license.max_devices ?? 1) disp.)")
                            .font(.caption)
                            .foregroundColor(.orange)
                    }
                } else {
                    Text("Disponible")
                        .font(.caption)
                        .padding(6)
                        .background(Color.green.opacity(0.1))
                        .cornerRadius(5)
                        .foregroundColor(.green)
                }
                
                // Botón Copiar
                Button(action: {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(license.key, forType: .string)
                }) {
                    Image(systemName: "doc.on.doc")
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
                .padding(.leading, 10)
                .help("Copiar clave")
                
                // Botón Borrar Licencia
                Button(action: {
                    licenseToDelete = license
                    showDeleteConfirmation = true
                }) {
                    Image(systemName: "trash")
                        .foregroundColor(.red.opacity(0.8))
                }
                .buttonStyle(.plain)
                .padding(.leading, 10)
                .help("Eliminar licencia")
            }
        }
        .onAppear {
            maxDevices = license.max_devices ?? 1
        }
        // Sincroniza si la base de datos cambia externamente
        .onChange(of: license.max_devices) { newValue in
            maxDevices = newValue ?? 1
        }
    }
}

// StatsCard se mantiene igual
struct StatsCard: View {
    let title: String
    let count: Int
    let color: Color
    var body: some View {
        VStack {
            Text("\(count)").font(.title).bold().foregroundColor(color)
            Text(title).font(.caption).foregroundColor(.secondary)
        }
        .frame(width: 80, height: 60)
        .background(Color(nsColor: .controlBackgroundColor))
        .cornerRadius(10)
        .shadow(radius: 1)
    }
}
