import Foundation

/// Lo que envía las peticiones. En la app es URLSession; en las pruebas, uno simulado.
public protocol Transporte: Sendable {
    func enviar(_ peticion: URLRequest) async throws -> (Data, HTTPURLResponse)
}

extension URLSession: Transporte {
    public func enviar(_ peticion: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let (datos, respuesta) = try await data(for: peticion)
        guard let http = respuesta as? HTTPURLResponse else { throw URLError(.badServerResponse) }
        return (datos, http)
    }
}

public let segundosDeEspera: TimeInterval = 60

// MARK: - Compatible con OpenAI (OpenAI, Gemini, Groq, OpenRouter, Ollama)

/// Modelos que razonan mucho por defecto y no dejan apagarlo: se les pide el mínimo
/// que admiten. Con su valor por defecto («medium»), gemini-3.8-flash tardaba más de
/// 20 segundos incluso en la prueba de conexión. No admite «minimal».
let esfuerzoRazonamiento: [String: String] = ["gemini-3.8-flash": "low"]

func peticionOpenAI(url: String, clave: String, modelo: String, texto: String, jpeg: Data) throws -> URLRequest {
    guard let destino = URL(string: url.trimmingCharacters(in: CharacterSet(charactersIn: "/")) + "/chat/completions")
    else { throw ErrorIA(.conexion, "la dirección no es válida.") }
    var peticion = URLRequest(url: destino, timeoutInterval: segundosDeEspera)
    peticion.httpMethod = "POST"
    peticion.setValue("application/json", forHTTPHeaderField: "Content-Type")
    if !clave.isEmpty { peticion.setValue("Bearer " + clave, forHTTPHeaderField: "Authorization") }
    // Sin max_tokens: los modelos con razonamiento lo rechazan o gastan el límite
    // pensando y devuelven texto vacío. La longitud la marca la instrucción.
    var cuerpo: [String: Any] = [
        "model": modelo,
        "messages": [[
            "role": "user",
            "content": [
                ["type": "text", "text": texto],
                ["type": "image_url", "image_url": ["url": "data:image/jpeg;base64," + jpeg.base64EncodedString()]],
            ],
        ]],
    ]
    if let esfuerzo = esfuerzoRazonamiento[modelo] { cuerpo["reasoning_effort"] = esfuerzo }
    peticion.httpBody = try JSONSerialization.data(withJSONObject: cuerpo)
    return peticion
}

