import Foundation

/// Extensiones de foto que se cargan, en minúsculas.
public let extensionesFoto: Set<String> = ["jpg", "jpeg", "png", "heic", "heif"]

/// Fotos de una carpeta (sin subcarpetas), ordenadas por nombre como las ordena el Finder.
public func fotosDeCarpeta(_ carpeta: URL, gestor: FileManager = .default) throws -> [URL] {
    try gestor.contentsOfDirectory(at: carpeta, includingPropertiesForKeys: nil,
                                   options: [.skipsHiddenFiles])
        .filter { extensionesFoto.contains($0.pathExtension.lowercased()) }
        .sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
}

/// Anuncio al cargar una carpeta: "Viajes, 12 fotos", "Viajes, 1 foto", "Viajes, sin fotos".
public func anuncioCarpetaCargada(nombre: String, numeroFotos: Int) -> String {
    switch numeroFotos {
    case 0: "\(nombre), sin fotos"
    case 1: "\(nombre), 1 foto"
    default: "\(nombre), \(numeroFotos) fotos"
    }
}
