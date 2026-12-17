"""Punto de entrada de FotoDesc."""
import os
import sys

import wx

from ia import claves
from interfaz.configuracion import config
from interfaz.dialogos import DialogoAyuda
from interfaz.ventana_principal import VentanaPrincipal


def main():
    app = wx.App(False)
    # Da nombre a la carpeta de datos (en Windows, %APPDATA%\FotoDesc).
    app.SetAppName("FotoDesc")
    # "ShowHelpOnStartup" y "OpenAI_API_Key" son los nombres de la versión 1.0: se
    # mantienen para no perder las preferencias de quien ya la usaba.
    preferencias = config()
    claves.migrar_clave_antigua(preferencias.Read("OpenAI_API_Key", ""),
                                lambda: preferencias.DeleteEntry("OpenAI_API_Key"))
    ventana = VentanaPrincipal(None)
    ventana.Show()
    if preferencias.ReadBool("ShowHelpOnStartup", True):
        dlg = DialogoAyuda(ventana)
        dlg.ShowModal()
        dlg.Destroy()
    app.MainLoop()


def comprobar_paquete():
    """Fallos de las piezas que PyInstaller puede dejarse fuera sin que la app avise.

    La usa el flujo de GitHub Actions con "FotoDesc.exe --comprobar fichero": el
    ejecutable no tiene consola, así que el resultado va a un fichero.
    """
    fallos = []
    try:
        from accessible_output2.outputs.nvda import NVDA
        NVDA()  # Carga la DLL de NVDA aunque NVDA no esté abierto
    except Exception as e:
        fallos.append(f"accessible_output2: {e!r}")
    try:
        import keyring
        almacen = type(keyring.get_keyring()).__module__
        if "Windows" not in almacen:
            fallos.append(f"keyring usa {almacen}, no el almacén de Windows")
    except Exception as e:
        fallos.append(f"keyring: {e!r}")
    try:
        from PIL import Image
        import pillow_heif
        pillow_heif.register_heif_opener()
        if ".heic" not in Image.registered_extensions():
            fallos.append("pillow_heif no registra .heic")
    except Exception as e:
        fallos.append(f"pillow_heif: {e!r}")
    try:
        import anthropic  # noqa: F401
        import certifi
        if not os.path.exists(certifi.where()):
            fallos.append("falta el fichero de certificados de certifi")
    except Exception as e:
        fallos.append(f"anthropic o certifi: {e!r}")
    return fallos


if __name__ == "__main__":
    if len(sys.argv) == 3 and sys.argv[1] == "--comprobar":
        fallos = comprobar_paquete()
        with open(sys.argv[2], "w", encoding="utf-8") as f:
            f.write("\n".join(fallos) or "Todo bien")
        sys.exit(1 if fallos else 0)
    main()
