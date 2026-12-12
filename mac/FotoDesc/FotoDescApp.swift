import SwiftUI

@main
struct FotoDescApp: App {
    @StateObject private var modelo = Modelo()

    var body: some Scene {
        Window("FotoDesc", id: "principal") {
            VentanaPrincipal(modelo: modelo)
        }
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Abrir carpeta…") { modelo.eligiendoCarpeta = true }
                    .keyboardShortcut("o")
            }
            CommandMenu("Foto") {
                Button("Obtener descripción") { modelo.obtenerDescripcion() }
                    .keyboardShortcut("d")
                    .disabled(modelo.fotoSeleccionada == nil || modelo.enCurso != nil)
            }
        }

        // Menú FotoDesc > Ajustes…, con Cmd+coma.
        Settings {
            VentanaAjustes()
                .navigationTitle("Ajustes")
        }
    }
}
