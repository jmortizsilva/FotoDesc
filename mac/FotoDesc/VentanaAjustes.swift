import AppKit
import Nucleo
import SwiftUI

/// Campo de texto con lista desplegable (NSComboBox): deja elegir un modelo de la lista
/// o escribir otro. SwiftUI no tiene uno equivalente en macOS 14.
struct CampoCombinado: NSViewRepresentable {
    @Binding var texto: String
    let opciones: [String]
    let etiqueta: String

    func makeNSView(context: Context) -> NSComboBox {
        let campo = NSComboBox()
        campo.usesDataSource = false
        campo.completes = true
        campo.delegate = context.coordinator
        campo.setAccessibilityLabel(etiqueta)
        return campo
    }

    func updateNSView(_ campo: NSComboBox, context: Context) {
        if campo.objectValues as? [String] != opciones {
            campo.removeAllItems()
            campo.addItems(withObjectValues: opciones)
        }
        if campo.stringValue != texto { campo.stringValue = texto }
    }

    func makeCoordinator() -> Coordinador { Coordinador(self) }

    final class Coordinador: NSObject, NSComboBoxDelegate {
        var padre: CampoCombinado
        init(_ padre: CampoCombinado) { self.padre = padre }

        func controlTextDidChange(_ aviso: Notification) {
            if let campo = aviso.object as? NSComboBox { padre.texto = campo.stringValue }
        }

        func comboBoxSelectionDidChange(_ aviso: Notification) {
            guard let campo = aviso.object as? NSComboBox, campo.indexOfSelectedItem >= 0,
                  let valor = campo.itemObjectValue(at: campo.indexOfSelectedItem) as? String else { return }
            padre.texto = valor
        }
    }
}

/// Ajustes de la IA. Como en las apps de Mac, no hay botones: cada cambio se guarda al
/// hacerlo, y la clave al salir de su campo (decidido por el usuario el 10/12/2026).
struct VentanaAjustes: View {
    private let preferencias = Preferencias()
    private let llavero = Llavero()

    @State private var idServicio = Preferencias().idServicio
    @State private var modelo = ""
    @State private var direccion = ""
    @State private var clave = ""
    @State private var claveGuardada = ""
    @State private var mostrarClave = false
    @State private var enCurso: TareaEnCurso?
    @State private var aviso: String?
    @FocusState private var enClave: Bool

    private var proveedor: Proveedor { buscarProveedor(idServicio) }

    var body: some View {
        Form {
            Picker("Servicio:", selection: $idServicio) {
                ForEach(proveedores) { Text($0.nombre).tag($0.id) }
            }
            LabeledContent("Modelo:") {
                CampoCombinado(texto: $modelo, opciones: proveedor.modelos, etiqueta: "Modelo")
            }
            Group {
                if mostrarClave {
                    TextField(proveedor.necesitaClave ? "Clave:" : "Clave (no hace falta):", text: $clave)
                } else {
                    SecureField(proveedor.necesitaClave ? "Clave:" : "Clave (no hace falta):", text: $clave)
                }
            }
            .focused($enClave)
            .onSubmit(guardarClave)
            .disabled(!proveedor.necesitaClave)
            Toggle("Mostrar clave", isOn: $mostrarClave)
                .disabled(!proveedor.necesitaClave)
            if proveedor.esLocal {
                TextField("Dirección:", text: $direccion)
            }
            HStack {
                Spacer()
                Button("Probar", action: probar).disabled(enCurso != nil)
            }
        }
        .padding(20)
        .frame(width: 520)
        .onAppear { cargar(idServicio) }
        .onDisappear(perform: guardarClave)
        .onChange(of: idServicio) { anterior, nuevo in
            guardarClave(de: anterior)
            preferencias.idServicio = nuevo
            cargar(nuevo)
        }
        .onChange(of: modelo) { _, valor in preferencias.guardarModelo(valor, de: idServicio) }
        .onChange(of: direccion) { _, valor in preferencias.guardarDireccion(valor, de: idServicio) }
        .onChange(of: enClave) { _, dentro in if !dentro { guardarClave() } }
        .sheet(item: $enCurso) { tarea in
            HojaProgreso(texto: tarea.texto) {
                enCurso?.tarea.cancel()
                enCurso = nil
            }
        }
        .alert(aviso ?? "", isPresented: Binding(get: { aviso != nil }, set: { if !$0 { aviso = nil } })) {
            Button("Aceptar") { aviso = nil }
        }
    }

    private func cargar(_ id: String) {
        let guardados = preferencias.ajustes(de: id)
        let proveedor = buscarProveedor(id)
        modelo = guardados.modelo.isEmpty ? proveedor.modelos[0] : guardados.modelo
        direccion = guardados.url.isEmpty ? proveedor.url : guardados.url
        claveGuardada = llavero.leer(id)
        clave = claveGuardada
    }

    private func guardarClave() { guardarClave(de: idServicio) }

    private func guardarClave(de id: String) {
        guard clave.trimmingCharacters(in: .whitespacesAndNewlines) != claveGuardada else { return }
        do {
            try llavero.guardar(clave, en: id)
            claveGuardada = clave.trimmingCharacters(in: .whitespacesAndNewlines)
        } catch {
            aviso = Textos.noSeGuardoLaClave(error)
        }
    }

    private func probar() {
        guardarClave()
        let ajustes = AjustesIA(idProveedor: idServicio, modelo: modelo, url: direccion)
        let nombre = proveedor.nombreCorto
        let claveEscrita = clave
        let tarea = Task {
            do {
                try await probarServicio(ajustes: ajustes, clave: claveEscrita)
                guard !Task.isCancelled else { return }
                enCurso = nil
                aviso = Textos.conexionCorrecta(nombre)
            } catch is CancellationError {
            } catch let error as ErrorIA {
                enCurso = nil
                aviso = mensaje(error, ajustes: ajustes)
            } catch {
                enCurso = nil
                aviso = mensaje(ErrorIA(.otro, error.localizedDescription), ajustes: ajustes)
            }
        }
        enCurso = TareaEnCurso(texto: Textos.probando(nombre), tarea: tarea)
    }
}
