import Foundation
import ImageIO
import Security
import Testing
import UniformTypeIdentifiers
@testable import Nucleo

/// Transporte simulado: guarda la petición y responde lo que se le diga.
final class TransporteFalso: Transporte, @unchecked Sendable {
    var peticion: URLRequest?
    let respuesta: Result<(Int, String), URLError>

    init(_ estado: Int = 200, _ cuerpo: String = "") { respuesta = .success((estado, cuerpo)) }
    init(error: URLError.Code) { respuesta = .failure(URLError(error)) }

    func enviar(_ peticion: URLRequest) async throws -> (Data, HTTPURLResponse) {
        self.peticion = peticion
        let (estado, cuerpo) = try respuesta.get()
        return (Data(cuerpo.utf8), HTTPURLResponse(url: peticion.url!, statusCode: estado,
                                                   httpVersion: nil, headerFields: nil)!)
    }

    var cuerpo: [String: Any] {
        (try? JSONSerialization.jsonObject(with: peticion?.httpBody ?? Data())) as? [String: Any] ?? [:]
    }
}

let jpegMinimo = jpegDePrueba()

@Test func losMensajesSonLosDeWindowsSalvoDondePonerLaClave() {
    let gemini = AjustesIA(idProveedor: "gemini")
    #expect(mensaje(ErrorIA(.sinClave), ajustes: gemini) == "Falta la clave de Google Gemini. Ponla en Ajustes.")
    #expect(mensaje(ErrorIA(.clave), ajustes: gemini) == "La clave de Google Gemini no es válida.")
    #expect(mensaje(ErrorIA(.modelo), ajustes: gemini) == "El modelo gemini-3.5-flash-lite no existe en Google Gemini.")
    #expect(mensaje(ErrorIA(.conexion), ajustes: AjustesIA(idProveedor: "ollama"))
            == "No se puede conectar con Ollama. Comprueba que está abierto.")
    #expect(mensaje(ErrorIA(.otro), ajustes: gemini) == "No se pudo describir la foto: error desconocido")
}

@Test func clasificaLasRespuestasHTTP() {
    #expect(tipoPorEstadoHTTP(401) == .clave)
    #expect(tipoPorEstadoHTTP(400, cuerpo: "API key not valid") == .clave)
    #expect(tipoPorEstadoHTTP(400, cuerpo: "otra cosa") == .otro)
    #expect(tipoPorEstadoHTTP(404) == .modelo)
    #expect(tipoPorEstadoHTTP(429) == .limite)
    #expect(tipoPorEstadoHTTP(504) == .tiempo)
}

@Test func elModeloYLaDireccionEfectivos() {
    #expect(AjustesIA(idProveedor: "gemini", modelo: "  ").modeloEfectivo == "gemini-3.5-flash-lite")
    #expect(AjustesIA(idProveedor: "ollama", url: "http://otro:1234/v1").urlEfectiva == "http://otro:1234/v1")
    // La dirección solo se puede cambiar en los servicios locales.
    #expect(AjustesIA(idProveedor: "openai", url: "http://otro").urlEfectiva == "https://api.openai.com/v1")
    #expect(AjustesIA(idProveedor: "no-existe").proveedor.id == "openai")
}

