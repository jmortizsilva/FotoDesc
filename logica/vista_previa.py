"""Imagen reducida para la vista previa de la ventana principal.

Se carga con Pillow y no con wx.Image porque wxPython no lee HEIC: con una foto del
iPhone daba "Unknown image data format" al seleccionarla (17/12/2026).
"""
from PIL import Image, ImageOps

# Registra el lector de HEIC si pillow-heif está instalado.
import logica.metadatos  # noqa: F401

LADO = 300


def a_rgb(imagen):
    """La imagen en RGB; lo transparente, sobre blanco (convertir sin más lo deja negro)."""
    if imagen.mode == "RGB":
        return imagen
    if imagen.mode in ("RGBA", "LA") or (imagen.mode == "P" and "transparency" in imagen.info):
        imagen = imagen.convert("RGBA")
        fondo = Image.new("RGB", imagen.size, "white")
        fondo.paste(imagen, mask=imagen.split()[-1])
        return fondo
    return imagen.convert("RGB")


def vista_previa(ruta, lado=LADO):
    """(ancho, alto, bytes RGB): girada según el EXIF y con el lado mayor limitado, sin deformar."""
    with Image.open(ruta) as imagen:
        imagen.draft("RGB", (lado, lado))  # En JPEG decodifica ya reducida: mucho más rápido
        imagen = a_rgb(ImageOps.exif_transpose(imagen))
        imagen.thumbnail((lado, lado))
        return imagen.width, imagen.height, imagen.tobytes()
