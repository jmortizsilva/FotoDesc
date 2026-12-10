import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers
@testable import Nucleo

/// JPEG de 8×8 como los que dejaba FotoDesc 1.0, hecho con piexif (como la versión de
/// Windows): EXIF big-endian con ImageDescription "Descrita con la 1.0, en Tromsø",
/// DateTimeOriginal 2026:11:11 10:56:28 y GPS en Tromsø.
let jpegDeLaVersion1 = Data(base64Encoded: "/9j/4QDeRXhpZgAATU0AKgAAAAgAAwEOAAIAAAAgAAAAModpAAQAAAABAAAAUoglAAQAAAABAAAAdAAAAABEZXNjcml0YSBjb24gbGEgMS4wLCBlbiBUcm9tc8O4AAABkAMAAgAAABQAAABgMjAyNjoxMToxMSAxMDo1NjoyOAAABAABAAIAAAACTgAAAAACAAUAAAADAAAApgADAAIAAAACRQAAAAAEAAUAAAADAAAAvgAAAEUAAAABAAAAJgAAAAEAABbgAAAAZAAAABIAAAABAAAAOQAAAAEAAASwAAAAZP/bAEMADQkKCwoIDQsKCw4ODQ8TIBUTEhITJxweFyAuKTEwLiktLDM6Sj4zNkY3LC1AV0FGTE5SU1IyPlphWlBgSlFST//bAEMBDg4OExETJhUVJk81LTVPT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT//AABEIAAgACAMBIgACEQEDEQH/xAAfAAABBQEBAQEBAQAAAAAAAAAAAQIDBAUGBwgJCgv/xAC1EAACAQMDAgQDBQUEBAAAAX0BAgMABBEFEiExQQYTUWEHInEUMoGRoQgjQrHBFVLR8CQzYnKCCQoWFxgZGiUmJygpKjQ1Njc4OTpDREVGR0hJSlNUVVZXWFlaY2RlZmdoaWpzdHV2d3h5eoOEhYaHiImKkpOUlZaXmJmaoqOkpaanqKmqsrO0tba3uLm6wsPExcbHyMnK0tPU1dbX2Nna4eLj5OXm5+jp6vHy8/T19vf4+fr/xAAfAQADAQEBAQEBAQEBAAAAAAAAAQIDBAUGBwgJCgv/xAC1EQACAQIEBAMEBwUEBAABAncAAQIDEQQFITEGEkFRB2FxEyIygQgUQpGhscEJIzNS8BVictEKFiQ04SXxFxgZGiYnKCkqNTY3ODk6Q0RFRkdISUpTVFVWV1hZWmNkZWZnaGlqc3R1dnd4eXqCg4SFhoeIiYqSk5SVlpeYmZqio6Slpqeoqaqys7S1tre4ubrCw8TFxsfIycrS09TV1tfY2dri4+Tl5ufo6ery8/T19vf4+fr/2gAMAwEAAhEDEQA/AMaiiivpDzD/2Q==")!

func propiedades(_ datos: Data) -> [String: Any] {
    let origen = CGImageSourceCreateWithData(datos as CFData, nil)!
    return CGImageSourceCopyPropertiesAtIndex(origen, 0, nil) as! [String: Any]
}

/// El paquete XMP tal como está en el archivo, que es lo que lee Fotos. (Generarlo de
/// nuevo con CGImageMetadataCreateXMPData cambia los atributos por elementos.)
func xmp(_ datos: Data) -> String {
    let texto = String(decoding: datos, as: UTF8.self)
    guard let inicio = texto.range(of: "<x:xmpmeta"), let fin = texto.range(of: "</x:xmpmeta>")
    else { return "" }
    return String(texto[inicio.lowerBound..<fin.upperBound])
}

/// Los píxeles decodificados: si la imagen se hubiera vuelto a codificar, cambiarían.
func pixeles(_ datos: Data) -> Data {
    let origen = CGImageSourceCreateWithData(datos as CFData, nil)!
    let imagen = CGImageSourceCreateImageAtIndex(origen, 0, nil)!
    return imagen.dataProvider!.data! as Data
}

func leer(_ datos: Data) throws -> Metadatos {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".jpg")
    try datos.write(to: url)
    defer { try? FileManager.default.removeItem(at: url) }
    return leerMetadatos(url)
}

@Test func leeLaDescripcionDeLaVersion1() throws {
    #expect(ExifAntiguo.leerDescripcion(jpegDeLaVersion1) == "Descrita con la 1.0, en Tromsø")
    #expect(try leer(jpegDeLaVersion1).descripcion == "Descrita con la 1.0, en Tromsø")
}

@Test func quitarLaDescripcionAntiguaConservaElRestoDelEXIF() throws {
    let sin = ExifAntiguo.quitarDescripcion(jpegDeLaVersion1)
    #expect(sin.count == jpegDeLaVersion1.count)
    #expect(ExifAntiguo.leerDescripcion(sin) == nil)
    #expect(!sin.contains(Data("Descrita".utf8)))  // El texto no queda escondido en el archivo
    let datos = try leer(sin)
    #expect(datos.descripcion == "")
    #expect(datos.fecha == "11/11/2026" && datos.hora == "10:56:28")
    #expect(abs(datos.gps!.latitud - 69.6496) < 1e-3)
    #expect(pixeles(sin) == pixeles(jpegDeLaVersion1))
}

