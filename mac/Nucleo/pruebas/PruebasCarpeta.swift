import Foundation
import Testing
@testable import Nucleo

@Test func anuncioConcuerdaElPlural() {
    #expect(anuncioCarpetaCargada(nombre: "Viajes", numeroFotos: 0) == "Viajes, sin fotos")
    #expect(anuncioCarpetaCargada(nombre: "Viajes", numeroFotos: 1) == "Viajes, 1 foto")
    #expect(anuncioCarpetaCargada(nombre: "Viajes", numeroFotos: 12) == "Viajes, 12 fotos")
}

@Test func soloFotosOrdenadasComoEnElFinder() throws {
    let carpeta = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: carpeta, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: carpeta) }
    for nombre in ["foto10.jpg", "foto2.HEIC", "notas.txt", ".oculta.jpg", "foto1.JPG"] {
        FileManager.default.createFile(atPath: carpeta.appendingPathComponent(nombre).path, contents: Data())
    }
    let nombres = try fotosDeCarpeta(carpeta).map(\.lastPathComponent)
    #expect(nombres == ["foto1.JPG", "foto2.HEIC", "foto10.jpg"])
}