@Test func peticionCompatibleConOpenAI() async throws {
    let transporte = TransporteFalso(200, #"{"choices":[{"message":{"content":" Un fiordo. "}}]}"#)
    let texto = try await pedirTexto(ajustes: AjustesIA(idProveedor: "gemini"), clave: "secreta",
                                     texto: "Describe", jpeg: jpegMinimo, transporte: transporte)
    #expect(texto == "Un fiordo.")
    let peticion = try #require(transporte.peticion)
    #expect(peticion.url?.absoluteString == "https://generativelanguage.googleapis.com/v1beta/openai/chat/completions")
    #expect(peticion.value(forHTTPHeaderField: "Authorization") == "Bearer secreta")
    #expect(transporte.cuerpo["model"] as? String == "gemini-3.5-flash-lite")
    #expect(transporte.cuerpo["reasoning_effort"] == nil)
    #expect(transporte.cuerpo["max_tokens"] == nil)
}

@Test func ollamaNoMandaClave() async throws {
    let transporte = TransporteFalso(200, #"{"choices":[{"message":{"content":"Hola"}}]}"#)
    _ = try await pedirTexto(ajustes: AjustesIA(idProveedor: "ollama"), clave: "", texto: "x",
                             jpeg: jpegMinimo, transporte: transporte)
    #expect(transporte.peticion?.value(forHTTPHeaderField: "Authorization") == nil)
    #expect(transporte.peticion?.url?.absoluteString == "http://localhost:11434/v1/chat/completions")
}

@Test func peticionAClaude() async throws {
    let respuesta = #"{"content":[{"type":"thinking","thinking":""},{"type":"text","text":"Un barco."}],"stop_reason":"end_turn"}"#
    let transporte = TransporteFalso(200, respuesta)
    let texto = try await pedirTexto(ajustes: AjustesIA(idProveedor: "claude"), clave: "sk-ant",
                                     texto: "Describe", jpeg: jpegMinimo, transporte: transporte)
    #expect(texto == "Un barco.")
    let peticion = try #require(transporte.peticion)
    #expect(peticion.url?.absoluteString == "https://api.anthropic.com/v1/messages")
    #expect(peticion.value(forHTTPHeaderField: "x-api-key") == "sk-ant")
    #expect(peticion.value(forHTTPHeaderField: "anthropic-version") == "2026-10-21")
    #expect(transporte.cuerpo["model"] as? String == "claude-haiku-5-5")
    #expect(transporte.cuerpo["max_tokens"] as? Int == 16000)
    // Haiku no tiene recuperación en el servidor.
    #expect(transporte.cuerpo["fallbacks"] == nil)
    #expect(peticion.value(forHTTPHeaderField: "anthropic-beta") == nil)
    let mensajes = transporte.cuerpo["messages"] as? [[String: Any]]
    let bloques = mensajes?.first?["content"] as? [[String: Any]]
    #expect(bloques?.first?["type"] as? String == "image")
}

@Test func sonnetYOpusLlevanRecuperacion() async throws {
    let transporte = TransporteFalso(200, #"{"content":[{"type":"text","text":"Ok"}]}"#)
    _ = try await pedirTexto(ajustes: AjustesIA(idProveedor: "claude", modelo: "claude-sonnet-5-5"),
                             clave: "sk-ant", texto: "x", jpeg: jpegMinimo, transporte: transporte)
    #expect(transporte.cuerpo["fallbacks"] as? String == "default")
    #expect(transporte.peticion?.value(forHTTPHeaderField: "anthropic-beta") == "server-side-fallback-2026-07-01")
}

@Test func claudeSeNiega() async {
    let transporte = TransporteFalso(200, #"{"content":[],"stop_reason":"refusal"}"#)
    await #expect(throws: ErrorIA(.otro, "el servicio no ha querido describir esta foto.")) {
        try await pedirTexto(ajustes: AjustesIA(idProveedor: "claude"), clave: "k", texto: "x",
                             jpeg: jpegMinimo, transporte: transporte)
    }
}

@Test func sinClaveNoSeEnviaNada() async {
    let transporte = TransporteFalso()
    await #expect(throws: ErrorIA(.sinClave)) {
        try await pedirTexto(ajustes: AjustesIA(idProveedor: "openai"), clave: "  ", texto: "x",
                             jpeg: jpegMinimo, transporte: transporte)
    }
    #expect(transporte.peticion == nil)
}

@Test func erroresDeRed() async {
    let ajustes = AjustesIA(idProveedor: "openai")
    await #expect(throws: ErrorIA(.tiempo)) {
        try await pedirTexto(ajustes: ajustes, clave: "k", texto: "x", jpeg: jpegMinimo,
                             transporte: TransporteFalso(error: .timedOut))
    }
    await #expect(throws: CancellationError.self) {
        try await pedirTexto(ajustes: ajustes, clave: "k", texto: "x", jpeg: jpegMinimo,
                             transporte: TransporteFalso(error: .cancelled))
    }
    do {
        _ = try await pedirTexto(ajustes: ajustes, clave: "k", texto: "x", jpeg: jpegMinimo,
                                 transporte: TransporteFalso(error: .notConnectedToInternet))
        Issue.record("Debía fallar")
    } catch let error as ErrorIA {
        #expect(error.tipo == .conexion)
    } catch { Issue.record("Error inesperado: \(error)") }
}

