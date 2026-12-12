import Foundation
import Nucleo

/// Ajustes que no son secretos, en las preferencias del sistema. Mismos nombres que en
/// Windows ("Servicio", "Modelo_<id>", "Direccion_<id>"). Las claves van en el Llavero.
struct Preferencias {
    var almacen: UserDefaults = .standard

    var idServicio: String {
        get { almacen.string(forKey: "Servicio") ?? idPredeterminado }
        nonmutating set { almacen.set(newValue, forKey: "Servicio") }
    }

    func ajustes(de id: String) -> AjustesIA {
        AjustesIA(idProveedor: id, modelo: almacen.string(forKey: "Modelo_" + id) ?? "",
                  url: almacen.string(forKey: "Direccion_" + id) ?? "")
    }

    var ajustesActivos: AjustesIA { ajustes(de: idServicio) }

    func guardarModelo(_ modelo: String, de id: String) { almacen.set(modelo, forKey: "Modelo_" + id) }
    func guardarDireccion(_ url: String, de id: String) { almacen.set(url, forKey: "Direccion_" + id) }
}
