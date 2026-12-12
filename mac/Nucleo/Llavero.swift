import Foundation
import Security

/// Claves de los servicios en el Llavero de macOS. Cada servicio es una cuenta dentro
/// del elemento "FotoDesc" (el mismo nombre que usa la versión de Windows en su almacén).
public struct Llavero: Sendable {
    public let servicio: String

    public init(servicio: String = "FotoDesc") {
        self.servicio = servicio
    }

    private func consulta(_ cuenta: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: servicio,
         kSecAttrAccount as String: cuenta]
    }

    /// La clave guardada, o cadena vacía.
    public func leer(_ cuenta: String) -> String {
        var busqueda = consulta(cuenta)
        busqueda[kSecReturnData as String] = true
        busqueda[kSecMatchLimit as String] = kSecMatchLimitOne
        var resultado: AnyObject?
        guard SecItemCopyMatching(busqueda as CFDictionary, &resultado) == errSecSuccess,
              let datos = resultado as? Data else { return "" }
        return String(decoding: datos, as: UTF8.self)
    }

    public struct ErrorLlavero: Error, Equatable {
        public let estado: OSStatus
    }

    /// Guarda la clave; si llega vacía, la borra.
    public func guardar(_ clave: String, en cuenta: String) throws {
        let clave = clave.trimmingCharacters(in: .whitespacesAndNewlines)
        if clave.isEmpty {
            let estado = SecItemDelete(consulta(cuenta) as CFDictionary)
            guard estado == errSecSuccess || estado == errSecItemNotFound else { throw ErrorLlavero(estado: estado) }
            return
        }
        let datos = Data(clave.utf8)
        var estado = SecItemUpdate(consulta(cuenta) as CFDictionary,
                                   [kSecValueData as String: datos] as CFDictionary)
        if estado == errSecItemNotFound {
            var nuevo = consulta(cuenta)
            nuevo[kSecValueData as String] = datos
            estado = SecItemAdd(nuevo as CFDictionary, nil)
        }
        guard estado == errSecSuccess else { throw ErrorLlavero(estado: estado) }
    }
}
