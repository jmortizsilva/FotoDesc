// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "FotoDesc",
    platforms: [.macOS(.v14)],
    targets: [
        // Lógica pura: metadatos, textos y decisiones. Se prueba con `swift test`.
        .target(name: "Nucleo", path: "Nucleo", exclude: ["pruebas"]),
        .testTarget(name: "NucleoPruebas", dependencies: ["Nucleo"], path: "Nucleo/pruebas"),
        // Prototipo de la tabla para probar VoiceOver. Se empaqueta con herramientas/crear_app.sh.
        .executableTarget(name: "PrototipoTabla", dependencies: ["Nucleo"], path: "PrototipoTabla"),
    ]
)
