import Foundation
import ImageIO

public enum ErrorGuardado: Error, Equatable {
    case ilegible      // ImageIO no reconoce el archivo
    case noSeEscribio  // ImageIO no pudo copiar la foto con los metadatos nuevos
}

/// Prefijos y espacios de nombres de los campos de la descripción (ver Metadatos.swift).
private let espacioApple = "http://iptc.org/std/Iptc4xmpExt/2008-02-29/"
private let espacioIPTC = "http://iptc.org/std/Iptc4xmpCore/1.0/xmlns/"

/// Devuelve los bytes de la foto con la descripción puesta, o quitada si el texto está vacío.
///
/// La imagen no se vuelve a codificar: CGImageDestinationCopyImageSource copia los datos
/// comprimidos y solo cambia los metadatos (comprobado comparando píxeles en JPG y HEIC).
/// Se escribe lo mismo que la versión de Windows: el campo de Apple y, para otros
/// programas, Iptc4xmpCore:ExtDescrAccessibility. Y se quita la descripción de la 1.0.
public func conDescripcion(_ datos: Data, _ texto: String) throws -> Data {
    let datos = ExifAntiguo.quitarDescripcion(datos)
    guard let origen = CGImageSourceCreateWithData(datos as CFData, nil),
          let tipo = CGImageSourceGetType(origen) else { throw ErrorGuardado.ilegible }

    let metadatos = CGImageMetadataCreateMutable()
    CGImageMetadataRegisterNamespaceForPrefix(metadatos, espacioApple as CFString, "Iptc4xmpExt" as CFString, nil)
    CGImageMetadataRegisterNamespaceForPrefix(metadatos, espacioIPTC as CFString, "Iptc4xmpCore" as CFString, nil)

    let limpio = texto.trimmingCharacters(in: .whitespacesAndNewlines)
    // Con la mezcla de metadatos, un valor nulo borra la propiedad. El texto con idioma
    // se escribe con su ruta "[x-default]": creado con CGImageMetadataTagCreate y tipo
    // alternateText quedaba vacío (<rdf:Alt/>).
    let valor: CFTypeRef = limpio.isEmpty ? kCFNull : limpio as CFString
    CGImageMetadataSetValueWithPath(metadatos, nil, "Iptc4xmpExt:ArtworkContentDescription" as CFString, valor)
    CGImageMetadataSetValueWithPath(metadatos, nil,
                                    (limpio.isEmpty ? "Iptc4xmpCore:ExtDescrAccessibility"
                                                    : "Iptc4xmpCore:ExtDescrAccessibility[x-default]") as CFString,
                                    valor)

    let salida = NSMutableData()
    guard let destino = CGImageDestinationCreateWithData(salida as CFMutableData, tipo, 1, nil)
    else { throw ErrorGuardado.noSeEscribio }
    let opciones = [kCGImageDestinationMetadata: metadatos,
                    kCGImageDestinationMergeMetadata: true] as CFDictionary
    guard CGImageDestinationCopyImageSource(destino, origen, opciones, nil) else {
        throw ErrorGuardado.noSeEscribio
    }
    return salida as Data
}

/// Guarda la descripción en la foto.
///
/// Se escribe en un temporal y se sustituye de una vez: si algo falla a medias (disco
/// lleno, iCloud sincronizando), la foto original queda intacta. La sustitución se hace
/// con replaceItemAt y no con Data.write(.atomic): esa crea un archivo nuevo y se
/// perdían las etiquetas del Finder y la fecha de creación (comprobado con una prueba).
public func guardarDescripcion(_ texto: String, en url: URL) throws {
    let nuevos = try conDescripcion(Data(contentsOf: url), texto)
    let gestor = FileManager.default
    let carpetaTemporal = try gestor.url(for: .itemReplacementDirectory, in: .userDomainMask,
                                         appropriateFor: url, create: true)
    defer { try? gestor.removeItem(at: carpetaTemporal) }
    let temporal = carpetaTemporal.appendingPathComponent(url.lastPathComponent)
    try nuevos.write(to: temporal)
    _ = try gestor.replaceItemAt(url, withItemAt: temporal)
}