@Test func guardarSustituyeLaDescripcionAntiguaSinPieDeFoto() throws {
    let nuevos = try conDescripcion(jpegDeLaVersion1, "Un barco atracado en el puerto")
    let texto = xmp(nuevos)
    #expect(texto.contains("Iptc4xmpExt:ArtworkContentDescription=\"Un barco atracado en el puerto\""))
    #expect(texto.contains("<rdf:li xml:lang=\"x-default\">Un barco atracado en el puerto</rdf:li>"))
    // ImageIO copiaba la descripción de EXIF al pie de foto (dc:description).
    #expect(!texto.contains("dc:description"))
    #expect(!nuevos.contains(Data("Descrita".utf8)))
    let datos = try leer(nuevos)
    #expect(datos.descripcion == "Un barco atracado en el puerto")
    #expect(datos.fecha == "11/11/2026")
    #expect(datos.gps != nil)
    #expect(pixeles(nuevos) == pixeles(jpegDeLaVersion1))
}

@Test(arguments: [UTType.jpeg, UTType.heic])
func guardarNoTocaLaImagenYSeVuelveALeer(tipo: UTType) throws {
    let url = try crearFoto(tipo: tipo, xmp: xmpDeApple, propiedades: propiedadesDeViaje())
    defer { try? FileManager.default.removeItem(at: url) }
    let antes = try Data(contentsOf: url)
    try guardarDescripcion("  Auroras boreales sobre el fiordo, con eñes y tildes  ", en: url)
    let despues = try Data(contentsOf: url)
    #expect(pixeles(despues) == pixeles(antes))
    let datos = leerMetadatos(url)
    #expect(datos.descripcion == "Auroras boreales sobre el fiordo, con eñes y tildes")
    #expect(datos.fecha == "11/11/2026")
    #expect(datos.gps != nil)
}

@Test func unaDescripcionVaciaLaQuita() throws {
    let url = try crearFoto(tipo: .jpeg, xmp: xmpDeApple, propiedades: propiedadesDeViaje())
    defer { try? FileManager.default.removeItem(at: url) }
    try guardarDescripcion("Primero esta", en: url)
    try guardarDescripcion("   ", en: url)
    #expect(leerMetadatos(url).descripcion == "")
    let texto = xmp(try Data(contentsOf: url))
    #expect(!texto.contains("ArtworkContentDescription"))
    #expect(!texto.contains("ExtDescrAccessibility"))
}

@Test func unPieDeFotoQueYaTeniaSeRespeta() throws {
    let conPie = """
    <x:xmpmeta xmlns:x="adobe:ns:meta/"><rdf:RDF xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#">\
    <rdf:Description rdf:about="" xmlns:dc="http://purl.org/dc/elements/1.1/">\
    <dc:description><rdf:Alt><rdf:li xml:lang="x-default">Vacaciones 2026</rdf:li></rdf:Alt></dc:description>\
    </rdf:Description></rdf:RDF></x:xmpmeta>
    """
    let url = try crearFoto(tipo: .jpeg, xmp: conPie, propiedades: [:])
    defer { try? FileManager.default.removeItem(at: url) }
    try guardarDescripcion("Un fiordo", en: url)
    let texto = xmp(try Data(contentsOf: url))
    #expect(texto.contains("Vacaciones 2026"))
    #expect(leerMetadatos(url).descripcion == "Un fiordo")
}

@Test func unArchivoQueNoEsFotoNoSeToca() {
    #expect(throws: ErrorGuardado.ilegible) { try conDescripcion(Data("no es una foto".utf8), "x") }
}

/// Las etiquetas del Finder y otros datos del archivo van en atributos extendidos.
func atributo(_ nombre: String, de url: URL) -> String? {
    var bufer = [UInt8](repeating: 0, count: 256)
    let largo = getxattr(url.path, nombre, &bufer, bufer.count, 0, 0)
    return largo < 0 ? nil : String(decoding: bufer[0..<largo], as: UTF8.self)
}

@Test func guardarConservaLosAtributosYLaFechaDeCreacion() throws {
    var url = try crearFoto(tipo: .jpeg, xmp: xmpDeApple, propiedades: [:])
    defer { try? FileManager.default.removeItem(at: url) }
    let creacion = Date(timeIntervalSince1970: 1_700_000_000)
    try FileManager.default.setAttributes([.creationDate: creacion], ofItemAtPath: url.path)
    #expect(setxattr(url.path, "es.fotodesc.prueba", "Viaje", 5, 0, 0) == 0)

    try guardarDescripcion("Un fiordo", en: url)

    url.removeAllCachedResourceValues()
    #expect(atributo("es.fotodesc.prueba", de: url) == "Viaje")
    #expect(try url.resourceValues(forKeys: [.creationDateKey]).creationDate == creacion)
    #expect(leerMetadatos(url).descripcion == "Un fiordo")
}
