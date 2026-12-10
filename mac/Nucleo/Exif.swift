import Foundation

/// La descripción que escribía FotoDesc 1.0: EXIF ImageDescription (etiqueta 270 del IFD0).
///
/// Se lee y se quita a mano porque ImageIO no la distingue de un pie de foto: la presenta
/// como dc:description e IPTC Caption y, al guardar, la copia al XMP como dc:description,
/// que Fotos muestra como pie de foto. Comprobado el 10/12/2026.
enum ExifAntiguo {
    static let etiquetaDescripcion: UInt16 = 270

    /// Posición del bloque TIFF (lo que hay tras "Exif\0\0") dentro de un JPEG.
    static func inicioTIFF(_ datos: [UInt8]) -> Int? {
        guard datos.count > 4, datos[0] == 0xFF, datos[1] == 0xD8 else { return nil }
        var i = 2
        while i + 4 <= datos.count, datos[i] == 0xFF {
            let marca = datos[i + 1]
            if marca == 0xDA { return nil }  // Empieza la imagen comprimida
            let largo = Int(datos[i + 2]) << 8 | Int(datos[i + 3])
            let cuerpo = i + 4
            if marca == 0xE1, cuerpo + 6 <= datos.count,
               Array(datos[cuerpo..<cuerpo + 6]) == Array("Exif\0\0".utf8) {
                return cuerpo + 6
            }
            i += 2 + largo
        }
        return nil
    }

    /// Lector de enteros con el orden de bytes del TIFF ("II" o "MM").
    struct Lector {
        let datos: [UInt8]
        let base: Int
        let intel: Bool

        init?(_ datos: [UInt8], base: Int) {
            guard base + 8 <= datos.count else { return nil }
            switch (datos[base], datos[base + 1]) {
            case (0x49, 0x49): intel = true
            case (0x4D, 0x4D): intel = false
            default: return nil
            }
            self.datos = datos
            self.base = base
        }

        func u16(_ desde: Int) -> Int? {
            let p = base + desde
            guard p >= base, p + 2 <= datos.count else { return nil }
            return intel ? Int(datos[p]) | Int(datos[p + 1]) << 8 : Int(datos[p]) << 8 | Int(datos[p + 1])
        }

        func u32(_ desde: Int) -> Int? {
            guard let a = u16(desde), let b = u16(desde + 2) else { return nil }
            return intel ? a | b << 16 : a << 16 | b
        }
    }

    /// Dónde está la entrada de la descripción en el IFD0.
    struct Entrada {
        let ifd: Int          // Inicio del IFD0, relativo al TIFF
        let numero: Int       // Entradas del IFD0
        let indice: Int       // Posición de la de la descripción
        let texto: Range<Int> // Bytes del texto, relativos al TIFF
    }

    static func buscar(_ lector: Lector) -> Entrada? {
        guard let ifd = lector.u32(4), let numero = lector.u16(ifd),
              lector.base + ifd + 2 + 12 * numero + 4 <= lector.datos.count else { return nil }
        for indice in 0..<numero {
            let entrada = ifd + 2 + 12 * indice
            guard lector.u16(entrada) == Int(etiquetaDescripcion),
                  let tipo = lector.u16(entrada + 2), tipo == 2,  // ASCII
                  let cuenta = lector.u32(entrada + 4) else { continue }
            let inicio = cuenta <= 4 ? entrada + 8 : (lector.u32(entrada + 8) ?? -1)
            guard inicio >= 0, lector.base + inicio + cuenta <= lector.datos.count else { return nil }
            return Entrada(ifd: ifd, numero: numero, indice: indice, texto: inicio..<inicio + cuenta)
        }
        return nil
    }

    /// La descripción de FotoDesc 1.0, o nil si el JPEG no la tiene.
    static func leerDescripcion(_ datos: Data) -> String? {
        let bytes = [UInt8](datos)
        guard let base = inicioTIFF(bytes), let lector = Lector(bytes, base: base),
              let entrada = buscar(lector) else { return nil }
        let texto = bytes[(base + entrada.texto.lowerBound)..<(base + entrada.texto.upperBound)]
            .prefix { $0 != 0 }
        let limpio = String(decoding: texto, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        return limpio.isEmpty ? nil : limpio
    }

    /// El JPEG sin la descripción de FotoDesc 1.0. Si no la tiene, lo devuelve igual.
    ///
    /// No se mueve ningún byte fuera del IFD0: se quita la entrada subiendo las que van
    /// detrás, se rellena con ceros el hueco que queda y el texto. Así siguen valiendo
    /// todas las posiciones del resto del EXIF (fecha, GPS, cámara...).
    static func quitarDescripcion(_ datos: Data) -> Data {
        var bytes = [UInt8](datos)
        guard let base = inicioTIFF(bytes), let lector = Lector(bytes, base: base),
              let entrada = buscar(lector) else { return datos }

        for i in entrada.texto { bytes[base + i] = 0 }

        let primera = base + entrada.ifd + 2
        let quitada = primera + 12 * entrada.indice
        let finEntradas = primera + 12 * entrada.numero
        // Sube las entradas siguientes y el puntero al siguiente IFD (4 bytes).
        bytes.replaceSubrange(quitada..<finEntradas + 4 - 12,
                              with: bytes[(quitada + 12)..<(finEntradas + 4)])
        for i in (finEntradas + 4 - 12)..<(finEntradas + 4) { bytes[i] = 0 }

        let numero = entrada.numero - 1
        let contador = base + entrada.ifd
        if lector.intel {
            bytes[contador] = UInt8(numero & 0xFF); bytes[contador + 1] = UInt8(numero >> 8)
        } else {
            bytes[contador] = UInt8(numero >> 8); bytes[contador + 1] = UInt8(numero & 0xFF)
        }
        return Data(bytes)
    }
}