@Test func respuestaVaciaEsUnError() async {
    await #expect(throws: ErrorIA(.otro, "la respuesta llegó vacía.")) {
        try await pedirTexto(ajustes: AjustesIA(idProveedor: "openai"), clave: "k", texto: "x", jpeg: jpegMinimo,
                             transporte: TransporteFalso(200, #"{"choices":[{"message":{"content":"  "}}]}"#))
    }
}

@Test func laClaveMalaSeReconoce() async {
    do {
        _ = try await pedirTexto(ajustes: AjustesIA(idProveedor: "openai"), clave: "k", texto: "x", jpeg: jpegMinimo,
                                 transporte: TransporteFalso(401, #"{"error":"invalid"}"#))
        Issue.record("Debía fallar")
    } catch let error as ErrorIA {
        #expect(error.tipo == .clave)
    } catch { Issue.record("Error inesperado: \(error)") }
}

@Test func laInstruccionNombraElLugarSiSeSabe() {
    #expect(instruccionPara() == instruccion)
    #expect(instruccionPara(lugar: "Tromsø, Noruega").hasSuffix(
        "La foto se hizo en Tromsø, Noruega; nómbralo solo si ayuda a entender lo que se ve."))
}

// MARK: - Imagen que se envía

func tamano(_ jpeg: Data) -> (Int, Int) {
    let origen = CGImageSourceCreateWithData(jpeg as CFData, nil)!
    let propiedades = CGImageSourceCopyPropertiesAtIndex(origen, 0, nil) as! [String: Any]
    return (propiedades["PixelWidth"] as! Int, propiedades["PixelHeight"] as! Int)
}

@Test func laFotoSeReduceYSeGiraSegunSuOrientacion() throws {
    // 3000×2000 con orientación 6 (girada 90°): se debe enviar en vertical.
    let lienzo = CGContext(data: nil, width: 3000, height: 2000, bitsPerComponent: 8, bytesPerRow: 0,
                           space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    let salida = NSMutableData()
    let destino = CGImageDestinationCreateWithData(salida as CFMutableData, UTType.heic.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(destino, lienzo.makeImage()!, [kCGImagePropertyOrientation: 6] as CFDictionary)
    #expect(CGImageDestinationFinalize(destino))

    let jpeg = try #require(jpegParaIA(salida as Data))
    #expect(jpeg.starts(with: [0xFF, 0xD8]))
    let (ancho, alto) = tamano(jpeg)
    #expect(alto == ladoMaximoIA)
    #expect(ancho < alto)
}

@Test func laTransparenciaQuedaBlanca() throws {
    let lienzo = CGContext(data: nil, width: 10, height: 10, bitsPerComponent: 8, bytesPerRow: 0,
                           space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    lienzo.clear(CGRect(x: 0, y: 0, width: 10, height: 10))
    let salida = NSMutableData()
    let destino = CGImageDestinationCreateWithData(salida as CFMutableData, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(destino, lienzo.makeImage()!, nil)
    #expect(CGImageDestinationFinalize(destino))

    let jpeg = try #require(jpegParaIA(salida as Data))
    let imagen = CGImageSourceCreateImageAtIndex(CGImageSourceCreateWithData(jpeg as CFData, nil)!, 0, nil)!
    let bytes = [UInt8](imagen.dataProvider!.data! as Data)
    #expect(bytes[0] > 250 && bytes[1] > 250 && bytes[2] > 250)
}

@Test func loQueNoEsUnaFotoNoSePrepara() {
    #expect(jpegParaIA(Data("texto".utf8)) == nil)
}

// MARK: - Llavero

/// Desde un proceso sin sesión gráfica (por ejemplo, lanzado por un agente) el Llavero
/// responde errSecInteractionNotAllowed a todo. Entonces la prueba no puede hacerse.
let llaveroDisponible: Bool = {
    let consulta: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                   kSecAttrService as String: "FotoDesc.pruebas.sonda",
                                   kSecAttrAccount as String: UUID().uuidString]
    var nuevo = consulta
    nuevo[kSecValueData as String] = Data("x".utf8)
    let estado = SecItemAdd(nuevo as CFDictionary, nil)
    SecItemDelete(consulta as CFDictionary)
    return estado != errSecInteractionNotAllowed
}()

@Test(.enabled(if: llaveroDisponible, "El Llavero no admite operaciones desde este proceso"))
func elLlaveroGuardaCambiaYBorra() throws {
    let llavero = Llavero(servicio: "FotoDesc.pruebas.\(UUID().uuidString)")
    #expect(llavero.leer("gemini") == "")
    try llavero.guardar(" primera ", en: "gemini")
    #expect(llavero.leer("gemini") == "primera")
    try llavero.guardar("segunda", en: "gemini")
    #expect(llavero.leer("gemini") == "segunda")
    #expect(llavero.leer("claude") == "")
    try llavero.guardar("", en: "gemini")
    #expect(llavero.leer("gemini") == "")
    try llavero.guardar("", en: "gemini")  // Borrar lo que no está no es un error
}

@Test func gemini38FlashPideRazonamientoBajo() async throws {
    let transporte = TransporteFalso(200, #"{"choices":[{"message":{"content":"Hola"}}]}"#)
    _ = try await pedirTexto(ajustes: AjustesIA(idProveedor: "gemini", modelo: "gemini-3.8-flash"), clave: "c",
                             texto: "x", jpeg: jpegMinimo, transporte: transporte)
    #expect(transporte.cuerpo["reasoning_effort"] as? String == "low")
}
