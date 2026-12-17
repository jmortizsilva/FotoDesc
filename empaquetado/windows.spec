# Configuración de PyInstaller para la versión portable de Windows.
# Se genera con: pyinstaller --noconfirm empaquetado/windows.spec
# El resultado es la carpeta dist/FotoDesc, con FotoDesc.exe y la subcarpeta _internal.
import os

from PyInstaller.utils.hooks import collect_data_files

raiz = os.path.dirname(SPECPATH)

# accessible_output2 carga sus DLL (NVDA, JAWS...) desde
# <carpeta de datos del paquete>/accessible_output2/lib. Si no están, la app funciona
# pero no anuncia nada y no da ningún error: lo comprueba "fotodesc.py --comprobar".
datos = collect_data_files("accessible_output2", includes=["lib/*.dll"])

a = Analysis(
    [os.path.join(raiz, "fotodesc.py")],
    pathex=[raiz],
    datas=datos,
    # keyring elige el almacén de claves por entry points, que PyInstaller no sigue.
    hiddenimports=["keyring.backends.Windows"],
    excludes=["pytest"],
)
pyz = PYZ(a.pure)
exe = EXE(
    pyz,
    a.scripts,
    [],
    exclude_binaries=True,
    name="FotoDesc",
    console=False,
    upx=False,  # UPX hace que los antivirus desconfíen más del ejecutable
)
coll = COLLECT(exe, a.binaries, a.datas, name="FotoDesc", upx=False)
