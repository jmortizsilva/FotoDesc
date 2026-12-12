import Foundation
import Nucleo

struct Foto: Identifiable {
    let id: URL
    var datos: Metadatos
    var nombre: String { id.lastPathComponent }
    func valor(_ columna: Columna) -> String { valorCelda(columna, nombre: nombre, datos: datos) }
}

/// Estado de la ventana principal.
@MainActor
final class Modelo: ObservableObject {
    @Published var fotos: [Foto] = []
    @Published var seleccion: Foto.ID?
    @Published var eligiendoCarpeta = false
    @Published var enCurso: TareaEnCurso?
    @Published var aviso: String?

    var preferencias = Preferencias()
    var llavero = Llavero()

    var fotoSeleccionada: Foto? { fotos.first { $0.id == seleccion } }

    /// Carga la carpeta y devuelve el anuncio: "Viajes, 12 fotos".
    func cargar(_ carpeta: URL) async -> String {
        let fotos = await Task.detached {
            ((try? fotosDeCarpeta(carpeta)) ?? []).map { Foto(id: $0, datos: leerMetadatos($0)) }
        }.value
        self.fotos = fotos
        seleccion = fotos.first?.id
        return anuncioCarpetaCargada(nombre: carpeta.lastPathComponent, numeroFotos: fotos.count)
    }

    /// Pide la descripción de la foto seleccionada y la guarda en ella.
    func obtenerDescripcion() {
        guard enCurso == nil, let foto = fotoSeleccionada else { return }
        let ajustes = preferencias.ajustesActivos
        let clave = llavero.leer(ajustes.idProveedor)
        let tarea = Task {
            defer { enCurso = nil }
            let descripcion: String
            do {
                descripcion = try await describirFoto(foto.id, ajustes: ajustes, clave: clave)
            } catch is CancellationError {
                return
            } catch let error as ErrorIA {
                aviso = mensaje(error, ajustes: ajustes)
                return
            } catch {
                aviso = mensaje(ErrorIA(.otro, error.localizedDescription), ajustes: ajustes)
                return
            }
            // Si se canceló cuando la respuesta ya había llegado, no se guarda.
            guard !Task.isCancelled else { return }
            do {
                try await Task.detached { try guardarDescripcion(descripcion, en: foto.id) }.value
            } catch {
                aviso = Textos.noSeGuardo(error)
                return
            }
            if let indice = fotos.firstIndex(where: { $0.id == foto.id }) {
                fotos[indice].datos = leerMetadatos(foto.id)
            }
            enCurso = nil
            await anunciarDespues(Textos.descripcionGuardada(foto.nombre))
        }
        enCurso = TareaEnCurso(texto: Textos.describiendo(foto.nombre), tarea: tarea)
    }

    func cancelar() {
        enCurso?.tarea.cancel()
        enCurso = nil
    }
}
