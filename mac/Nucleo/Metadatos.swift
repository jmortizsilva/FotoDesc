import Foundation
import ImageIO

/// Lo que FotoDesc muestra de una foto.
public struct Metadatos: Equatable, Sendable {
    public var descripcion = ""
    public var gps: (latitud: Double, longitud: Double)?
    public var fecha = ""  // DD/MM/AAAA
    public var hora = ""   // HH:MM:SS

    public init(descripcion: String = "", gps: (latitud: Double, longitud: Double)? = nil,
                fecha: String = "", hora: String = "") {
        self.descripcion = descripcion
        self.gps = gps
        self.fecha = fecha
        self.hora = hora
    }

    public static func == (a: Metadatos, b: Metadatos) -> Bool {
        a.descripcion == b.descripcion && a.fecha == b.fecha && a.hora == b.hora
            && a.gps?.latitud == b.gps?.latitud && a.gps?.longitud == b.gps?.longitud
    }
}

/// Campos XMP de la descripción, en orden de preferencia. Son los mismos que lee la
/// versión de Windows (logica/xmp.py):
/// - `Iptc4xmpExt:ArtworkContentDescription`: donde Fotos de iOS guarda la descripción
///   que lee VoiceOver. Apple no lo documenta; se comprobó con un iPhone el 13/11/2026.
/// - `Iptc4xmpCore:ExtDescrAccessibility` y `AltTextAccessibility`: los del estándar IPTC.
public let camposDescripcionXMP = [
    "Iptc4xmpExt:ArtworkContentDescription",
    "Iptc4xmpCore:ExtDescrAccessibility",
    "Iptc4xmpCore:AltTextAccessibility",
]

/// 'AAAA:MM:DD HH:MM:SS' -> ('DD/MM/AAAA', 'HH:MM:SS'). Si no encaja, ('', '').
public func fechaExifATexto(_ valor: String) -> (fecha: String, hora: String) {
    let partes = valor.split(separator: " ")
    guard partes.count == 2 else { return ("", "") }
    let trozos = partes[0].split(separator: ":")
    guard trozos.count == 3 else { return ("", "") }
    return ("\(trozos[2])/\(trozos[1])/\(trozos[0])", String(partes[1]))
}

/// Saca los metadatos de las propiedades de ImageIO, de una función que lee texto del
/// XMP por su ruta y de otra que da la descripción de FotoDesc 1.0 (solo se pide si el
/// XMP no tiene ninguna). Separado de la lectura del archivo para poder probarlo.
public func extraerMetadatos(propiedades: [String: Any],
                             textoXMP: (String) -> String?,
                             descripcionAntigua: () -> String? = { nil }) -> Metadatos {
    var datos = Metadatos()

    var descripcionXMP: String?
    for campo in camposDescripcionXMP {
        if let texto = textoXMP(campo)?.trimmingCharacters(in: .whitespacesAndNewlines), !texto.isEmpty {
            descripcionXMP = texto
            break
        }
    }
    datos.descripcion = descripcionXMP ?? descripcionAntigua() ?? ""

    if let gps = propiedades[kCGImagePropertyGPSDictionary as String] as? [String: Any],
       let latitud = gps[kCGImagePropertyGPSLatitude as String] as? Double,
       let longitud = gps[kCGImagePropertyGPSLongitude as String] as? Double {
        let sur = (gps[kCGImagePropertyGPSLatitudeRef as String] as? String) == "S"
        let oeste = (gps[kCGImagePropertyGPSLongitudeRef as String] as? String) == "W"
        datos.gps = (sur ? -latitud : latitud, oeste ? -longitud : longitud)
    }

    if let exif = propiedades[kCGImagePropertyExifDictionary as String] as? [String: Any],
       let original = exif[kCGImagePropertyExifDateTimeOriginal as String] as? String {
        (datos.fecha, datos.hora) = fechaExifATexto(original)
    }
    return datos
}

/// Metadatos de la foto; si no se puede leer, vacíos.
public func leerMetadatos(_ url: URL) -> Metadatos {
    guard let origen = CGImageSourceCreateWithURL(url as CFURL, nil) else { return Metadatos() }
    let propiedades = CGImageSourceCopyPropertiesAtIndex(origen, 0, nil) as? [String: Any] ?? [:]
    let xmp = CGImageSourceCopyMetadataAtIndex(origen, 0, nil)
    return extraerMetadatos(propiedades: propiedades, textoXMP: { ruta in
        guard let xmp else { return nil }
        // Para las propiedades con idiomas (rdf:Alt) devuelve la de x-default.
        return CGImageMetadataCopyStringValueWithPath(xmp, nil, ruta as CFString) as String?
    }, descripcionAntigua: {
        // ImageIO no la distingue de un pie de foto: se lee del bloque EXIF (ver Exif.swift).
        (try? Data(contentsOf: url)).flatMap(ExifAntiguo.leerDescripcion)
    })
}
