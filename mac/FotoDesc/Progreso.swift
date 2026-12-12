import SwiftUI

/// Hoja de progreso con Cancelar, como la ventana de progreso de Windows.
struct HojaProgreso: View {
    let texto: String
    let cancelar: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Text(texto)
            ProgressView().progressViewStyle(.linear).accessibilityHidden(true)
            Button("Cancelar", role: .cancel, action: cancelar)
                .keyboardShortcut(.cancelAction)
        }
        .padding(24)
        .frame(width: 360)
    }
}

/// Una tarea en marcha con su texto de progreso.
struct TareaEnCurso: Identifiable {
    let id = UUID()
    let texto: String
    let tarea: Task<Void, Never>
}
