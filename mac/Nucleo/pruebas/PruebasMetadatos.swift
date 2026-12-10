import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers
@testable import Nucleo

/// XMP con la misma forma que el que escribe Fotos de iOS: la descripción como atributo.
/// Es el mismo que usan las pruebas de Windows (logica/pruebas/datos_apple.py).
let xmpDeApple = """
<x:xmpmeta xmlns:x="adobe:ns:meta/" x:xmptk="XMP Core 6.0.0"> \
<rdf:RDF xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#"> \
<rdf:Description rdf:about="" xmlns:xmp="http://ns.adobe.com/xap/1.0/" \
xmlns:photoshop="http://ns.adobe.com/photoshop/1.0/" \
xmlns:Iptc4xmpExt="http://iptc.org/std/Iptc4xmpExt/2008-02-29/" \
xmp:CreateDate="2026-11-11T10:56:28" photoshop:DateCreated="2026-11-11T10:56:28+01:00" \
Iptc4xmpExt:ArtworkContentDescription="Un cielo al atardecer sobre el mar."/> \
</rdf:RDF> </x:xmpmeta>
"""

/// Crea una foto pequeña con el XMP y las propiedades EXIF/GPS dadas.
func crearFoto(tipo: UTType, xmp: String?, propiedades: [String: Any]) throws -> URL {
    let url = FileManager.default.temporaryDirectory
        .appendingPathComponent(UUID().uuidString).appendingPathExtension(tipo.preferredFilenameExtension!)
    let contexto = CGContext(data: nil, width: 16, height: 16, bitsPerComponent: 8, bytesPerRow: 0,
                             space: CGColorSpaceCreateDeviceRGB(),
                             bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    contexto.setFillColor(red: 0.2, green: 0.4, blue: 0.8, alpha: 1)
    contexto.fill(CGRect(x: 0, y: 0, width: 16, height: 16))
    let imagen = contexto.makeImage()!
    let destino = try #require(CGImageDestinationCreateWithURL(url as CFURL, tipo.identifier as CFString, 1, nil))
    if let xmp {
        let metadatos = try #require(CGImageMetadataCreateFromXMPData(Data(xmp.utf8) as CFData))
        CGImageDestinationAddImageAndMetadata(destino, imagen, metadatos, propiedades as CFDictionary)
    } else {
        CGImageDestinationAddImage(destino, imagen, propiedades as CFDictionary)
    }
    #expect(CGImageDestinationFinalize(destino))
    return url
}

func propiedadesDeViaje() -> [String: Any] { [
    kCGImagePropertyExifDictionary as String: [
        kCGImagePropertyExifDateTimeOriginal as String: "2026:11:11 10:56:28",
    ],
    kCGImagePropertyGPSDictionary as String: [
        kCGImagePropertyGPSLatitude as String: 69.6496,
        kCGImagePropertyGPSLatitudeRef as String: "N",
        kCGImagePropertyGPSLongitude as String: 3.7038,
        kCGImagePropertyGPSLongitudeRef as String: "W",
    ],
] }

@Test(arguments: [UTType.jpeg, UTType.heic])
func leeLaDescripcionDeAppleLaFechaYElGPS(tipo: UTType) throws {
    let url = try crearFoto(tipo: tipo, xmp: xmpDeApple, propiedades: propiedadesDeViaje())
    defer { try? FileManager.default.removeItem(at: url) }
    let datos = leerMetadatos(url)
    #expect(datos.descripcion == "Un cielo al atardecer sobre el mar.")
    #expect(datos.fecha == "11/11/2026")
    #expect(datos.hora == "10:56:28")
    #expect(abs(datos.gps!.latitud - 69.6496) < 1e-4)
    #expect(abs(datos.gps!.longitud + 3.7038) < 1e-4)
}

@Test func laDescripcionDeAppleManda() {
    let xmp = ["Iptc4xmpExt:ArtworkContentDescription": "De Apple",
               "Iptc4xmpCore:ExtDescrAccessibility": "Extendida"]
    let datos = extraerMetadatos(propiedades: [:]) { xmp[$0] }
    #expect(datos.descripcion == "De Apple")
}

@Test func siLaDeAppleEstaVaciaUsaLaDelEstandar() {
    let xmp = ["Iptc4xmpExt:ArtworkContentDescription": "  ",
               "Iptc4xmpCore:ExtDescrAccessibility": "Extendida"]
    #expect(extraerMetadatos(propiedades: [:]) { xmp[$0] }.descripcion == "Extendida")
}

@Test func archivoIlegibleDaMetadatosVacios() {
    #expect(leerMetadatos(URL(fileURLWithPath: "/no/existe.jpg")) == Metadatos())
}
