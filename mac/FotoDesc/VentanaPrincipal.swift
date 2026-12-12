import Nucleo
import SwiftUI

/// Celda de texto. Vacía, VoiceOver dice "celda vacía", como en cualquier tabla de Mac:
/// se decidió así en vez de forzar el "sin datos" de Windows (10/12/2026).
struct Celda: View {
    let texto: String
    var body: some View { Text(texto).lineLimit(1) }
}

struct VentanaPrincipal: View {
    @ObservedObject var modelo: Modelo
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
                Table(modelo.fotos, selection: $modelo.seleccion) {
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
            Button("Obtener descripción", systemImage: "text.below.photo") { modelo.obtenerDescripcion() }
                .labelStyle(.titleAndIcon)
                .disabled(modelo.fotoSeleccionada == nil || modelo.enCurso != nil)
        }
        .fileImporter(isPresented: $modelo.eligiendoCarpeta, allowedContentTypes: [.folder]) { resultado in
            guard case .success(let carpeta) = resultado else { return }
            Task { await abrir(carpeta) }
        }
        .sheet(item: $modelo.enCurso) { tarea in
            HojaProgreso(texto: tarea.texto) { modelo.cancelar() }
        }
        .alert(modelo.aviso ?? "", isPresented: Binding(get: { modelo.aviso != nil },
                                                        set: { if !$0 { modelo.aviso = nil } })) {
            Button("Aceptar") { modelo.aviso = nil }
        }
        .onChange(of: modelo.enCurso == nil) { _, terminado in
            // Al cerrarse la hoja de progreso, el foco vuelve a la fila.
            if terminado { tablaEnfocada = true }
        }
    }

    private func abrir(_ carpeta: URL) async {
        let anuncio = await modelo.cargar(carpeta)
        tablaEnfocada = true
        await anunciarDespues(anuncio)
    }
}
