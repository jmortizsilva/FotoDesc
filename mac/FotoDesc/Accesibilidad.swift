import AppKit

/// Anuncio a VoiceOver con prioridad alta.
///
/// Se usa la notificación de AppKit desde la ventana: AccessibilityNotification de
/// SwiftUI no llegó a VoiceOver en la prueba del 10/12/2026.
@MainActor
func anunciar(_ texto: String) {
    NSAccessibility.post(element: NSApp.keyWindow ?? NSApp as Any,
                         notification: .announcementRequested,
                         userInfo: [.announcement: texto,
                                    .priority: NSAccessibilityPriorityLevel.high.rawValue])
}

/// Anuncia tras una pausa, para que VoiceOver termine de leer el control que recibe el
/// foco y no se corte el anuncio.
@MainActor
func anunciarDespues(_ texto: String, milisegundos: Int = 600) async {
    try? await Task.sleep(for: .milliseconds(milisegundos))
    anunciar(texto)
}
