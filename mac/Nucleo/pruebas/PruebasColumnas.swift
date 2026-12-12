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

@Test func titulosIgualesQueEnWindows() {
    #expect(Columna.allCases.map(\.titulo) == ["Nombre", "Descripción", "Fecha", "Hora", "Ubicación"])
}

@Test func textosConDatos() {
    #expect(Textos.describiendo("IMG_0311.heic") == "Describiendo IMG_0311.heic")
    #expect(Textos.probando("Google Gemini") == "Probando Google Gemini")
    #expect(Textos.conexionCorrecta("Google Gemini") == "Conexión correcta, Google Gemini")
    #expect(Textos.descripcionGuardada("IMG_0311.heic") == "Descripción guardada, IMG_0311.heic")
    #expect(Textos.noSeGuardo(ErrorGuardado.ilegible)
            == "No se pudo guardar la descripción: el archivo no es una foto que se pueda leer.")
}
