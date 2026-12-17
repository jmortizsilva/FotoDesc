import io

import piexif
import pytest
from PIL import Image

from logica.vista_previa import vista_previa


def guardar(tmp_path, nombre, imagen, **opciones):
    ruta = tmp_path / nombre
    imagen.save(ruta, **opciones)
    return str(ruta)


def prueba_reduce_sin_deformar(tmp_path):
    ruta = guardar(tmp_path, "a.jpg", Image.new("RGB", (1200, 600), "red"))
    ancho, alto, datos = vista_previa(ruta)
    assert (ancho, alto) == (300, 150)
    assert len(datos) == 300 * 150 * 3


def prueba_gira_segun_el_exif(tmp_path):
    # Orientación 6: la cámara estaba girada; la foto se ve en vertical.
    exif = piexif.dump({"0th": {piexif.ImageIFD.Orientation: 6}})
    ruta = guardar(tmp_path, "a.jpg", Image.new("RGB", (600, 300), "red"), exif=exif)
    ancho, alto, _ = vista_previa(ruta)
    assert (ancho, alto) == (150, 300)


def prueba_lo_transparente_queda_blanco(tmp_path):
    ruta = guardar(tmp_path, "a.png", Image.new("RGBA", (10, 10), (0, 0, 0, 0)))
    _, _, datos = vista_previa(ruta)
    assert datos[:3] == b"\xff\xff\xff"


def prueba_lee_heic(tmp_path):
    pillow_heif = pytest.importorskip("pillow_heif")
    if not pillow_heif.libheif_info().get("HEIF"):
        pytest.skip("esta instalación de pillow-heif no escribe HEIC")
    ruta = guardar(tmp_path, "a.heic", Image.new("RGB", (640, 480), "blue"), format="HEIF")
    ancho, alto, _ = vista_previa(ruta)
    assert (ancho, alto) == (300, 225)
