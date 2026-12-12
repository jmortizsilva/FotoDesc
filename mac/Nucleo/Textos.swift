import Foundation
import Security

/// Textos con datos que se muestran o se anuncian. Aprobados por el usuario el 10/12/2026.
public enum Textos {
    public static func describiendo(_ nombre: String) -> String { "Describiendo \(nombre)" }
    public static func probando(_ servicio: String) -> String { "Probando \(servicio)" }
    public static func conexionCorrecta(_ servicio: String) -> String { "Conexión correcta, \(servicio)" }
    /// Anuncio, sin aviso que cerrar: primero la acción, luego la foto.
    public static func descripcionGuardada(_ nombre: String) -> String { "Descripción guardada, \(nombre)" }

    public static func noSeGuardo(_ error: Error) -> String {
        "No se pudo guardar la descripción: " + detalle(error)
    }

    public static func noSeGuardoLaClave(_ error: Error) -> String {
        "No se pudo guardar la clave: " + detalle(error)
    }

    static func detalle(_ error: Error) -> String {
        switch error {
        case ErrorGuardado.ilegible: "el archivo no es una foto que se pueda leer."
        case ErrorGuardado.noSeEscribio: "no se pudo escribir la foto."
        case let error as Llavero.ErrorLlavero:
            (SecCopyErrorMessageString(error.estado, nil) as String?) ?? "código \(error.estado)."
        default: error.localizedDescription
        }
    }
}
