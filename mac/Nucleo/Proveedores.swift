import Foundation

/// Servicios de IA. Es la misma lista que en la versión de Windows (ia/proveedores.py).
public struct Proveedor: Equatable, Sendable, Identifiable {
    public enum Tipo: Sendable { case compatibleOpenAI, anthropic }

    public let id: String            // Nombre en las preferencias y en el Llavero
    public let nombre: String        // Lo que se ve en la lista
    public let nombreCorto: String   // Lo que se dice en los mensajes
    public let tipo: Tipo
    public let url: String
    public let modelos: [String]     // El primero es el predeterminado
    public let necesitaClave: Bool
    public let esLocal: Bool

    init(_ id: String, _ nombre: String, _ nombreCorto: String, _ tipo: Tipo, _ url: String,
         _ modelos: [String], necesitaClave: Bool = true, esLocal: Bool = false) {
        self.id = id
        self.nombre = nombre
        self.nombreCorto = nombreCorto
        self.tipo = tipo
        self.url = url
        self.modelos = modelos
        self.necesitaClave = necesitaClave
        self.esLocal = esLocal
    }
}

// Los nombres de modelo cambian a menudo: el campo Modelo deja escribir cualquiera.
public let proveedores: [Proveedor] = [
    Proveedor("openai", "OpenAI", "OpenAI", .compatibleOpenAI, "https://api.openai.com/v1",
              ["gpt-6-luna", "gpt-5-nano", "gpt-4o-mini"]),
    Proveedor("claude", "Claude", "Claude", .anthropic, "https://api.anthropic.com/v1",
              ["claude-haiku-5-5", "claude-sonnet-5-5", "claude-opus-5-5"]),
    Proveedor("gemini", "Google Gemini", "Google Gemini", .compatibleOpenAI,
              "https://generativelanguage.googleapis.com/v1beta/openai",
              ["gemini-3.5-flash-lite", "gemini-3.8-flash"]),
    Proveedor("groq", "Groq", "Groq", .compatibleOpenAI, "https://api.groq.com/openai/v1",
              ["qwen/qwen3.8-27b"]),
    Proveedor("openrouter", "OpenRouter", "OpenRouter", .compatibleOpenAI, "https://openrouter.ai/api/v1",
              ["google/gemma-4-31b-it:free", "nvidia/nemotron-3.5-super-vl:free"]),
    Proveedor("ollama", "Ollama (en este Mac)", "Ollama", .compatibleOpenAI, "http://localhost:11434/v1",
              ["qwen3-vl:8b", "gemma3:4b"], necesitaClave: false, esLocal: true),
]

public let idPredeterminado = "openai"

public func buscarProveedor(_ id: String) -> Proveedor {
    proveedores.first { $0.id == id } ?? proveedores.first { $0.id == idPredeterminado }!
}

/// Servicio, modelo y dirección elegidos. La clave va aparte, en el Llavero.
public struct AjustesIA: Equatable, Sendable {
    public var idProveedor: String
    public var modelo: String
    public var url: String  // Solo cuenta para servicios locales (Ollama)

    public init(idProveedor: String, modelo: String = "", url: String = "") {
        self.idProveedor = idProveedor
        self.modelo = modelo
        self.url = url
    }

    public var proveedor: Proveedor { buscarProveedor(idProveedor) }

    public var modeloEfectivo: String {
        let limpio = modelo.trimmingCharacters(in: .whitespaces)
        return limpio.isEmpty ? proveedor.modelos[0] : limpio
    }

    public var urlEfectiva: String {
        let limpia = url.trimmingCharacters(in: .whitespaces)
        return proveedor.esLocal && !limpia.isEmpty ? limpia : proveedor.url
    }
}

/// Instrucción para la IA. Igual que en Windows (ia/servicio.py).
public let instruccion = "Describe esta foto en español para una persona ciega: qué se ve, dónde "
    + "parece estar hecha y, si hay personas, qué hacen. Sin frases introductorias. "
    + "Como máximo, cinco frases."
public let instruccionPrueba = "Responde solo con la palabra OK."

/// Si se sabe dónde se hizo la foto, se le dice a la IA como dato, no para que lo repita:
/// en un interior cualquiera, nombrar el sitio no aporta.
public func instruccionPara(lugar: String = "") -> String {
    lugar.isEmpty ? instruccion
        : instruccion + " La foto se hizo en \(lugar); nómbralo solo si ayuda a entender lo que se ve."
}
