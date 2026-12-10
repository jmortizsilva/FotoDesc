#!/bin/zsh
# Compila un ejecutable del paquete y lo mete en una .app para abrirla como cualquier otra.
# Uso: herramientas/crear_app.sh PrototipoTabla
# La app queda en .build/apps/. Se firma solo para este Mac (firma ad hoc).
set -euo pipefail
cd "$(dirname "$0")/.."

producto=${1:?Falta el nombre del ejecutable}
swift build -c release --product "$producto"

app=".build/apps/$producto.app"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS"
cp ".build/release/$producto" "$app/Contents/MacOS/"
cat > "$app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key><string>$producto</string>
    <key>CFBundleIdentifier</key><string>com.jmortizsilva.fotodesc.$producto</string>
    <key>CFBundleName</key><string>FotoDesc</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>0.1</string>
    <key>CFBundleDevelopmentRegion</key><string>es</string>
    <key>LSMinimumSystemVersion</key><string>14.0</string>
    <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST
codesign --force --sign - "$app"
echo "$PWD/$app"
