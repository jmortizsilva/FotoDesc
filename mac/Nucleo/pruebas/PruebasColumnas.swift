import Testing
@testable import Nucleo

@Test func fechaLegibleConMesEnLetra() {
    #expect(fechaLegible("16/04/2022") == "16 de abril de 2022")
    #expect(fechaLegible("01/12/2026") == "1 de diciembre de 2026")
}

@Test func fechaLegibleDejaTalCualLoQueNoEncaja() {
    #expect(fechaLegible("") == "")
    #expect(fechaLegible("16/13/2022") == "16/13/2022")
    #expect(fechaLegible("ayer") == "ayer")
}

@Test func ubicacionConComaDecimalYPuntoYComaEntreValores() {
    #expect(ubicacionLegible((40.812345, -2.103456)) == "40,8123; -2,1035")
    #expect(ubicacionLegible(nil) == "")
}

@Test func descripcionEnUnaSolaLinea() {
    let datos = Metadatos(descripcion: "Un barco.\nAtracado   en el puerto.")
    #expect(valorCelda(.descripcion, nombre: "a.jpg", datos: datos) == "Un barco. Atracado en el puerto.")
}

@Test func celdaVaciaSeLeeComoSinDatos() {
    #expect(textoAccesibleCelda("") == "sin datos")
    #expect(textoAccesibleCelda("  ") == "sin datos")
    #expect(textoAccesibleCelda("10:56:28") == "10:56:28")
}

@Test func titulosIgualesQueEnWindows() {
    #expect(Columna.allCases.map(\.titulo) == ["Nombre", "Descripción", "Fecha", "Hora", "Ubicación"])
}