func textoOpenAI(_ datos: Data) throws -> String {
    let json = try? JSONSerialization.jsonObject(with: datos) as? [String: Any]
    let opciones = json?["choices"] as? [[String: Any]]
    let mensaje = opciones?.first?["message"] as? [String: Any]
    let texto = (mensaje?["content"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    guard !texto.isEmpty else { throw ErrorIA(.otro, "la respuesta llegó vacía.") }
    return texto
}

// MARK: - Claude (Messages API, sin SDK: no hay uno oficial para Swift)

let versionAnthropic = "2026-10-21"
/// Modelos con recuperación en el servidor: si el modelo se niega, la API repite la
/// petición con otro. Haiku no la tiene.
let modelosConRecuperacion: Set<String> = ["claude-opus-5-5", "claude-sonnet-5-5"]

func peticionClaude(url: String, clave: String, modelo: String, texto: String, jpeg: Data) throws -> URLRequest {
    guard let destino = URL(string: url + "/messages") else { throw ErrorIA(.conexion, "la dirección no es válida.") }
    var peticion = URLRequest(url: destino, timeoutInterval: segundosDeEspera)
    peticion.httpMethod = "POST"
    peticion.setValue("application/json", forHTTPHeaderField: "content-type")
    peticion.setValue(clave, forHTTPHeaderField: "x-api-key")
    peticion.setValue(versionAnthropic, forHTTPHeaderField: "anthropic-version")
    var cuerpo: [String: Any] = [
        "model": modelo,
        // Incluye lo que el modelo razona antes de contestar: con poco margen la
        // respuesta se corta.
        "max_tokens": 16000,
        "messages": [[
            "role": "user",
            "content": [
                ["type": "image", "source": ["type": "base64", "media_type": "image/jpeg",
                                             "data": jpeg.base64EncodedString()]],
                ["type": "text", "text": texto],
            ],
        ]],
    ]
    if modelosConRecuperacion.contains(modelo) {
        peticion.setValue("server-side-fallback-2026-07-01", forHTTPHeaderField: "anthropic-beta")
        cuerpo["fallbacks"] = "default"
    }
    peticion.httpBody = try JSONSerialization.data(withJSONObject: cuerpo)
    return peticion
}

func textoClaude(_ datos: Data) throws -> String {
    let json = try? JSONSerialization.jsonObject(with: datos) as? [String: Any]
    if json?["stop_reason"] as? String == "refusal" {
        throw ErrorIA(.otro, "el servicio no ha querido describir esta foto.")
    }
    let bloques = json?["content"] as? [[String: Any]] ?? []
    let texto = bloques.filter { $0["type"] as? String == "text" }
        .compactMap { $0["text"] as? String }.joined()
        .trimmingCharacters(in: .whitespacesAndNewlines)
    guard !texto.isEmpty else { throw ErrorIA(.otro, "la respuesta llegó vacía.") }
    return texto
}

// MARK: - Envío

/// Envía la instrucción y la foto al servicio elegido y devuelve el texto.
/// Lanza ErrorIA, o CancellationError si se cancela.
public func pedirTexto(ajustes: AjustesIA, clave: String, texto: String, jpeg: Data,
                       transporte: Transporte = URLSession.shared) async throws -> String {
    let proveedor = ajustes.proveedor
    let clave = clave.trimmingCharacters(in: .whitespacesAndNewlines)
    if proveedor.necesitaClave && clave.isEmpty { throw ErrorIA(.sinClave) }

    let peticion = switch proveedor.tipo {
    case .anthropic: try peticionClaude(url: ajustes.urlEfectiva, clave: clave, modelo: ajustes.modeloEfectivo,
                                        texto: texto, jpeg: jpeg)
    case .compatibleOpenAI: try peticionOpenAI(url: ajustes.urlEfectiva, clave: clave, modelo: ajustes.modeloEfectivo,
                                               texto: texto, jpeg: jpeg)
    }

    let datos: Data, respuesta: HTTPURLResponse
    do {
        (datos, respuesta) = try await transporte.enviar(peticion)
    } catch let error as URLError {
        switch error.code {
        case .cancelled: throw CancellationError()
        case .timedOut: throw ErrorIA(.tiempo)
        default: throw ErrorIA(.conexion, error.localizedDescription)
        }
    }

    guard respuesta.statusCode == 200 else {
        let cuerpo = String(decoding: datos.prefix(300), as: UTF8.self)
        throw ErrorIA(tipoPorEstadoHTTP(respuesta.statusCode, cuerpo: cuerpo),
                      "código \(respuesta.statusCode). \(cuerpo)")
    }
    return switch proveedor.tipo {
    case .anthropic: try textoClaude(datos)
    case .compatibleOpenAI: try textoOpenAI(datos)
    }
}

/// Describe una foto: la prepara y la envía con la instrucción.
public func describirFoto(_ url: URL, ajustes: AjustesIA, clave: String, lugar: String = "",
                          transporte: Transporte = URLSession.shared) async throws -> String {
    let datos: Data
    do { datos = try Data(contentsOf: url) } catch {
        throw ErrorIA(.otro, "no se pudo abrir la foto (\(error.localizedDescription)).")
    }
    guard let jpeg = jpegParaIA(datos) else { throw ErrorIA(.otro, "no se pudo leer la foto.") }
    return try await pedirTexto(ajustes: ajustes, clave: clave, texto: instruccionPara(lugar: lugar),
                                jpeg: jpeg, transporte: transporte)
}

/// "Probar": envía una imagen mínima.
public func probarServicio(ajustes: AjustesIA, clave: String,
                           transporte: Transporte = URLSession.shared) async throws {
    _ = try await pedirTexto(ajustes: ajustes, clave: clave, texto: instruccionPrueba,
                             jpeg: jpegDePrueba(), transporte: transporte)
}
