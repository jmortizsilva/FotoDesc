import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Los servicios reducen la imagen por su cuenta a un tamaño parecido; mandar la foto
/// entera solo hace la petición más lenta y puede pasar del límite de tamaño.
public let ladoMaximoIA = 1568

/// La foto lista para enviarla a la IA: JPEG, girada según su orientación, sobre fondo
/// blanco si tiene transparencia y con el lado mayor limitado. Sirve para HEIC y PNG,
/// que no todos los servicios aceptan.
public func jpegParaIA(_ datos: Data, ladoMaximo: Int = ladoMaximoIA, calidad: Double = 0.85) -> Data? {
    guard let origen = CGImageSourceCreateWithData(datos as CFData, nil) else { return nil }
    let opciones = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                    kCGImageSourceCreateThumbnailWithTransform: true,
                    kCGImageSourceThumbnailMaxPixelSize: ladoMaximo] as CFDictionary
    guard let reducida = CGImageSourceCreateThumbnailAtIndex(origen, 0, opciones) else { return nil }

    // Se pinta sobre blanco en sRGB: un JPEG no tiene transparencia y, sin fondo, las
    // zonas transparentes saldrían negras.
    let ancho = reducida.width, alto = reducida.height
    guard let espacio = CGColorSpace(name: CGColorSpace.sRGB),
          let lienzo = CGContext(data: nil, width: ancho, height: alto, bitsPerComponent: 8,
                                 bytesPerRow: 0, space: espacio,
                                 bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
    lienzo.setFillColor(red: 1, green: 1, blue: 1, alpha: 1)
    lienzo.fill(CGRect(x: 0, y: 0, width: ancho, height: alto))
    lienzo.draw(reducida, in: CGRect(x: 0, y: 0, width: ancho, height: alto))
    guard let plana = lienzo.makeImage() else { return nil }

    let salida = NSMutableData()
    guard let destino = CGImageDestinationCreateWithData(salida as CFMutableData,
                                                         UTType.jpeg.identifier as CFString, 1, nil)
    else { return nil }
    CGImageDestinationAddImage(destino, plana, [kCGImageDestinationLossyCompressionQuality: calidad] as CFDictionary)
    return CGImageDestinationFinalize(destino) ? salida as Data : nil
}

/// Una imagen blanca pequeña para "Probar": comprueba clave, modelo y que el modelo acepta imágenes.
public func jpegDePrueba() -> Data {
    let lienzo = CGContext(data: nil, width: 64, height: 64, bitsPerComponent: 8, bytesPerRow: 0,
                           space: CGColorSpace(name: CGColorSpace.sRGB)!,
                           bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    lienzo.setFillColor(red: 1, green: 1, blue: 1, alpha: 1)
    lienzo.fill(CGRect(x: 0, y: 0, width: 64, height: 64))
    let salida = NSMutableData()
    let destino = CGImageDestinationCreateWithData(salida as CFMutableData, UTType.jpeg.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(destino, lienzo.makeImage()!, nil)
    CGImageDestinationFinalize(destino)
    return salida as Data
}
