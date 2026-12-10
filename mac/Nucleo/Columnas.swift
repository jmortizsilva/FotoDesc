import Foundation

/// Columnas de la tabla de fotos. Mismos textos que la versión de Windows (logica/columnas.py).
public enum Columna: Int, CaseIterable, Sendable {
    case nombre, descripcion, fecha, hora, ubicacion

    public var titulo: String {
        switch self {
        case .nombre: "Nombre"
        case .descripcion: "Descripción"
        case .fecha: "Fecha"
        case .hora: "Hora"
        case .ubicacion: "Ubicación"
        }
    }
}

let meses = ["enero", "febrero", "marzo", "abril", "mayo", "junio", "julio", "agosto",
             "septiembre", "octubre", "noviembre", "diciembre"]

/// '16/04/2022' -> '16 de abril de 2022'. Si no encaja, la devuelve tal cual.
public func fechaLegible(_ fecha: String) -> String {
    let partes = fecha.split(separator: "/")
    guard partes.count == 3, let dia = Int(partes[0]), let mes = Int(partes[1]),
          let anio = Int(partes[2]), (1...12).contains(mes), (1...31).contains(dia)
    else { return fecha }
    return "\(dia) de \(meses[mes - 1]) de \(anio)"
}

/// (40.812345, -2.103456) -> '40,8123; -2,1035'. Sin coordenadas, cadena vacía.
public func ubicacionLegible(_ gps: (latitud: Double, longitud: Double)?) -> String {
    guard let gps else { return "" }
    return [gps.latitud, gps.longitud]
        .map { String(format: "%.4f", locale: Locale(identifier: "en_US_POSIX"), $0)
                .replacingOccurrences(of: ".", with: ",") }
        .joined(separator: "; ")
}

/// Texto de cada columna para una foto.
public func valorCelda(_ columna: Columna, nombre: String, datos: Metadatos) -> String {
    switch columna {
    case .nombre: nombre
    // La celda muestra una sola línea: los saltos de línea se leerían pegados.
    case .descripcion: datos.descripcion.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    case .fecha: fechaLegible(datos.fecha)
    case .hora: datos.hora
    case .ubicacion: ubicacionLegible(datos.gps)
    }
}

/// Lo que dice VoiceOver de una celda: su valor, o "sin datos" si está vacía.
public func textoAccesibleCelda(_ valor: String) -> String {
    let limpio = valor.trimmingCharacters(in: .whitespacesAndNewlines)
    return limpio.isEmpty ? "sin datos" : limpio
}
