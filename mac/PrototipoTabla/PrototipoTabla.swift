// Prototipo para probar con VoiceOver la tabla de fotos antes de construir la app.
import AppKit
import Nucleo
import SwiftUI

struct Foto: Identifiable {
    let id: URL
    let datos: Metadatos
    func valor(_ columna: Columna) -> String {
        valorCelda(columna, nombre: id.lastPathComponent, datos: datos)
    }
}

@MainActor
final class Modelo: ObservableObject {
    @Published var fotos: [Foto] = []
    @Published var eligiendoCarpeta = false

    func cargar(_ carpeta: URL) async -> String {
        let fotos = await Task.detached {
            ((try? fotosDeCarpeta(carpeta)) ?? []).map { Foto(id: $0, datos: leerMetadatos($0)) }
        }.value
        self.fotos = fotos
        return anuncioCarpetaCargada(nombre: carpeta.lastPathComponent, numeroFotos: fotos.count)
    }
}

/// Celda de texto. Vacía, VoiceOver dice "celda vacía", como en cualquier tabla de Mac:
/// se decidió así en vez de forzar el "sin datos" de Windows (10/12/2026).
struct Celda: View {
    let texto: String
    var body: some View {
        Text(texto).lineLimit(1)
    }
}

struct VentanaPrincipal: View {
    @ObservedObject var modelo: Modelo
    @State private var seleccion = Set<Foto.ID>()
    @FocusState private var tablaEnfocada: Bool

    var body: some View {
        Group {
            if modelo.fotos.isEmpty {
                ContentUnavailableView {
                    Text("Sin fotos")
                } actions: {
                    Button("Abrir carpeta…") { modelo.eligiendoCarpeta = true }
                }
            } else {
                Table(modelo.fotos, selection: $seleccion) {
                    TableColumn(Columna.nombre.titulo) { Celda(texto: $0.valor(.nombre)) }
                    TableColumn(Columna.descripcion.titulo) { Celda(texto: $0.valor(.descripcion)) }
                        .width(min: 200, ideal: 360)
                    TableColumn(Columna.fecha.titulo) { Celda(texto: $0.valor(.fecha)) }
                    TableColumn(Columna.hora.titulo) { Celda(texto: $0.valor(.hora)) }
                    TableColumn(Columna.ubicacion.titulo) { Celda(texto: $0.valor(.ubicacion)) }
                }
                .focused($tablaEnfocada)
            }
        }
        .frame(minWidth: 800, minHeight: 500)
        .toolbar {
            Button("Abrir carpeta…", systemImage: "folder") { modelo.eligiendoCarpeta = true }
                .labelStyle(.titleAndIcon)
        }
        .fileImporter(isPresented: $modelo.eligiendoCarpeta, allowedContentTypes: [.folder]) { resultado in
            guard case .success(let carpeta) = resultado else { return }
            Task { await abrir(carpeta) }
        }
    }

    private func abrir(_ carpeta: URL) async {
        let anuncio = await modelo.cargar(carpeta)
        if let primera = modelo.fotos.first {
            seleccion = [primera.id]
        }
        tablaEnfocada = true
        // El anuncio va después de mover el foco y con prioridad alta: si fuera antes,
        // VoiceOver lo cortaría al leer el control que recibe el foco.
        // Se usa la notificación de AppKit desde la ventana: AccessibilityNotification de
        // SwiftUI no llegó a VoiceOver en la primera prueba (10/12/2026).
        try? await Task.sleep(for: .milliseconds(600))
        NSAccessibility.post(element: NSApp.keyWindow ?? NSApp as Any,
                             notification: .announcementRequested,
                             userInfo: [.announcement: anuncio,
                                        .priority: NSAccessibilityPriorityLevel.high.rawValue])
    }
}

@main
struct PrototipoTablaApp: App {
    @StateObject private var modelo = Modelo()

    var body: some Scene {
        Window("FotoDesc", id: "principal") {
            VentanaPrincipal(modelo: modelo)
        }
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Abrir carpeta…") { modelo.eligiendoCarpeta = true }
                    .keyboardShortcut("o")
            }
        }
    }
}
