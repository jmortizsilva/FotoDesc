import Foundation

/// Errores de los servicios de IA, ya clasificados. Igual que en Windows (ia/errores.py).
public struct ErrorIA: Error, Equatable {
    public enum Tipo: Sendable { case sinClave, clave, tiempo, limite, modelo, conexion, otro }

    public let tipo: Tipo
    public let detalle: String

    public init(_ tipo: Tipo, _ detalle: String = "") {
        self.tipo = tipo
        self.detalle = detalle
    }
}

/// Clasifica una respuesta HTTP fallida.
public func tipoPorEstadoHTTP(_ estado: Int, cuerpo: String = "") -> ErrorIA.Tipo {
    switch estado {
    case 401, 403: return .clave
    // Gemini responde 400 (no 401) cuando la clave no es válida.
    case 400 where cuerpo.lowercased().contains("api key"): return .clave
    case 404: return .modelo
    case 429: return .limite
    case 408, 504: return .tiempo
    default: return .otro
    }
}

/// Texto para el usuario. `servicio` es el nombre corto: OpenAI, Google Gemini...
public func mensaje(_ error: ErrorIA, servicio: String, modelo: String, esLocal: Bool = false) -> String {
    switch error.tipo {
    case .sinClave: "Falta la clave de \(servicio). Ponla en Ajustes."
    case .clave: "La clave de \(servicio) no es válida."
    case .tiempo: "\(servicio) no responde. Prueba de nuevo dentro de un rato."
    case .limite: "Has llegado al límite de \(servicio). Prueba más tarde o cambia de servicio."
    case .modelo: "El modelo \(modelo) no existe en \(servicio)."
    case .conexion where esLocal: "No se puede conectar con \(servicio). Comprueba que está abierto."
    case .conexion: "No se puede conectar con \(servicio). Comprueba la conexión a internet."
    case .otro: "No se pudo describir la foto: " + (error.detalle.isEmpty ? "error desconocido" : error.detalle)
    }
}

public func mensaje(_ error: ErrorIA, ajustes: AjustesIA) -> String {
    mensaje(error, servicio: ajustes.proveedor.nombreCorto, modelo: ajustes.modeloEfectivo,
            esLocal: ajustes.proveedor.esLocal)
}
